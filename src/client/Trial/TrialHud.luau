--!strict
--[[
	TrialHud.luau (client)
	Draws Trial One: the cold blue glass top bar, the scenario window with its
	gold rule in the same bracket-box style as the loading screen, the toast line,
	the touch controls (BATON, FLARE, BANDAGE, KIOSK, READ WINDOW) and the
	result and Patron Call card.

	Reads nothing but the snapshot the server sends. Every button only asks:
	TrialController sends the action to the server, the server decides.
--]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Ease = require(Shared:WaitForChild("Ease"))
local Net = require(Shared:WaitForChild("Net"))
local Palette = require(Shared:WaitForChild("Palette"))
local Theme = require(Shared:WaitForChild("Theme"))
local TrialData = require(Shared:WaitForChild("TrialData"))
local TrialLayout = require(Shared:WaitForChild("TrialLayout"))
local TrialLogic = require(Shared:WaitForChild("TrialLogic"))
local TextData = require(Shared:WaitForChild("TextData"))
-- Round 21: the trial definition and the HUD text live in the HUD instance
-- (see TrialHud.new). They were module level, so a new HUD built for a Trial
-- One replay after a Trial Two card kept the Trial Two texts and beats.

local SoundHooks = require(script.Parent.Parent:WaitForChild("Audio"):WaitForChild("SoundHooks"))
local AudioDirector = require(script.Parent.Parent:WaitForChild("Audio"):WaitForChild("AudioDirector"))
local UIKit = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UIKit"))

export type Rect = TrialLayout.Rect

type Button = {
	button: TextButton,
	label: TextLabel?,
}

export type View = {
	show: (self: View) -> (),
	hide: (self: View) -> (),
	apply: (self: View, snapshot: Net.TrialSnapshot) -> (),
	say: (self: View, line: string) -> (),
	togglePanel: (self: View) -> (),
	toggleKiosk: (self: View) -> (),
	toggleInventory: (self: View) -> (),
	destroy: (self: View) -> (),
}

export type TouchCallbacks = {
	move: (Vector2) -> (),
	look: (Vector2) -> (),
	-- Round 48: phone dodge button.
	dodge: (() -> ())?,
}

local TrialHud = {}

local GLASS = Color3.fromRGB(10, 22, 36)
local GLASS_DARK = Color3.fromRGB(7, 14, 24)
local STROKE = Color3.fromRGB(79, 195, 247)
local SOFT = Color3.fromRGB(150, 180, 200)
local GOLD = Palette.StarGold
local CYAN = Palette.CyanHolo
local ERROR_RED = Color3.fromRGB(255, 120, 110)
-- Extra pixels around the thumb ring that still count as a thumbstick press.
local MOVE_PAD_SLOP = 28

local function setRect(guiObject: GuiObject, r: Rect)
	guiObject.Position = UDim2.fromOffset(r.x, r.y)
	guiObject.Size = UDim2.fromOffset(r.w, r.h)
end

local function glassFrame(parent: Instance, name: string, strokeColor: Color3?): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundColor3 = GLASS
	frame.BackgroundTransparency = 0.16
	frame.BorderSizePixel = 0
	frame.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 4)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Color = strokeColor or STROKE
	stroke.Transparency = 0.5
	stroke.Thickness = 1
	stroke.Parent = frame
	return frame
end

local function makeLabel(
	parent: Instance,
	name: string,
	text: string,
	font: Font,
	size: number,
	color: Color3
): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Text = text
	label.FontFace = font
	label.TextSize = size
	label.TextColor3 = color
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.Parent = parent
	return label
end

local function makeButton(
	parent: Instance,
	name: string,
	text: string,
	accent: Color3,
	onClick: () -> (),
	height: number?,
	sound: string?
): TextButton
	local button = Instance.new("TextButton")
	button.Name = name
	button.AutoButtonColor = false
	button.BackgroundColor3 = Color3.fromRGB(12, 28, 46)
	button.BackgroundTransparency = 0.12
	button.BorderSizePixel = 0
	button.Text = text
	button.TextColor3 = accent
	button.FontFace = Theme.Font.Holo
	button.TextSize = 12
	button.TextWrapped = true
	button.TextYAlignment = Enum.TextYAlignment.Center
	button.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 4)
	corner.Parent = button
	local stroke = Instance.new("UIStroke")
	stroke.Color = accent
	stroke.Transparency = 0.45
	stroke.Thickness = 1
	stroke.Parent = button
	if height then
		button.Size = UDim2.new(1, 0, 0, height)
	end
	-- Round 8: every button answers the mouse. Hover brightens the glass and the
	-- stroke; a press dips it for a frame, so the panels read as designed.
	button.MouseEnter:Connect(function()
		if button.BackgroundTransparency < 1 then
			button.BackgroundTransparency = 0.02
			stroke.Transparency = 0.1
		end
	end)
	button.MouseLeave:Connect(function()
		button.BackgroundTransparency = if button:GetAttribute("Dimmed") == true then 0.5 else 0.12
		stroke.Transparency = 0.45
	end)
	button.MouseButton1Down:Connect(function()
		button.BackgroundTransparency = 0.3
	end)
	button.MouseButton1Up:Connect(function()
		button.BackgroundTransparency = if button:GetAttribute("Dimmed") == true then 0.5 else 0.12
	end)
	button.Activated:Connect(function()
		SoundHooks.play(sound or TrialData.Sounds.Click, 0.5)
		onClick()
	end)
	return button
end

-- Four cyan corner brackets: the cold glass bracket box from the loading screen.
local function addBrackets(frame: Frame, size: number?): { Frame }
	local length = 9
	local thickness = 2
	local corners: { Frame } = {}
	local spots = {
		{ Vector2.new(0, 0), Vector2.new(0, 0) },
		{ Vector2.new(1, 0), Vector2.new(1, 0) },
		{ Vector2.new(0, 1), Vector2.new(0, 1) },
		{ Vector2.new(1, 1), Vector2.new(1, 1) },
	}
	for _, spot in spots do
		local anchor = spot[1]
		local pos = spot[2]
		local h = Instance.new("Frame")
		h.Name = "BracketH"
		h.BackgroundColor3 = STROKE
		h.BorderSizePixel = 0
		h.AnchorPoint = anchor
		h.Position = UDim2.new(pos.X, if pos.X == 0 then -1 else 1, pos.Y, if pos.Y == 0 then -1 else 1)
		h.Size = UDim2.fromOffset(length, thickness)
		h.Parent = frame
		table.insert(corners, h)
		local v = Instance.new("Frame")
		v.Name = "BracketV"
		v.BackgroundColor3 = STROKE
		v.BorderSizePixel = 0
		v.AnchorPoint = anchor
		v.Position = UDim2.new(pos.X, if pos.X == 0 then -1 else 1, pos.Y, if pos.Y == 0 then -1 else 1)
		v.Size = UDim2.fromOffset(thickness, length)
		v.Parent = frame
		table.insert(corners, v)
	end
	if size then
		for _, c in corners do
			c.Visible = size > 0
		end
	end
	return corners
end

local function fill(template: string, values: { [string]: string | number }): string
	return (
		string.gsub(template, "{(%w+)}", function(key: string): string
			local value = values[key]
			return if value ~= nil then tostring(value) else "{" .. key .. "}"
		end)
	)
end

local function pageText(d: any, pageIndex: number): string
	local page = d.Window.Pages[pageIndex]
	if page == nil then
		return ""
	end
	local lines: { string } = {}
	for _, row in page.rows do
		table.insert(lines, `{row.label}  {row.value}`)
	end
	return table.concat(lines, "\n")
end

local function pageLabel(d: any, pageIndex: number): string
	local page = d.Window.Pages[pageIndex]
	return if page then page.label else ""
end

-- The longest page of the scenario card, so the card is tall enough for every page.
local function longestPageText(d: any): string
	local longest = ""
	for index = 1, #d.Window.Pages do
		local text = pageText(d, index)
		if #text > #longest then
			longest = text
		end
	end
	return longest
end

