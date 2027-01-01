--!strict
--[[
	Config.luau
	Shared, read-only settings. Server-only secrets and anti-cheat numbers never go here.
--]]

local Config = {
	GameName = "MERIDIAN",
	SerialName = "Nocturne",
	Version = "0.3.0",

	-- DataStore
	DataStoreName = "PlayerProfile",
	DataStoreVersion = 7,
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

	-- Loading screen, menu and checkpoint saves.
	Save = {
		-- Session lock: a server holds the profile until it expires or releases it.
		LockSeconds = 180,
		LockAttempts = 3,
		-- How often the hub refreshes the save timestamp while a player is in it.
		HubAutosaveSeconds = 60,
		-- The loading screen stays up at least this long so it does not blink.
		MinLoadingSeconds = 1.2,
	},

	-- Client input
	Keybinds = {
		Settings = Enum.KeyCode.P,
		-- Round 121 ST-01: hub kiosk Stats panel. K is also the trial Kiosk key.
		Stats = Enum.KeyCode.K,
	},

	-- Round 126 BOS-01: Trial Three "The Lamp Floor" is ON for players. The
	-- Conductor is its ending, so the floor opens once Trial One and Trial Two
	-- are cleared (and in Studio through the t3 dev flag).
	BuildLampFloor = true,

	-- Round 125: Trial Two burning-platform rework is ON for players.
	-- The running fire, floor panels and door clear build only when this is true.
	BuildTrialTwoRework = true,

	-- Round 18 dev readout. False by default. True prints one [HOVER] line per
	-- second in the menu: pointer, primary button rectangle, hovered state.
	HoverReadout = false,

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
		BootDone = "BootDone",
		FlowState = "FlowState",
		Continue = "Continue",
		TrialStart = "TrialStart",
		-- Trial One: client asks (TrialAction), server sends state snapshots (TrialState).
		TrialAction = "TrialAction",
		TrialState = "TrialState",
		-- Round 113 NET-01: compact enemy rows at 10 Hz or on a state change.
		TrialEnemyState = "TrialEnemyState",
		SessionNotice = "SessionNotice",
		-- Round 121 ST-01: hub Stats purchase (RemoteFunction, client sends line only).
		BuyStat = "BuyStat",
		-- Round 122 GFT-01: hub Patron pick (RemoteFunction, client sends Patron id only).
		PickPatron = "PickPatron",
		-- Round 125 WLD-01: hub trial board start (RemoteFunction, client sends trial id only).
		HubStartTrial = "HubStartTrial",
		-- Round 125 WLD-01: server tells the hub when the Patron pick changes.
		PatronPickChanged = "PatronPickChanged",
	},
} :: any

return Config
