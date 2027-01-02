--!strict
--[[
	Combat.luau (server/Trial)
	Moved from Services/TrialService.luau. Same functions, same order.
]]
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local BossData = require(Shared:WaitForChild("BossData"))
local GiftData = require(Shared:WaitForChild("GiftData"))
local Progress = require(Shared:WaitForChild("Progress"))
local TextData = require(Shared:WaitForChild("TextData"))
local TrialData = require(Shared:WaitForChild("TrialData"))
local TrialLogic = require(Shared:WaitForChild("TrialLogic"))
local TrialCold = require(Shared:WaitForChild("TrialCold"))
local DataService = require(script.Parent.Parent:WaitForChild("Services"):WaitForChild("DataService"))
local FlowService = require(script.Parent.Parent:WaitForChild("Services"):WaitForChild("FlowService"))
local TrialTrain = require(script.Parent.Parent:WaitForChild("TrialTrain"))

local Hub = require(script.Parent:WaitForChild("Hub"))
local Boss: any = Hub.bossApi
type Trial = Hub.Trial
type Room = Hub.Room

local rooms = Hub.rooms
local trials = Hub.trials
local clearEnemies: any = nil
local emitMotes: any = nil
local fill: any = nil
local moveBlocked: any = nil
local noteDodge: any = nil
local noteKnockback: any = nil
local flatDistance: any = nil
local memberCount: any = nil
local memberList: any = nil
local mirrorHealth: any = nil
local paintWick: any = nil
local releaseSet: any = nil
local removeEnemyAt: any = nil
local roomBounds: any = nil
local rootOf: any = nil
local saveRecord: any = nil
local say: any = nil
local send: any = nil
local setEvent: any = nil
local setFor: any = nil
local wickPostList: any = nil
local fireFlare: any = nil
local broadcastEnemies: any = nil
-- Round 136: forward declaration so handleDodge can call the Cut Line damage
-- helper before its definition later in this module.
local damageBearer: any = nil

-- ------------------------------------------------------------------ player state changes

-- A Bearer falls: own Fail card at once, seat leaves the shared room, the rest
-- of the party keeps fighting. The team bonus is lost for the room.
local function failMember(trial: Trial, line: string)
	if trial.phase ~= "Active" then
		return
	end
	local player = trial.player
	local room = trial.room
	trial.phase = "Fail"
	if trial.trialId == "trial-two" and room.twoRework then
		print(`[TrialTwo] fail elapsed={string.format("%.1f", room.elapsed)} line="{line}"`)
	end
	if room.members[player] == trial then
		room.members[player] = nil
	end
	room.allStanding = false
	mirrorHealth(player, 1)
	-- Write the fail beat at once in memory, then save in the background so a
	-- bad DataStore never holds up the failure card. A Patron Mark counts a carry.
	local record = DataService.get(player)
	if record then
		record.data.progress = Progress.recordFail(record.data.progress, os.time(), trial.trialId == "trial-two")
		record.data.hasSave = record.data.hasSave == true or Progress.isMeaningful(record.data.progress)
		DataService.touch(player)
		task.spawn(function()
			saveRecord(player)
		end)
	end
	trial.line = line
	setEvent(trial, TrialData.Events.Fail)
	send(player, trial, true)
	if memberCount(room) == 0 then
		clearEnemies(room)
		rooms[room.id] = nil
		releaseSet(room.id)
	end
	-- Round 96: a down ends the run cleanly. The Fail beat is sent, then this
	-- Bearer's trial closes and the flow returns to the menu (flow=Menu), so it
	-- never stays in Playing with a frozen clock. The save keeps lastResult=fail.
	trial.phase = "Idle"
	trial.closed = true
	trial.line = ""
	trial.dirty = true
	send(player, trial, true)
	trials[player] = nil
	FlowService.openMenu(player)
end

-- ------------------------------------------------------------------ round 48: dodge and hit response

local dodgeParams = RaycastParams.new()
dodgeParams.FilterType = Enum.RaycastFilterType.Exclude
dodgeParams.IgnoreWater = true

-- Clear flat distance for a straight dodge step or knockback push from the
-- root. One sphere sweep at hip height against the carriage walls and the
-- train set, clamped to the room bounds with a body margin. Room characters
-- are ignored so a teammate never blocks a dodge or a push.
local function clearRun(
	room: Room,
	root: BasePart,
	dirX: number,
	dirZ: number,
	maxDist: number,
	clearance: number,
	margin: number
): number
	local bounds = roomBounds(room)
	local origin = root.Position
	local roomLeft = TrialLogic.boundsRoom(origin.X, origin.Z, dirX, dirZ, bounds, margin)
	local limit = math.min(maxDist, roomLeft)
	if limit <= 0.01 then
		return 0
	end
	local filter: { Instance } = {}
	for _, member in memberList(room) do
		local character = member.player.Character
		if character ~= nil then
			table.insert(filter, character)
		end
	end
	dodgeParams.FilterDescendantsInstances = filter
	local lower = Vector3.new(origin.X, origin.Y - 1.0, origin.Z)
	local hit = workspace:Spherecast(lower, clearance, Vector3.new(dirX, 0, dirZ) * limit, dodgeParams)
	if hit ~= nil then
		return math.clamp(hit.Distance, 0, limit)
	end
	return limit
end

-- Place the root flat at x, z and kill horizontal drift so the server driven
-- path is the whole of the motion.
local function placeFlat(root: BasePart, x: number, z: number)
	local p = root.Position
	if math.abs(p.X - x) < 0.001 and math.abs(p.Z - z) < 0.001 then
		return
	end
	root.CFrame = CFrame.new(x, p.Y, z) * (root.CFrame - p)
	local velocity = root.AssemblyLinearVelocity
	if math.abs(velocity.X) > 0.01 or math.abs(velocity.Z) > 0.01 then
		root.AssemblyLinearVelocity = Vector3.new(0, velocity.Y, 0)
	end
end

-- One Heartbeat loop advances every active dodge step and knockback push.
local function advanceMoves()
	local now = os.clock()
	for _, trial in trials do
		local move = trial.move
		if move ~= nil then
			local root = rootOf(trial.player)
			if root == nil then
				trial.move = nil
			else
				local t = math.clamp((now - move.startedAt) / math.max(0.001, move.duration), 0, 1)
				placeFlat(root, move.fromX + (move.toX - move.fromX) * t, move.fromZ + (move.toZ - move.fromZ) * t)
				if t >= 1 then
					trial.move = nil
				end
			end
		end
	end
end
RunService.Heartbeat:Connect(advanceMoves)

-- Round 115 CMB-01: turn the Bearer toward the chosen swing target slowly
-- over the swing windup. The target direction is fixed at swing start, so a
-- swing never turns away to a new target, and no target means no turn.
local function advanceSwingTurns()
	local now = os.clock()
	for _, trial in trials do
		if trial.swingTurnActive then
			if trial.phase ~= "Active" then
				trial.swingTurnActive = false
			elseif not trial.paused then
				local root = rootOf(trial.player)
				if root == nil then
					trial.swingTurnActive = false
				else
					local duration = math.max(0.01, TrialLogic.swingConfig(trial.lastSwingIndex).Windup)
					local elapsed = now - trial.lastSwing
					if elapsed >= duration - 1e-4 then
						local p = root.Position
						root.CFrame = CFrame.lookAt(p, p + Vector3.new(trial.swingTurnToX, 0, trial.swingTurnToZ))
						trial.swingTurnActive = false
					elseif elapsed >= 0 then
						local fx, fz = TrialLogic.turnFacing(
							trial.swingTurnFromX,
							trial.swingTurnFromZ,
							trial.swingTurnToX,
							trial.swingTurnToZ,
							elapsed / duration
						)
						local p = root.Position
						root.CFrame = CFrame.lookAt(p, p + Vector3.new(fx, 0, fz))
					end
				end
			end
		end
	end
