--!strict
--[[
	DataService.luau
	Saves one small profile per player in a DataStore.

	Design notes:
	- Data is loaded once, kept in memory, and written by UpdateAsync with retries.
	- A session lock (SessionLock.luau) in its own key stops two servers from
	  owning one profile at the same time. The background loop refreshes the lock.
	- If the lock is busy, the player plays in memory while a background retry
	  takes the lock and reloads the stored profile before any write. The lock is
	  never released after a failed write; it stays until its TTL or until a retry
	  save succeeds.
	- A real save is never overwritten by an empty one: Progress.merge keeps the
	  stored checkpoint when the new copy has no progress in it.
	- Corrupt or partial payloads load as defaults, keep the raw payload under
	  User_<id>_backup, and log one line with the reason. Missing fields are fine
	  and migrate with defaults so a real save is never wiped.
	- If DataStores are unreachable (Studio without API access, or a Roblox outage),
	  the player gets an in-memory profile marked `fallback = true`.
	  A fallback profile is NEVER written, so it cannot overwrite real data.
	- A plain persistent banner tells the client when the session is memory-only.
	- Studio uses its own store name (see Config.StudioStoreSuffix).
	- The server flushes every profile on PlayerRemoving and on BindToClose.
--]]

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Migrations = require(Shared:WaitForChild("Migrations"))
local Net = require(Shared:WaitForChild("Net"))
local Progress = require(Shared:WaitForChild("Progress"))
local SettingsSchema = require(Shared:WaitForChild("Settings"))
local SessionLock = require(script.Parent.Parent:WaitForChild("SessionLock"))
local DevShared = require(Shared:WaitForChild("DevHook"))
local DevHook = require(script.Parent.Parent:WaitForChild("DevHook"))

export type ProfileData = {
	-- Schema version of this profile, always 5 after migration.
	version: number,
	-- Player settings map (volume, reduce motion, HUD visibility).
	settings: { [string]: SettingsSchema.SettingValue },
	-- How many times this player has joined.
	joinCount: number,
	-- Unix time of the first join ever.
	firstJoined: number,
	-- Unix time of the latest join.
	lastJoined: number,
	-- Opening cutscene flag: false until the cutscene plays to the end once.
	cutsceneSeen: boolean,
	-- True once a real checkpoint exists in progress.
	hasSave: boolean,
	-- The player's v5 progress save (marks, trials, gifts, records, pages).
	progress: Progress.SaveData,
}

export type Record = {
	-- Live profile data for this session.
	data: ProfileData,
	-- True when this session is memory-only and must never write.
	fallback: boolean,
	-- True when there are changes the store has not accepted yet.
	dirty: boolean,
	-- True once load() has filled this record.
	loaded: boolean,
	-- Session id that owns the session lock, when one is held.
	sessionId: string?,
	-- True while this server holds the session lock.
	locked: boolean,
	-- True while the lock is blocked and the background retry keeps trying.
	blocked: boolean,
	-- True after a save write failed and is still being retried.
	saveFailed: boolean,
	-- Bumped by every touch(); a save clears dirty only for its own generation.
	generation: number,
	-- True while one save for this player is in flight.
	saving: boolean,
}

type Snapshot = ProfileData

type PendingFinal = {
	-- Profile DataStore key waiting for a final save retry.
	key: string,
	-- Lock key held for this pending save.
	lockKey: string,
	-- Session id that owns the lock.
	lockId: string,
	-- Player name for the log line.
	name: string,
	-- Sanitised profile copy to write.
	snapshot: Snapshot,
	-- Unix time when the held lock expires by TTL.
	expiresAt: number,
}

local CURRENT_VERSION = Config.DataStoreVersion
local RETRY_ATTEMPTS = 3

local DataService = {}

local records: { [Player]: Record } = {}
-- Players whose profile load is in flight, set synchronously before any yield.
local loading: { [Player]: boolean } = {}
-- Final saves that failed on leave; the lock stays held while these retry.
local pendingFinal: { PendingFinal } = {}
local recordAdded = Instance.new("BindableEvent") -- waiters for remotes that arrive early

local function storeName(): string
	return if RunService:IsStudio() then Config.DataStoreName .. Config.StudioStoreSuffix else Config.DataStoreName
end

