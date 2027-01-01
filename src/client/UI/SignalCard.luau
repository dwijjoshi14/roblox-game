--!strict
--[[
	SignalCard.luau (client/UI)
	The trial announcement signature card. The trial name, the clock and one
	short existing Signal line arrive on a slow card reveal with a thin gold
	rule drawing across and a soft settle. The card lasts under 2.5 seconds
	(SignalRules.Announcement.TotalSeconds) and any input dismisses it early.
	It never becomes Active, so play and HUD buttons stay live underneath.

	Motion: 0.3 s in, 0.2 s out; Reduce Motion keeps the fades and drops the
	scale/slide draw. Sound: the existing system message chime.
--]]

local UserInputService = game:GetService("UserInputService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Palette = require(Shared:WaitForChild("Palette"))
local SignalRules = require(Shared:WaitForChild("SignalRules"))
local Theme = require(Shared:WaitForChild("Theme"))
local SoundHooks = require(script.Parent.Parent:WaitForChild("Audio"):WaitForChild("SoundHooks"))

local UIKit = require(script.Parent:WaitForChild("UIKit"))

export type Announcement = {
	title: string,
	clock: string,
	line: string,
}

export type Card = {
	root: Frame,
	card: Frame,
	show: (self: Card, info: Announcement) -> (),
	dismiss: (self: Card) -> (),
	destroy: (self: Card) -> (),
	isShown: (self: Card) -> boolean,
}

local SignalCard = {}

local function fadeLabel(label: TextLabel, transparency: number)
	label.TextTransparency = transparency
	label.TextStrokeTransparency = math.min(1, transparency + 0.4)
end

function SignalCard.new(parent: Instance, options: { zIndex: number? }?): Card
	local baseZ = if options and options.zIndex then options.zIndex else 50

	-- Full-screen transparent layer. Active stays false so no input is blocked.
	local root = Instance.new("Frame")
	root.Name = "SignalAnnouncement"
	root.BackgroundTransparency = 1
	root.BorderSizePixel = 0
	root.Size = UDim2.fromScale(1, 1)
	root.Active = false
	root.Visible = false
	root.ZIndex = baseZ
	root.Parent = parent

	local card = UIKit.card({
		parent = root,
		name = "SignalCard",
		size = UDim2.new(0.9, 0, 0, 72),
		position = UDim2.new(0.5, 0, 0, 42),
		anchorPoint = Vector2.new(0.5, 0),
		transparency = 0.12,
		radius = Theme.Radius.Card,
		zIndex = baseZ + 1,
		active = false,
	})
	local widthLimit = Instance.new("UISizeConstraint")
	widthLimit.MaxSize = Vector2.new(560, 400)
	widthLimit.Parent = card
	local scale = Instance.new("UIScale")
	scale.Parent = card

	local kicker = UIKit.label({
		parent = card,
		name = "SignalKicker",
		text = "SIGNAL",
		font = Theme.Font.Holo,
		textSize = Theme.Size.Micro,
		color = Palette.Gold,
		size = UDim2.new(0.5, -12, 0, 16),
		position = UDim2.fromOffset(12, 6),
		zIndex = baseZ + 2,
	})
	local clock = UIKit.bigNumber({
		parent = card,
		name = "AnnounceClock",
		text = "0:00",
		color = Palette.Gold,
		textSize = 26,
		size = UDim2.new(0.5, -12, 0, 24),
		position = UDim2.new(1, -12, 0, 4),
		anchorPoint = Vector2.new(1, 0),
		alignment = Enum.TextXAlignment.Right,
		zIndex = baseZ + 2,
	})
	local title = UIKit.label({
		parent = card,
		name = "AnnounceTitle",
		text = "",
		font = Theme.Font.Holo,
		textSize = 16,
		color = Palette.Gold,
		size = UDim2.new(1, -24, 0, 20),
		position = UDim2.fromOffset(12, 22),
		zIndex = baseZ + 2,
	})
	local line = UIKit.label({
		parent = card,
		name = "AnnounceLine",
		text = "",
		font = Theme.Font.Body,
		textSize = Theme.Size.Small,
		color = Palette.Cold,
		size = UDim2.new(1, -24, 0, 14),
		position = UDim2.fromOffset(12, 42),
		zIndex = baseZ + 2,
	})
	local rule = Instance.new("Frame")
	rule.Name = "GoldRule"
	rule.BackgroundColor3 = Palette.Gold
	rule.BorderSizePixel = 0
	rule.AnchorPoint = Vector2.new(0, 0)
	rule.Position = UDim2.fromOffset(12, 60)
	rule.Size = UDim2.new(0, 0, 0, 1.5)
	rule.ZIndex = baseZ + 2
	rule.Parent = card

	local shown = false
	local token = 0
	local inputConn: RBXScriptConnection? = nil
	local dismissing = false
	local cardOutline = card:FindFirstChildOfClass("UIStroke")

	local function setFade(alpha: number)
		card.BackgroundTransparency = alpha
		if cardOutline then
			cardOutline.Transparency = math.min(1, alpha + 0.03)
		end
		fadeLabel(kicker, alpha)
		fadeLabel(clock, alpha)
		fadeLabel(title, alpha)
		fadeLabel(line, alpha)
		rule.BackgroundTransparency = alpha
	end

	local function disconnectInput()
		if inputConn then
			inputConn:Disconnect()
			inputConn = nil
		end
	end

	local self: Card = {
		root = root,
		card = card,
		show = function() end,
		dismiss = function() end,
		destroy = function() end,
		isShown = function()
			return shown
		end,
	}

	self.dismiss = function(_self: Card)
		if not shown or dismissing then
			return
		end
		dismissing = true
		token += 1
		local mine = token
		disconnectInput()
		local outSeconds = SignalRules.Announcement.OutSeconds
		if not UIKit.motionEnabled() then
			outSeconds = 0
		end
		UIKit.tween(card, outSeconds, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad)
		if cardOutline then
			UIKit.tween(cardOutline, outSeconds, { Transparency = 1 }, Enum.EasingStyle.Quad)
		end
		for _, label in { kicker, clock, title, line } do
			UIKit.tween(label, outSeconds, { TextTransparency = 1, TextStrokeTransparency = 1 }, Enum.EasingStyle.Quad)
		end
		UIKit.tween(rule, outSeconds, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad)
		task.delay(if outSeconds > 0 then outSeconds + 0.02 else 0, function()
			if mine ~= token then
				return
			end
			shown = false
			dismissing = false
			root.Visible = false
			card.Visible = false
		end)
	end

	self.show = function(_self: Card, info: Announcement)
		token += 1
		local mine = token
		shown = true
		dismissing = false
		root.Visible = true
		card.Visible = true

		local rootSize = if parent:IsA("GuiObject") then parent.AbsoluteSize else Vector2.new(1280, 720)
		local rect = SignalRules.announcementCardRect(rootSize.X, rootSize.Y)
		local compact = rect.compact
		local cardH = rect.h
		card.Size = UDim2.fromOffset(rect.w, cardH)
		card.Position = UDim2.fromOffset(rect.x + math.floor(rect.w / 2), rect.y)
		rule.Position = UDim2.fromOffset(12, cardH - 9)

		title.Text = info.title
		title.TextSize = if compact
			then math.clamp(math.floor((rect.w - 24) / math.max(1, #info.title * 0.72)), 11, 16)
			else 22
		title.Position = UDim2.fromOffset(12, if compact then 21 else 30)
		title.Size = UDim2.new(1, -24, 0, if compact then 17 else 26)
		clock.Text = info.clock
		clock.TextSize = if compact then 20 else 34
		clock.Size = UDim2.new(0.5, -12, 0, if compact then 20 else 30)
		line.Text = info.line
		line.TextSize = if compact then Theme.Size.Micro else Theme.Size.Body
		line.Position = UDim2.fromOffset(12, if compact then 40 else 64)
		line.Size = UDim2.new(1, -24, 0, if compact then 14 else 22)
		kicker.Position = UDim2.fromOffset(12, if compact then 4 else 8)
		kicker.TextSize = if compact then 9 else Theme.Size.Small

		setFade(1)
		scale.Scale = if UIKit.motionEnabled() then 0.97 else 1
		local inSeconds = SignalRules.Announcement.InSeconds
		if not UIKit.motionEnabled() then
			-- Reduce Motion keeps a plain fade, dropped to a short cut.
			inSeconds = 0.12
		end
		UIKit.tween(card, inSeconds, { BackgroundTransparency = 0.03 }, Enum.EasingStyle.Quad)
		if cardOutline then
			UIKit.tween(cardOutline, inSeconds, { Transparency = 0.08 }, Enum.EasingStyle.Quad)
		end
		for _, label in { kicker, clock, title, line } do
			UIKit.tween(label, inSeconds, { TextTransparency = 0, TextStrokeTransparency = 0.4 }, Enum.EasingStyle.Quad)
		end
		rule.Size = UDim2.new(0, 0, 0, 1.5)
		if UIKit.motionEnabled() then
			UIKit.tween(scale, inSeconds, { Scale = 1 }, Enum.EasingStyle.Quad)
			task.delay(0.08, function()
				if mine ~= token or not shown then
					return
				end
				rule.BackgroundTransparency = 0
				UIKit.tween(
					rule,
					SignalRules.Announcement.LineSeconds,
					{ Size = UDim2.new(1, -24, 0, 1.5) },
					Enum.EasingStyle.Quart
				)
			end)
		else
			scale.Scale = 1
			rule.BackgroundTransparency = 0
			rule.Size = UDim2.new(1, -24, 0, 1.5)
		end

		SoundHooks.play("SFX_Sys_MessageAppear_01", 0.6)

		disconnectInput()
		inputConn = UserInputService.InputBegan:Connect(function()
			if shown then
				self.dismiss(self)
			end
		end)

		-- Auto-dismiss under 2.5 s total, even when the player gives no input.
		task.delay(SignalRules.Announcement.TotalSeconds, function()
			if mine == token and shown then
				self.dismiss(self)
			end
		end)
	end

	self.destroy = function(_self: Card)
		token += 1
		disconnectInput()
		shown = false
		root:Destroy()
	end

	return self
end

return SignalCard
