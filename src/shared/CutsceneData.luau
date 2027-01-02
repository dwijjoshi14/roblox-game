--!strict
--[[
	CutsceneData.luau
	The single source of truth for the opening cutscene of MERIDIAN.
	Shot timings, camera paths, on-screen text, sound cue names and tuning numbers.
	The client director, the scene builder, the UI, the audio rig and the Lune spec
	all read from here. Change a number here and everything follows.

	Coordinates are in set-local studs, on top of CutsceneData.Site:
	  x runs along the train and viaduct (the train faces +X),
	  z is across the track (+Z is the harbour water and the night sky),
	  y is up. The carriage floor is at y = 40.

	Everything in this file is plain tables and maths, so Lune can test it
	without Roblox. World objects (Vector3, CFrame) are built in the client.
--]]

export type Vec = { number }
export type Cue = { offset: number, id: string }
export type Layers = { fg: string, mg: string, bg: string }
export type Shot = {
	id: string,
	length: number,
	start: number,
	ease: string,
	-- Held beat before the cut: seconds at the end when the camera is still.
	hold: number,
	-- 2 to 4 bezier control points: {x, y, z}
	pos: { Vec },
	-- 2 to 4 bezier control points: {x, y, z}
	look: { Vec },
	-- 2 or 3 field of view keys, in degrees
	fov: { number },
	-- camera shake amplitude in studs, first pass
	shake: number,
	-- Depth layers: foreground, middle, background.
	layers: Layers,
	-- Manhwa panel framing: "slide" | "inset" | "strip" | "page".
	panel: string?,
	-- Camera framed on the player's own avatar (shoulder or silhouette).
	avatar: boolean?,
	-- The hard gold tonal beat starts in this shot.
	gold: boolean?,
	cues: { Cue },
}

-- One air rule for the whole game (shared/AirRule.luau). Works in Roblox and Lune.
local AirRule = if script ~= nil then require(script.Parent:WaitForChild("AirRule")) else require("./AirRule")
local AIR = AirRule.Spaces
local function airRGB(c: { number }): { number }
	return { c[1], c[2], c[3] }
end

local CutsceneData = {}

local PANEL_KINDS: { [string]: boolean } = { slide = true, inset = true, strip = true, page = true }

-- The set is built far from the origin so it never touches game space.
CutsceneData.Site = { x = 2000, y = 0, z = 0 }

-- Key places in set-local studs. The scene builder and the camera both use these.
CutsceneData.Place = {
	Carriage = {
		floorY = 40,
		ceilY = 51,
		halfWidth = 5.5,
		frontX = 40,
		backX = -14,
		-- wall windows (4 per side) on both z walls
		windowX = { 31, 19, 7, -5 },
		windowY = 45.3,
		windowHeight = 4.2,
		windowWidth = 8,
	},
	-- Round 132: Hero window night view. At most this many BaseParts; no lights.
	WindowNightPartCap = 60,
	HeroSeat = { x = 5.5, y = 41.5, z = 3.6 },
	HeroHead = { x = 5.5, y = 45.6, z = 3.6 },
	Phone = { x = 7.05, y = 44.35, z = 3.45 },
	Rack = { x = 4.2, y = 50.2, z = 4.65 },
	Toll = { x = 4.2, y = 50.2, z = 4.65 },
	GoldSeam = { x = 5.4, y = 45.9, z = 1.9 },
	Platform = { x = 78, y = 40, z = -10.2 },
	ViaductTopY = 40,
	TunnelMouthX = 148,
}

-- ---------------------------------------------------------------- easing and paths

local EASES: { [string]: (number) -> number } = {
	Linear = function(t: number): number
		return t
	end,
	InOutSine = function(t: number): number
		return -(math.cos(math.pi * t) - 1) / 2
	end,
	InOutCubic = function(t: number): number
		if t < 0.5 then
			return 4 * t * t * t
		end
		return 1 - math.pow(-2 * t + 2, 3) / 2
	end,
	OutCubic = function(t: number): number
		return 1 - math.pow(1 - t, 3)
	end,
	OutQuint = function(t: number): number
		return 1 - math.pow(1 - t, 5)
	end,
	InCubic = function(t: number): number
		return t * t * t
	end,
	InOutQuart = function(t: number): number
		if t < 0.5 then
			return 8 * t * t * t * t
		end
		return 1 - math.pow(-2 * t + 2, 4) / 2
	end,
	OutQuart = function(t: number): number
		return 1 - math.pow(1 - t, 4)
	end,
}

