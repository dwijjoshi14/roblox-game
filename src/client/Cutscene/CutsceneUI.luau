--!strict
--[[
	CutsceneUI.luau
	Every 2D layer of the opening cutscene, in its own ScreenGui "CutsceneGui".
	It sits beside the scaffold's GameUI and never edits it.

	This module owns the screen, the black fade, the letterbox bars, the gold
	beat overlay, the per shot state and the cue dispatch. The wordmark lives
	in CutsceneUITitle, the manhwa panels and the foreground layer live in
	CutsceneUIStage, and the gold window, page and sky lines live in
	CutsceneUIGlass. Shared colours and motion-aware tweens are in
	CutsceneUIUtil.

	Reduce Motion: no sliding panels or drifting foreground, instant panel
	changes, no title glint. Text, timing and cues stay the same.
	No skip button exists anywhere. The cutscene runs to the end.
--]]

local Players = game:GetService("Players")

local U = require(script.Parent:WaitForChild("CutsceneUIUtil"))
local Title = require(script.Parent:WaitForChild("CutsceneUITitle"))
local Stage = require(script.Parent:WaitForChild("CutsceneUIStage"))
local Glass = require(script.Parent:WaitForChild("CutsceneUIGlass"))

local UIKit = U.UIKit
local TEXT = U.TEXT
local TUNING = U.TUNING
local GOLD = U.GOLD
local box = U.box
local tween = U.tween

-- Foreground layer per shot: drifting pages outdoors, motes inside the car.
local FG_MODE: { [string]: string } = {
	City = "pages",
	Arrival = "pages",
	StreetsOut = "pages",
	Giant = "pages",
	WatcherRows = "pages",
	WindowOpens = "pages",
	WindowIn = "motes",
	Hero = "motes",
	Tunnel = "motes",
	HarbourDark = "motes",
	StopPA = "motes",
	Toll = "motes",
	Release = "motes",
}

local UI = {}
UI.__index = UI

