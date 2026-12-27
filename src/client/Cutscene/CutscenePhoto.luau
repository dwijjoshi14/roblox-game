--!strict
--[[
	CutscenePhoto.luau (client)
	Dev-only photo pose for shot audits and before/after proof frames.

	Reads a string attribute "CutscenePhoto" on ReplicatedStorage, for example
	"Dive:1.6" (shot id and local seconds). For each new value it rebuilds the
	cutscene set, simulates the cutscene from 0 to that time (same shots, cues and
	update calls as the real play), holds the camera there and writes the pose
	back into "CutscenePhotoDone". "_END" stops the mode. Normal play is not
	changed: without the attribute CutsceneService runs the normal path.
--]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CutsceneData = require(Shared:WaitForChild("CutsceneData"))

local CutscenePhoto = {}

local STEP = 1 / 30

type Cue = { offset: number, id: string }

local function sortedCues(shot: any): { Cue }
	local cues: { Cue } = table.clone(shot.cues)
	table.sort(cues, function(a: Cue, b: Cue)
		return a.offset < b.offset
	end)
	return cues
end

function CutscenePhoto.run(player: Player, rig: any, firstScene: any)
	local scene = firstScene
	local last = ""

	local function simulate(target: number)
		pcall(function()
			scene:destroy()
		end)
		scene = (require(script.Parent:WaitForChild("CutsceneScene"))).new(player)
		scene:build()
		scene:seatAvatar()
		scene:closeStage()
		rig.focusOffset = scene:focusOffset()
		rig.avatarOffsetY = scene:avatarOffset()

		local shots = CutsceneData.Shots
		local shotIndex = 1
		local shot = shots[1]
		scene:onShot(shot.id)
		local cues = sortedCues(shot)
		local cueIndex = 1
		local t = 0
		while t < target do
			local nextShot = shots[shotIndex]
			if nextShot and t >= nextShot.start + nextShot.length and shotIndex < #shots then
				shotIndex += 1
				shot = shots[shotIndex]
				scene:onShot(shot.id)
				cues = sortedCues(shot)
				cueIndex = 1
			end
			local nextT = math.min(target, t + STEP)
			while cueIndex <= #cues and cues[cueIndex].offset <= nextT - shot.start do
				scene:onCue(cues[cueIndex].id)
				cueIndex += 1
			end
			t = nextT
			local pos, look = rig:apply(shot, t - shot.start, t)
			local forward = look - pos
			if forward.Magnitude > 0.001 then
				forward = forward.Unit
			end
			scene:update(STEP, t, pos, forward)
		end
		-- A few settled frames at the target time.
		for _ = 1, 6 do
			local activeShot, localT = CutsceneData.shotAt(math.min(target, CutsceneData.Total - 0.001))
			if activeShot then
				local pos, look = rig:apply(activeShot, localT, target)
				local forward = look - pos
				if forward.Magnitude > 0.001 then
					forward = forward.Unit
				end
				scene:update(STEP, target, pos, forward)
			end
			RunService.RenderStepped:Wait()
		end
	end

	while true do
		local cmd = ReplicatedStorage:GetAttribute("CutscenePhoto")
		if cmd == "_END" then
			break
		end
		if typeof(cmd) == "string" and cmd ~= last then
			last = cmd
			local id, tText = string.match(cmd, "^([%w]+):([%d%.]+)$")
			if id then
				local target: number? = nil
				for _, shot in CutsceneData.Shots do
					if shot.id == id then
						target = shot.start + (tonumber(tText) or 0)
					end
				end
				if target then
					local result = table.pack(pcall(simulate, target))
					if not result[1] then
						warn(`[CutscenePhoto] pose failed: {result[2]}`)
					end
				end
			end
			ReplicatedStorage:SetAttribute("CutscenePhotoDone", last)
		end
		RunService.RenderStepped:Wait()
	end
	pcall(function()
		scene:destroy()
	end)
	ReplicatedStorage:SetAttribute("CutscenePhoto", false)
end

return CutscenePhoto
