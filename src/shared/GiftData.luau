--!strict
--[[
	GiftData.luau (shared, pure)
	Round 122 GFT-01: Charge, the three Patron picks and every gift from the
	Gifts table as data. No Roblox globals, so Lune tests every number and rule.

	Charge: 0..100 on the server. Landed baton hit +6, kill +10, counter +25.
	It drains nothing on its own; a cast spends the gift's charge cost.

	Patrons: only Lamplighter, Tallyman and Moth are valid picks. The saved pick
	is "none" by default, which means no active gift and normal play.

	Each Patron has one active, one passive and one ultimate. The table in
	docs/roadmap/FREEBUFF_MASTER_ROADMAP.md lists one ultimate (Last Train);
	Closing Account (Tallyman) and Bright Hour (Moth) fill the other two
	ultimate slots so every Patron has all three rows ready for later rounds.

	Strain is NOT wired this round. Its numbers and the place it hooks in are
	recorded in GiftData.Strain below and in the comment in server/Trial/Combat
	handleGift after a successful active cast.
--]]

export type Gift = {
	id: string,
	name: string,
	patron: string,
	type: string, -- "active" | "passive" | "ultimate"
	cost: number, -- Charge cost (0 for passives)
	cooldown: number, -- seconds (0 for passives)
	effect: { [string]: number | boolean },
	fx: string, -- FxData recipe name
	soundId: string, -- existing uploaded audio asset id
	soundCue: string, -- existing AudioData cue name
	humSoundId: string?, -- optional sustained hum id (Lantern Ring)
	summary: string, -- one plain line for the hub gift slot
	fromTable: boolean,
}

local GiftData = {}

GiftData.Charge = table.freeze({
	Max = 100,
	OnHit = 6,
	OnKill = 10,
	OnCounter = 25,
})

GiftData.PatronIds = table.freeze({ "lamplighter", "tallyman", "moth" })
GiftData.PatronPickIds = table.freeze({ "none", "lamplighter", "tallyman", "moth" })
GiftData.PatronNames = table.freeze({
	none = "None",
	lamplighter = "Lamplighter",
	tallyman = "Tallyman",
	moth = "Moth",
})

-- Strain (proposal, next round): each successful active cast adds 1 Strain.
-- At 4, the Watchers intervene with one extra cold blue enemy that falls after
-- 20 s without use. Enabled stays false until that round ships.
GiftData.Strain = table.freeze({
	Enabled = false,
	PerActiveCast = 1,
	Threshold = 4,
	EnemyLifeSeconds = 20,
})

-- Round 123 GFT-01 part 2: geometry and tuning that is not a cost or a cooldown.
-- Every damage, duration, slow and charge number still comes from the gift
-- row above; these only shape where a server-owned effect reaches.
GiftData.WarmReturn = table.freeze({
	AllyRange = 16,
})
GiftData.Compound = table.freeze({
	StartSeconds = 0,
})
GiftData.RedEntry = table.freeze({
	Range = 12,
	ArcDegrees = 150,
})
GiftData.FalseLight = table.freeze({
	ThrowDistance = 4,
	LureRadius = 12,
	EdgeMargin = 1.4,
})
GiftData.DustStep = table.freeze({
	Radius = 3,
})
GiftData.LastTrain = table.freeze({
	Length = 30,
	HalfWidth = 2.2,
	StaggerMin = 0.8,
	MaxHeight = 6,
})

