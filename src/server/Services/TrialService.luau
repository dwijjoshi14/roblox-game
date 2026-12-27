--!strict
--[[
	TrialService.luau (server)
	Owns Trial One: "Next Stop" for each player. Server authoritative for the
	clock, waves, Silt, damage, flares, health, Marks, kiosk sales, the Patron
	choice and every autosave beat.

	Flow:
	  FlowSignals.TrialRequested -> startTrial(player)
	  Every 0.1 s: advance clock, spawn waves at 0:15 / 1:30 / 2:40 (cap 10 alive),
	    move and attack Silt, check wave clears, autosave Wave1..Wave3, check the
	    4:00 clock, autosave TrialClear and pay 175 Marks (150 + 25 team bonus).

	Client actions arrive on Net.TrialAction: Swing, Flare, Bandage,
	BuyBandage, BuyBaton, Decline, AcceptPatron, Retry, ReturnToPlatform. State goes back on
	Net.TrialState as a snapshot. The client never decides a number.
--]]

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Progress = require(Shared:WaitForChild("Progress"))
local TrialData = require(Shared:WaitForChild("TrialData"))
local TrialLogic = require(Shared:WaitForChild("TrialLogic"))
local TextData = require(Shared:WaitForChild("TextData"))
local ServiceText = TextData.Trial.Service

local DataService = require(script.Parent:WaitForChild("DataService"))
local FlowService = require(script.Parent:WaitForChild("FlowService"))
local RateLimiter = require(script.Parent.Parent:WaitForChild("RateLimiter"))
local FlowSignals = require(script.Parent.Parent:WaitForChild("FlowSignals"))
local TrialSet = require(script.Parent.Parent:WaitForChild("TrialSet"))

type SiltState = "Walk" | "Windup"

type Silt = {
	id: number,
	wave: number,
	rig: TrialSet.SiltRig,
	pos: Vector3,
	hp: number,
	state: SiltState,
	windupLeft: number,
	stunLeft: number,
	attackCooldown: number,
	bob: number,
	charging: boolean,
	hurtLeft: number,
	poseBase: CFrame,
}

type DyingSilt = {
	rig: TrialSet.SiltRig,
	base: CFrame,
	elapsed: number,
	seed: number,
}

type Phase = "Idle" | "Active" | "Clear" | "Fail"

type Trial = {
	phase: Phase,
	elapsed: number,
	health: number,
	wave: number,
	nextWave: number,
	pending: { number },
	spawned: { number },
	waveCleared: { boolean },
	flares: number,
	silt: { Silt },
	dying: { DyingSilt },
	nextSiltId: number,
	lastSwing: number,
	line: string,
	eventId: number,
	event: string,
	dirty: boolean,
	sentAt: number,
	finalWarned: boolean,
	patronDone: boolean,
	patronChosen: string,
	hitId: number,
	hitX: number,
	hitY: number,
	hitZ: number,
	flareId: number,
	fxX: number,
	fxY: number,
	fxZ: number,
	closed: boolean,
}

local TrialService = {}

local handles: TrialSet.Handles? = nil
local trials: { [Player]: Trial } = {}
local limitAction = RateLimiter.new(30, 1)

-- Silt spawn sides per wave. Extra Bearers would cycle the list.
local WAVE_POINTS: { [number]: { string } } = {
	[1] = { "CarriageFront", "CarriageFront" },
	[2] = { "CarriageFront", "PlatformRight", "CarriageRear" },
	[3] = { "CarriageFront", "PlatformLeft", "PlatformRight" },
}

local function setHandle(): TrialSet.Handles
	if handles == nil then
		handles = TrialSet.build()
	end
	return handles :: TrialSet.Handles
end

local function emitMotes(set: TrialSet.Handles, pos: Vector3, count: number)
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

local function refreshPatronMark(player: Player)
	local markId = player:GetAttribute(TrialData.PatronCall.MarkAttribute)
	if typeof(markId) == "string" and TrialLogic.hasPatronMark(markId) then
		applyPatronMark(player, markId)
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

