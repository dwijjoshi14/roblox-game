--!strict
--[[
	TrialSet.luau (server)
	Builds the Trial One set once, from parts: the Marlow Street platform, one
	open carriage beside it, the kiosk at the platform end, two platform lamps,
	one carriage light, one kiosk light and one shared ash emitter.

	Phone first: about 26 static parts, 4 lights, 1 emitter. Silt models are
	4 parts each and come from TrialSet.makeSilt (max 10 alive = 40 parts).

	All positions are in studs at TrialData.Site (the origin).
--]]

local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local TrialData = require(Shared:WaitForChild("TrialData"))

local TrialSet = {}

export type SiltRig = {
	model: Model,
	body: BasePart,
	hem: BasePart,
	marks: { BasePart },
}

export type Handles = {
	folder: Folder,
	spawn: CFrame,
	doorOutside: Vector3,
	doorInside: Vector3,
	points: { [string]: Vector3 },
	kiosk: Vector3,
	ashPart: BasePart,
	ashEmitter: ParticleEmitter,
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

local function addLight(part: BasePart, range: number, brightness: number, lightColor: Color3): PointLight
	local light = Instance.new("PointLight")
	light.Range = range
	light.Brightness = brightness
	light.Color = lightColor
	light.Shadows = false
	light.Parent = part
	return light
end

-- Build (or find) the trial set. Safe to call more than once.
function TrialSet.build(): Handles
	local existing = Workspace:FindFirstChild("TrialOneSet")
	if existing then
		existing:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "TrialOneSet"
	folder.Parent = Workspace

	local coldWhite = color(214, 228, 236)
	local charcoal = color(30, 33, 38)
	local dark = color(15, 17, 21)
	local rust = color(181, 96, 42)
	local steel = color(64, 70, 78)
	local glassCold = color(42, 74, 104)
	local cyan = color(79, 195, 247)
	local gold = color(255, 200, 87)

	-- Platform: top surface at y = 0, 56 wide (x) by 26 deep (z from -7 to 19).
	-- Wet platform: low reflectance plastic so the sky, lamps and kiosk sign smear across it.
	local floor = newPart(folder, "PlatformFloor", Vector3.new(56, 2, 26), CFrame.new(0, -1, 6), color(20, 23, 29))
	floor.Reflectance = 0.42
	newPart(folder, "PlatformStripe", Vector3.new(56, 0.08, 1.0), CFrame.new(0, 0.04, -6.2), rust)
	-- Two shallow puddles catch the neon and the lamp cones.
	for i, spot in { { -9, 2.2, 6.2, 4.4 }, { 7, 9.5, 5.2, 3.6 } } do
		local puddle = newPart(
			folder,
			`PlatformPuddle{i}`,
			Vector3.new(spot[3], 0.04, spot[4]),
			CFrame.new(spot[1], 0.03, spot[2]),
			color(34, 50, 76)
		)
		puddle.Reflectance = 0.9
		puddle.Transparency = 0.28
	end
	-- Cold window light from the carriage smeared across the wet floor.
	for i, x in { -8, 0, 8 } do
		local smear = newPart(
			folder,
			`WindowReflection{i}`,
			Vector3.new(4.2, 0.03, 1.5),
			CFrame.new(x, 0.045, -4.6),
			color(120, 168, 214),
			Enum.Material.Neon
		)
		smear.Transparency = 0.74
	end

	-- Backdrop behind the train: closes the tunnel side, keeps the sky off the carriage.
	newPart(folder, "TunnelWall", Vector3.new(60, 16, 1), CFrame.new(0, 8, -16.5), dark)

	-- One carriage alongside the platform. Interior z from -13.5 to -7.9, floor at y = 0.
	newPart(folder, "CarriageFloor", Vector3.new(24, 0.4, 5.6), CFrame.new(0, -0.2, -10.7), color(40, 42, 48))
	newPart(folder, "CarriageRoof", Vector3.new(24, 0.4, 5.6), CFrame.new(0, 6.2, -10.7), color(24, 26, 31))
	newPart(folder, "CarriageWallFar", Vector3.new(24, 6.2, 0.4), CFrame.new(0, 3.1, -13.5), color(38, 40, 46))
	-- Near wall has an open doorway at x = -2.5 to 2.5 so players and Silt can pass.
	newPart(folder, "CarriageWallNearL", Vector3.new(9.5, 6.2, 0.4), CFrame.new(-7.25, 3.1, -7.9), color(38, 40, 46))
	newPart(folder, "CarriageWallNearR", Vector3.new(9.5, 6.2, 0.4), CFrame.new(7.25, 3.1, -7.9), color(38, 40, 46))
	newPart(folder, "CarriageEndL", Vector3.new(0.4, 6.2, 5.6), CFrame.new(-11.8, 3.1, -10.7), color(32, 34, 40))
	newPart(folder, "CarriageEndR", Vector3.new(0.4, 6.2, 5.6), CFrame.new(11.8, 3.1, -10.7), color(32, 34, 40))
	newPart(folder, "CarriageCupboard", Vector3.new(5, 2.4, 0.5), CFrame.new(8, 1.2, -13.1), steel)

	-- Cold window glass on the far wall and the one interior light.
	for i, x in { -8, 0, 8 } do
		newPart(
			folder,
			`CarriageWindow{i}`,
			Vector3.new(6, 2.2, 0.1),
			CFrame.new(x, 4, -13.24),
			glassCold,
			Enum.Material.Neon
		)
	end
	local ceilingLight = newPart(
		folder,
		"CarriageLight",
		Vector3.new(9, 0.12, 0.5),
		CFrame.new(0, 5.9, -10.7),
		coldWhite,
		Enum.Material.Neon
	)
	addLight(ceilingLight, 18, 1.1, coldWhite)

	-- Two platform lamp posts at the back edge, each with a glow halo, a downward
	-- light cone (SpotLight) and a reflection streak on the wet floor.
	for i, x in { -20, 20 } do
		newPart(folder, `LampPost{i}`, Vector3.new(0.3, 8, 0.3), CFrame.new(x, 4, 17), steel)
		local head = newPart(
			folder,
			`LampHead{i}`,
			Vector3.new(0.9, 0.35, 0.9),
			CFrame.new(x, 8.1, 17),
			coldWhite,
			Enum.Material.Neon
		)
		addLight(head, 26, 0.8, coldWhite)
		local halo = newPart(
			folder,
			`LampHalo{i}`,
			Vector3.new(1.8, 1.8, 1.8),
			CFrame.new(x, 8.1, 17),
			coldWhite,
			Enum.Material.Neon
		)
		halo.Shape = Enum.PartType.Ball
		halo.Transparency = 0.8
		local cone = Instance.new("SpotLight")
		cone.Name = "LampCone"
		cone.Face = Enum.NormalId.Bottom
		cone.Angle = 84
		cone.Range = 30
		cone.Brightness = 2.4
		cone.Color = color(196, 220, 255)
		cone.Shadows = false
		cone.Parent = head
		local streak = newPart(
			folder,
			`LampReflection{i}`,
			Vector3.new(0.7, 0.03, 5.2),
			CFrame.new(x, 0.05, 13.4),
			color(170, 200, 240),
			Enum.Material.Neon
		)
		streak.Transparency = 0.62
	end

	-- Kiosk at the platform end (right): body, roof, gold rule, cyan sign.
	local kioskPos = Vector3.new(24, 0, 12)
	newPart(folder, "KioskBody", Vector3.new(4.4, 3, 3), CFrame.new(24, 1.5, 12), charcoal)
	newPart(folder, "KioskRoof", Vector3.new(5, 0.3, 3.6), CFrame.new(24, 3.15, 12), color(22, 24, 29))
	-- Roof lip and a gold rule running the full front, with a thinner gold line above it.
	newPart(folder, "KioskAwning", Vector3.new(5.2, 0.16, 0.9), CFrame.new(24, 3.02, 10.08), color(28, 31, 38))
	newPart(folder, "KioskRule", Vector3.new(4.6, 0.16, 0.18), CFrame.new(24, 2.8, 10.42), gold, Enum.Material.Neon)
	newPart(folder, "KioskRuleThin", Vector3.new(4.6, 0.05, 0.14), CFrame.new(24, 2.6, 10.44), gold, Enum.Material.Neon)
	-- Warm serving hatch behind the counter so the kiosk reads as a lit shop at night.
	newPart(
		folder,
		"KioskHatch",
		Vector3.new(2.8, 0.72, 0.1),
		CFrame.new(24, 2.02, 10.46),
		color(255, 196, 120),
		Enum.Material.Neon
	)
	local sign =
		newPart(folder, "KioskSign", Vector3.new(3.6, 0.9, 0.14), CFrame.new(24, 4.0, 11), cyan, Enum.Material.Neon)
	addLight(sign, 12, 0.8, cyan)
	-- Low counter shelf so the kiosk reads as a shop from the platform.
	newPart(folder, "KioskShelf", Vector3.new(4.8, 0.15, 0.8), CFrame.new(24, 1.4, 10.2), steel)

	-- One bench on the left.
	newPart(folder, "Bench", Vector3.new(6, 0.7, 1.4), CFrame.new(-15, 0.35, 16), steel)

	-- Shared ash burst for Silt deaths: one part, one emitter for the whole set.
	local ashPart = newPart(folder, "AshPuff", Vector3.new(0.5, 0.5, 0.5), CFrame.new(0, 1, 0), color(22, 24, 27))
	ashPart.Transparency = 1
	ashPart.CanCollide = false
	local ashEmitter = Instance.new("ParticleEmitter")
	ashEmitter.Name = "Ash"
	ashEmitter.Rate = 0
	ashEmitter.Lifetime = NumberRange.new(0.45, 0.8)
	ashEmitter.Speed = NumberRange.new(2, 5)
	ashEmitter.SpreadAngle = Vector2.new(70, 70)
	ashEmitter.Size = NumberSequence.new(0.45)
	ashEmitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
	ashEmitter.Color = ColorSequence.new(color(40, 44, 50))
	ashEmitter.LightEmission = 0
	ashEmitter.Parent = ashPart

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

	return {
		folder = folder,
		spawn = CFrame.new(0, 3, 4),
		doorOutside = Vector3.new(0, 0, -6.4),
		doorInside = Vector3.new(0, 0, -9.4),
		points = {
			CarriageFront = Vector3.new(-10.5, 0, -10.7),
			CarriageRear = Vector3.new(10.5, 0, -10.7),
			PlatformLeft = Vector3.new(-25, 0, 4),
			PlatformRight = Vector3.new(25, 0, 4),
		},
		kiosk = kioskPos,
		ashPart = ashPart,
		ashEmitter = ashEmitter,
		parts = parts,
		lights = lights,
		emitters = emitters,
	}
end

-- Build one Silt: a low grey thing with a wet-cloth hem and two pale face marks.
-- Four parts, no lights, no emitters, no meshes.
function TrialSet.makeSilt(parent: Instance, index: number): SiltRig
	local look = TrialData.SiltLook
	local model = Instance.new("Model")
	model.Name = `Silt{index}`

	local bodyColor = color(look.BodyColor[1] * 255, look.BodyColor[2] * 255, look.BodyColor[3] * 255)
	local hemColor = color(look.HemColor[1] * 255, look.HemColor[2] * 255, look.HemColor[3] * 255)
	local markColor = color(look.MarkColor[1] * 255, look.MarkColor[2] * 255, look.MarkColor[3] * 255)

	local body = newPart(
		model,
		"Body",
		Vector3.new(look.BodySize[1], look.BodySize[2], look.BodySize[3]),
		CFrame.new(0, 0, 0),
		bodyColor
	)
	body.CanCollide = false
	body.Massless = true
	-- Wet cloth: soft fabric material with a little sheen.
	body.Material = Enum.Material.Fabric
	body.Reflectance = 0.18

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
	hem.Material = Enum.Material.Fabric
	hem.Reflectance = 0.32

	local marks: { BasePart } = {}
	for i, side in { -1, 1 } do
		local mark = newPart(
			model,
			`Mark{i}`,
			Vector3.new(look.MarkSize[1], look.MarkSize[2], look.MarkSize[3]),
			CFrame.new(side * look.MarkOffsetX, look.MarkOffsetY, look.MarkOffsetZ),
			markColor
		)
		mark.CanCollide = false
		mark.CanQuery = false
		mark.Massless = true
		table.insert(marks, mark)
	end

	model.PrimaryPart = body
	model.Parent = parent
	return { model = model, body = body, hem = hem, marks = marks }
end

return TrialSet
