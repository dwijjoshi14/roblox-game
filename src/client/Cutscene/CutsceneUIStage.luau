--!strict
--[[
	CutsceneUIStage.luau
	The manhwa stage layers for the opening cutscene:
	  Foreground   drifting pages outdoors and motes in the carriage (parallax)
	  ChapterPanel bordered panel that slides in (City)
	  InsetPanel   small chapter card that overlaps the main frame (Hero)
	  VerticalStrip tall bordered strip that frames the giant reveal (Giant)
	  GoldBeat     hard black and gold flash where the gold first lands
	Also owns the Reduce Motion panel paths: instant changes, no sliding.
--]]

local U = require(script.Parent:WaitForChild("CutsceneUIUtil"))

local GOLD = U.GOLD
local CYAN = U.CYAN
local PAPER = U.PAPER
local INK = U.INK
local STAR_CYAN = U.STAR_CYAN
local DEEP = U.DEEP
local DEEP_PANEL = U.DEEP_PANEL
local Theme = U.Theme
local TEXT = U.TEXT
local TUNING = U.TUNING
local UIKit = U.UIKit
local box = U.box
local label = U.label
local paperPage = U.paperPage
local tween = U.tween

local FG_PAGES = {
	{ nx = 0.08, ny = 0.2, speed = 0.22, amp = 0.035, phase = 0.4, rot = -14 },
	{ nx = 0.2, ny = 0.72, speed = 0.16, amp = 0.022, phase = 1.9, rot = 10 },
	{ nx = 0.42, ny = 0.14, speed = 0.12, amp = 0.03, phase = 3.1, rot = 22 },
	{ nx = 0.62, ny = 0.82, speed = 0.19, amp = 0.028, phase = 4.4, rot = -8 },
	{ nx = 0.8, ny = 0.24, speed = 0.14, amp = 0.04, phase = 5.2, rot = 16 },
	{ nx = 0.93, ny = 0.66, speed = 0.25, amp = 0.02, phase = 2.6, rot = -20 },
	{ nx = 0.52, ny = 0.52, speed = 0.1, amp = 0.018, phase = 0.9, rot = 6 },
}
local FG_MOTES = {
	{ nx = 0.14, ny = 0.46, speed = 0.3, amp = 0.02, phase = 0.2 },
	{ nx = 0.3, ny = 0.18, speed = 0.24, amp = 0.015, phase = 1.4 },
	{ nx = 0.68, ny = 0.2, speed = 0.27, amp = 0.022, phase = 2.8 },
	{ nx = 0.86, ny = 0.5, speed = 0.21, amp = 0.018, phase = 4.1 },
	{ nx = 0.5, ny = 0.78, speed = 0.18, amp = 0.024, phase = 5.5 },
	{ nx = 0.24, ny = 0.88, speed = 0.33, amp = 0.012, phase = 3.6 },
}

local Stage = {}

