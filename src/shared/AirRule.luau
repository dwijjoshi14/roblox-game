--!strict
--[[
	AirRule.luau
	The one air rule for every MERIDIAN space, and the night sky recipe.

	Every scenario reads its light, fog and colour from here so the hub, the menu,
	the cutscene, the tunnel and the trial carriage read as one world:

	  * Cold blue is the base. Every ambient, fog and tint value sits in the blue
	    family, and deeper spaces carry denser, heavier air.
	  * One gold light source per space carries the story (Palette.StarGold).
	  * Fog is real and grows with distance: FogStart and FogEnd are paired, and
	    Atmosphere Density, Haze and StartDistance give the same depth in engine
	    air, so far shapes fade before near shapes do.
	  * Post effects stay light: low contrast and saturation colour correction,
	    a tight bloom and a soft depth of field that is desktop only.
	  * SunRays is off everywhere: the Meridian night has no sun disc, so there
	    are no rays to draw, and the effect does not render on low end phones.

	Low end phones (touch only devices) turn depth of field, clouds, SunRays and
	the sky dust lanes off and scale Atmosphere density, haze, bloom and emitter
	rates down through AirRule.Phone. Nothing here touches Roblox: the module is
	plain data plus pure functions, so Lune tests every value.

	Colours are { R, G, B } (0..255), distances in studs, times in seconds.
--]]

export type RGB = { number }

export type Space = {
	ambient: RGB,
	outdoorAmbient: RGB,
	brightness: number,
	clockTime: number,
	diffuse: number,
	specular: number,
	exposure: number,
	fogStart: number,
	fogEnd: number,
	fogColor: RGB,
	density: number,
	offset: number,
	airColor: RGB,
	decay: RGB,
	haze: number,
	glare: number,
	startDistance: number,
	contrast: number,
	saturation: number,
	tint: RGB,
	bloomIntensity: number,
	bloomSize: number,
	bloomThreshold: number,
	gold: string,
	-- Colour correction lift. Only the Menu sets it; 0 everywhere else.
	gradeBrightness: number?,
}

export type Phone = {
	densityScale: number,
	hazeScale: number,
	bloomScale: number,
	exposureShift: number,
	dof: boolean,
	sunRays: boolean,
	clouds: boolean,
	motesScale: number,
	skyLayers: number,
	dustLanes: number,
}

export type ResolvedSpace = {
	name: string,
	lowTier: boolean,
	ambient: RGB,
	outdoorAmbient: RGB,
	brightness: number,
	clockTime: number,
	diffuse: number,
	specular: number,
	exposure: number,
	fogStart: number,
	fogEnd: number,
	fogColor: RGB,
	density: number,
	offset: number,
	airColor: RGB,
	decay: RGB,
	haze: number,
	glare: number,
	startDistance: number,
	contrast: number,
	saturation: number,
	tint: RGB,
	bloomIntensity: number,
	bloomSize: number,
	bloomThreshold: number,
	gold: string,
	gradeBrightness: number,
	dof: boolean,
	sunRays: boolean,
	clouds: boolean,
	motesScale: number,
	skyLayers: number,
	dustLanes: number,
}

local AirRule = {}

-- One gold accent, never more: Palette.StarGold.
AirRule.Gold = { 255, 200, 87 }
AirRule.GoldHex = "#FFC857"
AirRule.ColdHex = "#0A1220"

