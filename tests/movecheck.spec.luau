--!strict
--[[
	Round 112 SEC-01 server movement check specs. Runs with Lune:
		lune run tests/movecheck.spec.luau

	Loads the real server/Trial/MoveCheck.luau under the mock Roblox API and
	drives a fake character root through:
	  * a legal run distance in one tick
	  * an illegal distance that snaps back and counts
	  * a legal dodge across its grace window
	  * a legal knockback at the full cap
	  * a server room teleport across sites (never flagged)
	  * three violations in the window: block swings/dodges and one log line
	Also checks the server wiring and that the check touches only room members.
--]]

local fs = require("@lune/fs")
local Mock = require("../tools/perf/mock")

local MoveCheck = Mock.loadModule("src/server/Trial/MoveCheck.luau")
local TrialData = require("../src/shared/TrialData")
local Anim = require("../src/shared/Anim")

local failures = 0

local function check(name: string, condition: boolean)
	if not condition then
		failures += 1
		print(`FAIL {name}`)
	end
end

local function near(a: number, b: number, eps: number?): boolean
	return math.abs(a - b) <= (eps or 0.001)
end

local logs: { string } = {}
MoveCheck.setLogger(function(line: string)
	table.insert(logs, line)
end)

local function makeRoot(x: number, y: number, z: number): any
	local root: any = {
		AssemblyLinearVelocity = Mock.Vector3.zero,
		_cf = Mock.CFrame.new(x, y, z),
	}
	setmetatable(root, {
		__index = function(self: any, key: any)
			if key == "Position" then
				return self._cf.Position
			end
			if key == "CFrame" then
				return self._cf
			end
			return rawget(self, key)
		end,
		__newindex = function(self: any, key: any, value: any)
			if key == "CFrame" then
				rawset(self, "_cf", value)
			else
				rawset(self, key, value)
			end
		end,
	})
	return root
end

local function makeTrial(root: any): any
	local player = { Name = "MoveTester", Character = { HumanoidRootPart = root } }
	local trial = {
		player = player,
		phase = "Active",
		moveReady = true,
		moveSeeded = false,
		moveRoot = nil,
		moveX = 0,
		moveY = 0,
		moveZ = 0,
		moveAt = 0,
		moveGraceUntil = 0,
		moveGraceState = "walk",
		moveViolations = 0,
		moveFirstAt = 0,
		moveBlockedUntil = 0,
		moveLastDistance = 0,
		moveLastState = "walk",
		move = nil,
	}
	local room = { members = { [player] = trial } }
	return trial, room, player
end

local S: any = {}
S.rootOf = function(player: any): any
	return player.Character.HumanoidRootPart
end
MoveCheck.install(S)
MoveCheck.bind(S)

local function place(root: any, x: number, y: number, z: number)
	root.CFrame = Mock.CFrame.new(x, y, z)
end

-- 1. Budgets come from the trial rules and allow a full run tick.
check("walk budget is the run speed rule", MoveCheck.WalkSpeed == Anim.Player.Run.Speed)
check(
	"dodge and knockback budgets come from TrialData",
	near(MoveCheck.DodgeSpeed, TrialData.Dodge.Distance / TrialData.Dodge.Duration)
		and near(MoveCheck.KnockSpeed, TrialData.Knockback.Cap / TrialData.Knockback.Duration)
)
local runStep = MoveCheck.WalkSpeed * 0.1
check("a full run step is inside the walk allowance", runStep <= MoveCheck.allowance("walk", 0.1))
check("a 6.5 stud tick is outside the walk allowance", 6.5 > MoveCheck.allowance("walk", 0.1))

-- 2. Legal distance: full run speed for one 0.1 s tick passes and updates the point.
do
	local root = makeRoot(0, 3, 0)
	local trial, room = makeTrial(root)
	S.checkMoves(room, 0)
	trial.moveGraceUntil = 0
	place(root, runStep, 3, 0)
	S.checkMoves(room, 0.1)
	check("legal run distance passes", trial.moveViolations == 0 and near(trial.moveX, runStep, 0.01))
	check("legal run is not snapped", near(root.Position.X, runStep, 0.01))
end

-- 3. Illegal distance: snaps to the accepted point, counts, records state.
do
	local root = makeRoot(10, 3, 0)
	local trial, room = makeTrial(root)
	S.checkMoves(room, 0)
	trial.moveGraceUntil = 0
	place(root, 16.5, 3, 0)
	S.checkMoves(room, 0.1)
	check("illegal distance is flagged", trial.moveViolations == 1)
	check("illegal distance snaps back", near(root.Position.X, 10, 0.001))
	check("illegal distance keeps accepted point", near(trial.moveX, 10, 0.001))
	check(
		"illegal distance records distance and state",
		near(trial.moveLastDistance, 6.5, 0.01) and trial.moveLastState == "walk"
	)
	check("illegal move is not blocked on first hit", not S.moveBlocked(trial, 0.1))
end

