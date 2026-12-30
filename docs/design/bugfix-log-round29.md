# Round 29: hub look, pack beat, hub open cover, frame record

BUILD 29 carries the round 28b work plus this round. Live stamp read
BUILD 29 on the published place after the final publish.

## 1. Build and publish

No code change in step 1. Stamp stays BUILD 29 in `MenuUI.luau`. Published
through Publish As, joined live twice, read the stamp bottom right on both
joins. Stills: `v29_live_1280x901.png`, `v29_live_1920x1080.png`,
`v29_before_hub_1280x901.png`, `v29_before_hub_568x320.png`.

## 2. Frame record

`docs/design/performance-budget.md` round 29 section has one table of every
after loop sample from rounds 24 to 29 and the sentence that the swing is a
Studio Play sampling effect not tied to game code. Round 29 desktop sample
loop b: 663 frames, avg 18.41 ms, p95 35.19 ms, 105 over 33.3 ms, OneDrive
running. Round 29 phone device 568x320 sample loop a: 731 frames, avg
16.66 ms, p95 17.64 ms, max 18.43 ms, 0 over. Fog stays 52/360, no soft pass
added.

## 3a. Hub background (MenuBackdrop, AirRule)

- `facadeTexture` takes a brightness; the near blocks use 0.42, so the window
  wall behind the hub is dark mass with dim windows instead of bright panes.
- Mid towers: only odd towers get a window grid.
- Far ring: no window grid; dark slabs only.
- The nebula glow billboard moves with `StudsOffset` (-235, -40, 0) from the
  sky rig into the hub top band. No new part.
- Constellation: seven stars on one shallow arc (x -104 to 18, y 80 to 100,
  z -268 to -280); drift yaw 0.01 to 0.002 so the shape stays in frame.
- No grade values changed. Counts kept: menu 376 / 12 / 8 / 11, touch 374 /
  12 / 8 / 11.

Before: `v29_before_hub_1280x901.png`, `v29_before_hub_568x320.png`.
After: `v29_after_hub_1280x901.png`, `v29_after_hub_1920x1080.png`,
`v29_after_hub_568x320.png`.

## 3b. Pack opening (TrialHud)

- Panel opens with a 0.36 s Quint slide up, no scale or Back pop.
- Slow build 0.5 s: seam eases down the panel, rows stay hidden, the gold
  window hum fades in over the build, the open sound plays at the end.
- Cards drop from the seam (fold to full height, k squared), land 2 px low
  and settle in 0.16 s, each with a gold hit. Total beat capped at 2.1 s.
- Every card has a 2 px gold rule on its left edge and its note line in gold.
- Hum fades out 0.4 s when the last card rests. P or CLOSE stops the beat and
  restores rows (position, size, visible).
- Sound ids: only existing `CUT_SFX_Gold_Window_Hum` (existing cue) and the
  pack open sound.

Stills at 568x320: `v29_after_pack_build_568x320.png`,
`v29_after_pack_drop_568x320.png`, `v29_after_pack_settle_568x320.png`,
`v29_after_pack_rest_568x320.png`. Desktop: `v29_after_pack_build_1280.png`,
`v29_after_pack_drop_1280.png`, `v29_after_pack_rest_1280.png`.

## 3c. Transition (MenuController)

The loading screen to hub handover was the one seam with no cover: the hub
appeared on the frame after the loading screen went. `MenuController.open`
now builds `MenuOpenVeil` (black cover, gold 2 px seal rule with 14 px soft
halo, 34 percent width), holds black 0.22 s, draws the rule in 0.26 s, then
lifts the cover in 0.55 s. Reduce Motion skips it. The cover is destroyed on
menu close. The black hold and gold seal rule match the trial arrival.

Hold before: 0.00 s, no cover. Hold after: 0.22 s by the code constants, then
0.26 s rule and 0.55 s lift. Not timed in Studio Play: a fresh memory profile
always routes to the cutscene, so the loading to hub path was not reached in
Play this round.

## 4. Checks

`stylua src tests`, `scripts/check.sh` ALL CHECKS PASSED, ceilings kept,
`rojo build -o build/Place_r29.rbxlx`.

Play runs: phone device 568x320 full loop (loop a, `loop29x.py a`) and
desktop loop (loop b). Console errors: none in either run. Desktop after
loop sample in the table above.

## 5. Open

The gold star halo sits at the right edge of the desktop hub frame and is cut
off. The nebula glow behind the skyline is subtle. The loading to hub hold is
not measured in Play.
