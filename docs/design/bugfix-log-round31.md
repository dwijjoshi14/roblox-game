# Round 31: constellation clear for the loop, nebula pull-back, near window panes

Stamp: BUILD 31 (live place now reads BUILD 31). Art direction, shot list,
menu layout, trial numbers and sound ids are unchanged. Rounds 29 and 30 stay
as they were except for the small changes listed below.

## 1. Constellation clear for the whole 56 s loop

Why it failed in round 30: the hub camera had a 27 degree yaw pan over the
loop. The open sky pocket left of the title only exists at one end of that
pan; over the rest the arc drifted to the top centre and passed behind the
tower tops and the truss, and at 568x320 it crossed the wordmark. Round 30's
probe also hit the invisible StationWall (Transparency 1.0), so the occluded
count it printed was not real. The probe now skips parts with Transparency
0.9 or more.

Small changes, shape, spacing, z and sizes of the stars kept:

- `MenuScene`: the four hub camera keys now hold the loop-start framing
  (yaw about -7.5 degrees, pos about (-6.9, 4.4, 1.6), look about
  (-8.4, 2.3, -10.9)); push-in 0.05 to 0.015, x sway 0.8 to 0.12 studs, FOV
  breathe 1.2 to 0.4 degrees. The camera still drifts a little, it no longer
  pans.
- `MenuStation`: truss rows {-18, -8, 2, 12, 22} to {-21, 2, 12, 22}. The -8
  row crossed the left pocket; the -18 row's brace did too, so it moved to
  the canopy edge at -21. Lamp x -12 to -16.5 (the globe sat 8 studs from the
  camera across the pocket at phone size). Rows at 2, 12, 22 unchanged.
- `MenuBackdrop`: crane 1 moved from x = -34 (boom right) to x = -24 (boom
  left) so its legs sit behind the phone wordmark, not across the pocket.
- `AirRule`: the same shallow arc narrowed to 0.43 of the round 30 width and
  moved: nodes x -231, -223, -214, -205, -196, -187, -182; heights y 40, 48,
  54, 56, 53, 46, 36 (same as round 30). Drift yaw 0.0005 to 0.00015, tilt
  0.018 to 0.010 (small change, to keep the margin). The cutscene sky uses the
  same nodes, so the cutscene constellation moved with it.

Tower tops, boards and the gold halo size are untouched.

Proof, Studio Play phone client probe (viewport 568x378, Place_r31), five
samples across the loop. Wall times 52.5, 66.5, 80.5, 94.5, 108.5 s are hub
loop + 0, 14, 28, 42, 56 s; 7 frames per sample, 35 rows. nx and ny are in
half-height units from the frame centre (px / 189), frame x edge 1.503,
phone wordmark left edge -0.751:

| Sample | Wall (s) | Stars occluded | Stars in frame | Star nx range | Star ny range | Halo right edge max |
| --- | ---: | ---: | ---: | --- | --- | ---: |
| 0 | 52.5 | 0 | 7 of 7 | -1.361 to -0.937 | -0.897 to -0.727 | -0.902 |
| 1 | 66.5 | 0 | 7 of 7 | -1.347 to -0.897 | -0.895 to -0.715 | -0.861 |
| 2 | 80.5 | 0 | 7 of 7 | -1.395 to -0.969 | -0.879 to -0.690 | -0.932 |
| 3 | 94.5 | 0 | 7 of 7 | -1.409 to -0.997 | -0.839 to -0.657 | -0.961 |
| 4 | 108.5 | 0 | 7 of 7 | -1.389 to -0.993 | -0.804 to -0.644 | -0.958 |

- Occluded stars: 0 in every sample (0 of 35 rows).
- Phone: halo disc right edge max -0.861, wordmark box left edge -0.751:
  gap 0.110 = 21 px. Star left limit -1.409: 18 px to the frame edge.
- Phone-emulator projection is slightly anamorphic (about 1.05 wide, 1.14
  tall against the frame); these nx and ny are frame-consistent and are
  conservative for both the phone and the standard desktop projection.

