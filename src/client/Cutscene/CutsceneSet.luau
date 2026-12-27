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
	scene.waterPart = water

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
		table.insert(scene.stationLights, light)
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

-- ---------------------------------------------------------------- v3 outside world

local function rod(name: string, a: Vector3, b: Vector3, thick: number, color: Color3, opts: PartOptions): Part
	local mid = (a + b) * 0.5
	local length = (b - a).Magnitude
	return CutsceneSet.newPart(name, Vector3.new(thick, thick, length), CFrame.lookAt(mid, b), color, opts)
end

-- 7a. The quay street under the viaduct: wet road, six lamps far to near, three
-- crack pulses, fires and smoke starting, fallen slabs, rubble, a bent railing.
function CutsceneSet.buildStreet(scene: any)
	local model = Instance.new("Model")
	model.Name = "QuayStreet"
	model.Parent = scene.root
	scene.streetModel = model

	-- Wet asphalt and its sheen strip: the lower third of StreetsOut is reflection.
	CutsceneSet.newPart(
		"StreetAsphalt",
		Vector3.new(158, 0.12, 15),
		CutsceneSet.lc(108, 0.06, -15.5),
		Color3.fromRGB(13, 17, 27),
		{ material = Enum.Material.SmoothPlastic, reflectance = 0.7, parent = model }
	)
	for _, z in { -8.2, -22.8 } do
		CutsceneSet.newPart(
			"StreetKerb",
			Vector3.new(158, 0.34, 0.6),
			CutsceneSet.lc(108, 0.17, z),
			Color3.fromRGB(38, 42, 52),
			{ material = Enum.Material.Concrete, parent = model }
		)
	end
	for index = 0, 9 do
		CutsceneSet.newPart(
			"LaneDash",
			Vector3.new(4.2, 0.04, 0.34),
			CutsceneSet.lc(40 + index * 15, 0.125, -15.5),
			Color3.fromRGB(186, 176, 142),
			{ material = Enum.Material.SmoothPlastic, transparency = 0.32, parent = model }
		)
	end

	-- Railing along the harbour side of the street, a few posts bent by the quake.
	local railColor = Color3.fromRGB(34, 38, 48)
	for index = 0, 11 do
		local x = 40 + index * 12.4
		local lean = if index == 5 or index == 8 then 16 elseif index == 6 then 8 else 0
		CutsceneSet.newPart(
			"QuayRailPost",
			Vector3.new(0.34, 3.4, 0.34),
			CutsceneSet.lc(x, 1.7, -7.6) * CFrame.Angles(0, 0, math.rad(lean)),
			railColor,
			{ material = Enum.Material.Metal, parent = model }
		)
	end
	CutsceneSet.newPart(
		"QuayRailTop",
		Vector3.new(136, 0.28, 0.28),
		CutsceneSet.lc(108, 3.3, -7.6),
		railColor,
		{ material = Enum.Material.Metal, parent = model }
	)
	CutsceneSet.newPart(
		"QuayRailBent",
		Vector3.new(15, 0.24, 24),
		CutsceneSet.lc(105.5, 2.6, -6.6) * CFrame.Angles(math.rad(56), 0, math.rad(12)),
		railColor,
		{ material = Enum.Material.Metal, parent = model }
	)
	CutsceneSet.newPart(
		"QuayRailBent2",
		Vector3.new(11, 0.22, 18),
		CutsceneSet.lc(143, 2.3, -6.8) * CFrame.Angles(math.rad(-44), 0, math.rad(-9)),
		railColor,
		{ material = Enum.Material.Metal, parent = model }
	)
	CutsceneSet.newPart(
		"QuayRailLow",
		Vector3.new(136, 0.2, 0.2),
		CutsceneSet.lc(108, 1.7, -7.6),
		railColor,
		{ material = Enum.Material.Metal, parent = model }
	)

	-- Six street lamps on the city side. Far dies first, near dies last. The near
	-- lamp is the last gold light in the frame.
	local lampWarm = Color3.fromRGB(255, 206, 140)
	local lampCold = Color3.fromRGB(186, 220, 255)
	local lampLit = Color3.fromRGB(255, 230, 190)
	scene.streetLamps = {}
	for index = 1, CutsceneData.Tuning.StreetsLamps do
		local x = 64 + (index - 1) * 16
		CutsceneSet.newPart(
			"StreetLampPost",
			Vector3.new(0.34, 8.6, 0.34),
			CutsceneSet.lc(x, 4.4, -22.4),
			Color3.fromRGB(26, 29, 38),
			{ material = Enum.Material.Metal, parent = model }
		)
		CutsceneSet.newPart(
			"StreetLampArm",
			Vector3.new(2.8, 0.22, 0.22),
			CutsceneSet.lc(x, 8.66, -21.3),
			Color3.fromRGB(26, 29, 38),
			{ material = Enum.Material.Metal, parent = model }
		)
		CutsceneSet.newPart(
			"StreetLampCap",
			Vector3.new(1.5, 0.3, 0.8),
			CutsceneSet.lc(x, 8.62, -20.1),
			Color3.fromRGB(22, 24, 32),
			{ material = Enum.Material.Metal, parent = model }
		)
		local gold = index == 1
		local bulb = CutsceneSet.newPart(
			"StreetLampBulb",
			Vector3.new(1.1, 0.22, 0.55),
			CutsceneSet.lc(x, 8.44, -20.1),
			if gold then lampWarm else lampCold,
			{ material = Enum.Material.Neon, parent = model }
		)
		local light: PointLight? = nil
		local brightness = if gold then 2.2 else 1.7
		if index == 1 or index == 3 or index == 5 then
			local point = Instance.new("PointLight")
			point.Color = if gold then lampWarm else lampCold
			-- Off until StreetsOut turns the street on, so earlier shots stay in budget.
			point.Brightness = 0
			point.Range = if gold then 26 else 20
			point.Shadows = false
			point.Parent = bulb
			light = point
		end
		table.insert(scene.streetLamps, {
			bulb = bulb,
			light = light,
			on = true,
			litColor = if gold then lampWarm else lampCold,
			brightness = brightness,
		})
	end
	local _ = lampLit

	-- Drain covers, three crack pulses. Each pulse is five thin Neon seams that
	-- race out from a drain and branch at 45 degrees, then go dark.
	local crackColor = Color3.fromRGB(176, 236, 255)
	scene.crackGroups = {}
	local drains = { { 66, -15.5 }, { 92, -17.2 }, { 118, -13.6 } }
	for _, drain in drains do
		local ox, oz = drain[1], drain[2]
		CutsceneSet.newPart(
			"DrainCover",
			Vector3.new(1.7, 0.08, 1.7),
			CutsceneSet.lc(ox, 0.13, oz),
			Color3.fromRGB(30, 32, 40),
			{ material = Enum.Material.Metal, parent = model }
		)
	end
	local seamSpecs = {
		{ 3.0, -1.2, 6.2, 20 },
		{ 8.0, -3.4, 6.0, 45 },
		{ 4.4, 1.0, 4.4, -48 },
		{ 10.9, -6.7, 5.2, 4 },
		{ 6.6, -5.6, 3.8, -32 },
	}
	for groupIndex, drain in drains do
		local ox, oz = drain[1], drain[2]
		local parts: { Part } = {}
		for _, spec in seamSpecs do
			local seam = CutsceneSet.newPart(
				"CrackSeam",
				Vector3.new(spec[3], 0.05, 0.28),
				CutsceneSet.lc(ox + spec[1], 0.135, oz + spec[2]) * CFrame.Angles(0, math.rad(spec[4]), 0),
				crackColor,
				{ material = Enum.Material.Neon, transparency = 1, parent = model }
			)
			table.insert(parts, seam)
		end
		scene.crackGroups[groupIndex] = { parts = parts, shownAt = -1 }
	end

	-- Broken road slabs lifted by the cracks, and rubble under the dead lamps.
	local slabColor = Color3.fromRGB(24, 28, 38)
	for index = 1, 6 do
		local x = 60 + index * 11.5 + (CutsceneSet.rand() - 0.5) * 4
		local z = -15.5 + (CutsceneSet.rand() - 0.5) * 7
		local tilt = (CutsceneSet.rand() - 0.5) * 0.34
		CutsceneSet.newPart(
			"BrokenSlab" .. index,
			Vector3.new(3.6 + CutsceneSet.rand() * 2, 0.32, 3.0 + CutsceneSet.rand() * 1.6),
			CutsceneSet.lc(x, 0.28 + CutsceneSet.rand() * 0.25, z)
				* CFrame.Angles(tilt, CutsceneSet.rand() * 2, tilt * 0.7),
			slabColor,
			{ material = Enum.Material.Concrete, parent = model }
		)
	end
	for index = 1, 12 do
		local s = 0.5 + CutsceneSet.rand() * 1.1
		CutsceneSet.newPart(
			"Rubble" .. index,
			Vector3.new(s, s * 0.7, s * 1.2),
			CutsceneSet.lc(70 + CutsceneSet.rand() * 70, 0.2 + s * 0.25, -13 + CutsceneSet.rand() * 9)
				* CFrame.Angles(CutsceneSet.rand() * 2, CutsceneSet.rand() * 3, CutsceneSet.rand() * 2),
			Color3.fromRGB(20, 23, 32),
			{ material = Enum.Material.Concrete, parent = model }
		)
	end

	-- Fires start: two ember beds with one shared fire plume and one smoke plume.
	local emberColor = Color3.fromRGB(255, 132, 48)
	for _, spot in { { 86, -19.4 }, { 122, -12.6 } } do
		CutsceneSet.newPart(
			"EmberBed",
			Vector3.new(1.6, 0.3, 1.3),
			CutsceneSet.lc(spot[1], 0.34, spot[2]),
			emberColor,
			{ material = Enum.Material.Neon, transparency = 1, parent = model }
		)
	end
	for _, part in model:GetChildren() do
		if part.Name == "EmberBed" then
			table.insert(scene.streetEmbers, part)
		end
	end
	local fireRig = CutsceneSet.newPart(
		"StreetFireRig",
		Vector3.new(0.2, 0.2, 0.2),
		CutsceneSet.lc(86, 1.0, -19.4),
		Color3.new(0, 0, 0),
		{ transparency = 1, parent = model }
	)
	local fireAttach = Instance.new("Attachment")
	fireAttach.Position = Vector3.new(0, 0.3, 0)
	fireAttach.Parent = fireRig
	local fire = Instance.new("ParticleEmitter")
	fire.Name = "StreetFire"
	fire.Enabled = false
	fire.Rate = 22
	fire.Lifetime = NumberRange.new(0.45, 0.8)
	fire.Speed = NumberRange.new(5, 9)
	fire.SpreadAngle = Vector2.new(12, 12)
	fire.EmissionDirection = Enum.NormalId.Top
	fire.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.6), NumberSequenceKeypoint.new(1, 0.4) })
	fire.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	fire.Color = ColorSequence.new(Color3.fromRGB(255, 150, 60), Color3.fromRGB(255, 232, 150))
	fire.LightEmission = 1
	fire.LightInfluence = 0
	fire.Parent = fireAttach
	scene.streetFire = fire
	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "StreetSmoke"
	smoke.Enabled = false
	smoke.Rate = 9
	smoke.Lifetime = NumberRange.new(2.0, 3.2)
	smoke.Speed = NumberRange.new(5, 8)
	smoke.SpreadAngle = Vector2.new(10, 10)
	smoke.EmissionDirection = Enum.NormalId.Top
	smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.2), NumberSequenceKeypoint.new(1, 8.5) })
	smoke.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.55),
		NumberSequenceKeypoint.new(0.5, 0.74),
		NumberSequenceKeypoint.new(1, 1),
	})
	smoke.Color = ColorSequence.new(Color3.fromRGB(26, 30, 42), Color3.fromRGB(48, 54, 70))
	smoke.LightEmission = 0.1
	smoke.LightInfluence = 0.5
	smoke.Parent = fireAttach
	scene.streetSmoke = smoke
	local fireLight = Instance.new("PointLight")
	fireLight.Color = Color3.fromRGB(255, 140, 60)
	fireLight.Brightness = 0
	fireLight.Range = 22
	fireLight.Shadows = false
	fireLight.Parent = fireRig
	scene.streetFireLight = fireLight
