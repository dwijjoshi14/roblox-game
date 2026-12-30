# Round 45 bugfix log (BUILD 45)

Cloud round, done from the repo only. No Studio session, no screenshots, no
live publish in this round: BUILD 44 is still the live build until the PC
publish below. Everything here is code, tests and numbers from
`scripts/check.sh`.

## Baseline (before any change)

Toolchain installed from the pinned `rokit.toml` versions (Rojo 7.8.1,
StyLua 2.5.2, Selene 0.31.0, Lune 0.10.5, luau-lsp 1.70.1). First
`bash scripts/check.sh` failed only at selene: it could not fetch the Roblox
API dump through this machine's network proxy (TLS interception its rustls
stack does not trust). The selene standard library was generated locally from
the same API dump selene itself uses and cached at `~/.cache/selene/roblox.yml`
(not committed; on the PC selene fetches normally). With that cache the full
baseline check passed: exit 0, ALL CHECKS PASSED, `build/Place.rbxlx`
1,348,005 bytes (the round 44 size), performance counts identical to round 44
(menu 406, touch 404, cutscene 373, lights 12, emitters 8, beams 11).

Baseline balance model (Trial One): solo first-timer clear 57.7%, health on
clear 34.2; solo careless 3.3%; four weak clear 100%, all standing 98.2%,
health 61.1; four good clear 100%, health 84.4, hits 2.01.

## Audit findings, ranked

Server (no critical, no live DevHook path; dev grants need Studio plus the
attribute, verified in code):

1. HIGH: `BootDone` reset Playing to Menu mid-trial, so `Continue` restarted
   the trial with fresh search spots: a repeatable +30 Marks cabinet farm.
2. HIGH: session lock release returned nil from the UpdateAsync transform,
   which cancels the update on Roblox instead of deleting the key. Every lock
   survived its 180 s TTL, so a fast rejoin fell back to a memory session that
   never saves. The test mock hid this with nil-delete semantics.
3. HIGH: profile was read before the session lock was taken, so a second
   server could acquire the lock holding stale data and overwrite a newer save.
4. HIGH: Trial Two had no arena bounds and clear pays on the clock, so flying
   off the platform collected the full reward untouched.
5. HIGH: one physical set is shared by all rooms; starting Trial Two destroyed
   the Trial One carriage (and its enemy rigs) under an active Trial One room.
6. MEDIUM-HIGH: joining a Trial One room in its last second paid the full
   clear reward, clear count and aftermath stage.
7. MEDIUM: lock refresh result ignored on the autosave loop; an expired lock
   under an active player meant split-brain writes.
8. MEDIUM: concurrent saves plus the dirty flag could drop or revert the last
   reward (change during a save marked saved; older snapshot landing last).
9. MEDIUM: Continue and cutscene handoff set state after a yielding save, so a
   second Continue during the save restarted the just-started trial.
10. MEDIUM: double profile load race at server start could orphan the lock.
11. MEDIUM-LOW: BindToClose waited a fixed 3 s; a retrying save plus lock
    release can exceed that.
12. LOW-MEDIUM: `waitFor` deadline never fired without another player's record.
13. LOW: the unskippable cutscene accepted an instant `CutsceneDone`.
14. LOW: solo pause was judged server-wide, not per room, with no cap.
15. LOW: kiosk buys had no phase check; bandage had no use cooldown.
16. LOW: snapshot spam (forced send per garbage action, Clear/Fail resend 5/s).
17. LOW: reconcile accepted NaN/inf; lock ids could collide; dead code.

Client:

- B1: CLOSE PACK set `invClosing` and nothing ever cleared it. The panel
  stayed on screen shifted +18 px forever, reopening showed the offset panel
  with no open beat. This is the stray block / bad pack opening.
- B2: pack hum (looped) leaked on early close and droned until teardown.
- B3: WindowOpen played twice per pack open, plus the toggle click.
- Pack beat took ~1.6-2.0 s with an empty panel for the first 0.5 s; card
  text spilled outside folded cards (no clipping); input was live during
  staging; the seam was centred on the panel, not the rows; row selection was
  cosmetic (USE ignored it).
