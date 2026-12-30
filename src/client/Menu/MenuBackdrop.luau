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
local Kit = require(script.Parent:WaitForChild("MenuKit"))
local MenuTextures = require(script.Parent:WaitForChild("MenuTextures"))

local CHARCOAL_DARK = Kit.CHARCOAL_DARK
local STEEL = Kit.STEEL
local WINDOW_WARM = Kit.WINDOW_WARM
local COLD_LAMP = Kit.COLD_LAMP
local FOG_COLOR = Kit.FOG_COLOR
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
	skyArcParts: { BasePart },
	skyArcBeams: { Beam },
	ghost: Model,
	ghostBody: Part,
	ghostLight: PointLight,
	ghostHighlight: Highlight,
	shards: { Shard },
	nearPages: { NearPage },
}

local MenuBackdrop = {}

-- Lit window grid on a building face: a SurfaceGui of small warm and cold panes.
-- Round 12: a rich pane is its own little scene instead of a flat stamp: a warm
-- vertical gradient inside the glass, a darker curtain edge and sill, a hairline
-- mullion, varied brightness per pane, a couple of dark panes, and a very faint
-- larger frame behind it that reads as bloom spill onto the facade. Far slabs
-- keep the plain pane so the phone draw cost stays low.
local function addWindowGrid(body: Part, cols: number, rows: number, seed: number, rich: boolean?)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "LitWindowGrid"
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = if rich then 8 else 4
	gui.LightInfluence = 0
	gui.Parent = body
	local paneW = (if rich then 0.56 else 0.5) / cols
	local paneH = (if rich then 0.46 else 0.45) / rows
	for row = 1, rows do
		for col = 1, cols do
			local key = col * 7 + row * 13 + seed * 5
			local cx = (col - 0.5) / cols
			local cy = 1 - (row - 0.5) / rows
			if rich and (key % 11 == 0 or key % 17 == 0) then
				-- A dark window: heavy blind down, only a cool catch of glass.
				local dark = Instance.new("Frame")
				dark.Name = "DarkPane"
				dark.AnchorPoint = Vector2.new(0.5, 0.5)
				dark.Position = UDim2.fromScale(cx, cy)
				dark.Size = UDim2.fromScale(paneW, paneH)
				dark.BackgroundColor3 = Color3.fromRGB(12, 17, 30)
				dark.BackgroundTransparency = 0.2
				dark.BorderSizePixel = 0
				dark.ZIndex = 2
				dark.Parent = gui
				local catch = Instance.new("Frame")
				catch.Name = "GlassCatch"
				catch.AnchorPoint = Vector2.new(0.5, 0.5)
				catch.Position = UDim2.fromScale(0.3, 0.42)
				catch.Size = UDim2.fromScale(0.2, 0.72)
				catch.BackgroundColor3 = Color3.fromRGB(74, 96, 128)
				catch.BackgroundTransparency = 0.72
				catch.BorderSizePixel = 0
				catch.ZIndex = 3
				catch.Parent = dark
			elseif key % 5 ~= 0 then
				local warm = (col + row + seed) % 3 ~= 0
				local base = if warm then WINDOW_WARM else COLD_LAMP
				local shade = if rich then 0.72 + ((key * 37) % 11) / 11 * 0.52 else 1
				local lit = Color3.new(
					math.clamp(base.R * shade, 0, 1),
					math.clamp(base.G * shade, 0, 1),
					math.clamp(base.B * shade, 0, 1)
				)
				local pane = Instance.new("Frame")
				pane.Name = "LitPane"
				pane.AnchorPoint = Vector2.new(0.5, 0.5)
				pane.Position = UDim2.fromScale(cx, cy)
				pane.Size = UDim2.fromScale(paneW, paneH)
				pane.BackgroundColor3 = lit
				-- Round 31: the near block panes (not rich) step back from 0.22 to
				-- 0.40 so the warm window stacks stop competing with the title.
				pane.BackgroundTransparency = if rich
					then 0.12 + ((key * 3) % 5) * 0.05
					else 0.40 + ((key * 3) % 5) * 0.05
				pane.BorderSizePixel = 0
				pane.ZIndex = 2
				pane.Parent = gui
				if rich then
					-- Spill: a larger, very faint copy behind the pane. It reads as
					-- light bleeding onto the wall around the window.
					local spill = Instance.new("Frame")
					spill.Name = "Spill"
					spill.AnchorPoint = Vector2.new(0.5, 0.5)
					spill.Position = UDim2.fromScale(0.5, 0.5)
					spill.Size = UDim2.fromScale(2.3, 2.2)
					spill.BackgroundColor3 = lit
					spill.BackgroundTransparency = 0.88
					spill.BorderSizePixel = 0
					spill.ZIndex = 1
					spill.Parent = pane
					-- Warm inner gradient: brighter ceiling glow at the top, deeper
					-- amber at the sill.
					local grad = Instance.new("UIGradient")
					grad.Rotation = 90
					grad.Color = ColorSequence.new({
						ColorSequenceKeypoint.new(0, lit:Lerp(Color3.fromRGB(255, 240, 204), 0.5)),
						ColorSequenceKeypoint.new(0.5, lit),
						ColorSequenceKeypoint.new(1, lit:Lerp(Color3.fromRGB(84, 44, 16), 0.55)),
					})
					grad.Parent = pane
					-- Curtain edge on one side: a darker vertical band, the side
					-- chosen by the key so the rows do not line up.
					local curtain = Instance.new("Frame")
					curtain.Name = "Curtain"
					curtain.AnchorPoint = Vector2.new(0, 0.5)
					curtain.Position = if key % 2 == 0 then UDim2.fromScale(0, 0.5) else UDim2.fromScale(0.66, 0.5)
					curtain.Size = UDim2.fromScale(0.34, 1)
					curtain.BackgroundColor3 = Color3.fromRGB(58, 36, 18)
					curtain.BackgroundTransparency = 0.45
					curtain.BorderSizePixel = 0
					curtain.ZIndex = 3
					curtain.Parent = pane
					-- Sill: a dark strip at the bottom of the glass.
					local sill = Instance.new("Frame")
					sill.Name = "Sill"
					sill.AnchorPoint = Vector2.new(0, 1)
					sill.Position = UDim2.fromScale(0, 1)
					sill.Size = UDim2.fromScale(1, 0.16)
					sill.BackgroundColor3 = Color3.fromRGB(30, 22, 14)
					sill.BackgroundTransparency = 0.35
					sill.BorderSizePixel = 0
					sill.ZIndex = 3
					sill.Parent = pane
					-- Mullion: a hairline that splits the glass into two panes.
					if key % 3 ~= 0 then
						local bar = Instance.new("Frame")
						bar.Name = "Mullion"
						bar.AnchorPoint = Vector2.new(0.5, 0.5)
						bar.Position = UDim2.fromScale(0.5, 0.5)
						bar.Size = UDim2.new(0, 1, 1, 0)
						bar.BackgroundColor3 = Color3.fromRGB(26, 20, 14)
						bar.BackgroundTransparency = 0.35
						bar.BorderSizePixel = 0
						bar.ZIndex = 4
						bar.Parent = pane
					end
				end
			end
		end
	end
