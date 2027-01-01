--!strict
--[[
	MenuPanels.luau
	The two modal panels of the main menu: THE LEDGER (what the line remembers)
	and SETTINGS (audio and display). Kept apart from MenuUI so the title screen
	module stays small. MenuUI opens and closes them; each panel keeps its own
	close button and the Settings panel saves through Net.SetSetting.
--]]

local UserInputService = game:GetService("UserInputService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local MenuData = require(Shared:WaitForChild("MenuData"))
local Net = require(Shared:WaitForChild("Net"))
local Palette = require(Shared:WaitForChild("Palette"))
local Progress = require(Shared:WaitForChild("Progress"))
local SettingsSchema = require(Shared:WaitForChild("Settings"))
local TextData = require(Shared:WaitForChild("TextData"))
local Theme = require(Shared:WaitForChild("Theme"))
local UIKit = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UIKit"))
local SoundHooks = require(script.Parent.Parent:WaitForChild("Audio"):WaitForChild("SoundHooks"))

local GOLD = Palette.Gold
local CYAN = Palette.Cold
local PAPER = Palette.Gold

export type Options = {
	gui: ScreenGui,
	progress: Progress.SaveData,
	onClose: () -> (),
	onRefresh: () -> (),
}

export type Panels = {
	ledgerPanel: Frame,
	settingsPanel: Frame,
	showLedger: () -> (),
	showSettings: () -> (),
	close: () -> (),
}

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

local function new(options: Options): Panels
	local gui = options.gui
	local cleanProgress = options.progress

	-- ------------------------------------------------------------ ledger panel

	local ledgerPanel = Instance.new("Frame")
	ledgerPanel.Name = "LedgerPanel"
	ledgerPanel.AnchorPoint = Vector2.new(0.5, 0.5)
	ledgerPanel.Position = UDim2.fromScale(0.5, 0.5)
	ledgerPanel.Size = UDim2.fromScale(0.66, 0.84)
	ledgerPanel.BackgroundColor3 = Palette.Enamel
	ledgerPanel.BackgroundTransparency = 0.03
	ledgerPanel.BorderSizePixel = 0
	ledgerPanel.Visible = false
	ledgerPanel.ZIndex = 30
	ledgerPanel.Parent = gui
	local ledgerSize = Instance.new("UISizeConstraint")
	ledgerSize.MaxSize = Vector2.new(520, 520)
	ledgerSize.MinSize = Vector2.new(280, 300)
	ledgerSize.Parent = ledgerPanel
	local ledgerCorner = Instance.new("UICorner")
	ledgerCorner.CornerRadius = UDim.new(0, Theme.Radius.Panel)
	ledgerCorner.Parent = ledgerPanel
	local ledgerStroke = Instance.new("UIStroke")
	ledgerStroke.Color = GOLD
	ledgerStroke.Thickness = Theme.StrokeWidth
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
	ledgerInnerCorner.CornerRadius = UDim.new(0, Theme.Radius.Small)
	ledgerInnerCorner.Parent = ledgerInner
	local ledgerInnerStroke = Instance.new("UIStroke")
	ledgerInnerStroke.Color = CYAN
	ledgerInnerStroke.Thickness = Theme.StrokeWidth
	ledgerInnerStroke.Transparency = 0.65
	ledgerInnerStroke.Parent = ledgerInner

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
		silent = true,
		onActivated = function()
			SoundHooks.play("UI_Back", 0.6)
			options.onClose()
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
	fillLedger(cleanProgress)

	-- ------------------------------------------------------------ settings panel

	local settingsPanel = UIKit.panel({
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
		GOLD,
		32
	)
	panelLabel(
		settingsPanel,
		MenuData.Settings.Subtitle,
		UDim2.fromOffset(20, 46),
		UDim2.new(1, -80, 0, 14),
		Theme.Font.Holo,
		10,
		CYAN,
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
		silent = true,
		onActivated = function()
			SoundHooks.play("UI_Back", 0.6)
			options.onClose()
		end,
	})
	settingsClose.ZIndex = 34

	local settingsBody = Instance.new("ScrollingFrame")
	settingsBody.Name = "Body"
	settingsBody.BackgroundTransparency = 1
	settingsBody.BorderSizePixel = 0
	settingsBody.Position = UDim2.fromOffset(0, 68)
	settingsBody.Size = UDim2.new(1, 0, 1, -68)
	settingsBody.CanvasSize = UDim2.new(0, 0, 0, 0)
	settingsBody.AutomaticCanvasSize = Enum.AutomaticSize.Y
	settingsBody.ScrollBarThickness = 3
	settingsBody.ScrollBarImageColor3 = CYAN
	settingsBody.ZIndex = 32
	settingsBody.Parent = settingsPanel
	local settingsLayout = Instance.new("UIListLayout")
	settingsLayout.SortOrder = Enum.SortOrder.LayoutOrder
	settingsLayout.Padding = UDim.new(0, 6)
	settingsLayout.Parent = settingsBody

	local isPhone = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local currentSettings: { [string]: any } = table.clone(SettingsSchema.Defaults)

	local function pushSetting(key: string, value: any)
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
	-- Round 118 UI-01: Effects Quality, three levels, default resolved by device.
	local _, setEffectsQuality = UIKit.segmented({
		parent = settingsBody,
		label = MenuData.Settings.EffectsQuality,
		options = {
			{ value = "low", label = MenuData.Settings.QualityLow },
			{ value = "medium", label = MenuData.Settings.QualityMedium },
			{ value = "high", label = MenuData.Settings.QualityHigh },
		},
		value = SettingsSchema.resolveEffectsQuality(currentSettings.EffectsQuality, isPhone),
		layoutOrder = 3,
		onChanged = function(value: string)
			currentSettings.EffectsQuality = value
			pushSetting("EffectsQuality", value)
		end,
	})
	local _, setReduceMotion = UIKit.toggle({
		parent = settingsBody,
		label = MenuData.Settings.ReduceMotion,
		value = currentSettings.ReduceMotion == true,
		layoutOrder = 4,
		onChanged = function(value: boolean)
			currentSettings.ReduceMotion = value
			UIKit.setReduceMotion(value)
			pushSetting("ReduceMotion", value)
			options.onRefresh()
		end,
	})
	local _, setCameraKick = UIKit.toggle({
		parent = settingsBody,
		label = MenuData.Settings.CameraKick,
		value = currentSettings.CameraKick == true,
		layoutOrder = 5,
		onChanged = function(value: boolean)
			currentSettings.CameraKick = value
			pushSetting("CameraKick", value)
		end,
	})
	local _, setShowHud = UIKit.toggle({
		parent = settingsBody,
		label = MenuData.Settings.ShowHud,
		value = currentSettings.ShowHud == true,
		layoutOrder = 6,
		onChanged = function(value: boolean)
			currentSettings.ShowHud = value
			pushSetting("ShowHud", value)
		end,
	})

	local function loadSettings()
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
				setEffectsQuality(SettingsSchema.resolveEffectsQuality(currentSettings.EffectsQuality, isPhone))
				UIKit.setReduceMotion(currentSettings.ReduceMotion == true)
				SoundHooks.syncVolumesFrom(currentSettings)
				options.onRefresh()
			end
		end)
	end

	local panels: Panels = {
		ledgerPanel = ledgerPanel,
		settingsPanel = settingsPanel,
		showLedger = function()
			ledgerPanel.Visible = true
		end,
		showSettings = function()
			settingsPanel.Visible = true
			loadSettings()
		end,
		close = function()
			ledgerPanel.Visible = false
			settingsPanel.Visible = false
		end,
	}
	return panels
end

return { new = new }