end

-- 7b. The harbour bridge: deck, trusses, two pylons and fan cables, gold deck lamps.
function CutsceneSet.buildHarbourBridge(scene: any)
	local model = Instance.new("Model")
	model.Name = "HarbourBridge"
	model.Parent = scene.root
	local steel = Color3.fromRGB(26, 30, 42)
	local trim = Color3.fromRGB(44, 50, 66)

	CutsceneSet.newPart(
		"BridgeDeck",
		Vector3.new(112, 1.3, 16),
		CutsceneSet.lc(72, 13.6, 80),
		Color3.fromRGB(24, 28, 40),
		{ material = Enum.Material.Concrete, reflectance = 0.3, parent = model }
	)
	CutsceneSet.newPart(
		"BridgeDeckSheen",
		Vector3.new(110, 0.08, 13),
		CutsceneSet.lc(72, 14.28, 80),
		Color3.fromRGB(40, 58, 92),
		{ material = Enum.Material.SmoothPlastic, reflectance = 0.9, transparency = 0.42, parent = model }
	)
	for _, z in { 88, 72 } do
		local near = if z == 72 then 1 else -1
		CutsceneSet.newPart(
			"BridgeRail",
			Vector3.new(112, 0.5, 0.3),
			CutsceneSet.lc(72, 15.0, z - near * 0.3),
			trim,
			{ material = Enum.Material.Metal, parent = model }
		)
		-- Truss: top chord, nine posts and eight diagonals per side.
		CutsceneSet.newPart(
			"BridgeTrussTop",
			Vector3.new(112, 0.8, 0.8),
			CutsceneSet.lc(72, 21.0, z),
			steel,
			{ material = Enum.Material.Metal, parent = model }
		)
		for index = 0, 8 do
			local x = 16 + index * 14
			CutsceneSet.newPart(
				"BridgeTrussPost",
				Vector3.new(0.7, 6.8, 0.7),
				CutsceneSet.lc(x, 17.7, z),
				steel,
				{ material = Enum.Material.Metal, parent = model }
			)
			if index < 8 then
				local angle = if index % 2 == 0 then 28 else -28
				CutsceneSet.newPart(
					"BridgeTrussBrace",
					Vector3.new(15.6, 0.45, 0.45),
					CutsceneSet.lc(x + 7, 17.7, z) * CFrame.Angles(0, 0, math.rad(angle)),
					trim,
					{ material = Enum.Material.Metal, parent = model }
				)
			end
		end
	end

	-- Two pylons with cross beams, lamps and fan cables down to the deck.
	scene.bridgeLights = {}
	for _, px in { 72 } do
		for _, z in { 74.6, 85.4 } do
			CutsceneSet.newPart(
				"PylonLeg",
				Vector3.new(2.4, 40, 2.4),
				CutsceneSet.lc(px, 19, z),
				Color3.fromRGB(20, 24, 34),
				{ material = Enum.Material.Concrete, parent = model }
			)
		end
		for _, y in { 27, 35.5, 39 } do
			CutsceneSet.newPart(
				"PylonBeam",
				Vector3.new(2.0, 1.3, 13),
				CutsceneSet.lc(px, y, 80),
				Color3.fromRGB(24, 28, 40),
				{ material = Enum.Material.Concrete, parent = model }
			)
		end
		local bulb = CutsceneSet.newPart(
			"PylonLamp",
			Vector3.new(1.2, 1.2, 1.2),
			CutsceneSet.lc(px, 41.2, 80),
			Color3.fromRGB(196, 228, 255),
			{ material = Enum.Material.Neon, shape = Enum.PartType.Ball, parent = model }
		)
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(170, 210, 255)
		light.Brightness = 0
		light.Range = 46
		light.Shadows = false
		light.Parent = bulb
		table.insert(scene.bridgeLights, { light = light, brightness = 1.6 })

		for _, side in { -1, 1 } do
			local zEdge = if side == -1 then 74.6 else 85.4
			for _, reach in { 10, 20, 30, 42 } do
				for _, dir in { -1, 1 } do
					local top = CutsceneSet.world(px, 38.4, zEdge)
					local foot = CutsceneSet.world(px + dir * reach, 14.6, zEdge)
					rod("BridgeCable", top, foot, 0.2, Color3.fromRGB(58, 66, 86), {
						material = Enum.Material.Metal,
						parent = model,
					})
				end
			end
		end
	end

	-- Gold deck lamps: the only warm light on the bridge.
	for _, lx in { 34, 72, 110 } do
		for _, lz in { 72.6 } do
			CutsceneSet.newPart(
				"BridgeLampPost",
				Vector3.new(0.28, 5.2, 0.28),
				CutsceneSet.lc(lx, 17.0, lz),
				steel,
				{ material = Enum.Material.Metal, parent = model }
			)
			CutsceneSet.newPart(
				"BridgeLampBulb",
				Vector3.new(0.8, 0.8, 0.8),
				CutsceneSet.lc(lx, 19.9, lz),
				if lx == 72 then GOLD else Color3.fromRGB(190, 220, 255),
				{ material = Enum.Material.Neon, shape = Enum.PartType.Ball, parent = model }
			)
		end
	end
	scene.bridgeModel = model
