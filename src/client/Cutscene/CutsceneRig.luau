--!strict
--[[
	CutsceneRig.luau
	v8 light and air for the opening cutscene.

	One named light rig per shot: a key light. The rim and fill SpotLights were
	cut in v10 to stay inside the 12-light ceiling; the rim and fill entries in
	RIGS stay as data for a future pass. One SpotLight is re-aimed and re-coloured
	from the active shot's entry.

	Also builds the air: drifting dust motes in the carriage, platform steam,
	three light shafts where a ceiling panel is on screen, and one small lens
	flare that only shows when its light source is inside the frame.

	And the rack focus table: where a subject enters, the focus distance
	slides from the background to the subject.
--]]

local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local CutsceneData = require(Shared:WaitForChild("CutsceneData"))
local MaterialLibrary = require(Shared:WaitForChild("MaterialLibrary"))

local SITE = Vector3.new(CutsceneData.Site.x, CutsceneData.Site.y, CutsceneData.Site.z)

local CutsceneRig = {}

type LightSpec = {
	pos: { number },
	aim: { number },
	color: { number },
	brightness: number,
	range: number,
	angle: number,
	shadows: boolean?,
}

type ShotRig = { key: LightSpec, rim: LightSpec?, fill: LightSpec?, flare: { number }? }

-- Cutscene-space coordinates (SITE is added at run time).
local function L(
	pos: { number },
	aim: { number },
	color: { number },
	brightness: number,
	range: number,
	angle: number,
	shadows: boolean?
): LightSpec
	return {
		pos = pos,
		aim = aim,
		color = color,
		brightness = brightness,
		range = range,
		angle = angle,
		shadows = shadows,
	}
end

-- Named rig per shot. Tune the numbers here.
local WARM = { 255, 212, 158 }
local AMBER = { 255, 200, 140 }
local COOL = { 130, 184, 255 }
local FILL = { 140, 160, 205 }
local MOON = { 165, 200, 255 }

