--!strict
--[[
	TrialService.luau (server)
	Owns Trial One: "Next Stop" (inside the train through the tunnel) and keeps
	Trial Two: "The Long Platform" working on the platform set. Server
	authoritative for the shared room clock, waves, enemies, damage, flares,
	health, Marks, search spots, kiosk sales, the Patron choice and every
	autosave beat.

	Rooms:
	  Trial One and Trial Two each seat up to 4 Bearers in one shared room with
	  one shared clock and one shared wave list. A newcomer joins the oldest
	  open Active room of the same trial (fewer than 4 seats); otherwise a new
	  room starts. Round 51: Trial Two is a shared room too, with 4 spawn CFrames
	  on the near deck and 4 far-deck spawns once the deck breaks at 150 s.
	  A Bearer who falls leaves the room but their seat is still theirs to retry;
	  the others can still clear, without the team bonus.

	Flow:
	  FlowSignals.TrialRequested -> startTrial(player)
	  Every 0.1 s: advance the room clock, spawn waves at 0:20 / 0:45 / 1:18 /
	  1:40 (alive cap 8), move and attack Silt, Loam and Moth, check wave
	  clears, autosave Wave1..Wave3, check the 2:00 clock, autosave TrialClear
	  and pay 150 Marks (plus 25 when everyone still stands).

	Client actions arrive on Net.TrialAction: Swing, Flare, Bandage, Search,
	BuyBandage, BuyBaton, BuySignal, Decline, AcceptPatron, Pause, Retry,
	StepThrough, ReturnToPlatform. State goes back on Net.TrialState as a
	snapshot. The client never decides a number.
--]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Aftermath = require(Shared:WaitForChild("Aftermath"))
local Config = require(Shared:WaitForChild("Config"))
local HubLogic = require(Shared:WaitForChild("HubLogic"))
local Net = require(Shared:WaitForChild("Net"))
local Progress = require(Shared:WaitForChild("Progress"))
local TextData = require(Shared:WaitForChild("TextData"))
local TrialData = require(Shared:WaitForChild("TrialData"))
local TrialLogic = require(Shared:WaitForChild("TrialLogic"))
local TrialCold = require(Shared:WaitForChild("TrialCold"))
local TrialThreeRules = require(Shared:WaitForChild("TrialThreeRules"))
local TrialTwoRules = require(Shared:WaitForChild("TrialTwoRunRules"))

local DataService = require(script.Parent:WaitForChild("DataService"))
local FlowService = require(script.Parent:WaitForChild("FlowService"))
local RateLimiter = require(script.Parent.Parent:WaitForChild("RateLimiter"))
local FlowSignals = require(script.Parent.Parent:WaitForChild("FlowSignals"))
local TrialSet = require(script.Parent.Parent:WaitForChild("TrialSet"))
local TrialTrain = require(script.Parent.Parent:WaitForChild("TrialTrain"))
local TrialLampFloor = require(script.Parent.Parent:WaitForChild("TrialLampFloor"))
local TrialTwoRun = require(script.Parent.Parent:WaitForChild("TrialTwoRun"))
local DevShared = require(Shared:WaitForChild("DevHook"))
local DevHook = require(script.Parent.Parent:WaitForChild("DevHook"))

type EnemyState = "Walk" | "Windup"

type Enemy = {
	id: number,
	wave: number,
	kind: string,
	rig: any,
	look: any,
	pos: Vector3,
	hp: number,
	state: EnemyState,
	windupLeft: number,
	stunLeft: number,
	attackCooldown: number,
	bob: number,
	charging: boolean,
	hurtLeft: number,
	-- Round 105: seconds before this Soot can snuff another lit post.
	snuffLock: number?,
	poseBase: CFrame,
	-- Round 53: true on the wave 3 Trial Two Loam at SpanEdge (the Warden).
	warden: boolean,
}

type DyingEnemy = {
	rig: any,
	look: any,
	base: CFrame,
	elapsed: number,
	seed: number,
}

type Phase = "Idle" | "Active" | "Clear" | "Fail"

-- Round 48: one server driven straight move for a Bearer: a dodge step or a
-- knockback push, advanced on Heartbeat from the start to the target point.
type Move = {
	kind: string,
	startedAt: number,
	duration: number,
	fromX: number,
	fromZ: number,
	toX: number,
	toZ: number,
}

type SpawnItem = { kind: string, point: string, warden: boolean? }

type Trial = {
	player: Player,
	room: Room,
	trialId: string,
	def: any,
	phase: Phase,
	clearAt: number?,
	health: number,
	flares: number,
	hasHook: boolean,
	bonusBandages: number,
	lastSwing: number,
	-- Round 47: index of the last swing (1..3) and the swing that made the
	-- current event (sent to the client for the hitstop length and the pose).
	lastSwingIndex: number,
	swing: number,
	line: string,
	eventId: number,
	event: string,
	paused: boolean,
	pausedAt: number,
	dirty: boolean,
	sentAt: number,
	patronDone: boolean,
	patronChosen: string,
	-- Round 18 reward aftermath: stage ("", "notice" or "patron"), whether the
	-- patron choice is made, which one, and the Marks it paid.
	aftermathStage: string,
	aftermathDone: boolean,
	aftermathChoice: string,
	aftermathGain: number,
	-- Round 27: close card reads the plain line when no fall was carried.
	aftermathPlain: boolean,
	hitId: number,
	hitX: number,
	hitY: number,
	hitZ: number,
	flareId: number,
	fxX: number,
	fxY: number,
	fxZ: number,
	closed: boolean,
	reward: number,
	-- Round 52: Even Span Toll taken off this member's clear reward (0 or 20).
	toll: number,
	spawn: CFrame,
	slot: number,
	-- Round 45: room clock when this member joined. Clear rewards only pay
	-- members who were present for the run, not last-second joiners.
	joinedAtElapsed: number,
	lastBandage: number,
	-- Round 48: dodge and hit response. dodgeStart is the last dodge start
	-- (cooldown and i-frames read from it), move is the active step or push,
	-- knockUsed/knockWindow/knockAt hold the shared knockback budget and
	-- hurtUntil is the recovery window that absorbs follow-up hits.
	dodgeStart: number,
	dodgeX: number,
	dodgeZ: number,
	move: Move?,
	knockUsed: number,
	knockWindow: number,
	knockAt: number,
	hurtUntil: number,
	hurtX: number,
	hurtZ: number,
	-- Round 104: seconds spent in the dark on Trial Three (Cold grace).
	coldGrace: number,
}

type Room = {
	id: number,
	trialId: string,
	def: any,
	phase: Phase,
	members: { [Player]: Trial },
	elapsed: number,
	wave: number,
	nextWave: number,
	pending: { { SpawnItem } },
	spawned: { number },
	waveCleared: { boolean },
	-- Round 50: deck staging flags. gapOpen flips once at 85 s (span turns
	-- gold Neon), broken flips once at 150 s (span and near deck off, Bearers
	-- moved to the far deck, near enemies gone).
	gapOpen: boolean,
	broken: boolean,
	-- Round 51: Studio dev only. Seats filled by simulated allies so one client
	-- can prove 2 to 4 Bearer rooms. Always 0 in live play.
	extraSeats: number,
	-- Round 52: Even Span state. spanCount is standing Bearers on the span
	-- (real Bearers plus allySpan, Studio dev only); spanShadows is 0 or 1
	-- (lit second shadow); spanState is "none", "hold" or "credit" (the
	-- 1.5 s flicker before Toll); spanLit is the shadow; spanFlicker is the
	-- seconds left of the Neon flicker; spanEmpty is the seconds nobody stood
	-- on the span; tollDue is the once-per-run Toll credit; toll is the Marks
	-- the clear takes off each earning Bearer (0 or 20).
	allySpan: number,
	spanCount: number,
	spanShadows: number,
	spanState: string,
	spanLit: boolean,
	spanFlicker: number,
	spanEmpty: number,
	tollDue: boolean,
	toll: number,
	-- Round 53: the Warden core cut pays once per run. coreCutDone flips when
	-- a warden enemy dies and stays true for the rest of the room.
	coreCutDone: boolean,
	enemies: { Enemy },
	dying: { DyingEnemy },
	nextEnemyId: number,
	paused: boolean,
	pausedAt: number,
	finalWarned: boolean,
	allStanding: boolean,
	spots: { [string]: boolean },
	-- Round 104: which of the four Wick Posts are lit (index matches the set).
	wickLit: { boolean },
	-- Round 105: true after the Night Bell halves the Hearth to 4 x 4.
	hearthHalf: boolean,
	-- Round 106: Trial Two burning-platform run state.
	twoRework: boolean,
	runFireX: number,
	panelWarned: { boolean },
	panelDropped: { boolean },
	runGroups: { boolean },
}

local TrialService = {}

local trainHandles: TrialTrain.Handles? = nil
local platformHandles: TrialSet.Handles? = nil
local lampFloorHandles: TrialLampFloor.Handles? = nil
local trials: { [Player]: Trial } = {}
local rooms: { [number]: Room } = {}
local nextRoomId = 0
local limitAction = RateLimiter.new(30, 1)

-- Spawn sides per Trial Two wave.
local WAVE_POINTS: { [number]: { string } } = {
	[1] = { "CarriageFront", "CarriageFront" },
	[2] = { "CarriageFront", "PlatformRight", "CarriageRear" },
	[3] = { "CarriageFront", "PlatformLeft", "PlatformRight" },
}

local function trainSet(): TrialTrain.Handles
	if trainHandles == nil then
		trainHandles = TrialTrain.build()
	end
	return trainHandles :: TrialTrain.Handles
end

local function platformSet(): TrialSet.Handles
	if platformHandles == nil then
		platformHandles = TrialSet.build()
	end
	return platformHandles :: TrialSet.Handles
end

-- Round 102: Trial Three set cache. Round 103: built on the first entry into
-- Trial Three, never at boot, so the boot thread stays light.
local function lampFloorSet(): TrialLampFloor.Handles
	if lampFloorHandles == nil then
		lampFloorHandles = TrialLampFloor.build()
		local built = lampFloorHandles :: TrialLampFloor.Handles
		print(
			`[TrialService] Trial Three Lamp Floor on entry: {built.parts} parts, {built.lights} lights, {built.emitters} emitters`
		)
	end
	return lampFloorHandles :: TrialLampFloor.Handles
end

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

-- Trial Two runs on the long platform. The Trial One carriage set is removed from
-- the world so it never sits beside the platform. The cache is cleared so a later
-- Trial One run builds the carriage again.
local function removeTrainSet()
	-- Round 45: one physical set is shared by every room. Destroying the
	-- carriage while a Trial One room is Active would delete its enemy rigs
	-- mid-run, so the set stays until that room ends (a later Trial Two start
	-- or the next Trial One build tidies it).
	for _, room in rooms do
		if room.trialId == "trial-one" and room.phase == "Active" then
			for _ in room.members do
				return
			end
		end
	end
	trainHandles = nil
	local existing = workspace:FindFirstChild("TrialOneSet")
	if existing then
		existing:Destroy()
	end
end

-- Each trial has its own set folder: the train for Trial One, the platform for Trial Two.
-- Round 104: Wick Post lit and cold looks. No new part or light: the post's
-- existing lens light turns warm gold and reaches across the 7 stud pool.
local WICK_COLD = Color3.fromRGB(214, 228, 236)
local WICK_GOLD = Color3.fromRGB(255, 200, 87)

local function paintWick(post: TrialLampFloor.WickPostHandle, lit: boolean)
	post.lens.Color = if lit then WICK_GOLD else WICK_COLD
	post.light.Color = if lit then WICK_GOLD else WICK_COLD
	post.light.Brightness = if lit then 2.4 else 0.75
	post.light.Range = if lit then 11 else 7
	for _, bar in post.ringBars do
		bar.Transparency = if lit then 0 else 0.2
	end
end

local function resetWicks(set: TrialLampFloor.Handles)
	for _, post in set.wickPosts do
		paintWick(post, false)
	end
end

local function setFor(trialId: string): any
	if trialId == "trial-three" then
		return lampFloorSet()
	end
	if trialId == "trial-two" then
		return platformSet()
	end
	return trainSet()
end

-- Round 50: deck staging colours. The span wears the deck dark until 85 s, then
-- turns the kiosk gold as Neon.
local DECK_DARK = Color3.fromRGB(20, 23, 29)
local SPAN_GOLD = Color3.fromRGB(255, 200, 87)
-- Round 52: dim step of the 1.5 s Even Span flicker (Neon colour only).
local SPAN_GOLD_DIM = Color3.fromRGB(150, 110, 45)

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
	local set = setFor(room.trialId)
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

local function rootOf(player: Player): BasePart?
	local character = player.Character
	if character == nil then
		return nil
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function humanoidOf(player: Player): Humanoid?
	local character = player.Character
	if character == nil then
		return nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	return humanoid
end

local function mirrorHealth(player: Player, health: number)
	local humanoid = humanoidOf(player)
	if humanoid then
		humanoid.Health = math.max(1, health)
	end
end

-- Accept hook: a gold Mark on the player and a PatronMark attribute, saved by patron id.
local function applyPatronMark(player: Player, patronId: string)
	local attribute = TrialData.PatronCall.MarkAttribute
	player:SetAttribute(attribute, patronId)
	local character = player.Character
	if character == nil then
		return
	end
	character:SetAttribute(attribute, patronId)
	if character:FindFirstChild("PatronMark") ~= nil then
		return
	end
	local mark = Instance.new("Highlight")
	mark.Name = "PatronMark"
	mark.FillColor = Color3.fromRGB(255, 196, 84)
	mark.FillTransparency = 0.85
	mark.OutlineColor = Color3.fromRGB(255, 196, 84)
	mark.OutlineTransparency = 0.25
	mark.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	mark.Parent = character
end

local function clearPatronMark(player: Player)
	local attribute = TrialData.PatronCall.MarkAttribute
	player:SetAttribute(attribute, nil)
	local character = player.Character
	if character == nil then
		return
	end
	character:SetAttribute(attribute, nil)
	local existing = character:FindFirstChild("PatronMark")
	if existing then
		existing:Destroy()
	end
end

local function refreshPatronMark(player: Player)
	local markId = player:GetAttribute(TrialData.PatronCall.MarkAttribute)
	if typeof(markId) == "string" and TrialLogic.hasPatronMark(markId) then
		applyPatronMark(player, markId)
	else
		clearPatronMark(player)
	end
end

local function saveRecord(player: Player): boolean
	local ok, result = pcall(function()
		return DataService.save(player)
	end)
	return ok and result == true
end

local function setEvent(trial: Trial, eventName: string)
	trial.eventId += 1
	trial.event = eventName
	trial.dirty = true
end

local function fill(template: string, values: { [string]: string | number }): string
	return (
		string.gsub(template, "{(%w+)}", function(key: string): string
			local value = values[key]
			return if value ~= nil then tostring(value) else "{" .. key .. "}"
		end)
	)
end

local function say(trial: Trial, line: string)
	trial.line = line
	trial.dirty = true
end

local function memberCount(room: Room): number
	local count = 0
	for _ in room.members do
		count += 1
	end
	return count
end

local function memberList(room: Room): { Trial }
	local list: { Trial } = {}
	for _, member in room.members do
		table.insert(list, member)
	end
	return list
end

-- Round 51: seats in a room. Real Bearers plus Studio-only simulated seats.
-- Equal to memberCount in live play (extraSeats is only set by a dev hook).
local function seatCount(room: Room): number
	return memberCount(room) + room.extraSeats
end

local function roomEvent(room: Room, eventName: string)
	for _, member in room.members do
		setEvent(member, eventName)
	end
end

local function roomSay(room: Room, line: string)
	for _, member in room.members do
		say(member, line)
	end
end

local function roomDirty(room: Room)
	for _, member in room.members do
		member.dirty = true
	end
end

-- Solo pause holds the shared room; a room with two or more active Bearers never pauses.
local function pauseTrial(trial: Trial)
	local room = trial.room
	if room.paused then
		return
	end
	room.paused = true
	room.pausedAt = os.clock()
	trial.paused = true
	trial.pausedAt = room.pausedAt
	trial.dirty = true
end

-- Resume the room clock and shift the swing cooldown past the held time so pause
-- cannot be used to skip a swing timer.
local function resumeTrial(trial: Trial)
	local room = trial.room
	if not trial.paused then
		return
	end
	local now = os.clock()
	if trial.pausedAt > 0 then
		trial.lastSwing += now - trial.pausedAt
	end
	local heldFor = if room.pausedAt > 0 then now - room.pausedAt else 0
	room.paused = false
	room.pausedAt = 0
	for _, member in room.members do
		if member ~= trial and member.pausedAt > 0 then
			member.lastSwing += heldFor
		end
		member.paused = false
		member.pausedAt = 0
		member.dirty = true
	end
	trial.paused = false
	trial.pausedAt = 0
	trial.dirty = true
end

local function send(player: Player, trial: Trial, force: boolean)
	local now = os.clock()
	if not force and not trial.dirty and now - trial.sentAt < 0.2 then
		return
	end
	trial.sentAt = now
	trial.dirty = false

	local room = trial.room
	local record = DataService.get(player)
	local progress = if record then Progress.sanitize(record.data.progress) else Progress.empty()
	local bag = progress.kiosk
	local endsAt = 0
	if trial.phase == "Active" and not trial.paused and trial.trialId ~= "trial-three" then
		endsAt =
			TrialLogic.resumeEndsAt(workspace:GetServerTimeNow(), TrialLogic.secondsLeftFor(trial.def, room.elapsed))
	end
	local isTwo = trial.trialId == "trial-two"
	local spots: { [string]: boolean } = table.clone(room.spots)
	local mothsAlive = 0
	for _, enemy in room.enemies do
		if enemy.kind == "Moth" then
			mothsAlive += 1
		end
	end
	local snapshot: Net.TrialSnapshot = {
		active = trial.phase == "Active",
		trialId = trial.trialId,
		phase = trial.phase,
		paused = trial.paused,
		-- Round 45: pause belongs to the room, not the whole server. A solo
		-- Bearer can hold their run even while strangers run other trials.
		canPause = TrialLogic.pauseAvailable(trial.phase, seatCount(room)),
		secondsLeft = if trial.trialId == "trial-three"
			then trial.def.Clock.Seconds
			else TrialLogic.secondsLeftFor(trial.def, room.elapsed),
		endsAt = endsAt,
		cold = TrialCold.tint(trial.coldGrace),
		coldDrain = trial.trialId == "trial-three" and trial.coldGrace > TrialCold.COLD_GRACE,
		health = trial.health,
		maxHealth = trial.def.Health.Max,
		wave = room.wave,
		waveCount = #trial.def.Waves,
		marks = progress.marks,
		flares = trial.flares,
		siltAlive = #room.enemies,
		mothAlive = mothsAlive,
		bandage = bag.bandage,
		ironBaton = bag.ironBaton,
		signalFlare = bag.signalFlare == true,
		foundBandages = trial.bonusBandages,
		hasHook = trial.hasHook,
		spots = spots,
		reward = trial.reward,
		toll = trial.toll,
		spanCount = room.spanCount,
		spanShadows = room.spanShadows,
		spanState = room.spanState,
		tollDue = room.tollDue,
		canBuyBandage = TrialLogic.canBuy(progress.marks, TrialData.Kiosk.Bandage.id, bag),
		canBuyBaton = TrialLogic.canBuy(progress.marks, TrialData.Kiosk.IronBaton.id, bag),
		canBuySignalFlare = isTwo and TrialLogic.canBuy(progress.marks, TrialData.TrialTwo.Kiosk.SignalFlare.id, bag)
			or false,
		patronChosen = trial.patronChosen,
		patronDone = trial.patronDone,
		aftermathStage = trial.aftermathStage,
		aftermathDone = trial.aftermathDone,
		aftermathChoice = trial.aftermathChoice,
		aftermathGain = trial.aftermathGain,
		aftermathPlain = trial.aftermathPlain,
		bestTime = if isTwo then progress.trialTwoBestSeconds else progress.bestClearSeconds,
		clearCount = if isTwo then progress.trialTwoClearCount else progress.clearCount,
		patronMarkHeld = progress.patronMarkHeld,
		closed = trial.closed,
		eventId = trial.eventId,
		event = trial.event,
		line = trial.line,
		hitId = trial.hitId,
		hitX = trial.hitX,
		hitY = trial.hitY,
		hitZ = trial.hitZ,
		swing = trial.swing,
		dodgeX = trial.dodgeX,
		dodgeZ = trial.dodgeZ,
		hurtX = trial.hurtX,
		hurtZ = trial.hurtZ,
		flareId = trial.flareId,
		fxX = trial.fxX,
		fxY = trial.fxY,
		fxZ = trial.fxZ,
	}
	Net.TrialState:FireClient(player, snapshot)
end

local function clearEnemies(room: Room)
	for _, enemy in room.enemies do
		enemy.rig.model:Destroy()
	end
	room.enemies = {}
	for _, dying in room.dying do
		dying.rig.model:Destroy()
	end
	room.dying = {}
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

local function flatDistance(a: Vector3, b: Vector3): number
	local dx = a.X - b.X
	local dz = a.Z - b.Z
	return math.sqrt(dx * dx + dz * dz)
end

-- Round 105: Night Bell halves the Hearth to 4 x 4. Same slab and four rim
-- bars, no new part; the rim stays 0.30 tall so the half edge still reads.
local function shrinkHearth(set: TrialLampFloor.Handles)
	set.hearthSlab.Size = Vector3.new(4, set.hearthSlab.Size.Y, 4)
	for _, bar in set.hearthRim do
		local y = bar.Position.Y
		if bar.Name == "HearthRimN" then
			bar.Size = Vector3.new(4.4, bar.Size.Y, 0.22)
			bar.CFrame = CFrame.new(0, y, -2.2)
		elseif bar.Name == "HearthRimS" then
			bar.Size = Vector3.new(4.4, bar.Size.Y, 0.22)
			bar.CFrame = CFrame.new(0, y, 2.2)
		elseif bar.Name == "HearthRimW" then
			bar.Size = Vector3.new(0.22, bar.Size.Y, 4.4)
			bar.CFrame = CFrame.new(-2.2, y, 0)
		elseif bar.Name == "HearthRimE" then
			bar.Size = Vector3.new(0.22, bar.Size.Y, 4.4)
			bar.CFrame = CFrame.new(2.2, y, 0)
		end
	end
end

local function resetHearth(set: TrialLampFloor.Handles)
	set.hearthSlab.Size = Vector3.new(8, set.hearthSlab.Size.Y, 8)
	for _, bar in set.hearthRim do
		local y = bar.Position.Y
		if bar.Name == "HearthRimN" then
			bar.Size = Vector3.new(8.4, bar.Size.Y, 0.22)
			bar.CFrame = CFrame.new(0, y, -4.2)
		elseif bar.Name == "HearthRimS" then
			bar.Size = Vector3.new(8.4, bar.Size.Y, 0.22)
			bar.CFrame = CFrame.new(0, y, 4.2)
		elseif bar.Name == "HearthRimW" then
			bar.Size = Vector3.new(0.22, bar.Size.Y, 8.4)
			bar.CFrame = CFrame.new(-4.2, y, 0)
		elseif bar.Name == "HearthRimE" then
			bar.Size = Vector3.new(0.22, bar.Size.Y, 8.4)
			bar.CFrame = CFrame.new(4.2, y, 0)
		end
	end
end

-- Round 105: nearest lit Wick Post for a Soot. Returns index and post centre.
local function nearestLitPost(room: Room, fromPos: Vector3): (number?, Vector3?)
	local set = setFor("trial-three")
	local best: number? = nil
	local bestPos: Vector3? = nil
	local bestD = math.huge
	for i, post in set.wickPosts do
		if room.wickLit[i] then
			local d = flatDistance(fromPos, post.ringCenter)
			if d < bestD then
				best = i
				bestPos = post.ringCenter
				bestD = d
			end
		end
	end
	return best, bestPos
end

local function wickPostList(room: Room, set: TrialLampFloor.Handles): { TrialCold.Post }
	local posts: { TrialCold.Post } = {}
	for i, post in set.wickPosts do
		posts[i] = { x = post.ringCenter.X, z = post.ringCenter.Z, lit = room.wickLit[i] == true }
	end
	return posts
end

local function teleportToSpawn(player: Player, spawn: CFrame)
	local character = player.Character
	if character then
		character:PivotTo(spawn)
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.Health = TrialData.Health.Max
		end
		return
	end
	task.spawn(function()
		local newCharacter = player.CharacterAdded:Wait()
		task.wait(0.05)
		if newCharacter.Parent then
			newCharacter:PivotTo(spawn)
		end
	end)
end

local function resetFlareSet(trialId: string)
	local set = setFor(trialId)
	set.flareZone.Transparency = 1
	set.flareCore.Transparency = 1
	set.flareLight.Brightness = 0
end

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
	local set = setFor(room.trialId)
	local fallback = if room.trialId == "trial-two" then set.points.PlatformRight else Vector3.new(0, 0, 0)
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
	local focus = if room.trialId == "trial-two" then Vector3.new(0, 0.45, 4) else Vector3.new(0, 0.45, 0)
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

local function removeEnemyAt(room: Room, index: number, burst: boolean)
	local enemy = room.enemies[index]
	table.remove(room.enemies, index)
	if burst then
		local set = setFor(room.trialId)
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

local function createRoom(trialId: string, def: any): Room
	nextRoomId += 1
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
		id = nextRoomId,
		trialId = trialId,
		def = def,
		phase = "Active",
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
		paused = false,
		pausedAt = 0,
		finalWarned = false,
		allStanding = true,
		spots = spots,
		wickLit = { false, false, false, false },
		hearthHalf = false,
		twoRework = false,
		runFireX = TrialTwoRules.FIRE_START_X,
		panelWarned = {},
		panelDropped = {},
		runGroups = {},
	}
	rooms[room.id] = room
	return room
