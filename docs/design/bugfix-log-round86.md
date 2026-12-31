# Round 86 bugfix log (BUILD 86)

After round 85. Place `build/Place_r86.rbxlx`. check.sh exit 0. No new parts, no new textures, no copy, layout, camera-key or shot-list change.

## 1. Honest hot face (TrialTrain.luau)
- ArmrestL and ArmrestR grate bodies are now plain Neon cold blue (120, 190, 255), so the top glows at full strength; the brass_patina texture tint is off the top face.
- The existing brass_patina texture moved to the aisle-facing side face, tinted dark cold rim (24, 52, 86): ArmrestL Back face, ArmrestR Front face. The dark rim texturing stays and the texture pins hold (15 textures, 7 library ids).
- Geometry unchanged from round 85 (4.2 x 0.12 x 4.2 at (-10, 0.07, -3.0) and (10, 0.07, 3.0)). Lights unchanged: VentLeftLight and VentRightLight, brightness 2.0, range 9, colour (120, 190, 255).

## 2. Temporary proof camera (test session only, NOT in the build)
- For the proof stills only, a temporary camera was set on the live test client with R.cam: (A) rear vestibule (26.5, 5.6, 0.4) looking at (-6, 0.2, 0); (B) front end (-26.5, 5.6, -0.4) looking at (6, 0.2, 0); (C) above aisle centre (0, 7.6, 0) looking down. It existed only inside the Studio play test. The play session was stopped afterwards, so the camera is removed and is out of the build. No camera key, cutscene or shot-list entry was added or changed.

## 3. Counts (from check log)
- trial train static: parts=102 lights=8 emitters=3 textures=15
- trial train full wave: parts=230 lights=8 emitters=3
- plus the arena set untouched: 167/170 parts, 10/12 lights
- phone p95 not re-run (round 60: 17.87 ms)

## 4. Stills viewed
- v86_arena_t1_568.png (Bearer spawn, 568 wide, wave 1 up, timer 1:17): FrontDoor reads (bright cyan slab, left). VentRight now reads strongly: a bright cyan-white glowing square on the floor at the right bench edge, clearly a way in. VentLeft not visible from this angle; RearDoor not visible.
- v86_arena_ventsA_568.png (temp cam A, rear vestibule looking forward, timer 1:16): VentRight reads strongly (large bright cyan square on the right floor); FrontDoor reads far ahead (cold blue bar). VentLeft far and small; RearDoor behind the camera.
- v86_arena_ventsB_568.png (temp cam B, front end looking back, timer 1:15): VentLeft reads strongly (bright cyan square/pool on the left floor). VentRight far, not clear. RearDoor and FrontDoor out of this frame.
- v86_arena_ventsC_568.png (temp cam C, above aisle centre, timer 1:14): the Bearer's head blocks the aisle; the vents do not read.
- Verdict: the two vent mouths now glow at full strength and read as spawn sources whenever they are on the near side of the frame (VentRight from spawn and cam A; VentLeft from cam B). No single temporary frame got both vents crisp at once: the far vent is small. RearDoor was not framed in any round 86 still. Per the brief the vents are accepted at this point.

## 5. Publish proof
Place_r86.rbxlx, persistedToCloud true, placeId 72188282576032. Join captured both sizes; v86_stamp_both_sizes.png saved (reads BUILD 86 at both sizes).
