--!strict
--[[
	Refresh.luau (client/Trial/Hud)
	Section of TrialHud moved from client/Trial/TrialHud.luau. Same layout and behaviour.
--]]
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Ease = require(Shared:WaitForChild("Ease"))
local GiftData = require(Shared:WaitForChild("GiftData"))
local Palette = require(Shared:WaitForChild("Palette"))
local Theme = require(Shared:WaitForChild("Theme"))
local TextData = require(Shared:WaitForChild("TextData"))
local Stats = require(Shared:WaitForChild("Stats"))
local TrialData = require(Shared:WaitForChild("TrialData"))
local TrialLayout = require(Shared:WaitForChild("TrialLayout"))
local TrialLogic = require(Shared:WaitForChild("TrialLogic"))
local AudioDirector = require(script.Parent.Parent.Parent:WaitForChild("Audio"):WaitForChild("AudioDirector"))
local UIKit = require(script.Parent.Parent.Parent:WaitForChild("UI"):WaitForChild("UIKit"))

local Kit = require(script.Parent:WaitForChild("Kit"))
local makeLabel = Kit.makeLabel
local fill = Kit.fill
local GLASS_DARK = Kit.GLASS_DARK
local SOFT = Kit.SOFT
local GOLD = Kit.GOLD
local CYAN = Kit.CYAN

local Refresh = {}

