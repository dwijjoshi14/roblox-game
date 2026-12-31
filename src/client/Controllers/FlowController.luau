--!strict
--[[
	FlowController.luau (client)
	Owns the first load and the flow after it.

	Flow:
	  1. Loading screen appears at once and does real work: preload its own instances
	     and fonts, wait for the server profile. The progress line follows that work.
	  2. When the work is done it sends BootDone, fades out, and opens the boot gate
	     for CutsceneController.
	  3. Server answers FlowState:
	       route "Cutscene" -> CutsceneController plays the opening (first join only)
	       route "Menu"     -> MenuController opens the menu over the 3D scene
	  4. After the cutscene the server writes the Trial One checkpoint and sends
	     TrialStart. The quiet line shows that Trial One is starting.
	  5. A menu choice returns a quiet line ("Resumed at your last checkpoint." or
	     "Progress is not saving right now. You can keep playing.").
--]]

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local TextService = game:GetService("TextService")
local UserInputService = game:GetService("UserInputService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Ease = require(Shared:WaitForChild("Ease"))
local MenuData = require(Shared:WaitForChild("MenuData"))
local Net = require(Shared:WaitForChild("Net"))
local Palette = require(Shared:WaitForChild("Palette"))
local Theme = require(Shared:WaitForChild("Theme"))
local TrialLayout = require(Shared:WaitForChild("TrialLayout"))

local LoadingScreen = require(script.Parent.Parent:WaitForChild("Menu"):WaitForChild("LoadingScreen"))
local MenuController = require(script.Parent.Parent:WaitForChild("Menu"):WaitForChild("MenuController"))
local TrialController = require(script.Parent.Parent:WaitForChild("Trial"):WaitForChild("TrialController"))

local FlowController = {}

local PHASE = MenuData.Loading.Phase

local booted = false
local bootEvent = Instance.new("BindableEvent")
local snapshot: Net.FlowSnapshot? = nil
local quietLabel: TextLabel? = nil
local quietSafe: Frame? = nil
local quietToken = 0
local QUIET_SIZE = 12

function FlowController.isBooted(): boolean
	return booted
end

function FlowController.getSnapshot(): Net.FlowSnapshot?
	return snapshot
end

-- CutsceneController yields here so the cutscene never starts under the loading screen.
function FlowController.waitForBoot()
	if booted then
		return
	end
	bootEvent.Event:Wait()
end

local function ensureQuietLine()
	if quietLabel and quietLabel.Parent then
		return
	end
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "FlowGui"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 60
	-- Full safe-area frame so the line sits in the same pixel space as the HUD.
	local safe = Instance.new("Frame")
	safe.Name = "Safe"
	safe.BackgroundTransparency = 1
	safe.BorderSizePixel = 0
	safe.Size = UDim2.fromScale(1, 1)
	safe.Parent = gui
	local label = Instance.new("TextLabel")
	label.Name = "Quiet"
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.zero
	label.Position = UDim2.fromOffset(0, 0)
	label.Size = UDim2.fromOffset(288, 14)
	label.FontFace = Theme.Font.Mono
	label.TextSize = QUIET_SIZE
	label.TextColor3 = Palette.Paper
	label.TextTransparency = 1
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.TextWrapped = false
	label.Text = ""
	label.Parent = safe
	gui.Parent = playerGui
	quietSafe = safe
	quietLabel = label
end

-- Place the quiet line where it covers no button: in the trial card band above its
-- buttons, or clear of the top and bottom controls when no card shows. The trial HUD
-- sets the TrialCardOpen attribute; the line follows it while it is on screen.
local function placeQuiet(message: string)
	local label = quietLabel
	local safe = quietSafe
	if not label or not safe then
		return
	end
	local size = safe.AbsoluteSize
	local W = math.max(320, size.X)
	local H = math.max(240, size.Y)
	local textW = TextService:GetTextSize(message, QUIET_SIZE, Enum.Font.RobotoMono, Vector2.new(10000, 100)).X
	local touch = TrialLayout.isTouch(UserInputService.TouchEnabled, UserInputService.KeyboardEnabled)
	local cardOpen = Players.LocalPlayer:GetAttribute("TrialCardOpen") == true
	-- Round 18: the reward aftermath card owns the screen while it is open, so
	-- the quiet line steps out instead of drawing over its choice buttons.
	label.Visible = Players.LocalPlayer:GetAttribute("AftermathBeatOpen") ~= true
	local r = TrialLayout.noticeRect(W, H, touch, cardOpen, textW)
	label.Position = UDim2.fromOffset(r.x, r.y)
	label.Size = UDim2.fromOffset(r.w, r.h)
	-- Long line on a narrow screen: shrink the text so the whole line stays
	-- inside its rect instead of spilling over the card and the buttons (round 6).
	label.TextSize = if textW > r.w then math.clamp(math.floor(QUIET_SIZE * r.w / textW), 8, QUIET_SIZE) else QUIET_SIZE
end

-- One quiet line for the player. Never a modal, never a click.
function FlowController.showQuiet(message: string)
	if message == "" then
		return
	end
	ensureQuietLine()
	if not quietLabel then
		return
	end
	quietToken += 1
	local mine = quietToken
	quietLabel.Text = message
	placeQuiet(message)
	Ease.tween(quietLabel, 0.25, { TextTransparency = 0 }, "quad", "out")
	task.spawn(function()
		local started = os.clock()
		while mine == quietToken and quietLabel and quietLabel.Parent and os.clock() - started < 5.4 do
			placeQuiet(message)
			task.wait(0.15)
		end
	end)
	task.delay(4.5, function()
		if mine ~= quietToken or not quietLabel then
			return
		end
		Ease.tween(quietLabel, 0.7, { TextTransparency = 1 }, "quad", "out")
	end)
end

-- Clear the quiet line at once. Used when the screen changes to the menu or
-- hub, so a trial line never sits on top of the menu.
function FlowController.clearQuiet()
	quietToken += 1
	if quietLabel then
		quietLabel.Text = ""
		quietLabel.TextTransparency = 1
	end
end

-- Round 22: the loading screen fades out to black, then the cutscene screen
-- takes over. A short black cover holds that gap so the world never flashes
-- between the two screens. It leaves the frame the cutscene screen exists, and
-- it never outlives a short guard when no cutscene starts.
local function holdBlackForCutscene()
	local playerGui = Players.LocalPlayer:FindFirstChild("PlayerGui")
	if not playerGui or playerGui:FindFirstChild("CutsceneHold") then
		return
	end
	local layer = Instance.new("ScreenGui")
	layer.Name = "CutsceneHold"
	layer.ResetOnSpawn = false
	layer.IgnoreGuiInset = true
	layer.DisplayOrder = 55
	local shade = Instance.new("Frame")
	shade.Name = "Shade"
	shade.Size = UDim2.fromScale(1, 1)
	shade.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
	shade.BorderSizePixel = 0
	shade.Active = true
	shade.Parent = layer
	layer.Parent = playerGui
	task.spawn(function()
		local started = os.clock()
		-- Round 45: a black hold that overstays a frame is invisible; one that
		-- leaves early is a world flash. Guard is generous, exit is on arrival.
		while layer.Parent ~= nil and os.clock() - started < 4 do
			if playerGui:FindFirstChild("CutsceneGui") ~= nil then
				break
			end
			task.wait()
		end
		if layer.Parent ~= nil then
			layer:Destroy()
		end
	end)
end

local function setGameGuiVisible(visible: boolean)
	local playerGui = Players.LocalPlayer:FindFirstChild("PlayerGui")
	local gameGui = playerGui and playerGui:FindFirstChild("GameUI")
	if gameGui and gameGui:IsA("ScreenGui") then
		gameGui.Enabled = visible
	end
end

local function runBoot(loading: LoadingScreen.LoadingScreen): string?
	-- Every stage below is named on screen under the dial, and the bar, the
	-- percent and the pips all read the same real value.
	loading.setProgress(0.06, PHASE.Loading)

	-- Real work 1: preload the loading screen's own instances and built-in fonts.
	local assets: { Instance } = {}
	for _, descendant in loading.gui:GetDescendants() do
		if descendant:IsA("GuiObject") then
			table.insert(assets, descendant)
		end
	end
	local preloaded = 0
	-- Round 97: PreloadAsync of the loading frames ran on the boot thread and could
	-- hold the whole loader at 0% when one asset never answered. It now runs beside
	-- the boot, and the boot moves on after 4 s if preload has not finished.
	local preloadDone = false
	task.spawn(function()
		pcall(function()
			ContentProvider:PreloadAsync(assets, function(_contentId: string, _status: Enum.AssetFetchStatus)
				preloaded += 1
				local alpha = 0.06 + 0.58 * math.clamp(preloaded / math.max(1, #assets), 0, 1)
				loading.setProgress(alpha, PHASE.Loading)
			end)
		end)
		preloadDone = true
	end)
	local preloadStart = os.clock()
	while not preloadDone and os.clock() - preloadStart < 4 do
		task.wait(0.05)
	end
	if not preloadDone then
		warn("[Open] boot preload timed out after 4 s; continuing")
	end

	-- Real work 2: wake the Watchers, the server profile load (ServerHello) or a timeout.
	loading.setProgress(0.7, PHASE.Watchers)
	local profileReady = false
	local helloConnection = Net.ServerHello.OnClientEvent:Connect(function()
		profileReady = true
	end)
	local deadline = os.clock() + 6
	while not profileReady and os.clock() < deadline do
		task.wait(0.05)
	end
	helloConnection:Disconnect()

	-- Profile in hand: seat the Bearers, then hold the short settle so the screen
	-- never blinks.
	loading.setProgress(0.84, PHASE.Bearers)
	local settleStart = os.clock()
	while os.clock() - settleStart < Config.Save.MinLoadingSeconds do
		task.wait(0.05)
	end
	loading.setProgress(0.94, PHASE.Opening)

	-- Wait for the fourth wall intro (or its limit) before the final step.
	while not loading.readyToFade() do
		task.wait(0.05)
	end

	-- Hold at 100 percent READY until the world is truly ready: the server has
	-- answered BootDone with the route (FlowState) or a short safety timeout passes.
	loading.setProgress(1, PHASE.Ready)
	Net.BootDone:FireServer()
	warn("[Open] client boot done")
	local routeDeadline = os.clock() + 2.5
	while snapshot == nil and os.clock() < routeDeadline do
		task.wait(0.05)
	end
	task.wait(0.12)
	-- Soft close: fadeOut yields until the screen is gone, so nothing starts under it.
	loading.fadeOut(0.5)
	booted = true
	bootEvent:Fire()
	return nil
end

function FlowController.start()
	ensureQuietLine()
	local loading = LoadingScreen.new()

	Net.FlowState.OnClientEvent:Connect(function(state: Net.FlowSnapshot)
		if typeof(state) ~= "table" then
			return
		end
		snapshot = state
		warn(`[Open] client flow state route: {tostring(state.route)}`)
		if state.route == "Cutscene" then
			holdBlackForCutscene()
		elseif state.route == "Menu" then
			-- Back at the hub or the menu: the trial HUD is hidden and destroyed first,
			-- whatever order the trial and flow messages arrived in.
			local hold = Players.LocalPlayer:FindFirstChild("PlayerGui")
			local cover = hold and hold:FindFirstChild("CutsceneHold")
			if cover then
				cover:Destroy()
			end
			TrialController.dismiss()
			FlowController.clearQuiet()
			setGameGuiVisible(false)
			-- The menu never opens under the loading screen: wait for the boot gate.
			FlowController.waitForBoot()
			MenuController.open(state, function(message: string)
				FlowController.showQuiet(message)
			end)
		end
	end)

	Net.TrialStart.OnClientEvent:Connect(function(payload: Net.ContinuePayload)
		-- The trial brings its own HUD (TrialGui) and folds the scaffold GameUI
		-- while the session runs. Do not switch GameUI back on here: doing so put
		-- the old status strip and GUIDE panel over the trial HUD.
		setGameGuiVisible(false)
		if typeof(payload) == "table" and typeof(payload.message) == "string" then
			FlowController.showQuiet(payload.message)
		end
	end)

	task.spawn(function()
		local ok, err = pcall(runBoot, loading)
		if not ok then
			warn(`[FlowController] boot failed: {err}`)
			loading.destroy()
			Net.BootDone:FireServer()
			booted = true
			bootEvent:Fire()
		end
	end)
end

return FlowController
