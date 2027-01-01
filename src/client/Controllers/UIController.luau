--!strict
--[[
	UIController.luau
	Builds the HUD and the settings panel, and keeps them in sync with the
	server. This is the reference use of UIKit and ScreenManager.

	HUD reads shared state from Workspace attributes:
	  LoopPhase, LoopPhaseEndsAt, LoopRound
	and talks to the server only through remotes in shared/Net.luau.
--]]

local UserInputService = game:GetService("UserInputService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local InputMap = require(Shared:WaitForChild("InputMap"))
local Net = require(Shared:WaitForChild("Net"))
local Palette = require(Shared:WaitForChild("Palette"))
local SettingsSchema = require(Shared:WaitForChild("Settings"))
local Theme = require(Shared:WaitForChild("Theme"))
local TextData = require(Shared:WaitForChild("TextData"))
local Ui = TextData.Ui
local MenuText = TextData.Menu.Settings

local function fill(template: string, values: { [string]: string | number }): string
	return (
		string.gsub(template, "{(%w+)}", function(key: string): string
			local value = values[key]
			return if value ~= nil then tostring(value) else "{" .. key .. "}"
		end)
	)
end

local UIKit = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UIKit"))
local ScreenManager = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("ScreenManager"))
local SoundHooks = require(script.Parent.Parent:WaitForChild("Audio"):WaitForChild("SoundHooks"))

local UIController = {}

local screens = ScreenManager.new()
local settings: { [string]: any } = table.clone(SettingsSchema.Defaults)
local setters: { [string]: (any) -> () } = {}
local pendingPush: { [string]: any } = {}

local function deviceIsPhone(): boolean
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end
local pushTokens: { [string]: number } = {}
local fallbackMode = false

local hudChipPing: ((string, Color3?) -> ())?
local hudPhaseLabel: TextLabel? = nil
local hudTimerLabel: TextLabel? = nil
local hudProgress: ((number) -> ())?
local hudRoundLabel: TextLabel? = nil
local hudGuide: ((string) -> ())?
local hudRoot: CanvasGroup? = nil
local updatePingExternal: ((number?) -> ())? = nil

-- ------------------------------------------------------------ server sync

local function pushSetting(key: string, value: any)
	pendingPush[key] = value
	local token = (pushTokens[key] or 0) + 1
	pushTokens[key] = token
	task.delay(0.2, function()
		if pushTokens[key] ~= token then
			return -- a newer value is queued
		end
		local queued = pendingPush[key]
		if queued == nil then
			return
		end
		pendingPush[key] = nil
		local ok, accepted = pcall(function()
			return Net.SetSetting:InvokeServer(key, queued)
		end)
		if not ok or not accepted then
			if hudGuide then
				hudGuide(Ui.GuideSaveFailed)
			end
		elseif hudGuide then
			hudGuide(if fallbackMode then Ui.GuideSessionOnly else Ui.GuideSaved)
		end
	end)
end

local function applySetting(key: string, value: any, fromServer: boolean)
	local ok, clean = SettingsSchema.sanitizeOne(key, value)
	if not ok or clean == nil then
		return
	end
	settings[key] = clean
	local setter = setters[key]
	if setter then
		setter(clean)
	end
	if key == "MusicVolume" or key == "SfxVolume" then
		SoundHooks.syncVolumesFrom(settings)
	end
	if key == "ReduceMotion" then
		UIKit.setReduceMotion(clean == true)
		screens:setReduceMotion(clean == true)
	end
	if key == "ShowHud" and hudRoot then
		hudRoot.Visible = clean == true
	end
	if key == "EffectsQuality" then
		local player = game:GetService("Players").LocalPlayer
		if player then
			player:SetAttribute("EffectsQuality", SettingsSchema.resolveEffectsQuality(clean, deviceIsPhone()))
		end
	end
	if not fromServer then
		pushSetting(key, clean)
	end
end

local sessionBanner: TextLabel? = nil

local function hideSessionBanner()
	if sessionBanner then
		sessionBanner.Visible = false
	end
end

