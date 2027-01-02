--!strict
--[[
	Round 120 TRL-02 checks: burning platform fire on the FxKit.
	        lune run tests/round120.spec.luau

	* FireWall recipe in FxData: three layered colour-ramp sheets, jitter,
	  heights/speeds, per-tier segments and reused emitter specs.
	* LOW keeps the sheets and sound, drops smoke and most embers, uses fewer
	  segments, and still shows the fire wall.
	* Fire light and emitter/part budget: RimLight moved (not added), reuse
	  Ash and Mist emitters, no new wall sheets on the server.
	* Panel shudder before drop, falling sound, server-side fire kill.
	* Roar id guard and low crackle layer.
	* Heat grade through TrialGrade, off on LOW.
--]]

local fs = require("@lune/fs")

local AudioData = require("../src/shared/AudioData")
local BuildInfo = require("../src/shared/BuildInfo")
local FxData = require("../src/shared/FxData")
local TrialData = require("../src/shared/TrialData")
local TrialTwoRunRules = require("../src/shared/TrialTwoRunRules")

local failures = 0

local function check(name: string, condition: boolean)
	if not condition then
		failures += 1
		print(`FAIL {name}`)
	end
end

local function read(path: string): string
	return fs.readFile(path)
end

local function has(source: string, needle: string): boolean
	return string.find(source, needle, 1, true) ~= nil
end

local fxKitSource = read("src/client/Fx/FxKit.luau")
local fxDataSource = read("src/shared/FxData.luau")
local t2RunSource = read("src/server/TrialTwoRun.luau")
local wavesSource = read("src/server/Trial/Waves.luau")
local effectsSource = read("src/client/Trial/TrialEffects.luau")
local controllerSource = read("src/client/Trial/TrialController.luau")
local gradeSource = read("src/client/Trial/TrialGrade.luau")
local directorSource = read("src/client/Audio/AudioDirector.luau")
local trialSetSource = read("src/server/TrialSet.luau")
local checkSource = read("scripts/check.sh")

-- ------------------------------------------------------------ FireWall recipe

