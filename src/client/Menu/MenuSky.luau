--!strict
--[[
	MenuSky.luau
	The parts of the main menu that make it a poster: the dark scrim, the faint
	constellation motif with one gold accent star and link, the drifting motes, the
	Watcher eye far off, and the centred MERIDIAN wordmark with wide letter
	tracking, thin gold rule with a passing glint, serial and tagline.

	Pure 2D frames built in code. MenuUI owns the layout budget and calls apply()
	on every screen size change and update() from its one render loop.
--]]

local UserInputService = game:GetService("UserInputService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Anim = require(Shared:WaitForChild("Anim"))
local Ease = require(Shared:WaitForChild("Ease"))
local MenuData = require(Shared:WaitForChild("MenuData"))
local Palette = require(Shared:WaitForChild("Palette"))
local Theme = require(Shared:WaitForChild("Theme"))
local UIKit = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UIKit"))

local GOLD = Palette.StarGold
local CYAN = Palette.CyanHolo
local PAPER = Palette.Paper
local STAR_CYAN = Color3.fromHex("#BFD8FF")
local STAR_WHITE = Color3.fromHex("#F2F8FF")
local DEEP_SPACE = Color3.fromHex("#03060F")

export type SkyLine = { frame: Frame, a: number, b: number, gold: boolean }
export type SkyNode = { frame: Frame, halo: Frame?, nx: number, ny: number }
export type Mote = { frame: Frame, nx: number, ny: number, speed: number, phase: number, amp: number }

export type Handles = {
	constellation: Frame,
	skyLines: { SkyLine },
	skyNodes: { SkyNode },
	motes: { Mote },
	starDust: Frame,
	phoneArc: Frame,
	phoneArcLines: { SkyLine },
	phoneArcNodes: { SkyNode },
	phoneArcHalo: Frame,
	phoneArcCore: Frame,
	phoneArcGlowLayers: { Frame },
	phoneArcGlowRadii: { number },
	worldStars: { [number]: { billboard: BillboardGui, root: Frame } },
	-- Round 45: cached SkySpin star parts, so update() does no tree searches.
	spinParts: { [number]: BasePart }?,
	dustDots: { Frame },
	ruleGlint: Frame,
	eye: Frame,
	browSoft: Frame,
	browShadow: Frame,
	iris: Frame,
	irisGlow: Frame,
	pupil: Frame,
	header: Frame,
	serial: TextLabel,
	wordmark: Frame,
	wordmarkLayout: UIListLayout,
	letters: { TextLabel },
	rule: Frame,
	tagline: TextLabel,
	eyeBaseW: number,
	eyeBaseH: number,
}

-- Round 33: phone only star dust in the top sky band: faint dots around the
-- seven star arc so the band reads as a constellation area. GUI dots only, so
-- the part, light and beam budgets do not move. { x, y, size px, transparency, warm }
local PHONE_DUST = {
	{ 0.012, 0.062, 2, 0.55, 0 },
	{ 0.030, 0.115, 1, 0.70, 0 },
	{ 0.018, 0.165, 2, 0.62, 1 },
	{ 0.042, 0.205, 1, 0.68, 0 },
	{ 0.056, 0.048, 2, 0.50, 0 },
	{ 0.074, 0.092, 1, 0.72, 0 },
	{ 0.090, 0.140, 2, 0.58, 0 },
	{ 0.066, 0.188, 2, 0.64, 0 },
	{ 0.108, 0.062, 1, 0.66, 1 },
	{ 0.126, 0.108, 2, 0.52, 0 },
	{ 0.118, 0.172, 1, 0.70, 0 },
	{ 0.150, 0.060, 2, 0.60, 0 },
	{ 0.162, 0.118, 1, 0.74, 0 },
	{ 0.176, 0.176, 2, 0.56, 0 },
	{ 0.198, 0.070, 2, 0.62, 0 },
	{ 0.210, 0.132, 1, 0.66, 0 },
	{ 0.228, 0.196, 2, 0.60, 1 },
	{ 0.246, 0.084, 1, 0.70, 0 },
	{ 0.262, 0.156, 2, 0.58, 0 },
	{ 0.280, 0.104, 1, 0.68, 0 },
	{ 0.286, 0.208, 2, 0.64, 0 },
	{ 0.040, 0.090, 1, 0.66, 0 },
}

-- Round 34: the compact phone gets its own GUI constellation so the arc
-- reads 150 to 180 px wide at 568x320 with a clear left and top margin. Same
-- hook and wing shape as the sky arc, drawn in GUI frames: 0 parts, 0 beams.
-- Base layout is at 568 px width: outer star box x 20..174 (154 px), y 41..83.
local PHONE_ARC_NODES = {
	{ 27, 77, 7 },
	{ 54, 67, 7 },
	{ 80, 56, 7.5 },
	{ 105, 48, 7 },
	{ 130, 49, 8 },
	{ 151, 62, 11 },
	{ 168, 77, 6 },
}
local PHONE_ARC_LINKS: { { a: number, b: number, gold: boolean? } } = {
	{ a = 1, b = 2 },
	{ a = 2, b = 3 },
	{ a = 3, b = 4 },
	{ a = 4, b = 5 },
	{ a = 5, b = 6 },
	{ a = 6, b = 7, gold = true },
}

-- The faint constellation behind the wordmark: seven stars in one rising chain.
-- The last star and the last link are the one gold accent.
local SKY_NODES = {
	{ 0.1, 0.64 },
	{ 0.21, 0.4 },
	{ 0.34, 0.54 },
	{ 0.45, 0.24 },
	{ 0.58, 0.46 },
	{ 0.72, 0.32 },
	{ 0.89, 0.58 },
}
local SKY_LINKS: { { a: number, b: number, gold: boolean? } } = {
	{ a = 1, b = 2 },
	{ a = 2, b = 3 },
	{ a = 3, b = 4 },
	{ a = 4, b = 5 },
	{ a = 5, b = 6 },
	{ a = 6, b = 7, gold = true },
}

local MenuSky = {}

-- Round 37: soft cold star. Nested round frames follow the same cumulative
-- alpha profile as the gold halo: target = alphaTotal * (1 - radius^2)^2 from
-- the rim (radius 1, alpha 0) to the core (radius 0.08). A small white diamond
-- sits on the upper-left shoulder as the glint. GUI frames only.
local function addStarGlow(parent: Frame, prefix: string, levels: number, alphaTotal: number, spread: number): Frame
	local previous = 0
	for index = 1, levels do
		local t = (index - 1) / (levels - 1)
		local radius = 1 - t * 0.92
		local target = alphaTotal * (1 - radius * radius) ^ 2
		local stepAlpha = math.clamp(1 - (1 - target) / (1 - previous), 0, 0.9)
		previous = target
		local layer = Instance.new("Frame")
		layer.Name = `{prefix}Soft{index}`
		layer.AnchorPoint = Vector2.new(0.5, 0.5)
		layer.Position = UDim2.fromScale(0.5, 0.5)
		layer.Size = UDim2.fromScale(radius * spread, radius * spread)
		layer.BackgroundColor3 = STAR_CYAN:Lerp(STAR_WHITE, t * t)
		layer.BackgroundTransparency = 1 - stepAlpha
		layer.BorderSizePixel = 0
		layer.ZIndex = parent.ZIndex
		layer.Parent = parent
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(1, 0)
		corner.Parent = layer
	end
	local glint = Instance.new("Frame")
	glint.Name = `{prefix}Glint`
	glint.AnchorPoint = Vector2.new(0.5, 0.5)
	glint.Position = UDim2.fromScale(0.36, 0.34)
	glint.Size = UDim2.fromScale(0.16, 0.16)
	glint.Rotation = 45
	glint.BackgroundColor3 = STAR_WHITE
	glint.BackgroundTransparency = 0.05
	glint.BorderSizePixel = 0
	glint.ZIndex = parent.ZIndex + 1
	glint.Parent = parent
	local glintCorner = Instance.new("UICorner")
	glintCorner.CornerRadius = UDim.new(0.25, 0)
	glintCorner.Parent = glint
	return glint
end

function MenuSky.build(stage: Instance, lowTier: boolean): Handles
	-- Vertical scrim: the sky stays visible behind the wordmark, while the lower
	-- half darkens so the buttons and save data never sit on busy art.
	local scrim = Instance.new("Frame")
	scrim.Name = "Scrim"
	scrim.Size = UDim2.fromScale(1, 1)
	scrim.BorderSizePixel = 0
	scrim.BackgroundColor3 = DEEP_SPACE
	scrim.ZIndex = 1
	scrim.Parent = stage
	local scrimGradient = Instance.new("UIGradient")
	scrimGradient.Rotation = 90
	scrimGradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.78),
		NumberSequenceKeypoint.new(0.4, 0.58),
		NumberSequenceKeypoint.new(0.7, 0.34),
		NumberSequenceKeypoint.new(1, 0.08),
	})
	scrimGradient.Parent = scrim

	-- ------------------------------------------------------------ constellation motif

	local constellation = Instance.new("Frame")
	constellation.Name = "Constellation"
	constellation.Size = UDim2.new(1, 0, 0.42, 0)
	constellation.Position = UDim2.fromOffset(0, 0)
	constellation.BackgroundTransparency = 1
	constellation.BorderSizePixel = 0
	constellation.ZIndex = 2
	constellation.Parent = stage

	local skyLines: { SkyLine } = {}
	for index, link in SKY_LINKS do
		local gold = link.gold == true
		-- Round 7: the 2D sky lines are off. On a phone they crossed the
		-- wordmark as random lines; the stars and the gold accent star carry
		-- the motif, and the 3D sky keeps the one clean chain behind it.
		local line = Instance.new("Frame")
		line.Name = if gold then "GoldLine" else "SkyLine" .. index
		line.Visible = false
		line.AnchorPoint = Vector2.new(0, 0.5)
		line.BackgroundColor3 = if gold then GOLD else STAR_CYAN
		line.BackgroundTransparency = if gold then 0.66 else 0.86
		line.BorderSizePixel = 0
		line.Size = UDim2.fromOffset(1, if gold then 2 else 1)
		line.ZIndex = 2
		line.Parent = constellation
		table.insert(skyLines, { frame = line, a = link.a, b = link.b, gold = gold })
	end

	local skyNodes: { SkyNode } = {}
	for index, node in SKY_NODES do
		local isGold = index == #SKY_NODES
		local halo: Frame? = nil
		if isGold then
			local haloFrame = Instance.new("Frame")
			haloFrame.Name = "GoldHalo"
			haloFrame.AnchorPoint = Vector2.new(0.5, 0.5)
			haloFrame.Size = UDim2.fromOffset(22, 22)
			haloFrame.BackgroundColor3 = GOLD
			haloFrame.BackgroundTransparency = 0.84
			haloFrame.BorderSizePixel = 0
			haloFrame.ZIndex = 2
			haloFrame.Parent = constellation
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(1, 0)
			corner.Parent = haloFrame
			halo = haloFrame
		end
		local star = Instance.new("Frame")
		star.Name = if isGold then "GoldStar" else "SkyStar" .. index
		star.AnchorPoint = Vector2.new(0.5, 0.5)
		local side = if isGold then 7 elseif index % 2 == 0 then 4 else 3
		star.Size = UDim2.fromOffset(side, side)
		star.BackgroundColor3 = if isGold then GOLD else STAR_CYAN
		star.BackgroundTransparency = if isGold then 0.05 else 0.35
		star.BorderSizePixel = 0
		star.ZIndex = 3
		star.Parent = constellation
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(1, 0)
		corner.Parent = star
		table.insert(skyNodes, { frame = star, halo = halo, nx = node[1], ny = node[2] })
	end

	-- ------------------------------------------------------------ drifting motes

	local motesLayer = Instance.new("Frame")
	motesLayer.Name = "Motes"
	motesLayer.Size = UDim2.fromScale(1, 1)
	motesLayer.BackgroundTransparency = 1
	motesLayer.BorderSizePixel = 0
	motesLayer.ZIndex = 2
	motesLayer.Parent = stage

	local motes: { Mote } = {}
	local moteCount = if lowTier then 4 else 10
	for index = 1, moteCount do
		local mote = Instance.new("Frame")
		mote.Name = "Mote" .. index
		mote.AnchorPoint = Vector2.new(0.5, 0.5)
		mote.Size = UDim2.fromOffset(3, 3)
		mote.BackgroundColor3 = if index % 2 == 0 then PAPER else STAR_CYAN
		mote.BackgroundTransparency = 0.55
		mote.BorderSizePixel = 0
		mote.ZIndex = 2
		mote.Parent = motesLayer
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(1, 0)
		corner.Parent = mote
		table.insert(motes, {
			frame = mote,
			nx = 0.05 + ((index * 0.618) % 0.9),
			ny = 0.08 + ((index * 0.37) % 0.8),
			speed = 0.18 + (index % 5) * 0.05,
			phase = index * 1.7,
			amp = 0.012 + (index % 3) * 0.007,
		})
	end

	-- ------------------------------------------------------------ phone star dust

	local starDust = Instance.new("Frame")
	starDust.Name = "StarDust"
	starDust.Size = UDim2.fromScale(1, 1)
	starDust.BackgroundTransparency = 1
	starDust.BorderSizePixel = 0
	starDust.ZIndex = 2
	starDust.Visible = false
	starDust.Parent = stage
	local dustDots: { Frame } = {}
	for index, dot in PHONE_DUST do
		local point = Instance.new("Frame")
		point.Name = "Dust" .. index
		point.AnchorPoint = Vector2.new(0.5, 0.5)
		point.Size = UDim2.fromOffset(dot[3], dot[3])
		point.BackgroundColor3 = if dot[5] == 1 then GOLD else STAR_CYAN
		point.BackgroundTransparency = dot[4]
		point.BorderSizePixel = 0
		point.ZIndex = 2
		point.Parent = starDust
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(1, 0)
		corner.Parent = point
		table.insert(dustDots, point)
	end

	-- ------------------------------------------------------------ phone GUI arc

	local phoneArc = Instance.new("Frame")
	phoneArc.Name = "PhoneArc"
	phoneArc.Size = UDim2.fromScale(1, 1)
	phoneArc.BackgroundTransparency = 1
	phoneArc.BorderSizePixel = 0
	phoneArc.ZIndex = 3
	phoneArc.Visible = false
	phoneArc.Parent = stage

	local phoneArcLines: { SkyLine } = {}
	for index, link in PHONE_ARC_LINKS do
		local gold = link.gold == true
		local line = Instance.new("Frame")
		line.Name = if gold then "PhoneGoldLine" else "PhoneLine" .. index
		line.AnchorPoint = Vector2.new(0, 0.5)
		line.BackgroundColor3 = if gold then Color3.fromRGB(255, 166, 70) else STAR_CYAN
		line.BackgroundTransparency = if gold then 0.12 else 0.38
		line.BorderSizePixel = 0
		line.Size = UDim2.fromOffset(1, if gold then 3 else 2)
		line.ZIndex = 4
		line.Parent = phoneArc
		table.insert(phoneArcLines, { frame = line, a = link.a, b = link.b, gold = gold })
	end

	-- Round 35: the phone gold glow is 48 nested circles, same smooth falloff
	-- as the world glow. Outer circle radius 30 px, inner radius 1.2 px, so
	-- no ring edge shows; the gold star frame below stays for the arc geometry
	-- and is drawn clear.
	local phoneGlowLayers: { Frame } = {}
	local phoneGlowRadii: { number } = {}
	local phoneGlowR = 30
	local phoneGlowN = 48
	local phoneGlowA = 0.9
	local phoneGlowLast = 0
	local phoneHaloOuter: Frame? = nil
	local phoneHaloInner: Frame? = nil
	for index = 1, phoneGlowN do
		local t = (index - 1) / (phoneGlowN - 1)
		local radius = phoneGlowR * (1 - t * 0.96)
		local target = phoneGlowA * (1 - (radius / phoneGlowR) ^ 2) ^ 2
		local stepAlpha = math.clamp(1 - (1 - target) / (1 - phoneGlowLast), 0, 0.9)
		phoneGlowLast = target
		local layer = Instance.new("Frame")
		layer.Name = if index == 1
			then "PhoneGoldHalo"
			elseif index == phoneGlowN then "PhoneGoldCore"
			else `PhoneGlow{index}`
		layer.AnchorPoint = Vector2.new(0.5, 0.5)
		layer.BackgroundColor3 = Color3.fromRGB(255, 125, 42):Lerp(Color3.fromRGB(255, 178, 88), t * t)
		layer.BackgroundTransparency = 1 - stepAlpha
		layer.BorderSizePixel = 0
		layer.ZIndex = 5
		layer.Parent = phoneArc
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(1, 0)
		corner.Parent = layer
		table.insert(phoneGlowLayers, layer)
		table.insert(phoneGlowRadii, radius)
		if index == 1 then
			phoneHaloOuter = layer
		elseif index == phoneGlowN then
			phoneHaloInner = layer
		end
	end
	local phoneArcHalo: Frame = phoneHaloOuter :: Frame
	local phoneArcCore: Frame = phoneHaloInner :: Frame

	local phoneArcNodes: { SkyNode } = {}
	for index, node in PHONE_ARC_NODES do
		local isGold = index == 6
		local star = Instance.new("Frame")
		star.Name = if isGold then "PhoneGoldStar" else `PhoneStar{index}`
		star.AnchorPoint = Vector2.new(0.5, 0.5)
		star.BackgroundColor3 = if isGold then Color3.fromRGB(255, 150, 55) else STAR_CYAN
		star.BackgroundTransparency = 1
		star.BorderSizePixel = 0
		star.ZIndex = 7
		star.Parent = phoneArc
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(1, 0)
		corner.Parent = star
		-- Round 37: the cold phone star keeps its box for the arc geometry and
		-- carries soft nested circles plus a small glint.
		if not isGold then
			addStarGlow(star, `PhoneStar{index}`, 20, 0.82, 1.6)
		end
		table.insert(phoneArcNodes, { frame = star, halo = nil, nx = node[1], ny = node[2] })
	end

	-- Round 37: the desktop cold stars are BillboardGui soft stars built on
	-- first use on the real SkyStar parts, so the centres and beam ends match.
	-- See MenuSky.update; they are enabled only on the desktop frame.
	local worldStars: { [number]: { billboard: BillboardGui, root: Frame } } = {}

	-- ------------------------------------------------------------ the Watcher eye far off

	-- Round 39: the Watcher eye becomes a housed eye. The capsule is a dark
	-- socket with a muted steel rim, an inner well, a clipped upper lid contour
	-- and a soft two-layer brow shadow above. GUI frames only; the opaque
	-- #124A70 iris and its 2 px cyan ring are unchanged.
	local eye = Instance.new("Frame")
	eye.Name = "WatcherEye"
	eye.AnchorPoint = Vector2.new(0.5, 0.5)
	eye.Size = UDim2.fromOffset(64, 36)
	eye.BackgroundColor3 = Color3.fromHex("03080F")
	eye.BackgroundTransparency = 0.06
	eye.BorderSizePixel = 0
	eye.ZIndex = 4
	eye.Parent = stage
	local eyeCorner = Instance.new("UICorner")
	eyeCorner.CornerRadius = UDim.new(1, 0)
	eyeCorner.Parent = eye
	local eyeStroke = Instance.new("UIStroke")
	eyeStroke.Color = Color3.fromHex("3F5F7C")
	eyeStroke.Thickness = 2
	eyeStroke.Transparency = 0.12
	eyeStroke.Parent = eye

	local socketInner = Instance.new("Frame")
	socketInner.Name = "SocketInner"
	socketInner.AnchorPoint = Vector2.new(0.5, 0.5)
	socketInner.Position = UDim2.fromScale(0.5, 0.5)
	socketInner.Size = UDim2.fromScale(0.84, 0.7)
	socketInner.BackgroundColor3 = Color3.fromHex("01040A")
	socketInner.BackgroundTransparency = 0.08
	socketInner.BorderSizePixel = 0
	socketInner.ZIndex = 4
	socketInner.Parent = eye
	local socketInnerCorner = Instance.new("UICorner")
	socketInnerCorner.CornerRadius = UDim.new(1, 0)
	socketInnerCorner.Parent = socketInner

	local lidClip = Instance.new("Frame")
	lidClip.Name = "LidClip"
	lidClip.AnchorPoint = Vector2.new(0.5, 0.5)
	lidClip.Position = UDim2.fromScale(0.5, 0.27)
	lidClip.Size = UDim2.fromScale(0.94, 0.55)
	lidClip.BackgroundTransparency = 1
	lidClip.BorderSizePixel = 0
	lidClip.ClipsDescendants = true
	lidClip.ZIndex = 4
	lidClip.Parent = eye
	local lidArc = Instance.new("Frame")
	lidArc.Name = "LidContour"
	lidArc.AnchorPoint = Vector2.new(0.5, 0.5)
	lidArc.Position = UDim2.fromScale(0.5, 0.892)
	lidArc.Size = UDim2.fromScale(0.94, 1.7)
	lidArc.BackgroundTransparency = 1
	lidArc.BorderSizePixel = 0
	lidArc.ZIndex = 4
	lidArc.Parent = lidClip
	local lidArcCorner = Instance.new("UICorner")
	lidArcCorner.CornerRadius = UDim.new(1, 0)
	lidArcCorner.Parent = lidArc
	local lidStroke = Instance.new("UIStroke")
	lidStroke.Color = Color3.fromHex("6E9AB8")
	lidStroke.Thickness = 2
	lidStroke.Transparency = 0.3
	lidStroke.Parent = lidArc

	local browSoft = Instance.new("Frame")
	browSoft.Name = "BrowShadowSoft"
	browSoft.AnchorPoint = Vector2.new(0.5, 0.5)
	browSoft.BackgroundColor3 = Color3.fromHex("01040A")
	browSoft.BackgroundTransparency = 0.68
	browSoft.BorderSizePixel = 0
	browSoft.ZIndex = 3
	browSoft.Parent = stage
	local browSoftCorner = Instance.new("UICorner")
	browSoftCorner.CornerRadius = UDim.new(1, 0)
	browSoftCorner.Parent = browSoft
	local browShadow = Instance.new("Frame")
	browShadow.Name = "BrowShadow"
	browShadow.AnchorPoint = Vector2.new(0.5, 0.5)
	browShadow.BackgroundColor3 = Color3.fromHex("01040A")
	browShadow.BackgroundTransparency = 0.4
	browShadow.BorderSizePixel = 0
	browShadow.ZIndex = 3
	browShadow.Parent = stage
	local browShadowCorner = Instance.new("UICorner")
	browShadowCorner.CornerRadius = UDim.new(1, 0)
	browShadowCorner.Parent = browShadow

	-- Round 35: the Watcher eye gets a visible iris ring and a soft warm inner
	-- glow, so it reads as an eye at a glance instead of an empty dark pill.
	local irisGlow = Instance.new("Frame")
	irisGlow.Name = "IrisGlow"
	irisGlow.AnchorPoint = Vector2.new(0.5, 0.5)
	irisGlow.Position = UDim2.fromScale(0.5, 0.5)
	irisGlow.Size = UDim2.fromOffset(18, 18)
	irisGlow.BackgroundColor3 = GOLD
	irisGlow.BackgroundTransparency = 0.78
	irisGlow.BorderSizePixel = 0
	irisGlow.ZIndex = 4
	irisGlow.Parent = eye
	local irisGlowCorner = Instance.new("UICorner")
	irisGlowCorner.CornerRadius = UDim.new(1, 0)
	irisGlowCorner.Parent = irisGlow

	local iris = Instance.new("Frame")
	iris.Name = "Iris"
	iris.AnchorPoint = Vector2.new(0.5, 0.5)
	iris.Position = UDim2.fromScale(0.5, 0.5)
	iris.Size = UDim2.fromOffset(22, 22)
	iris.BackgroundColor3 = Color3.fromHex("#124A70")
	iris.BackgroundTransparency = 0
	iris.BorderSizePixel = 0
	iris.ZIndex = 4
	iris.Parent = eye
	local irisCorner = Instance.new("UICorner")
	irisCorner.CornerRadius = UDim.new(1, 0)
	irisCorner.Parent = iris
	local irisStroke = Instance.new("UIStroke")
	irisStroke.Color = STAR_CYAN
	irisStroke.Thickness = 2
	irisStroke.Transparency = 0.1
	irisStroke.Parent = iris

	local pupil = Instance.new("Frame")
	pupil.Name = "Pupil"
	pupil.AnchorPoint = Vector2.new(0.5, 0.5)
	pupil.Position = UDim2.fromScale(0.5, 0.5)
	pupil.Size = UDim2.fromOffset(11, 11)
	pupil.BackgroundColor3 = DEEP_SPACE
	pupil.BorderSizePixel = 0
	pupil.ZIndex = 5
	pupil.Parent = eye
	local pupilCorner = Instance.new("UICorner")
	pupilCorner.CornerRadius = UDim.new(1, 0)
	pupilCorner.Parent = pupil

	local glint = Instance.new("Frame")
	glint.Name = "Glint"
	glint.AnchorPoint = Vector2.new(0.5, 0.5)
	glint.Position = UDim2.fromScale(0.64, 0.3)
	glint.Size = UDim2.fromOffset(3, 3)
	glint.BackgroundColor3 = GOLD
	glint.BackgroundTransparency = 0.15
	glint.BorderSizePixel = 0
	glint.ZIndex = 6
	glint.Parent = pupil
	local glintCorner = Instance.new("UICorner")
	glintCorner.CornerRadius = UDim.new(1, 0)
	glintCorner.Parent = glint

	-- ------------------------------------------------------------ header: serial, wordmark, rule, tagline

	local header = Instance.new("Frame")
	header.Name = "Header"
	header.AnchorPoint = Vector2.new(0.5, 0)
	header.BackgroundTransparency = 1
	header.BorderSizePixel = 0
	header.ZIndex = 5
	header.Parent = stage

	local serial = Instance.new("TextLabel")
	serial.Name = "Serial"
	serial.AnchorPoint = Vector2.new(0.5, 0)
	serial.BackgroundTransparency = 1
	serial.Text = MenuData.Serial
	serial.FontFace = Theme.Font.Holo
	serial.TextColor3 = CYAN
	serial.TextTransparency = 0.15
	serial.TextXAlignment = Enum.TextXAlignment.Center
	serial.ZIndex = 6
	serial.Parent = header
	-- Round 45: compact-only dark text stroke, toggled in apply().
	local serialStroke = Instance.new("UIStroke")
	serialStroke.Name = "CompactStroke"
	serialStroke.Color = Color3.fromHex("#05080F")
	serialStroke.Thickness = 1
	serialStroke.Transparency = 1
	serialStroke.Parent = serial

	local wordmark = Instance.new("Frame")
	wordmark.Name = "Wordmark"
	wordmark.AnchorPoint = Vector2.new(0.5, 0)
	wordmark.BackgroundTransparency = 1
	wordmark.BorderSizePixel = 0
	wordmark.ZIndex = 6
	wordmark.Parent = header
	local wordmarkLayout = Instance.new("UIListLayout")
	wordmarkLayout.FillDirection = Enum.FillDirection.Horizontal
	wordmarkLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	wordmarkLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	wordmarkLayout.SortOrder = Enum.SortOrder.LayoutOrder
	wordmarkLayout.Padding = UDim.new(0, 8)
	wordmarkLayout.Parent = wordmark

	local letters: { TextLabel } = {}
	for index = 1, #MenuData.Title do
		local letter = Instance.new("TextLabel")
		letter.Name = "Letter" .. index
		letter.LayoutOrder = index
		letter.BackgroundTransparency = 1
		letter.Text = string.sub(MenuData.Title, index, index)
		letter.FontFace = Theme.Font.Holo
		letter.TextColor3 = GOLD
		letter.TextXAlignment = Enum.TextXAlignment.Center
		letter.TextYAlignment = Enum.TextYAlignment.Center
		letter.Size = UDim2.new(0, 0, 1, 0)
		letter.AutomaticSize = Enum.AutomaticSize.X
		letter.ZIndex = 7
		letter.Parent = wordmark
		local letterGradient = Instance.new("UIGradient")
		letterGradient.Rotation = 90
		letterGradient.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromHex("#FFF0CC")),
			ColorSequenceKeypoint.new(0.55, GOLD),
			ColorSequenceKeypoint.new(1, Color3.fromHex("#E0A040")),
		})
		letterGradient.Parent = letter
		table.insert(letters, letter)
	end

	local rule = Instance.new("Frame")
	rule.Name = "GoldRule"
	rule.AnchorPoint = Vector2.new(0.5, 0)
	rule.Size = UDim2.fromOffset(240, 2)
	rule.BackgroundColor3 = GOLD
	rule.BorderSizePixel = 0
	rule.ZIndex = 6
	rule.Parent = header
	local ruleGradient = Instance.new("UIGradient")
	ruleGradient.Rotation = 0
	ruleGradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.22, 0.35),
		NumberSequenceKeypoint.new(0.5, 0),
		NumberSequenceKeypoint.new(0.78, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	ruleGradient.Parent = rule

	local ruleGlint = Instance.new("Frame")
	ruleGlint.Name = "RuleGlint"
	ruleGlint.AnchorPoint = Vector2.new(0.5, 0.5)
	ruleGlint.Position = UDim2.fromScale(0.5, 0.5)
	ruleGlint.Size = UDim2.fromOffset(26, 2)
	ruleGlint.BackgroundColor3 = Color3.fromHex("#FFF6DC")
	ruleGlint.BackgroundTransparency = 1
	ruleGlint.BorderSizePixel = 0
	ruleGlint.ZIndex = 7
	ruleGlint.Parent = rule

	local tagline = Instance.new("TextLabel")
	tagline.Name = "Tagline"
	tagline.AnchorPoint = Vector2.new(0.5, 0)
	tagline.BackgroundTransparency = 1
	tagline.Text = MenuData.Tagline
	tagline.FontFace = Theme.Font.Mono
	tagline.TextColor3 = CYAN
	tagline.TextTransparency = 0
	tagline.TextXAlignment = Enum.TextXAlignment.Center
	tagline.ZIndex = 6
	tagline.Parent = header
	local taglineStroke = Instance.new("UIStroke")
	taglineStroke.Name = "CompactStroke"
	taglineStroke.Color = Color3.fromHex("#05080F")
	taglineStroke.Thickness = 1
	taglineStroke.Transparency = 1
	taglineStroke.Parent = tagline

	return {
		constellation = constellation,
		skyLines = skyLines,
		skyNodes = skyNodes,
		motes = motes,
		starDust = starDust,
		dustDots = dustDots,
		phoneArc = phoneArc,
		phoneArcLines = phoneArcLines,
		phoneArcNodes = phoneArcNodes,
		phoneArcHalo = phoneArcHalo,
		phoneArcCore = phoneArcCore,
		phoneArcGlowLayers = phoneGlowLayers,
		phoneArcGlowRadii = phoneGlowRadii,
		worldStars = worldStars,
		ruleGlint = ruleGlint,
		eye = eye,
		browSoft = browSoft,
		browShadow = browShadow,
		iris = iris,
		irisGlow = irisGlow,
		pupil = pupil,
		header = header,
		serial = serial,
		wordmark = wordmark,
		wordmarkLayout = wordmarkLayout,
		letters = letters,
		rule = rule,
		tagline = tagline,
		eyeBaseW = 64,
		eyeBaseH = 36,
	}
end

-- Places the header, constellation, motes and Watcher eye for the current screen.
function MenuSky.apply(sky: Handles, width: number, height: number): ()
	local isCompact = height < 520 and width > height * 1.2
	local portrait = height > width * 1.05

	-- Header: wordmark size scales with the screen, with wide letter tracking.
	-- Round 33: the constellation doubled into the left sky pocket, so the
	-- desktop wordmark gives the left sky pocket to the wider arc (95 at
	-- 1920x1080, 63 at 1280x901); the compact phone wordmark hands the whole
	-- top band to the arc.
	-- Round 34: desktop wordmark grows back to about 36 percent of frame width
	-- (76 at 1280x901, 115 at 1920x1080; round 33: 63 / 95) with the same
	-- centre and a clear gap to the narrower arc.
	local wordSize = math.clamp(math.floor(math.min(width * 0.060, height * 0.16)), 32, 132)
	if isCompact then
		wordSize = math.clamp(math.floor(math.min(width * 0.0405, height * 0.066)), 23, 56)
	end
	local tracking = math.floor(wordSize * 0.18)
	local wordHeight = math.ceil(wordSize * 1.18)
	local serialSize = if isCompact then 10 else 12
	local serialHeight = serialSize + 4
	local taglineSize = if isCompact then 10 elseif portrait then 13 else 15
	local taglineHeight = taglineSize + 5
	local ruleWidth = if isCompact
		then math.min(180, math.floor(width * 0.3))
		else math.clamp(math.floor(width * 0.2), 180, 320)
	local headerHeight = serialHeight + 4 + wordHeight + 4 + 2 + 4 + taglineHeight
	-- Round 23: on the desktop landscape layout the header sits higher, so the
	-- tagline clears the wall boards and the record board frame below it.
	-- Round 33: the compact header sits higher too, so the smaller wordmark
	-- clears the TRIALS board header and the top band stays with the arc.
	local centerY = height * (if portrait then 0.22 elseif isCompact then 0.20 else 0.14)
	local headerTop = math.max(8, math.floor(centerY - headerHeight / 2))
	sky.header.Position = UDim2.fromOffset(width / 2, headerTop)
	sky.header.Size = UDim2.fromOffset(width, headerHeight)

	local serialY = 0
	sky.serial.Size = UDim2.new(1, 0, 0, serialHeight)
	sky.serial.Position = UDim2.new(0.5, 0, 0, serialY)
	sky.serial.TextSize = serialSize
	-- Round 45: compact cyan lines over sky/boards get full strength + stroke.
	sky.serial.TextTransparency = if isCompact then 0 else 0.15
	local serialStroke = sky.serial:FindFirstChild("CompactStroke")
	if serialStroke and serialStroke:IsA("UIStroke") then
		serialStroke.Transparency = if isCompact then 0.35 else 1
	end

	local wordY = serialY + serialHeight + 4
	sky.wordmark.Size = UDim2.new(1, 0, 0, wordHeight)
	sky.wordmark.Position = UDim2.new(0.5, 0, 0, wordY)
	sky.wordmarkLayout.Padding = UDim.new(0, tracking)
	for _, letter in sky.letters do
		letter.TextSize = wordSize
	end

	local ruleY = wordY + wordHeight + 4
	sky.rule.Size = UDim2.fromOffset(ruleWidth, 2)
	sky.rule.Position = UDim2.new(0.5, 0, 0, ruleY)

	local taglineY = ruleY + 2 + 4
	sky.tagline.Size = UDim2.new(1, 0, 0, taglineHeight)
	sky.tagline.Position = UDim2.new(0.5, 0, 0, taglineY)
	sky.tagline.TextSize = taglineSize
	local taglineStroke = sky.tagline:FindFirstChild("CompactStroke")
	if taglineStroke and taglineStroke:IsA("UIStroke") then
		taglineStroke.Transparency = if isCompact then 0.35 else 1
	end

	-- Constellation motif spans the top sky band, behind the header.
	local bandHeight = height * 0.42
	sky.constellation.Size = UDim2.new(1, 0, 0, bandHeight)
	local nodePts: { { x: number, y: number } } = {}
	for index, node in SKY_NODES do
		local px = node[1] * width
		local py = node[2] * bandHeight
		nodePts[index] = { x = px, y = py }
		local star = sky.skyNodes[index]
		star.frame.Position = UDim2.fromOffset(px, py)
		if star.halo then
			star.halo.Position = UDim2.fromOffset(px, py)
		end
	end
	for _, link in sky.skyLines do
		local a = nodePts[link.a]
		local b = nodePts[link.b]
		local dx = b.x - a.x
		local dy = b.y - a.y
		link.frame.Position = UDim2.fromOffset(a.x, a.y)
		link.frame.Rotation = math.deg(math.atan2(dy, dx))
		link.frame.Size = UDim2.fromOffset(math.max(1, math.sqrt(dx * dx + dy * dy)), if link.gold then 2 else 1)
	end

	-- Motes and the Watcher eye.
	for _, mote in sky.motes do
		mote.frame.Position = UDim2.fromOffset(mote.nx * width, mote.ny * height)
	end
	-- Round 33: the phone star dust only shows on the compact frame.
	-- Round 34: on the compact frame the GUI arc takes over from the faint
	-- desktop motif and the world arc (hidden in MenuScene).
	sky.starDust.Visible = isCompact
	sky.constellation.Visible = not isCompact
	sky.phoneArc.Visible = isCompact
	if isCompact then
		local arcScale = width / 568
		for index, dot in PHONE_DUST do
			local point = sky.dustDots[index]
			if point then
				point.Position = UDim2.fromOffset(dot[1] * width, dot[2] * height)
			end
		end
		local phonePts: { { x: number, y: number } } = {}
		for index, node in PHONE_ARC_NODES do
			local px = node[1] * arcScale
			local py = node[2] * arcScale
			phonePts[index] = { x = px, y = py }
			local star = sky.phoneArcNodes[index]
			star.frame.Position = UDim2.fromOffset(px, py)
			star.frame.Size = UDim2.fromOffset(node[3] * 2 * arcScale, node[3] * 2 * arcScale)
		end
		local gold = phonePts[6]
		for index, layer in sky.phoneArcGlowLayers do
			local radius = sky.phoneArcGlowRadii[index] * arcScale
			layer.Position = UDim2.fromOffset(gold.x, gold.y)
			layer.Size = UDim2.fromOffset(radius * 2, radius * 2)
		end
		for _, link in sky.phoneArcLines do
			local a = phonePts[link.a]
			local b = phonePts[link.b]
			local dx = b.x - a.x
			local dy = b.y - a.y
			link.frame.Position = UDim2.fromOffset(a.x, a.y)
			link.frame.Rotation = math.deg(math.atan2(dy, dx))
			link.frame.Size = UDim2.fromOffset(math.max(1, math.sqrt(dx * dx + dy * dy)), if link.gold then 3 else 2)
		end
	end
	if isCompact then
		sky.eyeBaseW, sky.eyeBaseH = 44, 24
		sky.eye.Position = UDim2.fromOffset(width * 0.91, height * 0.3)
	elseif portrait then
		sky.eyeBaseW, sky.eyeBaseH = 52, 28
		sky.eye.Position = UDim2.fromOffset(width * 0.78, height * 0.4)
	else
		-- Round 23: on the desktop landscape layout the eye sits higher so it
		-- clears the record board frame in the hub's resting frame.
		sky.eyeBaseW, sky.eyeBaseH = 64, 36
		sky.eye.Position = UDim2.fromOffset(width - 120, height * 0.17)
	end
	sky.eye.Size = UDim2.fromOffset(sky.eyeBaseW, sky.eyeBaseH)
	local eyeW = sky.eyeBaseW
	local eyeH = sky.eyeBaseH
	local eyeX = sky.eye.Position.X.Offset
	local eyeY = sky.eye.Position.Y.Offset
	sky.browSoft.Position = UDim2.fromOffset(eyeX, math.floor(eyeY - eyeH * 0.52))
	sky.browSoft.Size = UDim2.fromOffset(math.floor(eyeW * 1.28), math.floor(eyeH * 0.78))
	sky.browShadow.Position = UDim2.fromOffset(eyeX, math.floor(eyeY - eyeH * 0.5))
	sky.browShadow.Size = UDim2.fromOffset(math.floor(eyeW * 1.08), math.floor(eyeH * 0.52))
end

-- The small live details: drifting motes, constellation drift, gold-rule glint,
-- and the Watcher eye that looks around and blinks. It sits inside the menu's
-- single render loop. Reduce Motion and touch-only devices keep it still.
function MenuSky.update(sky: Handles, elapsed: number, width: number, height: number, lowTier: boolean): ()
	if lowTier or not UIKit.motionEnabled() then
		return
	end
	for _, mote in sky.motes do
		local x = (mote.nx + math.sin(elapsed * mote.speed + mote.phase) * mote.amp) * width
		local y = (mote.ny + math.cos(elapsed * mote.speed * 0.8 + mote.phase) * mote.amp * 0.8) * height
		mote.frame.Position = UDim2.fromOffset(x, y)
	end
	if sky.phoneArc.Visible then
		for _, entry in sky.worldStars do
			entry.billboard.Enabled = false
		end
	else
		local camera = workspace.CurrentCamera
		-- Round 45: resolve the SkySpin stars once and cache them; the old code
		-- ran a recursive FindFirstChild plus six name lookups every frame.
		if sky.spinParts == nil then
			local spin = workspace:FindFirstChild("SkySpin", true)
			if spin then
				local parts: { [number]: BasePart } = {}
				for _, index in { 1, 2, 3, 4, 5, 7 } do
					local part = spin:FindFirstChild(`SkyStar{index}`)
					if part and part:IsA("BasePart") then
						parts[index] = part
					end
				end
				sky.spinParts = parts
			end
		end
		if camera and sky.spinParts then
			local right = camera.CFrame.RightVector
			for _, index in { 1, 2, 3, 4, 5, 7 } do
				local starPart = sky.spinParts[index]
				if starPart and starPart.Parent ~= nil then
					local entry = sky.worldStars[index]
					if not entry then
						local billboard = Instance.new("BillboardGui")
						billboard.Name = `SkyStarSoft{index}`
						billboard.AlwaysOnTop = true
						billboard.LightInfluence = 0
						billboard.MaxDistance = 2400
						billboard.Size = UDim2.fromOffset(48, 48)
						billboard.Adornee = starPart
						billboard.Parent = starPart
						local root = Instance.new("Frame")
						root.Name = `WorldStar{index}`
						root.AnchorPoint = Vector2.new(0.5, 0.5)
						root.Position = UDim2.fromScale(0.5, 0.5)
						root.Size = UDim2.fromScale(1, 1)
						root.BackgroundTransparency = 1
						root.BorderSizePixel = 0
						root.ZIndex = 2
						root.Parent = billboard
						addStarGlow(root, `WorldStar{index}`, 20, 0.82, 1)
						entry = { billboard = billboard, root = root }
						sky.worldStars[index] = entry
					end
					entry.billboard.Enabled = true
					local pos = starPart.Position
					local vp = camera:WorldToViewportPoint(pos)
					local vpRight = camera:WorldToViewportPoint(pos + right * (starPart.Size.X * 0.5))
					local radius = math.max(4, (Vector2.new(vpRight.X, vpRight.Y) - Vector2.new(vp.X, vp.Y)).Magnitude)
					entry.billboard.Size = UDim2.fromOffset(radius * 2, radius * 2)
				end
			end
		end
	end
	sky.constellation.Position = UDim2.fromOffset(math.sin(elapsed * 0.06) * 8, math.cos(elapsed * 0.05) * 4)
	local halo = sky.skyNodes[#sky.skyNodes].halo
	if halo then
		halo.BackgroundTransparency = 0.78 + 0.1 * (0.5 + 0.5 * math.sin(elapsed * 1.2))
	end
	local rule = Anim.World.GoldRule
	local cycle = (elapsed % rule.Period) / rule.Period
	local glide = math.clamp((cycle - rule.Start) / (rule.End - rule.Start), 0, 1)
	local eased = Ease.apply(rule.Ease, glide)
	sky.ruleGlint.Position = UDim2.new(0.12 + eased * 0.76, 0, 0.5, 0)
	sky.ruleGlint.BackgroundTransparency = if cycle > rule.Start and cycle < rule.End then 0.1 else 1
	local watcher = Anim.Watcher
	local blinkCycle = elapsed % watcher.BlinkPeriod
	local blinkStart = watcher.BlinkPeriod - watcher.BlinkSeconds
	local open = 1
	if blinkCycle >= blinkStart then
		local b = (blinkCycle - blinkStart) / watcher.BlinkSeconds
		local close = if b < 0.45 then Ease.inQuad(b / 0.45) else 1 - Ease.outQuad((b - 0.45) / 0.55)
		open = 1 - 0.88 * close
	end
	sky.eye.Size = UDim2.fromOffset(sky.eyeBaseW, math.max(3, math.floor(sky.eyeBaseH * open)))
	sky.iris.Size = UDim2.fromOffset(22, math.max(3, math.floor(22 * open)))
	sky.irisGlow.Size = UDim2.fromOffset(18, math.max(3, math.floor(18 * open)))
	-- Scan gently on its own, then lean toward the pointer when it is near.
	local scanX = math.sin(elapsed * 0.23) * 0.16
	local scanY = math.sin(elapsed * 0.31) * 0.05
	local pointer = UserInputService:GetMouseLocation()
	local eyeX = sky.eye.Position.X.Offset
	local eyeY = sky.eye.Position.Y.Offset
	local leanX = math.clamp((pointer.X - eyeX) / math.max(1, width) * 0.9, -0.2, 0.2)
	local leanY = math.clamp((pointer.Y - eyeY) / math.max(1, height) * 1.2, -0.12, 0.12)
	local attention = Ease.inOutSine(Ease.wave(elapsed, 3.6, 0.2))
	sky.pupil.Position = UDim2.fromScale(
		0.5 + scanX * (1 - attention * 0.4) + leanX * attention,
		0.5 + scanY * (1 - attention * 0.4) + leanY * attention
	)
end

return MenuSky