local function showSessionBanner(text: string)
	local playerGui = game:GetService("Players").LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if playerGui == nil then
		return
	end
	if sessionBanner == nil or sessionBanner.Parent == nil then
		local gui = Instance.new("ScreenGui")
		gui.Name = "SessionNoticeGui"
		gui.ResetOnSpawn = false
		gui.DisplayOrder = 200
		gui.IgnoreGuiInset = true
		gui.Parent = playerGui
		local label = Instance.new("TextLabel")
		label.Name = "SessionNotice"
		label.AnchorPoint = Vector2.new(0.5, 0)
		label.Position = UDim2.new(0.5, 0, 0, 8)
		label.Size = UDim2.new(0.9, 0, 0, 34)
		label.BackgroundColor3 = Palette.Night
		label.BackgroundTransparency = 0.08
		label.BorderSizePixel = 0
		label.TextColor3 = Palette.Gold
		label.Font = Enum.Font.GothamBold
		label.TextSize = 13
		label.TextWrapped = true
		label.TextScaled = false
		label.ZIndex = 200
		label.Parent = gui
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, Theme.Radius.Panel)
		corner.Parent = label
		local stroke = Instance.new("UIStroke")
		stroke.Color = Palette.Gold
		stroke.Thickness = Theme.StrokeWidth
		stroke.Transparency = 0.25
		stroke.Parent = label
		sessionBanner = label
	end
	local banner = sessionBanner
	if banner == nil then
		return
	end
	banner.Text = text
	banner.Visible = true
end

local function showSessionReason(sessionOnly: unknown, reason: unknown)
	if sessionOnly ~= true then
		hideSessionBanner()
		return
	end
	if reason == "locked" then
		showSessionBanner(Ui.SessionBannerLocked)
	elseif reason == "save-failed" then
		showSessionBanner(Ui.SessionBannerRetry)
	else
		showSessionBanner(Ui.SessionBannerMemory)
	end
end

local function requestProfile()
	local ok, snapshot = pcall(function()
		return Net.RequestProfile:InvokeServer()
	end)
	if ok and snapshot then
		fallbackMode = snapshot.fallback
		for key, value in snapshot.settings do
			applySetting(key, value, true)
		end
		if hudChipPing then
			if fallbackMode then
				hudChipPing(Ui.DataMemory, Palette.Gold)
			else
				hudChipPing(Ui.DataSaved, Palette.Cold)
			end
		end
		if hudGuide then
			hudGuide(if fallbackMode then Ui.GuideNoApi else fill(Ui.GuideReady, { version = Config.Version }))
		end
		showSessionReason(fallbackMode, if fallbackMode then "memory" else nil)
	else
		warn("[UIController] Could not load profile; using local defaults")
		if hudGuide then
			hudGuide(Ui.GuideLoadFailed)
		end
	end
end

local function startPingLoop()
	task.spawn(function()
		while true do
			Net.Ping:FireServer(os.clock())
			task.wait(5)
		end
	end)
end

-- ------------------------------------------------------------ screen builders

