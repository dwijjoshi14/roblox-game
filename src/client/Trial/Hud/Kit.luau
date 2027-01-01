--!strict
--[[
	Kit.luau (client/Trial/Hud)
	HUD side of the Signal interface kit: shared colours from the locked
	palette, layout helpers, kit-dressed buttons, round icon buttons with a
	cooldown ring, and the scenario text helpers.
--]]
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Palette = require(Shared:WaitForChild("Palette"))
local Theme = require(Shared:WaitForChild("Theme"))
local TrialData = require(Shared:WaitForChild("TrialData"))
local TrialLayout = require(Shared:WaitForChild("TrialLayout"))
local UIKit = require(script.Parent.Parent.Parent:WaitForChild("UI"):WaitForChild("UIKit"))
local SoundHooks = require(script.Parent.Parent.Parent:WaitForChild("Audio"):WaitForChild("SoundHooks"))

type Rect = TrialLayout.Rect
local Kit = {}

-- One palette only. These names stay for the HUD modules.
local GLASS = Palette.Night
local GLASS_DARK = Palette.Night
local STROKE = Palette.Cold
local SOFT = Palette.Cold
local GOLD = Palette.Gold
local CYAN = Palette.Cold
local ERROR_RED = Palette.Danger
-- Extra pixels around the thumb ring that still count as a thumbstick press.
local MOVE_PAD_SLOP = 28

local function setRect(guiObject: GuiObject, r: Rect)
	guiObject.Position = UDim2.fromOffset(r.x, r.y)
	guiObject.Size = UDim2.fromOffset(r.w, r.h)
end

-- Every HUD surface is the kit card: Night ground, 1.5 px border, one radius.
local function glassFrame(parent: Instance, name: string, strokeColor: Color3?): Frame
	local frame = UIKit.card({
		parent = parent,
		name = name,
		transparency = 0.12,
		tone = strokeColor or Palette.Gold,
		radius = Theme.Radius.Panel,
		zIndex = 2,
	})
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
	local label = UIKit.label({
		parent = parent,
		name = name,
		text = text,
		font = font,
		textSize = size,
		color = color,
		size = UDim2.fromOffset(0, 0),
		zIndex = 3,
	})
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.TextTruncate = Enum.TextTruncate.AtEnd
	return label
end

local buttonPress: { [TextButton]: () -> () } = {}
local roundData: { [TextButton]: any } = {}
Kit._round = roundData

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
	button.BackgroundColor3 = Palette.Night
	button.BackgroundTransparency = 0.1
	button.BorderSizePixel = 0
	button.Text = text
	button.TextColor3 = accent
	button.FontFace = Theme.Font.Holo
	button.TextSize = 11
	button.TextWrapped = true
	button.TextYAlignment = Enum.TextYAlignment.Center
	button.Parent = parent
	UIKit.corner(button, Theme.Radius.Panel)
	local stroke = UIKit.stroke(button, Theme.StrokeWidth, accent, 0.4)
	if height then
		button.Size = UDim2.new(1, 0, 0, height)
	end
	button.MouseEnter:Connect(function()
		if button.BackgroundTransparency < 1 then
			button.BackgroundTransparency = 0.04
			stroke.Transparency = 0.1
		end
	end)
	button.MouseLeave:Connect(function()
		button.BackgroundTransparency = if button:GetAttribute("Dimmed") == true then 0.45 else 0.1
		stroke.Transparency = 0.4
	end)
	button.MouseButton1Down:Connect(function()
		button.BackgroundTransparency = 0.28
	end)
	button.MouseButton1Up:Connect(function()
		button.BackgroundTransparency = if button:GetAttribute("Dimmed") == true then 0.45 else 0.1
	end)
	local function press()
		SoundHooks.play(sound or TrialData.Sounds.Click, 0.5)
		onClick()
	end
	buttonPress[button] = press
	button.Destroying:Connect(function()
		buttonPress[button] = nil
	end)
	button.Activated:Connect(press)
	return button
end

