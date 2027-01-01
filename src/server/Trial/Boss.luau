--!strict
--[[
	Boss.luau (server/Trial)
	Round 126 BOS-01: The Conductor.

	Owns the boss state, phase changes, every attack tell and hit, the gift
	interactions and the ending. The server computes health, phase, damage and
	seat scaling from the room seats; the client only draws the snapshot.

	Every lethal attack winds up for at least BossData.MinLead (0.35 s). The
	shortest tell here is 0.55 s. The windup timer runs slower inside a live
	Lantern Ring, so a long telegraph lasts 25% longer at its base ratio.
--]]
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local BossData = require(Shared:WaitForChild("BossData"))
local GiftData = require(Shared:WaitForChild("GiftData"))
local TrialData = require(Shared:WaitForChild("TrialData"))
local TrialLogic = require(Shared:WaitForChild("TrialLogic"))
local TrialThreeRules = require(Shared:WaitForChild("TrialThreeRules"))

local Hub = require(script.Parent:WaitForChild("Hub"))
type Room = Hub.Room
type Trial = Hub.Trial
type Boss = any

local clearEnemies: any = nil
local clearRoom: any = nil
local damageBearer: any = nil
local flatDistance: any = nil
local memberList: any = nil
local roomDirty: any = nil
local roomEvent: any = nil
local roomSay: any = nil
local rootOf: any = nil
local seatCount: any = nil
local setFor: any = nil
local setEvent: any = nil

local function activeMembers(room: Room): { Trial }
	local list: { Trial } = {}
	for _, member in memberList(room) do
		if member.phase == "Active" then
			table.insert(list, member)
		end
	end
	return list
end

local function nearestMember(room: Room, pos: Vector3): (Trial?, Vector3?)
	local best: Trial? = nil
	local bestPos: Vector3? = nil
	local bestDist = math.huge
	for _, member in activeMembers(room) do
		local root = rootOf(member.player)
		if root ~= nil then
			local d = flatDistance(pos, root.Position)
			if d < bestDist then
				bestDist = d
				best = member
				bestPos = root.Position
			end
		end
	end
	return best, bestPos
end

-- Live Lantern Ring zones from every member of the room. The ring numbers come
-- from the gift row: radius 4, slow 25%, life 4 s, server clock.
local function ringZones(room: Room, now: number): { BossData.RingZone }
	local zones: { BossData.RingZone } = {}
	local effect: any = GiftData.Gifts.lamplighter.active.effect
	local baseSlow = if typeof(effect.slow) == "number" then effect.slow else 0.25
	for _, member in memberList(room) do
		if member.giftRingId > 0 and member.giftRingUntil > now then
			table.insert(
				zones,
				{
					x = member.giftRingX,
					z = member.giftRingZ,
					radius = member.giftRingRadius,
					slow = member.giftRingSlow,
					endsAt = member.giftRingUntil,
					baseSlow = baseSlow,
				} :: any
			)
		end
	end
	return zones
end

local function decoysFrom(room: Room, now: number): { BossData.Decoy }
	local decoys: { BossData.Decoy } = {}
	for _, member in memberList(room) do
		if member.giftDecoyId > 0 and member.giftDecoyUntil > now then
			table.insert(decoys, {
				id = member.giftDecoyId,
				x = member.giftDecoyX,
				z = member.giftDecoyZ,
				untilAt = member.giftDecoyUntil,
			})
		end
	end
	return decoys
end

local function consumeDecoy(room: Room, decoyId: number): boolean
	for _, member in memberList(room) do
		if member.giftDecoyId == decoyId and member.giftDecoyUntil > 0 then
			member.giftDecoyUntil = 0
			member.dirty = true
			return true
		end
	end
	return false
end

local function faceTarget(boss: Boss, targetPos: Vector3?): ()
	if targetPos == nil then
		return
	end
	local dx = targetPos.X - boss.pos.X
	local dz = targetPos.Z - boss.pos.Z
	local len = math.sqrt(dx * dx + dz * dz)
	if len > 0.05 then
		boss.faceX = dx / len
		boss.faceZ = dz / len
	end
