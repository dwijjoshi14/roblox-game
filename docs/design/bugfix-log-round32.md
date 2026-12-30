# Round 32: constellation legibility, phone frame time and sky, record board mat

Stamp: BUILD 32 (live place reads BUILD 32). Art direction, shot list, menu
layout, reward wording, trial numbers (Trial One 1:30) and sound ids are
unchanged. Round 31's settled hub camera and clear sky pocket are untouched.

## 1. Constellation legibility

Round 31 read as a small curl: phone stars 3 px radius, a thin chain 85 to 95
px wide and 35 to 41 px tall, and a dim flat halo disc. Same shallow arc,
now tighter, deeper and heavier, with a lit gold core:

- `AirRule.Sky.nodes` (x, y, size): S1 (-236.5, 34, 6), S2 (-229, 45, 6),
  S3 (-221.5, 53, 6.5), S4 (-214, 56, 6), S5 (-206.5, 52, 7), gold
  (-199.5, 45, 9), S7 (-194.5, 33, 5). Round 31: x -231, -223, -214, -205,
  -196, -187, -182; y 40, 48, 54, 56, 53, 46, 36; sizes 4.5, 4, 4.5, 4, 5,
  7.5, 3.5. The span S1 to gold is 37 studs (was 47), gaps
  7.5 to 8 studs (were 8.5 to 9), the ends 6 studs lower, the crown unchanged.
  Star balls are 1.3 to 1.4 times larger. The whole arc sits 9.5 studs left
  of round 31.
- `MenuBackdrop`: `GoldStarHalo` 22 to 18 studs, transparency 0.86 to 0.82;
  new `GoldStarCore` ball (14 studs, transparency 0.40, colour 255, 224, 145)
  behind the gold star, so the accent is a lit core in a soft ring (+1 part).
  Link beams wider: cold 0.55 / 0.4 to 0.85 / 0.6 studs, gold 0.9 / 0.55 to
  1.3 / 0.8.

Why the arc could not simply be larger: the phone pocket is 142 px wide
(568x320, nx -1.503 to the wordmark at -0.751), and the 16:9 wordmark starts
further left in frame units (1920x1080 wordmark left edge nx -0.865 against
-0.763 at 1280x901). A 25 px halo gap at 1920x1080 needs the halo edge at
nx -0.911 (standard projection), which is 39 px on the phone. With the 0.13
to 0.15 nx camera drift that fixes the arc's footprint in the pocket. The
first round 32 attempt (bigger halo, arc still at -190) measured a 17 to 18
px gap at 1920x1080 in live samples; it was pulled left and the halo shrunk
until all five live samples clear 25 px.

Proof, Studio Play phone probe (viewport 568x378, Place_r32), 5 samples
across the loop (wall 52.5 / 66.5 / 80.5 / 94.5 / 108.5 s = hub loop + 0 /
14 / 28 / 42 / 56 s), 7 frames each, 35 rows. The probe now also checks the
new core ball, 9 items per row (gold star, core, halo, S1 to S5, S7):

| Item | Occluded (of 35 rows) | nx range | ny range |
| --- | ---: | --- | --- |
| GoldStar | 0 | -1.150 to -1.055 | -0.809 to -0.712 |
| GoldStarCore | 0 | -1.143 to -1.049 | -0.807 to -0.710 |
| GoldStarHalo | 0 | -1.145 to -1.051 | -0.808 to -0.711 |
| SkyStar1 | 0 | -1.445 to -1.338 | -0.732 to -0.639 |
| SkyStar2 | 0 | -1.390 to -1.288 | -0.814 to -0.719 |
| SkyStar3 | 0 | -1.333 to -1.234 | -0.874 to -0.777 |
| SkyStar4 | 0 | -1.274 to -1.177 | -0.896 to -0.798 |
| SkyStar5 | 0 | -1.210 to -1.115 | -0.864 to -0.766 |
| SkyStar7 | 0 | -1.101 to -1.006 | -0.718 to -0.623 |

- Occluded stars: 0 in every sample (0 of 315 item checks, 0 of 35 rows for
  each star).
