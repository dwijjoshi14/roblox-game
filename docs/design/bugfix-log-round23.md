# Round 23: board legibility live, a clean hub title, and the film pass

Round 22 put the record board in the hub camera at 1280 x 901 with the dark
enamel ground and closed the handoff. Round 23 does three jobs: it makes the
board canvas and its two small lines read sharp in the live Player, it clears
the hub title from the board frame, and it gives the hub shot and the cutscene
finish more light, depth and one last beat. No audio id, cutscene shot timing,
trial timer or balance number, hover fix or Lenovo setting was touched.
Lighting grade values are unchanged (Voxel, Brightness 2.6, ClockTime 0,
ExposureCompensation 0.08, EnvironmentDiffuseScale 0.85, FogStart 56, FogEnd
500, gradeBrightness 0.12, TrialGrade 0.07, goldTarget 0.45).

## 1. Board legibility in the live Player

Finding from round 22: the paper SurfaceGui was a 250 x 200 px canvas
(`PixelsPerStud = 50` on a 5.0 x 4.0 stud face) drawn onto a 365 px wide paper
on a 1280 x 901 screen, so the live Player upscaled the whole panel 1.46 times
and the two smallest canvas lines (trial name 8 px, best time 9 px, about 12
to 14 px on screen) went soft.

What changed in `MenuHub.luau`:

- The canvas is now 500 x 400 px: `addSurface(paper, 200 / BOARD_SCALE)` with
  BOARD_SCALE 1.65 gives `PixelsPerStud` 121.21 on the 4.125 x 3.30 stud paper
  (2.5 x 2.0 studs times scale), so the live Player draws the canvas at 0.6 to
  0.9 of its own pixels instead of upscaling it. Every layout number is the
  round 22 number times two, so the 250 x 200 layout and its proportions are
  unchanged: 500 x 400 ground, 20 px pinstripe, header band at (20, 16) 460 x
  44 with pips at x 42 and 458, trial blocks at y 70 and 142, rules at y+64,
  Marks at y 216, patron band at (24, 302) 452 x 68.
- Sizes, canvas px (before -> now): title 11 -> 24, trial name 8 -> 22, best
  time 9 -> 22, cleared count 12 (10 when long) -> 24, Marks 14 -> 28, patron
  line 8 -> 20, patron mark 10 -> 22. The best time moved from the name line
  to the cleared count line (count left, best time right), because at 22 px a
  name and a best time do not fit on one 444 px line: "TRIAL TWO: THE LONG
  PLATFORM" alone is 289 px wide. Ink, gold #FFC857, the SEAL bands and the
  dark enamel ground are the same values.
- Text bounds read back in Studio Play on the round 23 build, canvas px:
  title 161 in 460, trial one name 206 in 444, cleared 222 in 252, best 155 in
  188, trial two name 289 in 444, cleared 232 in 252, best 124 in 188, Marks
  180 in 444, patron line 188 in 444, patron mark 274 in 420. No line is wider
  than its box.

Line height on screen = canvas TextSize x (paper screen width / 500):

| Line | Canvas px | At 1280 x 901, paper 299 to 368 px | At 1920 x 1080, paper 358 to 441 px |
| --- | ---: | ---: | ---: |
| Title THE RECORD | 24 | 14.4 to 17.7 px | 17.2 to 21.2 px |
| Trial name | 22 | 13.2 to 16.2 px | 15.8 to 19.4 px |
| Best time | 22 | 13.2 to 16.2 px | 15.8 to 19.4 px |
| Cleared count | 24 | 14.4 to 17.7 px | 17.2 to 21.2 px |
| Marks | 28 | 16.7 to 20.6 px | 20.0 to 24.7 px |
| Patron carry line | 20 | 12.0 to 14.7 px | 14.3 to 17.6 px |
| Patron mark | 22 | 13.2 to 16.2 px | 15.8 to 19.4 px |

Round 22 for comparison: name 8 px on the 250 canvas was 11.7 px on a 365 px
paper, best time 13.1 px, both upscaled 1.46 times. The paper width range
above is the camera projection over the 56 s loop.

Measured in the live join stills on place 72188282576032: the blue paper is
410 px wide at 1280 x 901 (canvas 500 px drawn at 0.82, downscaled, not
upscaled) and 468 px wide at 1920 x 1080 (0.94). On screen at those join
frames:

| Line | Canvas px | Live join 1280 x 901 | Live join 1920 x 1080 |
| --- | ---: | ---: | ---: |
| Title THE RECORD | 24 | 19.7 px | 22.5 px |
| Trial name | 22 | 18.0 px | 20.6 px |
| Best time | 22 | 18.0 px | 20.6 px |
| Cleared count | 24 | 19.7 px | 22.5 px |
| Marks | 28 | 23.0 px | 26.2 px |
| Patron carry line | 20 | 16.4 px | 18.7 px |
| Patron mark | 22 | 18.0 px | 20.6 px |

## 2. The overlap fix

