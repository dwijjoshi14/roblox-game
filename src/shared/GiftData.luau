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
			effect = { hits = 3, repeatRatio = 0.5, markDropsOnHit = true },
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
}

-- Server-side cast check. Returns (ok, reason). reason is "" when the cast is
-- allowed, or "state", "patron", "gift", "cooldown" or "charge".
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
	local cooldownLeft = if typeof(state.cooldownLeft) == "number" and math.isfinite(state.cooldownLeft)
		then state.cooldownLeft
		else 0
	if cooldownLeft > 0 then
		return false, "cooldown"
	end
	local charge = if typeof(state.charge) == "number" and math.isfinite(state.charge) then state.charge else 0
	if charge < active.cost then
		return false, "charge"
	end
	return true, ""
end

export type Ring = {
	x: number,
	z: number,
	radius: number,
	slow: number,
	untilAt: number,
}

-- Speed multiplier for an enemy at x, z against a list of active rings. Mild
-- slow is 25% while inside; rings never stack, one applies.
function GiftData.speedScale(rings: { Ring }, x: number, z: number, now: number): number
	for _, ring in rings do
		if now < ring.untilAt then
			local dx = x - ring.x
			local dz = z - ring.z
			if dx * dx + dz * dz <= ring.radius * ring.radius then
				return 1 - math.clamp(ring.slow, 0, 1)
			end
		end
	end
	return 1
end

return GiftData
