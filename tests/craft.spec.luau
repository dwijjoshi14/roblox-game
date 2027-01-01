--!strict
--[[
	Craft pass 4 tests. Runs with Lune:
		lune run tests/craft.spec.luau

	Covers:
	  * calm loading card: fewer sky shapes, 2 slow gears, 2 pages
	  * M1 swings the baton; touch buttons and pack stay wired
	  * pack (inventory) panel: rows, use flow, key hints
	  * state cleanup: trial HUD cannot rebuild over the menu after dismiss,
	    HUD signals are released on destroy, the hub HUD comes back after a trial
	  * 1:30 trial facts and the 120 Marks clear reward
--]]

local fs = require("@lune/fs")
local SourceFiles = require("./source_files")

local TrialData = require("../src/shared/TrialData")
local Progress = require("../src/shared/Progress")
local HubLogic = require("../src/shared/HubLogic")
local TextData = require("../src/shared/TextData")

local failed = 0
local function check(name: string, ok: boolean)
	if not ok then
		failed += 1
		print(`FAIL {name}`)
	end
end

local function read(path: string): string
	return fs.readFile(path)
end

-- 1. Loading screen composition.
local layoutSource = read("src/client/Menu/LoadingLayout.luau")
local buildSource = read("src/client/Menu/LoadingBuild.luau")
local screenSource = read("src/client/Menu/LoadingScreen.luau")
check("loading plan: 2 nebula discs", string.find(layoutSource, "nebula = 2,", 1, true) ~= nil)
check("loading plan: 1 dust lane", string.find(layoutSource, "dustLanes = 1,", 1, true) ~= nil)
check("loading plan: 7 stars", string.find(layoutSource, "stars = 7,", 1, true) ~= nil)
check("loading plan: 3 constellation links", string.find(layoutSource, "constellationLines = 3,", 1, true) ~= nil)
check("loading plan: 2 gears", string.find(layoutSource, "gears = 2,", 1, true) ~= nil)
check("loading plan: 2 pages", string.find(layoutSource, "pages = 2,", 1, true) ~= nil)
check("loading plan: 1 page rule", string.find(layoutSource, "pageRules = 1,", 1, true) ~= nil)
check("build has no third gear", string.find(buildSource, "speed = -9", 1, true) == nil)
check("build has no third nebula", string.find(buildSource, "#4A2A8A", 1, true) == nil)
check("build draws three links only", string.find(buildSource, "addLine(8, 9", 1, true) == nil)
check("dial turns slowly", string.find(layoutSource, "ClockBackDegrees = 0.5", 1, true) ~= nil)
check("minute hand sweeps slowly", string.find(screenSource, "elapsed * 4.5", 1, true) ~= nil)

-- 2. M1 attack.
local controllerSource = read("src/client/Trial/TrialController.luau")
check("M1 swings the baton", string.find(controllerSource, "Enum.UserInputType.MouseButton1", 1, true) ~= nil)
check("M1 sends Swing", string.find(controllerSource, "MouseButton1", 1, true) ~= nil)
local m1At = string.find(controllerSource, "MouseButton1", 1, true) or 0
local m1Block = string.sub(controllerSource, m1At, m1At + 220)
check("M1 action is Swing", string.find(m1Block, 'sendAction("Swing", nil)', 1, true) ~= nil)
check("HUD clicks do not swing", string.find(m1Block, "if not gameProcessed then", 1, true) ~= nil)
check(
	"F key still swings through shared InputMap",
	string.find(controllerSource, 'InputMap.matchesKey("Swing"', 1, true) ~= nil
)
check(
	"pack key is C in shared InputMap and P is not a pack key",
	string.find(read("src/shared/InputMap.luau"), 'keyboard = { "C" }', 1, true) ~= nil
		and string.find(controllerSource, 'InputMap.matchesKey("Pack"', 1, true) ~= nil
		and string.find(controllerSource, "Enum.KeyCode.P", 1, true) == nil
)
check("Pack key calls toggleInventory", string.find(controllerSource, "view:toggleInventory()", 1, true) ~= nil)

