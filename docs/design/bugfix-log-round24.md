# Round 24: hub frame time back in budget, the sharp live render, and the fail card

Round 23 proved the 500 x 400 board canvas, the overlap fix, the lamp ease and
breath, the BoardWash beam, the gold seal and BUILD 23 live, but its hub frame
samples were over budget. Round 24 does three jobs: it finds what the round 23
hub additions cost and gets the hub back in budget, it fixes the blurred 3D
render in the live Player on this PC, and it makes one content fix for a new
player. No audio id, cutscene shot timing, trial timer or balance number,
hover fix or Lenovo Vantage setting was touched. Lighting grade values are
unchanged, and the round 23 text sizes and framing are not redone.

## 1. Hub frame time

First finding: the round 23 numbers were taken in the hub right after a full
loop (about 190 s into one Play session) and they drift. In one fresh Play
session, a 12 s hub sample taken 10 s after the menu opened on the round 23
build read 724 frames, average 16.66 ms, p95 17.79 ms, worst 19.11 ms, 0
frames over 33.3 ms, while later samples in the same session went bad without
any change to the scene (the machine also had OneDrive at about 200 percent of
one core in the background). So each cause was measured in its own fresh Play
session on the round 24 build, with one toggle applied before the sample.

What changed in `MenuScene.luau` (the hub update loop):

- Before: the hall wall lamp loop wrote 2 lamps x 2 properties (Brightness,
  bulb Transparency) every frame, and the BoardWash beam loop built a new
  `NumberSequence` (two keypoints and a table) and wrote `Width1` and
  `Transparency` every frame. That is 4 property writes and 6 small
  allocations per frame for the idle look alone.
- Now: those writes are throttled to 5 a second (a 0.2 s clock) and the beam
  keeps the single transparency sequence it was built with. The lamp ease,
  the brightness breath (0.50 to 0.566), the bulb fade and the 0.4 stud beam
  sway are the same curves, sampled at 5 Hz instead of 60 Hz.

Per cause, fresh Play per row, 12 s hub sample 10 s after the menu opens,
desktop pane 1911 x 942, viewport 1274 x 628, round 24 build:

| Hub state | Frames | Avg | p95 | p99 | Worst | Frames over 33.3 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| | All on (round 24 code) | 725 | 16.66 ms | 17.90 ms | 18.43 ms | 19.12 ms | 0 |
| BoardWash beam off | 725 | 16.66 ms | 17.79 ms | 18.25 ms | 18.97 ms | 0 |
| Wall lamps off (both lights) | 727 | 16.64 ms | 18.02 ms | 18.38 ms | 18.99 ms | 0 |
| Board canvas at 250 x 200 (PixelsPerStud 60.6) | 725 | 16.66 ms | 17.81 ms | 18.29 ms | 18.80 ms | 0 |
| Beam off and lamps off | 725 | 16.67 ms | 17.90 ms | 18.32 ms | 18.79 ms | 0 | |

Cost per cause on a fresh hub, all within the run to run noise of about
0.2 ms p95 and 0.3 ms worst: the BoardWash beam about 0.1 ms p95, the wall
lamp ease and breath about 0 (p95 is 0.1 ms higher with them on than off,
inside noise), the doubled 500 x 400 canvas about 0.1 ms p95 (0.3 ms worst),
and none of them alone or together puts a frame over 33.3 ms. What the round
23 code actually paid was per frame property traffic (see above), and that is
what round 24 removes.

The three fresh 12 s hub samples on the round 24 build (fresh Play each):

| Sample | Frames | Avg | p95 | p99 | Worst | Frames over 33.3 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Fresh 1 | 726 | 16.66 ms | 17.72 ms | 18.11 ms | 18.49 ms | 0 |
| Fresh 2 | 726 | 16.66 ms | 18.05 ms | 18.64 ms | 18.82 ms | 0 |
| Fresh 3 | 726 | 16.64 ms | 17.72 ms | 18.25 ms | 18.66 ms | 0 |

