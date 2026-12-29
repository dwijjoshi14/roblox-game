--!strict
--[[
	CutsceneUIGlass.luau
	The glass and paper layers of the opening cutscene: the gold window that
	folds open from a centre seam, the PA line and the gold bracketed sky lines,
	the torn manhwa page, the window typewriter and the sky line reveal.
--]]

local U = require(script.Parent:WaitForChild("CutsceneUIUtil"))

local GOLD = U.GOLD
local PAPER = U.PAPER
local Theme = U.Theme
local TEXT = U.TEXT
local box = U.box
local label = U.label
local tween = U.tween

local Glass = {}

function Glass.buildWindow(gui: any, ui: any): ()
	-- ------------------------------------------------------------ gold window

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
	ui.windowRoot = windowRoot

	local sizeLimit = Instance.new("UISizeConstraint")
	sizeLimit.MaxSize = Vector2.new(680, 320)
	sizeLimit.MinSize = Vector2.new(300, 168)
	sizeLimit.Parent = windowRoot

	local windowScale = Instance.new("UIScale")
	windowScale.Scale = 1
	windowScale.Parent = windowRoot
	ui.windowScale = windowScale

	-- Outer glow, behind the glass.
	local glow = box(windowRoot, "Glow", GOLD, 0.86)
	glow.AnchorPoint = Vector2.new(0.5, 0.5)
	glow.Position = UDim2.fromScale(0.5, 0.5)
	glow.Size = UDim2.fromScale(1.06, 1.12)
	glow.ZIndex = 0
	ui.glow = glow

	-- Two glass panes, hinged at the centre line.
	local function makePane(name: string, anchorX: number, positionX: number): Frame
		-- Round 10: near opaque panes. The old gradient let up to 32% of the
		-- scene through at the pane edges, so the avatar bled into the header.
		local pane = box(windowRoot, name, Color3.fromRGB(12, 20, 38), 0)
		pane.AnchorPoint = Vector2.new(anchorX, 0.5)
		pane.Position = UDim2.fromScale(positionX, 0.5)
		pane.Size = UDim2.fromScale(0.005, 1)
		pane.ClipsDescendants = true
		pane.ZIndex = 1

		local gradient = Instance.new("UIGradient")
		gradient.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(16, 34, 72)),
			ColorSequenceKeypoint.new(0.55, Color3.fromRGB(12, 22, 44)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(30, 42, 70)),
		})
		gradient.Rotation = if anchorX == 1 then 0 else 180
		gradient.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.6, 0.04),
			NumberSequenceKeypoint.new(1, 0.1),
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
		local shine = box(pane, "Shine", Color3.fromRGB(220, 236, 255), 0.86)
		shine.AnchorPoint = Vector2.new(0.5, 0.5)
		shine.Position = UDim2.fromScale(if anchorX == 1 then 0.65 else 0.35, 0.28)
		shine.Size = UDim2.fromScale(0.7, 0.06)
		shine.Rotation = if anchorX == 1 then -22 else 22
		shine.ZIndex = 2
		return pane
	end

	ui.leftPane = makePane("LeftPane", 1, 0.5)
	ui.rightPane = makePane("RightPane", 0, 0.5)

	-- Centre seam: a gold hairline that lights up first.
	local seam = box(windowRoot, "Seam", Color3.fromRGB(255, 230, 170), 0)
	seam.AnchorPoint = Vector2.new(0.5, 0.5)
	seam.Position = UDim2.fromScale(0.5, 0.5)
	seam.Size = UDim2.fromScale(0.006, 0)
	seam.ZIndex = 3
	ui.seam = seam

	-- Window content fades in on top of the panes.
	local content = Instance.new("CanvasGroup")
	content.Name = "Content"
	content.Size = UDim2.fromScale(1, 1)
	content.BackgroundTransparency = 1
	content.GroupTransparency = 1
	content.ZIndex = 5
	content.Parent = windowRoot
	ui.content = content

	local footer = label(content, TEXT.Window.Footer, Theme.Font.Mono, 14, GOLD)
	footer.Name = "Footer"
	footer.Size = UDim2.new(0.7, 0, 0, 18)
	footer.Position = UDim2.fromOffset(22, 12)
	footer.TextXAlignment = Enum.TextXAlignment.Left
	ui.footer = footer

	-- Round 10: the "- ❐ ✖" window chrome row was removed. On the ticket style
	-- window it read as two stray marks above the header.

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
	ui.header = header

	local subtitle = label(content, TEXT.Window.Title, Theme.Font.Mono, 15, Color3.fromRGB(190, 206, 228))
	subtitle.Name = "Subtitle"
	subtitle.Size = UDim2.new(1, -44, 0, 18)
	subtitle.Position = UDim2.fromOffset(22, 80)
	subtitle.TextXAlignment = Enum.TextXAlignment.Left
	ui.subtitle = subtitle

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
	ui.body = body

	local page = label(content, "1 / 2", Theme.Font.Mono, 13, Color3.fromRGB(170, 184, 206))
	page.Name = "Page"
	page.Size = UDim2.new(1, -44, 0, 16)
	page.Position = UDim2.new(0, 22, 1, -24)
	page.TextXAlignment = Enum.TextXAlignment.Right
	ui.page = page