-- Per space. Listed from the most open air to the tightest: density rises and
-- the fog close gets nearer as the space closes in.
AirRule.Spaces = {
	City = {
		ambient = { 18, 26, 44 },
		outdoorAmbient = { 30, 46, 76 },
		brightness = 2.2,
		clockTime = 0,
		diffuse = 0.6,
		specular = 0.9,
		exposure = 0.8,
		fogStart = 220,
		fogEnd = 1600,
		fogColor = { 12, 22, 44 },
		density = 0.12,
		offset = 0.22,
		airColor = { 30, 46, 78 },
		decay = { 26, 42, 74 },
		haze = 0.5,
		glare = 0.09,
		startDistance = 80,
		contrast = 0.1,
		saturation = -0.1,
		tint = { 214, 228, 255 },
		bloomIntensity = 0.35,
		bloomSize = 16,
		bloomThreshold = 0.86,
		gold = "the quay lamp and the train's gold windows",
	},
	Harbour = {
		ambient = { 18, 26, 44 },
		outdoorAmbient = { 30, 46, 76 },
		brightness = 2.2,
		clockTime = 0,
		diffuse = 0.6,
		specular = 0.9,
		exposure = 0,
		fogStart = 90,
		fogEnd = 760,
		fogColor = { 12, 22, 44 },
		density = 0.3,
		offset = 0.4,
		airColor = { 30, 46, 78 },
		decay = { 26, 42, 74 },
		haze = 1.6,
		glare = 0.09,
		startDistance = 120,
		contrast = 0.1,
		saturation = -0.1,
		tint = { 214, 228, 255 },
		bloomIntensity = 0.35,
		bloomSize = 16,
		bloomThreshold = 0.86,
		gold = "the harbour lamp and the Watcher gold",
	},
	Interior = {
		ambient = { 18, 26, 44 },
		outdoorAmbient = { 30, 46, 76 },
		brightness = 2.2,
		clockTime = 0,
		diffuse = 0.6,
		specular = 0.9,
		exposure = 0,
		fogStart = 80,
		fogEnd = 520,
		fogColor = { 12, 22, 44 },
		density = 0.36,
		offset = 0.3,
		airColor = { 30, 46, 78 },
		decay = { 26, 42, 74 },
		haze = 2.15,
		glare = 0.09,
		startDistance = 100,
		contrast = 0.1,
		saturation = -0.1,
		tint = { 214, 228, 255 },
		bloomIntensity = 0.35,
		bloomSize = 16,
		bloomThreshold = 0.86,
		gold = "the gold window and the carriage lamp",
	},
	-- Round 8 hero pass (Voxel): a darker base so the one gold hero point
	-- (the ticket window and sign) carries every frame, a longer fog so the
	-- far sky stays a layer, and a smaller bloom that does not glow the whole
	-- left side.
	Menu = {
		-- Round 9: the dark middle fix. Under Voxel at ClockTime 0 the dark night
		-- Atmosphere colour was veiling the mid station. The air colour and decay
		-- are now a cool blue lift (the low fog lift), haze is 1.6, fog starts
		-- further out, and ambient and exposure are raised with it.
		ambient = { 56, 74, 116 },
		outdoorAmbient = { 64, 88, 134 },
		brightness = 2.8,
		clockTime = 0,
		diffuse = 0.9,
		specular = 1,
		exposure = 0.34,
		-- Round 10: grade lift raised from 0.09 to 0.12 after the sky cards went.
		gradeBrightness = 0.12,
		fogStart = 80,
		fogEnd = 500,
		fogColor = { 20, 34, 64 },
		density = 0.38,
		offset = 0.34,
		airColor = { 64, 96, 170 },
		decay = { 52, 84, 150 },
		haze = 1.2,
		glare = 0.2,
		startDistance = 95,
		contrast = 0.08,
		saturation = -0.04,
		tint = { 235, 240, 255 },
		bloomIntensity = 0.38,
		bloomSize = 16,
		bloomThreshold = 0.92,
		gold = "the gold ticket window and MERIDIAN sign; every other lamp is dim and cold",
	},
	Trial = {
		ambient = { 16, 24, 44 },
		outdoorAmbient = { 26, 40, 70 },
		brightness = 2.1,
		clockTime = 0,
		diffuse = 0.6,
		specular = 1,
		exposure = 0,
		-- Round 10: the trial carriage takes the same ColorCorrection lift as the menu.
		gradeBrightness = 0.07,
		fogStart = 20,
		fogEnd = 130,
		fogColor = { 10, 20, 42 },
		density = 0.46,
		offset = 0.34,
		airColor = { 26, 42, 80 },
		decay = { 20, 34, 66 },
		haze = 2.45,
		glare = 0.07,
		startDistance = 30,
		contrast = 0.12,
		saturation = -0.08,
		tint = { 214, 228, 255 },
		bloomIntensity = 0.4,
		bloomSize = 18,
		bloomThreshold = 0.88,
		gold = "two warm carriage lamps, the gold cabinet rule and the flare",
	},
	Tunnel = {
		ambient = { 14, 22, 40 },
		outdoorAmbient = { 24, 38, 66 },
		brightness = 2,
		clockTime = 0,
		diffuse = 0.55,
		specular = 0.9,
		exposure = 0,
		-- Round 10: the tunnel and the cutscene tunnel shot take a small lift.
		gradeBrightness = 0.06,
		fogStart = 28,
		fogEnd = 110,
		fogColor = { 10, 20, 46 },
		density = 0.55,
		offset = 0.36,
		airColor = { 22, 38, 72 },
		decay = { 18, 30, 60 },
		haze = 2.6,
		glare = 0.06,
		startDistance = 60,
		contrast = 0.12,
		saturation = -0.12,
		tint = { 206, 224, 255 },
		bloomIntensity = 0.4,
		bloomSize = 18,
		bloomThreshold = 0.88,
		gold = "the gold window at the tunnel mouth",
	},
} :: { [string]: Space }

