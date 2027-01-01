--!strict
--[[
	TrialLampFloor.luau (server)
	Builds the Trial Three set, The Lamp Floor, static geometry only. Round 102,
	build step 1 of docs/design/trial-three.md. It lives in its own module so
	Trial Three never edits TrialTrain.luau or TrialSet.luau.

	The place: the square depot room under Pier Nine (44 x 44 studs, floor top
	at y 0). A gold Hearth slab sits at the centre, 8 x 8, with a gold rim.
	Four cold Wick Posts stand near the corners, each with a gold Wick Ring
	around its foot and one cold lens light. Four Floor Gates sit at the middle
	of each wall. One Kiosk stands on the Hearth edge, in front of the spawn,
	so it stays inside the 4 x 4 Hearth after the Night Bell shrinks it.

	No rules yet: no enemies, no Cold, no wick lighting, no timer, no rows in
	TrialData, no menu or hub entry. The set is built only when
	Config.BuildLampFloor is true. That flag is false for players, so nothing
	in the menu or in Trial One or Trial Two changes.

	Sheet: 60 static parts, 7 lights, 3 emitters, 0 new textures. Round 126
	BOS-01 adds the two flare parts, one flare light and one smoke emitter so
	the trial's kiosk flare works live. Walls, roof and floor use
	MaterialLibrary materials only (soot_stone with its existing
	soot_stone_normal id and concrete_wet), so every Texture instance wears an
	existing library albedo. Budget from the plan: 60 parts or fewer, 10 lights
	or fewer, 3 emitters or fewer.
]]

local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local MaterialLibrary = require(Shared:WaitForChild("MaterialLibrary"))
local TrialData = require(Shared:WaitForChild("TrialData"))

local TrialLampFloor = {}

export type WickPostHandle = {
	name: string,
	shaft: Part,
	cap: Part,
	lens: Part,
	light: PointLight,
	ringBars: { Part },
	ringCenter: Vector3,
}

export type GateHandle = {
	name: string,
	mouth: Part,
	arch: Part,
	point: Vector3,
}

