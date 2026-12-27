--!strict
--[[
	CutsceneSetD.luau
	Night sea and sky builder. The StillWater shot was cut, so the fin, the water
	glints and the still-water dressing are gone with it.
--]]

local CutsceneSet = require(script.Parent:WaitForChild("CutsceneHelpers"))
local M = {}

local function rod(name: string, a: Vector3, b: Vector3, thick: number, color: Color3, opts: any): Part
	local mid = (a + b) * 0.5
	local length = (b - a).Magnitude
	return CutsceneSet.newPart(name, Vector3.new(thick, thick, length), CFrame.lookAt(mid, b), color, opts)
end

function M.buildNightSea(scene: any)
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
