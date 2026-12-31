# Round 48 bugfix log (BUILD 48)

Phone combat-feel round 2 on `build/Place_r48.rbxlx` (1,421,362 bytes; round 47
was 1,388,744; growth is code). Scope: dodge, knockback with a hurt bearing
on the camera, and phone frame headroom. Trials, rewards, economy and the menu
are unchanged. BUILD 47 is at `36a9a59`.

## 1. Dodge

`src/shared/TrialData.luau`, `TrialData.Dodge`:

| Field | Value | Meaning |
| ----- | ----- | ------- |
| Distance | 8.0 studs | full step |
| Duration | 0.24 s | travel time; pose leans in, then back |
| IFrameStart | 0.03 s | hits miss from here |
| IFrameEnd | 0.20 s | until here (170 ms window) |
| Recovery | 0.18 s | balance recovery after travel; no swing, no move |
| Cooldown | 0.90 s | from dodge start to the next dodge that can begin |
| MinDistance | 1.5 studs | tighter clear space and the dodge fails cleanly |
| Clearance | 0.95 | sphere radius of the sweep at hip height |
| EdgeMargin | 1.2 studs | body margin kept to the room bounds |

- `src/shared/TrialLogic.luau`: `dodgeDirection(inX, inZ, lookX, lookZ)` uses
  the movement input when there is one and the opposite of the facing (a
  backstep) when standing still; `canDodge(startedAt, now)`,
  `dodgeBusy(startedAt, now)` (travel plus recovery),
  `dodgeInvulnerable(startedAt, now)` (0.03 to 0.20 s inclusive),
  `dodgeTravel(clear)`, `boundsRoom` and `Bounds` are the single rules.
- `src/server/Services/TrialService.luau`: the server owns the dodge. The
  client sends only `TrialAction:FireServer("Dodge", { x, z })`, a flat
  direction (or nothing). `handleDodge` checks the phase, the cooldown and a
  running move, clamps the input, runs `clearRun` (one `workspace:Spherecast`,
  radius 0.95, from root Y - 1.0, against the carriage walls and the train
  set; room characters are excluded), clamps to the room bounds with the 1.2
  margin, and rejects silently when `dodgeTravel` returns 0. A rejected dodge
  spends no cooldown. A good dodge stores `dodgeStart` and a `"Dodge"` move
  that `advanceMoves` on Heartbeat walks to the target over 0.24 s with
  `placeFlat` (horizontal drift killed), then fires `TrialData.Events.Dodge`.
- i-frames: in `updateEnemies`, when a wind-up completes in range, a Bearer
  inside the dodge window takes no damage and no push, and gets
  `TrialData.Events.Graze` instead. `TrialSnapshot` carries `dodgeX/dodgeZ`.
- Client (`src/client/Trial/TrialController.luau`): `tryDodge` runs the same
  rules and the same local sphere sweep, predicts the pose, the trail and the
  sound on the press frame, and remembers `predictedDodgeAt` so the server
  echo of its own dodge is not replayed. A Graze fires the trail flash and a
  higher sound cue plus a short haptic pulse. Movement and swings wait out
  `dodgeBusy` (`TrialBody` and `TrialHands` hold the thumbs and the baton).
- Visible window: `TrialBody` adds a dodge pose (lean into the step, lean
  away on a backstep, shoulder roll on a side step, baton arm tucked) for the
  0.24 s travel, then recovery. `TrialHands` shows one pooled pale cyan part
  `HandDodgeTrail` (0.82, 0.95, 1.0) in `workspace.TrialHandRig` at hip
  height during the window; transparency runs 0.30 up to 0.96 as the window
  closes, and a Graze restarts it at 0.14 to flash.
- Sound hook: `SFX_Dodge_01` in `src/shared/AudioData.luau` (`Id = ""`, file
  `dodge_step.mp3`), row in `docs/sound-list.md`, `stillEmpty` guard in
  `tests/audio.spec.luau`. Until the id is pasted in, `AudioDirector.play`
  logs `[AudioDirector] no audio id for SFX_Dodge_01; upload dodge_step.mp3
  and paste the id in AudioData` once per session.
- Inputs: Q on keyboard (`src/client/Trial/TrialController.luau`), the phone
  `DodgeButton` (touch layer), M1 is free. Q is not in `KeyHints` (the text
  test allows 72 characters).
