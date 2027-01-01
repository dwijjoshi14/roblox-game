--!strict
--[[
	FlowService.luau
	Owns the start of a session and the checkpoint saves.

	Boot:
	  1. Client shows the loading screen and sends BootDone when the real work is done.
	  2. Server answers FlowState with the route:
	       cutsceneSeen = false -> "Cutscene"  (the cutscene handshake then runs)
	       cutsceneSeen = true  -> "Menu"      (the client opens the menu)
	  3. Menu choice (Continue remote):
	       CONTINUE resumes the saved checkpoint.
	       ENTER THE LINE starts the current chapter.
	Both hand back a payload with the checkpoint, Marks, health and Gifts.

	Checkpoints: FlowService.autosave(player, beat) is the one call other systems use.
	Allowed beats live in shared/Progress.luau. HubEnter switches the player to the hub,
	and a 60 second hub heartbeat refreshes the save timestamp while they stay there.

	Saves are written by DataService under a session lock. If a save fails, the
	player still gets in at the start of the current chapter and the reply says so
	quietly, so the client can show one small line.
--]]

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Flow = require(Shared:WaitForChild("Flow"))
local MenuData = require(Shared:WaitForChild("MenuData"))
local HubLogic = require(Shared:WaitForChild("HubLogic"))
local Net = require(Shared:WaitForChild("Net"))
local Progress = require(Shared:WaitForChild("Progress"))
local TextData = require(Shared:WaitForChild("TextData"))
local WatcherLines = require(Shared:WaitForChild("WatcherLines"))

