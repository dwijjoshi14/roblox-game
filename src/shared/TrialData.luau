--!strict
--[[
	TrialData.luau
	The single source of truth for Trial One: "Next Stop".
	Every number, line of text, kiosk price, Patron offer, sound cue name and
	Silt look value lives here. The server, the client HUD and the Lune specs
	all read from this table. Plain data only, so Lune can load it without Roblox.

	Design source: docs/design/scenario-one.md (section 3),
	docs/design/scenario-one-part2.md (section 4) and docs/sound-list.md.
--]]

export type SpawnItemDef = {
	kind: string,
	point: string,
	-- Round 53: true on the wave 3 Trial Two Loam at SpanEdge: the Warden.
	warden: boolean?,
	-- Round 135: Trial Two rework group id (1-4) for the exit gate.
	group: number?,
}

export type WaveDef = {
	at: number,
	count: number,
	name: string,
	-- true on Trial One's close call wave: the lamps gutter and a heavy step lands.
	closeCall: boolean?,
	spawn: { SpawnItemDef }?,
	extra: { SpawnItemDef }?,
}

export type KioskItem = {
	id: string,
	name: string,
	price: number,
	blurb: string,
}

export type PatronDef = {
	id: string,
	name: string,
	gift: string,
	term: string,
	debt: string,
}

local TextData = if script ~= nil then require(script.Parent:WaitForChild("TextData")) else require("./TextData")
local T = TextData.Trial

local TrialData = {}

TrialData.Id = "trial-one"
TrialData.Title = T.Title
TrialData.Station = T.Station

-- The trial set is built at the origin so default character spawns land on the platform.
TrialData.Site = { x = 0, y = 0, z = 0 }

-- Trial One carriage scale: the grand carriage is 1.24 longer, 1.20 taller and
-- 1.26 wider than the first build. TrialTrain scales every part, spawn, enemy
-- point, kiosk and bound by these numbers; TrialRide scales its curtain and
-- straps by the same ones. Interior: x -27.9..27.9, z -7.3..7.3, ceiling 8.58.
TrialData.TrainScale = { x = 1.24, y = 1.2, z = 1.26 }

TrialData.Clock = {
	Seconds = 90, -- 1:30, the ride through the tunnel to Pier Nine
	WarningSeconds = 20, -- final 20 seconds: hold the car to the end
}

TrialData.Health = {
	Max = 100,
}

TrialData.Baton = {
	Damage = 10,
	IronDamage = 15, -- 10 + 5 from the Iron Baton
	Cooldown = 0.6,
	Reach = 6,
	-- Round 116 CMB-02: every landed baton hit takes this much poise from the
	-- target. One value for all baton and hook hits; enemy tables hold the pool.
	PoiseDamage = 2,
	-- Round 47: three-hit chain. Swings 1 and 2 keep the 0.6 s spacing and the
	-- base damage. Swing 3 is the heavy overhead: 2x damage, 7.5 reach, 1.1 s
	-- recovery. One full chain is 4 base hits in 2.3 s (old single swing: 4 hits
	-- in 2.4 s). Balance: solo first-timer clear 50.4% (round 45: 50.3%).
	-- A press inside ChainWindow after the next swing opens chains on; a press
	-- after the window misses and resets to swing 1.
	ChainWindow = 0.30,
	Swings = {
		{ Cooldown = 0.6, Reach = 6, DamageScale = 1, Windup = 0.10, Strike = 0.08, Recover = 0.32 },
		{ Cooldown = 0.6, Reach = 6, DamageScale = 1, Windup = 0.08, Strike = 0.07, Recover = 0.22 },
		{ Cooldown = 1.1, Reach = 7.5, DamageScale = 2, Windup = 0.18, Strike = 0.12, Recover = 0.50 },
	},
	-- Round 115 CMB-01: facing, input buffer and dodge cancel. Swings 1 and 2
	-- face a target up to 140 degrees either side of the flat look vector; swing
	-- 3 widens that to 180 degrees. A press during recovery, or in the last
	-- 0.15 s before the next swing opens, is buffered once and fires on the next
	-- swing opening. BufferWindow is also the grace after that opening.
	FacingArc = 140,
	FacingArcHeavy = 180,
	BufferWindow = 0.15,
}

-- Round 116 CMB-02: counter window. A swing that starts 0 to 0.2 s after the
-- target's own attack begins counters; 0.1 s of clock slack lets a normal
-- connection still earn it (so the server accepts up to 0.3 s).
-- DamageMultiplier 1.02: a counter hit does more damage (10 -> 10.2, swing 3
-- 20 -> 20.4, Hook 13 -> 13.3) and reads through its own cue and mark. It stays
-- modest on purpose: higher multipliers cross the Hook + Loam 40-health two-hit
-- breakpoint and push the solo first-timer clear rate above the 45-55% band.
TrialData.Counter = {
	Window = 0.2,
	Slack = 0.1,
	DamageMultiplier = 1.02,
}

TrialData.Silt = {
	Health = 30,
	Damage = 9, -- wave 2 no longer kills a standing Bearer who brought one bandage
	Windup = 0.6,
	Cooldown = 2.0, -- longer recovery between hits; the kite route stays open (Speed 8 vs 16)
	Speed = 8, -- slow: a walking Bearer (16) can back away
	AttackRange = 3.2,
	Cap = 8, -- alive cap: 8 Loam = 64 parts, plus 56 static parts, is the 120 part cap
	TickSeconds = 0.1,
	-- Round 116 CMB-02: poise pool and stagger time after a break. Silt is easy
	-- to break: two baton hits at 2 poise damage each.
	Poise = 4,
	PoiseRecovery = 0.25,
}

-- Moth: the Gilded Moth's brood. Tunnel insects drawn to the warm carriage lamps.
-- They dart out of the vents, gaps and the luggage rack, with glowing pale eyes
-- that turn gold before a strike.
TrialData.Moth = {
	-- Round 114 (BAL-01): 20 -> 30 health. With the dodge model in place the
	-- solo first-timer clear rate was 73.1% at 20 health; at 30 health (3 hook
	-- hits, 3 baton swings, still 2 iron hits) it is 51.1%. Silt 30 and Loam 40
	-- are unchanged.
	Health = 30,
	-- Round 45: 7 -> 8 damage, 1.7 -> 1.6 s cooldown. The Moth only flies in
	-- Trial One, so this hardens that trial without touching Trial Two.
	Damage = 8,
	Windup = 0.5,
	Cooldown = 1.6,
	Speed = 11, -- faster than Silt, still slower than a walking Bearer (16)
	AttackRange = 3.0,
	-- Round 116 CMB-02: the light enemy has the smallest pool (3 poise) and
	-- breaks on the second baton hit, before its 30 health runs out.
	Poise = 3,
	PoiseRecovery = 0.2,
}

TrialData.Flare = {
	Count = 3,
	Radius = 15,
	StunSeconds = 3,
	LightKick = 1.5,
	LightFadeSeconds = 1.0,
	BurstSeconds = 0.22,
	ZoneFadeSeconds = 0.45,
	SmokePuffs = 14,
}

