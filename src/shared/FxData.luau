--!strict
--[[
	FxData.luau (shared, pure)
	Round 119 VFX-01. One data sheet for every cosmetic combat effect.

	Each recipe is a list of stages with a start time, a duration, what it draws
	(pooled part, pooled emitter, highlight or overlay), a colour token, a size
	curve, an optional sound cue and an optional camera kick. Counts per tier are
	the cheap variant: low, medium and high keep the same timings and recipe,
	only the counts (and ring/mist enable, via count 0) change.

	Colours are hex tokens (converted by FxKit) so Lune specs can read the data
	without Roblox globals. No asset ids here: sound cues are cue names already
	in src/shared/AudioData.luau.
--]]

export type Tier = "low" | "medium" | "high"

export type Count = { low: number, medium: number, high: number }

export type FireLayer = {
	role: string,
	color: string,
	x: number,
	base: number,
	height: number,
	jitter: number,
	speed: number,
	phase: number,
	thick: number,
	alpha: number,
}

export type EmitterSpec = {
	source: string,
	role: string,
	enabled: Count,
	rate: Count,
}

export type RingSpec = {
	radius: number,
	count: Count,
	thickness: number,
	length: number,
	height: number,
	color: string,
	alpha: number,
	pulse: number,
	spin: number,
}

export type ResolvedRing = {
	radius: number,
	count: number,
	thickness: number,
	length: number,
	height: number,
	color: string,
	alpha: number,
	pulse: number,
	spin: number,
}

export type ResolvedEmitterSpec = {
	source: string,
	role: string,
	enabled: number,
	rate: number,
}

export type Stage = {
	at: number,
	duration: number,
	draw: string, -- "part" | "emitter" | "highlight" | "overlay"
	shape: string?,
	role: string?,
	color: string?,
	colors: { string }?,
	size: { number }?,
	alpha: { number }?,
	count: Count,
	emit: Count?,
	hold: number?,
	lag: number?,
	span: number?,
	width: number?,
	thick: number?,
	speed: number?,
	radius: number?,
	gravity: number?,
	sound: string?,
}

export type Kick = { strength: number, seconds: number }

export type Recipe = {
	name: string,
	loop: boolean?,
	wallWidth: number?,
	segments: Count?,
	layers: { FireLayer }?,
	ring: RingSpec?,
	loopShape: string?, -- "mark" | "shards" for gift loops built from ring counts
	emitters: { EmitterSpec }?,
	stages: { Stage },
	sound: string?,
	hitstop: number?,
	kick: Kick?,
	cheap: string,
	fixed: boolean?,
	windUp: number?,
}

export type ResolvedStage = {
	at: number,
	duration: number,
	draw: string,
	shape: string?,
	role: string?,
	color: string?,
	colors: { string }?,
	size: { number }?,
	alpha: { number }?,
	count: number,
	emit: number?,
	hold: number?,
	lag: number?,
	span: number?,
	width: number?,
	thick: number?,
	speed: number?,
	radius: number?,
	gravity: number?,
	sound: string?,
}

export type ResolvedRecipe = {
	name: string,
	tier: Tier,
	loop: boolean,
	wallWidth: number?,
	segments: number?,
	layers: { FireLayer }?,
	ring: ResolvedRing?,
	loopShape: string?,
	emitters: { ResolvedEmitterSpec }?,
	stages: { ResolvedStage },
	sound: string?,
	hitstop: number?,
	kick: Kick?,
	cheap: string,
	fixed: boolean,
	windUp: number?,
}

export type Ledger = {
	tier: Tier,
	maxParts: number,
	burstsPerSecond: number,
	live: number,
	peak: number,
	created: number,
	bursts: { number },
	dropped: number,
}

local FxData = {}

FxData.Tiers = table.freeze({ "low", "medium", "high" })

-- Locked palette tokens plus the effect whites and warm orange the reference
-- look asks for. Gold and Cold match Palette.luau exactly.
FxData.Colors = table.freeze({
	Gold = "FFC857",
	Cold = "7FB8FF",
	Night = "05080F",
	Enamel = "0F384C",
	Danger = "FF3B4E",
	White = "FFF4D6",
	Warm = "FFB347",
	Orange = "FF8A3D",
	DustGold = "D8B36A",
	Mist = "9CC8FF",
	Smoke = "6F7F94",
	-- Round 120 TRL-02: fire wall ramp, deep red base through orange to gold tip.
	FireDeep = "A8240A",
	FireOrange = "FF7A1F",
	FireGold = "FFD15C",
})

