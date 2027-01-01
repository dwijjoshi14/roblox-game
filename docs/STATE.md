# MERIDIAN state (single source of truth)

Last updated: round 118, 2027-01-01.

## Build

- Repo BUILD: **118** (`src/shared/BuildInfo.luau`, `Number = 118`).
- Last live BUILD verified on a real join: **118**. Place `72188282576032`, universe `10795591317`, `persistedToCloud` true. Live stamp read BUILD 118 at 1280x901 and 1920x1080 (`~/Pictures/v118_stamp_both_sizes.png`).
- Previous live build: BUILD 117, commit `ddafc67`.

## Config flags (current state)

All values live in `src/shared/Config.luau`. Published builds ship with every build flag off.

| Flag | State | What it opens |
| --- | --- | --- |
| `Config.BuildLampFloor` | `false` | Trial Three: The Lamp Floor set and run. Studio only: dev hook `t3 on` / `t3 off` sets the `ServerScriptService` attribute `MeridianTrialThree`. |
| `Config.BuildTrialTwoRework` | `false` | Trial Two burning-platform rework. Studio only: `t2 on` / `t2 off` sets the attribute `MeridianTrialTwoRun`; `t2fx on` / `t2fx off` turns the fire look and roar off and on for the phone A/B test. |
| `Config.HoverReadout` | `false` | One `[HOVER]` menu line per second for pointer and button layout checks. |
| `Config.Cutscene.Enabled` | `true` | The opening cutscene. Mandatory, plays once per player, ever. |

Player settings defaults (`src/shared/Settings.luau`, not build flags): MusicVolume 0.6, SfxVolume 0.8, ReduceMotion false, CameraKick true, ShowHud true, EffectsQuality auto (resolves to medium on a phone and high on a computer). The loadout settings key is `P`; trial keyboard bindings live in `src/shared/InputMap.luau`, not Config.

## Locked names

- Game: **MERIDIAN**. Serial **NOCTURNE**. Tagline **HARBOR LINE · 21:07**. Station **MARLOW STREET**. City **Brinewick**. **Pier Nine**. **Frequency 9**.
- Roles and systems: **Watchers**, **Bearers**, **Patrons**, **The Signal**, the line, the glass, **Marks**, **Gifts**, **The Ledger**, **Kiosk**, FLARE, PACK, READ WINDOW.
- Enemies: **Silt**, **Loam**, **Moth**, **Warden**, **Soot**.
- Trials: **Trial One: Next Stop**. **Trial Two: The Long Platform** (legacy). Trial Two rework plan: **The Burning Platform**. **Trial Three: The Lamp Floor**. Trial Three parts: Hearth, the Cold, Wick Post, Wick Ring, Snuff, Night Bell, The Flood, Floor Gates. Wave names: FIRST DARK, THE COLD, THE NIGHT BELL, THE FLOOD.
- Copy rule (DEC-01): shipped copy uses only Meridian's own words. No Fourth Wall, Constellation, Star Stream, dokkaebi, Omniscient or Reader. One copy table: `src/shared/TextData.luau`.

## Locked timings and numbers

- **Trial One: Next Stop**: 1:30 clock (90 s), warning 20 s; purse 120 + 25 team bonus; starting purse 40; 3 flares (stun 3 s); Tin Bandage 20 Marks (heals 30); Iron Baton 60 Marks (15 damage); Silt hit 9; Moth health 30 (round 114; 3 plain baton/hook hits, 2 Iron Baton hits); 3 Patrons.
- **Trial Two: The Long Platform (legacy)**: 4:30 clock (270 s), warning 30 s; waves at 20, 85, 150 and 215 s; Even Span opens at 85 s, deck breaks at 150 s, toll 20 Marks; purse 200 + 40 team bonus; starting purse 60; alive cap 8; 9 Silt and 6 Loam solo.
- **Trial Two rework (flag off)**: fire speed 5.5 studs/s, grace 1.5 s, panel lead 1.5 s, 8 panels x 7 studs, run 54 studs (x -26 to 28), fire start x -31, catch margin 0.8, alive cap 6, health 100, purse 200 + 40, 8 Silt + 4 Loam in 4 groups, up to 4 Bearers. Fire look: light range 18, brightness 2.4, RGB 255,124,42; smoke rate 14; ember rate 16; melt strip 0.55 x 0.08 at 0.9 ahead.
- **Trial Three: The Lamp Floor (flag off)**: 5:00 clock (300 s); waves at 20, 95, 170 and 235 s; Night Bell at 170 s; final warning and spawn stop at 270 s; clear at 300 s; purse 280 + 50 team bonus; alive cap 6; 21 solo enemies (9 Silt, 6 Soot, 6 Loam); Cold grace 3 s, then 4 health/s; Hearth 8x8 (radius 4) shrinks to 4x4 (radius 2); Wick Ring radius 1.7; lit post pool radius 7.
- **Loading and save**: MinLoadingSeconds 1.2 s; loading line typing 0.045 s per character, line gap 0.25 s, third line gap 1.0 s; autosave 120 s; hub autosave 60 s; session lock 180 s; DataStore version 5 (schema v5, `trials[id] = {clears,best,patron}`, `gifts`, `records`, `pages`).
- **Stamp**: `BuildInfo.Stamp = "BUILD {Number}"`; the menu reads it from `BuildInfo` only.

