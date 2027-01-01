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
local GiftData = require(Shared:WaitForChild("GiftData"))
local Net = require(Shared:WaitForChild("Net"))
local TrialData = require(Shared:WaitForChild("TrialData"))
local TrialFeedback = require(Shared:WaitForChild("TrialFeedback"))
local TrialLayout = require(Shared:WaitForChild("TrialLayout"))
local TrialLogic = require(Shared:WaitForChild("TrialLogic"))
local TrialRoomSites = require(Shared:WaitForChild("TrialRoomSites"))
local Ease = require(Shared:WaitForChild("Ease"))
local FxData = require(Shared:WaitForChild("FxData"))
local FxKit = require(script.Parent.Parent:WaitForChild("Fx"):WaitForChild("FxKit"))
local AudioDirector = require(script.Parent.Parent:WaitForChild("Audio"):WaitForChild("AudioDirector"))
local TrialCamera = require(script.Parent:WaitForChild("TrialCamera"))
local BossView = require(script.Parent:WaitForChild("BossView"))

local FB = TrialData.Feedback
local FX = TrialData.Fx

local LOW_HEALTH_RATIO = 0.3
local DUST_POOL_SIZE = 6
local DUST_STEP_STUDS = 2.2
local DUST_LIFE = 0.6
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
	onSnapshot: (self: Effects, data: Net.TrialSnapshot) -> (),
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
	hurtTick.BackgroundColor3 = Color3.fromRGB(255, 59, 78)
	hurtTick.BorderSizePixel = 0
	hurtTick.Visible = false
	hurtTick.ZIndex = 6
	hurtTick.Parent = gui
	local hurtTickCorner = Instance.new("UICorner")
	hurtTickCorner.CornerRadius = UDim.new(1, 0)
	hurtTickCorner.Parent = hurtTick
	local hurtTickStroke = Instance.new("UIStroke")
	hurtTickStroke.Color = Color3.fromRGB(255, 130, 130)
	hurtTickStroke.Thickness = 1
	hurtTickStroke.Transparency = 0.4
	hurtTickStroke.Parent = hurtTick
	local hurtTickUntil = 0
	local hurtTickSeconds = 0.4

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
	-- Round 119 VFX-01: FxKit owns all pooled combat FX parts and emitters.
	-- The deck light timers and Warden auras stay local to this module.
	local fxKit: FxKit.Kit
	-- Round 126 BOS-01: the Conductor's client rig, tells and health bar.
	local bossView = BossView.new()
	local highlightUntil = 0
	local counterMarkUntil = -1
	local counterMarkSpan = 0.25
	local counterHold = 0.08
	local deckLight: PointLight? = nil
	local deckPulseStart = -1
	local breakStart = -1
	local breakLit = false
	local deckSettled = false
	local wardenSeen: { [Model]: boolean } = {}
	local wardenAuras: { Highlight } = {}
	local giftLeft = 0
	local giftSpan = 0.5
	local zoneOpen = -1
	local dustIndex = 0
	local damageIndex = 0
	local elapsedFx = 0
	-- Round 122 GFT-01: Lantern Ring loop and the low kneel camera dip.
	local lanternOn = false
	local lanternEndsAt = 0
	local kneelUntil = -1
	-- Round 123 GFT-01 part 2: server-snapshot-driven gift loops and one-shots.
	local markOn = false
	local decoyOn = false
	local decoyEndsAt = 0
	local lastDustId = 0
	local lastRepeatId = 0
	local lastCompoundStacks = 0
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
		if fxKit ~= nil then
			fxKit:clear()
		end
		giftLeft = 0
		markOn = false
		decoyOn = false
		decoyEndsAt = 0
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
			lanternOn = false
			lanternEndsAt = 0
			kneelUntil = -1
			markOn = false
			decoyOn = false
			decoyEndsAt = 0
			lastDustId = 0
			lastRepeatId = 0
			lastCompoundStacks = 0
			fxKit:setLoop("LanternRing", false)
			fxKit:setLoop("RedEntryMark", false)
			fxKit:setLoop("FalseLight", false)
			AudioDirector.fadeOut("CUT_SFX_Gold_Window_Hum", 0.2)
			bossView:stop()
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
	local function showHurtBearing(hx: number?, hz: number?, seconds: number?)
		if hx == nil or hz == nil or (hx == 0 and hz == 0) then
			return
		end
		hurtTickSeconds = seconds or 0.4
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
		hurtTickUntil = os.clock() + hurtTickSeconds
	end

	-- Round 119 VFX-01: one pooled kit owns hit, kill, dodge, counter, hurt
	-- bearing and flare bursts. The overlay hooks keep the existing HUD marks
	-- driven by FxData timings (2-frame hit highlight, 80 ms counter hold).
	fxKit = FxKit.new({
		onHighlight = function(target: Model, seconds: number, color: Color3)
			flash.Adornee = target
			flash.Enabled = true
			flash.FillColor = color
			flash.OutlineColor = color
			flash.FillTransparency = 0
			flash.OutlineTransparency = 1
			highlightUntil = elapsedFx + seconds
		end,
		onOverlay = function(role: string, stage: FxData.ResolvedStage, context: FxKit.TriggerContext)
			if role == "hurtBearing" then
				showHurtBearing(context.hurtX, context.hurtZ, stage.duration)
			elseif role == "counterMark" then
				counterMarkUntil = elapsedFx + stage.duration
				counterMarkSpan = stage.duration
				counterHold = stage.hold or 0.08
			end
		end,
		onClear = function()
			highlightUntil = 0
			flash.Enabled = false
			flash.Adornee = nil
			counterMarkUntil = -1
			counterMark.Visible = false
			hurtTick.Visible = false
			hurtTickUntil = 0
		end,
	})
	fxKit:setQuality(qualityLevel)
	fxKit:start()
	local fxFolder = fxKit:getFolder()
	if fxFolder ~= nil then
		fxFolder.Name = "TrialFxPool"
	end

	-- Round 48 frame budget: overlay writes are guarded by their last value, so
	-- an idle frame touches no overlay property while nothing is fading.
	local cVig = -1
	local cDesat = -1
	local cGold = -1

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

		-- Round 119 VFX-01: hit highlight lives exactly 2 frames from FxData.
		if flash.Enabled and elapsedFx >= highlightUntil then
			flash.Enabled = false
			flash.Adornee = nil
			flash.FillTransparency = 1
		end

		if sample.goldFlash ~= cGold then
			cGold = sample.goldFlash
			local show = sample.goldFlash > 0.01
			if goldFlash.Visible ~= show then
				goldFlash.Visible = show
			end
			goldFlash.BackgroundTransparency = 1 - 0.24 * sample.goldFlash * qualityScale
		end

		-- Round 119 VFX-01: counter ring snap with an 80 ms hold, from FxData.
		-- sample.counterFlash stays in TrialFeedback for older callers; the HUD
		-- mark here follows the FxKit overlay timer instead.
		local counterOn = counterMarkUntil > elapsedFx
		if counterMark.Visible ~= counterOn then
			counterMark.Visible = counterOn
		end
		if counterOn then
			local age = math.max(0, counterMarkSpan - (counterMarkUntil - elapsedFx))
			local snap = 0.08
			local grow = math.clamp(age / snap, 0, 1)
			local size = math.floor(92 - 28 * grow + 0.5)
			counterMark.Size = UDim2.fromOffset(size, size)
			local fadeStart = snap + counterHold
			local fade = if age <= fadeStart
				then 1
				else math.clamp((counterMarkSpan - age) / math.max(0.01, counterMarkSpan - fadeStart), 0, 1)
			counterStroke.Transparency = 1 - 0.85 * fade
			counterDot.BackgroundTransparency = 1 - fade
		end

		if hurtTick.Visible then
			local left = hurtTickUntil - os.clock()
			if left <= 0 then
				hurtTick.Visible = false
			else
				hurtTick.BackgroundTransparency = 1 - 0.9 * math.clamp(left / hurtTickSeconds, 0, 1)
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

	-- Round 119 VFX-01: baton arcs now come from FxData via FxKit. Baton 3
	-- waits out its 0.18 s wind-up inside the recipe before the wide arc lands.
	local function startArc(swingIndex: number)
		if not cameraKickEnabled then
			return
		end
		local root = bearerRoot()
		if root == nil then
			return
		end
		local idx = math.clamp(math.floor(swingIndex), 1, 3)
		local name = if idx >= 3 then "Baton3" elseif idx == 2 then "Baton2" else "Baton1"
		local tipRoot = root
		fxKit:play(name, {
			position = root.Position,
			origin = root.Position,
			tip = function(): Vector3
				return batonTip(tipRoot)
			end,
		})
	end

	-- Round 119 VFX-01: hit, heavy hit or kill recipe plus optional counter ring.
	-- Round 119 VFX-01: kill burst (body scatter stays in TrialEnemyAnim, cold
	-- inward mist and the orange ground burst are the FxData Kill recipe).
	local function spawnBurst(point: Vector3, target: Model?)
		fxKit:play("Kill", {
			position = point,
			origin = point,
			target = target,
		})
	end

	local function impactFx(
		x: number,
		y: number,
		z: number,
		swingIndex: number,
		kill: boolean,
		counter: boolean,
		target: Model?
	)
		local idx = math.clamp(math.floor(swingIndex), 1, 3)
		local point = Vector3.new(x, y + 0.35, z)
		local name = if idx >= 3 then "HeavyHit" else "Hit"
		if kill then
			spawnBurst(point, target)
		else
			fxKit:play(name, {
				position = point,
				origin = point,
				target = target,
				direction = if target ~= nil then target:GetPivot().LookVector else nil,
			})
		end
		if counter then
			fxKit:play("Counter", { position = point })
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
		fxKit:play("Gift", {
			position = chest,
			from = chest + Vector3.new(0, 2.6, 0),
			to = chest,
		})
		if cameraKickEnabled then
			giftLeft = FX.Warden.GiftSeconds
			giftSpan = FX.Warden.GiftSeconds
		end
	end

	-- Round 55: the Warden core cut. A white-gold burst at the cut point, warm
	-- puffs off the deck, the low gold screen pulse and the gift landing.
	local function coreCutFx(x: number, y: number, z: number)
		local point = Vector3.new(x, y + 0.4, z)
		fxKit:play("CoreCut", { position = point })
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
		if cameraKickEnabled then
			fxKit:play("WardenSpawn", { position = chest })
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

	-- Round 120 TRL-02: the burning platform wall is the FireWall loop recipe
	-- on FxKit. It follows the server FirePos attribute. The reused Ash and Mist
	-- emitters are named FireSmoke/FireEmbers by the server while the run is
	-- live; the client applies the tier from FxData (LOW drops smoke and keeps
	-- only a few embers). No emitter is created here.
	local function updateFireWall(): ()
		if activeTrialId ~= "trial-two" or clockPhase ~= "Active" then
			fxKit:setLoop("FireWall", false)
			return
		end
		local set = setFolder(activeRoomId)
		local runFolder = if set ~= nil then set:FindFirstChild("TrialTwoRunSet") else nil
		if runFolder == nil then
			fxKit:setLoop("FireWall", false)
			return
		end
		local origin: Vector3? = nil
		local pos = runFolder:GetAttribute("FirePos")
		if typeof(pos) == "Vector3" then
			origin = pos
		else
			local anchor = runFolder:FindFirstChild("FireFxAnchor")
			if anchor ~= nil and anchor:IsA("BasePart") then
				origin = anchor.Position
			end
		end
		if origin == nil then
			fxKit:setLoop("FireWall", false)
			return
		end
		local fxOn = runFolder:GetAttribute("FxEnabled") ~= false
		fxKit:setLoop("FireWall", fxOn, origin)
		local recipe = FxData.resolve("FireWall", qualityLevel)
		if recipe == nil or recipe.emitters == nil then
			return
		end
		local smoke = runFolder:FindFirstChild("FireSmoke", true)
		local embers = runFolder:FindFirstChild("FireEmbers", true)
		for _, spec in recipe.emitters do
			local node: Instance? = if spec.source == "Ash" then smoke elseif spec.source == "Mist" then embers else nil
			if node ~= nil and node:IsA("ParticleEmitter") then
				local wantEnabled = fxOn and spec.enabled >= 1
				local wantRate = if wantEnabled then spec.rate else 0
				if node.Enabled ~= wantEnabled then
					node.Enabled = wantEnabled
				end
				if node.Rate ~= wantRate then
					node.Rate = wantRate
				end
			end
		end
	end

	-- Round 55: advance the pooled combat FX, the gift pulse, the deck light
	-- (break settle and Warden pulse) and the delayed gift sparks. Every loop
	-- skips inactive entries with one boolean test and writes nothing.
	local function updateLanternRing()
		if not lanternOn then
			return
		end
		if elapsedFx >= lanternEndsAt then
			lanternOn = false
			fxKit:setLoop("LanternRing", false)
			AudioDirector.fadeOut("CUT_SFX_Gold_Window_Hum", 0.35)
		end
	end

	local function updateGiftLoops()
		if decoyOn and elapsedFx >= decoyEndsAt then
			decoyOn = false
			decoyEndsAt = 0
			fxKit:setLoop("FalseLight", false)
		end
	end

	local function updateFx(dt: number)
		updateFireWall()
		updateLanternRing()
		updateGiftLoops()
		bossView:update(dt)
		fxKit:update(dt)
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
		local shake = fxKit:getShakeScale()
		local offset = if cameraKickEnabled
			then CFrame.new(sample.kickX * shake, sample.kickY * shake, 0) * CFrame.Angles(
				sample.kickPitch * shake,
				sample.kickYaw * shake,
				sample.kickRoll * shake
			)
			else CFrame.identity
		-- Round 122 GFT-01: a short low kneel dip (0.45 s) when a Gift is cast.
		local kneelLeft = kneelUntil - elapsedFx
		if kneelLeft > 0 then
			local t = 1 - math.clamp(kneelLeft / 0.45, 0, 1)
			offset = offset * CFrame.new(0, -0.22 * math.sin(t * math.pi), 0)
		end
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
			local hitRecipe = if kill then "Kill" elseif swingIndex >= 3 then "HeavyHit" else "Hit"
			local hitKick = fxKit:kickFor(hitRecipe)
			if hitKick ~= nil then
				TrialFeedback.requestKick(state, hitKick.strength, hitKick.seconds)
			end
			if counter then
				TrialFeedback.onCounter(state)
				local counterKick = fxKit:kickFor("Counter")
				if counterKick ~= nil then
					TrialFeedback.requestKick(state, counterKick.strength, counterKick.seconds)
				end
			end
			-- Round 119 VFX-01: arc, highlight, sparks, orb, heavy burst and
			-- counter ring are all FxData recipes run by FxKit.
			startArc(swingIndex)
			local hitModel: Model? = nil
			local id = data.hitId
			if typeof(id) == "number" then
				hitModel = findSiltModel(id, activeRoomId)
			end
			spawnDamage(data, kill, counter)
			impactFx(hx, hy, hz, swingIndex, kill, counter, hitModel)
			if kill and hitModel ~= nil and hitModel:GetAttribute("Warden") == true then
				-- Round 55: cutting the Warden's core: big burst and the gift.
				coreCutFx(hx, hy, hz)
			end
		elseif eventName == TrialData.Events.Swing then
			-- Round 55: the same gold arc plays on a miss.
			startArc(if typeof(data.swing) == "number" then data.swing else 1)
			TrialFeedback.onMiss(state)
		elseif eventName == TrialData.Events.Dodge then
			-- Round 119 VFX-01: short gold trail and dust for the dodge length.
			local root = bearerRoot()
			if root ~= nil then
				local dx = if typeof(data.dodgeX) == "number" then data.dodgeX else 0
				local dz = if typeof(data.dodgeZ) == "number" then data.dodgeZ else 1
				local dir = Vector3.new(dx, 0, dz)
				if dir.Magnitude < 0.01 then
					dir = Vector3.new(0, 0, 1)
				end
				fxKit:play("Dodge", {
					origin = root.Position,
					position = root.Position,
					direction = dir,
					distance = TrialData.Dodge.Distance,
				})
			end
		elseif eventName == TrialData.Events.CloseCall or eventName == TrialData.Events.Graze then
			-- A close call or a graze gives a small kick and no flash, like a near miss.
			TrialFeedback.onMiss(state)
		elseif eventName == TrialData.Events.Hurt then
			TrialFeedback.onHurt(state)
			local hurtKick = fxKit:kickFor("Hurt")
			if hurtKick ~= nil then
				TrialFeedback.requestKick(state, hurtKick.strength, hurtKick.seconds)
			end
			fxKit:play("Hurt", {
				hurtX = if typeof(data.hurtX) == "number" then data.hurtX else nil,
				hurtZ = if typeof(data.hurtZ) == "number" then data.hurtZ else nil,
			})
		elseif eventName == TrialData.Events.Fail then
			TrialFeedback.onHurt(state)
		elseif eventName == TrialData.Events.CoreCut then
			-- Round 55: a teammate cut the core: the one flare gift lands here.
			flareGiftFx()
		elseif eventName == TrialData.Events.Bandage then
			-- Round 123: Warm Return shows a warm pulse on the healed ally.
			if data.giftPassive == "warm_return" then
				local root = bearerRoot()
				if root ~= nil then
					local point = root.Position + Vector3.new(0, 1.0, 0)
					fxKit:play("WarmReturn", { position = point, origin = point })
				end
			end
		elseif eventName == TrialData.Events.Gift then
			-- Round 123 GFT-01 part 2: every cast uses its own FxData recipe.
			-- Round 122 Lantern Ring literal stays for its ring loop and hum.
			local castId = tostring(data.castGiftId or data.giftId or "")
			if castId == "red_entry" then
				local mx = if typeof(data.markX) == "number" then data.markX else 0
				local my = if typeof(data.markY) == "number" then data.markY else 0
				local mz = if typeof(data.markZ) == "number" then data.markZ else 0
				local point = Vector3.new(mx, my + 1.9, mz)
				fxKit:play("RedEntry", { position = point, origin = point })
				local kick = fxKit:kickFor("RedEntry")
				if kick ~= nil then
					TrialFeedback.requestKick(state, kick.strength, kick.seconds)
				end
			elseif castId == "false_light" then
				local dx = if typeof(data.decoyX) == "number" then data.decoyX else 0
				local dy = if typeof(data.decoyY) == "number" then data.decoyY else 0
				local dz = if typeof(data.decoyZ) == "number" then data.decoyZ else 0
				fxKit:setLoop("FalseLight", true, Vector3.new(dx, dy, dz))
				TrialFeedback.requestKick(state, 0.010, 0.18)
			elseif castId == "last_train" then
				local lx = if typeof(data.laneX) == "number" then data.laneX else 0
				local ly = if typeof(data.laneY) == "number" then data.laneY else 0
				local lz = if typeof(data.laneZ) == "number" then data.laneZ else 0
				local ddx = if typeof(data.laneDirX) == "number" then data.laneDirX else 0
				local ddz = if typeof(data.laneDirZ) == "number" then data.laneDirZ else -1
				local len = math.sqrt(ddx * ddx + ddz * ddz)
				if len < 1e-4 then
					ddx, ddz, len = 0, -1, 1
				end
				ddx, ddz = ddx / len, ddz / len
				local laneLength = if typeof(data.laneLength) == "number" and data.laneLength > 0
					then data.laneLength
					else 30
				local sweep = laneLength * 0.9
				local nearest = Vector3.new(lx + ddx * sweep, ly, lz + ddz * sweep)
				local sweepDir = Vector3.new(ddx, 0, ddz)
				fxKit:play("LastTrain", {
					position = Vector3.new(lx, ly + 0.6, lz),
					origin = nearest,
					direction = sweepDir,
					distance = sweep,
					tip = function(): Vector3
						local root = bearerRoot()
						if root ~= nil then
							return root.Position + Vector3.new(0, 2.2, 0)
						end
						return Vector3.new(lx, ly + 2.2, lz)
					end,
				})
				local kick = fxKit:kickFor("LastTrain")
				if kick ~= nil then
					TrialFeedback.requestKick(state, kick.strength, kick.seconds)
				end
			else
				-- Round 122 GFT-01: Lantern Ring plant. The server sends the ring
				-- centre and end time; FxKit draws the flat gold ring loop, the hum
				-- loops for the same life, and the camera dips with the kneel.
				local rx = if typeof(data.ringX) == "number" then data.ringX else 0
				local ry = if typeof(data.ringY) == "number" then data.ringY else 0
				local rz = if typeof(data.ringZ) == "number" then data.ringZ else 0
				local life = 4
				if typeof(data.ringEndsAt) == "number" and data.ringEndsAt > 0 then
					life = math.clamp(data.ringEndsAt - workspace:GetServerTimeNow(), 0.05, 10)
				end
				fxKit:setLoop("LanternRing", true, Vector3.new(rx, ry, rz))
				lanternOn = true
				lanternEndsAt = elapsedFx + life
				AudioDirector.fadeIn("CUT_SFX_Gold_Window_Hum", 0.25, { Volume = 0.7 })
				TrialFeedback.requestKick(state, 0.09, 0.28)
				kneelUntil = elapsedFx + 0.45
			end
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

	-- Round 123 GFT-01 part 2: every snapshot drives the passive and loop state
	-- the server owns. The client never rolls a mark, slow, stack or decoy.
	local function onSnapshot(data: Net.TrialSnapshot)
		local rid = if typeof(data.roomId) == "number" then data.roomId else activeRoomId
		setActiveTrial(data.trialId, rid)
		bossView:onSnapshot(data)
		local activeNow = data.active == true
		local root = bearerRoot()
		-- Compound Interest ledger tick.
		local stacks = if typeof(data.compoundStacks) == "number" then math.floor(data.compoundStacks) else 0
		if activeNow and stacks > lastCompoundStacks then
			if root ~= nil then
				local point = root.Position + Vector3.new(0, 1.2, 0)
				fxKit:play("CompoundInterest", { position = point, origin = point })
			end
			local passive = GiftData.passiveFor(tostring(data.patronPick or "none"))
			if passive ~= nil then
				AudioDirector.play(passive.soundCue, { Volume = 0.6 })
			end
		end
		lastCompoundStacks = stacks
		-- Red Entry mark loop follows the marked enemy position.
		local markId = if typeof(data.markId) == "number" then data.markId else -1
		if activeNow and markId >= 0 then
			local mx = if typeof(data.markX) == "number" then data.markX else 0
			local my = if typeof(data.markY) == "number" then data.markY else 0
			local mz = if typeof(data.markZ) == "number" then data.markZ else 0
			fxKit:setLoop("RedEntryMark", true, Vector3.new(mx, my + 1.9, mz))
			markOn = true
		elseif markOn then
			fxKit:setLoop("RedEntryMark", false)
			markOn = false
		end
		-- False Light decoy loop.
		local decoyId = if typeof(data.decoyId) == "number" then data.decoyId else 0
		local decoyEnds = if typeof(data.decoyEndsAt) == "number" then data.decoyEndsAt else 0
		local serverNow = workspace:GetServerTimeNow()
		if activeNow and decoyId > 0 and decoyEnds > serverNow then
			local dx = if typeof(data.decoyX) == "number" then data.decoyX else 0
			local dy = if typeof(data.decoyY) == "number" then data.decoyY else 0
			local dz = if typeof(data.decoyZ) == "number" then data.decoyZ else 0
			fxKit:setLoop("FalseLight", true, Vector3.new(dx, dy, dz))
			decoyOn = true
			decoyEndsAt = elapsedFx + math.clamp(decoyEnds - serverNow, 0.05, 10)
		elseif decoyOn then
			fxKit:setLoop("FalseLight", false)
			decoyOn = false
			decoyEndsAt = 0
		end
		-- Dust Step puffs on a new server dust id.
		local dustId = if typeof(data.dustId) == "number" then data.dustId else 0
		if activeNow and dustId > 0 and dustId > lastDustId then
			local dx = if typeof(data.dustX) == "number" then data.dustX else 0
			local dy = if typeof(data.dustY) == "number" then data.dustY else 0
			local dz = if typeof(data.dustZ) == "number" then data.dustZ else 0
			local pos = Vector3.new(dx, dy, dz)
			fxKit:play("DustStep", { position = pos, origin = pos, radius = data.dustRadius })
		end
		lastDustId = dustId
		-- Red Entry repeat snap on a new server repeat id.
		local repeatId = if typeof(data.repeatId) == "number" then data.repeatId else 0
		if activeNow and repeatId > 0 and repeatId > lastRepeatId then
			local rx = if typeof(data.repeatX) == "number" then data.repeatX else 0
			local ry = if typeof(data.repeatY) == "number" then data.repeatY else 0
			local rz = if typeof(data.repeatZ) == "number" then data.repeatZ else 0
			local pos = Vector3.new(rx, ry, rz)
			fxKit:play("RedEntryRepeat", { position = pos, origin = pos })
		end
		lastRepeatId = repeatId
	end

	local function onFlare(data: Net.TrialSnapshot)
		local rid = if typeof(data.roomId) == "number" then data.roomId else activeRoomId
		setActiveTrial(data.trialId, rid)
		TrialFeedback.onFlare(state)
		local flareKick = fxKit:kickFor("Flare")
		if flareKick ~= nil then
			TrialFeedback.requestKick(state, flareKick.strength, flareKick.seconds)
		end
		refreshFlareParts()
		zoneOpen = -1
		flash.Adornee = nil
		-- Round 119 VFX-01: flare burst, cold arc ring, sparks, smoke and dust
		-- run through FxKit; stun highlights stay local to each caught enemy.
		local fxX = data.fxX
		local fxZ = data.fxZ
		if typeof(fxX) == "number" and typeof(fxZ) == "number" then
			local radius = if activeTrialId == "trial-two"
				then TrialData.TrialTwo.Flare.Radius
				else TrialData.Flare.Radius
			fxKit:play("Flare", { position = Vector3.new(fxX, 0.4, fxZ), radius = radius })
			local set = setFolder(activeRoomId)
			if set ~= nil then
				for _, child in set:GetChildren() do
					if child:IsA("Model") and isEnemyName(child.Name) then
						local pos = (child :: Model):GetPivot().Position
						local dx = pos.X - fxX
						local dz = pos.Z - fxZ
						if math.sqrt(dx * dx + dz * dz) <= radius then
							addStunRing(child :: Model)
							fxKit:play("FlareCaught", { position = pos + Vector3.new(0, 1.2, 0) })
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
			fxKit:start()
			hurtTickUntil = 0
			counterMarkUntil = -1
			counterMark.Visible = false
			cVig = -1
			cDesat = -1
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
			bossView:stop()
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
			lanternOn = false
			lanternEndsAt = 0
			kneelUntil = -1
			markOn = false
			decoyOn = false
			decoyEndsAt = 0
			lastDustId = 0
			lastRepeatId = 0
			lastCompoundStacks = 0
			fxKit:setLoop("LanternRing", false)
			fxKit:setLoop("RedEntryMark", false)
			fxKit:setLoop("FalseLight", false)
			AudioDirector.fadeOut("CUT_SFX_Gold_Window_Hum", 0.2)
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
			if fxKit ~= nil then
				fxKit:stop()
			end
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
		onSnapshot = function(_self: Effects, data: Net.TrialSnapshot)
			if not active then
				_self:show()
			end
			onSnapshot(data)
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
			fxKit:setQuality(qualityLevel)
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
			fxKit:destroy()
			flash:Destroy()
			desat:Destroy()
		end,
	}

	return effects
end

return TrialEffects