function Stage.build(gui: any, ui: any): ()
	-- ------------------------------------------------------------ foreground parallax layer

	local fgLayer = Instance.new("Frame")
	fgLayer.Name = "Foreground"
	fgLayer.Size = UDim2.fromScale(1, 1)
	fgLayer.BackgroundTransparency = 1
	fgLayer.BorderSizePixel = 0
	fgLayer.ZIndex = 4
	fgLayer.Visible = false
	fgLayer.Parent = gui
	ui.fgLayer = fgLayer

	for index, spec in FG_PAGES do
		local page = paperPage(fgLayer)
		page.Name = "Page" .. index
		page.Visible = false
		table.insert(ui.fgPages, {
			frame = page,
			nx = spec.nx,
			ny = spec.ny,
			speed = spec.speed,
			amp = spec.amp,
			phase = spec.phase,
			rot = spec.rot,
		})
	end
	for index, spec in FG_MOTES do
		local mote = Instance.new("Frame")
		mote.Name = "Mote" .. index
		mote.AnchorPoint = Vector2.new(0.5, 0.5)
		mote.Size = UDim2.fromOffset(3, 3)
		mote.BackgroundColor3 = if index % 2 == 0 then GOLD else STAR_CYAN
		mote.BackgroundTransparency = 0.45
		mote.BorderSizePixel = 0
		mote.Visible = false
		mote.ZIndex = 4
		mote.Parent = fgLayer
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(1, 0)
		corner.Parent = mote
		table.insert(ui.fgMotes, {
			frame = mote,
			nx = spec.nx,
			ny = spec.ny,
			speed = spec.speed,
			amp = spec.amp,
			phase = spec.phase,
		})
	end

	-- Letterbox bars start off screen and slide in.
	local barHeight = TUNING.LetterboxFraction
	local top = box(gui, "LetterboxTop", Color3.fromRGB(0, 0, 0), 0)
	top.Size = UDim2.fromScale(1, barHeight)
	top.Position = UDim2.fromScale(0, -barHeight)
	top.ZIndex = 5
	ui.barTop = top

	local bottom = box(gui, "LetterboxBottom", Color3.fromRGB(0, 0, 0), 0)
	bottom.Size = UDim2.fromScale(1, barHeight)
	bottom.Position = UDim2.fromScale(0, 1)
	bottom.ZIndex = 5
	ui.barBottom = bottom

	-- ------------------------------------------------------------ bordered chapter panel (slides in)

	local slide = Instance.new("CanvasGroup")
	slide.Name = "ChapterPanel"
	slide.AnchorPoint = Vector2.new(0, 0.5)
	slide.Position = UDim2.fromScale(-0.4, 0.42)
	slide.Size = UDim2.fromScale(0.3, 0.4)
	slide.BackgroundTransparency = 1
	slide.Visible = false
	slide.ZIndex = 6
	slide.Parent = gui
	ui.slidePanel = slide

	local slideFace = box(slide, "Face", PAPER, 0)
	slideFace.Size = UDim2.fromScale(1, 1)
	slideFace.ZIndex = 2
	local slideInk = Instance.new("UIStroke")
	slideInk.Color = INK
	slideInk.Thickness = 4
	slideInk.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	slideInk.Parent = slideFace
	local slideInner = box(slideFace, "Inner", PAPER, 1)
	slideInner.Position = UDim2.fromScale(0.04, 0.05)
	slideInner.Size = UDim2.fromScale(0.92, 0.9)
	slideInner.ZIndex = 3
	local slideInnerStroke = Instance.new("UIStroke")
	slideInnerStroke.Color = INK
	slideInnerStroke.Thickness = 1.5
	slideInnerStroke.Transparency = 0.45
	slideInnerStroke.Parent = slideInner

	local slideStamp = label(slideFace, TEXT.Panel.Stamp, Theme.Font.Holo, 20, INK)
	slideStamp.Name = "Stamp"
	slideStamp.Position = UDim2.fromScale(0.08, 0.11)
	slideStamp.Size = UDim2.fromScale(0.84, 0.14)
	slideStamp.TextXAlignment = Enum.TextXAlignment.Left
	slideStamp.TextScaled = true
	slideStamp.ZIndex = 4
	local slideStampLimit = Instance.new("UITextSizeConstraint")
	slideStampLimit.MaxTextSize = 24
	slideStampLimit.MinTextSize = 10
	slideStampLimit.Parent = slideStamp

	local slideChapter = label(slideFace, TEXT.Panel.Caption, Theme.Font.Mono, 16, INK)
	slideChapter.Name = "OnPanelCaption"
	slideChapter.Position = UDim2.fromScale(0.08, 0.3)
	slideChapter.Size = UDim2.fromScale(0.84, 0.34)
	slideChapter.TextWrapped = true
	slideChapter.TextXAlignment = Enum.TextXAlignment.Left
	slideChapter.TextYAlignment = Enum.TextYAlignment.Top
	slideChapter.TextScaled = true
	slideChapter.ZIndex = 4
	local slideChapterLimit = Instance.new("UITextSizeConstraint")
	slideChapterLimit.MaxTextSize = 20
	slideChapterLimit.MinTextSize = 10
	slideChapterLimit.Parent = slideChapter

	local slideRule = box(slideFace, "GoldRule", GOLD, 0)
	slideRule.Position = UDim2.fromScale(0.08, 0.78)
	slideRule.Size = UDim2.fromScale(0.34, 0.012)
	slideRule.ZIndex = 4

	local slideVote = label(slideFace, TEXT.Panel.Vote, Theme.Font.Mono, 13, INK)
	slideVote.Name = "OnPanelVote"
	slideVote.Position = UDim2.fromScale(0.08, 0.82)
	slideVote.Size = UDim2.fromScale(0.84, 0.1)
	slideVote.TextXAlignment = Enum.TextXAlignment.Left
	slideVote.TextScaled = true
	slideVote.ZIndex = 4
	local slideVoteLimit = Instance.new("UITextSizeConstraint")
	slideVoteLimit.MaxTextSize = 16
	slideVoteLimit.MinTextSize = 9
	slideVoteLimit.Parent = slideVote

	-- ------------------------------------------------------------ inset chapter panel (overlaps the frame)

	local inset = Instance.new("CanvasGroup")
	inset.Name = "InsetPanel"
	inset.AnchorPoint = Vector2.new(1, 1)
	inset.Position = UDim2.fromScale(0.965, 0.935)
	inset.Size = UDim2.fromScale(0.3, 0.25)
	inset.BackgroundTransparency = 1
	inset.Visible = false
	inset.ZIndex = 12
	inset.Parent = gui
	ui.insetPanel = inset
	local insetScale = Instance.new("UIScale")
	insetScale.Scale = 1
	insetScale.Parent = inset
	ui.insetScale = insetScale

	local insetFace = box(inset, "Face", DEEP_PANEL, 0.04)
	insetFace.Size = UDim2.fromScale(1, 1)
	insetFace.ZIndex = 2
	local insetInk = Instance.new("UIStroke")
	insetInk.Color = INK
	insetInk.Thickness = 4
	insetInk.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	insetInk.Parent = insetFace
	local insetLine = box(insetFace, "PaperEdge", PAPER, 0.25)
	insetLine.Position = UDim2.fromScale(0.03, 0.05)
	insetLine.Size = UDim2.fromScale(0.94, 0.9)
	insetLine.BackgroundTransparency = 1
	insetLine.ZIndex = 3
	local insetLineStroke = Instance.new("UIStroke")
	insetLineStroke.Color = PAPER
	insetLineStroke.Thickness = 1
	insetLineStroke.Transparency = 0.55
	insetLineStroke.Parent = insetLine
	local insetTop = box(insetFace, "GoldBar", GOLD, 0)
	insetTop.Position = UDim2.fromScale(0, 0)
	insetTop.Size = UDim2.fromScale(1, 0.025)
	insetTop.ZIndex = 4

	local insetStamp = label(insetFace, TEXT.Phone.Header, Theme.Font.Holo, 26, GOLD)
	insetStamp.Name = "InsetStamp"
	insetStamp.Position = UDim2.fromScale(0.07, 0.14)
	insetStamp.Size = UDim2.fromScale(0.86, 0.24)
	insetStamp.TextXAlignment = Enum.TextXAlignment.Left
	insetStamp.TextScaled = true
	insetStamp.ZIndex = 4
	local insetStampLimit = Instance.new("UITextSizeConstraint")
	insetStampLimit.MaxTextSize = 30
	insetStampLimit.MinTextSize = 12
	insetStampLimit.Parent = insetStamp

	local insetChapter = label(insetFace, TEXT.Phone.Chapter, Theme.Font.Mono, 14, CYAN)
	insetChapter.Name = "InsetChapter"
	insetChapter.Position = UDim2.fromScale(0.07, 0.42)
	insetChapter.Size = UDim2.fromScale(0.86, 0.16)
	insetChapter.TextXAlignment = Enum.TextXAlignment.Left
	insetChapter.TextScaled = true
	insetChapter.ZIndex = 4
	local insetChapterLimit = Instance.new("UITextSizeConstraint")
	insetChapterLimit.MaxTextSize = 18
	insetChapterLimit.MinTextSize = 10
	insetChapterLimit.Parent = insetChapter

	local insetRule = box(insetFace, "InsetRule", PAPER, 0.5)
	insetRule.Position = UDim2.fromScale(0.07, 0.64)
	insetRule.Size = UDim2.fromScale(0.5, 0.008)
	insetRule.ZIndex = 4

	local insetByline = label(insetFace, TEXT.Phone.Byline, Theme.Font.Mono, 12, PAPER)
	insetByline.Name = "InsetByline"
	insetByline.Position = UDim2.fromScale(0.07, 0.72)
	insetByline.Size = UDim2.fromScale(0.86, 0.18)
	insetByline.TextXAlignment = Enum.TextXAlignment.Left
	insetByline.TextScaled = true
	insetByline.TextTransparency = 0.25
	insetByline.ZIndex = 4
	local insetBylineLimit = Instance.new("UITextSizeConstraint")
	insetBylineLimit.MaxTextSize = 16
	insetBylineLimit.MinTextSize = 9
	insetBylineLimit.Parent = insetByline

	-- ------------------------------------------------------------ tall vertical strip (the reveal)

	local strip = Instance.new("CanvasGroup")
	strip.Name = "VerticalStrip"
	strip.Size = UDim2.fromScale(1, 1)
	strip.BackgroundTransparency = 1
	strip.Visible = false
	strip.ZIndex = 8
	strip.Parent = gui
	ui.stripPanel = strip

	local leftMask = box(strip, "LeftMask", DEEP, 0.34)
	leftMask.Position = UDim2.fromScale(0, 0)
	leftMask.Size = UDim2.fromScale(0.39, 1)
	leftMask.ZIndex = 1
	ui.leftMask = leftMask
	local rightMask = box(strip, "RightMask", DEEP, 0.34)
	rightMask.Position = UDim2.fromScale(0.73, 0)
	rightMask.Size = UDim2.fromScale(0.27, 1)
	rightMask.ZIndex = 1
	ui.rightMask = rightMask

	local stripFrame = Instance.new("Frame")
	stripFrame.Name = "StripFrame"
	stripFrame.Position = UDim2.fromScale(0.39, 0.05)
	stripFrame.Size = UDim2.fromScale(0.34, 0.9)
	stripFrame.BackgroundTransparency = 1
	stripFrame.BorderSizePixel = 0
	stripFrame.ZIndex = 2
	stripFrame.Parent = strip
	ui.stripFrame = stripFrame
	local stripInk = Instance.new("UIStroke")
	stripInk.Color = INK
	stripInk.Thickness = 6
	stripInk.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stripInk.Parent = stripFrame
	local stripInner = Instance.new("Frame")
	stripInner.Name = "PaperEdge"
	stripInner.Position = UDim2.fromScale(0, 0)
	stripInner.Size = UDim2.fromScale(1, 1)
	stripInner.BackgroundTransparency = 1
	stripInner.ZIndex = 3
	stripInner.Parent = stripFrame
	local stripPaper = Instance.new("UIStroke")
	stripPaper.Color = PAPER
	stripPaper.Thickness = 2
	stripPaper.Transparency = 0.15
	stripPaper.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stripPaper.Parent = stripInner
	local stripTick = box(stripFrame, "GoldTick", GOLD, 0)
	stripTick.AnchorPoint = Vector2.new(0, 0)
	stripTick.Position = UDim2.fromScale(0, 0)
	stripTick.Size = UDim2.fromOffset(26, 5)
	stripTick.ZIndex = 4

	local stripCaption = label(strip, TEXT.Sky[3], Theme.Font.Mono, 18, CYAN)
	stripCaption.Name = "StripCaption"
	stripCaption.AnchorPoint = Vector2.new(0.5, 1)
	stripCaption.Position = UDim2.fromScale(0.56, 0.985)
	stripCaption.Size = UDim2.fromScale(0.5, 0.05)
	stripCaption.TextScaled = true
	stripCaption.TextTransparency = 1
	stripCaption.ZIndex = 5
	local stripCaptionLimit = Instance.new("UITextSizeConstraint")
	stripCaptionLimit.MaxTextSize = 22
	stripCaptionLimit.MinTextSize = 10
	stripCaptionLimit.Parent = stripCaption
	ui.stripCaption = stripCaption