local RIGS: { [string]: ShotRig } = {
	Title = {
		key = L({ 8.0, 50.6, 0.5 }, { 4.0, 46.0, 4.2 }, AMBER, 2.2, 16, 80),
		rim = L({ 2.0, 47.2, -0.5 }, { 4.5, 46.0, 4.0 }, COOL, 2.6, 14, 70),
		fill = L({ 11.0, 46.0, -0.5 }, { 4.5, 46.0, 4.0 }, FILL, 0.7, 14, 110),
	},
	-- v10: the old key was a moon 194 studs from the city, outside its own range,
	-- so it lit nothing. The key is now the quay light (was the rim); the City
	-- shot lost its old fill SpotLight with the other fill lights.
	City = {
		key = L({ 40, 14, 30 }, { 40, 50, -40 }, AMBER, 1.6, 60, 110),
		rim = L({ 130, 110, 150 }, { 40, 30, 0 }, MOON, 2.0, 60, 100),
		fill = L({ 10, 60, 110 }, { 40, 20, 0 }, { 90, 120, 180 }, 0.7, 60, 120),
	},
	Arrival = {
		key = L({ 70, 47.4, -9.6 }, { 84, 44.4, -9.0 }, { 255, 206, 150 }, 2.4, 30, 90, true),
		rim = L({ 110, 50, -2 }, { 86, 45, -8 }, COOL, 2.2, 40, 70),
		fill = L({ 60, 47, -16 }, { 86, 44, -9 }, { 120, 140, 180 }, 0.8, 36, 110),
		flare = { 70, 47.4, -9.6 },
	},
	Dive = {
		key = L({ 60, 62, -4 }, { 40, 48, 0 }, MOON, 1.8, 60, 80),
		rim = L({ 80, 48, -14 }, { 40, 47, 0 }, AMBER, 1.6, 50, 80),
		fill = L({ 20, 56, 14 }, { 40, 47, 0 }, { 100, 130, 190 }, 0.7, 60, 110),
	},
	WindowIn = {
		key = L({ 9.0, 50.4, 1.2 }, { 5.5, 45.6, 3.6 }, WARM, 2.6, 16, 80),
		rim = L({ 1.8, 47.4, -1.0 }, { 5.2, 45.6, 3.4 }, COOL, 2.6, 14, 70),
		fill = L({ 11.5, 45.8, 1.5 }, { 5.5, 45.4, 3.6 }, FILL, 0.8, 14, 110),
	},
	Hero = {
		key = L({ 7.8, 50.8, 1.6 }, { 5.5, 45.6, 3.6 }, WARM, 3.0, 16, 74),
		rim = L({ 1.6, 47.6, -1.2 }, { 5.2, 45.8, 3.4 }, COOL, 2.8, 14, 68),
		fill = L({ 10.4, 45.6, 1.2 }, { 5.8, 45.2, 3.6 }, FILL, 0.85, 12, 110),
		flare = { 7.2, 50.9, 2.2 },
	},
	Tunnel = {
		key = L({ 12.0, 50.2, 1.6 }, { 5.5, 45.6, 3.6 }, { 240, 236, 220 }, 2.4, 18, 76),
		rim = L({ 1.4, 48.0, -1.4 }, { 5.4, 45.8, 3.4 }, COOL, 2.6, 14, 68),
		fill = L({ 15.0, 46.4, 0.8 }, { 5.5, 45.2, 3.6 }, { 140, 160, 200 }, 0.8, 16, 110),
		flare = { 12.0, 50.2, 1.6 },
	},
	HarbourDark = {
		key = L({ 7.0, 50.4, 0.5 }, { 6.0, 46.0, 2.2 }, WARM, 2.2, 16, 80),
		rim = L({ 10, 54, -16 }, { 5.4, 46.0, -2.0 }, COOL, 2.2, 60, 70),
		fill = L({ 11, 45.8, 1.5 }, { 6, 45.6, 2.0 }, FILL, 0.7, 14, 110),
	},
	StreetsOut = {
		key = L({ 60, 7.4, -13.4 }, { 60, 0.5, -17 }, { 255, 196, 128 }, 3.0, 26, 80, true),
		rim = L({ 100, 3, -20 }, { 60, 3, -17 }, { 255, 120, 70 }, 2.0, 40, 90),
		fill = L({ 58, 14, -10 }, { 58, 0, -17 }, { 90, 120, 170 }, 0.7, 40, 110),
		flare = { 60, 7.3, -13.4 },
	},
	-- v10: the old key sat 100 studs from its aim point, outside its own range.
	-- The key is now the harbour light (was the rim).
	Giant = {
		key = L({ 56, 16, 128 }, { 86, 8, 0 }, { 120, 200, 235 }, 2.2, 60, 80),
		rim = L({ 80, 40, 90 }, { 70, 26, 0 }, MOON, 2.0, 60, 80),
		fill = L({ 95, 20, -15 }, { 70, 10, 20 }, { 80, 100, 150 }, 0.7, 50, 110),
		flare = { 56, 22, 150 },
	},
	StillWater = {
		key = L({ 20, 18, 70 }, { 20, 3, 46 }, MOON, 2.4, 60, 76),
		rim = L({ 40, 6, 50 }, { 20, 4, 46 }, { 110, 170, 230 }, 1.8, 40, 80),
		fill = L({ 32, 8, 18 }, { 20, 2, 44 }, { 80, 110, 160 }, 0.7, 40, 110),
		flare = { 20, 15, 52 },
	},
	WatcherRows = {
		key = L({ 80, 60, 60 }, { 80, 10, 0 }, MOON, 1.8, 60, 80),
		rim = L({ 60, 90, 165 }, { 80, 30, 0 }, { 255, 220, 150 }, 1.6, 60, 80),
		fill = L({ 105, 20, -10 }, { 75, 10, 20 }, { 80, 100, 150 }, 0.7, 50, 110),
	},
	StopPA = {
		key = L({ 8.4, 50.6, 1.0 }, { 4.6, 45.6, 2.0 }, WARM, 2.6, 18, 80),
		rim = L({ -2.0, 47.4, 1.4 }, { 4.6, 45.8, 2.2 }, COOL, 2.4, 16, 70),
		fill = L({ 13.0, 45.8, 1.0 }, { 4.6, 45.4, 2.2 }, FILL, 0.8, 16, 110),
	},
	Panel = {
		key = L({ 8.0, 50.5, 1.2 }, { 5.5, 45.6, 2.8 }, WARM, 2.0, 16, 80),
		rim = L({ 2.0, 48.0, -0.8 }, { 5.4, 45.8, 3.0 }, COOL, 2.0, 14, 70),
		fill = L({ 12.0, 45.8, 1.0 }, { 5.5, 45.4, 3.0 }, FILL, 0.7, 14, 110),
	},
	WindowOpens = {
		key = L({ 8.0, 50.6, 1.4 }, { 4.2, 46.0, 2.4 }, WARM, 2.6, 18, 78),
		rim = L({ 1.0, 48.2, -1.2 }, { 4.2, 46.2, 2.6 }, COOL, 2.4, 14, 70),
		fill = L({ 12.6, 45.8, 1.0 }, { 4.2, 45.6, 2.6 }, FILL, 0.8, 14, 110),
		flare = { 5.6, 47.6, 2.6 },
	},
	Toll = {
		key = L({ 9.0, 50.4, 1.2 }, { 4.2, 51.3, 4.6 }, WARM, 1.9, 15, 76),
		rim = L({ 1.2, 51.8, 2.4 }, { 4.2, 51.4, 4.6 }, COOL, 2.6, 12, 70),
		fill = L({ 10.6, 48.2, 0.4 }, { 4.8, 50.0, 3.6 }, FILL, 0.9, 14, 110),
		flare = { 7.4, 52.0, 1.2 },
	},
	Release = {
		key = L({ 7.6, 50.8, 1.4 }, { 5.0, 47.0, 3.8 }, WARM, 2.6, 16, 78),
		rim = L({ 1.4, 47.6, -1.0 }, { 5.3, 45.8, 3.4 }, COOL, 2.6, 14, 70),
		fill = L({ 11.0, 45.8, 1.0 }, { 5.5, 45.4, 3.6 }, FILL, 0.8, 14, 110),
	},
}

