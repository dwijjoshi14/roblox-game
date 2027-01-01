--!strict
--[[
	HubLogic.luau
	Pure rules for the platform hub: what the record board writes, which return
	beat plays, and which trial Continue may enter. Reads saved Progress only.
	No Roblox types, so Lune checks every rule.
--]]

local Aftermath = if script ~= nil then require(script.Parent:WaitForChild("Aftermath")) else require("./Aftermath")
local GiftData = if script ~= nil then require(script.Parent:WaitForChild("GiftData")) else require("./GiftData")
local Progress = if script ~= nil then require(script.Parent:WaitForChild("Progress")) else require("./Progress")
local TextData = if script ~= nil then require(script.Parent:WaitForChild("TextData")) else require("./TextData")

local Hub = TextData.Hub
local B = Hub.Board

local HubLogic = {}

local function formatClock(seconds: number): string
	local total = math.max(0, math.ceil(seconds))
	return `{total // 60}:{string.format("%02d", total % 60)}`
end

export type BoardRow = {
	key: string,
	text: string,
}

export type ReturnBeat = {
	result: string,
	watcherLook: boolean,
	lampBoost: boolean,
	keeperLine: string,
}

local function fill(template: string, values: { [string]: string | number }): string
	return (
		string.gsub(template, "{(%w+)}", function(key: string): string
			local value = values[key]
			return if value ~= nil then tostring(value) else "{" .. key .. "}"
		end)
	)
end

function HubLogic.fill(template: string, values: { [string]: string | number }): string
	return fill(template, values)
end

local function savedOrNil(save: any?, hasSave: boolean?): any?
	if hasSave ~= true or save == nil then
		return nil
	end
	local clean = Progress.sanitize(save)
	if not Progress.isMeaningful(clean) then
		return nil
	end
	return clean
end

-- The record board rows, in reading order. No save means no rows at all.
function HubLogic.boardRows(save: any?, hasSave: boolean?): { BoardRow }
	local progress = savedOrNil(save, hasSave)
	if progress == nil then
		return {}
	end
	local rows: { BoardRow } = {
		{ key = "title", text = B.Title },
		{ key = "trialOne", text = B.TrialOne },
		{
			key = "trialOneCleared",
			text = if progress.clearCount > 0
				then fill(if progress.clearCount == 1 then B.ClearedOne else B.Cleared, { count = progress.clearCount })
				else B.NotCleared,
		},
		{
			key = "trialOneBest",
			text = if progress.bestClearSeconds > 0
				then fill(B.Best, { time = formatClock(progress.bestClearSeconds) })
				else B.NoBest,
		},
		{ key = "trialTwo", text = B.TrialTwo },
		{
			key = "trialTwoCleared",
			text = if progress.trialTwoClearCount > 0
				then fill(
					if progress.trialTwoClearCount == 1 then B.ClearedOne else B.Cleared,
					{ count = progress.trialTwoClearCount }
				)
				elseif not progress.trialOneCleared then B.Locked
				else B.NotCleared,
		},
		{
			key = "trialTwoBest",
			text = if progress.trialTwoBestSeconds > 0
				then fill(B.Best, { time = formatClock(progress.trialTwoBestSeconds) })
				else B.NoBest,
		},
		-- Round 103: Trial Three row. Locked until both earlier lines are cleared.
		{ key = "trialThree", text = B.TrialThree },
		{
			key = "trialThreeCleared",
			text = if progress.trialThreeClearCount > 0
				then fill(
					if progress.trialThreeClearCount == 1 then B.ClearedOne else B.Cleared,
					{ count = progress.trialThreeClearCount }
				)
				elseif not (progress.trialOneCleared and progress.trialTwoClearCount > 0) then B.LockedThree
				else B.NotCleared,
		},
		{
			key = "trialThreeBest",
			text = if progress.trialThreeBestSeconds > 0
				then fill(B.Best, { time = formatClock(progress.trialThreeBestSeconds) })
				else B.NoBest,
		},
		{
			-- Round 20: the purse sits in its own place on the record board.
			key = "marks",
			text = fill(B.Marks, { marks = progress.marks }),
		},
		{
			key = "patron",
			text = if progress.patronCarried > 0
				then fill(B.Patron, { count = progress.patronCarried })
				else B.NoPatron,
		},
		{
			-- Round 18: the persistent Patron mark from the second clear offer.
			key = "patronMark",
			text = if progress.patronMarkHeld
					and progress.patron ~= ""
					and progress.patron ~= "none"
				then fill(B.PatronMark, { name = Aftermath.shortName(progress.patron) })
				else B.NoPatronMark,
		},
	}
	return rows