end
RunService.Heartbeat:Connect(advanceSwingTurns)

-- Dodge: the client sends only a flat direction (or nothing). The server owns
-- the cooldown, the step, the i-frames and the clear-space test.
local function handleDodge(player: Player, trial: Trial, value: unknown)
	if trial.phase ~= "Active" then
		return
	end
	local now = os.clock()
	if moveBlocked(trial, now) then
		return
	end
	-- Round 121 ST-01: the server's per-trial dodge cooldown (Recovery steps).
	-- Round 130: a winded row after three quick dodges waits the fatigue cooldown.
	local wait = TrialLogic.effectiveDodgeCooldown(trial.dodgeCooldown, trial.dodgeWindedUntil, now)
	if not TrialLogic.canDodge(trial.dodgeStart, now, wait) or trial.move ~= nil then
		return
	end
	local root = rootOf(player)
	if root == nil then
		return
	end
	-- Round 115 CMB-01: dodge cannot cancel the active hit frames (windup and
	-- strike). It can start in recovery, where the swing's damage stays earned.
	if trial.lastSwing > 0 and TrialLogic.swingBlocksDodge(trial.lastSwingIndex, now - trial.lastSwing) then
		return
	end
	local inX, inZ = 0, 0
	if typeof(value) == "table" then
		local rawX = (value :: any).x
		local rawZ = (value :: any).z
		if typeof(rawX) == "number" and typeof(rawZ) == "number" and rawX == rawX and rawZ == rawZ then
			inX = math.clamp(rawX, -1, 1)
			inZ = math.clamp(rawZ, -1, 1)
		end
	end
	local look = root.CFrame.LookVector
	local dirX, dirZ = TrialLogic.dodgeDirection(inX, inZ, look.X, look.Z)
	if dirX == nil or dirZ == nil then
		return
	end
	local free = clearRun(
		trial.room,
		root,
		dirX,
		dirZ,
		TrialData.Dodge.Distance,
		TrialData.Dodge.Clearance,
		TrialData.Dodge.EdgeMargin
	)
	local travel = TrialLogic.dodgeTravel(free)
	if travel <= 0 then
		-- Tight space: fail cleanly. No cooldown spent, no i-frames, no step.
		return
	end
	-- Round 130: count this dodge in the row and start or refresh the winded
	-- state. Tell the player the first time a row makes them winded.
	local wasWinded = TrialLogic.dodgeWinded(trial.dodgeWindedUntil, now)
	local lastDodge = trial.dodgeStart
	trial.dodgeChain, trial.dodgeWindedUntil =
		TrialLogic.afterDodge(trial.dodgeChain, trial.dodgeWindedUntil, lastDodge, now)
	if not wasWinded and TrialLogic.dodgeWinded(trial.dodgeWindedUntil, now) then
		say(trial, trial.def.Lines.Winded)
	end
	trial.dodgeStart = now
	trial.dodgeX = dirX
	trial.dodgeZ = dirZ
	-- Round 115: a dodge during recovery cancels the rest of the swing pose,
	-- clears any buffered press and keeps its own cooldown and i-frames.
	trial.swingTurnActive = false
	trial.swingBuffered = false
	trial.swingBufferedAt = -10
	noteDodge(trial, now)
	local pos = root.Position
	-- Round 136: The Cut Line. In phase 2 and 3 each dodge leaves a cold blue
	-- line mark for Window seconds. A second dodge while the mark is live is
	-- cut for the server-owned line damage. The cut is not cancelled by the
	-- dodge i-frames: it is the marked floor, not the baton strike.
	local boss = trial.room.boss
	if
		trial.trialId == "trial-three"
		and boss ~= nil
		and boss.active == true
		and boss.dead ~= true
		and BossData.lineCutActive(boss.phase)
		and trial.room.phase == "Active"
	then
		if now < trial.lineMarkUntil then
			local cutDamage = BossData.lineCutDamage(boss.seatCount or boss.seats or 1)
			local hpBefore = trial.health
			trial.lineCutUntil = now + BossData.LineCut.CutFlashSeconds
			trial.dirty = true
			print(`[Boss] line_cut player={player.Name} phase={boss.phase} damage={cutDamage} hpBefore={hpBefore}`)
			damageBearer(trial, cutDamage, BossData.Id, nil)
			if trial.phase ~= "Active" then
				return
			end
		end
		local len = math.sqrt(dirX * dirX + dirZ * dirZ)
		local mx, mz = dirX, dirZ
		if len > 0.001 then
			mx, mz = dirX / len, dirZ / len
		end
		local halfLen = BossData.LineCut.MarkLength * 0.5
		trial.lineMarkUntil = now + BossData.LineCut.Window
		trial.lineMarkX = pos.X + mx * halfLen
		trial.lineMarkY = pos.Y - 3.0
		trial.lineMarkZ = pos.Z + mz * halfLen
		trial.lineMarkDirX = mx
		trial.lineMarkDirZ = mz
		trial.dirty = true
	end
	-- Round 123 GFT-01 part 2: Dust Step. A real dodge (not a failed step)
	-- leaves a server-owned dust zone at the start point: 20% slow for 1 s.
	local dodgePassive = GiftData.passiveFor(trial.patronPick)
	if dodgePassive ~= nil and dodgePassive.id == "dust_step" then
		local effect: any = dodgePassive.effect
		local dustUntil = now + effect.slowDuration
		local dustRadius = GiftData.DustStep.Radius
		table.insert(trial.room.giftDust, {
			x = pos.X,
			z = pos.Z,
			radius = dustRadius,
			slow = effect.slow,
			untilAt = dustUntil,
		})
		trial.giftDustId += 1
		trial.giftDustX = pos.X
		trial.giftDustY = pos.Y - 3.0
		trial.giftDustZ = pos.Z
		trial.giftDustRadius = dustRadius
		trial.giftDustSlow = effect.slow
		trial.giftDustUntil = dustUntil
		trial.dirty = true
		print(
			`[Gift] dust_step player={player.Name} dustId={trial.giftDustId} x={string.format("%.2f", pos.X)} z={string.format(
				"%.2f",
				pos.Z
			)} radius={dustRadius} slow={effect.slow} duration={effect.slowDuration}`
		)
	end
	trial.move = {
		kind = "Dodge",
		startedAt = now,
		duration = TrialData.Dodge.Duration,
		fromX = pos.X,
		fromZ = pos.Z,
		toX = pos.X + dirX * travel,
		toZ = pos.Z + dirZ * travel,
	}
	setEvent(trial, TrialData.Events.Dodge)
	send(player, trial, true)
end

