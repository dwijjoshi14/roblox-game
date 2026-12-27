--!strict
--[[
	MenuScene.luau
	The live 3D scene behind the main menu. Client only. Its own site, far from the
	cutscene set, so the two never touch.

	Rebuilt in the cinematic language of docs/design/cinematic-art-direction.md.
	The set is built by MenuTrain (train), MenuStation (platform, clock tower) and
	MenuBackdrop (city layers, sky, fog, rain, ghost train, pages). This module grades the light,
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
local MenuData = require(Shared:WaitForChild("MenuData"))
local MenuStation = require(script.Parent:WaitForChild("MenuStation"))
local MenuBackdrop = require(script.Parent:WaitForChild("MenuBackdrop"))
local Kit = require(script.Parent:WaitForChild("MenuKit"))

local SITE = Kit.SITE
local FOG_COLOR = Kit.FOG_COLOR
local at = Kit.at

export type SceneStats = {
	parts: number,
	lights: number,
	emitters: number,
	beams: number,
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
	parts = 360,
	lights = 8,
	emitters = 7,
	beams = 14,
}

local function new(): MenuScene
	local lowTier = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local textures = MenuData.Menu.Textures

	local folder = Instance.new("Folder")
	folder.Name = "MeridianMenuSet"
	folder.Parent = workspace

	local station = MenuStation.build(folder, lowTier, textures)
	local backdrop = MenuBackdrop.build(folder, station.set, lowTier, textures)
	local trainModel = station.trainModel
	local trainPivot = station.trainPivot
	local lamps = station.lamps
	local dialCentre = station.dialCentre
	local hourHand = station.hourHand
	local minuteHand = station.minuteHand
	local secondHand = station.secondHand
	local fogSheets = backdrop.fogSheets
	local rainRig = backdrop.rainRig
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
	Lighting.Ambient = Color3.fromRGB(8, 12, 22)
	Lighting.OutdoorAmbient = Color3.fromRGB(24, 38, 64)
	Lighting.Brightness = 2
	Lighting.ClockTime = 21.1
	Lighting.EnvironmentDiffuseScale = 0.6
	Lighting.EnvironmentSpecularScale = 1.0
	Lighting.ExposureCompensation = -0.2

	local sky = Instance.new("Sky")
	sky.Name = "MenuSky"
	sky.StarCount = 3000
	sky.CelestialBodiesShown = true
	sky.SunAngularSize = 0
	sky.MoonAngularSize = 0
	sky.Parent = Lighting
	local atmosphere = Instance.new("Atmosphere")
	atmosphere.Name = "MenuAtmosphere"
	atmosphere.Density = 0.36
	atmosphere.Offset = 0.35
	atmosphere.Color = Color3.fromHex("#16223C")
	atmosphere.Decay = Color3.fromHex("#3A2E66")
	atmosphere.Haze = 2.4
	atmosphere.Glare = 0.15
	atmosphere.StartDistance = 120
	atmosphere.Parent = Lighting
	local correction = Instance.new("ColorCorrectionEffect")
	correction.Name = "MenuGrade"
	correction.Saturation = -0.08
	correction.Contrast = 0.18
	correction.Brightness = -0.02
	correction.TintColor = Color3.fromHex("#D6E2FF")
	correction.Parent = Lighting
	local bloom = Instance.new("BloomEffect")
	bloom.Name = "MenuBloom"
	bloom.Intensity = 0.55
	bloom.Size = 18
	bloom.Threshold = 0.95
	bloom.Parent = Lighting

	-- Shallow focus: the train stays sharp, the far skyline and the near pages soften.
	-- Skipped on touch only devices where the engine drops depth of field anyway.
	local dof: DepthOfFieldEffect? = nil
	if not lowTier then
		local effect = Instance.new("DepthOfFieldEffect")
		effect.Name = "MenuDof"
		effect.FarIntensity = 0.3
		effect.FocusDistance = 38
		effect.InFocusRadius = 1.4
		effect.NearIntensity = 0.12
		effect.Parent = Lighting
		dof = effect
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
	if not lowTier then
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
	local lastSnap = 0
	local snapUntil = -1
	local started = false

	local function placeHand(hand: Part, length: number, angleDegrees: number, zOffset: number)
		local radians = math.rad(angleDegrees)
		hand.CFrame = CFrame.new(dialCentre + Vector3.new(0, 0, zOffset))
			* CFrame.Angles(0, 0, radians)
			* CFrame.new(0, length / 2, 0)
	end

	local function update(deltaTime: number)
		local dt = math.min(0.1, deltaTime)
		elapsed += dt

		-- Ghost echo train: 16 s loop with its own cyan glow and a soft shake.
		local cycle = elapsed % 16
		local ghostX: number? = nil
		local ghostAlpha = 0
		if cycle < 4.2 then
			ghostX = -170 + cycle * 36
			ghostAlpha = cycle / 1.4
		elseif cycle < 5.9 then
			ghostX = -18.8 + (cycle - 4.2) * 24
			ghostAlpha = 1
		elseif cycle < 10.2 then
			ghostX = 22 + (cycle - 5.9) * 58
			ghostAlpha = math.max(0, 1 - (cycle - 5.9) / 4.3)
		end
		local alpha = math.clamp(ghostAlpha, 0, 1)
		if ghostX then
			ghost:PivotTo(at(ghostX, 0, 0))
			ghostBody.Transparency = 0.35 + (1 - alpha) * 0.65
			for _, child in ghost:GetChildren() do
				if child:IsA("BasePart") and child ~= ghostBody then
					child.Transparency = 0.2 + (1 - alpha) * 0.75
				end
			end
			ghostLight.Brightness = alpha * 4.2
			ghostHighlight.FillTransparency = 1 - alpha * 0.22
			ghostHighlight.OutlineTransparency = 1 - alpha * 0.45
		else
			ghost:PivotTo(at(-400, 0, 0))
			ghostLight.Brightness = 0
			ghostHighlight.FillTransparency = 1
			ghostHighlight.OutlineTransparency = 1
		end
		-- A soft jolt when the ghost reaches its stop, and a low rumble while it passes.
		local jolt = 0
		if cycle < 9 then
			jolt = math.max(0, 1 - math.abs(cycle - 4.2) / 1.3)
		end
		local shake = math.clamp(math.max(alpha * 0.5, jolt * 0.85), 0, 1)

		-- Train idle: slow sideways tilt, small settle bob, a dip when the ghost passes.
		local roll = math.rad(math.sin(elapsed * 0.55) * 0.38 + shake * 0.3)
		local bob = math.sin(elapsed * 1.15) * 0.03 - shake * 0.05
		trainModel:PivotTo(trainPivot * CFrame.new(0, bob, 0) * CFrame.Angles(0, 0, roll))

		-- Tower clock: hands run backwards, then snap forward for one frame every 5.5 s.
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
		placeHand(minuteHand, 2.3, minuteAngle, 0.23)
		placeHand(hourHand, 1.55, hourAngle, 0.16)
		placeHand(secondHand, 2.75, secondAngle, 0.27)

		-- Hanging lamps flicker: a fast shimmer plus a rare brownout dip.
		for index, lamp in lamps do
			local ripple = 0.88 + 0.12 * math.sin(elapsed * 23 + index * 2.1)
			local dip = math.max(0, math.sin(elapsed * 1.1 + index * 1.7)) ^ 28
			lamp.light.Brightness = 1.6 * ripple * (1 - 0.7 * dip)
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

		-- Page shards drift.
		for _, shard in shards do
			local x = shard.base.X + math.sin(elapsed * shard.speed + shard.phase) * shard.amplitude
			local y = shard.base.Y + math.cos(elapsed * shard.speed * 0.7 + shard.phase) * 0.9
			local z = shard.base.Z + math.sin(elapsed * shard.speed * 0.5 + shard.phase) * 0.8
			shard.part.CFrame = at(x, y, z)
				* CFrame.Angles(elapsed * 0.4 + shard.phase, elapsed * 0.3 + shard.phase, elapsed * 0.2)
		end

		-- Big near pages drift past the camera.
		for _, page in nearPages do
			local span = 30
			local travel = (elapsed * page.speed + page.offset) % span
			local x = -8 - travel
			local y = page.baseY + math.sin(elapsed * 0.5 + page.offset) * 0.5
			local sway = if page.offset == 0 then 1 else -1
			page.part.CFrame = at(x, y, page.baseZ)
				* CFrame.Angles(
					sway * (0.35 + math.sin(elapsed * 0.6 + page.offset) * 0.25),
					sway * (0.25 + elapsed * 0.12),
					sway * 0.2
				)
		end

		-- Slow drift camera with handheld breathing and the ghost shake.
		if camera then
			local breath = Vector3.new(
				math.sin(elapsed * 0.47) * 0.1,
				math.sin(elapsed * 0.63 + 1) * 0.07,
				math.sin(elapsed * 0.39 + 2) * 0.08
			)
			local kick = Vector3.new(math.noise(elapsed * 6.5, 0.3) * 0.24, math.noise(elapsed * 6.5, 7.1) * 0.2, 0)
				* shake
			local pos = Vector3.new(
				SITE.X - 30 + math.sin(elapsed * 0.11) * 2.2,
				9.2 + math.sin(elapsed * 0.17) * 0.5,
				14.5 + math.cos(elapsed * 0.09) * 1.2
			) + breath + kick
			local lookAt = Vector3.new(SITE.X + 3, 8.2 + math.sin(elapsed * 0.13) * 0.4, -5)
				+ Vector3.new(
					math.noise(elapsed * 5.1, 2) * 0.35 * shake,
					math.noise(elapsed * 5.1, 8.4) * 0.3 * shake,
					0
				)
			local rollCam = math.rad(math.sin(elapsed * 0.33) * 0.18 + shake * math.noise(elapsed * 7.7, 4.4) * 0.55)
			camera.CFrame = CFrame.lookAt(pos, lookAt) * CFrame.Angles(0, 0, rollCam)
			camera.FieldOfView = 55 + math.sin(elapsed * 0.07) * 1.2
			rainRig.CFrame = CFrame.new(pos + Vector3.new(0, 6, 0))
		end
	end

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
				camera.FieldOfView = 55
				cameraCaptured = true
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
			if dof then
				dof:Destroy()
			end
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
