--!strict
--[[
	Stats.luau (shared, pure)
	Round 121 ST-01: the three hub stat lines. Marks buy steps, the server owns
	the numbers and every trial reads them. No Roblox types, so Lune tests every
	rule without Studio.

	  Health    +10 max hp per step on the trial base
	  Speed     +6% walk speed per step
	  Recovery  -4% dodge cooldown and -5% bandage time per step

	Five steps per line. Costs: 40, 80, 140, 220, 320 Marks.
	Base stats at level 0 are exactly the old numbers.
--]]

local Anim = if script ~= nil then require(script.Parent:WaitForChild("Anim")) else require("./Anim")
local TrialData = if script ~= nil then require(script.Parent:WaitForChild("TrialData")) else require("./TrialData")

export type Levels = {
	health: number,
	speed: number,
	recovery: number,
}

export type TrialValues = {
	maxHealth: number,
	walkSpeed: number,
	dodgeCooldown: number,
	bandageTime: number,
}

local Stats = {}

Stats.Lines = { "health", "speed", "recovery" }
Stats.MaxLevel = 5
Stats.Costs = { 40, 80, 140, 220, 320 }
Stats.HealthPerStep = 10
Stats.SpeedPerStep = 0.06
Stats.DodgeCutPerStep = 0.04
Stats.BandageCutPerStep = 0.05
Stats.BaseWalkSpeed = Anim.Player.Run.Speed
Stats.BaseDodgeCooldown = TrialData.Dodge.Cooldown
Stats.BaseBandageTime = TrialData.Bandage.Time
Stats.BaseMaxHealth = TrialData.Health.Max

local KNOWN_STAT_KEYS: { [string]: boolean } = {
	health = true,
	speed = true,
	recovery = true,
}

