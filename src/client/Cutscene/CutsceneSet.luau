--!strict
--[[
	CutsceneSet.luau
	Static set pieces for the opening cutscene: harbour water, viaduct, city
	districts, Marlow Street platform and the train exterior. Built from Parts
	in code. The owner (CutsceneScene) keeps the part lists and districts.

	All positions are set-local studs, added to CutsceneData.Site.
--]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local CutsceneData = require(Shared:WaitForChild("CutsceneData"))
local Palette = require(Shared:WaitForChild("Palette"))
local Theme = require(Shared:WaitForChild("Theme"))

local SITE = Vector3.new(CutsceneData.Site.x, CutsceneData.Site.y, CutsceneData.Site.z)
local GOLD = Palette.StarGold
local PAPER = Palette.Paper

local CutsceneSet = {}

function CutsceneSet.world(x: number, y: number, z: number): Vector3
	return SITE + Vector3.new(x, y, z)
end

function CutsceneSet.lc(x: number, y: number, z: number): CFrame
	return CFrame.new(CutsceneSet.world(x, y, z))
end

export type PartOptions = {
	material: any,
	transparency: number?,
	reflectance: number?,
	shape: any,
	canCollide: boolean?,
	shadow: boolean?,
	className: string?,
	parent: any,
}

function CutsceneSet.newPart(name: string, size: Vector3, cf: CFrame, color: Color3, opts: PartOptions?): Part
	local options: PartOptions = opts or {}
	local className = options.className or "Part"
	local part = Instance.new(className) :: Part
	part.Name = name
	part.Anchored = true
	part.CanCollide = options.canCollide == true
	part.CastShadow = options.shadow == true
	part.Massless = true
	part.Size = size
	part.CFrame = cf
	part.Color = color
	part.Material = options.material or Enum.Material.SmoothPlastic
	part.Transparency = options.transparency or 0
	part.Reflectance = options.reflectance or 0
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if options.shape then
		part.Shape = options.shape
	end
	part.Parent = options.parent
	return part
end

local seed = 9271
function CutsceneSet.rand(): number
	seed = (seed * 1103515245 + 12345) % 2147483648
	return seed / 2147483648
end

function CutsceneSet.lerp(a: number, b: number, t: number): number
	return a + (b - a) * math.clamp(t, 0, 1)
end

function CutsceneSet.buildWater(scene: any)
	local water = CutsceneSet.newPart(
		"Water",
		Vector3.new(1400, 2, 340),
		CutsceneSet.lc(60, -2, 176),
		Color3.fromRGB(4, 8, 16),
		{ material = Enum.Material.SmoothPlastic, reflectance = 0.8, transparency = 0.0, parent = scene.root }
	)
	water.Name = "Water"

	local ground = CutsceneSet.newPart(
		"CityGround",
		Vector3.new(1400, 2, 240),
		CutsceneSet.lc(-40, -1.2, -126),
		Color3.fromRGB(15, 18, 26),
		{ material = Enum.Material.SmoothPlastic, reflectance = 0.2, parent = scene.root }
	)
	ground.Name = "CityGround"

	-- Wet quay strip in front of the station catches the platform lights.
	CutsceneSet.newPart(
		"WetQuay",
		Vector3.new(130, 0.1, 3.5),
		CutsceneSet.lc(84, 0.0, -16.5),
		Color3.fromRGB(16, 22, 36),
		{ material = Enum.Material.SmoothPlastic, reflectance = 0.85, transparency = 0.0, parent = scene.root }
	)
end

function CutsceneSet.buildViaduct(scene: any)
	local deck = CutsceneSet.newPart(
		"ViaductDeck",
		Vector3.new(700, 1.5, 14),
		CutsceneSet.lc(-180, 39.25, 0),
		Color3.fromRGB(34, 36, 44),
		{ material = Enum.Material.Concrete, reflectance = 0.28, parent = scene.root }
	)
	deck.CastShadow = false

	for _, side in { -1, 1 } do
		CutsceneSet.newPart(
			"ViaductRail",
			Vector3.new(700, 0.9, 0.5),
			CutsceneSet.lc(-180, 40.45, side * 6.75),
			Color3.fromRGB(56, 58, 66),
			{ material = Enum.Material.Metal, parent = scene.root }
		)
	end

	-- Piers down into the water and the quay.
	for index = 0, 9 do
		local x = -500 + index * 68
		CutsceneSet.newPart(
			"Pier",
			Vector3.new(3, 40, 5),
			CutsceneSet.lc(x, 19, 0),
			Color3.fromRGB(26, 28, 34),
			{ material = Enum.Material.Concrete, parent = scene.root }
		)
	end
end

function CutsceneSet.buildCity(scene: any)
	-- 4 districts from the far west to the station. They go dark far to near.
	local bandEdges = { -520, -310, -140, 20, 200 }
	for district = 1, 4 do
		local fromX = bandEdges[district]
		local toX = bandEdges[district + 1]
		local count = 7
		for index = 1, count do
			local x = fromX + (toX - fromX) * ((index - 0.5) / count) + (CutsceneSet.rand() - 0.5) * 24
			local z = -26 - CutsceneSet.rand() * 130
			local width = 16 + CutsceneSet.rand() * 22
			local depth = 16 + CutsceneSet.rand() * 20
			local height = 22 + CutsceneSet.rand() * 48 + (district == 3 and 16 or 0)
			local shade = 18 + CutsceneSet.rand() * 12
			CutsceneSet.newPart(
				"Tower",
				Vector3.new(width, height, depth),
				CutsceneSet.lc(x, height / 2, z),
				Color3.fromRGB(shade, shade + 3, shade + 11),
				{ material = Enum.Material.SmoothPlastic, parent = scene.root }
			)
			-- Lit window bands on the face toward the harbour.
			local bands = 2 + math.floor(CutsceneSet.rand() * 3)
			local warm = CutsceneSet.rand() > 0.35
			local color = if warm then Color3.fromRGB(255, 196, 108) else Color3.fromRGB(156, 214, 255)
			for band = 1, bands do
				local y = 8 + (height - 14) * (band / (bands + 1)) + CutsceneSet.rand() * 4
				local strip = CutsceneSet.newPart(
					"TowerLights",
					Vector3.new(width * (0.5 + CutsceneSet.rand() * 0.3), 0.7 + CutsceneSet.rand() * 0.8, 0.2),
					CutsceneSet.lc(x, y, z + depth / 2 + 0.15),
					color,
					{ material = Enum.Material.Neon, transparency = 0.1, parent = scene.root }
				)
				scene:_addDistrictPart(district, strip)
			end
			-- A thin streak on the water below the tower. Fake reflection.
			local streak = CutsceneSet.newPart(
				"WaterStreak",
				Vector3.new(1.2 + CutsceneSet.rand() * 1.6, 0.05, 10 + CutsceneSet.rand() * 18),
				CutsceneSet.lc(x, 0.0, 14 + CutsceneSet.rand() * 26),
				color,
				{ material = Enum.Material.Neon, transparency = 0.78, parent = scene.root }
			)
			scene:_addDistrictPart(district, streak)
		end
	end

	-- Far skyline ring: one depth layer behind the districts. Silhouettes only,
	-- no windows, so the Atmosphere hazes them into the sky and the city reads huge.
	local farColor = Color3.fromRGB(22, 30, 50)
	for index = 1, 20 do
		local x = -680 + (index - 0.5) * 70 + (CutsceneSet.rand() - 0.5) * 36
		local width = 30 + CutsceneSet.rand() * 30
		local height = 38 + CutsceneSet.rand() * 58
		CutsceneSet.newPart(
			"FarSkyline",
			Vector3.new(width, height, 22),
			CutsceneSet.lc(x, height / 2 - 2, -470 - CutsceneSet.rand() * 70),
			farColor,
			{ material = Enum.Material.SmoothPlastic, parent = scene.root }
		)
	end

	-- Harbour silhouettes: cranes and a moored boat. They stay dark.
	local craneColor = Color3.fromRGB(12, 14, 20)
	for _, x in { -360, -260, -150 } do
		CutsceneSet.newPart(
			"CraneMast",
			Vector3.new(2, 34, 2),
			CutsceneSet.lc(x, 17, 8),
			craneColor,
			{ parent = scene.root }
		)
		CutsceneSet.newPart(
			"CraneArm",
			Vector3.new(24, 1.6, 2),
			CutsceneSet.lc(x + 8, 34, 8) * CFrame.Angles(0, 0, math.rad(-18)),
			craneColor,
			{ parent = scene.root }
		)
	end
	CutsceneSet.newPart(
		"BoatHull",
		Vector3.new(20, 2.4, 6),
		CutsceneSet.lc(-60, 0.6, 34),
		craneColor,
		{ parent = scene.root }
	)
	CutsceneSet.newPart(
		"BoatCabin",
		Vector3.new(6, 3, 4),
		CutsceneSet.lc(-56, 3.2, 34),
		craneColor,
		{ parent = scene.root }
	)
	for _, x in { -70, 70 } do
		local lamp = CutsceneSet.newPart(
			"HarbourBuoy",
			Vector3.new(0.9, 0.9, 0.9),
			CutsceneSet.lc(x, 1.4, 14),
			Color3.fromRGB(255, 210, 140),
			{ material = Enum.Material.Neon, shape = Enum.PartType.Ball, parent = scene.root }
		)
		scene:_addDistrictPart(1, lamp)
	end
end

function CutsceneSet.buildStation(scene: any)
	CutsceneSet.newPart(
		"Platform",
		Vector3.new(92, 1, 8.6),
		CutsceneSet.lc(88, 39.5, -10.4),
		Color3.fromRGB(44, 46, 54),
		{ material = Enum.Material.Concrete, parent = scene.root }
	)
	-- Wet platform: one long sheen strip that picks up the platform lamps, plus
	-- flat puddles just above the surface that mirror the sky and the train.
	CutsceneSet.newPart(
		"PlatformSheen",
		Vector3.new(88, 0.06, 6.2),
		CutsceneSet.lc(88, 40.04, -10.2),
		Color3.fromRGB(22, 28, 42),
		{ material = Enum.Material.SmoothPlastic, reflectance = 0.85, transparency = 0.3, parent = scene.root }
	)
	local puddleSpots = {
		{ 66, -9.2, 6.2, 2.4 },
		{ 78, -11.4, 4.6, 1.8 },
		{ 89, -8.4, 7.4, 2.6 },
		{ 101, -11.0, 5.2, 2.0 },
		{ 118, -9.6, 6.6, 2.2 },
	}
	for index, spot in puddleSpots do
		CutsceneSet.newPart(
			"Puddle" .. index,
			Vector3.new(spot[3], 0.05, spot[4]),
			CutsceneSet.lc(spot[1], 40.07, spot[2]),
			Color3.fromRGB(150, 175, 215),
			{ material = Enum.Material.SmoothPlastic, transparency = 0.58, reflectance = 0.9, parent = scene.root }
		)
	end

	-- Yellow safety line on the platform edge.
	CutsceneSet.newPart(
		"SafetyLine",
		Vector3.new(92, 0.08, 0.5),
		CutsceneSet.lc(88, 40.05, -6.45),
		Color3.fromRGB(196, 132, 42),
		{ material = Enum.Material.SmoothPlastic, parent = scene.root }
	)
	-- Canopy.
	CutsceneSet.newPart(
		"Canopy",
		Vector3.new(64, 0.5, 9.2),
		CutsceneSet.lc(100, 48.2, -10.6),
		Color3.fromRGB(30, 33, 42),
		{ material = Enum.Material.Metal, parent = scene.root }
	)
	for _, x in { 72, 92, 112, 130 } do
		CutsceneSet.newPart(
			"CanopyPost",
			Vector3.new(0.6, 8.2, 0.6),
			CutsceneSet.lc(x, 44.1, -14.4),
			Color3.fromRGB(34, 36, 44),
			{ material = Enum.Material.Metal, parent = scene.root }
		)
	end

	-- Station sign: name and clock, readable in the platform shot.
	local sign = CutsceneSet.newPart(
		"StationSign",
		Vector3.new(16, 3.6, 0.25),
		CutsceneSet.lc(52, 46.2, -14.9),
		Color3.fromRGB(12, 14, 20),
		{ material = Enum.Material.SmoothPlastic, parent = scene.root }
	)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "StationSignGui"
	gui.Face = Enum.NormalId.Back
	gui.CanvasSize = Vector2.new(640, 144)
	gui.LightInfluence = 0
	gui.Parent = sign
	local name = Instance.new("TextLabel")
	name.Size = UDim2.fromScale(0.68, 1)
	name.Position = UDim2.fromScale(0.02, 0)
	name.BackgroundTransparency = 1
	name.FontFace = Theme.Font.Holo
	name.Text = CutsceneData.Texts.Station
	name.TextColor3 = PAPER
	name.TextSize = 34
	name.TextXAlignment = Enum.TextXAlignment.Left
	name.Parent = gui
	local clock = Instance.new("TextLabel")
	clock.Size = UDim2.fromScale(0.3, 1)
	clock.Position = UDim2.fromScale(0.68, 0)
	clock.BackgroundTransparency = 1
	clock.FontFace = Theme.Font.Mono
	clock.Text = CutsceneData.Texts.Clock
	clock.TextColor3 = GOLD
	clock.TextSize = 48
	clock.TextXAlignment = Enum.TextXAlignment.Right
	clock.Parent = gui

	-- Two platform lamps with a warm pool of light.
	for _, x in { 70, 104 } do
		CutsceneSet.newPart(
			"LampPost",
			Vector3.new(0.35, 8, 0.35),
			CutsceneSet.lc(x, 44, -13.6),
			Color3.fromRGB(30, 32, 40),
			{ material = Enum.Material.Metal, parent = scene.root }
		)
		local bulb = CutsceneSet.newPart(
			"LampBulb",
			Vector3.new(1.6, 0.35, 0.8),
			CutsceneSet.lc(x, 48.0, -12.6),
			Color3.fromRGB(255, 214, 160),
			{ material = Enum.Material.Neon, parent = scene.root }
		)
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 206, 150)
		light.Brightness = 2.2
		light.Range = 26
		light.Shadows = false
		light.Parent = bulb
		scene:_addDistrictPart(4, bulb)
	end

	-- Tunnel mouth at the far end of the platform.
	local rock = Color3.fromRGB(16, 18, 24)
	CutsceneSet.newPart(
		"TunnelMouthTop",
		Vector3.new(4, 20, 42),
		CutsceneSet.lc(150, 56, 0),
		rock,
		{ parent = scene.root }
	)
	for _, side in { -1, 1 } do
		CutsceneSet.newPart(
			"TunnelMouthSide",
			Vector3.new(4, 26, 12),
			CutsceneSet.lc(150, 40, side * 14.5),
			rock,
			{ parent = scene.root }
		)
	end
	CutsceneSet.newPart(
		"TunnelInside",
		Vector3.new(14, 12, 16),
		CutsceneSet.lc(158, 45, 0),
		Color3.fromRGB(2, 2, 4),
		{ material = Enum.Material.SmoothPlastic, parent = scene.root }
	)