-- Trial budgets. The trial room spec fails when a worst-case wave of enemies
-- plus the trial set passes these numbers.
TrialData.Budget = {
	-- Round 6: the enemy rigs were rebuilt with real silhouettes (Silt 12 parts,
	-- Loam 16, Moth 11). The train set paid 10 parts towards it (bogie wheels
	-- 8 -> 4, ceiling arches 9 -> 5, rack brackets 6 -> 4), so the train static
	-- set is 102 parts and the worst case 8 Loam is 102 + 128 = 230 parts. The
	-- per-scene phone ceiling stays 450 parts plus 12 lights and 8 emitters,
	-- checked in tests/performance.spec.luau.
	ArenaParts = 240,
	ArenaLights = 12,
	ArenaEmitters = 8,
	SiltParts = 12,
	SiltEmitters = 2,
	MothParts = 11,
	LoamParts = 16,
}

-- Trial feel tuning: hit weight, hurt overlay, flare burst and ambient air.
TrialData.Feedback = {
	HitKick = 0.011,
	MissKick = 0.0035,
	HurtKick = 0.015,
	FlareKick = 0.018,
	MaxKickRadians = 0.02,
	HitKickSeconds = 0.16,
	MissKickSeconds = 0.12,
	HurtKickSeconds = 0.24,
	FlareKickSeconds = 0.32,
	HitFreezeSeconds = 1 / 60,
	-- Round 47: hitstop held on the client only. Round 119 VFX-01 sets the light
	-- hit to 0.05 s (50 ms); swing 3 0.10 s, a kill 0.14 s. The cap is the kill
	-- value, so hits in the same frame merge and never add up into a long freeze.
	HitstopHit = 0.05,
	HitstopHeavy = 0.10,
	HitstopKill = 0.14,
	HitstopMax = 0.14,
	HitFlashSeconds = 0.14,
	HitMotes = 6,
	KillMotes = 10,
	HurtVignetteSeconds = 0.55,
	HurtDesatSeconds = 0.45,
	HurtDesatAmount = 0.65,
	FlareGoldFlashSeconds = 0.25,
	-- Round 116: small gold counter mark on the screen; separate from the flare.
	CounterFlashSeconds = 0.2,
	HitFlashColor = { 1, 0.95, 0.82 },
	VignetteColor = { 0.82, 0.08, 0.10 },
}

-- Round 48: dodge. All times are seconds from the dodge start. Travel runs
-- 0..Duration, the i-frame window opens at IFrameStart and closes at IFrameEnd,
-- recovery runs after travel (no swing until it ends), and the cooldown runs
-- from the dodge start to the next dodge that can begin.
TrialData.Dodge = {
	Distance = 8.0, -- studs at full step
	Duration = 0.24, -- travel time
	IFrameStart = 0.03, -- hits miss from here
	IFrameEnd = 0.20, -- until here (170 ms window)
	Recovery = 0.18, -- balance recovery after travel
	Cooldown = 0.90, -- from dodge start to the next dodge
	-- Round 130: dodge fatigue. Three dodges in a row (each start at most
	-- ChainGap after the last) leave the Bearer winded. While winded, the next
	-- dodge waits FatigueCooldown from the last dodge start instead of Cooldown,
	-- and each dodge during the winded state restarts the winded timer.
	-- WindedSeconds without a dodge clears the state. Recovery steps scale the
	-- fatigue cooldown with the base cooldown.
	ChainLimit = 3,
	ChainGap = 3.00,
	FatigueCooldown = 4.50,
	WindedSeconds = 7.50,
	MinDistance = 1.5, -- tighter than this and the dodge fails cleanly
	Clearance = 0.95, -- sphere radius used against carriage walls and the set
	EdgeMargin = 1.2, -- keeps the body off the room bounds
	TrailColor = { 0.82, 0.95, 1.0 }, -- pale cyan trail during the window
	TrailFlash = 0.14, -- seconds the trail flashes after a graze
}

-- Round 48: knockback and hurt recovery. A landed hit pushes the Bearer away
-- from the attacker by the kind distance; pushes inside Window share one Cap,
-- so two enemies hitting in the same frame cannot throw the Bearer across the
-- room. HurtRecovery absorbs any further hit inside it. It is one enemy tick
-- (0.10 s): a longer recovery (0.30 s was tried in the balance model) lifts
-- solo first-timer clears to 75.5 percent and breaks the round 7 band.
TrialData.Knockback = {
	Moth = 2.0,
	Silt = 2.6,
	Loam = 3.4,
	Cap = 4.0,
	Window = 0.45,
	Duration = 0.14,
	HurtRecovery = 0.10,
	Clearance = 0.95,
	EdgeMargin = 1.2,
}

-- Round 55: visual-only tuning for the effects pass. Nothing here changes
-- damage, reach, swing timing, hitstop, stun time, cooldowns or rewards.
TrialData.Fx = {
	Hit = {
		-- Per swing (1, 2, 3): arc reach, arc seconds, gold spark count and orb
		-- size, then the heavier kill values. ArcSweepDeg is the flat angle the
		-- gold arc runs through: forehand right to left, backhand left to right,
		-- swing 3 a wide overhead cut.
		ArcRadius = { 3.3, 3.55, 4.0 },
		ArcSeconds = { 0.2, 0.22, 0.26 },
		-- Round 56: the round 55 blades now ride the baton tip as a real trail:
		-- each blade spans a short slice of the tip's own path (ArcLag between
		-- blades, ArcTrailSpan per blade), so the arc stays on the baton.
		ArcLag = 0.04,
		ArcTrailSpan = 0.06,
		ArcBladeWidth = 0.22,
		ArcBladeThick = 0.08,
		ArcSweepDeg = { { 78, -78 }, { -82, 72 }, { 62, -34 } },
		ArcTilt = { 0.05, 0.3, 1 },
		Sparks = { 2, 3, 6 },
		KillSparks = 8,
		SparkLife = 0.26,
		SparkSpeed = 8.5,
		OrbLife = 0.13,
		OrbScale = { 1.0, 1.15, 1.45 },
		KillOrbScale = 1.9,
	},
	Flare = {
		-- Blast: the core swells past the old 4.8 studs, the floor zone opens as
		-- an expanding shock ring to the stun radius, the light pool shrinks as
		-- it fades, and each caught enemy carries a pulsing gold shell.
		CoreGrow = 7.0,
		CoreStart = 1.4,
		ShockSeconds = 0.28,
		ZoneStart = 0.32,
		LightRangeIdle = 5,
		LightRangeKick = 11,
		SmokePuffs = 22,
		StunFill = 0.4,
		StunPulse = 0.2,
		StunPulseHz = 5.5,
		CaughtSparks = 2,
	},
	Break = {
		DustLife = 1.3,
		DustCount = 6,
		DustMotes = 16,
		LightPeak = 2.8,
		LightSettle = 0.7,
		LightSeconds = 1.8,
	},
	Warden = {
		AuraFill = 0.86,
		AuraOutline = 0.05,
		LightPeak = 2.6,
		LightSeconds = 1.5,
		SpawnSparks = 8,
		CoreSparks = 8,
		CoreOrbScale = 2.4,
		GiftSeconds = 0.55,
		GiftFlash = 0.1,
		GiftSparks = 4,
	},
}

