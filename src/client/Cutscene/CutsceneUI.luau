--!strict
--[[
	CutsceneUI.luau
	Every 2D layer of the opening cutscene, in its own ScreenGui "CutsceneGui".
	It sits beside the scaffold's GameUI and never edits it.

	Layers, back to front:
	  BlackFade     full screen black for title, blackout beat and final fade
	  Letterbox     top and bottom film bars
	  TitleCard     MERIDIAN + tagline
	  GoldWindow    layered gold panes that fold open, header, typed lines
	  PA line       subtitle inside the bottom bar
	No skip button exists anywhere. The cutscene runs to the end.

	All layout uses scale and constraints, so it holds on phones and desktop.
--]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local CutsceneData = require(Shared:WaitForChild("CutsceneData"))
local Palette = require(Shared:WaitForChild("Palette"))
local Theme = require(Shared:WaitForChild("Theme"))

local GOLD = Palette.StarGold
local PAPER = Palette.Paper

local TUNING = CutsceneData.Tuning
local TEXT = CutsceneData.Texts

local UI = {}
UI.__index = UI

local function tween(instance: Instance, duration: number, props: { [string]: any }, style: Enum.EasingStyle?): Tween
	local info = TweenInfo.new(duration, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local t = TweenService:Create(instance, info, props)
	t:Play()
	return t
end

local function label(parent: Instance, text: string, font: Font, size: number, color: Color3): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Text = text
	l.FontFace = font
	l.TextSize = size
	l.TextColor3 = color
	l.TextWrapped = false
	l.Parent = parent
	return l
end

function UI.new()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local self: any = setmetatable({
		gui = nil :: any,
		backdrop = nil :: any,
		barTop = nil :: any,
		barBottom = nil :: any,
		title = nil :: any,
		windowRoot = nil :: any,
		windowScale = nil :: any,
		leftPane = nil :: any,
		rightPane = nil :: any,
		seam = nil :: any,
		glow = nil :: any,
		content = nil :: any,
		header = nil :: any,
		subtitle = nil :: any,
		footer = nil :: any,
		body = nil :: any,
		page = nil :: any,
		paLine = nil :: any,
		typeToken = 0,
	}, UI)

	local gui = Instance.new("ScreenGui")
	gui.Name = "CutsceneGui"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 100
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui
	self.gui = gui

	-- Black fade layer, covers everything including the top bar.
	local backdrop = Instance.new("Frame")
	backdrop.Name = "BlackFade"
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
	backdrop.BackgroundTransparency = 0
	backdrop.BorderSizePixel = 0
	backdrop.ZIndex = 1
	backdrop.Parent = gui
	self.backdrop = backdrop

	-- Letterbox bars start off screen and slide in.
	local barHeight = TUNING.LetterboxFraction
	local top = Instance.new("Frame")
	top.Name = "LetterboxTop"
	top.Size = UDim2.fromScale(1, barHeight)
	top.Position = UDim2.fromScale(0, -barHeight)
	top.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
	top.BorderSizePixel = 0
	top.ZIndex = 5
	top.Parent = gui
	self.barTop = top

	local bottom = Instance.new("Frame")
	bottom.Name = "LetterboxBottom"
	bottom.Size = UDim2.fromScale(1, barHeight)
	bottom.Position = UDim2.fromScale(0, 1)
	bottom.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
	bottom.BorderSizePixel = 0
	bottom.ZIndex = 5
	bottom.Parent = gui
	self.barBottom = bottom

	-- Title card.
	local title = Instance.new("CanvasGroup")
	title.Name = "TitleCard"
	title.AnchorPoint = Vector2.new(0.5, 0.5)
	title.Position = UDim2.fromScale(0.5, 0.5)
	title.Size = UDim2.fromScale(0.8, 0.32)
	title.BackgroundTransparency = 1
	title.GroupTransparency = 1
	title.ZIndex = 10
	title.Parent = gui
	self.title = title

	local titleText = label(title, TEXT.Title, Theme.Font.Holo, 64, Color3.fromRGB(244, 236, 218))
	titleText.Name = "Title"
	titleText.Size = UDim2.fromScale(1, 0.55)
	titleText.Position = UDim2.fromScale(0, 0.08)
	titleText.TextScaled = true
	local titleLimit = Instance.new("UITextSizeConstraint")
	titleLimit.MaxTextSize = 86
	titleLimit.MinTextSize = 26
	titleLimit.Parent = titleText

	local rule = Instance.new("Frame")
	rule.Name = "GoldRule"
	rule.AnchorPoint = Vector2.new(0.5, 0.5)
	rule.Position = UDim2.fromScale(0.5, 0.66)
	rule.Size = UDim2.fromScale(0.22, 0)
	rule.AutomaticSize = Enum.AutomaticSize.Y
	rule.Size = UDim2.new(0.22, 0, 0, 2)
	rule.BackgroundColor3 = GOLD
	rule.BorderSizePixel = 0
	rule.Parent = title
	self.titleRule = rule

	local tagline = label(title, TEXT.Tagline, Theme.Font.Mono, 20, Color3.fromRGB(214, 196, 156))
	tagline.Name = "Tagline"
	tagline.Size = UDim2.fromScale(1, 0.2)
	tagline.Position = UDim2.fromScale(0, 0.74)

	-- Gold window: layered panes that fold open from a centre seam.
	local windowRoot = Instance.new("CanvasGroup")
	windowRoot.Name = "GoldWindow"
	windowRoot.AnchorPoint = Vector2.new(0.5, 0.5)
	windowRoot.Position = UDim2.fromScale(0.5, 0.46)
	windowRoot.Size = UDim2.fromScale(0.54, 0.4)
	windowRoot.BackgroundTransparency = 1
	windowRoot.GroupTransparency = 1
	windowRoot.Visible = false
	windowRoot.ZIndex = 8
	windowRoot.Parent = gui
	self.windowRoot = windowRoot

	local sizeLimit = Instance.new("UISizeConstraint")
	sizeLimit.MaxSize = Vector2.new(680, 320)
	sizeLimit.MinSize = Vector2.new(300, 168)
	sizeLimit.Parent = windowRoot

	local windowScale = Instance.new("UIScale")
	windowScale.Scale = 1
	windowScale.Parent = windowRoot
	self.windowScale = windowScale

	-- Outer glow, behind the glass.
	local glow = Instance.new("Frame")
	glow.Name = "Glow"
	glow.AnchorPoint = Vector2.new(0.5, 0.5)
	glow.Position = UDim2.fromScale(0.5, 0.5)
	glow.Size = UDim2.fromScale(1.06, 1.12)
	glow.BackgroundColor3 = GOLD
	glow.BackgroundTransparency = 0.86
	glow.BorderSizePixel = 0
	glow.ZIndex = 0
	glow.Parent = windowRoot
	self.glow = glow

	-- Two glass panes, hinged at the centre line.
	local function makePane(name: string, anchorX: number, positionX: number): Frame
		local pane = Instance.new("Frame")
		pane.Name = name
		pane.AnchorPoint = Vector2.new(anchorX, 0.5)
		pane.Position = UDim2.fromScale(positionX, 0.5)
		pane.Size = UDim2.fromScale(0.005, 1)
		pane.BackgroundColor3 = Color3.fromRGB(12, 20, 38)
		pane.BackgroundTransparency = 0.1
		pane.BorderSizePixel = 0
		pane.ClipsDescendants = true
		pane.ZIndex = 1
		pane.Parent = windowRoot

		local gradient = Instance.new("UIGradient")
		gradient.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(16, 34, 72)),
			ColorSequenceKeypoint.new(0.55, Color3.fromRGB(12, 22, 44)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(30, 42, 70)),
		})
		gradient.Rotation = if anchorX == 1 then 0 else 180
		gradient.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.05),
			NumberSequenceKeypoint.new(0.6, 0.18),
			NumberSequenceKeypoint.new(1, 0.32),
		})
		gradient.Parent = pane

		local outer = Instance.new("UIStroke")
		outer.Color = GOLD
		outer.Thickness = 2.5
		outer.Transparency = 0.05
		outer.Parent = pane

		local inner = Instance.new("UIStroke")
		inner.Color = Color3.fromRGB(255, 238, 196)
		inner.Thickness = 1
		inner.Transparency = 0.55
		inner.Parent = pane

		-- A faint diagonal glass highlight.
		local shine = Instance.new("Frame")
		shine.Name = "Shine"
		shine.AnchorPoint = Vector2.new(0.5, 0.5)
		shine.Position = UDim2.fromScale(if anchorX == 1 then 0.65 else 0.35, 0.28)
		shine.Size = UDim2.fromScale(0.7, 0.06)
		shine.BackgroundColor3 = Color3.fromRGB(220, 236, 255)
		shine.BackgroundTransparency = 0.86
		shine.BorderSizePixel = 0
		shine.Rotation = if anchorX == 1 then -22 else 22
		shine.ZIndex = 2
		shine.Parent = pane
		return pane
	end

	self.leftPane = makePane("LeftPane", 1, 0.5)
	self.rightPane = makePane("RightPane", 0, 0.5)

	-- Centre seam: a gold hairline that lights up first.
	local seam = Instance.new("Frame")
	seam.Name = "Seam"
	seam.AnchorPoint = Vector2.new(0.5, 0.5)
	seam.Position = UDim2.fromScale(0.5, 0.5)
	seam.Size = UDim2.fromScale(0.006, 0)
	seam.BackgroundColor3 = Color3.fromRGB(255, 230, 170)
	seam.BorderSizePixel = 0
	seam.ZIndex = 3
	seam.Parent = windowRoot
	self.seam = seam

	-- Window content fades in on top of the panes.
	local content = Instance.new("CanvasGroup")
	content.Name = "Content"
	content.Size = UDim2.fromScale(1, 1)
	content.BackgroundTransparency = 1
	content.GroupTransparency = 1
	content.ZIndex = 5
	content.Parent = windowRoot
	self.content = content

	local footer = label(content, TEXT.Window.Footer, Theme.Font.Mono, 14, GOLD)
	footer.Name = "Footer"
	footer.Size = UDim2.new(0.7, 0, 0, 18)
	footer.Position = UDim2.fromOffset(22, 12)
	footer.TextXAlignment = Enum.TextXAlignment.Left
	self.footer = footer

	local glyphs = label(content, "-  ❐  ✖", Theme.Font.Mono, 14, GOLD)
	glyphs.Name = "Glyphs"
	glyphs.Size = UDim2.new(0.28, 0, 0, 18)
	glyphs.Position = UDim2.new(0.7, -22, 0, 12)
	glyphs.TextXAlignment = Enum.TextXAlignment.Right

	local header = label(content, TEXT.Window.Subtitle, Theme.Font.Holo, 34, Color3.fromRGB(255, 228, 166))
	header.Name = "Header"
	header.Size = UDim2.new(1, -44, 0, 44)
	header.Position = UDim2.fromOffset(22, 34)
	header.TextXAlignment = Enum.TextXAlignment.Left
	header.TextScaled = true
	local headerLimit = Instance.new("UITextSizeConstraint")
	headerLimit.MaxTextSize = 38
	headerLimit.MinTextSize = 18
	headerLimit.Parent = header
	self.header = header

	local subtitle = label(content, TEXT.Window.Title, Theme.Font.Mono, 15, Color3.fromRGB(190, 206, 228))
	subtitle.Name = "Subtitle"
	subtitle.Size = UDim2.new(1, -44, 0, 18)
	subtitle.Position = UDim2.fromOffset(22, 80)
	subtitle.TextXAlignment = Enum.TextXAlignment.Left
	self.subtitle = subtitle

	local body = Instance.new("TextLabel")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.FontFace = Theme.Font.Mono
	body.Text = ""
	body.TextSize = 20
	body.TextColor3 = PAPER
	body.TextWrapped = true
	body.TextXAlignment = Enum.TextXAlignment.Left
	body.TextYAlignment = Enum.TextYAlignment.Top
	body.Size = UDim2.new(1, -44, 0, 96)
	body.Position = UDim2.fromOffset(22, 106)
	body.ZIndex = 6
	body.Parent = content
	self.body = body

	local page = label(content, "1 / 2", Theme.Font.Mono, 13, Color3.fromRGB(170, 184, 206))
	page.Name = "Page"
	page.Size = UDim2.new(1, -44, 0, 16)
	page.Position = UDim2.new(0, 22, 1, -24)
	page.TextXAlignment = Enum.TextXAlignment.Right
	self.page = page

	-- PA subtitle sits in the bottom bar.
	local pa = label(gui, "", Theme.Font.Mono, 19, Color3.fromRGB(232, 236, 242))
	pa.Name = "PALine"
	pa.AnchorPoint = Vector2.new(0.5, 0.5)
	pa.Position = UDim2.fromScale(0.5, 0.955)
	pa.Size = UDim2.fromScale(0.8, 0.05)
	pa.TextScaled = true
	pa.TextTransparency = 1
	pa.ZIndex = 9
	local paLimit = Instance.new("UITextSizeConstraint")
	paLimit.MaxTextSize = 26
	paLimit.MinTextSize = 12
	paLimit.Parent = pa
	self.paLine = pa

	-- Golden bracketed sky lines: they fade in one by one over the night sky.
	local skyRoot = Instance.new("CanvasGroup")
	skyRoot.Name = "SkyLines"
	skyRoot.Position = UDim2.fromScale(0.5, 0.15)
	skyRoot.AnchorPoint = Vector2.new(0.5, 0)
	skyRoot.Size = UDim2.fromScale(0.8, 0.3)
	skyRoot.BackgroundTransparency = 1
	skyRoot.ZIndex = 7
	skyRoot.Parent = gui
	self.skyRoot = skyRoot
	self.skyLines = {}
	for index, line in TEXT.Sky do
		local item = label(skyRoot, line, Theme.Font.Mono, 20, GOLD)
		item.Name = "SkyLine" .. index
		item.Size = UDim2.fromScale(1, 0.22)
		item.Position = UDim2.fromScale(0, 0.02 + (index - 1) * 0.24)
		item.TextTransparency = 1
		item.TextScaled = true
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = 24
		limit.MinTextSize = 11
		limit.Parent = item
		table.insert(self.skyLines, item)
	end

	-- Paper panel beat: a warm white manhwa page slides in from the right, holds,
	-- the gold seam lights at its centre, then the page tears in two along the
	-- seam and the gold window is behind it.
	local paperRoot = Instance.new("CanvasGroup")
	paperRoot.Name = "PaperPanel"
	paperRoot.Size = UDim2.fromScale(1, 1)
	paperRoot.Position = UDim2.fromScale(1.08, 0)
	paperRoot.BackgroundTransparency = 1
	paperRoot.Visible = false
	paperRoot.ZIndex = 9
	paperRoot.Parent = gui
	self.paperRoot = paperRoot
	local ink = Color3.fromRGB(20, 20, 26)
	local tone = Color3.fromRGB(126, 144, 172)

	local function decorate(face: Frame)
		local border = Instance.new("Frame")
		border.Name = "InkBorder"
		border.Position = UDim2.fromScale(0.03, 0.05)
		border.Size = UDim2.fromScale(0.94, 0.9)
		border.BackgroundTransparency = 1
		border.Parent = face
		local stroke = Instance.new("UIStroke")
		stroke.Color = ink
		stroke.Thickness = 5
		stroke.Parent = border

		-- Screentone block in the top corner, cool grey blue.
		for i = 0, 3 do
			local strip = Instance.new("Frame")
			strip.Name = "Screentone"
			strip.Position = UDim2.fromScale(0.66 + i * 0.045, 0.09)
			strip.Size = UDim2.fromScale(0.055, 0.2)
			strip.BackgroundColor3 = tone
			strip.BackgroundTransparency = 0.68
			strip.BorderSizePixel = 0
			strip.Parent = face
		end

		-- Speed line fan on the left half of the page.
		for i = 0, 3 do
			local lineFrame = Instance.new("Frame")
			lineFrame.Name = "SpeedLine"
			lineFrame.Position = UDim2.fromScale(0.3 + i * 0.028, 0.2 + i * 0.05)
			lineFrame.Size = UDim2.fromScale(0.14, 0.008)
			lineFrame.Rotation = -18
			lineFrame.BackgroundColor3 = ink
			lineFrame.BackgroundTransparency = 0.55
			lineFrame.BorderSizePixel = 0
			lineFrame.Parent = face
		end

		-- Series stamp.
		local stamp = label(face, TEXT.Panel.Stamp, Theme.Font.Mono, 18, ink)
		stamp.Name = "Stamp"
		stamp.Position = UDim2.fromScale(0.07, 0.09)
		stamp.Size = UDim2.fromScale(0.3, 0.05)
		stamp.TextXAlignment = Enum.TextXAlignment.Left

		-- Caption box: ink block, paper caption, one gold rule and the vote box.
		local box = Instance.new("Frame")
		box.Name = "CaptionBox"
		box.Position = UDim2.fromScale(0.58, 0.74)
		box.Size = UDim2.fromScale(0.36, 0.1)
		box.BackgroundColor3 = ink
		box.BorderSizePixel = 0
		box.Parent = face
		local caption = label(box, TEXT.Panel.Caption, Theme.Font.Mono, 16, PAPER)
		caption.Name = "Caption"
		caption.Position = UDim2.fromScale(0.05, 0)
		caption.Size = UDim2.fromScale(0.9, 1)
		caption.TextXAlignment = Enum.TextXAlignment.Left
		caption.TextScaled = true
		local goldRule = Instance.new("Frame")
		goldRule.Name = "GoldRule"
		goldRule.Position = UDim2.fromScale(0.58, 0.852)
		goldRule.Size = UDim2.fromScale(0.36, 0.005)
		goldRule.BackgroundColor3 = GOLD
		goldRule.BorderSizePixel = 0
		goldRule.Parent = face
		local vote = label(face, TEXT.Panel.Vote, Theme.Font.Mono, 14, ink)
		vote.Name = "VoteBox"
		vote.Position = UDim2.fromScale(0.58, 0.67)
		vote.Size = UDim2.fromScale(0.3, 0.05)
		vote.TextXAlignment = Enum.TextXAlignment.Left
	end

	local function makeHalf(name: string, isLeft: boolean): Frame
		local half = Instance.new("Frame")
		half.Name = name
		half.AnchorPoint = Vector2.new(if isLeft then 1 else 0, 0.5)
		half.Position = UDim2.fromScale(0.5, 0.5)
		half.Size = UDim2.fromScale(0.5, 1)
		half.BackgroundColor3 = PAPER
		half.BorderSizePixel = 0
		half.ClipsDescendants = true
		half.ZIndex = 1
		half.Parent = paperRoot
		-- The face is twice the screen wide; each half shows its own side.
		local face = Instance.new("Frame")
		face.Name = "Face"
		face.AnchorPoint = Vector2.new(if isLeft then 1 else 0, 0)
		face.Position = if isLeft then UDim2.fromScale(1, 0) else UDim2.fromScale(0, 0)
		face.Size = UDim2.fromScale(2, 1)
		face.BackgroundTransparency = 1
		face.Parent = half
		decorate(face)
		return half
	end
	self.paperLeft = makeHalf("PaperLeft", true)
	self.paperRight = makeHalf("PaperRight", false)

	local paperGlow = Instance.new("Frame")
	paperGlow.Name = "PaperGlow"
	paperGlow.AnchorPoint = Vector2.new(0.5, 0.5)
	paperGlow.Position = UDim2.fromScale(0.5, 0.5)
	paperGlow.Size = UDim2.fromScale(0.22, 0.03)
	paperGlow.BackgroundColor3 = GOLD
	paperGlow.BackgroundTransparency = 1
	paperGlow.BorderSizePixel = 0
	paperGlow.ZIndex = 2
	paperGlow.Parent = paperRoot
	self.paperGlow = paperGlow

	local paperSeam = Instance.new("Frame")
	paperSeam.Name = "PaperSeam"
	paperSeam.AnchorPoint = Vector2.new(0.5, 0.5)
	paperSeam.Position = UDim2.fromScale(0.5, 0.5)
	paperSeam.Size = UDim2.fromScale(0.008, 0)
	paperSeam.BackgroundColor3 = Color3.fromRGB(255, 230, 170)
	paperSeam.BackgroundTransparency = 1
	paperSeam.BorderSizePixel = 0
	paperSeam.ZIndex = 3
	paperSeam.Parent = paperRoot
	self.paperSeam = paperSeam

	return self
