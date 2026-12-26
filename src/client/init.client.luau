--!strict
--[[
	Client entry point.
	Every ModuleScript in ./Controllers is loaded and started.
	Keep controllers small and single-purpose: one system per controller.
--]]

local controllersFolder = script:WaitForChild("Controllers")

for _, module in controllersFolder:GetChildren() do
	if module:IsA("ModuleScript") then
		local controller = require(module) :: any
		if typeof(controller) == "table" and typeof(controller.start) == "function" then
			task.spawn(function()
				debug.setmemorycategory(module.Name)
				controller.start()
				debug.resetmemorycategory()
			end)
		end
	end
end
