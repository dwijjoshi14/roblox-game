# Round 22: the hub board in frame, the board proof, and the one shot handoff

Round 21 proved the card state fix, the replay proof, the frame numbers and two
green loops on BUILD 21. Round 22 does three jobs: it puts the record board in
the hub camera so a player reads it at 1280 x 901 from the join frame, it
closes the board proof against the live build, and it smooths the handoff from
the loading screen into the cutscene and from the cutscene into Trial One. No
audio id, cutscene shot timing, trial timer or balance number, hover fix or
Lenovo setting was touched. Lighting grade values are unchanged.

## 1. The hub board in frame

Measured first, in Studio Play on the round 21 build: the record board hung on
the hall wall at (4, 3.0, -10.94) under the clock, 28 to 38 studs from the
camera. Its paper was 40 px wide at the resting frame and left the frame as the
camera trucked east, and the frame was clear of cover (raycast hit
`RecordPaper`). A 2.5 stud ticket 30 studs away cannot be read.

What changed:

- `MenuHub.luau`: the board moved to the hall wall bay between the trials
  board and the wall lamp, at (-4.0, 3.0, -10.94), and is built at
  `BOARD_SCALE = 2` (frame 6.4 x 5.4, paper 5.0 x 4.0, header rule and sill
  scaled with it). The paper SurfaceGui uses `PixelsPerStud = 50` so the
  canvas stays 250 x 200 px and the round 20 layout of title, header band with
  pips, two trial blocks, Marks block and patron band is untouched.