local function defaultData(): ProfileData
	local now = os.time()
	return {
		version = CURRENT_VERSION,
		settings = SettingsSchema.sanitize(nil),
		joinCount = 0,
		firstJoined = now,
		lastJoined = now,
		cutsceneSeen = false,
		hasSave = false,
		progress = Progress.empty(),
	}
end

local function reconcile(raw: unknown): ProfileData
	return Migrations.migrateProfile(raw, os.time()) :: ProfileData
end

local function retry(attempts: number, label: string, fn: () -> any): (boolean, any)
	local delaySeconds = 1
	local lastError: any = nil
	for attempt = 1, attempts do
		local ok, result = pcall(fn)
		if ok then
			return true, result
		end
		lastError = result
		warn(`[DataService] {label} attempt {attempt}/{attempts} failed: {result}`)
		if attempt < attempts then
			task.wait(delaySeconds)
			delaySeconds *= 2
		end
	end
	return false, lastError
end

local function keyFor(player: Player): string
	return `User_{player.UserId}`
end

local function backupKeyFor(player: Player): string
	return `User_{player.UserId}_backup`
end

local function lockKeyFor(player: Player): string
	return `User_{player.UserId}_lock`
end

local function getStore(): (DataStore?, string?)
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(storeName())
	end)
	if ok then
		return result, nil
	end
	warn(`[DataService] DataStore unavailable, using memory fallback: {result}`)
	return nil, tostring(result)
end

-- Keep the raw payload under a backup key and log one line naming the reason.
local function backupPayload(store: DataStore, player: Player, raw: unknown, reason: string)
	local bkey = backupKeyFor(player)
	local ok, err = pcall(function()
		store:UpdateAsync(bkey, function(_old: any)
			return raw
		end)
	end)
	if ok then
		warn(`[DataService] Corrupt save backed up key={bkey} reason={reason}`)
	else
		warn(`[DataService] Corrupt save backup failed key={bkey} reason={reason} error={err}`)
	end
end

local function noticeFor(record: Record): (boolean, string?)
	if record.blocked then
		return true, "locked"
	elseif record.fallback then
		return true, "memory"
	elseif record.saveFailed then
		return true, "save-failed"
	end
	return false, nil
end

local function announce(player: Player, record: Record)
	local on, reason = noticeFor(record)
	-- pcall: the client may not have the remote yet; the next state change retries.
	pcall(function()
		Net.SessionNotice:FireClient(player, on, reason)
	end)
end

local function snapshotOf(record: Record): Snapshot
	local snapshot = table.clone(record.data)
	snapshot.settings = table.clone(record.data.settings)
	snapshot.progress = Progress.sanitize(record.data.progress)
	return snapshot
end

-- Write one snapshot with UpdateAsync, keeping firstJoined and never letting an
-- empty progress copy overwrite a real stored save.
local function writeSnapshot(store: DataStore, key: string, snapshot: Snapshot): (boolean, any)
	return retry(RETRY_ATTEMPTS, "save", function()
		return store:UpdateAsync(key, function(old: any)
			if typeof(old) == "table" and typeof(old.firstJoined) == "number" then
				snapshot.firstJoined = math.min(snapshot.firstJoined, old.firstJoined)
			end
			local oldProgress = if typeof(old) == "table" and typeof(old.progress) == "table" then old.progress else nil
			snapshot.progress = Progress.merge(oldProgress, snapshot.progress)
			if Progress.isMeaningful(snapshot.progress) then
				snapshot.hasSave = true
			end
			return snapshot
		end)
	end)
end

