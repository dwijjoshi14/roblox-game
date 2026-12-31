--!strict
--[[
	Progress.luau
	The saved checkpoint of one player. Plain data and pure functions, so Lune can
	test every rule without Roblox.

	The save is small on purpose: chapter, checkpoint id, Marks, health, Gifts,
	unlocked chapters and the time of the last write. The server owns it. The client
	only ever receives a copy.

	Autosave beats (fixed places, never on every hit):
	  AfterCutscene  right after the opening cutscene ends -> Trial One starts
	  Wave1..Wave3   after each wave of Trial One
	  TrialClear     after Trial One clears, unlocks Chapter 2
	  TrialTwoClear  after Trial Two clears, keeps Trial Two records
	  HubEnter       on entering the Pier Nine hub
	  HubTick        every 60 seconds while in the hub (refreshes savedAt only)
--]]

local TextData = if script ~= nil then require(script.Parent:WaitForChild("TextData")) else require("./TextData")
local TrialData = if script ~= nil then require(script.Parent:WaitForChild("TrialData")) else require("./TrialData")
local P = TextData.Progress

export type KioskData = {
	bandage: number,
	ironBaton: boolean,
	signalFlare: boolean,
}

export type SaveData = {
	chapter: number,
	checkpoint: string,
	marks: number,
	health: number,
	gifts: { string },
	unlockedChapters: { number },
	savedAt: number,
	-- Trial One extras: chosen Patron ("", "none" or a Patron id), kiosk goods,
	-- the one-time starting purse flag, best clear time (seconds, 0 = none),
	-- clear count and whether the Patron Mark is still held.
	patron: string,
	kiosk: KioskData,
	purseGranted: boolean,
	bestClearSeconds: number,
	clearCount: number,
	patronMarkHeld: boolean,
	-- Trial Two extras: unlock/clear record, best time, clear count, one-time
	-- starting purse, and the current Trial Two Patron pledge ("", "none" or id).
	trialOneCleared: boolean,
	trialTwoBestSeconds: number,
	trialTwoClearCount: number,
	trialTwoPurseGranted: boolean,
	trialTwoPatron: string,
	-- Round 103: Trial Three clear record and best time. The shared lastResult
	-- field carries its result too. No Trial Three purse this round.
	trialThreeBestSeconds: number,
	trialThreeClearCount: number,
	-- Hub record: how many times a Patron Mark carried the player back after a
	-- fall, and the last result ("", "clear" or "fail") for the platform beat.
	patronCarried: number,
	lastResult: string,
	-- Round 20: one free carry from the fourth clear. The next Trial Two fall
	-- is carried back at no cost and consumes it.
	freeCarry: boolean,
}

export type BeatDef = {
	checkpoint: string,
	chapter: number,
	label: string,
	unlock: number?,
}

local Progress = {}

Progress.MaxChapter = 2
Progress.MaxMarks = 999
Progress.MaxBestSeconds = 86400
Progress.MaxClearCount = 1000000000
Progress.MaxHealth = 100
Progress.MinHealth = 0
Progress.MaxGifts = 8
Progress.MaxGiftLength = 40
Progress.MaxBandages = 1
Progress.PatronIds = { "none", "lamplighter", "tallyman", "moth" }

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

