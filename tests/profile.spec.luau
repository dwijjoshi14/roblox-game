--!strict
--[[
	Headless check of the player profile chain. Runs outside Roblox with Lune:
		lune run tests/profile.spec.luau

	It loads the real Config, Net, DataService and RemoteService modules into a
	fake Roblox environment: fake Players, a fake DataStore service, and the
	remotes created by shared/Net. It then makes the same calls the client HUD
	makes: RequestProfile, SetSetting, and it records ServerHello and
	SettingChanged.
--]]

local fs = require("@lune/fs")

local realSettings = require("../src/shared/Settings")

local failures = 0

local function check(name: string, condition: boolean)
	if not condition then
		failures += 1
		print(`FAIL {name}`)
	end
end

local function readSource(path: string): string
	return fs.readFile(path)
end

local function newSignal()
	local handlers: { (...any) -> () } = {}
	local signal: any = {}
	function signal:Connect(fn: (...any) -> ())
		table.insert(handlers, fn)
		return {
			Disconnect = function()
				local index = table.find(handlers, fn)
				if index then
					table.remove(handlers, index)
				end
			end,
		}
	end
	function signal:Fire(...: any)
		for _, fn in handlers do
			fn(...)
		end
	end
	return signal
end

local function newInstance(className: string): any
	local obj: any = { ClassName = className, Name = className, _children = {} }
	function obj:AddChild(child: any)
		rawset(child, "Parent", self)
		self._children[child.Name] = child
		return child
	end
	function obj:FindFirstChild(name: string)
		return self._children[name]
	end
	function obj:WaitForChild(name: string)
		local child = self._children[name]
		if child == nil then
			error(`{tostring(self.Name)} has no child named {name}`, 2)
		end
		return child
	end
	function obj:GetChildren(): { any }
		local list = {}
		for _, child in self._children do
			table.insert(list, child)
		end
		return list
	end
	setmetatable(obj, {
		__index = function(target: any, key: any)
			local children = rawget(target, "_children")
			if children == nil then
				return nil
			end
			return children[key]
		end,
		__newindex = function(target: any, key: any, value: any)
			rawset(target, key, value)
			if key == "Parent" and value ~= nil and value._children ~= nil then
				value._children[tostring(target.Name)] = target
			end
		end,
	})
	return obj
end

local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, item in value do
		copy[key] = deepCopy(item)
	end
	return copy
end

type HarnessOptions = {
	failRead: boolean?,
	failWrite: boolean?,
}

