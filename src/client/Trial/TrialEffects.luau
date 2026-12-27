--!strict
--[[
	TrialEffects.luau (client)
	Local feel for Trial One: camera kick, one-frame hit freeze, Silt flash,
	red hurt edges, brief desaturation, flare burst and safety circle.

	Numbers and curves live in shared/TrialFeedback.luau and shared/TrialData.luau.
	This module only turns a Feedback sample into camera and UI properties.
--]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local TrialData = require(Shared:WaitForChild("TrialData"))
local TrialFeedback = require(Shared:WaitForChild("TrialFeedback"))

local FB = TrialData.Feedback

local RENDER_NAME = "TrialFeedbackCamera"

export type Effects = {
	show: (self: Effects) -> (),
	stop: (self: Effects) -> (),
	onEvent: (self: Effects, eventName: string, data: Net.TrialSnapshot) -> (),
	onFlare: (self: Effects, data: Net.TrialSnapshot) -> (),
	setCameraKick: (self: Effects, enabled: boolean) -> (),
	destroy: (self: Effects) -> (),
}

local TrialEffects = {}

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1] * 255, c[2] * 255, c[3] * 255)
end

-- Each trial has its own set folder: the train for Trial One, the platform for Trial Two.
local function setFolder(trialId: string?): Instance?
	return workspace:FindFirstChild(if trialId == "trial-two" then "TrialTwoSet" else "TrialOneSet")
end

local function findSetPart(name: string, trialId: string?): BasePart?
	local set = setFolder(trialId)
	if set == nil then
		return nil
	end
	local found = set:FindFirstChild(name, true)
	if found and found:IsA("BasePart") then
		return found
	end
	return nil
end

local function findFlareLight(trialId: string?): PointLight?
	local set = setFolder(trialId)
	if set == nil then
		return nil
	end
	local found = set:FindFirstChild("FlareLight", true)
	if found and found:IsA("PointLight") then
		return found
	end
	return nil
end

local function findSiltModel(hitId: number, trialId: string?): Model?
	local set = setFolder(trialId)
	if set == nil then
		return nil
	end
	local found = set:FindFirstChild(`Moth{hitId}`)
	if found and found:IsA("Model") then
		return found
	end
	found = set:FindFirstChild(`Silt{hitId}`)
	if found and found:IsA("Model") then
		return found
	end
	found = set:FindFirstChild(`Loam{hitId}`)
	if found and found:IsA("Model") then
		return found
	end
	return nil
end

local function makeEdge(parent: ScreenGui, name: string, position: UDim2, size: UDim2, rotation: number): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.Position = position
	frame.Size = size
	frame.BorderSizePixel = 0
	frame.BackgroundColor3 = rgb(FB.VignetteColor)
	frame.BackgroundTransparency = 1
	frame.Visible = false
	frame.ZIndex = 2
	frame.Parent = parent
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = rotation
	gradient.Color = ColorSequence.new(rgb(FB.VignetteColor))
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	gradient.Parent = frame
	return frame
end

