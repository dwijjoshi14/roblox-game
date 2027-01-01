--!strict
--[[
	TrialSet.luau (server)
	Builds the Trial Two set once, from parts: the long platform with its drop
	to the track trench, the far tunnel mouth, a train shed roof on beams and
	four pillars, the bay where the carriage stood, the kiosk at the platform
	end, four shed lamps that die one at a time, the flare zone and burst, plus
	two shared air emitters (drifting ash and low ground mist). Trial One's set
	lives in TrialTrain.luau; this platform set keeps the folder name TrialTwoSet.

	Also builds every enemy rig, from parts only: Silt (12 parts), Loam (16
	parts, brow tell, fists, back slab) and Moth (11 parts, two wing pairs,
	antennae, glowing eyes that turn gold on windup).

	Phone first: 47 static parts, 10 lights, 3 emitters. Worst Trial Two wave
	(6 Loam + 4 Silt): 47 + 96 + 48 = 191 parts, 10 lights, 3 emitters, inside
	the 240 part trial cap and far inside the 450 part scene ceiling. Round 55:
	one DeckLight (parented to the far floor, brightness 0 until TrialEffects
	drives it) serves the Warden spawn pulse and the settling gold light after
	the break; the ash emitter became a slow dust lane. Round 50:
	the deck is split at x 9..13 into a near deck and a far deck held by
	EvenSpan, four anchored parts in all. The kiosk
	sign and the bay name board carry SurfaceGui lettering on parts that
	already exist, so the finish costs no parts, lights, emitters or textures.

	All positions are in studs at TrialData.Site (the origin).
--]]

local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local MaterialLibrary = require(Shared:WaitForChild("MaterialLibrary"))
local TextData = require(Shared:WaitForChild("TextData"))
local TrialData = require(Shared:WaitForChild("TrialData"))

local TrialSet = {}

export type SiltRig = {
	model: Model,
	body: BasePart,
	hem: BasePart,
	marks: { BasePart },
	hood: BasePart,
	armL: BasePart,
	armR: BasePart,
	brow: BasePart?,
	visor: BasePart?,
	shoulderL: BasePart?,
	shoulderR: BasePart?,
	legL: BasePart?,
	legR: BasePart?,
	fistL: BasePart?,
	fistR: BasePart?,
	hump: BasePart?,
	parts: { BasePart },
}

export type Handles = {
	folder: Folder,
	origin: CFrame,
	spawn: CFrame,
	-- Round 51: four co-op spawn CFrames on the near deck (slot 0 to 3), and the
	-- four matching far-deck spawns for a Bearer who joins a broken room.
	spawns: { CFrame },
	-- Round 50: far-deck spawn used when the deck breaks at 150 s.
	farSpawn: CFrame,
	farSpawns: { CFrame },
	doorOutside: Vector3,
	doorInside: Vector3,
	points: { [string]: Vector3 },
	kiosk: Vector3,
	-- Round 50: the span and the four anchored parts that fade and drop
	-- collision at 150 s, in fade order, plus the bounds for dodge and knockback.
	evenSpan: BasePart,
	nearParts: { BasePart },
	bounds: { minX: number, maxX: number, minZ: number, maxZ: number, floorY: number, ceilY: number },
	farBounds: { minX: number, maxX: number, minZ: number, maxZ: number, floorY: number, ceilY: number },
	ashPart: BasePart,
	ashEmitter: ParticleEmitter,
	ashHome: CFrame,
	mistPart: BasePart,
	mistEmitter: ParticleEmitter,
	flareZone: BasePart,
	flareCore: BasePart,
	flareLight: PointLight,
	flareSmoke: ParticleEmitter,
	-- Round 107: existing warm rim light, reparented to the fire front while the
	-- Trial Two rework runs, then put back on RimStrip by TrialTwoRun.deactivate.
	rimLight: PointLight,
	-- Round 55: gold light over the far deck. Pulses on the Warden spawn and
	-- settles warm after the 150 s break. Driven by TrialEffects, no extra part.
	deckLight: PointLight,
	parts: number,
	lights: number,
	emitters: number,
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
	font: Enum.Font,
	textColor: Color3
): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Position = position
	label.Size = size
	label.Text = text
	label.Font = font
	label.TextColor3 = textColor
	label.TextScaled = true
	label.TextStrokeTransparency = 1
	label.Parent = parent
	return label
end

