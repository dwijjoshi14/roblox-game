--!strict
--[[
	ConductorRig.luau (shared, pure)
	Round 127 ART-01: The Conductor's compact rig, mesh part anchors, frame set
	and attack frames.

	Chosen rig: COMPACT RIG, not a skinned mesh. 14 MeshParts driven by joint
	CFrames from server snapshots. It fits the Trial Three ceiling with 140
	worst-wave parts + 27 boss parts = 167 <= 170, and it avoids skinning cost
	on a phone at 568x320.

	Mesh parts are built by blender/conductor_assets.py (Blender 4.2.9) and
	imported as templates in assets/models/Conductor.rbxmx. All numbers here
	are plain arrays and scalars so Lune tests read them without Roblox.

	Frame set: Idle, Walk, Turn, BatonRaise, BatonStrike, CoatOff, Stagger and
	Death, plus one AttackFrames entry for every existing attack. Each attack
	frame hits at exactly its existing tell and recovers in exactly its
	existing recovery. Damage and phase numbers live unchanged in BossData.
--]]

local ConductorRig = {}

local FIELDS = {
	"rootY",
	"rootPitch",
	"rootRoll",
	"rootYaw",
	"rootForward",
	"torsoPitch",
	"torsoYaw",
	"torsoRoll",
	"headPitch",
	"headYaw",
	"headRoll",
	"hatPitch",
	"hatRoll",
	"armLPitch",
	"armLRoll",
	"armLYaw",
	"elbowL",
	"armRPitch",
	"armRRoll",
	"armRYaw",
	"elbowR",
	"batonPitch",
	"batonRoll",
	"legLPitch",
	"legLRoll",
	"legRPitch",
	"legRRoll",
	"coatPitch",
	"coatYaw",
	"coatRoll",
	"coatUp",
	"coatBack",
	"coatSide",
	"batonDrop",
}
ConductorRig.Fields = FIELDS

local function pose(base: { [string]: any }?, over: { [string]: any }?): { [string]: any }
	local out: { [string]: any } = {}
	for _, field in FIELDS do
		out[field] = if base ~= nil and base[field] ~= nil then base[field] else 0
	end
	if over ~= nil then
		for key, value in over do
			out[key] = value
		end
	end
	return out
end

local function key(t: number, base: { [string]: any }?, over: { [string]: any }?): { [string]: any }
	local out = pose(base, over)
	out.t = t
	return out
end

-- ---------------------------------------------------------------- rig anchors

