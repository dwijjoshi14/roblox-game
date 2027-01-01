--!strict
--[[
	Round 116 CMB-02 counter and poise specs. Runs with Lune:
		lune run tests/round116.spec.luau

	Covers:
	  * counter window: a swing 0.1 s after an enemy attack start counters,
	    one at 0.45 s does not, and 0.1 s of clock slack extends the window
	  * counter damage is applied and stays separate from normal damage
	  * poise drains and breaks at the right hit count for each enemy type
	    (Moth 2, Silt 2, Loam 3, Warden 4) and refills after recovery
	  * a poise break cancels an attack in progress and starts Stagger
	  * flare stun and poise stagger do not double up, and a boss phase
	    suppresses poise stagger
	  * client shows the server Stagger state as a body dip and walk pause,
	    then fades back to walking; Warden kill reel stays separate
	  * feedback uses existing uploaded audio ids and the effects path
--]]

local fs = require("@lune/fs")
local SourceFiles = require("./source_files")

local AudioData = require("../src/shared/AudioData")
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

-- ------------------------------------------------------------ counter window
check(
	"counter window is 0.2 s with 0.1 s slack",
	near(TrialData.Counter.Window, 0.2) and near(TrialData.Counter.Slack, 0.1)
)
check("a swing 0.1 s after attack start counters", TrialLogic.inCounterWindow(0.1))
check("a swing 0.45 s after attack start does not counter", not TrialLogic.inCounterWindow(0.45))
check(
	"the counter window opens at 0 and closes at 0.30 with slack",
	TrialLogic.inCounterWindow(0)
		and TrialLogic.inCounterWindow(0.2)
		and TrialLogic.inCounterWindow(0.3)
		and not TrialLogic.inCounterWindow(0.31)
		and not TrialLogic.inCounterWindow(-0.01)
)
check("counter multiplier is a modest 1.02", near(TrialData.Counter.DamageMultiplier, 1.02))
check(
	"counter damage is higher than normal and swing 3 stays double",
	near(TrialLogic.counterDamage(10, 1), 10.2)
		and near(TrialLogic.counterDamage(10, 2), 10.2)
		and near(TrialLogic.counterDamage(10, 3), 20.4)
		and near(TrialLogic.counterDamage(13, 1), 13.3)
		and TrialLogic.counterDamage(10, 1) > TrialLogic.swingDamage(10, 1)
		and TrialLogic.counterDamage(10, 3) > TrialLogic.swingDamage(10, 3)
		and TrialLogic.swingDamage(10, 1) == 10
		and TrialLogic.swingDamage(10, 3) == 20
)

-- ------------------------------------------------------------ poise table and counts
local function breakCount(def: any, warden: boolean?): number
	local maxPoise = TrialLogic.enemyPoise(def, warden)
	local poise = maxPoise
	local damage = TrialLogic.weaponPoiseDamage()
	local count = 0
	local broke = false
	while not broke and count < 50 do
		poise, broke = TrialLogic.applyPoise(poise, maxPoise, damage)
		count += 1
	end
	return count
end

local mothCount = breakCount(TrialData.Moth, false)
local siltCount = breakCount(TrialData.Silt, false)
local loamCount = breakCount(TrialData.Loam, false)
local wardenCount = breakCount(TrialData.Loam, true)
check("weapon poise damage is 2", TrialLogic.weaponPoiseDamage() == 2)
check(
	"poise breaks at the right hit count: Moth 2, Silt 2, Loam 3, Warden 4",
	mothCount == 2 and siltCount == 2 and loamCount == 3 and wardenCount == 4
)
check(
	"Moth is light, Silt easy, Loam heavy and Warden the hardest",
	TrialLogic.enemyPoise(TrialData.Moth) < TrialLogic.enemyPoise(TrialData.Silt)
		and TrialLogic.enemyPoise(TrialData.Silt) < TrialLogic.enemyPoise(TrialData.Loam)
		and TrialLogic.enemyPoise(TrialData.Loam) < TrialLogic.enemyPoise(TrialData.Loam, true)
)
check(
	"every enemy has a poise recovery time and Warden has the longest",
	TrialData.Moth.PoiseRecovery > 0
		and TrialData.Silt.PoiseRecovery > 0
		and TrialData.Loam.PoiseRecovery > 0
		and TrialData.TrialTwo.Warden.PoiseRecovery > 0
		and TrialData.TrialTwo.Warden.PoiseRecovery > TrialData.Loam.PoiseRecovery
)
local drained, broke = TrialLogic.applyPoise(4, 4, 2)
check("one hit drains poise by weapon poise damage", drained == 2 and not broke)
local lastHit, lastBroke = TrialLogic.applyPoise(2, 4, 2)
check("poise reaches zero on the breaking hit", lastHit == 0 and lastBroke)
check("Moth first hit leaves poise, second breaks", TrialLogic.applyPoise(3, 3, 2) == 1)

-- ------------------------------------------------------------ break cancels attack / no double
local _, _, staggerAction = TrialLogic.applyPoiseHit(2, 4, 2, 0, 0, false)
check("a break with no stun or stagger requests a stagger", staggerAction == "stagger")
local _, _, flareAction = TrialLogic.applyPoiseHit(2, 4, 2, 2.0, 0, false)
check("a break during flare stun does not start a second stagger", flareAction == "flare")
local _, _, alreadyAction = TrialLogic.applyPoiseHit(2, 4, 2, 0, 0.4, false)
check("a break while already staggered does not restart the timer", alreadyAction == "already")
local _, _, bossAction = TrialLogic.applyPoiseHit(2, 4, 2, 0, 0, true)
check("a future boss phase suppresses poise stagger", bossAction == "none")

