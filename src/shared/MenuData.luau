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
		Tagline = "HARBOR LINE  ·  21:07",
		Lines = {
			"She counted the windows.",
			"The harbour keeps its lights until it does not.",
			"The clock runs backwards on Marlow Street.",
			"Three stayed lit.",
			"The last train is always 21:07.",
			"It did not come out.",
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