function CutsceneData.ease(name: string, t: number): number
	local fn = EASES[name] or EASES.InOutSine
	return fn(math.clamp(t, 0, 1))
end

-- Blend two vecs or vec arrays of the same length. Used for position, look and fov.
local function mix(a: Vec | { number }, b: Vec | { number }, alpha: number): { number }
	local out: { number } = {}
	for index = 1, #a do
		local first = (a :: { number })[index]
		local second = (b :: { number })[index]
		out[index] = first + (second - first) * alpha
	end
	return out
end

CutsceneData.mix = mix

-- One point on a bezier curve with 2, 3 or 4 control points.
function CutsceneData.bezier(points: { Vec }, t: number): Vec
	local clamped = math.clamp(t, 0, 1)
	if #points == 2 then
		return mix(points[1], points[2], clamped)
	end
	local layer: { Vec } = {}
	for index = 1, #points do
		layer[index] = points[index]
	end
	local count = #layer
	while count > 1 do
		for index = 1, count - 1 do
			layer[index] = mix(layer[index], layer[index + 1], clamped)
		end
		count -= 1
	end
	return layer[1]
end

-- Field of view at progress t: 2 keys = lerp, 3 keys = quad bezier.
function CutsceneData.sampleFov(fov: { number }, t: number): number
	local clamped = math.clamp(t, 0, 1)
	if #fov == 2 then
		return fov[1] + (fov[2] - fov[1]) * clamped
	end
	if #fov == 3 then
		local first = fov[1] + (fov[2] - fov[1]) * clamped
		local second = fov[2] + (fov[3] - fov[2]) * clamped
		return first + (second - first) * clamped
	end
	return fov[1]
end

-- Camera move progress at local time t. The move fills the shot up to the held
-- beat, then pins at 1 for the last `hold` seconds so every cut lands on a
-- settled frame.
function CutsceneData.moveProgress(shot: Shot, t: number): number
	local move = math.max(0.001, shot.length - shot.hold)
	local p = math.clamp(t / move, 0, 1)
	return CutsceneData.ease(shot.ease, p)
end

function CutsceneData.moveSeconds(shot: Shot): number
	return math.max(0.001, shot.length - shot.hold)
end

-- ---------------------------------------------------------------- on-screen copy

local TextData = if script ~= nil then require(script.Parent:WaitForChild("TextData")) else require("./TextData")

-- Every line lives in TextData.Cutscene. This keeps the existing Texts shape.
CutsceneData.Texts = TextData.Cutscene

-- Sound cue names. Each one is a key in shared/AudioData.luau, which holds the
-- asset ids. No asset id is written here.
CutsceneData.Sounds = {
	MusicOpen = "CUT_Music_Open",
	MusicWindow = "CUT_Music_Window",
	RainLoop = "CUT_Amb_Rain_Loop",
	TrainLoop = "CUT_Amb_Train_Loop",
	TunnelRush = "CUT_SFX_Tunnel_Rush",
	TrainArrive = "CUT_SFX_Train_Arrive",
	Brake = "CUT_SFX_Brake_Hiss",
	Dive = "CUT_SFX_Dive",
	Glass = "CUT_SFX_Glass_Slide",
	LightsOut = "CUT_SFX_Lights_Out",
	PAChime = "CUT_SFX_PA_Chime",
	PAVoice = "CUT_VO_PA_Line",
	WindowOpen = "CUT_SFX_Gold_Window_Open",
	WindowClose = "CUT_SFX_Gold_Window_Close",
	WindowHum = "CUT_SFX_Gold_Window_Hum",
	TollAppear = "CUT_SFX_Toll_Appear",
	TollLine1 = "CUT_VO_Toll_Line1",
	TollLine2 = "CUT_VO_Toll_Line2",
	WindowType = "CUT_SFX_Window_Type",
	Wink = "CUT_SFX_Gold_Wink",
}

-- ---------------------------------------------------------------- the shot list