-- Shots that drift dust motes in the carriage and how dense.
local DUST: { [string]: number } = {
	Title = 10,
	WindowIn = 12,
	Hero = 16,
	Tunnel = 14,
	HarbourDark = 10,
	StopPA = 12,
	Panel = 16,
	WindowOpens = 18,
	Toll = 20,
	Release = 14,
}

-- Light shafts: from a ceiling panel down to the aisle, opacity per shot.
local SHAFTS: { [string]: { from: { number }, to: { number }, alpha: number } } = {
	Hero = { from = { 7.6, 50.9, 1.8 }, to = { 5.6, 43.6, 3.9 }, alpha = 0.88 },
	WindowOpens = { from = { 7.2, 50.6, 1.6 }, to = { 4.6, 44.0, 3.0 }, alpha = 0.9 },
	Toll = { from = { 7.0, 51.9, 1.6 }, to = { 4.6, 46.4, 4.2 }, alpha = 0.86 },
	Tunnel = { from = { 12.0, 50.6, 1.8 }, to = { 6.6, 44.2, 3.6 }, alpha = 0.88 },
}

-- Rack focus: focus distance (studs) slides from -> to between t0 and t1.
local RACK: { [string]: { t0: number, t1: number, from: number, to: number } } = {
	Hero = { t0 = 0.2, t1 = 1.4, from = 9.5, to = 5.4 },
	WindowIn = { t0 = 1.0, t1 = 2.6, from = 11.0, to = 6.2 },
	Toll = { t0 = 0.5, t1 = 1.8, from = 9.5, to = 6.9 },
	StillWater = { t0 = 0.6, t1 = 1.6, from = 40.0, to = 30.0 },
	Giant = { t0 = 0.15, t1 = 1.4, from = 190.0, to = 150.0 },
}

CutsceneRig.Rigs = RIGS
CutsceneRig.Rack = RACK

local function world(x: number, y: number, z: number): Vector3
	return Vector3.new(x + SITE.X, y + SITE.Y, z + SITE.Z)
end

