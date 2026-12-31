--!strict
--[[
	Anim.luau
	One table of animation states and durations for the whole run. Plain data
	only, so the server, the client and the Lune specs read the same numbers.

	Enemy windups are the real combat numbers from TrialData: Moth 0.5 s,
	Silt 0.6 s, Loam 1.0 s. Nothing here changes a game number.

	Player walk and run speeds are paired with a stride distance so the foot
	cycle always matches the real ground speed:
		stride = speed * cycle, and phase advances by distance / stride.
--]]

local TrialData = if script ~= nil then require(script.Parent:WaitForChild("TrialData")) else require("./TrialData")
local Ease = if script ~= nil then require(script.Parent:WaitForChild("Ease")) else require("./Ease")

local Anim = {}

Anim.Systems = { "Idle", "Windup", "Strike", "Hit", "Death" }

local SWING = {
	Windup = Ease.Duration.SwingWindup,
	Hit = Ease.Duration.SwingHit,
	Recover = Ease.Duration.SwingRecover,
	Step = 0.45,
}
SWING.Total = SWING.Windup + SWING.Hit + SWING.Recover

-- Round 47: the three-hit baton chain. Swing 1 is the old horizontal swing.
-- Swing 2 is a faster backhand. Swing 3 is the heavy overhead: longer wind up,
-- longer strike, long follow through, sized to sit inside its 1.1 s spacing.
local SWING2 = { Windup = 0.08, Hit = 0.07, Recover = 0.22, Step = 0.38 }
SWING2.Total = SWING2.Windup + SWING2.Hit + SWING2.Recover
local SWING3 = { Windup = 0.18, Hit = 0.12, Recover = 0.50, Step = 0.62 }
SWING3.Total = SWING3.Windup + SWING3.Hit + SWING3.Recover

Anim.Player = {
	States = { "Idle", "Walk", "Run", "Swing" },
	Idle = { Cycle = 2.4, Breath = 0.035, Sway = 0.02 },
	Walk = { Speed = 16, Cycle = 0.72, Stride = 16 * 0.72, LegSwing = 0.45, ArmSwing = 0.36, Lean = 0.05, Bob = 0.05 },
	Run = { Speed = 24, Cycle = 0.56, Stride = 24 * 0.56, LegSwing = 0.72, ArmSwing = 0.58, Lean = 0.1, Bob = 0.09 },
	StopSeconds = 0,
	Swing = SWING,
	Chain = { SWING, SWING2, SWING3 },
	ChainCount = 3,
	-- Round 56: swing body feel. The wind up pulls a hair the other way first
	-- (Counter), the strike carries 7 percent past its end point (Overshoot),
	-- and the settle springs back with one small wobble (Settle).
	SwingFeel = { Counter = 0.12, Overshoot = 1.07, Settle = 0.1 },
}

Anim.Enemies = {
	Silt = {
		Kind = "Silt",
		States = Anim.Systems,
		Windup = TrialData.Silt.Windup,
		Strike = 0.18,
		Hit = TrialData.SiltLook.HurtTime,
		Death = TrialData.SiltLook.DeathSeconds,
		Durations = {
			Idle = 1.9,
			Windup = TrialData.Silt.Windup,
			Strike = 0.18,
			Hit = TrialData.SiltLook.HurtTime,
			Death = TrialData.SiltLook.DeathSeconds,
		},
		Idle = { Period = 1.9, Breath = TrialData.SiltLook.Breath, Twitch = 0.06 },
		StrikeLunge = 0.75,
		FlinchPush = 0.32,
		DeathScatter = 5.4,
		DeathLift = 5.2,
		Tell = { 1.0, 0.84, 0.4 },
		Walk = { Bob = 0.09, StepRate = 2.6, ArmSwing = 0.55, Hem = 0.22 },
		Collapse = 0.16,
	},
	Loam = {
		Kind = "Loam",
		States = Anim.Systems,
		Windup = TrialData.Loam.Windup,
		Strike = 0.28,
		Hit = TrialData.LoamLook.HurtTime,
		Death = TrialData.LoamLook.DeathSeconds,
		Durations = {
			Idle = 2.6,
			Windup = TrialData.Loam.Windup,
			Strike = 0.28,
			Hit = TrialData.LoamLook.HurtTime,
			Death = TrialData.LoamLook.DeathSeconds,
		},
		Idle = { Period = 2.6, Breath = TrialData.LoamLook.Breath, Twitch = 0.03 },
		StrikeLunge = 1.05,
		FlinchPush = 0.24,
		DeathScatter = 4.4,
		DeathLift = 6.0,
		Tell = { 1.0, 0.8, 0.34 },
		Walk = { Bob = 0.07, StepRate = 1.8, ArmSwing = 0.38, Hem = 0.16 },
		Collapse = 0.18,
	},
	Moth = {
		Kind = "Moth",
		States = Anim.Systems,
		Windup = TrialData.Moth.Windup,
		Strike = 0.14,
		Hit = TrialData.MothLook.HurtTime,
		Death = TrialData.MothLook.DeathSeconds,
		Durations = {
			Idle = 0.9,
			Windup = TrialData.Moth.Windup,
			Strike = 0.14,
			Hit = TrialData.MothLook.HurtTime,
			Death = TrialData.MothLook.DeathSeconds,
		},
		Idle = { Period = 0.9, Breath = TrialData.MothLook.Breath, Twitch = 0.08 },
		StrikeLunge = 1.15,
		FlinchPush = 0.4,
		DeathScatter = 3.2,
		DeathLift = 3.6,
		Tell = { 1.0, 0.8, 0.34 },
		Walk = { Bob = 0.06, StepRate = 7.0, ArmSwing = 0.0, Hem = 0.0 },
		Collapse = 0.14,
	},
}

