--!strict
--[[
	CutsceneSetD.luau
	Night sea, sky and still water builder.
--]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local CutsceneData = require(Shared:WaitForChild("CutsceneData"))
local Palette = require(Shared:WaitForChild("Palette"))

local CutsceneSet = require(script.Parent:WaitForChild("CutsceneHelpers"))
local M = {}

local function rod(name: string, a: Vector3, b: Vector3, thick: number, color: Color3, opts: any): Part
	local mid = (a + b) * 0.5
	local length = (b - a).Magnitude
	return CutsceneSet.newPart(name, Vector3.new(thick, thick, length), CFrame.lookAt(mid, b), color, opts)
end

function M.buildNightSea(scene: any)
	local finModel = Instance.new("Model")
	finModel.Name = "SharkFin"
	finModel.Parent = scene.root
	local finColor = Color3.fromRGB(6, 9, 16)
	local FX, FZ = 20, 46
	local finRoot = CutsceneSet.newPart(
		"FinRoot",
		Vector3.new(0.4, 0.4, 0.4),
		CutsceneSet.lc(FX, 0, FZ),
		finColor,
		{ transparency = 1, parent = finModel }
	)
	finModel.PrimaryPart = finRoot
	-- v8 baked fin (Mrd_MonsterFin) with normal, roughness and AO maps. The two
	-- part shapes are the fallback: they are built only when the mesh is missing.
	local finMesh = CutsceneSet.assetMesh("MonsterFin", CutsceneData.AssetIds.MonsterFin)
	if finMesh then
		finMesh.Name = "FinMesh"
		finMesh.Parent = finModel
		finMesh.CFrame = CutsceneSet.lc(FX, 0, FZ) * CFrame.Angles(0, math.pi, 0)
	else
		CutsceneSet.newPart(
			"FinBlade",
			Vector3.new(2.8, 11, 17),
			CutsceneSet.lc(FX, 2.2, FZ) * CFrame.Angles(math.rad(-26), 0, math.rad(6)),
			finColor,
			{ parent = finModel }
		)
		CutsceneSet.newPart(
			"FinTip",
			Vector3.new(2.2, 5.5, 8),
			CutsceneSet.lc(FX, 7.0, FZ - 6.4) * CFrame.Angles(math.rad(-40), 0, math.rad(10)),
			finColor,
			{ parent = finModel }
		)
	end
	local wake = CutsceneSet.newPart(
		"FinWake",
		Vector3.new(0.12, 26, 26),
		CutsceneSet.lc(FX, 0.05, FZ) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(168, 204, 240),
		{ material = Enum.Material.Neon, shape = Enum.PartType.Cylinder, transparency = 1, parent = finModel }
	)
	local wakeInner = CutsceneSet.newPart(
		"FinWakeInner",
		Vector3.new(0.12, 13, 13),
		CutsceneSet.lc(FX, 0.07, FZ) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(196, 224, 255),
		{ material = Enum.Material.Neon, shape = Enum.PartType.Cylinder, transparency = 1, parent = finModel }
	)
	scene.fin = finModel
	scene.finWake = { wake, wakeInner }
	scene.finDropNow = -9
	scene.finRiseAt = -1
	scene.finPos = Vector3.new(20, 0, 46)
	finModel:PivotTo(CFrame.new(CutsceneSet.world(FX, -9, FZ)))

	-- Reflection glints: two rows of the watcher lights laid on the still water.
	scene.waterGlints = {}
	for row = 0, 1 do
		for col = 0, 3 do
			local x = -6 + col * 8.5 + row * 2
			local z = 40 + row * 12
			local glint = CutsceneSet.newPart(
				"WaterGlint",
				Vector3.new(2.2, 0.04, 9.0),
				CutsceneSet.lc(x, 0.04, z),
				if (row + col) % 3 == 0 then Color3.fromRGB(255, 214, 150) else Color3.fromRGB(186, 226, 255),
				{ material = Enum.Material.Neon, transparency = 1, parent = scene.root }
			)
			table.insert(scene.waterGlints, { part = glint, index = row * 7 + col })
		end
	end

	-- Still water dressing (StillWater shot only, hidden elsewhere): a fresnel
	-- sheen, a horizon glow band, lamp streaks, ripple stripes and low mist.
	local still = Instance.new("Model")
	still.Name = "StillWaterFX"
	still.Parent = scene.root
	scene.stillFx = {}
	local function fx(
		name: string,
		size: Vector3,
		x: number,
		y: number,
		z: number,
		color: Color3,
		transparency: number,
		material: any?
	)
		local part = CutsceneSet.newPart(name, size, CutsceneSet.lc(x, y, z), color, {
			material = material or Enum.Material.Neon,
			parent = still,
		})
		part.Transparency = 1
		table.insert(scene.stillFx, { part = part, transparency = transparency })
		return part
	end
	-- Fresnel sheen: a wide pale strip lying on the near water.
	fx("StillSheen", Vector3.new(230, 0.05, 28), 22, -0.96, 26, Color3.fromRGB(122, 158, 206), 0.94)
	-- Horizon glow band behind the bridge: haze, a soft band, a warm line.
	fx("StillHazeBand", Vector3.new(520, 14, 0.4), 30, 4.6, 181, Color3.fromRGB(54, 82, 128), 0.82)
	fx("StillHorizonBand", Vector3.new(460, 5.5, 0.4), 30, 0.6, 179, Color3.fromRGB(84, 124, 178), 0.84)
	fx("StillHorizonCore", Vector3.new(260, 2.0, 0.4), 24, 0.2, 177.5, Color3.fromRGB(140, 182, 226), 0.78)
	-- Lamp reflections: long streaks that run along the water toward the camera.
	scene.stillStreaks = {}
	for index = 1, 8 do
		local x = 14 + (index - 1) * 13
		local gold = index == 2 or index == 6
		local streak = fx(
			"LampStreak",
			Vector3.new(1.5 - (index % 3) * 0.25, 0.05, 30 - (index % 3) * 4),
			x,
			-0.93,
			46 + (index % 2) * 3,
			if gold then Color3.fromRGB(255, 214, 150) else Color3.fromRGB(150, 198, 244),
			if gold then 0.62 else 0.7
		)
		table.insert(scene.stillStreaks, { part = streak, base = streak.Position, phase = index * 0.9 })
	end
	-- Ripple stripes: thin strips across the surface that drift sideways at
	-- different speeds, so the flat water still has parallax and movement.
	scene.stillRipples = {}
	for index = 1, 10 do
		local bright = index % 3 == 0
		local ripple = fx(
			"RippleStripe",
			Vector3.new(34 + (index % 4) * 14, 0.05, 0.3 + (index % 2) * 0.2),
			26 - (index % 3) * 5,
			-0.95,
			14 + index * 4.2 + (index % 3) * 1.6,
			if bright then Color3.fromRGB(104, 132, 172) else Color3.fromRGB(44, 64, 96),
			if bright then 0.78 else 0.66,
			Enum.Material.SmoothPlastic
		)
		table.insert(scene.stillRipples, {
			part = ripple,
			base = ripple.Position,
			amp = 1.4 + (index % 3) * 0.6,
			speed = 0.35 + (index % 4) * 0.1,
			phase = index * 1.7,
		})
	end
	-- Mist: three low bands that drift along the surface over the water.
	scene.stillMist = {}
	for index, spec in { { 0.2, 34, 160, 0.94 }, { 1.1, 48, 190, 0.95 }, { 2.2, 66, 210, 0.96 } } do
		local band = fx(
			"MistBand",
			Vector3.new(spec[3], 0.7, 5 + index * 1.5),
			26,
			spec[1],
			spec[2],
			Color3.fromRGB(126, 148, 184),
			spec[4]
		)
		table.insert(scene.stillMist, { part = band, base = band.Position, phase = index * 2.1 })
	end

	-- Night dome: nebula bands, 64 stars, two constellations in cold white points
	-- with thin gold sticks between them (no Beams: the beam cap stays 0).
	local sky = Instance.new("Model")
	sky.Name = "NightSky"
	sky.Parent = scene.root
	CutsceneSet.newPart(
		"Nebula",
		Vector3.new(1.2, 170, 170),
		CutsceneSet.lc(170, 208, 356) * CFrame.Angles(0, math.rad(90), 0),
		Color3.fromRGB(30, 46, 104),
		{ material = Enum.Material.Neon, shape = Enum.PartType.Cylinder, transparency = 0.93, parent = sky }
	)
	CutsceneSet.newPart(
		"NebulaVeil",
		Vector3.new(1.2, 96, 96),
		CutsceneSet.lc(28, 150, 352) * CFrame.Angles(0, math.rad(90), 0),
		Color3.fromRGB(22, 70, 94),
		{ material = Enum.Material.Neon, shape = Enum.PartType.Cylinder, transparency = 0.94, parent = sky }
	)
	local starColors = {
		Color3.fromRGB(235, 242, 255),
		Color3.fromRGB(196, 220, 255),
		Color3.fromRGB(255, 232, 190),
	}
	for index = 1, 20 do
		local size = 1.3 + CutsceneSet.rand() * 1.5
		CutsceneSet.newPart(
			"Star" .. index,
			Vector3.new(size, size, size),
			CutsceneSet.lc(
				-140 + CutsceneSet.rand() * 460,
				40 + CutsceneSet.rand() * 250,
				286 + CutsceneSet.rand() * 54
			),
			starColors[(index % 3) + 1],
			{
				material = Enum.Material.Neon,
				shape = Enum.PartType.Ball,
				transparency = 0.04 + CutsceneSet.rand() * 0.28,
				parent = sky,
			}
		)
	end
	-- Constellation 1: the long crown over the bridge (7 points, 6 gold sticks).
	local crown = {
		{ 30, 196 },
		{ 62, 214 },
		{ 96, 204 },
		{ 126, 226 },
		{ 160, 212 },
		{ 192, 232 },
		{ 220, 202 },
	}
	-- Constellation 2: a small hook to the left (4 points, 3 sticks).
	local hook = { { -52, 120 }, { -26, 136 }, { -6, 122 }, { 12, 140 } }
	local goldStick = Color3.fromRGB(255, 184, 82)
	for _, set in { crown, hook } do
		for index, point in set do
			CutsceneSet.newPart(
				"ConstellationStar",
				Vector3.new(3.4, 3.4, 3.4),
				CutsceneSet.lc(point[1], point[2], 300),
				Color3.fromRGB(238, 244, 255),
				{ material = Enum.Material.Neon, shape = Enum.PartType.Ball, parent = sky }
			)
			if index > 1 then
				local prev = set[index - 1]
				rod(
					"ConstellationLine",
					CutsceneSet.world(prev[1], prev[2], 300),
					CutsceneSet.world(point[1], point[2], 300),
					0.32,
					goldStick,
					{ material = Enum.Material.Neon, transparency = 0.3, parent = sky }
				)
			end
		end
	end

	-- Two shooting stars: a bright head and a thin tail, moved in update.
	scene.shooters = {}
	local shootSpecs = {
		{ from = Vector3.new(212, 262, 296), dir = Vector3.new(-1, -0.42, 0) },
		{ from = Vector3.new(40, 176, 296), dir = Vector3.new(0.92, -0.5, 0) },
	}
	for index, spec in shootSpecs do
		local head = CutsceneSet.newPart(
			"ShootingStarHead" .. index,
			Vector3.new(2.6, 2.6, 2.6),
			CutsceneSet.lc(spec.from.X, spec.from.Y, spec.from.Z),
			Color3.fromRGB(230, 244, 255),
			{ material = Enum.Material.Neon, shape = Enum.PartType.Ball, transparency = 1, parent = sky }
		)
		local tail = CutsceneSet.newPart(
			"ShootingStarTail" .. index,
			Vector3.new(0.34, 0.34, 26),
			CutsceneSet.lc(spec.from.X, spec.from.Y, spec.from.Z),
			Color3.fromRGB(250, 236, 200),
			{ material = Enum.Material.Neon, transparency = 1, parent = sky }
		)
		table.insert(scene.shooters, {
			part = head,
			tail = tail,
			from = CutsceneSet.world(spec.from.X, spec.from.Y, spec.from.Z),
			dir = spec.dir.Unit,
			at = -1,
			dur = 0.75,
		})
	end
	scene.skyModel = sky
end

return M
