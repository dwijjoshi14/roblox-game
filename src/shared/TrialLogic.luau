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
local TrialThreeRules = if script ~= nil then require(script.Parent.TrialThreeRules) else require("./TrialThreeRules")

local TrialLogic = {}

export type KioskBag = {
	bandage: number,
	ironBaton: boolean,
	signalFlare: boolean?,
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

-- How many enemies a wave sends: base count plus TrialData.ExtraPerBearer per extra
-- Bearer (two each), then the alive cap.
function TrialLogic.waveCount(waveIndex: number, bearers: number): number
	local wave = TrialData.Waves[waveIndex]
	if wave == nil then
		return 0
	end
	local extra = math.max(0, math.floor(bearers) - 1)
	return wave.count + TrialData.ExtraPerBearer * extra
end

-- How many can enter now while staying under the alive cap (8 for the car).
function TrialLogic.spawnAllowed(wanted: number, alive: number, cap: number?): number
	local maxAlive = if cap ~= nil then cap else TrialData.Silt.Cap
	local room = maxAlive - math.max(0, math.floor(alive))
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

-- Trial Two aware clock helpers. The trial def carries its own 4:30 clock.
function TrialLogic.secondsLeftFor(def: any, elapsed: number): number
	return math.max(0, def.Clock.Seconds - elapsed)
end

function TrialLogic.inFinalStretchFor(def: any, elapsed: number): boolean
	return elapsed >= def.Clock.Seconds - def.Clock.WarningSeconds and elapsed < def.Clock.Seconds
end

function TrialLogic.isClockOverFor(def: any, elapsed: number): boolean
	return elapsed >= def.Clock.Seconds
end

-- Solo pause: only an active trial with one player in it can hold the line.
function TrialLogic.pauseAvailable(phase: string, activePlayers: number): boolean
	return phase == "Active" and activePlayers == 1
end

-- Elapsed clock time while paused holds at its current value.
function TrialLogic.heldElapsed(elapsed: number, dt: number, paused: boolean): number
	if paused then
		return elapsed
	end
	return elapsed + dt
end

-- Enemy timers get no step while the trial is held.
function TrialLogic.enemyDt(dt: number, paused: boolean): number
	if paused then
		return 0
	end
	return dt
end

-- On resume the end time is rebuilt from the held seconds so the clock never jumps.
function TrialLogic.resumeEndsAt(serverNow: number, secondsLeft: number): number
	return serverNow + math.max(0, secondsLeft)
end

function TrialLogic.formatClock(seconds: number): string
	local total = math.max(0, math.ceil(seconds))
	return `{total // 60}:{string.format("%02d", total % 60)}`
end

-- Baton damage and swings needed to drop one Silt.
function TrialLogic.batonDamage(hasIronBaton: boolean): number
	return if hasIronBaton then TrialData.Baton.IronDamage else TrialData.Baton.Damage
end

-- Weapon damage for a swing: Iron Baton 15 beats the found Coupling Hook 13,
-- which beats the plain baton 10.
function TrialLogic.weaponDamage(hasIronBaton: boolean, hasHook: boolean): number
	if hasIronBaton then
		return TrialData.Baton.IronDamage
	end
	if hasHook then
		return TrialData.Tool.HookDamage
	end
	return TrialData.Baton.Damage
end

-- Search spots: find a spot by id and check the reach distance.
function TrialLogic.searchSpot(id: string): any
	for _, spot in TrialData.Search.Spots do
		if spot.id == id then
			return spot
		end
	end
	return nil
end

function TrialLogic.inSearchReach(distance: number): boolean
	return distance >= 0 and distance <= TrialData.Search.Reach
end

-- The car takes up to 4 Bearers in one shared room.
function TrialLogic.maxPlayers(): number
	return TrialData.MaxPlayers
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

-- Round 47: the three-hit baton chain. swingConfig clamps an index to 1..3.
function TrialLogic.swingConfig(swingIndex: number): any
	local swings = TrialData.Baton.Swings
	local index = math.clamp(math.floor(swingIndex), 1, #swings)
	return swings[index]
end

-- Chain damage: swing 3 deals 2x the weapon base (10 -> 20, Hook 13 -> 26,
-- Iron Baton 15 -> 30); swings 1 and 2 deal the base.
function TrialLogic.swingDamage(baseDamage: number, swingIndex: number): number
	local scale = TrialLogic.swingConfig(swingIndex).DamageScale or 1
	return math.floor(math.max(0, baseDamage) * scale + 0.5)
end

function TrialLogic.swingReach(swingIndex: number): number
	return TrialLogic.swingConfig(swingIndex).Reach
end

function TrialLogic.inSwingReach(distance: number, swingIndex: number): boolean
	return distance >= 0 and distance <= TrialLogic.swingReach(swingIndex)
end

-- Chain rule, shared by the server and the client prediction. lastIndex 0 means
-- no swing yet. The next swing opens `Cooldown` after the last one; a press up
-- to ChainWindow after that chains on (1 -> 2 -> 3 -> 1); a later press, or one
-- before the next swing opens, does not chain. Returns (allowed, nextIndex).
function TrialLogic.swingStep(lastSwingAt: number, lastIndex: number, now: number): (boolean, number)
	local cfg = TrialData.Baton
	local count = #cfg.Swings
	local last = math.floor(lastIndex)
	if last < 1 or last > count then
		return true, 1
	end
	local since = now - lastSwingAt
	local spacing = cfg.Swings[last].Cooldown
	if since < spacing - 0.0001 then
		return false, last
	end
	if since <= spacing + cfg.ChainWindow + 0.0001 then
		return true, (last % count) + 1
	end
	return true, 1
end

-- ------------------------------------------------------------------ round 115: CMB-01

local CMB_EPS = 1e-4

-- Seconds from a swing start to the next swing opening (0.6, 0.6, 1.1).
function TrialLogic.swingInterval(swingIndex: number): number
	return TrialLogic.swingConfig(swingIndex).Cooldown
end

-- Active hit frames: windup + strike. A dodge cannot cancel these frames.
function TrialLogic.swingActiveEnd(swingIndex: number): number
	local cfg = TrialLogic.swingConfig(swingIndex)
	return cfg.Windup + cfg.Strike
end

-- Animation recovery ends after the Recover seconds. Cooldown may run longer.
function TrialLogic.swingRecoveryEnd(swingIndex: number): number
	return TrialLogic.swingActiveEnd(swingIndex) + TrialLogic.swingConfig(swingIndex).Recover
end

function TrialLogic.swingBlocksDodge(swingIndex: number, elapsed: number): boolean
	return elapsed >= 0 and elapsed < TrialLogic.swingActiveEnd(swingIndex) - CMB_EPS
end

function TrialLogic.inSwingRecovery(swingIndex: number, elapsed: number): boolean
	return elapsed >= TrialLogic.swingActiveEnd(swingIndex) - CMB_EPS
		and elapsed < TrialLogic.swingRecoveryEnd(swingIndex) - CMB_EPS
end

-- Round 115: a press during recovery or in the last 0.15 s before the next
-- swing opens is accepted for the one-slot buffer. Active hit frames ignore it.
function TrialLogic.canBufferSwing(swingIndex: number, elapsed: number): boolean
	if elapsed < 0 then
		return false
	end
	local spacing = TrialLogic.swingInterval(swingIndex)
	if elapsed >= spacing - CMB_EPS then
		return false
	end
	if TrialLogic.inSwingRecovery(swingIndex, elapsed) then
		return true
	end
	return elapsed >= spacing - TrialData.Baton.BufferWindow - CMB_EPS
end

-- Time the current swing opens, and the time its buffered press drops.
function TrialLogic.swingOpenAt(lastSwingAt: number, lastIndex: number): number
	return lastSwingAt + TrialLogic.swingInterval(lastIndex)
end

function TrialLogic.swingBufferExpiresAt(lastSwingAt: number, lastIndex: number): number
	return TrialLogic.swingOpenAt(lastSwingAt, lastIndex) + TrialData.Baton.BufferWindow
end

function TrialLogic.bufferReady(lastSwingAt: number, lastIndex: number, now: number): boolean
	return now >= TrialLogic.swingOpenAt(lastSwingAt, lastIndex) - CMB_EPS
		and now <= TrialLogic.swingBufferExpiresAt(lastSwingAt, lastIndex) + CMB_EPS
end

function TrialLogic.bufferExpired(lastSwingAt: number, lastIndex: number, now: number): boolean
	return now > TrialLogic.swingBufferExpiresAt(lastSwingAt, lastIndex) + CMB_EPS
end

-- Flat angle from the look vector: swings 1 and 2 cover up to 140 degrees to
-- either side of forward, swing 3 widens that to 180 degrees.
function TrialLogic.swingArcDegrees(swingIndex: number): number
	if math.clamp(math.floor(swingIndex), 1, #TrialData.Baton.Swings) == 3 then
		return TrialData.Baton.FacingArcHeavy
	end
	return TrialData.Baton.FacingArc
end

function TrialLogic.inFacingArc(lookX: number, lookZ: number, toX: number, toZ: number, swingIndex: number): boolean
	local lookLen = math.sqrt(lookX * lookX + lookZ * lookZ)
	local toLen = math.sqrt(toX * toX + toZ * toZ)
	if toLen <= CMB_EPS then
		return true
	end
	if lookLen <= CMB_EPS then
		return false
	end
	local limit = TrialLogic.swingArcDegrees(swingIndex)
	if limit >= 180 then
		return true
	end
	local dot = math.clamp((lookX * toX + lookZ * toZ) / (lookLen * toLen), -1, 1)
	local angle = math.deg(math.acos(dot))
	return angle <= limit + CMB_EPS
end

-- Server hit test helper: reach and facing arc together.
function TrialLogic.canHitSwing(
	lookX: number,
	lookZ: number,
	toX: number,
	toZ: number,
	distance: number,
	swingIndex: number
): boolean
	return TrialLogic.inSwingReach(distance, swingIndex) and TrialLogic.inFacingArc(lookX, lookZ, toX, toZ, swingIndex)
end

-- Shortest smooth turn between two flat directions. alpha runs 0..1 and is
-- clamped, so the turn never snaps, overshoots or turns the long way round.
function TrialLogic.turnFacing(fromX: number, fromZ: number, toX: number, toZ: number, alpha: number): (number, number)
	local fromLen = math.sqrt(fromX * fromX + fromZ * fromZ)
	local toLen = math.sqrt(toX * toX + toZ * toZ)
	if toLen <= CMB_EPS then
		if fromLen <= CMB_EPS then
			return 0, -1
		end
		return fromX / fromLen, fromZ / fromLen
	end
	local tx, tz = toX / toLen, toZ / toLen
	if fromLen <= CMB_EPS then
		return tx, tz
	end
	local fx, fz = fromX / fromLen, fromZ / fromLen
	local fromAngle = math.atan2(fz, fx)
	local toAngle = math.atan2(tz, tx)
	local delta = toAngle - fromAngle
	while delta > math.pi do
		delta -= math.pi * 2
	end
	while delta < -math.pi do
		delta += math.pi * 2
	end
	local angle = fromAngle + delta * math.clamp(alpha, 0, 1)
	return math.cos(angle), math.sin(angle)
end

-- ------------------------------------------------------------------ round 116: CMB-02

-- A swing counters when it starts inside the 0.2 s window after the target's
-- attack began. The extra 0.1 s slack covers normal connection delay; negative
-- time (a swing before the attack began) never counters.
function TrialLogic.inCounterWindow(sinceAttack: number): boolean
	local limit = TrialData.Counter.Window + TrialData.Counter.Slack
	return sinceAttack >= -CMB_EPS and sinceAttack <= limit + CMB_EPS
end

-- Counter hit damage: normal chain damage times the counter multiplier, kept
-- to one decimal (10 -> 10.2, swing 3 20 -> 20.4, Hook 13 -> 13.3).
function TrialLogic.counterDamage(baseDamage: number, swingIndex: number): number
	local normal = TrialLogic.swingDamage(baseDamage, swingIndex)
	return math.floor(normal * TrialData.Counter.DamageMultiplier * 10 + 0.5) / 10
end

-- Every landed baton or hook hit removes the weapon's poise damage.
function TrialLogic.weaponPoiseDamage(): number
	return TrialData.Baton.PoiseDamage
end

-- Enemy poise pool and stagger time come from the enemy data table. The Warden
-- is a Loam with its own override in TrialData.TrialTwo.Warden.
function TrialLogic.enemyPoise(edef: any, warden: boolean?): number
	if warden == true then
		return TrialData.TrialTwo.Warden.Poise
	end
	return edef.Poise or 0
end

function TrialLogic.enemyPoiseRecovery(edef: any, warden: boolean?): number
	if warden == true then
		return TrialData.TrialTwo.Warden.PoiseRecovery
	end
	return edef.PoiseRecovery or 0
end

-- Remove poise and report whether the pool reached zero.
function TrialLogic.applyPoise(current: number, maxPoise: number, damage: number): (number, boolean)
	if maxPoise <= 0 then
		return 0, false
	end
	local next = math.max(0, current - math.max(0, damage))
	return next, next <= CMB_EPS
end

-- Decide what a poise break does. A future boss phase suppresses it, an
-- existing flare stun takes priority (no double stagger), and an existing
-- poise stagger keeps its timer instead of restarting.
function TrialLogic.poiseBreakAction(poise: number, stunLeft: number, staggerLeft: number, bossPhase: boolean?): string
	if poise > CMB_EPS then
		return "none"
	end
	if bossPhase == true then
		return "none"
	end
	if stunLeft > CMB_EPS then
		return "flare"
	end
	if staggerLeft > CMB_EPS then
		return "already"
	end
	return "stagger"
end

-- Full hit result: new poise, whether it broke, and the action to apply.
function TrialLogic.applyPoiseHit(
	current: number,
	maxPoise: number,
	damage: number,
	stunLeft: number,
	staggerLeft: number,
	bossPhase: boolean?
): (number, boolean, string)
	local next, broke = TrialLogic.applyPoise(current, maxPoise, damage)
	local action = if broke then TrialLogic.poiseBreakAction(next, stunLeft, staggerLeft, bossPhase) else "none"
	return next, broke, action
end

-- Round 116: one predicate for events that are a landed hit on an enemy.
function TrialLogic.isHitEvent(eventName: string): boolean
	local events = TrialData.Events
	return eventName == events.Hit
		or eventName == events.Kill
		or eventName == events.Counter
		or eventName == events.PoiseBreak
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

-- Search reward applied to a run bag. Pure: returns the next bag values.
function TrialLogic.applySpot(
	spot: any,
	bag: KioskBag,
	flares: number,
	hasHook: boolean,
	bonusBandages: number
): {
	bag: KioskBag,
	flares: number,
	hasHook: boolean,
	bonusBandages: number,
}
	local nextBag: KioskBag =
		{ bandage = bag.bandage, ironBaton = bag.ironBaton, signalFlare = bag.signalFlare == true }
	local nextFlares = flares
	local nextHook = hasHook
	local nextBonus = bonusBandages
	if spot.item == "hook" then
		nextHook = true
	elseif spot.item == "bandage" then
		nextBonus += math.max(0, math.floor(spot.amount or 1))
	elseif spot.item == "flare" then
		nextFlares += math.max(0, math.floor(spot.amount or 0))
	end
	return { bag = nextBag, flares = nextFlares, hasHook = nextHook, bonusBandages = nextBonus }
end

-- Purse on a clear: 150, plus 25 when every Bearer is still standing.
function TrialLogic.clearMarks(allStanding: boolean): number
	return TrialData.Purse + (if allStanding then TrialData.TeamBonus else 0)
end

function TrialLogic.trialTwoClearMarks(allStanding: boolean): number
	return TrialData.TrialTwo.Purse + (if allStanding then TrialData.TrialTwo.TeamBonus else 0)
end

-- Round 51: clear pay rule, same for both trials. A Bearer who joined within
-- the first quarter of the clock (67.5 s on Trial Two's 270 s, 22.5 s on Trial
-- One's 90 s) earns the clear. A later join clears with 0 Marks and no clear
-- count.
function TrialLogic.earnsClear(joinedAtElapsed: number, clockSeconds: number): boolean
	return joinedAtElapsed <= clockSeconds * 0.25
end

-- Clear reward for either trial, selected by the snapshot trial id.
function TrialLogic.clearReward(trialId: string?, allStanding: boolean): number
	if trialId == "trial-two" then
		return TrialLogic.trialTwoClearMarks(allStanding)
	end
	if trialId == "trial-three" then
		return TrialThreeRules.clearReward(allStanding)
	end
	return TrialLogic.clearMarks(allStanding)
end

-- Round 52: Even Span rule. Count = standing Bearers on the span plus lit
-- second shadows (0 or 1). An even count of 2 or more holds. An odd count asks
-- for one flare when one is available ("spendFlare"), or falls to the Toll
-- credit when it is not ("credit"). Nobody on the span: no rule ("none").
-- Every result is a hold or a credit, so the rule never blocks a crossing.
function TrialLogic.spanState(onSpan: number, shadows: number, flaresAvailable: boolean): string
	local bearers = math.max(0, math.floor(onSpan))
	if bearers <= 0 then
		return "none"
	end
	local count = bearers + math.clamp(math.floor(shadows), 0, 1)
	if count >= 2 and count % 2 == 0 then
		return "hold"
	end
	if flaresAvailable then
		return "spendFlare"
	end
	return "credit"
end

-- Round 52: Even Span Toll. The fare comes off the clear reward and the
-- reward never goes below 0. A zero toll pays the full reward.
function TrialLogic.tollReward(reward: number, toll: number): number
	local fare = math.max(0, math.floor(toll))
	return math.max(0, math.floor(reward) - fare)
end

-- First run: grant the starting purse once, so a bandage is affordable before wave 1.
function TrialLogic.claimStartingPurse(current: number, granted: boolean): (number, boolean)
	if granted then
		return clampInt(current, 0, MAX_MARKS), true
	end
	return clampInt(current + TrialData.StartingPurse, 0, MAX_MARKS), true
end

-- Trial Two starting purse: 60 Marks once, on the first Trial Two run only.
function TrialLogic.claimTrialTwoPurse(current: number, granted: boolean): (number, boolean)
	if granted then
		return clampInt(current, 0, MAX_MARKS), true
	end
	return clampInt(current + TrialData.TrialTwo.StartingPurse, 0, MAX_MARKS), true
end

-- Trial Two flare count: base 3, minus 1 pledged to the Patron, plus 1 Brass Flare.
function TrialLogic.trialTwoFlares(base: number, patronChoice: string, hasSignalFlare: boolean): number
	local pledged = if TrialLogic.hasPatronMark(patronChoice) then TrialData.TrialTwo.PatronCall.FlarePledge else 0
	local extra = if hasSignalFlare then 1 else 0
	return math.max(0, math.floor(base - pledged + extra))
end

-- Trial Two unlock gate: Step Through only exists on a cleared Trial One.
function TrialLogic.canStepThrough(trialId: string, phase: string, unlocked: boolean): boolean
	return trialId == "trial-one" and phase == "Clear" and unlocked == true
end

-- Menu Continue routes to Trial Two when it is unlocked, otherwise Trial One.
function TrialLogic.menuTrialId(unlocked: boolean): string
	return if unlocked then "trial-two" else "trial-one"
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
	return { bandage = 0, ironBaton = false, signalFlare = false }
end

function TrialLogic.canBuy(marks: number, itemId: string, bag: KioskBag): boolean
	local ok = TrialLogic.buy(marks, itemId, bag)
	return ok.ok
end

-- Buy one kiosk item. Pure: returns the new Marks and bag, never mutates.
function TrialLogic.buy(marks: number, itemId: string, bag: KioskBag): BuyResult
	local cleanMarks = math.max(0, math.floor(marks))
	local nextBag: KioskBag = {
		bandage = bag.bandage,
		ironBaton = bag.ironBaton,
		signalFlare = bag.signalFlare == true,
	}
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
	elseif itemId == TrialData.TrialTwo.Kiosk.SignalFlare.id then
		if nextBag.signalFlare == true then
			return { ok = false, reason = "owned", marks = cleanMarks, bag = nextBag }
		end
		price = TrialData.TrialTwo.Kiosk.SignalFlare.price
		if cleanMarks < price then
			return { ok = false, reason = "marks", marks = cleanMarks, bag = nextBag }
		end
		nextBag.signalFlare = true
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

local VALID_BEATS = { Wave1 = true, Wave2 = true, Wave3 = true, TrialClear = true, TrialTwoClear = true }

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
function TrialLogic.patronWatchLine(patronName: string, template: string?): string
	return (string.gsub(template or TrialData.PatronCall.WatchLine, "{name}", function()
		return patronName
	end))
end

-- ------------------------------------------------------------------ round 48: dodge and hit response

export type Bounds = { minX: number, maxX: number, minZ: number, maxZ: number }

local EPS = 1e-6

-- Flat direction for a dodge: the movement input when there is one, otherwise
-- a backstep away from where the Bearer faces. Returns nil when both are zero.
function TrialLogic.dodgeDirection(inputX: number, inputZ: number, lookX: number, lookZ: number): (number?, number?)
	local magnitude = math.sqrt(inputX * inputX + inputZ * inputZ)
	if magnitude > 0.12 then
		return inputX / magnitude, inputZ / magnitude
	end
	local lookLength = math.sqrt(lookX * lookX + lookZ * lookZ)
	if lookLength < 0.01 then
		return nil, nil
	end
	return -lookX / lookLength, -lookZ / lookLength
end

-- A dodge is ready when the cooldown from the last dodge start has run out.
-- Round 121 ST-01: cooldown may be passed per trial (Recovery steps); the
-- default stays the base 0.90 s.
function TrialLogic.canDodge(lastDodgeAt: number, now: number, cooldown: number?): boolean
	local wait = if typeof(cooldown) == "number" and math.isfinite(cooldown) then cooldown else TrialData.Dodge.Cooldown
	return now - lastDodgeAt >= wait - EPS
end

-- Round 130: dodge fatigue. True while the winded timer is still running.
function TrialLogic.dodgeWinded(windedUntil: number, now: number): boolean
	return now < windedUntil - EPS
end

-- Cooldown after a winded row, scaled by any Recovery steps through the
-- base cooldown ratio.
function TrialLogic.fatigueCooldown(baseCooldown: number): number
	local ratio = TrialData.Dodge.FatigueCooldown / TrialData.Dodge.Cooldown
	return baseCooldown * ratio
end

-- The real cooldown from the last dodge start: fatigue while winded, else base.
function TrialLogic.effectiveDodgeCooldown(baseCooldown: number, windedUntil: number, now: number): number
	if TrialLogic.dodgeWinded(windedUntil, now) then
		return TrialLogic.fatigueCooldown(baseCooldown)
	end
	return baseCooldown
end

-- Row count after a dodge starts at now: reset to 1 after a ChainGap, else +1.
function TrialLogic.dodgeChainAfter(chain: number, lastDodgeAt: number, now: number): number
	if now - lastDodgeAt > TrialData.Dodge.ChainGap + EPS then
		return 1
	end
	return math.max(0, chain) + 1
end

-- After a dodge starts: return the new row count and winded timer. The third
-- quick dodge in a row starts the winded timer; any dodge while winded keeps
-- it running, so a rest of WindedSeconds clears it.
function TrialLogic.afterDodge(chain: number, windedUntil: number, lastDodgeAt: number, now: number): (number, number)
	local nextChain = TrialLogic.dodgeChainAfter(chain, lastDodgeAt, now)
	local nextWindedUntil = windedUntil
	if nextChain >= TrialData.Dodge.ChainLimit or windedUntil > now then
		nextWindedUntil = math.max(windedUntil, now + TrialData.Dodge.WindedSeconds)
	end
	return nextChain, nextWindedUntil
end

-- True while the dodge travel or its recovery is still running: no swing and
-- no second dodge (the cooldown is longer than both).
function TrialLogic.dodgeBusy(dodgeStartedAt: number, now: number): boolean
	return now - dodgeStartedAt < TrialData.Dodge.Duration + TrialData.Dodge.Recovery - EPS
end

-- True inside the i-frame window: enemy hits miss the Bearer.
function TrialLogic.dodgeInvulnerable(dodgeStartedAt: number, now: number): boolean
	local elapsed = now - dodgeStartedAt
	return elapsed >= TrialData.Dodge.IFrameStart - EPS and elapsed <= TrialData.Dodge.IFrameEnd + EPS
end

-- Travel for a dodge given the clear distance ahead: zero when the space is
-- tighter than MinDistance (fails cleanly), otherwise the full step or what fits.
function TrialLogic.dodgeTravel(clearDistance: number): number
	if clearDistance < TrialData.Dodge.MinDistance then
		return 0
	end
	return math.min(TrialData.Dodge.Distance, clearDistance)
end

-- Travel for a knockback push given the clear distance behind the Bearer.
function TrialLogic.knockbackTravel(push: number, clearDistance: number): number
	return math.max(0, math.min(push, clearDistance))
end

-- Distance an enemy kind wants to push the Bearer on a landed hit.
function TrialLogic.knockbackDistance(kind: string): number
	local value = (TrialData.Knockback :: any)[kind]
	return if typeof(value) == "number" then value else TrialData.Knockback.Moth
end

-- Age the knockback budget by elapsed seconds. The used budget clears once
-- the window runs out.
function TrialLogic.knockbackDecay(used: number, windowLeft: number, elapsed: number): (number, number)
	local left = math.max(0, windowLeft - math.max(0, elapsed))
	if left <= EPS then
		return 0, 0
	end
	return math.max(0, used), left
end

-- Spend the knockback budget: returns the push allowed now (never past Cap),
-- the new used budget and the new window. Two hits in the same frame share the
-- one cap, so the second push is cut to what is left.
function TrialLogic.knockbackPush(used: number, windowLeft: number, wanted: number): (number, number, number)
	local spent = if windowLeft <= EPS then 0 else math.max(0, used)
	local allowed = math.max(0, math.min(math.max(0, wanted), TrialData.Knockback.Cap - spent))
	if allowed <= EPS then
		return 0, spent, windowLeft
	end
	return allowed, spent + allowed, TrialData.Knockback.Window
end

-- True while a landed hit's recovery window is still open: further hits are
-- absorbed so a run of hits cannot chain.
function TrialLogic.hurtRecovering(hurtUntil: number, now: number): boolean
	return now < hurtUntil - EPS
end

-- Clear distance to the room edge along a flat direction, keeping margin from
-- every wall. Zero when already at the edge.
function TrialLogic.boundsRoom(x: number, z: number, dirX: number, dirZ: number, bounds: Bounds, margin: number): number
	local room = math.huge
	if dirX > EPS then
		room = math.min(room, (bounds.maxX - margin - x) / dirX)
	elseif dirX < -EPS then
		room = math.min(room, (bounds.minX + margin - x) / dirX)
	end
	if dirZ > EPS then
		room = math.min(room, (bounds.maxZ - margin - z) / dirZ)
	elseif dirZ < -EPS then
		room = math.min(room, (bounds.minZ + margin - z) / dirZ)
	end
	if room == math.huge then
		return 0
	end
	return math.max(0, room)
end

return TrialLogic
