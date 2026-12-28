--!strict
--[[
	DevHook.luau (server)
	Reads the one dev flag for the server services.

	The flag is: RunService:IsStudio() AND the attribute `MeridianDevHook` on the
	Server script is exactly true. The attribute is never stored in the published
	place: Studio Play sets it at run time from the command bar. A live server
	always reads false because IsStudio() is false, so the hook does nothing there.
--]]

local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local DevShared = require(Shared:WaitForChild("DevHook"))

local DevHook = {}

local function host(): Instance
	return script.Parent :: Instance
end

function DevHook.env(): DevShared.Env
	local studio = RunService:IsStudio()
	return {
		isStudio = studio,
		flag = host():GetAttribute(DevShared.FLAG_ATTRIBUTE),
		studioStore = studio and Config.StudioStoreSuffix ~= "",
	}
end

function DevHook.enabled(): boolean
	return DevShared.enabled(DevHook.env())
end

-- Flip the flag. Only Studio can do this; a live server ignores it.
function DevHook.setFlag(on: boolean): boolean
	if not RunService:IsStudio() then
		return false
	end
	host():SetAttribute(DevShared.FLAG_ATTRIBUTE, on == true)
	return true
end

-- Services register their dev commands here. Every command is refused while the
-- flag is off, so a live server has no dev path at all.
local handlers: { [string]: (Player, any) -> (boolean, string) } = {}

function DevHook.register(name: string, fn: (Player, any) -> (boolean, string))
	handlers[name] = fn
end

function DevHook.call(name: string, player: Player, arg: any): (boolean, string)
	if not DevHook.enabled() then
		return false, "dev hook is off"
	end
	local fn = handlers[name]
	if fn == nil then
		return false, `unknown dev command {name}`
	end
	local ok, first, second = pcall(fn, player, arg)
	if not ok then
		return false, tostring(first)
	end
	return first == true, tostring(second or "")
end

-- Studio handle for the command bar and Studio Play: a BindableFunction named
-- MeridianDev in ServerScriptService. It is built only in Studio; a live server
-- never creates it, and every call still checks the flag.
if RunService:IsStudio() then
	local bridge = Instance.new("BindableFunction")
	bridge.Name = "MeridianDev"
	bridge.OnInvoke = function(command: any, player: any, arg: any): (boolean, string)
		local name = tostring(command)
		if name == "flag" then
			local ok = DevHook.setFlag(arg == true)
			return ok, `flag {tostring(arg == true)}`
		end
		if name == "enabled" then
			return true, tostring(DevHook.enabled())
		end
		if typeof(player) ~= "Instance" or not player:IsA("Player") then
			return false, "no player"
		end
		return DevHook.call(name, player, arg)
	end
	bridge.Parent = game:GetService("ServerScriptService")
end

return DevHook
