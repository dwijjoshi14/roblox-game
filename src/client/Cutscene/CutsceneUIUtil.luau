--!strict
--[[
	CutsceneUIUtil.luau
	Shared colours, type helpers and motion-aware tweens for the cutscene UI
	modules (CutsceneUI, CutsceneUITitle, CutsceneUIStage, CutsceneUIGlass).
	Reduce Motion sets every tween to zero seconds, so every panel change is
	instant while the end state stays the same.
--]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local CutsceneData = require(Shared:WaitForChild("CutsceneData"))
local Ease = require(Shared:WaitForChild("Ease"))
local Palette = require(Shared:WaitForChild("Palette"))
local Theme = require(Shared:WaitForChild("Theme"))
local UIKit = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UIKit"))

local GOLD = Palette.StarGold
local CYAN = Palette.CyanHolo
local PAPER = Palette.Paper
local INK = Palette.Ink
local STAR_CYAN = Color3.fromHex("#BFD8FF")
local DEEP = Color3.fromHex("#03060F")
local DEEP_PANEL = Color3.fromHex("#061024")

-- Motion-aware tween: Reduce Motion sets the same end state at once.
local function tween(instance: Instance, duration: number, props: { [string]: any }, style: Enum.EasingStyle?): Tween
	local seconds = if UIKit.motionEnabled() then duration else 0
	local raw = string.lower(tostring(style or Enum.EasingStyle.Quad))
	local key = string.match(raw, "%.([%a]+)$") or "quad"
	return Ease.tween(instance, seconds, props, key, "out")
end

local function label(parent: Instance, text: string, font: Font, size: number, color: Color3): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Text = text
	l.FontFace = font
	l.TextSize = size
	l.TextColor3 = color
	l.TextWrapped = false
	l.Parent = parent
	return l
end

local function box(parent: Instance, name: string, color: Color3, transparency: number?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundColor3 = color
	f.BackgroundTransparency = transparency or 0
	f.BorderSizePixel = 0
	f.Parent = parent
	return f
end

-- A paper page rectangle for the foreground layer.
local function paperPage(parent: Instance): Frame
	local page = Instance.new("Frame")
	page.Name = "Page"
	page.AnchorPoint = Vector2.new(0.5, 0.5)
	page.BackgroundColor3 = PAPER
	page.BackgroundTransparency = 0.82
	page.BorderSizePixel = 0
	page.ZIndex = 4
	page.Parent = parent
	local line = Instance.new("Frame")
	line.Name = "Ink"
	line.AnchorPoint = Vector2.new(0.5, 0.5)
	line.Position = UDim2.fromScale(0.5, 0.5)
	line.Size = UDim2.fromScale(0.56, 0.08)
	line.BackgroundColor3 = INK
	line.BackgroundTransparency = 0.55
	line.BorderSizePixel = 0
	line.Parent = page
	return page
end

return {
	GOLD = GOLD,
	CYAN = CYAN,
	PAPER = PAPER,
	INK = INK,
	STAR_CYAN = STAR_CYAN,
	DEEP = DEEP,
	DEEP_PANEL = DEEP_PANEL,
	tween = tween,
	label = label,
	box = box,
	paperPage = paperPage,
	TEXT = CutsceneData.Texts,
	TUNING = CutsceneData.Tuning,
	Theme = Theme,
	UIKit = UIKit,
}