end

-- ---------------------------------------------------------------- cues

function UI:_titleShow()
	local title = self.title
	title.GroupTransparency = 0
	title.Position = UDim2.fromScale(0.5, 0.5)
end

function UI:_titleHide()
	tween(self.title, 0.8, { GroupTransparency = 1 }, Enum.EasingStyle.Sine)
end

function UI:_skyLine(index: number)
	local item = self.skyLines[index]
	if not item then
		return
	end
	local rest = UDim2.fromScale(0, 0.02 + (index - 1) * 0.24)
	item.Position = rest + UDim2.fromScale(0, 0.025)
	tween(item, 0.9, { TextTransparency = 0, Position = rest }, Enum.EasingStyle.Sine)
end

-- Open the gold panes from the centre seam. Used by WindowOpen and PanelTear.
function UI:_openWindow()
	self.windowRoot.Visible = true
	self.windowRoot.GroupTransparency = 0
	tween(self.leftPane, 0.95, { Size = UDim2.fromScale(0.5, 1) }, Enum.EasingStyle.Back)
	tween(self.rightPane, 0.95, { Size = UDim2.fromScale(0.5, 1) }, Enum.EasingStyle.Back)
	tween(self.glow, 0.8, { BackgroundTransparency = 0.72 }, Enum.EasingStyle.Sine)
	tween(self.glow, 1.6, { Size = UDim2.fromScale(1.02, 1.06) }, Enum.EasingStyle.Sine)
