# Round 46 bugfix log (BUILD 46)

PC round on `build/Place_r46.rbxlx` (1,370,424 bytes; round 45 was 1,368,336,
growth is code). Two round 45 residuals fixed, then BUILD 46 published to
MERIDIAN (place 72188282576032) and read back live.

## 1. Trial-bound cutscene handoff keeps the scaffold GameUI off

Round 45 residual: at the cutscene end, `CutsceneService.play()` turned the
scaffold `GameUI` back on (`showHud()`) while the opaque `CutsceneHold` was
still up, then `TrialStart` turned it off again. Nothing showed, but the flag
toggled for the whole hold: 42 of 43 frames (0.70 s) in round 45.

Fix in `src/client/Cutscene/CutsceneService.luau`:

- Cleanup computes `local trialBound = playedToEnd and not photoMode`.
  `holdForTrialArrival()` is called only when `trialBound`; `showHud()` is
  called only when `not trialBound`. A trial-bound end never re-enables the
  scaffold GameUI. A cutscene stopped early or a photo pose still restores it.
- Guard: `holdForTrialArrival()` builds `keepHudOff()` (find `GameUI` in
  `PlayerGui`; if it is a ScreenGui and `Enabled`, set `Enabled = false`).
  It runs once at hold creation and on every hold loop frame, so anything
  that switches GameUI on under the hold is switched off before the next
  frame draws.
- Shared rule comment, identical line in `MenuController.close()` and
  `CutsceneService.play()`:
  `-- Round 46 rule: scaffold GameUI stays off under the cover (menu veil and cutscene handoff).`

Tests added (static, in `bash scripts/check.sh`):

- `tests/cutscene.spec.luau`: "cutscene holds an opaque cover for the trial
  arrival", "trial-bound cleanup does not restore the scaffold HUD", "hold
  guard forces the scaffold GameUI off".
- `tests/menu.spec.luau`: "menu exit veil keeps the scaffold GameUI off under
  the veil", "cutscene trial handoff keeps the scaffold GameUI off the same
  way". Both read the same shared rule string from `MenuController` and
  `CutsceneService`.

## 2. Menu exit veil path reads the same

No behaviour change needed: round 45 already kept GameUI off under the veil
(`MenuController.close(false)` does not call `setGameGui(true)`). It now
carries the shared rule line and the test above, so both handoffs read the
same rule. Re-proven on BUILD 46 (numbers in section 5).

## 3. Late-join clear card on screen

`ClearGainLate` (commit 846e971) shows `+0 MARKS  (joined late, no purse)`
whenever the server clear reward is 0 or less. Proven on screen in Studio on
BUILD 46 both ways (section 5).

Trial Two caveat: Trial Two is always a fresh solo room (`findOpenRoom`
returns nil for trial-two), so no second player can late-join a live Trial Two
room. To see the +0 card on Trial Two, a Studio-only dev hook was added:

- `src/server/Services/TrialService.luau`: `TrialService._devLateJoin(player)`
  (gated by `DevHook.enabled()`, sets `trial.joinedAtElapsed = room.def.Clock.Seconds`,
  returns `true, "marked late join"`) and `DevHook.register("late", ...)`.
  Test session only; no save edit; no live path (DevHook is off in live).
- `tests/devhook.spec.luau`: "late dev command exists and is flag gated".

## 4. Publish and build stamp

- `src/client/Menu/MenuUI.luau`: `buildStamp.Text = "BUILD 46"`.
- Publish route: Publish As tool on the first "Untitled" ribbon tab (the
  custom tab kept Publish / Publish As across the Studio restart) >
  Publish Experience dialog > MERIDIAN card only > "Overwrite or add a new
  place to MERIDIAN" page > MERIDIAN overwrite row selected (not "Add as a
  new place") > Overwrite > "Some assets need permission to load" > Grant
  Permissions and Publish > Manage audience ("MERIDIAN is ready to test") >
  Done. No other place card was clicked and nothing was deleted.

## 5. Verification

`bash scripts/check.sh`: exit 0, ALL CHECKS PASSED. StyLua clean, selene 0
errors 0 warnings, luau-lsp analyze clean, all spec lines passed, Rojo build
succeeded. Counts unchanged from round 45: menu 406 parts (touch 404), lights
12, emitters 8, beams 11, trial arena 163, trial train 230, cutscene set 373,
city subset 165. No budget number moved. `stylua src tests` run before commit.

### Trial One late join (two local players, Studio local server)

Method: Test > Server & Clients, 2 players; Player1 (-1) and Player2 (-2) on
one Studio local server (memory profile fallback, not live DataStore).
Player1 started Trial One; dev wave 2 put the room in progress; Player2
clicked ENTER THE LINE and joined the same room at 0:59, WAVE 2/4, HP 92.
Dev clear on Player1:

- Player1: +145 Marks (780 -> 925), clears 0 -> 1; clear card with the
  patron gain line. Still `v46_two_t1_patron_clear_card.png`.
- Player2: toast "Trial cleared. +0 Marks."; card reads
  "TRIAL CLEARED | KEEPER: Ticket kept. Pier Nine is your next stop. |
  +0 MARKS  (joined late, no purse)"; saved marks 780 -> 780, clears
  1 -> 1. Stills `v46_two_t1_late_join.png`, `v46_two_t1_late_clear_card.png`.

