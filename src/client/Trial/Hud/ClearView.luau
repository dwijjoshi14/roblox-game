--!strict
--[[
	ClearView.luau (client/Trial/Hud)
	Section of TrialHud moved from client/Trial/TrialHud.luau. Same layout and behaviour.
--]]
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Palette = require(Shared:WaitForChild("Palette"))
local Theme = require(Shared:WaitForChild("Theme"))
local TrialData = require(Shared:WaitForChild("TrialData"))
local TrialLayout = require(Shared:WaitForChild("TrialLayout"))
local TrialLogic = require(Shared:WaitForChild("TrialLogic"))
local SoundHooks = require(script.Parent.Parent.Parent:WaitForChild("Audio"):WaitForChild("SoundHooks"))
local UIKit = require(script.Parent.Parent.Parent:WaitForChild("UI"):WaitForChild("UIKit"))

local Kit = require(script.Parent:WaitForChild("Kit"))
local makeLabel = Kit.makeLabel
local makeButton = Kit.makeButton
local fill = Kit.fill
local GLASS_DARK = Kit.GLASS_DARK
local SOFT = Kit.SOFT
local GOLD = Kit.GOLD
local CYAN = Kit.CYAN

local ClearView = {}

function ClearView.build(V: any)
	V.clearView = function()
		V.modalTitle(V.def.Clear.Title, GOLD)
		V.modalText(V.def.Clear.Line, 34, 14, Palette.Gold)
		-- The server pays the reward: 150 plus 25 only when every Bearer still stands.
		local full = TrialLogic.clearReward(V.snapshot.trialId, true)
		local gain = full
		if typeof(V.snapshot.reward) == "number" then
			gain = V.snapshot.reward
		end
		-- Round 45 PC proof: a late join clears with reward 0. Treat a server
		-- reward of 0 as real so the card never promises the full purse.
		-- Round 52: when Toll paid the span fare, the fare line shows the gain and
		-- the 20 Mark fare. A late join earns 0 and pays no toll.
		local toll = if typeof(V.snapshot.toll) == "number" then V.snapshot.toll else 0
		local gainText
		if gain <= 0 then
			gainText = V.Hud.ClearGainLate
		elseif toll > 0 and V.Hud.ClearGainToll ~= nil then
			gainText = fill(V.Hud.ClearGainToll, { gain = gain, toll = toll })
		else
			local gainTemplate = if gain < full and V.Hud.ClearGainSolo ~= nil
				then V.Hud.ClearGainSolo
				else V.Hud.ClearGain
			gainText = fill(gainTemplate, { gain = gain })
		end
		-- Round 20: one compact summary. The gain sits on the left and the best
		-- time on the right of the same row, so the Patron list keeps the room.
		local gainLabel = V.modalText(gainText, 46, 14, GOLD)
		gainLabel.TextWrapped = false
		local best = V.snapshot.bestTime
		if typeof(best) == "number" and best > 0 then
			local bestLabel = V.modalText(fill(V.Hud.BestTime, { time = TrialLogic.formatClock(best) }), 46, 14, CYAN)
			bestLabel.AnchorPoint = Vector2.new(1, 0)
			bestLabel.Position = UDim2.new(1, -12, 0, 46)
			bestLabel.Size = UDim2.fromOffset(150, 14)
			bestLabel.TextXAlignment = Enum.TextXAlignment.Right
			bestLabel.TextWrapped = false
		end
		if V.snapshot.patronDone then
			if V.snapshot.patronChosen == "none" then
				V.declineView()
			elseif V.snapshot.patronChosen == "" then
				-- Round 53: a Bearer who joined late earns no purse, so the card
				-- offers no Patron Call and says why. The server blocks it too.
				V.modalText(V.def.PatronCall.LateLine, 80, 26, SOFT)
			else
				local name = V.patronName(V.snapshot.patronChosen)
				V.modalText(fill(V.def.PatronCall.AcceptCard, { name = name }), 80, 26, SOFT)
				V.modalText(TrialLogic.patronWatchLine(name, V.def.PatronCall.WatchLine), 108, 28, GOLD, 12)
			end
		else
			local win = V.modalRect or { x = 0, y = 0, w = 320, h = 320 }
			local headingText = fill(V.Hud.PatronHeading, { sub = V.def.PatronCall.Sub })
			local heading = makeLabel(V.modalContent, "PatronCall", headingText, Theme.Font.Holo, 10, CYAN)
			-- Fit the long heading on a narrow portrait card.
			heading.TextSize = math.clamp(math.floor((win.w - 24) / math.max(1, #headingText * 0.72)), 7, 10)
			heading.Position = UDim2.fromOffset(12, 64)
			heading.Size = UDim2.new(1, -24, 0, 14)
			heading.ZIndex = 8

			-- Round 20: the three Patrons and the decline row are laid out to fit
			-- the card. A wide card uses a two column grid, a narrow card one
			-- column, and every cell holds its own 44 px button, so no choice is
			-- ever below a fold and no scroll is needed.
			local list = TrialLayout.clearList(win, #V.def.Patrons + 1)
			local listX = list.card.x - win.x
			local listY = list.card.y - win.y
			local patrons = Instance.new("Frame")
			patrons.Name = "Patrons"
			patrons.BackgroundTransparency = 1
			patrons.BorderSizePixel = 0
			patrons.Position = UDim2.fromOffset(listX, listY)
			patrons.Size = UDim2.fromOffset(list.card.w, list.card.h)
			patrons.ZIndex = 8
			patrons.Parent = V.modalContent

			local buttonW = TrialLayout.PatronButton.width
			local buttonH = TrialLayout.PatronButton.height
			local inset = TrialLayout.PatronButton.inset
			local gap = TrialLayout.PatronButton.gap
			local index = 0
			local function addChoice(
				cardName: string,
				buttonName: string,
				label: string,
				labelColor: Color3,
				termText: string,
				termColor: Color3,
				buttonText: string,
				buttonColor: Color3,
				onPress: () -> ()
			)
				index += 1
				local cell = list.rects[index]
				local cardW = cell.w
				local cardH = cell.h
				local textW = math.max(40, cardW - 6 - gap - buttonW - inset)
				local card = Instance.new("Frame")
				card.Name = cardName
				card.BackgroundColor3 = GLASS_DARK
				card.BackgroundTransparency = 0.25
				card.BorderSizePixel = 0
				card.Position = UDim2.fromOffset(cell.x - list.card.x, cell.y - list.card.y)
				card.Size = UDim2.fromOffset(cardW, cardH)
				card.ZIndex = 8
				UIKit.corner(card, Theme.Radius.Small)
				UIKit.stroke(card, Theme.StrokeWidth, Palette.Cold, 0.75)
				card.Parent = patrons
				local title = makeLabel(card, "Name", label, Theme.Font.Holo, 10, labelColor)
				title.Position = UDim2.fromOffset(6, 2)
				title.Size = UDim2.fromOffset(textW, 13)
				title.TextTruncate = Enum.TextTruncate.AtEnd
				title.ZIndex = 9
				local term = makeLabel(card, "Term", termText, Theme.Font.Mono, 9, termColor)
				term.Position = UDim2.fromOffset(6, 16)
				term.Size = UDim2.fromOffset(textW, math.max(11, cardH - 18))
				term.TextWrapped = true
				term.TextYAlignment = Enum.TextYAlignment.Top
				term.TextTruncate = Enum.TextTruncate.None
				term.ZIndex = 9
				local button = makeButton(card, buttonName, buttonText, buttonColor, onPress, buttonH)
				button.Position = UDim2.fromOffset(cardW - inset - buttonW, math.floor((cardH - buttonH) / 2))
				button.Size = UDim2.fromOffset(buttonW, buttonH)
				button.ZIndex = 9
			end
			for _, patron in V.def.Patrons do
				addChoice(
					"Patron",
					"Accept",
					patron.name,
					GOLD,
					fill(V.Hud.PatronTerms, { term = patron.term, gift = patron.gift, debt = patron.debt }),
					SOFT,
					V.Hud.Accept,
					CYAN,
					function()
						V.onAction("AcceptPatron", patron.id)
					end
				)
			end

			-- Decline: its own real choice.
			local declineValues = {
				name = V.def.PatronCall.DeclineName,
				marks = V.def.DeclineMarks,
				cost = V.def.PatronCall.DeclineCost or V.def.DeclineMarks,
				term = V.def.PatronCall.DeclineTerm,
				short = V.def.PatronCall.DeclineShort,
			}
			addChoice(
				"DeclineCard",
				"Decline",
				fill(V.Hud.DeclineCardName, declineValues),
				Palette.Gold,
				fill(V.Hud.DeclineCardLine, declineValues),
				SOFT,
				V.Hud.Decline,
				GOLD,
				function()
					V.onAction("Decline", nil)
				end
			)
		end

		-- Round 20: the sealed line sits beside the button on a wide card and
		-- above it on a narrow card.
		local wideCard = (V.modalRect and V.modalRect.w or 320) >= 480
		-- Round 28b: the clear card footer is a gold line, like every other card.
		local sealed = V.modalText(V.def.Clear.NextSealed, 0, 14, GOLD, 9)
		sealed.AnchorPoint = Vector2.new(0, 1)
		if wideCard then
			-- Round 24: the line sat at -16 and the STEP THROUGH button drew over
			-- it. It now sits in the gap above the button row.
			sealed.Position = UDim2.new(0, 12, 1, -62)
			sealed.Size = UDim2.new(1, -206, 0, 12)
		else
			sealed.Position = UDim2.new(0, 12, 1, -72)
			sealed.Size = UDim2.new(1, -24, 0, 12)
		end
		sealed.TextWrapped = false
		-- Round 99/100: the clear card holds for 6 s before it can be dismissed.
		-- During the hold one dim row reads the countdown; the buttons light at 6 s.
		local clearShownAt = os.clock()
		local HOLD_SECONDS = 6
		local holdRow = makeButton(V.modalContent, "ClearHold", "READING THE LINE  6", GOLD, function()
			if os.clock() - clearShownAt >= HOLD_SECONDS then
				return
			end
			local left = math.max(1, math.ceil(HOLD_SECONDS - (os.clock() - clearShownAt)))
			V.toastLine = `The line is still reading. {left}.`
			V.toastUntil = os.clock() + 1.8
			V.toast.Text = V.toastLine
			V.toast.Visible = not V.beatOpen
			SoundHooks.play(TrialData.Sounds.Toast, 0.5)
		end, 44)
		holdRow.AnchorPoint = Vector2.new(0.5, 1)
		holdRow.Position = UDim2.new(0.5, 0, 1, -10)
		holdRow.Size = UDim2.new(1, -24, 0, 44)
		holdRow.ZIndex = 9
		holdRow.TextTransparency = 0.25
		holdRow.BackgroundTransparency = 0.55
		local holdStroke = holdRow:FindFirstChildOfClass("UIStroke")
		if holdStroke then
			holdStroke.Transparency = 0.7
		end
		local back = makeButton(V.modalContent, "ReturnToPlatform", V.Hud.Return, CYAN, function()
			if os.clock() - clearShownAt < HOLD_SECONDS then
				return
			end
			V.sceneCut("ReturnToPlatform")
		end, 44)
		back.AnchorPoint = Vector2.new(1, 1)
		back.Position = UDim2.new(1, -12, 1, -10)
		back.Size = UDim2.fromOffset(if V.def.HasNext then 160 else 176, 44)
		back.ZIndex = 9
		back.Visible = false
		local stepRef: TextButton? = nil
		if V.def.HasNext then
			local step = makeButton(V.modalContent, "StepThrough", V.Hud.StepThrough, GOLD, function()
				if os.clock() - clearShownAt < HOLD_SECONDS then
					return
				end
				V.sceneCut("StepThrough")
			end, 44)
			step.AnchorPoint = Vector2.new(0, 1)
			step.Position = UDim2.new(0, 12, 1, -10)
			step.Size = UDim2.fromOffset(88, 44)
			step.ZIndex = 9
			step.Visible = false
			stepRef = step
		end
		task.spawn(function()
			while holdRow.Parent ~= nil and back.Parent ~= nil do
				local left = HOLD_SECONDS - (os.clock() - clearShownAt)
				if left <= 0 then
					break
				end
				holdRow.Text = `READING THE LINE  {math.max(1, math.ceil(left))}`
				task.wait(0.1)
			end
			if holdRow.Parent ~= nil then
				holdRow:Destroy()
			end
			if back.Parent ~= nil then
				back.Visible = true
			end
			if stepRef ~= nil and stepRef.Parent ~= nil then
				stepRef.Visible = true
			end
			SoundHooks.play(TrialData.Sounds.Toast, 0.5)
		end)
	end
end

return ClearView
