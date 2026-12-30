--!strict
--[[
	MenuButtons.luau
	The menu's designed buttons: one clear primary and quieter, smaller secondary
	actions, with moving hover and press states and a gold focus ring for keyboard
	and gamepad selection.

	Every button is at least Theme.TouchTarget tall. Reduce Motion turns the tweens
	into instant state changes. MenuUI owns the layout and input keys; this module
	owns the records, their states and the click/tap wiring.
--]]

local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Ease = require(Shared:WaitForChild("Ease"))
local Palette = require(Shared:WaitForChild("Palette"))
local Theme = require(Shared:WaitForChild("Theme"))
local UIKit = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UIKit"))
local SoundHooks = require(script.Parent.Parent:WaitForChild("Audio"):WaitForChild("SoundHooks"))

local GOLD = Palette.StarGold
local PAPER = Palette.Paper
local DEEP_PANEL = Color3.fromHex("#061024")
local DEEP_PANEL_HOT = Color3.fromHex("#1A3C80")
-- Round 18: the primary bar's hover fill is a warm gold lifted navy, half way
-- from the Star Gold to the rest navy, so one still shows the hover at once
-- against the dark rest fill. Same gold family, GOLD itself stays #FFC857.
local HOVER_FILL = GOLD:Lerp(DEEP_PANEL, 0.52)
local BOARD_EDGE = Color3.fromHex("#2E5A9E")
local WARM_LIGHT = Color3.fromHex("#FFE2B0")
local WARM_BRIGHT = Color3.fromHex("#FFF3D6")

export type ButtonRecord = {
	button: TextButton,
	stroke: UIStroke,
	label: TextLabel,
	accents: { Frame },
	underline: Frame?,
	focus: Frame,
	glow: Frame?,
	scale: UIScale,
	primary: boolean,
	text: string,
	hovered: boolean,
	pressed: boolean,
	activate: () -> (),
}

export type Group = {
	records: { ButtonRecord },
	selected: number,
	focusMode: boolean,
	add: (
		text: string,
		name: string,
		order: number,
		isPrimary: boolean,
		handler: () -> (),
		parent: Instance
	) -> ButtonRecord,
	refresh: () -> (),
	setCompact: (on: boolean) -> (),
	setFocusMode: (on: boolean) -> (),
	setModal: (open: boolean) -> (),
	setBusy: (busy: boolean) -> (),
	move: (step: number) -> (),
	activate: (index: number) -> (),
	destroy: () -> (),
}