end

-- Round 51: Trial Two shares rooms like Trial One. Oldest open Active room of
-- the same trial with a free seat (round 51: real Bearers plus simulated seats).
local function findOpenRoom(trialId: string): Room?
	if trialId ~= "trial-one" and trialId ~= "trial-two" then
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
	local set = setFor(trialId)
	local slot = freeSlot(room)
	local spawn: CFrame
	if isTwo then
		if room.twoRework then
			-- Round 106: run start on panel 1. A mid-run join lands ahead of the fire.
			local startX = if room.elapsed > 0
				then math.max(TrialTwoRules.START_X, room.runFireX + 2)
				else TrialTwoRules.START_X
			startX = math.min(startX, TrialTwoRules.DOOR_X - 2)
			spawn = CFrame.new(startX, 3, 4 + (slot - 1.5) * 0.8)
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
	local trial: Trial = {
		player = player,
		room = room,
		trialId = trialId,
		def = def,
		phase = "Active",
		health = def.Health.Max,
		flares = flares,
		hasHook = false,
		bonusBandages = 0,
		lastSwing = -10,
		lastSwingIndex = 0,
		swing = 1,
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
		dodgeX = 0,
		dodgeZ = 1,
		move = nil,
		knockUsed = 0,
		knockWindow = 0,
		knockAt = -10,
		hurtUntil = -10,
		hurtX = 0,
		hurtZ = 0,
		coldGrace = 0,
	}
	return trial
