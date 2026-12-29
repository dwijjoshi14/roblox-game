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

local TrialData = require("../src/shared/TrialData")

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
check("F key still swings", string.find(controllerSource, "key == Enum.KeyCode.F then", 1, true) ~= nil)
check(
	"P key toggles the pack",
	string.find(controllerSource, "Enum.KeyCode.P or key == Enum.KeyCode.I", 1, true) ~= nil
)
check("I key calls toggleInventory", string.find(controllerSource, "view:toggleInventory()", 1, true) ~= nil)

-- 3. Pack (inventory) and key hints.
local hudSource = read("src/client/Trial/TrialHud.luau")
for _, needle in
	{
		'glassFrame(root, "InventoryPanel"',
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
check("hints name the pack key", string.find(textSource, "P Pack", 1, true) ~= nil)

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
check("wave 1 at 14 s", TrialData.Waves[1].at == 14)
check("wave 2 at 32 s", TrialData.Waves[2].at == 32)
check("wave 3 at 50 s", TrialData.Waves[3].at == 50)
check("wave 4 at 70 s", TrialData.Waves[4].at == 70)
check("wave 4 leaves 20 s", TrialData.Clock.Seconds - TrialData.Waves[4].at == 20)
check(
	"solo enemies total 22",
	TrialData.Waves[1].count + TrialData.Waves[2].count + TrialData.Waves[3].count + TrialData.Waves[4].count == 22
)
check("alive cap stays 8", TrialData.Silt.Cap == 8)
check("clear purse is 120", TrialData.Purse == 120)
check("team bonus is 25", TrialData.TeamBonus == 25)
check("starting purse is 40", TrialData.StartingPurse == 40)
check("window clock text reads 1:30", TrialData.Window.Clock == "1:30")
check("window purse text reads 120", string.find(TrialData.Window.Purse, "120", 1, true) ~= nil)

if failed > 0 then
	error(`craft spec: {failed} check(s) failed`)
end
print("craft spec: all checks passed")
