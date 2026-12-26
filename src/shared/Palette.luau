--!strict
--[[
	Palette.luau
	The one place for colour. Red primary, paper white, cobalt and signal blue,
	with cyan hologram and a small amount of star gold.
	Change a colour here and every UI component follows.
--]]

local Palette = {
	-- Red family (primary)
	Red = Color3.fromHex("#D7263D"),
	RedDeep = Color3.fromHex("#8C1024"),
	RedSignal = Color3.fromHex("#FF3B4E"),

	-- Paper and ink
	Paper = Color3.fromHex("#F5F1E8"),
	White = Color3.fromHex("#FFFFFF"),
	Ink = Color3.fromHex("#14141A"),
	InkSoft = Color3.fromHex("#2A2A36"),

	-- Blue family (secondary)
	Cobalt = Color3.fromHex("#1B3B8B"),
	BlueSignal = Color3.fromHex("#2E6BE6"),
	CyanHolo = Color3.fromHex("#4FC3F7"),

	-- Accent, use sparingly
	StarGold = Color3.fromHex("#FFC857"),

	-- Feedback
	Good = Color3.fromHex("#3DDC97"),
	Warn = Color3.fromHex("#FFC857"),
	Bad = Color3.fromHex("#FF3B4E"),
} :: { [string]: Color3 }

return Palette