end

-- Phase change: interrupt the current attack, give the room a short breath,
-- turn the coat off in phase 3 and set the phase music cue in the snapshot.
local function enterPhase(room: Room, boss: Boss, phase: number): ()
	local def = room.def
	local phaseDef = BossData.Phases[phase]
	if phaseDef == nil then
		return
	end
	boss.phase = phase
	boss.phaseId += 1
	boss.coatOff = phaseDef.coatOff == true
	boss.attack = ""
	boss.windupLeft = 0
	boss.windupTotal = 0
	boss.attackIndex = 0
	boss.attackCooldown = 0.45
	boss.state = "Stagger"
	boss.stateClock = 0
	boss.staggerLeft = 0.9
	local line = if def.Lines ~= nil and def.Lines[`BossPhase{phase}`] ~= nil
		then def.Lines[`BossPhase{phase}`]
		else phaseDef.line
	roomSay(room, line)
	roomDirty(room)
	print(
		`[Boss] phase={phase} name={phaseDef.name} hp={boss.hp}/{boss.maxHp} coatOff={tostring(boss.coatOff)} cue={phaseDef.musicCue}`
	)
end

local function applyHp(room: Room, boss: Boss, hpAfter: number): ()
	boss.hp = math.clamp(hpAfter, 0, boss.maxHp)
	boss.hpShown = boss.hp
	roomDirty(room)
end

local function die(room: Room, boss: Boss): ()
	if boss.dead then
		return
	end
	boss.dead = true
	boss.hp = 0
	boss.attack = ""
	boss.windupLeft = 0
	boss.recoverLeft = 0
	boss.staggerLeft = 0
	boss.state = "Dead"
	boss.stateClock = 0
	room.bossDefeated = true
	room.bossPhase = false
	if clearEnemies ~= nil then
		clearEnemies(room)
	end
	roomSay(room, room.def.Lines.BossDown or BossData.DeathBeat)
	roomEvent(room, TrialData.Events.Kill)
	print(`[Boss] defeated elapsed={string.format("%.1f", room.elapsed)} seats={boss.seatCount} phase={boss.phase}`)
	roomDirty(room)
	if clearRoom ~= nil then
		clearRoom(room)
	end
end

local function damageBoss(room: Room, boss: Boss, amount: number): number
	if boss == nil or boss.dead or room.phase ~= "Active" then
		if boss == nil then
			return 0
		end
		return boss.hp
	end
	local clean = if typeof(amount) == "number" and math.isfinite(amount) then math.max(0, amount) else 0
	local hpAfter = math.max(0, boss.hp - clean)
	applyHp(room, boss, hpAfter)
	if hpAfter <= 0 then
		die(room, boss)
		return 0
	end
	local wantPhase = BossData.phaseForHealth(boss.hp, boss.maxHp)
	if wantPhase > boss.phase then
		enterPhase(room, boss, wantPhase)
	end
	return boss.hp
end

