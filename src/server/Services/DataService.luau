--!strict
--[[
	DataService.luau
	Saves one small profile per player in a DataStore.

	Design notes:
	- Data is loaded once, kept in memory, and written by UpdateAsync with retries.
	- A session lock (SessionLock.luau) in its own key stops two servers from
	  owning one profile at the same time. The autosave loop refreshes the lock.
	- A real save is never overwritten by an empty one: Progress.merge keeps the
	  stored checkpoint when the new copy has no progress in it.
	- If DataStores are unreachable (Studio without API access, or a Roblox outage),
	  the player gets an in-memory profile marked `fallback = true`.
	  A fallback profile is NEVER written, so it cannot overwrite real data.
	- Studio uses its own store name (see Config.StudioStoreSuffix).
	- The server flushes every profile on PlayerRemoving and on BindToClose.

	This is the safe baseline. Before a live launch with valuable items, move to
	session locking (ProfileStore) so two servers can never own one profile.
--]]

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Net = require(Shared:WaitForChild("Net"))
local Progress = require(Shared:WaitForChild("Progress"))
local SettingsSchema = require(Shared:WaitForChild("Settings"))
local SessionLock = require(script.Parent.Parent:WaitForChild("SessionLock"))
local DevShared = require(Shared:WaitForChild("DevHook"))
local DevHook = require(script.Parent.Parent:WaitForChild("DevHook"))

export type ProfileData = {
	version: number,
	settings: { [string]: SettingsSchema.SettingValue },
	joinCount: number,
	firstJoined: number,
	lastJoined: number,
	-- Opening cutscene flag. False until the cutscene plays to the end once.
	cutsceneSeen: boolean,
	-- true once a checkpoint has been written at least once.
	hasSave: boolean,
	-- chapter, checkpoint, Marks, health, Gifts, unlocked chapters, savedAt.
	progress: Progress.SaveData,
}

export type Record = {
	data: ProfileData,
	fallback: boolean,
	dirty: boolean,
	loaded: boolean,
	sessionId: string?,
	locked: boolean,
	-- Round 45: bumped by every touch(); a save only clears dirty when the
	-- generation it snapshotted is still current, so a change made while a
	-- save is in flight is never silently marked saved.
	generation: number,
	-- Round 45: one save at a time per player; later callers coalesce.
	saving: boolean,
}

local CURRENT_VERSION = Config.DataStoreVersion
local RETRY_ATTEMPTS = 3

local DataService = {}

local records: { [Player]: Record } = {}
-- Round 45: players whose profile load is in flight, set synchronously before
-- any yield so a join during start() cannot start a second load (and a second
-- session lock) for the same player.
local loading: { [Player]: boolean } = {}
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

-- Fill missing fields and run future migrations here.
local function reconcile(raw: unknown): ProfileData
	local data = defaultData()
	if typeof(raw) ~= "table" then
		return data
	end
	local source = raw :: { [any]: any }
	-- Round 45: NaN/inf/huge values in a corrupt or legacy store must not ride
	-- into every later save (a NaN joinCount fails UpdateAsync forever).
	local function cleanCount(value: any, fallback: number): number
		if typeof(value) ~= "number" or not math.isfinite(value) then
			return fallback
		end
		return math.clamp(math.floor(value), 0, 100000000)
	end
	local function cleanTime(value: any, fallback: number): number
		if typeof(value) ~= "number" or not math.isfinite(value) or value <= 0 then
			return fallback
		end
		return math.floor(value)
	end
	data.version = cleanCount(source.version, 1)
	data.settings = SettingsSchema.sanitize(source.settings)
	data.joinCount = cleanCount(source.joinCount, 0)
	data.firstJoined = cleanTime(source.firstJoined, data.firstJoined)
	data.lastJoined = cleanTime(source.lastJoined, data.lastJoined)
	-- Version 1 profiles have no cutsceneSeen field, so they start as false.
	data.cutsceneSeen = source.cutsceneSeen == true
	-- Version 3 adds the checkpoint save. Older profiles start with no save.
	data.progress = Progress.sanitize(source.progress)
	data.hasSave = source.hasSave == true and Progress.isMeaningful(data.progress)
	-- Migrations: bump CURRENT_VERSION and convert old fields here.
	data.version = CURRENT_VERSION
	return data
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
	local sessionId: string? = nil
	local locked = false

	-- Round 45: take the session lock BEFORE reading the profile. Reading
	-- first let a second server hold stale data, acquire the lock after the
	-- first server saved and released, then overwrite the newer save.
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
			sourceError = `Session lock busy for {player.Name}`
			warn(`[DataService] Session lock busy for {player.Name}; using memory fallback for this session`)
		end
	end

	if store then
		local ok, loaded = retry(RETRY_ATTEMPTS, "load", function()
			return store:GetAsync(keyFor(player))
		end)
		if ok then
			data = reconcile(loaded)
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
	recordAdded:Fire(player)
	return record
