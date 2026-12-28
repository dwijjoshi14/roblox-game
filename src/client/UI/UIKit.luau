--!strict
--[[
	UIKit.luau
	Reusable Roblox UI components in Dwij's palette: red primary, paper white,
	cobalt and signal blue, cyan hologram. Retro comic feel = ink outlines,
	offset shadows, halftone-ish gradients, bold display type.

	Everything is built in code with Scale + constraints, so it holds up on
	phone, tablet, desktop and console. All sizes stay inside the safe area.

	Usage:
		local UIKit = require(script.Parent.UIKit)
		local button = UIKit.button({ text = "START", variant = "primary", parent = panel, onActivated = fn })
--]]

local SoundService = game:GetService("SoundService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Ease = require(Shared:WaitForChild("Ease"))
local Palette = require(Shared:WaitForChild("Palette"))
local Theme = require(Shared:WaitForChild("Theme"))

local UIKit = {}

-- ---------------------------------------------------------------- tokens

UIKit.Color = Palette
UIKit.Theme = Theme

-- Motion is turned off globally when the player enables Reduce Motion.
local reduceMotion = false

function UIKit.setReduceMotion(enabled: boolean)
	reduceMotion = enabled
end

function UIKit.motionEnabled(): boolean
	return not reduceMotion
end

-- Optional UI sound hooks (click, hover, toast). SoundHooks sets them; no sound plays until then.
local clickHook: (() -> ())? = nil
local hoverHook: (() -> ())? = nil
local toastHook: (() -> ())? = nil

function UIKit.setClickHook(hook: (() -> ())?)
	clickHook = hook
end

function UIKit.setHoverHook(hook: (() -> ())?)
	hoverHook = hook
end

function UIKit.setToastHook(hook: (() -> ())?)
	toastHook = hook
end

local function click()
	if clickHook then
		clickHook()
	end
end

local function hovered()
	if hoverHook then
		hoverHook()
	end
end

-- ---------------------------------------------------------------- helpers

function UIKit.corner(parent: Instance, radius: number?): UICorner
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius or Theme.Radius.Panel)
	corner.Parent = parent
	return corner
end

function UIKit.stroke(parent: Instance, thickness: number?, color: Color3?, transparency: number?): UIStroke
	local uiStroke = Instance.new("UIStroke")
	uiStroke.Thickness = thickness or Theme.Stroke.Ink
	uiStroke.Color = color or Palette.Ink
	uiStroke.Transparency = transparency or 0
	uiStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	uiStroke.LineJoinMode = Enum.LineJoinMode.Round
	uiStroke.Parent = parent
	return uiStroke
end

function UIKit.padding(parent: Instance, all: number?, horizontal: number?, vertical: number?): UIPadding
	local pad = Instance.new("UIPadding")
	local h = horizontal or all or 0
	local v = vertical or all or 0
	pad.PaddingLeft = UDim.new(0, h)
	pad.PaddingRight = UDim.new(0, h)
	pad.PaddingTop = UDim.new(0, v)
	pad.PaddingBottom = UDim.new(0, v)
	pad.Parent = parent
	return pad
end

function UIKit.tween(instance: Instance, duration: number, props: { [string]: any }, style: Enum.EasingStyle?): Tween
	local raw = string.lower(tostring(style or Enum.EasingStyle.Quad))
	local key = string.match(raw, "%.([%a]+)$") or "quad"
	return Ease.tween(instance, if reduceMotion then 0 else duration, props, key, "out")
end

-- Comic drop shadow: a dark copy behind the object, offset down and right.
function UIKit.shadow(target: GuiObject, offset: number?, color: Color3?, zIndex: number?)
	local holder = Instance.new("Frame")
	holder.Name = target.Name .. "_Shadow"
	holder.AnchorPoint = target.AnchorPoint
	holder.Position = target.Position + UDim2.fromOffset(offset or 4, offset or 4)
	holder.Size = target.Size
	holder.BackgroundColor3 = color or Palette.Ink
	holder.BackgroundTransparency = 0
	holder.BorderSizePixel = 0
	holder.ZIndex = (zIndex or target.ZIndex) - 1
	UIKit.corner(holder, 4)
	holder.Parent = target.Parent
	return holder
end

-- ---------------------------------------------------------------- components

