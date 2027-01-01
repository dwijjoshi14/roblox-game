--!strict
--[[
	Round 115 CMB-01 baton chain specs. Runs with Lune:
		lune run tests/combat.spec.luau

	Covers:
	  * facing arc: 130 degrees gets faced and hit, 200 degrees does not
	  * third hit widens the arc to 180 degrees
	  * smooth shortest turn, no snap, no overshoot, no target keeps facing
	  * input buffer: a press in the window or recovery fires once at the open
	  * two quick presses produce one extra hit and mashing cannot beat timing
	  * buffer drops 0.15 s after the opening frame when it cannot start
	  * dodge cancels recovery, never active hit frames (windup and strike)
	  * chain timings, damage, reach and dodge numbers stay unchanged
	  * server is authoritative and the client mirrors the rules
--]]

local fs = require("@lune/fs")
local SourceFiles = require("./source_files")

local TrialData = require("../src/shared/TrialData")
local TrialLogic = require("../src/shared/TrialLogic")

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

local function has(haystack: string, needle: string): boolean
	return string.find(haystack, needle, 1, true) ~= nil
end

local function atDegrees(degrees: number): (number, number)
	local radians = math.rad(degrees)
	return math.cos(radians), math.sin(radians)
end

-- ------------------------------------------------------------ unchanged numbers
check(
	"chain timings stay 0.6, 0.6 and 1.1 seconds",
	TrialData.Baton.Swings[1].Cooldown == 0.6
		and TrialData.Baton.Swings[2].Cooldown == 0.6
		and TrialData.Baton.Swings[3].Cooldown == 1.1
)
check(
	"reach and double damage stay unchanged",
	TrialLogic.swingReach(1) == 6
		and TrialLogic.swingReach(2) == 6
		and TrialLogic.swingReach(3) == 7.5
		and TrialLogic.swingDamage(10, 1) == 10
		and TrialLogic.swingDamage(10, 2) == 10
		and TrialLogic.swingDamage(10, 3) == 20
)
check(
	"dodge numbers stay unchanged",
	TrialData.Dodge.Distance == 8
		and TrialData.Dodge.Duration == 0.24
		and TrialData.Dodge.IFrameStart == 0.03
		and TrialData.Dodge.IFrameEnd == 0.20
		and TrialData.Dodge.Recovery == 0.18
		and TrialData.Dodge.Cooldown == 0.90
)

-- ------------------------------------------------------------ facing arc
local TW, TZ = atDegrees(130)
local AW, AZ = atDegrees(200)
local DW, DZ = atDegrees(180)
local BW, BZ = atDegrees(160)
check(
	"arc is 140 degrees for swings 1 and 2 and 180 for swing 3",
	TrialLogic.swingArcDegrees(1) == 140
		and TrialLogic.swingArcDegrees(2) == 140
		and TrialLogic.swingArcDegrees(3) == 180
)
check(
	"an enemy at 130 degrees gets faced and hit",
	TrialLogic.inFacingArc(1, 0, TW, TZ, 1)
		and TrialLogic.canHitSwing(1, 0, TW, TZ, 5, 1)
		and TrialLogic.inFacingArc(1, 0, TW, TZ, 2)
		and TrialLogic.canHitSwing(1, 0, TW, TZ, 5, 2)
)
check(
	"an enemy at 200 degrees does not get faced or hit",
	not TrialLogic.inFacingArc(1, 0, AW, AZ, 1)
		and not TrialLogic.canHitSwing(1, 0, AW, AZ, 5, 1)
		and not TrialLogic.inFacingArc(1, 0, AW, AZ, 2)
		and not TrialLogic.canHitSwing(1, 0, AW, AZ, 5, 2)
)
check(
	"third hit widens the arc to 180: 160 degrees is out for 1 and 2, in for 3",
	not TrialLogic.inFacingArc(1, 0, BW, BZ, 1)
		and not TrialLogic.inFacingArc(1, 0, BW, BZ, 2)
		and TrialLogic.inFacingArc(1, 0, BW, BZ, 3)
		and TrialLogic.canHitSwing(1, 0, BW, BZ, 7, 3)
)
check(
	"third hit covers straight behind and still needs reach",
	not TrialLogic.inFacingArc(1, 0, DW, DZ, 1)
		and TrialLogic.inFacingArc(1, 0, DW, DZ, 3)
		and not TrialLogic.canHitSwing(1, 0, TW, TZ, 6.1, 1)
		and not TrialLogic.canHitSwing(1, 0, TW, TZ, 7.6, 3)
)

