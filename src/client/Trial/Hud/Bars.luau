--!strict
--[[
	Bars.luau (client/Trial/Hud)
	Section of TrialHud moved from client/Trial/TrialHud.luau. Same layout and behaviour.
--]]
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Palette = require(Shared:WaitForChild("Palette"))
local Theme = require(Shared:WaitForChild("Theme"))
local TrialData = require(Shared:WaitForChild("TrialData"))
local SoundHooks = require(script.Parent.Parent.Parent:WaitForChild("Audio"):WaitForChild("SoundHooks"))

local Kit = require(script.Parent:WaitForChild("Kit"))
local glassFrame = Kit.glassFrame
local makeLabel = Kit.makeLabel
local makeButton = Kit.makeButton
local addBrackets = Kit.addBrackets
local fill = Kit.fill
local pageText = Kit.pageText
local pageLabel = Kit.pageLabel
local GLASS_DARK = Kit.GLASS_DARK
local STROKE = Kit.STROKE
local SOFT = Kit.SOFT
local GOLD = Kit.GOLD
local CYAN = Kit.CYAN

local Bars = {}

function Bars.build(V: any)
	-- ------------------------------------------------------------ top bar
	V.bar = glassFrame(V.root, "TopBar")
	V.bar.ZIndex = 2

	V.timerLabel = makeLabel(V.bar, "Timer", TrialData.Window.Clock, Theme.Font.Mono, 17, CYAN)
	V.timerLabel.TextXAlignment = Enum.TextXAlignment.Center
	V.timerLabel.ZIndex = 3

	V.healthBox = Instance.new("Frame")
	V.healthBox.Name = "Health"
	V.healthBox.BackgroundColor3 = GLASS_DARK
	V.healthBox.BackgroundTransparency = 0.1
	V.healthBox.BorderSizePixel = 0
	V.healthBox.Parent = V.bar
	V.healthStroke = Instance.new("UIStroke")
	V.healthStroke.Color = STROKE
	V.healthStroke.Transparency = 0.6
	V.healthStroke.Parent = V.healthBox
	-- Round 45: a pale ghost of recent health behind the fill, draining toward
	-- the real value, so a hit (and a bandage) reads as a change, not a jump.
	V.healthGhost = Instance.new("Frame")
	V.healthGhost.Name = "Ghost"
	V.healthGhost.BackgroundColor3 = Palette.Paper
	V.healthGhost.BackgroundTransparency = 0.45
	V.healthGhost.BorderSizePixel = 0
	V.healthGhost.Position = UDim2.fromOffset(2, 2)
	V.healthGhost.Size = UDim2.new(1, -4, 1, -4)
	V.healthGhost.ZIndex = 1
	V.healthGhost.Parent = V.healthBox
	V.ghostRatio = 1
	V.healthFill = Instance.new("Frame")
	V.healthFill.Name = "Fill"
	V.healthFill.BackgroundColor3 = Palette.Good
	V.healthFill.BorderSizePixel = 0
	V.healthFill.Position = UDim2.fromOffset(2, 2)
	V.healthFill.Size = UDim2.new(1, -4, 1, -4)
	V.healthFill.ZIndex = 2
	V.healthFill.Parent = V.healthBox
	V.healthLabel = makeLabel(
		V.healthBox,
		"Text",
		fill(V.Hud.Hp, { value = TrialData.Health.Max }),
		Theme.Font.Mono,
		12,
		Palette.Paper
	)
	V.healthLabel.Size = UDim2.fromScale(1, 1)
	V.healthLabel.TextXAlignment = Enum.TextXAlignment.Center
	V.healthLabel.ZIndex = 3

	V.waveLabel =
		makeLabel(V.bar, "Wave", fill(V.Hud.Wave, { wave = 0, total = #TrialData.Waves }), Theme.Font.Holo, 10, GOLD)
	V.waveLabel.TextXAlignment = Enum.TextXAlignment.Center
	V.marksLabel = makeLabel(V.bar, "Marks", fill(V.Hud.Marks, { marks = 0 }), Theme.Font.Mono, 11, GOLD)
	V.marksLabel.TextXAlignment = Enum.TextXAlignment.Center
	V.flaresLabel =
		makeLabel(V.bar, "Flares", fill(V.Hud.Flares, { flares = TrialData.Flare.Count }), Theme.Font.Mono, 11, CYAN)
	V.flaresLabel.TextXAlignment = Enum.TextXAlignment.Center

	-- ------------------------------------------------------------ toast strip
	V.toast = makeLabel(V.root, "Toast", "", Theme.Font.Mono, 11, Palette.Paper)
	V.toast.TextWrapped = true
	V.toast.TextYAlignment = Enum.TextYAlignment.Center
	V.toast.BackgroundColor3 = GLASS_DARK
	V.toast.BackgroundTransparency = 0.3
	V.toast.TextTruncate = Enum.TextTruncate.None
	V.toast.Visible = false
	V.toast.ZIndex = 2

	-- ------------------------------------------------------------ scenario window
	V.panel = glassFrame(V.root, "ScenarioPanel", GOLD)
	V.panel.ZIndex = 2
	addBrackets(V.panel)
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
	V.goldRule.Size = UDim2.new(1, -16, 0, 1)
	V.goldRule.ZIndex = 3
	V.goldRule.Parent = V.panel
	V.panelBody = makeLabel(V.panel, "Body", pageText(V.def, 1), Theme.Font.Mono, 10, Palette.Paper)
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

	-- ------------------------------------------------------------ action buttons
	V.strikeBtn = makeButton(V.touchParent, "StrikeButton", V.Hud.Baton, Palette.Paper, function()
		if V.controlsBlocked then
			return
		end
		V.onAction("Swing", nil)
	end)
	V.flareBtn = makeButton(
		V.touchParent,
		"FlareButton",
		fill(V.Hud.Flares, { flares = TrialData.Flare.Count }),
		CYAN,
		function()
			if V.controlsBlocked then
				return
			end
			V.onAction("Flare", nil)
		end
	)
	V.bandageBtn = makeButton(
		V.touchParent,
		"BandageButton",
		fill(V.Hud.Bandage, { bandage = 0 }),
		Palette.Good,
		function()
			if V.controlsBlocked then
				return
			end
			V.onAction("Bandage", nil)
		end
	)
	V.kioskBtn = makeButton(V.touchParent, "KioskButton", V.Hud.Kiosk, GOLD, function()
		if V.controlsBlocked then
			return
		end
		V.kioskOpen = not V.kioskOpen
		V.modalSignature = ""
		V.refresh()
	end)
	-- Search one spot in the carriage: the server picks the nearest one in reach.
	V.searchBtn = makeButton(V.touchParent, "SearchButton", V.Hud.Search or "", CYAN, function()
		if V.controlsBlocked then
			return
		end
		V.onAction("Search", nil)
	end)
	for _, b in { V.strikeBtn, V.flareBtn, V.bandageBtn, V.kioskBtn, V.searchBtn, V.readBtn } do
		b.ZIndex = 4
	end
	V.readBtn.TextSize = 11
	V.flareBtn.TextSize = 12
	V.bandageBtn.TextSize = 10
	V.kioskBtn.TextSize = 12
	V.searchBtn.TextSize = 11

	V.hintLabel = makeLabel(V.root, "KeyHints", V.hintLine or V.Hud.KeyHints, Theme.Font.Mono, 10, SOFT)
	V.hintLabel.TextXAlignment = Enum.TextXAlignment.Left
	V.hintLabel.TextTruncate = Enum.TextTruncate.None
	V.hintLabel.Visible = false
	V.hintLabel.ZIndex = 3
	-- Touch pack button (the PACK line on the right edge above the thumb zone).
	V.packBtn = makeButton(V.touchParent, "PackButton", V.Hud.Pack, CYAN, function()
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
	V.packBtn.ZIndex = 4
	V.packBtn.TextSize = 12
	V.packBtn.Visible = false
	-- Round 48: phone dodge button. Sits in the free slot above PACK, inside
	-- the right thumb arc, clear of the top bar, health and timer.
	V.dodgeBtn = makeButton(V.touchParent, "DodgeButton", V.Hud.Dodge, Palette.Paper, function()
		if V.controlsBlocked then
			return
		end
		if V.touchCallbacks ~= nil and V.touchCallbacks.dodge ~= nil then
			V.touchCallbacks.dodge()
		end
	end)
	V.dodgeBtn.ZIndex = 4
	V.dodgeBtn.TextSize = 12
	V.dodgeBtn.Visible = false
end

return Bars