end

local function startTrial(player: Player, trialId: string, retry: boolean)
	local record = DataService.get(player)
	if record == nil then
		return
	end
	local def = TrialData.getTrial(trialId)
	local progress = Progress.sanitize(record.data.progress)
	if trialId == "trial-two" and not Progress.isTrialTwoUnlocked(progress) then
		return
	end
	if trialId == "trial-three" and (not trialThreeOpen() or not Progress.isTrialThreeUnlocked(progress)) then
		return
	end
	local old = trials[player]
	if old then
		detachMember(old)
		old.phase = "Idle"
		old.closed = true
		clearSilt(old)
		trials[player] = nil
	end
	if trialId == "trial-two" or trialId == "trial-three" then
		removeTrainSet()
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
	local room: Room = if open ~= nil then open else createRoom(trialId, def)
	if trialId == "trial-two" then
		room.twoRework = trialTwoReworkOpen()
	end
	-- Round 51: a new Trial Two room starts on a whole deck. A Bearer who joins
	-- an open Trial Two room keeps its deck state (gold span or broken deck).
	if open == nil and trialId == "trial-two" then
		local pset = platformSet()
		if room.twoRework then
			TrialTwoRun.activate(pset)
			room.panelWarned = {}
			room.panelDropped = {}
			room.runGroups = {}
			for i = 1, TrialTwoRules.PANEL_COUNT do
				room.panelWarned[i] = false
				room.panelDropped[i] = false
			end
			for g = 1, #TrialTwoRules.GROUPS do
				room.runGroups[g] = false
			end
			room.runFireX = TrialTwoRules.FIRE_START_X
			room.pending[1] = {}
			TrialTwoRun.setFire(pset, TrialTwoRules.FIRE_START_X)
		else
			TrialTwoRun.deactivate(pset)
			resetPlatform(platformSet())
		end
	end
	-- Round 104: a fresh Lamp Floor run starts with every Wick Post cold.
	if open == nil and trialId == "trial-three" then
		resetWicks(lampFloorSet())
		resetHearth(lampFloorSet())
	end
	local trial = makeMember(player, room, trialId, def, progress, retry)
	-- A shared run is never held: joining a paused solo room resumes it at once.
	if room.paused then
		for _, owner in room.members do
			resumeTrial(owner)
			break
		end
		trial.paused = room.paused
		trial.pausedAt = room.pausedAt
	end
	room.members[player] = trial
	trials[player] = trial
	teleportToSpawn(player, trial.spawn)
	mirrorHealth(player, trial.health)
	setEvent(trial, TrialData.Events.Start)
	send(player, trial, true)
