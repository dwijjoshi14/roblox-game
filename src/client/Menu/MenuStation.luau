--!strict
--[[
	MenuStation.luau
	Builds the train, the platform and the clock tower for the menu scene.
	Returns the handles MenuScene animates (train pivot, lamps, clock hands).
--]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local MenuData = require(Shared:WaitForChild("MenuData"))
local Theme = require(Shared:WaitForChild("Theme"))
local Kit = require(script.Parent:WaitForChild("MenuKit"))
local MenuTrain = require(script.Parent:WaitForChild("MenuTrain"))
local MenuTextures = require(script.Parent:WaitForChild("MenuTextures"))
local MenuHub = require(script.Parent:WaitForChild("MenuHub"))

local SITE = Kit.SITE
local CHARCOAL = Kit.CHARCOAL
local CHARCOAL_DARK = Kit.CHARCOAL_DARK
local TRIM_DARK = Kit.TRIM_DARK
local BRASS = Kit.BRASS
local BRASS_LIGHT = Kit.BRASS_LIGHT
local ASPHALT = Kit.ASPHALT
local WATER = Kit.WATER
local TOWER = Kit.TOWER
local TOWER_DARK = Kit.TOWER_DARK
local WINDOW_WARM = Kit.WINDOW_WARM
local BULB_WARM = Kit.BULB_WARM
local LAMP_WARM = Kit.LAMP_WARM
local GLASS_TINT = Kit.GLASS_TINT
local GOLD = Kit.GOLD
local PAPER = Kit.PAPER
local RUST = Kit.RUST
local TOWER_X = Kit.TOWER_X
local TOWER_Z = Kit.TOWER_Z
local DIAL_Y = Kit.DIAL_Y
local DIAL_Z = Kit.DIAL_Z
local at = Kit.at
local part = Kit.part

type Lamp = { light: PointLight, bulb: Part, halo: Part }

export type StationHandles = {
	set: Model,
	trainModel: Model,
	trainPivot: CFrame,
	lamps: { Lamp },
	dialCentre: Vector3,
	hourHand: Part,
	minuteHand: Part,
	secondHand: Part,
	hub: MenuHub.HubHandles,
}

local MenuStation = {}

function MenuStation.build(
	folder: Instance,
	lowTier: boolean,
	textures: any,
	hubOptions: MenuHub.HubOptions?
): StationHandles
	local set = Instance.new("Model")
	set.Name = "Set"
	set.Parent = folder

	-- ============================================================== train

	local train = MenuTrain.build(folder, lowTier, textures)
	local trainModel = train.trainModel
	local trainPivot = train.trainPivot

	-- ============================================================== platform

	-- Wet concrete pavement: falls back to the flat dark blue until the ids are in.
	local platform = part(set, "Platform", Vector3.new(64, 2, 9), at(4, -1, -5.5), Color3.fromHex("#0D1424"))
	MenuTextures.applyPart(platform, "ConcreteWetAlbedo", "ConcreteWetNormal", "ConcreteWetRoughness")
	part(set, "SafetyLine", Vector3.new(64, 0.05, 0.35), at(4, 0.03, -1.2), Color3.fromHex("#8A6A1E"))
	part(set, "Ground", Vector3.new(420, 1, 220), at(0, -0.5, -40), ASPHALT)
	part(set, "Water", Vector3.new(420, 0.4, 150), at(0, -0.75, -120), WATER)

	-- Tiled floor: thin grout lines, a wet sheen slab and glass puddles. The sheen and
	-- puddles are what make the lamps read on the ground.
	for row = 0, 5 do
		part(
			set,
			"TileGrout",
			Vector3.new(64, 0.03, 0.05),
			at(4, 0.012, -9.4 + row * 1.62),
			Color3.fromHex("#070C16"),
			nil,
			{
				Transparency = 0.15,
			}
		)
	end
	for col = 0, 6 do
		part(
			set,
			"TileGrout",
			Vector3.new(0.05, 0.03, 9),
			at(-23 + col * 9, 0.012, -5.5),
			Color3.fromHex("#070C16"),
			nil,
			{
				Transparency = 0.15,
			}
		)
	end
	part(
		set,
		"WetSheen",
		Vector3.new(60, 0.02, 8.4),
		at(4, 0.018, -5.5),
		Color3.fromHex("#0B1426"),
		Enum.Material.Glass,
		{ Transparency = 0.5, Reflectance = 0.35 }
	)
	local puddleSpecs = {
		{ x = 2, z = -4.4, w = 4.6, d = 2.4 },
		{ x = 12, z = -3.6, w = 3.4, d = 1.9 },
		{ x = 21, z = -5.2, w = 4.0, d = 2.2 },
		{ x = 27, z = -3.4, w = 2.8, d = 1.6 },
		{ x = 7, z = -7.2, w = 3.0, d = 1.8 },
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

	-- Canopy roof with edge trims, posts, trusses and hanging lamps.
	part(set, "Canopy", Vector3.new(48, 0.35, 8), at(4, 8.6, -6.8), CHARCOAL)
	part(set, "CanopyFascia", Vector3.new(48, 0.55, 0.22), at(4, 8.36, -2.86), CHARCOAL_DARK)
	part(set, "CanopyFascia", Vector3.new(48, 0.5, 0.18), at(4, 8.38, -10.78), CHARCOAL_DARK)
	part(
		set,
		"CanopyTrim",
		Vector3.new(48, 0.06, 0.2),
		at(4, 8.68, -2.55),
		GOLD,
		Enum.Material.Metal,
		{ Transparency = 0.3 }
	)
	part(
		set,
		"CanopyTrim",
		Vector3.new(48, 0.06, 0.2),
		at(4, 8.68, -11.05),
		BRASS,
		Enum.Material.Metal,
		{ Transparency = 0.35 }
	)

	local lamps: { Lamp } = {}
	local lampXs = { -17, -3, 11, 25 }
	for index, lx in lampXs do
		-- Truss: post, roof tie, diagonal brace (a real strut, not a box column).
		part(set, "TrussPost", Vector3.new(0.34, 8.6, 0.34), at(lx, 4.3, -9.6), CHARCOAL_DARK, Enum.Material.Metal)
		part(set, "TrussTie", Vector3.new(0.24, 0.24, 7.4), at(lx, 8.28, -6.4), CHARCOAL_DARK, Enum.Material.Metal)
		local from = Vector3.new(SITE.X + lx, 6.5, SITE.Z - 9.4)
		local to = Vector3.new(SITE.X + lx, 8.25, SITE.Z - 4.6)
		local braceLength = (to - from).Magnitude
		part(
			set,
			"TrussBrace",
			Vector3.new(0.16, 0.16, braceLength),
			CFrame.lookAt((from + to) / 2, to),
			CHARCOAL_DARK,
			Enum.Material.Metal
		)

		-- Hanging lamp: rod, shade, brass rim, warm bulb, soft halo.
		part(set, "LampRod", Vector3.new(0.08, 1.2, 0.08), at(lx, 7.8, -6.4), CHARCOAL_DARK)
		part(
			set,
			"LampShade",
			Vector3.new(0.5, 1.5, 1.5),
			at(lx, 7.1, -6.4) * CFrame.Angles(0, 0, math.rad(90)),
			CHARCOAL_DARK,
			nil,
			{
				Shape = Enum.PartType.Cylinder,
			}
		)
		part(
			set,
			"LampRim",
			Vector3.new(0.07, 1.7, 1.7),
			at(lx, 6.87, -6.4) * CFrame.Angles(0, 0, math.rad(90)),
			BRASS,
			Enum.Material.Metal,
			{
				Shape = Enum.PartType.Cylinder,
				Transparency = 0.15,
			}
		)
		local bulb = part(
			set,
			"LampBulb",
			Vector3.new(0.46, 0.46, 0.46),
			at(lx, 6.82, -6.4),
			LAMP_WARM,
			Enum.Material.Neon,
			{ Shape = Enum.PartType.Ball, Transparency = 0.03 }
		)
		local halo = part(
			set,
			"LampHalo",
			Vector3.new(1.8, 1.8, 1.8),
			at(lx, 6.82, -6.4),
			LAMP_WARM,
			Enum.Material.Neon,
			{ Shape = Enum.PartType.Ball, Transparency = 0.74 }
		)
		local lampLight = Instance.new("PointLight")
		lampLight.Name = "LampLight"
		lampLight.Color = LAMP_WARM
		lampLight.Brightness = 2.2
		lampLight.Range = 22
		lampLight.Shadows = false
		lampLight.Parent = bulb
		table.insert(lamps, { light = lampLight, bulb = bulb, halo = halo })

		-- Dust motes in the lamp cone, on lamps 2 and 4, off on touch only devices.
		if index == 2 or index == 4 then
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
			dust.Color = ColorSequence.new(LAMP_WARM)
			dust.LightEmission = 1
			dust.LightInfluence = 0
			if textures.Glow ~= "" then
				dust.Texture = textures.Glow
			end
			dust.Enabled = not lowTier
			dust.Parent = bulb
		end
	end

	-- Lamp reflection streaks on the wet floor, one under each lamp.
	for index, lx in lampXs do
		part(
			set,
			"LampReflection",
			Vector3.new(0.55, 0.02, 4.4 - (index % 2) * 0.8),
			at(lx, 0.036, -4.2),
			LAMP_WARM,
			Enum.Material.Neon,
			{ Transparency = 0.55 }
		)
	end

	-- Benches with slats, legs and armrest trims.
	for _, benchX in { -8, 16 } do
		part(set, "BenchSeat", Vector3.new(4.2, 0.14, 1.0), at(benchX, 1.5, -8.2), RUST, Enum.Material.SmoothPlastic)
		part(
			set,
			"BenchLip",
			Vector3.new(4.2, 0.1, 0.1),
			at(benchX, 1.42, -7.68),
			BRASS,
			Enum.Material.Metal,
			{ Transparency = 0.2 }
		)
		part(
			set,
			"BenchBack",
			Vector3.new(4.2, 1.0, 0.12),
			at(benchX, 2.25, -8.74) * CFrame.Angles(math.rad(-8), 0, 0),
			RUST
		)
		for _, side in { -1.8, 1.8 } do
			part(
				set,
				"BenchLeg",
				Vector3.new(0.16, 1.5, 1.0),
				at(benchX + side, 0.75, -8.2),
				CHARCOAL_DARK,
				Enum.Material.Metal
			)
			part(
				set,
				"BenchArm",
				Vector3.new(0.14, 0.1, 1.1),
				at(benchX + side, 1.98, -8.2),
				BRASS,
				Enum.Material.Metal,
				{ Transparency = 0.2 }
			)
		end
	end

	-- Sign post with MARLOW STREET in Michroma and the 21:07 line in gold mono.
	local signX = 5
	local signZ = -3.6
	part(set, "SignPost", Vector3.new(0.22, 6.2, 0.22), at(signX, 3.1, signZ), CHARCOAL_DARK, Enum.Material.Metal)
	part(set, "SignCollar", Vector3.new(0.5, 0.2, 0.5), at(signX, 0.1, signZ), BRASS, Enum.Material.Metal)
	for _, side in { -1.6, 1.6 } do
		part(
			set,
			"SignBracket",
			Vector3.new(0.12, 0.16, 0.5),
			at(signX + side, 5.4, signZ + 0.18),
			CHARCOAL_DARK,
			Enum.Material.Metal
		)
	end
	local signBoard = part(
		set,
		"Sign",
		Vector3.new(6.0, 1.7, 0.16),
		at(signX, 5.6, signZ + 0.42) * CFrame.Angles(0, math.rad(-8), 0),
		CHARCOAL_DARK
	)
	part(
		set,
		"SignTrim",
		Vector3.new(6.2, 0.08, 0.2),
		at(signX, 6.48, signZ + 0.42),
		GOLD,
		Enum.Material.Metal,
		{ Transparency = 0.2 }
	)
	part(
		set,
		"SignTrim",
		Vector3.new(6.2, 0.08, 0.2),
		at(signX, 4.72, signZ + 0.42),
		GOLD,
		Enum.Material.Metal,
		{ Transparency = 0.2 }
	)
	local signGui = Instance.new("SurfaceGui")
	signGui.Face = Enum.NormalId.Back
	signGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	signGui.PixelsPerStud = 60
	signGui.LightInfluence = 0.2
	signGui.Parent = signBoard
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

	-- Station tile wall behind the departure board, so the board reads against a
	-- glazed wall instead of the night. Flat charcoal until the tile ids are in.
	local boardX = 21
	local boardZ = -8.2
	local stationWall =
		part(set, "StationWall", Vector3.new(11, 7.4, 0.5), at(boardX, 4.0, boardZ - 1.5), Color3.fromHex("#1A2030"))
	MenuTextures.applyPart(stationWall, "StationTileAlbedo", "StationTileNormal", "StationTileRoughness")
	for _, side in { -1.6, 1.6 } do
		part(
			set,
			"RoutePost",
			Vector3.new(0.16, 4.6, 0.16),
			at(boardX + side, 2.3, boardZ),
			CHARCOAL_DARK,
			Enum.Material.Metal
		)
	end
	local routeBoard =
		part(set, "RouteBoard", Vector3.new(3.8, 2.7, 0.14), at(boardX, 3.5, boardZ + 0.1), Color3.fromHex("#071129"))
	part(
		set,
		"RouteHeader",
		Vector3.new(3.9, 0.34, 0.18),
		at(boardX, 4.95, boardZ + 0.12),
		GOLD,
		Enum.Material.Metal,
		{ Transparency = 0.15 }
	)
	local routeGui = Instance.new("SurfaceGui")
	routeGui.Face = Enum.NormalId.Back
	routeGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	routeGui.PixelsPerStud = 60
	routeGui.LightInfluence = 0
	routeGui.Parent = routeBoard
	local routeTitle = Instance.new("TextLabel")
	routeTitle.BackgroundTransparency = 1
	routeTitle.Position = UDim2.fromOffset(10, 8)
	routeTitle.Size = UDim2.new(1, -20, 0, 26)
	routeTitle.Text = MenuData.Menu.RouteBoard.Title
	routeTitle.FontFace = Theme.Font.Mono
	routeTitle.TextColor3 = GOLD
	routeTitle.TextXAlignment = Enum.TextXAlignment.Left
	routeTitle.TextSize = 15
	routeTitle.Parent = routeGui
	for index, row in MenuData.Menu.RouteBoard.Rows do
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Position = UDim2.fromOffset(10, 38 + (index - 1) * 26)
		label.Size = UDim2.new(1, -20, 0, 22)
		label.Text = row
		label.FontFace = Theme.Font.Mono
		label.TextColor3 = if index == 1 then WINDOW_WARM else PAPER
		label.TextTransparency = if index == 1 then 0.05 else 0.25
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.TextSize = 13
		label.Parent = routeGui
	end

	-- Rubbish bin: body, rim, base ring and a dark slot.
	part(
		set,
		"BinBody",
		Vector3.new(1.4, 0.9, 0.9),
		at(12, 0.7, -8.6) * CFrame.Angles(0, 0, math.rad(90)),
		CHARCOAL_DARK,
		Enum.Material.Metal,
		{
			Shape = Enum.PartType.Cylinder,
		}
	)
	part(
		set,
		"BinRim",
		Vector3.new(0.12, 1.04, 1.04),
		at(12, 1.44, -8.6) * CFrame.Angles(0, 0, math.rad(90)),
		BRASS,
		Enum.Material.Metal,
		{
			Shape = Enum.PartType.Cylinder,
			Transparency = 0.15,
		}
	)
	part(
		set,
		"BinBase",
		Vector3.new(0.08, 0.98, 0.98),
		at(12, 0.04, -8.6) * CFrame.Angles(0, 0, math.rad(90)),
		TRIM_DARK,
		nil,
		{
			Shape = Enum.PartType.Cylinder,
		}
	)
	part(set, "BinSlot", Vector3.new(0.5, 0.22, 0.1), at(12, 1.12, -8.14), Color3.fromHex("#03060F"))

	-- ============================================================== clock tower

	local tx = TOWER_X
	local tz = TOWER_Z
	part(set, "TowerPlinth", Vector3.new(11.4, 1.4, 11.4), at(tx, 0.7, tz), TOWER_DARK)
	part(set, "TowerBase", Vector3.new(10, 29.6, 10), at(tx, 15.5, tz), TOWER)
	part(set, "TowerBand", Vector3.new(10.3, 0.35, 10.3), at(tx, 22, tz), TOWER_DARK)
	part(set, "TowerCornice", Vector3.new(11, 0.6, 11), at(tx, 30.3, tz), TOWER_DARK)
	part(set, "TowerUpper", Vector3.new(8.2, 9, 8.2), at(tx, 35.2, tz), TOWER)
	part(set, "TowerCornice", Vector3.new(9.2, 0.5, 9.2), at(tx, 39.85, tz), TOWER_DARK)
	part(set, "TowerRoof", Vector3.new(8.0, 0.7, 8.0), at(tx, 40.45, tz), CHARCOAL_DARK)
	part(set, "TowerRoof", Vector3.new(6.0, 0.8, 6.0), at(tx, 41.1, tz), CHARCOAL_DARK)
	part(set, "TowerRoof", Vector3.new(4.0, 0.9, 4.0), at(tx, 41.95, tz), CHARCOAL_DARK)
	part(
		set,
		"TowerSpire",
		Vector3.new(5.0, 0.22, 0.22),
		at(tx, 45, tz) * CFrame.Angles(0, 0, math.rad(90)),
		TOWER_DARK,
		Enum.Material.Metal,
		{ Shape = Enum.PartType.Cylinder }
	)
	for _, side in { -4.6, 4.6 } do
		part(set, "TowerPilaster", Vector3.new(0.55, 29.6, 0.35), at(tx + side, 15.5, tz + 5.05), TOWER_DARK)
		part(set, "TowerPilaster", Vector3.new(0.35, 29.6, 0.55), at(tx - 5.05, 15.5, tz + side), TOWER_DARK)
	end
	-- Silhouette layers behind and beside the tower, plus a roof tank behind the platform.
	part(set, "TowerSilhouette", Vector3.new(9, 42, 9), at(tx + 16, 21, tz - 16), TOWER_DARK)
	part(set, "TowerSilhouette", Vector3.new(12, 31, 12), at(tx - 12, 15.5, tz - 24), TOWER_DARK)
	part(set, "TowerSilhouette", Vector3.new(7, 52, 7), at(tx + 30, 26, tz - 40), TOWER_DARK)
	part(
		set,
		"WaterTank",
		Vector3.new(4.2, 4.4, 4.4),
		at(30, 17, -34) * CFrame.Angles(0, 0, math.rad(90)),
		TOWER_DARK,
		Enum.Material.Metal,
		{
			Shape = Enum.PartType.Cylinder,
		}
	)
	for _, side in { -1.4, 1.4 } do
		part(
			set,
			"WaterTankLeg",
			Vector3.new(0.3, 15, 0.3),
			at(30, 7.5, -34 + side),
			CHARCOAL_DARK,
			Enum.Material.Metal
		)
	end

	-- Dial: glow disc behind, dark face with roman numerals, brass rim, hands, glass.
	local dialCentre = Vector3.new(SITE.X + tx, DIAL_Y, SITE.Z + DIAL_Z)
	local dialRot = CFrame.Angles(0, math.rad(90), 0)
	part(
		set,
		"DialGlow",
		Vector3.new(0.3, 7.8, 7.8),
		CFrame.new(dialCentre + Vector3.new(0, 0, -0.4)) * dialRot,
		GOLD,
		Enum.Material.Neon,
		{ Shape = Enum.PartType.Cylinder, Transparency = 0.55 }
	)
	part(
		set,
		"DialRim",
		Vector3.new(0.34, 6.7, 6.7),
		CFrame.new(dialCentre + Vector3.new(0, 0, -0.16)) * dialRot,
		BRASS_LIGHT,
		Enum.Material.Metal,
		{ Shape = Enum.PartType.Cylinder, Transparency = 0.05 }
	)
	local dialFace = part(
		set,
		"ClockFace",
		Vector3.new(6.0, 6.0, 0.22),
		CFrame.new(dialCentre),
		Color3.fromHex("#0B1426"),
		Enum.Material.SmoothPlastic
	)
	local dialGui = Instance.new("SurfaceGui")
	dialGui.Name = "Dial"
	dialGui.Face = Enum.NormalId.Back
	dialGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	dialGui.PixelsPerStud = 64
	dialGui.LightInfluence = 0.25
	dialGui.Parent = dialFace
	for tick = 0, 11 do
		local angle = math.rad(tick * 30)
		local cardinal = tick % 3 == 0
		local mark = Instance.new("Frame")
		mark.AnchorPoint = Vector2.new(0.5, 0.5)
		mark.Position = UDim2.fromScale(0.5 + math.sin(angle) * 0.44, 0.5 - math.cos(angle) * 0.44)
		mark.Size = if cardinal then UDim2.fromOffset(5, 20) else UDim2.fromOffset(2, 10)
		mark.BackgroundColor3 = BRASS_LIGHT
		mark.BorderSizePixel = 0
		mark.Rotation = tick * 30
		mark.Parent = dialGui
	end
	for index, numeral in MenuData.Menu.Numerals do
		local angle = math.rad((index - 1) * 30)
		local label = Instance.new("TextLabel")
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Position = UDim2.fromScale(0.5 + math.sin(angle) * 0.345, 0.5 - math.cos(angle) * 0.345)
		label.Size = UDim2.fromScale(0.18, 0.1)
		label.BackgroundTransparency = 1
		label.Text = numeral
		label.FontFace = Theme.Font.Mono
		label.TextColor3 = BRASS_LIGHT
		label.TextScaled = true
		label.Parent = dialGui
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = 30
		limit.MinTextSize = 10
		limit.Parent = label
	end

	local function dialHand(name: string, length: number, width: number, depth: number, color: Color3): Part
		return part(set, name, Vector3.new(width, length, depth), CFrame.new(dialCentre), color, Enum.Material.Metal)
	end
	local hourHand = dialHand("HourHand", 1.55, 0.18, 0.07, BRASS_LIGHT)
	local minuteHand = dialHand("MinuteHand", 2.3, 0.12, 0.07, PAPER)
	local secondHand = dialHand("SecondHand", 2.75, 0.06, 0.05, GOLD)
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
		Vector3.new(0.06, 6.2, 6.2),
		CFrame.new(dialCentre + Vector3.new(0, 0, 0.32)) * dialRot,
		GLASS_TINT,
		Enum.Material.Glass,
		{ Shape = Enum.PartType.Cylinder, Transparency = 0.6, Reflectance = 0.35 }
	)
	local faceLight = Instance.new("PointLight")
	faceLight.Name = "DialGlowLight"
	faceLight.Color = GOLD
	faceLight.Brightness = 2.0
	faceLight.Range = 28
	faceLight.Shadows = false
	faceLight.Parent = dialFace

	-- ============================================================== gold window gate
	-- A tall gold window frame standing between the reveal camera and the platform.
	-- MenuScene starts the camera behind it and pushes through the panes into the scene.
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
	local gateGlow = part(
		set,
		"GoldGateLamp",
		Vector3.new(0.5, 0.5, 0.5),
		at(gateX + 0.5, gateY + 8, gateZ),
		BULB_WARM,
		Enum.Material.Neon,
		{ Shape = Enum.PartType.Ball }
	)
	local gateLight = Instance.new("PointLight")
	gateLight.Name = "GoldGateLight"
	gateLight.Color = GOLD
	gateLight.Brightness = 2.4
	gateLight.Range = 34
	gateLight.Shadows = false
	gateLight.Parent = gateGlow

	-- ============================================================== title sign over the platform
	-- The film title sits in the world as a gold sign above the train.
	local titleBoard = part(
		set,
		"TitleSign",
		Vector3.new(17, 3.2, 0.34),
		at(8, 13.6, -13) * CFrame.Angles(0, math.rad(-4), 0),
		Color3.fromHex("#071129")
	)
	part(
		set,
		"TitleSignTrim",
		Vector3.new(17.4, 0.16, 0.4),
		at(8, 15.26, -13),
		GOLD,
		Enum.Material.Neon,
		{ Transparency = 0.1 }
	)
	part(
		set,
		"TitleSignTrim",
		Vector3.new(17.4, 0.16, 0.4),
		at(8, 11.94, -13),
		GOLD,
		Enum.Material.Neon,
		{ Transparency = 0.1 }
	)
	part(
		set,
		"TitleSignGlow",
		Vector3.new(16.4, 0.1, 0.12),
		at(8, 15.0, -12.78),
		BULB_WARM,
		Enum.Material.Neon,
		{ Transparency = 0.25 }
	)
	local titleGui = Instance.new("SurfaceGui")
	titleGui.Name = "TitleSignGui"
	titleGui.Face = Enum.NormalId.Back
	titleGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	titleGui.PixelsPerStud = 64
	titleGui.LightInfluence = 0
	titleGui.Parent = titleBoard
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
	titleSub.Text = MenuData.Loading.Serial .. "  //  " .. MenuData.Tagline
	titleSub.FontFace = Theme.Font.Mono
	titleSub.TextColor3 = PAPER
	titleSub.TextTransparency = 0.15
	titleSub.TextScaled = true
	titleSub.TextXAlignment = Enum.TextXAlignment.Center
	titleSub.Parent = titleGui

	-- ============================================================== tower reflection on the wet floor
	part(
		set,
		"TowerReflection",
		Vector3.new(2.2, 0.02, 6.4),
		at(60, 0.04, -6.2),
		GOLD,
		Enum.Material.Neon,
		{ Transparency = 0.74 }
	)
	part(
		set,
		"TowerReflectionWarm",
		Vector3.new(1.3, 0.02, 4.2),
		at(64, 0.04, -7.2),
		BRASS_LIGHT,
		Enum.Material.Neon,
		{ Transparency = 0.82 }
	)

	-- ============================================================== hub memory
	-- Record board, sealed doors, Watchers, kiosk keeper and wall lamps.
	local hub = MenuHub.build(set, hubOptions)

	return {
		set = set,
		trainModel = trainModel,
		trainPivot = trainPivot,
		lamps = lamps,
		dialCentre = dialCentre,
		hourHand = hourHand,
		minuteHand = minuteHand,
		secondHand = secondHand,
		hub = hub,
	}
end

return MenuStation