-- 3. Pack (inventory) and key hints.
local hudSource = SourceFiles.hud()
for _, needle in
	{
		'glassFrame(V.root, "InventoryPanel"',
		'"KeyHints"',
		'"PackButton"',
		'"InventoryUse"',
		"toggleInventory",
		"Hud.InvBandageRow",
		"Hud.InvFlaresRow",
		"Hud.InvHookRow",
		"Hud.InvIronRow",
		"Hud.InvMarksRow",
	}
do
	check(`HUD has {needle}`, string.find(hudSource, needle, 1, true) ~= nil)
end
check("pack use sends Bandage", string.find(hudSource, 'onAction("Bandage", nil)', 1, true) ~= nil)
check("pack use falls back to Flare", string.find(hudSource, 'onAction("Flare", nil)', 1, true) ~= nil)
check("touch baton button kept", string.find(hudSource, '"StrikeButton"', 1, true) ~= nil)
check("touch search button kept", string.find(hudSource, '"SearchButton"', 1, true) ~= nil)
local textSource = read("src/shared/TextData.luau")
check("hints name M1", string.find(textSource, "LMB/F Swing", 1, true) ~= nil)
check("hints name the pack key", string.find(textSource, "C Pack", 1, true) ~= nil)

-- 4. State cleanup.
check("dismiss flag exists", string.find(controllerSource, "dismissed = true", 1, true) ~= nil)
check("late snapshots are dropped", string.find(controllerSource, "if dismissed then", 1, true) ~= nil)
check("hub HUD is not locked off forever", string.find(controllerSource, "GetPropertyChangedSignal", 1, true) == nil)
check("HUD destroy releases signals", string.find(hudSource, "connection:Disconnect()", 1, true) ~= nil)
check("HUD hide closes the pack", string.find(hudSource, "invOpen = false", 1, true) ~= nil)
check("HUD hide hides the pack panel", string.find(hudSource, "invPanel.Visible = false", 1, true) ~= nil)
local flowSource = read("src/client/Controllers/FlowController.luau")
check(
	"flow clears the quiet line on Menu route",
	string.find(flowSource, "FlowController.clearQuiet()", 1, true) ~= nil
)
check(
	"flow clears quiet before the menu opens",
	string.find(flowSource, "FlowController.clearQuiet()\n\t\t\tsetGameGuiVisible(false)", 1, true) ~= nil
		or string.find(flowSource, "FlowController.clearQuiet()\r\n\t\t\tsetGameGuiVisible(false)", 1, true) ~= nil
)
check("flow hides the hub HUD on Menu route", string.find(flowSource, "setGameGuiVisible(false)", 1, true) ~= nil)

