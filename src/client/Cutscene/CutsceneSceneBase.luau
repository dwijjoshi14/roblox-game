--!strict
--[[
	CutsceneSceneBase.luau
	Lighting grade and the avatar stage for the opening cutscene: save and apply
	the cold air grade, the per-shot atmosphere, the player's own avatar seated
	in the hero seat with safe fallbacks, and the phone that sits in front of
	it. Split out of CutsceneScene so each module stays small; the methods keep
	their original names and bodies and CutsceneScene forwards to them.
--]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local AirRule = require(Shared:WaitForChild("AirRule"))
local DeviceTier = require(Shared:WaitForChild("DeviceTier"))
local CutsceneData = require(Shared:WaitForChild("CutsceneData"))
local Palette = require(Shared:WaitForChild("Palette"))
local Theme = require(Shared:WaitForChild("Theme"))

local CutsceneSet = require(script.Parent:WaitForChild("CutsceneSet"))
local newPart = CutsceneSet.newPart
local lc = CutsceneSet.lc
local world = CutsceneSet.world

local PLACE = CutsceneData.Place
local TUNING = CutsceneData.Tuning
local GRADE = CutsceneData.Grade

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

local Scene: any = {}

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
	-- Round 10: the cutscene grade lifts brightness through AirRule like the menu.
	correction.Brightness = air.gradeBrightness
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
	-- Round 14: the cutscene cleans up after the trial has started when Trial One
	-- follows the opening. The restore above would put the city lighting back over
	-- the trial grade, so the trial grade is painted again when it is on.
	local ok, TrialGrade = pcall(function()
		return require(script.Parent.Parent:WaitForChild("Trial"):WaitForChild("TrialGrade"))
	end)
	if ok and TrialGrade ~= nil then
		pcall(TrialGrade.reapply)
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

-- ---------------------------------------------------------------- avatar and phone

function Scene:_makeFallbackAvatar(): Model
	-- A simple seated block figure for a player with no custom avatar, an empty
	-- character or a body that fails to load. It keeps the shoulder and head
	-- silhouette so the avatar shot still shows a person in the seat.
	local model = Instance.new("Model")
	model.Name = "CutsceneAvatarFallback"
	local sx = PLACE.HeroSeat.x
	local sz = PLACE.HeroSeat.z
	local suit = Color3.fromRGB(38, 46, 68)
	local trim = Color3.fromRGB(56, 70, 100)
	local skin = Color3.fromRGB(214, 196, 172)
	local torso = newPart("Torso", Vector3.new(2.0, 1.9, 1.0), lc(sx, 43.3, sz), suit, { parent = model })
	newPart("ShoulderL", Vector3.new(0.7, 0.9, 0.9), lc(sx, 43.9, sz - 1.35), trim, { parent = model })
	newPart("ShoulderR", Vector3.new(0.7, 0.9, 0.9), lc(sx, 43.9, sz + 1.35), trim, { parent = model })
	newPart("ArmL", Vector3.new(0.6, 1.5, 0.6), lc(sx + 0.4, 42.6, sz - 1.35), suit, { parent = model })
	newPart("ArmR", Vector3.new(0.6, 1.4, 0.6), lc(sx + 0.9, 43.2, sz + 1.2), suit, { parent = model })
	newPart("ThighL", Vector3.new(1.6, 0.7, 0.7), lc(sx + 0.8, 42.0, sz - 0.55), suit, { parent = model })
	newPart("ThighR", Vector3.new(1.6, 0.7, 0.7), lc(sx + 0.8, 42.0, sz + 0.55), suit, { parent = model })
	local head = newPart(
		"Head",
		Vector3.new(1.2, 1.2, 1.2),
		lc(sx, 45.0, sz),
		skin,
		{ parent = model, shape = Enum.PartType.Ball }
	)
	model.PrimaryPart = torso
	self.fallbackHead = head
	self.headPos = head.Position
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

local function seatPose(avatar: Model, humanoid: Humanoid?): ()
	-- Raise the right arm (R15 only) so the phone sits in the hand. R6 keeps the
	-- default sit pose. Every joint is optional: a body without shoulders or
	-- elbows, or a body with no Head or shirt, keeps its own pose and never errors.
	pcall(function()
		local isR15 = avatar:FindFirstChild("UpperTorso", true) ~= nil
		if humanoid and humanoid.RigType == Enum.HumanoidRigType.R15 then
			isR15 = true
		end
		if not isR15 then
			return
		end
		local shoulder = avatar:FindFirstChild("RightShoulder", true)
		if shoulder and shoulder:IsA("Motor6D") then
			shoulder.Transform = CFrame.Angles(math.rad(68), 0, math.rad(8))
		end
		local elbow = avatar:FindFirstChild("RightElbow", true)
		if elbow and elbow:IsA("Motor6D") then
			elbow.Transform = CFrame.Angles(0, 0, math.rad(-38))
		end
	end)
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
		pcall(function()
			self:_hideRealCharacter(character)
		end)
	end

	-- Build a clean copy of the player's avatar. Character:Clone() skips body parts on
	-- current Roblox builds, so use the avatar model built from the player's own avatar.
	-- No custom avatar, an empty model or a failed fetch falls through to the
	-- seated block figure, so the avatar shot never breaks.
	local clone: Model? = nil
	local madeOk, made = pcall(function()
		return Players:CreateHumanoidModelFromUserIdAsync(player.UserId)
	end)
	if madeOk and made then
		clone = made :: Model
	elseif character then
		local copied = table.pack(pcall(function()
			local wasArchivable = character.Archivable
			character.Archivable = true
			local copy = character:Clone()
			character.Archivable = wasArchivable
			return copy
		end))
		if copied[1] and copied[2] then
			clone = copied[2] :: Model
		end
	end
	local usable = false
	if clone then
		local okParts, hasParts = pcall(function()
			return clone:FindFirstChildOfClass("Humanoid") ~= nil and clone:FindFirstChild("HumanoidRootPart") ~= nil
		end)
		usable = okParts and hasParts == true
	end
	if not clone or not usable then
		if clone then
			pcall(function()
				clone:Destroy()
			end)
		end
		self.avatar = self:_makeFallbackAvatar()
		self.avatar.Parent = self.root
		self.phonePos = self.headPos + Vector3.new(1.5, -1.15, -0.12)
		self:_buildPhone()
		return
	end
	local avatar = clone :: Model
	avatar.Name = "CutsceneAvatar"
	avatar.Archivable = false
	-- Remove scripts so the clone cannot animate or react on its own.
	local scripts: { Instance } = {}
	for _, item in avatar:GetDescendants() do
		if item:IsA("BaseScript") then
			table.insert(scripts, item)
		end
	end
	for _, item in scripts do
		item:Destroy()
	end
	-- Put the clone in the set, a little above the hero seat.
	local seat = self.heroSeat
	local seatPos = seat and seat.Position or world(PLACE.HeroSeat.x, PLACE.HeroSeat.y, PLACE.HeroSeat.z)
	local seatCf = seat and seat.CFrame or CFrame.new(seatPos)
	local pivot = seatCf * CFrame.new(0, 2.4, 0) * CFrame.Angles(0, math.rad(-90), 0)
	pcall(function()
		avatar:PivotTo(pivot)
	end)
	for _, item in avatar:GetDescendants() do
		if item:IsA("BasePart") then
			item.CanCollide = false
			item.CastShadow = false
		end
	end
	avatar.Parent = self.root
	self.avatar = avatar

	local humanoid = avatar:FindFirstChildOfClass("Humanoid")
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
	local headPart = avatar:FindFirstChild("Head", true)
	if headPart and headPart:IsA("BasePart") then
		local lift = TUNING.SeatHeadY - headPart.Position.Y
		if math.abs(lift) > 0.02 then
			pcall(function()
				avatar:PivotTo(avatar:GetPivot() + Vector3.new(0, lift, 0))
			end)
		end
	end
	if humanoid then
		-- No name tag floating over the cinematic avatar.
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.NameDisplayDistance = 0
		humanoid.HealthDisplayDistance = 0
	end

	-- Freeze the pose so the body cannot drift during the cameras.
	for _, item in avatar:GetDescendants() do
		if item:IsA("BasePart") then
			item.Anchored = true
		end
	end

	-- Read the head. A body with no Head part gets a simple proxy head at the top
	-- of its frame, so the shoulder shot still has a silhouette and a focus point.
	headPart = avatar:FindFirstChild("Head", true)
	local headPos: Vector3? = nil
	if headPart and headPart:IsA("BasePart") then
		headPos = headPart.Position
	else
		local boxOk, boxCf, boxSize = pcall(function()
			local cf, size = avatar:GetBoundingBox()
			return cf, size
		end)
		local topY: number = TUNING.SeatHeadY
		if boxOk then
			topY = (boxCf :: CFrame).Position.Y + (boxSize :: Vector3).Y * 0.35
		end
		local proxyPos = world(PLACE.HeroSeat.x, topY, PLACE.HeroSeat.z)
		local okProxy, proxy = pcall(function()
			return newPart(
				"CutsceneHeadProxy",
				Vector3.new(1.2, 1.2, 1.2),
				CFrame.new(proxyPos),
				Color3.fromRGB(44, 52, 72),
				{ parent = avatar, shape = Enum.PartType.Ball }
			)
		end)
		if okProxy and proxy then
			proxy.Anchored = true
			proxy.CanCollide = false
		end
		headPos = proxyPos
	end
	self.headPos = headPos or world(PLACE.HeroSeat.x, TUNING.SeatHeadY, PLACE.HeroSeat.z)
	seatPose(avatar, humanoid)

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

-- Thin forwards so CutsceneScene and the cue module keep the same method names.
return {
	saveLighting = function(scene: any): ()
		Scene._saveLighting(scene)
	end,
	applyGlobals = function(scene: any): ()
		Scene._applyGlobals(scene)
	end,
	applyLighting = function(scene: any): ()
		Scene._applyLighting(scene)
	end,
	clearLighting = function(scene: any): ()
		Scene._clearLighting(scene)
	end,
	setAir = function(scene: any, offset: number, startDistance: number, density: number?, haze: number?): ()
		Scene._setAir(scene, offset, startDistance, density, haze)
	end,
	makeFallbackAvatar = function(scene: any): Model
		return Scene._makeFallbackAvatar(scene)
	end,
	hideRealCharacter = function(scene: any, character: Model): ()
		Scene._hideRealCharacter(scene, character)
	end,
	restoreRealCharacter = function(scene: any): ()
		Scene._restoreRealCharacter(scene)
	end,
	seatAvatar = function(scene: any): ()
		Scene.seatAvatar(scene)
	end,
	closeStage = function(scene: any): ()
		Scene.closeStage(scene)
	end,
	buildPhone = function(scene: any): ()
		Scene._buildPhone(scene)
	end,
}
