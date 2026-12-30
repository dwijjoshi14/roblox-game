# Round 35: soft gold star halo, phone glow check, Watcher eye

Stamp: BUILD 35. A fresh live join reads BUILD 35 at 1280x901 and 1920x1080.
Round 34 numbers are the baseline. Art direction, shot list, reward wording,
Trial One 1:30 and sound ids are unchanged. No new assets, lights, emitters,
beams or textures.

## 1. Gold star halo: soft falloff, no band

Round 34 used two flat Neon balls: a 24-stud gold core and a 32-stud halo.
At 1920x1080 the core read as a flat disc to about d52 and the halo edge made
a hard brown ring at about d76 before the sky.

`MenuBackdrop.luau`: the two flat halo/core balls are replaced by 24 nested
Neon balls behind the gold star position, outer diameter 32 studs, inner
diameter 3.2 studs. The cumulative alpha follows
`target = 0.94 * (1 - radius^2)^2` from the rim (radius 1, alpha 0) to the
warm core (radius 0.10, alpha 0.92). Each ball carries only the alpha step
from the previous layer, and its colour lerps from `goldHalo` at the rim to
`goldGlow` in the core. The `GoldStar` part stays in the arc geometry at
`Transparency = 1`; the glow layers are the visible gold star. 22 more parts
than round 34 (24 new balls replace 2 old balls). No light, emitter or beam
is added. On the compact phone frame all these arc parts are hidden.

Radial check: sample a line from the star centre in 2 px steps to the sky and
list RGB and the largest per-channel step from the previous sample. Desktop
lines run straight up from the centre (the star links run sideways and would
bias the sample). The phone line runs left from the centre because the gold
link crosses the core.

### 1920x1080 live still s0, centre (516,174), upward

Max per-channel step within the halo: **12** at d34. Outer sky settles at
16,18,44 from d56.

| d (px) | RGB | Step |
| ---: | --- | ---: |
| 0 | 155,98,58 | 0 |
| 2 | 155,98,57 | 1 |
| 4 | 155,98,55 | 2 |
| 6 | 153,94,54 | 4 |
| 8 | 152,90,55 | 4 |
| 10 | 150,86,55 | 4 |
| 12 | 147,82,55 | 4 |
| 14 | 144,78,55 | 4 |
| 16 | 142,76,54 | 2 |
| 18 | 137,71,53 | 5 |
| 20 | 131,66,52 | 6 |
| 22 | 124,61,51 | 7 |
| 24 | 116,56,50 | 8 |
| 26 | 111,52,50 | 5 |
| 28 | 104,49,50 | 7 |
| 30 | 96,45,49 | 8 |
| 32 | 86,40,49 | 10 |
| 34 | 74,36,48 | 12 |
| 36 | 65,33,47 | 9 |
| 38 | 56,30,46 | 9 |
| 40 | 50,28,46 | 6 |
| 42 | 43,25,46 | 7 |
| 44 | 34,23,45 | 9 |
| 46 | 28,22,45 | 6 |
| 48 | 22,20,45 | 6 |
| 50 | 20,20,45 | 2 |
| 52 | 18,19,44 | 2 |
| 54 | 18,18,44 | 1 |
| 56 | 16,18,44 | 2 |
| 58 | 16,18,44 | 0 |
| 60 | 16,18,44 | 0 |
| 62 | 16,18,44 | 0 |
| 64 | 16,18,44 | 0 |
| 66 | 16,18,44 | 0 |
| 68 | 16,18,44 | 0 |
| 70 | 16,18,45 | 1 |
| 72 | 16,18,47 | 2 |
| 74 | 16,18,44 | 3 |
| 76 | 16,18,44 | 0 |
| 78 | 16,19,44 | 1 |
| 80 | 16,19,44 | 0 |

### 1280x901 live still s0, centre (269,137), upward

Max per-channel step within the halo and sky: **12** at d30. Outer sky settles
at 16,18,44 from d46. (The sample stops at d52: the Roblox top bar starts at
d54.)

