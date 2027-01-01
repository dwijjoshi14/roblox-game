--!strict
--[[
	Round 105: Trial Three run rules. Pure constants and helpers.

	5:00 clock, four waves at 20, 95, 170 and 235 seconds, Night Bell at 170,
	final warning at 270, clear at 300. Solo path carries 21 enemies
	(9 Silt, 6 Soot, 6 Loam), alive cap 6, up to 4 Bearers.
--]]

local TrialThreeRules = {}

-- Tuning constants: one line each to change.
TrialThreeRules.CLOCK_SECONDS = 300 -- 5:00 clock, also the clear time
TrialThreeRules.WAVE_1_AT = 20 -- FIRST DARK
TrialThreeRules.WAVE_2_AT = 95 -- THE COLD
TrialThreeRules.WAVE_3_AT = 170 -- THE NIGHT BELL
TrialThreeRules.WAVE_4_AT = 235 -- THE FLOOD
TrialThreeRules.NIGHT_BELL_AT = 170 -- Hearth halves, wicks go cold
TrialThreeRules.FINAL_WARNING_AT = 270 -- 30 seconds left, spawns stop
TrialThreeRules.SPAWN_STOP_AT = 270
TrialThreeRules.CLEAR_AT = 300 -- old clock length; kept as the run clock budget
TrialThreeRules.BOSS_AT = 250 -- the Conductor takes the floor; the clear is his fall
TrialThreeRules.ALIVE_CAP = 6 -- constant alive enemy cap
TrialThreeRules.MAX_PLAYERS = 4 -- up to 4 Bearers
TrialThreeRules.EXTRA_PER_BEARER = 2 -- 1 Silt and 1 Soot per extra Bearer each wave
TrialThreeRules.PURSE = 280 -- clear purse
TrialThreeRules.TEAM_BONUS = 50 -- extra when every Bearer still stands
TrialThreeRules.HALF_HEARTH_RADIUS = 2 -- Hearth half width after the Night Bell
TrialThreeRules.WAVE_TIMES = { 20, 95, 170, 235 }

function TrialThreeRules.clearReward(allStanding: boolean): number
	return TrialThreeRules.PURSE + (if allStanding then TrialThreeRules.TEAM_BONUS else 0)
end

return TrialThreeRules