end

function DataService.get(player: Player): Record?
	return records[player]
end

-- Save and clear `dirty` for one player. Yields. Never throws.
-- Round 45: one save at a time per player. Concurrent callers wait for the
-- in-flight save, then run one trailing save if newer changes arrived, so an
-- older snapshot can never land last and revert a newer reward, and a change
-- made during a save is never marked saved by that save completing.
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
		-- The in-flight save covered everything up to its generation; only a
		-- change that arrived during it still needs writing.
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
		return false
	end
	record.saving = true
	local generation = record.generation
	record.data.lastJoined = os.time()
	local snapshot = table.clone(record.data)
	snapshot.settings = table.clone(record.data.settings)
	snapshot.progress = Progress.sanitize(record.data.progress)
	local ok = retry(RETRY_ATTEMPTS, "save", function()
		return store:UpdateAsync(keyFor(player), function(old)
			-- Keep firstJoined from the stored copy if ours is newer than the store.
			if typeof(old) == "table" and typeof((old :: any).firstJoined) == "number" then
				snapshot.firstJoined = math.min(snapshot.firstJoined, (old :: any).firstJoined)
			end
			-- Never overwrite a real save with an empty one.
			local oldProgress = if typeof(old) == "table" then (old :: any).progress else nil
			snapshot.progress = Progress.merge(oldProgress, snapshot.progress)
			if Progress.isMeaningful(snapshot.progress) then
				snapshot.hasSave = true
			end
			return snapshot
		end)
	end)
	record.saving = false
	if ok and record.generation == generation then
		record.dirty = false
	end
	return ok
end

-- Mark a record as changed so the next autosave writes it.
function DataService.touch(player: Player)
	local record = records[player]
	if record then
		record.dirty = true
		record.generation += 1
	end
end

function DataService.release(player: Player)
	loading[player] = nil
	local record = records[player]
	if record then
		DataService.save(player)
		if record.locked and record.sessionId then
			local store = getStore()
			if store then
				SessionLock.release(store, lockKeyFor(player), record.sessionId)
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
	-- Round 45: poll, so the deadline fires even when no other player's record
	-- arrives to wake an Event:Wait (a hung load used to hang waiters forever).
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
				if record and record.dirty and not record.fallback then
					DataService.save(player)
				end
			end
		end
	end)
	-- Round 45: refresh session locks on their own faster loop (60 s against a
	-- 180 s TTL), so slow saves cannot starve the refresh past expiry. If
	-- ownership is lost, demote the record to memory-only at once: this server
	-- must never keep writing over the session that took over.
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
							record.fallback = true
							record.dirty = false
							warn(
								`[DataService] Session lock lost for {player.Name}; memory-only for the rest of this session`
							)
						end
					end
				end
			end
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
		-- Round 45: wait for the releases to actually finish (a save with
		-- retries plus lock release can take well over the old fixed 3 s),
		-- capped inside the BindToClose budget.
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
	rec.dirty = false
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