end

-- One line for the kiosk keeper after a fail. Empty when there is no save or
-- the last return was not a fail.
function HubLogic.keeperLine(save: any?, hasSave: boolean?): string
	local progress = savedOrNil(save, hasSave)
	if progress == nil or progress.lastResult ~= "fail" then
		return ""
	end
	return fill(Hub.Keeper.Fail, { marks = progress.marks })
end

-- What the platform does on this return. Clear: Watchers turn once and the wall
-- lamps come up a shade. Fail: lamps stay on, Watchers do not look, keeper speaks.
function HubLogic.returnBeat(save: any?, hasSave: boolean?): ReturnBeat
	local progress = savedOrNil(save, hasSave)
	local beat: ReturnBeat = { result = "none", watcherLook = false, lampBoost = false, keeperLine = "" }
	if progress == nil then
		return beat
	end
	if progress.lastResult == "clear" then
		beat.result = "clear"
		beat.watcherLook = true
		beat.lampBoost = true
	elseif progress.lastResult == "fail" then
		beat.result = "fail"
		beat.keeperLine = fill(Hub.Keeper.Fail, { marks = progress.marks })
	end
	return beat
end

function HubLogic.trialUnlocked(save: any?, trialId: string): boolean
	if trialId == "trial-one" then
		return true
	end
	if trialId == "trial-two" then
		if save == nil then
			return false
		end
		return Progress.isTrialTwoUnlocked(Progress.sanitize(save))
	end
	if trialId == "trial-three" then
		if save == nil then
			return false
		end
		return Progress.isTrialThreeUnlocked(Progress.sanitize(save))
	end
	return false
end

-- Where Continue lands. Newest unlocked trial, or the platform when there is no
-- save, or when the asked-for trial is still locked behind the one before it.
function HubLogic.continueTarget(save: any?, requestedTrialId: string?, activeTrialId: string?): string
	local progress = savedOrNil(save, true)
	if progress == nil then
		return "platform"
	end
	-- Round 96: CONTINUE resumes the trial the player is in, whatever the save says.
	if
		typeof(activeTrialId) == "string"
		and activeTrialId ~= ""
		and HubLogic.trialUnlocked(progress, activeTrialId)
	then
		return activeTrialId
	end
	local wanted = if requestedTrialId == nil or requestedTrialId == "" then nil else requestedTrialId
	-- Round 96: CONTINUE with no live trial goes to the next uncleared trial in order.
	-- Round 103: fresh -> Trial One, Trial One cleared -> Trial Two, both cleared
	-- -> Trial Three, all three cleared -> platform.
	if wanted == nil then
		if not progress.trialOneCleared then
			wanted = "trial-one"
		elseif progress.trialTwoClearCount == 0 then
			wanted = "trial-two"
		elseif progress.trialThreeClearCount == 0 then
			wanted = "trial-three"
		else
			return "platform"
		end
	end
	if wanted == nil then
		return "platform"
	end
	local target: string = wanted
	if not HubLogic.trialUnlocked(progress, target) then
		return "platform"
	end
	return target
end

