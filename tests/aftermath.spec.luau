--!strict
--[[
	Checks for the round 18 reward aftermath: one stage per clear, the Patron
	offer on the second clear, the Marks each choice pays, the persistent Patron
	mark on the hub board, and the copy rules. Runs with Lune:
		lune run tests/aftermath.spec.luau
--]]

local fs = require("@lune/fs")

local Aftermath = require("../src/shared/Aftermath")
local HubLogic = require("../src/shared/HubLogic")
local Progress = require("../src/shared/Progress")
local TextData = require("../src/shared/TextData")
local TrialData = require("../src/shared/TrialData")

local failures = 0

local function check(name: string, condition: boolean)
	if not condition then
		failures += 1
		print(`FAIL {name}`)
	end
end

local function boardValue(save: any, key: string): string?
	for _, row in HubLogic.boardRows(save, true) do
		if row.key == key then
			return row.text
		end
	end
	return nil
end

-- 1. One stage per clear. Clear 1 notices, clear 2 offers a Patron, clear 3
-- counts with a second Patron, clear 4 waits.
check("no clear has no stage", Aftermath.stage(0) == nil)
check("bad count has no stage", (Aftermath.stage("two" :: any)) == nil)
check("first clear notices", Aftermath.stage(1) == "notice")
check("second clear offers a Patron", Aftermath.stage(2) == "patron")
check("third clear counts a second Patron", Aftermath.stage(3) == "favor")
check("fourth clear waits for a later round", Aftermath.stage(4) == nil)
check("fifth clear has no stage", Aftermath.stage(5) == nil)

-- 2. The offer pays two different amounts, accept pays more.
check("accept pays 20", Aftermath.gainFor("accept") == 20 and Aftermath.AcceptMarks == 20)
check("decline pays 5", Aftermath.gainFor("decline") == 5 and Aftermath.DeclineMarks == 5)
check("accept pays more than decline", Aftermath.AcceptMarks > Aftermath.DeclineMarks)
check("third clear pays 10 flat", Aftermath.gainFor("favor") == 10 and Aftermath.ThirdMarks == 10)
check("unknown choice pays nothing", Aftermath.gainFor("nobody") == 0)
check("second Patron is the Tallyman", Aftermath.ThirdPatronId == "tallyman" and Aftermath.ThirdClear == 3)
check("Patron is the Lamplighter", Aftermath.PatronId == "lamplighter")
check("short name for the board", Aftermath.shortName("lamplighter") == "LAMPLIGHTER")
check("unknown Patron has no short name", Aftermath.shortName("nobody") == "")

-- 3. Two clears, then the Patron choice on saved progress.
local one = Progress.recordClear(Progress.empty(), 80, 120, 100)
check("one clear has no mark yet", boardValue(one, "patronMark") == "PATRON MARK  //  NONE")
local two = Progress.recordClear(one, 70, 145, 200)
check("two clears count two", two.clearCount == 2)
check("two clears still have no mark", boardValue(two, "patronMark") == "PATRON MARK  //  NONE")
check(
	"start of the offer is clear two",
	Aftermath.stage(one.clearCount) == "notice" and Aftermath.stage(two.clearCount) == "patron"
)

local base = two.marks
local accepted =
	Progress.applyAftermath(two, "accept", Aftermath.AcceptMarks, Aftermath.DeclineMarks, Aftermath.PatronId, 300)
check("accept adds 20 Marks", accepted.marks == base + 20)
check("accept sets the Patron", accepted.patron == "lamplighter" and accepted.patronMarkHeld == true)
check("accept board shows the mark", boardValue(accepted, "patronMark") == "PATRON MARK  //  LAMPLIGHTER")
check("accept does not change the clear count", accepted.clearCount == 2)
check("accept keeps the input untouched", two.marks == base and two.patronMarkHeld == false)
local acceptedSaved = Progress.sanitize(accepted)
check("the mark survives sanitize", acceptedSaved.patron == "lamplighter" and acceptedSaved.patronMarkHeld == true)
check("the mark survives the board read", boardValue(acceptedSaved, "patronMark") == "PATRON MARK  //  LAMPLIGHTER")

local declined =
	Progress.applyAftermath(two, "decline", Aftermath.AcceptMarks, Aftermath.DeclineMarks, Aftermath.PatronId, 300)
check("decline adds 5 Marks", declined.marks == base + 5)
check("decline sets no Patron", declined.patron == "" and declined.patronMarkHeld == false)
check("decline board shows no mark", boardValue(declined, "patronMark") == "PATRON MARK  //  NONE")
check("decline pays fewer than accept", declined.marks < accepted.marks)