end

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

-- Dodge: the client sends only a flat direction (or nothing). The server owns
-- the cooldown, the step, the i-frames and the clear-space test.
local function handleDodge(player: Player, trial: Trial, value: unknown)
	if trial.phase ~= "Active" then
		return
	end
	local now = os.clock()
	if not TrialLogic.canDodge(trial.dodgeStart, now) or trial.move ~= nil then
		return
	end
	local root = rootOf(player)
	if root == nil then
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
	trial.dodgeStart = now
	trial.dodgeX = dirX
	trial.dodgeZ = dirZ
	local pos = root.Position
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

local function damageBearer(trial: Trial, amount: number, kind: string?, enemyPos: Vector3?)
	if trial.phase ~= "Active" then
		return
	end
	local now = os.clock()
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

-- Clock reached 2:00 (Trial One) or 4:30 (Trial Two): every standing member clears.
local function clearRoom(room: Room)
	if room.phase ~= "Active" then
		return
	end
	room.phase = "Clear"
	local def = room.def
	local isTwo = room.trialId == "trial-two"
	local isThree = room.trialId == "trial-three"
	local twoRun = isTwo and room.twoRework
	local clearSeconds = math.min(def.Clock.Seconds, math.max(0.1, room.elapsed))
	room.elapsed = def.Clock.Seconds
	clearEnemies(room)
	local allStanding = room.allStanding and memberCount(room) > 0
	for _, trial in memberList(room) do
		local player = trial.player
		trial.phase = "Clear"
		trial.clearAt = os.clock()
		-- Round 45: the purse pays the run, not the last second of it. A
		-- member who joined after the first quarter of the clock (drop-in or
		-- fail-and-retry into a nearly finished room) still sees the clear
		-- card, but earns no Marks, no clear count and no aftermath stage.
		local earnedRun = TrialLogic.earnsClear(trial.joinedAtElapsed, def.Clock.Seconds)
		local baseReward = if earnedRun then TrialLogic.clearReward(room.trialId, allStanding) else 0
		-- Round 52: Even Span Toll. Once per run, when the credit was used,
		-- each Bearer who earned the run pays 20 Marks from the reward, floor 0.
		-- A late join earns 0 and pays no toll. A failed run never reaches here.
		local toll = if earnedRun and isTwo and not twoRun and room.tollDue then room.toll else 0
		local reward = if twoRun then baseReward else TrialLogic.tollReward(baseReward, toll)
		trial.toll = toll
		trial.reward = reward
		local record = DataService.get(player)
		if record and earnedRun then
			local progress
			if isTwo then
				progress = Progress.recordTrialTwoClear(record.data.progress, clearSeconds, reward, os.time())
			elseif isThree then
				progress = Progress.recordTrialThreeClear(record.data.progress, clearSeconds, reward, os.time())
			else
				progress = Progress.recordClear(record.data.progress, clearSeconds, reward, os.time())
			end
			record.data.progress = progress
			record.data.hasSave = true
			DataService.touch(player)
			if isThree then
				print(
					`[TrialThree] clear elapsed={string.format("%.1f", clearSeconds)} reward={reward} marks={progress.marks} t3clears={progress.trialThreeClearCount}`
				)
			end
			if twoRun then
				print(
					`[TrialTwo] clear elapsed={string.format("%.1f", clearSeconds)} reward={reward} marks={progress.marks} t2clears={progress.trialTwoClearCount} best={string.format(
						"%.1f",
						progress.trialTwoBestSeconds
					)}`
				)
			end
			if isTwo then
				if twoRun then
					-- Round 106: no Patron Call on the burning run. Clear card stays plain.
					trial.patronChosen = "none"
					trial.patronDone = true
				else
					-- Every Trial Two clear offers a fresh Patron choice.
					trial.patronChosen = ""
					trial.patronDone = false
				end
			elseif isThree then
				-- Round 105: no Trial Three Patron Call yet. Clear card stays plain.
				trial.patronChosen = "none"
				trial.patronDone = true
			else
				trial.patronChosen = progress.patron
				trial.patronDone = progress.patron ~= ""
			end
			-- Round 18: the reward aftermath stage follows the saved clear count.
			-- Round 19: the third clear (stage favor) pays its flat Marks at clear
			-- and has no choice, so the server only has to save it.
			-- Round 20: the fourth clear answers the third. With the Patron mark
			-- held the Lamplighter pays 20 Marks and grants one free carry for the
			-- next Trial Two fall. With no mark the Tallyman pays 5 Marks.
			-- Trial Two keeps its own Patron Call and has no aftermath yet.
			local stage = if isTwo or isThree
				then ""
				else (Aftermath.stage(progress.clearCount, progress.patronMarkHeld) or "")
			local gain = 0
			if stage == "favor" then
				gain = Aftermath.ThirdMarks
				progress = Progress.applyFavor(progress, gain, os.time())
				record.data.progress = progress
			elseif stage == "carry" then
				gain = Aftermath.CarryMarks
				progress = Progress.applyCarry(progress, gain, os.time())
				record.data.progress = progress
			elseif stage == "ledger" then
				gain = Aftermath.LedgerMarks
				progress = Progress.applyFavor(progress, gain, os.time())
				record.data.progress = progress
			elseif stage == "close" then
				-- Round 27: the fifth clear closes the count. Flat Marks, no new
				-- state. The card line reads the saved carried fall count.
				gain = Aftermath.CloseMarks
				progress = Progress.applyFavor(progress, gain, os.time())
				record.data.progress = progress
			end
			trial.aftermathStage = stage
			trial.aftermathDone = isThree or twoRun
			trial.aftermathChoice = ""
			trial.aftermathGain = gain
			trial.aftermathPlain = stage == "close" and progress.patronCarried <= 0
			-- Write the clear beat in the background. The card goes out at once even
			-- when DataStores fail, so a bad save can never stall the result screen.
			task.spawn(function()
				FlowService.autosave(player, if isTwo then "TrialTwoClear" else "TrialClear")
			end)
		elseif isTwo then
			-- Round 53: a late join earns no purse and is offered no Patron Call.
			-- The empty choice with patronDone true tells the clear card to show
			-- the honest line, and handlePatron turns every choice away.
			trial.patronChosen = ""
			trial.patronDone = true
			if twoRun then
				trial.patronChosen = "none"
			end
		end
		trial.line = fill(def.Service.ClearToast, { reward = reward })
		setEvent(trial, TrialData.Events.Clear)
		send(player, trial, true)
	end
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
				rooms[room.id] = nil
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
			resetFlareSet(room.trialId)
			clearEnemies(room)
			rooms[room.id] = nil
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

