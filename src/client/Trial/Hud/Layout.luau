--!strict
--[[
	Layout.luau (client/Trial/Hud)
	Section of TrialHud moved from client/Trial/TrialHud.luau. Same layout and behaviour.
--]]
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local TrialLayout = require(Shared:WaitForChild("TrialLayout"))

local Kit = require(script.Parent:WaitForChild("Kit"))
local setRect = Kit.setRect
local pageLabel = Kit.pageLabel
local longestPageText = Kit.longestPageText

local Layout = {}

function Layout.build(V: any)
	-- ------------------------------------------------------------ layout and refresh
	V.relayout = function()
		local size = V.root.AbsoluteSize
		local W = math.max(320, size.X)
		local H = math.max(240, size.Y)
		local panelContent = {
			title = V.def.Window.Title,
			page = pageLabel(V.def, 1),
			body = longestPageText(V.def),
		}
		local layout = TrialLayout.compute(W, H, V.panelOpen, V.touchMode, panelContent)
		setRect(V.bar, layout.bar)
		-- The clock is the loudest number after the health badge: let it use a
		-- little of the cell gap so the full time reads, scaled up on desktop.
		setRect(
			V.timerLabel,
			{ x = layout.timer.x - 5, y = layout.timer.y, w = layout.timer.w + 10, h = layout.timer.h }
		)
		V.timerLabel.TextSize = if W >= 900 then 24 else 21
		setRect(V.healthBox, layout.health)
		V.healthBaseScale = if W >= 900 then 0.92 else 1.0
		V.healthScale.Scale = V.healthBaseScale
		setRect(V.waveLabel, layout.wave)
		setRect(V.flaresLabel, layout.flares)
		-- Round 121 ST-01: the real stat line sits just under the top bar, on the
		-- right half so the announcement card does not cover it on a phone.
		setRect(V.statsLabel, {
			x = layout.bar.x + math.floor(layout.bar.w * 0.5),
			y = layout.bar.y + layout.bar.h + 3,
			w = math.max(100, math.floor(layout.bar.w * 0.5) - 4),
			h = 14,
		})
		-- Marks sits quieter, near PACK (or beside the action cluster on desktop).
		if V.touchMode then
			local pack = layout.packBtn
			if H > W then
				setRect(
					V.marksLabel,
					{ x = pack.x, y = math.max(layout.bar.y + layout.bar.h + 2, pack.y - 18), w = pack.w, h = 14 }
				)
			else
				local mw = 92
				setRect(
					V.marksLabel,
					{ x = math.max(layout.panel.x + 6, pack.x - mw - 8), y = pack.y + 17, w = mw, h = 14 }
				)
			end
		else
			local mw = 96
			setRect(V.marksLabel, { x = layout.bandageBtn.x - mw - 6, y = layout.bandageBtn.y - 18, w = mw, h = 14 })
		end
		V.marksLabel.TextXAlignment = Enum.TextXAlignment.Right
		setRect(V.readBtn, layout.readBtn)
		setRect(V.panel, layout.panel)
		V.panel.Visible = V.panelOpen
		V.readBtn.Text = if V.panelOpen then V.Hud.FoldWindow else V.Hud.ReadWindow
		-- Header: the title and the page label share one row when they fit;
		-- otherwise the page label drops under the title, right aligned. The
		-- body starts below the gold rule either way.
		V.panelTitle.TextSize = if W < 520 then 9 else 10
		if layout.panelTwoLine then
			V.panelTitle.Size = UDim2.new(1, -16, 0, 14)
			V.panelPage.Position = UDim2.new(1, -(8 + layout.panelPageW), 0, 17)
		else
			V.panelTitle.Size = UDim2.new(1, -(16 + layout.panelPageW + 6), 0, 14)
			V.panelPage.Position = UDim2.new(1, -(8 + layout.panelPageW), 0, 5)
		end
		V.panelPage.Size = UDim2.fromOffset(layout.panelPageW, 14)
		V.goldRule.Position = UDim2.fromOffset(8, layout.panelBodyTop - 4)
		V.panelBody.Position = UDim2.fromOffset(8, layout.panelBodyTop)
		V.panelBody.Size = UDim2.new(1, -16, 1, -(layout.panelBodyTop + 4))
		setRect(V.kioskBtn, layout.kioskBtn)
		setRect(V.searchBtn, layout.searchBtn)
		setRect(V.strikeBtn, layout.strikeBtn)
		setRect(V.flareBtn, layout.flareBtn)
		setRect(V.bandageBtn, layout.bandageBtn)
		setRect(V.dodgeBtn, layout.dodgeBtn)
		setRect(V.giftBtn, layout.giftBtn)
		-- Pack panel: right side, clear of the top bar; USE and CLOSE share its foot.
		local invW = math.min(300, W - 24)
		local invH = 158
		local invX = W - invW - 12
		local invY = 56
		if V.touchMode then
			-- Touch: the pack panel sits directly above the PACK button and ends
			-- clear of it, so CLOSE PACK is never under the panel (round 6).
			invH = math.clamp(layout.packBtn.y - 53, 120, 158)
			invY = math.max(6, layout.packBtn.y - 5 - invH)
		end
		local packRect = { x = invX, y = invY, w = invW, h = invH }
		V.invPanelRect = packRect
		V.invRowsW = invW - 24
		if not V.invOpen and not V.invClosing then
			setRect(V.invPanel, packRect)
		end
		if V.touchMode then
			-- Round 19 phone pass: USE and CLOSE are thumb targets, 44 px high.
			setRect(V.invUse, { x = invW - 104, y = invH - 50, w = 96, h = 44 })
			setRect(V.invClose, { x = 8, y = invH - 50, w = 88, h = 44 })
			V.invRows.Size = UDim2.new(1, -16, 1, -82)
		else
			setRect(V.invUse, { x = invW - 84, y = invH - 28, w = 76, h = 22 })
			setRect(V.invClose, { x = 8, y = invH - 28, w = 72, h = 22 })
			V.invRows.Size = UDim2.new(1, -16, 1, -60)
		end
		-- Key hints sit one clear row above the bottom buttons (button top is
		-- H - 46) and above the quiet notice band (H - 70 to H - 56), so nothing
		-- covers them: not KIOSK and SEARCH at the left, not the quiet line.
		if V.inputDevice == "gamepad" and not V.touchMode then
			setRect(V.stickHint, { x = 148, y = H - 88, w = 148, h = 16 })
			setRect(V.hintLabel, { x = 302, y = H - 88, w = math.max(80, W - 450), h = 16 })
		else
			setRect(V.hintLabel, { x = 148, y = H - 88, w = math.max(80, W - 300), h = 16 })
		end
		if V.touchMode then
			setRect(V.packBtn, layout.packBtn)
		end
		if V.touchMode and V.movePad and V.moveKnob then
			setRect(V.movePad, layout.movePad)
			V.movePadRect = layout.movePad
			V.moveKnobRect = layout.moveKnob
			V.moveKnob.Size = UDim2.fromOffset(layout.moveKnob.w, layout.moveKnob.h)
			V.setKnobLocal(
				math.floor((layout.movePad.w - layout.moveKnob.w) / 2),
				math.floor((layout.movePad.h - layout.moveKnob.h) / 2)
			)
			if V.pauseButton then
				setRect(V.pauseButton, layout.pauseBtn)
			end
		end
		V.modalRect = layout.window
		setRect(V.modal, layout.window)
		-- Toast sits right of the scenario column under the top bar.
		local toastRect = TrialLayout.toastRect(W, H, V.panelOpen, V.touchMode, panelContent)
		setRect(V.toast, toastRect)
		-- Round 20: the aftermath choice buttons are 44 px tall and shrink together
		-- on a narrow screen, so neither ever runs off the edge.
		local beatW = math.min(396, W - 24)
		V.beatChoices.Size = UDim2.fromOffset(beatW, 44)
		V.beatAccept.Size = UDim2.fromOffset(math.floor((beatW - 8) / 2), 44)
		V.beatDecline.Size = UDim2.fromOffset(math.floor((beatW - 8) / 2), 44)
	end
end

return Layout