- Phone layout (`src/shared/TrialLayout.luau`, `computeTouch`): the dodge
  button sits in the free slot above PACK and under the READ/KIOSK/SEARCH
  row, inside the right thumb arc, 92 px wide and 48 to 64 px tall. At 568 x
  320 it measures (373, 118, 92, 64). Timer (17, 12, 50, 30) and health
  (72, 12, 243, 30) are clear of it; PACK is at (373, 205, 92, 48), FLARE at
  (486, 153, 60, 60) and BATON at (470, 218, 92, 92), so nothing overlaps.
  Desktop keeps no dodge button.
- Balance: `TrialData.Knockback.HurtRecovery` was tuned by the balance model.
  0.30 s gave solo first-timer clears 75.5% (band 48 to 68%) and four good
  players 0.97 hits per swing; 0.10 s passes every band: solo first-timer
  59.3% clear, health on clear 32.6 (round 47: 50.4%, 29.9), careless 2.7%,
  four weak players 100% clear / 98.0% standing, four good players 100% /
  100%, 1.00 hits per swing, health 90.5.

## 2. Knockback and hurt bearing

`TrialData.Knockback`: Moth 2.0, Silt 2.6, Loam 3.4 studs; shared Cap 4.0
studs per Window 0.45 s; Duration 0.14 s; HurtRecovery 0.10 s; Clearance
0.95; EdgeMargin 1.2.

- `TrialLogic.knockbackDistance(kind)`, `knockbackDecay(used, windowLeft,
  elapsed)`, `knockbackPush(used, windowLeft, wanted)` and `knockbackTravel`
  are the rules. The budget resets after the window.
- `TrialService.damageBearer(trial, amount, kind, enemyPos)` takes the kind
  of the enemy that landed the hit, pushes flat away from the attacker
  (`clearRun` with the same sphere sweep and bounds margin, clamped by
  `knockbackTravel`), sets `hurtX/hurtZ` for the bearing back at the
  attacker, stores a `"Knock"` move (0.14 s via `advanceMoves`), and fires
  `TrialData.Events.Hurt`.
- Two enemies in the same frame share the one budget: Silt + Silt 2.6 + 1.4 =
  4.0, Loam + Loam 3.4 + 0.6 = 4.0, Moth + Moth 2.0 + 2.0 = 4.0; a third push
  inside the window is 0 and the budget comes back after 0.45 s.
- Hurt recovery: a landed hit sets `hurtUntil = now + 0.10`; any strike that
  resolves inside it is absorbed (no damage, no push, no event), checked
  before `damageBearer`.
- Hurt bearing on the camera (`src/client/Trial/TrialEffects.luau`): a gold
  tick `HurtBearing` (72 x 6 px, rounded, pale stroke) is pinned near the
  screen edge on the side the hit came from for 0.55 s; the server vector is
  turned into a screen angle against the camera look (right/up components,
  edge ray to 86% of half width or 80% of half height), rotated to point
  away from the screen centre. It sits above the HUD (ZIndex 6) and never
  blocks input. The hurt camera kick stays as before.
- Inputs and server stay authoritative for direction, travel, cap, i-frames
  and recovery; the client only reads the snapshot fields `hurtX/hurtZ` and
  `dodgeX/dodgeZ`.
- Tests: `tests/trial/one_core.luau` round 48 block covers dodge numbers,
  direction and backstep, i-frame window, cooldown, busy span, tight space,
  bounds margin, knockback kinds and cap, two enemies in one frame, third
  push, budget decay and reset, wall clamp, hurt recovery, phone dodge button
  above PACK, and no desktop dodge button; `tests/trial/balance_model.luau`
  plays `hurtUntil` and the recovery absorb.

## 3. Phone frame headroom

Round 47 added telegraph markers and hitstop; measured p95 was 18.2 to 18.5
ms against an 18 ms target. This round cut per-frame work on the client:

- `TrialEnemyAnim`: the set folder was scanned every frame; the scan is now
  driven by `ChildAdded`/`ChildRemoved` on the set and the animate loop walks
  a cached track list. `setTell` writes the highlight and eye/mark colours
  only on a state edge and rounds the pulse to 1/40 before writing
  outline/fill transparency. The telegraph marker is hidden only on the
  transition out of wind-up (it was written every frame).
- `TrialEffects`: overlay writes (vignette edges, desaturation, hit flash,
  gold flash, flash clear and the low-health fan-out) are guarded by their
  last value; an idle frame touches no overlay property. New: the hurt tick
  (one visible/enable pair per hurt event, then one write when it expires).