local function send(player: Player, trial: Trial, force: boolean)
	local now = os.clock()
	if not force and not trial.dirty and now - trial.sentAt < 0.2 then
		return
	end
	trial.sentAt = now
	trial.dirty = false

	local record = DataService.get(player)
	local progress = if record then Progress.sanitize(record.data.progress) else Progress.empty()
	local bag = progress.kiosk
	local endsAt = 0
	if trial.phase == "Active" then
		endsAt = workspace:GetServerTimeNow() + TrialLogic.secondsLeft(trial.elapsed)
	end
	local snapshot: Net.TrialSnapshot = {
		active = trial.phase == "Active",
		phase = trial.phase,
		secondsLeft = TrialLogic.secondsLeft(trial.elapsed),
		endsAt = endsAt,
		health = trial.health,
		maxHealth = TrialData.Health.Max,
		wave = trial.wave,
		waveCount = #TrialData.Waves,
		marks = progress.marks,
		flares = trial.flares,
		siltAlive = #trial.silt,
		bandage = bag.bandage,
		ironBaton = bag.ironBaton,
		canBuyBandage = TrialLogic.canBuy(progress.marks, TrialData.Kiosk.Bandage.id, bag),
		canBuyBaton = TrialLogic.canBuy(progress.marks, TrialData.Kiosk.IronBaton.id, bag),
		patronChosen = trial.patronChosen,
		patronDone = trial.patronDone,
		bestTime = progress.bestClearSeconds,
		clearCount = progress.clearCount,
		patronMarkHeld = progress.patronMarkHeld,
		closed = trial.closed,
		eventId = trial.eventId,
		event = trial.event,
		line = trial.line,
		hitId = trial.hitId,
		hitX = trial.hitX,
		hitY = trial.hitY,
		hitZ = trial.hitZ,
		flareId = trial.flareId,
		fxX = trial.fxX,
		fxY = trial.fxY,
		fxZ = trial.fxZ,
	}
	Net.TrialState:FireClient(player, snapshot)
end

local function clearSilt(trial: Trial)
	for _, silt in trial.silt do
		silt.rig.model:Destroy()
	end
	trial.silt = {}
	for _, dying in trial.dying do
		dying.rig.model:Destroy()
	end
	trial.dying = {}
end

local function aliveCount(trial: Trial): number
	return #trial.silt
end

local function aliveInWave(trial: Trial, wave: number): number
	local count = 0
	for _, silt in trial.silt do
		if silt.wave == wave then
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

-- ------------------------------------------------------------------ wave spawning

local function spawnSilt(trial: Trial, wave: number, pointName: string)
	local set = setHandle()
	local point = set.points[pointName] or set.points.PlatformRight
	local id = trial.nextSiltId
	trial.nextSiltId += 1
	local rig = TrialSet.makeSilt(set.folder, id)
	local pos = Vector3.new(point.X, 0.45, point.Z)
	rig.model:PivotTo(CFrame.lookAt(pos, Vector3.new(0, 0.45, 4)))
	local silt: Silt = {
		id = id,
		wave = wave,
		rig = rig,
		pos = pos,
		hp = TrialData.Silt.Health,
		state = "Walk",
		windupLeft = 0,
		stunLeft = 0,
		attackCooldown = 0,
		bob = id * 0.7,
		charging = false,
		hurtLeft = 0,
		poseBase = CFrame.lookAt(pos, Vector3.new(0, 0.45, 4)),
	}
	table.insert(trial.silt, silt)
end

local function removeSiltAt(trial: Trial, index: number, burst: boolean)
	local silt = trial.silt[index]
	table.remove(trial.silt, index)
	if burst then
		local set = setHandle()
		emitMotes(set, silt.pos + Vector3.new(0, 0.7, 0), TrialData.Feedback.KillMotes)
		table.insert(trial.dying, {
			rig = silt.rig,
			base = silt.poseBase,
			elapsed = 0,
			seed = silt.id,
		})
	else
		silt.rig.model:Destroy()
	end
end

-- ------------------------------------------------------------------ player state changes

