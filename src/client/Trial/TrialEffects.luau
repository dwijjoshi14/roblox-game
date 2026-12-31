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
local Ease = require(Shared:WaitForChild("Ease"))
local TrialCamera = require(script.Parent:WaitForChild("TrialCamera"))

local FB = TrialData.Feedback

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
	onFlare: (self: Effects, data: Net.TrialSnapshot) -> (),
	setCameraKick: (self: Effects, enabled: boolean) -> (),
	setHealth: (self: Effects, health: number, maxHealth: number) -> (),
	setClock: (self: Effects, secondsLeft: number, phase: string, trialId: string?) -> (),
	destroy: (self: Effects) -> (),
}

local TrialEffects = {}

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1] * 255, c[2] * 255, c[3] * 255)
end

-- Each trial has its own set folder: the train for Trial One, the platform for Trial Two.
local function setFolder(trialId: string?): Instance?
	return workspace:FindFirstChild(if trialId == "trial-two" then "TrialTwoSet" else "TrialOneSet")
end

local function findSetPart(name: string, trialId: string?): BasePart?
	local set = setFolder(trialId)
	if set == nil then
		return nil
	end
	local found = set:FindFirstChild(name, true)
	if found and found:IsA("BasePart") then
		return found
	end
	return nil
end

local function findFlareLight(trialId: string?): PointLight?
	local set = setFolder(trialId)
	if set == nil then
		return nil
	end
	local found = set:FindFirstChild("FlareLight", true)
	if found and found:IsA("PointLight") then
		return found
	end
	return nil
end

local function findSiltModel(hitId: number, trialId: string?): Model?
	local set = setFolder(trialId)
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

