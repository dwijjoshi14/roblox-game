--!strict
--[[
	DevCommands.luau (server/Trial)
	Moved from Services/TrialService.luau. Same functions, same order.
]]
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GiftData = require(Shared:WaitForChild("GiftData"))
local TrialData = require(Shared:WaitForChild("TrialData"))
local TrialCold = require(Shared:WaitForChild("TrialCold"))
local TrialTwoRules = require(Shared:WaitForChild("TrialTwoRunRules"))
local TrialThreeRules = require(Shared:WaitForChild("TrialThreeRules"))
local TrialTwoRun = require(script.Parent.Parent:WaitForChild("TrialTwoRun"))
local DevShared = require(Shared:WaitForChild("DevHook"))
local DevHook = require(script.Parent.Parent:WaitForChild("DevHook"))

local Hub = require(script.Parent:WaitForChild("Hub"))
type Room = Hub.Room

local rooms = Hub.rooms
local trials = Hub.trials
local bossDevSetHp: any = nil
local bossEnter: any = nil
local clearEnemies: any = nil
local detachMember: any = nil
local insideSpan: any = nil
local memberCount: any = nil
local memberList: any = nil
local mirrorHealth: any = nil
local onAction: any = nil
local releaseSet: any = nil
local roomDirty: any = nil
local setFor: any = nil
local rootOf: any = nil
local seatCount: any = nil
local send: any = nil
local spawnEnemy: any = nil
local startTrial: any = nil
local trialThreeOpen: any = nil
local trialTwoReworkOpen: any = nil
local wickPostList: any = nil

-- Studio test hook: move the active room clock to a planned wave position.
local function applyWavePlan(room: Room, plan: DevShared.WavePlan)
	clearEnemies(room)
	for i = 1, #room.def.Waves do
		room.pending[i] = {}
		room.spawned[i] = 0
		room.waveCleared[i] = i <= plan.skipWaves
	end
	room.elapsed = plan.elapsed
	room.nextWave = plan.nextWave
	room.wave = plan.skipWaves
	room.finalWarned = false
	room.allStanding = true
end

-- Studio only: jump straight to a chosen wave of the active trial. The next tick
-- starts that wave with its normal banner and effects. No balance number changes.
local function _devJumpWave(player: Player, wave: number): (boolean, string)
	if not DevHook.enabled() then
		return false, "dev hook is off"
	end
	local trial = trials[player]
	if trial == nil or trial.phase ~= "Active" or trial.room == nil then
		return false, "no active trial"
	end
	local room = trial.room
	if room.phase ~= "Active" then
		return false, "room is not active"
	end
	local plan = DevShared.waveJump(room.def.Waves, wave)
	if plan == nil then
		return false, "no such wave"
	end
	applyWavePlan(room, plan)
	for _, member in memberList(room) do
		member.health = member.maxHealth
		mirrorHealth(member.player, member.health)
		member.dirty = true
	end
	return true, `wave {wave} next tick`
end