local function new(): Group
	local records: { ButtonRecord } = {}
	local buttonIndex: { [Instance]: number } = {}
	local selected = 1
	local focusMode = false
	local modalOpen = false
	local busy = false
	-- Round 45: compact phone layout deepens the secondary rest fill.
	local compact = false
	-- Round 18: the readout clock. Only read while Config.HoverReadout is true.
	local readoutNext = 0

	local group: Group = {
		records = records,
		selected = selected,
		focusMode = false,
		add = nil :: any,
		refresh = function() end,
		setCompact = function(_on: boolean) end,
		setFocusMode = function(_on: boolean) end,
		setModal = function(_open: boolean) end,
		setBusy = function(_isBusy: boolean) end,
		move = function(_step: number) end,
		activate = function(_index: number) end,
		destroy = function() end,
	}

	local applyRecord: (number) -> () = function(_index: number) end
	local setPressed: (number, boolean) -> () = function(_index: number, _down: boolean) end
	local setHovered: (number, boolean) -> () = function(_index: number, _on: boolean) end
	local refresh: () -> () = function() end

	local function add(
		text: string,
		name: string,
		order: number,
		isPrimary: boolean,
		handler: () -> (),
		parent: Instance
	): ButtonRecord
		local button = Instance.new("TextButton")
		button.Name = name
		button.Text = ""
		button.AutoButtonColor = false
		button.Size = UDim2.new(1, 0, 0, Theme.TouchTarget)
		button.BackgroundColor3 = DEEP_PANEL
		button.BackgroundTransparency = if isPrimary then 0.12 else 0.55
		button.BorderSizePixel = 0
		button.LayoutOrder = order
		button.ZIndex = 12
		button.Parent = parent

		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, if isPrimary then 4 else 3)
		corner.Parent = button

		local stroke = Instance.new("UIStroke")
		stroke.Thickness = if isPrimary then 1.5 else 1
		stroke.Color = if isPrimary then GOLD else BOARD_EDGE
		stroke.Transparency = if isPrimary then 0.12 else 0.5
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Parent = button

		local scale = Instance.new("UIScale")
		scale.Scale = 1
		scale.Parent = button

		-- Round 14: the primary bar gets a soft gold halo behind it that comes on
		-- with hover. It is a child of the button with a lower ZIndex, so the list
		-- layout does not see it and it scales with the bar.
		local glow: Frame? = nil
		if isPrimary then
			local halo = Instance.new("Frame")
			halo.Name = "HoverGlow"
			halo.AnchorPoint = Vector2.new(0.5, 0.5)
			halo.Position = UDim2.fromScale(0.5, 0.5)
			halo.Size = UDim2.new(1, 22, 1, 22)
			halo.BackgroundColor3 = GOLD
			halo.BackgroundTransparency = 0.9
			halo.BorderSizePixel = 0
			halo.ZIndex = 2
			halo.Active = false
			local haloCorner = Instance.new("UICorner")
			haloCorner.CornerRadius = UDim.new(0, 12)
			haloCorner.Parent = halo
			halo.Parent = button
			glow = halo
		end

		local label = Instance.new("TextLabel")
		label.Name = "Label"
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.FontFace = if isPrimary then Theme.Font.Heading else Theme.Font.Label
		label.TextColor3 = if isPrimary then WARM_LIGHT else PAPER
		label.TextXAlignment = Enum.TextXAlignment.Center
		label.TextYAlignment = Enum.TextYAlignment.Center
		label.Text = text
		label.ZIndex = 14
		label.Parent = button

		-- Round 40: the primary bar's lone left accent read as a stray dash. Two
		-- matched pill end caps inset from the left and right edges make it a
		-- deliberate bracket around the centred label. Same gold at rest and hover.
		local accents: { Frame } = {}
		if isPrimary then
			for _, side in { "Left", "Right" } do
				local cap = Instance.new("Frame")
				cap.Name = "AccentCap" .. side
				cap.AnchorPoint = if side == "Left" then Vector2.new(0, 0.5) else Vector2.new(1, 0.5)
				cap.Position = if side == "Left" then UDim2.new(0, 7, 0.5, 0) else UDim2.new(1, -7, 0.5, 0)
				cap.Size = UDim2.fromOffset(4, 24)
				cap.BackgroundColor3 = GOLD
				cap.BackgroundTransparency = 0.12
				cap.BorderSizePixel = 0
				cap.ZIndex = 15
				local capCorner = Instance.new("UICorner")
				capCorner.CornerRadius = UDim.new(1, 0)
				capCorner.Parent = cap
				cap.Parent = button
				table.insert(accents, cap)
			end
		end

		local underline: Frame? = nil
		if not isPrimary then
			local bar = Instance.new("Frame")
			bar.Name = "Underline"
			bar.AnchorPoint = Vector2.new(0.5, 1)
			bar.Position = UDim2.new(0.5, 0, 1, 0)
			bar.Size = UDim2.new(0.16, 0, 0, 2)
			bar.BackgroundColor3 = GOLD
			bar.BackgroundTransparency = 0.85
			bar.BorderSizePixel = 0
			bar.ZIndex = 15
			bar.Parent = button
			underline = bar
		end

		local focus = Instance.new("Frame")
		focus.Name = "FocusRing"
		focus.AnchorPoint = Vector2.new(0.5, 0.5)
		focus.Position = UDim2.fromScale(0.5, 0.5)
		focus.Size = UDim2.new(1, 8, 1, 8)
		focus.BackgroundTransparency = 1
		focus.BorderSizePixel = 0
		focus.Visible = false
		focus.ZIndex = 16
		focus.Parent = button
		local focusCorner = Instance.new("UICorner")
		focusCorner.CornerRadius = UDim.new(0, 7)
		focusCorner.Parent = focus
		local focusStroke = Instance.new("UIStroke")
		focusStroke.Color = GOLD
		focusStroke.Thickness = 2
		focusStroke.Transparency = 0
		focusStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		focusStroke.Parent = focus

		local record: ButtonRecord = {
			button = button,
			stroke = stroke,
			label = label,
			accents = accents,
			underline = underline,
			focus = focus,
			glow = glow,
			scale = scale,
			primary = isPrimary,
			text = text,
			hovered = false,
			pressed = false,
			activate = handler,
		}
		table.insert(records, record)
		local index = #records
		buttonIndex[button] = index
		button.MouseEnter:Connect(function()
			setHovered(index, true)
		end)
		button.MouseLeave:Connect(function()
			record.pressed = false
			setHovered(index, false)
		end)
		button.InputBegan:Connect(function(input: InputObject)
			if
				input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.Touch
			then
				setPressed(index, true)
			end
		end)
		button.InputEnded:Connect(function(input: InputObject)
			if
				input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.Touch
			then
				setPressed(index, false)
			end
		end)
		button.Activated:Connect(function()
			group.activate(index)
		end)
		return record
	end

	applyRecord = function(index: number)
		local record = records[index]
		if record == nil then
			return
		end
		local hot = record.hovered or (focusMode and selected == index)
		local motion = UIKit.motionEnabled()
		local primary = record.primary
		if hot then
			record.stroke.Color = GOLD
			record.stroke.Transparency = if primary then 0 else 0.25
			-- Round 12: the primary bar's hover was too quiet to see in a still.
			-- Round 14: 1.5 to 2.5 on the border and 1.02 scale still read too small.
			-- The border goes to 3, the fill lifts toward the gold, the label goes to
			-- warm white and a soft gold halo comes on behind the bar.
			record.stroke.Thickness = if primary then 3 else 1.5
			record.label.TextColor3 = if primary then WARM_BRIGHT else WARM_LIGHT
			if primary then
				record.label.TextColor3 = Color3.new(1, 1, 1)
			end
			for _, cap in record.accents do
				cap.BackgroundTransparency = 0
			end
			-- Round 15: the 22 % blend was too close to the rest fill to read at 1280.
			-- Round 18: the old 40 % blend read grey. The fill is now the warm gold
			-- lifted fill, opaque, with a gold halo at 0.35 behind it, a 3 px gold
			-- border and a white label. Rest is the dark navy at 0.12.
			record.button.BackgroundColor3 = if primary then HOVER_FILL else DEEP_PANEL_HOT
			record.button.BackgroundTransparency = if primary then 0 else 0.08
			if record.glow then
				record.glow.BackgroundTransparency = 0.35
			end
		else
			record.stroke.Color = if primary then GOLD else BOARD_EDGE
			record.stroke.Transparency = if primary then 0.12 else 0.5
			record.stroke.Thickness = if primary then 1.5 else 1
			record.label.TextColor3 = if primary then WARM_LIGHT else PAPER
			for _, cap in record.accents do
				cap.BackgroundTransparency = 0.12
			end
			record.button.BackgroundColor3 = DEEP_PANEL
			-- Round 45: secondary rest fill 0.55 -> 0.25 on compact phones,
			-- where the bright floor washed the PAPER label out. Desktop same.
			record.button.BackgroundTransparency = if primary then 0.12 elseif compact then 0.25 else 0.55
			if record.glow then
				record.glow.BackgroundTransparency = 0.9
			end
		end
		if record.underline then
			-- Round 18: a thin underline at the bottom edge. The old full height bar
			-- read as a solid gold slab over the label on a hot secondary button.
			local target = if hot then UDim2.new(0.72, 0, 0, 2) else UDim2.new(0.16, 0, 0, 2)
			record.underline.BackgroundTransparency = if hot then 0.05 else 0.85
			if motion then
				Ease.tween(record.underline, 0.14, { Size = target }, "quad", "out")
			else
				record.underline.Size = target
			end
		end
		record.focus.Visible = focusMode and selected == index and not modalOpen
		local targetScale = if record.pressed then 0.96 elseif hot and primary then 1.04 else 1
		if motion then
			Ease.tween(record.scale, 0.12, { Scale = targetScale }, "quad", "out")
		else
			record.scale.Scale = targetScale
		end
	end

	setPressed = function(index: number, down: boolean)
		local record = records[index]
		if record == nil then
			return
		end
		record.pressed = down
		local hot = record.hovered or (focusMode and selected == index)
		local target = if down then 0.96 elseif hot and record.primary then 1.04 else 1
		if UIKit.motionEnabled() then
			Ease.tween(record.scale, 0.08, { Scale = target }, "quad", "out")
		else
			record.scale.Scale = target
		end
	end

	refresh = function()
		for index in records do
			applyRecord(index)
		end
	end

	setHovered = function(index: number, on: boolean)
		local record = records[index]
		if record == nil or record.hovered == on then
			return
		end
		record.hovered = on
		if on then
			SoundHooks.play("UI_Hover", 0.5)
		else
			record.pressed = false
		end
		applyRecord(index)
	end

	-- Round 13: the CONTINUE bar did not switch to its hot state on the desktop
	-- client. MouseEnter and MouseLeave only run when the engine re-tests hover on
	-- a pointer move, and they skip a button that is transformed, overlaid or
	-- just revealed. The hover is read from the pointer each frame instead.
	-- Round 17: the pointer from GetMouseLocation is in screen pixels with the
	-- top bar inset, while a button's AbsolutePosition is in the inset area. The
	-- two were compared directly, so the bar rectangle sat one top bar too high
	-- and a pointer on the bar read as outside on the live client. The tracker
	-- then cleared, in the same frame, the hover that MouseEnter had set. The
	-- inset is subtracted now, the test is the button's own rectangle, and an
	-- invalid pointer (the engine reports -1,-1 when the window is not focused)
	-- is skipped so it cannot clear the state.
	-- Round 25: the tracker is one connection per menu open, so it is kept and
	-- released by group.destroy() when the menu closes. A leaked tracker kept
	-- polling the mouse and the last hub's buttons every frame for the rest of
	-- the Play session.
	local hoverConnection = RunService.RenderStepped:Connect(function()
		-- Round 45: no pointer, no poll. Touch-only phones skip the per-frame
		-- mouse/inset reads entirely.
		if #records == 0 or not UserInputService.MouseEnabled then
			return
		end
		local mouse = UserInputService:GetMouseLocation()
		local inset = GuiService:GetGuiInset()
		local px = mouse.X - inset.X
		local py = mouse.Y - inset.Y
		local valid = UserInputService.MouseEnabled and mouse.X >= 0 and mouse.Y >= 0
		-- Round 18 dev readout: off unless Config.HoverReadout is true. Prints one
		-- line per second with the pointer, the primary button rectangle and the
		-- hovered state, so a live check reads one line and nothing else.
		if Config.HoverReadout then
			local now = os.clock()
			if now >= readoutNext then
				readoutNext = now + 1
				local bar = records[1]
				for _, record in records do
					if record.primary then
						bar = record
						break
					end
				end
				local ap, as = bar.button.AbsolutePosition, bar.button.AbsoluteSize
				local inside = valid and px >= ap.X and px <= ap.X + as.X and py >= ap.Y and py <= ap.Y + as.Y
				warn(
					string.format(
						"[HOVER] m=%.0f,%.0f inset=%.0f,%.0f p=%.0f,%.0f valid=%s bar=%.0f,%.0f %.0fx%.0f inside=%s hov=%s",
						mouse.X,
						mouse.Y,
						inset.X,
						inset.Y,
						px,
						py,
						tostring(valid),
						ap.X,
						ap.Y,
						as.X,
						as.Y,
						tostring(inside),
						tostring(bar.hovered)
					)
				)
			end
		end
		if not valid then
			return
		end
		for index = 1, #records do
			local record = records[index]
			local ap, as = record.button.AbsolutePosition, record.button.AbsoluteSize
			local inside = px >= ap.X and px <= ap.X + as.X and py >= ap.Y and py <= ap.Y + as.Y
			setHovered(index, inside and not modalOpen and not busy)
		end
	end)

	group.destroy = function()
		hoverConnection:Disconnect()
	end

	group.add = add
	group.refresh = refresh
	group.setCompact = function(on: boolean)
		if compact ~= on then
			compact = on
			refresh()
		end
	end
	group.setFocusMode = function(on: boolean)
		focusMode = on
		group.focusMode = on
		refresh()
	end
	group.setModal = function(open: boolean)
		modalOpen = open
		refresh()
	end
	group.setBusy = function(isBusy: boolean)
		busy = isBusy
		for _, record in records do
			record.button.Active = not isBusy
		end
	end
	group.move = function(step: number)
		if modalOpen or busy or #records == 0 then
			return
		end
		selected = ((selected - 1 + step) % #records) + 1
		group.selected = selected
		refresh()
	end
	group.activate = function(index: number)
		if modalOpen or busy then
			return
		end
		local record = records[index]
		if record == nil then
			return
		end
		selected = index
		group.selected = selected
		refresh()
		SoundHooks.play("UI_Click", 0.6)
		record.activate()
	end
	return group
end

return { new = new }