end

function Glass.buildSkyAndPA(gui: any, ui: any): ()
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
	ui.paLine = pa

	-- Golden bracketed sky lines: they fade in one by one over the night sky.
	local skyRoot = Instance.new("CanvasGroup")
	skyRoot.Name = "SkyLines"
	skyRoot.Position = UDim2.fromScale(0.5, 0.15)
	skyRoot.AnchorPoint = Vector2.new(0.5, 0)
	skyRoot.Size = UDim2.fromScale(0.8, 0.3)
	skyRoot.BackgroundTransparency = 1
	skyRoot.ZIndex = 7
	skyRoot.Parent = gui
	ui.skyRoot = skyRoot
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
		table.insert(ui.skyLines, item)
	end
end

function Glass.buildPaper(gui: any, ui: any): ()
	-- Paper panel beat: a warm white manhwa page slides in from the right, holds,
	-- the frame snaps to gold at its centre, the gold window opens behind it,
	-- then the page tears in two along the seam.
	local paperRoot = Instance.new("CanvasGroup")
	paperRoot.Name = "PaperPanel"
	paperRoot.Size = UDim2.fromScale(1, 1)
	paperRoot.Position = UDim2.fromScale(1.08, 0)
	paperRoot.BackgroundTransparency = 1
	paperRoot.Visible = false
	paperRoot.ZIndex = 9
	paperRoot.Parent = gui
	ui.paperRoot = paperRoot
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
			local toneStrip = box(face, "Screentone", tone, 0.68)
			toneStrip.Position = UDim2.fromScale(0.66 + i * 0.045, 0.09)
			toneStrip.Size = UDim2.fromScale(0.055, 0.2)
		end

		-- Speed line fan on the left half of the page.
		for i = 0, 3 do
			local lineFrame = box(face, "SpeedLine", ink, 0.55)
			lineFrame.Position = UDim2.fromScale(0.3 + i * 0.028, 0.2 + i * 0.05)
			lineFrame.Size = UDim2.fromScale(0.14, 0.008)
			lineFrame.Rotation = -18
		end

		-- Series stamp.
		local stamp = label(face, TEXT.Panel.Stamp, Theme.Font.Mono, 18, ink)
		stamp.Name = "Stamp"
		stamp.Position = UDim2.fromScale(0.07, 0.09)
		stamp.Size = UDim2.fromScale(0.3, 0.05)
		stamp.TextXAlignment = Enum.TextXAlignment.Left

		-- Caption box: ink block, paper caption, one gold rule and the vote box.
		local captionBox = box(face, "CaptionBox", ink, 0)
		captionBox.Position = UDim2.fromScale(0.58, 0.74)
		captionBox.Size = UDim2.fromScale(0.36, 0.1)
		local caption = label(captionBox, TEXT.Panel.Caption, Theme.Font.Mono, 16, PAPER)
		caption.Name = "Caption"
		caption.Position = UDim2.fromScale(0.05, 0)
		caption.Size = UDim2.fromScale(0.9, 1)
		caption.TextXAlignment = Enum.TextXAlignment.Left
		caption.TextScaled = true
		local goldRule = box(face, "GoldRule", GOLD, 0)
		goldRule.Position = UDim2.fromScale(0.58, 0.852)
		goldRule.Size = UDim2.fromScale(0.36, 0.005)
		local vote = label(face, TEXT.Panel.Vote, Theme.Font.Mono, 14, ink)
		vote.Name = "VoteBox"
		vote.Position = UDim2.fromScale(0.58, 0.67)
		vote.Size = UDim2.fromScale(0.3, 0.05)
		vote.TextXAlignment = Enum.TextXAlignment.Left
	end

	local function makeHalf(name: string, isLeft: boolean): Frame
		local half = box(paperRoot, name, PAPER, 0)
		half.AnchorPoint = Vector2.new(if isLeft then 1 else 0, 0.5)
		half.Position = UDim2.fromScale(0.5, 0.5)
		half.Size = UDim2.fromScale(0.5, 1)
		half.ClipsDescendants = true
		half.ZIndex = 1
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
	ui.paperLeft = makeHalf("PaperLeft", true)
	ui.paperRight = makeHalf("PaperRight", false)

	local paperGlow = box(paperRoot, "PaperGlow", GOLD, 1)
	paperGlow.AnchorPoint = Vector2.new(0.5, 0.5)
	paperGlow.Position = UDim2.fromScale(0.5, 0.5)
	paperGlow.Size = UDim2.fromScale(0.22, 0.03)
	paperGlow.ZIndex = 2
	ui.paperGlow = paperGlow

	local paperSeam = box(paperRoot, "PaperSeam", Color3.fromRGB(255, 230, 170), 1)
	paperSeam.AnchorPoint = Vector2.new(0.5, 0.5)
	paperSeam.Position = UDim2.fromScale(0.5, 0.5)
	paperSeam.Size = UDim2.fromScale(0.008, 0)
	paperSeam.ZIndex = 3
	ui.paperSeam = paperSeam