local RateLimiter = require(script.Parent.Parent:WaitForChild("RateLimiter"))
local FlowSignals = require(script.Parent.Parent:WaitForChild("FlowSignals"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local DevHook = require(script.Parent.Parent:WaitForChild("DevHook"))

export type FlowState = "Booting" | "Cutscene" | "Menu" | "Playing" | "Hub"
type ContinueMode = "Continue" | "Enter"

local FlowService = {}

-- Round 96: TrialService registers this probe (it already requires FlowService),
-- so CONTINUE can see the trial the player is in without a require cycle.
local activeTrialOf: ((Player) -> any)? = nil

function FlowService.setActiveTrialProbe(fn: (Player) -> any)
	activeTrialOf = fn
end

-- Round 103: Trial Three stays shut for players while the flag is off. The
-- Studio dev flag matches TrialService so the menu path can be tested.
local function trialThreeOpen(): boolean
	if Config.BuildLampFloor == true then
		return true
	end
	if not game:GetService("RunService"):IsStudio() then
		return false
	end
	return game:GetService("ServerScriptService"):GetAttribute("MeridianTrialThree") == true
end

local state: { [Player]: FlowState } = {}
local limitBoot = RateLimiter.new(3, 10)
local limitContinue = RateLimiter.new(4, 5)
local limitHubStart = RateLimiter.new(6, 1)

local function setState(player: Player, value: FlowState)
	state[player] = value
	player:SetAttribute("FlowState", value)
end

local function progressCopy(record: DataService.Record)
	return Progress.sanitize(record.data.progress)
end

local function flowSnapshot(player: Player): Net.FlowSnapshot?
	local record = DataService.get(player)
	if not record then
		return nil
	end
	local hasSave = record.data.hasSave == true and Progress.isMeaningful(record.data.progress)
	return {
		route = Flow.route(record.data),
		hasSave = hasSave,
		cutsceneSeen = record.data.cutsceneSeen == true,
		fallback = record.fallback,
		progress = progressCopy(record),
		-- Round 125 WLD-01: the server reads the hub board gate and one Watcher line.
		trialThreeOpen = trialThreeOpen(),
		watcherLine = WatcherLines.forSave(record.data.progress, hasSave),
	}
end

local function payload(
	player: Player,
	mode: string,
	saved: boolean,
	message: string,
	target: "trial" | "platform"?,
	trialId: string?
): Net.ContinuePayload?
	local record = DataService.get(player)
	if not record then
		return nil
	end
	local targetMode: ContinueMode = "Enter"
	if mode == "Continue" then
		targetMode = "Continue"
	end
	return {
		ok = true,
		mode = targetMode,
		target = target or "trial",
		trialId = trialId,
		saved = saved,
		message = message,
		progress = progressCopy(record),
	}
end

local function saveRecord(player: Player): boolean
	local ok, result = pcall(function()
		return DataService.save(player)
	end)
	return ok and result == true
end

-- Apply one fixed autosave beat for a player. Returns (accepted, saved).
-- Other systems (trial waves, trial clear, the hub door) call this.
function FlowService.autosave(player: Player, beat: string): (boolean, boolean)
	local record = DataService.get(player)
	if not record then
		return false, false
	end
	if not Progress.isBeat(beat) then
		return false, false
	end
	local now = os.time()
	local nextProgress = if beat == "HubTick"
		then Progress.touchSavedAt(record.data.progress, now)
		else Progress.applyBeat(record.data.progress, beat, now)
	if nextProgress == nil then
		return false, false
	end
	record.data.progress = nextProgress
	if Progress.isMeaningful(nextProgress) then
		record.data.hasSave = true
	end
	if beat == "HubEnter" then
		setState(player, "Hub")
	end
	DataService.touch(player)
	local saved = saveRecord(player)
	return true, saved
end

-- Put a player back on the menu scene, for example after a trial ends.
-- Updates the flow state and sends the current save snapshot so the menu opens.
function FlowService.openMenu(player: Player): boolean
	local record = DataService.get(player)
	if not record then
		return false
	end
	setState(player, "Menu")
	local snapshot = flowSnapshot(player)
	if snapshot == nil then
		return false
	end
	Net.FlowState:FireClient(player, snapshot)
	return true
end

-- The loading screen is done. Decide the route and tell the client.
-- A live DataStore load can take longer than the client boot. Keep waiting
-- while the player is here, so the route is always sent once the profile lands.
local function onBootDone(player: Player)
	-- Round 45: BootDone is a boot handshake, not a state reset. A client that
	-- fires it mid-trial must not be dropped back to Menu, where Continue would
	-- restart the trial with fresh spots and full health (a Marks farm).
	local current = state[player]
	if current ~= nil and current ~= "Booting" then
		return
	end
	warn(`[Open] 1 boot done: {player.Name}`)
	local record = DataService.waitFor(player)
	while not record and player.Parent == Players do
		record = DataService.waitFor(player)
	end
	if not record or player.Parent ~= Players then
		return
	end
	local route = Flow.route(record.data)
	if route == "Cutscene" and state[player] ~= "Cutscene" then
		setState(player, "Cutscene")
	elseif route == "Menu" then
		setState(player, "Menu")
	end
	local snapshot = flowSnapshot(player)
	if snapshot then
		Net.FlowState:FireClient(player, snapshot)
		warn(`[Open] 2 route sent: {player.Name} -> {route}`)
	end
end

-- The menu asked to enter the line. Server decides the mode from the save.
local function onContinue(player: Player, requestedMode: unknown): Net.ContinuePayload?
	local record = DataService.get(player)
	if not record then
		return nil
	end
	if state[player] ~= "Menu" then
		return nil
	end
	if record.data.cutsceneSeen ~= true then
		-- The cutscene always plays first and is never started from the menu.
		return nil
	end
	local requested = if typeof(requestedMode) == "string" then requestedMode else ""
	local continuing = requested == "Continue"
		or (requested ~= "Enter" and Flow.continueMode(record.data) == "Continue")
	local message: string = MenuData.Quiet.Fresh
	local now = os.time()
	local trialId = "platform"
	if continuing then
		local progress = Progress.sanitize(record.data.progress)
		local hasSaved = record.data.hasSave == true and Progress.isMeaningful(progress)
		-- Round 96: CONTINUE resumes the trial the player is in right now. A live
		-- trial beats the save, so CONTINUE never skips from Trial One to Trial Two.
		local activeTrialId: string? = nil
		if activeTrialOf ~= nil then
			local live = activeTrialOf(player)
			if
				typeof(live) == "table"
				and typeof(live.trialId) == "string"
				and (live.phase == "Active" or live.phase == "Fail")
			then
				activeTrialId = live.trialId
			end
		end
		trialId = HubLogic.continueTarget(if hasSaved then progress else nil, nil, activeTrialId)
		if trialId == "trial-three" and not trialThreeOpen() then
			trialId = "platform"
		end
		if trialId == "platform" then
			-- No save, or the next trial is still locked: stay on the platform.
			setState(player, "Menu")
			return payload(player, "Continue", true, TextData.Hub.PlatformLine, "platform", nil)
		end
		record.data.progress = Progress.touchSavedAt(progress, now)
		message = MenuData.Quiet.Resumed
	else
		local fresh = Progress.applyBeat(record.data.progress, "AfterCutscene", now)
		if fresh then
			record.data.progress = fresh
			record.data.hasSave = true
		end
		-- Round 19: ENTER THE LINE enters Trial One. Once Trial One is cleared
		-- that is the replay path, so the third clear is reachable by a player.
		trialId = HubLogic.continueTarget(record.data.progress, "trial-one")
	end
	if trialId == "platform" then
		setState(player, "Menu")
		return payload(player, "Continue", true, TextData.Hub.PlatformLine, "platform", nil)
	end
	-- Round 45: claim the state before the yielding save, so a second Continue
	-- during the save cannot also pass the Menu check and restart the trial.
	setState(player, "Playing")
	DataService.touch(player)
	local saved = saveRecord(player)
	if not saved then
		message = MenuData.Quiet.SaveFailed
	end
	FlowSignals.TrialRequested:Fire(player, trialId)
	return payload(player, if continuing then "Continue" else "Enter", saved, message, "trial", trialId)
end

-- Round 125 WLD-01: the hub trial board asks the server to start one trial.
-- The client sends only the trial id. The server checks the hub state, the save
-- gates and the Lamp Floor flag, writes the checkpoint, and fires TrialRequested
-- through the same path Continue uses.
local function onHubStartTrial(player: Player, requestedTrialId: unknown): Net.HubStartResult
	local record = DataService.get(player)
	if record == nil then
		return { ok = false, reason = "missing", message = MenuData.Quiet.Fresh }
	end
	if state[player] ~= "Menu" then
		return { ok = false, reason = "state", message = MenuData.LineError }
	end
	if activeTrialOf ~= nil then
		local live = activeTrialOf(player)
		if typeof(live) == "table" then
			return { ok = false, reason = "state", message = MenuData.LineError }
		end
	end
	local progress = Progress.sanitize(record.data.progress)
	local hasSaved = record.data.hasSave == true and Progress.isMeaningful(progress)
	local chosen, reason =
		HubLogic.pickTrial(if hasSaved then progress else nil, hasSaved, requestedTrialId, trialThreeOpen() == true)
	if chosen == nil then
		local message = TextData.Hub.BoardPanel.StartFailed
		if reason == "sealed" then
			message = TextData.Hub.BoardPanel.LockedTwo
			if requestedTrialId == "trial-three" then
				local unlocked = Progress.isTrialThreeUnlocked(progress)
				message = if unlocked then TextData.Hub.BoardPanel.SealedThree else TextData.Hub.BoardPanel.LockedThree
			end
		elseif reason == "closed" then
			message = TextData.Hub.BoardPanel.SealedThree
		end
		return { ok = false, reason = reason, message = message }
	end
	local now = os.time()
	if chosen == "trial-one" and not hasSaved then
		local fresh = Progress.applyBeat(record.data.progress, "AfterCutscene", now)
		if fresh then
			record.data.progress = fresh
			record.data.hasSave = true
		end
	end
	record.data.progress = Progress.touchSavedAt(Progress.sanitize(record.data.progress), now)
	setState(player, "Playing")
	DataService.touch(player)
	local saved = saveRecord(player)
	local message = if saved then TextData.Hub.BoardPanel.Starting else MenuData.Quiet.SaveFailed
	FlowSignals.TrialRequested:Fire(player, chosen)
	return {
		ok = true,
		reason = "",
		message = message,
		target = "trial",
		trialId = chosen,
		saved = saved,
		progress = progressCopy(record),
	}
end

-- The cutscene reached its end on the client. CutsceneService already saved
-- cutsceneSeen. Write the Trial One start checkpoint and hand the trial over.
local function onCutsceneCompleted(player: Player)
	local record = DataService.get(player)
	if not record or player.Parent ~= Players then
		return
	end
	local beat = Progress.applyBeat(record.data.progress, "AfterCutscene", os.time())
	if beat then
		record.data.progress = beat
		record.data.hasSave = true
	end
	-- Round 45: same state-before-save guard as onContinue.
	setState(player, "Playing")
	DataService.touch(player)
	local saved = saveRecord(player)
	local start = payload(
		player,
		"Continue",
		saved,
		if saved then MenuData.Quiet.TrialStart else MenuData.Quiet.TrialStartUnsaved,
		"trial",
		"trial-one"
	)
	if start then
		Net.TrialStart:FireClient(player, start)
	end
	FlowSignals.TrialRequested:Fire(player, "trial-one")
end

function FlowService.init()
	Net.BootDone.OnServerEvent:Connect(function(player: Player)
		if not limitBoot.allow(player) then
			return
		end
		task.spawn(onBootDone, player)
	end)

	Net.Continue.OnServerInvoke = function(player: Player, requestedMode: unknown): Net.ContinuePayload?
		if not limitContinue.allow(player) then
			return nil
		end
		local ok, result = pcall(onContinue, player, requestedMode)
		if not ok then
			warn(`[FlowService] continue failed: {result}`)
			return nil
		end
		return result
	end

	Net.HubStartTrial.OnServerInvoke = function(player: Player, requestedTrialId: unknown): Net.HubStartResult
		if not limitHubStart.allow(player) then
			return { ok = false, reason = "state", message = MenuData.LineError }
		end
		local ok, result = pcall(onHubStartTrial, player, requestedTrialId)
		if not ok then
			warn(`[FlowService] hub trial start failed: {result}`)
			return { ok = false, reason = "missing", message = TextData.Hub.BoardPanel.StartFailed }
		end
		return result
	end

	FlowSignals.CutsceneCompleted.Event:Connect(function(player: Player)
		task.spawn(function()
			local results = table.pack(pcall(onCutsceneCompleted, player))
			if not results[1] then
				warn(`[FlowService] cutscene handoff failed: {results[2]}`)
			end
		end)
	end)
end

function FlowService.start()
	Players.PlayerAdded:Connect(function(player: Player)
		setState(player, "Booting")
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		state[player] = nil
	end)

	-- Hub heartbeat: refresh the save timestamp every 60 seconds in the hub.
	task.spawn(function()
		while true do
			task.wait(Config.Save.HubAutosaveSeconds)
			for _, player in Players:GetPlayers() do
				if state[player] == "Hub" then
					local ok, err = pcall(function()
						FlowService.autosave(player, "HubTick")
					end)
					if not ok then
						warn(`[FlowService] hub heartbeat failed: {err}`)
					end
				end
			end
		end
	end)
end

-- Exposed for tests and the PC playtest checklist.
function FlowService.getState(player: Player): FlowState?
	return state[player]
end

DevHook.register("menu", function(player: Player, _arg: any): (boolean, string)
	local ok = FlowService.openMenu(player)
	return ok, if ok then "menu open" else "no profile"
end)
DevHook.register("state", function(player: Player, _arg: any): (boolean, string)
	return true, tostring(FlowService.getState(player))
end)

return FlowService