-- Build (or find) the trial set. Safe to call more than once.
function TrialSet.build(origin: CFrame?, folderName: string?): Handles
	local setName = folderName or "TrialTwoSet"
	local existing = Workspace:FindFirstChild(setName)
	if existing then
		existing:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = setName
	folder.Parent = Workspace

	local coldWhite = color(214, 228, 236)
	local charcoal = color(30, 33, 38)
	local rust = color(181, 96, 42)
	local steel = color(64, 70, 78)
	local cyan = color(79, 195, 247)
	local gold = color(255, 200, 87)

	-- ------------------------------------------------------------ platform and drop
	-- Round 50: the deck is split at x 9..13 into a near deck (x -32..9) and a far
	-- deck (x 13..32). Top surface at y = 0, full depth z -7..19. Wet concrete
	-- deck with the library texture; it catches the lamp cones and the kiosk gold
	-- as the lamps die.
	local deckDark = color(20, 23, 29)
	local nearFloor = newPart(folder, "NearFloor", Vector3.new(41, 2, 26), CFrame.new(-11.5, -1, 6), deckDark)
	nearFloor.Reflectance = 0.38
	MaterialLibrary.applyMaterial(nearFloor, "concrete_wet", color(118, 132, 152))
	local nearStripe = newPart(folder, "NearStripe", Vector3.new(41, 0.08, 0.9), CFrame.new(-11.5, 0.04, -6.3), rust)

	-- Platform edge: the drop face down to the track trench, top at y = 0.
	local nearEdge = newPart(
		folder,
		"NearEdge",
		Vector3.new(41, 2.6, 0.6),
		CFrame.new(-11.5, -1.3, -7.28),
		color(36, 42, 52),
		Enum.Material.Concrete
	)

	local farFloor = newPart(folder, "FarFloor", Vector3.new(19, 2, 26), CFrame.new(22.5, -1, 6), deckDark)
	farFloor.Reflectance = 0.38
	MaterialLibrary.applyMaterial(farFloor, "concrete_wet", color(118, 132, 152))
	newPart(folder, "FarStripe", Vector3.new(19, 0.08, 0.9), CFrame.new(22.5, 0.04, -6.3), rust)
	newPart(
		folder,
		"FarEdge",
		Vector3.new(19, 2.6, 0.6),
		CFrame.new(22.5, -1.3, -7.28),
		color(36, 42, 52),
		Enum.Material.Concrete
	)

	-- EvenSpan: one slab over the gap, 4 x 0.2 x 26, top flush at y 0, centered
	-- (11, -0.1, 6). It wears the deck look so the deck reads whole before 85 s.
	-- At 85 s the server turns it gold Neon and keeps it collidable; at 150 s it
	-- drops collision and the client fades it with the near deck. Anchored.
	local evenSpan = newPart(folder, "EvenSpan", Vector3.new(4, 0.2, 26), CFrame.new(11, -0.1, 6), deckDark)
	evenSpan.Reflectance = 0.38

	-- Track trench below the edge: ballast, two rails, the far retaining wall and
	-- the tunnel mouth at the left end. The tunnel glow is visible from the
	-- platform but the drop keeps it out of reach.
	local trackBed =
		newPart(folder, "TrackBed", Vector3.new(80, 0.3, 10.4), CFrame.new(0, -2.45, -12.2), color(18, 20, 25))
	trackBed.CanCollide = false
	local railA =
		newPart(folder, "RailsA", Vector3.new(80, 0.18, 0.18), CFrame.new(0, -2.2, -9.6), steel, Enum.Material.Metal)
	railA.CanCollide = false
	local railB =
		newPart(folder, "RailsB", Vector3.new(80, 0.18, 0.18), CFrame.new(0, -2.2, -13.2), steel, Enum.Material.Metal)
	railB.CanCollide = false
	local trenchWall =
		-- Round 44: the retaining wall now meets the track bed back edge (z -17.4).
		newPart(folder, "TrenchWall", Vector3.new(80, 7, 0.8), CFrame.new(0, -0.6, -17.8), color(24, 28, 36))
	trenchWall.CanCollide = false
	MaterialLibrary.applyMaterial(trenchWall, "soot_stone", color(92, 108, 132))
	local tunnelMouth =
		newPart(folder, "TunnelMouth", Vector3.new(0.5, 7.4, 10), CFrame.new(-36.4, -0.5, -11.4), color(3, 6, 12))
	tunnelMouth.CanCollide = false
	local tunnelArch = newPart(
		folder,
		"TunnelArch",
		Vector3.new(1.2, 0.9, 11),
		CFrame.new(-36.2, 3.65, -11.4),
		color(30, 34, 44),
		Enum.Material.Concrete
	)
	tunnelArch.CanCollide = false
	local tunnelGlow = newPart(
		folder,
		"TunnelGlow",
		Vector3.new(0.16, 1.6, 5.6),
		CFrame.new(-36.1, 0.2, -11.4),
		cyan,
		Enum.Material.Neon
	)
	tunnelGlow.Transparency = 0.55
	tunnelGlow.CanCollide = false

	-- ------------------------------------------------------------ train shed
	-- Long shed roof over the platform and bay, two cross beams and four pillars
	-- that break sight lines across the deck. Pillars never block movement: the
	-- server clamp still owns the arena bounds.
	local roof = newPart(
		folder,
		"ShedRoof",
		Vector3.new(58, 0.6, 32.8),
		CFrame.new(0, 12.5, 2.6),
		color(26, 30, 38),
		Enum.Material.Concrete
	)
	MaterialLibrary.applyMaterial(roof, "soot_stone", color(78, 92, 114))
	newPart(folder, "ShedBeamA", Vector3.new(58, 0.6, 0.7), CFrame.new(0, 11.85, -4.0), charcoal, Enum.Material.Metal)
	newPart(folder, "ShedBeamB", Vector3.new(58, 0.6, 0.7), CFrame.new(0, 11.85, 8.0), charcoal, Enum.Material.Metal)
	for i, x in { -22, -7.5, 7.5, 22 } do
		local pillar = newPart(
			folder,
			`Pillar{i}`,
			Vector3.new(1.0, 11.8, 1.0),
			CFrame.new(x, 5.9, -4.4),
			color(32, 40, 54),
			Enum.Material.Concrete
		)
		pillar.CanCollide = false
	end

	-- Four cold shed lamps. The client kills them one at a time as the waves land
	-- (20, 85, 150, 215), so the platform darkens while the kiosk stays gold.
	local lampXs = { -21, -7, 7, 21 }
	for i, x in lampXs do
		local lamp = newPart(
			folder,
			`ShedLamp{i}`,
			Vector3.new(4.2, 0.24, 0.8),
			-- Round 44: lamps hung at y 11.2 with nothing above them (0.88 under
			-- the roof, 0.23 under the beams). They now sit on the roof underside
			-- (roof bottom 12.2, lamp half height 0.12).
			CFrame.new(x, 12.08, 2.2),
			coldWhite,
			Enum.Material.Neon
		)
		lamp.Transparency = 0.05
		lamp.CanCollide = false
		lamp.CastShadow = false
		addLight(lamp, "LampLight", 32, 1.45, color(190, 216, 255))
	end

	-- Warm rim lane. The cold shed lamps die wave by wave; this amber strip and
	-- its light stay on, so the platform edge, the Silt hoods and the floor
	-- puddle keep a warm key against the cold bay and a readable silhouette.
	local rimStrip = newPart(
		folder,
		"RimStrip",
		Vector3.new(40, 0.14, 0.2),
		CFrame.new(0, 9.6, 9.5),
		color(255, 190, 120),
		Enum.Material.Neon
	)
	rimStrip.Transparency = 0.1
	rimStrip.CanCollide = false
	rimStrip.CastShadow = false
	addLight(rimStrip, "RimLight", 36, 1.3, color(255, 186, 116))
	local hallGlow = newPart(
		folder,
		"HallGlow",
		Vector3.new(0.12, 0.3, 5.6),
		CFrame.new(31.6, 3.2, 6),
		color(255, 176, 104),
		Enum.Material.Neon
	)
	hallGlow.Transparency = 0.15
	hallGlow.CanCollide = false
	hallGlow.CastShadow = false
	addLight(hallGlow, "HallLight", 26, 0.9, color(255, 170, 100))

	-- ------------------------------------------------------------ the bay
	-- Carriage shell behind the old doorway line: interior z -13.5..-7.9, floor
	-- top y = 0, open doorway at x -2.5..2.5. Keeps the server clamps and wave
	-- points (CarriageFront, CarriageRear, doorInside, doorOutside) unchanged.
	newPart(folder, "BayFloor", Vector3.new(24, 0.4, 5.6), CFrame.new(0, -0.2, -10.7), color(40, 42, 48))
	newPart(folder, "BayBack", Vector3.new(24, 6.2, 0.4), CFrame.new(0, 3.1, -13.5), color(38, 40, 46))
	newPart(folder, "BaySideL", Vector3.new(0.4, 6.2, 5.6), CFrame.new(-11.8, 3.1, -10.7), color(32, 34, 40))
	newPart(folder, "BaySideR", Vector3.new(0.4, 6.2, 5.6), CFrame.new(11.8, 3.1, -10.7), color(32, 34, 40))
	local bayNearL =
		newPart(folder, "BayNearL", Vector3.new(9.5, 6.2, 0.4), CFrame.new(-7.25, 3.1, -7.9), color(38, 40, 46))
	newPart(folder, "BayNearR", Vector3.new(9.5, 6.2, 0.4), CFrame.new(7.25, 3.1, -7.9), color(38, 40, 46))
	local bayWindow = newPart(
		folder,
		"BayWindow",
		Vector3.new(7, 2.4, 0.12),
		CFrame.new(0, 4.2, -13.27),
		color(96, 152, 200),
		Enum.Material.Neon
	)
	bayWindow.Transparency = 0.15
	bayWindow.CanCollide = false
	addLight(bayWindow, "BayLight", 22, 1.0, color(150, 200, 255))
	newPart(folder, "Cupboard", Vector3.new(5, 2.4, 0.5), CFrame.new(8, 1.2, -13.1), steel)
	-- Round 87: three cold blue mouths for the Trial Two entry points that had none:
	-- CarriageFront (bay doorway threshold), CarriageRear (bay right wall base) and
	-- SpanEdge (far deck step edge). Neon cold blue (120, 190, 255) hot inside.
	-- Round 91: lengthened threshold strip across the bay front base (x -5.5..5.5) so
	-- it shows on both sides of the Bearer from the spawn camera.
	local frontMouth = newPart(
		folder,
		"FrontDoorMouth",
		Vector3.new(11.0, 0.1, 0.7),
		CFrame.new(0, 0.06, -7.72),
		Color3.fromRGB(120, 190, 255),
		Enum.Material.Neon
	)
	frontMouth.CanCollide = false
	frontMouth.CastShadow = false
	local rearMouth = newPart(
		folder,
		"RearDoorMouth",
		Vector3.new(0.12, 1.8, 2.6),
		CFrame.new(11.55, 0.9, -10.7),
		Color3.fromRGB(120, 190, 255),
		Enum.Material.Neon
	)
	rearMouth.CanCollide = false
	rearMouth.CastShadow = false
	addLight(rearMouth, "RearMouthLight", 8, 1.6, Color3.fromRGB(120, 190, 255))
	local spanMouth = newPart(
		folder,
		"SpanEdgeMouth",
		Vector3.new(0.5, 0.08, 8),
		CFrame.new(13.0, 0.05, -4),
		Color3.fromRGB(120, 190, 255),
		Enum.Material.Neon
	)
	spanMouth.CanCollide = false
	spanMouth.CastShadow = false
	addLight(spanMouth, "SpanEdgeLight", 8, 1.6, Color3.fromRGB(120, 190, 255))

	-- Station name board on the bay wall beside the old doorway, facing the
	-- platform: dark enamel field, gold rim, cyan line name and gold station
	-- name. Drawn on the wall that already exists.
	local signs = TextData.TrialTwo.Signs
	local baySign = addSurface(bayNearL, "BayStationSign", Enum.NormalId.Back, 48, 0.25)
	local board =
		addFrame(baySign, "Board", UDim2.fromScale(0.14, 0.28), UDim2.fromScale(0.72, 0.36), color(7, 12, 20), 0.05)
	local boardRim = Instance.new("UIStroke")
	boardRim.Color = gold
	boardRim.Transparency = 0.35
	boardRim.Thickness = 2
	boardRim.Parent = board
	addFrame(board, "Rule", UDim2.fromScale(0.08, 0.33), UDim2.fromScale(0.84, 0.02), gold, 0.2)
	addLabel(
		board,
		"Line",
		signs.Line,
		UDim2.fromScale(0.08, 0.08),
		UDim2.fromScale(0.84, 0.2),
		Enum.Font.Code,
		color(150, 210, 240)
	)
	addLabel(
		board,
		"Station",
		signs.Station,
		UDim2.fromScale(0.06, 0.42),
		UDim2.fromScale(0.88, 0.46),
		Enum.Font.GothamBold,
		gold
	)

	-- ------------------------------------------------------------ kiosk
	-- Kiosk at the platform end (right): body, roof, gold rule and hatch, cyan
	-- sign and low shelf. The gold rule carries the one gold light of the space.
	local kioskPos = Vector3.new(24, 0, 12)
	local kioskBody = newPart(folder, "KioskBody", Vector3.new(4.4, 3, 3), CFrame.new(24, 1.5, 12), charcoal)
	MaterialLibrary.applyMaterial(kioskBody, "steel_plate_rust", color(120, 132, 148))
	newPart(folder, "KioskRoof", Vector3.new(5, 0.3, 3.6), CFrame.new(24, 3.15, 12), color(22, 24, 29))
	local kioskRule =
		newPart(folder, "KioskRule", Vector3.new(4.6, 0.16, 0.18), CFrame.new(24, 2.8, 10.42), gold, Enum.Material.Neon)
	addLight(kioskRule, "KioskLight", 16, 1.5, gold)
	newPart(
		folder,
		"KioskHatch",
		Vector3.new(2.8, 0.72, 0.1),
		CFrame.new(24, 2.02, 10.46),
		color(255, 196, 120),
		Enum.Material.Neon
	)
	local kioskSign =
		-- Round 44: the sign floats 0.25 above the kiosk roof. It now sits on the
		-- roof top (3.3) at the front lip (z 11).
		newPart(folder, "KioskSign", Vector3.new(3.6, 0.9, 0.14), CFrame.new(24, 3.75, 11), cyan, Enum.Material.Neon)
	newPart(folder, "KioskShelf", Vector3.new(4.8, 0.15, 0.8), CFrame.new(24, 1.4, 10.2), steel)
	-- Kiosk sign lettering on both faces of the neon board: dark glass field,
	-- cyan line name and gold KIOSK, drawn on the sign part that already exists.
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local tag = if face == Enum.NormalId.Front then "Front" else "Back"
		local signGui = addSurface(kioskSign, `KioskSign{tag}`, face, 96, 0.2)
		local field =
			addFrame(signGui, "Field", UDim2.fromScale(0.05, 0.1), UDim2.fromScale(0.9, 0.8), color(7, 14, 24), 0.04)
		local fieldStroke = Instance.new("UIStroke")
		fieldStroke.Color = cyan
		fieldStroke.Transparency = 0.25
		fieldStroke.Thickness = 2
		fieldStroke.Parent = field
		addLabel(
			field,
			"Line",
			signs.Line,
			UDim2.fromScale(0.06, 0.08),
			UDim2.fromScale(0.88, 0.3),
			Enum.Font.Code,
			color(150, 210, 240)
		)
		addLabel(
			field,
			"Kiosk",
			signs.Kiosk,
			UDim2.fromScale(0.06, 0.36),
			UDim2.fromScale(0.88, 0.58),
			Enum.Font.GothamBold,
			gold
		)
	end

	-- One bench on the left and one wet puddle that catches the neon.
	newPart(folder, "Bench", Vector3.new(6, 0.7, 1.4), CFrame.new(-15, 0.35, 16), steel)
	local puddle = newPart(folder, "Puddle", Vector3.new(5.2, 0.04, 3.6), CFrame.new(7, 0.03, 9.5), color(34, 50, 76))
	puddle.Reflectance = 0.85
	puddle.Transparency = 0.28
	puddle.CanCollide = false

	-- ------------------------------------------------------------ ash, mist, flare
	-- Ambient fine ash, and the shared dark-mote burst for hits and deaths.
	-- One emitter for both jobs: it drifts at the arena centre and Emit() uses
	-- the part's pose at the moment of the call. LightInfluence 1 means the
	-- lamps pick the motes out; without a lamp they stay near black.
	local ambient = TrialData.Ambient
	local ashHome = CFrame.new(ambient.AshPoint[1], ambient.AshPoint[2], ambient.AshPoint[3])
	local ashPart = newPart(folder, "AshPuff", Vector3.new(0.5, 0.5, 0.5), ashHome, color(22, 24, 27))
	ashPart.Transparency = 1
	ashPart.CanCollide = false
	-- Round 55: one slow dust lane across the platform instead of a random ash
	-- field: a narrow band of pale motes drifting along +X at chest height
	-- where the shed lamps and rim strip pick them out. About 30 motes alive
	-- against the old field's 60, all on the same slow path.
	local ashEmitter = Instance.new("ParticleEmitter")
	ashEmitter.Name = "Ash"
	ashEmitter.Rate = ambient.AshRate
	ashEmitter.Lifetime = NumberRange.new(ambient.AshLifetime[1], ambient.AshLifetime[2])
	ashEmitter.Speed = NumberRange.new(ambient.AshSpeed[1], ambient.AshSpeed[2])
	ashEmitter.SpreadAngle = Vector2.new(ambient.AshSpread[1], ambient.AshSpread[2])
	ashEmitter.EmissionDirection = Enum.NormalId.Right
	ashEmitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, ambient.AshSize[1]),
		NumberSequenceKeypoint.new(0.5, ambient.AshSize[2]),
		NumberSequenceKeypoint.new(1, ambient.AshSize[1] * 0.6),
	})
	ashEmitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.18, 0.58),
		NumberSequenceKeypoint.new(0.6, 0.5),
		NumberSequenceKeypoint.new(1, 1),
	})
	ashEmitter.Color = ColorSequence.new(color(214, 198, 170))
	ashEmitter.LightEmission = 0
	ashEmitter.LightInfluence = 1
	ashEmitter.Rotation = NumberRange.new(0, 360)
	ashEmitter.RotSpeed = NumberRange.new(-6, 6)
	ashEmitter.Acceleration = Vector3.new(0.015, 0.01, 0.03)
	ashEmitter.Parent = ashPart

	-- Low ground mist: one emitter, kept at ankle height, under knee height.
	local mistCFrame = CFrame.new(ambient.MistPoint[1], ambient.MistPoint[2], ambient.MistPoint[3])
	local mistPart = newPart(folder, "GroundMist", Vector3.new(46, 0.08, 22), mistCFrame, color(90, 110, 135))
	mistPart.Transparency = 1
	mistPart.CanCollide = false
	local mistEmitter = Instance.new("ParticleEmitter")
	mistEmitter.Name = "Mist"
	mistEmitter.Rate = ambient.MistRate
	mistEmitter.Lifetime = NumberRange.new(ambient.MistLifetime[1], ambient.MistLifetime[2])
	mistEmitter.Speed = NumberRange.new(ambient.MistSpeed[1], ambient.MistSpeed[2])
	mistEmitter.SpreadAngle = Vector2.new(180, 180)
	mistEmitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, ambient.MistSize[1]),
		NumberSequenceKeypoint.new(1, ambient.MistSize[2]),
	})
	mistEmitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.9),
		NumberSequenceKeypoint.new(0.5, 0.82),
		NumberSequenceKeypoint.new(1, 1),
	})
	mistEmitter.Color = ColorSequence.new(color(90, 110, 135))
	mistEmitter.LightEmission = 0
	mistEmitter.LightInfluence = 1
	mistEmitter.EmissionDirection = Enum.NormalId.Top
	mistEmitter.Parent = mistPart

	-- Flare: a floor circle at the stun radius, a gold burst ball with one hard
	-- light, and one smoke emitter. All start hidden; the server moves them when
	-- a flare goes off and TrialEffects animates the fade on the client.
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
	local flareLight = addLight(flareCore, "FlareLight", 5, 0, color(255, 188, 104))
	-- Round 55: thicker blast smoke: a faster, wider, longer-lived plume with a
	-- gold-lit head that cools to grey. Same one emitter, same zero idle rate.
	local flareSmoke = Instance.new("ParticleEmitter")
	flareSmoke.Name = "FlareSmoke"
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

	-- Round 55: gold deck light with two jobs and no extra part. TrialEffects
	-- pulses it when the Warden spawns and settles it warm after the 150 s break.
	local deckLight = addLight(farFloor, "DeckLight", 44, 0, color(255, 200, 100))

	local parts = 0
	local lights = 0
	local emitters = 0
	for _, child in folder:GetDescendants() do
		if child:IsA("BasePart") then
			parts += 1
		elseif child:IsA("Light") then
			lights += 1
		elseif child:IsA("ParticleEmitter") then
			emitters += 1
		end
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
	local points: { [string]: Vector3 } = {
		CarriageFront = Vector3.new(-10.5, 0, -10.7),
		CarriageRear = Vector3.new(10.5, 0, -10.7),
		PlatformLeft = Vector3.new(-25, 0, 4),
		PlatformRight = Vector3.new(25, 0, 4),
		-- Round 50: far-deck points for waves 3 and 4.
		SpanEdge = Vector3.new(14.5, 0, -4),
		KioskEnd = Vector3.new(27, 0, 13),
		HallEnd = Vector3.new(28, 0, 6),
		FarBack = Vector3.new(22, 0, 16),
		-- Round 106: run points along the burning-platform lane (data only).
		RunA = Vector3.new(-10, 0, 2),
		RunB = Vector3.new(-8, 0, 6),
		RunC = Vector3.new(-4, 0, 4),
		RunD = Vector3.new(4, 0, 2),
		RunE = Vector3.new(6, 0, 6),
		RunF = Vector3.new(10, 0, 4),
		RunG = Vector3.new(14, 0, 2),
		RunH = Vector3.new(16, 0, 6),
		RunI = Vector3.new(20, 0, 4),
		RunJ = Vector3.new(18, 0, 6),
		RunK = Vector3.new(22, 0, 2),
		RunL = Vector3.new(24, 0, 5),
	}
	local worldPoints: { [string]: Vector3 } = {}
	for key, value in points do
		worldPoints[key] = worldPos(value)
	end

	return {
		folder = folder,
		origin = site,
		spawn = site * CFrame.new(0, 3, 4),
		-- Round 51: co-op slots. Slot 0 is today's solo spawn; slots 1 to 3 are
		-- still on the near deck, clear of the bay, the bench, the puddle and the
		-- gap. farSpawns slot 0 is today's far spawn; slots 1 to 3 are clear of
		-- the kiosk and the hall glow.
		spawns = {
			site * CFrame.new(0, 3, 4),
			site * CFrame.new(-5, 3, 4),
			site * CFrame.new(5, 3, 4),
			site * CFrame.new(0, 3, 9),
		},
		farSpawn = site * CFrame.new(20, 3, 8),
		farSpawns = {
			site * CFrame.new(20, 3, 8),
			site * CFrame.new(16, 3, 6),
			site * CFrame.new(24, 3, 5),
			site * CFrame.new(18, 3, 14),
		},
		doorOutside = worldPos(Vector3.new(0, 0, -6.4)),
		doorInside = worldPos(Vector3.new(0, 0, -9.4)),
		points = worldPoints,
		kiosk = worldPos(kioskPos),
		evenSpan = evenSpan,
		nearParts = { nearFloor, nearStripe, nearEdge, evenSpan },
		-- Round 50: bounds for dodge and knockback (TrialLogic.boundsRoom). Round
		-- 49 had no bounds here, so TrialService.clearRun errored on Trial Two.
		-- Whole platform before the break (deck plus carriage bay), far deck after.
		bounds = worldBounds({
			minX = -32,
			maxX = 32,
			minZ = -13,
			maxZ = 19,
			floorY = 0,
			ceilY = 16,
		}),
		farBounds = worldBounds({
			minX = 13,
			maxX = 32,
			minZ = -7,
			maxZ = 19,
			floorY = 0,
			ceilY = 16,
		}),
		ashPart = ashPart,
		ashEmitter = ashEmitter,
		ashHome = site * ashHome,
		mistPart = mistPart,
		mistEmitter = mistEmitter,
		flareZone = flareZone,
		flareCore = flareCore,
		flareLight = flareLight,
		flareSmoke = flareSmoke,
		rimLight = folder:FindFirstChild("RimLight", true) :: PointLight,
		deckLight = deckLight,
		parts = parts,
		lights = lights,
		emitters = emitters,
	}
