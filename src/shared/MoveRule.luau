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
