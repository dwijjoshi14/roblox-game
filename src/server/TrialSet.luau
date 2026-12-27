--!strict
--[[
	TrialSet.luau (server)
	Builds the Trial Two set once, from parts: the Marlow Street platform, one
	open carriage beside it, the kiosk at the platform end, two platform lamps,
	one carriage light, one kiosk light, the flare zone and burst, plus two
	shared air emitters (drifting ash and low ground mist). Trial One's set lives
	in TrialTrain.luau; this platform set keeps the folder name TrialTwoSet.

	Also builds every enemy rig: Silt (7 parts), Loam (8 parts, brow tell) and
	Moth (5 parts, glowing eyes that turn gold on windup), from parts only.

	Phone first: 41 static parts, 7 lights, 3 emitters. Full Trial Two wave:
	117 parts, 7 lights, 3 emitters, inside the 120 part cap.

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
	hood: BasePart,
	armL: BasePart,
	armR: BasePart,
	brow: BasePart?,
	parts: { BasePart },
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
	local existing = Workspace:FindFirstChild("TrialTwoSet")
	if existing then
		existing:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "TrialTwoSet"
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

	-- Ambient fine ash, and the shared dark-mote burst for hits and deaths.
	-- One emitter for both jobs: it drifts at the arena centre and Emit() uses
	-- the part's pose at the moment of the call. LightInfluence 1 means the
	-- lamps pick the motes out; without a lamp they stay near black.
	local ambient = TrialData.Ambient
	local ashHome = CFrame.new(ambient.AshPoint[1], ambient.AshPoint[2], ambient.AshPoint[3])
	local ashPart = newPart(folder, "AshPuff", Vector3.new(0.5, 0.5, 0.5), ashHome, color(22, 24, 27))
	ashPart.Transparency = 1
	ashPart.CanCollide = false
	local ashEmitter = Instance.new("ParticleEmitter")
	ashEmitter.Name = "Ash"
	ashEmitter.Rate = ambient.AshRate
	ashEmitter.Lifetime = NumberRange.new(ambient.AshLifetime[1], ambient.AshLifetime[2])
	ashEmitter.Speed = NumberRange.new(ambient.AshSpeed[1], ambient.AshSpeed[2])
	ashEmitter.SpreadAngle = Vector2.new(180, 180)
	ashEmitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, ambient.AshSize[1]),
		NumberSequenceKeypoint.new(1, ambient.AshSize[2]),
	})
	ashEmitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	ashEmitter.Color = ColorSequence.new(color(40, 44, 50))
	ashEmitter.LightEmission = 0
	ashEmitter.LightInfluence = 1
	ashEmitter.Acceleration = Vector3.new(0, 0.02, 0)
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
	local flareLight = addLight(flareCore, 34, 0, color(255, 214, 130))
	flareLight.Name = "FlareLight"
	local flareSmoke = Instance.new("ParticleEmitter")
	flareSmoke.Name = "FlareSmoke"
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
	}
end

-- Build one enemy from a look table. Silt is 7 parts; Loam adds a heavy brow
-- ridge for its pre-strike tell, for 8 parts total. No lights, no emitters, no meshes.
local function buildEnemy(parent: Instance, index: number, modelName: string, look: any, withBrow: boolean): SiltRig
	local model = Instance.new("Model")
	model.Name = `{modelName}{index}`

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
	-- Wet clay: soft fabric material with a little sheen.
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
	hood.Material = Enum.Material.Fabric
	hood.Reflectance = 0.18

	local function makeArm(name: string, side: number): BasePart
		local arm = newPart(
			model,
			name,
			Vector3.new(look.ArmSize[1], look.ArmSize[2], look.ArmSize[3]),
			CFrame.new(side * look.ArmOffsetX, look.ArmOffsetY, look.ArmOffsetZ),
			hemColor
		)
		arm.CanCollide = false
		arm.CanQuery = false
		arm.Massless = true
		arm.Material = Enum.Material.Fabric
		arm.Reflectance = 0.24
		return arm
	end
	local armL = makeArm("ArmL", -1)
	local armR = makeArm("ArmR", 1)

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

	local brow: BasePart? = nil
	local parts: { BasePart } = { body, hood, hem, armL, armR, marks[1], marks[2] }
	if withBrow and look.BrowSize ~= nil then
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
		parts = parts,
	}
end

-- Build one Silt: a low grey thing with a wet-cloth hem, hood, two arms and two
-- pale face marks. Seven parts, no lights, no emitters, no meshes.
function TrialSet.makeSilt(parent: Instance, index: number): SiltRig
	return buildEnemy(parent, index, "Silt", TrialData.SiltLook, false)
end

-- Build one Loam: broader, darker, slow clay with a heavy brow ridge that turns
-- orange during the windup. Eight parts, no lights, no emitters, no meshes.
function TrialSet.makeLoam(parent: Instance, index: number): SiltRig
	return buildEnemy(parent, index, "Loam", TrialData.LoamLook, true)
end

export type MothRig = {
	model: Model,
	body: BasePart,
	wingL: BasePart,
	wingR: BasePart,
	eyes: { BasePart },
	parts: { BasePart },
}

-- Build one Moth: the Gilded Moth's brood. Dark body, two pale dry wings and two
-- glowing eyes that turn gold on the windup. Five parts, no lights, no emitters,
-- no meshes.
function TrialSet.makeMoth(parent: Instance, index: number): MothRig
	local look = TrialData.MothLook
	local model = Instance.new("Model")
	model.Name = `Moth{index}`

	local bodyColor = color(look.BodyColor[1] * 255, look.BodyColor[2] * 255, look.BodyColor[3] * 255)
	local wingColor = color(look.WingColor[1] * 255, look.WingColor[2] * 255, look.WingColor[3] * 255)
	local eyeColor = color(look.EyeColor[1] * 255, look.EyeColor[2] * 255, look.EyeColor[3] * 255)

	local body = newPart(
		model,
		"Body",
		Vector3.new(look.BodySize[1], look.BodySize[2], look.BodySize[3]),
		CFrame.new(0, 0, 0),
		bodyColor
	)
	body.CanCollide = false
	body.Massless = true
	body.Material = Enum.Material.SmoothPlastic
	body.Reflectance = 0.12

	local function makeWing(name: string, side: number): BasePart
		local wing = newPart(
			model,
			name,
			Vector3.new(look.WingSize[1], look.WingSize[2], look.WingSize[3]),
			CFrame.new(side * look.WingOffsetX, look.WingOffsetY, look.WingOffsetZ),
			wingColor,
			Enum.Material.Fabric
		)
		wing.CanCollide = false
		wing.CanQuery = false
		wing.Massless = true
		wing.Transparency = 0.12
		wing.Reflectance = 0.16
		return wing
	end
	local wingL = makeWing("WingL", -1)
	local wingR = makeWing("WingR", 1)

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
		wingL = wingL,
		wingR = wingR,
		eyes = eyes,
		parts = { body, wingL, wingR, eyes[1], eyes[2] },
	}
end

return TrialSet