- The canvas ground is now the board's own dark enamel (`RecordGround`,
  #0B1D2E) with warm paper type, gold rules and gold purse. Reason, tested in
  Studio Play: ink (#14141A) on the lit cream ticket rendered at the paper's
  own brightness under the hall lamp and vanished at the live distance (also
  at `LightInfluence` 0.35 and 0.05), while light type on the board's enamel
  bands read cleanly. Gold #FFC857 and the SEAL bands are the same values.
  GUI only, one Frame, no new part or light.
- `MenuStation.luau`: the rubbish bin moved from (-2.8) to (1.8) so it no
  longer stands in front of the patron band from the hub camera.
- `MenuScene.luau`: `CAMERA_KEYS` is now a slow drift in front of the hall
  wall instead of the east truck: (-7.4, 4.5, 1.9) to (-4.6, 4.2, 0.4) to
  (-1.8, 4.2, 0.8) to (-4.8, 4.5, 2.3), looking at (-7.2, 2.35, -10.9),
  (-7.7, 2.3, -10.9), (-8.0, 2.35, -10.9), (-7.4, 2.35, -10.9). Same 56 s
  loop, same eased keys, push in, arc drift, breath, kick and roll, same 2.6 s
  push through the gold window gate at spawn and the same 42 to 55 degree view.
  The board sits right of centre for the whole cycle.
- `MenuUI.luau`: `buildStamp.Text = "BUILD 22"`.

Board in the hub camera, Studio Play on the round 22 build, camera CFrame read
at each sample and projected for a 1280 x 901 viewport, twelve samples across
one 56 s loop:

- paper rect on screen: x 53.9 to 87.2 percent, y 30.7 to 67.8 percent; never
  out of frame, never behind the title (ends about 28 percent) or the hub
  strip and buttons (start about 70 percent).
- paper width: 339 to 399 px at 1280 x 901 (1.4 to 1.6 times the 250 px
  canvas); 407 to 479 px at 1920 x 1080.
- occlusion: none at any sample (raycast to the paper centre hit
  `RecordPaper`).

## 2. The board proof at 1280 x 901

Round 19 is no longer live, so the before is the live hub as it was:

| File | Build | Pixels | What it shows |
| --- | --- | ---: | --- |
| `v21_live_1280x901.png` (before) | BUILD 21, live join | 1280 x 901 | the live hub camera facing the east wing; the board is out of frame |
| `v20_board_after_1280_hub.png` (reference) | round 20 Studio Play, desktop pane | 1271 x 860 | the board at close camera, round 20 canvas, the only readable board proof of that round |
| `v21_live_1920x1080.png` (before) | BUILD 21, live join | 1920 x 1080 | same hub from the desk at 1920 |
| `v22_live_1280x901.png` (after) | BUILD 22, live join | 1280 x 901 | the live hub camera with the whole board panel in frame and BUILD 22 bottom right |
| `v22_live_1920x1080.png` (after) | BUILD 22, live join | 1920 x 1080 | same join at 1920 |

Studio Play still cannot produce an exact 1280 x 901 client (150 percent
display scale, pane 1911 x 942 physical, viewport 1274 x 628 logical, and the
custom 1280 x 901 device is not listed in the device bar), so the exact
1280 x 901 stills are the live Player joins. In the 1280 x 901 live still the
paper is about 365 px wide, from x 720 to 1085 and y 310 to 625 and the header, the pips, both trial blocks, the
Marks block and the patron band all read.

## 3. The handoff pass

The boot sequence is loading screen, cutscene, Trial One; the hub menu hands
straight to the trial through its own veil. Round 22 closes the two gaps that
showed the world for a few frames:

- `FlowController.luau`: when FlowState route `Cutscene` arrives (before the
  loading screen's 0.5 s fade out), `holdBlackForCutscene()` puts up a black
  ScreenGui `CutsceneHold` (DisplayOrder 55). It is removed the frame the
  cutscene screen `CutsceneGui` exists, or after a 1.2 s guard. A `Menu` route
  clears it.
- `CutsceneService.luau`: the cutscene screen, whose black backdrop starts at
  full black, is now created before `scene:build()`, so the scene build
  happens under black. After the last shot, `holdForTrialArrival()` puts up a
  second `CutsceneHold` (DisplayOrder 45) and removes it the frame the trial
  HUD's arrival wash (`SceneWash`) is visible, or after 1.5 s.

Measured in Studio Play on the round 22 build (per frame monitor, desktop pane
1911 x 942, viewport 1274 x 628; table in `performance-budget.md`, Round 22):

- loading screen to cutscene: route Cutscene 6.03 s, loading screen gone
  6.73 s, cutscene screen up with a black backdrop 6.80 s; the hold cover is
  under the cutscene screen for 0.07 s, so no frame shows the world.
- cutscene to Trial One: cutscene screen gone 103.24 s, route Playing 103.30 s,
  trial arrival wash visible 103.33 s (the hold carries 0.09 s), then the
  existing 0.55 s lift off black. The round 22 build before this fix showed
  the trial world for 0.14 s (cutscene screen gone 102.88 s, wash 103.02 s).
- frame time across the handoff: cutscene last 2 s average 16.77 ms, worst
  23.5 ms; the 0.5 s hold average 15.96 ms, worst 24.8 ms; the next 1.5 s
  average 17.78 ms, worst 40.5 ms (one frame as the trial scene builds);
  2 to 8 s after the handoff average 16.77 ms, worst 18.8 ms.

Stills at the handoff moments (Studio Play, viewport crop 1900 x 782, JPEG
frames from a 0.28 s desktop grab, so they are soft):
`v22_handoff_1_loading.png`, `v22_handoff_2_black_hold.png`,
`v22_handoff_3_cutscene_fadeup.png`, `v22_handoff_4_cutscene_last.png`,
`v22_handoff_5_black_hold.png`, `v22_handoff_6_trial_arrival_wash.png`,
`v22_handoff_7_trial_one.png`.

## 4. Checks, loops, publish

- stylua: clean.
- `scripts/check.sh`: ALL CHECKS PASSED, 0 errors, 0 warnings. Budget lines
  unchanged: menu 375 parts, 12 lights, 8 emitters, 10 beams; trial arena 163;
  trial train 230; cutscene set 376; all within 450 / 12 / 8 / 14 / 32 MiB.
- `rojo build -o build/Place_r22.rbxlx` from the final source.
- Two full Studio Play loops on `build/Place_r22.rbxlx`, desktop, viewport
  1274 x 628: loop a: Trial One 104.5 s, fail card 127.8 s, RETRY, win card 140.6 s, marks 40 to 185, clears 1, hub 144.2 s, THE LEDGER, CONTINUE to Trial Two, clear 245 to 485, DECLINE minus 20 to 465, hub 170.6 s; loop b: Trial One 104.9 s, fail card 129.4 s, RETRY, win card 141.8 s, marks 40 to 185, clears 1, hub 145.4 s, THE LEDGER, CONTINUE to Trial Two, clear 245 to 485, DECLINE to 465, hub 171.0 s. Console errors: [] in both. Stills `v22_loopa_*`
  and `v22_loopb_*` (1911 x 942) plus `v22_hub_loopa_final.png`.
- Published to place 72188282576032 with "Update existing experience",
  MERIDIAN picked, no new place. Publish flow: File menu, then Publish As at 100,669; the experience picker showed MERIDIAN; the place picker showed "Overwrite or add a new place to MERIDIAN" and the existing MERIDIAN place was picked (not "Add as a new place"); Overwrite; "Grant Permissions and Publish"; then "MERIDIAN is ready to test!". The Studio window title changed from Place_r22.rbxlx to MERIDIAN - Roblox Studio.
- Live join: the Player on place 72188282576032 at 1280 x 901 and 1920 x 1080 reads BUILD 22 bottom right in `v22_live_1280x901.png` and `v22_live_1920x1080.png`. The hub strip read "NO BEST TIME, CLEARED 1 TIMES, MARKS 275"; the board read THE RECORD, CLEARED 1 TIMES on both trial blocks, MARKS 275 and PATRON MARK // LAMPLIGHTER. The live Player renders the 3D scene soft at these window sizes (the client drops its render resolution): the header, both clear counts, the Marks block and the patron band read at 1280 x 901; the two smallest canvas lines (trial name at 8 px, best time at 9 px) are soft.

## Which still is which build

- `v22_live_1280x901.png` (1280 x 901), `v22_live_1920x1080.png` (1920 x 1080):
  BUILD 22, live join of place 72188282576032.
- `v22_board_before_r21_live_1280x901.png` (1280 x 901) is a copy of
  `v21_live_1280x901.png`: BUILD 21, live join, the before.
- `v22_board_reference_r20_1271x860.png` (1271 x 860) is a copy of
  `v20_board_after_1280_hub.png`: round 20 Studio Play, desktop pane, the
  board reference. The round 20 close and full stills (1271 x 860 each) are
  the same build.
- `v22_loopa_*`, `v22_loopb_*`, `v22_hub_loopa_final.png` (1911 x 942):
  BUILD 22, Studio Play, desktop pane.
- `v22_handoff_*.png` (1900 x 782 viewport crop of a 1920 x 1200 desktop
  grab): BUILD 22, Studio Play.

## Weakest thing left

Two things. The hub title lockup overlaps the board's top left corner: the
thin "HARBOR LINE 21:07" line crosses the board frame's upper left edge at
1280 x 901. And in the live Player the 3D scene renders soft at 1280 x 901 and
1920 x 1080, so the two smallest canvas lines (trial name at 8 px, best time
at 9 px, 12 to 14 px on screen) are soft there while the header, the clear
counts, the Marks block and the patron band read. The next step is a bump of
those two text sizes (8 to 10 and 9 to 11 px) inside the same layout and a
repeat of the live join. Also open: a real phone run, since every frame number
this round is Studio Play on the desktop pane.