-- Round 55: the ash emitter is now one slow dust lane per trial scene, not a
-- random field: a narrow band of pale motes drifting along the scene, lit by
-- the set lamps. Fewer, slower, larger and longer-lived than the old ash.
TrialData.Ambient = {
	AshPoint = { 0, 3.4, 5 },
	AshRate = 3,
	AshLifetime = { 8, 13 },
	AshSpeed = { 0.18, 0.4 },
	AshSize = { 0.12, 0.26 },
	AshSpread = { 2, 3 },
	MistPoint = { 0, 0.16, 6 },
	MistRate = 6,
	MistLifetime = { 5, 8 },
	MistSpeed = { 0.04, 0.18 },
	MistSize = { 1.6, 2.6 },
}

-- Trial One runs inside the train through the tunnel for 1:30 (90 s).
-- 0:00 to 0:12 is calm: search the car.
-- 0:12 Wave 1: 4 (3 Moths at the vents and rack, 1 Silt at the rear door).
-- 0:29 Wave 2: 6 (3 Moths, 3 Silt at the doors and window gap).
-- 0:46 Wave 3, the close call: 7 (3 Moths, 3 Silt, 1 Loam at the front door).
-- 1:10 Wave 4, the last push: 8 (3 Moths, 3 Silt, 2 Loam) with 20 s on the clock.
-- Round 45: harder, same 1:30 clock and same 12 s calm window. Waves land
-- 1-2 s earlier so they overlap the tail of the wave before, Moths hit for 8
-- and strike sooner, and the extra-Bearer pools trade two Moths for a Silt
-- (wave 2) and a Loam (wave 4). Balance model: solo first-timer clear
-- 57.7% -> 50.3%, four weak all-standing 98.2% -> 94.5%.
-- Round 7: harder, same 1:30 clock. Waves start earlier and overlap more, every
-- wave after the first brings two Silt or a Loam, and each extra Bearer adds two
-- enemies per wave (ExtraPerBearer 2): solo 25 enemies (4+6+7+8) and four
-- Bearers 49 (10+12+13+14), with each extra pool capped at its own list length.
-- Alive cap stays 8: parts and spawn rate do not grow.
TrialData.ExtraPerBearer = 2
TrialData.Waves = {
	{
		at = 12,
		count = 4,
		name = "WAVE 1",
		spawn = {
			{ kind = "Moth", point = "VentLeft" },
			{ kind = "Moth", point = "VentRight" },
			{ kind = "Moth", point = "Rack" },
			{ kind = "Silt", point = "RearDoor" },
		},
		extra = {
			{ kind = "Moth", point = "VentLeft" },
			{ kind = "Moth", point = "VentRight" },
			{ kind = "Silt", point = "RearDoor" },
			{ kind = "Moth", point = "Rack" },
		},
	},
	{
		at = 29,
		count = 6,
		name = "WAVE 2",
		spawn = {
			{ kind = "Moth", point = "VentLeft" },
			{ kind = "Silt", point = "RearDoor" },
			{ kind = "Moth", point = "VentRight" },
			{ kind = "Silt", point = "FrontDoor" },
			{ kind = "Moth", point = "Rack" },
			{ kind = "Silt", point = "WindowGapL" },
		},
		extra = {
			{ kind = "Silt", point = "RearDoor" },
			{ kind = "Silt", point = "WindowGapL" },
			{ kind = "Silt", point = "FrontDoor" },
			{ kind = "Moth", point = "VentRight" },
		},
	},
	{
		at = 46,
		count = 7,
		name = "WAVE 3",
		closeCall = true,
		spawn = {
			{ kind = "Moth", point = "VentLeft" },
			{ kind = "Moth", point = "VentRight" },
			{ kind = "Silt", point = "WindowGapL" },
			{ kind = "Silt", point = "WindowGapR" },
			{ kind = "Moth", point = "Rack" },
			{ kind = "Silt", point = "RearDoor" },
			{ kind = "Loam", point = "FrontDoor" },
		},
		extra = {
			{ kind = "Silt", point = "WindowGapL" },
			{ kind = "Moth", point = "VentRight" },
			{ kind = "Silt", point = "RearDoor" },
			{ kind = "Loam", point = "FrontDoor" },
		},
	},
	{
		at = 70,
		count = 8,
		name = "WAVE 4",
		spawn = {
			{ kind = "Moth", point = "VentLeft" },
			{ kind = "Moth", point = "VentRight" },
			{ kind = "Silt", point = "FrontDoor" },
			{ kind = "Silt", point = "RearDoor" },
			{ kind = "Silt", point = "WindowGapL" },
			{ kind = "Moth", point = "Rack" },
			{ kind = "Loam", point = "FrontDoor" },
			{ kind = "Loam", point = "RearDoor" },
		},
		extra = {
			{ kind = "Loam", point = "RearDoor" },
			{ kind = "Silt", point = "RearDoor" },
			{ kind = "Silt", point = "FrontDoor" },
			{ kind = "Loam", point = "FrontDoor" },
		},
	},
} :: { WaveDef }

-- The car seats up to 4 Bearers in one shared room with one shared wave clock.
TrialData.MaxPlayers = 4

-- Search spots inside the carriage. Each gives one real item per run.
TrialData.Search = {
	Reach = 10,
	Spots = {
		{ id = "rack", name = T.Search.Rack, item = "hook", amount = 0, line = T.Lines.FoundHook },
		{ id = "seats", name = T.Search.Seats, item = "bandage", amount = 1, line = T.Lines.FoundBandage },
		{ id = "cabinet", name = T.Search.Cabinet, item = "marks", amount = 30, line = T.Lines.FoundMarks },
		{ id = "bag", name = T.Search.Bag, item = "flare", amount = 2, line = T.Lines.FoundFlares },
	} :: { any },
}

-- The Coupling Hook from the luggage rack is a one-run tool weapon (13 damage).
-- The Iron Baton (15) bought at the kiosk still wins when both are carried.
TrialData.Tool = {
	HookDamage = 13,
	Name = T.Search.Hook,
}

-- Clear reward is 120 plus 25 team bonus (down from 150 with the 90 s clock).
-- First run also gets a starting purse once, so a Tin Bandage (20 Marks) is
-- buyable before wave 1.
TrialData.Purse = 120
TrialData.TeamBonus = 25
TrialData.PurseCap = 999
TrialData.StartingPurse = 40
TrialData.DeclineMarks = 30

TrialData.Kiosk = {
	Bandage = {
		id = "bandage",
		name = T.Kiosk.Bandage.name,
		price = 20,
		blurb = T.Kiosk.Bandage.blurb,
	} :: KioskItem,
	IronBaton = {
		id = "ironBaton",
		name = T.Kiosk.IronBaton.name,
		price = 60,
		blurb = T.Kiosk.IronBaton.blurb,
	} :: KioskItem,
}