end

function UI:onShot(id: string)
	if id == "City" then
		-- Fade up from black onto the harbour.
		tween(self.backdrop, 1.4, { BackgroundTransparency = 1 }, Enum.EasingStyle.Sine)
	elseif id == "WatcherRows" then
		-- Fresh sky: every gold line waits for its cue.
		for index, item in self.skyLines do
			item.TextTransparency = 1
			item.Position = UDim2.fromScale(0, 0.02 + (index - 1) * 0.24)
		end
	elseif id == "Toll" then
		-- Dock the gold window to the lower third so Toll stays in the upper half.
		tween(self.windowRoot, 0.7, { Position = UDim2.fromScale(0.5, 0.775) }, Enum.EasingStyle.Sine)
		tween(self.windowScale, 0.7, { Scale = 0.82 }, Enum.EasingStyle.Sine)
	elseif id == "StopPA" then
		-- The sky lines leave with the exterior.
		for _, item in self.skyLines do
			tween(item, 0.6, { TextTransparency = 1 }, Enum.EasingStyle.Sine)
		end
		tween(self.windowRoot, 0.5, { Position = UDim2.fromScale(0.5, 0.46) }, Enum.EasingStyle.Sine)
		tween(self.windowScale, 0.5, { Scale = 1 }, Enum.EasingStyle.Sine)
	end
