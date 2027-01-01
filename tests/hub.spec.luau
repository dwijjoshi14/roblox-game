--!strict
--[[
	Headless checks for the platform hub: the record board, sealed door copy,
	return beats, the safe Continue path, and the part and light cost of the
	menu scene additions. Runs with Lune:
		lune run tests/hub.spec.luau
--]]

local fs = require("@lune/fs")
local SourceFiles = require("./source_files")

local HubLogic = require("../src/shared/HubLogic")
local Progress = require("../src/shared/Progress")
local TextData = require("../src/shared/TextData")

local failures = 0

local function check(name: string, condition: boolean)
	if not condition then
		failures += 1
		print(`FAIL {name}`)
	end
end

local function boardValue(save: any, hasSave: boolean, key: string): string?
	for _, row in HubLogic.boardRows(save, hasSave) do
		if row.key == key then
			return row.text
		end
	end
	return nil
end

-- 1. Record board reads nothing when there is no save.
check("no save gives an empty board", #HubLogic.boardRows(nil, false) == 0)
check("false hasSave gives an empty board", #HubLogic.boardRows(Progress.empty(), false) == 0)
check("empty save gives an empty board", #HubLogic.boardRows(Progress.empty(), true) == 0)
check("nil save with true gives an empty board", #HubLogic.boardRows(nil, true) == 0)

-- 2. One clear writes the real count and time, and nothing else.
local started = Progress.applyBeat(Progress.empty(), "AfterCutscene", 100) :: Progress.SaveData
local cleared = Progress.recordClear(started, 75, 0, 200)
check("one clear is saved", cleared.clearCount == 1 and cleared.trialOneCleared == true)
check("one clear records the result", cleared.lastResult == "clear")
check("one clear board has rows", #HubLogic.boardRows(cleared, true) > 0)
check("one clear count row", boardValue(cleared, true, "trialOneCleared") == "CLEARED 1 TIME")
check("one clear best row", boardValue(cleared, true, "trialOneBest") == "BEST TIME  1:15")
check("one clear keeps Trial Two sealed count", boardValue(cleared, true, "trialTwoCleared") == "NOT YET CLEARED")
check("one clear has no Trial Two time", boardValue(cleared, true, "trialTwoBest") == "NO BEST TIME")
check("one clear has no Patron carry", boardValue(cleared, true, "patron") == "NOT CARRIED BACK YET")

-- 3. Best time improves only when the new run is faster.
local faster = Progress.recordClear(cleared, 60, 0, 300)
check("faster clear replaces best", faster.bestClearSeconds == 60)
check("faster board row", boardValue(faster, true, "trialOneBest") == "BEST TIME  1:00")
check("faster clear count grows", boardValue(faster, true, "trialOneCleared") == "CLEARED 2 TIMES")
local slower = Progress.recordClear(faster, 85, 0, 400)
check("slower clear keeps best", slower.bestClearSeconds == 60)
check("slower board row keeps best", boardValue(slower, true, "trialOneBest") == "BEST TIME  1:00")

-- Trial Two best time follows the same rule.
local two = Progress.recordTrialTwoClear(faster, 140, 0, 500)
check("Trial Two clear row", boardValue(two, true, "trialTwoCleared") == "CLEARED 1 TIME")
check("Trial Two best row", boardValue(two, true, "trialTwoBest") == "BEST TIME  2:20")
local twoSlower = Progress.recordTrialTwoClear(two, 200, 0, 600)
check("Trial Two slower keeps best", twoSlower.trialTwoBestSeconds == 140)
check("Trial Two board keeps best", boardValue(twoSlower, true, "trialTwoBest") == "BEST TIME  2:20")

-- 4. Patron carries count only a real carried fail, and survive saving.
local withMark = Progress.applyTrialTwoPatron(faster, Progress.PatronIds[2], 0, 0, 600)
withMark.marks = 37
check("Patron mark is held", withMark.patronMarkHeld == true)
local failOne = Progress.recordFail(withMark, 700)
check("first carried fail counts one", failOne.patronCarried == 1)
check("carried fail is last result", failOne.lastResult == "fail")
check("carried fail keeps Marks", failOne.marks == 37)
check("Patron board row counts one", boardValue(failOne, true, "patron") == "CARRIED BACK BY A PATRON  1")
local failTwo = Progress.recordFail(failOne, 800)
check("second carried fail counts two", failTwo.patronCarried == 2)
check("Patron board row counts two", boardValue(failTwo, true, "patron") == "CARRIED BACK BY A PATRON  2")

local plainFail = Progress.recordFail(cleared, 900)
check("fail without a Mark is not a Patron carry", plainFail.patronCarried == 0)
check("no carry keeps the not-yet row", boardValue(plainFail, true, "patron") == "NOT CARRIED BACK YET")
check("fail without a Mark keeps Marks", plainFail.marks == cleared.marks)
check("fail without a Mark keeps clears", plainFail.clearCount == cleared.clearCount)

local savedRoundTrip = Progress.sanitize(failTwo)
check("Patron count survives sanitize", savedRoundTrip.patronCarried == 2)
check("last result survives sanitize", savedRoundTrip.lastResult == "fail")
local legacy = Progress.sanitize({ checkpoint = "chapter1.clear", trialOneCleared = true, clearCount = 1 })
check("legacy save defaults Patron count", legacy.patronCarried == 0)
check("legacy save defaults last result", legacy.lastResult == "")

-- 5. Return beats: clear looks and warms, fail speaks and stays lit.
local clearBeat = HubLogic.returnBeat(faster, true)
check("clear beat turns Watchers", clearBeat.result == "clear" and clearBeat.watcherLook == true)
check("clear beat raises lamps", clearBeat.lampBoost == true)
check("clear beat has no keeper line", clearBeat.keeperLine == "")
local failBeat = HubLogic.returnBeat(failOne, true)
check("fail beat does not turn Watchers", failBeat.result == "fail" and failBeat.watcherLook == false)
check("fail beat does not raise lamps", failBeat.lampBoost == false)
check(
	"fail keeper line uses real Marks",
	failBeat.keeperLine == "The purse still holds 37 Marks. The counter is still open."
)
check("no save has no beat", HubLogic.returnBeat(nil, false).result == "none")
check("no save has no keeper line", HubLogic.keeperLine(nil, false) == "")
check("clear has no keeper line", HubLogic.keeperLine(faster, true) == "")

-- 6. Continue path: newest unlocked trial, or the platform, never a locked trial.
check("no save continues to platform", HubLogic.continueTarget(nil) == "platform")
check("empty save continues to platform", HubLogic.continueTarget(Progress.empty()) == "platform")
check("started save lands in Trial One", HubLogic.continueTarget(started) == "trial-one")
check("started save refuses locked Trial Two", HubLogic.continueTarget(started, "trial-two") == "platform")
check("locked Trial Two is not unlocked", HubLogic.trialUnlocked(started, "trial-two") == false)
check("cleared save lands in Trial Two", HubLogic.continueTarget(cleared) == "trial-two")
check("cleared save unlocks Trial Two", HubLogic.trialUnlocked(cleared, "trial-two") == true)
check("cleared save can replay Trial One", HubLogic.continueTarget(cleared, "trial-one") == "trial-one")
check("cleared save enters Trial Two", HubLogic.continueTarget(cleared, "trial-two") == "trial-two")
check("unknown trial id falls back to platform", HubLogic.continueTarget(cleared, "trial-nine") == "platform")
-- Round 103: four Trial Three unlock cases. Continue and nextAction must agree.
local noCleared = table.clone(started) :: any
noCleared.lastResult = ""
check("r103 no trials cleared: Trial One", HubLogic.continueTarget(noCleared) == "trial-one")
check("r103 no trials cleared: nextAction trial", HubLogic.nextAction(noCleared, true) == "trial")
check("r103 no trials cleared: Trial Three locked", HubLogic.trialUnlocked(noCleared, "trial-three") == false)
local oneCleared = table.clone(cleared) :: any
oneCleared.lastResult = ""
check("r103 trial one only: Trial Two", HubLogic.continueTarget(oneCleared) == "trial-two")
check("r103 trial one only: nextAction trial", HubLogic.nextAction(oneCleared, true) == "trial")
check("r103 trial one only: Trial Three locked", HubLogic.trialUnlocked(oneCleared, "trial-three") == false)
local t2cleared = Progress.recordTrialTwoClear(cleared, 200, 240, 300)
local bothCleared = table.clone(Progress.sanitize(t2cleared)) :: any
bothCleared.lastResult = ""
check("r103 both cleared: Trial Three", HubLogic.continueTarget(bothCleared) == "trial-three")
check("r103 both cleared: nextAction trial", HubLogic.nextAction(bothCleared, true) == "trial")
check("r103 both cleared: Trial Three unlocked", HubLogic.trialUnlocked(bothCleared, "trial-three") == true)
local t3cleared = table.clone(bothCleared) :: any
t3cleared.trialThreeClearCount = 1
t3cleared.trialThreeBestSeconds = 240
t3cleared.lastResult = ""
check("r103 all three cleared: platform", HubLogic.continueTarget(t3cleared) == "platform")
check("r103 all three cleared: nextAction board", HubLogic.nextAction(t3cleared, true) == "board")
local oldSave = Progress.sanitize({ marks = 12, clearCount = 2 })
check(
	"r103 old save without Trial Three fields loads clean",
	oldSave.trialThreeClearCount == 0 and oldSave.trialThreeBestSeconds == 0
)
check(
	"mid Trial One resumes Trial One on a cleared save",
	HubLogic.continueTarget(cleared, nil, "trial-one") == "trial-one"
)
check(
	"mid Trial One resumes Trial One on a fresh save",
	HubLogic.continueTarget(started, nil, "trial-one") == "trial-one"
)
check(
	"live Trial Two stays locked until Trial One is cleared",
	HubLogic.continueTarget(started, nil, "trial-two") == "trial-one"
)
local claimedOne = table.clone(cleared) :: any
claimedOne.lastResult = ""
check("nextAction with Trial One cleared is trial", HubLogic.nextAction(claimedOne, true) == "trial")
check("nextAction mid trial is trial", HubLogic.nextAction(claimedOne, true, "trial-one") == "trial")
local claimedTwo = table.clone(t2cleared) :: any
claimedTwo.lastResult = ""
check("nextAction both cleared is Trial Three", HubLogic.nextAction(claimedTwo, true) == "trial")

-- 7. Doors: two lines, Nocturne voice, no numbers, dates or promises.
check("two sealed doors", #TextData.Hub.Doors == 2)
for _, line in TextData.Hub.Doors do
	check(`door line is short: {line}`, #line <= 72)
	check(`door line has no digit: {line}`, string.find(line, "%d") == nil)
	check(`door line has no exclamation: {line}`, string.find(line, "!", 1, true) == nil)
	check(`door line has no ellipsis: {line}`, string.find(line, "%.%.%.") == nil)
	check(`door line has no coming soon: {line}`, string.find(string.lower(line), "coming soon", 1, true) == nil)
	check(`door line has no date: {line}`, string.find(string.lower(line), "date", 1, true) == nil)
end

-- 8. Source wiring: one beat per return, no new network or key change.
local menuHub = fs.readFile("src/client/Menu/MenuHub.luau")
local menuScene = fs.readFile("src/client/Menu/MenuScene.luau")
local menuStation = fs.readFile("src/client/Menu/MenuStation.luau")
local menuController = fs.readFile("src/client/Menu/MenuController.luau")
local flowService = fs.readFile("src/server/Services/FlowService.luau")
local trialService = SourceFiles.server()
local netSource = fs.readFile("src/shared/Net.luau")

check("hub board reads HubLogic", string.find(menuHub, "HubLogic.boardRows", 1, true) ~= nil)
check("hub board uses a SurfaceGui", string.find(menuHub, "SurfaceGui", 1, true) ~= nil)
check("hub has no billboard GUI", string.find(menuHub, "BillboardGui", 1, true) == nil)
check("hub has no network calls", string.find(menuHub, "InvokeServer", 1, true) == nil)
check("hub doors read TextData", string.find(menuHub, "TextData.Hub.Doors", 1, true) ~= nil)
check("station builds the hub", string.find(menuStation, "MenuHub.build", 1, true) ~= nil)
check("scene plays the return beat", string.find(menuScene, "HubLogic.returnBeat", 1, true) ~= nil)
check("scene beat runs once", string.find(menuScene, "beatDone", 1, true) ~= nil)
check("scene turns Watcher heads", string.find(menuScene, "watcher.head.CFrame", 1, true) ~= nil)
check("scene raises wall lamps", string.find(menuScene, "lamp.light.Brightness", 1, true) ~= nil)
check("scene prints keeper fail line", string.find(menuScene, "hub.keeper.setLine", 1, true) ~= nil)
check(
	"controller keeps platform on locked Continue",
	string.find(menuController, 'result.target == "platform"', 1, true) ~= nil
)
check("flow server resolves Continue", string.find(flowService, "HubLogic.continueTarget", 1, true) ~= nil)
check("flow server returns platform target", string.find(flowService, '"platform", nil', 1, true) ~= nil)
check("trial server records a fail", string.find(trialService, "Progress.recordFail", 1, true) ~= nil)
check("trial server gates TrialRequested", string.find(trialService, "HubLogic.continueTarget", 1, true) ~= nil)
check("payload carries target and trial id", string.find(netSource, "target:", 1, true) ~= nil)
-- Round 125 WLD-01 adds HubStartTrial and PatronPickChanged for the Pier Nine
-- hub; Continue is still the menu choice remote.
check("Continue remote still exists", string.find(netSource, "Config.Remotes.Continue", 1, true) ~= nil)
check("hub start remote exists", string.find(netSource, "Config.Remotes.HubStartTrial", 1, true) ~= nil)

-- 9. Part and light cost through the real scene builder mock.
local Mock = require("../tools/perf/mock")
local MenuHub = Mock.loadModule("src/client/Menu/MenuHub.luau")
local folder = Mock.Instance.new("Folder")
local handles = MenuHub.build(folder, { hasSave = true, progress = cleared })
local parts, lights, billboards = 0, 0, 0
for _, child in folder:GetDescendants() do
	if child:IsA("BasePart") then
		parts += 1
	elseif child:IsA("Light") then
		lights += 1
	elseif child:IsA("BillboardGui") then
		billboards += 1
	end
end
print(`hub additions: parts={parts} lights={lights}`)
-- Round 125 WLD-01: shrines, retrace booth and lantern raise the hub from 40 to 63 parts.
check("hub adds under 64 parts", parts <= 64 and parts == handles.parts)
check("hub adds at most 2 lights", lights <= 2 and lights == handles.lights)
check("hub uses no billboard GUI", billboards == 0)
check("hub board has labels with one clear", #handles.board.labels > 0)
check("hub has three Watchers", #handles.watchers == 3)
check("hub has two sealed doors", #handles.doors == 2)
check("hub has two wall lamps", #handles.wallLamps == 2)
check("wall lamp base is on for fail", handles.wallLamps[1].baseBrightness > 0)
check("clear lamp boost is a shade higher", handles.wallLamps[1].boostBrightness > handles.wallLamps[1].baseBrightness)

local blankFolder = Mock.Instance.new("Folder")
local blank = MenuHub.build(blankFolder, { hasSave = false })
check("no-save board creates no labels", #blank.board.labels == 0)
check("no-save keeper slip stays hidden", blank.keeper.slip.Transparency == 1)

if failures == 0 then
	print("hub.spec: all checks passed")
else
	error(`hub.spec: {failures} check(s) failed`)
end
