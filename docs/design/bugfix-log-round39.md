# Round 39: housed Watcher eye, brighter wordmark tagline

Stamp: BUILD 39. A fresh live join reads BUILD 39 at 1280x901 and 1920x1080.
Round 38 numbers are the baseline. The Route, Trials and Record boards, cold
stars, gold halo, phone arc, bench and world scene are unchanged. No new part,
light, emitter, beam, asset or texture is added.

## 1. Watcher eye: housed socket, lid contour and brow shadow

Round 38 left the eye as a bright hollow capsule around a flat iris. The eye
is now built from GUI frames only in `MenuSky.luau`:

- Socket housing: the capsule background changes from `#07111F` at 0.25
  transparency to `#03080F` at 0.06, and the 1 px cyan outline becomes a 2 px
  muted steel rim `#3F5F7C` at 0.12 transparency.
- Inner well: `SocketInner` sits behind the iris, 84% x 70% of the socket,
  `#01040A` at 0.08 transparency, so the area around the iris reads as a dark
  cup.
- Lid contour: `LidClip` clips a `LidContour` ellipse to the upper 55% of the
  socket. It draws a 2 px `#6E9AB8` upper arc at 0.3 transparency behind the
  iris.
- Brow shadow: `BrowShadowSoft` and `BrowShadow` are two rounded frames on the
  stage above the socket, `#01040A` at 0.68 and 0.40 transparency, sized 1.28
  and 1.08 socket widths. They sit behind the eye and read as a soft shadow
  above the lid.
- The iris stays opaque `#124A70` with its 2 px `STAR_CYAN` ring at 0.1
  transparency. The dark pupil, gold glint and existing blink scaling are
  unchanged.

### Pixel measurements before and after

Luma is `0.2126 R + 0.7152 G + 0.0722 B`. Socket luma is the mean over the
capsule interior outside the iris; surrounding panel luma is the mean of side
strips 8 to 20 px outside the socket; brow shadow luma is the mean of a strip
6 px above the socket top at its centre. Socket envelope is the measured
outer capsule bounds in the still, rim included.

| Size | Socket envelope before -> after | Socket luma before -> after | Socket / panel before -> after | Panel luma before -> after | Iris size before -> after | Iris luma before -> after | Brow strip luma before -> after |
| --- | --- | ---: | --- | ---: | --- | ---: | ---: |
| 1280x901 | 100 x 58 -> 102 x 60 px | 21.6 -> 10.8 | 0.90 -> 0.44 | 24.1 -> 24.7 | 32 x 33 -> 32 x 33 px | 64.9 -> 64.9 | 17.1 -> 7.8 |
| 1920x1080 | 99 x 63 -> 102 x 64 px | 29.4 -> 13.8 | 1.04 -> 0.49 | 28.2 -> 28.4 | 33 x 33 -> 33 x 33 px | 64.9 -> 64.9 | 30.5 -> 11.3 |
| 568x320 | 46 x 26 -> 47 x 29 px | 44.3 -> 20.0 | 0.48 -> 0.19 | 91.6 -> 107.5 | 22 x 22 -> 20 x 22 px | 64.8 -> 65.0 | 167.5 -> 50.4 |

The phone iris keeps its 22 px frame; the s0 pupil position hides 2 px of the
left blue edge in that capture. The phone panel strip shifts with the bright
board behind it between captures; the socket still falls to 0.19 of panel
luma. At desktop the socket drops from about equal to the surrounding panel
(0.90 and 1.04) to less than half of it (0.44 and 0.49). The upper lid arc
measures 80.7 luma at 1280x901 and 80.9 at 1920x1080; before that pixel row
was the hollow socket at 17.1 and 30.5. The iris luma stays at 64.9 to 65.0 on
all three sizes, so the opaque `#124A70` fill and cyan ring are intact.

Before and after crop stills, 6x enlargement:
`v39_eye_before_1280x901.png`, `v39_eye_after_1280x901.png`,
`v39_eye_before_1920x1080.png`, `v39_eye_after_1920x1080.png`,
`v39_eye_before_568x320.png`, `v39_eye_after_568x320.png` in
`C:\Users\dwijj\Pictures\RobloxPlaytestScreens`. Full v39 stills are listed
below.

## 2. Next weak opening item: wordmark tagline

The v38 stills show the `HARBOR LINE  ·  21:07` tagline under MERIDIAN as a
thin dim line against the building windows. `MenuSky.apply` raises the
desktop tagline from 12 to 15 px (13 px portrait, 10 px compact unchanged)
and its transparency from 0.1 to 0. Measured cyan text band in the stills:
height 11 to 13 px and width 179 to 218 px at 1280x901, and height 11 to
13 px and width 179 to 218 px at 1920x1080. Phone stays at 10 px.

## 3. Budget and checks

