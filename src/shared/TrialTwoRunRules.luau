--!strict
--[[
	Round 106: Trial Two rework rules, "The Burning Platform". Pure constants
	and helpers, no Roblox types, so Lune tests every number.

	The Long Platform becomes a run for the front door of a burning train:
	- a wall of fire starts at FIRE_START_X and rolls toward the door at
	  FIRE_SPEED studs per second;
	- 8 floor panels run from x -28 to x 28. Each warns PANEL_LEAD_SECONDS
	  before it drops into the dark as the fire reaches its near edge;
	- the Bearer starts at START_X and clears at DOOR_X;
	- 4 groups of enemies (8 Silt, 4 Loam) wait ahead along the run, alive cap 6.
--]]

local TrialTwoRunRules = {}

-- Tuning constants: one line each to change.
TrialTwoRunRules.FIRE_SPEED = 5.5 -- studs per second, steady front
TrialTwoRunRules.FIRE_GRACE_SECONDS = 1.5 -- fire holds at its start before rolling
TrialTwoRunRules.PANEL_LEAD_SECONDS = 1.5 -- warning before one panel drops
TrialTwoRunRules.RUN_LENGTH = 54 -- studs from start line to front door
TrialTwoRunRules.START_X = -26 -- Bearer start inside panel 1
TrialTwoRunRules.DOOR_CLEAR_MAX_Y = 6 -- clear only on the deck, not above it
TrialTwoRunRules.DOOR_X = 28 -- front door threshold
TrialTwoRunRules.FIRE_START_X = -31 -- fire wall starts behind the start line
TrialTwoRunRules.FIRE_CATCH_MARGIN = 0.8 -- contact reach past the fire plane
TrialTwoRunRules.PANEL_COUNT = 8 -- floor panels along the run
TrialTwoRunRules.PANEL_LENGTH = 7 -- studs per panel
TrialTwoRunRules.PANEL_FIRST_X = -28 -- near edge of panel 1
TrialTwoRunRules.PANEL_Z_CENTER = 4 -- run lane centre
TrialTwoRunRules.PANEL_Z_SIZE = 10 -- run lane width
TrialTwoRunRules.ALIVE_CAP = 6 -- constant alive enemy cap
TrialTwoRunRules.HEALTH = 100 -- starting health
TrialTwoRunRules.PURSE = 200 -- clear purse
TrialTwoRunRules.TEAM_BONUS = 40 -- extra when every Bearer still stands
TrialTwoRunRules.SILT_COUNT = 8 -- solo enemies of type Silt
TrialTwoRunRules.LOAM_COUNT = 4 -- solo enemies of type Loam
TrialTwoRunRules.MAX_PLAYERS = 4 -- up to 4 Bearers
-- Round 107: fire look. Two extra run parts (melt line, ember anchor) and the
-- existing warm RimLight reparented to the wall; smoke and embers reuse the
-- existing ash and mist emitters. No new light, emitter or texture.
TrialTwoRunRules.FIRE_FX_PARTS = 3 -- FireMeltLine + FireFxAnchor + FireSmokeAnchor
TrialTwoRunRules.FIRE_LIGHT_RANGE = 18 -- low wide warm light on the front
TrialTwoRunRules.FIRE_LIGHT_BRIGHTNESS = 2.4
TrialTwoRunRules.FIRE_LIGHT_RGB = { 255, 124, 42 }
TrialTwoRunRules.FIRE_SMOKE_ANCHOR_Y = 5.0 -- smoke lifts above the wall top
TrialTwoRunRules.SMOKE_RATE = 14 -- smoke particles per second above the front
TrialTwoRunRules.EMBER_RATE = 16 -- embers per second lifting off the front
TrialTwoRunRules.EMBER_BURST = 26 -- embers on one panel drop
TrialTwoRunRules.DUST_BURST = 14 -- dust puffs on one panel drop
TrialTwoRunRules.MELT_AHEAD = 0.9 -- studs ahead of the fire plane
TrialTwoRunRules.MELT_WIDTH = 0.55 -- studs across the floor along the front
TrialTwoRunRules.MELT_HEIGHT = 0.08
TrialTwoRunRules.MELT_Y = 0.065 -- just above the panel top
-- Round 120 TRL-02: panels shudder for a short beat before they drop, and
-- the heat grade fades in when the fire front is close to the local Bearer.
TrialTwoRunRules.PANEL_SHUDDER_SECONDS = 0.35 -- shudder window before drop
TrialTwoRunRules.PANEL_SHUDDER_AMP = 0.09 -- studs of side shake
TrialTwoRunRules.PANEL_SHUDDER_TILT = 0.02 -- radians of tilt shake
TrialTwoRunRules.FIRE_HEAT_NEAR = 4 -- studs: full warm edge tint
TrialTwoRunRules.FIRE_HEAT_FAR = 26 -- studs: no edge tint

