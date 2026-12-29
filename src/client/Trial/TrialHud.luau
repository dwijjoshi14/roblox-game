--!strict
--[[
	TrialHud.luau (client)
	Draws Trial One: the cold blue glass top bar, the scenario window with its
	gold rule in the same bracket-box style as the loading screen, the toast line,
	the touch controls (BATON, FLARE, BANDAGE, KIOSK, READ WINDOW) and the
	result and Patron Call card.

	Reads nothing but the snapshot the server sends. Every button only asks:
	TrialController sends the action to the server, the server decides.
--]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Ease = require(Shared:WaitForChild("Ease"))
local Net = require(Shared:WaitForChild("Net"))
local Palette = require(Shared:WaitForChild("Palette"))
local Theme = require(Shared:WaitForChild("Theme"))
local TrialData = require(Shared:WaitForChild("TrialData"))
local TrialLayout = require(Shared:WaitForChild("TrialLayout"))
local TrialLogic = require(Shared:WaitForChild("TrialLogic"))
local TextData = require(Shared:WaitForChild("TextData"))
local def: any = TrialData.TrialOne
local Hud: any = TextData.Trial.Hud

local SoundHooks = require(script.Parent.Parent:WaitForChild("Audio"):WaitForChild("SoundHooks"))

export type Rect = TrialLayout.Rect

type Button = {
	button: TextButton,
	label: TextLabel?,
}

export type View = {
	show: (self: View) -> (),
	hide: (self: View) -> (),
	apply: (self: View, snapshot: Net.TrialSnapshot) -> (),
	say: (self: View, line: string) -> (),
	togglePanel: (self: View) -> (),
	toggleKiosk: (self: View) -> (),
	toggleInventory: (self: View) -> (),
	destroy: (self: View) -> (),
}

export type TouchCallbacks = {
	move: (Vector2) -> (),
	look: (Vector2) -> (),
}

local TrialHud = {}

local GLASS = Color3.fromRGB(10, 22, 36)
local GLASS_DARK = Color3.fromRGB(7, 14, 24)
local STROKE = Color3.fromRGB(79, 195, 247)
local SOFT = Color3.fromRGB(150, 180, 200)
local GOLD = Palette.StarGold
local CYAN = Palette.CyanHolo
local ERROR_RED = Color3.fromRGB(255, 120, 110)
-- Extra pixels around the thumb ring that still count as a thumbstick press.
local MOVE_PAD_SLOP = 28

local function setRect(guiObject: GuiObject, r: Rect)
	guiObject.Position = UDim2.fromOffset(r.x, r.y)
	guiObject.Size = UDim2.fromOffset(r.w, r.h)
end

local function glassFrame(parent: Instance, name: string, strokeColor: Color3?): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundColor3 = GLASS
	frame.BackgroundTransparency = 0.16
	frame.BorderSizePixel = 0
	frame.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 4)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Color = strokeColor or STROKE
	stroke.Transparency = 0.5
	stroke.Thickness = 1
	stroke.Parent = frame
	return frame
end

local function makeLabel(
	parent: Instance,
	name: string,
	text: string,
	font: Font,
	size: number,
	color: Color3
): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Text = text
	label.FontFace = font
	label.TextSize = size
	label.TextColor3 = color
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.Parent = parent
	return label
end

local function makeButton(
	parent: Instance,
	name: string,
	text: string,
	accent: Color3,
	onClick: () -> (),
	height: number?,
	sound: string?
): TextButton
	local button = Instance.new("TextButton")
	button.Name = name
	button.AutoButtonColor = false
	button.BackgroundColor3 = Color3.fromRGB(12, 28, 46)
	button.BackgroundTransparency = 0.12
	button.BorderSizePixel = 0
	button.Text = text
	button.TextColor3 = accent
	button.FontFace = Theme.Font.Holo
	button.TextSize = 12
	button.TextWrapped = true
	button.TextYAlignment = Enum.TextYAlignment.Center
	button.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 4)
	corner.Parent = button
	local stroke = Instance.new("UIStroke")
	stroke.Color = accent
	stroke.Transparency = 0.45
	stroke.Thickness = 1
	stroke.Parent = button
	if height then
		button.Size = UDim2.new(1, 0, 0, height)
	end
	button.Activated:Connect(function()
		SoundHooks.play(sound or TrialData.Sounds.Click, 0.5)
		onClick()
	end)
	return button
end

-- Four cyan corner brackets: the cold glass bracket box from the loading screen.
local function addBrackets(frame: Frame, size: number?): { Frame }
	local length = 9
	local thickness = 2
	local corners: { Frame } = {}
	local spots = {
		{ Vector2.new(0, 0), Vector2.new(0, 0) },
		{ Vector2.new(1, 0), Vector2.new(1, 0) },
		{ Vector2.new(0, 1), Vector2.new(0, 1) },
		{ Vector2.new(1, 1), Vector2.new(1, 1) },
	}
	for _, spot in spots do
		local anchor = spot[1]
		local pos = spot[2]
		local h = Instance.new("Frame")
		h.Name = "BracketH"
		h.BackgroundColor3 = STROKE
		h.BorderSizePixel = 0
		h.AnchorPoint = anchor
		h.Position = UDim2.new(pos.X, if pos.X == 0 then -1 else 1, pos.Y, if pos.Y == 0 then -1 else 1)
		h.Size = UDim2.fromOffset(length, thickness)
		h.Parent = frame
		table.insert(corners, h)
		local v = Instance.new("Frame")
		v.Name = "BracketV"
		v.BackgroundColor3 = STROKE
		v.BorderSizePixel = 0
		v.AnchorPoint = anchor
		v.Position = UDim2.new(pos.X, if pos.X == 0 then -1 else 1, pos.Y, if pos.Y == 0 then -1 else 1)
		v.Size = UDim2.fromOffset(thickness, length)
		v.Parent = frame
		table.insert(corners, v)
	end
	if size then
		for _, c in corners do
			c.Visible = size > 0
		end
	end
	return corners
end

local function fill(template: string, values: { [string]: string | number }): string
	return (
		string.gsub(template, "{(%w+)}", function(key: string): string
			local value = values[key]
			return if value ~= nil then tostring(value) else "{" .. key .. "}"
		end)
	)
end

local function pageText(d: any, pageIndex: number): string
	local page = d.Window.Pages[pageIndex]
	if page == nil then
		return ""
	end
	local lines: { string } = {}
	for _, row in page.rows do
		table.insert(lines, `{row.label}  {row.value}`)
	end
	return table.concat(lines, "\n")
end

local function pageLabel(d: any, pageIndex: number): string
	local page = d.Window.Pages[pageIndex]
	return if page then page.label else ""
end

-- The longest page of the scenario card, so the card is tall enough for every page.
local function longestPageText(d: any): string
	local longest = ""
	for index = 1, #d.Window.Pages do
		local text = pageText(d, index)
		if #text > #longest then
			longest = text
		end
	end
	return longest
end