export type LabelProps = {
	text: string,
	parent: Instance?,
	size: UDim2?,
	position: UDim2?,
	anchorPoint: Vector2?,
	font: Font?,
	textSize: number?,
	color: Color3?,
	alignment: Enum.TextXAlignment?,
	wrapped: boolean?,
	richText: boolean?,
	name: string?,
	zIndex: number?,
}

function UIKit.label(props: LabelProps): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = props.name or "Label"
	label.BackgroundTransparency = 1
	label.Text = props.text
	label.FontFace = props.font or Theme.Font.Body
	label.TextSize = props.textSize or Theme.Size.Body
	label.TextColor3 = props.color or Palette.White
	label.TextXAlignment = props.alignment or Enum.TextXAlignment.Left
	label.TextWrapped = props.wrapped == true
	label.RichText = props.richText == true
	label.Size = props.size or UDim2.new(1, 0, 0, 0)
	label.AutomaticSize = if props.size then Enum.AutomaticSize.None else Enum.AutomaticSize.Y
	label.Position = props.position or UDim2.new(0, 0, 0, 0)
	if props.anchorPoint then
		label.AnchorPoint = props.anchorPoint
	end
	if props.zIndex then
		label.ZIndex = props.zIndex
	end
	label.Parent = props.parent
	return label
end

export type PanelProps = {
	parent: Instance?,
	name: string?,
	size: UDim2?,
	position: UDim2?,
	anchorPoint: Vector2?,
	style: "paper" | "ink" | "holo"?,
	radius: number?,
	shadow: boolean?,
	zIndex: number?,
}

-- Panel styles:
--   paper (default): warm white card, ink outline, red top rule
--   ink: dark card for HUD strips
--   holo: translucent cobalt with cyan outline (hologram)
function UIKit.panel(props: PanelProps): Frame
	local style = props.style or "paper"
	local panel = Instance.new("Frame")
	panel.Name = props.name or "Panel"
	panel.Size = props.size or UDim2.fromScale(0.5, 0.5)
	panel.Position = props.position or UDim2.fromScale(0.5, 0.5)
	panel.AnchorPoint = props.anchorPoint or Vector2.new(0.5, 0.5)
	panel.BorderSizePixel = 0
	panel.ZIndex = props.zIndex or 1

	if style == "paper" then
		panel.BackgroundColor3 = Palette.Paper
		UIKit.stroke(panel, Theme.Stroke.Ink, Palette.Ink)
	elseif style == "holo" then
		panel.BackgroundColor3 = Palette.Cobalt
		panel.BackgroundTransparency = 0.25
		UIKit.stroke(panel, Theme.Stroke.Bold, Palette.CyanHolo)
	else
		panel.BackgroundColor3 = Palette.Ink
		UIKit.stroke(panel, Theme.Stroke.Bold, Palette.InkSoft)
	end
	UIKit.corner(panel, props.radius or Theme.Radius.Panel)

	if style == "paper" then
		local rule = Instance.new("Frame")
		rule.Name = "TopRule"
		rule.BackgroundColor3 = Palette.Red
		rule.BorderSizePixel = 0
		rule.Size = UDim2.new(1, 0, 0, 6)
		rule.ZIndex = panel.ZIndex + 1
		UIKit.corner(rule, 3)
		rule.Parent = panel

		local accent = Instance.new("Frame")
		accent.Name = "BlueTick"
		accent.BackgroundColor3 = Palette.BlueSignal
		accent.BorderSizePixel = 0
		accent.AnchorPoint = Vector2.new(0, 0)
		accent.Position = UDim2.new(0, 14, 0, -3)
		accent.Size = UDim2.new(0, 44, 0, 12)
		accent.ZIndex = panel.ZIndex + 1
		UIKit.corner(accent, 2)
		accent.Parent = panel
	end

	if props.shadow then
		UIKit.shadow(panel, 6, Palette.Ink, panel.ZIndex)
	end
	panel.Parent = props.parent
	return panel
end

export type ButtonProps = {
	text: string,
	parent: Instance?,
	size: UDim2?,
	position: UDim2?,
	anchorPoint: Vector2?,
	variant: "primary" | "secondary" | "ghost"?,
	onActivated: (() -> ())?,
	layoutOrder: number?,
	name: string?,
	-- true when the caller plays its own sound (for example UI_Back) instead of the click.
	silent: boolean?,
}

