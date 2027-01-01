--!strict
--[[
	TrialService.luau (server)
	Thin router for the Trial server modules under server/Trial/.
	Owns the service lifecycle and keeps the public table and remote behaviour.
	Moved code lives in Rooms, Waves, Combat, EnemyBrain, Kiosk, Patrons,
	Snapshot and DevCommands; Hub holds the shared types and room tables.
]]

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local HubLogic = require(Shared:WaitForChild("HubLogic"))
local Net = require(Shared:WaitForChild("Net"))
local Progress = require(Shared:WaitForChild("Progress"))
local Stats = require(Shared:WaitForChild("Stats"))
local TextData = require(Shared:WaitForChild("TextData"))
local TrialData = require(Shared:WaitForChild("TrialData"))
local TrialLogic = require(Shared:WaitForChild("TrialLogic"))

local DataService = require(script.Parent:WaitForChild("DataService"))
local FlowService = require(script.Parent:WaitForChild("FlowService"))
local FlowSignals = require(script.Parent.Parent:WaitForChild("FlowSignals"))
local RateLimiter = require(script.Parent.Parent:WaitForChild("RateLimiter"))
local TrialSet = require(script.Parent.Parent:WaitForChild("TrialSet"))
local TrialTrain = require(script.Parent.Parent:WaitForChild("TrialTrain"))

local TrialFolder = script.Parent.Parent:WaitForChild("Trial")
local Hub = require(TrialFolder:WaitForChild("Hub"))
local SetPool = require(TrialFolder:WaitForChild("SetPool"))
local Snapshot = require(TrialFolder:WaitForChild("Snapshot"))
local Rooms = require(TrialFolder:WaitForChild("Rooms"))
local Waves = require(TrialFolder:WaitForChild("Waves"))
local Combat = require(TrialFolder:WaitForChild("Combat"))
local EnemyBrain = require(TrialFolder:WaitForChild("EnemyBrain"))
local Kiosk = require(TrialFolder:WaitForChild("Kiosk"))
local Patrons = require(TrialFolder:WaitForChild("Patrons"))
local Boss = require(TrialFolder:WaitForChild("Boss"))
local DevCommands = require(TrialFolder:WaitForChild("DevCommands"))
local MoveCheck = require(TrialFolder:WaitForChild("MoveCheck"))

type Trial = Hub.Trial

local TrialService = {}

local S: any = {}
SetPool.install(S)
Snapshot.install(S)
Rooms.install(S)
Waves.install(S)
Combat.install(S)
EnemyBrain.install(S)
Kiosk.install(S)
Patrons.install(S)
Boss.install(S)
DevCommands.install(S)
MoveCheck.install(S)

local trials = Hub.trials
local limitAction = Hub.limitAction
local limitBuyStat = RateLimiter.new(6, 1)
local limitPickPatron = RateLimiter.new(6, 1)
local send = S.send
local togglePause = S.togglePause
local startTrial = S.startTrial
local returnToPlatform = S.returnToPlatform
local forgiveMove = S.forgiveMove
local handleBuy = S.handleBuy
local handleSwing = S.handleSwing
local handleDodge = S.handleDodge
local handleFlare = S.handleFlare
local handleBandage = S.handleBandage
local handleSearch = S.handleSearch
local handleGift = S.handleGift
local handlePatron = S.handlePatron
local handleAftermath = S.handleAftermath
local refreshPatronMark = S.refreshPatronMark
local detachMember = S.detachMember
local clearSilt = S.clearSilt
local runTick = S.runTick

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
	elseif action == "Gift" then
		-- Round 122 GFT-01: intent only. No target, position or damage is read.
		handleGift(player, trial)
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

S.onAction = onAction

Snapshot.bind(S)
Rooms.bind(S)
Waves.bind(S)
Combat.bind(S)
EnemyBrain.bind(S)
Kiosk.bind(S)
Patrons.bind(S)
Boss.bind(S)
DevCommands.bind(S)
MoveCheck.bind(S)

