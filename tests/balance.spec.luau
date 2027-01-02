--!strict
--[[
	Balance simulation for Trial One: "Next Stop".
	Runs outside Roblox with Lune:
		lune run tests/balance.spec.luau

	It drives the real numbers in TrialData/TrialLogic through the headless model
	in tests/trial/balance_model.luau and prints the clear rate spread for
	cautious, average (first-timer) and bold solo players, a careless solo
	player, and four weak and four good Bearers. The spec fails when the solo
	first-timer clear rate leaves the 45-55% band, when a careless run always
	survives, or when a four player room is hopeless or has no pressure.

	Round 114 BAL-01 bands:
	  solo first-timer  clear 45-55% (enforced), mean health left on clears 20-45
	  solo careless     clear 1-30% (must lose almost every run; not impossible)
	  four weak         room clear >= 90%, all four standing >= 75%, health >= 25
	  four good         room clear >= 95%, all standing >= 85%, and real pressure:
	                    at least 1.0 hits per Bearer and mean health left <= 92

	Round 130 dodge fatigue bands (enforced):
	  heavy dodger (solo cautious)   clear 78-86%
	  average player (solo first-timer) clear 45-55% (Trial One first-timer band)
	  The seeded balance model covers Trial One only; Trials Two and Three share
	  the same TrialData.Dodge / TrialLogic fatigue rule and are checked by the
	  round 130 spec, not by a survival model.
--]]

local process = require("@lune/process")

local Balance = require("./trial/balance_model")
local TrialData = require("../src/shared/TrialData")
local TrialLogic = require("../src/shared/TrialLogic")

local SOLO_RUNS = 1000
local ROOM_RUNS = 400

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

-- Every Balance.run result is a room: a solo run is a room with one Bearer.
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
local roomWeak: { any } = {}
local roomGood: { any } = {}

for seed = 1, SOLO_RUNS do
	table.insert(soloCautious, Balance.run(profiles.Cautious, 1, seed))
	table.insert(soloFirst, Balance.run(profiles.FirstTimer, 1, seed))
	table.insert(soloBold, Balance.run(profiles.Bold, 1, seed))
	table.insert(soloCareless, Balance.run(profiles.Careless, 1, seed))
end
for seed = 1, ROOM_RUNS do
	table.insert(roomWeak, Balance.run(profiles.Weak, 4, seed))
	table.insert(roomGood, Balance.run(profiles.Good, 4, seed))
end

print(
	`Trial One balance simulation (${TrialData.Clock.Seconds} s clock, cap ${TrialData.Silt.Cap} alive, +${TrialData.ExtraPerBearer} per extra Bearer)`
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
		"model inputs: clock=%ds waves=[%s] at=[%s] gaps=[%s] enemyHP=Silt %d/Loam %d/Moth %d dodge=window %.2fs (%.2f-%.2f)/cooldown %.2fs/step %.1f baton=%d chain=%.1f/%.1f/%.1f flares=%d+bag %d bandages=kiosk %d+seats %d (heal %d)",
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

print("")
if failures > 0 then
	print(`balance spec: {failures} check(s) failed`)
	process.exit(1)
end
print("balance spec: all checks passed")
