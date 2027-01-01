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

	Phone first: 56 static parts, 4 lights, 3 emitters, 7 texture ids
	(15 Texture instances) and no new uploads. Close-up detail rides on the
	existing parts (textures, SurfaceGui seams, a door seal, a gold serial plate
	and a wall notice) plus six parts: two worn armrest rails, two luggage rack
	rails, a lost ticket and a folded paper moth. The six glass panes are merged
	into one pane per side behind the pillars. Enemies are 5 to 8 parts each;
	worst case 8 Loam (64 parts) plus the car is 120 parts, the 120 part cap.

	All positions are in studs at TrialData.Site (the origin). Carriage
	interior: x -22.5..22.5, z -5.8..5.8, floor y = 0, ceiling y = 7.15.
--]]

local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local MaterialLibrary = require(Shared:WaitForChild("MaterialLibrary"))
local TextData = require(Shared:WaitForChild("TextData"))
local TrialData = require(Shared:WaitForChild("TrialData"))

local TrialTrain = {}

-- Grand carriage scale from shared/TrialData. Every part, spawn, point and
-- bound below is authored in the first-build coordinates and scaled once in
-- newPart and in the handle tables at the end of build(), so the map, waves,
-- search spots and kiosk all move together with the shell.
local TrainScale = TrialData.TrainScale
local SX, SY, SZ = TrainScale.x, TrainScale.y, TrainScale.z

local function scalePos(v: Vector3): Vector3
	return Vector3.new(v.X * SX, v.Y * SY, v.Z * SZ)
end

local function scaleSize(v: Vector3): Vector3
	return Vector3.new(v.X * SX, v.Y * SY, v.Z * SZ)
end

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
	origin: CFrame,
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
	p.Size = scaleSize(size)
	p.CFrame = CFrame.new(scalePos(cf.Position)) * cf.Rotation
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

local function addSurface(
	part: BasePart,
	name: string,
	face: Enum.NormalId,
	pixelsPerStud: number,
	lightInfluence: number
): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Name = name
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = pixelsPerStud
	gui.LightInfluence = lightInfluence
	gui.Parent = part
	return gui
end

local function addFrame(
	parent: Instance,
	name: string,
	position: UDim2,
	size: UDim2,
	bg: Color3,
	transparency: number
): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.Position = position
	frame.Size = size
	frame.BackgroundColor3 = bg
	frame.BackgroundTransparency = transparency
	frame.BorderSizePixel = 0
	frame.Parent = parent
	return frame
end

local function addLabel(
	parent: Instance,
	name: string,
	text: string,
	position: UDim2,
	size: UDim2,
	textColor: Color3
): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Position = position
	label.Size = size
	label.Text = text
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = textColor
	label.TextScaled = true
	label.TextStrokeTransparency = 1
	label.Parent = parent
	return label
end

