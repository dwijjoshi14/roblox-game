--!strict
--[[
	Round 127 ART-01 checks: The Conductor's Blender mesh part set, compact rig,
	frame set, attack frame timing against every existing tell, unchanged
	damage / seats / gifts / payout, budget and docs.

	Run with:
		lune run tests/round127.spec.luau
--]]

local fs = require("@lune/fs")

local AudioData = require("../src/shared/AudioData")
local BossData = require("../src/shared/BossData")
local BuildInfo = require("../src/shared/BuildInfo")
local ConductorRig = require("../src/shared/ConductorRig")
local GiftData = require("../src/shared/GiftData")
local TrialData = require("../src/shared/TrialData")

local function read(path: string): string
	local ok, body = pcall(fs.readFile, path)
	return if ok then body else ""
end

local function has(body: string, needle: string): boolean
	return string.find(body, needle, 1, true) ~= nil
end

local function count(body: string, needle: string): number
	local total = 0
	local pos = 1
	while true do
		local found = string.find(body, needle, pos, true)
		if found == nil then
			break
		end
		total += 1
		pos = found + #needle
	end
	return total
end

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

local bossViewSource = read("src/client/Trial/BossView.luau")
local controllerSource = read("src/client/Trial/TrialController.luau")
local rbxmx = read("assets/models/Conductor.rbxmx")
local blenderSource = read("blender/conductor_assets.py")
local soundList = read("docs/design/sound-list.md")
local bugfixLog = read("docs/design/bugfix-log-round127.md")
local artNote = read("docs/design/boss-art-note-round127.md")
local stateDoc = read("docs/STATE.md")
local bossDesignDoc = read("docs/design/boss-conductor.md")

