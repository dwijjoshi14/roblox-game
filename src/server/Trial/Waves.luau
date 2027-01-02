--!strict
--[[
	Waves.luau (server/Trial)
	Moved from Services/TrialService.luau. Same functions, same order.
]]
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local TrialData = require(Shared:WaitForChild("TrialData"))
local TrialLogic = require(Shared:WaitForChild("TrialLogic"))
local TrialCold = require(Shared:WaitForChild("TrialCold"))
local TrialThreeRules = require(Shared:WaitForChild("TrialThreeRules"))
local TrialTwoRules = require(Shared:WaitForChild("TrialTwoRunRules"))
local FlowService = require(script.Parent.Parent:WaitForChild("Services"):WaitForChild("FlowService"))
local TrialSet = require(script.Parent.Parent:WaitForChild("TrialSet"))
local TrialTwoRun = require(script.Parent.Parent:WaitForChild("TrialTwoRun"))

local Hub = require(script.Parent:WaitForChild("Hub"))
local Boss: any = Hub.bossApi
type SpawnItem = Hub.SpawnItem
type Trial = Hub.Trial
type Room = Hub.Room

local rooms = Hub.rooms
local SPAN_GOLD = Hub.SPAN_GOLD
local clearRoom: any = nil
local damageBearer: any = nil
local emitMotes: any = nil
local failMember: any = nil
local keepInside: any = nil
local memberCount: any = nil
local memberList: any = nil
local mirrorHealth: any = nil
local releaseSet: any = nil
local removeEnemyAt: any = nil
local resetWicks: any = nil
local roomDirty: any = nil
local roomEvent: any = nil
local roomSay: any = nil
local rootOf: any = nil
local say: any = nil
local seatCount: any = nil
local setFor: any = nil
local shrinkHearth: any = nil
local spanTick: any = nil
local spawnEnemy: any = nil
local teleportToSpawn: any = nil
local updateEnemies: any = nil
local wickPostList: any = nil

-- Spawn sides per Trial Two wave.
local WAVE_POINTS: { [number]: { string } } = {
	[1] = { "CarriageFront", "CarriageFront" },
	[2] = { "CarriageFront", "PlatformRight", "CarriageRear" },
	[3] = { "CarriageFront", "PlatformLeft", "PlatformRight" },
}

local function clearEnemies(room: Room)
	for _, enemy in room.enemies do
		enemy.rig.model:Destroy()
	end
	room.enemies = {}
	for _, dying in room.dying do
		dying.rig.model:Destroy()
	end
	room.dying = {}
	room.giftDust = {}
end

-- Clear the room's enemies when its last member has gone. Named clearSilt so
-- the old leaving rule reads the same for tests and checklists.
local function clearSilt(trial: Trial)
	local room = trial.room
	if room == nil then
		return
	end
	-- Round 51: simulated seats keep a room open in Studio tests. In live play
	-- extraSeats is 0, so this is memberCount.
	if seatCount(room) > 0 then
		return
	end
	clearEnemies(room)
	rooms[room.id] = nil
	releaseSet(room.id)
end

local function aliveInWave(room: Room, wave: number): number
	local count = 0
	for _, enemy in room.enemies do
		if enemy.wave == wave then
			count += 1
		end
	end
	return count
end