function UI.new()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local self: any = setmetatable({
		gui = nil :: any,
		backdrop = nil :: any,
		barTop = nil :: any,
		barBottom = nil :: any,
		title = nil :: any,
		titleSky = nil :: any,
		titleSkyNodes = {} :: { Frame },
		titleSkyLines = {} :: { { frame: Frame, a: number, b: number, gold: boolean } },
		wordmark = nil :: any,
		wordmarkLayout = nil :: any,
		titleLetters = {} :: { TextLabel },
		titleRule = nil :: any,
		titleGlint = nil :: any,
		titleRuleWidth = 240,
		tagline = nil :: any,
		fgLayer = nil :: any,
		fgPages = {} :: { any },
		fgMotes = {} :: { any },
		fgMode = "",
		slidePanel = nil :: any,
		slideToken = 0,
		insetPanel = nil :: any,
		insetScale = nil :: any,
		insetToken = 0,
		stripPanel = nil :: any,
		stripFrame = nil :: any,
		leftMask = nil :: any,
		rightMask = nil :: any,
		stripCaption = nil :: any,
		stripToken = 0,
		paperToken = 0,
		beatBlack = nil :: any,
		beatFlash = nil :: any,
		beatLine = nil :: any,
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
		skyRoot = nil :: any,
		skyLines = {} :: { TextLabel },
		paperRoot = nil :: any,
		paperLeft = nil :: any,
		paperRight = nil :: any,
		paperGlow = nil :: any,
		paperSeam = nil :: any,
		typeToken = 0,
		width = 1,
		height = 1,
		sizeConnection = nil :: any,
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
	local backdrop = box(gui, "BlackFade", Color3.fromRGB(0, 0, 0), 0)
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.ZIndex = 1
	self.backdrop = backdrop

	Title.build(gui, self)
	Stage.build(gui, self)
	Glass.buildWindow(gui, self)
	Glass.buildSkyAndPA(gui, self)
	Glass.buildPaper(gui, self)

	-- ------------------------------------------------------------ hard gold beat overlay

	local beatBlack = box(gui, "GoldBeatBlack", Color3.fromRGB(0, 0, 0), 1)
	beatBlack.Size = UDim2.fromScale(1, 1)
	beatBlack.Visible = false
	beatBlack.ZIndex = 30
	self.beatBlack = beatBlack

	local beatFlash = box(gui, "GoldBeatFlash", GOLD, 1)
	beatFlash.Size = UDim2.fromScale(1, 1)
	beatFlash.Visible = false
	beatFlash.ZIndex = 31
	self.beatFlash = beatFlash

	local beatLine = box(gui, "GoldBeatLine", Color3.fromRGB(255, 246, 220), 0)
	beatLine.AnchorPoint = Vector2.new(0.5, 0.5)
	beatLine.Position = UDim2.fromScale(0.5, 0.5)
	beatLine.Size = UDim2.fromScale(0.004, 0.92)
	beatLine.Visible = false
	beatLine.ZIndex = 32
	self.beatLine = beatLine

	-- ------------------------------------------------------------ responsive layout

	local function applyLayout()
		local size = gui.AbsoluteSize
		local w = math.max(1, size.X)
		local h = math.max(1, size.Y)
		self.width = w
		self.height = h
		Title.layout(self, w, h)
		Stage.layout(self, w, h)
		self:_placeFg(0)
	end

	applyLayout()
	self.sizeConnection = gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(applyLayout)

	return self
end

-- ---------------------------------------------------------------- forwarders

function UI:_placeFg(time: number): ()
	Stage.placeFg(self, time)
end

function UI:_titleShow(): ()
	Title.show(self)
end

function UI:_titleHide(): ()
	Title.hide(self)
end

function UI:_slidePanelIn(): ()
	Stage.slideIn(self)
end

function UI:_slidePanelOut(): ()
	Stage.slideOut(self)
end

function UI:_insetIn(): ()
	Stage.insetIn(self)
end

function UI:_insetOut(): ()
	Stage.insetOut(self)
end

function UI:_stripOpen(): ()
	Stage.stripOpen(self)
end

function UI:_stripClose(): ()
	Stage.stripClose(self)
end

function UI:_goldBeat(): ()
	Stage.goldBeat(self)
end

function UI:_goldBeatOff(): ()
	Stage.goldBeatOff(self)
end

function UI:_skyLine(index: number): ()
	Glass.skyLine(self, index)
end

function UI:_openWindow(): ()
	Glass.openWindow(self)
end

function UI:_type(text: string, duration: number, audio: any?, newLine: boolean?): ()
	Glass.type(self, text, duration, audio, newLine)
end

-- Called every frame by CutsceneService.
function UI:update(_dt: number, time: number, _shotId: string, _shotT: number): ()
	if not self.gui then
		return
	end
	local motion = UIKit.motionEnabled()
	Title.update(self, time, motion)
	Stage.update(self, time, motion)
end

function UI:onShot(id: string): ()
	-- Clear every transient panel layer on each cut.
	self.slideToken += 1
	self.insetToken += 1
	self.stripToken += 1
	self.paperToken += 1
	self.slidePanel.Visible = false
	self.insetPanel.Visible = false
	self.stripPanel.Visible = false
	self.paperRoot.Visible = false
	self.paperRoot.Position = UDim2.fromScale(1.08, 0)
	self.beatBlack.Visible = false
	self.beatFlash.Visible = false
	self.beatLine.Visible = false

	self.fgMode = FG_MODE[id] or ""
	self.fgLayer.Visible = self.fgMode ~= ""
	for _, item in self.fgPages do
		item.frame.Visible = self.fgMode == "pages"
	end
	for _, item in self.fgMotes do
		item.frame.Visible = self.fgMode == "motes"
	end
	self:_placeFg(0)

	if id == "WindowOpens" then
		-- The gold window and its paper page start closed for the beat.
		self.windowRoot.Visible = false
		self.windowRoot.GroupTransparency = 1
		self.leftPane.Size = UDim2.fromScale(0.005, 1)
		self.rightPane.Size = UDim2.fromScale(0.005, 1)
		self.glow.Size = UDim2.fromScale(1.06, 1.12)
		self.glow.BackgroundTransparency = 0.86
		self.seam.Size = UDim2.fromScale(0.006, 0)
		self.content.GroupTransparency = 1
		self.content.Position = UDim2.fromOffset(0, 0)
	end
	if id ~= "Toll" and id ~= "Release" then
		self.windowRoot.Position = UDim2.fromScale(0.5, 0.46)
		self.windowScale.Scale = 1
	end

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
	end
end

function UI:onCue(id: string, audio: any?): ()
	if id == "LetterboxIn" then
		local bar = TUNING.LetterboxFraction
		tween(self.barTop, 0.9, { Position = UDim2.fromScale(0, 0) }, Enum.EasingStyle.Cubic)
		tween(self.barBottom, 0.9, { Position = UDim2.fromScale(0, 1 - bar) }, Enum.EasingStyle.Cubic)
	elseif id == "TitleShow" then
		self:_titleShow()
	elseif id == "TitleHide" then
		self:_titleHide()
	elseif id == "ChapterIn" then
		self:_slidePanelIn()
	elseif id == "ChapterOut" then
		self:_slidePanelOut()
	elseif id == "InsetIn" then
		self:_insetIn()
	elseif id == "InsetOut" then
		self:_insetOut()
	elseif id == "StripIn" then
		self:_stripOpen()
	elseif id == "StripOut" then
		self:_stripClose()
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
		self.paperToken += 1
		root.Visible = true
		root.GroupTransparency = 0
		self.paperLeft.Position = UDim2.fromScale(0.5, 0.5)
		self.paperRight.Position = UDim2.fromScale(0.5, 0.5)
		self.paperLeft.Rotation = 0
		self.paperRight.Rotation = 0
		self.paperSeam.Size = UDim2.fromScale(0.008, 0)
		self.paperSeam.BackgroundTransparency = 1
		self.paperGlow.BackgroundTransparency = 1
		if UIKit.motionEnabled() then
			root.Position = UDim2.fromScale(1.08, 0)
			tween(root, 0.5, { Position = UDim2.fromScale(0, 0) }, Enum.EasingStyle.Quart)
		else
			root.Position = UDim2.fromScale(0, 0)
		end
	elseif id == "PanelHold" then
		self.holdAt = os.clock()
	elseif id == "PanelSeam" then
		-- The hard gold beat: black snap, gold flash, seam lights at the centre.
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
		self:_goldBeat()
	elseif id == "PanelTear" then
		-- The page tears along the seam and falls away; the open gold window
		-- is already behind it.
		self.paperToken += 1
		local mine = self.paperToken
		if UIKit.motionEnabled() then
			tween(
				self.paperLeft,
				0.5,
				{ Position = UDim2.fromScale(-0.02, 0.5), Rotation = -7 },
				Enum.EasingStyle.Cubic
			)
			tween(self.paperRight, 0.5, { Position = UDim2.fromScale(1.02, 0.5), Rotation = 7 }, Enum.EasingStyle.Cubic)
			tween(self.paperGlow, 0.4, { BackgroundTransparency = 1 }, Enum.EasingStyle.Sine)
			tween(
				self.paperSeam,
				0.5,
				{ Size = UDim2.fromScale(0.008, 0), BackgroundTransparency = 1 },
				Enum.EasingStyle.Quad
			)
			task.delay(0.55, function()
				if self.paperToken == mine and self.paperRoot then
					self.paperRoot.Visible = false
				end
			end)
		else
			self.paperRoot.Visible = false
		end
	elseif id == "WindowHeader" then
		self.content.GroupTransparency = 0
		if UIKit.motionEnabled() then
			self.content.Position = UDim2.fromOffset(0, 8)
			tween(self.content, 0.5, { Position = UDim2.fromOffset(0, 0) }, Enum.EasingStyle.Cubic)
		else
			self.content.Position = UDim2.fromOffset(0, 0)
		end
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

function UI:destroy(): ()
	if self.sizeConnection then
		self.sizeConnection:Disconnect()
		self.sizeConnection = nil
	end
	if self.gui then
		self.gui:Destroy()
		self.gui = nil
	end
end

return {
	new = UI.new,
}
