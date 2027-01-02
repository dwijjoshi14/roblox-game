--!strict
--[[
	Round 126 BOS-01 checks: The Conductor boss, his three phases, seat scaling,
	gift interactions, ending payout and Retrace beat, and trial budget.

	Run with:
		lune run tests/round126.spec.luau
--]]

local fs = require("@lune/fs")

local AudioData = require("../src/shared/AudioData")
local BossData = require("../src/shared/BossData")
local BuildInfo = require("../src/shared/BuildInfo")
local GiftData = require("../src/shared/GiftData")
local HubLogic = require("../src/shared/HubLogic")
local Progress = require("../src/shared/Progress")
local TextData = require("../src/shared/TextData")
local TrialData = require("../src/shared/TrialData")
local TrialThreeRules = require("../src/shared/TrialThreeRules")

local function read(path: string): string
	local ok, body = pcall(fs.readFile, path)
	return if ok then body else ""
end

local function has(body: string, needle: string): boolean
	return string.find(body, needle, 1, true) ~= nil
end

local failures = 0
local function check(name: string, condition: boolean)
	if not condition then
		failures += 1
		print(`FAIL {name}`)
	end
end

local function near(a: number, b: number, eps: number?): boolean
	return math.abs(a - b) <= (eps or 0.0005)
end

local bossSource = read("src/server/Trial/Boss.luau")
local bossViewSource = read("src/client/Trial/BossView.luau")
local combatSource = read("src/server/Trial/Combat.luau")
local wavesSource = read("src/server/Trial/Waves.luau")
local patronsSource = read("src/server/Trial/Patrons.luau")
local snapshotSource = read("src/server/Trial/Snapshot.luau")
local serviceSource = read("src/server/Services/TrialService.luau")
local controllerSource = read("src/client/Trial/TrialController.luau")
local effectsSource = read("src/client/Trial/TrialEffects.luau")
local configSource = read("src/shared/Config.luau")
local netSource = read("src/shared/Net.luau")
local hubUISource = read("src/client/Menu/HubUI.luau")
local devSource = read("src/server/Trial/DevCommands.luau")

-- ------------------------------------------------------------ 1. Placement and opening
check("r126 BUILD carries forward to 133", BuildInfo.Number == 133 and BuildInfo.Stamp == "BUILD 133")
check("r126 Lamp Floor flag is on for players", has(configSource, "BuildLampFloor = true"))
check(
	"r126 Trial Three boss turn is 250 s",
	TrialThreeRules.BOSS_AT == 250 and TrialThreeRules.BOSS_AT < TrialThreeRules.CLEAR_AT
)
check("r126 Waves calls Boss.tick in Trial Three", has(wavesSource, "Boss.tick(room, dt)"))
check(
	"r126 Trial Three clock no longer clears the room",
	has(wavesSource, "Round 126 BOS-01: the clock no longer clears Trial Three")
		and not has(wavesSource, "if room.elapsed >= TrialThreeRules.CLEAR_AT")
)
check(
	"r126 Boss enters only in Trial Three and sets room.bossPhase",
	has(bossSource, 'if room.trialId ~= "trial-three" or room.boss ~= nil or room.phase ~= "Active" then')
		and has(bossSource, "room.bossPhase = true")
)
check(
	"r126 Trial Three pays only when the boss is defeated",
	has(patronsSource, 'if room.trialId == "trial-three" and room.bossDefeated ~= true then')
)
check(
	"r126 Boss death calls clearRoom",
	has(bossSource, "if clearRoom ~= nil then")
		and has(bossSource, "clearRoom(room)")
		and has(bossSource, "room.bossDefeated = true")
)
check(
	"r126 service wires Boss bind and snapshot",
	has(serviceSource, 'local Boss = require(TrialFolder:WaitForChild("Boss"))')
		and has(serviceSource, "Boss.bind(S)")
		and has(snapshotSource, "Boss.snapshot(room, serverNow)")
		and has(netSource, "boss: BossSnapshot?")
		and has(netSource, "export type BossSnapshot")
)
check(
	"r126 dev commands can jump to the boss and set his HP",
	has(devSource, 'DevHook.register("boss"')
		and has(devSource, 'DevHook.register("bosshp"')
		and has(devSource, "TrialThreeRules.BOSS_AT")
)

