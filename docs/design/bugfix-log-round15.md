# Bugfix log: round 15

Round 15: one low warm fill light in Trial One, a read for the pack open, and a
fresh look at the 1280 CONTINUE hover.

## 1. Trial One fill light

Change (`TrialEffects.luau`, `refreshWarmLamps`): one invisible anchor part
`FillAnchor` in `TrialOneSet` with one `PointLight` (colour 255,214,172,
Brightness 0.55, Range 24, Shadows off) at `(LampWarmL.X + 2.0, 4.4, -5.0)`,
low in front of the doors. No fixture is visible on camera. It is destroyed on
trial stop and on a set switch. The arena budget gains one light. The baked
place counts do not change (the light is made by the client only while Trial
One runs).

Measurement: 11 frames every 0.15 s from 2.5 s to 4.0 s after Trial One starts,
and 8 frames every 0.4 s from 12.6 s to 15.4 s (wave 1), fresh profile with the
cutscene, same path as v14. Window mask: two rectangles over the tunnel window
openings in the 587 x 411 grab, (345,163)-(587,200) and (10,163)-(205,200).
"Dark, carriage" counts luminance < 20 outside that mask.

| Window | Build | Mean | Dark, carriage (<20) | Dark in mask | Bright (>=200) |
| --- | --- | --- | --- | --- | --- |
| 2.5 to 4.0 s | v14 (single frame 3.0 s) | 47.7 | 24.6 % | 5.3 % | 3.18 % |
| 2.5 to 4.0 s | v15 (11 frames) | 50.9 | 16.1 % | 5.0 % | 4.25 % |
| wave 1 | v14 (single frame 13 s) | 46.8 | 27.1 % | 4.8 % | 3.71 % |
| wave 1 | v15 (8 frames) | 49.9 | 16.1 % | 4.8 % | 4.09 % |

Unmasked dark share in v15: 16.1 + 5.0 = 21.1 % (2.5 to 4.0 s) and 16.1 + 4.8 =
20.9 % (wave 1), inside the 18 to 22 % target. The tunnel is about a quarter of
the dark, not most of it.

Weakest thing left: before is single frames from v14, not a window mean, since
v14 was not captured as a frame window.

## 2. Pack opening

Change (`TrialHud.luau`): on open, `startPackOpen()` draws a gold seam down the
panel centre (grows in 0.2 s, splits 10 px wide by 0.38 s, fades out by 0.6 s).
The pack cards fly out from the seam centre to their row slots with a 0.09 s
stagger and alternating tilt, over 0.55 s each. Each card lands with its own
gold `LandHit` flash (0.26 s). Five cards finish in 0.2 + 4 x 0.09 + 0.55 + 0.26
= 1.37 s, under 1.6 s. P (or CLOSE) closes the pack at any point and stops the
open at once. One gold accent, no beam.

Frames added:
- `Seam`: one Frame per open (destroyed at the end).
- `LandHit`: one Frame plus one UICorner per card, each made on landing and
  destroyed 0.31 s later.
- No new permanent instances; rows, panel and labels are unchanged.

Frames (587 x 411 Studio Play grab), captured mid-grab times:
- `v15_pack_020.png` 0.00 to 0.22 s: seam full height, cards fanned mid-flight.
- `v15_pack_060.png` 0.32 to 0.54 s: seam wide, first card landed, two in flight.
- `v15_pack_100.png` 0.72 to 0.94 s: seam almost gone, Flares card shows the gold hit.
- `v15_pack_150.png` 1.22 to 1.43 s: all three cards landed, panel settled.
- Skip test: P at 0.4 s, panel visible false 0.35 s later (`v15_pack_skipped.png`).

Weakest thing left: the screen grab takes about 0.22 s, so the four frames land
at about 0.11, 0.43, 0.83 and 1.33 s, not on the exact 0.2/0.6/1.0/1.5 grid.

## 3. The 1280 hover

Hover fill lift: `DEEP_PANEL_HOT` lerp toward gold 0.22 -> 0.40. Border 3 and
scale 1.04 unchanged from round 14; `HoverGlow` halo and white label unchanged.

Region measurement on the live stills (changed pixels, threshold > 6):

| Build, 1280 | Label box | Fill box | Border top / bottom | Bar box | Bar + halo |
| --- | --- | --- | --- | --- | --- |
| v14 | 0 | 0 | 6 / 0 | 454 | 1409 |
| v15 | 0 | 0 | 34 / 12 | 641 | 2439 |

At 1280 the live stills show no change inside the bar at all: the label, the
fill and the border do not move. The pixel sample at the bar centre is the same
rest colour (9, 18, 35) in the rest and hover grabs. The hover state does not
reach the live Player in these captures, so the 1280 hover is not confirmed.

Weakest thing left: this is the open item. The hover reads in the Studio
harness and the code changes are in, but the live join captures do not show it
on the bar at 1280 or 1920.

## Checks

- stylua: clean.
- `scripts/check.sh`: ALL CHECKS PASSED.
- Loops: two full loops on `build/Place_r15.rbxlx`.
- Publishes v15, live join at 1280 x 901 and 1920 x 1080.