-- Round 67: which single hub action is next. Claim when a clear left a
-- reward on the counter; kiosk when the last return failed and the keeper is
-- speaking; otherwise trial when a trial is open, and board when none is.
function HubLogic.nextAction(save: any?, hasSave: boolean?, activeTrialId: string?): string
	local progress = savedOrNil(save, hasSave)
	if progress == nil then
		return "trial"
	end
	-- Round 96: a live trial is always the next action (CONTINUE resumes it).
	if
		typeof(activeTrialId) == "string"
		and activeTrialId ~= ""
		and HubLogic.trialUnlocked(progress, activeTrialId)
	then
		return "trial"
	end
	if progress.lastResult == "clear" then
		return "claim"
	end
	if progress.lastResult == "fail" then
		return "kiosk"
	end
	if HubLogic.continueTarget(progress, nil) ~= "platform" then
		return "trial"
	end
	return "board"
end

-- ============================================================ Round 125 WLD-01 hub

export type HubRect = {
	x: number,
	y: number,
	w: number,
	h: number,
}

export type TrialCard = {
	id: string,
	name: string,
	shortName: string,
	clears: number,
	best: number,
	clearsText: string,
	bestText: string,
	unlocked: boolean,
	canStart: boolean,
	lockedText: string,
}

export type ShrineCard = {
	id: string,
	name: string,
	line: string,
	picked: boolean,
}

export type BenchRow = {
	key: string,
	label: string,
	value: string,
}

export type RetraceEntry = {
	id: string,
	trialId: string,
	title: string,
	clears: number,
	clearsText: string,
	bestText: string,
	patronText: string,
	-- Round 126 BOS-01: the Trial Three ending beat read from the clear record.
	beatText: string?,
}

export type WorldState = {
	clearTotal: number,
	trialOneClears: number,
	trialTwoClears: number,
	trialThreeClears: number,
	lanternLit: boolean,
	doorTwoOpen: boolean,
	doorThreeOpen: boolean,
	lampBoost: boolean,
	watcherEyesGold: boolean,
	stage: number,
}

local TRIAL_BOARD_DEFS = {
	{
		id = "trial-one",
		nameKey = "TrialOne",
		shortKey = "trialOne",
		count = function(p: any): number
			return p.clearCount
		end,
		best = function(p: any): number
			return p.bestClearSeconds
		end,
	},
	{
		id = "trial-two",
		nameKey = "TrialTwo",
		shortKey = "trialTwo",
		count = function(p: any): number
			return p.trialTwoClearCount
		end,
		best = function(p: any): number
			return p.trialTwoBestSeconds
		end,
	},
	{
		id = "trial-three",
		nameKey = "TrialThree",
		shortKey = "trialThree",
		count = function(p: any): number
			return p.trialThreeClearCount
		end,
		best = function(p: any): number
			return p.trialThreeBestSeconds
		end,
	},
}

local function clearsText(count: number): string
	if count <= 0 then
		return B.NotCleared
	elseif count == 1 then
		return B.ClearedOne
	end
	return fill(B.Cleared, { count = count })
end

-- The hub panel rect. On a phone it matches the round 121 Stats rect so the
-- hub fits 568x320 above both thumb arcs. Desktop gets one wider centred card.
function HubLogic.panelRect(width: number, height: number): HubRect
	local w = math.max(320, math.floor(width))
	local h = math.max(240, math.floor(height))
	local margin = 8
	if w >= 700 then
		local pw = math.min(640, w - 48)
		local ph = math.min(380, h - 96)
		return { x = math.floor((w - pw) / 2), y = math.floor((h - ph) / 2), w = pw, h = ph }
	end
	if w > h then
		local ph = math.min(190, h - 120 - margin * 2)
		ph = math.max(150, ph)
		return { x = margin, y = margin, w = w - margin * 2, h = ph }
	end
	local ph = math.min(380, h - 120 - 60)
	ph = math.max(220, ph)
	return { x = margin, y = math.max(40, math.floor((h - ph) / 2)), w = w - margin * 2, h = ph }
end

