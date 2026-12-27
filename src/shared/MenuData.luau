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
