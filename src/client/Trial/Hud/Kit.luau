--!strict
--[[
	Kit.luau (client/Trial/Hud)
	Shared HUD colours, layout helpers and small widgets moved from TrialHud.luau.
--]]
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Palette = require(Shared:WaitForChild("Palette"))
local Theme = require(Shared:WaitForChild("Theme"))
local TrialData = require(Shared:WaitForChild("TrialData"))
local SoundHooks = require(script.Parent.Parent.Parent:WaitForChild("Audio"):WaitForChild("SoundHooks"))
local TrialLayout = require(Shared:WaitForChild("TrialLayout"))

type Rect = TrialLayout.Rect
local Kit = {}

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

local buttonPress: { [TextButton]: () -> () } = {}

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
	-- Round 8: every button answers the mouse. Hover brightens the glass and the
	-- stroke; a press dips it for a frame, so the panels read as designed.
	button.MouseEnter:Connect(function()
		if button.BackgroundTransparency < 1 then
			button.BackgroundTransparency = 0.02
			stroke.Transparency = 0.1
		end
	end)
	button.MouseLeave:Connect(function()
		button.BackgroundTransparency = if button:GetAttribute("Dimmed") == true then 0.5 else 0.12
		stroke.Transparency = 0.45
	end)
	button.MouseButton1Down:Connect(function()
		button.BackgroundTransparency = 0.3
	end)
	button.MouseButton1Up:Connect(function()
		button.BackgroundTransparency = if button:GetAttribute("Dimmed") == true then 0.5 else 0.12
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