- Menu exit veil lifted on a fixed timer, not on the next screen arriving;
  `close()` re-enabled the scaffold GameUI, which flashed before TrialStart.
  Veils did not block input. Black holds gave up at 1.2/1.5 s. Audio beds
  hard-cut at handoffs.
- Phone contrast: DEPARTURES cyan line ~3.5 on the wet floor with no backing
  (the round 44 save-strip situation, one row up); secondary buttons at rest
  0.55 transparency; serial/tagline/quiet/build stamp unbacked.
- Trials board 8.5 vs 8.8: measurement noise, no code change. The board is
  static text on a `LightInfluence = 0` SurfaceGui, round 44 touched nothing
  in its path, and panel luma was identical (15.0). Camera drift changes
  glyph anti-aliasing phase frame to frame. Settle it by remeasuring at fixed
  elapsed time, same profile, median of N frames, glyph-core percentile.
- Feel: no local swing prediction (baton waited a server round trip), no
  health ghost, no Marks pop, no haptics anywhere.
- Perf: MenuSky recursive FindFirstChild + 6 name lookups per frame;
  TrialEffects GetChildren + name match per frame; timer text rebuilt per
  frame; hover poll on touch-only; ScreenManager render loop leak on destroy.

Checked and found sound: DevHook gating, remote inventory and rate limits, no
client-trusted currency/progress, settings whitelist, search/buy/patron
validation, DataStore fallback and merge rules, pack Reduce Motion path, veil
DisplayOrder stack, damage-number pooling, DeviceTier caching.

## Changes

### Server authority and saves

- `FlowService`: `BootDone` only transitions from Booting/nil; Continue and
  the cutscene handoff claim `Playing` before the yielding save.
- `SessionLock`: release writes an expired tombstone `{id="", expiresAt=0}`
  (atomic, and `decide` frees it); ids are GUIDs; NaN expiry reads as free.
- `DataService`: lock first, then read (read failure releases the lock);
  per-player save serialisation with a generation counter (a change during a
  save is never marked saved, concurrent callers coalesce into one trailing
  save); snapshot deep-copies settings/progress; lock refresh on its own 60 s
  loop with demotion to memory-only if ownership is lost; synchronous
  `loading` guard; BindToClose waits for releases to finish (25 s cap);
  `waitFor` polls so its deadline fires; reconcile clamps NaN/inf/huge.
- `CutsceneService` (server): `CutsceneDone` is only accepted once most of the
  93.4 s opening has elapsed on the server clock (Total - 10 s slack).
- `TrialService`: Trial Two server bounds (X +/-33, Z -16..21, Y <= 16,
  teleport back to spawn; the fall fail is unchanged); `removeTrainSet`
  refuses while a Trial One room is Active; clear reward only pays members
  who joined in the first quarter of the clock (late joiners still see the
  clear card at +0 Marks, no clear count, no aftermath); pause judged per
  room with a 5 minute hold cap; kiosk buys only while Active; 1 s bandage
  cooldown; snapshots sent on change only and never for unrecognised actions;
  dead `activeTrialCount` removed.

### Trial One harder, same 1:30

Dwij asked for harder at 1:30. Clock, calm window (12 s), enemy counts (solo
25, four Bearers 49), alive cap (8) and every economy number are unchanged.
Silt/Loam stats are shared with Trial Two and were not touched; the Moth only
flies in Trial One.

- Waves land earlier and overlap: 12 / 29 / 46 / 70 (was 12 / 30 / 47 / 72).
- Moth damage 7 -> 8, cooldown 1.7 -> 1.6 s.
- Extra-Bearer pools: wave 2 WindowGapL Moth -> Silt; wave 4 VentLeft Moth ->
  Loam at RearDoor.

Balance model after (same harness, deterministic): solo first-timer clear
57.7% -> 50.3%, health on clear 34.2 -> 31.6; solo careless 3.3% -> 2.3%;
four weak all standing 98.2% -> 94.5%, health 61.1 -> 57.7; four good clear
100%, health 87.4, hits 1.49. All inside the existing balance bands, which
were not loosened. Note the handover wave summary (14/32/50/70, 25/47/62/82)
did not match the code (12/30/47/72, solo 25); code and the balance model were
treated as truth.

### Pack opening

