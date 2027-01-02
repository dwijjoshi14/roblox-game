--!strict
--[[
	Hub.luau (server/Trial)
	Shared types, room tables and span colours for the Trial server modules.
	Moved from Services/TrialService.luau. No behaviour here.
]]
local RateLimiter = require(script.Parent.Parent:WaitForChild("RateLimiter"))

export type EnemyState = "Walk" | "Windup" | "Stagger"

export type Enemy = {
	id: number,
	wave: number,
	-- Round 135: Trial Two run group id (1..4), nil for other waves.
	group: number?,
	kind: string,
	rig: any,
	look: any,
	pos: Vector3,
	hp: number,
	state: EnemyState,
	-- Round 113 NET-01: seconds in the current state; reset on every change.
	stateClock: number,
	-- Round 113 NET-01: flat unit facing sent to clients; server owns it.
	faceX: number,
	faceZ: number,
	windupLeft: number,
	-- Round 116 CMB-02: server clock time when the current Windup began. Counter
	-- timing reads this value only; the client never sends it.
	attackStartedAt: number,
	stunLeft: number,
	-- Round 116 CMB-02: server-owned poise pool, maximum, stagger time left and
	-- the data-table recovery time. staggerLeft > 0 means the Stagger state.
	poise: number,
	poiseMax: number,
	poiseRecovery: number,
	staggerLeft: number,
	attackCooldown: number,
	bob: number,
	hurtLeft: number,
	-- Round 105: seconds before this Soot can snuff another lit post.
	snuffLock: number?,
	-- Round 53: true on the wave 3 Trial Two Loam at SpanEdge (the Warden).
	warden: boolean,
	-- Round 122 GFT-01: true while inside a Lantern Ring (logs speed changes).
	giftSlowed: boolean?,
	-- Round 123 GFT-01 part 2: true while pulled to a False Light decoy.
	giftLured: boolean?,
}

export type GiftDust = {
	x: number,
	z: number,
	radius: number,
	slow: number,
	untilAt: number,
}

export type DyingEnemy = {
	rig: any,
	look: any,
	elapsed: number,
	seed: number,
}

export type Phase = "Idle" | "Active" | "Clear" | "Fail"

-- Round 48: one server driven straight move for a Bearer: a dodge step or a
-- knockback push, advanced on Heartbeat from the start to the target point.
export type Move = {
	kind: string,
	startedAt: number,
	duration: number,
	fromX: number,
	fromZ: number,
	toX: number,
	toZ: number,
}

export type SpawnItem = { kind: string, point: string, warden: boolean?, group: number? }

