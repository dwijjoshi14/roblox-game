--!strict
--[[
	UIKit.luau
	The Signal interface kit. One module of every piece a screen uses:
	  card, panel, bar, pip row, button, tag, big number, caption, soft edge fade.
	One corner radius scale, one spacing scale, one stroke width, one shadow,
	one type scale. Colours come only from shared/Palette.luau (five locked
	colours). Shapes are built in code, so no asset ids or textures are needed.

	The older helper names (label, chip, toggle, slider, progress, systemVoice,
	toast, padding, tween) stay for existing screens and now draw in the kit.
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

UIKit.Kit = {
	Radius = Theme.Radius,
	Space = Theme.Pad,
	Stroke = Theme.StrokeWidth,
	Shadow = { Offset = Vector2.new(0, 4), Transparency = 0.35 },
	Type = Theme.Size,
	PanelTransparency = 0.12,
}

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
	uiStroke.Thickness = thickness or Theme.StrokeWidth
	uiStroke.Color = color or Palette.Cold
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

-- One shadow: a Night copy behind the card, offset down 4 px.
function UIKit.shadow(target: GuiObject, offset: Vector2?, color: Color3?, zIndex: number?): Frame
	local holder = Instance.new("Frame")
	holder.Name = target.Name .. "_Shadow"
	holder.AnchorPoint = target.AnchorPoint
	holder.Position = target.Position
		+ UDim2.fromOffset((offset or UIKit.Kit.Shadow.Offset).X, (offset or UIKit.Kit.Shadow.Offset).Y)
	holder.Size = target.Size
	holder.BackgroundColor3 = color or Palette.Night
	holder.BackgroundTransparency = UIKit.Kit.Shadow.Transparency
	holder.BorderSizePixel = 0
	holder.ZIndex = (zIndex or target.ZIndex) - 1
	UIKit.corner(holder, Theme.Radius.Card)
	holder.Parent = target.Parent
	return holder
end

-- Apply the one kit stroke to an existing frame or button.
function UIKit.dress(target: GuiObject, tone: Color3?, transparency: number?, radius: number?, transparentFill: number?)
	target.BackgroundColor3 = target.BackgroundColor3 or Palette.Night
	target.BorderSizePixel = 0
	local corner = target:FindFirstChildOfClass("UICorner")
	if corner == nil then
		UIKit.corner(target, radius or Theme.Radius.Panel)
	end
	local outline = target:FindFirstChildOfClass("UIStroke")
	if outline == nil then
		outline = UIKit.stroke(target, Theme.StrokeWidth, tone or Palette.Gold, transparency or 0.15)
	else
		outline.Thickness = Theme.StrokeWidth
		outline.Color = tone or Palette.Gold
		outline.Transparency = transparency or 0.15
	end
	if transparentFill ~= nil then
		target.BackgroundTransparency = transparentFill
	end
	return outline
end

-- ---------------------------------------------------------------- kit pieces

export type CardProps = {
	parent: Instance?,
	name: string?,
	size: UDim2?,
	position: UDim2?,
	anchorPoint: Vector2?,
	transparency: number?,
	tone: Color3?,
	radius: number?,
	shadow: boolean?,
	zIndex: number?,
	active: boolean?,
}

-- The Signal card: Night ground at 0.12 transparency, one 1.5 px border,
-- one radius scale and the optional one shadow.
function UIKit.card(props: CardProps): Frame
	local card = Instance.new("Frame")
	card.Name = props.name or "Card"
	card.Size = props.size or UDim2.fromScale(0.5, 0.5)
	card.Position = props.position or UDim2.fromScale(0.5, 0.5)
	card.AnchorPoint = props.anchorPoint or Vector2.new(0, 0)
	card.BackgroundColor3 = Palette.Night
	card.BackgroundTransparency = props.transparency or UIKit.Kit.PanelTransparency
	card.BorderSizePixel = 0
	card.Active = props.active == true
	card.ZIndex = props.zIndex or 1
	UIKit.corner(card, props.radius or Theme.Radius.Card)
	UIKit.stroke(card, Theme.StrokeWidth, props.tone or Palette.Gold, 0.15)
	card.Parent = props.parent
	if props.shadow then
		UIKit.shadow(card, nil, Palette.Night, card.ZIndex)
	end
	return card
end

export type PanelProps = {
	parent: Instance?,
	name: string?,
	size: UDim2?,
	position: UDim2?,
	anchorPoint: Vector2?,
	style: string?,
	radius: number?,
	shadow: boolean?,
	zIndex: number?,
}

-- Panel: the card family in the Enamel tone for larger surfaces. Old style
-- names ("paper", "ink", "holo") all resolve to the same dark kit panel.
function UIKit.panel(props: PanelProps): Frame
	local panel = UIKit.card({
		parent = props.parent,
		name = props.name or "Panel",
		size = props.size,
		position = props.position,
		-- Panels stay centred by default like the old UIKit.panel, while cards
		-- default to a top-left anchor for HUD layout rects.
		anchorPoint = props.anchorPoint or Vector2.new(0.5, 0.5),
		tone = if props.style == "holo" then Palette.Cold else Palette.Gold,
		radius = props.radius or Theme.Radius.Panel,
		shadow = props.shadow,
		zIndex = props.zIndex,
		transparency = UIKit.Kit.PanelTransparency,
	})
	panel.BackgroundColor3 = Palette.Enamel
	panel.BackgroundTransparency = 0.03
	if props.style == "paper" or props.style == "ink" or props.style == "holo" then
		-- Night header wash, same radius, so panels read as panels without grey.
		local wash = Instance.new("Frame")
		wash.Name = "PanelWash"
		wash.BackgroundColor3 = Palette.Night
		wash.BackgroundTransparency = 0.45
		wash.BorderSizePixel = 0
		wash.Size = UDim2.new(1, 0, 0, 34)
		wash.ZIndex = panel.ZIndex
		wash.Parent = panel
		UIKit.corner(wash, Theme.Radius.Panel)
	end
	return panel
end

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
	label.TextColor3 = props.color or Palette.Gold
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

export type BigNumberProps = {
	parent: Instance?,
	name: string?,
	text: string,
	size: UDim2?,
	position: UDim2?,
	anchorPoint: Vector2?,
	color: Color3?,
	textSize: number?,
	alignment: Enum.TextXAlignment?,
	zIndex: number?,
}

-- Big number: the one loud numeric readout in the kit (clock, reward).
function UIKit.bigNumber(props: BigNumberProps): TextLabel
	return UIKit.label({
		parent = props.parent,
		name = props.name or "BigNumber",
		text = props.text,
		size = props.size,
		position = props.position,
		anchorPoint = props.anchorPoint,
		font = Theme.Font.Mono,
		textSize = props.textSize or Theme.Size.Number,
		color = props.color or Palette.Gold,
		alignment = props.alignment or Enum.TextXAlignment.Left,
		zIndex = props.zIndex,
	})
end

export type TagProps = {
	parent: Instance?,
	name: string?,
	text: string,
	color: Color3?,
	position: UDim2?,
	anchorPoint: Vector2?,
	zIndex: number?,
	layoutOrder: number?,
}

-- Tag: a small outlined label used for counters and state chips.
function UIKit.tag(props: TagProps): (Frame, (string, Color3?) -> ())
	local holder = Instance.new("Frame")
	holder.Name = props.name or "Tag"
	holder.AutomaticSize = Enum.AutomaticSize.X
	holder.Size = UDim2.fromOffset(0, 24)
	holder.Position = props.position or UDim2.new(0, 0, 0, 0)
	holder.AnchorPoint = props.anchorPoint or Vector2.new(0, 0)
	holder.BackgroundColor3 = Palette.Night
	holder.BackgroundTransparency = 0.18
	holder.BorderSizePixel = 0
	holder.ZIndex = props.zIndex or 3
	if props.layoutOrder then
		holder.LayoutOrder = props.layoutOrder
	end
	UIKit.corner(holder, Theme.Radius.Small)
	UIKit.stroke(holder, Theme.StrokeWidth, props.color or Palette.Cold, 0.35)
	UIKit.padding(holder, nil, Theme.Pad.S, nil)

	local label = UIKit.label({
		text = props.text,
		parent = holder,
		font = Theme.Font.Mono,
		textSize = Theme.Size.Small,
		color = props.color or Palette.Cold,
		size = UDim2.fromOffset(0, 24),
		alignment = Enum.TextXAlignment.Center,
		zIndex = holder.ZIndex,
	})
	label.AutomaticSize = Enum.AutomaticSize.X
	label.Size = UDim2.fromOffset(0, 24)

	holder.Parent = props.parent
	local function set(text: string, color: Color3?)
		label.Text = text
		if color then
			label.TextColor3 = color
			local outline = holder:FindFirstChildOfClass("UIStroke")
			if outline then
				outline.Color = color
			end
		end
	end
	return holder, set
end

export type ChipProps = {
	parent: Instance?,
	text: string,
	color: Color3?,
	position: UDim2?,
	anchorPoint: Vector2?,
	zIndex: number?,
}

function UIKit.chip(props: ChipProps): (Frame, (string, Color3?) -> ())
	return UIKit.tag({
		parent = props.parent,
		name = "Chip",
		text = props.text,
		color = props.color or Palette.Cold,
		position = props.position,
		anchorPoint = props.anchorPoint,
		zIndex = props.zIndex or 3,
	})
end

export type BarProps = {
	parent: Instance?,
	name: string?,
	value: number?,
	size: UDim2?,
	position: UDim2?,
	anchorPoint: Vector2?,
	color: Color3?,
	trackColor: Color3?,
	zIndex: number?,
}

-- Thin bar: Night track, one fill, one radius. Returns the frame and setter.
function UIKit.bar(props: BarProps): (Frame, (number, Color3?) -> ())
	local holder = Instance.new("Frame")
	holder.Name = props.name or "Bar"
	holder.Size = props.size or UDim2.new(1, 0, 0, 6)
	holder.Position = props.position or UDim2.new(0, 0, 0, 0)
	holder.AnchorPoint = props.anchorPoint or Vector2.new(0, 0)
	holder.BackgroundColor3 = props.trackColor or Palette.Night
	holder.BackgroundTransparency = 0.25
	holder.BorderSizePixel = 0
	holder.ZIndex = props.zIndex or 2
	UIKit.corner(holder, Theme.Radius.Pill)
	UIKit.stroke(holder, Theme.StrokeWidth, Palette.Cold, 0.65)

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.new(math.clamp(props.value or 0, 0, 1), 0, 1, 0)
	fill.BackgroundColor3 = props.color or Palette.Gold
	fill.BorderSizePixel = 0
	fill.ZIndex = holder.ZIndex
	UIKit.corner(fill, Theme.Radius.Pill)
	fill.Parent = holder

	holder.Parent = props.parent
	return holder,
		function(alpha: number, color: Color3?)
			fill.Size = UDim2.new(math.clamp(alpha, 0, 1), 0, 1, 0)
			if color then
				fill.BackgroundColor3 = color
			end
		end
end

function UIKit.progress(props: {
	parent: Instance?,
	value: number,
	size: UDim2?,
	position: UDim2?,
	anchorPoint: Vector2?,
	color: Color3?,
	zIndex: number?,
}): (Frame, (number) -> ())
	local bar, setBar = UIKit.bar({
		parent = props.parent,
		name = "Progress",
		value = props.value,
		size = props.size or UDim2.new(1, 0, 0, 6),
		position = props.position,
		anchorPoint = props.anchorPoint,
		color = props.color or Palette.Gold,
		zIndex = props.zIndex or 2,
	})
	return bar, function(alpha: number)
		setBar(alpha)
	end
end

export type PipRowProps = {
	parent: Instance?,
	name: string?,
	pips: { { kind: string, on: boolean } }?,
	size: number?,
	gap: number?,
	color: Color3?,
	offColor: Color3?,
	position: UDim2?,
	anchorPoint: Vector2?,
	zIndex: number?,
}

-- Diamond pip row: one rotated square per charge. Call setPips with
-- SignalRules.chargePips(flares, bandages).
function UIKit.pipRow(props: PipRowProps): (Frame, ({ { kind: string, on: boolean } }) -> ())
	local pipSize = props.size or 6
	local gap = props.gap or 3
	local pips: { { kind: string, on: boolean } } = props.pips or {}
	local row = Instance.new("Frame")
	row.Name = props.name or "PipRow"
	row.BackgroundTransparency = 1
	row.BorderSizePixel = 0
	row.AnchorPoint = props.anchorPoint or Vector2.new(0, 0)
	row.Size = UDim2.fromOffset(math.max(1, #pips * (pipSize + gap)), pipSize + 2)
	row.Position = props.position or UDim2.new(0, 0, 0, 0)
	row.ZIndex = props.zIndex or 4

	local nodes: { Frame } = {}
	for index, pip in ipairs(pips) do
		local node = Instance.new("Frame")
		node.Name = `Pip_{pip.kind}_{index}`
		node.AnchorPoint = Vector2.new(0.5, 0.5)
		node.Position = UDim2.fromOffset(index * (pipSize + gap) - (pipSize + gap) / 2, (pipSize + 2) / 2)
		node.Size = UDim2.fromOffset(pipSize, pipSize)
		node.Rotation = 45
		node.BorderSizePixel = 0
		node.BackgroundColor3 = Palette.Cold
		node.BackgroundTransparency = if pip.on then 0 else 0.78
		node.ZIndex = row.ZIndex
		UIKit.corner(node, 1)
		local outline = UIKit.stroke(node, 1, Palette.Cold, 0.55)
		if pip.on and pip.kind == "bandage" then
			node.BackgroundColor3 = Palette.Gold
			outline.Color = Palette.Gold
			outline.Transparency = 0.2
		end
		node.Parent = row
		table.insert(nodes, node)
	end

	row.Parent = props.parent
	local function setPips(nextPips: { { kind: string, on: boolean } })
		for index, node in ipairs(nodes) do
			local pip = nextPips[index]
			if pip == nil then
				node.Visible = false
			else
				node.Visible = true
				local outline = node:FindFirstChildOfClass("UIStroke")
				if pip.on then
					if pip.kind == "bandage" then
						node.BackgroundColor3 = Palette.Gold
						node.BackgroundTransparency = 0.05
						if outline then
							outline.Color = Palette.Gold
							outline.Transparency = 0.2
						end
					else
						node.BackgroundColor3 = Palette.Cold
						node.BackgroundTransparency = 0.05
						if outline then
							outline.Color = Palette.Cold
							outline.Transparency = 0.2
						end
					end
				else
					node.BackgroundColor3 = Palette.Cold
					node.BackgroundTransparency = 0.78
					if outline then
						outline.Color = Palette.Cold
						outline.Transparency = 0.55
					end
				end
			end
		end
	end
	return row, setPips
end

-- Segmented ring built from short frames (no texture, no image asset).
-- Returns the ring frame and a setter(progress 0..1, color).
function UIKit.ring(
	parent: Instance,
	props: {
		name: string?,
		size: number,
		thickness: number?,
		segments: number?,
		color: Color3?,
		position: UDim2?,
		anchorPoint: Vector2?,
		zIndex: number?,
		inset: number?,
	}
): (Frame, (number, Color3?) -> ())
	local size = props.size
	local thickness = props.thickness or 2
	local count = props.segments or 24
	local ring = Instance.new("Frame")
	ring.Name = props.name or "Ring"
	ring.BackgroundTransparency = 1
	ring.BorderSizePixel = 0
	ring.Size = UDim2.fromOffset(size, size)
	ring.AnchorPoint = props.anchorPoint or Vector2.new(0, 0)
	ring.Position = props.position or UDim2.fromOffset(0, 0)
	ring.ZIndex = props.zIndex or 4

	local center = size / 2
	local radius = size / 2 - thickness / 2
	local arc = math.pi * 2 * radius
	local segLen = math.max(1.4, arc / count - 1.2)
	local segs: { Frame } = {}
	for index = 0, count - 1 do
		local angle = (index / count) * math.pi * 2 - math.pi / 2
		local seg = Instance.new("Frame")
		seg.Name = `Seg{index}`
		seg.AnchorPoint = Vector2.new(0.5, 0.5)
		seg.Position = UDim2.fromOffset(
			math.floor(center + math.cos(angle) * radius + 0.5),
			math.floor(center + math.sin(angle) * radius + 0.5)
		)
		seg.Size = UDim2.fromOffset(segLen, thickness)
		seg.Rotation = math.deg(angle) + 90
		seg.BorderSizePixel = 0
		seg.BackgroundColor3 = Palette.Cold
		seg.BackgroundTransparency = 0.8
		seg.ZIndex = ring.ZIndex
		seg.Parent = ring
		table.insert(segs, seg)
	end

	ring.Parent = parent
	local function setRing(progress: number, color: Color3?)
		local fillCount = math.floor(math.clamp(progress, 0, 1) * count + 0.5)
		local lit = color or Palette.Cold
		for index, seg in segs do
			if index <= fillCount then
				seg.BackgroundColor3 = lit
				seg.BackgroundTransparency = 0.05
			else
				seg.BackgroundColor3 = Palette.Cold
				seg.BackgroundTransparency = 0.84
			end
		end
	end
	setRing(0, props.color)
	return ring, setRing
end

-- Draw a simple vector icon from kit frames. No asset ids.
function UIKit.icon(parent: Instance, name: string, iconName: string, size: number, color: Color3?): Frame
	local tint = color or Palette.Gold
	local root = Instance.new("Frame")
	root.Name = name
	root.BackgroundTransparency = 1
	root.BorderSizePixel = 0
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = UDim2.fromScale(0.5, 0.5)
	root.Size = UDim2.fromOffset(size, size)
	root.ZIndex = (parent :: GuiObject).ZIndex + 1

	local function bar(
		partName: string,
		w: number,
		h: number,
		x: number,
		y: number,
		rotation: number?,
		round: boolean?,
		outline: boolean?
	): Frame
		local part = Instance.new("Frame")
		part.Name = partName
		part.AnchorPoint = Vector2.new(0.5, 0.5)
		part.Position = UDim2.fromOffset(x, y)
		part.Size = UDim2.fromOffset(w, h)
		part.Rotation = rotation or 0
		part.BorderSizePixel = 0
		if outline then
			part.BackgroundTransparency = 1
			UIKit.stroke(part, Theme.StrokeWidth, tint, 0.05)
		else
			part.BackgroundColor3 = tint
			part.BackgroundTransparency = 0
		end
		if round then
			UIKit.corner(part, Theme.Radius.Pill)
		end
		part.ZIndex = root.ZIndex
		part.Parent = root
		return part
	end

	local s = size
	local c = size / 2
	if iconName == "swing" or iconName == "baton" then
		bar("Baton", math.floor(s * 0.72), math.max(2, math.floor(s * 0.14)), c, c, -42, true)
		bar(
			"Tip",
			math.max(3, math.floor(s * 0.16)),
			math.max(3, math.floor(s * 0.22)),
			c + s * 0.24,
			c - s * 0.24,
			-42,
			true
		)
		bar(
			"Guard",
			math.max(2, math.floor(s * 0.22)),
			math.max(2, math.floor(s * 0.1)),
			c - s * 0.17,
			c + s * 0.17,
			48,
			true
		)
	elseif iconName == "dodge" then
		for i = 0, 1 do
			local x = c - s * 0.2 + i * s * 0.32
			bar(
				`ChevronA{i}`,
				math.floor(s * 0.38),
				math.max(2, math.floor(s * 0.11)),
				x - s * 0.06,
				c - s * 0.14,
				45,
				true
			)
			bar(
				`ChevronB{i}`,
				math.floor(s * 0.38),
				math.max(2, math.floor(s * 0.11)),
				x - s * 0.06,
				c + s * 0.14,
				-45,
				true
			)
		end
	elseif iconName == "flare" then
		bar("FlareCore", math.floor(s * 0.32), math.floor(s * 0.32), c, c, 45, false, false)
		bar("FlareH", math.floor(s * 0.62), math.max(2, math.floor(s * 0.08)), c, c, 0, true)
		bar("FlareV", math.max(2, math.floor(s * 0.08)), math.floor(s * 0.62), c, c, 0, true)
	elseif iconName == "pack" then
		bar("PackBody", math.floor(s * 0.54), math.floor(s * 0.46), c, c + s * 0.05, 0, true)
		bar("PackHandle", math.floor(s * 0.26), math.max(2, math.floor(s * 0.16)), c, c - s * 0.24, 0, true, true)
		bar("PackLatch", math.floor(s * 0.16), math.max(2, math.floor(s * 0.07)), c, c + s * 0.02, 0, true)
	elseif iconName == "search" then
		bar("Lens", math.floor(s * 0.44), math.floor(s * 0.44), c - s * 0.1, c - s * 0.1, 0, true, true)
		bar("Handle", math.floor(s * 0.34), math.max(2, math.floor(s * 0.12)), c + s * 0.2, c + s * 0.2, 45, true)
	elseif iconName == "bandage" then
		bar("CrossH", math.floor(s * 0.56), math.max(2, math.floor(s * 0.16)), c, c, 0, true)
		bar("CrossV", math.max(2, math.floor(s * 0.16)), math.floor(s * 0.56), c, c, 0, true)
	elseif iconName == "lantern" or iconName == "gift" then
		bar("LanternBody", math.floor(s * 0.34), math.floor(s * 0.36), c, c + s * 0.06, 0, true)
		bar("LanternCap", math.floor(s * 0.48), math.max(2, math.floor(s * 0.12)), c, c - s * 0.18, 0, true)
		bar("LanternLoop", math.floor(s * 0.22), math.max(2, math.floor(s * 0.1)), c, c - s * 0.3, 0, true, true)
	elseif iconName == "pause" then
		bar("PauseL", math.max(2, math.floor(s * 0.16)), math.floor(s * 0.52), c - s * 0.16, c, 0, true)
		bar("PauseR", math.max(2, math.floor(s * 0.16)), math.floor(s * 0.52), c + s * 0.16, c, 0, true)
	elseif iconName == "stickLeft" or iconName == "stickRight" then
		bar("StickRing", math.floor(s * 0.86), math.floor(s * 0.86), c, c, 0, true, true)
		local knobX = if iconName == "stickLeft" then c - s * 0.16 else c + s * 0.16
		bar("StickKnob", math.floor(s * 0.32), math.floor(s * 0.32), knobX, c - s * 0.04, 0, true)
	else
		bar("Dot", math.floor(s * 0.28), math.floor(s * 0.28), c, c, 45, false)
	end
	root.Parent = parent
	return root
end

-- Recolour an icon built by UIKit.icon (bars and outlines).
function UIKit.tintIcon(root: Instance, color: Color3)
	for _, child in root:GetDescendants() do
		if child:IsA("Frame") then
			if child.BackgroundTransparency < 1 then
				child.BackgroundColor3 = color
			end
			local outline = child:FindFirstChildOfClass("UIStroke")
			if outline then
				outline.Color = color
			end
		end
	end
end

export type ButtonProps = {
	text: string,
	parent: Instance?,
	size: UDim2?,
	position: UDim2?,
	anchorPoint: Vector2?,
	variant: string?,
	tone: Color3?,
	round: boolean?,
	icon: string?,
	iconOnly: boolean?,
	iconSize: number?,
	font: Font?,
	textSize: number?,
	onActivated: (() -> ())?,
	layoutOrder: number?,
	name: string?,
	silent: boolean?,
	zIndex: number?,
	transparent: boolean?,
}

function UIKit.button(props: ButtonProps): TextButton
	local button = Instance.new("TextButton")
	button.Name = props.name or "Button"
	button.Text = if props.iconOnly == true then "" else props.text
	button.FontFace = props.font or Theme.Font.Holo
	button.TextSize = props.textSize or Theme.Size.Label
	button.AutoButtonColor = false
	button.Size = props.size or UDim2.fromOffset(160, Theme.TouchTarget)
	button.Position = props.position or UDim2.new(0, 0, 0, 0)
	button.AnchorPoint = props.anchorPoint or Vector2.new(0, 0)
	button.BorderSizePixel = 0
	button.LayoutOrder = props.layoutOrder or 0
	button.ZIndex = props.zIndex or 2
	button.BackgroundColor3 = Palette.Night
	button.BackgroundTransparency = if props.transparent then 1 else 0.08
	button.TextColor3 = props.tone or Palette.Gold

	local round = props.round == true
	UIKit.corner(button, if round then Theme.Radius.Pill else Theme.Radius.Small)
	UIKit.stroke(button, Theme.StrokeWidth, props.tone or Palette.Gold, if props.variant == "ghost" then 0.65 else 0.2)

	if props.icon and props.icon ~= "" then
		UIKit.icon(button, "Icon", props.icon, props.iconSize or 22, props.tone or Palette.Gold)
	end
	if props.variant == "primary" then
		button.BackgroundColor3 = Palette.Gold
		button.BackgroundTransparency = 0.0
		button.TextColor3 = Palette.Night
		local outline = button:FindFirstChildOfClass("UIStroke")
		if outline then
			outline.Color = Palette.Gold
			outline.Transparency = 0
		end
	elseif props.variant == "secondary" then
		button.BackgroundColor3 = Palette.Enamel
		button.BackgroundTransparency = 0.08
		button.TextColor3 = Palette.Gold
	elseif props.variant == "ghost" then
		button.BackgroundTransparency = 1
	end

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

export type ToggleProps = {
	parent: Instance?,
	label: string,
	value: boolean,
	onChanged: ((boolean) -> ())?,
	layoutOrder: number?,
}

-- Label + pill switch. Returns a setter so external changes stay in sync.
function UIKit.toggle(props: ToggleProps): (Frame, (boolean) -> ())
	local baseZ = if props.parent and props.parent:IsA("GuiObject") then (props.parent :: GuiObject).ZIndex + 1 else 2
	local row = Instance.new("Frame")
	row.Name = "Toggle_" .. props.label
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, Theme.TouchTarget)
	row.LayoutOrder = props.layoutOrder or 0
	row.ZIndex = baseZ

	UIKit.label({
		text = props.label,
		parent = row,
		font = Theme.Font.Body,
		textSize = Theme.Size.Body,
		color = Palette.Gold,
		size = UDim2.new(1, -70, 1, 0),
		zIndex = baseZ + 1,
	})

	local switch = Instance.new("TextButton")
	switch.Name = "Switch"
	switch.AutoButtonColor = false
	switch.Text = ""
	switch.AnchorPoint = Vector2.new(1, 0.5)
	switch.Position = UDim2.new(1, 0, 0.5, 0)
	switch.Size = UDim2.fromOffset(52, 28)
	switch.BorderSizePixel = 0
	switch.BackgroundColor3 = if props.value then Palette.Gold else Palette.Enamel
	switch.LayoutOrder = row.LayoutOrder
	switch.ZIndex = baseZ + 1
	UIKit.corner(switch, Theme.Radius.Pill)
	UIKit.stroke(switch, Theme.StrokeWidth, if props.value then Palette.Gold else Palette.Cold, 0.25)
	switch.Parent = row

	local knob = Instance.new("Frame")
	knob.Name = "Knob"
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.Position = if props.value then UDim2.fromScale(0.74, 0.5) else UDim2.fromScale(0.28, 0.5)
	knob.Size = UDim2.fromScale(0.36, 0.66)
	knob.BackgroundColor3 = if props.value then Palette.Night else Palette.Cold
	knob.BorderSizePixel = 0
	knob.ZIndex = baseZ + 2
	UIKit.corner(knob, Theme.Radius.Pill)
	knob.Parent = switch

	local state = props.value

	local function render(on: boolean, animate: boolean)
		state = on
		local goal = if on then UDim2.fromScale(0.74, 0.5) else UDim2.fromScale(0.28, 0.5)
		local fill = if on then Palette.Gold else Palette.Enamel
		if animate and UIKit.motionEnabled() then
			UIKit.tween(
				knob,
				Theme.Motion.Fast,
				{ Position = goal, BackgroundColor3 = if on then Palette.Night else Palette.Cold }
			)
			UIKit.tween(switch, Theme.Motion.Fast, { BackgroundColor3 = fill })
		else
			knob.Position = goal
			knob.BackgroundColor3 = if on then Palette.Night else Palette.Cold
			switch.BackgroundColor3 = fill
		end
		local outline = switch:FindFirstChildOfClass("UIStroke")
		if outline then
			outline.Color = if on then Palette.Gold else Palette.Cold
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

-- Label + value readout + track. Drag or click the track.
function UIKit.slider(props: SliderProps): (Frame, (number) -> ())
	local minValue = props.min or 0
	local maxValue = props.max or 1
	local value = math.clamp(props.value, minValue, maxValue)
	local baseZ = if props.parent and props.parent:IsA("GuiObject") then (props.parent :: GuiObject).ZIndex + 1 else 2

	local row = Instance.new("Frame")
	row.Name = "Slider_" .. props.label
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, 58)
	row.LayoutOrder = props.layoutOrder or 0
	row.ZIndex = baseZ

	UIKit.label({
		text = props.label,
		parent = row,
		font = Theme.Font.Body,
		textSize = Theme.Size.Body,
		color = Palette.Gold,
		size = UDim2.new(1, -60, 0, 20),
		zIndex = baseZ + 1,
	})

	local readout = UIKit.label({
		text = `{math.round(value * 100)}%`,
		parent = row,
		font = Theme.Font.Mono,
		textSize = Theme.Size.Small,
		color = Palette.Cold,
		size = UDim2.fromOffset(54, 20),
		position = UDim2.new(1, -54, 0, 0),
		alignment = Enum.TextXAlignment.Right,
		zIndex = baseZ + 1,
	})

	local track = Instance.new("Frame")
	track.Name = "Track"
	track.BackgroundColor3 = Palette.Night
	track.BackgroundTransparency = 0.25
	track.BorderSizePixel = 0
	track.Position = UDim2.fromOffset(0, 30)
	track.Size = UDim2.new(1, 0, 0, 8)
	track.Active = true
	track.ZIndex = baseZ + 1
	UIKit.corner(track, Theme.Radius.Pill)
	UIKit.stroke(track, Theme.StrokeWidth, Palette.Cold, 0.55)
	track.Parent = row

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.new((value - minValue) / math.max(0.0001, maxValue - minValue), 0, 1, 0)
	fill.BackgroundColor3 = Palette.Gold
	fill.BorderSizePixel = 0
	fill.ZIndex = baseZ + 2
	UIKit.corner(fill, Theme.Radius.Pill)
	fill.Parent = track

	local knob = Instance.new("Frame")
	knob.Name = "Knob"
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.Position = UDim2.new(fill.Size.X.Scale, 0, 0.5, 0)
	knob.Size = UDim2.fromOffset(16, 16)
	knob.BackgroundColor3 = Palette.Gold
	knob.BorderSizePixel = 0
	knob.ZIndex = baseZ + 3
	UIKit.corner(knob, Theme.Radius.Pill)
	UIKit.stroke(knob, Theme.StrokeWidth, Palette.Night, 0)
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
	track.InputEnded:Connect(function(input: InputObject)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			dragging = false
		end
	end)

	row.Parent = props.parent
	return row,
		function(newValue: number)
			setFromX((math.clamp(newValue, minValue, maxValue) - minValue) / (maxValue - minValue), false)
		end
end

export type SegmentedProps = {
	parent: Instance?,
	label: string,
	options: { { value: string, label: string } },
	value: string,
	onChanged: ((string) -> ())?,
	layoutOrder: number?,
}

-- Label + row of kit buttons. Used for Effects Quality (low / medium / high).
function UIKit.segmented(props: SegmentedProps): (Frame, (string) -> ())
	local baseZ = if props.parent and props.parent:IsA("GuiObject") then (props.parent :: GuiObject).ZIndex + 1 else 2
	local row = Instance.new("Frame")
	row.Name = "Segmented_" .. props.label
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, Theme.TouchTarget)
	row.LayoutOrder = props.layoutOrder or 0
	row.ZIndex = baseZ

	UIKit.label({
		text = props.label,
		parent = row,
		font = Theme.Font.Body,
		textSize = Theme.Size.Body,
		color = Palette.Gold,
		size = UDim2.new(0.42, -6, 1, 0),
		zIndex = baseZ + 1,
	})

	local group = Instance.new("Frame")
	group.Name = "Options"
	group.BackgroundTransparency = 1
	group.BorderSizePixel = 0
	group.AnchorPoint = Vector2.new(1, 0.5)
	group.Position = UDim2.new(1, 0, 0.5, 0)
	group.Size = UDim2.new(0.58, 0, 0, 34)
	group.ZIndex = baseZ + 1
	group.Parent = row
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0, Theme.Gap.XS)
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = group

	local buttons: { [string]: TextButton } = {}
	local current = props.value
	local function render()
		for value, button in buttons do
			local selected = value == current
			button.TextColor3 = if selected then Palette.Night else Palette.Cold
			button.BackgroundColor3 = if selected then Palette.Gold else Palette.Night
			button.BackgroundTransparency = if selected then 0 else 0.12
			local outline = button:FindFirstChildOfClass("UIStroke")
			if outline then
				outline.Color = if selected then Palette.Gold else Palette.Cold
				outline.Transparency = if selected then 0 else 0.45
			end
		end
	end

	for index, option in props.options do
		local button = UIKit.button({
			parent = group,
			name = "Option_" .. option.value,
			text = option.label,
			size = UDim2.new(1 / #props.options, -4, 0, 32),
			layoutOrder = index,
			textSize = Theme.Size.Micro,
			silent = true,
			tone = Palette.Cold,
			zIndex = baseZ + 2,
			onActivated = function()
				if current == option.value then
					return
				end
				current = option.value
				click()
				render()
				if props.onChanged then
					props.onChanged(option.value)
				end
			end,
		})
		buttons[option.value] = button
	end
	render()

	row.Parent = props.parent
	return row,
		function(value: string)
			local nextButton: TextButton? = buttons[value]
			if nextButton ~= nil then
				current = value
				render()
			end
		end
end

-- Soft edge fade: one palette-coloured gradient strip that melts an edge of
-- a screen into the Night ground. Built with a UIGradient, no texture.
function UIKit.softEdgeFade(
	parent: Instance,
	edge: string,
	props: {
		name: string?,
		thickness: number?,
		color: Color3?,
		zIndex: number?,
		transparency: number?,
	}?
): Frame
	local options: {
		name: string?,
		thickness: number?,
		color: Color3?,
		zIndex: number?,
		transparency: number?,
	} = if props
		then props
		else {}
	local frame = Instance.new("Frame")
	frame.Name = options.name or `EdgeFade_{edge}`
	frame.BackgroundColor3 = options.color or Palette.Night
	frame.BorderSizePixel = 0
	frame.ZIndex = options.zIndex or 1
	local thickness = options.thickness or 44
	if edge == "top" then
		frame.Position = UDim2.fromScale(0, 0)
		frame.Size = UDim2.new(1, 0, 0, thickness)
	elseif edge == "bottom" then
		frame.Position = UDim2.new(0, 0, 1, -thickness)
		frame.Size = UDim2.new(1, 0, 0, thickness)
	elseif edge == "left" then
		frame.Position = UDim2.fromScale(0, 0)
		frame.Size = UDim2.new(0, thickness, 1, 0)
	else
		frame.Position = UDim2.new(1, -thickness, 0, 0)
		frame.Size = UDim2.new(0, thickness, 1, 0)
	end
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = if edge == "left" then 0 elseif edge == "right" then 180 elseif edge == "top" then 90 else -90
	local edgeTransparency = options.transparency or 0
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, edgeTransparency),
		NumberSequenceKeypoint.new(1, 1),
	})
	gradient.Parent = frame
	frame.Parent = parent
	return frame