TrialData.Bandage = {
	Heal = 30,
	Max = 1,
	-- Round 121 ST-01: base bandage time in seconds. Recovery cuts it 5% per
	-- step (1.00 -> 0.95 -> 0.90 -> 0.85 -> 0.80 -> 0.75 s).
	Time = 1.0,
}

-- The gold trial window. Page 1 is the terms, page 2 names the flares.
TrialData.Window = T.Window

TrialData.Clear = T.Clear

-- Patron Call after a clear. The player picks one or declines.
TrialData.PatronCall = {
	Title = T.PatronCall.Title,
	Sub = T.PatronCall.Sub,
	DeclineName = T.PatronCall.DeclineName,
	DeclineGift = T.PatronCall.DeclineGift,
	DeclineTerm = T.PatronCall.DeclineTerm,
	DeclineDebt = T.PatronCall.DeclineDebt,
	DeclineShort = T.PatronCall.DeclineShort,
	DeclineLine = T.PatronCall.DeclineLine,
	AcceptLine = T.PatronCall.AcceptLine,
	AcceptCard = T.PatronCall.AcceptCard,
	-- The decline exchange: three short lines shown one at a time while the
	-- scene dims and the gold window shrinks, then the 30 Marks reward line.
	Exchange = T.PatronCall.Exchange,
	RewardLine = T.PatronCall.RewardLine,
	-- Accept hook: a Mark on the player and a line that the Patron now watches.
	WatchLine = T.PatronCall.WatchLine,
	MarkAttribute = "PatronMark",
}

TrialData.Patrons = T.Patrons :: { PatronDef }

-- Silt: our own design. A low grey thing that moves like wet cloth,
-- with two pale marks on its face. Cold grade, no gore, no ORV shapes.
TrialData.SiltLook = {
	BodyColor = { 0.345, 0.369, 0.388 }, -- cold grey #585E63
	HemColor = { 0.243, 0.267, 0.282 }, -- wet darker hem #3E4448
	MarkColor = { 0.839, 0.886, 0.902 }, -- pale face marks #D6E2E6
	ChargeColor = { 0.965, 0.976, 0.984 },
	AshColor = { 0.086, 0.094, 0.106 },
	BodySize = { 1.9, 0.85, 1.5 },
	HemSize = { 2.2, 0.18, 1.9 },
	MarkSize = { 0.16, 0.24, 0.06 },
	MarkOffsetX = 0.34,
	MarkOffsetY = 0.12,
	MarkOffsetZ = -0.78,
	Wobble = 0.06,
	-- Silhouette parts (round 6, 12 parts). Body, Hem, Mark0, Mark1 stay the same
	-- size and place; Hood, Visor, ShoulderL/R, ArmL/R and LegL/R build the
	-- hunched drift figure with long hanging arms, a dark inner hood and two
	-- stumpy stepping legs.
	PartCount = 12,
	HoodSize = { 1.15, 0.86, 1.05 },
	HoodOffset = { 0, 0.55, -0.06 },
	VisorSize = { 0.74, 0.3, 0.14 },
	VisorOffset = { 0, 0.5, -0.56 },
	VisorColor = { 0.055, 0.063, 0.078 },
	ShoulderSize = { 0.62, 0.52, 0.95 },
	ShoulderOffsetX = 0.72,
	ShoulderOffsetY = 0.5,
	ShoulderOffsetZ = 0.02,
	ShoulderTilt = 0.4,
	ArmSize = { 0.36, 1.3, 0.46 },
	ArmOffsetX = 1.0,
	ArmOffsetY = -0.08,
	ArmOffsetZ = 0.12,
	LegSize = { 0.46, 0.38, 0.6 },
	LegOffsetX = 0.5,
	LegOffsetY = -0.68,
	LegOffsetZ = 0.12,
	Stride = 0.16,
	Squash = 0.24,
	Lean = 0.13,
	Sway = 0.09,
	Breath = 0.035,
	BreathSpeed = 0.7,
	HurtTime = 0.18,
	FlinchAngle = 0.34,
	DeathSeconds = 0.85,
	DeathSink = 2.3,
	DeathFall = 1.35,
	WindupRise = 0.32,
}

-- Sound cues. Every value is an existing name from docs/sound-list.md and an
-- empty key in client/Audio/SoundHooks.Ids, so attaching audio later needs no code change.
TrialData.Sounds = {
	RunStart = "SFX_Sys_ScenarioStart_01",
	MothWings = "SFX_Moth_Wings",
	WindowOpen = "CUT_SFX_Gold_Window_Open",
	PageTurn = "CUT_SFX_Window_Type",
	WindowClose = "CUT_SFX_Gold_Window_Close",
	Click = "UI_Click",
	Back = "UI_Back",
	Toast = "SFX_UI_Toast_01",
	Confirm = "SFX_UI_Confirm_01",
	Error = "SFX_UI_Error_01",
	Message = "SFX_Sys_MessageAppear_01",
	Warning = "SFX_Sys_Warning_01",
	Reward = "SFX_Sys_Reward_01",
	Pickup = "SFX_Pickup_01",
	Interact = "SFX_Interact_01",
	Swing = "SFX_Swing_01",
	Hit = "SFX_Hit_Light_01",
	Heavy = "SFX_Hit_Heavy_01",
	Fail = "SFX_Fail_01",
	Victory = "SFX_Stinger_Victory_01",
	Defeat = "SFX_Stinger_Defeat_01",
	GuideAlert = "SFX_Guide_Alert_01",
	FlareBlast = "SFX_Trial_Flare_Blast",
	SiltAsh = "SFX_Silt_Ash",
	-- Round 48: dodge whoosh hook. The cue has an empty id slot until an
	-- uploaded file lands on it, so the call is skipped quietly for now.
	Dodge = "SFX_Dodge_01",
	-- Round 116 CMB-02: counter hit and poise break cues. Both use ids that
	-- were already uploaded (CUT_SFX_Crack 123733201769741, CUT_SFX_Power_Down
	-- 82378711064466); no new asset is added this round.
	Counter = "CUT_SFX_Crack",
	PoiseBreak = "CUT_SFX_Power_Down",
} :: { [string]: string }

-- One-shot events the server sends in the state snapshot. The client maps each to a sound and a flash.
TrialData.Events = {
	Start = "Start",
	Wave = "Wave",
	CloseCall = "CloseCall",
	Search = "Search",
	FinalWarning = "FinalWarning",
	Hit = "Hit",
	Kill = "Kill",
	Swing = "Swing",
	Dodge = "Dodge",
	Graze = "Graze",
	Hurt = "Hurt",
	Flare = "Flare",
	Stun = "Stun",
	-- Round 116 CMB-02: counter hit and poise break feedback.
	Counter = "Counter",
	PoiseBreak = "PoiseBreak",
	-- Round 52: Even Span and Toll toast line.
	Span = "Span",
	-- Round 53: the hidden trial banner and the Warden core cut toast.
	Hidden = "Hidden",
	CoreCut = "CoreCut",
	NightBell = "NightBell",
	Buy = "Buy",
	Error = "Error",
	Bandage = "Bandage",
	WaveClear = "WaveClear",
	Clear = "Clear",
	Fail = "Fail",
	Decline = "Decline",
	AcceptPatron = "AcceptPatron",
	Retry = "Retry",
	-- Round 122 GFT-01: Lantern Ring cast and other gift casts.
	Gift = "Gift",
	-- Round 123 GFT-01 part 2: passive toast tick (Compound Interest).
	GiftPassive = "GiftPassive",
}

