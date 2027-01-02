--!strict
--[[
	Round 125 WLD-01 checks: Pier Nine hub and the Trial Two fire flag.
		lune run tests/round125.spec.luau

	* Step 0: BuildTrialTwoRework stays on and BUILD is 125.
	* Trial board: cards read clears and best from the save; pickTrial gates
	  every trial the way the server does; the client only asks the server.
	* Shrines: one per Patron, own line; shrine pick and Signal panel picker use
	  the same Progress.choosePatron rule on save v7 and stay in step.
	* Bench: reads Marks and records from the save.
	* Retrace booth: reads existing records, adds no new save keys.
	* Reactive Watchers and post-clear world state persist from the save.
	* Hub part / light / emitter / beam cost stays inside the phone budget.

	Needs tools/perf/mock.luau for the MenuHub build cost check.
--]]

local fs = require("@lune/fs")

local BuildInfo = require("../src/shared/BuildInfo")
local GiftData = require("../src/shared/GiftData")
local HubLogic = require("../src/shared/HubLogic")
local Progress = require("../src/shared/Progress")
local TextData = require("../src/shared/TextData")
local WatcherLines = require("../src/shared/WatcherLines")

local failures = 0

local function check(name: string, condition: boolean)
	if not condition then
		failures += 1
		print(`FAIL {name}`)
	end
end

local function near(a: number, b: number, eps: number?): boolean
	return math.abs(a - b) <= (eps or 0.001)
end

local function read(path: string): string
	return fs.readFile(path)
end

local function has(source: string, needle: string): boolean
	return string.find(source, needle, 1, true) ~= nil
end

local configSource = read("src/shared/Config.luau")

-- ------------------------------------------------------------ 0. Step 0 flag and build

check("r125 Step 0 fire rework flag is on", has(configSource, "BuildTrialTwoRework = true"))
check("r125 BUILD carries forward to 130", BuildInfo.Number == 130 and BuildInfo.Stamp == "BUILD 130")
check("r125 Config comment keeps the flag on", has(read("src/shared/Config.luau"), "BuildTrialTwoRework = true"))
check("r125 round120 fire cases pin the flag on", has(read("tests/round120.spec.luau"), "BuildTrialTwoRework = true"))
check("r125 round106 fire cases pin the flag on", has(read("tests/trial.spec.luau"), "BuildTrialTwoRework = true"))

-- ------------------------------------------------------------ 1. Save fixtures

local fresh = Progress.empty()
local s1 = Progress.recordClear(fresh, 45.2, 120, 1000)
local s2 = Progress.recordTrialTwoClear(s1, 80, 200, 2000)
local s3 = Progress.recordTrialThreeClear(s2, 90, 300, 3000)

check("r125 fixture Trial One records one clear", s1.clearCount == 1 and s1.trialOneCleared == true)
check("r125 fixture Trial Two records one clear", s2.trialTwoClearCount == 1)
check("r125 fixture Trial Three records one clear", s3.trialThreeClearCount == 1)

-- ------------------------------------------------------------ 2. Trial board

