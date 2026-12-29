--!strict
--[[
	Server entry point.
	Every ModuleScript in ./Services is loaded, then initialised, then started.
	- init():  synchronous setup, may call other services, must not yield.
	- start(): may yield or spawn threads; runs after every service is initialised.
--]]

type Service = {
	init: ((self: Service) -> ())?,
	start: ((self: Service) -> ())?,
}

-- Round 9: Realistic lighting is a place property, but Roblox drops it in Play
-- unless the server sets it. Under Soft the menu station went nearly black, so
-- the server pins Realistic here before any client grades the scene.
pcall(function()
	local lighting = game:GetService("Lighting") :: any
	lighting.LightingStyle = Enum.LightingStyle.Realistic
	lighting.PrioritizeLightingQuality = true
end)

local servicesFolder = script:WaitForChild("Services")
local services: { [string]: Service } = {}

for _, module in servicesFolder:GetChildren() do
	if module:IsA("ModuleScript") then
		services[module.Name] = require(module) :: Service
	end
end

for name, service in services do
	local initFn = service.init
	if initFn then
		debug.setmemorycategory(name)
		initFn(service)
		debug.resetmemorycategory()
	end
end

for name, service in services do
	local startFn = service.start
	if startFn then
		task.spawn(function()
			debug.setmemorycategory(name)
			startFn(service)
			debug.resetmemorycategory()
		end)
	end
end

print(`[Server] started with {#servicesFolder:GetChildren()} services`)
