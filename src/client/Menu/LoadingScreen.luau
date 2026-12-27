--!strict
--[[
	LoadingScreen.luau
	The whole first load: a deep blue field of book pages that drift up and break into
	shards, a black silhouette falling slowly through them, a large clock dial whose
	hands run backwards, MERIDIAN with a thin gold rule and a star compass mark, one
	thin progress line tied to real work, and one rotating line of Nocturne text.

	Phone budget: 2D UI only, about 45 Frames, no images, no asset ids, one update loop.
	The page shards are instanced Frames (one texture each, same colour), not meshes.

	Usage:
		local loading = LoadingScreen.new()
		loading.setProgress(0.6, "LOADING THE LINE")
		loading.fadeOut(0.5)
--]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local MenuData = require(Shared:WaitForChild("MenuData"))
local Palette = require(Shared:WaitForChild("Palette"))
local Theme = require(Shared:WaitForChild("Theme"))

local DEEP_TOP = Color3.fromHex("#12234D")
local DEEP_BOTTOM = Color3.fromHex("#03060F")
local PAGE = Palette.Paper
local PAPER_INK = Color3.fromHex("#8C97B8")
local GOLD = Palette.StarGold
local CYAN = Palette.CyanHolo
local DIAL = Color3.fromHex("#3C5FA8")

local PAGE_COUNT = 20
local SHARD_COUNT = 6
local LINE_SECONDS = 2.8

export type LoadingScreen = {
	gui: ScreenGui,
	setProgress: (alpha: number, label: string?) -> (),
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
}

local function newDrift(frame: Frame, x: number, y: number, vx: number, vy: number, spin: number): Drift
	return { frame = frame, x = x, y = y, vx = vx, vy = vy, spin = spin, rot = math.random() * 360 }
end

local function new(): LoadingScreen
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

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

	-- Deep blue field.
	local field = Instance.new("Frame")
	field.Name = "Field"
	field.Size = UDim2.fromScale(1, 1)
	field.BorderSizePixel = 0
	field.BackgroundColor3 = Color3.fromHex("#FFFFFF")
	field.ZIndex = 1
	field.Parent = root
	local fieldGradient = Instance.new("UIGradient")
	fieldGradient.Rotation = 90
	fieldGradient.Color = ColorSequence.new(DEEP_TOP, DEEP_BOTTOM)
	fieldGradient.Parent = field

	-- Floating pages and shards. Each page is one Frame: cheap, batched, no images.
	local pagesLayer = Instance.new("Frame")
	pagesLayer.Name = "Pages"
	pagesLayer.Size = UDim2.fromScale(1, 1)
	pagesLayer.BackgroundTransparency = 1
	pagesLayer.ZIndex = 2
	pagesLayer.Parent = root

	local drifts: { Drift } = {}
	for index = 1, PAGE_COUNT + SHARD_COUNT do
		local isShard = index > PAGE_COUNT
		local page = Instance.new("Frame")
		page.Name = if isShard then "Shard" else "Page"
		page.AnchorPoint = Vector2.new(0.5, 0.5)
		page.Size = if isShard
			then UDim2.fromOffset(5 + math.random() * 5, 5 + math.random() * 5)
			else UDim2.fromOffset(11 + math.random() * 9, 15 + math.random() * 12)
		page.BackgroundColor3 = if isShard then CYAN else PAGE
		page.BackgroundTransparency = if isShard then 0.65 else 0.72 + math.random() * 0.2
		page.BorderSizePixel = 0
		page.ZIndex = 2
		page.Rotation = math.random() * 360
		page.Parent = pagesLayer

		if not isShard then
			-- Two faint text rules so the page reads as paper, not a block.
			for rule = 1, 2 do
				local line = Instance.new("Frame")
				line.Name = "Rule"
				line.BorderSizePixel = 0
				line.BackgroundColor3 = PAPER_INK
				line.BackgroundTransparency = 0.55
				line.AnchorPoint = Vector2.new(0.5, 0.5)
				line.Position = UDim2.fromScale(0.5, if rule == 1 then 0.36 else 0.62)
				line.Size = UDim2.fromScale(0.66, 0.07)
				line.Parent = page
			end
		end

		local speed = 0.012 + math.random() * 0.022
		table.insert(
			drifts,
			newDrift(
				page,
				math.random(),
				0.1 + math.random() * 0.95,
				(math.random() - 0.5) * 0.02,
				-if isShard then speed * 1.6 else speed,
				(math.random() - 0.5) * (if isShard then 160 else 28)
			)
		)
	end

	-- Clock dial behind everything. Hands run backwards.
	local dial = Instance.new("Frame")
	dial.Name = "ClockDial"
	dial.AnchorPoint = Vector2.new(0.5, 0.5)
	dial.Position = UDim2.fromScale(0.5, 0.46)
	dial.Size = UDim2.fromScale(0.72, 0.96)
	dial.BackgroundTransparency = 1
	dial.ZIndex = 3
	dial.Parent = root

	local dialAspect = Instance.new("UIAspectRatioConstraint")
	dialAspect.AspectRatio = 1
	dialAspect.AspectType = Enum.AspectType.FitWithinMaxSize
	dialAspect.Parent = dial

	local dialRing = Instance.new("UIStroke")
	dialRing.Thickness = 2
	dialRing.Color = DIAL
	dialRing.Transparency = 0.35
	dialRing.Parent = dial

	local dialCorner = Instance.new("UICorner")
	dialCorner.CornerRadius = UDim.new(1, 0)
	dialCorner.Parent = dial

	for tick = 0, 11 do
		local angle = math.rad(tick * 30)
		local mark = Instance.new("Frame")
		mark.Name = "Tick"
		mark.AnchorPoint = Vector2.new(0.5, 0.5)
		mark.Position = UDim2.fromScale(0.5 + math.sin(angle) * 0.47, 0.5 - math.cos(angle) * 0.47)
		mark.Size = UDim2.fromOffset(2, if tick % 3 == 0 then 12 else 7)
		mark.BackgroundColor3 = DIAL
		mark.BackgroundTransparency = 0.3
		mark.BorderSizePixel = 0
		mark.Rotation = tick * 30
		mark.ZIndex = 3
		mark.Parent = dial
	end

	local function makeHand(name: string, length: number, width: number, color: Color3, transparency: number): Frame
		local hand = Instance.new("Frame")
		hand.Name = name
		hand.AnchorPoint = Vector2.new(0.5, 0.5)
		hand.Position = UDim2.fromScale(0.5, 0.5)
		hand.Size = UDim2.fromScale(width, length)
		hand.BackgroundColor3 = color
		hand.BackgroundTransparency = transparency
		hand.BorderSizePixel = 0
		hand.ZIndex = 4
		hand.Parent = dial
		return hand
	end

	local hourHand = makeHand("HourHand", 0.24, 0.02, DIAL, 0.15)
	local minuteHand = makeHand("MinuteHand", 0.36, 0.014, PAGE, 0.35)

	local dialHub = Instance.new("Frame")
	dialHub.Name = "Hub"
	dialHub.AnchorPoint = Vector2.new(0.5, 0.5)
	dialHub.Position = UDim2.fromScale(0.5, 0.5)
	dialHub.Size = UDim2.fromOffset(8, 8)
	dialHub.BackgroundColor3 = GOLD
	dialHub.BorderSizePixel = 0
	dialHub.ZIndex = 5
	dialHub.Parent = dial
	local hubCorner = Instance.new("UICorner")
	hubCorner.CornerRadius = UDim.new(1, 0)
	hubCorner.Parent = dialHub

	-- Black silhouette falling slowly through the pages.
	local figure = Instance.new("Frame")
	figure.Name = "Figure"
	figure.AnchorPoint = Vector2.new(0.5, 0.5)
	figure.Position = UDim2.fromScale(0.5, 0.3)
	figure.Size = UDim2.fromOffset(26, 54)
	figure.BackgroundTransparency = 1
	figure.ZIndex = 5
	figure.Parent = root

	local coat = Instance.new("Frame")
	coat.Name = "Coat"
	coat.AnchorPoint = Vector2.new(0.5, 0)
	coat.Position = UDim2.fromScale(0.5, 0.24)
	coat.Size = UDim2.fromScale(0.78, 0.76)
	coat.BackgroundColor3 = Color3.fromHex("#01030A")
	coat.BorderSizePixel = 0
	coat.ZIndex = 5
	coat.Parent = figure
	local coatCorner = Instance.new("UICorner")
	coatCorner.CornerRadius = UDim.new(0, 6)
	coatCorner.Parent = coat

	local head = Instance.new("Frame")
	head.Name = "Head"
	head.AnchorPoint = Vector2.new(0.5, 0.5)
	head.Position = UDim2.fromScale(0.5, 0.14)
	head.Size = UDim2.fromScale(0.42, 0.2)
	head.BackgroundColor3 = Color3.fromHex("#01030A")
	head.BorderSizePixel = 0
	head.ZIndex = 5
	head.Parent = figure
	local headCorner = Instance.new("UICorner")
	headCorner.CornerRadius = UDim.new(1, 0)
	headCorner.Parent = head

	-- Title block: star compass, MERIDIAN, gold rule, tagline.
	local titleBlock = Instance.new("Frame")
	titleBlock.Name = "TitleBlock"
	titleBlock.AnchorPoint = Vector2.new(0.5, 0.5)
	titleBlock.Position = UDim2.fromScale(0.5, 0.45)
	titleBlock.Size = UDim2.fromScale(0.86, 0.42)
	titleBlock.BackgroundTransparency = 1
	titleBlock.ZIndex = 8
	titleBlock.Parent = root

	local star = Instance.new("Frame")
	star.Name = "StarCompass"
	star.AnchorPoint = Vector2.new(0.5, 0.5)
	star.Position = UDim2.fromScale(0.5, 0.1)
	star.Size = UDim2.fromOffset(34, 34)
	star.BackgroundTransparency = 1
	star.ZIndex = 8
	star.Parent = titleBlock
	local starRing = Instance.new("UIStroke")
	starRing.Thickness = 1
	starRing.Color = PAGE
	starRing.Transparency = 0.45
	starRing.Parent = star
	local starCorner = Instance.new("UICorner")
	starCorner.CornerRadius = UDim.new(1, 0)
	starCorner.Parent = star
	for _, rotation in { 45, -45 } do
		local ray = Instance.new("Frame")
		ray.Name = "Ray"
		ray.AnchorPoint = Vector2.new(0.5, 0.5)
		ray.Position = UDim2.fromScale(0.5, 0.5)
		ray.Size = UDim2.fromOffset(2, 30)
		ray.BackgroundColor3 = PAGE
		ray.BorderSizePixel = 0
		ray.Rotation = rotation
		ray.ZIndex = 9
		ray.Parent = star
	end
	local starDot = Instance.new("Frame")
	starDot.Name = "Dot"
	starDot.AnchorPoint = Vector2.new(0.5, 0.5)
	starDot.Position = UDim2.fromScale(0.5, 0.5)
	starDot.Size = UDim2.fromOffset(5, 5)
	starDot.BackgroundColor3 = GOLD
	starDot.BorderSizePixel = 0
	starDot.ZIndex = 10
	starDot.Parent = star
	local dotCorner = Instance.new("UICorner")
	dotCorner.CornerRadius = UDim.new(1, 0)
	dotCorner.Parent = starDot

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.BackgroundTransparency = 1
	title.AnchorPoint = Vector2.new(0.5, 0)
	title.Position = UDim2.fromScale(0.5, 0.27)
	title.Size = UDim2.fromScale(0.92, 0.3)
	title.Text = MenuData.Loading.Title
	title.FontFace = Theme.Font.Holo
	title.TextColor3 = PAGE
	title.TextScaled = true
	title.ZIndex = 9
	title.Parent = titleBlock
	local titleSize = Instance.new("UITextSizeConstraint")
	titleSize.MaxTextSize = 58
	titleSize.MinTextSize = 20
	titleSize.Parent = title

	local rule = Instance.new("Frame")
	rule.Name = "GoldRule"
	rule.AnchorPoint = Vector2.new(0.5, 0)
	rule.Position = UDim2.fromScale(0.5, 0.6)
	rule.Size = UDim2.new(0.3, 0, 0, 2)
	rule.BackgroundColor3 = GOLD
	rule.BorderSizePixel = 0
	rule.ZIndex = 9
	rule.Parent = titleBlock

	local tagline = Instance.new("TextLabel")
	tagline.Name = "Tagline"
	tagline.BackgroundTransparency = 1
	tagline.AnchorPoint = Vector2.new(0.5, 0)
	tagline.Position = UDim2.fromScale(0.5, 0.66)
	tagline.Size = UDim2.fromScale(0.92, 0.12)
	tagline.Text = MenuData.Loading.Tagline
	tagline.FontFace = Theme.Font.Mono
	tagline.TextColor3 = CYAN
	tagline.TextTransparency = 0.15
	tagline.TextScaled = true
	tagline.ZIndex = 9
	tagline.Parent = titleBlock
	local taglineSize = Instance.new("UITextSizeConstraint")
	taglineSize.MaxTextSize = 14
	taglineSize.MinTextSize = 9
	taglineSize.Parent = tagline

	-- One rotating line of Nocturne text.
	local line = Instance.new("TextLabel")
	line.Name = "Line"
	line.BackgroundTransparency = 1
	line.AnchorPoint = Vector2.new(0.5, 1)
	line.Position = UDim2.fromScale(0.5, 0.84)
	line.Size = UDim2.new(0.86, 0, 0, 18)
	line.Text = MenuData.Loading.Lines[1]
	line.FontFace = Theme.Font.Mono
	line.TextColor3 = PAGE
	line.TextTransparency = 0.3
	line.TextSize = 13
	line.TextXAlignment = Enum.TextXAlignment.Center
	line.ZIndex = 9
	line.Parent = root

	-- Thin progress line.
	local progressHolder = Instance.new("Frame")
	progressHolder.Name = "ProgressHolder"
	progressHolder.AnchorPoint = Vector2.new(0.5, 1)
	progressHolder.Position = UDim2.fromScale(0.5, 0.93)
	progressHolder.Size = UDim2.new(0.44, 0, 0, 34)
	progressHolder.BackgroundTransparency = 1
	progressHolder.ZIndex = 9
	progressHolder.Parent = root

	local track = Instance.new("Frame")
	track.Name = "Track"
	track.Size = UDim2.new(1, 0, 0, 2)
	track.BackgroundColor3 = Palette.Cobalt
	track.BackgroundTransparency = 0.45
	track.BorderSizePixel = 0
	track.ZIndex = 9
	track.Parent = progressHolder
	local trackCorner = Instance.new("UICorner")
	trackCorner.CornerRadius = UDim.new(1, 0)
	trackCorner.Parent = track

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.new(0, 0, 1, 0)
	fill.BackgroundColor3 = GOLD
	fill.BorderSizePixel = 0
	fill.ZIndex = 10
	fill.Parent = track
	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(1, 0)
	fillCorner.Parent = fill

	local status = Instance.new("TextLabel")
	status.Name = "Status"
	status.BackgroundTransparency = 1
	status.Position = UDim2.fromOffset(0, 10)
	status.Size = UDim2.new(1, 0, 0, 16)
	status.Text = "LOADING"
	status.FontFace = Theme.Font.Mono
	status.TextColor3 = CYAN
	status.TextTransparency = 0.25
	status.TextSize = 11
	status.TextXAlignment = Enum.TextXAlignment.Center
	status.ZIndex = 9
	status.Parent = progressHolder

	gui.Parent = playerGui

	local elapsed = 0
	local lineIndex = 1
	local nextLineAt = LINE_SECONDS
	local lastSnap = 0
	local snapUntil = -1

	local connection = RunService.RenderStepped:Connect(function(deltaTime: number)
		local dt = math.min(0.1, deltaTime)
		elapsed += dt

		-- Pages drift and tumble.
		for _, page in drifts do
			page.x += page.vx * dt
			page.y += page.vy * dt
			page.rot = (page.rot + page.spin * dt) % 360
			if page.y < -0.1 then
				page.y = 1.1
				page.x = math.random()
			elseif page.y > 1.15 then
				page.y = -0.05
				page.x = math.random()
			end
			if page.x < -0.1 then
				page.x = 1.1
			elseif page.x > 1.1 then
				page.x = -0.1
			end
			page.frame.Position = UDim2.fromScale(page.x, page.y)
			page.frame.Rotation = page.rot
		end

		-- Hands run backwards. Every 5.5 s they snap forward for one frame.
		local minuteAngle = -(elapsed * 54) % 360
		local hourAngle = -(elapsed * 4.5) % 360
		local snapIndex = math.floor(elapsed / 5.5)
		if snapIndex ~= lastSnap then
			lastSnap = snapIndex
			snapUntil = elapsed + 0.03
		end
		if elapsed < snapUntil then
			minuteAngle = (minuteAngle + 18) % 360
			hourAngle = (hourAngle + 6) % 360
		end
		local function placeHand(hand: Frame, angle: number, reach: number)
			local radians = math.rad(angle)
			hand.Position = UDim2.fromScale(0.5 + math.sin(radians) * reach, 0.5 - math.cos(radians) * reach)
			hand.Rotation = angle
		end
		placeHand(minuteHand, minuteAngle, 0.18)
		placeHand(hourHand, hourAngle, 0.12)

		-- Silhouette falls slowly.
		local fall = 0.2 + ((elapsed * 0.035) % 0.62)
		figure.Position = UDim2.fromScale(0.5 + math.sin(elapsed * 0.25) * 0.07, fall)
		figure.Rotation = math.sin(elapsed * 0.6) * 9

		-- Rotating Nocturne line.
		if elapsed >= nextLineAt then
			nextLineAt = elapsed + LINE_SECONDS
			lineIndex += 1
			if lineIndex > #MenuData.Loading.Lines then
				lineIndex = 1
			end
			line.Text = MenuData.Loading.Lines[lineIndex]
		end
	end)

	local destroyed = false

	local screen: LoadingScreen
	screen = {
		gui = gui,
		setProgress = function(alpha: number, label: string?)
			local clean = math.clamp(alpha, 0, 1)
			TweenService:Create(fill, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Size = UDim2.new(clean, 0, 1, 0),
			}):Play()
			if label then
				status.Text = label
			end
		end,
		fadeOut = function(seconds: number?)
			local duration = seconds or 0.5
			local tween = TweenService:Create(
				root,
				TweenInfo.new(duration, Enum.EasingStyle.Sine, Enum.EasingDirection.Out),
				{ GroupTransparency = 1 }
			)
			tween:Play()
			task.delay(duration + 0.05, function()
				screen.destroy()
			end)
		end,
		destroy = function()
			if destroyed then
				return
			end
			destroyed = true
			connection:Disconnect()
			gui:Destroy()
		end,
	}
	return screen
end

return { new = new }
