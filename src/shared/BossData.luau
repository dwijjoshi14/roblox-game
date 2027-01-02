--!strict
--[[
	BossData.luau (shared, pure)
	Round 126 BOS-01: The Conductor, the first real boss.

	The Conductor closes Trial Three "The Lamp Floor". He is a person, once a
	Bearer, now the Line's conductor: calm in phase 1, calling the line in
	phase 2, coat off and not calm in phase 3. Every attack uses the trial's
	arc, line and hollow ring language in cold blue.

	All numbers live here so the server, the client rig and the Lune specs read
	one table. The server decides the numbers from the room seats; the client
	never sends health, phase, damage or seat count.
--]]

local GiftData = if script ~= nil then require(script.Parent.GiftData) else require("./GiftData")

export type SeatProfile = {
	seats: number,
	health: number,
	damageMult: number,
}
export type AttackDef = {
	id: string,
	name: string,
	kind: string, -- "arc" | "line" | "ring"
	tell: number,
	recovery: number,
	damage: number,
	range: number?,
	angle: number?,
	length: number?,
	halfWidth: number?,
	radius: number?,
	counterable: boolean?,
	targeted: boolean?,
	long: boolean?,
	ringSlow: boolean?,
	sound: string?,
}
export type PhaseDef = {
	id: number,
	name: string,
	line: string,
	musicCue: string,
	attacks: { string },
	moveSpeed: number,
	cadence: number,
	coatOff: boolean?,
}

local BossData = {}

BossData.Id = "conductor"
BossData.Name = "THE CONDUCTOR"
BossData.Title = "THE CONDUCTOR"
BossData.MinLead = 0.35 -- every lethal tell must last at least this long
BossData.PhoneLead = 0.55 -- shortest tell used, still readable on a phone
BossData.EnterSeconds = 1.6
BossData.MoveStopRange = 6.5
BossData.Phase2At = 2 / 3
BossData.Phase3At = 1 / 3
BossData.DeathBeat = "The Conductor fell. The Line runs quiet."

-- Health and attack damage scale from the seats in the room (1, 2 or 4).
-- Three seats sit between two and four. Tells never get shorter with seats.
BossData.SeatProfiles = {
	[1] = { seats = 1, health = 600, damageMult = 1.0 },
	[2] = { seats = 2, health = 900, damageMult = 1.15 },
	[3] = { seats = 3, health = 1200, damageMult = 1.3 },
	[4] = { seats = 4, health = 1500, damageMult = 1.45 },
} :: { [number]: SeatProfile }

function BossData.seatCount(raw: number): number
	if typeof(raw) ~= "number" or not math.isfinite(raw) then
		return 1
	end
	return math.clamp(math.floor(raw + 0.5), 1, 4)
end

function BossData.profileForSeats(seats: number): SeatProfile
	return BossData.SeatProfiles[BossData.seatCount(seats)]
end

function BossData.healthForSeats(seats: number): number
	return BossData.profileForSeats(seats).health
end

function BossData.damageForSeats(baseDamage: number, seats: number): number
	local clean = if typeof(baseDamage) == "number" and math.isfinite(baseDamage) then math.max(0, baseDamage) else 0
	local mult = BossData.profileForSeats(seats).damageMult
	return math.max(1, math.floor(clean * mult + 0.5))
end

function BossData.damageFor(attackId: string, seats: number): number
	local attack = BossData.Attacks[attackId]
	if attack == nil then
		return 0
	end
	return BossData.damageForSeats(attack.damage, seats)
end

-- Phase thresholds: 1 above 2/3 health, 2 from 2/3 down to 1/3, 3 below 1/3.
function BossData.phaseForHealth(hp: number, maxHp: number): number
	local maxValue = math.max(1, maxHp)
	if hp <= math.floor(maxValue / 3 + 1e-9) then
		return 3
	elseif hp <= math.floor(maxValue * 2 / 3 + 1e-9) then
		return 2
	end
	return 1
end

-- The lowest HP a Last Train hit may leave in the current phase. It cannot
-- finish a phase: phase 1 stops one point above the phase 2 line, phase 2
-- stops one point above the phase 3 line, and phase 3 stops at 1 HP.
function BossData.phaseFloorHp(maxHp: number, phase: number): number
	local maxValue = math.max(1, maxHp)
	if phase <= 1 then
		return math.floor(maxValue * 2 / 3 + 1e-9) + 1
	elseif phase == 2 then
		return math.floor(maxValue / 3 + 1e-9) + 1
	end
	return 1
end