- `TrialHands`: swing arc transparency and glow adornee are written only on
  change; new: the dodge trail writes its transparency only while visible.
- `TrialBody`: `WalkSpeed` is written only on change; new: the dodge pose is
  active for 0.42 s per dodge.
- `TrialController`: dodge and hitstop clocks only; hitstop hold and the
  telegraph lead are unchanged.
- Server: one Heartbeat loop (`advanceMoves`) that returns at once when no
  move is active; the dodge and knockback checks run on the existing 0.1 s
  enemy tick / on the action event, not per frame.

Phone frame time (Studio Play, Small phone 568 x 320, viewport 568 x 378,
Trial One wave 1 with flares, 4 enemies alive and on screen, 12 s
RenderStepped sample, same PC; before = round 47 runs 2 to 4):

| Run | avg ms | p95 ms | p99 ms | max ms | frames > 20 ms | frames > 33 ms |
| --- | ------ | ------ | ------ | ------ | -------------- | -------------- |
| before 1 | 16.66 | 18.45 | 19.21 | 20.97 | 2 | 0 |
| before 2 | 16.66 | 18.41 | 19.24 | 43.25 | 3 | 1 |
| before 3 | 16.66 | 18.21 | 18.94 | 20.09 | 1 | 0 |
| run 1 | 16.69 | 18.04 | 19.04 | 57.09 | 2 | 1 |
| run 2 | 16.72 | 18.26 | 19.84 | 63.77 | 5 | 2 |
| run 3 | 16.67 | 17.93 | 18.79 | 26.94 | 1 | 0 |

## 4. Publish and build stamp

- `src/client/Menu/MenuUI.luau`: `buildStamp.Text = "BUILD 48"`.

## 5. Verification

Static checks: `stylua src tests` exit 0; `bash scripts/check.sh` exit 0, ALL
CHECKS PASSED (includes the new round 48 checks in
`tests/trial/one_core.luau`, `tests/trial/balance_model.luau`,
`tests/audio.spec.luau`; `build/Place.rbxlx` == `build/Place_r48.rbxlx`,
1,421,362 bytes).

### Dodge and hit response, live in Studio Play

- Desktop device (viewport 1274 x 521), Q key: Q with no movement stepped
  back from (-11.16, 0) to (-11.16, 5.48), 5.48 studs, stopped by the room
  bounds. A second Q inside the cooldown did not move. W + Q stepped forward
  8.00 studs to (-11.16, -2.52). Console logged the SFX_Dodge_01 placeholder
  line once. The dump also has two stack traces from the harness probes (a
  command parse error and a nil TrialAction lookup), no game error; the phone
  run dump below has 0 error lines. Logs `r48b.log`, `r48_console_b.txt`.
- Phone device (568 x 320, viewport 568 x 378), touch layout: after one touch
  click the input state was `touch=true kb=false mouse=false`; the trial
  started with `TouchLayer` and buttons PauseButton, ReadButton,
  StrikeButton, FlareButton, BandageButton, KioskButton, SearchButton,
  PackButton and DodgeButton (373, 118, 92, 64). Health and timer clear of
  it. Still `v48_phone_hud.png`.
- Tight space at full hp: root moved to x = 25.90 against the outer wall.
  Dodge +X (into the wall) left the position unchanged (no move, no
  cooldown spent); the next dodge -X immediately stepped the full 8.00 studs
  to x = 17.90. Logs `r48d_out.txt`.
- Phone dodge button taps (touch): three taps stepped 8.00 studs each
  (backstep against the camera look, direction 1.00, -0.07); server Dodge
  events at 21.063, 22.129 and 23.495 s, gaps 1.07 s and 1.37 s (because the
  still capture and probe calls sat between taps), so the tap path is proven
  and the cooldown block is proven by the desktop Q press and the unit test.
  Trail observed in the watch: `TRAIL tr=0.30` at the dodge echo, rising to
  0.96, `TRAIL off` at the end of the window; stills `v48_phone_dodge.png`.
  Log `r48d_watch_all.txt`.
- Auto-dodge against real telegraphs (client fired Dodge at the telegraph
  lead): Dodge id=10 at 16.329 s, Graze id=11 at 16.362 s, 33 ms into the
  dodge, inside the 30 to 200 ms window; hp 60 before and after; trail
  flashed from transparency 0.06. Still `v48_phone_graze_flash.png` (burst
  frame crop at 1:13). Other auto dodges (14.979 s, 18.595 s) moved the
  Bearer out of range with no hit; one Moth hit at 17.746 s took hp 60 to 52
  and pushed. Log `r48d_watch_all.txt`.
