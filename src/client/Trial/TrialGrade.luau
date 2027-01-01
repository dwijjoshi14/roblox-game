--!strict
--[[
	TrialGrade.luau (client)
	Puts the Trial One carriage and tunnel under the one air rule
	(shared/AirRule.luau, space "Trial"): cold blue ambient, thick fog that grows
	with distance, heavy haze, low colour correction and a soft bloom. The sky
	is hidden inside the tunnel, so the grade, fog and lights carry the world.
	restore() puts the previous lighting back.

	Round 120 TRL-02: the same grade path also carries the Trial Two heat
	grade. While the fire front is close, setHeat(level) shows a warm orange
	tint at the four screen edges. TrialController drives it and keeps it at
	zero on the LOW Effects Quality tier. restore() removes it cleanly.
--]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local AirRule = require(Shared:WaitForChild("AirRule"))
local DeviceTier = require(Shared:WaitForChild("DeviceTier"))

local TrialGrade = {}

local applied = false
local restoreProps: { [string]: any } = {}
local oldStyle: any = nil
local oldPriority: any = nil
local created: { Instance } = {}

local HEAT_COLOR = Color3.fromRGB(255, 124, 42)
local HEAT_MAX_ALPHA = 0.30
local heatGui: ScreenGui? = nil
local heatEdges: { Frame } = {}
local heatShown = -1

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

local function makeHeatEdge(parent: ScreenGui, name: string, position: UDim2, size: UDim2, rotation: number): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.Position = position
	frame.Size = size
	frame.BorderSizePixel = 0
	frame.BackgroundColor3 = HEAT_COLOR
	frame.BackgroundTransparency = 1
	frame.Visible = false
	frame.ZIndex = 1
	frame.Parent = parent
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = rotation
	gradient.Color = ColorSequence.new(HEAT_COLOR)
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	gradient.Parent = frame
	return frame
end

local function ensureHeatGui(): ScreenGui?
	if heatGui ~= nil and heatGui.Parent ~= nil then
		return heatGui
	end
	local player = Players.LocalPlayer
	if player == nil then
		return nil
	end
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	if playerGui == nil then
		return nil
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "TrialHeatGrade"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 24
	gui.IgnoreGuiInset = true
	gui.Parent = playerGui
	heatGui = gui
	heatEdges = {
		makeHeatEdge(gui, "HeatTop", UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.14), 90),
		makeHeatEdge(gui, "HeatBottom", UDim2.fromScale(0, 0.86), UDim2.fromScale(1, 0.14), 270),
		makeHeatEdge(gui, "HeatLeft", UDim2.fromScale(0, 0), UDim2.fromScale(0.12, 1), 0),
		makeHeatEdge(gui, "HeatRight", UDim2.fromScale(0.88, 0), UDim2.fromScale(0.12, 1), 180),
	}
	return gui
end

local function paintLighting(air: any)
	local lightingAny: any = Lighting
	lightingAny.Ambient = rgb(air.ambient)
	lightingAny.OutdoorAmbient = rgb(air.outdoorAmbient)
	lightingAny.Brightness = air.brightness
	lightingAny.ClockTime = air.clockTime
	lightingAny.GlobalShadows = false
	lightingAny.FogEnd = air.fogEnd
	lightingAny.FogStart = air.fogStart
	lightingAny.FogColor = rgb(air.fogColor)
	lightingAny.EnvironmentDiffuseScale = air.diffuse
	lightingAny.EnvironmentSpecularScale = air.specular
	pcall(function()
		lightingAny.ExposureCompensation = air.exposure
		lightingAny.PrioritizeLightingQuality = true
		lightingAny.LightingStyle = (Enum :: any).LightingStyle.Realistic
	end)
end

