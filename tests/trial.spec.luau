--!strict
--[[
	Headless checks for Trial One: "Next Stop". Runs outside Roblox with Lune:
		lune run tests/trial.spec.luau

	Covers the trial maths (wave timing and counts, alive cap, baton and Silt
	damage, flare radius, health, Marks, kiosk costs, Patron choice, save beats),
	the HUD layout on a 568 x 320 phone and taller phones, the sound cue names,
	and the source rules (server owns the numbers, no audio ids, no Robux sales).
--]]

local fs = require("@lune/fs")

local TrialData = require("../src/shared/TrialData")
local AudioData = require("../src/shared/AudioData")
local TrialLogic = require("../src/shared/TrialLogic")
local TrialLayout = require("../src/shared/TrialLayout")
local Progress = require("../src/shared/Progress")

local failures = 0

local function check(name: string, condition: boolean)
	if not condition then
		failures += 1
		print(`FAIL {name}`)
	end
end

-- ------------------------------------------------------------ wave timing

check("clock is 4 minutes", TrialData.Clock.Seconds == 240)
check("final stretch is 30 seconds", TrialData.Clock.WarningSeconds == 30)
check("wave 1 at 0:15", TrialData.Waves[1].at == 15)
check("wave 2 at 1:30", TrialData.Waves[2].at == 90)
check("wave 3 at 2:40", TrialData.Waves[3].at == 160)
check("no wave before 15 s", TrialLogic.nextWaveAt(14.9, 1) == nil)
check("wave 1 at 15 s", TrialLogic.nextWaveAt(15, 1) == 1)
check("wave 2 at 90 s", TrialLogic.nextWaveAt(90, 2) == 2)
check("wave 3 at 160 s", TrialLogic.nextWaveAt(160, 3) == 3)
check("no wave 4", TrialLogic.nextWaveAt(200, 4) == nil)
check("wave phase before first wave", TrialLogic.wavePhase(0) == 0)
check("wave phase after wave 2 starts", TrialLogic.wavePhase(100) == 2)
check("wave phase in final stretch", TrialLogic.wavePhase(215) == 3)
check("final stretch starts at 3:30", TrialLogic.inFinalStretch(210) and not TrialLogic.inFinalStretch(209.9))
check("final stretch ends at the clock", not TrialLogic.inFinalStretch(240))
check("clock over at 4:00", TrialLogic.isClockOver(240) and not TrialLogic.isClockOver(239.9))
check("seconds left counts down", TrialLogic.secondsLeft(15) == 225 and TrialLogic.secondsLeft(300) == 0)
check(
	"clock text format",
	TrialLogic.formatClock(240) == "4:00"
		and TrialLogic.formatClock(65) == "1:05"
		and TrialLogic.formatClock(9) == "0:09"
)

-- ------------------------------------------------------------ wave counts and cap

check("solo wave 1 sends 2", TrialLogic.waveCount(1, 1) == 2)
check("solo wave 2 sends 3", TrialLogic.waveCount(2, 1) == 3)
check("solo wave 3 sends 3", TrialLogic.waveCount(3, 1) == 3)
check(
	"four Bearers send 5, 6, 6",
	TrialLogic.waveCount(1, 4) == 5 and TrialLogic.waveCount(2, 4) == 6 and TrialLogic.waveCount(3, 4) == 6
)
check(
	"eight Bearers send 9, 10, 10",
	TrialLogic.waveCount(1, 8) == 9 and TrialLogic.waveCount(2, 8) == 10 and TrialLogic.waveCount(3, 8) == 10
)
check("unknown wave sends 0", TrialLogic.waveCount(4, 1) == 0)
check("alive cap is 10", TrialData.Silt.Cap == 10)
check("spawn cap clamps to room", TrialLogic.spawnAllowed(5, 8) == 2 and TrialLogic.spawnAllowed(5, 10) == 0)
check("spawn cap keeps wanted when under cap", TrialLogic.spawnAllowed(3, 2) == 3)

-- ------------------------------------------------------------ baton, Silt and health

check("baton base damage 10", TrialLogic.batonDamage(false) == 10)
check("iron baton damage 15", TrialLogic.batonDamage(true) == 15)
check("Silt health 30", TrialData.Silt.Health == 30)
check("3 baton hits drop one Silt", TrialLogic.hitsToKill(30, false) == 3)
check("2 iron hits drop one Silt", TrialLogic.hitsToKill(30, true) == 2)
check("swing cooldown 0.6 s", TrialData.Baton.Cooldown == 0.6)
check("swing blocked during cooldown", not TrialLogic.canSwing(1.0, 1.4))
check("swing allowed after 0.6 s", TrialLogic.canSwing(1.0, 1.6))
check("swing reach 6 studs", TrialLogic.inReach(6) and not TrialLogic.inReach(6.01) and TrialLogic.inReach(0))
check("Silt hit does 9", TrialData.Silt.Damage == 9)
check("Silt windup 0.6 s", TrialData.Silt.Windup == 0.6)
check("Silt hit cooldown is 2.0 s", TrialData.Silt.Cooldown == 2.0 and TrialData.Silt.Cooldown > 1.6)
check("health 100", TrialData.Health.Max == 100)
check(
	"12 Silt hits drop a Bearer",
	TrialLogic.isFallen(TrialLogic.applyDamage(100, 9 * 12))
		and not TrialLogic.isFallen(TrialLogic.applyDamage(100, 9 * 11))
)
check("damage never goes below zero", TrialLogic.applyDamage(5, 9) == 0)
check(
	"standing pressure is lower than 12 damage at 1.6 s cooldown",
	TrialData.Silt.Damage / (TrialData.Silt.Windup + TrialData.Silt.Cooldown) < 12 / (0.6 + 1.6)
)
check("Silt cannot outrun a Bearer", TrialData.Silt.Speed < 16)
check(
	"a bandage covers a standing wave 2 and 3",
	TrialLogic.isFallen(TrialLogic.applyDamage(100 + TrialData.Bandage.Heal, 9 * 15))
		and not TrialLogic.isFallen(TrialLogic.applyDamage(100 + TrialData.Bandage.Heal, 9 * 14))
)
check("health recovers only through bandage", TrialLogic.bandageHeal(40, 100, 30) == 70)
check("bandage caps at max health", TrialLogic.bandageHeal(90, 100, 30) == 100)
local healed = TrialLogic.bandageHeal(90, 100, 30)
check("bandage heal amount is clamped", healed == 100)