-- Load the profile for a player. Yields. Always returns a record.
function DataService.load(player: Player): Record
	local existing = records[player]
	if existing then
		return existing
	end
	local store, storeErr = getStore()
	local sourceError: string? = storeErr
	local data: ProfileData? = nil
	local fallback = store == nil
	local blocked = false
	local sessionId: string? = nil
	local locked = false
	local corruptReason: string? = nil

	-- Take the session lock BEFORE reading the profile.
	-- A locked profile falls back to memory so this server never writes over
	-- another session; the read still happens so the menu can show the save.
	if store then
		local candidate = SessionLock.newId(player.UserId)
		local ok, owned = SessionLock.acquire(
			store,
			lockKeyFor(player),
			candidate,
			os.time(),
			Config.Save.LockSeconds,
			Config.Save.LockAttempts
		)
		if ok and owned then
			sessionId = candidate
			locked = true
		else
			fallback = true
			blocked = true
			sourceError = `Session lock busy for {player.Name}`
			warn(`[DataService] Session lock busy for {player.Name}; memory only while the lock retry runs`)
		end
	end

	if store then
		local ok, loaded = retry(RETRY_ATTEMPTS, "load", function()
			return store:GetAsync(keyFor(player))
		end)
		if ok then
			if loaded == nil then
				data = defaultData()
			else
				local valid, reason = Migrations.inspect(loaded)
				if not valid then
					local cleanReason = reason or "corrupt payload"
					backupPayload(store, player, loaded, cleanReason)
					corruptReason = cleanReason
					data = defaultData()
				else
					data = reconcile(loaded)
				end
			end
		else
			-- Read failed. Do not overwrite real data with defaults later.
			-- Give the lock back so a rejoin is not blocked by our dead session.
			fallback = true
			if locked and sessionId then
				SessionLock.release(store, lockKeyFor(player), sessionId)
				locked = false
				sessionId = nil
			end
			sourceError = tostring(loaded or "load failed")
			warn(`[DataService] Load failed for {player.Name}; using memory fallback for this session`)
		end
	end

	local record: Record = {
		data = data or defaultData(),
		fallback = fallback,
		dirty = not fallback,
		loaded = true,
		sessionId = sessionId,
		locked = locked,
		blocked = blocked,
		saveFailed = false,
		generation = 0,
		saving = false,
	}
	record.data.joinCount += 1
	record.data.lastJoined = os.time()
	records[player] = record
	-- Round 100: one line at load says where the save came from and what it holds.
	local loadedProgress = record.data.progress
	local source = if fallback then "memory fallback" else "DataStore"
	local errText = if fallback then (sourceError or "none") else "none"
	print(
		`[Save] source={source} marks={loadedProgress.marks} cleared={loadedProgress.clearCount} trialTwoCleared={loadedProgress.trialTwoClearCount} trialTwoBest={loadedProgress.trialTwoBestSeconds} trialThreeCleared={loadedProgress.trialThreeClearCount} trialThreeBest={loadedProgress.trialThreeBestSeconds} error={errText}`
	)
	local _ = corruptReason
	announce(player, record)
	recordAdded:Fire(player)
	return record
end

function DataService.get(player: Player): Record?
	return records[player]
end

-- Save and clear `dirty` for one player. Yields. Never throws.
-- One save at a time per player. Concurrent callers wait for the in-flight
-- save, then run one trailing save if newer changes arrived.
function DataService.save(player: Player): boolean
	local record = records[player]
	if not record then
		return false
	end
	if record.fallback then
		return false
	end
	if record.saving then
		while record.saving do
			task.wait(0.05)
		end
		if not record.dirty or record.fallback then
			return true
		end
		return DataService.save(player)
	end
	if not record.dirty then
		return true
	end
	local store = getStore()
	if not store then
		record.saveFailed = true
		announce(player, record)
		return false
	end
	record.saving = true
	local generation = record.generation
	record.data.lastJoined = os.time()
	local snapshot = snapshotOf(record)
	local ok = writeSnapshot(store, keyFor(player), snapshot)
	record.saving = false
	if ok then
		if record.generation == generation then
			record.dirty = false
		end
		if record.saveFailed then
			record.saveFailed = false
			announce(player, record)
		end
		return true
	end
	-- Progress stays dirty and the lock is NOT released. Autosave retries it.
	record.saveFailed = true
	announce(player, record)
	warn(`[DataService] Save failed for {player.Name}; progress kept and write will retry`)
	return false
end

-- Mark a record as changed so the next save event writes it.
function DataService.touch(player: Player)
	local record = records[player]
	if record then
		record.dirty = true
		record.generation += 1
	end
end