end

function UI:onCue(id: string, audio: any?)
	if id == "LetterboxIn" then
		local bar = TUNING.LetterboxFraction
		tween(self.barTop, 0.9, { Position = UDim2.fromScale(0, 0) }, Enum.EasingStyle.Cubic)
		tween(self.barBottom, 0.9, { Position = UDim2.fromScale(0, 1 - bar) }, Enum.EasingStyle.Cubic)
	elseif id == "TitleShow" then
		self:_titleShow()
	elseif id == "TitleHide" then
		self:_titleHide()
	elseif id == "SeamGlow" then
		local root = self.windowRoot
		root.Visible = true
		root.GroupTransparency = 0
		self.leftPane.Size = UDim2.fromScale(0.005, 1)
		self.rightPane.Size = UDim2.fromScale(0.005, 1)
		self.seam.Size = UDim2.fromScale(0.006, 0)
		tween(self.seam, 0.55, { Size = UDim2.fromScale(0.006, 0.86) }, Enum.EasingStyle.Cubic)
		self.glow.BackgroundTransparency = 0.96
		tween(self.glow, 0.55, { BackgroundTransparency = 0.8 }, Enum.EasingStyle.Sine)
	elseif id == "WindowOpen" then
		tween(self.seam, 0.35, { Size = UDim2.fromScale(0.006, 0), BackgroundTransparency = 1 }, Enum.EasingStyle.Quad)
		self:_openWindow()
	elseif id == "SkyLine1" then
		self:_skyLine(1)
	elseif id == "SkyLine2" then
		self:_skyLine(2)
	elseif id == "SkyLine3" then
		self:_skyLine(3)
	elseif id == "SkyLine4" then
		self:_skyLine(4)
	elseif id == "PanelIn" then
		local root = self.paperRoot
		root.Visible = true
		root.GroupTransparency = 0
		root.Position = UDim2.fromScale(1.08, 0)
		self.paperLeft.Position = UDim2.fromScale(0.5, 0.5)
		self.paperRight.Position = UDim2.fromScale(0.5, 0.5)
		self.paperLeft.Rotation = 0
		self.paperRight.Rotation = 0
		self.paperSeam.Size = UDim2.fromScale(0.008, 0)
		self.paperSeam.BackgroundTransparency = 1
		self.paperGlow.BackgroundTransparency = 1
		tween(root, 0.5, { Position = UDim2.fromScale(0, 0) }, Enum.EasingStyle.Cubic)
	elseif id == "PanelHold" then
		self.holdAt = os.clock()
	elseif id == "PanelSeam" then
		-- The gold seam lights at the centre of the page and grows.
		self.windowRoot.Visible = true
		self.windowRoot.GroupTransparency = 0
		self.leftPane.Size = UDim2.fromScale(0.005, 1)
		self.rightPane.Size = UDim2.fromScale(0.005, 1)
		self.glow.Size = UDim2.fromScale(1.06, 1.12)
		self.glow.BackgroundTransparency = 0.9
		tween(self.glow, 0.5, { BackgroundTransparency = 0.78 }, Enum.EasingStyle.Sine)
		self.paperSeam.BackgroundTransparency = 0
		tween(self.paperSeam, 0.5, { Size = UDim2.fromScale(0.008, 1) }, Enum.EasingStyle.Cubic)
		self.paperGlow.BackgroundTransparency = 0.92
		tween(self.paperGlow, 0.5, { BackgroundTransparency = 0.7 }, Enum.EasingStyle.Sine)
	elseif id == "PanelTear" then
		-- The page tears along the seam; the gold window opens behind it.
		tween(self.paperLeft, 0.5, { Position = UDim2.fromScale(-0.02, 0.5), Rotation = -7 }, Enum.EasingStyle.Cubic)
		tween(self.paperRight, 0.5, { Position = UDim2.fromScale(1.02, 0.5), Rotation = 7 }, Enum.EasingStyle.Cubic)
		tween(self.paperGlow, 0.4, { BackgroundTransparency = 1 }, Enum.EasingStyle.Sine)
		tween(
			self.paperSeam,
			0.5,
			{ Size = UDim2.fromScale(0.008, 0), BackgroundTransparency = 1 },
			Enum.EasingStyle.Quad
		)
		self:_openWindow()
		task.delay(0.55, function()
			if self.paperRoot then
				self.paperRoot.Visible = false
			end
		end)
	elseif id == "WindowHeader" then
		self.content.GroupTransparency = 0
		self.content.Position = UDim2.fromOffset(0, 8)
		tween(self.content, 0.5, { Position = UDim2.fromOffset(0, 0) }, Enum.EasingStyle.Cubic)
		self.body.Text = ""
		self.page.Text = "1 / 2"
	elseif id == "WindowSettle" then
		tween(self.glow, 0.8, { BackgroundTransparency = 0.84 }, Enum.EasingStyle.Sine)
	elseif id == "PALine" then
		self.paLine.Text = TEXT.PA
		self.paLine.TextTransparency = 1
		tween(self.paLine, 0.25, { TextTransparency = 0 }, Enum.EasingStyle.Sine)
	elseif id == "PAGone" then
		tween(self.paLine, 0.6, { TextTransparency = 1 }, Enum.EasingStyle.Sine)
	elseif id == "TollLine1" then
		self:_type(TEXT.Window.Line1, 2.3, audio)
	elseif id == "TollLine2" then
		self:_type(TEXT.Window.Line2, 0.9, audio, true)
	elseif id == "WindowClose" then
		self.typeToken += 1
		tween(self.content, 0.3, { GroupTransparency = 1 }, Enum.EasingStyle.Sine)
		tween(self.leftPane, 0.5, { Size = UDim2.fromScale(0.005, 1) }, Enum.EasingStyle.Cubic)
		tween(self.rightPane, 0.5, { Size = UDim2.fromScale(0.005, 1) }, Enum.EasingStyle.Cubic)
		tween(self.glow, 0.5, { BackgroundTransparency = 0.98 }, Enum.EasingStyle.Sine)
		task.delay(0.55, function()
			if self.windowRoot then
				self.windowRoot.Visible = false
			end
		end)
	elseif id == "Blackout" then
		tween(self.backdrop, 0.45, { BackgroundTransparency = 0 }, Enum.EasingStyle.Sine)
	elseif id == "BlackoutLift" then
		tween(self.backdrop, 1.1, { BackgroundTransparency = 1 }, Enum.EasingStyle.Sine)
	elseif id == "FadeOut" then
		tween(self.backdrop, 1.15, { BackgroundTransparency = 0 }, Enum.EasingStyle.Sine)
	end
end

-- Typewriter into the gold window body. New lines append under the first.
function UI:_type(text: string, duration: number, audio: any?, newLine: boolean?)
	self.typeToken += 1
	local mine = self.typeToken
	local prefix = if newLine then self.body.Text .. "\n" else ""
	local total = math.max(1, utf8.len(text) or #text)
	local started = os.clock()
	task.spawn(function()
		local lastTick = 0
		while true do
			if mine ~= self.typeToken then
				return
			end
			local elapsed = os.clock() - started
			local alpha = math.clamp(elapsed / duration, 0, 1)
			local count = math.floor(alpha * total + 0.5)
			local cut = utf8.offset(text, count + 1)
			local shown = if cut then string.sub(text, 1, cut - 1) else text
			self.body.Text = prefix .. shown
			if audio and count >= lastTick + 3 then
				lastTick = count
				audio:play("WindowType", 0.35)
			end
			if alpha >= 1 then
				break
			end
			task.wait()
		end
	end)
end

function UI:destroy()
	if self.gui then
		self.gui:Destroy()
		self.gui = nil
	end
end

return {
	new = UI.new,
}
