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
}

local CURRENT_VERSION = Config.DataStoreVersion
local RETRY_ATTEMPTS = 3

local DataService = {}

local records: { [Player]: Record } = {}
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
	data.version = if typeof(source.version) == "number" then source.version else 1
	data.settings = SettingsSchema.sanitize(source.settings)
	data.joinCount = if typeof(source.joinCount) == "number" then math.max(0, source.joinCount) else 0
	data.firstJoined = if typeof(source.firstJoined) == "number" then source.firstJoined else data.firstJoined
	data.lastJoined = if typeof(source.lastJoined) == "number" then source.lastJoined else data.lastJoined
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

local function getStore(): DataStore?
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(storeName())
	end)
	if ok then
		return result
	end
	warn(`[DataService] DataStore unavailable, using memory fallback: {result}`)
	return nil
end

-- Load the profile for a player. Yields. Always returns a record.
function DataService.load(player: Player): Record
	local store = getStore()
	local data: ProfileData? = nil
	local fallback = store == nil

	if store then
		local ok, loaded = retry(RETRY_ATTEMPTS, "load", function()
			return store:GetAsync(keyFor(player))
		end)
		if ok then
			data = reconcile(loaded)
		else
			-- Read failed. Do not overwrite real data with defaults later.
			fallback = true
			warn(`[DataService] Load failed for {player.Name}; using memory fallback for this session`)
		end
	end

	local record: Record = {
		data = data or defaultData(),
		fallback = fallback,
		dirty = not fallback,
		loaded = true,
		sessionId = nil,
		locked = false,
	}
	-- Take the session lock only when the store is reachable. A locked profile
	-- falls back to memory so this server never writes over another session.
	if store and not fallback then
		local sessionId = SessionLock.newId(player.UserId)
		local ok, owned = SessionLock.acquire(
			store,
			lockKeyFor(player),
			sessionId,
			os.time(),
			Config.Save.LockSeconds,
			Config.Save.LockAttempts
		)
		if ok and owned then
			record.sessionId = sessionId
			record.locked = true
		else
			record.fallback = true
			record.dirty = false
			warn(`[DataService] Session lock busy for {player.Name}; using memory fallback for this session`)
		end
	end
	record.data.joinCount += 1
	record.data.lastJoined = os.time()
	records[player] = record
	recordAdded:Fire(player)
	return record
end

function DataService.get(player: Player): Record?
	return records[player]
end

-- Save and clear `dirty` for one player. Yields. Never throws.
function DataService.save(player: Player): boolean
	local record = records[player]
	if not record then
		return false
	end
	if record.fallback then
		return false
	end
	if not record.dirty then
		return true
	end
	local store = getStore()
	if not store then
		return false
	end
	record.data.lastJoined = os.time()
	local snapshot = table.clone(record.data)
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
	if ok then
		record.dirty = false
	end
	return ok
end

-- Mark a record as changed so the next autosave writes it.
function DataService.touch(player: Player)
	local record = records[player]
	if record then
		record.dirty = true
	end
end

function DataService.release(player: Player)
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
	local deadline = os.clock() + 20
	while not records[player] and player.Parent == Players and os.clock() < deadline do
		recordAdded.Event:Wait()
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
				-- Refresh the session lock so it never expires under an active player.
				if record and record.locked and record.sessionId then
					local store = getStore()
					if store then
						SessionLock.acquire(
							store,
							lockKeyFor(player),
							record.sessionId,
							os.time(),
							Config.Save.LockSeconds,
							1
						)
					end
				end
			end
		end
	end)
end

function DataService.start()
	-- Load the profile for one player, then tell that client the load state.
	local function onPlayerAdded(player: Player)
		if records[player] or player.Parent ~= Players then
			return
		end
		local record = DataService.load(player)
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
		for _, player in Players:GetPlayers() do
			task.spawn(DataService.release, player)
		end
		task.wait(3)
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
			"marks=%d clears=%d patron=%s held=%s trialOne=%s",
			progress.marks,
			progress.clearCount,
			progress.patron,
			tostring(progress.patronMarkHeld),
			tostring(progress.trialOneCleared)
		)
end)

-- Exposed for tests and for /docs/toolchain.md smoke checks.
function DataService._isFallback(player: Player): boolean
	local record = records[player]
	return record == nil or record.fallback
end

return DataService
