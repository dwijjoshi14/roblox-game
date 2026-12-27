--!strict
--[[
	CutsceneUITitle.luau
	The title card: MERIDIAN set like the menu wordmark (one gold letter per
	label, wide tracking, thin gold rule with a passing glint, cyan mono tagline)
	with a faint constellation behind it. Handles its own layout, reveal, hide
	and rule glint.
--]]

local U = require(script.Parent:WaitForChild("CutsceneUIUtil"))

local GOLD = U.GOLD
local CYAN = U.CYAN
local STAR_CYAN = U.STAR_CYAN
local Theme = U.Theme
local TEXT = U.TEXT
local UIKit = U.UIKit
local label = U.label
local tween = U.tween

local SKY_NODES = {
	{ 0.1, 0.64 },
	{ 0.21, 0.4 },
	{ 0.34, 0.54 },
	{ 0.45, 0.24 },
	{ 0.58, 0.46 },
	{ 0.72, 0.32 },
	{ 0.89, 0.58 },
}
local SKY_LINKS = {
	{ a = 1, b = 2, gold = false },
	{ a = 2, b = 3, gold = false },
	{ a = 3, b = 4, gold = false },
	{ a = 4, b = 5, gold = false },
	{ a = 5, b = 6, gold = false },
	{ a = 6, b = 7, gold = true },
}

local Title = {}