| d (px) | RGB | Step |
| ---: | --- | ---: |
| 0 | 156,97,57 | 0 |
| 2 | 155,96,57 | 1 |
| 4 | 154,92,57 | 4 |
| 6 | 152,89,56 | 3 |
| 8 | 150,84,56 | 5 |
| 10 | 146,80,55 | 4 |
| 12 | 143,76,54 | 4 |
| 14 | 139,70,53 | 6 |
| 16 | 132,65,52 | 7 |
| 18 | 124,60,51 | 8 |
| 20 | 116,55,51 | 8 |
| 22 | 108,50,50 | 8 |
| 24 | 99,45,49 | 9 |
| 26 | 88,40,49 | 11 |
| 28 | 77,36,48 | 11 |
| 30 | 65,33,47 | 12 |
| 32 | 54,29,47 | 11 |
| 34 | 43,25,46 | 11 |
| 36 | 34,23,45 | 9 |
| 38 | 28,22,45 | 6 |
| 40 | 23,20,45 | 5 |
| 42 | 19,19,45 | 4 |
| 44 | 18,18,44 | 1 |
| 46 | 16,18,44 | 2 |
| 48 | 16,18,44 | 0 |
| 50 | 16,18,44 | 0 |
| 52 | 16,18,44 | 0 |

### Phone 568x320, capture 587x411, centre (158,87), leftward

The centre pixel on the link peaks at 248,149,66; the left radial line clears
the link and starts at 220,132,68. Max per-channel step: **21** at d16. Outer
sky settles at 18,21,62 from d32.

| d (px) | RGB | Step |
| ---: | --- | ---: |
| 0 | 220,132,68 | 0 |
| 2 | 224,137,70 | 5 |
| 4 | 224,137,70 | 0 |
| 6 | 218,128,66 | 9 |
| 8 | 207,121,64 | 11 |
| 10 | 194,113,60 | 13 |
| 12 | 180,103,59 | 14 |
| 14 | 166,93,60 | 14 |
| 16 | 145,80,60 | 21 |
| 18 | 124,70,58 | 21 |
| 20 | 104,62,63 | 20 |
| 22 | 83,51,64 | 21 |
| 24 | 63,39,61 | 20 |
| 26 | 47,32,61 | 16 |
| 28 | 33,27,63 | 14 |
| 30 | 23,22,62 | 10 |
| 32 | 18,21,62 | 5 |
| 34 | 18,21,62 | 0 |
| 36 | 18,21,62 | 0 |
| 38 | 17,20,61 | 1 |
| 40 | 18,21,62 | 1 |

Result: no sample jumps by more than 21 RGB on any of the three sizes, the
core stays warm gold (155,98,58 / 156,97,57 / 220,132,68), and the outer
samples meet the sky colour instead of a ring. The glow reads as a graded
glow, not a flat disc.

## 2. Phone GUI arc and desktop arc check

Phone glow is now 48 nested GUI circles in `MenuSky.luau`: outer radius 30 px,
inner radius 1.2 px, same `0.9 * (1 - radius^2)^2` cumulative alpha profile.
The gold star frame stays for geometry and is drawn clear. With 48 layers the
inner ring step is small and there is no flat core disc.

Phone probe, Studio Play, viewport 568x378 (device Small phone 568x320),
5 samples at wall 56 / 70 / 84 / 98 / 112 s, fresh `Place_r35`:

| Item | Round 34 | Round 35 | Target |
| --- | ---: | ---: | --- |
| Phone arc width | 154 px | 154 px | 150 to 180 px |
| Phone arc height | 43 px | 43 px | - |
| Left clearance | 20 px | 20 px | 20 px or more |
| Top clearance | 41 px | 41 px | 20 px or more |
| Halo box | x 129..173, y 40..84 | x 121..181, y 32..92 | - |
| Halo to wordmark gap | 37 px | 29 px | 25 px or more |
| Stars occluded | 0 of 35 | 0 of 35 | 0 |
| Console errors | 0 | 0 | 0 |

