--!strict
--[[
	Headless checks for Trial One: "Next Stop" and Trial Two: "The Long Platform".
	Runs outside Roblox with Lune:
		lune run tests/trial.spec.luau

	Trial One's core, source, arena and feedback checks live in tests/trial/.
	Trial Two's checks are in this file: unlock gate, Loam numbers and tell,
	purse carry in and out, clear reward, Patron costs, retry and save failure.
--]]

local TrialData = require("../src/shared/TrialData")
local TrialLogic = require("../src/shared/TrialLogic")
local Progress = require("../src/shared/Progress")
local TextData = require("../src/shared/TextData")

local failures = 0

local function check(name: string, condition: boolean)
	if not condition then
		failures += 1
		print(`FAIL {name}`)
	end
end

require("./trial/one_core")(check)
require("./trial/one_support")(check)

-- ------------------------------------------------------------ Trial Two: The Long Platform

local T2 = TrialData.TrialTwo
local twoEmpty = Progress.empty()
check(
	"Trial Two stays locked until Trial One clears",
	not Progress.isTrialTwoUnlocked(twoEmpty)
		and not Progress.isTrialTwoUnlocked(Progress.sanitize({ checkpoint = "chapter1.wave3" }))
)
local twoUnlocked = Progress.recordClear(twoEmpty, 200, TrialLogic.clearMarks(true), 500)
check(
	"Trial One clear unlocks Trial Two and Step Through",
	Progress.isTrialTwoUnlocked(twoUnlocked)
		and TrialLogic.canStepThrough("trial-one", "Clear", true)
		and not TrialLogic.canStepThrough("trial-one", "Active", true)
		and not TrialLogic.canStepThrough("trial-two", "Clear", true)
		and TrialLogic.menuTrialId(true) == "trial-two"
		and TrialLogic.menuTrialId(false) == "trial-one"
)
check(
	"legacy cleared save opens Trial Two",
	Progress.isTrialTwoUnlocked(Progress.sanitize({ checkpoint = "chapter1.clear" }))
)
check(
	"Trial Two is The Long Platform with four waves inside 4:30",
	T2.Station == "The Long Platform"
		and T2.Clock.Seconds == 270
		and #T2.Waves == 4
		and T2.Waves[1].at == 20
		and T2.Waves[2].at == 85
		and T2.Waves[3].at == 150
		and T2.Waves[4].at == 215
)
check(
	"Loam is slower and hits harder than Silt",
	T2.Loam.Speed == 5.5
		and T2.Loam.Speed < TrialData.Silt.Speed
		and T2.Loam.Damage == 15
		and T2.Loam.Damage > TrialData.Silt.Damage
		and T2.Loam.Windup == 1.0
		and T2.Loam.Windup > TrialData.Silt.Windup
		and T2.Loam.Cooldown == 2.4
		and T2.Loam.AttackRange == 3.4
		and T2.Loam.Health == 40
		and T2.Loam.Health > TrialData.Silt.Health
)
check(
	"Loam takes 3 iron baton hits or 4 plain swings",
	TrialLogic.hitsToKill(T2.Loam.Health, true) == 3 and TrialLogic.hitsToKill(T2.Loam.Health, false) == 4
)
check(
	"Loam has its own look and brow tell",
	T2.LoamLook.PartCount == 8
		and T2.LoamLook.BrowSize ~= nil
		and T2.LoamLook.TellColor ~= nil
		and T2.LoamLook.BodySize[1] > TrialData.SiltLook.BodySize[1]
)
local waveSilt, waveLoam = 0, 0
for _, wave in T2.Waves do
	for _, entry in wave.spawn do
		if entry.kind == "Loam" then
			waveLoam += 1
		else
			waveSilt += 1
		end
	end
end
check("Trial Two sends 9 Silt and 6 Loam", waveSilt == 9 and waveLoam == 6)
check(
	"Trial Two pays 200 plus 40 team bonus",
	TrialLogic.trialTwoClearMarks(true) == 240
		and TrialLogic.trialTwoClearMarks(false) == 200
		and TrialLogic.clearReward("trial-two", true) == 240
		and TrialLogic.clearReward("trial-one", true) == 175
)
local twoPurseStart, twoPurseGranted = TrialLogic.claimTrialTwoPurse(100, false)
local twoPurseAgain, twoPurseAgainGranted = TrialLogic.claimTrialTwoPurse(twoPurseStart, twoPurseGranted)
check(
	"Trial Two starting purse is 60 once",
	T2.StartingPurse == 60
		and twoPurseStart == 160
		and twoPurseGranted == true
		and twoPurseAgain == 160
		and twoPurseAgainGranted == true
)
local cleanBag = TrialLogic.emptyBag()
local flareBought = TrialLogic.buy(100, T2.Kiosk.SignalFlare.id, cleanBag)
check(
	"Brass Flare is the new 80 Mark push item",
	T2.Kiosk.SignalFlare.name == "Brass Flare"
		and T2.Kiosk.SignalFlare.price == 80
		and #TrialData.KioskList == 2
		and #T2.KioskList == 3
		and flareBought.ok
		and flareBought.marks == 20
		and flareBought.bag.signalFlare == true
		and not TrialLogic.buy(100, T2.Kiosk.SignalFlare.id, flareBought.bag).ok
)

