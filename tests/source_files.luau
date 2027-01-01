--!strict
-- Reads split Trial source files as one string for source wiring checks.
local fs = require("@lune/fs")

local SourceFiles = {}

-- Order keeps the moved functions in their original file order for slice checks.
local SERVER_MODULES = {
	"Hub",
	"Combat",
	"EnemyBrain",
	"Waves",
	"Patrons",
	"DevCommands",
	"Rooms",
	"SetPool",
	"Snapshot",
	"Kiosk",
	"MoveCheck",
}

local HUD_MODULES =
	{ "Kit", "Core", "Beat", "Touch", "Bars", "Pack", "Modals", "ClearView", "Layout", "Refresh", "View" }

function SourceFiles.server(): string
	local parts = { fs.readFile("src/server/Services/TrialService.luau") }
	for _, name in SERVER_MODULES do
		table.insert(parts, fs.readFile(`src/server/Trial/{name}.luau`))
	end
	return table.concat(parts, "\n")
end

function SourceFiles.hud(): string
	local parts = { fs.readFile("src/client/Trial/TrialHud.luau") }
	for _, name in HUD_MODULES do
		table.insert(parts, fs.readFile(`src/client/Trial/Hud/{name}.luau`))
	end
	return table.concat(parts, "\n")
end

return SourceFiles
