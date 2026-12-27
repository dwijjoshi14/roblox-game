--!strict
--[[
	MenuBackdrop.luau
	Builds the city skyline layers, sky dressing, fog band, rain, splashes, canopy drip,
	the ghost train, page shards and near pages for the menu scene.
--]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local MenuData = require(Shared:WaitForChild("MenuData"))
local Theme = require(Shared:WaitForChild("Theme"))
local Kit = require(script.Parent:WaitForChild("MenuKit"))

local CHARCOAL_DARK = Kit.CHARCOAL_DARK
local WINDOW_WARM = Kit.WINDOW_WARM
local COLD_LAMP = Kit.COLD_LAMP
local FOG_COLOR = Kit.FOG_COLOR
local GOLD = Kit.GOLD
local PAPER = Kit.PAPER
local CYAN = Kit.CYAN
local at = Kit.at
local part = Kit.part
local attachment = Kit.attachment

type FogSheet = { sheet: Part, baseX: number, baseY: number, baseZ: number, phase: number }
type Shard = { part: Part, base: Vector3, phase: number, speed: number, amplitude: number }
type NearPage = { part: Part, baseY: number, baseZ: number, speed: number, offset: number }

export type BackdropHandles = {
	fogSheets: { FogSheet },
	rainRig: Part,
	skySpin: Model,
	ghost: Model,
	ghostBody: Part,
	ghostLight: PointLight,
	ghostHighlight: Highlight,
	shards: { Shard },
	nearPages: { NearPage },
}

local MenuBackdrop = {}

function MenuBackdrop.build(folder: Instance, set: Model, lowTier: boolean, textures: any): BackdropHandles
	-- ============================================================== city: three layers

	local windowGridId = textures.WindowGrid
	local function facadeTexture(body: Part, studsU: number, studsV: number)
		local tex = Instance.new("Texture")
		tex.Name = "WindowGrid"
		tex.Face = Enum.NormalId.Back
		tex.Texture = windowGridId
		tex.StudsPerTileU = studsU
		tex.StudsPerTileV = studsV
		tex.Color3 = Color3.new(3.2, 3.0, 2.6)
		tex.Parent = body
	end

	-- Near layer: seven blocks with lit window grids.
	local nearSpecs = {
		{ x = 10, z = -62, w = 13, h = 30, d = 12 },
		{ x = 27, z = -70, w = 15, h = 40, d = 13 },
		{ x = 46, z = -64, w = 12, h = 26, d = 12 },
		{ x = 88, z = -70, w = 16, h = 44, d = 14 },
		{ x = 108, z = -62, w = 13, h = 32, d = 12 },
		{ x = 126, z = -72, w = 15, h = 38, d = 13 },
		{ x = -14, z = -86, w = 16, h = 34, d = 14 },
	}
	for index, spec in nearSpecs do
		local body = part(
			set,
			"NearBuilding",
			Vector3.new(spec.w, spec.h, spec.d),
			at(spec.x, spec.h / 2, spec.z),
			Color3.fromHex("#10141F")
		)
		part(
			set,
			"NearParapet",
			Vector3.new(spec.w + 0.5, 0.7, spec.d + 0.5),
			at(spec.x, spec.h + 0.35, spec.z),
			Color3.fromHex("#0A0F1C")
		)
		if windowGridId ~= "" then
			facadeTexture(body, spec.w * 0.5, spec.h * 0.62)
		else
			-- Fallback window grid: a 3 x 2 set of bright windows per block, so the near
			-- skyline reads on a phone instead of standing as black slabs (and the scene
			-- stays inside the 360 part phone budget).
			for row = 0, 1 do
				for col = 0, 2 do
					local warm = (index + row + col) % 3 ~= 0
					part(
						set,
						"NearWindow",
						Vector3.new(spec.w * 0.16, 0.6, 0.12),
						at(spec.x + (col - 1) * spec.w * 0.29, spec.h * (0.3 + row * 0.34), spec.z + spec.d / 2 + 0.07),
						if warm then WINDOW_WARM else COLD_LAMP,
						Enum.Material.Neon,
						{ Transparency = 0.12 }
					)
				end
			end
		end
	end

	-- Haze bands in front of the near layer: thin sheets facing the menu camera (which
	-- looks along +X), between the buildings and the lens, so the silhouettes lift off
	-- the night sky on a phone.
	for _, band in
		{
			{ y = 9, h = 15, x = 3, w = 150, t = 0.84 },
			{ y = 4, h = 7, x = -14, w = 110, t = 0.88 },
		}
	do
		part(
			set,
			"SkylineHaze",
			Vector3.new(0.3, band.h, band.w),
			at(band.x, band.y, -46),
			Color3.fromHex("#41567F"),
			Enum.Material.Neon,
			{ Transparency = band.t, CanCollide = false }
		)
	end

	-- Mid layer: eight slimmer towers with two cold strips each.
	local midSpecs = {
		{ x = -30, h = 46 },
		{ x = -8, h = 58 },
		{ x = 18, h = 42 },
		{ x = 42, h = 64 },
		{ x = 66, h = 50 },
		{ x = 92, h = 70 },
		{ x = 118, h = 54 },
		{ x = 146, h = 62 },
	}
	for index, spec in midSpecs do
		local h = spec.h
		local w = 10 + (index % 3) * 2
		local z = -132 - (index % 2) * 22
		part(set, "MidTower", Vector3.new(w, h, w), at(spec.x, h / 2, z), CHARCOAL_DARK)
		part(set, "MidTowerRoof", Vector3.new(w * 0.6, 3, w * 0.6), at(spec.x, h + 1.5, z), CHARCOAL_DARK)
		for row = 0, 1 do
			part(
				set,
				"MidWindow",
				Vector3.new(w * 0.6, 0.7, 0.12),
				at(spec.x, h * (0.55 + row * 0.2), z + w / 2 + 0.07),
				COLD_LAMP,
				Enum.Material.Neon,
				{ Transparency = 0.45 }
			)
		end
	end

	-- Far ring: twelve low contrast slabs in haze.
	for index = 1, 12 do
		local angle = (index / 12) * math.pi * 2
		local rx = 110 + math.cos(angle) * 190
		local rz = -150 + math.sin(angle) * 150
		local rh = 38 + ((index * 29) % 34)
		local rw = 16 + ((index * 7) % 10)
		part(set, "FarRing", Vector3.new(rw, rh, 12), at(rx, rh / 2, rz), Color3.fromHex("#0E1626"))
	end

	-- ============================================================== sky, nebula, constellations

	local dressing = Instance.new("Model")
	dressing.Name = "SkyDressing"
	dressing.Parent = folder

	-- The whole painted sky sits in one model so MenuScene can turn it slowly.
	local skySpin = Instance.new("Model")
	skySpin.Name = "SkySpin"
	skySpin.Parent = dressing
	skySpin.WorldPivot = at(200, 120, -300)

	-- Bright nebula core and horizon glow: lifts the sky off pure black.
	local skyGlowSpecs = {
		{ pos = Vector3.new(230, 158, -400), size = 440, color = Color3.fromHex("#2E2A72"), alpha = 0.7 },
		{ pos = Vector3.new(-40, 58, -350), size = 280, color = Color3.fromHex("#243A78"), alpha = 0.76 },
	}
	for _, spec in skyGlowSpecs do
		local glowBall = part(
			dressing,
			"SkyGlow",
			Vector3.new(spec.size, spec.size, spec.size),
			at(spec.pos.X, spec.pos.Y, spec.pos.Z),
			spec.color,
			Enum.Material.Neon
		)
		glowBall.Shape = Enum.PartType.Ball
		glowBall.Transparency = spec.alpha
	end

	local nebulaSpecs = {
		{ pos = Vector3.new(160, 132, -330), size = 340, color = Color3.fromHex("#3A2A6E") },
		{ pos = Vector3.new(300, 92, -260), size = 260, color = Color3.fromHex("#1F3A8A") },
	}
	for _, spec in nebulaSpecs do
		local ball = part(
			skySpin,
			"NebulaGlow",
			Vector3.new(spec.size, spec.size, spec.size),
			at(spec.pos.X, spec.pos.Y, spec.pos.Z),
			spec.color,
			Enum.Material.Neon
		)
		ball.Shape = Enum.PartType.Ball
		ball.Transparency = 0.15
	end

	local starColor = Color3.fromHex("#BFD8FF")
	local function addSkyStar(x: number, y: number, z: number, size: number): Attachment
		local star = part(skySpin, "SkyStar", Vector3.new(size, size, size), at(x, y, z), starColor, Enum.Material.Neon)
		star.Shape = Enum.PartType.Ball
		return attachment(star, Vector3.new(0, 0, 0))
	end
	local function addLink(a: Attachment, b: Attachment)
		local beam = Instance.new("Beam")
		beam.Name = "ConstellationLink"
		beam.Attachment0 = a
		beam.Attachment1 = b
		beam.Width0 = 0.8
		beam.Width1 = 0.8
		beam.LightEmission = 1
		beam.LightInfluence = 0
		beam.FaceCamera = true
		beam.Color = ColorSequence.new(GOLD)
		beam.Transparency = NumberSequence.new(0.25)
		beam.Parent = skySpin
	end
	local groupA: { Attachment } = {}
	for index = 0, 6 do
		table.insert(groupA, addSkyStar(50 + index * 42, 118 + math.sin(index * 1.1) * 20, -300 - (index % 2) * 20, 5))
	end
	local groupB: { Attachment } = {}
	for index = 0, 4 do
		table.insert(groupB, addSkyStar(120 + index * 46, 66 + math.cos(index * 1.3) * 14, -280, 4.5))
	end
	for index = 1, #groupA - 1 do
		addLink(groupA[index], groupA[index + 1])
	end
	addLink(groupA[4], groupA[7])
	for index = 1, #groupB - 1 do
		addLink(groupB[index], groupB[index + 1])
	end

	-- Gold system lines: kept in the upper and right sky, clear of the title and the
	-- Fourth Wall line on the 801 x 413 phone size. Each label is scaled below 1.0.
	local lineSpots = {
		{ pos = Vector3.new(64, 34, -3.8), line = MenuData.Menu.SystemLines[1] },
		{ pos = Vector3.new(74.8, 23.9, 22.4), line = MenuData.Menu.SystemLines[2] },
		{ pos = Vector3.new(62.9, 13.9, 2.7), line = MenuData.Menu.SystemLines[3] },
	}
	for _, spot in lineSpots do
		local anchor =
			part(dressing, "SystemAnchor", Vector3.new(1, 1, 1), at(spot.pos.X, spot.pos.Y, spot.pos.Z), GOLD)
		anchor.Transparency = 1
		local billboard = Instance.new("BillboardGui")
		billboard.Name = "SystemLine"
		billboard.Size = UDim2.fromOffset(220, 20)
		billboard.AlwaysOnTop = true
		billboard.LightInfluence = 0
		billboard.MaxDistance = 400
		billboard.Adornee = anchor
		billboard.Parent = anchor
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.Text = `[ {spot.line} ]`
		label.FontFace = Theme.Font.Mono
		label.TextColor3 = GOLD
		label.TextTransparency = 0.08
		label.TextScaled = true
		label.Parent = billboard
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = 14
		limit.MinTextSize = 7
		limit.Parent = label
	end

	-- ============================================================== fog, rain, splashes, drips

	local fogSheets: { FogSheet } = {}
	for index = 0, 3 do
		local fx = -10 + index * 15
		local fy = 1.1 + (index % 2) * 0.45
		local fz = -3.6 - (index % 2) * 3.2
		local sheet = part(
			set,
			"FogBand",
			Vector3.new(46, 0.55, 5),
			at(fx, fy, fz),
			FOG_COLOR,
			Enum.Material.SmoothPlastic,
			{ Transparency = 0.87 }
		)
		table.insert(fogSheets, { sheet = sheet, baseX = fx, baseY = fy, baseZ = fz, phase = index * 1.4 })
	end

	-- Rain rig that follows the camera.
	local rainRig = part(set, "RainRig", Vector3.new(1, 1, 1), at(0, 12, 10), PAPER, Enum.Material.SmoothPlastic, {
		Transparency = 1,
	})
	local rainAttachment = attachment(rainRig, Vector3.new(0, 0, 0))
	local rain = Instance.new("ParticleEmitter")
	rain.Name = "Rain"
	rain.EmissionDirection = Enum.NormalId.Bottom
	rain.Rate = if lowTier then 40 else 70
	rain.Lifetime = NumberRange.new(0.35, 0.6)
	rain.Speed = NumberRange.new(34, 44)
	rain.SpreadAngle = Vector2.new(4, 4)
	rain.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.11),
		NumberSequenceKeypoint.new(1, 0.05),
	})
	rain.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.2),
		NumberSequenceKeypoint.new(1, 0.85),
	})
	rain.Color = ColorSequence.new(COLD_LAMP)
	rain.LightEmission = 0.45
	rain.LightInfluence = 0.6
	if textures.RainStreak ~= "" then
		rain.Texture = textures.RainStreak
	end
	rain.Parent = rainAttachment

	-- Splash rings where the rain hits the big puddle.
	local splashAnchor =
		part(set, "SplashAnchor", Vector3.new(0.2, 0.2, 0.2), at(12, 0.08, -3.6), PAPER, nil, { Transparency = 1 })
	local splashAttachment = attachment(splashAnchor, Vector3.new(0, 0, 0))
	local splash = Instance.new("ParticleEmitter")
	splash.Name = "SplashRings"
	splash.EmissionDirection = Enum.NormalId.Top
	splash.Rate = if lowTier then 9 else 16
	splash.Lifetime = NumberRange.new(0.45, 0.7)
	splash.Speed = NumberRange.new(0.4, 1.2)
	splash.SpreadAngle = Vector2.new(85, 85)
	splash.Acceleration = Vector3.new(0, -1.2, 0)
	splash.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.12),
		NumberSequenceKeypoint.new(1, 1.5),
	})
	splash.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(0.6, 0.55),
		NumberSequenceKeypoint.new(1, 1),
	})
	splash.Color = ColorSequence.new(COLD_LAMP)
	splash.LightEmission = 0.5
	splash.LightInfluence = 0
	if textures.Ring ~= "" then
		splash.Texture = textures.Ring
	end
	splash.Parent = splashAttachment

	-- Slow drip from the canopy edge.
	local dripAnchor =
		part(set, "DripAnchor", Vector3.new(0.12, 0.12, 0.12), at(9, 8.28, -2.86), PAPER, nil, { Transparency = 1 })
	local dripAttachment = attachment(dripAnchor, Vector3.new(0, 0, 0))
	local drip = Instance.new("ParticleEmitter")
	drip.Name = "CanopyDrip"
	drip.EmissionDirection = Enum.NormalId.Bottom
	drip.Rate = 4
	drip.Lifetime = NumberRange.new(0.5, 0.62)
	drip.Speed = NumberRange.new(2, 4)
	drip.SpreadAngle = Vector2.new(2, 2)
	drip.Acceleration = Vector3.new(0, -42, 0)
	drip.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.07),
		NumberSequenceKeypoint.new(0.8, 0.1),
		NumberSequenceKeypoint.new(1, 0.05),
	})
	drip.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(1, 0.65),
	})
	drip.Color = ColorSequence.new(COLD_LAMP)
	drip.LightEmission = 0.4
	drip.LightInfluence = 0.3
	if textures.RainStreak ~= "" then
		drip.Texture = textures.RainStreak
	end
	drip.Parent = dripAttachment

	-- ============================================================== ghost train, pages

	local ghost = Instance.new("Model")
	ghost.Name = "GhostTrain"
	ghost.Parent = set
	local ghostBody = part(
		ghost,
		"GhostBody",
		Vector3.new(52, 4.2, 3.4),
		at(0, 2.7, 0),
		CYAN,
		Enum.Material.Neon,
		{ Transparency = 0.82 }
	)
	for windowIndex = 1, 6 do
		local wx = -22 + (windowIndex - 1) * 8.8
		part(
			ghost,
			"GhostWindow",
			Vector3.new(3.6, 1.3, 0.1),
			at(wx, 3.4, 1.74),
			CYAN,
			Enum.Material.Neon,
			{ Transparency = 0.45 }
		)
	end
	ghost.PrimaryPart = ghostBody
	ghost:PivotTo(at(-400, 0, 0))
	local ghostLight = Instance.new("PointLight")
	ghostLight.Name = "GhostGlow"
	ghostLight.Color = CYAN
	ghostLight.Brightness = 0
	ghostLight.Range = 34
	ghostLight.Shadows = false
	ghostLight.Parent = ghostBody
	local ghostHighlight = Instance.new("Highlight")
	ghostHighlight.Name = "GhostHighlight"
	ghostHighlight.FillColor = CYAN
	ghostHighlight.FillTransparency = 1
	ghostHighlight.OutlineColor = CYAN
	ghostHighlight.OutlineTransparency = 1
	ghostHighlight.Parent = ghost

	-- Page shards drifting in the middle distance.
	local shards: { Shard } = {}
	for index = 1, 8 do
		-- Kept behind the camera plane (z_cam <= 0 for the menu camera), small and faint,
		-- so they never drift across the lens as big white blobs.
		local base = Vector3.new(-17 - ((index * 7) % 13), 2.5 + ((index * 5) % 11), 2 + ((index * 3) % 12))
		local shardPart = part(
			set,
			"PageShard",
			Vector3.new(0.95, 0.03, 0.7),
			at(base.X, base.Y, base.Z),
			PAPER,
			Enum.Material.Neon,
			{ Transparency = 0.62 }
		)
		table.insert(shards, {
			part = shardPart,
			base = base,
			phase = index * 1.7,
			speed = 0.35 + (index % 4) * 0.12,
			amplitude = 1.2 + (index % 3) * 0.8,
		})
	end

	-- Two big pages that drift past the camera, close to the lens.
	local nearPages: { NearPage } = {}
	local nearSpecsPages = {
		{ baseY = 7.5, baseZ = 16.6, size = 2.1, speed = 0.85, offset = 0 },
		{ baseY = 11.2, baseZ = 17.4, size = 1.7, speed = 0.6, offset = 11 },
	}
	for _, spec in nearSpecsPages do
		local page = part(
			dressing,
			"NearPage",
			Vector3.new(spec.size, 0.05, spec.size * 0.72),
			at(-20, spec.baseY, spec.baseZ),
			PAPER,
			Enum.Material.SmoothPlastic,
			{ Transparency = 0.45 }
		)
		table.insert(nearPages, {
			part = page,
			baseY = spec.baseY,
			baseZ = spec.baseZ,
			speed = spec.speed,
			offset = spec.offset,
		})
	end

	return {
		fogSheets = fogSheets,
		rainRig = rainRig,
		skySpin = skySpin,
		ghost = ghost,
		ghostBody = ghostBody,
		ghostLight = ghostLight,
		ghostHighlight = ghostHighlight,
		shards = shards,
		nearPages = nearPages,
	}
end

return MenuBackdrop