-- Phase definitions and their music cues (played through AudioDirector and the
-- round 124 AudioMixer Music channel). Each phase has its own tells.
BossData.Phases = {
	[1] = {
		id = 1,
		name = "READING",
		line = "The Conductor reads you. The baton taps once.",
		musicCue = "MUS_Conductor_Read",
		attacks = { "read_arc", "read_line" },
		moveSpeed = 5.0,
		cadence = 0.85,
		coatOff = false,
	},
	[2] = {
		id = 2,
		name = "CALLING THE LINE",
		line = "The Conductor calls the line. Dodge twice in 3 s and the line cuts.",
		musicCue = "MUS_Conductor_Call",
		attacks = { "call_arc", "held_ring", "read_line" },
		moveSpeed = 5.8,
		cadence = 0.65,
		coatOff = false,
	},
	[3] = {
		id = 3,
		name = "DEPARTURE",
		line = "The coat comes off. Dodge twice in 3 s and the line cuts.",
		musicCue = "MUS_Conductor_Finale",
		attacks = { "frayed_arc", "last_call", "departure_ring" },
		moveSpeed = 7.0,
		-- Round 134: 0.4 -> 0.3 s. The finale beats 25% faster; the balance
		-- model moved the average FirstTimer clear from 19.2% to 30.2%.
		cadence = 0.3,
		coatOff = true,
	},
} :: { [number]: PhaseDef }

-- Attack table. Every lethal tell is at least 0.35 s; the shortest used is
-- 0.55 s. "held_ring" and "departure_ring" are the long telegraphs that a
-- Lantern Ring slows. "read_line", "last_call" (and phase 2 "read_line") are
-- targeted lines that one False Light decoy can eat.
BossData.Attacks = {
	read_arc = {
		id = "read_arc",
		name = "Reading Arc",
		kind = "arc",
		tell = 0.75,
		recovery = 0.85,
		damage = 14,
		range = 7.5,
		angle = 140,
		counterable = true,
		sound = "SFX_Swing_01",
	},
	read_line = {
		id = "read_line",
		name = "Reading Line",
		kind = "line",
		tell = 0.85,
		recovery = 0.9,
		damage = 16,
		length = 16,
		halfWidth = 1.6,
		targeted = true,
		sound = "CUT_SFX_Power_Down",
	},
	call_arc = {
		id = "call_arc",
		name = "Call Arc",
		kind = "arc",
		tell = 0.8,
		recovery = 0.8,
		damage = 17,
		range = 8.5,
		angle = 165,
		counterable = true,
		sound = "SFX_Swing_01",
	},
	held_ring = {
		id = "held_ring",
		name = "Held Note",
		kind = "ring",
		tell = 1.6,
		recovery = 1.1,
		damage = 22,
		radius = 8.5,
		long = true,
		ringSlow = true,
		sound = "CUT_SFX_Crack",
	},
	frayed_arc = {
		id = "frayed_arc",
		name = "Frayed Arc",
		kind = "arc",
		tell = 0.55,
		recovery = 0.55,
		damage = 20,
		range = 8.5,
		angle = 180,
		counterable = true,
		sound = "SFX_Swing_01",
	},
	last_call = {
		id = "last_call",
		name = "Last Call",
		kind = "line",
		tell = 0.65,
		recovery = 0.6,
		damage = 20,
		length = 18,
		halfWidth = 1.8,
		targeted = true,
		sound = "CUT_SFX_Power_Down",
	},
	departure_ring = {
		id = "departure_ring",
		name = "Departure Ring",
		kind = "ring",
		tell = 1.2,
		recovery = 0.85,
		damage = 26,
		radius = 10.5,
		long = true,
		ringSlow = true,
		sound = "CUT_SFX_Crack",
	},
} :: { [string]: AttackDef }