-- Build (or find) the train set. Safe to call more than once.
function TrialTrain.build(origin: CFrame?, folderName: string?): Handles
	local setName = folderName or "TrialOneSet"
	local existing = Workspace:FindFirstChild(setName)
	if existing then
		existing:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = setName
	folder.Parent = Workspace

	local charcoal = color(30, 33, 38)
	local dark = color(15, 17, 21)
	local steel = color(64, 70, 78)
	local warm = color(255, 214, 150)
	local gold = color(255, 200, 87)
	local tunnelBlue = color(120, 190, 255)
	local brass = color(172, 132, 66)
	local brassWorn = color(144, 112, 62)
	local rubber = color(22, 24, 27)
	local paper = color(232, 222, 198)
	local ink = color(38, 31, 25)

	-- ------------------------------------------------------------ carriage shell
	local floor = newPart(folder, "CarriageFloor", Vector3.new(48, 0.6, 12), CFrame.new(0, -0.3, 0), color(42, 46, 54))
	floor.Material = Enum.Material.Metal
	floor.Reflectance = 0.08
	MaterialLibrary.applyFace(floor, "steel_plate_rust", Enum.NormalId.Top, color(96, 104, 118))

	-- Floor panel seams, rivets and dust in the corners, drawn on the floor top
	-- face so the detail costs no parts. The layout is symmetric in X and Z, so
	-- it reads the same whichever way the Top face UV runs.
	local floorPps = 24
	local floorGui = addSurface(floor, "FloorDetail", Enum.NormalId.Top, floorPps, 0.35)
	local seamColor = color(9, 11, 14)
	local dustColor = color(116, 113, 104)
	local dustLight = color(136, 132, 122)
	local function floorRect(name: string, x: number, z: number, w: number, h: number, bg: Color3, alpha: number): Frame
		-- Drawn in first-build studs; the scale keeps the seams on the real floor.
		local sx, sz, sw, sh = x * SX, z * SZ, w * SX, h * SZ
		return addFrame(
			floorGui,
			name,
			UDim2.fromOffset(math.floor((sx + 24 * SX) * floorPps + 0.5), math.floor((sz + 6 * SZ) * floorPps + 0.5)),
			UDim2.fromOffset(math.max(1, math.floor(sw * floorPps + 0.5)), math.max(1, math.floor(sh * floorPps + 0.5))),
			bg,
			alpha
		)
	end
	-- Floor panels with seams: three bays along the car, a centre strip aisle.
	floorRect("SeamL", -23.3, -3.46, 46.6, 0.08, seamColor, 0.1)
	floorRect("SeamR", -23.3, 3.38, 46.6, 0.08, seamColor, 0.1)
	floorRect("SeamA", -6.54, -5.95, 0.08, 11.9, seamColor, 0.1)
	floorRect("SeamB", 6.46, -5.95, 0.08, 11.9, seamColor, 0.1)
	local rivet = 0
	for _, rx in { -19.5, -13, 13, 19.5 } do
		for _, rz in { -3.42, 3.42 } do
			rivet += 1
			floorRect(`Rivet{rivet}`, rx - 0.05, rz - 0.05, 0.1, 0.1, seamColor, 0.05)
		end
	end
	for _, side in { -1, 1 } do
		local tag = if side < 0 then "L" else "R"
		local edge = side * 5.6
		floorRect(`DustEdge{tag}`, -23.2, edge - 0.36, 46.4, 0.72, dustColor, 0.78)
		floorRect(`DustLip{tag}`, -23.2, edge - 0.14, 46.4, 0.28, dustLight, 0.62)
		floorRect(`DustCornerF{tag}`, -22.9, side * 4.95 - 0.5, 1.1, 1.0, dustColor, 0.68)
		floorRect(`DustCornerR{tag}`, 21.8, side * 4.95 - 0.5, 1.1, 1.0, dustColor, 0.68)
	end

	local ceiling =
		newPart(folder, "CarriageCeiling", Vector3.new(48, 0.5, 12.4), CFrame.new(0, 7.4, 0), color(34, 38, 46))
	MaterialLibrary.applyFace(ceiling, "carriage_enamel", Enum.NormalId.Bottom, color(112, 122, 138))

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
		local wallInner = if side < 0 then Enum.NormalId.Back else Enum.NormalId.Front
		MaterialLibrary.applyFace(lower, "carriage_enamel", wallInner, color(104, 140, 178))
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
		-- One continuous pane per side behind the pillars: same three window
		-- openings per side, four fewer parts for close-up detail.
		local pane = newPart(
			folder,
			`Glass{tag}`,
			Vector3.new(46, 2.6, 0.16),
			CFrame.new(0, 3.7, side * 6.05),
			color(64, 108, 148),
			Enum.Material.Glass
		)
		-- The sheen catches the warm ceiling lamps and the cold tunnel light.
		pane.Transparency = 0.52
		pane.Reflectance = 0.55
		pane.CastShadow = false

		-- Glass edge with its frame: rubber gasket, brass bead and condensation
		-- drops low on the pane, drawn on the aisle face so it costs no parts.
		local glassPps = 32
		local glassGui = addSurface(
			pane,
			`GlassFrame{tag}`,
			if side < 0 then Enum.NormalId.Back else Enum.NormalId.Front,
			glassPps,
			0.85
		)
		local function glassRect(name: string, x: number, y: number, w: number, h: number, bg: Color3, alpha: number)
			-- Drawn in first-build studs; the scale keeps the gasket on the pane edge.
			local sx, sy, sw, sh = x * SX, y * SY, w * SX, h * SY
			return addFrame(
				glassGui,
				name,
				UDim2.fromOffset(math.floor(sx * glassPps + 0.5), math.floor(sy * glassPps + 0.5)),
				UDim2.fromOffset(
					math.max(1, math.floor(sw * glassPps + 0.5)),
					math.max(1, math.floor(sh * glassPps + 0.5))
				),
				bg,
				alpha
			)
		end
		glassRect("GasketTop", 0, 0, 46, 0.12, rubber, 0.05)
		glassRect("GasketBottom", 0, 2.44, 46, 0.16, rubber, 0.02)
		glassRect("GasketEndA", 0, 0, 0.12, 2.6, rubber, 0.05)
		glassRect("GasketEndB", 45.88, 0, 0.12, 2.6, rubber, 0.05)
		glassRect("BrassBead", 0.12, 2.37, 45.76, 0.07, brass, 0.08)
		-- Condensation drops and runs, spread over the lower pane so they read at
		-- arm's length. Each is one frame in this SurfaceGui: no extra parts.
		local dropInk = color(224, 240, 255)
		local drops = {
			{ 1.2, 0.22, 0.14, 0.22 },
			{ 2.9, 0.16, 0.3, 0.9 },
			{ 4.4, 0.3, 0.12, 0.35 },
			{ 6.1, 0.2, 0.18, 1.35 },
			{ 8.0, 0.14, 0.36, 0.55 },
			{ 9.4, 0.34, 0.16, 0.28 },
			{ 11.2, 0.18, 0.22, 1.05 },
			{ 13.0, 0.26, 0.12, 0.48 },
			{ 15.1, 0.16, 0.42, 0.75 },
			{ 16.9, 0.32, 0.2, 1.55 },
			{ 18.6, 0.2, 0.14, 0.32 },
			{ 20.4, 0.24, 0.28, 0.95 },
			{ 22.3, 0.14, 0.18, 1.45 },
			{ 24.1, 0.3, 0.12, 0.4 },
			{ 25.8, 0.18, 0.34, 1.15 },
			{ 27.5, 0.26, 0.16, 0.6 },
			{ 29.4, 0.16, 0.24, 1.7 },
			{ 31.2, 0.34, 0.14, 0.3 },
			{ 33.0, 0.2, 0.4, 0.85 },
			{ 35.1, 0.28, 0.18, 1.25 },
			{ 36.9, 0.16, 0.28, 0.5 },
			{ 38.8, 0.3, 0.12, 1.6 },
			{ 40.6, 0.18, 0.32, 0.95 },
			{ 42.2, 0.26, 0.16, 0.38 },
			{ 44.2, 0.34, 0.2, 1.15 },
		}
		-- A round bead: the frame gets a half-radius UICorner, so it draws as a
		-- circle (or a capsule for the tall runs) instead of a rectangle.
		local function glassBead(name: string, x: number, y: number, w: number, h: number, bg: Color3, alpha: number)
			local frame = glassRect(name, x, y, w, h, bg, alpha)
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0.5, 0)
			corner.Parent = frame
			return frame
		end
		local glintInk = color(246, 250, 255)
		for i, drop in drops do
			local w = drop[2]
			local h = w * 1.15
			local top = 2.6 - drop[4] - h
			glassBead(`Drop{i}`, drop[1], top, w, h, dropInk, 0.2)
			-- Small bright glint on the upper left of each bead.
			glassBead(`Glint{i}`, drop[1] + w * 0.18, top + h * 0.16, w * 0.34, h * 0.3, glintInk, 0.08)
		end
		local runs = {
			{ 2.0, 0.55 },
			{ 10.3, 0.7 },
			{ 19.6, 0.6 },
			{ 30.2, 0.7 },
			{ 41.3, 0.55 },
		}
		for i, run in runs do
			local runTop = 2.6 - run[2] - 0.8
			glassBead(`Run{i}`, run[1], runTop, 0.09, 0.8, dropInk, 0.3)
			-- Bead at the head of each run where the water gathers.
			glassBead(`RunHead{i}`, run[1] - 0.03, runTop + 0.08, 0.15, 0.15, dropInk, 0.18)
		end
	end

	-- End walls seal both ends of the car. The front end has a torn door and a dark gap.
	local frontWall =
		newPart(folder, "EndWallFront", Vector3.new(0.5, 7.2, 12.6), CFrame.new(-24.15, 3.6, 0), color(26, 30, 38))
	frontWall.Material = Enum.Material.Metal
	local rearWall =
		newPart(folder, "EndWallRear", Vector3.new(0.5, 7.2, 12.6), CFrame.new(24.15, 3.6, 0), color(26, 30, 38))
	rearWall.Material = Enum.Material.Metal
	local door = newPart(
		folder,
		"FrontDoor",
		Vector3.new(0.3, 5.6, 3.2),
		CFrame.new(-23.75, 2.8, 2.3),
		Color3.fromRGB(46, 98, 148)
	)
	door.Material = Enum.Material.Metal
	door.CanCollide = false
	local gap = newPart(
		folder,
		"DoorGap",
		Vector3.new(0.12, 5.6, 2.4),
		CFrame.new(-23.82, 2.8, -0.4),
		Color3.fromRGB(120, 190, 255)
	)
	gap.Material = Enum.Material.Neon
	-- Round 82: cold blue rim door and hotter cold blue gap so the mouth reads in the dark.
	gap.CanCollide = false
	gap.CastShadow = false

	-- Door seal: rubber gasket frame, kick plate, handle and rust streaks on the
	-- torn front door, plus a gasket lining the dark gap beside it. Drawn on the
	-- faces that already exist, so it costs no parts.
	local sealPps = 64
	local doorGui = addSurface(door, "DoorSeal", Enum.NormalId.Right, sealPps, 0.2)
	local function sealRect(
		gui: SurfaceGui,
		name: string,
		x: number,
		y: number,
		w: number,
		h: number,
		bg: Color3,
		alpha: number
	)
		-- Door and gap faces run along Z (width) and Y (height), so scale them so.
		local sx, sy, sw, sh = x * SZ, y * SY, w * SZ, h * SY
		return addFrame(
			gui,
			name,
			UDim2.fromOffset(math.floor(sx * sealPps + 0.5), math.floor(sy * sealPps + 0.5)),
			UDim2.fromOffset(math.max(1, math.floor(sw * sealPps + 0.5)), math.max(1, math.floor(sh * sealPps + 0.5))),
			bg,
			alpha
		)
	end
	sealRect(doorGui, "SealLeft", 0, 0, 0.14, 5.6, rubber, 0.03)
	sealRect(doorGui, "SealRight", 3.06, 0, 0.14, 5.6, rubber, 0.03)
	sealRect(doorGui, "SealTop", 0, 0, 3.2, 0.14, rubber, 0.03)
	sealRect(doorGui, "Sill", 0, 5.44, 3.2, 0.16, color(52, 56, 64), 0.05)
	sealRect(doorGui, "PanelSeam", 0.14, 1.9, 2.92, 0.05, color(18, 21, 27), 0.28)
	sealRect(doorGui, "StreakA", 0.34, 2.6, 0.06, 1.65, color(92, 58, 36), 0.55)
	sealRect(doorGui, "StreakB", 0.95, 3.2, 0.05, 1.05, color(92, 58, 36), 0.62)
	sealRect(doorGui, "KickPlate", 0.3, 4.65, 2.6, 0.52, brassWorn, 0.12)
	sealRect(doorGui, "KickShine", 0.36, 4.72, 2.48, 0.07, color(214, 190, 136), 0.35)
	sealRect(doorGui, "KickRivetA", 0.42, 4.93, 0.07, 0.07, color(60, 48, 28), 0.08)
	sealRect(doorGui, "KickRivetB", 2.71, 4.93, 0.07, 0.07, color(60, 48, 28), 0.08)
	sealRect(doorGui, "HandleShoe", 2.62, 1.42, 0.26, 1.06, color(30, 34, 42), 0.1)
	sealRect(doorGui, "Handle", 2.69, 1.52, 0.12, 0.86, brass, 0.04)

	local gapGui = addSurface(gap, "GapSeal", Enum.NormalId.Right, sealPps, 0.15)
	sealRect(gapGui, "GasketA", 0, 0, 0.13, 5.6, rubber, 0.02)
	sealRect(gapGui, "GasketB", 2.27, 0, 0.13, 5.6, rubber, 0.02)
	sealRect(gapGui, "GasketTop", 0, 0, 2.4, 0.13, rubber, 0.02)
	sealRect(gapGui, "GasketSill", 0, 5.44, 2.4, 0.16, color(60, 64, 72), 0.06)
	sealRect(gapGui, "TornA", 0.13, 0.5, 0.05, 1.1, color(80, 88, 100), 0.14)
	sealRect(gapGui, "TornB", 0.13, 2.4, 0.04, 0.7, color(80, 88, 100), 0.2)
	sealRect(gapGui, "TornC", 2.22, 1.2, 0.05, 1.3, color(80, 88, 100), 0.16)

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

	-- ------------------------------------------------------------ grand carriage structure
	-- Second pass on the carriage: ceiling arches, cove light, window mullions,
	-- sills, rack brackets, an open vestibule frame at each end and an aisle
	-- inlay inside; roof gear and heavy bogies outside. Every part is authored
	-- in the first-build coordinates and scaled once by newPart, so the whole
	-- car grows together. New names avoid the Glass, LampWarm and Tunnel prefixes
	-- that the client ride groups by.
	local warmCove = color(255, 196, 120)
	-- Round 6 cut: ceiling arches 9 -> 5, wider spacing, same look overhead.
	for index, x in { -20, -10, 0, 10, 20 } do
		local arch = newPart(
			folder,
			`CeilingArch{index}`,
			Vector3.new(0.36, 0.5, 11.6),
			CFrame.new(x, 7.05, 0),
			color(38, 43, 52),
			Enum.Material.Metal
		)
		arch.CanCollide = false
		arch.CastShadow = false
	end
	for _, side in { -1, 1 } do
		local tag = if side < 0 then "L" else "R"
		local cove = newPart(
			folder,
			`CoveLamp{tag}`,
			Vector3.new(44, 0.12, 0.2),
			CFrame.new(0, 6.98, side * 5.35),
			warmCove,
			Enum.Material.Neon
		)
		cove.CanCollide = false
		cove.CastShadow = false
		cove.Transparency = 0.15
		for index, x in { -16, 0, 16 } do
			local mullion = newPart(
				folder,
				`WindowMullion{tag}{index}`,
				Vector3.new(0.44, 2.6, 0.34),
				CFrame.new(x, 3.7, side * 6.02),
				brassWorn,
				Enum.Material.Metal
			)
			mullion.CanCollide = false
			mullion.CastShadow = false
			mullion.Reflectance = 0.18
		end
		local sill = newPart(
			folder,
			`WindowSill{tag}`,
			Vector3.new(46, 0.14, 0.44),
			CFrame.new(0, 2.36, side * 5.86),
			brassWorn,
			Enum.Material.Metal
		)
		sill.CanCollide = false
		sill.CastShadow = false
		-- Round 6 cut: rack brackets 6 -> 4 (no centre bracket on each side).
		for index, x in { -18, 18 } do
			local bracket = newPart(
				folder,
				`RackBracket{tag}{index}`,
				Vector3.new(0.16, 1.45, 0.16),
				CFrame.new(x, 6.32, side * 4.62),
				brassWorn,
				Enum.Material.Metal
			)
			bracket.CanCollide = false
			bracket.CastShadow = false
		end
		-- A second warm source at each end of the car: the near lamps light the
		-- middle, the end lamps lift the doorway and the kiosk wall.
		local endLamp = newPart(
			folder,
			`EndLamp{tag}`,
			Vector3.new(0.55, 0.16, 7.0),
			CFrame.new(side * 19.5, 7.02, 0),
			warm,
			Enum.Material.Neon
		)
		endLamp.CastShadow = false
		addLight(endLamp, "EndLight", 30, 1.15, color(255, 200, 132))
		-- Vestibule pilasters: a doorway frame at each end. The aisle |z| < 2
		-- stays open, so every spawn, spot and the kiosk remain reachable.
		for _, zs in { -1, 1 } do
			local ztag = if zs < 0 then "L" else "R"
			local pillar = newPart(
				folder,
				`Vestibule{tag}{ztag}`,
				Vector3.new(0.4, 6.9, 4.0),
				CFrame.new(side * 20.9, 3.5, zs * 4.0),
				color(48, 42, 40),
				Enum.Material.WoodPlanks
			)
			pillar.CanCollide = false
			local trim = newPart(
				folder,
				`VestibuleTrim{tag}{ztag}`,
				Vector3.new(0.16, 6.9, 0.14),
				CFrame.new(side * 20.66, 3.5, zs * 2.14),
				brass,
				Enum.Material.Metal
			)
			trim.CanCollide = false
			trim.CastShadow = false
			if tag == "R" and ztag == "L" then
				-- Round 84: rear vestibule doorway trim swapped for the RearDoor mouth.
				trim.Color = Color3.fromRGB(120, 190, 255)
				trim.Material = Enum.Material.Neon
			end
		end
	end
	for _, zs in { -1, 1 } do
		local ztag = if zs < 0 then "L" else "R"
		local inlay = newPart(
			folder,
			`AisleInlay{ztag}`,
			Vector3.new(42, 0.04, 0.09),
			CFrame.new(0, 0.02, zs * 1.7),
			brassWorn,
			Enum.Material.Metal
		)
		inlay.CanCollide = false
		inlay.CastShadow = false
	end
	-- Roof gear: four condenser boxes and three vents above the ceiling.
	for index, x in { -14, -5, 5, 14 } do
		local unit = newPart(
			folder,
			`RoofUnit{index}`,
			Vector3.new(5.0, 0.9, 3.4),
			CFrame.new(x, 8.15, 0),
			color(40, 46, 55),
			Enum.Material.DiamondPlate
		)
		unit.CanCollide = false
	end
	-- Round 44: the vents sat at x -19, 0, 19, 1.15 studs (real scale) above the
	-- roof with nothing under them. They now stand on top of the condenser
	-- boxes (box top 8.6, vent half height 0.31).
	for index, x in { -14, -5, 14 } do
		local vent = newPart(
			folder,
			`RoofVent{index}`,
			Vector3.new(1.4, 0.62, 1.4),
			CFrame.new(x, 8.91, 0),
			brassWorn,
			Enum.Material.Metal
		)
		vent.CanCollide = false
	end
	-- Heavy bogies under the floor: four frame beams and four flanged wheels.
	for index, x in { -17.5, -12.5, 12.5, 17.5 } do
		local beam = newPart(
			folder,
			`BogieBeam{index}`,
			Vector3.new(0.8, 0.9, 11.0),
			CFrame.new(x, -1.05, 0),
			color(28, 31, 37),
			Enum.Material.Metal
		)
		beam.CanCollide = false
	end
	-- Round 6 cut: one wheel pair per bogie instead of two (8 -> 4 wheels). The
	-- wheels sit under floor level behind the bogie beams, so the silhouette
	-- from the platform and from inside the car does not change. The 4 parts
	-- went to the rebuilt enemy rigs.
	local wheelSpots = {
		{ -18.6, -4.4 },
		{ -18.6, 4.4 },
		{ 18.6, -4.4 },
		{ 18.6, 4.4 },
	}
	for index, spot in wheelSpots do
		local wheel = newPart(
			folder,
			`BogieWheel{index}`,
			Vector3.new(0.34, 1.6, 1.6),
			CFrame.new(spot[1], -1.35, spot[2]) * CFrame.Angles(0, math.rad(90), 0),
			color(52, 56, 64),
			Enum.Material.Metal
		)
		wheel.Shape = Enum.PartType.Cylinder
		wheel.CanCollide = false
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
		-- Moquette pattern: woven cloth on the seat top and the aisle face of the
		-- backrest, tinted carriage blue.
		MaterialLibrary.applyFace(bench, "wet_cloth", Enum.NormalId.Top, color(86, 116, 148))
		local backFace = if side < 0 then Enum.NormalId.Back else Enum.NormalId.Front
		MaterialLibrary.applyFace(back, "wet_cloth", backFace, color(72, 98, 128))
	end
	-- Worn brass armrests along the aisle edge of both benches.
	-- Round 44: both armrests sat 0.29 studs above the bench tops (bench top 0.5,
	-- armrest half height 0.07). They now rest on the bench aisle edge.
	local armrestL = newPart(
		folder,
		"ArmrestL",
		Vector3.new(4.2, 0.12, 4.2),
		CFrame.new(-10, 0.07, -3.0),
		Color3.fromRGB(120, 190, 255),
		Enum.Material.Neon
	)
	armrestL.Reflectance = 0
	armrestL.CanCollide = false
	armrestL.CastShadow = false
	-- Round 86: plain Neon cold blue (120, 190, 255) top, no texture tint on it;
	-- the existing brass_patina texture moves to the aisle-facing side face tinted
	-- dark cold rim (24, 52, 86), so the dark rim stays and the texture pins hold.
	MaterialLibrary.applyFace(armrestL, "brass_patina", Enum.NormalId.Back, Color3.fromRGB(24, 52, 86))
	addLight(armrestL, "VentLeftLight", 9, 2.0, Color3.fromRGB(120, 190, 255))
	local armrestR = newPart(
		folder,
		"ArmrestR",
		Vector3.new(4.2, 0.12, 4.2),
		CFrame.new(10, 0.07, 3.0),
		Color3.fromRGB(120, 190, 255),
		Enum.Material.Neon
	)
	armrestR.Reflectance = 0
	armrestR.CanCollide = false
	armrestR.CastShadow = false
	-- Round 86: same plain Neon hot top and dark rim side texture at VentRight.
	MaterialLibrary.applyFace(armrestR, "brass_patina", Enum.NormalId.Front, Color3.fromRGB(24, 52, 86))
	addLight(armrestR, "VentRightLight", 9, 2.0, Color3.fromRGB(120, 190, 255))
	local rackL =
		newPart(folder, "RackL", Vector3.new(18, 0.16, 1.4), CFrame.new(-12, 5.55, -5.2), steel, Enum.Material.Metal)
	rackL.CanCollide = false
	rackL.CastShadow = false
	local rackR =
		newPart(folder, "RackR", Vector3.new(18, 0.16, 1.4), CFrame.new(12, 5.55, 5.2), steel, Enum.Material.Metal)
	rackR.CanCollide = false
	rackR.CastShadow = false
	-- Timber boards on the rack shelves and a brass rail along each aisle edge.
	MaterialLibrary.applyFace(rackL, "timber_platform", Enum.NormalId.Top, color(146, 128, 108))
	MaterialLibrary.applyFace(rackR, "timber_platform", Enum.NormalId.Top, color(146, 128, 108))
	local rackRailL = newPart(
		folder,
		"RackRailL",
		Vector3.new(18, 0.14, 0.14),
		CFrame.new(-12, 5.7, -4.56),
		brass,
		Enum.Material.Metal
	)
	rackRailL.Reflectance = 0.28
	rackRailL.CanCollide = false
	rackRailL.CastShadow = false
	local rackRailR =
		newPart(folder, "RackRailR", Vector3.new(18, 0.14, 0.14), CFrame.new(12, 5.7, 4.56), brass, Enum.Material.Metal)
	rackRailR.Reflectance = 0.28
	rackRailR.CanCollide = false
	rackRailR.CastShadow = false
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
	-- Serial plate: a small gold plate on the cabinet, centred on its aisle face
	-- (z = 2.4) so it reads the same whichever way the Left face UV runs.
	local plateGui = addSurface(cabinet, "NocturnePlate", Enum.NormalId.Left, 128, 0.3)
	addFrame(plateGui, "PlateShadow", UDim2.fromScale(0.334, 0.398), UDim2.fromScale(0.336, 0.146), color(6, 6, 8), 0.4)
	addFrame(plateGui, "PlateRim", UDim2.fromScale(0.33, 0.389), UDim2.fromScale(0.34, 0.139), color(120, 84, 28), 0)
	local plateField = addFrame(
		plateGui,
		"PlateField",
		UDim2.fromScale(0.337, 0.398),
		UDim2.fromScale(0.326, 0.121),
		color(233, 196, 108),
		0
	)
	local sheen = Instance.new("UIGradient")
	sheen.Rotation = 90
	sheen.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, color(250, 226, 156)),
		ColorSequenceKeypoint.new(0.55, color(216, 174, 84)),
		ColorSequenceKeypoint.new(1, color(156, 112, 42)),
	})
	sheen.Parent = plateField
	for i, spot in { { 0.345, 0.404 }, { 0.645, 0.404 }, { 0.345, 0.494 }, { 0.645, 0.494 } } do
		addFrame(
			plateGui,
			`PlateScrew{i}`,
			UDim2.fromScale(spot[1], spot[2]),
			UDim2.fromScale(0.018, 0.018),
			color(86, 60, 22),
			0.05
		)
	end
	addLabel(
		plateGui,
		"SerialCap",
		"SERIAL",
		UDim2.fromScale(0.38, 0.404),
		UDim2.fromScale(0.24, 0.03),
		color(86, 58, 18)
	)
	addLabel(
		plateGui,
		"PlaqueHi",
		"NOCTURNE",
		UDim2.fromScale(0.349, 0.437),
		UDim2.fromScale(0.306, 0.062),
		color(255, 238, 176)
	)
	addLabel(
		plateGui,
		"PlaqueName",
		"NOCTURNE",
		UDim2.fromScale(0.345, 0.433),
		UDim2.fromScale(0.306, 0.062),
		color(42, 28, 10)
	)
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

	-- Story props for a second run: a ticket to the last stop folded into the
	-- backrest of the right bench, and a small origami moth on the left bench.
	local ticket = newPart(
		folder,
		"LostTicket",
		Vector3.new(1.05, 0.52, 0.04),
		CFrame.new(6.4, 0.75, 5.17) * CFrame.Angles(math.rad(20), math.rad(-6), math.rad(2)),
		paper,
		Enum.Material.SmoothPlastic
	)
	ticket.CanCollide = false
	ticket.CastShadow = false
	MaterialLibrary.applyImageFace(ticket, "paper_fibre", Enum.NormalId.Front, 1.15, color(255, 248, 232))
	local ticketGui = addSurface(ticket, "TicketPrint", Enum.NormalId.Front, 256, 0.3)
	addLabel(ticketGui, "Line", "HARBOR LINE", UDim2.fromScale(0.07, 0.05), UDim2.fromScale(0.86, 0.17), ink)
	addFrame(ticketGui, "Rule", UDim2.fromScale(0.07, 0.235), UDim2.fromScale(0.86, 0.03), color(150, 58, 36), 0.1)
	addLabel(ticketGui, "Stop", "PIER NINE", UDim2.fromScale(0.07, 0.3), UDim2.fromScale(0.58, 0.32), ink)
	addLabel(ticketGui, "Time", "21:07", UDim2.fromScale(0.64, 0.3), UDim2.fromScale(0.3, 0.32), color(150, 58, 36))
	addLabel(ticketGui, "Admit", "ADMIT ONE BEARER", UDim2.fromScale(0.07, 0.69), UDim2.fromScale(0.6, 0.18), ink)
	addLabel(ticketGui, "Way", "ONE WAY", UDim2.fromScale(0.68, 0.69), UDim2.fromScale(0.26, 0.18), ink)

	local moth = newPart(
		folder,
		"PaperMoth",
		Vector3.new(0.52, 0.03, 0.36),
		CFrame.new(-4.4, 0.516, -4.5) * CFrame.Angles(0, math.rad(28), 0),
		color(176, 150, 104),
		Enum.Material.SmoothPlastic
	)
	moth.CanCollide = false
	moth.CastShadow = false
	-- The paper takes most of the light, not the lamp: a deep ink and stronger
	-- creases keep the fold readable instead of washing out to white.
	local mothGui = addSurface(moth, "PaperCreases", Enum.NormalId.Top, 256, 0.78)
	local crease = color(74, 52, 26)
	local creaseBody =
		addFrame(mothGui, "CreaseBody", UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.04, 0.78), crease, 0.12)
	creaseBody.AnchorPoint = Vector2.new(0.5, 0.5)
	local creaseL = addFrame(mothGui, "CreaseL", UDim2.fromScale(0.28, 0.5), UDim2.fromScale(0.46, 0.05), crease, 0.2)
	creaseL.AnchorPoint = Vector2.new(0.5, 0.5)
	creaseL.Rotation = 26
	local creaseR = addFrame(mothGui, "CreaseR", UDim2.fromScale(0.72, 0.5), UDim2.fromScale(0.46, 0.05), crease, 0.2)
	creaseR.AnchorPoint = Vector2.new(0.5, 0.5)
	creaseR.Rotation = -26

	-- A notice taped to the rear wall beside the cabinet: the third story prop,
	-- centred on the wall face so the Left face UV cannot shift it.
	local noticeGui = addSurface(rearWall, "CarriageNotice", Enum.NormalId.Left, 96, 0.3)
	addFrame(
		noticeGui,
		"NoticeShadow",
		UDim2.fromScale(0.454, 0.469),
		UDim2.fromScale(0.097, 0.212),
		color(4, 5, 7),
		0.45
	)
	local noticePaper = addFrame(
		noticeGui,
		"NoticePaper",
		UDim2.fromScale(0.452, 0.465),
		UDim2.fromScale(0.096, 0.209),
		color(214, 203, 178),
		0
	)
	local fibre = Instance.new("ImageLabel")
	fibre.Name = "PaperFibre"
	fibre.Size = UDim2.fromScale(1, 1)
	fibre.BackgroundTransparency = 1
	fibre.Image = MaterialLibrary.imageUrl("paper_fibre")
	fibre.ImageColor3 = color(255, 248, 232)
	fibre.ImageTransparency = 0.35
	fibre.ScaleType = Enum.ScaleType.Tile
	fibre.TileSize = UDim2.fromScale(0.34, 0.34)
	fibre.Parent = noticePaper
	addLabel(noticePaper, "Line", "HARBOR LINE", UDim2.fromScale(0.09, 0.05), UDim2.fromScale(0.82, 0.11), ink)
	addLabel(noticePaper, "Title", "NOTICE", UDim2.fromScale(0.09, 0.17), UDim2.fromScale(0.82, 0.16), ink)
	addFrame(noticePaper, "Rule", UDim2.fromScale(0.16, 0.365), UDim2.fromScale(0.68, 0.025), color(126, 54, 36), 0.15)
	addLabel(
		noticePaper,
		"Body",
		"IF THE LAMPS GO OUT,\nKEEP YOUR SEAT.",
		UDim2.fromScale(0.09, 0.42),
		UDim2.fromScale(0.82, 0.34),
		ink
	)
	addLabel(
		noticePaper,
		"Footer",
		"THE LINE IS NOW CLOSED.",
		UDim2.fromScale(0.09, 0.8),
		UDim2.fromScale(0.82, 0.13),
		color(138, 50, 34)
	)
	local tapeL = addFrame(
		noticeGui,
		"TapeL",
		UDim2.fromScale(0.444, 0.455),
		UDim2.fromScale(0.022, 0.02),
		color(196, 176, 128),
		0.3
	)
	tapeL.Rotation = -18
	local tapeR = addFrame(
		noticeGui,
		"TapeR",
		UDim2.fromScale(0.542, 0.455),
		UDim2.fromScale(0.022, 0.02),
		color(196, 176, 128),
		0.3
	)
	tapeR.Rotation = 15

	-- ------------------------------------------------------------ tunnel outside the glass
	for _, side in { -1, 1 } do
		local tag = if side < 0 then "L" else "R"
		local wall = newPart(folder, `TunnelWall{tag}`, Vector3.new(140, 34, 2), CFrame.new(0, 6, side * 26), dark)
		wall.CanCollide = false
		wall.CastShadow = false
		MaterialLibrary.applyFace(
			wall,
			"soot_stone",
			if side < 0 then Enum.NormalId.Back else Enum.NormalId.Front,
			color(92, 108, 132)
		)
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
	-- Round 55: one slow dust lane down the carriage instead of a random ash
	-- field: a narrow band of pale motes drifting along +X at chest height
	-- where the warm carriage lamps pick them out. About 30 motes alive
	-- against the old 50, all on the same slow path.
	local ashEmitter = buildEmitter(ashPart, "Ash")
	ashEmitter.Rate = ambient.AshRate
	ashEmitter.Lifetime = NumberRange.new(ambient.AshLifetime[1], ambient.AshLifetime[2])
	ashEmitter.Speed = NumberRange.new(ambient.AshSpeed[1], ambient.AshSpeed[2])
	ashEmitter.EmissionDirection = Enum.NormalId.Right
	ashEmitter.SpreadAngle = Vector2.new(ambient.AshSpread[1], ambient.AshSpread[2])
	ashEmitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, ambient.AshSize[1] * 0.9),
		NumberSequenceKeypoint.new(0.5, ambient.AshSize[2] * 0.9),
		NumberSequenceKeypoint.new(1, ambient.AshSize[1] * 0.55),
	})
	ashEmitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.18, 0.56),
		NumberSequenceKeypoint.new(0.6, 0.48),
		NumberSequenceKeypoint.new(1, 1),
	})
	ashEmitter.Color = ColorSequence.new(color(226, 208, 178))
	ashEmitter.LightEmission = 0
	ashEmitter.LightInfluence = 1
	ashEmitter.Rotation = NumberRange.new(0, 360)
	ashEmitter.RotSpeed = NumberRange.new(-6, 6)
	ashEmitter.Acceleration = Vector3.new(0.01, 0.01, 0.02)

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
	-- Round 55: thicker blast smoke for the carriage flare: faster, wider,
	-- longer-lived plume, gold-lit head cooling to grey. Same one emitter.
	local flareSmoke = buildEmitter(flareCore, "FlareSmoke")
	flareSmoke.Rate = 0
	flareSmoke.Lifetime = NumberRange.new(1.1, 2.1)
	flareSmoke.Speed = NumberRange.new(2.4, 4.6)
	flareSmoke.SpreadAngle = Vector2.new(26, 26)
	flareSmoke.EmissionDirection = Enum.NormalId.Top
	flareSmoke.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.85),
		NumberSequenceKeypoint.new(0.4, 1.8),
		NumberSequenceKeypoint.new(1, 3.0),
	})
	flareSmoke.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.3),
		NumberSequenceKeypoint.new(0.35, 0.5),
		NumberSequenceKeypoint.new(1, 1),
	})
	flareSmoke.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, color(255, 226, 170)),
		ColorSequenceKeypoint.new(0.35, color(176, 158, 132)),
		ColorSequenceKeypoint.new(1, color(88, 82, 76)),
	})
	flareSmoke.LightEmission = 0.35
	flareSmoke.LightInfluence = 0.8
	flareSmoke.Rotation = NumberRange.new(0, 360)
	flareSmoke.RotSpeed = NumberRange.new(-20, 20)
	flareSmoke.Parent = flareCore

	-- ------------------------------------------------------------ searchable spots
	local spots: { [string]: SpotHandle } = {}
	local spotOrder: { string } = {}
	local spotParts: { [string]: { part: BasePart, position: Vector3 } } = {
		rack = { part = rackL, position = scalePos(Vector3.new(-12, 5.5, -5.2)) },
		seats = {
			part = folder:FindFirstChild("SeatBenchL") :: BasePart,
			position = scalePos(Vector3.new(0, 0.5, -4.5)),
		},
		cabinet = { part = cabinet, position = scalePos(Vector3.new(23.3, 1.8, 2.4)) },
		bag = { part = bag, position = scalePos(Vector3.new(4.2, 0.5, -3.0)) },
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

	local site = origin or CFrame.identity
	folder:SetAttribute("RoomOriginX", site.Position.X)
	folder:SetAttribute("RoomOriginY", site.Position.Y)
	folder:SetAttribute("RoomOriginZ", site.Position.Z)
	for _, child in folder:GetDescendants() do
		if child:IsA("BasePart") then
			child.CFrame = site * child.CFrame
		end
	end
	local function worldPos(v: Vector3): Vector3
		return site:PointToWorldSpace(v)
	end
	local function worldBounds(b: any): any
		local o = site.Position
		return {
			minX = b.minX + o.X,
			maxX = b.maxX + o.X,
			minZ = b.minZ + o.Z,
			maxZ = b.maxZ + o.Z,
			floorY = b.floorY + o.Y,
			ceilY = b.ceilY + o.Y,
		}
	end
	for _, spot in spots do
		spot.position = worldPos(spot.position)
		spot.home = worldPos(spot.home)
	end

	return {
		folder = folder,
		origin = site,
		spawns = {
			site * CFrame.lookAt(scalePos(Vector3.new(-9, 3.0, 0)), scalePos(Vector3.new(0, 3.0, 0))),
			site * CFrame.lookAt(scalePos(Vector3.new(-3, 3.0, 0)), scalePos(Vector3.new(0, 3.0, 0))),
			site * CFrame.lookAt(scalePos(Vector3.new(3, 3.0, 0)), scalePos(Vector3.new(0, 3.0, 0))),
			site * CFrame.lookAt(scalePos(Vector3.new(9, 3.0, 0)), scalePos(Vector3.new(0, 3.0, 0))),
		},
		points = {
			FrontDoor = worldPos(scalePos(Vector3.new(-21.2, 0, 0))),
			RearDoor = worldPos(scalePos(Vector3.new(21.2, 0, 0))),
			VentLeft = worldPos(scalePos(Vector3.new(-10, 0, -3.2))),
			VentRight = worldPos(scalePos(Vector3.new(10, 0, 3.2))),
			Rack = worldPos(scalePos(Vector3.new(-17.5, 0, -3.2))),
			WindowGapL = worldPos(scalePos(Vector3.new(-2.5, 0, -3.2))),
			WindowGapR = worldPos(scalePos(Vector3.new(2.5, 0, 3.2))),
		},
		kiosk = worldPos(scalePos(Vector3.new(23.3, 0, 2.4))),
		bounds = worldBounds({
			minX = -22.0 * SX,
			maxX = 22.0 * SX,
			minZ = -5.3 * SZ,
			maxZ = 5.3 * SZ,
			floorY = 0,
			ceilY = 7.15 * SY,
		}),
		spots = spots,
		spotOrder = spotOrder,
		lamps = lamps,
		ribs = ribs,
		cables = cables,
		eyes = eyes,
		ashPart = ashPart,
		ashEmitter = ashEmitter,
		ashHome = site * ashHome,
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
