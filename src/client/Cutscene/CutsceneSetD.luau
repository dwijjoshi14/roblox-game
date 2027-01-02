--!strict
--[[
	CutsceneSetD.luau
	Night sea and sky builder. The StillWater shot was cut, so the fin, the water
	glints and the still-water dressing are gone with it.
--]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local CutsceneData = require(Shared:WaitForChild("CutsceneData"))
local Palette = require(Shared:WaitForChild("Palette"))

local CutsceneSet = require(script.Parent:WaitForChild("CutsceneHelpers"))
local M = {}

local GOLD = Palette.Gold
local COLD = Palette.Cold
local NIGHT = Palette.Night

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

-- Round 132: the night world seen through the harbour-side window in the Hero
-- shot. Built from 59 parts (cap from CutsceneData.Place.WindowNightPartCap),
-- no lights, emitters or beams: night land, ridge line, scattered gold lights,
-- cold blue sky glow, stars, slow nebula bands and near poles that pass fast.
function M.buildWindowNight(scene: any)
	local cap = CutsceneData.Place.WindowNightPartCap
	local model = Instance.new("Model")
	model.Name = "WindowNight"
	model.Parent = scene.root
	local movers = {}
	local count = 0

	local function add(
		name: string,
		size: Vector3,
		pos: { number },
		color: Color3,
		speed: number,
		opts: any?,
		roll: number?
	): Part
		local options: any = opts or {}
		options.parent = model
		local cf = CutsceneSet.lc(pos[1], pos[2], pos[3])
		if roll and roll ~= 0 then
			cf = cf * CFrame.Angles(0, 0, math.rad(roll))
		end
		local part = CutsceneSet.newPart(name, size, cf, color, options)
		count += 1
		table.insert(movers, { part = part, base = part.CFrame, speed = speed })
		return part
	end

	-- Opaque night slab hides the old far sky dome. A huge low cold blue glow
	-- plane covers the whole pane behind the land, so the black ridge has a
	-- clear silhouette without any visible slab edge.
	add("NightBackdrop", Vector3.new(440, 160, 1), { 20, 45, 145 }, NIGHT, 0)
	add(
		"SkyGlow",
		Vector3.new(440, 125, 0.4),
		{ 20, 55, 142 },
		COLD,
		0.15,
		{ material = Enum.Material.Neon, transparency = 0.92 }
	)

	-- Land: two ridge lines in NIGHT. Wide hills overlap and tilt so the top
	-- edge reads as a rolling ridge, not a row of towers.
	add("NearRidgeBase", Vector3.new(440, 62, 1.2), { 20, 10.6, 58 }, NIGHT, 11.5)
	add("FarRidgeBase", Vector3.new(440, 50, 1.2), { 20, 19.4, 92 }, NIGHT, 5.6)
	local nearPeaks = {
		{ -130, 82, 5.2, 4 },
		{ -50, 68, 3.8, -4 },
		{ 24, 86, 6.2, 5 },
		{ 100, 72, 4.4, -5 },
		{ 172, 80, 5.8, 4 },
	}
	for _, p in nearPeaks do
		add(
			"NearRidgePeak",
			Vector3.new(p[2], p[3], 1.2),
			{ p[1], 41.6 + p[3] * 0.5 - 0.8, 57.6 },
			NIGHT,
			11.5,
			nil,
			p[4]
		)
	end
	local farPeaks = {
		{ -150, 86, 7.4, 5 },
		{ -72, 74, 5.4, -4 },
		{ 8, 92, 9.0, 5 },
		{ 88, 78, 6.2, -5 },
		{ 168, 88, 8.0, 4 },
	}
	for _, p in farPeaks do
		add(
			"FarRidgePeak",
			Vector3.new(p[2], p[3], 1.2),
			{ p[1], 44.4 + p[3] * 0.5 - 1.0, 91.4 },
			NIGHT,
			5.6,
			nil,
			p[4]
		)
	end

	-- Scattered gold lights along both ridges (#FFC857), sitting on the dark
	-- land. Far lights are small village points, near lights larger lamps.
	local farLights = {
		{ -158, 44.9, 1.1 },
		{ -104, 44.7, 0.9 },
		{ -42, 45.0, 1.2 },
		{ -8, 44.6, 0.85 },
		{ 34, 45.1, 1.15 },
		{ 78, 44.8, 0.95 },
		{ 124, 45.1, 1.2 },
		{ 176, 44.7, 1.0 },
	}
	for _, l in farLights do
		add(
			"FarGoldLight",
			Vector3.new(l[3], l[3], l[3]),
			{ l[1], l[2], 90.6 },
			GOLD,
			5.6,
			{ material = Enum.Material.Neon, shape = Enum.PartType.Ball }
		)
	end
	local nearLights = {
		{ -112, 43.0, 1.4 },
		{ -46, 42.6, 1.2 },
		{ 8, 43.4, 1.6 },
		{ 62, 42.8, 1.3 },
		{ 118, 43.3, 1.5 },
		{ 172, 42.7, 1.25 },
	}
	for _, l in nearLights do
		add(
			"NearGoldLight",
			Vector3.new(l[3], l[3], l[3]),
			{ l[1], l[2], 56.8 },
			GOLD,
			11.5,
			{ material = Enum.Material.Neon, shape = Enum.PartType.Ball }
		)
	end

	-- Sky: a low cold blue horizon glow and three thin, slow nebula bands.
	add(
		"HorizonGlow",
		Vector3.new(440, 3.0, 0.4),
		{ 20, 46.0, 128 },
		COLD,
		0.4,
		{ material = Enum.Material.Neon, transparency = 0.86 }
	)
	add(
		"NebulaBandA",
		Vector3.new(300, 2.2, 0.3),
		{ 40, 53.6, 126 },
		COLD,
		0.7,
		{ material = Enum.Material.Neon, transparency = 0.95 },
		4
	)
	add(
		"NebulaBandB",
		Vector3.new(260, 1.4, 0.3),
		{ 96, 51.4, 125.5 },
		COLD,
		0.5,
		{ material = Enum.Material.Neon, transparency = 0.965 },
		-3
	)
	add(
		"NebulaBandC",
		Vector3.new(190, 1.0, 0.3),
		{ 0, 56.6, 126 },
		COLD,
		0.65,
		{ material = Enum.Material.Neon, transparency = 0.975 },
		2
	)
	local stars = {
		{ -184, 49.8, 0.9 },
		{ -156, 56.8, 0.75 },
		{ -132, 63.5, 0.95 },
		{ -104, 51.6, 0.8 },
		{ -70, 57.4, 1.0 },
		{ -38, 49.2, 0.75 },
		{ -8, 61.0, 0.9 },
		{ 22, 53.2, 0.85 },
		{ 48, 58.0, 0.8 },
		{ 74, 49.6, 1.0 },
		{ 104, 55.4, 0.75 },
		{ 132, 59.6, 0.95 },
		{ 158, 51.8, 0.85 },
		{ 194, 56.6, 0.9 },
	}
	for _, st in stars do
		add(
			"SkyStar",
			Vector3.new(st[3], st[3], st[3]),
			{ st[1], st[2], 122 },
			COLD,
			0.25,
			{ material = Enum.Material.Neon, shape = Enum.PartType.Ball, transparency = 0.1 }
		)
	end
	-- Low cold haze between the ridges so the near bank reads in front of the far.
	add(
		"ValleyMist",
		Vector3.new(420, 1.4, 0.4),
		{ 20, 42.6, 74 },
		COLD,
		1.4,
		{ material = Enum.Material.Neon, transparency = 0.94 }
	)

	-- Near catenary poles: six thin silhouettes with a tiny gold cap that sweep
	-- past the glass at 20 studs/s, the strongest train-motion cue.
	for i = 0, 5 do
		local x = 6 + i * 32
		add("PassingPole", Vector3.new(0.36, 6.8, 0.36), { x, 44.3, 11.8 }, NIGHT, 20)
		add(
			"PassingPoleLamp",
			Vector3.new(0.13, 0.13, 0.13),
			{ x, 47.3, 11.8 },
			GOLD,
			20,
			{ material = Enum.Material.Neon, shape = Enum.PartType.Ball }
		)
	end

	assert(count <= cap, `WindowNight over part budget: {count} > {cap}`)
	scene.windowNight = movers
	scene.windowNightParts = count
	scene.windowNightModel = model
end

return M
