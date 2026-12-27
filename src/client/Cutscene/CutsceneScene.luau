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
local CutsceneData = require(Shared:WaitForChild("CutsceneData"))
local Palette = require(Shared:WaitForChild("Palette"))
local Theme = require(Shared:WaitForChild("Theme"))

local CutsceneSet = require(script.Parent:WaitForChild("CutsceneSet"))
local CutsceneCarriage = require(script.Parent:WaitForChild("CutsceneCarriage"))

local newPart = CutsceneSet.newPart
local lc = CutsceneSet.lc
local world = CutsceneSet.world
local lerp = CutsceneSet.lerp

local PLACE = CutsceneData.Place
local TUNING = CutsceneData.Tuning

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
	}
	for _, key in keys do
		self.restore[key] = (Lighting :: any)[key]
	end
end

function Scene:_applyLighting()
	self:_saveLighting()
	Lighting.Ambient = Color3.fromRGB(34, 42, 62)
	Lighting.OutdoorAmbient = Color3.fromRGB(20, 27, 44)
	Lighting.Brightness = 1.5
	Lighting.ClockTime = 0
	Lighting.GlobalShadows = false
	Lighting.FogEnd = 520
	Lighting.FogStart = 80
	Lighting.FogColor = Color3.fromRGB(10, 16, 30)
	Lighting.EnvironmentDiffuseScale = 0.4
	Lighting.EnvironmentSpecularScale = 0.4

	local sky = Instance.new("Sky")
	sky.Name = "CutsceneSky"
	sky.StarCount = 0
	sky.CelestialBodiesShown = false
	sky.Parent = Lighting
	self.sky = sky

	local atmosphere = Instance.new("Atmosphere")
	atmosphere.Name = "CutsceneAtmosphere"
	atmosphere.Density = 0.42
	atmosphere.Offset = 0.12
	atmosphere.Color = Color3.fromRGB(18, 26, 44)
	atmosphere.Decay = Color3.fromRGB(30, 44, 72)
	atmosphere.Glare = 0.2
	atmosphere.Haze = 3.2
	atmosphere.Parent = Lighting
	self.atmosphere = atmosphere

	local correction = Instance.new("ColorCorrectionEffect")
	correction.Name = "CutsceneGrade"
	correction.Brightness = 0
	correction.Contrast = 0.14
	correction.Saturation = -0.06
	correction.TintColor = Color3.fromRGB(205, 220, 255)
	correction.Parent = Lighting
	self.colorCorrection = correction

	local bloom = Instance.new("BloomEffect")
	bloom.Name = "CutsceneBloom"
	bloom.Intensity = 1.0
	bloom.Size = 26
	bloom.Threshold = 0.9
	bloom.Parent = Lighting
	self.bloom = bloom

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
	local phone = newPart(
		"PhoneBody",
		Vector3.new(1.25, 0.78, 0.09),
		CFrame.lookAt(phonePos, phonePos + Vector3.new(-0.57, 0.69, -0.41)),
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
	local root = Instance.new("Folder")
	root.Name = "CutsceneSet"
	root.Parent = workspace
	self.root = root

	self:_applyLighting()
	CutsceneSet.buildWater(self)
	CutsceneSet.buildViaduct(self)
	CutsceneSet.buildCity(self)
	CutsceneSet.buildStation(self)
	CutsceneSet.buildTrainExterior(self)
	CutsceneCarriage.buildInterior(self)
	CutsceneCarriage.buildWatchers(self)
	CutsceneCarriage.buildTunnel(self)
	CutsceneCarriage.buildRain(self)
	CutsceneCarriage.buildToll(self)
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

function Scene:onShot(id: string)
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
		for _, wall in self.tunnelWalls do
			wall.Transparency = 1
		end
		self.tunnelOn = false
	elseif id == "StopPA" then
		if self.rain then
			self.rain.Enabled = false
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
		for _, wall in self.tunnelWalls do
			wall.Transparency = 0
		end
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
	elseif id == "SeamGlow" then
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
			self.bloom.Intensity = 1.15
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
			self.bloom.Intensity = 1.0
		end
	end
end

-- ---------------------------------------------------------------- per frame

function Scene:update(dt: number, time: number, cameraPosition: Vector3?, cameraLook: Vector3?)
	self.time = time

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
				local blinkScale = 1
				local blinkAt = watcher.blinkAt
				if blinkAt and not watcher.blinked and age >= blinkAt then
					watcher.blinked = true
				end
				if blinkAt and watcher.blinked then
					local since = age - blinkAt
					if since < 0.22 then
						blinkScale = 0.12 + math.abs(math.sin(since / 0.22 * math.pi)) * 0.88
					end
				end
				local s = watcher.base * scale
				watcher.part.Size = Vector3.new(s, s * blinkScale, s)
				watcher.part.Transparency = lerp(0.08, 0.0, growth)
			end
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
