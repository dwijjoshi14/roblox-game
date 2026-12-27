--!strict
--[[
	TrialController.luau (client)
	Starts the Trial One interface, sends player actions to the server, and plays
	the local sound cues from shared/TrialData.Sounds through AudioDirector.
	Nothing here decides a number: health, Marks, timer, Silt and saves all come
	from TrialState.
--]]

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local TrialData = require(Shared:WaitForChild("TrialData"))

local AudioDirector = require(script.Parent.Parent:WaitForChild("Audio"):WaitForChild("AudioDirector"))
local TrialGrade = require(script.Parent:WaitForChild("TrialGrade"))
local TrialHud = require(script.Parent:WaitForChild("TrialHud"))

local TrialController = {}

local view: TrialHud.View? = nil
local gameGuiHidden = false
local lastEventId = 0
local lowHealthOn = false
local clockOn = false

local LOW_HEALTH = 30
local FLARE_BLAST_DELAY = 0.4

local EVENT_SOUNDS: { [string]: string } = {
	[TrialData.Events.Start] = TrialData.Sounds.RunStart,
	[TrialData.Events.Wave] = TrialData.Sounds.RunStart,
	[TrialData.Events.FinalWarning] = TrialData.Sounds.GuideAlert,
	[TrialData.Events.Hit] = TrialData.Sounds.Hit,
	[TrialData.Events.Kill] = TrialData.Sounds.Heavy,
	[TrialData.Events.Swing] = TrialData.Sounds.Swing,
	[TrialData.Events.Hurt] = TrialData.Sounds.GuideAlert,
	[TrialData.Events.Flare] = TrialData.Sounds.Warning,
	[TrialData.Events.Stun] = TrialData.Sounds.Message,
	[TrialData.Events.Buy] = TrialData.Sounds.Pickup,
	[TrialData.Events.Error] = TrialData.Sounds.Error,
	[TrialData.Events.Bandage] = TrialData.Sounds.Confirm,
	[TrialData.Events.WaveClear] = TrialData.Sounds.Message,
	[TrialData.Events.Clear] = TrialData.Sounds.Victory,
	[TrialData.Events.Fail] = TrialData.Sounds.Defeat,
	[TrialData.Events.Decline] = TrialData.Sounds.Reward,
	[TrialData.Events.AcceptPatron] = TrialData.Sounds.Confirm,
	[TrialData.Events.Retry] = TrialData.Sounds.Interact,
}

local function localPart(): BasePart?
	local character = Players.LocalPlayer.Character
	if not character then
		return nil
	end
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function hideGameGui()
	if gameGuiHidden then
		return
	end
	gameGuiHidden = true
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	task.spawn(function()
		local gameGui = playerGui:WaitForChild("GameUI", 20)
		if gameGui and gameGui:IsA("ScreenGui") then
			gameGui.Enabled = false
			-- FlowController may switch the scaffold HUD back on after TrialStart; keep it folded
			-- so the trial HUD never stacks on top of the server strip on a small phone.
			gameGui:GetPropertyChangedSignal("Enabled"):Connect(function()
				if gameGui.Enabled then
					gameGui.Enabled = false
				end
			end)
		end
	end)
end

local function sendAction(action: string, value: string?)
	Net.TrialAction:FireServer(action, value)
end

function TrialController.start()
	if view ~= nil then
		return
	end
	local hud = TrialHud.new(sendAction)
	view = hud
	local shown = false

	-- The quiet HUD line from the flow layer (after the gold window) shows in the trial toast.
	Net.TrialStart.OnClientEvent:Connect(function(payload: unknown)
		if typeof(payload) == "table" then
			local message = (payload :: any).message
			if typeof(message) == "string" then
				hud:say(message)
			end
		end
	end)

	Net.TrialState.OnClientEvent:Connect(function(snapshot: unknown)
		if typeof(snapshot) ~= "table" then
			return
		end
		local data = snapshot :: Net.TrialSnapshot
		if not shown then
			shown = true
			TrialGrade.apply()
			hud:show()
			hideGameGui()
		end
		hud:apply(data)

		-- Beds: the clock runs while the trial is active; low health fades in under 30
		-- and out again on heal, clear or fail.
		if data.active and not clockOn then
			clockOn = true
			AudioDirector.fadeIn("AMB_Trial_Clock_Loop", 0.4)
		elseif not data.active and clockOn then
			clockOn = false
			AudioDirector.fadeOut("AMB_Trial_Clock_Loop", 0.5)
		end
		local lowNow = data.active and data.health < LOW_HEALTH
		if lowNow and not lowHealthOn then
			lowHealthOn = true
			AudioDirector.fadeIn("AMB_Trial_LowHealth_Loop", 0.3)
		elseif not lowNow and lowHealthOn then
			lowHealthOn = false
			AudioDirector.fadeOut("AMB_Trial_LowHealth_Loop", 0.5)
		end

		-- Play each cue once when the server event id moves on.
		if data.eventId ~= lastEventId then
			lastEventId = data.eventId
			local soundName = EVENT_SOUNDS[data.event]
			if soundName then
				AudioDirector.play(soundName)
			end
			if data.event == TrialData.Events.Flare then
				-- Warning first, flare blast 0.4 s later, in 3D where the player stands.
				task.delay(FLARE_BLAST_DELAY, function()
					AudioDirector.play3D("SFX_Trial_Flare_Blast", localPart())
				end)
			end
		end
	end)

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if gameProcessed then
			return
		end
		local key = input.KeyCode
		if key == Enum.KeyCode.F then
			sendAction("Swing", nil)
		elseif key == Enum.KeyCode.G then
			sendAction("Flare", nil)
		elseif key == Enum.KeyCode.B then
			sendAction("Bandage", nil)
		elseif key == Enum.KeyCode.K then
			if view then
				view:toggleKiosk()
			end
		elseif key == Enum.KeyCode.T then
			if view then
				view:togglePanel()
			end
		end
	end)
end

return TrialController
