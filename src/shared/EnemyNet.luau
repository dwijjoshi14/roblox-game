--!strict
--[[
	EnemyNet.luau (shared)
	Round 113 NET-01: compact enemy state packets and client interpolation.

	The server owns each enemy's root position, facing, state, animation bob
	clock and state clock. It sends one row per living enemy at 10 Hz, or at
	once when a state changes. The row is a flat array of nine numbers:
		[1] id
		[2] x  [3] y  [4] z
		[5] facing X  [6] facing Z (flat unit vector)
		[7] state code (1 Walk, 2 Windup, 3 Stagger)
		[8] animation clock (enemy.bob, radians)
		[9] state clock (seconds in the current state)

	The client keeps one Motion per rig and blends from the displayed pose to
	each new row over PACKET_INTERVAL. Late or dropped rows are bridged by a
	short capped extrapolation, huge jumps are rejected, and a segment never
	moves faster than 1.35 times the enemy's real walk speed. Two clients fed
	the same rows at the same times produce the same positions and clocks.

	Pure math only: no Roblox APIs, so Lune specs run it directly.
--]]

export type Motion = {
	seeded: boolean,
	rejected: number,
	-- Last accepted server sample, used for the jump guard.
	srvX: number,
	srvY: number,
	srvZ: number,
	lastRecvAt: number,
	-- Current interpolation segment, from the display at the previous push.
	fromX: number,
	fromY: number,
	fromZ: number,
	toX: number,
	toY: number,
	toZ: number,
	fromFx: number,
	fromFz: number,
	toFx: number,
	toFz: number,
	fromClock: number,
	toClock: number,
	segStart: number,
	segDuration: number,
	vx: number,
	vy: number,
	vz: number,
	vClock: number,
	-- Displayed values after the latest evaluate.
	x: number,
	y: number,
	z: number,
	fx: number,
	fz: number,
	clock: number,
	-- State clock: seconds in the current state, advanced at 1x.
	state: number,
	stateClock: number,
	stateClockBase: number,
	stateRecvAt: number,
	-- 0 to 1 blend after a state change; client can use this or approach().
	stateMix: number,
	stateChangedAt: number,
}

local EnemyNet = {}

EnemyNet.SEND_HZ = 10
EnemyNet.SEND_INTERVAL = 1 / EnemyNet.SEND_HZ
-- One packet step. A new row is reached over this interval, then short
-- extrapolation carries a late row without freezing the enemy.
EnemyNet.PACKET_INTERVAL = 0.1
EnemyNet.MAX_EXTRAPOLATE = 0.25
-- A segment never runs faster than this multiple of the enemy's walk speed.
EnemyNet.SPEED_SLACK = 1.35
-- Seconds for a state change to blend in (or out) on the client pose.
EnemyNet.STATE_BLEND_SECONDS = 0.14
-- Default jump-guard speed when a caller does not pass the enemy speed.
EnemyNet.MAX_SPEED = 12

EnemyNet.STATE_WALK = 1
EnemyNet.STATE_WINDUP = 2
-- Round 116 CMB-02: server poise stagger state. The client draws the dip and
-- pauses the walk from this state row.
EnemyNet.STATE_STAGGER = 3

EnemyNet.STATE_CODES = {
	Walk = EnemyNet.STATE_WALK,
	Windup = EnemyNet.STATE_WINDUP,
	Stagger = EnemyNet.STATE_STAGGER,
}

EnemyNet.STATE_NAMES = {
	[EnemyNet.STATE_WALK] = "Walk",
	[EnemyNet.STATE_WINDUP] = "Windup",
	[EnemyNet.STATE_STAGGER] = "Stagger",
}

function EnemyNet.stateCode(name: string): number?
	return (EnemyNet.STATE_CODES :: any)[name]
end

function EnemyNet.stateName(code: number): string?
	return (EnemyNet.STATE_NAMES :: any)[code]
end