-- Purse and goods carry into Trial Two, and the clear reward carries back out.
local carriedOne = Progress.recordClear(Progress.empty(), 200, 175, 10)
carriedOne.marks = 300
carriedOne.kiosk = { bandage = 1, ironBaton = true, signalFlare = false }
carriedOne.patron = "moth"
carriedOne.patronMarkHeld = true
local carriedSealed = Progress.sanitize(carriedOne)
local t2MarksIn, t2PurseFlag = TrialLogic.claimTrialTwoPurse(carriedSealed.marks, carriedSealed.trialTwoPurseGranted)
check("carried purse plus Trial Two stipend", carriedSealed.marks == 300 and t2MarksIn == 360 and t2PurseFlag == true)
local t2FlareBuy = TrialLogic.buy(t2MarksIn, T2.Kiosk.SignalFlare.id, carriedSealed.kiosk)
local carriedIntoTwo = Progress.sanitize({
	chapter = 1,
	checkpoint = "chapter1.clear",
	marks = t2FlareBuy.marks,
	kiosk = {
		bandage = t2FlareBuy.bag.bandage,
		ironBaton = t2FlareBuy.bag.ironBaton,
		signalFlare = t2FlareBuy.bag.signalFlare,
	},
	patron = carriedSealed.patron,
	patronMarkHeld = true,
	trialOneCleared = true,
	trialTwoPurseGranted = true,
	bestClearSeconds = 200,
	clearCount = 1,
})
local t2Cleared = Progress.recordTrialTwoClear(carriedIntoTwo, 245, TrialLogic.trialTwoClearMarks(true), 20)
check(
	"Trial Two buy and clear carry out",
	t2FlareBuy.marks == 280
		and t2Cleared.marks == 520
		and t2Cleared.kiosk.bandage == 1
		and t2Cleared.kiosk.ironBaton == true
		and t2Cleared.kiosk.signalFlare == true
		and t2Cleared.patron == "moth"
		and t2Cleared.patronMarkHeld == true
		and t2Cleared.trialTwoClearCount == 1
		and t2Cleared.trialTwoBestSeconds == 245
		and t2Cleared.bestClearSeconds == 200
		and t2Cleared.clearCount == 1
)
local t2Faster = Progress.recordTrialTwoClear(t2Cleared, 230, 200, 30)
local t2Slower = Progress.recordTrialTwoClear(t2Faster, 260, 200, 40)
check(
	"Trial Two keeps its own best time and clear count",
	t2Faster.trialTwoBestSeconds == 230
		and t2Slower.trialTwoBestSeconds == 230
		and t2Slower.trialTwoClearCount == 3
		and t2Slower.bestClearSeconds == 200
		and t2Slower.clearCount == 1
)

-- Trial Two Patron beat: both choices cost something.
local patronBase = Progress.sanitize({
	checkpoint = "chapter1.clear",
	trialOneCleared = true,
	marks = 100,
	kiosk = { bandage = 1, ironBaton = true, signalFlare = true },
})
local twoAccepted =
	Progress.applyTrialTwoPatron(patronBase, "moth", T2.PatronCall.AcceptMarks, T2.PatronCall.DeclineCost, 50)
check(
	"Trial Two Patron accept pays 50 and pledges one flare",
	T2.PatronCall.AcceptMarks == 50
		and T2.PatronCall.FlarePledge == 1
		and twoAccepted.marks == 150
		and twoAccepted.patron == "moth"
		and twoAccepted.trialTwoPatron == "moth"
		and twoAccepted.patronMarkHeld == true
		and TrialLogic.trialTwoFlares(3, "moth", false) == 2
		and TrialLogic.trialTwoFlares(3, "moth", true) == 3
		and TrialLogic.trialTwoFlares(3, "", false) == 3
)
local twoDeclined =
	Progress.applyTrialTwoPatron(twoAccepted, "none", T2.PatronCall.AcceptMarks, T2.PatronCall.DeclineCost, 51)
check(
	"Trial Two Patron decline costs 20 and clears the Mark",
	T2.PatronCall.DeclineCost == 20
		and twoDeclined.marks == 130
		and twoDeclined.patron == "none"
		and twoDeclined.trialTwoPatron == "none"
		and twoDeclined.patronMarkHeld == false
		and twoDeclined.kiosk.signalFlare == true
		and TrialLogic.trialTwoFlares(3, twoDeclined.trialTwoPatron, false) == 3
)
check(
	"Trial Two name and wave lines are at most 72 chars",
	#TextData.TrialTwo.Title <= 72 and #T2.Lines.Wave3 <= 72 and #T2.Clear.NextSealed <= 72
)

if failures > 0 then
	print(`trial spec: {failures} FAILED`)
	error("trial spec failed")
end
print("trial spec: ALL CHECKS PASSED")