- Halo gap: halo right edge max -0.987 (probe nx). Phone wordmark left edge
  -0.751: 45 px. 1920x1080 (standard projection, halo edge -0.939 against
  wordmark -0.865): 40 px. 1280x901: 79 px.
- Left frame edge: star left limit -1.470, 6 px inside the phone frame.

Arc pixel size (star balls + halo, bounding box, per sample range):

| Size | Width | Height | Method |
| --- | --- | --- | --- |
| 568x320 | 78 to 86 px | 43 to 52 px | phone probe, 189 px per nx unit |
| 1280x901 | 154 to 163 px | 87 to 93 px | live stills, 5 samples |
| 1920x1080 | 192 to 199 px | 110 to 114 px | live stills, 5 samples |

Round 31 for comparison (same method, phone probe): 85 to 95 px wide, 35 to
41 px tall. The arc is 8 px narrower and 12 px taller on the phone: an arch
of bigger, closer beads instead of a thin flat curl, plus the lit core.

Halo to wordmark gap, live join stills (5 per size, 14 s apart): 1280x901
76 to 107 px; 1920x1080 59 to 95 px. All 7 stars and the gold core are on
open sky and clear of the title in all 10 stills; the phone 5 stills show 7
of 7 stars, no overlap with the wordmark or the boards.

Stills: `v32_phone_hub_s0..s4.png` (568x320), `v32_live_1280x901_s0..s4.png`,
`v32_live_1920x1080_s0..s4.png`.

## 2. Phone frame time and sky

Phone 568x320 fresh hub, 12 s client RenderStepped sample (Place_r32):

| Frames | Avg | p95 | p99 | Worst | Over 33.3 ms |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 685 | 16.66 ms | 17.92 ms | 18.47 ms | 20.81 ms | 0 |

p95 under 18 ms, no frame over 33.3 ms.

Phone sky band (top 22 percent of the 587x411 capture, same window as rounds
30 and 31; bright = luma 64 or more):

| Sample | Band mean | Band bright | Pocket mean | Pocket bright |
| --- | ---: | ---: | ---: | ---: |
| 0 | 28.06 | 5.98% | 55.96 | 31.85% |
| 1 | 28.19 | 5.89% | 58.46 | 30.90% |
| 2 | 27.92 | 5.11% | 63.24 | 31.27% |
| 3 | 27.06 | 4.29% | 51.03 | 26.17% |
| 4 | 26.63 | 3.81% | 33.21 | 10.39% |

Round 31: 26.25 to 27.31 mean, 3.08 to 5.14 percent bright. Round 30:
55.32 mean, 27.32 percent. The haze is not back. The band is up to 0.9
points and 0.8 percent above round 31 because the larger stars and the
brighter gold core sit in the band; the glow settings are unchanged from
round 31.

## 3. Next weakest look item: the record board enamel mat

Picked from the round 31 stills: at 1280x901 and 1920x1080 the record board's
enamel mat (SEAL, #1C5F82) was the largest bright saturated field in the hub
frame, a flat cyan slab around the ticket that the eye went to before the
record. `MenuHub`: `RecordEnamel` colour SEAL to #0F384C. SEAL stays on the
ticket's header and patron strips and the Keeper's coat, so the palette holds.
Measured on the live 1280x901 still: the mat area mean colour (32, 102, 138),
luma 89.6, becomes (24, 76, 116), luma 68.0. One colour value, no new parts.

## Close

- Stamp BUILD 32; reads BUILD 32 on the 1280x901 and 1920x1080 live join
  stills.
- `stylua` clean, `./scripts/check.sh` exit 0. Counts: menu 374 / mesh 4 /
  lights 12 / emit 8 / beams 11 (ceilings 376 / 12 / 8 / 11), touch 372 /
  12 / 8 / 11 (ceiling 374), arena 163, train 230. One new part
  (`GoldStarCore`), no new lights, emitters, beams or assets.
- Studio Play full loop, phone device: 0 console errors.
- Published with the ribbon Publish As route (Overwrite MERIDIAN). Fresh live
  join reads BUILD 32 at 1280x901 and 1920x1080; 15 v32 stills copied to
  `C:\Users\dwijj\Pictures\RobloxPlaytestScreens`.
- After-loop desktop frame swing not investigated (round 29 answer stands).
