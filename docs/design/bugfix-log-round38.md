# Round 38: designed Route and Trials boards, brighter save strip

Stamp: BUILD 38. A fresh live join reads BUILD 38 at 1280x901 and 1920x1080.
Round 37 numbers are the baseline. Arc geometry, cold stars, gold star halo,
Watcher iris, bench and round 36 board frames are unchanged. No new part,
light, emitter, beam, asset or texture is added.

## 1. Route Board and Trials Board

Round 37 left the two boards as flat navy panels with small dim type. Both now
use the Record board language in `MenuStation.luau`:

- SurfaceGui resolution rises from 60 to 96 pixels per stud: 461 x 307 canvas
  pixels for the Route Board and 403 x 307 for the Trials Board.
- Board parts change from `#071129` to enamel `#0F384C`. The canvas ground is
  near-black `#050A12`, with a gold pinstripe inset, the same seal-blue
  `#1C5F82` header band and gold outline as the Record board, and gold diamond
  pips. The Trials header bar changes from brass to gold to match the Route
  header and Record header rule.
- Type is stepped in size and weight: Holo gold board header (38 canvas px on
  Route, 36 on Trials), Holo white route/trial names (28 / 24), Mono white
  detail or status (20 / 17), and Mono 19 for the Harbor Line meta row. Active
  Harbor Line rows keep the existing warm text accent.
- The Trials header splits into large `TRIALS` and the Mono kicker
  `//  DESTINATIONS`; the wording is unchanged. Route rows split into name and
  detail at the existing double space, and trial rows at the colon. Gold rules
  separate the rows like the Record ticket blocks.

The old dim cells in the footer also came from the v37 stills: the departures
line and save strip (`NO BEST TIME`, `CLEARED 1 TIMES`, `MARKS 275`) used
0.3 transparency and 11 px desktop type. `MenuUI.luau` now uses 0.12
transparency for both and 12 px save cells on desktop; compact phone keeps
9 px. This is the next weakest opening look item chosen from the v37 stills.

### Before and after, board text luma against panel luma

Mean glyph luma and panel luma are measured from the live stills at s0 with
luma `0.2126 R + 0.7152 G + 0.0722 B`. Glyph pixels are the lit text pixels
above luma 105 inside each board; panel luma is the 20th percentile of the
board interior. Contrast is mean row glyph luma divided by panel luma. Header
luma is reported separately.

| Size | Board | Panel luma before -> after | Header luma before -> after | Row luma before -> after | Row contrast before -> after | Header height before -> after | Row height before -> after |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1280x901 | Route | 17.8 -> 14.1 | 132.6 -> 138.0 | 129, 124, 120 (avg 124.0) -> 134, 138, 130 (avg 133.9) | 7.0 -> 9.5 | 9 -> 16 px | 8 -> 11, 12, 12 px |
| 1280x901 | Trials | 20.2 -> 14.1 | 128.9 -> 135.9 | 127, 123, 122 (avg 124.0) -> 143, 135, 123 (avg 133.9) | 6.1 -> 9.5 | 9 -> 15 px | 7, 7, 8 -> 10, 12, 10 px |
| 1920x1080 | Route | 16.7 -> 14.1 | 131.2 -> 136.7 | 129, 123, 119 (avg 123.9) -> 134, 140, 131 (avg 135.3) | 7.4 -> 9.6 | 11 -> 19 px | 9, 10, 10 -> 13, 14, 16 px |
| 1920x1080 | Trials | 19.0 -> 14.1 | 131.1 -> 135.1 | 128, 124, 121 (avg 124.2) -> 141, 138, 125 (avg 134.6) | 6.5 -> 9.5 | 10 -> 18 px | 8, 9, 9 -> 13, 15, 12 px |

On-screen type steps after the change:

| Size | Board header (Holo gold) | Route / trial name (Holo) | Detail / status (Mono) |
| --- | ---: | ---: | ---: |
| 1280x901 | 16 px Route, 15 px Trials | 10 to 12 px | 7 to 8 px |
| 1920x1080 | 19 px Route, 18 px Trials | 13 to 16 px | 8 to 9 px |

The header is now clearly taller than the row names at both sizes, and the
Mono detail sits below them. The Record board row glyph luma measured about
144 on the same stills; the new left-board rows average 134 to 135 and peak
at 139 to 154, so the three boards read as one set. Header luma ratio rises
from 6.4 to 7.9 before to 9.6 to 9.8 after. At 1280x901 the third Route row
and the upper Trials board edge sit close to the bench in the camera frame,
but all text is readable; the bench does not cover any row at 1920x1080.