-- Turn a HUD action button into a radial thumb button: dark disc, cold/gold
-- outline, drawn icon only, and a segmented cooldown ring that fills back.
local function decorateRoundButton(button: TextButton, iconName: string, diameter: number)
	button.Text = ""
	button.BackgroundTransparency = 1
	local oldStroke = button:FindFirstChildOfClass("UIStroke")
	if oldStroke then
		oldStroke:Destroy()
	end
	local disc = Instance.new("Frame")
	disc.Name = "Disc"
	disc.AnchorPoint = Vector2.new(0.5, 0.5)
	disc.Position = UDim2.fromScale(0.5, 0.5)
	disc.Size = UDim2.fromOffset(diameter, diameter)
	disc.BackgroundColor3 = Palette.Night
	disc.BackgroundTransparency = 0.08
	disc.BorderSizePixel = 0
	disc.ZIndex = button.ZIndex
	UIKit.corner(disc, Theme.Radius.Pill)
	local discStroke = UIKit.stroke(disc, Theme.StrokeWidth, Palette.Cold, 0.25)
	disc.Parent = button

	local icon = UIKit.icon(disc, "Icon", iconName, math.floor(diameter * 0.52), Palette.Cold)
	icon.ZIndex = disc.ZIndex + 1
	for _, child in icon:GetDescendants() do
		if child:IsA("Frame") then
			child.ZIndex = icon.ZIndex
		end
	end

	local ringParent = Instance.new("Frame")
	ringParent.Name = "RingHolder"
	ringParent.BackgroundTransparency = 1
	ringParent.AnchorPoint = Vector2.new(0.5, 0.5)
	ringParent.Position = UDim2.fromScale(0.5, 0.5)
	ringParent.Size = UDim2.fromOffset(diameter + 6, diameter + 6)
	ringParent.ZIndex = button.ZIndex + 2
	ringParent.Parent = button
	local ring, setRing = UIKit.ring(ringParent, {
		name = "CooldownRing",
		size = diameter + 6,
		thickness = 2,
		segments = 16,
		color = Palette.Cold,
		zIndex = button.ZIndex + 2,
	})
	ring.Visible = false
	button:SetAttribute("Round", true)
	roundData[button] = {
		disc = disc,
		stroke = discStroke,
		icon = icon,
		ring = ring,
		setRing = setRing,
		diameter = diameter,
		ringHolder = ringParent,
	}
end

local function setRoundDiameter(button: TextButton, diameter: number)
	local data = roundData[button]
	if data == nil then
		return
	end
	data.diameter = diameter
	data.disc.Size = UDim2.fromOffset(diameter, diameter)
	data.ringHolder.Size = UDim2.fromOffset(diameter + 6, diameter + 6)
	data.icon.Size = UDim2.fromOffset(math.floor(diameter * 0.52), math.floor(diameter * 0.52))
	data.setRing(0, Palette.Cold)
end

-- Apply the ready / dim / cooldown state to either a round touch button or
-- a desktop text button. ringProgress is 0..1 elapsed of the cooldown.
local function applyButtonState(button: TextButton, ready: boolean, cooldown: number, ringProgress: number?)
	local data = roundData[button]
	if data then
		local cooling = cooldown > 0.001
		local tone = if ready and not cooling then Palette.Gold else Palette.Cold
		data.stroke.Color = tone
		data.stroke.Transparency = if ready and not cooling then 0.05 else 0.55
		data.disc.BackgroundTransparency = if ready and not cooling then 0.06 else 0.42
		UIKit.tintIcon(data.icon, if ready and not cooling then Palette.Gold else Palette.Cold)
		data.ring.Visible = cooling
		data.ringHolder.Visible = cooling
		if cooling then
			data.setRing(ringProgress or 0, Palette.Cold)
		end
		button:SetAttribute("Dimmed", not ready or cooling)
		return
	end
	local stroke = button:FindFirstChildOfClass("UIStroke")
	local tone = if ready and cooldown <= 0.001 then Palette.Gold else Palette.Cold
	button.TextColor3 = tone
	button.BackgroundColor3 = Palette.Night
	if stroke then
		stroke.Color = tone
		stroke.Transparency = if ready then 0.25 else 0.65
	end
	button.BackgroundTransparency = if ready and cooldown <= 0.001 then 0.1 else 0.5
	button:SetAttribute("Dimmed", not ready or cooldown > 0.001)
end

-- Kept for older panel code; now only a quiet cold corner mark, no brackets
-- in the old comic style, still built from frames.
local function addBrackets(frame: Frame, size: number?): { Frame }
	local corners: { Frame } = {}
	if frame.Visible == false or size == 0 then
		return corners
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

-- Round 117 INP-01: gamepad focus and confirm press the same button closure
-- the mouse and touch use, so no action handler is duplicated.
local function pressButton(button: TextButton)
	local press = buttonPress[button]
	if press ~= nil then
		press()
	end
end

--exports
Kit.pressButton = pressButton
Kit.setRect = setRect
Kit.glassFrame = glassFrame
Kit.makeLabel = makeLabel
Kit.makeButton = makeButton
Kit.decorateRoundButton = decorateRoundButton
Kit.setRoundDiameter = setRoundDiameter
Kit.applyButtonState = applyButtonState
Kit.addBrackets = addBrackets
Kit.fill = fill
Kit.pageText = pageText
Kit.pageLabel = pageLabel
Kit.longestPageText = longestPageText
Kit.GLASS = GLASS
Kit.GLASS_DARK = GLASS_DARK
Kit.STROKE = STROKE
Kit.SOFT = SOFT
Kit.GOLD = GOLD
Kit.CYAN = CYAN
Kit.ERROR_RED = ERROR_RED
Kit.MOVE_PAD_SLOP = MOVE_PAD_SLOP

return Kit
