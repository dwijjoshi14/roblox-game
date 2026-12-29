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

local function close()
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
	AudioDirector.fadeOut("CUT_Amb_Rain_Loop", 0.6)
	AudioDirector.fadeOut("CUT_Amb_Train_Loop", 0.6)
	setGameGui(true)
end

-- Exit transition: a soft dark veil eases over the menu, the menu closes and the
-- next screen starts under it, then the veil lifts. Reduce Motion skips the veil.
local function exitThroughVeil(message: string, handler: ((string) -> ())?)
	if not UIKit.motionEnabled() then
		close()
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
	shade.Parent = layer
	layer.Parent = playerGui
	veil = layer
	local closing = Ease.tween(shade, 0.16, { BackgroundTransparency = 0 }, "quad", "in")
	closing.Completed:Wait()
	close()
	if handler then
		handler(message)
	end
	-- Let the next screen take its first frame under the dark before it lifts.
	task.wait(0.22)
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

function MenuController.open(snapshot: Net.FlowSnapshot, resultHandler: ((string) -> ())?)
	if open then
		return
	end
	open = true
	busy = false
	onResult = resultHandler
	setGameGui(false)

	local newScene = MenuScene.new({
		hasSave = snapshot.hasSave == true,
		progress = snapshot.progress,
	})
	newScene.start()
	scene = newScene
	AudioDirector.fadeIn("MUS_Menu_Theme_01", 1.2)
	-- Hub ambience: rain on the roof and the carriage rumble, low under the music.
	AudioDirector.fadeIn("CUT_Amb_Rain_Loop", 1.0)
	AudioDirector.fadeIn("CUT_Amb_Train_Loop", 1.0)

	ui = MenuUI.new({
		hasSave = snapshot.hasSave == true,
		progress = snapshot.progress,
		onEnter = function()
			choose("Enter")
		end,
		onContinue = function()
			choose("Continue")
		end,
	})
end

function MenuController.close()
	close()
end

function MenuController.isOpen(): boolean
	return open
end

return MenuController