-- Hard caps. Low is the phone floor: at most 40 pooled FX parts alive at once
-- (the brief cap is 60) and at most 4 bursts per second. Every tier is fixed,
-- so the pool never grows without limit. Shake scales camera kick strength.
FxData.Budget = table.freeze({
	low = table.freeze({ MaxParts = 40, BurstsPerSecond = 4, Shake = 0.45 }),
	medium = table.freeze({ MaxParts = 52, BurstsPerSecond = 6, Shake = 0.72 }),
	high = table.freeze({ MaxParts = 60, BurstsPerSecond = 8, Shake = 1.0 }),
})

local function count(low: number, medium: number, high: number): Count
	return { low = low, medium = medium, high = high }
end

local function fixedCount(value: number): Count
	return { low = value, medium = value, high = value }
end

-- Each recipe follows VFX_AND_ANIMATION_BLUEPRINT.md ("effect sheet") and the
-- round 119 reference note. Stage `count` is the whole cheap-tier variant:
-- 0 means that piece is dropped on that tier, timings never change.
local recipes: { [string]: Recipe } = {
	Baton1 = {
		name = "Baton1",
		cheap = "one gold blade and one tip spark (no white core, no extra trail slice)",
		sound = "SFX_Swing_01",
		kick = { strength = 0.0035, seconds = 0.12 },
		stages = {
			{
				at = 0,
				duration = 0.12,
				draw = "part",
				shape = "arc",
				color = "Gold",
				colors = { "Gold", "White", "Warm" },
				count = count(1, 2, 3),
				width = 0.22,
				thick = 0.08,
				lag = 0.04,
				span = 0.06,
			},
			{
				at = 0,
				duration = 0.12,
				draw = "part",
				shape = "spark",
				color = "White",
				count = count(1, 2, 3),
				speed = 3.5,
				size = { 0.10, 0.05 },
				radius = 0.15,
			},
		},
	},
	Baton2 = {
		name = "Baton2",
		cheap = "one gold blade and one tip spark (no white core)",
		sound = "SFX_Swing_01",
		kick = { strength = 0.0035, seconds = 0.12 },
		stages = {
			{
				at = 0,
				duration = 0.12,
				draw = "part",
				shape = "arc",
				color = "Gold",
				colors = { "Gold", "White", "Warm" },
				count = count(1, 2, 3),
				width = 0.22,
				thick = 0.08,
				lag = 0.04,
				span = 0.06,
			},
			{
				at = 0,
				duration = 0.12,
				draw = "part",
				shape = "spark",
				color = "White",
				count = count(1, 2, 3),
				speed = 3.5,
				size = { 0.10, 0.05 },
				radius = 0.15,
			},
		},
	},
	Baton3 = {
		name = "Baton3",
		cheap = "gold windup glint and one wide arc, no floor dust ring",
		sound = "SFX_Swing_01",
		windUp = 0.18,
		stages = {
			{
				at = 0,
				duration = 0.18,
				draw = "part",
				shape = "orb",
				role = "windup",
				color = "Gold",
				count = fixedCount(1),
				size = { 0.12, 0.30 },
				alpha = { 0.9, 0.2 },
			},
			{
				at = 0.18,
				duration = 0.18,
				draw = "part",
				shape = "arc",
				color = "Gold",
				colors = { "Gold", "White", "Warm" },
				count = count(1, 2, 3),
				width = 0.34,
				thick = 0.12,
				lag = 0.04,
				span = 0.10,
			},
			{
				at = 0.18,
				duration = 0.45,
				draw = "part",
				shape = "dust",
				color = "DustGold",
				count = count(0, 4, 6),
				radius = 2.2,
				size = { 0.55, 0.30 },
				alpha = { 0.8, 0 },
			},
		},
	},
	Hit = {
		name = "Hit",
		cheap = "3 sparks, 1 flash orb, 2-frame gold highlight; same hitstop",
		sound = "SFX_Hit_Light_01",
		hitstop = 0.05,
		kick = { strength = 0.011, seconds = 0.16 },
		stages = {
			{
				at = 0,
				duration = 2 / 60,
				draw = "highlight",
				role = "hitFlash",
				color = "Gold",
				count = fixedCount(1),
			},
			{
				at = 0,
				duration = 0.26,
				draw = "part",
				shape = "spark",
				color = "Gold",
				colors = { "Gold", "White" },
				count = count(3, 4, 6),
				speed = 8.5,
				size = { 0.15, 0.05 },
				gravity = -16,
			},
			{
				at = 0,
				duration = 0.13,
				draw = "part",
				shape = "orb",
				color = "Warm",
				count = fixedCount(1),
				size = { 0.3, 1.5 },
				alpha = { 0.95, 0 },
			},
		},
	},
	HeavyHit = {
		name = "HeavyHit",
		cheap = "4 sparks, orb and highlight, no orange ground burst",
		sound = "SFX_Hit_Heavy_01",
		hitstop = 0.10,
		kick = { strength = 0.018, seconds = 0.18 },
		stages = {
			{
				at = 0,
				duration = 2 / 60,
				draw = "highlight",
				role = "hitFlash",
				color = "Gold",
				count = fixedCount(1),
			},
			{
				at = 0,
				duration = 0.28,
				draw = "part",
				shape = "spark",
				color = "Gold",
				colors = { "Gold", "White" },
				count = count(4, 5, 6),
				speed = 9.2,
				size = { 0.16, 0.05 },
				gravity = -16,
			},
			{
				at = 0,
				duration = 0.16,
				draw = "part",
				shape = "orb",
				color = "Warm",
				count = fixedCount(1),
				size = { 0.45, 2.2 },
				alpha = { 0.95, 0 },
			},
			{
				at = 0,
				duration = 0.34,
				draw = "part",
				shape = "ring",
				role = "orangeBurst",
				color = "Orange",
				count = count(0, 1, 2),
				size = { 0.8, 2.6 },
				radius = 1.1,
				alpha = { 0.85, 0 },
				hold = 0.06,
			},
		},
	},
	Kill = {
		name = "Kill",
		cheap = "sparks, orb and highlight; body scatter stays, no mist or orange burst",
		sound = "SFX_Hit_Heavy_01",
		hitstop = 0.14,
		kick = { strength = 0.015, seconds = 0.20 },
		stages = {
			{
				at = 0,
				duration = 2 / 60,
				draw = "highlight",
				role = "hitFlash",
				color = "Gold",
				count = fixedCount(1),
			},
			{
				at = 0,
				duration = 0.30,
				draw = "part",
				shape = "spark",
				color = "Gold",
				colors = { "Gold", "White" },
				count = count(3, 4, 6),
				speed = 9.0,
				size = { 0.16, 0.05 },
				gravity = -16,
			},
			{
				at = 0,
				duration = 0.16,
				draw = "part",
				shape = "orb",
				color = "White",
				count = fixedCount(1),
				size = { 0.6, 2.8 },
				alpha = { 0.95, 0 },
			},
			{
				at = 0,
				duration = 0.36,
				draw = "part",
				shape = "ring",
				role = "orangeBurst",
				color = "Orange",
				count = count(0, 1, 2),
				size = { 0.9, 3.0 },
				radius = 1.4,
				alpha = { 0.85, 0 },
				hold = 0.06,
			},
			{
				at = 0.04,
				duration = 0.50,
				draw = "part",
				shape = "mist",
				color = "Mist",
				count = count(0, 6, 10),
				radius = 1.6,
				size = { 0.75, 0.32 },
				alpha = { 0.55, 0 },
			},
			{
				at = 0.04,
				duration = 0.50,
				draw = "emitter",
				shape = "mist",
				color = "Mist",
				count = count(0, 1, 1),
				emit = count(0, 8, 14),
			},
		},
	},
	Dodge = {
		name = "Dodge",
		cheap = "2 gold trail pieces, no dust",
		sound = "SFX_Dodge_01",
		stages = {
			{
				at = 0,
				duration = 0.24,
				draw = "part",
				shape = "trail",
				color = "Gold",
				count = count(2, 4, 6),
				size = { 0.75, 0.22 },
				alpha = { 0.85, 0 },
			},
			{
				at = 0.02,
				duration = 0.40,
				draw = "part",
				shape = "dust",
				color = "DustGold",
				count = count(0, 3, 4),
				radius = 1.0,
				size = { 0.55, 0.28 },
				alpha = { 0.75, 0 },
			},
		},
	},
	Counter = {
		name = "Counter",
		cheap = "gold ring snap, 80 ms hold, no extra sparks",
		sound = "CUT_SFX_Crack",
		kick = { strength = 0.022, seconds = 0.20 },
		stages = {
			{
				at = 0,
				duration = 0.25,
				draw = "part",
				shape = "ring",
				role = "counterRing",
				color = "Gold",
				count = fixedCount(1),
				size = { 0.6, 2.4 },
				radius = 1.2,
				alpha = { 0.95, 0 },
				hold = 0.08,
			},
			{
				at = 0,
				duration = 0.22,
				draw = "part",
				shape = "spark",
				color = "White",
				count = count(0, 1, 2),
				speed = 7.5,
				size = { 0.14, 0.05 },
				gravity = -16,
			},
			{
				at = 0,
				duration = 0.25,
				draw = "overlay",
				role = "counterMark",
				color = "Gold",
				count = fixedCount(1),
				hold = 0.08,
			},
		},
	},
	Hurt = {
		name = "Hurt",
		cheap = "same red bearing edge and vig, 0.4 s, never reduced",
		sound = "SFX_Guide_Alert_01",
		fixed = true,
		kick = { strength = 0.015, seconds = 0.24 },
		stages = {
			{
				at = 0,
				duration = 0.40,
				draw = "overlay",
				role = "hurtBearing",
				color = "Danger",
				count = fixedCount(1),
			},
		},
	},
	Flare = {
		name = "Flare",
		cheap = "small burst core, 4 sparks, 1 cold arc ring; no smoke emitter, no orange dust",
		sound = "SFX_Trial_Flare_Blast",
		kick = { strength = 0.018, seconds = 0.32 },
		stages = {
			{
				at = 0,
				duration = 0.22,
				draw = "part",
				shape = "orb",
				color = "Gold",
				count = fixedCount(1),
				size = { 0.8, 2.4 },
				alpha = { 0.85, 0 },
			},
			{
				at = 0,
				duration = 0.28,
				draw = "part",
				shape = "ring",
				role = "coldArc",
				color = "Cold",
				count = count(1, 1, 2),
				size = { 1.2, 6.0 },
				radius = 0,
				alpha = { 0.85, 0 },
			},
			{
				at = 0,
				duration = 0.40,
				draw = "part",
				shape = "spark",
				color = "Gold",
				count = count(4, 8, 12),
				speed = 7.0,
				size = { 0.15, 0.05 },
				radius = 1.5,
				gravity = -12,
			},
			{
				at = 0,
				duration = 0.60,
				draw = "emitter",
				shape = "smoke",
				color = "Smoke",
				count = count(0, 1, 2),
				emit = count(0, 10, 16),
			},
			{
				at = 0,
				duration = 0.35,
				draw = "part",
				shape = "dust",
				color = "Orange",
				count = count(0, 3, 5),
				radius = 2.2,
				size = { 0.6, 0.3 },
				alpha = { 0.8, 0 },
			},
		},
	},
	FlareCaught = {
		name = "FlareCaught",
		cheap = "one spark on each caught enemy",
		stages = {
			{
				at = 0,
				duration = 0.22,
				draw = "part",
				shape = "spark",
				color = "Gold",
				count = count(1, 1, 2),
				speed = 6.5,
				size = { 0.14, 0.05 },
				gravity = -16,
			},
		},
	},
	-- Round 120 TRL-02: layered fire wall played as a looping recipe through
	-- FxKit. Three colour-ramp sheets (deep red base, orange mid, gold tip) at
	-- different heights and jitter speeds, split into z segments so the top edge
	-- never looks straight. LOW keeps all three sheets, the same roar and fewer
	-- segments, turns off smoke and drops most embers. The two reused emitters
	-- (Ash smoke, Mist embers) are named here for the client tier guard.
	FireWall = {
		name = "FireWall",
		loop = true,
		cheap = "3 layered sheets at 3 segments, 4 embers/s, no smoke, same roar; no heat grade",
		sound = "Trial_Fire_Roar",
		wallWidth = 10.0,
		segments = count(3, 4, 6),
		layers = {
			{
				role = "base",
				color = "FireDeep",
				x = 0.20,
				base = 0.0,
				height = 1.90,
				jitter = 0.26,
				speed = 2.3,
				phase = 0.0,
				thick = 0.28,
				alpha = 0.94,
			},
			{
				role = "mid",
				color = "FireOrange",
				x = 0.02,
				base = 1.05,
				height = 2.20,
				jitter = 0.34,
				speed = 3.2,
				phase = 1.7,
				thick = 0.26,
				alpha = 0.88,
			},
			{
				role = "tip",
				color = "FireGold",
				x = -0.16,
				base = 2.15,
				height = 2.50,
				jitter = 0.44,
				speed = 4.3,
				phase = 3.4,
				thick = 0.24,
				alpha = 0.84,
			},
		},
		emitters = {
			{
				source = "Ash",
				role = "fireSmoke",
				enabled = count(0, 1, 1),
				rate = count(0, 9, 14),
			},
			{
				source = "Mist",
				role = "fireEmbers",
				enabled = fixedCount(1),
				rate = count(4, 10, 16),
			},
		},
		stages = {},
	},
	-- Round 122 GFT-01: Lantern Ring. A gold ring of flat parts on the floor,
	-- built as a looping FxKit recipe. LOW keeps 8 dashes, HIGH 16. No new asset.
	LanternRing = {
		name = "LanternRing",
		loop = true,
		cheap = "8 flat gold dashes in a 4 stud ring, lower alpha pulse",
		sound = "CUT_SFX_PA_Chime",
		ring = {
			radius = 4.0,
			count = count(8, 12, 16),
			thickness = 0.16,
			length = 0.85,
			height = 0.06,
			color = "Gold",
			alpha = 0.9,
			pulse = 0.14,
			spin = 0.35,
		},
		stages = {},
	},
	-- Round 123 GFT-01 part 2: Warm Return, Red Entry, Compound Interest, False
	-- Light, Dust Step and Last Train. Every recipe runs through the same FxKit
	-- pool and tier counts; none of them creates a free part.
	WarmReturn = {
		name = "WarmReturn",
		cheap = "one warm orb, two sparks and two dust puffs",
		sound = "SFX_Sys_Reward_01",
		stages = {
			{
				at = 0,
				duration = 0.40,
				draw = "part",
				shape = "orb",
				color = "Warm",
				count = fixedCount(1),
				size = { 0.35, 1.45 },
				alpha = { 0.90, 0 },
			},
			{
				at = 0.04,
				duration = 0.36,
				draw = "part",
				shape = "spark",
				color = "Gold",
				colors = { "Gold", "Warm" },
				count = count(2, 3, 4),
				speed = 4.2,
				size = { 0.12, 0.04 },
				radius = 0.25,
				gravity = -5,
			},
			{
				at = 0,
				duration = 0.45,
				draw = "part",
				shape = "dust",
				color = "DustGold",
				count = count(2, 3, 4),
				radius = 1.1,
				size = { 0.45, 0.25 },
				alpha = { 0.70, 0 },
			},
		},
	},
	RedEntry = {
		name = "RedEntry",
		cheap = "one ink orb and three red sparks",
		sound = "CUT_SFX_Window_Type",
		kick = { strength = 0.006, seconds = 0.14 },
		stages = {
			{
				at = 0,
				duration = 0.24,
				draw = "part",
				shape = "orb",
				color = "Danger",
				count = fixedCount(1),
				size = { 0.30, 1.15 },
				alpha = { 0.90, 0 },
			},
			{
				at = 0,
				duration = 0.30,
				draw = "part",
				shape = "spark",
				color = "Danger",
				colors = { "Danger", "White" },
				count = count(3, 4, 6),
				speed = 5.5,
				size = { 0.12, 0.04 },
				gravity = -12,
			},
		},
	},
	RedEntryMark = {
		name = "RedEntryMark",
		loop = true,
		loopShape = "mark",
		cheap = "3 ink tally strokes over the target, slower pulse",
		ring = {
			radius = 0.55,
			count = count(3, 4, 5),
			thickness = 0.09,
			length = 0.62,
			height = 0.09,
			color = "Danger",
			alpha = 0.95,
			pulse = 0.22,
			spin = 0.8,
		},
		stages = {},
	},
	RedEntryRepeat = {
		name = "RedEntryRepeat",
		cheap = "one small ink orb and one snap spark",
		stages = {
			{
				at = 0,
				duration = 0.20,
				draw = "part",
				shape = "orb",
				color = "Danger",
				count = fixedCount(1),
				size = { 0.22, 0.95 },
				alpha = { 0.90, 0 },
			},
			{
				at = 0,
				duration = 0.22,
				draw = "part",
				shape = "spark",
				color = "White",
				count = count(1, 2, 3),
				speed = 4.5,
				size = { 0.10, 0.04 },
				gravity = -12,
			},
		},
	},
	CompoundInterest = {
		name = "CompoundInterest",
		cheap = "one small ledger tick and two gold sparks",
		sound = "UI_Click",
		stages = {
			{
				at = 0,
				duration = 0.30,
				draw = "part",
				shape = "orb",
				color = "Gold",
				count = fixedCount(1),
				size = { 0.20, 0.70 },
				alpha = { 0.85, 0 },
			},
			{
				at = 0,
				duration = 0.28,
				draw = "part",
				shape = "spark",
				color = "Gold",
				colors = { "Gold", "Warm" },
				count = count(2, 3, 4),
				speed = 3.6,
				size = { 0.10, 0.04 },
				radius = 0.2,
				gravity = -4,
			},
		},
	},
	FalseLight = {
		name = "FalseLight",
		loop = true,
		loopShape = "shards",
		cheap = "3 flickering white shards for the decoy",
		sound = "SFX_Moth_Wings",
		ring = {
			radius = 0.80,
			count = count(3, 4, 5),
			thickness = 0.14,
			length = 0.60,
			height = 0.14,
			color = "White",
			alpha = 0.90,
			pulse = 0.45,
			spin = 2.4,
		},
		stages = {},
	},
	DustStep = {
		name = "DustStep",
		cheap = "4 pooled dust puffs (6 on high), no extra ring",
		sound = "SFX_Swing_01",
		stages = {
			{
				at = 0,
				duration = 0.60,
				draw = "part",
				shape = "dust",
				color = "DustGold",
				count = count(4, 5, 6),
				radius = 1.5,
				size = { 0.55, 0.28 },
				alpha = { 0.78, 0 },
			},
			{
				at = 0,
				duration = 0.35,
				draw = "part",
				shape = "spark",
				color = "DustGold",
				count = count(1, 2, 3),
				speed = 2.8,
				size = { 0.10, 0.04 },
				gravity = -5,
			},
		},
	},
	LastTrain = {
		name = "LastTrain",
		cheap = "windup glint, one gold flash, one trail block and four sparks",
		sound = "CUT_SFX_Tunnel_Rush",
		windUp = 0.6,
		kick = { strength = 0.030, seconds = 0.45 },
		stages = {
			{
				at = 0,
				duration = 0.60,
				draw = "part",
				shape = "orb",
				role = "windup",
				color = "Gold",
				count = fixedCount(1),
				size = { 0.14, 0.55 },
				alpha = { 0.95, 0.25 },
			},
			{
				at = 0.60,
				duration = 0.28,
				draw = "part",
				shape = "orb",
				color = "White",
				count = fixedCount(1),
				size = { 1.0, 4.4 },
				alpha = { 0.92, 0 },
			},
			{
				at = 0.60,
				duration = 0.42,
				draw = "part",
				shape = "ring",
				color = "Gold",
				count = count(0, 1, 1),
				size = { 1.6, 6.2 },
				radius = 0,
				alpha = { 0.88, 0 },
				hold = 0.05,
			},
			{
				at = 0.60,
				duration = 0.55,
				draw = "part",
				shape = "trail",
				color = "Gold",
				count = count(1, 2, 3),
				size = { 1.15, 0.45 },
				alpha = { 0.80, 0 },
			},
			{
				at = 0.60,
				duration = 0.42,
				draw = "part",
				shape = "spark",
				color = "Gold",
				colors = { "Gold", "White", "Warm" },
				count = count(4, 6, 8),
				speed = 10.0,
				size = { 0.16, 0.05 },
				gravity = -10,
			},
			{
				at = 0.64,
				duration = 0.60,
				draw = "part",
				shape = "dust",
				color = "Warm",
				count = count(0, 3, 5),
				radius = 2.4,
				size = { 0.60, 0.30 },
				alpha = { 0.80, 0 },
			},
		},
	},
	-- Named reference variants the look sheet asks for.
	ColdArc = {
		name = "ColdArc",
		cheap = "one cold blue arc, one white tip spark",
		sound = "SFX_Swing_01",
		stages = {
			{
				at = 0,
				duration = 0.16,
				draw = "part",
				shape = "arc",
				color = "Cold",
				colors = { "Cold", "White", "Cold" },
				count = count(1, 2, 3),
				width = 0.24,
				thick = 0.09,
				lag = 0.04,
				span = 0.07,
			},
			{
				at = 0,
				duration = 0.14,
				draw = "part",
				shape = "spark",
				color = "White",
				count = count(1, 2, 3),
				speed = 4.0,
				size = { 0.10, 0.05 },
				radius = 0.15,
			},
		},
	},
	OrangeBurst = {
		name = "OrangeBurst",
		cheap = "no ground burst ring (count 0), recipe timing kept",
		stages = {
			{
				at = 0,
				duration = 0.34,
				draw = "part",
				shape = "ring",
				role = "orangeBurst",
				color = "Orange",
				count = count(0, 1, 2),
				size = { 0.9, 2.9 },
				radius = 1.4,
				alpha = { 0.85, 0 },
				hold = 0.06,
			},
			{
				at = 0,
				duration = 0.40,
				draw = "part",
				shape = "dust",
				color = "Orange",
				count = count(0, 4, 6),
				radius = 1.8,
				size = { 0.55, 0.28 },
				alpha = { 0.8, 0 },
			},
		},
	},
	Gift = {
		name = "Gift",
		cheap = "one gold mote and two burst sparks",
		sound = "SFX_Sys_Reward_01",
		stages = {
			{
				at = 0,
				duration = 0.55,
				draw = "part",
				shape = "orb",
				role = "giftMote",
				color = "Gold",
				count = fixedCount(1),
				size = { 0.55, 0.30 },
				alpha = { 0.95, 0.1 },
			},
			{
				at = 0.55,
				duration = 0.25,
				draw = "part",
				shape = "spark",
				color = "Gold",
				count = count(2, 3, 4),
				speed = 6.5,
				size = { 0.14, 0.05 },
				gravity = -16,
			},
		},
	},
	CoreCut = {
		name = "CoreCut",
		cheap = "4 sparks and one orb, no extra ring",
		sound = "SFX_Sys_Reward_01",
		stages = {
			{
				at = 0,
				duration = 0.32,
				draw = "part",
				shape = "orb",
				color = "White",
				count = fixedCount(1),
				size = { 0.6, 2.4 },
				alpha = { 0.95, 0 },
			},
			{
				at = 0,
				duration = 0.30,
				draw = "part",
				shape = "spark",
				color = "Gold",
				count = count(4, 6, 8),
				speed = 8.0,
				size = { 0.16, 0.05 },
				gravity = -16,
			},
			{
				at = 0,
				duration = 0.35,
				draw = "part",
				shape = "dust",
				color = "DustGold",
				count = count(0, 3, 4),
				radius = 1.4,
				size = { 0.55, 0.30 },
				alpha = { 0.75, 0 },
			},
		},
	},
	WardenSpawn = {
		name = "WardenSpawn",
		cheap = "4 rising sparks and one orb; same presence tell",
		stages = {
			{
				at = 0,
				duration = 0.30,
				draw = "part",
				shape = "orb",
				color = "Warm",
				count = fixedCount(1),
				size = { 0.5, 2.1 },
				alpha = { 0.95, 0 },
			},
			{
				at = 0,
				duration = 0.32,
				draw = "part",
				shape = "spark",
				color = "Gold",
				count = count(4, 6, 8),
				speed = 7.6,
				size = { 0.16, 0.05 },
				radius = 0.2,
				gravity = -8,
			},
		},
	},
	-- Enemy tells are gameplay-readable, never cosmetic. Every tier resolves to
	-- the same counts and timings; TrialEnemyAnim keeps drawing them unchanged.
	Tell = {
		name = "Tell",
		cheap = "none: tell markers keep the same size, colour and duration on every tier",
		fixed = true,
		stages = {
			{
				at = 0,
				duration = 1.0,
				draw = "highlight",
				role = "tellGold",
				color = "Gold",
				count = fixedCount(1),
			},
			{
				at = 0,
				duration = 1.0,
				draw = "part",
				shape = "ring",
				role = "tellMarker",
				color = "Gold",
				count = fixedCount(1),
				size = { 1.0, 1.0 },
				alpha = { 0.9, 0.9 },
			},
		},
	},
}

