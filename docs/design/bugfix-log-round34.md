# Round 34: steady left clearance, larger desktop wordmark, phone GUI arc

Stamp: BUILD 34. The fresh live join reads BUILD 34 at 1280x901 and 1920x1080.
Round 33 numbers are the baseline. Art direction, shot list, reward wording,
Trial One 1:30 and sound ids are unchanged. No new assets, parts, lights,
emitters, beams or textures. The phone arc is GUI only.

## 1. Constellation left clearance at 1280x901 and 1920x1080

Round 33: the 1280x901 arc left clearance ran 35 px at sample 0 to 9 px at
sample 4. Three drifts moved the arc sideways over the loop:

- `MenuScene`: the camera z keys and `cos(arc) * 0.9` sway changed the yaw and
  perspective; the four keys now hold x = -7.0, yaw = look x minus 1.52 and
  z = 1.48. Camera y still drifts 4.36 to 4.46; the look point x follows the
  camera x each frame so the yaw stays at the loop-start value. Camera x breath
  0.10 to 0.025 studs, x sway 0.12 to 0.03, z sway 0.9 to 0.02. The FOV
  breathe (0.4 degrees) is off.
- `AirRule.Sky.drift`: yaw 0.00015 to 0.00002, tilt 0.010 to 0.001. The 440
  stud lever from the sky pivot was the main sideways move. Soft bob and the
  camera y crane stay; there is still no camera pan.
- `AirRule.Sky.nodes`: the arc narrows 10 percent about x = -198 and moves
  2.75 studs right. Span S1 to S7 is 82.7 studs (round 33: 92.4).
  S1 (-236.84, 34, -268), S2 (-222.06, 45.5, -270), S3 (-207.27, 53.9, -272),
  S4 (-192.50, 57.1, -274), S5 (-177.26, 52.9, -276), gold (-163.97, 45.5,
  -278), S7 (-154.11, 32.9, -280).

Fresh live join, five stills 14 s apart per size. Arc box is the star and halo
pixel box; wordmark box is the gold letter pixels; gap is wordmark left edge
minus arc right edge (the halo edge).

| Size | Sample | Arc left clearance | Arc width x height | Gap to wordmark |
| --- | ---: | ---: | --- | ---: |
| 1280x901 | 0 | 22 px | 295 x 103 px | 88 px |
| 1280x901 | 1 | 21 px | 294 x 104 px | 90 px |
| 1280x901 | 2 | 24 px | 294 x 109 px | 87 px |
| 1280x901 | 3 | 24 px | 294 x 107 px | 87 px |
| 1280x901 | 4 | 25 px | 293 x 110 px | 87 px |
| 1920x1080 | 0 | 223 px | 352 x 134 px | 36 px |
| 1920x1080 | 1 | 224 px | 351 x 132 px | 36 px |
| 1920x1080 | 2 | 224 px | 351 x 131 px | 36 px |
| 1920x1080 | 3 | 226 px | 350 x 132 px | 35 px |
| 1920x1080 | 4 | 226 px | 350 x 133 px | 35 px |

- Start to end difference: 3 px at 1280x901 (22 to 25), 3 px at 1920x1080
  (223 to 226). Target 4 px or less.
- Minimum left clearance: 21 px at 1280x901, 223 px at 1920x1080. Target
  20 px or more.
- 0 stars occluded: all seven stars and the halo are complete inside the
  frame in all 10 stills (6 detected components each: six cold discs, and the
  gold disc in the largest component with its halo).
- Round 33 baseline left, start to end: 1280x901 35 to 9 px (diff 26);
  1920x1080 181 to 267 px.

## 2. Desktop wordmark presence

`MenuSky` desktop word size: `min(width * 0.060, height * 0.16)` clamped 32 to
132 (round 33: `min(width * 0.0495, height * 0.15)` clamped 32 to 112). Same
centre. Compact wordmark stays 23 at 568 wide.

| Size | Round 33 wordmark box | Round 34 wordmark box | Width change | Arc gap |
| --- | --- | --- | ---: | ---: |
| 1280x901 | x 445..833, y 107..140 (389 px) | x 404..874, y 105..145 (471 px) | +21% | 87 to 90 px |
| 1920x1080 | x 670..1250, y 125..174 (581 px) | x 610..1309, y 123..182 (700 px) | +20% | 35 to 36 px |

Wordmark width is 36.8% of frame width at 1280x901 and 36.5% at 1920x1080
(round 33: 30.4% and 30.3%; round 32: 686 and 934 px). The gap is 35 px or
more at both sizes (target 25 px or more). The wordmark bottom is y 145 at
1280x901 and y 182 at 1920x1080; the TRIALS board header top is about y 228
and y 268, so the header and the wordmark do not overlap.