local function resolveAttack(room: Room, boss: Boss, now: number): ()
	local attack = BossData.Attacks[boss.attack]
	local hits = 0
	if attack == nil then
		return
	end
	local origin = boss.pos
	local damage = BossData.damageForSeats(attack.damage, boss.seatCount)
	local function hitMember(member: Trial): boolean
		if member.phase ~= "Active" then
			return false
		end
		local root = rootOf(member.player)
		if root == nil then
			return false
		end
		if TrialLogic.dodgeInvulnerable(member.dodgeStart, now) then
			setEvent(member, TrialData.Events.Graze)
			member.dirty = true
			return false
		end
		if TrialLogic.hurtRecovering(member.hurtUntil, now) then
			return false
		end
		damageBearer(member, damage, BossData.Id, origin)
		return true
	end
	if attack.kind == "arc" then
		local range = attack.range or 7
		local half = math.rad((attack.angle or 140) * 0.5)
		local cosHalf = math.cos(half)
		for _, member in activeMembers(room) do
			local root = rootOf(member.player)
			if root ~= nil then
				local dx, dz = root.Position.X - origin.X, root.Position.Z - origin.Z
				local dist = math.sqrt(dx * dx + dz * dz)
				if dist <= range + 0.4 and math.abs(root.Position.Y - origin.Y) <= 6 then
					local nx, nz = dx, dz
					if dist > 0.05 then
						nx, nz = dx / dist, dz / dist
					end
					local dot = nx * boss.aimX + nz * boss.aimZ
					if dot >= cosHalf then
						if hitMember(member) then
							hits += 1
						end
					end
				end
			end
		end
	elseif attack.kind == "ring" then
		local radius = attack.radius or 8
		for _, member in activeMembers(room) do
			local root = rootOf(member.player)
			if root ~= nil then
				local dx, dz = root.Position.X - origin.X, root.Position.Z - origin.Z
				if math.sqrt(dx * dx + dz * dz) <= radius + 0.4 and math.abs(root.Position.Y - origin.Y) <= 6 then
					if hitMember(member) then
						hits += 1
					end
				end
			end
		end
	elseif attack.kind == "line" then
		local length = attack.length or 16
		local halfWidth = attack.halfWidth or 1.6
		local target: Trial? = nil
		for _, member in activeMembers(room) do
			if member.player == boss.targetPlayer then
				target = member
				break
			end
		end
		if target == nil then
			target = nearestMember(room, origin)
		end
		local targetPos: Vector3? = nil
		if target ~= nil then
			local root = rootOf(target.player)
			if root ~= nil then
				targetPos = root.Position
			end
		end
		local tx = if targetPos ~= nil then targetPos.X else origin.X + boss.aimX * length
		local tz = if targetPos ~= nil then targetPos.Z else origin.Z + boss.aimZ * length
		local decoys = decoysFrom(room, now)
		local decoy = BossData.lineDecoy(origin.X, origin.Z, tx, tz, decoys, now)
		if decoy ~= nil then
			-- False Light eats one targeted line. No Bearer takes damage.
			consumeDecoy(room, decoy.id)
			roomDirty(room)
			print(
				`[Gift] false_light absorbed boss=conductor line={attack.id} decoyId={decoy.id} damage={damage} phase={boss.phase}`
			)
		elseif target ~= nil and targetPos ~= nil then
			local inLine =
				GiftData.inLane(origin.X, origin.Z, boss.aimX, boss.aimZ, targetPos.X, targetPos.Z, length, halfWidth)
			if inLine and math.abs(targetPos.Y - origin.Y) <= 6 then
				if hitMember(target) then
					hits += 1
				end
			end
		end
	end
	boss.resolveId += 1
	boss.lastResolveAttack = attack.id
	boss.lastHitCount = hits
	boss.lastTellWasSlowed = boss.slowed == true and attack.ringSlow == true
	roomDirty(room)
	print(
		`[Boss] resolve attack={attack.id} phase={boss.phase} damage={damage} hits={hits} slowed={tostring(
			boss.slowed == true
		)} resolveId={boss.resolveId}`
	)
end

local function startWindup(room: Room, boss: Boss, now: number): ()
	local phaseDef = BossData.Phases[boss.phase]
	if phaseDef == nil then
		return
	end
	boss.attackIndex += 1
	local attack = BossData.attackFor(boss.phase, boss.attackIndex)
	if attack == nil then
		return
	end
	local target, targetPos = nearestMember(room, boss.pos)
	boss.attack = attack.id
	boss.windupTotal = attack.tell
	boss.windupLeft = attack.tell
	boss.attackStartedAt = now
	boss.attackId += 1
	boss.targetPlayer = if target ~= nil then target.player else nil
	boss.aimX = boss.faceX
	boss.aimZ = boss.faceZ
	if targetPos ~= nil then
		local dx, dz = targetPos.X - boss.pos.X, targetPos.Z - boss.pos.Z
		local len = math.sqrt(dx * dx + dz * dz)
		if len > 0.05 then
			boss.aimX = dx / len
			boss.aimZ = dz / len
		end
	end
	boss.faceX = boss.aimX
	boss.faceZ = boss.aimZ
	boss.ringX = boss.pos.X
	boss.ringZ = boss.pos.Z
	boss.state = "Windup"
	boss.stateClock = 0
	roomDirty(room)
	print(
		`[Boss] tell phase={boss.phase} attack={attack.id} tell={string.format("%.2f", attack.tell)} attackId={boss.attackId} target={if boss.targetPlayer
				~= nil
			then boss.targetPlayer.Name
			else "-"}`
	)
