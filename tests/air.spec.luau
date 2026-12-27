--!strict
--[[
	Air and sky checks. Runs with Lune:
		lune run tests/air.spec.luau

	Covers the one air rule (cold blue base, one gold source, fog that grows with
	distance, safe phone values), the night sky recipe, the phone fallback, and
	that every scenario space reads its grade from AirRule.
--]]

local fs = require("@lune/fs")

local AirRule = require("../src/shared/AirRule")

local failures = 0

local function check(name: string, condition: boolean)
	if not condition then
		failures += 1
		print(`FAIL {name}`)
	end
end

-- ------------------------------------------------------------ the rule itself

local problems = AirRule.validate()
for _, problem in problems do
	failures += 1
	print(`FAIL air rule: {problem}`)
end
check("air rule validates", #problems == 0)

local expected = { "City", "Harbour", "Interior", "Menu", "Trial", "Tunnel" }
for _, name in expected do
	check(`space {name} exists`, AirRule.Spaces[name] ~= nil)
end
check("six spaces", #AirRule.DepthOrder == #expected)

check("one gold accent is Palette.StarGold", AirRule.GoldHex == "#FFC857")
check("gold rgb matches Palette.StarGold", AirRule.Gold[1] == 255 and AirRule.Gold[2] == 200 and AirRule.Gold[3] == 87)
check("gold hex spells the palette gold", AirRule.GoldHex == "#FFC857")

for name, space in AirRule.Spaces do
	check(`{name} ambient is cold blue`, AirRule.isColdBlue(space.ambient))
	check(`{name} fog grows with distance`, space.fogEnd > space.fogStart)
	check(`{name} has real density and haze`, space.density > 0 and space.haze > 0)
	check(`{name} names one gold source`, type(space.gold) == "string" and #space.gold > 0)
	check(`{name} exposure stays small`, math.abs(space.exposure) <= 1)
end

-- Every scenario space resolves the same way and stays inside safe engine ranges.
for _, name in expected do
	local desktop = AirRule.resolve(name, false)
	check(`{name} desktop is not low tier`, desktop.lowTier == false)
	check(`{name} desktop keeps depth of field`, desktop.dof == true)
	check(`{name} desktop has no SunRays`, desktop.sunRays == false)
	check(`{name} desktop fog grows`, desktop.fogEnd > desktop.fogStart)
	check(`{name} desktop density in safe window`, desktop.density >= 0.05 and desktop.density <= 0.7)
	check(`{name} desktop haze in safe window`, desktop.haze >= 0.2 and desktop.haze <= 3.5)
	check(`{name} desktop bloom is tight`, desktop.bloomThreshold >= 0.8 and desktop.bloomIntensity <= 0.8)

	local phone = AirRule.resolve(name, true)
	check(`{name} phone is low tier`, phone.lowTier == true)
	check(`{name} phone drops depth of field`, phone.dof == false)
	check(`{name} phone drops SunRays`, phone.sunRays == false)
	check(`{name} phone drops clouds`, phone.clouds == false)
	check(`{name} phone air is lighter`, phone.density <= desktop.density and phone.haze <= desktop.haze)
	check(`{name} phone bloom is lighter`, phone.bloomIntensity <= desktop.bloomIntensity)
	check(`{name} phone motes are halved`, phone.motesScale <= 0.5)
	check(`{name} phone drops dust lanes`, phone.dustLanes == 0)
	check(`{name} phone keeps the sky dome layers`, phone.skyLayers >= 3 and phone.skyLayers <= desktop.skyLayers)
	check(`{name} phone keeps the cold base`, AirRule.isColdBlue(phone.ambient))
end

-- ------------------------------------------------------------ the night sky

local sky: any = AirRule.Sky
check("sky has a base dome", sky.dome ~= nil and sky.dome.size > 400)
check("sky dome uses the uploaded nebula image", sky.dome.texture == "Nebula")
check("star dome uses the uploaded star field", sky.starDome.texture == "StarField")
check("at least three nebula shells", #sky.shells >= 3)
check("at least two dust lanes", #sky.dustLanes >= 2)
check("constellation has at least six stars", #sky.nodes >= 6)
check("constellation has at least six lines", #sky.links >= 6)
check("sky drifts slowly", sky.drift.yaw > 0 and sky.drift.yaw <= 0.03)
check("accent star is the only gold star", sky.nodes[sky.accentStar].gold == true)
check("accent line is the only gold line", sky.links[sky.accentLink].gold == true)
local goldStars, goldLinks = 0, 0
for _, node in sky.nodes do
	if node.gold == true then
		goldStars += 1
	end
end
for _, link in sky.links do
	if link.gold == true then
		goldLinks += 1
	end
end
check("exactly one gold star", goldStars == 1)
check("exactly one gold line", goldLinks == 1)
check("gold accent uses Palette gold", sky.goldStar[1] == 255 and sky.goldStar[2] == 200 and sky.goldStar[3] == 87)

-- ------------------------------------------------------------ source wiring

local function read(path: string): string
	return fs.readFile(path)
end
local function has(source: string, text: string): boolean
	return string.find(source, text, 1, true) ~= nil
end

local menuScene = read("src/client/Menu/MenuScene.luau")
local menuBackdrop = read("src/client/Menu/MenuBackdrop.luau")
local cutsceneScene = read("src/client/Cutscene/CutsceneScene.luau")
	.. read("src/client/Cutscene/CutsceneSceneBase.luau")
	.. read("src/client/Cutscene/CutsceneSceneCues.luau")
local trialGrade = read("src/client/Trial/TrialGrade.luau")
local trialRide = read("src/client/Trial/TrialRide.luau")
local loadingBuild = read("src/client/Menu/LoadingBuild.luau")

check("menu scene reads AirRule", has(menuScene, 'WaitForChild("AirRule")'))
check("menu scene resolves the Menu space", has(menuScene, 'AirRule.resolve("Menu"'))
check("menu backdrop reads AirRule sky", has(menuBackdrop, "AirRule.Sky"))
check("menu backdrop builds the nebula dome", has(menuBackdrop, "skyShell") and has(menuBackdrop, "shellTexture"))
check("menu backdrop builds dust lanes", has(menuBackdrop, "DustLane"))
check("menu backdrop builds the gold accent", has(menuBackdrop, "GoldStar") and has(menuBackdrop, "GoldLine"))
check("cutscene scene reads AirRule", has(cutsceneScene, 'WaitForChild("AirRule")'))
check("trial grade reads AirRule", has(trialGrade, 'WaitForChild("AirRule")'))
check("trial ride adds carriage glass condensation", has(trialRide, "Condensation"))
check("trial ride adds drifting dust motes", has(trialRide, "DustMotes"))
check("trial ride pulses the far tunnel light", has(trialRide, "TunnelLightFar"))
check("loading sky adds dust lanes", has(loadingBuild, "DustLane"))
check("no scene turns on SunRays", not has(menuScene, "SunRaysEffect") and not has(cutsceneScene, "SunRaysEffect"))

if failures > 0 then
	print(`air spec: {failures} FAILED`)
	error("air spec failed")
end
print("air spec: ALL CHECKS PASSED")