-- The order of the spaces from open to tight. Density must climb and fog reach
-- must fall along this list, so no space reads flatter than a wider one.
AirRule.DepthOrder = { "City", "Harbour", "Interior", "Menu", "Trial", "Tunnel" }

-- Low end phone overrides (touch only devices). The grade holds; the costly
-- layers step down.
AirRule.Phone = {
	densityScale = 0.82,
	hazeScale = 0.88,
	bloomScale = 0.7,
	exposureShift = 0,
	dof = false,
	sunRays = false,
	clouds = false,
	motesScale = 0.5,
	skyLayers = 3,
	dustLanes = 0,
} :: Phone

-- The night sky recipe. The dome is built in code from parts that carry the
-- two uploaded sky textures (sky_nebula_gradient and sky_star_field), so it
-- keeps its depth without new uploads.
AirRule.Sky = {
	-- Pivot of the slow drift. The whole sky model turns around this point.
	center = { 200, 130, -300 },
	-- Radians per second around Y, a small tilt wobble and a soft bob in studs.
	-- Round 30: yaw 0.0005 (1.6 degrees over the 56 s loop), so the sky drift no
	-- longer carries the constellation across the frame; the camera pan is the
	-- only large move and the stars stay inside the frame with a margin.
	-- Round 31: yaw 0.00015 (0.5 degrees over the loop) and tilt 0.010, so the
	-- sky drift adds under 0.03 of frame motion to the small left sky pocket
	-- now that the camera no longer pans.
	-- Round 34: yaw 0.00002 (0.06 degrees over the loop) and tilt 0.001. The
	-- arc sits 440 studs from the sky pivot, so the old yaw and tilt drift still
	-- moved it 15 px sideways at 1280x901 across the loop. The soft bob and the
	-- camera y crane drift stay.
	drift = { yaw = 0.00002, tilt = 0.001, tiltSpeed = 0.05, bob = 0.8, bobSpeed = 0.11 },
	-- Deep base dome: one big shell in cold indigo, carrying the nebula image.
	dome = {
		name = "SkyDome",
		pos = { 200, 136, -300 },
		size = 640,
		color = "#070D1E",
		tint = { 26, 38, 78 },
		alpha = 0.1,
		tile = 620,
		texture = "Nebula",
	},
	-- Star shell: a second dome with the uploaded star field, so the stars sit
	-- both in engine Sky and on the drifting dome.
	starDome = {
		name = "StarDome",
		size = 612,
		color = "#0A1224",
		tint = { 190, 214, 255 },
		alpha = 0.84,
		tile = 200,
		texture = "StarField",
	},
	-- Layered nebula clouds: three colour shells, each one nebula image tile
	-- tinted to its own hue so the sky has depth instead of one flat wash.
	shells = {
		{
			name = "NebulaCore",
			pos = { 232, 158, -396 },
			size = 420,
			color = "#2E2A72",
			tint = { 118, 96, 204 },
			alpha = 0.3,
			tile = 230,
		},
		{
			name = "NebulaBlue",
			pos = { -58, 66, -352 },
			size = 300,
			color = "#1F3A8A",
			tint = { 70, 112, 204 },
			alpha = 0.42,
			tile = 170,
		},
		{
			name = "NebulaRose",
			pos = { 304, 62, -328 },
			size = 230,
			color = "#3A225E",
			tint = { 132, 90, 176 },
			alpha = 0.46,
			tile = 140,
		},
	},
	-- Layered dust lanes: dark ellipsoids cut across the bright core.
	dustLanes = {
		{ pos = { 200, 122, -336 }, size = { 560, 74, 92 }, yaw = -22, roll = 16, alpha = 0.52 },
		{ pos = { 214, 96, -326 }, size = { 500, 54, 72 }, yaw = -13, roll = 25, alpha = 0.58 },
	},
	-- The constellation: seven star nodes in a hook and wing shape in front of
	-- the nebula, joined by faint cold lines. Node 6 is the gold star and the
	-- line from node 6 to node 7 is the one gold accent line.
	-- Round 31: the same shallow arc, narrowed and moved into the open sky
	-- pocket left of the phone title, clear of the tower tops, the truss and
	-- the boards all loop.
	-- Round 32: same arc, tighter (span S1 to gold 34 to 37 studs) and deeper
	-- (ends 6 studs lower, crown unchanged), with larger star balls and the
	-- whole arc moved 9.5 studs left so the halo clears the 16:9 wordmark.
	-- Phone probe, 5 loop samples: stars nx -1.45 to -1.01, ny -0.90 to -0.62;
	-- halo gap 45 px to the phone wordmark, 40 px at 1920x1080; star ball 6 px
	-- inside the phone frame edge.
	-- Round 33: the phone gets a dedicated sky zone, so the arc widens to
	-- 2.19x (about 101 studs across) and stands 1.05x tall, moved 12 studs
	-- right so it sits inside the clear sky band on the phone and clears the
	-- crane leg, the 1280x901 frame edge and the wider desktop wordmark.
	-- Round 34: the arc narrows 10 percent about x = -198 and moves 2.75 studs
	-- right so the 1280x901 left clearance holds at 20 px or more through the
	-- loop and the larger desktop wordmark keeps a clear gap to the gold halo.
	-- The phone uses its own GUI arc (MenuSky).
	nodes = {
		{ x = -236.84, y = 34.0, z = -268, size = 11 },
		{ x = -222.06, y = 45.5, z = -270, size = 11 },
		{ x = -207.27, y = 53.9, z = -272, size = 12 },
		{ x = -192.50, y = 57.1, z = -274, size = 11 },
		{ x = -177.26, y = 52.9, z = -276, size = 13 },
		{ x = -163.97, y = 45.5, z = -278, size = 18, gold = true },
		{ x = -154.11, y = 32.9, z = -280, size = 10 },
	},
	-- Round 7: the two cross links are gone, so the sky reads as one clean chain
	-- plus the single gold accent instead of random lines over the logo.
	links = {
		{ a = 1, b = 2 },
		{ a = 2, b = 3 },
		{ a = 3, b = 4 },
		{ a = 4, b = 5 },
		{ a = 5, b = 6 },
		{ a = 6, b = 7, gold = true },
	},
	accentStar = 6,
	accentLink = 6,
	coldStar = { 191, 216, 255 },
	goldStar = { 255, 200, 87 },
	-- Round 33: under the Menu grade the palette gold renders olive at
	-- 1920x1080. The accent ball, its inner glow and its halo take these warm
	-- render tones instead: gold ball, warm gold inner glow, deeper gold halo,
	-- so the accent fades warm from the core out.
	goldBall = { 255, 150, 55 },
	goldGlow = { 255, 150, 60 },
	goldHalo = { 255, 125, 42 },
	-- Round 34: the desktop beams at 0.9 / 0.58 transparency barely read, so
	-- the arc looked like separate discs. 0.55 / 0.22 draws the chain clearly.
	linkAlpha = 0.55,
	goldAlpha = 0.22,
}

