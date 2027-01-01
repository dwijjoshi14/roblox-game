--!strict
--[[
	EnemyBrain.luau (server/Trial)
	Moved from Services/TrialService.luau. Same functions, same order.
]]
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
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

local function spawnEnemy(room: Room, wave: number, kind: string, pointName: string, warden: boolean?)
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
	rig.model:PivotTo(base)
	local edef = enemyDefFor(room.def, kind)
	local look = lookFor(kind)
	-- Round 53: the Warden Loam stands 1.15 times taller. Its part sizes and
	-- pose offsets scale once here; the pose loop reads enemy.look as before,
	-- so nothing per frame changes. Same rig, same stats, no new parts.
	if warden == true then
		local scale = TrialData.TrialTwo.Warden.Scale
		look = scaledLook(look, scale)
		for _, part in rig.parts do
			part.Size *= scale
		end
	end
	local enemy: Enemy = {
		id = id,
		wave = wave,
		kind = kind,
		rig = rig,
		look = look,
		pos = pos,
		hp = edef.Health,
		state = "Walk",
		windupLeft = 0,
		stunLeft = 0,
		attackCooldown = 0,
		bob = id * 0.7,
		charging = false,
		hurtLeft = 0,
		poseBase = base,
		warden = warden == true,
	}
	-- Round 55: replicated flag so the client can give the Warden a presence
	-- read on spawn and a core cut read when it falls. No extra part or light.
	if warden == true then
		rig.model:SetAttribute("Warden", true)
	end
	table.insert(room.enemies, enemy)
end

local function removeEnemyAt(room: Room, index: number, burst: boolean)
	local enemy = room.enemies[index]
	table.remove(room.enemies, index)
	if burst then
		local set = setFor(room)
		emitMotes(set, enemy.pos + Vector3.new(0, 0.7, 0), TrialData.Feedback.KillMotes)
		table.insert(room.dying, {
			rig = enemy.rig,
			look = enemy.look,
			base = enemy.poseBase,
			elapsed = 0,
			seed = enemy.id,
		})
	else
		enemy.rig.model:Destroy()
	end
end

-- ------------------------------------------------------------------ enemy movement and poses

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

local function poseSilt(room: Room, enemy: Enemy, targetPos: Vector3)
	local look = enemy.look
	local edef = enemyDefFor(room.def, enemy.kind)
	local rig = enemy.rig
	local windup = math.max(0.01, edef.Windup)
	local rise = if enemy.state == "Windup" then (look.WindupRise or 0.32) * (1 - enemy.windupLeft / windup) else 0
	local tell = if rig.brow ~= nil and enemy.state == "Windup"
		then math.clamp(1 - enemy.windupLeft / windup, 0, 1)
		else 0
	local armRaise = tell * (look.ArmRaise or 0)
	local bob = math.sin(enemy.bob) * look.Wobble * 0.4
	local pos = Vector3.new(enemy.pos.X, 0.45 + rise + bob, enemy.pos.Z)
	local face = Vector3.new(targetPos.X, 0.45, targetPos.Z)
	if flatDistance(enemy.pos, targetPos) < 0.05 then
		face = pos + Vector3.new(0, 0, -1)
	end
	local hurt = if enemy.hurtLeft > 0 then math.clamp(enemy.hurtLeft / look.HurtTime, 0, 1) else 0
	local breath = math.sin(enemy.bob * look.BreathSpeed + enemy.id * 0.9)
	local breathLift = breath * look.Breath
	local sway = math.sin(enemy.bob * 0.8 + enemy.id * 1.3) * look.Sway
	-- Slight forward lean, a walk sway, and a sharp back flinch on a hit.
	local lean = look.Lean + rise * 0.25 - hurt * look.FlinchAngle
	local base = CFrame.lookAt(pos, face) * CFrame.Angles(lean, 0, sway)
	enemy.poseBase = base
	rig.model:PivotTo(base)
	rig.body.CFrame = base * CFrame.new(0, breathLift, 0)
	rig.hood.CFrame = base
		* CFrame.new(look.HoodOffset[1], look.HoodOffset[2] + breathLift * 1.35 - hurt * 0.06, look.HoodOffset[3])
		* CFrame.Angles(hurt * 0.22, 0, -sway * 0.5)
	local armSwing = sway * 0.6 + hurt * 0.35
	local armY = look.ArmOffsetY + breathLift * 0.5 + tell * 0.5
	rig.armL.CFrame = base
		* CFrame.new(-look.ArmOffsetX, armY, look.ArmOffsetZ)
		* CFrame.Angles(0, 0, -armSwing - armRaise)
	rig.armR.CFrame = base
		* CFrame.new(look.ArmOffsetX, armY, look.ArmOffsetZ)
		* CFrame.Angles(0, 0, armSwing + armRaise)
	if rig.brow ~= nil and look.BrowSize ~= nil then
		rig.brow.CFrame = base
			* CFrame.new(look.BrowOffset[1], look.BrowOffset[2] + breathLift - hurt * 0.04, look.BrowOffset[3])
			* CFrame.Angles(-tell * 0.35, 0, 0)
	end
	for i, mark in rig.marks do
		local side = if i == 1 then -1 else 1
		mark.CFrame = base
			* CFrame.new(side * look.MarkOffsetX, look.MarkOffsetY + breathLift * 0.9, look.MarkOffsetZ - hurt * 0.05)
	end
	-- Wet-cloth motion: the hem drags behind the walk, widening and narrowing like soaked cloth.
	local width = 1 + 0.16 * math.sin(enemy.bob * 2.1 + enemy.id)
	local height = 0.86 + 0.22 * math.sin(enemy.bob * 1.3 + 1 + enemy.id)
	local depth = 1 + 0.1 * math.sin(enemy.bob * 1.7 + enemy.id)
	rig.hem.Size = Vector3.new(look.HemSize[1] * width, look.HemSize[2] * height, look.HemSize[3] * depth)
	local drag = math.sin(enemy.bob * 0.9 + enemy.id) * look.Wobble
	local hem = base
		* CFrame.new(0, -0.32 - (1 - height) * 0.2, 0.1 + drag)
		* CFrame.Angles(math.sin(enemy.bob * 1.4) * 0.12, drag * 1.1, math.sin(enemy.bob * 1.7 + enemy.id) * 0.08)
	rig.hem.CFrame = hem

	local charging = enemy.state == "Windup" and enemy.stunLeft <= 0
	if charging ~= enemy.charging then
		enemy.charging = charging
		local c = if charging then look.ChargeColor else look.MarkColor
		local markColor = Color3.new(c[1], c[2], c[3])
		for _, mark in rig.marks do
			mark.Color = markColor
		end
		if rig.brow ~= nil and look.TellColor ~= nil and look.BrowColor ~= nil then
			local bc = if charging then look.TellColor else look.BrowColor
			rig.brow.Color = Color3.new(bc[1], bc[2], bc[3])
		end
	end
