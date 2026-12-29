--!strict
--[[
	Balance simulation for Trial One: "Next Stop".
	Runs outside Roblox with Lune:
		lune run tests/balance.spec.luau

	It drives the real numbers in TrialData/TrialLogic through the headless model
	in tests/trial/balance_model.luau and prints the spread for a solo
	first-timer, a careless solo player, and four weak and four good Bearers.
	The spec fails when the solo clear rate leaves its band, when a careless run
	always survives, or when a four player room is hopeless or has no pressure.

	Bands (round 7: same 1:30 clock and 8 alive cap, waves start earlier and
	bring more Silt and Loam, +2 enemies per extra Bearer):
	  solo first-timer  clear 48-68%, mean health left on clears 20-45
	  solo careless     clear 1-30% (must lose almost every run; not impossible)
	  four weak         room clear >= 90%, all four standing >= 75%, health >= 25
	  four good         room clear >= 95%, all standing >= 85%, and real pressure:
	                    at least 1.0 hits per Bearer and mean health left <= 92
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
				.. "hits=%.2f (cleared %.2f) flares=%.2f bandages=%.2f searches=%.2f",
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

local soloFirst: { any } = {}
local soloCareless: { any } = {}
local roomWeak: { any } = {}
local roomGood: { any } = {}

for seed = 1, SOLO_RUNS do
	table.insert(soloFirst, Balance.run(profiles.FirstTimer, 1, seed))
	table.insert(soloCareless, Balance.run(profiles.Careless, 1, seed))
end
for seed = 1, ROOM_RUNS do
	table.insert(roomWeak, Balance.run(profiles.Weak, 4, seed))
	table.insert(roomGood, Balance.run(profiles.Good, 4, seed))
end

print(
	`Trial One balance simulation (${TrialData.Clock.Seconds} s clock, cap ${TrialData.Silt.Cap} alive, +${TrialData.ExtraPerBearer} per extra Bearer)`
)
local firstSummary = summarize(soloFirst)
local carelessSummary = summarize(soloCareless)
local weakSummary = summarize(roomWeak)
local goodSummary = summarize(roomGood)
printSummary("solo first-timer", firstSummary)
printSummary("solo careless", carelessSummary)
printSummary("four weak", weakSummary)
printSummary("four good", goodSummary)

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
check("model wave lists match TrialLogic.waveCount", waveListsMatch)
check("solo room sends 25 enemies and a four Bearer room sends 49", waveTotal(1) == 25 and waveTotal(4) == 49)
check("first-timer finds all four spots in the calm window", spotsAllFound)

-- Balance bands (see the header). These fail when the game drifts.
check("solo first-timer clears about half the time", firstSummary.clearRate >= 0.48 and firstSummary.clearRate <= 0.68)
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