-- Build one wire row. The server calls this per living enemy per send.
function EnemyNet.pack(
	id: number,
	x: number,
	y: number,
	z: number,
	fx: number,
	fz: number,
	state: number | string,
	clock: number,
	stateClock: number
): { number }
	local code = if type(state) == "number" then state else (EnemyNet.stateCode(state) or EnemyNet.STATE_WALK)
	return { id, x, y, z, fx, fz, code, clock, stateClock }
end

function EnemyNet.newMotion(): Motion
	return {
		seeded = false,
		rejected = 0,
		srvX = 0,
		srvY = 0,
		srvZ = 0,
		lastRecvAt = 0,
		fromX = 0,
		fromY = 0,
		fromZ = 0,
		toX = 0,
		toY = 0,
		toZ = 0,
		fromFx = 0,
		fromFz = -1,
		toFx = 0,
		toFz = -1,
		fromClock = 0,
		toClock = 0,
		segStart = 0,
		segDuration = EnemyNet.PACKET_INTERVAL,
		vx = 0,
		vy = 0,
		vz = 0,
		vClock = 0,
		x = 0,
		y = 0,
		z = 0,
		fx = 0,
		fz = -1,
		clock = 0,
		state = EnemyNet.STATE_WALK,
		stateClock = 0,
		stateClockBase = 0,
		stateRecvAt = 0,
		stateMix = 1,
		stateChangedAt = -10,
	}
end

local function finite(n: any): boolean
	return type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge
end

local function normalizeFacing(fx: number, fz: number, fallbackX: number, fallbackZ: number): (number, number)
	local len = math.sqrt(fx * fx + fz * fz)
	if len > 0.001 then
		return fx / len, fz / len
	end
	local fallbackLen = math.sqrt(fallbackX * fallbackX + fallbackZ * fallbackZ)
	if fallbackLen > 0.001 then
		return fallbackX / fallbackLen, fallbackZ / fallbackLen
	end
	return 0, -1
end