end

-- Caption: small Mono line with an optional tag, in the kit. Supports both
-- the new props form and the old (parent, tag, text) call.
function UIKit.caption(parentOrProps: any, oldTag: string?, oldText: string?): any
	if typeof(parentOrProps) == "table" then
		local props = parentOrProps
		local box = UIKit.card({
			parent = props.parent,
			name = props.name or "Caption",
			size = props.size or UDim2.fromOffset(240, 36),
			position = props.position,
			anchorPoint = props.anchorPoint,
			transparency = 0.2,
			zIndex = props.zIndex,
		})
		local text = UIKit.label({
			parent = box,
			name = "CaptionText",
			text = props.text or "",
			font = Theme.Font.Mono,
			textSize = props.textSize or Theme.Size.Small,
			color = props.color or Palette.Cold,
			size = UDim2.new(1, -Theme.Pad.L * 2, 1, 0),
			position = UDim2.fromOffset(Theme.Pad.M, 0),
			zIndex = box.ZIndex + 1,
		})
		return box, text
	end
	local parent = parentOrProps :: Instance
	local tag = oldTag or ""
	local text = oldText or ""
	local row = Instance.new("Frame")
	row.Name = "Caption"
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, 20)
	row.Parent = parent
	local tagLabel = UIKit.label({
		text = tag,
		parent = row,
		font = Theme.Font.Mono,
		textSize = Theme.Size.Micro,
		color = Palette.Cold,
		size = UDim2.fromOffset(64, 20),
	})
	local body = UIKit.label({
		text = text,
		parent = row,
		font = Theme.Font.Body,
		textSize = Theme.Size.Small,
		color = Palette.Gold,
		size = UDim2.new(1, -70, 0, 20),
		position = UDim2.fromOffset(70, 0),
	})
	return body, tagLabel
