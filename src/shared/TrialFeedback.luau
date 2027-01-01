--!strict
--[[
	TrialFeedback.luau
	Pure feedback state for Trial One. No Roblox globals, so Lune tests can
	drive it. TrialEffects turns the sample into camera kick, Silt flash,
	hurt overlay and the flare burst.

	Kinds: "hit", "kill", "miss", "hurt", "flare".
--]]

local TrialData = if script ~= nil then require(script.Parent:WaitForChild("TrialData")) else require("./TrialData")
local FB = TrialData.Feedback

export type State = {
	kind: string,
	kickTime: number,
	kickStrength: number,
	kickSeconds: number,
	freeze: number,
	-- Round 47: hitstop seconds left (client only, never stacks above the cap).
	hitstop: number,
	flash: number,
	motes: number,
	vignette: number,
	desat: number,
	goldFlash: number,
	-- Round 116 CMB-02: small counter mark pulse, separate from the flare flash.
	counterFlash: number,
	flareElapsed: number,
	flareActive: boolean,
}

export type Sample = {
	kickX: number,
	kickY: number,
	kickPitch: number,
	kickYaw: number,
	kickRoll: number,
	frozen: boolean,
	-- Round 47: hitstop left at the start of this frame. Above 0 means the
	-- attacker and the target hold their pose for this frame.
	hitstop: number,
	flash: number,
	motes: number,
	vignette: number,
	desat: number,
	goldFlash: number,
	counterFlash: number,
	flareActive: boolean,
	flareElapsed: number,
	flareCore: number,
	flareLight: number,
	flareZone: number,
}

local TrialFeedback = {}

function TrialFeedback.new(): State
	return {
		kind = "",
		kickTime = 0,
		kickStrength = 0,
		kickSeconds = 0,
		freeze = 0,
		hitstop = 0,
		flash = 0,
		motes = 0,
		vignette = 0,
		desat = 0,
		goldFlash = 0,
		counterFlash = 0,
		flareElapsed = 0,
		flareActive = false,
	}
end

function TrialFeedback.onHit(state: State, kill: boolean?): ()
	state.kind = if kill then "kill" else "hit"
	state.kickTime = 0
	state.kickStrength = FB.HitKick
	state.kickSeconds = FB.HitKickSeconds
	state.freeze = FB.HitFreezeSeconds
	state.flash = 1
	state.motes = if kill then FB.KillMotes else FB.HitMotes
end

-- Round 116 CMB-02: counter hit adds a small gold ring pulse on the screen.
function TrialFeedback.onCounter(state: State): ()
	state.counterFlash = 1
end

-- Round 47: hitstop length for a kind ("hit", "heavy" or "kill"), capped.
function TrialFeedback.hitstopSeconds(kind: string): number
	local seconds = if kind == "kill" then FB.HitstopKill elseif kind == "heavy" then FB.HitstopHeavy else FB.HitstopHit
	return math.min(seconds, FB.HitstopMax)
end

-- Round 47: hitstop stack guard. Take the longest request, never the sum, and
-- never more than the cap (the kill value). Several hits in the same frame
-- merge into one short freeze instead of adding up into a long one.
function TrialFeedback.requestHitstop(state: State, kind: string): ()
	local seconds = TrialFeedback.hitstopSeconds(kind)
	state.hitstop = math.min(math.max(state.hitstop, seconds), FB.HitstopMax)
end

-- Round 119 VFX-01: heavier hit or counter kick from FxData, never weaker
-- than the current kick, with the refresh time reset.
function TrialFeedback.requestKick(state: State, strength: number, seconds: number): ()
	if strength >= state.kickStrength then
		state.kickStrength = strength
		state.kickSeconds = seconds
	end
	state.kickTime = 0
end

function TrialFeedback.onMiss(state: State): ()
	state.kind = "miss"
	state.kickTime = 0
	state.kickStrength = FB.MissKick
	state.kickSeconds = FB.MissKickSeconds
	state.freeze = 0
	state.flash = 0
	state.motes = 0
end

function TrialFeedback.onHurt(state: State): ()
	state.kind = "hurt"
	state.kickTime = 0
	state.kickStrength = FB.HurtKick
	state.kickSeconds = FB.HurtKickSeconds
	state.vignette = 1
	state.desat = 1
end

function TrialFeedback.onFlare(state: State): ()
	state.kind = "flare"
	state.kickTime = 0
	state.kickStrength = FB.FlareKick
	state.kickSeconds = FB.FlareKickSeconds
	state.goldFlash = 1
	state.flareElapsed = 0
	state.flareActive = true
end

-- Advance one frame and return the feedback sample. cameraKickEnabled false
-- keeps the other feedback and returns zero camera movement.
function TrialFeedback.step(state: State, dt: number, cameraKickEnabled: boolean?): Sample
	local delta = math.max(0, dt)
	local enabled = cameraKickEnabled ~= false

	state.kickTime += delta
	local u = if state.kickSeconds > 0 then state.kickTime / state.kickSeconds else 1
	local envelope = if u < 1 then math.sin(math.pi * u) * (1 - u) else 0
	local amp = if enabled then math.clamp(state.kickStrength * envelope, -FB.MaxKickRadians, FB.MaxKickRadians) else 0

	local frozen = state.freeze > 0
	state.freeze = math.max(0, state.freeze - delta)
	local hitstopLeft = state.hitstop
	state.hitstop = math.max(0, state.hitstop - delta)
	state.flash = math.max(0, state.flash - delta / FB.HitFlashSeconds)
	state.vignette = math.max(0, state.vignette - delta / FB.HurtVignetteSeconds)
	state.desat = math.max(0, state.desat - delta / FB.HurtDesatSeconds)
	state.goldFlash = math.max(0, state.goldFlash - delta / FB.FlareGoldFlashSeconds)
	state.counterFlash = math.max(0, state.counterFlash - delta / FB.CounterFlashSeconds)
	local motes = state.motes
	state.motes = 0

	local flareElapsed = state.flareElapsed
	local flareCore = 0
	local flareLight = 0
	local flareZone = 0
	if state.flareActive then
		state.flareElapsed += delta
		flareElapsed = state.flareElapsed
		local e = flareElapsed
		local burst = TrialData.Flare.BurstSeconds
		local lightFade = TrialData.Flare.LightFadeSeconds
		flareCore = math.max(0, 1 - e / burst)
		flareLight = if e < lightFade then (1 - e / lightFade) ^ 2 else 0
		local hold = TrialData.Flare.StunSeconds
		local fade = TrialData.Flare.ZoneFadeSeconds
		if e <= hold then
			flareZone = math.min(1, e / 0.08)
		else
			flareZone = math.max(0, 1 - (e - hold) / fade)
		end
		if e > hold + fade then
			state.flareActive = false
		end
	end

	return {
		kickX = amp * 1.5,
		kickY = amp * 0.9,
		kickPitch = amp * 0.62,
		kickYaw = amp * 0.28,
		kickRoll = amp * 0.16,
		frozen = frozen,
		hitstop = hitstopLeft,
		flash = state.flash,
		motes = motes,
		vignette = state.vignette,
		desat = state.desat,
		goldFlash = state.goldFlash,
		counterFlash = state.counterFlash,
		flareActive = state.flareActive,
		flareElapsed = flareElapsed,
		flareCore = flareCore,
		flareLight = flareLight,
		flareZone = flareZone,
	}
end

return TrialFeedback