-- The starting save. `checkpoint = ""` means nothing has been saved yet.
function Progress.empty(): SaveData
	return {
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

-- Turn any loaded or received table into a complete, valid save.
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
		for _, gift in source.gifts :: { any } do
			if typeof(gift) == "string" and #gift > 0 and #gift <= Progress.MaxGiftLength and not seenGifts[gift] then
				if #gifts >= Progress.MaxGifts then
					break
				end
				seenGifts[gift] = true
				table.insert(gifts, gift)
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

	if typeof(source.patron) == "string" then
		for _, id in Progress.PatronIds do
			if source.patron == id then
				out.patron = id
				break
			end
		end
	end
	if typeof(source.kiosk) == "table" then
		local kiosk = source.kiosk :: { [any]: any }
		out.kiosk.bandage = clampInt(kiosk.bandage, 0, Progress.MaxBandages, 0)
		out.kiosk.ironBaton = kiosk.ironBaton == true
		out.kiosk.signalFlare = kiosk.signalFlare == true
	end
	out.purseGranted = source.purseGranted == true
	out.bestClearSeconds = if typeof(source.bestClearSeconds) == "number"
			and math.isfinite(source.bestClearSeconds)
		then math.clamp(source.bestClearSeconds, 0, Progress.MaxBestSeconds)
		else 0
	-- The record scale follows the trial clock. A Trial One clear time longer than
	-- the 1:30 clock (for example 2:00 from the old 2 minute build) cannot come
	-- from this build, so the old record is cleared instead of shown.
	if out.bestClearSeconds > TrialData.Clock.Seconds then
		out.bestClearSeconds = 0
	end
	out.clearCount = clampInt(source.clearCount, 0, Progress.MaxClearCount, 0)
	-- Legacy saves that already cleared Trial One keep their unlock.
	local legacyCleared = out.checkpoint == "chapter1.clear" or table.find(out.unlockedChapters, 2) ~= nil
	out.trialOneCleared = source.trialOneCleared == true or (source.trialOneCleared == nil and legacyCleared)
	out.trialTwoBestSeconds = if typeof(source.trialTwoBestSeconds) == "number"
			and math.isfinite(source.trialTwoBestSeconds)
		then math.clamp(source.trialTwoBestSeconds, 0, Progress.MaxBestSeconds)
		else 0
	if out.trialTwoBestSeconds > TrialData.TrialTwo.Clock.Seconds then
		out.trialTwoBestSeconds = 0
	end
	out.trialTwoClearCount = clampInt(source.trialTwoClearCount, 0, Progress.MaxClearCount, 0)
	out.trialTwoPurseGranted = source.trialTwoPurseGranted == true
	-- Round 103: old saves without these fields load clean at zero.
	out.trialThreeBestSeconds = if typeof(source.trialThreeBestSeconds) == "number"
			and math.isfinite(source.trialThreeBestSeconds)
		then math.clamp(source.trialThreeBestSeconds, 0, Progress.MaxBestSeconds)
		else 0
	if out.trialThreeBestSeconds > TrialData.TrialThree.Clock.Seconds then
		out.trialThreeBestSeconds = 0
	end
	out.trialThreeClearCount = clampInt(source.trialThreeClearCount, 0, Progress.MaxClearCount, 0)
	if typeof(source.trialTwoPatron) == "string" then
		for _, id in Progress.PatronIds do
			if source.trialTwoPatron == id then
				out.trialTwoPatron = id
				break
			end
		end
	end
	out.patronMarkHeld = (out.patron ~= "" and out.patron ~= "none")
		or (out.trialTwoPatron ~= "" and out.trialTwoPatron ~= "none")
	out.patronCarried = clampInt(source.patronCarried, 0, Progress.MaxClearCount, 0)
	out.lastResult = if source.lastResult == "clear" or source.lastResult == "fail" then source.lastResult else ""
	out.freeCarry = source.freeCarry == true
	return out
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
	return out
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
	return out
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
	return out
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
	return out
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
	out.patronMarkHeld = (out.patron ~= "" and out.patron ~= "none")
		or (out.trialTwoPatron ~= "" and out.trialTwoPatron ~= "none")
	out.savedAt = math.max(0, math.floor(now))
	return out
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
	return out
end

-- Round 19 third clear: stage favor. One flat Marks payment, no choice and no
-- change to the Patron or the Patron Mark. The Tallyman only counts.
function Progress.applyFavor(save: SaveData, marks: number, now: number): SaveData
	local out = Progress.sanitize(save)
	local gain = if typeof(marks) == "number" and math.isfinite(marks) then math.max(0, math.floor(marks)) else 0
	out.marks = clampInt(out.marks + gain, 0, Progress.MaxMarks, 0)
	out.savedAt = math.max(0, math.floor(now))
	return out
end

-- Round 20 fourth clear: stage carry. One flat Marks payment and one free
-- carry for the next Trial Two fall. The Patron and the mark do not change.
function Progress.applyCarry(save: SaveData, marks: number, now: number): SaveData
	local out = Progress.sanitize(save)
	local gain = if typeof(marks) == "number" and math.isfinite(marks) then math.max(0, math.floor(marks)) else 0
	out.marks = clampInt(out.marks + gain, 0, Progress.MaxMarks, 0)
	out.freeCarry = true
	out.savedAt = math.max(0, math.floor(now))
	return out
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
	return out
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

return Progress