- Knockback: Moth hits pushed 2.00 studs each (MOVE to STOP about 0.15 to
  0.18 s including sample lag), for example (-11.16, 0) to (-10.57, 1.91),
  (-9.12, 3.30) to (-11.08, 3.73), (-13.03, 4.16) to (-14.90, 4.88). Pushes
  into the room bound clamped: 0.66 studs to z = 5.48 and 0.80 studs from
  z = 4.88 to 5.48. A Silt hit at 17.816 s pushed 0.80 studs to the same
  bound. Logs `r48d_mon_all.txt`, `r48d_watch_all.txt`.
- Hurt bearing: every Hurt event showed a unit vector back at the attacker
  (for example -0.29, -0.96; 0.98, -0.21; -0.65, -0.76; 0.23, -0.97) and the
  tick turned on at the matching screen edge with a different position and
  rotation each time (452, 6 rot 54; 344, 6 rot 32; 297, 308 rot 162;
  290, 308 rot 164; 310, 308 rot 158; 492, 232 rot 107) and stayed on for
  0.55 s. Stills `v48_phone_hurt_tick.png`, `v48_phone_burst_002.png`.
- Console: 0 error, stack or failed lines in the phone run dump (130 lines).
  Log `r48d_console.txt`.

### Phone frame time, 568 x 320 (viewport 568 x 378)

Studio Play, Small phone 568 x 320 (viewport 568 x 378), Trial One wave 1,
flares fired at 0.11 / 2.91 / 5.91 s from a client sampler to keep the Bearer
alive, 4 enemies alive and on screen, 12 s RenderStepped samples, 683 to 686
frames each:

| Run | frames | avg ms | p95 ms | p99 ms | max ms | frames > 20 ms | frames > 33 ms |
| --- | ------ | ------ | ------ | ------ | ------ | -------------- | -------------- |
| 1   | 684    | 16.69  | 18.04  | 19.04  | 57.09  | 2              | 1              |
| 2   | 683    | 16.72  | 18.26  | 19.84  | 63.77  | 5              | 2              |
| 3   | 686    | 16.67  | 17.93  | 18.79  | 26.94  | 1              | 0              |

All three runs: hp read 68 at the end (the Bearer was alive; the sampler
read Humanoid.Health), 4 enemies alive and on screen, 0 console errors
(128 lines each; logs
`fps48_phone_final.txt`, `fps48_run_r1..r3.log`, `r48_console_fps_r1..r3.txt`).
Before (round 47 runs 2 to 4): p95 18.45 / 18.41 / 18.21, p99 19.21 / 19.24 /
18.94, frames over 33 ms 0 / 1 / 0. After: p95 18.04 / 18.26 / 17.93, mean
18.08 ms against 18.36 ms before (0.28 ms lower), p99 mean 19.22 against
19.13, frames over 20 ms 2 / 5 / 1 against 2 / 3 / 1, frames over 33 ms
1 / 2 / 0 against 0 / 1 / 0. p95 is under the 18 ms target in 1 of 3 runs
(17.93 ms); runs 1 and 2 are 0.04 and 0.26 ms over. One 57 ms and one 64 ms
outlier in runs 1 and 2 and a 27 ms outlier in run 3 were not traced; the
average stayed at 60 fps. These three runs reused one Studio process (the
round 47 runs used a fresh Studio per run), and the machine was busy with
the same desktop load.

## 6. Publish and live joins

- Route: Studio "Untitled" ribbon tab > Publish As > MERIDIAN card only >
  "Overwrite or add a new place to MERIDIAN" > MERIDIAN row selected >
  Overwrite > "Some assets need permission to load" > Grant Permissions and
  Publish > "Manage audience" ("MERIDIAN is ready to test!") > Done. No other
  place card was clicked and nothing was deleted. Two earlier attempts closed
  the dialog with Cancel: the screen coordinates were read from a scaled
  preview; the publish that worked used button centres measured on a
  1920 x 1200 full screen grab (Overwrite at 1293, 905; Grant Permissions and
  Publish at 921, 503; Done at 1372, 954).