-- Resolve one space for this device. Low end phones get the same grade with
-- the costly layers scaled down.
function AirRule.resolve(spaceName: string, lowTier: boolean?): ResolvedSpace
	local base: Space = AirRule.Spaces[spaceName] or AirRule.Spaces.Menu
	local phone = if lowTier == true then AirRule.Phone else nil
	local function scaled(value: number, scale: number): number
		return if phone then value * scale else value
	end
	return {
		name = spaceName,
		lowTier = lowTier == true,
		ambient = base.ambient,
		outdoorAmbient = base.outdoorAmbient,
		brightness = base.brightness,
		clockTime = base.clockTime,
		diffuse = base.diffuse,
		specular = base.specular,
		exposure = base.exposure + (if phone then phone.exposureShift else 0),
		fogStart = base.fogStart,
		fogEnd = base.fogEnd,
		fogColor = base.fogColor,
		density = scaled(base.density, if phone then phone.densityScale else 1),
		offset = base.offset,
		airColor = base.airColor,
		decay = base.decay,
		haze = scaled(base.haze, if phone then phone.hazeScale else 1),
		glare = base.glare,
		startDistance = base.startDistance,
		contrast = base.contrast,
		saturation = base.saturation,
		tint = base.tint,
		bloomIntensity = scaled(base.bloomIntensity, if phone then phone.bloomScale else 1),
		bloomSize = base.bloomSize,
		bloomThreshold = base.bloomThreshold,
		gold = base.gold,
		gradeBrightness = base.gradeBrightness or 0,
		dof = if phone then phone.dof else true,
		sunRays = if phone then phone.sunRays else false,
		clouds = if phone then phone.clouds else true,
		motesScale = if phone then phone.motesScale else 1,
		skyLayers = if phone then phone.skyLayers else 1 + #AirRule.Sky.shells,
		dustLanes = if phone then phone.dustLanes else #AirRule.Sky.dustLanes,
	}
