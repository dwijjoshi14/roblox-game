--!strict
--[[
	Balance simulation for Trials One, Two and Three. Runs outside Roblox with Lune:
		lune run tests/balance.spec.luau

	It drives the real numbers in TrialData/TrialLogic/TrialTwoRunRules/
	TrialThreeRules/TrialCold/BossData/GiftData through the headless model in
	tests/trial/balance_model.luau. Each trial gets the same 1,000 seeded solo
	runs per profile: Cautious (heavy dodger), FirstTimer (average), Bold and
	Careless. Trial One also keeps its 400 four-player rooms.

	Round 136 bands:
	  Trial One (fixed): cautious 78-86%, first-timer (average) 45-55%.
	  Trial Two: heavy dodger 78-86%, average 35-50%. The exit door is gated
	    on all four enemy groups and the fire wall ramps from 0.7 to 19.0
	    studs/s by wave. The model reaches 82.1% and 47.9%.
	  Trial Three: heavy dodger 78-88%, average 25-35% (hardest trial, clears
	    after a few tries). Phase 3 cadence stays 0.3 s. The Conductor's Cut
	    Line marks the floor after a phase 2/3 dodge; a second dodge within
	    3 s takes 38 damage. The model reaches the bands.

	Model honesty: values from real code constants are listed in the printed
	"model inputs" block. The player policy (pathing, kiting, holding each
	group line, avoiding dropped panels and fire, reaction delay to boss tells,
	boss telegraph evasion, holding the Hearth, saving Last Train as a phase 3
	finisher, no wick lighting) is a guess and is labelled in the same block.
--]]

local process = require("@lune/process")

local Balance = require("./trial/balance_model")
local TrialData = require("../src/shared/TrialData")
local TrialLogic = require("../src/shared/TrialLogic")
local TrialTwoRunRules = require("../src/shared/TrialTwoRunRules")
local TrialThreeRules = require("../src/shared/TrialThreeRules")
local TrialCold = require("../src/shared/TrialCold")
local BossData = require("../src/shared/BossData")
local GiftData = require("../src/shared/GiftData")

local SOLO_RUNS = 1000
local ROOM_RUNS = 400

local TRIAL_TWO_HEAVY_BAND = { min = 0.78, max = 0.86 }
local TRIAL_TWO_AVERAGE_BAND = { min = 0.35, max = 0.50 }
local TRIAL_THREE_HEAVY_BAND = { min = 0.78, max = 0.88 }
local TRIAL_THREE_AVERAGE_BAND = { min = 0.25, max = 0.35 }

local failures = 0

local function check(name: string, condition: boolean): boolean
	if not condition then
		failures += 1
		print(`FAIL {name}`)
	end
	return condition
end

type Summary = {
	runs: number,
	clearRate: number,
	allStandingRate: number,
	avgHealthLeft: number,
	healthP10: number,
	healthP50: number,
	healthP90: number,
	avgHitsTaken: number,
	avgHitsCleared: number,
	avgFlares: number,
	avgBandages: number,
	avgDodges: number,
	avgGrazes: number,
	avgSearches: number,
	avgLastTrainCasts: number,
	avgLastTrainClamped: number,
	avgBossPhase: number,
	fails: number,
	avgFailTime: number,
	failWindows: { number },
	failKinds: { [string]: number },
}

