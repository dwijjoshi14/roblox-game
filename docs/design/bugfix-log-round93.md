# Round 93 bugfix log (BUILD 93)

After round 92. Place `build/Place_r93.rbxlx`. check.sh exit 0. No new parts, lights, textures, copy, camera key or shot list change. Only source change: BUILD 93 stamp (`BuildInfo.Number = 93`, test pin updated).

## 1. Phone performance: measured with a new simplified runner
- Old round 57 runner dropped. New runner (`r93.py`): client-side RenderStepped delta collector for 12 s, computed in Lua with guards (empty check, sorted list, p95 at floor(n*0.95), mean, max, count over 33 ms). Device: Small phone 568x320, reported viewport 568x378.
- Trial started by the real ENTER THE LINE click (cutscene wait; ready after 2.0 s this run because the cutscene had already played): probe `timer=1:29 flow=Playing`.
- RUN r1 (Trial One, wave 1 reset true, wave 1 active): `vp=568x378 frames=720 mean=16.66 p95=17.98 max=19.89 over33=0`
- RUN r2: `vp=568x378 frames=721 mean=16.64 p95=17.73 max=18.75 over33=0`
- Caveat: before r2 the wave reset returned "no active trial" (the Bearer stood still under wave 1 in r1 and was downed), so r2 measured the client at 568 wide right after the trial ended, not under a live wave. r2 is a valid 568-wide frame-time sample but not a wave-1 sample.
- Result: mean p95 of the two runs = 17.86 ms (17.98 and 17.73), against 17.87 ms from round 60. Mean frame time 16.66 / 16.64 ms, max 19.89 / 18.75 ms, 1441 frames total, 0 frames over 33 ms. The mean is under 18 ms, so no revert is named.

## 2. Yellow floor flood at the Trial Two spawn: source found, no light change needed
- Source: the gold FlareLight on `flareCore` (range 34, colour 255, 214, 130), turned on by TrialEffects when a signal flare burns. It was not a permanent Trial Two light: the round 92 stale runner fired a flare at the spawn point before it errored, and that burning pool washed the whole platform pale yellow in the v92 still.
- Fresh session with the new runner (fires nothing): `v93_t2_spawn_568.png` viewed (default camera, 568 wide, wave 1 up, timer 4:09, FLARE 3 in inventory). The floor is dark navy with a cold key; there is no yellow flood. The FrontDoorMouth threshold strip (Neon cold blue 120, 190, 255, 11.0 x 0.1 x 0.7 at (0, 0.06, -7.72)) shows as a bright cyan line across the bay front base on BOTH sides of the Bearer's silhouette (left of the Bearer and right of the Bearer).
- Answer: yes. A player at the Trial Two spawn now sees a cold blue line across the bay front and can tell where the wave comes from. No light or material was moved or dimmed; FlareLight was left as is because it is the player's flare, not a spawn light.

## 3. Counts (from check log)
- trial arena full wave: parts=170 lights=12 emitters=3 (170/170, 12/12)
- trial two full wave: parts=194 lights=12 emitters=3
- trial train static: parts=102 lights=8 emitters=3 textures=15; full wave: parts=230 lights=8

## 4. Publish proof
Place_r93.rbxlx, persistedToCloud true, placeId 72188282576032. Join captured both sizes; v93_stamp_both_sizes.png reads BUILD 93 at both sizes. Pictures: v93_t2_spawn_568.png, v93_stamp_both_sizes.png.