export type Handles = {
	folder: Folder,
	origin: CFrame,
	spawn: CFrame,
	spawns: { CFrame },
	points: { [string]: Vector3 },
	kiosk: Vector3,
	hearth: Vector3,
	hearthSlab: Part,
	hearthRim: { Part },
	wickPosts: { WickPostHandle },
	gates: { GateHandle },
	bounds: { minX: number, maxX: number, minZ: number, maxZ: number, floorY: number, ceilY: number },
	ashPart: Part,
	ashEmitter: ParticleEmitter,
	ashHome: CFrame,
	mistPart: Part,
	mistEmitter: ParticleEmitter,
	flareZone: BasePart,
	flareCore: BasePart,
	flareLight: PointLight,
	flareSmoke: ParticleEmitter,
	parts: number,
	lights: number,
	emitters: number,
	textureIds: number,
	textureInstances: number,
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

function TrialLampFloor.build(origin: CFrame?, folderName: string?): Handles
	local setName = folderName or "TrialThreeSet"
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
	local gold = color(255, 200, 87)

	-- ------------------------------------------------------------ floor and Hearth
	local floor = newPart(folder, "LampFloor", Vector3.new(44, 2, 44), CFrame.new(0, -1, 0), color(20, 23, 29))
	floor.Reflectance = 0.38
	MaterialLibrary.applyMaterial(floor, "concrete_wet", color(118, 132, 152))

	-- Hearth: gold slab, top 0.02 above the floor so it never z-fights, 8 x 8.
	-- Later steps shrink this slab and its rim to 4 x 4 at the Night Bell.
	local hearthSlab =
		newPart(folder, "Hearth", Vector3.new(8, 0.12, 8), CFrame.new(0, -0.04, 0), gold, Enum.Material.Neon)
	hearthSlab.Transparency = 0.12
	addLight(hearthSlab, "HearthLight", 16, 1.8, gold)

	local hearthRim: { Part } = {}
	local rimSpecs = {
		-- Round 104: the rim stands 0.3 studs proud so the safe edge reads from
		-- standing height. No new part: the same four bars, taller.
		{ name = "HearthRimN", size = Vector3.new(8.4, 0.3, 0.22), center = Vector3.new(0, 0.16, -4.2) },
		{ name = "HearthRimS", size = Vector3.new(8.4, 0.3, 0.22), center = Vector3.new(0, 0.16, 4.2) },
		{ name = "HearthRimW", size = Vector3.new(0.22, 0.3, 8.4), center = Vector3.new(-4.2, 0.16, 0) },
		{ name = "HearthRimE", size = Vector3.new(0.22, 0.3, 8.4), center = Vector3.new(4.2, 0.16, 0) },
	}
	for _, spec in rimSpecs do
		local bar = newPart(folder, spec.name, spec.size, CFrame.new(spec.center), gold, Enum.Material.Neon)
		bar.Transparency = 0.2
		table.insert(hearthRim, bar)
	end

	-- Four rust guide stripes run from the Hearth out toward the Floor Gates.
	local stripeSpecs = {
		{ name = "FloorStripeN", size = Vector3.new(0.9, 0.06, 16.6), center = Vector3.new(0, 0.03, -12.4) },
		{ name = "FloorStripeS", size = Vector3.new(0.9, 0.06, 16.6), center = Vector3.new(0, 0.03, 12.4) },
		{ name = "FloorStripeW", size = Vector3.new(16.6, 0.06, 0.9), center = Vector3.new(-12.4, 0.03, 0) },
		{ name = "FloorStripeE", size = Vector3.new(16.6, 0.06, 0.9), center = Vector3.new(12.4, 0.03, 0) },
	}
	for _, spec in stripeSpecs do
		local stripe = newPart(folder, spec.name, spec.size, CFrame.new(spec.center), rust)
		stripe.CanCollide = false
	end

	-- ------------------------------------------------------------ walls and roof
	-- Soot stone walls, floor and roof wear the library's existing soot_stone
	-- material (albedo plus its existing soot_stone_normal id in the library),
	-- so the set adds no texture id and no upload.
	local wallN = newPart(
		folder,
		"WallN",
		Vector3.new(45, 10, 1),
		CFrame.new(0, 5, -22.5),
		color(32, 40, 54),
		Enum.Material.Concrete
	)
	MaterialLibrary.applyMaterial(wallN, "soot_stone", color(92, 108, 132))
	local wallS = newPart(
		folder,
		"WallS",
		Vector3.new(45, 10, 1),
		CFrame.new(0, 5, 22.5),
		color(32, 40, 54),
		Enum.Material.Concrete
	)
	MaterialLibrary.applyMaterial(wallS, "soot_stone", color(92, 108, 132))
	local wallW = newPart(
		folder,
		"WallW",
		Vector3.new(1, 10, 44),
		CFrame.new(-22.5, 5, 0),
		color(32, 40, 54),
		Enum.Material.Concrete
	)
	MaterialLibrary.applyMaterial(wallW, "soot_stone", color(92, 108, 132))
	local wallE = newPart(
		folder,
		"WallE",
		Vector3.new(1, 10, 44),
		CFrame.new(22.5, 5, 0),
		color(32, 40, 54),
		Enum.Material.Concrete
	)
	MaterialLibrary.applyMaterial(wallE, "soot_stone", color(92, 108, 132))

	local roof = newPart(
		folder,
		"LampRoof",
		Vector3.new(46, 0.6, 46),
		CFrame.new(0, 10.3, 0),
		color(26, 30, 38),
		Enum.Material.Concrete
	)
	MaterialLibrary.applyMaterial(roof, "soot_stone", color(78, 92, 114))
	newPart(folder, "RoofBeamA", Vector3.new(45, 0.5, 0.7), CFrame.new(0, 9.7, -7), charcoal, Enum.Material.Metal)
	newPart(folder, "RoofBeamB", Vector3.new(45, 0.5, 0.7), CFrame.new(0, 9.7, 7), charcoal, Enum.Material.Metal)

	-- ------------------------------------------------------------ Floor Gates
	-- Four dark mouths with a steel arch, one at the middle of each wall. The
	-- frames sit just inside the wall face; collision is left to the walls.
	local gateSpecs = {
		{
			name = "NorthGate",
			mouthSize = Vector3.new(5, 6, 0.4),
			mouthCF = CFrame.new(0, 3, -21.8),
			archSize = Vector3.new(6, 0.7, 0.5),
			archCF = CFrame.new(0, 6.35, -21.6),
			point = Vector3.new(0, 0, -19.5),
		},
		{
			name = "SouthGate",
			mouthSize = Vector3.new(5, 6, 0.4),
			mouthCF = CFrame.new(0, 3, 21.8),
			archSize = Vector3.new(6, 0.7, 0.5),
			archCF = CFrame.new(0, 6.35, 21.6),
			point = Vector3.new(0, 0, 19.5),
		},
		{
			name = "WestGate",
			mouthSize = Vector3.new(0.4, 6, 5),
			mouthCF = CFrame.new(-21.8, 3, 0),
			archSize = Vector3.new(0.5, 0.7, 6),
			archCF = CFrame.new(-21.6, 6.35, 0),
			point = Vector3.new(-19.5, 0, 0),
		},
		{
			name = "EastGate",
			mouthSize = Vector3.new(0.4, 6, 5),
			mouthCF = CFrame.new(21.8, 3, 0),
			archSize = Vector3.new(0.5, 0.7, 6),
			archCF = CFrame.new(21.6, 6.35, 0),
			point = Vector3.new(19.5, 0, 0),
		},
	}
	local gates: { GateHandle } = {}
	for _, spec in gateSpecs do
		local mouth = newPart(folder, spec.name .. "Mouth", spec.mouthSize, spec.mouthCF, color(3, 6, 12))
		mouth.CanCollide = false
		local arch = newPart(folder, spec.name .. "Arch", spec.archSize, spec.archCF, steel, Enum.Material.Metal)
		arch.CanCollide = false
		table.insert(gates, { name = spec.name, mouth = mouth, arch = arch, point = spec.point })
	end

	-- ------------------------------------------------------------ Wick Posts and rings
	-- Four cold posts near the corners. Each has a dark shaft, a cap, a cold
	-- white Neon lens with one dim cold light, and a gold Wick Ring around the
	-- foot built from four thin bars. Lit state comes in step 4; here every
	-- post stands cold.
	local postSpecs = {
		{ name = "WickPost1", x = 14, z = 14 },
		{ name = "WickPost2", x = -14, z = 14 },
		{ name = "WickPost3", x = 14, z = -14 },
		{ name = "WickPost4", x = -14, z = -14 },
	}
	local wickPosts: { WickPostHandle } = {}
	for _, spec in postSpecs do
		local x, z = spec.x, spec.z
		local shaft = newPart(
			folder,
			spec.name .. "Shaft",
			Vector3.new(0.7, 6, 0.7),
			CFrame.new(x, 3, z),
			charcoal,
			Enum.Material.Metal
		)
		local cap = newPart(
			folder,
			spec.name .. "Cap",
			Vector3.new(1.1, 0.3, 1.1),
			CFrame.new(x, 6.15, z),
			steel,
			Enum.Material.Metal
		)
		local lens = newPart(
			folder,
			spec.name .. "Lens",
			Vector3.new(0.5, 0.9, 0.5),
			CFrame.new(x, 5.55, z),
			coldWhite,
			Enum.Material.Neon
		)
		lens.CanCollide = false
		local light = addLight(lens, spec.name .. "Light", 7, 0.75, coldWhite)
		local ringBars: { Part } = {}
		local ringOffsets = {
			{ size = Vector3.new(3.8, 0.06, 0.22), center = Vector3.new(x, 0.05, z - 1.7) },
			{ size = Vector3.new(3.8, 0.06, 0.22), center = Vector3.new(x, 0.05, z + 1.7) },
			{ size = Vector3.new(0.22, 0.06, 3.4), center = Vector3.new(x - 1.7, 0.05, z) },
			{ size = Vector3.new(0.22, 0.06, 3.4), center = Vector3.new(x + 1.7, 0.05, z) },
		}
		for index, barSpec in ringOffsets do
			local bar = newPart(
				folder,
				spec.name .. "Ring" .. index,
				barSpec.size,
				CFrame.new(barSpec.center),
				gold,
				Enum.Material.Neon
			)
			bar.Transparency = 0.2
			table.insert(ringBars, bar)
		end
		table.insert(wickPosts, {
			name = spec.name,
			shaft = shaft,
			cap = cap,
			lens = lens,
			light = light,
			ringBars = ringBars,
			ringCenter = Vector3.new(x, 0, z),
		})
	end

	-- ------------------------------------------------------------ Kiosk
	-- The Kiosk stands on the Hearth edge at (0, 0, 1.4), inside the 4 x 4
	-- centre that the Hearth shrinks to at the Night Bell. Body, counter and a
	-- gold Neon sign, with one warm gold light.
	local kioskBody = newPart(
		folder,
		"KioskBody",
		Vector3.new(2.2, 3, 1),
		CFrame.new(0, 1.5, 1.4),
		color(30, 36, 46),
		Enum.Material.Metal
	)
	MaterialLibrary.applyMaterial(kioskBody, "steel_plate_rust", color(120, 132, 148))
	local kioskCounter = newPart(
		folder,
		"KioskCounter",
		Vector3.new(2.6, 0.22, 1.5),
		CFrame.new(0, 1.05, 1.25),
		charcoal,
		Enum.Material.Metal
	)
	kioskCounter.CanCollide = false
	local kioskSign =
		newPart(folder, "KioskSign", Vector3.new(2, 0.6, 0.16), CFrame.new(0, 3.25, 1.4), gold, Enum.Material.Neon)
	kioskSign.CanCollide = false
	addLight(kioskSign, "KioskGlow", 9, 1.1, gold)

	-- ------------------------------------------------------------ ash and mist
	-- Two shared air emitters, same shape as the platform's: fine drifting ash
	-- and low ground mist. No hits, no flare pool and no enemies in this step.
	local ashHome = CFrame.new(0, 8, 0)
	local ashPart = newPart(folder, "AshPuff", Vector3.new(0.5, 0.5, 0.5), ashHome, color(22, 24, 27))
	ashPart.Transparency = 1
	ashPart.CanCollide = false
	local ashEmitter = Instance.new("ParticleEmitter")
	ashEmitter.Name = "Ash"
	ashEmitter.Rate = 6
	ashEmitter.Lifetime = NumberRange.new(3.5, 6)
	ashEmitter.Speed = NumberRange.new(0.4, 0.9)
	ashEmitter.SpreadAngle = Vector2.new(15, 15)
	ashEmitter.EmissionDirection = Enum.NormalId.Top
	ashEmitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.08),
		NumberSequenceKeypoint.new(0.5, 0.12),
		NumberSequenceKeypoint.new(1, 0.05),
	})
	ashEmitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, 0.6),
		NumberSequenceKeypoint.new(0.7, 0.55),
		NumberSequenceKeypoint.new(1, 1),
	})
	ashEmitter.Color = ColorSequence.new(color(214, 198, 170))
	ashEmitter.LightEmission = 0
	ashEmitter.LightInfluence = 1
	ashEmitter.Rotation = NumberRange.new(0, 360)
	ashEmitter.RotSpeed = NumberRange.new(-6, 6)
	ashEmitter.Acceleration = Vector3.new(0.015, 0.01, 0.03)
	ashEmitter.Parent = ashPart

	local mistPart =
		newPart(folder, "GroundMist", Vector3.new(44, 0.08, 44), CFrame.new(0, 0.08, 0), color(90, 110, 135))
	mistPart.Transparency = 1
	mistPart.CanCollide = false
	local mistEmitter = Instance.new("ParticleEmitter")
	mistEmitter.Name = "Mist"
	mistEmitter.Rate = 5
	mistEmitter.Lifetime = NumberRange.new(4, 7)
	mistEmitter.Speed = NumberRange.new(0.15, 0.45)
	mistEmitter.SpreadAngle = Vector2.new(180, 180)
	mistEmitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 2),
		NumberSequenceKeypoint.new(1, 5),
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

	-- Round 126 BOS-01: the Lamp Floor now runs live, so it needs the same
	-- flare handles as the other two sets. A signal flare is on this trial's
	-- kiosk list; without these handles fireFlare and room cleanup error.
	-- Two parts, one light, one emitter: 60 parts, 7 lights, 3 emitters.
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

	-- ------------------------------------------------------------ handles and counts
	local points: { [string]: Vector3 } = {
		Hearth = Vector3.new(0, 0, 0),
		Kiosk = Vector3.new(0, 0, 0.4),
		NorthGate = gates[1].point,
		SouthGate = gates[2].point,
		WestGate = gates[3].point,
		EastGate = gates[4].point,
	}
	for _, post in wickPosts do
		points[post.name] = post.ringCenter
	end

	local parts = 0
	local lights = 0
	local emitters = 0
	local textureInstances = 0
	local textureSeen: { [string]: boolean } = {}
	for _, child in folder:GetDescendants() do
		if child:IsA("BasePart") then
			parts += 1
		elseif child:IsA("PointLight") then
			lights += 1
		elseif child:IsA("ParticleEmitter") then
			emitters += 1
		elseif child:IsA("Texture") then
			textureInstances += 1
			textureSeen[child.Texture] = true
		end
	end
	local textureIds = 0
	for _ in textureSeen do
		textureIds += 1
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
	for _, post in wickPosts do
		post.ringCenter = worldPos(post.ringCenter)
	end
	for _, gate in gates do
		gate.point = worldPos(gate.point)
	end
	local worldPoints: { [string]: Vector3 } = {}
	for key, value in points do
		worldPoints[key] = worldPos(value)
	end
	local o = site.Position

	return {
		folder = folder,
		origin = site,
		spawn = site * CFrame.new(0, 3, -1.2),
		spawns = {
			site * CFrame.new(0, 3, -1.2),
			site * CFrame.new(-3, 3, -1.2),
			site * CFrame.new(3, 3, -1.2),
			site * CFrame.new(0, 3, -3),
		},
		points = worldPoints,
		kiosk = worldPos(Vector3.new(0, 0, 0.4)),
		hearth = worldPoints.Hearth,
		hearthSlab = hearthSlab,
		hearthRim = hearthRim,
		wickPosts = wickPosts,
		gates = gates,
		bounds = {
			minX = -21.2 + o.X,
			maxX = 21.2 + o.X,
			minZ = -21.2 + o.Z,
			maxZ = 21.2 + o.Z,
			floorY = o.Y,
			ceilY = 10 + o.Y,
		},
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
		textureIds = textureIds,
		textureInstances = textureInstances,
	}
end

return TrialLampFloor
