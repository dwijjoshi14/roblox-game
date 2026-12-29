--!strict
--[[
	LoadingBuild.luau
	Creates the three 2D parallax layers, dial, hands, vignette, wisp and flash for
	LoadingScreen. Returns the handles the animator drives. See docs/design/title-sequence.md.
--]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local MenuData = require(Shared:WaitForChild("MenuData"))
local Palette = require(Shared:WaitForChild("Palette"))
local Theme = require(Shared:WaitForChild("Theme"))
local LoadingLayout = require(script.Parent:WaitForChild("LoadingLayout"))
local MenuTextures = require(script.Parent:WaitForChild("MenuTextures"))
local GOLD = Palette.StarGold
local PAPER = Palette.Paper
local NIGHT = Color3.fromHex("#0B1426")
local DEEP = Color3.fromHex("#03060F")
local VIOLET = Color3.fromHex("#3A2A6E")
local NEBULA_BLUE = Color3.fromHex("#1F3A8A")
local STAR_CYAN = Color3.fromHex("#BFD8FF")
local BRASS = Color3.fromHex("#9C7A45")
local BRASS_LIGHT = Color3.fromHex("#E0B86A")
local INK = Color3.fromHex("#8C97B8")
local FLASH_WHITE = Color3.fromHex("#FFF6DC")

local function make(className: string, props: { [string]: any }?): any
	local inst = Instance.new(className) :: any
	if props then
		for key, value in props do
			inst[key] = value
		end
	end
	return inst
end
local function circle(frame: Frame)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = frame
end
local function stroke(frame: Frame, color: Color3, thickness: number, alpha: number): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Transparency = alpha
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = frame
	return s
end

type Drift = {
	frame: Frame,
	rule: Frame?,
	x: number,
	y: number,
	vx: number,
	vy: number,
	spin: number,
	rot: number,
	alpha: number,
}

type Star = {
	frame: Frame,
	nx: number,
	ny: number,
	phase: number,
	base: number,
}

type SkyLine = {
	frame: Frame,
	ax: number,
	ay: number,
	bx: number,
	by: number,
	delay: number,
	height: number,
}

type Gear = { frame: ImageLabel, speed: number, phase: number }

local LoadingBuild = {}

export type Handles = { [string]: any }

function LoadingBuild.build(root: Frame, width: number, height: number): Handles
	-- ============================================================== FAR layer

	local farLayer = make("Frame", {
		Name = "FarLayer",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 1,
		Parent = root,
	})

	-- Flat colour until the star field id is pasted in; then the field shows the
	-- seamless star tile (sky_star_field.png) over the same gradient.
	local field = make("ImageLabel", {
		Name = "Field",
		Position = UDim2.fromOffset(-24, -24),
		Size = UDim2.new(1, 48, 1, 48),
		BorderSizePixel = 0,
		BackgroundColor3 = NIGHT,
		ZIndex = 1,
		Parent = farLayer,
	})
	MenuTextures.applyImage(field, "StarField", { Transparency = 0.2 })
	-- The star tile is mostly clear pixels. Keep the field's own navy gradient
	-- behind it, so the loading screen is fully opaque and nothing from the
	-- menu behind it can show through at the edges.
	field.BackgroundTransparency = 0
	local fieldGradient = Instance.new("UIGradient")
	fieldGradient.Rotation = 90
	fieldGradient.Color = ColorSequence.new(NIGHT, DEEP)
	fieldGradient.Parent = field

	local nebulae: { { frame: Frame, nx: number, ny: number, phase: number } } = {}
	-- Two large soft discs only: one violet top right, one blue bottom left.
	local nebulaSpecs = {
		{ nx = 0.74, ny = 0.24, size = 0.7, color = VIOLET, alpha = 0.34, phase = 0.0 },
		{ nx = 0.2, ny = 0.64, size = 0.62, color = NEBULA_BLUE, alpha = 0.32, phase = 1.7 },
	}
	for _, spec in nebulaSpecs do
		-- Flat nebula disc by default; the nebula gradient image tints over it once the id
		-- is in. The disc stays the fallback colour.
		local blob = make("ImageLabel", {
			Name = "Nebula",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromScale(spec.size, spec.size),
			BorderSizePixel = 0,
			BackgroundColor3 = spec.color,
			BackgroundTransparency = spec.alpha,
			ZIndex = 1,
			Parent = farLayer,
		})
		circle(blob)
		MenuTextures.applyImage(blob, "Nebula", { Tint = spec.color, Transparency = 0.24 })
		local aspect = Instance.new("UIAspectRatioConstraint")
		aspect.AspectRatio = 1
		aspect.Parent = blob
		table.insert(nebulae, { frame = blob, nx = spec.nx, ny = spec.ny, phase = spec.phase })
	end

	-- Dust lanes: two dark pills that cross the nebula band, so the sky reads as
	-- layered depth instead of a flat gradient. They drift slowly in LoadingScreen.
	local dustLanes: { { frame: Frame, nx: number, ny: number, rot: number, phase: number } } = {}
	local dustSpecs = {
		{ nx = 0.4, ny = 0.3, w = 0.86, h = 0.05, rot = -16, alpha = 0.36, phase = 0.0 },
	}
	for _, spec in dustSpecs do
		local lane = make("Frame", {
			Name = "DustLane",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(spec.nx, spec.ny),
			Size = UDim2.fromScale(spec.w, spec.h),
			BorderSizePixel = 0,
			BackgroundColor3 = DEEP,
			BackgroundTransparency = spec.alpha,
			Rotation = spec.rot,
			ZIndex = 1,
			Parent = farLayer,
		})
		circle(lane)
		table.insert(dustLanes, { frame = lane, nx = spec.nx, ny = spec.ny, rot = spec.rot, phase = spec.phase })
	end

	local stars: { Star } = {}
	local starCount = LoadingLayout.FramePlan.stars
	for index = 1, starCount do
		local nx: number
		local ny: number
		if index <= 7 then
			local t = (index - 1) / 6
			nx = 0.06 + t * 0.5
			ny = 0.05 + math.abs(math.sin(index * 0.9)) * 0.22
		elseif index <= 12 then
			local t = (index - 8) / 4
			nx = 0.56 + t * 0.4
			ny = 0.34 - math.abs(math.sin(index * 1.3)) * 0.2
		else
			nx = 0.04 + ((index * 0.37) % 0.9)
			ny = 0.04 + ((index * 0.23) % 0.9)
		end
		-- Star 7 is the one gold accent star: the story's single warm point.
		local isGold = index == 7
		local size = if isGold then 4 elseif index <= 12 then 3 else 2
		local frame = make("Frame", {
			Name = if isGold then "GoldStar" elseif index <= 12 then "StarNode" else "Star",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(size, size),
			BorderSizePixel = 0,
			BackgroundColor3 = if isGold then GOLD elseif index <= 12 then STAR_CYAN else PAPER,
			BackgroundTransparency = if isGold then 0.02 elseif index <= 12 then 0.05 else 0.45,
			ZIndex = 3,
			Parent = farLayer,
		})
		circle(frame)
		table.insert(stars, { frame = frame, nx = nx, ny = ny, phase = index * 0.7, base = size })
	end

	-- Soft gold halo behind the accent star: the one warm point in the sky.
	local goldHalo = make("Frame", {
		Name = "GoldHalo",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(20, 20),
		BorderSizePixel = 0,
		BackgroundColor3 = GOLD,
		BackgroundTransparency = 0.84,
		ZIndex = 2,
		Parent = farLayer,
	})
	circle(goldHalo)

	-- Constellation lines: cold and faint, with exactly one gold accent line from
	-- the gold star down to the last star of its chain.
	local skyLines: { SkyLine } = {}
	local function addLine(a: number, b: number, delay: number, accent: boolean?)
		local lineHeight = if accent then 2 else 1
		local line = make("Frame", {
			Name = if accent then "ConstellationLineGold" else "ConstellationLine",
			AnchorPoint = Vector2.new(0, 0.5),
			Size = UDim2.fromOffset(0, lineHeight),
			BorderSizePixel = 0,
			BackgroundColor3 = if accent then GOLD else STAR_CYAN,
			BackgroundTransparency = if accent then 0.12 else 0.58,
			ZIndex = 2,
			Parent = farLayer,
		})
		table.insert(skyLines, {
			frame = line,
			ax = stars[a].nx,
			ay = stars[a].ny,
			bx = stars[b].nx,
			by = stars[b].ny,
			delay = delay,
			height = lineHeight,
		})
	end
	-- Three links only: a short chain that ends on the gold star.
	addLine(4, 5, 0.9)
	addLine(5, 6, 1.15)
	addLine(6, 7, 1.4, true)

	local shootingHead = make("Frame", {
		Name = "ShootingStarHead",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(4, 4),
		BorderSizePixel = 0,
		BackgroundColor3 = PAPER,
		BackgroundTransparency = 1,
		ZIndex = 3,
		Parent = farLayer,
	})
	circle(shootingHead)
	local shootingTail = make("Frame", {
		Name = "ShootingStarTail",
		AnchorPoint = Vector2.new(0, 0.5),
		Size = UDim2.fromOffset(0, 1),
		BorderSizePixel = 0,
		BackgroundColor3 = STAR_CYAN,
		BackgroundTransparency = 1,
		ZIndex = 2,
		Parent = farLayer,
	})

	-- ============================================================== MID layer

	local midLayer = make("Frame", {
		Name = "MidLayer",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 4,
		Parent = root,
	})

	local gears: { Gear } = {}
	-- Gears are sized and placed off the hero dial in LoadingPlace, so they scale
	-- with the clock on every screen. Offsets are fractions of the dial size.
	-- Two gears, one each side of the dial, turning very slowly.
	local gearSpecs = {
		{ ox = -0.42, oy = -0.36, frac = 0.54, speed = -1.6, phase = 0.0 },
		{ ox = 0.44, oy = -0.16, frac = 0.4, speed = 2.2, phase = 1.1 },
	}
	for _, spec in gearSpecs do
		local sizePx = math.max(width, height) * spec.frac * 0.5
		local gear = make("ImageLabel", {
			Name = "Gear",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(sizePx, sizePx),
			BackgroundColor3 = BRASS,
			BackgroundTransparency = 0.55,
			BorderSizePixel = 0,
			ZIndex = 4,
			Parent = midLayer,
		})
		MenuTextures.applyImage(gear, "BrassPatina", { Tint = BRASS_LIGHT, Transparency = 0.3 })
		gear:SetAttribute("OX", spec.ox)
		gear:SetAttribute("OY", spec.oy)
		gear:SetAttribute("FRAC", spec.frac)
		circle(gear)
		stroke(gear, BRASS, 2, 0.35)
		for tooth = 1, 2 do
			local angle = math.rad((tooth - 1) * 180)
			local toothFrame = make("Frame", {
				Name = "Tooth",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5 + math.sin(angle) * 0.58, 0.5 - math.cos(angle) * 0.58),
				Size = UDim2.fromScale(0.3, 0.14),
				BorderSizePixel = 0,
				BackgroundColor3 = BRASS,
				BackgroundTransparency = 0.55,
				Rotation = (tooth - 1) * 180,
				ZIndex = 4,
				Parent = gear,
			})
			circle(toothFrame)
		end
		table.insert(gears, { frame = gear, speed = spec.speed, phase = spec.phase })
	end

	local pages: { Drift } = {}
	local pageCount = LoadingLayout.FramePlan.pages
	local rulePages = LoadingLayout.FramePlan.pageRules
	for index = 1, pageCount do
		local depth = if index <= pageCount - 1 then 2 else 3
		local wSize = if depth == 1 then 10 elseif depth == 2 then 16 else 25
		local hSize = if depth == 1 then 13 elseif depth == 2 then 21 else 33
		local pageAlpha = if depth == 1 then 0.86 elseif depth == 2 then 0.78 else 0.62
		local page = make("ImageLabel", {
			Name = if depth == 3 then "NearPage" else "Page",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(wSize + math.random() * 4, hSize + math.random() * 5),
			BorderSizePixel = 0,
			BackgroundColor3 = PAPER,
			BackgroundTransparency = pageAlpha,
			Rotation = math.random() * 360,
			ZIndex = if depth == 3 then 12 else depth + 3,
			Parent = midLayer,
		})
		-- Real paper fibres (paper_fibre.png) once the id is in; flat paper colour until then.
		MenuTextures.applyImage(page, "Paper", { Transparency = pageAlpha })
		local rule: Frame? = nil
		if depth == 3 and index > pageCount - rulePages then
			local ink = make("Frame", {
				Name = "PageRule",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(0.62, 0.07),
				BorderSizePixel = 0,
				BackgroundColor3 = INK,
				BackgroundTransparency = 0.45,
				ZIndex = 13,
				Parent = page,
			})
			rule = ink
		end
		local angle = (index / pageCount) * math.pi * 2 + 0.4
		local startX = 0.5 + math.cos(angle) * 0.62
		local startY = 0.5 + math.sin(angle) * 0.62
		local speed = if depth == 1 then 3 elseif depth == 2 then 5 else 8
		local toX = 0.5 - startX
		local toY = 0.5 - startY
		local len = math.max(0.001, math.sqrt(toX * toX + toY * toY))
		table.insert(pages, {
			frame = page,
			rule = rule,
			x = startX * width,
			y = startY * height,
			vx = (toX / len) * speed,
			vy = (toY / len) * speed,
			spin = (if index % 2 == 0 then 1 else -1) * (8 + depth * 9),
			rot = math.random() * 360,
			alpha = if depth == 1 then 0.86 elseif depth == 2 then 0.78 else 0.62,
		})
	end

	-- ============================================================== NEAR layer: the clock

	local nearLayer = make("Frame", {
		Name = "NearLayer",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 6,
		Parent = root,
	})

	local dial = make("Frame", {
		Name = "ClockDial",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 6,
		Parent = nearLayer,
	})

	-- Bloom behind the rim: two soft discs that sit outside the face.
	local bloomOuter = make("Frame", {
		Name = "RimBloomOuter",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1.36, 1.36),
		BorderSizePixel = 0,
		BackgroundColor3 = GOLD,
		BackgroundTransparency = 0.88,
		ZIndex = 1,
		Parent = dial,
	})
	circle(bloomOuter)
	local bloomInner = make("Frame", {
		Name = "RimBloomInner",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1.1, 1.1),
		BorderSizePixel = 0,
		BackgroundColor3 = BRASS_LIGHT,
		BackgroundTransparency = 0.78,
		ZIndex = 1,
		Parent = dial,
	})
	circle(bloomInner)

	-- Dial face: deep navy by default; gold leaf glints across it once the id is in.
	local face = make("ImageLabel", {
		Name = "Face",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.985, 0.985),
		BackgroundColor3 = Color3.fromHex("#0A1226"),
		BackgroundTransparency = 0.22,
		BorderSizePixel = 0,
		ZIndex = 2,
		Parent = dial,
	})
	MenuTextures.applyImage(face, "GoldLeaf", { Tint = BRASS_LIGHT, Transparency = 0.62 })
	circle(face)
	local faceStroke = stroke(face, BRASS_LIGHT, 4, 0.05)
	faceStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border

	local outerRim = make("Frame", {
		Name = "OuterRim",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 3,
		Parent = dial,
	})
	circle(outerRim)
	stroke(outerRim, BRASS_LIGHT, 3, 0.1)

	local innerRing = make("Frame", {
		Name = "InnerRing",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.74, 0.74),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 3,
		Parent = dial,
	})
	circle(innerRing)
	stroke(innerRing, BRASS, 1, 0.45)

	for tick = 0, 11 do
		local angle = math.rad(tick * 30)
		local cardinal = tick % 3 == 0
		local mark = make("Frame", {
			Name = "Tick",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5 + math.sin(angle) * 0.44, 0.5 - math.cos(angle) * 0.44),
			Size = if cardinal then UDim2.fromOffset(3, 12) else UDim2.fromOffset(2, 7),
			BorderSizePixel = 0,
			BackgroundColor3 = BRASS_LIGHT,
			BackgroundTransparency = if cardinal then 0.15 else 0.4,
			Rotation = tick * 30,
			ZIndex = 4,
			Parent = dial,
		})
		mark.Name = "Tick"
	end

	for index, numeral in MenuData.Loading.Numerals do
		local angle = math.rad((index - 1) * 30)
		local label = make("TextLabel", {
			Name = "Numeral" .. index,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5 + math.sin(angle) * 0.345, 0.5 - math.cos(angle) * 0.345),
			Size = UDim2.fromScale(0.17, 0.09),
			BackgroundTransparency = 1,
			Text = numeral,
			FontFace = Theme.Font.Mono,
			TextColor3 = BRASS_LIGHT,
			TextTransparency = 0.12,
			TextScaled = true,
			ZIndex = 5,
			Parent = dial,
		})
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = 18
		limit.MinTextSize = 7
		limit.Parent = label
	end

	-- Gold leaf sheen over the rim and the numerals: one textured disc, fully clear
	-- until the gold leaf id is pasted in (then the rim and numerals read as leaf).
	local goldLeafBand = make("ImageLabel", {
		Name = "GoldLeafBand",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.97, 0.97),
		BorderSizePixel = 0,
		BackgroundTransparency = 1,
		ZIndex = 6,
		Parent = dial,
	})
	circle(goldLeafBand)
	MenuTextures.applyImage(goldLeafBand, "GoldLeaf", {
		Tint = Color3.fromHex("#FFE6AE"),
		Transparency = 0.7,
		EmptyTransparent = true,
	})

	-- Five stage pips: one per named loading step. LoadingScreen lights them
	-- gold as each real stage reports in, and the bar and percent track the
	-- same real load.
	local stagePips: { Frame } = {}
	for index = 1, LoadingLayout.FramePlan.stagePips do
		local pip = make("Frame", {
			Name = "StagePip" .. index,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(6, 6),
			BorderSizePixel = 0,
			BackgroundColor3 = GOLD,
			BackgroundTransparency = 0.82,
			ZIndex = 20,
			Parent = root,
		})
		circle(pip)
		table.insert(stagePips, pip)
	end

	local function makeHand(name: string, length: number, thickness: number, color: Color3, alpha: number): Frame
		return make("Frame", {
			Name = name,
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(thickness, length),
			BorderSizePixel = 0,
			BackgroundColor3 = color,
			BackgroundTransparency = alpha,
			ZIndex = 7,
			Parent = dial,
		})
	end
	local hourHand = makeHand("HourHand", 0.24, 0.028, BRASS_LIGHT, 0.05)
	local minuteHand = makeHand("MinuteHand", 0.36, 0.018, PAPER, 0.15)
	local secondHand = makeHand("ProgressSecondHand", 0.445, 0.012, GOLD, 0.02)

	-- Hub: soot stone once the id is in, flat dark navy until then.
	local hub = make("ImageLabel", {
		Name = "Hub",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.3, 0.3),
		BorderSizePixel = 0,
		BackgroundColor3 = Color3.fromHex("#071023"),
		BackgroundTransparency = 0.1,
		ZIndex = 8,
		Parent = dial,
	})
	MenuTextures.applyImage(hub, "SootStone", { Transparency = 0.12 })
	circle(hub)
	stroke(hub, GOLD, 2, 0.1)

	-- ============================================================== vignette, wisp, flash

	local vignetteTop = make("Frame", {
		Name = "VignetteTop",
		Size = UDim2.new(1, 0, 0.2, 0),
		BorderSizePixel = 0,
		BackgroundColor3 = DEEP,
		BackgroundTransparency = 0.15,
		ZIndex = 16,
		Parent = root,
	})
	local vignetteTopGradient = Instance.new("UIGradient")
	vignetteTopGradient.Rotation = 90
	vignetteTopGradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.05),
		NumberSequenceKeypoint.new(0.55, 0.55),
		NumberSequenceKeypoint.new(1, 1),
	})
	vignetteTopGradient.Parent = vignetteTop

	local vignetteBottom = make("Frame", {
		Name = "VignetteBottom",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0.24, 0),
		BorderSizePixel = 0,
		BackgroundColor3 = DEEP,
		BackgroundTransparency = 0.12,
		ZIndex = 16,
		Parent = root,
	})
	local vignetteBottomGradient = Instance.new("UIGradient")
	vignetteBottomGradient.Rotation = -90
	vignetteBottomGradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.05),
		NumberSequenceKeypoint.new(0.55, 0.55),
		NumberSequenceKeypoint.new(1, 1),
	})
	vignetteBottomGradient.Parent = vignetteBottom

	-- The small ghost: a pale rounded wisp with two dark eyes and a soft halo.
	-- Round 10: larger, with larger eyes, and it floats outside the dial rim so
	-- it no longer reads as a stray glyph on the rim.
	local ghost = make("Frame", {
		Name = "Ghost",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(20, 22),
		BorderSizePixel = 0,
		BackgroundColor3 = Color3.fromHex("#DCEBFF"),
		BackgroundTransparency = 0.22,
		ZIndex = 17,
		Parent = root,
	})
	local ghostCorner = Instance.new("UICorner")
	ghostCorner.CornerRadius = UDim.new(0.5, 0)
	ghostCorner.Parent = ghost
	stroke(ghost, STAR_CYAN, 1, 0.35)
	local ghostGlow = make("Frame", {
		Name = "GhostGlow",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(46, 46),
		BorderSizePixel = 0,
		BackgroundColor3 = STAR_CYAN,
		BackgroundTransparency = 0.9,
		ZIndex = 16,
		Parent = ghost,
	})
	circle(ghostGlow)
	local ghostEyes: { Frame } = {}
	for eyeIndex = 1, LoadingLayout.FramePlan.ghostEyes do
		local eye = make("Frame", {
			Name = "GhostEye" .. eyeIndex,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(if eyeIndex == 1 then 0.32 else 0.68, 0.4),
			Size = UDim2.fromOffset(4, 5),
			BorderSizePixel = 0,
			BackgroundColor3 = Color3.fromHex("#0B1426"),
			ZIndex = 18,
			Parent = ghost,
		})
		circle(eye)
		table.insert(ghostEyes, eye)
	end

	local flash = make("Frame", {
		Name = "SnapFlashLine",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(0, 2),
		BorderSizePixel = 0,
		BackgroundColor3 = FLASH_WHITE,
		BackgroundTransparency = 1,
		ZIndex = 18,
		Parent = root,
	})

	return {
		farLayer = farLayer,
		field = field,
		fieldGradient = fieldGradient,
		nebulae = nebulae,
		nebulaSpecs = nebulaSpecs,
		dustLanes = dustLanes,
		stars = stars,
		goldHalo = goldHalo,
		starCount = starCount,
		skyLines = skyLines,
		addLine = addLine,
		shootingHead = shootingHead,
		shootingTail = shootingTail,
		midLayer = midLayer,
		gears = gears,
		gearSpecs = gearSpecs,
		pages = pages,
		pageCount = pageCount,
		rulePages = rulePages,
		nearLayer = nearLayer,
		dial = dial,
		bloomOuter = bloomOuter,
		bloomInner = bloomInner,
		face = face,
		faceStroke = faceStroke,
		outerRim = outerRim,
		innerRing = innerRing,
		stagePips = stagePips,
		goldLeafBand = goldLeafBand,
		makeHand = makeHand,
		hourHand = hourHand,
		minuteHand = minuteHand,
		secondHand = secondHand,
		hub = hub,
		vignetteTop = vignetteTop,
		vignetteTopGradient = vignetteTopGradient,
		vignetteBottom = vignetteBottom,
		vignetteBottomGradient = vignetteBottomGradient,
		ghost = ghost,
		ghostGlow = ghostGlow,
		ghostEyes = ghostEyes,
		flash = flash,
	}
end

return LoadingBuild