Stars box x 20..174 (154 px wide), y 41..84. Wordmark left is 210 px. All 7
star-centre rays miss every part in all 5 samples (all "-"); the 3D probe
reports 0 occluded. World arc hidden 9 of 9 named parts on the phone; the
24 glow balls follow the same local transparency loop.

Desktop arc returns on the fresh live join, 5 stills 14 s apart per size:

| Size | Sample | Arc left clearance | Arc width x height | Gap to wordmark |
| --- | ---: | ---: | --- | ---: |
| 1280x901 | 0 | 25 px | 293 x 111 px | 87 px |
| 1280x901 | 1 | 20 px | 295 x 103 px | 90 px |
| 1280x901 | 2 | 24 px | 294 x 109 px | 87 px |
| 1280x901 | 3 | 24 px | 294 x 107 px | 87 px |
| 1280x901 | 4 | 25 px | 293 x 111 px | 87 px |
| 1920x1080 | 0 | 224 px | 351 x 134 px | 36 px |
| 1920x1080 | 1 | 224 px | 351 x 133 px | 36 px |
| 1920x1080 | 2 | 225 px | 350 x 131 px | 36 px |
| 1920x1080 | 3 | 226 px | 350 x 132 px | 35 px |
| 1920x1080 | 4 | 226 px | 350 x 132 px | 35 px |

- Minimum left clearance: 20 px at 1280x901, 224 px at 1920x1080. Target
  20 px or more.
- 0 stars occluded; wordmark boxes unchanged from round 34 (1280x901
  x 404..874, 1920x1080 x 610..1309).
- Gap to wordmark 35 px or more at both sizes (target 25 px or more).

## 3. Next weakest opening look item: Watcher eye

Round 34 stills showed the top-right Watcher eye as an empty dark pill when
the menu opens: only the dark rounded frame and a tiny pupil dot were visible
until a blink. `MenuSky.luau` now adds `IrisGlow` (18 px, GOLD, transparency
0.78) and `Iris` (22 px, `#011D33`, STAR_CYAN stroke 0.45) behind the pupil.
Both scale with the blink in `MenuSky.update`. In the round 35 stills the eye
reads as a lit blue iris with a warm centre, at both desktop sizes and on the
phone. No part, light or instance outside GUI is added.

## 4. Checks and counts

- `scripts/check.sh`: all checks passed, stylua and selene clean, 0 type
  errors, 0 warnings, 0 parse errors.
- Built counts against ceilings (450 parts, 12 lights, 8 emitters, 14 beams):
  menu 396 / 450 parts, 12 / 12 lights, 8 / 8 emitters, 11 / 14 beams; menu
  touch low tier 394 / 450 parts, 12 / 12 lights, 8 / 8 emitters, 11 / 14
  beams. Round 34: menu 374, touch 372; +22 parts from 24 glow balls replacing
  2 halo/core balls, lights/emitters/beams unchanged. Place assets 9 mesh
  parts, 8 SurfaceAppearances, 26 texture ids, 34.7 MiB at 512.
- Phone frame time, Studio Play, 12 s client RenderStepped sample, fresh hub:
  685 frames, avg 16.67 ms, p95 17.90 ms, p99 18.49 ms, worst 18.87 ms,
  0 frames over 33.3 ms (round 34: 685 frames, p95 17.59, worst 18.38, 0
  over).
- Publish: `build/Place.rbxlx` built from the final source, copy
  `build/Place_r35.rbxlx`, published to the live place. Fresh live join sees
  BUILD 35 in the bottom right at 1280x901 and 1920x1080. No amend and no
  force push.

Stills copied to `C:\Users\dwijj\Pictures\RobloxPlaytestScreens`:
`v35_phone_hub_s0..s4.png`, `v35_live_1280x901_s0..s4.png`,
`v35_live_1920x1080_s0..s4.png`.

Weakest item for round 36: the foreground harbour bench, dead centre under the
boards. It reads as two flat untextured brown slabs with two small arm bars,
so it looks like placeholder geometry in the opening seconds. Candidate fix:
slat breaks, a second wood tone and edge trim using existing parts/material
budget.