end

-- True when the colour is in the cold blue family: blue leads, red stays low.
function AirRule.isColdBlue(c: RGB): boolean
	return c[3] > c[2] and c[2] >= c[1] and c[1] <= 64 and c[3] >= 40
end

-- Self check used by tests/air.spec.luau. Returns a list of problems.
function AirRule.validate(): { string }
	local problems: { string } = {}
	for name, space in AirRule.Spaces do
		if not AirRule.isColdBlue(space.ambient) then
			table.insert(problems, `{name}: ambient is not cold blue`)
		end
		if not AirRule.isColdBlue(space.outdoorAmbient) then
			table.insert(problems, `{name}: outdoor ambient is not cold blue`)
		end
		if not AirRule.isColdBlue(space.fogColor) then
			table.insert(problems, `{name}: fog colour is not cold blue`)
		end
		if not AirRule.isColdBlue(space.airColor) then
			table.insert(problems, `{name}: atmosphere colour is not cold blue`)
		end
		if space.fogEnd <= space.fogStart then
			table.insert(problems, `{name}: fog does not grow with distance`)
		end
		if space.fogEnd > 1600 or space.fogStart < 8 then
			table.insert(problems, `{name}: fog range is outside the safe window`)
		end
		if space.density < 0.05 or space.density > 0.7 then
			table.insert(problems, `{name}: atmosphere density is outside the safe window`)
		end
		if space.haze < 0.2 or space.haze > 3.5 then
			table.insert(problems, `{name}: haze is outside the safe window`)
		end
		if space.startDistance < 20 or space.startDistance > 200 then
			table.insert(problems, `{name}: atmosphere start distance is outside the safe window`)
		end
		if space.glare < 0 or space.glare > 0.3 then
			table.insert(problems, `{name}: glare is too strong for a night scene`)
		end
		if space.bloomThreshold < 0.8 then
			table.insert(problems, `{name}: bloom threshold is too low and would wash the picture`)
		end
		if space.bloomIntensity < 0.2 or space.bloomIntensity > 0.8 then
			table.insert(problems, `{name}: bloom intensity is outside the safe window`)
		end
		if space.saturation < -0.25 or space.saturation > 0.1 then
			table.insert(problems, `{name}: saturation is outside the safe window`)
		end
		if string.find(space.gold, "gold", 1, true) == nil then
			table.insert(problems, `{name}: does not name its one gold light source`)
		end
	end
	-- Density climbs and fog reach falls from the open city to the tunnel.
	local lastDensity = 0
	local lastFog = math.huge
	for _, name in AirRule.DepthOrder do
		local space = AirRule.Spaces[name]
		if space == nil then
			table.insert(problems, `{name}: missing from AirRule.Spaces`)
		else
			if space.density <= lastDensity then
				table.insert(problems, `{name}: density does not climb with depth`)
			end
			if space.fogEnd >= lastFog then
				table.insert(problems, `{name}: fog reach does not fall with depth`)
			end
			lastDensity = space.density
			lastFog = space.fogEnd
		end
	end
	-- Phone caps are lighter than desktop.
	local phone = AirRule.Phone
	if phone.densityScale > 1 or phone.hazeScale > 1 or phone.bloomScale >= 1 then
		table.insert(problems, "phone scales must not raise the desktop air")
	end
	if phone.dof or phone.sunRays or phone.clouds then
		table.insert(problems, "phone fallback must turn off depth of field, SunRays and clouds")
	end
	if phone.motesScale > 0.5 then
		table.insert(problems, "phone fallback must at least halve motes")
	end
	if phone.dustLanes > 0 then
		table.insert(problems, "phone fallback must drop the sky dust lanes")
	end
	local sky: any = AirRule.Sky
	local nodes: { any } = sky.nodes
	local links: { any } = sky.links
	if #sky.shells < 3 then
		table.insert(problems, "the sky needs at least three nebula shells")
	end
	if #sky.dustLanes < 2 then
		table.insert(problems, "the sky needs at least two dust lanes")
	end
	if #nodes < 6 then
		table.insert(problems, "the constellation needs at least six stars")
	end
	if #links < 6 then
		table.insert(problems, "the constellation needs at least six lines")
	end
	if sky.drift.yaw <= 0 or sky.drift.yaw > 0.05 then
		table.insert(problems, "sky drift must be slow and non zero")
	end
	local goldStars, goldLinks = 0, 0
	for _, node in nodes do
		if node.gold == true then
			goldStars += 1
		end
	end
	for _, link in links do
		if link.gold == true then
			goldLinks += 1
		end
		if link.a < 1 or link.b < 1 or link.a > #nodes or link.b > #nodes or link.a == link.b then
			table.insert(problems, "constellation link points at a missing star")
		end
	end
	if goldStars ~= 1 then
		table.insert(problems, `the sky needs exactly one gold accent star, found {goldStars}`)
	end
	if goldLinks ~= 1 then
		table.insert(problems, `the sky needs exactly one gold accent line, found {goldLinks}`)
	end
	if nodes[sky.accentStar] == nil or nodes[sky.accentStar].gold ~= true then
		table.insert(problems, "accentStar does not point at the gold star")
	end
	local accent = links[sky.accentLink]
	if accent == nil or accent.gold ~= true then
		table.insert(problems, "accentLink does not point at the gold line")
	end
	if sky.dome.texture ~= "Nebula" or sky.starDome.texture ~= "StarField" then
		table.insert(problems, "sky domes must use the uploaded Nebula and StarField textures")
	end
	return problems
end

return AirRule