-- The trial board cards, read from the save. Trial One is always open; Trial
-- Two needs Trial One cleared; Trial Three needs both earlier lines and the
-- Lamp Floor open (the build flag or its Studio gate).
function HubLogic.trialBoard(save: any?, hasSave: boolean?, trialThreeOpen: boolean?): { TrialCard }
	local progress = savedOrNil(save, hasSave) or Progress.empty()
	local cards: { TrialCard } = {}
	for _, def in TRIAL_BOARD_DEFS do
		local clears = def.count(progress)
		local best = def.best(progress)
		local unlocked = HubLogic.trialUnlocked(progress, def.id)
		local canStart = if def.id == "trial-one"
			then true
			elseif def.id == "trial-two" then unlocked
			else unlocked and trialThreeOpen == true
		local lockedText = ""
		if def.id == "trial-two" and not unlocked then
			lockedText = TextData.Hub.BoardPanel.LockedTwo
		elseif def.id == "trial-three" then
			if not unlocked then
				lockedText = TextData.Hub.BoardPanel.LockedThree
			elseif trialThreeOpen ~= true then
				lockedText = TextData.Hub.BoardPanel.SealedThree
			end
		end
		table.insert(cards, {
			id = def.id,
			name = (B :: any)[def.nameKey],
			shortName = (TextData.Hub.ShortNames :: any)[def.shortKey],
			clears = clears,
			best = best,
			clearsText = clearsText(clears),
			bestText = if best > 0 then fill(B.Best, { time = formatClock(best) }) else B.NoBest,
			unlocked = unlocked,
			canStart = canStart,
			lockedText = lockedText,
		})
	end
	return cards
end

-- Which trial a hub board press may start. The server calls this in
-- FlowService before it opens a room; the client only asks.
-- Returns (trialId?, reason): reason is "" on success, "unknown", "sealed" or
-- "closed" when Trial Three is still behind its flag.
function HubLogic.pickTrial(
	save: any?,
	hasSave: boolean?,
	trialId: unknown,
	trialThreeOpen: boolean?
): (string?, string)
	if typeof(trialId) ~= "string" then
		return nil, "unknown"
	end
	local found: TrialCard? = nil
	for _, card in HubLogic.trialBoard(save, hasSave, trialThreeOpen) do
		if card.id == trialId then
			found = card
			break
		end
	end
	if found == nil then
		return nil, "unknown"
	end
	if found.canStart then
		return found.id, ""
	end
	if trialId == "trial-three" and found.unlocked then
		return nil, "closed"
	end
	return nil, "sealed"
end

-- One shrine card per Patron, in the fixed picker order.
function HubLogic.shrines(save: any?, hasSave: boolean?): { ShrineCard }
	local progress = savedOrNil(save, hasSave)
	local picked = if progress ~= nil then progress.patronPick else "none"
	local cards: { ShrineCard } = {}
	for _, id in { "lamplighter", "tallyman", "moth" } do
		table.insert(cards, {
			id = id,
			name = GiftData.PatronNames[id] or id,
			line = TextData.Hub.Shrines.Lines[id],
			picked = picked == id,
		})
	end
	return cards
end

-- A shrine pick uses the exact same Progress.choosePatron rule as the Signal
-- panel picker, so both write the same v7 field and keep every other key.
function HubLogic.pickPatron(save: any, pick: unknown, now: number): (any?, string)
	local clean = if save ~= nil then Progress.sanitize(save) else Progress.empty()
	return Progress.choosePatron(clean, pick, now)
end

local function resultLabel(result: string): string
	if result == "clear" then
		return TextData.Hub.Bench.ResultClear
	elseif result == "fail" then
		return TextData.Hub.Bench.ResultFail
	end
	return TextData.Hub.Bench.ResultNone
end