### Trial Two +0 card (same session, dev `late` hook)

Player1 continued to Trial Two (4:30, TrialTwoSet 43 parts); dev wave 2 put
the clock at 3:05, WAVE 2/4; dev `late` returned `true marked late join`;
dev clear:

- toast "Trial cleared. +0 Marks."; card reads
  "TRIAL CLEARED | The Long Platform holds. The count is read. |
  +0 MARKS  (joined late, no purse)"; marks 985 -> 985, clears 1 -> 1.
  Stills `v46_two_t2_in_progress.png`, `v46_two_t2_late_clear_card.png`.

### Cutscene handoff, normal start (BUILD 46, phone viewport 568 x 378)

Watcher samples the handoff from CutsceneGui gone to 1.5 s after TrialGui
appears. CutsceneGui ended at 95.0 s:

- Hold open 94.99 s: CutsceneGui off, GameUI off (G0), CutsceneHold up
  (opaque, cover transparency 0.00).
- Flow Playing at 95.06 s. Hold removed 95.09 s: hold up 0.10 s, 6 frames,
  GameUI-on frames 0, cover min/max 0.00, SceneWash not yet seen under hold.
- Window close 96.60 s: 98 frames, GameUI-on frames 0, hold frames 6, GameUI
  on during hold 0. Stills `v46_cutscene_handoff_normal_00..04.png` luma 16.3,
  16.6, 16.2, 41.0, 43.2. Round 45: 0.70 s / 43 frames / 42 GameUI frames.

### Cutscene handoff, slow start (hold held open)

A client-side Studio-only test hook (`slowhook46`) creates a stand-in
`TrialGui` with a hidden `SceneWash` in the frame `CutsceneGui` disappears, so
the hold waits for the wash, as on a slow trial build.

- Hold open 94.92 s, hold close 97.54 s: hold up 2.63 s, 158 frames, GameUI-on
  frames 0, cover min/max 0.00, wash seen under hold. Stand-in alive 2.61 s.
- Window close 99.06 s: 250 frames, GameUI-on frames 0, hold frames 158,
  GameUI on during hold 0. Stills `v46_cutscene_handoff_slow_00..04.png`:
  00 quiet line over black hold luma 0.5, 02..04 trial luma 44.1, 41.7, 43.1.

### Menu exit veil (BUILD 46, phone viewport, re-run)

ENTER THE LINE: MenuExitVeil up 1.10 s, gone 2.08 s (0.98 s, 59 frames), 21
frames fully dark (T 0.00), GameUI-on frames while veil up 0. Stills
`v46_menu_veil_00..06.png` luma 0.0, 17.7, 18.0, 17.6, 40.2, 43.5, 40.6.
Round 45: 0.96 s / 58 frames / 0 GameUI frames. Both paths now read 0.

### Publish and live joins

- After Done: `list_roblox_studios` shows name "MERIDIAN (placeId:
  72188282576032)", `persistedToCloud: true`, placeId 72188282576032,
  universeId 10795591317, mode Edit; Studio window title "MERIDIAN - Roblox
  Studio". Still `v46_studio_published.png`.
- Fresh live join (`roblox://placeId=72188282576032`, RobloxPlayerBeta, new
  process after publish): client shots at 1280 x 901 and 1920 x 1080 on the
  hub, build stamp reads BUILD 46 in both, cropped `v46_build_1280x901.png`
  and `v46_build_1920x1080.png`. Same live profile on both (TRIAL ONE CLEARED
  1 TIME, NO BEST TIME, MARKS 275). Saved
  `v46_live_1280x901_s0.png` and `v46_live_1920x1080_s0.png` in
  `C:\Users\dwijj\Pictures\RobloxPlaytestScreens`.

## 6. Not proven, and residual

- Two-player checks used two local players on one Studio local server, not
  two real accounts on the live server. The live DataStore late-join card was
  not re-captured (the same `clearView` code path is live in BUILD 46).
- Trial Two +0 card was produced with the Studio-only `late` dev hook, since
  Trial Two has no real late join. The hook is DevHook gated and off in live.
- Slow-start hold (2.63 s) was produced by a client-side stand-in TrialGui
  that delayed the wash, not by a real slow device load.
- Local Play proofs ran on the memory profile fallback (local place has no
  DataStore), not the live profile.
- Normal (non-late) Trial Two clear card was not captured on the final build
  this round; Trial One patron card (+145) was.
- No phone frame-time runs this round; no performance number moved.
- Live stills are one frame per size (s0) at 1280x901 and 1920x1080; live
  568x320 was not re-taken. The published place was not re-opened from the
  cloud in a fresh Studio Edit session; it was read live in the player.

## 7. Weakest item for round 47

Real-server late-join proof: the +0 card on Trial Two rests on a dev hook,
and the Trial One late-join card was seen on a local server, not on the live
server with two real accounts. Also carried over: shared physical set across
concurrent rooms, real Android MicroProfiler run, and still Dwij's items
(`assets/audio/CUT_VO_Toll_Line1_v2.mp3`, stray private places, public
release).
