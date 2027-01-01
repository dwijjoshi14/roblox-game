--!strict
--[[
	MenuController.luau (client)
	Owns the menu session: the 3D scene, the menu UI, and the Continue call.

	open(snapshot, onResult) starts the scene and UI and hides the game HUD.
	A menu choice asks the server through Net.Continue. The server decides CONTINUE
	or ENTER and returns the checkpoint. On success a soft dark veil covers the
	menu as it closes and lifts off the trial or cutscene, so the change of screen
	is never a hard cut. On Reduce Motion the change is instant.
--]]

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Ease = require(Shared:WaitForChild("Ease"))
local Net = require(Shared:WaitForChild("Net"))
local TextData = require(Shared:WaitForChild("TextData"))

local MenuScene = require(script.Parent:WaitForChild("MenuScene"))
local MenuUI = require(script.Parent:WaitForChild("MenuUI"))
local AudioDirector = require(script.Parent.Parent:WaitForChild("Audio"):WaitForChild("AudioDirector"))
local UIKit = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UIKit"))

local MenuController = {}

local scene: MenuScene.MenuScene? = nil
local ui: MenuUI.MenuUI? = nil
local open = false
local busy = false
local onResult: ((string) -> ())? = nil
local veil: ScreenGui? = nil

local function setGameGui(visible: boolean)
	local playerGui = Players.LocalPlayer:FindFirstChild("PlayerGui")
	local gameGui = playerGui and playerGui:FindFirstChild("GameUI")
	if gameGui and gameGui:IsA("ScreenGui") then
		gameGui.Enabled = visible
	end
end

local function close(restoreGameGui: boolean?)
	if not open then
		return
	end
	open = false
	busy = false
	if ui then
		ui.destroy()
		ui = nil
	end
	if scene then
		scene.destroy()
		scene = nil
	end
	AudioDirector.fadeOut("MUS_Menu_Theme_01", 0.6)
	AudioDirector.fadeOut("AMB_Menu_Bed", 0.6)
	local gui = Players.LocalPlayer:FindFirstChild("PlayerGui")
	local openVeil = gui and gui:FindFirstChild("MenuOpenVeil")
	if openVeil then
		openVeil:Destroy()
	end
	-- Round 45: on the trial-bound exit the scaffold GameUI stays hidden; it
	-- used to flash for the frames before TrialStart hid it again.
	-- Round 46 rule: scaffold GameUI stays off under the cover (menu veil and cutscene handoff).
	if restoreGameGui ~= false then
		setGameGui(true)
	end
end

-- Exit transition: a soft dark veil eases over the menu, the menu closes and the
-- next screen starts under it, then the veil lifts. Reduce Motion skips the veil.
local function exitThroughVeil(message: string, handler: ((string) -> ())?)
	if not UIKit.motionEnabled() then
		close(false)
		if handler then
			handler(message)
		end
		return
	end
	if ui then
		ui.setBusy(true)
	end
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local layer = Instance.new("ScreenGui")
	layer.Name = "MenuExitVeil"
	layer.ResetOnSpawn = false
	layer.DisplayOrder = 70
	layer.IgnoreGuiInset = true
	local shade = Instance.new("Frame")
	shade.Name = "Shade"
	shade.Size = UDim2.fromScale(1, 1)
	-- Round 9: the hub -> cutscene wash matches the trial opener: pure black,
	-- a short rise, a short hold, then a 0.55 s lift off black.
	shade.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
	shade.BackgroundTransparency = 1
	shade.BorderSizePixel = 0
	-- Round 45: veils take input, so nothing under the cover can be blind-clicked.
	shade.Active = true
	shade.Parent = layer
	layer.Parent = playerGui
	veil = layer
	local closing = Ease.tween(shade, 0.16, { BackgroundTransparency = 0 }, "quad", "in")
	closing.Completed:Wait()
	close(false)
	if handler then
		handler(message)
	end
	-- Round 45: lift on readiness, not only on a timer. The trial HUD and the
	-- cutscene arrive from the server, so on a slow round trip the old fixed
	-- 0.22 s could lift onto bare world. 0.22 s stays the minimum; the guard
	-- keeps a lost handoff from holding black forever.
	local started = os.clock()
	while os.clock() - started < 2.5 do
		local arrived = playerGui:FindFirstChild("TrialGui") ~= nil or playerGui:FindFirstChild("CutsceneGui") ~= nil
		if arrived and os.clock() - started >= 0.22 then
			break
		end
		task.wait()
	end
	local opening = Ease.tween(shade, 0.55, { BackgroundTransparency = 1 }, "quad", "out")
	opening.Completed:Wait()
	if veil == layer then
		veil = nil
	end
	layer:Destroy()
end

local function choose(mode: string)
	if busy or not open then
		return
	end
	busy = true
	if ui then
		ui.setBusy(true, TextData.Menu.Busy)
	end
	task.spawn(function()
		local ok, result = pcall(function()
			return Net.Continue:InvokeServer(mode)
		end)
		busy = false
		if ok and typeof(result) == "table" and result.ok == true then
			local message = if typeof(result.message) == "string" then result.message else ""
			if result.target == "platform" then
				-- The trial is still locked, or there is no save. Stay on the platform.
				if ui then
					ui.setBusy(false)
					ui.showQuiet(message)
				end
				return
			end
			local handler = onResult
			exitThroughVeil(message, handler)
		else
			if ui then
				ui.setBusy(false)
				ui.showQuiet(TextData.Menu.LineError)
			end
		end
	end)
end

