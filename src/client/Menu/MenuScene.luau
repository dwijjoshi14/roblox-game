--!strict
--[[
	MenuScene.luau
	The live 3D scene behind the main menu. Client only. Its own site, far from the
	cutscene set, so the two never touch.

	Rebuilt in the cinematic language of docs/design/cinematic-art-direction.md.
	The set is built by MenuStation (Pier Nine waiting hall, quay and harbour) and
	MenuBackdrop (city glow layers, cranes, sky, fog, rain, ghost train, pages). The last
	train is gone; only its ghost runs the empty rails. This module grades the light,
	moves the clouds, drives the one RenderStepped loop and counts every instance
	against the phone budget.

	Phone first: anchored parts only, no shadows on any light, each emitter at 100 or
	fewer particles per second. On touch only devices (no keyboard) the scene turns off
	clouds, dust motes, the headlight motes and depth of field, and lowers the rain.
	One RenderStepped loop. Every instance is counted against MenuScene.Budget.

	Call start() to capture the camera and grade, destroy() to give both back.
--]]

local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local AirRule = require(Shared:WaitForChild("AirRule"))
local Anim = require(Shared:WaitForChild("Anim"))
local Ease = require(Shared:WaitForChild("Ease"))
local HubLogic = require(Shared:WaitForChild("HubLogic"))
local MenuData = require(Shared:WaitForChild("MenuData"))
local MenuStation = require(script.Parent:WaitForChild("MenuStation"))
local MenuBackdrop = require(script.Parent:WaitForChild("MenuBackdrop"))
local Kit = require(script.Parent:WaitForChild("MenuKit"))
local MenuTextures = require(script.Parent:WaitForChild("MenuTextures"))
local AudioDirector = require(script.Parent.Parent:WaitForChild("Audio"):WaitForChild("AudioDirector"))

local SITE = Kit.SITE
local FOG_COLOR = Kit.FOG_COLOR
local at = Kit.at

export type SceneStats = {
	parts: number,
	lights: number,
	emitters: number,
	beams: number,
}

export type MenuSceneOptions = {
	hasSave: boolean?,
	progress: any?,
}

export type MenuScene = {
	start: () -> (),
	destroy: () -> (),
	stats: SceneStats,
}

local MenuScene = {}

-- Phone budget for the whole menu scene. The scene counts itself on build and warns if
-- any number goes over. The art direction doc caps emitters at 100 particles per second.
MenuScene.Budget = {
	-- Raised for the east wing (second platform, tunnel mouth, mezzanine and
	-- ticket hall): 388 parts, 12 lights, 8 emitters, 12 beams measured by
	-- tools/perf/audit.luau. Still under the 450-part scene ceiling.
	parts = 440,
	lights = 12,
	emitters = 8,
	beams = 14,
}

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

-- Hub camera keys for the 56 s crane loop: position and look point relative to
-- the site origin. Round 22: the loop now drifts in front of the hall wall with
-- the record board held right of centre for the whole cycle, so a player who
-- joins reads the whole panel at 1280 x 901 without walking or turning. The
-- move stays small: about three studs of drift, the same eased keys, push in,
-- breath and ghost shake as before. Round 23 shifts every look point 1.5 studs
-- left and 0.1 down, with the board at scale 1.65, so the board frame sits
-- clear of the title tagline, the save strip and the Watcher eye for the
-- whole cycle at 1280 x 901 and 1920 x 1080.
-- Round 31: the 27 degree pan swept the sky across the whole frame and carried
-- the constellation behind the tower tops and across the phone title. The four
-- keys now hold the loop start framing (yaw about -7 degrees) with a small
-- drift of a few tenths of a stud, so the sky pocket at the left of the frame
-- stays put the whole cycle. Breath, push in and the sky wobble below are
-- smaller to match.
-- Round 33: look point shift left on the compact phone frame (studs).
local PHONE_HUB_YAW = 0.75

-- Round 34: all four keys hold the same x and the same yaw (look x is pos x
-- minus 1.52), so the left sky clearance stays steady over the whole loop.
-- Position y and z still drift and push in; there is still no camera pan.
local CAMERA_KEYS = {
	{ pos = Vector3.new(-7.0, 4.46, 1.48), look = Vector3.new(-8.52, 2.32, -10.9) },
	{ pos = Vector3.new(-7.0, 4.36, 1.48), look = Vector3.new(-8.52, 2.26, -10.9) },
	{ pos = Vector3.new(-7.0, 4.42, 1.48), look = Vector3.new(-8.52, 2.26, -10.9) },
	{ pos = Vector3.new(-7.0, 4.44, 1.48), look = Vector3.new(-8.52, 2.29, -10.9) },
}
-- Round 34: the four keys hold the same x, yaw and z (1.48), so the camera
-- no longer turns or slides toward the left arc over the loop. It still moves
-- up and down in y, breathes and pushes in a little. The look point x also
-- follows the camera x so the yaw holds at the loop start value.
local CAMERA_YAW = (CAMERA_KEYS[1].look.X - CAMERA_KEYS[1].pos.X) / (CAMERA_KEYS[1].look.Z - CAMERA_KEYS[1].pos.Z)

