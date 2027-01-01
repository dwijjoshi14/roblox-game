--!strict
--[[
	TrialEffects.luau (client)
	Local feel for the trials: camera kick, one-frame hit freeze, Silt flash,
	red hurt edges, brief desaturation, flare burst and safety circle, plus the
	trial danger cues:

	* a gold wave banner under the top bar on Wave, CloseCall and FinalWarning
	  in both trials, shown for 3.5 seconds with the server line,
	* warm carriage lamps that gutter and climb back at the Trial One close call,
	* shed lamps that flicker and die one at a time as each wave lands,
	* Loam footfalls that puff dust at the feet (six pooled parts, no emitters),
	* gold stun rings on enemies caught by a flare,
	* rising damage numbers at the hit point, gold on a kill (read from the
	  snapshot baton state and the same TrialLogic.weaponDamage rule),
	* a pulsing red low health vignette under 30 percent.

	Numbers and curves live in shared/TrialFeedback.luau and shared/TrialData.luau.
	This module only turns a Feedback sample and the snapshot clock into camera
	and UI properties.
--]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local TrialData = require(Shared:WaitForChild("TrialData"))
local TrialFeedback = require(Shared:WaitForChild("TrialFeedback"))
local TrialLayout = require(Shared:WaitForChild("TrialLayout"))
local TrialLogic = require(Shared:WaitForChild("TrialLogic"))
local TrialRoomSites = require(Shared:WaitForChild("TrialRoomSites"))
local Ease = require(Shared:WaitForChild("Ease"))
local TrialCamera = require(script.Parent:WaitForChild("TrialCamera"))

local FB = TrialData.Feedback
local FX = TrialData.Fx

local LOW_HEALTH_RATIO = 0.3
local DUST_POOL_SIZE = 6
local DUST_STEP_STUDS = 2.2
local DUST_LIFE = 0.6
local ARC_POOL_SIZE = 3
local SPARK_POOL_SIZE = 8
local ORB_POOL_SIZE = 2
-- Round 55: fixed spark directions, so bursts look the same on every device
-- and never call the random generator during a hit.
local SPARK_DIRS = {
	Vector3.new(0.8, 0.7, 0.4),
	Vector3.new(-0.7, 0.8, 0.5),
	Vector3.new(0.3, 0.9, -0.8),
	Vector3.new(-0.4, 0.6, -0.9),
	Vector3.new(0.9, 0.4, -0.3),
	Vector3.new(-0.9, 0.3, 0.2),
	Vector3.new(0.2, 1.0, 0.2),
	Vector3.new(-0.2, 0.5, 0.9),
	Vector3.new(0.6, 0.3, 0.9),
	Vector3.new(-0.6, 0.9, -0.2),
	Vector3.new(0.1, 0.8, 0.6),
	Vector3.new(0.5, 0.5, -0.7),
}
local DAMAGE_POOL_SIZE = 8
local DAMAGE_LIFE = 0.8
local BANNER_SECONDS = 3.5
-- Round 53: the hidden trial banner holds for 2.5 s, shorter than a wave banner.
local HIDDEN_BANNER_SECONDS = 2.5
local LAMP_FLICKER_SECONDS = 1.2
local GUTTER_SECONDS = 1.4

export type Effects = {
	show: (self: Effects) -> (),
	stop: (self: Effects) -> (),
	onEvent: (self: Effects, eventName: string, data: Net.TrialSnapshot) -> (),
	onFlare: (self: Effects, data: Net.TrialSnapshot) -> (),
	setCameraKick: (self: Effects, enabled: boolean) -> (),
	setQuality: (self: Effects, level: string) -> (),
	setHealth: (self: Effects, health: number, maxHealth: number) -> (),
	setCold: (self: Effects, level: number, draining: boolean) -> (),
	setClock: (self: Effects, secondsLeft: number, phase: string, trialId: string?, roomId: number?) -> (),
	destroy: (self: Effects) -> (),
}

local TrialEffects = {}

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1] * 255, c[2] * 255, c[3] * 255)
end

-- Round 110: each room's set lives in its own folder TrialRoom_<roomId>.
local function setFolder(roomId: number?): Instance?
	if roomId == nil then
		return nil
	end
	return workspace:FindFirstChild(TrialRoomSites.folderName(roomId))
end

local function findSetPart(name: string, roomId: number?): BasePart?
	local set = setFolder(roomId)
	if set == nil then
		return nil
	end
	local found = set:FindFirstChild(name, true)
	if found and found:IsA("BasePart") then
		return found
	end
	return nil
end

local function findFlareLight(roomId: number?): PointLight?
	local set = setFolder(roomId)
	if set == nil then
		return nil
	end
	local found = set:FindFirstChild("FlareLight", true)
	if found and found:IsA("PointLight") then
		return found
	end
	return nil
end

local function findSiltModel(hitId: number, roomId: number?): Model?
	local set = setFolder(roomId)
	if set == nil then
		return nil
	end
	local found = set:FindFirstChild(`Moth{hitId}`)
	if found and found:IsA("Model") then
		return found
	end
	found = set:FindFirstChild(`Silt{hitId}`)
	if found and found:IsA("Model") then
		return found
	end
	found = set:FindFirstChild(`Loam{hitId}`)
	if found and found:IsA("Model") then
		return found
	end
	return nil
end

local function isEnemyName(name: string): boolean
	return string.match(name, "^Silt%d+$") ~= nil
		or string.match(name, "^Loam%d+$") ~= nil
		or string.match(name, "^Moth%d+$") ~= nil
end

local COLD_BLUE = Color3.fromRGB(96, 152, 235)

local function makeEdge(parent: ScreenGui, name: string, position: UDim2, size: UDim2, rotation: number): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.Position = position
	frame.Size = size
	frame.BorderSizePixel = 0
	frame.BackgroundColor3 = rgb(FB.VignetteColor)
	frame.BackgroundTransparency = 1
	frame.Visible = false
	frame.ZIndex = 2
	frame.Parent = parent
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = rotation
	gradient.Color = ColorSequence.new(rgb(FB.VignetteColor))
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	gradient.Parent = frame
	return frame
end

local function makeColdEdge(parent: ScreenGui, name: string, position: UDim2, size: UDim2, rotation: number): Frame
	local frame = makeEdge(parent, name, position, size, rotation)
	frame.BackgroundColor3 = COLD_BLUE
	local gradient = frame:FindFirstChildOfClass("UIGradient")
	if gradient then
		gradient.Color = ColorSequence.new(COLD_BLUE)
	end
	return frame
end

type LampState = { part: BasePart, light: PointLight, baseBrightness: number, baseTransparency: number }
type WarmLamp = { part: BasePart, light: PointLight, baseBrightness: number, baseTransparency: number }
type StunRing = { model: Model, highlight: Highlight, remaining: number }
type DustPuff = { part: Part, pos: Vector3, age: number, life: number, grow: number, active: boolean }
type ArcBlade = {
	part: Part,
	active: boolean,
	age: number,
	seconds: number,
	order: number,
}
type Spark = { part: Part, active: boolean, age: number, life: number, pos: Vector3, vel: Vector3, size: number }
type Orb = {
	part: Part,
	active: boolean,
	age: number,
	life: number,
	from: Vector3,
	to: Vector3,
	size0: number,
	size1: number,
}
type DamageNumber = { label: TextLabel, world: Vector3, age: number, active: boolean }
type LoamStep = { anchor: Vector3, side: number }