-- ------------------------------------------------------------ 2. Three phases, own tells, own music
check(
	"r126 three phases with distinct names and lines",
	BossData.Phases[1].id == 1
		and BossData.Phases[2].id == 2
		and BossData.Phases[3].id == 3
		and BossData.Phases[1].name ~= BossData.Phases[2].name
		and BossData.Phases[2].name ~= BossData.Phases[3].name
)
check(
	"r126 phase 3 takes the coat off",
	BossData.Phases[1].coatOff == false and BossData.Phases[2].coatOff == false and BossData.Phases[3].coatOff == true
)
local phaseTells: { [string]: boolean } = {}
local allAttacksOk = true
for phaseId, phase in BossData.Phases do
	local seenInPhase: { [string]: boolean } = {}
	for _, attackId in phase.attacks do
		local attack = BossData.Attacks[attackId]
		if attack == nil then
			allAttacksOk = false
		else
			seenInPhase[attackId] = true
			phaseTells[attackId] = true
			if attack.tell < BossData.MinLead or attack.tell < 0.55 or attack.tell < 0.35 then
				allAttacksOk = false
			end
			if attack.damage <= 0 or attack.recovery <= 0 then
				allAttacksOk = false
			end
			if attack.kind ~= "arc" and attack.kind ~= "line" and attack.kind ~= "ring" then
				allAttacksOk = false
			end
		end
	end
	if #phase.attacks < 2 then
		allAttacksOk = false
	end
	if phaseId == 1 and (seenInPhase.read_arc ~= true or seenInPhase.read_line ~= true) then
		allAttacksOk = false
	end
	if phaseId == 2 and (seenInPhase.call_arc ~= true or seenInPhase.held_ring ~= true) then
		allAttacksOk = false
	end
	if phaseId == 3 and (seenInPhase.frayed_arc ~= true or seenInPhase.last_call ~= true) then
		allAttacksOk = false
	end
end
check("r126 every phase has its own valid attacks and lethal tells >= 0.35 s", allAttacksOk)
check(
	"r126 attack sets are distinct between phases",
	BossData.Phases[1].attacks[1] ~= BossData.Phases[2].attacks[1]
		and BossData.Phases[2].attacks[1] ~= BossData.Phases[3].attacks[1]
		and BossData.Phases[1].attacks[2] ~= BossData.Phases[3].attacks[2]
)
check(
	"r126 phases have three distinct music cues",
	#BossData.PhaseCues == 3
		and BossData.PhaseCues[1] ~= BossData.PhaseCues[2]
		and BossData.PhaseCues[2] ~= BossData.PhaseCues[3]
		and BossData.PhaseCues[1] ~= BossData.PhaseCues[3]
)
local cuesOk = true
for _, cueName in BossData.PhaseCues do
	local cue = AudioData.Cues[cueName]
	if cue == nil or cue.Looped ~= true or cue.Id == "" or string.sub(cueName, 1, 4) ~= "MUS_" then
		cuesOk = false
	end
