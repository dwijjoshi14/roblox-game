--!strict
--[[
	Config.luau
	Shared, read-only settings. Server-only secrets and anti-cheat numbers never go here.
--]]

local Config = {
	GameName = "MERIDIAN",
	SerialName = "Nocturne",
	Version = "0.2.0",

	-- DataStore
	DataStoreName = "PlayerProfile",
	DataStoreVersion = 2,
	AutosaveSeconds = 120,
	-- Studio uses a separate store name, so tests never touch live data.
	StudioStoreSuffix = "_studio",

	-- Game loop skeleton (seconds). Real values are tuned per game.
	Loop = {
		IntermissionSeconds = 15,
		ActiveSeconds = 60,
		ResultsSeconds = 10,
		MinPlayers = 1,
	},

	-- Opening cutscene. Mandatory, plays once per player, ever.
	Cutscene = {
		Enabled = true,
		RemoteTimeoutSeconds = 15,
	},

	-- Client input
	Keybinds = {
		Settings = Enum.KeyCode.P,
	},

	-- Remote names, used by shared/Net.luau and server handlers.
	Remotes = {
		RequestProfile = "RequestProfile",
		SetSetting = "SetSetting",
		Ping = "Ping",
		Pong = "Pong",
		ServerHello = "ServerHello",
		SettingChanged = "SettingChanged",
		CutsceneReady = "CutsceneReady",
		CutsceneStart = "CutsceneStart",
		CutsceneDone = "CutsceneDone",
	},
} :: any

return Config
