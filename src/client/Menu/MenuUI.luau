--!strict
--[[
	MenuUI.luau
	The main menu on top of the live 3D harbour scene: a cinematic title screen.

	Layout: the MERIDIAN wordmark sits large and centred at the top, set in wide
	tracking with a thin gold rule and the tagline under it (MenuSky). Behind it a
	faint constellation draws across the sky with one gold accent star and one gold
	line. A small Watcher eye watches from far off and blinks; dust motes drift; a
	glint passes along the gold rule. The harbour, train, rain and ghost train stay
	alive in the 3D scene behind the UI.

	The buttons sit low and centred. One clear primary (CONTINUE with a save, else
	ENTER THE LINE), then quieter, smaller secondary actions (THE LEDGER, SETTINGS,
	and ENTER THE LINE when a save exists) built by MenuButtons. Save state (best
	clear time, clears, marks) shows as small typeset data above the primary button.
	The Ledger and Settings modals live in MenuPanels.

	Input: mouse, touch (Activated), keyboard (arrows or WASD + Enter or Space) and
	gamepad (D-pad or A, B to close a panel). Every button is Theme.TouchTarget or
	taller. Reduce Motion turns every reveal and drift off.

	Everything is built in code with UIKit and Palette. No images, no asset ids.
--]]

local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Ease = require(Shared:WaitForChild("Ease"))
local HubLogic = require(Shared:WaitForChild("HubLogic"))
local InputMap = require(Shared:WaitForChild("InputMap"))
local MenuData = require(Shared:WaitForChild("MenuData"))
local Net = require(Shared:WaitForChild("Net"))
local Palette = require(Shared:WaitForChild("Palette"))
local BuildInfo = require(Shared:WaitForChild("BuildInfo"))
local Progress = require(Shared:WaitForChild("Progress"))
local TextData = require(Shared:WaitForChild("TextData"))
local Theme = require(Shared:WaitForChild("Theme"))

local function fill(template: string, values: { [string]: string | number }): string
	return (
		string.gsub(template, "{(%w+)}", function(key: string): string
			local value = values[key]
			return if value ~= nil then tostring(value) else "{" .. key .. "}"
		end)
	)
end

local MenuButtons = require(script.Parent:WaitForChild("MenuButtons"))
local MenuFx = require(script.Parent:WaitForChild("MenuFx"))
local MenuPanels = require(script.Parent:WaitForChild("MenuPanels"))
local MenuSky = require(script.Parent:WaitForChild("MenuSky"))
local HubUI = require(script.Parent:WaitForChild("HubUI"))
local UIKit = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UIKit"))

local GOLD = Palette.Gold
local CYAN = Palette.Cold
local PAPER = Palette.Gold

export type Options = {
	hasSave: boolean,
	fallback: boolean,
	progress: Progress.SaveData,
	watcherLine: string?,
	trialThreeOpen: boolean?,
	onEnter: () -> (),
	onContinue: () -> (),
	onStartTrial: (trialId: string) -> (),
}

export type MenuUI = {
	gui: ScreenGui,
	setBusy: (busy: boolean, message: string?) -> (),
	showQuiet: (message: string) -> (),
	setHubStatus: (message: string) -> (),
	destroy: () -> (),
}