type LampState = { part: BasePart, light: PointLight, baseBrightness: number, baseTransparency: number }
type WarmLamp = { part: BasePart, light: PointLight, baseBrightness: number, baseTransparency: number }
type StunRing = { model: Model, highlight: Highlight, remaining: number }
type DustPuff = { part: Part, pos: Vector3, age: number, active: boolean }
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
		table.insert(dustPool, { part = puff, pos = Vector3.new(0, 0, 0), age = 0, active = false })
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
	local activeTrialId = "trial-one"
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
	local dustIndex = 0
	local damageIndex = 0
	local elapsedFx = 0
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
		local set = setFolder(activeTrialId)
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
		local set = setFolder(activeTrialId)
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
				anchor.CFrame = CFrame.new(left.Position.X + 2.0, 4.4, -5.0)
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

	-- Round 50: the near deck and the span fade out once at the 150 s break.
	-- One 0.4 s Ease.tween per part on Transparency only; the server drops
	-- collision on the same tick. Nothing runs per frame after it.
	local DECK_FADE_NAMES = { "NearFloor", "NearStripe", "NearEdge", "EvenSpan" }
	local deckParts: { BasePart } = {}
	local deckTweens: { Tween } = {}
	local deckBroken = false

	local function refreshDeckParts()
		deckParts = {}
		if activeTrialId ~= "trial-two" then
			return
		end
		local set = setFolder(activeTrialId)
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
	end

	-- A fresh Trial Two run clears the fade state. The server puts the four
	-- parts back to opaque on the same start.
	local function restoreDeck()
		cancelDeckTweens()
		deckBroken = false
		for _, part in deckParts do
			if part.Parent ~= nil and part.Transparency ~= 0 then
				part.Transparency = 0
			end
		end
	end

	-- Switching trial swaps the set folder; drop any cached parts from the other set.
	local function setActiveTrial(trialId: string?)
		local id = trialId or "trial-one"
		if id ~= activeTrialId then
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
			loamSteps = {}
			activeTrialId = id
			flareCore = nil
			flareZone = nil
			flareLight = nil
			if id == "trial-two" then
				refreshLampStates()
				refreshDeckParts()
			end
		end
	end

	local function refreshFlareParts()
		if flareCore == nil or flareCore.Parent == nil then
			flareCore = findSetPart("FlareCore", activeTrialId)
		end
		if flareZone == nil or flareZone.Parent == nil then
			flareZone = findSetPart("FlareZone", activeTrialId)
		end
		if flareLight == nil or flareLight.Parent == nil then
			flareLight = findFlareLight(activeTrialId)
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

	local function updateOverlay(sample: TrialFeedback.Sample)
		if sample.vignette ~= cVig then
			cVig = sample.vignette
			if sample.vignette > 0.01 then
				local alpha = 1 - 0.8 * sample.vignette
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

		if sample.desat ~= cDesat then
			cDesat = sample.desat
			local on = sample.desat > 0.01
			if desat.Enabled ~= on then
				desat.Enabled = on
			end
			desat.Saturation = -FB.HurtDesatAmount * sample.desat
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
			goldFlash.BackgroundTransparency = 1 - 0.16 * sample.goldFlash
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
				local grow = 1.4 + (1 - core) * 3.4
				flareCore.Size = Vector3.new(grow, grow, grow)
				flareCore.Transparency = 1 - core
				flareLight.Brightness = TrialData.Flare.LightKick * sample.flareLight
				flareZone.Transparency = 1 - 0.78 * sample.flareZone
			end
		else
			if flareCore and flareCore.Transparency < 1 then
				flareCore.Transparency = 1
			end
			if flareLight and flareLight.Brightness > 0 then
				flareLight.Brightness = 0
			end
			if flareZone and flareZone.Transparency < 1 then
				flareZone.Transparency = 1
			end
		end
	end

	-- Round 48 frame budget: low health edges only write when the pulse moves.
	local cLow = 0

	local function updateLowHealth()
		local low = 0
		if lowHealth and clockPhase == "Active" then
			local depth = math.clamp((LOW_HEALTH_RATIO - healthRatio) / LOW_HEALTH_RATIO, 0, 1)
			low = 0.3 + 0.35 * depth + 0.09 * math.sin(elapsedFx * 5.2)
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

	local function spawnDust(pos: Vector3)
		if #dustPool == 0 then
			return
		end
		dustIndex = dustIndex % #dustPool + 1
		local puff = dustPool[dustIndex]
		puff.pos = pos
		puff.age = 0
		puff.active = true
		puff.part.Size = Vector3.new(0.9, 0.14, 0.9)
		puff.part.Color = Color3.fromRGB(150, 156, 168)
		puff.part.CFrame = CFrame.new(pos)
		puff.part.Transparency = 0.42
	end

	-- Kill burst: three warm puffs kicked up around the hit point, using the same
	-- pool as the Loam footfall dust so the frame cost stays flat.
	local function spawnBurst(x: number, y: number, z: number)
		for index, offset in { Vector3.new(0, 0, 0), Vector3.new(0.6, 0.2, 0.35), Vector3.new(-0.5, 0.2, -0.4) } do
			if #dustPool == 0 then
				return
			end
			dustIndex = dustIndex % #dustPool + 1
			local puff = dustPool[dustIndex]
			puff.pos = Vector3.new(x, math.max(0.1, y), z) + offset
			puff.age = 0
			puff.active = true
			puff.part.Size = Vector3.new(1.2 - index * 0.15, 0.16, 1.2 - index * 0.15)
			puff.part.Color = Color3.fromRGB(255, 214, 140)
			puff.part.CFrame = CFrame.new(puff.pos)
			puff.part.Transparency = 0.35
		end
	end

	local function updateDust(dt: number, allowSpawn: boolean)
		if allowSpawn then
			local set = setFolder(activeTrialId)
			if set == nil then
				loamSteps = {}
				loamModels = {}
			else
				if os.clock() >= loamScanAt then
					loamScanAt = os.clock() + 0.5
					local found: { Model } = {}
					for _, child in set:GetChildren() do
						if child:IsA("Model") and string.match(child.Name, "^Loam%d+$") ~= nil then
							table.insert(found, child :: Model)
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
				local t = puff.age / DUST_LIFE
				if t >= 1 then
					puff.active = false
					puff.part.Transparency = 1
					puff.part.Size = Vector3.new(0.2, 0.2, 0.2)
				else
					local grow = 0.9 + t * 1.9
					puff.part.Size = Vector3.new(grow, 0.14 + t * 0.2, grow)
					puff.part.CFrame = CFrame.new(puff.pos + Vector3.new(0, t * 0.25, 0))
					puff.part.Transparency = 0.34 + t * 0.66
				end
			end
		end
	end

	local function spawnDamage(data: Net.TrialSnapshot, kill: boolean)
		-- Same server rule: Iron Baton 15, Coupling Hook 13, plain baton 10, and
		-- round 47 swing 3 deals double. The snapshot carries the swing index.
		local base = TrialLogic.weaponDamage(data.ironBaton == true, data.hasHook == true)
		local swingIndex = if typeof(data.swing) == "number" then data.swing else 1
		local amount = TrialLogic.swingDamage(base, swingIndex)
		local wx = if typeof(data.hitX) == "number" then data.hitX else 0
		local wy = if typeof(data.hitY) == "number" then data.hitY else 1
		local wz = if typeof(data.hitZ) == "number" then data.hitZ else 0
		damageIndex = damageIndex % #damagePool + 1
		local entry = damagePool[damageIndex]
		entry.world = Vector3.new(wx, wy + 1.3, wz)
		entry.age = 0
		entry.active = true
		entry.label.Text = tostring(amount)
		entry.label.TextColor3 = if kill then Color3.fromRGB(255, 200, 87) else Color3.fromRGB(244, 246, 250)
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
				ring.highlight.FillTransparency = 1 - 0.28 * fade
				ring.highlight.OutlineTransparency = 1 - 0.75 * fade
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
		highlight.FillTransparency = 0.72
		highlight.OutlineTransparency = 0.25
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
		updateDamage(dt)
		updateStunRings(dt)
		updateLowHealth()
		return offset
	end

	local effects: Effects

	local function onEvent(eventName: string, data: Net.TrialSnapshot)
		setActiveTrial(data.trialId)
		if #lampStates == 0 and activeTrialId == "trial-two" then
			refreshLampStates()
		end
		if eventName == TrialData.Events.Hit or eventName == TrialData.Events.Kill then
			local kill = eventName == TrialData.Events.Kill
			TrialFeedback.onHit(state, kill)
			local id = data.hitId
			if typeof(id) == "number" then
				local model = findSiltModel(id, activeTrialId)
				if model then
					flash.Adornee = model
					flash.Enabled = true
					flash.FillTransparency = 0
				end
			end
			spawnDamage(data, kill)
			if kill then
				local bx = if typeof(data.hitX) == "number" then data.hitX else 0
				local by = if typeof(data.hitY) == "number" then data.hitY else 1
				local bz = if typeof(data.hitZ) == "number" then data.hitZ else 0
				spawnBurst(bx, by, bz)
			end
		elseif
			eventName == TrialData.Events.Swing
			or eventName == TrialData.Events.CloseCall
			or eventName == TrialData.Events.Graze
		then
			-- A close call or a graze gives a small kick and no flash, like a near miss.
			TrialFeedback.onMiss(state)
		elseif eventName == TrialData.Events.Hurt then
			TrialFeedback.onHurt(state)
			showHurtBearing(data)
		elseif eventName == TrialData.Events.Fail then
			TrialFeedback.onHurt(state)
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
		setActiveTrial(data.trialId)
		TrialFeedback.onFlare(state)
		refreshFlareParts()
		flash.Adornee = nil
		-- Gold stun rings on every enemy inside the flare radius.
		local fxX = data.fxX
		local fxZ = data.fxZ
		if typeof(fxX) == "number" and typeof(fxZ) == "number" then
			local set = setFolder(activeTrialId)
			if set ~= nil then
				local radius = if activeTrialId == "trial-two"
					then TrialData.TrialTwo.Flare.Radius
					else TrialData.Flare.Radius
				for _, child in set:GetChildren() do
					if child:IsA("Model") and isEnemyName(child.Name) then
						local pos = (child :: Model):GetPivot().Position
						local dx = pos.X - fxX
						local dz = pos.Z - fxZ
						if math.sqrt(dx * dx + dz * dz) <= radius then
							addStunRing(child :: Model)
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
		setHealth = function(_self: Effects, health: number, maxHealth: number)
			local maxValue = math.max(1, maxHealth)
			healthRatio = math.clamp(health / maxValue, 0, 1)
			lowHealth = healthRatio > 0 and healthRatio < LOW_HEALTH_RATIO
		end,
		setClock = function(_self: Effects, secondsLeft: number, phase: string, trialId: string?)
			if trialId ~= nil then
				setActiveTrial(trialId)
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
			flash:Destroy()
			desat:Destroy()
		end,
	}

	return effects
end

return TrialEffects
