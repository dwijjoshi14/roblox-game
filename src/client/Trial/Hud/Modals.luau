--!strict
--[[
	Modals.luau (client/Trial/Hud)
	Section of TrialHud moved from client/Trial/TrialHud.luau. Same layout and behaviour.
--]]
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Ease = require(Shared:WaitForChild("Ease"))
local InputMap = require(Shared:WaitForChild("InputMap"))
local Palette = require(Shared:WaitForChild("Palette"))
local Theme = require(Shared:WaitForChild("Theme"))
local TrialData = require(Shared:WaitForChild("TrialData"))
local TrialLogic = require(Shared:WaitForChild("TrialLogic"))
local SoundHooks = require(script.Parent.Parent.Parent:WaitForChild("Audio"):WaitForChild("SoundHooks"))
local UIKit = require(script.Parent.Parent.Parent:WaitForChild("UI"):WaitForChild("UIKit"))

local Kit = require(script.Parent:WaitForChild("Kit"))
local setRect = Kit.setRect
local glassFrame = Kit.glassFrame
local makeLabel = Kit.makeLabel
local makeButton = Kit.makeButton
local addBrackets = Kit.addBrackets
local fill = Kit.fill
local GLASS_DARK = Kit.GLASS_DARK
local SOFT = Kit.SOFT
local GOLD = Kit.GOLD
local CYAN = Kit.CYAN
local ERROR_RED = Kit.ERROR_RED

local Modals = {}

