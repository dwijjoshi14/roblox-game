--!strict
--[[
	TrialClient.luau
	Starts Trial One on the client. The controller lives in ./Trial; this entry makes
	the client loader pick it up like every other controller.
--]]

local TrialController = require(script.Parent.Parent:WaitForChild("Trial"):WaitForChild("TrialController"))

local TrialClient = {}

function TrialClient.start()
	TrialController.start()
end

return TrialClient
