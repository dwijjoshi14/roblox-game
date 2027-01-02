--!strict
--[[
	Phone performance budget check. Runs outside Roblox with Lune:
		lune run tests/performance.spec.luau

	It reads the same source as the game (the real builder modules, run under
	the mock Roblox API in tools/perf/mock.luau) and the built Place.rbxlx for
	asset templates. It fails when any scene or the place asset set goes over
	the ceilings in docs/design/performance-budget.md.

	Needs build/Place.rbxlx. scripts/check.sh builds it before this spec runs.
--]]

local fs = require("@lune/fs")
local process = require("@lune/process")

local Audit = require("../tools/perf/audit")
local M = require("../tools/perf/mock")

-- Ceilings from docs/design/performance-budget.md. Targets: 30 fps on a
-- midrange Android phone, Roblox 30 fps guidance (see the doc for citations).
local Budget = {
	parts = 450,
	textureDrawCalls = 32,
	textureBytesMiB = 32,
	lights = 12,
	emitters = 8,
	beams = 14,
	trails = 4,
	decals = 16,
}

-- One 512 x 512 RGBA texture with a full mip chain (x 4/3).
local MiB_PER_512_TEXTURE = 512 * 512 * 4 * 4 / 3 / (1024 * 1024)

local failures = 0

local function check(sceneName: string, metric: string, value: number, ceiling: number)
	if value > ceiling then
		failures += 1
		print(`FAIL {sceneName}: {metric} {value} is over ceiling {ceiling}`)
	end
end

local function combineStats(list: { any }): any
	local out: any = {
		parts = 0,
		meshParts = 0,
		lights = 0,
		beams = 0,
		trails = 0,
		emitters = 0,
		decals = 0,
		textures = 0,
		surfaceAppearances = 0,
		texturedParts = 0,
		anchored = 0,
		unanchored = 0,
	}
	for _, s in list do
		for key, value in out do
			if type(value) == "number" and type(s[key]) == "number" then
				out[key] += s[key]
			end
		end
	end
	return out
end

local function combineGroups(groups: any, names: { string }): any
	local list = {}
	for _, name in names do
		local group = groups[name]
		if group == nil then
			error(`performance spec: missing cutscene group {name}`)
		end
		table.insert(list, group)
	end
	return combineStats(list)
end

local function reportScene(name: string, stats: any, checkTextures: boolean)
	local texCount = if checkTextures then stats.uniqueTextureCount else nil
	local texMiB = if checkTextures then stats.uniqueTextureCount * MiB_PER_512_TEXTURE else nil
	local texText = if checkTextures then string.format("%2d (%4.1f MiB)", texCount, texMiB) else "- (shared with set)"
	print(
		string.format(
			"%-30s parts=%4d mesh=%d lights=%2d emit=%2d beams=%2d trails=%d decals=%d tex=%s",
			name,
			stats.parts,
			stats.meshParts,
			stats.lights,
			stats.emitters,
			stats.beams,
			stats.trails,
			stats.decals,
			texText
		)
	)
	check(name, "parts", stats.parts, Budget.parts)
	check(name, "lights", stats.lights, Budget.lights)
	check(name, "particle emitters", stats.emitters, Budget.emitters)
	check(name, "beams", stats.beams, Budget.beams)
	check(name, "trails", stats.trails, Budget.trails)
	check(name, "decals", stats.decals, Budget.decals)
	if checkTextures then
		check(name, "draw calls from unique textures", stats.uniqueTextureCount, Budget.textureDrawCalls)
		check(name, "streamed texture bytes (MiB at 512)", texMiB, Budget.textureBytesMiB)
	end
end

if not fs.isFile("build/Place.rbxlx") then
	error("build/Place.rbxlx is missing. Run: mkdir -p build && rojo build -o build/Place.rbxlx")
end

local report = Audit.run()

-- Built place assets: texture budget for what ships in ReplicatedStorage.Assets.
local place = report.place
local placeTextureMiB = place.textureUris * MiB_PER_512_TEXTURE
print(
	string.format(
		"%-30s meshParts=%d surfaceAppearances=%d textureIds=%2d (%4.1f MiB at 512)",
		"Place.rbxlx assets",
		place.classes.MeshPart or 0,
		place.classes.SurfaceAppearance or 0,
		place.textureUris,
		placeTextureMiB
	)
)
-- The place asset row also holds the 12 menu PBR maps (ConcreteWet, StationTile,
-- CarriageGlass, SteelPlate: albedo, normal, roughness) so the menu's
-- SurfaceAppearance templates survive a live clone. That is 29 maps = 38.7 MiB,
-- so the place row ceiling is 40 MiB (30 maps). Scene rows keep 32 MiB.
local PlaceAssetBudget = { textureBytesMiB = 40 }
check("Place.rbxlx assets", "draw calls from unique textures", place.textureUris, Budget.textureDrawCalls)
check("Place.rbxlx assets", "streamed texture bytes (MiB at 512)", placeTextureMiB, PlaceAssetBudget.textureBytesMiB)

