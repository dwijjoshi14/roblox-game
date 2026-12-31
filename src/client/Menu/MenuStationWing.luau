--!strict
--[[
	MenuStationWing.luau
	The east wing of Marlow Street: it doubles the platform's length and depth so
	the hall reads as one stop on a real line.

	What it adds on the main site:
	  * the quay deck extended east, with the same rails running on into a brick
	    tunnel mouth (amber embers, a signal post that blinks),
	  * a second platform across the track with its own canopy, benches, a
	    platform lamp and a PIER NINE sign post,
	  * a raised mezzanine under the open sky: floor, brass railing, columns with
	    arched haunches and a step stair down to the hall apron,
	  * under the mezzanine: a ticket window with warm gold light, a vending
	    kiosk, benches, a bin and luggage waiting for a train,
	  * a hanging HARBOR LINE / PLATFORMS 1 & 2 gantry sign, a cold lamp post,
	    a steam vent, and four soft light shafts through the air.

	Every sign is real station signage and spelled right. Nothing here is a
	floating label.

	Phone first: anchored parts only, no shadows on any light, each emitter at 7
	or fewer particles per second (3 on touch only devices), and the light shafts
	are flat beams with no glow texture. Every light here is inside the scene
	budget checked by tests/performance.spec.luau.
--]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local MenuData = require(Shared:WaitForChild("MenuData"))
local TextData = require(Shared:WaitForChild("TextData"))
local Theme = require(Shared:WaitForChild("Theme"))
local Kit = require(script.Parent:WaitForChild("MenuKit"))
local GoldMark = require(Shared:WaitForChild("GoldMark"))
local MenuTextures = require(script.Parent:WaitForChild("MenuTextures"))

local CHARCOAL_DARK = Kit.CHARCOAL_DARK
local STEEL = Kit.STEEL
local BRASS = Kit.BRASS
local TRIM_DARK = Kit.TRIM_DARK
local TOWER_DARK = Kit.TOWER_DARK
local WINDOW_WARM = Kit.WINDOW_WARM
local COLD_LAMP = Kit.COLD_LAMP
local LAMP_WARM = Kit.LAMP_WARM
local FOG_COLOR = Kit.FOG_COLOR
local GLASS_TINT = Kit.GLASS_TINT
local GOLD = Kit.GOLD
local PAPER = Kit.PAPER
local RUST = Kit.RUST
local at = Kit.at
local part = Kit.part
local attachment = Kit.attachment

export type WingLamp = { light: PointLight, bulb: Part, base: number }

export type WingTrolley = { body: Part, cab: Part, lamp: Part, home: Vector3 }

export type WingHandles = {
	platformLamp: WingLamp?,
	eastLamp: WingLamp?,
	ticketLight: PointLight,
	tunnelLight: PointLight,
	emberStrip: Part,
	signalLens: Part,
	trolley: WingTrolley?,
	steam: ParticleEmitter?,
	steamRate: number,
	vend: Part?,
	shafts: { Beam },
	parts: number,
	lights: number,
	emitters: number,
	beams: number,
}

local MenuStationWing = {}

local function addSurface(parent: Part, face: Enum.NormalId, pixelsPerStud: number, lightInfluence: number): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = pixelsPerStud
	gui.LightInfluence = lightInfluence
	gui.Parent = parent
	return gui
end

local function addLabel(
	gui: SurfaceGui,
	name: string,
	text: string,
	font: Font,
	color: Color3,
	size: number,
	position: UDim2,
	labelSize: UDim2
): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Text = text
	label.FontFace = font
	label.TextColor3 = color
	label.TextSize = size
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.Size = labelSize
	label.Position = position
	label.Parent = gui
	return label
end

-- A bench from three parts: seat, back and one dark plinth.
local function bench(parent: Instance, prefix: string, x: number, y: number, z: number)
	part(parent, `{prefix}Seat`, Vector3.new(2.6, 0.12, 0.72), at(x, y + 0.44, z), RUST)
	part(
		parent,
		`{prefix}Back`,
		Vector3.new(2.6, 0.68, 0.1),
		at(x, y + 0.86, z + 0.34) * CFrame.Angles(math.rad(-8), 0, 0),
		RUST
	)
	part(parent, `{prefix}Plinth`, Vector3.new(0.2, 0.42, 0.6), at(x, y + 0.21, z), CHARCOAL_DARK, Enum.Material.Metal)
end

function MenuStationWing.build(
	set: Instance,
	lowTier: boolean,
	textures: any,
	hallLamps: { any },
	nextAction: string?
): WingHandles
	local wing = Instance.new("Model")
	wing.Name = "EastWing"
	wing.Parent = set

	-- ============================================================== deck, rails, tunnel mouth
	-- The quay deck runs on east from the hall (x 34 .. 96) at the same top y = 0.
	MenuTextures.bakedPart(
		wing,
		"ConcourseEast",
		"ConcreteWetAlbedo",
		Vector3.new(62, 2, 22),
		at(65, -1, -1),
		Color3.fromHex("#0D1424")
	)
	part(wing, "QuayLipEast", Vector3.new(62, 2.2, 0.5), at(65, -1.1, 10.05), TOWER_DARK)
	part(wing, "SafetyLineEast", Vector3.new(62, 0.05, 0.35), at(65, 0.03, 9.2), Color3.fromHex("#8A6A1E"))

	-- The same two rails run on past the platform into the tunnel.
	part(wing, "TrackBallast", Vector3.new(56, 0.06, 3.4), at(72, 0.02, 4.2), Color3.fromHex("#060A12"))
	for _, rz in { 3.4, 5.0 } do
		part(
			wing,
			"RailEast",
			Vector3.new(51, 0.16, 0.16),
			at(70.5, 0.12, rz),
			STEEL,
			Enum.Material.Metal,
			{ Reflectance = 0.25 }
		)
	end
	for sleeper = 0, 5 do
		part(wing, "SleeperEast", Vector3.new(0.3, 0.1, 2.4), at(48 + sleeper * 9, 0.05, 4.2), TRIM_DARK)
	end

	-- Brick tunnel mouth: two piers, a lintel with brass bands, and a dark bore.
	part(wing, "TunnelPierA", Vector3.new(1.8, 6.2, 2.2), at(97, 3.1, 0.9), Color3.fromHex("#1B1F2C"))
	part(wing, "TunnelPierB", Vector3.new(1.8, 6.2, 2.2), at(97, 3.1, 7.5), Color3.fromHex("#1B1F2C"))
	part(wing, "TunnelLintel", Vector3.new(1.9, 1.8, 8.8), at(97, 7.1, 4.2), Color3.fromHex("#1B1F2C"))
	part(
		wing,
		"TunnelBand",
		Vector3.new(2.0, 0.14, 8.9),
		at(97, 6.25, 4.2),
		BRASS,
		Enum.Material.Metal,
		{ Transparency = 0.15 }
	)
	part(
		wing,
		"TunnelBandTop",
		Vector3.new(2.0, 0.14, 8.9),
		at(97, 8.05, 4.2),
		BRASS,
		Enum.Material.Metal,
		{ Transparency = 0.15 }
	)
	local bore = Color3.fromHex("#04070E")
	part(wing, "TunnelFloor", Vector3.new(12, 0.2, 5.4), at(102.4, 0.05, 4.2), bore)
	part(wing, "TunnelCap", Vector3.new(0.4, 6, 5.6), at(108, 3, 4.2), bore)
	part(wing, "TunnelRoof", Vector3.new(12, 0.4, 5.8), at(102.4, 6.1, 4.2), bore)
	part(wing, "TunnelSideA", Vector3.new(12, 6, 0.3), at(102.4, 3, 1.35), bore)
	part(wing, "TunnelSideB", Vector3.new(12, 6, 0.3), at(102.4, 3, 7.05), bore)

	-- Slow works trolley on the east track. It creeps out of the tunnel mouth,
	-- pauses under the wing lamp and slips back into the dark. Three parts and
	-- no light: the front strip is neon, so it costs no light budget.
	local trolleyHome = Vector3.new(93, 0.64, 4.2)
	local trolleyBody = part(
		wing,
		"TrolleyBody",
		Vector3.new(2.8, 0.7, 1.5),
		at(trolleyHome.X, trolleyHome.Y, trolleyHome.Z),
		Color3.fromHex("#1A1F2C"),
		Enum.Material.Metal
	)
	local trolleyCab = part(
		wing,
		"TrolleyCab",
		Vector3.new(1.0, 0.8, 1.3),
		at(trolleyHome.X + 0.7, trolleyHome.Y + 0.72, trolleyHome.Z),
		Color3.fromHex("#12161F"),
		Enum.Material.Metal
	)
	local trolleyLamp = part(
		wing,
		"TrolleyLamp",
		Vector3.new(0.1, 0.2, 0.8),
		at(trolleyHome.X - 1.42, trolleyHome.Y + 0.1, trolleyHome.Z),
		GOLD,
		Enum.Material.Neon,
		{ Transparency = 0.15, CanCollide = false }
	)

	-- Embers drifting at the tunnel mouth: one amber strip, one amber light, one emitter.
	local emberStrip = part(
		wing,
		"TunnelEmbers",
		Vector3.new(0.3, 0.12, 3.6),
		at(99.4, 0.32, 4.2),
		Color3.fromHex("#FFB25A"),
		Enum.Material.Neon,
		{ Transparency = 0.3, CanCollide = false }
	)
	local tunnelLight = Instance.new("PointLight")
	tunnelLight.Name = "TunnelGlow"
	tunnelLight.Color = Color3.fromHex("#FFB25A")
	tunnelLight.Brightness = 0.7
	tunnelLight.Range = 16
	tunnelLight.Shadows = false
	tunnelLight.Parent = emberStrip
	local embers = Instance.new("ParticleEmitter")
	embers.Name = "TunnelSparks"
	embers.EmissionDirection = Enum.NormalId.Top
	embers.Rate = if lowTier then 3 else 7
	embers.Lifetime = NumberRange.new(1.2, 2.4)
	embers.Speed = NumberRange.new(0.5, 1.6)
	embers.SpreadAngle = Vector2.new(24, 24)
	embers.Acceleration = Vector3.new(0.5, 0.4, 0)
	embers.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(1, 0.02),
	})
	embers.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(0.7, 0.5),
		NumberSequenceKeypoint.new(1, 1),
	})
	embers.Color = ColorSequence.new(Color3.fromHex("#FFC27A"))
	embers.LightEmission = 1
	embers.LightInfluence = 0
	if textures.Glow ~= "" then
		embers.Texture = textures.Glow
	end
	embers.Parent = emberStrip

	-- Signal post beside the tunnel, its lens blinking amber-red.
	part(wing, "SignalPost", Vector3.new(0.16, 3.6, 0.16), at(92.5, 1.8, 6.7), CHARCOAL_DARK, Enum.Material.Metal)
	part(wing, "SignalArm", Vector3.new(0.5, 0.1, 0.1), at(92.5, 3.5, 6.45), CHARCOAL_DARK, Enum.Material.Metal)
	local signalLens = part(
		wing,
		"SignalLens",
		Vector3.new(0.28, 0.28, 0.28),
		at(92.5, 3.3, 6.28),
		Color3.fromHex("#FF7A4A"),
		Enum.Material.Neon,
		{ Shape = Enum.PartType.Ball, Transparency = 0.1 }
	)

	-- ============================================================== second platform across the track
	-- A raised island platform (top y = 0.9) sits beyond the rails, with its own
	-- canopy, two benches, a warm lamp and a PIER NINE sign post.
	part(wing, "SecondPlatform", Vector3.new(44, 0.9, 4.2), at(70, 0.45, 7.9), Color3.fromHex("#1A2233"))
	part(wing, "SecondLip", Vector3.new(44, 1.0, 0.4), at(70, 0.42, 5.9), TOWER_DARK)
	part(wing, "SecondSafetyLine", Vector3.new(44, 0.05, 0.3), at(70, 0.93, 6.4), Color3.fromHex("#8A6A1E"))
	part(wing, "SecondCanopy", Vector3.new(36, 0.3, 4.6), at(70, 6.9, 8.0), CHARCOAL_DARK)
	part(wing, "SecondCanopyFascia", Vector3.new(36, 0.5, 0.2), at(70, 6.72, 5.75), CHARCOAL_DARK)
	part(
		wing,
		"SecondCanopyTrim",
		Vector3.new(36, 0.06, 0.2),
		at(70, 6.98, 5.65),
		GOLD,
		Enum.Material.Metal,
		{ Transparency = 0.3 }
	)
	for _, cx in { 55, 70, 85 } do
		part(wing, "SecondColumn", Vector3.new(0.3, 6.0, 0.3), at(cx, 3.9, 6.3), CHARCOAL_DARK, Enum.Material.Metal)
	end
	bench(wing, "SecondBenchA", 64, 0.92, 9.25)
	bench(wing, "SecondBenchB", 76, 0.92, 9.25)

	local platformLamp: WingLamp? = nil
	for index, lx in { 60, 80 } do
		part(
			wing,
			"PlatformLampPost",
			Vector3.new(0.18, 4.4, 0.18),
			at(lx, 3.0, 9.4),
			CHARCOAL_DARK,
			Enum.Material.Metal
		)
		part(
			wing,
			"PlatformLampArm",
			Vector3.new(0.18, 0.18, 0.7),
			at(lx, 5.2, 9.1),
			CHARCOAL_DARK,
			Enum.Material.Metal
		)
		local bulb = part(
			wing,
			`PlatformLampBulb{index}`,
			Vector3.new(0.34, 0.34, 0.34),
			at(lx, 5.12, 8.75),
			LAMP_WARM,
			Enum.Material.Neon,
			{ Shape = Enum.PartType.Ball, Transparency = 0.08 }
		)
		if index == 1 then
			local light = Instance.new("PointLight")
			light.Name = "PlatformLampLight"
			light.Color = LAMP_WARM
			light.Brightness = 1.1
			light.Range = 22
			light.Shadows = false
			light.Parent = bulb
			platformLamp = { light = light, bulb = bulb, base = 0.9 }
		end
	end

	-- PIER NINE sign post on the second platform (same station name and clock as the hall sign).
	local secondSignX = 52
	part(
		wing,
		"SecondSignPost",
		Vector3.new(0.2, 5.4, 0.2),
		at(secondSignX, 3.6, 9.3),
		CHARCOAL_DARK,
		Enum.Material.Metal
	)
	local secondBoard =
		part(wing, "SecondSign", Vector3.new(4.6, 1.3, 0.14), at(secondSignX, 6.0, 9.15), Color3.fromHex("#071129"))
	part(
		wing,
		"SecondSignTrimTop",
		Vector3.new(4.7, 0.07, 0.18),
		at(secondSignX, 6.68, 9.15),
		GOLD,
		Enum.Material.Metal,
		{ Transparency = 0.2 }
	)
	part(
		wing,
		"SecondSignTrimBottom",
		Vector3.new(4.7, 0.07, 0.18),
		at(secondSignX, 5.32, 9.15),
		GOLD,
		Enum.Material.Metal,
		{ Transparency = 0.2 }
	)
	local secondGui = addSurface(secondBoard, Enum.NormalId.Back, 60, 0.2)
	addLabel(
		secondGui,
		"SecondSignName",
		"PIER NINE",
		Theme.Font.Holo,
		PAPER,
		13,
		UDim2.fromOffset(0, 4),
		UDim2.new(1, 0, 0, 20)
	)
	addLabel(
		secondGui,
		"SecondSignTime",
		MenuData.Menu.Sign.Time,
		Theme.Font.Mono,
		GOLD,
		10,
		UDim2.fromOffset(0, 22),
		UDim2.new(1, 0, 1, -24)
	)

	-- ============================================================== mezzanine (raised balcony)
	-- A balcony over the east concourse: floor, brass railing on posts, columns and
	-- arched haunches, and a step stair down to the apron.
	part(
		wing,
		"MezzanineFloor",
		Vector3.new(34, 0.4, 3.6),
		at(55, 4.3, -7.9),
		Color3.fromHex("#161D2E"),
		Enum.Material.Metal
	)
	part(wing, "MezzanineFascia", Vector3.new(34, 0.5, 0.16), at(55, 4.1, -6.05), CHARCOAL_DARK)
	part(
		wing,
		"MezzanineTrim",
		Vector3.new(34, 0.06, 0.2),
		at(55, 4.42, -6.0),
		GOLD,
		Enum.Material.Metal,
		{ Transparency = 0.3 }
	)
	part(wing, "MezzanineRail", Vector3.new(34, 0.08, 0.08), at(55, 5.3, -6.1), BRASS, Enum.Material.Metal)
	for _, px in { 40, 48, 56, 64, 70 } do
		part(wing, "MezzanineRailPost", Vector3.new(0.1, 1.0, 0.1), at(px, 4.85, -6.1), BRASS, Enum.Material.Metal)
	end
	for _, cx in { 40, 50, 62, 70 } do
		part(
			wing,
			"MezzanineColumn",
			Vector3.new(0.34, 4.1, 0.34),
			at(cx, 2.05, -6.2),
			CHARCOAL_DARK,
			Enum.Material.Metal
		)
	end
	-- Arched haunches between the columns: two short angled springs per bay.
	local bays = { { 40, 50, -1 }, { 50, 62, 1 }, { 62, 70, -1 } }
	for index, bay in bays do
		local left = bay[1]
		local right = bay[2]
		local inward = -bay[3]
		part(
			wing,
			`ArchHaunchL{index}`,
			Vector3.new(1.5, 0.22, 0.3),
			at(left + 0.95, 3.35, -6.2) * CFrame.Angles(0, 0, math.rad(38) * inward),
			CHARCOAL_DARK,
			Enum.Material.Metal
		)
		part(
			wing,
			`ArchHaunchR{index}`,
			Vector3.new(1.5, 0.22, 0.3),
			at(right - 0.95, 3.35, -6.2) * CFrame.Angles(0, 0, math.rad(-38) * inward),
			CHARCOAL_DARK,
			Enum.Material.Metal
		)
	end
	-- Step stair from the balcony's west end down to the apron.
	for step = 1, 5 do
		part(
			wing,
			`MezzanineStep{step}`,
			Vector3.new(0.9, 0.1, 1.8),
			at(36.4 - (step - 1) * 0.85, 4.1 - (step - 1) * 0.84, -7.9),
			Color3.fromHex("#161D2E"),
			Enum.Material.Metal
		)
	end
	part(
		wing,
		"MezzanineHandrail",
		Vector3.new(5.5, 0.08, 0.08),
		at(34.7, 2.7, -7.0) * CFrame.Angles(0, 0, math.rad(-44)),
		BRASS,
		Enum.Material.Metal
	)

	-- ============================================================== under the mezzanine: ticket window, kiosk, waiting
	-- Ticket window: enamel back, steel counter, two glass panes, a warm gold
	-- strip and one gold light. Sign reads TICKETS.
	part(wing, "TicketBack", Vector3.new(8, 3.6, 0.4), at(48, 1.8, -9.9), Kit.SEAL)
	part(wing, "TicketCounter", Vector3.new(8, 0.2, 1.0), at(48, 1.2, -9.2), STEEL, Enum.Material.Metal)
	part(wing, "TicketPillarA", Vector3.new(0.3, 3.2, 0.5), at(44.2, 1.6, -9.3), CHARCOAL_DARK, Enum.Material.Metal)
	part(wing, "TicketPillarB", Vector3.new(0.3, 3.2, 0.5), at(51.8, 1.6, -9.3), CHARCOAL_DARK, Enum.Material.Metal)
	for index, gx in { 46.2, 50.0 } do
		part(
			wing,
			`TicketGlass{index}`,
			Vector3.new(3.2, 1.6, 0.08),
			at(gx, 2.35, -9.55),
			GLASS_TINT,
			Enum.Material.Glass,
			{ Transparency = 0.55, Reflectance = 0.3 }
		)
	end
	-- Round 67: the strip is dull brass in the normal state and goes emissive
	-- StarGold only when claim is the next action (GoldMark.set below).
	local ticketStrip = part(
		wing,
		"TicketGlow",
		Vector3.new(7.6, 0.08, 0.1),
		at(48, 3.25, -9.62),
		Color3.fromHex("#5A4A2E"),
		Enum.Material.Metal,
		{ Transparency = 0.2 }
	)
	local ticketLight = Instance.new("PointLight")
	ticketLight.Name = "TicketGlowLight"
	ticketLight.Color = GOLD
	ticketLight.Brightness = 3.3
	ticketLight.Range = 30
	ticketLight.Shadows = false
	ticketLight.Parent = ticketStrip
	GoldMark.set(ticketStrip, nextAction == "claim")
	local ticketSign =
		part(wing, "TicketSign", Vector3.new(3.6, 0.62, 0.12), at(48, 3.72, -9.4), Color3.fromHex("#071129"))
	local ticketGui = addSurface(ticketSign, Enum.NormalId.Back, 70, 0.2)
	addLabel(
		ticketGui,
		"TicketSignText",
		"TICKETS",
		Theme.Font.Holo,
		GOLD,
		14,
		UDim2.fromOffset(6, 4),
		UDim2.new(1, -12, 1, -8)
	)

	-- Vending kiosk beside the ticket window: dark body, lit front, gold cap.
	part(wing, "VendKioskBody", Vector3.new(1.9, 2.3, 1.0), at(55.5, 1.15, -9.4), CHARCOAL_DARK)
	local vendFront = part(
		wing,
		"VendKioskFront",
		Vector3.new(1.5, 1.2, 0.06),
		at(55.5, 1.55, -8.86),
		WINDOW_WARM,
		Enum.Material.Neon,
		{ Transparency = 0.35 }
	)
	part(
		wing,
		"VendKioskCap",
		Vector3.new(2.0, 0.12, 1.1),
		at(55.5, 2.36, -9.4),
		GOLD,
		Enum.Material.Metal,
		{ Transparency = 0.2 }
	)

	-- Waiting area: two benches, a bin and luggage left by the kiosk.
	bench(wing, "WingBenchA", 61, 0, -8.9)
	bench(wing, "WingBenchB", 66.5, 0, -8.9)
	part(
		wing,
		"WingBinBody",
		Vector3.new(0.8, 0.8, 0.8),
		at(58.2, 0.56, -9.0) * CFrame.Angles(0, 0, math.rad(90)),
		CHARCOAL_DARK,
		Enum.Material.Metal,
		{ Shape = Enum.PartType.Cylinder }
	)
	part(
		wing,
		"WingBinRim",
		Vector3.new(0.1, 0.9, 0.9),
		at(58.2, 1.0, -9.0) * CFrame.Angles(0, 0, math.rad(90)),
		BRASS,
		Enum.Material.Metal,
		{ Shape = Enum.PartType.Cylinder, Transparency = 0.15 }
	)
	part(wing, "LuggageA", Vector3.new(0.9, 0.6, 0.5), at(70.2, 0.3, -8.6), RUST)
	part(wing, "LuggageB", Vector3.new(0.8, 0.5, 0.46), at(71.1, 0.85, -8.7), Color3.fromHex("#3A2A20"))
	part(wing, "LuggageC", Vector3.new(0.7, 0.44, 0.42), at(69.7, 0.95, -9.0), Color3.fromHex("#4A3324"))
	part(wing, "LuggageTrunk", Vector3.new(1.4, 0.7, 0.8), at(73.0, 0.35, -8.8), Color3.fromHex("#2E2620"))
	part(wing, "LuggageTrolley", Vector3.new(0.08, 1.5, 0.08), at(73.9, 0.75, -8.8), STEEL, Enum.Material.Metal)

	-- ============================================================== gantry sign, cold lamp post, steam vent
	-- Hanging sign over the east concourse, on two posts: HARBOR LINE, and the
	-- two platform numbers it serves.
	part(wing, "GantryPostA", Vector3.new(0.26, 7.2, 0.26), at(58, 3.6, -0.6), CHARCOAL_DARK, Enum.Material.Metal)
	part(wing, "GantryPostB", Vector3.new(0.26, 7.2, 0.26), at(82, 3.6, -0.6), CHARCOAL_DARK, Enum.Material.Metal)
	local gantryBoard =
		part(wing, "GantrySign", Vector3.new(9, 1.5, 0.16), at(70, 5.9, -0.6), Color3.fromHex("#071129"))
	part(
		wing,
		"GantryTrimTop",
		Vector3.new(9.2, 0.08, 0.2),
		at(70, 6.68, -0.6),
		GOLD,
		Enum.Material.Metal,
		{ Transparency = 0.2 }
	)
	part(
		wing,
		"GantryTrimBottom",
		Vector3.new(9.2, 0.08, 0.2),
		at(70, 5.12, -0.6),
		GOLD,
		Enum.Material.Metal,
		{ Transparency = 0.2 }
	)
	local gantryGui = addSurface(gantryBoard, Enum.NormalId.Back, 56, 0.15)
	local lineName = TextData.TrialTwo.Signs.Line
	addLabel(
		gantryGui,
		"GantryLine",
		lineName,
		Theme.Font.Holo,
		GOLD,
		16,
		UDim2.fromOffset(8, 8),
		UDim2.new(1, -16, 0, 24)
	)
	addLabel(
		gantryGui,
		"GantryPlatforms",
		"PLATFORMS 1 & 2  //  " .. MenuData.Menu.Sign.Name,
		Theme.Font.Mono,
		PAPER,
		10,
		UDim2.fromOffset(8, 34),
		UDim2.new(1, -16, 0, 18)
	)

	-- Cold lamp post on the apron.
	part(wing, "WingLampPost", Vector3.new(0.2, 5.6, 0.2), at(77, 2.8, 0.2), CHARCOAL_DARK, Enum.Material.Metal)
	part(wing, "WingLampArm", Vector3.new(0.2, 0.2, 0.8), at(77, 5.56, 0.55), CHARCOAL_DARK, Enum.Material.Metal)
	local eastBulb = part(
		wing,
		"WingLampBulb",
		Vector3.new(0.36, 0.36, 0.36),
		at(77, 5.46, 0.9),
		COLD_LAMP,
		Enum.Material.Neon,
		{ Shape = Enum.PartType.Ball, Transparency = 0.08 }
	)
	local eastLight = Instance.new("PointLight")
	eastLight.Name = "WingLampLight"
	eastLight.Color = COLD_LAMP
	eastLight.Brightness = 1.3
	eastLight.Range = 24
	eastLight.Shadows = false
	eastLight.Parent = eastBulb

	-- Steam vent grate under the balcony edge: slow drift up into the lamps.
	part(wing, "SteamGrate", Vector3.new(1.4, 0.05, 1.4), at(72, 0.03, -2.6), Color3.fromHex("#070C16"))
	local steamAnchor =
		part(wing, "SteamAnchor", Vector3.new(0.2, 0.2, 0.2), at(72, 0.2, -2.6), PAPER, nil, { Transparency = 1 })
	local steam = Instance.new("ParticleEmitter")
	steam.Name = "VentSteam"
	steam.EmissionDirection = Enum.NormalId.Top
	steam.Rate = if lowTier then 2 else 5
	steam.Lifetime = NumberRange.new(3.2, 4.6)
	steam.Speed = NumberRange.new(0.5, 1.1)
	steam.SpreadAngle = Vector2.new(16, 16)
	steam.Acceleration = Vector3.new(0.3, 0.25, 0)
	steam.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.5),
		NumberSequenceKeypoint.new(1, 2.4),
	})
	steam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.86),
		NumberSequenceKeypoint.new(0.5, 0.8),
		NumberSequenceKeypoint.new(1, 1),
	})
	steam.Color = ColorSequence.new(FOG_COLOR)
	steam.LightEmission = 0
	steam.LightInfluence = 0.4
	steam.Parent = steamAnchor

	-- ============================================================== light shafts
	-- Soft cold shafts from the hall lamps down to the floor, one gold shaft from
	-- the ticket window. Each shaft is one Beam between the lamp and a tiny anchor.
	local shafts: { Beam } = {}
	local function addShaft(
		name: string,
		fromPart: Part,
		fromLocal: Vector3,
		toPos: Vector3,
		color: Color3,
		width0: number,
		width1: number,
		alpha: number
	)
		local anchor = part(
			wing,
			`{name}Foot`,
			Vector3.new(0.2, 0.2, 0.2),
			CFrame.new(toPos.X, 0.08, toPos.Z),
			color,
			nil,
			{ Transparency = 1 }
		)
		local a0 = attachment(fromPart, fromLocal)
		local a1 = attachment(anchor, Vector3.new(0, 0, 0))
		local beam = Instance.new("Beam")
		beam.Name = name
		beam.Attachment0 = a0
		beam.Attachment1 = a1
		beam.Width0 = width0
		beam.Width1 = width1
		beam.Color = ColorSequence.new(color)
		beam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, alpha),
			NumberSequenceKeypoint.new(1, 1),
		})
		beam.LightEmission = 0.5
		beam.LightInfluence = 0
		beam.FaceCamera = true
		beam.Parent = wing
		table.insert(shafts, beam)
	end
	for index, lamp in hallLamps do
		local lx = lamp.bulb.CFrame.Position.X - Kit.SITE.X
		local lz = lamp.bulb.CFrame.Position.Z - Kit.SITE.Z
		addShaft(
			`HallShaft{index}`,
			lamp.bulb,
			Vector3.new(0, -0.3, 0),
			Vector3.new(Kit.SITE.X + lx, 0, Kit.SITE.Z + lz),
			COLD_LAMP,
			2.4,
			4.0,
			0.88
		)
	end
	addShaft(
		"TicketShaft",
		ticketStrip,
		Vector3.new(0, -0.1, 0.4),
		Vector3.new(Kit.SITE.X + 48, 0, Kit.SITE.Z - 8.5),
		GOLD,
		1.6,
		3.4,
		0.9
	)

	local parts, lights, emitters, beams = 0, 0, 0, 0
	for _, child in wing:GetDescendants() do
		if child:IsA("BasePart") then
			parts += 1
		elseif child:IsA("Light") then
			lights += 1
		elseif child:IsA("ParticleEmitter") then
			emitters += 1
		elseif child:IsA("Beam") then
			beams += 1
		end
	end

	return {
		platformLamp = platformLamp,
		eastLamp = { light = eastLight, bulb = eastBulb, base = 2.2 },
		ticketLight = ticketLight,
		tunnelLight = tunnelLight,
		emberStrip = emberStrip,
		signalLens = signalLens,
		trolley = { body = trolleyBody, cab = trolleyCab, lamp = trolleyLamp, home = trolleyHome },
		steam = steam,
		steamRate = steam.Rate,
		vend = vendFront,
		shafts = shafts,
		parts = parts,
		lights = lights,
		emitters = emitters,
		beams = beams,
	}
end

return MenuStationWing
