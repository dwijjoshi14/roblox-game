# Round 33: phone sky zone, warm gold core, link chain

Stamp: BUILD 33 (live place reads BUILD 33). Art direction, shot list, reward
wording, Trial One 1:30 and sound ids are unchanged. No new assets, parts,
lights, emitters, beams or textures. Round 32 numbers are the baseline.

## 1. Phone sky zone

Round 32: the phone arc read 78 to 86 px wide (58 x 58 skin, 568x320), 6 px
from the left frame edge, in a pocket set by the crane leg.

What changed:

- `AirRule.Sky.nodes`: the same hook and wing, now 2.19x wide and 1.05x tall
  about the round 32 centre, moved 12 studs right: S1 (-244.21, 34, 11),
  S2 (-227.79, 45.5, 11), S3 (-211.36, 53.9, 12), S4 (-194.94, 57.1, 11),
  S5 (-178.01, 52.9, 13), gold (-163.24, 45.5, 18), S7 (-152.29, 32.9, 10).
  Span S1 to S7 92.4 studs (round 32: 42).
- `MenuBackdrop`: links scale with the arc: cold 1.9 / 1.3 studs (were 0.85 /
  0.6), gold 2.8 / 1.7 (were 1.3 / 0.8).
- `MenuSky`: compact wordmark size `min(w * 0.0405, h * 0.066)` clamped 23 to
  56 (23 at 568 wide; round 32: 45), compact header centre 0.26 to 0.20, so
  the smaller title clears the TRIALS board header and the top band belongs
  to the arc. Desktop wordmark `min(w * 0.0495, h * 0.15)` clamped 32 to 112
  (1280x901: 63, 1920x1080: 95; round 32: 112 / 132) to give the wider arc
  the left pocket.
- `MenuScene`: `PHONE_HUB_YAW` 0.75 studs look-left on the compact frame
  only (viewport height < 520, width > height * 1.2). Desktop camera
  untouched.

Why the arc is not 150 px wide on the phone: the arc is shared world
geometry seen by all three frames, and its screen width is pinned by three
pockets at once. At 1280x901 the frame edge sits at world nx -1.516 and the
wordmark left edge is at -0.630, so with a 10 px left margin and a 20 px
title gap the whole loop union cannot exceed 0.84 nx. On the phone the crane
leg sits at world nx -0.70, so S7 cannot pass -0.674. The arc union is
0.83 nx. A wider arc clips the 1280x901 frame or puts S7 on the crane leg.

Instead the top band got a phone only sky element: `StarDust` in `MenuSky`,
22 faint GUI dots (1 to 3 px, 3 warm, 0.50 to 0.74 transparency) around the
arc, shown only on the compact frame. GUI frames only: 0 parts, 0 lights,
0 beams, 0 textures.

Phone probe (Studio Play, viewport 568x378, Place_r33), 5 loop samples
(wall 52.5 / 66.5 / 80.5 / 94.5 / 108.5 s), 33 rows, 9 items per row:

| Item | Occluded (of 33 rows) | nx range | ny range |
| --- | ---: | --- | --- |
| GoldStar | 0 | -0.823 to -0.602 | -0.870 to -0.647 |
| GoldStarCore | 0 | -0.838 to -0.575 | -0.889 to -0.624 |
| GoldStarHalo | 0 | -0.869 to -0.549 | -0.918 to -0.597 |
| SkyStar1 | 0 | -1.354 to -1.167 | -0.749 to -0.587 |
| SkyStar2 | 0 | -1.249 to -1.067 | -0.835 to -0.670 |
| SkyStar3 | 0 | -1.142 to -0.958 | -0.904 to -0.727 |
| SkyStar4 | 0 | -1.026 to -0.851 | -0.927 to -0.754 |
| SkyStar5 | 0 | -0.913 to -0.726 | -0.905 to -0.717 |
| SkyStar7 | 0 | -0.711 to -0.548 | -0.748 to -0.584 |

- Occluded: 0 of 297 item checks, 0 of 33 rows for every star.
- Phone arc box: x 28.2 to 180.5, y 13.8 to 78.6 (152 x 65 px loop union).
  Left frame clearance 28 px; top 14 px. Halo right edge 180.5, phone
  wordmark left edge 210: gap 29 px.
- Per sample (7 frames): 134.2 to 145.3 px wide, 47.8 to 56.3 px tall. Per
  frame: 131 to 135 px wide, 47 to 48 px tall. Round 32: 78 to 86 px wide,
  43 to 52 px tall.

