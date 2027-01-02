--!strict
--[[
	EnemyBrain.luau (server/Trial)
	Moved from Services/TrialService.luau. Same functions, same order.

	Round 113 NET-01: the server owns each enemy's root position, facing,
	state, animation clock and state clock. It never poses rig parts after the
	one spawn PivotTo. updateEnemies broadcasts a compact row per living enemy
	to the room at 10 Hz, or at once on a state change (Combat.fireFlare calls
	EnemyBrain.broadcastEnemies(room, true)). The client poses the limbs.
]]
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local EnemyNet = require(Shared:WaitForChild("EnemyNet"))
local GiftData = require(Shared:WaitForChild("GiftData"))
local Net = require(Shared:WaitForChild("Net"))
local TextData = require(Shared:WaitForChild("TextData"))
local TrialData = require(Shared:WaitForChild("TrialData"))
local TrialLogic = require(Shared:WaitForChild("TrialLogic"))
local TrialSet = require(script.Parent.Parent:WaitForChild("TrialSet"))

local Hub = require(script.Parent:WaitForChild("Hub"))
type Enemy = Hub.Enemy
type Trial = Hub.Trial
type Room = Hub.Room

local damageBearer: any = nil
local emitMotes: any = nil
local flatDistance: any = nil
local nearestLitPost: any = nil
local paintWick: any = nil
local roomDirty: any = nil
local roomSay: any = nil
local rootOf: any = nil
local say: any = nil
local setEvent: any = nil
local setFor: any = nil

-- ------------------------------------------------------------------ enemy rigs and spawning

local function enemyDefFor(def: any, kind: string): any
	if def.Enemies and def.Enemies[kind] then
		return def.Enemies[kind]
	end
	if kind == "Loam" then
		return def.Loam
	elseif kind == "Moth" then
		return def.Moth or TrialData.Moth
	end
	return def.Silt
end

local function lookFor(kind: string): any
	if kind == "Moth" then
		return TrialData.MothLook
	elseif kind == "Loam" then
		return TrialData.LoamLook
	elseif kind == "Soot" then
		return TrialData.TrialThree.SootLook
	end
	return TrialData.SiltLook
end

local function makeRig(kind: string, parent: Instance, id: number): any
	if kind == "Moth" then
		return TrialSet.makeMoth(parent, id)
	elseif kind == "Loam" then
		return TrialSet.makeLoam(parent, id)
	end
	return TrialSet.makeSilt(parent, id)
end

-- Round 53: copy of a look table with its length fields scaled by k. Angles,
-- times, colours and part counts stay. Used once at spawn for the Warden.
local function scaledLook(base: any, k: number): any
	local copy = table.clone(base)
	copy.HemSize = { base.HemSize[1] * k, base.HemSize[2] * k, base.HemSize[3] * k }
	copy.HoodOffset = { base.HoodOffset[1] * k, base.HoodOffset[2] * k, base.HoodOffset[3] * k }
	copy.BrowOffset = { base.BrowOffset[1] * k, base.BrowOffset[2] * k, base.BrowOffset[3] * k }
	copy.Wobble = base.Wobble * k
	copy.WindupRise = base.WindupRise * k
	copy.Breath = base.Breath * k
	copy.ArmOffsetX = base.ArmOffsetX * k
	copy.ArmOffsetY = base.ArmOffsetY * k
	copy.ArmOffsetZ = base.ArmOffsetZ * k
	copy.MarkOffsetX = base.MarkOffsetX * k
	copy.MarkOffsetY = base.MarkOffsetY * k
	copy.MarkOffsetZ = base.MarkOffsetZ * k
	return copy
end

