--!strict
--[[
	RemoteService.luau
	Owns every remote handler. Each handler follows the same order:
	rate limit -> check argument types -> check game rules -> act -> reply.

	To add a remote: add its name to Config.Remotes, add it to shared/Net.luau,
	then add a handler here.
--]]

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Net = require(Shared:WaitForChild("Net"))
local SettingsSchema = require(Shared:WaitForChild("Settings"))

local RateLimiter = require(script.Parent.Parent:WaitForChild("RateLimiter"))
local Validate = require(script.Parent.Parent:WaitForChild("Validate"))
local DataService = require(script.Parent:WaitForChild("DataService"))

local RemoteService = {}

local limitRequestProfile = RateLimiter.new(4, 5)
local limitSetSetting = RateLimiter.new(10, 2)
local limitPing = RateLimiter.new(5, 2)

local function snapshotFor(player: Player): Net.ProfileSnapshot?
	local record = DataService.get(player)
	if not record then
		return nil
	end
	return {
		settings = table.clone(record.data.settings),
		joinCount = record.data.joinCount,
		firstJoined = record.data.firstJoined,
		fallback = record.fallback,
	}
end

function RemoteService.init()
	Net.RequestProfile.OnServerInvoke = function(player: Player): Net.ProfileSnapshot?
		if not limitRequestProfile.allow(player) then
			return nil
		end
		local record = DataService.waitFor(player)
		if not record then
			return nil
		end
		return snapshotFor(player)
	end

	Net.SetSetting.OnServerInvoke = function(player: Player, key: unknown, value: unknown): (boolean, number | boolean?)
		if not limitSetSetting.allow(player) then
			return false, nil
		end
		local ok, clean = SettingsSchema.sanitizeOne(key, value)
		if not ok or clean == nil then
			return false, nil
		end
		local record = DataService.get(player)
		if not record then
			return false, nil
		end
		record.data.settings[key :: string] = clean
		DataService.touch(player)
		Net.SettingChanged:FireClient(player, key :: string, clean)
		return true, clean
	end

	Net.Ping.OnServerEvent:Connect(function(player: Player, sentAt: unknown)
		if not limitPing.allow(player) then
			return
		end
		local stamp = Validate.number(sentAt, 0, 1e15)
		if stamp == nil then
			return
		end
		Net.Pong:FireClient(player, stamp, workspace:GetServerTimeNow())
	end)
end

function RemoteService.start()
	local function greet(player: Player)
		-- Wait for data so the hello carries the real load state.
		local record = DataService.waitFor(player)
		if not record then
			return
		end
		Net.ServerHello:FireClient(player, Config.Version, record.fallback)
	end

	Players.PlayerAdded:Connect(function(player)
		task.spawn(greet, player)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(greet, player)
	end
end

return RemoteService
