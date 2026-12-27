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
local Net = require(Shared:WaitForChild("Net"))
local Progress = require(Shared:WaitForChild("Progress"))

local RateLimiter = require(script.Parent.Parent:WaitForChild("RateLimiter"))
local FlowSignals = require(script.Parent.Parent:WaitForChild("FlowSignals"))
local DataService = require(script.Parent:WaitForChild("DataService"))

export type FlowState = "Booting" | "Cutscene" | "Menu" | "Playing" | "Hub"
type ContinueMode = "Continue" | "Enter"

local FlowService = {}

local state: { [Player]: FlowState } = {}
local limitBoot = RateLimiter.new(3, 10)
local limitContinue = RateLimiter.new(4, 5)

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
	return {
		route = Flow.route(record.data),
		hasSave = record.data.hasSave == true and Progress.isMeaningful(record.data.progress),
		cutsceneSeen = record.data.cutsceneSeen == true,
		fallback = record.fallback,
		progress = progressCopy(record),
	}
end

local function payload(player: Player, mode: string, saved: boolean, message: string): Net.ContinuePayload?
	local record = DataService.get(player)
	if not record then
		return nil
	end
	local target: ContinueMode = "Enter"
	if mode == "Continue" then
		target = "Continue"
	end
	return {
		ok = true,
		mode = target,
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
local function onBootDone(player: Player)
	local record = DataService.waitFor(player)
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
	end
end

-- The menu asked to enter the line. Server decides the mode from the save.
local function onContinue(player: Player): Net.ContinuePayload?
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
	local mode = Flow.continueMode(record.data) :: ContinueMode
	local message: string = MenuData.Quiet.Fresh
	local now = os.time()
	if mode == "Enter" then
		local fresh = Progress.applyBeat(record.data.progress, "AfterCutscene", now)
		if fresh then
			record.data.progress = fresh
			record.data.hasSave = true
		end
	else
		record.data.progress = Progress.touchSavedAt(record.data.progress, now)
		message = MenuData.Quiet.Resumed
	end
	DataService.touch(player)
	local saved = saveRecord(player)
	if not saved then
		message = MenuData.Quiet.SaveFailed
	end
	setState(player, "Playing")
	FlowSignals.TrialRequested:Fire(player)
	return payload(player, mode, saved, message)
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
	DataService.touch(player)
	local saved = saveRecord(player)
	setState(player, "Playing")
	local start = payload(
		player,
		"Continue",
		saved,
		if saved then MenuData.Quiet.TrialStart else MenuData.Quiet.TrialStartUnsaved
	)
	if start then
		Net.TrialStart:FireClient(player, start)
	end
	FlowSignals.TrialRequested:Fire(player)
end

function FlowService.init()
	Net.BootDone.OnServerEvent:Connect(function(player: Player)
		if not limitBoot.allow(player) then
			return
		end
		task.spawn(onBootDone, player)
	end)

	Net.Continue.OnServerInvoke = function(player: Player): Net.ContinuePayload?
		if not limitContinue.allow(player) then
			return nil
		end
		local ok, result = pcall(onContinue, player)
		if not ok then
			warn(`[FlowService] continue failed: {result}`)
			return nil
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

	-- Hub heartbeat: refresh the save timestamp every 60 seconds while in the hub.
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

return FlowService