-- A decline never clears a mark the player already holds.
local heldDecline =
	Progress.applyAftermath(accepted, "decline", Aftermath.AcceptMarks, Aftermath.DeclineMarks, Aftermath.PatronId, 400)
check("a later decline keeps a held mark", heldDecline.patronMarkHeld == true and heldDecline.patron == "lamplighter")
check("a later decline still pays 5", heldDecline.marks == accepted.marks + 5)

-- Accept clamps at the purse cap and refuses an unknown Patron.
local full = Progress.empty()
full.marks = Progress.MaxMarks - 3
local capped = Progress.applyAftermath(full, "accept", 20, 5, Aftermath.PatronId, 500)
check("accept clamps at the purse cap", capped.marks == Progress.MaxMarks)
local unknown = Progress.applyAftermath(two, "accept", 20, 5, "nobody", 600)
check("unknown Patron still pays but sets no mark", unknown.marks == base + 20 and unknown.patronMarkHeld == false)

-- 4b. Third clear: flat Marks, no choice, Patron and mark untouched.
local three = Progress.recordClear(Progress.sanitize(accepted), 65, 145, 700)
check("three clears count three", three.clearCount == 3 and Aftermath.stage(three.clearCount) == "favor")
local favored = Progress.applyFavor(three, Aftermath.ThirdMarks, 710)
check("favor adds 10 Marks", favored.marks == three.marks + 10)
check("favor keeps the Patron and mark", favored.patron == "lamplighter" and favored.patronMarkHeld == true)
check("favor keeps the board mark", boardValue(favored, "patronMark") == "PATRON MARK  //  LAMPLIGHTER")
check("favor keeps the clear count", favored.clearCount == 3)
check("favor leaves the input untouched", three.marks == favored.marks - 10)
local favoredSaved = Progress.sanitize(favored)
check("favor survives sanitize", favoredSaved.marks == favored.marks and favoredSaved.patronMarkHeld == true)
local noMarkFavored = Progress.applyFavor(two, Aftermath.ThirdMarks, 720)
check("favor sets no mark on its own", noMarkFavored.patronMarkHeld == false)
local fullFavor = Progress.empty()
fullFavor.marks = Progress.MaxMarks - 3
check("favor clamps at the purse cap", Progress.applyFavor(fullFavor, 10, 730).marks == Progress.MaxMarks)