## 3. Phone arc: own GUI geometry

The shared world arc still cannot reach 150 px on the phone: at 1280x901 it is
pinned by the frame edge and the desktop wordmark, and on the phone the crane
leg sits at x 180 in the top pocket. So the phone gets its own arc in
`MenuSky.luau`: a `PhoneArc` GUI frame with 7 star circles, 6 link lines, one
gold halo and one gold core, shown only on the compact frame. The 9 world arc
parts are hidden on the compact frame with `LocalTransparencyModifier = 1` and
the 6 world beams are disabled (`MenuScene`, `MenuBackdrop`); they return on
desktop. GUI only: 0 parts, 0 lights, 0 beams added to the budget.

Base layout at 568 px width (StarDust stays). The arc sits below the canopy
fascia and left of the crane leg, in the open sky pocket:

- Stars x 20..174 (154 px wide), y 41..84 (43 px tall). Target 150 to 180 px.
- Left clearance 20 px; top clearance 41 px. Target 20 px or more each.
- Halo box x 129..173, y 40..84. Wordmark left edge 210 px: halo to wordmark
  gap 37 px. Target 25 px or more.
- Six links: cold 2 px at 0.38 transparency, gold 3 px at 0.12.
- 0 occluded over 5 loop samples: all 7 star-centre screen rays hit no part
  (all "-") in every sample; the world arc hidden count is 9 of 9.
- No star on the crane leg: the crane leg starts at x 180 in the pocket; the
  rightmost star edge is x 174 and the halo edge is x 173.

Round 33 phone baseline: world arc 152 px loop union (134 to 145 px per
sample), left 28 px, top 14 px, halo gap 29 px.

Phone probe, Studio Play, viewport 568x378 (device Small phone 568x320),
5 samples at wall 56 / 70 / 84 / 98 / 112 s, fresh `Place_r34`:

| Item | Value |
| --- | --- |
| Phone arc width | 154 px |
| Phone arc height | 43 px |
| Left clearance | 20 px |
| Top clearance | 41 px |
| Halo to wordmark gap | 37 px |
| Stars occluded | 0 of 35 checks (0 in every sample) |
| Console errors | 0 |

Phone sky band, top 22 percent of the 587x411 capture, luma 0.2126 R + 0.7152
G + 0.0722 B, bright = luma 64 or more: mean 28.57 to 31.20, bright 5.03 to
7.09 percent (round 33: 28.80 to 31.35, 5.64 to 8.22 percent). No haze.

## 4. Weakest look item from the round 33 stills: desktop link chain

In the round 33 desktop stills the constellation read as seven loose discs
with no chain between them: the beam links were drawn at 0.9 cold / 0.58 gold
transparency, so only about a tenth of the cold line reached the sky. Change:
`AirRule.Sky.linkAlpha` 0.9 to 0.55 and `goldAlpha` 0.58 to 0.22. Beam sizes
and colours are unchanged. In the round 34 1280x901 and 1920x1080 stills the
six cold links and the one gold link now read as one chain from S1 through the
gold core to S7.

## 5. Checks and counts

- `scripts/check.sh`: all checks passed, stylua and selene clean, 0 type errors.
- Built counts against ceilings: menu 374 / 376 parts, 12 / 12 lights, 8 / 8
  emitters, 11 / 11 beams; menu touch low tier 372 / 374 parts, 12 / 12
  lights, 8 / 8 emitters, 11 / 11 beams. Place assets 9 mesh parts, 8
  SurfaceAppearances, 26 texture ids, 34.7 MiB at 512. No count moved from
  round 33.
- Phone frame time, Studio Play, 12 s client RenderStepped sample, fresh hub:
  685 frames, avg 16.67 ms, p95 17.59 ms, p99 17.89 ms, worst 18.38 ms,
  0 frames over 33.3 ms (round 33: 685 frames, avg 16.67, p95 17.83, p99
  18.28, worst 18.82, 0 over).
- Publish: `build/Place.rbxlx` built from the final source, copy
  `build/Place_r34.rbxlx`, published to the live place. Fresh live join sees
  BUILD 34 in the bottom right at both sizes. No amend and no force push.

Stills copied to `C:\Users\dwijj\Pictures\RobloxPlaytestScreens`:
`v34_phone_hub_s0..s4.png`, `v34_live_1280x901_s0..s4.png`,
`v34_live_1920x1080_s0..s4.png`.