GiftData.Gifts = {
	lamplighter = {
		active = {
			id = "lantern_ring",
			name = "Lantern Ring",
			patron = "lamplighter",
			type = "active",
			cost = 40,
			cooldown = 14,
			effect = { duration = 4, radius = 4, slow = 0.25, damage = 0 },
			fx = "LanternRing",
			soundId = "107552034194845",
			soundCue = "CUT_SFX_PA_Chime",
			humSoundId = "104807740138600",
			summary = "Plant a gold ring at your feet. Enemies inside slow 25% for 4 s.",
			fromTable = true,
		},
		passive = {
			id = "warm_return",
			name = "Warm Return",
			patron = "lamplighter",
			type = "passive",
			cost = 0,
			cooldown = 0,
			effect = { allyBandageSpeedup = 0.4 },
			fx = "WarmReturn",
			soundId = "126793123862168",
			soundCue = "SFX_Sys_Reward_01",
			summary = "Bandaging an ally is 40% faster.",
			fromTable = true,
		},
		ultimate = {
			id = "last_train",
			name = "Last Train",
			patron = "lamplighter",
			type = "ultimate",
			cost = 100,
			cooldown = 0,
			effect = {
				oncePerRun = true,
				windUp = 0.6,
				damageMultiplier = 4,
				staggersLane = true,
				cannotFinishBossPhase = true,
			},
			fx = "LastTrain",
			soundId = "119313644191369",
			soundCue = "CUT_SFX_Tunnel_Rush",
			summary = "Call a spectral carriage down one lane. Staggers all, 4x damage.",
			fromTable = true,
		},
	},
	tallyman = {
		active = {
			id = "red_entry",
			name = "Red Entry",
			patron = "tallyman",
			type = "active",
			cost = 50,
			cooldown = 12,
			effect = { hits = 3, repeatRatio = 0.5 },
			fx = "RedEntry",
			soundId = "96311550524296",
			soundCue = "CUT_SFX_Window_Type",
			summary = "Mark one target. Three hits repeat 50% of their damage.",
			fromTable = true,
		},
		passive = {
			id = "compound_interest",
			name = "Compound Interest",
			patron = "tallyman",
			type = "passive",
			cost = 0,
			cooldown = 0,
			effect = { interval = 8, bonusPerTick = 0.05, maxBonus = 0.25 },
			fx = "CompoundInterest",
			soundId = "138710065999510",
			soundCue = "UI_Click",
			summary = "Every 8 s unhit adds +5% damage, up to +25%. Damage resets it.",
			fromTable = true,
		},
		ultimate = {
			id = "closing_account",
			name = "Closing Account",
			patron = "tallyman",
			type = "ultimate",
			cost = 100,
			cooldown = 0,
			effect = { oncePerRun = true, damageMultiplier = 2, stagger = 1.5 },
			fx = "ClosingAccount",
			soundId = "123733201769741",
			soundCue = "CUT_SFX_Crack",
			summary = "Close every open entry: marked enemies stagger and take 2x damage.",
			fromTable = false,
		},
	},
	moth = {
		active = {
			id = "false_light",
			name = "False Light",
			patron = "moth",
			type = "active",
			cost = 35,
			cooldown = 16,
			effect = { duration = 3, lures = true, staggerOnEnd = true },
			fx = "FalseLight",
			soundId = "107846615294313",
			soundCue = "SFX_Moth_Wings",
			summary = "Throw a flickering decoy for 3 s that pulls enemies in.",
			fromTable = true,
		},
		passive = {
			id = "dust_step",
			name = "Dust Step",
			patron = "moth",
			type = "passive",
			cost = 0,
			cooldown = 0,
			effect = { slow = 0.2, slowDuration = 1, puffs = 6 },
			fx = "DustStep",
			soundId = "95640847714045",
			soundCue = "SFX_Swing_01",
			summary = "A dodge leaves dust that slows enemies 20% for 1 s.",
			fromTable = true,
		},
		ultimate = {
			id = "bright_hour",
			name = "Bright Hour",
			patron = "moth",
			type = "ultimate",
			cost = 100,
			cooldown = 0,
			effect = { oncePerRun = true, duration = 4, stagger = 2 },
			fx = "BrightHour",
			soundId = "107846615294313",
			soundCue = "SFX_Moth_Wings",
			summary = "Light the whole stage: every enemy is lured and staggered for 2 s.",
			fromTable = false,
		},
	},
}

-- ------------------------------------------------------------ pure rules

function GiftData.normalizePick(value: unknown): string
	if typeof(value) == "string" then
		for _, id in GiftData.PatronPickIds do
			if value == id then
				return id
			end
		end
	end
	return "none"
end

function GiftData.hasPatron(patronPick: string?): boolean
	local pick = GiftData.normalizePick(patronPick)
	return pick ~= "none"
end

function GiftData.activeFor(patronPick: string?): Gift?
	local pick = GiftData.normalizePick(patronPick)
	if pick == "none" then
		return nil
	end
	local row = GiftData.Gifts[pick]
	if row == nil then
		return nil
	end
	return row.active
end

