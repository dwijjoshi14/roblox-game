--!strict
--[[
	CutsceneCamera.luau
	Scriptable cinematic camera. Each shot is a bezier path for position,
	a bezier path for the look target and a field of view curve, all eased.
	No default Roblox camera feel: while the rig is active the camera is
	Scriptable and set every frame from the shot data.

	Every shot holds still for its last `hold` seconds before the cut, so each
	cut lands on a settled frame. Tiny procedural shake is deterministic (sum
	of sines), so it never pops and never needs random numbers.

	Reduce Motion: zero shake, zero handheld float and no snap zoom push. The
	paths and timings stay the same, so the story reads the same.
--]]

local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local CutsceneData = require(Shared:WaitForChild("CutsceneData"))
local TUNING = CutsceneData.Tuning

local SITE = Vector3.new(CutsceneData.Site.x, CutsceneData.Site.y, CutsceneData.Site.z)

-- Shots that frame the seated avatar (shoulder or silhouette): they follow its
-- head height so tall and short bodies keep the same framing.
local AVATAR_SHOTS: { [string]: boolean } = {
	WindowIn = true,
	Hero = true,
	StopPA = true,
	Release = true,
}

local FOCUS_SHOTS: { [string]: boolean } = {
	WindowIn = true,
	Hero = true,
	Tunnel = true,
	StopPA = true,
	WindowOpens = true,
	Release = true,
}

-- Street and harbour shots get a slow handheld float on top of the shot shake:
-- a low breathing lift plus a tiny roll, so the frame never sits dead still.
-- Reduce Motion turns this off.
local HANDHELD: { [string]: boolean } = {
	City = true,
	Arrival = true,
	HarbourDark = true,
	StreetsOut = true,
	Giant = true,
	WatcherRows = true,
}

-- Lens table: one focal length (mm, 35 mm full frame) per shot. Small numbers
-- are wide and show space, large numbers isolate the subject.
local LENS: { [string]: number } = {
	Title = 55,
	City = 26,
	Arrival = 35,
	Dive = 24,
	WindowIn = 22,
	Hero = 50,
	Tunnel = 30,
	HarbourDark = 35,
	StreetsOut = 32,
	Giant = 40,
	WatcherRows = 28,
	StopPA = 38,
	WindowOpens = 40,
	Toll = 40,
	Release = 40,
}

-- Cue offset of the gold window opening in WindowOpens: the one snap push.
local WINDOW_OPEN_AT = 1.3
local SNAP_DEGREES = 7

