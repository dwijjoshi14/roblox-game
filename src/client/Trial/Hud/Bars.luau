--!strict
--[[
	Bars.luau (client/Trial/Hud)
	Top bar, diamond health badge with its drain rim and charge pips, the
	scenario card, and the action buttons. All surfaces use the Signal kit.
--]]
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local InputMap = require(Shared:WaitForChild("InputMap"))
local Palette = require(Shared:WaitForChild("Palette"))
local SignalRules = require(Shared:WaitForChild("SignalRules"))
local Theme = require(Shared:WaitForChild("Theme"))
local TrialData = require(Shared:WaitForChild("TrialData"))
local SoundHooks = require(script.Parent.Parent.Parent:WaitForChild("Audio"):WaitForChild("SoundHooks"))
local UIKit = require(script.Parent.Parent.Parent:WaitForChild("UI"):WaitForChild("UIKit"))
local SignalCard = require(script.Parent.Parent.Parent:WaitForChild("UI"):WaitForChild("SignalCard"))

local Kit = require(script.Parent:WaitForChild("Kit"))
local glassFrame = Kit.glassFrame
local makeLabel = Kit.makeLabel
local makeButton = Kit.makeButton
local fill = Kit.fill
local pageText = Kit.pageText
local pageLabel = Kit.pageLabel
local SOFT = Kit.SOFT
local GOLD = Kit.GOLD
local CYAN = Kit.CYAN

local Bars = {}