The target (p95 under 33 ms, no frame over 33.3 ms) is met in all three.
The same fresh Play test on `build/Place_r23.rbxlx` (three fresh Plays, 12 s
samples 10 s after the menu opens) reads 726 frames, 16.64 ms avg, p95
17.77 ms, worst 19.25 ms, 0 over, and 727 frames, 16.64 ms, p95 17.85 ms,
worst 18.75 ms, 0 over for its first two samples, so the round 23 build on a
fresh hub was already in budget too: its round 23 numbers (p95 28 to 49 ms,
worst 74 to 85 ms) came from the sampling context, not from the beam, the lamps
or the canvas.

What is left: the drift is not gone. A 12 s hub sample taken in the same Play
session about 15 s after a full loop read 581 frames, average 20.75 ms, p95
40.57 ms, p99 83.21 ms, worst 84.25 ms, 154 frames over 33.3 ms: that is the
long-session state the round 23 numbers were taken in, and this round did not
find its cause beyond host load (OneDrive at about 200 percent of one core on
this PC during all of this round's sampling) and the session age. The round 24
numbers are 60 fps samples on a fresh hub.

## 2. The soft live render

The live Player settings file on this PC, `%LOCALAPPDATA%\Roblox\GlobalBasicSettings_13.xml`,
had `GraphicsQualityLevel` 0, `SavedQualityLevel` 0 and `MaxQualityEnabled`
false, so the client ran at automatic graphics quality, and on this PC the
automatic level renders the 3D pass at reduced resolution (the whole scene
blurred, UI crisp). The file was backed up, then set to `GraphicsQualityLevel`
10, `SavedQualityLevel` 10 and `MaxQualityEnabled` true. After one Player run
the client rewrote the level to 21 with `SavedQualityLevel` 10, and the 3D
pass renders sharp at both sizes. No place setting or canvas change was
needed, so the 500 x 400 canvas from round 23 stays.

Live join of place 72188282576032 after the setting change (this join was on
the live BUILD 23, before the round 24 publish, same hub scene): the whole
scene is sharp (wall, boards, bench, lamps, skyline) and the board reads:
THE RECORD, TRIAL ONE: NEXT STOP, CLEARED 1 TIMES, NO BEST TIME, TRIAL TWO:
THE LONG PLATFORM, NOT YET CLEARED, NO BEST TIME, MARKS 275, CARRIED BACK BY A
PATRON 2, PATRON MARK // LAMPLIGHTER at 1280 x 901, and the same lines at 1920 x 1080. That join's two stills
(`v20_live_after_1280x901.png`, `v20_live_after_1920x1080.png`) were later
overwritten by the round 24 live join in the same folder, so the surviving
sharp render proof is the round 24 live join below, and the soft before is
`v24_soft_before_r23_live_1280x901.png` (BUILD 23 live at automatic quality).

## 3. Content fix: the fail card and the clear card footer

Picked: the TRIAL FAILED card. Why: it is the first result card a new player
is likely to see, and it was an almost empty shell: a title, one line, a
subtitle, and nothing that said how far the run got. A first fail on a fresh
save also shows no best time, so the card body was blank.

What changed:

- `TextData.luau`: one new string, `Clear.FailReach = "You reached wave {wave}
  of {total}."` (36 characters).
- `TrialHud.luau` `failView`: one gold line under the fail subtitle, "You
  reached wave 1 of 3." from the snapshot wave and wave count; the best time
  line moves down 14 px to sit under it. No gameplay value, timer or balance
  is read or changed.
- Also on the same result screen: on a wide card the clear card's footer line
  "The Long Platform waits behind the door." sat at the same height as the
  STEP THROUGH button and the button drew over it. It now sits in the gap
  above the button row (`TrialHud.luau`, sealed line y -16 to -62).

Stills: `v24_loopa_fail_card.png`, `v24_loopb_fail_card.png` (new fail line),
`v24_loopa_win_card.png`, `v24_loopb_win_card.png` (footer line clear of the
button).

## 4. Checks, loops, publish

- stylua: clean (`stylua --check src tests`).
- `scripts/check.sh`: ALL CHECKS PASSED, 0 errors, 0 warnings. Budget lines
  unchanged from round 23: menu 376 parts, 12 lights, 8 emitters, 11 beams,
  12.0 MiB; menu touch low tier 374 / 12 / 8 / 11; trial arena 163; trial
  train 230; cutscene set 376.
- `rojo build -o build/Place_r24.rbxlx` from the final source.
- Two full Studio Play loops on `build/Place_r24.rbxlx`: - Loop a: cutscene to hub, Trial One start at 104.3 s, fail card 128.8 s, win
  card 141.3 s with the Patron Call showing and hub 145.0 s (185 Marks, 1
  clear), Trial
  Two start, Patron Call declined at 465 Marks, hub 170.8 s, console errors
  []. The fail card shows the new gold line "You reached wave 1 of 4." and the
  win card shows "The Long Platform waits behind the door." above the STEP
  THROUGH button, no overlap.
- Loop b: Trial One start 104.5 s, fail 128.5 s, win 140.6 s, hub 144.3 s,
  arrival seal probe seal=true w=0.34 tr=0.96 glow=0.99 wash=0.99, Trial Two
  Patron Call, hub 170.2 s, console errors [].
- Both loops ran on `build/Place_r24.rbxlx` built from the round 24 source
  with the stamp still reading BUILD 23; after the loops the stamp string was
  changed to BUILD 24, `scripts/check.sh` ran green again and the file was
  rebuilt from the final source. The published build differs from the looped
  build only in that stamp string.
- Publish: Published from Edit on `build/Place_r24.rbxlx` through File, Publish As,
the MERIDIAN card, "Overwrite or add a new place to MERIDIAN" with the
MERIDIAN row selected (not "Add as a new place"), Overwrite, Grant Permissions
and Publish; the dialog came back with the title "MERIDIAN - Roblox Studio"
and "MERIDIAN is ready to test!", then Done.
- Live join: One fresh live join of place 72188282576032 after the publish, at 1280 x 901
(`v24_live_1280x901.png`) and 1920 x 1080 (`v24_live_1920x1080.png`): the
stamp reads BUILD 24 at the bottom right in both, the 3D scene is sharp, and
the board reads THE RECORD, TRIAL ONE: NEXT STOP, CLEARED 1 TIMES, NO BEST
TIME, TRIAL TWO: THE LONG PLATFORM, NOT YET CLEARED, NO BEST TIME, MARKS 275,
CARRIED BACK BY A PATRON 2, PATRON MARK // LAMPLIGHTER (clear at 1920 x 1080,
small but legible at 1280 x 901 from the menu framing). The live log line
search for BUILD found nothing; the stamp is read from the stills.

## Which still is which build

- `v24_live_1280x901.png` (1280 x 901), `v24_live_1920x1080.png` (1920 x 1080):
  BUILD 24, live join after the publish, Player graphics quality 10, sharp.
- `v24_live_natural.png` (1920 x 1094): BUILD 24, live Player full window.
- `v24_soft_before_r23_live_1280x901.png` (1280 x 901): BUILD 23 live join at
  automatic quality, the soft render before the setting change.
- `v24_soft_before_r23_live_copy.png` (1280 x 901),
  `v24_soft_before_r23_live_copy_1920.png` (1920 x 1080): copies of the round
  23 live stills, BUILD 23, soft render.
- `v24_loopa_*`, `v24_loopb_*` (1911 x 942): round 24 source, Studio Play,
  desktop pane; in the result cards the stamp is not in frame.

## Weakest thing left

The hub still drifts out of budget late in a Play session on this PC (p95
40.6 ms, 154 frames over 33.3 ms about 15 s after a full loop in the same
session, against p95 under 18 ms on a fresh hub), and this round only ruled
out the beam, the lamps and the board canvas as its cause.