FxData.Recipes = table.freeze(recipes)

function FxData.normalizeTier(value: unknown): Tier
	if value == "low" then
		return "low"
	elseif value == "medium" then
		return "medium"
	elseif value == "high" then
		return "high"
	end
	return "high"
end

function FxData.budget(tier: string): { MaxParts: number, BurstsPerSecond: number, Shake: number }
	local t = FxData.normalizeTier(tier)
	return FxData.Budget[t]
end

function FxData.resolve(name: string, tier: string?): ResolvedRecipe?
	local recipe = FxData.Recipes[name]
	if recipe == nil then
		return nil
	end
	local t: Tier = FxData.normalizeTier(tier)
	local resolvedStages: { ResolvedStage } = {}
	for _, stage in recipe.stages do
		local copied = table.clone(stage :: any)
		copied.count = if recipe.fixed == true then stage.count.high else (stage.count[t] or stage.count.high)
		if stage.emit ~= nil then
			copied.emit = if recipe.fixed == true then stage.emit.high else (stage.emit[t] or stage.emit.high)
		end
		table.insert(resolvedStages, copied :: ResolvedStage)
	end
	local resolvedLayers: { FireLayer }? = nil
	local recipeLayers = recipe.layers
	if recipeLayers ~= nil then
		local layersOut: { FireLayer } = {}
		for _, layer in recipeLayers do
			table.insert(layersOut, table.clone(layer))
		end
		resolvedLayers = layersOut
	end
	local resolvedEmitters: { ResolvedEmitterSpec }? = nil
	local recipeEmitters = recipe.emitters
	if recipeEmitters ~= nil then
		local emittersOut: { ResolvedEmitterSpec } = {}
		for _, emitter in recipeEmitters do
			table.insert(emittersOut, {
				source = emitter.source,
				role = emitter.role,
				enabled = if recipe.fixed == true
					then emitter.enabled.high
					else (emitter.enabled[t] or emitter.enabled.high),
				rate = if recipe.fixed == true then emitter.rate.high else (emitter.rate[t] or emitter.rate.high),
			})
		end
		resolvedEmitters = emittersOut
	end
	local resolvedSegments: number? = nil
	if recipe.loop == true and recipe.segments ~= nil then
		resolvedSegments = if recipe.fixed == true
			then recipe.segments.high
			else (recipe.segments[t] or recipe.segments.high)
	end
	local resolvedRing: ResolvedRing? = nil
	local recipeRing = recipe.ring
	if recipeRing ~= nil then
		resolvedRing = {
			radius = recipeRing.radius,
			count = if recipe.fixed == true
				then recipeRing.count.high
				else (recipeRing.count[t] or recipeRing.count.high),
			thickness = recipeRing.thickness,
			length = recipeRing.length,
			height = recipeRing.height,
			color = recipeRing.color,
			alpha = recipeRing.alpha,
			pulse = recipeRing.pulse,
			spin = recipeRing.spin,
		}
	end
	return {
		name = recipe.name,
		tier = t,
		loop = recipe.loop == true,
		wallWidth = recipe.wallWidth,
		segments = resolvedSegments,
		layers = resolvedLayers,
		ring = resolvedRing,
		loopShape = recipe.loopShape,
		emitters = resolvedEmitters,
		stages = resolvedStages,
		sound = recipe.sound,
		hitstop = recipe.hitstop,
		kick = recipe.kick,
		cheap = recipe.cheap,
		fixed = recipe.fixed == true,
		windUp = recipe.windUp,
	}
