--!strict
--[[
	MenuScene.luau
	The live 3D scene behind the main menu. Client only. Its own site, far from the
	cutscene set, so the two never touch.

	The scene: the last train stopped at Marlow Street in rain, a clock tower behind it
	whose hands run backwards and snap forward for one frame, a ghost echo of the same
	train that arrives and leaves, page shards drifting past the camera, a slow drift
	camera, and the cold blue grade from docs/design/visual-upgrade-plan.md with gold as
	the only warm light.

	Phone budget: about 80 anchored parts, 3 lights (no shadows), 1 particle emitter,
	1 Atmosphere, 1 Sky, 1 ColorCorrection, 1 Bloom. One RenderStepped loop.

	Call start() to capture the camera and grade, destroy() to give both back.
--]]

local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local MenuData = require(Shared:WaitForChild("MenuData"))
local Palette = require(Shared:WaitForChild("Palette"))
local Theme = require(Shared:WaitForChild("Theme"))

local SITE = Vector3.new(-2000, 0, 0)

local CHARCOAL = Color3.fromHex("#1A2030")
local CHARCOAL_DARK = Color3.fromHex("#10141F")
local ASPHALT = Color3.fromHex("#0A0F1C")
local WATER = Color3.fromHex("#040810")
local TOWER = Color3.fromHex("#111A2E")
local WINDOW_WARM = Color3.fromHex("#FFD58A")
local COLD_LAMP = Color3.fromHex("#BFD8FF")
local GOLD = Palette.StarGold
local PAPER = Palette.Paper
local CYAN = Palette.CyanHolo
local RUST = Color3.fromHex("#7A4A2A")

export type MenuScene = {
	start: () -> (),
	destroy: () -> (),
}

