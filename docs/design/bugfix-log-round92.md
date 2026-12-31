# Round 92 bugfix log (BUILD 92)

After round 91 (uncommitted work landed here). Place `build/Place_r92.rbxlx`. check.sh exit 0. No new parts, lights, textures, copy, camera key or shot list change.

## 1. Cutscene wait (blocker from round 91 cleared)
- Cause confirmed: opening cutscene lasts 93.4 s. Polled the client after `flag true`, calling `dev menu` every 3 s, up to 120 s.
- Log: t=0 s `cut=true flow=Cutscene enterBtn=False`; t=10..80 s `cut=true flow=Menu enterBtn=False`; **ready at 94.2 s**: `cut=false hudhp=100 sets=t1:true t2:false flow=Menu enterBtn=yes`.
- Clicked ENTER THE LINE; probe right after: `cut=false timer=1:29 hudhp=100 sets=t1:true t2:false flow=Playing`. Trial One started from the real button.

## 2. Trial Two spawn still (v92_t2_spawn_568.png, default camera, 568 wide, wave 1 up "Wave 1. Silt at the door...")
- Viewed. The Bearer stands centre with a Silt on each side, banner up. The frame is dominated by a very bright pale-yellow light flood across the whole platform floor (a broad gold light pool); the platform reads washed out.
- The cold-blue threshold strip (FrontDoorMouth, lengthened this round) is NOT distinguishable on either side of the Bearer in this frame against the yellow flood.
- Verdict: a player still does not see where the wave comes from in the default spawn still. The lengthening moved the strip to 11.0 x 0.1 x 0.7 at (0, 0.06, -7.72) but did not make it read; the yellow floor flood hides it. Next step is a lighting fix (that flood), not more geometry.

## 3. Phone performance: NOT measured this round
- The two 12 s runs at 568 wide were attempted in the same session (fps57 FR loop, phone device 568x378). Both runs returned a Studio tool error instead of numbers: "attempt to perform arithmetic (add) on nil and number" (FR watcher code from round 57 is stale against the current TrialState events).
- No fresh p95, mean, max, frame count or frames-over-33 ms exist. Last valid reading stays 17.87 ms from round 60. Whether the mean is over 18 ms is unknown, so no revert is named.

## 4. Counts (from check log)
- trial arena full wave: parts=170 lights=12 emitters=3 (170/170, 12/12)
- trial two full wave: parts=194 lights=12 emitters=3
- trial train static: parts=102 lights=8 emitters=3 textures=15; full wave: parts=230 lights=8
- FrontDoorMouth change landed: Vector3.new(11.0, 0.1, 0.7) at (0, 0.06, -7.72), Neon cold blue (120, 190, 255), same single part (swap count unchanged).

## 5. Publish proof
Place_r92.rbxlx, persistedToCloud true, placeId 72188282576032. Join captured both sizes; v92_stamp_both_sizes.png reads BUILD 92 at both sizes. Pictures: v92_t2_spawn_568.png, v92_stamp_both_sizes.png.