end

function Stage.layout(ui: any, w: number, h: number): ()
	local pageW = math.clamp(math.floor(w * 0.024), 14, 40)
	for _, item in ui.fgPages do
		item.frame.Size = UDim2.fromOffset(pageW, math.floor(pageW * 1.3))
	end
	local phoneShape = w < 760 or h > w
	ui.slidePanel.Size = if phoneShape then UDim2.fromScale(0.5, 0.24) else UDim2.fromScale(0.3, 0.4)
	ui.insetPanel.Size = if phoneShape then UDim2.fromScale(0.56, 0.15) else UDim2.fromScale(0.3, 0.25)
end

local Methods: any = {}
function Methods:_placeFg(time: number): ()
	if not self.fgLayer then
		return
	end
	local w = self.width or 1
	local h = self.height or 1
	local motion = UIKit.motionEnabled()
	local t = if motion then time else 0
	for _, item in self.fgPages do
		local sway = math.sin(t * item.speed + item.phase) * item.amp
		local bob = math.cos(t * item.speed * 0.8 + item.phase * 1.3) * item.amp * 0.7
		item.frame.Position = UDim2.fromOffset((item.nx + sway) * w, (item.ny + bob) * h)
		item.frame.Rotation = item.rot + (if motion then math.sin(t * item.speed * 0.6 + item.phase) * 9 else 0)
	end
	for _, item in self.fgMotes do
		local sway = math.sin(t * item.speed + item.phase) * item.amp
		local bob = math.cos(t * item.speed * 0.7 + item.phase) * item.amp * 0.8
		item.frame.Position = UDim2.fromOffset((item.nx + sway) * w, (item.ny + bob) * h)
	end