local function aimPoint(room: Room, enemy: Enemy, targetPos: Vector3): Vector3
	if room.trialId == "trial-one" or room.trialId == "trial-three" then
		return Vector3.new(targetPos.X, 0, targetPos.Z)
	end
	local set = platformSet()
	local siltInside = enemy.pos.Z < DOOR_Z
	local targetInside = targetPos.Z < DOOR_Z
	if siltInside and not targetInside then
		if math.abs(enemy.pos.X) <= DOOR_HALF and enemy.pos.Z >= DOOR_LANE_Z then
			return Vector3.new(targetPos.X, 0, -5.5)
		end
		return set.doorInside
	end
	if not siltInside and targetInside then
		if math.abs(enemy.pos.X) <= DOOR_HALF and enemy.pos.Z < -6.6 then
			return Vector3.new(targetPos.X, 0, -11.0)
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
	local nextX = enemy.pos.X + dir.X * step
	local nextZ = enemy.pos.Z + dir.Z * step

	if room.trialId == "trial-one" then
		-- Inside the car: the benches and walls keep every enemy in the aisle.
		nextX = math.clamp(nextX, TRAIN_MIN_X, TRAIN_MAX_X)
		nextZ = math.clamp(nextZ, TRAIN_MIN_Z, TRAIN_MAX_Z)
	elseif room.trialId == "trial-three" then
		-- Lamp Floor: open room, walls clamp at the 44 x 44 bounds.
		nextX = math.clamp(nextX, -20.6, 20.6)
		nextZ = math.clamp(nextZ, -20.6, 20.6)
	elseif enemy.pos.Z < DOOR_Z then
		-- Inside the Trial Two carriage: walls clamp, the doorway corridor lets Silt through.
		nextX = math.clamp(nextX, -11.3, 11.3)
		if math.abs(enemy.pos.X) <= DOOR_HALF and enemy.pos.Z >= DOOR_LANE_Z then
			nextZ = math.clamp(nextZ, -13.0, -6.6)
		else
			nextZ = math.clamp(nextZ, -13.0, -8.35)
		end
	else
		-- On the platform: open floor, carriage side blocked except the doorway.
		nextX = math.clamp(nextX, -27.0, 27.0)
		if math.abs(enemy.pos.X) <= DOOR_HALF then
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
				if enemy.pos.X < mid then
					nextX = math.min(nextX, gap.NearClamp)
				else
					nextX = math.max(nextX, gap.FarClamp)
				end
			end
		end
	end
	enemy.pos = Vector3.new(nextX, 0.45, nextZ)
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
					local set = setFor("trial-three")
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
					else (enemy.pos.Z < DOOR_Z) == (targetPos.Z < DOOR_Z)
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
				else (enemy.pos.Z < DOOR_Z) == (targetPos.Z < DOOR_Z)
			if sameZone and enemy.attackCooldown <= 0 and flatDistance(enemy.pos, targetPos) <= edef.AttackRange then
				enemy.state = "Windup"
				enemy.windupLeft = edef.Windup
			end
		end
		poseEnemy(room, enemy, targetPos)
	end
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
local fireFlare: (Trial, Vector3) -> number
local spanTick: (Room, number, TrialSet.Handles) -> ()

-- Round 106: Trial Two burning-platform run tick. The fire front moves at a
-- steady speed, floor panels warn then drop behind it, enemy groups wait ahead,
-- and reaching the front door clears the room. Fail is fire, fall, or enemy.
local function activeTickTwoRun(room: Room, dt: number)
	if room.phase ~= "Active" then
		return
	end
	local def = room.def
	local set = setFor("trial-two")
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
		if not room.panelDropped[i] and room.elapsed >= dropAt then
			room.panelDropped[i] = true
			TrialTwoRun.dropPanel(set, i)
			print(`[TrialTwo] panel {i} dropped elapsed={string.format("%.1f", room.elapsed)}`)
		end
	end

	-- The fire burns any enemy it passes so the alive cap keeps moving forward.
	for i = #room.enemies, 1, -1 do
		local enemy = room.enemies[i]
		if enemy ~= nil and enemy.pos.X <= fireX then
			removeEnemyAt(room, i, false)
		end
	end

	-- Fall, fire contact, and the furthest active Bearer for group triggers.
	local progressX = -math.huge
	for _, member in memberList(room) do
		if member.phase == "Active" then
			local root = rootOf(member.player)
			if root then
				local p = root.Position
				if p.Y < -6 then
					print(
						`[TrialTwo] fall kill elapsed={string.format("%.1f", room.elapsed)} x={string.format(
							"%.1f",
							p.X
						)} y={string.format("%.1f", p.Y)}`
					)
					teleportToSpawn(member.player, member.spawn)
					failMember(member, def.Lines.Fall)
				elseif p.X <= fireX + TrialTwoRules.FIRE_CATCH_MARGIN then
					print(
						`[TrialTwo] fire kill elapsed={string.format("%.1f", room.elapsed)} x={string.format(
							"%.1f",
							p.X
						)} fireX={string.format("%.1f", fireX)}`
					)
					failMember(member, def.Lines.Fire)
				elseif p.Y <= TrialTwoRules.DOOR_CLEAR_MAX_Y and p.X > progressX then
					progressX = p.X
				end
			end
		end
	end
	if memberCount(room) == 0 or room.phase ~= "Active" then
		return
	end

	-- Clear when every active Bearer has reached the front door.
	if progressX >= TrialTwoRules.DOOR_X then
		local allAtDoor = true
		for _, member in memberList(room) do
			if member.phase == "Active" then
				local root = rootOf(member.player)
				if
					root == nil
					or root.Position.X < TrialTwoRules.DOOR_X
					or root.Position.Y > TrialTwoRules.DOOR_CLEAR_MAX_Y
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
				table.insert(room.pending[1], { kind = item.kind, point = item.point })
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
			spawnEnemy(room, 1, item.kind, item.point, false)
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
		local set = setFor("trial-three")
		room.elapsed = TrialLogic.heldElapsed(room.elapsed, dt, room.paused)
		for _, member in memberList(room) do
			local root = rootOf(member.player)
			if root then
				local p = root.Position
				if p.Y < -12 or p.X < -21.4 or p.X > 21.4 or p.Z < -21.4 or p.Z > 21.4 or p.Y > 12 then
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
		local safeDt = if room.paused then 0 else dt
		for _, member in memberList(room) do
			local root = rootOf(member.player)
			if root then
				local p = root.Position
				if p.Y < -12 or p.X < -21.4 or p.X > 21.4 or p.Z < -21.4 or p.Z > 21.4 or p.Y > 12 then
					teleportToSpawn(member.player, member.spawn)
					p = member.spawn.Position
				end
				local lit = TrialCold.isLit(p.X, p.Z, posts, room.hearthHalf)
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
		-- Spawn up to the alive cap 6 (Trial Three) until 4:30.
		if room.elapsed < TrialThreeRules.SPAWN_STOP_AT then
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
		if not room.finalWarned and room.elapsed >= TrialThreeRules.FINAL_WARNING_AT then
			room.finalWarned = true
			print(
				`[TrialThree] final warning at elapsed={string.format("%.1f", room.elapsed)} spawns=stop server={os.time()}`
			)
			roomEvent(room, TrialData.Events.FinalWarning)
			roomSay(room, def.Lines.FinalWarning)
		end
		if room.elapsed >= TrialThreeRules.CLEAR_AT or TrialLogic.isClockOverFor(def, room.elapsed) then
			clearRoom(room)
			return
		end
		updateEnemies(room, dt)
		return
	end
	local def = room.def
	room.elapsed = TrialLogic.heldElapsed(room.elapsed, dt, room.paused)
	local set = setFor(room.trialId)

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
				if p.Y < -12 then
					teleportToSpawn(member.player, member.spawn)
					failMember(member, def.Lines.Fall)
				elseif p.X < -33 or p.X > 33 or p.Z < -16 or p.Z > 21 or p.Y > 16 then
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
		if room.phase == "Active" and not room.paused then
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

-- ------------------------------------------------------------------ client actions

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