end

local function moveBoss(room: Room, boss: Boss, dt: number, speedScale: number, targetPos: Vector3?): ()
	if targetPos == nil then
		return
	end
	local set = setFor(room)
	local dx, dz = targetPos.X - boss.pos.X, targetPos.Z - boss.pos.Z
	local dist = math.sqrt(dx * dx + dz * dz)
	if dist <= BossData.MoveStopRange or dist < 0.05 then
		return
	end
	local phaseDef = BossData.Phases[boss.phase]
	local speed = if phaseDef ~= nil then phaseDef.moveSpeed else 5
	local step = math.min(dist - BossData.MoveStopRange, speed * speedScale * dt)
	local nx = boss.pos.X + dx / dist * step
	local nz = boss.pos.Z + dz / dist * step
	local bounds = set.bounds
	local margin = 2.5
	nx = math.clamp(nx, bounds.minX + margin, bounds.maxX - margin)
	nz = math.clamp(nz, bounds.minZ + margin, bounds.maxZ - margin)
	boss.pos = Vector3.new(nx, boss.pos.Y, nz)
end

local function tickBoss(room: Room, boss: Boss, dt: number): ()
	local now = os.clock()
	local slow = BossData.slowAt(boss.pos.X, boss.pos.Z, ringZones(room, now), now)
	boss.slowed = slow > 0
	local speedScale = BossData.callSpeed(boss.slowed)
	boss.stateClock += dt
	local _, targetPos = nearestMember(room, boss.pos)
	if boss.state == "Enter" then
		boss.faceX, boss.faceZ = 0, 1
		if boss.stateClock >= BossData.EnterSeconds then
			boss.attackIndex = 0
			boss.attackCooldown = 0.6
			boss.state = "Idle"
			boss.stateClock = 0
			roomDirty(room)
		end
	elseif boss.state == "Idle" then
		boss.attackCooldown = math.max(0, boss.attackCooldown - dt * speedScale)
		faceTarget(boss, targetPos)
		moveBoss(room, boss, dt, speedScale, targetPos)
		faceTarget(boss, targetPos)
		if boss.attackCooldown <= 0 then
			startWindup(room, boss, now)
		end
	elseif boss.state == "Windup" then
		faceTarget(boss, targetPos)
		boss.windupLeft -= dt * speedScale
		if boss.windupLeft <= 0 then
			boss.windupLeft = 0
			local attack = BossData.Attacks[boss.attack]
			resolveAttack(room, boss, now)
			boss.recoverLeft = if attack ~= nil then attack.recovery else 0.7
			boss.attack = "" -- keep last attack for the snapshot resolve flash? attack cleared after resolve
			boss.state = "Recover"
			boss.stateClock = 0
			roomDirty(room)
		end
	elseif boss.state == "Recover" then
		boss.recoverLeft -= dt
		if boss.recoverLeft <= 0 then
			local phaseDef = BossData.Phases[boss.phase]
			boss.attackCooldown = if phaseDef ~= nil then phaseDef.cadence else 0.7
			boss.state = "Idle"
			boss.stateClock = 0
			roomDirty(room)
		end
	elseif boss.state == "Stagger" then
		boss.staggerLeft -= dt
		boss.windupLeft = 0
		if boss.staggerLeft <= 0 then
			boss.staggerLeft = 0
			boss.attackCooldown = 0.35
			boss.state = "Idle"
			boss.stateClock = 0
			roomDirty(room)
		end
	end
end

local Boss = {}

