--!strict
--[[
	Round 109 split checks. Runs with Lune:
		lune run tests/split.spec.luau

	Covers:
	  * server/Trial and client/Trial/Hud hold exactly the expected module files
	  * every moved module is required exactly once by its router or entry module
	  * shared modules (Hub, Kit) are required at most once per file
	  * both entry files stay under about 700 lines
--]]

local fs = require("@lune/fs")

local failures = 0
local function check(name: string, ok: boolean)
	if not ok then
		failures += 1
		print(`FAIL {name}`)
	end
end

local function read(path: string): string
	return fs.readFile(path)
end

local function listLuau(dir: string): { string }
	local files = {}
	for _, name in fs.readDir(dir) do
		if string.sub(name, -5) == ".luau" then
			table.insert(files, name)
		end
	end
	table.sort(files)
	return files
end

local function sameList(got: { string }, want: { string }): boolean
	if #got ~= #want then
		return false
	end
	for i = 1, #want do
		if got[i] ~= want[i] .. ".luau" then
			return false
		end
	end
	return true
end

local function count(text: string, needle: string): number
	local total = 0
	local pos = 1
	while true do
		local found = string.find(text, needle, pos, true)
		if found == nil then
			break
		end
		total += 1
		pos = found + #needle
	end
	return total
end

local SERVER_MODULES = {
	"Boss",
	"Combat",
	"DevCommands",
	"EnemyBrain",
	"Hub",
	"Kiosk",
	"MoveCheck",
	"Patrons",
	"Rooms",
	"SetPool",
	"Snapshot",
	"Waves",
}

local HUD_MODULES =
	{ "Bars", "Beat", "ClearView", "Core", "Kit", "Layout", "Modals", "Pack", "Refresh", "Touch", "View" }

check("server/Trial has only the split modules", sameList(listLuau("src/server/Trial"), SERVER_MODULES))
check("client/Trial/Hud has only the HUD modules", sameList(listLuau("src/client/Trial/Hud"), HUD_MODULES))

local routerPath = "src/server/Services/TrialService.luau"
local hudEntryPath = "src/client/Trial/TrialHud.luau"
local router = read(routerPath)
local hudEntry = read(hudEntryPath)

local function lineCount(text: string): number
	local total = 1
	for _ in string.gmatch(text, "\n") do
		total += 1
	end
	return total
end

check("server router stays under 700 lines", lineCount(router) <= 700)
check("HUD entry stays under 700 lines", lineCount(hudEntry) <= 700)
check(
	"server router keeps the public init and start",
	string.find(router, "function TrialService.init(", 1, true) ~= nil
)
check("HUD entry keeps TrialHud.new", string.find(hudEntry, "function TrialHud.new(", 1, true) ~= nil)

-- Every moved server module is required once by the router.
for _, name in SERVER_MODULES do
	local moduleFile = read(`src/server/Trial/{name}.luau`)
	check(`{name} module exists and returns its table`, string.find(moduleFile, `return {name}`, 1, true) ~= nil)
	check(`{name} required once by TrialService`, count(router, `TrialFolder:WaitForChild("{name}")`) == 1)
end

-- Every moved HUD module is required once by the entry module.
for _, name in HUD_MODULES do
	local moduleFile = read(`src/client/Trial/Hud/{name}.luau`)
	check(`{name} module exists and returns its table`, string.find(moduleFile, `return {name}`, 1, true) ~= nil)
	if name == "Kit" then
		check(
			"Kit is required by the HUD modules, not the entry",
			count(hudEntry, 'HudFolder:WaitForChild("Kit")') == 0
		)
	else
		check(`{name} required once by TrialHud`, count(hudEntry, `HudFolder:WaitForChild("{name}")`) == 1)
	end
end

-- Shared Hub is required once in each module that needs it, and Kit once per HUD module that needs it.
local hubUsers = 0
for _, name in SERVER_MODULES do
	if name ~= "Hub" then
		local source = read(`src/server/Trial/{name}.luau`)
		local n = count(source, 'WaitForChild("Hub")')
		check(`{name} requires Hub at most once`, n <= 1)
		hubUsers += n
		for _, other in SERVER_MODULES do
			if other ~= "Hub" and other ~= name then
				check(
					`{name} does not require {other}`,
					count(source, `TrialFolder:WaitForChild("{other}")`) == 0
						and count(source, `WaitForChild("{other}")`) == 0
				)
			end
		end
	end
end
check("Hub is required by the router and the modules that use it", hubUsers > 0)

local kitUsers = 0
for _, name in HUD_MODULES do
	if name ~= "Kit" then
		local source = read(`src/client/Trial/Hud/{name}.luau`)
		local n = count(source, 'WaitForChild("Kit")')
		check(`{name} requires Kit at most once`, n <= 1)
		kitUsers += n
		for _, other in HUD_MODULES do
			if other ~= "Kit" and other ~= name then
				check(
					`{name} does not require {other}`,
					count(source, `HudFolder:WaitForChild("{other}")`) == 0
						and count(source, `WaitForChild("{other}")`) == 0
				)
			end
		end
	end
end
check("Kit is required by the HUD modules that use it", kitUsers > 0 and kitUsers < #HUD_MODULES)

if failures > 0 then
	print(`split spec: {failures} FAILED`)
	error("split spec failed")
end
print("split spec: all checks passed")