end

-- Build one enemy from a look table. Round 6 rigs:
--   Silt 12 parts: body, hem, hood, dark visor, two pale marks, two shoulders,
--        two long arms and two stumpy legs. No lights, emitters or meshes.
--   Loam 16 parts: adds a brow tell, two heavy fists, two thick legs and a
--        hunched back slab. No lights, emitters or meshes.
local function buildEnemy(parent: Instance, index: number, modelName: string, look: any, heavy: boolean): SiltRig
	local model = Instance.new("Model")
	model.Name = `{modelName}{index}`

	local bodyColor = color(look.BodyColor[1] * 255, look.BodyColor[2] * 255, look.BodyColor[3] * 255)
	local hemColor = color(look.HemColor[1] * 255, look.HemColor[2] * 255, look.HemColor[3] * 255)
	local markColor = color(look.MarkColor[1] * 255, look.MarkColor[2] * 255, look.MarkColor[3] * 255)
	local visorColor = color(look.VisorColor[1] * 255, look.VisorColor[2] * 255, look.VisorColor[3] * 255)

	local bodyMaterial = if heavy then Enum.Material.Limestone else Enum.Material.Fabric
	local limbMaterial = if heavy then Enum.Material.Limestone else Enum.Material.Fabric

	local body = newPart(
		model,
		"Body",
		Vector3.new(look.BodySize[1], look.BodySize[2], look.BodySize[3]),
		CFrame.new(0, 0, 0),
		bodyColor
	)
	body.CanCollide = false
	body.Massless = true
	-- Wet clay: fabric for the drift, pale stone for the heavy Loam.
	body.Material = bodyMaterial
	body.Reflectance = if heavy then 0.06 else 0.18

	local hem = newPart(
		model,
		"Hem",
		Vector3.new(look.HemSize[1], look.HemSize[2], look.HemSize[3]),
		CFrame.new(0, -0.32, 0.1),
		hemColor
	)
	hem.CanCollide = false
	hem.CanQuery = false
	hem.Massless = true
	-- Wet mud skirt: darker, wetter than the body.
	hem.Material = Enum.Material.Mud
	hem.Reflectance = 0.3

	local hood = newPart(
		model,
		"Hood",
		Vector3.new(look.HoodSize[1], look.HoodSize[2], look.HoodSize[3]),
		CFrame.new(look.HoodOffset[1], look.HoodOffset[2], look.HoodOffset[3]),
		bodyColor
	)
	hood.CanCollide = false
	hood.CanQuery = false
	hood.Massless = true
	hood.Material = bodyMaterial
	hood.Reflectance = if heavy then 0.06 else 0.18

	-- Dark inner hood. It sits in the hood mouth and gives the face depth, so
	-- the pale marks read as eyes from across the room.
	local visor = newPart(
		model,
		"Visor",
		Vector3.new(look.VisorSize[1], look.VisorSize[2], look.VisorSize[3]),
		CFrame.new(look.VisorOffset[1], look.VisorOffset[2], look.VisorOffset[3]),
		visorColor
	)
	visor.CanCollide = false
	visor.CanQuery = false
	visor.Massless = true
	visor.Material = Enum.Material.SmoothPlastic
	visor.Reflectance = 0.05

	local function makeLimb(
		name: string,
		size: { number },
		x: number,
		y: number,
		z: number,
		partColor: Color3,
		material: Enum.Material,
		roll: number?
	): BasePart
		local cf = CFrame.new(x, y, z)
		if roll ~= nil then
			cf = cf * CFrame.Angles(0, 0, roll)
		end
		local part = newPart(model, name, Vector3.new(size[1], size[2], size[3]), cf, partColor, material)
		part.CanCollide = false
		part.CanQuery = false
		part.Massless = true
		if material == Enum.Material.SmoothPlastic then
			part.Reflectance = 0.08
		else
			part.Reflectance = if heavy then 0.05 else 0.16
		end
		return part
	end

	-- Rounded mantle shoulders: they widen the top of the silhouette and give
	-- the arms a joint to swing from.
	local shoulderTilt = look.ShoulderTilt or 0.4
	local shoulderColor = hemColor
	local shoulderL = makeLimb(
		"ShoulderL",
		look.ShoulderSize,
		-look.ShoulderOffsetX,
		look.ShoulderOffsetY,
		look.ShoulderOffsetZ,
		shoulderColor,
		limbMaterial,
		shoulderTilt
	)
	local shoulderR = makeLimb(
		"ShoulderR",
		look.ShoulderSize,
		look.ShoulderOffsetX,
		look.ShoulderOffsetY,
		look.ShoulderOffsetZ,
		shoulderColor,
		limbMaterial,
		-shoulderTilt
	)

	-- Long hanging arms. Silt's reach close to the floor; Loam's end in fists.
	local armsColor = hemColor
	local armL = makeLimb(
		"ArmL",
		look.ArmSize,
		-look.ArmOffsetX,
		look.ArmOffsetY,
		look.ArmOffsetZ,
		armsColor,
		limbMaterial,
		0.08
	)
	local armR = makeLimb(
		"ArmR",
		look.ArmSize,
		look.ArmOffsetX,
		look.ArmOffsetY,
		look.ArmOffsetZ,
		armsColor,
		limbMaterial,
		-0.08
	)

	local fistL: BasePart? = nil
	local fistR: BasePart? = nil
	if look.FistSize ~= nil then
		local fistColor =
			color(look.BodyColor[1] * 0.62 * 255, look.BodyColor[2] * 0.62 * 255, look.BodyColor[3] * 0.62 * 255)
		fistL = makeLimb(
			"FistL",
			look.FistSize,
			-look.ArmOffsetX,
			look.ArmOffsetY + look.FistOffsetY,
			look.ArmOffsetZ + look.FistOffsetZ,
			fistColor,
			Enum.Material.SmoothPlastic
		)
		fistR = makeLimb(
			"FistR",
			look.FistSize,
			look.ArmOffsetX,
			look.ArmOffsetY + look.FistOffsetY,
			look.ArmOffsetZ + look.FistOffsetZ,
			fistColor,
			Enum.Material.SmoothPlastic
		)
	end

	-- Stumpy legs: they plant and lift as the enemy walks.
	local legL =
		makeLimb("LegL", look.LegSize, -look.LegOffsetX, look.LegOffsetY, look.LegOffsetZ, bodyColor, Enum.Material.Mud)
	local legR =
		makeLimb("LegR", look.LegSize, look.LegOffsetX, look.LegOffsetY, look.LegOffsetZ, bodyColor, Enum.Material.Mud)

	local parts: { BasePart } = { body, hood, hem, visor, shoulderL, shoulderR, armL, armR, legL, legR }

	-- Pale marks: neon so the two eyes read in the dark at phone distance.
	local marks: { BasePart } = {}
	for i, side in { -1, 1 } do
		local mark = newPart(
			model,
			`Mark{i}`,
			Vector3.new(look.MarkSize[1], look.MarkSize[2], look.MarkSize[3]),
			CFrame.new(side * look.MarkOffsetX, look.MarkOffsetY, look.MarkOffsetZ),
			markColor,
			Enum.Material.Neon
		)
		mark.CanCollide = false
		mark.CanQuery = false
		mark.Massless = true
		mark.Reflectance = 0
		table.insert(marks, mark)
		table.insert(parts, mark)
	end

	if fistL ~= nil then
		table.insert(parts, fistL)
	end
	if fistR ~= nil then
		table.insert(parts, fistR)
	end

	-- A hunched slab on the back: it breaks the boxy back line from the side.
	local hump: BasePart? = nil
	if look.HumpSize ~= nil then
		local humpColor = color(look.HumpColor[1] * 255, look.HumpColor[2] * 255, look.HumpColor[3] * 255)
		local humpPart = makeLimb(
			"Hump",
			look.HumpSize,
			look.HumpOffset[1],
			look.HumpOffset[2],
			look.HumpOffset[3],
			humpColor,
			Enum.Material.Slate
		)
		hump = humpPart
		table.insert(parts, humpPart)
	end

	local brow: BasePart? = nil
	if heavy and look.BrowSize ~= nil then
		local browColor = color(look.BrowColor[1] * 255, look.BrowColor[2] * 255, look.BrowColor[3] * 255)
		local browPart = newPart(
			model,
			"Brow",
			Vector3.new(look.BrowSize[1], look.BrowSize[2], look.BrowSize[3]),
			CFrame.new(look.BrowOffset[1], look.BrowOffset[2], look.BrowOffset[3]),
			browColor
		)
		browPart.CanCollide = false
		browPart.CanQuery = false
		browPart.Massless = true
		browPart.Material = Enum.Material.SmoothPlastic
		brow = browPart
		table.insert(parts, browPart)
	end

	model.PrimaryPart = body
	model.Parent = parent
	return {
		model = model,
		body = body,
		hem = hem,
		marks = marks,
		hood = hood,
		armL = armL,
		armR = armR,
		brow = brow,
		visor = visor,
		shoulderL = shoulderL,
		shoulderR = shoulderR,
		legL = legL,
		legR = legR,
		fistL = fistL,
		fistR = fistR,
		hump = hump,
		parts = parts,
	}
