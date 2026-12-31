# Round 94 bugfix log (BUILD 94)

After round 93. Place `build/Place_r94.rbxlx`. check.sh exit 0. No new parts, lights, textures, copy, camera key or shot list change. Counts stay 170 parts and 12 lights in the arena.

## 1. Calm the flare
Old: FlareLight on `flareCore` had range 34 at rest and burned from LightRangeIdle 16 to LightRangeKick 42 studs at peak brightness LightKick 7.5, colour (255, 214, 130) cream. Separately, the floor zone `FlareZone` was a gold Neon cylinder disc up to 30 studs across (Radius 15 x 2) at 78% opacity. That disc was the real platform repaint; cutting the light alone did not stop the flood (first test stills still showed pale yellow everywhere).
New:
- `TrialData.Flare.LightKick`: 7.5 to 1.5 (Trial One and Trial Two tables).
- `TrialData.Fx.Flare.LightRangeIdle`: 16 to 5. `LightRangeKick`: 42 to 11.
- `TrialSet.luau`: `addLight(flareCore, "FlareLight", 5, 0, color(255, 188, 104))` (range 34 to 5, colour cream to warm gold).
- `TrialEffects.luau`: FlareZone draw size capped at 12 studs across (was up to 30) and peak opacity 0.55 (was 0.78); idle range resets use `FX.Flare.LightRangeIdle` instead of the literal 34.
Why: range 11 is less than the 24 x 26 stud platform, so the light warms the space around the flare, not the whole floor. 1.5 keeps a bright point without overexposing it. Warm gold (255, 188, 104) drops the blue channel from 130 to 104, so the light stays gold instead of turning cream. Burn time, fade times, stun radius 15, stun 3 s and Count 3 are unchanged.

## 2. Stills at 568 wide from the Trial Two spawn (default camera, wave 1 up)
- `v94_t2_noflare_568.png` (4:09, FLARE 3): floor is dark navy, cold key. The cyan FrontDoorMouth threshold line reads along the bay front base to the right of the Bearer (the left part sits behind the Bearer and bench from this camera). Cold blue doorway line reads: YES.
- `v94_t2_flare_568.png` (0.35 s after Flare, toast "Flare out. Silt and Loam stagger for 3 seconds.", FLARE 2): one local warm gold pool around the Bearer, about 12 studs across; the rest of the platform stays dark navy. The cyan doorway line at the bay front base still reads to the right of the Bearer, outside the pool. Cold blue doorway line reads: YES. The flare no longer repaints the platform or hides the way in.

## 3. Phone performance, two runs inside Trial One wave 1 (568x378, 12 s each, health 100 before each run and topped up every 1.2 s during the run)
- Run 1: frames 720, mean 16.67 ms, p95 17.96 ms, max 20.99 ms, over 33 ms 0.
- Run 2 (fresh Studio session, health pre true, wave 1 reset true): frames 719, mean 16.69 ms, p95 18.01 ms, max 59.25 ms, over 33 ms 1.
- Mean p95: 17.99 ms, under 18 ms. Mean frame time 16.68 ms. Run 2 has one 59 ms hitch that lifts its p95 to 18.01; run 1 p95 is 17.96. Round 93 was 17.86 ms. No revert named; mean is under 18 ms.

## 4. Counts (from check log)
- trial arena full wave: parts=170 lights=12 emitters=3 (170/170, 12/12)
- trial two full wave: parts=194 lights=12 emitters=3
- trial train static: parts=102 lights=8 emitters=3 textures=15

## 5. Publish proof
Place_r94.rbxlx, persistedToCloud true, placeId 72188282576032. Join captured both sizes; v94_stamp_both_sizes.png reads BUILD 94 at both sizes. Pictures: v94_t2_noflare_568.png, v94_t2_flare_568.png, v94_stamp_both_sizes.png.