end

local Methods: any = {}
function Methods:_skyLine(index: number): ()
	local item = self.skyLines[index]
	if not item then
		return
	end
	local rest = UDim2.fromScale(0, 0.02 + (index - 1) * 0.24)
	item.Position = rest + UDim2.fromScale(0, 0.025)
	tween(item, 0.9, { TextTransparency = 0, Position = rest }, Enum.EasingStyle.Sine)
end

-- Open the gold panes from the centre seam.
function Methods:_openWindow(): ()
	self.windowRoot.Visible = true
	self.windowRoot.GroupTransparency = 0
	tween(self.leftPane, 0.95, { Size = UDim2.fromScale(0.5, 1) }, Enum.EasingStyle.Back)
	tween(self.rightPane, 0.95, { Size = UDim2.fromScale(0.5, 1) }, Enum.EasingStyle.Back)
	tween(self.glow, 0.8, { BackgroundTransparency = 0.72 }, Enum.EasingStyle.Sine)
	tween(self.glow, 1.6, { Size = UDim2.fromScale(1.02, 1.06) }, Enum.EasingStyle.Sine)
end

function Methods:_type(text: string, duration: number, audio: any?, newLine: boolean?): ()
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

function Glass.openWindow(ui: any): ()
	Methods._openWindow(ui)
end

function Glass.skyLine(ui: any, index: number): ()
	Methods._skyLine(ui, index)
end

function Glass.type(ui: any, text: string, duration: number, audio: any?, newLine: boolean?): ()
	Methods._type(ui, text, duration, audio, newLine)
end

return Glass