- One `closePack()` for CLOSE, P and the touch PACK button: slide out, then
  hide and reset state (token-guarded; reopening mid-close cancels the hide
  and replays the open beat). Fixes B1.
- `stopPackOpen` fades the hum on every stop path, and is called from phase
  change, hide and destroy. Fixes B2. One WindowOpen per open. Fixes B3.
- Beat tightened: seam build 0.5 -> 0.16 s, stagger 0.11 -> 0.045, flight
  0.42 -> 0.26 easing out (was accelerating into the landing), settle
  0.16 -> 0.12, land flash 0.24 -> 0.18. Six rows readable in ~0.65 s
  (was ~1.97 s), first card at ~0.42 s (was ~0.92 s).
- Cards clip their contents while folded; seam anchored to the rows area;
  USE/CLOSE during staging completes the beat first; a soft land tick per
  card at rising pitch; note text 8 px/0.12 -> 9 px/0.
- Row selection now drives USE (selected flare/bandage is the one used) and
  the USE label follows the selection.

### Transitions and audio

- All four veil/hold shades take input (`Active = true`).
- Menu exit veil lifts on readiness: polls for TrialGui/CutsceneGui with the
  old 0.22 s as minimum and a 2.5 s guard. Trial-bound close no longer
  re-enables the scaffold GameUI.
- Black holds: guard 1.2/1.5 s -> 4 s, still leaving the frame the next
  screen exists.
- `AudioDirector.fadeOutAll(0.4)` for handoffs; trial teardown and cutscene
  cleanup fade beds instead of hard-cutting to silence.

### Phone contrast (compact only, desktop untouched)

- DEPARTURES line gets the round 44 pill (`#05080F` at 0.85, 6 px side pad,
  auto width, centred). Copy, colour and size unchanged.
- Secondary buttons: rest fill transparency 0.55 -> 0.25 on compact
  (`MenuButtons.setCompact`, driven from `MenuUI.applyLayout`).
- Serial: transparency 0.15 -> 0 on compact; serial, tagline, quiet line and
  build stamp get a compact-only dark text stroke (1 px, 0.35).

### Feel and performance

- Local swing prediction: hands swing on the input frame; the server echo of
  that swing (Swing/Hit/Kill within 0.3 s) does not restart the hands, while
  effects, body and sounds still play in full. Phantom swing on a rejected
  input is the accepted trade; the server owns every number.
- Touch haptics (pcall, Reduce Motion respected): hurt 0.7/0.12 s, kill
  0.45/0.08 s, flare 0.55/0.15 s.
- Health ghost bar draining toward real health; Marks counter pops on gain.
- MenuSky caches SkySpin star parts; TrialEffects rescans Loam models at
  2 Hz instead of per frame; HUD timer text cached per second; menu hover
  poll skipped without a mouse; ScreenManager disconnects its render loop.

### Tests updated

- `tests/profile.spec.luau`: mock now uses real Roblox UpdateAsync semantics
  (nil transform cancels), HttpService GUID mock, tombstone assertions,
  fast-rejoin-takes-the-lock and lock-first fallback expectations.
- `tests/trial/one_core.luau`, `tests/craft.spec.luau`: wave times, Moth
  numbers, extra pools follow the tuning.
- `tests/trial/one_support.luau`, `tests/anim.spec.luau`: source checks follow
  per-room pause and the fade handoff.

BUILD stamp: `BUILD 44` -> `BUILD 45` in `src/client/Menu/MenuUI.luau`.

## Verification

- `bash scripts/check.sh` (PATH including the pinned tools): exit 0,
  ALL CHECKS PASSED. StyLua clean, selene 0 errors, luau-lsp analyze clean,
  all 18 lune spec lines passed, Rojo build succeeded, performance budget
  within ceilings with counts unchanged (menu 406, touch 404, cutscene 373,
  lights 12, emitters 8, beams 11; arena 163, train 230).
- `build/Place.rbxlx` 1,368,336 bytes (was 1,348,005; the growth is code).
- No Studio playtest, screenshots, phone frame times or live join were run in
  this round. Nothing here claims them.

## Not done, and why

- Per-room physical sets (finding 5 root cause): rooms still share one set, so
  two concurrent Trial One rooms overlap visually and search-spot/flare
  visuals are shared. Round 45 only stops the destructive case (Trial Two
  start deleting a live Trial One set). A set per room at an offset, or one
  active room per trial per server, is a design call for a PC round.
