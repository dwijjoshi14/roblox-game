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

-- Clone a baked Blender mesh (MeshPart + SurfaceAppearance) from
-- ReplicatedStorage.Assets when its MeshId matches CutsceneData.AssetIds.
-- Scripts cannot write MeshId at run time, so the mesh comes from the committed
-- rbxmx template. Returns nil when the slot is empty, and the caller keeps its
-- part fallback.
function CutsceneSet.assetMesh(folderName: string, meshId: string): MeshPart?
	if meshId == "" then
		return nil
	end
	local assets = game:GetService("ReplicatedStorage"):FindFirstChild("Assets")
	local folder = if assets then assets:FindFirstChild(folderName) else nil
	local template = if folder then folder:FindFirstChildWhichIsA("MeshPart", true) else nil
	if template == nil or template.MeshId ~= meshId then
		return nil
	end
	local placed = template:Clone()
	placed.Anchored = true
	placed.CanCollide = false
	placed.CastShadow = false
	return placed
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
		{ material = Enum.Material.Concrete, reflectance = 0.12, parent = scene.root }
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
	local towers: { { x: number, z: number, w: number, d: number, h: number, district: number } } = {}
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
			table.insert(towers, { x = x, z = z, w = width, d = depth, h = height, district = district })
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

	-- v8 dressing: window grids with warm lit rooms, rooftop clutter, antenna
	-- masts with red beacons, and a clock tower with the baked Blender top.
	local warmLit = Color3.fromRGB(255, 198, 112)
	local coolLit = Color3.fromRGB(170, 214, 255)
	for index, t in towers do
		local faceZ = t.z + t.d / 2 + 0.2
		local rows = 2 + (index % 2)
		for c = 1, 2 do
			local wx = t.x + (c - 1.5) * (t.w * 0.4)
			for r = 1, rows do
				if CutsceneSet.rand() > 0.4 then
					local wy = 6 + (t.h - 12) * (r / (rows + 0.6))
					local lit = if CutsceneSet.rand() > 0.3 then warmLit else coolLit
					local pane = CutsceneSet.newPart(
						"WindowGrid",
						Vector3.new(t.w * 0.22, 1.6, 0.25),
						CutsceneSet.lc(wx, wy, faceZ),
						lit,
						{ material = Enum.Material.Neon, transparency = 0.22, parent = scene.root }
					)
					scene:_addDistrictPart(t.district, pane)
				end
			end
		end
		local clutter = CutsceneSet.newPart(
			"RoofClutter",
			Vector3.new(4 + CutsceneSet.rand() * 5, 3 + CutsceneSet.rand() * 3, 4 + CutsceneSet.rand() * 4),
			CutsceneSet.lc(t.x + (CutsceneSet.rand() - 0.5) * t.w * 0.5, t.h + 1.5, t.z),
			Color3.fromRGB(16, 18, 24),
			{ parent = scene.root }
		)
		scene:_addDistrictPart(t.district, clutter)
		if index % 2 == 0 then
			local mastH = 10 + CutsceneSet.rand() * 12
			CutsceneSet.newPart(
				"AntennaMast",
				Vector3.new(0.5, mastH, 0.5),
				CutsceneSet.lc(t.x, t.h + mastH / 2, t.z + 2),
				Color3.fromRGB(18, 20, 28),
				{ parent = scene.root }
			)
			local beacon = CutsceneSet.newPart(
				"AntennaBeacon",
				Vector3.new(0.9, 0.9, 0.9),
				CutsceneSet.lc(t.x, t.h + mastH, t.z + 2),
				Color3.fromRGB(255, 74, 74),
				{ material = Enum.Material.Neon, parent = scene.root }
			)
			scene:_addDistrictPart(t.district, beacon)
		end
	end

	-- Clock tower: part shaft on the harbour front, baked Blender top on it.
	local towerX, towerZ, towerH = -36, -54, 52
	CutsceneSet.newPart(
		"ClockTowerShaft",
		Vector3.new(14, towerH, 14),
		CutsceneSet.lc(towerX, towerH / 2, towerZ),
		Color3.fromRGB(26, 28, 38),
		{ material = Enum.Material.SmoothPlastic, parent = scene.root }
	)
	local towerTop = CutsceneSet.assetMesh("ClockTowerTop", CutsceneData.AssetIds.ClockTowerTop)
	if towerTop then
		towerTop.Name = "ClockTowerTopMesh"
		towerTop.Parent = scene.root
		towerTop.CFrame = CutsceneSet.lc(towerX, towerH, towerZ)
	end

	-- Tower crane near the waterfront: mast, jib, counter jib, tie rods and hook.
	local craneX, craneZ, craneH = 22, -34, 46
	local craneDark = Color3.fromRGB(20, 23, 31)
	CutsceneSet.newPart(
		"TowerCraneMast",
		Vector3.new(2.2, craneH, 2.2),
		CutsceneSet.lc(craneX, craneH / 2, craneZ),
		craneDark,
		{ parent = scene.root }
	)
	CutsceneSet.newPart(
		"TowerCraneJib",
		Vector3.new(52, 1.4, 1.4),
		CutsceneSet.lc(craneX - 18, craneH, craneZ),
		craneDark,
		{ parent = scene.root }
	)
	CutsceneSet.newPart(
		"TowerCraneCounter",
		Vector3.new(14, 1.6, 1.8),
		CutsceneSet.lc(craneX + 8, craneH, craneZ),
		craneDark,
		{ parent = scene.root }
	)
	CutsceneSet.newPart(
		"TowerCraneCab",
		Vector3.new(4, 3.4, 4),
		CutsceneSet.lc(craneX, craneH - 2.4, craneZ),
		Color3.fromRGB(30, 32, 42),
		{ parent = scene.root }
	)
	local craneTip = CutsceneSet.lc(craneX - 41, craneH, craneZ).Position
	local craneApex = CutsceneSet.lc(craneX, craneH + 9, craneZ).Position
	local function craneRod(name: string, a: Vector3, b: Vector3, thick: number)
		local mid = (a + b) * 0.5
		CutsceneSet.newPart(
			name,
			Vector3.new(thick, thick, (b - a).Magnitude),
			CFrame.lookAt(mid, b),
			craneDark,
			{ parent = scene.root }
		)
	end
	craneRod("TowerCraneTieA", craneApex, craneTip, 0.5)
	craneRod("TowerCraneTieB", craneApex, CutsceneSet.lc(craneX + 14, craneH, craneZ).Position, 0.5)
	craneRod(
		"TowerCraneCable",
		CutsceneSet.lc(craneX - 30, craneH, craneZ).Position,
		CutsceneSet.lc(craneX - 30, craneH - 26, craneZ).Position,
		0.3
	)
	CutsceneSet.newPart(
		"TowerCraneHook",
		Vector3.new(1.6, 1.6, 1.6),
		CutsceneSet.lc(craneX - 30, craneH - 27, craneZ),
		Color3.fromRGB(34, 38, 48),
		{ parent = scene.root }
	)
	local craneBeacon = CutsceneSet.newPart(
		"TowerCraneBeacon",
		Vector3.new(1.1, 1.1, 1.1),
		CutsceneSet.lc(craneX, craneH + 9.6, craneZ),
		Color3.fromRGB(255, 82, 70),
		{ material = Enum.Material.Neon, parent = scene.root }
	)
	scene:_addDistrictPart(3, craneBeacon)

	-- Nebula band and a constellation line behind the far skyline. The night
	-- dome in buildNightSea belongs to the giant shots; this one backs the city.
	for band = 1, 3 do
		local neb = CutsceneSet.newPart(
			"SkyNebula",
			Vector3.new(520, 9 + band * 4, 0.4),
			CutsceneSet.lc(-160 + band * 30, 150 + band * 32, -430 - band * 8)
				* CFrame.Angles(0, 0, math.rad(-9 + band * 5)),
			Color3.fromRGB(54 + band * 10, 66 + band * 6, 128 + band * 12),
			{ material = Enum.Material.Neon, transparency = 0.88, parent = scene.root }
		)
		scene:_addDistrictPart(2, neb)
		if band == 1 then
			neb:SetAttribute("Nebula", true)
		end
	end
	local starPts = { { -300, 168 }, { -250, 190 }, { -196, 176 }, { -150, 210 }, { -96, 190 }, { -40, 214 } }
	for i, p in starPts do
		local star = CutsceneSet.newPart(
			"SkyStar",
			Vector3.new(2.4, 2.4, 2.4),
			CutsceneSet.lc(p[1], p[2], -412),
			Color3.fromRGB(214, 226, 255),
			{ material = Enum.Material.Neon, parent = scene.root }
		)
		scene:_addDistrictPart(2, star)
		if i > 1 then
			local prev = starPts[i - 1]
			local a = CutsceneSet.lc(prev[1], prev[2], -412).Position
			local b = CutsceneSet.lc(p[1], p[2], -412).Position
			local line = CutsceneSet.newPart(
				"SkyConstellation",
				Vector3.new(0.35, 0.35, (b - a).Magnitude),
				CFrame.lookAt((a + b) * 0.5, b),
				Color3.fromRGB(150, 176, 232),
				{ material = Enum.Material.Neon, transparency = 0.25, parent = scene.root }
			)
			scene:_addDistrictPart(2, line)
		end
	end

	-- Kept in a list so the scene can show the city sky band in the City shot only.
	scene.citySky = {}
	for _, d in scene.root:GetChildren() do
		if d.Name == "SkyNebula" or d.Name == "SkyStar" or d.Name == "SkyConstellation" then
			d:SetAttribute("BaseAlpha", d.Transparency)
			table.insert(scene.citySky, d)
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

	-- Two platform lamps with a warm pool of light. The baked Blender lamp
	-- (Mrd_PlatformLamp) replaces the post when its id is set; its lantern
	-- hangs 4.1 studs out from the post along +Z.
	for _, x in { 70, 104 } do
		local lampMesh = CutsceneSet.assetMesh("PlatformLamp", CutsceneData.AssetIds.PlatformLamp)
		local bulbY, bulbZ = 48.0, -12.6
		if lampMesh then
			lampMesh.Name = "LampMesh"
			lampMesh.Parent = scene.root
			lampMesh.CFrame = CutsceneSet.lc(x, 40, -13.6)
			bulbY, bulbZ = 47.6, -9.5
		else
			CutsceneSet.newPart(
				"LampPost",
				Vector3.new(0.35, 8, 0.35),
				CutsceneSet.lc(x, 44, -13.6),
				Color3.fromRGB(30, 32, 40),
				{ material = Enum.Material.Metal, parent = scene.root }
			)
		end
		local bulb = CutsceneSet.newPart(
			"LampBulb",
			Vector3.new(1.6, 0.35, 0.8),
			CutsceneSet.lc(x, bulbY, bulbZ),
			Color3.fromRGB(255, 214, 160),
			{ material = Enum.Material.Neon, parent = scene.root }
		)
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 206, 150)
		light.Brightness = 1.35
		light.Range = 24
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
	local windowColor = Color3.fromRGB(168, 126, 82)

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
	scene.titlePanes = {}
	-- Title shot: every hero-car window on the camera side gets a lit carriage
	-- interior instead of a flat amber slab. A warm three-step glow card sits
	-- behind the glass, dark seat and pole silhouettes sit in front of the glow,
	-- and two grime bands sit on the glass itself. Hidden outside Title.
	local function paneDressing(px: number)
		local function piece(
			name: string,
			size: Vector3,
			x: number,
			y: number,
			z: number,
			color: Color3,
			transparency: number,
			material: Enum.Material
		)
			local part = CutsceneSet.newPart(name, size, CutsceneSet.lc(x, y, z), color, {
				material = material,
				parent = model,
				transparency = transparency,
			})
			part:SetAttribute("BaseAlpha", transparency)
			table.insert(scene.titlePanes, part)
			return part
		end
		-- Warm inner glow, top brighter than bottom.
		piece(
			"TitleGlowTop",
			Vector3.new(7.5, 1.5, 0.05),
			px,
			46.45,
			5.85,
			Color3.fromRGB(226, 170, 98),
			0,
			Enum.Material.Neon
		)
		piece(
			"TitleGlowMid",
			Vector3.new(7.5, 1.5, 0.05),
			px,
			45.05,
			5.85,
			Color3.fromRGB(170, 104, 54),
			0,
			Enum.Material.Neon
		)
		piece(
			"TitleGlowLow",
			Vector3.new(7.5, 1.4, 0.05),
			px,
			43.75,
			5.85,
			Color3.fromRGB(82, 48, 24),
			0,
			Enum.Material.Neon
		)
		-- Carriage interior silhouette: two seat backs with head rests and a pole.
		piece(
			"TitleSeatL",
			Vector3.new(2.1, 1.7, 0.06),
			px - 1.9,
			44.35,
			5.56,
			Color3.fromRGB(14, 10, 8),
			0,
			Enum.Material.SmoothPlastic
		)
		piece(
			"TitleHeadL",
			Vector3.new(0.95, 0.55, 0.06),
			px - 1.9,
			45.45,
			5.56,
			Color3.fromRGB(14, 10, 8),
			0,
			Enum.Material.SmoothPlastic
		)
		piece(
			"TitleSeatR",
			Vector3.new(2.1, 1.7, 0.06),
			px + 1.9,
			44.35,
			5.56,
			Color3.fromRGB(14, 10, 8),
			0,
			Enum.Material.SmoothPlastic
		)
		piece(
			"TitleHeadR",
			Vector3.new(0.95, 0.55, 0.06),
			px + 1.9,
			45.45,
			5.56,
			Color3.fromRGB(14, 10, 8),
			0,
			Enum.Material.SmoothPlastic
		)
		piece(
			"TitlePole",
			Vector3.new(0.08, 3.9, 0.06),
			px + 0.1,
			45.2,
			5.58,
			Color3.fromRGB(12, 9, 8),
			0,
			Enum.Material.SmoothPlastic
		)
		-- Grime settled at the top and bottom of the glass.
		piece(
			"TitleGrimeTop",
			Vector3.new(7.8, 0.5, 0.02),
			px,
			47.1,
			5.62,
			Color3.fromRGB(30, 22, 14),
			0.35,
			Enum.Material.SmoothPlastic
		)
		piece(
			"TitleGrimeLow",
			Vector3.new(7.8, 0.3, 0.02),
			px,
			43.5,
			5.62,
			Color3.fromRGB(34, 26, 18),
			0.5,
			Enum.Material.SmoothPlastic
		)
	end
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
				pane.Transparency = if carIndex == 1 then 0.34 else 0.46
				if carIndex == 1 and side == 1 then
					paneDressing(xc + offset)
				end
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
	local shield =
		add("Windshield", Vector3.new(1.2, 2.6, 9.0), 44.2, 47.4, 0, Color3.fromRGB(84, 128, 170), Enum.Material.Neon)
	shield.Transparency = 0.35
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

	-- v8 baked hero car (Mrd_TrainCarriage): cut-out windows, raised frames,
	-- roof vents and the door frame in one mesh with normal and roughness maps.
	-- The parts above stay as the fallback and the amber panes show through.
	local carMesh = CutsceneSet.assetMesh("TrainCarriage", CutsceneData.AssetIds.TrainCarriage)
	if carMesh then
		carMesh.Name = "TrainCarriageMesh"
		carMesh.Parent = model
		carMesh.CFrame = CutsceneSet.lc(13, 40.9, 0)
		table.insert(scene.trainParts, { part = carMesh, origin = carMesh.CFrame })
		scene.trainCarriageMesh = carMesh
	end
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
	for index = 0, 7 do
		CutsceneSet.newPart(
			"LaneDash",
			Vector3.new(4.2, 0.04, 0.34),
			CutsceneSet.lc(44 + index * 18.5, 0.125, -15.5),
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

	-- Sky over the quay for StreetsOut. The camera looks along +X from the wet
	-- road, so the ring, bridge, haze, clouds and shooting stars sit far out on
	-- +X behind the street: a full skyline instead of an empty sky.
	local sky = Instance.new("Model")
	sky.Name = "StreetSky"
	sky.Parent = model
	CutsceneSet.newPart(
		"StreetHazeLow",
		Vector3.new(1.2, 6, 180),
		CutsceneSet.lc(168, 2.6, -14),
		Color3.fromRGB(82, 108, 152),
		{ material = Enum.Material.Neon, transparency = 0.84, parent = sky }
	)
	CutsceneSet.newPart(
		"StreetHazeHigh",
		Vector3.new(1.2, 3.4, 180),
		CutsceneSet.lc(168, 7.4, -14),
		Color3.fromRGB(104, 132, 178),
		{ material = Enum.Material.Neon, transparency = 0.9, parent = sky }
	)
	-- Skyline ring: towers of different heights, with a gap for the bridge.
	local blockDark = Color3.fromRGB(15, 21, 36)
	local blockLit = Color3.fromRGB(26, 34, 54)
	local towerSpec = {
		{ -78, 12, 22 },
		{ -65, 11, 32 },
		{ -53, 12, 18 },
		{ -40, 10, 26 },
		{ -28, 10, 12 },
		{ 6, 11, 13 },
		{ 19, 11, 42 },
		{ 33, 13, 31 },
	}
	for index, tower in towerSpec do
		local z, depth, height = tower[1], tower[2], tower[3]
		CutsceneSet.newPart(
			"StreetTower",
			Vector3.new(7, height, depth),
			CutsceneSet.lc(160 + (index % 3) * 5, height / 2 - 1, z),
			if index % 2 == 0 then blockDark else blockLit,
			{ material = Enum.Material.SmoothPlastic, parent = sky }
		)
	end
	CutsceneSet.newPart(
		"StreetTowerLights",
		Vector3.new(0.6, 0.8, 7),
		CutsceneSet.lc(151, 22, -65),
		Color3.fromRGB(255, 210, 140),
		{ material = Enum.Material.Neon, transparency = 0.25, parent = sky }
	)
	CutsceneSet.newPart(
		"StreetTowerLights",
		Vector3.new(0.6, 0.8, 9),
		CutsceneSet.lc(150, 30, 19),
		Color3.fromRGB(170, 208, 255),
		{ material = Enum.Material.Neon, transparency = 0.3, parent = sky }
	)
	CutsceneSet.newPart(
		"StreetTowerLights",
		Vector3.new(0.6, 0.8, 8),
		CutsceneSet.lc(152, 18, 33),
		Color3.fromRGB(255, 210, 140),
		{ material = Enum.Material.Neon, transparency = 0.35, parent = sky }
	)
	-- Bridge silhouette across the gap: deck, two pylons, four fan cables.
	local steel = Color3.fromRGB(21, 28, 46)
	CutsceneSet.newPart(
		"StreetBridgeDeck",
		Vector3.new(3, 1.1, 30),
		CutsceneSet.lc(150, 9.0, -10),
		steel,
		{ material = Enum.Material.Concrete, parent = sky }
	)
	for _, pz in { -19, -1 } do
		CutsceneSet.newPart(
			"StreetBridgePylon",
			Vector3.new(2.2, 18, 1.5),
			CutsceneSet.lc(150, 16.0, pz),
			steel,
			{ material = Enum.Material.Concrete, parent = sky }
		)
	end
	for _, cable in { { -19, -27, 9.6 }, { -19, -11, 9.6 }, { -1, -9, 9.6 } } do
		rod(
			"StreetBridgeCable",
			CutsceneSet.world(150, 24.6, cable[1]),
			CutsceneSet.world(150, cable[3], cable[2]),
			0.22,
			steel,
			{ material = Enum.Material.Concrete, parent = sky }
		)
	end
	-- Cloud bars that slide slowly across the skyline.
	scene.streetClouds = {}
	for index, c in { { 32, -56, 26 }, { 40, -22, 34 }, { 36, 12, 22 }, { 44, 30, 24 } } do
		local cloud = CutsceneSet.newPart(
			"StreetCloud",
			Vector3.new(2.4, 2.6, c[3]),
			CutsceneSet.lc(146, c[1], c[2]),
			Color3.fromRGB(62, 80, 116),
			{ material = Enum.Material.Neon, transparency = 0.76, parent = sky }
		)
		table.insert(scene.streetClouds, {
			part = cloud,
			base = cloud.Position,
			speed = 0.6 + (index % 2) * 0.5,
			phase = index * 1.3,
		})
	end
	-- Two shooting stars timed inside the shot (cue StreetIn sets the clock).
	scene.streetShooters = {}
	local shootSpecs = {
		{ from = Vector3.new(144, 46, 16), dir = Vector3.new(0, -0.55, -1), at = 0.55, dur = 0.7 },
		{ from = Vector3.new(143, 40, -46), dir = Vector3.new(0, -0.45, 1), at = 2.35, dur = 0.65 },
	}
	for _, spec in shootSpecs do
		local from = CutsceneSet.lc(spec.from.X, spec.from.Y, spec.from.Z)
		local head = CutsceneSet.newPart(
			"StreetShootHead",
			Vector3.new(1.6, 1.6, 1.6),
			from,
			Color3.fromRGB(232, 244, 255),
			{ material = Enum.Material.Neon, shape = Enum.PartType.Ball, transparency = 1, parent = sky }
		)
		local tail = CutsceneSet.newPart(
			"StreetShootTail",
			Vector3.new(0.28, 0.28, 18),
			from,
			Color3.fromRGB(250, 236, 200),
			{ material = Enum.Material.Neon, transparency = 1, parent = sky }
		)
		table.insert(scene.streetShooters, {
			part = head,
			tail = tail,
			from = CutsceneSet.world(spec.from.X, spec.from.Y, spec.from.Z),
			dir = spec.dir.Unit,
			at = spec.at,
			dur = spec.dur,
		})
	end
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

	local function body(name: string, size: Vector3, cf: CFrame, color: Color3?, transparency: number?, material: any?)
		return CutsceneSet.newPart(name, size, cf, color or bodyColor, {
			parent = model,
			transparency = transparency or 0,
			material = material,
		})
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
	-- Soft glow shell: two broad unlit covers a little outside torso and shoulders
	-- so no straight dark edge sits against the sky.
	body("GiantGlowTorso", Vector3.new(50, 78, 38), g(0, 40, 4), Color3.fromRGB(30, 50, 86), 0.9, Enum.Material.Neon)
	body(
		"GiantGlowShoulders",
		Vector3.new(88, 32, 38),
		g(0, 62, 4),
		Color3.fromRGB(28, 46, 80),
		0.92,
		Enum.Material.Neon
	)
	-- Spikes of different lengths along back and shoulders: a slanted, uneven top.
	body(
		"GiantSpikeBackA",
		Vector3.new(5, 26, 8),
		g(-20, 74, 12) * CFrame.Angles(math.rad(18), 0, math.rad(-34)),
		farColor
	)
	body(
		"GiantSpikeBackB",
		Vector3.new(4.5, 38, 9),
		g(21, 76, 12) * CFrame.Angles(math.rad(22), 0, math.rad(30)),
		farColor
	)
	body(
		"GiantSpikeBackC",
		Vector3.new(4, 18, 7),
		g(-9, 84, 22) * CFrame.Angles(math.rad(-10), 0, math.rad(-16)),
		bodyColor
	)
	-- v8 baked body (Mrd_GiantBody): hunched shoulders, long arms with claws,
	-- ribs, hanging cables and a spike crown in one MeshPart with normal,
	-- roughness and AO maps. The parts above stay as the fallback.
	local bodyMesh = CutsceneSet.assetMesh("GiantBody", CutsceneData.AssetIds.GiantBody)
	if bodyMesh then
		bodyMesh.Name = "GiantBodyMesh"
		bodyMesh.Parent = model
		bodyMesh.CFrame = g(0, 0, 0) * CFrame.Angles(0, math.pi, 0)
		for _, child in model:GetChildren() do
			if child:IsA("BasePart") and child ~= root and child.Name ~= "GiantBodyMesh" then
				child.Transparency = 1
			end
		end
	end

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
	local function hd(
		name: string,
		size: Vector3,
		dx: number,
		dy: number,
		dz: number,
		cf: CFrame?,
		color: Color3?,
		transparency: number?,
		shape: any?,
		material: any?
	)
		local base = g(HX + dx, HY + dy, HZ + dz)
		if cf then
			base = base * cf
		end
		return CutsceneSet.newPart(name, size, base, color or bodyColor, {
			parent = head,
			transparency = transparency or 0,
			shape = shape,
			material = material,
		})
	end
	-- Imported Blender head (exports/cutscene/Mrd_GiantHead.glb, MeshId in
	-- CutsceneData.AssetIds.GiantMesh): skull, brow, crown, spikes and the shoulder
	-- fins in one MeshPart, cloned from ReplicatedStorage.Assets because scripts
	-- cannot write MeshId at runtime. The parts below stay as the fallback.
	local headMeshId = CutsceneData.AssetIds.GiantMesh
	local assetsFolder = game:GetService("ReplicatedStorage"):FindFirstChild("Assets")
	local headTemplate = if headMeshId ~= "" and assetsFolder then assetsFolder:FindFirstChild("GiantHead") else nil
	local headMesh = if headTemplate then headTemplate:FindFirstChildWhichIsA("MeshPart", true) else nil
	if headMesh ~= nil and headMesh.MeshId == headMeshId then
		local placed = headMesh:Clone()
		placed.Name = "GiantHeadMesh"
		placed.Anchored = true
		placed.CanCollide = false
		placed.CastShadow = false
		placed.Material = Enum.Material.SmoothPlastic
		placed.Color = bodyColor
		placed.CFrame = g(HX, HY, HZ) * CFrame.Angles(math.rad(-90), math.rad(180), 0)
		placed.Parent = head
	else
		hd("GiantSkull", Vector3.new(23, 18, 22), 0, 0, 1)
		hd("GiantSnout", Vector3.new(12, 8, 14), 0, -5, -16, CFrame.Angles(math.rad(-8), 0, 0))
		hd("GiantJaw", Vector3.new(10, 4, 12), 0, -10.4, -13)
		hd("GiantBrow", Vector3.new(26, 4, 10), 0, 9.0, -4, CFrame.Angles(math.rad(12), 0, 0), farColor)
		hd("GiantHeadFin", Vector3.new(5, 34, 14), 0, 20, 10, CFrame.Angles(math.rad(24), 0, 0), farColor)
		hd("GiantCheekL", Vector3.new(4.5, 20, 12), -13.4, -3, 3, CFrame.Angles(0, 0, math.rad(20)), farColor)
		hd("GiantCheekR", Vector3.new(4.5, 20, 12), 13.4, -3, 3, CFrame.Angles(0, 0, math.rad(-20)), farColor)
		-- Rounded crown, two spikes of different length and a soft glow shell round
		-- the head, so the outline never ends in a flat rectangle.
		hd("GiantCrown", Vector3.new(22, 13, 20), 0, 7.0, 2, nil, farColor, 0, Enum.PartType.Ball)
		hd("GiantSpikeA", Vector3.new(4.5, 28, 10), -8, 18, 8, CFrame.Angles(math.rad(20), 0, math.rad(-30)), farColor)
		hd("GiantSpikeB", Vector3.new(4, 16, 8), 9, 14, 9, CFrame.Angles(math.rad(26), 0, math.rad(26)), bodyColor)
	end
	hd(
		"GiantHeadGlow",
		Vector3.new(32, 27, 30),
		0,
		1,
		1,
		nil,
		Color3.fromRGB(30, 50, 88),
		0.88,
		nil,
		Enum.Material.Neon
	)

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

	-- Backlight: a halo with a bright core that fades to nothing at the rim, a
	-- faint inner ring and two arc ticks, so a slow spin reads. Discs run from
	-- the faint outer rim to the bright centre.
	local halo = Instance.new("Model")
	halo.Name = "GiantHaloModel"
	halo.Parent = scene.root
	local haloAt = CutsceneSet.lc(PX, 66, 184)
	local haloRoot = CutsceneSet.newPart(
		"GiantHaloRoot",
		Vector3.new(0.4, 0.4, 0.4),
		haloAt,
		bodyColor,
		{ transparency = 1, parent = halo }
	)
	halo.PrimaryPart = haloRoot
	type HaloSpec = { z: number, size: number, color: Color3, transparency: number }
	local haloSpecs: { HaloSpec } = {
		{ z = 184, size = 176, color = Color3.fromRGB(34, 54, 96), transparency = 0.955 },
		{ z = 185, size = 138, color = Color3.fromRGB(52, 82, 132), transparency = 0.935 },
		{ z = 186, size = 100, color = Color3.fromRGB(80, 118, 174), transparency = 0.905 },
		{ z = 187, size = 66, color = Color3.fromRGB(116, 158, 214), transparency = 0.86 },
		{ z = 188, size = 46, color = Color3.fromRGB(204, 228, 255), transparency = 0.72 },
		{ z = 189, size = 30, color = Color3.fromRGB(234, 244, 255), transparency = 0.58 },
	}
	for _, spec in haloSpecs do
		CutsceneSet.newPart(
			"GiantHaloDisc",
			Vector3.new(0.6, spec.size, spec.size),
			haloAt * CFrame.new(0, 0, spec.z - 184) * CFrame.Angles(0, math.rad(90), 0),
			spec.color,
			{
				material = Enum.Material.Neon,
				shape = Enum.PartType.Cylinder,
				transparency = spec.transparency,
				parent = halo,
			}
		)
	end
	for _, arc in { { 22, 54, 12 }, { 202, 54, 10 } } do
		local a = math.rad(arc[1])
		local radius = arc[2]
		CutsceneSet.newPart(
			"GiantHaloArc",
			Vector3.new(0.4, arc[3], 1.4),
			haloAt * CFrame.new(0, math.cos(a) * radius, math.sin(a) * radius) * CFrame.Angles(a, 0, 0),
			Color3.fromRGB(150, 186, 232),
			{ material = Enum.Material.Neon, transparency = 0.7, parent = halo }
		)
	end
	scene.haloModel = halo
	scene.haloAt = haloAt
	scene.haloSpin = -1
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
	-- v8 baked fin (Mrd_MonsterFin) with normal, roughness and AO maps.
	local finMesh = CutsceneSet.assetMesh("MonsterFin", CutsceneData.AssetIds.MonsterFin)
	if finMesh then
		finMesh.Name = "FinMesh"
		finMesh.Parent = finModel
		finMesh.CFrame = CutsceneSet.lc(FX, 0, FZ) * CFrame.Angles(0, math.pi, 0)
		for _, child in finModel:GetChildren() do
			if child.Name == "FinBlade" or child.Name == "FinTip" then
				(child :: any).Transparency = 1
			end
		end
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

return CutsceneSet
