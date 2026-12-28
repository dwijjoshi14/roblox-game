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

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Ease = require(Shared:WaitForChild("Ease"))
local MenuData = require(Shared:WaitForChild("MenuData"))
local Net = require(Shared:WaitForChild("Net"))
local Palette = require(Shared:WaitForChild("Palette"))
local Theme = require(Shared:WaitForChild("Theme"))

local LoadingScreen = require(script.Parent.Parent:WaitForChild("Menu"):WaitForChild("LoadingScreen"))
local MenuController = require(script.Parent.Parent:WaitForChild("Menu"):WaitForChild("MenuController"))
local TrialController = require(script.Parent.Parent:WaitForChild("Trial"):WaitForChild("TrialController"))

local FlowController = {}

local PHASE = MenuData.Loading.Phase

local booted = false
local bootEvent = Instance.new("BindableEvent")
local snapshot: Net.FlowSnapshot? = nil
local quietLabel: TextLabel? = nil
local quietToken = 0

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
	local label = Instance.new("TextLabel")
	label.Name = "Quiet"
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.new(0.5, 1)
	label.Position = UDim2.fromScale(0.5, 0.93)
	label.Size = UDim2.new(0.86, 0, 0, 18)
	label.FontFace = Theme.Font.Mono
	label.TextSize = 13
	label.TextColor3 = Palette.Paper
	label.TextTransparency = 1
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.Text = ""
	label.Parent = gui
	gui.Parent = playerGui
	quietLabel = label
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
	Ease.tween(quietLabel, 0.25, { TextTransparency = 0 }, "quad", "out")
	task.delay(4.5, function()
		if mine ~= quietToken or not quietLabel then
			return
		end
		Ease.tween(quietLabel, 0.7, { TextTransparency = 1 }, "quad", "out")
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
	pcall(function()
		ContentProvider:PreloadAsync(assets, function(_contentId: string, _status: Enum.AssetFetchStatus)
			preloaded += 1
			local alpha = 0.06 + 0.58 * math.clamp(preloaded / math.max(1, #assets), 0, 1)
			loading.setProgress(alpha, PHASE.Loading)
		end)
	end)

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
		if state.route == "Menu" then
			-- Back at the hub or the menu: the trial HUD is hidden and destroyed first,
			-- whatever order the trial and flow messages arrived in.
			TrialController.dismiss()
			-- The menu never opens under the loading screen: wait for the boot gate.
			FlowController.waitForBoot()
			MenuController.open(state, function(message: string)
				FlowController.showQuiet(message)
			end)
		end
	end)

	Net.TrialStart.OnClientEvent:Connect(function(payload: Net.ContinuePayload)
		setGameGuiVisible(true)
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