end

-- System-voice bar: dark card, mono text with a typewriter reveal.
function UIKit.systemVoice(parent: Instance, position: UDim2, size: UDim2): (Frame, (string) -> ())
	local bar = UIKit.card({
		parent = parent,
		name = "SystemVoice",
		size = size,
		position = position,
		anchorPoint = Vector2.new(0.5, 0),
		transparency = 0.18,
		radius = Theme.Radius.Panel,
		zIndex = 4,
	})
	UIKit.padding(bar, nil, Theme.Pad.M, Theme.Pad.S)

	UIKit.label({
		text = "SYSTEM //",
		parent = bar,
		font = Theme.Font.Holo,
		textSize = Theme.Size.Small,
		color = Palette.Cold,
		size = UDim2.new(1, 0, 0, 16),
		zIndex = bar.ZIndex + 1,
	})

	local body = UIKit.label({
		text = "",
		parent = bar,
		font = Theme.Font.Mono,
		textSize = Theme.Size.Mono,
		color = Palette.Gold,
		size = UDim2.new(1, 0, 1, -18),
		position = UDim2.new(0, 0, 0, 18),
		wrapped = true,
		zIndex = bar.ZIndex + 1,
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
	local toast = UIKit.label({
		parent = parent,
		name = "Toast",
		text = " " .. text .. " ",
		font = Theme.Font.Holo,
		textSize = Theme.Size.Label,
		color = Palette.Gold,
		alignment = Enum.TextXAlignment.Center,
		size = UDim2.fromOffset(0, 34),
		zIndex = 20,
	})
	toast.AnchorPoint = Vector2.new(0.5, 0)
	toast.Position = UDim2.new(0.5, 0, 0, 56)
	toast.AutomaticSize = Enum.AutomaticSize.X
	toast.BackgroundColor3 = Palette.Night
	toast.BackgroundTransparency = 0.12
	UIKit.corner(toast, Theme.Radius.Small)
	UIKit.stroke(toast, Theme.StrokeWidth, color or Palette.Gold, 0.15)
	UIKit.padding(toast, nil, Theme.Pad.M, nil)
	if toastHook then
		toastHook()
	end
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