function Boss.enter(room: Room): ()
	if room.trialId ~= "trial-three" or room.boss ~= nil or room.phase ~= "Active" then
		return
	end
	local set = setFor(room)
	if set == nil then
		return
	end
	local seats = BossData.seatCount(seatCount(room))
	local profile = BossData.profileForSeats(seats)
	local o = set.origin.Position
	local boss: Boss = {
		id = 1,
		active = true,
		dead = false,
		seats = seats,
		seatCount = seats,
		hp = profile.health,
		maxHp = profile.health,
		hpShown = profile.health,
		phase = 1,
		phaseId = 1,
		state = "Enter",
		stateClock = 0,
		attack = "",
		attackIndex = 0,
		attackId = 0,
		resolveId = 0,
		attackStartedAt = -10,
		windupLeft = 0,
		windupTotal = 0,
		recoverLeft = 0,
		staggerLeft = 0,
		attackCooldown = 0,
		pos = Vector3.new(o.X, o.Y + 3.1, o.Z - 10),
		arenaOrigin = o,
		faceX = 0,
		faceZ = 1,
		aimX = 0,
		aimZ = 1,
		ringX = o.X,
		ringZ = o.Z - 10,
		slowed = false,
		coatOff = false,
		targetPlayer = nil,
		lastResolveAttack = "",
		lastHitCount = 0,
		lastTellWasSlowed = false,
		enteredAt = room.elapsed,
	}
	room.boss = boss
	room.bossPhase = true
	room.bossDefeated = false
	room.pending = { {}, {}, {}, {} }
	if clearEnemies ~= nil then
		clearEnemies(room)
	end
	local line = if room.def.Lines ~= nil and room.def.Lines.BossIn ~= nil
		then room.def.Lines.BossIn
		else "The Conductor steps onto the Lamp Floor."
	roomSay(room, line)
	roomDirty(room)
	print(
		`[Boss] enter seats={seats} hp={boss.maxHp} damageMult={profile.damageMult} at={string.format(
			"%.1f",
			room.elapsed
		)} cue={BossData.Phases[1].musicCue}`
	)
end

function Boss.tick(room: Room, dt: number): ()
	if room.trialId ~= "trial-three" or room.phase ~= "Active" then
		return
	end
	local boss = room.boss
	if boss == nil then
		if room.elapsed >= TrialThreeRules.BOSS_AT then
			Boss.enter(room)
		end
		return
	end
	if boss.dead then
		return
	end
	tickBoss(room, boss, dt)
	roomDirty(room)
end

-- Baton hit from Combat.handleSwing. Counter is decided by Combat from the
-- server windup start; damage is the server's final swing/counter number.
function Boss.hit(room: Room, trial: Trial, damage: number, counter: boolean?): (number, boolean)
	local boss = room.boss
	if boss == nil or boss.dead or room.phase ~= "Active" then
		return 0, false
	end
	local before = boss.hp
	local after = damageBoss(room, boss, damage)
	local killed = boss.dead
	boss.lastHitAt = os.clock()
	print(
		`[Boss] hit player={trial.player.Name} phase={boss.phase} hpBefore={before} hpAfter={after} damage={damage} counter={tostring(
			counter == true
		)} killed={tostring(killed)}`
	)
	return after, killed
end

function Boss.canCounter(room: Room, now: number): boolean
	local boss = room.boss
	if boss == nil or boss.dead or boss.state ~= "Windup" then
		return false
	end
	local attack = BossData.Attacks[boss.attack]
	if attack == nil or attack.counterable ~= true then
		return false
	end
	return TrialLogic.inCounterWindow(now - boss.attackStartedAt)
end

function Boss.isActive(room: Room): boolean
	local boss = room.boss
	return boss ~= nil and boss.active == true and boss.dead ~= true
end

