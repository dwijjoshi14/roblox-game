--!strict
--[[
	View.luau (client/Trial/Hud)
	Section of TrialHud moved from client/Trial/TrialHud.luau. Same layout and behaviour.
--]]
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local TrialData = require(Shared:WaitForChild("TrialData"))
local TrialLogic = require(Shared:WaitForChild("TrialLogic"))
local SoundHooks = require(script.Parent.Parent.Parent:WaitForChild("Audio"):WaitForChild("SoundHooks"))

type View = any

local Kit = require(script.Parent:WaitForChild("Kit"))
local pageText = Kit.pageText
local pageLabel = Kit.pageLabel
local GOLD = Kit.GOLD
local MOVE_PAD_SLOP = Kit.MOVE_PAD_SLOP

local View = {}

function View.build(V: any)
	V.isBannerLine = function(line: string): boolean
		if line == "" then
			return false
		end
		local lines: any = V.def.Lines
		return line == lines.Wave1
			or line == lines.Wave2
			or line == lines.Wave3
			or line == lines.Wave4
			or line == lines.FinalWarning
	end

	V.view = {
		show = function(_self: View)
			V.sessionShown = true
			V.gui.Enabled = true
			-- Round 8: the trial opens out of a short black wash, so the cut from
			-- the cutscene (or a retry) is a fade, not a cut.
			-- Round 16: fixed 0.55 s from a fixed signal (HUD shown, cutscene gone).
			V.arriveFade()
			V.refresh()
		end,
		hide = function(_self: View)
			V.gui.Enabled = false
			V.washSeq += 1
			V.wash.Visible = false
			V.wash.BackgroundTransparency = 1
			V.beatSeq += 1
			V.beatOpen = false
			V.beatKind = ""
			V.beatPatronDone = false
			V.beatFavorShown = false
			V.beatOutcomeShown = false
			V.beat.Visible = false
			V.beatChoices.Visible = false
			V.beatName.Visible = false
			V.beatNote.Visible = false
			V.toast.Visible = false
			V.toastLine = ""
			V.kioskOpen = false
			V.invOpen = false
			V.invClosing = false
			V.invShown = false
			V.stopPackOpen()
			V.invPanel.Visible = false
			V.packBtn.Visible = false
			V.dodgeBtn.Visible = false
			V.hintLabel.Visible = false
			if V.stickHint then
				V.stickHint.Visible = false
			end
			V.announcedTrial = ""
			if V.announceCard then
				V.announceCard:dismiss()
				V.announceCard.root.Visible = false
			end
			V.controlsBlocked = false
			V.resetTouchInput()
			V.modalSignature = ""
			V.lastEventId = 0
			V.declinePlayed = false
			V.clearModal()
			V.modalFocusButton = nil
			if V.focusRing then
				V.focusRing.Visible = false
			end
			V.modal.Visible = false
			V.modal.Active = false
			V.localPlayer:SetAttribute("TrialCardOpen", false)
			V.localPlayer:SetAttribute("AftermathBeatOpen", false)
			V.resetDeclineVisuals()
		end,
		say = function(_self: View, line: string)
			if line ~= "" then
				V.toastLine = line
				V.toastUntil = os.clock() + 4.2
				V.toast.Text = line
				V.toast.Visible = not V.beatOpen
				SoundHooks.play(TrialData.Sounds.Toast, 0.6)
			end
		end,
		apply = function(_self: View, nextSnapshot: Net.TrialSnapshot)
			-- Round 21: the trial id decides the card text and the beats. A HUD is
			-- created for trial one, so the old check against the default snapshot
			-- missed the first snapshot of a replay and kept the last trial's def.
			local trialId = nextSnapshot.trialId or "trial-one"
			local switched = trialId ~= V.trialNow
			V.snapshot = nextSnapshot
			if switched then
				V.trialNow = trialId
				V.def = TrialData.getTrial(trialId)
				V.Hud = V.def.Hud
				V.page = 1
				V.kioskOpen = false
				V.modalSignature = ""
				V.declinePlayed = false
				-- Every beat flag and the open beat are trial scoped: reset them so
				-- the replay shows its own beats in order.
				V.beatSeq += 1
				V.beatOpen = false
				V.beatKind = ""
				V.beatSeen = false
				V.beatPatronShown = false
				V.beatPatronDone = false
				V.beatFavorShown = false
				V.beatOutcomeShown = false
				V.beat.Visible = false
				V.beatChoices.Visible = false
				V.beatName.Visible = false
				V.beatNote.Visible = false
				V.localPlayer:SetAttribute("AftermathBeatOpen", false)
				V.announcedTrial = ""
				if V.announceCard then
					V.announceCard:dismiss()
					V.announceCard.root.Visible = false
				end
				V.panelTitle.Text = V.def.Window.Title
				V.panelBody.Text = pageText(V.def, V.page)
				V.panelPage.Text = pageLabel(V.def, V.page)
				V.relayout()
				V.readBtn.Text = if V.panelOpen then V.Hud.FoldWindow else V.Hud.ReadWindow
				V.kioskBtn.Text = V.Hud.Kiosk
				-- Trial Two has no search spots: keep the label a string, never nil.
				if not V.touchMode then
					V.searchBtn.Text = V.Hud.Search or ""
				end
				V.hintLine = V.hintLine or V.Hud.KeyHints or ""
				if V.applyHint then
					V.applyHint()
				else
					V.hintLabel.Text = V.hintLine
				end
				if V.pauseButton then
					V.pauseButton.Text = V.Hud.Pause
				end
			end
			if nextSnapshot.eventId ~= V.lastEventId then
				V.lastEventId = nextSnapshot.eventId
				if V.isBannerLine(nextSnapshot.line) and nextSnapshot.event ~= TrialData.Events.Hidden then
					-- The wave banner shows the wave and warning lines. The toast
					-- strip stays clear so the two never overlap under the top bar.
					-- Round 53: the hidden banner draws its own line, so the Wave 3
					-- line comes up as the toast (the Warden is named there).
					V.toastLine = ""
					V.toastUntil = 0
				elseif nextSnapshot.line ~= "" then
					V.toastLine = nextSnapshot.line
					V.toastUntil = os.clock() + 4.2
					-- Round 19: the kiosk Brass Flare purchase gets its own short card.
					if
						nextSnapshot.event == TrialData.Events.Buy
						and (nextSnapshot.trialId or "trial-one") == "trial-two"
						and nextSnapshot.line == V.def.Lines.BuySignal
					then
						V.openBrassBeat()
					end
				else
					V.toastUntil = os.clock() + 4.2
				end
			end
			V.refresh()
		end,
		togglePanel = function(_self: View)
			V.panelOpen = not V.panelOpen
			SoundHooks.play(TrialData.Sounds.Click, 0.5)
			V.relayout()
		end,
		toggleInventory = function(_self: View)
			-- The pack is a live-play panel: it never opens on the fail or clear card.
			if V.phaseNow ~= "Active" or V.controlsBlocked then
				return
			end
			if V.invOpen then
				V.closePack()
			else
				V.invOpen = true
				SoundHooks.play(TrialData.Sounds.Click, 0.5)
				V.refresh()
			end
		end,
		toggleKiosk = function(_self: View)
			-- The kiosk never opens behind the fail or clear card.
			if V.phaseNow ~= "Active" or V.controlsBlocked then
				return
			end
			V.kioskOpen = not V.kioskOpen
			V.modalSignature = ""
			SoundHooks.play(TrialData.Sounds.Click, 0.5)
			if V.kioskOpen then
				-- Kiosk lid: the metal lever clunk as the stall opens.
				SoundHooks.play(TrialData.Sounds.Interact, 0.6)
			end
			V.refresh()
		end,
		-- Round 117 INP-01: device glyphs follow the last input; gamepad buttons
		-- route modal focus and confirm to the same button closures as touch.
		setGlyphs = function(_self: View, text: string)
			V.hintLine = text or ""
			if V.applyHint then
				V.applyHint()
			elseif V.hintLabel then
				V.hintLabel.Text = V.hintLine
			end
		end,
		setInputDevice = function(_self: View, device: string)
			V.setInputDevice(device)
			if V.applyHint then
				V.applyHint()
			end
			V.relayout()
			V.refresh()
		end,
		gamepadButton = function(_self: View, keyName: string): boolean
			return V.gamepadButton(keyName)
		end,
		padNav = function(_self: View, step: number)
			if V.modal.Visible then
				V.modalMoveFocus(step)
			end
		end,
		wantsPadNav = function(_self: View): boolean
			return V.modal.Visible == true
		end,
		destroy = function(_self: View)
			V.stopPackOpen()
			if V.announceCard then
				V.announceCard:destroy()
			end
			V.localPlayer:SetAttribute("TrialCardOpen", false)
			-- Every signal this HUD owns is released, so nothing fires after it is gone.
			for _, connection in V.connections do
				connection:Disconnect()
			end
			table.clear(V.connections)
			V.gui:Destroy()
		end,
	}