-- Button variants: primary (red, white text), secondary (paper, ink text, blue rule),
-- ghost (transparent, paper text, thin outline).
function UIKit.button(props: ButtonProps): TextButton
	local variant = props.variant or "primary"
	local button = Instance.new("TextButton")
	button.Name = props.name or "Button"
	button.Text = props.text
	button.FontFace = Theme.Font.Heading
	button.TextSize = Theme.Size.Label + 2
	button.AutoButtonColor = false
	button.Size = props.size or UDim2.fromOffset(160, Theme.TouchTarget)
	button.Position = props.position or UDim2.new(0, 0, 0, 0)
	button.AnchorPoint = props.anchorPoint or Vector2.new(0, 0)
	button.BorderSizePixel = 0
	button.LayoutOrder = props.layoutOrder or 0
	button.ZIndex = 2

	if variant == "primary" then
		button.BackgroundColor3 = Palette.Red
		button.TextColor3 = Palette.White
		UIKit.stroke(button, Theme.Stroke.Bold, Palette.Ink)
	elseif variant == "secondary" then
		button.BackgroundColor3 = Palette.Paper
		button.TextColor3 = Palette.Ink
		UIKit.stroke(button, Theme.Stroke.Bold, Palette.Ink)
	else
		button.BackgroundColor3 = Palette.Ink
		button.BackgroundTransparency = 0.35
		button.TextColor3 = Palette.Paper
		UIKit.stroke(button, Theme.Stroke.Thin, Palette.Paper, 0.4)
	end
	UIKit.corner(button, Theme.Radius.Small)

	local scale = Instance.new("UIScale")
	scale.Parent = button

	local function hover(on: boolean)
		if not UIKit.motionEnabled() then
			return
		end
		UIKit.tween(scale, Theme.Motion.Fast, { Scale = if on then 1.04 else 1 })
	end

	button.MouseEnter:Connect(function()
		hovered()
		hover(true)
	end)
	button.MouseLeave:Connect(function()
		hover(false)
	end)
	button.Activated:Connect(function()
		if not props.silent then
			click()
		end
		UIKit.tween(scale, 0.08, { Scale = 0.96 })
		task.delay(0.09, function()
			UIKit.tween(scale, Theme.Motion.Fast, { Scale = 1 })
		end)
		if props.onActivated then
			props.onActivated()
		end
	end)

	button.Parent = props.parent
	return button
end

export type ChipProps = {
	parent: Instance?,
	text: string,
	color: Color3?,
	position: UDim2?,
	anchorPoint: Vector2?,
	zIndex: number?,
}

-- Small mono status chip. Returns the label and a setter.
function UIKit.chip(props: ChipProps): (Frame, (string, Color3?) -> ())
	local holder = Instance.new("Frame")
	holder.Name = "Chip"
	holder.AutomaticSize = Enum.AutomaticSize.X
	holder.Size = UDim2.fromOffset(0, 26)
	holder.Position = props.position or UDim2.new(0, 0, 0, 0)
	holder.AnchorPoint = props.anchorPoint or Vector2.new(0, 0)
	holder.BackgroundColor3 = Palette.Ink
	holder.BackgroundTransparency = 0.15
	holder.BorderSizePixel = 0
	holder.ZIndex = props.zIndex or 3
	UIKit.corner(holder, Theme.Radius.Pill)
	UIKit.stroke(holder, 1, Palette.CyanHolo, 0.35)
	UIKit.padding(holder, nil, 10, nil)

	local label = UIKit.label({
		text = props.text,
		parent = holder,
		font = Theme.Font.Mono,
		textSize = Theme.Size.Small,
		color = props.color or Palette.CyanHolo,
		size = UDim2.fromScale(1, 1),
		alignment = Enum.TextXAlignment.Center,
		zIndex = holder.ZIndex,
	})
	label.AutomaticSize = Enum.AutomaticSize.X
	label.Size = UDim2.fromOffset(0, 26)

	holder.Parent = props.parent

	local function set(text: string, color: Color3?)
		label.Text = text
		if color then
			label.TextColor3 = color
		end
	end
	return holder, set
end

export type ToggleProps = {
	parent: Instance?,
	label: string,
	value: boolean,
	onChanged: ((boolean) -> ())?,
	layoutOrder: number?,
}

