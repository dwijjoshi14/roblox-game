--!strict
--[[
	MenuData.luau
	Copy for the loading screen and the main menu. One place for every word, so the
	UI modules and the Lune tests read the same strings.
--]]

local MenuData = {
	Title = "MERIDIAN",
	Tagline = "HARBOR LINE  ·  21:07",
	Serial = "NOCTURNE",

	Buttons = {
		Enter = "ENTER THE LINE",
		Continue = "CONTINUE",
		Ledger = "THE LEDGER",
		Settings = "SETTINGS",
	},

	Ledger = {
		Title = "THE LEDGER",
		Subtitle = "WHAT THE LINE REMEMBERS",
		Chapter = "CHAPTER",
		Checkpoint = "CHECKPOINT",
		Marks = "MARKS",
		Gifts = "GIFTS",
		Unlocked = "UNLOCKED",
		Saved = "LAST SAVED",
		NoGift = "No Gift yet.",
		None = "None",
		NotSaved = "Not saved yet.",
		Close = "CLOSE",
	},

	Settings = {
		Title = "SETTINGS",
		Subtitle = "AUDIO + DISPLAY",
		Music = "Music volume",
		Effects = "Effects volume",
		ReduceMotion = "Reduce motion",
		ShowHud = "Show HUD",
		Done = "DONE",
	},

	Loading = {
		Title = "MERIDIAN",
		Serial = "NOCTURNE",
		Tagline = "HARBOR LINE  ·  21:07",
		-- Roman numerals on the brass dial, clockwise from the top.
		Numerals = { "XII", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI" },
		-- The fourth wall panel. Two lines type in, then the reader line once only.
		FourthWall = {
			"The Fourth Wall is activating.",
			"The Fourth Wall says: She counted the windows.",
			"The Fourth Wall says: The reader is watching from outside the page.",
		},
		-- Phase words for the bracket label: "[ LOADING THE WORLD LINE 87% ]".
		Phase = {
			Loading = "LOADING THE WORLD LINE",
			Opening = "OPENING THE LINE",
			Ready = "READY",
		},
		Lines = {
			"She counted the windows.",
			"The harbour keeps its lights until it does not.",
			"The clock runs backwards on Marlow Street.",
			"Three stayed lit.",
			"The last train is always 21:07.",
			"It did not come out.",
		},
	},

	-- Gold bracketed system lines in the menu sky.
	Menu = {
		SystemLines = {
			"The Constellations are watching.",
			"The Star Stream is above the line.",
			"The Fourth Wall is still reading.",
		},
		-- Roman numerals on the clock tower dial, clockwise from the top.
		Numerals = { "XII", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI" },
		Sign = { Name = "MARLOW STREET", Time = "21:07" },
		RouteBoard = {
			Title = "ROUTE BOARD",
			Rows = {
				"HARBOR LINE  21:07",
				"PIER NINE  ON TIME",
				"MARLOW STREET  THIS STOP",
			},
		},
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
			StarField = { Id = "126087846015745", Color = "#0B1426" }, -- sky_star_field.png
			Nebula = { Id = "115624881327624", Color = "#3A2A6E" }, -- sky_nebula_gradient.png
			Paper = { Id = "101315545517927", Color = "#F5F1E8" }, -- paper_fibre.png
			-- Loading dial (ImageLabel slots).
			GoldLeaf = { Id = "123938210033635", Color = "#E0B86A" }, -- gold_leaf_albedo.png
			SootStone = { Id = "102775154664273", Color = "#071023" }, -- soot_stone_albedo.png
			BrassPatina = { Id = "109309188035775", Color = "#9C7A45" }, -- brass_patina_albedo.png
			-- Menu parts (SurfaceAppearance: albedo, normal, roughness).
			ConcreteWetAlbedo = { Id = "112592096021581", Color = "#0D1424" }, -- concrete_wet_albedo.png
			ConcreteWetNormal = { Id = "140407675889290", Color = "" }, -- concrete_wet_normal.png
			ConcreteWetRoughness = { Id = "101125132974618", Color = "" }, -- concrete_wet_roughness.png
			StationTileAlbedo = { Id = "115027111989721", Color = "#1A2030" }, -- station_tile_albedo.png
			StationTileNormal = { Id = "101494283441517", Color = "" }, -- station_tile_normal.png
			StationTileRoughness = { Id = "138230212740072", Color = "" }, -- station_tile_roughness.png
			CarriageGlassAlbedo = { Id = "133319191925137", Color = "#DCEBFF" }, -- carriage_glass_albedo.png
			CarriageGlassNormal = { Id = "103272078899572", Color = "" }, -- carriage_glass_normal.png
			CarriageGlassRoughness = { Id = "83659990447731", Color = "" }, -- carriage_glass_roughness.png
			SteelPlateAlbedo = { Id = "114074857279044", Color = "#2A3242" }, -- steel_plate_rust_albedo.png
			SteelPlateNormal = { Id = "130512252792116", Color = "" }, -- steel_plate_rust_normal.png
			SteelPlateRoughness = { Id = "103400774540193", Color = "" }, -- steel_plate_rust_roughness.png
		},
	},

	Quiet = {
		SaveFailed = "Progress is not saving right now. You can keep playing.",
		Saved = "Checkpoint saved.",
		TrialStart = "TRIAL ONE // NEXT STOP // checkpoint saved.",
		TrialStartUnsaved = "TRIAL ONE // NEXT STOP",
		Resumed = "Resumed at your last checkpoint.",
		Fresh = "The line starts again.",
	},
}

return MenuData