damageBearer = function(trial: Trial, amount: number, kind: string?, enemyPos: Vector3?)
	if trial.phase ~= "Active" then
		return
	end
	local now = os.clock()
	-- Round 123 GFT-01 part 2: Compound Interest resets on any landed hit.
	-- A Red Entry mark stays through Bearer hits until its 3 repeats are spent
	-- or the marked enemy dies.
	if trial.compoundSeconds > 0 or trial.compoundBonus > 0 then
		local beforeBonus = trial.compoundBonus
		trial.compoundSeconds = 0
		trial.compoundStacks = 0
		trial.compoundBonus = 0
		trial.dirty = true
		print(`[Gift] compound_interest reset player={trial.player.Name} bonusBefore={beforeBonus} reason=hit`)
	end
	trial.health = TrialLogic.applyDamage(trial.health, amount)
	mirrorHealth(trial.player, trial.health)
	if TrialLogic.isFallen(trial.health) then
		if trial.trialId == "trial-two" and trial.room.twoRework then
			print(
				`[TrialTwo] enemy kill elapsed={string.format("%.1f", trial.room.elapsed)} kind={tostring(kind)} amount={amount} hp={trial.health}`
			)
		end
		failMember(trial, trial.def.Lines.Fail)
		return
	end
	-- Round 48: short recovery after a landed hit. Any hit that arrives inside
	-- it is absorbed, so a pack of enemies cannot chain hits frame after frame.
	trial.hurtUntil = now + TrialData.Knockback.HurtRecovery
	local root = rootOf(trial.player)
	local px, pz = 0, 0
	if root ~= nil then
		local p = root.Position
		px, pz = p.X, p.Z
	end
	-- Push flat away from the attacker; the bearing points back at the attacker.
	local bx, bz = 0, 0
	if enemyPos ~= nil then
		local dx = px - enemyPos.X
		local dz = pz - enemyPos.Z
		local len = math.sqrt(dx * dx + dz * dz)
		if len > 0.01 then
			bx, bz = dx / len, dz / len
		end
	end
	if bx == 0 and bz == 0 and root ~= nil then
		local look = root.CFrame.LookVector
		local flat = math.sqrt(look.X * look.X + look.Z * look.Z)
		if flat > 0.01 then
			bx, bz = look.X / flat, look.Z / flat
		else
			bx, bz = 0, 1
		end
	end
	trial.hurtX = -bx
	trial.hurtZ = -bz
	-- Shared knockback budget inside a short window (cap 4 studs).
	trial.knockUsed, trial.knockWindow =
		TrialLogic.knockbackDecay(trial.knockUsed, trial.knockWindow, now - trial.knockAt)
	trial.knockAt = now
	local wanted = TrialLogic.knockbackDistance(if kind then kind else "Silt")
	local push, used, windowLeft = TrialLogic.knockbackPush(trial.knockUsed, trial.knockWindow, wanted)
	trial.knockUsed = used
	trial.knockWindow = windowLeft
	if push > 0.01 and root ~= nil then
		local free =
			clearRun(trial.room, root, bx, bz, push, TrialData.Knockback.Clearance, TrialData.Knockback.EdgeMargin)
		local travel = TrialLogic.knockbackTravel(push, free)
		if travel > 0.01 then
			local p = root.Position
			noteKnockback(trial, now)
			trial.move = {
				kind = "Knock",
				startedAt = now,
				duration = TrialData.Knockback.Duration,
				fromX = p.X,
				fromZ = p.Z,
				toX = p.X + bx * travel,
				toZ = p.Z + bz * travel,
			}
		end
	end
	setEvent(trial, TrialData.Events.Hurt)
	trial.dirty = true
end

-- ------------------------------------------------------------------ client actions

local function weaponBaseFor(trial: Trial): number
	local record = DataService.get(trial.player)
	local progress = if record then Progress.sanitize(record.data.progress) else Progress.empty()
	return TrialLogic.weaponDamage(progress.kiosk.ironBaton, trial.hasHook)
end

-- Round 53: the Warden core cut. Called from handleSwing when a warden enemy
-- dies. Once per run, each standing Bearer gains CoreFlares (1) flare through
-- the same flare count the kiosk Brass Flare uses; the room hears the core cut
-- toast, and the killer keeps its own Kill beat. No Marks, no clear change, no
-- drop in the world.
local function coreCut(room: Room, killer: Trial)
	if room.coreCutDone then
		return
	end
	room.coreCutDone = true
	local add = room.def.Warden.CoreFlares
	for _, member in memberList(room) do
		if member.phase == "Active" then
			member.flares += add
			say(member, room.def.Hidden.CoreCut)
			if member ~= killer then
				setEvent(member, TrialData.Events.CoreCut)
			end
			member.dirty = true
		end
	end
end

-- Round 123 GFT-01 part 2: Last Train. The lane was fixed at cast time from
-- the server root and facing. After the 0.6 s baton raise it hits every enemy
-- in that wide strip for 4x weapon base and staggers. A boss phase is never
-- finished by it: lethal damage clamps to 1 health while room.bossPhase is on.
local function resolveLastTrain(trial: Trial, now: number): ()
	local room = trial.room
	if room == nil or room.phase ~= "Active" then
		return
	end
	local base = weaponBaseFor(trial)
	local effect: any = GiftData.Gifts.lamplighter.ultimate.effect
	local damage = GiftData.laneDamage(base, effect.damageMultiplier)
	local hits = 0
	local kills = 0
	local staggered = 0
	local originX, originZ = trial.giftLaneX, trial.giftLaneZ
	local lookY = trial.giftLaneY + 3.0
	-- Round 126 BOS-01: Last Train also runs down the Conductor's lane. He
	-- takes 4x weapon base (6x in phase 3), is staggered (longer in phase 3)
	-- and cannot be finished or pushed through a phase by it.
	if Boss.isActive(room) then
		local boss = room.boss
		if
			math.abs(boss.pos.Y - lookY) <= GiftData.LastTrain.MaxHeight
			and GiftData.inLane(
				originX,
				originZ,
				trial.giftLaneDirX,
				trial.giftLaneDirZ,
				boss.pos.X,
				boss.pos.Z,
				trial.giftLaneLength,
				trial.giftLaneHalfWidth
			)
		then
			if
				Boss.lastTrain(
					room,
					trial,
					base,
					originX,
					originZ,
					trial.giftLaneDirX,
					trial.giftLaneDirZ,
					trial.giftLaneLength,
					trial.giftLaneHalfWidth
				)
			then
				hits += 1
				staggered += 1
			end
		end
	end
	for i = #room.enemies, 1, -1 do
		local enemy = room.enemies[i]
		if
			enemy ~= nil
			and math.abs(enemy.pos.Y - lookY) <= GiftData.LastTrain.MaxHeight
			and GiftData.inLane(
				originX,
				originZ,
				trial.giftLaneDirX,
				trial.giftLaneDirZ,
				enemy.pos.X,
				enemy.pos.Z,
				trial.giftLaneLength,
				trial.giftLaneHalfWidth
			)
		then
			hits += 1
			local hpBefore = enemy.hp
			local hpAfter = TrialLogic.applyDamage(enemy.hp, damage)
			if room.bossPhase == true and effect.cannotFinishBossPhase == true and TrialLogic.isFallen(hpAfter) then
				hpAfter = 1
			end
			if TrialLogic.isFallen(hpAfter) then
				enemy.hp = 0
				local warden = enemy.warden == true
				local enemyId = enemy.id
				local enemyKind = enemy.kind
				removeEnemyAt(room, i, true)
				kills += 1
				if warden then
					coreCut(room, trial)
				end
				if trial.giftMarkId == enemyId then
					trial.giftMarkId = -1
					trial.giftMarkHits = 0
				end
				print(
					`[Gift] last_train hit enemy={enemyId} kind={enemyKind} hpBefore={hpBefore} hpAfter=0 killed=true`
				)
			else
				enemy.hp = hpAfter
				local didStagger = false
				if effect.staggersLane == true and room.bossPhase ~= true and enemy.stunLeft <= 0 then
					enemy.poise = 0
					enemy.staggerLeft =
						math.max(enemy.staggerLeft, math.max(GiftData.LastTrain.StaggerMin, enemy.poiseRecovery))
					enemy.windupLeft = 0
					enemy.attackStartedAt = -10
					enemy.state = "Stagger"
					enemy.stateClock = 0
					didStagger = true
					staggered += 1
					room.enemyDirty = true
				elseif room.bossPhase == true then
					enemy.poise = enemy.poiseMax
				end
				print(
					`[Gift] last_train hit enemy={enemy.id} kind={enemy.kind} hpBefore={hpBefore} hpAfter={hpAfter} killed=false staggered={tostring(
						didStagger
					)}`
				)
			end
		end
	end
	trial.ultPendingAt = 0
	trial.dirty = true
	if broadcastEnemies ~= nil then
		broadcastEnemies(room, true)
	end
	print(
		`[Gift] last_train resolve player={trial.player.Name} laneId={trial.giftLaneId} hits={hits} kills={kills} staggered={staggered} damage={damage} laneX={string.format(
			"%.2f",
			originX
		)} laneZ={string.format("%.2f", originZ)} dirX={string.format("%.2f", trial.giftLaneDirX)} dirZ={string.format(
			"%.2f",
			trial.giftLaneDirZ
		)} at={string.format("%.2f", now)}`
	)