local function handleSwing(player: Player, trial: Trial)
	if trial.phase ~= "Active" then
		return
	end
	local now = os.clock()
	if not TrialLogic.canSwing(trial.lastSwing, now) then
		return
	end
	-- Round 48: no swing while a dodge step, its recovery or a knockback runs.
	if trial.move ~= nil or TrialLogic.dodgeBusy(trial.dodgeStart, now) then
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
	local room = trial.room
	trial.lastSwing = now
	trial.lastSwingIndex = swingIndex
	trial.swing = swingIndex
	local origin = root.Position
	local bestIndex = 0
	local bestDist = math.huge
	for i, enemy in room.enemies do
		local dist = flatDistance(enemy.pos, origin)
		if TrialLogic.inSwingReach(dist, swingIndex) and math.abs(enemy.pos.Y - origin.Y) < 6 and dist < bestDist then
			bestDist = dist
			bestIndex = i
		end
	end
	if bestIndex == 0 then
		trial.hitId = 0
		setEvent(trial, TrialData.Events.Swing)
		return
	end
	local record = DataService.get(player)
	local progress = if record then Progress.sanitize(record.data.progress) else Progress.empty()
	local enemy = room.enemies[bestIndex]
	local base = TrialLogic.weaponDamage(progress.kiosk.ironBaton, trial.hasHook)
	local damage = TrialLogic.swingDamage(base, swingIndex)
	local hitPos = Vector3.new(enemy.pos.X, 0.8, enemy.pos.Z)
	trial.hitId = enemy.id
	trial.hitX = hitPos.X
	trial.hitY = hitPos.Y
	trial.hitZ = hitPos.Z
	enemy.hurtLeft = if enemy.kind == "Loam"
		then TrialData.LoamLook.HurtTime
		elseif enemy.kind == "Moth" then TrialData.MothLook.HurtTime
		else TrialData.SiltLook.HurtTime
	enemy.hp = TrialLogic.applyDamage(enemy.hp, damage)
	if TrialLogic.isFallen(enemy.hp) then
		local warden = enemy.warden == true
		removeEnemyAt(room, bestIndex, true)
		setEvent(trial, TrialData.Events.Kill)
		-- Round 53: cutting the Warden's core pays the room, once per run.
		if warden then
			coreCut(room, trial)
		end
	else
		emitMotes(setFor(room.trialId), hitPos, TrialData.Feedback.HitMotes)
		setEvent(trial, TrialData.Events.Hit)
	end
end

-- Round 52: shared flare burst. A manual flare (handleFlare) and the Even
-- Span rule both come through here. It burns at origin: radius and stun come
-- from the trial's Flare table, and it moves the existing FlareZone, FlareCore,
-- FlareLight and FlareSmoke. No new part or light. Returns the enemies stunned.
fireFlare = function(trial: Trial, origin: Vector3): number
	local room = trial.room
	local def = trial.def
	trial.flares -= 1
	local set = setFor(room.trialId)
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
			enemy.state = "Walk"
			enemy.windupLeft = 0
			stunned += 1
		end
	end
	if stunned > 0 then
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
		local set = setFor("trial-three")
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

-- Round 52: standing Bearer with feet inside the span box (x 9..13, z -7..19)
-- at deck height. The root sits about 3 studs above the deck when standing.
local function insideSpan(root: BasePart?, rule: any): boolean
	if root == nil then
		return false
	end
	local p = root.Position
	return p.X >= rule.MinX and p.X <= rule.MaxX and p.Z >= rule.MinZ and p.Z <= rule.MaxZ and p.Y > -2 and p.Y < 9
end

-- Round 52: one toast line for the room. The flare spender keeps its Flare or
-- Stun event so the flare sound and pose still play; everyone else gets Span.
local function spanToast(room: Room, line: string, spender: Trial?)
	for _, member in memberList(room) do
		if member ~= spender then
			setEvent(member, TrialData.Events.Span)
		end
		say(member, line)
	end
end

-- Round 52: Even Span rule. Runs once per tick between 85 s and 150 s.
-- Count = standing Bearers on the span + lit second shadows (0 or 1). Even
-- count holds. Odd count spends a flare from the lowest-slot Bearer on the
-- span who has one and lights the shadow at the span center (11, 0, 6). With
-- no flare on the span the gold span flickers 1.5 s (Neon colour only), then
-- the Toll credit lights the shadow and sets tollDue once per run. Nobody on
-- the span: the shadow goes out after 1 s. The snapshot is marked dirty only
-- when the count or the state changes. No soft lock: every odd crossing holds
-- at once or after the 1.5 s flicker.
spanTick = function(room: Room, dt: number, set: TrialSet.Handles)
	local def = room.def
	local rule = def.EvenSpan
	if rule == nil then
		return
	end
	local spans = def.Span
	local span = set.evenSpan
	local on: { Trial } = {}
	for _, member in memberList(room) do
		if member.phase == "Active" and insideSpan(rootOf(member.player), rule) then
			table.insert(on, member)
		end
	end
	table.sort(on, function(a, b)
		return a.slot < b.slot
	end)
	local bearers = #on + math.clamp(room.allySpan, 0, 3)
	local prevState = room.spanState
	local prevCount = room.spanCount
	local prevShadows = room.spanShadows
	local lit = room.spanLit
	local state = "none"
	local toast: string? = nil
	local spender: Trial? = nil

	if bearers == 0 then
		-- Nobody on the span: the shadow goes out after ResetSeconds.
		if room.spanFlicker > 0 then
			room.spanFlicker = 0
			span.Color = SPAN_GOLD
		end
		if lit then
			room.spanEmpty += dt
			if room.spanEmpty >= rule.ResetSeconds then
				lit = false
				room.spanEmpty = 0
			end
		else
			room.spanEmpty = 0
		end
	else
		room.spanEmpty = 0
		if bearers % 2 == 0 then
			-- Even count: the span holds free; a lit shadow goes out.
			lit = false
			if room.spanFlicker > 0 then
				room.spanFlicker = 0
				span.Color = SPAN_GOLD
			end
			state = "hold"
			if prevState ~= "hold" or prevCount ~= bearers then
				toast = spans.Even
			end
		elseif lit then
			-- Odd count with the shadow already lit: holds.
			state = "hold"
			if prevState ~= "hold" or prevCount ~= bearers then
				toast = spans.Even
			end
		elseif room.spanFlicker > 0 then
			-- Credit pending: flicker 1.5 s in total, then Toll lights the shadow.
			room.spanFlicker = math.max(0, room.spanFlicker - dt)
			if room.spanFlicker <= 0 then
				room.spanFlicker = 0
				span.Color = SPAN_GOLD
				lit = true
				room.tollDue = true
				room.toll = rule.TollMarks
				state = "hold"
				toast = spans.Toll
			else
				state = "credit"
				span.Color = if math.floor(room.spanFlicker * 10) % 2 == 0 then SPAN_GOLD_DIM else SPAN_GOLD
			end
		elseif room.tollDue then
			-- Credit already paid this run: the shadow is on the ledger.
			lit = true
			state = "hold"
			if prevState ~= "hold" or prevCount ~= bearers then
				toast = spans.Even
			end
		else
			-- Odd count, no shadow yet: spend a flare from the lowest-slot
			-- Bearer on the span who has one, or start the credit flicker.
			local holder: Trial? = nil
			for _, member in on do
				if member.flares > 0 then
					holder = member
					break
				end
			end
			if holder ~= nil then
				fireFlare(holder, Vector3.new(rule.Center.x, rule.Center.y, rule.Center.z))
				spender = holder
				lit = true
				state = "hold"
				toast = spans.FlareSpent
			else
				room.spanFlicker = rule.FlickerSeconds
				span.Color = SPAN_GOLD_DIM
				state = "credit"
				toast = spans.Odd
			end
		end
	end

	local shadows = if lit then 1 else 0
	local changed = state ~= prevState or bearers ~= prevCount or shadows ~= prevShadows
	room.spanLit = lit
	room.spanState = state
	room.spanCount = bearers
	room.spanShadows = shadows
	if changed then
		roomDirty(room)
	end
	if toast ~= nil then
		spanToast(room, toast, spender)
	end
end

local function handleBandage(player: Player, trial: Trial)
	if trial.phase ~= "Active" then
		return
	end
	-- Round 45: one bandage a second at most, so buy-use-buy cannot chain
	-- heals faster than a hand could wrap one.
	local now = os.clock()
	if now - trial.lastBandage < 1 then
		return
	end
	trial.lastBandage = now
	local def = trial.def
	-- The bandage found under the seats is run-only and is spent first.
	if trial.bonusBandages > 0 then
		if trial.health >= def.Health.Max then
			setEvent(trial, TrialData.Events.Error)
			say(trial, def.Lines.FullHealth)
			return
		end
		local nextHealth, healed = TrialLogic.bandageHeal(trial.health, def.Health.Max, def.Bandage.Heal)
		trial.bonusBandages -= 1
		trial.health = nextHealth
		mirrorHealth(player, trial.health)
		setEvent(trial, TrialData.Events.Bandage)
		say(trial, fill(def.Service.BandageUsed, { healed = healed }))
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
	if not TrialLogic.canUseBandage(trial.health, def.Health.Max, bag) then
		setEvent(trial, TrialData.Events.Error)
		say(trial, def.Lines.FullHealth)
		return
	end
	local nextHealth, healed = TrialLogic.bandageHeal(trial.health, def.Health.Max, def.Bandage.Heal)
	progress.kiosk.bandage = bag.bandage - 1
	record.data.progress = progress
	DataService.touch(player)
	task.spawn(function()
		saveRecord(player)
	end)
	trial.health = nextHealth
	mirrorHealth(player, trial.health)
	setEvent(trial, TrialData.Events.Bandage)
	say(trial, fill(def.Service.BandageUsed, { healed = healed }))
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
	local set = trainSet()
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