end

-- Called every frame by CutsceneService.
-- ---------------------------------------------------------------- manhwa panels

-- Bordered chapter panel: slides in from the left, holds, slides away.
function Methods:_slidePanelIn(): ()
	local panel = self.slidePanel
	self.slideToken += 1
	panel.Visible = true
	if not UIKit.motionEnabled() then
		panel.GroupTransparency = 0
		panel.Position = UDim2.fromScale(0.055, 0.42)
		return
	end
	panel.Position = UDim2.fromScale(-0.38, 0.42)
	panel.GroupTransparency = 1
	tween(panel, 0.28, { GroupTransparency = 0 }, Enum.EasingStyle.Quad)
	tween(panel, 0.55, { Position = UDim2.fromScale(0.055, 0.42) }, Enum.EasingStyle.Quart)
end

function Methods:_slidePanelOut(): ()
	local panel = self.slidePanel
	self.slideToken += 1
	local mine = self.slideToken
	if not UIKit.motionEnabled() then
		panel.Visible = false
		return
	end
	tween(panel, 0.4, { Position = UDim2.fromScale(-0.38, 0.42) }, Enum.EasingStyle.Quart)
	task.delay(0.44, function()
		if self.slideToken == mine and panel.Parent then
			panel.Visible = false
		end
	end)
