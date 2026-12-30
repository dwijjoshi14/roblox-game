# Round 36: detailed harbour bench, frame trims for the boards

Stamp: BUILD 36. A fresh live join reads BUILD 36 at 1280x901 and 1920x1080.
Round 35 numbers are the baseline. Art direction, shot list, reward wording,
Trial One 1:30 and sound ids are unchanged. No new assets, lights, emitters,
beams or textures.

## 1. Harbour bench: real furniture detail

Round 35 bench was 7 parts: one seat slab, one back slab, one brass lip, two
dark legs and two brass arm bars. It read as flat brown slabs with floating
arm bars.

`MenuStation.luau` now builds the hall bench from 21 parts (+14):

- Four seat slats, 4.02 x 0.12 x 0.19 studs, with 0.06-stud gaps, alternating
  two wood tones: `#9A6238` and `RUST` `#7A4A2A`. Each slat has a small
  Reflectance 0.08.
- Four back slats, 4.02 x 0.21 x 0.10 studs, with 0.05-stud gaps, alternating
  the same two wood tones on the same -8 degree tilt.
- Brass edge trim: front `BenchLip` plus two `BenchEdgeTrim` side strips.
- Two dark steel side frames (`BenchLeg`) and two tilted `BenchBackPost`
  supports behind the back slats.
- Two brass `BenchArm` rests on two dark steel `BenchArmPost` supports.
- Two wet sheen layers (`BenchSeatSheen`, `BenchBackSheen`) in the same
  `Glass` material, `#0B1426`, Reflectance 0.35 and transparency 0.78 / 0.82
  as the station floor sheen. They sit 0.01 to 0.02 studs clear of the wood.

No light, emitter or beam is added. The bench uses only existing materials and
parts.

Live stills check at 1280x901 and 1920x1080, 5 loop samples each: the slat
gaps, two wood tones, brass trim, arm rests and sheen stay steady in all 10
stills. No flicker or z-fighting was seen at any sample. The bench reads as a
slatted wooden bench at both sizes and on the phone.

## 2. Part budget

| Scene | Round 35 | Round 36 | Ceiling | Headroom |
| --- | ---: | ---: | ---: | ---: |
| Menu scene (default) | 396 | 412 | 450 | 38 |
| Menu scene (touch low tier) | 394 | 410 | 450 | 40 |
| Lights | 12 | 12 | 12 | 0 |
| Emitters | 8 | 8 | 8 | 0 |
| Beams | 11 | 11 | 14 | 3 |

Menu +16 parts: +14 for the bench slats/trim/sheen, +2 for the destination
board frames below. Place assets are unchanged: 9 mesh parts, 8
SurfaceAppearances, 26 texture ids, 34.7 MiB at 512.

## 3. Holds from round 35

### Phone arc and halo at 568x320

Probe on fresh `Place_r36`, viewport 568x378 (device Small phone 568x320),
5 samples at wall 56 / 70 / 84 / 98 / 112 s:

| Item | Round 35 | Round 36 | Target |
| --- | ---: | ---: | --- |
| Phone arc width | 154 px | 154 px | 150 to 180 px |
| Phone arc height | 43 px | 43 px | - |
| Left clearance | 20 px | 20 px | 20 px or more |
| Top clearance | 41 px | 41 px | 20 px or more |
| Halo box | x 121..181, y 32..92 | x 121..181, y 32..92 | - |
| Halo to wordmark gap | 29 px | 29 px | 25 px or more |
| Stars occluded | 0 of 35 | 0 of 35 | 0 |
| Console errors | 0 | 0 | 0 |

Stars box x 20..174 (154 px wide), y 41..84. Wordmark left edge 210 px. World
arc hidden 9 of 9 named parts on the phone; the 24 glow balls follow the same
local transparency loop.

### Desktop arc, fresh live join

5 stills 14 s apart per size:

| Size | Sample | Left clearance | Arc width x height | Gap to wordmark |
| --- | ---: | ---: | --- | ---: |
| 1280x901 | 0 | 24 px | 293 x 111 px | 88 px |
| 1280x901 | 1 | 20 px | 296 x 104 px | 89 px |
| 1280x901 | 2 | 24 px | 294 x 109 px | 87 px |
| 1280x901 | 3 | 23 px | 295 x 107 px | 87 px |
| 1280x901 | 4 | 25 px | 293 x 110 px | 87 px |
| 1920x1080 | 0 | 224 px | 351 x 134 px | 36 px |
| 1920x1080 | 1 | 224 px | 350 x 132 px | 37 px |
| 1920x1080 | 2 | 225 px | 350 x 132 px | 36 px |
| 1920x1080 | 3 | 226 px | 350 x 132 px | 35 px |
| 1920x1080 | 4 | 226 px | 350 x 132 px | 35 px |

Minimum left clearance is 20 px at 1280x901 and 224 px at 1920x1080. All 6
star components are present in every still; sample 1 at 1280x901 has a light
wash from the lamp, so its mask splits and was read with the wash-tolerant
threshold. Wordmark boxes are unchanged from round 35 (x 404..874 and
x 610..1309).

### Soft halo

Radial line from the star centre in 2 px steps to the sky:

| Size | Centre RGB | Max step | Sky RGB at end |
| --- | --- | ---: | --- |
| 1920x1080 | 154,98,58 | 12 | 16,19,44 |
| 1280x901 | 153,98,62 | 12 | 16,18,44 |
| Phone 568x320 | 220,132,69 | 22 | 21,25,72 |

No band edge returned at any size.

## 4. Next weak item from the round 35 stills: destination board frames

In the round 35 stills the Route Board and Trials Board read as bare navy
panels pasted on the black wall, while the Record Board on the right has a
brass frame. `MenuStation.luau` adds `RouteFrame` (4.96 x 3.36 studs) and
`TrialsFrame` (4.36 x 3.36 studs) in `BRASS` `Metal` behind the two boards,
0.08 studs wider than each board on every edge. The two boards now read as
framed station signs that match the Record Board. +2 parts.

## 5. Checks and counts

- `scripts/check.sh`: all checks passed, stylua and selene clean, 0 type
  errors, 0 warnings, 0 parse errors.
- Phone frame time, Studio Play, 12 s client RenderStepped sample, fresh hub:
  685 frames, avg 16.67 ms, p95 17.86 ms, p99 18.28 ms, worst 18.60 ms,
  0 frames over 33.3 ms (round 35: p95 17.90, worst 18.87, 0 over).
- Publish: `build/Place.rbxlx` built from the final source, copy
  `build/Place_r36.rbxlx`, published to the live place. Fresh live join sees
  BUILD 36 in the bottom right at 1280x901 and 1920x1080. No amend and no
  force push.

Stills copied to `C:\Users\dwijj\Pictures\RobloxPlaytestScreens`:
`v36_phone_hub_s0..s4.png`, `v36_live_1280x901_s0..s4.png`,
`v36_live_1920x1080_s0..s4.png`.

Weakest item for round 37: the cold constellation stars. At both desktop
sizes and on the phone they read as flat pale blue-grey discs with hard round
edges. Candidate fix: a soft rim or small warm glint so each cold star reads
as a star while keeping the gold star as the one warm point.