local function handleBuy(player: Player, itemId: string)
	local record = DataService.get(player)
	if record == nil then
		return
	end
	local trial = trials[player]
	if trial == nil then
		return
	end
	-- Round 45: the kiosk serves a live run only, not the clear/fail card.
	if trial.phase ~= "Active" then
		return
	end
	local def = trial.def
	local allowed = false
	for _, item in def.KioskList do
		if item.id == itemId then
			allowed = true
			break
		end
	end
	if not allowed then
		return
	end
	local progress = Progress.sanitize(record.data.progress)
	local result = TrialLogic.buy(progress.marks, itemId, progress.kiosk)
	if not result.ok then
		setEvent(trial, TrialData.Events.Error)
		if result.reason == "marks" then
			say(trial, def.Lines.NotEnoughMarks)
		elseif result.reason == "owned" then
			say(trial, def.Lines.AlreadyOwned)
		end
		return
	end
	progress.marks = result.marks
	progress.kiosk.bandage = result.bag.bandage
	progress.kiosk.ironBaton = result.bag.ironBaton
	progress.kiosk.signalFlare = result.bag.signalFlare == true
	record.data.progress = progress
	DataService.touch(player)
	task.spawn(function()
		saveRecord(player)
	end)
	setEvent(trial, TrialData.Events.Buy)
	local line
	if itemId == def.Kiosk.Bandage.id then
		line = def.Lines.BuyBandage
	elseif itemId == def.Kiosk.IronBaton.id then
		line = def.Lines.BuyBaton
	else
		line = def.Lines.BuySignal
		trial.flares += 1
	end
	say(trial, line)
end

local function handlePatron(player: Player, trial: Trial, action: string, value: unknown)
	if trial.phase ~= "Clear" or trial.patronDone then
		return
	end
	local record = DataService.get(player)
	if record == nil then
		return
	end
	local def = trial.def
	local patronCall = def.PatronCall
	local progress = Progress.sanitize(record.data.progress)
	local isTwo = trial.trialId == "trial-two"
	if action == "Decline" then
		if isTwo then
			progress = Progress.applyTrialTwoPatron(
				progress,
				"none",
				patronCall.AcceptMarks,
				patronCall.DeclineCost,
				os.time()
			)
			clearPatronMark(player)
		else
			progress.marks = TrialLogic.declineMarks(progress.marks)
			progress.patron = "none"
			progress.patronMarkHeld = false
		end
		record.data.progress = progress
		DataService.touch(player)
		task.spawn(function()
			saveRecord(player)
		end)
		trial.patronChosen = "none"
		trial.patronDone = true
		setEvent(trial, TrialData.Events.Decline)
		say(trial, patronCall.DeclineLine)
		return
	end
	if action ~= "AcceptPatron" or typeof(value) ~= "string" then
		return
	end
	local patronId = value :: string
	if patronId == "none" or not TrialLogic.isValidPatron(patronId) then
		return
	end
	local patronName = patronId
	for _, patron in def.Patrons do
		if patron.id == patronId then
			patronName = patron.name
		end
	end
	if isTwo then
		progress =
			Progress.applyTrialTwoPatron(progress, patronId, patronCall.AcceptMarks, patronCall.DeclineCost, os.time())
	else
		progress.patron = patronId
		progress.patronMarkHeld = true
	end
	record.data.progress = progress
	DataService.touch(player)
	task.spawn(function()
		saveRecord(player)
	end)
	applyPatronMark(player, patronId)
	trial.patronChosen = patronId
	trial.patronDone = true
	setEvent(trial, TrialData.Events.AcceptPatron)
	say(trial, `{patronCall.AcceptLine} {TrialLogic.patronWatchLine(patronName, patronCall.WatchLine)}`)
end

-- Round 18 reward aftermath: the second clean clear of Trial One. One Patron
-- notices and offers a sponsorship. Accept pays the small bonus and saves the
-- Patron mark. Decline pays fewer Marks and sets no mark. Once only per clear.
-- Round 19 third clear: one flat payment, no choice.
local function handleAftermath(player: Player, trial: Trial, action: string)
	if trial.phase ~= "Clear" or trial.aftermathStage ~= "patron" or trial.aftermathDone then
		return
	end
	local record = DataService.get(player)
	if record == nil then
		return
	end
	local def = trial.def
	local choice = if action == "AftermathAccept" then "accept" else "decline"
	local gain = Aftermath.gainFor(choice)
	local progress = Progress.applyAftermath(
		record.data.progress,
		choice,
		Aftermath.AcceptMarks,
		Aftermath.DeclineMarks,
		Aftermath.PatronId,
		os.time()
	)
	record.data.progress = progress
	DataService.touch(player)
	task.spawn(function()
		saveRecord(player)
	end)
	trial.aftermathDone = true
	trial.aftermathChoice = choice
	trial.aftermathGain = gain
	if choice == "accept" then
		applyPatronMark(player, Aftermath.PatronId)
		trial.patronChosen = Aftermath.PatronId
		trial.patronDone = true
		setEvent(trial, TrialData.Events.AcceptPatron)
		say(trial, fill(def.Clear.AftermathAcceptLine, { gain = gain }))
	else
		setEvent(trial, TrialData.Events.Decline)
		say(trial, fill(def.Clear.AftermathDeclineLine, { gain = gain }))
	end
end

local function togglePause(player: Player, trial: Trial)
	if trial.phase ~= "Active" or trial.closed then
		return
	end
	if trial.paused then
		resumeTrial(trial)
	else
		if not TrialLogic.pauseAvailable(trial.phase, seatCount(trial.room)) then
			send(player, trial, true)
			return
		end
		pauseTrial(trial)
	end
	send(player, trial, true)
end

local function onAction(player: Player, action: unknown, value: unknown)
	if typeof(action) ~= "string" then
		return
	end
	if not limitAction.allow(player) then
		return
	end
	local trial = trials[player]
	if action == "Pause" then
		if trial ~= nil then
			togglePause(player, trial)
		end
		return
	end
	-- No swing, flare, bandage, search, purchase or other action lands while the line is held.
	if trial ~= nil and trial.paused then
		send(player, trial, true)
		return
	end
	if action == "Retry" then
		if trial ~= nil and trial.phase == "Fail" then
			startTrial(player, trial.trialId, true)
		end
		return
	end
	-- Round 99: the clear card holds for 6 s before it can be dismissed.
	local clearHeld = trial ~= nil
		and trial.phase == "Clear"
		and trial.clearAt ~= nil
		and os.clock() - (trial.clearAt :: number) < 6
	if action == "ReturnToPlatform" then
		if trial ~= nil and not clearHeld then
			returnToPlatform(player, trial)
		elseif trial ~= nil then
			send(player, trial, true)
		end
		return
	end
	if action == "StepThrough" then
		if trial ~= nil and not clearHeld then
			local record = DataService.get(player)
			local progress = if record then Progress.sanitize(record.data.progress) else Progress.empty()
			if TrialLogic.canStepThrough(trial.trialId, trial.phase, Progress.isTrialTwoUnlocked(progress)) then
				startTrial(player, "trial-two", false)
			else
				send(player, trial, true)
			end
		end
		return
	end
	if action == "BuyBandage" then
		handleBuy(player, TrialData.Kiosk.Bandage.id)
		if trial then
			send(player, trial, true)
		end
		return
	end
	if action == "BuyBaton" then
		handleBuy(player, TrialData.Kiosk.IronBaton.id)
		if trial then
			send(player, trial, true)
		end
		return
	end
	if action == "BuySignal" then
		handleBuy(player, TrialData.TrialTwo.Kiosk.SignalFlare.id)
		if trial then
			send(player, trial, true)
		end
		return
	end
	if trial == nil then
		return
	end
	if action == "Swing" then
		handleSwing(player, trial)
	elseif action == "Dodge" then
		handleDodge(player, trial, value)
	elseif action == "Flare" then
		handleFlare(player, trial)
	elseif action == "Bandage" then
		handleBandage(player, trial)
	elseif action == "Search" then
		handleSearch(player, trial, value)
	elseif action == "Decline" or action == "AcceptPatron" then
		handlePatron(player, trial, action, value)
	elseif action == "AftermathAccept" or action == "AftermathDecline" then
		handleAftermath(player, trial, action)
	else
		-- Round 45: unrecognised actions earn no snapshot. Garbage strings at
		-- the 30/s action limit used to pull a full state send each.
		return
	end
	send(player, trial, true)
end

-- ------------------------------------------------------------------ lifecycle

local function onCharacterAdded(player: Player, character: Model)
	task.wait(0.1)
	refreshPatronMark(player)
	local trial = trials[player]
	if trial and trial.phase == "Active" and character.Parent then
		character:PivotTo(trial.spawn)
	end
end

local function activeTrialProbe(player: Player): any
	local trial = trials[player]
	if trial == nil or (trial.phase ~= "Active" and trial.phase ~= "Fail") then
		return nil
	end
	return { trialId = trial.trialId, phase = trial.phase }