Two things crossed the board frame in round 22: the tagline "HARBOR LINE
21:07" (title lockup, centred) crossed the frame's top left corner, and the
panel header line "DEPARTURES // MARLOW STREET 21:07" crossed its bottom left
corner. The Watcher eye sat over the frame's top right corner as well.

What changed:

- `MenuScene.luau`: every `CAMERA_KEYS` look point moved 1.5 studs left and
  0.1 down: (-8.7, 2.25, -10.9), (-9.2, 2.2, -10.9), (-9.5, 2.25, -10.9),
  (-8.9, 2.25, -10.9). The camera positions, 56 s loop, eased keys, push in,
  arc drift, breath, kick, roll, intro push and 42 to 55 degree view are the
  same. The board sits in the right third and more of the hall wall shows.
- `MenuHub.luau`: `BOARD_SCALE` 2 -> 1.65 so the frame fits the clear band
  left by the panel header line with margin.
- `MenuSky.luau`: the header block sits higher on the desktop landscape
  layout (centre 0.25 -> 0.14 of height) and its gaps tighten (8 -> 4 px above
  and below the gold rule), so the tagline clears the wall boards below it;
  the Watcher eye moved from 0.3 to 0.17 of height.

Camera projection, 120 samples over the 56 s loop after the intro, on the final
keys and scale:

| Size | Frame x | Frame y | Paper width | Crossings with tagline, panel header, save strip, eye |
| --- | --- | --- | --- | --- |
| 1280 x 901 | 60.2 to 99.3 percent | 25.2 to 69.5 percent | 299 to 368 px | 0 of 120 samples each |
| 1920 x 1080 | 58.1 to 89.4 percent | 25.2 to 69.5 percent | 358 to 441 px | 0 of 120 samples each |

Round 22 on the same test: frame x 50.0 to 93.2 percent, y 21.8 to 72.7
percent; tagline crossed in 120 of 120 samples, panel header in 107, save
strip in 40 at 1280 x 901. Proof stills: `v23_hub_t9.png` and
`v23_hub_t18.png` (Studio Play, 1911 x 942) and the live join stills.

## 3. The film pass

Nothing here adds a light or emitter (menu counts: 12 lights, 8 emitters, at
the ceiling; beams 10 -> 11 of 14; parts 375 -> 376 of 450). No grade value
changed.

- Hall wall light as the camera drifts (`MenuScene.luau`, hub update): the two
  wall lamps beside the board now ease up from 0.6 of their base as the hub
  shot settles (2.8 s in, in-out sine) and then breathe a hair with the drift
  (0.22 brightness range: 0.30 at the first frame to 0.50, plus a 0.033 swell
  on a 37 s period), bulb transparency 0.16 to 0.12. The clear beat from round
  22 still takes them to 0.72 and holds.
- One board wash beam (`MenuHub.luau`, `BoardWash`): a soft cold cone from the
  wall lamp beside the board down across the board face to a hidden anchor on
  the floor at (-3.8, 0.08, -8.9), Width0 0.5, Width1 2.1 with a 0.4 sway on a
  30 s period, transparency 0.84 to 1, LightEmission 0.35, FaceCamera. One
  Beam and one hidden 0.2 stud anchor part.