end

-- Total pooled parts a recipe asks for on a tier (emitters and overlays are
-- not base parts). Used by the spec to prove low runs fewer parts than high.
function FxData.recipePartCount(name: string, tier: string?): number
	local resolved = FxData.resolve(name, tier)
	if resolved == nil then
		return 0
	end
	local total = 0
	if resolved.loop == true and resolved.layers ~= nil and resolved.segments ~= nil then
		total += #resolved.layers * resolved.segments
	end
	if resolved.loop == true and resolved.ring ~= nil then
		total += resolved.ring.count
	end
	for _, stage in resolved.stages do
		if stage.draw == "part" then
			total += stage.count
		end
	end
	return total
end

function FxData.sameTimings(a: ResolvedRecipe?, b: ResolvedRecipe?): boolean
	if a == nil or b == nil or #a.stages ~= #b.stages then
		return false
	end
	for index, stageA in a.stages do
		local stageB = b.stages[index]
		if stageA.at ~= stageB.at or stageA.duration ~= stageB.duration then
			return false
		end
	end
	return a.windUp == b.windUp
end

-- ------------------------------------------------------------ pool ledger
-- Pure budget bookkeeping the real FxKit uses for every spawned part and every
-- burst. Lune specs can drive the same functions for the 10-restart leak test.