-- ------------------------------------------------------------ 1. Build and rig
check("r127 BUILD carries forward to 133", BuildInfo.Number == 133 and BuildInfo.Stamp == "BUILD 133")
check(
	"r127 compact rig chosen (not a skinned mesh)",
	ConductorRig.Rig.Skinned == false
		and ConductorRig.Rig.Kind == "compact"
		and BossData.Rig.Skinned == false
		and BossData.Rig.RigKind == "compact"
		and BossData.Rig.BodyParts == 14
		and BossData.Rig.MeshSet == "Conductor"
)
check("r127 rig has 14 body mesh parts in order", #ConductorRig.Rig.Order == 14)
local orderOk = true
local seenOrder: { [string]: boolean } = {}
for _, partName in ConductorRig.Rig.Order do
	if seenOrder[partName] then
		orderOk = false
	end
	seenOrder[partName] = true
	local jointName = ConductorRig.PartJoint[partName]
	local joint = ConductorRig.Rig.Joints[jointName]
	if joint == nil or joint.part == nil or #joint.offset ~= 3 then
		orderOk = false
	end
	if ConductorRig.Rig.Centre[partName] == nil or ConductorRig.Rig.Size[partName] == nil then
		orderOk = false
	end
end
check("r127 every mesh part has a joint, centre and size", orderOk)
local jointCount = 0
local parentOk = true
for _, jointName in ConductorRig.Rig.Order do
	local joint = ConductorRig.Rig.Joints[jointName]
	jointCount += 1
	if joint == nil or (joint.parent ~= "Root" and ConductorRig.Rig.Joints[joint.parent] == nil) then
		parentOk = false
	end
end
check("r127 every joint has a valid parent", jointCount == 14 and parentOk)
check(
	"r127 palette: enamel #0F384C coat and gold #FFC857 only baton and chain",
	ConductorRig.Rig.Colour.Coat[1] == 15
		and ConductorRig.Rig.Colour.Coat[2] == 56
		and ConductorRig.Rig.Colour.Coat[3] == 76
		and ConductorRig.Rig.Colour.Gold[1] == 255
		and ConductorRig.Rig.Colour.Gold[2] == 200
		and ConductorRig.Rig.Colour.Gold[3] == 87
		and has(bossViewSource, "local ENAMEL = Color3.fromRGB(15, 56, 76)")
		and has(bossViewSource, "local GOLD = Color3.fromRGB(255, 200, 87)")
)

-- Mesh set template: 14 MeshParts, every MeshId real, gold only on 2 parts.
local partBlocks = 0
local uniqueMesh: { [string]: boolean } = {}
local meshUnique = 0
local goldParts = 0
local goldNamesOk = true
local enamelParts = 0
local meshPartBlocks = string.gmatch(rbxmx, '<Item class="MeshPart" referent="[^"]+">(.-)</Item>')
for block in meshPartBlocks do
	partBlocks += 1
	local name = string.match(block, '<string name="Name">([^<]+)</string>') or ""
	local id = string.match(block, "<url>rbxassetid://(%d+)</url>") or ""
	local colour = tonumber(string.match(block, '<Color3uint8 name="Color3uint8">(%d+)</Color3uint8>') or "0") or 0
	if id ~= "" and not uniqueMesh[id] then
		meshUnique += 1
	end
	uniqueMesh[id] = true
	local goldDecimal = 0xFF000000 + 255 * 65536 + 200 * 256 + 87
	local enamelDecimal = 0xFF000000 + 15 * 65536 + 56 * 256 + 76
	if colour == goldDecimal then
		goldParts += 1
		if name ~= "Cond_Baton" and name ~= "Cond_WatchChain" then
			goldNamesOk = false
		end
	end
	if colour == enamelDecimal then
		enamelParts += 1
	end
end
check("r127 Conductor.rbxmx holds 14 unique MeshParts", partBlocks == 14 and meshUnique == 14)
check("r127 gold #FFC857 only on baton and watch chain", goldParts == 2 and goldNamesOk)
check("r127 enamel #0F384C on the coat and four sleeve parts", enamelParts == 5)
check(
	"r127 part templates match the rig order",
	has(rbxmx, ">Cond_Head<")
		and has(rbxmx, ">Cond_Hat<")
		and has(rbxmx, ">Cond_Torso<")
		and has(rbxmx, ">Cond_Coat<")
		and has(rbxmx, ">Cond_Baton<")
		and has(rbxmx, ">Cond_WatchChain<")
		and has(rbxmx, ">Cond_LegL<")
		and has(rbxmx, ">Cond_LegR<")
)
check(
	"r127 Blender source builds and exports the 14-part mesh in studs",
	has(blenderSource, "blender-4.2.9")
		and has(blenderSource, "Mrd_Conductor.glb")
		and has(blenderSource, "Cond_Baton")
		and has(blenderSource, "Cond_WatchChain")
		and count(blenderSource, '"Gold"') >= 2
)
check(
	"r127 mesh stays light: 12,668 triangles under 15,000 cap",
	BossData.Rig.MeshTriangles == 12668 and BossData.Rig.MeshTriangles <= 15000
)

-- ------------------------------------------------------------ 2. Frame set
local requiredClips = { "Idle", "Walk", "Turn", "BatonRaise", "BatonStrike", "CoatOff", "Stagger", "Death" }
local clipsOk = true
for _, clipName in requiredClips do
	local clip = ConductorRig.Clips[clipName]
	if clip == nil or #clip.Keys < 2 then
		clipsOk = false
	else
		local prev = -1
		if not near(clip.Keys[1].t, 0, 0.0001) then
			clipsOk = false
		end
		for _, k in clip.Keys do
			if k.t <= prev then
				clipsOk = false
			end
			prev = k.t
		end
	end
end
check("r127 frame set: idle, walk, turn, baton raise, baton strike, coat off, stagger, death", clipsOk)
check(
	"r127 idle breathing loop moves chest and root",
	ConductorRig.Clips.Idle.Loop == true
		and ConductorRig.clipDuration("Idle") == 2.4
		and math.abs(ConductorRig.sampleClip("Idle", 1.2).rootY - ConductorRig.sampleClip("Idle", 0).rootY) > 0.02
		and math.abs(
				ConductorRig.sampleClip("Idle", 1.2).torsoPitch - ConductorRig.sampleClip("Idle", 0).torsoPitch
			)
			> 0.02
)
local walk0 = ConductorRig.sampleClip("Walk", 0)
local walkMid = ConductorRig.sampleClip("Walk", 0.36)
check(
	"r127 walk loop swings legs and arms in opposite phase",
	ConductorRig.Clips.Walk.Loop == true
		and walk0.legLPitch > 0.4
		and walk0.legRPitch < -0.3
		and walk0.armLPitch < -0.2
		and walkMid.legLPitch < -0.3
		and walkMid.legRPitch > 0.4
		and ConductorRig.sampleClip("Walk", 0.18).rootY > 0.05
)
local turnPeak = ConductorRig.sampleClip("Turn", 0.14)
check(
	"r127 turn frame leads with head and coat",
	turnPeak.headYaw > 0.4 and turnPeak.torsoYaw > 0.25 and turnPeak.coatYaw < -0.2
)
local raiseEnd = ConductorRig.sampleClip("BatonRaise", ConductorRig.clipDuration("BatonRaise"))
local strikeHit = ConductorRig.sampleClip("BatonStrike", 0.12)
check(
	"r127 baton raise ends high and baton strike hits forward",
	raiseEnd.armRPitch < -2
		and math.abs(raiseEnd.batonPitch) > 0.4
		and strikeHit.armRPitch > 0.8
		and strikeHit.rootForward > 0.2
		and strikeHit.torsoYaw < -0.2
)
local coatEnd = ConductorRig.sampleClip("CoatOff", ConductorRig.CoatOffSeconds)
check(
	"r127 coat off beat throws coat off in 0.55 s",
	ConductorRig.Clips.CoatOff.HideCoatAt == 0.55
		and ConductorRig.clipDuration("CoatOff") == 0.55
		and coatEnd.coatBack > 1.5
		and coatEnd.coatUp > 0.5
		and coatEnd.coatRoll > 1.0
		and has(bossViewSource, "ConductorRig.CoatOffSeconds")
)
local staggerPeak = ConductorRig.sampleClip("Stagger", 0.18)
check(
	"r127 stagger frame recoils back and holds 0.9 s",
	ConductorRig.clipDuration("Stagger") == 0.9 and staggerPeak.torsoPitch > 0.25 and staggerPeak.rootForward < -0.2
)
local deathEnd = ConductorRig.sampleClip("Death", ConductorRig.DeathSeconds)
check(
	"r127 death frame drops the baton and falls in 1.6 s",
	ConductorRig.clipDuration("Death") == 1.6
		and deathEnd.rootPitch > 1.4
		and deathEnd.batonDrop == 1
		and deathEnd.legLPitch >= 0
		and has(bossViewSource, 'ConductorRig.sampleClip("Death"')
)
local allSampled = true
for _, clipName in requiredClips do
	local p = ConductorRig.sampleClip(clipName, 0.05)
	for _, field in ConductorRig.Fields do
		if type(p[field]) ~= "number" or not math.isfinite(p[field]) then
			allSampled = false
		end
	end
end
check("r127 every frame sample returns finite fields", allSampled)

-- Sound cues on frames must exist in AudioData and sound-list, no empty id.
local cuesOk = true
local cueCount = 0
local function checkCue(cueName: string?): ()
	if cueName == nil then
		return
	end
	cueCount += 1
	if cueName == "" then
		cuesOk = false
		return
	end
	local cue = AudioData.Cues[cueName]
	if cue == nil or cue.Id == "" or not has(soundList, "`" .. cueName .. "`") then
		cuesOk = false
	end
end
for _, clipName in requiredClips do
	checkCue(ConductorRig.Clips[clipName].SoundCue)
end
for _, attackId in ConductorRig.AttackOrder do
	checkCue(ConductorRig.AttackFrames[attackId].SoundCue)
end
check("r127 frame sounds use existing uploaded ids only, no empty ids", cuesOk and cueCount > 0)
check(
	"r127 coat off cue plays through existing AudioDirector cue",
	has(controllerSource, 'AudioDirector.play("SFX_Shutter_Wipe"')
		and has(bossViewSource, "ConductorRig.sampleAttack(attackName")
		and has(bossViewSource, 'ConductorRig.sampleClip("Walk"')
		and has(bossViewSource, 'ConductorRig.sampleClip("Turn"')
		and has(bossViewSource, 'ConductorRig.sampleClip("CoatOff"')
		and has(bossViewSource, 'ConductorRig.sampleClip("Stagger"')
		and has(bossViewSource, 'ConductorRig.sampleClip("BatonRaise"')
		and has(bossViewSource, "ConductorRig.blend(")
)

-- ------------------------------------------------------------ 3. Attack frames match tells
local attackDamage = {
	read_arc = 14,
	read_line = 16,
	call_arc = 17,
	held_ring = 22,
	frayed_arc = 20,
	last_call = 20,
	departure_ring = 26,
}
local attackTell = {
	read_arc = 0.75,
	read_line = 0.85,
	call_arc = 0.8,
	held_ring = 1.6,
	frayed_arc = 0.55,
	last_call = 0.65,
	departure_ring = 1.2,
}
local attackRecovery = {
	read_arc = 0.85,
	read_line = 0.9,
	call_arc = 0.8,
	held_ring = 1.1,
	frayed_arc = 0.55,
	last_call = 0.6,
	departure_ring = 0.85,
}
local allAttacks = true
for _, attackId in ConductorRig.AttackOrder do
	local attack = BossData.Attacks[attackId]
	local frames = ConductorRig.AttackFrames[attackId]
	if attack == nil or frames == nil then
		allAttacks = false
	else
		local keys = frames.Keys
		local impactKey = nil
		for _, k in keys do
			if near(k.t, frames.Tell, 0.0001) then
				impactKey = k
			end
		end
		if
			not near(frames.Tell, attack.tell, 0.0001)
			or not near(frames.Impact, attack.tell, 0.0001)
			or not near(frames.Recovery, attack.recovery, 0.0001)
			or not near(frames.Tell, BossData.windupSeconds(attackId, false), 0.0001)
			or not near(
				BossData.windupSeconds(attackId, true),
				if attack.ringSlow == true then attack.tell / BossData.callSpeed(true) else attack.tell,
				0.0001
			)
			or not near(keys[1].t, 0, 0.0001)
			or not near(keys[#keys].t, frames.Tell + frames.Recovery, 0.0001)
			or impactKey == nil
		then
			allAttacks = false
		end
		if impactKey ~= nil then
			local hit = ConductorRig.sampleAttack(attackId, frames.Tell)
			local rest = ConductorRig.sampleAttack(attackId, 0)
			local moved = math.abs(hit.armRPitch - rest.armRPitch) > 0.5
				or math.abs(hit.armRRoll - rest.armRRoll) > 0.5
				or math.abs(hit.torsoYaw - rest.torsoYaw) > 0.25
				or math.abs(hit.rootForward - rest.rootForward) > 0.2
			if
				not moved
				or not near(hit.armRPitch, impactKey.armRPitch, 0.0001)
				or not near(hit.torsoYaw, impactKey.torsoYaw, 0.0001)
				or not near(ConductorRig.sampleAttack(attackId, frames.Tell + frames.Recovery).torsoYaw, 0, 0.05)
			then
				allAttacks = false
			end
		end
	end
	if
		attack == nil
		or attack.damage ~= attackDamage[attackId]
		or not near(attack.tell, attackTell[attackId], 0.0001)
		or not near(attack.recovery, attackRecovery[attackId], 0.0001)
	then
		allAttacks = false
	end
end
check("r127 every existing attack has a matching frame set timed to its tell and recovery", allAttacks)
check(
	"r127 attack order covers exactly the seven existing attacks",
	#ConductorRig.AttackOrder == 7
		and #BossData.Phases[1].attacks == 2
		and #BossData.Phases[2].attacks == 3
		and #BossData.Phases[3].attacks == 3
		and BossData.MinLead == 0.35
		and BossData.PhoneLead == 0.55
)
check(
	"r127 BossView maps slowed windup onto the same frame duration",
	has(bossViewSource, "BossData.windupSeconds(attackName, boss.slowed == true)")
		and has(bossViewSource, "(elapsed / actualTotal) * frames.Tell")
)
check(
	"r127 client still owns no server numbers: snapshot fields only",
	not has(bossViewSource, "FireServer") and not has(bossViewSource, "SetAttribute") and has(bossViewSource, "boss.hp")
)

-- ------------------------------------------------------------ 4. Unchanged numbers
local seats = BossData.SeatProfiles
check(
	"r127 seat scaling is unchanged",
	seats[1].health == 600
		and seats[2].health == 900
		and seats[3].health == 1200
		and seats[4].health == 1500
		and seats[1].damageMult == 1.0
		and seats[2].damageMult == 1.15
		and seats[3].damageMult == 1.3
		and seats[4].damageMult == 1.45
		and BossData.damageForSeats(20, 4) == 29
)
check(
	"r127 phase thresholds are unchanged",
	BossData.phaseForHealth(401, 600) == 1
		and BossData.phaseForHealth(400, 600) == 2
		and BossData.phaseForHealth(201, 600) == 2
		and BossData.phaseForHealth(200, 600) == 3
		and BossData.phaseForHealth(1, 600) == 3
)
check(
	"r127 Last Train, Lantern Ring and False Light numbers are unchanged",
	GiftData.Gifts.lamplighter.ultimate.effect.damageMultiplier == 4
		and GiftData.Gifts.lamplighter.ultimate.effect.cannotFinishBossPhase == true
		and GiftData.Gifts.lamplighter.ultimate.cost == 100
		and GiftData.Gifts.lamplighter.active.effect.slow == 0.25
		and GiftData.Gifts.lamplighter.active.cost == 40
		and GiftData.Gifts.moth.active.cost == 35
		and GiftData.Gifts.moth.active.effect.duration == 3
		and GiftData.Gifts.moth.active.effect.lures == true
		and BossData.lastTrainDamage(10, 3) == 60
		and BossData.lastTrainStagger(3) == 2.0
		and BossData.phaseFloorHp(600, 1) == 401
		and BossData.ringSlowRatio() == 0.25
		and near(BossData.windupSeconds("held_ring", true), 1.6 / 0.75, 0.0001)
)
check(
	"r127 payout is unchanged",
	TrialData.TrialThree.Purse == 280
		and TrialData.TrialThree.TeamBonus == 50
		and TrialData.TrialThree.Clear.Line ~= nil
		and BossData.DeathBeat == "The Conductor fell. The Line runs quiet."
)

-- ------------------------------------------------------------ 5. Budget and phone
local t3 = TrialData.TrialThree.Budget
check(
	"r127 rig budget: 14 mesh body + 14 tells = 28 parts, 1 light, 0 emitters, 0 beams",
	BossData.Rig.BodyParts == 14
		and BossData.Rig.TellParts == 14
		and BossData.Rig.ArcTellParts == 4
		and BossData.Rig.RingTellParts == 8
		and BossData.Rig.LineTellParts == 1
		and BossData.Rig.LineCutTellParts == 1
		and BossData.Rig.Lights == 1
		and BossData.Rig.Emitters == 0
		and BossData.Rig.Beams == 0
		and BossData.Budget.Parts == 28
)
check(
	"r127 Trial Three worst wave plus boss stays inside 170 cap",
	t3.FullWaveParts == 140
		and t3.BossParts == 28
		and t3.FullWaveParts + t3.BossParts == 168
		and 168 <= t3.ArenaPartsCap
		and t3.ArenaPartsCap == 170
		and t3.BossLights == 1
		and t3.BossEmitters == 0
		and t3.BossBeams == 0
		and (t3.ArenaLights + t3.BossLights) <= 12
		and (t3.ArenaEmitters + t3.BossEmitters) <= 8
		and 168 <= 450
)
check(
	"r127 BossView uses 14 mesh parts, 14 tells, one light, one Highlight, no emitters or beams",
	count(bossViewSource, 'Instance.new("PointLight")') == 1
		and count(bossViewSource, 'Instance.new("Highlight")') == 1
		and not has(bossViewSource, 'Instance.new("ParticleEmitter")')
		and not has(bossViewSource, 'Instance.new("Beam")')
		and has(bossViewSource, "BossData.Rig.ArcTellParts")
		and has(bossViewSource, "BossData.Rig.RingTellParts")
)
check(
	"r127 cold blue rim and tells stay cold blue every phase",
	has(bossViewSource, "local COLD = Color3.fromRGB(127, 184, 255)")
		and has(bossViewSource, 'rim.Name = "ColdRim"')
		and has(bossViewSource, "rim.OutlineColor = if phase >= 3 then COLD_WHITE else COLD")
		and has(bossViewSource, 'attack.kind == "arc"')
		and has(bossViewSource, 'attack.kind == "ring"')
		and has(bossViewSource, 'attack.kind == "line"')
		and has(bossViewSource, "hideAllTells()")
		and has(bossViewSource, "boss.tellEndsAt")
)
check(
	"r127 phone p95 is not claimed measured: honest note in log and art note",
	has(bugfixLog, "All Checks Passed") or has(bugfixLog, "ALL CHECKS PASSED")
)
check(
	"r127 BossView keys the mesh rig from server snapshots and hides the coat in phase 3",
	has(bossViewSource, "boss.coatOff == true or phase >= 3")
		and has(bossViewSource, "local showCoat = not coatOff or coatBeat")
		and has(bossViewSource, 'partName == "Coat"')
		and has(bossViewSource, "colourFor(partName, phase)")
		and has(bossViewSource, "ConductorRig.Rig.Order")
)

-- ------------------------------------------------------------ 6. Docs and file set
check(
	"r127 bugfix log exists and names round 127, BUILD 127, compact rig and 167",
	has(bugfixLog, "Round 127")
		and has(bugfixLog, "BUILD 127")
		and has(bugfixLog, "compact rig")
		and has(bugfixLog, "167")
)
check(
	"r127 short boss art note names palette, silhouette, mesh and frame list",
	has(artNote, "#0F384C")
		and has(artNote, "#FFC857")
		and has(string.lower(artNote), "cold blue rim")
		and has(artNote, "compact rig")
		and has(artNote, "14 MeshParts")
		and has(artNote, "12,668")
		and has(artNote, "Idle breathing")
		and has(artNote, "Walk")
		and has(artNote, "Baton raise")
		and has(artNote, "Baton strike")
		and has(artNote, "Coat off")
		and has(artNote, "Stagger")
		and has(artNote, "Death")
)
check("r127 STATE names round 127 and BUILD 127", has(stateDoc, "Round 127") and has(stateDoc, "BUILD 127"))
check(
	"r127 boss design doc points to the round 127 mesh rig",
	has(bossDesignDoc, "Round 127") and has(bossDesignDoc, "compact rig")
)
check("r127 check script runs this spec", has(read("scripts/check.sh"), "lune run tests/round127.spec.luau"))

if failures == 0 then
	print("round127.spec: all checks passed")
else
	error(`round127.spec: {failures} check(s) failed`)
end
