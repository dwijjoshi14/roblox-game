--!strict
--[[
	balance_model.luau
	Headless model of Trial One for the balance spec and report. It reads the
	real numbers from TrialData and TrialLogic (enemy health, damage, windup,
	cooldown, speed, attack range, waves, alive cap, baton damage, bandage heal,
	flares, stun, search reach and spots) and runs the same tick as
	TrialService: 0.1 s ticks, waves queued and spawned under the alive cap,
	nearest-Bearer targeting, stun, windup, strike, cooldown and walk.

	Player model: walks to search spots in the calm window, holds about 5 studs
	from the nearest enemy (inside the 6 stud swing reach, outside the 3.0-3.4
	stud attack range), swings the three-hit chain as soon as it opens while an
	enemy is in reach (TrialData.Baton timings, swing 3 double damage), misses
	some swings, flees when an enemy gets too close, dodges incoming strikes
	with TrialData.Dodge travel, i-frames, recovery and cooldown, uses flares
	when it gets rough and bandages when hurt. Profiles cover cautious, average
	(first-timer) and bold solo players, a careless solo player, and weak and
	good four-player rooms.

	Round 116 CMB-02: swings that start inside the server counter window after
	the target's attack began deal counter damage, and hits drain server poise;
	a break cancels the windup and holds the enemy in Stagger for its recovery
	time (no stagger during a boss phase).

	Not modeled: client latency, camera, animation locks, pause, kiosk UI time,
	knockback travel, and other players' bodies. Every random draw is seeded,
	so runs repeat.
--]]

local TrialData = require("../../src/shared/TrialData")
local TrialLogic = require("../../src/shared/TrialLogic")
local TrialTwoRunRules = require("../../src/shared/TrialTwoRunRules")
local TrialThreeRules = require("../../src/shared/TrialThreeRules")
local TrialCold = require("../../src/shared/TrialCold")
local BossData = require("../../src/shared/BossData")
local GiftData = require("../../src/shared/GiftData")

local Balance = {}

export type Rng = { state: number }

export type Profile = {
	name: string,
	hasIron: boolean,
	kioskBandage: boolean,
	-- "all": search every spot in the calm window, "nearest": one spot, "none": skip.
	search: string,
	searchStart: number,
	searchPause: number,
	whiff: number, -- chance a swing at an enemy in reach misses
	dodge: number, -- chance to try a dodge when an enemy strike is about to land
	dodgeLead: number, -- seconds of windup left when the player reacts
	reaction: number, -- seconds between movement decisions
	speed: number, -- studs per second while fighting and searching
	keepAway: number, -- flee when the nearest enemy is closer than this
	attackDist: number, -- close to this distance when no enemy is in reach
	bandageAt: number, -- heal at or below this health (0 never heals)
	flarePolicy: string, -- "smart" or "late"
	strafe: boolean, -- circle rather than stand while swinging
}

export type RunResult = {
	cleared: boolean,
	healthLeft: number,
	hitsTaken: number,
	failTime: number?,
	failWave: number?,
	killedBy: string?,
	flaresUsed: number,
	bandagesUsed: number,
	searches: number,
	swings: number,
	hitsLanded: number,
	kills: number,
	dodges: number,
	grazes: number,
	-- Round 134: Trial Three boss and Last Train counters (0 in Trial One/Two).
	lastTrainCasts: number?,
	lastTrainClamped: number?,
	bossPhaseReached: number?,
}

export type RoomResult = {
	cleared: boolean, -- at least one Bearer standing at 2:00
	allStanding: boolean,
	standing: number,
	avgHealthLeft: number, -- mean health of the Bearers still standing
	avgHitsTaken: number, -- mean hits taken per Bearer
	totalHits: number,
	clearedHits: number, -- hits taken by Bearers who cleared
	clearedHealth: number, -- mean health of the Bearers who cleared
	allFellTime: number?,
	fellTimes: { number? },
	spotTimes: { [string]: number },
	players: { RunResult },
}

-- TrialTrain.points and the TrialService carriage limits. The carriage aisle is
-- z -3.4..3.4 for enemies; Bearers get the same lane here so the model does not
-- rely on standing on the seats.
local POINTS: { [string]: { x: number, z: number } } = {
	FrontDoor = { x = -21.2, z = 0 },
	RearDoor = { x = 21.2, z = 0 },
	VentLeft = { x = -10, z = -3.2 },
	VentRight = { x = 10, z = 3.2 },
	Rack = { x = -17.5, z = -3.2 },
	WindowGapL = { x = -2.5, z = -3.2 },
	WindowGapR = { x = 2.5, z = 3.2 },
}

local PLAYER_MIN_X, PLAYER_MAX_X = -21.5, 21.5
local PLAYER_MIN_Z, PLAYER_MAX_Z = -3.3, 3.3
local ENEMY_MIN_X, ENEMY_MAX_X = -21.2, 21.2
local ENEMY_MIN_Z, ENEMY_MAX_Z = -3.4, 3.4
local SPAWN_X = { -9, -3, 3, 9 }

-- TrialTrain spot positions (search is a flat distance check, reach 10).
local SPOT_XZ: { [string]: { x: number, z: number } } = {
	rack = { x = -12, z = -5.2 },
	seats = { x = 0, z = -4.5 },
	cabinet = { x = 23.3, z = 2.4 },
	bag = { x = 4.2, z = -3.0 },
}

Balance.Profiles = {
	-- Cautious first timer: keeps more space, heals earlier, dodges almost every
	-- strike it can see.
	Cautious = {
		name = "solo cautious",
		hasIron = false,
		kioskBandage = true,
		search = "all",
		searchStart = 1.2,
		searchPause = 0.5,
		whiff = 0.12,
		dodge = 0.95,
		dodgeLead = 0.2,
		reaction = 0.3,
		speed = 15.5,
		keepAway = 4.6,
		attackDist = 5.2,
		bandageAt = 70,
		flarePolicy = "smart",
		strafe = true,
	},
	-- Average first timer: the canonical solo profile for the balance band.
	-- It reacts in the last 0.2 s of a windup and tries a dodge on 10% of
	-- visible strike tells.
	FirstTimer = {
		name = "solo first-timer",
		hasIron = false,
		kioskBandage = true,
		search = "all",
		searchStart = 1.2,
		searchPause = 0.5,
		whiff = 0.16,
		dodge = 0.10,
		dodgeLead = 0.2,
		reaction = 0.35,
		speed = 15.5,
		keepAway = 4.1,
		attackDist = 5.2,
		bandageAt = 55,
		flarePolicy = "smart",
		strafe = false,
	},
	-- Bold first timer: stands closer, heals late and only dodges at the last
	-- tick before a strike lands, on 5% of tells.
	Bold = {
		name = "solo bold",
		hasIron = false,
		kioskBandage = true,
		search = "all",
		searchStart = 1.2,
		searchPause = 0.5,
		whiff = 0.12,
		dodge = 0.05,
		dodgeLead = 0.1,
		reaction = 0.35,
		speed = 15.5,
		keepAway = 3.2,
		attackDist = 5.2,
		bandageAt = 45,
		flarePolicy = "smart",
		strafe = false,
	},
	Careless = {
		name = "solo careless",
		hasIron = false,
		kioskBandage = false,
		search = "none",
		searchStart = 0,
		searchPause = 0,
		whiff = 0.26,
		dodge = 0.10,
		dodgeLead = 0.1,
		reaction = 0.5,
		speed = 14,
		keepAway = 3.2,
		attackDist = 4.2,
		bandageAt = 0,
		flarePolicy = "late",
		strafe = false,
	},
	Weak = {
		name = "four weak",
		hasIron = false,
		kioskBandage = true,
		search = "nearest",
		searchStart = 2.5,
		searchPause = 0.8,
		whiff = 0.24,
		dodge = 0.2,
		dodgeLead = 0.1,
		reaction = 0.5,
		speed = 13,
		keepAway = 3.4,
		attackDist = 4.3,
		bandageAt = 40,
		flarePolicy = "late",
		strafe = false,
	},
	Good = {
		name = "four good",
		hasIron = true,
		kioskBandage = true,
		search = "all",
		searchStart = 0.3,
		searchPause = 0.2,
		whiff = 0.03,
		dodge = 0.5,
		dodgeLead = 0.2,
		reaction = 0.1,
		speed = 16,
		keepAway = 4.9,
		attackDist = 5.5,
		bandageAt = 60,
		flarePolicy = "smart",
		strafe = true,
	},
} :: { [string]: Profile }

local function clamp(value: number, lo: number, hi: number): number
	if value < lo then
		return lo
	elseif value > hi then
		return hi
	end
	return value
end

local function flat(ax: number, az: number, bx: number, bz: number): number
	local dx, dz = ax - bx, az - bz
	return math.sqrt(dx * dx + dz * dz)
end

local function nextRandom(rng: Rng): number
	rng.state = (rng.state * 48271) % 2147483647
	return rng.state / 2147483647
end

local function metaRandom(rng: Rng, lo: number, hi: number): number
	return lo + (hi - lo) * nextRandom(rng)
end

local function newRng(seed: number, slot: number): Rng
	local state = (math.abs(seed) * 7919 + slot * 104729 + 12345) % 2147483646 + 1
	return { state = state }
end

