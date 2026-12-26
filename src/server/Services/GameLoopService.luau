--!strict
--[[
	GameLoopService.luau
	Server-wide round skeleton, shared by all players on the server.

	Phases: Idle -> Intermission -> Active -> Results -> Intermission ...
	Clients only read attributes on Workspace:
	  LoopPhase      string   current phase name
	  LoopPhaseEndsAt number  workspace:GetServerTimeNow() when the phase ends
	  LoopRound      number   completed rounds

	A game hooks in through onPhaseChanged and does its own work in Active.
	Nothing here is game-specific.
--]]

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))

export type Phase = "Idle" | "Intermission" | "Active" | "Results"
type PhaseHandler = (phase: Phase, duration: number) -> ()

local GameLoopService = {}

local handlers: { PhaseHandler } = {}
local currentPhase: Phase = "Idle"
local currentRound = 0

local function publish(phase: Phase, duration: number)
	currentPhase = phase
	workspace:SetAttribute("LoopPhase", phase)
	workspace:SetAttribute("LoopRound", currentRound)
	workspace:SetAttribute("LoopPhaseEndsAt", workspace:GetServerTimeNow() + duration)
	for _, handler in handlers do
		task.spawn(handler, phase, duration)
	end
end

function GameLoopService.getPhase(): Phase
	return currentPhase
end

function GameLoopService.getRound(): number
	return currentRound
end

-- Register a callback that runs at every phase change. Returns a disconnect function.
function GameLoopService.onPhaseChanged(handler: PhaseHandler): () -> ()
	table.insert(handlers, handler)
	return function()
		local index = table.find(handlers, handler)
		if index then
			table.remove(handlers, index)
		end
	end
end

local function playerCount(): number
	return #Players:GetPlayers()
end

-- Wait for `duration` seconds, but stop early if the server drops below MinPlayers.
local function waitPhase(duration: number): boolean
	local endsAt = os.clock() + duration
	while os.clock() < endsAt do
		if playerCount() < Config.Loop.MinPlayers then
			return false
		end
		task.wait(math.min(0.5, endsAt - os.clock()))
	end
	return playerCount() >= Config.Loop.MinPlayers
end

function GameLoopService.start()
	task.spawn(function()
		while true do
			if playerCount() < Config.Loop.MinPlayers then
				publish("Idle", 0)
				while playerCount() < Config.Loop.MinPlayers do
					task.wait(1)
				end
			end

			publish("Intermission", Config.Loop.IntermissionSeconds)
			if not waitPhase(Config.Loop.IntermissionSeconds) then
				continue
			end

			publish("Active", Config.Loop.ActiveSeconds)
			if waitPhase(Config.Loop.ActiveSeconds) then
				currentRound += 1
			else
				continue
			end

			publish("Results", Config.Loop.ResultsSeconds)
			waitPhase(Config.Loop.ResultsSeconds)
		end
	end)
end

return GameLoopService