-- The bench readout: Marks and records from the save, nothing on the client.
function HubLogic.benchRows(save: any?, hasSave: boolean?): { BenchRow }
	local progress = savedOrNil(save, hasSave)
	if progress == nil then
		return { { key = "empty", label = "", value = TextData.Hub.Bench.NoneYet } }
	end
	local total = progress.clearCount + progress.trialTwoClearCount + progress.trialThreeClearCount
	local rows: { BenchRow } = {
		{ key = "marks", label = TextData.Hub.Bench.Marks, value = tostring(progress.marks) },
		{ key = "clears", label = TextData.Hub.Bench.Clears, value = tostring(total) },
	}
	for _, def in TRIAL_BOARD_DEFS do
		local clears = def.count(progress)
		local best = def.best(progress)
		table.insert(rows, {
			key = def.shortKey,
			label = (TextData.Hub.ShortNames :: any)[def.shortKey],
			value = fill(TextData.Hub.Bench.TrialLine, {
				clears = clears,
				best = if best > 0 then formatClock(best) else "--",
			}),
		})
	end
	table.insert(rows, {
		key = "carried",
		label = TextData.Hub.Bench.Carried,
		value = tostring(progress.patronCarried),
	})
	table.insert(rows, {
		key = "last",
		label = TextData.Hub.Bench.LastResult,
		value = resultLabel(progress.lastResult),
	})
	table.insert(rows, {
		key = "patronPick",
		label = TextData.Hub.Bench.PatronPick,
		value = GiftData.PatronNames[progress.patronPick] or progress.patronPick,
	})
	table.insert(rows, {
		key = "upgrades",
		label = TextData.Hub.Bench.Upgrades,
		value = fill(TextData.Hub.Bench.UpgradeLine, {
			health = progress.stats.health,
			speed = progress.stats.speed,
			recovery = progress.stats.recovery,
		}),
	})
	return rows
end

-- The Retrace booth reads the existing save records only: trials[id] holds
-- clears, best and the pledged Patron. No new save key is added.
function HubLogic.retraceEntries(save: any?, hasSave: boolean?): { RetraceEntry }
	local progress = savedOrNil(save, hasSave)
	if progress == nil then
		return {}
	end
	local entries: { RetraceEntry } = {}
	for _, def in TRIAL_BOARD_DEFS do
		local clears = def.count(progress)
		if clears > 0 then
			local best = def.best(progress)
			local record = progress.trials[def.id]
			local patron = if record ~= nil then record.patron else ""
			local patronName = if patron ~= ""
					and patron ~= "none"
					and GiftData.PatronNames[patron] ~= nil
				then GiftData.PatronNames[patron]
				else ""
			local bestText = if best > 0 then formatClock(best) else "--"
			table.insert(entries, {
				id = def.id,
				trialId = def.id,
				title = (B :: any)[def.nameKey],
				clears = clears,
				clearsText = if clears == 1
					then fill(TextData.Hub.Retrace.ClearsOne, { best = bestText })
					else fill(TextData.Hub.Retrace.Clears, { count = clears, best = bestText }),
				bestText = bestText,
				patronText = if patronName ~= ""
					then fill(TextData.Hub.Retrace.Patron, { name = patronName })
					else TextData.Hub.Retrace.NoPatron,
				-- The Conductor fall is written with the Trial Three clear record.
				beatText = if def.id == "trial-three" and clears > 0 then TextData.Hub.Retrace.ConductorBeat else nil,
			})
		end
	end
	return entries
end

-- What the hub shows after a clear. Derived only from saved clears, so it is
-- the same after a rejoin and is never lost when a later run fails.
function HubLogic.worldState(save: any?, hasSave: boolean?): WorldState
	local progress = savedOrNil(save, hasSave)
	if progress == nil then
		return {
			clearTotal = 0,
			trialOneClears = 0,
			trialTwoClears = 0,
			trialThreeClears = 0,
			lanternLit = false,
			doorTwoOpen = false,
			doorThreeOpen = false,
			lampBoost = false,
			watcherEyesGold = false,
			stage = 0,
		}
	end
	local one = math.max(progress.clearCount, if progress.trialOneCleared then 1 else 0)
	local two = progress.trialTwoClearCount
	local three = progress.trialThreeClearCount
	local total = one + two + three
	return {
		clearTotal = total,
		trialOneClears = one,
		trialTwoClears = two,
		trialThreeClears = three,
		lanternLit = one > 0,
		doorTwoOpen = two > 0,
		doorThreeOpen = three > 0,
		lampBoost = one > 0,
		watcherEyesGold = total > 0,
		stage = if one == 0 then 0 elseif two == 0 then 1 elseif three == 0 then 2 else 3,
	}
end

return HubLogic