export type Trial = {
	player: Player,
	room: Room,
	trialId: string,
	def: any,
	phase: Phase,
	clearAt: number?,
	health: number,
	-- Round 121 ST-01: server-owned trial numbers from the bought stat levels.
	maxHealth: number,
	walkSpeed: number,
	dodgeCooldown: number,
	bandageTime: number,
	flares: number,
	hasHook: boolean,
	bonusBandages: number,
	lastSwing: number,
	-- Round 47: index of the last swing (1..3) and the swing that made the
	-- current event (sent to the client for the hitstop length and the pose).
	lastSwingIndex: number,
	swing: number,
	-- Round 115 CMB-01: server facing turn during the swing windup, and the one
	-- buffered swing press (fires when the current swing opens).
	swingTurnActive: boolean,
	swingTurnFromX: number,
	swingTurnFromZ: number,
	swingTurnToX: number,
	swingTurnToZ: number,
	swingBuffered: boolean,
	swingBufferedAt: number,
	-- Round 116 CMB-02: feedback flags for the current hit event (counter mark
	-- and whether the hit broke poise). The server owns both.
	counterHit: boolean,
	poiseBreak: boolean,
	line: string,
	eventId: number,
	event: string,
	paused: boolean,
	pausedAt: number,
	dirty: boolean,
	sentAt: number,
	patronDone: boolean,
	patronChosen: string,
	-- Round 18 reward aftermath: stage ("", "notice" or "patron"), whether the
	-- patron choice is made, which one, and the Marks it paid.
	aftermathStage: string,
	aftermathDone: boolean,
	aftermathChoice: string,
	aftermathGain: number,
	-- Round 27: close card reads the plain line when no fall was carried.
	aftermathPlain: boolean,
	hitId: number,
	hitX: number,
	hitY: number,
	hitZ: number,
	flareId: number,
	fxX: number,
	fxY: number,
	fxZ: number,
	closed: boolean,
	reward: number,
	-- Round 52: Even Span Toll taken off this member's clear reward (0 or 20).
	toll: number,
	spawn: CFrame,
	slot: number,
	-- Round 45: room clock when this member joined. Clear rewards only pay
	-- members who were present for the run, not last-second joiners.
	joinedAtElapsed: number,
	lastBandage: number,
	-- Round 48: dodge and hit response. dodgeStart is the last dodge start
	-- (cooldown and i-frames read from it), move is the active step or push,
	-- knockUsed/knockWindow/knockAt hold the shared knockback budget and
	-- hurtUntil is the recovery window that absorbs follow-up hits.
	dodgeStart: number,
	-- Round 130: dodges in a row and the winded timer for dodge fatigue.
	dodgeChain: number,
	dodgeWindedUntil: number,
	dodgeX: number,
	dodgeZ: number,
	-- Round 136: The Cut Line mark and cut flash in The Conductor phase 2/3.
	lineMarkUntil: number,
	lineMarkX: number,
	lineMarkY: number,
	lineMarkZ: number,
	lineMarkDirX: number,
	lineMarkDirZ: number,
	lineCutUntil: number,
	move: Move?,
	knockUsed: number,
	knockWindow: number,
	knockAt: number,
	hurtUntil: number,
	hurtX: number,
	hurtZ: number,
	-- Round 104: seconds spent in the dark on Trial Three (Cold grace).
	coldGrace: number,
	-- Round 112 SEC-01: server movement check. moveReady is false until room
	-- landing completes. The accepted point and short state grace are kept in
	-- flat world coordinates; moveRoot catches a respawned character.
	moveReady: boolean,
	moveSeeded: boolean,
	moveRoot: BasePart?,
	moveX: number,
	moveY: number,
	moveZ: number,
	moveAt: number,
	moveGraceUntil: number,
	moveGraceState: string,
	moveViolations: number,
	moveFirstAt: number,
	moveBlockedUntil: number,
	moveLastDistance: number,
	moveLastState: string,
	-- Round 122 GFT-01: server-owned Charge, Patron pick and Lantern Ring.
	charge: number,
	patronPick: string,
	equippedGift: string,
	giftCooldownUntil: number,
	giftRingUntil: number,
	giftRingX: number,
	giftRingY: number,
	giftRingZ: number,
	giftRingRadius: number,
	giftRingSlow: number,
	giftRingId: number,
	-- Round 123 GFT-01 part 2: server-owned effects for every remaining gift.
	giftUltimateUsed: boolean,
	giftMarkId: number,
	giftMarkHits: number,
	giftMarkX: number,
	giftMarkY: number,
	giftMarkZ: number,
	compoundSeconds: number,
	compoundStacks: number,
	compoundBonus: number,
	giftDecoyId: number,
	giftDecoyUntil: number,
	giftDecoyX: number,
	giftDecoyY: number,
	giftDecoyZ: number,
	giftDustId: number,
	giftDustUntil: number,
	giftDustX: number,
	giftDustY: number,
	giftDustZ: number,
	giftDustRadius: number,
	giftDustSlow: number,
	giftRepeatId: number,
	giftRepeatX: number,
	giftRepeatY: number,
	giftRepeatZ: number,
	giftRepeatDamage: number,
	giftLaneId: number,
	giftLaneX: number,
	giftLaneY: number,
	giftLaneZ: number,
	giftLaneDirX: number,
	giftLaneDirZ: number,
	giftLaneLength: number,
	giftLaneHalfWidth: number,
	ultPendingAt: number,
	giftPassive: string,
	giftCastId: string,
}

