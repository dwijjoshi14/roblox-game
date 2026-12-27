--!strict
--[[
	TrialLogic.luau
	Pure trial maths for Trial One. No Roblox types, so Lune tests every rule:
	wave timing and counts, the alive cap, baton and Silt damage, flare stun,
	Marks and kiosk costs, and autosave beats. The server calls these; the client
	never decides any of them.
--]]

-- Works in Roblox (script.Parent) and in Lune (relative path) with no fake script.
local TrialData = if script ~= nil then require(script.Parent.TrialData) else require("./TrialData")

local TrialLogic = {}

export type KioskBag = {
	bandage: number,
	ironBaton: boolean,
}

export type BuyResult = {
	ok: boolean,
	reason: string,
	marks: number,
	bag: KioskBag,
}

local MAX_MARKS = TrialData.PurseCap

local function clampInt(value: number, min: number, max: number): number
	return math.clamp(math.floor(value), min, max)
end

-- How many Silt a wave sends: base count plus one per extra Bearer, then the alive cap.
function TrialLogic.waveCount(waveIndex: number, bearers: number): number
	local wave = TrialData.Waves[waveIndex]
	if wave == nil then
		return 0
	end
	local extra = math.max(0, math.floor(bearers) - 1)
	return wave.count + extra
end

-- How many can enter now while staying under the alive cap.
function TrialLogic.spawnAllowed(wanted: number, alive: number): number
	local room = TrialData.Silt.Cap - math.max(0, math.floor(alive))
	return math.clamp(math.floor(wanted), 0, math.max(0, room))
end

-- Index of the next wave that should start at this elapsed trial second, or nil.
function TrialLogic.nextWaveAt(elapsed: number, nextWave: number): number?
	local wave = TrialData.Waves[nextWave]
	if wave == nil then
		return nil
	end
	if elapsed >= wave.at then
		return nextWave
	end
	return nil
end

-- Index of the wave in progress (1..3), or 0 before the first wave and 4 in the final stretch.
function TrialLogic.wavePhase(elapsed: number): number
	local index = 0
	for i, wave in TrialData.Waves do
		if elapsed >= wave.at then
			index = i
		end
	end
	return index
end

function TrialLogic.secondsLeft(elapsed: number): number
	return math.max(0, TrialData.Clock.Seconds - elapsed)
end

function TrialLogic.inFinalStretch(elapsed: number): boolean
	return elapsed >= TrialData.Clock.Seconds - TrialData.Clock.WarningSeconds and elapsed < TrialData.Clock.Seconds
end

function TrialLogic.isClockOver(elapsed: number): boolean
	return elapsed >= TrialData.Clock.Seconds
end

function TrialLogic.formatClock(seconds: number): string
	local total = math.max(0, math.ceil(seconds))
	return `{total // 60}:{string.format("%02d", total % 60)}`
end

-- Baton damage and swings needed to drop one Silt.
function TrialLogic.batonDamage(hasIronBaton: boolean): number
	return if hasIronBaton then TrialData.Baton.IronDamage else TrialData.Baton.Damage
end

function TrialLogic.hitsToKill(health: number, hasIronBaton: boolean): number
	local damage = TrialLogic.batonDamage(hasIronBaton)
	if damage <= 0 then
		return math.huge
	end
	return math.ceil(math.max(0, health) / damage)
end

function TrialLogic.canSwing(lastSwingAt: number, now: number): boolean
	return now - lastSwingAt >= TrialData.Baton.Cooldown - 0.0001
end

function TrialLogic.inReach(distance: number): boolean
	return distance >= 0 and distance <= TrialData.Baton.Reach
end

-- Flares stun every Silt within 15 studs for 3 seconds.
function TrialLogic.inFlareRadius(distance: number): boolean
	return distance >= 0 and distance <= TrialData.Flare.Radius
end

-- Apply damage to a Bearer or Silt. Never goes below zero.
function TrialLogic.applyDamage(health: number, amount: number): number
	return math.max(0, health - math.max(0, amount))
end

function TrialLogic.isFallen(health: number): boolean
	return health <= 0
end

-- Tin Bandage: restore up to 30 health, never over the maximum.
function TrialLogic.bandageHeal(health: number, maxHealth: number, heal: number): (number, number)
	local nextHealth = math.clamp(health + math.max(0, heal), 0, maxHealth)
	return nextHealth, nextHealth - health