local function spawnEnemy(room: Room, wave: number, kind: string, pointName: string, warden: boolean?, group: number?)
	local set = setFor(room)
	local o = set.origin.Position
	local fallback = if room.trialId == "trial-two" then set.points.PlatformRight else Vector3.new(o.X, 0, o.Z)
	local point = set.points[pointName] or fallback
	local id = room.nextEnemyId
	room.nextEnemyId += 1
	local rig = makeRig(kind, set.folder, id)
	if kind == "Soot" then
		-- Same Silt rig and stats. Dark body and ember marks so Soot reads.
		local dark = Color3.fromRGB(26, 28, 34)
		for _, part in rig.parts do
			part.Color = dark
		end
		for _, mark in rig.marks do
			mark.Color = Color3.fromRGB(255, 112, 56)
		end
	end
	local pos = Vector3.new(point.X, 0.45, point.Z)
	local focus = if room.trialId == "trial-two" then Vector3.new(o.X, 0.45, o.Z + 4) else Vector3.new(o.X, 0.45, o.Z)
	local base = CFrame.lookAt(pos, focus)
	-- One pose at spawn only. After this the server never moves rig parts.
	rig.model:PivotTo(base)
	local edef = enemyDefFor(room.def, kind)
	local look = lookFor(kind)
	-- Round 53: the Warden Loam stands 1.15 times taller. Its part sizes and
	-- look offsets scale once here. The client scales its own copy for drawing.
	if warden == true then
		local scale = TrialData.TrialTwo.Warden.Scale
		look = scaledLook(look, scale)
		for _, part in rig.parts do
			part.Size *= scale
		end
	end
	local lv = base.LookVector
	local flatLen = math.sqrt(lv.X * lv.X + lv.Z * lv.Z)
	local faceX, faceZ = 0, -1
	if flatLen > 0.001 then
		faceX, faceZ = lv.X / flatLen, lv.Z / flatLen
	end
	local enemy: Enemy = {
		id = id,
		wave = wave,
		group = group,
		kind = kind,
		rig = rig,
		look = look,
		pos = pos,
		hp = edef.Health,
		state = "Walk",
		stateClock = 0,
		faceX = faceX,
		faceZ = faceZ,
		windupLeft = 0,
		attackStartedAt = -10,
		stunLeft = 0,
		poise = TrialLogic.enemyPoise(edef, warden == true),
		poiseMax = TrialLogic.enemyPoise(edef, warden == true),
		poiseRecovery = TrialLogic.enemyPoiseRecovery(edef, warden == true),
		staggerLeft = 0,
		attackCooldown = 0,
		bob = id * 0.7,
		hurtLeft = 0,
		warden = warden == true,
		giftSlowed = false,
		giftLured = false,
	}
	-- Round 55: replicated flag so the client can give the Warden a presence
	-- read on spawn and a core cut read when it falls. No extra part or light.
	if warden == true then
		rig.model:SetAttribute("Warden", true)
	end
	table.insert(room.enemies, enemy)
	room.enemyDirty = true
end

local function removeEnemyAt(room: Room, index: number, burst: boolean)
	local enemy = room.enemies[index]
	if enemy.group ~= nil and room.runGroupAlive[enemy.group] ~= nil then
		room.runGroupAlive[enemy.group] = math.max(0, room.runGroupAlive[enemy.group] - 1)
	end
	table.remove(room.enemies, index)
	room.enemyDirty = true
	if burst then
		local set = setFor(room)
		emitMotes(set, enemy.pos + Vector3.new(0, 0.7, 0), TrialData.Feedback.KillMotes)
		-- The client draws the collapse and scatter. The server only keeps the
		-- rig reference until the client death animation has finished, then
		-- destroys it. No part CFrames or Transparencies are written here.
		table.insert(room.dying, {
			rig = enemy.rig,
			look = enemy.look,
			elapsed = 0,
			seed = enemy.id,
		})
	else
		enemy.rig.model:Destroy()
	end
end

-- ------------------------------------------------------------------ enemy movement