## Approved roadmap

The five approved roadmap documents live unchanged in `docs/roadmap/`:

- `docs/roadmap/FREEBUFF_MASTER_ROADMAP.md` (master and authority)
- `docs/roadmap/IMPLEMENTATION_ROADMAP.md` (task list per task)
- `docs/roadmap/GAME_VISION_AND_ART_BIBLE.md`
- `docs/roadmap/VFX_AND_ANIMATION_BLUEPRINT.md`
- `docs/roadmap/UI_UX_DESIGN.md`

Approved task order: DOC-01, DEC-01 (done), ARC-01, ARC-02, DAT-01, SEC-01 (done), NET-01 (done), BAL-01 (done), CMB-01 (done), CMB-02 (done), INP-01 (done), UI-01, VFX-01, TRL-02, ST-01, GFT-01, AUD-01, WLD-01, BOS-01, QA-01.

## Room placement (ARC-02, round 110)

- Hub stays at the world origin `{0, 0, 0}`. Each trial room gets its own set at a fixed site from `src/shared/TrialRoomSites.luau`: slot 1 `{-6000, 0, 0}`, slot 2 `{6000, 0, 0}`; `SiteDistance = 12000`, `MAX_ROOMS = 2`. No two room sets stream together.
- Set folder name is `TrialRoom_<roomId>`. The server builds a room's set when the room starts (`src/server/Trial/SetPool.luau`) and destroys it when the room empties; the snapshot carries `roomId` so the client finds its own set. Hub stays at origin; every room returns there on exit.
- A third start request is refused with `TextData.Trial.Lines.Busy` ("Every room is live. Wait for one to clear.") and the menu opens again. Before the teleport the server asks streaming for the destination site, waits for the character and room parts, and checks the landing is inside the room bounds before the countdown starts.
- Save and snapshot paths are unchanged: room score, wave and clear still go through the same server modules (`Snapshot`, `Waves`, `Combat`, `Rooms`, `Patrons`, `DevCommands`).

## Hard rules (from the approved roadmap)

- The server owns damage and rewards. The client sends intent only; the server validates and decides.
- Ceilings per part set: **450 parts, 12 lights, 8 emitters, 14 beams**.
- Phone frame time: **p95 under 18 ms** at 568 wide.
- **No personal data in the repo**: no real names, emails, addresses, phone numbers, tokens or keys.
- No borrowed franchise names in shipped copy (DEC-01).
- Every round takes one roadmap task, keeps `scripts/check.sh` green, writes one changelog entry, bumps BUILD and commits small.

## Open items that wait on Dwij

- **Asset uploads**: optional `assets/audio/trial_fire_roar_loop.ogg` (new audio id replaces the looped street-fire clip in `AudioData.Trial_Fire_Roar` and removes the roar loop seam). Menu texture slots in `MenuData.Menu.Textures` (WindowGrid, Glow, Ring, RainStreak) are empty until the files in `assets/menu/` are uploaded and their ids are pasted into `src/shared/MenuData.luau`.
- **Stray places to delete**: the Studio Publish Experience list for MERIDIAN still shows extra places (`redzsz_14's Place: 12312026_1` and two `Untitled Experience` entries). Delete them from the Creator Dashboard.
- **Real phone run**: phone p95 is measured only in the Studio device emulator (Small phone 568x320). Last valid A/B, round 107 at 568 wide: fire ON mean p95 18.02 ms, fire OFF 18.18 ms, worst frame 19.65 ms ON. Run the live game on a real phone.
- **Public release**: the game is private and unrated. Public release needs Dwij's go and his audience and rating answers.

## Next roadmap task

Next: VFX-01.

## Save schema v5 (DAT-01, round 111)