-- ------------------------------------------------------------ source wiring
local serverSource = SourceFiles.server()
local controllerSource = fs.readFile("src/client/Trial/TrialController.luau")
local effectsSource = fs.readFile("src/client/Trial/TrialEffects.luau")
local enemyAnimSource = fs.readFile("src/client/Trial/TrialEnemyAnim.luau")
local handleSwingStart = string.find(serverSource, "local function handleSwing", 1, true)
local advanceStart = string.find(serverSource, "-- Round 115 CMB-01: fire one buffered swing", 1, true)
local swingBody = if handleSwingStart and advanceStart
	then string.sub(serverSource, handleSwingStart, advanceStart - 1)
	else ""
check(
	"server reads the enemy attack start time for the counter",
	swingBody ~= ""
		and has(swingBody, "enemy.attackStartedAt")
		and has(swingBody, "TrialLogic.inCounterWindow(now - enemy.attackStartedAt)")
		and has(swingBody, 'enemy.state == "Windup"')
)
check(
	"server applies counter damage and marks the hit",
	has(swingBody, "TrialLogic.counterDamage(base, swingIndex)") and has(swingBody, "trial.counterHit = counter")
)
check(
	"server drains poise on a hit and cancels the attack on a break",
	has(swingBody, "TrialLogic.applyPoiseHit(")
		and has(swingBody, "TrialLogic.weaponPoiseDamage()")
		and has(swingBody, "room.bossPhase == true")
		and has(swingBody, "enemy.staggerLeft = enemy.poiseRecovery")
		and has(swingBody, "enemy.windupLeft = 0")
		and has(swingBody, "enemy.attackStartedAt = -10")
		and has(swingBody, 'enemy.state = "Stagger"')
		and has(swingBody, "trial.poiseBreak = poiseBroken")
)
check(
	"server sends the poise stagger state at once and keeps the event separate",
	has(swingBody, "TrialData.Events.Counter")
		and has(swingBody, "TrialData.Events.PoiseBreak")
		and has(swingBody, "broadcastEnemies(room, true)")
)
check(
	"flare clears a poise stagger and refills the pool instead of doubling",
	has(serverSource, "enemy.staggerLeft = 0") and has(serverSource, "enemy.poise = enemy.poiseMax")
)
check(
	"enemy brain records attack start, pauses in Stagger and refills after recovery",
	has(serverSource, "enemy.attackStartedAt = os.clock()")
		and has(serverSource, "elseif enemy.staggerLeft > 0 then")
		and has(serverSource, "enemy.staggerLeft -= dt")
		and has(serverSource, "enemy.poise = enemy.poiseMax")
		and has(serverSource, 'setEnemyState(enemy, "Stagger")')
)
check(
	"enemy network packet carries the Stagger state code",
	string.find(fs.readFile("src/shared/EnemyNet.luau"), "STATE_STAGGER = 3", 1, true) ~= nil
		and string.find(fs.readFile("src/shared/EnemyNet.luau"), "Stagger = EnemyNet.STATE_STAGGER", 1, true) ~= nil
)

-- ------------------------------------------------------------ client display and cues
check(
	"client enemy animation dips the body and pauses the walk on Stagger",
	has(enemyAnimSource, "EnemyNet.STATE_STAGGER")
		and has(enemyAnimSource, "poiseStaggerMix")
		and has(enemyAnimSource, "track.poiseStaggerMix = EnemyNet.approach(")
		and has(enemyAnimSource, "track.moving = speed > 0.6 and poiseHold < 0.5")
		and has(enemyAnimSource, "track.stride +=")
		and has(enemyAnimSource, "1 - poiseHold")
)
check(
	"client Warden kill reel and poise dip do not fight",
	has(enemyAnimSource, "track.staggerT < 0")
		and has(enemyAnimSource, "track.poiseStaggerMix = 0")
		and has(enemyAnimSource, "track.staggerT = 0")
		and has(enemyAnimSource, "if track.isWarden and not track.staggered then")
)
check(
	"client treats counter and poise break as hits and plays distinct event sounds",
	has(controllerSource, "[TrialData.Events.Counter] = TrialData.Sounds.Counter")
		and has(controllerSource, "[TrialData.Events.PoiseBreak] = TrialData.Sounds.PoiseBreak")
		and has(controllerSource, "TrialLogic.isHitEvent(data.event)")
		and has(controllerSource, "data.counter == true")
		and has(controllerSource, "data.poiseBroken == true")
)
check(
	"counter screen effect goes through the effects path",
	has(effectsSource, "TrialFeedback.onCounter(state)")
		and has(effectsSource, "counterMark")
		and has(effectsSource, "sample.counterFlash")
		and has(effectsSource, "spawnDamage(data, kill, counter)")
		and has(effectsSource, "TrialLogic.counterDamage(base, swingIndex)")
)
check(
	"counter and poise break use existing uploaded cue ids",
	TrialData.Sounds.Counter == "CUT_SFX_Crack"
		and TrialData.Sounds.PoiseBreak == "CUT_SFX_Power_Down"
		and AudioData.Cues.CUT_SFX_Crack.Id == "123733201769741"
		and AudioData.Cues.CUT_SFX_Power_Down.Id == "82378711064466"
)

if failures > 0 then
	print(`{failures} round 116 checks failed`)
	error("round 116 specs failed")
end
print("round 116 specs passed")
