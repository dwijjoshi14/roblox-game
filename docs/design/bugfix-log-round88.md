# Round 88 log (BUILD 88)

After round 87. Place `build/Place_r88.rbxlx`. check.sh exit 0. No player-facing change went in this round: the only source change is the BUILD 88 stamp (`BuildInfo.Number = 88`, test pin updated). Violates nothing: no new parts, textures, copy, camera key or shot list change.

## 1. Animation stills: NOT taken this round
- Swing, dodge, enemy tell and Warden rise stills at 1280x901 and 568x320 were not captured. Zero new stills with the v88 prefix except the BUILD 88 stamp crop.
- Two Studio play attempts were made with a script (`r88anim.py`): start play, find client, set device "Small phone 568x320" (viewport 568x378), dev flag true, poll up to 150 s for the trial timer. Both runs ended with `flow=Menu` and no timer; Trial One never auto-started, so no swing, dodge, tell or Warden could be captured. Dev grant `{trial=true}` is not a grant option (returns "granted in memory only" with no effect).
- Blocker for round 89: the trial must be started from the menu (click START / CONTINUE on the client) or a dev hook that enters Trial One, before the pose snaps can run. The Warden recipe from round 55 is ready to reuse: enter Trial Two, `clock 149.2`, wait `broken=true`, read `dev warden` position, temporary camera beside the Warden, burst snaps for the rise.
- Size note: Studio play at the phone device gives 568x320 after crop. Studio desktop capture is 1911x782, so the 1280x901 stills have to come from the live client window (join55 method) or another 1280x901 source; this was not solved this round.

## 2. Recorded finding from round 87 (not fixed this round)
- Trial Two has no visible entry point from the Bearer spawn. From the Trial Two spawn the bay doorway sits behind the Bearer and banner and no mouth reads as a spawn source. Not fixed this round.

## 3. Counts (from check log)
- trial arena full wave: parts=170 lights=12 emitters=3
- trial two full wave: parts=194 lights=12 emitters=3
- trial train static: parts=102 lights=8 emitters=3 textures=15
- trial train full wave: parts=230 lights=8 emitters=3
- phone p95 not re-run (round 60: 17.87 ms).

## 4. Publish proof
Place_r88.rbxlx, persistedToCloud true, placeId 72188282576032. Join captured both sizes; v88_stamp_both_sizes.png saved (reads BUILD 88 at both sizes). No player-facing change went in; the build is the same game as BUILD 87 with a new stamp.