local function newPart(parent: Instance, name: string, color: Color3, transparency: number, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.Color = color
	part.Transparency = transparency
	part.Size = size
	part.Parent = parent
	return part
end

function CutsceneRig.build(scene: any)
	local root = scene.root
	local model = Instance.new("Model")
	model.Name = "CutsceneRig"
	model.Parent = root
	scene.rigModel = model

	-- One light: the key. Rim and fill are cut in v10.
	local lights: { [string]: { part: Part, light: SpotLight } } = {}
	for _, role in { "key" } do
		local part = newPart(model, "Rig_" .. role, Color3.new(0, 0, 0), 1, Vector3.new(0.2, 0.2, 0.2))
		local light = Instance.new("SpotLight")
		light.Name = role
		light.Enabled = false
		light.Face = Enum.NormalId.Front
		light.Range = 20
		light.Angle = 80
		light.Brightness = 1
		light.Shadows = false
		light.Parent = part
		lights[role] = { part = part, light = light }
	end
	scene.rigLights = lights

	-- Dust motes in the carriage: one emitter near the hero seat.
	local dustAnchor = newPart(model, "DustAnchor", Color3.new(0, 0, 0), 1, Vector3.new(0.2, 0.2, 0.2))
	dustAnchor.Position = world(6.6, 47.4, 1.6)
	local dustAttach = Instance.new("Attachment")
	dustAttach.Parent = dustAnchor
	local dust = Instance.new("ParticleEmitter")
	dust.Name = "DustMotes"
	dust.Enabled = false
	dust.Rate = 14
	dust.Lifetime = NumberRange.new(5, 9)
	dust.Speed = NumberRange.new(0.15, 0.5)
	dust.SpreadAngle = Vector2.new(180, 180)
	dust.Acceleration = Vector3.new(0.1, 0.12, 0.05)
	dust.Size = NumberSequence.new(0.07)
	dust.Transparency = NumberSequence.new(0.45)
	dust.Color = ColorSequence.new(Color3.fromRGB(255, 236, 206))
	dust.LightEmission = 0.85
	dust.Texture = MaterialLibrary.imageUrl("vfx_dust_mote")
	dust.LightInfluence = 0.4
	dust.Parent = dustAttach
	scene.dustEmitter = dust

	-- Platform steam: two soft columns on the platform edge.
	scene.steamEmitters = {}
	for _, spot in { { 76, 40.6, -10.4 }, { 62, 40.6, -11.2 } } do
		local anchor = newPart(model, "SteamAnchor", Color3.new(0, 0, 0), 1, Vector3.new(0.2, 0.2, 0.2))
		anchor.Position = world(spot[1], spot[2], spot[3])
		local attach = Instance.new("Attachment")
		attach.Parent = anchor
		local steam = Instance.new("ParticleEmitter")
		steam.Name = "Steam"
		steam.Enabled = false
		steam.Rate = 7
		steam.Lifetime = NumberRange.new(3.5, 6)
		steam.Speed = NumberRange.new(0.4, 1.1)
		steam.SpreadAngle = Vector2.new(35, 35)
		steam.Acceleration = Vector3.new(0.6, 0.35, 0)
		steam.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1.2),
			NumberSequenceKeypoint.new(0.5, 4.5),
			NumberSequenceKeypoint.new(1, 8.0),
		})
		steam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.82),
			NumberSequenceKeypoint.new(0.6, 0.9),
			NumberSequenceKeypoint.new(1, 1),
		})
		steam.Color = ColorSequence.new(Color3.fromRGB(176, 200, 228))
		steam.LightEmission = 0.25
		steam.Texture = MaterialLibrary.imageUrl("vfx_smoke_puff")
		steam.LightInfluence = 0.6
		steam.Parent = attach
		table.insert(scene.steamEmitters, steam)
	end

	-- Light shafts: four thin cones kept in reserve, shown per shot.
	scene.shafts = {}
	for index = 1, 4 do
		local beam = newPart(model, "Shaft" .. index, Color3.fromRGB(255, 232, 196), 1, Vector3.new(1, 1, 1))
		beam.Material = Enum.Material.Neon
		beam.Shape = Enum.PartType.Block
		table.insert(scene.shafts, beam)
	end

	-- Lens flare: a small soft core and a thin horizontal streak, only shown
	-- when the shot's light source is inside the frame.
	local flareModel = Instance.new("Model")
	flareModel.Name = "LensFlare"
	flareModel.Parent = model
	local core = newPart(flareModel, "FlareCore", Color3.fromRGB(255, 228, 186), 1, Vector3.new(0.14, 0.14, 0.14))
	core.Material = Enum.Material.Neon
	core.Shape = Enum.PartType.Ball
	local streak = newPart(flareModel, "FlareStreak", Color3.fromRGB(255, 214, 170), 1, Vector3.new(0.8, 0.022, 0.022))
	streak.Material = Enum.Material.Neon
	scene.flareCore = core
	scene.flareStreak = streak
	scene.flareAlpha = 0
end

local function applyLight(entry: { part: Part, light: SpotLight }, spec: LightSpec)
	entry.part.Position = world(spec.pos[1], spec.pos[2], spec.pos[3])
	entry.part.CFrame = CFrame.lookAt(entry.part.Position, world(spec.aim[1], spec.aim[2], spec.aim[3]))
	entry.light.Color = Color3.fromRGB(spec.color[1], spec.color[2], spec.color[3])
	entry.light.Brightness = spec.brightness
	entry.light.Range = math.clamp(spec.range, 1, 60)
	entry.light.Angle = spec.angle
	entry.light.Shadows = spec.shadows == true
	entry.light.Enabled = true
