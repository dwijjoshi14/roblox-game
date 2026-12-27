--!strict
--[[
	CutsceneScene.luau
	The set for the opening cutscene. Everything is built in code from Parts,
	Lights, Particles and UI so it runs on any device with no uploaded assets.
	Optional Blender meshes (Toll, phone) are used when their ids are filled in
	CutsceneData.AssetIds.

	The set lives far from game space at CutsceneData.Site and is client-local.
	The player's own avatar is cloned into the hero seat, seated with the normal
	Humanoid sit pose, then frozen. The real character is hidden locally and
	restored by CutsceneService when the cutscene ends.

	Public API:
		scene = CutsceneScene.new(player)
		scene:build()            create the set and lighting
		scene:seatAvatar()       clone and seat the player's avatar (yields a bit)
		scene:onShot(id)         shot started
		scene:onCue(id)          timeline cue
		scene:update(dt, time)   per frame animation
		scene:focusOffset()      offset of the real phone from the spec phone
		scene:destroy()          remove everything and restore lighting
--]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local AirRule = require(Shared:WaitForChild("AirRule"))
local DeviceTier = require(Shared:WaitForChild("DeviceTier"))
local CutsceneData = require(Shared:WaitForChild("CutsceneData"))
local Palette = require(Shared:WaitForChild("Palette"))
local Theme = require(Shared:WaitForChild("Theme"))

local CutsceneSet = require(script.Parent:WaitForChild("CutsceneSet"))
local CutsceneCarriage = require(script.Parent:WaitForChild("CutsceneCarriage"))
local CutsceneRig = require(script.Parent:WaitForChild("CutsceneRig"))
local CutsceneBake = require(script.Parent:WaitForChild("CutsceneBake"))
local MaterialLibrary = require(Shared:WaitForChild("MaterialLibrary"))

local newPart = CutsceneSet.newPart
local lc = CutsceneSet.lc
local world = CutsceneSet.world
local lerp = CutsceneSet.lerp

local PLACE = CutsceneData.Place
local TUNING = CutsceneData.Tuning
local GRADE = CutsceneData.Grade

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

-- ---------------------------------------------------------------- helpers

-- Toll faces the player's seat, a little down toward the camera side.
local function tollCFrame(yOffset: number): CFrame
	local pos = world(PLACE.Toll.x, PLACE.Toll.y + yOffset, PLACE.Toll.z)
	local aim = world(PLACE.HeroSeat.x + 1.0, PLACE.HeroSeat.y + 4.4, PLACE.HeroSeat.z - 2.4)
	return CFrame.lookAt(pos, aim) * CFrame.Angles(0, math.pi, 0)
end

-- ---------------------------------------------------------------- scene

local Scene = {}
Scene.__index = Scene

export type CutsceneScene = typeof(setmetatable({} :: any, Scene))

function Scene.new(player: Player)
	local self: any = setmetatable({
		player = player,
		root = nil :: any,
		avatar = nil :: any,
		realParts = {} :: { BasePart },
		lit = {} :: { [string]: any },
		restore = {} :: { [string]: any },
		districts = {} :: { { Part } },
		tunnelStreaks = {} :: { { part: Part, base: Vector3, offset: number, speed: number } },
		tunnelWalls = {} :: { Part },
		watchers = {} :: { { part: Part, wave: number, blinkAt: number?, base: number, born: number, shown: boolean } },
		phone = nil :: any,
		phoneBase = nil :: any,
		phoneGui = nil :: any,
		phoneLight = nil :: any,
		toll = nil :: any,
		tollParts = {} :: { BasePart },
		tollLight = nil :: any,
		tollSpark = nil :: any,
		goldLight = nil :: any,
		goldHalo = nil :: any,
		goldSeam = nil :: any,
		warmLight = nil :: any,
		coldLight = nil :: any,
		headLight = nil :: any,
		rain = nil :: any,
		rainSplash = nil :: any,
		weatherRig = nil :: any,
		trainParts = {} :: { { part: Part, origin: CFrame } },
		lightRows = {} :: { { part: Part, on: boolean } },
		rearDoors = {} :: { { part: Part, openZ: number, closedZ: number } },
		seal = nil :: any,
		atmosphere = nil :: any,
		colorCorrection = nil :: any,
		bloom = nil :: any,
		dof = nil :: any,
		sky = nil :: any,
		headPos = world(PLACE.HeroHead.x, PLACE.HeroHead.y, PLACE.HeroHead.z),
		phonePos = world(PLACE.Phone.x, PLACE.Phone.y, PLACE.Phone.z),
		time = 0,
		tunnelOffset = 0,
		tunnelSpeed = 0,
		tunnelOn = false,
		tollVisible = false,
		tollShownAt = 0,
		tollTipAt = nil :: number?,
		lastHook = "",
		heroSeat = nil :: any,
		stage = nil :: any,
		-- v3 outside world
		streetLamps = {} :: { { bulb: Part, light: PointLight?, on: boolean, litColor: Color3, brightness: number } },
		crackGroups = {} :: { { parts: { Part }, shownAt: number } },
		streetEmbers = {} :: { Part },
		streetFire = nil :: any,
		streetSmoke = nil :: any,
		streetFireLight = nil :: any,
		bridgeLights = {} :: { { light: PointLight, brightness: number } },
		stationLights = {} :: { PointLight },
		giant = nil :: any,
		giantHead = nil :: any,
		giantEyes = {} :: { { part: Part, size: number, delay: number } },
		giantBase = nil :: any,
		giantDrop = 0,
		giantDropNow = 0,
		giantRiseAt = -1,
		giantTurnAt = -1,
		giantYaw = 0,
		giantEyesAt = -1,
		fin = nil :: any,
		finWake = {} :: { Part },
		finPos = Vector3.new(20, 0, 46),
		finDropNow = 0,
		finRiseAt = -1,
		waterGlints = {} :: { { part: Part, index: number } },
		glintsAt = -1,
		shooters = {} :: { { part: Part, tail: Part, from: Vector3, dir: Vector3, at: number, dur: number } },
		waterPart = nil :: any,
		stillAt = -1,
		pageShards = {} :: { { part: Part, base: CFrame, index: number } },
		shardsAt = -1,
	}, Scene)
	return self
end

-- ---------------------------------------------------------------- lighting

function Scene:_saveLighting()
	local keys = {
		"Ambient",
		"OutdoorAmbient",
		"Brightness",
		"ClockTime",
		"FogEnd",
		"FogStart",
		"FogColor",
		"GlobalShadows",
		"EnvironmentDiffuseScale",
		"EnvironmentSpecularScale",
		"ExposureCompensation",
	}
	for _, key in keys do
		local ok, value = pcall(function()
			return (Lighting :: any)[key]
		end)
		if ok then
			self.restore[key] = value
		end
	end
end

-- Cold, wet, deep blue grade from the one air rule (shared/AirRule.luau).
-- Gold is the only warm light. Interior is the base mood; each shot sets its
-- own air below.
function Scene:_applyGlobals()
	-- Low end phones (touch only, no keyboard) get the lighter air. The check
	-- lives in DeviceTier, so the cutscene itself has no input hooks.
	self.lowTier = DeviceTier.isLowTier()
	local air = AirRule.resolve("Interior", self.lowTier)
	Lighting.Ambient = rgb(air.ambient)
	Lighting.OutdoorAmbient = rgb(air.outdoorAmbient)
	Lighting.Brightness = air.brightness
	Lighting.ClockTime = air.clockTime
	Lighting.GlobalShadows = true
	Lighting.FogEnd = air.fogEnd
	Lighting.FogStart = air.fogStart
	Lighting.FogColor = rgb(air.fogColor)
	Lighting.EnvironmentDiffuseScale = air.diffuse
	Lighting.EnvironmentSpecularScale = air.specular
	pcall(function()
		Lighting.ExposureCompensation = air.exposure
	end)
	-- Style and quality priority are place properties (default.project.json):
	-- a LocalScript write to LightingStyle is dropped in Play. Set them here too
	-- for servers and tools that do allow it. Roblox falls back to Soft on weak
	-- phones by itself.
	pcall(function()
		(Lighting :: any).PrioritizeLightingQuality = true
		if GRADE.LightingStyle == "Realistic" then
			(Lighting :: any).LightingStyle = Enum.LightingStyle.Realistic
		end
	end)
end

function Scene:_applyLighting()
	self:_saveLighting()
	self:_applyGlobals()
	local air = AirRule.resolve("Interior", self.lowTier)

	local sky = Instance.new("Sky")
	sky.Name = "CutsceneSky"
	sky.StarCount = 0
	sky.CelestialBodiesShown = false
	sky.Parent = Lighting
	self.sky = sky

	local atmosphere = Instance.new("Atmosphere")
	atmosphere.Name = "CutsceneAtmosphere"
	atmosphere.Density = air.density
	atmosphere.Offset = air.offset
	atmosphere.Color = rgb(air.airColor)
	atmosphere.Decay = rgb(air.decay)
	atmosphere.Glare = air.glare
	atmosphere.Haze = air.haze
	pcall(function()
		atmosphere.StartDistance = air.startDistance
	end)
	atmosphere.Parent = Lighting
	self.atmosphere = atmosphere

	-- Moving cloud layer over the harbour. Needs the Atmosphere to show.
	-- Desktop only: AirRule turns clouds off on touch only phones.
	local terrain = workspace:FindFirstChildOfClass("Terrain")
	if terrain then
		local clouds = terrain:FindFirstChildOfClass("Clouds")
		if not clouds then
			clouds = Instance.new("Clouds")
			clouds.Parent = terrain
			self.cloudsCreated = true
		end
		self.clouds = clouds
		self.cloudsRestore =
			{ Cover = clouds.Cover, Density = clouds.Density, Color = clouds.Color, Enabled = clouds.Enabled }
		if air.clouds then
			clouds.Cover = GRADE.Clouds.Cover
			clouds.Density = GRADE.Clouds.Density
			clouds.Color = rgb(GRADE.Clouds.Color)
			clouds.Enabled = true
		else
			clouds.Enabled = false
		end
	end

	local correction = Instance.new("ColorCorrectionEffect")
	correction.Name = "CutsceneGrade"
	correction.Brightness = 0
	correction.Contrast = air.contrast
	correction.Saturation = air.saturation
	correction.TintColor = rgb(air.tint)
	correction.Parent = Lighting
	self.colorCorrection = correction

	local bloom = Instance.new("BloomEffect")
	bloom.Name = "CutsceneBloom"
	bloom.Intensity = air.bloomIntensity
	bloom.Size = air.bloomSize
	bloom.Threshold = air.bloomThreshold
	bloom.Parent = Lighting
	self.bloom = bloom

	-- Soft focus is desktop only; touch only phones skip the effect entirely.
	if air.dof then
		local dof = Instance.new("DepthOfFieldEffect")
		dof.Name = "CutsceneDepth"
		dof.Enabled = false
		dof.FarIntensity = 0.2
		dof.FocusDistance = TUNING.DoFFocusDistance
		dof.InFocusRadius = TUNING.DoFInFocusRadius
		dof.NearIntensity = 0.15
		dof.Parent = Lighting
		self.dof = dof
	end
end

function Scene:_clearLighting()
	for _, key in self.restore do
		pcall(function()
			(Lighting :: any)[key] = self.restore[key]
		end)
	end
	for _, effect in { self.sky, self.atmosphere, self.colorCorrection, self.bloom, self.dof } do
		if effect and effect.Parent then
			effect:Destroy()
		end
	end
	local clouds = self.clouds
	if clouds then
		if self.cloudsCreated then
			clouds:Destroy()
		elseif self.cloudsRestore then
			local restore = self.cloudsRestore
			pcall(function()
				clouds.Cover = restore.Cover
				clouds.Density = restore.Density
				clouds.Color = restore.Color
				clouds.Enabled = restore.Enabled
			end)
		end
		self.clouds = nil
	end
end

-- One Atmosphere object, two moods, set per shot. Density and haze default to
-- the base grade; the City shot passes its own lighter values.
function Scene:_setAir(offset: number, startDistance: number, density: number?, haze: number?)
	if self.atmosphere then
		self.atmosphere.Offset = offset
		self.atmosphere.Density = density or GRADE.Atmosphere.Density
		self.atmosphere.Haze = haze or GRADE.Atmosphere.Haze
		pcall(function()
			self.atmosphere.StartDistance = startDistance
		end)
	end
end

-- ---------------------------------------------------------------- set pieces

-- A district is a group of emissive parts that go dark together.
function Scene:_addDistrictPart(district: number, part: Part)
	local group = self.districts[district]
	if not group then
		group = {}
		self.districts[district] = group
	end
	table.insert(group, part)
	part:SetAttribute("LitColor", part.Color)
	part:SetAttribute("LitMaterial", part.Material.Name)
end

-- Train exterior: 3 cars, lit windows, headlight. Moves in during "Arrival".

-- Carriage interior: the main stage for most of the cutscene.

-- Watcher lights: small lights in the black sky that do not twinkle like stars.

-- Tunnel walls and passing light streaks for the tunnel shot.

-- Rain that follows the camera.

-- Conductor Toll: small figure on the luggage rack, gold cap, gold eyes.

-- ---------------------------------------------------------------- avatar and phone

function Scene:_makeFallbackAvatar(): Model
	local model = Instance.new("Model")
	model.Name = "CutsceneAvatarFallback"
	local torso = newPart(
		"Torso",
		Vector3.new(2, 2, 1),
		lc(PLACE.HeroSeat.x, 43.3, PLACE.HeroSeat.z),
		Color3.fromRGB(92, 100, 120),
		{ parent = model }
	)
	local head = newPart(
		"Head",
		Vector3.new(1.2, 1.2, 1.2),
		lc(PLACE.HeroSeat.x, 45.2, PLACE.HeroSeat.z),
		Color3.fromRGB(230, 210, 186),
		{ parent = model, shape = Enum.PartType.Ball }
	)
	model.PrimaryPart = torso
	self.fallbackHead = head
	return model
end

function Scene:_hideRealCharacter(character: Model)
	for _, item in character:GetDescendants() do
		if item:IsA("BasePart") then
			item.LocalTransparencyModifier = 1
			table.insert(self.realParts, item)
		end
	end
end

function Scene:_restoreRealCharacter()
	for _, part in self.realParts do
		if part.Parent then
			part.LocalTransparencyModifier = 0
		end
	end
	table.clear(self.realParts)
end

local function seatPose(avatar: Model, headPos: Vector3)
	-- Raise the right arm (R15) so the phone sits in the hand. First pass numbers;
	-- tune on the PC playtest if the elbow looks wrong. R6 keeps the default sit pose.
	local shoulder = avatar:FindFirstChild("RightShoulder", true)
	if shoulder and shoulder:IsA("Motor6D") then
		local isR15 = avatar:FindFirstChild("UpperTorso", true) ~= nil
		if isR15 then
			shoulder.Transform = CFrame.Angles(math.rad(68), 0, math.rad(8))
		end
	end
	local elbow = avatar:FindFirstChild("RightElbow", true)
	if elbow and elbow:IsA("Motor6D") then
		elbow.Transform = CFrame.Angles(0, 0, math.rad(-38))
	end
	local _ = headPos
end

function Scene:seatAvatar()
	if self.avatar then
		return
	end
	local player = self.player
	local character = player.Character
	if not character then
		task.wait(0.2)
		character = player.Character
	end
	if character then
		self:_hideRealCharacter(character)
	end

	-- Build a clean copy of the player's avatar. Character:Clone() skips body parts on
	-- current Roblox builds, so use the avatar model built from the player's own avatar.
	local clone: Model? = nil
	local madeOk, made = pcall(function()
		return Players:CreateHumanoidModelFromUserIdAsync(player.UserId)
	end)
	if madeOk and made then
		clone = made :: Model
	elseif character then
		local wasArchivable = character.Archivable
		character.Archivable = true
		clone = character:Clone()
		character.Archivable = wasArchivable
	end
	if not clone or not clone:FindFirstChildOfClass("Humanoid") or not clone:FindFirstChild("HumanoidRootPart") then
		if clone then
			clone:Destroy()
		end
		self.avatar = self:_makeFallbackAvatar()
		self.avatar.Parent = self.root
		self.phonePos = world(PLACE.Phone.x, PLACE.Phone.y, PLACE.Phone.z)
		self:_buildPhone()
		return
	end
	clone.Name = "CutsceneAvatar"
	clone.Archivable = false
	-- Remove scripts so the clone cannot animate or react on its own.
	local scripts: { Instance } = {}
	for _, item in clone:GetDescendants() do
		if item:IsA("BaseScript") then
			table.insert(scripts, item)
		end
	end
	for _, item in scripts do
		item:Destroy()
	end
	-- Put the clone in the set, a little above the hero seat.
	local seat = self.heroSeat
	local seatPos = seat and seat.Position or Vector3.new(0, 0, 0)
	local seatCf = seat and seat.CFrame or CFrame.new(seatPos)
	local pivot = seatCf * CFrame.new(0, 2.4, 0) * CFrame.Angles(0, math.rad(-90), 0)
	clone:PivotTo(pivot)
	for _, item in clone:GetDescendants() do
		if item:IsA("BasePart") then
			item.CanCollide = false
			item.CastShadow = false
		end
	end
	clone.Parent = self.root
	self.avatar = clone

	local humanoid = clone:FindFirstChildOfClass("Humanoid")
	if humanoid and seat then
		pcall(function()
			seat:Sit(humanoid)
		end)
		task.wait(TUNING.SeatProbeWait)
		if not humanoid.Sit then
			pcall(function()
				humanoid.Sit = true
			end)
			task.wait(TUNING.SeatProbeWait)
		end
	end

	-- Any body sits at the same head height, so the hero shot and the phone in
	-- front of the chest frame the same way for R15, scaled and R6 avatars.
	local headPart = clone:FindFirstChild("Head", true)
	if headPart and headPart:IsA("BasePart") then
		local lift = TUNING.SeatHeadY - headPart.Position.Y
		if math.abs(lift) > 0.02 then
			clone:PivotTo(clone:GetPivot() + Vector3.new(0, lift, 0))
		end
	end
	if humanoid then
		-- No name tag floating over the cinematic avatar.
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.NameDisplayDistance = 0
		humanoid.HealthDisplayDistance = 0
	end

	-- Freeze the pose so the body cannot drift during the cameras.
	for _, item in clone:GetDescendants() do
		if item:IsA("BasePart") then
			item.Anchored = true
		end
	end

	local head = clone:FindFirstChild("Head", true)
	if head and head:IsA("BasePart") then
		self.headPos = head.Position
	else
		local ok, size = pcall(function()
			return clone:GetExtentsSize()
		end)
		self.headPos = pivot.Position + Vector3.new(0, (if ok then size.Y * 0.38 else 2.0), 0)
	end
	seatPose(clone, self.headPos)

	-- Phone in front of the chest, screen toward the face. Works for any avatar height.
	self.phonePos = self.headPos + Vector3.new(1.5, -1.15, -0.12)
	self:_buildPhone()
end

-- Hide the interior, the avatar and the phone until the camera dives in.
function Scene:closeStage()
	if not self.stage then
		self.stage = Instance.new("Folder")
		self.stage.Name = "CutsceneStage"
	end
	if self.interior then
		self.interior.Parent = self.stage
	end
	if self.avatar then
		self.avatar.Parent = self.stage
	end
	if self.phoneModel then
		self.phoneModel.Parent = self.stage
	end
	self.stage.Parent = nil
end

function Scene:_buildPhone()
	local model = Instance.new("Model")
	model.Name = "Phone"
	model.Parent = self.root
	self.phoneModel = model

	local phonePos = self.phonePos
	-- Screen toward the end of the Hero shot, so the phone reads square on.
	local phoneFace = Vector3.new(-0.57, 0.69, -0.41)
	for _, shot in CutsceneData.Shots do
		if shot.id == "Hero" then
			local endPos = CutsceneData.bezier(shot.pos, 1)
			local endCam = world(endPos[1], endPos[2], endPos[3])
			if (endCam - phonePos).Magnitude > 0.5 then
				phoneFace = endCam - phonePos
			end
		end
	end
	local phone = newPart(
		"PhoneBody",
		Vector3.new(1.25, 0.78, 0.09),
		CFrame.lookAt(phonePos, phonePos + phoneFace),
		Color3.fromRGB(14, 16, 22),
		{ material = Enum.Material.SmoothPlastic, parent = model, reflectance = 0.12 }
	)
	phone.Name = "PhoneBody"
	self.phone = phone
	self.phoneBase = phone.CFrame

	local gui = Instance.new("SurfaceGui")
	gui.Name = "PhoneScreen"
	gui.Face = Enum.NormalId.Front
	gui.CanvasSize = Vector2.new(480, 300)
	gui.LightInfluence = 0
	gui.Parent = phone
	self.phoneGui = gui

	local texts = CutsceneData.Texts.Phone
	local background = Instance.new("Frame")
	background.Name = "Screen"
	background.Size = UDim2.fromScale(1, 1)
	background.BackgroundColor3 = Color3.fromRGB(8, 10, 16)
	background.BorderSizePixel = 0
	background.Parent = gui

	local edge = Instance.new("Frame")
	edge.Name = "Edge"
	edge.Size = UDim2.fromScale(1, 1)
	edge.BackgroundTransparency = 1
	edge.Parent = background
	local stroke = Instance.new("UIStroke")
	stroke.Color = Palette.StarGold
	stroke.Thickness = 3
	stroke.Transparency = 0.35
	stroke.Parent = edge

	local header = Instance.new("TextLabel")
	header.Size = UDim2.new(1, -36, 0, 34)
	header.Position = UDim2.fromOffset(18, 14)
	header.BackgroundTransparency = 1
	header.FontFace = Theme.Font.Holo
	header.Text = texts.Header
	header.TextColor3 = Palette.StarGold
	header.TextSize = 26
	header.TextXAlignment = Enum.TextXAlignment.Left
	header.Parent = background

	local chapter = Instance.new("TextLabel")
	chapter.Size = UDim2.new(1, -36, 0, 24)
	chapter.Position = UDim2.fromOffset(18, 48)
	chapter.BackgroundTransparency = 1
	chapter.FontFace = Theme.Font.Mono
	chapter.Text = texts.Chapter
	chapter.TextColor3 = Color3.fromRGB(150, 166, 190)
	chapter.TextSize = 18
	chapter.TextXAlignment = Enum.TextXAlignment.Left
	chapter.Parent = background

	local rule = Instance.new("Frame")
	rule.Size = UDim2.new(1, -36, 0, 2)
	rule.Position = UDim2.fromOffset(18, 82)
	rule.BackgroundColor3 = Color3.fromRGB(48, 58, 78)
	rule.BorderSizePixel = 0
	rule.Parent = background

	local lines = texts.Lines
	local y = 96
	for index, line in lines do
		local label = Instance.new("TextLabel")
		label.Size = UDim2.new(1, -36, 0, 34)
		label.Position = UDim2.fromOffset(18, y)
		label.BackgroundTransparency = 1
		label.FontFace = Theme.Font.Body
		label.Text = line
		local last = index >= #lines - 1
		label.TextColor3 = if last then Color3.fromRGB(245, 241, 232) else Color3.fromRGB(176, 188, 208)
		label.TextSize = TUNING.PhoneTextSize
		label.TextWrapped = true
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.Parent = background
		y += 36
	end

	local byline = Instance.new("TextLabel")
	byline.Size = UDim2.new(1, -36, 0, 20)
	byline.Position = UDim2.new(0, 18, 1, -30)
	byline.BackgroundTransparency = 1
	byline.FontFace = Theme.Font.Mono
	byline.Text = texts.Byline
	byline.TextColor3 = Color3.fromRGB(120, 132, 152)
	byline.TextSize = 17
	byline.TextXAlignment = Enum.TextXAlignment.Right
	byline.Parent = background

	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(190, 215, 255)
	glow.Brightness = 0.2
	glow.Range = 4
	glow.Shadows = false
	glow.Parent = phone
	self.phoneLight = glow
end

-- ---------------------------------------------------------------- build

function Scene:build()
	local buildStart = os.clock()
	local memoryStart = 0
	pcall(function()
		memoryStart = game:GetService("Stats"):GetTotalMemoryUsageMb()
	end)
	CutsceneBake.stats.meshes = 0
	CutsceneBake.stats.seconds = 0
	local root = Instance.new("Folder")
	root.Name = "CutsceneSet"
	root.Parent = workspace
	self.root = root

	self:_applyLighting()
	CutsceneSet.buildWater(self)
	CutsceneSet.buildViaduct(self)
	CutsceneSet.buildCity(self)
	CutsceneSet.buildStation(self)
	CutsceneSet.buildStreet(self)
	CutsceneSet.buildHarbourBridge(self)
	CutsceneSet.buildGiant(self)
	CutsceneSet.buildNightSea(self)
	CutsceneSet.buildTrainExterior(self)
	CutsceneCarriage.buildInterior(self)
	CutsceneCarriage.buildWatchers(self)
	CutsceneCarriage.buildTunnel(self)
	CutsceneCarriage.buildRain(self)
	CutsceneCarriage.buildToll(self)
	CutsceneRig.build(self)
	-- v9: the uploaded texture library on the cutscene set (non-menu parts).
	MaterialLibrary.paintTree(root)
	local memoryEnd = 0
	pcall(function()
		memoryEnd = game:GetService("Stats"):GetTotalMemoryUsageMb()
	end)
	warn(
		`[BakeDiag] cutscene set built: parts={self:_countParts()} lights={self:_countLights()} buildSeconds={string.format(
			"%.2f",
			os.clock() - buildStart
		)} bakeMeshes={CutsceneBake.stats.meshes} bakeSeconds={string.format("%.2f", CutsceneBake.stats.seconds)} memoryStartMb={string.format(
			"%.1f",
			memoryStart
		)} memoryEndMb={string.format("%.1f", memoryEnd)}`
	)
end

-- ---------------------------------------------------------------- cues

function Scene:_setRowOff(index: number)
	local row = self.lightRows[index]
	if not row or not row.on then
		return
	end
	row.on = false
	row.part.Transparency = 0.86
	row.part.Color = Color3.fromRGB(150, 170, 200)
	local warm = self.warmLight
	local cold = self.coldLight
	if warm then
		warm.Brightness = math.max(0, warm.Brightness - 0.55)
	end
	if cold then
		-- The car shifts from warm to cold as the rows die.
		cold.Brightness = math.min(2.4, cold.Brightness + 0.25)
	end
end

function Scene:_allLightsOut()
	for index = 1, #self.lightRows do
		self:_setRowOff(index)
	end
	if self.warmLight then
		self.warmLight.Brightness = 0
	end
	if self.coldLight then
		self.coldLight.Brightness = 0
	end
end

function Scene:_districtOff(district: number)
	local group = self.districts[district]
	if not group then
		return
	end
	for _, part in group do
		part.Material = Enum.Material.SmoothPlastic
		part.Color = Color3.fromRGB(20, 24, 34)
		part.Transparency = 0.25
	end
end

function Scene:_watcherWave(wave: number)
	for _, watcher in self.watchers do
		if watcher.wave == wave and not watcher.shown then
			watcher.shown = true
			watcher.bornAt = self.time
			watcher.part.Transparency = 0.08
			watcher.part.Size = Vector3.new(watcher.base * 0.2, watcher.base * 0.2, watcher.base * 0.2)
		end
	end
end

function Scene:_tollShow()
	if not self.toll then
		return
	end
	self.tollShownAt = self.time
	self.tollVisible = true
	local target = tollCFrame(0)
	self.toll:PivotTo(target)
	self.toll:ScaleTo(0.01)
	pcall(function()
		self.toll:ScaleTo(1)
	end)
	for _, part in self.tollParts do
		part.Transparency = 0
	end
	if self.tollLight then
		self.tollLight.Brightness = 0.25
	end
	if self.tollSpark then
		self.tollSpark:Emit(18)
	end
end

function Scene:_tollHide()
	self.tollVisible = false
	for _, part in self.tollParts do
		part.Transparency = 1
	end
	if self.tollLight then
		self.tollLight.Brightness = 0
	end
	if self.tollSpark then
		self.tollSpark:Emit(22)
	end
end

-- Soft far edge only, for the wide exterior shots. Phone safe (0.2 or less).
function Scene:_setWideDoF(on: boolean)
	local dof = self.dof
	if not dof then
		return
	end
	if on then
		dof.Enabled = true
		dof.FocusDistance = TUNING.DoFWideFocus
		dof.InFocusRadius = TUNING.DoFWideRadius
		dof.FarIntensity = TUNING.DoFWideFar
		dof.NearIntensity = 0
	else
		dof.Enabled = false
	end
end

function Scene:_lampOut(index: number)
	local lamp = self.streetLamps[index]
	if not lamp or not lamp.on then
		return
	end
	lamp.on = false
	lamp.bulb.Transparency = if index == 1 then 0.8 else 0.6
	lamp.bulb.Color = Color3.fromRGB(110, 132, 164)
	if lamp.light then
		lamp.light.Brightness = 0
	end
end

-- Tunnel walls carry soot_stone Decals (MaterialLibrary.visibleFaces). A decal
-- stays drawn when its part is transparent, so the decals hide and show with
-- the wall; otherwise brick shows through every harbour window.
function Scene:_setTunnelWalls(visible: boolean)
	for _, wall in self.tunnelWalls do
		wall.Transparency = if visible then 0 else 1
		for _, child in wall:GetChildren() do
			if child:IsA("Decal") or child:IsA("Texture") then
				child.Transparency = if visible then 0 else 1
			end
		end
	end
end

function Scene:onShot(id: string)
	-- [GiantDiag] temporary: report the giant per shot and before/after the rise.
	if id == "Giant" or id == "HarbourDark" then
		self:_giantDiag(id)
		if id == "Giant" then
			task.delay(2.8, function()
				self:_giantDiag("Giant+2.8")
			end)
			task.delay(4.4, function()
				self:_giantDiag("Giant+4.4")
			end)
		end
	end
	warn(`[Open] parts at {id}: {self:_countParts()} lights: {self:_countLights()}`)
	CutsceneRig.apply(self, id)
	-- Tunnel dressing only exists inside the Tunnel shot (its own cue turns it
	-- on at 0 s). Reset it here so a pose or a skipped cue can never leave dark
	-- walls across the harbour view.
	self:_setTunnelWalls(false)
	for _, streak in self.tunnelStreaks do
		streak.part.Transparency = 1
	end
	self.tunnelOn = false
	if
		id == "Title"
		or id == "City"
		or id == "Arrival"
		or id == "Dive"
		or id == "StreetsOut"
		or id == "Giant"
		or id == "WatcherRows"
	then
		if id == "City" and GRADE.CityAir then
			self:_setAir(
				GRADE.AtmosphereOffset.City,
				GRADE.StartDistance.City,
				GRADE.CityAir.Density,
				GRADE.CityAir.Haze
			)
		else
			self:_setAir(GRADE.AtmosphereOffset.City, GRADE.StartDistance.City)
		end
	elseif id == "Tunnel" and GRADE.TunnelAir then
		self:_setAir(
			GRADE.AtmosphereOffset.Tunnel,
			GRADE.StartDistance.Tunnel,
			GRADE.TunnelAir.Density,
			GRADE.TunnelAir.Haze
		)
	elseif
		id == "WindowIn"
		or id == "Hero"
		or id == "StopPA"
		or id == "Panel"
		or id == "WindowOpens"
		or id == "Toll"
		or id == "Release"
	then
		self:_setAir(GRADE.AtmosphereOffset.Interior, GRADE.StartDistance.Interior)
	elseif id == "HarbourDark" or id == "StillWater" then
		self:_setAir(GRADE.AtmosphereOffset.Harbour, GRADE.StartDistance.Harbour)
	end
	self.giantShown = id == "Giant" or id == "WatcherRows" or id == "StillWater" or id == "HarbourDark"
	-- v10: HarbourDark looks out at the standing giant silhouette. Hold it up for
	-- that shot only; StreetsOut drops it again and the Giant shot raises it with
	-- its own GiantRise cue.
	if id == "HarbourDark" then
		self.giantRiseAt = 0
	elseif id == "StreetsOut" or id == "Giant" then
		self.giantRiseAt = -1
	end
	-- Sky band behind the far skyline belongs to the wide harbour shots only.
	if self.citySky then
		local skyOn = id == "City"
		for _, part in self.citySky do
			part.Transparency = if skyOn then part:GetAttribute("BaseAlpha") :: number else 1
		end
		for _, beam in self.citySkyBeams or {} do
			beam.Enabled = skyOn
		end
	end
	-- Exterior train windows glow amber only while the train is seen arriving or
	-- dived over. Inside the carriage and from the harbour they fade out so the
	-- panes never wash the lens.
	local panesLit = id == "Arrival" or id == "Title" or id == "City"
	-- The baked carriage shell lives on the same spot as the interior set, so
	-- it only shows from outside the train.
	if self.trainCarriageMesh then
		self.trainCarriageMesh.Transparency = if id == "Arrival" or id == "Dive" or id == "City" then 0 else 1
	end
	for _, entry in self.trainParts do
		if entry.part.Name == "CarWindow" then
			if id == "Title" then
				-- v9: the window is real glass over a lit carriage interior (the
				-- TitleGlow, TitleSeat and TitleGrime parts), not a flat amber slab.
				entry.part.Material = Enum.Material.Glass
				entry.part.Color = Color3.fromRGB(214, 208, 196)
				entry.part.Transparency = 0.62
			else
				entry.part.Material = Enum.Material.Neon
				entry.part.Color = Color3.fromRGB(168, 126, 82)
				-- The City shot sees the whole train at once, so its panes sit a little
				-- dimmer than the platform close-ups.
				entry.part.Transparency = if panesLit then (if id == "City" then 0.5 else 0.3) else 1
			end
		end
	end
	if self.titlePanes then
		local titleOn = id == "Title"
		for _, part in self.titlePanes do
			local base = part:GetAttribute("BaseAlpha") :: number
			part.Transparency = if titleOn then base else 1
		end
	end
	-- Still water shot only: slate blue surface, dressing on, and a lifted
	-- ambient so the fin and the surface read against the sky. Every other shot
	-- keeps the base grade, the dark water and the dressing hidden.
	local stillOn = id == "StillWater"
	if self.stillFx then
		for _, entry in self.stillFx do
			entry.part.Transparency = if stillOn then entry.transparency else 1
		end
	end
	if self.waterPart then
		if stillOn then
			self.waterPart.Reflectance = 0.5
			self.waterPart.Color = Color3.fromRGB(58, 82, 118)
		else
			self.waterPart.Reflectance = 0.8
			self.waterPart.Color = Color3.fromRGB(4, 8, 16)
		end
	end
	if stillOn then
		Lighting.Ambient = Color3.fromRGB(56, 78, 112)
		Lighting.OutdoorAmbient = Color3.fromRGB(58, 86, 128)
		Lighting.Brightness = GRADE.Brightness + 0.5
	else
		Lighting.Ambient = rgb(GRADE.Ambient)
		Lighting.OutdoorAmbient = rgb(GRADE.OutdoorAmbient)
		Lighting.Brightness = GRADE.Brightness
	end
	-- City only: the first look at the outside world gets a lifted ambient, a
	-- shorter fog and more exposure so the skyline reads. Every other shot keeps
	-- the base grade values restored here.
	local cityAir = GRADE.CityAir
	local tunnelAir = GRADE.TunnelAir
	if id == "City" and cityAir then
		Lighting.FogStart = cityAir.FogStart
		Lighting.FogEnd = cityAir.FogEnd
		pcall(function()
			Lighting.ExposureCompensation = cityAir.Exposure
		end)
	elseif id == "Tunnel" and tunnelAir then
		Lighting.FogStart = tunnelAir.FogStart
		Lighting.FogEnd = tunnelAir.FogEnd
		pcall(function()
			Lighting.ExposureCompensation = tunnelAir.Exposure
		end)
	elseif id == "HarbourDark" or id == "StillWater" then
		Lighting.FogStart = AirRule.Spaces.Harbour.fogStart
		Lighting.FogEnd = AirRule.Spaces.Harbour.fogEnd
		pcall(function()
			Lighting.ExposureCompensation = GRADE.ExposureCompensation
		end)
	else
		Lighting.FogStart = AirRule.Spaces.Interior.fogStart
		Lighting.FogEnd = AirRule.Spaces.Interior.fogEnd
		pcall(function()
			Lighting.ExposureCompensation = GRADE.ExposureCompensation
		end)
	end
	-- v3 exterior beats: rain, deep focus, harbour bridge lamps.
	if id == "StreetsOut" or id == "Giant" or id == "WatcherRows" then
		if self.rain then
			self.rain.Enabled = true
			self.rain.Rate = 150
		end
		if self.rainSplash then
			self.rainSplash.Enabled = true
		end
		self:_setWideDoF(true)
		for _, lamp in self.bridgeLights do
			lamp.light.Brightness = lamp.brightness
		end
		if id == "StreetsOut" then
			-- Turn the street lamps on for the first time in this shot.
			for _, lamp in self.streetLamps do
				if lamp.on and lamp.light then
					lamp.light.Brightness = lamp.brightness
				end
			end
		end
		-- Interior fill and platform lamps are off for the whole exterior act.
		for _, light in self.stationLights do
			light.Enabled = false
		end
		if self.phoneLight then
			self.phoneLight.Brightness = 0
		end
		if self.coldLight then
			self.coldLight.Brightness = 0
		end
	elseif id == "StillWater" then
		if self.coldLight then
			self.coldLight.Brightness = 0.5
		end
		-- Inside at the harbour window: no rain, the fires outside are out.
		if self.rain then
			self.rain.Enabled = false
		end
		if self.rainSplash then
			self.rainSplash.Enabled = false
		end
		self:_setWideDoF(false)
		if self.streetFire then
			self.streetFire.Enabled = false
		end
		if self.streetSmoke then
			self.streetSmoke.Enabled = false
		end
		if self.streetFireLight then
			self.streetFireLight.Brightness = 0
		end
		for _, ember in self.streetEmbers do
			ember.Transparency = 1
		end
	elseif id == "Panel" then
		self:_setWideDoF(false)
		if self.colorCorrection then
			self.colorCorrection.Brightness = -0.14
		end
	elseif id == "WindowOpens" then
		if self.colorCorrection then
			self.colorCorrection.Brightness = 0
		end
	end
	if id == "Dive" then
		-- The camera is about to come through the window: show the interior.
		if self.stage and self.root then
			self.stage.Parent = self.root
		end
	elseif id == "Arrival" then
		if self.rain then
			self.rain.Enabled = true
		end
		if self.rainSplash then
			self.rainSplash.Enabled = true
		end
	elseif id == "WindowIn" then
		-- Interior: rain is gone, the phone glow takes over.
		if self.rain then
			self.rain.Enabled = false
		end
		if self.rainSplash then
			self.rainSplash.Enabled = false
		end
	elseif id == "HarbourDark" then
		-- Looking through the window at light rain over the water.
		if self.rain then
			self.rain.Enabled = true
			self.rain.Rate = 40
		end
		self:_setTunnelWalls(false)
		self.tunnelOn = false
	elseif id == "StopPA" then
		if self.rain then
			self.rain.Enabled = false
		end
		-- Back inside: the platform lamps and the phone glow return.
		for _, light in self.stationLights do
			light.Enabled = true
		end
		if self.phoneLight then
			self.phoneLight.Brightness = 0.35
		end
	end
end

function Scene:onCue(id: string)
	if id == "CityDrift" or id == "DiveGlassNear" or id == "InteriorArrive" then
		-- Shot hooks with no scene change yet. Kept so the cue table stays complete.
		self.lastHook = id
	elseif id == "TrainArrive" then
		if self.rain then
			self.rain.Enabled = true
		end
		if self.rainSplash then
			self.rainSplash.Enabled = true
		end
	elseif id == "GlassCross" then
		if self.dof then
			self.dof.Enabled = true
		end
		-- The camera is inside now: drop the exterior shell so the carriage windows
		-- show the real city, the tunnel walls and the watcher sky without its glow.
		if self.trainModel then
			self.trainModel.Parent = nil
		end
	elseif id == "PhoneFocus" then
		if self.dof then
			self.dof.Enabled = true
			self.dof.FocusDistance = TUNING.DoFFocusDistance
			self.dof.InFocusRadius = TUNING.DoFInFocusRadius
			self.dof.FarIntensity = 0.28
		end
	elseif id == "PhoneGlow" then
		if self.phoneLight then
			self.phoneLight.Brightness = 0.35
		end
	elseif id == "TunnelStart" then
		if self.dof then
			self.dof.Enabled = false
		end
		self.tunnelOn = true
		self.tunnelSpeed = 1
		self:_setTunnelWalls(true)
		for _, streak in self.tunnelStreaks do
			streak.part.Transparency = 0.15
		end
	elseif id == "LightRowOut1" then
		self:_setRowOff(1)
	elseif id == "LightRowOut2" then
		self:_setRowOff(2)
	elseif id == "LightRowOut3" then
		self:_setRowOff(3)
	elseif id == "LightRowOut4" then
		self:_setRowOff(4)
	elseif id == "LightRowOut5" then
		self:_setRowOff(5)
		if self.warmLight then
			self.warmLight.Brightness = 0
		end
		if self.coldLight then
			self.coldLight.Brightness = 0.3
		end
	elseif id == "Blackout" then
		self:_allLightsOut()
		for _, streak in self.tunnelStreaks do
			streak.part.Transparency = 1
		end
	elseif id == "BlackoutLift" then
		if self.coldLight then
			self.coldLight.Brightness = 0.35
		end
	elseif id == "DistrictOff1" then
		self:_districtOff(1)
	elseif id == "DistrictOff2" then
		self:_districtOff(2)
	elseif id == "DistrictOff3" then
		self:_districtOff(3)
	elseif id == "DistrictOff4" then
		self:_districtOff(4)
		if self.headLight then
			self.headLight.Enabled = false
		end
	elseif id == "WatchersRise1" then
		self:_watcherWave(1)
	elseif id == "WatchersRise2" then
		self:_watcherWave(2)
	elseif id == "WatchersRise3" then
		self:_watcherWave(3)
	elseif id == "TrainSlow" then
		self.tunnelOn = false
	elseif id == "TrainStop" then
		self.tunnelSpeed = 0
	elseif id == "DoorSeal" then
		for _, door in self.rearDoors do
			door.part.CFrame = lc(-14.25, 43.5, door.closedZ)
		end
	elseif id == "PAChime" then
		if self.seal then
			self.seal.Transparency = 0.05
		end
	elseif id == "PAGone" then
		if self.seal then
			self.seal.Transparency = 0.6
		end
	elseif id == "SeamGlow" or id == "PanelSeam" then
		if self.goldLight then
			self.goldLight.Brightness = 0.8
		end
		if self.goldHalo then
			self.goldHalo.Transparency = 0.6
		end
		if self.goldSeam then
			self.goldSeam.Transparency = 0.55
		end
	elseif id == "WindowOpen" then
		if self.goldLight then
			self.goldLight.Brightness = 1.2
		end
		if self.goldHalo then
			self.goldHalo.Transparency = 0.35
		end
		if self.goldSeam then
			self.goldSeam.Transparency = 0.3
		end
		if self.bloom then
			-- Softer than the old 1.15: the new grade sits lower, a full bloom
			-- blows out the gold seam and Toll's eyes.
			self.bloom.Intensity = 0.7
		end
	elseif id == "WindowSettle" then
		if self.goldHalo then
			self.goldHalo.Transparency = 0.75
		end
		if self.goldSeam then
			self.goldSeam.Transparency = 0.75
		end
		if self.goldLight then
			self.goldLight.Brightness = 0.8
		end
	elseif id == "TollAppear" then
		self:_tollShow()
	elseif id == "TollTip" then
		-- Small bow toward the player, played out in update.
		self.tollTipAt = self.time
	elseif id == "StreetIn" then
		self.streetsAt = self.time
		self.lastHook = "open:" .. id
	elseif id == "GiantWake" then
		self.lastHook = "open:" .. id
	elseif id == "LampOut1" then
		self:_lampOut(6)
	elseif id == "LampOut2" then
		self:_lampOut(5)
	elseif id == "LampOut3" then
		self:_lampOut(4)
	elseif id == "LampOut4" then
		self:_lampOut(3)
	elseif id == "LampOut5" then
		self:_lampOut(2)
	elseif id == "LampOut6" then
		self:_lampOut(1)
	elseif id == "CrackPulse1" then
		self.crackGroups[1].shownAt = self.time
	elseif id == "CrackPulse2" then
		self.crackGroups[2].shownAt = self.time
	elseif id == "CrackPulse3" then
		self.crackGroups[3].shownAt = self.time
	elseif id == "StreetFires" then
		if self.streetFire then
			self.streetFire.Enabled = true
		end
		if self.streetSmoke then
			self.streetSmoke.Enabled = true
		end
		for _, ember in self.streetEmbers do
			ember.Transparency = 0.18
		end
		if self.streetFireLight then
			self.streetFireLight.Brightness = 2.4
		end
	elseif id == "GiantEyes" then
		self.giantEyesAt = self.time
	elseif id == "GiantFin" or id == "FinRise" then
		self.finRiseAt = self.time
	elseif id == "GiantRise" then
		self.giantRiseAt = self.time
	elseif id == "GiantTurn" then
		self.giantTurnAt = self.time
	elseif id == "StillWater" then
		self.stillAt = self.time
	elseif id == "ShardsDrift" then
		self.shardsAt = self.time
	elseif id == "GlintsOn" then
		self.glintsAt = self.time
	elseif id == "RowWave1" then
		self:_watcherWave(4)
	elseif id == "RowWave2" then
		self:_watcherWave(5)
	elseif id == "RowWave3" then
		self:_watcherWave(6)
	elseif id == "RowWave4" then
		self:_watcherWave(7)
	elseif id == "ShootStar1" then
		self.shooters[1].at = self.time
	elseif id == "ShootStar2" then
		self.shooters[2].at = self.time
	elseif id == "PanelIn" or id == "PanelHold" then
		self.lastHook = "panel:" .. id
	elseif id == "PanelTear" then
		if self.bloom then
			self.bloom.Intensity = 0.5
		end
	elseif id == "TollGone" then
		self:_tollHide()
	elseif id == "WindowClose" then
		if self.goldLight then
			self.goldLight.Brightness = 0
		end
		if self.goldHalo then
			self.goldHalo.Transparency = 1
		end
		if self.goldSeam then
			self.goldSeam.Transparency = 1
		end
		if self.bloom then
			self.bloom.Intensity = GRADE.Bloom.Intensity
		end
	end
end

-- ---------------------------------------------------------------- per frame

function Scene:_countParts(): number
	local count = 0
	if self.root then
		for _, item in self.root:GetDescendants() do
			if item:IsA("BasePart") then
				count += 1
			end
		end
	end
	return count
end

function Scene:_countLights(): number
	local count = 0
	if self.root then
		for _, item in self.root:GetDescendants() do
			if item:IsA("PointLight") or item:IsA("SpotLight") or item:IsA("SurfaceLight") then
				count += 1
			end
		end
	end
	return count
end

-- [GiantDiag] temporary: dump the giant state to the Player log.
function Scene:_giantDiag(tag: string)
	local giant = self.giant
	if not giant then
		warn(`[GiantDiag] {tag}: giant model is nil`)
		return
	end
	local parts = 0
	local meshes = 0
	local sample: { string } = {}
	for _, item in giant:GetDescendants() do
		if item:IsA("BasePart") then
			parts += 1
			if item:IsA("MeshPart") then
				meshes += 1
				local mesh = item :: MeshPart
				warn(
					`[GiantDiag] {tag} mesh {mesh.Name}: size={tostring(mesh.Size)} transparency={mesh.Transparency} meshId={mesh.MeshId}`
				)
			elseif #sample < 5 then
				table.insert(sample, `{item.Name}({item.ClassName} size={tostring(item.Size)} t={item.Transparency})`)
			end
		end
	end
	local okPivot, pivot = pcall(function()
		return giant:GetPivot()
	end)
	local okBox, boxSize = pcall(function()
		local _, size = giant:GetBoundingBox()
		return size
	end)
	local okPrimary, primary = pcall(function()
		return giant.PrimaryPart
	end)
	local headParts = 0
	if self.giantHead then
		for _, item in self.giantHead:GetDescendants() do
			if item:IsA("BasePart") then
				headParts += 1
			end
		end
	end
	warn(
		`[GiantDiag] {tag}: parts={parts} meshes={meshes} head parts={headParts} shown={tostring(self.giantShown)} riseAt={self.giantRiseAt} dropNow={self.giantDropNow} time={self.time} pivot={if okPivot
			then tostring((pivot :: CFrame).Position)
			else "ERR"} box={if okBox then tostring(boxSize) else "ERR"} primary={if okPrimary
			then tostring(primary)
			else "ERR"} sample={table.concat(sample, "; ")}`
	)
end

function Scene:update(dt: number, time: number, cameraPosition: Vector3?, cameraLook: Vector3?)
	self.time = time
	CutsceneRig.update(self)

	-- Rain follows the camera, a little ahead and above.
	local rig = self.weatherRig
	if rig then
		if cameraPosition and cameraLook then
			local ahead = cameraPosition + cameraLook * 10 + Vector3.new(0, 16, 0)
			rig.CFrame = CFrame.new(ahead)
		end
	end

	-- Train arrival: slide the exterior forward into the station.
	if self.trainModel then
		local shot, shotT = CutsceneData.shotAt(time)
		local offset = 0
		if shot and shot.id == "Arrival" then
			local progress = math.clamp(shotT / TUNING.TrainArriveSeconds, 0, 1)
			local eased = CutsceneData.ease(TUNING.TrainStopEase, progress)
			offset = -TUNING.TrainTravelStuds * (1 - eased)
		end
		if offset ~= self.trainOffset then
			self.trainOffset = offset
			local shift = CFrame.new(offset, 0, 0)
			for _, entry in self.trainParts do
				entry.part.CFrame = entry.origin * shift
			end
		end
	end

	-- Tunnel streaks scroll past the windows, then slow to a stop.
	if self.tunnelOn then
		self.tunnelOffset += dt * 95 * self.tunnelSpeed
		for _, streak in self.tunnelStreaks do
			local x = ((streak.base.X + self.tunnelOffset) % 170) - 90
			streak.part.CFrame = CFrame.new(world(x, streak.base.Y, streak.base.Z)) * CFrame.Angles(0, 0, math.rad(-35))
		end
	elseif self.tunnelSpeed > 0 then
		self.tunnelSpeed = math.max(0, self.tunnelSpeed - dt * 0.7)
		self.tunnelOffset += dt * 95 * self.tunnelSpeed
	end

	-- Watcher lights: pop in per wave, then hold still. A few blink once, like eyes.
	if self.watcherModel then
		for _, watcher in self.watchers do
			if watcher.shown then
				local age = self.time - watcher.bornAt
				local growth = math.clamp(age / 0.45, 0, 1)
				local scale = 0.2 + 0.8 * CutsceneData.ease("OutCubic", growth)
				local s = watcher.base * scale
				watcher.part.Size = Vector3.new(s, s, s)
				local hidden = false
				local blinkAt = watcher.blinkAt
				if blinkAt and age >= blinkAt then
					watcher.blinked = true
					local since = age - blinkAt
					-- Two short blackouts, like an eye closing and opening.
					if since < 0.14 or (since >= 0.32 and since < 0.44) then
						hidden = true
					end
				end
				watcher.part.Transparency = if hidden then 1 else lerp(0.08, 0.0, growth)
			end
		end
	end

	-- Giant: slides up out of the water, then one slow head turn. Eyes ignite first.
	-- It only exists on screen for its own three shots: parked far below the
	-- water otherwise so its wide arms never cross the harbour or city lens.
	local giant = self.giant
	if giant then
		local drop = self.giantDrop
		if self.giantRiseAt >= 0 then
			local k = CutsceneData.ease("InOutSine", math.clamp((self.time - self.giantRiseAt) / 2.4, 0, 1))
			drop = self.giantDrop * (1 - k)
		end
		if self.giantShown == false then
			drop -= 600
		end
		local yaw = 0
		if self.giantTurnAt >= 0 then
			yaw = math.rad(8) * CutsceneData.ease("InOutSine", math.clamp((self.time - self.giantTurnAt) / 1.6, 0, 1))
		end
		if math.abs(drop - self.giantDropNow) > 0.001 or yaw ~= self.giantYaw then
			self.giantDropNow = drop
			self.giantYaw = yaw
			giant:PivotTo(self.giantBase * CFrame.new(0, drop, 0))
			if self.giantHead then
				self.giantHead:PivotTo(giant:GetPivot() * CFrame.new(0, 100, 2) * CFrame.Angles(0, yaw, 0))
			end
		end
		if self.giantEyesAt >= 0 then
			local age = self.time - self.giantEyesAt
			for _, eye in self.giantEyes do
				local k = math.clamp((age - eye.delay) / 0.3, 0, 1)
				if k > 0 then
					eye.part.Transparency = 1 - k
				end
			end
		end
	end

	-- Shark fin rises with a wake ring, then the ring fades out over the still water.
	if self.fin and self.finRiseAt >= 0 then
		local k = CutsceneData.ease("OutCubic", math.clamp((self.time - self.finRiseAt) / 1.2, 0, 1))
		local drop = -9 * (1 - k)
		if math.abs(drop - self.finDropNow) > 0.001 then
			self.finDropNow = drop
			self.fin:PivotTo(CFrame.new(world(self.finPos.X, drop, self.finPos.Z)))
		end
		local rip = math.clamp((self.time - self.finRiseAt) / 2.0, 0, 1)
		for index, ring in self.finWake do
			ring.Transparency = lerp(0.82, 1, rip)
			local s = if index == 1 then 17 + rip * 16 else 9 + rip * 11
			ring.Size = Vector3.new(0.12, s, s)
		end
	end

	-- Crack seams: glow cyan for about half a second, then fade to dark.
	for _, group in self.crackGroups do
		if group.shownAt >= 0 then
			local age = self.time - group.shownAt
			local alpha = if age < 0.4 then 0.12 else lerp(0.12, 1, math.clamp((age - 0.4) / 0.55, 0, 1))
			for _, seam in group.parts do
				seam.Transparency = alpha
			end
		end
	end

	-- Still water: the watcher lights drop a second, shimmering row into the harbour.
	if self.glintsAt >= 0 then
		for _, glint in self.waterGlints do
			local k = math.clamp((self.time - self.glintsAt - glint.index * 0.05) / 0.5, 0, 1)
			glint.part.Transparency = lerp(1, 0.6, k)
			glint.part.Size = Vector3.new(
				1.3 + 0.45 * math.sin(self.time * 1.7 + glint.index),
				0.04,
				6.2 + 1.3 * math.sin(self.time * 2.3 + glint.index * 1.3)
			)
		end
	end

	-- Halo: a slight slow spin so the gradient disc stops reading as a flat plate.
	if self.haloModel and self.haloAt then
		local angle = self.time * 6
		if math.abs(angle - self.haloSpin) > 0.05 then
			self.haloSpin = angle
			self.haloModel:PivotTo(self.haloAt * CFrame.Angles(0, 0, math.rad(angle)))
		end
	end

	-- Still water: ripple stripes drift sideways with parallax, the mist bands
	-- slide along the surface and the lamp streaks shimmer a little.
	for _, ripple in self.stillRipples do
		ripple.part.Position = ripple.base
			+ Vector3.new(math.sin(self.time * ripple.speed + ripple.phase) * ripple.amp, 0, 0)
	end
	for _, band in self.stillMist do
		band.part.Position = band.base + Vector3.new(math.sin(self.time * 0.22 + band.phase) * 6, 0, 0)
	end
	for _, streak in self.stillStreaks do
		local wobble = math.sin(self.time * 1.9 + streak.phase) * 0.5
		streak.part.Position = streak.base + Vector3.new(wobble, 0, 0)
	end

	-- StreetsOut sky: cloud bars slide across the skyline, two shooting stars.
	if self.streetsAt and self.streetsAt >= 0 then
		for _, cloud in self.streetClouds do
			cloud.part.Position = cloud.base
				+ Vector3.new(0, 0, math.sin(self.time * 0.12 * cloud.speed + cloud.phase) * 9)
		end
		for _, star in self.streetShooters do
			local p = (self.time - self.streetsAt - star.at) / star.dur
			if p >= 0 and p <= 1 then
				local pos = star.from + star.dir * (p * 110)
				local fade = math.sin(p * math.pi)
				star.part.CFrame = CFrame.new(pos)
				star.part.Transparency = 1 - fade
				star.tail.CFrame = CFrame.lookAt(pos - star.dir * 15, pos)
				star.tail.Transparency = 1 - 0.45 * fade
			elseif star.part.Transparency < 1 then
				star.part.Transparency = 1
				star.tail.Transparency = 1
			end
		end
	end

	-- Two shooting stars cross the night dome.
	for _, star in self.shooters do
		if star.at >= 0 then
			local p = (self.time - star.at) / star.dur
			if p >= 0 and p <= 1 then
				local pos = star.from + star.dir * (p * 130)
				local fade = math.sin(p * math.pi)
				star.part.CFrame = CFrame.new(pos)
				star.part.Transparency = 1 - fade
				star.tail.CFrame = CFrame.lookAt(pos - star.dir * 15, pos)
				star.tail.Transparency = 1 - 0.45 * fade
			elseif star.part.Transparency < 1 then
				star.part.Transparency = 1
				star.tail.Transparency = 1
			end
		end
	end

	-- Paper shards drift past the harbour window in StillWater.
	if self.shardsAt >= 0 then
		local age = self.time - self.shardsAt
		for _, shard in self.pageShards do
			local index = shard.index
			shard.part.CFrame = shard.base
				* CFrame.new(age * 0.4, 0.22 * math.sin(age * 1.3 + index), 0)
				* CFrame.Angles(0, age * 0.5 * index, age * 0.3)
			shard.part.Transparency = 0.06
		end
	end

	-- Phone breathing bob and glow pulse.
	local phone = self.phone
	local base = self.phoneBase
	if phone and base then
		local bob = math.sin(time * 1.3) * 0.018
		phone.CFrame = base * CFrame.new(0, bob, 0)
	end

	-- Toll floats a little and turns his cap light.
	local toll = self.toll
	if toll and self.tollVisible then
		local age = self.time - self.tollShownAt
		local bob = math.sin(age * 2.1) * 0.06
		local target = tollCFrame(0.1 + bob)
		if age < 0.2 then
			target = target * CFrame.Angles(math.rad(-8 * (1 - age / 0.2)), 0, 0)
		end
		local tipAt = self.tollTipAt
		if tipAt and age >= tipAt - self.tollShownAt and age < tipAt - self.tollShownAt + 0.5 then
			local bow = math.sin((age - (tipAt - self.tollShownAt)) / 0.5 * math.pi) * 10
			target = target * CFrame.Angles(math.rad(bow), 0, 0)
		end
		toll:PivotTo(target)
		if self.tollGlowPart then
			self.tollGlowPart.CFrame = target * CFrame.new(0, 1.0, 1.3)
		end
	end

	-- Gold light shimmer while the window is open.
	local gold = self.goldLight
	if gold and gold.Brightness > 0.1 then
		gold.Brightness = gold.Brightness + math.sin(time * 3.4) * 0.002
	end

	-- Faint camera-driven dust is left out on purpose for phone performance.
	local _ = RunService
end

function Scene:focusOffset(): Vector3
	local spec = world(PLACE.Phone.x, PLACE.Phone.y, PLACE.Phone.z)
	-- Only the height and side offset matter; keep the correction small.
	local delta = self.phonePos - spec
	return Vector3.new(0, math.clamp(delta.Y * 0.6, -0.8, 0.8), math.clamp(delta.Z * 0.6, -0.8, 0.8))
end

-- Height difference between this avatar's seated head and the default R15 head.
-- Cameras that frame the avatar add this so any body keeps the same framing.
function Scene:avatarOffset(): number
	local defaultHeadY = 45.2
	if not self.headPos then
		return 0
	end
	return math.clamp(self.headPos.Y - defaultHeadY, -0.6, 0.8)
end

function Scene:destroy()
	self:_restoreRealCharacter()
	self:_clearLighting()
	if self.stage then
		self.stage:Destroy()
		self.stage = nil
	end
	if self.root then
		self.root:Destroy()
		self.root = nil
	end
end

return Scene