end

local function advanceUltimates()
	local now = os.clock()
	for _, trial in trials do
		if trial.phase == "Active" and not trial.paused and trial.ultPendingAt > 0 and now >= trial.ultPendingAt then
			resolveLastTrain(trial, now)
		end
	end
end
RunService.Heartbeat:Connect(advanceUltimates)

-- Round 122 GFT-01: Charge only goes up from landed baton events; the cap
-- (100) and every gain (6 / 10 / 25) live in GiftData. No drain over time.
local function addCharge(trial: Trial, reason: string): ()
	local before = trial.charge
	trial.charge = GiftData.addCharge(trial.charge, reason)
	if trial.charge ~= before then
		trial.dirty = true
	end
end

local function handleSwing(player: Player, trial: Trial, fromBuffer: boolean?)
	if trial.phase ~= "Active" then
		return
	end
	local now = os.clock()
	if moveBlocked(trial, now) then
		return
	end
	-- Round 48: no swing while a dodge step, its recovery or a knockback runs.
	if trial.move ~= nil or TrialLogic.dodgeBusy(trial.dodgeStart, now) then
		return
	end
	-- Round 115 CMB-01: while a swing is still cooling down, keep one press
	-- during recovery or the last 0.15 s. Later presses do not queue or refresh it.
	local lastIndex = trial.lastSwingIndex
	local lastCfg = if lastIndex >= 1 and lastIndex <= #TrialData.Baton.Swings
		then TrialData.Baton.Swings[lastIndex]
		else nil
	local since = now - trial.lastSwing
	if trial.lastSwing > 0 and lastCfg ~= nil and since >= 0 and since < lastCfg.Cooldown - 1e-4 then
		if not fromBuffer and TrialLogic.canBufferSwing(lastIndex, since) and not trial.swingBuffered then
			trial.swingBuffered = true
			trial.swingBufferedAt = now
		end
		return
	end
	if not TrialLogic.canSwing(trial.lastSwing, now) then
		return
	end
	local root = rootOf(player)
	if root == nil then
		return
	end
	-- Round 47: the server owns the chain index. The client sends only "Swing";
	-- the index follows from the server's own last swing time and index, so the
	-- damage and reach per swing are never client-trusted.
	local allowed, swingIndex = TrialLogic.swingStep(trial.lastSwing, trial.lastSwingIndex, now)
	if not allowed then
		return
	end
	trial.swingBuffered = false
	trial.swingBufferedAt = -10
	local room = trial.room
	trial.lastSwing = now
	trial.lastSwingIndex = swingIndex
	trial.swing = swingIndex
	trial.swingTurnActive = false
	local origin = root.Position
	local look = root.CFrame.LookVector
	local flatLen = math.sqrt(look.X * look.X + look.Z * look.Z)
	local lookX, lookZ = 0, 0
	if flatLen > 0.001 then
		lookX, lookZ = look.X / flatLen, look.Z / flatLen
	end
	-- Round 115: nearest enemy in the facing arc (140 degrees, swing 3 180)
	-- and in swing reach. No target in the arc keeps the current facing.
	local bestIndex = 0
	local bestDist = math.huge
	for i, enemy in room.enemies do
		local dist = flatDistance(enemy.pos, origin)
		local dx = enemy.pos.X - origin.X
		local dz = enemy.pos.Z - origin.Z
		if
			TrialLogic.inSwingReach(dist, swingIndex)
			and TrialLogic.inFacingArc(lookX, lookZ, dx, dz, swingIndex)
			and math.abs(enemy.pos.Y - origin.Y) < 6
			and dist < bestDist
		then
			bestDist = dist
			bestIndex = i
		end
	end
	-- Round 126 BOS-01: the Conductor is a valid baton target too. He is not
	-- in room.enemies; the server uses his own state, HP and phase rules.
	local bossTarget = false
	if Boss.isActive(room) then
		local boss = room.boss
		local dist = flatDistance(boss.pos, origin)
		local dx = boss.pos.X - origin.X
		local dz = boss.pos.Z - origin.Z
		if
			TrialLogic.inSwingReach(dist, swingIndex)
			and TrialLogic.inFacingArc(lookX, lookZ, dx, dz, swingIndex)
			and math.abs(boss.pos.Y - origin.Y) < 6
			and dist < bestDist
		then
			bestDist = dist
			bestIndex = 0
			bossTarget = true
		end
	end
	if bestIndex == 0 then
		if not bossTarget then
			trial.swingTurnActive = false
			trial.hitId = 0
			trial.counterHit = false
			trial.poiseBreak = false
			setEvent(trial, TrialData.Events.Swing)
			return
		end
	end
	local record = DataService.get(player)
	local progress = if record then Progress.sanitize(record.data.progress) else Progress.empty()
	if bossTarget then
		local boss = room.boss
		local counter = Boss.canCounter(room, now)
		local toX, toZ = boss.pos.X - origin.X, boss.pos.Z - origin.Z
		local toLen = math.sqrt(toX * toX + toZ * toZ)
		local faceX, faceZ = toX, toZ
		if toLen > 0.001 then
			faceX, faceZ = toX / toLen, toZ / toLen
		else
			faceX, faceZ = lookX, lookZ
		end
		if flatLen > 0.001 and math.abs(faceX - lookX) + math.abs(faceZ - lookZ) > 0.001 then
			trial.swingTurnActive = true
			trial.swingTurnFromX = lookX
			trial.swingTurnFromZ = lookZ
			trial.swingTurnToX = faceX
			trial.swingTurnToZ = faceZ
		end
		local base = TrialLogic.weaponDamage(progress.kiosk.ironBaton, trial.hasHook)
		local damage = if counter
			then TrialLogic.counterDamage(base, swingIndex)
			else TrialLogic.swingDamage(base, swingIndex)
		local swingPassive = GiftData.passiveFor(trial.patronPick)
		if swingPassive ~= nil and swingPassive.id == "compound_interest" and trial.compoundBonus > 0 then
			damage = GiftData.compoundDamage(damage, trial.compoundBonus)
		end
		local hitPos = Vector3.new(boss.pos.X, 0.8, boss.pos.Z)
		trial.hitId = 1
		trial.hitX = hitPos.X
		trial.hitY = hitPos.Y
		trial.hitZ = hitPos.Z
		trial.counterHit = counter
		trial.poiseBreak = false
		local _, killed = Boss.hit(room, trial, damage, counter)
		addCharge(trial, if counter then "counter" else "hit")
		emitMotes(setFor(room), hitPos, TrialData.Feedback.HitMotes)
		if not killed then
			setEvent(trial, if counter then TrialData.Events.Counter else TrialData.Events.Hit)
		end
		trial.dirty = true
		return
	end
	local enemy = room.enemies[bestIndex]
	-- Round 116 CMB-02: the server measures the counter against the target's
	-- own attack start time. Only a target still in Windup can be countered.
	local counter = enemy.state == "Windup" and TrialLogic.inCounterWindow(now - enemy.attackStartedAt)
	-- Fix the facing target at swing start; turn smoothly over the windup and
	-- never switch to another target or turn past this one.
	local toX, toZ = enemy.pos.X - origin.X, enemy.pos.Z - origin.Z
	local toLen = math.sqrt(toX * toX + toZ * toZ)
	local faceX, faceZ = toX, toZ
	if toLen > 0.001 then
		faceX, faceZ = toX / toLen, toZ / toLen
	else
		faceX, faceZ = lookX, lookZ
	end
	if flatLen > 0.001 and math.abs(faceX - lookX) + math.abs(faceZ - lookZ) > 0.001 then
		trial.swingTurnActive = true
		trial.swingTurnFromX = lookX
		trial.swingTurnFromZ = lookZ
		trial.swingTurnToX = faceX
		trial.swingTurnToZ = faceZ
	end
	local base = TrialLogic.weaponDamage(progress.kiosk.ironBaton, trial.hasHook)
	local damage = if counter
		then TrialLogic.counterDamage(base, swingIndex)
		else TrialLogic.swingDamage(base, swingIndex)
	-- Round 123 GFT-01 part 2: Compound Interest adds its server-owned bonus
	-- to a landed Tallyman baton hit before Red Entry repeats a share of it.
	local swingPassive = GiftData.passiveFor(trial.patronPick)
	if swingPassive ~= nil and swingPassive.id == "compound_interest" and trial.compoundBonus > 0 then
		damage = GiftData.compoundDamage(damage, trial.compoundBonus)
	end
	local markId = trial.giftMarkId
	local markHits = trial.giftMarkHits
	local hitPos = Vector3.new(enemy.pos.X, 0.8, enemy.pos.Z)
	trial.hitId = enemy.id
	trial.hitX = hitPos.X
	trial.hitY = hitPos.Y
	trial.hitZ = hitPos.Z
	trial.counterHit = counter
	trial.poiseBreak = false
	enemy.hurtLeft = if enemy.kind == "Loam"
		then TrialData.LoamLook.HurtTime
		elseif enemy.kind == "Moth" then TrialData.MothLook.HurtTime
		else TrialData.SiltLook.HurtTime
	local hpAfter = TrialLogic.applyDamage(enemy.hp, damage)
	if TrialLogic.isFallen(hpAfter) then
		enemy.hp = 0
		local warden = enemy.warden == true
		local killedId = enemy.id
		removeEnemyAt(room, bestIndex, true)
		if trial.giftMarkId == killedId then
			trial.giftMarkId = -1
			trial.giftMarkHits = 0
			print(`[Gift] red_entry mark_dropped player={player.Name} target={killedId} reason=kill`)
		end
		-- Round 122 GFT-01: a kill adds 10 Charge (cap 100).
		addCharge(trial, "kill")
		setEvent(trial, TrialData.Events.Kill)
		-- Round 53: cutting the Warden's core pays the room, once per run.
		if warden then
			coreCut(room, trial)
		end
	else
		enemy.hp = hpAfter
		-- Round 116 CMB-02: drain poise by the weapon's poise damage. A break
		-- cancels the current attack (Windup) and starts a short Stagger; the
		-- flare stun and a future boss phase take priority, so timers never add.
		local poiseAfter, broke, action = TrialLogic.applyPoiseHit(
			enemy.poise,
			enemy.poiseMax,
			TrialLogic.weaponPoiseDamage(),
			enemy.stunLeft,
			enemy.staggerLeft,
			room.bossPhase == true
		)
		enemy.poise = poiseAfter
		local poiseBroken = false
		if action == "stagger" then
			enemy.poise = 0
			enemy.staggerLeft = enemy.poiseRecovery
			enemy.windupLeft = 0
			enemy.attackStartedAt = -10
			enemy.state = "Stagger"
			enemy.stateClock = 0
			room.enemyDirty = true
			poiseBroken = true
		elseif action == "flare" then
			-- The flare stun already controls the enemy; no second stagger.
			enemy.poise = enemy.poiseMax
		elseif broke then
			-- Suppressed by a boss phase, or already staggered: no extra timer.
			enemy.poise = if action == "already" then 0 else enemy.poiseMax
		end
		-- Round 122 GFT-01: counter hit adds 25 Charge, a plain landed hit 6.
		addCharge(trial, if counter then "counter" else "hit")
		trial.poiseBreak = poiseBroken
		emitMotes(setFor(room), hitPos, TrialData.Feedback.HitMotes)
		if poiseBroken and broadcastEnemies ~= nil then
			broadcastEnemies(room, true)
		end
		local hitEvent = if counter
			then TrialData.Events.Counter
			elseif poiseBroken then TrialData.Events.PoiseBreak
			else TrialData.Events.Hit
		setEvent(trial, hitEvent)
	end
	-- Round 123 GFT-01 part 2: Red Entry repeats half of this landed hit onto
	-- the marked enemy for the next 3 hits. The mark drops if it is gone.
	if markId >= 0 and markHits > 0 then
		local repeatIndex = 0
		for i, candidate in room.enemies do
			if candidate.id == markId then
				repeatIndex = i
				break
			end
		end
		if repeatIndex > 0 and trial.giftMarkId == markId then
			local marked = room.enemies[repeatIndex]
			local effect: any = GiftData.Gifts.tallyman.active.effect
			local repeatDamage = GiftData.redEntryRepeat(damage, effect.repeatRatio)
			local repeatAfter = TrialLogic.applyDamage(marked.hp, repeatDamage)
			local repeatX, repeatY, repeatZ = marked.pos.X, marked.pos.Y + 0.7, marked.pos.Z
			trial.giftRepeatId += 1
			trial.giftRepeatX = repeatX
			trial.giftRepeatY = repeatY
			trial.giftRepeatZ = repeatZ
			trial.giftRepeatDamage = repeatDamage
			trial.giftMarkHits = math.max(0, markHits - 1)
			local repeatKill = TrialLogic.isFallen(repeatAfter)
			local repeatWarden = false
			if repeatKill then
				marked.hp = 0
				repeatWarden = marked.warden == true
				removeEnemyAt(room, repeatIndex, true)
				trial.giftMarkId = -1
				trial.giftMarkHits = 0
				if repeatWarden then
					coreCut(room, trial)
				end
			else
				marked.hp = repeatAfter
				if trial.giftMarkHits <= 0 then
					trial.giftMarkId = -1
				end
			end
			trial.dirty = true
			if broadcastEnemies ~= nil and repeatKill then
				broadcastEnemies(room, true)
			end
			print(
				`[Gift] red_entry repeat player={player.Name} target={markId} repeatId={trial.giftRepeatId} damage={repeatDamage} hitsLeft={trial.giftMarkHits} killed={tostring(
					repeatKill
				)} hpAfter={if repeatKill then 0 else repeatAfter}`
			)
		elseif trial.giftMarkId == markId then
			trial.giftMarkId = -1
			trial.giftMarkHits = 0
		end
	end