-- Background retry for a lock-blocked profile: take the lock, reload the stored
-- save before writing, merge in-session progress, then save once.
function DataService._retryBlocked(player: Player): boolean
	local record = records[player]
	if not record or not record.blocked or player.Parent ~= Players then
		return false
	end
	local store = getStore()
	if not store then
		return false
	end
	local candidate = SessionLock.newId(player.UserId)
	local ok, owned = SessionLock.acquire(store, lockKeyFor(player), candidate, os.time(), Config.Save.LockSeconds, 1)
	if not (ok and owned) then
		return false
	end
	local loadOk, loaded = retry(1, "reload", function()
		return store:GetAsync(keyFor(player))
	end)
	if not loadOk then
		SessionLock.release(store, lockKeyFor(player), candidate)
		return false
	end
	local loadedData: ProfileData
	if loaded == nil then
		loadedData = defaultData()
	else
		local valid, reason = Migrations.inspect(loaded)
		if not valid then
			backupPayload(store, player, loaded, reason or "corrupt payload")
			loadedData = defaultData()
		else
			loadedData = reconcile(loaded)
		end
	end
	local localData = record.data
	loadedData.settings = if record.generation > 0 then table.clone(localData.settings) else loadedData.settings
	loadedData.cutsceneSeen = loadedData.cutsceneSeen or localData.cutsceneSeen
	loadedData.firstJoined = math.min(loadedData.firstJoined, localData.firstJoined)
	loadedData.joinCount = math.max(loadedData.joinCount + 1, localData.joinCount)
	loadedData.lastJoined = os.time()
	loadedData.progress = Progress.mergeRecovered(loadedData.progress, localData.progress)
	loadedData.hasSave = Progress.isMeaningful(loadedData.progress)
	loadedData.version = CURRENT_VERSION
	record.data = loadedData
	record.sessionId = candidate
	record.locked = true
	record.blocked = false
	record.fallback = false
	record.saveFailed = false
	record.dirty = true
	record.generation += 1
	announce(player, record)
	DataService.save(player)
	return true
end

-- Retry final saves that failed on leave. The lock stays until a save lands or
-- its TTL expires.
function DataService._retryPending()
	local now = os.time()
	for index = #pendingFinal, 1, -1 do
		local item = pendingFinal[index]
		if now >= item.expiresAt then
			warn(`[DataService] Final save retry window ended for {item.name}; lock left to TTL`)
			table.remove(pendingFinal, index)
		else
			local store = getStore()
			if store then
				local ok = writeSnapshot(store, item.key, item.snapshot)
				if ok then
					SessionLock.release(store, item.lockKey, item.lockId)
					print(`[DataService] Final save recovered for {item.name}`)
					table.remove(pendingFinal, index)
				else
					warn(`[DataService] Final save retry failed for {item.name}; lock kept until TTL`)
				end
			end
		end
	end
end

function DataService._pendingFinalCount(): number
	return #pendingFinal
end

function DataService.release(player: Player)
	loading[player] = nil
	local record = records[player]
	if record then
		local store: DataStore? = nil
		if record.locked or not record.fallback then
			store = getStore()
		end
		if record.fallback then
			-- Memory-only session: no write happened, so any owned lock can go.
			if record.locked and record.sessionId and store then
				SessionLock.release(store, lockKeyFor(player), record.sessionId)
			end
		else
			local saved = DataService.save(player)
			if record.locked and record.sessionId then
				if saved then
					if store then
						SessionLock.release(store, lockKeyFor(player), record.sessionId)
					end
				else
					-- Never release the lock after a failed write. Keep it and
					-- retry in the background until the TTL or a successful save.
					warn(`[DataService] Final save failed for {player.Name}; keeping session lock until TTL`)
					if store then
						table.insert(pendingFinal, {
							key = keyFor(player),
							lockKey = lockKeyFor(player),
							lockId = record.sessionId,
							name = player.Name,
							snapshot = snapshotOf(record),
							expiresAt = os.time() + Config.Save.LockSeconds,
						})
					end
				end
			end
		end
	end
	records[player] = nil
end

-- Resolve when a player's record exists. Yields.
function DataService.waitFor(player: Player): Record?
	if records[player] then
		return records[player]
	end
	local deadline = os.clock() + 20
	while not records[player] and player.Parent == Players and os.clock() < deadline do
		task.wait(0.1)
	end
	return records[player]
end