end

function TrialService.init()
	FlowService.setActiveTrialProbe(activeTrialProbe)
	local set = trainSet()
	print(`[TrialService] Trial One train: {set.parts} parts, {set.lights} lights, {set.emitters} emitters`)
	print(`[TrialService] {TextData.TrialTwo.Station} opens after Trial One clears`)
	print("[TrialService] Trial Three Lamp Floor builds on entry")
	Net.TrialAction.OnServerEvent:Connect(function(player: Player, action: unknown, value: unknown)
		local results = table.pack(pcall(onAction, player, action, value))
		if not results[1] then
			warn(`[TrialService] action failed: {results[2]}`)
		end
	end)
	FlowSignals.TrialRequested.Event:Connect(function(player: Player, requestedTrialId: string?)
		task.spawn(function()
			local record = DataService.get(player)
			if record == nil then
				return
			end
			local progress = Progress.sanitize(record.data.progress)
			local hasSaved = record.data.hasSave == true and Progress.isMeaningful(progress)
			-- Round 19: the flow service names the trial it chose (Continue moves
			-- on to Trial Two, ENTER THE LINE replays Trial One).
			local wanted = if typeof(requestedTrialId) == "string" and requestedTrialId ~= ""
				then requestedTrialId
				else nil
			local trialId = HubLogic.continueTarget(if hasSaved then progress else nil, wanted)
			if trialId == "platform" then
				return
			end
			local results = table.pack(pcall(startTrial, player, trialId, false))
			if not results[1] then
				warn(`[TrialService] start failed: {results[2]}`)
			end
		end)
	end)
end

function TrialService.start()
	Players.PlayerRemoving:Connect(function(player: Player)
		local trial = trials[player]
		if trial then
			-- Leaving or dropping out ends the trial by the normal remove rule, paused or not.
			trial.paused = false
			trial.pausedAt = 0
			detachMember(trial)
			clearSilt(trial)
			trials[player] = nil
		end
	end)
	-- Character respawn (for example after a fall) lands back on the trial spawn.
	Players.PlayerAdded:Connect(function(player: Player)
		player.CharacterAdded:Connect(function(character: Model)
			onCharacterAdded(player, character)
		end)
	end)
	for _, player in Players:GetPlayers() do
		player.CharacterAdded:Connect(function(character: Model)
			onCharacterAdded(player, character)
		end)
	end
	task.spawn(function()
		local dt = TrialData.Silt.TickSeconds
		while true do
			task.wait(dt)
			local results = table.pack(pcall(runTick, dt))
			if not results[1] then
				warn(`[TrialService] tick failed: {results[2]}`)
			end
		end
	end)
end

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
function TrialService._devJumpWave(player: Player, wave: number): (boolean, string)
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
		member.health = member.def.Health.Max
		mirrorHealth(member.player, member.health)
		member.dirty = true
	end
	return true, `wave {wave} next tick`
end

-- Studio only: run the clock to its end so the next tick writes the clear card.
function TrialService._devClear(player: Player): (boolean, string)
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
	local plan = DevShared.clearJump(room.def.Clock.Seconds, #room.def.Waves)
	if plan == nil then
		return false, "no clock"
	end
	applyWavePlan(room, plan)
	return true, "clear next tick"
end

-- Studio only: mark the caller as a late join (after the first quarter of the
-- clock) so the +0 clear card can be checked on Trial Two, which is always a
-- fresh solo room and has no real late join. Test session only, no save edit.
function TrialService._devLateJoin(player: Player): (boolean, string)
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
function TrialService._devSpan(player: Player): (boolean, string)
	if not DevHook.enabled() then
		return false, "dev hook is off"
	end
	local trial = trials[player]
	if trial == nil or trial.room == nil then
		return false, "no room"
	end
	local room = trial.room
	local rule = room.def.EvenSpan
	local cx, cz = 0, 0
	if rule ~= nil then
		cx, cz = rule.Center.x, rule.Center.z
	end
	local realOnSpan = 0
	local flares = {}
	for _, member in memberList(room) do
		if member.phase == "Active" and rule ~= nil and insideSpan(rootOf(member.player), rule) then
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
function TrialService._devSpanAlly(player: Player, n: any): (boolean, string)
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
function TrialService._devSeats(player: Player, n: any): (boolean, string)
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
function TrialService._devRoom(player: Player): (boolean, string)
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
function TrialService._devRejoin(player: Player): (boolean, string)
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
function TrialService._devClock(player: Player, n: any): (boolean, string)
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
function TrialService._devCold(player: Player): (boolean, string)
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
		local set = lampFloorSet()
		local root = rootOf(player)
		litText = if root
			then tostring(TrialCold.isLit(root.Position.X, root.Position.Z, wickPostList(room, set), room.hearthHalf))
			else "noroot"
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
function TrialService._devRerunThree(player: Player): (boolean, string)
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
function TrialService._devRun(player: Player): (boolean, string)
	if not DevHook.enabled() then
		return false, "dev hook is off"
	end
	local trial = trials[player]
	if trial == nil or trial.room == nil then
		return false, "no trial"
	end
	local room = trial.room
	local root = rootOf(player)
	local x, y = 0, 0
	if root then
		x = root.Position.X
		y = root.Position.Y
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
	local runParts, runLights, runEmitters = TrialTwoRun.counts()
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
			if TrialTwoRun.isFxOn() then "on" else "off"
		)
end

-- Studio only (round 107): turn the fire look off and on for the phone A/B
-- frame test. Off hides the warm light, smoke, embers, melt line and roar;
-- panels and the fire wall keep moving.
function TrialService._devFireFx(player: Player, arg: any): (boolean, string)
	if not DevHook.enabled() then
		return false, "dev hook is off"
	end
	local trial = trials[player]
	if trial == nil or trial.room == nil or not trial.room.twoRework then
		return false, "no trial two rework room"
	end
	local on = not (arg == "off" or arg == false)
	local ok = TrialTwoRun.setFxEnabled(platformSet(), on)
	return ok, `trial two fire fx {if on then "on" else "off"}`
end

-- Studio only (round 106): start a fresh Trial Two rework room for proofs.
function TrialService._devRerunTwo(player: Player): (boolean, string)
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
function TrialService._devSoot(player: Player, _arg: any): (boolean, string)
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

function TrialService._devHealth(player: Player, n: any): (boolean, string)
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
	trial.health = math.clamp(math.floor(want), 1, trial.def.Health.Max)
	mirrorHealth(player, trial.health)
	trial.dirty = true
	return true, `health {trial.health}`
end

-- Studio only (round 53): read the Warden state for proofs: whether the core
-- cut has fired, the caller's flares and health, and each live enemy with
-- wave, kind, warden flag, position and its body scale against the stock rig.
function TrialService._devWarden(player: Player): (boolean, string)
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
	return TrialService._devClock(player, n)
end)
DevHook.register("health", function(player: Player, n: any): (boolean, string)
	return TrialService._devHealth(player, n)
end)
DevHook.register("cold", function(player: Player, _arg: any): (boolean, string)
	return TrialService._devCold(player)
end)
DevHook.register("soot", function(player: Player, arg: any): (boolean, string)
	return TrialService._devSoot(player, arg)
end)
DevHook.register("rerun", function(player: Player, _arg: any): (boolean, string)
	return TrialService._devRerunThree(player)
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
	return TrialService._devRerunTwo(player)
end)
DevHook.register("run", function(player: Player, _arg: any): (boolean, string)
	return TrialService._devRun(player)
end)
DevHook.register("t2fx", function(player: Player, arg: any): (boolean, string)
	return TrialService._devFireFx(player, arg)
end)
DevHook.register("warden", function(player: Player, _arg: any): (boolean, string)
	return TrialService._devWarden(player)
end)
DevHook.register("span", function(player: Player, _arg: any): (boolean, string)
	return TrialService._devSpan(player)
end)
DevHook.register("spanally", function(player: Player, n: any): (boolean, string)
	return TrialService._devSpanAlly(player, n)
end)
DevHook.register("seats", function(player: Player, n: any): (boolean, string)
	return TrialService._devSeats(player, n)
end)
DevHook.register("room", function(player: Player, _arg: any): (boolean, string)
	return TrialService._devRoom(player)
end)
DevHook.register("rejoin", function(player: Player, _arg: any): (boolean, string)
	return TrialService._devRejoin(player)
end)
DevHook.register("late", function(player: Player, _arg: any): (boolean, string)
	return TrialService._devLateJoin(player)
end)
DevHook.register("wave", function(player: Player, wave: any): (boolean, string)
	return TrialService._devJumpWave(player, if typeof(wave) == "number" then wave else 0)
end)
DevHook.register("clear", function(player: Player, _arg: any): (boolean, string)
	return TrialService._devClear(player)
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

-- Read-only helpers for tests and the playtest checklist.
function TrialService.getHandles(): TrialTrain.Handles?
	return trainHandles
end

function TrialService.getPlatformHandles(): TrialSet.Handles?
	return platformHandles
end

function TrialService.getTrial(player: Player): Trial?
	return trials[player]
end

return TrialService