function Refresh.build(V: any)
	V.buttonKeys = {}
	V.cooldownActiveNow = false
	V.updateButtonStates = function(force: boolean)
		local phaseActive = V.snapshot.phase == "Active" and not V.controlsBlocked
		local bandageTotal = V.snapshot.bandage + (V.snapshot.foundBandages or 0)
		-- Round 123: Charge, cost, cooldown and the selected gift all come from
		-- the server snapshot. Last Train wins the slot at 100 Charge, ignores
		-- the active cooldown, and shows USED after the first cast this run.
		local grantCopy = TextData.Gift
		local snapGiftPick = tostring(V.snapshot.patronPick or "none")
		local giftDef = GiftData.activeFor(snapGiftPick)
		if giftDef == nil then
			giftDef = GiftData.find(tostring(V.snapshot.giftId or ""))
		end
		local giftOn = giftDef ~= nil
		local charge = if typeof(V.snapshot.charge) == "number" then V.snapshot.charge else 0
		local ultUsed = V.snapshot.ultimateUsed == true
		local selected = GiftData.castGiftFor(snapGiftPick, charge)
		if selected == nil then
			selected = giftDef
		end
		local ultimateSelected = selected ~= nil and selected.type == "ultimate"
		local giftCost = if selected ~= nil then selected.cost else 0
		local giftCd = if selected ~= nil and selected.type == "active" then selected.cooldown else 0
		local giftUntil = if typeof(V.snapshot.giftCooldownUntil) == "number" then V.snapshot.giftCooldownUntil else 0
		local giftLeft = if ultimateSelected then 0 else math.max(0, giftUntil - workspace:GetServerTimeNow())
		local ready = {
			swing = phaseActive,
			dodge = phaseActive,
			flare = phaseActive and V.snapshot.flares > 0,
			pack = phaseActive,
			search = phaseActive and (V.snapshot.trialId or "trial-one") ~= "trial-two",
			bandage = phaseActive and bandageTotal > 0 and V.snapshot.health < V.snapshot.maxHealth,
			gift = phaseActive
				and giftOn
				and selected ~= nil
				and charge >= giftCost
				and not (ultimateSelected and ultUsed),
		}
		local anyCooling = false
		for name, button in V.actionButtons do
			local remaining = 0
			local cooling = false
			if name == "gift" then
				remaining = if giftLeft > 0 and giftCd > 0 then math.clamp(giftLeft / giftCd, 0, 1) else 0
				cooling = not ultimateSelected and giftLeft > 0
			else
				remaining = select(1, V.cooldownRemaining(name))
				cooling = remaining > 0
			end
			if cooling then
				anyCooling = true
			end
			local isReady = ready[name] == true and not cooling
			local progress = if cooling then 1 - remaining else 0
			local meta = ""
			if name == "gift" and giftOn and selected ~= nil then
				if ultimateSelected then
					meta = if ultUsed then grantCopy.ButtonUltUsed else grantCopy.ButtonUlt
				elseif giftLeft > 0 then
					meta = string.gsub(grantCopy.ButtonCooling, "{cost}", tostring(giftCost))
					meta = string.gsub(meta, "{left}", tostring(math.ceil(giftLeft)))
				else
					meta = string.gsub(grantCopy.ButtonMeta, "{cost}", tostring(giftCost))
					meta = string.gsub(meta, "{cooldown}", tostring(giftCd))
				end
			end
			local key = `{name}|{isReady}|{cooling}|{math.floor(progress * 50 + 0.5)}|{meta}`
			if force or key ~= (V.buttonKeys[name] or "") then
				V.buttonKeys[name] = key
				Kit.applyButtonState(button, isReady, if cooling then remaining else 0, progress)
				if name == "gift" then
					if V.touchMode and V.giftCaption then
						V.giftCaption.Text = if giftOn then meta else ""
						V.giftCaption.TextColor3 = if isReady then GOLD else CYAN
					else
						V.giftBtn.Text = if giftOn
							then grantCopy.Button .. "\n" .. meta
							else grantCopy.Button .. "\n" .. grantCopy.ButtonNone
					end
				end
			end
		end
		V.cooldownActiveNow = anyCooling or (giftOn and giftLeft > 0)
	end
	V.tickButtons = function()
		if V.cooldownActiveNow then
			V.updateButtonStates(false)
		end
	end
	V.refresh = function()
		V.timerLabel.Text = TrialLogic.formatClock(
			if V.snapshot.active and V.snapshot.endsAt > 0
				then math.max(0, V.snapshot.endsAt - workspace:GetServerTimeNow())
				else V.snapshot.secondsLeft
		)
		-- Round 121 ST-01: read the server's real trial numbers; base values only
		-- when an old snapshot lacks them.
		local maxHealth = if typeof(V.snapshot.maxHealth) == "number"
			then V.snapshot.maxHealth
			else TrialData.Health.Max
		local walkSpeed = if typeof(V.snapshot.walkSpeed) == "number" then V.snapshot.walkSpeed else Stats.BaseWalkSpeed
		local dodgeCooldown = if typeof(V.snapshot.dodgeCooldown) == "number"
			then V.snapshot.dodgeCooldown
			else Stats.BaseDodgeCooldown
		local bandageTime = if typeof(V.snapshot.bandageTime) == "number"
			then V.snapshot.bandageTime
			else Stats.BaseBandageTime
		-- Round 130: while winded, the next dodge waits the fatigue cooldown and
		-- the HUD reads the real recovery time.
		local dodgeWinded = V.snapshot.dodgeWinded == true
		local dodgeRecovery = if dodgeWinded then TrialLogic.fatigueCooldown(dodgeCooldown) else dodgeCooldown
		local ratio = math.clamp(V.snapshot.health / math.max(1, maxHealth), 0, 1)
		-- Round 118 UI-01: diamond health badge. The rim drains cold blue to red
		-- and the number sits inside the diamond.
		local coldNow = V.snapshot.coldDrain == true
		V.ghostRatio = ratio
		V.updateHealthBadge(ratio, V.snapshot.health, coldNow, maxHealth)
		V.localPlayer:SetAttribute("HudHealth", V.snapshot.health)
		V.localPlayer:SetAttribute("HudHealthRatio", math.floor(ratio * 100 + 0.5) / 100)
		-- Round 121 ST-01: the HUD shows the real numbers at all times.
		local statLine = string.gsub(TextData.Stats.HudLine, "{(%w+)}", function(key: string): string
			if key == "hp" then
				return tostring(math.floor(V.snapshot.health + 0.5))
			elseif key == "max" then
				return tostring(math.floor(maxHealth + 0.5))
			elseif key == "walk" then
				return string.format("%.2f", walkSpeed)
			elseif key == "dodge" then
				return string.format("%.2f", dodgeRecovery)
			elseif key == "band" then
				return string.format("%.2f", bandageTime)
			end
			return ""
		end)
		V.statsLabel.Text = statLine
		V.cooldowns.dodge.duration = dodgeRecovery
		if dodgeWinded then
			-- Stretch a dodge press that started the row to the fatigue time.
			V.cooldowns.dodge.untilAt =
				math.max(V.cooldowns.dodge.untilAt, (V.cooldowns.dodge.pressedAt or -10) + dodgeRecovery)
		end
		V.cooldowns.bandage.duration = bandageTime
		V.localPlayer:SetAttribute("HudMaxHealth", maxHealth)
		V.localPlayer:SetAttribute("HudWalkSpeed", walkSpeed)
		V.localPlayer:SetAttribute("HudDodgeCooldown", dodgeCooldown)
		V.localPlayer:SetAttribute("HudDodgeWinded", dodgeWinded)
		V.localPlayer:SetAttribute("HudDodgeRecovery", dodgeRecovery)
		V.localPlayer:SetAttribute("HudBandageTime", bandageTime)
		if V.snapshot.trialId == "trial-two" and V.snapshot.doorGroupsLeft ~= nil then
			if V.snapshot.doorOpen == true then
				V.waveLabel.Text = V.Hud.DoorOpen
			elseif V.snapshot.doorGroupsLeft == 1 then
				V.waveLabel.Text = V.Hud.DoorLeftOne
			else
				V.waveLabel.Text = fill(V.Hud.DoorLeft, { left = V.snapshot.doorGroupsLeft })
			end
		else
			V.waveLabel.Text = fill(V.Hud.Wave, { wave = V.snapshot.wave, total = V.snapshot.waveCount })
		end
		-- Round 45: the Marks counter pops once when it grows (search, clear,
		-- Patron), so gains are noticed without a fly-to animation.
		if V.snapshot.marks > V.lastMarks then
			V.marksLabel.TextSize = 12
			UIKit.tween(V.marksLabel, 0.25, { TextSize = 10 }, Enum.EasingStyle.Quad)
		end
		V.lastMarks = V.snapshot.marks
		V.marksLabel.Text = fill(V.Hud.Marks, { marks = V.snapshot.marks })
		V.marksLabel.TextColor3 = if V.snapshot.marks >= V.def.Kiosk.Bandage.price then CYAN else GOLD
		V.flaresLabel.Text = fill(V.Hud.Flares, { flares = V.snapshot.flares })
		V.flaresLabel.TextColor3 = if V.snapshot.flares > 0 then CYAN else SOFT
		-- Total bandages: the saved Tin Bandage plus any found under the seats this run.
		local bandageTotal = V.snapshot.bandage + (V.snapshot.foundBandages or 0)
		-- Charge pips under the health badge: five flare pips then one bandage pip.
		V.updateChargePips(V.snapshot.flares, bandageTotal)
		-- Round 122 GFT-01: thin gold Charge bar under the diamond badge.
		local chargeNow = math.clamp(if typeof(V.snapshot.charge) == "number" then V.snapshot.charge else 0, 0, 100)
		V.updateChargeBar(chargeNow)
		V.localPlayer:SetAttribute("HudCharge", math.floor(chargeNow + 0.5))
		V.localPlayer:SetAttribute("HudChargeRatio", math.floor(chargeNow + 0.5) / 100)
		local snapGiftPick = tostring(V.snapshot.patronPick or "none")
		local chargeForSelect = if typeof(V.snapshot.charge) == "number" then V.snapshot.charge else 0
		local selectedNow = GiftData.castGiftFor(snapGiftPick, chargeForSelect)
		if selectedNow == nil then
			selectedNow = GiftData.activeFor(snapGiftPick)
		end
		local ultUsedNow = V.snapshot.ultimateUsed == true
		local passiveNow = GiftData.passiveFor(snapGiftPick)
		V.localPlayer:SetAttribute("HudPatronPick", snapGiftPick)
		V.localPlayer:SetAttribute("HudGiftId", tostring(V.snapshot.giftId or ""))
		V.localPlayer:SetAttribute("HudUltimateUsed", ultUsedNow)
		V.localPlayer:SetAttribute("HudGiftSelected", if selectedNow ~= nil then selectedNow.id else "")
		V.localPlayer:SetAttribute("HudGiftPassive", if passiveNow ~= nil then passiveNow.id else "")
		V.localPlayer:SetAttribute("HudGiftPassiveText", if passiveNow ~= nil then passiveNow.summary else "")
		V.localPlayer:SetAttribute("HudCompoundStacks", tonumber(V.snapshot.compoundStacks) or 0)
		V.localPlayer:SetAttribute("HudCompoundBonus", tonumber(V.snapshot.compoundBonus) or 0)
		if not V.touchMode then
			V.flareBtn.Text = fill(V.Hud.Flares, { flares = V.snapshot.flares })
			V.flareBtn.TextColor3 = if V.snapshot.flares > 0 then CYAN else SOFT
			V.bandageBtn.Text = fill(V.Hud.Bandage, { bandage = bandageTotal })
			V.bandageBtn.TextColor3 = if bandageTotal > 0 and V.snapshot.health < V.snapshot.maxHealth
				then Palette.Gold
				else SOFT
		end
		-- Search only exists in the train (Trial One).
		V.searchBtn.Visible = (V.snapshot.trialId or "trial-one") ~= "trial-two"
		if not V.touchMode then
			V.searchBtn.Text = V.Hud.Search or ""
		end
		-- Pack (inventory): rows come from the snapshot only.
		local inTrial = V.snapshot.phase == "Active" or V.snapshot.phase == "Clear" or V.snapshot.phase == "Fail"
		local giftNow = GiftData.activeFor(tostring(V.snapshot.patronPick or "none"))
		if giftNow == nil then
			giftNow = GiftData.find(tostring(V.snapshot.giftId or ""))
		end
		V.giftBtn.Visible = inTrial and giftNow ~= nil
		local giftUntilNow = if typeof(V.snapshot.giftCooldownUntil) == "number"
			then V.snapshot.giftCooldownUntil
			else 0
		V.localPlayer:SetAttribute(
			"HudGiftCooldown",
			string.format("%.2f", math.max(0, giftUntilNow - workspace:GetServerTimeNow()))
		)
		local invBandages = V.snapshot.bandage + (V.snapshot.foundBandages or 0)
		-- Round 8 rows: short name, count, one line note, colour chip. The long
		-- TextData strings stay the source for the name and the note, split on
		-- the "  -  " seam so both come from one place.
		local function splitRow(line: string): (string, string)
			local cut = string.find(line, "  -  ", 1, true)
			if cut == nil then
				return line, ""
			end
			return string.sub(line, 1, cut - 1), string.sub(line, cut + 5)
		end
		local rows: { { label: string, note: string, count: string, color: Color3, kind: string } } = {}
		local function addRow(line: string, count: string, color: Color3, kind: string)
			local label, note = splitRow(line)
			table.insert(rows, { label = label, note = note, count = count, color = color, kind = kind })
		end
		addRow(fill(V.Hud.InvBandageRow, { count = invBandages }), "x" .. invBandages, Palette.Gold, "bandage")
		addRow(fill(V.Hud.InvFlaresRow, { count = V.snapshot.flares }), "x" .. V.snapshot.flares, CYAN, "flare")
		if V.snapshot.hasHook == true then
			addRow(V.Hud.InvHookRow, "x1", Palette.Gold, "other")
		end
		if V.snapshot.ironBaton == true then
			addRow(V.Hud.InvIronRow, "x1", GOLD, "other")
		end
		if V.snapshot.signalFlare == true then
			addRow(V.Hud.InvSignalRow, "x1", CYAN, "other")
		end
		addRow(fill(V.Hud.InvMarksRow, { marks = V.snapshot.marks }), tostring(V.snapshot.marks), GOLD, "other")
		local sigParts = { tostring(V.invRowsW) }
		for _, r in rows do
			table.insert(sigParts, r.label .. "|" .. r.count)
		end
		local sig = table.concat(sigParts, "~")
		if sig ~= V.invSig then
			V.invSig = sig
			for _, child in V.invRows:GetChildren() do
				child:Destroy()
			end
			local rowW = math.max(120, V.invRowsW - 6)
			V.selectedRow = nil
			for index, r in rows do
				local row = Instance.new("Frame")
				row.Name = "PackRow"
				row:SetAttribute("Kind", r.kind)
				-- Round 45: clip card contents while the card is folded in
				-- flight; unclipped text spilled outside the slab as stray lines.
				row.ClipsDescendants = true
				row.BackgroundColor3 = GLASS_DARK
				row.BackgroundTransparency = 0.35
				row.BorderSizePixel = 0
				row.Position = UDim2.fromOffset(0, (index - 1) * 32)
				row.Size = UDim2.new(0, rowW, 0, 29)
				row.ZIndex = 8
				row.Parent = V.invRows
				local rowCorner = Instance.new("UICorner")
				rowCorner.CornerRadius = UDim.new(0, 3)
				rowCorner.Parent = row
				-- Round 29: every pack card carries one gold line down its left edge, the
				-- same gold accent the reward cards use. It is 2 px wide, so it fits on
				-- one card at 568 x 320 without moving any text.
				local cardRule = Instance.new("Frame")
				cardRule.Name = "GoldRule"
				cardRule.BackgroundColor3 = GOLD
				cardRule.BackgroundTransparency = 0.2
				cardRule.BorderSizePixel = 0
				cardRule.Position = UDim2.fromOffset(0, 4)
				cardRule.Size = UDim2.new(0, 2, 1, -8)
				cardRule.ZIndex = 10
				cardRule.Parent = row
				local rowStroke = Instance.new("UIStroke")
				rowStroke.Color = GOLD
				rowStroke.Thickness = 1
				rowStroke.Transparency = 1
				rowStroke.Parent = row
				local chip = Instance.new("Frame")
				chip.Name = "Chip"
				chip.BackgroundColor3 = r.color
				chip.BackgroundTransparency = 0.2
				chip.BorderSizePixel = 0
				chip.Position = UDim2.fromOffset(6, 7)
				chip.Size = UDim2.fromOffset(15, 15)
				chip.ZIndex = 9
				chip.Parent = row
				local chipCorner = Instance.new("UICorner")
				chipCorner.CornerRadius = UDim.new(0, 3)
				chipCorner.Parent = chip
				local dot = Instance.new("Frame")
				dot.Name = "Dot"
				dot.BackgroundColor3 = r.color
				dot.BorderSizePixel = 0
				dot.AnchorPoint = Vector2.new(0.5, 0.5)
				dot.Position = UDim2.fromScale(0.5, 0.5)
				dot.Size = UDim2.fromOffset(5, 5)
				dot.ZIndex = 10
				dot.Parent = chip
				local dotCorner = Instance.new("UICorner")
				dotCorner.CornerRadius = UDim.new(1, 0)
				dotCorner.Parent = dot
				local label = makeLabel(row, "Label", r.label, Theme.Font.Holo, 10, r.color)
				label.Position = UDim2.fromOffset(27, 2)
				label.Size = UDim2.new(1, -70, 0, 13)
				label.TextXAlignment = Enum.TextXAlignment.Left
				label.TextTruncate = Enum.TextTruncate.AtEnd
				label.ZIndex = 9
				local note = makeLabel(row, "Note", r.note, Theme.Font.Mono, 9, GOLD)
				note.TextTransparency = 0
				note.Position = UDim2.fromOffset(27, 15)
				note.Size = UDim2.new(1, -70, 0, 11)
				note.TextXAlignment = Enum.TextXAlignment.Left
				note.TextTruncate = Enum.TextTruncate.AtEnd
				note.ZIndex = 9
				local count = makeLabel(row, "Count", r.count, Theme.Font.Mono, 11, r.color)
				count.AnchorPoint = Vector2.new(1, 0.5)
				count.Position = UDim2.new(1, -8, 0.5, 0)
				count.Size = UDim2.fromOffset(40, 14)
				count.TextXAlignment = Enum.TextXAlignment.Right
				count.ZIndex = 9
				local function hilite(on: boolean)
					local lit = on or V.selectedRow == row
					row.BackgroundColor3 = if lit then V.HOVER_ROW else GLASS_DARK
					row.BackgroundTransparency = if lit then 0.05 else 0.35
					rowStroke.Transparency = if lit then (if on then 0.0 else 0.35) else 1
				end
				row.MouseEnter:Connect(function()
					hilite(true)
				end)
				row.MouseLeave:Connect(function()
					hilite(false)
				end)
				row.InputBegan:Connect(function(input: InputObject)
					if
						input.UserInputType == Enum.UserInputType.MouseButton1
						or input.UserInputType == Enum.UserInputType.Touch
					then
						V.selectedRow = row
						hilite(true)
						-- Round 45: selection drives USE, so refresh its label.
						V.refresh()
					end
				end)
				row.InputEnded:Connect(function(input: InputObject)
					if
						input.UserInputType == Enum.UserInputType.MouseButton1
						or input.UserInputType == Enum.UserInputType.Touch
					then
						hilite(false)
					end
				end)
			end
		end
		local canHeal = invBandages > 0 and V.snapshot.health < V.snapshot.maxHealth
		local canFlare = V.snapshot.flares > 0
		V.invUse.Visible = canHeal or canFlare
		local selectedKind = if V.selectedRow then V.selectedRow:GetAttribute("Kind") else nil
		V.invUse.Text = if selectedKind == "flare" and canFlare
			then V.Hud.InventoryUseFlare
			elseif canHeal then V.Hud.InventoryUseBandage
			else V.Hud.InventoryUseFlare
		V.packBtn.Visible = V.touchMode and inTrial and V.snapshot.phase == "Active"
		V.packBtn.Text = if V.touchMode then "" else if V.invOpen then V.Hud.InventoryClose else V.Hud.Pack
		V.dodgeBtn.Visible = V.touchMode and inTrial and V.snapshot.phase == "Active"
		-- Round 8: the pack slides and scales in, and slides out before it hides.
		local visibleNow = V.sessionShown and (V.invOpen or V.invClosing)
		if V.invOpen and V.invClosing then
			-- Reopened mid slide-out: cancel the close and replay the open beat.
			V.invClosing = false
			V.invShown = false
		end
		if V.invOpen and not V.invShown then
			V.invShown = true
			V.invPanel.Visible = true
			if V.invPanelRect then
				-- Round 29/56: the pack panel rises into place on one eased slide.
				-- Round 56 adds a small Back overshoot (2 px past the rest line, settled
				-- inside the same 0.3 s) so the panel lands with weight, not a snap.
				V.invPanel.Position = UDim2.fromOffset(V.invPanelRect.x, V.invPanelRect.y + 16)
				V.invPanel.Size = UDim2.fromOffset(V.invPanelRect.w, V.invPanelRect.h)
				Ease.tween(
					V.invPanel,
					0.3,
					{ Position = UDim2.fromOffset(V.invPanelRect.x, V.invPanelRect.y) },
					"back",
					"out"
				)
			end
			-- Round 45: one WindowOpen, at the seam hit inside startPackOpen.
			-- This used to play here as well, layering three UI sounds per open.
			V.startPackOpen()
		end
		if not V.invOpen and V.packConn then
			V.stopPackOpen()
		end
		if not V.invOpen and not V.invClosing then
			V.invShown = false
		end
		V.invPanel.Visible = visibleNow
		V.hintLabel.Visible = not V.touchMode and inTrial and V.snapshot.phase == "Active"
		if V.stickHint then
			V.stickHint.Visible = V.hintLabel.Visible and V.inputDevice == "gamepad"
		end
		V.timerLabel.TextColor3 = if V.snapshot.active and V.snapshot.secondsLeft <= V.def.Clock.WarningSeconds
			then GOLD
			else CYAN
		V.toast.Visible = V.toastLine ~= "" and os.clock() < V.toastUntil
		V.toast.Text = V.toastLine
		-- Round 21: one read only attribute with the live card state, so a replay
		-- can be read straight from the client: trial, phase, beat kind, the four
		-- beat flags, the Patron fields and the character count of the first
		-- line of the open win card (the trial text in use).
		local firstLine = ""
		if V.modal.Visible and V.snapshot.phase == "Clear" then
			local list = V.modal:FindFirstChild("Content")
			local body = if list then list:FindFirstChild("Line") else nil
			if body and body:IsA("TextLabel") then
				firstLine = body.Text
			end
		end
		local hudState = table.concat({
			V.trialNow,
			tostring(V.snapshot.phase),
			if V.beatKind == "" then "-" else V.beatKind,
			if V.beatSeen then "seen" else "-",
			if V.beatPatronShown then "patron" else "-",
			if V.beatFavorShown then "favor" else "-",
			if V.beatOutcomeShown then "outcome" else "-",
			tostring(V.snapshot.patronDone == true),
			V.snapshot.patronChosen or "",
			firstLine,
		}, "|")
		if hudState ~= V.hudStateNow then
			V.hudStateNow = hudState
			V.localPlayer:SetAttribute("HudState", hudState)
		end
		if V.touchMode and V.pauseButton then
			-- Shared run: no pause button at all.
			V.pauseButton.Visible = V.snapshot.canPause == true and V.snapshot.phase == "Active"
		end
		-- A phase change closes the live-play panels so they cannot sit on the card.
		if V.snapshot.phase ~= V.phaseNow then
			V.phaseNow = V.snapshot.phase
			if V.phaseNow ~= "Active" then
				V.kioskOpen = false
				V.invOpen = false
				V.invClosing = false
				V.invShown = false
				V.stopPackOpen()
				V.modalSignature = ""
				V.announcedTrial = ""
			end
			if V.phaseNow == "Active" then
				-- Retry: fade back in from the black wash. The arrival fade owns the wash.
				if not V.arrivalOn and V.wash.Visible and V.wash.BackgroundTransparency < 1 then
					V.fadeFrom(V.BLACK, 1 - V.wash.BackgroundTransparency, 0.4)
				end
			elseif V.phaseNow == "Clear" then
				-- Clear -> win: a short gold wash with a low whoosh, then the card.
				V.fadeFrom(GOLD, 0.5, 0.5)
				AudioDirector.play("CUT_SFX_Dive", { Volume = 0.55, Pitch = 0.82 })
				local gain = TrialLogic.clearReward(V.snapshot.trialId, true)
				if typeof(V.snapshot.reward) == "number" and V.snapshot.reward > 0 then
					gain = V.snapshot.reward
				end
				local stage = V.snapshot.aftermathStage or ""
				if V.def.Clear.AftermathTitle ~= nil and stage == "notice" and not V.beatSeen then
					V.beatSeen = true
					V.openBeat(gain)
				elseif stage == "patron" and not V.beatPatronShown then
					V.beatPatronShown = true
					V.openPatronBeat()
				elseif
					(stage == "favor" or stage == "carry" or stage == "ledger" or stage == "close")
					and V.def.Clear.AftermathFavorTitle ~= nil
					and not V.beatFavorShown
				then
					V.beatFavorShown = true
					V.openStageBeat(stage, V.snapshot.aftermathGain or 0, V.snapshot.aftermathPlain)
				end
			elseif V.phaseNow == "Fail" then
				V.fadeFrom(V.BLACK, 0.55, 0.45)
			end
		end
		-- Round 18: the Patron choice lands. Print the result line once, then fold.
		if V.beatOpen and V.beatKind == "patron" and not V.beatPatronDone and V.snapshot.aftermathDone then
			V.beatPatronDone = true
			V.closePatronBeat(V.snapshot.aftermathChoice or "", V.snapshot.aftermathGain or 0)
		end
		-- Round 19: the Trial Two Patron choice lands on one card each way.
		-- Round 53: a late join has no Patron Call (patronChosen is empty), so no
		-- outcome beat opens for it.
		if V.snapshot.phase ~= "Clear" or (V.snapshot.trialId or "") ~= "trial-two" then
			V.beatOutcomeShown = false
		elseif
			V.snapshot.patronDone
			and (V.snapshot.patronChosen or "") ~= ""
			and not V.beatOutcomeShown
			and not V.beatOpen
		then
			V.beatOutcomeShown = true
			V.openOutcomeBeat(V.snapshot.patronChosen or "none")
		end
		-- Round 118 UI-01: the trial announcement enters once when the trial
		-- starts. Any input dismisses it; it never blocks play underneath.
		if
			V.sessionShown
			and V.snapshot.phase == "Active"
			and V.announceCard ~= nil
			and V.announcedTrial ~= V.trialNow
		then
			V.announcedTrial = V.trialNow
			V.announceCard:show({
				title = V.def.Title or "",
				clock = TrialLogic.formatClock(V.def.Clock.Seconds),
				line = TextData.Menu.SystemLines[3] or "",
			})
		end
		V.updateButtonStates(false)
		V.rebuildModal()
		-- Round 7: while a modal or the pack panel is open, the top bar, the
		-- scenario card and the toast step out of the way, so nothing ghosts
		-- through the panel or sits half hidden behind its edge.
		local overlay = V.modal.Visible or V.invPanel.Visible
		V.bar.Visible = not overlay
		V.panel.Visible = V.panelOpen and not overlay
		if overlay then
			V.toast.Visible = false
		end
		-- Round 18: the toast strip and the quiet line never draw over the
		-- reward aftermath card; the attribute tells FlowController.
		if V.beatOpen then
			V.toast.Visible = false
		end
		if V.localPlayer:GetAttribute("AftermathBeatOpen") ~= V.beatOpen then
			V.localPlayer:SetAttribute("AftermathBeatOpen", V.beatOpen)
		end
		if V.touchMode then
			if V.touchLayer then
				V.touchLayer.GroupTransparency = if overlay
					then 1
					else 1 - TrialLayout.touchControlAlpha(V.snapshot.phase)
			end
			local blockedNow = V.modal.Visible
			if blockedNow and not V.controlsBlocked then
				V.resetTouchInput()
			end
			V.controlsBlocked = blockedNow
		end
	end

	-- Wave and warning lines are drawn by the wave banner, not the toast strip.
end

return Refresh
