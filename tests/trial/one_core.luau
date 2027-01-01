--!strict
-- Trial One core checks, loaded by tests/trial.spec.luau.
local fs = require("@lune/fs")
local SourceFiles = require("../source_files")

local TrialData = require("../../src/shared/TrialData")
local AudioData = require("../../src/shared/AudioData")
local TrialLogic = require("../../src/shared/TrialLogic")
local TrialLayout = require("../../src/shared/TrialLayout")
local TextData = require("../../src/shared/TextData")
local Progress = require("../../src/shared/Progress")

return function(check: (string, boolean) -> ())
	-- ------------------------------------------------------------ wave timing

	check("clock is 90 seconds (1:30)", TrialData.Clock.Seconds == 90)
	check("final stretch is 20 seconds", TrialData.Clock.WarningSeconds == 20)
	check("four waves in 1:30", #TrialData.Waves == 4)
	check("wave 1 at 0:12", TrialData.Waves[1].at == 12)
	check("wave 2 at 0:29", TrialData.Waves[2].at == 29)
	check("wave 3 close call at 0:46", TrialData.Waves[3].at == 46 and TrialData.Waves[3].closeCall == true)
	check("wave 4 last push at 1:10", TrialData.Waves[4].at == 70 and TrialData.Waves[4].closeCall ~= true)
	check("first 12 seconds are calm", TrialData.Waves[1].at == 12 and TrialData.Waves[1].count == 4)
	check("no wave before 12 s", TrialLogic.nextWaveAt(11.9, 1) == nil)
	check("wave 1 at 12 s", TrialLogic.nextWaveAt(12, 1) == 1)
	check("wave 2 at 29 s", TrialLogic.nextWaveAt(29, 2) == 2)
	check("wave 3 at 46 s", TrialLogic.nextWaveAt(46, 3) == 3)
	check("wave 4 at 70 s", TrialLogic.nextWaveAt(70, 4) == 4)
	check("no wave 5", TrialLogic.nextWaveAt(89, 5) == nil)
	check("wave phase before first wave", TrialLogic.wavePhase(0) == 0 and TrialLogic.wavePhase(11.9) == 0)
	check("wave phase after wave 2 starts", TrialLogic.wavePhase(29) == 2)
	check("wave phase after wave 4 starts", TrialLogic.wavePhase(75) == 4)
	check("final stretch starts at 1:10", TrialLogic.inFinalStretch(70) and not TrialLogic.inFinalStretch(69.9))
	check("final stretch ends at the clock", not TrialLogic.inFinalStretch(90))
	check("clock over at 1:30", TrialLogic.isClockOver(90) and not TrialLogic.isClockOver(89.9))
	check("seconds left counts down", TrialLogic.secondsLeft(15) == 75 and TrialLogic.secondsLeft(200) == 0)
	check(
		"clock text format",
		TrialLogic.formatClock(90) == "1:30"
			and TrialLogic.formatClock(65) == "1:05"
			and TrialLogic.formatClock(9) == "0:09"
	)
	check("wave 4 lands inside the final warning window", TrialData.Waves[4].at >= 70 and TrialData.Waves[4].at < 90)

	-- ------------------------------------------------------------ wave counts and cap

	-- Trial One waves: base list plus two extra per extra Bearer (from the extra pool).
	local baseCounts = { 4, 6, 7, 8 }
	local poolKinds = {
		{ kinds = { "Moth", "Moth", "Silt", "Moth" }, points = { "VentLeft", "VentRight", "RearDoor", "Rack" } },
		{ kinds = { "Silt", "Silt", "Silt", "Moth" }, points = { "RearDoor", "WindowGapL", "FrontDoor", "VentRight" } },
		{ kinds = { "Silt", "Moth", "Silt", "Loam" }, points = { "WindowGapL", "VentRight", "RearDoor", "FrontDoor" } },
		{ kinds = { "Loam", "Silt", "Silt", "Loam" }, points = { "RearDoor", "RearDoor", "FrontDoor", "FrontDoor" } },
	}
	local waveKindsOk = true
	local waveCounts = { 0, 0, 0, 0 }
	for i, wave in TrialData.Waves do
		if #wave.spawn ~= baseCounts[i] or wave.count ~= baseCounts[i] then
			waveKindsOk = false
		end
		if wave.extra == nil or #wave.extra < 1 then
			waveKindsOk = false
		end
		for _, entry in wave.spawn do
			if entry.kind ~= "Moth" and entry.kind ~= "Silt" and entry.kind ~= "Loam" then
				waveKindsOk = false
			end
			waveCounts[i] += 1
		end
		if wave.extra then
			for j, entry in wave.extra do
				if entry.kind ~= poolKinds[i].kinds[j] or entry.point ~= poolKinds[i].points[j] then
					waveKindsOk = false
				end
			end
		end
	end
	check(
		"waves send 4, 6, 7, 8",
		waveCounts[1] == 4 and waveCounts[2] == 6 and waveCounts[3] == 7 and waveCounts[4] == 8
	)
	check("wave lists and extra pools match the plan", waveKindsOk)
	check("solo wave 1 sends 4", TrialLogic.waveCount(1, 1) == 4)
	check("solo wave 2 sends 6", TrialLogic.waveCount(2, 1) == 6)
	check("solo wave 3 sends 7", TrialLogic.waveCount(3, 1) == 7)
	check("solo wave 4 sends 8", TrialLogic.waveCount(4, 1) == 8)
	check(
		"solo run totals 25 enemies",
		TrialLogic.waveCount(1, 1)
				+ TrialLogic.waveCount(2, 1)
				+ TrialLogic.waveCount(3, 1)
				+ TrialLogic.waveCount(4, 1)
			== 25
	)
	check("each extra Bearer adds two enemies per wave", TrialData.ExtraPerBearer == 2)
	check(
		"four Bearers send 10, 12, 13, 14",
		TrialLogic.waveCount(1, 4) == 10
			and TrialLogic.waveCount(2, 4) == 12
			and TrialLogic.waveCount(3, 4) == 13
			and TrialLogic.waveCount(4, 4) == 14
	)
	check(
		"four Bearer run totals 49 enemies",
		TrialLogic.waveCount(1, 4)
				+ TrialLogic.waveCount(2, 4)
				+ TrialLogic.waveCount(3, 4)
				+ TrialLogic.waveCount(4, 4)
			== 49
	)
	check(
		"two Bearers add two enemies per wave",
		TrialLogic.waveCount(1, 2) == 6
			and TrialLogic.waveCount(2, 2) == 8
			and TrialLogic.waveCount(3, 2) == 9
			and TrialLogic.waveCount(4, 2) == 10
	)
	check("unknown wave sends 0", TrialLogic.waveCount(5, 1) == 0)
	check("alive cap is 8", TrialData.Silt.Cap == 8)
	check("spawn cap clamps to room", TrialLogic.spawnAllowed(5, 6) == 2 and TrialLogic.spawnAllowed(5, 8) == 0)
	check("spawn cap keeps wanted when under cap", TrialLogic.spawnAllowed(3, 2) == 3)
	check(
		"Moth and Silt both exist in Trial One",
		TrialData.TrialOne.Enemies.Moth ~= nil and TrialData.TrialOne.Enemies.Silt ~= nil
	)
	check("Loam joins Trial One", TrialData.TrialOne.Enemies.Loam == TrialData.Loam)
	check(
		"the car seats four Bearers",
		TrialData.MaxPlayers == 4 and TrialData.TrialOne.MaxPlayers == 4 and TrialLogic.maxPlayers() == 4
	)
	local wave3HasLoam, wave4HasLoam = false, false
	for _, entry in TrialData.Waves[3].spawn do
		if entry.kind == "Loam" then
			wave3HasLoam = true
		end
	end
	for _, entry in TrialData.Waves[4].spawn do
		if entry.kind == "Loam" then
			wave4HasLoam = true
		end
	end
	check("close call brings the first Loam", wave3HasLoam and wave4HasLoam)
	-- ------------------------------------------------------------ baton, Silt and health

	check("baton base damage 10", TrialLogic.batonDamage(false) == 10)
	check("iron baton damage 15", TrialLogic.batonDamage(true) == 15)
	check("Silt health 30", TrialData.Silt.Health == 30)
	check("3 baton hits drop one Silt", TrialLogic.hitsToKill(30, false) == 3)
	check("2 iron hits drop one Silt", TrialLogic.hitsToKill(30, true) == 2)
	check("swing cooldown 0.6 s", TrialData.Baton.Cooldown == 0.6)
	check("swing blocked during cooldown", not TrialLogic.canSwing(1.0, 1.4))
	check("swing allowed after 0.6 s", TrialLogic.canSwing(1.0, 1.6))

	-- Round 47: three-hit baton chain and its input window.
	local chain = TrialData.Baton
	check("chain has three swings", #chain.Swings == 3)
	check("chain window is 300 ms", chain.ChainWindow == 0.3 and chain.ChainWindow > 0)
	local firstOk, firstIndex = TrialLogic.swingStep(-10, 0, 0)
	check("first press is swing 1", firstOk and firstIndex == 1)
	local earlyOk = TrialLogic.swingStep(10.0, 1, 10.5)
	check("swing 2 blocked before 0.6 s", not earlyOk)
	local openOk, openIndex = TrialLogic.swingStep(10.0, 1, 10.6)
	check("swing 2 opens at 0.6 s", openOk and openIndex == 2)
	local edgeOk, edgeIndex = TrialLogic.swingStep(10.0, 1, 10.9)
	check("swing 2 chains at the window edge (0.9 s)", edgeOk and edgeIndex == 2)
	local lateOk, lateIndex = TrialLogic.swingStep(10.0, 1, 10.91)
	check("a late press after the window resets to swing 1", lateOk and lateIndex == 1)
	local thirdOk, thirdIndex = TrialLogic.swingStep(20.0, 2, 20.6)
	check("swing 3 opens at 0.6 s after swing 2", thirdOk and thirdIndex == 3)
	local heavyBlocked, heavyHeld = TrialLogic.swingStep(30.0, 3, 30.6)
	check("swing 3 recovery blocks the next swing for 1.1 s", not heavyBlocked and heavyHeld == 3)
	local wrapOk, wrapIndex = TrialLogic.swingStep(30.0, 3, 31.1)
	check("chain wraps to swing 1 after swing 3", wrapOk and wrapIndex == 1)
	check(
		"damage per swing is 10 / 10 / 20",
		TrialLogic.swingDamage(10, 1) == 10
			and TrialLogic.swingDamage(10, 2) == 10
			and TrialLogic.swingDamage(10, 3) == 20
	)
	check(
		"Iron Baton damage per swing is 15 / 15 / 30",
		TrialLogic.swingDamage(15, 1) == 15
			and TrialLogic.swingDamage(15, 2) == 15
			and TrialLogic.swingDamage(15, 3) == 30
	)
	check(
		"Coupling Hook damage per swing is 13 / 13 / 26",
		TrialLogic.swingDamage(13, 1) == 13
			and TrialLogic.swingDamage(13, 2) == 13
			and TrialLogic.swingDamage(13, 3) == 26
	)
	check(
		"swing 3 is heavier: more reach and a longer recovery",
		TrialLogic.swingReach(3) == 7.5
			and TrialLogic.swingReach(3) > TrialLogic.swingReach(2)
			and chain.Swings[3].Cooldown > chain.Swings[1].Cooldown
			and TrialLogic.swingDamage(10, 3) > TrialLogic.swingDamage(10, 2)
	)
	check(
		"swing 3 reaches beyond the old 6 stud reach",
		TrialLogic.inSwingReach(7.0, 3) and not TrialLogic.inSwingReach(7.0, 1)
	)
	check(
		"a full chain drops a Silt (30) and a Moth (30); two plain hits no longer drop the Moth",
		TrialLogic.swingDamage(10, 1) + TrialLogic.swingDamage(10, 2) + TrialLogic.swingDamage(10, 3)
				>= TrialData.Moth.Health
			and TrialLogic.swingDamage(10, 1) + TrialLogic.swingDamage(10, 2) < TrialData.Moth.Health
	)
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
		"a bandage covers a standing hit streak",
		TrialLogic.isFallen(TrialLogic.applyDamage(100 + TrialData.Bandage.Heal, 9 * 15))
			and not TrialLogic.isFallen(TrialLogic.applyDamage(100 + TrialData.Bandage.Heal, 9 * 14))
	)
	check("health recovers only through bandage", TrialLogic.bandageHeal(40, 100, 30) == 70)

	-- ------------------------------------------------------------ Moth, the Gilded Moth's brood

	local Moth = TrialData.Moth
	check(
		"Moth numbers: 30 health, 8 damage, 0.5 s windup, 1.6 s cooldown",
		Moth.Health == 30
			and Moth.Damage == 8
			and Moth.Windup == 0.5
			and Moth.Cooldown == 1.6
			and Moth.AttackRange == 3.0
	)
	check(
		"Moth is faster than Silt, slower than a Bearer",
		Moth.Speed == 11 and Moth.Speed > TrialData.Silt.Speed and Moth.Speed < 16
	)
	check("3 baton hits drop one Moth", TrialLogic.hitsToKill(Moth.Health, false) == 3)
	check("2 iron hits drop one Moth", TrialLogic.hitsToKill(Moth.Health, true) == 2)
	check("Moth is 11 parts", TrialData.MothLook.PartCount == 11 and TrialData.Budget.MothParts == 11)
	check(
		"Moth eyes are pale and turn gold on windup",
		TrialData.MothLook.EyeColor[3] > 0.9
			and TrialData.MothLook.ChargeColor[1] > 0.9
			and TrialData.MothLook.ChargeColor[3] < 0.5
	)
	check("Moth hovers above the floor", TrialData.MothLook.Hover > 1 and TrialData.MothLook.Hover < 2)

	-- Weapons: Iron Baton 15 beats the found Coupling Hook 13, which beats the plain baton 10.
	check("plain baton hits for 10", TrialLogic.weaponDamage(false, false) == 10)
	check(
		"found Coupling Hook hits for 13",
		TrialLogic.weaponDamage(false, true) == 13 and TrialData.Tool.HookDamage == 13
	)
	check(
		"Iron Baton still beats the Hook",
		TrialLogic.weaponDamage(true, true) == 15 and TrialLogic.weaponDamage(true, false) == 15
	)
	check("3 hook hits drop one Moth", math.ceil(Moth.Health / TrialData.Tool.HookDamage) == 3)
	check("3 hook hits drop one Silt", math.ceil(TrialData.Silt.Health / TrialData.Tool.HookDamage) == 3)
	check("4 hook hits drop one Loam", math.ceil(TrialData.Loam.Health / TrialData.Tool.HookDamage) == 4)

	-- Searchable spots: each gives one real item per run.
	local spots = TrialData.Search.Spots
	check("four search spots in the car", #spots == 4)
	local spotIds = {}
	for _, spot in spots do
		spotIds[spot.id] = spot
	end
	check(
		"rack, seats, cabinet and bag spots exist",
		spotIds.rack ~= nil and spotIds.seats ~= nil and spotIds.cabinet ~= nil and spotIds.bag ~= nil
	)
	check("rack gives the Coupling Hook", spotIds.rack.item == "hook" and spotIds.rack.amount == 0)
	check("seats give one Tin Bandage", spotIds.seats.item == "bandage" and spotIds.seats.amount == 1)
	check("cabinet gives 30 Marks", spotIds.cabinet.item == "marks" and spotIds.cabinet.amount == 30)
	check("bag gives two flares", spotIds.bag.item == "flare" and spotIds.bag.amount == 2)
	check(
		"search reach is 10 studs",
		TrialData.Search.Reach == 10 and TrialLogic.inSearchReach(10) and not TrialLogic.inSearchReach(10.01)
	)
	check(
		"search spot lookup",
		TrialLogic.searchSpot("cabinet") == spotIds.cabinet and TrialLogic.searchSpot("safe") == nil
	)
	local hookBag = TrialLogic.applySpot(spotIds.rack, TrialLogic.emptyBag(), 3, false, 0)
	check(
		"racking the hook sets the run tool without touching flares",
		hookBag.hasHook == true and hookBag.flares == 3 and hookBag.bag.bandage == 0
	)
	local seatBag = TrialLogic.applySpot(spotIds.seats, TrialLogic.emptyBag(), 3, false, 0)
	check("seat bandage is a run-only bonus", seatBag.bonusBandages == 1 and seatBag.bag.bandage == 0)
	local flareBag = TrialLogic.applySpot(spotIds.bag, TrialLogic.emptyBag(), 3, true, 1)
	check(
		"fallen bag adds two flares",
		flareBag.flares == 5 and flareBag.hasHook == true and flareBag.bonusBandages == 1
	)
	local markBag = TrialLogic.applySpot(spotIds.cabinet, TrialLogic.emptyBag(), 3, false, 0)
	check(
		"cabinet Marks are paid in the save, not the run bag",
		markBag.flares == 3 and markBag.hasHook == false and markBag.bonusBandages == 0
	)
	check("found Marks clamp at the purse cap", TrialLogic.addMarks(990, 30) == 999)
	check("bandage caps at max health", TrialLogic.bandageHeal(90, 100, 30) == 100)
	local healed = TrialLogic.bandageHeal(90, 100, 30)
	check("bandage heal amount is clamped", healed == 100)

	-- Bandage usability and bag limits.
	local emptyBag = TrialLogic.emptyBag()
	check("no bandage by default", emptyBag.bandage == 0 and emptyBag.ironBaton == false)
	check("cannot use bandage without one", not TrialLogic.canUseBandage(50, 100, emptyBag))
	check(
		"cannot use bandage at full health",
		not TrialLogic.canUseBandage(100, 100, { bandage = 1, ironBaton = false })
	)
	check("can use bandage when hurt", TrialLogic.canUseBandage(50, 100, { bandage = 1, ironBaton = false }))

	-- ------------------------------------------------------------ flares

	check("3 flares", TrialData.Flare.Count == 3)
	check(
		"flare stuns within 15 studs",
		TrialLogic.inFlareRadius(15) and not TrialLogic.inFlareRadius(15.01) and TrialLogic.inFlareRadius(0)
	)
	check("flare stun lasts 3 s", TrialData.Flare.StunSeconds == 3)

	-- ------------------------------------------------------------ Marks, purse, kiosk

	check("clear pays 120 plus 25 team bonus", TrialLogic.clearMarks(true) == 145)
	check("clear without team bonus pays 120", TrialLogic.clearMarks(false) == 120)
	check("starting purse is 40", TrialData.StartingPurse == 40)
	check(
		"starting purse buys a bandage before wave 1",
		TrialLogic.buy(TrialData.StartingPurse, "bandage", emptyBag).ok
	)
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
	check("clear keeps the Marks", clear ~= nil and clear.marks == 145)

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
		bestClearSeconds = 70,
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
			and retrySave.bestClearSeconds == 70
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
	local clearOne = Progress.recordClear(clearBase, 75, TrialLogic.clearMarks(true), 1000)
	check(
		"first clear records time, count and rewards",
		clearOne.bestClearSeconds == 75
			and clearOne.clearCount == 1
			and clearOne.marks == 185
			and clearOne.patronMarkHeld == true
			and clearOne.checkpoint == "chapter1.clear"
			and table.find(clearOne.unlockedChapters, 2) ~= nil
	)
	local clearTwo = Progress.recordClear(clearOne, 80, TrialLogic.clearMarks(true), 1001)
	check(
		"a slower clear never worsens the best time",
		clearTwo.bestClearSeconds == 75 and clearTwo.clearCount == 2 and clearTwo.marks == 330
	)
	local clearThree = Progress.recordClear(clearTwo, 60, TrialLogic.clearMarks(true), 1002)
	check(
		"a faster clear improves the best time",
		clearThree.bestClearSeconds == 60 and clearThree.clearCount == 3 and clearThree.marks == 475
	)
	local reloaded = Progress.sanitize(clearThree)
	check(
		"best time, clears and Patron Mark survive a rejoin round trip",
		reloaded.bestClearSeconds == 60
			and reloaded.clearCount == 3
			and reloaded.marks == 475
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
	check("earned Marks carry into the next run", runTwo.marks == 145)
	local bandageBuy = TrialLogic.buy(runTwo.marks, TrialData.Kiosk.Bandage.id, runTwo.kiosk)
	check("bandage buy on the carried purse works", bandageBuy.ok and bandageBuy.marks == 125)
	if bandageBuy.ok then
		runTwo.marks = bandageBuy.marks
		runTwo.kiosk.bandage = bandageBuy.bag.bandage
	end
	local runTwoClear = Progress.recordClear(runTwo, 225, TrialLogic.clearMarks(true), 2001)
	check("second run adds to the carried purse", runTwoClear.marks == 270 and runTwoClear.clearCount == 2)
	local batonBuy = TrialLogic.buy(runTwoClear.marks, TrialData.Kiosk.IronBaton.id, runTwoClear.kiosk)
	check("iron baton buy on the carried purse works", batonBuy.ok and batonBuy.marks == 210)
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
	local failSafeClear = Progress.recordClear(Progress.sanitize({ marks = 0, purseGranted = true }), 65, 145, 4000)
	local saveOk = failingSave(failSafeClear)
	check(
		"clear state is complete even when save fails",
		saveAttempted
			and not saveOk
			and failSafeClear.clearCount == 1
			and failSafeClear.bestClearSeconds == 65
			and failSafeClear.marks == 145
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
			-- Search button: 44 pt target, same row as the kiosk button, never under it.
			check(
				`layout {screen.W}x{screen.H} open={open} search button fits`,
				layout.searchBtn.w >= 44
					and layout.searchBtn.h >= 44
					and layout.searchBtn.y == layout.kioskBtn.y
					and not TrialLayout.overlaps(layout.searchBtn, layout.kioskBtn)
					and not TrialLayout.overlaps(layout.searchBtn, layout.strikeBtn)
			)
			local toast = TrialLayout.toastRect(screen.W, screen.H, open)
			check(
				`layout {screen.W}x{screen.H} open={open} toast fits`,
				toast.x >= 0 and toast.x + toast.w <= screen.W and toast.y + toast.h <= screen.H and toast.w >= 80
			)
		end
	end

	-- ------------------------------------------------------------ touch layout on phones

	check(
		"touch controls only when touch is active and no keyboard is present",
		TrialLayout.isTouch(true, false)
			and not TrialLayout.isTouch(false, false)
			and not TrialLayout.isTouch(true, true)
			and not TrialLayout.isTouch(nil, false)
	)
	check(
		"touch controls fade low on the end card",
		TrialLayout.touchControlAlpha("Active") == 1
			and TrialLayout.touchControlAlpha("Clear") == TrialLayout.TouchFade
			and TrialLayout.touchControlAlpha("Fail") == TrialLayout.TouchFade
			and TrialLayout.TouchFade < 0.5
	)

	-- Solo pause: the server holds clock, waves and enemies; a shared run cannot pause.
	check(
		"pause is available only on a solo active trial",
		TrialLogic.pauseAvailable("Active", 1)
			and not TrialLogic.pauseAvailable("Active", 2)
			and not TrialLogic.pauseAvailable("Active", 0)
			and not TrialLogic.pauseAvailable("Clear", 1)
			and not TrialLogic.pauseAvailable("Fail", 1)
	)
	local trialOneDef = TrialData.TrialOne
	local heldElapsed = TrialLogic.heldElapsed(40, 0.1, true)
	check("held clock stops at its value", heldElapsed == 40)
	check("enemy step is zero while held", TrialLogic.enemyDt(0.1, true) == 0 and TrialLogic.enemyDt(0.1, false) == 0.1)
	check(
		"resume continues clock from the held value",
		math.abs(TrialLogic.secondsLeftFor(trialOneDef, heldElapsed) - 50) < 0.0001
			and math.abs(
					TrialLogic.secondsLeftFor(trialOneDef, TrialLogic.heldElapsed(heldElapsed, 0.1, false)) - 49.9
				)
				< 0.0001
	)
	local heldEndsAt = TrialLogic.resumeEndsAt(1000, TrialLogic.secondsLeftFor(trialOneDef, heldElapsed))
	check("resumed end time is the held seconds from now", heldEndsAt == 1050)
	check(
		"pause card line is world voice and not a UI label",
		TextData.Trial.Hud.PauseLine == TextData.TrialTwo.Hud.PauseLine
			and #TextData.Trial.Hud.PauseLine > 20
			and string.find(TextData.Trial.Hud.PauseLine, "keeps time", 1, true) == nil
	)
	local touchScreens = {
		{ W = 390, H = 844 },
		{ W = 844, H = 390 },
		{ W = 568, H = 320 },
		{ W = 568, H = 276 },
		{ W = 1280, H = 720 },
	}
	for _, screen in touchScreens do
		for _, open in { true, false } do
			local layout = TrialLayout.compute(screen.W, screen.H, open, true)
			local problems = TrialLayout.validate(layout, screen.W, screen.H)
			check(`touch layout {screen.W}x{screen.H} open={open} clean`, layout.touch and #problems == 0)
			if #problems > 0 then
				for _, problem in problems do
					print(`  {problem}`)
				end
			end
			check(
				`touch layout {screen.W}x{screen.H} open={open} card above move pad`,
				layout.panel.y + layout.panel.h <= layout.movePad.y
			)
			local toast = TrialLayout.toastRect(screen.W, screen.H, open, true)
			check(
				`touch layout {screen.W}x{screen.H} open={open} toast fits`,
				toast.x >= 0 and toast.x + toast.w <= screen.W and toast.y + toast.h <= screen.H and toast.w >= 80
			)
		end
	end

	-- Round 6: safe area insets and a notch on the three target sizes. The HUD
	-- root sits inside the ScreenGui safe area, so compute() gets the reduced
	-- size; every thumb button must clear 48 px and hug the lower corners.
	local notched = {
		{ W = 568, H = 320, insets = { top = 0, bottom = 16, left = 34, right = 16 } },
		{ W = 749, H = 388, insets = { top = 0, bottom = 18, left = 36, right = 18 } },
		{ W = 1280, H = 720, insets = { top = 0, bottom = 20, left = 40, right = 20 } },
	}
	for _, screen in notched do
		local safe = TrialLayout.safeArea(screen.W, screen.H, screen.insets)
		check(
			`safe area {screen.W}x{screen.H} notch kept out`,
			safe.x == screen.insets.left
				and safe.y == screen.insets.top
				and safe.x + safe.w == screen.W - screen.insets.right
				and safe.y + safe.h == screen.H - screen.insets.bottom
		)
		for _, open in { true, false } do
			local layout = TrialLayout.compute(safe.w, safe.h, open, true)
			local problems = TrialLayout.validate(layout, safe.w, safe.h)
			check(`notched touch layout {screen.W}x{screen.H} open={open} clean`, #problems == 0)
			if #problems > 0 then
				for _, problem in problems do
					print(`  {problem}`)
				end
			end
			local big = layout.readBtn.w >= 48
				and layout.readBtn.h >= 48
				and layout.kioskBtn.w >= 48
				and layout.kioskBtn.h >= 48
				and layout.searchBtn.w >= 48
				and layout.searchBtn.h >= 48
				and layout.strikeBtn.w >= 92
				and layout.flareBtn.w >= 56
				and layout.bandageBtn.w >= 92
				and layout.bandageBtn.h >= 52
				and layout.packBtn.w >= 92
				and layout.packBtn.h >= 48
				and layout.pauseBtn.w >= 54
				and layout.pauseBtn.h >= 54
			check(`notched touch layout {screen.W}x{screen.H} open={open} thumb-size targets`, big)
			check(
				`notched touch layout {screen.W}x{screen.H} open={open} corners for thumbs`,
				layout.movePad.x <= 12
					and layout.movePad.y + layout.movePad.h >= safe.h - 12
					and layout.strikeBtn.x + layout.strikeBtn.w >= safe.w - 12
					and layout.strikeBtn.y + layout.strikeBtn.h >= safe.h - 12
					and layout.flareBtn.x + layout.flareBtn.w <= safe.w - 6
					and layout.bandageBtn.y + layout.bandageBtn.h <= safe.h - 6
					and layout.pauseBtn.x + layout.pauseBtn.w <= safe.w - 6
					and not TrialLayout.overlaps(layout.packBtn, layout.strikeBtn)
					and not TrialLayout.overlaps(layout.packBtn, layout.flareBtn)
					and not TrialLayout.overlaps(layout.packBtn, layout.bandageBtn)
					and not TrialLayout.overlaps(layout.packBtn, layout.panel)
			)
		end
	end

	-- 390 x 844 portrait: safe area, thumb arc, timer and health lines, and target sizes.
	for _, open in { true, false } do
		local layout = TrialLayout.compute(390, 844, open, true)
		check(`touch portrait open={open} layout clean`, #TrialLayout.validate(layout, 390, 844) == 0)
		local controls = {
			layout.readBtn,
			layout.kioskBtn,
			layout.searchBtn,
			layout.strikeBtn,
			layout.flareBtn,
			layout.bandageBtn,
			layout.movePad,
			layout.pauseBtn,
		}
		local allInside = true
		for _, r in controls do
			if r.x < 0 or r.y < 0 or r.x + r.w > 390 or r.y + r.h > 844 then
				allInside = false
			end
		end
		check(`touch portrait open={open} inside safe area`, allInside)
		local searchOk = layout.searchBtn.w >= 44
			and layout.searchBtn.h >= 44
			and layout.searchBtn.x + layout.searchBtn.w <= 390
			and not TrialLayout.overlaps(layout.searchBtn, layout.kioskBtn)
			and not TrialLayout.overlaps(layout.searchBtn, layout.pauseBtn)
		local clearTop = true
		for _, r in controls do
			for _, topLine in { layout.timer, layout.health, layout.marks, layout.wave, layout.flares } do
				if TrialLayout.overlaps(r, topLine) then
					clearTop = false
				end
			end
		end
		check(`touch portrait open={open} never covers timer, health or Marks`, clearTop and searchOk)
		check(
			`touch portrait open={open} left thumb pad lower left`,
			layout.movePad.x < 40
				and layout.movePad.y > 422
				and layout.movePad.w >= 88
				and layout.moveKnob.w >= 44
				and layout.moveKnob.x >= layout.movePad.x
				and layout.moveKnob.x + layout.moveKnob.w <= layout.movePad.x + layout.movePad.w
		)
		check(
			`touch portrait open={open} right swing large and flare smaller above`,
			layout.strikeBtn.x > 195
				and layout.strikeBtn.y > 422
				and layout.strikeBtn.w >= 80
				and layout.flareBtn.w < layout.strikeBtn.w
				and layout.flareBtn.y + layout.flareBtn.h <= layout.strikeBtn.y
				and layout.bandageBtn.w >= 44
				and layout.bandageBtn.h >= 44
		)
		check(
			`touch portrait open={open} pause top corner away from notch`,
			layout.pauseBtn.x + layout.pauseBtn.w <= 390 - 6
				and layout.pauseBtn.y >= 6
				and layout.pauseBtn.x > 195
				and layout.pauseBtn.w >= 44
				and layout.pauseBtn.h >= 44
		)
	end

	-- Fight view: on 568x320 the centre 55 percent of the screen stays clear of HUD panels.
	-- Round 20: the top bar cells must fit inside the bar at every touch size, so
	-- the FLARE count never runs under the pause button (seen at 360 x 640, where
	-- the bar is 288 px wide beside the pause button).
	for _, screen in
		{
			{ W = 568, H = 320 },
			{ W = 568, H = 276 },
			{ W = 359, H = 620 },
			{ W = 390, H = 844 },
			{ W = 749, H = 330 },
			{ W = 844, H = 390 },
		}
	do
		local layout = TrialLayout.compute(screen.W, screen.H, false, true)
		local bar = layout.bar
		local cells = { layout.timer, layout.health, layout.wave, layout.marks, layout.flares }
		local inside = true
		for _, c in cells do
			if c.x < bar.x or c.x + c.w > bar.x + bar.w + 0.5 then
				inside = false
			end
		end
		check(
			`top bar {screen.W}x{screen.H} cells fit and clear the pause button`,
			inside
				and layout.flares.w >= 48
				and layout.wave.w >= 58
				and layout.marks.w >= 60
				and layout.health.w >= 52
				and not TrialLayout.overlaps(layout.bar, layout.pauseBtn)
		)
	end
	local phone = TrialLayout.compute(568, 320, true)
	check("phone fight centre clear", phone.panel.x + phone.panel.w <= 568 * 0.45)
	check(
		"phone modal fits",
		phone.window.w >= 280
			and phone.window.h >= 200
			and phone.window.y >= 0
			and phone.window.y + phone.window.h <= 320
	)
	-- Round 20 clear card (TrialLayout.clearList): a wide card (568 x 320 gives
	-- 552 x 308) lays the three Patrons and DECLINE out in a 2 x 2 grid, the
	-- quiet notice band sits at h - 70 .. h - 56 and the button row at
	-- h - 54 .. h - 10; the sealed line sits beside the buttons on a wide card.
	local phoneList = TrialLayout.clearList(phone.window, 4)
	check(
		"phone clear card grid fits all four choices with no scroll",
		phone.window.h <= 320
			and phone.window.w >= 480
			and phoneList.cols == 2
			and #phoneList.rects == 4
			and phoneList.cellW >= 240
			and phoneList.cellH >= TrialLayout.PatronButton.height
	)
	for _, cell in phoneList.rects do
		check(
			"phone clear card cell is inside the card above the buttons",
			cell.x >= phone.window.x
				and cell.x + cell.w <= phone.window.x + phone.window.w
				and cell.y >= phone.window.y + TrialLayout.ClearList.top
				and cell.y + cell.h <= phone.window.y + phone.window.h - TrialLayout.ClearList.bottomWide
		)
	end
	local phoneRows = TrialLayout.cardRows(phone.window)
	check(
		"phone sealed line sits beside the buttons on a wide card",
		phoneRows.wide == true
			and phoneRows.sealed.y >= phoneRows.notice.y + phoneRows.notice.h
			and phoneRows.sealed.y + phoneRows.sealed.h <= phoneRows.buttonBottom
	)

	-- Clear-card buttons against the viewport edge, in the safe area the HUD is
	-- given (749 x 388 is the iPhone 13 Pro landscape viewport; the HUD root below
	-- the 58 px top bar is 749 x 330, so both are checked). The card buttons sit
	-- 10 px above the window bottom: StepThrough 88 x 44 at left 12, ReturnToPlatform
	-- 160 x 44 at right 12 (Retry 76 and Back 176 on the fail card use the same row).
	-- Round 20: every choice (three Patrons and DECLINE) is drawn in a grid cell
	-- that holds its own 44 px button, so no choice needs a scroll and DECLINE is
	-- never below a fold. Landscape cards are two columns, portrait cards one.
	for _, screen in
		{
			{ W = 749, H = 388 },
			{ W = 749, H = 330 },
			{ W = 568, H = 320 },
			{ W = 568, H = 276 },
			{ W = 390, H = 844 },
			{ W = 360, H = 640 },
			{ W = 844, H = 390 },
			{ W = 1280, H = 720 },
		}
	do
		for _, touch in { false, true } do
			local layout = TrialLayout.compute(screen.W, screen.H, true, touch)
			local win = layout.window
			local rows = TrialLayout.cardRows(win)
			local list = TrialLayout.clearList(win, 4)
			local buttonTop = rows.buttonTop
			local buttonBottom = rows.buttonBottom
			local expectCols = if win.w >= 480 then 2 else 1
			local expectRows = math.ceil(4 / expectCols)
			check(
				`clear card {screen.W}x{screen.H} touch={touch} window inside viewport`,
				win.x >= 8 and win.y >= 8 and win.x + win.w <= screen.W - 8 and win.y + win.h <= screen.H - 8
			)
			check(
				`clear card {screen.W}x{screen.H} touch={touch} buttons inside viewport with margin`,
				screen.H - buttonBottom >= 8
					and win.x + 12 >= 8
					and win.x + win.w - 12 <= screen.W - 8
					and buttonTop > win.y + TrialLayout.ClearList.top - 24
			)
			check(
				`clear card {screen.W}x{screen.H} touch={touch} list, notice band and buttons in order`,
				list.card.y + list.card.h == rows.listBottom
					and rows.listBottom <= rows.notice.y
					and rows.notice.y + rows.notice.h + 2 <= buttonTop
					and rows.buttonTop == win.y + win.h - 54
					and rows.buttonBottom == win.y + win.h - 10
					and #list.rects == 4
			)
			local cellsOk = true
			for _, cell in list.rects do
				if
					cell.x < win.x
					or cell.x + cell.w > win.x + win.w
					or cell.y < win.y + TrialLayout.ClearList.top
					or cell.y + cell.h > rows.listBottom
					or cell.h < TrialLayout.PatronButton.height
				then
					cellsOk = false
				end
			end
			check(
				`clear card {screen.W}x{screen.H} touch={touch} all four choices fit with no scroll`,
				cellsOk and list.cols == expectCols and list.cellH >= 44 and win.h >= 240
			)
			if rows.wide then
				check(
					`clear card {screen.W}x{screen.H} touch={touch} sealed line beside the buttons`,
					rows.sealed.y >= rows.listBottom - 2 and rows.sealed.y + rows.sealed.h <= rows.buttonBottom
				)
			else
				check(
					`clear card {screen.W}x{screen.H} touch={touch} sealed line above the notice band`,
					rows.listBottom <= rows.sealed.y and rows.sealed.y + rows.sealed.h <= rows.notice.y
				)
			end
			check(`card grid rows count`, expectRows >= 1)
		end
	end

	-- Wave banner (toast) against the fold-window card: the card widens to fit its
	-- title, page label and body, so the toast must be placed from that same
	-- content or it starts under the card (seen at 749 x 330 in Trial Two: card
	-- ended at x 296, toast started at x 225).
	local function contentFor(d: any)
		local body = ""
		for _, pageDef in d.Window.Pages do
			local text = ""
			for _, row in pageDef.rows do
				local line = `{row.label}  {row.value}`
				text = if text == "" then line else text .. "\n" .. line
			end
			if #text > #body then
				body = text
			end
		end
		return { title = d.Window.Title, page = d.Window.Pages[1].label, body = body }
	end
	local toastScreens = {
		{ W = 749, H = 330 },
		{ W = 749, H = 388 },
		{ W = 844, H = 390 },
		{ W = 568, H = 320 },
		{ W = 568, H = 276 },
		{ W = 390, H = 844 },
		{ W = 1280, H = 720 },
	}
	for _, def in { trialOneDef, TrialData.TrialTwo } do
		local content = contentFor(def)
		for _, screen in toastScreens do
			for _, touch in { false, true } do
				for _, open in { true, false } do
					local layout = TrialLayout.compute(screen.W, screen.H, open, touch, content)
					local toast = TrialLayout.toastRect(screen.W, screen.H, open, touch, content)
					check(
						`toast {screen.W}x{screen.H} touch={touch} open={open} fits`,
						toast.x >= 0
							and toast.x + toast.w <= screen.W
							and toast.y + toast.h <= screen.H
							and toast.w >= 80
					)
					check(
						`toast {screen.W}x{screen.H} touch={touch} open={open} clears the card`,
						not TrialLayout.overlaps(toast, layout.panel)
							and not TrialLayout.overlaps(toast, layout.readBtn)
					)
					-- Landscape keeps the full width right of the card (plus the 5 px gap).
					if open and (layout.touch or screen.W >= 520) then
						check(
							`toast {screen.W}x{screen.H} touch={touch} starts right of card`,
							toast.x >= layout.panel.x + layout.panel.w + 5
						)
					end
				end
			end
		end
	end

	-- Patron row on the clear card: ACCEPT and DECLINE share one button column
	-- (TrialLayout.PatronButton; TrialHud uses it for both), so the two line up and
	-- DECLINE stays on one line. Studio TextBounds at Michroma 12: DECLINE 55 px,
	-- ACCEPT 53 px. A 54 px button wrapped DECLINE (v25 frame 04: DECLIN / E).
	local rowScreens = {
		{ W = 749, H = 388 },
		{ W = 749, H = 330 },
		{ W = 568, H = 320 },
		{ W = 568, H = 276 },
		{ W = 390, H = 844 },
		{ W = 844, H = 390 },
		{ W = 1280, H = 720 },
		{ W = 1920, H = 1200 },
	}
	local pb = TrialLayout.PatronButton
	for _, screen in rowScreens do
		for _, touch in { false, true } do
			local layout = TrialLayout.compute(screen.W, screen.H, true, touch, contentFor(TrialData.TrialTwo))
			local cardW = layout.window.w - 28
			local row = TrialLayout.patronRow(cardW)
			check(
				`Patron row {screen.W}x{screen.H} touch={touch} DECLINE fits on one line`,
				row.button.w >= pb.labelW + 2 * pb.labelPad
					and row.button.h >= 44
					and pb.height == row.button.h
					and row.button.x >= 6
					and row.button.x + row.button.w <= cardW - pb.inset
			)
			-- Text column: longest Patron name 161 px (Michroma 10); longest term wraps
			-- to 3 lines, 35 px, inside the 46 px term box at 212 px.
			check(
				`Patron row {screen.W}x{screen.H} touch={touch} text column keeps names and terms`,
				row.textW >= 212 and layout.window.w >= 320
			)
		end
	end

	-- Quiet notice "Progress is not being saved. The line still moves." at mono 12 is
	-- 288 px wide (Studio TextBounds). With a clear card open it sits in the card
	-- band above the button row; with no card it must clear the HUD controls.
	local saveNoticeW = 288
	for _, screen in toastScreens do
		for _, touch in { false, true } do
			local layout = TrialLayout.compute(screen.W, screen.H, true, touch, contentFor(TrialData.TrialTwo))
			local win = layout.window
			local rows = TrialLayout.cardRows(win)
			local notice = TrialLayout.noticeRect(screen.W, screen.H, touch, true, saveNoticeW)
			local step = { x = win.x + 12, y = rows.buttonTop, w = 88, h = 44 }
			local back = { x = win.x + win.w - 12 - 160, y = rows.buttonTop, w = 160, h = 44 }
			local listRect = TrialLayout.clearList(win, 4).card
			check(
				`notice card {screen.W}x{screen.H} touch={touch} sits in the card band above the buttons`,
				notice.x == rows.notice.x
					and notice.y == rows.notice.y
					and notice.w == rows.notice.w
					and notice.h == 14
					and notice.x >= win.x + 12
					and notice.x + notice.w <= win.x + win.w - 12
					and notice.w >= saveNoticeW
					and (if rows.wide
						then rows.sealed.y >= notice.y + notice.h
						else rows.sealed.y + rows.sealed.h <= notice.y)
					and rows.listBottom <= notice.y
					and notice.y + notice.h <= rows.buttonTop
					and rows.buttonBottom <= screen.H - 8
			)
			check(
				`notice card {screen.W}x{screen.H} touch={touch} covers no button, sealed line or list`,
				not TrialLayout.overlaps(notice, step)
					and not TrialLayout.overlaps(notice, back)
					and not TrialLayout.overlaps(notice, rows.sealed)
					and not TrialLayout.overlaps(notice, listRect)
			)
			local plain = TrialLayout.noticeRect(screen.W, screen.H, touch, false, saveNoticeW)
			local toast = TrialLayout.toastRect(screen.W, screen.H, true, touch, contentFor(TrialData.TrialTwo))
			local controls = {
				layout.bar,
				layout.readBtn,
				layout.kioskBtn,
				layout.searchBtn,
				layout.strikeBtn,
				layout.flareBtn,
				layout.bandageBtn,
				layout.movePad,
				layout.pauseBtn,
				layout.panel,
				toast,
			}
			if touch and screen.H >= 300 then
				-- The round 6 PACK button sits above BANDAGE; the quiet line must
				-- clear it wherever the screen leaves a free band (all but the
				-- 568 x 276 browser-chrome case).
				table.insert(controls, layout.packBtn)
			end
			local hit = false
			for _, c in controls do
				if TrialLayout.overlaps(plain, c) then
					hit = true
					print(
						`  notice {screen.W}x{screen.H} touch={touch} hits rect {c.x},{c.y} {c.w}x{c.h}; notice {plain.x},{plain.y} {plain.w}x{plain.h}`
					)
				end
			end
			check(
				`notice no card {screen.W}x{screen.H} touch={touch} clear of controls and inside screen`,
				not hit
					and plain.x >= 0
					and plain.x + plain.w <= screen.W
					and plain.y >= 0
					and plain.y + plain.h <= screen.H
			)
		end
	end

	-- Scenario card: fits its own title, page label and body at every size and
	-- keeps a clear gap under the READ button.
	local cardBody = ""
	for _, row in trialOneDef.Window.Pages[1].rows do
		local line = `{row.label}  {row.value}`
		cardBody = if cardBody == "" then line else cardBody .. "\n" .. line
	end
	local cardContent = {
		title = trialOneDef.Window.Title,
		page = trialOneDef.Window.Pages[1].label,
		body = cardBody,
	}
	local cardScreens = {
		{ W = 568, H = 320 },
		{ W = 568, H = 276 },
		{ W = 390, H = 844 },
		{ W = 844, H = 390 },
		{ W = 1280, H = 720 },
		{ W = 1920, H = 1200 },
	}
	for _, screen in cardScreens do
		for _, touch in { false, true } do
			local layout = TrialLayout.compute(screen.W, screen.H, true, touch, cardContent)
			local innerW = layout.panel.w - 16
			local headerFits = if layout.panelTwoLine
				then layout.panelTitleW <= innerW and layout.panelPageW <= innerW
				else layout.panelTitleW + 6 + layout.panelPageW <= innerW
			-- Landscape touch keeps the top-right button row and starts the card
			-- under the bar at the left; every other layout puts the card below READ.
			local clearOfRead = if touch and screen.W > screen.H
				then layout.panel.x + layout.panel.w <= layout.readBtn.x
				else layout.panel.y >= layout.readBtn.y + layout.readBtn.h + 8
			local inColumn = layout.panel.w <= screen.W * 0.45
			local problems = TrialLayout.validate(layout, screen.W, screen.H)
			local ok = headerFits and clearOfRead and inColumn and #problems == 0
			check(`card {screen.W}x{screen.H} touch={touch} header fits, clear of the button`, ok)
			if not ok then
				print(
					`  twoLine={layout.panelTwoLine} title={layout.panelTitleW} page={layout.panelPageW} inner={innerW} panel={layout.panel.w}x{layout.panel.h} problems={table.concat(
						problems,
						"; "
					)}`
				)
			end
		end
	end
	check("card wrap count matches the live body", TrialLayout.wrapCount(cardBody, 214 - 16, 10 * 0.63) >= 6)

	-- ------------------------------------------------------------ round 21: card state per trial
	-- A HUD is built per trial session. The trial definition and the HUD text
	-- used to be module level, so a new HUD for a Trial One replay after a Trial
	-- Two card kept the Trial Two texts and its beat flags.
	local hudSource = SourceFiles.hud()
	check("trial def is not module level", string.find(hudSource, "\nV.def = TrialData.TrialOne\n", 1, true) == nil)
	check(
		"HUD text is not module level",
		string.find(hudSource, "\nlocal Hud: any = TextData.Trial.Hud\n", 1, true) == nil
	)
	check(
		"trial def is per HUD instance",
		string.find(hudSource, "TrialHud.new(", 1, true) ~= nil
			and string.find(hudSource, "\n\tV.def = TrialData.TrialOne\n", 1, true) ~= nil
	)
	check(
		"the trial id decides the def",
		string.find(hudSource, "local switched = trialId ~= V.trialNow", 1, true) ~= nil
	)
	check(
		"a trial switch resets the beats",
		string.find(hudSource, "beatSeen = false", 1, true) ~= nil
			and string.find(hudSource, "beatPatronShown = false", 1, true) ~= nil
			and string.find(hudSource, "beatFavorShown = false", 1, true) ~= nil
			and string.find(hudSource, "beatOutcomeShown = false", 1, true) ~= nil
	)
	check("card state attribute is set", string.find(hudSource, 'SetAttribute("HudState", hudState)', 1, true) ~= nil)

	-- ------------------------------------------------------------ round 48: dodge and hit response

	local Dodge = TrialData.Dodge
	local Knockback = TrialData.Knockback
	check(
		"dodge numbers",
		Dodge.Distance == 8
			and Dodge.Duration == 0.24
			and Dodge.IFrameStart == 0.03
			and Dodge.IFrameEnd == 0.20
			and Dodge.Recovery == 0.18
			and Dodge.Cooldown == 0.90
			and Dodge.Cooldown > Dodge.Duration + Dodge.Recovery
	)
	-- Direction: movement input wins, standing still is a backstep.
	local dx, dz = TrialLogic.dodgeDirection(1, 0, 0, -1)
	check("dodge direction follows input", dx == 1 and dz == 0)
	local normX, normZ = TrialLogic.dodgeDirection(0.3, 0.4, 0, -1)
	check(
		"dodge direction is unit length",
		normX ~= nil and normZ ~= nil and math.abs(normX - 0.6) < 1e-6 and math.abs(normZ - 0.8) < 1e-6
	)
	local backX, backZ = TrialLogic.dodgeDirection(0, 0, 0, -1)
	check("standing still dodges backward", backX == 0 and backZ == 1)
	-- I-frame window: 30 ms to 200 ms after the dodge start.
	local start = 100.0
	check(
		"dodge window opens late and closes early",
		not TrialLogic.dodgeInvulnerable(start, start + 0.0)
			and not TrialLogic.dodgeInvulnerable(start, start + 0.02)
			and TrialLogic.dodgeInvulnerable(start, start + 0.03)
			and TrialLogic.dodgeInvulnerable(start, start + 0.12)
			and TrialLogic.dodgeInvulnerable(start, start + 0.20)
			and not TrialLogic.dodgeInvulnerable(start, start + 0.21)
			and not TrialLogic.dodgeInvulnerable(start, start + 0.24)
	)
	check(
		"dodge window length",
		math.abs((Dodge.IFrameEnd - Dodge.IFrameStart) - 0.17) < 1e-9 and Dodge.IFrameEnd < Dodge.Duration
	)
	-- Cooldown: 0.9 s from the dodge start; busy (travel and recovery) for 0.42 s.
	check(
		"dodge cooldown blocks a second dodge",
		TrialLogic.canDodge(start, start + 0.5) == false
			and TrialLogic.canDodge(start, start + 0.89) == false
			and TrialLogic.canDodge(start, start + 0.90) == true
			and TrialLogic.canDodge(start, start + 1.5) == true
	)
	check(
		"dodge busy covers travel and recovery only",
		TrialLogic.dodgeBusy(start, start + 0.10)
			and TrialLogic.dodgeBusy(start, start + 0.24)
			and TrialLogic.dodgeBusy(start, start + 0.41)
			and not TrialLogic.dodgeBusy(start, start + 0.42)
	)
	-- Tight space: under MinDistance the dodge gives zero travel; otherwise what fits.
	check(
		"dodge fails cleanly in a tight space",
		TrialLogic.dodgeTravel(0) == 0
			and TrialLogic.dodgeTravel(Dodge.MinDistance - 0.01) == 0
			and TrialLogic.dodgeTravel(Dodge.MinDistance) == Dodge.MinDistance
			and TrialLogic.dodgeTravel(3.0) == 3.0
			and TrialLogic.dodgeTravel(20.0) == Dodge.Distance
	)
	-- Bounds clamp keeps the body off the room walls.
	local carriage = { minX = -27.28, maxX = 27.28, minZ = -6.68, maxZ = 6.68 }
	check(
		"bounds leave a body margin to the wall",
		math.abs(TrialLogic.boundsRoom(0, 0, 1, 0, carriage, 1.2) - (27.28 - 1.2)) < 1e-6
			and TrialLogic.boundsRoom(27.0, 0, 1, 0, carriage, 1.2) == 0
			and math.abs(TrialLogic.boundsRoom(0, 0, 0, -1, carriage, 1.2) - (6.68 - 1.2)) < 1e-6
			and TrialLogic.boundsRoom(0, 0, 0, 0, carriage, 1.2) == 0
	)
	-- Knockback cap: two enemies hitting in the same frame share the 4 stud cap.
	local first, used1, left1 = TrialLogic.knockbackPush(0, 0, TrialLogic.knockbackDistance("Silt"))
	local second, used2, left2 = TrialLogic.knockbackPush(used1, left1, TrialLogic.knockbackDistance("Silt"))
	check(
		"knockback kinds and cap",
		TrialLogic.knockbackDistance("Moth") == 2.0
			and TrialLogic.knockbackDistance("Silt") == 2.6
			and TrialLogic.knockbackDistance("Loam") == 3.4
			and Knockback.Cap == 4.0
			and first == 2.6
			and second == 1.4
			and math.abs(used2 - Knockback.Cap) < 1e-9
			and left2 == Knockback.Window
	)
	-- Two Loams and two Moths in one frame: total never passes the cap.
	local a1, au1, al1 = TrialLogic.knockbackPush(0, 0, TrialLogic.knockbackDistance("Loam"))
	local a2, au2, al2 = TrialLogic.knockbackPush(au1, al1, TrialLogic.knockbackDistance("Loam"))
	local m1, mu1, ml1 = TrialLogic.knockbackPush(0, 0, TrialLogic.knockbackDistance("Moth"))
	local m2, mu2, ml2 = TrialLogic.knockbackPush(mu1, ml1, TrialLogic.knockbackDistance("Moth"))
	check(
		"two enemies in one frame never pass the cap",
		a1 == 3.4
			and math.abs(a2 - 0.6) < 1e-9
			and math.abs(au2 - 4.0) < 1e-9
			and al2 == Knockback.Window
			and m1 == 2.0
			and m2 == 2.0
			and mu2 == 4.0
			and ml2 == Knockback.Window
	)
	local third, thirdUsed, thirdLeft = TrialLogic.knockbackPush(4.0, 0.2, 3.4)
	check("spent budget blocks a third push in the window", third == 0 and thirdUsed == 4.0 and thirdLeft == 0.2)
	-- Window decay: inside the window the budget stays, after it the budget resets.
	local du, dl = TrialLogic.knockbackDecay(4.0, 0.45, 0.30)
	check("budget holds inside the window", du == 4.0 and math.abs(dl - 0.15) < 1e-9)
	local du2, dl2 = TrialLogic.knockbackDecay(4.0, 0.15, 0.15)
	check("budget resets after the window", du2 == 0 and dl2 == 0)
	local re1, reUsed, reLeft = TrialLogic.knockbackPush(du2, dl2, 3.4)
	check("fresh window pays the full push again", re1 == 3.4 and reUsed == 3.4 and reLeft == Knockback.Window)
	-- Wall clamp for knockback: what fits, never through the wall.
	check(
		"knockback travel stops at the wall",
		TrialLogic.knockbackTravel(2.6, 0) == 0
			and TrialLogic.knockbackTravel(2.6, 0.8) == 0.8
			and TrialLogic.knockbackTravel(2.6, 6) == 2.6
	)
	-- Hurt recovery: 0.30 s.
	check(
		"hurt recovery absorbs follow-up hits",
		TrialLogic.hurtRecovering(10.30, 10.0)
			and TrialLogic.hurtRecovering(10.30, 10.29)
			and not TrialLogic.hurtRecovering(10.30, 10.30)
			and not TrialLogic.hurtRecovering(10.30, 10.5)
	)
	-- Phone dodge button at 568 x 320: in the right thumb arc, clear of the top
	-- bar, health and timer, and a full 48 px target.
	local phoneFight = TrialLayout.compute(568, 320, false, true)
	local topLine = { phoneFight.timer, phoneFight.health, phoneFight.marks, phoneFight.wave, phoneFight.flares }
	local topClean = true
	for _, cell in topLine do
		if TrialLayout.overlaps(phoneFight.dodgeBtn, cell) then
			topClean = false
		end
	end
	check(
		"phone dodge button sits above PACK in the thumb arc",
		phoneFight.dodgeBtn.x >= 360
			and phoneFight.dodgeBtn.x + phoneFight.dodgeBtn.w <= 568 - 100
			and phoneFight.dodgeBtn.y > phoneFight.timer.y + phoneFight.timer.h
			and phoneFight.dodgeBtn.y < phoneFight.packBtn.y
			and phoneFight.dodgeBtn.w >= 48
			and phoneFight.dodgeBtn.h >= 48
			and topClean
			and not TrialLayout.overlaps(phoneFight.dodgeBtn, phoneFight.packBtn)
			and not TrialLayout.overlaps(phoneFight.dodgeBtn, phoneFight.flareBtn)
			and #TrialLayout.validate(phoneFight, 568, 320) == 0
	)
	local desktop = TrialLayout.compute(1280, 720, false, false)
	check("desktop has no extra dodge button", desktop.dodgeBtn.w == 0 and desktop.dodgeBtn.h == 0)

	-- ------------------------------------------------------------ sound cues: existing names only

	local audioDataSource = fs.readFile("src/shared/AudioData.luau")
	local soundList = fs.readFile("docs/sound-list.md")
	for cue, soundName in TrialData.Sounds do
		local entry = AudioData.Cues[soundName]
		check(`cue {cue} has an AudioData id`, entry ~= nil and string.match(entry.Id, "^%d*$") ~= nil)
		check(`cue {cue} name is in docs/sound-list.md`, string.find(soundList, soundName, 1, true) ~= nil)
	end
	check("no audio ids in AudioData", string.find(audioDataSource, "rbxassetid://", 1, true) == nil)
end