-- Trial One waves carry a base list and an extra pool: two extra enemies per extra
-- Bearer (TrialData.ExtraPerBearer). Round 51: Trial Two waves use the shared
-- list in TrialData.trialTwoWaveList, which adds two Silt per extra Bearer from
-- that wave's Silt-only pool.
local function waveSpawnList(room: Room, wave: number): { SpawnItem }
	local waveDef = room.def.Waves[wave]
	local items: { SpawnItem } = {}
	if waveDef == nil then
		return items
	end
	if room.trialId == "trial-two" then
		return TrialData.trialTwoWaveList(wave, seatCount(room))
	end
	if waveDef.spawn then
		for _, entry in waveDef.spawn do
			table.insert(items, { kind = entry.kind, point = entry.point })
		end
		local extraCount = TrialData.ExtraPerBearer * math.max(0, memberCount(room) - 1)
		if waveDef.extra and extraCount > 0 then
			for i = 1, extraCount do
				local entry = waveDef.extra[((i - 1) % #waveDef.extra) + 1]
				table.insert(items, { kind = entry.kind, point = entry.point })
			end
		end
		return items
	end
	local points = WAVE_POINTS[wave] or WAVE_POINTS[3]
	for i = 1, waveDef.count do
		local slot = ((i - 1) % #points) + 1
		table.insert(items, { kind = "Silt", point = points[slot] })
	end
	return items
end

-- Round 50: the 150 s break. Collision drops on the span and the near deck
-- (the client tweens their transparency over 0.4 s when the clock crosses the
-- same mark), near-side enemies leave without a kill burst or a wave-clear
-- line, and every Bearer still off the far deck moves up to the far deck.
-- Round 53: a Bearer still on the near deck or in the bay takes the bite
-- (BiteDamage, 15) through damageBearer first; a Bearer the bite drops to 0
-- fails here through the normal fail path (failMember). Bearers on the far
-- deck take no damage. Every living Bearer then moves to the far-deck spawn
-- slot for its slot, in slot order. Runs once; nothing per frame.
local function breakDeck(room: Room, set: TrialSet.Handles)
	room.broken = true
	-- Round 52: the Even Span rule ends with the span at 150 s.
	room.spanFlicker = 0
	room.spanLit = false
	room.spanCount = 0
	room.spanShadows = 0
	room.spanState = "none"
	room.allySpan = 0
	local span = set.evenSpan
	span.Color = SPAN_GOLD
	-- Round 53: near-side enemies fall first, quietly, so no corpse sits on the
	-- near deck. Off the span the near deck and the bay share x < 13.
	local nearX = set.farBounds.minX
	for i = #room.enemies, 1, -1 do
		local enemy = room.enemies[i]
		if enemy ~= nil and enemy.pos.X < nearX then
			removeEnemyAt(room, i, false)
		end
	end
	-- Round 53: the bite. A Bearer still on the near deck or in the bay takes
	-- 15; at 0 damageBearer runs failMember and the seat leaves the room.
	local bite = room.def.Break.BiteDamage
	for _, member in memberList(room) do
		local root = rootOf(member.player)
		if member.phase == "Active" and (root == nil or root.Position.X < nearX) then
			damageBearer(member, bite, nil, nil)
		end
	end
	-- Every living Bearer moves to the far-deck spawn for its slot, in slot
	-- order, before collision drops. Any bite knockback is dropped: the
	-- teleport is the whole move.
	local farSpawn = set.farSpawn
	for slot = 0, TrialData.MaxPlayers - 1 do
		for _, member in memberList(room) do
			if member.slot == slot and member.phase == "Active" then
				local spawn = set.farSpawns[slot + 1] or farSpawn
				member.spawn = spawn
				member.move = nil
				teleportToSpawn(member.player, spawn)
				member.dirty = true
			end
		end
	end
	for _, part in set.nearParts do
		part.CanCollide = false
	end
	for wave = 1, #room.def.Waves do
		local pending = room.pending[wave]
		if pending ~= nil then
			table.clear(pending)
		end
		if room.spawned[wave] > 0 and aliveInWave(room, wave) == 0 then
			room.waveCleared[wave] = true
		end
	end
	-- Round 55: dust kicked up off the near deck as it drops away, from the
	-- shared ash emitter. The client adds the slow dust puffs and the settling
	-- gold deck light.
	emitMotes(set, Vector3.new(set.farBounds.minX - 7, 0.5, 7), TrialData.Fx.Break.DustMotes)
	roomDirty(room)
end

-- Round 52: defined below with the flare helpers. fireFlare is shared by
-- manual flares and the Even Span rule; spanTick runs once per tick in 85..150 s.

-- Round 106: Trial Two burning-platform run tick. The fire front moves at a
-- steady speed, floor panels warn then drop behind it, enemy groups wait ahead,
-- and reaching the front door clears the room. Fail is fire, fall, or enemy.
local function activeTickTwoRun(room: Room, dt: number)
	if room.phase ~= "Active" then
		return
	end
	local def = room.def
	local set = setFor(room)
	local o = set.origin.Position
	room.elapsed = TrialLogic.heldElapsed(room.elapsed, dt, room.paused)
	local fireX = TrialTwoRules.fireXAt(room.elapsed)
	room.runFireX = fireX
	TrialTwoRun.setFire(set, fireX)

	-- Floor panels: warn, then drop as the fire reaches each near edge.
	for i = 1, TrialTwoRules.PANEL_COUNT do
		local dropAt = TrialTwoRules.panelDropAt(i)
		local warnAt = TrialTwoRules.panelWarnAt(i)
		if not room.panelWarned[i] and room.elapsed >= warnAt then
			room.panelWarned[i] = true
			TrialTwoRun.warnPanel(set, i)
			print(
				`[TrialTwo] panel {i} warning elapsed={string.format("%.1f", room.elapsed)} dropAt={string.format(
					"%.2f",
					dropAt
				)} lead={string.format("%.2f", TrialTwoRules.PANEL_LEAD_SECONDS)}`
			)
		end
		-- Round 120 TRL-02: short shudder on the warned panel before it drops.
		local shudderAt = dropAt - TrialTwoRules.PANEL_SHUDDER_SECONDS
		if not room.panelDropped[i] and room.elapsed >= shudderAt and room.elapsed < dropAt then
			local phase = (room.elapsed - shudderAt) / math.max(0.001, TrialTwoRules.PANEL_SHUDDER_SECONDS)
			TrialTwoRun.shudderPanel(set, i, phase)
		end
		if not room.panelDropped[i] and room.elapsed >= dropAt then
			room.panelDropped[i] = true
			TrialTwoRun.dropPanel(set, i)
			print(`[TrialTwo] panel {i} dropped elapsed={string.format("%.1f", room.elapsed)}`)
		end
	end

	-- The fire burns any enemy it passes so the alive cap keeps moving forward.
	for i = #room.enemies, 1, -1 do
		local enemy = room.enemies[i]
		if enemy ~= nil and enemy.pos.X - o.X <= fireX then
			removeEnemyAt(room, i, false)
		end
	end

	-- Round 135: a group is cleared once all 3 of its enemies spawned and fell.
	-- The exit door opens only when all four groups are cleared.
	local clearedGroups = 0
	for g = 1, #TrialTwoRules.GROUPS do
		if
			not room.runGroupCleared[g]
			and room.runGroups[g]
			and (room.runGroupSpawned[g] or 0) >= #TrialTwoRules.GROUPS[g].spawn
			and (room.runGroupAlive[g] or 0) <= 0
		then
			room.runGroupCleared[g] = true
			print(
				`[TrialTwo] group {g} cleared elapsed={string.format("%.1f", room.elapsed)} spawned={room.runGroupSpawned[g]}`
			)
		end
		if room.runGroupCleared[g] then
			clearedGroups += 1
		end
	end
	local doorOpen = TrialTwoRules.doorOpen(clearedGroups)
	if clearedGroups ~= room.runGroupsCleared or room.runDoorOpen ~= doorOpen then
		room.runGroupsCleared = clearedGroups
		room.runDoorOpen = doorOpen
		TrialTwoRun.setDoor(set, doorOpen, TrialTwoRules.doorGroupsLeft(clearedGroups))
		roomDirty(room)
		print(
			`[TrialTwo] door groupsCleared={clearedGroups} left={TrialTwoRules.doorGroupsLeft(clearedGroups)} open={tostring(
				doorOpen
			)} elapsed={string.format("%.1f", room.elapsed)}`
		)
	end

	-- Fall, fire contact, and the furthest active Bearer for group triggers.
	local progressX = -math.huge
	for _, member in memberList(room) do
		if member.phase == "Active" then
			local root = rootOf(member.player)
			if root then
				local p = root.Position
				local lx, ly = p.X - o.X, p.Y - o.Y
				if ly < -6 then
					print(
						`[TrialTwo] fall kill elapsed={string.format("%.1f", room.elapsed)} x={string.format("%.1f", lx)} y={string.format(
							"%.1f",
							ly
						)}`
					)
					teleportToSpawn(member.player, member.spawn)
					failMember(member, def.Lines.Fall)
				elseif lx <= fireX + TrialTwoRules.FIRE_CATCH_MARGIN then
					print(
						`[TrialTwo] fire kill elapsed={string.format("%.1f", room.elapsed)} x={string.format("%.1f", lx)} fireX={string.format(
							"%.1f",
							fireX
						)}`
					)
					failMember(member, def.Lines.Fire)
				elseif ly <= TrialTwoRules.DOOR_CLEAR_MAX_Y and lx > progressX then
					progressX = lx
				end
			end
		end
	end
	if memberCount(room) == 0 or room.phase ~= "Active" then
		return
	end

	-- Clear when the exit gate is open and every active Bearer is at the door.
	if room.runDoorOpen and progressX >= TrialTwoRules.DOOR_X then
		local allAtDoor = true
		for _, member in memberList(room) do
			if member.phase == "Active" then
				local root = rootOf(member.player)
				if
					root == nil
					or root.Position.X - o.X < TrialTwoRules.DOOR_X
					or root.Position.Y - o.Y > TrialTwoRules.DOOR_CLEAR_MAX_Y
				then
					allAtDoor = false
				end
			end
		end
		if allAtDoor then
			print(
				`[TrialTwo] door reached elapsed={string.format("%.1f", room.elapsed)} x={string.format(
					"%.1f",
					progressX
				)}`
			)
			clearRoom(room)
			return
		end
	end

	-- Enemy groups open as the Bearer moves down the platform.
	if progressX == -math.huge then
		progressX = TrialTwoRules.START_X
	end
	for g = 1, #TrialTwoRules.GROUPS do
		if not room.runGroups[g] and progressX >= TrialTwoRules.GROUPS[g].triggerX then
			room.runGroups[g] = true
			for _, item in TrialTwoRules.GROUPS[g].spawn do
				table.insert(room.pending[1], { kind = item.kind, point = item.point, group = g })
			end
			print(
				`[TrialTwo] group {g} open elapsed={string.format("%.1f", room.elapsed)} x={string.format(
					"%.1f",
					progressX
				)}`
			)
		end
	end
	while #room.pending[1] > 0 and #room.enemies < TrialTwoRules.ALIVE_CAP do
		local item = table.remove(room.pending[1], 1)
		if item then
			spawnEnemy(room, 1, item.kind, item.point, false, item.group)
			local group = item.group
			if group ~= nil then
				room.runGroupSpawned[group] = (room.runGroupSpawned[group] or 0) + 1
				room.runGroupAlive[group] = (room.runGroupAlive[group] or 0) + 1
			end
			room.spawned[1] += 1
			roomDirty(room)
		end
	end
	updateEnemies(room, dt)
end

local function activeTick(room: Room, dt: number)
	if room.phase ~= "Active" then
		return
	end
	if room.trialId == "trial-two" and room.twoRework then
		activeTickTwoRun(room, dt)
		return
	end
	if room.trialId == "trial-three" then
		-- Round 105: full run. Clock, waves, Soot, Night Bell, Cold, clear.
		local def = room.def
		local set = setFor(room)
		local o = set.origin.Position
		local function outOfBounds(p: Vector3): boolean
			local lx, ly, lz = p.X - o.X, p.Y - o.Y, p.Z - o.Z
			return ly < -12 or lx < -21.4 or lx > 21.4 or lz < -21.4 or lz > 21.4 or ly > 12
		end
		room.elapsed = TrialLogic.heldElapsed(room.elapsed, dt, room.paused)
		for _, member in memberList(room) do
			local root = rootOf(member.player)
			if root then
				if outOfBounds(root.Position) then
					teleportToSpawn(member.player, member.spawn)
				end
			end
		end
		-- Night Bell at 170: Hearth halves, every Wick Post goes cold.
		if not room.hearthHalf and room.elapsed >= TrialThreeRules.NIGHT_BELL_AT then
			room.hearthHalf = true
			shrinkHearth(set)
			for i = 1, 4 do
				room.wickLit[i] = false
			end
			resetWicks(set)
			roomEvent(room, TrialData.Events.NightBell)
			roomSay(room, def.Lines.Wave3)
			print(
				`[TrialThree] Night Bell at elapsed={string.format("%.1f", room.elapsed)} hearth=4x4 wicks=0 server={os.time()}`
			)
			roomDirty(room)
		end
		-- Cold tick with the current Hearth size.
		local posts = wickPostList(room, set)
		local localPosts: { TrialCold.Post } = {}
		for i, post in posts do
			localPosts[i] = { x = post.x - o.X, z = post.z - o.Z, lit = post.lit }
		end
		local safeDt = if room.paused then 0 else dt
		for _, member in memberList(room) do
			local root = rootOf(member.player)
			if root then
				local p = root.Position
				if outOfBounds(p) then
					teleportToSpawn(member.player, member.spawn)
					p = member.spawn.Position
				end
				local lit = TrialCold.isLit(p.X - o.X, p.Z - o.Z, localPosts, room.hearthHalf)
				local before = member.coldGrace
				local nextGrace, damage = TrialCold.step(before, lit, safeDt)
				member.coldGrace = nextGrace
				if not lit and before <= 0 and nextGrace > 0 then
					say(member, "The cold is in your coat.")
				end
				if nextGrace ~= before then
					member.dirty = true
				end
				if damage > 0 and member.phase == "Active" then
					-- One decimal so the HP label stays clean; death at zero.
					member.health = math.max(0, math.floor((member.health - damage) * 10 + 0.5) / 10)
					mirrorHealth(member.player, member.health)
					member.dirty = true
					if member.health <= 0 then
						failMember(member, room.def.Lines.Fall)
					end
				end
			end
		end
		-- Waves start at the four times in the plan.
		while room.nextWave <= #def.Waves do
			local waveDef = def.Waves[room.nextWave]
			if room.elapsed < waveDef.at then
				break
			end
			local wave = room.nextWave
			room.pending[wave] = waveSpawnList(room, wave)
			room.nextWave += 1
			room.wave = wave
			print(
				`[TrialThree] wave {wave} start elapsed={string.format("%.1f", room.elapsed)} server={os.time()} pending={#room.pending[wave]}`
			)
			roomEvent(room, TrialData.Events.Wave)
			roomSay(room, def.Lines[`Wave{wave}`] or waveDef.name)
		end
		-- Spawn up to the alive cap 6 (Trial Three) until 4:30. Once the
		-- Conductor takes the floor at 4:10, no more wave enemies spawn.
		if room.elapsed < TrialThreeRules.SPAWN_STOP_AT and room.boss == nil then
			for wave = 1, #def.Waves do
				local pending = room.pending[wave]
				while #pending > 0 do
					local open = TrialLogic.spawnAllowed(#pending, #room.enemies, TrialThreeRules.ALIVE_CAP)
					if open <= 0 then
						break
					end
					for _ = 1, open do
						if #pending == 0 then
							break
						end
						local item = table.remove(pending, 1)
						if item then
							spawnEnemy(room, wave, item.kind, item.point, false)
							room.spawned[wave] += 1
							roomDirty(room)
						end
					end
				end
			end
		end
		for wave = 1, #def.Waves do
			if
				not room.waveCleared[wave]
				and #room.pending[wave] == 0
				and room.spawned[wave] > 0
				and aliveInWave(room, wave) == 0
			then
				room.waveCleared[wave] = true
				roomEvent(room, TrialData.Events.WaveClear)
				roomSay(room, def.Lines.WaveClear)
			end
		end
		if not room.finalWarned and room.boss == nil and room.elapsed >= TrialThreeRules.FINAL_WARNING_AT then
			room.finalWarned = true
			print(
				`[TrialThree] final warning at elapsed={string.format("%.1f", room.elapsed)} spawns=stop server={os.time()}`
			)
			roomEvent(room, TrialData.Events.FinalWarning)
			roomSay(room, def.Lines.FinalWarning)
		end
		-- Round 126 BOS-01: the clock no longer clears Trial Three. The
		-- Conductor takes the floor at 4:10 and only his fall calls clearRoom.
		Boss.tick(room, dt)
		if room.phase ~= "Active" then
			return
		end
		updateEnemies(room, dt)
		return
	end
	local def = room.def
	room.elapsed = TrialLogic.heldElapsed(room.elapsed, dt, room.paused)
	local set = setFor(room)
	local o = set.origin.Position

	if room.trialId == "trial-one" then
		keepInside(room, set)
	else
		-- Trial Two: falling off the platform fails that Bearer.
		-- Round 45: the platform also has walls on the server. Clear pays on
		-- the clock, so a Bearer who teleports or flies off the arena where no
		-- enemy can reach them is set back on their spawn mark, the same
		-- safety net Trial One has always had. Bounds mirror the enemy clamp
		-- (X -27..27, Z -13..18) with room for the platform edge and carriage.
		for _, member in memberList(room) do
			local root = rootOf(member.player)
			if root then
				local p = root.Position
				local lx, ly, lz = p.X - o.X, p.Y - o.Y, p.Z - o.Z
				if ly < -12 then
					teleportToSpawn(member.player, member.spawn)
					failMember(member, def.Lines.Fall)
				elseif lx < -33 or lx > 33 or lz < -16 or lz > 21 or ly > 16 then
					teleportToSpawn(member.player, member.spawn)
				end
			end
		end
		if room.phase ~= "Active" then
			return
		end
	end

	-- Round 50: deck staging on the Long Platform. At 85 s the gap opens: the
	-- span turns gold Neon and stays collidable. At 150 s the span and the near
	-- deck drop collision, Bearers off the far deck move up, and near-side
	-- enemies leave quietly. Waves 3 and 4 spawn on the far deck.
	if room.trialId == "trial-two" then
		local gap = def.Gap
		if not room.gapOpen and room.elapsed >= gap.OpenAt then
			room.gapOpen = true
			local span = set.evenSpan
			span.Color = SPAN_GOLD
			span.Material = Enum.Material.Neon
			span.Reflectance = 0
			span.CanCollide = true
			roomDirty(room)
		end
		if not room.broken and room.elapsed >= gap.BreakAt then
			breakDeck(room, set)
			-- Round 53: the bite can fail the last Bearer in the room. failMember
			-- has closed the room; there is nobody left to tick.
			if memberCount(room) == 0 then
				return
			end
		end
		-- Round 52: Even Span rule, once per tick from 85 s to 150 s.
		if room.gapOpen and room.elapsed < gap.BreakAt then
			spanTick(room, if room.paused then 0 else dt, set)
		end
	end

	-- Wave starts at the times in the trial's own wave table.
	while room.nextWave <= #def.Waves do
		local waveDef = def.Waves[room.nextWave]
		if room.elapsed < waveDef.at then
			break
		end
		local wave = room.nextWave
		room.pending[wave] = waveSpawnList(room, wave)
		room.nextWave += 1
		room.wave = wave
		-- Wave 3 of Trial One is the close call: warning chime, then the heavy step.
		-- Round 53: Wave 3 of Trial Two is the hidden trial. Its event draws the
		-- HIDDEN TRIAL // THE WARDEN BELOW banner; the Wave 3 line goes to the toast.
		local eventName = if waveDef.hidden == true
			then TrialData.Events.Hidden
			elseif waveDef.closeCall then TrialData.Events.CloseCall
			else TrialData.Events.Wave
		roomEvent(room, eventName)
		roomSay(room, def.Lines[`Wave{wave}`] or waveDef.name)
	end

	-- Spawn as many as the alive cap allows; the rest wait for room.
	for wave = 1, #def.Waves do
		local pending = room.pending[wave]
		while #pending > 0 do
			local open = TrialLogic.spawnAllowed(#pending, #room.enemies)
			if open <= 0 then
				break
			end
			for _ = 1, open do
				if #pending == 0 then
					break
				end
				local item = table.remove(pending, 1)
				if item then
					spawnEnemy(room, wave, item.kind, item.point, item.warden == true)
					room.spawned[wave] += 1
					roomDirty(room)
				end
			end
		end
	end

	-- Wave clear: every enemy of that wave is gone. Autosave Trial One beats.
	for wave = 1, #def.Waves do
		if
			not room.waveCleared[wave]
			and #room.pending[wave] == 0
			and room.spawned[wave] > 0
			and aliveInWave(room, wave) == 0
		then
			room.waveCleared[wave] = true
			local beat = TrialLogic.waveBeat(wave)
			if beat and room.trialId == "trial-one" then
				for _, member in memberList(room) do
					local memberPlayer = member.player
					task.spawn(function()
						FlowService.autosave(memberPlayer, beat)
					end)
				end
			end
			roomEvent(room, TrialData.Events.WaveClear)
			roomSay(room, def.Lines.WaveClear)
		end
	end

	-- Final 30 seconds: warn once. Wave 4 lands inside the warning window.
	if not room.finalWarned and TrialLogic.inFinalStretchFor(def, room.elapsed) then
		room.finalWarned = true
		roomEvent(room, TrialData.Events.FinalWarning)
		roomSay(room, def.Lines.FinalWarning)
	end

	if TrialLogic.isClockOverFor(def, room.elapsed) then
		clearRoom(room)
		return
	end

	updateEnemies(room, dt)
end

local Waves = {}

function Waves.install(S: any)
	S.clearEnemies = clearEnemies
	S.clearSilt = clearSilt
	S.aliveInWave = aliveInWave
	S.waveSpawnList = waveSpawnList
	S.breakDeck = breakDeck
	S.activeTickTwoRun = activeTickTwoRun
	S.activeTick = activeTick
end

function Waves.bind(S: any)
	clearRoom = S.clearRoom
	damageBearer = S.damageBearer
	emitMotes = S.emitMotes
	failMember = S.failMember
	keepInside = S.keepInside
	memberCount = S.memberCount
	memberList = S.memberList
	mirrorHealth = S.mirrorHealth
	releaseSet = S.releaseSet
	removeEnemyAt = S.removeEnemyAt
	resetWicks = S.resetWicks
	roomDirty = S.roomDirty
	roomEvent = S.roomEvent
	roomSay = S.roomSay
	rootOf = S.rootOf
	say = S.say
	seatCount = S.seatCount
	setFor = S.setFor
	shrinkHearth = S.shrinkHearth
	spanTick = S.spanTick
	spawnEnemy = S.spawnEnemy
	teleportToSpawn = S.teleportToSpawn
	updateEnemies = S.updateEnemies
	wickPostList = S.wickPostList
end

return Waves