-- Every shot has one idea. start is filled in by finalize().
-- 15 shots, 93.4 seconds. Panel field = manhwa framing, avatar = player avatar
-- shot, gold = the hard gold beat, hold = settled beat before the cut.
local shots: { Shot } = {
	{
		-- Black, letterbox bars, and the wordmark sets in the menu's type: one gold
		-- letter per label, wide tracking, a thin gold rule with a passing glint,
		-- the tagline under it. A faint constellation sits behind the wordmark.
		id = "Title",
		length = 4.2,
		start = 0,
		ease = "InOutSine",
		hold = 0.8,
		pos = { { 13.4, 46.25, -1.9 }, { 12.8, 46.15, -1.2 } },
		look = { { 3.2, 45.5, 3.6 }, { 2.6, 45.6, 3.8 } },
		fov = { 34, 36 },
		shake = 0,
		layers = {
			fg = "letterbox bars and the passing rule glint",
			mg = "MERIDIAN wordmark, gold rule and tagline",
			bg = "faint constellation behind the wordmark",
		},
		cues = {
			{ offset = 0.25, id = "LetterboxIn" },
			{ offset = 0.45, id = "TitleShow" },
			{ offset = 3.15, id = "TitleHide" },
		},
	},
	{
		-- High over Brinewick harbour, rain on the lens, drifting west along the
		-- water toward the west city. A bordered chapter panel slides in from the
		-- left with the series stamp and the chapter caption, holds, then leaves.
		id = "City",
		length = 7.6,
		start = 0,
		ease = "InOutQuart",
		hold = 1.3,
		pos = { { -92, 61, 72 }, { -97, 61, 68 }, { -103, 61, 64 }, { -110, 60, 60 } },
		look = { { -118, 60, -95 }, { -124, 59, -95 }, { -130, 58, -95 }, { -135, 58, -95 } },
		fov = { 52, 50 },
		shake = 0.014,
		layers = {
			fg = "rain streaks and drifting pages",
			mg = "harbour viaduct and the 21:07 train",
			bg = "nebula band, constellation and far skyline",
		},
		panel = "slide",
		cues = {
			{ offset = 0.0, id = "RainStart" },
			{ offset = 0.1, id = "CityDrift" },
			{ offset = 0.9, id = "ChapterIn" },
			{ offset = 5.2, id = "ChapterOut" },
		},
	},
	{
		-- Platform level. The 21:07 train pulls in with its headlight through the
		-- rain, slows, and settles. Steam and rain cross the near foreground.
		id = "Arrival",
		length = 7.4,
		start = 0,
		ease = "InOutCubic",
		hold = 0.9,
		pos = { { 98, 45.0, -11.8 }, { 96.5, 44.9, -11.5 }, { 95, 44.8, -11.4 } },
		look = { { -240, 44.6, -1 }, { -140, 44.7, -1 }, { 40, 45.0, -1 } },
		fov = { 44, 40 },
		shake = 0.01,
		layers = {
			fg = "platform steam and rain",
			mg = "the 21:07 train pulling in",
			bg = "canopy, station sign and tunnel mouth",
		},
		cues = {
			{ offset = 0.0, id = "TrainArrive" },
			{ offset = 6.4, id = "BrakeHiss" },
		},
	},
	{
		-- The dive: over the roof and down to the carriage window.
		id = "Dive",
		length = 3.2,
		start = 0,
		ease = "InOutCubic",
		hold = 0.45,
		pos = { { 76, 44.6, -8.6 }, { 50, 63, -9.5 }, { 18, 60, 6 }, { 7.2, 45.55, 9.2 } },
		look = { { 40, 45, -1 }, { 10, 52, 8 }, { 10, 45.2, 4 } },
		fov = { 50, 64 },
		shake = 0.045,
		layers = {
			fg = "roof edge and rain streaks",
			mg = "the lit carriage window",
			bg = "station lights and night sky",
		},
		cues = {
			{ offset = 0.0, id = "DiveStart" },
			{ offset = 2.4, id = "DiveGlassNear" },
		},
	},
	{
		-- Through the glass, into the carriage, landing on the player's own avatar.
		id = "WindowIn",
		length = 3.6,
		start = 0,
		ease = "OutCubic",
		hold = 0.55,
		pos = { { 7.2, 45.55, 9.2 }, { 7.05, 45.5, 6.6 }, { 8.1, 45.45, 3.9 }, { 9.9, 45.35, 0.7 } },
		look = { { 5.5, 45.05, 3.6 }, { 6.5, 45.1, 3.7 } },
		fov = { 62, 38 },
		shake = 0.015,
		layers = {
			fg = "window frame and glass sheen",
			mg = "the player's own avatar in the seat",
			bg = "carriage interior, luggage racks and light rows",
		},
		avatar = true,
		cues = {
			{ offset = 1.0, id = "GlassCross" },
			{ offset = 3.0, id = "InteriorArrive" },
		},
	},
	{
		-- Avatar shot: the camera arcs from the front of the avatar around to over
		-- the shoulder. The shoulder and head sit in the near foreground and the
		-- phone screen (NOCTURNE, Chapter 1,173) is readable beyond. An inset
		-- manhwa panel overlaps the main frame with the chapter card.
		id = "Hero",
		length = 8.0,
		start = 0,
		ease = "InOutCubic",
		hold = 1.3,
		pos = { { 9.9, 45.35, 0.7 }, { 9.6, 45.9, -0.4 }, { 4.6, 47.1, -1.9 }, { 1.6, 46.6, -2.4 } },
		look = { { 6.5, 45.1, 3.7 }, { 6.9, 45.3, 3.9 } },
		fov = { 38, 40 },
		shake = 0.004,
		layers = {
			fg = "the avatar's shoulder and head silhouette",
			mg = "the phone and its chapter screen",
			bg = "carriage window and the passing night",
		},
		panel = "inset",
		avatar = true,
		cues = {
			{ offset = 0.3, id = "PhoneFocus" },
			{ offset = 2.4, id = "InsetIn" },
			{ offset = 4.4, id = "PhoneGlow" },
			{ offset = 6.4, id = "InsetOut" },
		},
	},
	{
		-- The tunnel. Interior wide. Lights die row by row, warm to cold, then a
		-- beat of black held before the cut.
		id = "Tunnel",
		length = 7.6,
		start = 0,
		ease = "InOutSine",
		hold = 1.5,
		pos = { { 17.5, 46.6, 0.2 }, { 15.0, 46.4, 0.9 }, { 11.2, 46.3, 2.3 } },
		look = { { 3.5, 45.4, 3.9 }, { 4.6, 45.35, 3.7 }, { 5.0, 45.5, 3.7 } },
		fov = { 56, 52 },
		shake = 0.022,
		layers = {
			fg = "hanging straps and grab rail",
			mg = "the darkening carriage and the seated avatar",
			bg = "tunnel walls and rushing light streaks",
		},
		cues = {
			{ offset = 0.0, id = "TunnelStart" },
			{ offset = 1.1, id = "LightRowOut1" },
			{ offset = 1.8, id = "LightRowOut2" },
			{ offset = 2.5, id = "LightRowOut3" },
			{ offset = 3.2, id = "LightRowOut4" },
			{ offset = 3.9, id = "LightRowOut5" },
			{ offset = 6.0, id = "Blackout" },
		},
	},
	{
		-- At the window. The harbour goes dark district by district, then the black
		-- sky fills with small watching lights that do not move like stars.
		id = "HarbourDark",
		length = 8.0,
		start = 0,
		ease = "InOutSine",
		hold = 1.2,
		pos = { { 21.4, 45.85, 4.1 }, { 21.4, 45.8, 4.4 }, { 21.4, 45.75, 4.7 } },
		look = { { 66, 58, 130 }, { 68, 60, 130 } },
		fov = { 60, 56 },
		shake = 0.008,
		layers = {
			fg = "window glass sheen and carriage frame",
			mg = "harbour water, bridge and the standing giant silhouette",
			bg = "nebula sky and rising watcher lights",
		},
		cues = {
			{ offset = 0.0, id = "BlackoutLift" },
			{ offset = 1.2, id = "DistrictOff1" },
			{ offset = 2.0, id = "WatchersRise1" },
			{ offset = 2.3, id = "DistrictOff2" },
			{ offset = 3.3, id = "DistrictOff3" },
			{ offset = 3.5, id = "WatchersRise2" },
			{ offset = 4.4, id = "DistrictOff4" },
			{ offset = 5.0, id = "WatchersRise3" },
			{ offset = 5.8, id = "TrainSlow" },
			{ offset = 6.6, id = "TrainStop" },
		},
	},
	{
		-- Low on the wet quay under the viaduct. The city does not switch off, it
		-- breaks: lamps die, crack seams flash, then the street fires catch.
		id = "StreetsOut",
		length = 4.4,
		start = 0,
		ease = "InOutQuart",
		hold = 0.85,
		pos = { { 46, 1.0, -14.5 }, { 52.3, 1.0, -14.5 } },
		look = { { 110, 2.8, -17.5 }, { 122, 3.2, -18.0 } },
		fov = { 50, 44 },
		shake = 0.012,
		layers = {
			fg = "rain, embers and drifting pages",
			mg = "wet quay street and dying lamps",
			bg = "viaduct, skyline and cloud bars",
		},
		cues = {
			{ offset = 0.0, id = "StreetIn" },
			{ offset = 0.45, id = "LampOut1" },
			{ offset = 0.85, id = "LampOut2" },
			{ offset = 0.9, id = "CrackPulse1" },
			{ offset = 1.25, id = "LampOut3" },
			{ offset = 1.65, id = "LampOut4" },
			{ offset = 1.9, id = "CrackPulse2" },
			{ offset = 2.05, id = "LampOut5" },
			{ offset = 2.45, id = "LampOut6" },
			{ offset = 2.9, id = "CrackPulse3" },
			{ offset = 3.0, id = "StreetFires" },
		},
	},
	{
		-- The reveal. Something enormous stands up behind the harbour bridge, eyes
		-- first. A tall vertical manhwa strip opens over the live frame and frames
		-- the giant inside it, with the caption at the foot of the strip.
		id = "Giant",
		length = 6.0,
		start = 0,
		ease = "InOutCubic",
		hold = 1.2,
		pos = { { 92, 4.5, -18 }, { 93, 5.4, -17 } },
		look = { { 60, 26, 120 }, { 58, 62, 130 } },
		fov = { 46, 38 },
		shake = 0.02,
		layers = {
			fg = "rain haze and bridge deck",
			mg = "the giant rising behind the harbour bridge",
			bg = "nebula sky and far harbour glow",
		},
		panel = "strip",
		cues = {
			{ offset = 0.0, id = "GiantWake" },
			{ offset = 0.15, id = "GiantEyes" },
			{ offset = 0.25, id = "StripIn" },
			{ offset = 1.0, id = "GiantFin" },
			{ offset = 1.4, id = "GiantRise" },
			{ offset = 4.0, id = "GiantTurn" },
			{ offset = 5.2, id = "StripOut" },
		},
	},
	{
		-- Outside, low over the water. The watchers sit in rows; the giant's eyes
		-- sit above all of them. The sky lines answer one by one.
		id = "WatcherRows",
		length = 5.0,
		start = 0,
		ease = "InOutSine",
		hold = 1.0,
		pos = { { 104, 5.5, -4 }, { 100, 6.5, -2 } },
		look = { { 60, 44, 175 }, { 58, 88, 175 } },
		fov = { 56, 48 },
		shake = 0.01,
		layers = {
			fg = "rain haze over the water",
			mg = "rows of watcher lights taking their seats",
			bg = "the giant's eyes and the nebula sky",
		},
		cues = {
			{ offset = 0.15, id = "RowWave1" },
			{ offset = 0.35, id = "SkyLine1" },
			{ offset = 0.55, id = "ShootStar1" },
			{ offset = 0.75, id = "RowWave2" },
			{ offset = 1.15, id = "SkyLine2" },
			{ offset = 1.35, id = "RowWave3" },
			{ offset = 1.75, id = "ShootStar2" },
			{ offset = 1.95, id = "RowWave4" },
			{ offset = 2.25, id = "SkyLine3" },
			{ offset = 3.3, id = "SkyLine4" },
		},
	},
	{
		-- Inside again. The doors seal. The PA speaks. Cold, quiet, pressure held.
		id = "StopPA",
		length = 6.2,
		start = 0,
		ease = "InOutSine",
		hold = 1.0,
		pos = { { 12.6, 45.9, -0.4 }, { 11.0, 45.6, 0.0 } },
		look = { { 1.0, 45.0, 2.6 }, { -3.0, 44.8, 2.2 } },
		fov = { 46, 42 },
		shake = 0.006,
		layers = {
			fg = "hanging straps and the carriage doorway",
			mg = "the sealed rear doors and cyan seal",
			bg = "dark carriage interior",
		},
		cues = {
			-- The recorded PA line runs 3.61 s, so it starts 0.7 s into the shot.
			{ offset = 0.7, id = "PALine" },
			{ offset = 0.8, id = "DoorSeal" },
			{ offset = 1.2, id = "PAChime" },
			{ offset = 4.6, id = "PAGone" },
		},
	},
	{
		-- The gold beat, one shot: a manhwa page slides in across the dimmed car,
		-- holds, then the frame snaps to black and the gold seam lights at its
		-- centre. The gold window opens behind the page and the page tears away.
		-- Header, then glow settles. Every earlier frame stays cold blue.
		id = "WindowOpens",
		length = 9.6,
		start = 0,
		ease = "InOutQuart",
		hold = 1.2,
		-- Round 11: the last key sits lower and aims at the seat, so the avatar
		-- and the gold window share the frame and the bright ceiling panels
		-- leave the top right corner.
		pos = { { 14.8, 45.6, 1.2 }, { 13.8, 45.5, 1.1 }, { 11.6, 45.3, 1.0 }, { 10.4, 45.2, 0.9 } },
		look = { { 5.6, 45.4, 2.6 }, { 5.0, 45.4, 2.7 }, { 4.8, 45.5, 3.1 } },
		fov = { 41, 38 },
		shake = 0.004,
		layers = {
			fg = "manhwa page panel and foreground pages",
			mg = "the gold window folding open",
			bg = "dimmed carriage and gold seam light",
		},
		panel = "page",
		gold = true,
		cues = {
			{ offset = 0.05, id = "PanelIn" },
			{ offset = 0.4, id = "PanelHold" },
			{ offset = 1.0, id = "PanelSeam" },
			-- 0.1 s before the window panes start to fold open at WindowOpen.
			{ offset = 1.2, id = "GlassSlideOpen" },
			{ offset = 1.3, id = "WindowOpen" },
			{ offset = 1.75, id = "PanelTear" },
			{ offset = 3.9, id = "WindowHeader" },
			{ offset = 6.6, id = "WindowSettle" },
		},
	},
	{
		-- Toll on the luggage rack in his gold cap. Two lines type into the docked
		-- gold window, then he bows and is gone.
		id = "Toll",
		length = 8.4,
		start = 0,
		ease = "InOutSine",
		hold = 1.0,
		-- Round 11: a touch further back, with Toll on the left third and the
		-- rack, fascia and gold trim line behind him.
		pos = { { 11.0, 47.8, 0.3 }, { 10.0, 48.9, 0.4 }, { 9.7, 49.2, 0.4 } },
		look = { { 5.6, 50.4, 3.6 }, { 5.4, 50.8, 4.1 }, { 5.3, 50.9, 4.3 } },
		fov = { 46, 44 },
		shake = 0.005,
		layers = {
			fg = "rail edge and floating gold motes",
			mg = "Conductor Toll in the gold cap",
			bg = "docked gold window and carriage ceiling",
		},
		cues = {
			-- The recorded Toll lines run 3.76 s and 3.61 s. Line 1 opens with the
			-- Toll reveal, line 2 follows after a 0.15 s gap and ends inside the shot.
			{ offset = 0.4, id = "TollAppear" },
			{ offset = 0.4, id = "TollLine1" },
			{ offset = 4.35, id = "TollLine2" },
			{ offset = 6.4, id = "TollTip" },
			{ offset = 7.2, id = "TollGone" },
		},
	},
	{
		-- Release. The camera eases back over the avatar's shoulder, the gold window
		-- folds shut, the frame fades to black and the menu takes over.
		id = "Release",
		length = 4.2,
		start = 0,
		ease = "InOutSine",
		hold = 0.6,
		pos = { { 9.4, 49.2, 0.3 }, { 8.4, 46.5, 1.0 }, { 4.6, 46.4, -0.5 }, { 2.6, 46.15, -0.7 } },
		look = { { 4.4, 50.9, 4.5 }, { 5.5, 45.3, 3.6 }, { 6.6, 44.6, 3.75 } },
		fov = { 42, 50 },
		shake = 0.003,
		layers = {
			fg = "the avatar's shoulder silhouette",
			mg = "the closing gold window and the seated avatar",
			bg = "carriage interior fading to black",
		},
		avatar = true,
		cues = {
			-- 0.1 s before the window panes fold shut at WindowClose (the boom).
			{ offset = 0.2, id = "GlassSlideClose" },
			{ offset = 0.3, id = "WindowClose" },
			{ offset = 2.8, id = "FadeOut" },
		},
	},
}

