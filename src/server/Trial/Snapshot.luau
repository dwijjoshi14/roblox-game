--!strict
--[[
	Snapshot.luau (server/Trial)
	Moved from Services/TrialService.luau. Same functions, same order.
]]
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GiftData = require(Shared:WaitForChild("GiftData"))
local Net = require(Shared:WaitForChild("Net"))
local Progress = require(Shared:WaitForChild("Progress"))
local TrialData = require(Shared:WaitForChild("TrialData"))
local TrialLogic = require(Shared:WaitForChild("TrialLogic"))
local TrialCold = require(Shared:WaitForChild("TrialCold"))
local TrialTwoRules = require(Shared:WaitForChild("TrialTwoRunRules"))
local DataService = require(script.Parent.Parent:WaitForChild("Services"):WaitForChild("DataService"))
local TrialLampFloor = require(script.Parent.Parent:WaitForChild("TrialLampFloor"))

local Hub = require(script.Parent:WaitForChild("Hub"))
local Boss: any = Hub.bossApi
type Trial = Hub.Trial
type Room = Hub.Room

local setFor: any = nil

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
	-- Round 115: a paused swing drops its buffered press instead of firing on resume.
	trial.swingBuffered = false
	trial.swingBufferedAt = -10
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
		-- Round 122 GFT-01: held time does not eat gift cooldown or ring life.
		trial.giftCooldownUntil += now - trial.pausedAt
		if trial.giftRingUntil > trial.pausedAt then
			trial.giftRingUntil += now - trial.pausedAt
		end
		-- Round 123 GFT-01 part 2: held time does not eat decoy, dust, ultimate
		-- windup or room dust zones either.
		if trial.giftDecoyUntil > trial.pausedAt then
			trial.giftDecoyUntil += now - trial.pausedAt
		end
		if trial.giftDustUntil > trial.pausedAt then
			trial.giftDustUntil += now - trial.pausedAt
		end
		if trial.ultPendingAt > trial.pausedAt then
			trial.ultPendingAt += now - trial.pausedAt
		end
		if trial.lineMarkUntil > trial.pausedAt then
			trial.lineMarkUntil += now - trial.pausedAt
		end
		if trial.lineCutUntil > trial.pausedAt then
			trial.lineCutUntil += now - trial.pausedAt
		end
		for _, zone in trial.room.giftDust do
			if zone.untilAt > trial.pausedAt then
				zone.untilAt += now - trial.pausedAt
			end
		end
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
	-- Round 122 GFT-01: Charge, active gift and Lantern Ring, all server-owned.
	local clockNow = os.clock()
	local serverNow = workspace:GetServerTimeNow()
	local gift = GiftData.activeFor(trial.patronPick)
	local cooldownLeft = math.max(0, trial.giftCooldownUntil - clockNow)
	local ringLeft = math.max(0, trial.giftRingUntil - clockNow)
	local decoyLeft = math.max(0, trial.giftDecoyUntil - clockNow)
	local dustLeft = math.max(0, trial.giftDustUntil - clockNow)
	local lineMarkLeft = math.max(0, trial.lineMarkUntil - clockNow)
	local lineCutLeft = math.max(0, trial.lineCutUntil - clockNow)
	local markX, markY, markZ = trial.giftMarkX, trial.giftMarkY, trial.giftMarkZ
	if trial.giftMarkId >= 0 then
		for _, enemy in room.enemies do
			if enemy.id == trial.giftMarkId then
				markX = enemy.pos.X
				markY = enemy.pos.Y
				markZ = enemy.pos.Z
				break
			end
		end
	end
	local snapshot: Net.TrialSnapshot = {
		-- Round 126 BOS-01: The Conductor state, nil outside his fight.
		boss = if trial.trialId == "trial-three" then Boss.snapshot(room, serverNow) else nil,
		active = trial.phase == "Active",
		trialId = trial.trialId,
		roomId = room.id,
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
		-- Round 121 ST-01: the HUD and client movement read these server values.
		maxHealth = trial.maxHealth,
		walkSpeed = trial.walkSpeed,
		dodgeCooldown = trial.dodgeCooldown,
		-- Round 130: true while dodge fatigue slows the next dodge.
		dodgeWinded = TrialLogic.dodgeWinded(trial.dodgeWindedUntil, clockNow),
		-- Round 136: The Cut Line mark and cut flash, server-owned.
		lineMarked = lineMarkLeft > 0,
		lineMarkX = trial.lineMarkX,
		lineMarkY = trial.lineMarkY,
		lineMarkZ = trial.lineMarkZ,
		lineMarkDirX = trial.lineMarkDirX,
		lineMarkDirZ = trial.lineMarkDirZ,
		lineMarkEndsAt = if lineMarkLeft > 0 then serverNow + lineMarkLeft else 0,
		lineCutEndsAt = if lineCutLeft > 0 then serverNow + lineCutLeft else 0,
		bandageTime = trial.bandageTime,
		wave = room.wave,
		waveCount = #trial.def.Waves,
		doorOpen = if isTwo and room.twoRework then room.runDoorOpen else nil,
		doorGroupsLeft = if isTwo and room.twoRework
			then math.max(0, #TrialTwoRules.GROUPS - room.runGroupsCleared)
			else nil,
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
		-- Round 116 CMB-02: server hit flags for counter and poise break cues.
		counter = trial.counterHit,
		poiseBroken = trial.poiseBreak,
		dodgeX = trial.dodgeX,
		dodgeZ = trial.dodgeZ,
		hurtX = trial.hurtX,
		hurtZ = trial.hurtZ,
		flareId = trial.flareId,
		fxX = trial.fxX,
		fxY = trial.fxY,
		fxZ = trial.fxZ,
		-- Round 122 GFT-01: Charge, Patron pick, gift button numbers and ring zone.
		charge = trial.charge,
		patronPick = trial.patronPick,
		giftId = if gift ~= nil then gift.id else "",
		giftCost = if gift ~= nil then gift.cost else 0,
		giftCooldown = if gift ~= nil then gift.cooldown else 0,
		giftCooldownUntil = if cooldownLeft > 0 then serverNow + cooldownLeft else 0,
		ringId = trial.giftRingId,
		ringX = trial.giftRingX,
		ringY = trial.giftRingY,
		ringZ = trial.giftRingZ,
		ringRadius = trial.giftRingRadius,
		ringEndsAt = if ringLeft > 0 then serverNow + ringLeft else 0,
		-- Round 123 GFT-01 part 2: every remaining gift's server state.
		ultimateUsed = trial.giftUltimateUsed,
		markId = trial.giftMarkId,
		markHits = trial.giftMarkHits,
		markX = markX,
		markY = markY,
		markZ = markZ,
		compoundStacks = trial.compoundStacks,
		compoundBonus = trial.compoundBonus,
		decoyId = trial.giftDecoyId,
		decoyX = trial.giftDecoyX,
		decoyY = trial.giftDecoyY,
		decoyZ = trial.giftDecoyZ,
		decoyEndsAt = if decoyLeft > 0 then serverNow + decoyLeft else 0,
		dustId = trial.giftDustId,
		dustX = trial.giftDustX,
		dustY = trial.giftDustY,
		dustZ = trial.giftDustZ,
		dustRadius = trial.giftDustRadius,
		dustEndsAt = if dustLeft > 0 then serverNow + dustLeft else 0,
		repeatId = trial.giftRepeatId,
		repeatX = trial.giftRepeatX,
		repeatY = trial.giftRepeatY,
		repeatZ = trial.giftRepeatZ,
		repeatDamage = trial.giftRepeatDamage,
		laneId = trial.giftLaneId,
		laneX = trial.giftLaneX,
		laneY = trial.giftLaneY,
		laneZ = trial.giftLaneZ,
		laneDirX = trial.giftLaneDirX,
		laneDirZ = trial.giftLaneDirZ,
		laneLength = trial.giftLaneLength,
		laneHalfWidth = trial.giftLaneHalfWidth,
		giftPassive = trial.giftPassive,
		castGiftId = trial.giftCastId,
	}
	Net.TrialState:FireClient(player, snapshot)
end

local function flatDistance(a: Vector3, b: Vector3): number
	local dx = a.X - b.X
	local dz = a.Z - b.Z
	return math.sqrt(dx * dx + dz * dz)
end

-- Round 105: Night Bell halves the Hearth to 4 x 4. Same slab and four rim
-- bars, no new part; the rim stays 0.30 tall so the half edge still reads.
local function shrinkHearth(set: TrialLampFloor.Handles)
	local o = set.origin.Position
	set.hearthSlab.Size = Vector3.new(4, set.hearthSlab.Size.Y, 4)
	for _, bar in set.hearthRim do
		local y = bar.Position.Y
		if bar.Name == "HearthRimN" then
			bar.Size = Vector3.new(4.4, bar.Size.Y, 0.22)
			bar.CFrame = CFrame.new(o.X, y, o.Z - 2.2)
		elseif bar.Name == "HearthRimS" then
			bar.Size = Vector3.new(4.4, bar.Size.Y, 0.22)
			bar.CFrame = CFrame.new(o.X, y, o.Z + 2.2)
		elseif bar.Name == "HearthRimW" then
			bar.Size = Vector3.new(0.22, bar.Size.Y, 4.4)
			bar.CFrame = CFrame.new(o.X - 2.2, y, o.Z)
		elseif bar.Name == "HearthRimE" then
			bar.Size = Vector3.new(0.22, bar.Size.Y, 4.4)
			bar.CFrame = CFrame.new(o.X + 2.2, y, o.Z)
		end
	end
end

local function resetHearth(set: TrialLampFloor.Handles)
	local o = set.origin.Position
	set.hearthSlab.Size = Vector3.new(8, set.hearthSlab.Size.Y, 8)
	for _, bar in set.hearthRim do
		local y = bar.Position.Y
		if bar.Name == "HearthRimN" then
			bar.Size = Vector3.new(8.4, bar.Size.Y, 0.22)
			bar.CFrame = CFrame.new(o.X, y, o.Z - 4.2)
		elseif bar.Name == "HearthRimS" then
			bar.Size = Vector3.new(8.4, bar.Size.Y, 0.22)
			bar.CFrame = CFrame.new(o.X, y, o.Z + 4.2)
		elseif bar.Name == "HearthRimW" then
			bar.Size = Vector3.new(0.22, bar.Size.Y, 8.4)
			bar.CFrame = CFrame.new(o.X - 4.2, y, o.Z)
		elseif bar.Name == "HearthRimE" then
			bar.Size = Vector3.new(0.22, bar.Size.Y, 8.4)
			bar.CFrame = CFrame.new(o.X + 4.2, y, o.Z)
		end
	end
end

-- Round 105: nearest lit Wick Post for a Soot. Returns index and post centre.
local function nearestLitPost(room: Room, fromPos: Vector3): (number?, Vector3?)
	local set = setFor(room)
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

local Snapshot = {}

function Snapshot.install(S: any)
	S.paintWick = paintWick
	S.resetWicks = resetWicks
	S.rootOf = rootOf
	S.humanoidOf = humanoidOf
	S.mirrorHealth = mirrorHealth
	S.saveRecord = saveRecord
	S.setEvent = setEvent
	S.fill = fill
	S.say = say
	S.memberCount = memberCount
	S.memberList = memberList
	S.seatCount = seatCount
	S.roomEvent = roomEvent
	S.roomSay = roomSay
	S.roomDirty = roomDirty
	S.pauseTrial = pauseTrial
	S.resumeTrial = resumeTrial
	S.send = send
	S.flatDistance = flatDistance
	S.shrinkHearth = shrinkHearth
	S.resetHearth = resetHearth
	S.nearestLitPost = nearestLitPost
	S.wickPostList = wickPostList
	S.togglePause = togglePause
end

function Snapshot.bind(S: any)
	setFor = S.setFor
end

return Snapshot
