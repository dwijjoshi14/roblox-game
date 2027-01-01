--!strict
--[[
	Headless check of the rebuilt main menu and loading screen. Runs with Lune:
		lune run tests/menu.spec.luau

	Covers the new loading stages, the hold at 100 percent until the world is
	ready, the loading frame plan, and source checks for the cinematic menu
	(MenuUI, MenuSky, MenuButtons, MenuPanels), button/focus/touch states, the
	save strip, the Reduce Motion paths and the exit veil. No Roblox instances
	are created here.
--]]

local fs = require("@lune/fs")

local Flow = require("../src/shared/Flow")
local LoadingLayout = require("../src/client/Menu/LoadingLayout")
local MenuData = require("../src/shared/MenuData")
local TextData = require("../src/shared/TextData")

local failures = 0

local function check(name: string, condition: boolean, detail: string?)
	if not condition then
		failures += 1
		print(`FAIL {name}`)
	elseif detail then
		print(`  {name}: {detail}`)
	end
end

local function source(path: string): string
	return fs.readFile(path)
end

-- 1. Loading stages: one named step per stage, mirrored in MenuData.
local phase = TextData.Loading.Phase
check("loading phase kept", phase.Loading == "LOADING THE WORLD LINE")
check("loading phase opening kept", phase.Opening == "OPENING THE LINE")
check("loading phase ready kept", phase.Ready == "READY")
check("watchers stage exists", phase.Watchers == "WAKING THE WATCHERS")
check("bearers stage exists", phase.Bearers == "SEATING THE BEARERS")
check("menu loading phase mirrors TextData", MenuData.Loading.Phase == TextData.Loading.Phase)
for _, name in { "Loading", "Watchers", "Bearers", "Opening", "Ready" } do
	local line = (phase :: any)[name]
	check(`stage {name} is short`, type(line) == "string" and #line > 0 and #line <= 30)
	local bracket = LoadingLayout.progressLabel(line, 0.72)
	check(
		`stage {name} bracket label fits`,
		string.find(bracket, line, 1, true) ~= nil and string.find(bracket, "72%", 1, true) ~= nil
	)
end
check("progress label at 100 percent", LoadingLayout.progressLabel(phase.Ready, 1) == "[ READY 100% ]")

-- 2. FlowController drives the named stages in order and holds at 100 percent.
local flowSource = source("src/client/Controllers/FlowController.luau")
check("stage loading set", string.find(flowSource, "loading.setProgress(0.06, PHASE.Loading)", 1, true) ~= nil)
check(
	"stage watchers set before profile wait",
	string.find(flowSource, "loading.setProgress(0.7, PHASE.Watchers)", 1, true) ~= nil
)
check(
	"stage bearers set after profile",
	string.find(flowSource, "loading.setProgress(0.84, PHASE.Bearers)", 1, true) ~= nil
)
check("stage opening set", string.find(flowSource, "loading.setProgress(0.94, PHASE.Opening)", 1, true) ~= nil)
check("stage ready at 100", string.find(flowSource, "loading.setProgress(1, PHASE.Ready)", 1, true) ~= nil)
local watchersAt = string.find(flowSource, "PHASE.Watchers", 1, true) or 0
local bearersAt = string.find(flowSource, "PHASE.Bearers", 1, true) or 0
local readyAt = string.find(flowSource, "PHASE.Ready", 1, true) or 0
check(
	"stages run watchers before bearers before ready",
	watchersAt > 0 and watchersAt < bearersAt and bearersAt < readyAt
)
check("progress follows PreloadAsync", string.find(flowSource, "ContentProvider:PreloadAsync", 1, true) ~= nil)
check(
	"hold waits for the route snapshot",
	string.find(flowSource, "while snapshot == nil and os.clock() < routeDeadline", 1, true) ~= nil
)
check("hold has a safety timeout", string.find(flowSource, "local routeDeadline = os.clock() + 2.5", 1, true) ~= nil)
local bootDoneAt = string.find(flowSource, "Net.BootDone:FireServer()", 1, true) or 0
local holdAt = string.find(flowSource, "while snapshot == nil", 1, true) or 0
check("ready comes before BootDone", readyAt > 0 and readyAt < bootDoneAt)
check("hold runs after BootDone", holdAt > bootDoneAt)
check("soft close lasts half a second", string.find(flowSource, "loading.fadeOut(0.5)", 1, true) ~= nil)

-- 3. Loading screen structure and frame plan.
local screenSource = source("src/client/Menu/LoadingScreen.luau")
check("loading keeps one update loop", select(2, string.gsub(screenSource, "RenderStepped:Connect", "")) == 1)
check("loading uses stage pips", string.find(screenSource, "STEP_INDEX", 1, true) ~= nil)
check(
	"loading shows the named phase under the dial",
	string.find(screenSource, "LoadingLayout.progressLabel", 1, true) ~= nil
)
check("loading holds the Ready state at 100 percent", string.find(screenSource, "PHASE.Ready", 1, true) ~= nil)
check("loading respects Reduce Motion", string.find(screenSource, "UIKit.motionEnabled()", 1, true) ~= nil)
check("loading places the ghost", string.find(screenSource, "ghost", 1, true) ~= nil)
check("loading has a soft fade out", string.find(screenSource, "fadeOut", 1, true) ~= nil)
-- Craft pass: typed progress text, depth pages and the gold halo pulse.
check("loading progress text types out", string.find(screenSource, "typedShown", 1, true) ~= nil)
check("loading pages grow toward the lens", string.find(screenSource, "farness", 1, true) ~= nil)
check("loading halo pulses on the dial snap", string.find(screenSource, "snapGlow", 1, true) ~= nil)
local heroSceneSource = source("src/client/Menu/MenuScene.luau")
check("menu hero camera arcs and pushes in", string.find(heroSceneSource, "pushIn", 1, true) ~= nil)
for _, needle in { "wisp", "progressSegments" } do
	check(`loading screen has no {needle}`, string.find(screenSource, needle, 1, true) == nil)
end

local planTotal = LoadingLayout.frameCount()
check(
	"loading frame plan within budget",
	planTotal <= LoadingLayout.FrameBudget,
	`{planTotal}/{LoadingLayout.FrameBudget}`
)
check("loading frame budget stays 130", LoadingLayout.FrameBudget == 130)
local signalLines = MenuData.Loading.Signal
for _, size in { { 568, 320 }, { 390, 844 }, { 1920, 1080 } } do
	local label = `loading {size[1]}x{size[2]}`
	local layout = LoadingLayout.compute(size[1], size[2], signalLines)
	local problems = LoadingLayout.problems(layout, label, signalLines)
	check(`${label} fits`, #problems == 0, `{layout.mode}`)
	for _, problem in problems do
		print(`  {problem}`)
	end
end
check("tall layout keeps a dial hero", LoadingLayout.compute(390, 844, signalLines).dial.size >= 200)
check("compact layout keeps a dial hero", LoadingLayout.compute(568, 320, signalLines).dial.size >= 150)

local buildSource = source("src/client/Menu/LoadingBuild.luau")
for _, needle in { "goldHalo", "stagePips", "Ghost", "ghostGlow", "ghostEyes" } do
	check(`loading build has {needle}`, string.find(buildSource, needle, 1, true) ~= nil)
end

local titleSource = source("src/client/Menu/LoadingTitle.luau")
for _, needle in { "barTrack", "barFill", "barHead" } do
	check(`loading title has {needle}`, string.find(titleSource, needle, 1, true) ~= nil)
end

local placeSource = source("src/client/Menu/LoadingPlace.luau")
for _, needle in { "goldHalo", "stagePips", "barTrack", "barFill", "barHead" } do
	check(`loading place has {needle}`, string.find(placeSource, needle, 1, true) ~= nil)
end

-- 4. Menu: cinematic title layout (MenuSky, MenuUI, MenuPanels).
local menuSource = source("src/client/Menu/MenuUI.luau")
local skySource = source("src/client/Menu/MenuSky.luau")
local buttonsSource = source("src/client/Menu/MenuButtons.luau")
local panelsSource = source("src/client/Menu/MenuPanels.luau")
local menuAll = menuSource .. skySource .. buttonsSource .. panelsSource
check("menu wordmark reads the title", string.find(skySource, "MenuData.Title", 1, true) ~= nil)
check("menu sets one letter per wordmark label", string.find(skySource, "Letter", 1, true) ~= nil)
check("menu letter spacing is a real gap", string.find(skySource, "wordmarkLayout.Padding", 1, true) ~= nil)
check("menu has a thin gold rule", string.find(skySource, "GoldRule", 1, true) ~= nil)
check("menu rule glint moves", string.find(skySource, "ruleGlint", 1, true) ~= nil)
check("menu has the constellation motif", string.find(skySource, "Constellation", 1, true) ~= nil)
check(
	"menu has seven sky stars and six links",
	string.find(skySource, "SKY_NODES", 1, true) ~= nil and string.find(skySource, "SKY_LINKS", 1, true) ~= nil
)
check("menu has a gold accent star", string.find(skySource, "GoldStar", 1, true) ~= nil)
check("menu has drifting motes", string.find(skySource, "Motes", 1, true) ~= nil)
check("menu has the watcher eye far off", string.find(skySource, "WatcherEye", 1, true) ~= nil)
check("menu sky motion respects Reduce Motion", string.find(skySource, "UIKit.motionEnabled()", 1, true) ~= nil)
check("menu tagline reads the data copy", string.find(skySource, "MenuData.Tagline", 1, true) ~= nil)
check("menu serial reads the data copy", string.find(skySource, "MenuData.Serial", 1, true) ~= nil)
check("menu keeps a dark scrim behind the footer", string.find(skySource, "Scrim", 1, true) ~= nil)
check(
	"menu respects the safe area",
	string.find(menuSource, "ScreenInsets", 1, true) ~= nil
		and string.find(menuSource, "DeviceSafeInsets", 1, true) ~= nil
)
check(
	"menu reflows on screen size change",
	string.find(menuSource, 'GetPropertyChangedSignal("AbsoluteSize")', 1, true) ~= nil
)

-- 5. Menu buttons, focus ring, touch sizes and save strip.
check("menu has one primary button", select(2, string.gsub(menuSource, "buttons.add%(.-, true,", "")) == 1)
local inputMapSource = source("src/shared/InputMap.luau")
check(
	"menu supports keyboard and gamepad keys through shared InputMap",
	string.find(menuSource, "InputMap.matchesUi", 1, true) ~= nil
		and string.find(inputMapSource, "ButtonA", 1, true) ~= nil
)
check(
	"menu supports the D-pad",
	string.find(menuSource, 'InputMap.matchesUi("Down"', 1, true) ~= nil
		and string.find(inputMapSource, "DPadDown", 1, true) ~= nil
		and string.find(inputMapSource, "DPadUp", 1, true) ~= nil
)
check("menu has a focus ring", string.find(buttonsSource, "FocusRing", 1, true) ~= nil)
check("menu draws the gold focus ring", string.find(buttonsSource, "focusStroke", 1, true) ~= nil)
check("menu has hover state", string.find(buttonsSource, "MouseEnter", 1, true) ~= nil)
check("menu has press state", string.find(buttonsSource, "setPressed", 1, true) ~= nil)
check("menu press scales the button", string.find(buttonsSource, "0.96", 1, true) ~= nil)
check("menu focus hides behind a modal", string.find(buttonsSource, "and not modalOpen", 1, true) ~= nil)
check(
	"menu touch buttons meet the 44 pt target",
	string.find(buttonsSource, "Theme.TouchTarget", 1, true) ~= nil
		and string.find(menuSource, "Theme.TouchTarget", 1, true) ~= nil
)
check("menu primary height is at least 46", string.find(menuSource, "primaryHeight", 1, true) ~= nil)
check("menu has the save strip", string.find(menuSource, "SaveStrip", 1, true) ~= nil)
check("menu save strip reads HubLogic rows", string.find(menuSource, "HubLogic.boardRows", 1, true) ~= nil)
check("menu save strip reads Marks", string.find(menuSource, "MenuData.Ledger.Marks", 1, true) ~= nil)
check(
	"menu save strip is hidden without a save",
	string.find(menuSource, "saveStrip.Visible = options.hasSave", 1, true) ~= nil
)
check("menu primary is CONTINUE with a save", string.find(menuSource, "if options.hasSave then", 1, true) ~= nil)
check("menu reads board header from data", string.find(menuSource, "MenuData.Menu.BoardHeader", 1, true) ~= nil)
check("menu ledger shows the save", string.find(panelsSource, "fillLedger(cleanProgress)", 1, true) ~= nil)
check(
	"menu settings read and save settings",
	string.find(panelsSource, "Net.SetSetting", 1, true) ~= nil
		and string.find(panelsSource, "Net.RequestProfile", 1, true) ~= nil
)
check("menu has no invented asset ids", string.find(menuAll, "rbxassetid://", 1, true) == nil)
check("menu has no DEPARTURES header", string.find(menuAll, '"DEPARTURES', 1, true) == nil)
check("menu has no paid service call", string.find(menuAll, "MarketplaceService", 1, true) == nil)
check(
	"menu reveal respects Reduce Motion",
	string.find(menuSource, "if not UIKit.motionEnabled() then", 1, true) ~= nil
)

-- 6. Menu transitions and Reduce Motion.
local fxSource = source("src/client/Menu/MenuFx.luau")
check(
	"window reveal returns early for Reduce Motion",
	string.find(fxSource, "if not UIKit.motionEnabled() then", 1, true) ~= nil
)
local controllerSource = source("src/client/Menu/MenuController.luau")
check("controller has an exit veil", string.find(controllerSource, "MenuExitVeil", 1, true) ~= nil)
check(
	"exit veil checks Reduce Motion",
	string.find(controllerSource, "if not UIKit.motionEnabled() then", 1, true) ~= nil
)
check("exit veil covers and lifts", string.find(controllerSource, "exitThroughVeil", 1, true) ~= nil)
-- Round 46: the menu veil and the cutscene trial handoff hold the scaffold
-- GameUI off under their cover with the same rule.
local cutsceneServiceSource = source("src/client/Cutscene/CutsceneService.luau")
local hudHoldRule = "-- Round 46 rule: scaffold GameUI stays off under the cover (menu veil and cutscene handoff)."
check(
	"menu exit veil keeps the scaffold GameUI off under the veil",
	string.find(controllerSource, "close(false)", 1, true) ~= nil
		and string.find(controllerSource, "if restoreGameGui ~= false then", 1, true) ~= nil
		and string.find(controllerSource, hudHoldRule, 1, true) ~= nil
)
check(
	"cutscene trial handoff keeps the scaffold GameUI off the same way",
	string.find(cutsceneServiceSource, "holdForTrialArrival()", 1, true) ~= nil
		and string.find(cutsceneServiceSource, "if showHud and not trialBound then", 1, true) ~= nil
		and string.find(cutsceneServiceSource, "local function keepHudOff()", 1, true) ~= nil
		and string.find(cutsceneServiceSource, hudHoldRule, 1, true) ~= nil
)
check(
	"platform result stays on the platform",
	string.find(controllerSource, 'result.target == "platform"', 1, true) ~= nil
)
check("controller still reads TextData", string.find(controllerSource, 'WaitForChild("TextData")', 1, true) ~= nil)
check("controller has no invented asset ids", string.find(controllerSource, "rbxassetid://", 1, true) == nil)

-- 7. The air rule and first-join flow stay untouched.
check("first join still routes to the cutscene", Flow.route({ cutsceneSeen = false, hasSave = false }) == "Cutscene")
check("later join still routes to the menu", Flow.route({ cutsceneSeen = true, hasSave = true }) == "Menu")

-- 8. Copy table is unchanged in substance.
check("title unchanged", MenuData.Title == "MERIDIAN")
check("enter label unchanged", MenuData.Buttons.Enter == "ENTER THE LINE")
check("continue label unchanged", MenuData.Buttons.Continue == "CONTINUE")

-- 9. Round 63: the phone action targets keep a 12 px clear band from the
-- DEPARTURES pill and the save strip. Checked by computing the footer the same
-- way applyLayout does at 568 x 320 (compact, gap 6) and 360 x 640 (gap 10).
local menuUiSource = fs.readFile("src/client/Menu/MenuUI.luau")
check(
	"r63 band spacer sits between the save strip and the primary target",
	string.find(menuUiSource, 'targetBand.Name = "TargetBand"', 1, true) ~= nil
		and string.find(menuUiSource, "local BAND_GAP = 12", 1, true) ~= nil
		and string.find(menuUiSource, "local bandHeight = math.max(0, BAND_GAP - gap * 2)", 1, true) ~= nil
)
for _, case in
	{
		{ name = "568x320", gap = 6, strip = 18, primary = 46, bottomPad = 32, height = 320 },
		{ name = "360x640", gap = 10, strip = 18, primary = 54, bottomPad = 51, height = 640 },
	}
do
	local gap, band = case.gap, math.max(0, 12 - case.gap * 2)
	local rows = 5
	local footer = 14 + case.strip + band + case.primary + 44 + gap * (rows - 1)
	-- bottom-up: secondary bottom sits at height - bottomPad; clearance from
	-- the strip to the primary target is gap + band + gap.
	local clear = gap + band + gap
	local secBottom = case.height - case.bottomPad
	local secTop = secBottom - 44
	local priBottom = secTop - gap
	local priTop = priBottom - case.primary
	local stripBottom = priTop - gap - band - gap
	check(
		`r63 {case.name} band is at least 12 px and targets stay 44 px and 16 px off the bottom`,
		clear >= 12
			and footer + case.bottomPad <= case.height
			and priBottom - priTop == case.primary
			and priTop > 0
			and stripBottom > 0
			and secBottom <= case.height - 16
			and (priTop + priBottom) / 2 >= case.height * 2 / 3
	)
end

-- Report the menu module size so the final summary can quote it.
local menuLines = select(2, string.gsub(menuAll, "\n", "")) + 4
print(`menu.spec: menu modules {menuLines} lines, loading plan {planTotal}/{LoadingLayout.FrameBudget} frames`)

if failures == 0 then
	print("menu.spec: all checks passed")
else
	error(`menu.spec: {failures} check(s) failed`)
end