function TrialHud.new(onAction: (string, string?) -> (), touchCallbacks: TouchCallbacks?): View
	local localPlayer = Players.LocalPlayer
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	-- Round 21: per instance card state. trialNow is the trial id this HUD is
	-- drawing, so the first snapshot of a replay always applies its own def and
	-- text, and a new trial clears every beat flag from the one before.
	local def: any = TrialData.TrialOne
	local Hud: any = TextData.Trial.Hud
	local trialNow = ""
	local hudStateNow = ""

	local gui = Instance.new("ScreenGui")
	gui.Name = "TrialGui"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.IgnoreGuiInset = false
	-- Hidden until the server starts the trial, so the cutscene and menu stay clean.
	gui.Enabled = false
	gui.Parent = playerGui

	local root = Instance.new("Frame")
	root.Name = "Safe"
	root.BackgroundTransparency = 1
	root.BorderSizePixel = 0
	root.Size = UDim2.fromScale(1, 1)
	root.Parent = gui

	local snapshot: Net.TrialSnapshot = {
		active = false,
		trialId = "trial-one",
		phase = "Idle",
		paused = false,
		canPause = false,
		secondsLeft = TrialData.Clock.Seconds,
		endsAt = 0,
		health = TrialData.Health.Max,
		maxHealth = TrialData.Health.Max,
		wave = 0,
		waveCount = #TrialData.Waves,
		marks = 0,
		flares = 0,
		siltAlive = 0,
		bandage = 0,
		ironBaton = false,
		signalFlare = false,
		foundBandages = 0,
		hasHook = false,
		spots = {},
		reward = 0,
		canBuyBandage = false,
		canBuyBaton = false,
		canBuySignalFlare = false,
		patronChosen = "",
		patronDone = false,
		eventId = 0,
		event = "",
		line = "",
	}
	local lastEventId = 0
	-- Round 13: the scenario card starts folded. Open, it covered the left third
	-- of the frame for the whole first seconds of Trial One. READ WINDOW opens it.
	local panelOpen = false
	local page = 1
	local kioskOpen = false
	-- Round 9: the last row the player pressed stays selected with a gold edge
	-- until another row is pressed or the panel closes.
	local selectedRow: Frame? = nil
	local HOVER_ROW = Color3.fromRGB(22, 44, 78)
	local toastLine = ""
	local toastUntil = 0
	local lastTimerSecond = -1
	local lastMarks = 0
	local modalSignature = ""
	local relayout: () -> ()
	local refresh: () -> ()

	-- ============================================================== round 8: wash and aftermath beat
	-- One full screen frame washes the scene between beats: cutscene -> trial,
	-- fail -> retry, clear -> win, win -> hub. Reduce Motion turns the fades into
	-- instant cuts. The aftermath beat is a short black card with a gold rule,
	-- a title and one line, shown once on the first clear of the trial.
	local BLACK = Color3.fromRGB(0, 0, 0)
	local wash = Instance.new("Frame")
	wash.Name = "SceneWash"
	wash.BackgroundColor3 = BLACK
	wash.BackgroundTransparency = 1
	wash.BorderSizePixel = 0
	wash.Size = UDim2.fromScale(1, 1)
	wash.Visible = false
	wash.ZIndex = 40
	wash.Active = false
	wash.Parent = root
	-- Round 23: the arrival seal. A thin gold rule opens from the centre of the
	-- black and fades as the trial opens out of it, the last beat of the cutscene
	-- handoff. Two GUI frames, no parts or lights.
	local sealGlow = Instance.new("Frame")
	sealGlow.Name = "ArrivalSealGlow"
	sealGlow.AnchorPoint = Vector2.new(0.5, 0.5)
	sealGlow.Position = UDim2.fromScale(0.5, 0.5)
	sealGlow.Size = UDim2.new(0, 0, 0, 14)
	sealGlow.BackgroundColor3 = GOLD
	sealGlow.BackgroundTransparency = 1
	sealGlow.BorderSizePixel = 0
	sealGlow.ZIndex = 41
	sealGlow.Visible = false
	sealGlow.Parent = root
	local sealFade = Instance.new("UIGradient")
	sealFade.Rotation = 0
	sealFade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	sealFade.Parent = sealGlow
	local sealLine = Instance.new("Frame")
	sealLine.Name = "ArrivalSeal"
	sealLine.AnchorPoint = Vector2.new(0.5, 0.5)
	sealLine.Position = UDim2.fromScale(0.5, 0.5)
	sealLine.Size = UDim2.new(0, 0, 0, 2)
	sealLine.BackgroundColor3 = GOLD
	sealLine.BackgroundTransparency = 1
	sealLine.BorderSizePixel = 0
	sealLine.ZIndex = 42
	sealLine.Visible = false
	sealLine.Parent = root
	local washSeq = 0
	local arrivalOn = false
	local function fadeFrom(color: Color3, from: number, dur: number)
		washSeq += 1
		arrivalOn = false
		if from <= 0 then
			wash.Visible = false
			wash.BackgroundTransparency = 1
			return
		end
		wash.BackgroundColor3 = color
		wash.BackgroundTransparency = 1 - from
		wash.Visible = true
		UIKit.tween(wash, dur, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad)
	end

	-- Round 16: the arrival fade starts on a fixed signal (the trial HUD is shown
	-- and no cutscene overlay is on screen) and runs for a fixed 0.55 s. It logs
	-- its start and end clock so a capture can target the same frame.
	local ARRIVE_DUR = 0.55
	local fadeId = 0
	local arrivalTween: Tween? = nil
	local function arriveFade()
		fadeId += 1
		local myId = fadeId
		local function begin()
			if myId ~= fadeId or not gui.Enabled then
				return
			end
			local old = arrivalTween
			if old ~= nil then
				pcall(function()
					old:Cancel()
				end)
			end
			wash.BackgroundColor3 = BLACK
			wash.BackgroundTransparency = 0
			wash.Visible = true
			arrivalOn = true
			local dur = if UIKit.motionEnabled() then ARRIVE_DUR else 0
			local started = os.clock()
			-- Round 23: the seal beat. The gold rule opens from the centre in the
			-- black, then fades out with the wash.
			sealLine.Visible = true
			sealGlow.Visible = true
			sealLine.Size = UDim2.new(0, 0, 0, 2)
			sealGlow.Size = UDim2.new(0, 0, 0, 14)
			sealLine.BackgroundTransparency = 0
			sealGlow.BackgroundTransparency = 0.8
			if dur > 0 then
				UIKit.tween(
					sealLine,
					0.26,
					{ Size = UDim2.new(0.34, 0, 0, 2), BackgroundTransparency = 0.05 },
					Enum.EasingStyle.Quint
				)
				UIKit.tween(
					sealGlow,
					0.26,
					{ Size = UDim2.new(0.3, 0, 0, 14), BackgroundTransparency = 0.7 },
					Enum.EasingStyle.Quint
				)
				task.delay(0.3, function()
					if myId == fadeId then
						UIKit.tween(sealLine, 0.26, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad)
						UIKit.tween(sealGlow, 0.26, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad)
					end
				end)
				task.delay(0.58, function()
					if myId == fadeId then
						sealLine.Visible = false
						sealGlow.Visible = false
					end
				end)
			else
				sealLine.Visible = false
				sealGlow.Visible = false
			end
			warn(string.format("[ARR16] start=%.3f dur=%.2f", started, dur))
			local tween = UIKit.tween(wash, dur, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad)
			arrivalTween = tween
			tween.Completed:Connect(function(state)
				if myId == fadeId then
					arrivalOn = false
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
	local beat = Instance.new("Frame")
	beat.Name = "AftermathBeat"
	beat.BackgroundColor3 = BLACK
	beat.BackgroundTransparency = 1
	beat.BorderSizePixel = 0
	beat.Size = UDim2.fromScale(1, 1)
	beat.Visible = false
	beat.Active = true
	beat.ZIndex = 41
	beat.Parent = root
	local beatRule = Instance.new("Frame")
	beatRule.Name = "Rule"
	beatRule.BackgroundColor3 = GOLD
	beatRule.BackgroundTransparency = 1
	beatRule.BorderSizePixel = 0
	beatRule.AnchorPoint = Vector2.new(0.5, 0.5)
	beatRule.Position = UDim2.fromScale(0.5, 0.5)
	beatRule.Size = UDim2.new(0.56, 0, 0, 1)
	beatRule.ZIndex = 42
	beatRule.Parent = beat
	local beatTitle = makeLabel(beat, "Title", "", Theme.Font.Holo, 15, GOLD)
	beatTitle.AnchorPoint = Vector2.new(0.5, 1)
	beatTitle.Position = UDim2.new(0.5, 0, 0.5, -9)
	beatTitle.Size = UDim2.new(0.9, 0, 0, 22)
	beatTitle.TextXAlignment = Enum.TextXAlignment.Center
	beatTitle.TextTransparency = 1
	beatTitle.ZIndex = 43
	local beatLine = makeLabel(beat, "Line", "", Theme.Font.Mono, 11, Palette.Paper)
	beatLine.AnchorPoint = Vector2.new(0.5, 0)
	beatLine.Position = UDim2.new(0.5, 0, 0.5, 9)
	beatLine.Size = UDim2.new(0.82, 0, 0, 32)
	beatLine.TextWrapped = true
	beatLine.TextXAlignment = Enum.TextXAlignment.Center
	beatLine.TextTransparency = 1
	beatLine.ZIndex = 43
	local beatSkip = makeLabel(beat, "Skip", "", Theme.Font.Mono, 9, SOFT)
	beatSkip.AnchorPoint = Vector2.new(0.5, 1)
	beatSkip.Position = UDim2.new(0.5, 0, 1, -10)
	beatSkip.Size = UDim2.new(0.6, 0, 0, 12)
	beatSkip.TextXAlignment = Enum.TextXAlignment.Center
	beatSkip.TextTransparency = 1
	beatSkip.ZIndex = 43
	-- Round 18: the second clean clear of Trial One adds a Patron offer to the
	-- same card: the Patron name, one line of voice, a short note on what each
	-- choice pays, and one ACCEPT or DECLINE choice. It stays until chosen.
	local beatName = makeLabel(beat, "PatronName", "", Theme.Font.Holo, 10, GOLD)
	beatName.AnchorPoint = Vector2.new(0.5, 0)
	beatName.Position = UDim2.new(0.5, 0, 0.5, 42)
	beatName.Size = UDim2.new(0.9, 0, 0, 14)
	beatName.TextXAlignment = Enum.TextXAlignment.Center
	beatName.TextTransparency = 1
	beatName.ZIndex = 43
	beatName.Visible = false
	local beatNote = makeLabel(beat, "Note", "", Theme.Font.Mono, 9, SOFT)
	beatNote.AnchorPoint = Vector2.new(0.5, 0)
	beatNote.Position = UDim2.new(0.5, 0, 0.5, 58)
	beatNote.Size = UDim2.new(0.9, 0, 0, 26)
	beatNote.TextXAlignment = Enum.TextXAlignment.Center
	beatNote.TextTransparency = 1
	beatNote.ZIndex = 43
	beatNote.Visible = false
	local beatChoices = Instance.new("Frame")
	beatChoices.Name = "Choices"
	beatChoices.BackgroundTransparency = 1
	beatChoices.BorderSizePixel = 0
	beatChoices.AnchorPoint = Vector2.new(0.5, 0)
	beatChoices.Position = UDim2.new(0.5, 0, 0.5, 92)
	beatChoices.Size = UDim2.new(0, 396, 0, 44)
	beatChoices.ZIndex = 43
	beatChoices.Visible = false
	beatChoices.Parent = beat
	-- Round 20: the two choice buttons are 44 px tall and shrink together on a
	-- narrow screen, so neither ever runs off the edge.
	local beatAccept = makeButton(beatChoices, "Accept", "", GOLD, function()
		onAction("AftermathAccept", nil)
	end, 44)
	beatAccept.AnchorPoint = Vector2.new(0, 0)
	beatAccept.Position = UDim2.fromOffset(0, 0)
	beatAccept.Size = UDim2.fromOffset(192, 44)
	beatAccept.ZIndex = 44
	local beatDecline = makeButton(beatChoices, "Decline", "", SOFT, function()
		onAction("AftermathDecline", nil)
	end, 44)
	beatDecline.AnchorPoint = Vector2.new(1, 0)
	beatDecline.Position = UDim2.new(1, 0, 0, 0)
	beatDecline.Size = UDim2.fromOffset(192, 44)
	beatDecline.ZIndex = 44
	local beatSeq = 0
	local beatOpen = false
	local beatSeen = false
	local beatPatronShown = false
	local beatPatronDone = false
	local beatFavorShown = false
	local beatOutcomeShown = false
	local beatKind = ""
	local function shortGift(gift: string): string
		local cut = string.find(gift, ":", 1, true)
		return if cut then string.sub(gift, 1, cut - 1) else gift
	end
	local function closeBeat()
		if not beatOpen then
			return
		end
		beatOpen = false
		beatKind = ""
		beatSeq += 1
		local seq = beatSeq
		UIKit.tween(beat, 0.25, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad)
		UIKit.tween(beatTitle, 0.2, { TextTransparency = 1 }, Enum.EasingStyle.Quad)
		UIKit.tween(beatLine, 0.2, { TextTransparency = 1 }, Enum.EasingStyle.Quad)
		UIKit.tween(beatRule, 0.2, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad)
		UIKit.tween(beatSkip, 0.2, { TextTransparency = 1 }, Enum.EasingStyle.Quad)
		UIKit.tween(beatName, 0.2, { TextTransparency = 1 }, Enum.EasingStyle.Quad)
		UIKit.tween(beatNote, 0.2, { TextTransparency = 1 }, Enum.EasingStyle.Quad)
		task.delay(0.3, function()
			if seq == beatSeq and not beatOpen then
				beat.Visible = false
				beatChoices.Visible = false
				beatName.Visible = false
				beatNote.Visible = false
			end
		end)
		refresh()
	end
	local function openBeat(gain: number)
		local patron = if def.Patrons and def.Patrons[1] then def.Patrons[1] else nil
		local name = if patron then patron.name else ""
		local gift = if patron then shortGift(patron.gift) else ""
		beatKind = "notice"
		beatTitle.Text = def.Clear.AftermathTitle or ""
		beatLine.Text = fill(def.Clear.AftermathLine or "", { gain = gain, gift = gift, name = name })
		beatSkip.Text = def.Clear.AftermathSkip or ""
		-- Round 25: the notice card gets a gold line under its one line, like the
		-- fail card. It says where the clear landed: the ledger and the board.
		local notice = def.Clear.AftermathNotice or ""
		beatNote.Text = notice
		beatNote.TextColor3 = GOLD
		beatNote.TextSize = 11
		beatNote.Position = UDim2.new(0.5, 0, 0.5, 46)
		beatNote.TextTransparency = 1
		beatNote.Visible = notice ~= ""
		beatName.Visible = false
		beatChoices.Visible = false
		beatOpen = true
		beatSeq += 1
		local seq = beatSeq
		beat.Visible = true
		beat.BackgroundTransparency = 1
		-- Round 9 feel pass: one soft hit when the card appears, and a small
		-- footstep of motion: the rule opens from the centre while the text
		-- slides up 6 px into place.
		AudioDirector.play(TrialData.Sounds.Message, { Volume = 0.75 })
		beatRule.Size = UDim2.new(0.2, 0, 0, 1)
		beatTitle.Position = UDim2.new(0.5, 0, 0.5, -3)
		beatLine.Position = UDim2.new(0.5, 0, 0.5, 15)
		beatSkip.Position = UDim2.new(0.5, 0, 1, -4)
		UIKit.tween(beat, 0.22, { BackgroundTransparency = 0 }, Enum.EasingStyle.Quad)
		UIKit.tween(beatRule, 0.34, { Size = UDim2.new(0.56, 0, 0, 1) }, Enum.EasingStyle.Quad)
		UIKit.tween(beatTitle, 0.34, { Position = UDim2.new(0.5, 0, 0.5, -9) }, Enum.EasingStyle.Quad)
		UIKit.tween(beatLine, 0.34, { Position = UDim2.new(0.5, 0, 0.5, 9) }, Enum.EasingStyle.Quad)
		UIKit.tween(beatSkip, 0.34, { Position = UDim2.new(0.5, 0, 1, -10) }, Enum.EasingStyle.Quad)
		UIKit.tween(beatTitle, 0.32, { TextTransparency = 0 }, Enum.EasingStyle.Quad)
		UIKit.tween(beatRule, 0.32, { BackgroundTransparency = 0.15 }, Enum.EasingStyle.Quad)
		UIKit.tween(beatLine, 0.4, { TextTransparency = 0 }, Enum.EasingStyle.Quad)
		if notice ~= "" then
			UIKit.tween(beatNote, 0.45, { TextTransparency = 0.1 }, Enum.EasingStyle.Quad)
		end
		UIKit.tween(beatSkip, 0.4, { TextTransparency = 0.25 }, Enum.EasingStyle.Quad)
		task.delay(5.0, function()
			if seq == beatSeq then
				closeBeat()
			end
		end)
	end
	-- Round 18: the Patron offer stands until the player picks ACCEPT or DECLINE.
	local function openPatronBeat()
		beatKind = "patron"
		beatPatronDone = false
		beatTitle.Text = def.Clear.AftermathPatronTitle or ""
		beatLine.Text = def.Clear.AftermathPatronLine or ""
		beatName.Text = def.Clear.AftermathPatronName or ""
		beatNote.Text = def.Clear.AftermathNote or ""
		beatNote.TextColor3 = SOFT
		beatNote.TextSize = 9
		beatNote.Position = UDim2.new(0.5, 0, 0.5, 58)
		beatAccept.Text = def.Clear.AftermathAccept or ""
		beatDecline.Text = def.Clear.AftermathDecline or ""
		beatSkip.Text = ""
		beatOpen = true
		beatSeq += 1
		local seq = beatSeq
		beat.Visible = true
		beat.BackgroundTransparency = 1
		beatName.Visible = true
		beatNote.Visible = true
		beatChoices.Visible = true
		beatName.TextTransparency = 1
		beatNote.TextTransparency = 1
		beatChoices.BackgroundTransparency = 1
		AudioDirector.play(TrialData.Sounds.Message, { Volume = 0.75 })
		beatRule.Size = UDim2.new(0.2, 0, 0, 1)
		beatTitle.Position = UDim2.new(0.5, 0, 0.5, -3)
		beatLine.Position = UDim2.new(0.5, 0, 0.5, 15)
		UIKit.tween(beat, 0.22, { BackgroundTransparency = 0 }, Enum.EasingStyle.Quad)
		UIKit.tween(beatRule, 0.34, { Size = UDim2.new(0.56, 0, 0, 1) }, Enum.EasingStyle.Quad)
		UIKit.tween(beatTitle, 0.34, { Position = UDim2.new(0.5, 0, 0.5, -9) }, Enum.EasingStyle.Quad)
		UIKit.tween(beatLine, 0.34, { Position = UDim2.new(0.5, 0, 0.5, 9) }, Enum.EasingStyle.Quad)
		UIKit.tween(beatTitle, 0.32, { TextTransparency = 0 }, Enum.EasingStyle.Quad)
		UIKit.tween(beatRule, 0.32, { BackgroundTransparency = 0.15 }, Enum.EasingStyle.Quad)
		UIKit.tween(beatLine, 0.4, { TextTransparency = 0 }, Enum.EasingStyle.Quad)
		UIKit.tween(beatName, 0.4, { TextTransparency = 0 }, Enum.EasingStyle.Quad)
		UIKit.tween(beatNote, 0.45, { TextTransparency = 0.15 }, Enum.EasingStyle.Quad)
		task.delay(0.5, function()
			if seq == beatSeq and beatOpen and beatKind == "patron" then
				beatRule.Size = UDim2.new(0.56, 0, 0, 1)
			end
		end)
	end
	-- After the choice the card prints one result line, then folds on its own.
	local function closePatronBeat(choice: string, gain: number)
		if beatKind ~= "patron" then
			return
		end
		beatKind = "patronDone"
		beatSeq += 1
		local seq = beatSeq
		local template = if choice == "accept" then def.Clear.AftermathAcceptLine else def.Clear.AftermathDeclineLine
		beatLine.Text = fill(template or "", { gain = gain })
		beatChoices.Visible = false
		beatName.Visible = false
		beatNote.Visible = false
		beatSkip.Visible = false
		task.delay(3.2, function()
			if seq == beatSeq then
				beatSkip.Visible = true
				closeBeat()
			end
		end)
	end
	-- Round 19: one short card, no choice, for the third clear favor, the Trial
	-- Two Patron outcome and the kiosk Brass Flare. Same beat card, folds on its
	-- own or on a click. kind sets which beat owns it.
	-- Round 27: gold note makes the note the card's gold line, like the notice
	-- card, for the fifth clear close card.
	local function showBeatCard(
		kind: string,
		title: string,
		name: string,
		line: string,
		note: string,
		skip: string,
		hold: number,
		gold: boolean?
	)
		beatKind = kind
		beatTitle.Text = title
		beatName.Text = name
		beatName.Visible = name ~= ""
		beatLine.Text = line
		beatNote.Text = note
		if gold == true then
			beatNote.TextColor3 = GOLD
			beatNote.TextSize = 11
		else
			beatNote.TextColor3 = SOFT
			beatNote.TextSize = 9
		end
		beatNote.Position = UDim2.new(0.5, 0, 0.5, 58)
		beatNote.Visible = note ~= ""
		beatSkip.Text = skip
		beatSkip.Visible = true
		beatChoices.Visible = false
		beatOpen = true
		beatSeq += 1
		local seq = beatSeq
		beat.Visible = true
		beat.BackgroundTransparency = 1
		beatName.TextTransparency = 1
		beatNote.TextTransparency = 1
		beatSkip.TextTransparency = 1
		AudioDirector.play(TrialData.Sounds.Message, { Volume = 0.75 })
		beatRule.Size = UDim2.new(0.2, 0, 0, 1)
		beatTitle.Position = UDim2.new(0.5, 0, 0.5, -3)
		beatLine.Position = UDim2.new(0.5, 0, 0.5, 15)
		beatSkip.Position = UDim2.new(0.5, 0, 1, -4)
		UIKit.tween(beat, 0.22, { BackgroundTransparency = 0 }, Enum.EasingStyle.Quad)
		UIKit.tween(beatRule, 0.34, { Size = UDim2.new(0.56, 0, 0, 1) }, Enum.EasingStyle.Quad)
		UIKit.tween(beatTitle, 0.34, { Position = UDim2.new(0.5, 0, 0.5, -9) }, Enum.EasingStyle.Quad)
		UIKit.tween(beatLine, 0.34, { Position = UDim2.new(0.5, 0, 0.5, 9) }, Enum.EasingStyle.Quad)
		UIKit.tween(beatSkip, 0.34, { Position = UDim2.new(0.5, 0, 1, -10) }, Enum.EasingStyle.Quad)
		UIKit.tween(beatTitle, 0.32, { TextTransparency = 0 }, Enum.EasingStyle.Quad)
		UIKit.tween(beatRule, 0.32, { BackgroundTransparency = 0.15 }, Enum.EasingStyle.Quad)
		UIKit.tween(beatLine, 0.4, { TextTransparency = 0 }, Enum.EasingStyle.Quad)
		if name ~= "" then
			UIKit.tween(beatName, 0.4, { TextTransparency = 0 }, Enum.EasingStyle.Quad)
		end
		if note ~= "" then
			UIKit.tween(beatNote, 0.45, { TextTransparency = 0.15 }, Enum.EasingStyle.Quad)
		end
		UIKit.tween(beatSkip, 0.4, { TextTransparency = 0.25 }, Enum.EasingStyle.Quad)
		task.delay(hold, function()
			if seq == beatSeq then
				closeBeat()
			end
		end)
	end
	local function beatPatronName(id: string): string
		for _, patron in def.Patrons or {} do
			if patron.id == id then
				return patron.name
			end
		end
		return def.PatronCall.DeclineName or ""
	end
	local function openFavorBeat(gain: number)
		local clear = def.Clear
		showBeatCard(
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
	local function openStageBeat(stage: string, gain: number, plain: boolean?)
		if stage == "favor" then
			openFavorBeat(gain)
			return
		end
		local clear = def.Clear
		-- Round 27: the fifth clear closes the count. One card, no choice, flat
		-- Marks. The voice line reads the carried fall count and the note is the
		-- gold line.
		if stage == "close" then
			local template = if plain == true then clear.AftermathCloseLinePlain else clear.AftermathCloseLine
			if clear.AftermathCloseTitle == nil then
				return
			end
			showBeatCard(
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
		showBeatCard(
			"favor",
			title,
			name or "",
			line or "",
			fill(note or "", { gain = gain }),
			clear.AftermathSkip or "",
			5.0
		)
	end
	local function openOutcomeBeat(choice: string)
		if def.PatronCall == nil or def.PatronCall.AcceptBeatTitle == nil then
			return
		end
		local call = def.PatronCall
		local declined = choice == "none"
		local name = if declined then "" else beatPatronName(choice)
		showBeatCard(
			"outcome",
			if declined then call.DeclineBeatTitle or "" else call.AcceptBeatTitle or "",
			name,
			if declined then call.DeclineBeatLine or "" else fill(call.AcceptBeatLine or "", { name = name }),
			if declined then call.DeclineBeatNote or "" else fill(call.AcceptBeatNote or "", { name = name }),
			def.Clear.AftermathSkip or "",
			5.0
		)
	end
	-- Round 28: the kiosk card gets the Keeper's voice line and a gold note, in
	-- place of the purchase toast that only repeated the line.
	local function openBrassBeat()
		local moment = def.KioskMoment
		if moment == nil then
			return
		end
		showBeatCard(
			"kiosk",
			moment.FlareTitle or "",
			"",
			moment.FlareLine or "",
			moment.FlareNote or "",
			def.Clear.AftermathSkip or "",
			3.6,
			moment.FlareNote ~= nil
		)
	end
	-- Any click, tap or key skips the notice beat: live only while a notice shows.
	-- The Patron offer is a real choice and ignores the skip. The short cards from
	-- round 19 skip the same way.
	UserInputService.InputBegan:Connect(function(input: InputObject)
		if not beatOpen then
			return
		end
		if beatKind ~= "notice" and beatKind ~= "favor" and beatKind ~= "outcome" and beatKind ~= "kiosk" then
			return
		end
		local kind = input.UserInputType
		if
			kind == Enum.UserInputType.MouseButton1
			or kind == Enum.UserInputType.Touch
			or kind == Enum.UserInputType.Keyboard
		then
			closeBeat()
		end
	end)
	local function sceneCut(action: string)
		if not UIKit.motionEnabled() then
			onAction(action, nil)
			return
		end
		washSeq += 1
		local seq = washSeq
		wash.BackgroundColor3 = BLACK
		wash.Visible = true
		wash.BackgroundTransparency = 1
		UIKit.tween(wash, 0.14, { BackgroundTransparency = 0 }, Enum.EasingStyle.Quad)
		task.delay(0.16, function()
			if seq ~= washSeq then
				return
			end
			onAction(action, nil)
		end)
	end

	-- Touch controls are built only when touch-only input is active. Desktop keeps
	-- the same tree, sizes and callbacks as before, with no move pad or pause button.
	local touchMode = TrialLayout.isTouch(UserInputService.TouchEnabled, UserInputService.KeyboardEnabled)
	local touchLayer: CanvasGroup? = nil
	local touchParent: Instance = root
	local movePad: Frame? = nil
	local moveKnob: Frame? = nil
	local pauseButton: TextButton? = nil
	local controlsBlocked = false
	local invOpen = false
	local phaseNow = "Active"
	local sessionShown = false
	local connections: { RBXScriptConnection } = {}
	local moveTouchId: InputObject? = nil
	local lookTouchId: InputObject? = nil
	local lookLast = Vector2.zero
	local movePadRect: Rect? = nil
	local moveKnobRect: Rect? = nil
	local resetTouchInput: () -> () = function() end
	local setKnobLocal: (number, number) -> () = function(_x: number, _y: number) end
	local togglePause: () -> () = function() end
	if touchMode then
		local layer = Instance.new("CanvasGroup")
		layer.Name = "TouchLayer"
		layer.BackgroundTransparency = 1
		layer.Size = UDim2.fromScale(1, 1)
		layer.ZIndex = 4
		layer.Parent = root
		touchLayer = layer
		touchParent = layer

		-- Left thumb: visible resting ring and a knob that follows the push.
		local pad = Instance.new("Frame")
		pad.Name = "MovePad"
		pad.BackgroundColor3 = GLASS_DARK
		pad.BackgroundTransparency = 0.35
		pad.BorderSizePixel = 0
		pad.ZIndex = 4
		pad.Parent = touchParent
		local padCorner = Instance.new("UICorner")
		padCorner.CornerRadius = UDim.new(1, 0)
		padCorner.Parent = pad
		local padStroke = Instance.new("UIStroke")
		padStroke.Color = STROKE
		padStroke.Transparency = 0.35
		padStroke.Thickness = 1.5
		padStroke.Parent = pad
		movePad = pad

		local knob = Instance.new("Frame")
		knob.Name = "MoveKnob"
		knob.BackgroundColor3 = STROKE
		knob.BackgroundTransparency = 0.25
		knob.BorderSizePixel = 0
		knob.ZIndex = 5
		knob.Parent = pad
		local knobCorner = Instance.new("UICorner")
		knobCorner.CornerRadius = UDim.new(1, 0)
		knobCorner.Parent = knob
		moveKnob = knob

		-- The knob is a child of the pad, so its position is pad-local pixels.
		-- Clamp it inside the pad whatever the pad size, so it can never sit
		-- off screen or leave the ring.
		setKnobLocal = function(x: number, y: number)
			local padRect = movePadRect
			local knobRect = moveKnobRect
			if padRect == nil or knobRect == nil or movePad == nil or moveKnob == nil then
				return
			end
			local kx = math.clamp(x, 0, math.max(0, padRect.w - knobRect.w))
			local ky = math.clamp(y, 0, math.max(0, padRect.h - knobRect.h))
			moveKnob.Position = UDim2.fromOffset(math.floor(kx + 0.5), math.floor(ky + 0.5))
		end

		local pause = makeButton(touchParent, "PauseButton", Hud.Pause, Palette.Paper, function()
			togglePause()
		end)
		pause.ZIndex = 4
		pause.TextSize = 15
		pauseButton = pause
	end

	-- ------------------------------------------------------------ top bar
	local bar = glassFrame(root, "TopBar")
	bar.ZIndex = 2

	local timerLabel = makeLabel(bar, "Timer", TrialData.Window.Clock, Theme.Font.Mono, 17, CYAN)
	timerLabel.TextXAlignment = Enum.TextXAlignment.Center
	timerLabel.ZIndex = 3

	local healthBox = Instance.new("Frame")
	healthBox.Name = "Health"
	healthBox.BackgroundColor3 = GLASS_DARK
	healthBox.BackgroundTransparency = 0.1
	healthBox.BorderSizePixel = 0
	healthBox.Parent = bar
	local healthStroke = Instance.new("UIStroke")
	healthStroke.Color = STROKE
	healthStroke.Transparency = 0.6
	healthStroke.Parent = healthBox
	-- Round 45: a pale ghost of recent health behind the fill, draining toward
	-- the real value, so a hit (and a bandage) reads as a change, not a jump.
	local healthGhost = Instance.new("Frame")
	healthGhost.Name = "Ghost"
	healthGhost.BackgroundColor3 = Palette.Paper
	healthGhost.BackgroundTransparency = 0.45
	healthGhost.BorderSizePixel = 0
	healthGhost.Position = UDim2.fromOffset(2, 2)
	healthGhost.Size = UDim2.new(1, -4, 1, -4)
	healthGhost.ZIndex = 1
	healthGhost.Parent = healthBox
	local ghostRatio = 1
	local healthFill = Instance.new("Frame")
	healthFill.Name = "Fill"
	healthFill.BackgroundColor3 = Palette.Good
	healthFill.BorderSizePixel = 0
	healthFill.Position = UDim2.fromOffset(2, 2)
	healthFill.Size = UDim2.new(1, -4, 1, -4)
	healthFill.ZIndex = 2
	healthFill.Parent = healthBox
	local healthLabel =
		makeLabel(healthBox, "Text", fill(Hud.Hp, { value = TrialData.Health.Max }), Theme.Font.Mono, 12, Palette.Paper)
	healthLabel.Size = UDim2.fromScale(1, 1)
	healthLabel.TextXAlignment = Enum.TextXAlignment.Center
	healthLabel.ZIndex = 3

	local waveLabel =
		makeLabel(bar, "Wave", fill(Hud.Wave, { wave = 0, total = #TrialData.Waves }), Theme.Font.Holo, 10, GOLD)
	waveLabel.TextXAlignment = Enum.TextXAlignment.Center
	local marksLabel = makeLabel(bar, "Marks", fill(Hud.Marks, { marks = 0 }), Theme.Font.Mono, 11, GOLD)
	marksLabel.TextXAlignment = Enum.TextXAlignment.Center
	local flaresLabel =
		makeLabel(bar, "Flares", fill(Hud.Flares, { flares = TrialData.Flare.Count }), Theme.Font.Mono, 11, CYAN)
	flaresLabel.TextXAlignment = Enum.TextXAlignment.Center

	-- ------------------------------------------------------------ toast strip
	local toast = makeLabel(root, "Toast", "", Theme.Font.Mono, 11, Palette.Paper)
	toast.TextWrapped = true
	toast.TextYAlignment = Enum.TextYAlignment.Center
	toast.BackgroundColor3 = GLASS_DARK
	toast.BackgroundTransparency = 0.3
	toast.TextTruncate = Enum.TextTruncate.None
	toast.Visible = false
	toast.ZIndex = 2

	-- ------------------------------------------------------------ scenario window
	local panel = glassFrame(root, "ScenarioPanel", GOLD)
	panel.ZIndex = 2
	addBrackets(panel)
	local panelTitle = makeLabel(panel, "Title", def.Window.Title, Theme.Font.Holo, 10, GOLD)
	panelTitle.Position = UDim2.fromOffset(8, 5)
	panelTitle.Size = UDim2.new(1, -58, 0, 14)
	panelTitle.ZIndex = 3
	local panelPage = makeLabel(panel, "Page", pageLabel(def, 1), Theme.Font.Mono, 9, CYAN)
	panelPage.Position = UDim2.new(1, -52, 0, 5)
	panelPage.Size = UDim2.fromOffset(46, 14)
	panelPage.TextXAlignment = Enum.TextXAlignment.Right
	panelPage.ZIndex = 3
	local goldRule = Instance.new("Frame")
	goldRule.Name = "GoldRule"
	goldRule.BackgroundColor3 = GOLD
	goldRule.BorderSizePixel = 0
	goldRule.Position = UDim2.fromOffset(8, 21)
	goldRule.Size = UDim2.new(1, -16, 0, 1)
	goldRule.ZIndex = 3
	goldRule.Parent = panel
	local panelBody = makeLabel(panel, "Body", pageText(def, 1), Theme.Font.Mono, 10, Palette.Paper)
	panelBody.Position = UDim2.fromOffset(8, 25)
	panelBody.Size = UDim2.new(1, -16, 1, -30)
	panelBody.TextWrapped = true
	panelBody.TextYAlignment = Enum.TextYAlignment.Top
	panelBody.TextTruncate = Enum.TextTruncate.None
	panelBody.LineHeight = 1.05
	panelBody.ZIndex = 3
	local panelTap = Instance.new("TextButton")
	panelTap.Name = "PageTap"
	panelTap.Text = ""
	panelTap.BackgroundTransparency = 1
	panelTap.Size = UDim2.fromScale(1, 1)
	panelTap.ZIndex = 2
	panelTap.Parent = panel
	panelTap.Activated:Connect(function()
		if not panelOpen then
			return
		end
		page = if page >= #def.Window.Pages then 1 else page + 1
		panelBody.Text = pageText(def, page)
		panelPage.Text = pageLabel(def, page)
		SoundHooks.play(TrialData.Sounds.PageTurn, 0.6)
	end)

	local readBtn = makeButton(touchParent, "ReadButton", Hud.ReadWindow, CYAN, function()
		if controlsBlocked then
			return
		end
		if panelOpen then
			SoundHooks.play(TrialData.Sounds.WindowClose, 0.5)
		else
			SoundHooks.play(TrialData.Sounds.WindowOpen, 0.5)
		end
		panelOpen = not panelOpen
		relayout()
	end)
	readBtn.ZIndex = 3

	-- ------------------------------------------------------------ action buttons
	local strikeBtn = makeButton(touchParent, "StrikeButton", Hud.Baton, Palette.Paper, function()
		if controlsBlocked then
			return
		end
		onAction("Swing", nil)
	end)
	local flareBtn = makeButton(
		touchParent,
		"FlareButton",
		fill(Hud.Flares, { flares = TrialData.Flare.Count }),
		CYAN,
		function()
			if controlsBlocked then
				return
			end
			onAction("Flare", nil)
		end
	)
	local bandageBtn = makeButton(
		touchParent,
		"BandageButton",
		fill(Hud.Bandage, { bandage = 0 }),
		Palette.Good,
		function()
			if controlsBlocked then
				return
			end
			onAction("Bandage", nil)
		end
	)
	local kioskBtn = makeButton(touchParent, "KioskButton", Hud.Kiosk, GOLD, function()
		if controlsBlocked then
			return
		end
		kioskOpen = not kioskOpen
		modalSignature = ""
		refresh()
	end)
	-- Search one spot in the carriage: the server picks the nearest one in reach.
	local searchBtn = makeButton(touchParent, "SearchButton", Hud.Search or "", CYAN, function()
		if controlsBlocked then
			return
		end
		onAction("Search", nil)
	end)
	for _, b in { strikeBtn, flareBtn, bandageBtn, kioskBtn, searchBtn, readBtn } do
		b.ZIndex = 4
	end
	readBtn.TextSize = 11
	flareBtn.TextSize = 12
	bandageBtn.TextSize = 10
	kioskBtn.TextSize = 12
	searchBtn.TextSize = 11

	-- ------------------------------------------------------------ pack (inventory)
	-- One clean panel lists what the Bearer carries this run: counts from the
	-- server snapshot only. USE spends the bandage when hurt, else a flare.
	local invPanel = glassFrame(root, "InventoryPanel", CYAN)
	invPanel.ZIndex = 6
	invPanel.Visible = false
	invPanel.BackgroundTransparency = 0.03
	addBrackets(invPanel)
	local invTitle = makeLabel(invPanel, "Title", Hud.InventoryTitle, Theme.Font.Holo, 10, CYAN)
	invTitle.Position = UDim2.fromOffset(8, 5)
	invTitle.Size = UDim2.new(1, -16, 0, 14)
	invTitle.ZIndex = 7
	local invRule = Instance.new("Frame")
	invRule.Name = "Rule"
	invRule.BackgroundColor3 = GOLD
	invRule.BorderSizePixel = 0
	invRule.Position = UDim2.fromOffset(8, 21)
	invRule.Size = UDim2.new(1, -16, 0, 1)
	invRule.ZIndex = 7
	invRule.Parent = invPanel
	-- Round 8: the pack is a real row list instead of one text block. Each row
	-- has an icon chip, a name, a count and a one line description; USE and
	-- CLOSE sit in the panel foot, and the whole panel slides and scales in.
	local invRows = Instance.new("ScrollingFrame")
	invRows.Name = "PackRows"
	invRows.BackgroundTransparency = 1
	invRows.BorderSizePixel = 0
	invRows.Position = UDim2.fromOffset(8, 26)
	invRows.Size = UDim2.new(1, -16, 1, -62)
	invRows.CanvasSize = UDim2.new(0, 0, 0, 0)
	invRows.AutomaticCanvasSize = Enum.AutomaticSize.Y
	invRows.ScrollBarThickness = 3
	invRows.ScrollBarImageColor3 = CYAN
	invRows.ZIndex = 7
	invRows.Parent = invPanel
	local invRowsW = 260
	local invSig = ""
	local invPanelRect: Rect? = nil
	local invShown = false
	local invClosing = false
	-- Round 45: one close path for CLOSE, P and the touch PACK button, defined
	-- below with the open beat it has to stop.
	local closePack: () -> ()
	local stopPackOpen: () -> ()
	local invUse = makeButton(invPanel, "InventoryUse", Hud.InventoryUse, Palette.Good, function()
		if controlsBlocked or not invOpen then
			return
		end
		-- Round 45: tapping USE during the open beat completes the beat first,
		-- and a selected card is the one that gets used.
		stopPackOpen()
		local bandages = snapshot.bandage + (snapshot.foundBandages or 0)
		local canHeal = bandages > 0 and snapshot.health < snapshot.maxHealth
		local canFlare = snapshot.flares > 0
		local kind = if selectedRow then selectedRow:GetAttribute("Kind") else nil
		if canFlare and (kind == "flare" or not canHeal) then
			onAction("Flare", nil)
		elseif canHeal then
			onAction("Bandage", nil)
		end
	end)
	invUse.ZIndex = 8
	invUse.TextSize = 11
	local invClose = makeButton(invPanel, "InventoryClose", Hud.InventoryClose, Palette.Paper, function()
		if controlsBlocked or not invOpen then
			return
		end
		closePack()
	end)
	invClose.ZIndex = 8
	invClose.TextSize = 10
	-- Round 29: the pack opens as a short beat: the gold seam draws down the
	-- panel while the gold window hum rises under it, then each card drops
	-- from the seam, lands, dips a hair and settles. The hum fades as the last
	-- card rests. P (or CLOSE) stops it at once.
	-- Round 45: the beat is tightened for live play (was ~1.6-2.0 s with an
	-- empty panel for the first half second): seam 0.16 s, cards staggered
	-- 0.045 s, flight 0.26 s easing out, readable inside ~0.65 s.
	local packConn: RBXScriptConnection? = nil
	local packBase: { [Instance]: { x: number, y: number, w: number, h: number } } = {}
	function stopPackOpen()
		if packConn then
			packConn:Disconnect()
			packConn = nil
		end
		for _, row in invRows:GetChildren() do
			if row:IsA("Frame") then
				row.Visible = true
				row.Rotation = 0
				local b0 = packBase[row]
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
		packBase = {}
		local seam = invPanel:FindFirstChild("Seam")
		if seam then
			seam:Destroy()
		end
		-- Round 45: the gold window hum is looped; every stop path fades it, so
		-- closing early no longer leaves it droning until trial teardown.
		AudioDirector.fadeOut("CUT_SFX_Gold_Window_Hum", 0.25)
	end
	local function startPackOpen()
		stopPackOpen()
		if not UIKit.motionEnabled() then
			return
		end
		local rows = invRows:GetChildren()
		if #rows == 0 then
			return
		end
		local seam = Instance.new("Frame")
		seam.Name = "Seam"
		seam.AnchorPoint = Vector2.new(0.5, 0.5)
		-- Round 45: anchored to the rows area (which starts at y 26), not the
		-- panel centre, so it never overshoots into the title or foot on touch.
		seam.Position = UDim2.new(0.5, 0, 0, 26 + invRows.AbsoluteSize.Y / 2)
		seam.Size = UDim2.fromOffset(2, 6)
		seam.BackgroundColor3 = GOLD
		seam.BorderSizePixel = 0
		seam.ZIndex = 12
		seam.Parent = invPanel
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
		packBase = base
		-- Quick build, then the drop. Times in seconds from the first frame.
		local build, stagger, flight, settle, hitTime = 0.16, 0.045, 0.26, 0.12, 0.18
		-- The gold window hum rises through the build and fades as the cards rest.
		AudioDirector.fadeIn("CUT_SFX_Gold_Window_Hum", build + 0.15, { Volume = 0.85 })
		local start = os.clock()
		local humDownAt = build + (#rows - 1) * stagger + flight + settle
		local humDown = false
		local openHit = false
		packConn = RunService.Heartbeat:Connect(function()
			local t = os.clock() - start
			if not openHit and t >= build then
				openHit = true
				SoundHooks.play(TrialData.Sounds.WindowOpen, 0.55)
			end
			if seam.Parent then
				local grow = math.clamp(t / build, 0, 1)
				-- Slow start, even pull: the seam eases down the panel.
				local ease = grow * grow * (3 - 2 * grow)
				seam.Size = UDim2.fromOffset(2 + ease * 4, 6 + ease * (invRows.AbsoluteSize.Y + 2))
				seam.BackgroundTransparency = math.clamp((t - build) / 0.24, 0, 1)
			end
			if not humDown and t >= humDownAt then
				humDown = true
				AudioDirector.fadeOut("CUT_SFX_Gold_Window_Hum", 0.4)
			end
			local area = invRows.AbsoluteSize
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
				stopPackOpen()
			end
		end)
	end
	-- Round 45: the one pack close. Slides out, then actually hides and resets
	-- the open state. The old CLOSE handler set invClosing and nothing ever
	-- cleared it, so the panel stayed on screen shifted right forever and
	-- reopening showed the offset panel with no open beat.
	local closeToken = 0
	function closePack()
		if not invOpen then
			return
		end
		invOpen = false
		stopPackOpen()
		invClosing = true
		closeToken += 1
		local token = closeToken
		-- Round 56: close with a small anticipation and overshoot (the panel
		-- leans in a hair, then leaves); Reduce Motion still cuts straight out.
		if invPanelRect then
			if UIKit.motionEnabled() then
				Ease.tween(
					invPanel,
					0.16,
					{ Position = UDim2.fromOffset(invPanelRect.x + 16, invPanelRect.y - 2) },
					"back",
					"in"
				)
			else
				invPanel.Position = UDim2.fromOffset(invPanelRect.x + 18, invPanelRect.y)
			end
		end
		SoundHooks.play(TrialData.Sounds.WindowClose, 0.45)
		refresh()
		task.delay(0.18, function()
			if token ~= closeToken or invOpen then
				return
			end
			invClosing = false
			invShown = false
			refresh()
		end)
	end

	-- Desktop key hints along the bottom edge; touch gets its own buttons.
	local hintLabel = makeLabel(root, "KeyHints", Hud.KeyHints, Theme.Font.Mono, 10, SOFT)
	hintLabel.TextXAlignment = Enum.TextXAlignment.Left
	hintLabel.TextTruncate = Enum.TextTruncate.None
	hintLabel.Visible = false
	hintLabel.ZIndex = 3
	-- Touch pack button (the PACK line on the right edge above the thumb zone).
	local packBtn = makeButton(touchParent, "PackButton", Hud.Pack, CYAN, function()
		if controlsBlocked then
			return
		end
		if invOpen then
			closePack()
		else
			invOpen = true
			SoundHooks.play(TrialData.Sounds.Click, 0.5)
			refresh()
		end
	end)
	packBtn.ZIndex = 4
	packBtn.TextSize = 12
	packBtn.Visible = false
	-- Round 48: phone dodge button. Sits in the free slot above PACK, inside
	-- the right thumb arc, clear of the top bar, health and timer.
	local dodgeBtn = makeButton(touchParent, "DodgeButton", Hud.Dodge, Palette.Paper, function()
		if controlsBlocked then
			return
		end
		if touchCallbacks ~= nil and touchCallbacks.dodge ~= nil then
			touchCallbacks.dodge()
		end
	end)
	dodgeBtn.ZIndex = 4
	dodgeBtn.TextSize = 12
	dodgeBtn.Visible = false

	-- ------------------------------------------------------------ scene dim + modal card (result, Patron Call, kiosk)
	-- Scene dim: comes up behind the gold window when the Patron is declined.
	local dim = Instance.new("Frame")
	dim.Name = "SceneDim"
	dim.BackgroundColor3 = Color3.fromRGB(4, 8, 14)
	dim.BackgroundTransparency = 1
	dim.BorderSizePixel = 0
	dim.Size = UDim2.fromScale(1, 1)
	dim.Visible = false
	dim.ZIndex = 5
	dim.Parent = root

	local modal = glassFrame(root, "Modal", GOLD)
	modal.ZIndex = 6
	modal.Visible = false
	modal.BackgroundTransparency = 0.03
	addBrackets(modal)
	local modalContent = Instance.new("Frame")
	modalContent.Name = "Content"
	modalContent.BackgroundTransparency = 1
	modalContent.Size = UDim2.fromScale(1, 1)
	modalContent.ZIndex = 7
	modalContent.Parent = modal

	local function clearModal()
		for _, child in modalContent:GetChildren() do
			child:Destroy()
		end
	end

	local modalRect: Rect? = nil
	local declinePlayed = false
	-- Round 56: modal close beat state (short dip out before the card hides).
	local modalClosing = false
	local modalCloseToken = 0
	local modalWanted = false

	local function resetDeclineVisuals()
		dim.Visible = false
		dim.BackgroundTransparency = 1
		-- Never snap the card back to its rest rect while a slide is in flight.
		if modalRect and not modalClosing then
			setRect(modal, modalRect)
		end
	end

	-- The gold window shrinks toward its centre during the decline beat.
	local function shrinkWindow(instant: boolean)
		local base = modalRect
		if base == nil then
			return
		end
		local w = math.floor(base.w * 0.88)
		local h = math.floor(base.h * 0.88)
		local targetPos = UDim2.fromOffset(base.x + math.floor((base.w - w) / 2), base.y + math.floor((base.h - h) / 2))
		local targetSize = UDim2.fromOffset(w, h)
		if instant then
			modal.Position = targetPos
			modal.Size = targetSize
		else
			Ease.tween(modal, 0.5, { Position = targetPos, Size = targetSize }, "back", "out")
		end
	end

	local function modalTitle(text: string, color: Color3): TextLabel
		local label = makeLabel(modalContent, "Title", text, Theme.Font.Holo, 15, color)
		label.Position = UDim2.fromOffset(12, 8)
		label.Size = UDim2.new(1, -24, 0, 20)
		label.ZIndex = 8
		local rule = Instance.new("Frame")
		rule.BackgroundColor3 = GOLD
		rule.BorderSizePixel = 0
		rule.Position = UDim2.fromOffset(12, 29)
		rule.Size = UDim2.new(1, -24, 0, 1)
		rule.ZIndex = 8
		rule.Parent = modalContent
		return label
	end

	local function modalText(text: string, y: number, height: number, color: Color3?, size: number?): TextLabel
		local label = makeLabel(modalContent, "Line", text, Theme.Font.Mono, size or 11, color or Palette.Paper)
		label.Position = UDim2.fromOffset(12, y)
		label.Size = UDim2.new(1, -24, 0, height)
		label.TextWrapped = true
		label.TextYAlignment = Enum.TextYAlignment.Top
		label.TextTruncate = Enum.TextTruncate.None
		label.ZIndex = 8
		return label
	end

	local function kioskView()
		modalTitle(Hud.KioskTitle, GOLD)
		modalText(fill(Hud.Marks, { marks = snapshot.marks }), 34, 14, GOLD)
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
		scroller.Parent = modalContent
		local y = 0
		selectedRow = nil
		for _, item in def.KioskList do
			local owned = false
			local canBuy = false
			local action = "BuyBandage"
			if item.id == "bandage" then
				owned = snapshot.bandage >= def.Bandage.Max
				canBuy = snapshot.canBuyBandage
				action = "BuyBandage"
			elseif item.id == "ironBaton" then
				owned = snapshot.ironBaton
				canBuy = snapshot.canBuyBaton
				action = "BuyBaton"
			elseif item.id == "signalFlare" then
				owned = snapshot.signalFlare == true
				canBuy = snapshot.canBuySignalFlare == true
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
			rowCorner.CornerRadius = UDim.new(0, 3)
			rowCorner.Parent = row
			local rowStroke = Instance.new("UIStroke")
			rowStroke.Color = GOLD
			rowStroke.Thickness = 1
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
			chipCorner.CornerRadius = UDim.new(0, 4)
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
			local priceText = string.gsub(fill(Hud.KioskRow, { name = "", price = entry.item.price }), "^%s+", "")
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
				local lit = on or selectedRow == row
				-- Round 9: hover is a colour lift, not only a transparency nudge.
				row.BackgroundColor3 = if lit then HOVER_ROW else GLASS_DARK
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
					selectedRow = row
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
			local buyText = if entry.owned then Hud.Owned else fill(Hud.Buy, { price = entry.item.price })
			local buyHeight = if touchMode then 44 else 42
			local buy = makeButton(row, "Buy", buyText, if entry.owned then SOFT else CYAN, function()
				if entry.owned then
					return
				end
				onAction(entry.action, nil)
			end, buyHeight)
			buy.Position = UDim2.new(1, -64, 0, if touchMode then 4 else 6)
			buy.Size = UDim2.fromOffset(58, buyHeight)
			buy.ZIndex = 9
			buy.Active = not entry.owned and entry.canBuy
			buy.BackgroundTransparency = if entry.owned or not entry.canBuy then 0.5 else 0.12
			y += 58
		end
		local back = makeButton(modalContent, "Back", Hud.Back, Palette.Paper, function()
			kioskOpen = false
			modalSignature = ""
			refresh()
		end, 44, TrialData.Sounds.Back)
		back.AnchorPoint = Vector2.new(1, 1)
		back.Position = UDim2.new(1, -12, 1, -10)
		back.Size = UDim2.fromOffset(84, 44)
		back.ZIndex = 9
	end

	local function patronName(id: string): string
		for _, patron in def.Patrons do
			if patron.id == id then
				return patron.name
			end
		end
		return def.PatronCall.DeclineName
	end

	-- Decline beat: three short exchange lines, scene dim and window shrink,
	-- then the 30 Marks reward line drops in.
	local function declineView()
		local exchange = def.PatronCall.Exchange
		local rows = {
			{ text = exchange.Offer, color = GOLD },
			{ text = exchange.Refuse, color = Palette.Paper },
			{ text = exchange.Withdraw, color = SOFT },
		}
		local y = 80
		local labels: { TextLabel } = {}
		for _, row in rows do
			local label = modalText(row.text, y, 14, row.color, 10)
			table.insert(labels, label)
			y += 14
		end
		local rewardY = y + 2
		local reward = makeLabel(modalContent, "RewardLine", def.PatronCall.RewardLine, Theme.Font.Holo, 12, GOLD)
		reward.Position = UDim2.fromOffset(12, rewardY)
		reward.Size = UDim2.new(1, -24, 0, 20)
		reward.ZIndex = 8
		if declinePlayed then
			dim.Visible = true
			dim.BackgroundTransparency = 0.45
			shrinkWindow(true)
			return
		end
		declinePlayed = true
		for _, label in labels do
			label.Visible = false
		end
		reward.Visible = false
		dim.Visible = true
		dim.BackgroundTransparency = 1
		Ease.tween(dim, 0.8, { BackgroundTransparency = 0.45 }, "quad", "out")
		for index, label in labels do
			task.delay((index - 1) * 0.9, function()
				if label.Parent ~= nil then
					label.Visible = true
				end
			end)
		end
		task.delay(1.8, function()
			if modal.Parent ~= nil then
				shrinkWindow(false)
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

	local function clearView()
		modalTitle(def.Clear.Title, GOLD)
		modalText(def.Clear.Line, 34, 14, Palette.Paper)
		-- The server pays the reward: 150 plus 25 only when every Bearer still stands.
		local full = TrialLogic.clearReward(snapshot.trialId, true)
		local gain = full
		if typeof(snapshot.reward) == "number" then
			gain = snapshot.reward
		end
		-- Round 45 PC proof: a late join clears with reward 0. Treat a server
		-- reward of 0 as real so the card never promises the full purse.
		-- Round 52: when Toll paid the span fare, the fare line shows the gain and
		-- the 20 Mark fare. A late join earns 0 and pays no toll.
		local toll = if typeof(snapshot.toll) == "number" then snapshot.toll else 0
		local gainText
		if gain <= 0 then
			gainText = Hud.ClearGainLate
		elseif toll > 0 and Hud.ClearGainToll ~= nil then
			gainText = fill(Hud.ClearGainToll, { gain = gain, toll = toll })
		else
			local gainTemplate = if gain < full and Hud.ClearGainSolo ~= nil then Hud.ClearGainSolo else Hud.ClearGain
			gainText = fill(gainTemplate, { gain = gain })
		end
		-- Round 20: one compact summary. The gain sits on the left and the best
		-- time on the right of the same row, so the Patron list keeps the room.
		local gainLabel = modalText(gainText, 46, 14, GOLD)
		gainLabel.TextWrapped = false
		local best = snapshot.bestTime
		if typeof(best) == "number" and best > 0 then
			local bestLabel = modalText(fill(Hud.BestTime, { time = TrialLogic.formatClock(best) }), 46, 14, CYAN)
			bestLabel.AnchorPoint = Vector2.new(1, 0)
			bestLabel.Position = UDim2.new(1, -12, 0, 46)
			bestLabel.Size = UDim2.fromOffset(150, 14)
			bestLabel.TextXAlignment = Enum.TextXAlignment.Right
			bestLabel.TextWrapped = false
		end
		if snapshot.patronDone then
			if snapshot.patronChosen == "none" then
				declineView()
			elseif snapshot.patronChosen == "" then
				-- Round 53: a Bearer who joined late earns no purse, so the card
				-- offers no Patron Call and says why. The server blocks it too.
				modalText(def.PatronCall.LateLine, 80, 26, SOFT)
			else
				local name = patronName(snapshot.patronChosen)
				modalText(fill(def.PatronCall.AcceptCard, { name = name }), 80, 26, SOFT)
				modalText(TrialLogic.patronWatchLine(name, def.PatronCall.WatchLine), 108, 28, GOLD, 12)
			end
		else
			local win = modalRect or { x = 0, y = 0, w = 320, h = 320 }
			local headingText = fill(Hud.PatronHeading, { sub = def.PatronCall.Sub })
			local heading = makeLabel(modalContent, "PatronCall", headingText, Theme.Font.Holo, 10, CYAN)
			-- Fit the long heading on a narrow portrait card.
			heading.TextSize = math.clamp(math.floor((win.w - 24) / math.max(1, #headingText * 0.72)), 7, 10)
			heading.Position = UDim2.fromOffset(12, 64)
			heading.Size = UDim2.new(1, -24, 0, 14)
			heading.ZIndex = 8

			-- Round 20: the three Patrons and the decline row are laid out to fit
			-- the card. A wide card uses a two column grid, a narrow card one
			-- column, and every cell holds its own 44 px button, so no choice is
			-- ever below a fold and no scroll is needed.
			local list = TrialLayout.clearList(win, #def.Patrons + 1)
			local listX = list.card.x - win.x
			local listY = list.card.y - win.y
			local patrons = Instance.new("Frame")
			patrons.Name = "Patrons"
			patrons.BackgroundTransparency = 1
			patrons.BorderSizePixel = 0
			patrons.Position = UDim2.fromOffset(listX, listY)
			patrons.Size = UDim2.fromOffset(list.card.w, list.card.h)
			patrons.ZIndex = 8
			patrons.Parent = modalContent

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
			for _, patron in def.Patrons do
				addChoice(
					"Patron",
					"Accept",
					patron.name,
					GOLD,
					fill(Hud.PatronTerms, { term = patron.term, gift = patron.gift, debt = patron.debt }),
					SOFT,
					Hud.Accept,
					CYAN,
					function()
						onAction("AcceptPatron", patron.id)
					end
				)
			end

			-- Decline: its own real choice.
			local declineValues = {
				name = def.PatronCall.DeclineName,
				marks = def.DeclineMarks,
				cost = def.PatronCall.DeclineCost or def.DeclineMarks,
				term = def.PatronCall.DeclineTerm,
				short = def.PatronCall.DeclineShort,
			}
			addChoice(
				"DeclineCard",
				"Decline",
				fill(Hud.DeclineCardName, declineValues),
				Palette.Paper,
				fill(Hud.DeclineCardLine, declineValues),
				SOFT,
				Hud.Decline,
				GOLD,
				function()
					onAction("Decline", nil)
				end
			)
		end

		-- Round 20: the sealed line sits beside the button on a wide card and
		-- above it on a narrow card.
		local wideCard = (modalRect and modalRect.w or 320) >= 480
		-- Round 28b: the clear card footer is a gold line, like every other card.
		local sealed = modalText(def.Clear.NextSealed, 0, 14, GOLD, 9)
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
		local holdRow = makeButton(modalContent, "ClearHold", "READING THE LINE  6", GOLD, function()
			if os.clock() - clearShownAt >= HOLD_SECONDS then
				return
			end
			local left = math.max(1, math.ceil(HOLD_SECONDS - (os.clock() - clearShownAt)))
			toastLine = `The line is still reading. {left}.`
			toastUntil = os.clock() + 1.8
			toast.Text = toastLine
			toast.Visible = not beatOpen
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
		local back = makeButton(modalContent, "ReturnToPlatform", Hud.Return, CYAN, function()
			if os.clock() - clearShownAt < HOLD_SECONDS then
				return
			end
			sceneCut("ReturnToPlatform")
		end, 44)
		back.AnchorPoint = Vector2.new(1, 1)
		back.Position = UDim2.new(1, -12, 1, -10)
		back.Size = UDim2.fromOffset(if def.HasNext then 160 else 176, 44)
		back.ZIndex = 9
		back.Visible = false
		local stepRef: TextButton? = nil
		if def.HasNext then
			local step = makeButton(modalContent, "StepThrough", Hud.StepThrough, GOLD, function()
				if os.clock() - clearShownAt < HOLD_SECONDS then
					return
				end
				sceneCut("StepThrough")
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

	local function failView()
		modalTitle(def.Clear.FailTitle, ERROR_RED)
		modalText(def.Clear.FailLine, 36, 30, Palette.Paper, 13)
		modalText(def.Clear.FailSub, 68, 30, SOFT)
		-- Round 24: the fail card used to be an empty shell for a new player. One
		-- gold line now says how far the run reached, above the best time.
		if def.Clear.FailReach and (snapshot.waveCount or 0) > 0 then
			local reached = math.clamp(snapshot.wave or 0, 0, snapshot.waveCount)
			modalText(fill(def.Clear.FailReach, { wave = reached, total = snapshot.waveCount }), 96, 14, GOLD)
		end
		local best = snapshot.bestTime
		if typeof(best) == "number" and best > 0 then
			modalText(fill(Hud.BestTime, { time = TrialLogic.formatClock(best) }), 114, 14, CYAN)
		end
		local retry = makeButton(modalContent, "Retry", Hud.Retry, CYAN, function()
			sceneCut("Retry")
		end, 44)
		retry.AnchorPoint = Vector2.new(0, 1)
		retry.Position = UDim2.new(0, 12, 1, -10)
		retry.Size = UDim2.fromOffset(76, 44)
		retry.ZIndex = 9
		local back = makeButton(modalContent, "ReturnToPlatform", Hud.Return, Palette.Paper, function()
			sceneCut("ReturnToPlatform")
		end, 44)
		back.AnchorPoint = Vector2.new(1, 1)
		back.Position = UDim2.new(1, -12, 1, -10)
		back.Size = UDim2.fromOffset(176, 44)
		back.ZIndex = 9
	end

	-- Touch pause card: stops local touch input while the server clock keeps running.
	resetTouchInput = function()
		moveTouchId = nil
		lookTouchId = nil
		if touchCallbacks then
			touchCallbacks.move(Vector2.zero)
		end
		if movePadRect and moveKnobRect then
			setKnobLocal(
				math.floor((movePadRect.w - moveKnobRect.w) / 2),
				math.floor((movePadRect.h - moveKnobRect.h) / 2)
			)
		end
	end

	local function updateTouchMove(localPos: Vector2)
		local padRect = movePadRect
		local knobRect = moveKnobRect
		if padRect == nil or knobRect == nil or movePad == nil or moveKnob == nil then
			return
		end
		-- localPos is relative to the HUD root. The knob sits inside the pad, so
		-- measure from the pad centre and clamp the travel to the pad's free room.
		local restX = math.max(0, (padRect.w - knobRect.w) / 2)
		local restY = math.max(0, (padRect.h - knobRect.h) / 2)
		local dx = math.clamp(localPos.X - padRect.x - padRect.w / 2, -restX, restX)
		local dy = math.clamp(localPos.Y - padRect.y - padRect.h / 2, -restY, restY)
		setKnobLocal(restX + dx, restY + dy)
		local vec = Vector2.new(if restX > 0 then dx / restX else 0, if restY > 0 then -dy / restY else 0)
		if vec.Magnitude < 0.12 then
			vec = Vector2.zero
		end
		if touchCallbacks then
			touchCallbacks.move(vec)
		end
	end

	-- Server owns pause. The button only asks; the pause card follows snapshot.paused.
	togglePause = function()
		if not touchMode or snapshot.phase ~= "Active" or snapshot.canPause ~= true then
			return
		end
		onAction("Pause", nil)
		resetTouchInput()
	end

	local function pauseView()
		modalTitle(Hud.Paused, CYAN)
		modalText(Hud.PauseLine, 38, 34, Palette.Paper, 12)
		local resume = makeButton(modalContent, "Resume", Hud.Resume, CYAN, function()
			onAction("Pause", nil)
			resetTouchInput()
		end, 44)
		resume.AnchorPoint = Vector2.new(0.5, 1)
		resume.Position = UDim2.new(0.5, 0, 1, -12)
		resume.Size = UDim2.fromOffset(140, 44)
		resume.ZIndex = 9
	end

	local function rebuildModal()
		local signature = table.concat({
			snapshot.trialId or "trial-one",
			snapshot.phase,
			tostring(snapshot.patronDone),
			snapshot.patronChosen,
			tostring(kioskOpen),
			tostring(snapshot.paused == true),
			tostring(snapshot.canPause == true),
			tostring(snapshot.bandage),
			tostring(snapshot.foundBandages or 0),
			tostring(snapshot.hasHook == true),
			tostring(snapshot.reward or 0),
			tostring(snapshot.ironBaton),
			tostring(snapshot.signalFlare == true),
			tostring(snapshot.canBuyBandage),
			tostring(snapshot.canBuyBaton),
			tostring(snapshot.canBuySignalFlare == true),
			tostring(snapshot.marks),
			tostring(snapshot.bestTime or 0),
			tostring(snapshot.clearCount or 0),
			tostring(snapshot.patronMarkHeld or false),
		}, "|")
		if signature == modalSignature then
			return
		end
		modalSignature = signature
		clearModal()
		local paused = touchMode and snapshot.paused == true and snapshot.canPause == true
		local showModal = kioskOpen or paused or snapshot.phase == "Clear" or snapshot.phase == "Fail"
		if showModal and not modal.Visible and not kioskOpen and not paused then
			-- A result card (clear or fail) opens: the system message appears.
			SoundHooks.play(TrialData.Sounds.Message, 0.6)
		end
		modalWanted = showModal
		if modalClosing and showModal then
			-- Reopened mid close: stop the close and settle back on the rest rect.
			modalClosing = false
			modalCloseToken += 1
			if modalRect then
				setRect(modal, modalRect)
			end
		end
		-- Round 8/56: the window slides up and lands with a small overshoot, and
		-- leaves with a short anticipation dip before it hides (no snap either way).
		if showModal and not modal.Visible and modalRect then
			modal.Position = UDim2.fromOffset(modalRect.x, modalRect.y + 12)
			modal.Size = UDim2.fromOffset(modalRect.w - 18, modalRect.h - 10)
			UIKit.tween(modal, 0.24, {
				Position = UDim2.fromOffset(modalRect.x, modalRect.y),
				Size = UDim2.fromOffset(modalRect.w, modalRect.h),
			}, Enum.EasingStyle.Back)
			modal.Visible = true
		elseif not showModal and modal.Visible and not modalClosing and modalRect ~= nil and UIKit.motionEnabled() then
			modalClosing = true
			modalCloseToken += 1
			local token = modalCloseToken
			Ease.tween(modal, 0.14, {
				Position = UDim2.fromOffset(modalRect.x + 6, modalRect.y + 10),
				Size = UDim2.fromOffset(modalRect.w - 10, modalRect.h - 8),
			}, "back", "in")
			task.delay(0.16, function()
				if token ~= modalCloseToken then
					return
				end
				modalClosing = false
				if not modalWanted then
					modal.Visible = false
					modal.Active = false
					if modalRect then
						setRect(modal, modalRect)
					end
				end
			end)
		end
		modal.Visible = showModal or modalClosing
		modal.Active = showModal
		-- FlowController reads this to keep the quiet notice off the card buttons.
		localPlayer:SetAttribute("TrialCardOpen", showModal)
		resetDeclineVisuals()
		if not showModal then
			return
		end
		if paused then
			pauseView()
		elseif kioskOpen then
			kioskView()
		elseif snapshot.phase == "Clear" then
			clearView()
		elseif snapshot.phase == "Fail" then
			failView()
		end
	end

	-- ------------------------------------------------------------ layout and refresh
	relayout = function()
		local size = root.AbsoluteSize
		local W = math.max(320, size.X)
		local H = math.max(240, size.Y)
		local panelContent = {
			title = def.Window.Title,
			page = pageLabel(def, 1),
			body = longestPageText(def),
		}
		local layout = TrialLayout.compute(W, H, panelOpen, touchMode, panelContent)
		setRect(bar, layout.bar)
		setRect(timerLabel, layout.timer)
		setRect(healthBox, layout.health)
		setRect(waveLabel, layout.wave)
		setRect(marksLabel, layout.marks)
		setRect(flaresLabel, layout.flares)
		setRect(readBtn, layout.readBtn)
		setRect(panel, layout.panel)
		panel.Visible = panelOpen
		readBtn.Text = if panelOpen then Hud.FoldWindow else Hud.ReadWindow
		-- Header: the title and the page label share one row when they fit;
		-- otherwise the page label drops under the title, right aligned. The
		-- body starts below the gold rule either way.
		panelTitle.TextSize = if W < 520 then 9 else 10
		if layout.panelTwoLine then
			panelTitle.Size = UDim2.new(1, -16, 0, 14)
			panelPage.Position = UDim2.new(1, -(8 + layout.panelPageW), 0, 17)
		else
			panelTitle.Size = UDim2.new(1, -(16 + layout.panelPageW + 6), 0, 14)
			panelPage.Position = UDim2.new(1, -(8 + layout.panelPageW), 0, 5)
		end
		panelPage.Size = UDim2.fromOffset(layout.panelPageW, 14)
		goldRule.Position = UDim2.fromOffset(8, layout.panelBodyTop - 4)
		panelBody.Position = UDim2.fromOffset(8, layout.panelBodyTop)
		panelBody.Size = UDim2.new(1, -16, 1, -(layout.panelBodyTop + 4))
		setRect(kioskBtn, layout.kioskBtn)
		setRect(searchBtn, layout.searchBtn)
		setRect(strikeBtn, layout.strikeBtn)
		setRect(flareBtn, layout.flareBtn)
		setRect(bandageBtn, layout.bandageBtn)
		setRect(dodgeBtn, layout.dodgeBtn)
		-- Pack panel: right side, clear of the top bar; USE and CLOSE share its foot.
		local invW = math.min(300, W - 24)
		local invH = 158
		local invX = W - invW - 12
		local invY = 56
		if touchMode then
			-- Touch: the pack panel sits directly above the PACK button and ends
			-- clear of it, so CLOSE PACK is never under the panel (round 6).
			invH = math.clamp(layout.packBtn.y - 53, 120, 158)
			invY = math.max(6, layout.packBtn.y - 5 - invH)
		end
		local packRect = { x = invX, y = invY, w = invW, h = invH }
		invPanelRect = packRect
		invRowsW = invW - 24
		if not invOpen and not invClosing then
			setRect(invPanel, packRect)
		end
		if touchMode then
			-- Round 19 phone pass: USE and CLOSE are thumb targets, 44 px high.
			setRect(invUse, { x = invW - 104, y = invH - 50, w = 96, h = 44 })
			setRect(invClose, { x = 8, y = invH - 50, w = 88, h = 44 })
			invRows.Size = UDim2.new(1, -16, 1, -82)
		else
			setRect(invUse, { x = invW - 84, y = invH - 28, w = 76, h = 22 })
			setRect(invClose, { x = 8, y = invH - 28, w = 72, h = 22 })
			invRows.Size = UDim2.new(1, -16, 1, -60)
		end
		-- Key hints sit one clear row above the bottom buttons (button top is
		-- H - 46) and above the quiet notice band (H - 70 to H - 56), so nothing
		-- covers them: not KIOSK and SEARCH at the left, not the quiet line.
		setRect(hintLabel, { x = 148, y = H - 88, w = math.max(80, W - 300), h = 16 })
		if touchMode then
			setRect(packBtn, layout.packBtn)
		end
		if touchMode and movePad and moveKnob then
			setRect(movePad, layout.movePad)
			movePadRect = layout.movePad
			moveKnobRect = layout.moveKnob
			moveKnob.Size = UDim2.fromOffset(layout.moveKnob.w, layout.moveKnob.h)
			setKnobLocal(
				math.floor((layout.movePad.w - layout.moveKnob.w) / 2),
				math.floor((layout.movePad.h - layout.moveKnob.h) / 2)
			)
			if pauseButton then
				setRect(pauseButton, layout.pauseBtn)
			end
		end
		modalRect = layout.window
		setRect(modal, layout.window)
		-- Toast sits right of the scenario column under the top bar.
		local toastRect = TrialLayout.toastRect(W, H, panelOpen, touchMode, panelContent)
		setRect(toast, toastRect)
		-- Round 20: the aftermath choice buttons are 44 px tall and shrink together
		-- on a narrow screen, so neither ever runs off the edge.
		local beatW = math.min(396, W - 24)
		beatChoices.Size = UDim2.fromOffset(beatW, 44)
		beatAccept.Size = UDim2.fromOffset(math.floor((beatW - 8) / 2), 44)
		beatDecline.Size = UDim2.fromOffset(math.floor((beatW - 8) / 2), 44)
	end

	refresh = function()
		timerLabel.Text = TrialLogic.formatClock(
			if snapshot.active and snapshot.endsAt > 0
				then math.max(0, snapshot.endsAt - workspace:GetServerTimeNow())
				else snapshot.secondsLeft
		)
		local ratio = math.clamp(snapshot.health / math.max(1, snapshot.maxHealth), 0, 1)
		healthFill.Size = UDim2.new(ratio, -4 * ratio, 1, -4)
		if ratio > ghostRatio then
			ghostRatio = ratio
			healthGhost.Size = UDim2.new(ghostRatio, -4 * ghostRatio, 1, -4)
		end
		healthFill.BackgroundColor3 = if ratio > 0.6 then Palette.Good elseif ratio > 0.3 then GOLD else ERROR_RED
		-- Round 104: the Cold turns the health frame cold blue while it drains.
		local coldNow = snapshot.coldDrain == true
		healthStroke.Color = if coldNow then Color3.fromRGB(126, 176, 255) else STROKE
		healthStroke.Transparency = if coldNow then 0.05 else 0.6
		healthLabel.Text = fill(Hud.Hp, { value = snapshot.health })
		healthLabel.TextColor3 = if coldNow then Color3.fromRGB(176, 214, 255) else Palette.Paper
		waveLabel.Text = fill(Hud.Wave, { wave = snapshot.wave, total = snapshot.waveCount })
		-- Round 45: the Marks counter pops once when it grows (search, clear,
		-- Patron), so gains are noticed without a fly-to animation.
		if snapshot.marks > lastMarks then
			marksLabel.TextSize = 14
			UIKit.tween(marksLabel, 0.25, { TextSize = 11 }, Enum.EasingStyle.Quad)
		end
		lastMarks = snapshot.marks
		marksLabel.Text = fill(Hud.Marks, { marks = snapshot.marks })
		marksLabel.TextColor3 = if snapshot.marks >= def.Kiosk.Bandage.price then CYAN else GOLD
		flaresLabel.Text = fill(Hud.Flares, { flares = snapshot.flares })
		flaresLabel.TextColor3 = if snapshot.flares > 0 then CYAN else SOFT
		flareBtn.Text = fill(Hud.Flares, { flares = snapshot.flares })
		flareBtn.TextColor3 = if snapshot.flares > 0 then CYAN else SOFT
		-- Total bandages: the saved Tin Bandage plus any found under the seats this run.
		local bandageTotal = snapshot.bandage + (snapshot.foundBandages or 0)
		bandageBtn.Text = fill(Hud.Bandage, { bandage = bandageTotal })
		bandageBtn.TextColor3 = if bandageTotal > 0 and snapshot.health < snapshot.maxHealth then Palette.Good else SOFT
		-- Search only exists in the train (Trial One).
		searchBtn.Visible = (snapshot.trialId or "trial-one") ~= "trial-two"
		-- Pack (inventory): rows come from the snapshot only.
		local inTrial = snapshot.phase == "Active" or snapshot.phase == "Clear" or snapshot.phase == "Fail"
		local invBandages = snapshot.bandage + (snapshot.foundBandages or 0)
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
		addRow(fill(Hud.InvBandageRow, { count = invBandages }), "x" .. invBandages, Palette.Good, "bandage")
		addRow(fill(Hud.InvFlaresRow, { count = snapshot.flares }), "x" .. snapshot.flares, CYAN, "flare")
		if snapshot.hasHook == true then
			addRow(Hud.InvHookRow, "x1", Palette.Paper, "other")
		end
		if snapshot.ironBaton == true then
			addRow(Hud.InvIronRow, "x1", GOLD, "other")
		end
		if snapshot.signalFlare == true then
			addRow(Hud.InvSignalRow, "x1", CYAN, "other")
		end
		addRow(fill(Hud.InvMarksRow, { marks = snapshot.marks }), tostring(snapshot.marks), GOLD, "other")
		local sigParts = { tostring(invRowsW) }
		for _, r in rows do
			table.insert(sigParts, r.label .. "|" .. r.count)
		end
		local sig = table.concat(sigParts, "~")
		if sig ~= invSig then
			invSig = sig
			for _, child in invRows:GetChildren() do
				child:Destroy()
			end
			local rowW = math.max(120, invRowsW - 6)
			selectedRow = nil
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
				row.Parent = invRows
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
					local lit = on or selectedRow == row
					row.BackgroundColor3 = if lit then HOVER_ROW else GLASS_DARK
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
						selectedRow = row
						hilite(true)
						-- Round 45: selection drives USE, so refresh its label.
						refresh()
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
		local canHeal = invBandages > 0 and snapshot.health < snapshot.maxHealth
		local canFlare = snapshot.flares > 0
		invUse.Visible = canHeal or canFlare
		local selectedKind = if selectedRow then selectedRow:GetAttribute("Kind") else nil
		invUse.Text = if selectedKind == "flare" and canFlare
			then Hud.InventoryUseFlare
			elseif canHeal then Hud.InventoryUseBandage
			else Hud.InventoryUseFlare
		packBtn.Visible = touchMode and inTrial and snapshot.phase == "Active"
		packBtn.Text = if invOpen then Hud.InventoryClose else Hud.Pack
		dodgeBtn.Visible = touchMode and inTrial and snapshot.phase == "Active"
		-- Round 8: the pack slides and scales in, and slides out before it hides.
		local visibleNow = sessionShown and (invOpen or invClosing)
		if invOpen and invClosing then
			-- Reopened mid slide-out: cancel the close and replay the open beat.
			invClosing = false
			invShown = false
		end
		if invOpen and not invShown then
			invShown = true
			invPanel.Visible = true
			if invPanelRect then
				-- Round 29/56: the pack panel rises into place on one eased slide.
				-- Round 56 adds a small Back overshoot (2 px past the rest line, settled
				-- inside the same 0.3 s) so the panel lands with weight, not a snap.
				invPanel.Position = UDim2.fromOffset(invPanelRect.x, invPanelRect.y + 16)
				invPanel.Size = UDim2.fromOffset(invPanelRect.w, invPanelRect.h)
				Ease.tween(
					invPanel,
					0.3,
					{ Position = UDim2.fromOffset(invPanelRect.x, invPanelRect.y) },
					"back",
					"out"
				)
			end
			-- Round 45: one WindowOpen, at the seam hit inside startPackOpen.
			-- This used to play here as well, layering three UI sounds per open.
			startPackOpen()
		end
		if not invOpen and packConn then
			stopPackOpen()
		end
		if not invOpen and not invClosing then
			invShown = false
		end
		invPanel.Visible = visibleNow
		hintLabel.Visible = not touchMode and inTrial and snapshot.phase == "Active"
		timerLabel.TextColor3 = if snapshot.active and snapshot.secondsLeft <= def.Clock.WarningSeconds
			then GOLD
			else CYAN
		toast.Visible = toastLine ~= "" and os.clock() < toastUntil
		toast.Text = toastLine
		-- Round 21: one read only attribute with the live card state, so a replay
		-- can be read straight from the client: trial, phase, beat kind, the four
		-- beat flags, the Patron fields and the character count of the first
		-- line of the open win card (the trial text in use).
		local firstLine = ""
		if modal.Visible and snapshot.phase == "Clear" then
			local list = modal:FindFirstChild("Content")
			local body = if list then list:FindFirstChild("Line") else nil
			if body and body:IsA("TextLabel") then
				firstLine = body.Text
			end
		end
		local hudState = table.concat({
			trialNow,
			tostring(snapshot.phase),
			if beatKind == "" then "-" else beatKind,
			if beatSeen then "seen" else "-",
			if beatPatronShown then "patron" else "-",
			if beatFavorShown then "favor" else "-",
			if beatOutcomeShown then "outcome" else "-",
			tostring(snapshot.patronDone == true),
			snapshot.patronChosen or "",
			firstLine,
		}, "|")
		if hudState ~= hudStateNow then
			hudStateNow = hudState
			localPlayer:SetAttribute("HudState", hudState)
		end
		if touchMode and pauseButton then
			-- Shared run: no pause button at all.
			pauseButton.Visible = snapshot.canPause == true and snapshot.phase == "Active"
		end
		-- A phase change closes the live-play panels so they cannot sit on the card.
		if snapshot.phase ~= phaseNow then
			phaseNow = snapshot.phase
			if phaseNow ~= "Active" then
				kioskOpen = false
				invOpen = false
				invClosing = false
				invShown = false
				stopPackOpen()
				modalSignature = ""
			end
			if phaseNow == "Active" then
				-- Retry: fade back in from the black wash. The arrival fade owns the wash.
				if not arrivalOn and wash.Visible and wash.BackgroundTransparency < 1 then
					fadeFrom(BLACK, 1 - wash.BackgroundTransparency, 0.4)
				end
			elseif phaseNow == "Clear" then
				-- Clear -> win: a short gold wash with a low whoosh, then the card.
				fadeFrom(GOLD, 0.5, 0.5)
				AudioDirector.play("CUT_SFX_Dive", { Volume = 0.55, Pitch = 0.82 })
				local gain = TrialLogic.clearReward(snapshot.trialId, true)
				if typeof(snapshot.reward) == "number" and snapshot.reward > 0 then
					gain = snapshot.reward
				end
				local stage = snapshot.aftermathStage or ""
				if def.Clear.AftermathTitle ~= nil and stage == "notice" and not beatSeen then
					beatSeen = true
					openBeat(gain)
				elseif stage == "patron" and not beatPatronShown then
					beatPatronShown = true
					openPatronBeat()
				elseif
					(stage == "favor" or stage == "carry" or stage == "ledger" or stage == "close")
					and def.Clear.AftermathFavorTitle ~= nil
					and not beatFavorShown
				then
					beatFavorShown = true
					openStageBeat(stage, snapshot.aftermathGain or 0, snapshot.aftermathPlain)
				end
			elseif phaseNow == "Fail" then
				fadeFrom(BLACK, 0.55, 0.45)
			end
		end
		-- Round 18: the Patron choice lands. Print the result line once, then fold.
		if beatOpen and beatKind == "patron" and not beatPatronDone and snapshot.aftermathDone then
			beatPatronDone = true
			closePatronBeat(snapshot.aftermathChoice or "", snapshot.aftermathGain or 0)
		end
		-- Round 19: the Trial Two Patron choice lands on one card each way.
		-- Round 53: a late join has no Patron Call (patronChosen is empty), so no
		-- outcome beat opens for it.
		if snapshot.phase ~= "Clear" or (snapshot.trialId or "") ~= "trial-two" then
			beatOutcomeShown = false
		elseif
			snapshot.patronDone
			and (snapshot.patronChosen or "") ~= ""
			and not beatOutcomeShown
			and not beatOpen
		then
			beatOutcomeShown = true
			openOutcomeBeat(snapshot.patronChosen or "none")
		end
		rebuildModal()
		-- Round 7: while a modal or the pack panel is open, the top bar, the
		-- scenario card and the toast step out of the way, so nothing ghosts
		-- through the panel or sits half hidden behind its edge.
		local overlay = modal.Visible or invPanel.Visible
		bar.Visible = not overlay
		panel.Visible = panelOpen and not overlay
		if overlay then
			toast.Visible = false
		end
		-- Round 18: the toast strip and the quiet line never draw over the
		-- reward aftermath card; the attribute tells FlowController.
		if beatOpen then
			toast.Visible = false
		end
		if localPlayer:GetAttribute("AftermathBeatOpen") ~= beatOpen then
			localPlayer:SetAttribute("AftermathBeatOpen", beatOpen)
		end
		if touchMode then
			if touchLayer then
				touchLayer.GroupTransparency = if overlay then 1 else 1 - TrialLayout.touchControlAlpha(snapshot.phase)
			end
			local blockedNow = modal.Visible
			if blockedNow and not controlsBlocked then
				resetTouchInput()
			end
			controlsBlocked = blockedNow
		end
	end

	-- Wave and warning lines are drawn by the wave banner, not the toast strip.
	local function isBannerLine(line: string): boolean
		if line == "" then
			return false
		end
		local lines: any = def.Lines
		return line == lines.Wave1
			or line == lines.Wave2
			or line == lines.Wave3
			or line == lines.Wave4
			or line == lines.FinalWarning
	end

	local view: View = {
		show = function(_self: View)
			sessionShown = true
			gui.Enabled = true
			-- Round 8: the trial opens out of a short black wash, so the cut from
			-- the cutscene (or a retry) is a fade, not a cut.
			-- Round 16: fixed 0.55 s from a fixed signal (HUD shown, cutscene gone).
			arriveFade()
		end,
		hide = function(_self: View)
			gui.Enabled = false
			washSeq += 1
			wash.Visible = false
			wash.BackgroundTransparency = 1
			beatSeq += 1
			beatOpen = false
			beatKind = ""
			beatPatronDone = false
			beatFavorShown = false
			beatOutcomeShown = false
			beat.Visible = false
			beatChoices.Visible = false
			beatName.Visible = false
			beatNote.Visible = false
			toast.Visible = false
			toastLine = ""
			kioskOpen = false
			invOpen = false
			invClosing = false
			invShown = false
			stopPackOpen()
			invPanel.Visible = false
			packBtn.Visible = false
			dodgeBtn.Visible = false
			hintLabel.Visible = false
			controlsBlocked = false
			resetTouchInput()
			modalSignature = ""
			lastEventId = 0
			declinePlayed = false
			clearModal()
			modal.Visible = false
			modal.Active = false
			localPlayer:SetAttribute("TrialCardOpen", false)
			localPlayer:SetAttribute("AftermathBeatOpen", false)
			resetDeclineVisuals()
		end,
		say = function(_self: View, line: string)
			if line ~= "" then
				toastLine = line
				toastUntil = os.clock() + 4.2
				toast.Text = line
				toast.Visible = not beatOpen
				SoundHooks.play(TrialData.Sounds.Toast, 0.6)
			end
		end,
		apply = function(_self: View, nextSnapshot: Net.TrialSnapshot)
			-- Round 21: the trial id decides the card text and the beats. A HUD is
			-- created for trial one, so the old check against the default snapshot
			-- missed the first snapshot of a replay and kept the last trial's def.
			local trialId = nextSnapshot.trialId or "trial-one"
			local switched = trialId ~= trialNow
			snapshot = nextSnapshot
			if switched then
				trialNow = trialId
				def = TrialData.getTrial(trialId)
				Hud = def.Hud
				page = 1
				kioskOpen = false
				modalSignature = ""
				declinePlayed = false
				-- Every beat flag and the open beat are trial scoped: reset them so
				-- the replay shows its own beats in order.
				beatSeq += 1
				beatOpen = false
				beatKind = ""
				beatSeen = false
				beatPatronShown = false
				beatPatronDone = false
				beatFavorShown = false
				beatOutcomeShown = false
				beat.Visible = false
				beatChoices.Visible = false
				beatName.Visible = false
				beatNote.Visible = false
				localPlayer:SetAttribute("AftermathBeatOpen", false)
				panelTitle.Text = def.Window.Title
				panelBody.Text = pageText(def, page)
				panelPage.Text = pageLabel(def, page)
				relayout()
				readBtn.Text = if panelOpen then Hud.FoldWindow else Hud.ReadWindow
				kioskBtn.Text = Hud.Kiosk
				-- Trial Two has no search spots: keep the label a string, never nil.
				searchBtn.Text = Hud.Search or ""
				hintLabel.Text = Hud.KeyHints or ""
				if pauseButton then
					pauseButton.Text = Hud.Pause
				end
			end
			if nextSnapshot.eventId ~= lastEventId then
				lastEventId = nextSnapshot.eventId
				if isBannerLine(nextSnapshot.line) and nextSnapshot.event ~= TrialData.Events.Hidden then
					-- The wave banner shows the wave and warning lines. The toast
					-- strip stays clear so the two never overlap under the top bar.
					-- Round 53: the hidden banner draws its own line, so the Wave 3
					-- line comes up as the toast (the Warden is named there).
					toastLine = ""
					toastUntil = 0
				elseif nextSnapshot.line ~= "" then
					toastLine = nextSnapshot.line
					toastUntil = os.clock() + 4.2
					-- Round 19: the kiosk Brass Flare purchase gets its own short card.
					if
						nextSnapshot.event == TrialData.Events.Buy
						and (nextSnapshot.trialId or "trial-one") == "trial-two"
						and nextSnapshot.line == def.Lines.BuySignal
					then
						openBrassBeat()
					end
				else
					toastUntil = os.clock() + 4.2
				end
			end
			refresh()
		end,
		togglePanel = function(_self: View)
			panelOpen = not panelOpen
			SoundHooks.play(TrialData.Sounds.Click, 0.5)
			relayout()
		end,
		toggleInventory = function(_self: View)
			-- The pack is a live-play panel: it never opens on the fail or clear card.
			if phaseNow ~= "Active" or controlsBlocked then
				return
			end
			if invOpen then
				closePack()
			else
				invOpen = true
				SoundHooks.play(TrialData.Sounds.Click, 0.5)
				refresh()
			end
		end,
		toggleKiosk = function(_self: View)
			-- The kiosk never opens behind the fail or clear card.
			if phaseNow ~= "Active" or controlsBlocked then
				return
			end
			kioskOpen = not kioskOpen
			modalSignature = ""
			SoundHooks.play(TrialData.Sounds.Click, 0.5)
			if kioskOpen then
				-- Kiosk lid: the metal lever clunk as the stall opens.
				SoundHooks.play(TrialData.Sounds.Interact, 0.6)
			end
			refresh()
		end,
		destroy = function(_self: View)
			stopPackOpen()
			localPlayer:SetAttribute("TrialCardOpen", false)
			-- Every signal this HUD owns is released, so nothing fires after it is gone.
			for _, connection in connections do
				connection:Disconnect()
			end
			table.clear(connections)
			gui:Destroy()
		end,
	}

	if touchMode then
		local function localPoint(input: InputObject): Vector2
			local origin = root.AbsolutePosition
			local pos = input.Position
			return Vector2.new(pos.X - origin.X, pos.Y - origin.Y)
		end

		-- Left thumb drive: starts inside the resting ring and follows the push.
		-- A second finger on the right half can drag the camera at the same time;
		-- a tap on Swing or Flare is handled by its TextButton and leaves the drag alive.
		table.insert(
			connections,
			UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
				if gui.Parent == nil or not gui.Enabled or gameProcessed then
					return
				end
				if input.UserInputType ~= Enum.UserInputType.Touch then
					return
				end
				if snapshot.phase ~= "Active" or controlsBlocked then
					return
				end
				local pos = localPoint(input)
				local padRect = movePadRect
				-- Forgiving thumb zone: a touch in the lower-left corner around the
				-- ring starts the walk, so a thumb that misses the ring by a few
				-- pixels still moves the Bearer.
				local slop = MOVE_PAD_SLOP
				if
					padRect
					and moveTouchId == nil
					and pos.X >= padRect.x - slop
					and pos.X <= padRect.x + padRect.w + slop
					and pos.Y >= padRect.y - slop
					and pos.Y <= padRect.y + padRect.h + slop
				then
					moveTouchId = input
					updateTouchMove(pos)
				elseif lookTouchId == nil and pos.X >= root.AbsoluteSize.X * 0.5 then
					lookTouchId = input
					lookLast = pos
				end
			end)
		)

		table.insert(
			connections,
			UserInputService.InputChanged:Connect(function(input: InputObject, _gameProcessed: boolean)
				if gui.Parent == nil or not gui.Enabled then
					return
				end
				if input.UserInputType ~= Enum.UserInputType.Touch then
					return
				end
				if input == moveTouchId then
					updateTouchMove(localPoint(input))
				elseif input == lookTouchId then
					if snapshot.phase ~= "Active" or controlsBlocked then
						lookTouchId = nil
						return
					end
					local pos = localPoint(input)
					local delta = pos - lookLast
					lookLast = pos
					if touchCallbacks then
						touchCallbacks.look(delta)
					end
				end
			end)
		)

		table.insert(
			connections,
			UserInputService.InputEnded:Connect(function(input: InputObject)
				if input == moveTouchId then
					moveTouchId = nil
					if touchCallbacks then
						touchCallbacks.move(Vector2.zero)
					end
					if movePadRect and moveKnobRect then
						setKnobLocal(
							math.floor((movePadRect.w - moveKnobRect.w) / 2),
							math.floor((movePadRect.h - moveKnobRect.h) / 2)
						)
					end
				elseif input == lookTouchId then
					lookTouchId = nil
				end
			end)
		)
	end

	root:GetPropertyChangedSignal("AbsoluteSize"):Connect(relayout)
	relayout()
	-- Message sound on first open, like the gold window unfolding.
	SoundHooks.play(TrialData.Sounds.WindowOpen, 0.6)
	table.insert(
		connections,
		RunService.RenderStepped:Connect(function()
			if gui.Parent == nil then
				return
			end
			if snapshot.active and snapshot.endsAt > 0 then
				-- Round 45: the clock text changes once a second; do not rebuild
				-- and reassign it every frame.
				local left = math.max(0, snapshot.endsAt - workspace:GetServerTimeNow())
				local whole = math.ceil(left)
				if whole ~= lastTimerSecond then
					lastTimerSecond = whole
					timerLabel.Text = TrialLogic.formatClock(left)
				end
				if snapshot.secondsLeft <= def.Clock.WarningSeconds then
					timerLabel.TextColor3 = GOLD
				end
			end
			local ratioNow = math.clamp(snapshot.health / math.max(1, snapshot.maxHealth), 0, 1)
			if ghostRatio > ratioNow then
				ghostRatio = math.max(ratioNow, ghostRatio - 0.0035)
				healthGhost.Size = UDim2.new(ghostRatio, -4 * ghostRatio, 1, -4)
			end
			if toast.Visible and (os.clock() >= toastUntil or beatOpen) then
				toast.Visible = false
			end
		end)
	)
	refresh()
	return view
end

return TrialHud
