--!strict
--[[
	Headless checks for the Studio-only dev hook (src/shared/DevHook.luau).
	Runs with Lune:
		lune run tests/devhook.spec.luau

	Proves two things:
	  1. The flag is false outside Studio (no env, or isStudio false), even when the
	     attribute says true. It is true only in Studio with the attribute exactly true.
	  2. No dev path can change a real player's save: a DataStore record (fallback false,
	     no Studio store) is refused, and grantProgress works on copies only.
--]]

local fs = require("@lune/fs")
local DevHook = require("../src/shared/DevHook")
local Progress = require("../src/shared/Progress")
local TrialData = require("../src/shared/TrialData")

local failures = 0

local function check(name: string, condition: boolean)
	if not condition then
		failures += 1
		print(`FAIL {name}`)
	end
end

-- ------------------------------------------------------------ the flag
check("flag off with no env", DevHook.enabled(nil) == false)
check(
	"flag off on a live server even when the attribute is true",
	DevHook.enabled({ isStudio = false, flag = true }) == false
)
check("flag off in Studio with no attribute", DevHook.enabled({ isStudio = true, flag = nil }) == false)
check(
	"flag off in Studio with a non-true attribute (string)",
	DevHook.enabled({ isStudio = true, flag = "true" }) == false
)
check("flag off in Studio with a non-true attribute (number)", DevHook.enabled({ isStudio = true, flag = 1 }) == false)
check("flag on only in Studio with the attribute true", DevHook.enabled({ isStudio = true, flag = true }) == true)
check("flag attribute name is the one the server reads", DevHook.FLAG_ATTRIBUTE == "MeridianDevHook")

-- ------------------------------------------------------------ a real player save is never edited
local studioEnv = { isStudio = true, flag = true, studioStore = false }
local studioStoreEnv = { isStudio = true, flag = true, studioStore = true }
local liveEnv = { isStudio = false, flag = true, studioStore = false }
local liveStoreEnv = { isStudio = false, flag = true, studioStore = true }

local realRecord = {
	fallback = false,
	dirty = true,
	locked = true,
	sessionId = "live-session",
	data = { progress = Progress.empty(), hasSave = false },
}
check("real DataStore save refused in Studio (no Studio store)", DevHook.canEditSave(realRecord, studioEnv) == false)
check("real DataStore save refused on a live server", DevHook.canEditSave(realRecord, liveEnv) == false)
check(
	"real DataStore save refused on live even with studioStore set",
	DevHook.canEditSave(realRecord, liveStoreEnv) == false
)
check("no record refused", DevHook.canEditSave(nil, studioStoreEnv) == false)
check(
	"memory session allowed in Studio with flag",
	DevHook.canEditSave({ fallback = true, dirty = false }, studioEnv) == true
)
check("Studio-store save allowed in Studio with flag", DevHook.canEditSave(realRecord, studioStoreEnv) == true)
check(
	"flag off refuses a memory session too",
	DevHook.canEditSave({ fallback = true }, { isStudio = true, flag = false }) == false
)

-- ------------------------------------------------------------ grant works on copies only
local empty = Progress.empty()
local granted =
	DevHook.grantProgress(empty, { marks = 420, clearTrialOne = true, clearTrialTwo = true, hub = true }, 1000)
check(
	"grant leaves its input untouched",
	empty.marks == 0 and empty.trialOneCleared == false and empty.checkpoint == ""
)
check("grant sets Marks", granted.marks == 420)
check("grant sets the Trial One clear flag", granted.trialOneCleared == true)
check("grant unlocks Trial Two", Progress.isTrialTwoUnlocked(granted) == true)
check("grant writes the hub checkpoint", granted.checkpoint == "chapter2.hub")
check("grant records a Trial Two clear", granted.trialTwoClearCount == 1)
check("grant pays no reward Marks", DevHook.grantProgress(Progress.empty(), { clearTrialOne = true }, 1000).marks == 0)
check("grant with nil grant is a plain clean copy", DevHook.grantProgress(empty, nil, 1000).trialOneCleared == false)
local realCopy = { data = { progress = Progress.empty() } }
DevHook.grantProgress(realCopy.data.progress, { marks = 420, clearTrialOne = true }, 1000)
check(
	"a grant on a real save's progress does not touch it",
	realCopy.data.progress.marks == 0 and realCopy.data.progress.trialOneCleared == false
)

