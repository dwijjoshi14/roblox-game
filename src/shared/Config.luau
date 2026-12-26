--!strict
--[[
	Config.luau
	Shared, read-only settings. Server-only secrets and anti-cheat numbers never go here.
--]]

local Config = {
	GameName = "ROBLOX GAME SCAFFOLD",
	Version = "0.1.0",

	-- DataStore
	DataStoreName = "PlayerProfile",
	DataStoreVersion = 1,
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
	},
} :: any

return Config
