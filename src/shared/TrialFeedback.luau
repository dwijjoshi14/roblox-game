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
	flash: number,
	motes: number,
	vignette: number,
	desat: number,
	goldFlash: number,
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
	flash: number,
	motes: number,
	vignette: number,
	desat: number,
	goldFlash: number,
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
		flash = 0,
		motes = 0,
		vignette = 0,
		desat = 0,
		goldFlash = 0,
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
	state.flash = math.max(0, state.flash - delta / FB.HitFlashSeconds)
	state.vignette = math.max(0, state.vignette - delta / FB.HurtVignetteSeconds)
	state.desat = math.max(0, state.desat - delta / FB.HurtDesatSeconds)
	state.goldFlash = math.max(0, state.goldFlash - delta / FB.FlareGoldFlashSeconds)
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
		flash = state.flash,
		motes = motes,
		vignette = state.vignette,
		desat = state.desat,
		goldFlash = state.goldFlash,
		flareActive = state.flareActive,
		flareElapsed = flareElapsed,
		flareCore = flareCore,
		flareLight = flareLight,
		flareZone = flareZone,
	}
end

return TrialFeedback