-- Last Train lane hit. Damage is 4x weapon base (6x in phase 3), clamped so it
-- can never finish a phase, and it staggers (longer in phase 3, where saving
-- the ultimate pays off).
function Boss.lastTrain(
	room: Room,
	_trial: Trial,
	weaponBase: number,
	originX: number,
	originZ: number,
	dirX: number,
	dirZ: number,
	length: number,
	halfWidth: number
): boolean
	local boss = room.boss
	if boss == nil or boss.dead or room.phase ~= "Active" then
		return false
	end
	if not GiftData.inLane(originX, originZ, dirX, dirZ, boss.pos.X, boss.pos.Z, length, halfWidth) then
		return false
	end
	local phase = boss.phase
	local damage = BossData.lastTrainDamage(weaponBase, phase)
	local hpBefore = boss.hp
	local hpAfter = BossData.lastTrainHp(hpBefore, boss.maxHp, phase, damage)
	local stagger = BossData.lastTrainStagger(phase)
	boss.hp = hpAfter
	applyHp(room, boss, hpAfter)
	-- Last Train cannot finish a phase, so hpAfter stays above 0 and above the
	-- next phase floor. It interrupts the telegraph and staggers the boss.
	boss.attack = ""
	boss.windupLeft = 0
	boss.windupTotal = 0
	boss.staggerLeft = math.max(boss.staggerLeft, stagger)
	boss.state = "Stagger"
	boss.stateClock = 0
	boss.lastStaggeredBy = "last_train"
	roomDirty(room)
	print(
		`[Gift] last_train boss=conductor phase={phase} hpBefore={hpBefore} hpAfter={hpAfter} damage={damage} stagger={stagger} phase3={tostring(
			phase >= 3
		)} cannotFinish=true`
	)
	return true
end

-- Studio dev helper only. Sets HP directly for phase checks and still goes
-- through normal phase entry / death rules.
function Boss.devSetHp(room: Room, hp: number): ()
	local boss = room.boss
	if boss == nil or boss.dead then
		return
	end
	if hp <= 0 then
		damageBoss(room, boss, boss.hp + 1)
		return
	end
	damageBoss(room, boss, math.max(0, boss.hp - hp))
end

function Boss.snapshot(room: Room, serverNow: number): any
	local boss = room.boss
	if boss == nil then
		return nil
	end
	local attack = if boss.state == "Windup" then BossData.Attacks[boss.attack] else nil
	local tellLeft = 0
	if boss.state == "Windup" and attack ~= nil then
		local scale = if boss.slowed and attack.ringSlow == true then BossData.callSpeed(true) else 1
		tellLeft = math.max(0, boss.windupLeft / math.max(0.05, scale))
	end
	return {
		active = boss.dead ~= true and room.phase == "Active",
		dead = boss.dead == true,
		hp = boss.hp,
		maxHp = boss.maxHp,
		phase = boss.phase,
		seats = boss.seatCount,
		state = boss.state,
		attack = if boss.state == "Windup" then boss.attack else boss.lastResolveAttack,
		attackId = boss.attackId,
		resolveId = boss.resolveId,
		x = boss.pos.X,
		y = boss.pos.Y,
		z = boss.pos.Z,
		faceX = boss.faceX,
		faceZ = boss.faceZ,
		tellLeft = tellLeft,
		tellTotal = if attack ~= nil then math.max(BossData.MinLead, attack.tell) else 0,
		tellEndsAt = if tellLeft > 0 then serverNow + tellLeft else 0,
		coatOff = boss.coatOff == true,
		slowed = boss.slowed == true,
		phaseId = boss.phaseId,
	}
end

function Boss.install(S: any)
	S.bossEnter = Boss.enter
	S.bossHit = Boss.hit
	S.bossLastTrain = Boss.lastTrain
	S.bossDevSetHp = Boss.devSetHp
end

function Boss.bind(S: any)
	for _, name in { "enter", "tick", "hit", "canCounter", "isActive", "lastTrain", "devSetHp", "snapshot" } do
		Hub.bossApi[name] = (Boss :: any)[name]
	end
	clearEnemies = S.clearEnemies
	clearRoom = S.clearRoom
	damageBearer = S.damageBearer
	flatDistance = S.flatDistance
	memberList = S.memberList
	roomDirty = S.roomDirty
	roomEvent = S.roomEvent
	roomSay = S.roomSay
	rootOf = S.rootOf
	seatCount = S.seatCount
	setFor = S.setFor
	setEvent = S.setEvent
end

return Boss