function TrialEffects.new(): Effects
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

	local gui = Instance.new("ScreenGui")
	gui.Name = "TrialFeedbackGui"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 25
	gui.Enabled = false
	gui.Parent = playerGui

	-- Damage numbers live in their own layer so they stay crisp over the HUD.
	local damageGui = Instance.new("ScreenGui")
	damageGui.Name = "TrialDamageNumbers"
	damageGui.ResetOnSpawn = false
	damageGui.DisplayOrder = 26
	damageGui.IgnoreGuiInset = true
	damageGui.Enabled = false
	damageGui.Parent = playerGui

	local damagePool: { DamageNumber } = {}
	for index = 1, DAMAGE_POOL_SIZE do
		local label = Instance.new("TextLabel")
		label.Name = `DamageNumber{index}`
		label.BackgroundTransparency = 1
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Size = UDim2.fromOffset(120, 34)
		label.Font = Enum.Font.GothamBold
		label.TextSize = 24
		label.TextColor3 = Color3.fromRGB(244, 246, 250)
		label.TextStrokeTransparency = 0.35
		label.TextStrokeColor3 = Color3.fromRGB(5, 9, 16)
		label.TextTransparency = 1
		label.Visible = false
		label.ZIndex = 3
		label.Parent = damageGui
		table.insert(damagePool, { label = label, world = Vector3.new(0, 0, 0), age = 0, active = false })
	end

	-- Footfall dust pool: six plain translucent parts, reused in a ring.
	local dustFolder = Instance.new("Folder")
	dustFolder.Name = "TrialDustPool"
	dustFolder.Parent = workspace
	local dustPool: { DustPuff } = {}
	for index = 1, DUST_POOL_SIZE do
		local puff = Instance.new("Part")
		puff.Name = `DustStep{index}`
		puff.Anchored = true
		puff.CanCollide = false
		puff.CanQuery = false
		puff.CanTouch = false
		puff.CastShadow = false
		puff.Shape = Enum.PartType.Ball
		puff.Material = Enum.Material.SmoothPlastic
		puff.Color = Color3.fromRGB(150, 156, 168)
		puff.Size = Vector3.new(0.2, 0.2, 0.2)
		puff.Transparency = 1
		puff.CFrame = CFrame.new(0, -20, 0)
		puff.Parent = dustFolder
		table.insert(
			dustPool,
			{ part = puff, pos = Vector3.new(0, 0, 0), age = 0, life = DUST_LIFE, grow = 1, active = false }
		)
	end

	-- Round 55: pooled combat FX: three gold arc blades, eight gold sparks and
	-- two white-gold flash orbs, all client-only parts in one folder. They sit
	-- far below the deck at Transparency 1 until an event wakes them, and each
	-- one only writes properties while its own short life runs (0.13 to 0.55 s).
	-- No new light, emitter, sound or ScreenGui. They live beside the dust pool,
	-- outside the trial set, so the set counts stay at 47 static parts.
	local fxFolder = Instance.new("Folder")
	fxFolder.Name = "TrialFxPool"
	fxFolder.Parent = workspace
	local arcPool: { ArcBlade } = {}
	for index = 1, ARC_POOL_SIZE do
		local blade = Instance.new("Part")
		blade.Name = `ArcBlade{index}`
		blade.Anchored = true
		blade.CanCollide = false
		blade.CanQuery = false
		blade.CanTouch = false
		blade.CastShadow = false
		blade.Material = Enum.Material.Neon
		blade.Color = Color3.fromRGB(255, 214, 130)
		blade.Size = Vector3.new(0.2, 0.08, 1.9)
		blade.Transparency = 1
		blade.CFrame = CFrame.new(0, -30, 0)
		blade.Parent = fxFolder
		table.insert(arcPool, {
			part = blade,
			active = false,
			age = 0,
			seconds = 0.15,
			order = 1,
		})
	end
	local sparkPool: { Spark } = {}
	for index = 1, SPARK_POOL_SIZE do
		local spark = Instance.new("Part")
		spark.Name = `Spark{index}`
		spark.Anchored = true
		spark.CanCollide = false
		spark.CanQuery = false
		spark.CanTouch = false
		spark.CastShadow = false
		spark.Shape = Enum.PartType.Ball
		spark.Material = Enum.Material.Neon
		spark.Color = Color3.fromRGB(255, 232, 170)
		spark.Size = Vector3.new(0.12, 0.12, 0.12)
		spark.Transparency = 1
		spark.CFrame = CFrame.new(0, -30, 0)
		spark.Parent = fxFolder
		table.insert(sparkPool, {
			part = spark,
			active = false,
			age = 0,
			life = FX.Hit.SparkLife,
			pos = Vector3.new(0, 0, 0),
			vel = Vector3.new(0, 0, 0),
			size = 0.12,
		})
	end
	local orbPool: { Orb } = {}
	for index = 1, ORB_POOL_SIZE do
		local orbPart = Instance.new("Part")
		orbPart.Name = `FlashOrb{index}`
		orbPart.Anchored = true
		orbPart.CanCollide = false
		orbPart.CanQuery = false
		orbPart.CanTouch = false
		orbPart.CastShadow = false
		orbPart.Shape = Enum.PartType.Ball
		orbPart.Material = Enum.Material.Neon
		orbPart.Color = Color3.fromRGB(255, 236, 190)
		orbPart.Size = Vector3.new(0.3, 0.3, 0.3)
		orbPart.Transparency = 1
		orbPart.CFrame = CFrame.new(0, -30, 0)
		orbPart.Parent = fxFolder
		table.insert(orbPool, {
			part = orbPart,
			active = false,
			age = 0,
			life = 0.13,
			from = Vector3.new(0, 0, 0),
			to = Vector3.new(0, 0, 0),
			size0 = 0.3,
			size1 = 1.5,
		})
	end

	local edges: { Frame } = {
		makeEdge(gui, "VignetteTop", UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.14), 90),
		makeEdge(gui, "VignetteBottom", UDim2.fromScale(0, 0.86), UDim2.fromScale(1, 0.14), 270),
		makeEdge(gui, "VignetteLeft", UDim2.fromScale(0, 0), UDim2.fromScale(0.1, 1), 0),
		makeEdge(gui, "VignetteRight", UDim2.fromScale(0.9, 0), UDim2.fromScale(0.1, 1), 180),
	}
	-- Low health vignette: its own four edges so the hurt flash stays separate.
	local lowEdges: { Frame } = {
		makeEdge(gui, "LowHealthTop", UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.16), 90),
		makeEdge(gui, "LowHealthBottom", UDim2.fromScale(0, 0.84), UDim2.fromScale(1, 0.16), 270),
		makeEdge(gui, "LowHealthLeft", UDim2.fromScale(0, 0), UDim2.fromScale(0.12, 1), 0),
		makeEdge(gui, "LowHealthRight", UDim2.fromScale(0.88, 0), UDim2.fromScale(0.12, 1), 180),
	}

	-- Round 104: the Cold tint. Four wider cold blue edges, separate from hurt
	-- and low health so each one reads on its own.
	local coldEdges: { Frame } = {
		makeColdEdge(gui, "ColdTop", UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.2), 90),
		makeColdEdge(gui, "ColdBottom", UDim2.fromScale(0, 0.8), UDim2.fromScale(1, 0.2), 270),
		makeColdEdge(gui, "ColdLeft", UDim2.fromScale(0, 0), UDim2.fromScale(0.14, 1), 0),
		makeColdEdge(gui, "ColdRight", UDim2.fromScale(0.86, 0), UDim2.fromScale(0.14, 1), 180),
	}

	-- Wave banner: one glance read under the top bar, gold title and server line.
	local waveBanner = Instance.new("Frame")
	waveBanner.Name = "WaveBanner"
	-- Round 49: placed from TrialLayout.bannerRect on every show, so the plate
	-- sits below the top bar on a landscape phone (clear of the timer, health
	-- and DODGE) and its title shrinks to stay on one line.
	waveBanner.AnchorPoint = Vector2.new(0, 0)
	waveBanner.Position = UDim2.fromOffset(0, 0)
	waveBanner.Size = UDim2.new(0.44, 0, 0, TrialLayout.Banner.Height)
	waveBanner.BackgroundColor3 = Color3.fromRGB(7, 14, 24)
	waveBanner.BackgroundTransparency = 0.16
	waveBanner.BorderSizePixel = 0
	waveBanner.Visible = false
	waveBanner.ZIndex = 4
	waveBanner.Parent = gui
	local bannerCorner = Instance.new("UICorner")
	bannerCorner.CornerRadius = UDim.new(0, 4)
	bannerCorner.Parent = waveBanner
	local bannerStroke = Instance.new("UIStroke")
	bannerStroke.Color = Color3.fromRGB(255, 200, 87)
	bannerStroke.Transparency = 0.25
	bannerStroke.Thickness = 1.5
	bannerStroke.Parent = waveBanner
	local bannerLimit = Instance.new("UISizeConstraint")
	bannerLimit.MinSize = Vector2.new(240, 48)
	bannerLimit.MaxSize = Vector2.new(460, 60)
	bannerLimit.Parent = waveBanner
	local bannerTitle = Instance.new("TextLabel")
	bannerTitle.Name = "Title"
	bannerTitle.BackgroundTransparency = 1
	bannerTitle.Position = UDim2.fromOffset(10, 4)
	bannerTitle.Size = UDim2.new(1, -20, 0, 20)
	bannerTitle.Font = Enum.Font.GothamBold
	bannerTitle.TextSize = 15
	bannerTitle.TextColor3 = Color3.fromRGB(255, 200, 87)
	bannerTitle.TextXAlignment = Enum.TextXAlignment.Center
	bannerTitle.TextYAlignment = Enum.TextYAlignment.Center
	bannerTitle.ZIndex = 5
	bannerTitle.Parent = waveBanner
	local bannerLine = Instance.new("TextLabel")
	bannerLine.Name = "Line"
	bannerLine.BackgroundTransparency = 1
	bannerLine.Position = UDim2.fromOffset(10, 24)
	bannerLine.Size = UDim2.new(1, -20, 1, -28)
	bannerLine.Font = Enum.Font.Code
	bannerLine.TextSize = 10
	bannerLine.TextColor3 = Color3.fromRGB(220, 230, 240)
	bannerLine.TextWrapped = true
	bannerLine.TextXAlignment = Enum.TextXAlignment.Center
	bannerLine.TextYAlignment = Enum.TextYAlignment.Center
	bannerLine.ZIndex = 5
	bannerLine.Parent = waveBanner
	local waveBannerUntil = 0

	local goldFlash = Instance.new("Frame")
	goldFlash.Name = "FlareFlash"
	goldFlash.Size = UDim2.fromScale(1, 1)
	goldFlash.BorderSizePixel = 0
	goldFlash.BackgroundColor3 = Color3.fromRGB(255, 214, 130)
	goldFlash.BackgroundTransparency = 1
	goldFlash.Visible = false
	goldFlash.ZIndex = 1
	goldFlash.Parent = gui

	-- Round 55: low gold pulse for the Warden core cut and the flare gift
	-- landing on the Bearer. One more frame in the existing ScreenGui.
	local giftPlate = Instance.new("Frame")
	giftPlate.Name = "GiftFlash"
	giftPlate.Size = UDim2.fromScale(1, 1)
	giftPlate.BorderSizePixel = 0
	giftPlate.BackgroundColor3 = Color3.fromRGB(255, 214, 130)
	giftPlate.BackgroundTransparency = 1
	giftPlate.Visible = false
	giftPlate.ZIndex = 1
	giftPlate.Parent = gui

	-- Round 116 CMB-02: small gold counter ring in the existing ScreenGui. It
	-- reads apart from the full-screen flare flash and needs no new asset.
	local counterMark = Instance.new("Frame")
	counterMark.Name = "CounterMark"
	counterMark.AnchorPoint = Vector2.new(0.5, 0.5)
	counterMark.Position = UDim2.fromScale(0.5, 0.5)
	counterMark.Size = UDim2.fromOffset(76, 76)
	counterMark.BackgroundTransparency = 1
	counterMark.Visible = false
	counterMark.ZIndex = 6
	counterMark.Parent = gui
	local counterCorner = Instance.new("UICorner")
	counterCorner.CornerRadius = UDim.new(1, 0)
	counterCorner.Parent = counterMark
	local counterStroke = Instance.new("UIStroke")
	counterStroke.Color = Color3.fromRGB(255, 224, 132)
	counterStroke.Thickness = 3
	counterStroke.Transparency = 0.2
	counterStroke.Parent = counterMark
	local counterDot = Instance.new("Frame")
	counterDot.Name = "Dot"
	counterDot.AnchorPoint = Vector2.new(0.5, 0.5)
	counterDot.Position = UDim2.fromScale(0.5, 0.5)
	counterDot.Size = UDim2.fromOffset(10, 10)
	counterDot.BackgroundColor3 = Color3.fromRGB(255, 238, 180)
	counterDot.BorderSizePixel = 0
	counterDot.Parent = counterMark
	local counterDotCorner = Instance.new("UICorner")
	counterDotCorner.CornerRadius = UDim.new(1, 0)
	counterDotCorner.Parent = counterDot

	-- Round 48: hurt bearing. A gold tick sits near the screen edge on the side
	-- the hit came from for 0.55 s, so the camera shake has a direction.
	local hurtTick = Instance.new("Frame")
	hurtTick.Name = "HurtBearing"
	hurtTick.AnchorPoint = Vector2.new(0.5, 0.5)
	hurtTick.Size = UDim2.fromOffset(72, 6)
	hurtTick.BackgroundColor3 = Color3.fromRGB(255, 200, 87)
	hurtTick.BorderSizePixel = 0
	hurtTick.Visible = false
	hurtTick.ZIndex = 6
	hurtTick.Parent = gui
	local hurtTickCorner = Instance.new("UICorner")
	hurtTickCorner.CornerRadius = UDim.new(1, 0)
	hurtTickCorner.Parent = hurtTick
	local hurtTickStroke = Instance.new("UIStroke")
	hurtTickStroke.Color = Color3.fromRGB(255, 240, 200)
	hurtTickStroke.Thickness = 1
	hurtTickStroke.Transparency = 0.4
	hurtTickStroke.Parent = hurtTick
	local hurtTickUntil = 0
	local HURT_TICK_SECONDS = 0.55

	local flash = Instance.new("Highlight")
	flash.Name = "TrialHitFlash"
	flash.FillColor = rgb(FB.HitFlashColor)
	flash.OutlineColor = rgb(FB.HitFlashColor)
	flash.FillTransparency = 1
	flash.OutlineTransparency = 1
	flash.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	flash.Enabled = false
	flash.Parent = workspace

	local desat = Instance.new("ColorCorrectionEffect")
	desat.Name = "TrialHurtDesat"
	desat.Enabled = false
	desat.Brightness = 0
	desat.Contrast = 0
	desat.Saturation = 0
	desat.TintColor = Color3.fromRGB(255, 255, 255)
	desat.Parent = Lighting

	local state = TrialFeedback.new()
	local active = false
	local cameraKickEnabled = true
	-- Round 118 UI-01: Effects Quality read by the effect code. Low 0.45,
	-- medium 0.72, high 1.0. Intensity scales; nothing is removed yet.
	local qualityLevel = "high"
	local qualityScale = 1
	local activeTrialId = "trial-one"
	local activeRoomId: number? = nil
	local flareCore: BasePart? = nil
	local flareZone: BasePart? = nil
	local flareLight: PointLight? = nil
	local lampStates: { LampState } = {}
	local warmLamps: { WarmLamp } = {}
	local fillPart: BasePart? = nil
	local gutterStart = 0
	local gutterActive = false
	local stunRings: { StunRing } = {}
	local loamSteps: { [Model]: LoamStep } = {}
	-- Round 45: cached Loam models, rescanned twice a second instead of a
	-- GetChildren + name match over the whole set every frame.
	local loamModels: { Model } = {}
	local loamScanAt = 0
	-- Round 55: pooled combat FX cursors, the deck light timers and the Warden
	-- auras. Nothing here ticks while its effect is idle.
	local arcIndex = 0
	-- Round 56: baton tip trail for the swing arc. Newest sample first; ages grow
	-- with distance behind the tip. The blades sample the real HandBaton or
	-- HandHookShaft tip from workspace.TrialHandRig every frame, so the arc rides
	-- the weapon through the whole swing instead of floating beside it.
	local arcTrailPos: { Vector3 } = {}
	local arcTrailAge: { number } = {}
	local arcTipLast = Vector3.new(0, 0, 0)
	local sparkIndex = 0
	local orbIndex = 0
	local deckLight: PointLight? = nil
	local deckPulseStart = -1
	local breakStart = -1
	local breakLit = false
	local deckSettled = false
	local wardenSeen: { [Model]: boolean } = {}
	local wardenAuras: { Highlight } = {}
	local giftLeft = 0
	local giftSpan = 0.5
	local giftBurstAt = -1
	local giftBurstPos = Vector3.new(0, 0, 0)
	local zoneOpen = -1
	local dustIndex = 0
	local damageIndex = 0
	local elapsedFx = 0
	-- Round 57: flare light pre-warm window (first 0.15 s of a trial).
	local prewarmUntil = -1
	local clockSeconds = TrialData.TrialTwo.Clock.Seconds
	local clockPhase = "Idle"
	local healthRatio = 1
	local lowHealth = false

	local function restoreLamps()
		for _, lamp in lampStates do
			if lamp.light.Parent ~= nil then
				lamp.light.Brightness = lamp.baseBrightness
			end
			if lamp.part.Parent ~= nil then
				lamp.part.Transparency = lamp.baseTransparency
			end
		end
	end

	local function refreshLampStates()
		lampStates = {}
		if activeTrialId ~= "trial-two" then
			return
		end
		local set = setFolder(activeRoomId)
		if set == nil then
			return
		end
		for index = 1, 4 do
			local lampPart = set:FindFirstChild(`ShedLamp{index}`)
			if lampPart and lampPart:IsA("BasePart") then
				local light = lampPart:FindFirstChildWhichIsA("PointLight")
				if light and light:IsA("PointLight") then
					table.insert(lampStates, {
						part = lampPart,
						light = light,
						baseBrightness = light.Brightness,
						baseTransparency = lampPart.Transparency,
					})
				end
			end
		end
	end

	-- Trial One's own lamps: two warm carriage lamps at the ceiling. They gutter
	-- at the close call so the wave line and the light agree.
	local function restoreWarmLamps()
		for _, lamp in warmLamps do
			if lamp.light.Parent ~= nil then
				lamp.light.Brightness = lamp.baseBrightness
			end
			if lamp.part.Parent ~= nil then
				lamp.part.Transparency = lamp.baseTransparency
			end
		end
	end

	local function refreshWarmLamps()
		warmLamps = {}
		if activeTrialId ~= "trial-one" then
			return
		end
		local set = setFolder(activeRoomId)
		if set == nil then
			return
		end
		for _, name in { "LampWarmL", "LampWarmR" } do
			local lampPart = set:FindFirstChild(name)
			if lampPart and lampPart:IsA("BasePart") then
				local light = lampPart:FindFirstChildWhichIsA("PointLight")
				if light and light:IsA("PointLight") then
					table.insert(warmLamps, {
						part = lampPart,
						light = light,
						baseBrightness = light.Brightness,
						baseTransparency = lampPart.Transparency,
					})
				end
			end
		end
		-- Round 15: one low warm fill over the carriage floor and the doors, with
		-- no fixture on camera. It is an invisible anchor in the set with one
		-- PointLight: the carriage lost its fill when the tutorial card folded and
		-- the trial follows the cutscene. One extra light only.
		if fillPart == nil or fillPart.Parent == nil then
			local left = set:FindFirstChild("LampWarmL")
			if left and left:IsA("BasePart") then
				local anchor = Instance.new("Part")
				anchor.Name = "FillAnchor"
				anchor.Anchored = true
				anchor.CanCollide = false
				anchor.CanQuery = false
				anchor.CanTouch = false
				anchor.Transparency = 1
				anchor.Size = Vector3.new(0.2, 0.2, 0.2)
				local oy = tonumber(set:GetAttribute("RoomOriginY")) or 0
				local oz = tonumber(set:GetAttribute("RoomOriginZ")) or 0
				anchor.CFrame = CFrame.new(left.Position.X + 2.0, oy + 4.4, oz - 5.0)
				anchor.Parent = set
				local light = Instance.new("PointLight")
				light.Color = Color3.fromRGB(255, 214, 172)
				light.Brightness = 0.55
				light.Range = 24
				light.Shadows = false
				light.Parent = anchor
				fillPart = anchor
			end
		end
	end

	local function clearStunRings()
		for _, ring in stunRings do
			if ring.highlight.Parent ~= nil then
				ring.highlight:Destroy()
			end
		end
		stunRings = {}
	end

	-- Round 55: Warden aura cleanup and a full reset of the pooled combat FX.
	local function clearWardenAuras()
		for _, aura in wardenAuras do
			if aura.Parent ~= nil then
				aura:Destroy()
			end
		end
		wardenAuras = {}
		wardenSeen = {}
	end

	local function stopCombatFx()
		for _, blade in arcPool do
			if blade.active then
				blade.active = false
				blade.part.Transparency = 1
				blade.part.CFrame = CFrame.new(0, -30, 0)
			end
		end
		for _, spark in sparkPool do
			if spark.active then
				spark.active = false
				spark.part.Transparency = 1
				spark.part.CFrame = CFrame.new(0, -30, 0)
			end
		end
		for _, orb in orbPool do
			if orb.active then
				orb.active = false
				orb.part.Transparency = 1
				orb.part.CFrame = CFrame.new(0, -30, 0)
			end
		end
		giftLeft = 0
		giftBurstAt = -1
	end

	local function findDeckLight(roomId: number?): PointLight?
		local set = setFolder(roomId)
		if set == nil then
			return nil
		end
		local found = set:FindFirstChild("DeckLight", true)
		if found and found:IsA("PointLight") then
			return found
		end
		return nil
	end

	-- Round 50: the near deck and the span fade out once at the 150 s break.
	-- One 0.4 s Ease.tween per part on Transparency only; the server drops
	-- collision on the same tick. Nothing runs per frame after it.
	local DECK_FADE_NAMES = { "NearFloor", "NearStripe", "NearEdge", "EvenSpan" }
	local deckParts: { BasePart } = {}
	local deckTweens: { Tween } = {}
	local deckBroken = false
	-- Round 55: set later, once the pooled dust and spark helpers exist.
	local startBreakFx: (() -> ())? = nil

	local function refreshDeckParts()
		deckParts = {}
		if activeTrialId ~= "trial-two" then
			return
		end
		local set = setFolder(activeRoomId)
		if set == nil then
			return
		end
		for _, name in DECK_FADE_NAMES do
			local part = set:FindFirstChild(name)
			if part and part:IsA("BasePart") then
				table.insert(deckParts, part)
			end
		end
	end

	local function cancelDeckTweens()
		for _, tween in deckTweens do
			tween:Cancel()
		end
		deckTweens = {}
	end

	local function breakDeck()
		if deckBroken or activeTrialId ~= "trial-two" then
			return
		end
		if #deckParts == 0 then
			refreshDeckParts()
		end
		deckBroken = true
		cancelDeckTweens()
		local fade = TrialData.TrialTwo.Gap.FadeSeconds
		for _, part in deckParts do
			if part.Parent ~= nil then
				local tween = Ease.tween(part, fade, { Transparency = 1 }, "quad", "out")
				table.insert(deckTweens, tween)
			end
		end
		-- Round 55: dust and the settling gold deck light ride the same break.
		if startBreakFx then
			startBreakFx()
		end
	end

	-- A fresh Trial Two run clears the fade state. The server puts the four
	-- parts back to opaque on the same start.
	local function restoreDeck()
		cancelDeckTweens()
		deckBroken = false
		breakLit = false
		breakStart = -1
		deckPulseStart = -1
		deckSettled = false
		if deckLight and deckLight.Brightness > 0 then
			deckLight.Brightness = 0
		end
		for _, part in deckParts do
			if part.Parent ~= nil and part.Transparency ~= 0 then
				part.Transparency = 0
			end
		end
	end

	-- Switching trial swaps the set folder; drop any cached parts from the other set.
	local function setActiveTrial(trialId: string?, roomId: number?)
		local id = trialId or "trial-one"
		local rid = if roomId ~= nil then roomId else activeRoomId
		if id ~= activeTrialId or rid ~= activeRoomId then
			restoreDeck()
			deckParts = {}
			restoreLamps()
			lampStates = {}
			restoreWarmLamps()
			warmLamps = {}
			if fillPart then
				fillPart:Destroy()
				fillPart = nil
			end
			gutterActive = false
			clearStunRings()
			clearWardenAuras()
			stopCombatFx()
			loamSteps = {}
			activeTrialId = id
			activeRoomId = rid
			flareCore = nil
			flareZone = nil
			flareLight = nil
			deckLight = nil
			if id == "trial-two" then
				refreshLampStates()
				refreshDeckParts()
			end
		end
	end

	local function refreshFlareParts()
		if flareCore == nil or flareCore.Parent == nil then
			flareCore = findSetPart("FlareCore", activeRoomId)
		end
		if flareZone == nil or flareZone.Parent == nil then
			flareZone = findSetPart("FlareZone", activeRoomId)
		end
		if flareLight == nil or flareLight.Parent == nil then
			flareLight = findFlareLight(activeRoomId)
		end
	end

	-- Round 48: the hurt bearing tick. The server sends the flat unit vector from
	-- the Bearer toward the attacker; it is turned into a screen angle against
	-- the camera look and pinned near the viewport edge.
	local function showHurtBearing(data: Net.TrialSnapshot)
		local hx = if typeof(data.hurtX) == "number" then data.hurtX else nil
		local hz = if typeof(data.hurtZ) == "number" then data.hurtZ else nil
		if hx == nil or hz == nil or (hx == 0 and hz == 0) then
			return
		end
		local camera = workspace.CurrentCamera
		local look = if camera then camera.CFrame.LookVector else Vector3.new(0, 0, -1)
		local fx, fz = look.X, look.Z
		local fl = math.sqrt(fx * fx + fz * fz)
		if fl < 0.01 then
			fx, fz = 0, -1
		else
			fx, fz = fx / fl, fz / fl
		end
		local rx, rz = -fz, fx
		local rightPart = hx * rx + hz * rz
		local aheadPart = hx * fx + hz * fz
		local angle = math.atan2(rightPart, aheadPart)
		local viewport = if camera then camera.ViewportSize else Vector2.new(1280, 720)
		local halfW = math.max(160, viewport.X * 0.5)
		local halfH = math.max(120, viewport.Y * 0.5)
		local sinA, cosA = math.sin(angle), math.cos(angle)
		local across = if math.abs(sinA) > 1e-4 then (halfW * 0.86) / math.abs(sinA) else math.huge
		local down = if math.abs(cosA) > 1e-4 then (halfH * 0.80) / math.abs(cosA) else math.huge
		local edge = math.min(across, down)
		hurtTick.Position = UDim2.new(0.5, sinA * edge, 0.5, -cosA * edge)
		hurtTick.Rotation = math.deg(angle)
		hurtTick.BackgroundTransparency = 0.1
		hurtTick.Visible = true
		hurtTickUntil = os.clock() + HURT_TICK_SECONDS
	end

	-- Round 48 frame budget: overlay writes are guarded by their last value, so
	-- an idle frame touches no overlay property while nothing is fading.
	local cVig = -1
	local cDesat = -1
	local cFlash = -1
	local cFrozen = false
	local cFlashOn = false
	local cGold = -1
	local cCounter = -1

	local function updateOverlay(sample: TrialFeedback.Sample)
		local vignetteNow = sample.vignette * qualityScale
		if vignetteNow ~= cVig then
			cVig = vignetteNow
			if vignetteNow > 0.01 then
				local alpha = 1 - 0.8 * vignetteNow
				for _, edge in edges do
					edge.Visible = true
					edge.BackgroundTransparency = alpha
				end
			else
				for _, edge in edges do
					edge.Visible = false
					edge.BackgroundTransparency = 1
				end
			end
		end

		local desatNow = sample.desat * qualityScale
		if desatNow ~= cDesat then
			cDesat = desatNow
			local on = desatNow > 0.01
			if desat.Enabled ~= on then
				desat.Enabled = on
			end
			desat.Saturation = -FB.HurtDesatAmount * desatNow
		end

		local flashOn = sample.flash > 0.01 and flash.Adornee ~= nil
		if sample.flash ~= cFlash or sample.frozen ~= cFrozen or flashOn ~= cFlashOn then
			cFlash = sample.flash
			cFrozen = sample.frozen
			cFlashOn = flashOn
			if flashOn then
				flash.Enabled = true
				flash.FillTransparency = if sample.frozen then 0 else 1 - 0.92 * sample.flash
				flash.OutlineTransparency = 1
			else
				flash.Enabled = false
				flash.FillTransparency = 1
			end
		end

		if sample.goldFlash ~= cGold then
			cGold = sample.goldFlash
			local show = sample.goldFlash > 0.01
			if goldFlash.Visible ~= show then
				goldFlash.Visible = show
			end
			goldFlash.BackgroundTransparency = 1 - 0.24 * sample.goldFlash * qualityScale
		end

		-- Round 116 CMB-02: a small ring shrinks in on a counter hit, then fades.
		if sample.counterFlash ~= cCounter then
			cCounter = sample.counterFlash
			local show = sample.counterFlash > 0.01
			if counterMark.Visible ~= show then
				counterMark.Visible = show
			end
			if show then
				local size = math.floor(64 + 28 * (1 - sample.counterFlash) + 0.5)
				counterMark.Size = UDim2.fromOffset(size, size)
				counterStroke.Transparency = 1 - 0.85 * sample.counterFlash
				counterDot.BackgroundTransparency = 1 - sample.counterFlash
			end
		end

		if hurtTick.Visible then
			local left = hurtTickUntil - os.clock()
			if left <= 0 then
				hurtTick.Visible = false
			else
				hurtTick.BackgroundTransparency = 1 - 0.9 * math.clamp(left / HURT_TICK_SECONDS, 0, 1)
			end
		end

		if sample.flareActive then
			refreshFlareParts()
			if flareCore and flareLight and flareZone then
				local core = sample.flareCore
				local grow = FX.Flare.CoreStart + (1 - core) * FX.Flare.CoreGrow
				flareCore.Size = Vector3.new(grow, grow, grow)
				flareCore.Transparency = 1 - core
				flareLight.Brightness = TrialData.Flare.LightKick * sample.flareLight * qualityScale
				-- Round 55: real light falloff. The pool is widest at the burst and
				-- shrinks as the brightness fades, so the carriage or span dims from
				-- the edges in, not just darker in place.
				flareLight.Range = FX.Flare.LightRangeIdle
					+ (FX.Flare.LightRangeKick - FX.Flare.LightRangeIdle) * sample.flareLight * qualityScale
				-- Round 55: the floor zone opens as a shock ring from the centre out
				-- to the stun radius, then holds while the stun lasts. Size is only
				-- written while it expands.
				local open = math.clamp(sample.flareElapsed / FX.Flare.ShockSeconds, 0, 1)
				open = 1 - (1 - open) * (1 - open)
				if open ~= zoneOpen then
					zoneOpen = open
					local radius = if activeTrialId == "trial-two"
						then TrialData.TrialTwo.Flare.Radius
						else TrialData.Flare.Radius
					local span = radius * 2 * (FX.Flare.ZoneStart + (1 - FX.Flare.ZoneStart) * open)
					-- Round 94: the floor zone is a small pool at the flare, not a 30-stud disc
					-- that repaints the platform. Stun radius (span) is unchanged.
					local pool = math.min(span, 12)
					flareZone.Size = Vector3.new(0.06, pool, pool)
				end
				-- Round 95: the pool fades out within a second like light, not a painted disc.
				flareZone.Transparency = 1
					- 0.5 * qualityScale * sample.flareZone * math.clamp(1 - sample.flareElapsed / 0.9, 0, 1)
			end
		else
			if flareCore and flareCore.Transparency < 1 then
				flareCore.Transparency = 1
			end
			if flareLight and flareLight.Brightness > 0 then
				flareLight.Brightness = 0
				flareLight.Range = FX.Flare.LightRangeIdle
			end
			if flareZone and flareZone.Transparency < 1 then
				flareZone.Transparency = 1
			end
		end
	end

	-- Round 104: Cold tint state, written only when the tint moves.
	local coldRatio = 0
	local coldDraining = false
	local cCold = -1

	-- Round 48 frame budget: low health edges only write when the pulse moves.
	local cLow = 0

	local function updateLowHealth()
		local low = 0
		if lowHealth and clockPhase == "Active" then
			local depth = math.clamp((LOW_HEALTH_RATIO - healthRatio) / LOW_HEALTH_RATIO, 0, 1)
			low = (0.3 + 0.35 * depth + 0.09 * math.sin(elapsedFx * 5.2)) * qualityScale
		end
		if low <= 0.01 then
			if cLow ~= 0 then
				cLow = 0
				for _, edge in lowEdges do
					edge.Visible = false
					edge.BackgroundTransparency = 1
				end
			end
			return
		end
		local rounded = math.floor(low * 40 + 0.5) / 40
		if rounded ~= cLow then
			cLow = rounded
			local alpha = 1 - math.clamp(low, 0, 0.85)
			for _, edge in lowEdges do
				edge.Visible = true
				edge.BackgroundTransparency = alpha
			end
		end
	end

	local function updateCold()
		local level = 0
		if activeTrialId == "trial-three" and clockPhase == "Active" and coldRatio > 0.001 then
			if coldDraining then
				-- Strong tint while the dark takes health.
				level = 0.62 + 0.06 * math.sin(elapsedFx * 6.0)
			else
				-- Builds through the 3 second grace so it shows before health drops.
				level = 0.16 + 0.32 * coldRatio + 0.03 * math.sin(elapsedFx * 5.0)
			end
		end
		local rounded = math.floor(level * 50 + 0.5) / 50
		if rounded == cCold then
			return
		end
		cCold = rounded
		if rounded <= 0.001 then
			for _, edge in coldEdges do
				edge.Visible = false
				edge.BackgroundTransparency = 1
			end
			return
		end
		local alpha = 1 - math.clamp(rounded, 0, 0.85)
		for _, edge in coldEdges do
			edge.Visible = true
			edge.BackgroundTransparency = alpha
		end
	end

	-- The shed lamps flicker before their wave lands, then go dark in order.
	local function updateLamps()
		if activeTrialId ~= "trial-two" or clockPhase ~= "Active" then
			return
		end
		if #lampStates == 0 then
			refreshLampStates()
		end
		local waves = TrialData.TrialTwo.Waves
		local total = TrialData.TrialTwo.Clock.Seconds
		local elapsedTrial = total - clockSeconds
		for index, lamp in lampStates do
			local deathAt = math.huge
			local wave = waves[index]
			if wave ~= nil then
				deathAt = wave.at
			end
			local toDeath = deathAt - elapsedTrial
			if toDeath <= 0 then
				lamp.light.Brightness = 0
				lamp.part.Transparency = 0.86
			elseif toDeath <= LAMP_FLICKER_SECONDS then
				local flick = 0.35 + 0.65 * math.abs(math.sin(elapsedFx * 41 + index * 1.9))
				lamp.light.Brightness = lamp.baseBrightness * flick * 0.7
				lamp.part.Transparency = math.min(0.85, lamp.baseTransparency + 0.45 * (1 - flick))
			else
				local ripple = 0.93 + 0.07 * math.sin(elapsedFx * 19 + index * 2.2)
				lamp.light.Brightness = lamp.baseBrightness * ripple
				lamp.part.Transparency = lamp.baseTransparency
			end
		end
	end

	-- Close call: the warm lamps dip and stutter, then climb back to full over
	-- GUTTER_SECONDS. Base values are put back exactly when the beat ends.
	local function updateWarmLamps()
		if not gutterActive then
			return
		end
		local since = elapsedFx - gutterStart
		if activeTrialId ~= "trial-one" or clockPhase ~= "Active" or since >= GUTTER_SECONDS then
			gutterActive = false
			restoreWarmLamps()
			return
		end
		if #warmLamps == 0 then
			refreshWarmLamps()
		end
		for index, lamp in warmLamps do
			local recovery = math.clamp(since / GUTTER_SECONDS, 0, 1)
			local stutter = 0.5 + 0.5 * math.abs(math.sin(elapsedFx * 18 + index * 2.1))
			local level = (0.18 + 0.82 * recovery) * (0.35 + 0.65 * stutter)
			if lamp.light.Parent ~= nil then
				lamp.light.Brightness = lamp.baseBrightness * level
			end
			if lamp.part.Parent ~= nil then
				lamp.part.Transparency = math.clamp(lamp.baseTransparency + (1 - level) * 0.35, 0, 1)
			end
		end
	end

	local function spawnPuff(pos: Vector3, life: number, grow: number, tint: Color3)
		if #dustPool == 0 then
			return
		end
		dustIndex = dustIndex % #dustPool + 1
		local puff = dustPool[dustIndex]
		puff.pos = pos
		puff.age = 0
		puff.life = life
		puff.grow = grow
		puff.active = true
		puff.part.Size = Vector3.new(0.9 * grow, 0.14, 0.9 * grow)
		puff.part.Color = tint
		puff.part.CFrame = CFrame.new(pos)
		puff.part.Transparency = 0.4
	end

	local function spawnDust(pos: Vector3)
		spawnPuff(pos, DUST_LIFE, 1, Color3.fromRGB(150, 156, 168))
	end

	-- Kill burst: three warm puffs kicked up around the hit point, using the same
	-- pool as the Loam footfall dust so the frame cost stays flat.
	local function spawnBurst(x: number, y: number, z: number)
		for index, offset in { Vector3.new(0, 0, 0), Vector3.new(0.6, 0.2, 0.35), Vector3.new(-0.5, 0.2, -0.4) } do
			spawnPuff(
				Vector3.new(x, math.max(0.1, y), z) + offset,
				DUST_LIFE,
				1.25 - index * 0.12,
				if index == 1 then Color3.fromRGB(255, 214, 140) else Color3.fromRGB(220, 200, 166)
			)
		end
	end

	-- Round 55: gold spark and flash orb spawns (pooled, client only).
	local function spawnSpark(pos: Vector3, dir: Vector3, speed: number, size: number)
		sparkIndex = sparkIndex % SPARK_POOL_SIZE + 1
		local spark = sparkPool[sparkIndex]
		local unit = if dir.Magnitude > 0.01 then dir.Unit else Vector3.new(0, 1, 0)
		spark.active = true
		spark.age = 0
		spark.life = FX.Hit.SparkLife
		spark.pos = pos
		spark.vel = unit * speed
		spark.size = size
		spark.part.Size = Vector3.new(size, size, size)
		spark.part.CFrame = CFrame.new(pos)
		spark.part.Transparency = 0.05
	end

	local function spawnOrb(from: Vector3, to: Vector3, life: number, size0: number, size1: number, tint: Color3)
		orbIndex = orbIndex % ORB_POOL_SIZE + 1
		local orb = orbPool[orbIndex]
		orb.active = true
		orb.age = 0
		orb.life = life
		orb.from = from
		orb.to = to
		orb.size0 = size0
		orb.size1 = size1
		orb.part.Color = tint
		orb.part.Size = Vector3.new(size0, size0, size0)
		orb.part.CFrame = CFrame.new(from)
		orb.part.Transparency = 0.05
	end

	local function bearerRoot(): BasePart?
		local character = Players.LocalPlayer.Character
		if character == nil then
			return nil
		end
		local root = character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			return root
		end
		return nil
	end

	-- Round 56: the real tool tip in the Bearer's hand (baton, iron baton or
	-- hook). The hand rig is a client-only folder; when it is hidden, fall back
	-- to a point in front of the chest so a missing rig never breaks the swing.
	local function batonTip(root: BasePart): Vector3
		local rig = workspace:FindFirstChild("TrialHandRig")
		if rig ~= nil then
			local tool: Instance? = rig:FindFirstChild("HandBaton")
			if tool == nil or not tool:IsA("BasePart") or tool.Transparency > 0.6 then
				local hook = rig:FindFirstChild("HandHookShaft")
				if hook ~= nil and hook:IsA("BasePart") and hook.Transparency <= 0.6 then
					tool = hook
				end
			end
			if tool ~= nil and tool:IsA("BasePart") and tool.Transparency <= 0.6 then
				local half = tool.Size.X * 0.5 - 0.08
				return tool.CFrame:PointToWorldSpace(Vector3.new(half, 0, 0))
			end
		end
		local fwd = root.CFrame.LookVector
		return root.Position + Vector3.new(fwd.X * 2.2, 0.75, fwd.Z * 2.2)
	end

	local function arcTrailPoint(atAge: number): Vector3
		local n = #arcTrailPos
		if n == 0 then
			return arcTipLast
		end
		if atAge <= arcTrailAge[1] then
			return arcTrailPos[1]
		end
		for i = 1, n - 1 do
			local a0 = arcTrailAge[i]
			local a1 = arcTrailAge[i + 1]
			if atAge <= a1 and a0 > a1 then
				local f = math.clamp((atAge - a0) / (a1 - a0), 0, 1)
				return arcTrailPos[i]:Lerp(arcTrailPos[i + 1], f)
			end
		end
		return arcTrailPos[n]
	end

	-- Round 55/56: gold arc for each baton swing, now a trail of the baton tip.
	-- Blade 1 hugs the tip now, blade 2 trails 0.04 s behind, blade 3 another
	-- 0.04 s behind that, so the three blades read as one crescent drawn by the
	-- weapon itself (swing 1 forehand, swing 2 backhand, swing 3 overhead).
	local function startArc(swingIndex: number)
		if not cameraKickEnabled then
			return
		end
		local root = bearerRoot()
		if root == nil then
			return
		end
		local idx = math.clamp(math.floor(swingIndex), 1, 3)
		local seconds = FX.Hit.ArcSeconds[idx]
		table.clear(arcTrailPos)
		table.clear(arcTrailAge)
		arcTipLast = batonTip(root)
		table.insert(arcTrailPos, 1, arcTipLast)
		table.insert(arcTrailAge, 1, 0)
		for order = 1, ARC_POOL_SIZE do
			arcIndex = arcIndex % ARC_POOL_SIZE + 1
			local blade = arcPool[arcIndex]
			blade.active = true
			blade.age = 0
			blade.seconds = seconds + order * 0.06
			blade.order = order
			blade.part.Size = Vector3.new(FX.Hit.ArcBladeWidth, FX.Hit.ArcBladeThick, 0.3)
			blade.part.Color = if order == 1
				then Color3.fromRGB(255, 244, 214)
				elseif order == 2 then Color3.fromRGB(255, 214, 130)
				else Color3.fromRGB(255, 190, 100)
			blade.part.Transparency = 0.05
			-- Round 57: seat the blade on the tip the moment it goes active. Before
			-- this it kept its parked CFrame at world (0, -30, 0) for one frame,
			-- which read 33 to 35 studs from the tip in the round 56 sampler.
			blade.part.Size = Vector3.new(FX.Hit.ArcBladeWidth, FX.Hit.ArcBladeThick, 0.24)
			blade.part.CFrame = CFrame.new(arcTipLast)
		end
	end

	-- Round 55: impact flash and sparks. The spark count and flash size climb
	-- with the swing: swing 1 two sparks, swing 2 three, swing 3 six, kill eight.
	-- Reduce Motion (cameraKickEnabled false) drops the orb and halves the sparks.
	local function impactFx(x: number, y: number, z: number, swingIndex: number, kill: boolean)
		local idx = math.clamp(math.floor(swingIndex), 1, 3)
		local point = Vector3.new(x, y + 0.35, z)
		local scale = if kill then FX.Hit.KillOrbScale else FX.Hit.OrbScale[idx]
		local count = if kill then FX.Hit.KillSparks else FX.Hit.Sparks[idx]
		if qualityScale < 0.99 then
			count = math.max(1, math.floor(count * (0.35 + 0.65 * qualityScale) + 0.5))
		end
		if cameraKickEnabled then
			spawnOrb(
				point,
				point,
				FX.Hit.OrbLife,
				0.3 * scale,
				1.5 * scale,
				if kill then Color3.fromRGB(255, 244, 214) else Color3.fromRGB(255, 226, 160)
			)
		else
			count = math.max(1, math.floor(count * 0.5))
		end
		for i = 1, count do
			local dir = SPARK_DIRS[(i + idx * 3) % #SPARK_DIRS + 1]
			spawnSpark(point, dir, FX.Hit.SparkSpeed * (0.75 + 0.07 * (i % 4)), 0.13 + 0.02 * (i % 3))
		end
	end

	-- Round 55: the one flare gift landing on the Bearer (Warden core cut). A
	-- gold mote drops from above to the chest, then four sparks burst there and
	-- the low gold screen pulse answers. No new HUD, no text.
	local function flareGiftFx()
		local root = bearerRoot()
		if root == nil then
			return
		end
		local chest = root.Position + Vector3.new(0, 0.4, 0)
		spawnOrb(chest + Vector3.new(0, 2.6, 0), chest, FX.Warden.GiftSeconds, 0.55, 0.3, Color3.fromRGB(255, 226, 160))
		giftBurstAt = elapsedFx + FX.Warden.GiftSeconds
		giftBurstPos = chest
		if cameraKickEnabled then
			giftLeft = FX.Warden.GiftSeconds
			giftSpan = FX.Warden.GiftSeconds
		end
	end

	-- Round 55: the Warden core cut. A white-gold burst at the cut point, warm
	-- puffs off the deck, the low gold screen pulse and the gift landing.
	local function coreCutFx(x: number, y: number, z: number)
		local point = Vector3.new(x, y + 0.4, z)
		spawnOrb(point, point, 0.32, 0.6, FX.Warden.CoreOrbScale, Color3.fromRGB(255, 244, 214))
		for i = 1, FX.Warden.CoreSparks do
			local dir = SPARK_DIRS[(i * 5) % #SPARK_DIRS + 1]
			spawnSpark(point, dir, FX.Hit.SparkSpeed * (0.9 + 0.05 * (i % 3)), 0.15 + 0.02 * (i % 2))
		end
		spawnPuff(Vector3.new(x, 0.25, z), 0.9, 1.7, Color3.fromRGB(196, 180, 152))
		spawnPuff(Vector3.new(x + 0.7, 0.25, z - 0.4), 0.9, 1.4, Color3.fromRGB(196, 180, 152))
		if cameraKickEnabled then
			giftLeft = 0.6
			giftSpan = 0.6
		end
		flareGiftFx()
	end

	-- Round 55: Warden presence on spawn. A gold outline shell that stays on the
	-- Warden, a ring of dust at its feet, upward gold sparks, a white-gold orb
	-- at its chest and a gold pulse from the deck light.
	local function wardenSpawnFx(model: Model)
		if wardenSeen[model] then
			return
		end
		wardenSeen[model] = true
		local aura = Instance.new("Highlight")
		aura.Name = "WardenAura"
		aura.FillColor = Color3.fromRGB(255, 196, 104)
		aura.FillTransparency = FX.Warden.AuraFill
		aura.OutlineColor = Color3.fromRGB(255, 176, 88)
		aura.OutlineTransparency = FX.Warden.AuraOutline
		aura.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		aura.Adornee = model
		aura.Parent = model
		table.insert(wardenAuras, aura)
		local pos = model:GetPivot().Position
		for i = 0, 2 do
			local ang = i * 2.094
			spawnPuff(
				Vector3.new(pos.X + math.cos(ang) * 1.5, 0.22, pos.Z + math.sin(ang) * 1.5),
				1.0,
				1.6,
				Color3.fromRGB(170, 162, 150)
			)
		end
		local chest = pos + Vector3.new(0, 1.5, 0)
		for i = 1, FX.Warden.SpawnSparks do
			local dir = SPARK_DIRS[(i * 5) % #SPARK_DIRS + 1] + Vector3.new(0, 0.45, 0)
			spawnSpark(chest, dir, FX.Hit.SparkSpeed * 0.9, 0.15)
		end
		if cameraKickEnabled then
			spawnOrb(chest, chest, 0.3, 0.5, 2.1, Color3.fromRGB(255, 190, 100))
		end
		deckPulseStart = elapsedFx
	end

	-- Round 55: the 150 s span break. Dust lifts off the near deck and the deck
	-- light rises fast then settles warm over the far deck. One shot.
	startBreakFx = function()
		if activeTrialId ~= "trial-two" then
			return
		end
		local set = setFolder(activeRoomId)
		local ox = if set then tonumber(set:GetAttribute("RoomOriginX")) or 0 else 0
		local oy = if set then tonumber(set:GetAttribute("RoomOriginY")) or 0 else 0
		local oz = if set then tonumber(set:GetAttribute("RoomOriginZ")) or 0 else 0
		local count = FX.Break.DustCount
		for i = 1, count do
			local f = (i - 0.5) / count
			local pos = Vector3.new(ox - 11 + 24 * f, oy + 0.25 + 0.2 * (i % 2), oz + 1.2 + (i * 5) % 11)
			spawnPuff(
				pos,
				FX.Break.DustLife * (0.85 + 0.1 * (i % 3)),
				1.7 + 0.25 * (i % 2),
				Color3.fromRGB(196, 180, 152)
			)
		end
		deckPulseStart = -1
		breakStart = elapsedFx
		breakLit = true
	end

	local function updateDust(dt: number, allowSpawn: boolean)
		if allowSpawn then
			local set = setFolder(activeRoomId)
			if set == nil then
				loamSteps = {}
				loamModels = {}
			else
				if os.clock() >= loamScanAt then
					loamScanAt = os.clock() + 0.5
					local found: { Model } = {}
					for _, child in set:GetChildren() do
						if child:IsA("Model") and string.match(child.Name, "^Loam%d+$") ~= nil then
							local loam = child :: Model
							table.insert(found, loam)
							-- Round 55: the server flags the Warden on its model.
							if loam:GetAttribute("Warden") == true and not wardenSeen[loam] then
								wardenSpawnFx(loam)
							end
						end
					end
					loamModels = found
				end
				local alive: { [Model]: boolean } = {}
				for _, model in loamModels do
					if model.Parent ~= nil then
						alive[model] = true
						local pos = model:GetPivot().Position
						local step = loamSteps[model]
						if step == nil then
							step = { anchor = pos, side = 1 }
							loamSteps[model] = step
						else
							local dx = pos.X - step.anchor.X
							local dz = pos.Z - step.anchor.Z
							local dist = math.sqrt(dx * dx + dz * dz)
							if dist >= DUST_STEP_STUDS then
								local dirX = dx / dist
								local dirZ = dz / dist
								local side = step.side * 0.45
								spawnDust(
									Vector3.new(
										pos.X - dirX * 0.2 - dirZ * side,
										0.09,
										pos.Z - dirZ * 0.2 + dirX * side
									)
								)
								step.anchor = pos
								step.side = -step.side
							end
						end
					end
				end
				for model in loamSteps do
					if not alive[model] then
						loamSteps[model] = nil
					end
				end
			end
		end
		for _, puff in dustPool do
			if puff.active then
				puff.age += dt
				local t = puff.age / puff.life
				if t >= 1 then
					puff.active = false
					puff.part.Transparency = 1
					puff.part.Size = Vector3.new(0.2, 0.2, 0.2)
				else
					local grow = (0.9 + t * 1.9) * puff.grow
					puff.part.Size = Vector3.new(grow, 0.14 + t * 0.2, grow)
					puff.part.CFrame = CFrame.new(puff.pos + Vector3.new(0, t * 0.25 * puff.grow, 0))
					puff.part.Transparency = 0.34 + t * 0.66
				end
			end
		end
	end

	-- Round 55: advance the pooled combat FX, the gift pulse, the deck light
	-- (break settle and Warden pulse) and the delayed gift sparks. Every loop
	-- skips inactive entries with one boolean test and writes nothing.
	local function updateFx(dt: number)
		-- Round 57: pre-warm the flare light and core for the first 0.15 s of a
		-- trial, so the renderer builds the flare light path during the fade-in
		-- instead of 1.0 s after the first flare fires (the 33 ms+ early frame
		-- rounds 53 to 56 could not name).
		if prewarmUntil > 0 then
			if elapsedFx < prewarmUntil then
				if flareLight then
					flareLight.Brightness = 0.06
					flareLight.Range = 12
				end
				if flareCore then
					flareCore.Transparency = 0.92
				end
			else
				if flareLight and flareLight.Brightness > 0 and flareLight.Brightness <= 0.07 then
					flareLight.Brightness = 0
					flareLight.Range = FX.Flare.LightRangeIdle
				end
				if flareCore and flareCore.Transparency > 0.85 and flareCore.Transparency < 1 then
					flareCore.Transparency = 1
				end
				prewarmUntil = -1
			end
		end
		-- Round 56: sample the baton tip first, then place each blade on its own
		-- slice of the trail (newest at the tip, older slices fade out behind).
		local anyArc = false
		for _, blade in arcPool do
			if blade.active then
				anyArc = true
				break
			end
		end
		if anyArc then
			local root = bearerRoot()
			if root ~= nil then
				arcTipLast = batonTip(root)
			end
			table.insert(arcTrailPos, 1, arcTipLast)
			table.insert(arcTrailAge, 1, 0)
			for i = 2, #arcTrailAge do
				arcTrailAge[i] += dt
			end
			while #arcTrailAge > 2 and arcTrailAge[#arcTrailAge] > 0.6 do
				table.remove(arcTrailAge)
				table.remove(arcTrailPos)
			end
		end
		for _, blade in arcPool do
			if blade.active then
				blade.age += dt
				local t = blade.age / blade.seconds
				if t >= 1 then
					blade.active = false
					blade.part.Transparency = 1
					blade.part.CFrame = CFrame.new(0, -30, 0)
				else
					local trail = math.max(0, t - (blade.order - 1) * 0.14)
					local step = 1 - (1 - trail) * (1 - trail)
					local lag = (blade.order - 1) * FX.Hit.ArcLag
					local span = FX.Hit.ArcTrailSpan * (0.75 + 0.35 * step)
					local tip = arcTrailPoint(lag)
					local tail = arcTrailPoint(lag + span)
					local diff = tip - tail
					local len = diff.Magnitude
					if len >= 0.04 then
						local mid = (tip + tail) * 0.5
						blade.part.Size =
							Vector3.new(FX.Hit.ArcBladeWidth, FX.Hit.ArcBladeThick, math.max(0.24, len + 0.06))
						blade.part.CFrame = CFrame.lookAt(mid, mid + diff)
					end
					local fade = math.clamp((t - 0.55) / 0.45, 0, 1)
					blade.part.Transparency = 1 - (1 - fade) * (1.05 - blade.order * 0.2)
				end
			end
		end
		for _, spark in sparkPool do
			if spark.active then
				spark.age += dt
				local t = spark.age / spark.life
				if t >= 1 then
					spark.active = false
					spark.part.Transparency = 1
					spark.part.CFrame = CFrame.new(0, -30, 0)
				else
					spark.vel += Vector3.new(0, -16 * dt, 0)
					spark.pos += spark.vel * dt
					local s = spark.size * (1 - 0.7 * t)
					spark.part.Size = Vector3.new(s, s, s)
					spark.part.CFrame = CFrame.new(spark.pos)
					spark.part.Transparency = t * t
				end
			end
		end
		for _, orb in orbPool do
			if orb.active then
				orb.age += dt
				local t = orb.age / orb.life
				if t >= 1 then
					orb.active = false
					orb.part.Transparency = 1
					orb.part.CFrame = CFrame.new(0, -30, 0)
				else
					local ease = 1 - (1 - t) * (1 - t)
					local size = orb.size0 + (orb.size1 - orb.size0) * ease
					orb.part.Size = Vector3.new(size, size, size)
					orb.part.CFrame = CFrame.new(orb.from + (orb.to - orb.from) * ease)
					orb.part.Transparency = if t < 0.35
						then 0.05 + 0.25 * (t / 0.35)
						else 0.3 + 0.7 * ((t - 0.35) / 0.65)
				end
			end
		end
		if giftBurstAt >= 0 and elapsedFx >= giftBurstAt then
			giftBurstAt = -1
			for i = 1, FX.Warden.GiftSparks do
				local dir = SPARK_DIRS[(i * 2 + 1) % #SPARK_DIRS + 1]
				spawnSpark(giftBurstPos, dir, FX.Hit.SparkSpeed * 0.7, 0.13)
			end
		end
		if giftLeft > 0 then
			giftLeft = math.max(0, giftLeft - dt)
			if giftLeft > 0.01 then
				local k = giftLeft / giftSpan
				giftPlate.Visible = true
				giftPlate.BackgroundTransparency = 1 - FX.Warden.GiftFlash * k * k * qualityScale
			else
				giftLeft = 0
				giftPlate.Visible = false
				giftPlate.BackgroundTransparency = 1
			end
		end
		if breakLit or deckPulseStart >= 0 then
			if deckLight == nil or deckLight.Parent == nil then
				deckLight = findDeckLight(activeRoomId)
			end
		end
		if breakLit then
			local fx = FX.Break
			local e = elapsedFx - breakStart
			if deckLight == nil then
				breakLit = false
			elseif e < 0.35 then
				deckLight.Brightness = fx.LightPeak * (e / 0.35)
			else
				local k = math.clamp((e - 0.35) / (fx.LightSeconds - 0.35), 0, 1)
				deckLight.Brightness = fx.LightSettle + (fx.LightPeak - fx.LightSettle) * (1 - k) * (1 - k)
				if k >= 1 then
					breakLit = false
					deckSettled = true
					deckLight.Brightness = fx.LightSettle
				end
			end
		end
		if deckPulseStart >= 0 and not breakLit then
			local w = FX.Warden
			local e = elapsedFx - deckPulseStart
			if deckLight == nil or e > w.LightSeconds then
				deckPulseStart = -1
				if deckLight ~= nil then
					deckLight.Brightness = if deckSettled then FX.Break.LightSettle else 0
				end
			else
				local attack = math.clamp(e / 0.18, 0, 1)
				local decay = 1 - math.clamp((e - 0.18) / (w.LightSeconds - 0.18), 0, 1)
				deckLight.Brightness = w.LightPeak * attack * decay * decay
			end
		end
	end

	local function spawnDamage(data: Net.TrialSnapshot, kill: boolean, counter: boolean)
		-- Same server rule: Iron Baton 15, Coupling Hook 13, plain baton 10, and
		-- round 47 swing 3 deals double. Round 116: a counter hit applies the
		-- server's counter multiplier and reads as a gold numbered mark.
		local base = TrialLogic.weaponDamage(data.ironBaton == true, data.hasHook == true)
		local swingIndex = if typeof(data.swing) == "number" then data.swing else 1
		local amount = if counter
			then TrialLogic.counterDamage(base, swingIndex)
			else TrialLogic.swingDamage(base, swingIndex)
		local wx = if typeof(data.hitX) == "number" then data.hitX else 0
		local wy = if typeof(data.hitY) == "number" then data.hitY else 1
		local wz = if typeof(data.hitZ) == "number" then data.hitZ else 0
		damageIndex = damageIndex % #damagePool + 1
		local entry = damagePool[damageIndex]
		entry.world = Vector3.new(wx, wy + 1.3, wz)
		entry.age = 0
		entry.active = true
		local function formulaText(value: number): string
			if math.abs(value - math.floor(value + 0.5)) < 0.0001 then
				return tostring(math.floor(value + 0.5))
			end
			return string.format("%.1f", value)
		end
		entry.label.Text = if counter then formulaText(amount) .. "!" else tostring(amount)
		entry.label.TextColor3 = if counter
			then Color3.fromRGB(255, 232, 150)
			elseif kill then Color3.fromRGB(255, 200, 87)
			else Color3.fromRGB(244, 246, 250)
		entry.label.TextTransparency = 0
		entry.label.Position = UDim2.fromOffset(-200, -200)
		entry.label.Visible = false
	end

	local function updateDamage(dt: number)
		local camera = workspace.CurrentCamera
		for _, entry in damagePool do
			if entry.active then
				entry.age += dt
				local t = entry.age / DAMAGE_LIFE
				if t >= 1 then
					entry.active = false
					entry.label.Visible = false
					entry.label.TextTransparency = 1
				else
					local shown = false
					if camera ~= nil then
						local worldPoint = entry.world + Vector3.new(0, t * 2.0, 0)
						local ok, screenPos = pcall(function()
							return camera:WorldToViewportPoint(worldPoint)
						end)
						if ok and typeof(screenPos) == "Vector3" and screenPos.Z > 0 then
							entry.label.Position = UDim2.fromOffset(screenPos.X, screenPos.Y)
							shown = true
						end
					end
					entry.label.Visible = shown
					entry.label.TextTransparency = math.clamp(t * t, 0, 1)
					entry.label.TextSize = 24 + (1 - math.clamp(t / 0.18, 0, 1)) * 6
				end
			end
		end
	end

	local function updateStunRings(dt: number)
		for index = #stunRings, 1, -1 do
			local ring = stunRings[index]
			ring.remaining -= dt
			if ring.remaining <= 0 or ring.highlight.Parent == nil then
				if ring.highlight.Parent ~= nil then
					ring.highlight:Destroy()
				end
				table.remove(stunRings, index)
			elseif ring.remaining < 0.6 then
				local fade = ring.remaining / 0.6
				ring.highlight.FillTransparency = 1 - 0.34 * fade
				ring.highlight.OutlineTransparency = 1 - 0.9 * fade
			else
				-- Round 55: a strong gold pulse for the whole stun, so every caught
				-- enemy reads as held, not just tinted.
				local pulse = 0.5 + 0.5 * math.sin(elapsedFx * FX.Flare.StunPulseHz + index * 1.3)
				ring.highlight.FillTransparency = 1 - (FX.Flare.StunFill - FX.Flare.StunPulse * pulse)
				ring.highlight.OutlineTransparency = 0.02
			end
		end
	end

	local function addStunRing(model: Model)
		for _, ring in stunRings do
			if ring.model == model and ring.highlight.Parent ~= nil then
				ring.remaining = TrialData.Flare.StunSeconds
				return
			end
		end
		local highlight = Instance.new("Highlight")
		highlight.Name = "FlareStun"
		highlight.FillColor = Color3.fromRGB(255, 214, 130)
		highlight.OutlineColor = Color3.fromRGB(255, 200, 87)
		-- Round 55: the shell lands bright and then pulses in updateStunRings.
		highlight.FillTransparency = 0.12
		highlight.OutlineTransparency = 0
		highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		highlight.Adornee = model
		highlight.Parent = model
		table.insert(stunRings, { model = model, highlight = highlight, remaining = TrialData.Flare.StunSeconds })
	end

	local function showBanner(eventName: string, data: Net.TrialSnapshot)
		if data.phase ~= "Active" then
			return
		end
		local def: any = TrialData.getTrial(data.trialId)
		local title = string.gsub(def.Hud.Wave, "{wave}", tostring(data.wave))
		title = string.gsub(title, "{total}", tostring(data.waveCount))
		local line = data.line
		local seconds = BANNER_SECONDS
		if eventName == TrialData.Events.CloseCall then
			title = "CLOSE CALL"
		elseif eventName == TrialData.Events.FinalWarning then
			title = "FINAL WARNING"
		elseif eventName == TrialData.Events.Hidden and def.Hidden ~= nil then
			-- Round 53: the hidden trial banner draws its own title and line. The
			-- Wave 3 line (which names the Warden) goes to the toast strip instead.
			title = def.Hidden.Title
			line = def.Hidden.Line
			seconds = HIDDEN_BANNER_SECONDS
		end
		local safe = gui.AbsoluteSize
		local rect = TrialLayout.bannerRect(safe.X, safe.Y)
		waveBanner.Position = UDim2.fromOffset(rect.x, rect.y)
		waveBanner.Size = UDim2.fromOffset(rect.w, rect.h)
		bannerTitle.TextSize = TrialLayout.bannerTitleSize(title, rect.w)
		bannerTitle.Text = title
		bannerLine.Text = line
		bannerLine.Visible = line ~= ""
		waveBannerUntil = os.clock() + seconds
		waveBanner.Visible = true
	end

	local unbindCamera: (() -> ())? = nil

	-- Frame offset provider for TrialCamera: the hit and flare kick. It returns
	-- the offset for this frame only; TrialCamera takes it back out before the
	-- default camera runs, so the tilt can never stick (round 5 retry bug).
	local function onRender(dt: number): CFrame
		if not active then
			return CFrame.identity
		end
		elapsedFx += dt
		if waveBanner.Visible and (clockPhase ~= "Active" or os.clock() >= waveBannerUntil) then
			waveBanner.Visible = false
		end
		local sample = TrialFeedback.step(state, dt, cameraKickEnabled)
		local offset = if cameraKickEnabled
			then CFrame.new(sample.kickX, sample.kickY, 0) * CFrame.Angles(
				sample.kickPitch,
				sample.kickYaw,
				sample.kickRoll
			)
			else CFrame.identity
		updateOverlay(sample)
		updateLamps()
		updateWarmLamps()
		updateDust(dt, activeTrialId == "trial-two" and clockPhase == "Active")
		updateFx(dt)
		updateDamage(dt)
		updateStunRings(dt)
		updateLowHealth()
		updateCold()
		return offset
	end

	local effects: Effects

	local function onEvent(eventName: string, data: Net.TrialSnapshot)
		local rid = if typeof(data.roomId) == "number" then data.roomId else activeRoomId
		setActiveTrial(data.trialId, rid)
		if #lampStates == 0 and activeTrialId == "trial-two" then
			refreshLampStates()
		end
		if TrialLogic.isHitEvent(eventName) then
			local kill = eventName == TrialData.Events.Kill
			local counter = eventName == TrialData.Events.Counter or data.counter == true
			local swingIndex = if typeof(data.swing) == "number" then data.swing else 1
			local hx = if typeof(data.hitX) == "number" then data.hitX else 0
			local hy = if typeof(data.hitY) == "number" then data.hitY else 1
			local hz = if typeof(data.hitZ) == "number" then data.hitZ else 0
			TrialFeedback.onHit(state, kill)
			if counter then
				TrialFeedback.onCounter(state)
			end
			-- Round 55: gold swing arc on every connect, then the impact flash
			-- and sparks scaled to the swing. Hitstop timing is not touched.
			startArc(swingIndex)
			local hitModel: Model? = nil
			local id = data.hitId
			if typeof(id) == "number" then
				local model = findSiltModel(id, activeRoomId)
				if model then
					hitModel = model
					flash.Adornee = model
					flash.Enabled = true
					flash.FillTransparency = 0
				end
			end
			spawnDamage(data, kill, counter)
			impactFx(hx, hy, hz, swingIndex, kill)
			if kill then
				spawnBurst(hx, hy, hz)
				-- Round 55: cutting the Warden's core: big burst and the gift.
				if hitModel ~= nil and hitModel:GetAttribute("Warden") == true then
					coreCutFx(hx, hy, hz)
				end
			end
		elseif eventName == TrialData.Events.Swing then
			-- Round 55: the same gold arc plays on a miss.
			startArc(if typeof(data.swing) == "number" then data.swing else 1)
			TrialFeedback.onMiss(state)
		elseif eventName == TrialData.Events.CloseCall or eventName == TrialData.Events.Graze then
			-- A close call or a graze gives a small kick and no flash, like a near miss.
			TrialFeedback.onMiss(state)
		elseif eventName == TrialData.Events.Hurt then
			TrialFeedback.onHurt(state)
			showHurtBearing(data)
		elseif eventName == TrialData.Events.Fail then
			TrialFeedback.onHurt(state)
		elseif eventName == TrialData.Events.CoreCut then
			-- Round 55: a teammate cut the core: the one flare gift lands here.
			flareGiftFx()
		end
		if
			eventName == TrialData.Events.Wave
			or eventName == TrialData.Events.CloseCall
			or eventName == TrialData.Events.FinalWarning
			or eventName == TrialData.Events.Hidden
		then
			showBanner(eventName, data)
		end
		if eventName == TrialData.Events.CloseCall and data.phase == "Active" and activeTrialId == "trial-one" then
			if #warmLamps == 0 then
				refreshWarmLamps()
			end
			if #warmLamps > 0 then
				gutterStart = elapsedFx
				gutterActive = true
			end
		end
	end

	local function onFlare(data: Net.TrialSnapshot)
		local rid = if typeof(data.roomId) == "number" then data.roomId else activeRoomId
		setActiveTrial(data.trialId, rid)
		TrialFeedback.onFlare(state)
		refreshFlareParts()
		zoneOpen = -1
		flash.Adornee = nil
		-- Gold stun rings on every enemy inside the flare radius.
		local fxX = data.fxX
		local fxZ = data.fxZ
		if typeof(fxX) == "number" and typeof(fxZ) == "number" then
			local set = setFolder(activeRoomId)
			if set ~= nil then
				local radius = if activeTrialId == "trial-two"
					then TrialData.TrialTwo.Flare.Radius
					else TrialData.Flare.Radius
				local caught = 0
				for _, child in set:GetChildren() do
					if child:IsA("Model") and isEnemyName(child.Name) then
						local pos = (child :: Model):GetPivot().Position
						local dx = pos.X - fxX
						local dz = pos.Z - fxZ
						if math.sqrt(dx * dx + dz * dz) <= radius then
							addStunRing(child :: Model)
							-- Round 55: two gold sparks fly off each caught enemy as
							-- the stun locks on.
							for s = 1, FX.Flare.CaughtSparks do
								local dir = SPARK_DIRS[(caught * 3 + s * 5) % #SPARK_DIRS + 1]
								spawnSpark(pos + Vector3.new(0, 1.2, 0), dir, FX.Hit.SparkSpeed * 0.75, 0.14)
							end
							caught += 1
						end
					end
				end
			end
		end
	end

	effects = {
		show = function(_self: Effects)
			if active then
				return
			end
			active = true
			gui.Enabled = true
			damageGui.Enabled = true
			cVig = -1
			cDesat = -1
			cFlash = -1
			cFrozen = false
			cFlashOn = false
			cGold = -1
			cLow = 0
			hurtTick.Visible = false
			hurtTickUntil = 0
			refreshFlareParts()
			refreshLampStates()
			refreshDeckParts()
			refreshWarmLamps()
			prewarmUntil = elapsedFx + 0.15
			unbindCamera = TrialCamera.add(onRender)
		end,
		stop = function(_self: Effects)
			if not active then
				return
			end
			active = false
			if unbindCamera then
				unbindCamera()
				unbindCamera = nil
			end
			gui.Enabled = false
			damageGui.Enabled = false
			flash.Enabled = false
			flash.Adornee = nil
			desat.Enabled = false
			goldFlash.Visible = false
			goldFlash.BackgroundTransparency = 1
			hurtTick.Visible = false
			hurtTickUntil = 0
			waveBanner.Visible = false
			waveBannerUntil = 0
			for _, edge in edges do
				edge.Visible = false
				edge.BackgroundTransparency = 1
			end
			for _, edge in lowEdges do
				edge.Visible = false
				edge.BackgroundTransparency = 1
			end
			for _, edge in coldEdges do
				edge.Visible = false
				edge.BackgroundTransparency = 1
			end
			coldRatio = 0
			coldDraining = false
			cCold = -1
			for _, entry in damagePool do
				entry.active = false
				entry.label.Visible = false
				entry.label.TextTransparency = 1
			end
			for _, puff in dustPool do
				puff.active = false
				puff.part.Transparency = 1
				puff.part.Size = Vector3.new(0.2, 0.2, 0.2)
			end
			cancelDeckTweens()
			deckBroken = false
			deckParts = {}
			restoreLamps()
			lampStates = {}
			restoreWarmLamps()
			warmLamps = {}
			if fillPart then
				fillPart:Destroy()
				fillPart = nil
			end
			gutterActive = false
			clearStunRings()
			loamSteps = {}
			lowHealth = false
			healthRatio = 1
			clockPhase = "Idle"
			if flareCore then
				flareCore.Transparency = 1
			end
			if flareLight then
				flareLight.Brightness = 0
			end
			if flareZone then
				flareZone.Transparency = 1
			end
			clearWardenAuras()
			stopCombatFx()
			prewarmUntil = -1
			giftPlate.Visible = false
			giftPlate.BackgroundTransparency = 1
			breakLit = false
			breakStart = -1
			deckPulseStart = -1
			deckSettled = false
			if deckLight and deckLight.Brightness > 0 then
				deckLight.Brightness = 0
			end
			deckLight = nil
			activeRoomId = nil
			zoneOpen = -1
			state = TrialFeedback.new()
		end,
		onEvent = function(_self: Effects, eventName: string, data: Net.TrialSnapshot)
			if not active then
				_self:show()
			end
			onEvent(eventName, data)
		end,
		onFlare = function(_self: Effects, data: Net.TrialSnapshot)
			if not active then
				_self:show()
			end
			onFlare(data)
		end,
		setCameraKick = function(_self: Effects, enabled: boolean)
			cameraKickEnabled = enabled
		end,
		setQuality = function(_self: Effects, level: string)
			if level == "low" then
				qualityLevel = "low"
				qualityScale = 0.45
			elseif level == "medium" then
				qualityLevel = "medium"
				qualityScale = 0.72
			else
				qualityLevel = "high"
				qualityScale = 1
			end
			gui:SetAttribute("EffectsQuality", qualityLevel)
			gui:SetAttribute("EffectsQualityScale", qualityScale)
		end,
		setHealth = function(_self: Effects, health: number, maxHealth: number)
			local maxValue = math.max(1, maxHealth)
			healthRatio = math.clamp(health / maxValue, 0, 1)
			lowHealth = healthRatio > 0 and healthRatio < LOW_HEALTH_RATIO
		end,
		setCold = function(_self: Effects, level: number, draining: boolean)
			coldRatio = math.clamp(level, 0, 1)
			coldDraining = draining
		end,
		setClock = function(_self: Effects, secondsLeft: number, phase: string, trialId: string?, roomId: number?)
			if trialId ~= nil or roomId ~= nil then
				setActiveTrial(trialId, roomId)
			end
			clockSeconds = secondsLeft
			clockPhase = phase
			-- Round 50: the 150 s break fades the near deck and the span once.
			-- A new run (clock back under 150 s) puts them back.
			if activeTrialId == "trial-two" then
				local elapsedTrial = TrialData.TrialTwo.Clock.Seconds - secondsLeft
				if phase == "Active" and not deckBroken and elapsedTrial >= TrialData.TrialTwo.Gap.BreakAt then
					breakDeck()
				elseif deckBroken and elapsedTrial < TrialData.TrialTwo.Gap.BreakAt then
					restoreDeck()
				end
			end
		end,
		destroy = function(_self: Effects)
			_self:stop()
			clearStunRings()
			gui:Destroy()
			damageGui:Destroy()
			dustFolder:Destroy()
			fxFolder:Destroy()
			flash:Destroy()
			desat:Destroy()
		end,
	}

	return effects
end

return TrialEffects
