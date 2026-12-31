# Round 89 log (BUILD 89)

After round 88. Place `build/Place_r89.rbxlx`. check.sh exit 0. No player-facing change went in: the only source change is the BUILD 89 stamp (`BuildInfo.Number = 89`, test pin updated).

## 1. Trial started from the client menu (blocker cleared)
- Flag true, then `dev menu` ("true menu open"). Menu buttons read by btns: JumpButton, EnterTheLine " ENTER THE LINE", Ledger, Settings, Primary " CONTINUE".
- Clicked EnterTheLine at (180, 266) on the phone device (Small phone 568x320, viewport 568x378). Probe right after: `timer=1:29 hudhp=100 sets=t1:true t2:false flow=Playing`. Toast: "The tunnel. 40 Marks. The doors hold shut." So one click registered and Trial One started with no dev flag start.

## 2. Pose captures at 568 wide, Trial One, wave 1 up (banner "Wave 1. Moths at the vents. Eyes in the dark.")
- Swing (R.action Swing, snaps ~0.09/0.19/0.29 s after): `v89_swing_wind_568.png` (swing_a) shows a large brown model right in front of the camera (orange outline) blocking the view; the Bearer and baton are not visible. `v89_swing_568.png` (swing_b) shows the Bearer small at centre in front of the bright front door, arms at sides, no baton arc. swing_c shows the Bearer by the bench, no arc. Verdict: the swing wind-up and contact are NOT readable at 568 in these frames.
- Dodge (Q key, snaps ~0.10/0.20/0.30 s after): `v89_dodge_568.png` (dodge_a) is filled by the Bearer body mid-roll against the camera, not a readable roll; dodge_b and dodge_c show the Bearer standing again with enemies beside. Verdict: the roll peak tilt is NOT visible.
- Enemy tell (10 frames, 0.22 s apart, health reset to 100 each): `v89_enemy_tell_568.png` (tell_0) and the other nine frames show the Bearer standing centre, a Silt with a yellow outline on the left, the lit floor strips; no clear telegraph pose is readable at 568. Verdict: the tell is NOT visible in these frames.
- Warden rise (Trial Two, round 55 recipe): granted { hub=true, clearTrialOne=true, marks=500, clearCount=1 }, `dev menu`, clicked Primary " CONTINUE" at (74, 192); probe: `timer=4:30 sets=t1:false t2:true flow=Playing`. `dev clock 149.2` -> room `wave=3 elapsed=150 broken=true`. Warden readout: `wardens=1 ... WARDEN:15.2,-2.5:x1.15`. Temporary camera set beside it at eye (9.2, 2.8, 1.7) looking at (15.2, 1.4, -2.5); it existed only in the play test and is out of the build. 10 burst frames, 0.22 s apart: `v89_warden_rise_568.png` (warden_0) shows the banner "HIDDEN TRIAL // THE WARDEN BELOW - The deck is gone. Cut the core. Climb back to the hall." and a crowd of large pale Loam/Silt models around the Bearer on the far deck. The Warden is in that crowd (size x1.15) but the rise pose itself is NOT isolated: the player, earlier Loam waves and the Warden overlap in every frame. Warden on screen is proven by the banner and `wardens=1` readout, not by a readable rising silhouette.

## 3. 1280x901
- Not taken. Studio play desktop capture is 1911x782, and the live client window cannot trigger dev poses. Only the 568 set is delivered this round.

## 4. Recorded finding from round 87 (not fixed)
- Trial Two has no visible entry point from the Bearer spawn. Stays recorded and unfixed.

## 5. Counts (from check log)
- trial arena full wave: parts=170 lights=12 emitters=3
- trial two full wave: parts=194 lights=12 emitters=3
- trial train static: parts=102 lights=8 emitters=3 textures=15; full wave: parts=230 lights=8
- phone p95 not re-run (round 60: 17.87 ms).

## 6. Publish proof
Place_r89.rbxlx, persistedToCloud true, placeId 72188282576032. Join captured both sizes; v89_stamp_both_sizes.png saved (reads BUILD 89 at both sizes). No player-facing change went in.
