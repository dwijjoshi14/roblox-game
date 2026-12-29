# Bugfix log: round 6 (retry camera, enemy rebuild, cutscene frames, hub life, phone layout)

Every bug below was seen first and fixed after, in Studio Play on a fresh build
or in the Lune layout tests where the text says so. Loops 1 and 2 were run on
`build/Place_r6f.rbxlx` and `build/Place_r6g.rbxlx`; both reached the end of the
whole flow (menu, Trial One fail, retry, clear, hub, Trial Two, hub) on Studio's
emulated phone (HUD root 568 x 320) with the console showing no script errors
at the end of loop 2. A last small fix (item 9 below) is in
`build/Place_r6h.rbxlx`, which passed `scripts/check.sh` but was not looped a
third time.

## 1. Retry camera pitched at the ceiling (round 6 item 1)

- **Seen:** fail, retry, clear, win, hub, four times in a row. The camera pitch
  drifted -15.00 -> +17.19 -> +32.65 -> +52.37 -> +68.79 degrees, about 15 to 32
  degrees more per fail and retry.
- **Cause:** `TrialEffects` and `TrialRide` added their hit kick and carriage
  sway with `camera.CFrame = camera.CFrame * offset` after the default camera
  had already run. The default Roblox camera reads `camera.CFrame` back the next
  frame, so every hurt and every retry kept the last pitch.
- **Fix:** new `src/client/Trial/TrialCamera.luau` owns every trial camera
  offset. It restores the clean base frame before the default camera runs
  (`onPre` at `Camera + -1`), saves the clean frame again after (`onPost` at
  `Camera + 1`) and applies each provider offset once. `TrialEffects` and
  `TrialRide` now return an offset CFrame and register with `TrialCamera.add`.
- **Proof:** the four-cycle run above on `Place_r6b.rbxlx`: pitch stayed
  -15.00 at every sample, console errors `[]`. `tests/craft.spec.luau` checks
  the bind priorities, the `camera.CFrame == shown` guard and that neither
  effect module writes `camera.CFrame = camera.CFrame *`.

## 2. Silt, Loam and Moth rebuilt (round 6 item 2)

- Silt 7 -> 12 parts (body, hem, hood, visor, 2 Neon marks, 2 shoulders, 2 arms,
  2 legs), Loam 8 -> 16 (adds brow, 2 fists, hump; Limestone limbs, Slate hump,
  SmoothPlastic fists), Moth 5 -> 11 (body, abdomen, head, 2 upper wings, 2 lower
  wings, 2 antennae, 2 eyes). `TrialEnemyAnim` gained leg stride and lift,
  shoulder swing, visor follow, fist follow, hump breath, wing pairs with lag
  and antenna twitch; a hit squash on the body that restores on reset.
- Parts were paid for in `TrialTrain` (bogie wheels 8 -> 4, ceiling arches 9 -> 5,
  rack brackets 6 -> 4, -10 parts) and by raising the arena cap 190 -> 240.
- Not verified by eye on a phone: the rebuild is checked by part and pose tests
  and by the arena counts, not by a close-up screenshot.

## 3. Cutscene frames (round 6 item 3)

Work done in this round:

- Ceiling light rows in `CutsceneCarriage` were 7 x 7.5 stud Neon slabs that
  blew out to white and hid the carriage ceiling. They are now 7 x 2.4 bars in
  a lower cool white.
- Interior avatar shots re-framed after a 15-shot photo capture: `WindowIn`
  lands further back (no face fill), `Hero` arcs from that landing point to a
  true over-shoulder at (1.6, 46.6, -2.4) with the avatar in the lower right,
  `Tunnel` holds about 6 studs from the face instead of 3.
- Timing, cues and audio are untouched; `tests/cutscene.spec.luau` passes.

Not done, and still true: the harbour giant, the watcher rows and the city
silhouettes are simple blocky cut-outs; the Toll frame is still flat. These
shots need mesh or sculpted geometry, not another camera pass.

## 4. Hub life (round 6 item 4)

- New slow works trolley (3 parts, no light): it creeps 8.5 studs out of the
  tunnel mouth, dwells by the wing lamp and slips back on a 40 s eased loop with
  a faint bob while it moves.
- Vending kiosk front buzzes and does a hard flicker now and then. Vent steam
  rate breathes with short puffs. Ticket window light, embers, signal lens and
  shafts were already animating in round 5.
- Handoff: menu to trial already goes through `exitThroughVeil`; loop 1 and 2
  show no pop on menu, trial, fail card, hub or ledger transitions. No change.

## 5. Phone layout (round 6 item 5)

- Touch buttons raised: READ 106 x 48, KIOSK 88 x 48, SEARCH 76 x 48, BATON
  92 x 92 (was 80), FLARE 56 to 72, BANDAGE 92 x 52 (was 80 x 48), PAUSE 54
  (was 48). `TrialLayout.validate` now rejects any touch action button under
  48 px.
- **Bug found:** on a 568 x 320 phone the scenario card could not show its
  8-line longest page (117 px needed against 108 px available after the READ
  row), so the last line clipped. Fixed: in landscape touch the READ, KIOSK and
  SEARCH row sits under PAUSE at the top right and the card starts right under
  the top bar at the left. Portrait keeps the row above the card.
- **Bug found:** the PACK button was an 82 x 26 strip at `W - 92, H - 40` that
  overlapped the BATON hit area and swallowed taps; it also sat under the pack
  panel. It is now a layout rect (92 x 48) directly above BANDAGE, validated
  for overlap, and the pack panel ends clear of it.
- **Bug found:** the quiet line (trial start, save warning) was placed over the
  PACK button on touch and, when long, ran across the card and buttons. The
  notice rect moved above PACK and is clamped to the screen; the quiet label
  shrinks its text to fit its rect.
- **Bug found (tests):** after the row moved, SEARCH overlapped FLARE on a
  568 x 276 browser-chrome screen. FLARE is now clamped to the gap below the
  row.
- New `TrialLayout.safeArea(W, H, insets)` and tests for notch and rounded
  insets at 568 x 320, 749 x 388 and 1280 x 720: layout clean, every thumb
  button at or above the 48 px target, corners held by the move pad and swing
  cluster.
- **Real-device proof (Studio device emulation, phone 568 x 320):**
  `v6_phone_568_hud`, `_strike`, `_flare`, `_pack`, `_kiosk` show the touch HUD,
  the BATON tap, the FLARE tap (flare 3 -> 2), the pack panel with CLOSE and USE
  FLARE fully on screen, and the Conductor's Cabinet modal fully on screen. The
  capture is 587 x 411 including the Roblox top bar and the device frame; the
  HUD root itself measured 568 x 320.
- **Not proven by screenshot:** 749 x 388 and 1280 x 720. Studio's device
  manager kept reloading the single saved custom device at 568 x 320 after a
  restart, so those two sizes rest on the layout tests only.

## 6. Other fixes from the phone-size loops

- Quiet notice overlapped PACK and spilled over the card (see item 5).
- Earlier round 6 test failures that were real layout faults (SEARCH/FLARE on
  568 x 276, card header test for the landscape row) are listed in item 5.

## 7. Still open

- A real phone was never used. Touch feel, safe-area values reported by iOS and
  Android, and the notch geometry come from Studio emulation and tests only.
- Cutscene hero frames for harbour, giant, watcher rows and Toll (item 3).
- Enemy silhouettes were not reviewed in a close-up at phone size.
- `tools/_csp.py` is a temporary capture helper and must be deleted before the
  commit if it is still present.
