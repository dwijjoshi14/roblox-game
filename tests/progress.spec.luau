--!strict
--[[
	Headless check of the loading, menu and checkpoint flow. Runs with Lune:
		lune run tests/progress.spec.luau

	Covers shared/Progress.luau (save schema, autosave beats, empty-save guard),
	shared/Flow.luau (first join vs later join, cutscene once), shared/MenuData.luau
	(the exact menu and loading copy), and a light source check of the new client
	modules: no invented asset ids, touch targets, and the boot gate in front of the
	cutscene.
--]]

local fs = require("@lune/fs")

local Flow = require("../src/shared/Flow")
local LoadingLayout = require("../src/client/Menu/LoadingLayout")
local MenuData = require("../src/shared/MenuData")
local Progress = require("../src/shared/Progress")

local failures = 0

local function check(name: string, condition: boolean)
	if not condition then
		failures += 1
		print(`FAIL {name}`)
	end
end

-- 1. Empty save and the "meaningful" rule.
local empty = Progress.empty()
check("empty checkpoint", empty.checkpoint == "")
check("empty chapter is 1", empty.chapter == 1)
check("empty health is 100", empty.health == Progress.MaxHealth)
check("empty unlocked is {1}", #empty.unlockedChapters == 1 and empty.unlockedChapters[1] == 1)
check("empty is not meaningful", Progress.isMeaningful(empty) == false)
check("nil is not meaningful", Progress.isMeaningful(nil) == false)

-- 2. Sanitize clamps and rejects garbage.
local dirty = Progress.sanitize({
	chapter = 99,
	checkpoint = "hacked",
	marks = -50,
	health = 900,
	gifts = { "gift_a", "gift_a", 7, "", "gift_b" },
	unlockedChapters = { 2, 2, 0, 99, 1 },
	savedAt = -10,
})
check("sanitize chapter clamp", dirty.chapter == Progress.MaxChapter)
check("sanitize unknown checkpoint cleared", dirty.checkpoint == "")
check("sanitize marks clamp", dirty.marks == 0)
check("sanitize health clamp", dirty.health == Progress.MaxHealth)
check(
	"sanitize gifts unique and typed",
	#dirty.gifts == 2 and dirty.gifts[1] == "gift_a" and dirty.gifts[2] == "gift_b"
)
check(
	"sanitize unlocks sorted unique",
	#dirty.unlockedChapters == 2 and dirty.unlockedChapters[1] == 1 and dirty.unlockedChapters[2] == 2
)
check("sanitize savedAt clamp", dirty.savedAt == 0)
check("sanitize nil gives empty", Progress.sanitize(nil).checkpoint == "")

-- 3. Autosave beats: the fixed list and what each one writes.
local beats = { "AfterCutscene", "Wave1", "Wave2", "Wave3", "TrialClear", "HubEnter" }
local expectedCheckpoints = {
	AfterCutscene = "chapter1.start",
	Wave1 = "chapter1.wave1",
	Wave2 = "chapter1.wave2",
	Wave3 = "chapter1.wave3",
	TrialClear = "chapter1.clear",
	HubEnter = "chapter2.hub",
}
local current = Progress.empty()
for _, beat in beats do
	local nextSave = Progress.applyBeat(current, beat, 1700000000 + #beat)
	check(`beat {beat} returns a save`, nextSave ~= nil)
	if nextSave then
		check(`beat {beat} checkpoint id`, nextSave.checkpoint == expectedCheckpoints[beat])
		check(`beat {beat} is meaningful`, Progress.isMeaningful(nextSave))
		check(`beat {beat} savedAt`, nextSave.savedAt > 0)
		current = nextSave
	end
end
check(
	"trial clear unlock is not in chapter 1 starts",
	#Progress.applyBeat(Progress.empty(), "AfterCutscene", 1).unlockedChapters == 1
)
check("trial clear unlocks chapter 2", table.find(current.unlockedChapters, 2) ~= nil)
check("hub enter is chapter 2", current.chapter == 2)
check("unknown beat returns nil", Progress.applyBeat(current, "Bogus", 1) == nil)
check("hub tick is a beat", Progress.isBeat("HubTick"))
check("after cutscene is a beat", Progress.isBeat("AfterCutscene"))
check("bogus is not a beat", Progress.isBeat("SaveOnEveryHit") == false)

-- 4. Hub heartbeat only moves savedAt.
local hubSave = Progress.applyBeat(Progress.empty(), "HubEnter", 100)
local ticked = Progress.touchSavedAt(hubSave, 500)
check("hub tick keeps checkpoint", ticked.checkpoint == hubSave.checkpoint)
check("hub tick keeps chapter", ticked.chapter == hubSave.chapter)
check("hub tick moves savedAt", ticked.savedAt == 500)

-- 5. Never overwrite a real save with an empty one.
local realSave = Progress.applyBeat(Progress.empty(), "Wave2", 200)
realSave.marks = 150
realSave.gifts = { "Gift of the Lamp" }
local kept = Progress.merge(realSave, Progress.empty())
check("empty never overwrites checkpoint", kept.checkpoint == "chapter1.wave2")
check("empty never overwrites marks", kept.marks == 150)
check("empty never overwrites gifts", #kept.gifts == 1)
local fresh = Progress.applyBeat(Progress.empty(), "AfterCutscene", 300)
local replaced = Progress.merge(Progress.empty(), fresh)
check("a real beat replaces an empty save", replaced.checkpoint == "chapter1.start")
local firstSave = Progress.merge(nil, fresh)
check("merge with nil keeps incoming", firstSave.checkpoint == "chapter1.start")

-- 6. Labels.
check("chapter 1 name", Progress.chapterName(1) == "Trial One: Next Stop")
check("chapter 2 name", Progress.chapterName(2) == "Pier Nine")
check("unknown chapter name", Progress.chapterName(42) == "Unknown chapter")
check("empty checkpoint label", Progress.checkpointLabel("") == "Not started")
check("wave checkpoint label", Progress.checkpointLabel("chapter1.wave1") == "Trial One: Wave 1")

-- 7. Flow rules: the cutscene plays once, then the menu.
do
	-- First ever join.
	local first = { cutsceneSeen = false, hasSave = false }
	check("first join routes to cutscene", Flow.route(first) == "Cutscene")
	check("first join has no continue", Flow.canContinue(first) == false)
	check("first join enters the line", Flow.continueMode(first) == "Enter")

	-- Quit mid cutscene: flag still false, save still empty.
	check("quit mid cutscene plays it again", Flow.route({ cutsceneSeen = false, hasSave = false }) == "Cutscene")

	-- Cutscene finished: flag true, Trial One start checkpoint written.
	local afterCutscene = { cutsceneSeen = true, hasSave = true }
	check("after cutscene routes to menu", Flow.route(afterCutscene) == "Menu")
	check("after cutscene can continue", Flow.canContinue(afterCutscene) == true)
	check("after cutscene continues", Flow.continueMode(afterCutscene) == "Continue")

	-- Seen the cutscene but no save: menu with ENTER THE LINE only.
	local seenNoSave = { cutsceneSeen = true, hasSave = false }
	check("seen without save routes to menu", Flow.route(seenNoSave) == "Menu")
	check("seen without save has no continue", Flow.canContinue(seenNoSave) == false)
	check("seen without save enters the line", Flow.continueMode(seenNoSave) == "Enter")

	-- Nil fields are treated as first join.
	check("nil profile routes to cutscene", Flow.route({}) == "Cutscene")
	check("save without cutscene flag does not continue", Flow.canContinue({ hasSave = true }) == false)
end

-- 8. Menu and loading copy.
check("menu title", MenuData.Title == "MERIDIAN")
check("tagline", string.find(MenuData.Tagline, "21:07", 1, true) ~= nil)
check("enter label", MenuData.Buttons.Enter == "ENTER THE LINE")
check("continue label", MenuData.Buttons.Continue == "CONTINUE")
check("ledger label", MenuData.Buttons.Ledger == "THE LEDGER")
check("settings label", MenuData.Buttons.Settings == "SETTINGS")
check("loading lines exist", #MenuData.Loading.Lines >= 4)
check("quiet save failure line mentions progress", string.find(MenuData.Quiet.SaveFailed, "Progress", 1, true) ~= nil)
check("trial start line names trial", string.find(MenuData.Quiet.TrialStart, "TRIAL ONE", 1, true) ~= nil)
for _, line in MenuData.Loading.Lines do
	check(`loading line short: {line}`, #line <= 60)
end

-- 9. Source checks for the new client modules and the server flow.
local clientSources = {
	"src/client/Menu/LoadingScreen.luau",
	"src/client/Menu/MenuScene.luau",
	"src/client/Menu/MenuUI.luau",
	"src/client/Menu/MenuController.luau",
	"src/client/Controllers/FlowController.luau",
}
local combined = ""
for _, path in clientSources do
	local source = fs.readFile(path)
	combined ..= "\n" .. source
	check(`no invented asset id in {path}`, string.find(source, "rbxassetid://", 1, true) == nil)
	check(`no paid service call in {path}`, string.find(source, "MarketplaceService", 1, true) == nil)
end

local uiSource = fs.readFile("src/client/Menu/MenuUI.luau")
check("menu buttons use the touch target", string.find(uiSource, "Theme.TouchTarget", 1, true) ~= nil)
check("menu supports keyboard and gamepad keys", string.find(uiSource, "ButtonA", 1, true) ~= nil)
check("menu flicker locks gold", string.find(uiSource, "GOLD", 1, true) ~= nil)
check("menu has continue gated on save", string.find(uiSource, "if options.hasSave then", 1, true) ~= nil)

local loadingSource = fs.readFile("src/client/Menu/LoadingScreen.luau")
check("loading has the title", string.find(loadingSource, "MenuData.Loading.Title", 1, true) ~= nil)
check("loading has the single update loop", string.find(loadingSource, "RenderStepped:Connect", 1, true) ~= nil)
check("loading builds from LoadingLayout", string.find(loadingSource, "LoadingLayout.compute", 1, true) ~= nil)
check("loading has one update loop", select(2, string.gsub(loadingSource, "RenderStepped:Connect", "")) == 1)
check("loading has the signal lines", string.find(loadingSource, "SignalLine", 1, true) ~= nil)
check("loading has the progress label", string.find(loadingSource, "LoadingLayout.progressLabel", 1, true) ~= nil)

local layoutSource = fs.readFile("src/client/Menu/LoadingLayout.luau")
check("layout has no asset ids", string.find(layoutSource, "rbxassetid://", 1, true) == nil)
check("layout has no roblox globals", string.find(layoutSource, "game:GetService", 1, true) == nil)

-- 10. Loading screen layout fit, frame budget and copy.
local signalLines = MenuData.Loading.Signal
check("signal panel has three lines", #signalLines == 3)
check("signal panel line 1 is the line listening", string.find(signalLines[1], "LINE IS LISTENING", 1, true) ~= nil)
check(
	"signal panel line 3 seats the Watchers",
	string.find(signalLines[3], "WATCHERS", 1, true) ~= nil and string.find(signalLines[3], "SEATS", 1, true) ~= nil
)
check(
	"signal panel line 2 keeps the story line",
	string.find(signalLines[2], "SHE COUNTED THE WINDOWS.", 1, true) ~= nil
)
for _, line in signalLines do
	check(`signal panel line short: {line}`, #line <= 90)
end
check("serial is NOCTURNE", MenuData.Loading.Serial == "NOCTURNE")
check("twelve roman numerals", #MenuData.Loading.Numerals == 12 and MenuData.Loading.Numerals[1] == "XII")
check("phase loading line", MenuData.Loading.Phase.Loading == "LOADING THE WORLD LINE")
check("phase opening line", MenuData.Loading.Phase.Opening == "OPENING THE LINE")
check("phase ready line", MenuData.Loading.Phase.Ready == "READY")
check(
	"progress label format",
	LoadingLayout.progressLabel(MenuData.Loading.Phase.Loading, 0.87) == "[ LOADING THE WORLD LINE 87% ]"
)
-- Pass 5: the floating bracketed sky lines are gone from the hub scene (station
-- signage only), and the loading screen stays fully opaque behind its star tile.
local backdropSource = fs.readFile("src/client/Menu/MenuBackdrop.luau")
local buildSource = fs.readFile("src/client/Menu/LoadingBuild.luau")
check("menu sky has no floating text lines", string.find(backdropSource, "SystemLine", 1, true) == nil)
check("loading field stays opaque", string.find(buildSource, "field.BackgroundTransparency = 0", 1, true) ~= nil)

local planTotal = LoadingLayout.frameCount()
check(`frame plan within budget ({planTotal})`, planTotal <= LoadingLayout.FrameBudget)
check("frame budget is 130", LoadingLayout.FrameBudget == 130)
for _, size in { { 568, 320 }, { 390, 844 } } do
	local label = `loading {size[1]}x{size[2]}`
	local layout = LoadingLayout.compute(size[1], size[2], signalLines)
	local problems = LoadingLayout.problems(layout, label, signalLines)
	check(`${label} fits ({#problems} problems)`, #problems == 0)
	for _, problem in problems do
		print(`  {problem}`)
	end
end
check("568x320 is compact", LoadingLayout.modeFor(568, 320) == "compact")
check("390x844 is tall", LoadingLayout.modeFor(390, 844) == "tall")
check(
	"no rbxassetid in loading docs",
	string.find(fs.readFile("src/shared/MenuData.luau"), "rbxassetid://", 1, true) == nil
)

local menuSceneSource = fs.readFile("src/client/Menu/MenuScene.luau")
	.. fs.readFile("src/client/Menu/MenuKit.luau")
	.. fs.readFile("src/client/Menu/MenuTrain.luau")
	.. fs.readFile("src/client/Menu/MenuStation.luau")
	.. fs.readFile("src/client/Menu/MenuBackdrop.luau")
check("menu scene has the nebula", string.find(menuSceneSource, "NebulaGlow", 1, true) ~= nil)
check("menu scene has constellation links", string.find(menuSceneSource, "ConstellationLink", 1, true) ~= nil)
check("menu scene has no floating sky text", string.find(menuSceneSource, "SystemLine", 1, true) == nil)
check("menu scene has near pages", string.find(menuSceneSource, "NearPage", 1, true) ~= nil)
check("menu scene uses the art direction bloom", string.find(menuSceneSource, "Intensity = 0.55", 1, true) ~= nil)
local flowCheckSource = fs.readFile("src/client/Controllers/FlowController.luau")
check("flow waits for the fourth wall intro", string.find(flowCheckSource, "loading.readyToFade()", 1, true) ~= nil)
check("menu waits for the boot gate", string.find(flowCheckSource, "FlowController.waitForBoot()", 1, true) ~= nil)

-- 11. Menu scene rebuild: HD train, platform, tower, three skyline layers, weather.
local sceneHdSource = fs.readFile("src/client/Menu/MenuScene.luau")
	.. fs.readFile("src/client/Menu/MenuKit.luau")
	.. fs.readFile("src/client/Menu/MenuTrain.luau")
	.. fs.readFile("src/client/Menu/MenuStation.luau")
	.. fs.readFile("src/client/Menu/MenuBackdrop.luau")
check("menu scene has one update loop", select(2, string.gsub(sceneHdSource, "RenderStepped:Connect", "")) == 1)
for _, needle in
	{
		"CarRoof",
		"WindowGlow",
		"DoorSeal",
		"Rivet",
		"PanelLine",
		"HeadlightCone",
		"HeadlightLens",
		"TileGrout",
		"WetSheen",
		"Puddle",
		"LampReflection",
		"TrussBrace",
		"LampHalo",
		"BenchBack",
		"SignBracket",
		"RouteBoard",
		"BinBody",
		"DialGlass",
		"DialGlow",
		"DialRim",
		"TowerSilhouette",
		"NearBuilding",
		"WindowGrid",
		"MidTower",
		"FarRing",
		"FogBand",
		"SplashRings",
		"CanopyDrip",
		"DustMotes",
		"GhostHighlight",
		"GhostGlow",
		"DepthOfFieldEffect",
		"GlobalWind",
		"MenuScene.Budget",
	}
do
	check(`menu scene has {needle}`, string.find(sceneHdSource, needle, 1, true) ~= nil)
end
check("menu scene exposes new", string.find(sceneHdSource, "MenuScene.new = new", 1, true) ~= nil)
check("menu scene keeps shadows off", string.find(sceneHdSource, "Shadows = true", 1, true) == nil)
check("menu scene has no invented asset ids", string.find(sceneHdSource, "rbxassetid://", 1, true) == nil)
check("menu scene fallback when textures are empty", string.find(sceneHdSource, 'windowGridId ~= ""', 1, true) ~= nil)

local menuTextures = MenuData.Menu.Textures
local textureNames = { "WindowGrid", "Glow", "Ring", "RainStreak" }
local textureFiles = { "window_grid.png", "glow.png", "ring.png", "rain_streak.png" }
for index, slot in textureNames do
	check(`texture slot {slot} is empty`, menuTextures[slot] == "")
	local bytes = fs.readFile("assets/menu/" .. textureFiles[index])
	check(`texture file {textureFiles[index]} exists`, bytes ~= nil and #bytes > 800)
	check(`texture file {textureFiles[index]} is a png`, string.sub(bytes, 2, 4) == "PNG")
end
check("texture generator is committed", fs.readFile("design/menu/make_textures.py") ~= nil)
check("menu tower has twelve roman numerals", #MenuData.Menu.Numerals == 12 and MenuData.Menu.Numerals[1] == "XII")
check(
	"menu sign keeps Marlow Street",
	MenuData.Menu.Sign.Name == "MARLOW STREET" and MenuData.Menu.Sign.Time == "21:07"
)
check("menu route board has three rows", #MenuData.Menu.RouteBoard.Rows == 3)
check(
	"menu route board names the harbour line",
	string.find(MenuData.Menu.RouteBoard.Rows[1], "HARBOR LINE", 1, true) ~= nil
)

check("menu scene has the clock hands", string.find(sceneHdSource, "ClockFace", 1, true) ~= nil)
check("menu scene has the ghost train", string.find(sceneHdSource, "GhostTrain", 1, true) ~= nil)
check("menu scene has rain", string.find(sceneHdSource, "ParticleEmitter", 1, true) ~= nil)
check("menu scene uses the cold grade", string.find(sceneHdSource, "EnvironmentSpecularScale", 1, true) ~= nil)

local flowSource = fs.readFile("src/client/Controllers/FlowController.luau")
check("loading progress is tied to PreloadAsync", string.find(flowSource, "PreloadAsync", 1, true) ~= nil)
check("boot sends BootDone", string.find(flowSource, "BootDone:FireServer", 1, true) ~= nil)
check("menu opens only on Menu route", string.find(flowSource, 'state.route == "Menu"', 1, true) ~= nil)

local cutsceneController = fs.readFile("src/client/Controllers/CutsceneController.luau")
check(
	"cutscene waits for the loading screen",
	string.find(cutsceneController, "FlowController.waitForBoot()", 1, true) ~= nil
)
check("cutscene still reports done", string.find(cutsceneController, "CutsceneDone:FireServer", 1, true) ~= nil)

local netSource = fs.readFile("src/shared/Net.luau")
for _, remote in { "BootDone", "FlowState", "Continue", "TrialStart" } do
	check(`net defines {remote}`, string.find(netSource, remote, 1, true) ~= nil)
end

local flowService = fs.readFile("src/server/Services/FlowService.luau")
for _, beat in beats do
	check(`flow service beat {beat} is in Progress`, Progress.Beats[beat] ~= nil)
end
check("flow service exposes autosave", string.find(flowService, "function FlowService.autosave", 1, true) ~= nil)
check("flow service writes after cutscene", string.find(flowService, "CutsceneCompleted", 1, true) ~= nil)
check("flow service runs the hub heartbeat", string.find(flowService, "HubAutosaveSeconds", 1, true) ~= nil)
check("flow service never starts cutscene from menu", string.find(flowService, "cutsceneSeen ~= true", 1, true) ~= nil)

local lockSource = fs.readFile("src/server/SessionLock.luau")
check("session lock blocks a live foreign lock", string.find(lockSource, '"Blocked"', 1, true) ~= nil)
check(
	"data service uses the session lock",
	string.find(fs.readFile("src/server/Services/DataService.luau"), "SessionLock.acquire", 1, true) ~= nil
)
check(
	"data service guards empty saves",
	string.find(fs.readFile("src/server/Services/DataService.luau"), "Progress.merge", 1, true) ~= nil
)

if failures == 0 then
	print("progress.spec: all checks passed")
else
	error(`progress.spec: {failures} check(s) failed`)
end
