--!strict
--[[
	Progress.luau
	The saved checkpoint of one player. Plain data and pure functions, so Lune can
	test every rule without Roblox.

	Schema version 7 is the one save shape:
	  version, marks, clear count, trials keyed by trial id, gifts, records, pages,
	  stats = { health, speed, recovery } levels 0..5, patronPick ("none",
	  "lamplighter", "tallyman" or "moth"), plus the flat fields the game still reads.
	Each trial entry is { clears, best, patron }.
	Unknown fields are copied through sanitize and migration so a future build can
	add data without an older build dropping it.

	Autosave beats (fixed places, never on every tick):
	  AfterCutscene  right after the opening cutscene ends -> Trial One starts
	  Wave1..Wave3   after each wave of Trial One
	  TrialClear     after Trial One clears, unlocks Chapter 2
	  TrialTwoClear  after Trial Two clears, keeps Trial Two records
	  HubEnter       on entering the Pier Nine hub
	  HubTick        every 60 seconds while in the hub (refreshes savedAt only)
--]]

local TextData = if script ~= nil then require(script.Parent:WaitForChild("TextData")) else require("./TextData")
local TrialData = if script ~= nil then require(script.Parent:WaitForChild("TrialData")) else require("./TrialData")
local Stats = if script ~= nil then require(script.Parent:WaitForChild("Stats")) else require("./Stats")
local P = TextData.Progress

export type KioskData = {
	-- Bandages owned from the kiosk (0 or 1).
	bandage: number,
	-- Whether the Iron Baton kiosk upgrade is owned.
	ironBaton: boolean,
	-- Whether the Brass Flare kiosk upgrade is owned.
	signalFlare: boolean,
}

export type TrialRecord = {
	-- Number of clears for this trial id.
	clears: number,
	-- Best clear time in seconds for this trial (0 = none yet).
	best: number,
	-- Patron chosen on this trial ("" = none chosen, "none" = declined, or an id).
	patron: string,
}

export type StatsData = {
	-- Hub stat levels 0..5 bought with Marks.
	health: number,
	speed: number,
	recovery: number,
}

export type RecordsData = {
	-- How many times a Patron Mark carried the player back after a fall.
	patronCarried: number,
	-- Last platform result: "", "clear" or "fail".
	lastResult: string,
}

export type SaveData = {
	-- Schema version of this save, always 7 after sanitize.
	version: number,
	-- Story chapter the player is on (1 or 2).
	chapter: number,
	-- Last saved checkpoint id ("" when nothing is saved yet).
	checkpoint: string,
	-- Marks in the purse (cap 999: three digits on the HUD and existing balances).
	marks: number,
	-- Current health, kept for future saves that leave mid-run.
	health: number,
	-- Gifts owned by the player, as a unique list of gift names.
	gifts: { string },
	-- Chapters unlocked, sorted unique ids (always includes 1).
	unlockedChapters: { number },
	-- Unix time of the last save write.
	savedAt: number,
	-- Trial One Patron choice ("" none yet, "none" declined, or a Patron id).
	patron: string,
	-- Kiosk goods owned between runs.
	kiosk: KioskData,
	-- Whether the one-time Trial One starting purse was granted.
	purseGranted: boolean,
	-- Trial One best clear time in seconds (0 = none), mirrored from trials.
	bestClearSeconds: number,
	-- Trial One clear count (0 = not cleared), mirrored from trials.
	clearCount: number,
	-- Whether a Patron Mark is held on the player right now.
	patronMarkHeld: boolean,
	-- Whether Trial One has been cleared (gates Trial Two).
	trialOneCleared: boolean,
	-- Trial Two best clear time in seconds (0 = none), mirrored from trials.
	trialTwoBestSeconds: number,
	-- Trial Two clear count, mirrored from trials.
	trialTwoClearCount: number,
	-- Whether the one-time Trial Two starting purse was granted.
	trialTwoPurseGranted: boolean,
	-- Trial Two Patron pledge ("" none yet, "none" declined, or a Patron id).
	trialTwoPatron: string,
	-- Trial Three best clear time in seconds (0 = none), mirrored from trials.
	trialThreeBestSeconds: number,
	-- Trial Three clear count, mirrored from trials.
	trialThreeClearCount: number,
	-- How many times a Patron Mark carried the player back, mirrored in records.
	patronCarried: number,
	-- Last platform result: "", "clear" or "fail", mirrored in records.
	lastResult: string,
	-- Whether a free carry from the fourth clear is waiting to be used.
	freeCarry: boolean,
	-- Per-trial records keyed by trial id: "trial-one", "trial-two", "trial-three".
	trials: { [string]: TrialRecord },
	-- Global records shared by the platform and hub board.
	records: RecordsData,
	-- Story pages collected, keyed by page id (empty until pages ship).
	pages: { [string]: boolean },
	-- Round 121 ST-01: hub stat levels 0..5.
	stats: StatsData,
	-- Round 122 GFT-01: hub Patron pick ("none" or a Patron id). Free to change
	-- in the hub, never inside a trial.
	patronPick: string,
}