local function newHarness(options: HarnessOptions): any
	local warnings: { string } = {}
	local playersService: any = newInstance("Players")
	local playerList: { any } = {}
	function playersService:GetPlayers(): { any }
		return table.clone(playerList)
	end
	local playerAdded = newSignal()
	local playerRemoving = newSignal()
	rawset(playersService, "PlayerAdded", playerAdded)
	rawset(playersService, "PlayerRemoving", playerRemoving)

	local saved: { [string]: any } = {}
	local storeNames: { string } = {}
	local writeCount = 0

	local dataStoreService: any = {}
	function dataStoreService:GetDataStore(name: string)
		table.insert(storeNames, name)
		return {
			GetAsync = function(_self: any, key: string)
				if options.failRead then
					error("API access not enabled")
				end
				return deepCopy(saved[key])
			end,
			UpdateAsync = function(_self: any, key: string, transform: (any) -> any)
				if options.failWrite then
					error("write failed")
				end
				writeCount += 1
				local updated = transform(deepCopy(saved[key]))
				-- Round 45: real Roblox semantics. A transform returning nil
				-- CANCELS the update; it does not delete the key. The old mock
				-- deleted, which hid the session-lock release bug.
				if updated == nil then
					return deepCopy(saved[key])
				end
				saved[key] = deepCopy(updated)
				return deepCopy(updated)
			end,
		}
	end

	local guidCount = 0
	local httpService: any = {}
	function httpService:GenerateGUID(_braces: boolean): string
		guidCount += 1
		return `guid-{guidCount}`
	end

	local runService: any = {}
	function runService:IsStudio(): boolean
		return false
	end
	function runService:IsServer(): boolean
		return true
	end

	local replicatedStorage = newInstance("ReplicatedStorage")
	local shared = newInstance("Folder")
	rawset(shared, "Name", "Shared")
	replicatedStorage:AddChild(shared)

	local configModule = newInstance("ModuleScript")
	rawset(configModule, "Name", "Config")
	local settingsModule = newInstance("ModuleScript")
	rawset(settingsModule, "Name", "Settings")
	local progressModule = newInstance("ModuleScript")
	rawset(progressModule, "Name", "Progress")
	local textDataModule = newInstance("ModuleScript")
	rawset(textDataModule, "Name", "TextData")
	local trialDataModule = newInstance("ModuleScript")
	rawset(trialDataModule, "Name", "TrialData")
	local netModuleInstance = newInstance("ModuleScript")
	rawset(netModuleInstance, "Name", "Net")
	local devHookModule = newInstance("ModuleScript")
	rawset(devHookModule, "Name", "DevHook")
	shared:AddChild(configModule)
	shared:AddChild(settingsModule)
	shared:AddChild(progressModule)
	shared:AddChild(textDataModule)
	shared:AddChild(trialDataModule)
	shared:AddChild(netModuleInstance)
	shared:AddChild(devHookModule)

	local modules: { [any]: any } = {}
	local function requireFake(target: any): any
		local module = modules[target]
		if module == nil then
			local label = if typeof(target) == "table" then tostring(target.Name) else tostring(target)
			error(`test env: unknown require {label}`, 2)
		end
		return module
	end

	local instanceLibrary: any = {
		new = function(className: string)
			local obj = newInstance(className)
			if className == "BindableEvent" then
				obj.Event = {
					Wait = function()
						error("BindableEvent:Wait() was called; no record arrived", 2)
					end,
				}
				obj.Fire = function() end
			elseif className == "RemoteEvent" then
				obj.OnServerEvent = newSignal()
				obj.FireClient = function() end
			elseif className == "RemoteFunction" then
				obj.OnServerInvoke = nil
			end
			return obj
		end,
	}

	local bindToCloseHandlers: { () -> () } = {}
	local gameObject: any = {}
	function gameObject:GetService(name: string)
		if name == "DataStoreService" then
			return dataStoreService
		elseif name == "Players" then
			return playersService
		elseif name == "RunService" then
			return runService
		elseif name == "ReplicatedStorage" then
			return replicatedStorage
		elseif name == "HttpService" then
			return httpService
		end
		error(`test env: unknown service {name}`)
	end
	function gameObject:BindToClose(fn: () -> ())
		table.insert(bindToCloseHandlers, fn)
	end

	local fakeTask: any = {
		spawn = function(fn: (...any) -> (), ...: any)
			fn(...)
		end,
		wait = function(_seconds: number) end,
		delay = function(_seconds: number, fn: () -> ())
			fn()
		end,
	}
	local fakeOs: any = {
		time = function(): number
			return 1700000000
		end,
		clock = function(): number
			return 0
		end,
	}

	local baseEnv: any = {
		game = gameObject,
		workspace = {
			GetServerTimeNow = function(): number
				return 0
			end,
		},
		Instance = instanceLibrary,
		task = fakeTask,
		os = fakeOs,
		warn = function(...: any)
			local parts = { ... }
			local text = ""
			for index, part in parts do
				text ..= (if index > 1 then " " else "") .. tostring(part)
			end
			table.insert(warnings, text)
		end,
	}
	setmetatable(baseEnv, { __index = getfenv(1) })

	local function loadModule(sourcePath: string, chunkName: string, extra: { [string]: any }?): any
		local env = extra or {}
		setmetatable(env, { __index = baseEnv })
		local chunk = loadstring(readSource(sourcePath), chunkName)
		if chunk == nil then
			error(`could not compile {sourcePath}`)
		end
		setfenv(chunk, env)
		local ok, result = pcall(chunk)
		if not ok then
			error(`could not load {sourcePath}: {result}`)
		end
		return result
	end

	local config = loadModule("src/shared/Config.luau", "Config", {
		Enum = { KeyCode = { P = "P" } },
	})
	modules[configModule] = config
	modules[settingsModule] = realSettings
	modules[textDataModule] = loadModule("src/shared/TextData.luau", "TextData", {})
	modules[trialDataModule] = loadModule("src/shared/TrialData.luau", "TrialData", {
		script = { Parent = shared },
		require = requireFake,
	})
	modules[progressModule] = loadModule("src/shared/Progress.luau", "Progress", {
		script = { Parent = shared },
		require = requireFake,
	})
	modules[devHookModule] = loadModule("src/shared/DevHook.luau", "DevHook", {
		script = { Parent = shared },
		require = requireFake,
	})

	local net = loadModule("src/shared/Net.luau", "Net", {
		script = { Parent = shared },
		require = requireFake,
	})
	modules[netModuleInstance] = net

	local serverScript = newInstance("Script")
	rawset(serverScript, "Name", "Server")
	local servicesFolder = newInstance("Folder")
	rawset(servicesFolder, "Name", "Services")
	serverScript:AddChild(servicesFolder)
	local rateLimiterModule = newInstance("ModuleScript")
	rawset(rateLimiterModule, "Name", "RateLimiter")
	local validateModule = newInstance("ModuleScript")
	rawset(validateModule, "Name", "Validate")
	serverScript:AddChild(rateLimiterModule)
	serverScript:AddChild(validateModule)
	local sessionLockModule = newInstance("ModuleScript")
	rawset(sessionLockModule, "Name", "SessionLock")
	serverScript:AddChild(sessionLockModule)
	local serverDevHookModule = newInstance("ModuleScript")
	rawset(serverDevHookModule, "Name", "DevHook")
	serverScript:AddChild(serverDevHookModule)
	local dataServiceModule = newInstance("ModuleScript")
	rawset(dataServiceModule, "Name", "DataService")
	local remoteServiceModule = newInstance("ModuleScript")
	rawset(remoteServiceModule, "Name", "RemoteService")
	servicesFolder:AddChild(dataServiceModule)
	servicesFolder:AddChild(remoteServiceModule)

	modules[sessionLockModule] = loadModule("src/server/SessionLock.luau", "SessionLock", {
		require = requireFake,
	})
	modules[serverDevHookModule] = loadModule("src/server/DevHook.luau", "DevHook", {
		script = serverDevHookModule,
		require = requireFake,
	})
	local dataService = loadModule("src/server/Services/DataService.luau", "DataService", {
		script = dataServiceModule,
		require = requireFake,
	})
	modules[dataServiceModule] = dataService

	modules[rateLimiterModule] = loadModule("src/server/RateLimiter.luau", "RateLimiter", {
		require = requireFake,
	})
	modules[validateModule] = loadModule("src/server/Validate.luau", "Validate", {
		require = requireFake,
	})
	local remoteService = loadModule("src/server/Services/RemoteService.luau", "RemoteService", {
		script = remoteServiceModule,
		require = requireFake,
	})

	local hellos: { any } = {}
	local settingChanges: { any } = {}
	local pongs: { any } = {}

	function net.ServerHello.FireClient(_self: any, player: any, version: any, fallback: any)
		table.insert(hellos, { player = player, version = version, fallback = fallback })
	end
	function net.SettingChanged.FireClient(_self: any, player: any, key: any, value: any)
		table.insert(settingChanges, { player = player, key = key, value = value })
	end
	function net.Pong.FireClient(_self: any, player: any, sentAt: any, serverTime: any)
		table.insert(pongs, { player = player, sentAt = sentAt, serverTime = serverTime })
	end

	local nextUserId = 100
	local function stagePlayer(userId: number?, name: string?): any
		local id = userId or nextUserId
		nextUserId += 1
		local player: any = {
			UserId = id,
			Name = name or `Player{id}`,
			Parent = playersService,
		}
		table.insert(playerList, player)
		return player
	end

	local function addPlayer(userId: number?, name: string?): any
		local player = stagePlayer(userId, name)
		playerAdded:Fire(player)
		return player
	end

	local function removePlayer(player: any)
		local index = table.find(playerList, player)
		if index then
			table.remove(playerList, index)
		end
		rawset(player, "Parent", nil)
		playerRemoving:Fire(player)
	end

	local started = false
	local function start()
		if started then
			return
		end
		started = true
		-- Same order as src/server/init.server: every init, then every start.
		remoteService.init()
		dataService.start()
	end

	return {
		config = config,
		net = net,
		dataService = dataService,
		hellos = hellos,
		settingChanges = settingChanges,
		pongs = pongs,
		saved = saved,
		storeNames = storeNames,
		writeCount = function(): number
			return writeCount
		end,
		warnings = warnings,
		close = function()
			for _, fn in bindToCloseHandlers do
				fn()
			end
		end,
		stagePlayer = stagePlayer,
		addPlayer = addPlayer,
		removePlayer = removePlayer,
		start = start,
	}
