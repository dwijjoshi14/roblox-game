--!strict
--[[
	Rooms.luau (server/Trial)
	Moved from Services/TrialService.luau. Same functions, same order.
]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local GiftData = require(Shared:WaitForChild("GiftData"))
local Net = require(Shared:WaitForChild("Net"))
local Progress = require(Shared:WaitForChild("Progress"))
local Stats = require(Shared:WaitForChild("Stats"))
local TextData = require(Shared:WaitForChild("TextData"))
local TrialData = require(Shared:WaitForChild("TrialData"))
local TrialLogic = require(Shared:WaitForChild("TrialLogic"))
local TrialTwoRules = require(Shared:WaitForChild("TrialTwoRunRules"))
local DataService = require(script.Parent.Parent:WaitForChild("Services"):WaitForChild("DataService"))
local FlowService = require(script.Parent.Parent:WaitForChild("Services"):WaitForChild("FlowService"))
local TrialSet = require(script.Parent.Parent:WaitForChild("TrialSet"))
local TrialTrain = require(script.Parent.Parent:WaitForChild("TrialTrain"))
local TrialTwoRun = require(script.Parent.Parent:WaitForChild("TrialTwoRun"))

local Hub = require(script.Parent:WaitForChild("Hub"))
type SpawnItem = Hub.SpawnItem
type Trial = Hub.Trial
type Room = Hub.Room

local rooms = Hub.rooms
local trials = Hub.trials
local nextRoomId = 0
local acquireSet: any = nil
local hasFreeSetSlot: any = nil
local latestSet: any = nil
local releaseSet: any = nil
local setFor: any = nil
local activeTick: any = nil
local applyPatronMark: any = nil
local clearEnemies: any = nil
local clearPatronMark: any = nil
local clearSilt: any = nil
local checkMoves: any = nil
local forgiveMove: any = nil
local memberCount: any = nil
local memberList: any = nil
local mirrorHealth: any = nil
local resetHearth: any = nil
local resetWicks: any = nil
local resumeTrial: any = nil
local rootOf: any = nil
local saveRecord: any = nil
local seatCount: any = nil
local send: any = nil
local setEvent: any = nil
local updateDying: any = nil

-- Round 103: Trial Three stays shut for players. A Studio dev flag opened by
-- the dev command "t3 on" lets the menu path be tested while the flag is off.
local function trialThreeOpen(): boolean
	if Config.BuildLampFloor == true then
		return true
	end
	if not RunService:IsStudio() then
		return false
	end
	return game:GetService("ServerScriptService"):GetAttribute("MeridianTrialThree") == true
end

-- Round 106: Trial Two burning-platform rework stays off for players. The
-- config build flag turns it on; in Studio the dev command "t2 on" opens it.
local function trialTwoReworkOpen(): boolean
	if Config.BuildTrialTwoRework == true then
		return true
	end
	if not RunService:IsStudio() then
		return false
	end
	return game:GetService("ServerScriptService"):GetAttribute("MeridianTrialTwoRun") == true
end

-- Round 50: deck staging colours. The span wears the deck dark until 85 s, then
-- turns the kiosk gold as Neon.
local DECK_DARK = Color3.fromRGB(20, 23, 29)

-- Round 50: put the deck back to its whole state on every Trial Two start: the
-- four break parts solid and opaque, the span in the deck look.
local function resetPlatform(set: TrialSet.Handles)
	for _, part in set.nearParts do
		part.Transparency = 0
		part.CanCollide = true
	end
	local span = set.evenSpan
	span.Color = DECK_DARK
	span.Material = Enum.Material.SmoothPlastic
	span.Reflectance = 0.38
end

-- Bounds for dodge and knockback (TrialLogic.boundsRoom): the whole platform
-- before the 150 s break, the far deck after. Round 49 had no bounds on the
-- Trial Two set, so clearRun errored on bounds.minX and bounds.minZ.
local function roomBounds(room: Room): TrialLogic.Bounds
	local set = setFor(room)
	if set == nil then
		return { minX = -100, maxX = 100, minZ = -100, maxZ = 100, floorY = 0, ceilY = 100 }
	end
	if room.trialId == "trial-two" then
		return if room.broken then set.farBounds else set.bounds
	end
	return set.bounds
end

local function emitMotes(set: any, pos: Vector3, count: number)
	set.ashPart.CFrame = CFrame.new(pos.X, pos.Y, pos.Z)
	set.ashEmitter:Emit(count)
	set.ashPart.CFrame = set.ashHome
end

local function teleportToSpawn(player: Player, spawn: CFrame)
	local character = player.Character
	if character then
		character:PivotTo(spawn)
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			-- Round 121 ST-01: respawn/teleport health comes from the trial stats.
			local active = trials[player]
			local maxHealth = if active ~= nil then active.maxHealth else TrialData.Health.Max
			humanoid.MaxHealth = maxHealth
			humanoid.Health = maxHealth
		end
		forgiveMove(player, trials[player], "teleport")
		return
	end
	task.spawn(function()
		local newCharacter = player.CharacterAdded:Wait()
		task.wait(0.05)
		if newCharacter.Parent then
			newCharacter:PivotTo(spawn)
			forgiveMove(player, trials[player], "teleport")
		end
	end)
end

local function waitForCharacter(player: Player, timeout: number): Model?
	local started = os.clock()
	while os.clock() - started < timeout do
		local character = player.Character
		if character ~= nil and character.Parent ~= nil and character:FindFirstChild("HumanoidRootPart") ~= nil then
			return character
		end
		task.wait(0.05)
	end
	return nil
end

-- Round 110: before the teleport, ask streaming for the destination site and
-- wait for the room folder and floor. After the teleport, check the character
-- landed inside the room bounds and retry if it is above or beside it.
local function landMember(room: Room, player: Player, trial: Trial): boolean
	local set = setFor(room)
	if set == nil then
		return false
	end
	local character = waitForCharacter(player, 10)
	if character == nil then
		return false
	end
	local started = os.clock()
	local partsReady = false
	while os.clock() - started < 5 do
		local folder = set.folder
		if folder ~= nil and folder.Parent == workspace then
			for _, child in folder:GetDescendants() do
				if child:IsA("BasePart") then
					partsReady = true
					break
				end
			end
		end
		if partsReady then
			break
		end
		task.wait(0.05)
	end
	if not partsReady then
		return false
	end
	if trials[player] ~= trial or trial.closed or player.Parent ~= Players then
		return false
	end
	if workspace.StreamingEnabled then
		local target = trial.spawn.Position
		local ok, err = pcall(function()
			player:RequestStreamAroundAsync(target, 4)
		end)
		if not ok then
			warn(`[TrialRoom] stream request failed room={room.id}: {err}`)
		end
	end
	if trials[player] ~= trial or trial.closed or player.Parent ~= Players then
		return false
	end
	local landed = waitForCharacter(player, 10)
	if landed == nil then
		return false
	end
	local bounds = set.bounds
	for _ = 1, 3 do
		local humanoid = landed:FindFirstChildOfClass("Humanoid")
		if humanoid then
			-- Round 121 ST-01: the trial's real max health (base + Health steps).
			humanoid.MaxHealth = trial.maxHealth
			humanoid.Health = trial.maxHealth
		end
		landed:PivotTo(trial.spawn)
		forgiveMove(player, trial, "teleport")
		task.wait(0.2)
		local root = landed:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			local p = root.Position
			local inside = p.X >= bounds.minX - 1
				and p.X <= bounds.maxX + 1
				and p.Z >= bounds.minZ - 1
				and p.Z <= bounds.maxZ + 1
				and p.Y >= bounds.floorY - 1.5
				and p.Y <= bounds.ceilY + 2
			if inside then
				return true
			end
		end
	end
	return false
end

local function resetFlareSet(room: Room)
	local set = setFor(room)
	if set == nil then
		return
	end
	if set.flareZone ~= nil then
		set.flareZone.Transparency = 1
	end
	if set.flareCore ~= nil then
		set.flareCore.Transparency = 1
	end
	if set.flareLight ~= nil then
		set.flareLight.Brightness = 0
	end
end

-- ------------------------------------------------------------------ rooms and members

local function detachMember(trial: Trial)
	local room = trial.room
	if room == nil then
		return
	end
	if room.members[trial.player] == trial then
		room.members[trial.player] = nil
		if room.phase == "Active" then
			-- A Bearer who falls or leaves costs the room its team bonus.
			room.allStanding = false
		end
	end
end

local function freeSlot(room: Room): number
	local used: { [number]: boolean } = {}
	for _, member in room.members do
		used[member.slot] = true
	end
	for i = 0, TrialData.MaxPlayers - 1 do
		if not used[i] then
			return i
		end
	end
	return 0
end

local function createRoom(trialId: string, def: any): Room?
	if not hasFreeSetSlot() then
		return nil
	end
	nextRoomId += 1
	local roomId = nextRoomId
	local entry = acquireSet(roomId, trialId)
	if entry == nil then
		return nil
	end
	local waveCount = #def.Waves
	local pending: { { SpawnItem } } = {}
	local spawned: { number } = {}
	local waveCleared: { boolean } = {}
	for i = 1, waveCount do
		pending[i] = {}
		spawned[i] = 0
		waveCleared[i] = false
	end
	local spots: { [string]: boolean } = {}
	if trialId == "trial-one" then
		for _, spot in TrialData.Search.Spots do
			spots[spot.id] = false
		end
	end
	local room: Room = {
		id = roomId,
		trialId = trialId,
		def = def,
		phase = "Active",
		origin = entry.origin,
		folderName = entry.folderName,
		ready = false,
		members = {},
		elapsed = 0,
		wave = 0,
		nextWave = 1,
		pending = pending,
		spawned = spawned,
		waveCleared = waveCleared,
		gapOpen = false,
		broken = false,
		extraSeats = 0,
		allySpan = 0,
		spanCount = 0,
		spanShadows = 0,
		spanState = "none",
		spanLit = false,
		spanFlicker = 0,
		spanEmpty = 0,
		tollDue = false,
		toll = 0,
		coreCutDone = false,
		enemies = {},
		dying = {},
		nextEnemyId = 0,
		enemyDirty = false,
		enemySentAt = 0,
		enemySentAny = false,
		paused = false,
		pausedAt = 0,
		finalWarned = false,
		allStanding = true,
		spots = spots,
		wickLit = { false, false, false, false },
		hearthHalf = false,
		bossPhase = false,
		-- Round 126 BOS-01: The Conductor state and ending flag.
		boss = nil,
		bossDefeated = false,
		twoRework = false,
		runFireX = TrialTwoRules.FIRE_START_X,
		panelWarned = {},
		panelDropped = {},
		runGroups = {},
		runGroupSpawned = {},
		runGroupAlive = {},
		runGroupCleared = {},
		runGroupsCleared = 0,
		runDoorOpen = false,
		giftDust = {},
	}
	rooms[room.id] = room
	return room
end

-- Round 51: Trial Two shares rooms like Trial One. Oldest open Active room of
-- the same trial with a free seat (round 51: real Bearers plus simulated seats).
-- Round 128 QA-01: Trial Three shares rooms the same way, so real 2 and 4
-- client rooms seat one party and the Conductor scales from the room seats.
local function findOpenRoom(trialId: string): Room?
	if trialId ~= "trial-one" and trialId ~= "trial-two" and trialId ~= "trial-three" then
		return nil
	end
	local oldest: Room? = nil
	for _, room in rooms do
		if
			room.trialId == trialId
			and room.phase == "Active"
			and seatCount(room) < TrialData.MaxPlayers
			and (oldest == nil or room.id < oldest.id)
		then
			oldest = room
		end
	end
	return oldest
end

local function makeMember(player: Player, room: Room, trialId: string, def: any, progress: any, retry: boolean): Trial
	local isTwo = trialId == "trial-two"
	local set = setFor(room)
	local slot = freeSlot(room)
	local spawn: CFrame
	if isTwo then
		if room.twoRework then
			-- Round 106: run start on panel 1. A mid-run join lands ahead of the fire.
			local startX = if room.elapsed > 0
				then math.max(TrialTwoRules.START_X, room.runFireX + 2)
				else TrialTwoRules.START_X
			startX = math.min(startX, TrialTwoRules.DOOR_X - 2)
			local site = if set ~= nil and set.origin ~= nil then set.origin else CFrame.identity
			spawn = site * CFrame.new(startX, 3, 4 + (slot - 1.5) * 0.8)
		else
			-- Round 51: four spawns on the near deck. A Bearer who joins a room
			-- after the 150 s break lands on the far deck's matching slot.
			local list = if room.broken then set.farSpawns else set.spawns
			spawn = list[slot + 1] or list[1]
		end
	else
		spawn = set.spawns[slot + 1] or set.spawns[1]
	end
	local flares = if isTwo
		then TrialLogic.trialTwoFlares(def.Flare.Count, progress.trialTwoPatron, progress.kiosk.signalFlare == true)
		else def.Flare.Count
	-- Round 121 ST-01: the server derives all four trial numbers from the save's
	-- bought stat levels once, at join. Nothing here reads the client.
	local statValues = Stats.trialValues(def, progress.stats)
	-- Round 122 GFT-01: the saved hub Patron pick chooses the active gift.
	local patronPick = GiftData.normalizePick(progress.patronPick)
	local activeGift = GiftData.activeFor(patronPick)
	local trial: Trial = {
		player = player,
		room = room,
		trialId = trialId,
		def = def,
		phase = "Active",
		health = statValues.maxHealth,
		maxHealth = statValues.maxHealth,
		walkSpeed = statValues.walkSpeed,
		dodgeCooldown = statValues.dodgeCooldown,
		bandageTime = statValues.bandageTime,
		flares = flares,
		hasHook = false,
		bonusBandages = 0,
		lastSwing = -10,
		lastSwingIndex = 0,
		swing = 1,
		swingTurnActive = false,
		swingTurnFromX = 0,
		swingTurnFromZ = -1,
		swingTurnToX = 0,
		swingTurnToZ = -1,
		swingBuffered = false,
		swingBufferedAt = -10,
		counterHit = false,
		poiseBreak = false,
		line = if retry then def.Lines.Retry else def.Lines.Arrived,
		eventId = 0,
		event = TrialData.Events.Start,
		paused = room.paused,
		pausedAt = room.pausedAt,
		dirty = true,
		sentAt = 0,
		patronDone = if trialId == "trial-one" then progress.patron ~= "" else false,
		patronChosen = if trialId == "trial-one" then progress.patron else "",
		aftermathStage = "",
		aftermathDone = false,
		aftermathChoice = "",
		aftermathGain = 0,
		aftermathPlain = false,
		hitId = 0,
		hitX = 0,
		hitY = 0,
		hitZ = 0,
		flareId = 0,
		fxX = 0,
		fxY = 0,
		fxZ = 0,
		closed = false,
		reward = 0,
		toll = 0,
		spawn = spawn,
		slot = slot,
		joinedAtElapsed = room.elapsed,
		lastBandage = -10,
		dodgeStart = -10,
		dodgeChain = 0,
		dodgeWindedUntil = -10,
		dodgeX = 0,
		dodgeZ = 1,
		lineMarkUntil = -10,
		lineMarkX = 0,
		lineMarkY = 0,
		lineMarkZ = 0,
		lineMarkDirX = 0,
		lineMarkDirZ = -1,
		lineCutUntil = -10,
		move = nil,
		knockUsed = 0,
		knockWindow = 0,
		knockAt = -10,
		hurtUntil = -10,
		hurtX = 0,
		hurtZ = 0,
		coldGrace = 0,
		moveReady = false,
		moveSeeded = false,
		moveRoot = nil,
		moveX = 0,
		moveY = 0,
		moveZ = 0,
		moveAt = 0,
		moveGraceUntil = 0,
		moveGraceState = "walk",
		moveViolations = 0,
		moveFirstAt = 0,
		moveBlockedUntil = 0,
		moveLastDistance = 0,
		moveLastState = "walk",
		-- Round 122 GFT-01: Charge starts at 0, no cooldown or ring active.
		charge = 0,
		patronPick = patronPick,
		equippedGift = if activeGift ~= nil then activeGift.id else "",
		giftCooldownUntil = -10,
		giftRingUntil = 0,
		giftRingX = 0,
		giftRingY = 0,
		giftRingZ = 0,
		giftRingRadius = 0,
		giftRingSlow = 0,
		giftRingId = 0,
		giftUltimateUsed = false,
		giftMarkId = -1,
		giftMarkHits = 0,
		giftMarkX = 0,
		giftMarkY = 0,
		giftMarkZ = 0,
		compoundSeconds = 0,
		compoundStacks = 0,
		compoundBonus = 0,
		giftDecoyId = 0,
		giftDecoyUntil = 0,
		giftDecoyX = 0,
		giftDecoyY = 0,
		giftDecoyZ = 0,
		giftDustId = 0,
		giftDustUntil = 0,
		giftDustX = 0,
		giftDustY = 0,
		giftDustZ = 0,
		giftDustRadius = 0,
		giftDustSlow = 0,
		giftRepeatId = 0,
		giftRepeatX = 0,
		giftRepeatY = 0,
		giftRepeatZ = 0,
		giftRepeatDamage = 0,
		giftLaneId = 0,
		giftLaneX = 0,
		giftLaneY = 0,
		giftLaneZ = 0,
		giftLaneDirX = 0,
		giftLaneDirZ = -1,
		giftLaneLength = 0,
		giftLaneHalfWidth = 0,
		ultPendingAt = 0,
		giftPassive = "",
		giftCastId = "",
	}
	return trial
end

local function startTrial(player: Player, trialId: string, retry: boolean): boolean
	local record = DataService.get(player)
	if record == nil then
		return false
	end
	local def = TrialData.getTrial(trialId)
	local progress = Progress.sanitize(record.data.progress)
	if trialId == "trial-two" and not Progress.isTrialTwoUnlocked(progress) then
		return false
	end
	if trialId == "trial-three" and (not trialThreeOpen() or not Progress.isTrialThreeUnlocked(progress)) then
		return false
	end
	local old = trials[player]
	if old then
		detachMember(old)
		old.phase = "Idle"
		old.closed = true
		clearSilt(old)
		trials[player] = nil
	end
	if trialId == "trial-one" then
		-- First run: 40 Marks once, so a bandage is buyable before wave 1.
		if not progress.purseGranted then
			progress.marks, progress.purseGranted = TrialLogic.claimStartingPurse(progress.marks, progress.purseGranted)
			record.data.progress = progress
			DataService.touch(player)
			task.spawn(function()
				saveRecord(player)
			end)
		end
	elseif trialId == "trial-two" and not progress.trialTwoPurseGranted then
		-- First Trial Two run: 60 Marks once. The carried purse is untouched.
		progress.marks, progress.trialTwoPurseGranted =
			TrialLogic.claimTrialTwoPurse(progress.marks, progress.trialTwoPurseGranted)
		record.data.progress = progress
		DataService.touch(player)
		task.spawn(function()
			saveRecord(player)
		end)
	end
	-- The accepted Patron's Mark travels with the saved run.
	if progress.patronMarkHeld and TrialLogic.hasPatronMark(progress.patron) then
		applyPatronMark(player, progress.patron)
	else
		clearPatronMark(player)
	end
	-- Round 51: a new Trial Two room starts on a whole deck. A Bearer who joins
	-- an open Trial Two room keeps its deck state (gold span or broken deck).
	local open = findOpenRoom(trialId)
	local newRoom = open == nil
	local room: Room? = open
	if room == nil then
		room = createRoom(trialId, def)
	end
	if room == nil then
		-- Round 110: both room slots are live. Refuse with one clear line and
		-- put the menu back so the player is not stuck in Playing.
		FlowService.openMenu(player)
		Net.TrialStart:FireClient(player, { message = TextData.Trial.Lines.Busy })
		return false
	end
	local roomNow: Room = room :: Room
	if newRoom then
		if trialId == "trial-two" then
			roomNow.twoRework = trialTwoReworkOpen()
		end
		-- Round 51: a new Trial Two room starts on a whole deck. A Bearer who joins
		-- an open Trial Two room keeps its deck state (gold span or broken deck).
		if trialId == "trial-two" then
			local pset = setFor(roomNow)
			if roomNow.twoRework then
				TrialTwoRun.activate(pset)
				roomNow.panelWarned = {}
				roomNow.panelDropped = {}
				roomNow.runGroups = {}
				for i = 1, TrialTwoRules.PANEL_COUNT do
					roomNow.panelWarned[i] = false
					roomNow.panelDropped[i] = false
				end
				for g = 1, #TrialTwoRules.GROUPS do
					roomNow.runGroups[g] = false
					roomNow.runGroupSpawned[g] = 0
					roomNow.runGroupAlive[g] = 0
					roomNow.runGroupCleared[g] = false
				end
				roomNow.runGroupsCleared = 0
				roomNow.runDoorOpen = false
				roomNow.runFireX = TrialTwoRules.FIRE_START_X
				roomNow.pending[1] = {}
				TrialTwoRun.setFire(pset, TrialTwoRules.FIRE_START_X)
			else
				resetPlatform(pset)
			end
		end
		-- Round 104: a fresh Lamp Floor run starts with every Wick Post cold.
		if trialId == "trial-three" then
			local pset = setFor(roomNow)
			resetWicks(pset)
			resetHearth(pset)
		end
	end
	local trial = makeMember(player, roomNow, trialId, def, progress, retry)
	-- A shared run is never held: joining a paused solo room resumes it at once.
	if roomNow.paused then
		for _, owner in roomNow.members do
			resumeTrial(owner)
			break
		end
		trial.paused = roomNow.paused
		trial.pausedAt = roomNow.pausedAt
	end
	roomNow.members[player] = trial
	trials[player] = trial
	task.spawn(function()
		local landed = landMember(roomNow, player, trial)
		if trials[player] ~= trial or trial.closed then
			return
		end
		if not landed then
			teleportToSpawn(player, trial.spawn)
		end
		forgiveMove(player, trial, "teleport")
		trial.moveReady = true
		if newRoom then
			roomNow.ready = true
		end
		mirrorHealth(player, trial.health)
		setEvent(trial, TrialData.Events.Start)
		send(player, trial, true)
	end)
	return true
end

-- Leave the trial and return to the menu scene. Stops the run and its audio on the client.
local function returnToPlatform(player: Player, trial: Trial)
	if trial.phase == "Active" then
		if trial.trialId ~= "trial-three" then
			return
		end
		-- Round 103: leaving the empty Lamp Floor returns the player to the platform.
		trial.phase = "Idle"
		trial.closed = true
		local room = trial.room
		if room then
			room.members[player] = nil
			if memberCount(room) == 0 then
				clearEnemies(room)
				rooms[room.id] = nil
				releaseSet(room.id)
			end
		end
		trial.dirty = true
		send(player, trial, true)
		trials[player] = nil
		FlowService.openMenu(player)
		return
	end
	local room = trial.room
	if room then
		if room.members[player] == trial then
			room.members[player] = nil
			if room.phase == "Active" then
				room.allStanding = false
			end
		end
		if memberCount(room) == 0 then
			resetFlareSet(room)
			clearEnemies(room)
			rooms[room.id] = nil
			releaseSet(room.id)
		end
	end
	trial.phase = "Idle"
	trial.closed = true
	trial.line = ""
	trial.dirty = true
	send(player, trial, true)
	trials[player] = nil
	FlowService.openMenu(player)
end

-- ------------------------------------------------------------------ clock tick

-- Walls, glass and doors hold the Bearers in. This is the safety net: a Bearer
-- who somehow ends up outside the carriage is set back on their seat mark.
local function keepInside(room: Room, set: TrialTrain.Handles)
	local bounds = set.bounds
	for _, member in memberList(room) do
		local root = rootOf(member.player)
		if root then
			local p = root.Position
			if
				p.X < bounds.minX - 1
				or p.X > bounds.maxX + 1
				or p.Z < bounds.minZ - 1
				or p.Z > bounds.maxZ + 1
				or p.Y < bounds.floorY - 2
				or p.Y > bounds.ceilY + 2
			then
				teleportToSpawn(member.player, member.spawn)
			end
		end
	end
end

local function runTick(dt: number)
	-- Leaving or dropping out ends that Bearer's run by the normal remove rule.
	for player, trial in trials do
		if player.Parent ~= Players then
			trial.paused = false
			trial.pausedAt = 0
			detachMember(trial)
			clearSilt(trial)
			trials[player] = nil
		end
	end
	-- A shared run is never held: if a second Bearer joins the room, resume at
	-- once. Round 45: judged per room, and a hold is capped at five minutes so
	-- a paused room cannot squat on the shared set forever.
	for _, trial in trials do
		if trial.phase == "Active" and trial.paused then
			local heldTooLong = trial.room.pausedAt > 0 and os.clock() - trial.room.pausedAt > 300
			if seatCount(trial.room) > 1 or heldTooLong then
				resumeTrial(trial)
			end
		end
	end
	-- One shared clock per room: tick each room once, however many Bearers stand in it.
	local tickRooms: { [Room]: boolean } = {}
	for _, trial in trials do
		if trial.phase == "Active" and not trial.paused then
			tickRooms[trial.room] = true
		end
	end
	for room in tickRooms do
		if room.phase == "Active" and not room.paused and room.ready then
			checkMoves(room)
			activeTick(room, dt)
		end
	end
	for _, room in rooms do
		if room.phase ~= "Active" or not room.paused then
			updateDying(room, dt)
		end
	end
	-- Round 45: send on change only. Clear/Fail cards used to resend five
	-- times a second forever; every state change already sets dirty.
	for player, trial in trials do
		if trials[player] == trial and trial.dirty then
			send(player, trial, false)
		end
	end
end

local Rooms = {}

function Rooms.install(S: any)
	S.trialThreeOpen = trialThreeOpen
	S.trialTwoReworkOpen = trialTwoReworkOpen
	S.resetPlatform = resetPlatform
	S.roomBounds = roomBounds
	S.emitMotes = emitMotes
	S.teleportToSpawn = teleportToSpawn
	S.resetFlareSet = resetFlareSet
	S.detachMember = detachMember
	S.freeSlot = freeSlot
	S.createRoom = createRoom
	S.findOpenRoom = findOpenRoom
	S.makeMember = makeMember
	S.startTrial = startTrial
	S.returnToPlatform = returnToPlatform
	S.keepInside = keepInside
	S.runTick = runTick
	S.getHandles = function(): TrialTrain.Handles?
		return latestSet("trial-one")
	end
	S.getPlatformHandles = function(): TrialSet.Handles?
		return latestSet("trial-two")
	end
end

function Rooms.bind(S: any)
	acquireSet = S.acquireSet
	hasFreeSetSlot = S.hasFreeSetSlot
	latestSet = S.latestSet
	releaseSet = S.releaseSet
	setFor = S.setFor
	activeTick = S.activeTick
	applyPatronMark = S.applyPatronMark
	clearEnemies = S.clearEnemies
	clearPatronMark = S.clearPatronMark
	clearSilt = S.clearSilt
	checkMoves = S.checkMoves
	forgiveMove = S.forgiveMove
	memberCount = S.memberCount
	memberList = S.memberList
	mirrorHealth = S.mirrorHealth
	resetHearth = S.resetHearth
	resetWicks = S.resetWicks
	resumeTrial = S.resumeTrial
	rootOf = S.rootOf
	saveRecord = S.saveRecord
	seatCount = S.seatCount
	send = S.send
	setEvent = S.setEvent
	updateDying = S.updateDying
end

return Rooms
