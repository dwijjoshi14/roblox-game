--!strict
--[[
	Ease.luau
	One ease library for every tween and every eased motion curve in MERIDIAN.
	Pure math functions live at the top, so Lune specs can check them without
	Roblox. Ease.tween is the only place that creates TweenInfo or calls
	TweenService:Create, and it never uses a linear style.

	The tunnel slide is the one linear motion in the game. It lives in
	TrialRide.luau and uses Ease.slide(t) = t on purpose, because a train passing
	tunnel lamps moves at a steady speed.
--]]

export type CurveName =
	"linear"
	| "inQuad"
	| "outQuad"
	| "inCubic"
	| "outCubic"
	| "inOutCubic"
	| "inOutSine"
	| "outQuart"
	| "outBack"

local Ease = {}

-- One table of durations. Hits are short, reveals are slower and held.
Ease.Duration = {
	Hit = 0.08,
	Fast = 0.12,
	Switch = 0.16,
	Normal = 0.24,
	Slow = 0.36,
	Reveal = 0.7,
	Held = 0.9,
	-- Player baton swing 1: wind up, hit, recovery. Total 0.50 s, inside the 0.6 s
	-- spacing. Round 47 swings 2 and 3 are defined in Anim.Player.Chain.
	SwingWindup = 0.10,
	SwingHit = 0.08,
	SwingRecover = 0.32,
	-- Tool use.
	Bandage = 0.45,
	Flare = 0.35,
	-- Shed and clock lights.
	LightFade = 1.0,
}

local function clamp01(t: number): number
	if t < 0 then
		return 0
	elseif t > 1 then
		return 1
	end
	return t
end

Ease.clamp01 = clamp01

-- Linear is kept for the tunnel slide only.
function Ease.slide(t: number): number
	return clamp01(t)
end

function Ease.inQuad(t: number): number
	local x = clamp01(t)
	return x * x
end

function Ease.outQuad(t: number): number
	local x = 1 - clamp01(t)
	return 1 - x * x
end

function Ease.inCubic(t: number): number
	local x = clamp01(t)
	return x * x * x
end

function Ease.outCubic(t: number): number
	local x = 1 - clamp01(t)
	return 1 - x * x * x
end

function Ease.inOutCubic(t: number): number
	local x = clamp01(t)
	if x < 0.5 then
		return 4 * x * x * x
	end
	local y = -2 * x + 2
	return 1 - (y * y * y) / 2
end

function Ease.inOutSine(t: number): number
	return -(math.cos(math.pi * clamp01(t)) - 1) / 2
end

function Ease.outQuart(t: number): number
	local x = 1 - clamp01(t)
	return 1 - x * x * x * x
end

-- Soft overshoot for a pop or a raised tool. Pins 0 and 1.
function Ease.outBack(t: number): number
	local x = clamp01(t)
	local c1 = 1.70158
	local c3 = c1 + 1
	return 1 + c3 * (x - 1) ^ 3 + c1 * (x - 1) ^ 2
end

Ease.Curves = {
	linear = Ease.slide,
	inQuad = Ease.inQuad,
	outQuad = Ease.outQuad,
	inCubic = Ease.inCubic,
	outCubic = Ease.outCubic,
	inOutCubic = Ease.inOutCubic,
	inOutSine = Ease.inOutSine,
	outQuart = Ease.outQuart,
	outBack = Ease.outBack,
}

function Ease.apply(name: string?, t: number): number
	local curve = Ease.Curves[name or "outQuad"] or Ease.outQuad
	return curve(t)
end

-- Remap a sine wave from [-1, 1] into [0, 1], then ease it.
function Ease.wave(elapsed: number, period: number, phase: number?): number
	local cycles = elapsed / math.max(0.001, period) + (phase or 0)
	return 0.5 + 0.5 * math.sin(cycles * math.pi * 2)
end

-- Smooth a value toward a target with a frame-rate independent alpha.
function Ease.damp(current: number, target: number, speed: number, dt: number): number
	local alpha = 1 - math.exp(-math.max(0, speed) * math.max(0, dt))
	return current + (target - current) * alpha
end

local STYLE_NAMES: { [string]: string } = {
	quad = "Quad",
	quart = "Quart",
	cubic = "Cubic",
	sine = "Sine",
	back = "Back",
}

local DIRECTION_NAMES: { [string]: string } = {
	["in"] = "In",
	["out"] = "Out",
	["inout"] = "InOut",
}

function Ease.styleName(style: string?): string
	local key = string.lower(style or "quad")
	return STYLE_NAMES[key] or "Quad"
end

function Ease.directionName(direction: string?): string
	local key = string.lower(direction or "out")
	return DIRECTION_NAMES[key] or "Out"
end

local tweenService: TweenService? = nil

local function getTweenService(): TweenService
	if tweenService == nil then
		tweenService = game:GetService("TweenService")
	end
	return tweenService :: TweenService
end

-- The one tween entry point. Every tween in the game calls this.
-- Style defaults to Quad and direction to Out. Linear is not offered on purpose.
function Ease.tween(
	instance: Instance,
	duration: number,
	props: { [string]: any },
	style: string?,
	direction: string?
): Tween
	local seconds = math.max(0, duration)
	local styleEnum = (Enum.EasingStyle :: any)[Ease.styleName(style)]
	local directionEnum = (Enum.EasingDirection :: any)[Ease.directionName(direction)]
	local info = TweenInfo.new(seconds, styleEnum, directionEnum, 0, false, 0)
	local tweenInstance = getTweenService():Create(instance, info, props)
	tweenInstance:Play()
	return tweenInstance
end

return Ease