end

-- Round 115 CMB-01: fire one buffered swing when its current swing opens.
-- It drops 0.15 s after that opening frame if it still cannot start.
local function advanceSwings()
	local now = os.clock()
	for _, trial in trials do
		if trial.swingBuffered then
			if trial.phase ~= "Active" then
				trial.swingBuffered = false
				trial.swingBufferedAt = -10
			elseif not trial.paused then
				local lastIndex = trial.lastSwingIndex
				if TrialLogic.bufferExpired(trial.lastSwing, lastIndex, now) then
					trial.swingBuffered = false
					trial.swingBufferedAt = -10
				elseif TrialLogic.bufferReady(trial.lastSwing, lastIndex, now) then
					handleSwing(trial.player, trial, true)
				end
			end
		end
	end
end
RunService.Heartbeat:Connect(advanceSwings)

-- Round 52: shared flare burst. A manual flare (handleFlare) and the Even
-- Span rule both come through here. It burns at origin: radius and stun come
-- from the trial's Flare table, and it moves the existing FlareZone, FlareCore,
-- FlareLight and FlareSmoke. No new part or light. Returns the enemies stunned.
fireFlare = function(trial: Trial, origin: Vector3): number
	local room = trial.room
	local def = trial.def
	trial.flares -= 1
	local set = setFor(room)
	trial.flareId += 1
	trial.fxX = origin.X
	trial.fxY = origin.Y
	trial.fxZ = origin.Z
	-- Place the floor circle and gold burst, kick the shared light and release the smoke.
	set.flareZone.CFrame = CFrame.new(origin.X, 0.055, origin.Z) * CFrame.Angles(0, 0, math.rad(90))
	set.flareZone.Transparency = 0.82
	set.flareCore.CFrame = CFrame.new(origin.X, origin.Y + 1.3, origin.Z)
	set.flareCore.Size = Vector3.new(1.2, 1.2, 1.2)
	set.flareCore.Transparency = 0
	set.flareLight.Brightness = def.Flare.LightKick
	-- Round 55: heavier blast plume from the same one smoke emitter.
	set.flareSmoke:Emit(TrialData.Fx.Flare.SmokePuffs)
	local stunned = 0
	for _, enemy in room.enemies do
		if TrialLogic.inFlareRadius(flatDistance(enemy.pos, origin)) then
			enemy.stunLeft = math.max(enemy.stunLeft, def.Flare.StunSeconds)
			-- Round 116: flare stun and poise stagger never run together. The
			-- flare takes over, ends any poise stagger and refills that pool.
			if enemy.staggerLeft > 0 or enemy.state == "Stagger" then
				enemy.poise = enemy.poiseMax
			end
			enemy.staggerLeft = 0
			if enemy.state ~= "Walk" then
				enemy.state = "Walk"
				enemy.stateClock = 0
				room.enemyDirty = true
			end
			enemy.windupLeft = 0
			enemy.attackStartedAt = -10
			stunned += 1
		end
	end
	if stunned > 0 then
		-- Round 113 NET-01: a state change goes out at once, not on the next tick.
		if broadcastEnemies ~= nil then
			broadcastEnemies(room, true)
		end
		setEvent(trial, TrialData.Events.Flare)
		say(trial, def.Lines.Stun)
	else
		setEvent(trial, TrialData.Events.Stun)
		trial.dirty = true
	end
	return stunned
