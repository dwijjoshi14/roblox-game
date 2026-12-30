--!strict
--[[
	CutsceneSetA.luau
	Water, viaduct, city districts and station builders.
--]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local CutsceneData = require(Shared:WaitForChild("CutsceneData"))
local Palette = require(Shared:WaitForChild("Palette"))
local Theme = require(Shared:WaitForChild("Theme"))
local MaterialLibrary = require(Shared:WaitForChild("MaterialLibrary"))

local GOLD = Palette.StarGold
local PAPER = Palette.Paper

local CutsceneSet = require(script.Parent:WaitForChild("CutsceneHelpers"))
local M = {}

function M.buildWater(scene: any)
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

function M.buildViaduct(scene: any)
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

function M.buildCity(scene: any)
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
			-- Round 43: one or two shorter, dimmer bands in the upper half of each
			-- tower. The old 2 to 4 long bands reached down to the waterline and
			-- read as loose glowing bars across the harbour.
			local bands = 1 + math.floor(CutsceneSet.rand() * 2)
			local warm = CutsceneSet.rand() > 0.35
			local color = if warm then Color3.fromRGB(255, 196, 108) else Color3.fromRGB(156, 214, 255)
			for band = 1, bands do
				local y = height * (0.52 + 0.34 * (band / (bands + 1)))
				local strip = CutsceneSet.newPart(
					"TowerLights",
					Vector3.new(width * (0.34 + CutsceneSet.rand() * 0.24), 0.5 + CutsceneSet.rand() * 0.5, 0.2),
					CutsceneSet.lc(x, y, z + depth / 2 + 0.15),
					color,
					{ material = Enum.Material.Neon, transparency = 0.35, parent = scene.root }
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
	-- Round 43: smaller, dimmer window panes set in three columns and kept above
	-- the tower base, so each tower reads as one building with a window grid
	-- instead of a row of large bright boxes sitting on the water.
	for index, t in towers do
		local faceZ = t.z + t.d / 2 + 0.2
		local rows = 2 + (index % 2)
		for c = 1, 3 do
			local wx = t.x + (c - 2) * (t.w * 0.26)
			for r = 1, rows do
				if CutsceneSet.rand() > 0.5 then
					local wy = 15 + (t.h - 20) * (r / (rows + 0.4))
					local lit = if CutsceneSet.rand() > 0.3 then warmLit else coolLit
					local pane = CutsceneSet.newPart(
						"WindowGrid",
						Vector3.new(t.w * 0.11, 0.9, 0.25),
						CutsceneSet.lc(wx, wy, faceZ),
						lit,
						{ material = Enum.Material.Neon, transparency = 0.38, parent = scene.root }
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

	-- Night sky behind the city: the same dome recipe as the menu (AirRule.Sky),
	-- laid into the cutscene's sky band. One deep dome, a star shell, two nebula
	-- shells, two dark dust lanes and a seven star constellation with one gold
	-- accent star and one gold accent line. Same part count as the old flat band
	-- (14 parts); the constellation lines are Beams, so they cost no parts. The
	-- whole band shows in the City shot only (see CutsceneScene:_setShot).
	local nebulaUrl = MaterialLibrary.imageUrl("sky_nebula_gradient")
	local starUrl = MaterialLibrary.imageUrl("sky_star_field")
	local skyFacesList = {
		Enum.NormalId.Front,
		Enum.NormalId.Back,
		Enum.NormalId.Left,
		Enum.NormalId.Right,
		Enum.NormalId.Top,
		Enum.NormalId.Bottom,
	}
	local function skyFaces(part: Part, url: string, tile: number, tint: Color3)
		if url == "" then
			return
		end
		for _, face in skyFacesList do
			local tex = Instance.new("Texture")
			tex.Name = "SkyTexture"
			tex.Face = face
			tex.Texture = url
			tex.StudsPerTileU = tile
			tex.StudsPerTileV = tile
			tex.Color3 = tint
			tex.Parent = part
		end
	end
	local function skyShell(name: string, pos: { number }, size: number, color: Color3, alpha: number): Part
		local shell = CutsceneSet.newPart(
			name,
			Vector3.new(size, size, size),
			CutsceneSet.lc(pos[1], pos[2], pos[3]),
			color,
			{ material = Enum.Material.Neon, transparency = alpha, parent = scene.root }
		)
		shell.Shape = Enum.PartType.Ball
		return shell
	end
	-- Round 43: the two inner nebula ball shells are gone, and the dome and the
	-- star shell grew into full sky domes (radius 235/223 to 850/840, centred
	-- at z = -700). The City camera now stands inside both, so no ball rim
	-- crosses the frame. At the old size the star shell rim showed inside the
	-- City frame as a black planet disc with a bright edge. Tiles are scaled to
	-- the far interior wall so the star and nebula grain keep their old size.
	local dome = skyShell("SkyDome", { -160, 160, -700 }, 1700, Color3.fromHex("#070D1E"), 0.12)
	skyFaces(dome, nebulaUrl, 800, Color3.fromRGB(140, 160, 235))
	local starDome = skyShell("SkyStarDome", { -160, 160, -700 }, 1680, Color3.fromHex("#050A16"), 0.78)
	skyFaces(starDome, starUrl, 580, Color3.fromRGB(205, 220, 255))
	local laneA = skyShell("SkyDustLane1", { -160, 178, -446 }, 60, Color3.fromHex("#050912"), 0.6)
	laneA.Size = Vector3.new(360, 34, 30)
	laneA.CFrame = CutsceneSet.lc(-160, 178, -446) * CFrame.Angles(0, math.rad(12), math.rad(-16))
	local laneB = skyShell("SkyDustLane2", { -200, 150, -444 }, 50, Color3.fromHex("#050912"), 0.66)
	laneB.Size = Vector3.new(280, 26, 24)
	laneB.CFrame = CutsceneSet.lc(-200, 150, -444) * CFrame.Angles(0, math.rad(-14), math.rad(19))
	-- Constellation nodes mapped from AirRule.Sky so the menu and the cutscene
	-- show the same pattern. The sixth star is the gold accent.
	local skyNodes = {
		{ -300, 194 },
		{ -251, 210 },
		{ -206, 198 },
		{ -160, 215 },
		{ -116, 203 },
		{ -71, 183 },
		{ -40, 150 },
	}
	local rig = CutsceneSet.newPart(
		"SkyRig",
		Vector3.new(1, 1, 1),
		CutsceneSet.lc(-160, 180, -408),
		Color3.new(0, 0, 0),
		{ transparency = 1, parent = scene.root }
	)
	local points: { Attachment } = {}
	for index, p in skyNodes do
		local isGold = index == 6
		local starSize = if isGold then 4.2 else 2.4
		local star = CutsceneSet.newPart(
			if isGold then "GoldStar" else "SkyStar",
			Vector3.new(starSize, starSize, starSize),
			CutsceneSet.lc(p[1], p[2], -408),
			if isGold then GOLD else Color3.fromRGB(214, 226, 255),
			{
				material = Enum.Material.Neon,
				transparency = if isGold then 0.02 else 0.12,
				parent = scene.root,
			}
		)
		star.Shape = Enum.PartType.Ball
		-- Offset from the rig origin (set-local -160, 180, -408), so the beam ends
		-- sit exactly on the star parts.
		local att = Instance.new("Attachment")
		att.Position = Vector3.new(p[1] + 160, p[2] - 180, 0)
		att.Parent = rig
		table.insert(points, att)
	end
	local skyBeams = {}
	for index = 1, #points - 1 do
		local isGold = index == 5
		local beam = Instance.new("Beam")
		beam.Name = if isGold then "GoldLine" else "SkyLink"
		beam.Attachment0 = points[index]
		beam.Attachment1 = points[index + 1]
		beam.Width0 = if isGold then 0.9 else 0.5
		beam.Width1 = if isGold then 0.55 else 0.38
		beam.LightEmission = 1
		beam.LightInfluence = 0
		beam.FaceCamera = true
		beam.Color = ColorSequence.new(if isGold then GOLD else Color3.fromRGB(150, 176, 232))
		beam.Transparency = NumberSequence.new(if isGold then 0.15 else 0.5)
		beam.Enabled = false
		beam.Parent = scene.root
		table.insert(skyBeams, beam)
	end

	-- Kept in a list so the scene shows the city sky in the City shot only.
	scene.citySky = {}
	local skyNames = {
		SkyDome = true,
		SkyStarDome = true,
		SkyDustLane1 = true,
		SkyDustLane2 = true,
		SkyRig = true,
		SkyStar = true,
		GoldStar = true,
	}
	for _, d in scene.root:GetChildren() do
		if skyNames[d.Name] then
			d:SetAttribute("BaseAlpha", d.Transparency)
			table.insert(scene.citySky, d)
		end
	end
	scene.citySkyBeams = skyBeams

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

function M.buildStation(scene: any)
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
	-- Round 43: the sign hung in open air at x = 52, 16 studs left of the canopy
	-- (which spans x 68 to 132), and floated across the Dive shot. It now hangs
	-- under the canopy, top edge on the canopy underside at y = 47.95.
	local sign = CutsceneSet.newPart(
		"StationSign",
		Vector3.new(16, 3.6, 0.25),
		CutsceneSet.lc(80, 46.15, -14.2),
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
		-- Round 43: smaller lantern so its glow reads as a lamp, not a white slab.
		local bulb = CutsceneSet.newPart(
			"LampBulb",
			Vector3.new(1.0, 0.24, 0.55),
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

return M