export type BeatDef = {
	checkpoint: string,
	chapter: number,
	label: string,
	unlock: number?,
}

local Progress = {}

Progress.Version = 7
Progress.TrialIds = { "trial-one", "trial-two", "trial-three" }
Progress.PatronPickIds = { "none", "lamplighter", "tallyman", "moth" }
Progress.MaxChapter = 2
-- Cap stays 999: the HUD, hub board and old saves are built around three digits.
Progress.MaxMarks = 999
Progress.MaxBestSeconds = 86400
Progress.MaxClearCount = 1000000000
Progress.MaxHealth = 100
Progress.MinHealth = 0
Progress.MaxGifts = 8
Progress.MaxGiftLength = 40
Progress.MaxPages = 200
Progress.MaxBandages = 1
Progress.PatronIds = { "none", "lamplighter", "tallyman", "moth" }

local KNOWN_SAVE_KEYS: { [string]: boolean } = {
	version = true,
	chapter = true,
	checkpoint = true,
	marks = true,
	health = true,
	gifts = true,
	unlockedChapters = true,
	savedAt = true,
	patron = true,
	kiosk = true,
	purseGranted = true,
	bestClearSeconds = true,
	clearCount = true,
	patronMarkHeld = true,
	trialOneCleared = true,
	trialTwoBestSeconds = true,
	trialTwoClearCount = true,
	trialTwoPurseGranted = true,
	trialTwoPatron = true,
	trialThreeBestSeconds = true,
	trialThreeClearCount = true,
	patronCarried = true,
	lastResult = true,
	freeCarry = true,
	trials = true,
	records = true,
	pages = true,
	stats = true,
	patronPick = true,
	-- Legacy alias keys accepted from old saves and the old dev readout.
	trialOne = true,
	t2clears = true,
	t2best = true,
	signal = true,
}
local KNOWN_TRIAL_KEYS: { [string]: boolean } = { clears = true, best = true, patron = true }
local KNOWN_RECORD_KEYS: { [string]: boolean } = { patronCarried = true, lastResult = true }