local DOOR_Z = -7.9
local DOOR_HALF = 2.2
-- Silt waits at doorInside (z = -9.4) until the lane is open, so the lane test must
-- accept anything at or in front of that point; with a tighter value Silt deadlocks
-- at the door and never reaches the platform.
local DOOR_LANE_Z = -9.6

-- Carriage aisle limits for Trial One so enemies stay inside the car.
local TRAIN_MIN_X = -21.2
local TRAIN_MAX_X = 21.2
local TRAIN_MIN_Z = -3.4
local TRAIN_MAX_Z = 3.4

local function insideCarriage(room: Room, pos: Vector3): boolean
	return pos.Z - room.origin.Position.Z < DOOR_Z
end

local function aimPoint(room: Room, enemy: Enemy, targetPos: Vector3): Vector3
	if room.trialId == "trial-one" or room.trialId == "trial-three" then
		return Vector3.new(targetPos.X, 0, targetPos.Z)
	end
	local set = setFor(room)
	local o = set.origin.Position
	local ex = enemy.pos.X - o.X
	local ez = enemy.pos.Z - o.Z
	local siltInside = ez < DOOR_Z
	local targetInside = targetPos.Z - o.Z < DOOR_Z
	if siltInside and not targetInside then
		if math.abs(ex) <= DOOR_HALF and ez >= DOOR_LANE_Z then
			return Vector3.new(targetPos.X, 0, o.Z - 5.5)
		end
		return set.doorInside
	end
	if not siltInside and targetInside then
		if math.abs(ex) <= DOOR_HALF and ez < -6.6 then
			return Vector3.new(targetPos.X, 0, o.Z - 11.0)
		end
		return set.doorOutside
	end
	return Vector3.new(targetPos.X, 0, targetPos.Z)
end

local function moveEnemy(room: Room, enemy: Enemy, aim: Vector3, dt: number, speed: number)
	local to = Vector3.new(aim.X - enemy.pos.X, 0, aim.Z - enemy.pos.Z)
	local dist = to.Magnitude
	if dist <= 0.01 then
		return
	end
	local step = math.min(dist, speed * dt)
	local dir = to / dist
	local o = room.origin.Position
	local nextX = enemy.pos.X - o.X + dir.X * step
	local nextZ = enemy.pos.Z - o.Z + dir.Z * step
	local inside = nextZ < DOOR_Z

	if room.trialId == "trial-one" then
		-- Inside the car: the benches and walls keep every enemy in the aisle.
		nextX = math.clamp(nextX, TRAIN_MIN_X, TRAIN_MAX_X)
		nextZ = math.clamp(nextZ, TRAIN_MIN_Z, TRAIN_MAX_Z)
	elseif room.trialId == "trial-three" then
		-- Lamp Floor: open room, walls clamp at the 44 x 44 bounds.
		nextX = math.clamp(nextX, -20.6, 20.6)
		nextZ = math.clamp(nextZ, -20.6, 20.6)
	elseif inside then
		-- Inside the Trial Two carriage: walls clamp, the doorway corridor lets Silt through.
		nextX = math.clamp(nextX, -11.3, 11.3)
		if math.abs(enemy.pos.X - o.X) <= DOOR_HALF and enemy.pos.Z - o.Z >= DOOR_LANE_Z then
			nextZ = math.clamp(nextZ, -13.0, -6.6)
		else
			nextZ = math.clamp(nextZ, -13.0, -8.35)
		end
	else
		-- On the platform: open floor, carriage side blocked except the doorway.
		nextX = math.clamp(nextX, -27.0, 27.0)
		if math.abs(enemy.pos.X - o.X) <= DOOR_HALF then
			nextZ = math.clamp(nextZ, -13.0, 18.0)
		else
			nextZ = math.clamp(nextZ, -6.5, 18.0)
		end
		-- Round 53: 85 to 150 s the gap is open and enemies never cross it.
		-- Near-side enemies stay at x 8.4 or less, far-side at x 13.6 or more;
		-- one inside the band moves to the nearer side. Bay enemies take the
		-- branch above and keep the doorway lane until they reach the near deck.
		if room.trialId == "trial-two" and not room.broken then
			local gap = room.def.Gap
			if room.elapsed >= gap.OpenAt and room.elapsed < gap.BreakAt then
				-- Midpoint of the band (11.0) sorts the sides: at or below 8.4 and
				-- any nearer band position hold the near clamp, 13.6 and above and
				-- any farther band position hold the far clamp.
				local mid = (gap.NearClamp + gap.FarClamp) * 0.5
				if enemy.pos.X - o.X < mid then
					nextX = math.min(nextX, gap.NearClamp)
				else
					nextX = math.max(nextX, gap.FarClamp)
				end
			end
		end
	end
	enemy.pos = Vector3.new(o.X + nextX, 0.45, o.Z + nextZ)