- `Config.DataStoreVersion = 5`. `src/shared/Progress.luau` holds the v5 shape: `version`, flat fields the game reads today, `trials` keyed by `trial-one`, `trial-two`, `trial-three` with `{ clears, best, patron }`, `gifts`, `records = { patronCarried, lastResult }`, and `pages`. Unknown fields on the profile and inside progress are copied through sanitize and migration.
- `src/shared/Migrations.luau` migrates every shipped shape in order: v1 profile (no cutscene, no progress), v2 (cutsceneSeen), v3 (progress checkpoint; early and Trial One/Two field growth), v4 (Trial Three fields, plus the old shorthand readout keys `trialOne`, `t2clears`, `t2best`, `signal`), then v5. Literal old shapes live in `tests/progress.spec.luau`.
- Corrupt or partial payloads load as defaults, keep the raw payload under `User_<id>_backup`, and log one line with the reason. Missing fields migrate with defaults; a real save is never wiped for a missing field. The load line `[Save] source=... error=...` format is unchanged.
- Lock rule: a blocked lock retries in the background (`DataService._retryBlocked`), reloads the stored profile before writing, merges in-session progress, then saves. A failed write keeps the lock and retries (`_retryPending`) instead of releasing it; the lock is only released after a successful save or when the TTL ends.
- Saves happen on trial clear, trial fail, kiosk purchase and leaving; `DataService.touch` never writes. A persistent session-only warning banner is shown through `Net.SessionNotice` while the session is blocked, memory-only or a save is retrying.
- Marks cap stays 999: the HUD, hub board and old saves are built around three digits. Review note for DAT-01; no economy change.
- Round 111 Studio proof (cloud-linked `Place_r111.rbxlx`): first load line `[Save] source=DataStore marks=700 cleared=4 ... error=none`; Trial One clear saved to `marks=870 clears=5`; stop and restart Play read `[Save] source=DataStore marks=870 cleared=5 ... error=none` and menu `SAVE: 870 marks, cleared 5  //  DataStore` (`~/Pictures/v111_studio_menu.png`, `~/Pictures/v111_studio_rejoin_menu.png`). Live BUILD 111 stamp read at both sizes (`~/Pictures/v111_stamp_both_sizes.png`).
- Round 110 weak-spot check: Trial Two opened in `TrialRoom_1` at `-6000` and returned to `Menu` after clear; Trial Three opened in `TrialRoom_2` with the Studio flag. The fail return path was not separately driven.

## Server movement check (SEC-01, round 112)

- `src/server/Trial/MoveCheck.luau` runs once per tick on active, unpaused, ready trial rooms only, through `room.members` (never the whole server player list). It compares flat X/Z displacement with the last accepted point so normal jumps stay legal.
- Budgets: walk/run 24 studs/s (`Anim.Player.Run.Speed`), dodge 33.33 (walk + 8 / 0.24), knockback 28.57 (walk + 4 / 0.14); tolerance 1.15 plus pad 0.25 studs, elapsed clamped to 0.5 s, knockback allowance floored at 4.25 studs for short ticks. Grace: dodge 0.74 s, knockback 0.54 s, teleport/entry 1.0 s.
- Server teleports reset the accepted point through `forgiveMove` (room entry and landing, respawn, bounds reset, hub return, Trial Two break). `moveReady` stays false until landing completes.
- A violation snaps back to the last accepted point and zeroes velocity. Three violations within 2.0 s block swings and dodges for 3.0 s and log one line `[MoveCheck] blocked player=<name> distance=<%.2f> state=<state>`. Never kicks.
- Measured cost in Studio server (fake 4-member room, 50,000 room checks / 200,000 member checks): 0.172289 s total, **3.446 µs per 4-player room tick**, **0.861 µs per player per tick**. No new parts; no allocation on the legal path.
- Spec: `tests/movecheck.spec.luau` covers legal run distance, illegal 6.5-stud tick with snap and count, legal dodge, legal knockback, server teleport across sites, three-violation block and single log line, and wiring. `scripts/check.sh` exit 0; `tests/trial.spec.luau` pins BUILD 112.
- Studio proof: BUILD 112 published to place `72188282576032` with `persistedToCloud: true`; cloud Linked Play menu read `SAVE: 999 marks, cleared 5 // DataStore` and `BUILD 112` (`~/Pictures/v112_studio_menu.png`). A legal-speed bot cleared Trial One (61 swings, 27 dodges, 3 flares, 81 hp left) with zero `[MoveCheck]` warnings. A scripted client `root.CFrame + 20` test snapped back, logged exactly one line `[MoveCheck] blocked player=redzsz_14 distance=10.26 state=walk`, refused Swing and Dodge during the 3 s block, accepted them after expiry, and did not kick the player.
- Live join stamp read BUILD 112 at 1280x901 and 1920x1080 (`~/Pictures/v112_stamp_both_sizes.png`).
- Weakest thing a player would notice: a hard rubber-band snap and a 3 s swing/dodge lock with no on-screen message after a severe lag spike.

## Enemy net (NET-01, round 113)

