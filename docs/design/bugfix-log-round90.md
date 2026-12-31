# Round 90 log (BUILD 90)

After round 89. Place `build/Place_r90.rbxlx`. check.sh exit 0. No player-facing change went in: only the BUILD 90 stamp (`BuildInfo.Number = 90`, test pin updated). Violates nothing: no new parts, textures, copy, camera key or shot list change.

## 1. Held-frame capture attempt (r90.py, round 55 RenderStep freeze technique)
- Trial One started by the real menu click ENTER THE LINE on the phone device: probe `timer=1:29 sets=t1:true t2:false flow=Playing`. Wave 1 banner "Wave 1. Moths at the vents. Eyes in the dark."
- Swing: hold armed on ArcBlade count >= 2; R.action Swing -> `held swing parts=13 arcs=3`; temporary camera (not in the build) placed to the Bearer's side and slightly behind; snap `v90_swing_held`. Read: the Bearer's cap and shoulder fill the left half of the frame, only a small white-cyan piece of the arc shows beside the torso. The baton arc is NOT readable; the body still fills the frame.
- Dodge: hold armed on a root tilt threshold (|RightVector.Y| > 0.45 or UpVector.Y < 0.82); Q pressed; hold never triggered (stayed "armed" 2 s). Roll tilt is not carried by the root CFrame, so this trigger missed it. NOT captured.
- Enemy tell: hold armed on nearest Silt/Loam within 2.7 studs of the Bearer and freezing that model's parts; during the 16 s wait the Bearer was downed (state toast "Your feet gave. The dark keeps your seat."). Hold never triggered. NOT captured.
- Warden: grant { hub=true, clearTrialOne=true, marks=500, clearCount=1 }, menu, CONTINUE -> `timer=4:30 t2:true flow=Playing`; hold armed for a Loam with GetScale() > 1.08, clock 149.2 -> room `wave=3 elapsed=156 broken=true`. Hold never triggered (no client model matched the scale test within 10 s; the round 89 readout format `WARDEN:15.2,-2.5:x1.15` is server-side). NOT captured.
- Temporary camera was set only inside the Studio play test and was removed when play stopped; it is out of the build. No camera key or shot list changed.

## 2. Capture closed
- Readable: none of the four at 568.
- Not readable / not captured: swing (held, but the Bearer body fills the frame and hides the arc), dodge (hold trigger missed the roll), enemy tell (hold never fired before the Bearer was downed), Warden rise (hold never fired; client-side Warden name/scale test missed).
- Per the brief the item is closed: no new capture method was started. Pictures holds `v90_swing_contact_568.png` (swing held frame, as evidence) and `v90_stamp_both_sizes.png`.

## 3. Counts and proof
- trial arena full wave 170 parts / 12 lights / 3 emitters; trial two full wave 194 / 12 / 3; trial train 102 static, 230 full wave, 8 lights, 15 textures. phone p95 not re-run (round 60: 17.87 ms).
- Place_r90.rbxlx, persistedToCloud true, placeId 72188282576032. Join captured both sizes; v90_stamp_both_sizes.png reads BUILD 90 at both sizes. Recorded, unfixed: Trial Two has no visible entry point from the Bearer spawn.