-- Scenes, measured from source through the mock runtime. The cutscene city,
-- platform and train rows are subsets of the cutscene set; their texture
-- asset counts are covered by the cutscene set row and the place row.
local trialArena = combineStats({ report.trialArena, report.trialArena.siltMax })
trialArena.uniqueTextureCount = 0
-- Round 6: enemy rigs rebuilt (Silt 12, Loam 16, Moth 11). The trial caps
-- were raised for the worst-case waves: arena 10 Silt = 43 + 120 = 163;
-- train 8 Loam = 102 static + 128 = 230 (measured by tests/trial.spec.luau;
-- this audit's simplified train mock counts the static set as 94, so its own
-- row reads 222). The 450 part scene ceiling is unchanged.
-- Round 50: the deck split adds 4 parts, so the arena row is 47 + 120 = 167 of
-- the 170 cap. The cap is not raised.
check("trial arena", "parts", trialArena.parts, 170)
check("trial arena", "lights", trialArena.lights, 12)
check("trial arena", "particle emitters", trialArena.emitters, 8)
-- Trial One train: static car plus worst case 8 Loam. The grand carriage
-- adds structure, roof gear and bogies (cap raised from 120 to 190; the
-- 450 parts per scene ceiling in performance-budget.md still covers it).
local trialTrain = combineStats({ report.trialTrain, report.trialTrain.loamMax })
trialTrain.uniqueTextureCount = report.trialTrain.uniqueTextureCount
check("trial train", "parts", trialTrain.parts, 230)
check("trial train", "lights", trialTrain.lights, 12)
check("trial train", "particle emitters", trialTrain.emitters, 8)

-- Round 110 (ARC-02): per-room sets at fixed sites. Two live rooms must not
-- bleed into each other or over the existing per-set ceilings, a third room is
-- refused, and every instance the sets made is gone after release.
local RoomSites = M.loadModule("src/shared/TrialRoomSites.luau")
local SetPool = M.loadModule("src/server/Trial/SetPool.luau")

local function setStats(folder: any): any
	local out: any = {
		parts = 0,
		lights = 0,
		emitters = 0,
		beams = 0,
		textures = 0,
		minX = math.huge,
		maxX = -math.huge,
	}
	for _, d in folder:GetDescendants() do
		if d:IsA("BasePart") then
			out.parts += 1
			if d.CFrame ~= nil then
				out.minX = math.min(out.minX, d.CFrame.Position.X)
				out.maxX = math.max(out.maxX, d.CFrame.Position.X)
			end
		elseif d:IsA("Light") then
			out.lights += 1
		elseif d.ClassName == "ParticleEmitter" then
			out.emitters += 1
		elseif d.ClassName == "Beam" then
			out.beams += 1
		elseif d.ClassName == "Texture" then
			out.textures += 1
		end
	end
	return out
end

local siteBaseCount = #M.workspace:GetDescendants()
local roomOne = SetPool.acquire(1, "trial-one")
local roomTwo = SetPool.acquire(2, "trial-two")
local roomThree = SetPool.acquire(3, "trial-three")
check("per-room pool", "live rooms", SetPool.activeCount(), 2)
if roomOne == nil or roomTwo == nil or roomThree ~= nil then
	failures += 1
	print("FAIL per-room pool: two rooms must acquire and the third must be refused")
