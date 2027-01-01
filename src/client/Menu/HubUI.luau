--!strict
--[[
	HubUI.luau
	Round 125 WLD-01: the Pier Nine hub overlay. One Signal card with five
	stations: Kiosk, Trial Board, Shrines, Bench and Retrace booth. Every
	control is a real TextButton (touch and mouse) and every station action is
	in the keyboard / gamepad focus list (D-pad or arrows move, Confirm opens,
	Back closes). The panel fits 568x320 above both thumb arcs.

	The save is read through HubLogic only. Starting a trial asks the server
	through Net.HubStartTrial (MenuController owns that call); Patron picks go
	through MenuPanels.choosePatron so the Match panel picker and the shrines
	stay on the same save v7 value.
--]]

local GuiService = game:GetService("GuiService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GiftData = require(Shared:WaitForChild("GiftData"))
local HubLogic = require(Shared:WaitForChild("HubLogic"))
local Palette = require(Shared:WaitForChild("Palette"))
local Progress = require(Shared:WaitForChild("Progress"))
local TextData = require(Shared:WaitForChild("TextData"))
local Theme = require(Shared:WaitForChild("Theme"))
local UIKit = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UIKit"))
local SoundHooks = require(script.Parent.Parent:WaitForChild("Audio"):WaitForChild("SoundHooks"))

local GOLD = Palette.Gold
local COLD = Palette.Cold
local NIGHT = Palette.Night
local ENAMEL = Palette.Enamel
local PAPER = Color3.fromHex("#E8F3FF")
local HUB = TextData.Hub

export type Options = {
	gui: ScreenGui,
	progress: Progress.SaveData,
	hasSave: boolean,
	watcherLine: string?,
	trialThreeOpen: boolean?,
	lowTier: boolean?,
	onOpenKiosk: () -> (),
	onStartTrial: (trialId: string) -> (),
	onPickPatron: (patron: string, done: (boolean, string, string) -> ()) -> (),
}

type FocusItem = {
	button: TextButton,
	stroke: UIStroke,
	label: TextLabel,
	action: () -> (),
	baseStroke: Color3,
	baseThickness: number,
	baseFill: number,
	baseLabel: Color3,
}

export type HubUI = {
	panel: Frame,
	open: (tab: string?) -> (),
	close: () -> (),
	isOpen: () -> boolean,
	setProgress: (progress: Progress.SaveData, hasSave: boolean?) -> (),
	setWatcherLine: (line: string) -> (),
	setStatus: (message: string) -> (),
	moveTab: (step: number) -> (),
	moveFocus: (step: number) -> (),
	activate: () -> (),
	layout: () -> (),
	setCloseHandler: (handler: () -> ()) -> (),
	destroy: () -> (),
}

local TAB_ORDER = { "Kiosk", "Board", "Shrines", "Bench", "Retrace" }

local function fill(template: string, values: { [string]: string | number }): string
	return (
		string.gsub(template, "{(%w+)}", function(key: string): string
			local value = values[key]
			return if value ~= nil then tostring(value) else "{" .. key .. "}"
		end)
	)
end

local function clearChildren(instance: Instance)
	for _, child in instance:GetChildren() do
		child:Destroy()
	end
end

local function addLabel(
	parent: Instance,
	name: string,
	text: string,
	font: Font,
	size: number,
	color: Color3,
	z: number
): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0
	label.Text = text
	label.FontFace = font
	label.TextSize = size
	label.TextColor3 = color
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.RichText = false
	label.ZIndex = z
	label.Parent = parent
	return label
end

local function new(options: Options): HubUI
	local gui = options.gui
	local progress = Progress.sanitize(options.progress)
	local hasSave = options.hasSave == true
	local trialThreeOpen = options.trialThreeOpen == true
	local watcherLine = options.watcherLine or ""
	local statusMessage = ""
	local activeTab = "Board"
	local selectedTrial = "trial-one"
	local open = false
	local destroyed = false
	local compact = false
	local contentW = 480
	local contentH = 116
	local sizeConnection: RBXScriptConnection = nil :: any
	local focusables: { FocusItem } = {}
	local focusIndex = 0
	local closeRequested: (() -> ())? = nil
	local tabButtons: { [string]: TextButton? } = {}
	local tabStrokes: { [string]: UIStroke? } = {}
	local tabLabels: { [string]: TextLabel? } = {}

	-- ============================================================ panel frame

	local panel = Instance.new("Frame")
	panel.Name = "HubPanel"
	panel.AnchorPoint = Vector2.new(0, 0)
	panel.BackgroundColor3 = NIGHT
	panel.BackgroundTransparency = 0.03
	panel.BorderSizePixel = 0
	panel.Visible = false
	panel.ZIndex = 60
	panel.Parent = gui

	-- A soft night blocker under the panel: taps outside close the hub and never
	-- reach the footer buttons behind it.
	local blocker = Instance.new("TextButton")
	blocker.Name = "HubBlocker"
	blocker.Text = ""
	blocker.AutoButtonColor = false
	blocker.BackgroundColor3 = NIGHT
	blocker.BackgroundTransparency = 0.55
	blocker.BorderSizePixel = 0
	blocker.Size = UDim2.fromScale(1, 1)
	blocker.ZIndex = 59
	blocker.Visible = false
	blocker.Active = true
	blocker.Parent = gui
	UIKit.corner(panel, Theme.Radius.Panel)
	local panelStroke = UIKit.stroke(panel, Theme.StrokeWidth, GOLD, 0.05)
	panelStroke.ZIndex = 61
	local innerEdge = Instance.new("Frame")
	innerEdge.Name = "InnerEnamel"
	innerEdge.BackgroundColor3 = ENAMEL
	innerEdge.BackgroundTransparency = 0.24
	innerEdge.BorderSizePixel = 0
	innerEdge.ZIndex = 60
	innerEdge.Parent = panel
	UIKit.corner(innerEdge, Theme.Radius.Small)
	local innerStroke = UIKit.stroke(innerEdge, 1, COLD, 0.68)
	innerStroke.ZIndex = 61

	local tabsRow = Instance.new("Frame")
	tabsRow.Name = "Tabs"
	tabsRow.BackgroundTransparency = 1
	tabsRow.BorderSizePixel = 0
	tabsRow.ZIndex = 62
	tabsRow.Parent = panel

	local closeButton = Instance.new("TextButton")
	closeButton.Name = "HubClose"
	closeButton.Text = ""
	closeButton.AutoButtonColor = false
	closeButton.BackgroundColor3 = NIGHT
	closeButton.BackgroundTransparency = 0.18
	closeButton.BorderSizePixel = 0
	closeButton.Size = UDim2.fromOffset(44, 44)
	closeButton.ZIndex = 64
	closeButton.Parent = panel
	UIKit.corner(closeButton, Theme.Radius.Small)
	local closeStroke = UIKit.stroke(closeButton, 1.5, COLD, 0.35)
	closeStroke.ZIndex = 65
	local closeLabel = addLabel(closeButton, "CloseGlyph", TextData.Menu.CloseGlyph, Theme.Font.Mono, 15, GOLD, 66)
	closeLabel.Size = UDim2.fromScale(1, 1)
	closeLabel.TextXAlignment = Enum.TextXAlignment.Center

	local content = Instance.new("Frame")
	content.Name = "Content"
	content.BackgroundTransparency = 1
	content.BorderSizePixel = 0
	content.ClipsDescendants = true
	content.ZIndex = 62
	content.Parent = panel

	local footLine = addLabel(panel, "HubFootLine", "", Theme.Font.Mono, 9, COLD, 63)
	footLine.TextTruncate = Enum.TextTruncate.AtEnd

	-- ============================================================ helpers

	local function styleTab(id: string)
		local stroke = tabStrokes[id]
		local label = tabLabels[id]
		local button = tabButtons[id]
		if stroke == nil or label == nil or button == nil then
			return
		end
		local on = id == activeTab
		stroke.Color = if on then GOLD else COLD
		stroke.Transparency = if on then 0.05 else 0.58
		stroke.Thickness = if on then 2 else 1
		label.TextColor3 = if on then GOLD else PAPER
		button.BackgroundColor3 = if on then ENAMEL else NIGHT
		button.BackgroundTransparency = if on then 0.08 else 0.38
	end

	local function updateFoot()
		local line = if statusMessage ~= "" then statusMessage else `{HUB.Watcher.Label} // {watcherLine}`
		footLine.Text = line
		footLine.TextColor3 = if statusMessage ~= "" then GOLD else COLD
	end

	local function refreshFocus()
		if #focusables == 0 then
			focusIndex = 0
			return
		end
		focusIndex = math.clamp(focusIndex, 1, #focusables)
		for index, item in focusables do
			local hot = index == focusIndex
			item.stroke.Color = if hot then GOLD else item.baseStroke
			item.stroke.Thickness = if hot then 3 else item.baseThickness
			item.stroke.Transparency = if hot then 0 else 0.15
			item.button.BackgroundTransparency = if hot then math.max(0, item.baseFill - 0.16) else item.baseFill
			item.label.TextColor3 = if hot then Color3.new(1, 1, 1) else item.baseLabel
		end
	end

	local function addFocusButton(
		parent: Instance,
		name: string,
		text: string,
		tone: Color3,
		active: boolean,
		onPress: () -> (),
		position: UDim2,
		size: UDim2,
		textSize: number,
		wrapped: boolean?
	): FocusItem
		local button = Instance.new("TextButton")
		button.Name = name
		button.Text = ""
		button.AutoButtonColor = false
		button.BackgroundColor3 = if active then ENAMEL else NIGHT
		button.BackgroundTransparency = if active then 0.04 else 0.28
		button.BorderSizePixel = 0
		button.Position = position
		button.Size = size
		button.ZIndex = 64
		button.Parent = parent
		UIKit.corner(button, Theme.Radius.Small)
		local stroke = UIKit.stroke(button, 1.5, if active then GOLD else tone, 0.15)
		stroke.ZIndex = 65
		local label = addLabel(button, "Label", text, Theme.Font.Mono, textSize, if active then GOLD else tone, 66)
		label.Size = UDim2.new(1, -8, 1, -2)
		label.Position = UDim2.fromOffset(4, 1)
		label.TextXAlignment = Enum.TextXAlignment.Center
		label.TextYAlignment = Enum.TextYAlignment.Center
		label.TextWrapped = wrapped == true
		local item: FocusItem = {
			button = button,
			stroke = stroke,
			label = label,
			action = onPress,
			baseStroke = if active then GOLD else tone,
			baseThickness = 1.5,
			baseFill = if active then 0.04 else 0.28,
			baseLabel = if active then GOLD else tone,
		}
		button.MouseEnter:Connect(function()
			if not open then
				return
			end
			stroke.Transparency = 0
		end)
		button.MouseLeave:Connect(function()
			stroke.Transparency = 0.15
		end)
		button.Activated:Connect(function()
			if destroyed or not open then
				return
			end
			SoundHooks.play("UI_Click", 0.6)
			onPress()
		end)
		table.insert(focusables, item)
		return item
	end

	local function setStatus(message: string)
		statusMessage = message
		updateFoot()
	end

	-- ============================================================ tab content

	local function buildBoard()
		clearChildren(content)
		focusables = {}
		focusIndex = 0
		local cards = HubLogic.trialBoard(progress, hasSave, trialThreeOpen)
		local rowGap = 4
		local selectW = math.floor((contentW - rowGap * 2) / 3)
		local rowH = 44
		local selected: HubLogic.TrialCard = cards[1]
		local foundSelected = false
		local nextOpen: HubLogic.TrialCard? = nil
		for _, card in cards do
			if card.id == selectedTrial then
				foundSelected = true
			end
			if nextOpen == nil and card.canStart and card.clears == 0 then
				nextOpen = card
			end
		end
		if not foundSelected then
			selectedTrial = if nextOpen ~= nil then nextOpen.id else "trial-one"
		elseif nextOpen ~= nil and cards[1] ~= nil then
			-- Keep an explicit choice from the player; only pick the next open
			-- trial on first open.
			if selectedTrial == "" then
				selectedTrial = nextOpen.id
			end
		end
		for _, card in cards do
			if card.id == selectedTrial then
				selected = card
			end
		end
		for index, card in cards do
			local cardId = card.id
			local active = cardId == selected.id
			addFocusButton(
				content,
				"HubTrial_" .. cardId,
				card.shortName,
				if card.canStart then COLD else Color3.fromHex("#62758F"),
				active,
				function()
					selectedTrial = cardId
					statusMessage = ""
					buildBoard()
					refreshFocus()
				end,
				UDim2.fromOffset((index - 1) * (selectW + rowGap), 0),
				UDim2.fromOffset(selectW, rowH),
				9,
				false
			)
		end
		local detailY = rowH + 4
		local detailH = math.max(44, contentH - detailY - 14)
		local startW = if compact then 108 else 148
		local detailW = contentW - startW - 8
		local detail = Instance.new("Frame")
		detail.Name = "HubBoardDetail"
		detail.BackgroundColor3 = NIGHT
		detail.BackgroundTransparency = 0.35
		detail.BorderSizePixel = 0
		detail.Position = UDim2.fromOffset(0, detailY)
		detail.Size = UDim2.fromOffset(detailW, detailH)
		detail.ZIndex = 63
		detail.Parent = content
		UIKit.corner(detail, Theme.Radius.Small)
		UIKit.stroke(detail, 1, ENAMEL, 0.1)
		local nameLabel = addLabel(detail, "BoardTrialName", selected.shortName, Theme.Font.Holo, 10, GOLD, 65)
		nameLabel.Position = UDim2.fromOffset(6, 3)
		nameLabel.Size = UDim2.fromOffset(detailW - 12, 13)
		local infoText = `{selected.clearsText}  //  {selected.bestText}`
		if not selected.canStart and selected.lockedText ~= "" then
			infoText = selected.lockedText
		end
		local infoLabel = addLabel(detail, "BoardTrialInfo", infoText, Theme.Font.Mono, 8, PAPER, 65)
		infoLabel.Position = UDim2.fromOffset(6, 17)
		infoLabel.Size = UDim2.fromOffset(detailW - 12, math.max(12, detailH - 20))
		infoLabel.TextWrapped = true
		infoLabel.TextYAlignment = Enum.TextYAlignment.Top
		local startText = if selected.canStart then HUB.BoardPanel.Start else HUB.BoardPanel.Locked
		addFocusButton(
			content,
			"HubBoardStart",
			startText,
			if selected.canStart then GOLD else Color3.fromHex("#62758F"),
			selected.canStart,
			function()
				if not selected.canStart then
					setStatus(selected.lockedText)
					return
				end
				setStatus(HUB.BoardPanel.Starting)
				options.onStartTrial(selected.id)
			end,
			UDim2.fromOffset(contentW - startW, detailY),
			UDim2.fromOffset(startW, 44),
			11,
			false
		)
		local hint = addLabel(
			content,
			"HubBoardHint",
			if statusMessage ~= "" then statusMessage else HUB.BoardPanel.PickHint,
			Theme.Font.Mono,
			8,
			if statusMessage ~= "" then GOLD else COLD,
			63
		)
		hint.Position = UDim2.fromOffset(0, contentH - 12)
		hint.Size = UDim2.fromOffset(contentW, 12)
		hint.TextTruncate = Enum.TextTruncate.AtEnd
	end

	local function buildKiosk()
		clearChildren(content)
		focusables = {}
		focusIndex = 0
		local title = addLabel(content, "KioskTitle", HUB.Kiosk.Title, Theme.Font.Holo, 12, GOLD, 64)
		title.Position = UDim2.fromOffset(2, 2)
		title.Size = UDim2.fromOffset(contentW - 4, 16)
		local sub = addLabel(content, "KioskSubtitle", HUB.Kiosk.Subtitle, Theme.Font.Mono, 8, COLD, 64)
		sub.Position = UDim2.fromOffset(2, 18)
		sub.Size = UDim2.fromOffset(contentW - 4, 12)
		local marks = addLabel(
			content,
			"KioskMarks",
			fill(TextData.Stats.Marks, { marks = progress.marks }),
			Theme.Font.Holo,
			16,
			GOLD,
			64
		)
		marks.Position = UDim2.fromOffset(2, 34)
		marks.Size = UDim2.fromOffset(contentW - 4, 20)
		local buttonW = math.min(if compact then 200 else 260, contentW - 4)
		addFocusButton(content, "HubKioskOpen", HUB.Kiosk.Open, GOLD, true, function()
			options.onOpenKiosk()
		end, UDim2.fromOffset(2, contentH - 46), UDim2.fromOffset(buttonW, 44), 10, false)
		local note = addLabel(
			content,
			"KioskNote",
			"K ALSO OPENS THE MARKS SHOP  //  THE SHUTTER IS UP",
			Theme.Font.Mono,
			8,
			COLD,
			63
		)
		note.Position = UDim2.fromOffset(buttonW + 12, contentH - 34)
		note.Size = UDim2.fromOffset(math.max(40, contentW - buttonW - 14), 20)
		note.TextWrapped = true
		note.Visible = not compact
	end

	local function buildShrines()
		clearChildren(content)
		focusables = {}
		focusIndex = 0
		local cards = HubLogic.shrines(progress, hasSave)
		local gap = 6
		local colW = math.floor((contentW - gap * 2) / 3)
		local colH = contentH - 12
		for index, card in cards do
			local col = Instance.new("Frame")
			col.Name = "Shrine_" .. card.id
			col.BackgroundColor3 = if card.picked then ENAMEL else NIGHT
			col.BackgroundTransparency = if card.picked then 0.06 else 0.3
			col.BorderSizePixel = 0
			col.Position = UDim2.fromOffset((index - 1) * (colW + gap), 0)
			col.Size = UDim2.fromOffset(colW, colH)
			col.ZIndex = 63
			col.Parent = content
			UIKit.corner(col, Theme.Radius.Small)
			local stroke =
				UIKit.stroke(col, 1.5, if card.picked then GOLD else ENAMEL, if card.picked then 0.05 else 0.2)
			stroke.ZIndex = 64
			local name = addLabel(
				col,
				"ShrineName",
				string.upper(card.name),
				Theme.Font.Holo,
				9,
				if card.picked then GOLD else COLD,
				65
			)
			name.Position = UDim2.fromOffset(5, 2)
			name.Size = UDim2.fromOffset(colW - 10, 12)
			local line = addLabel(col, "ShrineLine", `"{card.line}"`, Theme.Font.Mono, 7, PAPER, 65)
			line.Position = UDim2.fromOffset(5, 15)
			line.Size = UDim2.fromOffset(colW - 10, math.max(16, colH - 15 - 46))
			line.TextWrapped = true
			line.TextYAlignment = Enum.TextYAlignment.Top
			local cardId = card.id
			addFocusButton(
				col,
				"ShrinePick_" .. cardId,
				if card.picked then HUB.Shrines.Picked else HUB.Shrines.Pick,
				if card.picked then GOLD else COLD,
				card.picked,
				function()
					if progress.patronPick == cardId then
						setStatus(fill(HUB.Shrines.Active, { name = (GiftData.PatronNames[cardId] or cardId) }))
						return
					end
					setStatus(fill(HUB.Shrines.Saved, { name = (GiftData.PatronNames[cardId] or cardId) }))
					options.onPickPatron(cardId, function(ok: boolean, reason: string, savedPick: string)
						if not ok then
							if reason == "trial" then
								setStatus(HUB.Shrines.TrialLocked)
							else
								setStatus(HUB.Shrines.Failed)
							end
							return
						end
						local pickedName = GiftData.PatronNames[savedPick] or savedPick
						setStatus(fill(HUB.Shrines.Saved, { name = pickedName }))
						updateFoot()
					end)
				end,
				UDim2.fromOffset(4, colH - 48),
				UDim2.fromOffset(colW - 8, 44),
				9,
				false
			)
		end
		local foot = addLabel(
			content,
			"ShrineFoot",
			if statusMessage ~= ""
				then statusMessage
				else fill(HUB.Shrines.Active, {
					name = GiftData.PatronNames[progress.patronPick] or progress.patronPick,
				}),
			Theme.Font.Mono,
			8,
			if statusMessage ~= "" then GOLD else COLD,
			63
		)
		foot.Position = UDim2.fromOffset(0, contentH - 11)
		foot.Size = UDim2.fromOffset(contentW, 11)
		foot.TextTruncate = Enum.TextTruncate.AtEnd
	end

	local function buildBench()
		clearChildren(content)
		focusables = {}
		focusIndex = 0
		local rows = HubLogic.benchRows(progress, hasSave)
		local title = addLabel(content, "BenchTitle", HUB.Bench.Title, Theme.Font.Holo, 10, GOLD, 64)
		title.Position = UDim2.fromOffset(2, 0)
		title.Size = UDim2.fromOffset(contentW - 4, 12)
		if #rows == 1 and rows[1].key == "empty" then
			local empty = addLabel(content, "BenchEmpty", rows[1].value, Theme.Font.Mono, 10, COLD, 64)
			empty.Position = UDim2.fromOffset(2, 20)
			empty.Size = UDim2.fromOffset(contentW - 4, 28)
			empty.TextWrapped = true
			return
		end
		local gap = 8
		local cellW = math.floor((contentW - gap) / 2)
		local top = 15
		local gridH = contentH - top - 2
		local normalRows = {}
		local upgrades: HubLogic.BenchRow? = nil
		for _, row in rows do
			if row.key == "upgrades" then
				upgrades = row
			else
				table.insert(normalRows, row)
			end
		end
		local cellH = math.max(15, math.floor((gridH - 4) / math.max(1, math.ceil(#normalRows / 2))))
		for index, row in normalRows do
			local col = if index % 2 == 1 then 0 else cellW + gap
			local line = math.floor((index - 1) / 2)
			local cell = Instance.new("Frame")
			cell.Name = "BenchRow_" .. row.key
			cell.BackgroundColor3 = NIGHT
			cell.BackgroundTransparency = 0.4
			cell.BorderSizePixel = 0
			cell.Position = UDim2.fromOffset(col, top + line * cellH)
			cell.Size = UDim2.fromOffset(cellW, cellH - 2)
			cell.ZIndex = 64
			cell.Parent = content
			UIKit.corner(cell, Theme.Radius.Small)
			local label = addLabel(cell, "Label", row.label, Theme.Font.Mono, 7, COLD, 65)
			label.Position = UDim2.fromOffset(4, 0)
			label.Size = UDim2.fromOffset(math.floor(cellW * 0.46), cellH - 2)
			label.TextTruncate = Enum.TextTruncate.AtEnd
			local value = addLabel(
				cell,
				"Value",
				row.value,
				if row.key == "marks" then Theme.Font.Holo else Theme.Font.Mono,
				8,
				if row.key == "marks" then GOLD else PAPER,
				65
			)
			value.Position = UDim2.fromOffset(math.floor(cellW * 0.46), 0)
			value.Size = UDim2.fromOffset(math.floor(cellW * 0.54) - 4, cellH - 2)
			value.TextXAlignment = Enum.TextXAlignment.Right
			value.TextTruncate = Enum.TextTruncate.AtEnd
		end
		if upgrades ~= nil then
			local line =
				addLabel(content, "BenchUpgrades", `{upgrades.label}  {upgrades.value}`, Theme.Font.Mono, 7, COLD, 64)
			line.Position = UDim2.fromOffset(2, contentH - 11)
			line.Size = UDim2.fromOffset(contentW - 4, 11)
			line.TextTruncate = Enum.TextTruncate.AtEnd
		end
	end

	local function buildRetrace()
		clearChildren(content)
		focusables = {}
		focusIndex = 0
		local entries = HubLogic.retraceEntries(progress, hasSave)
		local shutter = Instance.new("Frame")
		shutter.Name = "RetraceShutter"
		shutter.BackgroundColor3 = NIGHT
		shutter.BackgroundTransparency = 0.1
		shutter.BorderSizePixel = 0
		shutter.Size = UDim2.fromOffset(contentW, contentH)
		shutter.ZIndex = 63
		shutter.Parent = content
		UIKit.corner(shutter, Theme.Radius.Small)
		UIKit.stroke(shutter, 1.5, ENAMEL, 0.1)
		-- Shutter slat rails: GUI strips only, no world parts.
		local slats = 7
		for index = 1, slats do
			local rail = Instance.new("Frame")
			rail.Name = "ShutterSlat" .. index
			rail.BackgroundColor3 = ENAMEL
			rail.BackgroundTransparency = 0.55
			rail.BorderSizePixel = 0
			rail.Position = UDim2.new(0, 0, (index - 1) / slats, 0)
			rail.Size = UDim2.new(1, 0, 0, 1)
			rail.ZIndex = 63
			rail.Parent = shutter
		end
		local roll = Instance.new("Frame")
		roll.Name = "ShutterRoll"
		roll.BackgroundColor3 = ENAMEL
		roll.BackgroundTransparency = 0.12
		roll.BorderSizePixel = 0
		roll.Size = UDim2.fromOffset(contentW, 5)
		roll.ZIndex = 64
		roll.Parent = shutter
		UIKit.corner(roll, Theme.Radius.Small)
		if #entries == 0 then
			local empty = addLabel(shutter, "RetraceEmpty", HUB.Retrace.Empty, Theme.Font.Mono, 9, COLD, 65)
			empty.Position = UDim2.fromOffset(10, 12)
			empty.Size = UDim2.fromOffset(contentW - 20, contentH - 22)
			empty.TextWrapped = true
			empty.TextXAlignment = Enum.TextXAlignment.Center
			empty.TextYAlignment = Enum.TextYAlignment.Center
			return
		end
		local rowH = math.min(42, math.floor((contentH - 24) / #entries))
		for index, entry in entries do
			local y = 6 + (index - 1) * rowH
			local title = addLabel(shutter, "RetraceTitle" .. index, entry.title, Theme.Font.Holo, 8, GOLD, 65)
			title.Position = UDim2.fromOffset(10, y)
			title.Size = UDim2.fromOffset(contentW - 20, 10)
			title.TextTruncate = Enum.TextTruncate.AtEnd
			local clears = addLabel(shutter, "RetraceClears" .. index, entry.clearsText, Theme.Font.Mono, 8, PAPER, 65)
			clears.Position = UDim2.fromOffset(10, y + 10)
			clears.Size = UDim2.fromOffset(contentW - 20, 10)
			clears.TextTruncate = Enum.TextTruncate.AtEnd
			local patron = addLabel(shutter, "RetracePatron" .. index, entry.patronText, Theme.Font.Mono, 7, COLD, 65)
			patron.Position = UDim2.fromOffset(10, y + 20)
			patron.Size = UDim2.fromOffset(contentW - 20, 10)
			patron.TextTruncate = Enum.TextTruncate.AtEnd
			if entry.beatText ~= nil then
				-- Round 126 BOS-01: the Conductor ending beat, written with the clear.
				local beat = addLabel(shutter, "RetraceBeat" .. index, entry.beatText, Theme.Font.Mono, 7, GOLD, 65)
				beat.Position = UDim2.fromOffset(10, y + 29)
				beat.Size = UDim2.fromOffset(contentW - 20, 10)
				beat.TextTruncate = Enum.TextTruncate.AtEnd
			end
		end
		local note = addLabel(shutter, "RetraceNote", HUB.Retrace.Note, Theme.Font.Mono, 7, COLD, 64)
		note.Position = UDim2.fromOffset(10, contentH - 11)
		note.Size = UDim2.fromOffset(contentW - 20, 10)
		note.TextTruncate = Enum.TextTruncate.AtEnd
	end

	local function buildActive()
		for id, _ in tabButtons do
			styleTab(id)
		end
		if activeTab == "Kiosk" then
			buildKiosk()
		elseif activeTab == "Shrines" then
			buildShrines()
		elseif activeTab == "Bench" then
			buildBench()
		elseif activeTab == "Retrace" then
			buildRetrace()
		else
			buildBoard()
		end
		updateFoot()
		if #focusables > 0 then
			if focusIndex < 1 then
				focusIndex = 1
			end
			refreshFocus()
		end
	end

	-- ============================================================ layout

	local function applyLayout()
		local viewport = gui.AbsoluteSize
		local guiPos = gui.AbsolutePosition
		local inset = GuiService:GetGuiInset()
		local insetX = math.max(0, inset.X)
		local insetTop = math.max(0, inset.Y)
		local width = viewport.X + math.min(0, guiPos.X)
		local height = viewport.Y + math.min(0, guiPos.Y)
		if width <= 0 then
			width = 1280
		end
		if height <= 0 then
			height = 720
		end
		compact = height < 520 and width > height * 1.2
		local rect = HubLogic.panelRect(width, height)
		panel.Position = UDim2.fromOffset(rect.x + insetX - guiPos.X, rect.y + insetTop - guiPos.Y)
		panel.Size = UDim2.fromOffset(rect.w, rect.h)
		local pad = if compact then 6 else 10
		local innerW = rect.w - pad * 2
		local rowH = 44
		innerEdge.Position = UDim2.fromOffset(pad - 2, pad - 2)
		innerEdge.Size = UDim2.fromOffset(innerW + 4, rect.h - pad * 2 + 4)
		tabsRow.Position = UDim2.fromOffset(pad, pad)
		tabsRow.Size = UDim2.fromOffset(innerW, rowH)
		closeButton.Position = UDim2.fromOffset(pad + innerW - 44, pad)
		local gap = 4
		local tabW = math.floor((innerW - 44 - gap * #TAB_ORDER) / #TAB_ORDER)
		for index, id in TAB_ORDER do
			local button = tabButtons[id]
			if button ~= nil then
				button.Position = UDim2.fromOffset((index - 1) * (tabW + gap), 0)
				button.Size = UDim2.fromOffset(tabW, rowH)
			end
		end
		local contentTop = pad + rowH + 4
		contentW = innerW
		contentH = rect.h - contentTop - pad - 12
		content.Position = UDim2.fromOffset(pad, contentTop)
		content.Size = UDim2.fromOffset(contentW, contentH)
		footLine.Position = UDim2.fromOffset(pad + 2, rect.h - pad - 11)
		footLine.Size = UDim2.fromOffset(innerW - 4, 11)
		footLine.TextSize = if compact then 8 else 9
		buildActive()
	end

	-- ============================================================ tab buttons

	for index, id in TAB_ORDER do
		local tabId = id
		local button = Instance.new("TextButton")
		button.Name = "HubTab_" .. id
		button.Text = ""
		button.AutoButtonColor = false
		button.BackgroundColor3 = NIGHT
		button.BackgroundTransparency = 0.38
		button.BorderSizePixel = 0
		button.ZIndex = 64
		button.Parent = tabsRow
		UIKit.corner(button, Theme.Radius.Small)
		local stroke = UIKit.stroke(button, 1, COLD, 0.58)
		stroke.ZIndex = 65
		local label = addLabel(button, "Label", (HUB.Tabs :: any)[id], Theme.Font.Mono, 10, PAPER, 66)
		label.Size = UDim2.fromScale(1, 1)
		label.TextXAlignment = Enum.TextXAlignment.Center
		tabButtons[id] = button
		tabStrokes[id] = stroke
		tabLabels[id] = label
		button.Activated:Connect(function()
			if destroyed or not open then
				return
			end
			SoundHooks.play("UI_Click", 0.6)
			activeTab = tabId
			statusMessage = ""
			focusIndex = 1
			buildActive()
		end)
		local _ = index
	end

	closeButton.Activated:Connect(function()
		if destroyed or not open then
			return
		end
		SoundHooks.play("UI_Back", 0.6)
		if closeRequested ~= nil then
			closeRequested()
		end
	end)
	blocker.Activated:Connect(function()
		if destroyed or not open then
			return
		end
		if closeRequested ~= nil then
			closeRequested()
		end
	end)

	-- ============================================================ API

	local hub: HubUI
	hub = {
		panel = panel,
		open = function(tab: string?)
			if destroyed then
				return
			end
			if tab ~= nil and tabButtons[tab] ~= nil then
				activeTab = tab
			end
			open = true
			statusMessage = ""
			focusIndex = 1
			blocker.Visible = true
			panel.Visible = true
			applyLayout()
		end,
		close = function()
			open = false
			blocker.Visible = false
			panel.Visible = false
			statusMessage = ""
		end,
		isOpen = function(): boolean
			return open
		end,
		setProgress = function(nextProgress: Progress.SaveData, nextHasSave: boolean?)
			progress = Progress.sanitize(nextProgress)
			if nextHasSave ~= nil then
				hasSave = nextHasSave
			elseif Progress.isMeaningful(progress) then
				hasSave = true
			end
			updateFoot()
			if open then
				local keep = focusIndex
				buildActive()
				focusIndex = math.max(1, math.min(keep, math.max(1, #focusables)))
				refreshFocus()
			end
		end,
		setWatcherLine = function(line: string)
			watcherLine = line
			updateFoot()
		end,
		setStatus = function(message: string)
			setStatus(message)
		end,
		moveTab = function(step: number)
			local at = table.find(TAB_ORDER, activeTab) or 1
			activeTab = TAB_ORDER[((at - 1 + step) % #TAB_ORDER) + 1]
			statusMessage = ""
			focusIndex = 1
			buildActive()
		end,
		moveFocus = function(step: number)
			if #focusables == 0 then
				return
			end
			focusIndex = ((focusIndex - 1 + step) % #focusables) + 1
			refreshFocus()
		end,
		activate = function()
			local item = focusables[focusIndex]
			if item ~= nil then
				SoundHooks.play("UI_Click", 0.6)
				item.action()
			end
		end,
		layout = function()
			applyLayout()
		end,
		setCloseHandler = function(handler: () -> ())
			closeRequested = handler
		end,
		destroy = function()
			if destroyed then
				return
			end
			destroyed = true
			sizeConnection:Disconnect()
			blocker:Destroy()
			panel:Destroy()
		end,
	}

	sizeConnection = gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		if destroyed then
			return
		end
		applyLayout()
	end)

	applyLayout()
	panel.Visible = false
	return hub
end

return { new = new }