-- Enemy groups: triggerX is the furthest active Bearer x that opens the group.
-- Every group is 2 Silt + 1 Loam, 4 groups = 8 Silt + 4 Loam.
TrialTwoRunRules.GROUPS = {
	{
		triggerX = -26,
		spawn = {
			{ kind = "Silt", point = "RunA" },
			{ kind = "Silt", point = "RunB" },
			{ kind = "Loam", point = "RunC" },
		},
	},
	{
		triggerX = -14,
		spawn = {
			{ kind = "Silt", point = "RunD" },
			{ kind = "Silt", point = "RunE" },
			{ kind = "Loam", point = "RunF" },
		},
	},
	{
		triggerX = -2,
		spawn = {
			{ kind = "Silt", point = "RunG" },
			{ kind = "Silt", point = "RunH" },
			{ kind = "Loam", point = "RunI" },
		},
	},
	{
		triggerX = 10,
		spawn = {
			{ kind = "Silt", point = "RunJ" },
			{ kind = "Silt", point = "RunK" },
			{ kind = "Loam", point = "RunL" },
		},
	},
}

function TrialTwoRunRules.fireXAt(elapsed: number): number
	local t = elapsed - TrialTwoRunRules.FIRE_GRACE_SECONDS
	if t < 0 then
		t = 0
	end
	return TrialTwoRunRules.FIRE_START_X + TrialTwoRunRules.FIRE_SPEED * t
end

function TrialTwoRunRules.panelLeft(index: number): number
	local i = math.clamp(math.floor(index), 1, TrialTwoRunRules.PANEL_COUNT)
	return TrialTwoRunRules.PANEL_FIRST_X + (i - 1) * TrialTwoRunRules.PANEL_LENGTH
end

function TrialTwoRunRules.panelDropAt(index: number): number
	local left = TrialTwoRunRules.panelLeft(index)
	return TrialTwoRunRules.FIRE_GRACE_SECONDS + (left - TrialTwoRunRules.FIRE_START_X) / TrialTwoRunRules.FIRE_SPEED
end

function TrialTwoRunRules.panelWarnAt(index: number): number
	local warnAt = TrialTwoRunRules.panelDropAt(index) - TrialTwoRunRules.PANEL_LEAD_SECONDS
	return if warnAt > 0 then warnAt else 0
end

function TrialTwoRunRules.fireAtDoor(): number
	return TrialTwoRunRules.FIRE_GRACE_SECONDS
		+ (TrialTwoRunRules.DOOR_X - TrialTwoRunRules.FIRE_START_X) / TrialTwoRunRules.FIRE_SPEED
end

function TrialTwoRunRules.runProgress(x: number): number
	return math.clamp((x - TrialTwoRunRules.START_X) / TrialTwoRunRules.RUN_LENGTH, 0, 1)
end

function TrialTwoRunRules.clearMarks(allStanding: boolean): number
	return TrialTwoRunRules.PURSE + (if allStanding then TrialTwoRunRules.TEAM_BONUS else 0)
end

return TrialTwoRunRules