end

-- Build one Silt: 12 parts. A hunched drift figure with long hanging arms, a
-- dark hood mouth and two pale glowing eyes.
function TrialSet.makeSilt(parent: Instance, index: number): SiltRig
	return buildEnemy(parent, index, "Silt", TrialData.SiltLook, false)
end

-- Build one Loam: 16 parts. Broader and slower clay with a heavy brow ridge
-- that turns orange during the windup, heavy fists and a back slab.
function TrialSet.makeLoam(parent: Instance, index: number): SiltRig
	return buildEnemy(parent, index, "Loam", TrialData.LoamLook, true)
end

export type MothRig = {
	model: Model,
	body: BasePart,
	abdomen: BasePart,
	head: BasePart,
	wingL: BasePart,
	wingR: BasePart,
	wing2L: BasePart,
	wing2R: BasePart,
	antennaL: BasePart,
	antennaR: BasePart,
	eyes: { BasePart },
	parts: { BasePart },
}

-- Build one Moth (round 6, 11 parts): fuzzy thorax and abdomen, a small head,
-- two glowing eyes, two pairs of pale dry wings and two thin antennae.
function TrialSet.makeMoth(parent: Instance, index: number): MothRig
	local look = TrialData.MothLook
	local model = Instance.new("Model")
	model.Name = `Moth{index}`

	local bodyColor = color(look.BodyColor[1] * 255, look.BodyColor[2] * 255, look.BodyColor[3] * 255)
	local abdomenColor = color(look.AbdomenColor[1] * 255, look.AbdomenColor[2] * 255, look.AbdomenColor[3] * 255)
	local headColor = color(look.HeadColor[1] * 255, look.HeadColor[2] * 255, look.HeadColor[3] * 255)
	local antennaColor = color(look.AntennaColor[1] * 255, look.AntennaColor[2] * 255, look.AntennaColor[3] * 255)
	local wingColor = color(look.WingColor[1] * 255, look.WingColor[2] * 255, look.WingColor[3] * 255)
	local eyeColor = color(look.EyeColor[1] * 255, look.EyeColor[2] * 255, look.EyeColor[3] * 255)

	local function softPart(
		name: string,
		size: { number },
		x: number,
		y: number,
		z: number,
		partColor: Color3,
		material: Enum.Material
	): BasePart
		local part =
			newPart(model, name, Vector3.new(size[1], size[2], size[3]), CFrame.new(x, y, z), partColor, material)
		part.CanCollide = false
		part.CanQuery = false
		part.Massless = true
		return part
	end

	local body = softPart("Body", look.BodySize, 0, 0, 0, bodyColor, Enum.Material.Fabric)
	body.Reflectance = 0.1
	local abdomen = softPart(
		"Abdomen",
		look.AbdomenSize,
		look.AbdomenOffset[1],
		look.AbdomenOffset[2],
		look.AbdomenOffset[3],
		abdomenColor,
		Enum.Material.Fabric
	)
	abdomen.Reflectance = 0.08
	local head = softPart(
		"Head",
		look.HeadSize,
		look.HeadOffset[1],
		look.HeadOffset[2],
		look.HeadOffset[3],
		headColor,
		Enum.Material.SmoothPlastic
	)
	head.Reflectance = 0.12

	-- Two wing pairs. The upper pair carries the silhouette; the lower pair
	-- sits behind and flaps with a lag, so the wing reads as layered.
	local function makeWing(name: string, size: { number }, x: number, y: number, z: number): BasePart
		local wing = softPart(name, size, x, y, z, wingColor, Enum.Material.Fabric)
		wing.Transparency = 0.12
		wing.Reflectance = 0.16
		return wing
	end
	local wingL = makeWing("WingL", look.WingSize, -look.WingOffsetX, look.WingOffsetY, look.WingOffsetZ)
	local wingR = makeWing("WingR", look.WingSize, look.WingOffsetX, look.WingOffsetY, look.WingOffsetZ)
	local wing2L = makeWing("WingL2", look.Wing2Size, -look.Wing2OffsetX, look.Wing2OffsetY, look.Wing2OffsetZ)
	local wing2R = makeWing("WingR2", look.Wing2Size, look.Wing2OffsetX, look.Wing2OffsetY, look.Wing2OffsetZ)

	-- Thin antennae: the first thing that moves in the wind.
	local antennaL = softPart(
		"AntennaL",
		look.AntennaSize,
		-look.AntennaOffsetX,
		look.AntennaOffsetY,
		look.AntennaOffsetZ,
		antennaColor,
		Enum.Material.SmoothPlastic
	)
	antennaL.Reflectance = 0.2
	local antennaR = softPart(
		"AntennaR",
		look.AntennaSize,
		look.AntennaOffsetX,
		look.AntennaOffsetY,
		look.AntennaOffsetZ,
		antennaColor,
		Enum.Material.SmoothPlastic
	)
	antennaR.Reflectance = 0.2

	local eyes: { BasePart } = {}
	for i, side in { -1, 1 } do
		local eye = newPart(
			model,
			`Eye{i}`,
			Vector3.new(look.EyeSize[1], look.EyeSize[2], look.EyeSize[3]),
			CFrame.new(side * look.EyeOffsetX, look.EyeOffsetY, look.EyeOffsetZ),
			eyeColor,
			Enum.Material.Neon
		)
		eye.CanCollide = false
		eye.CanQuery = false
		eye.Massless = true
		table.insert(eyes, eye)
	end

	model.PrimaryPart = body
	model.Parent = parent
	return {
		model = model,
		body = body,
		abdomen = abdomen,
		head = head,
		wingL = wingL,
		wingR = wingR,
		wing2L = wing2L,
		wing2R = wing2R,
		antennaL = antennaL,
		antennaR = antennaR,
		eyes = eyes,
		parts = {
			body,
			abdomen,
			head,
			wingL,
			wingR,
			wing2L,
			wing2R,
			antennaL,
			antennaR,
			eyes[1],
			eyes[2],
		},
	}
end

return TrialSet