end

function MenuBackdrop.build(folder: Instance, set: Model, lowTier: boolean, textures: any): BackdropHandles
	-- ============================================================== city glow: three layers

	local windowGridId = textures.WindowGrid
	-- Round 29: the facade grid takes a brightness so the near blocks can sit back
	-- as dark mass with a few dim windows instead of a wall of lit panes.
	local function facadeTexture(body: Part, studsU: number, studsV: number, grain: number?)
		local tex = Instance.new("Texture")
		tex.Name = "WindowGrid"
		tex.Face = Enum.NormalId.Back
		tex.Texture = windowGridId
		tex.StudsPerTileU = studsU
		tex.StudsPerTileV = studsV
		local g = grain or 1
		tex.Color3 = Color3.new(2.2 * g, 2.05 * g, 1.8 * g)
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
			facadeTexture(body, spec.w * 0.5, spec.h * 0.62, 0.42)
		else
			addWindowGrid(body, 4, 5, index + 2, true)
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
		-- Round 29: every other mid tower stays dark, so the mid layer reads as
		-- shapes, not a field of lit windows.
		if index % 2 == 1 then
			addWindowGrid(tower, 3, 4, index, true)
		end
	end

	-- Far ring: twelve low contrast slabs in haze.
	for index = 1, 12 do
		-- Round 11: the ring used to close at z = 0, so its front-left slabs sat
		-- 40 studs from the crane camera and hazed into a pale quad at the top
		-- of the first menu key. The whole ring is pushed back behind the hall
		-- (z from -390 to -130) and a little wider, so every slab stays at least
		-- about 145 studs from the camera and reads as skyline in the haze.
		local angle = (index / 12) * math.pi * 2
		local rx = 100 + math.cos(angle) * 215
		local rz = -260 + math.sin(angle) * 130
		local rh = 30 + ((index * 29) % 20)
		local rw = 16 + ((index * 7) % 10)
		-- Round 29: the far ring is a pure dark silhouette against the nebula; no
		-- window grid on the far slabs.
		part(set, "FarRing", Vector3.new(rw, rh, 12), at(rx, rh / 2, rz), Color3.fromHex("#0A1120"))
	end
	-- Round 10: the low Neon "CityGlow" plane behind the far ring was removed.
	-- Haze turned it into a flat pale card that peeked between the towers at the
	-- top of the menu frame. The far ring, Atmosphere and Sky now carry the glow.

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
	-- Round 31: crane 1 moved from x = -34 to x = -24 (boom turned left) so its
	-- legs sit behind the phone wordmark instead of across the left sky pocket.
	crane(1, -24, -38, -1)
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
	-- Round 10: the sky shells are gone. A Texture on a Ball draws as a flat
	-- quad, and the big Neon balls read as flat blue cards, or washed the whole
	-- hall pale blue when the crane camera passed into one. The engine Sky
	-- carries the star field; one soft glow sprite on the constellation rig
	-- carries the nebula (NebulaGlow, below).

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
	-- Soft nebula glow: the image fades at its edges, so the sky reads as glow
	-- with no hard outline. It rides the rig, so it costs no extra part.
	-- Round 30: one billboard, one nebula image. A smaller, denser sprite that
	-- sits inside the sky band instead of a huge faint one centred above the
	-- frame. glowSpan stays the reference so the phone tier scales the same.
	local glowSpan = sky.shells[1].size
	local glow = Instance.new("BillboardGui")
	glow.Name = "NebulaGlow"
	glow.Size = UDim2.fromScale(glowSpan * 0.55, glowSpan * 0.38)
	glow.MaxDistance = 2400
	glow.LightInfluence = 0
	glow.AlwaysOnTop = false
	local glowImage = Instance.new("ImageLabel")
	glowImage.BackgroundTransparency = 1
	glowImage.Size = UDim2.fromScale(1, 1)
	glowImage.Image = MenuTextures.url("Nebula")
	-- Round 31: pulled back from 0.30 to 0.44 and dimmed, so the phone sky band
	-- sits between the round 29 and round 30 readings instead of washed out.
	glowImage.ImageColor3 = Color3.fromRGB(140, 116, 228)
	glowImage.ImageTransparency = 0.44
	glowImage.Parent = glow
	-- Round 30: the glow centre sits in the top band of the hub frame at the
	-- left of centre, so the far dark mass is silhouetted against a glow that
	-- reads. Same billboard, no new part.
	-- Round 31: the settled hub camera moves the visible sky to the left
	-- pocket, so the glow centre moves with it (behind the constellation, at
	-- nx about -1.0, ny about -0.65) and stays behind the stars in depth.
	glow.StudsOffset = Vector3.new(-414, -48, -10)
	glow.Parent = rig
	local starPoints: { Attachment } = {}
	local skyArcParts: { BasePart } = {}
	local skyArcBeams: { Beam } = {}
	local coldStar = rgb(sky.coldStar)
	-- Round 33: the accent ball and gold line use the warm render tone (see
	-- AirRule.Sky.goldBall); the palette gold stays the data colour.
	local goldStar = rgb(sky.goldBall)
	local nodes: { any } = sky.nodes
	local links: { any } = sky.links
	-- Round 37: the cold star balls are kept for the beam attachments and the
	-- arc geometry but drawn clear. MenuSky draws each cold star as a soft GUI
	-- point with a glint, with the same centre and footprint; the gold star
	-- keeps its world glow. No new part, light, emitter or beam.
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
		star.Transparency = 1
		star.CastShadow = false
		table.insert(skyArcParts, star)
		table.insert(
			starPoints,
			attachment(rig, Vector3.new(node.x - sky.center[1], node.y - sky.center[2], node.z - sky.center[3]))
		)
	end
	-- One soft gold glow behind the accent star: the sky's single warm point.
	-- Round 32: a dim halo ball and a pale core ball; round 33: warm core and
	-- halo balls. At 1920x1080 the opaque ball edges read as a hard brown ring.
	-- Round 35: the two flat discs are replaced by 24 nested Neon balls whose
	-- cumulative alpha follows a smooth falloff from the warm gold centre to
	-- zero at the rim, so there is no band edge. The gold star ball itself is
	-- kept for the arc geometry but drawn clear; the glow layers are the star.
	local accentNode: any = nodes[sky.accentStar]
	local goldGlow = rgb(sky.goldGlow)
	local goldHalo = rgb(sky.goldHalo)
	local goldStarPart: BasePart? = nil
	for _, piece in skyArcParts do
		if piece.Name == "GoldStar" then
			goldStarPart = piece
			break
		end
	end
	if goldStarPart then
		goldStarPart.Transparency = 1
	end
	-- Round 35: the hard brown ring came from two flat discs. The glow is now
	-- 24 nested Neon balls with a smooth cumulative alpha profile
	-- target = 0.94 * (1 - radius^2)^2 from the rim (radius 1, alpha 0) to the
	-- warm core (radius 0.10, alpha 0.92). No extra light, emitter or beam.
	local glowLayers = 24
	local glowInner = 0.1
	local glowAlpha = 0.94
	local glowOuter = 32
	local glowPrev = 0
	for index = 1, glowLayers do
		local t = (index - 1) / (glowLayers - 1)
		local radius = 1 - t * (1 - glowInner)
		local target = glowAlpha * (1 - radius * radius) ^ 2
		local stepAlpha = math.clamp(1 - (1 - target) / (1 - glowPrev), 0, 0.9)
		glowPrev = target
		local size = glowOuter * radius
		local layer = part(
			skySpin,
			if index == 1 then "GoldStarHalo" elseif index == glowLayers then "GoldStarCore" else `GoldStarGlow{index}`,
			Vector3.new(size, size, size),
			at(accentNode.x, accentNode.y, accentNode.z - 1),
			goldHalo:Lerp(goldGlow, t * t),
			Enum.Material.Neon
		)
		layer.Shape = Enum.PartType.Ball
		layer.Transparency = 1 - stepAlpha
		layer.CastShadow = false
		table.insert(skyArcParts, layer)
	end
	for index, link in links do
		local isGold = link.gold == true
		local beam = Instance.new("Beam")
		beam.Name = if isGold then "GoldLine" else `ConstellationLink{index}`
		beam.Attachment0 = starPoints[link.a]
		beam.Attachment1 = starPoints[link.b]
		-- Round 32: wider links (0.55 / 0.4 to 0.85 / 0.6, gold 0.9 / 0.55 to
		-- 1.3 / 0.8) so the chain reads as one line at 568x320.
		-- Round 33: the arc is twice the span, so the links scale with it.
		beam.Width0 = if isGold then 2.8 else 1.9
		beam.Width1 = if isGold then 1.7 else 1.3
		beam.LightEmission = 1
		beam.LightInfluence = 0
		beam.FaceCamera = true
		beam.Color = ColorSequence.new(if isGold then goldStar else coldStar)
		beam.Transparency = NumberSequence.new(if isGold then sky.goldAlpha else sky.linkAlpha)
		beam.Parent = skySpin
		table.insert(skyArcBeams, beam)
	end

	-- ============================================================== fog, rain, splashes, drips
	local fogSheets: { FogSheet } = {}
	local fogSpecs = {
		{ x = -24, y = 0.2, z = -16, w = 42, h = 1.1, d = 6 },
		{ x = -6, y = 0.8, z = -29, w = 50, h = 1.4, d = 7 },
		{ x = -34, y = 1.4, z = -44, w = 44, h = 1.8, d = 8 },
		{ x = 4, y = 0.6, z = 0.4, w = 34, h = 0.5, d = 4 },
		{ x = 62, y = 0.5, z = 3.2, w = 40, h = 0.7, d = 6 },
		{ x = 78, y = 0.9, z = 8.4, w = 34, h = 0.9, d = 5 },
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
	-- Round 8: the ghost is one cold blue shape, dim enough to stay a far-layer
	-- silhouette (Voxel has no bloom to hide a bright cyan box).
	local GHOST = Color3.fromHex("#8FB4F0")
	local ghostBody = part(
		ghost,
		"GhostBody",
		Vector3.new(52, 4.2, 3.4),
		at(0, 2.7, 0),
		GHOST,
		Enum.Material.Neon,
		{ Transparency = 0.9 }
	)
	for windowIndex = 1, 6 do
		local wx = -22 + (windowIndex - 1) * 8.8
		part(
			ghost,
			"GhostWindow",
			Vector3.new(3.2, 1.1, 0.1),
			at(wx, 3.4, 1.74),
			GHOST,
			Enum.Material.Neon,
			{ Transparency = 0.72 }
		)
	end
	ghost.PrimaryPart = ghostBody
	ghost:PivotTo(at(-400, 0, 4.2))
	local ghostLight = Instance.new("PointLight")
	ghostLight.Name = "GhostGlow"
	ghostLight.Color = Color3.fromHex("#8FB4F0")
	ghostLight.Brightness = 0
	-- Round 9: range 46 so the low base is a soft mid ground fill (see MenuScene).
	ghostLight.Range = 46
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
	-- Round 8: the eight floating page shards were noise in every frame and are
	-- cut. The list stays empty; the drift code below reads it unchanged.
	local shardSpecs: { { number } } = {}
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
	-- Round 8: the two big near pages crossed the lens as white slabs and are cut.
	local nearSpecsPages: { any } = {}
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
		skyArcParts = skyArcParts,
		skyArcBeams = skyArcBeams,
		ghost = ghost,
		ghostBody = ghostBody,
		ghostLight = ghostLight,
		ghostHighlight = ghostHighlight,
		shards = shards,
		nearPages = nearPages,
	}
end

return MenuBackdrop