- Speed/teleport validation beyond arena bounds: bounds close the free-clear
  hole; a coarse speed check risks false positives on phone latency and
  needs live tuning.
- Patron double-dip / lost aftermath choice on disconnect, best-clear-time
  always reading the full clock: design calls, flagged in the audit, left.
- Search progress feedback and hurt direction: snapshot does not carry hurt
  bearing; search ring is a bigger HUD change than this round's budget.
- Hidden/floating part leftovers from round 44 are by design or need Studio
  eyeballs; no code-provable item was left.
- Toll voice clip, stray places, public release: still Dwij's, unchanged.

## Weakest item for round 46

The shared physical set: concurrent rooms overlap, and Trial Two can now
start beside a live Trial One carriage (kept alive on purpose). Decide
one-room-per-trial queueing vs per-room sets at offsets, then verify with two
clients. Second watch: remeasure the 1920 Trials board at fixed elapsed time
(median of N) to close the 8.5 vs 8.8 question, and re-run clean phone p95
after the pack/transition changes.

## PC steps for Dwij / Buffy

1. Pull main, open the place in Studio, confirm the menu reads BUILD 45.
2. Publish with the ribbon route: right-click ribbon tab row, Add a tab,
   + Add tools, search "publish", tick Publish and Publish As, then
   Publish As > MERIDIAN card > Overwrite row > Grant Permissions > Publish
   > Done. (Stray clicks made private places before; do not delete anything
   in this step.)
3. Fresh live join: confirm BUILD 45 at 1280x901 and 1920x1080; save the v45
   still sets (phone hub, live 1280/1920, live 568x320, hover, build crops).
4. Phone 568x320: DEPARTURES pill, secondary buttons, serial/tagline stroke,
   pack open/close/reopen (P, CLOSE, PACK), pack during combat, menu exit
   veil into Trial One, cutscene into trial with no world flash. Three clean
   frame-time runs for p95.
5. Two-client check if possible: one Bearer in Trial One while another starts
   Trial Two; one solo pause while a stranger runs a trial; late join into a
   nearly finished Trial One room pays +0.
6. Still Dwij's: upload `assets/audio/CUT_VO_Toll_Line1_v2.mp3` and set its id
   on CUT_VO_Toll_Line1 (voice stays muted until then), delete the stray
   private places, one real Android MicroProfiler run, listen to sound feel,
   public release maturity answers.

## PC proof (BUILD 45)

Run on 30 Dec 2026 after BUILD 45 was published and read back live
(`v45_live_*`, `v45_build_*`). `bash scripts/check.sh` exit 0, ALL CHECKS
PASSED before and after the one fix below. Stills: 53 v45 files in
`C:\Users\dwijj\Pictures\RobloxPlaytestScreens`.

### Live joins and desktop

Fresh joins read BUILD 45 at 1280x901 and 1920x1080. Saved 5 live frames per
size (`v45_live_1280x901_s0..s4`, `v45_live_1920x1080_s0..s4`), live hover
1280/1920, live 568x320 rest/hover (clamped 1202x901 layout reference),
desktop rest/hover, menu gui/clean and 2 build crops. Same live profile on
all (`CLEARED 1 TIME`, `MARKS 275`). Desktop hover readout identical to
round 44; save strip box 369 x 11 at both sizes.

### Phone 568x320 (Studio small phone device, viewport 568x378)

Hub, 5 stills `v45_phone_hub_s0..s4`, 0 console errors:

- Save strip: box 246 x 18 from 161..407, `#05080F` at 0.85, 4 px side pad,
  cells 11 px at transparency 0. Measured contrast 6.43 (text luma 170.1,
  panel 26.5, glyph box h 7.00 w 246.0). Round 44: 6.52, text 171.5, panel
  26.3, h 7.00 w 238.8 (wider cells, same luma).
- BUILD stamp: 14 px at 0.20, glyph box h 9.00 w 54.0, text luma 144.7,
  panel 7.8, contrast 18.56. Round 44: 19.15, text 147.9, panel 7.7.