function BossData.attackFor(phase: number, index: number): AttackDef?
	local def = BossData.Phases[math.clamp(math.floor(phase), 1, 3)]
	if def == nil or #def.attacks == 0 then
		return nil
	end
	local slot = ((math.max(1, math.floor(index)) - 1) % #def.attacks) + 1
	return BossData.Attacks[def.attacks[slot]]
end

function BossData.attack(attackId: string): AttackDef?
	return BossData.Attacks[attackId]
end

-- Lantern Ring uses the live gift row's slow ratio (25%). The boss ticks its
-- windup and movement at (1 - slow), so a 1.6 s Held Note telegraph becomes
-- 1.6 / 0.75 = 2.133 s inside the gold ring. Numbers, not text.
function BossData.ringSlowRatio(): number
	local effect: any = GiftData.Gifts.lamplighter.active.effect
	local slow = if typeof(effect.slow) == "number" then effect.slow else 0.25
	return math.clamp(slow, 0, 0.9)
end

function BossData.callSpeed(slowed: boolean): number
	if not slowed then
		return 1
	end
	return 1 - BossData.ringSlowRatio()
end

function BossData.windupSeconds(attackId: string, slowed: boolean): number
	local attack = BossData.Attacks[attackId]
	if attack == nil then
		return 0
	end
	local tell = math.max(BossData.MinLead, attack.tell)
	if slowed and attack.ringSlow == true then
		return tell / BossData.callSpeed(true)
	end
	return tell
end

export type RingZone = { x: number, z: number, radius: number, slow: number?, endsAt: number }
export type Decoy = { id: number, x: number, z: number, untilAt: number }

-- Highest slow from any live Lantern Ring that contains the boss point.
function BossData.slowAt(bossX: number, bossZ: number, rings: { RingZone }?, now: number): number
	if rings == nil then
		return 0
	end
	local best = 0
	for _, ring in rings do
		if now < ring.endsAt then
			local dx = bossX - ring.x
			local dz = bossZ - ring.z
			if math.sqrt(dx * dx + dz * dz) <= ring.radius then
				local slow = if typeof(ring.slow) == "number" and ring.slow > 0
					then ring.slow
					else BossData.ringSlowRatio()
				if slow > best then
					best = slow
				end
			end
		end
	end
	return best
end

-- False Light: one targeted line is eaten by the nearest live decoy within
-- the gift's LureRadius of the boss or of the target. The server consumes that
-- decoy (sets its expiry to 0) so it eats exactly one line.
function BossData.lineDecoy(
	bossX: number,
	bossZ: number,
	targetX: number,
	targetZ: number,
	decoys: { Decoy },
	now: number
): Decoy?
	return GiftData.pickDecoy(bossX, bossZ, decoys, now) or GiftData.pickDecoy(targetX, targetZ, decoys, now)
end

-- Last Train: 4x damage normally, 6x in phase 3 (4 x 1.5), a longer stagger
-- in phase 3 (2.0 s vs 0.8 s), and it never finishes a phase or kills.
BossData.LastTrain = {
	PhaseThreeMultiplier = 1.5,
	StaggerSeconds = 0.8,
	PhaseThreeStaggerSeconds = 2.0,
	MaxHeight = GiftData.LastTrain.MaxHeight,
}

BossData.SwingCounter = 1.5

function BossData.lastTrainDamage(weaponBase: number, phase: number): number
	local effect: any = GiftData.Gifts.lamplighter.ultimate.effect
	local multiplier = if typeof(effect.damageMultiplier) == "number" then effect.damageMultiplier else 4
	if phase >= 3 then
		multiplier *= BossData.LastTrain.PhaseThreeMultiplier
	end
	return math.max(1, math.floor(math.max(0, weaponBase) * multiplier + 0.5))
end

function BossData.lastTrainHp(hp: number, maxHp: number, phase: number, damage: number): number
	local floorHp = BossData.phaseFloorHp(maxHp, phase)
	if phase >= 3 then
		-- Phase 3 cannot be ended by Last Train either: clamp to 1 HP.
		floorHp = 1
	end
	return math.max(floorHp, hp - math.max(0, damage))
end

function BossData.lastTrainStagger(phase: number): number
	if phase >= 3 then
		return BossData.LastTrain.PhaseThreeStaggerSeconds
	end
	return BossData.LastTrain.StaggerSeconds
end

-- Client rig and telegraph budget. Round 127 ART-01: the Conductor is a
-- compact rig of 14 Blender MeshParts (no skinned mesh), 13 flat attack tell
-- parts (4 arc, 8 ring, 1 line), ONE cold baton light, one cold-rim Highlight,
-- no emitter and no beam. Round 136 adds one flat cut-line mark part, for 14
-- tell parts. With the worst Trial Three wave (140 parts including the 60-part
-- static set) the total is 168, inside the 170 arena cap.
BossData.Rig = {
	BodyParts = 14,
	TellParts = 14,
	ArcTellParts = 4,
	RingTellParts = 8,
	LineTellParts = 1,
	LineCutTellParts = 1,
	Lights = 1,
	Emitters = 0,
	Beams = 0,
	Skinned = false,
	RigKind = "compact",
	MeshSet = "Conductor",
	MeshTriangles = 12668,
}

BossData.Budget = {
	Parts = BossData.Rig.BodyParts + BossData.Rig.TellParts,
	ArenaPartsCap = 170,
	Lights = BossData.Rig.Lights,
	Emitters = BossData.Rig.Emitters,
	Beams = BossData.Rig.Beams,
	FullWaveParts = 140,
}

BossData.PhaseCues = {
	BossData.Phases[1].musicCue,
	BossData.Phases[2].musicCue,
	BossData.Phases[3].musicCue,
}

-- Round 136: The Cut Line. In phase 2 and 3 every dodge leaves a cold blue
-- line mark on the floor for Window seconds. A second dodge while the mark is
-- live cuts that Bearer for Damage (scaled by room seats). The mark is a
-- warning, not a safe zone: the Conductor keeps the line and the floor.
BossData.LineCut = {
	PhaseFrom = 2,
	Window = 3.0,
	Damage = 38,
	MarkLength = 12.0,
	MarkHalfWidth = 2.4,
	CutFlashSeconds = 0.35,
	HudMarked = "LINE MARKED",
	HudCut = "LINE CUT",
}

function BossData.lineCutActive(phase: number): boolean
	return phase >= BossData.LineCut.PhaseFrom
end

function BossData.lineCutDamage(seats: number): number
	return BossData.damageForSeats(BossData.LineCut.Damage, seats)
end

return BossData