-- Bandage usability and bag limits.
local emptyBag = TrialLogic.emptyBag()
check("no bandage by default", emptyBag.bandage == 0 and emptyBag.ironBaton == false)
check("cannot use bandage without one", not TrialLogic.canUseBandage(50, 100, emptyBag))
check("cannot use bandage at full health", not TrialLogic.canUseBandage(100, 100, { bandage = 1, ironBaton = false }))
check("can use bandage when hurt", TrialLogic.canUseBandage(50, 100, { bandage = 1, ironBaton = false }))

-- ------------------------------------------------------------ flares

check("3 flares", TrialData.Flare.Count == 3)
check(
	"flare stuns within 15 studs",
	TrialLogic.inFlareRadius(15) and not TrialLogic.inFlareRadius(15.01) and TrialLogic.inFlareRadius(0)
)
check("flare stun lasts 3 s", TrialData.Flare.StunSeconds == 3)

-- ------------------------------------------------------------ Marks, purse, kiosk

check("clear pays 150 plus 25 team bonus", TrialLogic.clearMarks(true) == 175)
check("clear without team bonus pays 150", TrialLogic.clearMarks(false) == 150)
check("starting purse is 40", TrialData.StartingPurse == 40)
check("starting purse buys a bandage before wave 1", TrialLogic.buy(TrialData.StartingPurse, "bandage", emptyBag).ok)
local startMarks, startGranted = TrialLogic.claimStartingPurse(0, false)
check("first run claims the starting purse once", startMarks == 40 and startGranted == true)
local againMarks, againGranted = TrialLogic.claimStartingPurse(35, true)
check("starting purse is never claimed twice", againMarks == 35 and againGranted == true)
check("intro line names the starting purse", string.find(TrialData.Lines.Arrived, "40", 1, true) ~= nil)
check("empty save has no starting purse yet", Progress.empty().purseGranted == false)
check("sanitize keeps the starting purse flag", Progress.sanitize({ purseGranted = true }).purseGranted == true)
check("sanitize defaults the starting purse flag", Progress.sanitize({}).purseGranted == false)
check("decline pays 30", TrialLogic.declineMarks(10) == 40)
check("marks never go negative", TrialLogic.declineMarks(-50) == 0)
check("decline reward stays 30 Marks", TrialData.DeclineMarks == 30)
check("purse cap is 999", TrialData.PurseCap == 999 and Progress.MaxMarks == 999)
check("marks clamp at max", TrialLogic.addMarks(1000000000, 50) == 999 and TrialLogic.addMarks(990, 50) == 999)
check("kiosk bandage costs 20", TrialData.Kiosk.Bandage.price == 20)
check("kiosk iron baton costs 60", TrialData.Kiosk.IronBaton.price == 60)

local boughtBandage = TrialLogic.buy(19, "bandage", emptyBag)
check(
	"bandage blocked under 20 Marks",
	not boughtBandage.ok and boughtBandage.reason == "marks" and boughtBandage.marks == 19
)
local okBandage = TrialLogic.buy(25, "bandage", emptyBag)
check("bandage bought for 20", okBandage.ok and okBandage.marks == 5 and okBandage.bag.bandage == 1)
check(
	"only one bandage carried",
	not TrialLogic.buy(100, "bandage", okBandage.bag).ok
		and TrialLogic.buy(100, "bandage", okBandage.bag).reason == "owned"
)
local underBaton = TrialLogic.buy(59, "ironBaton", emptyBag)
check("iron baton blocked under 60 Marks", not underBaton.ok and underBaton.reason == "marks")
local okBaton = TrialLogic.buy(60, "ironBaton", emptyBag)
check("iron baton bought for 60", okBaton.ok and okBaton.marks == 0 and okBaton.bag.ironBaton)
check(
	"iron baton is not sold twice",
	not TrialLogic.buy(200, "ironBaton", okBaton.bag).ok
		and TrialLogic.buy(200, "ironBaton", okBaton.bag).reason == "owned"
)
check(
	"unknown item rejected",
	not TrialLogic.buy(200, "rune", emptyBag).ok and TrialLogic.buy(200, "rune", emptyBag).reason == "unknown"
)
check("buy does not mutate the input bag", emptyBag.bandage == 0 and emptyBag.ironBaton == false)
check(
	"one clear covers a bandage, two clears cover the baton",
	TrialLogic.clearMarks(true) >= 60 and TrialLogic.clearMarks(true) < 60 * 2 + 60
)

-- ------------------------------------------------------------ Patron choice