local function failTrial(player: Player, trial: Trial, line: string)
	if trial.phase ~= "Active" then
		return
	end
	trial.phase = "Fail"
	clearSilt(trial)
	mirrorHealth(player, 1)
	trial.line = line
	setEvent(trial, TrialData.Events.Fail)
	send(player, trial, true)
end

local function damageBearer(player: Player, trial: Trial, amount: number)
	if trial.phase ~= "Active" then
		return
	end
	trial.health = TrialLogic.applyDamage(trial.health, amount)
	mirrorHealth(player, trial.health)
	if TrialLogic.isFallen(trial.health) then
		failTrial(player, trial, TrialData.Lines.Fail)
	else
		setEvent(trial, TrialData.Events.Hurt)
		trial.dirty = true
	end
end

local function resetFlareSet()
	local set = setHandle()
	set.flareZone.Transparency = 1
	set.flareCore.Transparency = 1
	set.flareLight.Brightness = 0
end

local function clearTrial(player: Player, trial: Trial)
	if trial.phase ~= "Active" then
		return
	end
	local clearSeconds = math.min(TrialData.Clock.Seconds, math.max(0.1, trial.elapsed))
	trial.phase = "Clear"
	trial.elapsed = TrialData.Clock.Seconds
	clearSilt(trial)

	local reward = TrialLogic.clearMarks(true)
	local record = DataService.get(player)
	if record then
		local progress = Progress.recordClear(record.data.progress, clearSeconds, reward, os.time())
		record.data.progress = progress
		record.data.hasSave = true
		DataService.touch(player)
		trial.patronChosen = progress.patron
		trial.patronDone = progress.patron ~= ""
		-- Write the TrialClear beat in the background. The card goes out at once even
		-- when DataStores fail, so a bad save can never stall the result screen.
		task.spawn(function()
			FlowService.autosave(player, "TrialClear")
		end)
	end
	trial.line = fill(ServiceText.ClearToast, { reward = reward })
	setEvent(trial, TrialData.Events.Clear)
	send(player, trial, true)
end

-- Leave the trial and return to the menu scene. Stops the run and its audio on the client.
local function returnToPlatform(player: Player, trial: Trial)
	if trial.phase == "Active" then
		return
	end
	clearSilt(trial)
	resetFlareSet()
	trial.phase = "Idle"
	trial.closed = true
	trial.line = ""
	trial.dirty = true
	send(player, trial, true)
	trials[player] = nil
	FlowService.openMenu(player)
end

local function startTrial(player: Player, retry: boolean)
	local record = DataService.get(player)
	if record == nil then
		return
	end
	local old = trials[player]
	if old then
		clearSilt(old)
	end
	local progress = Progress.sanitize(record.data.progress)
	-- First run: 40 Marks once, so a bandage is buyable before wave 1.
	if not progress.purseGranted then
		progress.marks, progress.purseGranted = TrialLogic.claimStartingPurse(progress.marks, progress.purseGranted)
		record.data.progress = progress
		DataService.touch(player)
		task.spawn(function()
			saveRecord(player)
		end)
	end
	-- The accepted Patron's Mark travels with the saved run.
	if TrialLogic.hasPatronMark(progress.patron) then
		applyPatronMark(player, progress.patron)
	else
		player:SetAttribute(TrialData.PatronCall.MarkAttribute, nil)
	end
	local set = setHandle()
	local trial: Trial = {
		phase = "Active",
		elapsed = 0,
		health = TrialData.Health.Max,
		wave = 0,
		nextWave = 1,
		pending = { 0, 0, 0 },
		spawned = { 0, 0, 0 },
		waveCleared = { false, false, false },
		flares = TrialData.Flare.Count,
		silt = {},
		dying = {},
		nextSiltId = 0,
		lastSwing = -10,
		line = if retry then TrialData.Lines.Retry else TrialData.Lines.Arrived,
		eventId = 0,
		event = TrialData.Events.Start,
		dirty = true,
		sentAt = 0,
		finalWarned = false,
		patronDone = progress.patron ~= "",
		patronChosen = progress.patron,
		hitId = 0,
		hitX = 0,
		hitY = 0,
		hitZ = 0,
		flareId = 0,
		fxX = 0,
		fxY = 0,
		fxZ = 0,
		closed = false,
	}
	trials[player] = trial
	teleportToSpawn(player, set.spawn)
	mirrorHealth(player, trial.health)
	setEvent(trial, TrialData.Events.Start)
	send(player, trial, true)