end

-- Inset chapter card: snaps in over the lower right of the frame and overlaps
-- the letterbox edge.
function Methods:_insetIn(): ()
	local panel = self.insetPanel
	self.insetToken += 1
	local w = self.width or 1
	local h = self.height or 1
	local rest = UDim2.fromOffset(math.floor(w * 0.965), math.floor(h * 0.935))
	panel.Visible = true
	if not UIKit.motionEnabled() then
		panel.GroupTransparency = 0
		panel.Position = rest
		self.insetScale.Scale = 1
		return
	end
	panel.GroupTransparency = 1
	panel.Position = UDim2.fromOffset(math.floor(w * 1.03), math.floor(h * 0.98))
	self.insetScale.Scale = 0.86
	tween(panel, 0.22, { GroupTransparency = 0 }, Enum.EasingStyle.Quad)
	tween(panel, 0.36, { Position = rest }, Enum.EasingStyle.Back)
	tween(self.insetScale, 0.36, { Scale = 1 }, Enum.EasingStyle.Back)
end

function Methods:_insetOut(): ()
	local panel = self.insetPanel
	self.insetToken += 1
	local mine = self.insetToken
	if not UIKit.motionEnabled() then
		panel.Visible = false
		return
	end
	tween(panel, 0.3, { GroupTransparency = 1 }, Enum.EasingStyle.Quad)
	task.delay(0.32, function()
		if self.insetToken == mine and panel.Parent then
			panel.Visible = false
		end
	end)
