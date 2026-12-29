--!strict
--[[
	hover.client.luau (HoverHarness)

	Round 10 hover proof. Studio Play in the phone emulator does not deliver a
	mouse hover to GUI rows, so this tiny harness draws the three pack/kiosk row
	states with the exact values TrialHud uses (lines 954-957, 1001-1005 and
	1599-1602, 1647-1650):

	  normal   Background GLASS_DARK (7,14,24) 0.25   stroke hidden (1)
	  hover    Background HOVER_ROW (22,44,78) 0.05   gold stroke 0.0
	  selected Background HOVER_ROW (22,44,78) 0.05   gold stroke 0.35

	Nothing here is imported by the game. Open harness/hover.project.json in
	Studio and press Play to see the fill and the gold edge.
--]]

local Players = game:GetService("Players")
local Palette = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Palette"))

local GLASS_DARK = Color3.fromRGB(7, 14, 24)
local HOVER_ROW = Color3.fromRGB(22, 44, 78)
local GOLD = Palette.StarGold
local SOFT = Color3.fromRGB(150, 180, 200)

local player = Players.LocalPlayer
local gui = Instance.new("ScreenGui")
gui.Name = "HoverHarness"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local backdrop = Instance.new("Frame")
backdrop.Size = UDim2.fromScale(1, 1)
backdrop.BackgroundColor3 = Color3.fromRGB(5, 10, 20)
backdrop.BorderSizePixel = 0
backdrop.Parent = gui

local title = Instance.new("TextLabel")
title.Text = "PACK/KIOSK ROW STATES  //  TrialHud highlight values"
title.Font = Enum.Font.Code
title.TextSize = 13
title.TextColor3 = GOLD
title.TextXAlignment = Enum.TextXAlignment.Left
title.BackgroundTransparency = 1
title.Position = UDim2.fromOffset(16, 12)
title.Size = UDim2.new(1, -32, 0, 18)
title.Parent = backdrop

local states = {
	{ name = "NORMAL", bg = GLASS_DARK, bgTrans = 0.25, stroke = 1 },
	{ name = "HOVER", bg = HOVER_ROW, bgTrans = 0.05, stroke = 0.0 },
	{ name = "SELECTED", bg = HOVER_ROW, bgTrans = 0.05, stroke = 0.35 },
}

for index, state in states do
	local x = 16 + (index - 1) * 180
	local caption = Instance.new("TextLabel")
	caption.Text = state.name
	caption.Font = Enum.Font.Code
	caption.TextSize = 12
	caption.TextColor3 = if index == 2 then GOLD else SOFT
	caption.BackgroundTransparency = 1
	caption.Position = UDim2.fromOffset(x, 48)
	caption.Size = UDim2.fromOffset(170, 16)
	caption.Parent = backdrop

	local row = Instance.new("Frame")
	row.Name = "Row_" .. state.name
	row.BackgroundColor3 = state.bg
	row.BackgroundTransparency = state.bgTrans
	row.BorderSizePixel = 0
	row.Position = UDim2.fromOffset(x, 68)
	row.Size = UDim2.fromOffset(170, 64)
	row.Parent = backdrop

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 4)
	corner.Parent = row

	local stroke = Instance.new("UIStroke")
	stroke.Color = GOLD
	stroke.Thickness = 1
	stroke.Transparency = state.stroke
	stroke.Parent = row

	local chip = Instance.new("Frame")
	chip.Size = UDim2.fromOffset(12, 12)
	chip.Position = UDim2.fromOffset(10, 10)
	chip.BackgroundColor3 = Color3.fromRGB(79, 195, 247)
	chip.BorderSizePixel = 0
	chip.Parent = row
	local chipCorner = Instance.new("UICorner")
	chipCorner.CornerRadius = UDim.new(1, 0)
	chipCorner.Parent = chip

	local name = Instance.new("TextLabel")
	name.Text = "TIN BANDAGE"
	name.Font = Enum.Font.GothamBold
	name.TextSize = 12
	name.TextColor3 = GOLD
	name.TextXAlignment = Enum.TextXAlignment.Left
	name.BackgroundTransparency = 1
	name.Position = UDim2.fromOffset(30, 8)
	name.Size = UDim2.new(1, -40, 0, 16)
	name.Parent = row

	local blurb = Instance.new("TextLabel")
	blurb.Text = "Stops one bad hit. One use per trial."
	blurb.Font = Enum.Font.Code
	blurb.TextSize = 9
	blurb.TextColor3 = SOFT
	blurb.TextXAlignment = Enum.TextXAlignment.Left
	blurb.TextWrapped = true
	blurb.BackgroundTransparency = 1
	blurb.Position = UDim2.fromOffset(30, 26)
	blurb.Size = UDim2.new(1, -40, 0, 30)
	blurb.Parent = row
end