local function buildHud(root: CanvasGroup)
	hudRoot = root

	-- Top-left: server + data + ping chips
	local left = Instance.new("Frame")
	left.Name = "Status"
	left.BackgroundTransparency = 1
	left.Size = UDim2.fromOffset(320, 28)
	left.Position = UDim2.fromOffset(14, 12)
	left.Parent = root

	local leftList = Instance.new("UIListLayout")
	leftList.FillDirection = Enum.FillDirection.Horizontal
	leftList.Padding = UDim.new(0, Theme.Gap.S)
	leftList.VerticalAlignment = Enum.VerticalAlignment.Center
	leftList.Parent = left

	UIKit.chip({ parent = left, text = fill(Ui.ServerChip, { version = Config.Version }), color = Palette.Gold })
	local _, setData = UIKit.chip({ parent = left, text = Ui.DataLoading, color = Palette.Cold })
	local _, setPing = UIKit.chip({ parent = left, text = Ui.PingNone, color = Palette.Cold })
	hudChipPing = setData
	local function updatePing(ms: number?)
		setPing(if ms then fill(Ui.PingMs, { ms = math.round(ms) }) else Ui.PingNone, Palette.Cold)
	end

	-- Top-centre: phase strip
	local strip = UIKit.panel({
		parent = root,
		name = "PhaseStrip",
		style = "ink",
		size = UDim2.fromOffset(330, 62),
		position = UDim2.new(0.5, 0, 0, 12),
		anchorPoint = Vector2.new(0.5, 0),
		zIndex = 3,
	})

	local phaseLabel = UIKit.label({
		parent = strip,
		name = "Phase",
		text = Ui.PhaseIdle,
		font = Theme.Font.Display,
		textSize = Theme.Size.Title,
		color = Palette.Gold,
		size = UDim2.new(1, -92, 0, 30),
		position = UDim2.fromOffset(14, 4),
		zIndex = 4,
	})
	hudPhaseLabel = phaseLabel

	local timerLabel = UIKit.label({
		parent = strip,
		name = "Timer",
		text = Ui.TimerZero,
		font = Theme.Font.Mono,
		textSize = Theme.Size.Title - 4,
		color = Palette.Cold,
		size = UDim2.fromOffset(78, 30),
		position = UDim2.new(1, -90, 0, 8),
		alignment = Enum.TextXAlignment.Right,
		zIndex = 4,
	})
	hudTimerLabel = timerLabel

	local roundLabel = UIKit.label({
		parent = strip,
		name = "Round",
		text = fill(Ui.Round, { round = 0 }),
		font = Theme.Font.Holo,
		textSize = Theme.Size.Small,
		color = Palette.Gold,
		size = UDim2.new(0, 180, 0, 14),
		position = UDim2.new(0, 14, 1, -17),
		zIndex = 4,
	})
	hudRoundLabel = roundLabel

	local _, setProgress = UIKit.progress({
		parent = strip,
		value = 0,
		size = UDim2.new(1, -28, 0, 5),
		position = UDim2.new(0, 14, 1, -7),
		color = Palette.Cold,
		zIndex = 4,
	})
	hudProgress = setProgress

	-- Top-right: settings button
	UIKit.button({
		parent = root,
		name = "SettingsButton",
		text = Ui.SettingsButton,
		variant = "secondary",
		size = UDim2.fromOffset(150, 36),
		position = UDim2.new(1, -14, 0, 12),
		anchorPoint = Vector2.new(1, 0),
		onActivated = function()
			screens:toggle("Settings")
		end,
	})

	-- Bottom-right: robot guide hologram panel
	local guidePanel = UIKit.panel({
		parent = root,
		name = "Guide",
		style = "holo",
		size = UDim2.fromOffset(300, 92),
		position = UDim2.new(1, -14, 1, -14),
		anchorPoint = Vector2.new(1, 1),
		zIndex = 3,
	})
	UIKit.padding(guidePanel, 12)

	UIKit.label({
		parent = guidePanel,
		text = Ui.GuideOnline,
		font = Theme.Font.Holo,
		textSize = Theme.Size.Small,
		color = Palette.Cold,
		size = UDim2.new(1, 0, 0, 16),
		zIndex = 4,
	})

	local guideText = UIKit.label({
		parent = guidePanel,
		text = Ui.GuideWarming,
		font = Theme.Font.Mono,
		textSize = Theme.Size.Mono,
		color = Palette.Gold,
		size = UDim2.new(1, 0, 1, -20),
		position = UDim2.fromOffset(0, 20),
		wrapped = true,
		zIndex = 4,
	})
	hudGuide = function(text: string)
		if guideText.Parent then
			guideText.Text = text
		end
	end

	-- Bottom-centre: system voice bar
	local _, say = UIKit.systemVoice(root, UDim2.new(0.5, 0, 1, -22), UDim2.new(0.46, 0, 0, 58))
	say(fill(Ui.SessionStart, { version = Config.Version }))

	-- The Pong handler reaches the HUD setter through this hook.
	updatePingExternal = updatePing
