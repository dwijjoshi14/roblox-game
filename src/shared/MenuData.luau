--!strict
--[[
	MenuData.luau
	Copy for the loading screen and the main menu. The words live in TextData;
	this module keeps the shapes the loading screen, menu UI and Lune tests read.
--]]

local TextData = if script ~= nil then require(script.Parent:WaitForChild("TextData")) else require("./TextData")
local T = TextData.Menu
local L = TextData.Loading

local MenuData = {
	Title = T.Title,
	Tagline = T.Tagline,
	Serial = T.Serial,

	Buttons = T.Buttons,
	Ledger = T.Ledger,
	Settings = T.Settings,
	Stats = TextData.Stats,

	Loading = {
		Title = L.Title,
		Serial = L.Serial,
		Tagline = L.Tagline,
		-- Roman numerals on the brass dial, clockwise from the top.
		Numerals = L.Numerals,
		-- Round 108: the Signal panel. Two lines type in, then the Watchers line once only.
		Signal = L.Signal,
		-- Phase words for the bracket label: "[ LOADING THE WORLD LINE 87% ]".
		Phase = L.Phase,
		Lines = L.Lines,
	},

	-- Gold bracketed system lines in the menu sky.
	Menu = {
		SystemLines = T.SystemLines,
		-- Roman numerals on the clock tower dial, clockwise from the top.
		Numerals = L.Numerals,
		Sign = T.Sign,
		RouteBoard = T.RouteBoard,
		BoardHeader = T.BoardHeader,
		CloseGlyph = T.CloseGlyph,
		-- Texture slots for the committed files in assets/menu/ (made by
		-- design/menu/make_textures.py). Upload them in Studio and paste the ids here.
		-- Empty means the scene uses its part fallback. No id is invented here.
		Textures = {
			WindowGrid = "",
			Glow = "",
			Ring = "",
			RainStreak = "",
		},
		-- Texture library slots for the loading screen and the menu (files in
		-- assets/textures/, see docs/design/material-library.md). Paste the numeric id
		-- from the Creator Dashboard into Id. Empty Id means the screen keeps the flat
		-- Color shown here, so the game runs before the upload and upgrades itself the
		-- moment the ids are filled in.
		Materials = {
			-- Sky and paper (ImageLabel slots on the loading screen, skybox on the menu).
			StarField = { Id = "113337252144992", Color = "#0B1426" }, -- sky_star_field.png
			Nebula = { Id = "71427546027164", Color = "#3A2A6E" }, -- sky_nebula_gradient.png
			Paper = { Id = "117637420671846", Color = "#F5F1E8" }, -- paper_fibre.png
			-- Loading dial (ImageLabel slots).
			GoldLeaf = { Id = "80027803177463", Color = "#E0B86A" }, -- gold_leaf_albedo.png
			SootStone = { Id = "116105585498288", Color = "#071023" }, -- soot_stone_albedo.png
			BrassPatina = { Id = "82949786373760", Color = "#9C7A45" }, -- brass_patina_albedo.png
			-- Menu parts (SurfaceAppearance: albedo, normal, roughness).
			ConcreteWetAlbedo = { Id = "106614472121396", Color = "#0D1424" }, -- concrete_wet_albedo.png
			ConcreteWetNormal = { Id = "134655219076478", Color = "" }, -- concrete_wet_normal.png
			ConcreteWetRoughness = { Id = "132409194266970", Color = "" }, -- concrete_wet_roughness.png
			StationTileAlbedo = { Id = "103310141103701", Color = "#1A2030" }, -- station_tile_albedo.png
			StationTileNormal = { Id = "129403318722567", Color = "" }, -- station_tile_normal.png
			StationTileRoughness = { Id = "77661154194095", Color = "" }, -- station_tile_roughness.png
			CarriageGlassAlbedo = { Id = "139205344045338", Color = "#DCEBFF" }, -- carriage_glass_albedo.png
			CarriageGlassNormal = { Id = "101947808159264", Color = "" }, -- carriage_glass_normal.png
			CarriageGlassRoughness = { Id = "83761366212205", Color = "" }, -- carriage_glass_roughness.png
			SteelPlateAlbedo = { Id = "74537718675430", Color = "#2A3242" }, -- steel_plate_rust_albedo.png
			SteelPlateNormal = { Id = "117566300456115", Color = "" }, -- steel_plate_rust_normal.png
			SteelPlateRoughness = { Id = "130922105356285", Color = "" }, -- steel_plate_rust_roughness.png
		},
	},

	Quiet = T.Quiet,
	Busy = T.Busy,
	LineError = T.LineError,
}

return MenuData
