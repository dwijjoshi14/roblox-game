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
local TrialEffects = require(script.Parent:WaitForChild("TrialEffects"))
local TrialGrade = require(script.Parent:WaitForChild("TrialGrade"))
local TrialHud = require(script.Parent:WaitForChild("TrialHud"))

local TrialController = {}

local view: TrialHud.View? = nil
local fx: TrialEffects.Effects? = nil
local started = false
local sessionActive = false
local sessionToken = 0
local gameGuiHidden = false
local lastPhase = ""
local currentTrialId = ""
local lastEventId = 0
local lastFlareId = 0
local lowHealthOn = false
local clockOn = false
local cameraKickOn = true
local reduceMotionOn = false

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

local function setPart(name: string): BasePart?
	local set = workspace:FindFirstChild("TrialOneSet")
	if set == nil then
		return nil
	end
	local found = set:FindFirstChild(name, true)
	if found and found:IsA("BasePart") then
		return found
	end
	return nil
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

local function ensureView(): TrialHud.View
	if view == nil then
		view = TrialHud.new(sendAction)
	end
	return view :: TrialHud.View
end

-- Tear the trial session down: hide the HUD, stop effects, restore the grade and
-- stop every trial sound. A later trial can start again on the same objects.
local function stopSession()
	if not sessionActive then
		return
	end
	sessionActive = false
	sessionToken += 1
	if view then
		view:hide()
	end
	if fx then
		fx:stop()
	end
	TrialGrade.restore()
	if clockOn then
		clockOn = false
		AudioDirector.fadeOut("AMB_Trial_Clock_Loop", 0.2)
	end
	if lowHealthOn then
		lowHealthOn = false
		AudioDirector.fadeOut("AMB_Trial_LowHealth_Loop", 0.2)
	end
	AudioDirector.stopAll()
	lastEventId = 0
	lastFlareId = 0
	lastPhase = ""
	currentTrialId = ""
end

function TrialController.start()
	if started then
		return
	end
	started = true

	local function ensureSession()
		if sessionActive then
			return
		end
		sessionActive = true
		sessionToken += 1
		local hud = ensureView()
		if fx == nil then
			fx = TrialEffects.new()
		end
		local effects = fx :: TrialEffects.Effects
		effects:setCameraKick(cameraKickOn and not reduceMotionOn)
		TrialGrade.apply()
		hud:show()
		effects:show()
		hideGameGui()
		lastEventId = 0
		lastFlareId = 0
	end

	local function applyTrialSettings(settings: any)
		if typeof(settings) ~= "table" then
			return
		end
		if typeof(settings.CameraKick) == "boolean" then
			cameraKickOn = settings.CameraKick
		end
		if typeof(settings.ReduceMotion) == "boolean" then
			reduceMotionOn = settings.ReduceMotion
		end
		if fx then
			fx:setCameraKick(cameraKickOn and not reduceMotionOn)
		end
	end

	task.spawn(function()
		local ok, profile = pcall(function()
			return Net.RequestProfile:InvokeServer()
		end)
		if ok and typeof(profile) == "table" and profile.settings then
			applyTrialSettings(profile.settings)
		end
	end)

	Net.SettingChanged.OnClientEvent:Connect(function(key: unknown, value: unknown)
		if key == "CameraKick" and typeof(value) == "boolean" then
			cameraKickOn = value
			if fx then
				fx:setCameraKick(cameraKickOn and not reduceMotionOn)
			end
		elseif key == "ReduceMotion" and typeof(value) == "boolean" then
			reduceMotionOn = value
			if fx then
				fx:setCameraKick(cameraKickOn and not reduceMotionOn)
			end
		end
	end)

	-- The quiet HUD line from the flow layer (after the gold window) shows in the trial toast.
	Net.TrialStart.OnClientEvent:Connect(function(payload: unknown)
		if typeof(payload) == "table" then
			local message = (payload :: any).message
			if typeof(message) == "string" then
				ensureView():say(message)
			end
		end
	end)

	Net.TrialState.OnClientEvent:Connect(function(snapshot: unknown)
		if typeof(snapshot) ~= "table" then
			return
		end
		local data = snapshot :: Net.TrialSnapshot
		if data.closed == true or data.phase == "Idle" then
			stopSession()
			return
		end
		local trialId = data.trialId or "trial-one"
		if trialId ~= currentTrialId then
			if sessionActive then
				stopSession()
			end
			currentTrialId = trialId
		end
		if data.phase ~= lastPhase then
			if data.phase == "Active" then
				lastEventId = 0
				lastFlareId = 0
			end
			lastPhase = data.phase
		end
		ensureSession()
		local hud = view :: TrialHud.View
		local effects = fx :: TrialEffects.Effects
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
			effects:onEvent(data.event, data)
			if data.event == TrialData.Events.Kill then
				AudioDirector.play3D(TrialData.Sounds.SiltAsh, setPart("AshPuff"))
			elseif data.event == TrialData.Events.Flare or data.event == TrialData.Events.Stun then
				-- Warning first, flare blast 0.4 s later, in 3D at the flare burst.
				local token = sessionToken
				task.delay(FLARE_BLAST_DELAY, function()
					if sessionActive and sessionToken == token then
						AudioDirector.play3D(TrialData.Sounds.FlareBlast, setPart("FlareCore") or localPart())
					end
				end)
			end
		end

		local flareId = data.flareId
		if typeof(flareId) == "number" and flareId ~= lastFlareId then
			lastFlareId = flareId
			effects:onFlare(data)
		end
	end)

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if gameProcessed or not sessionActive then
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