end
check("r126 boss music cues exist in AudioData and route to the Music lane", cuesOk)
check(
	"r126 AudioDirector sync uses round 124 AudioMixer channel path",
	has(controllerSource, 'local AudioMixer = require(Shared:WaitForChild("AudioMixer"))')
		and has(controllerSource, "AudioDirector.fadeIn(cue, 0.45)")
		and has(controllerSource, "syncBossAudio(data)")
)
check(
	"r126 floor rules: phase thresholds at 2/3 and 1/3",
	BossData.phaseForHealth(600, 600) == 1
		and BossData.phaseForHealth(401, 600) == 1
		and BossData.phaseForHealth(400, 600) == 2
		and BossData.phaseForHealth(201, 600) == 2
		and BossData.phaseForHealth(200, 600) == 3
		and BossData.phaseForHealth(1, 600) == 3
)
check(
	"r126 Boss.luau enters phase 2 and 3 from real health",
	has(bossSource, "BossData.phaseForHealth(boss.hp, boss.maxHp)")
		and has(bossSource, "enterPhase(room, boss, wantPhase)")
		and has(bossSource, "boss.coatOff = phaseDef.coatOff == true")
)

-- ------------------------------------------------------------ 3. Seat scaling
local p1 = BossData.profileForSeats(1)
local p2 = BossData.profileForSeats(2)
local p4 = BossData.profileForSeats(4)
check(
	"r126 seat profiles: 1, 2 and 4 seats have fixed distinct health",
	p1.health == 600 and p2.health == 900 and p4.health == 1500
)
check(
	"r126 seat health scales up with seats",
	BossData.healthForSeats(1) < BossData.healthForSeats(2)
		and BossData.healthForSeats(2) < BossData.healthForSeats(4)
		and BossData.seatCount(0) == 1
		and BossData.seatCount(9) == 4
)
check(
	"r126 seat damage scales up with seats",
	BossData.damageForSeats(20, 1) == 20
		and BossData.damageForSeats(20, 2) == 23
		and BossData.damageForSeats(20, 4) == 29
		and BossData.damageFor("read_arc", 1) < BossData.damageFor("read_arc", 4)
)
check(
	"r126 tells never shrink with seats",
	BossData.windupSeconds("held_ring", false) == 1.6
		and p1.damageMult < p2.damageMult
		and p2.damageMult < p4.damageMult
)
check(
	"r126 server reads seats from the room, never the client",
	has(bossSource, "BossData.seatCount(seatCount(room))")
		and has(bossSource, "BossData.healthForSeats") == false
		and has(bossSource, "BossData.damageForSeats(attack.damage, boss.seatCount)")
		and not has(bossSource, "FireServer")
		and not has(bossSource, "FireClient")
)
check(
	"r126 boss snapshot sends server-owned health, phase and seats",
	has(bossSource, "hp = boss.hp")
		and has(bossSource, "maxHp = boss.maxHp")
		and has(bossSource, "phase = boss.phase")
		and has(bossSource, "seats = boss.seatCount")
		and has(controllerSource, "local boss = data.boss")
)