local function onCharacterAdded(player: Player, character: Model)
	task.wait(0.1)
	refreshPatronMark(player)
	local trial = trials[player]
	if trial and trial.phase == "Active" and character.Parent then
		character:PivotTo(trial.spawn)
		-- Round 121 ST-01: a fresh character keeps the trial's max health.
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.MaxHealth = trial.maxHealth
			humanoid.Health = trial.maxHealth
		end
		forgiveMove(player, trial, "teleport")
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
	-- Round 121 ST-01: hub Stats purchase. The client sends only the stat line
	-- name; the server validates level, cost and Marks, writes the save, and
	-- returns the new levels and Marks.
	Net.BuyStat.OnServerInvoke = function(player: Player, line: unknown): Net.StatBuyResult
		local name = if typeof(line) == "string" then line else ""
		local record = DataService.get(player)
		local current = if record ~= nil then Progress.sanitize(record.data.progress) else Progress.empty()
		local result: Net.StatBuyResult = {
			ok = false,
			reason = "missing",
			line = name,
			level = if Stats.isLine(name) then current.stats[name] else 0,
			marks = current.marks,
			cost = 0,
			saved = false,
			stats = current.stats,
		}
		if not limitBuyStat.allow(player) or record == nil then
			return result
		end
		local before = if Stats.isLine(name) then current.stats[name] else 0
		local nextProgress, reason = Progress.buyStat(current, line, os.time())
		if nextProgress == nil then
			result.reason = reason
			result.level = before
			return result
		end
		record.data.progress = nextProgress
		if Progress.isMeaningful(nextProgress) then
			record.data.hasSave = true
		end
		DataService.touch(player)
		local ok, saved = pcall(function()
			return DataService.save(player)
		end)
		result.ok = true
		result.reason = ""
		result.level = nextProgress.stats[name]
		result.marks = nextProgress.marks
		result.cost = Stats.cost(before) or 0
		result.saved = ok and saved == true
		result.stats = nextProgress.stats
		return result
	end
	-- Round 122 GFT-01: hub Patron pick. Free, hub only (no active trial), saved
	-- as v7. The client sends only the Patron id string.
	Net.PickPatron.OnServerInvoke = function(player: Player, pick: unknown): Net.PatronPickResult
		local record = DataService.get(player)
		local current = if record ~= nil then Progress.sanitize(record.data.progress) else Progress.empty()
		local result: Net.PatronPickResult = {
			ok = false,
			reason = "missing",
			patronPick = current.patronPick,
			marks = current.marks,
			saved = false,
		}
		if not limitPickPatron.allow(player) or record == nil then
			return result
		end
		if trials[player] ~= nil then
			result.reason = "trial"
			return result
		end
		local nextProgress, reason = Progress.choosePatron(current, pick, os.time())
		if nextProgress == nil then
			result.reason = reason
			return result
		end
		record.data.progress = nextProgress
		if Progress.isMeaningful(nextProgress) then
			record.data.hasSave = true
		end
		DataService.touch(player)
		local ok, saved = pcall(function()
			return DataService.save(player)
		end)
		result.ok = true
		result.reason = ""
		result.patronPick = nextProgress.patronPick
		result.marks = nextProgress.marks
		result.saved = ok and saved == true
		-- Round 125 WLD-01: tell the hub so the shrines and the Signal panel keep
		-- the same Patron pick without reopening the scene.
		Net.PatronPickChanged:FireClient(player, {
			patronPick = nextProgress.patronPick,
			marks = nextProgress.marks,
			saved = result.saved,
		})
		return result
	end
	print("[TrialService] Per-room sets build when a room starts and destroy when it empties")
	print(`[TrialService] {TextData.TrialTwo.Station} opens after Trial One clears`)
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

-- Read-only helpers for tests and the playtest checklist.
function TrialService.getHandles(): TrialTrain.Handles?
	return S.getHandles()
end

function TrialService.getPlatformHandles(): TrialSet.Handles?
	return S.getPlatformHandles()
end

function TrialService.getTrial(player: Player): Trial?
	return trials[player]
end

-- Studio dev hooks stay registered in DevCommands; these keep the public table.
function TrialService._devJumpWave(player: Player, wave: number): (boolean, string)
	return S._devJumpWave(player, wave)
end

function TrialService._devClear(player: Player): (boolean, string)
	return S._devClear(player)
end

function TrialService._devLateJoin(player: Player): (boolean, string)
	return S._devLateJoin(player)
end

function TrialService._devSpan(player: Player): (boolean, string)
	return S._devSpan(player)
end

function TrialService._devSpanAlly(player: Player, n: any): (boolean, string)
	return S._devSpanAlly(player, n)
end

function TrialService._devSeats(player: Player, n: any): (boolean, string)
	return S._devSeats(player, n)
end

function TrialService._devRoom(player: Player): (boolean, string)
	return S._devRoom(player)
end

function TrialService._devRejoin(player: Player): (boolean, string)
	return S._devRejoin(player)
end

function TrialService._devClock(player: Player, n: any): (boolean, string)
	return S._devClock(player, n)
end

function TrialService._devCold(player: Player): (boolean, string)
	return S._devCold(player)
end

function TrialService._devRerunThree(player: Player): (boolean, string)
	return S._devRerunThree(player)
end

function TrialService._devRun(player: Player): (boolean, string)
	return S._devRun(player)
end

function TrialService._devFireFx(player: Player, arg: any): (boolean, string)
	return S._devFireFx(player, arg)
end

function TrialService._devRerunTwo(player: Player): (boolean, string)
	return S._devRerunTwo(player)
end

function TrialService._devSoot(player: Player, _arg: any): (boolean, string)
	return S._devSoot(player, _arg)
end

function TrialService._devHealth(player: Player, n: any): (boolean, string)
	return S._devHealth(player, n)
end

function TrialService._devWarden(player: Player): (boolean, string)
	return S._devWarden(player)
end

return TrialService