-- 5. 1:30 trial facts.
check("clock is 90 s", TrialData.Clock.Seconds == 90)
check("final warning is 20 s", TrialData.Clock.WarningSeconds == 20)
check("four waves", #TrialData.Waves == 4)
check("wave 1 at 12 s", TrialData.Waves[1].at == 12)
check("wave 2 at 29 s", TrialData.Waves[2].at == 29)
check("wave 3 at 46 s", TrialData.Waves[3].at == 46)
check("wave 4 at 70 s", TrialData.Waves[4].at == 70)
check("wave 4 leaves 20 s", TrialData.Clock.Seconds - TrialData.Waves[4].at == 20)
check(
	"solo enemies total 25",
	TrialData.Waves[1].count + TrialData.Waves[2].count + TrialData.Waves[3].count + TrialData.Waves[4].count == 25
)
check("alive cap stays 8", TrialData.Silt.Cap == 8)
check("clear purse is 120", TrialData.Purse == 120)
check("team bonus is 25", TrialData.TeamBonus == 25)
check("starting purse is 40", TrialData.StartingPurse == 40)
check("window clock text reads 1:30", TrialData.Window.Clock == "1:30")
check("window purse text reads 120", string.find(TrialData.Window.Purse, "120", 1, true) ~= nil)

-- 6. Pass 5: east wing, clean loading frame, best-time scale, motion.
local wingSource = read("src/client/Menu/MenuStationWing.luau")
for _, needle in
	{
		'"SecondPlatform"',
		'"TunnelPierA"',
		'"TunnelEmbers"',
		'"SignalLens"',
		'"MezzanineFloor"',
		'"MezzanineRail"',
		"ArchHaunchL",
		"MezzanineStep",
		'"TicketSign"',
		'"TICKETS"',
		'"VendKioskBody"',
		'"GantrySign"',
		'"SteamGrate"',
		'"VentSteam"',
		"HallShaft",
		'"PIER NINE"',
		"PLATFORMS 1 & 2",
		'"LuggageTrunk"',
		'"WingBinBody"',
	}
do
	check(`wing has {needle}`, string.find(wingSource, needle, 1, true) ~= nil)
end
check("wing builds a second platform canopy", string.find(wingSource, '"SecondCanopy"', 1, true) ~= nil)
check(
	"station calls the wing",
	string.find(read("src/client/Menu/MenuStation.luau"), "MenuStationWing.build", 1, true) ~= nil
)
local sceneNow = read("src/client/Menu/MenuScene.luau")
check("menu budget raised to 440 parts", string.find(sceneNow, "parts = 440,", 1, true) ~= nil)
check("menu budget allows 12 lights", string.find(sceneNow, "lights = 12,", 1, true) ~= nil)
check("menu budget allows 8 emitters", string.find(sceneNow, "emitters = 8,", 1, true) ~= nil)
check("hub camera uses keyed crane path", string.find(sceneNow, "CAMERA_KEYS", 1, true) ~= nil)
check("hub animates the tunnel glow", string.find(sceneNow, "wing.tunnelLight.Brightness", 1, true) ~= nil)
check("hub animates the signal lens", string.find(sceneNow, "wing.signalLens.Transparency", 1, true) ~= nil)
check("world reveal is softer", string.find(read("src/client/Menu/MenuFx.luau"), "h = 0.022", 1, true) ~= nil)
check("kill burst exists", string.find(read("src/client/Trial/TrialEffects.luau"), "spawnBurst", 1, true) ~= nil)
check(
	"sky system lines removed from backdrop",
	string.find(read("src/client/Menu/MenuBackdrop.luau"), "SystemLine", 1, true) == nil
)
check(
	"backdrop adds two east fog bands",
	string.find(read("src/client/Menu/MenuBackdrop.luau"), "{ x = 62, y = 0.5, z = 3.2", 1, true) ~= nil
)

-- Best-time scale follows the 1:30 clock.
local oldRecord = Progress.sanitize({ bestClearSeconds = 120, clearCount = 1, marks = 50 })
check("old 2:00 record is cleared", oldRecord.bestClearSeconds == 0 and oldRecord.clearCount == 1)
check("a 1:30 record is kept", Progress.sanitize({ bestClearSeconds = 90 }).bestClearSeconds == 90)
check("a 1:29 record is kept", Progress.sanitize({ bestClearSeconds = 89 }).bestClearSeconds == 89)
local slowClear = Progress.recordClear(Progress.sanitize({ marks = 0, purseGranted = true }), 200, 0, 1)
check("a clear cannot be slower than the 1:30 clock", slowClear.bestClearSeconds == 90)
local oldTwo = Progress.sanitize({ trialTwoBestSeconds = 400 })
check("an impossible Trial Two record is cleared", oldTwo.trialTwoBestSeconds == 0)
local boardOld = HubLogic.boardRows({
	bestClearSeconds = 120,
	clearCount = 1,
	marks = 50,
	checkpoint = "chapter1.clear",
	chapter = 1,
	savedAt = 1,
	unlockedChapters = { 1, 2 },
}, true)
local bestRow = ""
for _, row in boardOld do
	if row.key == "trialOneBest" then
		bestRow = row.text
	end
end
check(
	"board never shows the old 2:00 time",
	bestRow == TextData.Hub.Board.NoBest and string.find(bestRow, "2:00", 1, true) == nil
)

-- 7. Both trials carry every HUD string the trial HUD reads (pass 5 bug: Trial Two
-- had no Pack/Inventory strings, so opening it crashed the HUD on fill()).
for _, hud in { TextData.Trial.Hud, TextData.TrialTwo.Hud } do
	for _, key in
		{
			"Hp",
			"Wave",
			"Marks",
			"Flares",
			"Bandage",
			"KeyHints",
			"Pack",
			"InventoryTitle",
			"InventoryUse",
			"InventoryUseBandage",
			"InventoryUseFlare",
			"InventoryClose",
			"InvBandageRow",
			"InvFlaresRow",
			"InvHookRow",
			"InvIronRow",
			"InvSignalRow",
			"InvMarksRow",
			"KioskTitle",
			"KioskRow",
			"Buy",
			"Owned",
			"Back",
			"Baton",
			"Kiosk",
			"Accept",
			"Decline",
			"Retry",
			"Return",
			"StepThrough",
			"Pause",
			"Paused",
			"PauseLine",
			"Resume",
			"BestTime",
			"ReadWindow",
			"FoldWindow",
			"PatronHeading",
			"PatronTerms",
			"DeclineCardName",
			"DeclineCardLine",
			"ClearGain",
		}
	do
		check(`hud has string {key}`, typeof((hud :: any)[key]) == "string")
	end
end
check(
	"pack key is C in the trial controller via shared InputMap",
	string.find(read("src/client/Trial/TrialController.luau"), 'InputMap.matchesKey("Pack"', 1, true) ~= nil
)
check(
	"settings key yields during live play",
	string.find(read("src/client/Controllers/UIController.luau"), 'flow == "Playing"', 1, true) ~= nil
		and string.find(read("src/client/Controllers/UIController.luau"), "Config.Keybinds.Settings", 1, true)
			~= nil
)
check(
	"trial hud guards pack and kiosk by phase",
	string.find(SourceFiles.hud(), 'V.phaseNow ~= "Active" or V.controlsBlocked', 1, true) ~= nil
)
check(
	"trial hud skips banner lines in the toast",
	string.find(SourceFiles.hud(), "V.isBannerLine(nextSnapshot.line)", 1, true) ~= nil
)
check(
	"trial controller drops late snapshots after dismiss",
	string.find(
		read("src/client/Trial/TrialController.luau"),
		'Players.LocalPlayer:GetAttribute("FlowState") ~= "Playing"',
		1,
		true
	) ~= nil
)
check("trial key hints sit above the button row", string.find(SourceFiles.hud(), "y = H - 88", 1, true) ~= nil)

-- Round 6: trial camera offsets go through one rig and never stick.
do
	local camRig = read("src/client/Trial/TrialCamera.luau")
	local fxSrc = read("src/client/Trial/TrialEffects.luau")
	local rideSrc = read("src/client/Trial/TrialRide.luau")
	check(
		"trial camera rig restores before the camera update",
		string.find(camRig, "PRIORITY_CAMERA - 1", 1, true) ~= nil
	)
	check(
		"trial camera rig applies after the camera update",
		string.find(camRig, "PRIORITY_CAMERA + 1", 1, true) ~= nil
	)
	check(
		"trial camera rig drops the last offset on unbind",
		string.find(camRig, "camera.CFrame == shown", 1, true) ~= nil
	)
	check(
		"trial effects moves camera only through the rig",
		string.find(fxSrc, "camera.CFrame = camera.CFrame *", 1, true) == nil
			and string.find(fxSrc, "TrialCamera.add(onRender)", 1, true) ~= nil
	)
	check(
		"trial ride moves camera only through the rig",
		string.find(rideSrc, "camera.CFrame = camera.CFrame *", 1, true) == nil
			and string.find(rideSrc, "TrialCamera.add(onRender)", 1, true) ~= nil
	)
end

if failed > 0 then
	error(`craft spec: {failed} check(s) failed`)
end
print("craft spec: all checks passed")