end

function View.finish(V: any)
	if V.touchMode then
		local function localPoint(input: InputObject): Vector2
			local origin = V.root.AbsolutePosition
			local pos = input.Position
			return Vector2.new(pos.X - origin.X, pos.Y - origin.Y)
		end

		-- Left thumb drive: starts inside the resting ring and follows the push.
		-- A second finger on the right half can drag the camera at the same time;
		-- a tap on Swing or Flare is handled by its TextButton and leaves the drag alive.
		table.insert(
			V.connections,
			UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
				if V.gui.Parent == nil or not V.gui.Enabled or gameProcessed then
					return
				end
				if input.UserInputType ~= Enum.UserInputType.Touch then
					return
				end
				if V.snapshot.phase ~= "Active" or V.controlsBlocked then
					return
				end
				local pos = localPoint(input)
				local padRect = V.movePadRect
				-- Forgiving thumb zone: a touch in the lower-left corner around the
				-- ring starts the walk, so a thumb that misses the ring by a few
				-- pixels still moves the Bearer.
				local slop = MOVE_PAD_SLOP
				if
					padRect
					and V.moveTouchId == nil
					and pos.X >= padRect.x - slop
					and pos.X <= padRect.x + padRect.w + slop
					and pos.Y >= padRect.y - slop
					and pos.Y <= padRect.y + padRect.h + slop
				then
					V.moveTouchId = input
					V.updateTouchMove(pos)
				elseif V.lookTouchId == nil and pos.X >= V.root.AbsoluteSize.X * 0.5 then
					V.lookTouchId = input
					V.lookLast = pos
				end
			end)
		)

		table.insert(
			V.connections,
			UserInputService.InputChanged:Connect(function(input: InputObject, _gameProcessed: boolean)
				if V.gui.Parent == nil or not V.gui.Enabled then
					return
				end
				if input.UserInputType ~= Enum.UserInputType.Touch then
					return
				end
				if input == V.moveTouchId then
					V.updateTouchMove(localPoint(input))
				elseif input == V.lookTouchId then
					if V.snapshot.phase ~= "Active" or V.controlsBlocked then
						V.lookTouchId = nil
						return
					end
					local pos = localPoint(input)
					local delta = pos - V.lookLast
					V.lookLast = pos
					if V.touchCallbacks then
						V.touchCallbacks.look(delta)
					end
				end
			end)
		)

		table.insert(
			V.connections,
			UserInputService.InputEnded:Connect(function(input: InputObject)
				if input == V.moveTouchId then
					V.moveTouchId = nil
					if V.touchCallbacks then
						V.touchCallbacks.move(Vector2.zero)
					end
					if V.movePadRect and V.moveKnobRect then
						V.setKnobLocal(
							math.floor((V.movePadRect.w - V.moveKnobRect.w) / 2),
							math.floor((V.movePadRect.h - V.moveKnobRect.h) / 2)
						)
					end
				elseif input == V.lookTouchId then
					V.lookTouchId = nil
				end
			end)
		)
	end

	V.applyHint = function()
		local text = V.hintLine or ""
		-- The gamepad hint draws the two stick icons and short words first,
		-- so the text line carries the button glyphs only.
		if V.inputDevice == "gamepad" and not V.touchMode then
			text = string.gsub(text, "^L Move  R Look  ", "")
		end
		if V.hintLabel then
			V.hintLabel.Text = text
		end
	end
	V.root:GetPropertyChangedSignal("AbsoluteSize"):Connect(V.relayout)
	V.applyHint()
	V.relayout()
	-- Message sound on first open, like the gold window unfolding.
	SoundHooks.play(TrialData.Sounds.WindowOpen, 0.6)
	table.insert(
		V.connections,
		RunService.RenderStepped:Connect(function()
			if V.gui.Parent == nil then
				return
			end
			if V.snapshot.active and V.snapshot.endsAt > 0 then
				-- Round 45: the clock text changes once a second; do not rebuild
				-- and reassign it every frame.
				local left = math.max(0, V.snapshot.endsAt - workspace:GetServerTimeNow())
				local whole = math.ceil(left)
				if whole ~= V.lastTimerSecond then
					V.lastTimerSecond = whole
					V.timerLabel.Text = TrialLogic.formatClock(left)
				end
				if V.snapshot.secondsLeft <= V.def.Clock.WarningSeconds then
					V.timerLabel.TextColor3 = GOLD
				end
			end
			-- Cooldown rings fill back while an action is cooling down.
			if V.tickButtons then
				V.tickButtons()
			end
			-- Low health pulls the eye to the badge with a soft breath, no full
			-- screen flash: the rim and glow pulse while the diamond stays put.
			local pulse = 0.5 + 0.5 * math.sin(os.clock() * 5.5)
			if V.healthLow then
				V.healthGlow.BackgroundTransparency = 0.52 + 0.34 * pulse
				V.healthDiamondStroke.Transparency = 0.05 + 0.26 * pulse
				V.healthScale.Scale = (V.healthBaseScale or 1) * (1 + 0.045 * pulse)
			else
				V.healthGlow.BackgroundTransparency = 0.88
				V.healthDiamondStroke.Transparency = if V.snapshot.coldDrain == true then 0.05 else 0.12
				V.healthScale.Scale = V.healthBaseScale or 1
			end
			if V.toast.Visible and (os.clock() >= V.toastUntil or V.beatOpen) then
				V.toast.Visible = false
			end
			if V.focusRing and V.focusRing.Visible and V.placeFocusRing then
				V.placeFocusRing()
			end
		end)
	)
	V.refresh()
	return V.view
end

return View