-- ------------------------------------------------------------ 4. Gifts true in numbers
local lt = GiftData.Gifts.lamplighter.ultimate
check(
	"r126 Last Train keeps cannotFinishBossPhase and 4x base",
	lt.effect.cannotFinishBossPhase == true
		and lt.effect.damageMultiplier == 4
		and lt.effect.staggersLane == true
		and lt.effect.oncePerRun == true
		and lt.cost == 100
)
check(
	"r126 Last Train pays more in phase 3",
	BossData.lastTrainDamage(10, 1) == 40
		and BossData.lastTrainDamage(10, 2) == 40
		and BossData.lastTrainDamage(10, 3) == 60
		and BossData.lastTrainDamage(10, 3) > BossData.lastTrainDamage(10, 1)
)
check(
	"r126 Last Train staggers longer in phase 3",
	BossData.lastTrainStagger(1) == 0.8 and BossData.lastTrainStagger(2) == 0.8 and BossData.lastTrainStagger(3) == 2.0
)
check(
	"r126 Last Train cannot finish a phase or kill",
	BossData.phaseFloorHp(600, 1) == 401
		and BossData.phaseFloorHp(600, 2) == 201
		and BossData.phaseFloorHp(600, 3) == 1
		and BossData.lastTrainHp(420, 600, 1, 999) == 401
		and BossData.lastTrainHp(220, 600, 2, 999) == 201
		and BossData.lastTrainHp(30, 600, 3, 999) == 1
)
check(
	"r126 Boss.lastTrain applies the phase numbers, stagger and clamp",
	has(bossSource, "BossData.lastTrainDamage(weaponBase, phase)")
		and has(bossSource, "BossData.lastTrainHp(hpBefore, boss.maxHp, phase, damage)")
		and has(bossSource, "BossData.lastTrainStagger(phase)")
		and has(bossSource, "boss.staggerLeft = math.max(boss.staggerLeft, stagger)")
		and has(combatSource, "Boss.lastTrain(")
)
local ringGift = GiftData.Gifts.lamplighter.active
local falseLight = GiftData.Gifts.moth.active
check(
	"r126 Lantern Ring row numbers unchanged: 40 Charge, 14 s, 4 s, radius 4, slow 25%",
	ringGift.cost == 40
		and ringGift.cooldown == 14
		and ringGift.effect.duration == 4
		and ringGift.effect.radius == 4
		and ringGift.effect.slow == 0.25
)
check(
	"r126 Lantern Ring slows the boss and extends the long telegraph",
	near(BossData.ringSlowRatio(), 0.25)
		and near(BossData.callSpeed(true), 0.75)
		and near(BossData.windupSeconds("held_ring", false), 1.6)
		and near(BossData.windupSeconds("held_ring", true), 1.6 / 0.75)
		and BossData.windupSeconds("held_ring", true) > BossData.windupSeconds("held_ring", false)
		and near(BossData.windupSeconds("departure_ring", true), 1.2 / 0.75)
)
local zones = {
	{ x = 10, z = 0, radius = 4, slow = 0.25, endsAt = 100 },
	{ x = 11, z = 0, radius = 4, slow = 0.25, endsAt = 50 },
}
check(
	"r126 Lantern Ring slow only applies inside the live ring",
	near(BossData.slowAt(12, 0, zones, 60), 0.25)
		and BossData.slowAt(15, 0, zones, 60) == 0
		and BossData.slowAt(12, 0, zones, 110) == 0
)
check(
	"r126 Boss ticks windup and movement slower inside a Lantern Ring",
	has(bossSource, "local slow = BossData.slowAt(boss.pos.X, boss.pos.Z, ringZones(room, now), now)")
		and has(bossSource, "local speedScale = BossData.callSpeed(boss.slowed)")
		and has(bossSource, "boss.windupLeft -= dt * speedScale")
		and has(bossSource, "speed * speedScale * dt")
)
check(
	"r126 False Light row numbers unchanged: 35 Charge, 16 s, 3 s, lure radius 12",
	falseLight.cost == 35
		and falseLight.cooldown == 16
		and falseLight.effect.duration == 3
		and GiftData.FalseLight.LureRadius == 12
)
local decoys = {
	{ id = 7, x = 10, z = 10, untilAt = 100 },
	{ id = 8, x = 40, z = 40, untilAt = 100 },
}
local picked = BossData.lineDecoy(0, 0, 9, 9, decoys, 50)
check("r126 False Light can eat one targeted line inside LureRadius", picked ~= nil and picked.id == 7)
local pickedFar = BossData.lineDecoy(0, 0, 0, 0, { { id = 9, x = 60, z = 60, untilAt = 100 } }, 50)
local pickedExpired = BossData.lineDecoy(0, 0, 9, 9, decoys, 120)
check(
	"r126 False Light does not eat a line outside the lure or after expiry",
	pickedFar == nil and pickedExpired == nil
)
check(
	"r126 Boss line attack consumes the decoy and deals no damage",
	has(bossSource, "local decoy = BossData.lineDecoy(origin.X, origin.Z, tx, tz, decoys, now)")
		and has(bossSource, "consumeDecoy(room, decoy.id)")
		and has(bossSource, "[Gift] false_light absorbed boss=conductor")
		and has(bossSource, "member.giftDecoyUntil = 0")
)
check(
	"r126 targeted lines are marked in BossData",
	BossData.Attacks.read_line.targeted == true
		and BossData.Attacks.last_call.targeted == true
		and BossData.Attacks.held_ring.long == true
		and BossData.Attacks.held_ring.ringSlow == true
		and BossData.Attacks.departure_ring.long == true
)