-- Round 56: the Warden rises out of the deck over 1.2 s and reels when its
-- core is cut. Visual only: no spawn, reach or damage number changes.
Anim.Warden = { Rise = 1.2, Sink = 2.6, Stagger = 0.34 }

Anim.Train = {
	Rock = { Period = 3.6, Roll = 0.012, Bob = 0.04 },
	Lamp = { Period = 2.8, Angle = 0.07 },
	Curtain = { Period = 3.1, Angle = 0.09 },
	Strap = { Period = 2.4, Angle = 0.05, Length = 1.45 },
	GlassPulse = { Speed = 2.1, Depth = 0.16 },
}

Anim.Tools = {
	Order = { "Baton", "IronBaton", "Hook", "Bandage", "Flare" },
	Switch = Ease.Duration.Switch,
	Baton = { Kind = "Swing", Windup = SWING.Windup, Hit = SWING.Hit, Recover = SWING.Recover, Total = SWING.Total },
	IronBaton = { Kind = "Swing", Windup = SWING.Windup, Hit = SWING.Hit, Recover = SWING.Recover, Total = SWING.Total },
	Hook = { Kind = "Swing", Windup = SWING.Windup, Hit = SWING.Hit, Recover = SWING.Recover, Total = SWING.Total },
	Bandage = { Kind = "Use", Seconds = Ease.Duration.Bandage },
	Flare = { Kind = "Use", Seconds = Ease.Duration.Flare },
}

Anim.Watcher = {
	BlinkPeriod = 4.8,
	BlinkSeconds = 0.16,
	TrackSpeed = 2.2,
}

Anim.World = {
	Ghost = {
		Period = 16,
		ApproachEnd = 4.2,
		PassEnd = 5.9,
		End = 10.2,
		Roll = 0.014,
		Bob = 0.05,
	},
	PageTurn = { Period = 2.6, Tilt = 0.55, Roll = 0.4 },
	GoldRule = { Period = 5.2, Start = 0.15, End = 0.75, Ease = "outQuad" },
}

-- Every enemy has all five states with a real duration.
function Anim.validate(): { string }
	local problems: { string } = {}
	local expectedWindup = {
		Silt = TrialData.Silt.Windup,
		Loam = TrialData.Loam.Windup,
		Moth = TrialData.Moth.Windup,
	}
	local enemies: any = Anim.Enemies
	for kind, entry in enemies do
		for _, state in Anim.Systems do
			local seconds = entry.Durations[state]
			if type(seconds) ~= "number" or seconds <= 0 then
				table.insert(problems, `{kind} has no positive {state} duration`)
			end
		end
		if entry.Windup ~= expectedWindup[kind] then
			table.insert(problems, `{kind} windup {entry.Windup} does not match TrialData {expectedWindup[kind]}`)
		end
		if entry.Durations.Windup ~= expectedWindup[kind] then
			table.insert(problems, `{kind} windup table differs from its own Windup field`)
		end
	end
	if Anim.Player.Swing.Total > TrialData.Baton.Cooldown + 0.0001 then
		table.insert(problems, "baton swing is longer than the swing cooldown")
	end
	-- Round 47: every chain swing must fit inside its own server spacing.
	local chain: any = Anim.Player.Chain
	if type(chain) ~= "table" or #chain ~= #TrialData.Baton.Swings or #chain ~= 3 then
		table.insert(problems, "baton chain must have three swings")
	else
		for index, swing in chain do
			local spacing = TrialData.Baton.Swings[index].Cooldown
			if swing.Total > spacing + 0.0001 then
				table.insert(problems, `chain swing {index} is longer than its spacing`)
			end
		end
	end
	local tools: any = Anim.Tools
	for _name, tool in tools do
		if type(tool) == "table" and tool.Kind == "Swing" and tool.Total > TrialData.Baton.Cooldown + 0.0001 then
			table.insert(problems, "a weapon swing is longer than the swing cooldown")
		end
	end
	if math.abs(Anim.Player.Walk.Stride - Anim.Player.Walk.Speed * Anim.Player.Walk.Cycle) > 0.001 then
		table.insert(problems, "walk stride does not match walk speed and cycle")
	end
	if math.abs(Anim.Player.Run.Stride - Anim.Player.Run.Speed * Anim.Player.Run.Cycle) > 0.001 then
		table.insert(problems, "run stride does not match run speed and cycle")
	end
	return problems
end

return Anim