end

-- Moth: hovers at chest height, wings flutter faster on the windup and its two
-- glowing eyes turn gold before the strike.
local function poseMoth(room: Room, enemy: Enemy, targetPos: Vector3)
	local look = enemy.look
	local edef = enemyDefFor(room.def, enemy.kind)
	local rig = enemy.rig
	local windup = math.max(0.01, edef.Windup)
	local charging = enemy.state == "Windup" and enemy.stunLeft <= 0
	local tell = if charging then math.clamp(1 - enemy.windupLeft / windup, 0, 1) else 0
	local bob = math.sin(enemy.bob) * look.Wobble
	local hover = look.Hover + bob + tell * (look.WindupRise or 0.25)
	local pos = Vector3.new(enemy.pos.X, 0.45 + hover, enemy.pos.Z)
	local face = Vector3.new(targetPos.X, 0.45 + hover, targetPos.Z)
	if flatDistance(enemy.pos, targetPos) < 0.05 then
		face = pos + Vector3.new(0, 0, -1)
	end
	local hurt = if enemy.hurtLeft > 0 then math.clamp(enemy.hurtLeft / look.HurtTime, 0, 1) else 0
	local sway = math.sin(enemy.bob * 0.8 + enemy.id * 1.3) * look.Sway
	local lean = look.Lean + tell * 0.22 - hurt * look.FlinchAngle
	local base = CFrame.lookAt(pos, face) * CFrame.Angles(lean, 0, sway)
	enemy.poseBase = base
	rig.model:PivotTo(base)
	local lunge = tell * 0.4
	rig.body.CFrame = base * CFrame.new(0, 0, -lunge)
	local flap = math.sin(enemy.bob * look.WingFlap) * 0.55 + tell * 0.45
	rig.wingL.CFrame = base
		* CFrame.new(-look.WingOffsetX - tell * 0.18, look.WingOffsetY, look.WingOffsetZ - lunge)
		* CFrame.Angles(0, 0, flap)
	rig.wingR.CFrame = base
		* CFrame.new(look.WingOffsetX + tell * 0.18, look.WingOffsetY, look.WingOffsetZ - lunge)
		* CFrame.Angles(0, 0, -flap)
	for i, eye in rig.eyes do
		local side = if i == 1 then -1 else 1
		eye.CFrame = base * CFrame.new(side * look.EyeOffsetX, look.EyeOffsetY, look.EyeOffsetZ - lunge - hurt * 0.04)
	end
	if charging ~= enemy.charging then
		enemy.charging = charging
		local c = if charging then look.ChargeColor else look.EyeColor
		local eyeColor = Color3.new(c[1], c[2], c[3])
		for _, eye in rig.eyes do
			eye.Color = eyeColor
		end
	end
end