end

local function placeShaft(beam: Part, from: { number }, target: { number }, alpha: number)
	local a = world(from[1], from[2], from[3])
	local b = world(target[1], target[2], target[3])
	local length = (b - a).Magnitude
	beam.Size = Vector3.new(1.2, 1.2, length)
	beam.CFrame = CFrame.lookAt((a + b) * 0.5, b) * CFrame.Angles(math.rad(90), 0, 0)
	beam.Transparency = math.max(0.945, alpha)
end

-- Call from Scene:onShot.
function CutsceneRig.apply(scene: any, shotId: string)
	if not scene.rigLights then
		return
	end
	scene.rigShot = shotId
	local rig = RIGS[shotId]
	for _, role in { "key" } do
		local entry = scene.rigLights[role]
		local spec = rig and rig[role]
		if spec and entry then
			applyLight(entry, spec)
		elseif entry then
			entry.light.Enabled = false
		end
	end
	scene.flareSource = rig and rig.flare or nil
	if scene.dustEmitter then
		local rate = DUST[shotId]
		scene.dustEmitter.Enabled = rate ~= nil
		if rate then
			scene.dustEmitter.Rate = rate
		end
	end
	if scene.steamEmitters then
		for _, steam in scene.steamEmitters do
			steam.Enabled = shotId == "Arrival" or shotId == "Dive"
		end
	end
	if scene.shafts then
		local list: { { from: { number }, to: { number }, alpha: number } } = {}
		local main = SHAFTS[shotId]
		if main then
			table.insert(list, main)
			if shotId == "Tunnel" then
				table.insert(list, { from = { 8.6, 50.6, 2.2 }, to = { 4.6, 44.2, 3.2 }, alpha = 0.9 })
				table.insert(list, { from = { 15.4, 50.6, 1.2 }, to = { 9.2, 44.4, 3.2 }, alpha = 0.9 })
			end
		end
		for index, beam in scene.shafts do
			local item = list[index]
			if item then
				placeShaft(beam, item.from, item.to, item.alpha)
			else
				beam.Transparency = 1
			end
		end
	end
end

-- Call from Scene:update every frame.
function CutsceneRig.update(scene: any)
	local shot, shotT = CutsceneData.shotAt(scene.time)
	if not shot then
		return
	end
	-- Rack focus.
	local dof = scene.dof
	if dof then
		local rack = RACK[shot.id]
		if rack then
			local k = math.clamp((shotT - rack.t0) / (rack.t1 - rack.t0), 0, 1)
			local eased = CutsceneData.ease("InOutSine", k)
			dof.FocusDistance = rack.from + (rack.to - rack.from) * eased
		end
	end
	-- Lens flare: only when its source is inside the frame.
	local core, streak = scene.flareCore, scene.flareStreak
	if not (core and streak) then
		return
	end
	local camera = Workspace.CurrentCamera
	local source = scene.flareSource
	local shown = false
	if camera and source and camera.CameraType == Enum.CameraType.Scriptable then
		local src = world(source[1], source[2], source[3])
		local local_ = camera.CFrame:PointToObjectSpace(src)
		if local_.Z < -1 then
			local k = 4.0 / -local_.Z
			local sx, sy = local_.X * k, local_.Y * k
			local halfV = math.tan(math.rad(camera.FieldOfView) * 0.5) * 4.0
			local halfH = halfV * (camera.ViewportSize.X / math.max(1, camera.ViewportSize.Y))
			if math.abs(sx) < halfH * 0.95 and math.abs(sy) < halfV * 0.95 then
				local pos = camera.CFrame:PointToWorldSpace(Vector3.new(sx, sy, -4.0))
				core.CFrame = CFrame.new(pos)
				streak.CFrame = CFrame.new(pos) * camera.CFrame.Rotation
				shown = true
			end
		end
	end
	local target = if shown then 0.3 else 1
	local dt = 1 / 60
	scene.flareAlpha += (target - scene.flareAlpha) * math.min(1, dt * 10)
	core.Transparency = math.min(1, scene.flareAlpha + 0.12)
	streak.Transparency = math.min(1, scene.flareAlpha + 0.3)
	if scene.bloom then
		local on = scene.flareSource ~= nil and scene.flareAlpha < 0.9
		scene.bloom.Intensity = if on then 0.5 else 0.35
	end
	local _ = Lighting
end

return CutsceneRig