function TrialEffects.new(): Effects
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

	local gui = Instance.new("ScreenGui")
	gui.Name = "TrialFeedbackGui"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 25
	gui.Enabled = false
	gui.Parent = playerGui

	local edges: { Frame } = {
		makeEdge(gui, "VignetteTop", UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.14), 90),
		makeEdge(gui, "VignetteBottom", UDim2.fromScale(0, 0.86), UDim2.fromScale(1, 0.14), 270),
		makeEdge(gui, "VignetteLeft", UDim2.fromScale(0, 0), UDim2.fromScale(0.1, 1), 0),
		makeEdge(gui, "VignetteRight", UDim2.fromScale(0.9, 0), UDim2.fromScale(0.1, 1), 180),
	}

	local goldFlash = Instance.new("Frame")
	goldFlash.Name = "FlareFlash"
	goldFlash.Size = UDim2.fromScale(1, 1)
	goldFlash.BorderSizePixel = 0
	goldFlash.BackgroundColor3 = Color3.fromRGB(255, 214, 130)
	goldFlash.BackgroundTransparency = 1
	goldFlash.Visible = false
	goldFlash.ZIndex = 1
	goldFlash.Parent = gui

	local flash = Instance.new("Highlight")
	flash.Name = "TrialHitFlash"
	flash.FillColor = rgb(FB.HitFlashColor)
	flash.OutlineColor = rgb(FB.HitFlashColor)
	flash.FillTransparency = 1
	flash.OutlineTransparency = 1
	flash.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	flash.Enabled = false
	flash.Parent = workspace

	local desat = Instance.new("ColorCorrectionEffect")
	desat.Name = "TrialHurtDesat"
	desat.Enabled = false
	desat.Brightness = 0
	desat.Contrast = 0
	desat.Saturation = 0
	desat.TintColor = Color3.fromRGB(255, 255, 255)
	desat.Parent = Lighting

	local state = TrialFeedback.new()
	local active = false
	local cameraKickEnabled = true
	local activeTrialId = "trial-one"
	local flareCore: BasePart? = nil
	local flareZone: BasePart? = nil
	local flareLight: PointLight? = nil

	-- Switching trial swaps the set folder; drop any cached parts from the other set.
	local function setActiveTrial(trialId: string?)
		local id = trialId or "trial-one"
		if id ~= activeTrialId then
			activeTrialId = id
			flareCore = nil
			flareZone = nil
			flareLight = nil
		end
	end

	local function refreshFlareParts()
		if flareCore == nil or flareCore.Parent == nil then
			flareCore = findSetPart("FlareCore", activeTrialId)
		end
		if flareZone == nil or flareZone.Parent == nil then
			flareZone = findSetPart("FlareZone", activeTrialId)
		end
		if flareLight == nil or flareLight.Parent == nil then
			flareLight = findFlareLight(activeTrialId)
		end
	end

	local function updateOverlay(sample: TrialFeedback.Sample)
		for _, edge in edges do
			if sample.vignette > 0.01 then
				edge.Visible = true
				edge.BackgroundTransparency = 1 - 0.8 * sample.vignette
			else
				edge.Visible = false
				edge.BackgroundTransparency = 1
			end
		end

		desat.Enabled = sample.desat > 0.01
		desat.Saturation = -FB.HurtDesatAmount * sample.desat

		if sample.flash > 0.01 and flash.Adornee ~= nil then
			flash.Enabled = true
			flash.FillTransparency = 1 - 0.92 * sample.flash
			flash.OutlineTransparency = 1
			if sample.frozen then
				flash.FillTransparency = 0
			end
		else
			flash.Enabled = false
			flash.FillTransparency = 1
		end

		goldFlash.Visible = sample.goldFlash > 0.01
		goldFlash.BackgroundTransparency = 1 - 0.16 * sample.goldFlash

		if sample.flareActive then
			refreshFlareParts()
			if flareCore and flareLight and flareZone then
				local core = sample.flareCore
				local grow = 1.4 + (1 - core) * 3.4
				flareCore.Size = Vector3.new(grow, grow, grow)
				flareCore.Transparency = 1 - core
				flareLight.Brightness = TrialData.Flare.LightKick * sample.flareLight
				flareZone.Transparency = 1 - 0.78 * sample.flareZone
			end
		else
			if flareCore and flareCore.Transparency < 1 then
				flareCore.Transparency = 1
			end
			if flareLight and flareLight.Brightness > 0 then
				flareLight.Brightness = 0
			end
			if flareZone and flareZone.Transparency < 1 then
				flareZone.Transparency = 1
			end
		end
	end

	local function onRender(dt: number)
		if not active then
			return
		end
		local sample = TrialFeedback.step(state, dt, cameraKickEnabled)
		local camera = workspace.CurrentCamera
		if camera and camera.CameraType ~= Enum.CameraType.Scriptable then
			local offset = if cameraKickEnabled
				then CFrame.new(sample.kickX, sample.kickY, 0) * CFrame.Angles(
					sample.kickPitch,
					sample.kickYaw,
					sample.kickRoll
				)
				else CFrame.identity
			camera.CFrame = camera.CFrame * offset
		end
		updateOverlay(sample)
	end

	local effects: Effects

	local function onEvent(eventName: string, data: Net.TrialSnapshot)
		setActiveTrial(data.trialId)
		if eventName == TrialData.Events.Hit or eventName == TrialData.Events.Kill then
			local kill = eventName == TrialData.Events.Kill
			TrialFeedback.onHit(state, kill)
			local id = data.hitId
			if typeof(id) == "number" then
				local model = findSiltModel(id, activeTrialId)
				if model then
					flash.Adornee = model
					flash.Enabled = true
					flash.FillTransparency = 0
				end
			end
		elseif eventName == TrialData.Events.Swing or eventName == TrialData.Events.CloseCall then
			-- A close call gives a small kick and no flash, like a near miss.
			TrialFeedback.onMiss(state)
		elseif eventName == TrialData.Events.Hurt or eventName == TrialData.Events.Fail then
			TrialFeedback.onHurt(state)
		end
	end

	local function onFlare(data: Net.TrialSnapshot)
		setActiveTrial(data.trialId)
		TrialFeedback.onFlare(state)
		refreshFlareParts()
		flash.Adornee = nil
	end

	effects = {
		show = function(_self: Effects)
			if active then
				return
			end
			active = true
			gui.Enabled = true
			refreshFlareParts()
			RunService:BindToRenderStep(RENDER_NAME, Enum.RenderPriority.Camera.Value + 1, onRender)
		end,
		stop = function(_self: Effects)
			if not active then
				return
			end
			active = false
			RunService:UnbindFromRenderStep(RENDER_NAME)
			gui.Enabled = false
			flash.Enabled = false
			flash.Adornee = nil
			desat.Enabled = false
			goldFlash.Visible = false
			goldFlash.BackgroundTransparency = 1
			for _, edge in edges do
				edge.Visible = false
				edge.BackgroundTransparency = 1
			end
			if flareCore then
				flareCore.Transparency = 1
			end
			if flareLight then
				flareLight.Brightness = 0
			end
			if flareZone then
				flareZone.Transparency = 1
			end
			state = TrialFeedback.new()
		end,
		onEvent = function(_self: Effects, eventName: string, data: Net.TrialSnapshot)
			if not active then
				_self:show()
			end
			onEvent(eventName, data)
		end,
		onFlare = function(_self: Effects, data: Net.TrialSnapshot)
			if not active then
				_self:show()
			end
			onFlare(data)
		end,
		setCameraKick = function(_self: Effects, enabled: boolean)
			cameraKickEnabled = enabled
		end,
		destroy = function(_self: Effects)
			_self:stop()
			gui:Destroy()
			flash:Destroy()
			desat:Destroy()
		end,
	}

	return effects
end

return TrialEffects
