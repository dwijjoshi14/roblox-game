--!strict
--[[
	Net.luau
	One place that defines every remote. The server creates them on require.
	Clients wait for them. A typo cannot create a second, silent remote.

	Server -> client state goes through attributes (workspace and Player),
	not through extra remotes.
--]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(script.Parent.Config)

local IS_SERVER = RunService:IsServer()
local FOLDER_NAME = "Remotes"

local folder: Folder
if IS_SERVER then
	local existing = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
	if existing and existing:IsA("Folder") then
		folder = existing
	else
		folder = Instance.new("Folder")
		folder.Name = FOLDER_NAME
		folder.Parent = ReplicatedStorage
	end
else
	folder = ReplicatedStorage:WaitForChild(FOLDER_NAME, 30) :: Folder
end

local function getRemote(className: string, name: string): Instance
	if IS_SERVER then
		local existing = folder:FindFirstChild(name)
		if existing then
			return existing
		end
		local remote = Instance.new(className)
		remote.Name = name
		remote.Parent = folder
		return remote
	end
	return folder:WaitForChild(name, 30) :: Instance
end

-- Types shared by both sides
export type SettingValue = number | boolean | string

export type ProfileSnapshot = {
	settings: { [string]: SettingValue },
	joinCount: number,
	firstJoined: number,
	-- true when the server could not reach DataStores and is using memory only
	fallback: boolean,
}

export type SaveProgress = {
	version: number,
	chapter: number,
	checkpoint: string,
	marks: number,
	health: number,
	gifts: { string },
	unlockedChapters: { number },
	savedAt: number,
	patron: string,
	kiosk: { bandage: number, ironBaton: boolean, signalFlare: boolean },
	purseGranted: boolean,
	bestClearSeconds: number,
	clearCount: number,
	patronMarkHeld: boolean,
	trialOneCleared: boolean,
	trialTwoBestSeconds: number,
	trialTwoClearCount: number,
	trialTwoPurseGranted: boolean,
	trialTwoPatron: string,
	trialThreeBestSeconds: number,
	trialThreeClearCount: number,
	patronCarried: number,
	lastResult: string,
	freeCarry: boolean,
	trials: { [string]: { clears: number, best: number, patron: string } },
	records: { patronCarried: number, lastResult: string },
	pages: { [string]: boolean },
	-- Round 121 ST-01: hub stat levels 0..5.
	stats: { health: number, speed: number, recovery: number },
	-- Round 122 GFT-01: hub Patron pick, "none" or lamplighter/tallyman/moth.
	patronPick: string,
}

export type StatBuyResult = {
	ok: boolean,
	-- "" on success, or "marks", "max", "line", "missing" when refused.
	reason: string,
	line: string,
	level: number,
	marks: number,
	cost: number,
	saved: boolean,
	stats: { health: number, speed: number, recovery: number },
}

export type PatronPickResult = {
	ok: boolean,
	-- "" on success, or "patron", "trial", "missing" when refused.
	reason: string,
	patronPick: string,
	marks: number,
	saved: boolean,
}

export type ContinuePayload = {
	ok: boolean,
	mode: "Continue" | "Enter",
	target: "trial" | "platform"?,
	trialId: string?,
	saved: boolean,
	message: string,
	progress: SaveProgress,
}

-- Round 125 WLD-01: the hub trial board asks the server to start one trial.
export type HubStartResult = {
	ok: boolean,
	-- "" on success, or "missing", "state", "unknown", "sealed", "closed", "busy"
	reason: string,
	message: string,
	target: "trial" | "platform"?,
	trialId: string?,
	saved: boolean?,
	progress: SaveProgress?,
}

-- Round 125 WLD-01: server push after a Patron pick keeps both pickers in step.
export type PatronPickChanged = {
	patronPick: string,
	marks: number,
	saved: boolean,
}

export type FlowSnapshot = {
	route: "Cutscene" | "Menu",
	hasSave: boolean,
	cutsceneSeen: boolean,
	fallback: boolean,
	progress: SaveProgress,
	-- Round 125 WLD-01: server-read hub state for the board and the Watchers.
	trialThreeOpen: boolean?,
	watcherLine: string?,
}

-- Round 126 BOS-01: The Conductor. Server-owned boss state for the client rig,
-- tells, health bar and phase music cues. The client never writes these.
export type BossSnapshot = {
	active: boolean,
	dead: boolean,
	hp: number,
	maxHp: number,
	phase: number,
	seats: number,
	state: string,
	attack: string,
	attackId: number,
	resolveId: number,
	x: number,
	y: number,
	z: number,
	faceX: number,
	faceZ: number,
	tellLeft: number,
	tellTotal: number,
	tellEndsAt: number,
	coatOff: boolean,
	slowed: boolean,
	phaseId: number,
}

-- Trial One server -> client snapshot. The server owns every value; the client
-- only draws it and counts the clock down from secondsLeft.
export type TrialSnapshot = {
	-- Round 126 BOS-01: nil outside the Conductor fight.
	boss: BossSnapshot?,
	active: boolean,
	trialId: string?,
	-- Round 110: the room's own set folder is TrialRoom_<roomId>.
	roomId: number?,
	phase: "Idle" | "Active" | "Clear" | "Fail",
	-- true while the server holds a solo run
	paused: boolean?,
	-- true only on an Active solo run; touch pause button hides otherwise
	canPause: boolean?,
	secondsLeft: number,
	-- server clock time when the trial ends (0 when not Active or paused)
	endsAt: number,
	health: number,
	maxHealth: number,
	-- Round 121 ST-01: server-owned trial numbers from the bought stat levels.
	walkSpeed: number?,
	dodgeCooldown: number?,
	-- Round 130: true while dodge fatigue slows the next dodge.
	dodgeWinded: boolean?,
	-- Round 136: The Cut Line mark and cut flash in The Conductor phase 2/3.
	lineMarked: boolean?,
	lineMarkX: number?,
	lineMarkY: number?,
	lineMarkZ: number?,
	lineMarkDirX: number?,
	lineMarkDirZ: number?,
	lineMarkEndsAt: number?,
	lineCutEndsAt: number?,
	bandageTime: number?,
	wave: number,
	waveCount: number,
	-- Round 135: Trial Two exit gate state. nil outside the Trial Two rework.
	doorOpen: boolean?,
	doorGroupsLeft: number?,
	marks: number,
	flares: number,
	-- Round 104: Trial Three Cold. cold is 0 to 1 grace progress; coldDrain
	-- is true from second 3 on while the dark takes health.
	cold: number?,
	coldDrain: boolean?,
	siltAlive: number,
	-- Gilded Moths alive in the wave; the client loops the moth wings sound while above zero.
	mothAlive: number?,
	bandage: number,
	ironBaton: boolean,
	signalFlare: boolean?,
	-- Trial One run extras: bandage found under the seats, Coupling Hook,
	-- searched spots (true = already empty) and the clear reward the server paid.
	foundBandages: number?,
	hasHook: boolean?,
	spots: { [string]: boolean }?,
	reward: number?,
	canBuyBandage: boolean,
	canBuyBaton: boolean,
	canBuySignalFlare: boolean?,
	patronChosen: string,
	patronDone: boolean,
	-- Round 18 reward aftermath: stage ("", "notice" or "patron"), whether the
	-- patron choice is made, which one, and the Marks it paid.
	aftermathStage: string?,
	aftermathDone: boolean?,
	aftermathChoice: string?,
	aftermathGain: number?,
	-- Round 27: true when the close card reads the plain line (no carried fall).
	aftermathPlain: boolean?,
	-- Persisted trial record, loaded at join and shown on the result card.
	bestTime: number?,
	clearCount: number?,
	patronMarkHeld: boolean?,
	closed: boolean?,
	eventId: number,
	event: string,
	line: string,
	-- Optional feedback payload: hit target and world point, flare world point.
	hitId: number?,
	hitX: number?,
	hitY: number?,
	hitZ: number?,
	-- Round 47: swing index (1..3) of the Swing, Hit or Kill event.
	swing: number?,
	-- Round 116 CMB-02: true when the current hit event is a counter or broke
	-- the target's poise. Server-set flags for the feedback cues.
	counter: boolean?,
	poiseBroken: boolean?,
	-- Round 48: flat unit direction of the last dodge, and the flat unit bearing
	-- of the last enemy hit (from the Bearer toward the attacker).
	dodgeX: number?,
	dodgeZ: number?,
	hurtX: number?,
	hurtZ: number?,
	flareId: number?,
	fxX: number?,
	fxY: number?,
	fxZ: number?,
	-- Round 52: Even Span state. spanCount is standing Bearers on the span;
	-- spanShadows is 0 or 1 (lit second shadow); spanState is "none", "hold"
	-- or "credit" (the 1.5 s flicker before Toll); tollDue is the once-per-run
	-- credit; toll is the Marks taken off this member's clear reward.
	spanCount: number?,
	spanShadows: number?,
	spanState: string?,
	tollDue: boolean?,
	toll: number?,
	-- Round 122 GFT-01: server-owned Charge, Patron pick and gift state.
	charge: number?,
	patronPick: string?,
	giftId: string?,
	giftCost: number?,
	giftCooldown: number?,
	-- Server clock time when the gift cooldown ends; 0 when ready.
	giftCooldownUntil: number?,
	-- Lantern Ring zone, server clock end; 0 when no ring is up.
	ringId: number?,
	ringX: number?,
	ringY: number?,
	ringZ: number?,
	ringRadius: number?,
	ringEndsAt: number?,
	-- Round 123 GFT-01 part 2: server-owned state for every remaining gift.
	ultimateUsed: boolean?,
	markId: number?,
	markHits: number?,
	markX: number?,
	markY: number?,
	markZ: number?,
	compoundStacks: number?,
	compoundBonus: number?,
	decoyId: number?,
	decoyX: number?,
	decoyY: number?,
	decoyZ: number?,
	decoyEndsAt: number?,
	dustId: number?,
	dustX: number?,
	dustY: number?,
	dustZ: number?,
	dustRadius: number?,
	dustEndsAt: number?,
	repeatId: number?,
	repeatX: number?,
	repeatY: number?,
	repeatZ: number?,
	repeatDamage: number?,
	laneId: number?,
	laneX: number?,
	laneY: number?,
	laneZ: number?,
	laneDirX: number?,
	laneDirZ: number?,
	laneLength: number?,
	laneHalfWidth: number?,
	giftPassive: string?,
	castGiftId: string?,
}

local Net = {
	-- Client -> server requests (guarded on the server)
	RequestProfile = getRemote("RemoteFunction", Config.Remotes.RequestProfile) :: RemoteFunction,
	SetSetting = getRemote("RemoteFunction", Config.Remotes.SetSetting) :: RemoteFunction,
	-- Round 121 ST-01: client sends only the stat line name; server validates and spends.
	BuyStat = getRemote("RemoteFunction", Config.Remotes.BuyStat) :: RemoteFunction,
	-- Round 122 GFT-01: client sends only the Patron id; server validates and saves.
	PickPatron = getRemote("RemoteFunction", Config.Remotes.PickPatron) :: RemoteFunction,
	-- Round 125 WLD-01: client sends only the trial id; server validates and starts.
	HubStartTrial = getRemote("RemoteFunction", Config.Remotes.HubStartTrial) :: RemoteFunction,
	PatronPickChanged = getRemote("RemoteEvent", Config.Remotes.PatronPickChanged) :: RemoteEvent,
	-- Client -> server notification, no reply
	Ping = getRemote("RemoteEvent", Config.Remotes.Ping) :: RemoteEvent,
	-- Server -> client
	Pong = getRemote("RemoteEvent", Config.Remotes.Pong) :: RemoteEvent,
	ServerHello = getRemote("RemoteEvent", Config.Remotes.ServerHello) :: RemoteEvent,
	SessionNotice = getRemote("RemoteEvent", Config.Remotes.SessionNotice) :: RemoteEvent,
	SettingChanged = getRemote("RemoteEvent", Config.Remotes.SettingChanged) :: RemoteEvent,
	-- Opening cutscene handshake:
	--   client  -> server  CutsceneReady  "my side is listening, what should I do?"
	--   server  -> client  CutsceneStart  "you have not seen it yet, play it now"
	--   client  -> server  CutsceneDone   "it played to the end, save the flag"
	CutsceneReady = getRemote("RemoteEvent", Config.Remotes.CutsceneReady) :: RemoteEvent,
	CutsceneStart = getRemote("RemoteEvent", Config.Remotes.CutsceneStart) :: RemoteEvent,
	CutsceneDone = getRemote("RemoteEvent", Config.Remotes.CutsceneDone) :: RemoteEvent,
	-- Loading screen and menu flow:
	--   client -> server  BootDone  loading screen finished, real work is done
	--   server -> client  FlowState "Cutscene" or "Menu", plus a save snapshot
	--   client -> server  Continue  menu choice: resume or start the chapter
	--   server -> client  TrialStart Trial One handed over after the cutscene
	BootDone = getRemote("RemoteEvent", Config.Remotes.BootDone) :: RemoteEvent,
	FlowState = getRemote("RemoteEvent", Config.Remotes.FlowState) :: RemoteEvent,
	Continue = getRemote("RemoteFunction", Config.Remotes.Continue) :: RemoteFunction,
	TrialStart = getRemote("RemoteEvent", Config.Remotes.TrialStart) :: RemoteEvent,
	-- Trial One:
	--   client -> server  TrialAction(action: string, value: string?)  swing, flare, bandage, buy, patron, retry
	--   server -> client  TrialState(snapshot)  authoritative state, line and event id
	TrialAction = getRemote("RemoteEvent", Config.Remotes.TrialAction) :: RemoteEvent,
	TrialState = getRemote("RemoteEvent", Config.Remotes.TrialState) :: RemoteEvent,
	-- Round 113 NET-01: server -> client compact enemy rows { r = roomId, e = rows }.
	-- The server owns position, facing, state and clocks; the client only draws.
	TrialEnemyState = getRemote("RemoteEvent", Config.Remotes.TrialEnemyState) :: RemoteEvent,
}

return Net