end

local function buildSettings(root: CanvasGroup)
	local panel = UIKit.panel({
		parent = root,
		name = "SettingsPanel",
		style = "paper",
		size = UDim2.fromScale(0.62, 0.82),
		shadow = true,
		zIndex = 12,
	})
	local sizeConstraint = Instance.new("UISizeConstraint")
	sizeConstraint.MaxSize = Vector2.new(680, 580)
	sizeConstraint.MinSize = Vector2.new(320, 380)
	sizeConstraint.Parent = panel

	UIKit.padding(panel, nil, 26, 22)

	UIKit.label({
		parent = panel,
		text = Ui.SettingsTitle,
		font = Theme.Font.Display,
		textSize = Theme.Size.Display,
		color = Palette.Gold,
		size = UDim2.new(1, -100, 0, 46),
		position = UDim2.fromOffset(0, 8),
		zIndex = 13,
	})

	UIKit.label({
		parent = panel,
		text = Ui.SettingsSubtitle,
		font = Theme.Font.Holo,
		textSize = Theme.Size.Small,
		color = Palette.Cold,
		size = UDim2.new(1, -100, 0, 16),
		position = UDim2.fromOffset(2, 50),
		zIndex = 13,
	})

	local closeButton = UIKit.button({
		parent = panel,
		name = "Close",
		text = Ui.CloseGlyph,
		variant = "primary",
		size = UDim2.fromOffset(40, 40),
		position = UDim2.new(1, 0, 0, 8),
		anchorPoint = Vector2.new(1, 0),
		onActivated = function()
			screens:hide("Settings")
		end,
	})
	closeButton.ZIndex = 13

	-- Scrollable body so small phones still reach every control.
	local scroller = Instance.new("ScrollingFrame")
	scroller.Name = "Body"
	scroller.BackgroundTransparency = 1
	scroller.BorderSizePixel = 0
	scroller.Position = UDim2.fromOffset(0, 86)
	scroller.Size = UDim2.new(1, 0, 1, -86)
	scroller.CanvasSize = UDim2.new(0, 0, 0, 0)
	scroller.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroller.ScrollBarThickness = 4
	scroller.ScrollBarImageColor3 = Palette.Enamel
	scroller.ZIndex = 13
	scroller.Parent = panel

	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, Theme.Gap.S)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = scroller

	local padding = Instance.new("UIPadding")
	padding.PaddingRight = UDim.new(0, 10)
	padding.Parent = scroller

	local function section(text: string, order: number)
		local label = UIKit.label({
			parent = scroller,
			text = text,
			font = Theme.Font.Heading,
			textSize = Theme.Size.Small,
			color = Palette.Cold,
			size = UDim2.new(1, 0, 0, 22),
			zIndex = 13,
		})
		label.LayoutOrder = order
	end

	section(Ui.SectionAudio, 1)
	local _, setMusic = UIKit.slider({
		parent = scroller,
		label = MenuText.Music,
		value = settings.MusicVolume :: number,
		layoutOrder = 2,
		onChanged = function(value: number)
			applySetting("MusicVolume", value, false)
		end,
	})
	setters.MusicVolume = function(value)
		setMusic(value :: number)
	end

	local _, setSfx = UIKit.slider({
		parent = scroller,
		label = MenuText.Effects,
		value = settings.SfxVolume :: number,
		layoutOrder = 3,
		onChanged = function(value: number)
			applySetting("SfxVolume", value, false)
		end,
	})
	setters.SfxVolume = function(value)
		setSfx(value :: number)
	end

	section(Ui.SectionDisplay, 4)
	local _, setEffectsQuality = UIKit.segmented({
		parent = scroller,
		label = MenuText.EffectsQuality,
		options = {
			{ value = "low", label = MenuText.QualityLow },
			{ value = "medium", label = MenuText.QualityMedium },
			{ value = "high", label = MenuText.QualityHigh },
		},
		value = SettingsSchema.resolveEffectsQuality(settings.EffectsQuality, deviceIsPhone()),
		layoutOrder = 5,
		onChanged = function(value: string)
			applySetting("EffectsQuality", value, false)
		end,
	})
	setters.EffectsQuality = function(value)
		setEffectsQuality(SettingsSchema.resolveEffectsQuality(value, deviceIsPhone()))
	end

	local _, setReduceMotion = UIKit.toggle({
		parent = scroller,
		label = MenuText.ReduceMotion,
		value = settings.ReduceMotion == true,
		layoutOrder = 6,
		onChanged = function(value: boolean)
			applySetting("ReduceMotion", value, false)
		end,
	})
	setters.ReduceMotion = function(value)
		setReduceMotion(value == true)
	end

	local _, setCameraKick = UIKit.toggle({
		parent = scroller,
		label = MenuText.CameraKick,
		value = settings.CameraKick == true,
		layoutOrder = 7,
		onChanged = function(value: boolean)
			applySetting("CameraKick", value, false)
		end,
	})
	setters.CameraKick = function(value)
		setCameraKick(value == true)
	end

	local _, setShowHud = UIKit.toggle({
		parent = scroller,
		label = MenuText.ShowHud,
		value = settings.ShowHud == true,
		layoutOrder = 8,
		onChanged = function(value: boolean)
			applySetting("ShowHud", value, false)
		end,
	})
	setters.ShowHud = function(value)
		setShowHud(value == true)
	end

	section(Ui.SectionActions, 9)
	local actions = Instance.new("Frame")
	actions.Name = "Actions"
	actions.BackgroundTransparency = 1
	actions.Size = UDim2.new(1, 0, 0, 48)
	actions.LayoutOrder = 10
	actions.ZIndex = 13
	actions.Parent = scroller

	local actionList = Instance.new("UIListLayout")
	actionList.FillDirection = Enum.FillDirection.Horizontal
	actionList.Padding = UDim.new(0, Theme.Gap.M)
	actionList.VerticalAlignment = Enum.VerticalAlignment.Center
	actionList.Parent = actions

	UIKit.button({
		parent = actions,
		name = "Reset",
		text = Ui.ResetDefaults,
		variant = "secondary",
		size = UDim2.fromOffset(170, Theme.TouchTarget),
		onActivated = function()
			for key, value in SettingsSchema.Defaults do
				applySetting(key, value, false)
			end
			UIKit.toast(screens.gui, Ui.DefaultsRestored, Palette.Enamel)
		end,
	})

	UIKit.button({
		parent = actions,
		name = "Done",
		text = Ui.Done,
		variant = "primary",
		size = UDim2.fromOffset(120, Theme.TouchTarget),
		onActivated = function()
			screens:hide("Settings")
		end,
	})
