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

export type WaveDef = {
	at: number,
	count: number,
	name: string,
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

TrialData.Clock = {
	Seconds = 240, -- 4:00
	WarningSeconds = 30, -- final 30 seconds: no new Silt
}

TrialData.Health = {
	Max = 100,
}

TrialData.Baton = {
	Damage = 10,
	IronDamage = 15, -- 10 + 5 from the Iron Baton
	Cooldown = 0.6,
	Reach = 6,
}

TrialData.Silt = {
	Health = 30,
	Damage = 9, -- wave 2 no longer kills a standing Bearer who brought one bandage
	Windup = 0.6,
	Cooldown = 2.0, -- longer recovery between hits; the kite route stays open (Speed 8 vs 16)
	Speed = 8, -- slow: a walking Bearer (16) can back away
	AttackRange = 3.2,
	Cap = 10,
	TickSeconds = 0.1,
}

TrialData.Flare = {
	Count = 3,
	Radius = 15,
	StunSeconds = 3,
	LightKick = 7.5,
	LightFadeSeconds = 1.0,
	BurstSeconds = 0.22,
	ZoneFadeSeconds = 0.45,
	SmokePuffs = 14,
}

-- Trial One arena budgets. The trial spec fails when a full wave of 10 Silt
-- pushes the set over these numbers.
TrialData.Budget = {
	ArenaParts = 120,
	ArenaLights = 12,
	ArenaEmitters = 8,
	SiltParts = 8,
	SiltEmitters = 2,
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
	HitFlashSeconds = 0.14,
	HitMotes = 6,
	KillMotes = 10,
	HurtVignetteSeconds = 0.55,
	HurtDesatSeconds = 0.45,
	HurtDesatAmount = 0.65,
	FlareGoldFlashSeconds = 0.25,
	HitFlashColor = { 1, 0.95, 0.82 },
	VignetteColor = { 0.82, 0.08, 0.10 },
}

TrialData.Ambient = {
	AshPoint = { 0, 3.4, 5 },
	AshRate = 12,
	AshLifetime = { 3.5, 6.5 },
	AshSpeed = { 0.35, 1.1 },
	AshSize = { 0.07, 0.16 },
	MistPoint = { 0, 0.16, 6 },
	MistRate = 6,
	MistLifetime = { 5, 8 },
	MistSpeed = { 0.04, 0.18 },
	MistSize = { 1.6, 2.6 },
}

-- Waves start at 0:15, 1:30 and 2:40. Solo counts are 2, 3, 3.
TrialData.Waves = {
	{ at = 15, count = 2, name = "WAVE 1" },
	{ at = 90, count = 3, name = "WAVE 2" },
	{ at = 160, count = 3, name = "WAVE 3" },
} :: { WaveDef }

-- Clear reward stays 150 plus 25 team bonus. First run also gets a starting purse once,
-- so a Tin Bandage (20 Marks) is buyable before wave 1.
TrialData.Purse = 150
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
	-- Silhouette parts. Body, Hem, Mark0, Mark1 stay the same size and place;
	-- Hood, ArmL and ArmR add the lean, sway and flinch.
	PartCount = 7,
	HoodSize = { 1.15, 0.86, 1.05 },
	HoodOffset = { 0, 0.55, -0.06 },
	ArmSize = { 0.34, 1.15, 0.44 },
	ArmOffsetX = 1.02,
	ArmOffsetY = -0.02,
	ArmOffsetZ = 0.12,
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
	WindowOpen = "CUT_SFX_Gold_Window_Open",
	PageTurn = "CUT_SFX_Window_Type",
	WindowClose = "CUT_SFX_Gold_Window_Close",
	Click = "UI_Click",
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
} :: { [string]: string }

-- One-shot events the server sends in the state snapshot. The client maps each to a sound and a flash.
TrialData.Events = {
	Start = "Start",
	Wave = "Wave",
	FinalWarning = "FinalWarning",
	Hit = "Hit",
	Kill = "Kill",
	Swing = "Swing",
	Hurt = "Hurt",
	Flare = "Flare",
	Stun = "Stun",
	Buy = "Buy",
	Error = "Error",
	Bandage = "Bandage",
	WaveClear = "WaveClear",
	Clear = "Clear",
	Fail = "Fail",
	Decline = "Decline",
	AcceptPatron = "AcceptPatron",
	Retry = "Retry",
}

-- Short lines for the tactical toast strip under the HUD.
TrialData.Lines = T.Lines

-- HUD labels and server toast templates.
TrialData.Hud = T.Hud
TrialData.Service = T.Service

TrialData.KioskList = { TrialData.Kiosk.Bandage, TrialData.Kiosk.IronBaton }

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
	Loam = nil,
	Enemies = { Silt = TrialData.Silt },
	SiltLook = TrialData.SiltLook,
	LoamLook = nil,
	Flare = TrialData.Flare,
	Waves = TrialData.Waves,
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

local Loam = {
	Health = 40,
	Damage = 15, -- 6 harder than Silt
	Windup = 1.0, -- longer, readable tell before the strike
	Cooldown = 2.4,
	Speed = 5.5, -- slower than Silt; a walking Bearer can still kite it
	AttackRange = 3.4,
	Cap = 10,
	TickSeconds = 0.1,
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
	PartCount = 8,
	HoodSize = { 1.35, 1.05, 1.15 },
	HoodOffset = { 0, 0.72, -0.05 },
	ArmSize = { 0.44, 1.35, 0.55 },
	ArmOffsetX = 1.25,
	ArmOffsetY = 0.05,
	ArmOffsetZ = 0.12,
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
		LightKick = 7.5,
		LightFadeSeconds = 1.0,
		BurstSeconds = 0.22,
		ZoneFadeSeconds = 0.45,
		SmokePuffs = 14,
	},
	-- Four waves at 0:20, 1:25, 2:30 and 3:35, inside 4:30.
	-- 15 enemies total: 9 Silt and 6 Loam. Worst alive mix is 6 Loam + 4 Silt.
	Waves = {
		{
			at = 20,
			name = "WAVE 1",
			spawn = {
				{ kind = "Silt", point = "CarriageFront" },
				{ kind = "Silt", point = "PlatformLeft" },
				{ kind = "Loam", point = "PlatformRight" },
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
		},
		{
			at = 150,
			name = "WAVE 3",
			spawn = {
				{ kind = "Silt", point = "CarriageFront" },
				{ kind = "Loam", point = "PlatformRight" },
				{ kind = "Silt", point = "CarriageRear" },
				{ kind = "Loam", point = "PlatformLeft" },
			},
		},
		{
			at = 215,
			name = "WAVE 4",
			spawn = {
				{ kind = "Silt", point = "CarriageFront" },
				{ kind = "Loam", point = "PlatformRight" },
				{ kind = "Silt", point = "PlatformLeft" },
				{ kind = "Loam", point = "CarriageRear" },
			},
		},
	} :: { any },
	Purse = 200,
	TeamBonus = 40,
	StartingPurse = 60,
	DeclineMarks = 0,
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
	Budget = {
		ArenaParts = 41,
		ArenaLights = 7,
		ArenaEmitters = 3,
		LoamParts = 8,
		FullWaveParts = 117,
	},
}

TrialData.Trials = {
	["trial-one"] = TrialData.TrialOne,
	["trial-two"] = TrialData.TrialTwo,
}

function TrialData.getTrial(trialId: string?): any
	return TrialData.Trials[trialId or "trial-one"] or TrialData.TrialOne
end

return TrialData
