--!strict
--[[
	MenuBackdrop.luau
	Builds the harbour and night around Pier Nine: the three city glow layers,
	the far quay cranes and buoys, the drifting fog banks, rain, splashes and
	canopy drip, the ghost echo train on the empty rails, drifting page shards
	and the two big pages near the lens, plus the AirRule sky.
--]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local AirRule = require(Shared:WaitForChild("AirRule"))
local MenuData = require(Shared:WaitForChild("MenuData"))
local Theme = require(Shared:WaitForChild("Theme"))
local Kit = require(script.Parent:WaitForChild("MenuKit"))
local MenuTextures = require(script.Parent:WaitForChild("MenuTextures"))

local CHARCOAL_DARK = Kit.CHARCOAL_DARK
local STEEL = Kit.STEEL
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

-- Lit window grid on a building face: a SurfaceGui of small warm and cold panes,
-- so the far skyline reads as windows at night. GUI frames cost no scene parts.
local function addWindowGrid(body: Part, cols: number, rows: number, seed: number)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "LitWindowGrid"
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 4
	gui.LightInfluence = 0
	gui.Parent = body
	for row = 1, rows do
		for col = 1, cols do
			if (col * 7 + row * 13 + seed * 5) % 5 ~= 0 then
				local pane = Instance.new("Frame")
				pane.Name = "LitPane"
				pane.AnchorPoint = Vector2.new(0.5, 0.5)
				pane.Position = UDim2.fromScale((col - 0.5) / cols, 1 - (row - 0.5) / rows)
				pane.Size = UDim2.fromScale(0.5 / cols, 0.45 / rows)
				local warm = (col + row + seed) % 3 ~= 0
				pane.BackgroundColor3 = if warm then WINDOW_WARM else COLD_LAMP
				pane.BackgroundTransparency = if warm then 0.22 else 0.38
				pane.BorderSizePixel = 0
				pane.Parent = gui
			end
		end
	end
end

function MenuBackdrop.build(folder: Instance, set: Model, lowTier: boolean, textures: any): BackdropHandles
	-- ============================================================== city glow: three layers

	local windowGridId = textures.WindowGrid
	local function facadeTexture(body: Part, studsU: number, studsV: number)
		local tex = Instance.new("Texture")
		tex.Name = "WindowGrid"
		tex.Face = Enum.NormalId.Back
		tex.Texture = windowGridId
		tex.StudsPerTileU = studsU
		tex.StudsPerTileV = studsV
		tex.Color3 = Color3.new(2.2, 2.05, 1.8)
		tex.Parent = body
	end

	-- Near layer: six blocks on the far shore with lit window grids.
	local nearSpecs = {
		{ x = -16, z = -54, w = 13, h = 26, d = 12 },
		{ x = 6, z = -68, w = 14, h = 36, d = 13 },
		{ x = 30, z = -60, w = 14, h = 28, d = 13 },
		{ x = 54, z = -68, w = 15, h = 42, d = 14 },
		{ x = 82, z = -60, w = 15, h = 32, d = 12 },
		{ x = 110, z = -70, w = 14, h = 38, d = 13 },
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
			addWindowGrid(body, 4, 5, index + 2)
		end
	end

	-- Mid layer: eight slimmer towers with a lit window grid each.
	local midSpecs = {
		{ x = -36, h = 46 },
		{ x = -12, h = 58 },
		{ x = 14, h = 42 },
		{ x = 40, h = 64 },
		{ x = 66, h = 50 },
		{ x = 92, h = 70 },
		{ x = 118, h = 54 },
		{ x = 146, h = 62 },
	}
	for index, spec in midSpecs do
		local h = spec.h
		local w = 10 + (index % 3) * 2
		local z = -126 - (index % 2) * 22
		local tower = part(set, "MidTower", Vector3.new(w, h, w), at(spec.x, h / 2, z), CHARCOAL_DARK)
		part(set, "MidTowerRoof", Vector3.new(w * 0.6, 3, w * 0.6), at(spec.x, h + 1.5, z), CHARCOAL_DARK)
		addWindowGrid(tower, 3, 4, index)
	end

	-- Far ring: twelve low contrast slabs in haze.
	for index = 1, 12 do
		local angle = (index / 12) * math.pi * 2
		local rx = 100 + math.cos(angle) * 195
		local rz = -150 + math.sin(angle) * 150
		local rh = 38 + ((index * 29) % 34)
		local rw = 16 + ((index * 7) % 10)
		local slab = part(set, "FarRing", Vector3.new(rw, rh, 12), at(rx, rh / 2, rz), Color3.fromHex("#0E1626"))
		addWindowGrid(slab, 2, 3, index + 20)
	end
	-- Low cold city glow behind the far ring.
	part(
		set,
		"CityGlow",
		Vector3.new(320, 42, 1),
		at(40, 16, -212),
		Color3.fromHex("#162A52"),
		Enum.Material.Neon,
		{ Transparency = 0.8 }
	)

	-- ============================================================== harbour: far quay, cranes, buoys
	part(set, "HarbourQuay", Vector3.new(84, 1.4, 7), at(2, -0.3, -38), Color3.fromHex("#0B1220"))
	local function crane(index: number, cx: number, cz: number, dir: number)
		local dark = Color3.fromHex("#0E1726")
		part(set, `Crane{index}LegL`, Vector3.new(0.8, 17.6, 0.8), at(cx - 2.0, 9.2, cz), dark, Enum.Material.Metal)
		part(set, `Crane{index}LegR`, Vector3.new(0.8, 17.6, 0.8), at(cx + 2.0, 9.2, cz), dark, Enum.Material.Metal)
		part(set, `Crane{index}Beam`, Vector3.new(5.8, 0.6, 0.9), at(cx, 18.1, cz), dark, Enum.Material.Metal)
		part(
			set,
			`Crane{index}Boom`,
			Vector3.new(17, 0.5, 0.8),
			at(cx + dir * 4.6, 19.3, cz) * CFrame.Angles(0, 0, math.rad(12) * dir),
			dark,
			Enum.Material.Metal
		)
		part(set, `Crane{index}Cabin`, Vector3.new(1.8, 1.6, 1.8), at(cx + dir * 1.4, 17.0, cz + 0.5), dark)
		part(
			set,
			`Crane{index}Hook`,
			Vector3.new(0.3, 2.2, 0.3),
			at(cx + dir * 10.4, 19.5, cz),
			STEEL,
			Enum.Material.Metal
		)
		part(
			set,
			`Crane{index}Beacon`,
			Vector3.new(0.35, 0.35, 0.35),
			at(cx + dir * 12.7, 21.3, cz),
			COLD_LAMP,
			Enum.Material.Neon,
			{ Shape = Enum.PartType.Ball, Transparency = 0.25 }
		)
	end
	crane(1, -34, -38, 1)
	crane(2, -10, -39, -1)
	crane(3, 20, -38, 1)

	-- Two cold buoys out on the water.
	for index, spec in { { -36, -16 }, { 4, -23 } } do
		part(
			set,
			`Buoy{index}`,
			Vector3.new(0.9, 0.9, 0.9),
			at(spec[1], -2.3, spec[2]),
			COLD_LAMP,
			Enum.Material.Neon,
			{ Shape = Enum.PartType.Ball, Transparency = 0.35 }
		)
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

	-- The sky recipe lives in shared/AirRule.luau: one deep dome, a star shell,
	-- three nebula shells, two dark dust lanes and a seven star constellation
	-- with one gold accent star and one gold accent line. The dome is built from
	-- the two uploaded sky images, so it keeps its depth with no new upload.
	local sky = AirRule.Sky
	local function rgb(c: { number }): Color3
		return Color3.fromRGB(c[1], c[2], c[3])
	end
	local faces = {
		Enum.NormalId.Front,
		Enum.NormalId.Back,
		Enum.NormalId.Left,
		Enum.NormalId.Right,
		Enum.NormalId.Top,
		Enum.NormalId.Bottom,
	}
	-- Put the uploaded sky image on all six faces of a shell. An empty id keeps
	-- the shell's flat colour, so the sky never breaks before an upload.
	local function shellTexture(shell: Part, slot: string, tile: number, tint: Color3)
		local url = MenuTextures.url(slot)
		if url == "" then
			return
		end
		for _, face in faces do
			local tex = Instance.new("Texture")
			tex.Name = slot .. "Face"
			tex.Face = face
			tex.Texture = url
			tex.StudsPerTileU = tile
			tex.StudsPerTileV = tile
			tex.Color3 = tint
			tex.Transparency = 0.05
			tex.Parent = shell
		end
	end
	local function skyShell(name: string, pos: { number }, size: number, color: string, alpha: number): Part
		local shell = part(
			skySpin,
			name,
			Vector3.new(size, size, size),
			at(pos[1], pos[2], pos[3]),
			Color3.fromHex(color),
			Enum.Material.Neon
		)
		shell.Shape = Enum.PartType.Ball
		shell.Transparency = alpha
		shell.CastShadow = false
		return shell
	end

	local dome = skyShell(sky.dome.name, sky.dome.pos, sky.dome.size, sky.dome.color, sky.dome.alpha)
	shellTexture(dome, sky.dome.texture, sky.dome.tile, rgb(sky.dome.tint))
	local starDome = skyShell(sky.starDome.name, sky.center, sky.starDome.size, sky.starDome.color, sky.starDome.alpha)
	shellTexture(starDome, sky.starDome.texture, sky.starDome.tile, rgb(sky.starDome.tint))

	-- Nebula shells. Low end phones keep the base dome, the star shell and one
	-- nebula shell, and drop the rest of the depth.
	local shellCount = if lowTier then math.min(1, #sky.shells) else #sky.shells
	for index = 1, shellCount do
		local spec = sky.shells[index]
		local shell = skyShell(spec.name, spec.pos, spec.size, spec.color, spec.alpha)
		shellTexture(shell, "Nebula", spec.tile, rgb(spec.tint))
		if index == 1 then
			-- Soft glow sprite on the nebula core: the luminous heart of the sky.
			-- It rides the shell, so it costs no extra part.
			local glow = Instance.new("BillboardGui")
			glow.Name = "NebulaGlow"
			glow.Size = UDim2.fromScale(spec.size * 0.8, spec.size * 0.8)
			glow.MaxDistance = 2400
			glow.LightInfluence = 0
			glow.AlwaysOnTop = false
			local glowImage = Instance.new("ImageLabel")
			glowImage.BackgroundTransparency = 1
			glowImage.Size = UDim2.fromScale(1, 1)
			glowImage.Image = MenuTextures.url("Nebula")
			glowImage.ImageColor3 = Color3.fromRGB(150, 130, 235)
			glowImage.ImageTransparency = 0.72
			glowImage.Parent = glow
			glow.Parent = shell
		end
	end

	-- Dust lanes: dark ellipsoids that cut across the bright nebula core. They
	-- are the layer that makes the sky read as depth, not a flat gradient.
	if not lowTier then
		for index, lane in sky.dustLanes do
			local dust = part(
				skySpin,
				`DustLane{index}`,
				Vector3.new(lane.size[1], lane.size[2], lane.size[3]),
				at(lane.pos[1], lane.pos[2], lane.pos[3]) * CFrame.Angles(0, math.rad(lane.yaw), math.rad(lane.roll)),
				Color3.fromHex("#050912"),
				Enum.Material.Neon
			)
			dust.Shape = Enum.PartType.Ball
			dust.Transparency = lane.alpha
			dust.CastShadow = false
		end
	end

	-- Constellation: one invisible rig holds every star point as an attachment,
	-- so the lines cost no parts. Seven cold stars, one gold accent star and one
	-- gold line from it down to the last star.
	local rig = part(
		skySpin,
		"SkyRig",
		Vector3.new(1, 1, 1),
		at(sky.center[1], sky.center[2], sky.center[3]),
		Color3.new(0, 0, 0)
	)
	rig.Transparency = 1
	rig.CanCollide = false
	rig.CastShadow = false
	local starPoints: { Attachment } = {}
	local coldStar = rgb(sky.coldStar)
	local goldStar = rgb(sky.goldStar)
	local nodes: { any } = sky.nodes
	local links: { any } = sky.links
	for index, node in nodes do
		local isGold = node.gold == true
		local star = part(
			skySpin,
			if isGold then "GoldStar" else `SkyStar{index}`,
			Vector3.new(node.size, node.size, node.size),
			at(node.x, node.y, node.z),
			if isGold then goldStar else coldStar,
			Enum.Material.Neon
		)
		star.Shape = Enum.PartType.Ball
		star.Transparency = if isGold then 0.02 else 0.1
		star.CastShadow = false
		table.insert(
			starPoints,
			attachment(rig, Vector3.new(node.x - sky.center[1], node.y - sky.center[2], node.z - sky.center[3]))
		)
	end
	-- One soft gold halo behind the accent star: the sky's single warm point.
	local accentNode: any = nodes[sky.accentStar]
	local halo = part(
		skySpin,
		"GoldStarHalo",
		Vector3.new(22, 22, 22),
		at(accentNode.x, accentNode.y, accentNode.z - 1),
		goldStar,
		Enum.Material.Neon
	)
	halo.Shape = Enum.PartType.Ball
	halo.Transparency = 0.86
	halo.CastShadow = false
	for index, link in links do
		local isGold = link.gold == true
		local beam = Instance.new("Beam")
		beam.Name = if isGold then "GoldLine" else `ConstellationLink{index}`
		beam.Attachment0 = starPoints[link.a]
		beam.Attachment1 = starPoints[link.b]
		beam.Width0 = if isGold then 0.9 else 0.55
		beam.Width1 = if isGold then 0.55 else 0.4
		beam.LightEmission = 1
		beam.LightInfluence = 0
		beam.FaceCamera = true
		beam.Color = ColorSequence.new(if isGold then goldStar else coldStar)
		beam.Transparency = NumberSequence.new(if isGold then sky.goldAlpha else sky.linkAlpha)
		beam.Parent = skySpin
	end

	local lineSpots = {
		{ pos = Vector3.new(100, 168, -300), line = MenuData.Menu.SystemLines[1] },
		{ pos = Vector3.new(258, 146, -300), line = MenuData.Menu.SystemLines[2] },
		{ pos = Vector3.new(330, 78, -290), line = MenuData.Menu.SystemLines[3] },
	}
	for _, spot in lineSpots do
		local anchor =
			part(dressing, "SystemAnchor", Vector3.new(1, 1, 1), at(spot.pos.X, spot.pos.Y, spot.pos.Z), GOLD)
		anchor.Transparency = 1
		local billboard = Instance.new("BillboardGui")
		billboard.Name = "SystemLine"
		billboard.Size = UDim2.fromOffset(280, 26)
		billboard.AlwaysOnTop = true
		billboard.LightInfluence = 0
		billboard.MaxDistance = 1400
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
		limit.MaxTextSize = 18
		limit.MinTextSize = 8
		limit.Parent = label
	end

	-- ============================================================== fog, rain, splashes, drips
	local fogSheets: { FogSheet } = {}
	local fogSpecs = {
		{ x = -24, y = 0.2, z = -16, w = 42, h = 1.1, d = 6 },
		{ x = -6, y = 0.8, z = -29, w = 50, h = 1.4, d = 7 },
		{ x = -34, y = 1.4, z = -44, w = 44, h = 1.8, d = 8 },
		{ x = 4, y = 0.6, z = 0.4, w = 34, h = 0.5, d = 4 },
	}
	for index, spec in fogSpecs do
		local sheet = part(
			set,
			"FogBand",
			Vector3.new(spec.w, spec.h, spec.d),
			at(spec.x, spec.y, spec.z),
			FOG_COLOR,
			Enum.Material.SmoothPlastic,
			{ Transparency = 0.86 }
		)
		table.insert(fogSheets, {
			sheet = sheet,
			baseX = spec.x,
			baseY = spec.y,
			baseZ = spec.z,
			phase = index * 1.4,
		})
	end

	-- Low harbour mist out over the water: one emitter, lower rate on touch phones.
	local mistAnchor = part(
		set,
		"HarbourMist",
		Vector3.new(1, 1, 1),
		at(-22, -1.6, -18),
		Color3.fromHex("#5A708C"),
		nil,
		{ Transparency = 1 }
	)
	local harbourMist = Instance.new("ParticleEmitter")
	harbourMist.Name = "HarbourMist"
	harbourMist.EmissionDirection = Enum.NormalId.Top
	harbourMist.Rate = if lowTier then 4 else 9
	harbourMist.Lifetime = NumberRange.new(7, 11)
	harbourMist.Speed = NumberRange.new(0.2, 0.6)
	harbourMist.SpreadAngle = Vector2.new(180, 180)
	harbourMist.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 8),
		NumberSequenceKeypoint.new(1, 16),
	})
	harbourMist.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.92),
		NumberSequenceKeypoint.new(0.5, 0.86),
		NumberSequenceKeypoint.new(1, 1),
	})
	harbourMist.Color = ColorSequence.new(Color3.fromRGB(110, 140, 180))
	harbourMist.LightEmission = 0
	harbourMist.LightInfluence = 0.5
	harbourMist.Parent = mistAnchor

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

	-- Splash rings where the rain hits the big puddle on the quay.
	local splashAnchor =
		part(set, "SplashAnchor", Vector3.new(0.2, 0.2, 0.2), at(7, 0.06, 2.0), PAPER, nil, { Transparency = 1 })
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

	-- Slow drip from the hall canopy edge.
	local dripAnchor =
		part(set, "DripAnchor", Vector3.new(0.12, 0.12, 0.12), at(-2, 8.06, -1.1), PAPER, nil, { Transparency = 1 })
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

	-- ============================================================== ghost train, floating pages

	-- The echo of the last train: a cold cyan ghost that runs the empty rails
	-- every 16 seconds and never stops at the hall.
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
	ghost:PivotTo(at(-400, 0, 4.2))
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

	-- Floating pages: small loose sheets drifting inside the hall near the boards.
	local shards: { Shard } = {}
	local shardSpecs = {
		{ -16, 4.2, -8.6 },
		{ -12, 5.4, -4.4 },
		{ -6, 3.4, -7.2 },
		{ -1, 5.8, -5.6 },
		{ 4, 4.4, -6.8 },
		{ 9, 5.2, -7.4 },
		{ 14, 3.8, -4.8 },
		{ 19, 5.6, -8.2 },
	}
	for index, pos in shardSpecs do
		local base = Vector3.new(pos[1], pos[2], pos[3])
		local shardPart = part(
			set,
			"PageShard",
			Vector3.new(1.3, 0.03, 0.95),
			at(base.X, base.Y, base.Z),
			PAPER,
			Enum.Material.Neon,
			{ Transparency = 0.25 }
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
		{ baseY = 5.2, baseZ = 10.5, size = 3.4, speed = 0.85, offset = 0 },
		{ baseY = 8.2, baseZ = 11.5, size = 2.5, speed = 0.6, offset = 11 },
	}
	for _, spec in nearSpecsPages do
		local page = part(
			dressing,
			"NearPage",
			Vector3.new(spec.size, 0.05, spec.size * 0.72),
			at(-20, spec.baseY, spec.baseZ),
			PAPER,
			Enum.Material.SmoothPlastic,
			{ Transparency = 0.15 }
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