- `src/shared/EnemyNet.luau` defines the flat 9-number enemy row `[id, x, y, z, facingX, facingZ, stateCode, animClock, stateClock]` (Walk 1, Windup 2), 10 Hz cadence, 0.25 s extrapolation cap, 1.35x speed slack, 0.14 s state blend and `approach` easing. `tests/enemynet.spec.luau` covers interpolation, clocks, blend, dropped rows and jump rejection.
- Server `EnemyBrain` owns root position, flat facing, state, animation bob clock and state clock. It no longer runs the per-tick pose functions and writes no rig part properties after spawn. `broadcastEnemies` sends one packet `{ r = roomId, e = rows }` through `Net.TrialEnemyState` to room members at 10 Hz, or immediately on `enemyDirty` (state change) and from `Combat.fireFlare`. Death keeps only the rig reference until `DeathSeconds + DYING_GRACE` (0.5 s), then destroys it; the client draws collapse and scatter.
- Client `TrialEnemyAnim` keeps one Motion per rig and interpolates from the displayed pose to each row over 0.1 s; late state changes blend rather than snap, dropped rows extrapolate briefly, large jumps are rejected and movement is capped at 1.35x walk speed. Legs, arms and body bob are posed locally on the server animation clock; lantern glow, eye flicker and Moth wing flutter stay client side. Warden look scaling is applied on the client. On Kill, the client scatters at once, except the Warden reels for 0.34 s first. Hit detection, damage, stagger, death and rewards stay server-side in `Combat`; there is no client hit test.
- Cost: before replicated pose property writes/enemy/s were Silt 200 walk / 220 windup, Loam 250/280, Moth 160/180, with 0 remote calls; after they are 0 rig property writes after spawn and 10 rows/enemy/s (remote calls/enemy/s: 10 solo, 2.5 in a 4-enemy room). Before server pose cost was Silt 0.1825, Loam 0.1802, Moth 0.1082 ms/enemy/s at 10 Hz; after full broadcast is 0.1232 ms/enemy/s solo, 0.0435 in a 4-enemy room and 0.0385 in a 7-enemy room (pack 0.417 us/row; sends 12.32/17.40/26.92 us). Client draw pass measured 0.2218 ms/frame with 0 enemies, 1.1371 with 4 and 1.7797 with 7: about 0.23 ms/enemy/frame. Measured packet gaps: 0.1109 s average / 0.1461 s max (Trial One) and 0.1113 / 0.1507 (Trial Two); JSON row size about 135 bytes/enemy.
- Studio proof: Trial One waves 1 and 3 observed walking Silt (travel 39.14 studs, leg 0.1732, arm 0.2610, bob 0.3650), Moth in air (body Y 1.760-2.286, wing flutter 0.0002-0.0005 local), Loam heavy step (travel 11.86, leg 0.1450, arm 0.3058, bob 0.6317). Trial Two wave 3 Warden showed 1.15x body size (2.64 x 1.32 x 1.90), rose and walked about 5.6 studs with leg 0.1485 / arm 0.3134. Normal Swing remote hits and kills still landed through `Combat`; the Warden core cut fired, the 0.34 s stagger and scatter played, and the flare grant rose 3 -> 4.
- Published BUILD 113 to place `72188282576032` with `persistedToCloud: true`; live join stamp read BUILD 113 at 1280x901 and 1920x1080 (`~/Pictures/v113_stamp_both_sizes.png`).
- Weakest thing a player would notice: on a bad connection a windup tell can arrive up to one 0.1 s send late and blends over 0.14 s, so a strike can look slightly quicker than in round 112.

## Balance model (BAL-01, round 114)

- `tests/trial/balance_model.luau` is the deterministic seeded Trial One model (0.1 s ticks, 1,000 solo runs per profile, 400 four-Bearer runs per room profile). It reads real inputs from `TrialData`/`TrialLogic` and now runs the real dodge rules (`TrialLogic.canDodge`, `dodgeBusy`, `dodgeInvulnerable`, `dodgeTravel`, `boundsRoom`): one dodge attempt per windup, best open lane, 0.24 s travel, i-frames 0.03-0.20 s, 0.18 s recovery, 0.90 s cooldown, 8 stud step, 1.2 stud edge margin. It also counts dodges and grazes. Solo profiles are Cautious, Average (FirstTimer) and Bold; Careless, Weak and Good remain.
- One game knob changed: `TrialData.Moth.Health` 20 -> 30 (Moth damage 8, windup 0.5 s, cooldown 1.6 s, speed 11 and range 3.0 unchanged). Moth now takes 3 plain baton hits (10 / 10 / 20), 3 Hook hits and 2 Iron Baton hits. Trial One stays at 90 s, clear payout stays 120 + 25 team bonus; Trial Two, Trial Three, save fields and room logic unchanged.
- Model numbers: old repo model (no dodge) 59.3% -> extended model at Moth 20 73.1% (cautious 99.7%, bold 71.8%) -> final at Moth 30 **51.1%** average, cautious 98.1%, bold 43.7%, careless 1.3%. Four weak 100% room clear / 97.0% all standing / health 55.7; four good 100% / 100% / hits 1.02 / health 90.1. First-timer: health on clear 29.8, 15.45 hits, 3.59 dodges, 0.75 grazes, 489 fails (453 in wave 4; Loam 247, Moth 76, Silt 166).
- `tests/balance.spec.luau` prints `SOLO_FIRST_TIMER_CLEAR_RATE 0.511 (51.1%)`, the cautious/average/bold spread and the model-inputs line, and asserts 45-55% (fails outside), plus the wave/clock/dodge/wave-list/search-spot checks and existing bands. `tests/trial/one_core.luau` pins Moth 30 health and 3 baton / 3 hook / 2 Iron hits; `tests/trial.spec.luau` pins BUILD 114. `scripts/check.sh` exit 0.
- Assumption warning: an average first-timer who never dodges drops to 35.7%, never flares 25.5%, never bandages 5.3%, never dodges or flares 15.2%. Profile skill values (whiff 16%, dodge 10% of visible tells at 0.2 s lead, heal at 55) are model estimates.
- Studio proof: bot played Trial One on `build/Place_r114.rbxlx` with the plain baton and reached TRIAL FAILED at 67.7 s (44 swings, 17 dodges, 3 flares, 10 bandage requests, 19 hits, hp 1), with zero `[MoveCheck]` warnings. Running place read `BUILD 114 MothHealth 30 ... Clock 90 Purse 120 TeamBonus 25`.
- Published BUILD 114 to place `72188282576032` with `persistedToCloud: true`; live join stamp read BUILD 114 at 1280x901 and 1920x1080 (`~/Pictures/v114_stamp_both_sizes.png`). Changelog: `docs/design/bugfix-log-round114.md`.
- Weakest thing a player would notice: without the Hook or Iron Baton, a Moth takes a third baton swing, so it feels tankier during early fights.
- Round 114 model trust note (carried for a later balance round): the least trusted part is the high-dodge payoff; cautious clears 98.1% vs average 51.1%, so the model is probably too kind to a player who dodges often (dodge timing, i-frame grazing, enemy re-targeting after a dodge). Do not redo balance in round 115.