## 2. Budget and checks

| Scene | Parts / 450 | Lights / 12 | Emitters / 8 | Beams / 14 | Status |
| --- | ---: | ---: | ---: | ---: | --- |
| Menu scene (default) | 412 | 12 | 8 | 11 | OK |
| Menu scene (touch low tier) | 410 | 12 | 8 | 11 | OK |
| Trial arena (10 Silt) | 163 | 9 | 3 | 0 | OK |
| Trial train (8 Loam) | 230 | 6 | 3 | 0 | OK |
| Cutscene set | 376 | 12 | 8 | 6 | OK |
| Place.rbxlx assets | - | - | - | - | 9 mesh parts, 8 SurfaceAppearances, 26 texture ids, 34.7 MiB at 512 |

Round 37 baseline: menu 412, touch 410, lights 12, emitters 8, beams 11. The
work changes type, colour, frames and SurfaceGui resolution only; counts stay
the same. `stylua` is clean and `scripts/check.sh` passes with 0 errors and
0 warnings.

## 3. Held round 37 results

Phone probe, Studio Play viewport 568x378, Place_r38, 5 samples:

- GUI arc stars x 20..174 (154 px wide), y 41..84 (43 px tall); left 20 px,
  top 41 px. Halo x 121..181, y 32..92; gap 29 px.
- World arc hidden 9 of 9 named parts; 0 occluded of 35 star ray checks in
  every sample; 0 console errors.

Phone frame time, Studio Play, 12 s client RenderStepped sample, fresh hub:

| Sample | Frames | Avg | p95 | p99 | Worst | Over 33.3 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Round 37 phone 568x320 fresh hub | 685 | 16.66 ms | 17.75 ms | 18.41 ms | 22.19 ms | 0 |
| Round 38 phone 568x320 fresh hub | 685 | 16.67 ms | 17.72 ms | 18.28 ms | 26.23 ms | 0 |

Cold star edge 2 px falloff from the v38 stills stays smooth:

| Sample | Luminance outward every 2 px | Max 2 px step |
| --- | --- | ---: |
| 1920x1080 S4 | 139, 137, 129, 112, 96, 80, 55, 39, 28, 21, 21, 20 | 24.7 |
| 1920x1080 S3 | 142, 138, 131, 120, 106, 89, 81, 63, 47, 34, 27, 20 | 17.6 |
| 1280x901 S4 | 144, 141, 126, 112, 90, 74, 48, 31, 20, 20 | 26.1 |
| 568x320 S4 | 217, 202, 143, 107, 60, 26, 21, 21 | 59.3 |
| 568x320 S3 | 189, 178, 151, 104, 69, 38, 23, 22 | 47.4 |

All profiles fall monotonically with no hard edge or ring. The gold star and
its halo are unchanged and remain the only warm light point in the sky. The
Watcher iris code is unchanged: opaque `#124A70` fill with a 2 px cyan ring,
and it reads clearly in the v38 stills.

Desktop left clearance stays above 20 px across the five stills: arc bright
body left edge 33 to 37 px at 1280x901 and 238 to 240 px at 1920x1080; the
soft rim adds about 10 px and 13 px each side, so the outer left is about 23
to 27 px and 225 to 227 px. Gold halo gap and arc width match round 37. All
10 desktop stills show the bench with steady slats, gaps, arm posts, trim and
sheen; no flicker or z-fighting seen.

## 4. Publish, stills and close

- Owned both Studio Play loops: desktop read-only live-join loop at
  1280x901 and 1920x1080, and the Studio Play phone probe plus 12 s fps loop.
- Published from `Place_r38.rbxlx` with the ribbon Publish As route to
  MERIDIAN (existing place, overwrite, no new place). A fresh live join reads
  BUILD 38 at 1280x901 and 1920x1080.
- 15 v38 stills copied to `C:\Users\dwijj\Pictures\RobloxPlaytestScreens`:
  `v38_phone_hub_s0..s4.png`, `v38_live_1280x901_s0..s4.png`,
  `v38_live_1920x1080_s0..s4.png`.
- Could not prove: real-device phone portrait framing, and legibility on a
  physical display; the proof is the live stills and Studio Play probe.

## 5. Weakest item for round 39

The Watcher eye still sits in a bright empty oval socket at the top right; it
reads as a pale ring around a blue iris more than a housed eye. Round 39 can
give the socket a darker housing, lid contour and small brow shadow, using
GUI frames only so the part count does not move. No blocker or input is needed
from Dwij.