end

-- Tall vertical strip: masks close over the whole frame, then the strip opens
-- from the centre outward and frames the giant inside it like a webtoon panel.
function Methods:_stripOpen(): ()
	local panel = self.stripPanel
	self.stripToken += 1
	panel.Visible = true
	panel.GroupTransparency = 0
	if not UIKit.motionEnabled() then
		self.leftMask.Size = UDim2.fromScale(0.39, 1)
		self.rightMask.Position = UDim2.fromScale(0.73, 0)
		self.rightMask.Size = UDim2.fromScale(0.27, 1)
		self.stripFrame.Position = UDim2.fromScale(0.39, 0.05)
		self.stripFrame.Size = UDim2.fromScale(0.34, 0.9)
		self.stripCaption.TextTransparency = 0
		return
	end
	self.leftMask.Size = UDim2.fromScale(0.56, 1)
	self.rightMask.Position = UDim2.fromScale(0.56, 0)
	self.rightMask.Size = UDim2.fromScale(0.44, 1)
	self.stripFrame.Position = UDim2.fromScale(0.56, 0.05)
	self.stripFrame.Size = UDim2.fromScale(0, 0.9)
	self.stripCaption.TextTransparency = 1
	tween(self.leftMask, 0.7, { Size = UDim2.fromScale(0.39, 1) }, Enum.EasingStyle.Quart)
	tween(
		self.rightMask,
		0.7,
		{ Position = UDim2.fromScale(0.73, 0), Size = UDim2.fromScale(0.27, 1) },
		Enum.EasingStyle.Quart
	)
	tween(
		self.stripFrame,
		0.7,
		{ Position = UDim2.fromScale(0.39, 0.05), Size = UDim2.fromScale(0.34, 0.9) },
		Enum.EasingStyle.Quart
	)
	tween(self.stripCaption, 0.5, { TextTransparency = 0 }, Enum.EasingStyle.Sine)
end

