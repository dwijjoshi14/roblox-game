--!strict
--[[
	LoadingScreen.luau
	The first screen of MERIDIAN, to the reference level and past it because this one moves.

	Layers, back to front:
	  1. Deep navy field with three drifting nebula blobs and a star field.
	  2. Two constellations that draw themselves in point by point, and a shooting star.
	  3. A brass clock face with roman numerals, tick marks, three turning gears, running
	     hands, the whole dial turning slowly backwards with a forward snap every 4.5 s.
	  4. A train silhouette at the bottom edge with lit gold windows, sliding past slowly.
	  5. Sixteen paper pages at three depths, drifting inward toward the clock.
	  6. A small glowing wisp that circles the dial with a trail and blinks.
	  7. The gold title MERIDIAN, the serial NOCTURNE, a gold rule and the tagline.
	  8. The fourth wall bracket box: a thin cyan glass panel whose lines type in one
	     character at a time with a soft blip. Line 3, about the reader, shows once only.
	  9. One italic story line, and the progress row: a gold clock hand sweeping plus a
	     fill bar, with a live "[ LOADING THE WORLD LINE 87% ]" label.

	Phone first: 2D UI only, 125 Frames (see LoadingLayout.FramePlan), no images, no asset
	ids, one RenderStepped loop. Layout comes from LoadingLayout and is re-applied on a
	viewport change, so 568 x 320 and 390 x 844 both fit.

	The fade waits for real work in FlowController (PreloadAsync and the profile wait) and
	for the second fourth wall line to finish. fadeOut() yields until the screen is gone,
	so the cutscene and the menu never start under it.
--]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local MenuData = require(Shared:WaitForChild("MenuData"))
local Palette = require(Shared:WaitForChild("Palette"))
local Theme = require(Shared:WaitForChild("Theme"))

local LoadingLayout = require(script.Parent:WaitForChild("LoadingLayout"))
local SoundHooks = require(script.Parent.Parent:WaitForChild("Audio"):WaitForChild("SoundHooks"))

local GOLD = Palette.StarGold
local CYAN = Palette.CyanHolo
local PAPER = Palette.Paper
local PAGE_COLOR = Palette.Paper
local NIGHT = Color3.fromHex("#0B1426")
local DEEP = Color3.fromHex("#03060F")
local VIOLET = Color3.fromHex("#3A2A6E")
local NEBULA_BLUE = Color3.fromHex("#1F3A8A")
local STAR_CYAN = Color3.fromHex("#BFD8FF")
local BRASS = Color3.fromHex("#9C7A45")
local BRASS_LIGHT = Color3.fromHex("#E0B86A")
local PANEL_BLUE = Color3.fromHex("#0C2A6E")
local INK = Color3.fromHex("#8C97B8")
local TRAIN_DARK = Color3.fromHex("#05070F")

local TIMING = LoadingLayout.Timing
local PHASE = MenuData.Loading.Phase
local FOURTH_WALL = MenuData.Loading.FourthWall

export type LoadingScreen = {
	gui: ScreenGui,
	frameCount: number,
	setProgress: (alpha: number, phase: string?) -> (),
	readyToFade: () -> boolean,
	fadeOut: (seconds: number?) -> (),
	destroy: () -> (),
}

type Drift = {
	frame: Frame,
	x: number,
	y: number,
	vx: number,
	vy: number,
	spin: number,
	rot: number,
	rule: Frame?,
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
}

type Gear = { frame: Frame, speed: number, phase: number }

type TrainPart = { frame: Frame, fx: number, fy: number, fw: number, fh: number }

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

local function new(): LoadingScreen
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local camera = workspace.CurrentCamera
	local viewport = if camera then camera.ViewportSize else Vector2.new(1920, 1080)
	local width = math.max(1, viewport.X)
	local height = math.max(1, viewport.Y)

	local gui = Instance.new("ScreenGui")
	gui.Name = "BootGui"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 50

	local root = Instance.new("CanvasGroup")
	root.Name = "Root"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundTransparency = 1
	root.BorderSizePixel = 0
	root.Parent = gui

	-- 1. Field, nebula and stars -------------------------------------------------

	local field = make("Frame", {
		Name = "Field",
		Size = UDim2.fromScale(1, 1),
		BorderSizePixel = 0,
		BackgroundColor3 = NIGHT,
		ZIndex = 1,
		Parent = root,
	})
	local fieldGradient = Instance.new("UIGradient")
	fieldGradient.Rotation = 90
	fieldGradient.Color = ColorSequence.new(NIGHT, DEEP)
	fieldGradient.Parent = field

	local nebulae: { { frame: Frame, nx: number, ny: number, phase: number } } = {}
	local nebulaSpecs = {
		{ nx = 0.72, ny = 0.26, size = 0.62, color = VIOLET, alpha = 0.42, phase = 0.0 },
		{ nx = 0.24, ny = 0.62, size = 0.56, color = NEBULA_BLUE, alpha = 0.4, phase = 1.7 },
		{ nx = 0.58, ny = 0.82, size = 0.46, color = Color3.fromHex("#4A2A8A"), alpha = 0.5, phase = 3.1 },
	}
	for _, spec in nebulaSpecs do
		local blob = make("Frame", {
			Name = "Nebula",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromScale(spec.size, spec.size),
			BorderSizePixel = 0,
			BackgroundColor3 = spec.color,
			BackgroundTransparency = spec.alpha,
			ZIndex = 1,
			Parent = root,
		})
		circle(blob)
		local aspect = Instance.new("UIAspectRatioConstraint")
		aspect.AspectRatio = 1
		aspect.Parent = blob
		table.insert(nebulae, { frame = blob, nx = spec.nx, ny = spec.ny, phase = spec.phase })
	end

	local stars: { Star } = {}
	local starCount = LoadingLayout.FramePlan.stars
	for index = 1, starCount do
		-- The first 12 stars are the two constellations (7 and 5). The rest are loose.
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
		local size = if index <= 12 then 3 else 2
		local frame = make("Frame", {
			Name = if index <= 12 then "StarNode" else "Star",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(size, size),
			BorderSizePixel = 0,
			BackgroundColor3 = if index <= 12 then STAR_CYAN else PAPER,
			BackgroundTransparency = if index <= 12 then 0.05 else 0.45,
			ZIndex = 2,
			Parent = root,
		})
		circle(frame)
		table.insert(stars, { frame = frame, nx = nx, ny = ny, phase = index * 0.7, base = size })
	end

	-- Constellation links: group A is stars 1..7 (6 lines), group B is 8..12 (4 lines).
	local skyLines: { SkyLine } = {}
	local function addLine(a: number, b: number, delay: number)
		local line = make("Frame", {
			Name = "ConstellationLine",
			AnchorPoint = Vector2.new(0, 0.5),
			Size = UDim2.fromOffset(0, 1),
			BorderSizePixel = 0,
			BackgroundColor3 = GOLD,
			BackgroundTransparency = 0.35,
			ZIndex = 2,
			Parent = root,
		})
		table.insert(skyLines, {
			frame = line,
			ax = stars[a].nx,
			ay = stars[a].ny,
			bx = stars[b].nx,
			by = stars[b].ny,
			delay = delay,
		})
	end
	addLine(1, 2, 0.5)
	addLine(2, 3, 0.7)
	addLine(3, 4, 0.9)
	addLine(4, 5, 1.1)
	addLine(5, 6, 1.3)
	addLine(6, 7, 1.5)
	addLine(8, 9, 2.2)
	addLine(9, 10, 2.4)
	addLine(10, 11, 2.6)
	addLine(11, 12, 2.8)

	local shootingHead = make("Frame", {
		Name = "ShootingStarHead",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(4, 4),
		BorderSizePixel = 0,
		BackgroundColor3 = PAPER,
		BackgroundTransparency = 1,
		ZIndex = 3,
		Parent = root,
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
		Parent = root,
	})

	-- 2. Clock: gears, rims, face, ticks, numerals, hub, hands -------------------

	local dial = make("Frame", {
		Name = "ClockDial",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 4,
		Parent = root,
	})

	local gears: { Gear } = {}
	local gearSpecs = {
		{ fx = 0.34, fy = 0.32, size = 0.36, speed = -9, phase = 0.0 },
		{ fx = 0.68, fy = 0.42, size = 0.25, speed = 14, phase = 1.1 },
		{ fx = 0.46, fy = 0.74, size = 0.29, speed = -18, phase = 2.4 },
	}
	for _, spec in gearSpecs do
		local gear = make("Frame", {
			Name = "Gear",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(spec.fx, spec.fy),
			Size = UDim2.fromScale(spec.size, spec.size),
			BackgroundColor3 = BRASS,
			BackgroundTransparency = 0.55,
			BorderSizePixel = 0,
			ZIndex = 4,
			Parent = dial,
		})
		circle(gear)
		local rim = Instance.new("UIStroke")
		rim.Color = BRASS
		rim.Thickness = 2
		rim.Transparency = 0.35
		rim.Parent = gear
		-- Three teeth per gear. They ride on the gear frame, so they turn with it.
		for tooth = 1, 3 do
			local angle = math.rad((tooth - 1) * 120)
			local toothFrame = make("Frame", {
				Name = "Tooth",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5 + math.sin(angle) * 0.56, 0.5 - math.cos(angle) * 0.56),
				Size = UDim2.fromScale(0.26, 0.12),
				BorderSizePixel = 0,
				BackgroundColor3 = BRASS,
				BackgroundTransparency = 0.55,
				Rotation = (tooth - 1) * 120,
				ZIndex = 4,
				Parent = gear,
			})
			circle(toothFrame)
		end
		table.insert(gears, { frame = gear, speed = spec.speed, phase = spec.phase })
	end

	local face = make("Frame", {
		Name = "Face",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.97, 0.97),
		BackgroundColor3 = Color3.fromHex("#0A1226"),
		BackgroundTransparency = 0.3,
		BorderSizePixel = 0,
		ZIndex = 5,
		Parent = dial,
	})
	circle(face)

	local outerRim = make("Frame", {
		Name = "OuterRim",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 6,
		Parent = dial,
	})
	circle(outerRim)
	local outerStroke = Instance.new("UIStroke")
	outerStroke.Color = BRASS_LIGHT
	outerStroke.Thickness = 3
	outerStroke.Transparency = 0.1
	outerStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	outerStroke.Parent = outerRim

	local innerRing = make("Frame", {
		Name = "InnerRing",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.8, 0.8),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 6,
		Parent = dial,
	})
	circle(innerRing)
	local innerStroke = Instance.new("UIStroke")
	innerStroke.Color = BRASS
	innerStroke.Thickness = 1
	innerStroke.Transparency = 0.45
	innerStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	innerStroke.Parent = innerRing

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
			ZIndex = 6,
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
			ZIndex = 7,
			Parent = dial,
		})
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = 18
		limit.MinTextSize = 7
		limit.Parent = label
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
			ZIndex = 8,
			Parent = dial,
		})
	end
	local hourHand = makeHand("HourHand", 0.24, 0.028, BRASS_LIGHT, 0.05)
	local minuteHand = makeHand("MinuteHand", 0.36, 0.018, PAPER, 0.15)
	local secondHand = makeHand("SecondHand", 0.43, 0.008, GOLD, 0.05)

	local hub = make("Frame", {
		Name = "Hub",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.07, 0.07),
		BorderSizePixel = 0,
		BackgroundColor3 = GOLD,
		ZIndex = 9,
		Parent = dial,
	})
	circle(hub)

	-- 3. Train silhouette at the bottom edge -------------------------------------

	local trainLayout = LoadingLayout.compute(width, height, FOURTH_WALL).train
	local trainParts: { TrainPart } = {}
	local function addTrainPart(
		name: string,
		fx: number,
		fy: number,
		fw: number,
		fh: number,
		color: Color3,
		alpha: number,
		round: boolean
	)
		local part = make("Frame", {
			Name = name,
			AnchorPoint = Vector2.new(0, 0),
			Size = UDim2.fromOffset(trainLayout.w * fw, trainLayout.h * fh),
			BorderSizePixel = 0,
			BackgroundColor3 = color,
			BackgroundTransparency = alpha,
			ZIndex = 3,
			Parent = root,
		})
		if round then
			circle(part)
		end
		table.insert(trainParts, { frame = part, fx = fx, fy = fy, fw = fw, fh = fh })
	end
	addTrainPart("TrainBody", 0, 0.34, 1, 0.56, TRAIN_DARK, 0.1, true)
	addTrainPart("TrainCab", 0.16, 0.04, 0.3, 0.34, TRAIN_DARK, 0.1, true)
	addTrainPart("TrainWindow1", 0.06, 0.5, 0.17, 0.2, GOLD, 0.35, false)
	addTrainPart("TrainWindow2", 0.28, 0.5, 0.17, 0.2, GOLD, 0.35, false)
	addTrainPart("TrainWindow3", 0.5, 0.5, 0.17, 0.2, GOLD, 0.35, false)
	addTrainPart("TrainHeadlight", 0.84, 0.62, 0.08, 0.14, Color3.fromHex("#FFF1CC"), 0.1, true)

	-- 4. Paper pages at three depths, drifting inward toward the clock -----------

	local pages: { Drift } = {}
	local pageCount = LoadingLayout.FramePlan.pages
	local rulePages = LoadingLayout.FramePlan.pageRules
	for index = 1, pageCount do
		local depth = if index <= 6 then 1 elseif index <= 11 then 2 else 3
		local wSize = if depth == 1 then 10 elseif depth == 2 then 16 else 25
		local hSize = if depth == 1 then 13 elseif depth == 2 then 21 else 33
		local page = make("Frame", {
			Name = if depth == 3 then "NearPage" else "Page",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(wSize + math.random() * 4, hSize + math.random() * 5),
			BorderSizePixel = 0,
			BackgroundColor3 = PAGE_COLOR,
			BackgroundTransparency = if depth == 1 then 0.86 elseif depth == 2 then 0.78 else 0.62,
			Rotation = math.random() * 360,
			ZIndex = if depth == 3 then 12 else depth + 3,
			Parent = root,
		})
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
		-- Start on the screen edges, drift toward the dial centre.
		local angle = (index / pageCount) * math.pi * 2 + 0.4
		local startX = 0.5 + math.cos(angle) * 0.62
		local startY = 0.5 + math.sin(angle) * 0.62
		local speed = if depth == 1 then 5 elseif depth == 2 then 9 else 17
		local toX = 0.5 - startX
		local toY = 0.5 - startY
		local len = math.max(0.001, math.sqrt(toX * toX + toY * toY))
		table.insert(pages, {
			frame = page,
			x = startX * width,
			y = startY * height,
			vx = (toX / len) * speed,
			vy = (toY / len) * speed,
			spin = (if index % 2 == 0 then 1 else -1) * (8 + depth * 9),
			rot = math.random() * 360,
			rule = rule,
		})
	end

	-- 5. Wisp: a small glowing creature circling the dial -------------------------

	local wispGlow = make("Frame", {
		Name = "WispGlow",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(30, 30),
		BorderSizePixel = 0,
		BackgroundColor3 = STAR_CYAN,
		BackgroundTransparency = 0.82,
		ZIndex = 10,
		Parent = root,
	})
	circle(wispGlow)
	local wispBody = make("Frame", {
		Name = "Wisp",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(10, 10),
		BorderSizePixel = 0,
		BackgroundColor3 = Color3.fromHex("#EAF4FF"),
		BackgroundTransparency = 0.02,
		ZIndex = 11,
		Parent = root,
	})
	circle(wispBody)
	local wispTrail: { Frame } = {}
	for trail = 1, LoadingLayout.FramePlan.wispTrail do
		local dotSize = 7 - trail * 1.5
		local dot = make("Frame", {
			Name = "WispTrail" .. trail,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(dotSize, dotSize),
			BorderSizePixel = 0,
			BackgroundColor3 = STAR_CYAN,
			BackgroundTransparency = 0.45 + trail * 0.12,
			ZIndex = 9,
			Parent = root,
		})
		circle(dot)
		table.insert(wispTrail, dot)
	end

	-- 6. Title block ---------------------------------------------------------------

	local title = make("TextLabel", {
		Name = "Title",
		BackgroundTransparency = 1,
		Text = MenuData.Loading.Title,
		FontFace = Theme.Font.Holo,
		TextColor3 = GOLD,
		TextScaled = true,
		ZIndex = 20,
		Parent = root,
	})
	local titleLimit = Instance.new("UITextSizeConstraint")
	titleLimit.MaxTextSize = 60
	titleLimit.MinTextSize = 14
	titleLimit.Parent = title

	local serial = make("TextLabel", {
		Name = "Serial",
		BackgroundTransparency = 1,
		Text = MenuData.Loading.Serial,
		FontFace = Theme.Font.Holo,
		TextColor3 = PAPER,
		TextScaled = true,
		ZIndex = 20,
		Parent = root,
	})
	local serialLimit = Instance.new("UITextSizeConstraint")
	serialLimit.MaxTextSize = 18
	serialLimit.MinTextSize = 8
	serialLimit.Parent = serial

	local titleRule = make("Frame", {
		Name = "GoldRule",
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromOffset(96, 2),
		BorderSizePixel = 0,
		BackgroundColor3 = GOLD,
		ZIndex = 20,
		Parent = root,
	})

	local tagline = make("TextLabel", {
		Name = "Tagline",
		BackgroundTransparency = 1,
		Text = MenuData.Loading.Tagline,
		FontFace = Theme.Font.Mono,
		TextColor3 = CYAN,
		TextTransparency = 0.12,
		TextScaled = true,
		ZIndex = 20,
		Parent = root,
	})
	local taglineLimit = Instance.new("UITextSizeConstraint")
	taglineLimit.MaxTextSize = 14
	taglineLimit.MinTextSize = 7
	taglineLimit.Parent = tagline

	-- 7. The fourth wall bracket box ------------------------------------------------

	local bracketPanel = make("Frame", {
		Name = "FourthWallPanel",
		BackgroundColor3 = PANEL_BLUE,
		BackgroundTransparency = 0.42,
		BorderSizePixel = 0,
		ZIndex = 18,
		Parent = root,
	})
	local bracketCorner = Instance.new("UICorner")
	bracketCorner.CornerRadius = UDim.new(0, 2)
	bracketCorner.Parent = bracketPanel
	local bracketStroke = Instance.new("UIStroke")
	bracketStroke.Color = CYAN
	bracketStroke.Thickness = 1
	bracketStroke.Transparency = 0.3
	bracketStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	bracketStroke.Parent = bracketPanel

	local bracketGlyph = make("Frame", {
		Name = "SystemGlyph",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(4, 4),
		BorderSizePixel = 0,
		BackgroundColor3 = GOLD,
		BackgroundTransparency = 0.05,
		ZIndex = 21,
		Parent = root,
	})
	circle(bracketGlyph)

	local bracketCorners: { Frame } = {}
	for corner = 1, LoadingLayout.FramePlan.bracketCorners do
		local mark = make("Frame", {
			Name = "BracketCorner" .. corner,
			Size = UDim2.fromOffset(11, 11),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ZIndex = 21,
			Parent = root,
		})
		local cornerStroke = Instance.new("UIStroke")
		cornerStroke.Color = GOLD
		cornerStroke.Thickness = 2
		cornerStroke.Transparency = 0.15
		cornerStroke.Parent = mark
		table.insert(bracketCorners, mark)
	end

	local bracketLines: { TextLabel } = {}
	for index = 1, LoadingLayout.FramePlan.bracketLines do
		local label = make("TextLabel", {
			Name = "FourthWallLine" .. index,
			BackgroundTransparency = 1,
			Text = "",
			FontFace = Theme.Font.Mono,
			TextColor3 = if index == 1 then GOLD elseif index == 2 then PAPER else GOLD,
			TextTransparency = 0.05,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			ZIndex = 21,
			Parent = root,
		})
		table.insert(bracketLines, label)
	end

	-- 8. Story line and progress row ------------------------------------------------

	local story = make("TextLabel", {
		Name = "StoryLine",
		BackgroundTransparency = 1,
		Text = "",
		RichText = true,
		FontFace = Theme.Font.Mono,
		TextColor3 = PAPER,
		TextTransparency = 0.15,
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 20,
		Parent = root,
	})
	local storyLimit = Instance.new("UITextSizeConstraint")
	storyLimit.MaxTextSize = 14
	storyLimit.MinTextSize = 8
	storyLimit.Parent = story

	local progressTrack = make("Frame", {
		Name = "ProgressTrack",
		BorderSizePixel = 0,
		BackgroundColor3 = Palette.Cobalt,
		BackgroundTransparency = 0.4,
		ZIndex = 19,
		Parent = root,
	})
	local fill = make("Frame", {
		Name = "ProgressFill",
		Size = UDim2.fromScale(0, 1),
		BorderSizePixel = 0,
		BackgroundColor3 = GOLD,
		ZIndex = 20,
		Parent = progressTrack,
	})
	local progressHand = make("Frame", {
		Name = "ProgressHand",
		AnchorPoint = Vector2.new(0.5, 1),
		Size = UDim2.fromOffset(2, 18),
		BorderSizePixel = 0,
		BackgroundColor3 = GOLD,
		BackgroundTransparency = 0.05,
		ZIndex = 21,
		Parent = root,
	})
	local progressLabel = make("TextLabel", {
		Name = "ProgressLabel",
		BackgroundTransparency = 1,
		Text = LoadingLayout.progressLabel(PHASE.Loading, 0),
		FontFace = Theme.Font.Mono,
		TextColor3 = STAR_CYAN,
		TextTransparency = 0.1,
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 20,
		Parent = root,
	})
	local progressLimit = Instance.new("UITextSizeConstraint")
	progressLimit.MaxTextSize = 14
	progressLimit.MinTextSize = 7
	progressLimit.Parent = progressLabel

	local fade = make("Frame", {
		Name = "Fade",
		Size = UDim2.fromScale(1, 1),
		BorderSizePixel = 0,
		BackgroundColor3 = Color3.fromRGB(0, 0, 0),
		BackgroundTransparency = 1,
		ZIndex = 100,
		Parent = gui,
	})

	-- 9. Layout, state, loop and API ------------------------------------------------

	local layout: LoadingLayout.Layout = LoadingLayout.compute(width, height, FOURTH_WALL)

	local function applyLayout()
		-- PlayerGui has no AbsoluteSize. The ScreenGui's own AbsoluteSize is the
		-- full screen (IgnoreGuiInset), and it is zero before the GUI is parented.
		local size = gui.AbsoluteSize
		if size.X < 1 or size.Y < 1 then
			local cam = workspace.CurrentCamera
			size = if cam then cam.ViewportSize else Vector2.new(1920, 1080)
		end
		width = math.max(1, size.X)
		height = math.max(1, size.Y)
		layout = LoadingLayout.compute(width, height, FOURTH_WALL)

		-- Stars and constellation node pixels.
		for _, star in stars do
			star.frame.Position = UDim2.fromOffset(star.nx * width, star.ny * height)
		end

		-- Title block: title, rule, serial, tagline.
		title.Position = UDim2.fromOffset(layout.title.x, layout.title.y)
		title.Size = UDim2.fromOffset(layout.title.w, layout.title.h)
		titleLimit.MaxTextSize = layout.title.size
		serial.Position = UDim2.fromOffset(layout.serial.x, layout.serial.y)
		serial.Size = UDim2.fromOffset(layout.serial.w, layout.serial.h)
		serialLimit.MaxTextSize = layout.serial.size
		titleRule.Position = UDim2.fromOffset(width / 2, layout.serial.y - 3)
		tagline.Position = UDim2.fromOffset(layout.tagline.x, layout.tagline.y)
		tagline.Size = UDim2.fromOffset(layout.tagline.w, layout.tagline.h)
		taglineLimit.MaxTextSize = layout.tagline.size

		-- Dial turns around its own centre.
		dial.Position = UDim2.fromOffset(layout.dial.cx, layout.dial.cy)
		dial.Size = UDim2.fromOffset(layout.dial.size, layout.dial.size)

		-- Bracket panel, corners, glyph and stacked lines.
		local panel = layout.bracket
		bracketPanel.Position = UDim2.fromOffset(panel.x, panel.y)
		bracketPanel.Size = UDim2.fromOffset(panel.w, panel.h)
		bracketCorners[1].Position = UDim2.fromOffset(panel.x + 4, panel.y + 4)
		bracketCorners[2].Position = UDim2.fromOffset(panel.x + panel.w - 15, panel.y + panel.h - 15)
		bracketGlyph.Position = UDim2.fromOffset(panel.x + 13, panel.y + 13)
		local innerW = panel.w - 16
		local lineY = panel.y + 22
		for index, label in bracketLines do
			local full = "[ " .. FOURTH_WALL[index] .. " ]"
			local rows = LoadingLayout.wrappedRows(full, innerW, layout.bracketSize)
			local lineH = rows * (layout.bracketSize + 2)
			label.Position = UDim2.fromOffset(panel.x + 8, lineY)
			label.Size = UDim2.fromOffset(innerW, lineH)
			label.TextSize = layout.bracketSize
			lineY += lineH + 2
		end

		-- Story line.
		story.Position = UDim2.fromOffset(layout.story.x, layout.story.y)
		story.Size = UDim2.fromOffset(layout.story.w, layout.story.h)
		storyLimit.MaxTextSize = layout.story.size

		-- Progress row.
		local prog = layout.progress
		progressTrack.Position = UDim2.fromOffset(prog.x, prog.y)
		progressTrack.Size = UDim2.fromOffset(prog.w, prog.h)
		progressHand.Position = UDim2.fromOffset(prog.pivotX, prog.pivotY)
		progressHand.Size = UDim2.fromOffset(2, prog.handLen)
		progressLabel.Position = UDim2.fromOffset(prog.labelX, prog.labelY)
		progressLabel.Size = UDim2.fromOffset(prog.labelW, prog.labelH)
		progressLimit.MaxTextSize = prog.labelSize

		-- Train parts keep their proportional sizes.
		for _, part in trainParts do
			part.frame.Size = UDim2.fromOffset(layout.train.w * part.fw, layout.train.h * part.fh)
		end
	end

	applyLayout()

	-- Typing timeline for the fourth wall lines.
	local lineStart: { number } = { 0, 0, 0 }
	local lineEnd: { number } = { 0, 0, 0 }
	do
		lineStart[1] = TIMING.LineStart
		lineEnd[1] = lineStart[1] + #FOURTH_WALL[1] * TIMING.CharSeconds
		lineStart[2] = lineEnd[1] + TIMING.LineGap
		lineEnd[2] = lineStart[2] + #FOURTH_WALL[2] * TIMING.CharSeconds
		lineStart[3] = lineEnd[2] + TIMING.ReaderGap
		lineEnd[3] = lineStart[3] + #FOURTH_WALL[3] * TIMING.CharSeconds
	end
	local readerShown = false
	local fadeReadyAt = math.min(lineEnd[2] + 0.15, TIMING.TypingLimit)

	local elapsed = 0
	local lastSnap = 0
	local snapUntil = -1
	local targetAlpha = 0
	local shownAlpha = 0
	local phase = PHASE.Loading
	local shownChars: { number } = { 0, 0, 0 }
	local storyIndex = 1
	local nextStoryAt = TIMING.StorySeconds
	local storyChangedAt = 0
	local destroyed = false

	local function respawnPage(page: Drift)
		local centreX = layout.dial.cx
		local centreY = layout.dial.cy
		local angle = math.random() * math.pi * 2
		local reach = math.max(width, height) * 0.78
		page.x = centreX + math.cos(angle) * reach
		page.y = centreY + math.sin(angle) * reach
		local dx = centreX - page.x
		local dy = centreY - page.y
		local len = math.max(0.001, math.sqrt(dx * dx + dy * dy))
		local speed = 5 + math.abs(page.vx) * 0.7
		page.vx = (dx / len) * speed
		page.vy = (dy / len) * speed
	end

	local function update(deltaTime: number)
		if destroyed then
			return
		end
		local dt = math.min(0.1, deltaTime)
		elapsed += dt

		-- Progress row: smoothing, gold fill, sweeping clock hand, live label.
		shownAlpha += (targetAlpha - shownAlpha) * math.min(1, dt * 10)
		fill.Size = UDim2.fromScale(shownAlpha, 1)
		progressHand.Rotation = shownAlpha * 360
		progressLabel.Text = LoadingLayout.progressLabel(phase, shownAlpha)

		-- Nebula drift.
		for _, blob in nebulae do
			blob.frame.Position = UDim2.fromScale(
				blob.nx + math.sin(elapsed * 0.07 + blob.phase) * 0.03,
				blob.ny + math.cos(elapsed * 0.05 + blob.phase) * 0.025
			)
		end

		-- Stars twinkle.
		for _, star in stars do
			star.frame.BackgroundTransparency = 0.05 + 0.22 * (0.5 + 0.5 * math.sin(elapsed * 1.6 + star.phase))
		end

		-- Constellations draw themselves in point by point.
		for _, line in skyLines do
			local draw = math.clamp((elapsed - line.delay) / 0.4, 0, 1)
			if draw <= 0 then
				line.frame.Size = UDim2.fromOffset(0, 1)
			else
				local ax, ay = line.ax * width, line.ay * height
				local bx, by = line.bx * width, line.by * height
				local dx = bx - ax
				local dy = by - ay
				local len = math.sqrt(dx * dx + dy * dy)
				line.frame.Position = UDim2.fromOffset(ax, ay)
				line.frame.Rotation = math.deg(math.atan2(dy, dx))
				line.frame.Size = UDim2.fromOffset(len * draw, 1)
			end
		end

		-- Shooting star, one every 6.5 s.
		local shoot = elapsed % 6.5
		if shoot < 0.75 then
			local p = shoot / 0.75
			local alpha = math.sin(p * math.pi)
			local hx = (0.86 - 0.24 * p) * width
			local hy = (0.05 + 0.2 * p) * height
			local dx = -0.24 * width
			local dy = 0.2 * height
			local len = math.sqrt(dx * dx + dy * dy)
			local tailLen = 34 * alpha
			local angle = math.deg(math.atan2(dy, dx))
			shootingHead.Position = UDim2.fromOffset(hx, hy)
			shootingHead.BackgroundTransparency = 1 - alpha * 0.9
			shootingTail.Position = UDim2.fromOffset(hx - (dx / len) * tailLen, hy - (dy / len) * tailLen)
			shootingTail.Rotation = angle
			shootingTail.Size = UDim2.fromOffset(tailLen, 2)
			shootingTail.BackgroundTransparency = 1 - alpha * 0.7
		else
			shootingHead.BackgroundTransparency = 1
			shootingTail.BackgroundTransparency = 1
		end

		-- Train silhouette slides along the bottom edge, fading at both ends.
		local trainW = layout.train.w
		local span = width + trainW * 2
		local travel = (elapsed * 20) % span
		local offset = travel - trainW
		local edge = trainW * 0.7
		local trainAlpha = math.clamp(math.min(travel / edge, (span - travel) / edge), 0, 1)
		for _, part in trainParts do
			local isWindow = string.find(part.frame.Name, "Window", 1, true) ~= nil
			part.frame.Position =
				UDim2.fromOffset(layout.train.x + offset + trainW * part.fx, layout.train.y + layout.train.h * part.fy)
			part.frame.BackgroundTransparency = 1 - trainAlpha * (if isWindow then 0.65 else 0.9)
		end

		-- Gears turn, each at its own speed and direction.
		for _, gear in gears do
			gear.frame.Rotation = (elapsed * gear.speed + gear.phase * 57.2958) % 360
		end

		-- The whole clock turns slowly backwards, with one forward snap frame.
		local snapIndex = math.floor(elapsed / TIMING.SnapEvery)
		if snapIndex ~= lastSnap then
			lastSnap = snapIndex
			snapUntil = elapsed + TIMING.SnapHold
		end
		local snapping = elapsed < snapUntil
		local dialAngle = -(elapsed * TIMING.ClockBackDegrees)
		local hourAngle = -(elapsed * 2.5) % 360
		local minuteAngle = -(elapsed * 30) % 360
		local secondAngle = -(elapsed * 140) % 360
		if snapping then
			dialAngle += TIMING.SnapDegrees
			hourAngle += 8
			minuteAngle += 26
			secondAngle += 40
		end
		dial.Rotation = dialAngle
		hourHand.Rotation = hourAngle
		minuteHand.Rotation = minuteAngle
		secondHand.Rotation = secondAngle

		-- Pages drift inward toward the clock at three depths.
		for _, page in pages do
			page.x += page.vx * dt
			page.y += page.vy * dt
			page.rot = (page.rot + page.spin * dt) % 360
			local dx = page.x - layout.dial.cx
			local dy = page.y - layout.dial.cy
			if dx * dx + dy * dy < (layout.dial.radius * 0.35) ^ 2 then
				respawnPage(page)
			end
			page.frame.Position = UDim2.fromOffset(page.x, page.y)
			page.frame.Rotation = page.rot
		end

		-- Wisp circles the dial, trail behind it, blinks now and then.
		local orbit = elapsed * 0.55
		local reach = layout.dial.radius * 1.05
		local wx = layout.dial.cx + math.cos(orbit) * reach
		local wy = layout.dial.cy + math.sin(orbit) * reach * 0.98
		wispBody.Position = UDim2.fromOffset(wx, wy)
		wispGlow.Position = UDim2.fromOffset(wx, wy)
		local blink = elapsed % 3.1
		if blink < 0.12 then
			wispBody.Size = UDim2.fromOffset(10, 3)
			wispGlow.BackgroundTransparency = 0.95
		else
			wispBody.Size = UDim2.fromOffset(10, 10)
			wispGlow.BackgroundTransparency = 0.8 + 0.06 * math.sin(elapsed * 2.2)
		end
		for index, dot in wispTrail do
			local lag = index * 0.13
			dot.Position = UDim2.fromOffset(
				layout.dial.cx + math.cos(orbit - lag) * reach,
				layout.dial.cy + math.sin(orbit - lag) * reach * 0.98
			)
		end

		-- Fourth wall typing, one character at a time, blip every third one.
		if elapsed >= lineStart[3] and not readerShown then
			readerShown = true
		end
		for index, label in bracketLines do
			local allowed = index < 3 or readerShown
			if allowed and elapsed >= lineStart[index] then
				local full = FOURTH_WALL[index]
				local shown = math.clamp(math.floor((elapsed - lineStart[index]) / TIMING.CharSeconds) + 1, 0, #full)
				if shown > shownChars[index] then
					if shown % 3 == 1 then
						SoundHooks.play("Guide_Blip", 0.22)
					end
					shownChars[index] = shown
				end
				local caret = if shown < #full then (if math.floor(elapsed * 6) % 2 == 0 then "_" else " ") else ""
				label.Text = "[ " .. string.sub(full, 1, shown) .. caret .. " ]"
			end
		end

		-- One italic Nocturne line, rotating.
		if elapsed >= nextStoryAt then
			nextStoryAt += TIMING.StorySeconds
			storyIndex = storyIndex % #MenuData.Loading.Lines + 1
			storyChangedAt = elapsed
			story.Text = "<i>" .. MenuData.Loading.Lines[storyIndex] .. "</i>"
		end
		local storyIn = math.clamp((elapsed - storyChangedAt) / 0.5, 0, 1)
		story.TextTransparency = 0.15 + 0.3 * (1 - storyIn)
	end

	story.Text = "<i>" .. MenuData.Loading.Lines[1] .. "</i>"
	local updateConnection = RunService.RenderStepped:Connect(update)
	local sizeConnection = gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(applyLayout)

	local frameCount = 0
	for _, descendant in gui:GetDescendants() do
		if descendant:IsA("GuiObject") then
			frameCount += 1
		end
	end
	if frameCount > LoadingLayout.FrameBudget then
		warn(`[LoadingScreen] {frameCount} frames is over the budget of {LoadingLayout.FrameBudget}`)
	end

	gui.Parent = playerGui

	local screen: LoadingScreen
	screen = {
		gui = gui,
		frameCount = frameCount,
		setProgress = function(alpha: number, nextPhase: string?)
			targetAlpha = math.clamp(alpha, 0, 1)
			if nextPhase then
				phase = nextPhase
			end
			progressLabel.Text = LoadingLayout.progressLabel(phase, targetAlpha)
		end,
		readyToFade = function(): boolean
			return elapsed >= fadeReadyAt
		end,
		fadeOut = function(seconds: number?)
			if destroyed then
				return
			end
			local duration = seconds or 0.5
			local tween = TweenService:Create(
				fade,
				TweenInfo.new(duration, Enum.EasingStyle.Sine, Enum.EasingDirection.Out),
				{ BackgroundTransparency = 0 }
			)
			tween:Play()
			task.wait(duration + 0.05)
			screen.destroy()
		end,
		destroy = function()
			if destroyed then
				return
			end
			destroyed = true
			updateConnection:Disconnect()
			sizeConnection:Disconnect()
			gui:Destroy()
		end,
	}
	return screen
end

return { new = new }
