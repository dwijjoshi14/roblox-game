--!strict
--[[
	TrialBody.luau (client)
	Procedural motion for the local Bearer while a trial runs:
	  * Idle: soft breathing and a small weight shift.
	  * Walk and Run: limb swing matched to the real ground speed. The stride
	    distance is speed times cycle (Anim.Player), so the feet stay with the
	    floor and never skate. Hold Shift, or push the touch stick far, to run.
	  * Stop: the horizontal velocity is cut the same frame input ends, so the
	    Bearer stops at once instead of sliding.
	  * Baton swing chain (round 47): swing 1 wind up 0.10 s / hit 0.08 s /
	    recovery 0.32 s; swing 2 a faster backhand (0.08 / 0.07 / 0.22); swing 3
	    the heavy overhead (0.18 / 0.12 / 0.50). Each carries a small forward
	    step and a follow through; swing 3 reaches further. Every swing fits its
	    own spacing (0.6 / 0.6 / 1.1 s).

	Only Motor6D C0 offsets and a small forward root step are changed. No part,
	light or emitter is added. Every value comes from shared/Anim.luau.
--]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Anim = require(Shared:WaitForChild("Anim"))
local Ease = require(Shared:WaitForChild("Ease"))
local TrialData = require(Shared:WaitForChild("TrialData"))

export type Body = {
	start: (self: Body, trialId: string) -> (),
	stop: (self: Body) -> (),
	setReduceMotion: (self: Body, enabled: boolean) -> (),
	-- Round 121 ST-01: server walk speed (Speed stat steps) scales walk and run.
	setRunSpeed: (self: Body, speed: number) -> (),
	setTouchMove: (self: Body, magnitude: number) -> (),
	setHeld: (self: Body, held: boolean) -> (),
	onEvent: (self: Body, eventName: string, data: any) -> (),
	-- Round 48: start a dodge pose at clock time now toward flat (dirX, dirZ).
	onDodge: (self: Body, now: number, dirX: number, dirZ: number) -> (),
	destroy: (self: Body) -> (),
}

local TrialBody = {}
local RENDER_NAME = "TrialBodyMotion"

type Joint = { motor: Motor6D, base: CFrame }

function TrialBody.new(): Body
	local bound = false
	local active = false
	local reduceMotion = false
	local speedScale = 1
	local touchMagnitude = 0
	local elapsed = 0
	local moveWeight = 0
	local runWeight = 0
	local phase = 0
	local swingT = -1
	local swingStep = 0
	local swingIndex = 1
	local held = false
	-- Round 48: dodge pose. Travel leans into the step, recovery eases back.
	local dodgeStart = -10
	local dodgeDirX = 0
	local dodgeDirZ = 1
	-- Round 56: dodge roll. The upright facing and height from before the step,
	-- so the roll turns around the travel axis and ends exactly upright again.
	local dodgeBaseRot: CFrame? = nil
	local dodgeBaseY = 0
	-- Round 58 start ramp. Round 60: stop ease and turn lean state (the lean is
	-- now on the camera, in TrialController's framingOffset).
	local moveRamp = 0
	local lastMoveDir = Vector3.new(0, 0, -1)
	local releaseLeft = 0
	local releaseTop = 0
	local releaseArmed = true
	local releaseDir = Vector3.new(0, 0, -1)
	local lastGroundTop = 0
	local character: Model? = nil
	local joints: { [string]: Joint } = {}
	local oldWalkSpeed: number? = nil

	local function collectJoints(model: Model)
		joints = {}
		local wanted: { [string]: string } = {
			["RightShoulder"] = "RightShoulder",
			["LeftShoulder"] = "LeftShoulder",
			["RightHip"] = "RightHip",
			["LeftHip"] = "LeftHip",
			["Waist"] = "Waist",
			["Right Shoulder"] = "RightShoulder",
			["Left Shoulder"] = "LeftShoulder",
			["Right Hip"] = "RightHip",
			["Left Hip"] = "LeftHip",
		}
		for _, descendant in model:GetDescendants() do
			if descendant:IsA("Motor6D") then
				local key = wanted[descendant.Name]
				if key ~= nil and joints[key] == nil then
					joints[key] = { motor = descendant, base = descendant.C0 }
				end
			end
		end
	end

	local function restoreJoints()
		for _, joint in joints do
			if joint.motor.Parent ~= nil then
				joint.motor.C0 = joint.base
			end
		end
	end

	local function setJoint(key: string, angleX: number, angleY: number, angleZ: number)
		local joint = joints[key]
		if joint ~= nil and joint.motor.Parent ~= nil then
			joint.motor.C0 = joint.base * CFrame.Angles(angleX, angleY, angleZ)
		end
	end

	local function localCharacter(): (Model?, Humanoid?, BasePart?)
		local player = Players.LocalPlayer
		local model = player.Character
		if model == nil then
			return nil, nil, nil
		end
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		local root = model:FindFirstChild("HumanoidRootPart")
		if humanoid == nil or root == nil or not root:IsA("BasePart") then
			return model, humanoid, nil
		end
		return model, humanoid, root
	end

	local function swingAngle(): (number, number)
		local swing = Anim.Player.Chain[swingIndex] or Anim.Player.Swing
		local rest = math.rad(10)
		if swingT < 0 then
			return rest, 0
		end
		-- Swing 1 and 2 sweep opposite ways; swing 3 lifts high overhead and
		-- comes down hard.
		local up = if swingIndex >= 3 then math.rad(-92) elseif swingIndex == 2 then math.rad(-48) else math.rad(-62)
		local down = if swingIndex >= 3 then math.rad(158) elseif swingIndex == 2 then math.rad(112) else math.rad(134)
		local side = if swingIndex == 2 then -1 else 1
		local twistUp = math.rad(14) * side
		local twistDown = math.rad(34) * side
		local windupEnd = swing.Windup
		local hitEnd = windupEnd + swing.Hit
		local total = swing.Total
		local feel = Anim.Player.SwingFeel
		local over = feel.Overshoot
		if swingT <= windupEnd then
			-- Round 56: anticipation. A short counter-move against the swing first,
			-- then the wind up loads; the counter dies out by the end of the wind up.
			local k = swingT / windupEnd
			local t = Ease.outQuad(k)
			local counter = math.sin(k * math.pi) * math.rad(7) * feel.Counter * side
			return rest + up * t + counter, twistUp * t - counter * 0.5
		elseif swingT <= hitEnd then
			-- Fast strike: the arm carries 7 percent past its end point.
			local t = Ease.inQuad((swingT - windupEnd) / swing.Hit)
			return rest + up + down * over * t, twistUp - twistDown * over * t
		elseif swingT <= total then
			-- Settle: fall back from the overshoot with one small damped wobble.
			local t = (swingT - hitEnd) / swing.Recover
			local back = 1 - Ease.outCubic(t)
			local follow = math.sin(t * math.pi) * (1 - t) * math.rad(16)
			local wobble = math.sin(t * math.pi * 2) * (1 - t) * (1 - t) * math.rad(4) * feel.Settle * 10
			return rest + (up + down * over) * back + follow + wobble, -twistDown * 0.6 * back
		end
		return rest, 0
	end

	local function stepFraction(): number
		local swing = Anim.Player.Chain[swingIndex] or Anim.Player.Swing
		if swingT < 0 then
			return 0
		end
		local windupEnd = swing.Windup
		local hitEnd = windupEnd + swing.Hit
		if swingT <= windupEnd then
			return 0.35 * Ease.outQuad(swingT / windupEnd)
		elseif swingT <= hitEnd then
			return 0.35 + 0.65 * Ease.outCubic((swingT - windupEnd) / swing.Hit)
		end
		return 1
	end

	local function onRender(dt: number)
		if not active then
			return
		end
		if held then
			-- Round 47 hitstop: hold the pose (joints keep their last C0).
			return
		end
		elapsed += dt
		local model, humanoid, root = localCharacter()
		if model == nil or humanoid == nil or root == nil or humanoid.Health <= 0 then
			if character ~= nil then
				restoreJoints()
				character = nil
				joints = {}
			end
			return
		end
		if model ~= character then
			if character ~= nil then
				restoreJoints()
			end
			character = model
			collectJoints(model)
		end

		-- Round 48: dodge timeline from the shared clock. dodging covers travel
		-- and recovery; the Bearer cannot walk or swing until it ends.
		local now = os.clock()
		local dodgeElapsed = now - dodgeStart
		local dodgeTotal = TrialData.Dodge.Duration + TrialData.Dodge.Recovery
		local dodging = dodgeElapsed >= 0 and dodgeElapsed < dodgeTotal
		local dodgeW = 0
		if dodging then
			if dodgeElapsed <= TrialData.Dodge.Duration then
				local t = Ease.clamp01(dodgeElapsed / (TrialData.Dodge.Duration * 0.42))
				dodgeW = Ease.outQuad(t)
			else
				local t = Ease.clamp01((dodgeElapsed - TrialData.Dodge.Duration) / TrialData.Dodge.Recovery)
				dodgeW = (1 - t) * (1 - t)
			end
		end

		-- Run input: Shift on a keyboard, or a far push on the touch stick.
		local shiftDown = UserInputService:IsKeyDown(Enum.KeyCode.LeftShift)
		local wantsRun = shiftDown or touchMagnitude >= 0.88
		local moveDir = humanoid.MoveDirection
		-- Round 60: while the stop ease feeds its own move vector, the body does
		-- not treat that vector as fresh player input.
		local moving = moveDir.Magnitude > 0.05 and releaseLeft <= 0
		local velocity = root.AssemblyLinearVelocity
		local groundSpeed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude

		if dodging then
			-- The server drives the step. Kill drift during travel, and hold the
			-- walk cycle so the legs do not run under the dodge pose.
			if dodgeElapsed <= TrialData.Dodge.Duration and groundSpeed > 0.01 then
				root.AssemblyLinearVelocity = Vector3.new(0, velocity.Y, 0)
				groundSpeed = 0
			end
			moving = false
		end

		-- Round 58: traversal weight, same top speed. Starting ramps at 9/s (the
		-- horizontal speed is capped to the walk or run top speed times the ramp,
		-- never above it); ending eases the horizontal speed to rest at 11/s
		-- (about 0.12 s of glide) and only then snaps to zero.
		if dodging then
			moveRamp = 0
			releaseLeft = 0
			releaseArmed = false
		elseif moving then
			releaseLeft = 0
			releaseArmed = true
			lastGroundTop = (if wantsRun then Anim.Player.Run.Speed else Anim.Player.Walk.Speed) * speedScale
			local md = Vector3.new(moveDir.X, 0, moveDir.Z)
			if md.Magnitude > 0.05 then
				lastMoveDir = md.Unit
			end
			moveRamp = math.min(1, moveRamp + dt * 9)
			if moveRamp < 1 and groundSpeed > 0.05 then
				local top = lastGroundTop
				local cap = top * moveRamp
				local hv = Vector3.new(velocity.X, 0, velocity.Z)
				if hv.Magnitude > cap and hv.Magnitude > 0.01 then
					local capped = hv.Unit * cap
					root.AssemblyLinearVelocity = Vector3.new(capped.X, velocity.Y, capped.Z)
					groundSpeed = cap
				end
			end
		else
			moveRamp = 0
			if groundSpeed > 0.06 and releaseArmed and lastGroundTop > 0 then
				-- Round 60: stop ease through the game's own input, not a root
				-- velocity write. On release WalkSpeed and the move vector ramp
				-- down to zero over 0.12 s, so the Humanoid brakes itself. Full
				-- stop inside 0.15 s. The top speed is never raised.
				releaseLeft = 0.12
				releaseTop = lastGroundTop
				releaseDir = lastMoveDir
				releaseArmed = false
			end
		end
		if not moving and not dodging and releaseLeft > 0 then
			releaseLeft = math.max(0, releaseLeft - dt)
			if releaseLeft > 0 then
				humanoid:Move(releaseDir * (releaseLeft / 0.12), false)
			else
				humanoid:Move(Vector3.zero, false)
				root.AssemblyLinearVelocity = Vector3.new(0, velocity.Y, 0)
				groundSpeed = 0
			end
		end

		local walk = Anim.Player.Walk
		local run = Anim.Player.Run
		-- Round 121 ST-01: Speed steps scale the top walk and run speed.
		local runTop = run.Speed * speedScale
		local walkTop = walk.Speed * speedScale
		if moving then
			runWeight = if wantsRun then 1 else 0
			moveWeight = 1
		else
			runWeight = 0
			moveWeight = 0
			phase = 0
		end
		local speed = if moving then math.max(groundSpeed, if wantsRun then runTop * 0.6 else walkTop * 0.6) else 0
		local releasing = not moving and not dodging and releaseLeft > 0
		local walkSpeed = if dodging
			then 0
			elseif releasing then releaseTop * (releaseLeft / 0.12)
			elseif wantsRun then runTop
			else walkTop
		if humanoid.WalkSpeed ~= walkSpeed then
			humanoid.WalkSpeed = walkSpeed
		end
		local stride = if wantsRun then run.Stride else walk.Stride
		if moving then
			phase = (phase + (speed * dt) / stride) % 1
		end

		-- Swing timing and the small forward step (round 47: chain timings).
		local swingDef = Anim.Player.Chain[swingIndex] or Anim.Player.Swing
		local swinging = swingT >= 0
		if swinging then
			swingT += dt
			if swingT >= swingDef.Total then
				swingT = -1
				swinging = false
			end
		end
		if swinging and not reduceMotion and not dodging then
			local fraction = stepFraction()
			local delta = (fraction - swingStep) * swingDef.Step
			swingStep = fraction
			if delta > 0 then
				root.CFrame = root.CFrame * CFrame.new(0, 0, -delta)
			end
		elseif not swinging then
			swingStep = 0
		end

		-- Idle breathing and the matched walk/run limb swing.
		local idle = Anim.Player.Idle
		local idleWave = math.sin(elapsed / idle.Cycle * math.pi * 2)
		local motionScale = if reduceMotion then 0.25 else 1
		local breath = idleWave * idle.Breath * motionScale
		local legAmp = if runWeight > 0.5 then run.LegSwing else walk.LegSwing
		local armAmp = if runWeight > 0.5 then run.ArmSwing else walk.ArmSwing
		local lean = (if runWeight > 0.5 then run.Lean else walk.Lean) * moveWeight * motionScale
		local bob = (if runWeight > 0.5 then run.Bob else walk.Bob) * moveWeight * motionScale
		local cycle = phase * math.pi * 2
		local legSwing = math.sin(cycle) * legAmp * motionScale
		local armSwing = math.sin(cycle) * armAmp * motionScale
		local bodyLift = math.abs(math.sin(cycle)) * bob
		local armAngle, twist = swingAngle()

		setJoint("LeftHip", legSwing, 0, 0)
		setJoint("RightHip", -legSwing, 0, 0)
		setJoint("LeftShoulder", armSwing + breath * 0.6, 0, 0)
		if swinging then
			setJoint("RightShoulder", armAngle, 0, 0)
			setJoint("Waist", lean * 0.4, twist * 0.8, math.sin(elapsed * 1.6) * idle.Sway * 0.4 * motionScale)
		else
			setJoint("RightShoulder", armAngle - armSwing * 0.55, twist, 0)
			setJoint(
				"Waist",
				lean + breath * 0.3 - bodyLift * 0.25,
				-legSwing * 0.08,
				math.sin(elapsed * 1.6) * idle.Sway * motionScale
			)
		end

		-- Round 48/56: dodge pose and roll. The step direction in the Bearer's
		-- own frame sets the roll axis: forward rolls over the shoulder, a side
		-- step rolls sideways, a backstep rolls away. The body tucks, rolls one
		-- full turn through the 0.24 s step and rises upright in recovery. Reduce
		-- Motion keeps the tuck and drops the turn and the lift.
		if dodging then
			if dodgeBaseRot == nil then
				dodgeBaseRot = root.CFrame.Rotation
				dodgeBaseY = root.Position.Y
			end
			local baseRot = dodgeBaseRot :: CFrame
			local look = baseRot.LookVector
			local fx, fz = look.X, look.Z
			local fl = math.sqrt(fx * fx + fz * fz)
			if fl > 0.01 then
				fx, fz = fx / fl, fz / fl
			else
				fx, fz = 0, -1
			end
			local rx, rz = -fz, fx
			local side = math.clamp(dodgeDirX * rx + dodgeDirZ * rz, -1, 1)
			local fwd = math.clamp(dodgeDirX * fx + dodgeDirZ * fz, -1, 1)
			local motionScaleDodge = if reduceMotion then 0.35 else 1
			local w = dodgeW * motionScaleDodge
			local travel = Ease.clamp01(dodgeElapsed / TrialData.Dodge.Duration)
			local tuck = (math.rad(44) + math.sin(travel * math.pi) * math.rad(16)) * w
			setJoint("Waist", fwd * math.rad(30) * w, side * math.rad(-12) * w, side * math.rad(30) * w)
			setJoint("LeftHip", tuck, 0, 0)
			setJoint("RightHip", -tuck * 0.7, 0, 0)
			setJoint("LeftShoulder", math.rad(-26) * w, 0, math.rad(-16) * w)
			setJoint("RightShoulder", math.rad(-34) * w, 0, math.rad(14) * w)
			local rollT = if reduceMotion then 0 else Ease.inOutCubic(travel)
			local turn = rollT * math.pi * 2
			local roll = baseRot * CFrame.Angles(-fwd * turn, 0, -side * turn)
			local lift = if reduceMotion then 0 else math.sin(travel * math.pi) * 0.85
			local pos = root.Position
			root.CFrame = CFrame.new(pos.X, dodgeBaseY - lift, pos.Z) * roll
		elseif dodgeBaseRot ~= nil then
			-- Back upright at the end of the step.
			local baseRot = dodgeBaseRot :: CFrame
			root.CFrame = CFrame.new(root.Position.X, dodgeBaseY, root.Position.Z) * baseRot
			dodgeBaseRot = nil
		end
	end

	local body: Body
	body = {
		start = function(_self: Body, _trialId: string)
			if active then
				return
			end
			active = true
			swingT = -1
			swingStep = 0
			swingIndex = 1
			held = false
			dodgeStart = -10
			dodgeDirX = 0
			dodgeDirZ = 1
			moveWeight = 0
			runWeight = 0
			phase = 0
			elapsed = 0
			speedScale = 1
			moveRamp = 0
			releaseLeft = 0
			releaseTop = 0
			releaseArmed = true
			releaseDir = Vector3.new(0, 0, -1)
			lastGroundTop = 0
			lastMoveDir = Vector3.new(0, 0, -1)
			local _, humanoid, _ = localCharacter()
			if humanoid ~= nil then
				oldWalkSpeed = humanoid.WalkSpeed
			end
			dodgeBaseRot = nil
			if not bound then
				bound = true
				RunService:BindToRenderStep(RENDER_NAME, Enum.RenderPriority.Character.Value + 1, onRender)
			end
		end,
		stop = function(_self: Body)
			if not active then
				return
			end
			active = false
			if bound then
				bound = false
				RunService:UnbindFromRenderStep(RENDER_NAME)
			end
			restoreJoints()
			local _, humanoid, _ = localCharacter()
			if humanoid ~= nil and oldWalkSpeed ~= nil then
				humanoid.WalkSpeed = oldWalkSpeed
			end
			oldWalkSpeed = nil
			character = nil
			joints = {}
			swingT = -1
			swingStep = 0
			swingIndex = 1
			held = false
			dodgeStart = -10
			dodgeDirX = 0
			dodgeDirZ = 1
			phase = 0
			moveWeight = 0
			runWeight = 0
		end,
		setReduceMotion = function(_self: Body, enabled: boolean)
			reduceMotion = enabled
		end,
		setRunSpeed = function(_self: Body, speed: number)
			if typeof(speed) == "number" and math.isfinite(speed) and speed > 0 then
				speedScale = math.clamp(speed / Anim.Player.Run.Speed, 1, 2)
			end
		end,
		setTouchMove = function(_self: Body, magnitude: number)
			touchMagnitude = magnitude
		end,
		-- Round 47 hitstop: hold the pose while true.
		setHeld = function(_self: Body, value: boolean)
			held = value
		end,
		onEvent = function(_self: Body, eventName: string, data: any)
			if not active then
				return
			end
			if
				eventName == TrialData.Events.Swing
				or eventName == TrialData.Events.Hit
				or eventName == TrialData.Events.Kill
				or eventName == TrialData.Events.Counter
				or eventName == TrialData.Events.PoiseBreak
			then
				swingT = 0
				swingStep = 0
				local index = 1
				if typeof(data) == "table" then
					local raw = (data :: any).swing
					if typeof(raw) == "number" then
						index = math.clamp(math.floor(raw), 1, Anim.Player.ChainCount)
					end
				end
				swingIndex = index
			end
		end,
		-- Round 48: a dodge cancels any swing in flight and starts the dodge pose.
		onDodge = function(_self: Body, now: number, dirX: number, dirZ: number)
			dodgeStart = now
			dodgeDirX = dirX
			dodgeDirZ = dirZ
			swingT = -1
			swingStep = 0
		end,
		destroy = function(_self: Body)
			_self:stop()
		end,
	}
	return body
end

return TrialBody