else
	print(
		string.format(
			"per-room sites: room1=%s %s room2=%s %s distance=%.0f",
			roomOne.folderName,
			tostring(roomOne.origin.Position),
			roomTwo.folderName,
			tostring(roomTwo.origin.Position),
			(roomOne.origin.Position - roomTwo.origin.Position).Magnitude
		)
	)
	local s1 = setStats(roomOne.handles.folder)
	local s2 = setStats(roomTwo.handles.folder)
	print(
		string.format(
			"per-room sets: room1 parts=%d lights=%d emitters=%d beams=%d x=[%.0f..%.0f]; room2 parts=%d lights=%d emitters=%d beams=%d x=[%.0f..%.0f]",
			s1.parts,
			s1.lights,
			s1.emitters,
			s1.beams,
			s1.minX,
			s1.maxX,
			s2.parts,
			s2.lights,
			s2.emitters,
			s2.beams,
			s2.minX,
			s2.maxX
		)
	)
	-- Existing ceilings, unchanged, applied per room set.
	check("room 1 trial-one set", "parts", s1.parts, 230)
	check("room 1 trial-one set", "lights", s1.lights, 12)
	check("room 1 trial-one set", "particle emitters", s1.emitters, 8)
	check("room 1 trial-one set", "beams", s1.beams, Budget.beams)
	check("room 2 trial-two set", "parts", s2.parts, 170)
	check("room 2 trial-two set", "lights", s2.lights, 12)
	check("room 2 trial-two set", "particle emitters", s2.emitters, 8)
	check("room 2 trial-two set", "beams", s2.beams, Budget.beams)
	-- Offsets are recorded once and keep the two sets far apart.
	local ox1 = roomOne.origin.Position.X
	local ox2 = roomTwo.origin.Position.X
	if
		RoomSites.MAX_ROOMS ~= 2
		or RoomSites.SiteDistance ~= 12000
		or math.abs(ox1 - ox2) ~= 12000
		or ox1 >= 0
		or ox2 <= 0
	then
		failures += 1
		print("FAIL per-room sites: offsets must be -6000 and 6000 with SiteDistance 12000")
	end
	-- No part bleed: every part of each set sits at its own site, far from the other.
	if s1.minX < ox1 - 400 or s1.maxX > ox1 + 400 or s2.minX < ox2 - 400 or s2.maxX > ox2 + 400 then
		failures += 1
		print("FAIL per-room sets: parts leaked away from their own site")
	end
	-- Release one: its folder is gone, the other room keeps its set.
	SetPool.release(1)
	if
		M.workspace:FindFirstChild(roomOne.folderName) ~= nil
		or M.workspace:FindFirstChild(roomTwo.folderName) == nil
		or SetPool.activeCount() ~= 1
	then
		failures += 1
		print("FAIL per-room pool: releasing room 1 must destroy only its set")
	end
	-- The freed slot is reused, then all rooms close back to the baseline count.
	local roomThreeAgain = SetPool.acquire(3, "trial-three")
	if roomThreeAgain == nil then
		failures += 1
		print("FAIL per-room pool: freed slot was not reusable")
	else
		local s3 = setStats(roomThreeAgain.handles.folder)
		print(
			string.format(
				"per-room set: room3 trial-three parts=%d lights=%d emitters=%d beams=%d",
				s3.parts,
				s3.lights,
				s3.emitters,
				s3.beams
			)
		)
		check("room 3 trial-three set", "parts", s3.parts, 60)
		check("room 3 trial-three set", "lights", s3.lights, 10)
		check("room 3 trial-three set", "particle emitters", s3.emitters, 3)
		check("room 3 trial-three set", "beams", s3.beams, Budget.beams)
		SetPool.release(3)
	end
	SetPool.release(2)
	local siteFinalCount = #M.workspace:GetDescendants()
	print(string.format("per-room pool instances: before=%d after=%d", siteBaseCount, siteFinalCount))
	if siteFinalCount ~= siteBaseCount or SetPool.activeCount() ~= 0 then
		failures += 1
		print("FAIL per-room pool: set instances leaked after release")
	end
end
local cityNames = { "Water", "Viaduct", "City", "Street", "HarbourBridge", "Giant", "NightSea" }
-- Round 132: Hero window night view. Its own cap is 60 parts, no lights,
-- emitters or beams; the cutscene set row above still enforces 450 parts.
local windowNight = combineGroups(report.cutscene.groups, { "WindowNight" })
local trainNames = {
	"TrainExterior",
	"CarriageInterior",
	"Watchers",
	"Tunnel",
	"Rain",
	"Toll",
	"Rig",
}

reportScene("menu scene", report.menu, true)
reportScene("menu scene (touch low tier)", report.menuLowTier, true)
reportScene("trial arena (with 10 Silt)", trialArena, true)
reportScene("trial train (with 8 Loam)", trialTrain, true)
reportScene("cutscene set", report.cutscene, true)
reportScene("cutscene city subset", combineGroups(report.cutscene.groups, cityNames), false)
reportScene("cutscene platform subset", combineGroups(report.cutscene.groups, { "Station" }), false)
reportScene("cutscene train subset", combineGroups(report.cutscene.groups, trainNames), false)
print(
	string.format(
		"%-30s parts=%4d lights=%2d emit=%2d beams=%2d",
		"window night outside",
		windowNight.parts,
		windowNight.lights,
		windowNight.emitters,
		windowNight.beams
	)
)
check("window night outside", "parts", windowNight.parts, 60)
check("window night outside", "lights", windowNight.lights, 0)
check("window night outside", "particle emitters", windowNight.emitters, 0)
check("window night outside", "beams", windowNight.beams, 0)

if failures > 0 then
	print(`performance budget: {failures} metric(s) over ceiling`)
	process.exit(1)
end

print("performance budget: all scenes within budget")
