--!strict
--[[
	MoveCheck.luau (server/Trial)
	Round 112 SEC-01: server movement check.

	Once per tick, for active trial rooms only, compare each Bearer's flat
	position with the last accepted position and the speed the trial rules
	allow for the current state:
	  * walk/run: Anim.Player.Run.Speed (24 studs/s)
	  * dodge: walk plus Dodge.Distance / Dodge.Duration, with a short grace
	  * knockback: walk plus Knockback.Cap / Knockback.Duration, with a short grace
	  * server teleport/entry: the accepted point is reset, so the server's own
	    moves (room entry, hub return, bounds resets, Trial Two break, respawn)
	    are never flagged.

	Flat displacement only: a normal Roblox jump stays legal and the room
	bounds checks still catch leaving the room vertically. A violation snaps
	the root back to the last accepted position and counts it. Three violations
	within ViolationWindow refuse swings and dodges for BlockSeconds and log
	one line with the distance and state. No player is kicked.
--]]
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Anim = require(Shared:WaitForChild("Anim"))
local TrialData = require(Shared:WaitForChild("TrialData"))

export type TrialState = {
	player: { Name: string },
	phase: string,
	moveReady: boolean,
	moveSeeded: boolean,
	moveRoot: any?,
	moveX: number,
	moveY: number,
	moveZ: number,
	moveAt: number,
	moveGraceUntil: number,
	moveGraceState: string,
	moveViolations: number,
	moveFirstAt: number,
	moveBlockedUntil: number,
	moveLastDistance: number,
	moveLastState: string,
	move: any?,
	-- Round 121 ST-01: server walk speed from the bought Speed steps.
	walkSpeed: number?,
}

export type RoomState = {
	members: { [any]: TrialState },
}

local MoveCheck = {}

MoveCheck.WalkSpeed = Anim.Player.Run.Speed
MoveCheck.DodgeSpeed = TrialData.Dodge.Distance / math.max(0.01, TrialData.Dodge.Duration)
MoveCheck.KnockSpeed = TrialData.Knockback.Cap / math.max(0.01, TrialData.Knockback.Duration)
MoveCheck.Tolerance = 1.15
MoveCheck.Pad = 0.25
MoveCheck.GraceAfterDodge = TrialData.Dodge.Duration + 0.5
MoveCheck.GraceAfterKnock = TrialData.Knockback.Duration + 0.4
MoveCheck.GraceAfterTeleport = 1.0
MoveCheck.ViolationWindow = 2.0
MoveCheck.BlockSeconds = 3.0
MoveCheck.MaxElapsed = 0.5
MoveCheck.BlockedViolations = 3

local rootOf: any = nil
local logger: ((string) -> ())? = nil

function MoveCheck.setLogger(fn: ((string) -> ())?)
	logger = fn
end

function MoveCheck.speedFor(state: string, walkSpeed: number?): number
	-- Round 121 ST-01: the trial's own walk speed (Speed steps) when present.
	local walk = if typeof(walkSpeed) == "number"
			and math.isfinite(walkSpeed)
			and walkSpeed > 0
		then walkSpeed
		else MoveCheck.WalkSpeed
	if state == "dodge" then
		return walk + MoveCheck.DodgeSpeed
	elseif state == "knockback" then
		return walk + MoveCheck.KnockSpeed
	end
	return walk
end

-- Maximum flat studs allowed for one step of dt seconds in this state.
function MoveCheck.allowance(state: string, dt: number, walkSpeed: number?): number
	local safeDt = math.clamp(dt, 0, MoveCheck.MaxElapsed)
	local allowed = MoveCheck.speedFor(state, walkSpeed) * safeDt * MoveCheck.Tolerance + MoveCheck.Pad
	if state == "knockback" then
		allowed = math.max(allowed, TrialData.Knockback.Cap + MoveCheck.Pad)
	end
	return allowed
end

function MoveCheck.classify(trial: TrialState, now: number): string
	local move = trial.move
	if move ~= nil then
		return if move.kind == "Dodge" then "dodge" else "knockback"
	end
	if now < trial.moveGraceUntil then
		return trial.moveGraceState
	end
	return "walk"
end

function MoveCheck.blocked(trial: TrialState, now: number): boolean
	return now < trial.moveBlockedUntil
end

local function seed(trial: TrialState, root: any, now: number, state: string, graceSeconds: number)
	local p = root.Position
	trial.moveSeeded = true
	trial.moveRoot = root
	trial.moveX = p.X
	trial.moveY = p.Y
	trial.moveZ = p.Z
	trial.moveAt = now
	trial.moveGraceUntil = now + graceSeconds
	trial.moveGraceState = state