end

function TrialLogic.canUseBandage(health: number, maxHealth: number, bag: KioskBag): boolean
	return bag.bandage > 0 and health < maxHealth and health > 0
end

-- Purse on a clear: 150, plus 25 when every Bearer is still standing.
function TrialLogic.clearMarks(allStanding: boolean): number
	return TrialData.Purse + (if allStanding then TrialData.TeamBonus else 0)
end

-- First run: grant the starting purse once, so a bandage is affordable before wave 1.
function TrialLogic.claimStartingPurse(current: number, granted: boolean): (number, boolean)
	if granted then
		return clampInt(current, 0, MAX_MARKS), true
	end
	return clampInt(current + TrialData.StartingPurse, 0, MAX_MARKS), true
end

function TrialLogic.declineMarks(current: number): number
	return clampInt(current + TrialData.DeclineMarks, 0, MAX_MARKS)
end

function TrialLogic.addMarks(current: number, amount: number): number
	return clampInt(current + amount, 0, MAX_MARKS)
end

function TrialLogic.spendMarks(current: number, amount: number): number
	return clampInt(current - amount, 0, MAX_MARKS)
end

function TrialLogic.emptyBag(): KioskBag
	return { bandage = 0, ironBaton = false }
end

function TrialLogic.canBuy(marks: number, itemId: string, bag: KioskBag): boolean
	local ok = TrialLogic.buy(marks, itemId, bag)
	return ok.ok
end

-- Buy one kiosk item. Pure: returns the new Marks and bag, never mutates.
function TrialLogic.buy(marks: number, itemId: string, bag: KioskBag): BuyResult
	local cleanMarks = math.max(0, math.floor(marks))
	local nextBag: KioskBag = { bandage = bag.bandage, ironBaton = bag.ironBaton }
	local price = 0
	if itemId == TrialData.Kiosk.Bandage.id then
		if nextBag.bandage >= TrialData.Bandage.Max then
			return { ok = false, reason = "owned", marks = cleanMarks, bag = nextBag }
		end
		price = TrialData.Kiosk.Bandage.price
		if cleanMarks < price then
			return { ok = false, reason = "marks", marks = cleanMarks, bag = nextBag }
		end
		nextBag.bandage += 1
	elseif itemId == TrialData.Kiosk.IronBaton.id then
		if nextBag.ironBaton then
			return { ok = false, reason = "owned", marks = cleanMarks, bag = nextBag }
		end
		price = TrialData.Kiosk.IronBaton.price
		if cleanMarks < price then
			return { ok = false, reason = "marks", marks = cleanMarks, bag = nextBag }
		end
		nextBag.ironBaton = true
	else
		return { ok = false, reason = "unknown", marks = cleanMarks, bag = nextBag }
	end
	return { ok = true, reason = "", marks = cleanMarks - price, bag = nextBag }
end

-- Autosave beat after wave N clears (1..3).
function TrialLogic.waveBeat(waveIndex: number): string?
	if waveIndex == 1 then
		return "Wave1"
	elseif waveIndex == 2 then
		return "Wave2"
	elseif waveIndex == 3 then
		return "Wave3"
	end
	return nil
end

local VALID_BEATS = { Wave1 = true, Wave2 = true, Wave3 = true, TrialClear = true }

function TrialLogic.isTrialBeat(beat: string): boolean
	return VALID_BEATS[beat] == true
end

function TrialLogic.isValidPatron(patronId: string): boolean
	if patronId == "none" then
		return true
	end
	for _, patron in TrialData.Patrons do
		if patron.id == patronId then
			return true
		end
	end
	return false
end

-- True when the saved Patron id puts a Mark on the player (not empty or declined).
function TrialLogic.hasPatronMark(patronId: string): boolean
	return patronId ~= "" and patronId ~= "none" and TrialLogic.isValidPatron(patronId)
end

-- Accept line: the Mark on the player, and the Patron that now watches.
function TrialLogic.patronWatchLine(patronName: string): string
	return (string.gsub(TrialData.PatronCall.WatchLine, "{name}", function()
		return patronName
	end))
end

return TrialLogic
