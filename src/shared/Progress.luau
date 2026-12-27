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
	  TrialClear     after the trial clears, unlocks Chapter 2
	  HubEnter       on entering the Pier Nine hub
	  HubTick        every 60 seconds while in the hub (refreshes savedAt only)
--]]

local TextData = if script ~= nil then require(script.Parent:WaitForChild("TextData")) else require("./TextData")
local P = TextData.Progress

export type KioskData = {
	bandage: number,
	ironBaton: boolean,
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
	HubEnter = { checkpoint = "chapter2.hub", chapter = 2, label = P.BeatHubEnter, unlock = 2 },
} :: { [string]: BeatDef }

local beatOrder: { string } = { "AfterCutscene", "Wave1", "Wave2", "Wave3", "TrialClear", "HubEnter" }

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
		kiosk = { bandage = 0, ironBaton = false },
		purseGranted = false,
		bestClearSeconds = 0,
		clearCount = 0,
		patronMarkHeld = false,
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
	end
	out.purseGranted = source.purseGranted == true
	out.bestClearSeconds = if typeof(source.bestClearSeconds) == "number"
			and math.isfinite(source.bestClearSeconds)
		then math.clamp(source.bestClearSeconds, 0, Progress.MaxBestSeconds)
		else 0
	out.clearCount = clampInt(source.clearCount, 0, Progress.MaxClearCount, 0)
	out.patronMarkHeld = out.patron ~= "" and out.patron ~= "none"
	return out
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
		local cleanTime = math.min(elapsedSeconds, Progress.MaxBestSeconds)
		if out.bestClearSeconds <= 0 or cleanTime < out.bestClearSeconds then
			out.bestClearSeconds = cleanTime
		end
	end
	out.checkpoint = "chapter1.clear"
	out.chapter = 1
	out.savedAt = math.max(0, math.floor(now))
	if not table.find(out.unlockedChapters, 2) then
		table.insert(out.unlockedChapters, 2)
		table.sort(out.unlockedChapters)
	end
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
