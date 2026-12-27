--!strict
--[[
	FlowSignals.luau
	One internal server event, so two services can talk without requiring each other.
	CutsceneService fires CutsceneCompleted when the client reports the cutscene reached
	its end. FlowService listens and writes the checkpoint that starts Trial One.
--]]

local FlowSignals = {
	CutsceneCompleted = Instance.new("BindableEvent"),
}

return FlowSignals