function GiftData.ultimateFor(patronPick: string?): Gift?
	local pick = GiftData.normalizePick(patronPick)
	if pick == "none" then
		return nil
	end
	local row = GiftData.Gifts[pick]
	if row == nil then
		return nil
	end
	return row.ultimate
end

function GiftData.passiveFor(patronPick: string?): Gift?
	local pick = GiftData.normalizePick(patronPick)
	if pick == "none" then
		return nil
	end
	local row = GiftData.Gifts[pick]
	if row == nil then
		return nil
	end
	return row.passive
end

function GiftData.find(giftId: string?): Gift?
	if typeof(giftId) ~= "string" or giftId == "" then
		return nil
	end
	for _, row in GiftData.Gifts do
		for _, slot in { "active", "passive", "ultimate" } do
			local gift = (row :: any)[slot]
			if gift ~= nil and gift.id == giftId then
				return gift
			end
		end
	end
	return nil
end

-- Add Charge for one landed event. Cap at 100.
function GiftData.addCharge(current: number, reason: string): number
	local gain = 0
	if reason == "hit" then
		gain = GiftData.Charge.OnHit
	elseif reason == "kill" then
		gain = GiftData.Charge.OnKill
	elseif reason == "counter" then
		gain = GiftData.Charge.OnCounter
	end
	local base = if typeof(current) == "number" and math.isfinite(current) then current else 0
	return math.clamp(math.floor(base + gain + 0.5), 0, GiftData.Charge.Max)
end

function GiftData.spendCharge(current: number, cost: number): number
	local base = if typeof(current) == "number" and math.isfinite(current) then current else 0
	local spend = if typeof(cost) == "number" and math.isfinite(cost) then math.max(0, cost) else 0
	return math.clamp(base - spend, 0, GiftData.Charge.Max)
end

export type CastState = {
	phase: string?,
	patronPick: string?,
	equippedGift: string?,
	charge: number?,
	cooldownLeft: number?,
	ultimateUsed: boolean?,
}

local function cleanNumber(value: unknown, fallback: number): number
	if typeof(value) == "number" and math.isfinite(value) then
		return value
	end
	return fallback
end

-- One Gift input picks the Patron's ultimate at full Charge when that ultimate
-- is a real table row (Last Train). Placeholder ultimates never hijack the
-- button, and an already used ultimate still reports itself so the server can
-- refuse with reason "used" instead of silently falling back to the active.
function GiftData.castGiftFor(patronPick: string?, charge: number?): Gift?
	local active = GiftData.activeFor(patronPick)
	if active == nil then
		return nil
	end
	local ultimate = GiftData.ultimateFor(patronPick)
	if ultimate ~= nil and ultimate.fromTable == true and cleanNumber(charge, 0) >= ultimate.cost then
		return ultimate
	end
	return active
end

function GiftData.isUltimate(giftId: string?): boolean
	local gift = GiftData.find(giftId)
	return gift ~= nil and gift.type == "ultimate"
end

-- Server-side cast check. Returns (ok, reason). reason is "" when the cast is
-- allowed, or "state", "patron", "gift", "used", "cooldown" or "charge".
function GiftData.canCast(state: CastState): (boolean, string)
	if state.phase ~= "Active" then
		return false, "state"
	end
	local pick = GiftData.normalizePick(state.patronPick)
	if pick == "none" then
		return false, "patron"
	end
	local active = GiftData.activeFor(pick)
	local equipped = if typeof(state.equippedGift) == "string" then state.equippedGift else ""
	if active == nil or equipped == "" or equipped ~= active.id then
		return false, "gift"
	end
	local charge = cleanNumber(state.charge, 0)
	local target = GiftData.castGiftFor(pick, charge) or active
	if target.type == "ultimate" then
		if state.ultimateUsed == true then
			return false, "used"
		end
	else
		local cooldownLeft = cleanNumber(state.cooldownLeft, 0)
		if cooldownLeft > 0 then
			return false, "cooldown"
		end
	end
	if charge < target.cost then
		return false, "charge"
	end
	return true, ""
end

-- Warm Return: bandaging an ally takes 40 percent less lockout. Only the
-- Lamplighter passive carries the speedup, and only when healing an ally.
function GiftData.bandageWait(baseSeconds: number, patronPick: string?, healingAlly: boolean): number
	local base = math.max(0, cleanNumber(baseSeconds, 0))
	if not healingAlly then
		return base
	end
	local passive = GiftData.passiveFor(patronPick)
	if passive == nil or passive.id ~= "warm_return" then
		return base
	end
	local speedup = math.clamp(cleanNumber(passive.effect.allyBandageSpeedup, 0), 0, 1)
	return math.max(0.01, base * (1 - speedup))