end

-- ------------------------------------------------------------------ Silt movement

local DOOR_Z = -7.9
local DOOR_HALF = 2.2
-- Silt waits at doorInside (z = -9.4) until the lane is open, so the lane test must
-- accept anything at or in front of that point; with a tighter value Silt deadlocks
-- at the door and never reaches the platform.
local DOOR_LANE_Z = -9.6

local function aimPoint(silt: Silt, targetPos: Vector3): Vector3
	local set = setHandle()
	local siltInside = silt.pos.Z < DOOR_Z
	local targetInside = targetPos.Z < DOOR_Z
	if siltInside and not targetInside then
		if math.abs(silt.pos.X) <= DOOR_HALF and silt.pos.Z >= DOOR_LANE_Z then
			return Vector3.new(targetPos.X, 0, -5.5)
		end
		return set.doorInside
	end
	if not siltInside and targetInside then
		if math.abs(silt.pos.X) <= DOOR_HALF and silt.pos.Z < -6.6 then
			return Vector3.new(targetPos.X, 0, -11.0)
		end
		return set.doorOutside
	end
	return Vector3.new(targetPos.X, 0, targetPos.Z)
end

local function moveSilt(silt: Silt, aim: Vector3, dt: number)
	local to = Vector3.new(aim.X - silt.pos.X, 0, aim.Z - silt.pos.Z)
	local dist = to.Magnitude
	if dist <= 0.01 then
		return
	end
	local step = math.min(dist, TrialData.Silt.Speed * dt)
	local dir = to / dist
	local nextX = silt.pos.X + dir.X * step
	local nextZ = silt.pos.Z + dir.Z * step

	if silt.pos.Z < DOOR_Z then
		-- Inside the carriage: walls clamp, the doorway corridor lets Silt through.
		nextX = math.clamp(nextX, -11.3, 11.3)
		if math.abs(silt.pos.X) <= DOOR_HALF and silt.pos.Z >= DOOR_LANE_Z then
			nextZ = math.clamp(nextZ, -13.0, -6.6)
		else
			nextZ = math.clamp(nextZ, -13.0, -8.35)
		end
	else
		-- On the platform: open floor, carriage side blocked except the doorway.
		nextX = math.clamp(nextX, -27.0, 27.0)
		if math.abs(silt.pos.X) <= DOOR_HALF then
			nextZ = math.clamp(nextZ, -13.0, 18.0)
		else
			nextZ = math.clamp(nextZ, -6.5, 18.0)
		end
	end
	silt.pos = Vector3.new(nextX, 0.45, nextZ)
end