end

-- ------------------------------------------------------------ HUD update

local PHASE_COLORS: { [string]: Color3 } = {
	Idle = Palette.Gold,
	Intermission = Palette.Gold,
	Active = Palette.Danger,
	Results = Palette.Cold,
}

local function updateHud(_deltaTime: number)
	local phase = workspace:GetAttribute("LoopPhase")
	local endsAt = workspace:GetAttribute("LoopPhaseEndsAt")
	local round = workspace:GetAttribute("LoopRound")

	local phaseText = if typeof(phase) == "string" then string.upper(phase) else Ui.PhaseIdle
	if hudPhaseLabel then
		hudPhaseLabel.Text = phaseText
		hudPhaseLabel.TextColor3 = PHASE_COLORS[phaseText] or Palette.Gold
	end
	if hudRoundLabel then
		hudRoundLabel.Text = fill(Ui.Round, { round = if typeof(round) == "number" then round else 0 })
	end

	local remaining = 0
	if typeof(endsAt) == "number" and endsAt > 0 then
		remaining = math.max(0, endsAt - workspace:GetServerTimeNow())
	end
	if hudTimerLabel then
		local total = math.ceil(remaining)
		hudTimerLabel.Text = `{total // 60}:{string.format("%02d", total % 60)}`
	end
	if hudProgress then
		local duration = 0
		if phaseText == "INTERMISSION" then
			duration = Config.Loop.IntermissionSeconds
		elseif phaseText == "ACTIVE" then
			duration = Config.Loop.ActiveSeconds
		elseif phaseText == "RESULTS" then
			duration = Config.Loop.ResultsSeconds
		end
		hudProgress(if duration > 0 then 1 - remaining / duration else 0)
	end