end

-- Compound Interest: +5% damage for every full 8 s unhit, capped at +25%.
function GiftData.compoundBonus(secondsUnhit: number, effect: { [string]: number | boolean }?): number
	local row = GiftData.Gifts.tallyman.passive
	local data = if effect ~= nil then effect else row.effect
	local interval = math.max(0.01, cleanNumber(data.interval, 8))
	local perTick = cleanNumber(data.bonusPerTick, 0.05)
	local maxBonus = cleanNumber(data.maxBonus, 0.25)
	local seconds = math.max(0, cleanNumber(secondsUnhit, 0))
	local ticks = math.floor(seconds / interval + 1e-9)
	return math.clamp(ticks * perTick, 0, maxBonus)
end

function GiftData.compoundStacks(secondsUnhit: number, effect: { [string]: number | boolean }?): number
	local row = GiftData.Gifts.tallyman.passive
	local data = if effect ~= nil then effect else row.effect
	local interval = math.max(0.01, cleanNumber(data.interval, 8))
	local perTick = math.max(0.0001, cleanNumber(data.bonusPerTick, 0.05))
	local maxBonus = cleanNumber(data.maxBonus, 0.25)
	local seconds = math.max(0, cleanNumber(secondsUnhit, 0))
	local ticks = math.floor(seconds / interval + 1e-9)
	local cap = math.floor(maxBonus / perTick + 0.5)
	return math.min(cap, math.max(0, ticks))
end

function GiftData.compoundDamage(baseDamage: number, bonus: number): number
	local base = math.max(0, cleanNumber(baseDamage, 0))
	local mult = 1 + math.max(0, cleanNumber(bonus, 0))
	return math.floor(base * mult * 10 + 1e-9 + 0.5) / 10
end

-- Red Entry: next 3 landed Tallyman hits repeat half their damage onto the
-- marked target, rounded to one decimal like the rest of combat.
function GiftData.redEntryRepeat(damage: number, ratio: number?): number
	local effect = GiftData.Gifts.tallyman.active.effect
	local share = math.clamp(cleanNumber(if ratio ~= nil then ratio else effect.repeatRatio, 0.5), 0, 1)
	return math.floor(math.max(0, cleanNumber(damage, 0)) * share * 10 + 1e-9 + 0.5) / 10
end

function GiftData.inRedEntryArc(lookX: number, lookZ: number, dx: number, dz: number): boolean
	local lx, lz = cleanNumber(lookX, 0), cleanNumber(lookZ, 0)
	local x, z = cleanNumber(dx, 0), cleanNumber(dz, 0)
	local ll = math.sqrt(lx * lx + lz * lz)
	local dd = math.sqrt(x * x + z * z)
	if ll < 1e-6 or dd < 1e-6 then
		return true
	end
	local dot = (lx * x + lz * z) / (ll * dd)
	local half = math.rad(GiftData.RedEntry.ArcDegrees * 0.5)
	return dot >= math.cos(half) - 1e-6
end

export type MarkCandidate = { id: number, x: number, z: number }

function GiftData.pickRedEntryTarget(
	originX: number,
	originZ: number,
	lookX: number,
	lookZ: number,
	candidates: { MarkCandidate }
): MarkCandidate?
	local best: MarkCandidate? = nil
	local bestDist = math.huge
	local maxDist = GiftData.RedEntry.Range
	for _, candidate in candidates do
		local dx = candidate.x - originX
		local dz = candidate.z - originZ
		local dist = math.sqrt(dx * dx + dz * dz)
		if dist <= maxDist and dist < bestDist and GiftData.inRedEntryArc(lookX, lookZ, dx, dz) then
			bestDist = dist
			best = candidate
		end
	end
	return best
end

export type Bounds = { minX: number, maxX: number, minZ: number, maxZ: number }