local fx0, fz0 = TrialLogic.turnFacing(1, 0, TW, TZ, 0)
local fxHalf, fzHalf = TrialLogic.turnFacing(1, 0, TW, TZ, 0.5)
local fx1, fz1 = TrialLogic.turnFacing(1, 0, TW, TZ, 1)
local fxOver, fzOver = TrialLogic.turnFacing(1, 0, TW, TZ, 2)
local halfAngle = math.deg(math.atan2(fzHalf, fxHalf))
local overAngle = math.deg(math.atan2(fzOver, fxOver))
check(
	"smooth turn starts at current facing and reaches the target without a snap",
	near(fx0, 1) and near(fz0, 0) and near(fx1, TW) and near(fz1, TZ)
)
check("turn midpoint sits halfway along the short arc", near(halfAngle, 65, 0.01))
check("turn never overshoots the target", near(fxOver, TW) and near(fzOver, TZ) and near(overAngle, 130, 0.01))
-- A target at bearing 200 (short way -160) must turn the short way, not +200.
local lx, lz = TrialLogic.turnFacing(1, 0, AW, AZ, 0.5)
local longAngle = math.deg(math.atan2(lz, lx))
check("turn takes the shortest path, not the long way round", near(longAngle, -80, 0.01))

-- ------------------------------------------------------------ input buffer
check(
	"buffer accepts recovery and the last 0.15 s, not active hit frames",
	not TrialLogic.canBufferSwing(1, 0.10)
		and not TrialLogic.canBufferSwing(1, 0.17)
		and TrialLogic.canBufferSwing(1, 0.20)
		and TrialLogic.canBufferSwing(1, 0.45)
		and TrialLogic.canBufferSwing(1, 0.59)
		and not TrialLogic.canBufferSwing(1, 0.60)
		and TrialLogic.canBufferSwing(2, 0.20)
		and TrialLogic.canBufferSwing(3, 0.40)
		and not TrialLogic.canBufferSwing(3, 0.90)
		and TrialLogic.canBufferSwing(3, 0.96)
)

check(
	"buffer timing helpers: open at 0.60, drops 0.15 s after open",
	near(TrialLogic.swingOpenAt(10, 1), 10.6)
		and near(TrialLogic.swingBufferExpiresAt(10, 1), 10.75)
		and not TrialLogic.bufferReady(10, 1, 10.59)
		and TrialLogic.bufferReady(10, 1, 10.60)
		and TrialLogic.bufferReady(10, 1, 10.75)
		and not TrialLogic.bufferExpired(10, 1, 10.75)
		and TrialLogic.bufferExpired(10, 1, 10.7502)
)
check(
	"third swing buffer opens at 1.10 and expires at 1.25",
	near(TrialLogic.swingOpenAt(10, 3), 11.1) and near(TrialLogic.swingBufferExpiresAt(10, 3), 11.25)
)

-- One small simulation mirroring the server's single-slot buffer and chain.
type SwingLog = { t: number, index: number }
type Sim = {
	lastSwing: number,
	lastIndex: number,
	buffered: boolean,
	bufferedAt: number,
	swings: { SwingLog },
	tick: (self: Sim, now: number) -> (),
	press: (self: Sim, now: number) -> (),
}

local function newSim(): Sim
	local sim: Sim = {
		lastSwing = -10,
		lastIndex = 0,
		buffered = false,
		bufferedAt = -10,
		swings = {},
		tick = function(_self: Sim, _now: number) end,
		press = function(_self: Sim, _now: number) end,
	}
	local function start(now: number): boolean
		if not TrialLogic.canSwing(sim.lastSwing, now) then
			return false
		end
		local allowed, index = TrialLogic.swingStep(sim.lastSwing, sim.lastIndex, now)
		if not allowed then
			return false
		end
		sim.lastSwing = now
		sim.lastIndex = index
		sim.buffered = false
		sim.bufferedAt = -10
		table.insert(sim.swings, { t = now, index = index })
		return true
	end
	function sim.tick(now: number)
		if sim.buffered then
			if TrialLogic.bufferExpired(sim.lastSwing, sim.lastIndex, now) then
				sim.buffered = false
				sim.bufferedAt = -10
			elseif TrialLogic.bufferReady(sim.lastSwing, sim.lastIndex, now) then
				start(now)
			end
		end
	end
	function sim.press(now: number)
		if sim.lastIndex >= 1 then
			local spacing = TrialLogic.swingInterval(sim.lastIndex)
			if now - sim.lastSwing < spacing - 1e-4 then
				if TrialLogic.canBufferSwing(sim.lastIndex, now - sim.lastSwing) and not sim.buffered then
					sim.buffered = true
					sim.bufferedAt = now
				end
				return
			end
		end
		start(now)
	end
	return sim