local function poseSilt(silt: Silt, targetPos: Vector3)
	local look = TrialData.SiltLook
	local rig = silt.rig
	local rise = if silt.state == "Windup" then 0.32 * (1 - silt.windupLeft / TrialData.Silt.Windup) else 0
	local bob = math.sin(silt.bob) * look.Wobble * 0.4
	local pos = Vector3.new(silt.pos.X, 0.45 + rise + bob, silt.pos.Z)
	local face = Vector3.new(targetPos.X, 0.45, targetPos.Z)
	if flatDistance(silt.pos, targetPos) < 0.05 then
		face = pos + Vector3.new(0, 0, -1)
	end
	local hurt = if silt.hurtLeft > 0 then math.clamp(silt.hurtLeft / look.HurtTime, 0, 1) else 0
	local breath = math.sin(silt.bob * look.BreathSpeed + silt.id * 0.9)
	local breathLift = breath * look.Breath
	local sway = math.sin(silt.bob * 0.8 + silt.id * 1.3) * look.Sway
	-- Slight forward lean, a walk sway, and a sharp back flinch on a hit.
	local lean = look.Lean + rise * 0.25 - hurt * look.FlinchAngle
	local base = CFrame.lookAt(pos, face) * CFrame.Angles(lean, 0, sway)
	silt.poseBase = base
	rig.model:PivotTo(base)
	rig.body.CFrame = base * CFrame.new(0, breathLift, 0)
	rig.hood.CFrame = base
		* CFrame.new(look.HoodOffset[1], look.HoodOffset[2] + breathLift * 1.35 - hurt * 0.06, look.HoodOffset[3])
		* CFrame.Angles(hurt * 0.22, 0, -sway * 0.5)
	local armSwing = sway * 0.6 + hurt * 0.35
	rig.armL.CFrame = base
		* CFrame.new(-look.ArmOffsetX, look.ArmOffsetY + breathLift * 0.5, look.ArmOffsetZ)
		* CFrame.Angles(0, 0, -armSwing)
	rig.armR.CFrame = base
		* CFrame.new(look.ArmOffsetX, look.ArmOffsetY + breathLift * 0.5, look.ArmOffsetZ)
		* CFrame.Angles(0, 0, armSwing)
	for i, mark in rig.marks do
		local side = if i == 1 then -1 else 1
		mark.CFrame = base
			* CFrame.new(side * look.MarkOffsetX, look.MarkOffsetY + breathLift * 0.9, look.MarkOffsetZ - hurt * 0.05)
	end
	-- Wet-cloth motion: the hem drags behind the walk, widening and narrowing like soaked cloth.
	local width = 1 + 0.16 * math.sin(silt.bob * 2.1 + silt.id)
	local height = 0.86 + 0.22 * math.sin(silt.bob * 1.3 + 1 + silt.id)
	local depth = 1 + 0.1 * math.sin(silt.bob * 1.7 + silt.id)
	rig.hem.Size = Vector3.new(look.HemSize[1] * width, look.HemSize[2] * height, look.HemSize[3] * depth)
	local drag = math.sin(silt.bob * 0.9 + silt.id) * look.Wobble
	local hem = base
		* CFrame.new(0, -0.32 - (1 - height) * 0.2, 0.1 + drag)
		* CFrame.Angles(math.sin(silt.bob * 1.4) * 0.12, drag * 1.1, math.sin(silt.bob * 1.7 + silt.id) * 0.08)
	rig.hem.CFrame = hem

	local charging = silt.state == "Windup" and silt.stunLeft <= 0
	if charging ~= silt.charging then
		silt.charging = charging
		local c = if charging then look.ChargeColor else look.MarkColor
		local markColor = Color3.new(c[1], c[2], c[3])
		for _, mark in rig.marks do
			mark.Color = markColor
		end
	end
end

-- Death collapse: the body tips, sinks through the floor and fades, then is destroyed.
local function updateDying(trial: Trial, dt: number)
	for i = #trial.dying, 1, -1 do
		local dying = trial.dying[i]
		dying.elapsed += dt
		local look = TrialData.SiltLook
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
			table.remove(trial.dying, i)
		end
	end
end

local function updateSilts(player: Player, trial: Trial, dt: number)
	local root = rootOf(player)
	if root == nil then
		return
	end
	local targetPos = root.Position
	for i = #trial.silt, 1, -1 do
		local silt = trial.silt[i]
		if silt == nil then
			continue
		end
		silt.bob += dt * 3.5
		if silt.hurtLeft > 0 then
			silt.hurtLeft = math.max(0, silt.hurtLeft - dt)
		end
		if silt.stunLeft > 0 then
			silt.stunLeft -= dt
			silt.state = "Walk"
			silt.windupLeft = 0
		elseif silt.state == "Windup" then
			silt.windupLeft -= dt
			if silt.windupLeft <= 0 then
				local sameZone = (silt.pos.Z < DOOR_Z) == (targetPos.Z < DOOR_Z)
				if sameZone and flatDistance(silt.pos, targetPos) <= TrialData.Silt.AttackRange * 1.5 then
					damageBearer(player, trial, TrialData.Silt.Damage)
				end
				silt.state = "Walk"
				silt.attackCooldown = TrialData.Silt.Cooldown
				if trial.phase ~= "Active" then
					return
				end
			end
		else
			if silt.attackCooldown > 0 then
				silt.attackCooldown -= dt
			end
			local aim = aimPoint(silt, targetPos)
			moveSilt(silt, aim, dt)
			local sameZone = (silt.pos.Z < DOOR_Z) == (targetPos.Z < DOOR_Z)
			if
				sameZone
				and silt.attackCooldown <= 0
				and flatDistance(silt.pos, targetPos) <= TrialData.Silt.AttackRange
			then
				silt.state = "Windup"
				silt.windupLeft = TrialData.Silt.Windup
			end
		end
		poseSilt(silt, targetPos)
	end