local function new(options: Options): MenuUI
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	-- Touch only devices drop the heavy motion and keep the composition readable.
	local lowTier = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local cleanProgress = Progress.sanitize(options.progress)
	local currentProgress = cleanProgress

	local gui = Instance.new("ScreenGui")
	gui.Name = "MenuGui"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 40
	-- Respect the safe area on notched phones. Older clients keep the default.
	pcall(function()
		gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
		gui.ClipToDeviceSafeArea = true
	end)
	gui.Parent = playerGui
	local viewport = gui.AbsoluteSize
	local width = math.max(1, viewport.X)
	local height = math.max(1, viewport.Y)

	local modal: string? = nil
	local elapsed = 0
	local destroyed = false
	local menuBusy = false

	-- The whole menu sits in one CanvasGroup so it can ease in as one piece.
	local stage = Instance.new("CanvasGroup")
	stage.Name = "Stage"
	stage.Size = UDim2.fromScale(1, 1)
	stage.BackgroundTransparency = 1
	stage.BorderSizePixel = 0
	stage.GroupTransparency = 1
	stage.ZIndex = 1
	stage.Parent = gui

	-- Sky, constellation, motes, Watcher eye and the centred wordmark block.
	local sky = MenuSky.build(stage, lowTier)

	-- ------------------------------------------------------------ footer: save state, primary, secondary

	local panel = Instance.new("Frame")
	panel.Name = "MenuPanel"
	panel.AnchorPoint = Vector2.new(0.5, 1)
	panel.BackgroundTransparency = 1
	panel.BorderSizePixel = 0
	panel.ZIndex = 6
	panel.Parent = stage
	local panelLayout = Instance.new("UIListLayout")
	panelLayout.FillDirection = Enum.FillDirection.Vertical
	panelLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	panelLayout.SortOrder = Enum.SortOrder.LayoutOrder
	panelLayout.Padding = UDim.new(0, 10)
	panelLayout.Parent = panel

	local boardHeader = Instance.new("TextLabel")
	boardHeader.Name = "BoardHeader"
	boardHeader.LayoutOrder = 1
	boardHeader.BackgroundTransparency = 1
	-- Round 45: auto width with side padding so the compact layout can put the
	-- same dark pill behind this line that round 44 gave the save strip. The
	-- cyan DEPARTURES line sat straight on the bright wet floor at ~3.5
	-- contrast on phones. Desktop keeps the clear line, same centre.
	boardHeader.Size = UDim2.new(0, 0, 0, 14)
	boardHeader.AutomaticSize = Enum.AutomaticSize.X
	local boardPadding = Instance.new("UIPadding")
	boardPadding.PaddingLeft = UDim.new(0, 6)
	boardPadding.PaddingRight = UDim.new(0, 6)
	boardPadding.Parent = boardHeader
	local boardPill = Instance.new("UICorner")
	boardPill.CornerRadius = UDim.new(1, 0)
	boardPill.Parent = boardHeader
	boardHeader.Text = fill(MenuData.Menu.BoardHeader, {
		station = MenuData.Menu.Sign.Name,
		time = MenuData.Menu.Sign.Time,
	})
	boardHeader.FontFace = Theme.Font.Mono
	boardHeader.TextSize = 12
	boardHeader.TextColor3 = CYAN
	boardHeader.TextTransparency = 0
	boardHeader.TextXAlignment = Enum.TextXAlignment.Center
	boardHeader.ZIndex = 12
	boardHeader.Parent = panel

	-- Small typeset save data: best clear time, clears and Marks (the purse).
	local saveStrip = Instance.new("Frame")
	saveStrip.Name = "SaveStrip"
	saveStrip.LayoutOrder = 2
	saveStrip.BackgroundTransparency = 1
	saveStrip.BorderSizePixel = 0
	saveStrip.Size = UDim2.new(0, 0, 0, 18)
	saveStrip.AutomaticSize = Enum.AutomaticSize.X
	saveStrip.ZIndex = 12
	saveStrip.Parent = panel
	local saveLayout = Instance.new("UIListLayout")
	saveLayout.FillDirection = Enum.FillDirection.Horizontal
	saveLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	saveLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	saveLayout.SortOrder = Enum.SortOrder.LayoutOrder
	saveLayout.Padding = UDim.new(0, 8)
	saveLayout.Parent = saveStrip
	-- Round 44: the compact phone strip gets a subtle dark pill behind the text,
	-- because the wet floor now draws behind it. Desktop keeps the clear strip.
	local savePadding = Instance.new("UIPadding")
	savePadding.Parent = saveStrip
	local savePill = Instance.new("UICorner")
	savePill.CornerRadius = UDim.new(1, 0)
	savePill.Parent = saveStrip

	local saveCells: { string } = {}
	if options.hasSave then
		local bestText = ""
		local clearsText = ""
		for _, row in HubLogic.boardRows(cleanProgress, true) do
			if row.key == "trialOneBest" then
				bestText = row.text
			elseif row.key == "trialOneCleared" then
				clearsText = row.text
			end
		end
		saveCells = {
			bestText,
			clearsText,
			MenuData.Ledger.Marks .. "  " .. tostring(cleanProgress.marks),
		}
	end
	local saveCellLabels: { TextLabel? } = {}
	for index, text in saveCells do
		if index > 1 then
			local dot = Instance.new("Frame")
			dot.Name = "Dot" .. index
			dot.LayoutOrder = index * 2 - 1
			dot.Size = UDim2.fromOffset(3, 3)
			dot.BackgroundColor3 = GOLD
			dot.BackgroundTransparency = 0.2
			dot.BorderSizePixel = 0
			dot.ZIndex = 12
			dot.Parent = saveStrip
			local dotCorner = Instance.new("UICorner")
			dotCorner.CornerRadius = UDim.new(1, 0)
			dotCorner.Parent = dot
		end
		local cell = Instance.new("TextLabel")
		cell.Name = "SaveCell" .. index
		cell.LayoutOrder = index * 2
		cell.BackgroundTransparency = 1
		cell.Size = UDim2.new(0, 0, 0, 18)
		cell.AutomaticSize = Enum.AutomaticSize.X
		cell.Text = text
		cell.FontFace = Theme.Font.Mono
		cell.TextSize = 11
		cell.TextColor3 = PAPER
		cell.TextTransparency = 0.12
		cell.TextYAlignment = Enum.TextYAlignment.Center
		cell.ZIndex = 12
		cell.Parent = saveStrip
		table.insert(saveCellLabels, cell)
	end
	saveStrip.Visible = options.hasSave

	-- Round 100: a quiet save readout on every menu, so any session shows what
	-- the save came back as and where it came from (DataStore or memory fallback).
	local saveSource = if options.fallback then "memory fallback" else "DataStore"
	local saveNoteText = if options.hasSave
		then `SAVE: {cleanProgress.marks} marks, cleared {cleanProgress.trialTwoClearCount}  //  {saveSource}`
		else `SAVE: none yet  //  {saveSource}`
	local saveNote = Instance.new("TextLabel")
	saveNote.Name = "SaveNote"
	saveNote.LayoutOrder = 3
	saveNote.BackgroundTransparency = 1
	saveNote.BorderSizePixel = 0
	saveNote.Size = UDim2.new(0, 0, 0, 14)
	saveNote.AutomaticSize = Enum.AutomaticSize.X
	saveNote.Text = saveNoteText
	saveNote.FontFace = Theme.Font.Mono
	saveNote.TextSize = 10
	saveNote.TextColor3 = PAPER
	saveNote.TextTransparency = 0.35
	saveNote.TextXAlignment = Enum.TextXAlignment.Center
	saveNote.TextYAlignment = Enum.TextYAlignment.Center
	saveNote.ZIndex = 12
	saveNote.Parent = panel
	local saveNotePadding = Instance.new("UIPadding")
	saveNotePadding.PaddingLeft = UDim.new(0, 4)
	saveNotePadding.PaddingRight = UDim.new(0, 4)
	saveNotePadding.Parent = saveNote
	local saveNotePill = Instance.new("UICorner")
	saveNotePill.CornerRadius = UDim.new(1, 0)
	saveNotePill.Parent = saveNote

	-- Round 63: invisible band between the save strip and the action targets.
	-- It carries any missing clearance so every phone action target keeps at
	-- least 12 px from the DEPARTURES pill above and from the save strip.
	local targetBand = Instance.new("Frame")
	targetBand.Name = "TargetBand"
	targetBand.LayoutOrder = 4
	targetBand.BackgroundTransparency = 1
	targetBand.BorderSizePixel = 0
	targetBand.Size = UDim2.fromOffset(1, 0)
	targetBand.Parent = panel

	local secondaryRow = Instance.new("Frame")
	secondaryRow.Name = "SecondaryRow"
	secondaryRow.LayoutOrder = 5
	secondaryRow.BackgroundTransparency = 1
	secondaryRow.BorderSizePixel = 0
	secondaryRow.Size = UDim2.new(1, 0, 0, Theme.TouchTarget)
	secondaryRow.ZIndex = 12
	secondaryRow.Parent = panel
	local secondaryLayout = Instance.new("UIListLayout")
	secondaryLayout.FillDirection = Enum.FillDirection.Horizontal
	secondaryLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	secondaryLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	secondaryLayout.SortOrder = Enum.SortOrder.LayoutOrder
	secondaryLayout.Padding = UDim.new(0, 8)
	secondaryLayout.Parent = secondaryRow

	-- Quiet line at the bottom: loading, saving, "welcome back" messages.
	local quiet = Instance.new("TextLabel")
	quiet.Name = "Quiet"
	quiet.BackgroundTransparency = 1
	quiet.AnchorPoint = Vector2.new(0.5, 1)
	quiet.Size = UDim2.new(0.92, 0, 0, 16)
	quiet.Text = ""
	quiet.FontFace = Theme.Font.Mono
	quiet.TextSize = 12
	quiet.TextColor3 = PAPER
	quiet.TextTransparency = 1
	quiet.TextXAlignment = Enum.TextXAlignment.Center
	quiet.ZIndex = 30
	quiet.Parent = stage
	-- Round 45: compact-only dark text stroke for the bottom-edge lines.
	local quietStroke = Instance.new("UIStroke")
	quietStroke.Color = Color3.fromHex("#05080F")
	quietStroke.Thickness = 1
	quietStroke.Transparency = 1
	quietStroke.Parent = quiet

	-- Round 17: build stamp, text only, bottom right corner. A live screenshot
	-- can then be tied to the build that served it.
	local buildStamp = Instance.new("TextLabel")
	buildStamp.Name = "BuildStamp"
	buildStamp.BackgroundTransparency = 1
	buildStamp.AnchorPoint = Vector2.new(1, 1)
	buildStamp.Position = UDim2.new(1, -16, 1, -10)
	buildStamp.Size = UDim2.fromOffset(120, 18)
	buildStamp.Text = BuildInfo.Stamp
	buildStamp.FontFace = Theme.Font.Mono
	buildStamp.TextSize = 14
	buildStamp.TextColor3 = PAPER
	buildStamp.TextTransparency = 0.2
	buildStamp.TextXAlignment = Enum.TextXAlignment.Right
	buildStamp.ZIndex = 31
	buildStamp.Parent = stage
	local stampStroke = Instance.new("UIStroke")
	stampStroke.Color = Color3.fromHex("#05080F")
	stampStroke.Thickness = 1
	stampStroke.Transparency = 1
	stampStroke.Parent = buildStamp

	local quietToken = 0
	local function showQuiet(message: string)
		if destroyed then
			return
		end
		quietToken += 1
		local mine = quietToken
		quiet.Text = message
		Ease.tween(quiet, 0.25, { TextTransparency = 0 }, "quad", "out")
		task.delay(4, function()
			if destroyed or quietToken ~= mine then
				return
			end
			Ease.tween(quiet, 0.6, { TextTransparency = 1 }, "quad", "out")
		end)
	end

	-- ------------------------------------------------------------ buttons and panels

	local buttons = MenuButtons.new()
	local panels: MenuPanels.Panels
	local hub: HubUI.HubUI = nil :: any
	local hubDock: Frame? = nil
	local hubRecord: MenuButtons.ButtonRecord? = nil

	local function refreshSelection()
		buttons.refresh()
	end

	local function refreshSaveNote()
		local hasSaveNow = Progress.isMeaningful(currentProgress)
		saveNote.Text = if hasSaveNow
			then `SAVE: {currentProgress.marks} marks, cleared {currentProgress.trialTwoClearCount}  //  {saveSource}`
			else `SAVE: none yet  //  {saveSource}`
		local marksCell = saveCellLabels[3]
		if marksCell ~= nil then
			marksCell.Text = MenuData.Ledger.Marks .. "  " .. tostring(currentProgress.marks)
		end
	end

	local function closeModal()
		if modal == "Hub" and hub ~= nil then
			hub.close()
		end
		modal = nil
		panels.close()
		buttons.setModal(false)
	end

	local function applyProgress(nextProgress: Progress.SaveData)
		currentProgress = Progress.sanitize(nextProgress)
		if hub ~= nil then
			hub.setProgress(currentProgress)
		end
		refreshSaveNote()
	end

	panels = MenuPanels.new({
		gui = gui,
		progress = cleanProgress,
		onClose = function()
			closeModal()
		end,
		onRefresh = function()
			refreshSelection()
		end,
		onProgress = function(nextProgress: Progress.SaveData)
			applyProgress(nextProgress)
		end,
		onPatronPick = function(_pick: string)
			if hub ~= nil then
				hub.setProgress(currentProgress)
			end
		end,
	})

	-- One clear primary: CONTINUE when a save exists, else ENTER THE LINE. The
	-- trial button sits first; a save moves CONTINUE into the primary slot.
	local primaryText = MenuData.Buttons.Enter
	if options.hasSave then
		primaryText = MenuData.Buttons.Continue
	end
	local primaryHandler = if options.hasSave then options.onContinue else options.onEnter
	local primaryRecord = buttons.add(primaryText, "Primary", 4, true, primaryHandler, panel)

	local function openStats()
		if hub ~= nil then
			hub.close()
		end
		modal = "Stats"
		panels.showStats()
		buttons.setModal(true)
		refreshSelection()
	end

	local function openHub(tab: string?)
		if menuBusy or hub == nil then
			return
		end
		modal = "Hub"
		panels.close()
		hub.open(tab or "Board")
		buttons.setModal(true)
		refreshSelection()
	end

	local secondaryRecords: { MenuButtons.ButtonRecord } = {}
	if options.hasSave then
		table.insert(
			secondaryRecords,
			buttons.add(MenuData.Buttons.Enter, "EnterTheLine", 1, false, options.onEnter, secondaryRow)
		)
	end
	-- Round 121 ST-01: the hub kiosk opens the Stats panel; K does too.
	table.insert(secondaryRecords, buttons.add(MenuData.Buttons.Kiosk, "Kiosk", 2, false, openStats, secondaryRow))
	table.insert(
		secondaryRecords,
		buttons.add(MenuData.Buttons.Ledger, "Ledger", 3, false, function()
			modal = "Ledger"
			panels.showLedger()
			buttons.setModal(true)
			refreshSelection()
		end, secondaryRow)
	)
	table.insert(
		secondaryRecords,
		buttons.add(MenuData.Buttons.Settings, "Settings", 4, false, function()
			modal = "Settings"
			panels.showSettings()
			buttons.setModal(true)
			refreshSelection()
		end, secondaryRow)
	)

	-- Round 125 WLD-01: the hub overlay and its touch / keyboard / gamepad entry.
	hub = HubUI.new({
		gui = gui,
		progress = cleanProgress,
		hasSave = options.hasSave,
		watcherLine = options.watcherLine,
		trialThreeOpen = options.trialThreeOpen,
		lowTier = lowTier,
		onOpenKiosk = function()
			openStats()
		end,
		onStartTrial = function(trialId: string)
			options.onStartTrial(trialId)
		end,
		onPickPatron = function(patron: string, done: (boolean, string, string) -> ())
			panels.choosePatron(patron, done)
		end,
	})
	hub.setCloseHandler(function()
		closeModal()
	end)

	local hubDockFrame = Instance.new("Frame")
	hubDockFrame.Name = "HubDock"
	hubDockFrame.BackgroundTransparency = 1
	hubDockFrame.BorderSizePixel = 0
	hubDockFrame.Size = UDim2.fromOffset(128, Theme.TouchTarget)
	hubDockFrame.ZIndex = 12
	-- Parented straight to the ScreenGui so the floating button sits at real
	-- screen top-left; Stage carries a device safe-area offset.
	hubDockFrame.Parent = gui
	hubDock = hubDockFrame
	hubRecord = buttons.add(TextData.Hub.Buttons.Hub, "Hub", 5, false, function()
		openHub("Board")
	end, hubDockFrame)

	-- ------------------------------------------------------------ responsive layout

	local function applyLayout()
		local size = gui.AbsoluteSize
		width = math.max(1, size.X)
		height = math.max(1, size.Y)
		local isCompact = height < 520 and width > height * 1.2

		MenuSky.apply(sky, width, height)

		-- Footer panel and buttons.
		local columnWidth = math.clamp(width - 40, 240, 420)
		local gap = if isCompact then 6 else 10
		local primaryHeight = if isCompact then 46 else 54
		-- The panel is anchored by its bottom edge, so it must carry its real
		-- height: a zero-height panel starts at the bottom pad and the list
		-- layout stacks the buttons below the screen edge. Count the rows the
		-- layout will place (hidden rows take no space and no gap).
		local headerHeight = 14
		local noteHeight = 14
		local stripHeight = if saveStrip.Visible then 18 else 0
		-- Round 63: the band rule. A phone action target keeps at least
		-- BAND_GAP px below the DEPARTURES pill and above the save strip. The
		-- list gap on both sides of the band counts, so the band only adds the
		-- missing pixels and no target moves where the gap already covers it.
		local BAND_GAP = 12
		local bandHeight = math.max(0, BAND_GAP - gap * 2)
		targetBand.Size = UDim2.fromOffset(1, bandHeight)
		targetBand.Visible = true
		local rowCount = 5 + (if stripHeight > 0 then 1 else 0)
		local footerHeight = headerHeight
			+ stripHeight
			+ noteHeight
			+ bandHeight
			+ primaryHeight
			+ Theme.TouchTarget
			+ gap * (rowCount - 1)
		-- Clear gap under the secondary row. gui.AbsoluteSize is already the
		-- device safe area (ScreenInsets.DeviceSafeInsets), so the pad is the
		-- only inset left to respect. Small screens keep at least 8 px under the
		-- panel even when the footer is taller than the free space.
		local bottomPad = if isCompact then 32 else math.max(48, math.floor(height * 0.08))
		if footerHeight + bottomPad + 8 > height then
			bottomPad = math.max(8, math.floor(height - footerHeight - 8))
		end
		panelLayout.Padding = UDim.new(0, gap)
		panel.Size = UDim2.fromOffset(columnWidth, footerHeight)
		panel.Position = UDim2.new(0.5, 0, 1, -bottomPad)
		boardHeader.TextSize = if isCompact then 11 else 12
		if isCompact then
			boardHeader.BackgroundColor3 = Color3.fromHex("#05080F")
			boardHeader.BackgroundTransparency = 0.85
		else
			boardHeader.BackgroundTransparency = 1
		end
		buttons.setCompact(isCompact)
		saveLayout.Padding = UDim.new(0, if isCompact then 6 else 8)
		-- Round 44: compact save strip backing. The cell size, wording and row
		-- stay; only a dark pill (4 px side pad, r 9, 0.85 transparency) sits
		-- under the text to hold the round 42 panel luma on the drawn floor.
		if isCompact then
			saveStrip.BackgroundColor3 = Color3.fromHex("#05080F")
			saveStrip.BackgroundTransparency = 0.85
			savePadding.PaddingLeft = UDim.new(0, 4)
			savePadding.PaddingRight = UDim.new(0, 4)
		else
			saveStrip.BackgroundTransparency = 1
			savePadding.PaddingLeft = UDim.new(0, 0)
			savePadding.PaddingRight = UDim.new(0, 0)
		end
		-- Round 42: compact save cells leave 9 px and 0.12 transparency; the
		-- desktop cells, cell order, wording and count stay as they are.
		for _, cell in saveStrip:GetChildren() do
			if cell:IsA("TextLabel") then
				cell.TextSize = if isCompact then 11 else 12
				cell.TextTransparency = if isCompact then 0 else 0.12
			end
		end
		saveNote.TextSize = if isCompact then 10 else 11
		if isCompact then
			saveNote.BackgroundColor3 = Color3.fromHex("#05080F")
			saveNote.BackgroundTransparency = 0.85
		else
			saveNote.BackgroundTransparency = 1
		end
		secondaryLayout.Padding = UDim.new(0, if isCompact then 6 else 8)

		local primaryTextSize = if isCompact then 17 else 19
		-- Round 41: phone and compact secondary labels use the desktop 13 px size.
		local secondaryTextSize = 13
		primaryRecord.button.Size = UDim2.new(1, 0, 0, primaryHeight)
		primaryRecord.label.TextSize = primaryTextSize
		for _, record in secondaryRecords do
			local textWidth = math.ceil(#record.text * secondaryTextSize * 0.66) + 20
			record.button.Size = UDim2.fromOffset(math.max(72, textWidth), Theme.TouchTarget)
			record.label.TextSize = secondaryTextSize
		end
		local dock = hubDock
		local record = hubRecord
		if dock ~= nil and record ~= nil then
			local dockX = if isCompact then 8 else 20
			local dockY = if isCompact then 8 else 18
			local dockW = if isCompact then 112 else 142
			-- Match the Stats panel safe-area rule: the ScreenGui origin can sit
			-- under the top bar (y -58 in the Studio phone), so offset by the real
			-- inset. The floating PIER NINE button stays on screen on every device.
			local guiPos = gui.AbsolutePosition
			local inset = GuiService:GetGuiInset()
			local targetX = dockX + math.max(0, inset.X)
			local targetY = dockY + math.max(0, inset.Y)
			dock.Position = UDim2.fromOffset(targetX - guiPos.X, targetY - guiPos.Y)
			dock.Size = UDim2.fromOffset(dockW, Theme.TouchTarget)
			record.button.Size = UDim2.fromOffset(dockW, Theme.TouchTarget)
			record.label.TextSize = if isCompact then 11 else 13
		end
		if hub ~= nil then
			hub.layout()
		end
		quiet.Position = UDim2.new(0.5, 0, 1, -8)
		quiet.TextSize = if isCompact then 10 else 12
		-- Round 43: the desktop build stamp matches the phone style, 14 px at 0.2
		-- transparency, so it reads at the same weight as the save strip.
		buildStamp.TextSize = 14
		buildStamp.TextTransparency = 0.2
		quietStroke.Transparency = if isCompact then 0.35 else 1
		stampStroke.Transparency = if isCompact then 0.35 else 1

		refreshSelection()
	end

	applyLayout()
	local sizeConnection = gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(applyLayout)

	-- ------------------------------------------------------------ update loop

	local updateConnection = RunService.RenderStepped:Connect(function(deltaTime: number)
		if destroyed then
			return
		end
		elapsed += math.min(0.1, deltaTime)
		MenuSky.update(sky, elapsed, width, height, lowTier)
	end)

	-- ------------------------------------------------------------ input

	-- Round 117 INP-01: keyboard and gamepad menu keys come from shared InputMap.
	local inputConnection = UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if destroyed or gameProcessed then
			return
		end
		local keyName = input.KeyCode.Name
		if modal == "Hub" and hub ~= nil then
			if InputMap.matchesUi("Back", keyName) or InputMap.matchesUi("Menu", keyName, "gamepad") then
				closeModal()
			elseif input.KeyCode == Config.Keybinds.Stats then
				openStats()
			elseif InputMap.matchesUi("Left", keyName) then
				hub.moveTab(-1)
			elseif InputMap.matchesUi("Right", keyName) then
				hub.moveTab(1)
			elseif InputMap.matchesUi("Up", keyName) then
				hub.moveFocus(-1)
			elseif InputMap.matchesUi("Down", keyName) then
				hub.moveFocus(1)
			elseif InputMap.matchesUi("Confirm", keyName) then
				hub.activate()
			end
			return
		end
		if modal then
			if InputMap.matchesUi("Back", keyName) or InputMap.matchesUi("Menu", keyName, "gamepad") then
				closeModal()
			end
			return
		end
		if input.KeyCode == Config.Keybinds.Stats then
			openStats()
		elseif InputMap.matchesUi("Menu", keyName, "gamepad") then
			modal = "Settings"
			panels.showSettings()
			buttons.setModal(true)
			refreshSelection()
		elseif InputMap.matchesUi("Down", keyName) or InputMap.matchesUi("Right", keyName) then
			buttons.setFocusMode(true)
			buttons.move(1)
		elseif InputMap.matchesUi("Up", keyName) or InputMap.matchesUi("Left", keyName) then
			buttons.setFocusMode(true)
			buttons.move(-1)
		elseif InputMap.matchesUi("Confirm", keyName) then
			buttons.setFocusMode(true)
			buttons.refresh()
			buttons.activate(buttons.selected)
		end
	end)

	local stickNav = 0
	local moveConnection = UserInputService.InputChanged:Connect(function(input: InputObject)
		if destroyed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseMovement and buttons.focusMode then
			buttons.setFocusMode(false)
		end
		if input.KeyCode == Enum.KeyCode.Thumbstick1 then
			local y = input.Position.Y
			local x = input.Position.X
			if modal == "Hub" and hub ~= nil then
				if math.abs(y) > 0.6 and math.abs(y) >= math.abs(x) then
					local dir = if y > 0 then -1 else 1
					if stickNav ~= dir then
						stickNav = dir
						hub.moveFocus(dir)
					end
				elseif math.abs(x) > 0.6 then
					local dir = if x > 0 then 1 else -1
					if stickNav ~= dir * 3 then
						stickNav = dir * 3
						hub.moveTab(dir)
					end
				elseif math.abs(y) < 0.3 and math.abs(x) < 0.3 then
					stickNav = 0
				end
			elseif math.abs(y) > 0.6 then
				local dir = if y > 0 then -1 else 1
				if stickNav ~= dir then
					stickNav = dir
					buttons.setFocusMode(true)
					buttons.move(dir)
				end
			elseif math.abs(y) < 0.3 then
				stickNav = 0
			end
		end
	end)

	-- Round 125 WLD-01: server push keeps the hub shrines and the Stats panel
	-- picker on the same v7 Patron pick even if the pick came from elsewhere.
	local patronConnection: RBXScriptConnection? = Net.PatronPickChanged.OnClientEvent:Connect(function(data: any)
		if destroyed or typeof(data) ~= "table" then
			return
		end
		if typeof(data.patronPick) == "string" then
			currentProgress = Progress.sanitize(currentProgress)
			currentProgress.patronPick = data.patronPick
			if typeof(data.marks) == "number" and math.isfinite(data.marks) then
				currentProgress.marks = math.clamp(math.floor(data.marks), 0, Progress.MaxMarks)
			end
			if Progress.isMeaningful(currentProgress) then
				saveStrip.Visible = true
			end
			panels.refreshProgress(currentProgress)
			if hub ~= nil then
				hub.setProgress(currentProgress)
			end
			refreshSaveNote()
		end
	end)

	-- ------------------------------------------------------------ reveal and API

	refreshSelection()
	MenuFx.reveal(gui, lowTier, function(): boolean
		return destroyed
	end)
	if not UIKit.motionEnabled() then
		stage.GroupTransparency = 0
	else
		local revealSeconds = if lowTier then 0.35 else 0.95
		local revealDelay = if lowTier then 0 else 0.25
		task.delay(revealDelay, function()
			if destroyed then
				return
			end
			Ease.tween(stage, revealSeconds, { GroupTransparency = 0 }, "quad", "out")
		end)
	end

	local screen: MenuUI
	screen = {
		gui = gui,
		setBusy = function(isBusy: boolean, message: string?)
			menuBusy = isBusy
			buttons.setBusy(isBusy)
			if message then
				quietToken += 1
				quiet.Text = message
				quiet.TextTransparency = 0
			end
		end,
		showQuiet = showQuiet,
		setHubStatus = function(message: string)
			if hub ~= nil then
				hub.setStatus(message)
			end
		end,
		destroy = function()
			if destroyed then
				return
			end
			destroyed = true
			buttons.destroy()
			updateConnection:Disconnect()
			sizeConnection:Disconnect()
			inputConnection:Disconnect()
			moveConnection:Disconnect()
			if patronConnection ~= nil then
				patronConnection:Disconnect()
			end
			if hub ~= nil then
				hub.destroy()
			end
			gui:Destroy()
		end,
	}
	return screen
end

return { new = new }