- Studio state after Done: `list_roblox_studios` shows name "MERIDIAN (placeId:
  72188282576032)", studio id 54d79e1a-ea76-432b-8487-4ab87f072d33, placeId
  72188282576032, universeId 10795591317, mode Edit, `persistedToCloud: true`;
  window title "MERIDIAN - Roblox Studio", tab "MERIDIAN". Studio log:
  "Publish succeeded for placeId 0; marking as published", "PublishToDifferentGame
  srcPlaceId=0, dstPlaceId=72188282576032", "Published \"MERIDIAN\" to Roblox."
  at 02:44:16Z. Still `v48_studio_published.png`.
- After the publish Studio logged HTTP 429 (Too Many Requests) errors from its
  VersionHistory "Publish Assets" history commits; the publish result above
  and the live join show the build itself went out.
- Fresh live join (`roblox://placeId=72188282576032`, a new RobloxPlayerBeta
  process started after the publish): stills at 1280 x 901 and 1920 x 1080 on
  the hub, the build stamp reads BUILD 48 in both (crops
  `v48_build_1280x901.png`, `v48_build_1920x1080.png`); the hub reads TRIAL
  ONE CLEARED 1 TIME, NO BEST TIME, MARKS 275. `v48_live_1280x901_s0.png` and
  `v48_live_1920x1080_s0.png` are saved in
  `C:\Users\dwijj\Pictures\RobloxPlaytestScreens` together with the other v48
  stills (94 files: phone HUD, dodge, hurt tick, graze flash, frame runs,
  telegraph runs, studio publish, build crops).

## 7. Not proven, and residual

- Frame headroom: p95 is 18.04 / 18.26 / 17.93 ms (mean 18.08) against 18.45 /
  18.41 / 18.21 ms (mean 18.36) in round 47. The target p95 < 18 ms was met
  in 1 of 3 runs. Measured in Studio Play on this PC, not
  on a phone; no Android MicroProfiler run and no per-script CPU profile.
  Studio Play is vsync-capped at 60 fps, so the removed per-frame writes do
  not show as a large p95 drop.
- Knockback live travel: Moth 2.00 studs and the bound clamps (0.66 and 0.80
  studs) were measured live. Silt 2.6 and Loam 3.4 studs and the 4.0 stud
  cap were checked by unit tests and by server-side sphere probes from the
  hit positions (clear lanes of 4.0 studs), not by a live measured Silt or
  Loam push; the two-enemy same-frame case is unit-tested only.
- HurtRecovery is 0.10 s, equal to one enemy tick. The tick loop
  (`task.wait(0.1)`) lands 0.11 to 0.12 s apart and the recovery check uses
  `os.clock()`, so recovery absorbs a second strike in the same tick and not
  the next tick. A longer recovery (0.30 s) broke the balance bands (solo
  first-timer 75.5%, four good players 0.97 hits per swing). The cap and the
  0.14 s push are what stop a chain in practice.
- The desktop tight-space probe in `r48b` ran after the trial had already
  failed (hp 3), so it is void; the phone run at full hp is the valid one.
- Live hp readings in the dashboard monitor and in the frame runs came
  from `Humanoid.Health`, which rises 1 per second between hits from
  Roblox's own Humanoid regeneration; the trial snapshot health the HUD
  shows stayed flat, and the event watch read exact -8 (Moth) and -9 (Silt)
  deltas.
- Phone frame runs kept the Bearer alive with flares fired from a client
  sampler through the TrialAction remote, not through the HUD FlareButton;
  the runs used the auto-started trial (keyboard/mouse enabled HUD layout,
  same as the round 47 runs) and reused one Studio process, so run 1 has one
  57 ms outlier that the round 47 fresh-process runs did not all avoid
  either.
- Local Play used the memory profile fallback, not the live DataStore
  profile. The dodge sound is a placeholder id (empty): no dodge sound is
  heard until `dodge_step.mp3` is uploaded and its id pasted in.
- Shared physical set across concurrent rooms, the Trials board and Dwij's
  items (`assets/audio/CUT_VO_Toll_Line1_v2.mp3`, stray private places,
  public release) are unchanged.

## 8. Weakest item for round 49

p95 sits at the 18 ms line (18.0 to 18.5 ms across both rounds) and has only
been measured in Studio on this PC; the remaining per-frame work is mostly
rendering, not script. A real phone run or a MicroProfiler capture on device
is needed to show the headroom is real. Also carried: Silt/Loam live push
distance and the same-frame cap in a live frame, the dodge sound id, and
HurtRecovery being a single tick.