export type Room = {
	id: number,
	trialId: string,
	def: any,
	phase: Phase,
	-- Round 110: this room's own set at its fixed site.
	origin: CFrame,
	folderName: string,
	ready: boolean,
	members: { [Player]: Trial },
	elapsed: number,
	wave: number,
	nextWave: number,
	pending: { { SpawnItem } },
	spawned: { number },
	waveCleared: { boolean },
	-- Round 50: deck staging flags. gapOpen flips once at 85 s (span turns
	-- gold Neon), broken flips once at 150 s (span and near deck off, Bearers
	-- moved to the far deck, near enemies gone).
	gapOpen: boolean,
	broken: boolean,
	-- Round 51: Studio dev only. Seats filled by simulated allies so one client
	-- can prove 2 to 4 Bearer rooms. Always 0 in live play.
	extraSeats: number,
	-- Round 52: Even Span state. spanCount is standing Bearers on the span
	-- (real Bearers plus allySpan, Studio dev only); spanShadows is 0 or 1
	-- (lit second shadow); spanState is "none", "hold" or "credit" (the
	-- 1.5 s flicker before Toll); spanLit is the shadow; spanFlicker is the
	-- seconds left of the Neon flicker; spanEmpty is the seconds nobody stood
	-- on the span; tollDue is the once-per-run Toll credit; toll is the Marks
	-- the clear takes off each earning Bearer (0 or 20).
	allySpan: number,
	spanCount: number,
	spanShadows: number,
	spanState: string,
	spanLit: boolean,
	spanFlicker: number,
	spanEmpty: number,
	tollDue: boolean,
	toll: number,
	-- Round 53: the Warden core cut pays once per run. coreCutDone flips when
	-- a warden enemy dies and stays true for the rest of the room.
	coreCutDone: boolean,
	enemies: { Enemy },
	dying: { DyingEnemy },
	nextEnemyId: number,
	-- Round 113 NET-01: enemy packet cadence. enemyDirty forces a send on a
	-- state change; enemySentAt throttles normal sends to 10 Hz; enemySentAny
	-- remembers that a non-empty packet went out so one empty packet can clear.
	enemyDirty: boolean,
	enemySentAt: number,
	enemySentAny: boolean,
	paused: boolean,
	pausedAt: number,
	finalWarned: boolean,
	allStanding: boolean,
	spots: { [string]: boolean },
	-- Round 104: which of the four Wick Posts are lit (index matches the set).
	wickLit: { boolean },
	-- Round 105: true after the Night Bell halves the Hearth to 4 x 4.
	hearthHalf: boolean,
	-- Round 116 CMB-02: boss phase hook. When true, poise break never starts a
	-- stagger. Round 126 BOS-01 sets it while the Conductor is on the floor.
	bossPhase: boolean,
	-- Round 126 BOS-01: the Conductor server state for Trial Three, nil elsewhere.
	boss: any,
	bossDefeated: boolean,
	-- Round 106: Trial Two burning-platform run state.
	twoRework: boolean,
	runFireX: number,
	panelWarned: { boolean },
	panelDropped: { boolean },
	runGroups: { boolean },
	-- Round 135: server-owned exit gate state per run group.
	runGroupSpawned: { number },
	runGroupAlive: { number },
	runGroupCleared: { boolean },
	runGroupsCleared: number,
	runDoorOpen: boolean,
	-- Round 123 GFT-01 part 2: Dust Step zones, server-owned.
	giftDust: { GiftDust },
}

local Hub = {}

-- Round 126 BOS-01: the Conductor module publishes its server API here in
-- Boss.bind so sibling Trial modules can call it without requiring each other.
local bossApi: { [string]: any } = {}
Hub.bossApi = bossApi
Hub.trials = {} :: { [Player]: Trial }
Hub.rooms = {} :: { [number]: Room }
Hub.limitAction = RateLimiter.new(30, 1)

-- Round 50: deck staging colours. The span wears the deck dark until 85 s, then
-- turns the kiosk gold as Neon.
Hub.SPAN_GOLD = Color3.fromRGB(255, 200, 87)
-- Round 52: dim step of the 1.5 s Even Span flicker (Neon colour only).
Hub.SPAN_GOLD_DIM = Color3.fromRGB(150, 110, 45)

return Hub