function Bars.build(V: any)
	-- Soft edge fades frame the play field into the Night ground.
	UIKit.softEdgeFade(V.root, "top", { name = "TopEdgeFade", thickness = 34, zIndex = 1, transparency = 0.25 })
	UIKit.softEdgeFade(V.root, "bottom", { name = "BottomEdgeFade", thickness = 46, zIndex = 1, transparency = 0.2 })

	-- ------------------------------------------------------------ top bar
	V.bar = glassFrame(V.root, "TopBar", Palette.Cold)
	V.bar.ZIndex = 2
	V.bar.BackgroundTransparency = 0.2
	local barStroke = V.bar:FindFirstChildOfClass("UIStroke")
	if barStroke then
		barStroke.Transparency = 0.55
	end

	-- Clock: the loudest number after the health badge.
	V.timerLabel = UIKit.bigNumber({
		parent = V.bar,
		name = "Timer",
		text = TrialData.Window.Clock,
		color = Palette.Gold,
		textSize = 22,
		alignment = Enum.TextXAlignment.Center,
		zIndex = 3,
	})
	V.timerLabel.TextYAlignment = Enum.TextYAlignment.Center

	-- Health badge: diamond with the number inside, thin rim that drains cold
	-- blue to red, and a diamond pip row for the charges underneath.
	V.healthBox = Instance.new("Frame")
	V.healthBox.Name = "Health"
	V.healthBox.BackgroundTransparency = 1
	V.healthBox.BorderSizePixel = 0
	V.healthBox.ZIndex = 3
	V.healthBox.Parent = V.bar

	V.healthBadge = Instance.new("Frame")
	V.healthBadge.Name = "HealthBadge"
	V.healthBadge.BackgroundTransparency = 1
	V.healthBadge.BorderSizePixel = 0
	V.healthBadge.Size = UDim2.fromOffset(48, 44)
	V.healthBadge.Position = UDim2.fromOffset(0, 0)
	V.healthBadge.ZIndex = 4
	V.healthBadge.Parent = V.healthBox
	local healthScale = Instance.new("UIScale")
	healthScale.Parent = V.healthBadge
	healthScale.Scale = 1
	V.healthScale = healthScale

	V.healthGlow = Instance.new("Frame")
	V.healthGlow.Name = "HealthGlow"
	V.healthGlow.AnchorPoint = Vector2.new(0.5, 0.5)
	V.healthGlow.Position = UDim2.fromOffset(24, 14)
	V.healthGlow.Size = UDim2.fromOffset(34, 34)
	V.healthGlow.BackgroundColor3 = Palette.Cold
	V.healthGlow.BackgroundTransparency = 0.88
	V.healthGlow.BorderSizePixel = 0
	V.healthGlow.ZIndex = 3
	UIKit.corner(V.healthGlow, Theme.Radius.Pill)
	V.healthGlow.Parent = V.healthBadge

	V.healthDiamond = Instance.new("Frame")
	V.healthDiamond.Name = "Diamond"
	V.healthDiamond.AnchorPoint = Vector2.new(0.5, 0.5)
	V.healthDiamond.Position = UDim2.fromOffset(24, 14)
	V.healthDiamond.Size = UDim2.fromOffset(24, 24)
	V.healthDiamond.Rotation = 45
	V.healthDiamond.BackgroundColor3 = Palette.Night
	V.healthDiamond.BackgroundTransparency = 0.04
	V.healthDiamond.BorderSizePixel = 0
	V.healthDiamond.ZIndex = 5
	UIKit.corner(V.healthDiamond, Theme.Radius.Small)
	V.healthDiamondStroke = UIKit.stroke(V.healthDiamond, Theme.StrokeWidth, Palette.Gold, 0.1)
	V.healthDiamond.Parent = V.healthBadge

	local rim, setRim = UIKit.ring(V.healthBadge, {
		name = "HealthRim",
		size = 38,
		thickness = 2,
		segments = SignalRules.HealthArcSegments,
		color = Palette.Cold,
		position = UDim2.fromOffset(24, 14),
		anchorPoint = Vector2.new(0.5, 0.5),
		zIndex = 6,
	})
	V.healthRim = rim
	V.setHealthRim = setRim

	V.healthLabel = UIKit.label({
		parent = V.healthBadge,
		name = "HealthNumber",
		text = tostring(TrialData.Health.Max),
		font = Theme.Font.Mono,
		textSize = 14,
		color = Palette.Gold,
		size = UDim2.fromOffset(44, 24),
		position = UDim2.fromOffset(2, 2),
		alignment = Enum.TextXAlignment.Center,
		zIndex = 7,
	})
	V.healthLabel.TextYAlignment = Enum.TextYAlignment.Center

	-- Round 121 ST-01: the real max health from the bought Health steps.
	V.healthMaxLabel = UIKit.label({
		parent = V.healthBadge,
		name = "HealthMax",
		text = "MAX " .. tostring(TrialData.Health.Max),
		font = Theme.Font.Mono,
		textSize = 8,
		color = SOFT,
		size = UDim2.fromOffset(46, 12),
		position = UDim2.fromOffset(46, 14),
		alignment = Enum.TextXAlignment.Left,
		zIndex = 7,
	})

	local pips, setPips = UIKit.pipRow({
		parent = V.healthBadge,
		name = "ChargePips",
		pips = SignalRules.chargePips(TrialData.Flare.Count, 0),
		size = 5,
		gap = 3,
		position = UDim2.fromOffset(24, 32),
		anchorPoint = Vector2.new(0.5, 0.5),
		zIndex = 7,
	})
	V.chargePips = pips
	V.setChargePips = setPips
	V.chargePipData = SignalRules.chargePips(TrialData.Flare.Count, 0)

	-- Round 122 GFT-01: thin gold Charge bar under the diamond badge, not a new
	-- card. It lives inside the badge so it stays clear of the thumb arc.
	V.giftChargeBack = Instance.new("Frame")
	V.giftChargeBack.Name = "GiftChargeBar"
	V.giftChargeBack.BackgroundColor3 = Palette.Night
	V.giftChargeBack.BackgroundTransparency = 0.35
	V.giftChargeBack.BorderSizePixel = 0
	V.giftChargeBack.Position = UDim2.fromOffset(2, 37)
	V.giftChargeBack.Size = UDim2.fromOffset(44, 4)
	V.giftChargeBack.ZIndex = 7
	UIKit.corner(V.giftChargeBack, Theme.Radius.Pill)
	UIKit.stroke(V.giftChargeBack, 1, Palette.Gold, 0.45)
	V.giftChargeBack.Parent = V.healthBadge
	V.giftChargeFill = Instance.new("Frame")
	V.giftChargeFill.Name = "GiftChargeFill"
	V.giftChargeFill.BackgroundColor3 = Palette.Gold
	V.giftChargeFill.BackgroundTransparency = 0
	V.giftChargeFill.BorderSizePixel = 0
	V.giftChargeFill.Position = UDim2.fromOffset(0, 0)
	V.giftChargeFill.Size = UDim2.fromOffset(0, 4)
	V.giftChargeFill.ZIndex = 8
	UIKit.corner(V.giftChargeFill, Theme.Radius.Pill)
	V.giftChargeFill.Parent = V.giftChargeBack
	V.updateChargeBar = function(charge: number)
		local ratio = math.clamp(charge / 100, 0, 1)
		V.giftChargeFill.Size = UDim2.fromOffset(math.floor(44 * ratio + 0.5), 4)
	end

	V.updateHealthBadge = function(ratio: number, health: number, coldNow: boolean, maxHealth: number?)
		local low = SignalRules.healthLow(ratio)
		local mix = SignalRules.healthDangerMix(ratio)
		local rimColor = Palette.Cold:Lerp(Palette.Danger, mix)
		V.setHealthRim(ratio, rimColor)
		V.healthDiamondStroke.Color = if low then Palette.Danger elseif coldNow then Palette.Cold else Palette.Gold
		V.healthDiamondStroke.Transparency = if low then 0.05 else 0.12
		V.healthLabel.Text = tostring(math.max(0, math.floor(health + 0.5)))
		V.healthMaxLabel.Text = "MAX " .. tostring(math.floor((maxHealth or TrialData.Health.Max) + 0.5))
		V.healthLabel.TextColor3 = if low then Palette.Danger elseif coldNow then Palette.Cold else Palette.Gold
		V.healthGlow.BackgroundColor3 = rimColor
		V.healthLow = low
	end

	V.updateChargePips = function(flares: number, bandages: number)
		local data = SignalRules.chargePips(flares, bandages)
		V.chargePipData = data
		V.setChargePips(data)
		local flareLit, bandageLit = SignalRules.pipCounts(data)
		V.localPlayer:SetAttribute("HudFlarePips", flareLit)
		V.localPlayer:SetAttribute("HudBandagePips", bandageLit)
	end

	V.waveLabel =
		makeLabel(V.bar, "Wave", fill(V.Hud.Wave, { wave = 0, total = #TrialData.Waves }), Theme.Font.Holo, 9, SOFT)
	V.waveLabel.TextXAlignment = Enum.TextXAlignment.Center
	-- Marks sits quieter, near PACK (laid out by Layout on touch and desktop).
	V.marksLabel = makeLabel(V.bar, "Marks", fill(V.Hud.Marks, { marks = 0 }), Theme.Font.Mono, 10, SOFT)
	V.marksLabel.TextXAlignment = Enum.TextXAlignment.Center
	V.flaresLabel =
		makeLabel(V.bar, "Flares", fill(V.Hud.Flares, { flares = TrialData.Flare.Count }), Theme.Font.Mono, 9, SOFT)
	V.flaresLabel.TextXAlignment = Enum.TextXAlignment.Center
	-- Round 121 ST-01: real trial numbers at all times (max hp, walk, dodge, bandage).
	V.statsLabel = makeLabel(V.root, "StatsLine", "", Theme.Font.Mono, 8, SOFT)
	V.statsLabel.ZIndex = 2

	-- ------------------------------------------------------------ toast strip
	V.toast = UIKit.label({
		parent = V.root,
		name = "Toast",
		text = "",
		font = Theme.Font.Mono,
		textSize = Theme.Size.Micro,
		color = Palette.Gold,
		alignment = Enum.TextXAlignment.Center,
		size = UDim2.fromOffset(0, 0),
		zIndex = 2,
	})
	V.toast.TextWrapped = true
	V.toast.TextYAlignment = Enum.TextYAlignment.Center
	V.toast.BackgroundColor3 = Palette.Night
	V.toast.BackgroundTransparency = 0.14
	V.toast.TextTruncate = Enum.TextTruncate.None
	V.toast.Visible = false
	UIKit.corner(V.toast, Theme.Radius.Panel)
	UIKit.stroke(V.toast, Theme.StrokeWidth, Palette.Gold, 0.5)
	UIKit.padding(V.toast, nil, Theme.Pad.S, nil)

	-- ------------------------------------------------------------ scenario window
	V.panel = glassFrame(V.root, "ScenarioPanel", GOLD)
	V.panel.ZIndex = 2
	V.panelTitle = makeLabel(V.panel, "Title", V.def.Window.Title, Theme.Font.Holo, 10, GOLD)
	V.panelTitle.Position = UDim2.fromOffset(8, 5)
	V.panelTitle.Size = UDim2.new(1, -58, 0, 14)
	V.panelTitle.ZIndex = 3
	V.panelPage = makeLabel(V.panel, "Page", pageLabel(V.def, 1), Theme.Font.Mono, 9, CYAN)
	V.panelPage.Position = UDim2.new(1, -52, 0, 5)
	V.panelPage.Size = UDim2.fromOffset(46, 14)
	V.panelPage.TextXAlignment = Enum.TextXAlignment.Right
	V.panelPage.ZIndex = 3
	V.goldRule = Instance.new("Frame")
	V.goldRule.Name = "GoldRule"
	V.goldRule.BackgroundColor3 = GOLD
	V.goldRule.BorderSizePixel = 0
	V.goldRule.Position = UDim2.fromOffset(8, 21)
	V.goldRule.Size = UDim2.new(1, -16, 0, Theme.StrokeWidth)
	V.goldRule.ZIndex = 3
	V.goldRule.Parent = V.panel
	V.panelBody = makeLabel(V.panel, "Body", pageText(V.def, 1), Theme.Font.Mono, 10, Palette.Gold)
	V.panelBody.Position = UDim2.fromOffset(8, 25)
	V.panelBody.Size = UDim2.new(1, -16, 1, -30)
	V.panelBody.TextWrapped = true
	V.panelBody.TextYAlignment = Enum.TextYAlignment.Top
	V.panelBody.TextTruncate = Enum.TextTruncate.None
	V.panelBody.LineHeight = 1.05
	V.panelBody.ZIndex = 3
	V.panelTap = Instance.new("TextButton")
	V.panelTap.Name = "PageTap"
	V.panelTap.Text = ""
	V.panelTap.BackgroundTransparency = 1
	V.panelTap.Size = UDim2.fromScale(1, 1)
	V.panelTap.ZIndex = 2
	V.panelTap.Parent = V.panel
	V.panelTap.Activated:Connect(function()
		if not V.panelOpen then
			return
		end
		V.page = if V.page >= #V.def.Window.Pages then 1 else V.page + 1
		V.panelBody.Text = pageText(V.def, V.page)
		V.panelPage.Text = pageLabel(V.def, V.page)
		SoundHooks.play(TrialData.Sounds.PageTurn, 0.6)
	end)

	V.readBtn = makeButton(V.touchParent, "ReadButton", V.Hud.ReadWindow, CYAN, function()
		if V.controlsBlocked then
			return
		end
		if V.panelOpen then
			SoundHooks.play(TrialData.Sounds.WindowClose, 0.5)
		else
			SoundHooks.play(TrialData.Sounds.WindowOpen, 0.5)
		end
		V.panelOpen = not V.panelOpen
		V.relayout()
	end)
	V.readBtn.ZIndex = 3

	-- ------------------------------------------------------------ action buttons and cooldowns
	V.cooldowns = {}
	V.actionButtons = {}
	local function addCooldown(name: string, duration: number)
		V.cooldowns[name] = { duration = duration, untilAt = -10, pressedAt = -10 }
	end
	addCooldown("swing", TrialData.Baton.Cooldown)
	addCooldown("dodge", TrialData.Dodge.Cooldown)
	addCooldown("flare", 0.45)
	addCooldown("search", 0.4)
	addCooldown("bandage", 0.45)
	addCooldown("pack", 0)
	V.pressCooldown = function(name: string)
		local entry = V.cooldowns[name]
		if entry and entry.duration > 0 then
			-- Round 130: pressedAt lets the winded dodge ring stretch to the
			-- fatigue cooldown once the server snapshot confirms the row.
			entry.pressedAt = os.clock()
			entry.untilAt = entry.pressedAt + entry.duration
		end
	end
	V.cooldownRemaining = function(name: string): (number, number)
		local entry = V.cooldowns[name]
		if entry == nil or entry.duration <= 0 then
			return 0, 0
		end
		local left = entry.untilAt - os.clock()
		if left <= 0 then
			return 0, 0
		end
		return left / entry.duration, left
	end

	V.strikeBtn = makeButton(V.touchParent, "StrikeButton", V.Hud.Baton, GOLD, function()
		if V.controlsBlocked then
			return
		end
		V.pressCooldown("swing")
		V.onAction("Swing", nil)
	end)
	V.flareBtn = makeButton(
		V.touchParent,
		"FlareButton",
		fill(V.Hud.Flares, { flares = TrialData.Flare.Count }),
		GOLD,
		function()
			if V.controlsBlocked then
				return
			end
			V.pressCooldown("flare")
			V.onAction("Flare", nil)
		end
	)
	V.bandageBtn = makeButton(V.touchParent, "BandageButton", fill(V.Hud.Bandage, { bandage = 0 }), GOLD, function()
		if V.controlsBlocked then
			return
		end
		V.pressCooldown("bandage")
		V.onAction("Bandage", nil)
	end)
	V.kioskBtn = makeButton(V.touchParent, "KioskButton", V.Hud.Kiosk, GOLD, function()
		if V.controlsBlocked then
			return
		end
		V.kioskOpen = not V.kioskOpen
		V.modalSignature = ""
		V.refresh()
	end)
	-- Search one spot in the carriage: the server picks the nearest one in reach.
	V.searchBtn = makeButton(V.touchParent, "SearchButton", V.Hud.Search or "", GOLD, function()
		if V.controlsBlocked then
			return
		end
		V.pressCooldown("search")
		V.onAction("Search", nil)
	end)
	-- Round 122 GFT-01: Gift button sends intent only. It never starts its own
	-- cooldown; the server snapshot owns Charge, cooldown and refusals.
	V.giftBtn = makeButton(V.touchParent, "GiftButton", "GIFT", GOLD, function()
		if V.controlsBlocked then
			return
		end
		V.onAction("Gift", nil)
	end)
	V.giftBtn.Visible = false
	V.packBtn = makeButton(V.touchParent, "PackButton", V.Hud.Pack, GOLD, function()
		if V.controlsBlocked then
			return
		end
		if V.invOpen then
			V.closePack()
		else
			V.invOpen = true
			SoundHooks.play(TrialData.Sounds.Click, 0.5)
			V.refresh()
		end
	end)
	V.packBtn.Visible = false
	V.dodgeBtn = makeButton(V.touchParent, "DodgeButton", V.Hud.Dodge, GOLD, function()
		if V.controlsBlocked then
			return
		end
		V.pressCooldown("dodge")
		if V.touchCallbacks ~= nil and V.touchCallbacks.dodge ~= nil then
			V.touchCallbacks.dodge()
		end
	end)
	V.dodgeBtn.Visible = false
	for _, b in
		{ V.strikeBtn, V.flareBtn, V.bandageBtn, V.kioskBtn, V.searchBtn, V.readBtn, V.packBtn, V.dodgeBtn, V.giftBtn }
	do
		b.ZIndex = 4
	end
	V.readBtn.TextSize = 10
	V.kioskBtn.TextSize = 10
	V.giftBtn.TextSize = 9

	V.actionButtons = {
		swing = V.strikeBtn,
		dodge = V.dodgeBtn,
		flare = V.flareBtn,
		pack = V.packBtn,
		search = V.searchBtn,
		bandage = V.bandageBtn,
		gift = V.giftBtn,
	}

	-- Touch: keeper buttons become round icon-only buttons in the thumb arc,
	-- largest nearest the thumb (baton, dodge, flare, pack, search, bandage).
	if V.touchMode then
		local sizes = SignalRules.ArcSizes
		local diameters = {
			{ V.strikeBtn, "swing", sizes.swing },
			{ V.dodgeBtn, "dodge", sizes.dodge },
			{ V.flareBtn, "flare", sizes.flare },
			{ V.packBtn, "pack", sizes.pack },
			{ V.searchBtn, "search", sizes.search },
			{ V.bandageBtn, "bandage", sizes.bandage },
			{ V.giftBtn, "lantern", sizes.gift },
		}
		for _, entry in diameters do
			Kit.decorateRoundButton(entry[1], entry[2], entry[3])
		end
		-- Cost and cooldown stay readable on the round Gift button.
		V.giftCaption = makeLabel(V.giftBtn, "GiftMeta", "", Theme.Font.Mono, 7, GOLD)
		V.giftCaption.AnchorPoint = Vector2.new(0.5, 1)
		V.giftCaption.Position = UDim2.new(0.5, 0, 1, -2)
		V.giftCaption.Size = UDim2.fromOffset(56, 10)
		V.giftCaption.TextXAlignment = Enum.TextXAlignment.Center
		V.giftCaption.TextTruncate = Enum.TextTruncate.None
		V.giftCaption.ZIndex = 9
	end

	V.hintLabel = makeLabel(V.root, "KeyHints", V.hintLine or V.Hud.KeyHints, Theme.Font.Mono, 10, SOFT)
	V.hintLabel.TextXAlignment = Enum.TextXAlignment.Left
	V.hintLabel.TextTruncate = Enum.TextTruncate.None
	V.hintLabel.Visible = false
	V.hintLabel.ZIndex = 3

	-- Gamepad stick labels: drawn stick icon plus one short word for MOVE and
	-- LOOK, beside the rest of the gamepad hint.
	V.stickHint = Instance.new("Frame")
	V.stickHint.Name = "StickHints"
	V.stickHint.BackgroundTransparency = 1
	V.stickHint.BorderSizePixel = 0
	V.stickHint.Size = UDim2.fromOffset(148, 16)
	V.stickHint.Visible = false
	V.stickHint.ZIndex = 3
	V.stickHint.Parent = V.root
	for index, hint in InputMap.StickHints do
		local slotX = (index - 1) * 74
		local icon = UIKit.icon(V.stickHint, `StickIcon{index}`, hint.icon, 14, Palette.Cold)
		icon.AnchorPoint = Vector2.new(0, 0.5)
		icon.Position = UDim2.fromOffset(slotX, 8)
		icon.ZIndex = 3
		local word =
			makeLabel(V.stickHint, `StickWord{index}`, string.upper(hint.word), Theme.Font.Mono, 9, Palette.Cold)
		word.Position = UDim2.fromOffset(slotX + 18, 1)
		word.Size = UDim2.fromOffset(56, 14)
		word.ZIndex = 3
	end

	-- Trial announcement: the signature card enters when the trial starts.
	V.announceCard = SignalCard.new(V.root, { zIndex = 50 })
	V.announcedTrial = ""
end

return Bars