| Scene | Parts / 450 | Lights / 12 | Emitters / 8 | Beams / 14 | Status |
| --- | ---: | ---: | ---: | ---: | --- |
| Menu scene (default) | 412 | 12 | 8 | 11 | OK |
| Menu scene (touch low tier) | 410 | 12 | 8 | 11 | OK |
| Trial arena (10 Silt) | 163 | 9 | 3 | 0 | OK |
| Trial train (8 Loam) | 230 | 6 | 3 | 0 | OK |
| Cutscene set | 376 | 12 | 8 | 6 | OK |
| Place.rbxlx assets | - | - | - | - | 9 mesh parts, 8 SurfaceAppearances, 26 texture ids, 34.7 MiB at 512 |

Round 38 baseline: menu 412, touch 410, lights 12, emitters 8, beams 11. The
eye and tagline use GUI frames and labels only, so all counts are unchanged.
`stylua` is clean and `scripts/check.sh` passes with 0 errors and 0 warnings.

## 4. Held round 38 results

Boards are untouched. Re-measured on v39 s0 stills: panel luma 14.1 on both
boards. Row mean lumas and contrast: 1280 Route 132, 137, 131 (avg 133.4;
9.5), Trials 141, 136, 123 (avg 133.4; 9.5); 1920 Route 135, 140, 131
(avg 135.3; 9.6), Trials 142, 138, 125 (avg 134.6; 9.5). Header heights are
16 / 15 px at 1280x901 and 19 / 18 px at 1920x1080; row heights are 10 to
12 px and 13 to 16 px, matching round 38.

Cold star edge 2 px falloff from v39 stills:

| Sample | Luminance outward every 2 px | Max 2 px step |
| --- | --- | ---: |
| 1920x1080 S4 | 139, 138, 128, 112, 97, 80, 56, 41, 29, 23, 21, 21, 21 | 24.6 |
| 1920x1080 S3 | 142, 138, 131, 120, 106, 89, 80, 62, 46, 32, 26, 19, 19 | 17.5 |
| 1280x901 S4 | 144, 141, 126, 113, 90, 71, 43, 28, 20, 19, 19 | 27.8 |
| 568x320 S4 | 216, 201, 142, 107, 61, 28, 23, 23, 22 | 59.3 |
| 568x320 S3 | 189, 177, 151, 102, 68, 38, 21, 23, 22 | 48.7 |

All profiles fall monotonically with no hard edge or ring. Gold star halo
remains unchanged as the one warm point in the sky.

Phone probe, Studio Play viewport 568x378, Place_r39, 5 samples: GUI arc stars
x 20..174 (154 px wide), y 41..84 (43 px tall), left 20 px, top 41 px; halo
x 121..181, y 32..92, gap 29 px; world arc hidden 9 of 9; 0 occluded of 35
star ray checks in every sample; 0 console errors.

Phone fps, Studio Play, 12 s client RenderStepped sample, fresh hub:

| Sample | Frames | Avg | p95 | p99 | Worst | Over 33.3 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Round 38 phone 568x320 fresh hub | 685 | 16.67 ms | 17.72 ms | 18.28 ms | 26.23 ms | 0 |
| Round 39 phone 568x320 fresh hub | 685 | 16.66 ms | 17.80 ms | 18.56 ms | 22.26 ms | 0 |

Desktop arc bright body left edge is 33 to 37 px at 1280x901 and 239 to
241 px at 1920x1080; with the soft rim the outer left stays about 23 to 27 px
and 226 to 228 px, all above 20 px. All 10 desktop stills show the bench with
steady slats, gaps, arm posts, trim and sheen; no flicker or z-fighting seen.

## 5. Publish, stills and close

- Owned both Studio Play loops: desktop live-join loop at 1280x901 and
  1920x1080, and the Studio Play phone probe plus 12 s fps loop.
- Published from `Place_r39.rbxlx` with the ribbon Publish As route to
  MERIDIAN (existing place, overwrite, no new place). A fresh live join reads
  BUILD 39 at 1280x901 and 1920x1080.
- Saved in `C:\Users\dwijj\Pictures\RobloxPlaytestScreens`: 15 full stills
  `v39_phone_hub_s0..s4.png`, `v39_live_1280x901_s0..s4.png`,
  `v39_live_1920x1080_s0..s4.png`, plus the six before/after eye crops above.
- Could not prove: real-device phone portrait framing and physical display
  viewing; the blink transition was not captured in a still, though the
  existing blink code and child lid scaling are kept intact.

## 6. Weakest item for round 40

The CONTINUE button has a lone vertical gold accent bar on its left inside
edge that reads as a stray dash beside the centred label. Round 40 can turn
it into a deliberate edge highlight or a matched pair of end caps, using the
existing button GUI frames only. No blocker or input is needed from Dwij.