-- Label + pill switch. Returns a setter so external changes stay in sync.
function UIKit.toggle(props: ToggleProps): (Frame, (boolean) -> ())
	local row = Instance.new("Frame")
	row.Name = "Toggle_" .. props.label
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, Theme.TouchTarget)
	row.LayoutOrder = props.layoutOrder or 0

	UIKit.label({
		text = props.label,
		parent = row,
		font = Theme.Font.Heading,
		textSize = Theme.Size.Body,
		color = Palette.Ink,
		size = UDim2.new(1, -70, 1, 0),
	})

	local switch = Instance.new("TextButton")
	switch.Name = "Switch"
	switch.AutoButtonColor = false
	switch.Text = ""
	switch.AnchorPoint = Vector2.new(1, 0.5)
	switch.Position = UDim2.new(1, 0, 0.5, 0)
	switch.Size = UDim2.fromOffset(52, 28)
	switch.BorderSizePixel = 0
	switch.BackgroundColor3 = if props.value then Palette.Red else Palette.InkSoft
	switch.LayoutOrder = row.LayoutOrder
	UIKit.corner(switch, Theme.Radius.Pill)
	UIKit.stroke(switch, Theme.Stroke.Bold, Palette.Ink)
	switch.Parent = row

	local knob = Instance.new("Frame")
	knob.Name = "Knob"
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.Position = if props.value then UDim2.fromScale(0.72, 0.5) else UDim2.fromScale(0.3, 0.5)
	knob.Size = UDim2.fromScale(0.4, 0.72)
	knob.BackgroundColor3 = Palette.Paper
	knob.BorderSizePixel = 0
	UIKit.corner(knob, Theme.Radius.Pill)
	knob.Parent = switch

	local state = props.value

	local function render(on: boolean, animate: boolean)
		state = on
		local goal = if on then UDim2.fromScale(0.72, 0.5) else UDim2.fromScale(0.3, 0.5)
		if animate and UIKit.motionEnabled() then
			UIKit.tween(knob, Theme.Motion.Fast, { Position = goal })
			UIKit.tween(switch, Theme.Motion.Fast, {
				BackgroundColor3 = if on then Palette.Red else Palette.InkSoft,
			})
		else
			knob.Position = goal
			switch.BackgroundColor3 = if on then Palette.Red else Palette.InkSoft
		end
	end

	switch.Activated:Connect(function()
		click()
		render(not state, true)
		if props.onChanged then
			props.onChanged(state)
		end
	end)

	row.Parent = props.parent
	return row, function(on: boolean)
		render(on, false)
	end
end

export type SliderProps = {
	parent: Instance?,
	label: string,
	value: number,
	min: number?,
	max: number?,
	onChanged: ((number) -> ())?,
	layoutOrder: number?,
}

-- Label + value readout + track. Drag or click the track (mouse, touch, gamepad not required).
-- Returns a setter.
function UIKit.slider(props: SliderProps): (Frame, (number) -> ())
	local minValue = props.min or 0
	local maxValue = props.max or 1
	local value = math.clamp(props.value, minValue, maxValue)

	local row = Instance.new("Frame")
	row.Name = "Slider_" .. props.label
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, 62)
	row.LayoutOrder = props.layoutOrder or 0

	UIKit.label({
		text = props.label,
		parent = row,
		font = Theme.Font.Heading,
		textSize = Theme.Size.Body,
		color = Palette.Ink,
		size = UDim2.new(1, -60, 0, 20),
	})

	local readout = UIKit.label({
		text = `{math.round(value * 100)}%`,
		parent = row,
		font = Theme.Font.Mono,
		textSize = Theme.Size.Small,
		color = Palette.Cobalt,
		size = UDim2.new(0, 52, 0, 20),
		position = UDim2.new(1, -52, 0, 0),
		alignment = Enum.TextXAlignment.Right,
	})

	local track = Instance.new("TextButton")
	track.Name = "Track"
	track.Text = ""
	track.AutoButtonColor = false
	track.Position = UDim2.new(0, 0, 0, 30)
	track.Size = UDim2.new(1, 0, 0, 22)
	track.BackgroundColor3 = Palette.Ink
	track.BackgroundTransparency = 0.82
	track.BorderSizePixel = 0
	UIKit.corner(track, Theme.Radius.Pill)
	track.Parent = row

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.new((value - minValue) / (maxValue - minValue), 0, 1, 0)
	fill.BackgroundColor3 = Palette.Red
	fill.BorderSizePixel = 0
	UIKit.corner(fill, Theme.Radius.Pill)
	fill.Parent = track

	local knob = Instance.new("Frame")
	knob.Name = "Knob"
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.Position = UDim2.new((value - minValue) / (maxValue - minValue), 0, 0.5, 0)
	knob.Size = UDim2.fromOffset(20, 20)
	knob.BackgroundColor3 = Palette.Paper
	knob.BorderSizePixel = 0
	UIKit.corner(knob, Theme.Radius.Pill)
	UIKit.stroke(knob, Theme.Stroke.Bold, Palette.Ink)
	knob.ZIndex = 3
	knob.Parent = track

	local dragging = false

	local function setFromX(relativeX: number, fire: boolean)
		local alpha = math.clamp(relativeX, 0, 1)
		local newValue = minValue + (maxValue - minValue) * alpha
		value = newValue
		fill.Size = UDim2.new(alpha, 0, 1, 0)
		knob.Position = UDim2.new(alpha, 0, 0.5, 0)
		readout.Text = `{math.round(newValue * 100)}%`
		if fire and props.onChanged then
			props.onChanged(newValue)
		end
	end

	-- Mouse / click position relative to the track.
	local function relativeFromInput(input: InputObject): number
		return (input.Position.X - track.AbsolutePosition.X) / math.max(1, track.AbsoluteSize.X)
	end

	track.InputBegan:Connect(function(input: InputObject)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			dragging = true
			click()
			setFromX(relativeFromInput(input), true)
		end
	end)
	track.InputChanged:Connect(function(input: InputObject)
		if
			dragging
			and (
				input.UserInputType == Enum.UserInputType.MouseMovement
				or input.UserInputType == Enum.UserInputType.Touch
			)
		then
			setFromX(relativeFromInput(input), true)
		end
	end)
	local inputEnded = Instance.new("BindableEvent")
	inputEnded.Event:Connect(function()
		dragging = false
	end)
	track.InputEnded:Connect(function(input: InputObject)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			inputEnded:Fire()
		end
	end)

	row.Parent = props.parent
	return row,
		function(newValue: number)
			setFromX((math.clamp(newValue, minValue, maxValue) - minValue) / (maxValue - minValue), false)
		end
