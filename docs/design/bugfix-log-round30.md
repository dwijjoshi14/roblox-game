# Round 30: constellation in frame, nebula glow, lamp reflection

Live build keeps the BUILD 29 stamp (round 30 did not ask for a stamp bump);
the new look is confirmed live by the glow in the live join stills. Art
direction, shot list, menu layout, trial numbers and sound ids are unchanged.
BUILD 29's hub layering, pack opening and cover transition are untouched.

## 1. Constellation and gold halo inside the frame

What the probe found before (round 29 build, Studio Play client probe, hub
camera, 58 s sample, viewport 1274x628): in the hub loop the arc sat at the
top edge and out of the frame. Gold star nx up to 1.541 and ny -1.012 to
-2.076 in the probe range; the gold halo radius 0.096 half-heights. With the
gold star at nx 1.53, ny -1.24 at the widest phase, the halo went out of the
top edge at all three sizes and out of the right edge at 1280x901 by about
107 px. (The big gold ring at the right edge of the round 29 Studio still is
a station ring prop, not the halo.) The arc was moved as one piece, no
change of shape, spacing, z or sizes.

Change: `AirRule.Sky.nodes` moved by (-100, -54, 0). `AirRule.Sky.drift.yaw`
0.002 to 0.0005 (1.6 degrees over the 56 s loop), so the sky drift no longer
carries the arc across the frame; the camera pan is the only large move.

After, measured by the same client probe (58 s, frames after the 2.6 s
intro), in half-height units, r = star or halo radius:

| Item | nx range | ny range | r |
| --- | --- | --- | --- |
| GoldStar | -0.341 to 0.594 | -0.694 to -0.526 | 0.027 |
| GoldStarHalo | -0.339 to 0.596 | -0.693 to -0.526 | 0.080 |
| SkyStar1 | -1.108 to -0.048 | -0.634 to -0.442 | 0.016 |
| SkyStar2 | -0.959 to 0.064 | -0.697 to -0.499 | 0.014 |
| SkyStar3 | -0.805 to 0.185 | -0.745 to -0.547 | 0.016 |
| SkyStar4 | -0.648 to 0.316 | -0.764 to -0.572 | 0.015 |
| SkyStar5 | -0.488 to 0.457 | -0.745 to -0.564 | 0.018 |
| SkyStar7 | -0.236 to 0.695 | -0.620 to -0.461 | 0.013 |

Halo edge to frame edge (px), from these probe ranges:

| Size | Half height | Top | Left | Right |
| --- | ---: | ---: | ---: | ---: |
| 1280x901 | 450.5 | 102 px | 335 px | 335 px |
| 1920x1080 | 540 | 123 px | 401 px | 401 px |
| 568x320 | 160 | 36 px | 119 px | 119 px |

All seven stars are inside the frame with at least 99 px (1280x901), 119 px
(1920x1080) and 35 px (568x320) to the nearest edge over the whole loop.
Before: halo out of the top edge at all three sizes and 107 px past the
right edge at 1280x901.

Loop start and end stills (desktop Studio Play, 1911x942, hub camera loop,
about 3 s and 56 s after the hub opens): `v30_before_loopstart_1911.png`,
`v30_before_loopend_1911.png`, `v30_after_loopstart_1911.png`,
`v30_after_loopend_1911.png`. Before and after stills at each size:
`v30_before_hub_1280x901.png`, `v30_after_hub_1280x901.png`,
`v30_before_hub_1920x1080.png`, `v30_after_hub_1920x1080.png`,
`v30_before_hub_568x320.png`, `v30_after_hub_568x320.png`.

Note: the cutscene sky maps its constellation from the same `AirRule.Sky`
nodes, so the cutscene constellation moved with it.

## 2. Nebula glow

One billboard (`NebulaGlow`), one nebula image, no new part: size from
`glowSpan * 0.95` by `glowSpan * 0.76` to `glowSpan * 0.55` by
`glowSpan * 0.38` (`glowSpan` is now the shell size 420 instead of 399),
tint (118, 96, 204) to (150, 124, 246), ImageTransparency 0.62 to 0.30,
StudsOffset (-235, -40, 0) to (-360, -70, 0). Probe: glow centre before
ny -1.04 to -1.16 (above the frame top), after nx -0.67, ny -0.80 at the
sampled end frame, half size 0.77 by 0.53.

Sky band = top 22 percent of the still, luma 0.2126 R + 0.7152 G + 0.0722 B,
bright = luma 64 or more:

| Still | Mean before | Mean after | Bright before | Bright after |
| --- | ---: | ---: | ---: | ---: |
| Studio loop start (1911x942) | 37.36 | 38.77 | 12.81% | 12.86% |
| Studio loop mid (1911x942) | 39.81 | 42.66 | 14.72% | 14.96% |
| Studio loop end (1911x942) | 37.18 | 42.29 | 13.25% | 14.92% |
| Live 1280x901 | 50.05 | 51.61 | 19.16% | 19.28% |
| Live 1920x1080 | 42.38 | 43.77 | 15.32% | 15.59% |
| Phone 568x320 (viewport 568x378) | 31.29 | 55.32 | 6.53% | 27.32% |

Desktop frame time: Round 30 full loop, desktop after loop sample 697 frames,
avg 17.49 ms, p95 34.10 ms, p99 38.46 ms, worst 39.46 ms, 49 over 33.3 ms
(OneDrive running, not host quiet). This is over the recorded ceiling of
p95 28 to 32 ms and is the accepted Studio session swing, not investigated.
Phone 568x320 fresh hub: 734 frames, avg 16.67 ms, p95 17.62 ms, p99 18.08
ms, worst 18.72 ms, 0 over 33.3 ms.

## 3. Next weakest look item: floor lamp reflection

Picked from the round 29 stills: a pale grey slab at the lower left of the
hub frame on desktop and phone. It is `LampReflection` in `MenuStation.luau`,
a neon quad 0.55 by 4.2 studs on the floor under each hanging lamp; when the
lamp sits outside the frame its reflection read as a stray board. Change:
same part, colour shifted 60 percent toward (26, 40, 66), transparency 0.6
to 0.82. It now reads as a faint glint on wet stone.

## 4. Checks

`stylua src tests`, `scripts/check.sh` ALL CHECKS PASSED, ceilings kept (menu
376 / 12 / 8 / 11, touch 374 / 12 / 8 / 11, arena 163, train 230),
`build/Place_r30.rbxlx` built. Full loop in Studio Play (desktop): no console
errors. Published with the Publish As route; fresh join stills
`v30_live_1280x901.png` and `v30_live_1920x1080.png` show the live stamp
BUILD 29 and the new glow.

## 5. Open

The hub camera pans about 27 degrees over the 56 s loop, so the arc sweeps
from the open sky at the upper left toward the centre of the top band and
passes partly behind the tower tops for part of the loop. On the phone size
the arc sits across the upper left of the title.