## Baton chain: facing, buffer, dodge cancel (CMB-01, round 115)

- `TrialData.Baton`: `FacingArc = 140`, `FacingArcHeavy = 180`, `BufferWindow = 0.15`. Chain timings stay 0.6 / 0.6 / 1.1 s, reach 6 / 6 / 7.5, swing 3 double damage, plain baton 10 (Iron 15, Hook 13), dodge numbers unchanged (8 studs, 0.24 s travel, 0.03–0.20 s i-frames, 0.18 s recovery, 0.90 s cooldown).
- Frame windows from swing start: Hit 1 active **0.00–0.18** / recovery **0.18–0.50** / next open **0.60**; Hit 2 active **0.00–0.15** / recovery **0.15–0.37** / next open **0.60**; Hit 3 active **0.00–0.30** / recovery **0.30–0.80** / next open **1.10**.
- Facing: server picks the nearest enemy in reach and within 140° of flat look (180° on hit 3), fixes that target at swing start and turns the root CFrame smoothly over the windup (0.10 / 0.08 / 0.18 s, shortest angle, clamped 0..1, no snap or overshoot). No enemy in arc: no hit, facing unchanged. `advanceSwingTurns` on Heartbeat.
- Buffer: one slot; accepted in recovery or the last 0.15 s before next open: Hit 1 0.18–0.60; Hit 2 0.15–0.37 and 0.45–0.60; Hit 3 0.30–0.80 and 0.95–1.10. Fires at 0.60 / 0.60 / 1.10; drops 0.15 s after that opening frame (0.75 / 0.75 / 1.25) if it cannot start. Extra presses do not queue or refresh. `advanceSwings` on Heartbeat; pause clears it; client `TrialController` mirrors it.
- Dodge cancel: dodge refused in active hit frames, accepted from 0.18 / 0.15 / 0.30 onward (recovery and tail; also normal cooldown rules). Damage stays (applied at swing start); cancel clears swing turn and buffer; dodge keeps own cooldown/i-frames.
- Specs: `tests/combat.spec.luau` wired into `scripts/check.sh` (130° hit, 200° miss, 160° hit-3, smooth shortest turn, buffer windows, one-slot and expiry, mash timing 0.6/0.6/1.1/0.6, recovery vs active dodge, unchanged numbers, source wiring). `scripts/check.sh` exit 0.
- Studio proof on `build/Place_r115.rbxlx`: Trial One swing lined up 130.0° at 4.03 studs landed `Hit(1)` and server root yaw turned behind the shoulder through intermediate values -64.1° → -167.2° → -172.0° → -177.0° → -179.4°; 47 mashed `Swing` actions in 2.75 s produced 4 swing starts at 0.048, 0.648, 1.265, 2.415 s (intervals 0.600, 0.617, 1.150 s, all ≥ 0.6/0.6/1.1); recovery dodge at +0.250 s after a hit was accepted and moved the root 8.5 studs, active-frame dodge at +0.06 s was rejected (no `Dodge` event, 0.18 studs drift) while the hit landed. Zero `[MoveCheck]` warnings.
- Published BUILD 115 to place `72188282576032` with `persistedToCloud: true`; live join stamp read BUILD 115 at 1280x901 and 1920x1080 (`~/Pictures/v115_stamp_both_sizes.png`). Changelog: `docs/design/bugfix-log-round115.md`.
- Weakest thing a player would notice: a dodge pressed during the 0.15–0.30 s active hit frames does nothing and gives no refused feedback.

## Counter and enemy poise (CMB-02, round 116)

