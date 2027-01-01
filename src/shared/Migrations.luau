--!strict
--[[
	Migrations.luau
	One place that turns every profile shape ever shipped into schema v7.

	Shapes, in order:
	  v1  profile only: version, settings, joinCount, firstJoined, lastJoined.
	  v2  adds cutsceneSeen.
	  v3  adds progress (checkpoint save) and hasSave; progress later grew Trial One
	      and Trial Two fields while the profile version stayed 3.
	  v4  adds trialThreeBestSeconds and trialThreeClearCount.
	  v5  adds version inside progress, trials[id] = {clears,best,patron}, records and
	      pages; gifts is the gifts table. Old flat fields stay as mirrors.
	  v6  adds stats = {health, speed, recovery} levels 0..5 (zeros on migration).
	  v7  adds patronPick ("none" on migration): the hub kiosk Patron pick.

	Migrations also keeps unknown fields on the profile and inside progress.
--]]

local Progress = if script ~= nil then require(script.Parent:WaitForChild("Progress")) else require("./Progress")
local Settings = if script ~= nil then require(script.Parent:WaitForChild("Settings")) else require("./Settings")

local Migrations = {}

Migrations.VERSION = Progress.Version

local KNOWN_PROFILE_KEYS: { [string]: boolean } = {
	version = true,
	settings = true,
	joinCount = true,
	firstJoined = true,
	lastJoined = true,
	cutsceneSeen = true,
	hasSave = true,
	progress = true,
}