Desktop: live join, 5 stills 14 s apart at each size (evenly spaced over one
loop, phase not aligned to loop start). All 7 stars and the gold halo are on
open sky and clear of the title in every still. Halo disc does not reach the
wordmark: at 1280x901 (wordmark left edge x = 296) the halo right edge is at
x 265 to 243, gap 31 to 53 px; at 1920x1080 (wordmark left edge x = 493) the
gap is 25 px or more (sample 0: halo edge 468).

Stills: `v31_phone_hub_s0..s4.png` (568x320), `v31_live_1280x901_s0..s4.png`,
`v31_live_1920x1080_s0..s4.png`.

## 2. Nebula glow: judgement and pull-back

On the real 568x320 Studio Play frame of round 30
(`v30_after_hub_568x320.png`) the nebula reads washed out: the glow at
transparency 0.30 and tint (150, 124, 246) put a flat violet veil across the
whole top left, and the sky pocket between the arc and the title (x 20..170,
y 84..115 of the 587x411 capture) read mean 93.28, 84.06 percent bright
(round 29: 33.62, 7.76 percent; round 30 full top band: 31.29 to 55.32).

Change (same billboard, no new part): ImageTransparency 0.30 to 0.44, tint
(150, 124, 246) to (140, 116, 228), StudsOffset (-360, -70, 0) to
(-414, -48, -10) so the glow centre sits behind the arc in the left pocket
(nx about -1.0, ny about -0.75).

After, the glow reads as a soft violet cloud behind the arc with dark navy
sky at the frame edge, not a wash. Pocket window, same pixels in the three
rounds:

| Frame | Pocket mean | Pocket bright |
| --- | ---: | ---: |
| Round 29 phone | 33.62 | 7.76% |
| Round 30 phone | 93.28 | 84.06% |
| Round 31 phone, 5 samples | 31.72 to 62.70 | 9.03% to 31.27% |

Full phone top band (same 587x90 window as the round 30 number):

| Frame | Band mean | Band bright |
| --- | ---: | ---: |
| Round 29 phone | 31.29 | 6.53% |
| Round 30 phone | 55.32 | 27.32% |
| Round 31 phone, sample 0 | 27.16 | 5.14% |
| Round 31 phone, sample 1 | 27.31 | 5.09% |
| Round 31 phone, sample 2 | 26.91 | 4.22% |
| Round 31 phone, sample 3 | 26.25 | 3.44% |
| Round 31 phone, sample 4 | 25.98 | 3.08% |

Plain reading: the full band is not between the two rounds, it is 4.6 points
below round 29 (mean 26.7, 4.2 percent). The glow now sits in the pocket
behind the arc, below the band, and the lamp globe left the frame with the
camera change. In the window where the glow now sits (the pocket) it is
between round 29 and round 30. Before and after phone frames:
`v30_after_hub_568x320.png` and `v31_after_hub_568x320.png`.

## 3. Next weakest look item: near-block lit window panes

Picked from the round 30 stills: the warm lit window stacks on the near block
behind the wordmark were the brightest thing behind the title and pulled the
eye off it, especially behind the "ME" at 1920x1080. Change:
`addWindowGrid`, non-rich branch, BackgroundTransparency 0.22 to 0.40 (one
number, no new parts; rich panes and lamp panes unchanged). Menu parts 376 to
373 (the removed truss row), mesh, lights, emit and beams unchanged.

## Close

- Stamp: `MenuUI` buildStamp "BUILD 29" to "BUILD 31"; reads BUILD 31 on the
  1280x901 and 1920x1080 live join stills.
- `stylua` clean, `./scripts/check.sh` exit 0. Counts: menu 373 / mesh 4 /
  lights 12 / emit 8 / beams 11 (ceilings 376 / 12 / 8 / 11), touch 371
  (ceiling 374), arena 163, train 230.
- Studio Play full loop, phone device: 0 console errors. Phone 568x320 fresh
  hub, 12 s RenderStepped sample: 685 frames, avg 16.67 ms, p95 17.63 ms,
  p99 18.22 ms, max 18.81 ms, 0 frames over 33.3 ms.
- Published with the ribbon Publish As route (Overwrite MERIDIAN). Fresh live
  join: BUILD 31 read on the stamp at 1280x901 and 1920x1080; 10 live stills
  and the 5 phone stills copied to `C:\Users\dwijj\Pictures\RobloxPlaytestScreens`.
- After-loop desktop frame swing not investigated (round 29 answer stands).