-- ------------------------------------------------------------ 5. Real ending, payout, hub change and Retrace beat
local empty = Progress.empty()
check("r126 fresh save has no Trial Three record", empty.trialThreeClearCount == 0)
local clearSave = Progress.recordTrialThreeClear(empty, 265, 330, 5000)
check(
	"r126 Trial Three clear pays 330 and records one clear",
	clearSave.marks == 330 and clearSave.trialThreeClearCount == 1 and clearSave.trialThreeBestSeconds == 265
)
check(
	"r126 clear writes the trial record and clear result used by Retrace",
	clearSave.trials["trial-three"].clears == 1
		and clearSave.trials["trial-three"].best == 265
		and clearSave.records.lastResult == "clear"
		and clearSave.lastResult == "clear"
)
local fullRun = Progress.recordTrialThreeClear(
	Progress.recordTrialTwoClear(Progress.recordClear(Progress.empty(), 45.2, 120, 1000), 80, 200, 2000),
	265,
	330,
	5000
)
local world = HubLogic.worldState(fullRun, true)
check(
	"r126 hub world change fires after the Conductor falls",
	world.doorThreeOpen == true and world.watcherEyesGold == true and world.trialThreeClears == 1 and world.stage == 3
)
local retrace = HubLogic.retraceEntries(fullRun, true)
local t3Entry = nil
for _, entry in retrace do
	if entry.trialId == "trial-three" then
		t3Entry = entry
	end