local function startTrialFromHub(trialId: string)
	if busy or not open then
		return
	end
	busy = true
	if ui then
		ui.setBusy(true, TextData.Hub.BoardPanel.Starting)
	end
	task.spawn(function()
		local ok, result = pcall(function()
			return Net.HubStartTrial:InvokeServer(trialId)
		end)
		busy = false
		if ok and typeof(result) == "table" and result.ok == true then
			local message = if typeof(result.message) == "string" then result.message else ""
			if result.target == "trial" then
				local handler = onResult
				exitThroughVeil(message, handler)
				return
			end
			if ui then
				ui.setBusy(false)
				ui.setHubStatus(message)
			end
			return
		end
		local message = TextData.Hub.BoardPanel.StartFailed
		if ok and typeof(result) == "table" and typeof(result.message) == "string" then
			message = result.message
		end
		if ui then
			ui.setBusy(false)
			ui.setHubStatus(message)
		end
	end)
end

function MenuController.open(snapshot: Net.FlowSnapshot, resultHandler: ((string) -> ())?)
	if open then
		return
	end
	open = true
	busy = false
	onResult = resultHandler
	setGameGui(false)

	-- Round 29: the loading screen used to hand over to the hub with no cover,
	-- so the hub appeared on one frame. The hub now opens under a black cover
	-- that holds 0.22 s, draws the gold seal rule (2 px, 0.26 s), then lifts in
	-- 0.55 s, the same rule the trial arrival uses. Reduce Motion skips it.
	local veilLayer: ScreenGui? = nil
	local playerGui = Players.LocalPlayer:FindFirstChild("PlayerGui")
	if playerGui and UIKit.motionEnabled() then
		local layer = Instance.new("ScreenGui")
		layer.Name = "MenuOpenVeil"
		layer.ResetOnSpawn = false
		layer.IgnoreGuiInset = true
		layer.DisplayOrder = 60
		local shade = Instance.new("Frame")
		shade.Name = "Shade"
		shade.Size = UDim2.fromScale(1, 1)
		shade.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
		shade.BorderSizePixel = 0
		shade.Active = true
		shade.Parent = layer
		local sealGlow = Instance.new("Frame")
		sealGlow.Name = "SealGlow"
		sealGlow.AnchorPoint = Vector2.new(0.5, 0.5)
		sealGlow.Position = UDim2.fromScale(0.5, 0.5)
		sealGlow.Size = UDim2.new(0, 0, 0, 14)
		sealGlow.BackgroundColor3 = Color3.fromRGB(255, 200, 87)
		sealGlow.BackgroundTransparency = 0.7
		sealGlow.BorderSizePixel = 0
		sealGlow.Parent = layer
		local sealFade = Instance.new("UIGradient")
		sealFade.Rotation = 0
		sealFade.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 0),
			NumberSequenceKeypoint.new(1, 1),
		})
		sealFade.Parent = sealGlow
		local sealRule = Instance.new("Frame")
		sealRule.Name = "Rule"
		sealRule.AnchorPoint = Vector2.new(0.5, 0.5)
		sealRule.Position = UDim2.fromScale(0.5, 0.5)
		sealRule.Size = UDim2.new(0, 0, 0, 2)
		sealRule.BackgroundColor3 = Color3.fromRGB(255, 200, 87)
		sealRule.BorderSizePixel = 0
		sealRule.Parent = layer
		layer.Parent = playerGui
		veilLayer = layer
	end

	local newScene = MenuScene.new({
		hasSave = snapshot.hasSave == true,
		progress = snapshot.progress,
	})
	newScene.start()
	scene = newScene
	AudioDirector.fadeIn("MUS_Menu_Theme_01", 1.2)
	-- Round 124 AUD-01: the menu owns its own ambience lane and bed.
	AudioDirector.fadeIn("AMB_Menu_Bed", 1.0)

	ui = MenuUI.new({
		hasSave = snapshot.hasSave == true,
		fallback = snapshot.fallback == true,
		progress = snapshot.progress,
		watcherLine = snapshot.watcherLine,
		trialThreeOpen = snapshot.trialThreeOpen == true,
		onEnter = function()
			choose("Enter")
		end,
		onContinue = function()
			choose("Continue")
		end,
		onStartTrial = function(trialId: string)
			startTrialFromHub(trialId)
		end,
	})

	if veilLayer ~= nil then
		local layer: ScreenGui = veilLayer
		veilLayer = nil
		task.spawn(function()
			task.wait(0.22)
			if layer.Parent == nil then
				return
			end
			local shade = layer:FindFirstChild("Shade")
			local sealRule = layer:FindFirstChild("Rule")
			local sealGlow = layer:FindFirstChild("SealGlow")
			if sealRule and sealGlow then
				-- The seal rule: 2 px gold opens from the centre to 34 percent of the
				-- width in 0.26 s, with a 14 px soft gold halo behind it.
				Ease.tween(sealGlow, 0.26, { Size = UDim2.new(0.34, 0, 0, 14) }, "quad", "out")
				local draw = Ease.tween(sealRule, 0.26, { Size = UDim2.new(0.34, 0, 0, 2) }, "quad", "out")
				draw.Completed:Wait()
			end
			if shade then
				if sealGlow then
					Ease.tween(sealGlow, 0.55, { BackgroundTransparency = 1 }, "quad", "out")
				end
				if sealRule then
					Ease.tween(sealRule, 0.55, { BackgroundTransparency = 1 }, "quad", "out")
				end
				local lift = Ease.tween(shade, 0.55, { BackgroundTransparency = 1 }, "quad", "out")
				lift.Completed:Wait()
			end
			pcall(function()
				layer:Destroy()
			end)
		end)
	end
end

function MenuController.close()
	close()
end

function MenuController.isOpen(): boolean
	return open
end

return MenuController
