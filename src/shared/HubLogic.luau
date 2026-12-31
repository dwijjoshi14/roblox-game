--!strict
--[[
	HubLogic.luau
	Pure rules for the platform hub: what the record board writes, which return
	beat plays, and which trial Continue may enter. Reads saved Progress only.
	No Roblox types, so Lune checks every rule.
--]]

local Aftermath = if script ~= nil then require(script.Parent:WaitForChild("Aftermath")) else require("./Aftermath")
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

return HubLogic