end

-- Press in the last 0.15 s of swing 1: fires once on the 0.60 s opening frame.
local one = newSim()
one.press(0)
check("first press starts swing 1 at 0.00", #one.swings == 1 and one.swings[1].index == 1)
one.press(0.50)
one.tick(0.55)
check("buffer does not fire before the swing opens", #one.swings == 1 and one.buffered)
one.tick(0.60)
check(
	"a press in the buffer window fires once at the opening frame",
	#one.swings == 2 and one.swings[2].index == 2 and near(one.swings[2].t, 0.60)
)
one.tick(0.80)
check("buffered swing fires only once", #one.swings == 2)

-- Two quick presses during recovery: only one is remembered, one extra hit.
local two = newSim()
two.press(0)
two.press(0.30)
two.press(0.31)
two.tick(0.60)
check(
	"two quick presses produce one extra hit",
	#two.swings == 2 and two.swings[2].index == 2 and near(two.swings[2].t, 0.60)
)
two.tick(0.75)
check("two quick presses never queue two swings", #two.swings == 2)

-- A press in active hit frames (windup or strike) is not buffered.
local miss = newSim()
miss.press(0)
miss.press(0.10)
miss.tick(0.60)
check("a press during windup is ignored", #miss.swings == 1 and not miss.buffered)
local miss2 = newSim()
miss2.press(0)
miss2.press(0.17)
miss2.tick(0.60)
check("a press during strike is ignored", #miss2.swings == 1 and not miss2.buffered)

-- Mashing every 0.05 s for 3 s cannot beat the chain timing.
local mash = newSim()
local step = 0
while step <= 60 do
	local t = step * 0.05
	mash.press(t)
	mash.tick(t)
	step += 1
end
local timingOk = #mash.swings >= 4
for i = 2, #mash.swings do
	local prev = mash.swings[i - 1]
	local cur = mash.swings[i]
	local spacing = TrialLogic.swingInterval(prev.index)
	if cur.t - prev.t < spacing - 0.0011 or cur.t - prev.t > spacing + 0.06 then
		timingOk = false
	end
	if cur.index ~= (prev.index % 3) + 1 then
		timingOk = false
	end
end
check("mashing never chains faster than 0.6 / 0.6 / 1.1", timingOk)
check(
	"mashing gives only the chain it earns in 3 s",
	#mash.swings == 5
		and mash.swings[1].index == 1
		and mash.swings[2].index == 2
		and mash.swings[3].index == 3
		and mash.swings[4].index == 1
		and mash.swings[5].index == 2
)

-- ------------------------------------------------------------ dodge cancel
check(
	"active hit frame ends: swing 1 0.18, swing 2 0.15, swing 3 0.30",
	near(TrialLogic.swingActiveEnd(1), 0.18)
		and near(TrialLogic.swingActiveEnd(2), 0.15)
		and near(TrialLogic.swingActiveEnd(3), 0.30)
)
check(
	"recovery ends: swing 1 0.50, swing 2 0.37, swing 3 0.80",
	near(TrialLogic.swingRecoveryEnd(1), 0.50)
		and near(TrialLogic.swingRecoveryEnd(2), 0.37)
		and near(TrialLogic.swingRecoveryEnd(3), 0.80)
)
check(
	"a dodge during hit frames does not cancel the swing",
	TrialLogic.swingBlocksDodge(1, 0.0)
		and TrialLogic.swingBlocksDodge(1, 0.10)
		and TrialLogic.swingBlocksDodge(1, 0.17)
		and TrialLogic.swingBlocksDodge(2, 0.14)
		and TrialLogic.swingBlocksDodge(3, 0.29)
)
check(
	"a dodge during recovery cancels the rest of the swing",
	not TrialLogic.swingBlocksDodge(1, 0.18)
		and TrialLogic.inSwingRecovery(1, 0.18)
		and not TrialLogic.swingBlocksDodge(1, 0.30)
		and TrialLogic.inSwingRecovery(1, 0.30)
		and not TrialLogic.swingBlocksDodge(1, 0.49)
		and not TrialLogic.swingBlocksDodge(2, 0.15)
		and TrialLogic.inSwingRecovery(2, 0.20)
		and not TrialLogic.swingBlocksDodge(3, 0.30)
		and TrialLogic.inSwingRecovery(3, 0.79)
)
check(
	"after animation recovery the swing is finished and dodge is free to start",
	not TrialLogic.swingBlocksDodge(1, 0.50) and not TrialLogic.inSwingRecovery(1, 0.50)
)

-- ------------------------------------------------------------ server source
local serverSource = SourceFiles.server()
local controllerSource = fs.readFile("src/client/Trial/TrialController.luau")
local handleSwingStart = string.find(serverSource, "local function handleSwing", 1, true)
local advanceStart = string.find(serverSource, "-- Round 115 CMB-01: fire one buffered swing", 1, true)
local swingBody = if handleSwingStart and advanceStart
	then string.sub(serverSource, handleSwingStart, advanceStart - 1)
	else ""
check("server handleSwing is present", swingBody ~= "")
check(
	"server hits only targets in reach and the facing arc",
	has(swingBody, "TrialLogic.inSwingReach(dist, swingIndex)")
		and has(swingBody, "TrialLogic.inFacingArc(lookX, lookZ, dx, dz, swingIndex)")
		and has(swingBody, "if bestIndex == 0 then")
		and has(swingBody, "trial.swingTurnActive = false")
)
check(
	"server starts a smooth turn toward the chosen target, not a snap",
	has(swingBody, "trial.swingTurnActive = true")
		and has(swingBody, "trial.swingTurnFromX = lookX")
		and has(swingBody, "trial.swingTurnToX = faceX")
		and not has(swingBody, "CFrame.lookAt")
)
check(
	"server turns over the swing windup on Heartbeat",
	has(serverSource, "local function advanceSwingTurns()")
		and has(serverSource, "TrialLogic.turnFacing(")
		and has(serverSource, "elapsed / duration")
		and has(serverSource, "RunService.Heartbeat:Connect(advanceSwingTurns)")
)
check(
	"server keeps one buffered press only and applies the 0.15 s buffer",
	has(swingBody, "TrialLogic.canBufferSwing(lastIndex, since)")
		and has(swingBody, "and not trial.swingBuffered then")
		and has(swingBody, "trial.swingBuffered = true")
		and has(swingBody, "trial.swingBufferedAt = now")
)
check(
	"buffered swing fires from the Heartbeat on the opening frame and drops after 0.15 s",
	has(serverSource, "local function advanceSwings()")
		and has(serverSource, "TrialLogic.bufferExpired(trial.lastSwing, lastIndex, now)")
		and has(serverSource, "TrialLogic.bufferReady(trial.lastSwing, lastIndex, now)")
		and has(serverSource, "handleSwing(trial.player, trial, true)")
		and has(serverSource, "RunService.Heartbeat:Connect(advanceSwings)")
)
local dodgeStart = string.find(serverSource, "local function handleDodge", 1, true)
local dodgeEnd = string.find(serverSource, "local function damageBearer", 1, true)
local dodgeBody = if dodgeStart and dodgeEnd then string.sub(serverSource, dodgeStart, dodgeEnd - 1) else ""
check(
	"server dodge rejects active hit frames and cancels recovery state",
	dodgeBody ~= ""
		and has(dodgeBody, "TrialLogic.swingBlocksDodge(trial.lastSwingIndex, now - trial.lastSwing)")
		and has(dodgeBody, "trial.swingTurnActive = false")
		and has(dodgeBody, "trial.swingBuffered = false")
)
check("dodge cancel never rolls back damage already earned", dodgeBody ~= "" and not has(dodgeBody, "enemy.hp"))
check(
	"client mirrors the 0.15 s buffer and the hit-frame dodge block",
	has(controllerSource, "TrialLogic.canBufferSwing(chainIndex, now - chainAt)")
		and has(controllerSource, "TrialLogic.swingBlocksDodge(chainIndex, now - chainAt)")
		and has(controllerSource, "bufferedSwingPending")
)

if failures > 0 then
	print(`{failures} combat checks failed`)
	error("combat specs failed")
end
print("combat specs passed")