Live join stills, 5 per size, 14 s apart (fresh join, BUILD 33):

| Size | Arc width | Arc height | Arc left clearance | Gap to wordmark |
| --- | --- | --- | --- | --- |
| 1280x901 | 309 to 319 px | 93 to 108 px | 35 px (start) to 9 px (end) | 102 to 118 px |
| 1920x1080 | 298 to 398 px | 87 to 138 px | 181 px (start) to 267 px (end) | 98 to 120 px |

Round 32 baseline: 1280x901 154 to 163 x 87 to 93 px, gap 76 to 107; 1920x1080
192 to 199 x 110 to 114 px, gap 59 to 95. Wordmark boxes: 1280x901 445 to 833
(round 32: 296 to 982), 1920x1080 670 to 1250 (round 32: 493 to 1427). The arc
is fully inside the frame in all 10 live stills; the 1280x901 end still has
9 px of left clearance, the tightest desktop margin of the round.

Stills: `v33_phone_hub_s0..s4.png`, `v33_live_1280x901_s0..s4.png`,
`v33_live_1920x1080_s0..s4.png`.

## 2. Gold core

Round 32: the accent ball (255, 200, 87 under the Menu grade) read olive at
1920x1080, with a pale grey core ring. Changes: `AirRule.Sky.goldBall`
(255, 150, 55) for the ball and the gold line (`goldStar` stays the palette
gold data), `goldGlow` (255, 150, 60) for the core, `goldHalo` (255, 125, 42)
for the halo; `MenuBackdrop` `GoldStarCore` 24 studs at 0.76 (round 32: 14
studs at 0.40, 255, 224, 145), `GoldStarHalo` 32 studs at 0.92 (round 32: 18
studs at 0.82). Radial samples, live 1920x1080 still, 5x5 px average, side
of the ball centre:

| Radius | Round 32 (centre 385, 161) | Round 33 (centre 508, 161) |
| --- | --- | --- |
| core | rgb(158, 163, 91) | rgb(162, 120, 61) |
| ball edge | rgb(150, 154, 91) | rgb(101, 68, 51) |
| ring +4 px | rgb(120, 127, 107) | rgb(58, 36, 46) |
| ring +8 px | rgb(121, 128, 107) | rgb(58, 36, 46) |
| +14 px | rgb(62, 67, 72) | rgb(22, 20, 43) |
| halo +20 px | rgb(26, 30, 54) | rgb(21, 20, 43) |
| open sky | rgb(17, 20, 54) | rgb(23, 22, 47) |

Round 32 core: green 5 above red (olive). Round 33 core: red 42 above green
and 101 above blue (warm gold). Round 32 ring: 120, 127, 107, a pale grey
disc 8 px out. Round 33 ring: 58, 36, 46, a dim warm band 4 to 8 px out, and
open sky by 14 px: no grey edge, no olive ball. Second still (centre 496,
198): core rgb(154, 113, 59), ring rgb(55, 36, 45), sky rgb(22, 22, 50).

## 3. Next weakest look item from the round 32 stills

The link chain read as a hairline between the star balls: 0.85 / 0.6 stud
beams over a 270 stud throw are 2 to 3 px at 1920x1080, so the chain faded
out between stars. The beams now scale with the arc (1.9 / 1.3 studs cold,
2.8 / 1.7 gold) and the chain reads as one line on all three sizes.

## 4. Checks

- `scripts/check.sh`: all checks passed, stylua clean. Baked counts: menu
  374 parts / 12 lights / 8 emitters / 11 beams (ceilings 376 / 12 / 8 / 11),
  touch 372 / 12 / 8 / 11 (ceilings 374 / 12 / 8 / 11).
- Phone probe loop: 0 console errors.
- Phone sky band, top 22 percent of the 587x411 capture (568x378 viewport,
  emulator device Small phone 568x320), luma 0.2126 R + 0.7152 G + 0.0722 B,
  bright = luma 64 or more: round 33 mean 28.80 to 31.35, bright 5.64 to
  8.22 percent (round 32: 26.63 to 28.19, 3.81 to 5.98 percent; round 30
  haze: 55.32, 27.32 percent). No haze.
- Phone frame time, Studio Play, 12 s client RenderStepped sample, fresh
  hub: 685 frames, avg 16.67 ms, p95 17.83 ms, p99 18.28 ms, worst 18.82 ms,
  0 frames over 33.3 ms (round 32: avg 16.66, p95 17.92, worst 20.81, 0).