local function deepCopy(value: any): any
	if typeof(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, item in value do
		copy[key] = deepCopy(item)
	end
	return copy
end

local function cleanLevel(value: unknown): number
	if typeof(value) ~= "number" or not math.isfinite(value) then
		return 0
	end
	return math.clamp(math.floor(value), 0, Stats.MaxLevel)
end

function Stats.empty(): Levels
	return { health = 0, speed = 0, recovery = 0 }
end

function Stats.isLine(line: unknown): boolean
	return typeof(line) == "string" and (line == "health" or line == "speed" or line == "recovery")
end

-- Accept any loaded table and return clean levels 0..5, keeping unknown keys
-- under stats so a future build never loses data.
function Stats.sanitize(input: unknown): Levels
	local out: any = Stats.empty()
	if typeof(input) ~= "table" then
		return out :: Levels
	end
	local source = input :: { [any]: any }
	out.health = cleanLevel(source.health)
	out.speed = cleanLevel(source.speed)
	out.recovery = cleanLevel(source.recovery)
	for key, value in source do
		if typeof(key) ~= "string" or not KNOWN_STAT_KEYS[key] then
			out[key] = deepCopy(value)
		end
	end
	return out :: Levels
end

-- Cost of the next step from a current level. nil at the cap.
function Stats.cost(level: number): number?
	local current = cleanLevel(level)
	if current >= Stats.MaxLevel then
		return nil
	end
	return Stats.Costs[current + 1]
end

function Stats.canBuy(marks: number, level: number): (boolean, string)
	local cost = Stats.cost(level)
	if cost == nil then
		return false, "max"
	end
	if typeof(marks) ~= "number" or not math.isfinite(marks) or marks < cost then
		return false, "marks"
	end
	return true, ""
end

function Stats.maxHealth(base: number, level: number): number
	return base + Stats.HealthPerStep * cleanLevel(level)
end

function Stats.walkSpeed(base: number, level: number): number
	return base * (1 + Stats.SpeedPerStep * cleanLevel(level))
end

function Stats.dodgeCooldown(base: number, level: number): number
	return base * (1 - Stats.DodgeCutPerStep * cleanLevel(level))
end

function Stats.bandageTime(base: number, level: number): number
	return base * (1 - Stats.BandageCutPerStep * cleanLevel(level))
end

-- The four server-owned trial numbers for one trial def and one save's levels.
function Stats.trialValues(def: any, levels: unknown): TrialValues
	local clean = Stats.sanitize(levels)
	local baseHealth = if def ~= nil
			and typeof(def.Health) == "table"
			and typeof(def.Health.Max) == "number"
		then def.Health.Max
		else Stats.BaseMaxHealth
	local baseWalk = if def ~= nil
			and typeof(def.Anim) == "table"
			and typeof(def.Anim.Player) == "table"
			and typeof(def.Anim.Player.Run) == "table"
			and typeof(def.Anim.Player.Run.Speed) == "number"
		then def.Anim.Player.Run.Speed
		else Stats.BaseWalkSpeed
	local baseDodge = if def ~= nil
			and typeof(def.Dodge) == "table"
			and typeof(def.Dodge.Cooldown) == "number"
		then def.Dodge.Cooldown
		else Stats.BaseDodgeCooldown
	local baseBandage = if def ~= nil
			and typeof(def.Bandage) == "table"
			and typeof(def.Bandage.Time) == "number"
		then def.Bandage.Time
		else Stats.BaseBandageTime
	return {
		maxHealth = Stats.maxHealth(baseHealth, clean.health),
		walkSpeed = Stats.walkSpeed(baseWalk, clean.speed),
		dodgeCooldown = Stats.dodgeCooldown(baseDodge, clean.recovery),
		bandageTime = Stats.bandageTime(baseBandage, clean.recovery),
	}
end

-- What the next step changes, for the panel copy and tests.
function Stats.preview(line: string, level: number, def: any?): { [string]: number }
	local current = cleanLevel(level)
	local trialDef = if def ~= nil then def else TrialData.TrialOne
	local values = Stats.trialValues(trialDef, { health = 0, speed = 0, recovery = 0 })
	local now = Stats.trialValues(trialDef, {
		health = if line == "health" then current else 0,
		speed = if line == "speed" then current else 0,
		recovery = if line == "recovery" then current else 0,
	})
	local up = Stats.trialValues(trialDef, {
		health = if line == "health" then current + 1 else 0,
		speed = if line == "speed" then current + 1 else 0,
		recovery = if line == "recovery" then current + 1 else 0,
	})
	local _ = values
	if line == "health" then
		return { from = now.maxHealth, to = up.maxHealth }
	elseif line == "speed" then
		return { from = now.walkSpeed, to = up.walkSpeed }
	end
	return {
		from = now.dodgeCooldown,
		to = up.dodgeCooldown,
		bandageFrom = now.bandageTime,
		bandageTo = up.bandageTime,
	}
end

-- Panel geometry in pixels, pure so Lune checks the 568 x 320 phone layout.
-- The sheet sits in the top band, clear of both bottom thumb arcs (each a
-- 120 x 120 corner square), and every button row is 44 px tall.
Stats.ThumbArc = 120
Stats.TouchTarget = 44

export type PanelRect = { x: number, y: number, w: number, h: number }

function Stats.panelRect(width: number, height: number): PanelRect
	local w = math.max(320, math.floor(width))
	local h = math.max(240, math.floor(height))
	local margin = 8
	if w >= 700 then
		local pw = 560
		local ph = 420
		return { x = math.floor((w - pw) / 2), y = math.floor((h - ph) / 2), w = pw, h = ph }
	end
	if w > h then
		-- Landscape phone: 568x320 gives {8, 8, 552, 190}, bottom 198, above the
		-- thumb arcs that start at H - 120 = 200.
		local ph = math.min(190, h - Stats.ThumbArc - margin * 2)
		ph = math.max(150, ph)
		return { x = margin, y = margin, w = w - margin * 2, h = ph }
	end
	local ph = math.min(360, h - Stats.ThumbArc - 60)
	ph = math.max(220, ph)
	return { x = margin, y = math.max(40, math.floor((h - ph) / 2)), w = w - margin * 2, h = ph }
end

function Stats.thumbArcs(width: number, height: number): { PanelRect }
	local w = math.max(320, math.floor(width))
	local h = math.max(240, math.floor(height))
	local size = Stats.ThumbArc
	return {
		{ x = 0, y = h - size, w = size, h = size },
		{ x = w - size, y = h - size, w = size, h = size },
	}
end

function Stats.overlaps(a: PanelRect, b: PanelRect): boolean
	return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
end

return Stats