end

-- 7b. The giant: a near black shark headed shape behind the bridge, too many
-- eyes, backlit by a pale haze band. Parts are built in world space and the
-- whole model is lowered under the water until GiantRise.
function CutsceneSet.buildGiant(scene: any)
	local bodyColor = Color3.fromRGB(5, 7, 13)
	local farColor = Color3.fromRGB(10, 14, 24)
	local PX, PY, PZ = 56, -1, 152
	local function g(x: number, y: number, z: number): CFrame
		return CutsceneSet.lc(PX + x, PY + y, PZ + z)
	end

	local model = Instance.new("Model")
	model.Name = "Giant"
	model.Parent = scene.root

	local root = CutsceneSet.newPart(
		"GiantRoot",
		Vector3.new(0.4, 0.4, 0.4),
		g(0, 0, 0),
		bodyColor,
		{ transparency = 1, parent = model }
	)
	model.PrimaryPart = root

	local function body(name: string, size: Vector3, cf: CFrame, color: Color3?)
		return CutsceneSet.newPart(name, size, cf, color or bodyColor, { parent = model })
	end
	-- Lower body, narrow torso, swept shoulders and long arm fins.
	body("GiantHip", Vector3.new(50, 26, 34), g(0, 10, 2))
	body("GiantTorso", Vector3.new(38, 66, 28), g(0, 38, 2))
	body("GiantChest", Vector3.new(32, 22, 26), g(0, 66, -2), farColor)
	body("GiantShoulderL", Vector3.new(22, 22, 26), g(-26, 62, 2) * CFrame.Angles(0, 0, math.rad(-24)))
	body("GiantShoulderR", Vector3.new(22, 22, 26), g(26, 62, 2) * CFrame.Angles(0, 0, math.rad(24)))
	body("GiantArmL", Vector3.new(11, 60, 15), g(-33, 44, 4) * CFrame.Angles(0, 0, math.rad(-28)), farColor)
	body("GiantArmR", Vector3.new(11, 60, 15), g(33, 44, 4) * CFrame.Angles(0, 0, math.rad(28)), farColor)
	body("GiantArmTipL", Vector3.new(7, 30, 10), g(-52, 70, 4) * CFrame.Angles(0, 0, math.rad(-52)), farColor)
	body("GiantArmTipR", Vector3.new(7, 30, 10), g(52, 70, 4) * CFrame.Angles(0, 0, math.rad(52)), farColor)
	body("GiantSpine", Vector3.new(11, 52, 14), g(0, 76, 18) * CFrame.Angles(math.rad(-16), 0, 0), farColor)
	body("GiantDorsalFin", Vector3.new(6, 50, 24), g(0, 104, 30) * CFrame.Angles(math.rad(28), 0, 0), farColor)
	body("GiantDorsalFin2", Vector3.new(5, 30, 16), g(0, 80, 36) * CFrame.Angles(math.rad(42), 0, 0), bodyColor)
	body("GiantNeck", Vector3.new(16, 34, 18), g(0, 86, 6) * CFrame.Angles(math.rad(-12), 0, 0))

	-- Head in its own model so it can turn about the neck. Flat face plate so
	-- the eyes sit on the surface and stick out toward the camera.
	local head = Instance.new("Model")
	head.Name = "GiantHead"
	head.Parent = model
	local HX, HY, HZ = 0, 104, 2
	local headRoot = CutsceneSet.newPart(
		"GiantHeadRoot",
		Vector3.new(0.4, 0.4, 0.4),
		g(HX, HY, HZ),
		bodyColor,
		{ transparency = 1, parent = head }
	)
	head.PrimaryPart = headRoot
	local function hd(name: string, size: Vector3, dx: number, dy: number, dz: number, cf: CFrame?, color: Color3?)
		local base = g(HX + dx, HY + dy, HZ + dz)
		if cf then
			base = base * cf
		end
		return CutsceneSet.newPart(name, size, base, color or bodyColor, { parent = head })
	end
	hd("GiantSkull", Vector3.new(23, 18, 22), 0, 0, 1)
	hd("GiantSnout", Vector3.new(12, 8, 14), 0, -5, -16, CFrame.Angles(math.rad(-8), 0, 0))
	hd("GiantJaw", Vector3.new(10, 4, 12), 0, -10.4, -13)
	hd("GiantBrow", Vector3.new(26, 4, 10), 0, 9.0, -4, CFrame.Angles(math.rad(12), 0, 0), farColor)
	hd("GiantHeadFin", Vector3.new(5, 34, 14), 0, 20, 10, CFrame.Angles(math.rad(24), 0, 0), farColor)
	hd("GiantCheekL", Vector3.new(4.5, 20, 12), -13.4, -3, 3, CFrame.Angles(0, 0, math.rad(20)), farColor)
	hd("GiantCheekR", Vector3.new(4.5, 20, 12), 13.4, -3, 3, CFrame.Angles(0, 0, math.rad(-20)), farColor)

	-- Too many eyes. Cold white and gold, scattered in pairs across the face.
	-- Every eye stands proud of the skull front (z -10) or the snout front (z -23).
	local eyeSpecs = {
		{ -5.6, 2.4, -10.8, 3.0, 0 },
		{ 5.6, 2.4, -10.8, 3.0, 0 },
		{ -2.6, 6.0, -10.6, 1.7, 1 },
		{ 2.6, 6.0, -10.6, 1.7, 1 },
		{ -3.6, -2.2, -10.8, 1.9, 0 },
		{ 3.6, -2.2, -10.8, 1.9, 0 },
		{ -9.4, 4.0, -10.2, 1.4, 1 },
		{ 9.4, 4.0, -10.2, 1.4, 1 },
		{ -8.8, -2.6, -10.2, 1.2, 0 },
		{ 8.8, -2.6, -10.2, 1.2, 0 },
		{ -2.4, -5.8, -23.6, 1.3, 1 },
		{ 2.4, -5.8, -23.6, 1.3, 1 },
		{ -5.4, -4.6, -22.4, 1.0, 0 },
		{ 5.4, -4.6, -22.4, 1.0, 0 },
		{ 0.0, 8.4, -9.4, 1.3, 1 },
		{ -7.6, 7.4, -9.6, 1.0, 0 },
		{ 7.6, 7.4, -9.6, 1.0, 0 },
	}
	local cold = Color3.fromRGB(214, 238, 255)
	local warm = Color3.fromRGB(255, 212, 132)
	scene.giantEyes = {}
	for index, spec in eyeSpecs do
		local eye = CutsceneSet.newPart(
			"GiantEye" .. index,
			Vector3.new(spec[4], spec[4], spec[4]),
			g(HX + spec[1], HY + spec[2], HZ + spec[3]),
			if spec[5] == 1 then warm else cold,
			{ material = Enum.Material.Neon, shape = Enum.PartType.Ball, transparency = 1, parent = head }
		)
		table.insert(scene.giantEyes, { part = eye, size = spec[4], delay = (index - 1) * 0.07 })
	end

	-- Backlight: two soft pale discs behind the giant (round edges, no slabs) and
	-- a thin horizon glow line on the water.
	CutsceneSet.newPart(
		"GiantHalo",
		Vector3.new(1.2, 150, 150),
		CutsceneSet.lc(PX, 66, 182) * CFrame.Angles(0, math.rad(90), 0),
		Color3.fromRGB(70, 106, 164),
		{ material = Enum.Material.Neon, shape = Enum.PartType.Cylinder, transparency = 0.9, parent = scene.root }
	)
	CutsceneSet.newPart(
		"GiantHaloCore",
		Vector3.new(1.2, 76, 76),
		CutsceneSet.lc(PX, 58, 180) * CFrame.Angles(0, math.rad(90), 0),
		Color3.fromRGB(112, 162, 224),
		{ material = Enum.Material.Neon, shape = Enum.PartType.Cylinder, transparency = 0.93, parent = scene.root }
	)
	CutsceneSet.newPart(
		"GiantWaterGlow",
		Vector3.new(140, 1.4, 0.5),
		CutsceneSet.lc(PX, 1.4, 172),
		Color3.fromRGB(88, 128, 188),
		{ material = Enum.Material.Neon, transparency = 0.88, parent = scene.root }
	)

	scene.giant = model
	scene.giantHead = head
	scene.giantBase = CFrame.new(CutsceneSet.world(PX, PY, PZ))
	scene.giantDrop = -74
	scene.giantDropNow = -74
	scene.giantRiseAt = -1
	scene.giantTurnAt = -1
	scene.giantYaw = 0
	model:PivotTo(scene.giantBase * CFrame.new(0, scene.giantDrop, 0))
	head:PivotTo(model:GetPivot() * CFrame.new(HX, HY, HZ))
end

-- 7c / 7d. Shark fin and wake ring in the water, water reflection glints, the
-- night dome (stars, nebula bands, a gold constellation), two shooting stars.
function CutsceneSet.buildNightSea(scene: any)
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
		for col = 0, 6 do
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
	for index = 1, 56 do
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

return CutsceneSet