-- 4. Legal dodge: 8 studs over 0.24 s passes with the dodge grace and budget.
do
	local root = makeRoot(0, 3, 0)
	local trial, room = makeTrial(root)
	S.checkMoves(room, 0)
	trial.move = { kind = "Dodge" }
	S.noteDodge(trial, 0)
	place(root, 3.333, 3, 0)
	S.checkMoves(room, 0.1)
	check("dodge tick 1 passes", trial.moveViolations == 0 and near(root.Position.X, 3.333, 0.01))
	place(root, 6.667, 3, 0)
	S.checkMoves(room, 0.2)
	check("dodge tick 2 passes", trial.moveViolations == 0 and near(root.Position.X, 6.667, 0.01))
	place(root, 8, 3, 0)
	S.checkMoves(room, 0.24)
	check("dodge end passes", trial.moveViolations == 0 and near(trial.moveX, 8, 0.01))
	trial.move = nil
	check("dodge has no false snap", near(root.Position.X, 8, 0.01))
end

-- 5. Legal knockback: the full 4 stud cap inside one tick passes with grace.
do
	local root = makeRoot(0, 3, 0)
	local trial, room = makeTrial(root)
	S.checkMoves(room, 0)
	trial.move = { kind = "Knock" }
	S.noteKnockback(trial, 0)
	place(root, 0, 3, TrialData.Knockback.Cap)
	S.checkMoves(room, 0.1)
	check("full knockback cap passes", trial.moveViolations == 0)
	check("knockback is not snapped", near(root.Position.Z, TrialData.Knockback.Cap, 0.01))
end

-- 6. Server teleport: room entry from the hub site to slot 1 is never flagged.
do
	local root = makeRoot(0, 3, 0)
	local trial, room = makeTrial(root)
	S.checkMoves(room, 0)
	trial.moveGraceUntil = 0
	place(root, -6000, 3, 0)
	S.forgiveMove(trial.player, trial, "teleport", 0.2)
	S.checkMoves(room, 0.3)
	check("server room teleport is not flagged", trial.moveViolations == 0)
	check("server teleport is accepted as new point", near(trial.moveX, -6000, 0.001))
end

-- 7. Three violations in the short window block swings/dodges and log once.
do
	logs = {}
	local root = makeRoot(0, 3, 0)
	local trial, room = makeTrial(root)
	S.checkMoves(room, 0)
	trial.moveGraceUntil = 0
	for i = 1, 3 do
		place(root, 50, 3, 0)
		S.checkMoves(room, i * 0.1)
	end
	check("third violation blocks swing and dodge", S.moveBlocked(trial, 0.3))
	check("blocked player is snapped back", near(root.Position.X, 0, 0.001))
	check("block lasts a few seconds", S.moveBlocked(trial, 3.2) and not S.moveBlocked(trial, 3.4))
	check("exactly one log line for the block", #logs == 1)
	check(
		"log line has distance and state",
		logs[1] ~= nil
			and string.find(logs[1], "distance=50.00", 1, true) ~= nil
			and string.find(logs[1], "state=walk", 1, true) ~= nil
	)
	-- A fourth illegal move during the block still snaps but does not log again.
	place(root, 50, 3, 0)
	S.checkMoves(room, 0.4)
	check("blocked violation does not spam the log", #logs == 1)
	check("blocked violation still snaps", near(root.Position.X, 0, 0.001))
end

-- 8. Source wiring: one pass over room members, server moves forgiven, block gates.
local moveSource = fs.readFile("src/server/Trial/MoveCheck.luau")
local combatSource = fs.readFile("src/server/Trial/Combat.luau")
local roomsSource = fs.readFile("src/server/Trial/Rooms.luau")
local serviceSource = fs.readFile("src/server/Services/TrialService.luau")

local function has(source: string, text: string): boolean
	return string.find(source, text, 1, true) ~= nil
end

check("checkRoom iterates room members directly", has(moveSource, "for _, member in room.members do"))
check("MoveCheck never reads the server player list", not has(moveSource, "GetPlayers()"))
check("MoveCheck adds no parts", not has(moveSource, "Instance.new("))
check(
	"runTick checks before activeTick",
	has(roomsSource, "checkMoves(room)") and has(roomsSource, "activeTick(room, dt)")
)
check("room entry landing forgives the server teleport", has(roomsSource, 'forgiveMove(player, trial, "teleport")'))
check(
	"teleportToSpawn forgives the server teleport",
	has(roomsSource, 'forgiveMove(player, trials[player], "teleport")')
)
check("character respawn forgives the server teleport", has(serviceSource, 'forgiveMove(player, trial, "teleport")'))
check("dodge start notes grace", has(combatSource, "noteDodge(trial, now)"))
check("knockback start notes grace", has(combatSource, "noteKnockback(trial, now)"))
check("dodge refuses while blocked", has(combatSource, "if moveBlocked(trial, now) then"))
check(
	"MoveCheck is installed and bound once",
	has(serviceSource, "MoveCheck.install(S)") and has(serviceSource, "MoveCheck.bind(S)")
)

if failures == 0 then
	print("movecheck.spec: all checks passed")
else
	error(`movecheck.spec: {failures} check(s) failed`)
end
