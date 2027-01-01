--!strict
--[[
	Core.luau (client/Trial/Hud)
	Section of TrialHud moved from client/Trial/TrialHud.luau. Same layout and behaviour.
--]]
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Stats = require(Shared:WaitForChild("Stats"))
local TrialData = require(Shared:WaitForChild("TrialData"))
local TextData = require(Shared:WaitForChild("TextData"))
local Palette = require(Shared:WaitForChild("Palette"))

local Core = {}

function Core.build(V: any)
	V.localPlayer = Players.LocalPlayer
	V.playerGui = V.localPlayer:WaitForChild("PlayerGui")
	-- Round 21: per instance card state. trialNow is the trial id this HUD is
	-- drawing, so the first snapshot of a replay always applies its own def and
	-- text, and a new trial clears every beat flag from the one before.
	V.def = TrialData.TrialOne
	V.Hud = TextData.Trial.Hud
	V.trialNow = ""
	V.hudStateNow = ""

	V.gui = Instance.new("ScreenGui")
	V.gui.Name = "TrialGui"
	V.gui.ResetOnSpawn = false
	V.gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	V.gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	V.gui.IgnoreGuiInset = false
	-- Hidden until the server starts the trial, so the cutscene and menu stay clean.
	V.gui.Enabled = false
	V.gui.Parent = V.playerGui

	V.root = Instance.new("Frame")
	V.root.Name = "Safe"
	V.root.BackgroundTransparency = 1
	V.root.BorderSizePixel = 0
	V.root.Size = UDim2.fromScale(1, 1)
	V.root.Parent = V.gui

	V.snapshot = {
		active = false,
		trialId = "trial-one",
		phase = "Idle",
		paused = false,
		canPause = false,
		secondsLeft = TrialData.Clock.Seconds,
		endsAt = 0,
		health = TrialData.Health.Max,
		maxHealth = TrialData.Health.Max,
		-- Round 121 ST-01: server-owned trial numbers, base values until the first snapshot.
		walkSpeed = Stats.BaseWalkSpeed,
		dodgeCooldown = Stats.BaseDodgeCooldown,
		bandageTime = Stats.BaseBandageTime,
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
		-- Round 122 GFT-01: server-owned Charge, Patron pick and gift state.
		charge = 0,
		patronPick = "none",
		giftId = "",
		giftCost = 0,
		giftCooldown = 0,
		giftCooldownUntil = 0,
		ringId = 0,
		ringX = 0,
		ringY = 0,
		ringZ = 0,
		ringRadius = 0,
		ringEndsAt = 0,
		-- Round 123 GFT-01 part 2: defaults for every remaining gift's state.
		ultimateUsed = false,
		markId = -1,
		markHits = 0,
		markX = 0,
		markY = 0,
		markZ = 0,
		compoundStacks = 0,
		compoundBonus = 0,
		decoyId = 0,
		decoyX = 0,
		decoyY = 0,
		decoyZ = 0,
		decoyEndsAt = 0,
		dustId = 0,
		dustX = 0,
		dustY = 0,
		dustZ = 0,
		dustRadius = 0,
		dustEndsAt = 0,
		repeatId = 0,
		repeatX = 0,
		repeatY = 0,
		repeatZ = 0,
		repeatDamage = 0,
		laneId = 0,
		laneX = 0,
		laneY = 0,
		laneZ = 0,
		laneDirX = 0,
		laneDirZ = -1,
		laneLength = 0,
		laneHalfWidth = 0,
		giftPassive = "",
		castGiftId = "",
		eventId = 0,
		event = "",
		line = "",
	}
	V.lastEventId = 0
	-- Round 13: the scenario card starts folded. Open, it covered the left third
	-- of the frame for the whole first seconds of Trial One. READ WINDOW opens it.
	V.panelOpen = false
	V.page = 1
	V.kioskOpen = false
	-- Round 9: the last row the player pressed stays selected with a gold edge
	-- until another row is pressed or the panel closes.
	V.selectedRow = nil
	V.HOVER_ROW = Palette.Enamel
	V.toastLine = ""
	V.toastUntil = 0
	V.lastTimerSecond = -1
	V.lastMarks = 0
	V.modalSignature = ""
	-- Round 117 INP-01: device glyphs, HUD hint line and gamepad focus state.
	V.inputDevice = "keyboard"
	V.hintLine = V.Hud.KeyHints or ""
	V.modalFocusButton = nil
	V.focusRing = nil
end

return Core