-- Short lines for the tactical toast strip under the HUD.
TrialData.Lines = T.Lines

-- HUD labels and server toast templates.
TrialData.Hud = T.Hud
TrialData.Service = T.Service

TrialData.KioskList = { TrialData.Kiosk.Bandage, TrialData.Kiosk.IronBaton }

-- Moth look (round 6, 11 parts): fuzzy thorax and abdomen, a small head with
-- two glowing eyes, two pairs of pale dry wings (upper and lower), two thin
-- antennae. No lights, no emitters, no meshes.
TrialData.MothLook = {
	BodyColor = { 0.161, 0.173, 0.204 },
	AbdomenColor = { 0.259, 0.216, 0.165 },
	HeadColor = { 0.129, 0.141, 0.176 },
	AntennaColor = { 0.843, 0.71, 0.451 },
	WingColor = { 0.659, 0.698, 0.722 },
	EyeColor = { 0.863, 0.941, 1.0 },
	ChargeColor = { 1.0, 0.784, 0.341 },
	BodySize = { 0.95, 0.5, 1.05 },
	AbdomenSize = { 0.5, 0.4, 0.85 },
	AbdomenOffset = { 0, -0.04, 0.72 },
	HeadSize = { 0.52, 0.42, 0.46 },
	HeadOffset = { 0, 0.1, -0.5 },
	AntennaSize = { 0.07, 0.07, 0.62 },
	AntennaOffsetX = 0.16,
	AntennaOffsetY = 0.3,
	AntennaOffsetZ = -0.78,
	AntennaTilt = 0.35,
	WingSize = { 1.25, 0.09, 0.95 },
	WingOffsetX = 0.64,
	WingOffsetY = 0.14,
	WingOffsetZ = -0.05,
	WingTilt = 0.22,
	Wing2Size = { 0.86, 0.08, 0.62 },
	Wing2OffsetX = 0.52,
	Wing2OffsetY = 0.12,
	Wing2OffsetZ = 0.42,
	EyeSize = { 0.16, 0.16, 0.1 },
	EyeOffsetX = 0.2,
	EyeOffsetY = 0.12,
	EyeOffsetZ = -0.76,
	Hover = 1.45,
	Wobble = 0.14,
	WingFlap = 34,
	Lean = 0.08,
	Sway = 0.12,
	Breath = 0.04,
	BreathSpeed = 1.4,
	HurtTime = 0.16,
	FlinchAngle = 0.3,
	DeathSeconds = 0.6,
	DeathSink = 1.7,
	DeathFall = 1.1,
	WindupRise = 0.25,
	PartCount = 11,
}

-- Loam arrives at the close call in Trial One and is the heavy enemy of Trial Two.
local Loam = {
	Health = 40,
	Damage = 15, -- 6 harder than Silt
	Windup = 1.0, -- longer, readable tell before the strike
	Cooldown = 2.4,
	Speed = 5.5, -- slower than Silt; a walking Bearer can still kite it
	AttackRange = 3.4,
	Cap = 10,
	TickSeconds = 0.1,
	-- Round 116 CMB-02: the heavy enemy takes three baton hits to break (6 poise).
	Poise = 6,
	PoiseRecovery = 0.3,
}

local LoamLook = {
	BodyColor = { 0.224, 0.235, 0.247 },
	HemColor = { 0.157, 0.169, 0.176 },
	MarkColor = { 0.851, 0.792, 0.694 },
	ChargeColor = { 1.0, 0.694, 0.286 },
	AshColor = { 0.086, 0.094, 0.106 },
	BodySize = { 2.3, 1.15, 1.65 },
	HemSize = { 2.65, 0.24, 2.05 },
	MarkSize = { 0.22, 0.34, 0.07 },
	MarkOffsetX = 0.42,
	MarkOffsetY = 0.18,
	MarkOffsetZ = -0.84,
	Wobble = 0.045,
	-- Round 6, 16 parts: the heavy clay golem. Broad shoulders, a dark visor
	-- under the hood, a hunched back slab, long arms ending in heavy fists and
	-- two thick legs that plant and lift as it walks.
	PartCount = 16,
	HoodSize = { 1.35, 1.05, 1.15 },
	HoodOffset = { 0, 0.72, -0.05 },
	VisorSize = { 0.9, 0.34, 0.16 },
	VisorOffset = { 0, 0.62, -0.62 },
	VisorColor = { 0.047, 0.051, 0.063 },
	ShoulderSize = { 0.8, 0.62, 1.1 },
	ShoulderOffsetX = 0.88,
	ShoulderOffsetY = 0.66,
	ShoulderOffsetZ = 0.02,
	ShoulderTilt = 0.42,
	ArmSize = { 0.48, 1.35, 0.58 },
	ArmOffsetX = 1.22,
	ArmOffsetY = 0.05,
	ArmOffsetZ = 0.12,
	FistSize = { 0.64, 0.58, 0.68 },
	FistOffsetY = -0.86,
	FistOffsetZ = -0.04,
	LegSize = { 0.6, 0.46, 0.72 },
	LegOffsetX = 0.62,
	LegOffsetY = -0.86,
	LegOffsetZ = 0.12,
	HumpSize = { 1.5, 0.9, 0.85 },
	HumpOffset = { 0, 0.72, 0.62 },
	HumpColor = { 0.2, 0.208, 0.22 },
	Stride = 0.14,
	Squash = 0.18,
	Lean = 0.1,
	Sway = 0.06,
	Breath = 0.045,
	BreathSpeed = 0.5,
	HurtTime = 0.16,
	FlinchAngle = 0.24,
	DeathSeconds = 0.95,
	DeathSink = 2.5,
	DeathFall = 1.2,
	WindupRise = 0.55,
	ArmRaise = 2.4,
	BrowSize = { 1.5, 0.18, 0.28 },
	BrowOffset = { 0, 1.02, -0.92 },
	BrowColor = { 0.294, 0.275, 0.263 },
	TellColor = { 1.0, 0.478, 0.157 },
}

TrialData.Loam = Loam
TrialData.LoamLook = LoamLook

