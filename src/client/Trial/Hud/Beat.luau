--!strict
--[[
	Beat.luau (client/Trial/Hud)
	Section of TrialHud moved from client/Trial/TrialHud.luau. Same layout and behaviour.
--]]
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Palette = require(Shared:WaitForChild("Palette"))
local Theme = require(Shared:WaitForChild("Theme"))
local TrialData = require(Shared:WaitForChild("TrialData"))
local AudioDirector = require(script.Parent.Parent.Parent:WaitForChild("Audio"):WaitForChild("AudioDirector"))
local UIKit = require(script.Parent.Parent.Parent:WaitForChild("UI"):WaitForChild("UIKit"))

local Kit = require(script.Parent:WaitForChild("Kit"))
local makeLabel = Kit.makeLabel
local makeButton = Kit.makeButton
local fill = Kit.fill
local SOFT = Kit.SOFT
local GOLD = Kit.GOLD

local Beat = {}

function Beat.build(V: any)
	-- ============================================================== round 8: wash and aftermath beat
	-- One full screen frame washes the scene between beats: cutscene -> trial,
	-- fail -> retry, clear -> win, win -> hub. Reduce Motion turns the fades into
	-- instant cuts. The aftermath beat is a short black card with a gold rule,
	-- a title and one line, shown once on the first clear of the trial.
	V.BLACK = Palette.Night
	V.wash = Instance.new("Frame")
	V.wash.Name = "SceneWash"
	V.wash.BackgroundColor3 = V.BLACK
	V.wash.BackgroundTransparency = 1
	V.wash.BorderSizePixel = 0
	V.wash.Size = UDim2.fromScale(1, 1)
	V.wash.Visible = false
	V.wash.ZIndex = 40
	V.wash.Active = false
	V.wash.Parent = V.root
	-- Round 23: the arrival seal. A thin gold rule opens from the centre of the
	-- black and fades as the trial opens out of it, the last beat of the cutscene
	-- handoff. Two GUI frames, no parts or lights.
	V.sealGlow = Instance.new("Frame")
	V.sealGlow.Name = "ArrivalSealGlow"
	V.sealGlow.AnchorPoint = Vector2.new(0.5, 0.5)
	V.sealGlow.Position = UDim2.fromScale(0.5, 0.5)
	V.sealGlow.Size = UDim2.new(0, 0, 0, 14)
	V.sealGlow.BackgroundColor3 = GOLD
	V.sealGlow.BackgroundTransparency = 1
	V.sealGlow.BorderSizePixel = 0
	V.sealGlow.ZIndex = 41
	V.sealGlow.Visible = false
	V.sealGlow.Parent = V.root
	V.sealFade = Instance.new("UIGradient")
	V.sealFade.Rotation = 0
	V.sealFade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	V.sealFade.Parent = V.sealGlow
	V.sealLine = Instance.new("Frame")
	V.sealLine.Name = "ArrivalSeal"
	V.sealLine.AnchorPoint = Vector2.new(0.5, 0.5)
	V.sealLine.Position = UDim2.fromScale(0.5, 0.5)
	V.sealLine.Size = UDim2.new(0, 0, 0, Theme.StrokeWidth)
	V.sealLine.BackgroundColor3 = GOLD
	V.sealLine.BackgroundTransparency = 1
	V.sealLine.BorderSizePixel = 0
	V.sealLine.ZIndex = 42
	V.sealLine.Visible = false
	V.sealLine.Parent = V.root
	V.washSeq = 0
	V.arrivalOn = false
	V.fadeFrom = function(color: Color3, from: number, dur: number)
		V.washSeq += 1
		V.arrivalOn = false
		if from <= 0 then
			V.wash.Visible = false
			V.wash.BackgroundTransparency = 1
			return
		end
		V.wash.BackgroundColor3 = color
		V.wash.BackgroundTransparency = 1 - from
		V.wash.Visible = true
		UIKit.tween(V.wash, dur, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad)
	end

	-- Round 16: the arrival fade starts on a fixed signal (the trial HUD is shown
	-- and no cutscene overlay is on screen) and runs for a fixed 0.55 s. It logs
	-- its start and end clock so a capture can target the same frame.
	V.ARRIVE_DUR = 0.55
	V.fadeId = 0
	V.arrivalTween = nil
	V.arriveFade = function()
		V.fadeId += 1
		local myId = V.fadeId
		local function begin()
			if myId ~= V.fadeId or not V.gui.Enabled then
				return
			end
			local old = V.arrivalTween
			if old ~= nil then
				pcall(function()
					old:Cancel()
				end)
			end
			V.wash.BackgroundColor3 = V.BLACK
			V.wash.BackgroundTransparency = 0
			V.wash.Visible = true
			V.arrivalOn = true
			local dur = if UIKit.motionEnabled() then V.ARRIVE_DUR else 0
			local started = os.clock()
			-- Round 23: the seal beat. The gold rule opens from the centre in the
			-- black, then fades out with the wash.
			V.sealLine.Visible = true
			V.sealGlow.Visible = true
			V.sealLine.Size = UDim2.new(0, 0, 0, Theme.StrokeWidth)
			V.sealGlow.Size = UDim2.new(0, 0, 0, 14)
			V.sealLine.BackgroundTransparency = 0
			V.sealGlow.BackgroundTransparency = 0.8
			if dur > 0 then
				UIKit.tween(
					V.sealLine,
					0.26,
					{ Size = UDim2.new(0.34, 0, 0, Theme.StrokeWidth), BackgroundTransparency = 0.05 },
					Enum.EasingStyle.Quint
				)
				UIKit.tween(
					V.sealGlow,
					0.26,
					{ Size = UDim2.new(0.3, 0, 0, 14), BackgroundTransparency = 0.7 },
					Enum.EasingStyle.Quint
				)
				task.delay(0.3, function()
					if myId == V.fadeId then
						UIKit.tween(V.sealLine, 0.26, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad)
						UIKit.tween(V.sealGlow, 0.26, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad)
					end
				end)
				task.delay(0.58, function()
					if myId == V.fadeId then
						V.sealLine.Visible = false
						V.sealGlow.Visible = false
					end
				end)
			else
				V.sealLine.Visible = false
				V.sealGlow.Visible = false
			end
			warn(string.format("[ARR16] start=%.3f dur=%.2f", started, dur))
			local tween = UIKit.tween(V.wash, dur, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad)
			V.arrivalTween = tween
			tween.Completed:Connect(function(state)
				if myId == V.fadeId then
					V.arrivalOn = false
					if state == Enum.PlaybackState.Completed then
						warn(string.format("[ARR16] end=%.3f elapsed=%.3f", os.clock(), os.clock() - started))
					end
				end
			end)
		end
		local pgui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
		local cut = if pgui ~= nil then pgui:FindFirstChild("CutsceneGui") else nil
		if cut ~= nil then
			local conn: RBXScriptConnection? = nil
			conn = cut.AncestryChanged:Connect(function()
				if cut.Parent == nil then
					if conn ~= nil then
						(conn :: RBXScriptConnection):Disconnect()
					end
					begin()
				end
			end)
			task.delay(6, function()
				if conn ~= nil and conn.Connected then
					conn:Disconnect()
					begin()
				end
			end)
		else
			begin()
		end
	end
	V.beat = Instance.new("Frame")
	V.beat.Name = "AftermathBeat"
	V.beat.BackgroundColor3 = V.BLACK
	V.beat.BackgroundTransparency = 1
	V.beat.BorderSizePixel = 0
	V.beat.Size = UDim2.fromScale(1, 1)
	V.beat.Visible = false
	V.beat.Active = true
	V.beat.ZIndex = 41
	V.beat.Parent = V.root
	V.beatRule = Instance.new("Frame")
	V.beatRule.Name = "Rule"
	V.beatRule.BackgroundColor3 = GOLD
	V.beatRule.BackgroundTransparency = 1
	V.beatRule.BorderSizePixel = 0
	V.beatRule.AnchorPoint = Vector2.new(0.5, 0.5)
	V.beatRule.Position = UDim2.fromScale(0.5, 0.5)
	V.beatRule.Size = UDim2.new(0.56, 0, 0, 1)
	V.beatRule.ZIndex = 42
	V.beatRule.Parent = V.beat
	V.beatTitle = makeLabel(V.beat, "Title", "", Theme.Font.Holo, 15, GOLD)
	V.beatTitle.AnchorPoint = Vector2.new(0.5, 1)
	V.beatTitle.Position = UDim2.new(0.5, 0, 0.5, -9)
	V.beatTitle.Size = UDim2.new(0.9, 0, 0, 22)
	V.beatTitle.TextXAlignment = Enum.TextXAlignment.Center
	V.beatTitle.TextTransparency = 1
	V.beatTitle.ZIndex = 43
	V.beatLine = makeLabel(V.beat, "Line", "", Theme.Font.Mono, 11, Palette.Gold)
	V.beatLine.AnchorPoint = Vector2.new(0.5, 0)
	V.beatLine.Position = UDim2.new(0.5, 0, 0.5, 9)
	V.beatLine.Size = UDim2.new(0.82, 0, 0, 32)
	V.beatLine.TextWrapped = true
	V.beatLine.TextXAlignment = Enum.TextXAlignment.Center
	V.beatLine.TextTransparency = 1
	V.beatLine.ZIndex = 43
	V.beatSkip = makeLabel(V.beat, "Skip", "", Theme.Font.Mono, 9, SOFT)
	V.beatSkip.AnchorPoint = Vector2.new(0.5, 1)
	V.beatSkip.Position = UDim2.new(0.5, 0, 1, -10)
	V.beatSkip.Size = UDim2.new(0.6, 0, 0, 12)
	V.beatSkip.TextXAlignment = Enum.TextXAlignment.Center
	V.beatSkip.TextTransparency = 1
	V.beatSkip.ZIndex = 43
	-- Round 18: the second clean clear of Trial One adds a Patron offer to the
	-- same card: the Patron name, one line of voice, a short note on what each
	-- choice pays, and one ACCEPT or DECLINE choice. It stays until chosen.
	V.beatName = makeLabel(V.beat, "PatronName", "", Theme.Font.Holo, 10, GOLD)
	V.beatName.AnchorPoint = Vector2.new(0.5, 0)
	V.beatName.Position = UDim2.new(0.5, 0, 0.5, 42)
	V.beatName.Size = UDim2.new(0.9, 0, 0, 14)
	V.beatName.TextXAlignment = Enum.TextXAlignment.Center
	V.beatName.TextTransparency = 1
	V.beatName.ZIndex = 43
	V.beatName.Visible = false
	V.beatNote = makeLabel(V.beat, "Note", "", Theme.Font.Mono, 9, SOFT)
	V.beatNote.AnchorPoint = Vector2.new(0.5, 0)
	V.beatNote.Position = UDim2.new(0.5, 0, 0.5, 58)
	V.beatNote.Size = UDim2.new(0.9, 0, 0, 26)
	V.beatNote.TextXAlignment = Enum.TextXAlignment.Center
	V.beatNote.TextTransparency = 1
	V.beatNote.ZIndex = 43
	V.beatNote.Visible = false
	V.beatChoices = Instance.new("Frame")
	V.beatChoices.Name = "Choices"
	V.beatChoices.BackgroundTransparency = 1
	V.beatChoices.BorderSizePixel = 0
	V.beatChoices.AnchorPoint = Vector2.new(0.5, 0)
	V.beatChoices.Position = UDim2.new(0.5, 0, 0.5, 92)
	V.beatChoices.Size = UDim2.new(0, 396, 0, 44)
	V.beatChoices.ZIndex = 43
	V.beatChoices.Visible = false
	V.beatChoices.Parent = V.beat
	-- Round 20: the two choice buttons are 44 px tall and shrink together on a
	-- narrow screen, so neither ever runs off the edge.
	V.beatAccept = makeButton(V.beatChoices, "Accept", "", GOLD, function()
		V.onAction("AftermathAccept", nil)
	end, 44)
	V.beatAccept.AnchorPoint = Vector2.new(0, 0)
	V.beatAccept.Position = UDim2.fromOffset(0, 0)
	V.beatAccept.Size = UDim2.fromOffset(192, 44)
	V.beatAccept.ZIndex = 44
	V.beatDecline = makeButton(V.beatChoices, "Decline", "", SOFT, function()
		V.onAction("AftermathDecline", nil)
	end, 44)
	V.beatDecline.AnchorPoint = Vector2.new(1, 0)
	V.beatDecline.Position = UDim2.new(1, 0, 0, 0)
	V.beatDecline.Size = UDim2.fromOffset(192, 44)
	V.beatDecline.ZIndex = 44
	V.beatSeq = 0
	V.beatOpen = false
	V.beatSeen = false
	V.beatPatronShown = false
	V.beatPatronDone = false
	V.beatFavorShown = false
	V.beatOutcomeShown = false
	V.beatKind = ""
	V.shortGift = function(gift: string): string
		local cut = string.find(gift, ":", 1, true)
		return if cut then string.sub(gift, 1, cut - 1) else gift
	end
	V.closeBeat = function()
		if not V.beatOpen then
			return
		end
		V.beatOpen = false
		V.beatKind = ""
		V.beatSeq += 1
		local seq = V.beatSeq
		UIKit.tween(V.beat, 0.25, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad)
		UIKit.tween(V.beatTitle, 0.2, { TextTransparency = 1 }, Enum.EasingStyle.Quad)
		UIKit.tween(V.beatLine, 0.2, { TextTransparency = 1 }, Enum.EasingStyle.Quad)
		UIKit.tween(V.beatRule, 0.2, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad)
		UIKit.tween(V.beatSkip, 0.2, { TextTransparency = 1 }, Enum.EasingStyle.Quad)
		UIKit.tween(V.beatName, 0.2, { TextTransparency = 1 }, Enum.EasingStyle.Quad)
		UIKit.tween(V.beatNote, 0.2, { TextTransparency = 1 }, Enum.EasingStyle.Quad)
		task.delay(0.3, function()
			if seq == V.beatSeq and not V.beatOpen then
				V.beat.Visible = false
				V.beatChoices.Visible = false
				V.beatName.Visible = false
				V.beatNote.Visible = false
			end
		end)
		V.refresh()
	end
	V.openBeat = function(gain: number)
		local patron = if V.def.Patrons and V.def.Patrons[1] then V.def.Patrons[1] else nil
		local name = if patron then patron.name else ""
		local gift = if patron then V.shortGift(patron.gift) else ""
		V.beatKind = "notice"
		V.beatTitle.Text = V.def.Clear.AftermathTitle or ""
		V.beatLine.Text = fill(V.def.Clear.AftermathLine or "", { gain = gain, gift = gift, name = name })
		V.beatSkip.Text = V.def.Clear.AftermathSkip or ""
		-- Round 25: the notice card gets a gold line under its one line, like the
		-- fail card. It says where the clear landed: the ledger and the board.
		local notice = V.def.Clear.AftermathNotice or ""
		V.beatNote.Text = notice
		V.beatNote.TextColor3 = GOLD
		V.beatNote.TextSize = 11
		V.beatNote.Position = UDim2.new(0.5, 0, 0.5, 46)
		V.beatNote.TextTransparency = 1
		V.beatNote.Visible = notice ~= ""
		V.beatName.Visible = false
		V.beatChoices.Visible = false
		V.beatOpen = true
		V.beatSeq += 1
		local seq = V.beatSeq
		V.beat.Visible = true
		V.beat.BackgroundTransparency = 1
		-- Round 9 feel pass: one soft hit when the card appears, and a small
		-- footstep of motion: the rule opens from the centre while the text
		-- slides up 6 px into place.
		AudioDirector.play(TrialData.Sounds.Message, { Volume = 0.75 })
		V.beatRule.Size = UDim2.new(0.2, 0, 0, 1)
		V.beatTitle.Position = UDim2.new(0.5, 0, 0.5, -3)
		V.beatLine.Position = UDim2.new(0.5, 0, 0.5, 15)
		V.beatSkip.Position = UDim2.new(0.5, 0, 1, -4)
		UIKit.tween(V.beat, 0.22, { BackgroundTransparency = 0 }, Enum.EasingStyle.Quad)
		UIKit.tween(V.beatRule, 0.34, { Size = UDim2.new(0.56, 0, 0, 1) }, Enum.EasingStyle.Quad)
		UIKit.tween(V.beatTitle, 0.34, { Position = UDim2.new(0.5, 0, 0.5, -9) }, Enum.EasingStyle.Quad)
		UIKit.tween(V.beatLine, 0.34, { Position = UDim2.new(0.5, 0, 0.5, 9) }, Enum.EasingStyle.Quad)
		UIKit.tween(V.beatSkip, 0.34, { Position = UDim2.new(0.5, 0, 1, -10) }, Enum.EasingStyle.Quad)
		UIKit.tween(V.beatTitle, 0.32, { TextTransparency = 0 }, Enum.EasingStyle.Quad)
		UIKit.tween(V.beatRule, 0.32, { BackgroundTransparency = 0.15 }, Enum.EasingStyle.Quad)
		UIKit.tween(V.beatLine, 0.4, { TextTransparency = 0 }, Enum.EasingStyle.Quad)
		if notice ~= "" then
			UIKit.tween(V.beatNote, 0.45, { TextTransparency = 0.1 }, Enum.EasingStyle.Quad)
		end
		UIKit.tween(V.beatSkip, 0.4, { TextTransparency = 0.25 }, Enum.EasingStyle.Quad)
		task.delay(5.0, function()
			if seq == V.beatSeq then
				V.closeBeat()
			end
		end)
	end
	-- Round 18: the Patron offer stands until the player picks ACCEPT or DECLINE.
	V.openPatronBeat = function()
		V.beatKind = "patron"
		V.beatPatronDone = false
		V.beatTitle.Text = V.def.Clear.AftermathPatronTitle or ""
		V.beatLine.Text = V.def.Clear.AftermathPatronLine or ""
		V.beatName.Text = V.def.Clear.AftermathPatronName or ""
		V.beatNote.Text = V.def.Clear.AftermathNote or ""
		V.beatNote.TextColor3 = SOFT
		V.beatNote.TextSize = 9
		V.beatNote.Position = UDim2.new(0.5, 0, 0.5, 58)
		V.beatAccept.Text = V.def.Clear.AftermathAccept or ""
		V.beatDecline.Text = V.def.Clear.AftermathDecline or ""
		V.beatSkip.Text = ""
		V.beatOpen = true
		V.beatSeq += 1
		local seq = V.beatSeq
		V.beat.Visible = true
		V.beat.BackgroundTransparency = 1
		V.beatName.Visible = true
		V.beatNote.Visible = true
		V.beatChoices.Visible = true
		V.beatName.TextTransparency = 1
		V.beatNote.TextTransparency = 1
		V.beatChoices.BackgroundTransparency = 1
		AudioDirector.play(TrialData.Sounds.Message, { Volume = 0.75 })
		V.beatRule.Size = UDim2.new(0.2, 0, 0, 1)
		V.beatTitle.Position = UDim2.new(0.5, 0, 0.5, -3)
		V.beatLine.Position = UDim2.new(0.5, 0, 0.5, 15)
		UIKit.tween(V.beat, 0.22, { BackgroundTransparency = 0 }, Enum.EasingStyle.Quad)
		UIKit.tween(V.beatRule, 0.34, { Size = UDim2.new(0.56, 0, 0, 1) }, Enum.EasingStyle.Quad)
		UIKit.tween(V.beatTitle, 0.34, { Position = UDim2.new(0.5, 0, 0.5, -9) }, Enum.EasingStyle.Quad)
		UIKit.tween(V.beatLine, 0.34, { Position = UDim2.new(0.5, 0, 0.5, 9) }, Enum.EasingStyle.Quad)
		UIKit.tween(V.beatTitle, 0.32, { TextTransparency = 0 }, Enum.EasingStyle.Quad)
		UIKit.tween(V.beatRule, 0.32, { BackgroundTransparency = 0.15 }, Enum.EasingStyle.Quad)
		UIKit.tween(V.beatLine, 0.4, { TextTransparency = 0 }, Enum.EasingStyle.Quad)
		UIKit.tween(V.beatName, 0.4, { TextTransparency = 0 }, Enum.EasingStyle.Quad)
		UIKit.tween(V.beatNote, 0.45, { TextTransparency = 0.15 }, Enum.EasingStyle.Quad)
		task.delay(0.5, function()
			if seq == V.beatSeq and V.beatOpen and V.beatKind == "patron" then
				V.beatRule.Size = UDim2.new(0.56, 0, 0, 1)
			end
		end)
	end
	-- After the choice the card prints one result line, then folds on its own.
	V.closePatronBeat = function(choice: string, gain: number)
		if V.beatKind ~= "patron" then
			return
		end
		V.beatKind = "patronDone"
		V.beatSeq += 1
		local seq = V.beatSeq
		local template = if choice == "accept"
			then V.def.Clear.AftermathAcceptLine
			else V.def.Clear.AftermathDeclineLine
		V.beatLine.Text = fill(template or "", { gain = gain })
		V.beatChoices.Visible = false
		V.beatName.Visible = false
		V.beatNote.Visible = false
		V.beatSkip.Visible = false
		task.delay(3.2, function()
			if seq == V.beatSeq then
				V.beatSkip.Visible = true
				V.closeBeat()
			end
		end)
	end
	-- Round 19: one short card, no choice, for the third clear favor, the Trial
	-- Two Patron outcome and the kiosk Brass Flare. Same beat card, folds on its
	-- own or on a click. kind sets which beat owns it.
	-- Round 27: gold note makes the note the card's gold line, like the notice
	-- card, for the fifth clear close card.
	V.showBeatCard = function(
		kind: string,
		title: string,
		name: string,
		line: string,
		note: string,
		skip: string,
		hold: number,
		gold: boolean?
	)
		V.beatKind = kind
		V.beatTitle.Text = title
		V.beatName.Text = name
		V.beatName.Visible = name ~= ""
		V.beatLine.Text = line
		V.beatNote.Text = note
		if gold == true then
			V.beatNote.TextColor3 = GOLD
			V.beatNote.TextSize = 11
		else
			V.beatNote.TextColor3 = SOFT
			V.beatNote.TextSize = 9
		end
		V.beatNote.Position = UDim2.new(0.5, 0, 0.5, 58)
		V.beatNote.Visible = note ~= ""
		V.beatSkip.Text = skip
		V.beatSkip.Visible = true
		V.beatChoices.Visible = false
		V.beatOpen = true
		V.beatSeq += 1
		local seq = V.beatSeq
		V.beat.Visible = true
		V.beat.BackgroundTransparency = 1
		V.beatName.TextTransparency = 1
		V.beatNote.TextTransparency = 1
		V.beatSkip.TextTransparency = 1
		AudioDirector.play(TrialData.Sounds.Message, { Volume = 0.75 })
		V.beatRule.Size = UDim2.new(0.2, 0, 0, 1)
		V.beatTitle.Position = UDim2.new(0.5, 0, 0.5, -3)
		V.beatLine.Position = UDim2.new(0.5, 0, 0.5, 15)
		V.beatSkip.Position = UDim2.new(0.5, 0, 1, -4)
		UIKit.tween(V.beat, 0.22, { BackgroundTransparency = 0 }, Enum.EasingStyle.Quad)
		UIKit.tween(V.beatRule, 0.34, { Size = UDim2.new(0.56, 0, 0, 1) }, Enum.EasingStyle.Quad)
		UIKit.tween(V.beatTitle, 0.34, { Position = UDim2.new(0.5, 0, 0.5, -9) }, Enum.EasingStyle.Quad)
		UIKit.tween(V.beatLine, 0.34, { Position = UDim2.new(0.5, 0, 0.5, 9) }, Enum.EasingStyle.Quad)
		UIKit.tween(V.beatSkip, 0.34, { Position = UDim2.new(0.5, 0, 1, -10) }, Enum.EasingStyle.Quad)
		UIKit.tween(V.beatTitle, 0.32, { TextTransparency = 0 }, Enum.EasingStyle.Quad)
		UIKit.tween(V.beatRule, 0.32, { BackgroundTransparency = 0.15 }, Enum.EasingStyle.Quad)
		UIKit.tween(V.beatLine, 0.4, { TextTransparency = 0 }, Enum.EasingStyle.Quad)
		if name ~= "" then
			UIKit.tween(V.beatName, 0.4, { TextTransparency = 0 }, Enum.EasingStyle.Quad)
		end
		if note ~= "" then
			UIKit.tween(V.beatNote, 0.45, { TextTransparency = 0.15 }, Enum.EasingStyle.Quad)
		end
		UIKit.tween(V.beatSkip, 0.4, { TextTransparency = 0.25 }, Enum.EasingStyle.Quad)
		task.delay(hold, function()
			if seq == V.beatSeq then
				V.closeBeat()
			end
		end)
	end
	V.beatPatronName = function(id: string): string
		for _, patron in V.def.Patrons or {} do
			if patron.id == id then
				return patron.name
			end
		end
		return V.def.PatronCall.DeclineName or ""
	end
	V.openFavorBeat = function(gain: number)
		local clear = V.def.Clear
		V.showBeatCard(
			"favor",
			clear.AftermathFavorTitle or "",
			clear.AftermathFavorName or "",
			clear.AftermathFavorLine or "",
			fill(clear.AftermathFavorNote or "", { gain = gain }),
			clear.AftermathSkip or "",
			5.0
		)
	end
	-- Round 20: one card for each clear 4 shape. carry is the Lamplighter's
	-- answer with the mark held, ledger is the Tallyman closing with no mark.
	V.openStageBeat = function(stage: string, gain: number, plain: boolean?)
		if stage == "favor" then
			V.openFavorBeat(gain)
			return
		end
		local clear = V.def.Clear
		-- Round 27: the fifth clear closes the count. One card, no choice, flat
		-- Marks. The voice line reads the carried fall count and the note is the
		-- gold line.
		if stage == "close" then
			local template = if plain == true then clear.AftermathCloseLinePlain else clear.AftermathCloseLine
			if clear.AftermathCloseTitle == nil then
				return
			end
			V.showBeatCard(
				"favor",
				clear.AftermathCloseTitle or "",
				clear.AftermathCloseName or "",
				fill(template or "", { gain = gain }),
				fill(clear.AftermathCloseNote or "", { gain = gain }),
				clear.AftermathSkip or "",
				5.0,
				true
			)
			return
		end
		local title = if stage == "carry" then clear.AftermathCarryTitle else clear.AftermathLedgerTitle
		if title == nil then
			return
		end
		local name = if stage == "carry" then clear.AftermathCarryName else clear.AftermathLedgerName
		local line = if stage == "carry" then clear.AftermathCarryLine else clear.AftermathLedgerLine
		local note = if stage == "carry" then clear.AftermathCarryNote else clear.AftermathLedgerNote
		V.showBeatCard(
			"favor",
			title,
			name or "",
			line or "",
			fill(note or "", { gain = gain }),
			clear.AftermathSkip or "",
			5.0
		)
	end
	V.openOutcomeBeat = function(choice: string)
		if V.def.PatronCall == nil or V.def.PatronCall.AcceptBeatTitle == nil then
			return
		end
		local call = V.def.PatronCall
		local declined = choice == "none"
		local name = if declined then "" else V.beatPatronName(choice)
		V.showBeatCard(
			"outcome",
			if declined then call.DeclineBeatTitle or "" else call.AcceptBeatTitle or "",
			name,
			if declined then call.DeclineBeatLine or "" else fill(call.AcceptBeatLine or "", { name = name }),
			if declined then call.DeclineBeatNote or "" else fill(call.AcceptBeatNote or "", { name = name }),
			V.def.Clear.AftermathSkip or "",
			5.0
		)
	end
	-- Round 28: the kiosk card gets the Keeper's voice line and a gold note, in
	-- place of the purchase toast that only repeated the line.
	V.openBrassBeat = function()
		local moment = V.def.KioskMoment
		if moment == nil then
			return
		end
		V.showBeatCard(
			"kiosk",
			moment.FlareTitle or "",
			"",
			moment.FlareLine or "",
			moment.FlareNote or "",
			V.def.Clear.AftermathSkip or "",
			3.6,
			moment.FlareNote ~= nil
		)
	end
	-- Any click, tap or key skips the notice beat: live only while a notice shows.
	-- The Patron offer is a real choice and ignores the skip. The short cards from
	-- round 19 skip the same way.
	UserInputService.InputBegan:Connect(function(input: InputObject)
		if not V.beatOpen then
			return
		end
		if V.beatKind ~= "notice" and V.beatKind ~= "favor" and V.beatKind ~= "outcome" and V.beatKind ~= "kiosk" then
			return
		end
		local kind = input.UserInputType
		if
			kind == Enum.UserInputType.MouseButton1
			or kind == Enum.UserInputType.Touch
			or kind == Enum.UserInputType.Keyboard
		then
			V.closeBeat()
		end
	end)
	V.sceneCut = function(action: string)
		if not UIKit.motionEnabled() then
			V.onAction(action, nil)
			return
		end
		V.washSeq += 1
		local seq = V.washSeq
		V.wash.BackgroundColor3 = V.BLACK
		V.wash.Visible = true
		V.wash.BackgroundTransparency = 1
		UIKit.tween(V.wash, 0.14, { BackgroundTransparency = 0 }, Enum.EasingStyle.Quad)
		task.delay(0.16, function()
			if seq ~= V.washSeq then
				return
			end
			V.onAction(action, nil)
		end)
	end

	-- Touch controls are built only when touch-only input is active. Desktop keeps
end

return Beat