end

-- The server moved this Bearer (entry, respawn, bounds reset, break deck).
-- Reset the accepted point to the new position; never count the move.
function MoveCheck.forgive(player: any, trial: TrialState?, state: string?, now: number?)
	if trial == nil then
		return
	end
	local clock = if now ~= nil then now else os.clock()
	local root = if rootOf ~= nil then rootOf(player) else nil
	if root == nil then
		trial.moveSeeded = false
		trial.moveRoot = nil
		return
	end
	seed(trial, root, clock, state or "teleport", MoveCheck.GraceAfterTeleport)
end

function MoveCheck.noteDodge(trial: TrialState, now: number)
	local untilAt = now + MoveCheck.GraceAfterDodge
	if untilAt > trial.moveGraceUntil then
		trial.moveGraceUntil = untilAt
		trial.moveGraceState = "dodge"
	end
end

function MoveCheck.noteKnockback(trial: TrialState, now: number)
	local untilAt = now + MoveCheck.GraceAfterKnock
	if untilAt > trial.moveGraceUntil then
		trial.moveGraceUntil = untilAt
		trial.moveGraceState = "knockback"
	end
end

local function logBlocked(trial: TrialState, distance: number, state: string)
	local message =
		string.format("[MoveCheck] blocked player=%s distance=%.2f state=%s", trial.player.Name, distance, state)
	if logger ~= nil then
		logger(message)
	else
		warn(message)
	end
end

-- Compare one root with its last accepted point. No tables are created on the
-- legal path. Returns true when the Bearer was snapped back.
function MoveCheck.checkMember(trial: TrialState, root: any, now: number): boolean
	if not trial.moveSeeded or trial.moveRoot ~= root then
		seed(trial, root, now, "teleport", MoveCheck.GraceAfterTeleport)
		return false
	end
	local elapsed = now - trial.moveAt
	if elapsed <= 0 then
		return false
	end
	trial.moveAt = now
	local p = root.Position
	local px, py, pz = p.X, p.Y, p.Z
	local state = MoveCheck.classify(trial, now)
	-- Round 121 ST-01: the allowance uses the trial's server walk speed.
	local allowed = MoveCheck.allowance(state, elapsed, trial.walkSpeed)
	local dx = px - trial.moveX
	local dz = pz - trial.moveZ
	local distance = math.sqrt(dx * dx + dz * dz)
	if distance <= allowed then
		trial.moveX = px
		trial.moveY = py
		trial.moveZ = pz
		return false
	end
	trial.moveLastDistance = distance
	trial.moveLastState = state
	local rotation = root.CFrame.Rotation
	root.CFrame = CFrame.new(trial.moveX, trial.moveY, trial.moveZ) * rotation
	root.AssemblyLinearVelocity = Vector3.zero
	if now < trial.moveBlockedUntil then
		trial.moveViolations = 0
		trial.moveFirstAt = 0
		return true
	end
	if trial.moveViolations == 0 or now - trial.moveFirstAt > MoveCheck.ViolationWindow then
		trial.moveFirstAt = now
		trial.moveViolations = 1
	else
		trial.moveViolations += 1
	end
	if trial.moveViolations >= MoveCheck.BlockedViolations then
		trial.moveBlockedUntil = now + MoveCheck.BlockSeconds
		trial.moveViolations = 0
		trial.moveFirstAt = 0
		logBlocked(trial, distance, state)
	end
	return true
end

-- One pass over the Bearers in one active room. Never reads the server player
-- list. room.members is iterated directly so no list table is allocated.
function MoveCheck.checkRoom(room: RoomState, now: number?)
	local clock = if now ~= nil then now else os.clock()
	for _, member in room.members do
		if member.moveReady and member.phase == "Active" then
			local root = rootOf(member.player)
			if root ~= nil then
				-- Round 121 ST-01: checkMember reads member.walkSpeed inside allowance.
				MoveCheck.checkMember(member, root, clock)
			end
		end
	end
end

function MoveCheck.install(S: any)
	S.noteDodge = MoveCheck.noteDodge
	S.noteKnockback = MoveCheck.noteKnockback
	S.forgiveMove = MoveCheck.forgive
	S.moveBlocked = MoveCheck.blocked
	S.checkMoves = MoveCheck.checkRoom
end

function MoveCheck.bind(S: any)
	rootOf = S.rootOf
end

return MoveCheck
