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

local TrialData = {}

TrialData.Id = "trial-one"
TrialData.Title = "TRIAL ONE: NEXT STOP"
TrialData.Station = "Marlow Street"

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
TrialData.StartingPurse = 40
TrialData.DeclineMarks = 30

TrialData.Kiosk = {
	Bandage = {
		id = "bandage",
		name = "Tin Bandage",
		price = 20,
		blurb = "Carried once per trial. Use to restore 30 health.",
	} :: KioskItem,
	IronBaton = {
		id = "ironBaton",
		name = "Iron Baton",
		price = 60,
		blurb = "Permanent. +5 baton damage.",
	} :: KioskItem,
}

TrialData.Bandage = {
	Heal = 30,
	Max = 1,
}

-- The gold trial window. Page 1 is the terms, page 2 names the flares.
TrialData.Window = {
	Title = "TRIAL ONE: NEXT STOP",
	Grade = "F",
	Terms = "Stay on your feet until the train reaches Pier Nine.",
	Clock = "4:00",
	Purse = "150 Marks. +25 each if every Bearer in this car is still standing at the end.",
	Forfeit = "The dark keeps your seat.",
	Pages = {
		{
			label = "PAGE 1 OF 2",
			rows = {
				{ label = "GRADE", value = "F" },
				{ label = "TERMS", value = "Stay on your feet until the train reaches Pier Nine." },
				{ label = "CLOCK", value = "4:00" },
				{ label = "PURSE", value = "150 Marks. +25 if every Bearer is still standing." },
				{ label = "FORFEIT", value = "The dark keeps your seat." },
			},
		},
		{
			label = "PAGE 2 OF 2",
			rows = {
				{ label = "CLAUSE", value = "The dark thins where there is light." },
				{ label = "FLARES", value = "Three flares are in the rear cupboard." },
				{ label = "CLOCK", value = "The clock is already running." },
			},
		},
	},
}

TrialData.Clear = {
	Title = "TRIAL CLEARED",
	Line = "Next stop: Pier Nine.",
	PurseLine = "Purse paid: 150 Marks, plus 25 for every Bearer still standing.",
	FailTitle = "TRIAL FAILED",
	FailLine = "The dark keeps your seat.",
	FailSub = "Retrace to Marlow Street. Ride again when ready.",
}

-- Patron Call after a clear. The player picks one or declines.
TrialData.PatronCall = {
	Title = "PATRON CALL",
	Sub = "Yours alone. Others do not vote for you.",
	DeclineName = "No Patron",
	DeclineGift = "None.",
	DeclineTerm = "A free seat.",
	DeclineDebt = "None. You get 30 Marks now and keep full tips.",
	DeclineShort = "A free seat. 30 Marks, and no debt at your back.",
	DeclineLine = "DECLINED. The window folds. 30 Marks are yours, and no Patron holds your seat.",
	AcceptLine = "PATRON ACCEPTED. The Debt stays hidden until your next trial.",
	-- The decline exchange: three short lines shown one at a time while the
	-- scene dims and the gold window shrinks, then the 30 Marks reward line.
	Exchange = {
		Offer = "PATRON: Take my seat. I keep you standing.",
		Refuse = "YOU: No. I stand on my own fare.",
		Withdraw = "PATRON: Then I withdraw. Carry the light.",
	},
	RewardLine = "+30 MARKS  //  No Patron holds your seat.",
	-- Accept hook: a Mark on the player and a line that the Patron now watches.
	WatchLine = "A Mark on your collar. {name} now watches.",
	MarkAttribute = "PatronMark",
}

TrialData.Patrons = {
	{
		id = "lamplighter",
		name = "The Lamplighter of the Ninth Pier",
		gift = "Lamp: a lamp for 20 seconds. Silt near it slow and take more damage.",
		term = "Keep the others on their feet. A lamp needs a wick.",
		debt = "???",
	},
	{
		id = "tallyman",
		name = "The Tallyman of the Lower Ledger",
		gift = "Bottom Line: 15 seconds of 5 Marks per kill.",
		term = "Count everything. Waste nothing. I always take my cut.",
		debt = "???",
	},
	{
		id = "moth",
		name = "The Gilded Moth",
		gift = "Encore: 10 seconds of faster swings and 5 Marks per kill.",
		term = "Do it where everyone can see. I like a bright stage.",
		debt = "???",
	},
} :: { PatronDef }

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
TrialData.Lines = {
	Arrived = "Marlow Street. 40 Marks in your purse. The doors seal behind you.",
	Wave1 = "Wave 1. Silt at the carriage door.",
	Wave2 = "Wave 2. More Silt, both ends.",
	Wave3 = "Wave 3. Last of them.",
	FinalWarning = "Final 30 seconds. No new Silt. Stay standing.",
	WaveClear = "Wave clear. Progress saved.",
	Clear = "Trial cleared. 150 Marks, plus the team bonus.",
	Fail = "You fell. The dark keeps your seat.",
	Fall = "You fell off the platform.",
	NoFlares = "No flares left.",
	NoBandage = "No Tin Bandage carried.",
	FullHealth = "Health is already full.",
	Stun = "Flare! Silt stagger for 3 seconds.",
	BuyBandage = "Tin Bandage bought. Use it once this trial to restore 30 health.",
	BuyBaton = "Iron Baton bought. Baton damage is now 15.",
	NotEnoughMarks = "Not enough Marks.",
	AlreadyOwned = "Already carried.",
	Decline = "Patron declined. 30 Marks are yours.",
	Accept = "Patron accepted.",
	Retry = "Back on the platform. Ride again.",
}

return TrialData
