--!strict
--[[
	MenuFx.luau
	The gold window reveal for MenuUI: a warm glass pane with a gold frame that scales
	up and fades as MenuScene dollies the camera through the 3D gate.
--]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Palette = require(Shared:WaitForChild("Palette"))
local TweenService = game:GetService("TweenService")
local UIKit = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UIKit"))

local GOLD = Palette.StarGold
local WARM_LIGHT = Color3.fromHex("#FFE2B0")

local MenuFx = {}

function MenuFx.reveal(gui: ScreenGui, lowTier: boolean, isDestroyed: () -> boolean): ()
	-- Reduce Motion keeps the reveal instant: no overlay, straight into the menu.
	if not UIKit.motionEnabled() then
		return
	end
	-- Reveal: push through the gold window into the platform. The overlay is a warm
	-- glass pane with a gold frame; it scales up and fades as MenuScene dollies the
	-- camera through the 3D gate, so the menu is revealed, not cut to.
	local revealRoot = Instance.new("CanvasGroup")
	revealRoot.Name = "WindowReveal"
	revealRoot.AnchorPoint = Vector2.new(0.5, 0.5)
	revealRoot.Position = UDim2.fromScale(0.5, 0.5)
	revealRoot.Size = UDim2.fromScale(1, 1)
	revealRoot.BackgroundTransparency = 1
	revealRoot.BorderSizePixel = 0
	revealRoot.ZIndex = 70
	revealRoot.Parent = gui
	local revealScale = Instance.new("UIScale")
	revealScale.Scale = 1
	revealScale.Parent = revealRoot
	for side = 1, 2 do
		local pane = Instance.new("Frame")
		pane.Name = "RevealPane" .. side
		pane.AnchorPoint = Vector2.new(0.5, 0.5)
		pane.Position = UDim2.fromScale(if side == 1 then 0.25 else 0.75, 0.5)
		pane.Size = UDim2.fromScale(0.5, 1)
		pane.BackgroundColor3 = WARM_LIGHT
		pane.BackgroundTransparency = 0.72
		pane.BorderSizePixel = 0
		pane.ZIndex = 71
		pane.Parent = revealRoot
		local paneGradient = Instance.new("UIGradient")
		paneGradient.Rotation = 90
		paneGradient.Color = ColorSequence.new(Color3.fromHex("#FFF0CC"), Color3.fromHex("#C98A3A"))
		paneGradient.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.15),
			NumberSequenceKeypoint.new(0.55, 0.45),
			NumberSequenceKeypoint.new(1, 0.78),
		})
		paneGradient.Parent = pane
	end
	local bars = {
		{ name = "RevealTop", ax = 0.5, ay = 0, px = 0.5, py = 0, sx = 1, sy = 0, w = 1, h = 0.06 },
		{ name = "RevealBottom", ax = 0.5, ay = 1, px = 0.5, py = 1, sx = 1, sy = 0, w = 1, h = 0.06 },
		{ name = "RevealLeft", ax = 0, ay = 0.5, px = 0, py = 0.5, sx = 0, sy = 1, w = 0.035, h = 1 },
		{ name = "RevealRight", ax = 1, ay = 0.5, px = 1, py = 0.5, sx = 0, sy = 1, w = 0.035, h = 1 },
		{ name = "RevealMullion", ax = 0.5, ay = 0.5, px = 0.5, py = 0.5, sx = 0, sy = 1, w = 0.022, h = 1 },
		{ name = "RevealTransom", ax = 0.5, ay = 0.5, px = 0.5, py = 0.5, sx = 1, sy = 0, w = 1, h = 0.026 },
	}
	for _, spec in bars do
		local bar = Instance.new("Frame")
		bar.Name = spec.name
		bar.AnchorPoint = Vector2.new(spec.ax, spec.ay)
		bar.Position = UDim2.fromScale(spec.px, spec.py)
		bar.Size = UDim2.fromScale(spec.w, spec.h)
		bar.BackgroundColor3 = GOLD
		bar.BorderSizePixel = 0
		bar.ZIndex = 72
		bar.Parent = revealRoot
		local barGradient = Instance.new("UIGradient")
		barGradient.Rotation = if spec.sx == 1 then 0 else 90
		barGradient.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromHex("#FFF1CC")),
			ColorSequenceKeypoint.new(0.5, Color3.fromHex("#FFC857")),
			ColorSequenceKeypoint.new(1, Color3.fromHex("#E0A040")),
		})
		barGradient.Parent = bar
	end
	local revealSeconds = if lowTier then 1.2 else 1.8
	TweenService:Create(
		revealScale,
		TweenInfo.new(revealSeconds, Enum.EasingStyle.Quart, Enum.EasingDirection.InOut),
		{ Scale = 3.6 }
	):Play()
	TweenService:Create(
		revealRoot,
		TweenInfo.new(revealSeconds, Enum.EasingStyle.Quart, Enum.EasingDirection.InOut),
		{ GroupTransparency = 1 }
	):Play()
	task.delay(revealSeconds + 0.15, function()
		if not isDestroyed() and revealRoot then
			revealRoot.Visible = false
		end
	end)
end

return MenuFx
