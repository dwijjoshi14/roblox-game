--!strict
--[[
	DevHook.luau (shared, pure)
	The Studio-only test hook: the one flag that turns it on, and the pure rules it
	uses. No Roblox globals, so Lune checks every rule.

	The flag is false for real players:
	  - DevHook.enabled(env) needs env.isStudio == true (RunService:IsStudio()).
	    A live or published session always reads false, whatever the attribute says.
	  - The flag itself is the attribute DevHook.FLAG_ATTRIBUTE on the Server script.
	    It is never written into the published place; Studio sets it at run time.
	A dev path may edit a save only when the flag is on AND the save is local
	(memory fallback, or the Studio store). A real DataStore save is never touched.
--]]

local Progress = if script ~= nil then require(script.Parent:WaitForChild("Progress")) else require("./Progress")

local DevHook = {}

DevHook.FLAG_ATTRIBUTE = "MeridianDevHook"
-- Time written to a dev clear. It only feeds the record board in a test session.
DevHook.TestClearSeconds = 90

export type Env = {
	isStudio: boolean?,
	flag: any?,
	studioStore: boolean?,
}

export type Grant = {
	marks: number?,
	clearTrialOne: boolean?,
	clearTrialTwo: boolean?,
	hub: boolean?,
	-- Round 18: lets Continue target Trial One again (clears and records stay).
	replayTrialOne: boolean?,
	-- Round 27: set the saved clear count and carried fall count directly.
	clearCount: number?,
	patronCarried: number?,
	-- Round 70 dev hooks: kiosk state (lastResult fail) and board state (both trials cleared).
	fail: boolean?,
	board: boolean?,
}

export type WavePlan = {
	elapsed: number,
	nextWave: number,
	skipWaves: number,
}

-- The one flag. True only inside Studio AND only when the attribute is exactly true.
function DevHook.enabled(env: Env?): boolean
	if env == nil or env.isStudio ~= true then
		return false
	end
	return env.flag == true
end

-- A save is local when it lives only in memory (fallback) or in the Studio store.
function DevHook.saveIsLocal(record: any, env: Env?): boolean
	if record == nil then
		return false
	end
	if record.fallback == true then
		return true
	end
	return env ~= nil and env.studioStore == true
end

-- A dev path may edit a save only when the flag is on and the save is local.
function DevHook.canEditSave(record: any, env: Env?): boolean
	if not DevHook.enabled(env) then
		return false
	end
	return DevHook.saveIsLocal(record, env)
end

-- Marks and cleared flags for a Studio test session. Uses the normal Progress
-- rules with zero reward, so no balance number changes. Returns a new copy.
function DevHook.grantProgress(progress: any, grant: Grant?, now: number): any
	local out = Progress.sanitize(progress)
	if grant == nil then
		return out
	end
	local cleanNow = math.max(0, math.floor(now))
	if grant.clearTrialOne == true then
		out = Progress.recordClear(out, DevHook.TestClearSeconds, 0, cleanNow)
	end
	if grant.clearTrialTwo == true then
		out = Progress.recordTrialTwoClear(out, DevHook.TestClearSeconds, 0, cleanNow)
	end
	if grant.hub == true then
		local beat = Progress.applyBeat(out, "HubEnter", cleanNow)
		if beat then
			out = beat
		end
	end
	if typeof(grant.marks) == "number" and math.isfinite(grant.marks) then
		out.marks = math.clamp(math.floor(grant.marks), 0, Progress.MaxMarks)
	end
	if grant.replayTrialOne == true then
		out.trialOneCleared = false
	end
	-- Round 27 dev readout: set the clear count and the carried fall count so
	-- the fifth clear close card can be reached in one Studio run.
	if typeof(grant.clearCount) == "number" and math.isfinite(grant.clearCount) then
		out.clearCount = math.clamp(math.floor(grant.clearCount), 0, Progress.MaxClearCount)
		if out.clearCount > 0 then
			out.trialOneCleared = true
		end
	end
	if typeof(grant.patronCarried) == "number" and math.isfinite(grant.patronCarried) then
		out.patronCarried = math.clamp(math.floor(grant.patronCarried), 0, Progress.MaxClearCount)
	end
	if grant.fail == true then
		out.lastResult = "fail"
	end
	if grant.board == true then
		out.trialOneCleared = true
		out.trialTwoClearCount = math.max(1, out.trialTwoClearCount)
		out.lastResult = "none"
	end
	return Progress.sanitize(out)
end

-- Plan for jumping straight to a wave of a trial. nil when the wave does not exist.
function DevHook.waveJump(waves: { any }?, wave: number): WavePlan?
	if waves == nil or typeof(wave) ~= "number" then
		return nil
	end
	if wave ~= math.floor(wave) or wave < 1 or wave > #waves then
		return nil
	end
	local def = waves[wave]
	if def == nil or typeof(def.at) ~= "number" then
		return nil
	end
	return { elapsed = def.at, nextWave = wave, skipWaves = wave - 1 }
end

-- Plan for running the clock to its end so the next tick writes the clear card.
function DevHook.clearJump(clockSeconds: any, waveCount: number): WavePlan?
	if typeof(clockSeconds) ~= "number" or clockSeconds <= 0 then
		return nil
	end
	return { elapsed = clockSeconds, nextWave = waveCount + 1, skipWaves = waveCount }
end

return DevHook