-- Frame-rate independent blend for a value that must ease to a target rather
-- than snap (the client's windup charge). dt is seconds.
function EnemyNet.approach(current: number, target: number, dt: number, blendSeconds: number?): number
	local blend = blendSeconds or EnemyNet.STATE_BLEND_SECONDS
	if blend <= 0 or dt <= 0 then
		return current
	end
	local k = 1 - math.exp(-dt / blend)
	return current + (target - current) * k
end

-- Advance the displayed values from the current segment at client time now.
-- Returns false until the first row has seeded the motion.
function EnemyNet.evaluate(motion: Motion, now: number): boolean
	if not motion.seeded then
		return false
	end
	local duration = math.max(0.0001, motion.segDuration)
	local elapsed = now - motion.segStart
	local alpha = math.clamp(elapsed / duration, 0, 1)
	local overtime = math.max(0, elapsed - duration)
	local extra = math.min(overtime, EnemyNet.MAX_EXTRAPOLATE)
	motion.x = motion.fromX + (motion.toX - motion.fromX) * alpha + motion.vx * extra
	motion.y = motion.fromY + (motion.toY - motion.fromY) * alpha + motion.vy * extra
	motion.z = motion.fromZ + (motion.toZ - motion.fromZ) * alpha + motion.vz * extra
	motion.clock = motion.fromClock + (motion.toClock - motion.fromClock) * alpha + motion.vClock * extra
	local fx = motion.fromFx + (motion.toFx - motion.fromFx) * alpha
	local fz = motion.fromFz + (motion.toFz - motion.fromFz) * alpha
	motion.fx, motion.fz = normalizeFacing(fx, fz, motion.toFx, motion.toFz)
	motion.stateClock = math.max(0, motion.stateClockBase + (now - motion.stateRecvAt))
	motion.stateMix = math.clamp((now - motion.stateChangedAt) / EnemyNet.STATE_BLEND_SECONDS, 0, 1)
	return true
end

-- Accept one server row and start a fresh interpolation segment from the
-- currently displayed pose. Returns false only for a rejected jump or a bad
-- row; a rejected row leaves the motion untouched so the enemy cannot teleport.
function EnemyNet.push(motion: Motion, row: any, now: number, maxSpeed: number?): boolean
	if type(row) ~= "table" then
		return false
	end
	local id = row[1]
	local x = row[2]
	local y = row[3]
	local z = row[4]
	local fx = row[5]
	local fz = row[6]
	local state = row[7]
	local clock = row[8]
	local stateClock = row[9]
	if
		not finite(id)
		or not finite(x)
		or not finite(y)
		or not finite(z)
		or not finite(fx)
		or not finite(fz)
		or not finite(state)
		or not finite(clock)
		or not finite(stateClock)
	then
		return false
	end
	local speed = if maxSpeed ~= nil and maxSpeed > 0 then maxSpeed else EnemyNet.MAX_SPEED
	local nfx, nfz = normalizeFacing(fx, fz, motion.toFx, motion.toFz)
	local safeStateClock = math.max(0, stateClock)

	if not motion.seeded then
		motion.seeded = true
		motion.srvX, motion.srvY, motion.srvZ = x, y, z
		motion.lastRecvAt = now
		motion.fromX, motion.fromY, motion.fromZ = x, y, z
		motion.toX, motion.toY, motion.toZ = x, y, z
		motion.fromFx, motion.fromFz = nfx, nfz
		motion.toFx, motion.toFz = nfx, nfz
		motion.fromClock, motion.toClock = clock, clock
		motion.segStart = now
		motion.segDuration = EnemyNet.PACKET_INTERVAL
		motion.vx, motion.vy, motion.vz, motion.vClock = 0, 0, 0, 0
		motion.x, motion.y, motion.z = x, y, z
		motion.fx, motion.fz = nfx, nfz
		motion.clock = clock
		motion.state = state
		motion.stateClock = safeStateClock
		motion.stateClockBase = safeStateClock
		motion.stateRecvAt = now
		motion.stateMix = 1
		motion.stateChangedAt = now - EnemyNet.STATE_BLEND_SECONDS
		return true
	end

	local gap = now - motion.lastRecvAt
	if gap < 0.1 then
		gap = 0.1
	end
	local dx = x - motion.srvX
	local dy = y - motion.srvY
	local dz = z - motion.srvZ
	local dist = math.sqrt(dx * dx + dy * dy + dz * dz)
	local allowed = speed * gap * 1.5 + 1.5
	if dist > allowed then
		motion.rejected += 1
		return false
	end

	-- Advance to now so the next segment starts where the enemy is drawn.
	EnemyNet.evaluate(motion, now)
	motion.fromX, motion.fromY, motion.fromZ = motion.x, motion.y, motion.z
	motion.fromFx, motion.fromFz = motion.fx, motion.fz
	motion.fromClock = motion.clock
	motion.toX, motion.toY, motion.toZ = x, y, z
	motion.toFx, motion.toFz = nfx, nfz
	motion.toClock = clock
	local mx = x - motion.fromX
	local my = y - motion.fromY
	local mz = z - motion.fromZ
	local moveDist = math.sqrt(mx * mx + my * my + mz * mz)
	-- At 10 Hz a normal step finishes in PACKET_INTERVAL. After a long gap the
	-- duration grows so the catch-up speed stays bounded and never teleports.
	local duration = math.max(EnemyNet.PACKET_INTERVAL, moveDist / (speed * EnemyNet.SPEED_SLACK))
	motion.segStart = now
	motion.segDuration = duration
	motion.vx = mx / duration
	motion.vy = my / duration
	motion.vz = mz / duration
	motion.vClock = (clock - motion.fromClock) / duration
	motion.srvX, motion.srvY, motion.srvZ = x, y, z
	motion.lastRecvAt = now

	if state ~= motion.state then
		motion.state = state
		motion.stateChangedAt = now
		motion.stateMix = 0
	end
	motion.stateClockBase = safeStateClock
	motion.stateRecvAt = now
	motion.stateClock = safeStateClock
	return true
end

return EnemyNet