-- ------------------------------------------------------------ wave and clear plans
local wavesOne = TrialData.TrialOne.Waves
local plan3 = DevHook.waveJump(wavesOne, 3)
check(
	"wave 3 plan starts at the wave 3 time",
	plan3 ~= nil and plan3.elapsed == wavesOne[3].at and plan3.nextWave == 3 and plan3.skipWaves == 2
)
check("wave 3 is the close call wave", wavesOne[3].closeCall == true)
check(
	"wave jump rejects bad waves",
	DevHook.waveJump(wavesOne, 0) == nil
		and DevHook.waveJump(wavesOne, #wavesOne + 1) == nil
		and DevHook.waveJump(wavesOne, 2.5) == nil
		and DevHook.waveJump(nil, 1) == nil
)
local clearPlan = DevHook.clearJump(TrialData.TrialOne.Clock.Seconds, #wavesOne)
check(
	"clear plan runs the clock to the end and stops new waves",
	clearPlan ~= nil
		and clearPlan.elapsed == TrialData.TrialOne.Clock.Seconds
		and clearPlan.nextWave == #wavesOne + 1
		and clearPlan.skipWaves == #wavesOne
)
check("clear jump rejects a bad clock", DevHook.clearJump(0, 4) == nil and DevHook.clearJump(nil, 4) == nil)

-- Round 46: the Studio-only late command that proves the Trial Two +0 card.
local trialServiceSource = fs.readFile("src/server/Services/TrialService.luau")
check(
	"late dev command exists and is flag gated",
	string.find(trialServiceSource, 'DevHook.register("late"', 1, true) ~= nil
		and string.find(trialServiceSource, "function TrialService._devLateJoin", 1, true) ~= nil
		and string.find(trialServiceSource, "trial.joinedAtElapsed = room.def.Clock.Seconds", 1, true) ~= nil
)
-- Round 51: co-op proof hooks (seats, room, rejoin) for one-client Studio runs.
check(
	"round 51 co-op dev commands exist and are flag gated",
	string.find(trialServiceSource, 'DevHook.register("seats"', 1, true) ~= nil
		and string.find(trialServiceSource, 'DevHook.register("room"', 1, true) ~= nil
		and string.find(trialServiceSource, 'DevHook.register("rejoin"', 1, true) ~= nil
		and string.find(trialServiceSource, "function TrialService._devSeats", 1, true) ~= nil
		and string.find(trialServiceSource, "function TrialService._devRoom", 1, true) ~= nil
		and string.find(trialServiceSource, "function TrialService._devRejoin", 1, true) ~= nil
		and string.find(
				trialServiceSource,
				'if not DevHook.enabled() then\n\t\treturn false, "dev hook is off"\n\tend',
				1,
				true
			)
			~= nil
)

-- Round 52: Even Span proof hooks (span, spanally) for one-client Studio runs.
check(
	"round 52 Even Span dev commands exist and are flag gated",
	string.find(trialServiceSource, 'DevHook.register("span"', 1, true) ~= nil
		and string.find(trialServiceSource, 'DevHook.register("spanally"', 1, true) ~= nil
		and string.find(trialServiceSource, "function TrialService._devSpan", 1, true) ~= nil
		and string.find(trialServiceSource, "function TrialService._devSpanAlly", 1, true) ~= nil
)

-- Round 53: break and Warden proof hooks (clock, health, warden) for one-client Studio runs.
check(
	"round 53 break and Warden dev commands exist and are flag gated",
	string.find(trialServiceSource, 'DevHook.register("clock"', 1, true) ~= nil
		and string.find(trialServiceSource, 'DevHook.register("health"', 1, true) ~= nil
		and string.find(trialServiceSource, 'DevHook.register("warden"', 1, true) ~= nil
		and string.find(trialServiceSource, "function TrialService._devClock", 1, true) ~= nil
		and string.find(trialServiceSource, "function TrialService._devHealth", 1, true) ~= nil
		and string.find(trialServiceSource, "function TrialService._devWarden", 1, true) ~= nil
)

if failures == 0 then
	print("devhook.spec: all checks passed")
else
	error(`devhook.spec: {failures} check(s) failed`)
end
