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
}

type Enemy = {
	kind: string,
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

return Balance