-- False Light: the decoy lands four studs ahead of the server root and clamps
-- inside the room bounds with a small edge margin.
function GiftData.decoyPoint(
	rootX: number,
	rootZ: number,
	lookX: number,
	lookZ: number,
	bounds: Bounds?
): (number, number)
	local lx, lz = cleanNumber(lookX, 0), cleanNumber(lookZ, -1)
	local len = math.sqrt(lx * lx + lz * lz)
	if len < 1e-6 then
		lx, lz = 0, -1
	else
		lx, lz = lx / len, lz / len
	end
	local x = rootX + lx * GiftData.FalseLight.ThrowDistance
	local z = rootZ + lz * GiftData.FalseLight.ThrowDistance
	if bounds ~= nil then
		local margin = GiftData.FalseLight.EdgeMargin
		local minX = math.min(bounds.minX + margin, bounds.maxX - margin)
		local maxX = math.max(bounds.minX + margin, bounds.maxX - margin)
		local minZ = math.min(bounds.minZ + margin, bounds.maxZ - margin)
		local maxZ = math.max(bounds.minZ + margin, bounds.maxZ - margin)
		x = math.clamp(x, minX, maxX)
		z = math.clamp(z, minZ, maxZ)
	end
	return x, z
end

export type Decoy = { id: number, x: number, z: number, untilAt: number }

function GiftData.pickDecoy(x: number, z: number, decoys: { Decoy }, now: number): Decoy?
	local best: Decoy? = nil
	local bestDist = GiftData.FalseLight.LureRadius
	for _, decoy in decoys do
		if now < decoy.untilAt then
			local dx = x - decoy.x
			local dz = z - decoy.z
			local dist = math.sqrt(dx * dx + dz * dz)
			if dist <= bestDist then
				bestDist = dist
				best = decoy
			end
		end
	end
	return best
end

-- Last Train: one fixed lane from the server root along flat facing. Any
-- enemy inside the wide strip takes 4x weapon damage and staggers.
function GiftData.inLane(
	originX: number,
	originZ: number,
	dirX: number,
	dirZ: number,
	x: number,
	z: number,
	length: number?,
	halfWidth: number?
): boolean
	local dx, dz = cleanNumber(dirX, 0), cleanNumber(dirZ, -1)
	local len = math.sqrt(dx * dx + dz * dz)
	if len < 1e-6 then
		dx, dz = 0, -1
	else
		dx, dz = dx / len, dz / len
	end
	local rx = x - originX
	local rz = z - originZ
	local along = rx * dx + rz * dz
	local lateral = math.abs(rx * -dz + rz * dx)
	local laneLength = math.max(0, cleanNumber(if length ~= nil then length else GiftData.LastTrain.Length, 30))
	local laneHalf = math.max(0, cleanNumber(if halfWidth ~= nil then halfWidth else GiftData.LastTrain.HalfWidth, 2.2))
	return along >= -laneHalf and along <= laneLength and lateral <= laneHalf
end

function GiftData.laneDamage(baseDamage: number, multiplier: number?): number
	local effect = GiftData.Gifts.lamplighter.ultimate.effect
	local mult = math.max(0, cleanNumber(if multiplier ~= nil then multiplier else effect.damageMultiplier, 4))
	return math.floor(math.max(0, cleanNumber(baseDamage, 0)) * mult * 10 + 1e-9 + 0.5) / 10
end

export type Ring = {
	x: number,
	z: number,
	radius: number,
	slow: number,
	untilAt: number,
}

-- Speed multiplier for an enemy at x, z against the active rings (and optional
-- dust zones). Slows never stack: the strongest slow applies, so a 25% ring
-- plus a 20% dust zone still gives 0.75, never 0.60.
function GiftData.speedScale(rings: { Ring }, x: number, z: number, now: number, dustZones: { Ring }?): number
	local scale = 1
	for _, ring in rings do
		if now < ring.untilAt then
			local dx = x - ring.x
			local dz = z - ring.z
			if dx * dx + dz * dz <= ring.radius * ring.radius then
				scale = math.min(scale, 1 - math.clamp(ring.slow, 0, 1))
			end
		end
	end
	if dustZones ~= nil then
		for _, zone in dustZones do
			if now < zone.untilAt then
				local dx = x - zone.x
				local dz = z - zone.z
				if dx * dx + dz * dz <= zone.radius * zone.radius then
					scale = math.min(scale, 1 - math.clamp(zone.slow, 0, 1))
				end
			end
		end
	end
	return scale
end

return GiftData