local function poseEnemy(room: Room, enemy: Enemy, targetPos: Vector3)
	if enemy.kind == "Moth" then
		poseMoth(room, enemy, targetPos)
	else
		poseSilt(room, enemy, targetPos)
	end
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

-- Death collapse: the body tips, sinks through the floor and fades, then is destroyed.
local function updateDying(room: Room, dt: number)
	for i = #room.dying, 1, -1 do
		local dying = room.dying[i]
		dying.elapsed += dt
		local look = dying.look
		local p = math.clamp(dying.elapsed / look.DeathSeconds, 0, 1)
		local fallT = math.clamp(p / 0.55, 0, 1)
		local fall = 1 - (1 - fallT) ^ 2
		local sinkT = math.clamp((p - 0.35) / 0.65, 0, 1)
		local sink = sinkT * sinkT * look.DeathSink
		local cf = dying.base
			* CFrame.new(0, -sink, 0.12 * fall)
			* CFrame.Angles(-look.DeathFall * fall, 0, math.sin(dying.seed) * 0.18 * fall)
		dying.rig.model:PivotTo(cf)
		local alpha = math.clamp((p - 0.7) / 0.3, 0, 1)
		for _, part in dying.rig.parts do
			part.Transparency = alpha
		end
		if p >= 1 then
			dying.rig.model:Destroy()
			table.remove(room.dying, i)
		end
	end
end

local function updateEnemies(room: Room, dt: number)
	for i = #room.enemies, 1, -1 do
		local enemy = room.enemies[i]
		if enemy == nil then
			continue
		end
		local edef = enemyDefFor(room.def, enemy.kind)
		-- Loam moves slow and breathes heavy; Moth beats its wings fast.
		local bobRate = if enemy.kind == "Loam" then 2.4 elseif enemy.kind == "Moth" then 9 else 3.5
		enemy.bob += dt * bobRate
		if enemy.hurtLeft > 0 then
			enemy.hurtLeft = math.max(0, enemy.hurtLeft - dt)
		end
		if enemy.snuffLock ~= nil and enemy.snuffLock > 0 then
			enemy.snuffLock = math.max(0, enemy.snuffLock - dt)
		end
		local target, targetPos = nearestMember(room, enemy.pos)
		if target == nil or targetPos == nil then
			continue
		end
		-- Round 105: Soot hunts the nearest lit Wick Post and snuffs it. With
		-- no lit post it falls through to the normal Silt chase.
		if
			room.trialId == "trial-three"
			and enemy.kind == "Soot"
			and enemy.stunLeft <= 0
			and enemy.state ~= "Windup"
			and (enemy.snuffLock == nil or enemy.snuffLock <= 0)
		then
			local postIndex, postPos = nearestLitPost(room, enemy.pos)
			if postIndex ~= nil and postPos ~= nil then
				enemy.attackCooldown = 0
				moveEnemy(room, enemy, Vector3.new(postPos.X, 0, postPos.Z), dt, edef.Speed)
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
				poseEnemy(room, enemy, postPos)
				continue
			end
		end
		if enemy.stunLeft > 0 then
			enemy.stunLeft -= dt
			enemy.state = "Walk"
			enemy.windupLeft = 0
		elseif enemy.state == "Windup" then
			enemy.windupLeft -= dt
			if enemy.windupLeft <= 0 then
				local sameZone = if room.trialId == "trial-one"
						or room.trialId == "trial-three"
						or room.twoRework
					then true
					else insideCarriage(room, enemy.pos) == insideCarriage(room, targetPos)
				if
					sameZone
					and target.player.Parent == Players
					and flatDistance(enemy.pos, targetPos) <= edef.AttackRange * 1.5
				then
					local now = os.clock()
					if TrialLogic.dodgeInvulnerable(target.dodgeStart, now) then
						-- Round 48: the dodge window took the hit. No damage, no push.
						setEvent(target, TrialData.Events.Graze)
						target.dirty = true
					elseif not TrialLogic.hurtRecovering(target.hurtUntil, now) then
						damageBearer(target, edef.Damage, enemy.kind, enemy.pos)
					end
				end
				enemy.state = "Walk"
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
			moveEnemy(room, enemy, aim, dt, edef.Speed)
			local sameZone = if room.trialId == "trial-one"
					or room.trialId == "trial-three"
					or room.twoRework
				then true
				else insideCarriage(room, enemy.pos) == insideCarriage(room, targetPos)
			if sameZone and enemy.attackCooldown <= 0 and flatDistance(enemy.pos, targetPos) <= edef.AttackRange then
				enemy.state = "Windup"
				enemy.windupLeft = edef.Windup
			end
		end
		poseEnemy(room, enemy, targetPos)
	end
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
	S.poseSilt = poseSilt
	S.poseMoth = poseMoth
	S.poseEnemy = poseEnemy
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
	setEvent = S.setEvent
	setFor = S.setFor
end

return EnemyBrain