function Methods:_stripClose(): ()
	local panel = self.stripPanel
	self.stripToken += 1
	local mine = self.stripToken
	if not UIKit.motionEnabled() then
		panel.Visible = false
		return
	end
	tween(self.leftMask, 0.4, { Size = UDim2.fromScale(0.56, 1) }, Enum.EasingStyle.Quart)
	tween(
		self.rightMask,
		0.4,
		{ Position = UDim2.fromScale(0.56, 0), Size = UDim2.fromScale(0.44, 1) },
		Enum.EasingStyle.Quart
	)
	tween(
		self.stripFrame,
		0.4,
		{ Position = UDim2.fromScale(0.56, 0.05), Size = UDim2.fromScale(0, 0.9) },
		Enum.EasingStyle.Quart
	)
	tween(self.stripCaption, 0.25, { TextTransparency = 1 }, Enum.EasingStyle.Sine)
	task.delay(0.44, function()
		if self.stripToken == mine and panel.Parent then
			panel.Visible = false
		end
	end)
end

-- ---------------------------------------------------------------- the gold beat

-- Hard tonal beat: the cold frame cuts to black for an instant, one gold seam
-- burns through, a gold flash lands, then the frame clears onto the open
-- window. Reduce Motion keeps the beat with no tweening.
function Methods:_goldBeat(): ()
	self.beatBlack.Visible = true
	self.beatBlack.BackgroundTransparency = 0
	self.beatFlash.Visible = true
	self.beatFlash.BackgroundTransparency = 0.45
	self.beatLine.Visible = true
	self.beatLine.Size = UDim2.fromScale(0.004, 0.92)
	if not UIKit.motionEnabled() then
		task.delay(0.12, function()
			self:_goldBeatOff()
		end)
		return
	end
	task.delay(0.1, function()
		if not self.gui then
			return
		end
		tween(self.beatFlash, 0.45, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad)
		tween(self.beatBlack, 0.5, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad)
		tween(self.beatLine, 0.5, { Size = UDim2.fromScale(0.004, 0) }, Enum.EasingStyle.Quart)
		task.delay(0.55, function()
			self:_goldBeatOff()
		end)
	end)
end

function Methods:_goldBeatOff(): ()
	if not self.gui then
		return
	end
	self.beatBlack.Visible = false
	self.beatBlack.BackgroundTransparency = 1
	self.beatFlash.Visible = false
	self.beatFlash.BackgroundTransparency = 1
	self.beatLine.Visible = false
	self.beatLine.Size = UDim2.fromScale(0.004, 0)
end

function Stage.placeFg(ui: any, time: number): ()
	Methods._placeFg(ui, time)
end

function Stage.slideIn(ui: any): ()
	Methods._slidePanelIn(ui)
end

function Stage.slideOut(ui: any): ()
	Methods._slidePanelOut(ui)
end

function Stage.insetIn(ui: any): ()
	Methods._insetIn(ui)
end

function Stage.insetOut(ui: any): ()
	Methods._insetOut(ui)
end

function Stage.stripOpen(ui: any): ()
	Methods._stripOpen(ui)
end

function Stage.stripClose(ui: any): ()
	Methods._stripClose(ui)
end

function Stage.goldBeat(ui: any): ()
	Methods._goldBeat(ui)
end

function Stage.goldBeatOff(ui: any): ()
	Methods._goldBeatOff(ui)
end

-- Per frame: foreground drift and the small panel parallax. Reduce Motion
-- keeps every layer still.
function Stage.update(ui: any, time: number, motion: boolean): ()
	if ui.fgLayer.Visible then
		Methods._placeFg(ui, time)
	end
	local w = ui.width or 1
	local h = ui.height or 1
	if motion and ui.insetPanel.Visible then
		ui.insetPanel.Position = UDim2.fromOffset(
			math.floor(w * 0.965 + math.sin(time * 0.6) * 4),
			math.floor(h * 0.935 + math.cos(time * 0.5) * 5)
		)
	end
	if motion and ui.slidePanel.Visible then
		ui.slidePanel.Position = UDim2.fromOffset(
			math.floor(w * 0.055 + math.sin(time * 0.5) * 4),
			math.floor(h * 0.42 + math.cos(time * 0.4) * 6)
		)
	end
end

return Stage
