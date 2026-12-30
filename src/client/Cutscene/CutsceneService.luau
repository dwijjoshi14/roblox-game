--!strict
--[[
	CutsceneService.luau (client)
	Single entry point for the opening cutscene:

		local ok = CutsceneService.play()

	It builds the scene, seats the player's own avatar, runs every shot from
	CutsceneData, plays the UI and sound cues, then releases control:
	controls enabled, default camera back, HUD back, character visible again.
	Returns true when the cutscene played to the end.

	There is no early exit button or key. The only way out early is the player leaving.
--]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CutsceneData = require(Shared:WaitForChild("CutsceneData"))

local CutsceneCamera = require(script.Parent:WaitForChild("CutsceneCamera"))
local CutsceneScene = require(script.Parent:WaitForChild("CutsceneScene"))
local CutsceneUI = require(script.Parent:WaitForChild("CutsceneUI"))
local CutsceneAudio = require(script.Parent:WaitForChild("CutsceneAudio"))
local UIKit = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UIKit"))

local CutsceneService = {}

local playing = false

function CutsceneService.isPlaying(): boolean
	return playing
end

local function lockControls(player: Player): () -> ()
	local controls: any = nil
	pcall(function()
		local playerScripts = player:WaitForChild("PlayerScripts", 10)
		local playerModule = (playerScripts :: any):WaitForChild("PlayerModule", 10)
		local loader: any = require
		local module = loader(playerModule)
		controls = module:GetControls()
		controls:Disable()
	end)
	return function()
		if controls then
			pcall(function()
				controls:Enable()
			end)
		end
	end
end

local function hideHud(player: Player): () -> ()
	local playerGui = player:WaitForChild("PlayerGui")
	local gameGui = playerGui:WaitForChild("GameUI", 4)
	local wasEnabled: boolean? = nil
	if gameGui and gameGui:IsA("ScreenGui") then
		wasEnabled = gameGui.Enabled
		gameGui.Enabled = false
	end
	return function()
		if gameGui and gameGui.Parent and gameGui:IsA("ScreenGui") then
			gameGui.Enabled = if wasEnabled ~= nil then wasEnabled else true
		end
	end
end

-- Play the opening cutscene from start to end. Yields. Returns true on success.
function CutsceneService.play(): boolean
	if playing then
		return false
	end
	playing = true

	local player = Players.LocalPlayer
	local camera = workspace.CurrentCamera
	local rig = CutsceneCamera.new()
	local scene = CutsceneScene.new(player)
	local ui: any = nil
	local audio: any = nil
	local unlockControls: (() -> ())? = nil
	local showHud: (() -> ())? = nil
	local captured = false
	local photoMode = false
	local playedToEnd = false

	-- Round 22: the cutscene ends on black and the trial HUD lifts off black.
	-- A short black cover holds the gap between the two so the world never
	-- flashes between the cutscene fade and the trial arrival fade. It leaves
	-- the frame the trial wash is on screen, or after a short guard.
	local function holdForTrialArrival()
		local playerGui = Players.LocalPlayer:FindFirstChild("PlayerGui")
		if not playerGui then
			return
		end
		local layer = Instance.new("ScreenGui")
		layer.Name = "CutsceneHold"
		layer.ResetOnSpawn = false
		layer.IgnoreGuiInset = true
		layer.DisplayOrder = 45
		local shade = Instance.new("Frame")
		shade.Name = "Shade"
		shade.Size = UDim2.fromScale(1, 1)
		shade.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
		shade.BorderSizePixel = 0
		shade.Active = true
		shade.Parent = layer
		layer.Parent = playerGui
		-- Round 46 guard: the scaffold GameUI stays off under the hold, the same
		-- rule as the menu exit veil. If anything switches it on while the hold
		-- covers the handoff, switch it off again before the next frame draws.
		local function keepHudOff()
			local gameGui = playerGui:FindFirstChild("GameUI")
			if gameGui and gameGui:IsA("ScreenGui") and gameGui.Enabled then
				gameGui.Enabled = false
			end
		end
		keepHudOff()
		task.spawn(function()
			local started = os.clock()
			-- Round 45: the clock starts before CutsceneDone is even sent, so
			-- the guard must cover server round trip plus HUD build on a phone.
			while layer.Parent ~= nil and os.clock() - started < 4 do
				keepHudOff()
				local trial = playerGui:FindFirstChild("TrialGui")
				local wash = trial and trial:FindFirstChild("SceneWash", true)
				if wash and wash.Visible then
					break
				end
				task.wait()
			end
			if layer.Parent ~= nil then
				layer:Destroy()
			end
		end)
	end

	local function cleanup()
		if ui then
			pcall(function()
				ui:destroy()
			end)
		end
		-- Round 46 rule: scaffold GameUI stays off under the cover (menu veil and cutscene handoff).
		local trialBound = playedToEnd and not photoMode
		if trialBound then
			holdForTrialArrival()
		end
		if audio then
			pcall(function()
				audio:stopAll()
			end)
		end
		pcall(function()
			scene:destroy()
		end)
		if captured then
			pcall(function()
				rig:restore()
			end)
		end
		if unlockControls then
			pcall(unlockControls)
		end
		-- Round 46: a trial-bound end keeps the scaffold GameUI off, the same rule
		-- as MenuController.close(false) under the menu exit veil. TrialStart keeps
		-- it off too. Only a cutscene that stops early or a photo pose restores it.
		if showHud and not trialBound then
			pcall(showHud)
		end
	end

	local ok, err = pcall(function()
		if not camera then
			camera = workspace:WaitForChild("Camera", 10) :: Camera
		end

		unlockControls = lockControls(player)
		showHud = hideHud(player)

		rig:capture()
		captured = true
		-- Reduce Motion: no shake, no handheld float, no snap push. Story timing stays.
		rig.reduceMotion = not UIKit.motionEnabled()

		-- Dev photo pose (shot audits and proof frames). Off unless the attribute is set.
		photoMode = ReplicatedStorage:GetAttribute("CutscenePhoto") ~= nil
		if photoMode then
			local CutscenePhoto = require(script.Parent:WaitForChild("CutscenePhoto"))
			scene:build()
			CutscenePhoto.run(player, rig, scene)
		end

		if not photoMode then
			-- Round 22: the cutscene screen (its black backdrop) goes up before the
			-- scene builds, so the world never shows between the loading screen and
			-- the first shot's fade up from black.
			ui = CutsceneUI.new()
			scene:build()
			audio = CutsceneAudio.new()
			audio:start()

			-- Seat the player's own avatar while the title card is on screen.
			scene:seatAvatar()
			scene:closeStage()
			rig.focusOffset = scene:focusOffset()
			rig.avatarOffsetY = scene:avatarOffset()

			local startClock = os.clock()
			for _, shot in CutsceneData.Shots do
				scene:onShot(shot.id)
				ui:onShot(shot.id)
				audio:onShot(shot.id)

				local cues = table.clone(shot.cues)
				table.sort(cues, function(a, b)
					return a.offset < b.offset
				end)
				local cueIndex = 1
				local shotStart = os.clock()
				local last = shotStart

				while true do
					local now = os.clock()
					local shotT = now - shotStart
					local elapsed = now - startClock

					while cueIndex <= #cues and shotT >= cues[cueIndex].offset do
						local cue = cues[cueIndex]
						cueIndex += 1
						scene:onCue(cue.id)
						ui:onCue(cue.id, audio)
						audio:onCue(cue.id)
					end

					local finished = shotT >= shot.length
					if finished then
						shotT = shot.length
					end

					local pos, look = rig:apply(shot, shotT, elapsed)
					local forward = (look - pos)
					if forward.Magnitude > 0.001 then
						forward = forward.Unit
					end
					local dt = math.min(0.1, now - last)
					scene:update(dt, elapsed, pos, forward)
					ui:update(dt, elapsed, shot.id, shotT)
					last = now

					if finished then
						break
					end
					RunService.RenderStepped:Wait()
				end
			end
		end
	end)

	if not ok then
		warn(`[CutsceneService] cutscene stopped early: {err}`)
	end
	playedToEnd = ok and not photoMode
	cleanup()
	playing = false
	return ok
end

return CutsceneService