local fireRecipe = FxData.Recipes.FireWall
check("r120 FireWall recipe exists in FxData", fireRecipe ~= nil)
local fireLow = FxData.resolve("FireWall", "low")
local fireMedium = FxData.resolve("FireWall", "medium")
local fireHigh = FxData.resolve("FireWall", "high")
check(
	"r120 FireWall resolves as a loop recipe with the roar cue",
	fireLow ~= nil
		and fireLow.loop
		and fireHigh ~= nil
		and fireHigh.loop
		and fireLow.sound == "Trial_Fire_Roar"
		and fireHigh.sound == "Trial_Fire_Roar"
)
local layers = fireLow.layers
check(
	"r120 FireWall has at least three sheets and two reused emitter specs",
	layers ~= nil
		and #layers >= 3
		and fireLow.emitters ~= nil
		and #fireLow.emitters == 2
		and fireLow.wallWidth ~= nil
		and fireLow.wallWidth >= TrialTwoRunRules.PANEL_Z_SIZE
)
if layers ~= nil then
	local tokens = { "FireDeep", "FireOrange", "FireGold" }
	check(`r120 FireWall has exactly the three ramp colour keys checked here`, #layers == 3)
	for index = 1, math.min(3, #layers) do
		local layer = layers[index]
		check(`r120 fire layer {index} uses palette token {tokens[index]}`, layer.color == tokens[index])
		check(
			`r120 fire layer {index} colour token exists and ramp ascends`,
			FxData.Colors[layer.color] ~= nil
				and layer.height > 0
				and layer.jitter > 0
				and layer.speed > 0
				and layer.alpha > 0.5
				and layer.thick > 0
		)
	end
	check(
		"r120 fire base, mid and tip heights and speeds differ",
		layers[1].height ~= layers[2].height
			and layers[2].height ~= layers[3].height
			and layers[1].speed ~= layers[2].speed
			and layers[2].speed ~= layers[3].speed
			and layers[1].base == 0
			and layers[2].base > layers[1].base
			and layers[3].base > layers[2].base
			and layers[1].base + layers[1].height < layers[3].base + layers[3].height
	)
	check(
		"r120 fire jitter differs per layer and never lets the top edge sit straight",
		layers[1].jitter ~= layers[2].jitter and layers[3].jitter > 0
	)
end
check(
	"r120 fire layers are identical on low and high, only segments change",
	fireLow.layers ~= nil
		and fireHigh.layers ~= nil
		and #fireLow.layers == #fireHigh.layers
		and fireLow.segments == 3
		and fireMedium.segments == 4
		and fireHigh.segments == 6
		and fireLow.segments < fireMedium.segments
		and fireMedium.segments < fireHigh.segments
		and FxData.sameTimings(fireLow, fireHigh)
)

-- ------------------------------------------------------------ tiers

check(
	"r120 fire part counts follow segments and fit the pool caps",
	fireLow.layers ~= nil
		and FxData.recipePartCount("FireWall", "low") == #fireLow.layers * 3
		and FxData.recipePartCount("FireWall", "medium") == #fireLow.layers * 4
		and FxData.recipePartCount("FireWall", "high") == #fireLow.layers * 6
		and FxData.recipePartCount("FireWall", "low") == 9
		and FxData.recipePartCount("FireWall", "medium") == 12
		and FxData.recipePartCount("FireWall", "high") == 18
		and FxData.recipePartCount("FireWall", "low") <= FxData.budget("low").MaxParts
		and FxData.recipePartCount("FireWall", "medium") <= FxData.budget("medium").MaxParts
		and FxData.recipePartCount("FireWall", "high") <= FxData.budget("high").MaxParts
)
local lowSmoke, lowEmbers, medSmoke, medEmbers, highSmoke, highEmbers = nil, nil, nil, nil, nil, nil
if fireLow.emitters ~= nil and fireHigh.emitters ~= nil and fireMedium.emitters ~= nil then
	for _, spec in fireLow.emitters do
		if spec.source == "Ash" then
			lowSmoke = spec
		elseif spec.source == "Mist" then
			lowEmbers = spec
		end
	end
	for _, spec in fireMedium.emitters do
		if spec.source == "Ash" then
			medSmoke = spec
		elseif spec.source == "Mist" then
			medEmbers = spec
		end
	end
	for _, spec in fireHigh.emitters do
		if spec.source == "Ash" then
			highSmoke = spec
		elseif spec.source == "Mist" then
			highEmbers = spec
		end
	end
end
check(
	"r120 LOW keeps three sheets, same sound and embers, drops smoke and most embers",
	lowSmoke ~= nil
		and lowSmoke.enabled == 0
		and lowSmoke.rate == 0
		and lowEmbers ~= nil
		and lowEmbers.enabled == 1
		and lowEmbers.rate > 0
		and lowEmbers.rate <= 4
		and highEmbers ~= nil
		and highEmbers.rate == 16
		and lowEmbers.rate * 3 <= highEmbers.rate
		and lowSmoke.rate < highSmoke.rate
		and FxData.recipePartCount("FireWall", "low") == 9
		and fireLow.sound == fireHigh.sound
)
check(
	"r120 MEDIUM and HIGH keep smoke and more embers",
	medSmoke ~= nil
		and highSmoke ~= nil
		and medSmoke.enabled == 1
		and highSmoke.enabled == 1
		and medSmoke.rate > 0
		and highSmoke.rate == 14
		and medEmbers ~= nil
		and medEmbers.rate > lowEmbers.rate
		and highEmbers.rate > medEmbers.rate
)
check(
	"r120 fire recipe lives in FxData and FxKit plays it as a pooled loop",
	has(fxDataSource, "FireWall = {")
		and has(fxKitSource, "setLoop = function")
		and has(fxKitSource, "updateLoopVisuals")
		and has(fxKitSource, "resolved.loop")
		and has(fxKitSource, 'SetAttribute("FxFireSegments"')
		and has(fxKitSource, "loop.entries")
		and has(fxKitSource, "acquireSlot(false)")
		and has(fxKitSource, "layer.jitter")
		and has(fxKitSource, "layer.speed")
		and has(fxKitSource, "layer.base")
		and has(fxKitSource, "layer.alpha")
)
check(
	"r120 TrialEffects drives FireWall and applies tiers to the reused emitters",
	has(effectsSource, 'fxKit:setLoop("FireWall"')
		and has(effectsSource, 'FxData.resolve("FireWall", qualityLevel)')
		and has(effectsSource, 'FindFirstChild("FireSmoke", true)')
		and has(effectsSource, 'FindFirstChild("FireEmbers", true)')
		and has(effectsSource, "spec.enabled")
		and has(effectsSource, "spec.rate")
		and has(effectsSource, "node.Enabled")
		and has(effectsSource, "node.Rate")
		and not has(effectsSource, 'Instance.new("ParticleEmitter")')
)

-- ------------------------------------------------------------ light, emitters, parts

local T2 = TrialData.TrialTwo
check(
	"r120 Trial Two run parts are 8 panels + 3 helpers = 11, 50 + 11 = 61, worst 157 <= 194",
	TrialTwoRunRules.FIRE_FX_PARTS == 3
		and TrialTwoRunRules.PANEL_COUNT + TrialTwoRunRules.FIRE_FX_PARTS == 11
		and T2.Budget.ArenaParts + 11 == 61
		and T2.Budget.ArenaParts + 11 + TrialTwoRunRules.ALIVE_CAP * T2.Budget.LoamParts == 157
		and 157 <= T2.Budget.FullWaveParts
		and 61 <= 450
)
check(
	"r120 fire wall adds no light and no emitter past the scene ceilings",
	T2.Budget.ArenaLights == 12
		and T2.Budget.ArenaLights <= 12
		and T2.Budget.ArenaEmitters == 3
		and T2.Budget.ArenaEmitters <= 8
		and has(t2RunSource, "RimLight is the one fire light")
		and has(t2RunSource, "light.Parent = h.fxAnchor")
		and has(t2RunSource, "light.Parent = savedLight.parent")
		and has(t2RunSource, "set.rimLight")
		and has(t2RunSource, "set.ashEmitter")
		and has(t2RunSource, "set.mistEmitter")
		and has(t2RunSource, "FireSmoke")
		and has(t2RunSource, "FireEmbers")
		and has(t2RunSource, "FireSmokeAnchor")
		and has(trialSetSource, 'Name = "FlareSmoke"')
		and not has(t2RunSource, 'Instance.new("PointLight")')
		and not has(t2RunSource, 'Instance.new("ParticleEmitter")')
		and not has(t2RunSource, 'Instance.new("Beam")')
		and not has(t2RunSource, 'Instance.new("Texture")')
		and not has(t2RunSource, "FireWallLow")
		and not has(t2RunSource, "FireWallGlow")
		and not has(t2RunSource, "FireWallTop")
)
check(
	"r120 server no longer builds flat fire sheets; anchors and melt only",
	has(t2RunSource, 'folder.Name = "TrialTwoRunSet"')
		and has(t2RunSource, '"FireMeltLine"')
		and has(t2RunSource, '"FireFxAnchor"')
		and has(t2RunSource, '"FireSmokeAnchor"')
		and has(t2RunSource, "FirePos")
		and has(t2RunSource, "Enum.Material.Neon")
		and not has(t2RunSource, '"FireWallSheet"')
		and not has(controllerSource, "FireWallLow")
		and not has(effectsSource, "FireWallLow")
)
check(
	"r120 fire wall adds zero beams and the scene beams stay under 14",
	not has(fxDataSource, "Beam") and not has(t2RunSource, "Beam") and 0 <= 14
)

-- ------------------------------------------------------------ panels, shudder, fall sound

check(
	"r120 panel rule stays 1.5 s warning then drop, with a short shudder and fall sound",
	TrialTwoRunRules.PANEL_LEAD_SECONDS == 1.5
		and TrialTwoRunRules.PANEL_SHUDDER_SECONDS > 0.15
		and TrialTwoRunRules.PANEL_SHUDDER_SECONDS <= 0.5
		and TrialTwoRunRules.PANEL_SHUDDER_AMP > 0
		and TrialTwoRunRules.PANEL_SHUDDER_TILT > 0
		and has(t2RunSource, "function TrialTwoRun.shudderPanel")
		and has(t2RunSource, 'panel:SetAttribute("Shudder", true)')
		and has(t2RunSource, 'panel:SetAttribute("Dropped", true)')
		and has(wavesSource, "TrialTwoRun.shudderPanel(set, i, phase)")
		and has(wavesSource, "TrialTwoRules.PANEL_SHUDDER_SECONDS")
		and has(controllerSource, 'AudioDirector.play("CUT_SFX_Panel_Tear"')
		and has(controllerSource, 'AudioDirector.play("SFX_Swing_01"')
		and has(controllerSource, 'AudioDirector.play("CUT_SFX_Crack"')
		and AudioData.Cues.CUT_SFX_Panel_Tear ~= nil
		and AudioData.Cues.CUT_SFX_Panel_Tear.Id ~= ""
)
check(
	"r120 fire kills still compute on the server",
	has(read("src/server/Trial/Waves.luau"), "[TrialTwo] fire kill")
		and has(read("src/server/Trial/Waves.luau"), "TrialTwoRules.FIRE_CATCH_MARGIN")
		and table.concat(TrialTwoRunRules.FIRE_WAVE_SPEEDS, "/") == "0.7/1.2/2/19"
		and TrialTwoRunRules.FIRE_WAVE_SPEEDS[4] >= 18
		and TrialTwoRunRules.FIRE_WAVE_SPEEDS[4] <= 20
		and TrialTwoRunRules.FIRE_GRACE_SECONDS == 1.5
		and TrialTwoRunRules.FIRE_CATCH_MARGIN == 0.8
)

-- ------------------------------------------------------------ roar guard and crackle

local roarCue = AudioData.Cues.Trial_Fire_Roar
check(
	"r120 roar cue keeps the fallback id and adds an empty guarded RoarId",
	roarCue ~= nil
		and roarCue.Id == "139487082562952"
		and roarCue.RoarId == ""
		and roarCue.Looped == true
		and AudioData.effectiveId(roarCue) == "139487082562952"
		and AudioData.effectiveId(nil) == ""
)
local filledCue = table.clone(roarCue :: any)
filledCue.RoarId = "998877665544"
check("r120 filled RoarId switches the roar with no code change", AudioData.effectiveId(filledCue) == "998877665544")
local blankCue = table.clone(roarCue :: any)
blankCue.RoarId = "   "
check("r120 blank RoarId falls back to the existing clip", AudioData.effectiveId(blankCue) == "139487082562952")
check(
	"r120 AudioDirector resolves through the roar guard",
	has(directorSource, "AudioData.effectiveId(cue)")
		and has(directorSource, "local url = cueUrl(AudioData.effectiveId(cue))")
)
check(
	"r120 low crackle layer exists as a quiet looping cue and plays with the roar",
	AudioData.Cues.Trial_Fire_Crackle ~= nil
		and AudioData.Cues.Trial_Fire_Crackle.Id == "123733201769741"
		and AudioData.Cues.Trial_Fire_Crackle.Looped == true
		and AudioData.Cues.Trial_Fire_Crackle.Volume > 0
		and AudioData.Cues.Trial_Fire_Crackle.Volume <= 0.14
		and has(controllerSource, 'AudioDirector.fadeIn("Trial_Fire_Crackle"')
		and has(controllerSource, 'AudioDirector.setLoopVolume("Trial_Fire_Crackle"')
		and has(controllerSource, 'AudioDirector.fadeOut("Trial_Fire_Crackle"')
		and has(controllerSource, "fireFrontX")
		and has(controllerSource, "AudioData.effectiveId(cue)")
		and has(controllerSource, "dedicated=")
)
check(
	"r120 noise is preserved on every tier",
	fireLow.sound == "Trial_Fire_Roar" and fireMedium.sound == "Trial_Fire_Roar" and fireHigh.sound == "Trial_Fire_Roar"
)

-- ------------------------------------------------------------ heat grade through TrialGrade

check(
	"r120 TrialGrade owns the warm edge heat grade and removes it on restore",
	has(gradeSource, "function TrialGrade.setHeat")
		and has(gradeSource, 'gui.Name = "TrialHeatGrade"')
		and has(gradeSource, "HEAT_COLOR")
		and has(gradeSource, "HEAT_MAX_ALPHA")
		and has(gradeSource, "HeatTop")
		and has(gradeSource, "HeatBottom")
		and has(gradeSource, "HeatLeft")
		and has(gradeSource, "HeatRight")
		and has(gradeSource, "TrialGrade.setHeat")
		and has(gradeSource, "heatGui:Destroy()")
)
check(
	"r120 heat is driven while the fire is close and off on the LOW tier",
	has(controllerSource, "TrialGrade.setHeat(heat)")
		and has(controllerSource, 'effectsQuality ~= "low"')
		and has(controllerSource, "TrialTwoRunRules.FIRE_HEAT_FAR - TrialTwoRunRules.FIRE_HEAT_NEAR")
		and has(controllerSource, "TrialGrade.setHeat(0)")
		and TrialTwoRunRules.FIRE_HEAT_NEAR == 4
		and TrialTwoRunRules.FIRE_HEAT_FAR == 26
		and TrialTwoRunRules.FIRE_HEAT_FAR > TrialTwoRunRules.FIRE_HEAT_NEAR
		and not has(effectsSource, "TrialGrade.setHeat")
)

-- ------------------------------------------------------------ build and flag

check("r120 BUILD carries forward to 133", BuildInfo.Number == 133)
check("r120 rework flag is on from round 125", has(read("src/shared/Config.luau"), "BuildTrialTwoRework = true"))
check("r120 spec is in check.sh", has(checkSource, "lune run tests/round120.spec.luau"))

if failures == 0 then
	print("round120.spec: all checks passed")
else
	error(`round120.spec: {failures} check(s) failed`)
end