- Stronger last beat into the trial (`TrialHud.luau`, arrival): the arrival
  wash now opens with a gold seal rule (Palette.StarGold #FFC857). A 2 px line
  draws out from the centre of the black from 0 to 0.34 of the screen width in
  0.26 s, a 14 px wide soft glow with it (0.7 transparency), then both fade
  out from 0.30 to 0.56 s while the black wash lifts over 0.55 s. Two GUI
  frames and one UIGradient, no parts or lights. With the round 22 black holds
  the sequence is: cutscene last shot fades to black, hold, trial wash up with
  the seal, wash lifts.
- Frame time, Studio Play desktop pane 1911 x 942 (viewport 1274 x 628),
  RenderStepped gaps over three 12 s samples of the open hub after loop a:
  average 17.64 / 18.76 / 17.88 ms, p95 28.21 / 49.30 / 30.87 ms, p99 68.03 /
  68.23 / 73.19 ms, worst 73.58 / 81.39 / 84.53 ms, frames over 33.3 ms 19 of
  685, 36 of 644, 21 of 675. These include Studio's own editor rendering and
  are desktop numbers only; no phone run was made this round. The round 19
  phone emulator table in `performance-budget.md` stands for the phone
  viewport, and the menu budget counts are unchanged apart from one Beam and
  one 0.2 stud anchor.

Key moment stills (BUILD 23, Studio Play, 1911 x 942): `v23_hub_t0.png`
(join frame, first second), `v23_hub_t9.png`, `v23_hub_t18.png`,
`v23_hub_t27.png` (drift), plus the arrival frames from loop a and b
(`v23_arr_*.png`, `v23_seal_*.png`).

## 4. Checks, loops, publish

- stylua: clean.
- `scripts/check.sh`: ALL CHECKS PASSED, 0 errors, 0 warnings. Budget lines:
  menu 376 parts, 12 lights, 8 emitters, 11 beams, 12.0 MiB; menu touch low
  tier 374 / 12 / 8 / 11; trial arena 163; trial train 230; cutscene set 376;
  all within 450 / 12 / 8 / 14 / 32 MiB.
- `rojo build -o build/Place_r23.rbxlx` from the final source.
- Two full Studio Play loops on `build/Place_r23.rbxlx`, desktop, viewport
  1274 x 628: loop a: Trial One 104.4 s, fail card 129.4 s, RETRY, win card 141.6 s, marks 40 to 185, clears 1, hub 145.6 s, THE LEDGER, CONTINUE to Trial Two, clear 245 to 485, DECLINE minus 20 to 465, hub 171.4 s; loop b: Trial One 104.4 s, fail card 128.5 s, RETRY, win card 140.9 s, marks 40 to 185, clears 1, hub 144.9 s, THE LEDGER, CONTINUE to Trial Two, clear 245 to 485, DECLINE to 465, hub 171.5 s. Console errors: [] in both. Arrival seal probe in loop b: at the first sample after Trial One loaded, `ArrivalSeal` visible, width 0.34 of the screen, line transparency 0.47 (fading), glow 0.83, wash 0.91; hidden again by 0.58 s. Stills `v23_loopa_*`, `v23_loopb_*` (1911 x 942), `v23_seal_00.png` (the gold seal over the trial as it fades up), `v23_arr_*.png` (cutscene last shot to black).
- Publish: File menu, then Publish As; the experience picker showed MERIDIAN; the place picker showed "Overwrite or add a new place to MERIDIAN" and the existing MERIDIAN place was picked (not "Add as a new place"); Overwrite; "Grant Permissions and Publish"; then "MERIDIAN is ready to test!". The Studio window title changed from Place_r23.rbxlx to MERIDIAN - Roblox Studio. No new place was made.
- Live join: the Player on place 72188282576032 at 1280 x 901 and 1920 x 1080 reads BUILD 23 bottom right (`v23_live_1280x901.png`, `v23_live_1920x1080.png`). In both stills the board sits in the right third: the tagline "HARBOR LINE 21:07" and the panel header line "DEPARTURES // MARLOW STREET 21:07" end left of the frame, and the Watcher eye sits above it. The hub strip read "NO BEST TIME, CLEARED 1 TIMES, MARKS 275". The paper measured 410 px wide at 1280 x 901 and 468 px at 1920 x 1080 (table above). The live Player on this PC still renders the 3D pass soft: the whole hub scene (wall, bench, skyline) is soft in the stills while the UI title and strip are crisp, so the larger lines (header band, clear counts, Marks) read with effort at 1280 x 901 and better at 1920 x 1080, and the trial name and best time lines stay soft live. The same lines are sharp in Studio Play at 1911 x 942 (`v23_hub_t9.png`); `v23_live_1280_board_zoom.png` is a 2x crop of the live 1280 board for inspection.

## Which still is which build

- `v23_live_1280x901.png` (1280 x 901), `v23_live_1920x1080.png` (1920 x 1080):
  BUILD 23, live join of place 72188282576032.
- `v23_board_before_r22_live_1280x901.png` (1280 x 901) and
  `v23_board_before_r22_live_1920x1080.png` (1920 x 1080) are copies of the
  round 22 live stills `v22_live_1280x901.png` and `v22_live_1920x1080.png`:
  BUILD 22, the before (canvas 250 x 200, small lines soft, tagline over the
  frame).
- `v23_hub_t0.png`, `v23_hub_t9.png`, `v23_hub_t18.png`, `v23_hub_t27.png`
  (1911 x 942), `v23_loopa_*`, `v23_loopb_*` (1911 x 942), `v23_arr_*.png`,
  `v23_seal_*.png` (1911 x 942): BUILD 23, Studio Play, desktop pane.
- `v23_live_1280_board_zoom.png` (940 x 740): a 2x crop of the live 1280 x 901
  still's board for inspection, same build.
- `v23_handoff_*.png` are not new: the round 22 handoff stills stay in the
  folder as `v22_handoff_*.png` (1900 x 782, BUILD 22); the round 23 handoff is
  the same code plus the seal.

## Weakest thing left

The live Player still renders the 3D scene soft on this PC: the whole hub is blurred in the live stills while the UI is crisp, so the legibility gain from the 500 x 400 canvas shows in Studio Play, and in the live stills the header band, the counts and Marks read with effort while the trial name and best time lines stay soft. That softness is the client's 3D render resolution, not the canvas (the canvas is now drawn at 0.82 and 0.94 of its pixels, not upscaled). Next: check the Player graphics quality setting on the test PC and repeat the live join; if it cannot be changed, raise the board canvas to 700 x 560 px with 27 and 30 px lines so it survives a half resolution 3D pass. Also open: no phone run this round, so the hub frame time numbers are Studio desktop only.
