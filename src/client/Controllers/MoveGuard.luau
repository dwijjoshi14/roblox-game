--!strict
--[[
	MoveGuard.luau (client)
	Keeps WASD walking in every state where the player is meant to walk: the hub
	after boot, the trial after every wave, after a Retrace and after closing the
	kiosk or a result card.

	Each frame, at Character priority, the guard reads W/A/S/D. When the rules in
	shared/MoveRule say the player should be walking but the humanoid's
	MoveDirection does not follow the held key, the default controls are not
	delivering input. The guard then:
	  1. drives the humanoid itself with Humanoid:Move, camera relative, and
	  2. asks the PlayerModule controls to bind again: Enable() when they are
	     switched off, Disable() then Enable() when they claim to be on but their
	     move actions are unbound. That pair is the one reliable rebind.

	It never runs on touch-only devices (no keyboard), never when the camera is
	parked (cutscene, menu), never while a trial card, kiosk, pause card or text
	box has focus, and never for a dead, seated, anchored or platform-standing
	character. It adds no instances, lights or emitters.
--]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local MoveRule = require(Shared:WaitForChild("MoveRule"))

local RENDER_NAME = "MeridianMoveGuard"
local MoveGuard = {}

local function controls(): any
	local player = Players.LocalPlayer
	local scripts = player:FindFirstChild("PlayerScripts")
	local module = scripts and scripts:FindFirstChild("PlayerModule")
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, playerModule = pcall(require, module)
	if not ok or typeof(playerModule) ~= "table" then
		return nil
	end
	local okGet, ctl = pcall(function()
		return playerModule:GetControls()
	end)
	if not okGet then
		return nil
	end
	return ctl
end

local function repair(ctl: any): string
	local enabled = true
	if typeof(ctl) == "table" and typeof(ctl.controlsEnabled) == "boolean" then
		enabled = ctl.controlsEnabled
	end
	local action = MoveRule.repairAction(enabled, true)
	if action == "enable" then
		pcall(function()
			ctl:Enable()
		end)
	elseif action == "rebind" then
		pcall(function()
			ctl:Disable()
			ctl:Enable()
		end)
	end
	return action
end

function MoveGuard.start()
	-- Touch-only devices use the trial thumbstick; there are no keys to guard.
	if not UserInputService.KeyboardEnabled then
		return
	end
	local lastRepair = -10
	local lastLog = -10
	local driving = false

	local function logOnce(message: string)
		local now = os.clock()
		if now - lastLog >= 2 then
			lastLog = now
			warn(`[MoveGuard] {message}`)
		end
	end

	local function onFrame()
		local player = Players.LocalPlayer
		local camera = workspace.CurrentCamera
		local forwardDown = UserInputService:IsKeyDown(Enum.KeyCode.W)
		local backDown = UserInputService:IsKeyDown(Enum.KeyCode.S)
		local leftDown = UserInputService:IsKeyDown(Enum.KeyCode.A)
		local rightDown = UserInputService:IsKeyDown(Enum.KeyCode.D)
		local keyX, keyZ = MoveRule.keyVector(forwardDown, backDown, leftDown, rightDown)
		if keyX == 0 and keyZ == 0 then
			driving = false
			return
		end
		local character = player.Character
		if character == nil or camera == nil then
			driving = false
			return
		end
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		local root = character:FindFirstChild("HumanoidRootPart")
		if humanoid == nil or root == nil or not root:IsA("BasePart") then
			driving = false
			return
		end
		local state: MoveRule.InputState = {
			keyDown = true,
			cameraScriptable = camera.CameraType == Enum.CameraType.Scriptable,
			cardOpen = player:GetAttribute("TrialCardOpen") == true,
			textFocused = UserInputService:GetFocusedTextBox() ~= nil,
			dead = humanoid.Health <= 0,
			anchored = root.Anchored,
			seated = humanoid.Sit,
			platformStand = humanoid.PlatformStand,
		}
		if not MoveRule.shouldDrive(state) then
			driving = false
			return
		end

		-- Camera relative direction, the same frame the thumbstick uses.
		local look = camera.CFrame.LookVector
		local forward = Vector3.new(look.X, 0, look.Z)
		if forward.Magnitude < 0.01 then
			forward = Vector3.new(0, 0, -1)
		else
			forward = forward.Unit
		end
		local right = Vector3.new(-forward.Z, 0, forward.X)
		local desired = right * keyX + forward * keyZ
		if desired.Magnitude < 0.001 then
			return
		end
		desired = desired.Unit

		-- How much of the held key the humanoid is actually moving toward.
		local moveDir = humanoid.MoveDirection
		local moveX = moveDir.X * right.X + moveDir.Z * right.Z
		local moveZ = moveDir.X * forward.X + moveDir.Z * forward.Z
		if not MoveRule.needsDrive(keyX, keyZ, moveX, moveZ) then
			if driving then
				driving = false
				logOnce("default controls are moving the character again")
			end
			return
		end

		humanoid:Move(desired, false)
		if not driving then
			driving = true
			logOnce("key input not delivered by the default controls, driving the humanoid")
		end
		local now = os.clock()
		if now - lastRepair >= MoveRule.RepairInterval then
			lastRepair = now
			local ctl = controls()
			if ctl ~= nil then
				local action = repair(ctl)
				if action ~= "none" then
					logOnce(`default controls repaired: {action}`)
				end
			end
		end
	end

	RunService:BindToRenderStep(RENDER_NAME, Enum.RenderPriority.Character.Value + 2, onFrame)
end

return MoveGuard
