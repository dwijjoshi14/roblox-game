--!strict
--[[
	CutsceneService.luau
	Server side of the opening cutscene. It decides once per player.

	Rule: the opening plays exactly once per player, ever, and it cannot be skipped.
	- A player whose profile has cutsceneSeen = false gets one CutsceneStart.
	- The profile flag is saved only after the client reports CutsceneDone, which
	  means the cutscene reached its end and released control.
	- A player who leaves during the cutscene keeps cutsceneSeen = false and sees
	  it again on the next join.
	- A player with cutsceneSeen = true never gets CutsceneStart again.

	Handshake (see shared/Net.luau):
	  CutsceneReady  client -> server   "I am listening, what should I do?"
	  CutsceneStart  server -> client   only when the profile says not seen yet
	  CutsceneDone   client -> server   reached the end, save the flag

	Single entry point for the rest of the game: CutsceneService.request(player)
	decides whether this player should watch it now.
--]]

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local CutsceneData = require(Shared:WaitForChild("CutsceneData"))
local Net = require(Shared:WaitForChild("Net"))

local RateLimiter = require(script.Parent.Parent:WaitForChild("RateLimiter"))
local FlowSignals = require(script.Parent.Parent:WaitForChild("FlowSignals"))
local DataService = require(script.Parent:WaitForChild("DataService"))

export type CutsceneState = "Pending" | "Playing" | "Seen"

local CutsceneService = {}

-- Per player state for this server session.
local state: { [Player]: CutsceneState } = {}
-- True once the client says it is listening (CutsceneReady). The profile can
-- load after that, so the server must remember the request and answer later.
local ready: { [Player]: boolean } = {}
-- Round 45: when CutsceneStart was sent, so an instant CutsceneDone from a
-- modified client cannot skip the unskippable opening.
local startedAt: { [Player]: number } = {}
local limitReady = RateLimiter.new(4, 10)
local limitDone = RateLimiter.new(2, 10)

local function setState(player: Player, value: CutsceneState)
	state[player] = value
	player:SetAttribute("CutsceneState", value)
end

-- Hold the real character still while the cutscene plays, so it cannot fall
-- through the world. The client hides it and seats a copy in the set.
local function freezeCharacter(player: Player, frozen: boolean)
	local character = player.Character
	if not character then
		return
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		root.Anchored = frozen
	end
end

-- Decide and trigger. Returns true when CutsceneStart was sent.
-- This is the one function other systems should call.
function CutsceneService.request(player: Player): boolean
	if not Config.Cutscene.Enabled then
		return false
	end
	if player.Parent ~= Players then
		return false
	end
	local current = state[player]
	if current == "Playing" or current == "Seen" then
		return false
	end
	local record = DataService.get(player)
	if not record then
		return false
	end
	if record.data.cutsceneSeen then
		setState(player, "Seen")
		return false
	end
	setState(player, "Playing")
	startedAt[player] = os.clock()
	freezeCharacter(player, true)
	Net.CutsceneStart:FireClient(player)
	warn(`[Open] 5 cutscene start sent: {player.Name}`)
	return true
end

-- The client has seen the cutscene reach its end. Save the flag.
local function onDone(player: Player)
	if state[player] ~= "Playing" then
		return
	end
	-- Round 45: the opening cannot be skipped, so Done is only believable once
	-- most of its length has actually elapsed on the server clock. The slack
	-- covers set build time and clock differences; a legit client always
	-- reports later than this, never earlier.
	local started = startedAt[player]
	if started ~= nil and os.clock() - started < CutsceneData.Total - 10 then
		return
	end
	startedAt[player] = nil
	warn(`[Open] 6 cutscene done: {player.Name}`)
	local record = DataService.get(player)
	if not record then
		return
	end
	setState(player, "Seen")
	freezeCharacter(player, false)
	if not record.data.cutsceneSeen then
		record.data.cutsceneSeen = true
		DataService.touch(player)
		DataService.save(player)
	end
	-- FlowService writes the Trial One start checkpoint and hands the trial over.
	FlowSignals.CutsceneCompleted:Fire(player)
end

local function onReady(player: Player)
	if not limitReady.allow(player) then
		return
	end
	ready[player] = true
	warn(`[Open] 3 cutscene ready: {player.Name}, profile loaded: {DataService.get(player) ~= nil}`)
	-- If the profile is still loading, request() returns false here and prepare()
	-- calls it again as soon as the profile arrives.
	CutsceneService.request(player)
end

function CutsceneService.init()
	Net.CutsceneReady.OnServerEvent:Connect(onReady)
	Net.CutsceneDone.OnServerEvent:Connect(function(player: Player)
		if not limitDone.allow(player) then
			return
		end
		onDone(player)
	end)
end

function CutsceneService.start()
	local function prepare(player: Player)
		-- Wait for the profile, then tell the client its starting state.
		local record = DataService.waitFor(player)
		if not record or player.Parent ~= Players then
			return
		end
		if record.data.cutsceneSeen then
			setState(player, "Seen")
		else
			setState(player, "Pending")
		end
		warn(`[Open] 4 profile ready: {player.Name}, cutscene seen: {record.data.cutsceneSeen}`)
		-- The client may have said CutsceneReady before the profile loaded.
		if ready[player] then
			CutsceneService.request(player)
		end
	end

	Players.PlayerAdded:Connect(function(player: Player)
		task.spawn(prepare, player)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(prepare, player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		freezeCharacter(player, false)
		state[player] = nil
		ready[player] = nil
		startedAt[player] = nil
	end)
end

-- Exposed for tests and for the PC playtest checklist.
function CutsceneService.getState(player: Player): CutsceneState?
	return state[player]
end

-- Dev only: forget the flag for one player in this session, so the cutscene can be
-- watched again without editing the DataStore. Not called by game code.
function CutsceneService._replayForTesting(player: Player): boolean
	local record = DataService.get(player)
	if not record then
		return false
	end
	record.data.cutsceneSeen = false
	state[player] = "Pending"
	return true
end

return CutsceneService