function TrialHud.new(onAction: (string, string?) -> (), touchCallbacks: TouchCallbacks?): View
	local localPlayer = Players.LocalPlayer
	local playerGui = localPlayer:WaitForChild("PlayerGui")

	local gui = Instance.new("ScreenGui")
	gui.Name = "TrialGui"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.IgnoreGuiInset = false
	-- Hidden until the server starts the trial, so the cutscene and menu stay clean.
	gui.Enabled = false
	gui.Parent = playerGui

	local root = Instance.new("Frame")
	root.Name = "Safe"
	root.BackgroundTransparency = 1
	root.BorderSizePixel = 0
	root.Size = UDim2.fromScale(1, 1)
	root.Parent = gui

	local snapshot: Net.TrialSnapshot = {
		active = false,
		trialId = "trial-one",
		phase = "Idle",
		paused = false,
		canPause = false,
		secondsLeft = TrialData.Clock.Seconds,
		endsAt = 0,
		health = TrialData.Health.Max,
		maxHealth = TrialData.Health.Max,
		wave = 0,
		waveCount = #TrialData.Waves,
		marks = 0,
		flares = 0,
		siltAlive = 0,
		bandage = 0,
		ironBaton = false,
		signalFlare = false,
		foundBandages = 0,
		hasHook = false,
		spots = {},
		reward = 0,
		canBuyBandage = false,
		canBuyBaton = false,
		canBuySignalFlare = false,
		patronChosen = "",
		patronDone = false,
		eventId = 0,
		event = "",
		line = "",
	}
	local lastEventId = 0
	local panelOpen = true
	local page = 1
	local kioskOpen = false
	local toastLine = ""
	local toastUntil = 0
	local modalSignature = ""
	local relayout: () -> ()
	local refresh: () -> ()

	-- Touch controls are built only when touch-only input is active. Desktop keeps
	-- the same tree, sizes and callbacks as before, with no move pad or pause button.
	local touchMode = TrialLayout.isTouch(UserInputService.TouchEnabled, UserInputService.KeyboardEnabled)
	local touchLayer: CanvasGroup? = nil
	local touchParent: Instance = root
	local movePad: Frame? = nil
	local moveKnob: Frame? = nil
	local pauseButton: TextButton? = nil
	local controlsBlocked = false
	local invOpen = false
	local phaseNow = "Active"
	local sessionShown = false
	local connections: { RBXScriptConnection } = {}
	local moveTouchId: InputObject? = nil
	local lookTouchId: InputObject? = nil
	local lookLast = Vector2.zero
	local movePadRect: Rect? = nil
	local moveKnobRect: Rect? = nil
	local resetTouchInput: () -> () = function() end
	local setKnobLocal: (number, number) -> () = function(_x: number, _y: number) end
	local togglePause: () -> () = function() end
	if touchMode then
		local layer = Instance.new("CanvasGroup")
		layer.Name = "TouchLayer"
		layer.BackgroundTransparency = 1
		layer.Size = UDim2.fromScale(1, 1)
		layer.ZIndex = 4
		layer.Parent = root
		touchLayer = layer
		touchParent = layer

		-- Left thumb: visible resting ring and a knob that follows the push.
		local pad = Instance.new("Frame")
		pad.Name = "MovePad"
		pad.BackgroundColor3 = GLASS_DARK
		pad.BackgroundTransparency = 0.35
		pad.BorderSizePixel = 0
		pad.ZIndex = 4
		pad.Parent = touchParent
		local padCorner = Instance.new("UICorner")
		padCorner.CornerRadius = UDim.new(1, 0)
		padCorner.Parent = pad
		local padStroke = Instance.new("UIStroke")
		padStroke.Color = STROKE
		padStroke.Transparency = 0.35
		padStroke.Thickness = 1.5
		padStroke.Parent = pad
		movePad = pad

		local knob = Instance.new("Frame")
		knob.Name = "MoveKnob"
		knob.BackgroundColor3 = STROKE
		knob.BackgroundTransparency = 0.25
		knob.BorderSizePixel = 0
		knob.ZIndex = 5
		knob.Parent = pad
		local knobCorner = Instance.new("UICorner")
		knobCorner.CornerRadius = UDim.new(1, 0)
		knobCorner.Parent = knob
		moveKnob = knob

		-- The knob is a child of the pad, so its position is pad-local pixels.
		-- Clamp it inside the pad whatever the pad size, so it can never sit
		-- off screen or leave the ring.
		setKnobLocal = function(x: number, y: number)
			local padRect = movePadRect
			local knobRect = moveKnobRect
			if padRect == nil or knobRect == nil or movePad == nil or moveKnob == nil then
				return
			end
			local kx = math.clamp(x, 0, math.max(0, padRect.w - knobRect.w))
			local ky = math.clamp(y, 0, math.max(0, padRect.h - knobRect.h))
			moveKnob.Position = UDim2.fromOffset(math.floor(kx + 0.5), math.floor(ky + 0.5))
		end

		local pause = makeButton(touchParent, "PauseButton", Hud.Pause, Palette.Paper, function()
			togglePause()
		end)
		pause.ZIndex = 4
		pause.TextSize = 15
		pauseButton = pause
	end

	-- ------------------------------------------------------------ top bar
	local bar = glassFrame(root, "TopBar")
	bar.ZIndex = 2

	local timerLabel = makeLabel(bar, "Timer", TrialData.Window.Clock, Theme.Font.Mono, 17, CYAN)
	timerLabel.TextXAlignment = Enum.TextXAlignment.Center
	timerLabel.ZIndex = 3

	local healthBox = Instance.new("Frame")
	healthBox.Name = "Health"
	healthBox.BackgroundColor3 = GLASS_DARK
	healthBox.BackgroundTransparency = 0.1
	healthBox.BorderSizePixel = 0
	healthBox.Parent = bar
	local healthStroke = Instance.new("UIStroke")
	healthStroke.Color = STROKE
	healthStroke.Transparency = 0.6
	healthStroke.Parent = healthBox
	local healthFill = Instance.new("Frame")
	healthFill.Name = "Fill"
	healthFill.BackgroundColor3 = Palette.Good
	healthFill.BorderSizePixel = 0
	healthFill.Position = UDim2.fromOffset(2, 2)
	healthFill.Size = UDim2.new(1, -4, 1, -4)
	healthFill.Parent = healthBox
	local healthLabel =
		makeLabel(healthBox, "Text", fill(Hud.Hp, { value = TrialData.Health.Max }), Theme.Font.Mono, 12, Palette.Paper)
	healthLabel.Size = UDim2.fromScale(1, 1)
	healthLabel.TextXAlignment = Enum.TextXAlignment.Center
	healthLabel.ZIndex = 3

	local waveLabel =
		makeLabel(bar, "Wave", fill(Hud.Wave, { wave = 0, total = #TrialData.Waves }), Theme.Font.Holo, 10, GOLD)
	waveLabel.TextXAlignment = Enum.TextXAlignment.Center
	local marksLabel = makeLabel(bar, "Marks", fill(Hud.Marks, { marks = 0 }), Theme.Font.Mono, 11, GOLD)
	marksLabel.TextXAlignment = Enum.TextXAlignment.Center
	local flaresLabel =
		makeLabel(bar, "Flares", fill(Hud.Flares, { flares = TrialData.Flare.Count }), Theme.Font.Mono, 11, CYAN)
	flaresLabel.TextXAlignment = Enum.TextXAlignment.Center

	-- ------------------------------------------------------------ toast strip
	local toast = makeLabel(root, "Toast", "", Theme.Font.Mono, 11, Palette.Paper)
	toast.TextWrapped = true
	toast.TextYAlignment = Enum.TextYAlignment.Center
	toast.BackgroundColor3 = GLASS_DARK
	toast.BackgroundTransparency = 0.3
	toast.TextTruncate = Enum.TextTruncate.None
	toast.Visible = false
	toast.ZIndex = 2

	-- ------------------------------------------------------------ scenario window
	local panel = glassFrame(root, "ScenarioPanel", GOLD)
	panel.ZIndex = 2
	addBrackets(panel)
	local panelTitle = makeLabel(panel, "Title", def.Window.Title, Theme.Font.Holo, 10, GOLD)
	panelTitle.Position = UDim2.fromOffset(8, 5)
	panelTitle.Size = UDim2.new(1, -58, 0, 14)
	panelTitle.ZIndex = 3
	local panelPage = makeLabel(panel, "Page", pageLabel(def, 1), Theme.Font.Mono, 9, CYAN)
	panelPage.Position = UDim2.new(1, -52, 0, 5)
	panelPage.Size = UDim2.fromOffset(46, 14)
	panelPage.TextXAlignment = Enum.TextXAlignment.Right
	panelPage.ZIndex = 3
	local goldRule = Instance.new("Frame")
	goldRule.Name = "GoldRule"
	goldRule.BackgroundColor3 = GOLD
	goldRule.BorderSizePixel = 0
	goldRule.Position = UDim2.fromOffset(8, 21)
	goldRule.Size = UDim2.new(1, -16, 0, 1)
	goldRule.ZIndex = 3
	goldRule.Parent = panel
	local panelBody = makeLabel(panel, "Body", pageText(def, 1), Theme.Font.Mono, 10, Palette.Paper)
	panelBody.Position = UDim2.fromOffset(8, 25)
	panelBody.Size = UDim2.new(1, -16, 1, -30)
	panelBody.TextWrapped = true
	panelBody.TextYAlignment = Enum.TextYAlignment.Top
	panelBody.TextTruncate = Enum.TextTruncate.None
	panelBody.LineHeight = 1.05
	panelBody.ZIndex = 3
	local panelTap = Instance.new("TextButton")
	panelTap.Name = "PageTap"
	panelTap.Text = ""
	panelTap.BackgroundTransparency = 1
	panelTap.Size = UDim2.fromScale(1, 1)
	panelTap.ZIndex = 2
	panelTap.Parent = panel
	panelTap.Activated:Connect(function()
		if not panelOpen then
			return
		end
		page = if page >= #def.Window.Pages then 1 else page + 1
		panelBody.Text = pageText(def, page)
		panelPage.Text = pageLabel(def, page)
		SoundHooks.play(TrialData.Sounds.PageTurn, 0.6)
	end)

	local readBtn = makeButton(touchParent, "ReadButton", Hud.ReadWindow, CYAN, function()
		if controlsBlocked then
			return
		end
		if panelOpen then
			SoundHooks.play(TrialData.Sounds.WindowClose, 0.5)
		else
			SoundHooks.play(TrialData.Sounds.WindowOpen, 0.5)
		end
		panelOpen = not panelOpen
		relayout()
	end)
	readBtn.ZIndex = 3

	-- ------------------------------------------------------------ action buttons
	local strikeBtn = makeButton(touchParent, "StrikeButton", Hud.Baton, Palette.Paper, function()
		if controlsBlocked then
			return
		end
		onAction("Swing", nil)
	end)
	local flareBtn = makeButton(
		touchParent,
		"FlareButton",
		fill(Hud.Flares, { flares = TrialData.Flare.Count }),
		CYAN,
		function()
			if controlsBlocked then
				return
			end
			onAction("Flare", nil)
		end
	)
	local bandageBtn = makeButton(
		touchParent,
		"BandageButton",
		fill(Hud.Bandage, { bandage = 0 }),
		Palette.Good,
		function()
			if controlsBlocked then
				return
			end
			onAction("Bandage", nil)
		end
	)
	local kioskBtn = makeButton(touchParent, "KioskButton", Hud.Kiosk, GOLD, function()
		if controlsBlocked then
			return
		end
		kioskOpen = not kioskOpen
		modalSignature = ""
		refresh()
	end)
	-- Search one spot in the carriage: the server picks the nearest one in reach.
	local searchBtn = makeButton(touchParent, "SearchButton", Hud.Search or "", CYAN, function()
		if controlsBlocked then
			return
		end
		onAction("Search", nil)
	end)
	for _, b in { strikeBtn, flareBtn, bandageBtn, kioskBtn, searchBtn, readBtn } do
		b.ZIndex = 4
	end
	readBtn.TextSize = 11
	flareBtn.TextSize = 12
	bandageBtn.TextSize = 10
	kioskBtn.TextSize = 12
	searchBtn.TextSize = 11

	-- ------------------------------------------------------------ pack (inventory)
	-- One clean panel lists what the Bearer carries this run: counts from the
	-- server snapshot only. USE spends the bandage when hurt, else a flare.
	local invPanel = glassFrame(root, "InventoryPanel", CYAN)
	invPanel.ZIndex = 6
	invPanel.Visible = false
	invPanel.BackgroundTransparency = 0.03
	addBrackets(invPanel)
	local invTitle = makeLabel(invPanel, "Title", Hud.InventoryTitle, Theme.Font.Holo, 10, CYAN)
	invTitle.Position = UDim2.fromOffset(8, 5)
	invTitle.Size = UDim2.new(1, -16, 0, 14)
	invTitle.ZIndex = 7
	local invRule = Instance.new("Frame")
	invRule.Name = "Rule"
	invRule.BackgroundColor3 = GOLD
	invRule.BorderSizePixel = 0
	invRule.Position = UDim2.fromOffset(8, 21)
	invRule.Size = UDim2.new(1, -16, 0, 1)
	invRule.ZIndex = 7
	invRule.Parent = invPanel
	local invBody = makeLabel(invPanel, "Body", "", Theme.Font.Mono, 10, Palette.Paper)
	invBody.Position = UDim2.fromOffset(8, 26)
	invBody.Size = UDim2.new(1, -16, 1, -56)
	invBody.TextWrapped = true
	invBody.TextYAlignment = Enum.TextYAlignment.Top
	invBody.TextTruncate = Enum.TextTruncate.None
	invBody.LineHeight = 1.1
	invBody.ZIndex = 7
	local invUse = makeButton(invPanel, "InventoryUse", Hud.InventoryUse, Palette.Good, function()
		if controlsBlocked or not invOpen then
			return
		end
		local bandages = snapshot.bandage + (snapshot.foundBandages or 0)
		if bandages > 0 and snapshot.health < snapshot.maxHealth then
			onAction("Bandage", nil)
		elseif snapshot.flares > 0 then
			onAction("Flare", nil)
		end
	end)
	invUse.ZIndex = 8
	invUse.TextSize = 11
	-- Desktop key hints along the bottom edge; touch gets its own buttons.
	local hintLabel = makeLabel(root, "KeyHints", Hud.KeyHints, Theme.Font.Mono, 10, SOFT)
	hintLabel.TextXAlignment = Enum.TextXAlignment.Left
	hintLabel.TextTruncate = Enum.TextTruncate.None
	hintLabel.Visible = false
	hintLabel.ZIndex = 3
	-- Touch pack button (the PACK line on the right edge above the thumb zone).
	local packBtn = makeButton(touchParent, "PackButton", Hud.Pack, CYAN, function()
		if controlsBlocked then
			return
		end
		invOpen = not invOpen
		SoundHooks.play(TrialData.Sounds.Click, 0.5)
		refresh()
	end)
	packBtn.ZIndex = 4
	packBtn.TextSize = 12
	packBtn.Visible = false

	-- ------------------------------------------------------------ scene dim + modal card (result, Patron Call, kiosk)
	-- Scene dim: comes up behind the gold window when the Patron is declined.
	local dim = Instance.new("Frame")
	dim.Name = "SceneDim"
	dim.BackgroundColor3 = Color3.fromRGB(4, 8, 14)
	dim.BackgroundTransparency = 1
	dim.BorderSizePixel = 0
	dim.Size = UDim2.fromScale(1, 1)
	dim.Visible = false
	dim.ZIndex = 5
	dim.Parent = root

	local modal = glassFrame(root, "Modal", GOLD)
	modal.ZIndex = 6
	modal.Visible = false
	modal.BackgroundTransparency = 0.03
	addBrackets(modal)
	local modalContent = Instance.new("Frame")
	modalContent.Name = "Content"
	modalContent.BackgroundTransparency = 1
	modalContent.Size = UDim2.fromScale(1, 1)
	modalContent.ZIndex = 7
	modalContent.Parent = modal

	local function clearModal()
		for _, child in modalContent:GetChildren() do
			child:Destroy()
		end
	end

	local modalRect: Rect? = nil
	local declinePlayed = false

	local function resetDeclineVisuals()
		dim.Visible = false
		dim.BackgroundTransparency = 1
		if modalRect then
			setRect(modal, modalRect)
		end
	end

	-- The gold window shrinks toward its centre during the decline beat.
	local function shrinkWindow(instant: boolean)
		local base = modalRect
		if base == nil then
			return
		end
		local w = math.floor(base.w * 0.88)
		local h = math.floor(base.h * 0.88)
		local targetPos = UDim2.fromOffset(base.x + math.floor((base.w - w) / 2), base.y + math.floor((base.h - h) / 2))
		local targetSize = UDim2.fromOffset(w, h)
		if instant then
			modal.Position = targetPos
			modal.Size = targetSize
		else
			Ease.tween(modal, 0.6, { Position = targetPos, Size = targetSize }, "quad", "out")
		end
	end

	local function modalTitle(text: string, color: Color3): TextLabel
		local label = makeLabel(modalContent, "Title", text, Theme.Font.Holo, 15, color)
		label.Position = UDim2.fromOffset(12, 8)
		label.Size = UDim2.new(1, -24, 0, 20)
		label.ZIndex = 8
		local rule = Instance.new("Frame")
		rule.BackgroundColor3 = GOLD
		rule.BorderSizePixel = 0
		rule.Position = UDim2.fromOffset(12, 29)
		rule.Size = UDim2.new(1, -24, 0, 1)
		rule.ZIndex = 8
		rule.Parent = modalContent
		return label
	end

	local function modalText(text: string, y: number, height: number, color: Color3?, size: number?): TextLabel
		local label = makeLabel(modalContent, "Line", text, Theme.Font.Mono, size or 11, color or Palette.Paper)
		label.Position = UDim2.fromOffset(12, y)
		label.Size = UDim2.new(1, -24, 0, height)
		label.TextWrapped = true
		label.TextYAlignment = Enum.TextYAlignment.Top
		label.TextTruncate = Enum.TextTruncate.None
		label.ZIndex = 8
		return label
	end

	local function kioskView()
		modalTitle(Hud.KioskTitle, GOLD)
		modalText(fill(Hud.Marks, { marks = snapshot.marks }), 34, 14, GOLD)
		local scroller = Instance.new("ScrollingFrame")
		scroller.Name = "KioskItems"
		scroller.BackgroundTransparency = 1
		scroller.BorderSizePixel = 0
		scroller.Position = UDim2.fromOffset(12, 50)
		-- Ends above the quiet notice band (card bottom - 72), clear of the Back button.
		scroller.Size = UDim2.new(1, -24, 1, -50 - 72)
		scroller.CanvasSize = UDim2.new(0, 0, 0, 0)
		scroller.AutomaticCanvasSize = Enum.AutomaticSize.Y
		scroller.ScrollBarThickness = 3
		scroller.ScrollBarImageColor3 = CYAN
		scroller.ZIndex = 8
		scroller.Parent = modalContent
		local y = 0
		for _, item in def.KioskList do
			local owned = false
			local canBuy = false
			local action = "BuyBandage"
			if item.id == "bandage" then
				owned = snapshot.bandage >= def.Bandage.Max
				canBuy = snapshot.canBuyBandage
				action = "BuyBandage"
			elseif item.id == "ironBaton" then
				owned = snapshot.ironBaton
				canBuy = snapshot.canBuyBaton
				action = "BuyBaton"
			elseif item.id == "signalFlare" then
				owned = snapshot.signalFlare == true
				canBuy = snapshot.canBuySignalFlare == true
				action = "BuySignal"
			end
			local entry = { item = item, owned = owned, canBuy = canBuy, action = action }
			local row = Instance.new("Frame")
			row.BackgroundColor3 = GLASS_DARK
			row.BackgroundTransparency = 0.25
			row.BorderSizePixel = 0
			row.Position = UDim2.fromOffset(0, y)
			row.Size = UDim2.new(1, -4, 0, 54)
			row.ZIndex = 8
			row.Parent = scroller
			local name = makeLabel(
				row,
				"Name",
				fill(Hud.KioskRow, { name = entry.item.name, price = entry.item.price }),
				Theme.Font.Holo,
				11,
				if entry.owned then SOFT else GOLD
			)
			name.Position = UDim2.fromOffset(6, 4)
			name.Size = UDim2.new(1, -76, 0, 16)
			name.ZIndex = 9
			local blurb = makeLabel(row, "Blurb", entry.item.blurb, Theme.Font.Mono, 9, SOFT)
			blurb.Position = UDim2.fromOffset(6, 20)
			blurb.Size = UDim2.new(1, -76, 0, 32)
			blurb.TextWrapped = true
			blurb.TextYAlignment = Enum.TextYAlignment.Top
			blurb.TextTruncate = Enum.TextTruncate.None
			blurb.ZIndex = 9
			local buyText = if entry.owned then Hud.Owned else fill(Hud.Buy, { price = entry.item.price })
			local buyHeight = if touchMode then 44 else 42
			local buy = makeButton(row, "Buy", buyText, if entry.owned then SOFT else CYAN, function()
				if entry.owned then
					return
				end
				onAction(entry.action, nil)
			end, buyHeight)
			buy.Position = UDim2.new(1, -64, 0, if touchMode then 4 else 6)
			buy.Size = UDim2.fromOffset(58, buyHeight)
			buy.ZIndex = 9
			buy.Active = not entry.owned and entry.canBuy
			buy.BackgroundTransparency = if entry.owned or not entry.canBuy then 0.5 else 0.12
			y += 58
		end
		local back = makeButton(modalContent, "Back", Hud.Back, Palette.Paper, function()
			kioskOpen = false
			modalSignature = ""
			refresh()
		end, 44, TrialData.Sounds.Back)
		back.AnchorPoint = Vector2.new(1, 1)
		back.Position = UDim2.new(1, -12, 1, -10)
		back.Size = UDim2.fromOffset(84, 44)
		back.ZIndex = 9
	end

	local function patronName(id: string): string
		for _, patron in def.Patrons do
			if patron.id == id then
				return patron.name
			end
		end
		return def.PatronCall.DeclineName
	end

	-- Decline beat: three short exchange lines, scene dim and window shrink,
	-- then the 30 Marks reward line drops in.
	local function declineView()
		local exchange = def.PatronCall.Exchange
		local rows = {
			{ text = exchange.Offer, color = GOLD },
			{ text = exchange.Refuse, color = Palette.Paper },
			{ text = exchange.Withdraw, color = SOFT },
		}
		local y = 98
		local labels: { TextLabel } = {}
		for _, row in rows do
			local label = modalText(row.text, y, 14, row.color, 10)
			table.insert(labels, label)
			y += 14
		end
		local rewardY = y + 2
		local reward = makeLabel(modalContent, "RewardLine", def.PatronCall.RewardLine, Theme.Font.Holo, 12, GOLD)
		reward.Position = UDim2.fromOffset(12, rewardY)
		reward.Size = UDim2.new(1, -24, 0, 20)
		reward.ZIndex = 8
		if declinePlayed then
			dim.Visible = true
			dim.BackgroundTransparency = 0.45
			shrinkWindow(true)
			return
		end
		declinePlayed = true
		for _, label in labels do
			label.Visible = false
		end
		reward.Visible = false
		dim.Visible = true
		dim.BackgroundTransparency = 1
		Ease.tween(dim, 0.8, { BackgroundTransparency = 0.45 }, "quad", "out")
		for index, label in labels do
			task.delay((index - 1) * 0.9, function()
				if label.Parent ~= nil then
					label.Visible = true
				end
			end)
		end
		task.delay(1.8, function()
			if modal.Parent ~= nil then
				shrinkWindow(false)
			end
		end)
		task.delay(2.6, function()
			if reward.Parent == nil then
				return
			end
			reward.Visible = true
			reward.Position = UDim2.fromOffset(12, rewardY + 10)
			reward.TextTransparency = 1
			Ease.tween(reward, 0.35, { Position = UDim2.fromOffset(12, rewardY), TextTransparency = 0 }, "back", "out")
		end)
	end

	local function clearView()
		modalTitle(def.Clear.Title, GOLD)
		modalText(def.Clear.Line, 34, 14, Palette.Paper)
		-- The server pays the reward: 150 plus 25 only when every Bearer still stands.
		local full = TrialLogic.clearReward(snapshot.trialId, true)
		local gain = full
		if typeof(snapshot.reward) == "number" and snapshot.reward > 0 then
			gain = snapshot.reward
		end
		local gainTemplate = if gain < full and Hud.ClearGainSolo ~= nil then Hud.ClearGainSolo else Hud.ClearGain
		modalText(fill(gainTemplate, { gain = gain }), 50, 14, GOLD)
		local best = snapshot.bestTime
		if typeof(best) == "number" and best > 0 then
			modalText(fill(Hud.BestTime, { time = TrialLogic.formatClock(best) }), 66, 14, CYAN)
		end
		if snapshot.patronDone then
			if snapshot.patronChosen == "none" then
				declineView()
			else
				local name = patronName(snapshot.patronChosen)
				modalText(fill(def.PatronCall.AcceptCard, { name = name }), 96, 26, SOFT)
				modalText(TrialLogic.patronWatchLine(name, def.PatronCall.WatchLine), 122, 28, GOLD, 12)
			end
		else
			local heading = makeLabel(
				modalContent,
				"PatronCall",
				fill(Hud.PatronHeading, { sub = def.PatronCall.Sub }),
				Theme.Font.Holo,
				10,
				CYAN
			)
			heading.Position = UDim2.fromOffset(12, 82)
			heading.Size = UDim2.new(1, -24, 0, 14)
			heading.ZIndex = 8

			local scroller = Instance.new("ScrollingFrame")
			scroller.Name = "Patrons"
			scroller.BackgroundTransparency = 1
			scroller.BorderSizePixel = 0
			scroller.Position = UDim2.fromOffset(12, 98)
			-- List ends at card bottom - 92: above the sealed line (-88..-74), the quiet
			-- notice band (-70..-56) and the button row (-54..-10).
			scroller.Size = UDim2.new(1, -24, 1, -98 - 92)
			scroller.CanvasSize = UDim2.new(0, 0, 0, 0)
			scroller.AutomaticCanvasSize = Enum.AutomaticSize.Y
			scroller.ScrollBarThickness = 3
			scroller.ScrollBarImageColor3 = CYAN
			scroller.ZIndex = 8
			scroller.Parent = modalContent

			-- Patron row: ACCEPT and DECLINE share one button column (TrialLayout.PatronButton),
			-- centred in their card, so the two line up and DECLINE stays on one line.
			local winW = if modalRect then modalRect.w else 320
			local row = TrialLayout.patronRow(winW - 28)
			local acceptY = math.floor((66 - row.button.h) / 2)
			local declineY = math.floor((58 - row.button.h) / 2)
			local y = 0
			for _, patron in def.Patrons do
				local card = Instance.new("Frame")
				card.BackgroundColor3 = GLASS_DARK
				card.BackgroundTransparency = 0.25
				card.BorderSizePixel = 0
				card.Position = UDim2.fromOffset(0, y)
				card.Size = UDim2.new(1, -4, 0, 66)
				card.ZIndex = 8
				card.Parent = scroller
				local name = makeLabel(card, "Name", patron.name, Theme.Font.Holo, 10, GOLD)
				name.Position = UDim2.fromOffset(6, 3)
				name.Size = UDim2.new(0, row.textW, 0, 14)
				name.ZIndex = 9
				local term = makeLabel(
					card,
					"Term",
					fill(Hud.PatronTerms, { term = patron.term, gift = patron.gift, debt = patron.debt }),
					Theme.Font.Mono,
					9,
					SOFT
				)
				term.Position = UDim2.fromOffset(6, 17)
				term.Size = UDim2.new(0, row.textW, 0, 46)
				term.TextWrapped = true
				term.TextYAlignment = Enum.TextYAlignment.Top
				term.TextTruncate = Enum.TextTruncate.None
				term.ZIndex = 9
				local accept = makeButton(card, "Accept", Hud.Accept, CYAN, function()
					onAction("AcceptPatron", patron.id)
				end, 44)
				accept.Position = UDim2.new(1, -(TrialLayout.PatronButton.inset + row.button.w), 0, acceptY)
				accept.Size = UDim2.fromOffset(row.button.w, row.button.h)
				accept.ZIndex = 9
				y += 70
			end

			-- Decline: its own real choice, pays 30 Marks.
			local declineCard = Instance.new("Frame")
			declineCard.BackgroundColor3 = GLASS_DARK
			declineCard.BackgroundTransparency = 0.2
			declineCard.BorderSizePixel = 0
			declineCard.Position = UDim2.fromOffset(0, y)
			declineCard.Size = UDim2.new(1, -4, 0, 58)
			declineCard.ZIndex = 8
			declineCard.Parent = scroller
			local declineValues = {
				name = def.PatronCall.DeclineName,
				marks = def.DeclineMarks,
				cost = def.PatronCall.DeclineCost or def.DeclineMarks,
				term = def.PatronCall.DeclineTerm,
				short = def.PatronCall.DeclineShort,
			}
			local declineName = makeLabel(
				declineCard,
				"Name",
				fill(Hud.DeclineCardName, declineValues),
				Theme.Font.Holo,
				10,
				Palette.Paper
			)
			declineName.Position = UDim2.fromOffset(6, 3)
			declineName.Size = UDim2.new(0, row.textW, 0, 14)
			declineName.ZIndex = 9
			local declineTerm =
				makeLabel(declineCard, "Term", fill(Hud.DeclineCardLine, declineValues), Theme.Font.Mono, 9, SOFT)
			declineTerm.Position = UDim2.fromOffset(6, 17)
			declineTerm.Size = UDim2.new(0, row.textW, 0, 38)
			declineTerm.TextWrapped = true
			declineTerm.TextYAlignment = Enum.TextYAlignment.Top
			declineTerm.TextTruncate = Enum.TextTruncate.None
			declineTerm.ZIndex = 9
			local decline = makeButton(declineCard, "Decline", Hud.Decline, GOLD, function()
				onAction("Decline", nil)
			end, 44)
			decline.Position = UDim2.new(1, -(TrialLayout.PatronButton.inset + row.button.w), 0, declineY)
			decline.Size = UDim2.fromOffset(row.button.w, row.button.h)
			decline.ZIndex = 9
		end

		-- Anchor the sealed line above the button row so a taller card gives the
		-- Patron list every spare pixel.
		local sealed = modalText(def.Clear.NextSealed, 0, 14, SOFT, 10)
		sealed.AnchorPoint = Vector2.new(0, 1)
		sealed.Position = UDim2.new(0, 12, 1, -74)
		local back = makeButton(modalContent, "ReturnToPlatform", Hud.Return, CYAN, function()
			onAction("ReturnToPlatform", nil)
		end, 44)
		back.AnchorPoint = Vector2.new(1, 1)
		back.Position = UDim2.new(1, -12, 1, -10)
		back.Size = UDim2.fromOffset(if def.HasNext then 160 else 176, 44)
		back.ZIndex = 9
		if def.HasNext then
			local step = makeButton(modalContent, "StepThrough", Hud.StepThrough, GOLD, function()
				onAction("StepThrough", nil)
			end, 44)
			step.AnchorPoint = Vector2.new(0, 1)
			step.Position = UDim2.new(0, 12, 1, -10)
			step.Size = UDim2.fromOffset(88, 44)
			step.ZIndex = 9
		end
	end

	local function failView()
		modalTitle(def.Clear.FailTitle, ERROR_RED)
		modalText(def.Clear.FailLine, 36, 30, Palette.Paper, 13)
		modalText(def.Clear.FailSub, 68, 30, SOFT)
		local best = snapshot.bestTime
		if typeof(best) == "number" and best > 0 then
			modalText(fill(Hud.BestTime, { time = TrialLogic.formatClock(best) }), 100, 14, CYAN)
		end
		local retry = makeButton(modalContent, "Retry", Hud.Retry, CYAN, function()
			onAction("Retry", nil)
		end, 44)
		retry.AnchorPoint = Vector2.new(0, 1)
		retry.Position = UDim2.new(0, 12, 1, -10)
		retry.Size = UDim2.fromOffset(76, 44)
		retry.ZIndex = 9
		local back = makeButton(modalContent, "ReturnToPlatform", Hud.Return, Palette.Paper, function()
			onAction("ReturnToPlatform", nil)
		end, 44)
		back.AnchorPoint = Vector2.new(1, 1)
		back.Position = UDim2.new(1, -12, 1, -10)
		back.Size = UDim2.fromOffset(176, 44)
		back.ZIndex = 9
	end

	-- Touch pause card: stops local touch input while the server clock keeps running.
	resetTouchInput = function()
		moveTouchId = nil
		lookTouchId = nil
		if touchCallbacks then
			touchCallbacks.move(Vector2.zero)
		end
		if movePadRect and moveKnobRect then
			setKnobLocal(
				math.floor((movePadRect.w - moveKnobRect.w) / 2),
				math.floor((movePadRect.h - moveKnobRect.h) / 2)
			)
		end
	end

	local function updateTouchMove(localPos: Vector2)
		local padRect = movePadRect
		local knobRect = moveKnobRect
		if padRect == nil or knobRect == nil or movePad == nil or moveKnob == nil then
			return
		end
		-- localPos is relative to the HUD root. The knob sits inside the pad, so
		-- measure from the pad centre and clamp the travel to the pad's free room.
		local restX = math.max(0, (padRect.w - knobRect.w) / 2)
		local restY = math.max(0, (padRect.h - knobRect.h) / 2)
		local dx = math.clamp(localPos.X - padRect.x - padRect.w / 2, -restX, restX)
		local dy = math.clamp(localPos.Y - padRect.y - padRect.h / 2, -restY, restY)
		setKnobLocal(restX + dx, restY + dy)
		local vec = Vector2.new(if restX > 0 then dx / restX else 0, if restY > 0 then -dy / restY else 0)
		if vec.Magnitude < 0.12 then
			vec = Vector2.zero
		end
		if touchCallbacks then
			touchCallbacks.move(vec)
		end
	end

	-- Server owns pause. The button only asks; the pause card follows snapshot.paused.
	togglePause = function()
		if not touchMode or snapshot.phase ~= "Active" or snapshot.canPause ~= true then
			return
		end
		onAction("Pause", nil)
		resetTouchInput()
	end

	local function pauseView()
		modalTitle(Hud.Paused, CYAN)
		modalText(Hud.PauseLine, 38, 34, Palette.Paper, 12)
		local resume = makeButton(modalContent, "Resume", Hud.Resume, CYAN, function()
			onAction("Pause", nil)
			resetTouchInput()
		end, 44)
		resume.AnchorPoint = Vector2.new(0.5, 1)
		resume.Position = UDim2.new(0.5, 0, 1, -12)
		resume.Size = UDim2.fromOffset(140, 44)
		resume.ZIndex = 9
	end

	local function rebuildModal()
		local signature = table.concat({
			snapshot.trialId or "trial-one",
			snapshot.phase,
			tostring(snapshot.patronDone),
			snapshot.patronChosen,
			tostring(kioskOpen),
			tostring(snapshot.paused == true),
			tostring(snapshot.canPause == true),
			tostring(snapshot.bandage),
			tostring(snapshot.foundBandages or 0),
			tostring(snapshot.hasHook == true),
			tostring(snapshot.reward or 0),
			tostring(snapshot.ironBaton),
			tostring(snapshot.signalFlare == true),
			tostring(snapshot.canBuyBandage),
			tostring(snapshot.canBuyBaton),
			tostring(snapshot.canBuySignalFlare == true),
			tostring(snapshot.marks),
			tostring(snapshot.bestTime or 0),
			tostring(snapshot.clearCount or 0),
			tostring(snapshot.patronMarkHeld or false),
		}, "|")
		if signature == modalSignature then
			return
		end
		modalSignature = signature
		clearModal()
		local paused = touchMode and snapshot.paused == true and snapshot.canPause == true
		local showModal = kioskOpen or paused or snapshot.phase == "Clear" or snapshot.phase == "Fail"
		if showModal and not modal.Visible and not kioskOpen and not paused then
			-- A result card (clear or fail) opens: the system message appears.
			SoundHooks.play(TrialData.Sounds.Message, 0.6)
		end
		modal.Visible = showModal
		modal.Active = showModal
		-- FlowController reads this to keep the quiet notice off the card buttons.
		localPlayer:SetAttribute("TrialCardOpen", showModal)
		resetDeclineVisuals()
		if not showModal then
			return
		end
		if paused then
			pauseView()
		elseif kioskOpen then
			kioskView()
		elseif snapshot.phase == "Clear" then
			clearView()
		elseif snapshot.phase == "Fail" then
			failView()
		end
	end

	-- ------------------------------------------------------------ layout and refresh
	relayout = function()
		local size = root.AbsoluteSize
		local W = math.max(320, size.X)
		local H = math.max(240, size.Y)
		local panelContent = {
			title = def.Window.Title,
			page = pageLabel(def, 1),
			body = longestPageText(def),
		}
		local layout = TrialLayout.compute(W, H, panelOpen, touchMode, panelContent)
		setRect(bar, layout.bar)
		setRect(timerLabel, layout.timer)
		setRect(healthBox, layout.health)
		setRect(waveLabel, layout.wave)
		setRect(marksLabel, layout.marks)
		setRect(flaresLabel, layout.flares)
		setRect(readBtn, layout.readBtn)
		setRect(panel, layout.panel)
		panel.Visible = panelOpen
		readBtn.Text = if panelOpen then Hud.FoldWindow else Hud.ReadWindow
		-- Header: the title and the page label share one row when they fit;
		-- otherwise the page label drops under the title, right aligned. The
		-- body starts below the gold rule either way.
		panelTitle.TextSize = if W < 520 then 9 else 10
		if layout.panelTwoLine then
			panelTitle.Size = UDim2.new(1, -16, 0, 14)
			panelPage.Position = UDim2.new(1, -(8 + layout.panelPageW), 0, 17)
		else
			panelTitle.Size = UDim2.new(1, -(16 + layout.panelPageW + 6), 0, 14)
			panelPage.Position = UDim2.new(1, -(8 + layout.panelPageW), 0, 5)
		end
		panelPage.Size = UDim2.fromOffset(layout.panelPageW, 14)
		goldRule.Position = UDim2.fromOffset(8, layout.panelBodyTop - 4)
		panelBody.Position = UDim2.fromOffset(8, layout.panelBodyTop)
		panelBody.Size = UDim2.new(1, -16, 1, -(layout.panelBodyTop + 4))
		setRect(kioskBtn, layout.kioskBtn)
		setRect(searchBtn, layout.searchBtn)
		setRect(strikeBtn, layout.strikeBtn)
		setRect(flareBtn, layout.flareBtn)
		setRect(bandageBtn, layout.bandageBtn)
		-- Pack panel: right side, clear of the top bar; USE and CLOSE share its foot.
		local invW = math.min(300, W - 24)
		local invH = 158
		local invX = W - invW - 12
		local invY = 56
		if touchMode then
			-- Touch: the pack panel sits directly above the PACK button and ends
			-- clear of it, so CLOSE PACK is never under the panel (round 6).
			invH = math.clamp(layout.packBtn.y - 53, 120, 158)
			invY = math.max(6, layout.packBtn.y - 5 - invH)
		end
		setRect(invPanel, { x = invX, y = invY, w = invW, h = invH })
		setRect(invUse, { x = invW - 84, y = invH - 28, w = 76, h = 22 })
		invBody.Size = UDim2.new(0, invW - 16, 1, -58)
		-- Key hints sit one clear row above the bottom buttons (button top is
		-- H - 46) and above the quiet notice band (H - 70 to H - 56), so nothing
		-- covers them: not KIOSK and SEARCH at the left, not the quiet line.
		setRect(hintLabel, { x = 148, y = H - 88, w = math.max(80, W - 300), h = 16 })
		if touchMode then
			setRect(packBtn, layout.packBtn)
		end
		if touchMode and movePad and moveKnob then
			setRect(movePad, layout.movePad)
			movePadRect = layout.movePad
			moveKnobRect = layout.moveKnob
			moveKnob.Size = UDim2.fromOffset(layout.moveKnob.w, layout.moveKnob.h)
			setKnobLocal(
				math.floor((layout.movePad.w - layout.moveKnob.w) / 2),
				math.floor((layout.movePad.h - layout.moveKnob.h) / 2)
			)
			if pauseButton then
				setRect(pauseButton, layout.pauseBtn)
			end
		end
		modalRect = layout.window
		setRect(modal, layout.window)
		-- Toast sits right of the scenario column under the top bar.
		local toastRect = TrialLayout.toastRect(W, H, panelOpen, touchMode, panelContent)
		setRect(toast, toastRect)
	end

	refresh = function()
		timerLabel.Text = TrialLogic.formatClock(
			if snapshot.active and snapshot.endsAt > 0
				then math.max(0, snapshot.endsAt - workspace:GetServerTimeNow())
				else snapshot.secondsLeft
		)
		local ratio = math.clamp(snapshot.health / math.max(1, snapshot.maxHealth), 0, 1)
		healthFill.Size = UDim2.new(ratio, -4 * ratio, 1, -4)
		healthFill.BackgroundColor3 = if ratio > 0.6 then Palette.Good elseif ratio > 0.3 then GOLD else ERROR_RED
		healthLabel.Text = fill(Hud.Hp, { value = snapshot.health })
		healthLabel.TextColor3 = Palette.Paper
		waveLabel.Text = fill(Hud.Wave, { wave = snapshot.wave, total = snapshot.waveCount })
		marksLabel.Text = fill(Hud.Marks, { marks = snapshot.marks })
		marksLabel.TextColor3 = if snapshot.marks >= def.Kiosk.Bandage.price then CYAN else GOLD
		flaresLabel.Text = fill(Hud.Flares, { flares = snapshot.flares })
		flaresLabel.TextColor3 = if snapshot.flares > 0 then CYAN else SOFT
		flareBtn.Text = fill(Hud.Flares, { flares = snapshot.flares })
		flareBtn.TextColor3 = if snapshot.flares > 0 then CYAN else SOFT
		-- Total bandages: the saved Tin Bandage plus any found under the seats this run.
		local bandageTotal = snapshot.bandage + (snapshot.foundBandages or 0)
		bandageBtn.Text = fill(Hud.Bandage, { bandage = bandageTotal })
		bandageBtn.TextColor3 = if bandageTotal > 0 and snapshot.health < snapshot.maxHealth then Palette.Good else SOFT
		-- Search only exists in the train (Trial One).
		searchBtn.Visible = (snapshot.trialId or "trial-one") ~= "trial-two"
		-- Pack (inventory): rows come from the snapshot only.
		local inTrial = snapshot.phase == "Active" or snapshot.phase == "Clear" or snapshot.phase == "Fail"
		local invBandages = snapshot.bandage + (snapshot.foundBandages or 0)
		local rows: { string } = {}
		table.insert(rows, fill(Hud.InvBandageRow, { count = invBandages }))
		table.insert(rows, fill(Hud.InvFlaresRow, { count = snapshot.flares }))
		if snapshot.hasHook == true then
			table.insert(rows, Hud.InvHookRow)
		end
		if snapshot.ironBaton == true then
			table.insert(rows, Hud.InvIronRow)
		end
		if snapshot.signalFlare == true then
			table.insert(rows, Hud.InvSignalRow)
		end
		table.insert(rows, fill(Hud.InvMarksRow, { marks = snapshot.marks }))
		invBody.Text = table.concat(rows, "\n")
		local canHeal = invBandages > 0 and snapshot.health < snapshot.maxHealth
		local canFlare = snapshot.flares > 0
		invUse.Visible = canHeal or canFlare
		invUse.Text = if canHeal then Hud.InventoryUseBandage else Hud.InventoryUseFlare
		packBtn.Visible = touchMode and inTrial and snapshot.phase == "Active"
		packBtn.Text = if invOpen then Hud.InventoryClose else Hud.Pack
		invPanel.Visible = invOpen and sessionShown
		hintLabel.Visible = not touchMode and inTrial and snapshot.phase == "Active"
		timerLabel.TextColor3 = if snapshot.active and snapshot.secondsLeft <= def.Clock.WarningSeconds
			then GOLD
			else CYAN
		toast.Visible = toastLine ~= "" and os.clock() < toastUntil
		toast.Text = toastLine
		if touchMode and pauseButton then
			-- Shared run: no pause button at all.
			pauseButton.Visible = snapshot.canPause == true and snapshot.phase == "Active"
		end
		-- A phase change closes the live-play panels so they cannot sit on the card.
		if snapshot.phase ~= phaseNow then
			phaseNow = snapshot.phase
			if phaseNow ~= "Active" then
				kioskOpen = false
				invOpen = false
				modalSignature = ""
			end
		end
		rebuildModal()
		-- Round 7: while a modal or the pack panel is open, the top bar, the
		-- scenario card and the toast step out of the way, so nothing ghosts
		-- through the panel or sits half hidden behind its edge.
		local overlay = modal.Visible or invPanel.Visible
		bar.Visible = not overlay
		panel.Visible = panelOpen and not overlay
		if overlay then
			toast.Visible = false
		end
		if touchMode then
			if touchLayer then
				touchLayer.GroupTransparency = if overlay then 1 else 1 - TrialLayout.touchControlAlpha(snapshot.phase)
			end
			local blockedNow = modal.Visible
			if blockedNow and not controlsBlocked then
				resetTouchInput()
			end
			controlsBlocked = blockedNow
		end
	end

	-- Wave and warning lines are drawn by the wave banner, not the toast strip.
	local function isBannerLine(line: string): boolean
		if line == "" then
			return false
		end
		local lines: any = def.Lines
		return line == lines.Wave1
			or line == lines.Wave2
			or line == lines.Wave3
			or line == lines.Wave4
			or line == lines.FinalWarning
	end

	local view: View = {
		show = function(_self: View)
			sessionShown = true
			gui.Enabled = true
		end,
		hide = function(_self: View)
			gui.Enabled = false
			toast.Visible = false
			toastLine = ""
			kioskOpen = false
			invOpen = false
			invPanel.Visible = false
			packBtn.Visible = false
			hintLabel.Visible = false
			controlsBlocked = false
			resetTouchInput()
			modalSignature = ""
			lastEventId = 0
			declinePlayed = false
			clearModal()
			modal.Visible = false
			modal.Active = false
			localPlayer:SetAttribute("TrialCardOpen", false)
			resetDeclineVisuals()
		end,
		say = function(_self: View, line: string)
			if line ~= "" then
				toastLine = line
				toastUntil = os.clock() + 4.2
				toast.Text = line
				toast.Visible = true
				SoundHooks.play(TrialData.Sounds.Toast, 0.6)
			end
		end,
		apply = function(_self: View, nextSnapshot: Net.TrialSnapshot)
			local switched = (nextSnapshot.trialId or "trial-one") ~= (snapshot.trialId or "trial-one")
			snapshot = nextSnapshot
			if switched then
				def = TrialData.getTrial(nextSnapshot.trialId)
				Hud = def.Hud
				page = 1
				kioskOpen = false
				modalSignature = ""
				declinePlayed = false
				panelTitle.Text = def.Window.Title
				panelBody.Text = pageText(def, page)
				panelPage.Text = pageLabel(def, page)
				relayout()
				readBtn.Text = if panelOpen then Hud.FoldWindow else Hud.ReadWindow
				kioskBtn.Text = Hud.Kiosk
				-- Trial Two has no search spots: keep the label a string, never nil.
				searchBtn.Text = Hud.Search or ""
				hintLabel.Text = Hud.KeyHints or ""
				if pauseButton then
					pauseButton.Text = Hud.Pause
				end
			end
			if nextSnapshot.eventId ~= lastEventId then
				lastEventId = nextSnapshot.eventId
				if isBannerLine(nextSnapshot.line) then
					-- The wave banner shows the wave and warning lines. The toast
					-- strip stays clear so the two never overlap under the top bar.
					toastLine = ""
					toastUntil = 0
				elseif nextSnapshot.line ~= "" then
					toastLine = nextSnapshot.line
					toastUntil = os.clock() + 4.2
				else
					toastUntil = os.clock() + 4.2
				end
			end
			refresh()
		end,
		togglePanel = function(_self: View)
			panelOpen = not panelOpen
			SoundHooks.play(TrialData.Sounds.Click, 0.5)
			relayout()
		end,
		toggleInventory = function(_self: View)
			-- The pack is a live-play panel: it never opens on the fail or clear card.
			if phaseNow ~= "Active" or controlsBlocked then
				return
			end
			invOpen = not invOpen
			SoundHooks.play(TrialData.Sounds.Click, 0.5)
			refresh()
		end,
		toggleKiosk = function(_self: View)
			-- The kiosk never opens behind the fail or clear card.
			if phaseNow ~= "Active" or controlsBlocked then
				return
			end
			kioskOpen = not kioskOpen
			modalSignature = ""
			SoundHooks.play(TrialData.Sounds.Click, 0.5)
			if kioskOpen then
				-- Kiosk lid: the metal lever clunk as the stall opens.
				SoundHooks.play(TrialData.Sounds.Interact, 0.6)
			end
			refresh()
		end,
		destroy = function(_self: View)
			localPlayer:SetAttribute("TrialCardOpen", false)
			-- Every signal this HUD owns is released, so nothing fires after it is gone.
			for _, connection in connections do
				connection:Disconnect()
			end
			table.clear(connections)
			gui:Destroy()
		end,
	}

	if touchMode then
		local function localPoint(input: InputObject): Vector2
			local origin = root.AbsolutePosition
			local pos = input.Position
			return Vector2.new(pos.X - origin.X, pos.Y - origin.Y)
		end

		-- Left thumb drive: starts inside the resting ring and follows the push.
		-- A second finger on the right half can drag the camera at the same time;
		-- a tap on Swing or Flare is handled by its TextButton and leaves the drag alive.
		table.insert(
			connections,
			UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
				if gui.Parent == nil or not gui.Enabled or gameProcessed then
					return
				end
				if input.UserInputType ~= Enum.UserInputType.Touch then
					return
				end
				if snapshot.phase ~= "Active" or controlsBlocked then
					return
				end
				local pos = localPoint(input)
				local padRect = movePadRect
				-- Forgiving thumb zone: a touch in the lower-left corner around the
				-- ring starts the walk, so a thumb that misses the ring by a few
				-- pixels still moves the Bearer.
				local slop = MOVE_PAD_SLOP
				if
					padRect
					and moveTouchId == nil
					and pos.X >= padRect.x - slop
					and pos.X <= padRect.x + padRect.w + slop
					and pos.Y >= padRect.y - slop
					and pos.Y <= padRect.y + padRect.h + slop
				then
					moveTouchId = input
					updateTouchMove(pos)
				elseif lookTouchId == nil and pos.X >= root.AbsoluteSize.X * 0.5 then
					lookTouchId = input
					lookLast = pos
				end
			end)
		)

		table.insert(
			connections,
			UserInputService.InputChanged:Connect(function(input: InputObject, _gameProcessed: boolean)
				if gui.Parent == nil or not gui.Enabled then
					return
				end
				if input.UserInputType ~= Enum.UserInputType.Touch then
					return
				end
				if input == moveTouchId then
					updateTouchMove(localPoint(input))
				elseif input == lookTouchId then
					if snapshot.phase ~= "Active" or controlsBlocked then
						lookTouchId = nil
						return
					end
					local pos = localPoint(input)
					local delta = pos - lookLast
					lookLast = pos
					if touchCallbacks then
						touchCallbacks.look(delta)
					end
				end
			end)
		)

		table.insert(
			connections,
			UserInputService.InputEnded:Connect(function(input: InputObject)
				if input == moveTouchId then
					moveTouchId = nil
					if touchCallbacks then
						touchCallbacks.move(Vector2.zero)
					end
					if movePadRect and moveKnobRect then
						setKnobLocal(
							math.floor((movePadRect.w - moveKnobRect.w) / 2),
							math.floor((movePadRect.h - moveKnobRect.h) / 2)
						)
					end
				elseif input == lookTouchId then
					lookTouchId = nil
				end
			end)
		)
	end

	root:GetPropertyChangedSignal("AbsoluteSize"):Connect(relayout)
	relayout()
	-- Message sound on first open, like the gold window unfolding.
	SoundHooks.play(TrialData.Sounds.WindowOpen, 0.6)
	table.insert(
		connections,
		RunService.RenderStepped:Connect(function()
			if gui.Parent == nil then
				return
			end
			if snapshot.active and snapshot.endsAt > 0 then
				timerLabel.Text = TrialLogic.formatClock(math.max(0, snapshot.endsAt - workspace:GetServerTimeNow()))
				if snapshot.secondsLeft <= def.Clock.WarningSeconds then
					timerLabel.TextColor3 = GOLD
				end
			end
			if toast.Visible and os.clock() >= toastUntil then
				toast.Visible = false
			end
		end)
	)
	refresh()
	return view
end

return TrialHud