-- Fill in start times. Returns total length.
function CutsceneData.finalize(list: { Shot }): number
	local cursor = 0
	for _, shot in list do
		shot.start = cursor
		cursor += shot.length
	end
	return cursor
end

CutsceneData.Shots = shots
CutsceneData.Total = CutsceneData.finalize(shots)

-- The shot running at time t (absolute seconds), plus the local time in that shot.
function CutsceneData.shotAt(time: number): (Shot?, number)
	for _, shot in shots do
		if time >= shot.start and time < shot.start + shot.length then
			return shot, time - shot.start
		end
	end
	return shots[#shots], shots[#shots].length
end

function CutsceneData.shotById(id: string): Shot?
	for _, shot in shots do
		if shot.id == id then
			return shot
		end
	end
	return nil
end

-- ---------------------------------------------------------------- tuning (first pass)

CutsceneData.Tuning = {
	FadeSeconds = 1.2,
	LetterboxFraction = 0.11,
	TrainArriveSeconds = 6.4,
	TrainTravelStuds = 265,
	TrainStopEase = "OutCubic",
	TunnelStreakCount = 12,
	WatcherLights = 46,
	WatcherBlinkCount = 6,
	WatcherRowCount = 9,
	WatcherRowWaves = 4,
	WatcherRowsDistance = 172,
	StreetsLamps = 6,
	WatcherDistance = 190,
	WatcherHeight = 96,
	RainRate = 150,
	PhoneTextSize = 30,
	PhoneTextSizeSmall = 22,
	DoFFocusDistance = 5.2,
	DoFInFocusRadius = 1.6,
	-- Wide exterior shots: deep focus point, soft far edge only (phone safe).
	DoFWideFocus = 140,
	DoFWideRadius = 40,
	DoFWideFar = 0.2,
	SeatProbeWait = 0.25,
	-- Every avatar is lifted or lowered to this seated head height, so the hero
	-- and phone framing is identical for tall, short and R6 bodies.
	SeatHeadY = 45.22,
}

-- Colour and lighting grade for the whole opening. Values from
-- docs/design/visual-upgrade-plan.md section 2. Set once in CutsceneScene, and the
-- Atmosphere values tween per shot.
-- Colour and lighting grade for the whole opening. Every value comes from the one
-- air rule in shared/AirRule.luau, so the cutscene, the tunnel, the trial carriage,
-- the hub and the menu all share the same cold blue base, one gold source and fog
-- that grows with distance. Interior is the base mood; City, Harbour and Tunnel
-- are set per shot (a wider space has thinner air, a tighter space thicker air).
CutsceneData.Grade = {
	Ambient = airRGB(AIR.Interior.ambient),
	OutdoorAmbient = airRGB(AIR.Interior.outdoorAmbient),
	Brightness = AIR.Interior.brightness,
	ClockTime = 21.1,
	EnvironmentDiffuseScale = AIR.Interior.diffuse,
	EnvironmentSpecularScale = AIR.Interior.specular,
	ExposureCompensation = AIR.Interior.exposure,
	LightingStyle = "Realistic",
	-- ClockTime 0 with the Sky's sun and moon hidden: the Atmosphere and the Sky
	-- glow set the mood, and the Clouds render blue grey. At 21.1 the cloud layer
	-- caught a red dusk glow behind the train in the Dive and WindowIn views.
	CloudClockTime = 0,
	Atmosphere = {
		Density = AIR.Interior.density,
		Color = airRGB(AIR.Interior.airColor),
		Decay = airRGB(AIR.Interior.decay),
		Haze = AIR.Interior.haze,
		Glare = AIR.Interior.glare,
	},
	AtmosphereOffset = {
		City = AIR.City.offset,
		Interior = AIR.Interior.offset,
		Harbour = AIR.Harbour.offset,
		Tunnel = AIR.Tunnel.offset,
	},
	StartDistance = {
		City = AIR.City.startDistance,
		Interior = AIR.Interior.startDistance,
		Harbour = AIR.Harbour.startDistance,
		Tunnel = AIR.Tunnel.startDistance,
	},
	-- Post effects
	Saturation = AIR.Interior.saturation,
	Contrast = AIR.Interior.contrast,
	Tint = airRGB(AIR.Interior.tint),
	Bloom = {
		Intensity = AIR.Interior.bloomIntensity,
		Size = AIR.Interior.bloomSize,
		Threshold = AIR.Interior.bloomThreshold,
	},
	-- Dynamic cloud layer over the harbour (Terrain.Clouds). Desktop only.
	Clouds = { Cover = 0.3, Density = 0.18, Color = { 52, 64, 92 } },
	-- City shot: open air, thin haze, long fog reach, lifted exposure.
	CityAir = {
		Density = AIR.City.density,
		Haze = AIR.City.haze,
		FogStart = AIR.City.fogStart,
		FogEnd = AIR.City.fogEnd,
		Exposure = AIR.City.exposure,
	},
	-- Tunnel shot: tight air, heavy haze, short fog reach.
	TunnelAir = {
		Density = AIR.Tunnel.density,
		Haze = AIR.Tunnel.haze,
		FogStart = AIR.Tunnel.fogStart,
		FogEnd = AIR.Tunnel.fogEnd,
		Exposure = AIR.Tunnel.exposure,
	},
}

-- Asset slots. Leave empty to use the built-in part geometry. To use the
-- Blender meshes made in blender/cutscene_assets.py: import the GLB in Studio,
-- copy the MeshPart MeshId and TextureID here. See docs/design/cutscene-opening.md.
CutsceneData.AssetIds = {
	TollMesh = "",
	TollTexture = "",
	-- Detail meshes (blender/cutscene_assets.py, one shared atlas)
	SeatBench = "",
	HangingStrap = "",
	WindowFrame = "",
	HandRail = "",
	-- v3 slots (blender/cutscene_assets.py). Empty = part fallback in code.
	-- v8 baked PBR meshes (blender/v8_assets.py, imported through Studio).
	GiantMesh = "rbxassetid://134212674564585",
	GiantBody = "rbxassetid://125533329340175",
	MonsterFin = "rbxassetid://107414874721058",
	PlatformLamp = "rbxassetid://113499153036743",
	TrainCarriage = "rbxassetid://126449474445251",
	ClockTowerTop = "rbxassetid://106354581514571",
	CrackSeam = "",
	PagePanel = "",
	-- One shared texture for all cutscene meshes (blender/make_cutscene_atlas.py)
	CutsceneAtlas = "",
	RainTexture = "",
	GlassOverlay = "",
}

-- ---------------------------------------------------------------- self check (used by the Lune spec)

function CutsceneData.validate(): { string }
	local errors: { string } = {}
	local seen: { [string]: boolean } = {}
	local cursor = 0
	local shotIds: { [string]: boolean } = {}
	for _, shot in shots do
		if shot.length <= 0 then
			table.insert(errors, `shot {shot.id} has no length`)
		end
		if shot.hold == nil or shot.hold <= 0 or shot.hold >= shot.length * 0.4 then
			table.insert(errors, `shot {shot.id} needs a held beat before the cut`)
		end
		if shot.layers == nil or shot.layers.fg == "" or shot.layers.mg == "" or shot.layers.bg == "" then
			table.insert(errors, `shot {shot.id} needs foreground, middle and background layers`)
		end
		if shot.panel ~= nil and PANEL_KINDS[shot.panel] ~= true then
			table.insert(errors, `shot {shot.id} has an unknown panel kind {shot.panel}`)
		end
		if shotIds[shot.id] then
			table.insert(errors, `duplicate shot id {shot.id}`)
		end
		shotIds[shot.id] = true
		if math.abs(shot.start - cursor) > 1e-6 then
			table.insert(errors, `shot {shot.id} start is not continuous`)
		end
		cursor = shot.start + shot.length
		if #shot.pos < 2 or #shot.pos > 4 then
			table.insert(errors, `shot {shot.id} needs 2 to 4 position keys`)
		end
		if #shot.look < 2 or #shot.look > 4 then
			table.insert(errors, `shot {shot.id} needs 2 to 4 look keys`)
		end
		if #shot.fov < 2 or #shot.fov > 3 then
			table.insert(errors, `shot {shot.id} needs 2 or 3 fov keys`)
		end
		for _, fov in shot.fov do
			if fov < 10 or fov > 100 then
				table.insert(errors, `shot {shot.id} fov out of range`)
			end
		end
		for _, point in shot.pos do
			if #point ~= 3 then
				table.insert(errors, `shot {shot.id} position key is not a vec3`)
			end
		end
		for _, point in shot.look do
			if #point ~= 3 then
				table.insert(errors, `shot {shot.id} look key is not a vec3`)
			end
		end
		for _, cue in shot.cues do
			if cue.offset < 0 or cue.offset >= shot.length then
				table.insert(errors, `cue {cue.id} in {shot.id} is outside the shot`)
			end
			if seen[cue.id] then
				table.insert(errors, `duplicate cue id {cue.id}`)
			end
			seen[cue.id] = true
			if cue.id == "" then
				table.insert(errors, `empty cue id in {shot.id}`)
			end
		end
	end
	if math.abs(cursor - CutsceneData.Total) > 1e-6 then
		table.insert(errors, "total length is not the sum of shots")
	end
	return errors
end

return CutsceneData