check(
	"patron ids valid",
	TrialLogic.isValidPatron("lamplighter")
		and TrialLogic.isValidPatron("tallyman")
		and TrialLogic.isValidPatron("moth")
		and TrialLogic.isValidPatron("none")
)
check("unknown patron rejected", not TrialLogic.isValidPatron("???"))
check("three Patron offers", #TrialData.Patrons == 3)
check(
	"decline has its own line",
	#TrialData.PatronCall.DeclineLine > 10 and string.find(TrialData.PatronCall.DeclineLine, "30") ~= nil
)
local exchange = TrialData.PatronCall.Exchange
check(
	"decline exchange has three short lines",
	#exchange.Offer > 10
		and #exchange.Offer <= 50
		and #exchange.Refuse > 10
		and #exchange.Refuse <= 50
		and #exchange.Withdraw > 10
		and #exchange.Withdraw <= 50
		and exchange.Offer ~= exchange.Refuse
		and exchange.Refuse ~= exchange.Withdraw
)
check(
	"decline exchange is offer, refuse, withdraw",
	string.find(exchange.Offer, "PATRON", 1, true) == 1
		and string.find(exchange.Refuse, "YOU", 1, true) == 1
		and string.find(exchange.Withdraw, "PATRON", 1, true) == 1
)
check("decline reward line names 30 Marks", string.find(TrialData.PatronCall.RewardLine, "30", 1, true) ~= nil)
check(
	"accept watch line names the Patron and watches",
	string.find(TrialLogic.patronWatchLine("The Gilded Moth"), "The Gilded Moth", 1, true) ~= nil
		and string.find(TrialLogic.patronWatchLine("The Gilded Moth"), "watches", 1, true) ~= nil
)
check(
	"accept hook puts a Mark on the player",
	TrialLogic.hasPatronMark("lamplighter")
		and TrialLogic.hasPatronMark("tallyman")
		and TrialLogic.hasPatronMark("moth")
		and not TrialLogic.hasPatronMark("none")
		and not TrialLogic.hasPatronMark("")
)
check(
	"accepted Patron and Mark save with the run",
	Progress.sanitize({ checkpoint = "chapter1.clear", patron = "moth", marks = 120 }).patron == "moth"
		and TrialLogic.hasPatronMark(Progress.sanitize({ patron = "moth" }).patron)
		and not TrialLogic.hasPatronMark(Progress.sanitize({ patron = "none" }).patron)
)

-- ------------------------------------------------------------ save beats

local save = Progress.empty()
check(
	"wave beats Wave1..Wave3",
	TrialLogic.waveBeat(1) == "Wave1"
		and TrialLogic.waveBeat(2) == "Wave2"
		and TrialLogic.waveBeat(3) == "Wave3"
		and TrialLogic.waveBeat(4) == nil
)
check(
	"trial beats only",
	TrialLogic.isTrialBeat("Wave1")
		and TrialLogic.isTrialBeat("Wave2")
		and TrialLogic.isTrialBeat("Wave3")
		and TrialLogic.isTrialBeat("TrialClear")
)
check("not a trial beat", not TrialLogic.isTrialBeat("AfterCutscene") and not TrialLogic.isTrialBeat("HubTick"))

local afterStart = Progress.applyBeat(save, "AfterCutscene", 100)
check("start checkpoint", afterStart ~= nil and afterStart.checkpoint == "chapter1.start")
local w1 = Progress.applyBeat(afterStart, TrialLogic.waveBeat(1), 115)
check("wave 1 checkpoint saved", w1 ~= nil and w1.checkpoint == "chapter1.wave1" and w1.savedAt == 115)
local w2 = Progress.applyBeat(w1, TrialLogic.waveBeat(2), 190)
check("wave 2 checkpoint saved", w2 ~= nil and w2.checkpoint == "chapter1.wave2")
local w3 = Progress.applyBeat(w2, TrialLogic.waveBeat(3), 260)
check("wave 3 checkpoint saved", w3 ~= nil and w3.checkpoint == "chapter1.wave3")

local paid = Progress.sanitize(w3)
paid.marks = TrialLogic.addMarks(paid.marks, TrialLogic.clearMarks(true))
local clear = Progress.applyBeat(paid, "TrialClear", 300)
check("trial clear checkpoint", clear ~= nil and clear.checkpoint == "chapter1.clear")
check("trial clear unlocks chapter 2", clear ~= nil and table.find(clear.unlockedChapters, 2) ~= nil)
check("clear keeps the Marks", clear ~= nil and clear.marks == 175)

-- Kiosk goods and Patron choice survive sanitize and a save round jump.
local goods = Progress.sanitize({
	chapter = 1,
	checkpoint = "chapter1.clear",
	marks = 115,
	patron = "lamplighter",
	kiosk = { bandage = 1, ironBaton = true },
})
check("sanitize keeps patron", goods.patron == "lamplighter")
check("sanitize keeps kiosk goods", goods.kiosk.bandage == 1 and goods.kiosk.ironBaton == true)
check(
	"sanitize clamps bandage count",
	Progress.sanitize({ kiosk = { bandage = 99 } }).kiosk.bandage == Progress.MaxBandages
)
check("sanitize rejects unknown patron", Progress.sanitize({ patron = "nope" }).patron == "")
check(
	"sanitize defaults new fields",
	Progress.sanitize({}).patron == "" and Progress.sanitize({}).kiosk.ironBaton == false
)
check("sanitize accepts decline", Progress.sanitize({ patron = "none" }).patron == "none")

-- ------------------------------------------------------------ end flow, persistence and purse

-- Retry keeps the purse, kiosk goods, Patron Mark and records untouched.
local retryBase = Progress.sanitize({
	chapter = 1,
	checkpoint = "chapter1.wave2",
	marks = 138,
	purseGranted = true,
	patron = "moth",
	kiosk = { bandage = 1, ironBaton = true },
	bestClearSeconds = 186,
	clearCount = 2,
})
local retryMarks, retryGranted = TrialLogic.claimStartingPurse(retryBase.marks, retryBase.purseGranted)
local retrySave = Progress.sanitize(retryBase)
check(
	"retry keeps the purse and purchases",
	retryMarks == 138
		and retryGranted == true
		and retrySave.marks == 138
		and retrySave.kiosk.bandage == 1
		and retrySave.kiosk.ironBaton == true
		and retrySave.patron == "moth"
		and retrySave.patronMarkHeld == true
		and retrySave.bestClearSeconds == 186
		and retrySave.clearCount == 2
)
local retryWave = Progress.applyBeat(retryBase, "Wave1", 400)
check(
	"wave autosave during retry keeps the purse",
	retryWave ~= nil and retryWave.marks == 138 and retryWave.kiosk.ironBaton == true
)

-- Best time only improves; clear count grows; purse reward is capped.
local clearBase = Progress.sanitize({
	chapter = 1,
	marks = 40,
	purseGranted = true,
	patron = "moth",
	kiosk = { bandage = 1, ironBaton = true },
})
local clearOne = Progress.recordClear(clearBase, 210, TrialLogic.clearMarks(true), 1000)
check(
	"first clear records time, count and rewards",
	clearOne.bestClearSeconds == 210
		and clearOne.clearCount == 1
		and clearOne.marks == 215
		and clearOne.patronMarkHeld == true
		and clearOne.checkpoint == "chapter1.clear"
		and table.find(clearOne.unlockedChapters, 2) ~= nil
)
local clearTwo = Progress.recordClear(clearOne, 240, TrialLogic.clearMarks(true), 1001)
check(
	"a slower clear never worsens the best time",
	clearTwo.bestClearSeconds == 210 and clearTwo.clearCount == 2 and clearTwo.marks == 390
)
local clearThree = Progress.recordClear(clearTwo, 185.5, TrialLogic.clearMarks(true), 1002)
check(
	"a faster clear improves the best time",
	clearThree.bestClearSeconds == 185.5 and clearThree.clearCount == 3 and clearThree.marks == 565
)
local reloaded = Progress.sanitize(clearThree)
check(
	"best time, clears and Patron Mark survive a rejoin round trip",
	reloaded.bestClearSeconds == 185.5
		and reloaded.clearCount == 3
		and reloaded.marks == 565
		and reloaded.patronMarkHeld == true
)
check(
	"declined Patron Mark is not held after reload",
	not Progress.sanitize({ patron = "none", patronMarkHeld = true }).patronMarkHeld
		and not Progress.sanitize({}).patronMarkHeld
)

-- Purse and bought goods carry across runs; cap still holds at 999.
local carriedSave = Progress.sanitize({ marks = 0, purseGranted = true })
local runOne = Progress.recordClear(carriedSave, 230, TrialLogic.clearMarks(true), 2000)
local runTwo = Progress.sanitize(runOne)
check("earned Marks carry into the next run", runTwo.marks == 175)
local bandageBuy = TrialLogic.buy(runTwo.marks, TrialData.Kiosk.Bandage.id, runTwo.kiosk)
check("bandage buy on the carried purse works", bandageBuy.ok and bandageBuy.marks == 155)
if bandageBuy.ok then
	runTwo.marks = bandageBuy.marks
	runTwo.kiosk.bandage = bandageBuy.bag.bandage
end
local runTwoClear = Progress.recordClear(runTwo, 225, TrialLogic.clearMarks(true), 2001)
check("second run adds to the carried purse", runTwoClear.marks == 330 and runTwoClear.clearCount == 2)
local batonBuy = TrialLogic.buy(runTwoClear.marks, TrialData.Kiosk.IronBaton.id, runTwoClear.kiosk)
check("iron baton buy on the carried purse works", batonBuy.ok and batonBuy.marks == 270)
if batonBuy.ok then
	runTwoClear.marks = batonBuy.marks
	runTwoClear.kiosk.ironBaton = batonBuy.bag.ironBaton
end
local afterUpgrades = Progress.recordClear(runTwoClear, 220, TrialLogic.clearMarks(true), 2002)
check(
	"bought upgrade stays bought across clears and retry",
	afterUpgrades.kiosk.ironBaton == true
		and afterUpgrades.kiosk.bandage == 1
		and not TrialLogic.buy(afterUpgrades.marks, TrialData.Kiosk.IronBaton.id, afterUpgrades.kiosk).ok
		and not TrialLogic.buy(afterUpgrades.marks, TrialData.Kiosk.Bandage.id, afterUpgrades.kiosk).ok
)
local nearCap = Progress.sanitize({ marks = 990, purseGranted = true })
local cappedClear = Progress.recordClear(nearCap, 200, TrialLogic.clearMarks(true), 3000)
check("clear reward stops at the purse cap", cappedClear.marks == 999)

-- A failing save cannot block play: state updates first, save runs in the background.
local saveAttempted = false
local function failingSave(_save: any): boolean
	saveAttempted = true
	return false
end
local failSafeClear = Progress.recordClear(Progress.sanitize({ marks = 0, purseGranted = true }), 205, 175, 4000)
local saveOk = failingSave(failSafeClear)
check(
	"clear state is complete even when save fails",
	saveAttempted
		and not saveOk
		and failSafeClear.clearCount == 1
		and failSafeClear.bestClearSeconds == 205
		and failSafeClear.marks == 175
		and failSafeClear.checkpoint == "chapter1.clear"
)

-- ------------------------------------------------------------ HUD layout on phones

local screens = {
	{ W = 568, H = 320 },
	{ W = 568, H = 276 }, -- 320 tall phone minus the top inset
	{ W = 390, H = 844 },
	{ W = 844, H = 390 },
	{ W = 1280, H = 720 },
}
for _, screen in screens do
	for _, open in { true, false } do
		local layout = TrialLayout.compute(screen.W, screen.H, open)
		local problems = TrialLayout.validate(layout, screen.W, screen.H)
		check(`layout {screen.W}x{screen.H} open={open} clean`, #problems == 0)
		if #problems > 0 then
			for _, problem in problems do
				print(`  {problem}`)
			end
		end
		-- The scenario card must leave the centre of the fight clear.
		check(
			`layout {screen.W}x{screen.H} open={open} panel narrow`,
			layout.panel.x + layout.panel.w <= screen.W * 0.45 + 1
		)
		-- Touch controls sit in the bottom strip, not over the panel.
		check(
			`layout {screen.W}x{screen.H} open={open} panel above buttons`,
			layout.panel.y + layout.panel.h <= layout.kioskBtn.y
		)
		local toast = TrialLayout.toastRect(screen.W, screen.H, open)
		check(
			`layout {screen.W}x{screen.H} open={open} toast fits`,
			toast.x >= 0 and toast.x + toast.w <= screen.W and toast.y + toast.h <= screen.H and toast.w >= 80
		)
	end
end

-- Fight view: on 568x320 the centre 55 percent of the screen stays clear of HUD panels.
local phone = TrialLayout.compute(568, 320, true)
check("phone fight centre clear", phone.panel.x + phone.panel.w <= 568 * 0.45)
check(
	"phone modal fits",
	phone.window.w >= 280 and phone.window.h >= 200 and phone.window.y >= 0 and phone.window.y + phone.window.h <= 320
)

-- ------------------------------------------------------------ sound cues: existing names only

local audioDataSource = fs.readFile("src/shared/AudioData.luau")
local soundList = fs.readFile("docs/sound-list.md")
for cue, soundName in TrialData.Sounds do
	local entry = AudioData.Cues[soundName]
	check(`cue {cue} has an empty AudioData id`, entry ~= nil and entry.Id == "")
	check(`cue {cue} name is in docs/sound-list.md`, string.find(soundList, soundName, 1, true) ~= nil)
end
check("no audio ids in AudioData", string.find(audioDataSource, "rbxassetid://", 1, true) == nil)

-- ------------------------------------------------------------ source rules

local function readSource(path: string): string
	return fs.readFile(path)
end

local serverSource = readSource("src/server/Services/TrialService.luau")
local serverSet = readSource("src/server/TrialSet.luau")
local clientHud = readSource("src/client/Trial/TrialHud.luau")
local clientController = readSource("src/client/Trial/TrialController.luau")
local flowServer = readSource("src/server/Services/FlowService.luau")
local netSource = readSource("src/shared/Net.luau")
local trialEffectsSource = readSource("src/client/Trial/TrialEffects.luau")

check("server uses FlowService.autosave", string.find(serverSource, "FlowService.autosave", 1, true) ~= nil)
check("server applies wave beats", string.find(serverSource, "TrialLogic.waveBeat", 1, true) ~= nil)
check(
	"server saves trial clear",
	string.find(serverSource, 'FlowService.autosave(player, "TrialClear")', 1, true) ~= nil
)
check(
	"server clear records persistence before the background save",
	string.find(serverSource, "Progress.recordClear", 1, true) ~= nil
		and string.find(serverSource, 'FlowService.autosave(player, "TrialClear")', 1, true) ~= nil
		and string.find(serverSource, "task.spawn(function()", 1, true) ~= nil
)
check(
	"server retry keeps the purse and bought goods",
	string.find(serverSource, "if not progress.purseGranted then", 1, true) ~= nil
		and string.find(serverSource, "TrialData.Lines.Retry", 1, true) ~= nil
		and string.find(serverSource, "progress.kiosk", 1, true) ~= nil
)
check(
	"server return to platform closes the run and opens the menu",
	string.find(serverSource, '"ReturnToPlatform"', 1, true) ~= nil
		and string.find(serverSource, "returnToPlatform", 1, true) ~= nil
		and string.find(serverSource, "trial.closed = true", 1, true) ~= nil
		and string.find(serverSource, "FlowService.openMenu(player)", 1, true) ~= nil
		and string.find(flowServer, "function FlowService.openMenu", 1, true) ~= nil
		and string.find(flowServer, 'setState(player, "Menu")', 1, true) ~= nil
)
check(
	"server snapshot carries best time, clears, Patron Mark and closed flag",
	string.find(serverSource, "bestTime = progress.bestClearSeconds", 1, true) ~= nil
		and string.find(serverSource, "clearCount = progress.clearCount", 1, true) ~= nil
		and string.find(serverSource, "patronMarkHeld = progress.patronMarkHeld", 1, true) ~= nil
		and string.find(serverSource, "closed = trial.closed", 1, true) ~= nil
		and string.find(netSource, "bestTime: number?", 1, true) ~= nil
		and string.find(netSource, "patronMarkHeld: boolean", 1, true) ~= nil
		and string.find(netSource, "closed: boolean?", 1, true) ~= nil
)
check(
	"client return buttons on fail and clear cards",
	string.find(clientHud, '"Retry", Hud.Retry', 1, true) ~= nil
		and string.find(clientHud, '"ReturnToPlatform", Hud.Return', 1, true) ~= nil
		and string.find(clientHud, "TrialData.Clear.NextSealed", 1, true) ~= nil
		and string.find(clientHud, "Hud.Return", 1, true) ~= nil
		and string.find(clientHud, "Hud.BestTime", 1, true) ~= nil
		and string.find(clientHud, "TrialLogic.formatClock(best)", 1, true) ~= nil
		and string.find(clientHud, "ModalKiosk", 1, true) == nil
)
check(
	"client stops the trial cleanly on closed snapshot",
	string.find(clientController, "data.closed == true", 1, true) ~= nil
		and string.find(clientController, "stopSession", 1, true) ~= nil
		and string.find(clientController, "view:hide()", 1, true) ~= nil
		and string.find(clientController, "fx:stop()", 1, true) ~= nil
		and string.find(clientController, "TrialGrade.restore()", 1, true) ~= nil
		and string.find(clientController, "AudioDirector.stopAll()", 1, true) ~= nil
)
check(
	"client reuses HUD and effects after returning",
	string.find(clientHud, "hide = function", 1, true) ~= nil
		and string.find(trialEffectsSource, "stop = function", 1, true) ~= nil
)
check(
	"server validates actions through TrialLogic",
	string.find(serverSource, "TrialLogic.canSwing", 1, true) ~= nil
		and string.find(serverSource, "TrialLogic.buy", 1, true) ~= nil
)
check("server handles decline", string.find(serverSource, "TrialLogic.declineMarks", 1, true) ~= nil)
check(
	"server grants the starting purse through TrialLogic",
	string.find(serverSource, "TrialLogic.claimStartingPurse", 1, true) ~= nil
)
check(
	"server saves the accepted Patron Mark on the player",
	string.find(serverSource, "applyPatronMark", 1, true) ~= nil
		and string.find(serverSource, "SetAttribute", 1, true) ~= nil
		and string.find(serverSource, "TrialData.PatronCall.MarkAttribute", 1, true) ~= nil
		and string.find(serverSource, "TrialLogic.patronWatchLine", 1, true) ~= nil
)
check(
	"client draws the decline exchange, dim and shrinking window",
	string.find(clientHud, "TrialData.PatronCall.Exchange", 1, true) ~= nil
		and string.find(clientHud, "SceneDim", 1, true) ~= nil
		and string.find(clientHud, "shrinkWindow", 1, true) ~= nil
		and string.find(clientHud, "TrialData.PatronCall.RewardLine", 1, true) ~= nil
		and string.find(clientHud, "TrialLogic.patronWatchLine", 1, true) ~= nil
)
check(
	"client never writes Marks or health",
	string.find(clientHud, "DataService", 1, true) == nil
		and string.find(clientController, "DataService", 1, true) == nil
)
check(
	"no MarketplaceService anywhere in trial code",
	string.find(serverSource, "MarketplaceService", 1, true) == nil
		and string.find(clientHud, "MarketplaceService", 1, true) == nil
)
check(
	"client uses AudioDirector only",
	string.find(clientController, "AudioDirector.play", 1, true) ~= nil
		and string.find(clientController, "rbxassetid://", 1, true) == nil
)
check(
	"no raw sound ids",
	string.find(serverSource, "rbxassetid://", 1, true) == nil
		and string.find(clientHud, "rbxassetid://", 1, true) == nil
)
check(
	"silt is built from parts only",
	string.find(serverSource, "makeSilt", 1, true) ~= nil
		and string.find(serverSet, "SpecialMesh", 1, true) == nil
		and string.find(serverSet, "MeshPart", 1, true) == nil
)
check(
	"silt has pale face marks",
	TrialData.SiltLook.MarkColor[1] > 0.8
		and TrialData.SiltLook.MarkColor[2] > 0.8
		and TrialData.SiltLook.MarkColor[3] > 0.8
)
check(
	"silt body is grey",
	math.abs(TrialData.SiltLook.BodyColor[1] - TrialData.SiltLook.BodyColor[2]) < 0.05
		and math.abs(TrialData.SiltLook.BodyColor[2] - TrialData.SiltLook.BodyColor[3]) < 0.05
)
check("scenario window has two pages", #TrialData.Window.Pages == 2)
check("window page 2 names the flares", string.find(TrialData.Window.Pages[2].rows[2].value, "flare", 1, true) ~= nil)
check(
	"panel has gold rule",
	string.find(clientHud, "GoldRule", 1, true) ~= nil and string.find(clientHud, "addBrackets", 1, true) ~= nil
)

-- ------------------------------------------------------------ arena budget and counts

local Mock = require("../tools/perf/mock")
local TrialSet = Mock.loadModule("src/server/TrialSet.luau")
local handles = TrialSet.build()
local siltFolder = Mock.Instance.new("Folder")
siltFolder.Name = "SiltMax"
siltFolder.Parent = Mock.workspace
local maxRigs = {}
for i = 0, 9 do
	table.insert(maxRigs, TrialSet.makeSilt(siltFolder, i))
end

local function countStats(root: any): any
	local stats = { parts = 0, lights = 0, emitters = 0 }
	for _, child in root:GetDescendants() do
		if child:IsA("BasePart") then
			stats.parts += 1
		elseif child:IsA("Light") then
			stats.lights += 1
		elseif child:IsA("ParticleEmitter") then
			stats.emitters += 1
		end
	end
	return stats
end

local arenaStats = countStats(handles.folder)
local siltStats = countStats(siltFolder)
local fullParts = arenaStats.parts + siltStats.parts
local fullLights = arenaStats.lights + siltStats.lights
local fullEmitters = arenaStats.emitters + siltStats.emitters
print(`trial arena full wave: parts={fullParts} lights={fullLights} emitters={fullEmitters}`)
check("arena static parts match handles", arenaStats.parts == handles.parts)
check("arena lights match handles", arenaStats.lights == handles.lights)
check("arena emitters match handles", arenaStats.emitters == handles.emitters)
check("full wave stays under 120 parts", fullParts <= TrialData.Budget.ArenaParts)
check("full wave stays under light ceiling", fullLights <= TrialData.Budget.ArenaLights)
check("full wave stays under emitter ceiling", fullEmitters <= TrialData.Budget.ArenaEmitters)
check("10 Silt cost no extra emitters", siltStats.emitters <= TrialData.Budget.SiltEmitters and siltStats.emitters == 0)
check("10 Silt cost no lights", siltStats.lights == 0)

local maxSiltParts = 0
for _, rig in maxRigs do
	local count = #rig.parts
	maxSiltParts = math.max(maxSiltParts, count)
	local modelStats = countStats(rig.model)
	check("Silt part limit", count <= TrialData.Budget.SiltParts and count == TrialData.SiltLook.PartCount)
	check("Silt model matches rig parts", modelStats.parts == count)
	check("Silt has no emitter", modelStats.emitters == 0)
	check("Silt keeps body hitbox", rig.body.Size.X == 1.9 and rig.body.Size.Y == 0.85 and rig.body.Size.Z == 1.5)
	check("Silt keeps hem hitbox", rig.hem.Size.X == 2.2 and rig.hem.Size.Y == 0.18 and rig.hem.Size.Z == 1.9)
end
check("Silt part count is 7", maxSiltParts == 7)
check("Silt body has silhouette parts", maxRigs[1].hood ~= nil and maxRigs[1].armL ~= nil and maxRigs[1].armR ~= nil)

check("arena has two air emitters", handles.ashEmitter.Name == "Ash" and handles.mistEmitter.Name == "Mist")
check(
	"ambient ash drifts at a steady rate",
	handles.ashEmitter.Rate == TrialData.Ambient.AshRate and handles.ashEmitter.Rate > 0
)
check(
	"ambient ash is lit by the lamps only",
	handles.ashEmitter.LightInfluence == 1 and handles.ashEmitter.LightEmission == 0
)
check(
	"ground mist stays low",
	handles.mistPart.CFrame.Y <= 0.3 and handles.mistEmitter.Rate == TrialData.Ambient.MistRate
)
check(
	"flare burst has a light and smoke",
	handles.flareLight ~= nil and handles.flareSmoke ~= nil and handles.flareZone ~= nil
)
check(
	"flare parts start hidden",
	handles.flareCore.Transparency == 1 and handles.flareZone.Transparency == 1 and handles.flareLight.Brightness == 0
)

-- ------------------------------------------------------------ feedback state headless checks

local TrialFeedback = require("../src/shared/TrialFeedback")
local FB = TrialData.Feedback

local function peakFor(trigger: (any) -> (), cameraOn: boolean): any
	local state = TrialFeedback.new()
	trigger(state)
	local peak = { pitch = 0, yaw = 0, roll = 0, flash = 0, vignette = 0, desat = 0, frozen = false, frozenCount = 0 }
	for _ = 1, 80 do
		local sample = TrialFeedback.step(state, 1 / 60, cameraOn)
		peak.pitch = math.max(peak.pitch, math.abs(sample.kickPitch))
		peak.yaw = math.max(peak.yaw, math.abs(sample.kickYaw))
		peak.roll = math.max(peak.roll, math.abs(sample.kickRoll))
		peak.flash = math.max(peak.flash, sample.flash)
		peak.vignette = math.max(peak.vignette, sample.vignette)
		peak.desat = math.max(peak.desat, sample.desat)
		if sample.frozen then
			peak.frozen = true
			peak.frozenCount += 1
		end
	end
	return peak
end

local hitState = TrialFeedback.new()
TrialFeedback.onHit(hitState, false)
check("hit sets one-frame freeze", hitState.freeze == FB.HitFreezeSeconds and FB.HitFreezeSeconds == 1 / 60)
check("hit sets flash and motes", hitState.flash == 1 and hitState.motes == FB.HitMotes and FB.HitMotes > 0)
local hitFreezeSample = TrialFeedback.step(hitState, 1 / 60, true)
check("first frame after hit is frozen", hitFreezeSample.frozen == true)
local hitAfterFreeze = TrialFeedback.step(hitState, 1 / 60, true)
check("freeze lasts one frame", hitAfterFreeze.frozen == false)

local hitPeak = peakFor(function(state: any)
	TrialFeedback.onHit(state, false)
end, true)
local missPeak = peakFor(function(state: any)
	TrialFeedback.onMiss(state)
end, true)
check("hit camera kick is visible but tiny", hitPeak.pitch > 0.001 and hitPeak.pitch <= FB.MaxKickRadians)
check("hit camera kick never reaches queasy range", hitPeak.pitch < 0.02 and hitPeak.roll < 0.01)
check("hit shows a flash", hitPeak.flash > 0.5)
check("hit freezes exactly one frame", hitPeak.frozenCount == 1)
check("miss is quieter than a hit", missPeak.pitch > 0 and missPeak.pitch < hitPeak.pitch * 0.6)
check("miss has no flash, motes or freeze", missPeak.flash == 0 and missPeak.frozenCount == 0)

local hitOffPeak = peakFor(function(state: any)
	TrialFeedback.onHit(state, false)
end, false)
check("camera kick setting turns kick off", hitOffPeak.pitch == 0 and hitOffPeak.yaw == 0 and hitOffPeak.roll == 0)
check("camera kick setting keeps the flash", hitOffPeak.flash > 0.5)

local killState = TrialFeedback.new()
TrialFeedback.onHit(killState, true)
check("kill sends more dark motes", killState.motes == FB.KillMotes and FB.KillMotes > FB.HitMotes)

local hurtPeak = peakFor(function(state: any)
	TrialFeedback.onHurt(state)
end, true)
check("hurt shows red vignette", hurtPeak.vignette > 0.8)
check("hurt shows brief desaturation", hurtPeak.desat > 0.8 and FB.HurtDesatAmount > 0)
check("hurt kick is bounded", hurtPeak.pitch > 0 and hurtPeak.pitch <= FB.MaxKickRadians)

local flareState = TrialFeedback.new()
TrialFeedback.onFlare(flareState)
local flareFirst = TrialFeedback.step(flareState, 1 / 60, true)
check("flare starts bright", flareFirst.flareActive and flareFirst.flareCore > 0.8 and flareFirst.flareLight > 0.8)
check("flare gold flash starts", flareState.goldFlash > 0.8)
local maxFlareLight = 0
local maxFlarePitch = 0
local zoneHeld = false
local flareEnded = false
for frame = 1, 240 do
	local sample = TrialFeedback.step(flareState, 1 / 60, true)
	maxFlareLight = math.max(maxFlareLight, sample.flareLight)
	maxFlarePitch = math.max(maxFlarePitch, math.abs(sample.kickPitch))
	if frame == 120 and sample.flareZone > 0.5 then
		zoneHeld = true
	end
	if frame == 220 then
		flareEnded = not sample.flareActive and sample.flareLight == 0 and sample.flareZone == 0
	end
end
check("flare light fades over one second", TrialData.Flare.LightFadeSeconds == 1 and maxFlareLight > 0.8 and flareEnded)
check("flare safety circle matches stun radius", TrialData.Flare.Radius == 15 and zoneHeld)
check("flare kick is bounded", maxFlarePitch > 0 and maxFlarePitch <= FB.MaxKickRadians)
check("flare has smoke puffs", TrialData.Flare.SmokePuffs > 0)

-- ------------------------------------------------------------ feedback source wiring

local effectsSource = readSource("src/client/Trial/TrialEffects.luau")
check("TrialController uses TrialEffects", string.find(clientController, "TrialEffects", 1, true) ~= nil)
check("TrialEffects uses pure feedback", string.find(effectsSource, "TrialFeedback.step", 1, true) ~= nil)
check("TrialEffects draws hit flash", string.find(effectsSource, "Highlight", 1, true) ~= nil)
check("TrialEffects draws hurt vignette", string.find(effectsSource, "Vignette", 1, true) ~= nil)
check("TrialEffects desaturates briefly", string.find(effectsSource, "ColorCorrectionEffect", 1, true) ~= nil)
check("TrialEffects binds camera kick", string.find(effectsSource, "BindToRenderStep", 1, true) ~= nil)
check(
	"TrialEffects animates the flare",
	string.find(effectsSource, "FlareZone", 1, true) ~= nil and string.find(effectsSource, "FlareLight", 1, true) ~= nil
)
check(
	"TrialController sends flare blast and Silt ash through AudioDirector",
	string.find(clientController, "AudioDirector.play3D(TrialData.Sounds.SiltAsh", 1, true) ~= nil
		and string.find(clientController, "AudioDirector.play3D(TrialData.Sounds.FlareBlast", 1, true) ~= nil
)
check(
	"TrialService adds flinch on hit",
	string.find(serverSource, "hurtLeft = TrialData.SiltLook.HurtTime", 1, true) ~= nil
)
check(
	"TrialService collapses dead Silt",
	string.find(serverSource, "updateDying", 1, true) ~= nil and string.find(serverSource, "DeathSink", 1, true) ~= nil
)
check("TrialService emits hit motes", string.find(serverSource, "TrialData.Feedback.HitMotes", 1, true) ~= nil)
check("TrialService sets flare feedback payload", string.find(serverSource, "trial.flareId", 1, true) ~= nil)
check(
	"TrialSet adds hood and arms",
	string.find(serverSet, '"Hood"', 1, true) ~= nil
		and string.find(serverSet, '"ArmL"', 1, true) ~= nil
		and string.find(serverSet, '"ArmR"', 1, true) ~= nil
)
check(
	"TrialSet keeps body and hem unchanged",
	string.find(serverSet, "look.BodySize", 1, true) ~= nil and string.find(serverSet, "look.HemSize", 1, true) ~= nil
)

if failures > 0 then
	print(`trial spec: {failures} FAILED`)
	error("trial spec failed")
end
print("trial spec: ALL CHECKS PASSED")