end

export type ProgressProps = {
	parent: Instance?,
	value: number,
	size: UDim2?,
	position: UDim2?,
	anchorPoint: Vector2?,
	color: Color3?,
	zIndex: number?,
}

-- Thin progress bar. Returns a setter (0..1).
function UIKit.progress(props: ProgressProps): (Frame, (number) -> ())
	local holder = Instance.new("Frame")
	holder.Name = "Progress"
	holder.Size = props.size or UDim2.new(1, 0, 0, 8)
	holder.Position = props.position or UDim2.new(0, 0, 0, 0)
	if props.anchorPoint then
		holder.AnchorPoint = props.anchorPoint
	end
	holder.BackgroundColor3 = Palette.Ink
	holder.BackgroundTransparency = 0.7
	holder.BorderSizePixel = 0
	holder.ZIndex = props.zIndex or 2
	UIKit.corner(holder, Theme.Radius.Pill)

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.new(math.clamp(props.value, 0, 1), 0, 1, 0)
	fill.BackgroundColor3 = props.color or Palette.Red
	fill.BorderSizePixel = 0
	fill.ZIndex = holder.ZIndex
	UIKit.corner(fill, Theme.Radius.Pill)
	fill.Parent = holder

	holder.Parent = props.parent
	return holder, function(alpha: number)
		fill.Size = UDim2.new(math.clamp(alpha, 0, 1), 0, 1, 0)
	end
end

-- Comic caption box: paper card, ink outline, small blue tag on the left.
function UIKit.caption(parent: Instance, tag: string, text: string): TextLabel
	local box = UIKit.panel({
		parent = parent,
		name = "Caption",
		style = "paper",
		size = UDim2.fromScale(0.5, 0.2),
		position = UDim2.fromScale(0.5, 0.5),
		anchorPoint = Vector2.new(0.5, 0.5),
		shadow = true,
	})
	local tagLabel = UIKit.label({
		text = tag,
		parent = box,
		font = Theme.Font.Mono,
		textSize = Theme.Size.Small,
		color = Palette.White,
		size = UDim2.fromOffset(0, 22),
		position = UDim2.new(0, 12, 0, -12),
		alignment = Enum.TextXAlignment.Center,
		zIndex = box.ZIndex + 1,
	})
	tagLabel.AutomaticSize = Enum.AutomaticSize.X
	tagLabel.BackgroundColor3 = Palette.Cobalt
	tagLabel.BackgroundTransparency = 0
	UIKit.corner(tagLabel, 2)
	UIKit.padding(tagLabel, nil, 8, nil)

	local body = UIKit.label({
		text = text,
		parent = box,
		font = Theme.Font.Body,
		textSize = Theme.Size.Body,
		color = Palette.Ink,
		size = UDim2.new(1, -24, 1, -30),
		position = UDim2.new(0, 12, 0, 22),
		wrapped = true,
		zIndex = box.ZIndex + 1,
	})
	return body
