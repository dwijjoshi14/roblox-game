--!strict
--[[
	MenuPanels.luau
	The two modal panels of the main menu: THE LEDGER (what the line remembers)
	and SETTINGS (audio and display). Kept apart from MenuUI so the title screen
	module stays small. MenuUI opens and closes them; each panel keeps its own
	close button and the Settings panel saves through Net.SetSetting.
--]]

local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GiftData = require(Shared:WaitForChild("GiftData"))
local InputMap = require(Shared:WaitForChild("InputMap"))
local MenuData = require(Shared:WaitForChild("MenuData"))
local Net = require(Shared:WaitForChild("Net"))
local Palette = require(Shared:WaitForChild("Palette"))
local Progress = require(Shared:WaitForChild("Progress"))
local SettingsSchema = require(Shared:WaitForChild("Settings"))
local Stats = require(Shared:WaitForChild("Stats"))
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
	-- Round 125 WLD-01: keep the hub overlay's board, bench, Retrace and shrine
	-- state on the same save as the Stats panel.
	onProgress: ((Progress.SaveData) -> ())?,
	onPatronPick: ((string) -> ())?,
}

export type Panels = {
	ledgerPanel: Frame,
	settingsPanel: Frame,
	statsPanel: Frame,
	showLedger: () -> (),
	showSettings: () -> (),
	showStats: () -> (),
	choosePatron: (pick: string, onDone: ((boolean, string, string) -> ())?) -> (),
	refreshProgress: (progress: Progress.SaveData) -> (),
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
	-- Round 122 GFT-01: controls list in Settings, including Gift: R / R3.
	local controlsTitle = panelLabel(
		settingsBody,
		TextData.Ui.SectionControls,
		UDim2.fromOffset(0, 0),
		UDim2.new(1, 0, 0, 14),
		Theme.Font.Holo,
		10,
		CYAN,
		32
	)
	controlsTitle.LayoutOrder = 7
	local controlsList = panelLabel(
		settingsBody,
		InputMap.Text.keyboard .. "\n" .. InputMap.Text.gamepad,
		UDim2.fromOffset(0, 0),
		UDim2.new(1, 0, 0, 44),
		Theme.Font.Mono,
		8,
		GOLD,
		32
	)
	controlsList.LayoutOrder = 8
	controlsList.TextWrapped = true
	controlsList.Name = "ControlsList"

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

	-- ------------------------------------------------------------ Stats panel (round 121)
	-- Signal kit sheet: one diamond badge per line, five square pips per line,
	-- gold stroke when the next step is affordable and muted Cold when not.
	-- First tap asks for one confirm tap; the second calls Net.BuyStat with only
	-- the line name. The server validates, spends Marks and returns new levels.
	local StatCopy = TextData.Stats
	local statsState = Progress.sanitize(cleanProgress)
	local armedLine: string? = nil
	local armedAt = 0
	local statBusy = false

	local statsPanel = UIKit.panel({
		parent = gui,
		name = "StatsPanel",
		style = "paper",
		size = UDim2.fromOffset(560, 420),
		zIndex = 30,
	})
	statsPanel.AnchorPoint = Vector2.new(0, 0)
	statsPanel.Visible = false
	UIKit.padding(statsPanel, 4)

	local statsTitle = panelLabel(
		statsPanel,
		StatCopy.Title,
		UDim2.fromOffset(8, 2),
		UDim2.new(0, 120, 0, 16),
		Theme.Font.Holo,
		13,
		GOLD,
		32
	)
	panelLabel(
		statsPanel,
		StatCopy.Subtitle,
		UDim2.fromOffset(8, 17),
		UDim2.new(1, -52, 0, 12),
		Theme.Font.Mono,
		8,
		CYAN,
		32
	)
	local statsMarks =
		panelLabel(statsPanel, "", UDim2.new(1, -52, 0, 2), UDim2.new(0, 190, 0, 16), Theme.Font.Mono, 11, GOLD, 32)
	statsMarks.AnchorPoint = Vector2.new(1, 0)
	statsMarks.TextXAlignment = Enum.TextXAlignment.Right
	statsTitle.Name = "StatsTitle"

	local statsClose = UIKit.button({
		parent = statsPanel,
		name = "StatsClose",
		text = StatCopy.Close,
		variant = "ghost",
		size = UDim2.fromOffset(44, 44),
		position = UDim2.new(1, -4, 0, 0),
		anchorPoint = Vector2.new(1, 0),
		silent = true,
		tone = CYAN,
		onActivated = function()
			SoundHooks.play("UI_Back", 0.6)
			options.onClose()
		end,
	})
	statsClose.ZIndex = 34

	local statsMessage =
		panelLabel(statsPanel, "", UDim2.new(0, 8, 1, -14), UDim2.new(1, -16, 0, 12), Theme.Font.Body, 10, CYAN, 32)
	statsMessage.Name = "StatsMessage"
	local statsHint =
		panelLabel(statsPanel, "", UDim2.new(0, 130, 1, -14), UDim2.new(1, -196, 0, 12), Theme.Font.Mono, 8, CYAN, 32)
	statsHint.Name = "StatsHint"
	statsHint.TextXAlignment = Enum.TextXAlignment.Right

	-- Round 122 GFT-01: Signal panel Patron picker and one gift slot. Free pick,
	-- hub only; the server owns the save and the active gift in trial.
	local GiftCopy = TextData.Gift
	local choosePatron: (string, ((boolean, string, string) -> ())?) -> () = function(
		_pick: string,
		_onDone: ((
			boolean,
			string,
			string
		) -> ())?
	)
	end
	local pickTitle = panelLabel(
		statsPanel,
		GiftCopy.PickLabel,
		UDim2.fromOffset(300, 30),
		UDim2.fromOffset(248, 10),
		Theme.Font.Holo,
		9,
		GOLD,
		32
	)
	pickTitle.Name = "PatronPickTitle"
	local pickRow = Instance.new("Frame")
	pickRow.Name = "PatronPicker"
	pickRow.BackgroundTransparency = 1
	pickRow.BorderSizePixel = 0
	pickRow.Position = UDim2.fromOffset(300, 42)
	pickRow.Size = UDim2.fromOffset(248, 44)
	pickRow.ZIndex = 32
	pickRow.Parent = statsPanel
	local pickButtons: { [string]: TextButton } = {}
	local pickCursor = 0
	for _, pickId in Progress.PatronPickIds do
		local pickName = if pickId == "none"
			then GiftCopy.ButtonNone
			else string.upper(GiftData.PatronNames[pickId] or pickId)
		local width = 50
		local pickIdRef = pickId
		local pickButton = UIKit.button({
			parent = pickRow,
			name = "PickPatron_" .. pickId,
			text = pickName,
			variant = "secondary",
			font = Theme.Font.Mono,
			textSize = 7,
			size = UDim2.fromOffset(width, 44),
			position = UDim2.fromOffset(pickCursor, 0),
			tone = CYAN,
			zIndex = 34,
			onActivated = function()
				choosePatron(pickIdRef)
			end,
		})
		pickButtons[pickId] = pickButton
		pickCursor += width + 4
	end
	local giftSlotTitle = panelLabel(
		statsPanel,
		GiftCopy.SlotLabel,
		UDim2.fromOffset(300, 88),
		UDim2.fromOffset(248, 12),
		Theme.Font.Holo,
		9,
		GOLD,
		32
	)
	giftSlotTitle.Name = "GiftSlotTitle"
	giftSlotTitle.Visible = false
	local giftSlotName =
		panelLabel(statsPanel, "", UDim2.fromOffset(300, 141), UDim2.fromOffset(212, 11), Theme.Font.Mono, 8, GOLD, 32)
	giftSlotName.Name = "GiftSlotName"
	local giftSlotCost =
		panelLabel(statsPanel, "", UDim2.fromOffset(300, 150), UDim2.fromOffset(212, 9), Theme.Font.Mono, 7, GOLD, 32)
	giftSlotCost.Name = "GiftSlotCost"
	local giftSlotSummary =
		panelLabel(statsPanel, "", UDim2.fromOffset(300, 158), UDim2.fromOffset(212, 17), Theme.Font.Mono, 7, CYAN, 32)
	giftSlotSummary.Name = "GiftSlotSummary"
	giftSlotSummary.TextWrapped = true
	-- Round 123 GFT-01 part 2: passives and the real ultimate are readable here.
	local giftSlotPassiveTitle =
		panelLabel(statsPanel, "", UDim2.fromOffset(300, 176), UDim2.fromOffset(212, 9), Theme.Font.Mono, 7, GOLD, 32)
	giftSlotPassiveTitle.Name = "GiftSlotPassiveTitle"
	local giftSlotPassive =
		panelLabel(statsPanel, "", UDim2.fromOffset(300, 185), UDim2.fromOffset(212, 17), Theme.Font.Mono, 7, CYAN, 32)
	giftSlotPassive.Name = "GiftSlotPassive"
	giftSlotPassive.TextWrapped = true
	local giftSlotUltTitle =
		panelLabel(statsPanel, "", UDim2.fromOffset(300, 203), UDim2.fromOffset(212, 9), Theme.Font.Mono, 7, GOLD, 32)
	giftSlotUltTitle.Name = "GiftSlotUltTitle"
	local giftSlotUlt =
		panelLabel(statsPanel, "", UDim2.fromOffset(300, 212), UDim2.fromOffset(212, 17), Theme.Font.Mono, 7, CYAN, 32)
	giftSlotUlt.Name = "GiftSlotUlt"
	giftSlotUlt.TextWrapped = true

	type StatRow = {
		frame: Frame,
		stroke: UIStroke,
		badge: Frame,
		badgeNumber: TextLabel,
		badgeScale: UIScale,
		name: TextLabel,
		effect: TextLabel,
		pips: { Frame },
		button: TextButton,
	}
	local statRows: { [string]: StatRow } = {}

	local function withValues(template: string, values: { [string]: string | number }): string
		return (
			string.gsub(template, "{(%w+)}", function(key: string): string
				local value = values[key]
				return if value ~= nil then tostring(value) else ""
			end)
		)
	end

	local function previewText(line: string, level: number): string
		local cost = Stats.cost(level)
		local preview = Stats.preview(line, level)
		if line == "health" then
			if cost == nil then
				return withValues(
					string.gsub(StatCopy.HealthNow, ">", "->"),
					{ value = string.format("%d", preview.from) }
				)
			end
			return withValues(
				string.gsub(StatCopy.HealthNext, ">", "->"),
				{ from = string.format("%d", preview.from), to = string.format("%d", preview.to) }
			)
		elseif line == "speed" then
			if cost == nil then
				return withValues(
					string.gsub(StatCopy.SpeedNow, ">", "->"),
					{ value = string.format("%.2f", preview.from) }
				)
			end
			return withValues(
				string.gsub(StatCopy.SpeedNext, ">", "->"),
				{ from = string.format("%.2f", preview.from), to = string.format("%.2f", preview.to) }
			)
		end
		if cost == nil then
			return withValues(string.gsub(StatCopy.RecoveryNow, ">", "->"), {
				dodge = string.format("%.2f", preview.from),
				band = string.format("%.2f", preview.bandageFrom),
			})
		end
		return withValues(string.gsub(StatCopy.RecoveryNext, ">", "->"), {
			dodgeFrom = string.format("%.2f", preview.from),
			dodgeTo = string.format("%.2f", preview.to),
			bandFrom = string.format("%.2f", preview.bandageFrom),
			bandTo = string.format("%.2f", preview.bandageTo),
		})
	end

	local function layoutStats()
		-- Round 123: the panel sits below the real top bar, not under it. In the
		-- Studio small phone the ScreenGui origin is y -58, size 378 and the
		-- top bar inset is 58, so the visible area is 320 px tall. GetGuiInset
		-- gives the top bar height in absolute screen pixels; place the sheet at
		-- inset + rect so its top clears the bar and its bottom clears the
		-- 120 px thumb arcs.
		local guiPos = gui.AbsolutePosition
		local inset = GuiService:GetGuiInset()
		local insetX = math.max(0, inset.X)
		local insetTop = math.max(0, inset.Y)
		local visibleH = gui.AbsoluteSize.Y + math.min(0, guiPos.Y)
		local rect = Stats.panelRect(gui.AbsoluteSize.X, visibleH)
		local targetX = rect.x + insetX
		local targetY = rect.y + insetTop
		statsPanel.Position = UDim2.fromOffset(targetX - guiPos.X, targetY - guiPos.Y)
		statsPanel.Size = UDim2.fromOffset(rect.w, rect.h)
		local rowH = 44
		local top = 32
		for index, line in Stats.Lines do
			local row = statRows[line]
			if row then
				row.frame.Position = UDim2.fromOffset(4, top + (index - 1) * (rowH + 2))
				row.frame.Size = UDim2.new(1, -8, 0, rowH)
			end
		end
		-- Round 122 GFT-01: two columns when the panel is at least 500 px wide;
		-- stacked under the three stat rows on portrait phones. The 552 x 190
		-- landscape phone sheet keeps the stat rows in the left column and fits
		-- a 2 x 2 Patron picker plus the gift slot in the right 176 px column.
		local wide = rect.w >= 500
		local contentW = rect.w - 8
		if wide then
			-- Landscape phone 552 x 184: left stat rows, right 212 px gift
			-- column. Picker is one 44 px row below the close X; every passive
			-- and the real ultimate stay inside the panel above the thumb arcs.
			local rightW = 212
			local leftW = contentW - 4 - 6 - rightW - 4
			for index, line in Stats.Lines do
				local row = statRows[line]
				if row then
					row.frame.Position = UDim2.fromOffset(4, top + (index - 1) * (rowH + 2))
					row.frame.Size = UDim2.fromOffset(leftW, rowH)
				end
			end
			local rightX = 4 + leftW + 6
			pickTitle.Position = UDim2.fromOffset(rightX, 24)
			pickTitle.Size = UDim2.fromOffset(rightW - 56, 10)
			pickRow.Position = UDim2.fromOffset(rightX, 44)
			pickRow.Size = UDim2.fromOffset(rightW, 44)
			local bw = math.floor((rightW - 12) / 4)
			for index, pickId in Progress.PatronPickIds do
				local pickButton = pickButtons[pickId]
				if pickButton then
					pickButton.Position = UDim2.fromOffset((index - 1) * (bw + 4), 0)
					pickButton.Size = UDim2.fromOffset(bw, 44)
				end
			end
			giftSlotName.Position = UDim2.fromOffset(rightX, 89)
			giftSlotName.Size = UDim2.fromOffset(rightW, 11)
			giftSlotCost.Position = UDim2.fromOffset(rightX, 99)
			giftSlotCost.Size = UDim2.fromOffset(rightW, 9)
			giftSlotSummary.Position = UDim2.fromOffset(rightX, 108)
			giftSlotSummary.Size = UDim2.fromOffset(rightW, 17)
			giftSlotPassiveTitle.Position = UDim2.fromOffset(rightX, 126)
			giftSlotPassiveTitle.Size = UDim2.fromOffset(rightW, 9)
			giftSlotPassive.Position = UDim2.fromOffset(rightX, 135)
			giftSlotPassive.Size = UDim2.fromOffset(rightW, 17)
			giftSlotUltTitle.Position = UDim2.fromOffset(rightX, 153)
			giftSlotUltTitle.Size = UDim2.fromOffset(rightW, 9)
			giftSlotUlt.Position = UDim2.fromOffset(rightX, 162)
			giftSlotUlt.Size = UDim2.fromOffset(rightW, 17)
			statsMessage.Position = UDim2.new(0, 4, 1, -14)
			statsMessage.Size = UDim2.fromOffset(leftW - 8, 12)
			statsHint.Position = UDim2.new(0, leftW - 136, 1, -14)
			statsHint.Size = UDim2.fromOffset(132, 12)
		else
			local rightX = 4
			local rightW = contentW - 8
			local rightY = 174
			pickTitle.Position = UDim2.fromOffset(rightX, rightY)
			pickTitle.Size = UDim2.fromOffset(rightW, 10)
			pickRow.Position = UDim2.fromOffset(rightX, rightY + 12)
			pickRow.Size = UDim2.fromOffset(rightW, 44)
			local bw = math.floor((rightW - 12) / 4)
			for index, pickId in Progress.PatronPickIds do
				local pickButton = pickButtons[pickId]
				if pickButton then
					pickButton.Position = UDim2.fromOffset((index - 1) * (bw + 4), 0)
					pickButton.Size = UDim2.fromOffset(bw, 44)
				end
			end
			giftSlotName.Position = UDim2.fromOffset(rightX, rightY + 58)
			giftSlotName.Size = UDim2.fromOffset(rightW, 12)
			giftSlotCost.Position = UDim2.fromOffset(rightX, rightY + 70)
			giftSlotCost.Size = UDim2.fromOffset(rightW, 10)
			giftSlotSummary.Position = UDim2.fromOffset(rightX, rightY + 81)
			giftSlotSummary.Size = UDim2.fromOffset(rightW, 24)
			giftSlotPassiveTitle.Position = UDim2.fromOffset(rightX, rightY + 107)
			giftSlotPassiveTitle.Size = UDim2.fromOffset(rightW, 10)
			giftSlotPassive.Position = UDim2.fromOffset(rightX, rightY + 118)
			giftSlotPassive.Size = UDim2.fromOffset(rightW, 24)
			giftSlotUltTitle.Position = UDim2.fromOffset(rightX, rightY + 144)
			giftSlotUltTitle.Size = UDim2.fromOffset(rightW, 10)
			giftSlotUlt.Position = UDim2.fromOffset(rightX, rightY + 155)
			giftSlotUlt.Size = UDim2.fromOffset(rightW, 24)
			statsMessage.Position = UDim2.new(0, 8, 1, -14)
			statsMessage.Size = UDim2.new(1, -16, 0, 12)
			statsHint.Position = UDim2.new(0, 130, 1, -14)
			statsHint.Size = UDim2.new(1, -196, 0, 12)
		end
	end

	local function refreshGiftSlot()
		local active = GiftData.activeFor(statsState.patronPick)
		local passive = GiftData.passiveFor(statsState.patronPick)
		local ultimate = GiftData.ultimateFor(statsState.patronPick)
		if active ~= nil then
			giftSlotName.Text = active.name .. "  //  " .. (GiftData.PatronNames[active.patron] or active.patron)
			giftSlotSummary.Text = active.summary
			local costLine = string.gsub(GiftCopy.CostLine, "{cost}", tostring(active.cost))
			giftSlotCost.Text = string.gsub(costLine, "{cooldown}", tostring(active.cooldown))
		else
			giftSlotName.Text = GiftCopy.SlotLabel .. "  //  " .. GiftCopy.ButtonNone
			giftSlotSummary.Text = GiftCopy.PickNone
			giftSlotCost.Text = ""
		end
		if active ~= nil and passive ~= nil then
			local title = string.gsub(GiftCopy.PassiveTag, "{name}", passive.name)
			giftSlotPassiveTitle.Text = title
			giftSlotPassive.Text = passive.summary
			giftSlotPassiveTitle.Visible = true
			giftSlotPassive.Visible = true
		else
			giftSlotPassiveTitle.Visible = false
			giftSlotPassive.Visible = false
		end
		if active ~= nil and ultimate ~= nil and ultimate.fromTable == true then
			local title = string.gsub(GiftCopy.UltimateTag, "{name}", ultimate.name)
			title = string.gsub(title, "{cost}", tostring(ultimate.cost))
			giftSlotUltTitle.Text = title
			giftSlotUlt.Text = ultimate.summary
			giftSlotUltTitle.Visible = true
			giftSlotUlt.Visible = true
		else
			giftSlotUltTitle.Visible = false
			giftSlotUlt.Visible = false
		end
		for id, pickButton in pickButtons do
			local selected = id == statsState.patronPick
			pickButton.BackgroundColor3 = if selected then GOLD else Palette.Enamel
			pickButton.BackgroundTransparency = if selected then 0 else 0.08
			pickButton.TextColor3 = if selected then Palette.Night else CYAN
			local outline = pickButton:FindFirstChildOfClass("UIStroke")
			if outline then
				outline.Color = if selected then GOLD else CYAN
				outline.Transparency = if selected then 0 else 0.45
			end
		end
	end

	local function refreshStats(pulseLine: string?, pulseLevel: number?)
		statsMarks.Text = string.gsub(StatCopy.Marks, "{marks}", tostring(statsState.marks))
		for _, line in Stats.Lines do
			local row = statRows[line]
			if row then
				local level = statsState.stats[line]
				local cost = Stats.cost(level)
				local affordable = Stats.canBuy(statsState.marks, level)
				row.badgeNumber.Text = tostring(level)
				row.effect.Text = previewText(line, level)
				if cost ~= nil and affordable then
					row.stroke.Color = GOLD
					row.stroke.Transparency = 0.15
				else
					row.stroke.Color = CYAN
					row.stroke.Transparency = 0.65
				end
				for index, pip in row.pips do
					local on = index <= level
					pip.BackgroundColor3 = if on then GOLD else Palette.Night
					pip.BackgroundTransparency = if on then 0.05 else 0.5
					local pipStroke = pip:FindFirstChildOfClass("UIStroke")
					if pipStroke then
						pipStroke.Color = if on then GOLD else CYAN
						pipStroke.Transparency = if on then 0.2 else 0.65
					end
				end
				if cost == nil then
					row.button.Text = StatCopy.Max
					row.button.TextColor3 = CYAN
				elseif armedLine == line then
					row.button.Text = string.gsub(StatCopy.Confirm, "{cost}", tostring(cost))
					row.button.TextColor3 = GOLD
				elseif affordable then
					row.button.Text = string.gsub(StatCopy.Buy, "{cost}", tostring(cost))
					row.button.TextColor3 = GOLD
				else
					row.button.Text = string.gsub(StatCopy.Buy, "{cost}", tostring(cost))
					row.button.TextColor3 = CYAN
				end
				if pulseLine == line and pulseLevel ~= nil then
					local pipNode = row.pips[pulseLevel]
					if pipNode then
						local pulse = Instance.new("Frame")
						pulse.Name = "PipPulse"
						pulse.AnchorPoint = Vector2.new(0.5, 0.5)
						pulse.Position = UDim2.fromScale(0.5, 0.5)
						pulse.Size = UDim2.fromScale(1, 1)
						pulse.BackgroundColor3 = GOLD
						pulse.BackgroundTransparency = 0.1
						pulse.BorderSizePixel = 0
						pulse.ZIndex = 40
						UIKit.corner(pulse, 2)
						pulse.Parent = pipNode
						UIKit.tween(pulse, Theme.Motion.Slow, {
							Size = UDim2.fromScale(2.4, 2.4),
							BackgroundTransparency = 1,
						})
						task.delay(Theme.Motion.Slow + 0.05, function()
							pulse:Destroy()
						end)
					end
					row.badgeScale.Scale = 1.35
					UIKit.tween(row.badgeScale, Theme.Motion.Slow, { Scale = 1 })
				end
			end
		end
		statsHint.Text = if armedLine ~= nil then "Tap again to confirm" else ""
		refreshGiftSlot()
	end

	choosePatron = function(pick: string, onDone: ((boolean, string, string) -> ())?)
		if statBusy then
			if onDone then
				onDone(false, "busy", statsState.patronPick)
			end
			return
		end
		statBusy = true
		statsMessage.Text = ""
		task.spawn(function()
			local ok, result = pcall(function()
				return Net.PickPatron:InvokeServer(pick)
			end)
			statBusy = false
			if ok and typeof(result) == "table" then
				local data = result :: any
				if data.ok == true then
					if typeof(data.patronPick) == "string" then
						statsState.patronPick = data.patronPick
					end
					statsState.marks = if typeof(data.marks) == "number" then data.marks else statsState.marks
					if statsState.patronPick == "none" then
						statsMessage.Text = GiftCopy.PickCleared
					else
						local picked = GiftData.PatronNames[statsState.patronPick] or statsState.patronPick
						statsMessage.Text = string.gsub(GiftCopy.PickSaved, "{name}", picked)
					end
					refreshStats()
					options.onRefresh()
					-- Round 125 WLD-01: one pick updates the shrines and the bench too.
					if options.onProgress then
						options.onProgress(statsState)
					end
					if options.onPatronPick then
						options.onPatronPick(statsState.patronPick)
					end
					if onDone then
						onDone(true, "", statsState.patronPick)
					end
					return
				end
				local reason = if typeof(data.reason) == "string" then data.reason else "patron"
				if reason == "trial" then
					statsMessage.Text = GiftCopy.PickTrial
				else
					statsMessage.Text = GiftCopy.PickFailed
				end
				refreshStats()
				if onDone then
					onDone(false, reason, statsState.patronPick)
				end
			else
				statsMessage.Text = GiftCopy.PickFailed
				refreshStats()
				if onDone then
					onDone(false, "request", statsState.patronPick)
				end
			end
		end)
	end

	local function buyStat(line: string)
		if statBusy then
			return
		end
		statBusy = true
		statsMessage.Text = ""
		task.spawn(function()
			local ok, result = pcall(function()
				return Net.BuyStat:InvokeServer(line)
			end)
			statBusy = false
			if ok and typeof(result) == "table" then
				local data = result :: any
				if data.ok == true then
					local oldLevel = statsState.stats[line]
					statsState.stats = Stats.sanitize(data.stats)
					statsState.marks = if typeof(data.marks) == "number" then data.marks else statsState.marks
					refreshStats(line, oldLevel + 1)
					options.onRefresh()
					-- Round 125 WLD-01: the bench reads the new Marks at once.
					if options.onProgress then
						options.onProgress(statsState)
					end
					return
				end
				statsMessage.Text = if data.reason == "max" then StatCopy.Highest else StatCopy.NotEnough
				refreshStats()
			else
				statsMessage.Text = StatCopy.NotEnough
				refreshStats()
			end
		end)
	end

	for index, line in Stats.Lines do
		local row = Instance.new("Frame")
		row.Name = "StatRow_" .. line
		row.BackgroundColor3 = Palette.Night
		row.BackgroundTransparency = 0.25
		row.BorderSizePixel = 0
		row.ZIndex = 32
		row.Parent = statsPanel
		UIKit.corner(row, Theme.Radius.Panel)
		local rowStroke = UIKit.stroke(row, Theme.StrokeWidth, GOLD, 0.15)

		local badgeHolder = Instance.new("Frame")
		badgeHolder.Name = "Badge"
		badgeHolder.BackgroundTransparency = 1
		badgeHolder.Position = UDim2.fromOffset(4, 2)
		badgeHolder.Size = UDim2.fromOffset(40, 40)
		badgeHolder.ZIndex = 33
		badgeHolder.Parent = row
		local badge = Instance.new("Frame")
		badge.Name = "Diamond"
		badge.AnchorPoint = Vector2.new(0.5, 0.5)
		badge.Position = UDim2.fromScale(0.5, 0.5)
		badge.Size = UDim2.fromOffset(24, 24)
		badge.Rotation = 45
		badge.BackgroundColor3 = Palette.Night
		badge.BackgroundTransparency = 0.04
		badge.BorderSizePixel = 0
		badge.ZIndex = 34
		badge.Parent = badgeHolder
		UIKit.corner(badge, Theme.Radius.Small)
		UIKit.stroke(badge, Theme.StrokeWidth, GOLD, 0.12)
		local badgeScale = Instance.new("UIScale")
		badgeScale.Parent = badgeHolder
		local badgeNumber = Instance.new("TextLabel")
		badgeNumber.Name = "Level"
		badgeNumber.BackgroundTransparency = 1
		badgeNumber.Size = UDim2.fromOffset(40, 40)
		badgeNumber.Position = UDim2.fromOffset(0, 0)
		badgeNumber.Text = "0"
		badgeNumber.FontFace = Theme.Font.Mono
		badgeNumber.TextSize = 12
		badgeNumber.TextColor3 = GOLD
		badgeNumber.TextXAlignment = Enum.TextXAlignment.Center
		badgeNumber.TextYAlignment = Enum.TextYAlignment.Center
		badgeNumber.ZIndex = 36
		badgeNumber.Parent = badgeHolder

		local name = ""
		if line == "health" then
			name = StatCopy.Health
		elseif line == "speed" then
			name = StatCopy.Speed
		else
			name = StatCopy.Recovery
		end
		local nameLabel =
			panelLabel(row, name, UDim2.fromOffset(46, 2), UDim2.new(1, -230, 0, 14), Theme.Font.Holo, 11, GOLD, 33)
		local effectLabel =
			panelLabel(row, "", UDim2.fromOffset(46, 17), UDim2.new(1, -230, 0, 22), Theme.Font.Mono, 8, CYAN, 33)
		effectLabel.TextWrapped = true

		local pipRow = Instance.new("Frame")
		pipRow.Name = "StatPips_" .. line
		pipRow.BackgroundTransparency = 1
		pipRow.AnchorPoint = Vector2.new(1, 0)
		pipRow.Position = UDim2.new(1, -116, 0, 16)
		pipRow.Size = UDim2.fromOffset(66, 12)
		pipRow.ZIndex = 33
		pipRow.Parent = row
		local pips: { Frame } = {}
		for pipIndex = 1, Stats.MaxLevel do
			local pip = Instance.new("Frame")
			pip.Name = `Pip{pipIndex}`
			pip.Size = UDim2.fromOffset(10, 10)
			pip.Position = UDim2.fromOffset((pipIndex - 1) * 14, 1)
			pip.BackgroundColor3 = Palette.Night
			pip.BackgroundTransparency = 0.5
			pip.BorderSizePixel = 0
			pip.ZIndex = 34
			pip.Parent = pipRow
			UIKit.corner(pip, 2)
			UIKit.stroke(pip, 1, CYAN, 0.65)
			table.insert(pips, pip)
		end

		local lineRef = line
		local button = UIKit.button({
			parent = row,
			name = "Buy_" .. line,
			text = "",
			size = UDim2.fromOffset(104, 44),
			position = UDim2.new(1, -4, 0, 0),
			anchorPoint = Vector2.new(1, 0),
			variant = "secondary",
			font = Theme.Font.Mono,
			textSize = 10,
			tone = GOLD,
			zIndex = 34,
			onActivated = function()
				if statBusy then
					return
				end
				if Stats.cost(statsState.stats[lineRef]) == nil then
					statsMessage.Text = StatCopy.Highest
					return
				end
				if armedLine == lineRef and os.clock() - armedAt <= 4 then
					armedLine = nil
					buyStat(lineRef)
					refreshStats()
					return
				end
				SoundHooks.play("UI_Click", 0.5)
				armedLine = lineRef
				armedAt = os.clock()
				statsMessage.Text = ""
				refreshStats()
			end,
		})

		statRows[line] = {
			frame = row,
			stroke = rowStroke,
			badge = badge,
			badgeNumber = badgeNumber,
			badgeScale = badgeScale,
			name = nameLabel,
			effect = effectLabel,
			pips = pips,
			button = button,
		}
		local _ = index
	end

	refreshStats()
	layoutStats()
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutStats)

	local panels: Panels = {
		ledgerPanel = ledgerPanel,
		settingsPanel = settingsPanel,
		statsPanel = statsPanel,
		showLedger = function()
			ledgerPanel.Visible = true
		end,
		showSettings = function()
			settingsPanel.Visible = true
			loadSettings()
		end,
		showStats = function()
			armedLine = nil
			statsMessage.Text = ""
			statsState = Progress.sanitize(statsState)
			layoutStats()
			refreshStats()
			statsPanel.Visible = true
		end,
		choosePatron = function(pick: string, onDone: ((boolean, string, string) -> ())?)
			choosePatron(pick, onDone)
		end,
		refreshProgress = function(nextProgress: Progress.SaveData)
			local clean = Progress.sanitize(nextProgress)
			statsState.patronPick = clean.patronPick
			statsState.marks = clean.marks
			statsState.stats = clean.stats
			refreshStats()
		end,
		close = function()
			ledgerPanel.Visible = false
			settingsPanel.Visible = false
			statsPanel.Visible = false
			armedLine = nil
		end,
	}
	return panels
end

return { new = new }
