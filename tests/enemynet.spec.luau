--!strict
--[[
	Round 113 NET-01 enemy state packet and interpolation specs. Runs with Lune:
		lune run tests/enemynet.spec.luau

	Covers:
	  * row encoding and state codes
	  * interpolation between the last two positions, facing and clock
	  * a dropped update: short extrapolation, then a smooth blend to the next row
	  * a huge jump is rejected and never teleports the enemy
	  * state clock resets on a state change and advances at 1x
	  * a late state change blends the windup charge instead of snapping
	  * two clients fed the same rows see the same walk clock and position
	  * server sends at 10 Hz or on a state change, and no longer poses on the server
--]]

local fs = require("@lune/fs")

local EnemyNet = require("../src/shared/EnemyNet")

local failures = 0

local function check(name: string, condition: boolean)
	if not condition then
		failures += 1
		print(`FAIL {name}`)
	end
end

local function near(a: number, b: number, eps: number?): boolean
	return math.abs(a - b) <= (eps or 0.0001)
end

local function row(
	id: number,
	x: number,
	z: number,
	fx: number,
	fz: number,
	state: string,
	clock: number,
	stateClock: number
)
	return EnemyNet.pack(id, x, 0.45, z, fx, fz, state, clock, stateClock)
end

-- Encoding and round trip.
do
	local r = EnemyNet.pack(4, 1, 0.45, -2, 0, -1, "Windup", 3.25, 0.4)
	check("pack row has nine numbers", #r == 9)
	check("pack keeps id", r[1] == 4)
	check("pack keeps position", r[2] == 1 and r[3] == 0.45 and r[4] == -2)
	check("pack keeps facing", r[5] == 0 and r[6] == -1)
	check("pack maps Windup code", r[7] == EnemyNet.STATE_WINDUP)
	check("pack keeps clocks", r[8] == 3.25 and r[9] == 0.4)
	check("state code round trip", EnemyNet.stateCode("Walk") == 1 and EnemyNet.stateCode("Windup") == 2)
	check("state name round trip", EnemyNet.stateName(1) == "Walk" and EnemyNet.stateName(2) == "Windup")
	check("unknown state code is nil", EnemyNet.stateCode("Nope") == nil)
end

-- Walking interpolation between the last two positions.
do
	local m = EnemyNet.newMotion()
	check("unseeded evaluate returns false", EnemyNet.evaluate(m, 0) == false)
	check("first row seeds", EnemyNet.push(m, row(1, 0, 0, 0, -1, "Walk", 1.0, 0.0), 0, 8))
	EnemyNet.evaluate(m, 0)
	check("seed shows first position", near(m.x, 0) and near(m.z, 0))
	-- Next row 0.8 studs forward at 10 Hz.
	check("second row accepted", EnemyNet.push(m, row(1, 0, -0.8, 0, -1, "Walk", 1.4, 0.1), 0.1, 8))
	EnemyNet.evaluate(m, 0.1)
	check("new segment starts at last shown pose", near(m.z, 0))
	EnemyNet.evaluate(m, 0.15)
	check("midpoint is halfway", near(m.z, -0.4, 0.01))
	EnemyNet.evaluate(m, 0.2)
	check("segment end reaches new position", near(m.z, -0.8, 0.01))
	check("clock interpolates with position", near(m.clock, 1.4, 0.01))
	check("state clock advances at 1x", near(m.stateClock, 0.2, 0.01))
end

-- Facing interpolation stays a unit vector.
do
	local m = EnemyNet.newMotion()
	EnemyNet.push(m, row(1, 0, 0, 1, 0, "Walk", 0, 0), 0, 8)
	EnemyNet.push(m, row(1, 0, 0, 0, -1, "Walk", 0.1, 0.1), 0.1, 8)
	EnemyNet.evaluate(m, 0.15)
	local len = math.sqrt(m.fx * m.fx + m.fz * m.fz)
	check("facing stays unit length mid blend", near(len, 1, 0.001))
	check("facing blends both axes", m.fx > 0.5 and m.fz < -0.5)
	EnemyNet.evaluate(m, 0.2)
	check("facing reaches new direction", near(m.fx, 0) and near(m.fz, -1))
end

-- Dropped update: one missing packet, then the next row arrives.
do
	local m = EnemyNet.newMotion()
	local speed = 8
	EnemyNet.push(m, row(1, 0, 0, 0, -1, "Walk", 0, 0), 0, speed)
	EnemyNet.push(m, row(1, 0, -0.8, 0, -1, "Walk", 0.35, 0.1), 0.1, speed)
	EnemyNet.evaluate(m, 0.2)
	check("at packet end enemy is at row 1", near(m.z, -0.8, 0.01))
	-- No row arrives at 0.2; at 0.25 the enemy extrapolates forward smoothly.
	EnemyNet.evaluate(m, 0.25)
	local extrapolated = m.z
	check("late row does not freeze the enemy", extrapolated < -0.8 - 0.2)
	-- No row at 0.2 either: by 0.3 extrapolation reaches the missing row 2 spot.
	EnemyNet.evaluate(m, 0.3)
	local beforePush = m.z
	check("extrapolation reaches the dropped row spot", near(beforePush, -1.6, 0.05))
	-- Row 3 arrives at 0.3, two steps ahead of row 1.
	check("next row after drop accepted", EnemyNet.push(m, row(1, 0, -2.4, 0, -1, "Walk", 1.05, 0.3), 0.3, speed))
	EnemyNet.evaluate(m, 0.3)
	check("no jump at the dropped row boundary", near(m.z, beforePush, 0.01))
	EnemyNet.evaluate(m, 0.35)
	check("blends from extrapolated point to new row", m.z < beforePush and m.z > -2.4)
	EnemyNet.evaluate(m, 0.4)
	check("reaches new row after drop", near(m.z, -2.4, 0.01))
	EnemyNet.evaluate(m, 0.35)
	check("blends from extrapolated point to new row", m.z < extrapolated and m.z > -2.4)
end

-- Long dropped stretch: catch-up is bounded, never a teleport across the room.
do
	local m = EnemyNet.newMotion()
	local speed = 8
	EnemyNet.push(m, row(1, 0, 0, 0, -1, "Walk", 0, 0), 0, speed)
	EnemyNet.evaluate(m, 0.1)
	-- Two seconds pass with no rows; enemy is now 16 studs away.
	local lastZ = m.z
	check("far row accepted at bounded speed", EnemyNet.push(m, row(1, 0, -16, 0, -1, "Walk", 7, 2), 2.1, speed))
	local maxStep = speed * EnemyNet.SPEED_SLACK * 0.016 + 0.001
	local z = m.z
	for step = 1, 30 do
		EnemyNet.evaluate(m, 2.1 + step * 0.016)
		local moved = math.abs(m.z - z)
		check("per-frame catch-up stays bounded", moved <= maxStep)
		z = m.z
		if step == 2 then
			check("catch-up has not teleported on the first frames", math.abs(z - lastZ) < 0.75)
		end
	end
end

-- A huge jump row is rejected; the enemy continues from its old position.
do
	local m = EnemyNet.newMotion()
	EnemyNet.push(m, row(1, 0, 0, 0, -1, "Walk", 0, 0), 0, 8)
	EnemyNet.evaluate(m, 0.05)
	check("huge jump rejected", EnemyNet.push(m, row(1, 100, 0, 0, -1, "Walk", 0.5, 0.1), 0.1, 8) == false)
	check("rejected jump counted", m.rejected == 1)
	EnemyNet.evaluate(m, 0.1)
	check("enemy stayed near old position", near(m.x, 0, 0.01) and near(m.z, 0, 0.01))
	-- A valid row after the rejected one is accepted.
	check("valid row accepted after rejection", EnemyNet.push(m, row(1, 0, -0.8, 0, -1, "Walk", 0.4, 0.2), 0.2, 8))
end

-- State clock: advances at 1x, resets on state change, keeps server progress on
-- a late state change.
do
	local m = EnemyNet.newMotion()
	EnemyNet.push(m, row(1, 0, 0, 0, -1, "Walk", 1, 0.4), 0, 8)
	EnemyNet.evaluate(m, 0.05)
	check("state clock advances mid packet", near(m.stateClock, 0.45, 0.01))
	EnemyNet.push(m, row(1, 0, 0, 0, -1, "Windup", 1.35, 0.0), 0.1, 8)
	EnemyNet.evaluate(m, 0.1)
	check("state code changes", m.state == EnemyNet.STATE_WINDUP)
	check("state clock resets to zero", near(m.stateClock, 0))
	EnemyNet.evaluate(m, 0.25)
	check("state clock advances after reset", near(m.stateClock, 0.15))
	-- Back to Walk, then a late Windup row: server was already 0.25 s in.
	EnemyNet.push(m, row(1, 0, 0, 0, -1, "Walk", 1.6, 0.0), 0.3, 8)
	EnemyNet.evaluate(m, 0.3)
	EnemyNet.push(m, row(1, 0, 0, 0, -1, "Windup", 2, 0.25), 0.4, 8)
	EnemyNet.evaluate(m, 0.4)
	check("late state change keeps server progress", near(m.stateClock, 0.25))
	check("state blend restarts on change", m.stateMix == 0)
	EnemyNet.evaluate(m, 0.47)
	check("state blend moves toward one", m.stateMix > 0 and m.stateMix < 1)
end

-- Late state change blend: the client pose charge eases in instead of snapping.
do
	local target = 0.8
	local shown = 0
	shown = EnemyNet.approach(shown, target, 1 / 60, EnemyNet.STATE_BLEND_SECONDS)
	check("late state blend does not snap on first frame", shown > 0 and shown < target * 0.2)
	local prev = shown
	for _ = 1, 120 do
		shown = EnemyNet.approach(shown, target, 1 / 60, EnemyNet.STATE_BLEND_SECONDS)
		check("state blend is monotonic", shown >= prev)
		prev = shown
	end
	check("state blend reaches target", near(shown, target, 0.001))
	local decay = EnemyNet.approach(0.9, 0, 1 / 60, EnemyNet.STATE_BLEND_SECONDS)
	check("windup ending eases charge out, not snap", decay > 0.7 and decay < 0.9)
end

-- Two clients fed the same rows see the same walk.
do
	local a = EnemyNet.newMotion()
	local b = EnemyNet.newMotion()
	local samples = {
		row(3, 1, 2, 0, -1, "Walk", 5.0, 0.2),
		row(3, 1, 1.2, 0, -1, "Walk", 5.35, 0.3),
		row(3, 1, 0.4, 0, -1, "Windup", 5.7, 0.05),
	}
	for i, r in samples do
		local t = (i - 1) * 0.1
		EnemyNet.push(a, r, t, 8)
		EnemyNet.push(b, r, t, 8)
	end
	for _, t in { 0.05, 0.12, 0.18, 0.25 } do
		EnemyNet.evaluate(a, t)
		EnemyNet.evaluate(b, t)
		check("two clients agree on position", near(a.x, b.x) and near(a.y, b.y) and near(a.z, b.z))
		check("two clients agree on facing", near(a.fx, b.fx) and near(a.fz, b.fz))
		check("two clients agree on walk clock", near(a.clock, b.clock))
		check("two clients agree on state clock", near(a.stateClock, b.stateClock))
	end
end

-- Source wiring: server broadcasts, no server pose functions, remote wired.
local serverSource = fs.readFile("src/server/Trial/EnemyBrain.luau")
local combatSource = fs.readFile("src/server/Trial/Combat.luau")
local clientSource = fs.readFile("src/client/Trial/TrialEnemyAnim.luau")
local controllerSource = fs.readFile("src/client/Trial/TrialController.luau")
local netSource = fs.readFile("src/shared/Net.luau")
local configSource = fs.readFile("src/shared/Config.luau")

local function has(text: string, needle: string): boolean
	return string.find(text, needle, 1, true) ~= nil
end

check("server no longer defines poseSilt", not has(serverSource, "local function poseSilt"))
check("server no longer defines poseMoth", not has(serverSource, "local function poseMoth"))
check("server no longer defines poseEnemy", not has(serverSource, "local function poseEnemy"))
check("server has no PivotTo inside updateDying", not has(serverSource, "dying.rig.model:PivotTo"))
check(
	"server broadcasts enemy rows",
	has(serverSource, "EnemyNet.pack(") and has(serverSource, "broadcastEnemies(room)")
)
check("server broadcasts on state change", has(combatSource, "broadcastEnemies(room, true)"))
check("server resets state clock on state change", has(serverSource, "enemy.stateClock = 0"))
check(
	"remote is configured",
	has(configSource, 'TrialEnemyState = "TrialEnemyState"') and has(netSource, "TrialEnemyState = getRemote")
)
check(
	"client listens for enemy state packets",
	has(controllerSource, "Net.TrialEnemyState.OnClientEvent") and has(controllerSource, ":onPacket(")
)
check(
	"client uses shared EnemyNet",
	has(clientSource, ':WaitForChild("EnemyNet")') and has(clientSource, "EnemyNet.push(")
)
check(
	"client does not read server-updated pivot for enemy motion",
	not has(clientSource, "local pivot = track.model:GetPivot()")
)
check("client blends charge instead of snapping", has(clientSource, "EnemyNet.approach("))

if failures > 0 then
	print(`{failures} enemy net checks failed`)
	error("enemy net specs failed")
end
print("enemy net specs passed")