end

-- Flat unit facing toward the current target. Sent to clients so they pose
-- the limbs toward the Bearer without reading server part CFrames.
local function faceEnemy(enemy: Enemy, targetPos: Vector3)
	local dx = targetPos.X - enemy.pos.X
	local dz = targetPos.Z - enemy.pos.Z
	local len = math.sqrt(dx * dx + dz * dz)
	if len > 0.05 then
		enemy.faceX = dx / len
		enemy.faceZ = dz / len
	end
end

-- Every state transition resets the server state clock; clients blend to the
-- new state and use this clock for windup tells.
local function setEnemyState(enemy: Enemy, state: "Walk" | "Windup" | "Stagger"): boolean
	if enemy.state == state then
		return false
	end
	enemy.state = state
	enemy.stateClock = 0
	return true
end

-- Nearest standing Bearer in the shared room.
local function nearestMember(room: Room, fromPos: Vector3): (Trial?, Vector3?)
	local bestTrial: Trial? = nil
	local bestPos: Vector3? = nil
	local bestDist = math.huge
	for _, member in room.members do
		if member.phase == "Active" then
			local root = rootOf(member.player)
			if root then
				local d = flatDistance(fromPos, root.Position)
				if d < bestDist then
					bestDist = d
					bestTrial = member
					bestPos = root.Position
				end
			end
		end
	end
	return bestTrial, bestPos
end

-- Round 113 NET-01: one compact packet per send. Rows are flat arrays of nine
-- numbers, no part instances and no property replication. Normal cadence is
-- 10 Hz; updateEnemies marks enemyDirty on a state change so the same tick
-- sends at once, and Combat.fireFlare calls this with immediate=true when a
-- flare stuns an enemy between ticks.
local function broadcastEnemies(room: Room, immediate: boolean?)
	local now = os.clock()
	if not immediate and not room.enemyDirty and now - room.enemySentAt < EnemyNet.SEND_INTERVAL - 0.005 then
		return
	end
	local rows = {}
	for i, enemy in room.enemies do
		rows[i] = EnemyNet.pack(
			enemy.id,
			enemy.pos.X,
			enemy.pos.Y,
			enemy.pos.Z,
			enemy.faceX,
			enemy.faceZ,
			EnemyNet.stateCode(enemy.state) or EnemyNet.STATE_WALK,
			enemy.bob,
			enemy.stateClock
		)
	end
	if #rows == 0 and not room.enemySentAny then
		room.enemyDirty = false
		return
	end
	local packet = { r = room.id, e = rows }
	for _, member in room.members do
		local player = member.player
		if player.Parent ~= nil then
			Net.TrialEnemyState:FireClient(player, packet)
		end
	end
	room.enemySentAt = now
	room.enemyDirty = false
	room.enemySentAny = #rows > 0
end

-- Death cleanup: the client draws the collapse, fade and scatter. The server
-- keeps the anchored rig until that client animation has finished, then
-- destroys it. No part CFrames or Transparencies are written on the server.
local DYING_GRACE = 0.5

