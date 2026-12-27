--!strict
--[[
	LoadingTitle.luau
	Creates the title block, the tilted glass fourth wall panel, the story and percent
	labels and the shutter wipe frames for LoadingScreen. Returns the handles the
	animator drives. See docs/design/title-sequence.md.
--]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local MenuData = require(Shared:WaitForChild("MenuData"))
local Palette = require(Shared:WaitForChild("Palette"))
local Theme = require(Shared:WaitForChild("Theme"))
local LoadingLayout = require(script.Parent:WaitForChild("LoadingLayout"))
local GOLD = Palette.StarGold
local CYAN = Palette.CyanHolo
local PAPER = Palette.Paper
local STAR_CYAN = Color3.fromHex("#BFD8FF")
local PANEL_BLUE = Color3.fromHex("#0C2A6E")
local PHASE = MenuData.Loading.Phase

local function make(className: string, props: { [string]: any }?): any
	local inst = Instance.new(className) :: any
	if props then
		for key, value in props do
			inst[key] = value
		end
	end
	return inst
end
local function circle(frame: Frame)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = frame
end
local function stroke(frame: Frame, color: Color3, thickness: number, alpha: number): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Transparency = alpha
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = frame
	return s
end

local LoadingTitle = {}

export type Handles = { [string]: any }

export type Options = { title: string, lineName: string }

function LoadingTitle.build(root: Frame, gui: ScreenGui, options: Options): Handles
	-- ============================================================== title block

	local title = make("TextLabel", {
		Name = "Title",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Text = options.title,
		FontFace = Theme.Font.Holo,
		TextColor3 = GOLD,
		TextScaled = true,
		TextTransparency = 1,
		ZIndex = 20,
		Parent = root,
	})
	local titleLimit = Instance.new("UITextSizeConstraint")
	titleLimit.MaxTextSize = 60
	titleLimit.MinTextSize = 14
	titleLimit.Parent = title
	local titleScale = Instance.new("UIScale")
	titleScale.Scale = 1.18
	titleScale.Parent = title

	local titleGhost = make("TextLabel", {
		Name = "TitleGhost",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Text = options.title,
		FontFace = Theme.Font.Holo,
		TextColor3 = CYAN,
		TextScaled = true,
		TextTransparency = 1,
		ZIndex = 19,
		Parent = root,
	})
	local titleGhostLimit = Instance.new("UITextSizeConstraint")
	titleGhostLimit.MaxTextSize = 60
	titleGhostLimit.MinTextSize = 14
	titleGhostLimit.Parent = titleGhost

	local titleRule = make("Frame", {
		Name = "GoldRule",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(0, 2),
		BorderSizePixel = 0,
		BackgroundColor3 = GOLD,
		ZIndex = 20,
		Parent = root,
	})
	local ruleGlow = Instance.new("UIStroke")
	ruleGlow.Color = GOLD
	ruleGlow.Thickness = 4
	ruleGlow.Transparency = 0.75
	ruleGlow.Parent = titleRule

	local serial = make("TextLabel", {
		Name = "Serial",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Text = "",
		FontFace = Theme.Font.Holo,
		TextColor3 = PAPER,
		TextScaled = true,
		ZIndex = 20,
		Parent = root,
	})
	local serialLimit = Instance.new("UITextSizeConstraint")
	serialLimit.MaxTextSize = 18
	serialLimit.MinTextSize = 8
	serialLimit.Parent = serial

	local tagline = make("TextLabel", {
		Name = "Tagline",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Text = MenuData.Loading.Tagline,
		FontFace = Theme.Font.Mono,
		TextColor3 = CYAN,
		TextTransparency = 1,
		TextScaled = true,
		ZIndex = 20,
		Parent = root,
	})
	local taglineLimit = Instance.new("UITextSizeConstraint")
	taglineLimit.MaxTextSize = 14
	taglineLimit.MinTextSize = 7
	taglineLimit.Parent = tagline

	-- ============================================================== fourth wall glass panel

	local bracketRig = make("Frame", {
		Name = "FourthWallRig",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Rotation = -4,
		ZIndex = 18,
		Parent = root,
	})

	local bracketPanel = make("Frame", {
		Name = "FourthWallPanel",
		BackgroundColor3 = PANEL_BLUE,
		BackgroundTransparency = 0.58,
		BorderSizePixel = 0,
		ZIndex = 18,
		Parent = bracketRig,
	})
	local bracketCorner = Instance.new("UICorner")
	bracketCorner.CornerRadius = UDim.new(0, 2)
	bracketCorner.Parent = bracketPanel
	stroke(bracketPanel, CYAN, 1, 0.25)
	local panelGradient = Instance.new("UIGradient")
	panelGradient.Rotation = 90
	panelGradient.Color = ColorSequence.new(Color3.fromHex("#123E9A"), Color3.fromHex("#071129"))
	panelGradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(1, 0.7),
	})
	panelGradient.Parent = bracketPanel

	-- Glass sheen: a diagonal bright band across the panel.
	local bracketSheen = make("Frame", {
		Name = "PanelSheen",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromHex("#DCEBFF"),
		BackgroundTransparency = 0.9,
		BorderSizePixel = 0,
		ZIndex = 19,
		Parent = bracketRig,
	})
	local sheenCorner = Instance.new("UICorner")
	sheenCorner.CornerRadius = UDim.new(0, 2)
	sheenCorner.Parent = bracketSheen
	local sheenGradient = Instance.new("UIGradient")
	sheenGradient.Rotation = 28
	sheenGradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.42, 1),
		NumberSequenceKeypoint.new(0.5, 0.55),
		NumberSequenceKeypoint.new(0.58, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	sheenGradient.Parent = bracketSheen

	local bracketGlyph = make("Frame", {
		Name = "SystemGlyph",
		Size = UDim2.fromOffset(4, 4),
		BorderSizePixel = 0,
		BackgroundColor3 = GOLD,
		BackgroundTransparency = 0.05,
		ZIndex = 21,
		Parent = bracketRig,
	})
	circle(bracketGlyph)

	local bracketCorners: { Frame } = {}
	for corner = 1, LoadingLayout.FramePlan.bracketCorners do
		local mark = make("Frame", {
			Name = "BracketCorner" .. corner,
			Size = UDim2.fromOffset(11, 11),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ZIndex = 21,
			Parent = bracketRig,
		})
		stroke(mark, GOLD, 2, 0.1)
		table.insert(bracketCorners, mark)
	end

	local bracketLines: { TextLabel } = {}
	for index = 1, LoadingLayout.FramePlan.bracketLines do
		local label = make("TextLabel", {
			Name = options.lineName .. index,
			BackgroundTransparency = 1,
			Text = "",
			FontFace = Theme.Font.Mono,
			TextColor3 = if index == 1 then GOLD elseif index == 2 then PAPER else GOLD,
			TextTransparency = 0.05,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			ZIndex = 21,
			Parent = bracketRig,
		})
		table.insert(bracketLines, label)
	end

	-- ============================================================== story, percent, phase line

	local story = make("TextLabel", {
		Name = "StoryLine",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Text = "",
		RichText = true,
		FontFace = Theme.Font.Mono,
		TextColor3 = PAPER,
		TextTransparency = 0.15,
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 20,
		Parent = root,
	})
	local storyLimit = Instance.new("UITextSizeConstraint")
	storyLimit.MaxTextSize = 14
	storyLimit.MinTextSize = 8
	storyLimit.Parent = story

	local percentLabel = make("TextLabel", {
		Name = "HubPercent",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Text = "0%",
		FontFace = Theme.Font.Mono,
		TextColor3 = PAPER,
		TextScaled = true,
		ZIndex = 22,
		Parent = root,
	})
	local percentLimit = Instance.new("UITextSizeConstraint")
	percentLimit.MaxTextSize = 26
	percentLimit.MinTextSize = 10
	percentLimit.Parent = percentLabel

	local progressLabel = make("TextLabel", {
		Name = "ProgressLabel",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Text = LoadingLayout.progressLabel(PHASE.Loading, 0),
		FontFace = Theme.Font.Mono,
		TextColor3 = STAR_CYAN,
		TextTransparency = 0.1,
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 20,
		Parent = root,
	})
	local progressLimit = Instance.new("UITextSizeConstraint")
	progressLimit.MaxTextSize = 14
	progressLimit.MinTextSize = 7
	progressLimit.Parent = progressLabel

	-- Real progress bar under the dial: a dark track, a gold fill and a small
	-- bright head that rides the end of the fill. LoadingScreen drives the fill
	-- from the real load, so the bar and the percent never disagree.
	local barTrack = make("Frame", {
		Name = "ProgressTrack",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BorderSizePixel = 0,
		BackgroundColor3 = Color3.fromHex("#061024"),
		BackgroundTransparency = 0.35,
		ZIndex = 20,
		Parent = root,
	})
	local barCorner = Instance.new("UICorner")
	barCorner.CornerRadius = UDim.new(1, 0)
	barCorner.Parent = barTrack
	local barStroke = Instance.new("UIStroke")
	barStroke.Color = STAR_CYAN
	barStroke.Thickness = 1
	barStroke.Transparency = 0.7
	barStroke.Parent = barTrack

	local barFill = make("Frame", {
		Name = "ProgressFill",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.fromScale(0, 1),
		BorderSizePixel = 0,
		BackgroundColor3 = GOLD,
		ZIndex = 21,
		Parent = barTrack,
	})
	local barFillCorner = Instance.new("UICorner")
	barFillCorner.CornerRadius = UDim.new(1, 0)
	barFillCorner.Parent = barFill
	local barGradient = Instance.new("UIGradient")
	barGradient.Rotation = 0
	barGradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromHex("#E0A040")),
		ColorSequenceKeypoint.new(0.6, GOLD),
		ColorSequenceKeypoint.new(1, Color3.fromHex("#FFF1CC")),
	})
	barGradient.Parent = barFill

	local barHead = make("Frame", {
		Name = "ProgressHead",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.fromOffset(7, 7),
		BorderSizePixel = 0,
		BackgroundColor3 = Color3.fromHex("#FFF6DC"),
		ZIndex = 22,
		Parent = barTrack,
	})
	local barHeadCorner = Instance.new("UICorner")
	barHeadCorner.CornerRadius = UDim.new(1, 0)
	barHeadCorner.Parent = barHead

	-- ============================================================== shutter and fade

	local shutterTop = make("Frame", {
		Name = "ShutterTop",
		AnchorPoint = Vector2.new(0.5, 1),
		Size = UDim2.fromOffset(0, 0),
		BorderSizePixel = 0,
		BackgroundColor3 = Color3.fromRGB(0, 0, 0),
		ZIndex = 99,
		Parent = gui,
	})
	local shutterBottom = make("Frame", {
		Name = "ShutterBottom",
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromOffset(0, 0),
		BorderSizePixel = 0,
		BackgroundColor3 = Color3.fromRGB(0, 0, 0),
		ZIndex = 99,
		Parent = gui,
	})
	local fade = make("Frame", {
		Name = "Fade",
		Size = UDim2.fromScale(1, 1),
		BorderSizePixel = 0,
		BackgroundColor3 = Color3.fromRGB(0, 0, 0),
		BackgroundTransparency = 1,
		ZIndex = 100,
		Parent = gui,
	})

	return {
		title = title,
		titleLimit = titleLimit,
		titleScale = titleScale,
		titleGhost = titleGhost,
		titleGhostLimit = titleGhostLimit,
		titleRule = titleRule,
		ruleGlow = ruleGlow,
		serial = serial,
		serialLimit = serialLimit,
		tagline = tagline,
		taglineLimit = taglineLimit,
		bracketRig = bracketRig,
		bracketPanel = bracketPanel,
		bracketCorner = bracketCorner,
		panelGradient = panelGradient,
		bracketSheen = bracketSheen,
		sheenCorner = sheenCorner,
		sheenGradient = sheenGradient,
		bracketGlyph = bracketGlyph,
		bracketCorners = bracketCorners,
		bracketLines = bracketLines,
		story = story,
		storyLimit = storyLimit,
		percentLabel = percentLabel,
		percentLimit = percentLimit,
		progressLabel = progressLabel,
		progressLimit = progressLimit,
		barTrack = barTrack,
		barFill = barFill,
		barHead = barHead,
		shutterTop = shutterTop,
		shutterBottom = shutterBottom,
		fade = fade,
	}
end

return LoadingTitle
