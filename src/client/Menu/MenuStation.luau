--!strict
--[[
	MenuStation.luau
	Builds Pier Nine waiting hall at night for the menu scene: the wet quay
	with its empty rails and crates, the open-fronted hall with the brass clock,
	the destination boards, the hanging lamps, the bench and the windows, and
	the harbour below.

	The last train is gone: the rails in the foreground are empty and only the
	ghost echo in MenuBackdrop runs on them.

	Returns the handles MenuScene animates (lamps, clock hands, gold clock
	light and the hub memory).
--]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local MenuData = require(Shared:WaitForChild("MenuData"))
local TextData = require(Shared:WaitForChild("TextData"))
local Theme = require(Shared:WaitForChild("Theme"))
local Kit = require(script.Parent:WaitForChild("MenuKit"))
local MenuTextures = require(script.Parent:WaitForChild("MenuTextures"))
local MenuHub = require(script.Parent:WaitForChild("MenuHub"))
local MenuStationWing = require(script.Parent:WaitForChild("MenuStationWing"))
local HubLogic = require(Shared:WaitForChild("HubLogic"))
local GoldMark = require(Shared:WaitForChild("GoldMark"))

local SITE = Kit.SITE
local CHARCOAL_DARK = Kit.CHARCOAL_DARK
local TRIM_DARK = Kit.TRIM_DARK
local STEEL = Kit.STEEL
local BRASS = Kit.BRASS
local BRASS_LIGHT = Kit.BRASS_LIGHT
local SEAL = Kit.SEAL
local WATER = Kit.WATER
local TOWER_DARK = Kit.TOWER_DARK
local WINDOW_WARM = Kit.WINDOW_WARM
local COLD_LAMP = Kit.COLD_LAMP
local GLASS_TINT = Kit.GLASS_TINT
local GOLD = Kit.GOLD
local PAPER = Kit.PAPER
local RUST = Kit.RUST
local at = Kit.at
local part = Kit.part

type Lamp = { light: PointLight, bulb: Part, halo: Part }

export type StationHandles = {
	set: Model,
	lamps: { Lamp },
	dialCentre: Vector3,
	hourHand: Part,
	minuteHand: Part,
	secondHand: Part,
	clockLight: PointLight,
	hub: MenuHub.HubHandles,
	wing: MenuStationWing.WingHandles,
}

local MenuStation = {}

local function addSurface(parent: Part, face: Enum.NormalId, pixelsPerStud: number, lightInfluence: number): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = pixelsPerStud
	gui.LightInfluence = lightInfluence
	gui.Parent = parent
	return gui
end

function MenuStation.build(
	folder: Instance,
	lowTier: boolean,
	textures: any,
	hubOptions: MenuHub.HubOptions?
): StationHandles
	local set = Instance.new("Model")
	set.Name = "Set"
	set.Parent = folder

	-- ============================================================== wet quay floor
	-- Wet concrete deck: a baked MeshPart clone with its SurfaceAppearance maps,
	-- or a flat Part fallback when the template is missing. Top at y = 0.
	MenuTextures.bakedPart(
		set,
		"Platform",
		"ConcreteWetAlbedo",
		Vector3.new(70, 2, 22),
		at(-1, -1, -1),
		Color3.fromHex("#0D1424")
	)
	part(set, "QuayLip", Vector3.new(70, 2.2, 0.5), at(-1, -1.1, 10.05), TOWER_DARK)
	part(
		set,
		"Water",
		Vector3.new(420, 0.4, 280),
		at(0, -2.8, -14),
		WATER,
		Enum.Material.SmoothPlastic,
		{ Transparency = 0.1, Reflectance = 0.55 }
	)
	part(set, "SafetyLine", Vector3.new(70, 0.05, 0.35), at(-1, 0.03, 9.2), Color3.fromHex("#8A6A1E"))

	-- Worn floor: thin grout lines, a wet sheen slab, glass puddles, dark wear
	-- lanes at the hall mouth and two loose sheets of paper.
	local groutColor = Color3.fromHex("#070C16")
	for _, gz in { -9.6, -5.4, -1.2, 3.0 } do
		part(set, "TileGrout", Vector3.new(58, 0.03, 0.05), at(2, 0.012, gz), groutColor, nil, { Transparency = 0.15 })
	end
	for _, gx in { -24, -12, 0, 12, 24 } do
		part(
			set,
			"TileGrout",
			Vector3.new(0.05, 0.03, 18.6),
			at(gx, 0.012, -1.4),
			groutColor,
			nil,
			{ Transparency = 0.15 }
		)
	end
	part(
		set,
		"WetSheen",
		Vector3.new(62, 0.02, 19),
		at(-1, 0.018, -2.5),
		Color3.fromHex("#0B1426"),
		Enum.Material.Glass,
		{ Transparency = 0.5, Reflectance = 0.35 }
	)
	local puddleSpecs = {
		{ x = -14, z = 1.4, w = 4.8, d = 2.6 },
		{ x = 6, z = 0.4, w = 3.6, d = 2.0 },
		{ x = 20, z = -3.4, w = 4.2, d = 2.2 },
		{ x = 26, z = 5.6, w = 3.0, d = 1.7 },
	}
	for _, spec in puddleSpecs do
		part(
			set,
			"Puddle",
			Vector3.new(spec.w, 0.04, spec.d),
			at(spec.x, 0.03, spec.z),
			Color3.fromHex("#0B1426"),
			Enum.Material.Glass,
			{ Shape = Enum.PartType.Ball, Transparency = 0.25, Reflectance = 0.55 }
		)
	end
	part(
		set,
		"FloorWear",
		Vector3.new(8.5, 0.02, 1.4),
		at(-8, 0.025, 2.5) * CFrame.Angles(0, math.rad(6), 0),
		Color3.fromHex("#05080F"),
		nil,
		{ Transparency = 0.45 }
	)
	part(
		set,
		"FloorWear",
		Vector3.new(6.5, 0.02, 1.2),
		at(10, 0.025, 2.1) * CFrame.Angles(0, math.rad(-9), 0),
		Color3.fromHex("#05080F"),
		nil,
		{ Transparency = 0.5 }
	)
	-- Round 43: a loose sheet on the lit floor at centre read as a white glowing
	-- tile under the PRIMARY button. Moved left, out of the lamp pool, and
	-- toned down so it reads as paper on wet concrete.
	part(
		set,
		"LoosePaper",
		Vector3.new(0.95, 0.025, 0.62),
		at(-14.2, 0.045, -6.4) * CFrame.Angles(0, math.rad(24), 0),
		Color3.fromHex("#B4AFA2")
	)
	part(
		set,
		"LoosePaper",
		Vector3.new(0.9, 0.025, 0.6),
		at(3.4, 0.045, 1.7) * CFrame.Angles(0, math.rad(-32), 0),
		PAPER
	)

	-- ============================================================== foreground: empty rails, crates, posts
	-- The last train is gone. Two steel rails and their sleepers run across the
	-- front of the quay, ending at a buffer stop on the left.
	for _, rz in { 3.4, 5.0 } do
		part(
			set,
			"Rail",
			Vector3.new(90, 0.16, 0.16),
			at(0, 0.12, rz),
			STEEL,
			Enum.Material.Metal,
			{ Reflectance = 0.25 }
		)
	end
	for sleeper = 0, 6 do
		part(set, "Sleeper", Vector3.new(0.3, 0.1, 2.4), at(-30 + sleeper * 10, 0.05, 4.2), TRIM_DARK)
	end
	part(set, "BufferStop", Vector3.new(0.5, 0.6, 2.9), at(-37, 0.45, 4.2), RUST, Enum.Material.Metal)
	part(set, "BufferPost", Vector3.new(0.55, 0.72, 0.55), at(-37.25, 0.36, 4.2), BRASS, Enum.Material.Metal)

	-- Cargo crates stacked by the hall corner: three plain crates and one dark.
	local crateColor = Color3.fromHex("#4A3324")
	local crateDark = Color3.fromHex("#2E2620")
	part(set, "CrateA", Vector3.new(2.2, 2.2, 2.2), at(-18, 1.1, 7.4), crateColor)
	part(set, "CrateB", Vector3.new(1.7, 1.7, 1.7), at(-15.5, 0.85, 7.9), crateDark)
	part(
		set,
		"CrateC",
		Vector3.new(1.5, 1.5, 1.5),
		at(-18.15, 2.95, 7.25) * CFrame.Angles(0, math.rad(12), 0),
		crateDark
	)
	part(set, "CrateD", Vector3.new(2.4, 2.4, 2.4), at(-21.6, 1.2, 6.5) * CFrame.Angles(0, math.rad(-8), 0), crateColor)

	-- Quay bollards along the drop edge.
	for _, bx in { -28, -12, 12, 28 } do
		part(
			set,
			"Bollard",
			Vector3.new(1.05, 0.55, 0.55),
			at(bx, 0.45, 9.35) * CFrame.Angles(0, 0, math.rad(90)),
			STEEL,
			Enum.Material.Metal,
			{ Shape = Enum.PartType.Cylinder }
		)
	end

	-- ============================================================== waiting hall shell
	-- Tiled back wall and the right end wall; the left side is open to the harbour.
	-- Round 43: the hall back wall stays open above the boards. The hub camera
	-- looks past the quay to the harbour sky and the constellation arc; a
	-- full-height tiled wall would hide the arc. The wall shell part stays and
	-- is drawn clear on purpose.
	MenuTextures.bakedPart(
		set,
		"StationWall",
		"StationTileAlbedo",
		Vector3.new(52, 9, 0.6),
		at(5, 4.5, -11.4),
		Color3.fromHex("#1A2030"),
		nil,
		{ Transparency = 1 }
	)
	part(set, "SideWallR", Vector3.new(0.6, 9, 9.8), at(30.85, 4.5, -6.5), Color3.fromHex("#141B2C"))

	-- Canopy roof with edge trims and a ridge under the title sign.
	part(set, "Canopy", Vector3.new(54, 0.35, 10.4), at(5, 8.6, -6.4), CHARCOAL_DARK)
	part(set, "CanopyFascia", Vector3.new(54, 0.55, 0.22), at(5, 8.36, -1.1), CHARCOAL_DARK)
	part(set, "CanopyFascia", Vector3.new(54, 0.5, 0.18), at(5, 8.38, -11.62), CHARCOAL_DARK)
	part(
		set,
		"CanopyTrim",
		Vector3.new(54, 0.06, 0.2),
		at(5, 8.68, -0.95),
		GOLD,
		Enum.Material.Metal,
		{ Transparency = 0.3 }
	)
	part(
		set,
		"CanopyTrim",
		Vector3.new(54, 0.06, 0.2),
		at(5, 8.68, -11.72),
		BRASS,
		Enum.Material.Metal,
		{ Transparency = 0.35 }
	)
	part(set, "RoofRidge", Vector3.new(54, 0.14, 0.5), at(5, 8.86, -6.4), TRIM_DARK, Enum.Material.Metal)

	-- Trusses: post, tie and diagonal brace rows along the open front.
	-- Round 31: the row at x = -8 crossed the constellation in the left sky
	-- pocket at the settled hub framing and the row at x = -18 put its brace
	-- across the same pocket, so the -8 row is gone and the -18 row moved to
	-- -21 (the canopy edge). Rows at 2, 12 and 22 are unchanged.
	-- Round 31: the leftmost lamp moves from x = -12 to x = -16.5 so its halo
	-- globe leaves the left sky pocket. It sat 8 studs from the camera and read
	-- as a dull grey ball across the pocket at phone size.
	local lampXs = { -16.5, 2, 16 }
	for _, lx in { -21, 2, 12, 22 } do
		part(set, "TrussPost", Vector3.new(0.34, 8.6, 0.34), at(lx, 4.3, -1.45), CHARCOAL_DARK, Enum.Material.Metal)
		part(set, "TrussTie", Vector3.new(0.24, 0.24, 9.9), at(lx, 8.28, -6.45), CHARCOAL_DARK, Enum.Material.Metal)
		local from = Vector3.new(SITE.X + lx, 6.5, SITE.Z - 11.1)
		local to = Vector3.new(SITE.X + lx, 8.25, SITE.Z - 1.8)
		local braceLength = (to - from).Magnitude
		part(
			set,
			"TrussBrace",
			Vector3.new(0.16, 0.16, braceLength),
			CFrame.lookAt((from + to) / 2, to),
			CHARCOAL_DARK,
			Enum.Material.Metal
		)
	end

	-- ============================================================== cold hanging lamps
	-- Three cold blue-white lamps under the canopy. They are the working light of
	-- the hall; the gold belongs to the brass clock.
	local lamps: { Lamp } = {}
	for index, lx in lampXs do
		part(set, "LampRod", Vector3.new(0.08, 1.2, 0.08), at(lx, 7.8, -5.2), CHARCOAL_DARK)
		part(
			set,
			"LampShade",
			Vector3.new(0.5, 1.5, 1.5),
			at(lx, 7.1, -5.2) * CFrame.Angles(0, 0, math.rad(90)),
			CHARCOAL_DARK,
			nil,
			{ Shape = Enum.PartType.Cylinder }
		)
		part(
			set,
			"LampRim",
			Vector3.new(0.07, 1.7, 1.7),
			at(lx, 6.87, -5.2) * CFrame.Angles(0, 0, math.rad(90)),
			BRASS,
			Enum.Material.Metal,
			{ Shape = Enum.PartType.Cylinder, Transparency = 0.15 }
		)
		local bulb = part(
			set,
			"LampBulb",
			Vector3.new(0.46, 0.46, 0.46),
			at(lx, 6.82, -5.2),
			COLD_LAMP,
			Enum.Material.Neon,
			{ Shape = Enum.PartType.Ball, Transparency = 0.04 }
		)
		local halo = part(
			set,
			"LampHalo",
			Vector3.new(1.8, 1.8, 1.8),
			at(lx, 6.82, -5.2),
			COLD_LAMP,
			Enum.Material.Neon,
			{ Shape = Enum.PartType.Ball, Transparency = 0.76 }
		)
		local lampLight = Instance.new("PointLight")
		lampLight.Name = "LampLight"
		lampLight.Color = COLD_LAMP
		lampLight.Brightness = 1.25
		lampLight.Range = 18
		lampLight.Shadows = false
		lampLight.Parent = bulb
		table.insert(lamps, { light = lampLight, bulb = bulb, halo = halo })

		-- Dust motes in the lamp cone, on lamps 1 and 3, off on touch only devices.
		if index == 1 or index == 3 then
			local dust = Instance.new("ParticleEmitter")
			dust.Name = "DustMotes"
			dust.Rate = 10
			dust.Lifetime = NumberRange.new(4, 7)
			dust.Speed = NumberRange.new(0.1, 0.4)
			dust.SpreadAngle = Vector2.new(180, 180)
			dust.Acceleration = Vector3.new(0.15, 0.28, 0)
			dust.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.09),
				NumberSequenceKeypoint.new(1, 0.03),
			})
			dust.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.72),
				NumberSequenceKeypoint.new(1, 1),
			})
			dust.Color = ColorSequence.new(COLD_LAMP)
			dust.LightEmission = 1
			dust.LightInfluence = 0
			if textures.Glow ~= "" then
				dust.Texture = textures.Glow
			end
			dust.Enabled = not lowTier
			dust.Parent = bulb
		end
	end
	-- Round 30: the floor reflection under each lamp read as a stray pale slab
	-- when its lamp sat outside the hub frame (bottom left). It keeps the same
	-- part; it is fainter and shifts toward the wet floor tone so it reads as a
	-- glint on wet stone, not a grey board.
	local reflectionTone = COLD_LAMP:Lerp(Color3.fromRGB(26, 40, 66), 0.6)
	for index, lx in lampXs do
		part(
			set,
			"LampReflection",
			Vector3.new(0.55, 0.02, 4.2 - (index % 2) * 0.8),
			at(lx, 0.036, -2.8),
			reflectionTone,
			Enum.Material.Neon,
			{ Transparency = 0.82 }
		)
	end

	-- ============================================================== bench, bin, station sign
	-- Round 36: the harbour bench gets four seat slats and four back slats with
	-- visible gaps, two wood tones, brass edge trim, dark steel side frames and
	-- back posts, arm rests on posts, and a wet glass sheen that matches the
	-- station floor. 21 parts (round 35: 7). No light, emitter or beam is added.
	local benchX = -10.5
	local benchSeatY = 1.5
	local benchWood = RUST
	local benchWoodLight = Color3.fromHex("#9A6238")
	local benchSeatZ = -9.42
	for index, sz in { -9.795, -9.545, -9.295, -9.045 } do
		local slat = part(
			set,
			"BenchSeatSlat",
			Vector3.new(4.02, 0.12, 0.19),
			at(benchX, benchSeatY, sz),
			if index % 2 == 1 then benchWoodLight else benchWood,
			Enum.Material.SmoothPlastic
		)
		slat.Reflectance = 0.08
	end
	part(
		set,
		"BenchLip",
		Vector3.new(4.2, 0.12, 0.1),
		at(benchX, 1.47, -8.93),
		BRASS,
		Enum.Material.Metal,
		{ Transparency = 0.12 }
	)
	for _, side in { -2.02, 2.02 } do
		part(
			set,
			"BenchEdgeTrim",
			Vector3.new(0.08, 0.14, 0.94),
			at(benchX + side, benchSeatY, benchSeatZ),
			BRASS,
			Enum.Material.Metal,
			{ Transparency = 0.2 }
		)
	end
	local benchTilt = CFrame.Angles(math.rad(-8), 0, 0)
	for index, offset in { -0.39, -0.13, 0.13, 0.39 } do
		part(
			set,
			if index == 1 then "BenchBack" else `BenchBackSlat{index}`,
			Vector3.new(4.02, 0.21, 0.1),
			at(benchX, 2.25 + offset, -9.93) * benchTilt,
			if index % 2 == 1 then benchWood else benchWoodLight,
			Enum.Material.SmoothPlastic
		)
	end
	for _, side in { -1.78, 1.78 } do
		part(
			set,
			"BenchBackPost",
			Vector3.new(0.12, 1.18, 0.1),
			at(benchX + side, 2.1, -10.05) * benchTilt,
			CHARCOAL_DARK,
			Enum.Material.Metal
		)
	end
	for _, side in { -1.8, 1.8 } do
		part(
			set,
			"BenchLeg",
			Vector3.new(0.16, 1.5, 1.0),
			at(benchX + side, 0.75, -9.4),
			CHARCOAL_DARK,
			Enum.Material.Metal
		)
	end
	for _, side in { -2.04, 2.04 } do
		part(
			set,
			"BenchArm",
			Vector3.new(0.13, 0.08, 0.92),
			at(benchX + side, 1.96, -9.38),
			BRASS,
			Enum.Material.Metal,
			{ Transparency = 0.1 }
		)
		part(
			set,
			"BenchArmPost",
			Vector3.new(0.09, 0.46, 0.09),
			at(benchX + side, 1.76, -8.96),
			CHARCOAL_DARK,
			Enum.Material.Metal
		)
	end
	part(
		set,
		"BenchSeatSheen",
		Vector3.new(3.98, 0.02, 0.86),
		at(benchX, 1.58, benchSeatZ),
		Color3.fromHex("#0B1426"),
		Enum.Material.Glass,
		{ Transparency = 0.78, Reflectance = 0.35 }
	)
	part(
		set,
		"BenchBackSheen",
		Vector3.new(3.96, 0.82, 0.02),
		at(benchX, 2.25, -9.93) * benchTilt * CFrame.new(0, 0, 0.062),
		Color3.fromHex("#0B1426"),
		Enum.Material.Glass,
		{ Transparency = 0.82, Reflectance = 0.35 }
	)

	-- Rubbish bin between the record board and the quay lamp.
	-- Round 43: moved 1.4 studs left (x 1.8 to 0.4) so it stands whole inside
	-- the 16:9 frame instead of being sliced by the right screen edge.
	part(
		set,
		"BinBody",
		Vector3.new(1.4, 0.9, 0.9),
		at(0.4, 0.7, -10.5) * CFrame.Angles(0, 0, math.rad(90)),
		CHARCOAL_DARK,
		Enum.Material.Metal,
		{ Shape = Enum.PartType.Cylinder }
	)
	part(
		set,
		"BinRim",
		Vector3.new(0.12, 1.04, 1.04),
		at(0.4, 1.44, -10.5) * CFrame.Angles(0, 0, math.rad(90)),
		BRASS,
		Enum.Material.Metal,
		{ Shape = Enum.PartType.Cylinder, Transparency = 0.15 }
	)
	part(set, "BinSlot", Vector3.new(0.5, 0.22, 0.1), at(0.4, 1.12, -10.04), Color3.fromHex("#03060F"))

	-- Station sign on a post at the hall mouth: MARLOW STREET and 21:07.
	local signX = -18.5
	local signZ = -0.4
	part(set, "SignPost", Vector3.new(0.22, 6.6, 0.22), at(signX, 3.3, signZ), CHARCOAL_DARK, Enum.Material.Metal)
	part(set, "SignCollar", Vector3.new(0.5, 0.2, 0.5), at(signX, 0.1, signZ), BRASS, Enum.Material.Metal)
	for _, side in { -1.6, 1.6 } do
		part(
			set,
			"SignBracket",
			Vector3.new(0.12, 0.16, 0.5),
			at(signX + side, 5.75, signZ + 0.18),
			CHARCOAL_DARK,
			Enum.Material.Metal
		)
	end
	local signBoard = part(
		set,
		"Sign",
		Vector3.new(6.0, 1.7, 0.16),
		at(signX, 5.95, signZ + 0.42) * CFrame.Angles(0, math.rad(-8), 0),
		CHARCOAL_DARK
	)
	part(
		set,
		"SignTrim",
		Vector3.new(6.2, 0.08, 0.2),
		at(signX, 6.83, signZ + 0.42),
		GOLD,
		Enum.Material.Metal,
		{ Transparency = 0.2 }
	)
	part(
		set,
		"SignTrim",
		Vector3.new(6.2, 0.08, 0.2),
		at(signX, 5.07, signZ + 0.42),
		GOLD,
		Enum.Material.Metal,
		{ Transparency = 0.2 }
	)
	local signGui = addSurface(signBoard, Enum.NormalId.Back, 60, 0.2)
	local signName = Instance.new("TextLabel")
	signName.BackgroundTransparency = 1
	signName.Size = UDim2.fromScale(1, 0.6)
	signName.Text = MenuData.Menu.Sign.Name
	signName.FontFace = Theme.Font.Holo
	signName.TextColor3 = PAPER
	signName.TextScaled = true
	signName.Parent = signGui
	local signTime = Instance.new("TextLabel")
	signTime.BackgroundTransparency = 1
	signTime.Position = UDim2.fromScale(0, 0.62)
	signTime.Size = UDim2.fromScale(1, 0.32)
	signTime.Text = MenuData.Menu.Sign.Time
	signTime.FontFace = Theme.Font.Mono
	signTime.TextColor3 = GOLD
	signTime.TextScaled = true
	signTime.Parent = signGui

	-- ============================================================== destination boards
	-- Round 38: the Route Board and Trials Board use the Record board language:
	-- dark enamel ground, gold pinstripe and seal header band on a sharper 96
	-- pixels-per-stud SurfaceGui, with Holo headers and names over Mono rows.
	-- Parts, lights, emitters and beams do not change.
	local BOARD_PPS = 96
	local BOARD_GROUND = Color3.fromHex("050A12")
	local BOARD_INK = Color3.fromHex("FFFFFF")
	local BOARD_KICKER = "//  DESTINATIONS"

	local function addBoardCanvas(
		parent: Part,
		widthPx: number,
		heightPx: number,
		titleMain: string,
		kicker: string?
	): SurfaceGui
		local gui = addSurface(parent, Enum.NormalId.Back, BOARD_PPS, 0)
		local ground = Instance.new("Frame")
		ground.Name = "BoardGround"
		ground.BackgroundColor3 = BOARD_GROUND
		ground.BorderSizePixel = 0
		ground.Size = UDim2.fromOffset(widthPx, heightPx)
		ground.ZIndex = 1
		ground.Parent = gui
		local pinstripe = Instance.new("Frame")
		pinstripe.Name = "BoardPinstripe"
		pinstripe.BackgroundTransparency = 1
		pinstripe.BorderSizePixel = 0
		pinstripe.Position = UDim2.fromOffset(8, 8)
		pinstripe.Size = UDim2.fromOffset(widthPx - 16, heightPx - 16)
		pinstripe.ZIndex = 2
		pinstripe.Parent = gui
		local stripe = Instance.new("UIStroke")
		stripe.Color = GOLD
		stripe.Thickness = 2
		stripe.Transparency = 0.1
		stripe.Parent = pinstripe
		local header = Instance.new("Frame")
		header.Name = "BoardHeaderBand"
		header.BackgroundColor3 = SEAL
		header.BorderSizePixel = 0
		header.Position = UDim2.fromOffset(14, 12)
		header.Size = UDim2.fromOffset(widthPx - 28, 68)
		header.ZIndex = 2
		header.Parent = gui
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 6)
		corner.Parent = header
		local headerStroke = Instance.new("UIStroke")
		headerStroke.Color = GOLD
		headerStroke.Thickness = 2
		headerStroke.Transparency = 0.1
		headerStroke.Parent = header
		local title = Instance.new("TextLabel")
		title.Name = "BoardTitle"
		title.BackgroundTransparency = 1
		title.Text = titleMain
		title.FontFace = Theme.Font.Holo
		title.TextColor3 = GOLD
		title.TextYAlignment = Enum.TextYAlignment.Center
		title.ZIndex = 3
		title.Parent = header
		if kicker then
			title.Position = UDim2.fromOffset(36, 0)
			title.Size = UDim2.fromOffset(142, 68)
			title.TextSize = 36
			title.TextXAlignment = Enum.TextXAlignment.Left
			local sub = Instance.new("TextLabel")
			sub.Name = "BoardKicker"
			sub.BackgroundTransparency = 1
			sub.Text = kicker
			sub.FontFace = Theme.Font.Mono
			sub.TextColor3 = GOLD
			sub.TextTransparency = 0.04
			sub.TextYAlignment = Enum.TextYAlignment.Center
			sub.TextXAlignment = Enum.TextXAlignment.Right
			sub.TextSize = 15
			sub.Position = UDim2.fromOffset(178, 0)
			sub.Size = UDim2.fromOffset(widthPx - 246, 68)
			sub.ZIndex = 3
			sub.Parent = header
		else
			title.Position = UDim2.fromOffset(20, 0)
			title.Size = UDim2.fromOffset(widthPx - 68, 68)
			title.TextSize = 38
			title.TextXAlignment = Enum.TextXAlignment.Center
		end
		local pipInset = if kicker then 36 else 44
		for _, dx in { pipInset, widthPx - pipInset } do
			local pip = Instance.new("Frame")
			pip.Name = "BoardHeaderPip"
			pip.BackgroundColor3 = GOLD
			pip.BackgroundTransparency = 0.1
			pip.BorderSizePixel = 0
			pip.AnchorPoint = Vector2.new(0.5, 0.5)
			pip.Position = UDim2.fromOffset(dx, 46)
			pip.Size = UDim2.fromOffset(7, 7)
			pip.Rotation = 45
			pip.ZIndex = 3
			pip.Parent = gui
		end
		return gui
	end

	local function boardRule(parent: SurfaceGui, x: number, y: number, width: number): ()
		local bar = Instance.new("Frame")
		bar.Name = "BoardRule"
		bar.BackgroundColor3 = GOLD
		bar.BackgroundTransparency = 0.58
		bar.BorderSizePixel = 0
		bar.Position = UDim2.fromOffset(x, y)
		bar.Size = UDim2.fromOffset(width, 2)
		bar.ZIndex = 2
		bar.Parent = parent
	end

	local function boardText(
		parent: Instance,
		name: string,
		text: string,
		font: Font,
		color: Color3,
		size: number,
		x: number,
		y: number,
		width: number,
		height: number,
		align: Enum.TextXAlignment,
		transparency: number
	): TextLabel
		local label = Instance.new("TextLabel")
		label.Name = name
		label.BackgroundTransparency = 1
		label.Text = text
		label.FontFace = font
		label.TextColor3 = color
		label.TextTransparency = transparency
		label.TextSize = size
		label.TextXAlignment = align
		label.TextYAlignment = Enum.TextYAlignment.Center
		label.Position = UDim2.fromOffset(x, y)
		label.Size = UDim2.fromOffset(width, height)
		label.ZIndex = 3
		label.Parent = parent
		return label
	end

	-- Left board: the Harbor Line route, with Pier Nine and Marlow Street.
	local routeX = -15.5
	local routeBoard =
		part(set, "RouteBoard", Vector3.new(4.8, 3.2, 0.14), at(routeX, 3.6, -10.98), Color3.fromHex("0F384C"))
	part(set, "RouteFrame", Vector3.new(4.96, 3.36, 0.1), at(routeX, 3.6, -11.02), BRASS, Enum.Material.Metal)
	-- Round 69: thicker band (0.62 high, 5.1 wide) so the gold reads at 568 wide.
	local routeHeader = part(
		set,
		"RouteHeader",
		Vector3.new(5.1, 0.62, 0.2),
		at(routeX, 5.5, -10.96),
		Color3.fromHex("#5A4A2E"),
		Enum.Material.Metal,
		{ Transparency = 0.2 }
	)
	-- Round 72: same addSurface path as the board canvases renders the gold cue.
	local routeCueGui = addSurface(routeHeader, Enum.NormalId.Back, 48, 0)
	routeCueGui.Name = "RouteGoldCue"
	routeCueGui.AlwaysOnTop = true
	routeCueGui.Enabled = false
	-- Round 73: cue is a gold text row (same surface path as the board rows).
	local routeCueText = Instance.new("TextLabel")
	routeCueText.Name = "RouteGoldText"
	routeCueText.BackgroundTransparency = 1
	routeCueText.Size = UDim2.fromScale(1, 1)
	routeCueText.FontFace = Theme.Font.Holo
	routeCueText.Text = "CLAIM"
	routeCueText.TextColor3 = GOLD
	routeCueText.TextScaled = true
	routeCueText.Parent = routeCueGui
	local routeW = 461
	local routeH = 307
	local routeGui = addBoardCanvas(routeBoard, routeW, routeH, MenuData.Menu.RouteBoard.Title, nil)
	routeGui.Name = "RouteText"
	for index, row in MenuData.Menu.RouteBoard.Rows do
		local name, detail = string.match(row, "^(.-)  +(.*)$")
		local rowY = 94 + (index - 1) * 64
		boardText(
			routeGui,
			`RouteName{index}`,
			name or row,
			Theme.Font.Holo,
			if index == 1 then WINDOW_WARM else BOARD_INK,
			28,
			24,
			rowY - 2,
			routeW - 48,
			36,
			Enum.TextXAlignment.Left,
			0
		)
		if detail then
			boardText(
				routeGui,
				`RouteDetail{index}`,
				detail,
				Theme.Font.Mono,
				if index == 1 then GOLD else BOARD_INK,
				20,
				24,
				rowY + 2,
				routeW - 48,
				32,
				Enum.TextXAlignment.Right,
				0
			)
		end
		boardRule(routeGui, 24, rowY + 50, routeW - 48)
	end

	-- Middle board: the Trials as destinations on the Harbor Line.
	local trialX = -9.4
	local trialBoard =
		part(set, "TrialsBoard", Vector3.new(4.2, 3.2, 0.14), at(trialX, 3.6, -10.98), Color3.fromHex("0F384C"))
	part(set, "TrialsFrame", Vector3.new(4.36, 3.36, 0.1), at(trialX, 3.6, -11.02), BRASS, Enum.Material.Metal)
	local trialHeader = part(
		set,
		"TrialsHeader",
		Vector3.new(4.3, 0.3, 0.18),
		at(trialX, 5.34, -10.96),
		Color3.fromHex("#5A4A2E"),
		Enum.Material.Metal,
		{ Transparency = 0.2 }
	)
	local trialW = 403
	local trialH = 307
	local trialGui = addBoardCanvas(trialBoard, trialW, trialH, "TRIALS", BOARD_KICKER)
	trialGui.Name = "TrialsText"
	local trialRows = {
		TextData.Hub.Board.TrialOne,
		TextData.Hub.Board.TrialTwo,
		string.upper(tostring(TextData.Progress.Station2)) .. "  //  HARBOR LINE",
	}
	for index, row in trialRows do
		local rowY = 94 + (index - 1) * 64
		if index < 3 then
			local name, detail = string.match(row, "^(.-):%s+(.*)$")
			boardText(
				trialGui,
				`TrialName{index}`,
				name or row,
				Theme.Font.Holo,
				BOARD_INK,
				24,
				24,
				rowY - 2,
				trialW - 48,
				36,
				Enum.TextXAlignment.Left,
				0
			)
			if detail then
				boardText(
					trialGui,
					`TrialDetail{index}`,
					detail,
					Theme.Font.Mono,
					BOARD_INK,
					17,
					24,
					rowY + 4,
					trialW - 48,
					28,
					Enum.TextXAlignment.Right,
					0.04
				)
			end
		else
			boardText(
				trialGui,
				"TrialRow3",
				row,
				Theme.Font.Mono,
				WINDOW_WARM,
				19,
				24,
				rowY - 2,
				trialW - 48,
				36,
				Enum.TextXAlignment.Left,
				0
			)
		end
		boardRule(trialGui, 24, rowY + 50, trialW - 48)
	end

	-- Round 43: the Route and Trials boards are free-standing brass sign frames
	-- on the quay, so each gets two legs down to the wet floor. Same board
	-- parts, labels and sizes; four new parts ground them.
	for _, postX in { routeX - 2.05, routeX + 2.05, trialX - 1.75, trialX + 1.75 } do
		part(set, "BoardPost", Vector3.new(0.16, 2.0, 0.16), at(postX, 1.0, -11.0), BRASS, Enum.Material.Metal)
	end

	-- ============================================================== the brass clock
	-- The one gold light source of the hall: a brass-rimmed wall clock above the
	-- record board, its face lit warm gold and its hands turning backwards.
	local dialCentre = Vector3.new(SITE.X + 4, 6.35, SITE.Z - 10.78)
	local dialRot = CFrame.Angles(0, math.rad(90), 0)
	part(
		set,
		"DialGlow",
		Vector3.new(0.3, 4.5, 4.5),
		CFrame.new(dialCentre + Vector3.new(0, 0, -0.3)) * dialRot,
		GOLD,
		Enum.Material.Neon,
		{ Shape = Enum.PartType.Cylinder, Transparency = 0.55 }
	)
	part(
		set,
		"DialRim",
		Vector3.new(0.34, 3.95, 3.95),
		CFrame.new(dialCentre + Vector3.new(0, 0, -0.14)) * dialRot,
		BRASS_LIGHT,
		Enum.Material.Metal,
		{ Shape = Enum.PartType.Cylinder, Transparency = 0.05 }
	)
	local dialFace = part(
		set,
		"ClockFace",
		Vector3.new(3.6, 3.6, 0.22),
		CFrame.new(dialCentre),
		Color3.fromHex("#0B1426"),
		Enum.Material.SmoothPlastic
	)
	part(set, "ClockBracket", Vector3.new(0.5, 0.55, 0.55), at(4, 8.35, -10.84), BRASS, Enum.Material.Metal)
	local dialGui = addSurface(dialFace, Enum.NormalId.Back, 64, 0.25)
	dialGui.Name = "Dial"
	for tick = 0, 11 do
		local angle = math.rad(tick * 30)
		local cardinal = tick % 3 == 0
		local mark = Instance.new("Frame")
		mark.AnchorPoint = Vector2.new(0.5, 0.5)
		mark.Position = UDim2.fromScale(0.5 + math.sin(angle) * 0.44, 0.5 - math.cos(angle) * 0.44)
		mark.Size = if cardinal then UDim2.fromOffset(4, 14) else UDim2.fromOffset(2, 7)
		mark.BackgroundColor3 = BRASS_LIGHT
		mark.BorderSizePixel = 0
		mark.Rotation = tick * 30
		mark.Parent = dialGui
	end
	for index, numeral in MenuData.Menu.Numerals do
		local angle = math.rad((index - 1) * 30)
		local label = Instance.new("TextLabel")
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Position = UDim2.fromScale(0.5 + math.sin(angle) * 0.34, 0.5 - math.cos(angle) * 0.34)
		label.Size = UDim2.fromScale(0.17, 0.1)
		label.BackgroundTransparency = 1
		label.Text = numeral
		label.FontFace = Theme.Font.Mono
		label.TextColor3 = BRASS_LIGHT
		label.TextScaled = true
		label.Parent = dialGui
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = 18
		limit.MinTextSize = 8
		limit.Parent = label
	end
	local function dialHand(name: string, length: number, width: number, depth: number, color: Color3): Part
		return part(set, name, Vector3.new(width, length, depth), CFrame.new(dialCentre), color, Enum.Material.Metal)
	end
	local hourHand = dialHand("HourHand", 1.0, 0.16, 0.07, BRASS_LIGHT)
	local minuteHand = dialHand("MinuteHand", 1.5, 0.11, 0.07, PAPER)
	local secondHand = dialHand("SecondHand", 1.8, 0.05, 0.05, GOLD)
	part(
		set,
		"DialHub",
		Vector3.new(0.3, 0.3, 0.3),
		CFrame.new(dialCentre + Vector3.new(0, 0, 0.12)),
		GOLD,
		Enum.Material.Metal,
		{ Shape = Enum.PartType.Ball }
	)
	part(
		set,
		"DialGlass",
		Vector3.new(0.06, 3.8, 3.8),
		CFrame.new(dialCentre + Vector3.new(0, 0, 0.28)) * dialRot,
		GLASS_TINT,
		Enum.Material.Glass,
		{ Shape = Enum.PartType.Cylinder, Transparency = 0.6, Reflectance = 0.35 }
	)
	local clockLight = Instance.new("PointLight")
	clockLight.Name = "DialGlowLight"
	clockLight.Color = GOLD
	clockLight.Brightness = 1.0
	clockLight.Range = 18
	clockLight.Shadows = false
	clockLight.Parent = dialFace

	-- ============================================================== quay lamp by the Watchers
	-- One cold lamp at the far quay end picks the three Watchers out of the night.
	part(set, "QuayLampPost", Vector3.new(0.22, 5.8, 0.22), at(33.2, 2.9, 8.4), CHARCOAL_DARK, Enum.Material.Metal)
	local quayBulb = part(
		set,
		"QuayLampBulb",
		Vector3.new(0.32, 0.32, 0.32),
		at(33.2, 5.72, 8.1),
		COLD_LAMP,
		Enum.Material.Neon,
		{ Shape = Enum.PartType.Ball, Transparency = 0.08 }
	)
	local quayLight = Instance.new("PointLight")
	quayLight.Name = "QuayLampLight"
	quayLight.Color = COLD_LAMP
	quayLight.Brightness = 0.6
	quayLight.Range = 10
	quayLight.Shadows = false
	quayLight.Parent = quayBulb

	-- ============================================================== title sign over the hall
	local titleBoard = part(
		set,
		"TitleSign",
		Vector3.new(15, 2.8, 0.3),
		-- Round 10: the title sign moved right over the canopy so it no longer
		-- sits directly behind the HUD wordmark.
		at(13, 10.9, -9.8) * CFrame.Angles(0, math.rad(-4), 0),
		Color3.fromHex("#071129")
	)
	part(
		set,
		"TitleSignTrim",
		Vector3.new(15.4, 0.14, 0.36),
		at(13, 12.34, -9.8),
		GOLD,
		Enum.Material.Neon,
		{ Transparency = 0.1 }
	)
	part(
		set,
		"TitleSignTrim",
		Vector3.new(15.4, 0.14, 0.36),
		at(13, 9.46, -9.8),
		GOLD,
		Enum.Material.Neon,
		{ Transparency = 0.1 }
	)
	part(
		set,
		"TitleSignGlow",
		Vector3.new(14.4, 0.09, 0.12),
		at(13, 12.1, -9.58),
		WINDOW_WARM,
		Enum.Material.Neon,
		{ Transparency = 0.25 }
	)
	local titleGui = addSurface(titleBoard, Enum.NormalId.Back, 64, 0)
	titleGui.Name = "TitleSignGui"
	local titleText = Instance.new("TextLabel")
	titleText.BackgroundTransparency = 1
	titleText.Position = UDim2.fromScale(0.04, 0.12)
	titleText.Size = UDim2.fromScale(0.92, 0.62)
	titleText.Text = MenuData.Title
	titleText.FontFace = Theme.Font.Holo
	titleText.TextColor3 = GOLD
	titleText.TextScaled = true
	titleText.TextXAlignment = Enum.TextXAlignment.Center
	titleText.Parent = titleGui
	local titleSub = Instance.new("TextLabel")
	titleSub.BackgroundTransparency = 1
	titleSub.Position = UDim2.fromScale(0.06, 0.74)
	titleSub.Size = UDim2.fromScale(0.88, 0.18)
	-- Round 9: the sign's second line repeated the HUD tagline right under the
	-- logo (three stacked copies of HARBOR LINE 21:07). The sign is the wordmark only.
	titleSub.Text = ""
	titleSub.FontFace = Theme.Font.Mono
	titleSub.TextColor3 = PAPER
	titleSub.TextTransparency = 0.15
	titleSub.TextScaled = true
	titleSub.TextXAlignment = Enum.TextXAlignment.Center
	titleSub.Parent = titleGui

	-- ============================================================== gold window gate
	-- The reveal frame: MenuScene starts the camera behind it and pushes through
	-- the panes into the hall. It is the story's gold window, not a light source.
	local gateX = -44
	local gateZ = 8
	local gateY = 8.5
	for _, side in { -10, 10 } do
		part(
			set,
			"GoldGatePillar",
			Vector3.new(0.9, 17, 0.9),
			at(gateX, gateY, gateZ + side),
			GOLD,
			Enum.Material.Neon,
			{ Transparency = 0.18 }
		)
	end
	part(
		set,
		"GoldGateTop",
		Vector3.new(0.9, 0.9, 20.9),
		at(gateX, gateY + 8, gateZ),
		GOLD,
		Enum.Material.Neon,
		{ Transparency = 0.18 }
	)
	part(
		set,
		"GoldGateBottom",
		Vector3.new(0.9, 0.7, 20.9),
		at(gateX, 0.55, gateZ),
		GOLD,
		Enum.Material.Neon,
		{ Transparency = 0.25 }
	)
	part(
		set,
		"GoldGateMullion",
		Vector3.new(0.8, 17, 0.5),
		at(gateX, gateY, gateZ),
		GOLD,
		Enum.Material.Neon,
		{ Transparency = 0.15 }
	)
	part(
		set,
		"GoldGateTransom",
		Vector3.new(0.8, 0.5, 20),
		at(gateX, gateY, gateZ),
		GOLD,
		Enum.Material.Neon,
		{ Transparency = 0.15 }
	)
	for _, side in { -5.1, 5.1 } do
		part(
			set,
			"GoldGatePane",
			Vector3.new(0.2, 16, 9.5),
			at(gateX, gateY, gateZ + side),
			WINDOW_WARM,
			Enum.Material.Glass,
			{ Transparency = 0.84, Reflectance = 0.25 }
		)
	end

	-- ============================================================== far silhouettes
	part(set, "TowerSilhouette", Vector3.new(10, 32, 10), at(48, 16, -52), TOWER_DARK)
	part(set, "TowerSilhouette", Vector3.new(8, 22, 8), at(64, 11, -44), TOWER_DARK)
	part(set, "TowerSilhouette", Vector3.new(7, 18, 7), at(38, 9, -66), TOWER_DARK)

	-- ============================================================== hub memory
	-- Record board, sealed doors, paper notices, Watchers, kiosk stall and cold
	-- wall lamps.
	local hub = MenuHub.build(set, hubOptions)

	-- ============================================================== east wing
	-- Second platform, tunnel mouth, mezzanine, ticket window and the rest of
	-- the concourse. Built after the hall so it can hang its light shafts on
	-- the hall lamps.
	local nextAction = if hubOptions ~= nil then HubLogic.nextAction(hubOptions.progress, hubOptions.hasSave) else nil
	-- Round 68: ROUTE BOARD header (menu-visible cue) on claim; TRIALS header on trial.
	GoldMark.set(routeHeader, nextAction == "claim")
	routeCueGui.Enabled = nextAction == "claim"
	print(
		"[r73]",
		"menu nextAction",
		nextAction,
		"RouteHeader",
		routeHeader.Color,
		routeHeader.Material,
		"cueEnabled",
		routeCueGui.Enabled,
		"canvas",
		routeCueGui.CanvasSize,
		"textAbs",
		routeCueText.AbsoluteSize
	)
	GoldMark.set(trialHeader, nextAction == "trial")
	local wing = MenuStationWing.build(set, lowTier, textures, lamps, nextAction)

	return {
		set = set,
		lamps = lamps,
		dialCentre = dialCentre,
		hourHand = hourHand,
		minuteHand = minuteHand,
		secondHand = secondHand,
		clockLight = clockLight,
		hub = hub,
		wing = wing,
	}
end

return MenuStation