local function makePart(
	parent: Instance,
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material?
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.Parent = parent
	return part
end

local function at(x: number, y: number, z: number): CFrame
	return CFrame.new(SITE.X + x, y, SITE.Z + z)
end

local function new(): MenuScene
	local folder = Instance.new("Folder")
	folder.Name = "MeridianMenuSet"
	folder.Parent = workspace

	local set = Instance.new("Model")
	set.Name = "Set"
	set.Parent = folder

	-- Ground, platform, water, far skyline.
	makePart(set, "Ground", Vector3.new(420, 1, 220), at(0, -0.5, -40), ASPHALT)
	makePart(set, "Platform", Vector3.new(64, 2, 9), at(4, -1, -5.5), Color3.fromHex("#0D1424"))
	makePart(set, "SafetyLine", Vector3.new(64, 0.06, 0.4), at(4, 0.03, -1.3), Color3.fromHex("#8A6A1E"))
	makePart(set, "Sheen", Vector3.new(64, 0.04, 2.2), at(4, 0.03, -6.2), Color3.fromHex("#1B2A4A"))
	makePart(set, "Water", Vector3.new(420, 0.4, 150), at(0, -0.7, -120), WATER)

	for index = 1, 8 do
		local height = 14 + ((index * 37) % 23)
		local width = 13 + ((index * 11) % 9)
		local x = -110 + index * 28
		makePart(set, "FarBlock", Vector3.new(width, height, width), at(x, height / 2, -170), CHARCOAL_DARK)
		makePart(
			set,
			"FarWindow",
			Vector3.new(width * 0.6, 0.7, 0.2),
			at(x, height * 0.62, -170 + width / 2 + 0.2),
			Color3.fromHex("#9FB8E8"),
			Enum.Material.Neon
		)
	end
	-- Fake wet reflections under the far windows.
	for index = 1, 4 do
		makePart(
			set,
			"Reflection",
			Vector3.new(1.2, 0.05, 10),
			at(-60 + index * 34, -0.45, -40),
			Color3.fromHex("#24365E"),
			Enum.Material.Neon
		)
	end

	-- Canopy and posts on the platform.
	for _, x in { -20, -6, 8, 22 } do
		makePart(set, "Post", Vector3.new(0.6, 8, 0.6), at(x, 4, -9), CHARCOAL_DARK)
	end
	makePart(set, "Canopy", Vector3.new(46, 0.4, 7), at(2, 8.2, -8), CHARCOAL)

	-- Marlow Street sign with one SurfaceGui.
	local sign = makePart(set, "Sign", Vector3.new(8, 2.2, 0.25), at(-10, 6.2, -8.4), CHARCOAL_DARK)
	local signGui = Instance.new("SurfaceGui")
	signGui.Face = Enum.NormalId.Front
	signGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	signGui.PixelsPerStud = 40
	signGui.Parent = sign
	local signLabel = Instance.new("TextLabel")
	signLabel.BackgroundTransparency = 1
	signLabel.Size = UDim2.fromScale(1, 0.62)
	signLabel.Text = "MARLOW STREET"
	signLabel.FontFace = Theme.Font.Holo
	signLabel.TextColor3 = PAPER
	signLabel.TextScaled = true
	signLabel.Parent = signGui
	local clockLabel = Instance.new("TextLabel")
	clockLabel.BackgroundTransparency = 1
	clockLabel.Position = UDim2.fromScale(0, 0.64)
	clockLabel.Size = UDim2.fromScale(1, 0.3)
	clockLabel.Text = "21:07"
	clockLabel.FontFace = Theme.Font.Mono
	clockLabel.TextColor3 = GOLD
	clockLabel.TextScaled = true
	clockLabel.Parent = signGui

	-- The stopped train, two cars, camera side is +Z.
	for car = 1, 2 do
		local cx = if car == 1 then -13.5 else 13.5
		makePart(set, "CarBody", Vector3.new(25.6, 4.2, 3.4), at(cx, 2.7, 0), CHARCOAL)
		makePart(set, "CarRoof", Vector3.new(25.8, 0.4, 3.6), at(cx, 4.9, 0), CHARCOAL_DARK)
		makePart(set, "Stripes", Vector3.new(25.8, 0.35, 3.5), at(cx, 2.2, 0), RUST)
		for window = 1, 4 do
			local wx = cx - 9 + (window - 1) * 6
			makePart(set, "CarWindow", Vector3.new(3.6, 1.3, 0.08), at(wx, 3.4, 1.74), WINDOW_WARM, Enum.Material.Neon)
		end
	end
	local headlight =
		makePart(set, "Headlight", Vector3.new(0.5, 0.8, 1.2), at(-26.8, 2.0, 0), WINDOW_WARM, Enum.Material.Neon)
	local headlightSpot = Instance.new("SpotLight")
	headlightSpot.Face = Enum.NormalId.Left
	headlightSpot.Angle = 55
	headlightSpot.Range = 70
	headlightSpot.Brightness = 5
	headlightSpot.Color = WINDOW_WARM
	headlightSpot.Shadows = false
	headlightSpot.Parent = headlight

	-- Cold platform lamp.
	local lampPost = makePart(set, "LampPost", Vector3.new(0.4, 7, 0.4), at(14, 3.5, -8), CHARCOAL_DARK)
	makePart(set, "LampHead", Vector3.new(1.4, 0.3, 0.6), at(14, 7, -7.5), COLD_LAMP, Enum.Material.Neon)
	local lampLight = Instance.new("PointLight")
	lampLight.Color = COLD_LAMP
	lampLight.Brightness = 2.2
	lampLight.Range = 22
	lampLight.Shadows = false
	lampLight.Parent = lampPost

	-- Clock tower with its face and hands.
	local towerX = -14
	local towerZ = -18
	makePart(set, "TowerBase", Vector3.new(6, 24, 6), at(towerX, 12, towerZ), TOWER)
	makePart(set, "TowerUpper", Vector3.new(4.6, 6, 4.6), at(towerX, 27, towerZ), TOWER)
	makePart(set, "TowerCap", Vector3.new(5.4, 1.1, 5.4), at(towerX, 30.6, towerZ), CHARCOAL_DARK)
	local faceCenter = Vector3.new(SITE.X + towerX, 28, SITE.Z + towerZ + 2.35)
	local face = makePart(
		set,
		"ClockFace",
		Vector3.new(0.4, 7, 7),
		CFrame.new(faceCenter) * CFrame.Angles(0, math.rad(90), 0),
		Color3.fromHex("#E8E2D2")
	)
	local faceLight = Instance.new("PointLight")
	faceLight.Color = GOLD
	faceLight.Brightness = 1.6
	faceLight.Range = 18
	faceLight.Shadows = false
	faceLight.Parent = face
	-- Far tower lights stay off gold: the clock face is the one warm landmark.
	local hourHand = makePart(
		set,
		"HourHand",
		Vector3.new(0.34, 2.0, 0.12),
		CFrame.new(faceCenter + Vector3.new(0, 0, 0.35)),
		CHARCOAL_DARK
	)
	local minuteHand = makePart(
		set,
		"MinuteHand",
		Vector3.new(0.26, 3.0, 0.12),
		CFrame.new(faceCenter + Vector3.new(0, 0, 0.45)),
		CHARCOAL_DARK
	)

	-- Ghost echo train: arrives, pauses, leaves, fades.
	local ghost = Instance.new("Model")
	ghost.Name = "GhostTrain"
	ghost.Parent = set
	local ghostBody = makePart(ghost, "GhostBody", Vector3.new(52, 4.2, 3.4), at(0, 2.7, 0), CYAN)
	ghostBody.Transparency = 0.82
	for window = 1, 6 do
		local wx = -22 + (window - 1) * 8.8
		local ghostWindow =
			makePart(ghost, "GhostWindow", Vector3.new(3.6, 1.3, 0.1), at(wx, 3.4, 1.74), CYAN, Enum.Material.Neon)
		ghostWindow.Transparency = 0.45
	end
	ghost.PrimaryPart = ghostBody
	ghost:PivotTo(at(-400, 0, 0))

	-- Page shards drifting past the camera.
	type Shard = { part: Part, base: Vector3, phase: number, speed: number, amplitude: number }
	local shards: { Shard } = {}
	for index = 1, 12 do
		local base = Vector3.new(-24 + ((index * 7) % 34), 2.5 + ((index * 5) % 11), 2 + ((index * 3) % 12))
		local part = makePart(
			set,
			"PageShard",
			Vector3.new(1.3, 0.03, 0.95),
			at(base.X, base.Y, base.Z),
			PAPER,
			Enum.Material.Neon
		)
		part.Transparency = 0.25
		table.insert(shards, {
			part = part,
			base = base,
			phase = index * 1.7,
			speed = 0.35 + (index % 4) * 0.12,
			amplitude = 1.2 + (index % 3) * 0.8,
		})
	end

	-- Rain rig that follows the camera.
	local rainRig = makePart(set, "RainRig", Vector3.new(1, 1, 1), at(0, 12, 10), PAPER, Enum.Material.SmoothPlastic)
	rainRig.Transparency = 1
	local rainAttachment = Instance.new("Attachment")
	rainAttachment.Position = Vector3.new(0, 0, 0)
	rainAttachment.Parent = rainRig
	local rain = Instance.new("ParticleEmitter")
	rain.Name = "Rain"
	rain.EmissionDirection = Enum.NormalId.Bottom
	rain.Rate = 45
	rain.Lifetime = NumberRange.new(0.35, 0.6)
	rain.Speed = NumberRange.new(34, 44)
	rain.SpreadAngle = Vector2.new(4, 4)
	rain.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.09),
		NumberSequenceKeypoint.new(1, 0.05),
	})
	rain.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(1, 0.9),
	})
	rain.Color = ColorSequence.new(COLD_LAMP)
	rain.LightInfluence = 0
	rain.Parent = rainAttachment

	-- Lighting grade: cold deep blues, gold as the only warm light.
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

	-- Nebula, constellations, system lines and near pages, same motifs as the loading
	-- screen and the cutscene art direction (docs/design/cinematic-art-direction.md).
	local dressing = Instance.new("Model")
	dressing.Name = "SkyDressing"
	dressing.Parent = folder

	local nebulaSpecs = {
		{ pos = Vector3.new(160, 132, -330), size = 340, color = Color3.fromHex("#3A2A6E") },
		{ pos = Vector3.new(300, 92, -260), size = 260, color = Color3.fromHex("#1F3A8A") },
	}
	for _, spec in nebulaSpecs do
		local ball = makePart(
			dressing,
			"NebulaGlow",
			Vector3.new(spec.size, spec.size, spec.size),
			at(spec.pos.X, spec.pos.Y, spec.pos.Z),
			spec.color,
			Enum.Material.Neon
		)
		ball.Shape = Enum.PartType.Ball
		ball.Transparency = 0.15
	end

	local starColor = Color3.fromHex("#BFD8FF")
	local function addSkyStar(x: number, y: number, z: number, size: number): Attachment
		local star =
			makePart(dressing, "SkyStar", Vector3.new(size, size, size), at(x, y, z), starColor, Enum.Material.Neon)
		star.Shape = Enum.PartType.Ball
		local attachment = Instance.new("Attachment")
		attachment.Parent = star
		return attachment
	end
	local function addLink(a: Attachment, b: Attachment)
		local beam = Instance.new("Beam")
		beam.Name = "ConstellationLink"
		beam.Attachment0 = a
		beam.Attachment1 = b
		beam.Width0 = 0.8
		beam.Width1 = 0.8
		beam.LightEmission = 1
		beam.LightInfluence = 0
		beam.FaceCamera = true
		beam.Color = ColorSequence.new(GOLD)
		beam.Transparency = NumberSequence.new(0.25)
		beam.Parent = dressing
	end

	-- Two constellations: seven stars and five stars, eleven gold links, one drawing
	-- inward link in the first group.
	local groupA: { Attachment } = {}
	for index = 0, 6 do
		table.insert(groupA, addSkyStar(50 + index * 42, 118 + math.sin(index * 1.1) * 20, -300 - (index % 2) * 20, 5))
	end
	local groupB: { Attachment } = {}
	for index = 0, 4 do
		table.insert(groupB, addSkyStar(120 + index * 46, 66 + math.cos(index * 1.3) * 14, -280, 4.5))
	end
	for index = 1, #groupA - 1 do
		addLink(groupA[index], groupA[index + 1])
	end
	addLink(groupA[4], groupA[7])
	for index = 1, #groupB - 1 do
		addLink(groupB[index], groupB[index + 1])
	end

	-- Gold bracketed system lines in world space.
	local lineSpots = {
		{ pos = Vector3.new(100, 168, -300), line = MenuData.Menu.SystemLines[1] },
		{ pos = Vector3.new(258, 146, -300), line = MenuData.Menu.SystemLines[2] },
		{ pos = Vector3.new(330, 78, -290), line = MenuData.Menu.SystemLines[3] },
	}
	for _, spot in lineSpots do
		local anchor =
			makePart(dressing, "SystemAnchor", Vector3.new(1, 1, 1), at(spot.pos.X, spot.pos.Y, spot.pos.Z), GOLD)
		anchor.Transparency = 1
		local billboard = Instance.new("BillboardGui")
		billboard.Name = "SystemLine"
		billboard.Size = UDim2.fromOffset(280, 26)
		billboard.AlwaysOnTop = true
		billboard.LightInfluence = 0
		billboard.MaxDistance = 1400
		billboard.Adornee = anchor
		billboard.Parent = anchor
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.Text = `[ {spot.line} ]`
		label.FontFace = Theme.Font.Mono
		label.TextColor3 = GOLD
		label.TextTransparency = 0.08
		label.TextScaled = true
		label.Parent = billboard
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = 18
		limit.MinTextSize = 8
		limit.Parent = label
	end

	-- Two big pages that drift past the camera, close to the lens.
	type NearPage = { part: Part, baseY: number, baseZ: number, size: number, speed: number, offset: number }
	local nearPages: { NearPage } = {}
	local nearSpecs = {
		{ baseY = 7.5, baseZ = 10.5, size = 3.4, speed = 0.85, offset = 0 },
		{ baseY = 11.2, baseZ = 11.5, size = 2.5, speed = 0.6, offset = 11 },
	}
	for _, spec in nearSpecs do
		local page = makePart(
			dressing,
			"NearPage",
			Vector3.new(spec.size, 0.05, spec.size * 0.72),
			at(-20, spec.baseY, spec.baseZ),
			PAPER,
			Enum.Material.SmoothPlastic
		)
		page.Transparency = 0.15
		table.insert(nearPages, {
			part = page,
			baseY = spec.baseY,
			baseZ = spec.baseZ,
			size = spec.size,
			speed = spec.speed,
			offset = spec.offset,
		})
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
		hand.CFrame = CFrame.new(faceCenter + Vector3.new(0, 0, zOffset))
			* CFrame.Angles(0, 0, radians)
			* CFrame.new(0, length / 2, 0)
	end

	local function update(deltaTime: number)
		local dt = math.min(0.1, deltaTime)
		elapsed += dt

		-- Clock hands run backwards, then snap forward for one frame every 5.5 s.
		local minuteAngle = -(elapsed * 30) % 360
		local hourAngle = -(elapsed * 2.5) % 360
		local snapIndex = math.floor(elapsed / 5.5)
		if snapIndex ~= lastSnap then
			lastSnap = snapIndex
			snapUntil = elapsed + 0.02
		end
		if elapsed < snapUntil then
			minuteAngle = (minuteAngle + 16) % 360
			hourAngle = (hourAngle + 5) % 360
		end
		placeHand(minuteHand, 3.0, minuteAngle, 0.45)
		placeHand(hourHand, 2.0, hourAngle, 0.35)

		-- Ghost echo train: 16 s loop.
		local cycle = elapsed % 16
		local ghostX: number? = nil
		local ghostAlpha = 0
		if cycle < 4 then
			ghostX = -170 + cycle * 36
			ghostAlpha = cycle / 1.2
		elseif cycle < 5.6 then
			ghostX = -26
			ghostAlpha = 1
		elseif cycle < 9.6 then
			ghostX = -26 + (cycle - 5.6) * 62
			ghostAlpha = math.max(0, 1 - (cycle - 5.6) / 4)
		end
		if ghostX then
			ghost:PivotTo(at(ghostX, 0, 0))
			local alpha = math.clamp(ghostAlpha, 0, 1)
			ghostBody.Transparency = 0.35 + (1 - alpha) * 0.65
			for _, child in ghost:GetChildren() do
				if child:IsA("BasePart") and child ~= ghostBody then
					child.Transparency = 0.2 + (1 - alpha) * 0.75
				end
			end
		else
			ghost:PivotTo(at(-400, 0, 0))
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
			local sway = (if page.offset == 0 then 1 else -1)
			page.part.CFrame = at(x, y, page.baseZ)
				* CFrame.Angles(
					sway * (0.35 + math.sin(elapsed * 0.6 + page.offset) * 0.25),
					sway * (0.25 + elapsed * 0.12),
					sway * 0.2
				)
		end

		-- Slow drift camera.
		if camera then
			local pos = Vector3.new(
				SITE.X - 30 + math.sin(elapsed * 0.11) * 2.2,
				9.2 + math.sin(elapsed * 0.17) * 0.5,
				14.5 + math.cos(elapsed * 0.09) * 1.2
			)
			local lookAt = Vector3.new(SITE.X + 3, 8.2 + math.sin(elapsed * 0.13) * 0.4, -5)
			camera.CFrame = CFrame.lookAt(pos, lookAt)
			camera.FieldOfView = 55 + math.sin(elapsed * 0.07) * 1.2
			rainRig.CFrame = CFrame.new(pos + Vector3.new(0, 6, 0))
		end
	end

	local scene: MenuScene
	scene = {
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
			for prop, value in lightingBackup do
				lightingAny[prop] = value
			end
			pcall(function()
				lightingAny.LightingStyle = oldStyle
				lightingAny.PrioritizeLightingQuality = oldPriority
			end)
			folder:Destroy()
			started = false
		end,
	}
	return scene
end

return { new = new }