end

-- ------------------------------------------------------------------ clock tick

local function activeTick(player: Player, trial: Trial, dt: number)
	trial.elapsed += dt

	-- Fell off the platform: same as falling in the trial.
	local root = rootOf(player)
	if root and root.Position.Y < -12 then
		teleportToSpawn(player, setHandle().spawn)
		failTrial(player, trial, TrialData.Lines.Fall)
		return
	end

	-- Wave starts at 0:15, 1:30 and 2:40.
	while trial.nextWave <= #TrialData.Waves do
		local def = TrialData.Waves[trial.nextWave]
		if trial.elapsed < def.at then
			break
		end
		local wave = trial.nextWave
		trial.pending[wave] = TrialLogic.waveCount(wave, 1)
		trial.nextWave += 1
		trial.wave = wave
		setEvent(trial, TrialData.Events.Wave)
		say(trial, TrialData.Lines[`Wave{wave}`])
	end

	-- Spawn as many as the alive cap allows; the rest wait for room.
	for wave = 1, #TrialData.Waves do
		local pending = trial.pending[wave]
		if pending > 0 then
			local room = TrialLogic.spawnAllowed(pending, aliveCount(trial))
			local points = WAVE_POINTS[wave] or WAVE_POINTS[3]
			for _ = 1, room do
				local slot = (trial.spawned[wave] % #points) + 1
				spawnSilt(trial, wave, points[slot])
				trial.spawned[wave] += 1
				trial.pending[wave] -= 1
				trial.dirty = true
			end
		end
	end

	-- Wave clear: every Silt of that wave is gone. Autosave the beat.
	for wave = 1, #TrialData.Waves do
		if
			not trial.waveCleared[wave]
			and trial.pending[wave] == 0
			and trial.spawned[wave] > 0
			and aliveInWave(trial, wave) == 0
		then
			trial.waveCleared[wave] = true
			local beat = TrialLogic.waveBeat(wave)
			if beat then
				task.spawn(function()
					FlowService.autosave(player, beat)
				end)
			end
			setEvent(trial, TrialData.Events.WaveClear)
			say(trial, TrialData.Lines.WaveClear)
		end
	end

	-- Final 30 seconds: no new Silt, warn once.
	if not trial.finalWarned and TrialLogic.inFinalStretch(trial.elapsed) then
		trial.finalWarned = true
		setEvent(trial, TrialData.Events.FinalWarning)
		say(trial, TrialData.Lines.FinalWarning)
	end

	if TrialLogic.isClockOver(trial.elapsed) then
		clearTrial(player, trial)
		return
	end

	updateSilts(player, trial, dt)
end

local function runTick(dt: number)
	for player, trial in trials do
		if player.Parent ~= Players then
			clearSilt(trial)
			trials[player] = nil
			continue
		end
		if trial.phase == "Active" then
			activeTick(player, trial, dt)
		end
		if trials[player] == trial then
			updateDying(trial, dt)
		end
		if trials[player] == trial and (trial.phase ~= "Active" or trial.dirty) then
			send(player, trial, false)
		end
	end
end

-- ------------------------------------------------------------------ client actions

local function handleSwing(player: Player, trial: Trial)
	if trial.phase ~= "Active" then
		return
	end
	local now = os.clock()
	if not TrialLogic.canSwing(trial.lastSwing, now) then
		return
	end
	local root = rootOf(player)
	if root == nil then
		return
	end
	trial.lastSwing = now
	local origin = root.Position
	local bestIndex = 0
	local bestDist = math.huge
	for i, silt in trial.silt do
		local dist = flatDistance(silt.pos, origin)
		if TrialLogic.inReach(dist) and math.abs(silt.pos.Y - origin.Y) < 6 and dist < bestDist then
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
	local silt = trial.silt[bestIndex]
	local damage = TrialLogic.batonDamage(progress.kiosk.ironBaton)
	local hitPos = Vector3.new(silt.pos.X, 0.8, silt.pos.Z)
	trial.hitId = silt.id
	trial.hitX = hitPos.X
	trial.hitY = hitPos.Y
	trial.hitZ = hitPos.Z
	silt.hurtLeft = TrialData.SiltLook.HurtTime
	silt.hp = TrialLogic.applyDamage(silt.hp, damage)
	if TrialLogic.isFallen(silt.hp) then
		removeSiltAt(trial, bestIndex, true)
		setEvent(trial, TrialData.Events.Kill)
	else
		emitMotes(setHandle(), hitPos, TrialData.Feedback.HitMotes)
		setEvent(trial, TrialData.Events.Hit)
	end
end

local function handleFlare(player: Player, trial: Trial)
	if trial.phase ~= "Active" then
		return
	end
	if trial.flares <= 0 then
		setEvent(trial, TrialData.Events.Error)
		say(trial, TrialData.Lines.NoFlares)
		return
	end
	local root = rootOf(player)
	if root == nil then
		return
	end
	trial.flares -= 1
	local origin = root.Position
	local set = setHandle()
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
	set.flareLight.Brightness = TrialData.Flare.LightKick
	set.flareSmoke:Emit(TrialData.Flare.SmokePuffs)
	local stunned = 0
	for _, silt in trial.silt do
		if TrialLogic.inFlareRadius(flatDistance(silt.pos, origin)) then
			silt.stunLeft = math.max(silt.stunLeft, TrialData.Flare.StunSeconds)
			silt.state = "Walk"
			silt.windupLeft = 0
			stunned += 1
		end
	end
	if stunned > 0 then
		setEvent(trial, TrialData.Events.Flare)
		say(trial, TrialData.Lines.Stun)
	else
		setEvent(trial, TrialData.Events.Stun)
		trial.dirty = true
	end
end

local function handleBandage(player: Player, trial: Trial)
	if trial.phase ~= "Active" then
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
		say(trial, TrialData.Lines.NoBandage)
		return
	end
	if not TrialLogic.canUseBandage(trial.health, TrialData.Health.Max, bag) then
		setEvent(trial, TrialData.Events.Error)
		say(trial, TrialData.Lines.FullHealth)
		return
	end
	local nextHealth, healed = TrialLogic.bandageHeal(trial.health, TrialData.Health.Max, TrialData.Bandage.Heal)
	progress.kiosk.bandage = bag.bandage - 1
	record.data.progress = progress
	DataService.touch(player)
	task.spawn(function()
		saveRecord(player)
	end)
	trial.health = nextHealth
	mirrorHealth(player, trial.health)
	setEvent(trial, TrialData.Events.Bandage)
	say(trial, fill(ServiceText.BandageUsed, { healed = healed }))
end

local function handleBuy(player: Player, itemId: string)
	local record = DataService.get(player)
	if record == nil then
		return
	end
	local trial = trials[player]
	local progress = Progress.sanitize(record.data.progress)
	local result = TrialLogic.buy(progress.marks, itemId, progress.kiosk)
	if not result.ok then
		if trial then
			setEvent(trial, TrialData.Events.Error)
			if result.reason == "marks" then
				say(trial, TrialData.Lines.NotEnoughMarks)
			elseif result.reason == "owned" then
				say(trial, TrialData.Lines.AlreadyOwned)
			end
		end
		return
	end
	progress.marks = result.marks
	progress.kiosk.bandage = result.bag.bandage
	progress.kiosk.ironBaton = result.bag.ironBaton
	record.data.progress = progress
	DataService.touch(player)
	task.spawn(function()
		saveRecord(player)
	end)
	if trial then
		setEvent(trial, TrialData.Events.Buy)
		local line = if itemId == TrialData.Kiosk.Bandage.id
			then TrialData.Lines.BuyBandage
			else TrialData.Lines.BuyBaton
		say(trial, line)
	end
end

local function handlePatron(player: Player, trial: Trial, action: string, value: unknown)
	if trial.phase ~= "Clear" or trial.patronDone then
		return
	end
	local record = DataService.get(player)
	if record == nil then
		return
	end
	local progress = Progress.sanitize(record.data.progress)
	if action == "Decline" then
		progress.marks = TrialLogic.declineMarks(progress.marks)
		progress.patron = "none"
		progress.patronMarkHeld = false
		record.data.progress = progress
		DataService.touch(player)
		task.spawn(function()
			saveRecord(player)
		end)
		trial.patronChosen = "none"
		trial.patronDone = true
		setEvent(trial, TrialData.Events.Decline)
		say(trial, TrialData.PatronCall.DeclineLine)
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
	for _, patron in TrialData.Patrons do
		if patron.id == patronId then
			patronName = patron.name
		end
	end
	progress.patron = patronId
	progress.patronMarkHeld = true
	record.data.progress = progress
	DataService.touch(player)
	task.spawn(function()
		saveRecord(player)
	end)
	applyPatronMark(player, patronId)
	trial.patronChosen = patronId
	trial.patronDone = true
	setEvent(trial, TrialData.Events.AcceptPatron)
	say(trial, `{TrialData.PatronCall.AcceptLine} {TrialLogic.patronWatchLine(patronName)}`)
end

local function onAction(player: Player, action: unknown, value: unknown)
	if typeof(action) ~= "string" then
		return
	end
	if not limitAction.allow(player) then
		return
	end
	local trial = trials[player]
	if action == "Retry" then
		if trial ~= nil and trial.phase == "Fail" then
			startTrial(player, true)
		end
		return
	end
	if action == "ReturnToPlatform" then
		if trial ~= nil then
			returnToPlatform(player, trial)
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
	if trial == nil then
		return
	end
	if action == "Swing" then
		handleSwing(player, trial)
	elseif action == "Flare" then
		handleFlare(player, trial)
	elseif action == "Bandage" then
		handleBandage(player, trial)
	elseif action == "Decline" or action == "AcceptPatron" then
		handlePatron(player, trial, action, value)
	end
	send(player, trial, true)
end

-- ------------------------------------------------------------------ lifecycle

function TrialService.init()
	local set = setHandle()
	print(`[TrialService] Trial One set: {set.parts} parts, {set.lights} lights, {set.emitters} emitters`)
	Net.TrialAction.OnServerEvent:Connect(function(player: Player, action: unknown, value: unknown)
		local results = table.pack(pcall(onAction, player, action, value))
		if not results[1] then
			warn(`[TrialService] action failed: {results[2]}`)
		end
	end)
	FlowSignals.TrialRequested.Event:Connect(function(player: Player)
		task.spawn(function()
			local results = table.pack(pcall(startTrial, player, false))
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
			clearSilt(trial)
			trials[player] = nil
		end
	end)
	-- Character respawn (for example after a fall) lands back on the trial platform.
	Players.PlayerAdded:Connect(function(player: Player)
		player.CharacterAdded:Connect(function(character: Model)
			task.wait(0.1)
			refreshPatronMark(player)
			local trial = trials[player]
			if trial and trial.phase == "Active" and character.Parent then
				character:PivotTo(setHandle().spawn)
			end
		end)
	end)
	for _, player in Players:GetPlayers() do
		player.CharacterAdded:Connect(function(character: Model)
			task.wait(0.1)
			refreshPatronMark(player)
			local trial = trials[player]
			if trial and trial.phase == "Active" and character.Parent then
				character:PivotTo(setHandle().spawn)
			end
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

-- Read-only helpers for tests and the playtest checklist.
function TrialService.getHandles(): TrialSet.Handles?
	return handles
end

function TrialService.getTrial(player: Player): Trial?
	return trials[player]
end

return TrialService