function DataService.init()
	-- Small autosave loop. Each player's write is spread by its own dirty flag.
	task.spawn(function()
		while true do
			task.wait(Config.AutosaveSeconds)
			for _, player in Players:GetPlayers() do
				local record = records[player]
				if record and record.dirty and not record.fallback and not record.blocked then
					DataService.save(player)
				end
			end
		end
	end)
	-- Refresh session locks on their own faster loop (60 s against a 180 s TTL).
	-- If ownership is lost, demote to memory-only but keep retrying the lock and
	-- reload before any later write.
	task.spawn(function()
		while true do
			task.wait(60)
			for _, player in Players:GetPlayers() do
				local record = records[player]
				if record and record.locked and record.sessionId and not record.fallback then
					local store = getStore()
					if store then
						local ok, owned = SessionLock.acquire(
							store,
							lockKeyFor(player),
							record.sessionId,
							os.time(),
							Config.Save.LockSeconds,
							2
						)
						if not (ok and owned) then
							record.locked = false
							record.sessionId = nil
							record.fallback = true
							record.blocked = true
							record.dirty = true
							announce(player, record)
							warn(
								`[DataService] Session lock lost for {player.Name}; memory only while the lock retry runs`
							)
						end
					end
				end
			end
		end
	end)
	-- Blocked-lock retry loop: keeps trying in the background and reloads first.
	task.spawn(function()
		while true do
			task.wait(15)
			for _, player in Players:GetPlayers() do
				local record = records[player]
				if record and record.blocked then
					DataService._retryBlocked(player)
				end
			end
		end
	end)
	-- Failed final save retry loop; the lock stays held until a save lands.
	task.spawn(function()
		while true do
			task.wait(10)
			DataService._retryPending()
		end
	end)
end

function DataService.start()
	-- Load the profile for one player, then tell that client the load state.
	local function onPlayerAdded(player: Player)
		if records[player] or loading[player] or player.Parent ~= Players then
			return
		end
		loading[player] = true
		local record = DataService.load(player)
		loading[player] = nil
		if player.Parent ~= Players then
			-- The player left while the profile was loading.
			DataService.release(player)
			return
		end
		Net.ServerHello:FireClient(player, Config.Version, record.fallback)
		announce(player, record)
	end

	Players.PlayerAdded:Connect(function(player)
		task.spawn(onPlayerAdded, player)
	end)
	-- Players who joined before start ran.
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end

	Players.PlayerRemoving:Connect(function(player)
		DataService.release(player)
	end)

	game:BindToClose(function()
		for _, player in Players:GetPlayers() do
			task.spawn(DataService.release, player)
		end
		local deadline = os.clock() + 25
		while next(records) ~= nil and os.clock() < deadline do
			task.wait(0.1)
		end
	end)
end

-- Studio test hook: give this session Marks and cleared flags in memory only.
-- Needs the dev flag on and a local save (memory fallback or the Studio store).
-- The record becomes memory-only, so nothing can be written after a grant.
function DataService._devGrant(player: Player, grant: any): (boolean, string)
	local record = records[player]
	if not DevShared.canEditSave(record, DevHook.env()) then
		return false, "dev hook is off or the save is not local"
	end
	local rec = record :: Record
	rec.data.progress = DevShared.grantProgress(rec.data.progress, grant, os.time())
	rec.data.hasSave = Progress.isMeaningful(rec.data.progress)
	rec.data.cutsceneSeen = true
	rec.fallback = true
	rec.blocked = false
	rec.dirty = false
	announce(player, rec)
	return true, "granted in memory only"
end

DevHook.register("grant", function(player: Player, grant: any): (boolean, string)
	return DataService._devGrant(player, grant)
end)

-- Round 18 dev readout: the saved values the reward aftermath changes, as one
-- line. Studio only and refused while the dev flag is off.
DevHook.register("progress", function(player: Player, _arg: any): (boolean, string)
	local record = records[player]
	if record == nil then
		return false, "no record"
	end
	local progress = Progress.sanitize(record.data.progress)
	return true,
		string.format(
			"marks=%d clears=%d patron=%s held=%s trialOne=%s t2clears=%d t2best=%.1f t2patron=%s carried=%d last=%s signal=%s t3clears=%d t3best=%.1f",
			progress.marks,
			progress.clearCount,
			progress.patron,
			tostring(progress.patronMarkHeld),
			tostring(progress.trialOneCleared),
			progress.trialTwoClearCount,
			progress.trialTwoBestSeconds,
			progress.trialTwoPatron,
			progress.patronCarried,
			progress.lastResult,
			tostring(progress.kiosk.signalFlare == true),
			progress.trialThreeClearCount,
			progress.trialThreeBestSeconds
		)
end)

-- Exposed for tests and for /docs/toolchain.md smoke checks.
function DataService._isFallback(player: Player): boolean
	local record = records[player]
	return record == nil or record.fallback
end

return DataService