local function new(options: MenuSceneOptions?): MenuScene
	local lowTier = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local textures = MenuData.Menu.Textures
	local hubOptions = {
		hasSave = options ~= nil and options.hasSave == true,
		progress = if options ~= nil then options.progress else nil,
	}

	local folder = Instance.new("Folder")
	folder.Name = "MeridianMenuSet"
	folder.Parent = workspace

	local station = MenuStation.build(folder, lowTier, textures, hubOptions)
	local backdrop = MenuBackdrop.build(folder, station.set, lowTier, textures)
	local lamps = station.lamps
	local GHOST_FILL = 0.7
	local clockLight = station.clockLight
	local hub = station.hub
	local beat = HubLogic.returnBeat(hubOptions.progress, hubOptions.hasSave)
	if beat.result == "fail" then
		hub.keeper.setLine(beat.keeperLine)
	end
	local wing = station.wing
	local dialCentre = station.dialCentre
	local hourHand = station.hourHand
	local minuteHand = station.minuteHand
	local secondHand = station.secondHand
	local fogSheets = backdrop.fogSheets
	local rainRig = backdrop.rainRig
	local skySpin = backdrop.skySpin
	local skyArcParts = backdrop.skyArcParts
	local skyArcBeams = backdrop.skyArcBeams
	local ghost = backdrop.ghost
	local ghostBody = backdrop.ghostBody
	local ghostLight = backdrop.ghostLight
	local ghostHighlight = backdrop.ghostHighlight
	local shards = backdrop.shards
	local nearPages = backdrop.nearPages

	-- ============================================================== grade, clouds, post

	local lightingAny: any = Lighting
	local lightingBackup: { [string]: any } = {}
	local lightingProps = {
		"Ambient",
		"OutdoorAmbient",
		"Brightness",
		"ClockTime",
		"EnvironmentDiffuseScale",
		"EnvironmentSpecularScale",
		"ExposureCompensation",
		"FogStart",
		"FogEnd",
		"FogColor",
	}
	for _, prop in lightingProps do
		lightingBackup[prop] = lightingAny[prop]
	end
	local oldStyle = lightingAny.LightingStyle
	local oldPriority = lightingAny.PrioritizeLightingQuality
	pcall(function()
		lightingAny.LightingStyle = (Enum :: any).LightingStyle.Realistic
		lightingAny.PrioritizeLightingQuality = true
	end)
	-- One air rule for every space (shared/AirRule.luau). The menu is the
	-- reference look: cold blue base, one gold source, fog that grows with
	-- distance, tight bloom and soft focus. A touch only phone resolves the same
	-- space with the costly layers stepped down, so the grade holds and the
	-- frame rate stays.
	local air = AirRule.resolve("Menu", lowTier)
	Lighting.Ambient = rgb(air.ambient)
	Lighting.OutdoorAmbient = rgb(air.outdoorAmbient)
	Lighting.Brightness = air.brightness
	Lighting.ClockTime = air.clockTime
	Lighting.EnvironmentDiffuseScale = air.diffuse
	Lighting.EnvironmentSpecularScale = air.specular
	Lighting.ExposureCompensation = air.exposure
	Lighting.FogStart = air.fogStart
	Lighting.FogEnd = air.fogEnd
	Lighting.FogColor = rgb(air.fogColor)

	local sky = Instance.new("Sky")
	sky.Name = "MenuSky"
	sky.StarCount = 3000
	sky.CelestialBodiesShown = false
	sky.SunAngularSize = 0
	sky.MoonAngularSize = 0
	-- Star field (sky_star_field.png) on all six faces of the engine sky, so the
	-- drifting dome has a star layer behind it. Empty id keeps the default sky.
	local starSky = MenuTextures.url("StarField")
	if starSky ~= "" then
		sky.SkyboxBk = starSky
		sky.SkyboxDn = starSky
		sky.SkyboxFt = starSky
		sky.SkyboxLf = starSky
		sky.SkyboxRt = starSky
		sky.SkyboxUp = starSky
	end
	sky.Parent = Lighting
	local atmosphere = Instance.new("Atmosphere")
	atmosphere.Name = "MenuAtmosphere"
	atmosphere.Density = air.density
	atmosphere.Offset = air.offset
	atmosphere.Color = rgb(air.airColor)
	atmosphere.Decay = rgb(air.decay)
	atmosphere.Haze = air.haze
	atmosphere.Glare = air.glare
	atmosphere.StartDistance = air.startDistance
	atmosphere.Parent = Lighting
	local correction = Instance.new("ColorCorrectionEffect")
	correction.Name = "MenuGrade"
	correction.Saturation = air.saturation
	correction.Contrast = air.contrast
	-- Round 9: the grade lift is the lever that reads under Voxel at night.
	correction.Brightness = air.gradeBrightness
	correction.TintColor = rgb(air.tint)
	correction.Parent = Lighting
	-- Art direction bloom: Intensity = 0.55, Size = 20, Threshold = 0.9 on desktop
	-- (AirRule Spaces.Menu). AirRule steps the same look down on touch phones.
	local bloom = Instance.new("BloomEffect")
	bloom.Name = "MenuBloom"
	bloom.Intensity = air.bloomIntensity
	bloom.Size = air.bloomSize
	bloom.Threshold = air.bloomThreshold
	bloom.Parent = Lighting

	-- Round 28: soft far look without a DepthOfFieldEffect. The round 27 and 28
	-- bisect showed the DoF pass costs the hub a full loop and later (p95 33 ms
	-- with it on against 18 ms with it off) while fresh it is free. There is no
	-- second DoF, no property churn and no Lighting difference after a loop, so
	-- the pass itself is the cost. A tighter, subtle far fog gives the same read
	-- (the hall stays sharp, the far skyline and the near pages soften into the
	-- night air) on the fog the menu already pays for. Touch only phones keep the
	-- AirRule fog as it is.
	-- Round 28: the far soft read is a tight far fog on the fog the menu already
	-- pays for. Round 28 tried three soft passes after the DoF: a BlurEffect
	-- (Size 3: after loop p95 29.27 ms, 2 over), a wider MenuBloom (Size 44:
	-- p95 29.44 ms) and the old DoF (p95 33 ms). Each one costs the hub again
	-- after a loop, while the fresh hub is free. With the fog alone the hub
	-- after a loop swings p95 18.1 ms to 28.2 ms; see performance-budget round 28.
	-- Round 28b: fog 44/300 with a stronger far colour was tried and dropped:
	-- after a loop it read p95 29.29 ms against a 22 ms bar. The soft far look
	-- is traded for frame time and stays traded; the fog stays 52/360 on the
	-- AirRule night colour.
	if air.dof then
		Lighting.FogStart = math.min(air.fogStart, 52)
		Lighting.FogEnd = math.min(air.fogEnd, 360)
	end

	-- Moving clouds on the wind. Backed up and restored on destroy.
	local workspaceAny: any = workspace
	local oldWind = workspaceAny.GlobalWind
	local terrain = workspace:FindFirstChildOfClass("Terrain")
	local clouds: any = if terrain then terrain:FindFirstChildOfClass("Clouds") else nil
	local oldClouds: { [string]: any }? = nil
	if clouds then
		oldClouds = { Cover = clouds.Cover, Density = clouds.Density, Color = clouds.Color }
	end
	if air.clouds then
		if clouds then
			pcall(function()
				clouds.Cover = 0.5
				clouds.Density = 0.3
				clouds.Color = FOG_COLOR
			end)
		end
		pcall(function()
			workspaceAny.GlobalWind = Vector3.new(2, 0, -1)
		end)
	end

	-- Scene self count against the phone budget.
	local stats: SceneStats = { parts = 0, lights = 0, emitters = 0, beams = 0 }
	for _, descendant in folder:GetDescendants() do
		if descendant:IsA("BasePart") then
			stats.parts += 1
		elseif descendant:IsA("Light") then
			stats.lights += 1
		elseif descendant:IsA("ParticleEmitter") then
			stats.emitters += 1
		elseif descendant:IsA("Beam") then
			stats.beams += 1
		end
	end
	if
		stats.parts > MenuScene.Budget.parts
		or stats.lights > MenuScene.Budget.lights
		or stats.emitters > MenuScene.Budget.emitters
		or stats.beams > MenuScene.Budget.beams
	then
		warn(
			`[MenuScene] over budget: {stats.parts} parts, {stats.lights} lights, {stats.emitters} emitters, {stats.beams} beams`
		)
	end

	local camera = workspace.CurrentCamera
	local oldCameraType: any = nil
	local oldFov = 70
	local oldCframe = CFrame.new()
	local cameraCaptured = false
	if camera then
		oldCameraType = camera.CameraType
		oldFov = camera.FieldOfView
		oldCframe = camera.CFrame
	end

	local connection: RBXScriptConnection? = nil
	local elapsed = 0
	local idleClock = 0
	local watcherClock = 0
	local watcherDt = 0
	local lastSnap = 0
	local snapUntil = -1
	local started = false
	local beatElapsed = 0
	local beatDone = beat.result == "none"
	local watcherTrack: { any } = {}
	local phoneArcHidden: boolean? = nil

	local function placeHand(hand: Part, length: number, angleDegrees: number, zOffset: number)
		local radians = math.rad(angleDegrees)
		hand.CFrame = CFrame.new(dialCentre + Vector3.new(0, 0, zOffset))
			* CFrame.Angles(0, 0, radians)
			* CFrame.new(0, length / 2, 0)
	end

	local function update(deltaTime: number)
		local dt = math.min(0.1, deltaTime)
		elapsed += dt

		-- Return beat, played once per visit. Clear: Watchers look up at the player
		-- once and the wall lamps come up a shade. Fail: lamps are already on and
		-- the keeper slip prints its line, then clears. Nothing loops.
		if not beatDone then
			beatElapsed += dt
			if beat.result == "clear" then
				local alpha = math.clamp(beatElapsed / 0.9, 0, 1)
				local eased = Ease.inOutCubic(alpha)
				local playerPoint = Vector3.new(SITE.X - 30, 0, SITE.Z + 14.5)
				for _, watcher in hub.watchers do
					local target =
						CFrame.lookAt(watcher.headPos, Vector3.new(playerPoint.X, watcher.headPos.Y, playerPoint.Z))
					local head = watcher.baseHead:Lerp(target, eased)
					watcher.head.CFrame = head
					watcher.eyes.CFrame = head * watcher.baseHead:ToObjectSpace(watcher.baseEyes)
				end
				for _, lamp in hub.wallLamps do
					lamp.light.Brightness = lamp.baseBrightness + (lamp.boostBrightness - lamp.baseBrightness) * eased
					lamp.bulb.Transparency = 0.12 - 0.06 * eased
				end
				if alpha >= 1 then
					beatDone = true
				end
			elseif beat.result == "fail" then
				if beatElapsed >= 9 then
					beatDone = true
					hub.keeper.setLine("")
				end
			else
				beatDone = true
			end
		end

		-- Round 23: idle life on the hall wall. The wall lamps ease up from a dim
		-- start as the hub shot settles, then breathe a hair with the drift so
		-- the wall and the board gain a slow pool of light. The clear beat still
		-- takes them up a shade and holds. The board wash beam sways with it.
		-- Round 24: these writes are throttled to five a second and the beam
		-- keeps the one transparency sequence it was built with, so the hub
		-- loop allocates nothing per frame and touches no property every frame.
		idleClock += dt
		if idleClock >= 0.2 then
			idleClock = 0
			if beat.result ~= "clear" then
				local settle = Ease.inOutSine(math.clamp(elapsed / 2.8, 0, 1))
				local swell = 0.5 + 0.5 * math.sin(elapsed * 0.17 + 0.6)
				for _, lamp in hub.wallLamps do
					if hub.world.lampBoost then
						-- Round 125 WLD-01: a saved clear keeps the hall lamps up.
						lamp.light.Brightness = lamp.boostBrightness * (0.94 + 0.06 * swell)
						lamp.bulb.Transparency = 0.06
					else
						lamp.light.Brightness = lamp.baseBrightness * (0.6 + 0.4 * settle)
							+ (lamp.boostBrightness - lamp.baseBrightness) * 0.3 * swell * settle
						lamp.bulb.Transparency = 0.16 - 0.04 * settle
					end
				end
			end
			for _, beam in hub.beams do
				beam.Width1 = 2.1 + 0.4 * math.sin(elapsed * 0.21 + 0.4)
			end
		end

		-- Watchers never freeze: the eye blinks on the shared timer and, once the
		-- return beat is done, the head turns softly to follow the camera. Round
		-- 125 WLD-01: this is throttled to 20 Hz and reuses one state table per
		-- watcher, so the hub creates no parts and does no per-frame allocations.
		watcherClock += dt
		watcherDt += dt
		if watcherClock >= 0.05 then
			watcherClock = 0
			local wdt = watcherDt
			watcherDt = 0
			if camera ~= nil then
				local camPos = camera.CFrame.Position
				local blinkCycle = elapsed % Anim.Watcher.BlinkPeriod
				local blinkStart = Anim.Watcher.BlinkPeriod - Anim.Watcher.BlinkSeconds
				local blink = 0
				if blinkCycle >= blinkStart then
					local b = (blinkCycle - blinkStart) / Anim.Watcher.BlinkSeconds
					local close = if b < 0.45 then Ease.inQuad(b / 0.45) else 1 - Ease.outQuad((b - 0.45) / 0.55)
					blink = close
				end
				for index, watcher in hub.watchers do
					local state = watcherTrack[index]
					if state == nil then
						state = { cf = watcher.baseHead, eyeSize = watcher.eyes.Size }
						watcherTrack[index] = state
					end
					if beatDone then
						local desired =
							CFrame.lookAt(watcher.headPos, Vector3.new(camPos.X, watcher.headPos.Y, camPos.Z))
						local alphaTrack = 1 - math.exp(-0.55 * wdt)
						state.cf = state.cf:Lerp(desired, alphaTrack)
						watcher.head.CFrame = state.cf
						watcher.eyes.CFrame = state.cf * watcher.baseHead:ToObjectSpace(watcher.baseEyes)
						local baseSize = state.eyeSize
						watcher.eyes.Size = Vector3.new(
							baseSize.X * (1 - 0.25 * blink),
							math.max(0.015, baseSize.Y * (1 - 0.82 * blink)),
							baseSize.Z
						)
						watcher.eyes.Transparency = 0.04 + 0.3 * blink
					else
						state.cf = watcher.head.CFrame
					end
				end
			end
		end

		-- The night sky (dome, dust lanes, constellation) drifts slowly around the
		-- harbour with a small tilt wobble and a soft bob. The drift is slow on
		-- purpose: the sky should feel alive, never spin.
		local drift = AirRule.Sky.drift
		local center = AirRule.Sky.center
		local tilt = math.sin(elapsed * drift.tiltSpeed) * drift.tilt
		local skyBob = math.sin(elapsed * drift.bobSpeed) * drift.bob
		skySpin:PivotTo(
			Kit.at(center[1], center[2] + skyBob, center[3]) * CFrame.Angles(tilt, elapsed * drift.yaw, tilt * 0.5)
		)

		-- Ghost echo train: 16 s loop with its own cyan glow and a soft shake.
		-- It arrives heavy, leans through the stop and coasts away, easing every phase.
		local ghostCfg = Anim.World.Ghost
		local cycle = elapsed % ghostCfg.Period
		local ghostX: number? = nil
		local ghostAlpha = 0
		if cycle < ghostCfg.ApproachEnd then
			local t = cycle / ghostCfg.ApproachEnd
			ghostX = -170 + 151.2 * Ease.inQuad(t)
			ghostAlpha = Ease.outQuad(math.clamp(cycle / 1.4, 0, 1))
		elseif cycle < ghostCfg.PassEnd then
			local t = (cycle - ghostCfg.ApproachEnd) / (ghostCfg.PassEnd - ghostCfg.ApproachEnd)
			ghostX = -18.8 + 40.8 * Ease.inOutSine(t)
			ghostAlpha = 1
		elseif cycle < ghostCfg.End then
			local t = (cycle - ghostCfg.PassEnd) / (ghostCfg.End - ghostCfg.PassEnd)
			ghostX = 22 + 249.4 * Ease.outCubic(t)
			ghostAlpha = math.max(0, 1 - Ease.outQuad(t))
		end
		local alpha = math.clamp(ghostAlpha, 0, 1)
		if ghostX then
			local weightBob = math.sin(cycle * 2.4) * ghostCfg.Bob * alpha
			local weightRoll = math.sin(cycle * 1.9 + 0.4) * ghostCfg.Roll * alpha
			ghost:PivotTo(at(ghostX, weightBob, 4.2) * CFrame.Angles(0, 0, weightRoll))
			ghostBody.Transparency = 0.55 + (1 - alpha) * 0.45
			for _, child in ghost:GetChildren() do
				if child:IsA("BasePart") and child ~= ghostBody then
					child.Transparency = 0.45 + (1 - alpha) * 0.5
				end
			end
			-- Round 9: the ghost glow keeps a soft cold base under the ghost pass,
			-- so the mid platform always has a cool fill.
			ghostLight.Brightness = GHOST_FILL + alpha * 1.2
			ghostHighlight.FillTransparency = 1 - alpha * 0.22
			ghostHighlight.OutlineTransparency = 1 - alpha * 0.45
		else
			ghost:PivotTo(at(-400, 0, 4.2))
			ghostLight.Brightness = GHOST_FILL
			ghostHighlight.FillTransparency = 1
			ghostHighlight.OutlineTransparency = 1
		end
		-- A soft jolt when the ghost reaches its stop, and a low rumble while it passes.
		local jolt = 0
		if cycle < 9 then
			jolt = Ease.outQuad(math.max(0, 1 - math.abs(cycle - ghostCfg.ApproachEnd) / 1.3))
		end
		local shake = math.clamp(math.max(alpha * 0.5, jolt * 0.85), 0, 1)

		-- Brass clock: hands run backwards, then snap forward for one frame every 5.5 s.
		-- The face light is the one gold source in the hall; it breathes slowly.
		local minuteAngle = -(elapsed * 30) % 360
		local hourAngle = -(elapsed * 2.5) % 360
		local secondAngle = -(elapsed * 140) % 360
		local snapIndex = math.floor(elapsed / 5.5)
		if snapIndex ~= lastSnap then
			lastSnap = snapIndex
			snapUntil = elapsed + 0.02
		end
		if elapsed < snapUntil then
			minuteAngle = (minuteAngle + 16) % 360
			hourAngle = (hourAngle + 5) % 360
			secondAngle = (secondAngle + 40) % 360
		end
		placeHand(minuteHand, 1.5, minuteAngle, 0.19)
		placeHand(hourHand, 1.0, hourAngle, 0.15)
		placeHand(secondHand, 1.8, secondAngle, 0.23)
		clockLight.Brightness = 1.0 + 0.08 * math.sin(elapsed * 1.3)

		-- East wing life: warm platform lamp breathe, cold apron lamp shimmer, the
		-- tunnel embers pulse, the signal lens blinks on its own cadence, and the
		-- light shafts widen and narrow a little so the air reads as wet and moving.
		if wing.platformLamp then
			local wl = wing.platformLamp
			local pulse = 0.5 + 0.5 * math.sin(elapsed * 2.7 + 0.4)
			wl.light.Brightness = wl.base * (0.9 + 0.1 * pulse)
			wl.bulb.Transparency = 0.08 + 0.04 * (1 - pulse)
		end
		if wing.eastLamp then
			local el = wing.eastLamp
			local ripple = 0.88 + 0.12 * math.sin(elapsed * 21 + 1.3)
			local dip = math.max(0, math.sin(elapsed * 0.9 + 2.2)) ^ 30
			el.light.Brightness = el.base * ripple * (1 - 0.6 * dip)
			el.bulb.Transparency = 0.08 + dip * 0.5
		end
		wing.tunnelLight.Brightness = 0.65 + 0.16 * math.sin(elapsed * 2.3) + 0.06 * math.sin(elapsed * 7.7)
		wing.emberStrip.Transparency = 0.32 + 0.1 * math.sin(elapsed * 3.1)
		-- Round 8 hero light: the gold ticket window is the one bright point.
		wing.ticketLight.Brightness = 3.3 + 0.2 * math.sin(elapsed * 1.1)
		local signalCycle = elapsed % 2.8
		local signalLit = if signalCycle < 1.1
			then 1
			elseif signalCycle < 1.35 then 1 - (signalCycle - 1.1) / 0.25
			else 0
		wing.signalLens.Transparency = 0.85 - 0.75 * signalLit
		for index, beam in wing.shafts do
			beam.Width1 = 3.6 + 0.5 * math.sin(elapsed * 0.6 + index * 1.3)
		end

		-- Slow works trolley: creeps out of the tunnel mouth, dwells by the wing
		-- lamp, then slips back. Eased at both ends so it never pops; a faint
		-- rail-click bob plays only while it moves.
		if wing.trolley then
			local tr = wing.trolley
			local run = (elapsed % 40) / 40
			local outT = if run < 0.4 then Ease.inOutSine(run / 0.4) else 1
			local backT = if run > 0.62 then Ease.inOutSine((run - 0.62) / 0.38) else 0
			local travel = outT - backT
			local moving = math.clamp(travel * (1 - travel) * 4, 0, 1)
			local bob = math.sin(elapsed * 19.0) * 0.02 * moving
			local tx = tr.home.X - 8.5 * travel
			tr.body.CFrame = at(tx, tr.home.Y + bob, tr.home.Z)
			tr.cab.CFrame = at(tx + 0.7, tr.home.Y + 0.72 + bob, tr.home.Z)
			tr.lamp.CFrame = at(tx - 1.42, tr.home.Y + 0.1 + bob, tr.home.Z)
			tr.lamp.Transparency = 0.12 + 0.1 * math.sin(elapsed * 5.1)
		end

		-- Kiosk front buzzes faintly and does one hard flicker now and then.
		if wing.vend then
			local buzz = 0.34 + 0.05 * math.sin(elapsed * 13) + 0.04 * math.sin(elapsed * 29.3)
			local blink = math.max(0, math.sin(elapsed * 0.41 + 1.7)) ^ 40
			wing.vend.Transparency = math.clamp(buzz + blink * 0.45, 0, 1)
		end

		-- Vent steam breathes: a slow swell plus short puff bursts.
		if wing.steam then
			local swell = 0.65 + 0.35 * math.sin(elapsed * 0.7)
			local puff = if math.sin(elapsed * 0.43 + 0.6) > 0.93 then 1.8 else 1
			wing.steam.Rate = wing.steamRate * swell * puff
		end

		-- Cold hanging lamps flicker: a fast shimmer plus a rare brownout dip.
		for index, lamp in lamps do
			local ripple = 0.88 + 0.12 * math.sin(elapsed * 23 + index * 2.1)
			local dip = math.max(0, math.sin(elapsed * 1.1 + index * 1.7)) ^ 28
			lamp.light.Brightness = 1.25 * ripple * (1 - 0.7 * dip)
			lamp.bulb.Transparency = 0.05 + dip * 0.55
			lamp.halo.Transparency = 0.78 + dip * 0.2
		end

		-- Low fog band drifts along the platform edge.
		for _, fog in fogSheets do
			local fx = fog.baseX + math.sin(elapsed * 0.07 + fog.phase) * 8
			local fy = fog.baseY + math.sin(elapsed * 0.11 + fog.phase) * 0.15
			fog.sheet.CFrame = at(fx, fy, fog.baseZ)
			fog.sheet.Transparency = 0.87 + 0.04 * math.sin(elapsed * 0.19 + fog.phase)
		end

		-- Page shards drift and turn over on eased flutter curves.
		local pageTurn = Anim.World.PageTurn
		for _, shard in shards do
			local x = shard.base.X + math.sin(elapsed * shard.speed + shard.phase) * shard.amplitude
			local y = shard.base.Y + math.cos(elapsed * shard.speed * 0.7 + shard.phase) * 0.9
			local z = shard.base.Z + math.sin(elapsed * shard.speed * 0.5 + shard.phase) * 0.8
			local turn = Ease.wave(elapsed, pageTurn.Period + (shard.phase % 1.3), shard.phase * 0.17)
			local roll = Ease.wave(elapsed, 5.4, shard.phase * 0.31)
			shard.part.CFrame = at(x, y, z)
				* CFrame.Angles(
					(Ease.inOutSine(turn) - 0.5) * 2 * pageTurn.Tilt + math.sin(elapsed * 0.4 + shard.phase) * 0.2,
					(Ease.inOutSine(roll) - 0.5) * 2 * pageTurn.Roll + elapsed * 0.08,
					(Ease.inOutSine(turn) - 0.5) * pageTurn.Roll
				)
		end

		-- Big near pages drift past the camera and turn as they go.
		for _, page in nearPages do
			local span = 30
			local travel = (elapsed * page.speed + page.offset) % span
			local x = -8 - travel
			local y = page.baseY + math.sin(elapsed * 0.5 + page.offset) * 0.5
			local sway = if page.offset == 0 then 1 else -1
			local flip = Ease.inOutSine(
				Ease.wave(elapsed, pageTurn.Period + (if page.offset == 0 then 0 else 0.6), page.offset * 0.13)
			)
			local settle = Ease.inOutSine(Ease.wave(elapsed, 5.8, page.offset * 0.21))
			page.part.CFrame = at(x, y, page.baseZ)
				* CFrame.Angles(
					sway * (0.35 + (flip - 0.5) * pageTurn.Tilt * 1.4),
					sway * (0.25 + (settle - 0.5) * pageTurn.Roll),
					sway * (0.2 + (flip - 0.5) * pageTurn.Roll * 1.2)
				)
		end

		-- Slow drift camera with handheld breathing and the ghost shake.
		if camera then
			-- Round 34: the sideways breath drops from 0.10 to 0.025 studs and the
			-- sideways sway below from 0.12 to 0.03, so the left arc clearance
			-- changes by less than 4 px across the loop at 1280x901.
			local breath = Vector3.new(
				math.sin(elapsed * 0.47) * 0.025,
				math.sin(elapsed * 0.63 + 1) * 0.07,
				math.sin(elapsed * 0.39 + 2) * 0.08
			)
			local kick = Vector3.new(math.noise(elapsed * 6.5, 0.3) * 0.24, math.noise(elapsed * 6.5, 7.1) * 0.2, 0)
				* shake
			-- Crane path: four eased keys on a 56 second loop, with a very slow push
			-- in under the hand-held breath and the ghost shake. The camera drifts
			-- along the hall wall and eases back, keeping the record board in frame
			-- the whole cycle (round 22). No two segments move at one speed.
			local arc = elapsed * 0.05
			local pushIn = 1 + 0.015 * Ease.inOutSine(Ease.wave(elapsed, 56, 0))
			local loopSeconds = 56
			local segment = (elapsed % loopSeconds) / loopSeconds * 4
			local keyIndex = math.floor(segment) + 1
			local segT = Ease.inOutSine(segment - math.floor(segment))
			local keyA = CAMERA_KEYS[(keyIndex - 1) % 4 + 1]
			local keyB = CAMERA_KEYS[keyIndex % 4 + 1]
			local posRel = keyA.pos:Lerp(keyB.pos, segT)
			local lookRel = keyA.look:Lerp(keyB.look, segT)
			local pos = Vector3.new(
				SITE.X + posRel.X / pushIn + math.sin(arc) * 0.03,
				posRel.Y / pushIn + math.sin(arc * 0.7 + 0.6) * 0.25,
				SITE.Z + posRel.Z * pushIn + math.cos(arc) * 0.02
			) + breath + kick
			local lookAt = Vector3.new(SITE.X + lookRel.X, lookRel.Y, SITE.Z + lookRel.Z)
				+ Vector3.new(
					math.noise(elapsed * 5.1, 2) * 0.35 * shake,
					math.noise(elapsed * 5.1, 8.4) * 0.3 * shake,
					0
				)
			lookAt = Vector3.new(pos.X + CAMERA_YAW * (lookAt.Z - pos.Z), lookAt.Y, lookAt.Z)

			-- The reveal: start behind the gold window gate and push through it into the
			-- platform. A low camera path, 42 to 55 degrees of view, ease out cubic.
			local introT = math.clamp(elapsed / 2.6, 0, 1)
			local introEase = Ease.outCubic(introT)
			local introStart = Vector3.new(SITE.X - 62, 8.2, 9.5)
			local introLook = Vector3.new(SITE.X - 42, 8.4, 8.5)
			local camPos = introStart:Lerp(pos, introEase)
			local camLook = introLook:Lerp(lookAt, introEase)
			-- Round 33: on the compact phone frame the hub camera turns a touch
			-- left, so the top-left sky band opens to the wider constellation and
			-- the crane leg leaves it. Desktop framing is untouched.
			local viewport = camera.ViewportSize
			local compactPhone = viewport.Y < 520 and viewport.X > viewport.Y * 1.2
			if compactPhone then
				camLook += Vector3.new(-PHONE_HUB_YAW, 0, 0)
			end
			-- Round 34: the compact phone shows its own GUI arc, so the shared
			-- world arc is hidden there and shown again on desktop.
			if phoneArcHidden ~= compactPhone then
				phoneArcHidden = compactPhone
				for _, piece in skyArcParts do
					piece.LocalTransparencyModifier = if compactPhone then 1 else 0
				end
				for _, beam in skyArcBeams do
					beam.Enabled = not compactPhone
				end
			end
			local rollCam = math.rad(math.sin(elapsed * 0.33) * 0.18 + shake * math.noise(elapsed * 7.7, 4.4) * 0.55)
				* (0.35 + 0.65 * introEase)
			camera.CFrame = CFrame.lookAt(camPos, camLook) * CFrame.Angles(0, 0, rollCam)
			-- Round 34: the 0.4 degree FOV breathe is off: it changed the arc scale by
			-- about 4 px at 1280x901 and pushed the loop start and end clearance apart.
			camera.FieldOfView = 42 + 13 * introEase
			rainRig.CFrame = CFrame.new(camPos + Vector3.new(0, 6, 0))
		end
	end

	-- PBR maps: fetch the baked SurfaceAppearances now and retry a failed map
	-- set, so Platform, StationWall, KioskShutter and the train shell load the
	-- same on every session and the maps are in hand before the trial teardown.
	task.spawn(function()
		local retried = MenuTextures.ensureLoaded(folder)
		if retried > 0 and folder.Parent ~= nil then
			warn(`[MenuTextures] retried {retried} baked PBR map set(s) on the menu`)
		end
	end)

	local scene: MenuScene
	scene = {
		stats = stats,
		start = function()
			if started then
				return
			end
			started = true
			camera = workspace.CurrentCamera
			if camera then
				oldCameraType = camera.CameraType
				oldFov = camera.FieldOfView
				oldCframe = camera.CFrame
				camera.CameraType = Enum.CameraType.Scriptable
				camera.FieldOfView = 42
				camera.CFrame = CFrame.lookAt(Vector3.new(SITE.X - 62, 8.2, 9.5), Vector3.new(SITE.X - 42, 8.4, 8.5))
				cameraCaptured = true
				-- Push through the gold window gate: the same window hit the cutscene uses.
				AudioDirector.play("CUT_SFX_Gold_Window_Open")
			end
			connection = RunService.RenderStepped:Connect(update)
		end,
		destroy = function()
			if connection then
				connection:Disconnect()
				connection = nil
			end
			if cameraCaptured and camera then
				camera.CameraType = oldCameraType
				camera.FieldOfView = oldFov
				camera.CFrame = oldCframe
			end
			sky:Destroy()
			atmosphere:Destroy()
			correction:Destroy()
			bloom:Destroy()
			for prop, value in lightingBackup do
				lightingAny[prop] = value
			end
			pcall(function()
				lightingAny.LightingStyle = oldStyle
				lightingAny.PrioritizeLightingQuality = oldPriority
			end)
			if clouds and oldClouds then
				pcall(function()
					clouds.Cover = oldClouds.Cover
					clouds.Density = oldClouds.Density
					clouds.Color = oldClouds.Color
				end)
			end
			pcall(function()
				workspaceAny.GlobalWind = oldWind
			end)
			folder:Destroy()
			started = false
		end,
	}
	return scene
end

MenuScene.new = new

return MenuScene