end

-- 1. Normal save path: join -> load -> hello -> set -> leave -> rejoin.
do
	local h = newHarness({})
	h.start()
	local player = h.addPlayer(101, "Dwij")

	check("one hello after join", #h.hellos == 1)
	local hello = h.hellos[1]
	check("hello player", hello ~= nil and hello.player == player)
	check("hello version", hello ~= nil and hello.version == h.config.Version)
	check("hello not fallback", hello ~= nil and hello.fallback == false)

	local profile = h.net.RequestProfile.OnServerInvoke(player)
	check("profile returned", profile ~= nil)
	if profile then
		check("profile not fallback", profile.fallback == false)
		check("profile join count", profile.joinCount == 1)
		check("profile default reduce motion", profile.settings.ReduceMotion == false)
		check("profile default music", profile.settings.MusicVolume == realSettings.Defaults.MusicVolume)
	end

	-- Save a setting the same way the HUD does.
	local accepted, clean = h.net.SetSetting.OnServerInvoke(player, "ReduceMotion", true)
	check("setting accepted", accepted == true and clean == true)
	check("setting changed fired", #h.settingChanges == 1)
	local change = h.settingChanges[1]
	check(
		"setting changed payload",
		change ~= nil and change.player == player and change.key == "ReduceMotion" and change.value == true
	)
	local record = h.dataService.get(player)
	check("stored in memory", record ~= nil and record.data.settings.ReduceMotion == true)
	check("new profile has not seen the cutscene", record ~= nil and record.data.cutsceneSeen == false)
	check("new profile has no save", record ~= nil and record.data.hasSave == false)
	check("new profile checkpoint is empty", record ~= nil and record.data.progress.checkpoint == "")

	-- Bad values are refused and do not notify the client.
	local refusedType = h.net.SetSetting.OnServerInvoke(player, "ReduceMotion", "yes")
	check("refuses wrong type", refusedType == false)
	local refusedKey = h.net.SetSetting.OnServerInvoke(player, "Bogus", 1)
	check("refuses unknown key", refusedKey == false)
	check("no extra setting changed", #h.settingChanges == 1)
	record = h.dataService.get(player)
	check("refusal did not store", record ~= nil and record.data.settings.Bogus == nil)

	-- Ping still answers.
	h.net.Ping.OnServerEvent:Fire(player, 0)
	check("pong sent", #h.pongs == 1 and h.pongs[1].player == player)

	-- Leaving saves the profile, releases the session lock and clears memory.
	-- Writes so far: lock acquire on load, save on leave, lock release on leave.
	h.removePlayer(player)
	check("profile cleared on leave", h.dataService.get(player) == nil)
	check("three writes: lock, save, unlock", h.writeCount() == 3)
	local lockAfterLeave = h.saved["User_101_lock"]
	check(
		"session lock released on leave (expired tombstone)",
		lockAfterLeave ~= nil and lockAfterLeave.id == "" and lockAfterLeave.expiresAt == 0
	)
	local stored = h.saved["User_101"]
	check("saved data has setting", stored ~= nil and stored.settings.ReduceMotion == true)
	check("saved data has cutscene flag", stored ~= nil and stored.cutsceneSeen == false)
	check("saved data starts with no checkpoint", stored ~= nil and stored.hasSave == false)
	check("store name", h.storeNames[1] == h.config.DataStoreName)

	-- Rejoining reads the saved setting back.
	local returning = h.addPlayer(101, "Dwij")
	-- Round 45: rejoining straight after leaving must take the lock, not fall
	-- back to memory (the nil-release bug blocked this for the lock TTL).
	check("hello on rejoin", #h.hellos == 2 and h.hellos[2].fallback == false)
	local profile2 = h.net.RequestProfile.OnServerInvoke(returning)
	check("rejoin profile loaded", profile2 ~= nil)
	if profile2 then
		check("setting persisted", profile2.settings.ReduceMotion == true)
		check("join count grows", profile2.joinCount == 2)
	end

	-- A profile saved with cutsceneSeen = true stays true after reload.
	h.saved["User_101"].cutsceneSeen = true
	local third = h.addPlayer(101, "Dwij")
	local record3 = h.dataService.get(third)
	check("cutscene flag loaded", record3 ~= nil and record3.data.cutsceneSeen == true)
end

-- 2. Players already in the game when start runs, plus a later join.
do
	local h = newHarness({})
	local early = h.stagePlayer(303)
	h.start()
	check("player present at start gets hello", #h.hellos == 1 and h.hellos[1].player == early)
	local earlyProfile = h.net.RequestProfile.OnServerInvoke(early)
	check("player present at start has profile", earlyProfile ~= nil and earlyProfile.fallback == false)

	local late = h.addPlayer(304)
	check("late join gets own hello", #h.hellos == 2 and h.hellos[2].player == late)
	local lateProfile = h.net.RequestProfile.OnServerInvoke(late)
	check("late join has profile", lateProfile ~= nil and lateProfile.joinCount == 1)

	h.removePlayer(early)
	check("leaving player cleared", h.dataService.get(early) == nil)
	check("other player kept", h.dataService.get(late) ~= nil)
	check("one hello per join", #h.hellos == 2)
end

-- 3. Memory fallback when DataStores cannot be read.
do
	local h = newHarness({ failRead = true })
	h.start()
	local player = h.addPlayer(202, "Offline")

	check("fallback hello", #h.hellos == 1 and h.hellos[1].fallback == true)
	check("fallback warns about failed reads", #h.warnings >= 3)
	local profile = h.net.RequestProfile.OnServerInvoke(player)
	check("fallback profile", profile ~= nil and profile.fallback == true)
	if profile then
		check("fallback defaults", profile.settings.ReduceMotion == false)
	end
	check("fallback flag", h.dataService._isFallback(player) == true)

	local accepted, clean = h.net.SetSetting.OnServerInvoke(player, "ReduceMotion", true)
	check("fallback accepts setting", accepted == true and clean == true)
	check("fallback notifies", #h.settingChanges == 1)
	local record = h.dataService.get(player)
	check("fallback keeps in memory", record ~= nil and record.data.settings.ReduceMotion == true)

	h.removePlayer(player)
	-- Round 45 lock-first load: the lock acquire and its release are the only
	-- writes; the profile key itself is never written in fallback.
	check("fallback never writes the profile", h.saved["User_202"] == nil)
	local fallbackLock = h.saved["User_202_lock"]
	check(
		"fallback lock released after failed read",
		fallbackLock ~= nil and fallbackLock.id == "" and fallbackLock.expiresAt == 0
	)
	check("fallback profile cleared", h.dataService.get(player) == nil)

	local rejoined = h.addPlayer(202, "Offline")
	local profile2 = h.net.RequestProfile.OnServerInvoke(rejoined)
	check("fallback rejoin defaults", profile2 ~= nil and profile2.fallback == true)
	if profile2 then
		check("fallback setting not kept", profile2.settings.ReduceMotion == false)
		check("fallback join count resets", profile2.joinCount == 1)
	end
end

if failures == 0 then
	print("profile.spec: all checks passed")
else
	error(`profile.spec: {failures} check(s) failed`)
end