end

-- ------------------------------------------------------------ lifecycle

function UIController.start()
	UIKit.setClickHook(function()
		SoundHooks.play("UI_Click", 0.6)
	end)
	UIKit.setHoverHook(function()
		SoundHooks.play("UI_Hover", 0.6)
	end)
	UIKit.setToastHook(function()
		SoundHooks.play("SFX_UI_Toast_01", 0.7)
	end)
	UIKit.setReduceMotion(settings.ReduceMotion == true)

	screens:add({
		name = "Hud",
		build = buildHud,
		onUpdate = updateHud,
	})
	screens:add({
		name = "Settings",
		modal = true,
		build = buildSettings,
	})

	screens:show("Hud", true)

	-- Global input: Settings stays on P (Config.Keybinds.Settings). Pack has its
	-- own key I in shared/InputMap, so P no longer opens anything in a trial.
	-- The hub HUD is hidden during a trial, so P works in the hub and menu.
	-- Gamepad Start opens Settings in the hub and menu (MenuUI owns the menu modal).
	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if gameProcessed then
			return
		end
		local flow = game:GetService("Players").LocalPlayer:GetAttribute("FlowState")
		if input.KeyCode == Config.Keybinds.Settings then
			if flow == "Playing" then
				return
			end
			screens:toggle("Settings")
		elseif InputMap.matchesUi("Menu", input.KeyCode.Name, "gamepad") and flow == "Hub" then
			screens:toggle("Settings")
		elseif input.KeyCode == Enum.KeyCode.Escape and screens:isOpen("Settings") then
			screens:hide("Settings")
		end
	end)

	-- One HUD per mode. The trial brings its own HUD (TrialGui); this hub and menu
	-- HUD (status chips, Settings button, GUIDE panel) hides while a trial runs so
	-- the two never draw over each other. A route change also closes Settings so
	-- it can never sit over the fail card, the clear card or the hub.
	do
		local player = game:GetService("Players").LocalPlayer
		local function onFlow()
			local playing = player:GetAttribute("FlowState") == "Playing"
			if playing then
				if screens:isOpen("Settings") then
					screens:hide("Settings")
				end
				screens:hide("Hud", true)
			else
				screens:show("Hud", true)
			end
		end
		player:GetAttributeChangedSignal("FlowState"):Connect(onFlow)
		onFlow()
	end

	Net.Pong.OnClientEvent:Connect(function(sentAt: unknown, _serverTime: unknown)
		if typeof(sentAt) ~= "number" then
			return
		end
		local rtt = (os.clock() - sentAt) * 1000
		if updatePingExternal then
			updatePingExternal(rtt)
		end
	end)

	Net.SettingChanged.OnClientEvent:Connect(function(key: unknown, value: unknown)
		if typeof(key) == "string" and typeof(value) ~= "nil" then
			applySetting(key, value :: any, true)
		end
	end)

	Net.SessionNotice.OnClientEvent:Connect(function(sessionOnly: unknown, reason: unknown)
		showSessionReason(sessionOnly, reason)
	end)

	Net.ServerHello.OnClientEvent:Connect(function(version: unknown, isFallback: unknown)
		fallbackMode = isFallback == true
		if hudGuide then
			hudGuide(if fallbackMode then Ui.GuideNoApi else fill(Ui.GuideReady, { version = tostring(version) }))
		end
		if hudChipPing then
			if fallbackMode then
				hudChipPing(Ui.DataMemory, Palette.Gold)
			else
				hudChipPing(Ui.DataSaved, Palette.Cold)
			end
		end
		showSessionReason(fallbackMode, if fallbackMode then "memory" else nil)
	end)

	task.spawn(requestProfile)
	startPingLoop()
end

return UIController