end

function CutsceneSet.buildTrainExterior(scene: any)
	local model = Instance.new("Model")
	model.Name = "TrainExterior"
	model.Parent = scene.root
	scene.trainModel = model

	local bodyColor = Color3.fromRGB(34, 36, 44)
	local stripeColor = Color3.fromRGB(156, 88, 54)
	local windowColor = Color3.fromRGB(255, 226, 178)

	local function add(
		name: string,
		size: Vector3,
		x: number,
		y: number,
		z: number,
		color: Color3,
		material: Enum.Material?
	): Part
		local part =
			CutsceneSet.newPart(name, size, CutsceneSet.lc(x, y, z), color, { material = material, parent = model })
		-- Body panels get a wet clear coat sheen. Neon panes stay flat.
		if material == nil then
			part.Reflectance = 0.22
		end
		table.insert(scene.trainParts, { part = part, origin = part.CFrame })
		return part
	end

	local centers = { 13, -41, -95 } -- car A (hero), B, C
	for carIndex, xc in centers do
		add("CarRoof", Vector3.new(54, 0.8, 11.8), xc, 51.7, 0, bodyColor)
		add("CarUnder", Vector3.new(54, 1.2, 11.0), xc, 40.2, 0, Color3.fromRGB(18, 19, 24))
		for _, side in { -1, 1 } do
			add("CarStripe", Vector3.new(54, 1.1, 0.35), xc, 42.1, side * 5.72, stripeColor)
			add("CarUpper", Vector3.new(54, 2.0, 0.35), xc, 49.7, side * 5.72, bodyColor)
			add("CarLower", Vector3.new(54, 1.0, 0.35), xc, 40.9, side * 5.72, bodyColor)
			for _, offset in { -18, -6, 6, 18 } do
				local pane = add(
					"CarWindow",
					Vector3.new(8, 4.2, 0.12),
					xc + offset,
					45.3,
					side * 5.66,
					windowColor,
					Enum.Material.Neon
				)
				pane.Transparency = if carIndex == 1 then 0.18 else 0.35
			end
		end
		for _, offset in { -27, 27 } do
			add("CarEnd", Vector3.new(0.5, 9.6, 11.0), xc + offset, 45.8, 0, bodyColor)
		end
		for _, offset in { -17, 17 } do
			add("Bogie", Vector3.new(7, 1.8, 8.6), xc + offset, 38.8, 0, Color3.fromRGB(12, 13, 17))
		end
	end

	-- Nose of car A, at x = 40, facing +X.
	add("Nose", Vector3.new(4.6, 8.6, 10.4), 42.2, 44.6, 0, Color3.fromRGB(28, 30, 38))
	add("Windshield", Vector3.new(1.2, 2.6, 9.0), 44.2, 47.4, 0, Color3.fromRGB(150, 205, 255), Enum.Material.Neon)
	local head =
		add("Headlight", Vector3.new(0.4, 1.5, 3.6), 44.7, 42.8, 0, Color3.fromRGB(255, 240, 214), Enum.Material.Neon)
	local spot = Instance.new("SpotLight")
	spot.Face = Enum.NormalId.Right
	spot.Angle = 60
	spot.Range = 110
	spot.Brightness = 5
	spot.Color = Color3.fromRGB(255, 232, 196)
	spot.Shadows = false
	spot.Parent = head
	scene.headLight = spot

	local tail =
		add("TailLight", Vector3.new(0.4, 1.2, 2.6), -122.2, 43.2, 0, Color3.fromRGB(255, 70, 80), Enum.Material.Neon)
	tail.Transparency = 0.2
end

return CutsceneSet
