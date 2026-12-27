--!strict
--[[
	CutsceneController.luau
	Connects the server handshake to the client CutsceneService.

	Flow:
	  1. On start, wait a moment so the scaffold HUD exists, then send CutsceneReady.
	  2. The server answers CutsceneStart only when this player has not seen the
	     opening yet. Then CutsceneService.play() runs it to the end.
	  3. On success, send CutsceneDone. The server saves the seen flag.
--]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))

local CutsceneService = require(script.Parent.Parent:WaitForChild("Cutscene"):WaitForChild("CutsceneService"))
local FlowController = require(script.Parent:WaitForChild("FlowController"))

local CutsceneController = {}

function CutsceneController.start()
	Net.CutsceneStart.OnClientEvent:Connect(function()
		warn("[Open] client cutscene start received")
		if CutsceneService.isPlaying() then
			return
		end
		task.spawn(function()
			warn("[Open] client cutscene play begin")
			local ok = CutsceneService.play()
			warn(`[Open] client cutscene play returned: {tostring(ok)}`)
			if ok then
				Net.CutsceneDone:FireServer()
			end
		end)
	end)

	-- The loading screen owns the first load. Wait for it, then ask the server.
	-- First join: the server answers CutsceneStart. Later joins: nothing.
	FlowController.waitForBoot()
	Net.CutsceneReady:FireServer()
end

return CutsceneController
