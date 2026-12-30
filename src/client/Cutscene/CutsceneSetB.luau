--!strict
--[[
	CutsceneSetB.luau
	Train exterior and Quay Street builders.
--]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local CutsceneData = require(Shared:WaitForChild("CutsceneData"))

local CutsceneSet = require(script.Parent:WaitForChild("CutsceneHelpers"))
local M = {}

function M.buildTrainExterior(scene: any)
	local model = Instance.new("Model")
	model.Name = "TrainExterior"
	model.Parent = scene.root
	scene.trainModel = model

	-- Round 43: a touch lighter than the night, so the arriving train body reads
	-- under the platform lamps instead of merging with the background.
	local bodyColor = Color3.fromRGB(48, 52, 64)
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
	add("Nose", Vector3.new(4.6, 8.6, 10.4), 42.2, 44.6, 0, Color3.fromRGB(60, 64, 78))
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

local function rod(name: string, a: Vector3, b: Vector3, thick: number, color: Color3, opts: any): Part
	local mid = (a + b) * 0.5
	local length = (b - a).Magnitude
	return CutsceneSet.newPart(name, Vector3.new(thick, thick, length), CFrame.lookAt(mid, b), color, opts)
end

-- 7a. The quay street under the viaduct: wet road, six lamps far to near, three
-- crack pulses, fires and smoke starting, fallen slabs, rubble, a bent railing.

function M.buildStreet(scene: any)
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

return M