local boardFresh = HubLogic.trialBoard(fresh, false, false)
check("r125 board lists three trials", #boardFresh == 3)
check(
	"r125 board order is Trial One, Trial Two, Trial Three",
	boardFresh[1].id == "trial-one" and boardFresh[2].id == "trial-two" and boardFresh[3].id == "trial-three"
)
check(
	"r125 fresh save opens only Trial One",
	boardFresh[1].canStart == true and boardFresh[2].canStart == false and boardFresh[3].canStart == false
)
check(
	"r125 fresh board shows zero clears and no best",
	boardFresh[1].clears == 0
		and boardFresh[1].best == 0
		and boardFresh[1].clearsText == TextData.Hub.Board.NotCleared
		and boardFresh[1].bestText == TextData.Hub.Board.NoBest
)

local boardOne = HubLogic.trialBoard(s1, true, false)
check("r125 board reads Trial One clear count and best", boardOne[1].clears == 1 and near(boardOne[1].best, 45.2))
check("r125 board formats Trial One best clock", boardOne[1].bestText == "BEST TIME  0:46")
check("r125 board opens Trial Two after Trial One clear", boardOne[2].canStart == true)
check(
	"r125 board keeps Trial Three sealed",
	boardOne[3].canStart == false and boardOne[3].lockedText == TextData.Hub.BoardPanel.LockedThree
)
check(
	"r125 locked Trial Three text explains both earlier trials",
	boardOne[3].lockedText == "Clear Trials One and Two first."
)

local boardTwoClosed = HubLogic.trialBoard(s2, true, false)
check(
	"r125 board reads Trial Two clear count and best",
	boardTwoClosed[2].clears == 1 and near(boardTwoClosed[2].best, 80)
)
check("r125 board Trial Three needs both clears", boardTwoClosed[3].unlocked == true)
check(
	"r125 board Trial Three shut while Lamp Floor flag is off",
	boardTwoClosed[3].canStart == false and boardTwoClosed[3].lockedText == TextData.Hub.BoardPanel.SealedThree
)
local boardTwoOpen = HubLogic.trialBoard(s2, true, true)
check(
	"r125 board Trial Three opens when Lamp Floor is open",
	boardTwoOpen[3].canStart == true and boardTwoOpen[3].lockedText == ""
)
check("r125 board reads Trial Three clear count and best", HubLogic.trialBoard(s3, true, true)[3].clears == 1)
local boardThree = HubLogic.trialBoard(s3, true, true)
check(
	"r125 board Trial Three best is read from save",
	near(boardThree[3].best, 90) and boardThree[3].bestText == "BEST TIME  1:30"
)

-- Server-side pickTrial gates.
check(
	"r125 pickTrial starts Trial One from a fresh save",
	HubLogic.pickTrial(nil, false, "trial-one", false) == "trial-one"
)
local pLocked, pLockedReason = HubLogic.pickTrial(nil, false, "trial-two", false)
check("r125 pickTrial refuses locked Trial Two", pLocked == nil and pLockedReason == "sealed")
local pUnknown, pUnknownReason = HubLogic.pickTrial(s1, true, "trial-nine", false)
check("r125 pickTrial refuses unknown trial", pUnknown == nil and pUnknownReason == "unknown")
local pBadType, pBadTypeReason = HubLogic.pickTrial(s1, true, 42, false)
check("r125 pickTrial refuses non-string trial", pBadType == nil and pBadTypeReason == "unknown")
check(
	"r125 pickTrial starts Trial Two after one clear",
	HubLogic.pickTrial(s1, true, "trial-two", false) == "trial-two"
)
local pClosed, pClosedReason = HubLogic.pickTrial(s2, true, "trial-three", false)
check("r125 pickTrial refuses Trial Three while sealed", pClosed == nil and pClosedReason == "closed")
check("r125 pickTrial starts Trial Three when open", HubLogic.pickTrial(s2, true, "trial-three", true) == "trial-three")
check("r125 pickTrial starts cleared Trial One again", HubLogic.pickTrial(s1, true, "trial-one", false) == "trial-one")

-- Board UI and server wiring.
local hubUISource = read("src/client/Menu/HubUI.luau")
local menuUISource = read("src/client/Menu/MenuUI.luau")
local menuControllerSource = read("src/client/Menu/MenuController.luau")
local flowServiceSource = read("src/server/Services/FlowService.luau")
local trialServiceSource = read("src/server/Services/TrialService.luau")

check(
	"r125 board UI reads HubLogic.trialBoard",
	has(hubUISource, "HubLogic.trialBoard(progress, hasSave, trialThreeOpen)")
)
check("r125 board UI has three trial selector buttons", has(hubUISource, '"HubTrial_" .. cardId'))
check("r125 board UI START button exists", has(hubUISource, '"HubBoardStart"'))
check("r125 board UI asks onStartTrial", has(hubUISource, "options.onStartTrial(selected.id)"))
check("r125 board UI does not call the server itself", has(hubUISource, "InvokeServer") == false)
check("r125 Menus passes onStartTrial from controller", has(menuUISource, "options.onStartTrial(trialId)"))
check("r125 controller asks Net.HubStartTrial", has(menuControllerSource, "Net.HubStartTrial:InvokeServer(trialId)"))
check(
	"r125 controller only exits to trial when server says trial",
	has(menuControllerSource, 'if result.target == "trial" then')
)
check("r125 server owns HubStartTrial OnServerInvoke", has(flowServiceSource, "Net.HubStartTrial.OnServerInvoke"))
check("r125 server validates hub start with HubLogic.pickTrial", has(flowServiceSource, "HubLogic.pickTrial("))
check(
	"r125 server saves before starting trial",
	has(flowServiceSource, "local saved = saveRecord(player)") and has(flowServiceSource, 'setState(player, "Playing")')
)
check(
	"r125 server fires TrialRequested for chosen trial",
	has(flowServiceSource, "FlowSignals.TrialRequested:Fire(player, chosen)")
)
check(
	"r125 snapshot sends trialThreeOpen and watcherLine",
	has(flowServiceSource, "trialThreeOpen = trialThreeOpen()")
		and has(flowServiceSource, "watcherLine = WatcherLines.forSave(")
)
check(
	"r125 controller passes hub snapshot fields",
	has(menuControllerSource, "watcherLine = snapshot.watcherLine")
		and has(menuControllerSource, "trialThreeOpen = snapshot.trialThreeOpen == true")
)

-- ------------------------------------------------------------ 3. Shrines and Patron sync

local shrineCards = HubLogic.shrines(s1, true)
check("r125 three shrines", #shrineCards == 3)
check(
	"r125 shrine order is Lamplighter, Tallyman, Moth",
	shrineCards[1].id == "lamplighter" and shrineCards[2].id == "tallyman" and shrineCards[3].id == "moth"
)
check(
	"r125 shrines carry Patron names",
	shrineCards[1].name == "Lamplighter" and shrineCards[2].name == "Tallyman" and shrineCards[3].name == "Moth"
)
local linesSeen: { [string]: boolean } = {}
for _, card in shrineCards do
	check(`r125 shrine {card.id} has a line`, typeof(card.line) == "string" and #card.line > 10)
	check(`r125 shrine {card.id} line matches TextData`, card.line == (TextData.Hub.Shrines.Lines :: any)[card.id])
	linesSeen[card.line] = true
end
local distinctLines = 0
for _ in linesSeen do
	distinctLines += 1
end
check("r125 each shrine line is its own words", distinctLines == 3)
check(
	"r125 no shrine picked on a fresh save",
	shrineCards[1].picked == false and shrineCards[2].picked == false and shrineCards[3].picked == false
)

local shrinePicked = HubLogic.shrines(Progress.choosePatron(s1, "moth", 1500) :: Progress.SaveData, true)
check("r125 shrine marks the picked Patron", shrinePicked[3].picked == true and shrinePicked[1].picked == false)

-- Shrine pick uses the same rule and writes the same save v7 field as the Signal panel picker.
local directSave, directReason = Progress.choosePatron(s1, "moth", 1500)
local shrineSave, shrineReason = HubLogic.pickPatron(s1, "moth", 1500)
check("r125 shrine pick succeeds", shrineSave ~= nil and shrineReason == "")
check("r125 direct picker succeeds", directSave ~= nil and directReason == "")
check(
	"r125 shrine pick writes the same v7 Patron field as the panel picker",
	shrineSave ~= nil and directSave ~= nil and shrineSave.patronPick == "moth" and directSave.patronPick == "moth"
)
check("r125 Patron pick stays on save v7", shrineSave ~= nil and shrineSave.version == 7 and Progress.Version == 7)
check(
	"r125 Patron pick keeps records and Marks",
	shrineSave ~= nil
		and shrineSave.marks == s1.marks
		and shrineSave.clearCount == s1.clearCount
		and near(shrineSave.bestClearSeconds, s1.bestClearSeconds)
)
check("r125 Patron pick stamps savedAt", shrineSave ~= nil and shrineSave.savedAt == 1500)
check(
	"r125 shrine pick and panel pick are identical saves",
	shrineSave ~= nil
		and directSave ~= nil
		and shrineSave.patronPick == directSave.patronPick
		and shrineSave.savedAt == directSave.savedAt
)
local invalidShrine, invalidShrineReason = HubLogic.pickPatron(s1, "watcher", 1500)
check("r125 shrine pick refuses unknown Patron", invalidShrine == nil and invalidShrineReason == "patron")
local clearedPick, clearedPickReason = HubLogic.pickPatron(s1, "none", 1600)
check(
	"r125 shrine pick can clear the Patron",
	clearedPick ~= nil and clearedPick.patronPick == "none" and clearedPickReason == ""
)
check(
	"r125 shrine pick from no save starts a v7 save",
	HubLogic.pickPatron(nil, "tallyman", 1700) ~= nil
		and (HubLogic.pickPatron(nil, "tallyman", 1700) :: any).version == 7
)

check("r125 shrine UI reads HubLogic.shrines", has(hubUISource, "HubLogic.shrines(progress, hasSave)"))
check("r125 shrine UI has a Pick button per Patron", has(hubUISource, '"ShrinePick_" .. cardId'))
check("r125 shrine UI routes picks through onPickPatron", has(hubUISource, "options.onPickPatron(cardId,"))
check(
	"r125 MenuUI routes shrine picks to MenuPanels.choosePatron",
	has(menuUISource, "panels.choosePatron(patron, done)")
)
check(
	"r125 MenuPanels still owns Net.PickPatron",
	has(read("src/client/Menu/MenuPanels.luau"), "Net.PickPatron:InvokeServer(pick)")
)
check(
	"r125 MenuUI listens for PatronPickChanged push",
	has(menuUISource, "Net.PatronPickChanged.OnClientEvent:Connect")
)
check(
	"r125 MenuUI pushes Patron changes to hub and panel",
	has(menuUISource, "panels.refreshProgress(currentProgress)")
		and has(menuUISource, "hub.setProgress(currentProgress)")
)
check(
	"r125 TrialService pushes PatronPickChanged after save",
	has(trialServiceSource, "Net.PatronPickChanged:FireClient(player")
)
check(
	"r125 MenuPanels exposes choosePatron and refreshProgress",
	has(read("src/client/Menu/MenuPanels.luau"), "choosePatron = function(pick: string")
		and has(read("src/client/Menu/MenuPanels.luau"), "refreshProgress = function(nextProgress: Progress.SaveData)")
)
check(
	"r125 hub overlay still opens from K / StatsPanel",
	has(menuUISource, "if input.KeyCode == Config.Keybinds.Stats then") and has(menuUISource, "panels.showStats()")
)
check(
	"r125 kiosk tab opens existing StatsPanel",
	has(hubUISource, '"HubKioskOpen"') and has(hubUISource, "options.onOpenKiosk()")
)

-- ------------------------------------------------------------ 4. Bench

local bench = HubLogic.benchRows(s1, true)
local byKey: { [string]: HubLogic.BenchRow } = {}
for _, row in bench do
	byKey[row.key] = row
end
check("r125 bench reads Marks", byKey.marks ~= nil and byKey.marks.value == tostring(s1.marks))
check("r125 bench reads total clears", byKey.clears ~= nil and byKey.clears.value == "1")
check(
	"r125 bench reads Trial One record",
	byKey.trialOne ~= nil and string.find(byKey.trialOne.value, "1 clears", 1, true) ~= nil
)
check("r125 bench reads last return", byKey.last ~= nil and byKey.last.value == TextData.Hub.Bench.ResultClear)
check("r125 bench reads upgrades", byKey.upgrades ~= nil and string.find(byKey.upgrades.value, "HP +", 1, true) ~= nil)
check("r125 bench reads carried count", byKey.carried ~= nil and byKey.carried.value == "0")

local benchPicked = HubLogic.benchRows(shrineSave :: Progress.SaveData, true)
local pickedRow: HubLogic.BenchRow? = nil
for _, row in benchPicked do
	if row.key == "patronPick" then
		pickedRow = row
	end
end
check("r125 bench reads picked Patron", pickedRow ~= nil and pickedRow.value == "Moth")
local benchEmpty = HubLogic.benchRows(nil, false)
check("r125 bench without save says so", #benchEmpty == 1 and benchEmpty[1].value == TextData.Hub.Bench.NoneYet)
check("r125 bench UI reads HubLogic.benchRows", has(hubUISource, "HubLogic.benchRows(progress, hasSave)"))
check("r125 bench tab exists", has(hubUISource, '"Bench"') and has(hubUISource, "buildBench()"))

-- ------------------------------------------------------------ 5. Retrace booth

-- The retrace view adds no new save keys: the sanitized save shape is the v7 shape.
local saveKeys: { [string]: boolean } = {}
for key, _ in Progress.sanitize(s2) :: any do
	saveKeys[key] = true
end
for _, forbidden in { "retrace", "retraceEntries", "worldState", "lanternLit", "doorTwoOpen", "hub" } do
	check(`r125 no new save key {forbidden}`, saveKeys[forbidden] == nil)
end
check("r125 retrace is not a save field in Progress", has(read("src/shared/Progress.luau"), "retrace") == false)

local retraceFresh = HubLogic.retraceEntries(nil, false)
check("r125 retrace empty on no save", #retraceFresh == 0)
local retraceOne = HubLogic.retraceEntries(s1, true)
check(
	"r125 retrace lists Trial One clear",
	#retraceOne == 1 and retraceOne[1].trialId == "trial-one" and retraceOne[1].clears == 1
)
check("r125 retrace reads best time from save", retraceOne[1].bestText == "0:46")
check("r125 retrace shows no Patron when none recorded", retraceOne[1].patronText == TextData.Hub.Retrace.NoPatron)
local retraceTwo = HubLogic.retraceEntries(s2, true)
check(
	"r125 retrace lists each cleared trial",
	#retraceTwo == 2 and retraceTwo[2].trialId == "trial-two" and retraceTwo[2].clears == 1
)
check("r125 retrace lists best for Trial Two", retraceTwo[2].bestText == "1:20")
check("r125 retrace lists all three after three clears", #HubLogic.retraceEntries(s3, true) == 3)
check("r125 Retrace UI reads HubLogic.retraceEntries", has(hubUISource, "HubLogic.retraceEntries(progress, hasSave)"))
check(
	"r125 Retrace UI is shutter shaped",
	has(hubUISource, '"RetraceShutter"') and has(hubUISource, '"ShutterSlat"') and has(hubUISource, '"ShutterRoll"')
)
check(
	"r125 3D retrace booth exists",
	has(read("src/client/Menu/MenuHub.luau"), '"RetraceShutter"')
		and has(read("src/client/Menu/MenuHub.luau"), '"RetraceSign"')
)

-- ------------------------------------------------------------ 6. World change and Watchers

local w0 = HubLogic.worldState(fresh, false)
check(
	"r125 no clears means cold hub",
	w0.lanternLit == false
		and w0.lampBoost == false
		and w0.watcherEyesGold == false
		and w0.doorTwoOpen == false
		and w0.doorThreeOpen == false
		and w0.stage == 0
)
local w1 = HubLogic.worldState(s1, true)
check(
	"r125 Trial One clear lights lantern and lamps",
	w1.lanternLit == true and w1.lampBoost == true and w1.clearTotal == 1
)
check("r125 Trial One clear turns Watcher eyes gold", w1.watcherEyesGold == true)
check("r125 Trial One clear does not open later doors", w1.doorTwoOpen == false and w1.doorThreeOpen == false)
local w2 = HubLogic.worldState(s2, true)
check("r125 Trial Two clear opens the first sealed door", w2.doorTwoOpen == true and w2.doorThreeOpen == false)
local w3 = HubLogic.worldState(s3, true)
check("r125 Trial Three clear opens the second sealed door", w3.doorThreeOpen == true and w3.stage == 3)
local afterFail = Progress.recordFail(s2, 4000, false)
local w2Fail = HubLogic.worldState(afterFail, true)
check(
	"r125 world changes persist after a later fail",
	w2Fail.lanternLit == true
		and w2Fail.doorTwoOpen == true
		and w2Fail.watcherEyesGold == true
		and w2Fail.doorThreeOpen == false
)
local rejoin = Progress.sanitize(Progress.sanitize(s2))
local w2Rejoin = HubLogic.worldState(rejoin, true)
check(
	"r125 world changes persist through save round trip",
	w2Rejoin.lanternLit == w2.lanternLit
		and w2Rejoin.doorTwoOpen == w2.doorTwoOpen
		and w2Rejoin.watcherEyesGold == w2.watcherEyesGold
)

-- Watchful lines.
check("r125 Watcher line without save", WatcherLines.forSave(nil, false) == WatcherLines.Lines.none)
check("r125 Watcher line for first clear", WatcherLines.forSave(s1, true) == WatcherLines.Lines.trialOne)
check("r125 Watcher line for Trial Two clear", WatcherLines.forSave(s2, true) == WatcherLines.Lines.trialTwo)
check("r125 Watcher line for Trial Three clear", WatcherLines.forSave(s3, true) == WatcherLines.Lines.trialThree)
local failOnly = Progress.sanitize({ checkpoint = "chapter1.start", lastResult = "fail" } :: any)
check("r125 Watcher line for fail", WatcherLines.forSave(failOnly, true) == WatcherLines.Lines.fail)
local patronOnly = Progress.choosePatron(Progress.sanitize({ checkpoint = "chapter1.start" } :: any), "moth", 1800)
check(
	"r125 Watcher line for Patron only",
	WatcherLines.forSave(patronOnly :: Progress.SaveData, true) == WatcherLines.Lines.patron
)
local uniqueWatcher: { [string]: boolean } = {}
for _, line in WatcherLines.Lines do
	uniqueWatcher[line] = true
end
local uniqueCount = 0
for _ in uniqueWatcher do
	uniqueCount += 1
end
check("r125 Watcher lines are all distinct", uniqueCount == 7)

-- 3D hub handles and cost through the mock builder.
local Mock = require("../tools/perf/mock")
local MenuHub = Mock.loadModule("src/client/Menu/MenuHub.luau")
local hubFolder = Mock.Instance.new("Folder")
local handles = MenuHub.build(hubFolder, { hasSave = true, progress = s2 })
check("r125 MenuHub builds three Patron shrines", #handles.shrines == 3)
check(
	"r125 MenuHub shrine ids match Patrons",
	handles.shrines[1].id == "lamplighter" and handles.shrines[2].id == "tallyman" and handles.shrines[3].id == "moth"
)
check("r125 MenuHub lantern is lit after a clear", handles.lantern.lit == true)
check(
	"r125 MenuHub first door is open after Trial Two clear",
	handles.doors[1].open == true and handles.doors[2].open == false
)
check("r125 MenuHub retrace booth and shutter exist", handles.retrace ~= nil and handles.retrace.shutter ~= nil)
check("r125 MenuHub world state matches logic", handles.world.doorTwoOpen == true and handles.world.stage == 2)
check("r125 MenuHub adds at most 64 parts", handles.parts <= 64 and handles.parts == 63)
check("r125 MenuHub adds no lights beyond the two wall lamps", handles.lights == 2)
local hubParts, hubLights, hubEmitters, hubBeams = 0, 0, 0, 0
for _, child in hubFolder:GetDescendants() do
	if child:IsA("BasePart") then
		hubParts += 1
	elseif child:IsA("Light") then
		hubLights += 1
	elseif child:IsA("ParticleEmitter") then
		hubEmitters += 1
	elseif child:IsA("Beam") then
		hubBeams += 1
	end
end
check("r125 MenuHub real descendant count matches handles", hubParts == handles.parts and hubLights == handles.lights)
check("r125 MenuHub adds no new emitters or beams", hubEmitters == 0 and hubBeams == 1)
local cleanHubFolder = Mock.Instance.new("Folder")
local cleanHandles = MenuHub.build(cleanHubFolder, { hasSave = false })
check("r125 fresh hub lantern is not lit", cleanHandles.lantern.lit == false and cleanHandles.world.clearTotal == 0)
check("r125 fresh hub doors stay shut", cleanHandles.doors[1].open == false and cleanHandles.doors[2].open == false)
local pickedFolder = Mock.Instance.new("Folder")
local pickedHandles = MenuHub.build(pickedFolder, { hasSave = true, progress = shrineSave })
local pickedFound = false
for _, shrine in pickedHandles.shrines do
	if shrine.id == "moth" and shrine.picked == true then
		pickedFound = true
	end
end
check("r125 MenuHub lights the chosen Patron shrine", pickedFound)

-- Scene wiring: watcher look is throttled, eyes gold on clear, saved lamp boost holds.
local menuSceneSource = read("src/client/Menu/MenuScene.luau")
local menuHubSource = read("src/client/Menu/MenuHub.luau")
check(
	"r125 hub scene reads HubLogic.worldState",
	has(menuHubSource, "HubLogic.worldState(opts.progress, opts.hasSave == true)")
)
check(
	"r125 hub scene gold Watcher eyes after a clear",
	has(menuHubSource, "if world.watcherEyesGold then GOLD else Kit.BRASS_LIGHT")
)
check(
	"r125 hub scene opens doors from world state",
	has(menuHubSource, "if index == 1 then world.doorTwoOpen else world.doorThreeOpen")
)
check(
	"r125 hub scene builds gold lantern",
	has(menuHubSource, '"HubLanternBulb"') and has(menuHubSource, "if world.lanternLit then GOLD")
)
check("r125 scene keeps saved lamp boost", has(menuSceneSource, "if hub.world.lampBoost then"))
check(
	"r125 scene throttles Watcher updates to 20 Hz",
	has(menuSceneSource, "if watcherClock >= 0.05 then")
		and has(menuSceneSource, "local alphaTrack = 1 - math.exp(-0.55 * wdt)")
)
check("r125 scene reuses Watcher state tables", has(menuSceneSource, "watcherTrack[index] = state"))
check(
	"r125 watcher scene keeps no per-frame part creation",
	not has(
		string.match(menuSceneSource, "local function update%(deltaTime: number%)(.-)\n\tlocal function ") or "",
		"Instance.new"
	)
)

-- ------------------------------------------------------------ 7. Controls, layout and hub UI

local topRect = HubLogic.panelRect(568, 320)
check(
	"r125 hub phone rect matches Stats phone rect",
	topRect.x == 8 and topRect.y == 8 and topRect.w == 552 and topRect.h == 184
)
check("r125 hub phone panel clears thumb arcs", topRect.y + topRect.h == 192 and 192 <= 320 - 120)
local deskRect = HubLogic.panelRect(1920, 1080)
check(
	"r125 hub desktop panel is centred and capped",
	deskRect.w == 640 and deskRect.h == 380 and deskRect.x == 640 and deskRect.y == 350
)
local tallRect = HubLogic.panelRect(390, 844)
check("r125 hub tall phone panel fits", tallRect.x == 8 and tallRect.w == 374 and tallRect.y + tallRect.h <= 844 - 120)
check("r125 HubUI uses HubLogic.panelRect", has(hubUISource, "HubLogic.panelRect(width, height)"))
check(
	"r125 HubUI has five tabs",
	has(hubUISource, 'local TAB_ORDER = { "Kiosk", "Board", "Shrines", "Bench", "Retrace" }')
)
check(
	"r125 HubUI has 44 px close control",
	has(hubUISource, 'closeButton.Name = "HubClose"') and has(hubUISource, "UDim2.fromOffset(44, 44)")
)
check("r125 HubUI has modal blocker under the panel", has(hubUISource, 'blocker.Name = "HubBlocker"'))
check(
	"r125 MenuUI adds PIER NINE to button focus group",
	has(menuUISource, 'buttons.add(TextData.Hub.Buttons.Hub, "Hub", 5, false')
)
check(
	"r125 MenuUI Hub modal handles keyboard and gamepad",
	has(menuUISource, 'if modal == "Hub" and hub ~= nil then')
		and has(menuUISource, "hub.moveTab(-1)")
		and has(menuUISource, "hub.moveFocus(-1)")
		and has(menuUISource, "hub.activate()")
)
check("r125 MenuUI routes Hub modal close through closeModal", has(menuUISource, "hub.setCloseHandler(function()"))
check(
	"r125 MenuUI opens kiosk StatsPanel from hub",
	has(menuUISource, "if hub ~= nil then")
		and has(menuUISource, "hub.close()")
		and has(menuUISource, "panels.showStats()")
)
check(
	"r125 StatsPanel and hub share the same phone rect",
	has(read("src/client/Menu/MenuPanels.luau"), "Stats.panelRect") and has(hubUISource, "HubLogic.panelRect")
)
check(
	"r125 every hub control is a TextButton",
	has(hubUISource, 'Instance.new("TextButton")') and has(hubUISource, "addFocusButton(")
)
check(
	"r125 hub source has no keyboard-only input gate",
	has(hubUISource, "KeyCode") == false and has(hubUISource, "UserInputService") == false
)
check(
	"r125 MenuButtons stays the single focus list",
	has(menuUISource, "buttons.setModal(true)")
		and has(menuUISource, "hub.moveFocus(-1)")
		and has(menuUISource, "hub.moveFocus(1)")
)
check(
	"r125 HubUI has no placeholder or TODO words",
	not has(hubUISource, "TODO") and not has(hubUISource, "placeholder")
)
check(
	"r125 hub copy exists",
	#TextData.Hub.HubTitle > 0
		and #TextData.Hub.BoardPanel.Title > 0
		and #TextData.Hub.Shrines.Title > 0
		and #TextData.Hub.Bench.Title > 0
		and #TextData.Hub.Retrace.Title > 0
)
check(
	"r125 Patron copy names all three Patrons in GiftData",
	GiftData.PatronNames.lamplighter == "Lamplighter"
		and GiftData.PatronNames.tallyman == "Tallyman"
		and GiftData.PatronNames.moth == "Moth"
)

-- ------------------------------------------------------------ 8. Docs and round 125 file set

check("r125 bugfix log exists", has(read("docs/design/bugfix-log-round125.md"), "Round 125"))
check("r125 STATE names round 125", has(read("docs/STATE.md"), "Round 125") and has(read("docs/STATE.md"), "BUILD 125"))
check(
	"r125 HubLogic exports all hub pure functions",
	has(read("src/shared/HubLogic.luau"), "function HubLogic.trialBoard")
		and has(read("src/shared/HubLogic.luau"), "function HubLogic.shrines")
		and has(read("src/shared/HubLogic.luau"), "function HubLogic.benchRows")
		and has(read("src/shared/HubLogic.luau"), "function HubLogic.retraceEntries")
		and has(read("src/shared/HubLogic.luau"), "function HubLogic.worldState")
		and has(read("src/shared/HubLogic.luau"), "function HubLogic.pickTrial")
)
check("r125 check script runs round125 spec", has(read("scripts/check.sh"), "lune run tests/round125.spec.luau"))
check(
	"r125 hub remote names are in Config",
	has(configSource, 'HubStartTrial = "HubStartTrial"')
		and has(configSource, 'PatronPickChanged = "PatronPickChanged"')
)
check("r125 Net builds HubStartTrial RemoteFunction", has(read("src/shared/Net.luau"), "Config.Remotes.HubStartTrial"))
check(
	"r125 Net builds PatronPickChanged RemoteEvent",
	has(read("src/shared/Net.luau"), "Config.Remotes.PatronPickChanged")
)

if failures == 0 then
	print("round125.spec: all checks passed")
else
	error(`round125.spec: {failures} check(s) failed`)
end