-- Beat kicks: the camera answers the biggest story beats with a short eased
-- push (field of view), a shove along the view axis and a fast roll shiver
-- that dies away. Keyed by cue id from CutsceneData, so picture, sound and
-- light hit on the same frame. Reduce Motion skips every kick.
type Kick = { fov: number, pos: number, roll: number, arrive: number, decay: number }
local BEAT_KICKS: { [string]: Kick } = {
	TrainArrive = { fov = -5.5, pos = 0.5, roll = 1.0, arrive = 0.18, decay = 2.2 },
	BrakeHiss = { fov = 2.0, pos = 0.12, roll = 0.3, arrive = 0.2, decay = 3.0 },
	DiveStart = { fov = -6.0, pos = 0.3, roll = 0.5, arrive = 0.35, decay = 1.6 },
	DiveGlassNear = { fov = -3.5, pos = 0.5, roll = 0.9, arrive = 0.1, decay = 3.2 },
	WindowOpen = { fov = -7.0, pos = 0.35, roll = 0.7, arrive = 0.12, decay = 2.4 },
	PanelTear = { fov = -2.5, pos = 0.25, roll = 0.4, arrive = 0.12, decay = 3.4 },
	Blackout = { fov = -2.5, pos = 0.3, roll = 0.6, arrive = 0.25, decay = 1.5 },
	TollAppear = { fov = -3.0, pos = 0.3, roll = 0.5, arrive = 0.4, decay = 2.0 },
	TollTip = { fov = -4.5, pos = 0.35, roll = 0.8, arrive = 0.15, decay = 2.6 },
	GiantWake = { fov = -2.0, pos = 0.2, roll = 0.3, arrive = 0.5, decay = 1.8 },
	GiantEyes = { fov = -2.5, pos = 0.25, roll = 0.4, arrive = 0.2, decay = 3.0 },
	GiantRise = { fov = -4.0, pos = 0.4, roll = 0.6, arrive = 0.5, decay = 1.4 },
	StreetFires = { fov = -3.5, pos = 0.3, roll = 0.6, arrive = 0.4, decay = 1.8 },
	RowWave1 = { fov = -1.5, pos = 0.15, roll = 0.25, arrive = 0.3, decay = 3.0 },
	PALine = { fov = -1.5, pos = 0.12, roll = 0.25, arrive = 0.3, decay = 3.0 },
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
		reduceMotion = false,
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
	-- The move fills the shot up to the held beat, then pins at 1.
	local eased = CutsceneData.moveProgress(shot, t)
	local still = self.reduceMotion == true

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

	-- Deterministic handheld drift, scaled per shot. Zero on static shots and
	-- zero under Reduce Motion.
	local amp = if still then 0 else shot.shake
	if amp > 0 then
		local sx = math.sin(clock * 31.0) * 0.55 + math.sin(clock * 17.3) * 0.45
		local sy = math.sin(clock * 27.7 + 1.3) * 0.55 + math.sin(clock * 13.1) * 0.45
		local sz = math.sin(clock * 23.1 + 2.1) * 0.55 + math.sin(clock * 19.9) * 0.45
		pos += Vector3.new(sx, sy, sz) * amp
		look += Vector3.new(sy, sx, sy) * amp * 0.4
	end
	local roll = 0
	if HANDHELD[shot.id] and not still then
		local breathe = math.sin(clock * 0.85) * 0.6 + math.sin(clock * 1.9 + 0.7) * 0.4
		local sway = math.sin(clock * 0.62 + 1.1) * 0.6 + math.sin(clock * 1.45) * 0.4
		pos += Vector3.new(sway * 0.06, breathe * 0.07, 0)
		look += Vector3.new(breathe * 0.05, sway * 0.05, 0)
		roll = math.rad(math.sin(clock * 0.55 + 0.4) * 0.22)
	end

	local fov = CutsceneData.sampleFov(shot.fov, eased)
	-- Snap push on the gold window as it opens, then a slow settle back. Only
	-- this shot has it, and Reduce Motion turns it off (the push is rapid).
	if shot.id == "WindowOpens" and not still then
		local since = t - WINDOW_OPEN_AT
		if since > 0 then
			local push = math.clamp(since / 0.12, 0, 1)
			local settle = math.exp(-math.max(0, since - 0.12) * 2.6)
			fov -= SNAP_DEGREES * push * settle
		end
	end
	-- Beat kicks: sum every kick whose cue has fired, then add the push, the
	-- shove along the view axis and the roll shiver.
	if not still then
		local kickFov, kickPos, kickRoll = 0, 0, 0
		for _, cue in shot.cues do
			local kick = BEAT_KICKS[cue.id]
			if kick and t >= cue.offset then
				local since = t - cue.offset
				local rise = math.clamp(since / kick.arrive, 0, 1)
				local env = rise * rise * math.exp(-math.max(0, since - kick.arrive) * kick.decay)
				kickFov += kick.fov * env
				kickPos += kick.pos * env
				kickRoll += kick.roll * env * math.sin(since * 34.0)
			end
		end
		if kickFov ~= 0 or kickPos ~= 0 then
			fov += kickFov
			local forward = look - pos
			if forward.Magnitude > 0.001 then
				pos += forward.Unit * kickPos
			end
			roll += math.rad(kickRoll)
		end
	end
	if camera then
		camera.CameraType = Enum.CameraType.Scriptable
		camera.FieldOfView = fov
		camera.CFrame = CFrame.lookAt(pos, look) * CFrame.Angles(0, 0, roll)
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
	Lens = LENS,
	Tuning = TUNING,
}