-- 4. The board keeps its rows and adds the mark row once.
local rows = HubLogic.boardRows(accepted, true)
check("board has nine rows", #rows == 9)
check("mark row is last", rows[#rows].key == "patronMark")
check("board keeps the carried Patron row", boardValue(accepted, "patron") == "NOT CARRIED BACK YET")

-- 5. Copy: short, no hyphens, no exclamation, no emoji.
local clear = TextData.Trial.Clear
local lines = {
	clear.AftermathPatronTitle,
	clear.AftermathPatronName,
	clear.AftermathPatronLine,
	clear.AftermathNote,
	clear.AftermathAccept,
	clear.AftermathDecline,
	clear.AftermathAcceptLine,
	clear.AftermathDeclineLine,
	clear.AftermathFavorTitle,
	clear.AftermathFavorName,
	clear.AftermathFavorLine,
	clear.AftermathFavorNote,
	TextData.TrialTwo.KioskMoment.FlareTitle,
	TextData.TrialTwo.KioskMoment.FlareLine,
	TextData.TrialTwo.Clear.AftermathSkip,
	TextData.TrialTwo.PatronCall.AcceptBeatTitle,
	TextData.TrialTwo.PatronCall.AcceptBeatLine,
	TextData.TrialTwo.PatronCall.AcceptBeatNote,
	TextData.TrialTwo.PatronCall.DeclineBeatTitle,
	TextData.TrialTwo.PatronCall.DeclineBeatLine,
	TextData.TrialTwo.PatronCall.DeclineBeatNote,
	TextData.Hub.Board.PatronMark,
	TextData.Hub.Board.NoPatronMark,
}
for index, line in lines do
	check(`aftermath line {index} is short`, #line > 0 and #line <= TextData.Rule.MaxLine)
	check(`aftermath line {index} has no hyphen`, string.find(line, "-", 1, true) == nil)
	check(`aftermath line {index} has no exclamation`, string.find(line, "!", 1, true) == nil)
end
check("voice line starts with PATRON:", string.find(clear.AftermathPatronLine, "PATRON:", 1, true) == 1)
check("accept line names the Patron", string.find(clear.AftermathAcceptLine, "Lamplighter", 1, true) ~= nil)
check("accept line carries the gain", string.find(clear.AftermathAcceptLine, "{gain}", 1, true) ~= nil)
check("decline line carries the gain", string.find(clear.AftermathDeclineLine, "{gain}", 1, true) ~= nil)
check("voice line starts with PATRON:", string.find(clear.AftermathFavorLine, "PATRON:", 1, true) == 1)
check("favor line keeps 10 Marks", string.find(clear.AftermathFavorLine, "10 Marks", 1, true) ~= nil)
check("favor note carries the gain", string.find(clear.AftermathFavorNote, "{gain}", 1, true) ~= nil)
check("accept beat names 50 Marks", string.find(TextData.TrialTwo.PatronCall.AcceptBeatLine, "50", 1, true) ~= nil)
check("decline beat names 20 Marks", string.find(TextData.TrialTwo.PatronCall.DeclineBeatLine, "20", 1, true) ~= nil)

-- 6. Source wiring: server sends the stage, client draws the card, hub reads the row.
local trialService = fs.readFile("src/server/Services/TrialService.luau")
local trialHud = fs.readFile("src/client/Trial/TrialHud.luau")
local netSource = fs.readFile("src/shared/Net.luau")
local hubSource = fs.readFile("src/shared/HubLogic.luau")
check("server reads Aftermath.stage", string.find(trialService, "Aftermath.stage(progress.clearCount)", 1, true) ~= nil)
check("server pays the third clear favor", string.find(trialService, "Progress.applyFavor", 1, true) ~= nil)
local flowSource = fs.readFile("src/server/Services/FlowService.luau")
check(
	"ENTER THE LINE replays Trial One",
	string.find(flowSource, 'HubLogic.continueTarget(record.data.progress, "trial-one")', 1, true) ~= nil
)
check(
	"flow names the trial it requests",
	string.find(flowSource, "FlowSignals.TrialRequested:Fire(player, trialId)", 1, true) ~= nil
)
check(
	"server still blocks a favor choice",
	string.find(trialService, 'trial.aftermathStage ~= "patron"', 1, true) ~= nil
)
check("server handles AftermathAccept", string.find(trialService, 'action == "AftermathAccept"', 1, true) ~= nil)
check(
	"server saves the mark on accept",
	string.find(trialService, "applyPatronMark(player, Aftermath.PatronId)", 1, true) ~= nil
)
check("server applies the choice to the save", string.find(trialService, "Progress.applyAftermath", 1, true) ~= nil)
check("snapshot carries aftermathStage", string.find(netSource, "aftermathStage: string?", 1, true) ~= nil)
check("client opens the Patron beat", string.find(trialHud, "openPatronBeat()", 1, true) ~= nil)
check(
	"client opens the favor beat",
	string.find(trialHud, "openFavorBeat(snapshot.aftermathGain or 0)", 1, true) ~= nil
)
check(
	"client opens the Trial Two outcome beat",
	string.find(trialHud, 'openOutcomeBeat(snapshot.patronChosen or "none")', 1, true) ~= nil
)
check("client opens the Brass Flare card", string.find(trialHud, "openBrassBeat()", 1, true) ~= nil)
check(
	"Trial Two Patron Call carries the beat lines",
	TrialData.TrialTwo.PatronCall.AcceptBeatTitle == TextData.TrialTwo.PatronCall.AcceptBeatTitle
		and TrialData.TrialTwo.PatronCall.DeclineBeatLine == TextData.TrialTwo.PatronCall.DeclineBeatLine
		and TrialData.TrialTwo.PatronCall.AcceptMarks == 50
		and TrialData.TrialTwo.PatronCall.DeclineCost == 20
		and TrialData.TrialTwo.PatronCall.FlarePledge == 1
)
check(
	"touch pack buttons are 44 px high",
	string.find(trialHud, "setRect(invUse, { x = invW - 104, y = invH - 50, w = 96, h = 44 })", 1, true) ~= nil
		and string.find(trialHud, "setRect(invClose, { x = 8, y = invH - 50, w = 88, h = 44 })", 1, true) ~= nil
)
check(
	"Trial Two wave 4 is the close call",
	TrialData.TrialTwo.Waves[4].closeCall == true and TrialData.TrialTwo.Waves[4].at == 215
)
check("client sends AftermathAccept", string.find(trialHud, 'onAction("AftermathAccept", nil)', 1, true) ~= nil)
check("client sends AftermathDecline", string.find(trialHud, 'onAction("AftermathDecline", nil)', 1, true) ~= nil)
check("client closes the beat on the server result", string.find(trialHud, "snapshot.aftermathDone", 1, true) ~= nil)
check("hub board reads the mark", string.find(hubSource, "patronMarkHeld", 1, true) ~= nil)

if failures == 0 then
	print("aftermath.spec: all checks passed")
else
	error(`aftermath.spec: {failures} check(s) failed`)
end