end

local function handleFlare(player: Player, trial: Trial)
	if trial.phase ~= "Active" then
		return
	end
	if trial.trialId == "trial-three" then
		-- Round 104: FLARE in a Wick Ring lights the nearest unlit post there.
		-- Outside every ring, or with no flares left, it does nothing and spends
		-- nothing. No new key and no new button.
		if trial.flares <= 0 then
			return
		end
		local root = rootOf(player)
		if root == nil then
			return
		end
		local room = trial.room
		local set = setFor(room)
		local posts = wickPostList(room, set)
		local index = TrialCold.nearestUnlitRing(root.Position.X, root.Position.Z, posts)
		if index == nil then
			return
		end
		trial.flares -= 1
		room.wickLit[index] = true
		local post = set.wickPosts[index]
		if post then
			paintWick(post, true)
		end
		say(trial, "The wick takes the flame.")
		trial.dirty = true
		return
	end
	if trial.flares <= 0 then
		setEvent(trial, TrialData.Events.Error)
		say(trial, trial.def.Lines.NoFlares)
		return
	end
	local root = rootOf(player)
	if root == nil then
		return
	end
	fireFlare(trial, root.Position)
end

local function handleBandage(player: Player, trial: Trial)
	if trial.phase ~= "Active" then
		return
	end
	local now = os.clock()
	local def = trial.def
	-- Round 123 GFT-01 part 2: Warm Return. While holding Lamplighter, if a
	-- living ally in the room is hurt, the bandage goes to the most wounded
	-- ally instead of Dwij and wraps 40% faster. No ally means normal self use.
	local ally: Trial? = nil
	local warmPassive = GiftData.passiveFor(trial.patronPick)
	if warmPassive ~= nil and warmPassive.id == "warm_return" then
		local bestRatio = if trial.health < trial.maxHealth
			then trial.health / math.max(1, trial.maxHealth)
			else math.huge
		for _, member in memberList(trial.room) do
			if
				member ~= trial
				and member.phase == "Active"
				and member.health > 0
				and member.health < member.maxHealth
			then
				local ratio = member.health / math.max(1, member.maxHealth)
				if ratio < bestRatio then
					bestRatio = ratio
					ally = member
				end
			end
		end
	end
	local healingAlly = ally ~= nil
	local healTarget: Trial = if ally ~= nil then ally :: Trial else trial
	-- Self case keeps trial.health >= trial.maxHealth; ally case checks the ally.
	local targetFull = healTarget.health >= healTarget.maxHealth or healTarget.health <= 0
	-- Round 45: one bandage at most per lockout, so buy-use-buy cannot chain
	-- heals faster than a hand could wrap one. Round 121 ST-01: the server's
	-- per-trial bandage time. Base lockout is now - trial.lastBandage < trial.bandageTime;
	-- Warm Return shortens it only when bandaging an ally.
	local wait = GiftData.bandageWait(trial.bandageTime, trial.patronPick, healingAlly)
	if now - trial.lastBandage < wait then
		return
	end
	trial.lastBandage = now
	local function applyHeal(): (number, number)
		if healingAlly then
			return TrialLogic.bandageHeal(healTarget.health, healTarget.maxHealth, def.Bandage.Heal)
		end
		return TrialLogic.bandageHeal(trial.health, trial.maxHealth, def.Bandage.Heal)
	end
	local function announce(who: Trial, healed: number): ()
		if not healingAlly then
			say(trial, fill(def.Service.BandageUsed, { healed = healed }))
			return
		end
		trial.giftPassive = "warm_return"
		say(trial, string.gsub(TextData.Gift.WarmReturnLine, "{healed}", tostring(healed)))
		print(
			`[Gift] warm_return player={player.Name} ally={who.player.Name} base={string.format(
				"%.2f",
				trial.bandageTime
			)} wait={string.format("%.2f", wait)} healed={healed} allyHealth={who.health}/{who.maxHealth}`
		)
	end
	-- The bandage found under the seats is run-only and is spent first.
	if trial.bonusBandages > 0 then
		if targetFull then
			setEvent(trial, TrialData.Events.Error)
			say(trial, def.Lines.FullHealth)
			return
		end
		local nextHealth, healed = applyHeal()
		trial.bonusBandages -= 1
		healTarget.health = nextHealth
		mirrorHealth(healTarget.player, healTarget.health)
		trial.giftPassive = if healingAlly then "warm_return" else ""
		trial.dirty = true
		setEvent(trial, TrialData.Events.Bandage)
		announce(healTarget, healed)
		return
	end
	local record = DataService.get(player)
	if record == nil then
		return
	end
	local progress = Progress.sanitize(record.data.progress)
	local bag = progress.kiosk
	if bag.bandage <= 0 then
		setEvent(trial, TrialData.Events.Error)
		say(trial, def.Lines.NoBandage)
		return
	end
	if targetFull then
		setEvent(trial, TrialData.Events.Error)
		say(trial, def.Lines.FullHealth)
		return
	end
	local nextHealth, healed = applyHeal()
	progress.kiosk.bandage = bag.bandage - 1
	record.data.progress = progress
	DataService.touch(player)
	task.spawn(function()
		saveRecord(player)
	end)
	healTarget.health = nextHealth
	mirrorHealth(healTarget.player, healTarget.health)
	trial.giftPassive = if healingAlly then "warm_return" else ""
	trial.dirty = true
	setEvent(trial, TrialData.Events.Bandage)
	announce(healTarget, healed)