local function percentile(sorted: { number }, fraction: number): number
	if #sorted == 0 then
		return 0
	end
	local index = math.clamp(math.ceil(fraction * #sorted), 1, #sorted)
	return sorted[index]
end

-- Every Balance.run/runTwo/runThree result is a room: a solo run is a room with one Bearer.
local function summarize(results: { any }): Summary
	local runs = #results
	local clearedRooms = 0
	local allStandingRooms = 0
	local bearers = 0
	local clearedBearers = 0
	local hitsSum = 0
	local clearedHitsSum = 0
	local flaresSum = 0
	local bandagesSum = 0
	local dodgesSum = 0
	local grazesSum = 0
	local searchesSum = 0
	local castsSum = 0
	local clampedSum = 0
	local phaseSum = 0
	local fails = 0
	local failTimeSum = 0
	local failWindows = { 0, 0, 0, 0, 0 } -- before wave 1, wave 1, 2, 3, 4
	local failKinds: { [string]: number } = {}
	local healths: { number } = {}
	for _, room in results do
		if room.cleared then
			clearedRooms += 1
		end
		if room.allStanding then
			allStandingRooms += 1
		end
		for _, bearer in room.players do
			bearers += 1
			hitsSum += bearer.hitsTaken
			flaresSum += bearer.flaresUsed
			bandagesSum += bearer.bandagesUsed
			dodgesSum += bearer.dodges
			grazesSum += bearer.grazes
			searchesSum += bearer.searches
			castsSum += bearer.lastTrainCasts or 0
			clampedSum += bearer.lastTrainClamped or 0
			phaseSum += bearer.bossPhaseReached or 0
			if bearer.cleared then
				clearedBearers += 1
				clearedHitsSum += bearer.hitsTaken
				table.insert(healths, bearer.healthLeft)
			else
				fails += 1
				local phase = math.clamp(math.floor(bearer.failWave or 0), 0, 4) + 1
				failWindows[phase] += 1
				local kind = bearer.killedBy or "unknown"
				failKinds[kind] = (failKinds[kind] or 0) + 1
				failTimeSum += bearer.failTime or 0
			end
		end
	end
	table.sort(healths)
	local healthSum = 0
	for _, value in healths do
		healthSum += value
	end
	return {
		runs = runs,
		clearRate = if runs > 0 then clearedRooms / runs else 0,
		allStandingRate = if runs > 0 then allStandingRooms / runs else 0,
		avgHealthLeft = if clearedBearers > 0 then healthSum / clearedBearers else 0,
		healthP10 = percentile(healths, 0.1),
		healthP50 = percentile(healths, 0.5),
		healthP90 = percentile(healths, 0.9),
		avgHitsTaken = if bearers > 0 then hitsSum / bearers else 0,
		avgHitsCleared = if clearedBearers > 0 then clearedHitsSum / clearedBearers else 0,
		avgFlares = if bearers > 0 then flaresSum / bearers else 0,
		avgBandages = if bearers > 0 then bandagesSum / bearers else 0,
		avgDodges = if bearers > 0 then dodgesSum / bearers else 0,
		avgGrazes = if bearers > 0 then grazesSum / bearers else 0,
		avgSearches = if bearers > 0 then searchesSum / bearers else 0,
		avgLastTrainCasts = if bearers > 0 then castsSum / bearers else 0,
		avgLastTrainClamped = if bearers > 0 then clampedSum / bearers else 0,
		avgBossPhase = if bearers > 0 then phaseSum / bearers else 0,
		fails = fails,
		avgFailTime = if fails > 0 then failTimeSum / fails else 0,
		failWindows = failWindows,
		failKinds = failKinds,
	}
end

local function pct(value: number): string
	return string.format("%.1f%%", value * 100)
end

local function printSummary(label: string, s: Summary)
	local kinds = {}
	for kind, count in s.failKinds do
		table.insert(kinds, `{kind} {count}`)
	end
	table.sort(kinds)
	print(
		string.format(
			"%-16s runs=%d roomClear=%s allStanding=%s healthOnClear=%.1f (p10 %.0f p50 %.0f p90 %.0f) "
				.. "hits=%.2f (cleared %.2f) flares=%.2f bandages=%.2f dodges=%.2f grazes=%.2f searches=%.2f",
			label,
			s.runs,
			pct(s.clearRate),
			pct(s.allStandingRate),
			s.avgHealthLeft,
			s.healthP10,
			s.healthP50,
			s.healthP90,
			s.avgHitsTaken,
			s.avgHitsCleared,
			s.avgFlares,
			s.avgBandages,
			s.avgDodges,
			s.avgGrazes,
			s.avgSearches
		)
	)
	print(
		string.format(
			"%-16s bearerFails=%d avgFailTime=%.1fs windows(calm/w1/w2/w3/w4)=%d/%d/%d/%d/%d kinds=[%s]",
			"",
			s.fails,
			s.avgFailTime,
			s.failWindows[1],
			s.failWindows[2],
			s.failWindows[3],
			s.failWindows[4],
			s.failWindows[5],
			table.concat(kinds, ", ")
		)
	)
end

local profiles = Balance.Profiles

local soloCautious: { any } = {}
local soloFirst: { any } = {}
local soloBold: { any } = {}
local soloCareless: { any } = {}
local twoCautious: { any } = {}
local twoFirst: { any } = {}
local twoBold: { any } = {}
local twoCareless: { any } = {}
local threeCautious: { any } = {}
local threeFirst: { any } = {}
local threeBold: { any } = {}
local threeCareless: { any } = {}
local roomWeak: { any } = {}
local roomGood: { any } = {}

for seed = 1, SOLO_RUNS do
	table.insert(soloCautious, Balance.run(profiles.Cautious, 1, seed))
	table.insert(soloFirst, Balance.run(profiles.FirstTimer, 1, seed))
	table.insert(soloBold, Balance.run(profiles.Bold, 1, seed))
	table.insert(soloCareless, Balance.run(profiles.Careless, 1, seed))
	table.insert(twoCautious, Balance.runTwo(profiles.Cautious, seed))
	table.insert(twoFirst, Balance.runTwo(profiles.FirstTimer, seed))
	table.insert(twoBold, Balance.runTwo(profiles.Bold, seed))
	table.insert(twoCareless, Balance.runTwo(profiles.Careless, seed))
	table.insert(threeCautious, Balance.runThree(profiles.Cautious, seed))
	table.insert(threeFirst, Balance.runThree(profiles.FirstTimer, seed))
	table.insert(threeBold, Balance.runThree(profiles.Bold, seed))
	table.insert(threeCareless, Balance.runThree(profiles.Careless, seed))
end
for seed = 1, ROOM_RUNS do
	table.insert(roomWeak, Balance.run(profiles.Weak, 4, seed))
	table.insert(roomGood, Balance.run(profiles.Good, 4, seed))
end

print(
	string.format(
		"Trial One balance simulation (%d s clock, cap %d alive, +%d per extra Bearer)",
		TrialData.Clock.Seconds,
		TrialData.Silt.Cap,
		TrialData.ExtraPerBearer
	)
)
local cautiousSummary = summarize(soloCautious)
local firstSummary = summarize(soloFirst)
local boldSummary = summarize(soloBold)
local carelessSummary = summarize(soloCareless)
local weakSummary = summarize(roomWeak)
local goodSummary = summarize(roomGood)
printSummary("solo cautious", cautiousSummary)
printSummary("solo first-timer", firstSummary)
printSummary("solo bold", boldSummary)
printSummary("solo careless", carelessSummary)
printSummary("four weak", weakSummary)
printSummary("four good", goodSummary)
print(string.format("SOLO_FIRST_TIMER_CLEAR_RATE %.3f (%s)", firstSummary.clearRate, pct(firstSummary.clearRate)))
print(string.format("HEAVY_DODGER_CLEAR_RATE %.3f (%s)", cautiousSummary.clearRate, pct(cautiousSummary.clearRate)))
print(
	string.format(
		"dodge fatigue: chainLimit=%d chainGap=%.2fs fatigueCooldown=%.2fs windedSeconds=%.2fs",
		TrialData.Dodge.ChainLimit,
		TrialData.Dodge.ChainGap,
		TrialData.Dodge.FatigueCooldown,
		TrialData.Dodge.WindedSeconds
	)
)
print(
	string.format(
		"solo skill spread: cautious %s, average %s, bold %s",
		pct(cautiousSummary.clearRate),
		pct(firstSummary.clearRate),
		pct(boldSummary.clearRate)
	)
)

-- Search moments: when a solo first-timer reaches each spot.
local searchTotals: { [string]: number } = {}
local searchCounts: { [string]: number } = {}
for _, room in soloFirst do
	for id, at in room.spotTimes do
		searchTotals[id] = (searchTotals[id] or 0) + at
		searchCounts[id] = (searchCounts[id] or 0) + 1
	end
end
local spotText = {}
local spotsAllFound = true
for _, spot in TrialData.Search.Spots do
	local count = searchCounts[spot.id] or 0
	local avg = if count > 0 then (searchTotals[spot.id] or 0) / count else 0
	table.insert(spotText, string.format("%s %.1fs (%s)", spot.id, avg, pct(count / SOLO_RUNS)))
	if count < SOLO_RUNS then
		spotsAllFound = false
	end
end
print(`solo first-timer search moments: {table.concat(spotText, ", ")}`)

print("")
print(
	string.format(
		"Trial Two balance simulation (fire waves %s studs/s over %s s after %.1f s grace, %d panels x %d studs, door x %d gated on %d groups, cap %d)",
		table.concat(TrialTwoRunRules.FIRE_WAVE_SPEEDS, "/"),
		table.concat(TrialTwoRunRules.FIRE_WAVE_SECONDS, "/"),
		TrialTwoRunRules.FIRE_GRACE_SECONDS,
		TrialTwoRunRules.PANEL_COUNT,
		TrialTwoRunRules.PANEL_LENGTH,
		TrialTwoRunRules.DOOR_X,
		#TrialTwoRunRules.GROUPS,
		TrialTwoRunRules.ALIVE_CAP
	)
)
local t2CautiousSummary = summarize(twoCautious)
local t2FirstSummary = summarize(twoFirst)
local t2BoldSummary = summarize(twoBold)
local t2CarelessSummary = summarize(twoCareless)
printSummary("T2 solo cautious", t2CautiousSummary)
printSummary("T2 solo first-timer", t2FirstSummary)
printSummary("T2 solo bold", t2BoldSummary)
printSummary("T2 solo careless", t2CarelessSummary)
print(
	string.format(
		"TRIAL_TWO_AVERAGE_CLEAR_RATE %.3f (%s) band %.0f-%.0f%% | heavy %s band %.0f-%.0f%%",
		t2FirstSummary.clearRate,
		pct(t2FirstSummary.clearRate),
		TRIAL_TWO_AVERAGE_BAND.min * 100,
		TRIAL_TWO_AVERAGE_BAND.max * 100,
		pct(t2CautiousSummary.clearRate),
		TRIAL_TWO_HEAVY_BAND.min * 100,
		TRIAL_TWO_HEAVY_BAND.max * 100
	)
)

print("")
print(
	string.format(
		"Trial Three balance simulation (waves at %s s, Conductor at %d s, solo %d HP, phase 3 cadence %.1f s)",
		table.concat(TrialThreeRules.WAVE_TIMES, "/"),
		TrialThreeRules.BOSS_AT,
		BossData.healthForSeats(1),
		BossData.Phases[3].cadence
	)
)
local t3CautiousSummary = summarize(threeCautious)
local t3FirstSummary = summarize(threeFirst)
local t3BoldSummary = summarize(threeBold)
local t3CarelessSummary = summarize(threeCareless)
printSummary("T3 solo cautious", t3CautiousSummary)
printSummary("T3 solo first-timer", t3FirstSummary)
printSummary("T3 solo bold", t3BoldSummary)
printSummary("T3 solo careless", t3CarelessSummary)
print(
	string.format(
		"TRIAL_THREE_AVERAGE_CLEAR_RATE %.3f (%s) band %.0f-%.0f%% | heavy %s band %.0f-%.0f%% | bossPhase avg=%.2f lastTrain casts=%.2f clamped=%.2f",
		t3FirstSummary.clearRate,
		pct(t3FirstSummary.clearRate),
		TRIAL_THREE_AVERAGE_BAND.min * 100,
		TRIAL_THREE_AVERAGE_BAND.max * 100,
		pct(t3CautiousSummary.clearRate),
		TRIAL_THREE_HEAVY_BAND.min * 100,
		TRIAL_THREE_HEAVY_BAND.max * 100,
		t3FirstSummary.avgBossPhase,
		t3FirstSummary.avgLastTrainCasts,
		t3FirstSummary.avgLastTrainClamped
	)
)
print(
	string.format(
		"T3 heavy dodger: clear %s | average %s | bold %s | careless %s",
		pct(t3CautiousSummary.clearRate),
		pct(t3FirstSummary.clearRate),
		pct(t3BoldSummary.clearRate),
		pct(t3CarelessSummary.clearRate)
	)
)

-- Model honesty: the model's wave lists follow TrialLogic.waveCount for 1 to 4 Bearers.
local waveListsMatch = true
local function waveTotal(members: number): number
	local total = 0
	for waveIndex = 1, #TrialData.Waves do
		total += #Balance.waveList(waveIndex, members)
	end
	return total
end
for members = 1, TrialData.MaxPlayers do
	for waveIndex = 1, #TrialData.Waves do
		if #Balance.waveList(waveIndex, members) ~= TrialLogic.waveCount(waveIndex, members) then
			waveListsMatch = false
		end
	end
end
-- Real inputs used by the model, printed so the changelog can name each source.
local soloSizes = {}
local waveStarts = {}
local waveGaps = {}
for waveIndex, wave in TrialData.Waves do
	table.insert(soloSizes, tostring(#Balance.waveList(waveIndex, 1)))
	table.insert(waveStarts, tostring(wave.at))
	local prev = if waveIndex > 1 then TrialData.Waves[waveIndex - 1].at else 0
	table.insert(waveGaps, tostring(wave.at - prev))
end
print(
	string.format(
		"model inputs Trial One (real code constants): clock=%ds waves=[%s] at=[%s] gaps=[%s] enemyHP=Silt %d/Loam %d/Moth %d dodge=window %.2fs (%.2f-%.2f)/cooldown %.2fs/step %.1f baton=%d chain=%.1f/%.1f/%.1f flares=%d+bag %d bandages=kiosk %d+seats %d (heal %d)",
		TrialData.Clock.Seconds,
		table.concat(soloSizes, "/"),
		table.concat(waveStarts, "/"),
		table.concat(waveGaps, "/"),
		TrialData.Silt.Health,
		TrialData.TrialOne.Loam.Health,
		TrialData.Moth.Health,
		TrialData.Dodge.IFrameEnd - TrialData.Dodge.IFrameStart,
		TrialData.Dodge.IFrameStart,
		TrialData.Dodge.IFrameEnd,
		TrialData.Dodge.Cooldown,
		TrialData.Dodge.Distance,
		TrialData.Baton.Damage,
		TrialData.Baton.Swings[1].Cooldown,
		TrialData.Baton.Swings[2].Cooldown,
		TrialData.Baton.Swings[3].Cooldown,
		TrialData.Flare.Count,
		TrialData.Search.Spots[4].amount,
		TrialData.Bandage.Max,
		TrialData.Search.Spots[2].amount,
		TrialData.Bandage.Heal
	)
)
print(
	string.format(
		"model inputs Trial Two: fire waves speed=[%s] seconds=[%s] grace=%.1f panelCount=%d panelLen=%d lead=%.1f dropTimes=[%.2f..%.2f] doorGateGroups=%d (groups=%d, 8 Silt+4 Loam) cap=%d doorX=%d enemy stats=Silt %d/%d Loam %d/%d baton=%d dodge=%.2fs",
		table.concat(TrialTwoRunRules.FIRE_WAVE_SPEEDS, "/"),
		table.concat(TrialTwoRunRules.FIRE_WAVE_SECONDS, "/"),
		TrialTwoRunRules.FIRE_GRACE_SECONDS,
		TrialTwoRunRules.PANEL_COUNT,
		TrialTwoRunRules.PANEL_LENGTH,
		TrialTwoRunRules.PANEL_LEAD_SECONDS,
		TrialTwoRunRules.panelDropAt(1),
		TrialTwoRunRules.panelDropAt(TrialTwoRunRules.PANEL_COUNT),
		#TrialTwoRunRules.GROUPS,
		#TrialTwoRunRules.GROUPS,
		TrialTwoRunRules.ALIVE_CAP,
		TrialTwoRunRules.DOOR_X,
		TrialData.Silt.Health,
		TrialData.Silt.Damage,
		TrialData.Loam.Health,
		TrialData.Loam.Damage,
		TrialData.Baton.Damage,
		TrialData.Dodge.Cooldown
	)
)
print(
	string.format(
		"model inputs Trial Three: waves at=[%s] cap=%d bossAt=%d bossHP=%d phaseAt=%.2f/%.2f phase3Cadence=%.2f ColdDrain=%d/s HearthHalf=%d LineCut=%d/%.1fs bossAttackDmg=%d/%d/%d/%d/%d/%d/%d LastTrain=%.1fx windup=%.1fs cost=%d floor=phase3 1HP",
		table.concat(TrialThreeRules.WAVE_TIMES, "/"),
		TrialThreeRules.ALIVE_CAP,
		TrialThreeRules.BOSS_AT,
		BossData.healthForSeats(1),
		BossData.Phase2At,
		BossData.Phase3At,
		BossData.Phases[3].cadence,
		TrialCold.COLD_DRAIN,
		TrialCold.HALF_HEARTH_RADIUS,
		BossData.LineCut.Damage,
		BossData.LineCut.Window,
		BossData.Attacks.read_arc.damage,
		BossData.Attacks.read_line.damage,
		BossData.Attacks.call_arc.damage,
		BossData.Attacks.held_ring.damage,
		BossData.Attacks.frayed_arc.damage,
		BossData.Attacks.last_call.damage,
		BossData.Attacks.departure_ring.damage,
		GiftData.Gifts.lamplighter.ultimate.effect.damageMultiplier,
		GiftData.Gifts.lamplighter.ultimate.effect.windUp,
		GiftData.Gifts.lamplighter.ultimate.cost
	)
)
print(
	"model guesses (not code constants): player pathing and kiting policy, Trial Two holding each group line "
		.. "and avoiding dropped panels and fire, reaction delay to boss tells, manual telegraph evasion, "
		.. "holding the Hearth (no Wick Ring lighting, flares unused in Trial Three), saving Last Train as a "
		.. "phase 3 finisher, no enemy body blocking, no client latency or knockback travel. The Cut Line follows "
		.. "the BossData constants: dodges still come only from the profile's existing dodge policy."
)

check("model wave lists match TrialLogic.waveCount", waveListsMatch)
check("solo room sends 25 enemies and a four Bearer room sends 49", waveTotal(1) == 25 and waveTotal(4) == 49)
check(
	"solo wave sizes are 4/6/7/8 and spawn gaps are 12/17/17/24 in 1:30",
	table.concat(soloSizes, "/") == "4/6/7/8"
		and table.concat(waveStarts, "/") == "12/29/46/70"
		and table.concat(waveGaps, "/") == "12/17/17/24"
		and TrialData.Clock.Seconds == 90
)
check("first-timer finds all four spots in the calm window", spotsAllFound)
check(
	"dodge window and cooldown are modeled from TrialData.Dodge",
	firstSummary.avgDodges > 0 and firstSummary.avgGrazes > 0
)

-- Round 114 BAL-01: the accepted band is 45 to 55 percent solo first-timer clear rate.
check(
	"solo first-timer clear rate is inside the 45-55% band",
	firstSummary.clearRate >= 0.45 and firstSummary.clearRate <= 0.55
)
-- Round 130: the heavy dodger must be inside 78 to 86 percent; the average
-- player stays inside the same 45 to 55 percent band and does not drop below
-- the 54.6% round 116 model.
check(
	"heavy dodger clear rate is inside the 78-86% band",
	cautiousSummary.clearRate >= 0.78 and cautiousSummary.clearRate <= 0.86
)
check("average player clear rate is not worse than the 54.6% baseline", firstSummary.clearRate >= 0.546)
check(
	"heavy dodger still clears at least as often as the average player",
	cautiousSummary.clearRate >= firstSummary.clearRate
)
check("cautious player clears at least as often as bold player", cautiousSummary.clearRate >= boldSummary.clearRate)
check("solo first-timer keeps a little health", firstSummary.avgHealthLeft >= 20 and firstSummary.avgHealthLeft <= 45)
check(
	"careless solo player loses most runs but is not hopeless",
	carelessSummary.clearRate >= 0.01 and carelessSummary.clearRate <= 0.30
)
check(
	"four weak Bearers are not hopeless",
	weakSummary.clearRate >= 0.90 and weakSummary.allStandingRate >= 0.75 and weakSummary.avgHealthLeft >= 25
)
check("four good Bearers still take hits", goodSummary.avgHitsTaken >= 1.0 and goodSummary.avgHealthLeft <= 92)
check("four good Bearers clear reliably", goodSummary.clearRate >= 0.95 and goodSummary.allStandingRate >= 0.85)

-- Round 135: Trial Two exit gate and fire wall ramp. Bands: heavy dodger
-- 78-86% and average 35-50%.
local t2GroupTotal = 0
for _, group in TrialTwoRunRules.GROUPS do
	t2GroupTotal += #group.spawn
end
local t3Kinds: { [string]: number } = {}
local t3WaveTotal = 0
for _, waveDef in TrialData.TrialThree.Waves do
	if waveDef.spawn ~= nil then
		for _, item in waveDef.spawn do
			t3WaveTotal += 1
			t3Kinds[item.kind] = (t3Kinds[item.kind] or 0) + 1
		end
	end
end
check(
	"Trial Two constants: four fire waves 0.7/1.2/2.0/19.0 over 20/10/8 s, 1.5 s grace, 8 panels, 4 groups, 12 enemies",
	table.concat(TrialTwoRunRules.FIRE_WAVE_SPEEDS, "/") == "0.7/1.2/2/19"
		and table.concat(TrialTwoRunRules.FIRE_WAVE_SECONDS, "/") == "20/10/8"
		and TrialTwoRunRules.FIRE_WAVE_SPEEDS[4] >= 18
		and TrialTwoRunRules.FIRE_WAVE_SPEEDS[4] <= 20
		and TrialTwoRunRules.FIRE_GRACE_SECONDS == 1.5
		and TrialTwoRunRules.PANEL_COUNT == 8
		and #TrialTwoRunRules.GROUPS == 4
		and t2GroupTotal == 12
)
check(
	"Trial Two exit door opens only when all 4 groups are clear",
	not TrialTwoRunRules.doorOpen(0)
		and not TrialTwoRunRules.doorOpen(3)
		and TrialTwoRunRules.doorOpen(4)
		and TrialTwoRunRules.doorGroupsLeft(0) == 4
		and TrialTwoRunRules.doorGroupsLeft(2) == 2
		and TrialTwoRunRules.doorGroupsLeft(4) == 0
)
check(
	"Trial Two heavy dodger clear rate is inside the 78-86% band",
	t2CautiousSummary.clearRate >= TRIAL_TWO_HEAVY_BAND.min and t2CautiousSummary.clearRate <= TRIAL_TWO_HEAVY_BAND.max
)
check(
	"Trial Two average clear rate is inside the 35-50% band",
	t2FirstSummary.clearRate >= TRIAL_TWO_AVERAGE_BAND.min and t2FirstSummary.clearRate <= TRIAL_TWO_AVERAGE_BAND.max
)
check("Trial Two is harder than Trial One for the average player", t2FirstSummary.clearRate < firstSummary.clearRate)

check(
	"Trial Three solo waves stay 21 enemies (9 Silt, 6 Soot, 6 Loam) at 20/95/170/235",
	t3WaveTotal == 21
		and t3Kinds.Silt == 9
		and t3Kinds.Soot == 6
		and t3Kinds.Loam == 6
		and table.concat(TrialThreeRules.WAVE_TIMES, "/") == "20/95/170/235"
)
check(
	"Trial Three trial 3 cadence tune is 0.3 s and Trial One timer stays 90 s",
	BossData.Phases[3].cadence == 0.3 and TrialData.Clock.Seconds == 90
)
check(
	"Trial Three heavy dodger clear rate is inside the 78-88% band",
	t3CautiousSummary.clearRate >= TRIAL_THREE_HEAVY_BAND.min
		and t3CautiousSummary.clearRate <= TRIAL_THREE_HEAVY_BAND.max
)
check(
	"Trial Three average clear rate is inside the 25-35% band",
	t3FirstSummary.clearRate >= TRIAL_THREE_AVERAGE_BAND.min
		and t3FirstSummary.clearRate <= TRIAL_THREE_AVERAGE_BAND.max
)
check(
	"Trial Three Cut Line constants: phase 2+, 3.0 s window, 38 base damage, 0.35 s gold cut flash",
	BossData.LineCut.PhaseFrom == 2
		and BossData.LineCut.Window == 3.0
		and BossData.LineCut.Damage == 38
		and BossData.lineCutDamage(1) == 38
		and BossData.LineCut.CutFlashSeconds == 0.35
		and BossData.lineCutActive(1) == false
		and BossData.lineCutActive(2) == true
)
check(
	"Trial Three is the hardest average band: 25-35 <= 35-50 <= 45-55",
	TRIAL_THREE_AVERAGE_BAND.max <= TRIAL_TWO_AVERAGE_BAND.min
		and TRIAL_TWO_AVERAGE_BAND.max <= 0.55
		and TRIAL_THREE_AVERAGE_BAND.max < 0.45
		and t3FirstSummary.clearRate < t2FirstSummary.clearRate
		and t3FirstSummary.clearRate < firstSummary.clearRate
)
check(
	"Trial Three average clears after a few tries and bold/careless sit below it",
	t3FirstSummary.clearRate >= 0.20
		and t3BoldSummary.clearRate < t3FirstSummary.clearRate
		and t3CarelessSummary.clearRate < t3FirstSummary.clearRate
)
check(
	"Trial Three model exercises the three Conductor phases and Last Train",
	t3CautiousSummary.avgBossPhase > 2.5
		and t3FirstSummary.avgBossPhase > 1.0
		and t3FirstSummary.avgLastTrainCasts > 0.1
		and t3FirstSummary.avgLastTrainClamped > 0.05
)
local lastTrainWeaponBase = TrialLogic.weaponDamage(false, false)
local lastTrainPhase3Damage = BossData.lastTrainDamage(lastTrainWeaponBase, 3)
check(
	"Last Train phase 3 damage is 60 and the 1 HP clamp stops a kill",
	lastTrainPhase3Damage == 60 and BossData.lastTrainHp(40, 600, 3, lastTrainPhase3Damage) == 1
)
check(
	"Last Train phase 1 and 2 floors stop it crossing a phase",
	BossData.lastTrainHp(405, 600, 1, 40) == 401 and BossData.lastTrainHp(205, 600, 2, 40) == 201
)
check(
	"payouts and gift numbers are untouched",
	TrialData.TrialTwo.Purse == 200
		and TrialData.TrialThree.Purse == 280
		and TrialData.TrialOne.Purse == 120
		and GiftData.Gifts.lamplighter.ultimate.effect.damageMultiplier == 4
		and GiftData.Gifts.lamplighter.ultimate.cost == 100
)

print("")
print("")
print("Round 136 Trial Three before/after table (1,000 seeded solo runs per profile):")
print(
	string.format(
		"Trial Three before/after: cautious (heavy) 99.4%% -> %s | first-timer (average) 30.2%% -> %s | bold 6.0%% -> %s | careless 3.7%% -> %s",
		pct(t3CautiousSummary.clearRate),
		pct(t3FirstSummary.clearRate),
		pct(t3BoldSummary.clearRate),
		pct(t3CarelessSummary.clearRate)
	)
)
print(
	"Trial One and Two unchanged this round: Trial One cautious "
		.. pct(cautiousSummary.clearRate)
		.. ", average "
		.. pct(firstSummary.clearRate)
		.. "; Trial Two heavy "
		.. pct(t2CautiousSummary.clearRate)
		.. ", average "
		.. pct(t2FirstSummary.clearRate)
)

print("")
if failures > 0 then
	print(`balance spec: {failures} check(s) failed`)
	process.exit(1)
end
print("balance spec: all checks passed")