end

-- System-voice bar: hologram cyan mono text with a typewriter reveal.
-- Returns a function say(text) that types the message.
function UIKit.systemVoice(parent: Instance, position: UDim2, size: UDim2): (Frame, (string) -> ())
	local bar = Instance.new("Frame")
	bar.Name = "SystemVoice"
	bar.AnchorPoint = Vector2.new(0.5, 0)
	bar.Position = position
	bar.Size = size
	bar.BackgroundColor3 = Palette.Ink
	bar.BackgroundTransparency = 0.18
	bar.BorderSizePixel = 0
	bar.ZIndex = 4
	UIKit.corner(bar, Theme.Radius.Small)
	UIKit.stroke(bar, Theme.Stroke.Bold, Palette.CyanHolo, 0.2)
	UIKit.padding(bar, nil, 12, 8)

	UIKit.label({
		text = "SYSTEM //",
		parent = bar,
		font = Theme.Font.Holo,
		textSize = Theme.Size.Small,
		color = Palette.CyanHolo,
		size = UDim2.new(1, 0, 0, 16),
		zIndex = bar.ZIndex,
	})

	local body = UIKit.label({
		text = "",
		parent = bar,
		font = Theme.Font.Mono,
		textSize = Theme.Size.Mono,
		color = Palette.Paper,
		size = UDim2.new(1, 0, 1, -18),
		position = UDim2.new(0, 0, 0, 18),
		wrapped = true,
		zIndex = bar.ZIndex,
	})
	local token = 0
	local function say(text: string)
		token += 1
		local mine = token
		if not UIKit.motionEnabled() then
			body.Text = text
			return
		end
		body.Text = ""
		task.spawn(function()
			for index = 1, utf8.len(text) or #text do
				if mine ~= token then
					return
				end
				body.Text = string.sub(text, 1, index)
				task.wait(0.02)
			end
		end)
	end

	bar.Parent = parent
	return bar, say
end

-- Short-lived toast at the top of the screen.
function UIKit.toast(parent: Instance, text: string, color: Color3?): TextLabel
	local toast = Instance.new("TextLabel")
	toast.Name = "Toast"
	toast.AnchorPoint = Vector2.new(0.5, 0)
	toast.Position = UDim2.new(0.5, 0, 0, 72)
	toast.AutomaticSize = Enum.AutomaticSize.X
	toast.Size = UDim2.fromOffset(0, 36)
	toast.BackgroundColor3 = Palette.Ink
	toast.BackgroundTransparency = 0.08
	toast.BorderSizePixel = 0
	toast.FontFace = Theme.Font.Heading
	toast.TextSize = Theme.Size.Label
	toast.TextColor3 = Palette.White
	toast.Text = " " .. text .. " "
	toast.ZIndex = 20
	UIKit.corner(toast, Theme.Radius.Small)
	UIKit.stroke(toast, Theme.Stroke.Bold, color or Palette.Red)
	UIKit.padding(toast, nil, 14, nil)
	toast.Parent = parent
	if toastHook then
		toastHook()
	end

	toast.Position = UDim2.new(0.5, 0, 0, 56)
	UIKit.tween(toast, Theme.Motion.Normal, { Position = UDim2.new(0.5, 0, 0, 72) }, Theme.Motion.EaseBack)
	task.delay(2.2, function()
		if toast.Parent then
			UIKit.tween(toast, Theme.Motion.Normal, { Position = UDim2.new(0.5, 0, 0, 56) })
			task.wait(if UIKit.motionEnabled() then Theme.Motion.Normal else 0)
			toast:Destroy()
		end
	end)
	return toast
end

-- A sound hook that does nothing until a real asset is set in SoundHooks.
function UIKit.playLocal(soundId: string?)
	if not soundId or soundId == "" then
		return
	end
	local sound = Instance.new("Sound")
	sound.SoundId = soundId
	sound.Parent = SoundService
	sound:Play()
	sound.Ended:Once(function()
		sound:Destroy()
	end)
end

return UIKit