-- TrialService.waveSpawnList for Trial One: base list plus TrialData.ExtraPerBearer
-- (two) extra per extra Bearer from the extra pool.
local function waveList(waveIndex: number, members: number): { { kind: string, point: string } }
	local wave: any = TrialData.Waves[waveIndex]
	local items: { { kind: string, point: string } } = {}
	if wave == nil or wave.spawn == nil then
		return items
	end
	for _, entry in wave.spawn do
		table.insert(items, { kind = entry.kind, point = entry.point })
	end
	local extraCount = math.max(0, members - 1) * TrialData.ExtraPerBearer
	if wave.extra and extraCount > 0 then
		for i = 1, extraCount do
			local entry = wave.extra[((i - 1) % #wave.extra) + 1]
			table.insert(items, { kind = entry.kind, point = entry.point })
		end
	end
	return items
end

Balance.waveList = waveList

type Player = {
	x: number,
	z: number,
	health: number,
	alive: boolean,
	slot: number,
	profile: Profile,
	rng: Rng,
	hasIron: boolean,
	hasHook: boolean,
	kioskBandages: number,
	bonusBandages: number,
	flares: number,
	swingTimer: number,
	-- Round 47: chain state, same rule as TrialLogic.swingStep.
	swingAt: number,
	swingIndex: number,
	reactTimer: number,
	flareLock: number,
	dirX: number,
	dirZ: number,
	searchMode: string,
	searchDone: boolean,
	searchPause: number,
	speedMul: number,
	reactMul: number,
	keepMul: number,
	attackMul: number,
	whiff: number,
	-- Round 48: hurt recovery end time; hits inside it are absorbed.
	hurtUntil: number,
	-- Round 114: TrialData.Dodge travel and timing state.
	dodgeStart: number,
	-- Round 130: dodges in a row and the winded timer for the fatigue rule.
	dodgeChain: number,
	dodgeWindedUntil: number,
	dodgeFromX: number,
	dodgeFromZ: number,
	dodgeToX: number,
	dodgeToZ: number,
	dodging: boolean,
	hitsTaken: number,
	swings: number,
	hitsLanded: number,
	kills: number,
	flaresUsed: number,
	bandagesUsed: number,
	dodges: number,
	grazes: number,
	searches: number,
	deathTime: number?,
	deathWave: number?,
	killedBy: string?,
	-- Round 134: shared Trial Two/Three state.
	charge: number,
	lastTrainUsed: boolean,
	lastTrainCasting: boolean,
	lastTrainResolveAt: number,
	laneX: number,
	laneZ: number,
	laneDirX: number,
	laneDirZ: number,
	lastTrainCasts: number,
	lastTrainClamped: number,
	bossPhaseReached: number,
	evadeSerial: number,
	evadeDirX: number,
	evadeDirZ: number,
	coldGrace: number,
}

type Enemy = {
	kind: string,
	-- Round 135: Trial Two run group id (1..4), nil in other trials.
	group: number?,
	health: number,
	x: number,
	z: number,
	state: string,
	windupLeft: number,
	-- Round 116 CMB-02: server attack start time for the counter window.
	attackStartedAt: number,
	stunLeft: number,
	-- Round 116 CMB-02: poise pool, recovery time and stagger time left.
	poise: number,
	poiseMax: number,
	poiseRecovery: number,
	staggerLeft: number,
	cooldown: number,
	wave: number,
	-- Round 114: one dodge roll per windup so a strike is not re-rolled each tick.
	dodgeChecked: boolean,
}

local function newPlayer(slot: number, profile: Profile, seed: number): Player
	local rng = newRng(seed, slot)
	local baseFlares = TrialData.TrialOne.Flare.Count
	return {
		x = SPAWN_X[slot] or 0,
		z = 0,
		health = TrialData.TrialOne.Health.Max,
		alive = true,
		slot = slot,
		profile = profile,
		rng = rng,
		hasIron = profile.hasIron,
		hasHook = false,
		kioskBandages = if profile.kioskBandage then 1 else 0,
		bonusBandages = 0,
		flares = baseFlares,
		swingTimer = 0,
		swingAt = -10,
		swingIndex = 0,
		reactTimer = 0,
		flareLock = 0,
		dirX = 0,
		dirZ = 0,
		searchMode = profile.search,
		searchDone = false,
		searchPause = 0,
		-- Per-run variation: a human is not a robot.
		speedMul = metaRandom(rng, 0.95, 1.05),
		reactMul = metaRandom(rng, 0.8, 1.3),
		keepMul = metaRandom(rng, 0.92, 1.08),
		attackMul = metaRandom(rng, 0.95, 1.05),
		whiff = clamp(profile.whiff * metaRandom(rng, 0.75, 1.25), 0, 0.7),
		hurtUntil = -10,
		dodgeStart = -10,
		dodgeChain = 0,
		dodgeWindedUntil = -10,
		dodgeFromX = 0,
		dodgeFromZ = 0,
		dodgeToX = 0,
		dodgeToZ = 0,
		dodging = false,
		hitsTaken = 0,
		swings = 0,
		hitsLanded = 0,
		kills = 0,
		flaresUsed = 0,
		bandagesUsed = 0,
		dodges = 0,
		grazes = 0,
		searches = 0,
		deathTime = nil,
		deathWave = nil,
		killedBy = nil,
		charge = 0,
		lastTrainUsed = false,
		lastTrainCasting = false,
		lastTrainResolveAt = 0,
		laneX = 0,
		laneZ = 0,
		laneDirX = 0,
		laneDirZ = -1,
		lastTrainCasts = 0,
		lastTrainClamped = 0,
		bossPhaseReached = 0,
		evadeSerial = -1,
		evadeDirX = 0,
		evadeDirZ = 0,
		coldGrace = 0,
	}
end

-- What a real player would do when searching: head for the nearest unsearched
-- spot that is in reach, or walk toward it first.
local function nearestOpenSpot(player: Player, roomSpots: { [string]: boolean }): (any?, { x: number, z: number }?)
	local bestSpot: any = nil
	local bestPos: { x: number, z: number }? = nil
	local bestDist = math.huge
	for _, spot in TrialData.Search.Spots do
		if roomSpots[spot.id] ~= true then
			local pos = SPOT_XZ[spot.id]
			if pos then
				local d = flat(player.x, player.z, pos.x, pos.z)
				if d < bestDist then
					bestDist = d
					bestSpot = spot
					bestPos = pos
				end
			end
		end
	end
	return bestSpot, bestPos
end

local function steer(player: Player, enemies: { Enemy }, profile: Profile): (number, number)
	local nearestDist = math.huge
	local nearestDx, nearestDz = 0, 0
	local found = false
	local pushX, pushZ = 0, 0
	for _, enemy in enemies do
		local dx, dz = player.x - enemy.x, player.z - enemy.z
		local d = math.sqrt(dx * dx + dz * dz)
		if d < nearestDist then
			nearestDist = d
			nearestDx, nearestDz = dx, dz
			found = true
		end
		if d < 9 and d > 0.001 then
			local w = ((9 - d) / 9) / math.max(d, 0.6)
			pushX += (dx / d) * w
			pushZ += (dz / d) * w
		end
	end
	if not found then
		return 0, 0
	end
	local keepAway = profile.keepAway * player.keepMul
	local attackDist = profile.attackDist * player.attackMul

	if nearestDist < keepAway then
		local vx, vz = pushX, pushZ
		-- Wall avoidance so a flight does not end flat against a wall.
		if player.x > PLAYER_MAX_X - 2.5 then
			vx -= (player.x - (PLAYER_MAX_X - 2.5)) * 0.9
		elseif player.x < PLAYER_MIN_X + 2.5 then
			vx += ((PLAYER_MIN_X + 2.5) - player.x) * 0.9
		end
		if player.z > PLAYER_MAX_Z - 1.2 then
			vz -= (player.z - (PLAYER_MAX_Z - 1.2)) * 1.2
		elseif player.z < PLAYER_MIN_Z + 1.2 then
			vz += ((PLAYER_MIN_Z + 1.2) - player.z) * 1.2
		end
		if profile.strafe and nearestDist > 0.1 then
			-- Circle: slide sideways instead of only backing up.
			local tx, tz = -nearestDz / nearestDist, nearestDx / nearestDist
			local sign = if player.z * tz > 0 then -1 else 1
			vx += tx * sign * 0.35
			vz += tz * sign * 0.35
		end
		local mag = math.sqrt(vx * vx + vz * vz)
		if mag < 0.05 then
			-- Cornered: slide along the car toward the middle.
			vx = if player.x >= 0 then -1 else 1
			vz = if player.z >= 0 then -0.7 else 0.7
			mag = math.sqrt(vx * vx + vz * vz)
		end
		return vx / mag, vz / mag
	elseif nearestDist > attackDist then
		return -nearestDx / nearestDist, -nearestDz / nearestDist
	elseif profile.strafe and nearestDist > 0.1 then
		local tx, tz = -nearestDz / nearestDist, nearestDx / nearestDist
		if (player.z > 0 and tz > 0) or (player.z < 0 and tz < 0) then
			tx, tz = -tx, -tz
		end
		return tx, tz
	end
	return 0, 0
end

-- Round 114: dodge using the real TrialData.Dodge shape. Pick the open lane
-- that ends farthest from the closest enemy; use TrialLogic.boundsRoom and
-- TrialLogic.dodgeTravel so a tight space fails cleanly like the server.
local DODGE_BOUNDS: TrialLogic.Bounds =
	{ minX = PLAYER_MIN_X, maxX = PLAYER_MAX_X, minZ = PLAYER_MIN_Z, maxZ = PLAYER_MAX_Z }

local function tryDodge(player: Player, profile: Profile, enemies: { Enemy }, elapsed: number)
	local cooldown = TrialLogic.effectiveDodgeCooldown(TrialData.Dodge.Cooldown, player.dodgeWindedUntil, elapsed)
	if profile.dodge <= 0 or not TrialLogic.canDodge(player.dodgeStart, elapsed, cooldown) then
		return
	end
	local threat: Enemy? = nil
	for _, enemy in enemies do
		if enemy.state == "Windup" and not enemy.dodgeChecked then
			local def: any = TrialData.TrialOne.Enemies[enemy.kind]
			local d = flat(player.x, player.z, enemy.x, enemy.z)
			if enemy.windupLeft <= profile.dodgeLead + 0.0001 and d <= def.AttackRange * 1.5 + 0.01 then
				threat = enemy
				break
			end
		end
	end
	if threat == nil then
		return
	end
	threat.dodgeChecked = true
	if nextRandom(player.rng) >= profile.dodge then
		return
	end
	local bestX, bestZ, bestScore = 0, 0, -1
	for step = 0, 7 do
		local angle = step * math.pi / 4
		local dirX, dirZ = math.cos(angle), math.sin(angle)
		local free = TrialLogic.boundsRoom(player.x, player.z, dirX, dirZ, DODGE_BOUNDS, TrialData.Dodge.EdgeMargin)
		local travel = TrialLogic.dodgeTravel(free)
		if travel > 0 then
			local nx = player.x + dirX * travel
			local nz = player.z + dirZ * travel
			local minDist = math.huge
			for _, enemy in enemies do
				local d = flat(nx, nz, enemy.x, enemy.z)
				if d < minDist then
					minDist = d
				end
			end
			if minDist > bestScore then
				bestScore = minDist
				bestX, bestZ = nx, nz
			end
		end
	end
	if bestScore < 0 then
		return
	end
	player.dodgeChain, player.dodgeWindedUntil =
		TrialLogic.afterDodge(player.dodgeChain, player.dodgeWindedUntil, player.dodgeStart, elapsed)
	player.dodgeStart = elapsed
	player.dodgeFromX, player.dodgeFromZ = player.x, player.z
	player.dodgeToX, player.dodgeToZ = bestX, bestZ
	player.dodging = true
	player.dodges += 1
end

local function tickPlayer(
	player: Player,
	profile: Profile,
	enemies: { Enemy },
	roomSpots: { [string]: boolean },
	spotTimes: { [string]: number },
	elapsed: number,
	calm: boolean,
	dt: number
)
	if not player.alive then
		return
	end
	player.swingTimer = math.max(0, player.swingTimer - dt)
	player.flareLock = math.max(0, player.flareLock - dt)
	-- Advance an active dodge along the real 0.24 s travel.
	if player.dodging then
		local t = clamp((elapsed - player.dodgeStart) / math.max(0.001, TrialData.Dodge.Duration), 0, 1)
		player.x = player.dodgeFromX + (player.dodgeToX - player.dodgeFromX) * t
		player.z = player.dodgeFromZ + (player.dodgeToZ - player.dodgeFromZ) * t
		if t >= 1 then
			player.dodging = false
		end
	end

	-- Calm window: search spots at a sensible pace.
	if calm and player.searchMode ~= "none" and not player.searchDone then
		if elapsed < profile.searchStart then
			return
		end
		if player.searchPause > 0 then
			player.searchPause = math.max(0, player.searchPause - dt)
			return
		end
		local spot, pos = nearestOpenSpot(player, roomSpots)
		if spot == nil or pos == nil then
			player.searchDone = true
		else
			local dist = flat(player.x, player.z, pos.x, pos.z)
			if TrialLogic.inSearchReach(dist) then
				if roomSpots[spot.id] ~= true then
					roomSpots[spot.id] = true
					spotTimes[spot.id] = elapsed
					player.searches += 1
					if spot.item == "hook" then
						player.hasHook = true
					elseif spot.item == "bandage" then
						player.bonusBandages += spot.amount or 1
					elseif spot.item == "flare" then
						player.flares += spot.amount or 0
					end
				end
				player.searchPause = profile.searchPause
				if player.searchMode == "nearest" then
					player.searchDone = true
				end
				return
			end
			-- Walk to a reachable point beside the spot.
			local targetX = clamp(pos.x, PLAYER_MIN_X, PLAYER_MAX_X)
			local targetZ = clamp(pos.z, PLAYER_MIN_Z, PLAYER_MAX_Z)
			local dx, dz = targetX - player.x, targetZ - player.z
			local d = math.sqrt(dx * dx + dz * dz)
			if d > 0.01 then
				local step = math.min(d, profile.speed * player.speedMul * dt)
				player.x = clamp(player.x + dx / d * step, PLAYER_MIN_X, PLAYER_MAX_X)
				player.z = clamp(player.z + dz / d * step, PLAYER_MIN_Z, PLAYER_MAX_Z)
			end
			return
		end
	end

	if #enemies == 0 then
		player.dirX, player.dirZ = 0, 0
		return
	end

	-- Bandage when hurt, found bandage first (as the server spends it).
	if profile.bandageAt > 0 and player.health <= profile.bandageAt and player.health > 0 then
		if player.bonusBandages > 0 then
			local nextHealth =
				TrialLogic.bandageHeal(player.health, TrialData.TrialOne.Health.Max, TrialData.TrialOne.Bandage.Heal)
			player.health = nextHealth
			player.bonusBandages -= 1
			player.bandagesUsed += 1
		elseif player.kioskBandages > 0 then
			local nextHealth =
				TrialLogic.bandageHeal(player.health, TrialData.TrialOne.Health.Max, TrialData.TrialOne.Bandage.Heal)
			player.health = nextHealth
			player.kioskBandages -= 1
			player.bandagesUsed += 1
		end
	end

	-- Flare when it gets rough. Stun every enemy within the real radius.
	if player.flares > 0 and player.flareLock <= 0 then
		local withinRadius, withinNear, withinClose = 0, 0, 0
		local radius = TrialData.TrialOne.Flare.Radius
		for _, enemy in enemies do
			local d = flat(player.x, player.z, enemy.x, enemy.z)
			if d <= radius then
				withinRadius += 1
			end
			if d <= 6 then
				withinNear += 1
			end
			if d <= 4.5 then
				withinClose += 1
			end
		end
		local use = false
		if profile.flarePolicy == "never" then
			use = false
		elseif profile.flarePolicy == "smart" then
			use = withinNear >= 2
				or (player.health <= 60 and withinRadius >= 1)
				or (player.health <= 50 and withinNear >= 1)
				or (withinRadius >= 4 and withinClose >= 1)
		else
			use = (player.health <= 35 and withinRadius >= 1) or withinClose >= 3
		end
		if use then
			player.flares -= 1
			player.flaresUsed += 1
			player.flareLock = 0.8
			for _, enemy in enemies do
				if TrialLogic.inFlareRadius(flat(player.x, player.z, enemy.x, enemy.z)) then
					enemy.stunLeft = math.max(enemy.stunLeft, TrialData.TrialOne.Flare.StunSeconds)
					-- Round 116: flare stun takes over from any poise stagger.
					if enemy.staggerLeft > 0 or enemy.state == "Stagger" then
						enemy.poise = enemy.poiseMax
					end
					enemy.staggerLeft = 0
					enemy.state = "Walk"
					enemy.windupLeft = 0
					enemy.attackStartedAt = -10
				end
			end
		end
	end

	-- Round 114: react to a windup that is about to land. The dodge itself uses
	-- the real travel, i-frame and cooldown helpers.
	tryDodge(player, profile, enemies, elapsed)

	-- Movement decision with a reaction delay. Normal walking is paused during
	-- the 0.24 s dodge travel (the server owns that path).
	if not player.dodging then
		player.reactTimer -= dt
		if player.reactTimer <= 0 then
			player.reactTimer = math.max(0.05, profile.reaction * player.reactMul)
			player.dirX, player.dirZ = steer(player, enemies, profile)
		end
		if player.dirX ~= 0 or player.dirZ ~= 0 then
			local step = profile.speed * player.speedMul * dt
			player.x = clamp(player.x + player.dirX * step, PLAYER_MIN_X, PLAYER_MAX_X)
			player.z = clamp(player.z + player.dirZ * step, PLAYER_MIN_Z, PLAYER_MAX_Z)
		end
	end

	-- Round 47: three-hit chain, swung as soon as the next swing opens while an
	-- enemy is in that swing's reach. Some swings miss. A late press resets to 1.
	-- Round 114: no swing while the dodge travel or recovery is running.
	if player.swingTimer <= 0 and not TrialLogic.dodgeBusy(player.dodgeStart, elapsed) then
		local _, swingIndex = TrialLogic.swingStep(player.swingAt, player.swingIndex, elapsed)
		local bestIndex = 0
		local bestDist = math.huge
		for i, enemy in enemies do
			local d = flat(player.x, player.z, enemy.x, enemy.z)
			if TrialLogic.inSwingReach(d, swingIndex) and d < bestDist then
				bestDist = d
				bestIndex = i
			end
		end
		if bestIndex > 0 then
			player.swingAt = elapsed
			player.swingIndex = swingIndex
			player.swingTimer = TrialLogic.swingConfig(swingIndex).Cooldown
			player.swings += 1
			if nextRandom(player.rng) >= player.whiff then
				local enemy = enemies[bestIndex]
				local base = TrialLogic.weaponDamage(player.hasIron, player.hasHook)
				-- Round 116 CMB-02: counter if this swing starts inside the window
				-- after the target's attack began.
				local counter = enemy.state == "Windup" and TrialLogic.inCounterWindow(elapsed - enemy.attackStartedAt)
				local damage = if counter
					then TrialLogic.counterDamage(base, swingIndex)
					else TrialLogic.swingDamage(base, swingIndex)
				enemy.health = TrialLogic.applyDamage(enemy.health, damage)
				player.hitsLanded += 1
				if enemy.health <= 0 then
					table.remove(enemies, bestIndex)
					player.kills += 1
				else
					-- Round 116 CMB-02: drain poise and stagger on a break.
					local poiseAfter, broke, action = TrialLogic.applyPoiseHit(
						enemy.poise,
						enemy.poiseMax,
						TrialLogic.weaponPoiseDamage(),
						enemy.stunLeft,
						enemy.staggerLeft,
						false
					)
					enemy.poise = poiseAfter
					if action == "stagger" then
						enemy.poise = 0
						enemy.staggerLeft = enemy.poiseRecovery
						enemy.windupLeft = 0
						enemy.attackStartedAt = -10
						enemy.state = "Stagger"
					elseif action == "flare" then
						enemy.poise = enemy.poiseMax
					elseif broke then
						enemy.poise = if action == "already" then 0 else enemy.poiseMax
					end
				end
			end
		end
	end
end

local function buildResult(player: Player, cleared: boolean): RunResult
	return {
		cleared = cleared,
		healthLeft = if cleared then player.health else 0,
		hitsTaken = player.hitsTaken,
		failTime = player.deathTime,
		failWave = player.deathWave,
		killedBy = player.killedBy,
		flaresUsed = player.flaresUsed,
		bandagesUsed = player.bandagesUsed,
		searches = player.searches,
		swings = player.swings,
		hitsLanded = player.hitsLanded,
		kills = player.kills,
		dodges = player.dodges,
		grazes = player.grazes,
		lastTrainCasts = player.lastTrainCasts,
		lastTrainClamped = player.lastTrainClamped,
		bossPhaseReached = player.bossPhaseReached,
	}
end

-- Run one room with 1 to 4 Bearers. All Bearers use the same profile.
function Balance.run(profile: Profile, members: number, seed: number): RoomResult
	local dt = TrialData.TrialOne.Silt.TickSeconds
	local clockSeconds = TrialData.TrialOne.Clock.Seconds
	local maxPlayers = math.clamp(math.floor(members), 1, TrialData.MaxPlayers)
	local players: { Player } = {}
	for slot = 1, maxPlayers do
		table.insert(players, newPlayer(slot, profile, seed))
	end
	local enemies: { Enemy } = {}
	local roomSpots: { [string]: boolean } = {}
	for _, spot in TrialData.Search.Spots do
		roomSpots[spot.id] = false
	end
	local spotTimes: { [string]: number } = {}
	local pending: { { { kind: string, point: string } } } = { {}, {}, {}, {} }
	local nextWave = 1
	local elapsed = 0
	local allFellTime: number? = nil
	local enemyDefs: any = TrialData.TrialOne.Enemies

	local function activeCount(): number
		local count = 0
		for _, player in players do
			if player.alive then
				count += 1
			end
		end
		return count
	end

	while elapsed < clockSeconds - 0.0001 do
		-- Player actions between server ticks.
		local calm = elapsed < (TrialData.Waves[1].at :: number) and #enemies == 0
		for _, player in players do
			tickPlayer(player, profile, enemies, roomSpots, spotTimes, elapsed, calm, dt)
		end

		-- Server tick: clock, waves, spawns, then enemies.
		elapsed += dt

		while nextWave <= #TrialData.Waves do
			local waveDef: any = TrialData.Waves[nextWave]
			if elapsed < waveDef.at then
				break
			end
			pending[nextWave] = waveList(nextWave, maxPlayers)
			nextWave += 1
		end
		for waveIndex = 1, #TrialData.Waves do
			local queue = pending[waveIndex]
			while #queue > 0 do
				local open = TrialLogic.spawnAllowed(#queue, #enemies)
				if open <= 0 then
					break
				end
				for _ = 1, open do
					if #queue == 0 then
						break
					end
					local item = table.remove(queue, 1)
					if item then
						local def: any = enemyDefs[item.kind]
						local point = POINTS[item.point] or { x = 0, z = 0 }
						table.insert(enemies, {
							kind = item.kind,
							health = def.Health,
							x = point.x,
							z = point.z,
							state = "Walk",
							windupLeft = 0,
							attackStartedAt = -10,
							stunLeft = 0,
							poise = TrialLogic.enemyPoise(def, false),
							poiseMax = TrialLogic.enemyPoise(def, false),
							poiseRecovery = TrialLogic.enemyPoiseRecovery(def, false),
							staggerLeft = 0,
							cooldown = 0,
							wave = waveIndex,
							dodgeChecked = false,
						})
					end
				end
			end
		end

		if elapsed >= clockSeconds - 0.0001 then
			break
		end

		-- updateEnemies: reverse index order, nearest standing Bearer each step.
		for i = #enemies, 1, -1 do
			local enemy = enemies[i]
			if enemy == nil then
				continue
			end
			local def: any = enemyDefs[enemy.kind]
			-- Nearest standing Bearer; tie goes to the lower seat order.
			local target: Player? = nil
			local targetDist = math.huge
			for _, player in players do
				if player.alive then
					local d = flat(enemy.x, enemy.z, player.x, player.z)
					if d < targetDist then
						targetDist = d
						target = player
					end
				end
			end
			if target == nil then
				break
			end
			if enemy.stunLeft > 0 then
				enemy.stunLeft -= dt
				if enemy.stunLeft <= 0 then
					enemy.stunLeft = 0
					if enemy.poise <= 0 then
						enemy.poise = enemy.poiseMax
					end
				end
				if enemy.staggerLeft > 0 then
					enemy.staggerLeft = 0
					enemy.poise = enemy.poiseMax
				end
				enemy.state = "Walk"
				enemy.windupLeft = 0
				enemy.attackStartedAt = -10
			elseif enemy.staggerLeft > 0 then
				enemy.staggerLeft -= dt
				enemy.windupLeft = 0
				enemy.attackStartedAt = -10
				if enemy.staggerLeft <= 0 then
					enemy.staggerLeft = 0
					enemy.poise = enemy.poiseMax
					enemy.state = "Walk"
				else
					enemy.state = "Stagger"
				end
			elseif enemy.state == "Windup" then
				enemy.windupLeft -= dt
				if enemy.windupLeft <= 0 then
					local d = flat(enemy.x, enemy.z, target.x, target.z)
					if d <= def.AttackRange * 1.5 then
						if TrialLogic.dodgeInvulnerable(target.dodgeStart, elapsed) then
							-- Round 114: the dodge window took the hit, like Combat/EnemyBrain.
							target.grazes += 1
						elseif not TrialLogic.hurtRecovering(target.hurtUntil, elapsed) then
							target.health = TrialLogic.applyDamage(target.health, def.Damage)
							target.hitsTaken += 1
							target.hurtUntil = elapsed + TrialData.Knockback.HurtRecovery
							if TrialLogic.isFallen(target.health) then
								target.alive = false
								target.deathTime = elapsed
								target.deathWave = TrialLogic.wavePhase(elapsed)
								target.killedBy = enemy.kind
								if activeCount() == 0 then
									allFellTime = elapsed
								end
							end
						end
					end
					enemy.state = "Walk"
					enemy.attackStartedAt = -10
					enemy.cooldown = def.Cooldown
				end
			else
				if enemy.cooldown > 0 then
					enemy.cooldown -= dt
				end
				local dx, dz = target.x - enemy.x, target.z - enemy.z
				local d = math.sqrt(dx * dx + dz * dz)
				if d > 0.01 then
					local step = math.min(d, def.Speed * dt)
					enemy.x = clamp(enemy.x + dx / d * step, ENEMY_MIN_X, ENEMY_MAX_X)
					enemy.z = clamp(enemy.z + dz / d * step, ENEMY_MIN_Z, ENEMY_MAX_Z)
				end
				local after = flat(enemy.x, enemy.z, target.x, target.z)
				if enemy.cooldown <= 0 and after <= def.AttackRange then
					enemy.state = "Windup"
					enemy.windupLeft = def.Windup
					enemy.dodgeChecked = false
					enemy.attackStartedAt = elapsed
				end
			end
		end
		if activeCount() == 0 then
			break
		end
	end

	local results: { RunResult } = {}
	local standing = 0
	local healthSum = 0
	local hitsSum = 0
	local clearedHits = 0
	local clearedHealth = 0
	local clearedCount = 0
	local fellTimes: { number? } = {}
	for _, player in players do
		local survived = player.alive
		local result = buildResult(player, survived)
		table.insert(results, result)
		table.insert(fellTimes, player.deathTime)
		hitsSum += player.hitsTaken
		if survived then
			standing += 1
			healthSum += player.health
			clearedHits += player.hitsTaken
			clearedHealth += player.health
			clearedCount += 1
		end
	end
	local roomCleared = standing > 0
	return {
		cleared = roomCleared,
		allStanding = standing == maxPlayers,
		standing = standing,
		avgHealthLeft = if standing > 0 then healthSum / standing else 0,
		avgHitsTaken = hitsSum / maxPlayers,
		totalHits = hitsSum,
		clearedHits = if clearedCount > 0 then clearedHits / clearedCount else 0,
		clearedHealth = if clearedCount > 0 then clearedHealth / clearedCount else 0,
		allFellTime = allFellTime,
		fellTimes = fellTimes,
		spotTimes = spotTimes,
		players = results,
	}
end

-- ============================================================================
-- Round 134: Trial Two and Trial Three solo balance models
-- ============================================================================

local RUN_POINTS: { [string]: { x: number, z: number } } = {
	RunA = { x = -10, z = 2 },
	RunB = { x = -8, z = 6 },
	RunC = { x = -4, z = 4 },
	RunD = { x = 4, z = 2 },
	RunE = { x = 6, z = 6 },
	RunF = { x = 10, z = 4 },
	RunG = { x = 14, z = 2 },
	RunH = { x = 16, z = 6 },
	RunI = { x = 20, z = 4 },
	RunJ = { x = 18, z = 6 },
	RunK = { x = 22, z = 2 },
	RunL = { x = 24, z = 5 },
}

local GATE_POINTS: { [string]: { x: number, z: number } } = {
	NorthGate = { x = 0, z = -19.5 },
	SouthGate = { x = 0, z = 19.5 },
	WestGate = { x = -19.5, z = 0 },
	EastGate = { x = 19.5, z = 0 },
}

local TWO_PLAYER_BOUNDS: TrialLogic.Bounds = { minX = -26, maxX = 28, minZ = 0.2, maxZ = 7.8 }
local TWO_ENEMY_BOUNDS: TrialLogic.Bounds = { minX = -27.5, maxX = 27.5, minZ = 0.2, maxZ = 7.8 }
local THREE_BOUNDS: TrialLogic.Bounds = { minX = -21.2, maxX = 21.2, minZ = -21.2, maxZ = 21.2 }
local WICK_POSTS: { TrialCold.Post } = {
	{ x = 14, z = 14, lit = false },
	{ x = -14, z = 14, lit = false },
	{ x = 14, z = -14, lit = false },
	{ x = -14, z = -14, lit = false },
}

local function killPlayer(player: Player, source: string, elapsed: number, failWave: number)
	player.health = 0
	player.alive = false
	player.deathTime = elapsed
	player.deathWave = failWave
	player.killedBy = source
end

-- Returns true when the hit lands (not dodged and not inside hurt recovery).
local function damagePlayer(player: Player, amount: number, source: string, elapsed: number, failWave: number): boolean
	if TrialLogic.dodgeInvulnerable(player.dodgeStart, elapsed) then
		player.grazes += 1
		return false
	end
	if TrialLogic.hurtRecovering(player.hurtUntil, elapsed) then
		return false
	end
	player.health = TrialLogic.applyDamage(player.health, amount)
	player.hitsTaken += 1
	player.hurtUntil = elapsed + TrialData.Knockback.HurtRecovery
	if TrialLogic.isFallen(player.health) then
		player.alive = false
		player.deathTime = elapsed
		player.deathWave = failWave
		player.killedBy = source
	end
	return true
end

local function makeEnemy(kind: string, x: number, z: number, wave: number, defs: any, group: number?): Enemy
	local def: any = defs[kind]
	return {
		kind = kind,
		group = group,
		health = def.Health,
		x = x,
		z = z,
		state = "Walk",
		windupLeft = 0,
		attackStartedAt = -10,
		stunLeft = 0,
		poise = TrialLogic.enemyPoise(def, false),
		poiseMax = TrialLogic.enemyPoise(def, false),
		poiseRecovery = TrialLogic.enemyPoiseRecovery(def, false),
		staggerLeft = 0,
		cooldown = 0,
		wave = wave,
		dodgeChecked = false,
	}
end

local function updateEnemiesGeneric(
	players: { Player },
	enemies: { Enemy },
	defs: any,
	elapsed: number,
	dt: number,
	bounds: TrialLogic.Bounds,
	failWave: number
)
	for i = #enemies, 1, -1 do
		local enemy = enemies[i]
		if enemy == nil then
			continue
		end
		local def: any = defs[enemy.kind]
		local target: Player? = nil
		local targetDist = math.huge
		for _, player in players do
			if player.alive then
				local d = flat(enemy.x, enemy.z, player.x, player.z)
				if d < targetDist then
					targetDist = d
					target = player
				end
			end
		end
		if target == nil then
			break
		end
		if enemy.stunLeft > 0 then
			enemy.stunLeft -= dt
			if enemy.stunLeft <= 0 then
				enemy.stunLeft = 0
				if enemy.poise <= 0 then
					enemy.poise = enemy.poiseMax
				end
			end
			if enemy.staggerLeft > 0 then
				enemy.staggerLeft = 0
				enemy.poise = enemy.poiseMax
			end
			enemy.state = "Walk"
			enemy.windupLeft = 0
			enemy.attackStartedAt = -10
		elseif enemy.staggerLeft > 0 then
			enemy.staggerLeft -= dt
			enemy.windupLeft = 0
			enemy.attackStartedAt = -10
			if enemy.staggerLeft <= 0 then
				enemy.staggerLeft = 0
				enemy.poise = enemy.poiseMax
				enemy.state = "Walk"
			else
				enemy.state = "Stagger"
			end
		elseif enemy.state == "Windup" then
			enemy.windupLeft -= dt
			if enemy.windupLeft <= 0 then
				local d = flat(enemy.x, enemy.z, target.x, target.z)
				if d <= def.AttackRange * 1.5 then
					damagePlayer(target, def.Damage, enemy.kind, elapsed, failWave)
				end
				enemy.state = "Walk"
				enemy.attackStartedAt = -10
				enemy.cooldown = def.Cooldown
			end
		else
			if enemy.cooldown > 0 then
				enemy.cooldown -= dt
			end
			local dx, dz = target.x - enemy.x, target.z - enemy.z
			local d = math.sqrt(dx * dx + dz * dz)
			if d > 0.01 then
				local step = math.min(d, def.Speed * dt)
				enemy.x = clamp(enemy.x + dx / d * step, bounds.minX, bounds.maxX)
				enemy.z = clamp(enemy.z + dz / d * step, bounds.minZ, bounds.maxZ)
			end
			local after = flat(enemy.x, enemy.z, target.x, target.z)
			if enemy.cooldown <= 0 and after <= def.AttackRange then
				enemy.state = "Windup"
				enemy.windupLeft = def.Windup
				enemy.dodgeChecked = false
				enemy.attackStartedAt = elapsed
			end
		end
	end
end

local function bossWouldHit(attack: any, boss: any, px: number, pz: number): boolean
	local dx, dz = px - boss.x, pz - boss.z
	local dist = math.sqrt(dx * dx + dz * dz)
	if attack.kind == "arc" then
		local range = attack.range or 7
		if dist > range + 0.4 then
			return false
		end
		local nx, nz = dx, dz
		if dist > 0.05 then
			nx, nz = dx / dist, dz / dist
		end
		local half = math.rad((attack.angle or 140) * 0.5)
		return nx * boss.aimX + nz * boss.aimZ >= math.cos(half)
	elseif attack.kind == "ring" then
		local radius = attack.radius or 8
		return dist <= radius + 0.4
	elseif attack.kind == "line" then
		return GiftData.inLane(
			boss.x,
			boss.z,
			boss.aimX,
			boss.aimZ,
			px,
			pz,
			attack.length or 16,
			attack.halfWidth or 1.6
		)
	end
	return false
end

local function tryDodgeAt(
	player: Player,
	profile: Profile,
	enemies: { Enemy },
	enemyDefs: any,
	elapsed: number,
	bounds: TrialLogic.Bounds,
	boss: any,
	safeMinX: number?
): boolean
	local cooldown = TrialLogic.effectiveDodgeCooldown(TrialData.Dodge.Cooldown, player.dodgeWindedUntil, elapsed)
	if profile.dodge <= 0 or not TrialLogic.canDodge(player.dodgeStart, elapsed, cooldown) then
		return false
	end
	local threatKind: string? = nil
	local threatEnemy: Enemy? = nil
	for _, enemy in enemies do
		if enemy.state == "Windup" and not enemy.dodgeChecked then
			local def: any = enemyDefs[enemy.kind]
			local d = flat(player.x, player.z, enemy.x, enemy.z)
			if enemy.windupLeft <= profile.dodgeLead + 0.0001 and d <= def.AttackRange * 1.5 + 0.01 then
				threatKind = "enemy"
				threatEnemy = enemy
				break
			end
		end
	end
	if threatKind == nil then
		if boss ~= nil and boss.dead ~= true and boss.state == "Windup" and not boss.dodgeChecked then
			local attack = BossData.Attacks[boss.attack]
			if
				attack ~= nil
				and boss.windupLeft <= profile.dodgeLead + 0.0001
				and bossWouldHit(attack, boss, player.x, player.z)
			then
				threatKind = "boss"
			end
		end
	end
	if threatKind == nil then
		return false
	end
	if threatKind == "enemy" and threatEnemy ~= nil then
		threatEnemy.dodgeChecked = true
	elseif boss ~= nil then
		boss.dodgeChecked = true
	end
	if nextRandom(player.rng) >= profile.dodge then
		return false
	end
	local bestX, bestZ, bestScore = 0, 0, -1
	for step = 0, 7 do
		local angle = step * math.pi / 4
		local dirX, dirZ = math.cos(angle), math.sin(angle)
		local free = TrialLogic.boundsRoom(player.x, player.z, dirX, dirZ, bounds, TrialData.Dodge.EdgeMargin)
		local travel = TrialLogic.dodgeTravel(free)
		if travel > 0 then
			local nx = player.x + dirX * travel
			local nz = player.z + dirZ * travel
			if safeMinX ~= nil and nx < safeMinX then
				continue
			end
			local minDist = math.huge
			for _, enemy in enemies do
				local d = flat(nx, nz, enemy.x, enemy.z)
				if d < minDist then
					minDist = d
				end
			end
			if boss ~= nil and boss.dead ~= true then
				local d = flat(nx, nz, boss.x, boss.z)
				if d < minDist then
					minDist = d
				end
			end
			if minDist > bestScore then
				bestScore = minDist
				bestX, bestZ = nx, nz
			end
		end
	end
	if bestScore < 0 then
		return false
	end
	player.dodgeChain, player.dodgeWindedUntil =
		TrialLogic.afterDodge(player.dodgeChain, player.dodgeWindedUntil, player.dodgeStart, elapsed)
	player.dodgeStart = elapsed
	player.dodgeFromX, player.dodgeFromZ = player.x, player.z
	player.dodgeToX, player.dodgeToZ = bestX, bestZ
	player.dodging = true
	player.dodges += 1
	return true
end

local function tickDodgeMotion(player: Player, elapsed: number, bounds: TrialLogic.Bounds)
	if not player.dodging then
		return
	end
	local t = clamp((elapsed - player.dodgeStart) / math.max(0.001, TrialData.Dodge.Duration), 0, 1)
	player.x = clamp(player.dodgeFromX + (player.dodgeToX - player.dodgeFromX) * t, bounds.minX, bounds.maxX)
	player.z = clamp(player.dodgeFromZ + (player.dodgeToZ - player.dodgeFromZ) * t, bounds.minZ, bounds.maxZ)
	if t >= 1 then
		player.dodging = false
	end
end

local function bandageTick(player: Player, profile: Profile)
	if profile.bandageAt > 0 and player.health <= profile.bandageAt and player.health > 0 then
		if player.bonusBandages > 0 then
			local nextHealth =
				TrialLogic.bandageHeal(player.health, TrialData.Health.Max, TrialData.TrialTwo.Bandage.Heal)
			player.health = nextHealth
			player.bonusBandages -= 1
			player.bandagesUsed += 1
		elseif player.kioskBandages > 0 then
			local nextHealth =
				TrialLogic.bandageHeal(player.health, TrialData.Health.Max, TrialData.TrialTwo.Bandage.Heal)
			player.health = nextHealth
			player.kioskBandages -= 1
			player.bandagesUsed += 1
		end
	end
end

local function flareTick(player: Player, profile: Profile, enemies: { Enemy }, flareDef: any)
	if player.flares <= 0 or player.flareLock > 0 then
		return
	end
	local withinRadius, withinNear, withinClose = 0, 0, 0
	for _, enemy in enemies do
		local d = flat(player.x, player.z, enemy.x, enemy.z)
		if d <= flareDef.Radius then
			withinRadius += 1
		end
		if d <= 6 then
			withinNear += 1
		end
		if d <= 4.5 then
			withinClose += 1
		end
	end
	local use = false
	if profile.flarePolicy == "never" then
		use = false
	elseif profile.flarePolicy == "smart" then
		use = withinNear >= 2
			or (player.health <= 60 and withinRadius >= 1)
			or (player.health <= 50 and withinNear >= 1)
			or (withinRadius >= 4 and withinClose >= 1)
	else
		use = (player.health <= 35 and withinRadius >= 1) or withinClose >= 3
	end
	if not use then
		return
	end
	player.flares -= 1
	player.flaresUsed += 1
	player.flareLock = 0.8
	for _, enemy in enemies do
		if TrialLogic.inFlareRadius(flat(player.x, player.z, enemy.x, enemy.z)) then
			enemy.stunLeft = math.max(enemy.stunLeft, flareDef.StunSeconds)
			if enemy.staggerLeft > 0 or enemy.state == "Stagger" then
				enemy.poise = enemy.poiseMax
			end
			enemy.staggerLeft = 0
			enemy.state = "Walk"
			enemy.windupLeft = 0
			enemy.attackStartedAt = -10
		end
	end
end

local function enterBossPhase(player: Player, boss: any, phase: number)
	local phaseDef = BossData.Phases[phase]
	if phaseDef == nil then
		return
	end
	boss.phase = phase
	boss.attack = ""
	boss.windupLeft = 0
	boss.attackIndex = 0
	boss.attackCooldown = 0.45
	boss.state = "Stagger"
	boss.stateClock = 0
	boss.staggerLeft = 0.9
	if phase > player.bossPhaseReached then
		player.bossPhaseReached = phase
	end
end

local function swingAt(
	player: Player,
	_profile: Profile,
	enemies: { Enemy },
	enemyDefs: any,
	elapsed: number,
	boss: any,
	groupAlive: { number }?
): boolean
	if not player.alive or player.swingTimer > 0 or TrialLogic.dodgeBusy(player.dodgeStart, elapsed) then
		return false
	end
	local _, swingIndex = TrialLogic.swingStep(player.swingAt, player.swingIndex, elapsed)
	local bestIndex = 0
	local bestDist = math.huge
	for i, enemy in enemies do
		local d = flat(player.x, player.z, enemy.x, enemy.z)
		if TrialLogic.inSwingReach(d, swingIndex) and d < bestDist then
			bestDist = d
			bestIndex = i
		end
	end
	local bossTarget = false
	local bossDist = math.huge
	if bestIndex == 0 and boss ~= nil and boss.dead ~= true then
		bossDist = flat(player.x, player.z, boss.x, boss.z)
		if TrialLogic.inSwingReach(bossDist, swingIndex) then
			bossTarget = true
		end
	end
	if bestIndex == 0 and not bossTarget then
		return false
	end
	player.swingAt = elapsed
	player.swingIndex = swingIndex
	player.swingTimer = TrialLogic.swingConfig(swingIndex).Cooldown
	player.swings += 1
	if nextRandom(player.rng) < player.whiff then
		return false
	end
	local base = TrialLogic.weaponDamage(player.hasIron, player.hasHook)
	if bossTarget then
		local attackDef = if boss.state == "Windup" and boss.attack ~= "" then BossData.Attacks[boss.attack] else nil
		local counter = attackDef ~= nil
			and attackDef.counterable == true
			and TrialLogic.inCounterWindow(elapsed - boss.attackStartedAt)
		local damage = if counter
			then TrialLogic.counterDamage(base, swingIndex)
			else TrialLogic.swingDamage(base, swingIndex)
		boss.hp = math.max(0, boss.hp - damage)
		player.hitsLanded += 1
		player.charge = GiftData.addCharge(player.charge, if counter then "counter" else "hit")
		if boss.hp <= 0 then
			boss.dead = true
			boss.hp = 0
			boss.attack = ""
			boss.windupLeft = 0
			boss.recoverLeft = 0
			boss.staggerLeft = 0
			boss.state = "Dead"
			return true
		end
		local wantPhase = BossData.phaseForHealth(boss.hp, boss.maxHp)
		if wantPhase > boss.phase then
			enterBossPhase(player, boss, wantPhase)
		end
		return false
	end
	local enemy = enemies[bestIndex]
	if enemy == nil then
		return false
	end
	local enemyDef: any = enemyDefs[enemy.kind]
	local counter = enemy.state == "Windup" and TrialLogic.inCounterWindow(elapsed - enemy.attackStartedAt)
	local damage = if counter
		then TrialLogic.counterDamage(base, swingIndex)
		else TrialLogic.swingDamage(base, swingIndex)
	enemy.health = TrialLogic.applyDamage(enemy.health, damage)
	player.hitsLanded += 1
	player.charge = GiftData.addCharge(player.charge, if counter then "counter" else "hit")
	if enemy.health <= 0 then
		if groupAlive ~= nil and enemy.group ~= nil then
			groupAlive[enemy.group] = math.max(0, (groupAlive[enemy.group] or 0) - 1)
		end
		table.remove(enemies, bestIndex)
		player.kills += 1
		player.charge = GiftData.addCharge(player.charge, "kill")
	else
		local poiseAfter, broke, action = TrialLogic.applyPoiseHit(
			enemy.poise,
			enemy.poiseMax,
			TrialLogic.weaponPoiseDamage(),
			enemy.stunLeft,
			enemy.staggerLeft,
			enemyDef.Warden == true
		)
		enemy.poise = poiseAfter
		if action == "stagger" then
			enemy.poise = 0
			enemy.staggerLeft = enemy.poiseRecovery
			enemy.windupLeft = 0
			enemy.attackStartedAt = -10
			enemy.state = "Stagger"
		elseif action == "flare" then
			enemy.poise = enemy.poiseMax
		elseif broke then
			enemy.poise = if action == "already" then 0 else enemy.poiseMax
		end
	end
	return false
end

local function finishSoloRoom(player: Player, cleared: boolean): RoomResult
	local result = buildResult(player, cleared)
	return {
		cleared = cleared,
		allStanding = cleared,
		standing = if cleared then 1 else 0,
		avgHealthLeft = if cleared then player.health else 0,
		avgHitsTaken = player.hitsTaken,
		totalHits = player.hitsTaken,
		clearedHits = if cleared then player.hitsTaken else 0,
		clearedHealth = if cleared then player.health else 0,
		allFellTime = player.deathTime,
		fellTimes = { player.deathTime },
		spotTimes = {},
		players = { result },
	}
end

local function steerTwo(player: Player, enemies: { Enemy }, profile: Profile): (number, number)
	local nearest: Enemy? = nil
	local nearestDist = math.huge
	local pushX, pushZ = 0, 0
	for _, enemy in enemies do
		local dx, dz = player.x - enemy.x, player.z - enemy.z
		local d = math.sqrt(dx * dx + dz * dz)
		if d < nearestDist then
			nearestDist = d
			nearest = enemy
		end
		if d < 9 and d > 0.001 then
			local w = ((9 - d) / 9) / math.max(d, 0.6)
			pushX += (dx / d) * w
			pushZ += (dz / d) * w
		end
	end
	if nearest == nil then
		return 1, 0
	end
	local keepAway = profile.keepAway * player.keepMul
	local attackDist = profile.attackDist * player.attackMul
	if nearestDist < keepAway then
		-- Slip around the enemy and keep moving toward the door, away from fire.
		local vx, vz = pushX + 0.65, pushZ
		if player.z > TWO_PLAYER_BOUNDS.maxZ - 1.0 then
			vz -= 0.8
		elseif player.z < TWO_PLAYER_BOUNDS.minZ + 1.0 then
			vz += 0.8
		end
		local mag = math.sqrt(vx * vx + vz * vz)
		if mag < 0.05 then
			return 1, 0
		end
		return vx / mag, vz / mag
	elseif nearestDist > attackDist then
		local tx, tz = nearest.x - player.x, nearest.z - player.z
		if tx < 0.5 then
			return 1, 0
		end
		local mag = math.sqrt(tx * tx + tz * tz)
		if mag < 0.05 then
			return 1, 0
		end
		return tx / mag, tz / mag
	elseif profile.strafe and nearestDist > 0.1 then
		local dx, dz = nearest.x - player.x, nearest.z - player.z
		local tx, tz = -dz / nearestDist, dx / nearestDist
		if (player.z > 4 and tz > 0) or (player.z < 4 and tz < 0) then
			tx, tz = -tx, -tz
		end
		return tx, tz
	end
	return 0, 0
end

-- Trial Two: the burning platform run. Fire wall, dropping panels, four enemy
-- groups, a sealed exit door and clear at the front door.
function Balance.runTwo(profile: Profile, seed: number): RoomResult
	local dt = TrialData.TrialTwo.Silt.TickSeconds
	local defs: any = TrialData.TrialTwo.Enemies
	local player = newPlayer(1, profile, seed)
	player.x = TrialTwoRunRules.START_X
	player.z = 4 + (1 - 1.5) * 0.8
	player.searchMode = "none"
	player.searchDone = true
	local enemies: { Enemy } = {}
	local pending: { { kind: string, point: string, group: number } } = {}
	local groupFlags: { boolean } = {}
	local groupSpawned: { number } = {}
	local groupAlive: { number } = {}
	local groupCleared: { boolean } = {}
	local groupsOpened = 0
	local groupsCleared = 0
	local doorOpen = false
	local elapsed = 0
	local cleared = false

	local function tickTwoPlayer()
		if not player.alive then
			return
		end
		player.swingTimer = math.max(0, player.swingTimer - dt)
		player.flareLock = math.max(0, player.flareLock - dt)
		tickDodgeMotion(player, elapsed, TWO_PLAYER_BOUNDS)
		bandageTick(player, profile)
		flareTick(player, profile, enemies, TrialData.TrialTwo.Flare)
		local fireNow = TrialTwoRunRules.fireXAt(elapsed)
		local unsafeX = TrialTwoRunRules.PANEL_FIRST_X
		local dodgeLookahead = TrialData.Dodge.Duration + 0.6
		for i = 1, TrialTwoRunRules.PANEL_COUNT do
			if elapsed + dodgeLookahead >= TrialTwoRunRules.panelDropAt(i) then
				unsafeX = TrialTwoRunRules.PANEL_FIRST_X + i * TrialTwoRunRules.PANEL_LENGTH
			end
		end
		local safeMinX =
			clamp(math.max(fireNow + 1.0, unsafeX, player.x - 1.0), TWO_PLAYER_BOUNDS.minX, TWO_PLAYER_BOUNDS.maxX)
		tryDodgeAt(player, profile, enemies, defs, elapsed, TWO_PLAYER_BOUNDS, nil, safeMinX)
		if not player.dodging then
			local urgent = false
			-- Round 135: with the gate shut, move up to the next unopened group
			-- and hold there until the opened groups are cleared.
			local holdX = TrialTwoRunRules.DOOR_X - 2.4
			if not doorOpen then
				if groupsOpened < #TrialTwoRunRules.GROUPS and groupsCleared >= groupsOpened then
					holdX = TrialTwoRunRules.GROUPS[groupsOpened + 1].triggerX
				elseif groupsOpened > 0 then
					holdX = TrialTwoRunRules.GROUPS[groupsOpened].triggerX
				else
					holdX = TrialTwoRunRules.START_X
				end
			end
			local fireX = TrialTwoRunRules.fireXAt(elapsed)
			urgent = player.x - fireX < 4.0
			if not urgent and player.x < TrialTwoRunRules.DOOR_X then
				local idx = clamp(
					math.floor((player.x - TrialTwoRunRules.PANEL_FIRST_X) / TrialTwoRunRules.PANEL_LENGTH) + 1,
					1,
					TrialTwoRunRules.PANEL_COUNT
				)
				if elapsed >= TrialTwoRunRules.panelDropAt(idx) - 0.4 then
					urgent = true
				end
			end
			if urgent then
				local vx = 1
				local vz = clamp((4 - player.z) * 0.25, -0.4, 0.4)
				local mag = math.sqrt(vx * vx + vz * vz)
				player.dirX, player.dirZ = vx / mag, vz / mag
			else
				player.reactTimer -= dt
				if player.reactTimer <= 0 then
					player.reactTimer = math.max(0.05, profile.reaction * player.reactMul)
					if not doorOpen and player.x >= holdX - 0.3 then
						-- Round 135: the gate is shut. Hold at the door and fight what
						-- is left instead of pressing into the barrier.
						local nearest: Enemy? = nil
						local nearestDist = math.huge
						for _, enemy in enemies do
							local d = flat(player.x, player.z, enemy.x, enemy.z)
							if d < nearestDist then
								nearestDist = d
								nearest = enemy
							end
						end
						if nearest == nil then
							if player.x < holdX - 0.3 then
								player.dirX, player.dirZ = 1, 0
							else
								player.dirX, player.dirZ = 0, 0
							end
						else
							local tx, tz = nearest.x - player.x, nearest.z - player.z
							local attackDist = profile.attackDist * player.attackMul
							if nearestDist > attackDist then
								-- Round 135: never walk back toward the fire or a dropped panel.
								if tx > 0.25 then
									player.dirX, player.dirZ = tx / nearestDist, tz / nearestDist
								else
									player.dirX, player.dirZ = 0, 0
								end
							elseif profile.strafe and nearestDist > 0.1 then
								player.dirX, player.dirZ = -tz / nearestDist, tx / nearestDist
							else
								player.dirX, player.dirZ = 0, 0
							end
						end
					else
						player.dirX, player.dirZ = steerTwo(player, enemies, profile)
					end
				end
			end
			if player.dirX ~= 0 or player.dirZ ~= 0 then
				local step = profile.speed * player.speedMul * dt
				local maxX = if doorOpen
					then TWO_PLAYER_BOUNDS.maxX
					elseif urgent then math.min(TWO_PLAYER_BOUNDS.maxX, TrialTwoRunRules.DOOR_X - 2.4)
					else math.min(TWO_PLAYER_BOUNDS.maxX, holdX)
				-- The hold line blocks forward travel. It never pulls the Bearer
				-- back across a panel that already dropped.
				maxX = math.max(maxX, player.x)
				local floorX = math.max(TWO_PLAYER_BOUNDS.minX, unsafeX, fireNow + 0.8)
				local minX = math.min(player.x, floorX)
				player.x = clamp(player.x + player.dirX * step, minX, maxX)
				player.z = clamp(player.z + player.dirZ * step, TWO_PLAYER_BOUNDS.minZ, TWO_PLAYER_BOUNDS.maxZ)
			end
		end
		swingAt(player, profile, enemies, defs, elapsed, nil, groupAlive)
	end

	while elapsed < 90 and player.alive and not cleared do
		tickTwoPlayer()
		if not player.alive then
			break
		end
		elapsed += dt
		local fireX = TrialTwoRunRules.fireXAt(elapsed)
		-- The fire burns any enemy it passes.
		for i = #enemies, 1, -1 do
			local enemy = enemies[i]
			if enemy ~= nil and enemy.x <= fireX then
				if enemy.group ~= nil then
					groupAlive[enemy.group] = math.max(0, (groupAlive[enemy.group] or 0) - 1)
				end
				table.remove(enemies, i)
			end
		end
		-- Group clear and door state, matching activeTickTwoRun.
		local clearedNow = 0
		for g, group in TrialTwoRunRules.GROUPS do
			if
				not groupCleared[g]
				and groupFlags[g]
				and (groupSpawned[g] or 0) >= #group.spawn
				and (groupAlive[g] or 0) <= 0
			then
				groupCleared[g] = true
			end
			if groupCleared[g] then
				clearedNow += 1
			end
		end
		groupsCleared = clearedNow
		doorOpen = TrialTwoRunRules.doorOpen(groupsCleared)
		-- Fire contact is checked before the door clear, as in activeTickTwoRun.
		if player.x <= fireX + TrialTwoRunRules.FIRE_CATCH_MARGIN then
			killPlayer(player, "Fire", elapsed, groupsOpened)
			break
		end
		if doorOpen and player.x >= TrialTwoRunRules.DOOR_X then
			cleared = true
			break
		end
		-- A Bearer standing over a floor panel when it drops falls.
		if
			player.x >= TrialTwoRunRules.PANEL_FIRST_X
			and player.x
				< TrialTwoRunRules.PANEL_FIRST_X + TrialTwoRunRules.PANEL_COUNT * TrialTwoRunRules.PANEL_LENGTH
		then
			local idx = clamp(
				math.floor((player.x - TrialTwoRunRules.PANEL_FIRST_X) / TrialTwoRunRules.PANEL_LENGTH) + 1,
				1,
				TrialTwoRunRules.PANEL_COUNT
			)
			if elapsed >= TrialTwoRunRules.panelDropAt(idx) then
				killPlayer(player, "Fall", elapsed, groupsOpened)
				break
			end
		end
		-- Groups open as the Bearer moves down the platform.
		local progressX = player.x
		for g, group in TrialTwoRunRules.GROUPS do
			if not groupFlags[g] and progressX >= group.triggerX then
				groupFlags[g] = true
				groupsOpened += 1
				for _, item in group.spawn do
					table.insert(pending, { kind = item.kind, point = item.point, group = g })
				end
			end
		end
		while #pending > 0 and #enemies < TrialTwoRunRules.ALIVE_CAP do
			local item = table.remove(pending, 1)
			if item then
				local point = RUN_POINTS[item.point] or { x = 0, z = 4 }
				table.insert(enemies, makeEnemy(item.kind, point.x, point.z, 1, defs, item.group))
				groupSpawned[item.group] = (groupSpawned[item.group] or 0) + 1
				groupAlive[item.group] = (groupAlive[item.group] or 0) + 1
			end
		end
		updateEnemiesGeneric({ player }, enemies, defs, elapsed, dt, TWO_ENEMY_BOUNDS, groupsOpened)
		if not player.alive then
			break
		end
	end

	return finishSoloRoom(player, cleared)
end

-- Trial Three: Lamp Floor waves, Cold, and the Conductor's three phases.
local function steerThree(
	player: Player,
	enemies: { Enemy },
	boss: any,
	hearthHalf: boolean,
	profile: Profile
): (number, number)
	local function centerPull(vx: number, vz: number): (number, number)
		if not TrialCold.inHearth(player.x, player.z, hearthHalf) then
			local dx, dz = -player.x, -player.z
			local d = math.sqrt(dx * dx + dz * dz)
			if d > 0.01 then
				vx += dx / d * 0.9
				vz += dz / d * 0.9
			end
		elseif flat(player.x, player.z, 0, 0) > 3.5 then
			local d = flat(player.x, player.z, 0, 0)
			vx += -player.x / d * 0.4
			vz += -player.z / d * 0.4
		end
		local mag = math.sqrt(vx * vx + vz * vz)
		if mag < 0.05 then
			return 0, 0
		end
		return vx / mag, vz / mag
	end
	local keepAway = profile.keepAway * player.keepMul
	local attackDist = profile.attackDist * player.attackMul
	if player.coldGrace > 1.0 and not TrialCold.inHearth(player.x, player.z, hearthHalf) then
		local d = flat(player.x, player.z, 0, 0)
		if d > 0.05 then
			return -player.x / d, -player.z / d
		end
	end
	if boss ~= nil and boss.dead ~= true then
		local dx, dz = boss.x - player.x, boss.z - player.z
		local d = math.sqrt(dx * dx + dz * dz)
		if d > attackDist then
			return centerPull(dx / math.max(d, 0.01), dz / math.max(d, 0.01))
		elseif d < keepAway then
			return centerPull(-dx / math.max(d, 0.01), -dz / math.max(d, 0.01))
		elseif profile.strafe and d > 0.1 then
			return centerPull(-dz / d, dx / d)
		end
		return centerPull(0, 0)
	end
	local nearest: Enemy? = nil
	local nearestDist = math.huge
	for _, enemy in enemies do
		local dx, dz = player.x - enemy.x, player.z - enemy.z
		local d = math.sqrt(dx * dx + dz * dz)
		if d < nearestDist then
			nearestDist = d
			nearest = enemy
		end
	end
	if nearest == nil then
		local d = flat(player.x, player.z, 0, 0)
		if d > 0.6 then
			return -player.x / d, -player.z / d
		end
		return 0, 0
	end
	if nearestDist > attackDist then
		if nearestDist <= 10 then
			local dx, dz = nearest.x - player.x, nearest.z - player.z
			return centerPull(dx / nearestDist, dz / nearestDist)
		end
		local d = flat(player.x, player.z, 0, 0)
		if d > 0.6 then
			return -player.x / d, -player.z / d
		end
		return 0, 0
	elseif nearestDist >= keepAway then
		if profile.strafe and nearestDist > 0.1 then
			local dx, dz = nearest.x - player.x, nearest.z - player.z
			return centerPull(-dz / nearestDist, dx / nearestDist)
		end
		return centerPull(0, 0)
	end
	-- Kite: sample eight directions and pick the one with the most room from
	-- the pack while staying on lit ground and away from the arena walls.
	local bestScore = -math.huge
	local bestX, bestZ = 0, 0
	local look = 3.5
	for step = 0, 7 do
		local angle = step * math.pi / 4
		local dirX, dirZ = math.cos(angle), math.sin(angle)
		local nx = clamp(player.x + dirX * look, THREE_BOUNDS.minX, THREE_BOUNDS.maxX)
		local nz = clamp(player.z + dirZ * look, THREE_BOUNDS.minZ, THREE_BOUNDS.maxZ)
		local minDist = math.huge
		for _, enemy in enemies do
			local d = flat(nx, nz, enemy.x, enemy.z)
			if d < minDist then
				minDist = d
			end
		end
		local score = minDist
		if TrialCold.isLit(nx, nz, WICK_POSTS, hearthHalf) then
			score += 1.0
		end
		local wall =
			math.min(nx - THREE_BOUNDS.minX, THREE_BOUNDS.maxX - nx, nz - THREE_BOUNDS.minZ, THREE_BOUNDS.maxZ - nz)
		if wall < 2 then
			score -= (2 - wall) * 0.8
		end
		score -= flat(nx, nz, 0, 0) * 0.06
		if score > bestScore then
			bestScore = score
			bestX, bestZ = dirX, dirZ
		end
	end
	return bestX, bestZ
end

-- Round 134: evade the Conductor's telegraph by movement after the profile's
-- reaction time. This is a movement guess, separate from the seeded dodge roll.
local function bossEvadeDir(
	player: Player,
	boss: any,
	elapsed: number,
	profile: Profile,
	bounds: TrialLogic.Bounds
): (number, number)
	if boss == nil or boss.dead == true or boss.state ~= "Windup" then
		return 0, 0
	end
	local attack = BossData.Attacks[boss.attack]
	if attack == nil then
		return 0, 0
	end
	if elapsed - boss.attackStartedAt < profile.reaction * player.reactMul then
		return 0, 0
	end
	if player.evadeSerial ~= boss.attackSerial then
		if not bossWouldHit(attack, boss, player.x, player.z) then
			return 0, 0
		end
		local dirX, dirZ = 0, 0
		if attack.kind == "line" then
			local perpX, perpZ = -boss.aimZ, boss.aimX
			local lateral = (player.x - boss.x) * perpX + (player.z - boss.z) * perpZ
			local sign = if lateral >= 0 then 1 else -1
			local freeA = TrialLogic.boundsRoom(
				player.x,
				player.z,
				perpX * sign,
				perpZ * sign,
				bounds,
				TrialData.Dodge.EdgeMargin
			)
			local freeB = TrialLogic.boundsRoom(
				player.x,
				player.z,
				-perpX * sign,
				-perpZ * sign,
				bounds,
				TrialData.Dodge.EdgeMargin
			)
			if freeB > freeA then
				sign = -sign
			end
			dirX, dirZ = perpX * sign, perpZ * sign
		else
			local dx, dz = player.x - boss.x, player.z - boss.z
			local d = math.sqrt(dx * dx + dz * dz)
			if d > 0.05 then
				dirX, dirZ = dx / d, dz / d
			else
				dirX, dirZ = 0, -1
			end
		end
		player.evadeSerial = boss.attackSerial
		player.evadeDirX, player.evadeDirZ = dirX, dirZ
	end
	return player.evadeDirX, player.evadeDirZ
end

function Balance.runThree(profile: Profile, seed: number): RoomResult
	local dt = TrialData.TrialThree.Silt.TickSeconds
	local defs: any = TrialData.TrialThree.Enemies
	local waves: any = TrialData.TrialThree.Waves
	local player = newPlayer(1, profile, seed)
	player.x = 0
	player.z = -1.2
	player.searchMode = "none"
	player.searchDone = true
	local enemies: { Enemy } = {}
	local pending: { { { kind: string, point: string } } } = { {}, {}, {}, {} }
	local nextWave = 1
	local wavesStarted = 0
	local hearthHalf = false
	local boss: any = nil
	local elapsed = 0
	local cleared = false
	local ultimate: any = GiftData.Gifts.lamplighter.ultimate
	local ultimateCost = ultimate.cost
	local ultimateWindUp = ultimate.effect.windUp
	local lastTrainLength = GiftData.LastTrain.Length
	local lastTrainHalf = GiftData.LastTrain.HalfWidth
	local playerY = 3
	local bossY = 3.1

	local function resolveLastTrain()
		if not player.lastTrainCasting or elapsed < player.lastTrainResolveAt then
			return
		end
		player.lastTrainCasting = false
		if boss == nil or boss.dead == true then
			return
		end
		if math.abs(bossY - (playerY + 3.0)) > GiftData.LastTrain.MaxHeight then
			return
		end
		if
			not GiftData.inLane(
				player.laneX,
				player.laneZ,
				player.laneDirX,
				player.laneDirZ,
				boss.x,
				boss.z,
				lastTrainLength,
				lastTrainHalf
			)
		then
			return
		end
		local phase = boss.phase
		local weaponBase = TrialLogic.weaponDamage(player.hasIron, player.hasHook)
		local damage = BossData.lastTrainDamage(weaponBase, phase)
		local before = boss.hp
		local after = BossData.lastTrainHp(before, boss.maxHp, phase, damage)
		if before > 1 and before - damage <= 1 then
			player.lastTrainClamped += 1
		end
		boss.hp = after
		boss.attack = ""
		boss.windupLeft = 0
		boss.staggerLeft = math.max(boss.staggerLeft, BossData.lastTrainStagger(phase))
		boss.state = "Stagger"
		boss.stateClock = 0
	end

	local function startBossWindup(now: number)
		local phaseDef = BossData.Phases[boss.phase]
		if phaseDef == nil then
			return
		end
		boss.attackIndex += 1
		local attack = BossData.attackFor(boss.phase, boss.attackIndex)
		if attack == nil then
			return
		end
		local dx, dz = player.x - boss.x, player.z - boss.z
		local d = math.sqrt(dx * dx + dz * dz)
		boss.attack = attack.id
		boss.windupLeft = attack.tell
		boss.attackStartedAt = now
		boss.attackSerial += 1
		boss.aimX = if d > 0.05 then dx / d else boss.faceX
		boss.aimZ = if d > 0.05 then dz / d else boss.faceZ
		boss.faceX, boss.faceZ = boss.aimX, boss.aimZ
		boss.state = "Windup"
		boss.stateClock = 0
		boss.dodgeChecked = false
	end

	local function tickBoss(now: number)
		if boss == nil or boss.dead == true then
			return
		end
		boss.stateClock += dt
		if boss.state == "Enter" then
			boss.faceX, boss.faceZ = 0, 1
			if boss.stateClock >= BossData.EnterSeconds then
				boss.attackIndex = 0
				boss.attackCooldown = 0.6
				boss.state = "Idle"
				boss.stateClock = 0
			end
		elseif boss.state == "Idle" then
			boss.attackCooldown = math.max(0, boss.attackCooldown - dt)
			local dx, dz = player.x - boss.x, player.z - boss.z
			local dist = math.sqrt(dx * dx + dz * dz)
			if dist > 0.05 then
				boss.faceX, boss.faceZ = dx / dist, dz / dist
			end
			if dist > BossData.MoveStopRange and dist > 0.05 then
				local phaseDef = BossData.Phases[boss.phase]
				local speed = if phaseDef ~= nil then phaseDef.moveSpeed else 5
				local step = math.min(dist - BossData.MoveStopRange, speed * dt)
				boss.x = clamp(boss.x + dx / dist * step, -19.5, 19.5)
				boss.z = clamp(boss.z + dz / dist * step, -19.5, 19.5)
			end
			if boss.attackCooldown <= 0 then
				startBossWindup(now)
			end
		elseif boss.state == "Windup" then
			boss.windupLeft -= dt
			if boss.windupLeft <= 0 then
				boss.windupLeft = 0
				local attack = BossData.Attacks[boss.attack]
				if attack ~= nil and bossWouldHit(attack, boss, player.x, player.z) then
					local damage = BossData.damageForSeats(attack.damage, 1)
					damagePlayer(player, damage, "Conductor", now, 5)
				end
				boss.recoverLeft = if attack ~= nil then attack.recovery else 0.7
				boss.attack = ""
				boss.state = "Recover"
				boss.stateClock = 0
			end
		elseif boss.state == "Recover" then
			boss.recoverLeft -= dt
			if boss.recoverLeft <= 0 then
				local phaseDef = BossData.Phases[boss.phase]
				boss.attackCooldown = if phaseDef ~= nil then phaseDef.cadence else 0.7
				boss.state = "Idle"
				boss.stateClock = 0
			end
		elseif boss.state == "Stagger" then
			boss.staggerLeft -= dt
			boss.windupLeft = 0
			if boss.staggerLeft <= 0 then
				boss.staggerLeft = 0
				boss.attackCooldown = 0.35
				boss.state = "Idle"
				boss.stateClock = 0
			end
		end
	end

	local function tickThreePlayer()
		if not player.alive then
			return
		end
		player.swingTimer = math.max(0, player.swingTimer - dt)
		player.flareLock = math.max(0, player.flareLock - dt)
		tickDodgeMotion(player, elapsed, THREE_BOUNDS)
		bandageTick(player, profile)
		resolveLastTrain()
		if
			boss ~= nil
			and boss.dead ~= true
			and not player.lastTrainUsed
			and not player.lastTrainCasting
			and boss.phase == 3
			and player.charge >= ultimateCost
			and boss.hp > 1
		then
			local base = TrialLogic.weaponDamage(player.hasIron, player.hasHook)
			if boss.hp <= BossData.lastTrainDamage(base, 3) then
				player.charge = math.max(0, player.charge - ultimateCost)
				player.lastTrainUsed = true
				player.lastTrainCasting = true
				player.lastTrainResolveAt = elapsed + ultimateWindUp
				player.lastTrainCasts += 1
				player.laneX, player.laneZ = player.x, player.z
				local dx, dz = boss.x - player.x, boss.z - player.z
				local d = math.sqrt(dx * dx + dz * dz)
				if d > 0.05 then
					player.laneDirX, player.laneDirZ = dx / d, dz / d
				else
					player.laneDirX, player.laneDirZ = 0, -1
				end
			end
		end
		local dodgesBefore = player.dodges
		tryDodgeAt(player, profile, enemies, defs, elapsed, THREE_BOUNDS, boss, nil)
		-- Round 136: The Cut Line. In phase 2 and 3, a dodge marks the line for
		-- BossData.LineCut.Window seconds; a second dodge inside the mark takes
		-- the server-owned line damage. The model reads BossData, not a copy.
		if
			player.dodges > dodgesBefore
			and boss ~= nil
			and boss.dead ~= true
			and BossData.lineCutActive(boss.phase)
		then
			if elapsed <= (player.lineMarkUntil or -1) then
				player.health = math.max(0, player.health - BossData.lineCutDamage(1))
				if player.health <= 0 then
					killPlayer(player, "Conductor", elapsed, 5)
				end
			end
			player.lineMarkUntil = elapsed + BossData.LineCut.Window
		end
		if not player.dodging then
			local evadeX, evadeZ = bossEvadeDir(player, boss, elapsed, profile, THREE_BOUNDS)
			if evadeX ~= 0 or evadeZ ~= 0 then
				player.dirX, player.dirZ = evadeX, evadeZ
				player.reactTimer = 0
			else
				player.reactTimer -= dt
				if player.reactTimer <= 0 then
					player.reactTimer = math.max(0.05, profile.reaction * player.reactMul)
					player.dirX, player.dirZ = steerThree(player, enemies, boss, hearthHalf, profile)
				end
			end
			if player.dirX ~= 0 or player.dirZ ~= 0 then
				local step = profile.speed * player.speedMul * dt
				player.x = clamp(player.x + player.dirX * step, THREE_BOUNDS.minX, THREE_BOUNDS.maxX)
				player.z = clamp(player.z + player.dirZ * step, THREE_BOUNDS.minZ, THREE_BOUNDS.maxZ)
			end
		end
		swingAt(player, profile, enemies, defs, elapsed, boss)
		if boss ~= nil and boss.dead == true then
			cleared = true
		end
	end

	while elapsed < 900 and player.alive and not cleared do
		tickThreePlayer()
		if cleared or not player.alive then
			break
		end
		elapsed += dt
		-- Night Bell at 170: the Hearth halves and every wick goes cold.
		if not hearthHalf and elapsed >= TrialThreeRules.NIGHT_BELL_AT then
			hearthHalf = true
		end
		-- Cold tick with the current Hearth size. No wicks are lit in this model.
		local lit = TrialCold.isLit(player.x, player.z, WICK_POSTS, hearthHalf)
		local nextGrace, damage = TrialCold.step(player.coldGrace, lit, dt)
		player.coldGrace = nextGrace
		if damage > 0 then
			player.health = math.max(0, math.floor((player.health - damage) * 10 + 0.5) / 10)
			if player.health <= 0 then
				killPlayer(player, "Cold", elapsed, if boss ~= nil then 5 else wavesStarted)
				break
			end
		end
		-- Queue waves at their real times.
		while nextWave <= #waves do
			local waveDef: any = waves[nextWave]
			if elapsed < waveDef.at then
				break
			end
			local list: { { kind: string, point: string } } = {}
			for _, item in waveDef.spawn do
				table.insert(list, { kind = item.kind, point = item.point })
			end
			pending[nextWave] = list
			wavesStarted = nextWave
			nextWave += 1
		end
		-- Spawn up to the alive cap 6 until 270, and never after the boss enters.
		if elapsed < TrialThreeRules.SPAWN_STOP_AT and boss == nil then
			for waveIndex = 1, #waves do
				local queue = pending[waveIndex]
				while #queue > 0 do
					local open = TrialLogic.spawnAllowed(#queue, #enemies, TrialThreeRules.ALIVE_CAP)
					if open <= 0 then
						break
					end
					for _ = 1, open do
						if #queue == 0 then
							break
						end
						local item = table.remove(queue, 1)
						if item then
							local point = GATE_POINTS[item.point] or { x = 0, z = -19.5 }
							table.insert(enemies, makeEnemy(item.kind, point.x, point.z, waveIndex, defs))
						end
					end
				end
			end
		end
		-- The Conductor enters at 250 and clears the remaining enemies and waves.
		if boss == nil then
			if elapsed >= TrialThreeRules.BOSS_AT then
				boss = {
					x = 0,
					z = -10,
					hp = BossData.healthForSeats(1),
					maxHp = BossData.healthForSeats(1),
					phase = 1,
					state = "Enter",
					stateClock = 0,
					windupLeft = 0,
					recoverLeft = 0,
					attackCooldown = 0,
					attackIndex = 0,
					attack = "",
					aimX = 0,
					aimZ = 1,
					faceX = 0,
					faceZ = 1,
					attackStartedAt = -10,
					attackSerial = 0,
					staggerLeft = 0,
					dodgeChecked = false,
					dead = false,
				}
				enemies = {}
				pending = { {}, {}, {}, {} }
				player.bossPhaseReached = 1
			end
		else
			tickBoss(elapsed)
			if not player.alive then
				break
			end
		end
		if #enemies > 0 then
			updateEnemiesGeneric({ player }, enemies, defs, elapsed, dt, THREE_BOUNDS, wavesStarted)
			if not player.alive then
				break
			end
		end
	end

	return finishSoloRoom(player, cleared and boss ~= nil and boss.dead == true)
end

return Balance