function FxData.newLedger(tier: string?): Ledger
	local t: Tier = FxData.normalizeTier(tier)
	local b = FxData.Budget[t]
	return {
		tier = t,
		maxParts = b.MaxParts,
		burstsPerSecond = b.BurstsPerSecond,
		live = 0,
		peak = 0,
		created = 0,
		bursts = {},
		dropped = 0,
	}
end

function FxData.configureLedger(ledger: Ledger, tier: string?): ()
	local t: Tier = FxData.normalizeTier(tier)
	local b = FxData.Budget[t]
	ledger.tier = t
	ledger.maxParts = b.MaxParts
	ledger.burstsPerSecond = b.BurstsPerSecond
end

function FxData.allowBurst(ledger: Ledger, now: number): boolean
	local kept: { number } = {}
	for _, at in ledger.bursts do
		if now - at < 1.0 then
			table.insert(kept, at)
		end
	end
	ledger.bursts = kept
	if #kept >= ledger.burstsPerSecond then
		ledger.dropped += 1
		return false
	end
	table.insert(ledger.bursts, now)
	return true
end

function FxData.acquirePart(ledger: Ledger): boolean
	if ledger.live >= ledger.maxParts then
		ledger.dropped += 1
		return false
	end
	ledger.live += 1
	if ledger.live > ledger.peak then
		ledger.peak = ledger.live
	end
	return true
end

function FxData.releasePart(ledger: Ledger, amount: number?): ()
	local n = amount or 1
	ledger.live = math.max(0, ledger.live - n)
end

function FxData.noteCreated(ledger: Ledger, amount: number?): ()
	ledger.created += amount or 1
end

function FxData.resetRun(ledger: Ledger): ()
	ledger.live = 0
	ledger.bursts = {}
end

function FxData.resetPool(ledger: Ledger): ()
	ledger.live = 0
	ledger.created = 0
	ledger.bursts = {}
end

return FxData