local function deepCopy(value: any): any
	if typeof(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, item in value do
		copy[key] = deepCopy(item)
	end
	return copy
end

local function copyUnknown(from: { [any]: any }, to: { [any]: any }, known: { [string]: boolean })
	for key, value in from do
		if typeof(key) ~= "string" or not known[key] then
			to[key] = deepCopy(value)
		end
	end
end

Progress.Chapters = {
	{ id = 1, name = P.Chapter1, station = P.Station1 },
	{ id = 2, name = P.Chapter2, station = P.Station2 },
}

local chapterNames: { [number]: string } = {}
for _, chapter in Progress.Chapters do
	chapterNames[chapter.id] = chapter.name
end

-- Every fixed autosave beat. `HubTick` is handled by touchSavedAt, not here.
Progress.Beats = {
	AfterCutscene = { checkpoint = "chapter1.start", chapter = 1, label = P.BeatAfterCutscene },
	Wave1 = { checkpoint = "chapter1.wave1", chapter = 1, label = P.BeatWave1 },
	Wave2 = { checkpoint = "chapter1.wave2", chapter = 1, label = P.BeatWave2 },
	Wave3 = { checkpoint = "chapter1.wave3", chapter = 1, label = P.BeatWave3 },
	TrialClear = { checkpoint = "chapter1.clear", chapter = 1, label = P.BeatTrialClear, unlock = 2 },
	TrialTwoClear = { checkpoint = "chapter2.clear", chapter = 2, label = P.BeatTrialTwoClear },
	HubEnter = { checkpoint = "chapter2.hub", chapter = 2, label = P.BeatHubEnter, unlock = 2 },
} :: { [string]: BeatDef }

local beatOrder: { string } = { "AfterCutscene", "Wave1", "Wave2", "Wave3", "TrialClear", "TrialTwoClear", "HubEnter" }

local checkpointLabels: { [string]: string } = {}
for _, name in beatOrder do
	local def = Progress.Beats[name]
	checkpointLabels[def.checkpoint] = def.label
end

local function emptyTrial(): TrialRecord
	return { clears = 0, best = 0, patron = "" }
end

-- The starting save. `checkpoint = ""` means nothing has been saved yet.
function Progress.empty(): SaveData
	return {
		version = Progress.Version,
		chapter = 1,
		checkpoint = "",
		marks = 0,
		health = Progress.MaxHealth,
		gifts = {},
		unlockedChapters = { 1 },
		savedAt = 0,
		patron = "",
		kiosk = { bandage = 0, ironBaton = false, signalFlare = false },
		purseGranted = false,
		bestClearSeconds = 0,
		clearCount = 0,
		patronMarkHeld = false,
		trialOneCleared = false,
		trialTwoBestSeconds = 0,
		trialTwoClearCount = 0,
		trialTwoPurseGranted = false,
		trialTwoPatron = "",
		trialThreeBestSeconds = 0,
		trialThreeClearCount = 0,
		patronCarried = 0,
		lastResult = "",
		freeCarry = false,
		trials = {
			["trial-one"] = emptyTrial(),
			["trial-two"] = emptyTrial(),
			["trial-three"] = emptyTrial(),
		},
		records = { patronCarried = 0, lastResult = "" },
		pages = {},
		stats = Stats.empty(),
		patronPick = "none",
	}
end

-- A save with real progress in it. An empty save must never overwrite this.
function Progress.isMeaningful(save: SaveData?): boolean
	return save ~= nil and typeof(save) == "table" and save.checkpoint ~= ""
end

function Progress.chapterName(id: number): string
	return chapterNames[id] or P.UnknownChapter
end

function Progress.checkpointLabel(id: string): string
	if id == "" then
		return P.NotStarted
	end
	return checkpointLabels[id] or P.SavedStop
end

function Progress.isBeat(name: string): boolean
	return Progress.Beats[name] ~= nil or name == "HubTick"
end

local function clampInt(value: unknown, min: number, max: number, fallback: number): number
	if typeof(value) ~= "number" or not math.isfinite(value) then
		return fallback
	end
	return math.clamp(math.floor(value), min, max)
end

local function cleanBest(value: unknown, clockSeconds: number): number
	if typeof(value) ~= "number" or not math.isfinite(value) then
		return 0
	end
	local best = math.clamp(value, 0, Progress.MaxBestSeconds)
	if best > clockSeconds then
		return 0
	end
	return best
end

local function cleanPatron(value: unknown): string
	if typeof(value) == "string" then
		for _, id in Progress.PatronIds do
			if value == id then
				return id
			end
		end
	end
	return ""
end

-- Hub Patron pick: always one of the approved ids, "none" by default.
local function cleanPatronPick(value: unknown): string
	if typeof(value) == "string" then
		for _, id in Progress.PatronPickIds do
			if value == id then
				return id
			end
		end
	end
	return "none"
end

local function mergeBest(a: number, b: number): number
	if a <= 0 then
		return b
	end
	if b <= 0 then
		return a
	end
	return math.min(a, b)
end

local function boolish(value: unknown): boolean
	return value == true or (typeof(value) == "number" and value > 0)
end

-- Keep the flat fields the game reads today in step with the v5 tables.
local function syncDerived(out: SaveData): SaveData
	out.version = Progress.Version
	local one = out.trials["trial-one"]
	if one == nil then
		one = emptyTrial()
		out.trials["trial-one"] = one
	end
	local two = out.trials["trial-two"]
	if two == nil then
		two = emptyTrial()
		out.trials["trial-two"] = two
	end
	local three = out.trials["trial-three"]
	if three == nil then
		three = emptyTrial()
		out.trials["trial-three"] = three
	end
	one.clears = out.clearCount
	one.best = out.bestClearSeconds
	one.patron = out.patron
	two.clears = out.trialTwoClearCount
	two.best = out.trialTwoBestSeconds
	two.patron = out.trialTwoPatron
	three.clears = out.trialThreeClearCount
	three.best = out.trialThreeBestSeconds
	out.records.patronCarried = out.patronCarried
	out.records.lastResult = out.lastResult
	out.patronMarkHeld = (out.patron ~= "" and out.patron ~= "none")
		or (out.trialTwoPatron ~= "" and out.trialTwoPatron ~= "none")
		or (one.patron ~= "" and one.patron ~= "none")
		or (two.patron ~= "" and two.patron ~= "none")
	return out
end

-- Turn any loaded or received table into a complete, valid v5 save.
function Progress.sanitize(input: unknown): SaveData
	local out = Progress.empty()
	if typeof(input) ~= "table" then
		return out
	end
	local source = input :: { [any]: any }
	out.chapter = clampInt(source.chapter, 1, Progress.MaxChapter, 1)
	local checkpoint = source.checkpoint
	if typeof(checkpoint) == "string" and checkpointLabels[checkpoint] ~= nil then
		out.checkpoint = checkpoint
	end
	out.marks = clampInt(source.marks, 0, Progress.MaxMarks, 0)
	out.health = clampInt(source.health, Progress.MinHealth, Progress.MaxHealth, Progress.MaxHealth)
	out.savedAt = clampInt(source.savedAt, 0, 9000000000, 0)

	local seenGifts: { [string]: boolean } = {}
	local gifts: { string } = {}
	if typeof(source.gifts) == "table" then
		for key, gift in source.gifts :: { [any]: any } do
			local name: string? = nil
			if typeof(gift) == "string" then
				name = gift
			elseif typeof(key) == "string" and gift == true then
				name = key
			end
			if name ~= nil and #name > 0 and #name <= Progress.MaxGiftLength and not seenGifts[name] then
				if #gifts >= Progress.MaxGifts then
					break
				end
				seenGifts[name] = true
				table.insert(gifts, name)
			end
		end
	end
	out.gifts = gifts

	local seenChapters: { [number]: boolean } = { [1] = true }
	local unlocked: { number } = { 1 }
	if typeof(source.unlockedChapters) == "table" then
		for _, raw in source.unlockedChapters :: { any } do
			if typeof(raw) == "number" and math.isfinite(raw) then
				local id = math.floor(raw)
				if id >= 1 and id <= Progress.MaxChapter and not seenChapters[id] then
					seenChapters[id] = true
					table.insert(unlocked, id)
				end
			end
		end
	end
	table.sort(unlocked)
	out.unlockedChapters = unlocked

	-- Trials map: read any existing entries first, then overlay old flat fields.
	local rawTrials = if typeof(source.trials) == "table" then source.trials :: { [any]: any } else {}
	for _, id in Progress.TrialIds do
		local rawTrial = rawTrials[id]
		if typeof(rawTrial) == "table" then
			local entry = rawTrial :: { [any]: any }
			local clock = if id == "trial-one"
				then TrialData.Clock.Seconds
				elseif id == "trial-two" then TrialData.TrialTwo.Clock.Seconds
				else TrialData.TrialThree.Clock.Seconds
			local clean: TrialRecord = {
				clears = clampInt(entry.clears, 0, Progress.MaxClearCount, 0),
				best = cleanBest(entry.best, clock),
				patron = cleanPatron(entry.patron),
			}
			local target = clean :: { [any]: any }
			copyUnknown(entry, target, KNOWN_TRIAL_KEYS)
			out.trials[id] = clean
		end
	end

	-- Legacy flat fields and shorthand aliases still load without loss.
	local oldSignal = source.signal
	if typeof(source.kiosk) == "table" then
		local kiosk = source.kiosk :: { [any]: any }
		out.kiosk.bandage = clampInt(kiosk.bandage, 0, Progress.MaxBandages, 0)
		out.kiosk.ironBaton = kiosk.ironBaton == true
		out.kiosk.signalFlare = kiosk.signalFlare == true
	end
	if out.kiosk.signalFlare ~= true and oldSignal == true then
		out.kiosk.signalFlare = true
	end
	out.purseGranted = source.purseGranted == true

	local legacyClearCount = clampInt(source.clearCount, 0, Progress.MaxClearCount, 0)
	local legacyBest = cleanBest(source.bestClearSeconds, TrialData.Clock.Seconds)
	local legacy2Best = cleanBest(source.trialTwoBestSeconds, TrialData.TrialTwo.Clock.Seconds)
	legacy2Best = mergeBest(legacy2Best, cleanBest(source.t2best, TrialData.TrialTwo.Clock.Seconds))
	local legacy2Clears = clampInt(source.trialTwoClearCount, 0, Progress.MaxClearCount, 0)
	if typeof(source.t2clears) == "number" and math.isfinite(source.t2clears) then
		legacy2Clears = math.max(legacy2Clears, clampInt(source.t2clears, 0, Progress.MaxClearCount, 0))
	end
	local legacy3Best = cleanBest(source.trialThreeBestSeconds, TrialData.TrialThree.Clock.Seconds)
	local legacy3Clears = clampInt(source.trialThreeClearCount, 0, Progress.MaxClearCount, 0)

	local one = out.trials["trial-one"]
	one.clears = math.max(one.clears, legacyClearCount)
	one.best = mergeBest(one.best, legacyBest)
	out.patron = if cleanPatron(source.patron) ~= "" then cleanPatron(source.patron) else one.patron
	if out.patron ~= "" then
		one.patron = out.patron
	end

	local two = out.trials["trial-two"]
	two.clears = math.max(two.clears, legacy2Clears)
	two.best = mergeBest(two.best, legacy2Best)
	out.trialTwoPatron = if cleanPatron(source.trialTwoPatron) ~= ""
		then cleanPatron(source.trialTwoPatron)
		else two.patron
	if out.trialTwoPatron ~= "" then
		two.patron = out.trialTwoPatron
	end
	out.trialTwoPurseGranted = source.trialTwoPurseGranted == true

	local three = out.trials["trial-three"]
	three.clears = math.max(three.clears, legacy3Clears)
	three.best = mergeBest(three.best, legacy3Best)

	out.bestClearSeconds = one.best
	out.clearCount = one.clears
	out.trialTwoBestSeconds = two.best
	out.trialTwoClearCount = two.clears
	out.trialThreeBestSeconds = three.best
	out.trialThreeClearCount = three.clears

	-- Legacy saves that already cleared Trial One keep their unlock.
	local legacyCleared = out.checkpoint == "chapter1.clear" or table.find(out.unlockedChapters, 2) ~= nil
	local explicitCleared = source.trialOneCleared
	if explicitCleared == nil then
		explicitCleared = source.trialOne
	end
	if typeof(explicitCleared) == "boolean" then
		out.trialOneCleared = explicitCleared
	else
		out.trialOneCleared = legacyCleared or out.clearCount > 0 or boolish(explicitCleared)
	end

	-- Records table with the old flat fields as mirrors.
	local rawRecords: { [any]: any } = {}
	if typeof(source.records) == "table" then
		rawRecords = source.records :: { [any]: any }
	end
	local recordCarried = clampInt(
		if source.patronCarried ~= nil then source.patronCarried else rawRecords.patronCarried,
		0,
		Progress.MaxClearCount,
		0
	)
	local lastResult = if source.lastResult ~= nil then source.lastResult else rawRecords.lastResult
	if lastResult ~= "clear" and lastResult ~= "fail" then
		lastResult = ""
	end
	out.lastResult = if lastResult == "clear" or lastResult == "fail" then lastResult else ""
	out.patronCarried = recordCarried
	local recordsExtra = out.records :: { [any]: any }
	copyUnknown(rawRecords, recordsExtra, KNOWN_RECORD_KEYS)
	out.records.patronCarried = out.patronCarried
	out.records.lastResult = out.lastResult

	out.freeCarry = source.freeCarry == true

	-- Pages collected, keyed by page id.
	if typeof(source.pages) == "table" then
		local count = 0
		for key, value in source.pages :: { [any]: any } do
			if typeof(key) == "string" and #key > 0 and #key <= 64 and value == true then
				if count >= Progress.MaxPages then
					break
				end
				out.pages[key] = true
				count += 1
			end
		end
	end

	-- Hub stat levels 0..5 (v6). Unknown keys inside stats ride along too.
	out.stats = Stats.sanitize(source.stats)

	-- Hub Patron pick (v7). Missing or unknown values fall back to "none".
	out.patronPick = cleanPatronPick(source.patronPick)

	-- Unknown top-level fields ride along unchanged.
	local outAny = out :: { [any]: any }
	copyUnknown(source, outAny, KNOWN_SAVE_KEYS)

	return syncDerived(out)
end

-- Round 121 ST-01: buy one stat step. The server calls this with the line the
-- client asked for; level, cost, Marks and the new save are all checked here.
-- Returns (newSave, reason). reason is "" on success, "marks" when short,
-- "max" at level 5, or "line" for an unknown line.
function Progress.buyStat(save: SaveData, line: unknown, now: number): (SaveData?, string)
	local out = Progress.sanitize(save)
	if not Stats.isLine(line) then
		return nil, "line"
	end
	local name = line :: string
	local level = out.stats[name]
	local cost = Stats.cost(level)
	if cost == nil then
		return nil, "max"
	end
	if out.marks < cost then
		return nil, "marks"
	end
	out.marks = out.marks - cost
	out.stats[name] = level + 1
	out.savedAt = math.max(0, math.floor(now))
	return syncDerived(out), ""
end

-- Round 122 GFT-01: choose or clear the hub Patron pick. Free: Marks, clears,
-- stats and unknown fields stay as they are. Only approved Patron ids are
-- accepted, plus "none" for no pick.
function Progress.choosePatron(save: SaveData, pick: unknown, now: number): (SaveData?, string)
	local out = Progress.sanitize(save)
	if typeof(pick) ~= "string" then
		return nil, "patron"
	end
	local valid = false
	for _, id in Progress.PatronPickIds do
		if pick == id then
			valid = true
			break
		end
	end
	if not valid then
		return nil, "patron"
	end
	out.patronPick = pick
	out.savedAt = math.max(0, math.floor(now))
	return syncDerived(out), ""
end

-- Trial Two opens only after Trial One is cleared.
function Progress.isTrialTwoUnlocked(save: SaveData?): boolean
	if save == nil then
		return false
	end
	return Progress.sanitize(save).trialOneCleared == true
end

-- Round 103: Trial Three opens only after both earlier lines are cleared.
function Progress.isTrialThreeUnlocked(save: SaveData?): boolean
	if save == nil then
		return false
	end
	local clean = Progress.sanitize(save)
	return clean.trialOneCleared == true and clean.trialTwoClearCount > 0
end

-- Record one cleared trial: add reward up to the purse cap, count the clear,
-- keep only a faster time, and write the TrialClear checkpoint. Pure and immediate,
-- so a later save failure can never hold back the result card.
function Progress.recordClear(save: SaveData, elapsedSeconds: number, reward: number, now: number): SaveData
	local out = Progress.sanitize(save)
	local cleanReward = if typeof(reward) == "number" and math.isfinite(reward)
		then math.max(0, math.floor(reward))
		else 0
	out.marks = clampInt(out.marks + cleanReward, 0, Progress.MaxMarks, 0)
	out.clearCount = clampInt(out.clearCount + 1, 0, Progress.MaxClearCount, 0)
	if typeof(elapsedSeconds) == "number" and math.isfinite(elapsedSeconds) and elapsedSeconds > 0 then
		-- The clock is the best possible time: a clear can never be slower than it.
		local cleanTime = math.min(elapsedSeconds, TrialData.Clock.Seconds, Progress.MaxBestSeconds)
		if out.bestClearSeconds <= 0 or cleanTime < out.bestClearSeconds then
			out.bestClearSeconds = cleanTime
		end
	end
	out.checkpoint = "chapter1.clear"
	out.chapter = 1
	out.trialOneCleared = true
	out.lastResult = "clear"
	out.savedAt = math.max(0, math.floor(now))
	if not table.find(out.unlockedChapters, 2) then
		table.insert(out.unlockedChapters, 2)
		table.sort(out.unlockedChapters)
	end
	return syncDerived(out)
end

-- Record one cleared Trial Two: add reward up to the purse cap, count the clear,
-- keep only a faster Trial Two time, and keep all Trial One records and goods.
function Progress.recordTrialTwoClear(save: SaveData, elapsedSeconds: number, reward: number, now: number): SaveData
	local out = Progress.sanitize(save)
	local cleanReward = if typeof(reward) == "number" and math.isfinite(reward)
		then math.max(0, math.floor(reward))
		else 0
	out.marks = clampInt(out.marks + cleanReward, 0, Progress.MaxMarks, 0)
	out.trialTwoClearCount = clampInt(out.trialTwoClearCount + 1, 0, Progress.MaxClearCount, 0)
	if typeof(elapsedSeconds) == "number" and math.isfinite(elapsedSeconds) and elapsedSeconds > 0 then
		local cleanTime = math.min(elapsedSeconds, TrialData.TrialTwo.Clock.Seconds, Progress.MaxBestSeconds)
		if out.trialTwoBestSeconds <= 0 or cleanTime < out.trialTwoBestSeconds then
			out.trialTwoBestSeconds = cleanTime
		end
	end
	out.chapter = 2
	out.lastResult = "clear"
	out.savedAt = math.max(0, math.floor(now))
	if not table.find(out.unlockedChapters, 2) then
		table.insert(out.unlockedChapters, 2)
		table.sort(out.unlockedChapters)
	end
	return syncDerived(out)
end

-- Round 105: record one cleared Trial Three run. Adds the reward once, counts
-- the clear and keeps the best clock time.
function Progress.recordTrialThreeClear(save: SaveData, elapsedSeconds: number, reward: number, now: number): SaveData
	local out = Progress.sanitize(save)
	local cleanReward = if typeof(reward) == "number" and math.isfinite(reward)
		then math.max(0, math.floor(reward))
		else 0
	out.marks = clampInt(out.marks + cleanReward, 0, Progress.MaxMarks, 0)
	out.trialThreeClearCount = clampInt(out.trialThreeClearCount + 1, 0, Progress.MaxClearCount, 0)
	if typeof(elapsedSeconds) == "number" and math.isfinite(elapsedSeconds) and elapsedSeconds > 0 then
		local cleanTime = math.min(elapsedSeconds, TrialData.TrialThree.Clock.Seconds, Progress.MaxBestSeconds)
		if out.trialThreeBestSeconds <= 0 or cleanTime < out.trialThreeBestSeconds then
			out.trialThreeBestSeconds = cleanTime
		end
	end
	out.lastResult = "clear"
	out.savedAt = math.max(0, math.floor(now))
	return syncDerived(out)
end

-- Record one failed run for the platform beat. The purse, goods and records
-- stay untouched. A held Patron Mark carries the player back one more time.
-- Round 20: a free carry from the fourth clear brings back one Trial Two fall
-- even with no mark, and is used up by that fall.
function Progress.recordFail(save: SaveData, now: number, fromTrialTwo: boolean?): SaveData
	local out = Progress.sanitize(save)
	out.lastResult = "fail"
	local carried = out.patronMarkHeld
	if fromTrialTwo == true and out.freeCarry then
		carried = true
		out.freeCarry = false
	end
	if carried then
		out.patronCarried = clampInt(out.patronCarried + 1, 0, Progress.MaxClearCount, 0)
	end
	out.savedAt = math.max(0, math.floor(now))
	return syncDerived(out)
end

-- Trial Two Patron beat. A real choice with a cost either way:
--   patronId -> set Mark, +acceptMarks, future Trial Two runs pledge one flare
--   "none"   -> clear Mark, -declineCost Marks, full flares stay
-- Pure and immediate, so a later save failure never blocks the card.
function Progress.applyTrialTwoPatron(
	save: SaveData,
	choice: string,
	acceptMarks: number,
	declineCost: number,
	now: number
): SaveData
	local out = Progress.sanitize(save)
	if choice == "none" then
		local cost = if typeof(declineCost) == "number" and math.isfinite(declineCost)
			then math.max(0, math.floor(declineCost))
			else 0
		out.marks = clampInt(out.marks - cost, 0, Progress.MaxMarks, 0)
		out.patron = "none"
		out.trialTwoPatron = "none"
	else
		local gain = if typeof(acceptMarks) == "number" and math.isfinite(acceptMarks)
			then math.max(0, math.floor(acceptMarks))
			else 0
		out.marks = clampInt(out.marks + gain, 0, Progress.MaxMarks, 0)
		out.patron = choice
		out.trialTwoPatron = choice
	end
	out.savedAt = math.max(0, math.floor(now))
	return syncDerived(out)
end

-- Round 18 reward aftermath: one choice on the second clear of Trial One.
--   accept  -> +acceptMarks, the Patron mark is set and saved
--   decline -> +declineMarks, no mark is set (a held mark stays as it was)
-- Pure and immediate, so a later save failure never holds back the card.
function Progress.applyAftermath(
	save: SaveData,
	choice: string,
	acceptMarks: number,
	declineMarks: number,
	patronId: string,
	now: number
): SaveData
	local out = Progress.sanitize(save)
	local function clean(value: number): number
		if typeof(value) ~= "number" or not math.isfinite(value) then
			return 0
		end
		return math.max(0, math.floor(value))
	end
	local gain = 0
	if choice == "accept" then
		gain = clean(acceptMarks)
		local validPatron = false
		for _, id in Progress.PatronIds do
			if id == patronId and id ~= "none" then
				validPatron = true
				break
			end
		end
		if validPatron then
			out.patron = patronId
			out.patronMarkHeld = true
		end
	else
		gain = clean(declineMarks)
	end
	out.marks = clampInt(out.marks + gain, 0, Progress.MaxMarks, 0)
	out.savedAt = math.max(0, math.floor(now))
	return syncDerived(out)
end

-- Round 19 third clear: stage favor. One flat Marks payment, no choice and no
-- change to the Patron or the Patron Mark. The Tallyman only counts.
function Progress.applyFavor(save: SaveData, marks: number, now: number): SaveData
	local out = Progress.sanitize(save)
	local gain = if typeof(marks) == "number" and math.isfinite(marks) then math.max(0, math.floor(marks)) else 0
	out.marks = clampInt(out.marks + gain, 0, Progress.MaxMarks, 0)
	out.savedAt = math.max(0, math.floor(now))
	return syncDerived(out)
end

-- Round 20 fourth clear: stage carry. One flat Marks payment and one free
-- carry for the next Trial Two fall. The Patron and the mark do not change.
function Progress.applyCarry(save: SaveData, marks: number, now: number): SaveData
	local out = Progress.sanitize(save)
	local gain = if typeof(marks) == "number" and math.isfinite(marks) then math.max(0, math.floor(marks)) else 0
	out.marks = clampInt(out.marks + gain, 0, Progress.MaxMarks, 0)
	out.freeCarry = true
	out.savedAt = math.max(0, math.floor(now))
	return syncDerived(out)
end

-- Apply one fixed autosave beat. Returns nil for an unknown beat.
function Progress.applyBeat(save: SaveData, beat: string, now: number): SaveData?
	local def = Progress.Beats[beat]
	if def == nil then
		return nil
	end
	local out = Progress.sanitize(save)
	out.checkpoint = def.checkpoint
	out.chapter = def.chapter
	out.savedAt = math.max(0, math.floor(now))
	if def.unlock and not table.find(out.unlockedChapters, def.unlock) then
		table.insert(out.unlockedChapters, def.unlock)
		table.sort(out.unlockedChapters)
	end
	return syncDerived(out)
end

-- Hub heartbeat: refresh the timestamp only, never move the checkpoint back.
function Progress.touchSavedAt(save: SaveData, now: number): SaveData
	local out = Progress.sanitize(save)
	out.savedAt = math.max(0, math.floor(now))
	return out
end

-- Never overwrite a real save with an empty one.
function Progress.merge(existing: SaveData?, incoming: SaveData?): SaveData
	local cleanNew = Progress.sanitize(incoming)
	if not Progress.isMeaningful(cleanNew) and Progress.isMeaningful(existing) then
		local kept = Progress.sanitize(existing)
		kept.savedAt = math.max(kept.savedAt, cleanNew.savedAt)
		return kept
	end
	return cleanNew
end

-- Merge a save reloaded after a blocked lock with the progress made in this
-- session while the save was blocked. Nothing already earned is dropped.
function Progress.mergeRecovered(stored: SaveData?, live: SaveData?): SaveData
	local a = Progress.sanitize(stored)
	local b = Progress.sanitize(live)
	if not Progress.isMeaningful(b) then
		a.savedAt = math.max(a.savedAt, b.savedAt)
		return a
	end
	if not Progress.isMeaningful(a) then
		return b
	end
	local newer = if b.savedAt >= a.savedAt then b else a
	local older = if b.savedAt >= a.savedAt then a else b
	local out = Progress.sanitize(newer)
	for _, id in Progress.TrialIds do
		local n = out.trials[id]
		local o = older.trials[id]
		n.clears = math.max(n.clears, o.clears)
		n.best = mergeBest(n.best, o.best)
		if n.patron == "" then
			n.patron = o.patron
		end
	end
	out.clearCount = out.trials["trial-one"].clears
	out.bestClearSeconds = out.trials["trial-one"].best
	out.trialTwoClearCount = out.trials["trial-two"].clears
	out.trialTwoBestSeconds = out.trials["trial-two"].best
	out.trialThreeClearCount = out.trials["trial-three"].clears
	out.trialThreeBestSeconds = out.trials["trial-three"].best
	out.patronCarried = math.max(out.patronCarried, older.patronCarried)
	out.records.patronCarried = out.patronCarried
	-- Round 121 ST-01: keep the higher stat levels from either side of a merge.
	for _, line in Stats.Lines do
		if older.stats[line] > out.stats[line] then
			out.stats[line] = older.stats[line]
		end
	end
	for _, gift in older.gifts do
		if #out.gifts < Progress.MaxGifts and not table.find(out.gifts, gift) then
			table.insert(out.gifts, gift)
		end
	end
	for _, chapter in older.unlockedChapters do
		if not table.find(out.unlockedChapters, chapter) then
			table.insert(out.unlockedChapters, chapter)
		end
	end
	table.sort(out.unlockedChapters)
	for key, value in older.pages do
		if value == true then
			out.pages[key] = true
		end
	end
	local extraNew = newer :: { [any]: any }
	local extraOld = older :: { [any]: any }
	local outAny = out :: { [any]: any }
	for key, value in extraOld do
		if (typeof(key) ~= "string" or not KNOWN_SAVE_KEYS[key]) and outAny[key] == nil then
			outAny[key] = deepCopy(value)
		end
	end
	local _ = extraNew
	return syncDerived(out)
end

return Progress