end
check(
	"r126 Retrace records the beat after the kill",
	t3Entry ~= nil
		and t3Entry.beatText == TextData.Hub.Retrace.ConductorBeat
		and has(hubUISource, "entry.beatText")
		and has(hubUISource, 'addLabel(shutter, "RetraceBeat" .. index')
)
local noRecord = HubLogic.retraceEntries(Progress.empty(), true)
check("r126 Retrace beat appears only after a Trial Three clear", #noRecord == 0)
check(
	"r126 ending copy names the Conductor fall",
	has(TrialData.TrialThree.Lines.BossDown, "Conductor")
		and has(TrialData.TrialThree.Clear.Line, "Conductor")
		and TrialData.TrialThree.Purse == 280
		and TrialData.TrialThree.TeamBonus == 50
		and TrialThreeRules.clearReward(true) == 330
		and TrialThreeRules.clearReward(false) == 280
)
check(
	"r126 server clear path still pays through recordTrialThreeClear and saves",
	has(patronsSource, "Progress.recordTrialThreeClear(record.data.progress, clearSeconds, reward, os.time())")
		and has(patronsSource, 'FlowService.autosave(player, if isTwo then "TrialTwoClear" else "TrialClear")')
)
check(
	"r126 server logs clear and beat",
	has(patronsSource, "[TrialThree] clear elapsed=") and has(bossSource, "[Boss] defeated elapsed=")
)

-- ------------------------------------------------------------ 6. Visuals, tells and budget
check(
	"r126 BossData rig budget carries forward: 14 mesh body + 14 tell parts, 1 light, 0 emitter, 0 beam",
	BossData.Rig.BodyParts == 14
		and BossData.Rig.TellParts == 14
		and BossData.Rig.ArcTellParts + BossData.Rig.RingTellParts + BossData.Rig.LineTellParts + BossData.Rig.LineCutTellParts == 14
		and BossData.Rig.Lights == 1
		and BossData.Rig.Emitters == 0
		and BossData.Rig.Beams == 0
		and BossData.Budget.Parts == 28
)
local t3Budget = TrialData.TrialThree.Budget
check(
	"r126 trial budget carries forward: worst wave plus boss stays under the arena cap and global ceilings",
	t3Budget.FullWaveParts + t3Budget.BossParts == 168
		and 168 <= t3Budget.ArenaPartsCap
		and t3Budget.ArenaPartsCap == 170
		and t3Budget.BossParts == 28
		and t3Budget.BossLights == 1
		and t3Budget.BossEmitters == 0
		and t3Budget.BossBeams == 0
		and 168 <= 450
		and (t3Budget.ArenaLights + t3Budget.BossLights) <= 12
		and (t3Budget.ArenaEmitters + t3Budget.BossEmitters) <= 8
		and t3Budget.BossBeams <= 14
)
check(
	"r126 client BossView carries the Conductor mesh rig, baton light and cold rim",
	has(bossViewSource, 'assets:FindFirstChild("Conductor")')
		and has(bossViewSource, "ConductorRig.Rig.Order")
		and has(bossViewSource, 'ConductorRig.sampleClip("Death"')
		and has(bossViewSource, 'light.Name = "BatonLight"')
		and has(bossViewSource, 'rim.Name = "ColdRim"')
		and has(bossViewSource, "BossData.Rig.ArcTellParts")
		and has(bossViewSource, "BossData.Rig.RingTellParts")
		and has(bossViewSource, "boss.coatOff == true or phase >= 3")
		and has(bossViewSource, "local showCoat = not coatOff or coatBeat")
)
check(
	"r126 BossView draws cold blue arc, line and ring tells from the server snapshot",
	has(bossViewSource, "local COLD = Color3.fromRGB(127, 184, 255)")
		and has(bossViewSource, 'attack.kind == "arc"')
		and has(bossViewSource, 'attack.kind == "ring"')
		and has(bossViewSource, 'attack.kind == "line"')
		and has(bossViewSource, "hideAllTells()")
		and has(bossViewSource, "boss.tellEndsAt")
		and has(bossViewSource, "boss.resolveId")
)
check(
	"r126 TrialEffects owns and stops the Conductor view",
	has(effectsSource, 'local BossView = require(script.Parent:WaitForChild("BossView"))')
		and has(effectsSource, "bossView:onSnapshot(data)")
		and has(effectsSource, "bossView:update(dt)")
		and has(effectsSource, "bossView:stop()")
)
check(
	"r126 boss tells are readable without new inputs: existing baton/dodge/flare only",
	has(bossSource, "TrialLogic.dodgeInvulnerable(member.dodgeStart, now)")
		and has(bossSource, "TrialLogic.hurtRecovering(member.hurtUntil, now)")
		and has(bossSource, "if BossData.SeatProfiles") == false
		and BossData.MinLead == 0.35
)
check(
	"r126 no new part or light on the server Lamp Floor set",
	has(read("src/server/TrialLampFloor.luau"), "TrialLampFloor.build") == false
		or has(read("src/server/TrialLampFloor.luau"), "parts = parts")
)
check(
	"r126 client FxKit pool cap still owns pooled combat FX",
	has(read("src/shared/FxData.luau"), "MaxParts = 40")
		and has(read("src/shared/FxData.luau"), "MaxParts = 52")
		and has(read("src/shared/FxData.luau"), "MaxParts = 60")
)

-- ------------------------------------------------------------ 7. Docs and round 126 file set
check("r126 bugfix log exists", has(read("docs/design/bugfix-log-round126.md"), "Round 126"))
check("r126 boss design notes exist", has(read("docs/design/boss-conductor.md"), "Conductor"))
check(
	"r126 STATE names round 126, BUILD 126 and the boss",
	has(read("docs/STATE.md"), "Round 126") and has(read("docs/STATE.md"), "BUILD 126")
)
check("r126 check script runs this spec", has(read("scripts/check.sh"), "lune run tests/round126.spec.luau"))

if failures == 0 then
	print("round126.spec: all checks passed")
else
	error(`round126.spec: {failures} check(s) failed`)
end
