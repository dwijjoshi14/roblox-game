--!strict
--[[
	TrialGrade.luau (client)
	Puts the Trial One carriage and tunnel under the one air rule
	(shared/AirRule.luau, space "Trial"): cold blue ambient, thick fog that grows
	with distance, heavy haze, low colour correction and a soft bloom. The sky
	is hidden inside the tunnel, so the grade, fog and lights carry the world.
	restore() puts the previous lighting back.
--]]

local Lighting = game:GetService("Lighting")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local AirRule = require(Shared:WaitForChild("AirRule"))
local DeviceTier = require(Shared:WaitForChild("DeviceTier"))

local TrialGrade = {}

local applied = false
local restoreProps: { [string]: any } = {}
local oldStyle: any = nil
local oldPriority: any = nil
local created: { Instance } = {}

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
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

	Lighting.Ambient = rgb(air.ambient)
	Lighting.OutdoorAmbient = rgb(air.outdoorAmbient)
	Lighting.Brightness = air.brightness
	Lighting.ClockTime = air.clockTime
	Lighting.GlobalShadows = false
	Lighting.FogEnd = air.fogEnd
	Lighting.FogStart = air.fogStart
	Lighting.FogColor = rgb(air.fogColor)
	Lighting.EnvironmentDiffuseScale = air.diffuse
	Lighting.EnvironmentSpecularScale = air.specular
	pcall(function()
		Lighting.ExposureCompensation = air.exposure
		lightingAny.PrioritizeLightingQuality = true
		lightingAny.LightingStyle = (Enum :: any).LightingStyle.Realistic
	end)

	-- The sky is hidden inside the tunnel and the carriage: no sun, moon or stars.
	-- The Atmosphere haze and the warm tunnel lamps carry the air.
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
	-- Round 10: the trial grade lifts brightness through AirRule like the menu.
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