local function updateDying(room: Room, dt: number)
	for i = #room.dying, 1, -1 do
		local dying = room.dying[i]
		dying.elapsed += dt
		if dying.elapsed >= dying.look.DeathSeconds + DYING_GRACE then
			dying.rig.model:Destroy()
			table.remove(room.dying, i)
		end
	end
end

local function updateEnemies(room: Room, dt: number)
	local nowClock = os.clock()
	-- Round 123 GFT-01 part 2: Compound Interest ticks on the server while the
	-- Tallyman stays unhit, every 8 s: +5% up to +25%. A hit resets it.
	for _, member in room.members do
		if member.phase == "Active" then
			local passive = GiftData.passiveFor(member.patronPick)
			if passive ~= nil and passive.id == "compound_interest" then
				local beforeStacks = member.compoundStacks
				member.compoundSeconds += dt
				local stacks = GiftData.compoundStacks(member.compoundSeconds, passive.effect)
				local bonus = GiftData.compoundBonus(member.compoundSeconds, passive.effect)
				if stacks ~= member.compoundStacks or bonus ~= member.compoundBonus then
					member.compoundStacks = stacks
					member.compoundBonus = bonus
					member.dirty = true
					if stacks > beforeStacks then
						local pct = math.floor(bonus * 100 + 0.5)
						local line = string.gsub(TextData.Gift.PassiveCompoundTick, "{pct}", tostring(pct))
						say(member, line)
						setEvent(member, TrialData.Events.GiftPassive)
						print(
							`[Gift] compound_interest player={member.player.Name} seconds={string.format(
								"%.1f",
								member.compoundSeconds
							)} stacks={stacks} bonus={bonus}`
						)
					end
				end
			end
		end
	end
	-- Round 122 GFT-01: active Lantern Rings in this room. Any enemy inside is
	-- slowed 25% while it stays in the ring; no stack, server owns the number.
	local rings: { GiftData.Ring } = {}
	local decoys: { GiftData.Decoy } = {}
	for _, member in room.members do
		if member.giftRingUntil > nowClock and member.giftRingRadius > 0 then
			table.insert(rings, {
				x = member.giftRingX,
				z = member.giftRingZ,
				radius = member.giftRingRadius,
				slow = member.giftRingSlow,
				untilAt = member.giftRingUntil,
			})
		end
		if member.giftDecoyId > 0 and member.giftDecoyUntil > nowClock then
			table.insert(decoys, {
				id = member.giftDecoyId,
				x = member.giftDecoyX,
				z = member.giftDecoyZ,
				untilAt = member.giftDecoyUntil,
			})
		end
	end
	-- Round 123: prune expired Dust Step zones and pass live ones to speedScale.
	local dustZones: { GiftData.Ring } = {}
	for i = #room.giftDust, 1, -1 do
		local zone = room.giftDust[i]
		if zone == nil or nowClock >= zone.untilAt then
			table.remove(room.giftDust, i)
		else
			table.insert(dustZones, zone)
		end
	end
	for i = #room.enemies, 1, -1 do
		local enemy = room.enemies[i]
		if enemy == nil then
			continue
		end
		local edef = enemyDefFor(room.def, enemy.kind)
		-- Loam moves slow and breathes heavy; Moth beats its wings fast.
		local bobRate = if enemy.kind == "Loam" then 2.4 elseif enemy.kind == "Moth" then 9 else 3.5
		enemy.bob += dt * bobRate
		enemy.stateClock += dt
		if enemy.hurtLeft > 0 then
			enemy.hurtLeft = math.max(0, enemy.hurtLeft - dt)
		end
		if enemy.snuffLock ~= nil and enemy.snuffLock > 0 then
			enemy.snuffLock = math.max(0, enemy.snuffLock - dt)
		end
		local target, targetPos = nearestMember(room, enemy.pos)
		-- Round 123: False Light pulls attacks to the nearest live decoy in reach.
		local lureDecoy = GiftData.pickDecoy(enemy.pos.X, enemy.pos.Z, decoys, nowClock)
		if lureDecoy ~= nil then
			targetPos = Vector3.new(lureDecoy.x, 0.45, lureDecoy.z)
			if enemy.giftLured ~= true then
				enemy.giftLured = true
				print(`[Gift] false_light lure enemy={enemy.id} kind={enemy.kind} decoyId={lureDecoy.id}`)
			end
		elseif enemy.giftLured == true then
			enemy.giftLured = false
			print(`[Gift] false_light lure_end enemy={enemy.id} kind={enemy.kind}`)
		end
		if target == nil and lureDecoy == nil then
			continue
		end
		if targetPos == nil then
			continue
		end
		local speedScale = GiftData.speedScale(rings, enemy.pos.X, enemy.pos.Z, nowClock, dustZones)
		local slowedNow = speedScale < 0.999
		if slowedNow ~= (enemy.giftSlowed == true) then
			enemy.giftSlowed = slowedNow
			local zoneSlow = 1 - speedScale
			local slowTag = if zoneSlow == 0.25 then "slow=0.25" else "slow=" .. string.format("%.2f", zoneSlow)
			print(
				`[Gift] enemy={enemy.id} kind={enemy.kind} insideRing={tostring(slowedNow)} speedBase={string.format(
					"%.2f",
					edef.Speed
				)} speedNow={string.format("%.2f", edef.Speed * speedScale)} {slowTag}`
			)
		end
		-- Round 105: Soot hunts the nearest lit Wick Post and snuffs it. With
		-- no lit post it falls through to the normal Silt chase.
		if
			room.trialId == "trial-three"
			and enemy.kind == "Soot"
			and enemy.stunLeft <= 0
			and enemy.staggerLeft <= 0
			and enemy.state ~= "Windup"
			and (enemy.snuffLock == nil or enemy.snuffLock <= 0)
		then
			local postIndex, postPos = nearestLitPost(room, enemy.pos)
			if postIndex ~= nil and postPos ~= nil then
				enemy.attackCooldown = 0
				moveEnemy(room, enemy, Vector3.new(postPos.X, 0, postPos.Z), dt, edef.Speed * speedScale)
				faceEnemy(enemy, postPos)
				if flatDistance(enemy.pos, postPos) <= 1.3 then
					room.wickLit[postIndex] = false
					enemy.snuffLock = 3.0
					local set = setFor(room)
					local post = set.wickPosts[postIndex]
					if post then
						paintWick(post, false)
					end
					print(
						`[TrialThree] Soot snuffed Wick Post {postIndex} at elapsed={string.format("%.1f", room.elapsed)}`
					)
					roomSay(room, `Soot snuffs Wick Post {postIndex}. The ring goes cold.`)
					roomDirty(room)
				end
				continue
			end
		end
		if enemy.stunLeft > 0 then
			enemy.stunLeft -= dt
			if enemy.stunLeft <= 0 then
				enemy.stunLeft = 0
				if enemy.poise <= 0 then
					enemy.poise = enemy.poiseMax
				end
			end
			-- Round 116: a flare stun owns the stagger. It clears any poise
			-- stagger instead of running two stagger timers together.
			if enemy.staggerLeft > 0 then
				enemy.staggerLeft = 0
				enemy.poise = enemy.poiseMax
			end
			if setEnemyState(enemy, "Walk") then
				room.enemyDirty = true
			end
			enemy.windupLeft = 0
			enemy.attackStartedAt = -10
		elseif enemy.staggerLeft > 0 then
			-- Round 116 CMB-02: broken poise. No walk and no attack; when the
			-- short recovery ends the pool refills and the enemy walks again.
			enemy.staggerLeft -= dt
			enemy.windupLeft = 0
			enemy.attackStartedAt = -10
			if enemy.staggerLeft <= 0 then
				enemy.staggerLeft = 0
				enemy.poise = enemy.poiseMax
				if setEnemyState(enemy, "Walk") then
					room.enemyDirty = true
				end
			elseif setEnemyState(enemy, "Stagger") then
				room.enemyDirty = true
			end
		elseif enemy.state == "Windup" then
			enemy.windupLeft -= dt
			if enemy.windupLeft <= 0 then
				local sameZone = if room.trialId == "trial-one"
						or room.trialId == "trial-three"
						or room.twoRework
					then true
					else insideCarriage(room, enemy.pos) == insideCarriage(room, targetPos)
				local inStrikeRange = flatDistance(enemy.pos, targetPos) <= edef.AttackRange * 1.5
				local hitDecoy = lureDecoy ~= nil and sameZone and inStrikeRange
				local hitBearer = target ~= nil and target.player.Parent == Players and sameZone and inStrikeRange
				if hitDecoy and lureDecoy ~= nil then
					-- Round 123: False Light absorbs the attack; no Bearer takes damage.
					print(
						`[Gift] false_light absorbed enemy={enemy.id} kind={enemy.kind} decoyId={lureDecoy.id} damage={edef.Damage}`
					)
				elseif hitBearer and target ~= nil then
					local now = os.clock()
					if TrialLogic.dodgeInvulnerable(target.dodgeStart, now) then
						-- Round 48: the dodge window took the hit. No damage, no push.
						setEvent(target, TrialData.Events.Graze)
						target.dirty = true
					elseif not TrialLogic.hurtRecovering(target.hurtUntil, now) then
						damageBearer(target, edef.Damage, enemy.kind, enemy.pos)
					end
				end
				if setEnemyState(enemy, "Walk") then
					room.enemyDirty = true
				end
				enemy.attackStartedAt = -10
				enemy.attackCooldown = edef.Cooldown
				if room.enemies[i] ~= enemy then
					continue
				end
			end
		else
			if enemy.attackCooldown > 0 then
				enemy.attackCooldown -= dt
			end
			local aim = aimPoint(room, enemy, targetPos)
			moveEnemy(room, enemy, aim, dt, edef.Speed * speedScale)
			local sameZone = if room.trialId == "trial-one"
					or room.trialId == "trial-three"
					or room.twoRework
				then true
				else insideCarriage(room, enemy.pos) == insideCarriage(room, targetPos)
			if sameZone and enemy.attackCooldown <= 0 and flatDistance(enemy.pos, targetPos) <= edef.AttackRange then
				if setEnemyState(enemy, "Windup") then
					room.enemyDirty = true
				end
				enemy.windupLeft = edef.Windup
				-- Round 116 CMB-02: the attack start time the server measures
				-- counters against. The client never sees or sends this time.
				enemy.attackStartedAt = os.clock()
			end
		end
		faceEnemy(enemy, targetPos)
	end
	broadcastEnemies(room)
end

local EnemyBrain = {}

function EnemyBrain.install(S: any)
	S.enemyDefFor = enemyDefFor
	S.lookFor = lookFor
	S.makeRig = makeRig
	S.scaledLook = scaledLook
	S.spawnEnemy = spawnEnemy
	S.removeEnemyAt = removeEnemyAt
	S.aimPoint = aimPoint
	S.moveEnemy = moveEnemy
	S.faceEnemy = faceEnemy
	S.broadcastEnemies = broadcastEnemies
	S.nearestMember = nearestMember
	S.updateDying = updateDying
	S.updateEnemies = updateEnemies
end

function EnemyBrain.bind(S: any)
	damageBearer = S.damageBearer
	emitMotes = S.emitMotes
	flatDistance = S.flatDistance
	nearestLitPost = S.nearestLitPost
	paintWick = S.paintWick
	roomDirty = S.roomDirty
	roomSay = S.roomSay
	rootOf = S.rootOf
	say = S.say
	setEvent = S.setEvent
	setFor = S.setFor
end

return EnemyBrain