local function deepCopy(value: any): any
	if typeof(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, item in value do
		copy[key] = deepCopy(item)
	end
	return copy
end

local function cleanCount(value: any, fallback: number): number
	if typeof(value) ~= "number" or not math.isfinite(value) then
		return fallback
	end
	return math.clamp(math.floor(value), 0, 100000000)
end

local function cleanTime(value: any, fallback: number): number
	if typeof(value) ~= "number" or not math.isfinite(value) or value <= 0 then
		return fallback
	end
	return math.floor(value)
end

-- A save payload is corrupt or partial when it cannot be read as a profile at
-- all. A missing field is not corrupt: old shapes and partial fields load with
-- defaults and keep every value they do have.
function Migrations.inspect(raw: unknown): (boolean, string?)
	if typeof(raw) ~= "table" then
		return false, "payload is not a table"
	end
	local source = raw :: { [any]: any }
	if next(source) == nil then
		return false, "empty profile table"
	end
	if source.version ~= nil then
		local version = source.version
		if typeof(version) ~= "number" or not math.isfinite(version) or version < 1 or version > Migrations.VERSION then
			return false, "invalid version"
		end
	end
	if source.progress ~= nil and typeof(source.progress) ~= "table" then
		return false, "progress is not a table"
	end
	if source.settings ~= nil and typeof(source.settings) ~= "table" then
		return false, "settings is not a table"
	end
	local known = false
	for key in source do
		if typeof(key) == "string" and KNOWN_PROFILE_KEYS[key] then
			known = true
			break
		end
	end
	if not known then
		return false, "no profile fields"
	end
	return true, nil
end

-- Which shipped version a raw table came from. Missing version is inferred from
-- the fields the shape carries.
function Migrations.detectVersion(raw: unknown): number
	if typeof(raw) ~= "table" then
		return Migrations.VERSION
	end
	local source = raw :: { [any]: any }
	if typeof(source.version) == "number" and math.isfinite(source.version) then
		return math.clamp(math.floor(source.version), 1, Migrations.VERSION)
	end
	if typeof(source.progress) == "table" then
		local progress = source.progress :: { [any]: any }
		if
			progress.trialThreeBestSeconds ~= nil
			or progress.trialThreeClearCount ~= nil
			or (typeof(progress.trials) == "table")
		then
			return 4
		end
		return 3
	end
	if source.cutsceneSeen ~= nil then
		return 2
	end
	return 1
end

-- Profile v1 -> v2: add the opening cutscene flag.
local function v1ToV2(working: { [any]: any })
	if working.cutsceneSeen == nil then
		working.cutsceneSeen = false
	end
end

-- Profile v2 -> v3: add the checkpoint save holder.
local function v2ToV3(working: { [any]: any })
	if working.progress == nil then
		working.progress = Progress.empty()
	end
	if working.hasSave == nil then
		working.hasSave = false
	end
end

-- Profile v3 -> v4: add Trial Three record fields at zero.
local function v3ToV4(working: { [any]: any })
	local progress = working.progress
	if typeof(progress) == "table" then
		local p = progress :: { [any]: any }
		if p.trialThreeBestSeconds == nil then
			p.trialThreeBestSeconds = 0
		end
		if p.trialThreeClearCount == nil then
			p.trialThreeClearCount = 0
		end
	end
end

-- Profile v4 -> v5: build the trials map, records, pages and progress version.
-- Progress.sanitize reads the old flat fields and shorthand aliases and keeps
-- any unknown keys.
local function v4ToV5(working: { [any]: any })
	working.progress = Progress.sanitize(working.progress)
end

-- Profile v5 -> v6: add stats = {health, speed, recovery} at zero. Marks, clears,
-- trials, records, pages and unknown fields stay exactly as they were.
local function v5ToV6(working: { [any]: any })
	local progress = working.progress
	if typeof(progress) == "table" then
		local p = progress :: { [any]: any }
		if typeof(p.stats) ~= "table" then
			p.stats = Progress.empty().stats
		end
	end
	working.progress = Progress.sanitize(progress)
end

-- Profile v6 -> v7: add the hub Patron pick at "none". Marks, clears, stats,
-- trials, records, pages and unknown fields stay exactly as they were.
local function v6ToV7(working: { [any]: any })
	local progress = working.progress
	if typeof(progress) == "table" then
		local p = progress :: { [any]: any }
		if p.patronPick == nil then
			p.patronPick = "none"
		end
	end
	working.progress = Progress.sanitize(progress)
end

-- Migrate any valid profile table (or nil for a fresh player) to v7.
function Migrations.migrateProfile(raw: unknown, now: number?): any
	local stamp = if typeof(now) == "number" and math.isfinite(now) then math.floor(now) else os.time()
	if raw == nil then
		return {
			version = Migrations.VERSION,
			settings = Settings.sanitize(nil),
			joinCount = 0,
			firstJoined = stamp,
			lastJoined = stamp,
			cutsceneSeen = false,
			hasSave = false,
			progress = Progress.empty(),
		}
	end
	if typeof(raw) ~= "table" then
		return Migrations.migrateProfile(nil, stamp)
	end
	local source = raw :: { [any]: any }
	local fromVersion = Migrations.detectVersion(source)
	local working: { [any]: any } = deepCopy(source)
	-- Step through the shipped shapes in order.
	if fromVersion < 2 then
		v1ToV2(working)
	end
	if fromVersion < 3 then
		v2ToV3(working)
	end
	if fromVersion < 4 then
		v3ToV4(working)
	end
	if fromVersion < 5 then
		v4ToV5(working)
	end
	if fromVersion < 6 then
		v5ToV6(working)
	end
	if fromVersion < 7 then
		v6ToV7(working)
	end
	local progress = Progress.sanitize(working.progress)
	local data: { [any]: any } = {
		version = Migrations.VERSION,
		settings = Settings.sanitize(working.settings),
		joinCount = cleanCount(working.joinCount, 0),
		firstJoined = cleanTime(working.firstJoined, stamp),
		lastJoined = cleanTime(working.lastJoined, stamp),
		cutsceneSeen = working.cutsceneSeen == true,
		hasSave = Progress.isMeaningful(progress),
		progress = progress,
	}
	-- Unknown profile fields ride through unchanged.
	for key, value in source do
		if typeof(key) ~= "string" or not KNOWN_PROFILE_KEYS[key] then
			data[key] = deepCopy(value)
		end
	end
	return data
end

return Migrations
