--!strict
--[[
	MoveRule.luau (shared, pure)
	The rules behind MoveGuard, the client walk input guard. No Roblox globals,
	so Lune tests the exact code that runs in the game.

	The guard exists because the default Roblox controls can end up "on" but not
	delivering keys: Controls:Disable() and Controls:Enable() unbind and rebind
	the move actions, and two scripts touching that state (the cutscene, the
	trial touch swap) can leave the player unable to walk. The guard checks every
	frame whether a held WASD key is actually producing movement, drives the
	humanoid itself when it is not, and asks the default controls to bind again.

	Rules:
	  * shouldDrive: the player holds a move key, the camera is not parked
	    (cutscene, menu), no trial card or kiosk is open, no text box has focus,
	    and the character is alive, free, standing and not seated.
	  * needsDrive: the key is down but the humanoid's MoveDirection does not
	    point where the key asks (zero, or under half aligned).
	  * repairAction: "none" when movement is delivered, "enable" when the
	    controls were switched off, "rebind" when they claim to be on but the
	    actions are unbound (Disable then Enable rebinds them).
--]]

local MoveRule = {}

-- Seconds between two repair attempts while keys are not delivered.
MoveRule.RepairInterval = 1.0
-- Alignment (dot product) under which delivery counts as broken.
MoveRule.AlignThreshold = 0.5
-- MoveDirection magnitude under which the humanoid counts as not moving.
MoveRule.MoveThreshold = 0.1
-- Round 117 INP-01: left stick deadzone and top magnitude. Resting drift under
-- the deadzone is ignored, and the result never passes magnitude 1 so a stick
-- player stays inside the same server walk/run budget as a keyboard player.
MoveRule.StickDeadzone = 0.18

export type InputState = {
	keyDown: boolean,
	cameraScriptable: boolean,
	cardOpen: boolean,
	textFocused: boolean,
	dead: boolean,
	anchored: boolean,
	seated: boolean,
	platformStand: boolean,
}

-- Camera-local key vector: x is strafe (right positive), z is forward (W positive).
function MoveRule.keyVector(
	forwardDown: boolean,
	backDown: boolean,
	leftDown: boolean,
	rightDown: boolean
): (number, number)
	local x = (if rightDown then 1 else 0) - (if leftDown then 1 else 0)
	local z = (if forwardDown then 1 else 0) - (if backDown then 1 else 0)
	return x, z
end

-- Round 117 INP-01: gamepad left stick vector. x is strafe (right positive),
-- y is forward (up positive), matching keyVector and Humanoid:Move input.
-- Returns the scaled vector and its magnitude (0 to 1).
function MoveRule.stickVector(x: number, y: number, deadzone: number?): (number, number, number)
	local dz = deadzone or MoveRule.StickDeadzone
	local sx = math.clamp(x, -1, 1)
	local sy = math.clamp(y, -1, 1)
	local magnitude = math.sqrt(sx * sx + sy * sy)
	if magnitude < dz or magnitude < 0.0001 then
		return 0, 0, 0
	end
	local directionX = sx / magnitude
	local directionY = sy / magnitude
	local scaled = math.clamp((magnitude - dz) / math.max(0.0001, 1 - dz), 0, 1)
	return directionX * scaled, directionY * scaled, scaled
end

function MoveRule.shouldDrive(state: InputState): boolean
	if not state.keyDown then
		return false
	end
	if state.cameraScriptable or state.cardOpen or state.textFocused then
		return false
	end
	if state.dead or state.anchored or state.seated or state.platformStand then
		return false
	end
	return true
end

-- True when the held key is not producing movement, so the guard must drive.
function MoveRule.needsDrive(keyX: number, keyZ: number, moveX: number, moveZ: number): boolean
	if keyX == 0 and keyZ == 0 then
		return false
	end
	local keyLen = math.sqrt(keyX * keyX + keyZ * keyZ)
	local moveLen = math.sqrt(moveX * moveX + moveZ * moveZ)
	if moveLen < MoveRule.MoveThreshold then
		return true
	end
	local dot = (keyX * moveX + keyZ * moveZ) / (keyLen * moveLen)
	return dot < MoveRule.AlignThreshold
end

function MoveRule.repairAction(controlsEnabled: boolean, needsDriveNow: boolean): string
	if not needsDriveNow then
		return "none"
	end
	if not controlsEnabled then
		return "enable"
	end
	return "rebind"
end

return MoveRule