-- Studio only: run the clock to its end so the next tick writes the clear card.
local function _devClear(player: Player): (boolean, string)
	if not DevHook.enabled() then
		return false, "dev hook is off"
	end
	local trial = trials[player]
	if trial == nil or trial.phase ~= "Active" or trial.room == nil then
		return false, "no active trial"
	end
	local room = trial.room
	if room.phase ~= "Active" then
		return false, "room is not active"
	end
	-- Round 126 BOS-01: Trial Three clears only when the Conductor falls.
	if trial.trialId == "trial-three" then
		if room.boss == nil then
			bossEnter(room)
		end
		bossDevSetHp(room, 0)
		return true, "boss down"
	end
	local plan = DevShared.clearJump(room.def.Clock.Seconds, #room.def.Waves)
	if plan == nil then
		return false, "no clock"
	end
	applyWavePlan(room, plan)
	return true, "clear next tick"
end

-- Studio only (round 126): jump to the Conductor or read his live phase/HP.
local function _devBoss(player: Player, arg: any): (boolean, string)
	if not DevHook.enabled() then
		return false, "dev hook is off"
	end
	local trial = trials[player]
	if trial == nil or trial.phase ~= "Active" or trial.room == nil then
		return false, "no active trial"
	end
	local room = trial.room
	if trial.trialId ~= "trial-three" then
		return false, "not trial-three"
	end
	if arg == "kill" then
		if room.boss == nil then
			bossEnter(room)
		end
		bossDevSetHp(room, 0)
		return true, "conductor down"
	end
	room.elapsed = math.max(room.elapsed, TrialThreeRules.BOSS_AT)
	return true, "boss enters next tick"
end

local function _devBossHp(player: Player, n: any): (boolean, string)
	if not DevHook.enabled() then
		return false, "dev hook is off"
	end
	local trial = trials[player]
	if trial == nil or trial.phase ~= "Active" or trial.room == nil then
		return false, "no active trial"
	end
	local room = trial.room
	if trial.trialId ~= "trial-three" then
		return false, "not trial-three"
	end
	if room.boss == nil then
		bossEnter(room)
	end
	local hp = math.max(0, math.floor(tonumber(n) or 0))
	bossDevSetHp(room, hp)
	local boss = room.boss
	return true,
		`boss hp={boss.hp}/{boss.maxHp} phase={boss.phase} state={boss.state} seats={boss.seatCount} coatOff={tostring(
			boss.coatOff == true
		)}`
end

-- Studio only: mark the caller as a late join (after the first quarter of the
-- clock) so the +0 clear card can be checked on Trial Two, which is always a
-- fresh solo room and has no real late join. Test session only, no save edit.
local function _devLateJoin(player: Player): (boolean, string)
	if not DevHook.enabled() then
		return false, "dev hook is off"
	end
	local trial = trials[player]
	if trial == nil or trial.phase ~= "Active" or trial.room == nil then
		return false, "no active trial"
	end
	local room = trial.room
	if room.phase ~= "Active" then
		return false, "room is not active"
	end
	trial.joinedAtElapsed = room.def.Clock.Seconds
	return true, "marked late join"
end

-- Studio only (round 52): read the caller's Even Span state for proofs.
local function _devSpan(player: Player): (boolean, string)
	if not DevHook.enabled() then
		return false, "dev hook is off"
	end
	local trial = trials[player]
	if trial == nil or trial.room == nil then
		return false, "no room"
	end
	local room = trial.room
	local rule = room.def.EvenSpan
	local o = room.origin.Position
	local cx, cz = o.X, o.Z
	if rule ~= nil then
		cx, cz = o.X + rule.Center.x, o.Z + rule.Center.z
	end
	local realOnSpan = 0
	local flares = {}
	for _, member in memberList(room) do
		if member.phase == "Active" and rule ~= nil and insideSpan(room, rootOf(member.player), rule) then
			realOnSpan += 1
		end
		table.insert(flares, `s{member.slot + 1}={member.flares}`)
	end
	local stunned, stunMax, near = 0, 0, 999
	for _, enemy in room.enemies do
		if enemy.stunLeft > 0 then
			stunned += 1
			stunMax = math.max(stunMax, enemy.stunLeft)
		end
		local dx, dz = enemy.pos.X - cx, enemy.pos.Z - cz
		near = math.min(near, math.sqrt(dx * dx + dz * dz))
	end
	return true,
		`state={room.spanState} count={room.spanCount} shadows={room.spanShadows} lit={tostring(room.spanLit)} real={realOnSpan} ally={room.allySpan} flicker={string.format(
			"%.1f",
			room.spanFlicker
		)} empty={string.format("%.1f", room.spanEmpty)} tollDue={tostring(room.tollDue)} toll={room.toll} flares=[{table.concat(
			flares,
			" "
		)}] stunned={stunned} stunMax={string.format("%.1f", stunMax)} near={string.format("%.1f", near)}`
end

-- Studio only (round 52): let n simulated allies stand on the span so one client
-- can prove an even count with no second avatar. Never set in live play.
local function _devSpanAlly(player: Player, n: any): (boolean, string)
	if not DevHook.enabled() then
		return false, "dev hook is off"
	end
	local trial = trials[player]
	if trial == nil or trial.phase ~= "Active" or trial.room == nil then
		return false, "no active trial"
	end
	local room = trial.room
	if room.trialId ~= "trial-two" then
		return false, "not trial-two"
	end
	room.allySpan = math.clamp(math.floor(tonumber(n) or 0), 0, 3)
	roomDirty(room)
	return true, `ally {room.allySpan}`
end

-- Studio only (round 51): seat n-1 simulated allies in the caller's room so a
-- single client can check 2, 3 and 4 Bearer rooms: capacity, the pause rule and
-- the two Silt per extra Bearer per wave. Simulated seats have no avatar, no
-- input and no health. Never set in live play.
local function _devSeats(player: Player, n: any): (boolean, string)
	if not DevHook.enabled() then
		return false, "dev hook is off"
	end
	local trial = trials[player]
	if trial == nil or trial.phase ~= "Active" or trial.room == nil then
		return false, "no active trial"
	end
	local want = math.floor(tonumber(n) or 0)
	if want < 1 or want > TrialData.MaxPlayers then
		return false, "seats 1 to 4"
	end
	local room = trial.room
	local real = memberCount(room)
	room.extraSeats = math.clamp(want - real, 0, TrialData.MaxPlayers - real)
	for _, member in memberList(room) do
		send(member.player, member, true)
	end
	return true, `seats {seatCount(room)} extra {room.extraSeats}`
end

-- Studio only (round 51): read the caller's room state for proofs: seats, extra
-- seats, wave, elapsed, broken flag, slot, join time and per wave counts.
local function _devRoom(player: Player): (boolean, string)
	if not DevHook.enabled() then
		return false, "dev hook is off"
	end
	local trial = trials[player]
	if trial == nil or trial.room == nil then
		return false, "no room"
	end
	local room = trial.room
	local waves = {}
	for wave = 1, #room.def.Waves do
		local plan = if room.trialId == "trial-two"
			then #TrialData.trialTwoWaveList(wave, seatCount(room))
			else room.def.Waves[wave].count
		table.insert(waves, `w{wave}={room.spawned[wave]}+{#room.pending[wave]}/{plan}`)
	end
	local root = rootOf(player)
	local rx, rz = -99, -99
	if root ~= nil then
		rx, rz = root.Position.X, root.Position.Z
	end
	return true,
		`seats={seatCount(room)} extra={room.extraSeats} members={memberCount(room)} wave={room.wave} elapsed={math.floor(
			room.elapsed
		)} broken={tostring(room.broken)} slot={trial.slot} joined={math.floor(trial.joinedAtElapsed)} root={string.format(
			"%.1f,%.1f",
			rx,
			rz
		)} [{table.concat(waves, " ")}]`
end

-- Studio only (round 51): re-enter the caller's open Trial Two room through the
-- normal join path (findOpenRoom, makeMember, spawn pick, joinedAtElapsed), as
-- a late joiner does. Seat a simulated ally first (dev seats 2 or more) so the
-- room does not empty and close while the caller is out.
local function _devRejoin(player: Player): (boolean, string)
	if not DevHook.enabled() then
		return false, "dev hook is off"
	end
	local old = trials[player]
	if old == nil or old.trialId ~= "trial-two" or old.room == nil or old.room.phase ~= "Active" then
		return false, "no active trial-two room"
	end
	local room = old.room
	detachMember(old)
	old.phase = "Idle"
	old.closed = true
	old.dirty = true
	send(player, old, true)
	trials[player] = nil
	startTrial(player, "trial-two", false)
	local fresh = trials[player]
	if fresh == nil then
		return false, "rejoin did not start"
	end
	local spawn = fresh.spawn.Position
	return true,
		`same={tostring(fresh.room == room)} slot={fresh.slot} joined={math.floor(fresh.joinedAtElapsed)} broken={tostring(
			fresh.room.broken
		)} spawn={string.format("%.1f,%.1f,%.1f", spawn.X, spawn.Y, spawn.Z)}`
end

-- Studio only (round 53): run the room clock forward to a chosen second (up
-- to the end of the clock) without touching waves, enemies or health. Lets one
-- client reach the 150 s break with wave 2 enemies and a Bearer still present.
local function _devClock(player: Player, n: any): (boolean, string)
	if not DevHook.enabled() then
		return false, "dev hook is off"
	end
	local trial = trials[player]
	if trial == nil or trial.phase ~= "Active" or trial.room == nil then
		return false, "no active trial"
	end
	local room = trial.room
	if room.phase ~= "Active" then
		return false, "room is not active"
	end
	local want = tonumber(n)
	if want == nil then
		return false, "clock needs a number"
	end
	local cap = room.def.Clock.Seconds - 0.1
	room.elapsed = math.max(room.elapsed, math.min(want, cap))
	roomDirty(room)
	return true, `clock {string.format("%.1f", room.elapsed)}`
end

-- Studio only (round 53): set the caller's health (1 to max) for the break bite
-- fail path. Never set in live play.
-- Studio only (round 104): read Cold, wick and flare state for the five cases.
local function _devCold(player: Player): (boolean, string)
	if not DevHook.enabled() then
		return false, "dev hook is off"
	end
	local trial = trials[player]
	if trial == nil or trial.room == nil then
		return false, "no trial"
	end
	local room = trial.room
	local litText = "false"
	if room.trialId == "trial-three" then
		local set = setFor(room)
		local o = room.origin.Position
		local root = rootOf(player)
		if root then
			local posts = wickPostList(room, set)
			local localPosts: { TrialCold.Post } = {}
			for i, post in posts do
				localPosts[i] = { x = post.x - o.X, z = post.z - o.Z, lit = post.lit }
			end
			litText =
				tostring(TrialCold.isLit(root.Position.X - o.X, root.Position.Z - o.Z, localPosts, room.hearthHalf))
		else
			litText = "noroot"
		end
	end
	local wicks = 0
	for _, on in room.wickLit do
		if on then
			wicks += 1
		end
	end
	local elapsed = 0
	if room.trialId == "trial-three" then
		elapsed = room.elapsed
	end
	return true,
		string.format(
			"hp=%.1f cold=%.1f drain=%s lit=%s flares=%d wicks=%d elapsed=%.1f wave=%d alive=%d spawned=%d half=%s",
			trial.health,
			trial.coldGrace,
			tostring(trial.coldGrace > TrialCold.COLD_GRACE),
			litText,
			trial.flares,
			wicks,
			elapsed,
			room.wave,
			#room.enemies,
			room.spawned[1] + room.spawned[2] + room.spawned[3] + room.spawned[4],
			tostring(room.hearthHalf)
		)
end

-- Studio only (round 105): start a fresh Trial Three run after a clear so the
-- proof can show a rerun pays nothing more until it clears again.
local function _devRerunThree(player: Player): (boolean, string)
	if not DevHook.enabled() then
		return false, "dev hook is off"
	end
	if not trialThreeOpen() then
		return false, "trial three dev flag off"
	end
	startTrial(player, "trial-three", false)
	local fresh = trials[player]
	if fresh == nil or fresh.room == nil then
		return false, "rerun did not start"
	end
	return true, `rerun started elapsed={string.format("%.1f", fresh.room.elapsed)} alive={#fresh.room.enemies}`
end

-- Studio only (round 106): read the burning-platform run state for proofs.
local function _devRun(player: Player): (boolean, string)
	if not DevHook.enabled() then
		return false, "dev hook is off"
	end
	local trial = trials[player]
	if trial == nil or trial.room == nil then
		return false, "no trial"
	end
	local room = trial.room
	local root = rootOf(player)
	local o = room.origin.Position
	local x, y = 0, 0
	if root then
		x = root.Position.X - o.X
		y = root.Position.Y - o.Y
	end
	local warned, dropped, groups = 0, 0, 0
	for i = 1, TrialTwoRules.PANEL_COUNT do
		if room.panelWarned[i] then
			warned += 1
		end
		if room.panelDropped[i] then
			dropped += 1
		end
	end
	for g = 1, #TrialTwoRules.GROUPS do
		if room.runGroups[g] then
			groups += 1
		end
	end
	local panel2 = if room.panelDropped[2] then "dropped" elseif room.panelWarned[2] then "warned" else "safe"
	local set = setFor(room)
	local runParts, runLights, runEmitters = TrialTwoRun.counts(set)
	return true,
		string.format(
			"hp=%.1f elapsed=%.1f x=%.1f y=%.1f fireX=%.1f doorX=%.1f warned=%d dropped=%d panel2=%s alive=%d spawned=%d groups=%d swing=%d hitId=%d phase=%s rework=%s runParts=%d runLights=%d runEmitters=%d fireFx=%s",
			trial.health,
			room.elapsed,
			x,
			y,
			room.runFireX,
			TrialTwoRules.DOOR_X,
			warned,
			dropped,
			panel2,
			#room.enemies,
			room.spawned[1],
			groups,
			trial.swing,
			trial.hitId,
			trial.phase,
			tostring(room.twoRework),
			runParts,
			runLights,
			runEmitters,
			if TrialTwoRun.isFxOn(set) then "on" else "off"
		)
end

-- Studio only (round 107): turn the fire look off and on for the phone A/B
-- frame test. Off hides the warm light, smoke, embers, melt line and roar;
-- panels and the fire wall keep moving.
local function _devFireFx(player: Player, arg: any): (boolean, string)
	if not DevHook.enabled() then
		return false, "dev hook is off"
	end
	local trial = trials[player]
	if trial == nil or trial.room == nil or not trial.room.twoRework then
		return false, "no trial two rework room"
	end
	local on = not (arg == "off" or arg == false)
	local ok = TrialTwoRun.setFxEnabled(setFor(trial.room), on)
	return ok, `trial two fire fx {if on then "on" else "off"}`
end

-- Studio only (round 106): start a fresh Trial Two rework room for proofs.
local function _devRerunTwo(player: Player): (boolean, string)
	if not DevHook.enabled() then
		return false, "dev hook is off"
	end
	if not trialTwoReworkOpen() then
		return false, "trial two run flag off"
	end
	-- Studio proof helper: close any live rework room so the next start is fresh.
	local old = trials[player]
	if old ~= nil and old.room ~= nil and old.room.trialId == "trial-two" then
		local oldRoom = old.room
		clearEnemies(oldRoom)
		oldRoom.phase = "Idle"
		rooms[oldRoom.id] = nil
		releaseSet(oldRoom.id)
	end
	startTrial(player, "trial-two", false)
	local fresh = trials[player]
	if fresh == nil or fresh.room == nil then
		return false, "rerun2 did not start"
	end
	return true,
		`rerun2 started elapsed={string.format("%.1f", fresh.room.elapsed)} rework={tostring(fresh.room.twoRework)}`
end

-- Studio only (round 105): spawn one Soot at the nearest gate for the snuff case.
local function _devSoot(player: Player, _arg: any): (boolean, string)
	if not DevHook.enabled() then
		return false, "dev hook is off"
	end
	local trial = trials[player]
	if trial == nil or trial.room == nil or trial.room.phase ~= "Active" then
		return false, "no active trial"
	end
	local room = trial.room
	if room.trialId ~= "trial-three" then
		return false, "trial three only"
	end
	spawnEnemy(room, room.wave, "Soot", "WestGate", false)
	roomDirty(room)
	return true, `soot spawned alive={#room.enemies}`
end

local function _devHealth(player: Player, n: any): (boolean, string)
	if not DevHook.enabled() then
		return false, "dev hook is off"
	end
	local trial = trials[player]
	if trial == nil or trial.phase ~= "Active" then
		return false, "no active trial"
	end
	local want = tonumber(n)
	if want == nil then
		return false, "health needs a number"
	end
	trial.health = math.clamp(math.floor(want), 1, trial.maxHealth)
	mirrorHealth(player, trial.health)
	trial.dirty = true
	return true, `health {trial.health}`
end

-- Studio only (round 123): set the active trial's Patron gift proof state so
-- every gift can be driven without a 40 s Charge farm. Never live.
local function _devGift(player: Player, arg: any): (boolean, string)
	if not DevHook.enabled() then
		return false, "dev hook is off"
	end
	local trial = trials[player]
	if trial == nil or trial.phase ~= "Active" then
		return false, "no active trial"
	end
	if typeof(arg) ~= "table" then
		return false, "gift needs a table"
	end
	local data: any = arg
	if typeof(data.patronPick) == "string" then
		trial.patronPick = GiftData.normalizePick(data.patronPick)
		local active = GiftData.activeFor(trial.patronPick)
		trial.equippedGift = if active ~= nil then active.id else ""
	end
	if typeof(data.charge) == "number" then
		trial.charge = math.clamp(math.floor(data.charge), 0, GiftData.Charge.Max)
	end
	if data.ready == true then
		trial.giftCooldownUntil = 0
		trial.giftUltimateUsed = false
		trial.ultPendingAt = 0
	end
	-- Studio proof helper: keep a marked Red Entry target alive for all 3 repeats.
	if typeof(data.markHp) == "number" and trial.room ~= nil and trial.giftMarkId >= 0 then
		for _, enemy in trial.room.enemies do
			if enemy.id == trial.giftMarkId then
				enemy.hp = math.max(1, math.floor(data.markHp))
				break
			end
		end
	end
	trial.dirty = true
	return true,
		`gift pick={trial.patronPick} equipped={trial.equippedGift} charge={trial.charge} cooldownUntil={string.format(
			"%.2f",
			trial.giftCooldownUntil
		)} ultimateUsed={tostring(trial.giftUltimateUsed)} markId={trial.giftMarkId} markHits={trial.giftMarkHits}`
end

-- Studio only (round 53): read the Warden state for proofs: whether the core
-- cut has fired, the caller's flares and health, and each live enemy with
-- wave, kind, warden flag, position and its body scale against the stock rig.
local function _devWarden(player: Player): (boolean, string)
	if not DevHook.enabled() then
		return false, "dev hook is off"
	end
	local trial = trials[player]
	if trial == nil or trial.room == nil then
		return false, "no room"
	end
	local room = trial.room
	local wardens = 0
	local list = {}
	for _, enemy in room.enemies do
		if enemy.warden then
			wardens += 1
		end
		local stock = if enemy.kind == "Loam" then TrialData.LoamLook.BodySize[1] else TrialData.SiltLook.BodySize[1]
		local ratio = enemy.rig.body.Size.X / stock
		table.insert(
			list,
			`{enemy.kind}{enemy.id}:w{enemy.wave}:{if enemy.warden then "WARDEN" else "-"}:{string.format(
				"%.1f,%.1f",
				enemy.pos.X,
				enemy.pos.Z
			)}:x{string.format("%.2f", ratio)}`
		)
	end
	return true,
		`wave={room.wave} coreCut={tostring(room.coreCutDone)} wardens={wardens} flares={trial.flares} hp={trial.health} enemies=[{table.concat(
			list,
			" "
		)}]`
end

DevHook.register("clock", function(player: Player, n: any): (boolean, string)
	return _devClock(player, n)
end)
DevHook.register("health", function(player: Player, n: any): (boolean, string)
	return _devHealth(player, n)
end)
DevHook.register("cold", function(player: Player, _arg: any): (boolean, string)
	return _devCold(player)
end)
DevHook.register("soot", function(player: Player, arg: any): (boolean, string)
	return _devSoot(player, arg)
end)
DevHook.register("gift", function(player: Player, arg: any): (boolean, string)
	return _devGift(player, arg)
end)
DevHook.register("rerun", function(player: Player, _arg: any): (boolean, string)
	return _devRerunThree(player)
end)
DevHook.register("t2", function(_player: Player, arg: any): (boolean, string)
	if not RunService:IsStudio() then
		return false, "studio only"
	end
	local on = not (arg == "off" or arg == false)
	game:GetService("ServerScriptService"):SetAttribute("MeridianTrialTwoRun", on)
	return true, `trial two run dev flag {if on then "on" else "off"}`
end)
DevHook.register("rerun2", function(player: Player, _arg: any): (boolean, string)
	return _devRerunTwo(player)
end)
DevHook.register("run", function(player: Player, _arg: any): (boolean, string)
	return _devRun(player)
end)
DevHook.register("t2fx", function(player: Player, arg: any): (boolean, string)
	return _devFireFx(player, arg)
end)
DevHook.register("warden", function(player: Player, _arg: any): (boolean, string)
	return _devWarden(player)
end)
DevHook.register("span", function(player: Player, _arg: any): (boolean, string)
	return _devSpan(player)
end)
DevHook.register("spanally", function(player: Player, n: any): (boolean, string)
	return _devSpanAlly(player, n)
end)
DevHook.register("seats", function(player: Player, n: any): (boolean, string)
	return _devSeats(player, n)
end)
DevHook.register("room", function(player: Player, _arg: any): (boolean, string)
	return _devRoom(player)
end)
DevHook.register("rejoin", function(player: Player, _arg: any): (boolean, string)
	return _devRejoin(player)
end)
DevHook.register("late", function(player: Player, _arg: any): (boolean, string)
	return _devLateJoin(player)
end)
DevHook.register("wave", function(player: Player, wave: any): (boolean, string)
	return _devJumpWave(player, if typeof(wave) == "number" then wave else 0)
end)
DevHook.register("clear", function(player: Player, _arg: any): (boolean, string)
	return _devClear(player)
end)
DevHook.register("boss", function(player: Player, arg: any): (boolean, string)
	return _devBoss(player, arg)
end)
DevHook.register("bosshp", function(player: Player, n: any): (boolean, string)
	return _devBossHp(player, n)
end)
DevHook.register("t3", function(_player: Player, arg: any): (boolean, string)
	if not RunService:IsStudio() then
		return false, "studio only"
	end
	local on = arg ~= "off"
	game:GetService("ServerScriptService"):SetAttribute("MeridianTrialThree", on)
	return true, `trial three dev flag {if on then "on" else "off"}`
end)
DevHook.register("leave", function(player: Player, _arg: any): (boolean, string)
	local trial = trials[player]
	if trial == nil then
		return false, "no trial"
	end
	onAction(player, "ReturnToPlatform", nil)
	return true, "returned to platform"
end)

local DevCommands = {}

function DevCommands.install(S: any)
	S.applyWavePlan = applyWavePlan
	S._devJumpWave = _devJumpWave
	S._devClear = _devClear
	S._devLateJoin = _devLateJoin
	S._devSpan = _devSpan
	S._devSpanAlly = _devSpanAlly
	S._devSeats = _devSeats
	S._devRoom = _devRoom
	S._devRejoin = _devRejoin
	S._devClock = _devClock
	S._devCold = _devCold
	S._devRerunThree = _devRerunThree
	S._devRun = _devRun
	S._devFireFx = _devFireFx
	S._devRerunTwo = _devRerunTwo
	S._devSoot = _devSoot
	S._devHealth = _devHealth
	S._devWarden = _devWarden
end

function DevCommands.bind(S: any)
	bossDevSetHp = S.bossDevSetHp
	bossEnter = S.bossEnter
	clearEnemies = S.clearEnemies
	detachMember = S.detachMember
	insideSpan = S.insideSpan
	memberCount = S.memberCount
	memberList = S.memberList
	mirrorHealth = S.mirrorHealth
	onAction = S.onAction
	releaseSet = S.releaseSet
	roomDirty = S.roomDirty
	rootOf = S.rootOf
	seatCount = S.seatCount
	send = S.send
	setFor = S.setFor
	spawnEnemy = S.spawnEnemy
	startTrial = S.startTrial
	trialThreeOpen = S.trialThreeOpen
	trialTwoReworkOpen = S.trialTwoReworkOpen
	wickPostList = S.wickPostList
end

return DevCommands
