--!strict
--[[
	MenuUI.luau
	The main menu on top of the live 3D scene: MERIDIAN, a gold rule, and four buttons
	(ENTER THE LINE, CONTINUE when a save exists, THE LEDGER, SETTINGS).

	Paradox touch: idle buttons flicker between two moments (a cyan ghost copy and a
	small text jitter). Hover or selection locks the button in gold and stops the flicker.

	Input: mouse, touch (Activated), keyboard (arrows or WASD + Enter or Space) and
	gamepad (D-pad or A, B to close a panel). Touch targets are Theme.TouchTarget or bigger.

	Everything is built in code with UIKit and Palette. No images, no asset ids.
--]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local MenuData = require(Shared:WaitForChild("MenuData"))
local TextData = require(Shared:WaitForChild("TextData"))
local Net = require(Shared:WaitForChild("Net"))
local Palette = require(Shared:WaitForChild("Palette"))
local Progress = require(Shared:WaitForChild("Progress"))
local SettingsSchema = require(Shared:WaitForChild("Settings"))
local Theme = require(Shared:WaitForChild("Theme"))

local function fill(template: string, values: { [string]: string | number }): string
	return (
		string.gsub(template, "{(%w+)}", function(key: string): string
			local value = values[key]
			return if value ~= nil then tostring(value) else "{" .. key .. "}"
		end)
	)
end

local MenuFx = require(script.Parent:WaitForChild("MenuFx"))
local UIKit = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UIKit"))
local SoundHooks = require(script.Parent.Parent:WaitForChild("Audio"):WaitForChild("SoundHooks"))

local GOLD = Palette.StarGold
local CYAN = Palette.CyanHolo
local PAPER = Palette.Paper
local INK = Palette.Ink
local DEEP_PANEL = Color3.fromHex("#061024")
local DEEP_PANEL_HOT = Color3.fromHex("#102756")
local BOARD_EDGE = Color3.fromHex("#123E9A")
local WARM_LIGHT = Color3.fromHex("#FFE2B0")

export type Options = {
	hasSave: boolean,
	progress: Progress.SaveData,
	onEnter: () -> (),
	onContinue: () -> (),
}

export type MenuUI = {
	gui: ScreenGui,
	setBusy: (busy: boolean, message: string?) -> (),
	showQuiet: (message: string) -> (),
	destroy: () -> (),
}

type ButtonRecord = {
	button: TextButton,
	stroke: UIStroke,
	label: TextLabel,
	ghost: TextLabel,
	accent: Frame,
	number: TextLabel,
	text: string,
	hovered: boolean,
	activate: () -> (),
}

local function new(options: Options): MenuUI
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	-- Touch only devices drop the heavy motion and keep the composition readable.
	local lowTier = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

	local gui = Instance.new("ScreenGui")
	gui.Name = "MenuGui"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 40

	-- Left scrim so the text reads over the 3D scene. Transparent on the right.
	local scrim = Instance.new("Frame")
	scrim.Name = "Scrim"
	scrim.Size = UDim2.fromScale(1, 1)
	scrim.BorderSizePixel = 0
	scrim.BackgroundColor3 = Color3.fromHex("#FFFFFF")
	scrim.ZIndex = 1
	scrim.Parent = gui
	local scrimGradient = Instance.new("UIGradient")
	scrimGradient.Rotation = 0
	scrimGradient.Color = ColorSequence.new(Color3.fromHex("#03060F"), Color3.fromHex("#03060F"))
	scrimGradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.18),
		NumberSequenceKeypoint.new(0.4, 0.62),
		NumberSequenceKeypoint.new(1, 1),
	})
	scrimGradient.Parent = scrim

	-- Left column: title, gold rule, tagline, buttons.
	local column = Instance.new("Frame")
	column.Name = "Column"
	column.AnchorPoint = Vector2.new(0, 0.5)
	column.Position = UDim2.fromScale(0.06, 0.5)
	column.Size = UDim2.fromScale(0.46, 0.86)
	column.BackgroundTransparency = 1
	column.ZIndex = 10
	column.Parent = gui
	local columnSize = Instance.new("UISizeConstraint")
	columnSize.MaxSize = Vector2.new(420, 500)
	columnSize.Parent = column
	local columnLayout = Instance.new("UIListLayout")
	columnLayout.FillDirection = Enum.FillDirection.Vertical
	columnLayout.SortOrder = Enum.SortOrder.LayoutOrder
	columnLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	columnLayout.Padding = UDim.new(0, 8)
	columnLayout.Parent = column

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.BackgroundTransparency = 1
	title.LayoutOrder = 1
	title.Size = UDim2.new(1, 0, 0, 46)
	title.Text = MenuData.Title
	title.FontFace = Theme.Font.Holo
	title.TextColor3 = GOLD
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextScaled = true
	title.ZIndex = 11
	title.Parent = column
	local titleSize = Instance.new("UITextSizeConstraint")
	titleSize.MaxTextSize = 42
	titleSize.MinTextSize = 18
	titleSize.Parent = title

	local rule = Instance.new("Frame")
	rule.Name = "GoldRule"
	rule.LayoutOrder = 2
	rule.Size = UDim2.fromOffset(104, 2)
	rule.BackgroundColor3 = GOLD
	rule.BorderSizePixel = 0
	rule.ZIndex = 11
	rule.Parent = column

	local tagline = Instance.new("TextLabel")
	tagline.Name = "Tagline"
	tagline.BackgroundTransparency = 1
	tagline.LayoutOrder = 3
	tagline.Size = UDim2.new(1, 0, 0, 16)
	tagline.Text = MenuData.Tagline
	tagline.FontFace = Theme.Font.Mono
	tagline.TextColor3 = CYAN
	tagline.TextTransparency = 0.15
	tagline.TextSize = 12
	tagline.TextXAlignment = Enum.TextXAlignment.Left
	tagline.ZIndex = 11
	tagline.Parent = column

	local spacer = Instance.new("Frame")
	spacer.Name = "Spacer"
	spacer.BackgroundTransparency = 1
	spacer.LayoutOrder = 4
	spacer.Size = UDim2.new(1, 0, 0, 4)
	spacer.Parent = column

	-- The menu is a departure board, not four floating buttons: a header, a gold
	-- hairline, numbered row codes and a footer plate that match the station board.
	local board = Instance.new("Frame")
	board.Name = "DepartureBoard"
	board.LayoutOrder = 5
	board.Size = UDim2.new(1, 0, 0, 0)
	board.AutomaticSize = Enum.AutomaticSize.Y
	board.BackgroundColor3 = Color3.fromHex("#050D1E")
	board.BackgroundTransparency = if lowTier then 0.25 else 0.32
	board.BorderSizePixel = 0
	board.ZIndex = 11
	board.Parent = column
	local boardCorner = Instance.new("UICorner")
	boardCorner.CornerRadius = UDim.new(0, 3)
	boardCorner.Parent = board
	local boardStroke = Instance.new("UIStroke")
	boardStroke.Color = GOLD
	boardStroke.Thickness = 1
	boardStroke.Transparency = 0.35
	boardStroke.Parent = board
	local boardPad = Instance.new("UIPadding")
	boardPad.PaddingTop = UDim.new(0, 8)
	boardPad.PaddingBottom = UDim.new(0, 8)
	boardPad.PaddingLeft = UDim.new(0, 8)
	boardPad.PaddingRight = UDim.new(0, 8)
	boardPad.Parent = board
	local boardLayout = Instance.new("UIListLayout")
	boardLayout.FillDirection = Enum.FillDirection.Vertical
	boardLayout.SortOrder = Enum.SortOrder.LayoutOrder
	boardLayout.Padding = UDim.new(0, 5)
	boardLayout.Parent = board

	local boardHeader = Instance.new("Frame")
	boardHeader.Name = "BoardHeader"
	boardHeader.LayoutOrder = 0
	boardHeader.Size = UDim2.new(1, 0, 0, 14)
	boardHeader.BackgroundTransparency = 1
	boardHeader.ZIndex = 12
	boardHeader.Parent = board
	local boardHeaderLabel = Instance.new("TextLabel")
	boardHeaderLabel.Name = "HeaderText"
	boardHeaderLabel.BackgroundTransparency = 1
	boardHeaderLabel.Size = UDim2.fromScale(1, 1)
	boardHeaderLabel.Text = fill(MenuData.Menu.BoardHeader, {
		station = MenuData.Menu.Sign.Name,
		time = MenuData.Menu.Sign.Time,
	})
	boardHeaderLabel.FontFace = Theme.Font.Mono
	boardHeaderLabel.TextSize = 10
	boardHeaderLabel.TextColor3 = CYAN
	boardHeaderLabel.TextTransparency = 0.25
	boardHeaderLabel.TextXAlignment = Enum.TextXAlignment.Left
	boardHeaderLabel.ZIndex = 12
	boardHeaderLabel.Parent = boardHeader

	local boardRule = Instance.new("Frame")
	boardRule.Name = "BoardRule"
	boardRule.LayoutOrder = 0
	boardRule.Size = UDim2.new(1, 0, 0, 1)
	boardRule.BackgroundColor3 = GOLD
	boardRule.BackgroundTransparency = 0.25
	boardRule.BorderSizePixel = 0
	boardRule.ZIndex = 12
	boardRule.Parent = board

	local buttonHolder = Instance.new("Frame")
	buttonHolder.Name = "Buttons"
	buttonHolder.BackgroundTransparency = 1
	buttonHolder.LayoutOrder = 0
	buttonHolder.Size = UDim2.new(1, 0, 0, 0)
	buttonHolder.AutomaticSize = Enum.AutomaticSize.Y
	buttonHolder.ZIndex = 12
	buttonHolder.Parent = board
	local buttonLayout = Instance.new("UIListLayout")
	buttonLayout.FillDirection = Enum.FillDirection.Vertical
	buttonLayout.SortOrder = Enum.SortOrder.LayoutOrder
	buttonLayout.Padding = UDim.new(0, 5)
	buttonLayout.Parent = buttonHolder

	local records: { ButtonRecord } = {}
	local selected = 1
	local modal: string? = nil
	local busy = false
	local elapsed = 0
	local destroyed = false

	local refreshSelection: () -> () = function() end
	local closeModal: () -> () = function() end
	local activateIndex: (number) -> () = function() end
	-- Declared here so the button handlers below can reach the panels.
	local ledgerPanel: Frame
	local settingsPanel: Frame
	local loadSettings: () -> () = function() end

	-- Quiet line at the bottom: loading, saving, "welcome back" messages.
	local quiet = Instance.new("TextLabel")
	quiet.Name = "Quiet"
	quiet.BackgroundTransparency = 1
	quiet.AnchorPoint = Vector2.new(0.5, 1)
	quiet.Position = UDim2.fromScale(0.5, 0.96)
	quiet.Size = UDim2.new(0.8, 0, 0, 18)
	quiet.Text = ""
	quiet.FontFace = Theme.Font.Mono
	quiet.TextSize = 13
	quiet.TextColor3 = PAPER
	quiet.TextTransparency = 1
	quiet.TextXAlignment = Enum.TextXAlignment.Center
	quiet.ZIndex = 20
	quiet.Parent = gui

	local quietToken = 0
	local function showQuiet(message: string)
		if destroyed then
			return
		end
		quietToken += 1
		local mine = quietToken
		quiet.Text = message
		TweenService:Create(quiet, TweenInfo.new(0.25), { TextTransparency = 0 }):Play()
		task.delay(4, function()
			if destroyed or quietToken ~= mine then
				return
			end
			TweenService:Create(quiet, TweenInfo.new(0.6), { TextTransparency = 1 }):Play()
		end)
	end

	local function addButton(text: string, name: string, order: number, handler: () -> ())
		local button = Instance.new("TextButton")
		button.Name = name
		button.Text = ""
		button.AutoButtonColor = false
		button.Size = UDim2.new(1, 0, 0, Theme.TouchTarget + 4)
		button.BackgroundColor3 = DEEP_PANEL
		button.BackgroundTransparency = if lowTier then 0.35 else 0.45
		button.BorderSizePixel = 0
		button.LayoutOrder = order
		button.ZIndex = 12
		button.Parent = buttonHolder

		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 1)
		corner.Parent = button

		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 1
		stroke.Color = BOARD_EDGE
		stroke.Transparency = 0.35
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Parent = button

		-- Left accent bar and the row code: the departure board language.
		local accent = Instance.new("Frame")
		accent.Name = "Accent"
		accent.AnchorPoint = Vector2.new(0, 0.5)
		accent.Position = UDim2.new(0, 0, 0.5, 0)
		accent.Size = UDim2.new(0, 3, 0.62, 0)
		accent.BackgroundColor3 = CYAN
		accent.BackgroundTransparency = 0.25
		accent.BorderSizePixel = 0
		accent.ZIndex = 13
		accent.Parent = button

		local number = Instance.new("TextLabel")
		number.Name = "RowCode"
		number.BackgroundTransparency = 1
		number.Position = UDim2.fromOffset(10, 0)
		number.Size = UDim2.fromOffset(26, Theme.TouchTarget + 4)
		number.FontFace = Theme.Font.Mono
		number.TextSize = 11
		number.TextColor3 = CYAN
		number.TextTransparency = 0.25
		number.TextXAlignment = Enum.TextXAlignment.Left
		number.Text = string.format("%02d", order)
		number.ZIndex = 13
		number.Parent = button

		-- Ghost copy: the "other moment" the button flickers to while idle.
		local ghost = Instance.new("TextLabel")
		ghost.Name = "Ghost"
		ghost.BackgroundTransparency = 1
		ghost.Position = UDim2.fromOffset(40, 1)
		ghost.Size = UDim2.new(1, -50, 1, 0)
		ghost.FontFace = Theme.Font.Heading
		ghost.TextSize = 18
		ghost.TextColor3 = CYAN
		ghost.TextTransparency = 0.6
		ghost.TextXAlignment = Enum.TextXAlignment.Left
		ghost.Text = text
		ghost.Visible = false
		ghost.ZIndex = 12
		ghost.Parent = button

		local label = Instance.new("TextLabel")
		label.Name = "Label"
		label.BackgroundTransparency = 1
		label.Position = UDim2.fromOffset(40, 0)
		label.Size = UDim2.new(1, -50, 1, 0)
		label.FontFace = Theme.Font.Heading
		label.TextSize = 18
		label.TextColor3 = PAPER
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.Text = text
		label.ZIndex = 13
		label.Parent = button

		local record: ButtonRecord = {
			button = button,
			stroke = stroke,
			label = label,
			ghost = ghost,
			accent = accent,
			number = number,
			text = text,
			hovered = false,
			activate = handler,
		}
		table.insert(records, record)
		local index = #records
		button.MouseEnter:Connect(function()
			record.hovered = true
			refreshSelection()
		end)
		button.MouseLeave:Connect(function()
			record.hovered = false
			refreshSelection()
		end)
		button.Activated:Connect(function()
			activateIndex(index)
		end)
	end

	addButton(MenuData.Buttons.Enter, "EnterTheLine", 1, options.onEnter)
	if options.hasSave then
		addButton(MenuData.Buttons.Continue, "Continue", 2, options.onContinue)
	end
	addButton(MenuData.Buttons.Ledger, "Ledger", 3, function()
		closeModal()
		modal = "Ledger"
		ledgerPanel.Visible = true
	end)
	addButton(MenuData.Buttons.Settings, "Settings", 4, function()
		closeModal()
		modal = "Settings"
		settingsPanel.Visible = true
		loadSettings()
	end)

	refreshSelection = function()
		for index, record in records do
			local hot = index == selected or record.hovered
			if hot then
				record.stroke.Color = GOLD
				record.stroke.Transparency = 0.05
				record.label.TextColor3 = WARM_LIGHT
				record.label.Position = UDim2.fromOffset(40, 0)
				record.ghost.Visible = false
				record.accent.BackgroundColor3 = GOLD
				record.accent.BackgroundTransparency = 0
				record.number.TextColor3 = GOLD
				record.number.TextTransparency = 0
				record.button.BackgroundColor3 = DEEP_PANEL_HOT
				record.button.BackgroundTransparency = if lowTier then 0.2 else 0.25
			else
				record.stroke.Color = BOARD_EDGE
				record.stroke.Transparency = 0.35
				record.label.TextColor3 = PAPER
				record.accent.BackgroundColor3 = CYAN
				record.accent.BackgroundTransparency = 0.35
				record.number.TextColor3 = CYAN
				record.number.TextTransparency = 0.25
				record.button.BackgroundColor3 = DEEP_PANEL
				record.button.BackgroundTransparency = if lowTier then 0.35 else 0.45
			end
		end
	end

	local function moveSelection(step: number)
		if modal or busy or #records == 0 then
			return
		end
		selected = ((selected - 1 + step) % #records) + 1
		refreshSelection()
	end

	activateIndex = function(index: number)
		if modal or busy then
			return
		end
		local record = records[index]
		if record == nil then
			return
		end
		selected = index
		refreshSelection()
		SoundHooks.play("UI_Click", 0.6)
		record.activate()
	end

	-- ------------------------------------------------------------ ledger panel

	ledgerPanel = Instance.new("Frame")
	ledgerPanel.Name = "LedgerPanel"
	ledgerPanel.AnchorPoint = Vector2.new(0.5, 0.5)
	ledgerPanel.Position = UDim2.fromScale(0.5, 0.5)
	ledgerPanel.Size = UDim2.fromScale(0.66, 0.84)
	ledgerPanel.BackgroundColor3 = Color3.fromHex("#050B1A")
	ledgerPanel.BackgroundTransparency = 0.05
	ledgerPanel.BorderSizePixel = 0
	ledgerPanel.Visible = false
	ledgerPanel.ZIndex = 30
	ledgerPanel.Parent = gui
	local ledgerSize = Instance.new("UISizeConstraint")
	ledgerSize.MaxSize = Vector2.new(520, 520)
	ledgerSize.MinSize = Vector2.new(280, 300)
	ledgerSize.Parent = ledgerPanel
	local ledgerCorner = Instance.new("UICorner")
	ledgerCorner.CornerRadius = UDim.new(0, 3)
	ledgerCorner.Parent = ledgerPanel
	local ledgerStroke = Instance.new("UIStroke")
	ledgerStroke.Color = GOLD
	ledgerStroke.Thickness = 1
	ledgerStroke.Transparency = 0.15
	ledgerStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	ledgerStroke.Parent = ledgerPanel
	local ledgerInner = Instance.new("Frame")
	ledgerInner.Name = "Inner"
	ledgerInner.BackgroundTransparency = 1
	ledgerInner.Position = UDim2.fromOffset(5, 5)
	ledgerInner.Size = UDim2.new(1, -10, 1, -10)
	ledgerInner.ZIndex = 30
	ledgerInner.Parent = ledgerPanel
	local ledgerInnerCorner = Instance.new("UICorner")
	ledgerInnerCorner.CornerRadius = UDim.new(0, 2)
	ledgerInnerCorner.Parent = ledgerInner
	local ledgerInnerStroke = Instance.new("UIStroke")
	ledgerInnerStroke.Color = CYAN
	ledgerInnerStroke.Thickness = 1
	ledgerInnerStroke.Transparency = 0.65
	ledgerInnerStroke.Parent = ledgerInner

	local function panelLabel(
		parent: Instance,
		text: string,
		position: UDim2,
		size: UDim2,
		font: any,
		textSize: number,
		color: Color3,
		z: number
	): TextLabel
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Position = position
		label.Size = size
		label.Text = text
		label.FontFace = font
		label.TextSize = textSize
		label.TextColor3 = color
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.ZIndex = z
		label.Parent = parent
		return label
	end

	panelLabel(
		ledgerInner,
		MenuData.Ledger.Title,
		UDim2.fromOffset(18, 14),
		UDim2.new(1, -90, 0, 26),
		Theme.Font.Holo,
		20,
		GOLD,
		32
	)
	panelLabel(
		ledgerInner,
		MenuData.Ledger.Subtitle,
		UDim2.fromOffset(18, 40),
		UDim2.new(1, -90, 0, 14),
		Theme.Font.Mono,
		11,
		CYAN,
		32
	)

	local ledgerRows = Instance.new("Frame")
	ledgerRows.Name = "Rows"
	ledgerRows.BackgroundTransparency = 1
	ledgerRows.Position = UDim2.fromOffset(18, 64)
	ledgerRows.Size = UDim2.new(1, -36, 1, -118)
	ledgerRows.ZIndex = 32
	ledgerRows.Parent = ledgerInner
	local rowsLayout = Instance.new("UIListLayout")
	rowsLayout.SortOrder = Enum.SortOrder.LayoutOrder
	rowsLayout.Padding = UDim.new(0, 6)
	rowsLayout.Parent = ledgerRows

	local ledgerValues: { [string]: TextLabel } = {}
	local function addRow(key: string, heading: string, order: number)
		local row = Instance.new("Frame")
		row.Name = "Row_" .. key
		row.BackgroundTransparency = 1
		row.Size = UDim2.new(1, 0, 0, 34)
		row.LayoutOrder = order
		row.ZIndex = 32
		row.Parent = ledgerRows
		panelLabel(row, heading, UDim2.fromOffset(0, 0), UDim2.new(1, 0, 0, 12), Theme.Font.Mono, 10, CYAN, 33)
		local value =
			panelLabel(row, "", UDim2.fromOffset(0, 13), UDim2.new(1, 0, 0, 20), Theme.Font.Heading, 15, PAPER, 33)
		ledgerValues[key] = value
	end
	addRow("Chapter", MenuData.Ledger.Chapter, 1)
	addRow("Checkpoint", MenuData.Ledger.Checkpoint, 2)
	addRow("Marks", MenuData.Ledger.Marks, 3)
	addRow("Gifts", MenuData.Ledger.Gifts, 4)
	addRow("Unlocked", MenuData.Ledger.Unlocked, 5)
	addRow("Saved", MenuData.Ledger.Saved, 6)

	local ledgerClose = UIKit.button({
		parent = ledgerInner,
		name = "LedgerClose",
		text = MenuData.Ledger.Close,
		variant = "ghost",
		size = UDim2.fromOffset(84, Theme.TouchTarget),
		position = UDim2.new(1, -16, 0, 14),
		anchorPoint = Vector2.new(1, 0),
		onActivated = function()
			closeModal()
		end,
	})
	ledgerClose.ZIndex = 34

	local function fillLedger(progress: Progress.SaveData)
		ledgerValues.Chapter.Text = Progress.chapterName(progress.chapter)
		ledgerValues.Checkpoint.Text = Progress.checkpointLabel(progress.checkpoint)
		ledgerValues.Marks.Text = tostring(progress.marks)
		ledgerValues.Gifts.Text = if #progress.gifts > 0
			then table.concat(progress.gifts, ", ")
			else MenuData.Ledger.NoGift
		local names: { string } = {}
		for _, id in progress.unlockedChapters do
			table.insert(names, Progress.chapterName(id))
		end
		ledgerValues.Unlocked.Text = if #names > 0 then table.concat(names, ", ") else MenuData.Ledger.None
		ledgerValues.Saved.Text = if progress.savedAt > 0
			then tostring(os.date("!%d %b %Y %H:%M", progress.savedAt))
			else MenuData.Ledger.NotSaved
	end
	fillLedger(options.progress)

	-- ------------------------------------------------------------ settings panel

	settingsPanel = UIKit.panel({
		parent = gui,
		name = "MenuSettingsPanel",
		style = "paper",
		size = UDim2.fromScale(0.66, 0.88),
		zIndex = 30,
	})
	settingsPanel.Visible = false
	local settingsSize = Instance.new("UISizeConstraint")
	settingsSize.MaxSize = Vector2.new(480, 470)
	settingsSize.MinSize = Vector2.new(280, 320)
	settingsSize.Parent = settingsPanel
	UIKit.padding(settingsPanel, 18)

	panelLabel(
		settingsPanel,
		MenuData.Settings.Title,
		UDim2.fromOffset(18, 14),
		UDim2.new(1, -80, 0, 34),
		Theme.Font.Display,
		30,
		INK,
		32
	)
	panelLabel(
		settingsPanel,
		MenuData.Settings.Subtitle,
		UDim2.fromOffset(20, 46),
		UDim2.new(1, -80, 0, 14),
		Theme.Font.Holo,
		10,
		Palette.Cobalt,
		32
	)

	local settingsClose = UIKit.button({
		parent = settingsPanel,
		name = "SettingsClose",
		text = TextData.Menu.CloseGlyph,
		variant = "primary",
		size = UDim2.fromOffset(40, 40),
		position = UDim2.new(1, -16, 0, 14),
		anchorPoint = Vector2.new(1, 0),
		onActivated = function()
			closeModal()
		end,
	})
	settingsClose.ZIndex = 34

	local settingsBody = Instance.new("Frame")
	settingsBody.Name = "Body"
	settingsBody.BackgroundTransparency = 1
	settingsBody.Position = UDim2.fromOffset(0, 68)
	settingsBody.Size = UDim2.new(1, 0, 1, -68)
	settingsBody.ZIndex = 32
	settingsBody.Parent = settingsPanel
	local settingsLayout = Instance.new("UIListLayout")
	settingsLayout.SortOrder = Enum.SortOrder.LayoutOrder
	settingsLayout.Padding = UDim.new(0, 6)
	settingsLayout.Parent = settingsBody

	local currentSettings: { [string]: number | boolean } = table.clone(SettingsSchema.Defaults)

	local function pushSetting(key: string, value: number | boolean)
		if key == "MusicVolume" or key == "SfxVolume" then
			SoundHooks.syncVolumesFrom(currentSettings)
		end
		task.spawn(function()
			pcall(function()
				Net.SetSetting:InvokeServer(key, value)
			end)
		end)
	end

	local _, setMusic = UIKit.slider({
		parent = settingsBody,
		label = MenuData.Settings.Music,
		value = currentSettings.MusicVolume :: number,
		layoutOrder = 1,
		onChanged = function(value: number)
			currentSettings.MusicVolume = value
			pushSetting("MusicVolume", value)
		end,
	})
	local _, setSfx = UIKit.slider({
		parent = settingsBody,
		label = MenuData.Settings.Effects,
		value = currentSettings.SfxVolume :: number,
		layoutOrder = 2,
		onChanged = function(value: number)
			currentSettings.SfxVolume = value
			pushSetting("SfxVolume", value)
		end,
	})
	local _, setReduceMotion = UIKit.toggle({
		parent = settingsBody,
		label = MenuData.Settings.ReduceMotion,
		value = currentSettings.ReduceMotion == true,
		layoutOrder = 3,
		onChanged = function(value: boolean)
			currentSettings.ReduceMotion = value
			UIKit.setReduceMotion(value)
			pushSetting("ReduceMotion", value)
		end,
	})
	local _, setCameraKick = UIKit.toggle({
		parent = settingsBody,
		label = MenuData.Settings.CameraKick,
		value = currentSettings.CameraKick == true,
		layoutOrder = 4,
		onChanged = function(value: boolean)
			currentSettings.CameraKick = value
			pushSetting("CameraKick", value)
		end,
	})
	local _, setShowHud = UIKit.toggle({
		parent = settingsBody,
		label = MenuData.Settings.ShowHud,
		value = currentSettings.ShowHud == true,
		layoutOrder = 5,
		onChanged = function(value: boolean)
			currentSettings.ShowHud = value
			pushSetting("ShowHud", value)
		end,
	})

	loadSettings = function()
		task.spawn(function()
			local ok, profile = pcall(function()
				return Net.RequestProfile:InvokeServer()
			end)
			if ok and typeof(profile) == "table" and profile.settings then
				currentSettings = SettingsSchema.sanitize(profile.settings)
				setMusic(currentSettings.MusicVolume :: number)
				setSfx(currentSettings.SfxVolume :: number)
				setReduceMotion(currentSettings.ReduceMotion == true)
				setCameraKick(currentSettings.CameraKick == true)
				setShowHud(currentSettings.ShowHud == true)
				UIKit.setReduceMotion(currentSettings.ReduceMotion == true)
				SoundHooks.syncVolumesFrom(currentSettings)
			end
		end)
	end

	closeModal = function()
		modal = nil
		ledgerPanel.Visible = false
		settingsPanel.Visible = false
	end

	-- ------------------------------------------------------------ update + input

	refreshSelection()

	local updateConnection = RunService.RenderStepped:Connect(function(deltaTime: number)
		if destroyed then
			return
		end
		elapsed += deltaTime
		local motion = UIKit.motionEnabled()
		for index, record in records do
			local hot = index == selected or record.hovered
			if hot or not motion or lowTier then
				record.ghost.Visible = false
				record.label.Position = UDim2.fromOffset(40, 0)
			else
				local phase = (elapsed * 0.85 + index * 0.29) % 1
				local flick = phase < 0.14
				record.ghost.Visible = flick
				record.label.Position = if flick then UDim2.fromOffset(38 + index % 2, 0) else UDim2.fromOffset(40, 0)
			end
		end
	end)

	MenuFx.reveal(gui, lowTier, function(): boolean
		return destroyed
	end)

	local inputConnection = UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if destroyed or gameProcessed then
			return
		end
		local key = input.KeyCode
		if modal then
			if key == Enum.KeyCode.Escape or key == Enum.KeyCode.ButtonB or key == Enum.KeyCode.Backspace then
				closeModal()
			end
			return
		end
		if
			key == Enum.KeyCode.Down
			or key == Enum.KeyCode.S
			or key == Enum.KeyCode.DPadDown
			or key == Enum.KeyCode.Right
		then
			moveSelection(1)
		elseif
			key == Enum.KeyCode.Up
			or key == Enum.KeyCode.W
			or key == Enum.KeyCode.DPadUp
			or key == Enum.KeyCode.Left
		then
			moveSelection(-1)
		elseif
			key == Enum.KeyCode.Return
			or key == Enum.KeyCode.KeypadEnter
			or key == Enum.KeyCode.Space
			or key == Enum.KeyCode.ButtonA
		then
			activateIndex(selected)
		end
	end)

	gui.Parent = playerGui

	local screen: MenuUI
	screen = {
		gui = gui,
		setBusy = function(isBusy: boolean, message: string?)
			busy = isBusy
			for _, record in records do
				record.button.Active = not isBusy
			end
			if message then
				quietToken += 1
				quiet.Text = message
				quiet.TextTransparency = 0
			end
		end,
		showQuiet = showQuiet,
		destroy = function()
			if destroyed then
				return
			end
			destroyed = true
			updateConnection:Disconnect()
			inputConnection:Disconnect()
			gui:Destroy()
		end,
	}
	return screen
end

return { new = new }