-- Round 47: enemy attack telegraphs. Lead is the real windup from the enemy
-- data (never shortened): Silt 0.6 s, Moth 0.5 s, Loam 1.0 s. Each kind gets
-- its own floor marker colour and shape; the player's own swing arc is gold
-- (#FFD66E), so the two never read the same.
TrialData.Telegraph = {
	MinLead = 0.35,
	ArcColor = { 1.0, 0.84, 0.43 },
	Silt = { Lead = TrialData.Silt.Windup, Shape = "Disc", Color = { 1.0, 0.36, 0.2 } },
	Moth = { Lead = TrialData.Moth.Windup, Shape = "Blade", Color = { 0.44, 0.88, 1.0 } },
	Loam = { Lead = Loam.Windup, Shape = "Square", Color = { 0.78, 0.49, 1.0 } },
}

TrialData.TrialOne = {
	Id = "trial-one",
	Name = "Trial One: Next Stop",
	Title = TrialData.Title,
	Station = TrialData.Station,
	HasNext = true,
	Clock = TrialData.Clock,
	Health = TrialData.Health,
	Baton = TrialData.Baton,
	Silt = TrialData.Silt,
	Moth = TrialData.Moth,
	Loam = Loam,
	Enemies = { Silt = TrialData.Silt, Loam = Loam, Moth = TrialData.Moth },
	SiltLook = TrialData.SiltLook,
	MothLook = TrialData.MothLook,
	LoamLook = LoamLook,
	Flare = TrialData.Flare,
	Waves = TrialData.Waves,
	MaxPlayers = TrialData.MaxPlayers,
	Search = TrialData.Search,
	Tool = TrialData.Tool,
	Purse = TrialData.Purse,
	TeamBonus = TrialData.TeamBonus,
	StartingPurse = TrialData.StartingPurse,
	DeclineMarks = TrialData.DeclineMarks,
	Kiosk = TrialData.Kiosk,
	KioskList = TrialData.KioskList,
	Bandage = TrialData.Bandage,
	PatronCall = TrialData.PatronCall,
	Patrons = TrialData.Patrons,
	Lines = TrialData.Lines,
	Hud = TrialData.Hud,
	Service = TrialData.Service,
	Window = TrialData.Window,
	Clear = TrialData.Clear,
	Budget = TrialData.Budget,
}

-- Trial Two: "The Long Platform". Unlocked after Trial One is cleared.
-- One stop further down the Harbor Line. Four waves inside 4:30, Loam joins Silt.
local T2 = TextData.TrialTwo

local TrialTwoKiosk = {
	Bandage = {
		id = "bandage",
		name = T2.Kiosk.Bandage.name,
		price = 20,
		blurb = T2.Kiosk.Bandage.blurb,
	} :: KioskItem,
	IronBaton = {
		id = "ironBaton",
		name = T2.Kiosk.IronBaton.name,
		price = 60,
		blurb = T2.Kiosk.IronBaton.blurb,
	} :: KioskItem,
	SignalFlare = {
		id = "signalFlare",
		name = T2.Kiosk.SignalFlare.name,
		price = 80,
		blurb = T2.Kiosk.SignalFlare.blurb,
	} :: KioskItem,
}

local TrialTwoPatronCall = {
	Title = T2.PatronCall.Title,
	Sub = T2.PatronCall.Sub,
	DeclineName = T2.PatronCall.DeclineName,
	DeclineGift = T2.PatronCall.DeclineGift,
	DeclineTerm = T2.PatronCall.DeclineTerm,
	DeclineDebt = T2.PatronCall.DeclineDebt,
	DeclineShort = T2.PatronCall.DeclineShort,
	DeclineLine = T2.PatronCall.DeclineLine,
	AcceptLine = T2.PatronCall.AcceptLine,
	AcceptCard = T2.PatronCall.AcceptCard,
	Exchange = T2.PatronCall.Exchange,
	RewardLine = T2.PatronCall.RewardLine,
	WatchLine = T2.PatronCall.WatchLine,
	-- Round 19: the outcome beat cards for the Trial Two Patron choice.
	AcceptBeatTitle = T2.PatronCall.AcceptBeatTitle,
	AcceptBeatLine = T2.PatronCall.AcceptBeatLine,
	AcceptBeatNote = T2.PatronCall.AcceptBeatNote,
	DeclineBeatTitle = T2.PatronCall.DeclineBeatTitle,
	DeclineBeatLine = T2.PatronCall.DeclineBeatLine,
	DeclineBeatNote = T2.PatronCall.DeclineBeatNote,
	-- Round 53: a late join earns no purse and is shown this line in place of
	-- the Patron Call grid.
	LateLine = T2.PatronCall.LateLine,
	MarkAttribute = TrialData.PatronCall.MarkAttribute,
	AcceptMarks = 50,
	DeclineCost = 20,
	FlarePledge = 1,
}

TrialData.TrialTwo = {
	Id = "trial-two",
	Name = "Trial Two: The Long Platform",
	Title = T2.Title,
	Station = T2.Station,
	HasNext = false,
	Clock = {
		Seconds = 270, -- 4:30
		WarningSeconds = 30,
	},
	Health = {
		Max = 100,
	},
	Baton = TrialData.Baton,
	Silt = TrialData.Silt,
	Loam = Loam,
	Enemies = { Silt = TrialData.Silt, Loam = Loam },
	SiltLook = TrialData.SiltLook,
	LoamLook = LoamLook,
	Flare = {
		Count = 3,
		Radius = 15,
		StunSeconds = 3,
		LightKick = 1.5,
		LightFadeSeconds = 1.0,
		BurstSeconds = 0.22,
		ZoneFadeSeconds = 0.45,
		SmokePuffs = 14,
	},
	-- Round 50: deck staging on the Long Platform. 0 to 85 s the deck is whole.
	-- At 85 s the gap opens: EvenSpan turns gold Neon and stays collidable. At
	-- 150 s the span and the near deck drop collision and fade over FadeSeconds.
	-- Round 53: the side clamp while the gap is open (85 to 150 s): near
	-- enemies stay at x 8.4 or less, far enemies at x 13.6 or more. An enemy in
	-- the band moves to the nearer side; bay enemies keep the doorway lane.
	Gap = { OpenAt = 85, BreakAt = 150, FadeSeconds = 0.4, NearClamp = 8.4, FarClamp = 13.6 },
	-- Round 53: the 150 s break bite and the Warden. A Bearer still on the near
	-- deck or in the bay at 150 s takes BiteDamage (15) through damageBearer;
	-- at 16 health or less that is 0 and the normal fail path runs. The wave 3
	-- Loam at SpanEdge is the Warden: 1.15 model scale, same rig and stats, no
	-- boss bar. Cutting it pays CoreFlares (1) to each standing Bearer once per
	-- run. No Marks, no clear change. Counts stay 9 Silt and 6 Loam.
	Break = { BiteDamage = 15 },
	-- Round 116 CMB-02: the Warden is the hardest to stagger: 8 poise (four
	-- baton hits) and the longest recovery (0.4 s). A later boss phase can set
	-- room.bossPhase = true to suppress all poise stagger.
	Warden = { Scale = 1.15, CoreFlares = 1, Poise = 8, PoiseRecovery = 0.4 },
	-- Round 52: Even Span rule, 85 to 150 s only. A standing Bearer is on the
	-- span when the root is in x 9..13, z -7..19 at deck height. An odd count
	-- spends a flare at Center (span center 11, 0, 6) from the lowest-slot
	-- Bearer on the span who has one. With no flare on the span the gold span
	-- flickers FlickerSeconds (Neon colour only), then the Toll credit lights
	-- the shadow and sets tollDue once per run: TollMarks off each earning
	-- Bearer's clear reward, floor 0. Nobody on the span: shadow out after
	-- ResetSeconds.
	EvenSpan = {
		MinX = 9,
		MaxX = 13,
		MinZ = -7,
		MaxZ = 19,
		Center = { x = 11, y = 0, z = 6 },
		FlickerSeconds = 1.5,
		ResetSeconds = 1.0,
		TollMarks = 20,
	},
	-- Round 51: Trial Two is a shared room of up to 4 Bearers. Each extra Bearer
	-- adds two Silt per wave (Silt only, from that wave's extra pool). Trial One
	-- keeps its own TrialData.ExtraPerBearer.
	MaxPlayers = TrialData.MaxPlayers,
	ExtraPerBearer = 2,
	-- Four waves at 0:20, 1:25, 2:30 and 3:35, inside 4:30.
	-- Solo: 15 enemies, 9 Silt and 6 Loam. Extra pools are Silt only. Spawn
	-- totals: 1 Bearer 15, 2: 23, 3: 31, 4: 39. Alive cap 8 still throttles.
	Waves = {
		{
			at = 20,
			name = "WAVE 1",
			spawn = {
				{ kind = "Silt", point = "CarriageFront" },
				{ kind = "Silt", point = "PlatformLeft" },
				{ kind = "Loam", point = "PlatformRight" },
			},
			extra = {
				{ kind = "Silt", point = "CarriageFront" },
				{ kind = "Silt", point = "PlatformLeft" },
			},
		},
		{
			at = 85,
			name = "WAVE 2",
			spawn = {
				{ kind = "Silt", point = "CarriageFront" },
				{ kind = "Silt", point = "CarriageRear" },
				{ kind = "Silt", point = "PlatformLeft" },
				{ kind = "Loam", point = "PlatformRight" },
			},
			extra = {
				{ kind = "Silt", point = "CarriageFront" },
				{ kind = "Silt", point = "CarriageRear" },
				{ kind = "Silt", point = "PlatformLeft" },
			},
		},
		{
			at = 150,
			name = "WAVE 3",
			-- Round 50: waves 3 and 4 spawn on the far deck after the break.
			-- Round 53: Wave 3 is the hidden trial. The Loam at SpanEdge is the
			-- Warden (1.15 scale). The banner reads HIDDEN TRIAL // THE WARDEN
			-- BELOW and the Wave 3 line names it. Counts stay 2 Silt + 2 Loam.
			hidden = true,
			spawn = {
				{ kind = "Silt", point = "KioskEnd" },
				{ kind = "Loam", point = "SpanEdge", warden = true },
				{ kind = "Silt", point = "FarBack" },
				{ kind = "Loam", point = "HallEnd" },
			},
			extra = {
				{ kind = "Silt", point = "KioskEnd" },
				{ kind = "Silt", point = "FarBack" },
			},
		},
		{
			at = 215,
			name = "WAVE 4",
			-- Round 19: wave 4 is the close call of the Long Platform.
			closeCall = true,
			spawn = {
				{ kind = "Silt", point = "KioskEnd" },
				{ kind = "Loam", point = "SpanEdge" },
				{ kind = "Silt", point = "HallEnd" },
				{ kind = "Loam", point = "FarBack" },
			},
			extra = {
				{ kind = "Silt", point = "KioskEnd" },
				{ kind = "Silt", point = "HallEnd" },
			},
		},
	} :: { any },
	Purse = 200,
	TeamBonus = 40,
	StartingPurse = 60,
	DeclineMarks = 0,
	KioskMoment = T2.KioskMoment,
	Kiosk = TrialTwoKiosk,
	KioskList = { TrialTwoKiosk.Bandage, TrialTwoKiosk.IronBaton, TrialTwoKiosk.SignalFlare },
	Bandage = TrialData.Bandage,
	PatronCall = TrialTwoPatronCall,
	Patrons = TrialData.Patrons,
	Lines = T2.Lines,
	Hud = T2.Hud,
	Service = T2.Service,
	Window = T2.Window,
	Clear = T2.Clear,
	-- Round 49: Even Span and hidden trial copy (copy only this round).
	Span = T2.Span,
	Hidden = T2.Hidden,
	Budget = {
		-- Round 50: deck split (+3 parts) and EvenSpan (+1): 47 static parts.
		-- Worst wave 6 Loam (96) + 4 Silt (48) + 47 = 191. Trial arena with
		-- 10 Silt: 47 + 120 = 167 of the 170 part cap.
		ArenaParts = 50,
		-- Round 55: +1 DeckLight (Warden pulse and the settling gold light after
		-- the 150 s break). Measured with 10 Silt: 10 lights of the 12 cap.
		ArenaLights = 12,
		ArenaEmitters = 3,
		LoamParts = 16,
		FullWaveParts = 194,
	},
}

-- Round 103: minimal Trial Three def so the empty Lamp Floor can start. No
-- waves, no clock tick, no purse and no Cold yet. Copy tables are reused from
-- Trial Two until the Trial Three copy round; only the title and clock differ.
local T3Window = {
	Title = "TRIAL THREE: THE LAMP FLOOR",
	Grade = T2.Window.Grade,
	Terms = T2.Window.Terms,
	Clock = "5:00",
	Purse = T2.Window.Purse,
	Forfeit = T2.Window.Forfeit,
	Pages = T2.Window.Pages,
}
local Soot = table.clone(TrialData.Silt)
local SootLook = table.clone(TrialData.SiltLook)
SootLook.BodyColor = { 0.07, 0.08, 0.1 }
SootLook.HemColor = { 0.03, 0.035, 0.045 }
SootLook.MarkColor = { 1.0, 0.42, 0.18 }
local T3Lines: { [string]: string } = table.clone(T2.Lines)
T3Lines.Wave1 = "Wave 1. Silt at the gate. The dark waits."
T3Lines.Wave2 = "Wave 2. The Cold turns on. Soot hunts the wicks."
T3Lines.Wave3 = "Wave 3. The Night Bell rings. Half the Hearth is gone."
T3Lines.Wave4 = "Wave 4. The Flood. Hold the Hearth and any wick."
T3Lines.FinalWarning = "30 seconds left. No new Silt. Hold the light."
T3Lines.Clear = "Trial cleared. 280 Marks, plus 50 for the team."
T3Lines.WaveClear = "Wave clear. The line writes it down."
local T3Hud: any = table.clone(T2.Hud)
T3Hud.ClearGain = "+{gain} MARKS  (280 purse + 50 team bonus)"
T3Hud.ClearGainSolo = "+{gain} MARKS  (280 purse)"
local T3Clear: any = table.clone(T2.Clear)
T3Clear.Title = "TRIAL CLEARED"
T3Clear.Line = "The lamp holds. The dark is counted."
T3Clear.PurseLine = "Paid in full: 280 Marks, and 50 for every Bearer standing."
T3Clear.FailLine = "The cold takes what the lamp does not hold."
local T3Service: any = table.clone(T2.Service)
T3Service.ClearToast = "Trial cleared. +{reward} Marks."
T3Lines.Arrived = "The Lamp Floor. The Hearth holds. The dark waits past the gold."
T3Lines.Fall = "The cold takes what the lamp does not hold."
T3Lines.Retry = "Back on the Hearth. The lamps are cold again."
-- Round 126 BOS-01: The Conductor's ending beats.
T3Lines.BossIn = "The Conductor steps onto the Lamp Floor. The baton is up."
T3Lines.BossPhase2 = "The Conductor calls the line. Dodge twice in 3 s and the line cuts."
T3Lines.BossPhase3 = "The coat comes off. Dodge twice in 3 s and the line cuts."
T3Lines.BossDown = "The Conductor falls. The Line runs quiet."
T3Clear.Line = "The Conductor is down. The Line runs quiet."
TrialData.TrialThree = {
	Id = "trial-three",
	Name = "Trial Three: The Lamp Floor",
	Title = "TRIAL THREE: THE LAMP FLOOR",
	Station = "The Lamp Floor",
	HasNext = false,
	WalkOnly = true,
	Clock = {
		Seconds = 300,
		WarningSeconds = 30,
	},
	Health = {
		Max = 100,
	},
	Baton = TrialData.Baton,
	Silt = TrialData.Silt,
	Loam = TrialData.TrialTwo.Loam,
	Enemies = { Silt = TrialData.Silt, Soot = Soot, Loam = TrialData.TrialTwo.Loam },
	SiltLook = TrialData.SiltLook,
	SootLook = SootLook,
	LoamLook = TrialData.TrialTwo.LoamLook,
	Flare = TrialData.TrialTwo.Flare,
	MaxPlayers = 4,
	ExtraPerBearer = 2,
	Waves = {
		{
			at = 20,
			name = "FIRST DARK",
			spawn = {
				{ kind = "Silt", point = "NorthGate" },
				{ kind = "Silt", point = "SouthGate" },
				{ kind = "Loam", point = "NorthGate" },
			},
			extra = {
				{ kind = "Silt", point = "NorthGate" },
				{ kind = "Soot", point = "SouthGate" },
			},
		},
		{
			at = 95,
			name = "THE COLD",
			spawn = {
				{ kind = "Soot", point = "WestGate" },
				{ kind = "Silt", point = "EastGate" },
				{ kind = "Silt", point = "WestGate" },
				{ kind = "Loam", point = "EastGate" },
			},
			extra = {
				{ kind = "Silt", point = "WestGate" },
				{ kind = "Soot", point = "EastGate" },
			},
		},
		{
			at = 170,
			name = "THE NIGHT BELL",
			spawn = {
				{ kind = "Soot", point = "NorthGate" },
				{ kind = "Soot", point = "WestGate" },
				{ kind = "Soot", point = "EastGate" },
				{ kind = "Silt", point = "NorthGate" },
				{ kind = "Silt", point = "SouthGate" },
				{ kind = "Loam", point = "WestGate" },
				{ kind = "Loam", point = "EastGate" },
			},
			extra = {
				{ kind = "Silt", point = "NorthGate" },
				{ kind = "Soot", point = "SouthGate" },
			},
		},
		{
			at = 235,
			name = "THE FLOOD",
			spawn = {
				{ kind = "Soot", point = "SouthGate" },
				{ kind = "Soot", point = "WestGate" },
				{ kind = "Silt", point = "NorthGate" },
				{ kind = "Silt", point = "SouthGate" },
				{ kind = "Silt", point = "EastGate" },
				{ kind = "Loam", point = "NorthGate" },
				{ kind = "Loam", point = "SouthGate" },
			},
			extra = {
				{ kind = "Silt", point = "EastGate" },
				{ kind = "Soot", point = "WestGate" },
			},
		},
	} :: { any },
	Purse = 280,
	TeamBonus = 50,
	StartingPurse = 0,
	DeclineMarks = 0,
	KioskMoment = T2.KioskMoment,
	Kiosk = TrialTwoKiosk,
	KioskList = { TrialTwoKiosk.Bandage, TrialTwoKiosk.IronBaton, TrialTwoKiosk.SignalFlare },
	Bandage = TrialData.Bandage,
	PatronCall = TrialTwoPatronCall,
	Patrons = TrialData.Patrons,
	Lines = T3Lines,
	Hud = T3Hud,
	Service = T3Service,
	Window = T3Window,
	Clear = T3Clear,
	Span = T2.Span,
	Hidden = T2.Hidden,
	Budget = {
		-- Round 126 BOS-01: +2 flare parts (FlareZone, FlareCore), +1 light and
		-- +1 emitter so Trial Three's kiosk flare works live.
		ArenaParts = 60,
		ArenaLights = 7,
		ArenaEmitters = 3,
		FullWaveParts = 140,
		-- Round 127 ART-01: the Conductor compact mesh rig 14 MeshParts + tells
		-- 13, one light, no emitter and no beam. Round 136 adds one cut-line mark
		-- part: 14 MeshParts + 14 tells = 28, one light, no emitter or beam.
		-- 140 worst wave + 28 = 168, under the 170 cap; total stays under 450
		-- parts, 12 lights, 8 emitters and 14 beams.
		BossParts = 28,
		BossLights = 1,
		BossEmitters = 0,
		BossBeams = 0,
		ArenaPartsCap = 170,
	},
}

-- Round 51: Trial Two co-op wave list. The wave's base list plus ExtraPerBearer
-- Silt per extra Bearer, taken from that wave's Silt-only pool. Solo (one
-- Bearer) is the base list unchanged. Spawn totals: 1 Bearer 15, 2: 23,
-- 3: 31, 4: 39 (9 Silt and 6 Loam base, the rest Silt).
function TrialData.trialTwoWaveList(wave: number, bearers: number): { SpawnItemDef }
	local waveDef: any = TrialData.TrialTwo.Waves[wave]
	local items: { SpawnItemDef } = {}
	if waveDef == nil then
		return items
	end
	for _, entry in waveDef.spawn :: { SpawnItemDef } do
		table.insert(items, { kind = entry.kind, point = entry.point, warden = entry.warden == true })
	end
	local extra = math.max(0, math.floor(bearers) - 1)
	local count = TrialData.TrialTwo.ExtraPerBearer * extra
	local pool: { SpawnItemDef }? = waveDef.extra
	if pool ~= nil and count > 0 then
		for i = 1, count do
			local entry = pool[((i - 1) % #pool) + 1]
			table.insert(items, { kind = entry.kind, point = entry.point })
		end
	end
	return items
end

function TrialData.trialTwoWaveTotal(bearers: number): number
	local total = 0
	for wave = 1, #TrialData.TrialTwo.Waves do
		total += #TrialData.trialTwoWaveList(wave, bearers)
	end
	return total
end

TrialData.Trials = {
	["trial-one"] = TrialData.TrialOne,
	["trial-two"] = TrialData.TrialTwo,
	["trial-three"] = TrialData.TrialThree,
}

function TrialData.getTrial(trialId: string?): any
	return TrialData.Trials[trialId or "trial-one"] or TrialData.TrialOne
end

return TrialData
