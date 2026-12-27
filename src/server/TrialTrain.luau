--!strict
--[[
	TrialTrain.luau (server)
	Builds the Trial One set once, from parts: one sealed carriage that runs
	through the tunnel after the opening cutscene. Floor, ceiling, lower and
	upper walls, pillars and six sealed glass panes hold the Bearers inside.
	Two warm ceiling lamps, cold tunnel lamps and the five tunnel lights and
	cables sliding past the glass, three Watcher eyes outside, the searchable
	spots (luggage rack, under the seats, conductor's cabinet, fallen bag),
	two shared air emitters and the flare burst.

	Phone first: 54 static parts, 4 lights, 3 emitters, 3 texture ids
	(12 Texture instances). Enemies are 5 to 8 parts each; worst case 8 Loam
	(64 parts) plus the car is 118 parts, inside the 120 part cap.

	All positions are in studs at TrialData.Site (the origin). Carriage
	interior: x -22.5..22.5, z -5.8..5.8, floor y = 0, ceiling y = 7.15.
--]]

local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local MaterialLibrary = require(Shared:WaitForChild("MaterialLibrary"))
local TextData = require(Shared:WaitForChild("TextData"))
local TrialData = require(Shared:WaitForChild("TrialData"))

local TrialTrain = {}

export type SpotHandle = {
	id: string,
	part: BasePart,
	billboard: BillboardGui,
	label: TextLabel,
	position: Vector3,
	home: Vector3,
}

export type Handles = {
	folder: Folder,
	spawns: { CFrame },
	points: { [string]: Vector3 },
	kiosk: Vector3,
	bounds: { minX: number, maxX: number, minZ: number, maxZ: number, floorY: number, ceilY: number },
	spots: { [string]: SpotHandle },
	spotOrder: { string },
	lamps: { BasePart },
	ribs: { BasePart },
	cables: { BasePart },
	eyes: { BasePart },
	ashPart: BasePart,
	ashEmitter: ParticleEmitter,
	ashHome: CFrame,
	mistPart: BasePart,
	mistEmitter: ParticleEmitter,
	flareZone: BasePart,
	flareCore: BasePart,
	flareLight: PointLight,
	flareSmoke: ParticleEmitter,
	parts: number,
	lights: number,
	emitters: number,
	textures: number,
	textureIds: number,
}

local function color(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local function newPart(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	partColor: Color3,
	material: Enum.Material?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = material ~= Enum.Material.Neon
	p.CanQuery = false
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = cf
	p.Color = partColor
	p.Material = material or Enum.Material.SmoothPlastic
	p.Parent = parent
	return p
end

local function addLight(part: BasePart, name: string, range: number, brightness: number, lightColor: Color3): PointLight
	local light = Instance.new("PointLight")
	light.Name = name
	light.Range = range
	light.Brightness = brightness
	light.Color = lightColor
	light.Shadows = false
	light.Parent = part
	return light
end

local function addSpot(spot: any, part: BasePart, position: Vector3): SpotHandle
	local billboard = Instance.new("BillboardGui")
	billboard.Name = `Spot_{spot.id}`
	billboard.Size = UDim2.fromOffset(160, 28)
	billboard.StudsOffsetWorldSpace = Vector3.new(0, 1.1, 0)
	billboard.MaxDistance = 36
	billboard.AlwaysOnTop = false
	billboard.Adornee = part
	billboard.Parent = part
	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Text = spot.name
	label.Font = Enum.Font.GothamBold
	label.TextSize = 15
	label.TextColor3 = color(255, 214, 120)
	label.TextStrokeTransparency = 0.35
	label.TextStrokeColor3 = color(4, 8, 14)
	label.Parent = billboard
	return {
		id = spot.id,
		part = part,
		billboard = billboard,
		label = label,
		position = position,
		home = position,
	}
end

local function buildEmitter(part: BasePart, name: string): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = name
	emitter.Parent = part
	return emitter
end

-- Build (or find) the train set. Safe to call more than once.
function TrialTrain.build(): Handles
	local existing = Workspace:FindFirstChild("TrialOneSet")
	if existing then
		existing:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "TrialOneSet"
	folder.Parent = Workspace

	local charcoal = color(30, 33, 38)
	local dark = color(15, 17, 21)
	local steel = color(64, 70, 78)
	local warm = color(255, 214, 150)
	local gold = color(255, 200, 87)
	local tunnelBlue = color(120, 190, 255)

	-- ------------------------------------------------------------ carriage shell
	local floor = newPart(folder, "CarriageFloor", Vector3.new(48, 0.6, 12), CFrame.new(0, -0.3, 0), color(42, 46, 54))
	floor.Material = Enum.Material.Metal
	floor.Reflectance = 0.08
	MaterialLibrary.applyMaterial(floor, "steel_plate_rust", color(96, 104, 118))

	local ceiling =
		newPart(folder, "CarriageCeiling", Vector3.new(48, 0.5, 12.4), CFrame.new(0, 7.4, 0), color(34, 38, 46))
	MaterialLibrary.applyMaterial(ceiling, "carriage_enamel", color(112, 122, 138))

	-- Lower walls carry the enamel texture; upper walls stay dark above the glass.
	for _, side in { -1, 1 } do
		local tag = if side < 0 then "L" else "R"
		local lower = newPart(
			folder,
			`WallLower{tag}`,
			Vector3.new(48, 2.4, 0.5),
			CFrame.new(0, 1.2, side * 6.05),
			color(32, 44, 60)
		)
		lower.Material = Enum.Material.Metal
		MaterialLibrary.applyMaterial(lower, "carriage_enamel", color(104, 140, 178))
		local upper = newPart(
			folder,
			`WallUpper{tag}`,
			Vector3.new(48, 2.2, 0.5),
			CFrame.new(0, 6.1, side * 6.05),
			color(28, 32, 40)
		)
		upper.Material = Enum.Material.Metal
	end

	-- Four pillars per side frame the glass; the glass itself is solid so nobody slips out.
	local pillarXs = { -23.5, -8.5, 8.5, 23.5 }
	for _, side in { -1, 1 } do
		local tag = if side < 0 then "L" else "R"
		for i, x in pillarXs do
			local pillar = newPart(
				folder,
				`Pillar{tag}{i}`,
				Vector3.new(1.0, 7.2, 0.62),
				CFrame.new(x, 3.6, side * 6.05),
				color(26, 30, 38)
			)
			pillar.Material = Enum.Material.Metal
		end
		for i, x in { -16, 0, 16 } do
			local pane = newPart(
				folder,
				`Glass{tag}{i}`,
				Vector3.new(14, 2.6, 0.16),
				CFrame.new(x, 3.7, side * 6.05),
				color(64, 108, 148),
				Enum.Material.Glass
			)
			-- The sheen catches the warm ceiling lamps and the cold tunnel light.
			pane.Transparency = 0.52
			pane.Reflectance = 0.55
			pane.CastShadow = false
		end
	end

	-- End walls seal both ends of the car. The front end has a torn door and a dark gap.
	local frontWall =
		newPart(folder, "EndWallFront", Vector3.new(0.5, 7.2, 12.6), CFrame.new(-24.15, 3.6, 0), color(26, 30, 38))
	frontWall.Material = Enum.Material.Metal
	local rearWall =
		newPart(folder, "EndWallRear", Vector3.new(0.5, 7.2, 12.6), CFrame.new(24.15, 3.6, 0), color(26, 30, 38))
	rearWall.Material = Enum.Material.Metal
	local door =
		newPart(folder, "FrontDoor", Vector3.new(0.3, 5.6, 3.2), CFrame.new(-23.75, 2.8, 2.3), color(58, 66, 78))
	door.Material = Enum.Material.Metal
	door.CanCollide = false
	local gap = newPart(folder, "DoorGap", Vector3.new(0.12, 5.6, 2.4), CFrame.new(-23.82, 2.8, -0.4), color(3, 5, 9))
	gap.Material = Enum.Material.SmoothPlastic
	gap.CanCollide = false
	gap.CastShadow = false

	-- ------------------------------------------------------------ warm carriage lamps
	for _, side in { -1, 1 } do
		local tag = if side < 0 then "L" else "R"
		local lamp = newPart(
			folder,
			`LampWarm{tag}`,
			Vector3.new(8, 0.16, 0.7),
			CFrame.new(side * 12, 7.02, 0),
			warm,
			Enum.Material.Neon
		)
		lamp.CastShadow = false
		addLight(lamp, "WarmLight", 26, 1.5, color(255, 206, 140))
	end

	-- ------------------------------------------------------------ seats, racks, poles
	for _, side in { -1, 1 } do
		local tag = if side < 0 then "L" else "R"
		local bench = newPart(
			folder,
			`SeatBench{tag}`,
			Vector3.new(20, 0.5, 2.0),
			CFrame.new(0, 0.25, side * 4.55),
			color(46, 62, 82),
			Enum.Material.Fabric
		)
		bench.Reflectance = 0.08
		local back = newPart(
			folder,
			`SeatBack{tag}`,
			Vector3.new(20, 1.5, 0.35),
			CFrame.new(0, 1.25, side * 5.45),
			color(38, 52, 70),
			Enum.Material.Fabric
		)
		back.Reflectance = 0.08
	end
	local rackL =
		newPart(folder, "RackL", Vector3.new(18, 0.16, 1.4), CFrame.new(-12, 5.55, -5.2), steel, Enum.Material.Metal)
	rackL.CanCollide = false
	rackL.CastShadow = false
	local rackR =
		newPart(folder, "RackR", Vector3.new(18, 0.16, 1.4), CFrame.new(12, 5.55, 5.2), steel, Enum.Material.Metal)
	rackR.CanCollide = false
	rackR.CastShadow = false
	for _, x in { -6.5, 6.5 } do
		local tag = if x < 0 then "L" else "R"
		local pole = newPart(
			folder,
			`Pole{tag}`,
			Vector3.new(7.2, 0.26, 0.26),
			CFrame.new(x, 3.6, 0) * CFrame.Angles(0, 0, math.rad(90)),
			color(186, 142, 72)
		)
		pole.Shape = Enum.PartType.Cylinder
		pole.Reflectance = 0.32
		pole.Material = Enum.Material.SmoothPlastic
		pole.CastShadow = false
	end

	-- ------------------------------------------------------------ conductor's cabinet + fallen bag
	local cabinet = newPart(folder, "Cabinet", Vector3.new(1.0, 3.6, 3.6), CFrame.new(23.3, 1.8, 2.4), charcoal)
	cabinet.Material = Enum.Material.Metal
	local cabinetRule = newPart(
		folder,
		"CabinetRule",
		Vector3.new(0.12, 0.16, 3.2),
		CFrame.new(22.74, 3.05, 2.4),
		gold,
		Enum.Material.Neon
	)
	cabinetRule.CanCollide = false
	cabinetRule.CastShadow = false
	local bag = newPart(
		folder,
		"FallenBag",
		Vector3.new(1.5, 0.8, 1.0),
		CFrame.new(4.2, 0.4, -3.0) * CFrame.Angles(0, math.rad(24), 0),
		color(108, 78, 54),
		Enum.Material.Fabric
	)
	bag.CanCollide = false
	bag.Reflectance = 0.06

	-- ------------------------------------------------------------ tunnel outside the glass
	for _, side in { -1, 1 } do
		local tag = if side < 0 then "L" else "R"
		local wall = newPart(folder, `TunnelWall{tag}`, Vector3.new(140, 34, 2), CFrame.new(0, 6, side * 26), dark)
		wall.CanCollide = false
		wall.CastShadow = false
		MaterialLibrary.applyMaterial(wall, "soot_stone", color(92, 108, 132))
	end

	local lamps: { BasePart } = {}
	for i, spot in { { -18, -10.5 }, { -6, -10.5 }, { 6, 10.5 }, { 18, 10.5 } } do
		local lamp = newPart(
			folder,
			`TunnelLamp{i}`,
			Vector3.new(3.6, 0.5, 0.22),
			CFrame.new(spot[1], 5.4, spot[2]),
			tunnelBlue,
			Enum.Material.Neon
		)
		lamp.CanCollide = false
		lamp.CastShadow = false
		lamp.Transparency = 0.1
		if i == 2 then
			addLight(lamp, "TunnelLight", 42, 1.2, color(130, 196, 255))
		end
		table.insert(lamps, lamp)
	end

	local ribs: { BasePart } = {}
	for i, z in { -14, 14 } do
		local rib = newPart(
			folder,
			`TunnelRib{i}`,
			Vector3.new(1.8, 24, 1.4),
			CFrame.new(if i == 1 then -12 else 12, 5, z),
			color(18, 21, 27)
		)
		rib.CanCollide = false
		rib.CastShadow = false
		table.insert(ribs, rib)
	end

	local cables: { BasePart } = {}
	for i, spot in { { 4.05, -8.2, -16 }, { 4.65, 8.2, 16 } } do
		local cable = newPart(
			folder,
			`TunnelCable{i}`,
			Vector3.new(64, 0.1, 0.1),
			CFrame.new(spot[3], spot[1], spot[2]),
			color(92, 74, 58)
		)
		cable.CanCollide = false
		cable.CastShadow = false
		table.insert(cables, cable)
	end

	-- Three Watchers keep pace outside the windows. Pale gold eyes, no lights.
	local eyes: { BasePart } = {}
	local eyeSpots = { { -14, 4.3, -9.2 }, { 2, 4.5, -9.2 }, { 16, 4.2, 9.2 } }
	for i, spot in eyeSpots do
		local eye = newPart(
			folder,
			`WatcherEye{i}`,
			Vector3.new(0.55, 0.55, 0.55),
			CFrame.new(spot[1], spot[2], spot[3]),
			color(255, 216, 150),
			Enum.Material.Neon
		)
		eye.Shape = Enum.PartType.Ball
		eye.Transparency = 0.28
		eye.CanCollide = false
		eye.CastShadow = false
		table.insert(eyes, eye)
	end

	-- ------------------------------------------------------------ dust, mist and flare helpers
	local ambient = TrialData.Ambient
	local ashHome = CFrame.new(0, 3.4, 0)
	local ashPart = newPart(folder, "AshPuff", Vector3.new(0.5, 0.5, 0.5), ashHome, color(22, 24, 27))
	ashPart.Transparency = 1
	ashPart.CanCollide = false
	ashPart.CastShadow = false
	local ashEmitter = buildEmitter(ashPart, "Ash")
	ashEmitter.Rate = 10
	ashEmitter.Lifetime = NumberRange.new(ambient.AshLifetime[1], ambient.AshLifetime[2])
	ashEmitter.Speed = NumberRange.new(ambient.AshSpeed[1] * 0.6, ambient.AshSpeed[2] * 0.6)
	ashEmitter.SpreadAngle = Vector2.new(180, 180)
	ashEmitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, ambient.AshSize[1]),
		NumberSequenceKeypoint.new(1, ambient.AshSize[2]),
	})
	ashEmitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.4),
		NumberSequenceKeypoint.new(1, 1),
	})
	ashEmitter.Color = ColorSequence.new(color(176, 196, 220))
	ashEmitter.LightEmission = 0
	ashEmitter.LightInfluence = 1
	ashEmitter.Acceleration = Vector3.new(0, 0.02, 0)

	local mistPart =
		newPart(folder, "GroundMist", Vector3.new(44, 0.08, 10), CFrame.new(0, 0.16, 0), color(90, 110, 135))
	mistPart.Transparency = 1
	mistPart.CanCollide = false
	mistPart.CastShadow = false
	local mistEmitter = buildEmitter(mistPart, "Mist")
	mistEmitter.Rate = 5
	mistEmitter.Lifetime = NumberRange.new(ambient.MistLifetime[1], ambient.MistLifetime[2])
	mistEmitter.Speed = NumberRange.new(ambient.MistSpeed[1], ambient.MistSpeed[2])
	mistEmitter.SpreadAngle = Vector2.new(180, 180)
	mistEmitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, ambient.MistSize[1] * 0.6),
		NumberSequenceKeypoint.new(1, ambient.MistSize[2] * 0.6),
	})
	mistEmitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.9),
		NumberSequenceKeypoint.new(0.5, 0.84),
		NumberSequenceKeypoint.new(1, 1),
	})
	mistEmitter.Color = ColorSequence.new(color(96, 118, 148))
	mistEmitter.LightEmission = 0
	mistEmitter.LightInfluence = 1
	mistEmitter.EmissionDirection = Enum.NormalId.Top

	local flareZone = newPart(
		folder,
		"FlareZone",
		Vector3.new(0.06, TrialData.Flare.Radius * 2, TrialData.Flare.Radius * 2),
		CFrame.new(0, 0.055, 0) * CFrame.Angles(0, 0, math.rad(90)),
		gold,
		Enum.Material.Neon
	)
	flareZone.Shape = Enum.PartType.Cylinder
	flareZone.Transparency = 1
	flareZone.CanCollide = false
	flareZone.CastShadow = false
	local flareCore = newPart(
		folder,
		"FlareCore",
		Vector3.new(1.2, 1.2, 1.2),
		CFrame.new(0, 1.3, 0),
		color(255, 224, 150),
		Enum.Material.Neon
	)
	flareCore.Shape = Enum.PartType.Ball
	flareCore.Transparency = 1
	flareCore.CanCollide = false
	flareCore.CastShadow = false
	local flareLight = addLight(flareCore, "FlareLight", 34, 0, color(255, 214, 130))
	local flareSmoke = buildEmitter(flareCore, "FlareSmoke")
	flareSmoke.Rate = 0
	flareSmoke.Lifetime = NumberRange.new(1.0, 1.8)
	flareSmoke.Speed = NumberRange.new(1.8, 3.2)
	flareSmoke.SpreadAngle = Vector2.new(18, 18)
	flareSmoke.EmissionDirection = Enum.NormalId.Top
	flareSmoke.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.7),
		NumberSequenceKeypoint.new(1, 1.6),
	})
	flareSmoke.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	flareSmoke.Color = ColorSequence.new(color(205, 190, 160))
	flareSmoke.LightEmission = 0.2
	flareSmoke.LightInfluence = 0.8
	flareSmoke.Parent = flareCore

	-- ------------------------------------------------------------ searchable spots
	local spots: { [string]: SpotHandle } = {}
	local spotOrder: { string } = {}
	local spotParts: { [string]: { part: BasePart, position: Vector3 } } = {
		rack = { part = rackL, position = Vector3.new(-12, 5.5, -5.2) },
		seats = { part = folder:FindFirstChild("SeatBenchL") :: BasePart, position = Vector3.new(0, 0.5, -4.5) },
		cabinet = { part = cabinet, position = Vector3.new(23.3, 1.8, 2.4) },
		bag = { part = bag, position = Vector3.new(4.2, 0.5, -3.0) },
	}
	for _, spot in TrialData.Search.Spots do
		local target = spotParts[spot.id]
		if target then
			spots[spot.id] = addSpot(spot, target.part, target.position)
			table.insert(spotOrder, spot.id)
		end
	end

	local parts = 0
	local lights = 0
	local emitters = 0
	local textures = 0
	local textureIds: { [string]: boolean } = {}
	for _, child in folder:GetDescendants() do
		if child:IsA("BasePart") then
			parts += 1
		elseif child:IsA("Light") then
			lights += 1
		elseif child:IsA("ParticleEmitter") then
			emitters += 1
		elseif child:IsA("Texture") then
			textures += 1
			local url = (child :: Texture).Texture
			if url ~= "" then
				textureIds[url] = true
			end
		end
	end
	local textureIdCount = 0
	for _ in textureIds do
		textureIdCount += 1
	end

	return {
		folder = folder,
		spawns = {
			CFrame.lookAt(Vector3.new(-9, 3.0, 0), Vector3.new(0, 3.0, 0)),
			CFrame.lookAt(Vector3.new(-3, 3.0, 0), Vector3.new(0, 3.0, 0)),
			CFrame.lookAt(Vector3.new(3, 3.0, 0), Vector3.new(0, 3.0, 0)),
			CFrame.lookAt(Vector3.new(9, 3.0, 0), Vector3.new(0, 3.0, 0)),
		},
		points = {
			FrontDoor = Vector3.new(-21.2, 0, 0),
			RearDoor = Vector3.new(21.2, 0, 0),
			VentLeft = Vector3.new(-10, 0, -3.2),
			VentRight = Vector3.new(10, 0, 3.2),
			Rack = Vector3.new(-17.5, 0, -3.2),
			WindowGapL = Vector3.new(-2.5, 0, -3.2),
			WindowGapR = Vector3.new(2.5, 0, 3.2),
		},
		kiosk = Vector3.new(23.3, 0, 2.4),
		bounds = { minX = -22.0, maxX = 22.0, minZ = -5.3, maxZ = 5.3, floorY = 0, ceilY = 7.15 },
		spots = spots,
		spotOrder = spotOrder,
		lamps = lamps,
		ribs = ribs,
		cables = cables,
		eyes = eyes,
		ashPart = ashPart,
		ashEmitter = ashEmitter,
		ashHome = ashHome,
		mistPart = mistPart,
		mistEmitter = mistEmitter,
		flareZone = flareZone,
		flareCore = flareCore,
		flareLight = flareLight,
		flareSmoke = flareSmoke,
		parts = parts,
		lights = lights,
		emitters = emitters,
		textures = textures,
		textureIds = textureIdCount,
	}
end

-- Mark a search spot label as empty. Text comes from TextData only.
function TrialTrain.markSearched(handles: Handles, id: string)
	local spot = handles.spots[id]
	if spot == nil then
		return
	end
	spot.label.Text = TextData.Trial.Search.Empty
	spot.label.TextColor3 = color(150, 168, 184)
	spot.label.TextSize = 13
end

return TrialTrain