end

-- Search one spot inside the carriage. With no value the server picks the nearest
-- unsearched spot in reach, so the touch button needs no aim.
local function handleSearch(player: Player, trial: Trial, value: unknown)
	if trial.phase ~= "Active" or trial.trialId ~= "trial-one" then
		return
	end
	local root = rootOf(player)
	if root == nil then
		return
	end
	local room = trial.room
	local def = trial.def
	local set = setFor(room)
	local origin = root.Position
	local wantedId = if typeof(value) == "string" then value else nil
	local chosen: TrialTrain.SpotHandle? = nil
	local chosenSpot: any = nil
	local function anyLeft(): boolean
		for _, spot in def.Search.Spots do
			if room.spots[spot.id] ~= true then
				return true
			end
		end
		return false
	end
	if wantedId ~= nil then
		local spot = TrialLogic.searchSpot(wantedId)
		local handle = set.spots[wantedId]
		if spot == nil or handle == nil then
			setEvent(trial, TrialData.Events.Error)
			say(trial, def.Lines.NothingNear)
			return
		end
		if room.spots[wantedId] == true then
			setEvent(trial, TrialData.Events.Error)
			say(trial, def.Lines.AlreadySearched)
			return
		end
		chosen = handle
		chosenSpot = spot
	else
		local bestDist = math.huge
		for _, spot in def.Search.Spots do
			local handle = set.spots[spot.id]
			if handle and room.spots[spot.id] ~= true then
				local dist = flatDistance(origin, handle.position)
				if TrialLogic.inSearchReach(dist) and dist < bestDist then
					bestDist = dist
					chosen = handle
					chosenSpot = spot
				end
			end
		end
		if chosen == nil or chosenSpot == nil then
			setEvent(trial, TrialData.Events.Error)
			say(trial, if anyLeft() then def.Lines.NothingNear else def.Lines.AlreadySearched)
			return
		end
	end
	local spotHandle = chosen :: TrialTrain.SpotHandle
	local spotDef = chosenSpot
	if not TrialLogic.inSearchReach(flatDistance(origin, spotHandle.position)) then
		setEvent(trial, TrialData.Events.Error)
		say(trial, def.Lines.NothingNear)
		return
	end
	if room.spots[spotDef.id] == true then
		setEvent(trial, TrialData.Events.Error)
		say(trial, def.Lines.AlreadySearched)
		return
	end
	room.spots[spotDef.id] = true
	if spotDef.item == "marks" then
		local record = DataService.get(player)
		if record then
			local progress = Progress.sanitize(record.data.progress)
			progress.marks = TrialLogic.addMarks(progress.marks, spotDef.amount or 0)
			record.data.progress = progress
			record.data.hasSave = true
			DataService.touch(player)
			task.spawn(function()
				saveRecord(player)
			end)
		end
	else
		local record = DataService.get(player)
		local progress = if record then Progress.sanitize(record.data.progress) else Progress.empty()
		local applied = TrialLogic.applySpot(spotDef, progress.kiosk, trial.flares, trial.hasHook, trial.bonusBandages)
		trial.flares = applied.flares
		trial.hasHook = applied.hasHook
		trial.bonusBandages = applied.bonusBandages
	end
	TrialTrain.markSearched(set, spotDef.id)
	setEvent(trial, TrialData.Events.Search)
	say(trial, spotDef.line)
end

local Combat = {}

