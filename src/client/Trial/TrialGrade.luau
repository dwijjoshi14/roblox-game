--!strict
--[[
	TrialGrade.luau (client)
	Puts the Trial One set under the same night grade as the cutscene: cold ambient,
	Atmosphere haze, low colour correction and a soft bloom. Values come from
	CutsceneData.Grade so the two scenes stay in step. restore() puts the previous
	lighting back.
--]]

local Lighting = game:GetService("Lighting")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local CutsceneData = require(Shared:WaitForChild("CutsceneData"))

local TrialGrade = {}

local GRADE = CutsceneData.Grade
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

	Lighting.Ambient = rgb(GRADE.Ambient)
	Lighting.OutdoorAmbient = rgb(GRADE.OutdoorAmbient)
	Lighting.Brightness = GRADE.Brightness
	Lighting.ClockTime = GRADE.CloudClockTime
	Lighting.GlobalShadows = false
	Lighting.FogEnd = 520
	Lighting.FogStart = GRADE.StartDistance.City
	Lighting.FogColor = Color3.fromRGB(10, 18, 32)
	Lighting.EnvironmentDiffuseScale = GRADE.EnvironmentDiffuseScale
	Lighting.EnvironmentSpecularScale = GRADE.EnvironmentSpecularScale
	pcall(function()
		Lighting.ExposureCompensation = GRADE.ExposureCompensation
		lightingAny.PrioritizeLightingQuality = true
		if GRADE.LightingStyle == "Realistic" then
			lightingAny.LightingStyle = (Enum :: any).LightingStyle.Realistic
		end
	end)

	-- Sky without sun or moon: the Atmosphere and the Sky glow set the mood, and the
	-- wet floor has something cold to reflect.
	local sky = Instance.new("Sky")
	sky.Name = "TrialSky"
	sky.StarCount = 3000
	sky.CelestialBodiesShown = false
	sky.Parent = Lighting
	table.insert(created, sky)

	local atmosphere = Instance.new("Atmosphere")
	atmosphere.Name = "TrialAtmosphere"
	atmosphere.Density = GRADE.Atmosphere.Density
	atmosphere.Offset = GRADE.AtmosphereOffset.City
	atmosphere.Color = rgb(GRADE.Atmosphere.Color)
	atmosphere.Decay = rgb(GRADE.Atmosphere.Decay)
	atmosphere.Glare = GRADE.Atmosphere.Glare
	atmosphere.Haze = GRADE.Atmosphere.Haze
	pcall(function()
		atmosphere.StartDistance = GRADE.StartDistance.City
	end)
	atmosphere.Parent = Lighting
	table.insert(created, atmosphere)

	local correction = Instance.new("ColorCorrectionEffect")
	correction.Name = "TrialGrade"
	correction.Brightness = 0
	correction.Contrast = GRADE.Contrast
	correction.Saturation = GRADE.Saturation
	correction.TintColor = rgb(GRADE.Tint)
	correction.Parent = Lighting
	table.insert(created, correction)

	local bloom = Instance.new("BloomEffect")
	bloom.Name = "TrialBloom"
	bloom.Intensity = GRADE.Bloom.Intensity
	bloom.Size = GRADE.Bloom.Size
	bloom.Threshold = GRADE.Bloom.Threshold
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