-- Round 120: warm tint at the four screen edges while the fire is close.
-- level 0 hides it; level 1 is HEAT_MAX_ALPHA at the outer edge of each frame.
function TrialGrade.setHeat(level: number): ()
	local clamped = math.clamp(level, 0, 1)
	local rounded = math.floor(clamped * 50 + 0.5) / 50
	if rounded == heatShown then
		return
	end
	if rounded <= 0.001 then
		heatShown = 0
		for _, edge in heatEdges do
			edge.Visible = false
			edge.BackgroundTransparency = 1
		end
		return
	end
	local gui = ensureHeatGui()
	if gui == nil then
		return
	end
	heatShown = rounded
	local alpha = 1 - math.clamp(rounded * HEAT_MAX_ALPHA, 0, 0.45)
	for _, edge in heatEdges do
		edge.Visible = true
		edge.BackgroundTransparency = alpha
	end
end

function TrialGrade.reapply()
	if not applied then
		return
	end
	paintLighting(AirRule.resolve("Trial", DeviceTier.isLowTier()))
end

function TrialGrade.apply()
	if applied then
		return
	end
	applied = true
	local air = AirRule.resolve("Trial", DeviceTier.isLowTier())
	local lightingAny: any = Lighting
	for _, prop in
		{
			"Ambient",
			"OutdoorAmbient",
			"Brightness",
			"ClockTime",
			"FogEnd",
			"FogStart",
			"FogColor",
			"EnvironmentDiffuseScale",
			"EnvironmentSpecularScale",
			"ExposureCompensation",
			"GlobalShadows",
		}
	do
		restoreProps[prop] = lightingAny[prop]
	end
	oldStyle = lightingAny.LightingStyle
	oldPriority = lightingAny.PrioritizeLightingQuality

	paintLighting(air)

	-- The sky is hidden inside the tunnel and the carriage: no sun, moon or stars.
	local sky = Instance.new("Sky")
	sky.Name = "TrialSky"
	sky.StarCount = 0
	sky.CelestialBodiesShown = false
	sky.Parent = Lighting
	table.insert(created, sky)

	local atmosphere = Instance.new("Atmosphere")
	atmosphere.Name = "TrialAtmosphere"
	atmosphere.Density = air.density
	atmosphere.Offset = air.offset
	atmosphere.Color = rgb(air.airColor)
	atmosphere.Decay = rgb(air.decay)
	atmosphere.Glare = air.glare
	atmosphere.Haze = air.haze
	pcall(function()
		atmosphere.StartDistance = air.startDistance
	end)
	atmosphere.Parent = Lighting
	table.insert(created, atmosphere)

	local correction = Instance.new("ColorCorrectionEffect")
	correction.Name = "TrialGrade"
	correction.Brightness = air.gradeBrightness
	correction.Contrast = air.contrast
	correction.Saturation = air.saturation
	correction.TintColor = rgb(air.tint)
	correction.Parent = Lighting
	table.insert(created, correction)

	local bloom = Instance.new("BloomEffect")
	bloom.Name = "TrialBloom"
	bloom.Intensity = air.bloomIntensity
	bloom.Size = air.bloomSize
	bloom.Threshold = air.bloomThreshold
	bloom.Parent = Lighting
	table.insert(created, bloom)
end

function TrialGrade.restore()
	-- Round 120: the heat edge overlay always leaves with the trial grade.
	heatShown = -1
	for _, edge in heatEdges do
		edge.Visible = false
		edge.BackgroundTransparency = 1
	end
	heatEdges = {}
	if heatGui ~= nil then
		heatGui:Destroy()
		heatGui = nil
	end
	if not applied then
		return
	end
	applied = false
	for _, instance in created do
		instance:Destroy()
	end
	table.clear(created)
	local lightingAny: any = Lighting
	for prop, value in restoreProps do
		lightingAny[prop] = value
	end
	table.clear(restoreProps)
	pcall(function()
		lightingAny.LightingStyle = oldStyle
		lightingAny.PrioritizeLightingQuality = oldPriority
	end)
end

return TrialGrade