-- Round 122 GFT-01: cast the equipped active gift. The client sends only the
-- Gift action; the server checks Patron, equipped gift, trial state, cooldown
-- and Charge, then plants the Lantern Ring at the server's own feet position.
local function handleGift(player: Player, trial: Trial): ()
	if trial.phase ~= "Active" then
		return
	end
	local now = os.clock()
	local gift = GiftData.activeFor(trial.patronPick)
	local cooldownLeft = math.max(0, trial.giftCooldownUntil - now)
	local chosen = GiftData.castGiftFor(trial.patronPick, trial.charge)
	local ok, reason = GiftData.canCast({
		phase = trial.phase,
		patronPick = trial.patronPick,
		equippedGift = trial.equippedGift,
		charge = trial.charge,
		cooldownLeft = cooldownLeft,
		ultimateUsed = trial.giftUltimateUsed,
	})
	if not ok then
		local line = TextData.Gift.RefuseState
		if reason == "patron" then
			line = TextData.Gift.RefusePatron
		elseif reason == "gift" then
			line = TextData.Gift.RefuseGift
		elseif reason == "used" then
			line = TextData.Gift.RefuseUltUsed
		elseif reason == "cooldown" and gift ~= nil then
			line = string.gsub(TextData.Gift.RefuseCooldown, "{name}", gift.name)
		elseif reason == "charge" and gift ~= nil then
			line = string.gsub(TextData.Gift.RefuseCharge, "{name}", gift.name)
			line = string.gsub(line, "{cost}", tostring(gift.cost))
		end
		print(
			`[Gift] refused player={player.Name} reason={reason} pick={trial.patronPick} charge={trial.charge} cooldownLeft={string.format(
				"%.2f",
				cooldownLeft
			)} ultimateUsed={tostring(trial.giftUltimateUsed)}`
		)
		say(trial, line)
		setEvent(trial, TrialData.Events.Error)
		return
	end
	if gift == nil or chosen == nil then
		return
	end
	local chosenAny: any = chosen
	local giftId: string = chosenAny.id
	local root = rootOf(player)
	if root == nil then
		return
	end
	local look = root.CFrame.LookVector
	local flatLen = math.sqrt(look.X * look.X + look.Z * look.Z)
	local lookX, lookZ = 0, -1
	if flatLen > 0.001 then
		lookX, lookZ = look.X / flatLen, look.Z / flatLen
	end
	local room = trial.room
	local chargeBefore = trial.charge
	-- Red Entry needs a live target in front before any Charge is spent.
	local markTarget: GiftData.MarkCandidate? = nil
	if giftId == "red_entry" then
		local candidates: { GiftData.MarkCandidate } = {}
		for _, enemy in room.enemies do
			if math.abs(enemy.pos.Y - root.Position.Y) < 6 then
				table.insert(candidates, { id = enemy.id, x = enemy.pos.X, z = enemy.pos.Z })
			end
		end
		markTarget = GiftData.pickRedEntryTarget(root.Position.X, root.Position.Z, lookX, lookZ, candidates)
		if markTarget == nil then
			print(
				`[Gift] refused player={player.Name} reason=notarget gift=red_entry pick={trial.patronPick} charge={trial.charge} cooldownLeft={string.format(
					"%.2f",
					cooldownLeft
				)}`
			)
			say(trial, TextData.Gift.RefuseNoTarget)
			setEvent(trial, TrialData.Events.Error)
			return
		end
	end
	local known = giftId == "lantern_ring" or giftId == "red_entry" or giftId == "false_light" or giftId == "last_train"
	if not known then
		print(`[Gift] refused player={player.Name} reason=unknown gift={giftId}`)
		say(trial, TextData.Gift.RefuseState)
		setEvent(trial, TrialData.Events.Error)
		return
	end
	trial.charge = GiftData.spendCharge(trial.charge, chosenAny.cost)
	local effect: any = chosenAny.effect
	local castLine = ""
	if giftId == "lantern_ring" then
		trial.giftCooldownUntil = now + chosenAny.cooldown
		-- Lantern Ring: plant at the server's own feet, lives 4 s, radius 4, slow 25%.
		trial.giftRingUntil = now + effect.duration
		trial.giftRingX = root.Position.X
		trial.giftRingY = root.Position.Y - 3.0
		trial.giftRingZ = root.Position.Z
		trial.giftRingRadius = effect.radius
		trial.giftRingSlow = effect.slow
		trial.giftRingId += 1
		castLine = string.gsub(TextData.Gift.CastLine, "{cost}", tostring(chosenAny.cost))
		castLine = string.gsub(castLine, "{duration}", tostring(effect.duration))
		print(
			`[Gift] cast player={player.Name} gift={gift.id} chargeBefore={chargeBefore} chargeAfter={trial.charge} cost={chosenAny.cost} cooldown={chosenAny.cooldown} ringLife={effect.duration} slow={effect.slow} radius={effect.radius} ringId={trial.giftRingId}`
		)
	elseif giftId == "red_entry" then
		local target = markTarget :: GiftData.MarkCandidate
		trial.giftCooldownUntil = now + chosenAny.cooldown
		local markY = root.Position.Y
		for _, enemy in room.enemies do
			if enemy.id == target.id then
				markY = enemy.pos.Y
				break
			end
		end
		trial.giftMarkId = target.id
		trial.giftMarkHits = math.floor(effect.hits or 3)
		trial.giftMarkX = target.x
		trial.giftMarkY = markY
		trial.giftMarkZ = target.z
		castLine = string.gsub(TextData.Gift.CastRedEntry, "{cost}", tostring(chosenAny.cost))
		castLine = string.gsub(castLine, "{hits}", tostring(trial.giftMarkHits))
		print(
			`[Gift] cast player={player.Name} gift=red_entry chargeBefore={chargeBefore} chargeAfter={trial.charge} cost={chosenAny.cost} cooldown={chosenAny.cooldown} markId={trial.giftMarkId} markHits={trial.giftMarkHits} markX={string.format(
				"%.2f",
				target.x
			)} markZ={string.format("%.2f", target.z)} ratio={effect.repeatRatio}`
		)
	elseif giftId == "false_light" then
		trial.giftCooldownUntil = now + chosenAny.cooldown
		local bounds = roomBounds(room)
		local dx, dz = GiftData.decoyPoint(root.Position.X, root.Position.Z, lookX, lookZ, bounds)
		local decoyY = root.Position.Y - 3.0
		trial.giftDecoyId += 1
		trial.giftDecoyX = dx
		trial.giftDecoyY = decoyY
		trial.giftDecoyZ = dz
		trial.giftDecoyUntil = now + effect.duration
		castLine = string.gsub(TextData.Gift.CastFalseLight, "{cost}", tostring(chosenAny.cost))
		castLine = string.gsub(castLine, "{duration}", tostring(effect.duration))
		print(
			`[Gift] cast player={player.Name} gift=false_light chargeBefore={chargeBefore} chargeAfter={trial.charge} cost={chosenAny.cost} cooldown={chosenAny.cooldown} decoyId={trial.giftDecoyId} decoyLife={effect.duration} decoyX={string.format(
				"%.2f",
				dx
			)} decoyZ={string.format("%.2f", dz)}`
		)
	elseif giftId == "last_train" then
		trial.giftUltimateUsed = true
		trial.giftLaneId += 1
		trial.giftLaneX = root.Position.X
		trial.giftLaneY = root.Position.Y - 3.0
		trial.giftLaneZ = root.Position.Z
		trial.giftLaneDirX = lookX
		trial.giftLaneDirZ = lookZ
		trial.giftLaneLength = GiftData.LastTrain.Length
		trial.giftLaneHalfWidth = GiftData.LastTrain.HalfWidth
		trial.ultPendingAt = now + effect.windUp
		castLine = string.gsub(TextData.Gift.CastLastTrain, "{cost}", tostring(chosenAny.cost))
		print(
			`[Gift] cast player={player.Name} gift=last_train chargeBefore={chargeBefore} chargeAfter={trial.charge} cost={chosenAny.cost} ultimateUsed={tostring(
				trial.giftUltimateUsed
			)} windUp={effect.windUp} laneId={trial.giftLaneId} laneX={string.format("%.2f", trial.giftLaneX)} laneZ={string.format(
				"%.2f",
				trial.giftLaneZ
			)} dirX={string.format("%.2f", lookX)} dirZ={string.format("%.2f", lookZ)} damageMultiplier={effect.damageMultiplier}`
		)
	end
	-- Strain hook (next round): after a successful active cast, add
	-- GiftData.Strain.PerActiveCast here and run the Threshold 4 Watcher check.
	-- Strain stays off this round; no fourth cold blue enemy ships.
	trial.giftCastId = giftId
	trial.dirty = true
	say(trial, castLine)
	setEvent(trial, TrialData.Events.Gift)
end

function Combat.install(S: any)
	S.handleGift = handleGift
	S.failMember = failMember
	S.clearRun = clearRun
	S.placeFlat = placeFlat
	S.advanceMoves = advanceMoves
	S.handleDodge = handleDodge
	S.damageBearer = damageBearer
	S.coreCut = coreCut
	S.handleSwing = handleSwing
	S.fireFlare = fireFlare
	S.handleFlare = handleFlare
	S.handleBandage = handleBandage
	S.handleSearch = handleSearch
end

function Combat.bind(S: any)
	clearEnemies = S.clearEnemies
	emitMotes = S.emitMotes
	fill = S.fill
	moveBlocked = S.moveBlocked
	noteDodge = S.noteDodge
	noteKnockback = S.noteKnockback
	flatDistance = S.flatDistance
	memberCount = S.memberCount
	memberList = S.memberList
	mirrorHealth = S.mirrorHealth
	paintWick = S.paintWick
	removeEnemyAt = S.removeEnemyAt
	releaseSet = S.releaseSet
	roomBounds = S.roomBounds
	rootOf = S.rootOf
	saveRecord = S.saveRecord
	say = S.say
	send = S.send
	setEvent = S.setEvent
	setFor = S.setFor
	wickPostList = S.wickPostList
	broadcastEnemies = S.broadcastEnemies
end

return Combat
