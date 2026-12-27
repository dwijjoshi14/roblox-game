--!strict
--[[
	CutsceneController.luau
	Connects the server handshake to the client CutsceneService.

	Flow:
	  1. On start, wait a moment so the scaffold HUD exists, then.send CutsceneReady.
	  2. The server answers CutsceneStart only when this player has not seen the
	     opening yet. Then CutsceneService.play() runs it to the end.
	  3. On success, send CutsceneDone. The server saves the seen flag.
--]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))

local CutsceneService = require(script.Parent.Parent:WaitForChild("Cutscene"):WaitForChild("CutsceneService"))

local CutsceneController = {}

function CutsceneController.start()
	Net.CutsceneStart.OnClientEvent:Connect(function()
		if CutsceneService.isPlaying() then
			return
		end
		task.spawn(function()
			local ok = CutsceneService.play()
			if ok then
				Net.CutsceneDone:FireServer()
			end
		end)
	end)

	-- Let the HUD and the default camera settle before asking the server.
	task.wait(1.2)
	Net.CutsceneReady:FireServer()
end

return CutsceneController
