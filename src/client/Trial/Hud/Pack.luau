--!strict
--[[
	Pack.luau (client/Trial/Hud)
	Section of TrialHud moved from client/Trial/TrialHud.luau. Same layout and behaviour.
--]]
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Ease = require(Shared:WaitForChild("Ease"))
local Palette = require(Shared:WaitForChild("Palette"))
local Theme = require(Shared:WaitForChild("Theme"))
local TrialData = require(Shared:WaitForChild("TrialData"))
local SoundHooks = require(script.Parent.Parent.Parent:WaitForChild("Audio"):WaitForChild("SoundHooks"))
local AudioDirector = require(script.Parent.Parent.Parent:WaitForChild("Audio"):WaitForChild("AudioDirector"))
local UIKit = require(script.Parent.Parent.Parent:WaitForChild("UI"):WaitForChild("UIKit"))

local Kit = require(script.Parent:WaitForChild("Kit"))
local glassFrame = Kit.glassFrame
local makeLabel = Kit.makeLabel
local makeButton = Kit.makeButton
local addBrackets = Kit.addBrackets
local GOLD = Kit.GOLD
local CYAN = Kit.CYAN

local Pack = {}

function Pack.build(V: any)
	-- ------------------------------------------------------------ pack (inventory)
	-- One clean panel lists what the Bearer carries this run: counts from the
	-- server snapshot only. USE spends the bandage when hurt, else a flare.
	V.invPanel = glassFrame(V.root, "InventoryPanel", CYAN)
	V.invPanel.ZIndex = 6
	V.invPanel.Visible = false
	V.invPanel.BackgroundTransparency = 0.03
	addBrackets(V.invPanel)
	V.invTitle = makeLabel(V.invPanel, "Title", V.Hud.InventoryTitle, Theme.Font.Holo, 10, CYAN)
	V.invTitle.Position = UDim2.fromOffset(8, 5)
	V.invTitle.Size = UDim2.new(1, -16, 0, 14)
	V.invTitle.ZIndex = 7
	V.invRule = Instance.new("Frame")
	V.invRule.Name = "Rule"
	V.invRule.BackgroundColor3 = GOLD
	V.invRule.BorderSizePixel = 0
	V.invRule.Position = UDim2.fromOffset(8, 21)
	V.invRule.Size = UDim2.new(1, -16, 0, 1)
	V.invRule.ZIndex = 7
	V.invRule.Parent = V.invPanel
	-- Round 8: the pack is a real row list instead of one text block. Each row
	-- has an icon chip, a name, a count and a one line description; USE and
	-- CLOSE sit in the panel foot, and the whole panel slides and scales in.
	V.invRows = Instance.new("ScrollingFrame")
	V.invRows.Name = "PackRows"
	V.invRows.BackgroundTransparency = 1
	V.invRows.BorderSizePixel = 0
	V.invRows.Position = UDim2.fromOffset(8, 26)
	V.invRows.Size = UDim2.new(1, -16, 1, -62)
	V.invRows.CanvasSize = UDim2.new(0, 0, 0, 0)
	V.invRows.AutomaticCanvasSize = Enum.AutomaticSize.Y
	V.invRows.ScrollBarThickness = 3
	V.invRows.ScrollBarImageColor3 = CYAN
	V.invRows.ZIndex = 7
	V.invRows.Parent = V.invPanel
	V.invRowsW = 260
	V.invSig = ""
	V.invPanelRect = nil
	V.invShown = false
	V.invClosing = false
	-- Round 45: one close path for CLOSE, P and the touch PACK button, defined
	-- below with the open beat it has to stop.
	V.invUse = makeButton(V.invPanel, "InventoryUse", V.Hud.InventoryUse, Palette.Good, function()
		if V.controlsBlocked or not V.invOpen then
			return
		end
		-- Round 45: tapping USE during the open beat completes the beat first,
		-- and a selected card is the one that gets used.
		V.stopPackOpen()
		local bandages = V.snapshot.bandage + (V.snapshot.foundBandages or 0)
		local canHeal = bandages > 0 and V.snapshot.health < V.snapshot.maxHealth
		local canFlare = V.snapshot.flares > 0
		local kind = if V.selectedRow then V.selectedRow:GetAttribute("Kind") else nil
		if canFlare and (kind == "flare" or not canHeal) then
			V.onAction("Flare", nil)
		elseif canHeal then
			V.onAction("Bandage", nil)
		end
	end)
	V.invUse.ZIndex = 8
	V.invUse.TextSize = 11
	V.invClose = makeButton(V.invPanel, "InventoryClose", V.Hud.InventoryClose, Palette.Paper, function()
		if V.controlsBlocked or not V.invOpen then
			return
		end
		V.closePack()
	end)
	V.invClose.ZIndex = 8
	V.invClose.TextSize = 10
	-- Round 29: the pack opens as a short beat: the gold seam draws down the
	-- panel while the gold window hum rises under it, then each card drops
	-- from the seam, lands, dips a hair and settles. The hum fades as the last
	-- card rests. P (or CLOSE) stops it at once.
	-- Round 45: the beat is tightened for live play (was ~1.6-2.0 s with an
	-- empty panel for the first half second): seam 0.16 s, cards staggered
	-- 0.045 s, flight 0.26 s easing out, readable inside ~0.65 s.
	V.packConn = nil
	V.packBase = {}
	V.stopPackOpen = function()
		if V.packConn then
			V.packConn:Disconnect()
			V.packConn = nil
		end
		for _, row in V.invRows:GetChildren() do
			if row:IsA("Frame") then
				row.Visible = true
				row.Rotation = 0
				local b0 = V.packBase[row]
				if b0 then
					row.Position = UDim2.fromOffset(b0.x, b0.y)
					row.Size = UDim2.new(0, b0.w, 0, b0.h)
				end
				local hit = row:FindFirstChild("LandHit")
				if hit then
					hit:Destroy()
				end
			end
		end
		V.packBase = {}
		local seam = V.invPanel:FindFirstChild("Seam")
		if seam then
			seam:Destroy()
		end
		-- Round 45: the gold window hum is looped; every stop path fades it, so
		-- closing early no longer leaves it droning until trial teardown.
		AudioDirector.fadeOut("CUT_SFX_Gold_Window_Hum", 0.25)
	end
	V.startPackOpen = function()
		V.stopPackOpen()
		if not UIKit.motionEnabled() then
			return
		end
		local rows = V.invRows:GetChildren()
		if #rows == 0 then
			return
		end
		local seam = Instance.new("Frame")
		seam.Name = "Seam"
		seam.AnchorPoint = Vector2.new(0.5, 0.5)
		-- Round 45: anchored to the rows area (which starts at y 26), not the
		-- panel centre, so it never overshoots into the title or foot on touch.
		seam.Position = UDim2.new(0.5, 0, 0, 26 + V.invRows.AbsoluteSize.Y / 2)
		seam.Size = UDim2.fromOffset(2, 6)
		seam.BackgroundColor3 = GOLD
		seam.BorderSizePixel = 0
		seam.ZIndex = 12
		seam.Parent = V.invPanel
		local base: { [Instance]: { x: number, y: number, w: number, h: number } } = {}
		for _, row in rows do
			if row:IsA("Frame") then
				base[row] = {
					x = row.Position.X.Offset,
					y = row.Position.Y.Offset,
					w = row.Size.X.Offset,
					h = row.Size.Y.Offset,
				}
			end
		end
		V.packBase = base
		-- Quick build, then the drop. Times in seconds from the first frame.
		local build, stagger, flight, settle, hitTime = 0.16, 0.045, 0.26, 0.12, 0.18
		-- The gold window hum rises through the build and fades as the cards rest.
		AudioDirector.fadeIn("CUT_SFX_Gold_Window_Hum", build + 0.15, { Volume = 0.85 })
		local start = os.clock()
		local humDownAt = build + (#rows - 1) * stagger + flight + settle
		local humDown = false
		local openHit = false
		V.packConn = RunService.Heartbeat:Connect(function()
			local t = os.clock() - start
			if not openHit and t >= build then
				openHit = true
				SoundHooks.play(TrialData.Sounds.WindowOpen, 0.55)
			end
			if seam.Parent then
				local grow = math.clamp(t / build, 0, 1)
				-- Slow start, even pull: the seam eases down the panel.
				local ease = grow * grow * (3 - 2 * grow)
				seam.Size = UDim2.fromOffset(2 + ease * 4, 6 + ease * (V.invRows.AbsoluteSize.Y + 2))
				seam.BackgroundTransparency = math.clamp((t - build) / 0.24, 0, 1)
			end
			if not humDown and t >= humDownAt then
				humDown = true
				AudioDirector.fadeOut("CUT_SFX_Gold_Window_Hum", 0.4)
			end
			local area = V.invRows.AbsoluteSize
			for index, row in rows do
				local b = base[row]
				if row.Parent ~= nil and row:IsA("Frame") and b ~= nil then
					local t0 = build + (index - 1) * stagger
					local dropEnd = t0 + flight
					local fromX = (area.X - b.w) / 2
					local fromY = area.Y * 0.5
					if t < t0 then
						-- Still folded at the seam: small, centred, edge on.
						row.Visible = false
						row.Size = UDim2.new(0, b.w, 0, math.max(4, math.floor(b.h * 0.22)))
						row.Position = UDim2.fromOffset(math.floor(fromX), math.floor(fromY))
						row.Rotation = 0
					elseif t < dropEnd then
						-- The drop: fast off the seam, easing into the landing.
						row.Visible = true
						local k = (t - t0) / flight
						local e = 1 - (1 - k) ^ 3
						local fold = math.min(1, k * 2.2)
						row.Size = UDim2.new(0, b.w, 0, math.floor(b.h * 0.22 + (b.h - b.h * 0.22) * fold))
						row.Position = UDim2.fromOffset(
							math.floor(fromX + (b.x - fromX) * e),
							math.floor(fromY + (b.y - fromY) * e)
						)
						row.Rotation = 0
					else
						local since = t - dropEnd
						-- Weight: land 2 px low, then settle back into the rest line.
						local dip = if since < settle then 1 - since / settle else 0
						row.Position = UDim2.fromOffset(b.x, b.y + math.floor(dip * 2 + 0.5))
						row.Size = UDim2.new(0, b.w, 0, b.h)
						row.Rotation = 0
						if since <= hitTime and row:FindFirstChild("LandHit") == nil then
							-- Round 45: a soft tick as each card lands, rising a
							-- step per card so the pack reads as dealt, not dumped.
							AudioDirector.play(TrialData.Sounds.Click, { Volume = 0.18, Pitch = 0.9 + index * 0.07 })
							local hit = Instance.new("Frame")
							hit.Name = "LandHit"
							hit.BackgroundColor3 = GOLD
							hit.BackgroundTransparency = 0.62
							hit.BorderSizePixel = 0
							hit.Size = UDim2.fromScale(1, 1)
							hit.ZIndex = 11
							hit.Parent = row
							local hitCorner = Instance.new("UICorner")
							hitCorner.CornerRadius = UDim.new(0, 3)
							hitCorner.Parent = hit
							UIKit.tween(hit, hitTime, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad)
							task.delay(hitTime + 0.05, function()
								if hit.Parent then
									hit:Destroy()
								end
							end)
						end
					end
				end
			end
			local total = build + (#rows - 1) * stagger + flight + settle + hitTime
			if t > total then
				V.stopPackOpen()
			end
		end)
	end
	-- Round 45: the one pack close. Slides out, then actually hides and resets
	-- the open state. The old CLOSE handler set invClosing and nothing ever
	-- cleared it, so the panel stayed on screen shifted right forever and
	-- reopening showed the offset panel with no open beat.
	V.closeToken = 0
	V.closePack = function()
		if not V.invOpen then
			return
		end
		V.invOpen = false
		V.stopPackOpen()
		V.invClosing = true
		V.closeToken += 1
		local token = V.closeToken
		-- Round 56: close with a small anticipation and overshoot (the panel
		-- leans in a hair, then leaves); Reduce Motion still cuts straight out.
		if V.invPanelRect then
			if UIKit.motionEnabled() then
				Ease.tween(
					V.invPanel,
					0.16,
					{ Position = UDim2.fromOffset(V.invPanelRect.x + 16, V.invPanelRect.y - 2) },
					"back",
					"in"
				)
			else
				V.invPanel.Position = UDim2.fromOffset(V.invPanelRect.x + 18, V.invPanelRect.y)
			end
		end
		SoundHooks.play(TrialData.Sounds.WindowClose, 0.45)
		V.refresh()
		task.delay(0.18, function()
			if token ~= V.closeToken or V.invOpen then
				return
			end
			V.invClosing = false
			V.invShown = false
			V.refresh()
		end)
	end

	-- Desktop key hints along the bottom edge; touch gets its own buttons.
end

return Pack