ConductorRig.Rig = {
	Skinned = false,
	Kind = "compact",
	BodyParts = 14,
	MeshSet = "Conductor",
	Order = {
		"Head",
		"Hat",
		"Torso",
		"Coat",
		"ArmLUpper",
		"ArmLLower",
		"GloveL",
		"ArmRUpper",
		"ArmRLower",
		"GloveR",
		"Baton",
		"WatchChain",
		"LegL",
		"LegR",
	},
	-- Rest joint positions relative to the parent joint in Roblox local space
	-- (+X is the Conductor's left, +Y is up, -Z is forward).
	Joints = {
		Torso = { parent = "Root", offset = { 0, 2.80, 0 }, part = "Cond_Torso" },
		Head = { parent = "Torso", offset = { 0, 1.64, 0 }, part = "Cond_Head" },
		Hat = { parent = "Head", offset = { 0, 0.74, 0 }, part = "Cond_Hat" },
		Coat = { parent = "Torso", offset = { 0, 0, 0 }, part = "Cond_Coat" },
		WatchChain = { parent = "Torso", offset = { 0, 0, 0 }, part = "Cond_WatchChain" },
		ArmLUpper = { parent = "Torso", offset = { 0.93, 1.43, 0 }, part = "Cond_ArmLUpper" },
		ArmLLower = { parent = "ArmLUpper", offset = { 0.07, -0.89, 0 }, part = "Cond_ArmLLower" },
		GloveL = { parent = "ArmLLower", offset = { 0, -0.87, -0.02 }, part = "Cond_GloveL" },
		ArmRUpper = { parent = "Torso", offset = { -0.93, 1.43, 0 }, part = "Cond_ArmRUpper" },
		ArmRLower = { parent = "ArmRUpper", offset = { -0.07, -0.89, 0 }, part = "Cond_ArmRLower" },
		GloveR = { parent = "ArmRLower", offset = { 0, -0.87, -0.02 }, part = "Cond_GloveR" },
		Baton = { parent = "GloveR", offset = { 0, -0.05, -0.03 }, part = "Cond_Baton" },
		LegL = { parent = "Root", offset = { 0.36, 2.72, 0 }, part = "Cond_LegL" },
		LegR = { parent = "Root", offset = { -0.36, 2.72, 0 }, part = "Cond_LegR" },
	},
	-- Mesh bounding-box centre relative to its own joint (the part CFrame is
	-- jointCFrame * CFrame.new(centre)).
	Centre = {
		Head = { 0, 0.3975, -0.065 },
		Hat = { 0, 0.2463, -0.1473 },
		Torso = { 0, 0.6696, -0.012 },
		Coat = { 0, -0.1116, 0.094 },
		ArmLUpper = { 0.03, -0.3466, 0 },
		ArmLLower = { 0, -0.4296, -0.0184 },
		GloveL = { -0.0385, -0.1617, -0.0166 },
		ArmRUpper = { -0.03, -0.3466, 0 },
		ArmRLower = { 0, -0.4296, -0.0184 },
		GloveR = { 0.0385, -0.1617, -0.0166 },
		Baton = { 0, -0.7782, -0.03 },
		WatchChain = { -0.1129, 0.8524, -0.4338 },
		LegL = { 0, -1.3573, -0.205 },
		LegR = { 0, -1.3573, -0.205 },
	},
	-- Part size in studs, taken from the Studio 3D Importer result. Round 128
	-- QA-01 baked the real mesh bounds (AssetService:CreateMeshPartAsync) into
	-- MeshBounds; Rig.Size stays the target used for each part.
	Size = {
		Head = { 0.65, 0.9849, 0.73 },
		Hat = { 0.966, 0.6373, 1.2933 },
		Torso = { 1.46, 1.9391, 0.8688 },
		Coat = { 2.1415, 4.0433, 1.2039 },
		ArmLUpper = { 0.5, 1.1333, 0.48 },
		ArmLLower = { 0.36, 0.8673, 0.3456 },
		GloveL = { 0.3181, 0.4435, 0.3058 },
		ArmRUpper = { 0.5, 1.1333, 0.48 },
		ArmRLower = { 0.36, 0.8673, 0.3456 },
		GloveR = { 0.3181, 0.4435, 0.3058 },
		Baton = { 0.154, 1.4838, 0.1465 },
		WatchChain = { 0.8205, 0.7155, 0.0925 },
		LegL = { 0.5399, 2.7254, 0.95 },
		LegR = { 0.5399, 2.7254, 0.95 },
	},
	-- Real mesh bounds returned by AssetService:CreateMeshPartAsync in Studio
	-- (round 128 QA-01). Every Conductor part Size must match its bound.
	MeshBounds = {
		Head = { 0.65, 0.984925, 0.73 },
		Hat = { 0.966, 0.637347, 1.293293 },
		Torso = { 1.46, 1.939135, 0.868799 },
		Coat = { 2.141495, 4.043268, 1.203931 },
		ArmLUpper = { 0.5, 1.133287, 0.48 },
		ArmLLower = { 0.36, 0.86731, 0.345644 },
		GloveL = { 0.318072, 0.443469, 0.305759 },
		ArmRUpper = { 0.5, 1.133287, 0.48 },
		ArmRLower = { 0.36, 0.86731, 0.345644 },
		GloveR = { 0.318072, 0.443469, 0.305759 },
		Baton = { 0.154, 1.483848, 0.146463 },
		WatchChain = { 0.820471, 0.715471, 0.0925 },
		LegL = { 0.539915, 2.725413, 0.95 },
		LegR = { 0.539915, 2.725413, 0.95 },
	},
	-- Base RGB 0..255 (enamel coat #0F384C, gold #FFC857 only on baton and chain).
	Colour = {
		Coat = { 15, 56, 76 },
		Hat = { 10, 21, 34 },
		Torso = { 226, 216, 200 },
		Head = { 226, 212, 190 },
		Glove = { 238, 241, 245 },
		Leg = { 18, 22, 30 },
		Gold = { 255, 200, 87 },
	},
	Material = {
		Baton = "Neon",
		WatchChain = "SmoothPlastic",
		default = "SmoothPlastic",
	},
}

-- Which joint carries which mesh part (one table entry per body MeshPart).
ConductorRig.PartJoint = {
	Head = "Head",
	Hat = "Hat",
	Torso = "Torso",
	Coat = "Coat",
	ArmLUpper = "ArmLUpper",
	ArmLLower = "ArmLLower",
	GloveL = "GloveL",
	ArmRUpper = "ArmRUpper",
	ArmRLower = "ArmRLower",
	GloveR = "GloveR",
	Baton = "Baton",
	WatchChain = "WatchChain",
	LegL = "LegL",
	LegR = "LegR",
}

-- ---------------------------------------------------------------- base frame set

local IDLE_0 = pose(nil, {
	headPitch = 0.02,
	elbowL = 0.08,
	armRPitch = 0.06,
	elbowR = 0.14,
	batonPitch = 0.04,
	legLRoll = 0.02,
	legRRoll = -0.02,
})
local IDLE_1 = pose(IDLE_0, {
	rootY = 0.035,
	torsoPitch = -0.022,
	headPitch = 0.012,
	headYaw = 0.015,
	armLRoll = 0.02,
	armRRoll = -0.02,
	elbowL = 0.11,
	elbowR = 0.17,
	batonPitch = 0.07,
	coatUp = 0.012,
})
local IDLE_2 = pose(IDLE_0, {
	rootY = 0.05,
	torsoPitch = -0.034,
	headYaw = 0.022,
	armLPitch = 0.015,
	armRPitch = 0.05,
	elbowL = 0.12,
	elbowR = 0.19,
	batonPitch = 0.08,
	coatBack = 0.02,
	coatUp = 0.018,
})
local IDLE_3 = pose(IDLE_0, {
	rootY = 0.022,
	torsoPitch = -0.008,
	headYaw = 0.008,
	elbowL = 0.09,
	elbowR = 0.15,
	batonPitch = 0.05,
	coatBack = 0.008,
})
local IDLE_4 = pose(IDLE_0)

local WALK_0 = pose(nil, {
	legLPitch = 0.55,
	legRPitch = -0.42,
	armLPitch = -0.35,
	armRPitch = 0.16,
	elbowL = 0.16,
	elbowR = 0.28,
	batonPitch = 0.08,
	torsoPitch = -0.06,
	torsoYaw = 0.09,
	headYaw = -0.04,
	coatPitch = 0.04,
	coatBack = 0.07,
	coatRoll = 0.035,
})
local WALK_1 = pose(WALK_0, {
	rootY = 0.1,
	legLPitch = 0.12,
	legRPitch = 0.1,
	armLPitch = -0.08,
	armRPitch = 0.08,
	torsoYaw = 0,
	headYaw = 0,
	coatBack = 0.11,
	coatRoll = 0,
})
local WALK_2 = pose(WALK_0, {
	rootY = 0,
	legLPitch = -0.42,
	legRPitch = 0.55,
	armLPitch = 0.28,
	armRPitch = -0.1,
	torsoYaw = -0.09,
	headYaw = 0.04,
	coatRoll = -0.035,
})
local WALK_3 = pose(WALK_0, {
	rootY = 0.1,
	legLPitch = 0.1,
	legRPitch = 0.12,
	armLPitch = 0.08,
	armRPitch = 0.04,
	torsoYaw = 0,
	headYaw = 0,
	coatBack = 0.11,
	coatRoll = 0,
})
local WALK_4 = pose(WALK_0)

local TURN_0 = pose(nil, {
	torsoYaw = 0.22,
	headYaw = 0.45,
	coatYaw = -0.22,
	coatRoll = 0.2,
	armLRoll = 0.12,
	armRRoll = -0.1,
	rootY = 0.03,
})
local TURN_1 = pose(TURN_0, {
	torsoYaw = 0.35,
	headYaw = 0.55,
	coatYaw = -0.36,
	coatRoll = 0.3,
	coatBack = 0.12,
	rootY = 0.05,
})
local TURN_2 = pose(TURN_0, {
	torsoYaw = 0.12,
	headYaw = 0.2,
	coatYaw = -0.12,
	coatRoll = 0.12,
	coatBack = 0.04,
	rootY = 0.02,
})
local TURN_3 = pose(nil)

local RAISE_0 = pose(nil, {
	armRPitch = 0.1,
	elbowR = 0.18,
	batonPitch = 0.05,
	elbowL = 0.1,
	armLPitch = 0.05,
})
local RAISE_1 = pose(RAISE_0, {
	torsoYaw = 0.2,
	torsoPitch = 0.03,
	armRPitch = 0.55,
	armRRoll = -0.4,
	elbowR = 0.75,
	batonPitch = -0.25,
	armLPitch = 0.3,
	armLRoll = 0.25,
	elbowL = 0.45,
	coatRoll = 0.08,
	rootY = 0.03,
})
local RAISE_2 = pose(RAISE_0, {
	torsoYaw = 0.46,
	torsoPitch = 0.08,
	headYaw = -0.15,
	headPitch = 0.06,
	armRPitch = -2.35,
	armRRoll = -0.28,
	elbowR = 0.8,
	batonPitch = -0.55,
	armLPitch = 0.5,
	armLRoll = 0.3,
	elbowL = 0.55,
	coatRoll = -0.12,
	coatBack = 0.12,
	rootY = 0.07,
	legLPitch = 0.12,
	legRPitch = -0.1,
})
local RAISE_3 = pose(RAISE_2, {
	rootY = 0.09,
	torsoYaw = 0.5,
	armRPitch = -2.45,
	batonPitch = -0.6,
})

local STRIKE_0 = pose(RAISE_3)
local STRIKE_1 = pose(nil, {
	torsoYaw = -0.38,
	torsoPitch = -0.22,
	rootForward = 0.34,
	rootY = -0.08,
	armRPitch = 1.1,
	armRRoll = -0.08,
	elbowR = 0.06,
	batonPitch = 0.3,
	armLPitch = -0.4,
	armLRoll = 0.35,
	elbowL = 0.4,
	legLPitch = 0.36,
	legRPitch = -0.24,
	coatBack = 0.26,
	coatYaw = 0.22,
	headYaw = 0.15,
	headPitch = -0.05,
})
local STRIKE_2 = pose(STRIKE_1, {
	torsoYaw = -0.48,
	armRPitch = 1.28,
	armRRoll = 0.22,
	batonPitch = 0.42,
	rootForward = 0.24,
	coatBack = 0.16,
})
local STRIKE_3 = pose(nil, {
	armRPitch = 0.2,
	armRRoll = -0.08,
	elbowR = 0.4,
	batonPitch = 0.08,
	elbowL = 0.14,
	armLPitch = 0.04,
	legLPitch = 0.1,
	legRPitch = -0.08,
})

local COAT_0 = pose(nil, {
	torsoPitch = 0.08,
	headPitch = 0.04,
	elbowL = 0.15,
	elbowR = 0.2,
	batonPitch = 0.05,
})
local COAT_1 = pose(COAT_0, {
	rootY = 0.05,
	torsoPitch = 0.12,
	torsoYaw = 0.16,
	armLPitch = 1.35,
	armLRoll = 0.5,
	elbowL = 1.5,
	armRPitch = 1.3,
	armRRoll = -0.5,
	elbowR = 1.4,
	batonPitch = -0.2,
	coatPitch = -0.22,
	coatUp = 0.1,
	headPitch = -0.05,
})
local COAT_2 = pose(COAT_0, {
	rootY = -0.1,
	torsoPitch = -0.2,
	torsoYaw = -0.35,
	headPitch = -0.15,
	armLPitch = 0.25,
	armLRoll = 0.48,
	elbowL = 0.25,
	armRPitch = 0.35,
	armRRoll = -0.48,
	elbowR = 0.25,
	batonPitch = 0.35,
	coatPitch = -0.85,
	coatYaw = 0.5,
	coatRoll = 0.7,
	coatUp = 0.65,
	coatBack = 1.0,
	coatSide = 0.4,
	legLRoll = 0.1,
	legRRoll = -0.1,
	legLPitch = 0.14,
	legRPitch = -0.12,
})
local COAT_3 = pose(COAT_0, {
	rootY = 0.02,
	torsoPitch = -0.06,
	torsoYaw = -0.18,
	armLPitch = 0.12,
	armLRoll = 0.35,
	elbowL = 0.25,
	armRPitch = 0.2,
	armRRoll = -0.35,
	elbowR = 0.3,
	batonPitch = 0.2,
	coatPitch = -1.4,
	coatYaw = 0.7,
	coatRoll = 1.2,
	coatUp = 0.9,
	coatBack = 1.9,
	coatSide = 0.9,
})
local COAT_4 = pose(COAT_0, {
	torsoPitch = -0.02,
	armLPitch = 0.06,
	armLRoll = 0.2,
	elbowL = 0.4,
	armRPitch = 0.08,
	armRRoll = -0.18,
	elbowR = 0.42,
	batonPitch = 0.1,
	coatPitch = -1.95,
	coatYaw = 0.9,
	coatRoll = 1.9,
	coatUp = 0.7,
	coatBack = 2.5,
	coatSide = 1.5,
})

local STAGGER_0 = pose(nil, {
	rootPitch = 0.06,
	rootY = -0.08,
	rootForward = -0.24,
	torsoPitch = 0.28,
	headPitch = 0.28,
	armLPitch = -0.3,
	armLRoll = 0.85,
	elbowL = 0.35,
	armRPitch = -0.2,
	armRRoll = -0.85,
	elbowR = 0.35,
	batonPitch = -0.2,
	legLPitch = -0.22,
	legRPitch = 0.34,
	coatBack = 0.22,
	coatPitch = -0.12,
})
local STAGGER_1 = pose(STAGGER_0, {
	rootPitch = 0.09,
	rootY = -0.14,
	rootForward = -0.42,
	torsoPitch = 0.38,
	headPitch = 0.36,
	armLRoll = 1.0,
	armRRoll = -1.0,
	coatBack = 0.4,
	coatRoll = 0.1,
})
local STAGGER_2 = pose(STAGGER_0, {
	rootPitch = 0.03,
	rootY = -0.08,
	rootForward = -0.2,
	torsoPitch = 0.2,
	headPitch = 0.16,
	armLPitch = -0.1,
	armLRoll = 0.45,
	elbowL = 0.3,
	armRPitch = 0.14,
	armRRoll = -0.4,
	elbowR = 0.42,
	batonPitch = 0.1,
	legLPitch = -0.12,
	legRPitch = 0.18,
	coatBack = 0.16,
})
local STAGGER_3 = pose(nil, {
	torsoPitch = 0.05,
	headPitch = 0.04,
	elbowL = 0.15,
	elbowR = 0.25,
	armLRoll = 0.12,
	armRRoll = -0.12,
})

local DEATH_0 = pose(nil, {
	rootPitch = 0.08,
	torsoPitch = 0.3,
	headPitch = 0.4,
	armLPitch = -0.2,
	armLRoll = 0.9,
	elbowL = 0.3,
	armRPitch = -0.15,
	armRRoll = -0.9,
	elbowR = 0.3,
	batonPitch = -0.2,
	legLPitch = -0.15,
	legRPitch = 0.2,
	coatBack = 0.16,
	batonDrop = 0,
})
local DEATH_1 = pose(DEATH_0, {
	rootY = -0.55,
	rootPitch = 0.2,
	torsoPitch = 0.36,
	headPitch = 0.3,
	armLPitch = 0.1,
	armLRoll = 1.05,
	armRPitch = 0.1,
	armRRoll = -1.05,
	legLPitch = 0.42,
	legRPitch = -0.28,
	coatBack = 0.24,
	batonPitch = -0.4,
	batonDrop = 0.2,
})
local DEATH_2 = pose(DEATH_0, {
	rootY = 0.1,
	rootPitch = 0.92,
	torsoPitch = 0.18,
	headPitch = 0.35,
	hatPitch = -0.4,
	hatRoll = 0.35,
	armLPitch = 0.1,
	armLRoll = 1.3,
	elbowL = 0.25,
	armRPitch = 0.1,
	armRRoll = -1.25,
	elbowR = 0.2,
	batonPitch = 0.1,
	legLPitch = 0.34,
	legRPitch = 0.12,
	legLRoll = 0.14,
	legRRoll = -0.12,
	coatBack = 0.3,
	coatRoll = 0.16,
	batonDrop = 0.85,
})
local DEATH_3 = pose(DEATH_2, {
	rootY = 0.26,
	rootPitch = 1.48,
	torsoPitch = 0.06,
	headPitch = 0.16,
	hatPitch = -0.55,
	hatRoll = 0.5,
	armLRoll = 1.35,
	armRRoll = -1.3,
	elbowL = 0.18,
	elbowR = 0.12,
	legLPitch = 0.2,
	legRPitch = 0.06,
	coatBack = 0.38,
	coatRoll = 0.12,
	batonDrop = 1,
})
local DEATH_4 = pose(DEATH_3, {
	rootY = 0.23,
	rootPitch = 1.5,
	headPitch = 0.12,
})
local DEATH_5 = pose(DEATH_4)

ConductorRig.Clips = {
	Idle = {
		Loop = true,
		TimeScalePhase3 = 1.35,
		Keys = {
			key(0, IDLE_0),
			key(0.6, IDLE_1),
			key(1.2, IDLE_2),
			key(1.8, IDLE_3),
			key(2.4, IDLE_4),
		},
	},
	Walk = {
		Loop = true,
		TimeScalePhase3 = 1.3,
		Keys = {
			key(0, WALK_0),
			key(0.18, WALK_1),
			key(0.36, WALK_2),
			key(0.54, WALK_3),
			key(0.72, WALK_4),
		},
	},
	Turn = {
		Loop = false,
		Keys = {
			key(0, TURN_0),
			key(0.14, TURN_1),
			key(0.3, TURN_2),
			key(0.42, TURN_3),
		},
	},
	BatonRaise = {
		Loop = false,
		SoundCue = "SFX_Tell_Close",
		Keys = {
			key(0, RAISE_0),
			key(0.2, RAISE_1),
			key(0.42, RAISE_2),
			key(0.55, RAISE_3),
		},
	},
	BatonStrike = {
		Loop = false,
		SoundCue = "SFX_Swing_01",
		Keys = {
			key(0, STRIKE_0),
			key(0.12, STRIKE_1),
			key(0.2, STRIKE_2),
			key(0.32, STRIKE_3),
		},
	},
	CoatOff = {
		Loop = false,
		SoundCue = "SFX_Shutter_Wipe",
		HideCoatAt = 0.55,
		Keys = {
			key(0, COAT_0),
			key(0.1, COAT_1),
			key(0.26, COAT_2),
			key(0.42, COAT_3),
			key(0.55, COAT_4),
		},
	},
	Stagger = {
		Loop = false,
		Keys = {
			key(0, STAGGER_0),
			key(0.18, STAGGER_1),
			key(0.45, STAGGER_2),
			key(0.9, STAGGER_3),
		},
	},
	Death = {
		Loop = false,
		Keys = {
			key(0, DEATH_0),
			key(0.25, DEATH_1),
			key(0.55, DEATH_2),
			key(0.95, DEATH_3),
			key(1.25, DEATH_4),
			key(1.6, DEATH_5),
		},
	},
}

-- ---------------------------------------------------------------- attack frames

local GUARD = pose(nil, {
	armRPitch = 0.12,
	elbowR = 0.22,
	batonPitch = 0.06,
	elbowL = 0.12,
	armLPitch = 0.04,
	torsoYaw = -0.04,
	headPitch = 0.02,
})

local function arcFrames(tell: number, recovery: number, variant: number)
	local tDraw = if variant == 2 then tell * 0.3 else if variant == 3 then tell * 0.29 else 0.24
	local tPeak = tell * 0.76
	local tFollow = tell + math.min(0.2, recovery * 0.3)
	local endT = tell + recovery
	local draw = pose(GUARD, {
		torsoYaw = if variant == 3 then -0.25 else 0.34,
		torsoPitch = if variant == 3 then -0.16 else 0.05,
		rootY = if variant == 3 then -0.14 else 0.03,
		armRPitch = if variant == 2 then 0.62 else if variant == 3 then 0.8 else -0.75,
		armRRoll = if variant == 2 then -1.15 else if variant == 3 then -0.92 else -0.62,
		elbowR = if variant == 3 then 1.15 else if variant == 2 then 0.45 else 0.88,
		batonPitch = if variant == 3 then 0.35 else -0.35,
		armLPitch = 0.32,
		armLRoll = if variant == 2 then 0.7 else 0.28,
		elbowL = 0.48,
		headYaw = -0.12,
		coatYaw = -0.16,
		coatRoll = 0.1,
		legLPitch = 0.1,
		legRPitch = -0.1,
	})
	local peak = pose(draw, {
		torsoYaw = if variant == 2 then 0.68 else if variant == 3 then -0.5 else 0.58,
		torsoPitch = if variant == 2 then 0.09 else if variant == 3 then -0.22 else 0.08,
		rootY = if variant == 2 then 0.09 else if variant == 3 then -0.18 else 0.05,
		armRPitch = if variant == 2 then 0.45 else if variant == 3 then 0.94 else -1.82,
		armRRoll = if variant == 2 then -1.45 else if variant == 3 then -1.15 else -0.86,
		elbowR = if variant == 2 then 0.3 else if variant == 3 then 1.28 else 1.02,
		batonPitch = if variant == 2 then -0.15 else if variant == 3 then 0.48 else -0.55,
		coatYaw = if variant == 2 then -0.3 else if variant == 3 then 0.25 else -0.28,
		coatRoll = if variant == 2 then 0.18 else if variant == 3 then -0.18 else 0.16,
		coatBack = 0.1,
		headYaw = if variant == 2 then -0.2 else if variant == 3 then 0.18 else -0.14,
		hatPitch = if variant == 3 then 0.07 else 0,
	})
	local impact = pose(GUARD, {
		torsoYaw = if variant == 2 then -0.72 else if variant == 3 then 0.78 else -0.56,
		torsoPitch = if variant == 2 then -0.14 else if variant == 3 then -0.34 else -0.18,
		rootForward = if variant == 2 then 0.42 else if variant == 3 then 0.56 else 0.34,
		rootY = if variant == 2 then -0.06 else if variant == 3 then -0.2 else -0.06,
		armRPitch = if variant == 2 then 0.78 else if variant == 3 then -0.85 else 1.02,
		armRRoll = if variant == 2 then -0.22 else if variant == 3 then -0.55 else 0.12,
		elbowR = if variant == 2 then 0.1 else if variant == 3 then 0.2 else 0.08,
		batonPitch = if variant == 2 then 0.22 else if variant == 3 then -0.28 else 0.32,
		armLPitch = if variant == 2 then -0.42 else if variant == 3 then 0.34 else -0.42,
		armLRoll = if variant == 2 then 0.9 else if variant == 3 then 0.45 else 0.36,
		elbowL = 0.36,
		legLPitch = 0.34,
		legRPitch = -0.24,
		legLRoll = if variant == 3 then 0.14 else 0.05,
		legRRoll = if variant == 3 then -0.14 else -0.05,
		headYaw = if variant == 2 then 0.2 else if variant == 3 then -0.2 else 0.15,
		headPitch = 0.04,
		hatPitch = if variant == 3 then -0.09 else 0,
		coatBack = 0.28,
		coatYaw = if variant == 2 then 0.28 else if variant == 3 then -0.25 else 0.22,
	})
	local follow = pose(impact, {
		torsoYaw = if variant == 2 then -0.78 else if variant == 3 then 0.88 else -0.64,
		armRPitch = if variant == 2 then 0.95 else if variant == 3 then -1.1 else 1.24,
		armRRoll = if variant == 2 then -0.36 else if variant == 3 then -0.78 else 0.26,
		rootForward = if variant == 2 then 0.3 else if variant == 3 then 0.4 else 0.24,
		coatBack = 0.16,
	})
	return {
		key(0, GUARD),
		key(tDraw, draw),
		key(tPeak, peak),
		key(tell, impact),
		key(tFollow, follow),
		key(endT, GUARD),
	}
end

local function lineFrames(tell: number, recovery: number, variant: number)
	local tAim = tell * 0.34
	local tLock = tell * 0.74
	local tFollow = tell + math.min(0.24, recovery * 0.32)
	local endT = tell + recovery
	local aim = pose(GUARD, {
		torsoYaw = if variant == 2 then 0.3 else 0.18,
		torsoPitch = if variant == 2 then -0.14 else -0.05,
		rootForward = if variant == 2 then 0.22 else 0.08,
		armRPitch = if variant == 2 then 1.56 else 1.45,
		armRRoll = if variant == 2 then 0.38 else 0.28,
		elbowR = 0.06,
		batonPitch = 0.02,
		armLPitch = if variant == 2 then -0.5 else -0.32,
		armLRoll = 0.34,
		elbowL = 0.46,
		headYaw = 0.02,
		headPitch = 0.01,
		legLPitch = 0.24,
		legRPitch = -0.2,
		coatBack = 0.12,
		coatRoll = 0.06,
	})
	local lock = pose(aim, {
		torsoYaw = if variant == 2 then 0.36 else 0.22,
		torsoPitch = if variant == 2 then -0.18 else -0.08,
		rootForward = if variant == 2 then 0.34 else 0.14,
		rootY = if variant == 2 then -0.08 else 0.04,
		armRPitch = if variant == 2 then 1.64 else 1.6,
		armRRoll = if variant == 2 then 0.4 else 0.3,
		elbowR = 0.02,
		batonPitch = 0.0,
		headPitch = 0.02,
		coatBack = if variant == 2 then 0.22 else 0.12,
	})
	local impact = pose(GUARD, {
		torsoYaw = if variant == 2 then 0.46 else 0.3,
		torsoPitch = if variant == 2 then -0.34 else -0.18,
		rootForward = if variant == 2 then 0.78 else 0.54,
		rootY = if variant == 2 then -0.14 else -0.08,
		armRPitch = if variant == 2 then 1.78 else 1.7,
		armRRoll = if variant == 2 then 0.42 else 0.32,
		elbowR = 0.0,
		batonPitch = if variant == 2 then -0.08 else 0.0,
		armLPitch = if variant == 2 then -0.72 else -0.6,
		armLRoll = 0.48,
		elbowL = 0.32,
		headYaw = if variant == 2 then -0.06 else 0.0,
		headPitch = -0.08,
		hatPitch = if variant == 2 then -0.12 else 0,
		legLPitch = if variant == 2 then 0.54 else 0.44,
		legRPitch = if variant == 2 then -0.38 else -0.3,
		legLRoll = if variant == 2 then 0.1 else 0.04,
		legRRoll = if variant == 2 then -0.1 else -0.04,
		coatBack = if variant == 2 then 0.4 else 0.34,
		coatRoll = if variant == 2 then 0.18 else 0.1,
	})
	local follow = pose(impact, {
		rootForward = if variant == 2 then 0.62 else 0.42,
		armRPitch = if variant == 2 then 1.72 else 1.64,
		torsoYaw = if variant == 2 then 0.4 else 0.25,
		coatBack = 0.22,
	})
	return {
		key(0, GUARD),
		key(tAim, aim),
		key(tLock, lock),
		key(tell, impact),
		key(tFollow, follow),
		key(endT, GUARD),
	}
end

local function ringFrames(tell: number, recovery: number, variant: number)
	local tLift = tell * (if variant == 2 then 0.26 else 0.22)
	local tHigh = tell * (if variant == 2 then 0.5 else 0.42)
	local tHold = tell * (if variant == 2 then 0.7 else 0.72)
	local tCoil = tell * 0.86
	local tFollow = tell + math.min(0.28, recovery * 0.34)
	local endT = tell + recovery
	local lift = pose(GUARD, {
		torsoPitch = 0.08,
		torsoYaw = 0.14,
		headPitch = 0.08,
		armRPitch = 2.2,
		armRRoll = if variant == 2 then -0.38 else -0.22,
		elbowR = 0.18,
		batonPitch = -0.25,
		batonRoll = if variant == 2 then 0.3 else 0,
		armLPitch = 0.2,
		armLRoll = 0.72,
		elbowL = 0.42,
		rootY = 0.05,
		coatBack = 0.1,
		coatRoll = 0.12,
	})
	local high = pose(lift, {
		torsoPitch = 0.14,
		torsoYaw = if variant == 2 then 0.3 else 0.22,
		rootY = 0.1,
		armRPitch = 2.86,
		armRRoll = if variant == 2 then -0.62 else -0.46,
		elbowR = 0.06,
		batonPitch = -0.45,
		batonRoll = if variant == 2 then 0.62 else 0.12,
		armLPitch = 0.15,
		armLRoll = if variant == 2 then 1.55 else 1.25,
		elbowL = 0.26,
		headPitch = 0.18,
		coatBack = 0.15,
		coatPitch = -0.14,
		coatRoll = 0.24,
		legLRoll = 0.08,
		legRRoll = -0.08,
	})
	local hold = pose(high, {
		torsoYaw = if variant == 2 then 0.46 else 0.36,
		rootY = if variant == 2 then 0.14 else 0.12,
		armRPitch = 2.98,
		armRRoll = if variant == 2 then -0.74 else -0.58,
		batonPitch = -0.52,
		batonRoll = if variant == 2 then 0.9 else 0.18,
		armLRoll = if variant == 2 then 1.9 else 1.6,
		headPitch = 0.2,
		coatRoll = 0.3,
	})
	local coil = pose(hold, {
		torsoYaw = if variant == 2 then 0.62 else 0.52,
		torsoPitch = 0.18,
		rootY = if variant == 2 then 0.18 else 0.15,
		armRPitch = 3.04,
		armRRoll = if variant == 2 then -0.82 else -0.68,
		headPitch = 0.22,
	})
	local impact = pose(GUARD, {
		torsoYaw = if variant == 2 then -0.46 else -0.32,
		torsoPitch = if variant == 2 then -0.5 else -0.38,
		rootForward = if variant == 2 then 0.3 else 0.18,
		rootY = if variant == 2 then -0.46 else -0.34,
		armRPitch = if variant == 2 then 0.5 else 0.64,
		armRRoll = if variant == 2 then 0.36 else 0.24,
		elbowR = 0.04,
		batonPitch = if variant == 2 then 0.66 else 0.52,
		batonRoll = if variant == 2 then 0.15 else 0,
		armLPitch = if variant == 2 then -0.68 else -0.52,
		armLRoll = if variant == 2 then 0.86 else 0.72,
		elbowL = 0.28,
		headPitch = -0.26,
		hatPitch = if variant == 2 then -0.16 else -0.1,
		legLPitch = if variant == 2 then 0.44 else 0.34,
		legRPitch = if variant == 2 then -0.34 else -0.26,
		legLRoll = if variant == 2 then 0.16 else 0.1,
		legRRoll = if variant == 2 then -0.16 else -0.1,
		coatBack = 0.32,
		coatPitch = -0.24,
		coatRoll = -0.16,
	})
	local follow = pose(impact, {
		rootY = if variant == 2 then -0.38 else -0.28,
		torsoPitch = if variant == 2 then -0.44 else -0.32,
		armRPitch = if variant == 2 then 0.58 else 0.7,
		coatBack = 0.2,
	})
	return {
		key(0, GUARD),
		key(tLift, lift),
		key(tHigh, high),
		key(tHold, hold),
		key(tCoil, coil),
		key(tell, impact),
		key(tFollow, follow),
		key(endT, GUARD),
	}
end

ConductorRig.AttackFrames = {
	read_arc = {
		Clip = "Arc",
		Tell = 0.75,
		Recovery = 0.85,
		Impact = 0.75,
		SoundCue = "SFX_Swing_01",
		Keys = arcFrames(0.75, 0.85, 1),
	},
	read_line = {
		Clip = "Line",
		Tell = 0.85,
		Recovery = 0.9,
		Impact = 0.85,
		SoundCue = "CUT_SFX_Power_Down",
		Keys = lineFrames(0.85, 0.9, 1),
	},
	call_arc = {
		Clip = "Arc",
		Tell = 0.8,
		Recovery = 0.8,
		Impact = 0.8,
		SoundCue = "SFX_Swing_01",
		Keys = arcFrames(0.8, 0.8, 2),
	},
	held_ring = {
		Clip = "Ring",
		Tell = 1.6,
		Recovery = 1.1,
		Impact = 1.6,
		SoundCue = "CUT_SFX_Crack",
		Keys = ringFrames(1.6, 1.1, 1),
	},
	frayed_arc = {
		Clip = "Arc",
		Tell = 0.55,
		Recovery = 0.55,
		Impact = 0.55,
		SoundCue = "SFX_Swing_01",
		Keys = arcFrames(0.55, 0.55, 3),
	},
	last_call = {
		Clip = "Line",
		Tell = 0.65,
		Recovery = 0.6,
		Impact = 0.65,
		SoundCue = "CUT_SFX_Power_Down",
		Keys = lineFrames(0.65, 0.6, 2),
	},
	departure_ring = {
		Clip = "Ring",
		Tell = 1.2,
		Recovery = 0.85,
		Impact = 1.2,
		SoundCue = "CUT_SFX_Crack",
		Keys = ringFrames(1.2, 0.85, 2),
	},
}

ConductorRig.AttackOrder = {
	"read_arc",
	"read_line",
	"call_arc",
	"held_ring",
	"frayed_arc",
	"last_call",
	"departure_ring",
}

ConductorRig.CoatOffSeconds = 0.55
ConductorRig.DeathSeconds = 1.6
ConductorRig.StaggerSeconds = 0.9
ConductorRig.TurnSeconds = 0.42

-- ---------------------------------------------------------------- sampling

local function smooth(u: number): number
	return u * u * (3 - 2 * u)
end

local function sampleKeys(
	keys: { { [string]: any } },
	t: number,
	loop: boolean,
	out: { [string]: any }?
): { [string]: any }
	local result = if out ~= nil then out else {}
	local first = keys[1]
	local last = keys[#keys]
	local duration = last.t or 0
	local sampleT = t
	if loop and duration > 0 then
		sampleT = t % duration
		if sampleT < 0 then
			sampleT += duration
		end
	else
		sampleT = math.clamp(t, first.t or 0, duration)
	end
	local a = first
	local b = last
	if sampleT >= duration then
		a = last
		b = last
	elseif sampleT > (first.t or 0) then
		for i = 1, #keys - 1 do
			local k0 = keys[i]
			local k1 = keys[i + 1]
			if sampleT >= (k0.t or 0) and sampleT <= (k1.t or 0) then
				a = k0
				b = k1
				break
			end
		end
	end
	local span = (b.t or 0) - (a.t or 0)
	local u = if span > 0 then smooth(math.clamp((sampleT - (a.t or 0)) / span, 0, 1)) else 0
	for _, field in FIELDS do
		local va = if a[field] ~= nil then a[field] else 0
		local vb = if b[field] ~= nil then b[field] else 0
		result[field] = va + (vb - va) * u
	end
	return result
end

function ConductorRig.clipDuration(name: string): number
	local clip = ConductorRig.Clips[name]
	if clip == nil then
		return 0
	end
	local keys = clip.Keys
	return keys[#keys].t or 0
end

function ConductorRig.attackDuration(attackId: string): number
	local frames = ConductorRig.AttackFrames[attackId]
	if frames == nil then
		return 0
	end
	local keys = frames.Keys
	return keys[#keys].t or 0
end

function ConductorRig.sampleClip(name: string, t: number, out: { [string]: any }?): { [string]: any }
	local clip = ConductorRig.Clips[name]
	if clip == nil then
		return pose(nil, nil)
	end
	return sampleKeys(clip.Keys, t, clip.Loop == true, out)
end

function ConductorRig.sampleAttack(attackId: string, t: number, out: { [string]: any }?): { [string]: any }
	local frames = ConductorRig.AttackFrames[attackId]
	if frames == nil then
		return pose(nil, nil)
	end
	return sampleKeys(frames.Keys, t, false, out)
end

function ConductorRig.blend(
	a: { [string]: any },
	b: { [string]: any },
	weight: number,
	out: { [string]: any }?
): { [string]: any }
	local result = if out ~= nil then out else {}
	local w = math.clamp(weight, 0, 1)
	for _, field in FIELDS do
		local va = if a[field] ~= nil then a[field] else 0
		local vb = if b[field] ~= nil then b[field] else 0
		result[field] = va + (vb - va) * w
	end
	return result
end

return ConductorRig