- `TrialData.Counter`: `Window = 0.2`, `Slack = 0.1` (server accepts 0 to 0.3 s after the target's own Windup start, `enemy.attackStartedAt`, and only while the target is in Windup), `DamageMultiplier = 1.02` (baton 10 -> 10.2, swing 3 20 -> 20.4, Hook 13 -> 13.3, one decimal). 1.02 is deliberate: higher values cross the Hook + Loam 40-health two-hit breakpoint and push the first-timer model above 55%. Counter hits send `Counter`; the client shows the gold `CounterMark` ring through `TrialEffects` and a gold `10.2!` damage number, separate from a normal hit.
- `TrialData.Baton.PoiseDamage = 2`. Poise table (value / recovery / baton hits to break): **Moth 3 / 0.20 s / 2**, **Silt 4 / 0.25 s / 2**, **Loam 6 / 0.30 s / 3**, **Warden 8 / 0.40 s / 4**. Strict ordering Moth < Silt < Loam < Warden; Silt and Moth are easy, Loam heavy, Warden hardest. Break enters server `Stagger`, cancels the current Windup (`windupLeft = 0`, `attackStartedAt = -10`), and refills poise when the recovery ends. A future `bossPhase` refuses a stagger; flare stun clears any poise stagger and refills poise so the timers never double up; the Warden kill reel keeps `staggerT` and poise uses a separate `poiseStaggerMix`, cleared on Kill.
- Client `EnemyNet.STATE_STAGGER = 3` is carried in the 10 Hz rows; `TrialEnemyAnim` applies a short body dip (about 0.28 studs, Loam 0.38), slight forward lean, walk/stride pause and suppressed strike lunge from the server Stagger row, then fades back to walking.
- Feedback uses existing uploaded ids only: `Counter = "CUT_SFX_Crack"` (**123733201769741**) and `PoiseBreak = "CUT_SFX_Power_Down"` (**82378711064466**). Snapshot flags `counter` and `poiseBroken`; hit event priority Kill (with flags) > Counter > PoiseBreak > Hit; both cues layer if both flags are present.
- Specs: `tests/round116.spec.luau` wired into `scripts/check.sh` (0.1 s counters, 0.45 s does not, one-decimal counter damage, poise drains/breaks at 2/2/3/4 hits per type, attack in progress cancelled, poise refill after recovery, flare and poise stagger do not double up, boss-phase guard, Warden kill reel separation, cue and wiring checks). `lune run tests/balance.spec.luau` prints `SOLO_FIRST_TIMER_CLEAR_RATE 0.546 (54.6%)` (cautious 98.3%, bold 52.1%, careless 2.6%; four weak 100% / 97.8% / health 57.3; four good 100% / 100% / hits 1.02 / health 90.1). `scripts/check.sh` exit 0.
- Studio proof on `build/Place_r116.rbxlx`: Trial One counter hit on Moth id 0 (Windup at 739.57, swing at 739.67, server `Counter` hitId 0 swing 1 health 100 at 739.73); client `CounterMark` visible from 739.74 for about 0.2 s and gold damage label `10.2!`; poise break on Moth id 8 changed server state 2 Windup -> 3 Stagger -> 1 Walk (1292.66 -> 1292.74 -> 1292.88, counter+poise flags) and cancelled that swing; separate Moth id 0 `PoiseBreak` showed Body Y dip 2.09 -> 1.86 -> recovery 2.18 and fixed row x/z through the stagger. Zero `[MoveCheck]` warnings. Note: Studio viewport camera was reset to Custom in-session because the earlier menu/cutscene left it Scriptable; no source change.
- Published BUILD 116 to place `72188282576032` with `persistedToCloud: true` (`universeId 10795591317`); live join stamp read BUILD 116 at 1280x901 and 1920x1080 (`~/Pictures/v116_stamp_both_sizes.png`). Changelog: `docs/design/bugfix-log-round116.md`.
- Weakest thing a player would notice: when a counter hit also breaks poise, the heavy counter hitstop holds the enemy pose through most of the short Moth stagger, so the body dip is partly hidden; the swing is still cancelled and the PoiseBreak cue still plays.

## Input map, gamepad and glyphs (INP-01, round 117)

- One shared table `src/shared/InputMap.luau` owns every action, keyboard/mouse key, gamepad button, touch control, glyph and hint line. `src/shared/InputGlyphs.luau` is the pure device tracker. Touch code (`src/client/Trial/Hud/Touch.luau`) was not edited.

| Action | Keyboard / mouse | Gamepad | Touch (unchanged) |
| --- | --- | --- | --- |
| Move | W A S D | Left stick (`Thumbstick1`) | Move pad (`MovePad`) |
| Look | Mouse movement | Right stick (`Thumbstick2`) | Touch drag (`LookDrag`) |
| Swing | LMB / F | X (`ButtonX`) | Strike button (`StrikeButton`) |
| Dodge | Q | B (`ButtonB`) | Dodge button (`DodgeButton`) |
| Flare | G | Y (`ButtonY`) | Flare button (`FlareButton`) |
| Pack | **C** | A (`ButtonA`) | Pack button (`PackButton`) |
| Search | E | L1 (`ButtonL1`) | Search button (`SearchButton`) |
| Bandage | B | R1 (`ButtonR1`) | Bandage button (`BandageButton`) |
| Kiosk | K | L2 (`ButtonL2`) | Kiosk button (`KioskButton`) |
| Talk / Terms | T | R2 (`ButtonR2`) | Read window (`ReadButton`) |
| Menu / pause | Settings P stays Settings (not a trial action) | START (`ButtonStart`) | Pause button (`PauseButton`) |

- **Key clash:** Settings keeps **P**; Pack moved from P to **C**. `I` was tried first but Roblox's own UI consumes `I` and `O` (Studio delivers `InputBegan` with `gameProcessed = true`). No key appears twice. Shared UI map: D-pad up/down/left/right, A confirm, B back, START menu; HUD modals draw a focus ring and press the existing buttons. Gamepad button dispatch sits before the `gameProcessed` guard because Roblox marks `ButtonA` and sometimes `ButtonStart` processed for its own navigation.
- **Hints:** keyboard `LMB/F Swing Q Dodge G Flare B Bandage E Search C Pack K Kiosk T Terms` (69 chars); gamepad `X Swing  B Dodge  Y Flare  A Pack  L1 Search  R1 Bandage  L2 Kiosk  R2 Terms  START Menu`; touch `STICK Move  DRAG Look  TAP Buttons` (no key prompt; hint label hidden on touch).
- **Device glyphs:** `InputGlyphs` deadzone 0.3, mouse threshold 12 px (strong 24 px), grace 0.4 s, strong threshold 0.7. Keyboard/mouse, gamepad buttons/sticks and touch events feed the tracker; `View:setInputDevice` / `setGlyphs` update the hint live. Resting stick drift and small mouse twitches do not flip it.
- **Movement and touch:** stick movement goes through the same camera-relative `humanoid:Move(direction, false)` path as WASD; `MoveRule.stickVector` deadzone 0.18 clamps magnitude to 1. `tests/round117.spec.luau` runs legal full-diagonal and half-stick movement through the real server `MoveCheck` module with zero violations and no snap; an over-speed step is still caught. Touch input is unchanged and a touch player never sees a key prompt.
- **Round 116 carry-overs:** counter no longer forces the heavy hitstop; light hits and counters use 0.06 s (swing 3 0.10 s, kill 0.14 s), shorter than the 0.20 s Moth poise stagger, so the body dip is not held over. Counter multiplier stays **1.02**: 1.03/1.04 pushed the solo first-timer clear rate to 55.5% (outside 45-55); at 1.02 the model reads **54.6%**. Multiplier raise not folded, by design.
- **Specs:** `tests/round117.spec.luau` wired into `scripts/check.sh` (unique actions, gamepad binding for every action, face X/B/Y/A, shoulders L1/R1, L2/R2/START, sticks, UI nav, Pack C / Settings P / I and O not used, hints no duplicate key and no P Pack, glyph switcher deadzone/twitch/grace/strong/touch, legal stick MoveCheck vs over-speed, one-map wiring, touch file untouched, counter hitstop and 1.02 checks). `bash scripts/check.sh` **exit 0, ALL CHECKS PASSED**.
- **Studio proof on `build/Place_r117.rbxlx`:** initial hint keyboard line; gamepad X switched hint live to gamepad line at t=327.33; right stick (Thumbstick2 1.00,0.00) camera `-0.000,-0.259,-0.966 -> 0.896,-0.259,0.362`; left stick moved root `-6010.26,3.22,0.00 -> -6002.19,3.22,3.87`, server room `seats=1 members=1 wave=1`, zero `[MoveCheck]` console lines. Pack A opened/closed inventory (`panel=true btn=CLOSE` -> `panel=false btn=PACK`); B Dodge, Y Flare, L1 Search, R1 Bandage, L2 Kiosk (`Modal:true Focus:true`, B closed), R2 Talk (`READ WINDOW -> FOLD WINDOW`), START pause (`Modal:true Focus:true`) and B resume (`Modal:false Focus:false`). After closing the Controller Emulator widget, Studio keyboard input `C` (`Keyboard C gp=false`) switched hint to keyboard and opened Pack (`panel=true btn=CLOSE`), second C closed it; gamepad X switched hint back to gamepad at t=343.31. Hints log keyboard -> gamepad -> keyboard -> gamepad. Session-only Studio workaround: the viewport camera was left `Scriptable` by the menu/cutscene flow and the MCP runner restores CameraType after each call, so a temporary client loop kept it `Custom` for the right-stick test; no source change.
- **Publish and live stamp:** published BUILD 117 to place `72188282576032` (`universeId 10795591317`, `persistedToCloud: true`); live join read **BUILD 117** at 1280x901 and 1920x1080 (`~/Pictures/v117_stamp_both_sizes.png`). Changelog: `docs/design/bugfix-log-round117.md`. Physical gamepad hardware was not tested; Studio Controller Emulator (Generic Gamepad) was used.
- Weakest thing a player would notice: the gamepad hint lists every button but never labels the left and right sticks, so a new controller player has to discover move and look on their own.

## Signal kit and new trial HUD (UI-01, round 118)

- One interface kit `src/client/UI/UIKit.luau` with one set of scales in `src/shared/Theme.luau` and pure rules in `src/shared/SignalRules.luau`: card, panel, bar, pipRow, button, tag, bigNumber, caption, softEdgeFade, ring, icon, segmented, label, chip, toggle, slider, progress. One corner radius scale, one 4 px spacing scale, one 1.5 px stroke width, one shadow helper and one type scale; no asset ids or textures added. Locked palette only: Gold `FFC857`, Cold `7FB8FF`, Night `05080F`, Enamel `0F384C`, Danger `FF3B4E`; `tests/round118.spec.luau` rejects any colour outside it in the kit and HUD.
- Health: plain bar replaced by a diamond badge with the health number inside, a thin segmented rim that drains cold blue to red, a faint cold glow, and a diamond pip row under it (five flare slots then one bandage slot). Low health turns the diamond/number/rim red and raises the glow without a full-screen flash. Desktop badge is scaled 0.92 with the READ row 8 px lower so the pips read clear of it.
- Touch: keeper buttons are dark round discs in the lower-right thumb arc, icon only on phone, Gold only when ready, dim with a fill-back cooldown ring while cooling. Disc diameters swing 88, dodge 56, flare 52, pack 46, search 44, bandage 42; hit rects stay at least 44 px and all six sit inside 568 x 320. Portrait SEARCH moved beside FLARE, clear of the move pad. Clock is the largest number outside the health badge; Marks is a quiet line near PACK.
- Announcement: `src/client/UI/SignalCard.luau` shows trial name, clock and the existing Signal line `The Signal is still listening.` in a compact kit card at y 112 above the arrival wash: 0.30 s card reveal, 0.55 s gold rule draw, 1.15 s hold, 0.20 s settle = 2.2 s; any input dismisses it early; existing message cue only, no new lore.
- Hub HUD (`src/client/Controllers/UIController.luau`) and outside-trial Settings/Ledger panels (`src/client/Menu/MenuPanels.luau`) restyled through the kit without changing layout logic. Effects Quality (LOW, MEDIUM, HIGH; stored default `auto`) sits beside the existing settings, resolves to medium on a phone and high on a computer, and is wired through Settings/Net/RemoteService/AudioDirector/SoundHooks/TrialEffects/TrialController/UIController/MenuPanels. `TrialEffects` exposes `EffectsQuality` and `EffectsQualityScale` on `TrialFeedbackGui` (low 0.45, medium 0.72, high 1.0); live check: desktop high = 1.0, Settings low = 0.45, phone default medium = 0.72.
- Round 117 carry-over: `InputMap.GamepadHint` starts `L Move  R Look  `; `InputMap.StickHints` drives two drawn stick icons with MOVE and LOOK, and the button hint line strips the prefix. Runtime: keyboard hint -> Generic Gamepad X -> `X Swing  B Dodge ... START Menu` with `StickHints` visible.
- Specs: `tests/round118.spec.luau` covers palette lock, arc reachability and size order, badge/pip numbers and low-health state, announcement timings and dismiss-on-any-input, Effects Quality defaults/wiring and stick hints. `bash scripts/check.sh` exit 0, ALL CHECKS PASSED; `tests/trial.spec.luau` pins BUILD 118.
- Studio proof on `build/Place_r118.rbxlx`: HD 1080 (1919 x 1079) card, HUD with badge 100 + pip row + clock 1:30 + Marks 540, desktop settings default high, live low wiring 0.45, played to Fail from HUD clicks (36 swings, HudState Fail, 38.6 s); Small phone 568x320 (viewport 568x378, touch mode) card, HUD with all six round arc buttons inside the screen, low health at hp 7 in red, played to Fail from HUD taps (69 swings, HudState Fail, 38.8 s), phone default medium 0.72. Proof images: `~/Pictures/v118_hd_card.png`, `v118_hd_hud.png`, `v118_hd_settings.png`, `v118_hd_gamepad_hint.png`, `v118_phone_card.png`, `v118_phone_hud.png`, `v118_phone_low.png`, `v118_phone_fail.png`, live stamps `~/Pictures/v118_stamp_both_sizes.png`.
- Published BUILD 118 to place `72188282576032` with `persistedToCloud: true`; live join read BUILD 118 at 1280x901 and 1920x1080 and menu read `SAVE: 275 marks, cleared 0 // DataStore`. Changelog: `docs/design/bugfix-log-round118.md`.
- Weakest thing a player would notice: on the 568 x 320 phone the announcement card spans almost the full width for its 2.2 s life and covers the top of the right thumb arc (Dodge and part of Flare) until it settles or the player taps.