function Modals.build(V: any)
	-- ------------------------------------------------------------ scene dim + modal card (result, Patron Call, kiosk)
	-- Scene dim: comes up behind the gold window when the Patron is declined.
	V.dim = Instance.new("Frame")
	V.dim.Name = "SceneDim"
	V.dim.BackgroundColor3 = Palette.Night
	V.dim.BackgroundTransparency = 1
	V.dim.BorderSizePixel = 0
	V.dim.Size = UDim2.fromScale(1, 1)
	V.dim.Visible = false
	V.dim.ZIndex = 5
	V.dim.Parent = V.root

	V.modal = glassFrame(V.root, "Modal", GOLD)
	V.modal.ZIndex = 6
	V.modal.Visible = false
	V.modal.BackgroundTransparency = 0.03
	addBrackets(V.modal)
	V.modalContent = Instance.new("Frame")
	V.modalContent.Name = "Content"
	V.modalContent.BackgroundTransparency = 1
	V.modalContent.Size = UDim2.fromScale(1, 1)
	V.modalContent.ZIndex = 7
	V.modalContent.Parent = V.modal

	-- Round 117 INP-01: one gold focus ring for gamepad navigation over modal
	-- buttons (kiosk rows, Patron Call choices, Retry/Return, Resume). Mouse and
	-- touch keep their own hover and press visuals.
	V.focusRing = Instance.new("Frame")
	V.focusRing.Name = "FocusRing"
	V.focusRing.BackgroundTransparency = 1
	V.focusRing.BorderSizePixel = 0
	V.focusRing.ZIndex = 20
	V.focusRing.Visible = false
	V.focusRing.Parent = V.modal
	local focusCorner = Instance.new("UICorner")
	focusCorner.CornerRadius = UDim.new(0, Theme.Radius.Small)
	focusCorner.Parent = V.focusRing
	local focusStroke = Instance.new("UIStroke")
	focusStroke.Color = GOLD
	focusStroke.Thickness = Theme.StrokeWidth
	focusStroke.Transparency = 0.05
	focusStroke.Parent = V.focusRing

	V.placeFocusRing = function()
		local button = V.modalFocusButton
		if V.inputDevice ~= "gamepad" or not V.modal.Visible or button == nil or button.Parent == nil then
			V.focusRing.Visible = false
			return
		end
		local origin = V.modal.AbsolutePosition
		local pos = button.AbsolutePosition
		local size = button.AbsoluteSize
		V.focusRing.Position = UDim2.fromOffset(pos.X - origin.X - 2, pos.Y - origin.Y - 2)
		V.focusRing.Size = UDim2.fromOffset(size.X + 4, size.Y + 4)
		V.focusRing.Visible = true
	end

	V.modalFocusList = function(): { TextButton }
		local list: { TextButton } = {}
		for _, child in V.modalContent:GetDescendants() do
			if child:IsA("TextButton") and child.Visible and child.Active then
				local visible = true
				local parent = child.Parent
				while parent ~= nil and parent ~= V.modalContent do
					if parent:IsA("GuiObject") and not parent.Visible then
						visible = false
						break
					end
					parent = parent.Parent
				end
				if visible then
					table.insert(list, child)
				end
			end
		end
		return list
	end

	V.setModalFocusButton = function(button: TextButton?)
		V.modalFocusButton = button
		V.placeFocusRing()
	end

	V.modalMoveFocus = function(step: number)
		local list = V.modalFocusList()
		if #list == 0 then
			V.setModalFocusButton(nil)
			return
		end
		local index = if V.modalFocusButton ~= nil then table.find(list, V.modalFocusButton) else nil
		local nextIndex
		if index == nil then
			nextIndex = if step < 0 then #list else 1
		else
			nextIndex = ((index - 1 + step) % #list) + 1
		end
		V.setModalFocusButton(list[nextIndex])
		SoundHooks.play(TrialData.Sounds.Click, 0.25)
	end

	V.modalConfirm = function()
		local list = V.modalFocusList()
		if #list == 0 then
			return
		end
		local button = V.modalFocusButton
		if button == nil or table.find(list, button) == nil then
			button = list[1]
			V.setModalFocusButton(button)
		end
		Kit.pressButton(button :: TextButton)
	end

	V.modalBack = function()
		if V.kioskOpen then
			V.kioskOpen = false
			V.modalSignature = ""
			V.refresh()
			return
		end
		if V.snapshot.paused == true and V.snapshot.canPause == true then
			V.onAction("Pause", nil)
		end
	end

	V.setInputDevice = function(device: string)
		V.inputDevice = device
		if V.applyHint then
			V.applyHint()
		end
		if V.stickHint and V.hintLabel then
			V.stickHint.Visible = V.hintLabel.Visible and device == "gamepad" and not V.touchMode
		end
		if V.relayout then
			V.relayout()
		end
		if device ~= "gamepad" then
			V.focusRing.Visible = false
			return
		end
		if V.modal.Visible then
			local list = V.modalFocusList()
			if V.modalFocusButton == nil or table.find(list, V.modalFocusButton) == nil then
				V.modalFocusButton = list[1]
			end
			V.placeFocusRing()
		end
	end

	V.gamepadButton = function(keyName: string): boolean
		if V.beatOpen then
			if V.beatKind == "patron" and V.beatChoices.Visible then
				if InputMap.matchesUi("Confirm", keyName, "gamepad") then
					Kit.pressButton(V.beatAccept)
					return true
				elseif InputMap.matchesUi("Back", keyName, "gamepad") then
					Kit.pressButton(V.beatDecline)
					return true
				end
			elseif
				InputMap.matchesUi("Confirm", keyName, "gamepad") or InputMap.matchesUi("Back", keyName, "gamepad")
			then
				V.closeBeat()
				return true
			end
		end
		if V.modal.Visible then
			if InputMap.matchesUi("Up", keyName, "gamepad") then
				V.modalMoveFocus(-1)
				return true
			elseif InputMap.matchesUi("Down", keyName, "gamepad") then
				V.modalMoveFocus(1)
				return true
			elseif InputMap.matchesUi("Confirm", keyName, "gamepad") then
				V.modalConfirm()
				return true
			elseif InputMap.matchesUi("Back", keyName, "gamepad") then
				V.modalBack()
				return true
			elseif InputMap.matchesGamepad("Kiosk", keyName) then
				if V.kioskOpen then
					V.toggleKiosk()
				end
				return true
			elseif InputMap.matchesGamepad("Menu", keyName) then
				if V.snapshot.paused == true and V.snapshot.canPause == true then
					V.onAction("Pause", nil)
				end
				return true
			end
			for _, action in InputMap.Actions do
				if InputMap.matchesGamepad(action.id, keyName) then
					return true
				end
			end
		end
		if
			V.invOpen and (InputMap.matchesUi("Back", keyName, "gamepad") or InputMap.matchesGamepad("Menu", keyName))
		then
			V.closePack()
			return true
		end
		return false
	end

	V.clearModal = function()
		for _, child in V.modalContent:GetChildren() do
			child:Destroy()
		end
	end

	V.modalRect = nil
	V.declinePlayed = false
	-- Round 56: modal close beat state (short dip out before the card hides).
	V.modalClosing = false
	V.modalCloseToken = 0
	V.modalWanted = false

	V.resetDeclineVisuals = function()
		V.dim.Visible = false
		V.dim.BackgroundTransparency = 1
		-- Never snap the card back to its rest rect while a slide is in flight.
		if V.modalRect and not V.modalClosing then
			setRect(V.modal, V.modalRect)
		end
	end

	-- The gold window shrinks toward its centre during the decline beat.
	V.shrinkWindow = function(instant: boolean)
		local base = V.modalRect
		if base == nil then
			return
		end
		local w = math.floor(base.w * 0.88)
		local h = math.floor(base.h * 0.88)
		local targetPos = UDim2.fromOffset(base.x + math.floor((base.w - w) / 2), base.y + math.floor((base.h - h) / 2))
		local targetSize = UDim2.fromOffset(w, h)
		if instant then
			V.modal.Position = targetPos
			V.modal.Size = targetSize
		else
			Ease.tween(V.modal, 0.5, { Position = targetPos, Size = targetSize }, "back", "out")
		end
	end

	V.modalTitle = function(text: string, color: Color3): TextLabel
		local label = makeLabel(V.modalContent, "Title", text, Theme.Font.Holo, 15, color)
		label.Position = UDim2.fromOffset(12, 8)
		label.Size = UDim2.new(1, -24, 0, 20)
		label.ZIndex = 8
		local rule = Instance.new("Frame")
		rule.BackgroundColor3 = GOLD
		rule.BorderSizePixel = 0
		rule.Position = UDim2.fromOffset(12, 29)
		rule.Size = UDim2.new(1, -24, 0, Theme.StrokeWidth)
		rule.ZIndex = 8
		rule.Parent = V.modalContent
		return label
	end

	V.modalText = function(text: string, y: number, height: number, color: Color3?, size: number?): TextLabel
		local label = makeLabel(V.modalContent, "Line", text, Theme.Font.Mono, size or 11, color or Palette.Gold)
		label.Position = UDim2.fromOffset(12, y)
		label.Size = UDim2.new(1, -24, 0, height)
		label.TextWrapped = true
		label.TextYAlignment = Enum.TextYAlignment.Top
		label.TextTruncate = Enum.TextTruncate.None
		label.ZIndex = 8
		return label
	end

	V.kioskView = function()
		V.modalTitle(V.Hud.KioskTitle, GOLD)
		V.modalText(fill(V.Hud.Marks, { marks = V.snapshot.marks }), 34, 14, GOLD)
		local scroller = Instance.new("ScrollingFrame")
		scroller.Name = "KioskItems"
		scroller.BackgroundTransparency = 1
		scroller.BorderSizePixel = 0
		scroller.Position = UDim2.fromOffset(12, 50)
		-- Ends above the quiet notice band (card bottom - 72), clear of the Back button.
		scroller.Size = UDim2.new(1, -24, 1, -50 - 72)
		scroller.CanvasSize = UDim2.new(0, 0, 0, 0)
		scroller.AutomaticCanvasSize = Enum.AutomaticSize.Y
		scroller.ScrollBarThickness = 3
		scroller.ScrollBarImageColor3 = CYAN
		scroller.ZIndex = 8
		scroller.Parent = V.modalContent
		local y = 0
		V.selectedRow = nil
		for _, item in V.def.KioskList do
			local owned = false
			local canBuy = false
			local action = "BuyBandage"
			if item.id == "bandage" then
				owned = V.snapshot.bandage >= V.def.Bandage.Max
				canBuy = V.snapshot.canBuyBandage
				action = "BuyBandage"
			elseif item.id == "ironBaton" then
				owned = V.snapshot.ironBaton
				canBuy = V.snapshot.canBuyBaton
				action = "BuyBaton"
			elseif item.id == "signalFlare" then
				owned = V.snapshot.signalFlare == true
				canBuy = V.snapshot.canBuySignalFlare == true
				action = "BuySignal"
			end
			local entry = { item = item, owned = owned, canBuy = canBuy, action = action }
			local row = Instance.new("Frame")
			row.BackgroundColor3 = GLASS_DARK
			row.BackgroundTransparency = 0.25
			row.BorderSizePixel = 0
			row.Position = UDim2.fromOffset(0, y)
			row.Size = UDim2.new(1, -4, 0, 54)
			row.ZIndex = 8
			row.Parent = scroller
			-- Round 8 row: a colour chip on the left, the name and blurb beside
			-- it, the price on the BUY button. Hover or a press lights the row
			-- edge in gold so the selected row is clear.
			local chipColor = if entry.owned then SOFT elseif action == "BuyBaton" then GOLD else CYAN
			local rowCorner = Instance.new("UICorner")
			rowCorner.CornerRadius = UDim.new(0, Theme.Radius.Small)
			rowCorner.Parent = row
			local rowStroke = Instance.new("UIStroke")
			rowStroke.Color = GOLD
			rowStroke.Thickness = Theme.StrokeWidth
			rowStroke.Transparency = 1
			rowStroke.Parent = row
			local chip = Instance.new("Frame")
			chip.Name = "Chip"
			chip.BackgroundColor3 = chipColor
			chip.BackgroundTransparency = 0.2
			chip.BorderSizePixel = 0
			chip.Position = UDim2.fromOffset(7, 9)
			chip.Size = UDim2.fromOffset(18, 18)
			chip.ZIndex = 9
			chip.Parent = row
			local chipCorner = Instance.new("UICorner")
			chipCorner.CornerRadius = UDim.new(0, Theme.Radius.Small)
			chipCorner.Parent = chip
			local dot = Instance.new("Frame")
			dot.Name = "Dot"
			dot.BackgroundColor3 = chipColor
			dot.BorderSizePixel = 0
			dot.AnchorPoint = Vector2.new(0.5, 0.5)
			dot.Position = UDim2.fromScale(0.5, 0.5)
			dot.Size = UDim2.fromOffset(6, 6)
			dot.ZIndex = 10
			dot.Parent = chip
			local dotCorner = Instance.new("UICorner")
			dotCorner.CornerRadius = UDim.new(1, 0)
			dotCorner.Parent = dot
			local name =
				makeLabel(row, "Name", entry.item.name, Theme.Font.Holo, 11, if entry.owned then SOFT else GOLD)
			name.Position = UDim2.fromOffset(31, 4)
			name.Size = UDim2.new(1, -166, 0, 16)
			name.ZIndex = 9
			-- Round 8: the price sits on its own line to the left of BUY, so the
			-- name and the price never collide at 568x320.
			local priceText = string.gsub(fill(V.Hud.KioskRow, { name = "", price = entry.item.price }), "^%s+", "")
			local price = makeLabel(row, "Price", priceText, Theme.Font.Holo, 11, if entry.owned then SOFT else GOLD)
			price.AnchorPoint = Vector2.new(1, 0)
			price.Position = UDim2.new(1, -70, 0, 4)
			price.Size = UDim2.fromOffset(62, 16)
			price.TextXAlignment = Enum.TextXAlignment.Right
			price.ZIndex = 9
			local blurb = makeLabel(row, "Blurb", entry.item.blurb, Theme.Font.Mono, 9, SOFT)
			blurb.Position = UDim2.fromOffset(31, 20)
			blurb.Size = UDim2.new(1, -100, 0, 32)
			local function highlight(on: boolean)
				local lit = on or V.selectedRow == row
				-- Round 9: hover is a colour lift, not only a transparency nudge.
				row.BackgroundColor3 = if lit then V.HOVER_ROW else GLASS_DARK
				row.BackgroundTransparency = if lit then 0.05 else 0.25
				rowStroke.Transparency = if lit then (if on then 0.0 else 0.35) else 1
			end
			row.MouseEnter:Connect(function()
				highlight(true)
			end)
			row.MouseLeave:Connect(function()
				highlight(false)
			end)
			row.InputBegan:Connect(function(input: InputObject)
				if
					input.UserInputType == Enum.UserInputType.MouseButton1
					or input.UserInputType == Enum.UserInputType.Touch
				then
					V.selectedRow = row
					highlight(true)
				end
			end)
			row.InputEnded:Connect(function(input: InputObject)
				if
					input.UserInputType == Enum.UserInputType.MouseButton1
					or input.UserInputType == Enum.UserInputType.Touch
				then
					highlight(false)
				end
			end)
			blurb.TextWrapped = true
			blurb.TextYAlignment = Enum.TextYAlignment.Top
			blurb.TextTruncate = Enum.TextTruncate.None
			blurb.ZIndex = 9
			local buyText = if entry.owned then V.Hud.Owned else fill(V.Hud.Buy, { price = entry.item.price })
			local buyHeight = if V.touchMode then 44 else 42
			local buy = makeButton(row, "Buy", buyText, if entry.owned then SOFT else CYAN, function()
				if entry.owned then
					return
				end
				V.onAction(entry.action, nil)
			end, buyHeight)
			buy.Position = UDim2.new(1, -64, 0, if V.touchMode then 4 else 6)
			buy.Size = UDim2.fromOffset(58, buyHeight)
			buy.ZIndex = 9
			buy.Active = not entry.owned and entry.canBuy
			buy.BackgroundTransparency = if entry.owned or not entry.canBuy then 0.5 else 0.12
			y += 58
		end
		local back = makeButton(V.modalContent, "Back", V.Hud.Back, Palette.Gold, function()
			V.kioskOpen = false
			V.modalSignature = ""
			V.refresh()
		end, 44, TrialData.Sounds.Back)
		back.AnchorPoint = Vector2.new(1, 1)
		back.Position = UDim2.new(1, -12, 1, -10)
		back.Size = UDim2.fromOffset(84, 44)
		back.ZIndex = 9
	end

	V.patronName = function(id: string): string
		for _, patron in V.def.Patrons do
			if patron.id == id then
				return patron.name
			end
		end
		return V.def.PatronCall.DeclineName
	end

	-- Decline beat: three short exchange lines, scene dim and window shrink,
	-- then the 30 Marks reward line drops in.
	V.declineView = function()
		local exchange = V.def.PatronCall.Exchange
		local rows = {
			{ text = exchange.Offer, color = GOLD },
			{ text = exchange.Refuse, color = Palette.Gold },
			{ text = exchange.Withdraw, color = SOFT },
		}
		local y = 80
		local labels: { TextLabel } = {}
		for _, row in rows do
			local label = V.modalText(row.text, y, 14, row.color, 10)
			table.insert(labels, label)
			y += 14
		end
		local rewardY = y + 2
		local reward = makeLabel(V.modalContent, "RewardLine", V.def.PatronCall.RewardLine, Theme.Font.Holo, 12, GOLD)
		reward.Position = UDim2.fromOffset(12, rewardY)
		reward.Size = UDim2.new(1, -24, 0, 20)
		reward.ZIndex = 8
		if V.declinePlayed then
			V.dim.Visible = true
			V.dim.BackgroundTransparency = 0.45
			V.shrinkWindow(true)
			return
		end
		V.declinePlayed = true
		for _, label in labels do
			label.Visible = false
		end
		reward.Visible = false
		V.dim.Visible = true
		V.dim.BackgroundTransparency = 1
		Ease.tween(V.dim, 0.8, { BackgroundTransparency = 0.45 }, "quad", "out")
		for index, label in labels do
			task.delay((index - 1) * 0.9, function()
				if label.Parent ~= nil then
					label.Visible = true
				end
			end)
		end
		task.delay(1.8, function()
			if V.modal.Parent ~= nil then
				V.shrinkWindow(false)
			end
		end)
		task.delay(2.6, function()
			if reward.Parent == nil then
				return
			end
			reward.Visible = true
			reward.Position = UDim2.fromOffset(12, rewardY + 10)
			reward.TextTransparency = 1
			Ease.tween(reward, 0.35, { Position = UDim2.fromOffset(12, rewardY), TextTransparency = 0 }, "back", "out")
		end)
	end

	V.failView = function()
		V.modalTitle(V.def.Clear.FailTitle, ERROR_RED)
		V.modalText(V.def.Clear.FailLine, 36, 30, Palette.Gold, 13)
		V.modalText(V.def.Clear.FailSub, 68, 30, SOFT)
		-- Round 24: the fail card used to be an empty shell for a new player. One
		-- gold line now says how far the run reached, above the best time.
		if V.def.Clear.FailReach and (V.snapshot.waveCount or 0) > 0 then
			local reached = math.clamp(V.snapshot.wave or 0, 0, V.snapshot.waveCount)
			V.modalText(fill(V.def.Clear.FailReach, { wave = reached, total = V.snapshot.waveCount }), 96, 14, GOLD)
		end
		local best = V.snapshot.bestTime
		if typeof(best) == "number" and best > 0 then
			V.modalText(fill(V.Hud.BestTime, { time = TrialLogic.formatClock(best) }), 114, 14, CYAN)
		end
		local retry = makeButton(V.modalContent, "Retry", V.Hud.Retry, CYAN, function()
			V.sceneCut("Retry")
		end, 44)
		retry.AnchorPoint = Vector2.new(0, 1)
		retry.Position = UDim2.new(0, 12, 1, -10)
		retry.Size = UDim2.fromOffset(76, 44)
		retry.ZIndex = 9
		local back = makeButton(V.modalContent, "ReturnToPlatform", V.Hud.Return, Palette.Gold, function()
			V.sceneCut("ReturnToPlatform")
		end, 44)
		back.AnchorPoint = Vector2.new(1, 1)
		back.Position = UDim2.new(1, -12, 1, -10)
		back.Size = UDim2.fromOffset(176, 44)
		back.ZIndex = 9
	end

	-- Touch pause card: stops local touch input while the server clock keeps running.
	V.pauseView = function()
		V.modalTitle(V.Hud.Paused, CYAN)
		V.modalText(V.Hud.PauseLine, 38, 34, Palette.Gold, 12)
		local resume = makeButton(V.modalContent, "Resume", V.Hud.Resume, CYAN, function()
			V.onAction("Pause", nil)
			V.resetTouchInput()
		end, 44)
		resume.AnchorPoint = Vector2.new(0.5, 1)
		resume.Position = UDim2.new(0.5, 0, 1, -12)
		resume.Size = UDim2.fromOffset(140, 44)
		resume.ZIndex = 9
	end

	V.rebuildModal = function()
		local signature = table.concat({
			V.snapshot.trialId or "trial-one",
			V.snapshot.phase,
			tostring(V.snapshot.patronDone),
			V.snapshot.patronChosen,
			tostring(V.kioskOpen),
			tostring(V.snapshot.paused == true),
			tostring(V.snapshot.canPause == true),
			tostring(V.snapshot.bandage),
			tostring(V.snapshot.foundBandages or 0),
			tostring(V.snapshot.hasHook == true),
			tostring(V.snapshot.reward or 0),
			tostring(V.snapshot.ironBaton),
			tostring(V.snapshot.signalFlare == true),
			tostring(V.snapshot.canBuyBandage),
			tostring(V.snapshot.canBuyBaton),
			tostring(V.snapshot.canBuySignalFlare == true),
			tostring(V.snapshot.marks),
			tostring(V.snapshot.bestTime or 0),
			tostring(V.snapshot.clearCount or 0),
			tostring(V.snapshot.patronMarkHeld or false),
		}, "|")
		if signature == V.modalSignature then
			return
		end
		V.modalSignature = signature
		V.clearModal()
		local paused = V.snapshot.paused == true and V.snapshot.canPause == true
		local showModal = V.kioskOpen or paused or V.snapshot.phase == "Clear" or V.snapshot.phase == "Fail"
		if showModal and not V.modal.Visible and not V.kioskOpen and not paused then
			-- A result card (clear or fail) opens: the system message appears.
			SoundHooks.play(TrialData.Sounds.Message, 0.6)
		end
		V.modalWanted = showModal
		if V.modalClosing and showModal then
			-- Reopened mid close: stop the close and settle back on the rest rect.
			V.modalClosing = false
			V.modalCloseToken += 1
			if V.modalRect then
				setRect(V.modal, V.modalRect)
			end
		end
		-- Round 8/56: the window slides up and lands with a small overshoot, and
		-- leaves with a short anticipation dip before it hides (no snap either way).
		if showModal and not V.modal.Visible and V.modalRect then
			V.modal.Position = UDim2.fromOffset(V.modalRect.x, V.modalRect.y + 12)
			V.modal.Size = UDim2.fromOffset(V.modalRect.w - 18, V.modalRect.h - 10)
			UIKit.tween(V.modal, 0.24, {
				Position = UDim2.fromOffset(V.modalRect.x, V.modalRect.y),
				Size = UDim2.fromOffset(V.modalRect.w, V.modalRect.h),
			}, Enum.EasingStyle.Back)
			V.modal.Visible = true
		elseif
			not showModal
			and V.modal.Visible
			and not V.modalClosing
			and V.modalRect ~= nil
			and UIKit.motionEnabled()
		then
			V.modalClosing = true
			V.modalCloseToken += 1
			local token = V.modalCloseToken
			Ease.tween(V.modal, 0.14, {
				Position = UDim2.fromOffset(V.modalRect.x + 6, V.modalRect.y + 10),
				Size = UDim2.fromOffset(V.modalRect.w - 10, V.modalRect.h - 8),
			}, "back", "in")
			task.delay(0.16, function()
				if token ~= V.modalCloseToken then
					return
				end
				V.modalClosing = false
				if not V.modalWanted then
					V.modal.Visible = false
					V.modal.Active = false
					if V.modalRect then
						setRect(V.modal, V.modalRect)
					end
				end
			end)
		end
		V.modal.Visible = showModal or V.modalClosing
		V.modal.Active = showModal
		-- FlowController reads this to keep the quiet notice off the card buttons.
		V.localPlayer:SetAttribute("TrialCardOpen", showModal)
		V.resetDeclineVisuals()
		V.modalFocusButton = nil
		if not showModal then
			if V.focusRing then
				V.focusRing.Visible = false
			end
			return
		end
		if paused then
			V.pauseView()
		elseif V.kioskOpen then
			V.kioskView()
		elseif V.snapshot.phase == "Clear" then
			V.clearView()
		elseif V.snapshot.phase == "Fail" then
			V.failView()
		end
		if V.inputDevice == "gamepad" then
			local list = V.modalFocusList()
			if #list > 0 then
				V.modalFocusButton = list[1]
			end
		end
		V.placeFocusRing()
	end
end

return Modals