- Phone arc 154 x 43 at left 20 top 41, halo gap 29, 0 occluded, world arc
  hidden 9 of 9; wordmark 148 x 28.
- DEPARTURES pill (`v45_phone_departures_pill.png`): box 198 x 14, bg
  `#05080F` at 0.85, 6 px side pad, corner 1, cyan text 11 px at 0, no
  stroke. Measured contrast 9.67 (text luma 138.1, panel 14.3; samples
  9.02, 10.44, 10.02, 9.57, 9.29).
- Secondary buttons at rest (`v45_phone_secondary_rest.png`): fill
  transparency 0.25 (was 0.55), bg `#061024`, stroke 1 px at 0.50
  `#2E5A9E`; ENTER THE LINE, THE LEDGER, SETTINGS.
- Strokes (`v45_phone_strokes_serial_tagline.png`, `_quiet.png`,
  `_stamp.png`): Serial text transparency 0.00 (was 0.15), Tagline 0.00;
  Serial, Tagline, Quiet and BuildStamp each carry a 1 px `#05080F`
  UIStroke at 0.35. The quiet line shows with its stroke on the exit still
  (`v45_phone_veil_into_trial.png`, "Progress is not being saved. The line
  still moves.").

Menu exit veil into Trial One (`v45_phone_veil_click/full/into_trial.png`):
MenuExitVeil 1.12 -> 2.08 s after ENTER THE LINE (0.96 s, 58 frames), 21
frames fully dark (T 0.00), fade in 0.19 s, fade out to 0.98 in 0.77 s;
TrialGui existed from the first veil frame; GameUI enabled frames while the
veil was up: 0.

Pack, phone, in Trial One (`v45_phone_pack_open_P/open_early/closing/
closed_close/reopen_P/touch_open/combat.png`): P opens (rows 3, title PACK //
WHAT YOU CARRY, pack button reads CLOSE); the early still at 0.18 s shows
the seam and cards mid-beat. CLOSE hides the panel. P reopens; P closes.
Touch PACK opens; touch CLOSE (same button) closes. At wave 1 the pack opens
while HP falls 84 -> 76 -> 60 and the timer runs 1:16 -> 1:14 behind it;
CLOSE hides it (HP 35). 0 console errors.

Cutscene into trial (real opening, ~96 s wall, phone): the Studio test
profile `PlayerProfile_studio` User_12285865744 flag was set false for the
run and restored from backup after (cutsceneSeen true, marks 760, clears 4).
CutsceneGui appeared 7.9 s after Play. Handoff window 0.70 s / 43 frames:
CutsceneGui drops -> CutsceneHold opaque black (Shade 0.00; dark cover 0.00
for every frame of the window) -> flow Playing at +0.41 s -> TrialGui with
SceneWash 1.00 (black) at +0.70 s -> hold removed, timer 1:30. Stills
`v45_phone_cutscene_to_trial_s0..s2.png`: mean luma 10.7 -> 24.6 -> 54.6,
no bright frame, no world flash. Scaffold GameUI: off through the cutscene;
Enabled for 42 of the 43 window frames (0.70 s) behind the opaque hold, off
in the same frame TrialGui appears; no GameUI pixels in any handoff still.

### Clean phone frame time (568x378, 12 s RenderStepped, no call or screen share)

| Run | Frames | Avg | p95 | p99 | Worst | Over 33.3 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 685 | 16.67 ms | 17.83 ms | 18.30 ms | 18.58 ms | 0 |
| 2 | 685 | 16.67 ms | 17.72 ms | 18.25 ms | 18.73 ms | 0 |
| 3 | 685 | 16.66 ms | 17.67 ms | 17.94 ms | 18.81 ms | 0 |

Median p95 17.72 ms; 3 of 3 runs under 18 ms; 0 frames over 33.3 ms; 0
console errors each run.

### Two-player checks

Method: Studio local server test (Test > Server & Clients, 2 players), two
local players Player1 (-1) and Player2 (-2), not two real accounts.

- Trial Two beside a live Trial One carriage: Player1 in Trial One (HUD
  1:28 -> 1:23, WAVE 0/4, TrialOneSet 102 parts). Player2 CONTINUE ->
  Trial Two (TrialTwoSet 43 parts, HUD 4:27, WAVE 0/4). TrialOneSet stayed
  102 parts on the same frame and Player1's timer kept running: carriage
  survived. Stills `v45_r45_two_p1_carriage_alive.png`,
  `v45_r45_two_p2_platform.png`.
- Per-room pause: with Player2 in its own Trial Two room, Player1 sent
  Pause on the trial action remote (the server path behind the phone Pause
  button; the desktop-size client has no touch Pause button or PAUSED
  overlay). Player1 timer 84 -> 84 over 3.2 s; Player2 timer 264 -> 261 over
  the same window. 5 minute cap: paused at 1:24; 311 s after pause the run
  had auto-resumed and failed at WAVE 1/4 (fail card,
  `v45_r45_two_p1_after_cap.png`); no resume was sent. Holds for 300 s then
  resumes.
- Late join into nearly finished Trial One: Player1 retried Trial One; dev
  wave 2 put the clock at 29 s (HUD 1:00, WAVE 2/4, TrialOneSet 171 parts).
  Player2 ENTER THE LINE joined the same room (HUD 0:58, WAVE 2/4, HP 91,
  same timer 57; TrialOneSet stayed 171, no second set). dev clear on
  Player1: Player1 +145 Marks (820 -> 965, clears 0 -> 1); Player2 toast
  "Trial cleared. +0 Marks.", saved marks 880 -> 880, clears 1 -> 1.
  DEFECT: the clear card painted "+145 MARKS  (120 purse + 25 team bonus)"
  under the +0 toast, because `clearView` fell back to the full purse when
  `snapshot.reward == 0` (old still `v45_r45_two_p2_clear_card_old.png`).

### One fix made in this pass

`TrialHud` `clearView` now takes the server reward whenever it is a number;
a reward of 0 or less shows a new `ClearGainLate` line
"+0 MARKS  (joined late, no purse)" (Trial One and Trial Two, TextData).
Test added in `tests/trial/one_support.luau`. `stylua src tests` clean;
`bash scripts/check.sh` exit 0, ALL CHECKS PASSED. The fix is test and
build checked only, not seen on screen yet: the live BUILD 45 and the open
Studio place still carry the old card; the next publish carries it.

### 1920 Trials board at fixed elapsed time

Burst of 9 frames from one live join at 1920x1080, fixed time base 6.0 s
after the 1920 resize settles (frames at 6.00, 6.90, 7.66, 8.40, 9.09,
9.75, 10.60, 11.36, 12.19 s), same live profile (`CLEARED 1 TIME`, `MARKS
275`), boxes (724,372)-(1054,505) and the three rows:

- Panel median luma 14.8 (same as rounds 43 and 44).
- Old metric (>90 mean row): median 8.62, per-frame 8.33..8.79.
- Glyph core p90: luma 143.7, contrast 9.71, per-frame 9.67..9.74; p85
  contrast 9.67.
- Same script on 5 live stills per round: v43 old 8.77 / core90 9.71; v44
  old 8.70 / core90 9.71; v45 old 8.76 / core90 9.71.

Glyph core is identical in v43, v44 and v45; the old edge-mean metric swings
8.33..8.79 inside one burst. The 8.5 vs 8.8 question is settled as noise in
that metric, not a board change. No repaint.

### Not proven, and residual

- Two-player checks ran on two local players of one Studio local server,
  not two real accounts.
- Pause was driven on the server action path; the phone touch PAUSED
  overlay was not captured in a second live room.
- The clear-card line fix is test and build checked only; needs the next
  publish and still.
- Cutscene into trial: GameUI is Enabled for 42 frames (0.70 s) behind the
  opaque CutsceneHold at the cutscene end. Nothing showed, and the hold
  lasted 0.70 s against its 4 s guard, but the flag still toggles.
- Live 568x320 is the clamped 1202x901 layout reference only; phone numbers
  come from the Studio small phone device.
- No real Android phone run (still Dwij's).

### Weakest item for round 46

Trial-bound cutscene handoff still enables the scaffold GameUI for the hold
window behind the opaque hold, instead of keeping it off as the menu path
does; a slow trial start or a hold guard expiry could show it. Keep it off
and verify on a slow start. Second: republish so the late-join clear card
reads +0 on live.