function Title.build(gui: any, ui: any): ()
	-- ------------------------------------------------------------ title constellation

	local titleSky = Instance.new("CanvasGroup")
	titleSky.Name = "TitleSky"
	titleSky.Size = UDim2.fromScale(1, 1)
	titleSky.BackgroundTransparency = 1
	titleSky.GroupTransparency = 1
	titleSky.ZIndex = 3
	titleSky.Parent = gui
	ui.titleSky = titleSky

	for index, link in SKY_LINKS do
		local line = Instance.new("Frame")
		line.Name = if link.gold then "GoldLine" else "SkyLine" .. index
		line.AnchorPoint = Vector2.new(0, 0.5)
		line.BackgroundColor3 = if link.gold then GOLD else STAR_CYAN
		line.BackgroundTransparency = if link.gold then 0.4 else 0.62
		line.BorderSizePixel = 0
		line.Size = UDim2.fromOffset(1, if link.gold then 2 else 1)
		line.Parent = titleSky
		table.insert(ui.titleSkyLines, { frame = line, a = link.a, b = link.b, gold = link.gold })
	end
	for index = 1, #SKY_NODES do
		local isGold = index == #SKY_NODES
		local star = Instance.new("Frame")
		star.Name = if isGold then "GoldStar" else "SkyStar" .. index
		star.AnchorPoint = Vector2.new(0.5, 0.5)
		local side = if isGold then 6 else if index % 2 == 0 then 4 else 3
		star.Size = UDim2.fromOffset(side, side)
		star.BackgroundColor3 = if isGold then GOLD else STAR_CYAN
		star.BackgroundTransparency = if isGold then 0.05 else 0.35
		star.BorderSizePixel = 0
		star.Parent = titleSky
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(1, 0)
		corner.Parent = star
		table.insert(ui.titleSkyNodes, star)
	end

	-- ------------------------------------------------------------ title card (menu wordmark typeset)

	local title = Instance.new("CanvasGroup")
	title.Name = "TitleCard"
	title.AnchorPoint = Vector2.new(0.5, 0.5)
	title.Position = UDim2.fromScale(0.5, 0.44)
	title.Size = UDim2.fromOffset(640, 220)
	title.BackgroundTransparency = 1
	title.GroupTransparency = 1
	title.ZIndex = 10
	title.Parent = gui
	ui.title = title

	local wordmark = Instance.new("Frame")
	wordmark.Name = "Wordmark"
	wordmark.AnchorPoint = Vector2.new(0.5, 0)
	wordmark.Position = UDim2.new(0.5, 0, 0, 0)
	wordmark.Size = UDim2.new(1, 0, 0, 120)
	wordmark.BackgroundTransparency = 1
	wordmark.BorderSizePixel = 0
	wordmark.Parent = title
	local wordmarkLayout = Instance.new("UIListLayout")
	wordmarkLayout.FillDirection = Enum.FillDirection.Horizontal
	wordmarkLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	wordmarkLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	wordmarkLayout.SortOrder = Enum.SortOrder.LayoutOrder
	wordmarkLayout.Padding = UDim.new(0, 12)
	wordmarkLayout.Parent = wordmark
	ui.wordmark = wordmark
	ui.wordmarkLayout = wordmarkLayout

	for index = 1, #TEXT.Title do
		local letter = Instance.new("TextLabel")
		letter.Name = "Letter" .. index
		letter.LayoutOrder = index
		letter.BackgroundTransparency = 1
		letter.Text = string.sub(TEXT.Title, index, index)
		letter.FontFace = Theme.Font.Holo
		letter.TextColor3 = GOLD
		letter.TextXAlignment = Enum.TextXAlignment.Center
		letter.TextYAlignment = Enum.TextYAlignment.Center
		letter.Size = UDim2.new(0, 0, 1, 0)
		letter.AutomaticSize = Enum.AutomaticSize.X
		letter.Parent = wordmark
		local grad = Instance.new("UIGradient")
		grad.Rotation = 90
		grad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromHex("#FFF0CC")),
			ColorSequenceKeypoint.new(0.55, GOLD),
			ColorSequenceKeypoint.new(1, Color3.fromHex("#E0A040")),
		})
		grad.Parent = letter
		table.insert(ui.titleLetters, letter)
	end

	local rule = Instance.new("Frame")
	rule.Name = "GoldRule"
	rule.AnchorPoint = Vector2.new(0.5, 0)
	rule.Position = UDim2.new(0.5, 0, 0, 130)
	rule.Size = UDim2.fromOffset(240, 2)
	rule.BackgroundColor3 = GOLD
	rule.BorderSizePixel = 0
	rule.Parent = title
	local ruleGradient = Instance.new("UIGradient")
	ruleGradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.22, 0.35),
		NumberSequenceKeypoint.new(0.5, 0),
		NumberSequenceKeypoint.new(0.78, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	ruleGradient.Parent = rule
	ui.titleRule = rule

	local ruleGlint = Instance.new("Frame")
	ruleGlint.Name = "RuleGlint"
	ruleGlint.AnchorPoint = Vector2.new(0.5, 0.5)
	ruleGlint.Position = UDim2.fromScale(0.5, 0.5)
	ruleGlint.Size = UDim2.fromOffset(26, 2)
	ruleGlint.BackgroundColor3 = Color3.fromHex("#FFF6DC")
	ruleGlint.BackgroundTransparency = 1
	ruleGlint.BorderSizePixel = 0
	ruleGlint.Parent = rule
	ui.titleGlint = ruleGlint

	local tagline = label(title, TEXT.Tagline, Theme.Font.Mono, 16, CYAN)
	tagline.Name = "Tagline"
	tagline.AnchorPoint = Vector2.new(0.5, 0)
	tagline.Position = UDim2.new(0.5, 0, 0, 142)
	tagline.Size = UDim2.new(1, 0, 0, 24)
	ui.tagline = tagline
end

function Title.layout(ui: any, w: number, h: number): ()
	local wordSize = math.clamp(math.floor(math.min(w * 0.088, h * 0.15)), 32, 132)
	local tracking = math.floor(wordSize * 0.18)
	local wordHeight = math.ceil(wordSize * 1.18)
	local ruleWidth = math.clamp(math.floor(w * 0.2), 140, 320)
	local tagSize = math.clamp(math.floor(wordSize * 0.2), 12, 22)
	local tagHeight = tagSize + 6
	local total = wordHeight + 10 + 2 + 10 + tagHeight
	ui.titleRuleWidth = ruleWidth
	ui.title.Size = UDim2.fromOffset(math.floor(w * 0.94), total)
	ui.wordmark.Size = UDim2.new(1, 0, 0, wordHeight)
	ui.wordmarkLayout.Padding = UDim.new(0, tracking)
	for _, letter in ui.titleLetters do
		letter.TextSize = wordSize
	end
	ui.titleRule.Position = UDim2.new(0.5, 0, 0, wordHeight + 10)
	ui.titleRule.Size = UDim2.fromOffset(ruleWidth, 2)
	ui.tagline.Position = UDim2.new(0.5, 0, 0, wordHeight + 22)
	ui.tagline.Size = UDim2.new(1, 0, 0, tagHeight)
	ui.tagline.TextSize = tagSize

	-- Constellation: same fractions as the menu sky, in the top band.
	local band = h * 0.42
	local pts: { { x: number, y: number } } = {}
	for index, node in SKY_NODES do
		local px = node[1] * w
		local py = node[2] * band
		pts[index] = { x = px, y = py }
		local star = ui.titleSkyNodes[index]
		if star then
			star.Position = UDim2.fromOffset(px, py)
		end
	end
	for _, link in ui.titleSkyLines do
		local a = pts[link.a]
		local b = pts[link.b]
		local dx = b.x - a.x
		local dy = b.y - a.y
		link.frame.Position = UDim2.fromOffset(a.x, a.y)
		link.frame.Rotation = math.deg(math.atan2(dy, dx))
		link.frame.Size = UDim2.fromOffset(math.max(1, math.sqrt(dx * dx + dy * dy)), if link.gold then 2 else 1)
	end
end

local Methods: any = {}
function Methods:_titleShow(): ()
	local title = self.title
	title.Visible = true
	self.titleSky.Visible = true
	if not UIKit.motionEnabled() then
		title.GroupTransparency = 0
		self.titleSky.GroupTransparency = 0
		self.titleRule.Size = UDim2.fromOffset(self.titleRuleWidth or 240, 2)
		self.titleGlint.BackgroundTransparency = 1
		return
	end
	title.GroupTransparency = 1
	title.Position = UDim2.fromScale(0.5, 0.452)
	tween(title, 1.0, { GroupTransparency = 0, Position = UDim2.fromScale(0.5, 0.44) }, Enum.EasingStyle.Sine)
	self.titleSky.GroupTransparency = 1
	tween(self.titleSky, 1.5, { GroupTransparency = 0 }, Enum.EasingStyle.Sine)
	-- The gold rule draws out from its centre like the menu rule.
	self.titleRule.Size = UDim2.fromOffset(14, 2)
	tween(self.titleRule, 0.95, { Size = UDim2.fromOffset(self.titleRuleWidth or 240, 2) }, Enum.EasingStyle.Quart)
end

function Methods:_titleHide(): ()
	self.titleGlint.BackgroundTransparency = 1
	if not UIKit.motionEnabled() then
		self.title.GroupTransparency = 1
		self.titleSky.GroupTransparency = 1
		return
	end
	tween(self.title, 0.8, { GroupTransparency = 1 }, Enum.EasingStyle.Sine)
	tween(self.titleSky, 0.8, { GroupTransparency = 1 }, Enum.EasingStyle.Sine)
end

function Title.show(ui: any): ()
	Methods._titleShow(ui)
end

function Title.hide(ui: any): ()
	Methods._titleHide(ui)
end

-- Title rule glint: one soft pass every 5.2 s, same rhythm as the menu.
function Title.update(ui: any, time: number, motion: boolean): ()
	local glint = ui.titleGlint
	if not glint then
		return
	end
	if motion and ui.title.GroupTransparency < 0.98 then
		local cycle = (time % 5.2) / 5.2
		local glide = math.clamp((cycle - 0.15) / 0.6, 0, 1)
		local eased = 1 - (1 - glide) * (1 - glide)
		glint.Position = UDim2.new(0.12 + eased * 0.76, 0, 0.5, 0)
		glint.BackgroundTransparency = if cycle > 0.15 and cycle < 0.75 then 0.1 else 1
	else
		glint.BackgroundTransparency = 1
	end
end

return Title
