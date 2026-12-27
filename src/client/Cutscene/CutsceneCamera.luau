--!strict
--[[
	CutsceneCamera.luau
	Scriptable cinematic camera. Each shot is a bezier path for position,
	a bezier path for the look target and a field of view curve, all eased.
	No default Roblox camera feel: while the rig is active the camera is
	Scriptable and set every frame from the shot data.

	Tiny procedural shake is deterministic (sum of sines), so it never pops
	and never needs random numbers.
--]]

local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local CutsceneData = require(Shared:WaitForChild("CutsceneData"))
local TUNING = CutsceneData.Tuning

local SITE = Vector3.new(CutsceneData.Site.x, CutsceneData.Site.y, CutsceneData.Site.z)

-- Shots whose look target follows the real phone or avatar position.
-- Shots that frame the seated avatar: they follow its head height so tall and short
-- bodies keep the same framing.
local AVATAR_SHOTS: { [string]: boolean } = {
	WindowIn = true,
	Hero = true,
	StopPA = true,
}

local FOCUS_SHOTS: { [string]: boolean } = {
	WindowIn = true,
	Hero = true,
	Tunnel = true,
	StopPA = true,
	WindowOpens = true,
	Release = true,
}

local Rig = {}
Rig.__index = Rig

function Rig.new()
	local self: any = setmetatable({
		camera = nil :: any,
		savedType = Enum.CameraType.Custom,
		savedFov = 70,
		savedCframe = CFrame.new(),
		focusOffset = Vector3.new(0, 0, 0),
		avatarOffsetY = 0,
		active = false,
		lastPosition = Vector3.new(),
		lastLook = Vector3.new(),
	}, Rig)
	return self
end

function Rig:capture()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	self.camera = camera
	self.savedType = camera.CameraType
	self.savedFov = camera.FieldOfView
	self.savedCframe = camera.CFrame
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CameraSubject = nil
	self.active = true
end

function Rig:restore()
	local camera = self.camera
	if camera then
		camera.CameraType = self.savedType
		camera.FieldOfView = self.savedFov
		camera.CFrame = self.savedCframe
	end
	self.active = false
end

local function toVector(point: { number }): Vector3
	return Vector3.new(point[1] or 0, point[2] or 0, point[3] or 0)
end

-- Set the camera for one shot at local time t. Returns the world position and look.
function Rig:apply(shot: CutsceneData.Shot, t: number, clock: number): (Vector3, Vector3)
	local camera = self.camera
	local length = shot.length
	local progress = math.clamp(t / length, 0, 1)
	local eased = CutsceneData.ease(shot.ease, progress)

	local pos = toVector(CutsceneData.bezier(shot.pos, eased)) + SITE
	local look = toVector(CutsceneData.bezier(shot.look, eased)) + SITE
	if FOCUS_SHOTS[shot.id] then
		look += self.focusOffset
	end
	if AVATAR_SHOTS[shot.id] and self.avatarOffsetY ~= 0 then
		local lift = Vector3.new(0, self.avatarOffsetY, 0)
		pos += lift
		look += lift
	end

	-- Deterministic handheld drift, scaled per shot. Zero on static shots.
	local amp = shot.shake
	if amp > 0 then
		local sx = math.sin(clock * 31.0) * 0.55 + math.sin(clock * 17.3) * 0.45
		local sy = math.sin(clock * 27.7 + 1.3) * 0.55 + math.sin(clock * 13.1) * 0.45
		local sz = math.sin(clock * 23.1 + 2.1) * 0.55 + math.sin(clock * 19.9) * 0.45
		pos += Vector3.new(sx, sy, sz) * amp
		look += Vector3.new(sy, sx, sy) * amp * 0.4
	end

	local fov = CutsceneData.sampleFov(shot.fov, eased)
	-- Snap zoom on the gold window: a fast 6 degree push as it opens, then a
	-- slow settle back. Only this shot has it.
	if shot.id == "WindowOpens" then
		local since = t - 0.55
		if since > 0 then
			local push = math.clamp(since / 0.12, 0, 1)
			local settle = math.exp(-math.max(0, since - 0.12) * 2.6)
			fov -= 6 * push * settle
		end
	end
	if camera then
		camera.CameraType = Enum.CameraType.Scriptable
		camera.FieldOfView = fov
		camera.CFrame = CFrame.lookAt(pos, look)
	end
	self.lastPosition = pos
	self.lastLook = look
	return pos, look
end

function Rig:position(): Vector3
	return self.lastPosition
end

function Rig:look(): Vector3
	return self.lastLook
end

return {
	new = Rig.new,
	Tuning = TUNING,
}
