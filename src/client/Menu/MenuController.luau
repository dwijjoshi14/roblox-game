--!strict
--[[
	MenuController.luau (client)
	Owns the menu session: the 3D scene, the menu UI, and the Continue call.

	open(snapshot, onResult) starts the scene and UI and hides the game HUD.
	A menu choice asks the server through Net.Continue. The server decides CONTINUE
	or ENTER and returns the checkpoint. On success the menu closes, the scene and
	grade are given back, and onResult(message) shows the quiet line.
--]]

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local TextData = require(Shared:WaitForChild("TextData"))

local MenuScene = require(script.Parent:WaitForChild("MenuScene"))
local MenuUI = require(script.Parent:WaitForChild("MenuUI"))
local AudioDirector = require(script.Parent.Parent:WaitForChild("Audio"):WaitForChild("AudioDirector"))

local MenuController = {}

local scene: MenuScene.MenuScene? = nil
local ui: MenuUI.MenuUI? = nil
local open = false
local busy = false
local onResult: ((string) -> ())? = nil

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
	setGameGui(true)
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
			close()
			if handler then
				handler(message)
			end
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
