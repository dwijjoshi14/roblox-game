--!strict
--[[
	TrialController.luau (client)
	Starts the Trial One interface, sends player actions to the server, and plays
	the local sound cues from shared/TrialData.Sounds through AudioDirector.
	Nothing here decides a number: health, Marks, timer, Silt and saves all come
	from TrialState.
--]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local HapticService = game:GetService("HapticService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local AudioData = require(Shared:WaitForChild("AudioData"))
local AudioMixer = require(Shared:WaitForChild("AudioMixer"))
local BossData = require(Shared:WaitForChild("BossData"))
local GiftData = require(Shared:WaitForChild("GiftData"))
local InputGlyphs = require(Shared:WaitForChild("InputGlyphs"))
local InputMap = require(Shared:WaitForChild("InputMap"))
local MoveRule = require(Shared:WaitForChild("MoveRule"))
local Net = require(Shared:WaitForChild("Net"))
local Stats = require(Shared:WaitForChild("Stats"))
local Settings = require(Shared:WaitForChild("Settings"))
local TrialData = require(Shared:WaitForChild("TrialData"))
local TrialFeedback = require(Shared:WaitForChild("TrialFeedback"))
local TrialLayout = require(Shared:WaitForChild("TrialLayout"))
local TrialLogic = require(Shared:WaitForChild("TrialLogic"))
local TrialRoomSites = require(Shared:WaitForChild("TrialRoomSites"))
local TrialTwoRunRules = require(Shared:WaitForChild("TrialTwoRunRules"))

local AudioDirector = require(script.Parent.Parent:WaitForChild("Audio"):WaitForChild("AudioDirector"))
local TrialBody = require(script.Parent:WaitForChild("TrialBody"))
local TrialCamera = require(script.Parent:WaitForChild("TrialCamera"))
local TrialEffects = require(script.Parent:WaitForChild("TrialEffects"))
local TrialEnemyAnim = require(script.Parent:WaitForChild("TrialEnemyAnim"))
local TrialGrade = require(script.Parent:WaitForChild("TrialGrade"))
local TrialHands = require(script.Parent:WaitForChild("TrialHands"))
local TrialHud = require(script.Parent:WaitForChild("TrialHud"))
local TrialRide = require(script.Parent:WaitForChild("TrialRide"))

-- Round 13: Trial One framing. The third-person camera sat against the right wall
-- (z 7.3 of a 7.8 half width) under the side ceiling lamp, so the near lamp bar
-- was cut by the left edge of the frame. A fixed over-the-shoulder shift of 1.6
-- studs to the right puts the whole lamp bar inside the frame and opens the left
-- side of the carriage. It is a camera offset only, removed when the trial ends.
local FRAMING_RIGHT = 1.6
local unbindFraming: (() -> ())? = nil
local reduceMotionOn = false
-- Round 58: camera follow lag per DeviceTier. The camera trails the Bearer's
-- horizontal speed by a short eased offset, wider on a low tier phone and
-- tighter on desktop. Reduce Motion turns it off.
local DeviceTier = require(Shared:WaitForChild("DeviceTier"))
local followLagX = 0
local followLagZ = 0
-- Round 60: camera-level turn lean. The camera rolls into a turn around its
-- own look axis, so the look vector, aim and hit direction do not change.
local leanAngle = 0
local leanLastDir = Vector3.new(0, 0, -1)
local function framingOffset(dt: number): CFrame
	local lag = if reduceMotionOn then 0 elseif DeviceTier.isLowTier() then 0.032 else 0.014
	local tx, tz = 0, 0
	local character = Players.LocalPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	local camera = workspace.CurrentCamera
	if lag > 0 and root ~= nil and root:IsA("BasePart") and camera ~= nil then
		local v = root.AssemblyLinearVelocity
		local flat = Vector3.new(v.X, 0, v.Z)
		tx = flat:Dot(camera.CFrame.RightVector) * lag
		tz = flat:Dot(camera.CFrame.LookVector) * lag
	end
	local k = 1 - math.exp(-math.max(dt, 0.001) * 14)
	-- Round 59: trail sign fix. Camera local X is right, local Z is back (it
	-- looks along -Z), so the behind offset is (-tx, +tz). Before this the
	-- forward axis led the Bearer instead of trailing it.
	followLagX += (-tx - followLagX) * k
	followLagZ += (tz - followLagZ) * k
	if math.abs(followLagX) < 0.002 then
		followLagX = 0
	end
	if math.abs(followLagZ) < 0.002 then
		followLagZ = 0
	end
	-- Round 60: turn lean on the camera. A running turn rolls the camera up to
	-- 5 degrees (3 at walk), eased at 10/s; Reduce Motion turns it off and the
	-- Bearer's root is not touched.
	local targetLean = 0
	if root ~= nil and root:IsA("BasePart") and not reduceMotionOn then
		local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
		local moveDir = if humanoid ~= nil then humanoid.MoveDirection else Vector3.zero
		local planar = Vector3.new(moveDir.X, 0, moveDir.Z)
		if planar.Magnitude > 0.05 then
			planar = planar.Unit
			local turn = leanLastDir:Cross(planar).Y
			local rate = if dt > 0.0001 then turn / dt else 0
			local speed = Vector3.new(root.AssemblyLinearVelocity.X, 0, root.AssemblyLinearVelocity.Z).Magnitude
			local scale = if speed > 19 then 1 else 0.6
			targetLean = math.clamp(rate * 0.22, -1, 1) * math.rad(5) * scale
			leanLastDir = planar
		end
	else
		leanLastDir = Vector3.new(0, 0, -1)
	end
	leanAngle += (targetLean - leanAngle) * (1 - math.exp(-math.max(dt, 0.001) * 10))
	if math.abs(leanAngle) < 0.0005 then
		leanAngle = 0
	end
	return CFrame.new(FRAMING_RIGHT + followLagX, 0, followLagZ) * CFrame.Angles(0, 0, leanAngle)
end

local TrialController = {}

local view: TrialHud.View? = nil
local fx: TrialEffects.Effects? = nil
local body: TrialBody.Body? = nil
local hands: TrialHands.Hands? = nil
local enemyAnim: TrialEnemyAnim.EnemyAnim? = nil
local ride = TrialRide.new()
local started = false
local sessionActive = false
local sessionToken = 0
local lastPhase = ""
local currentTrialId = ""
local currentRoomId: number? = nil
local lastEventId = 0
local lastFlareId = 0
local lowHealthOn = false
local clockOn = false
local tunnelOn = false
local sealOn = false
local mothOn = false
-- Round 107: Trial Two fire roar and panel drop sounds. The roar is one loop
-- whose volume follows the gap between the local Bearer and the fire front.
local fireRoarOn = false
local firePanelsSeen: { [Instance]: boolean } = {}
-- Round 126 BOS-01: Conductor phase music through the round 124 AudioMixer
-- (AudioDirector Music channel) and his tell / resolve one-shots.
local bossCueName = ""
local bossCuePhase = 0
local bossAttackSeen = 0
local bossResolveSeen = 0
local cameraKickOn = true
local touchMode = TrialLayout.isTouch(UserInputService.TouchEnabled, UserInputService.KeyboardEnabled)
-- Round 118 UI-01: Effects Quality. Default resolves to medium on a phone and
-- high on a computer. The controller passes the level to TrialEffects.
local effectsQuality = Settings.resolveEffectsQuality(Settings.Defaults.EffectsQuality, touchMode)
local function applyEffectsQuality(raw: any)
	effectsQuality = Settings.resolveEffectsQuality(raw, touchMode)
	Players.LocalPlayer:SetAttribute("EffectsQuality", effectsQuality)
	AudioDirector.setQuality(effectsQuality)
	if fx then
		fx:setQuality(effectsQuality)
	end
end
applyEffectsQuality(Settings.Defaults.EffectsQuality)
local touchMove = Vector2.zero
-- Round 117 INP-01: device glyphs follow the last input; the gamepad left
-- stick shares the camera-relative Humanoid:Move path with touch and keyboard.
local glyphTracker = InputGlyphs.new(if touchMode then "touch" else "keyboard")
local phaseNow = "Idle"
local pausedNow = false
local canPauseNow = false
local padMove = Vector2.zero
local padSmoothMove = Vector3.zero
local padWasMoving = false
local padNavLatch = 0
local touchWasMoving = false
local smoothMove = Vector3.zero
local touchControlsDisabled = false
-- True after the route left the trial (Menu or hub). A late snapshot from the
-- room that just closed must never build the trial HUD over the menu again.
local dismissed = false

local LOW_HEALTH = 35
local FLARE_BLAST_DELAY = 0.4

-- Round 124 AUD-01: flat distance from the local Bearer to an event point, in
-- studs, without a Vector3 allocation. Missing server coordinates fall back to
-- the Bearer position so the close layer still plays.
local function eventDistance(data: any): number
	local character = Players.LocalPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	local px, pz = 0, 0
	if root ~= nil and root:IsA("BasePart") then
		px, pz = root.Position.X, root.Position.Z
	end
	local ex = if typeof(data.hitX) == "number" then data.hitX else px
	local ez = if typeof(data.hitZ) == "number" then data.hitZ else pz
	local dx, dz = ex - px, ez - pz
	return math.sqrt(dx * dx + dz * dz)
end

local EVENT_SOUNDS: { [string]: string } = {
	[TrialData.Events.Start] = TrialData.Sounds.RunStart,
	[TrialData.Events.Wave] = TrialData.Sounds.Warning,
	[TrialData.Events.CloseCall] = TrialData.Sounds.Warning,
	[TrialData.Events.Search] = TrialData.Sounds.Interact,
	[TrialData.Events.FinalWarning] = TrialData.Sounds.GuideAlert,
	[TrialData.Events.Hit] = TrialData.Sounds.Hit,
	[TrialData.Events.Kill] = TrialData.Sounds.Heavy,
	[TrialData.Events.Swing] = TrialData.Sounds.Swing,
	[TrialData.Events.Hurt] = TrialData.Sounds.GuideAlert,
	[TrialData.Events.Flare] = TrialData.Sounds.Warning,
	[TrialData.Events.Stun] = TrialData.Sounds.Message,
	-- Round 116 CMB-02: distinct counter and poise break cues (existing ids).
	[TrialData.Events.Counter] = TrialData.Sounds.Counter,
	[TrialData.Events.PoiseBreak] = TrialData.Sounds.PoiseBreak,
	-- Round 52: Even Span and Toll toasts play the soft message cue.
	[TrialData.Events.Span] = TrialData.Sounds.Message,
	-- Round 53: the hidden trial banner plays the wave warning; the Warden core
	-- cut toast plays the soft message cue.
	[TrialData.Events.Hidden] = TrialData.Sounds.Warning,
	[TrialData.Events.CoreCut] = TrialData.Sounds.Message,
	[TrialData.Events.NightBell] = TrialData.Sounds.Warning,
	[TrialData.Events.Buy] = TrialData.Sounds.Pickup,
	[TrialData.Events.Error] = TrialData.Sounds.Error,
	[TrialData.Events.Bandage] = TrialData.Sounds.Confirm,
	[TrialData.Events.WaveClear] = TrialData.Sounds.Message,
	[TrialData.Events.Clear] = TrialData.Sounds.Victory,
	[TrialData.Events.Fail] = TrialData.Sounds.Defeat,
	[TrialData.Events.Decline] = TrialData.Sounds.Reward,
	[TrialData.Events.AcceptPatron] = TrialData.Sounds.Confirm,
	[TrialData.Events.Retry] = TrialData.Sounds.Interact,
	-- Round 122 GFT-01: Lantern Ring chime on cast (hum is looped by TrialEffects).
	[TrialData.Events.Gift] = "CUT_SFX_PA_Chime",
}

local function localPart(): BasePart?
	local character = Players.LocalPlayer.Character
	if not character then
		return nil
	end
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- Round 117 INP-01: read both sticks once per frame from the connected pad.
local function readGamepadAxes(): (Vector2, Vector2)
	local left = Vector2.zero
	local right = Vector2.zero
	if not UserInputService.GamepadEnabled then
		return left, right
	end
	local ok, states = pcall(function()
		return UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1)
	end)
	if not ok or typeof(states) ~= "table" then
		return left, right
	end
	for _, state in states do
		if state.KeyCode == Enum.KeyCode.Thumbstick1 then
			left = Vector2.new(state.Position.X, state.Position.Y)
		elseif state.KeyCode == Enum.KeyCode.Thumbstick2 then
			right = Vector2.new(state.Position.X, state.Position.Y)
		end
	end
	return left, right
end

local function refreshGlyphs()
	if view then
		view:setGlyphs(glyphTracker:hint())
		view:setInputDevice(glyphTracker.device)
	end
end

local function noteGlyph(device: string, strength: number?)
	local switched = glyphTracker:feed(device, os.clock(), strength)
	if view and device == glyphTracker.device then
		if switched then
			refreshGlyphs()
		else
			view:setInputDevice(device)
		end
	end
end

-- Round 110: each room's set lives in its own folder TrialRoom_<roomId>.
local function setPart(name: string): BasePart?
	local folderName = if currentRoomId ~= nil
		then TrialRoomSites.folderName(currentRoomId)
		else if currentTrialId == "trial-two" then "TrialTwoSet" else "TrialOneSet"
	local set = workspace:FindFirstChild(folderName)
	if set == nil then
		return nil
	end
	local found = set:FindFirstChild(name, true)
	if found and found:IsA("BasePart") then
		return found
	end
	return nil
end

-- Fold the scaffold HUD while a trial session is on screen. It is switched off
-- for each session, not locked off forever: MenuController.open and close own
-- the hub and menu states, so the hub UI comes back after a trial.
local function hideGameGui()
	local playerGui = Players.LocalPlayer:FindFirstChild("PlayerGui")
	if playerGui == nil then
		return
	end
	task.spawn(function()
		local gameGui = playerGui:WaitForChild("GameUI", 20)
		if sessionActive and gameGui and gameGui:IsA("ScreenGui") then
			gameGui.Enabled = false
		end
	end)
end

-- Round 45: when the local swing animation was predicted, so the server echo
-- of that same swing does not restart it. Round 47: the prediction also keeps
-- the chain index locally, using the same TrialLogic.swingStep rule as the
-- server, so swing 1, 2 and 3 read right on the input frame.
local predictedSwingAt = -10
local chainIndex = 0
local chainAt = -10
-- Round 115 CMB-01: one client-side buffered swing press, mirroring the server.
local bufferedSwingPending = false

-- Round 48: dodge local mirror. dodgeAt is the last dodge start on this
-- client, dodgeBusyUntil the end of travel and recovery (movement and swings
-- hold until then), predictedDodgeAt the last locally predicted dodge so its
-- server echo does not restart the pose or the sound.
local dodgeAt = -10
local dodgeBusyUntil = -10
local predictedDodgeAt = -10
-- Round 130: local mirror of the dodge fatigue row and winded timer.
local dodgeChainNow = 0
local dodgeWindedUntilNow = -10
-- Round 121 ST-01: server snapshot numbers mirrored for prediction and the HUD.
local dodgeCooldownNow = TrialData.Dodge.Cooldown
local walkSpeedNow = Stats.BaseWalkSpeed

-- Round 47: hitstop runs on the client only. Hits arrive as server events with
-- the swing index; requestHitstop takes the longest request and caps it, then
-- one RenderStepped clock holds or releases the attacker and the enemies.
local hitstopState = TrialFeedback.new()
local hitstopHeld = false

local function setHeld(held: boolean)
	if held == hitstopHeld then
		return
	end
	hitstopHeld = held
	if hands then
		(hands :: TrialHands.Hands):setHeld(held)
	end
	if body then
		(body :: TrialBody.Body):setHeld(held)
	end
	if enemyAnim then
		(enemyAnim :: TrialEnemyAnim.EnemyAnim):setHeld(held)
	end
end

local function resetChain()
	chainIndex = 0
	chainAt = -10
	bufferedSwingPending = false
	setHeld(false)
	hitstopState = TrialFeedback.new()
end

local function predictSwingNow(now: number, index: number)
	chainAt = now
	chainIndex = index
	predictedSwingAt = now
	local eventData = { swing = index }
	if hands then
		(hands :: TrialHands.Hands):onEvent(TrialData.Events.Swing, eventData)
	end
	if body then
		(body :: TrialBody.Body):onEvent(TrialData.Events.Swing, eventData)
	end
end

local function sendAction(action: string, value: any)
	-- Round 45: local swing prediction. The baton moves on the input frame
	-- instead of a server round trip later, which matters most on phones.
	-- Round 47: the predicted swing follows the three-hit chain. A rejected
	-- swing (cooldown, paused) shows one phantom swing; the server still owns
	-- every number and computes the chain index from its own clock.
	-- Round 115: an early press during recovery or the last 0.15 s is buffered
	-- once here too; the server owns the real buffer and chain clock.
	if action == "Swing" and sessionActive then
		local now = os.clock()
		local allowed, nextIndex = TrialLogic.swingStep(chainAt, chainIndex, now)
		if allowed then
			bufferedSwingPending = false
			predictSwingNow(now, nextIndex)
			Net.TrialAction:FireServer(action, value)
			return
		end
		if chainIndex >= 1 and TrialLogic.canBufferSwing(chainIndex, now - chainAt) then
			if not bufferedSwingPending then
				bufferedSwingPending = true
				Net.TrialAction:FireServer(action, value)
			end
		end
		return
	end
	Net.TrialAction:FireServer(action, value)
end

-- Round 48: dodge input direction in world space. Movement input first (touch
-- stick or WASD), camera relative; standing still gives a backstep away from
-- the view.
local function moveInputWorld(): (number, number, boolean)
	local camera = workspace.CurrentCamera
	local look = if camera then camera.CFrame.LookVector else Vector3.new(0, 0, -1)
	local forward = Vector3.new(look.X, 0, look.Z)
	if forward.Magnitude < 0.01 then
		forward = Vector3.new(0, 0, -1)
	else
		forward = forward.Unit
	end
	local right = Vector3.new(-forward.Z, 0, forward.X)
	local ix, iz = 0, 0
	if touchMode then
		if touchMove.Magnitude >= 0.12 then
			ix = touchMove.X
			iz = touchMove.Y
		end
	elseif padMove.Magnitude >= 0.12 then
		ix = padMove.X
		iz = padMove.Y
	else
		if UserInputService:IsKeyDown(Enum.KeyCode.D) then
			ix += 1
		end
		if UserInputService:IsKeyDown(Enum.KeyCode.A) then
			ix -= 1
		end
		if UserInputService:IsKeyDown(Enum.KeyCode.W) then
			iz += 1
		end
		if UserInputService:IsKeyDown(Enum.KeyCode.S) then
			iz -= 1
		end
	end
	local dir = right * ix + forward * iz
	local mag = dir.Magnitude
	if mag > 0.12 then
		return dir.X / mag, dir.Z / mag, true
	end
	return -forward.X, -forward.Z, false
end

-- Round 48: request a dodge. The client predicts the pose, the trail and the
-- sound, and only when the same clear-space test the server uses passes; the
-- server still owns the cooldown, the step and the i-frames.
local function tryDodge()
	if not sessionActive then
		return
	end
	local now = os.clock()
	-- Round 115: dodge cannot cancel active swing hit frames (windup and strike).
	if chainIndex >= 1 and chainAt > 0 and TrialLogic.swingBlocksDodge(chainIndex, now - chainAt) then
		return
	end
	-- Round 130: mirror the server's fatigue cooldown for local prediction.
	local wait = TrialLogic.effectiveDodgeCooldown(dodgeCooldownNow, dodgeWindedUntilNow, now)
	if not TrialLogic.canDodge(dodgeAt, now, wait) or now < dodgeBusyUntil then
		return
	end
	local character = Players.LocalPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if root == nil or not root:IsA("BasePart") then
		return
	end
	local dirX, dirZ = moveInputWorld()
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.IgnoreWater = true
	params.FilterDescendantsInstances = { character }
	local pos = root.Position
	local lower = Vector3.new(pos.X, pos.Y - 1.0, pos.Z)
	local hit = workspace:Spherecast(
		lower,
		TrialData.Dodge.Clearance,
		Vector3.new(dirX, 0, dirZ) * TrialData.Dodge.Distance,
		params
	)
	local free = if hit then hit.Distance else TrialData.Dodge.Distance
	local travel = TrialLogic.dodgeTravel(free)
	if travel <= 0 then
		-- Tight space: fail cleanly here too. Nothing shown, nothing spent.
		return
	end
	dodgeChainNow, dodgeWindedUntilNow = TrialLogic.afterDodge(dodgeChainNow, dodgeWindedUntilNow, dodgeAt, now)
	dodgeAt = now
	dodgeBusyUntil = now + TrialData.Dodge.Duration + TrialData.Dodge.Recovery
	predictedDodgeAt = now
	bufferedSwingPending = false
	if body then
		(body :: TrialBody.Body):onDodge(now, dirX, dirZ)
	end
	if hands then
		(hands :: TrialHands.Hands):onDodge(now, dirX, dirZ)
	end
	AudioDirector.play(TrialData.Sounds.Dodge)
	Net.TrialAction:FireServer("Dodge", { x = dirX, z = dirZ })
end

-- Round 45: short touch haptic pulse for hurt/kill/flare on phones.
local function hapticPulse(power: number, seconds: number)
	if not touchMode or reduceMotionOn then
		return
	end
	pcall(function()
		if HapticService:IsMotorSupported(Enum.UserInputType.Touch, Enum.VibrationMotor.Large) then
			HapticService:SetMotor(Enum.UserInputType.Touch, Enum.VibrationMotor.Large, power)
			task.delay(seconds, function()
				pcall(function()
					HapticService:SetMotor(Enum.UserInputType.Touch, Enum.VibrationMotor.Large, 0)
				end)
			end)
		end
	end)
end

-- Tunnel and carriage beds run under the whole Trial One ride.
local function setTunnelBeds(on: boolean)
	-- Round 124 AUD-01: the trial ride uses its own AmbienceTrial cue rows, so
	-- the cutscene lane and the trial lane never share a bed.
	if on and not tunnelOn then
		tunnelOn = true
		AudioDirector.fadeIn("AMB_Trial_Tunnel_Loop", 0.5)
		AudioDirector.fadeIn("AMB_Trial_Train_Loop", 0.5)
		AudioDirector.fadeIn("AMB_Trial_Rain_Loop", 0.5)
	elseif not on and tunnelOn then
		tunnelOn = false
		AudioDirector.fadeOut("AMB_Trial_Tunnel_Loop", 0.3)
		AudioDirector.fadeOut("AMB_Trial_Train_Loop", 0.3)
		AudioDirector.fadeOut("AMB_Trial_Rain_Loop", 0.3)
	end
end

local function setTouchControlsEnabled(enabled: boolean)
	if not touchMode then
		return
	end
	touchControlsDisabled = not enabled
	local playerScripts = Players.LocalPlayer:FindFirstChild("PlayerScripts")
	if playerScripts == nil then
		return
	end
	task.spawn(function()
		local module = playerScripts:WaitForChild("PlayerModule", 10)
		if module == nil or not module:IsA("ModuleScript") then
			return
		end
		local ok, playerModule = pcall(require, module)
		if not ok or typeof(playerModule) ~= "table" then
			return
		end
		local okControls, controls = pcall(function()
			return playerModule:GetControls()
		end)
		if not okControls or controls == nil then
			return
		end
		if touchControlsDisabled then
			if typeof(controls.Disable) == "function" then
				controls:Disable()
			end
		elseif typeof(controls.Enable) == "function" then
			controls:Enable()
		end
	end)
end

local touchCallbacks: TrialHud.TouchCallbacks = {
	move = function(vec: Vector2)
		touchMove = vec
	end,
	dodge = function()
		tryDodge()
	end,
	look = function(delta: Vector2)
		local camera = workspace.CurrentCamera
		if camera == nil or camera.CameraType == Enum.CameraType.Scriptable then
			return
		end
		local sensitivity = 0.0045
		camera.CFrame = camera.CFrame
			* CFrame.Angles(0, -delta.X * sensitivity, 0)
			* CFrame.Angles(-delta.Y * sensitivity, 0, 0)
	end,
}

local function ensureView(): TrialHud.View
	if view == nil then
		local created = TrialHud.new(sendAction, touchCallbacks)
		created:setGlyphs(glyphTracker:hint())
		created:setInputDevice(glyphTracker.device)
		view = created
	end
	return view :: TrialHud.View
end

-- Round 107/120: fire audio for the burning-platform run. One roar loop follows
-- the local Bearer: quiet far behind the front, loud near it. A low crackle loop
-- sits under it so the wall is not one flat loop. Each dropped panel plays one
-- air whoosh (SFX_Swing_01), one dry crack (CUT_SFX_Crack) and one tearing fall
-- (CUT_SFX_Panel_Tear), all existing uploaded ids. The roar reuses the uploaded
-- street fire id until AudioData.Trial_Fire_Roar.RoarId is filled later.
local FIRE_ROAR_MIN_VOLUME = 0.08
local FIRE_ROAR_MAX_VOLUME = 0.30
local FIRE_CRACKLE_MIN_VOLUME = 0.035
local FIRE_CRACKLE_MAX_VOLUME = 0.11
-- Round 124 AUD-01: far dull bed level and layer state. LOW loads only the
-- close roar; MEDIUM adds the far bed; HIGH adds the crackle detail layer.
local FIRE_FAR_MIN_VOLUME = 0.025
local FIRE_FAR_MAX_VOLUME = 0.12
local fireFarOn = false
local fireCrackleOn = false

local function stopFireRoar()
	if fireRoarOn then
		fireRoarOn = false
		fireFarOn = false
		fireCrackleOn = false
		AudioDirector.fadeOut("Trial_Fire_Roar", 0.35)
		AudioDirector.fadeOut("Trial_Fire_Crackle", 0.35)
		AudioDirector.fadeOut("Trial_Fire_Far", 0.35)
	end
end

local function fireFrontX(runFolder: Instance): number?
	local pos = runFolder:GetAttribute("FirePos")
	if typeof(pos) == "Vector3" then
		return pos.X
	end
	local anchor = runFolder:FindFirstChild("FireFxAnchor")
	if anchor ~= nil and anchor:IsA("BasePart") then
		return anchor.Position.X
	end
	return nil
end

local function stepFireAudio()
	if not sessionActive or currentTrialId ~= "trial-two" then
		stopFireRoar()
		TrialGrade.setHeat(0)
		return
	end
	local set = workspace:FindFirstChild(
		if currentRoomId ~= nil then TrialRoomSites.folderName(currentRoomId) else "TrialTwoSet"
	)
	local runFolder = if set then set:FindFirstChild("TrialTwoRunSet") else nil
	local frontX = if runFolder ~= nil then fireFrontX(runFolder) else nil
	if runFolder == nil or frontX == nil then
		stopFireRoar()
		TrialGrade.setHeat(0)
		return
	end
	local fxOn = runFolder:GetAttribute("FxEnabled") ~= false
	if not fxOn then
		if fireRoarOn then
			stopFireRoar()
			print("[TrialTwoAudio] roar off fx=off crackle=off")
		end
		TrialGrade.setHeat(0)
	else
		if not fireRoarOn then
			fireRoarOn = AudioDirector.fadeIn("Trial_Fire_Roar", 0.5)
			if fireRoarOn then
				local farOnNow, crackleOnNow = AudioMixer.fireWallMix(0, effectsQuality)
				if farOnNow then
					fireFarOn = AudioDirector.fadeIn("Trial_Fire_Far", 0.6)
				end
				if crackleOnNow then
					fireCrackleOn = AudioDirector.fadeIn("Trial_Fire_Crackle", 0.6)
				end
				local cue: AudioData.Cue? = AudioData.Cues["Trial_Fire_Roar"]
				local dedicated = cue ~= nil and cue.RoarId ~= nil and string.gsub(cue.RoarId, "%s", "") ~= ""
				print(
					`[TrialTwoAudio] roar on cue=Trial_Fire_Roar id={AudioData.effectiveId(cue)} dedicated={tostring(
						dedicated
					)} crackle=Trial_Fire_Crackle frontX={string.format("%.1f", frontX)}`
				)
			end
		end
		local character = Players.LocalPlayer.Character
		local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
		local gap = 0
		if root ~= nil and root:IsA("BasePart") then
			gap = math.max(0, root.Position.X - frontX)
		end
		if fireRoarOn then
			local farOn, crackleOn, closeGain, farGain = AudioMixer.fireWallMix(gap, effectsQuality)
			if farOn and not fireFarOn then
				fireFarOn = AudioDirector.fadeIn("Trial_Fire_Far", 0.6)
			elseif not farOn and fireFarOn then
				fireFarOn = false
				AudioDirector.fadeOut("Trial_Fire_Far", 0.35)
			end
			if crackleOn and not fireCrackleOn then
				fireCrackleOn = AudioDirector.fadeIn("Trial_Fire_Crackle", 0.6)
			elseif not crackleOn and fireCrackleOn then
				fireCrackleOn = false
				AudioDirector.fadeOut("Trial_Fire_Crackle", 0.35)
			end
			local volume = FIRE_ROAR_MIN_VOLUME + (FIRE_ROAR_MAX_VOLUME - FIRE_ROAR_MIN_VOLUME) * closeGain ^ 1.3
			AudioDirector.setLoopVolume("Trial_Fire_Roar", volume)
			if farOn then
				local farVolume = FIRE_FAR_MIN_VOLUME + (FIRE_FAR_MAX_VOLUME - FIRE_FAR_MIN_VOLUME) * farGain
				AudioDirector.setLoopVolume("Trial_Fire_Far", farVolume)
			end
			if crackleOn then
				local crackle = FIRE_CRACKLE_MIN_VOLUME
					+ (FIRE_CRACKLE_MAX_VOLUME - FIRE_CRACKLE_MIN_VOLUME) * closeGain ^ 1.2
				AudioDirector.setLoopVolume("Trial_Fire_Crackle", crackle)
			end
		end
		if root ~= nil and root:IsA("BasePart") then
			-- Round 120 TRL-02: warm heat grade at the screen edges while the front
			-- is close. LOW Effects Quality keeps it off; tells stay readable.
			local heat = 0
			if root ~= nil and root:IsA("BasePart") and effectsQuality ~= "low" then
				local span = math.max(1, TrialTwoRunRules.FIRE_HEAT_FAR - TrialTwoRunRules.FIRE_HEAT_NEAR)
				local closeness = 1 - math.clamp((gap - TrialTwoRunRules.FIRE_HEAT_NEAR) / span, 0, 1)
				if closeness > 0 then
					heat = closeness ^ 1.15 * (0.92 + 0.08 * math.sin(os.clock() * 7.3))
				end
			end
			TrialGrade.setHeat(heat)
		end
		for i = 1, 8 do
			local panel = runFolder:FindFirstChild(`RunPanel{i}`)
			if
				panel ~= nil
				and panel:IsA("BasePart")
				and panel:GetAttribute("Dropped") == true
				and not firePanelsSeen[panel]
			then
				firePanelsSeen[panel] = true
				if fxOn then
					AudioDirector.play("SFX_Swing_01", { Volume = 1.35, Pitch = 0.68 })
					AudioDirector.play("CUT_SFX_Crack", { Volume = 1.25, Pitch = 0.92 })
					AudioDirector.play("CUT_SFX_Panel_Tear", { Volume = 1.05, Pitch = 0.70 })
					print(
						`[TrialTwoAudio] panel {i} drop whoosh=SFX_Swing_01 crack=CUT_SFX_Crack fall=CUT_SFX_Panel_Tear`
					)
				end
			end
		end
	end
end

-- Tear the trial session down: hide the HUD, stop effects, restore the grade and
-- stop every trial sound. A later trial can start again on the same objects.
-- Stop every Conductor phase cue and reset the tell trackers.
local function stopBossAudio()
	if bossCueName ~= "" then
		AudioDirector.fadeOut(bossCueName, 0.3)
		bossCueName = ""
	end
	bossCuePhase = 0
	bossAttackSeen = 0
	bossResolveSeen = 0
end

-- One Conductor snapshot: swap the phase music cue, play the readable tell and
-- the attack's resolve cue. All cues go through AudioDirector -> AudioMixer.
local function syncBossAudio(data: Net.TrialSnapshot)
	local trialId = data.trialId or "trial-one"
	local boss = data.boss
	if trialId ~= "trial-three" or boss == nil then
		stopBossAudio()
		return
	end
	if boss.dead == true then
		if bossCueName ~= "" then
			AudioDirector.fadeOut(bossCueName, 0.6)
			bossCueName = ""
		end
		bossCuePhase = 0
		return
	end
	if boss.phase ~= bossCuePhase then
		if bossCueName ~= "" then
			AudioDirector.fadeOut(bossCueName, 0.35)
		end
		local def = BossData.Phases[math.clamp(boss.phase, 1, 3)]
		local cue = if def ~= nil then def.musicCue else ""
		if cue ~= "" and AudioDirector.fadeIn(cue, 0.45) then
			bossCueName = cue
		else
			bossCueName = ""
		end
		bossCuePhase = boss.phase
		AudioDirector.play("SFX_Sys_Warning_01", { Volume = 0.5, Pitch = 1.08 - boss.phase * 0.05 })
		if boss.phase >= 3 then
			-- Round 127 ART-01: the coat comes off on an existing uploaded whoosh.
			AudioDirector.play("SFX_Shutter_Wipe", { Volume = 0.5, Pitch = 0.84 })
		end
	end
	if boss.attackId ~= bossAttackSeen then
		bossAttackSeen = boss.attackId
		AudioDirector.play("SFX_Tell_Close", { Volume = 0.95, Pitch = 0.92 + boss.phase * 0.04 })
	end
	if boss.resolveId ~= bossResolveSeen then
		bossResolveSeen = boss.resolveId
		local attack = BossData.attack(boss.attack)
		local cue = if attack ~= nil and attack.sound ~= nil then attack.sound else "CUT_SFX_Crack"
		AudioDirector.play(cue, { Volume = 0.9, Pitch = if boss.phase >= 3 then 1.12 else 0.95 })
	end
end

local function stopSession()
	if not sessionActive then
		return
	end
	sessionActive = false
	sessionToken += 1
	touchMove = Vector2.zero
	touchWasMoving = false
	smoothMove = Vector3.zero
	padMove = Vector2.zero
	padSmoothMove = Vector3.zero
	padWasMoving = false
	padNavLatch = 0
	phaseNow = "Idle"
	pausedNow = false
	canPauseNow = false
	dodgeAt = -10
	dodgeBusyUntil = -10
	predictedDodgeAt = -10
	dodgeChainNow = 0
	dodgeWindedUntilNow = -10
	dodgeCooldownNow = TrialData.Dodge.Cooldown
	walkSpeedNow = Stats.BaseWalkSpeed
	setTouchControlsEnabled(true)
	if view then
		view:hide()
	end
	if fx then
		fx:stop()
	end
	if body then
		body:setTouchMove(0)
		body:setRunSpeed(Stats.BaseWalkSpeed)
		body:stop()
	end
	if hands then
		hands:stop()
	end
	if enemyAnim then
		enemyAnim:stop()
	end
	ride:stop()
	if unbindFraming then
		unbindFraming()
		unbindFraming = nil
	end
	TrialGrade.restore()
	if clockOn then
		clockOn = false
		AudioDirector.fadeOut("AMB_Trial_Clock_Loop", 0.2)
	end
	if lowHealthOn then
		lowHealthOn = false
		AudioDirector.fadeOut("AMB_Trial_LowHealth_Loop", 0.2)
	end
	tunnelOn = false
	sealOn = false
	mothOn = false
	fireRoarOn = false
	stopBossAudio()
	table.clear(firePanelsSeen)
	-- Round 45: beds fade into the menu instead of cutting to silence.
	AudioDirector.fadeOutAll(0.4)
	lastEventId = 0
	lastFlareId = 0
	lastPhase = ""
	currentTrialId = ""
	currentRoomId = nil
	resetChain()
end

-- The route went back to the hub or the menu. Stop the session and destroy the
-- trial HUD so nothing from the trial can stay on screen over the menu. Safe to
-- call at any time, also when no trial is running.
function TrialController.dismiss()
	stopSession()
	if view then
		view:destroy()
		view = nil
	end
	-- Round 27: the trial's own effects also leave with the trial. Its hurt
	-- desat ColorCorrectionEffect sat in Lighting for the rest of the session
	-- after the first run, so the hub came back with one post effect more than
	-- it started with. Destroy the effect set here and build it again on the
	-- next start.
	if fx then
		fx:destroy()
		fx = nil
	end
	lastPhase = ""
	dismissed = true
end

function TrialController.start()
	if started then
		return
	end
	started = true

	local function ensureSession()
		if sessionActive then
			return
		end
		sessionActive = true
		sessionToken += 1
		touchMove = Vector2.zero
		if touchMode then
			setTouchControlsEnabled(false)
		end
		local hud = ensureView()
		if fx == nil then
			fx = TrialEffects.new()
		end
		(fx :: TrialEffects.Effects):setQuality(effectsQuality)
		if body == nil then
			body = TrialBody.new()
		end
		if hands == nil then
			hands = TrialHands.new()
		end
		if enemyAnim == nil then
			-- Round 124 AUD-01: windup tells use the close/far tell layers.
			enemyAnim = TrialEnemyAnim.new({
				onTell = function(_kind: string, pos: Vector3)
					local character = Players.LocalPlayer.Character
					local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
					local distance = 0
					if root ~= nil and root:IsA("BasePart") then
						local dx = pos.X - root.Position.X
						local dz = pos.Z - root.Position.Z
						distance = math.sqrt(dx * dx + dz * dz)
					end
					AudioDirector.playLayered("EnemyTell", distance)
				end,
			})
		end
		local effects = fx :: TrialEffects.Effects
		effects:setCameraKick(cameraKickOn and not reduceMotionOn)
		ride:setSway(not reduceMotionOn)
		ride:start(currentTrialId, currentRoomId)
		if unbindFraming == nil then
			unbindFraming = TrialCamera.add(framingOffset)
		end
		local activeBody = body :: TrialBody.Body
		local activeHands = hands :: TrialHands.Hands
		local activeEnemyAnim = enemyAnim :: TrialEnemyAnim.EnemyAnim
		activeBody:setReduceMotion(reduceMotionOn)
		activeBody:setTouchMove(0)
		activeBody:start(currentTrialId)
		activeHands:start(currentTrialId)
		activeEnemyAnim:start(currentTrialId, currentRoomId)
		TrialGrade.apply()
		hud:show()
		effects:show()
		hideGameGui()
		lastEventId = 0
		lastFlareId = 0
		dodgeAt = -10
		dodgeBusyUntil = -10
		predictedDodgeAt = -10
		dodgeChainNow = 0
		dodgeWindedUntilNow = -10
	end

	local function applyTrialSettings(settings: any)
		if typeof(settings) ~= "table" then
			return
		end
		if typeof(settings.CameraKick) == "boolean" then
			cameraKickOn = settings.CameraKick
		end
		if typeof(settings.ReduceMotion) == "boolean" then
			reduceMotionOn = settings.ReduceMotion
		end
		if fx then
			fx:setCameraKick(cameraKickOn and not reduceMotionOn)
		end
		if settings.EffectsQuality ~= nil then
			applyEffectsQuality(settings.EffectsQuality)
		end
		if body then
			(body :: TrialBody.Body):setReduceMotion(reduceMotionOn)
		end
		ride:setSway(not reduceMotionOn)
	end

	task.spawn(function()
		local ok, profile = pcall(function()
			return Net.RequestProfile:InvokeServer()
		end)
		if ok and typeof(profile) == "table" and profile.settings then
			applyTrialSettings(profile.settings)
		end
	end)

	Net.SettingChanged.OnClientEvent:Connect(function(key: unknown, value: unknown)
		if key == "CameraKick" and typeof(value) == "boolean" then
			cameraKickOn = value
			if fx then
				fx:setCameraKick(cameraKickOn and not reduceMotionOn)
			end
		elseif key == "EffectsQuality" then
			applyEffectsQuality(value)
		elseif key == "ReduceMotion" and typeof(value) == "boolean" then
			reduceMotionOn = value
			if fx then
				fx:setCameraKick(cameraKickOn and not reduceMotionOn)
			end
			if body then
				(body :: TrialBody.Body):setReduceMotion(reduceMotionOn)
			end
			ride:setSway(not reduceMotionOn)
		end
	end)

	-- The quiet HUD line from the flow layer (after the gold window) shows in the trial toast.
	Net.TrialStart.OnClientEvent:Connect(function(payload: unknown)
		if typeof(payload) == "table" then
			local message = (payload :: any).message
			if typeof(message) == "string" and view ~= nil then
				view:say(message)
			end
		end
	end)

	-- Round 113 NET-01: compact enemy rows. The server owns position, facing,
	-- state and clocks; TrialEnemyAnim only draws from these packets.
	Net.TrialEnemyState.OnClientEvent:Connect(function(packet: unknown)
		if enemyAnim then
			(enemyAnim :: TrialEnemyAnim.EnemyAnim):onPacket(packet)
		end
	end)

	Net.TrialState.OnClientEvent:Connect(function(snapshot: unknown)
		if typeof(snapshot) ~= "table" then
			return
		end
		local data = snapshot :: Net.TrialSnapshot
		if data.closed == true or data.phase == "Idle" then
			stopSession()
			return
		end
		-- State cleanup: once dismissed (route is Menu or hub), only a fresh Active
		-- run may open the trial UI, and only after the route is Playing again. A
		-- late Active or Fail snapshot from the room that just closed is dropped.
		if dismissed then
			if data.phase ~= "Active" or Players.LocalPlayer:GetAttribute("FlowState") ~= "Playing" then
				return
			end
			dismissed = false
		end
		local trialId = data.trialId or "trial-one"
		local roomId = if typeof(data.roomId) == "number" then data.roomId else nil
		if trialId ~= currentTrialId or (roomId ~= nil and roomId ~= currentRoomId) then
			if sessionActive then
				stopSession()
			end
			currentTrialId = trialId
			currentRoomId = roomId
		end
		if data.phase ~= lastPhase then
			if data.phase == "Active" then
				lastEventId = 0
				lastFlareId = 0
			end
			if data.phase ~= "Active" then
				-- Round 47: a finished run resets the chain to swing 1.
				chainIndex = 0
				chainAt = -10
				bufferedSwingPending = false
				setHeld(false)
			end
			lastPhase = data.phase
		end
		phaseNow = data.phase or "Idle"
		pausedNow = data.paused == true
		canPauseNow = data.canPause == true
		ensureSession()
		-- Round 121 ST-01: every trial number comes from the server snapshot.
		walkSpeedNow = if typeof(data.walkSpeed) == "number" then data.walkSpeed else Stats.BaseWalkSpeed
		dodgeCooldownNow = if typeof(data.dodgeCooldown) == "number"
			then data.dodgeCooldown
			else TrialData.Dodge.Cooldown
		if body then
			(body :: TrialBody.Body):setRunSpeed(walkSpeedNow)
		end
		local hud = view :: TrialHud.View
		local effects = fx :: TrialEffects.Effects
		hud:apply(data)
		effects:setHealth(data.health, data.maxHealth)
		effects:setClock(data.secondsLeft, data.phase, data.trialId, roomId or currentRoomId)
		-- Round 104: trial-three only Cold tint; other trials pass zero.
		local coldOn = data.trialId == "trial-three"
		effects:setCold(if coldOn then (data.cold or 0) else 0, coldOn and data.coldDrain == true)
		-- Round 126 BOS-01: phase music, tell and resolve audio for the Conductor.
		syncBossAudio(data)
		-- Round 123 GFT-01 part 2: every snapshot drives passive and loop FX.
		effects:onSnapshot(data)
		if hands then
			(hands :: TrialHands.Hands):setLoadout(data)
		end

		-- The carriage door seals at the start of each trial run (also on retry).
		if not data.active then
			sealOn = false
		elseif not sealOn then
			sealOn = true
			AudioDirector.play("CUT_SFX_Door_Seal")
		end
		-- Beds: the clock runs while the trial is active; low health fades in under 35
		-- and out again on heal, clear or fail.
		if data.active and not clockOn then
			clockOn = true
			AudioDirector.fadeIn("AMB_Trial_Clock_Loop", 0.4)
		elseif not data.active and clockOn then
			clockOn = false
			AudioDirector.fadeOut("AMB_Trial_Clock_Loop", 0.5)
		end
		-- Tunnel rush and carriage hum play under the Trial One ride only.
		setTunnelBeds(data.active and trialId == "trial-one")
		local lowNow = data.active and data.health < LOW_HEALTH
		if lowNow and not lowHealthOn then
			lowHealthOn = true
			AudioDirector.fadeIn("AMB_Trial_LowHealth_Loop", 0.3)
			AudioDirector.play(TrialData.Sounds.Warning)
		elseif not lowNow and lowHealthOn then
			lowHealthOn = false
			AudioDirector.fadeOut("AMB_Trial_LowHealth_Loop", 0.5)
		end
		-- Moth wings loop while any Gilded Moth is alive in this trial run.
		local mothsNow = data.active and (data.mothAlive or 0) > 0
		if mothsNow and not mothOn then
			mothOn = true
			AudioDirector.fadeIn(TrialData.Sounds.MothWings, 0.4)
		elseif not mothsNow and mothOn then
			mothOn = false
			AudioDirector.fadeOut(TrialData.Sounds.MothWings, 0.5)
		end

		-- Play each cue once when the server event id moves on.
		if data.eventId ~= lastEventId then
			lastEventId = data.eventId
			local soundName = EVENT_SOUNDS[data.event]
			if data.event == TrialData.Events.Gift then
				-- Round 123: each gift cast plays its own existing audio cue.
				local castId = tostring(data.castGiftId or data.giftId or "")
				local castGift = GiftData.find(castId)
				AudioDirector.play(if castGift ~= nil then castGift.soundCue else "CUT_SFX_PA_Chime")
			elseif data.event == TrialData.Events.Hit or data.event == TrialData.Events.Kill then
				-- Round 124 AUD-01: layered combat hit. Close is bright, far is
				-- quieter and duller; LOW Effects Quality loads one layer.
				local swingIndex = if typeof(data.swing) == "number" then data.swing else 1
				local setName = if data.event == TrialData.Events.Kill or swingIndex >= 3
					then "CombatHeavy"
					else "CombatHit"
				AudioDirector.playLayered(setName, eventDistance(data))
			elseif soundName then
				AudioDirector.play(soundName)
			end
			-- Round 116 CMB-02: layer both cues when a counter hit also breaks
			-- poise or kills, or when a kill is also a counter.
			if data.counter == true and data.event ~= TrialData.Events.Counter then
				AudioDirector.play(TrialData.Sounds.Counter, { Volume = 0.9, Pitch = 1.1 })
			end
			if data.poiseBroken == true and data.event ~= TrialData.Events.PoiseBreak then
				AudioDirector.play(TrialData.Sounds.PoiseBreak, { Volume = 0.85, Pitch = 0.95 })
			end
			effects:onEvent(data.event, data)
			local isSwingEcho = data.event == TrialData.Events.Swing or TrialLogic.isHitEvent(data.event)
			local isDodgeEcho = data.event == TrialData.Events.Dodge
			local dodgeEcho = isDodgeEcho and os.clock() - predictedDodgeAt < 0.35
			if isDodgeEcho and not dodgeEcho then
				-- Server dodge this client did not predict (late event or reconnect).
				local dx = if typeof(data.dodgeX) == "number" then data.dodgeX else 0
				local dz = if typeof(data.dodgeZ) == "number" then data.dodgeZ else 1
				local now = os.clock()
				dodgeChainNow, dodgeWindedUntilNow =
					TrialLogic.afterDodge(dodgeChainNow, dodgeWindedUntilNow, dodgeAt, now)
				dodgeAt = now
				dodgeBusyUntil = now + TrialData.Dodge.Duration + TrialData.Dodge.Recovery
				if body then
					(body :: TrialBody.Body):onDodge(now, dx, dz)
				end
				if hands then
					(hands :: TrialHands.Hands):onDodge(now, dx, dz)
				end
				AudioDirector.play(TrialData.Sounds.Dodge)
			elseif data.event == TrialData.Events.Graze then
				-- A hit missed inside the dodge window: trail flash and a higher tick.
				if hands then
					(hands :: TrialHands.Hands):onGraze()
				end
				AudioDirector.play(TrialData.Sounds.Dodge, { Volume = 0.7, Pitch = 1.25 })
				hapticPulse(0.3, 0.05)
			end
			local echoPredicted = isSwingEcho and os.clock() - predictedSwingAt < 0.3
			local dodgeEvent = isDodgeEcho or data.event == TrialData.Events.Graze
			-- Round 47: hitstop on a connect. Light 0.06 s, swing 3 0.10 s, kill
			-- 0.14 s. requestHitstop merges same-frame hits and never stacks.
			if TrialLogic.isHitEvent(data.event) then
				local swingIndex = if typeof(data.swing) == "number" then data.swing else 1
				-- Round 117 INP-01 carry-over: a counter keeps the light 0.06 s
				-- hitstop (shorter than the 0.20 s Moth poise stagger) so the body
				-- dip is not hidden. Swing 3 and kills keep their heavier holds.
				local kind = if data.event == TrialData.Events.Kill
					then "kill"
					elseif swingIndex >= 3 then "heavy"
					else "hit"
				TrialFeedback.requestHitstop(hitstopState, kind)
			end
			if body and not dodgeEvent then
				-- Round 47: skip the body restart on the predicted swing echo.
				if not echoPredicted then
					(body :: TrialBody.Body):onEvent(data.event, data)
				end
			end
			if hands and not dodgeEvent then
				-- Round 45: skip the hands restart when this echo is the swing
				-- already predicted locally; effects still play in full.
				if not echoPredicted then
					(hands :: TrialHands.Hands):onEvent(data.event, data)
				end
			end
			if data.event == TrialData.Events.Hurt then
				hapticPulse(0.7, 0.12)
			elseif data.event == TrialData.Events.Kill then
				hapticPulse(0.45, 0.08)
			elseif data.event == TrialData.Events.Counter then
				hapticPulse(0.4, 0.06)
			elseif data.event == TrialData.Events.PoiseBreak then
				hapticPulse(0.35, 0.07)
			elseif data.event == TrialData.Events.Flare then
				hapticPulse(0.55, 0.15)
			elseif data.event == TrialData.Events.Gift then
				hapticPulse(0.3, 0.06)
			end
			if enemyAnim then
				(enemyAnim :: TrialEnemyAnim.EnemyAnim):onEvent(data.event, data)
			end
			if data.event == TrialData.Events.Kill then
				AudioDirector.play3D(TrialData.Sounds.SiltAsh, setPart("AshPuff"))
			elseif data.event == TrialData.Events.Flare or data.event == TrialData.Events.Stun then
				-- Warning first, flare blast 0.4 s later, in 3D at the flare burst.
				local token = sessionToken
				task.delay(FLARE_BLAST_DELAY, function()
					if sessionActive and sessionToken == token then
						AudioDirector.play3D(TrialData.Sounds.FlareBlast, setPart("FlareCore") or localPart())
					end
				end)
			end
		end

		local flareId = data.flareId
		if typeof(flareId) == "number" and flareId ~= lastFlareId then
			lastFlareId = flareId
			effects:onFlare(data)
		end
	end)

	-- Round 47: hitstop clock. One client-side timer; when it is above zero the
	-- attacker and the enemies hold their pose. The camera kick keeps running.
	RunService.RenderStepped:Connect(function(dt: number)
		if not sessionActive then
			stopFireRoar()
			return
		end
		stepFireAudio()
		if hitstopState.hitstop > 0 or hitstopHeld then
			local sample = TrialFeedback.step(hitstopState, dt, false)
			setHeld(sample.hitstop > 0)
		end
		-- Round 115 CMB-01: show the buffered swing when its opening frame arrives.
		-- The press was already sent to the server; this only mirrors its timing.
		if bufferedSwingPending then
			local now = os.clock()
			if TrialLogic.bufferExpired(chainAt, chainIndex, now) or now < dodgeBusyUntil then
				bufferedSwingPending = false
			elseif TrialLogic.bufferReady(chainAt, chainIndex, now) then
				local allowed, nextIndex = TrialLogic.swingStep(chainAt, chainIndex, now)
				if allowed and now >= chainAt + TrialLogic.swingInterval(chainIndex) - 1e-4 then
					bufferedSwingPending = false
					predictSwingNow(now, nextIndex)
				end
			end
		end
	end)

	-- Touch movement: camera-relative Humanoid:Move from the thumbstick vector.
	-- Runs only on touch-only devices; desktop movement stays with the default controls.
	-- Round 57: the stick vector eases toward its target (accel 9/s, release 11/s)
	-- so starts, stops and turns feel weighted. Magnitude never passes 1, so top
	-- speed stays the humanoid WalkSpeed; speed checks see equal or lower speed.
	RunService.RenderStepped:Connect(function(dt: number)
		if not sessionActive then
			return
		end
		if not touchMode then
			return
		end
		local character = Players.LocalPlayer.Character
		local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
		if humanoid == nil or humanoid.Health <= 0 then
			return
		end
		local target = Vector3.zero
		local stick = 0
		-- Round 48: the thumbs are off while a dodge step or its recovery runs.
		if os.clock() >= dodgeBusyUntil and touchMove.Magnitude >= 0.12 then
			local camera = workspace.CurrentCamera
			local look = if camera then camera.CFrame.LookVector else Vector3.new(0, 0, -1)
			local forward = Vector3.new(look.X, 0, look.Z)
			if forward.Magnitude < 0.01 then
				forward = Vector3.new(0, 0, -1)
			else
				forward = forward.Unit
			end
			local right = Vector3.new(-forward.Z, 0, forward.X)
			target = right * touchMove.X + forward * touchMove.Y
			if target.Magnitude > 1 then
				target = target.Unit
			end
			stick = touchMove.Magnitude
		end
		local rate = if target.Magnitude > smoothMove.Magnitude then 9 else 11
		local k = 1 - math.exp(-math.max(dt, 0.001) * rate)
		smoothMove = smoothMove:Lerp(target, k)
		if target.Magnitude < 0.01 and smoothMove.Magnitude < 0.06 then
			smoothMove = Vector3.zero
		end
		if stick <= 0 and smoothMove.Magnitude < 0.01 then
			if touchWasMoving then
				touchWasMoving = false
				humanoid:Move(Vector3.zero, false)
			end
			if body then
				(body :: TrialBody.Body):setTouchMove(0)
			end
			return
		end
		local direction = smoothMove
		humanoid:Move(direction, false)
		if body then
			(body :: TrialBody.Body):setTouchMove(stick)
		end
		touchWasMoving = true
	end)

	-- Round 117 INP-01: gamepad left stick movement uses the same camera-relative
	-- Humanoid:Move path and speed limits as touch and keyboard, so the server
	-- MoveCheck sees a legal walk/run. Right stick look stays with the default
	-- Roblox gamepad camera; InputMap registers Thumbstick2 for the Look action.
	RunService.RenderStepped:Connect(function(dt: number)
		if not sessionActive then
			return
		end
		local left, _right = readGamepadAxes()
		local moveX, moveZ, stickMag = MoveRule.stickVector(left.X, left.Y)
		padMove = Vector2.new(moveX, moveZ)
		local modalOpen = view ~= nil and view:wantsPadNav()
		if modalOpen and view ~= nil then
			if moveZ > 0.6 and padNavLatch ~= 1 then
				padNavLatch = 1
				view:padNav(-1)
			elseif moveZ < -0.6 and padNavLatch ~= -1 then
				padNavLatch = -1
				view:padNav(1)
			elseif math.abs(moveZ) < 0.3 then
				padNavLatch = 0
			end
		end
		local character = Players.LocalPlayer.Character
		local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
		if humanoid == nil or humanoid.Health <= 0 then
			return
		end
		local target = Vector3.zero
		local stick = 0
		if
			phaseNow == "Active"
			and not pausedNow
			and not modalOpen
			and os.clock() >= dodgeBusyUntil
			and stickMag >= 0.12
		then
			local camera = workspace.CurrentCamera
			local look = if camera then camera.CFrame.LookVector else Vector3.new(0, 0, -1)
			local forward = Vector3.new(look.X, 0, look.Z)
			if forward.Magnitude < 0.01 then
				forward = Vector3.new(0, 0, -1)
			else
				forward = forward.Unit
			end
			local right = Vector3.new(-forward.Z, 0, forward.X)
			target = right * moveX + forward * moveZ
			if target.Magnitude > 1 then
				target = target.Unit
			end
			stick = stickMag
		end
		local rate = if target.Magnitude > padSmoothMove.Magnitude then 9 else 11
		local k = 1 - math.exp(-math.max(dt, 0.001) * rate)
		padSmoothMove = padSmoothMove:Lerp(target, k)
		if target.Magnitude < 0.01 and padSmoothMove.Magnitude < 0.06 then
			padSmoothMove = Vector3.zero
		end
		if stick <= 0 and padSmoothMove.Magnitude < 0.01 then
			if padWasMoving then
				padWasMoving = false
				humanoid:Move(Vector3.zero, false)
			end
			if body then
				(body :: TrialBody.Body):setTouchMove(0)
			end
			return
		end
		local direction = padSmoothMove
		humanoid:Move(direction, false)
		if body then
			(body :: TrialBody.Body):setTouchMove(stick)
		end
		padWasMoving = true
	end)

	-- Round 117 INP-01: glyph tracker for mouse movement and stick drift. Tiny
	-- mouse moves and resting stick values stay below the shared thresholds.
	UserInputService.InputChanged:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseMovement then
			if glyphTracker:mouseMoved(input.Delta.X, input.Delta.Y, os.clock()) then
				refreshGlyphs()
			end
		elseif input.KeyCode == Enum.KeyCode.Thumbstick1 or input.KeyCode == Enum.KeyCode.Thumbstick2 then
			local pos = input.Position
			if glyphTracker:stick(pos.X, pos.Y, os.clock()) then
				refreshGlyphs()
			end
		end
	end)

	-- Round 117 INP-01: one shared action map drives keyboard and gamepad. Touch
	-- taps keep their existing HUD buttons and also mark the touch device.
	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		local inputType = input.UserInputType
		-- M1: the left mouse button swings the baton. A click on a HUD button is
		-- marked gameProcessed, so only a click on the game view swings.
		if inputType == Enum.UserInputType.MouseButton1 then
			noteGlyph("keyboard", 1)
			if not sessionActive then
				return
			end
			if not gameProcessed then
				sendAction("Swing", nil)
			end
			return
		end
		local device: string? = nil
		if inputType == Enum.UserInputType.Touch then
			device = "touch"
		elseif inputType == Enum.UserInputType.Keyboard then
			device = "keyboard"
		elseif inputType == Enum.UserInputType.Gamepad1 then
			device = "gamepad"
		end
		if device ~= nil then
			noteGlyph(device, 1)
		end
		if not sessionActive then
			return
		end
		if inputType == Enum.UserInputType.Touch then
			return
		end
		local keyName = input.KeyCode.Name
		-- Round 117 INP-01: dispatch gamepad buttons before the gameProcessed guard.
		-- Roblox marks ButtonA (and sometimes Start) as gameProcessed for its own UI
		-- navigation, which swallowed Pack/Pause on a standard pad. Our HUD owns
		-- its own focus ring and modal buttons, so the shared InputMap decides.
		if inputType == Enum.UserInputType.Gamepad1 then
			if view and view:gamepadButton(keyName) then
				return
			end
			if InputMap.matchesGamepad("Swing", keyName) then
				sendAction("Swing", nil)
			elseif InputMap.matchesGamepad("Dodge", keyName) then
				tryDodge()
			elseif InputMap.matchesGamepad("Flare", keyName) then
				sendAction("Flare", nil)
			elseif InputMap.matchesGamepad("Pack", keyName) then
				if view then
					view:toggleInventory()
				end
			elseif InputMap.matchesGamepad("Search", keyName) then
				sendAction("Search", nil)
			elseif InputMap.matchesGamepad("Bandage", keyName) then
				sendAction("Bandage", nil)
			elseif InputMap.matchesGamepad("Gift", keyName) then
				sendAction("Gift", nil)
			elseif InputMap.matchesGamepad("Kiosk", keyName) then
				if view then
					view:toggleKiosk()
				end
			elseif InputMap.matchesGamepad("Talk", keyName) then
				if view then
					view:togglePanel()
				end
			elseif InputMap.matchesGamepad("Menu", keyName) then
				if phaseNow == "Active" and canPauseNow then
					sendAction("Pause", nil)
				end
			end
			return
		end
		if gameProcessed then
			return
		end
		if InputMap.matchesKey("Swing", keyName) then
			sendAction("Swing", nil)
		elseif InputMap.matchesKey("Dodge", keyName) then
			tryDodge()
		elseif InputMap.matchesKey("Pack", keyName) then
			if view then
				view:toggleInventory()
			end
		elseif InputMap.matchesKey("Flare", keyName) then
			sendAction("Flare", nil)
		elseif InputMap.matchesKey("Bandage", keyName) then
			sendAction("Bandage", nil)
		elseif InputMap.matchesKey("Gift", keyName) then
			sendAction("Gift", nil)
		elseif InputMap.matchesKey("Search", keyName) then
			sendAction("Search", nil)
		elseif InputMap.matchesKey("Kiosk", keyName) then
			if view then
				view:toggleKiosk()
			end
		elseif InputMap.matchesKey("Talk", keyName) then
			if view then
				view:togglePanel()
			end
		end
	end)
end

return TrialController
