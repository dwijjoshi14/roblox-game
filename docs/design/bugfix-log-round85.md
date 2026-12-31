# Round 85 bugfix log (BUILD 85)

After round 84. Place `build/Place_r85.rbxlx`. check.sh exit 0. Swaps inside the train caps; no new parts, no new textures, no copy, layout or camera-key change.

## 1. Two vent mouths: ArmrestL / ArmrestR become square floor grates (TrialTrain.luau)
- No short floor trim exists at the vent points; the nearest floor-level trim parts were the two armrests already swapped in round 84. They are kept as the swapped parts and reshaped in place of the old bench-length strips.
- ArmrestL: now Vector3.new(4.2, 0.12, 4.2) at (-10, 0.07, -3.0), a square Neon grate sitting in the floor at the VentLeft point (-10, 0, -3.2). Body colour dark cold rim (24, 52, 86); top face uses the existing brass_patina texture tinted hot cold blue (120, 190, 255).
- ArmrestR: twin at (10, 0.07, 3.0) at the VentRight point (10, 0, 3.2).
- Size note: MaterialLibrary.applyFace skips parts under MIN_SPAN 4, so a 2.2 x 1.8 grate lost the texture and the texture pins failed (textures 13, 3 FAILs). The grates are 4.2 x 4.2 x 0.12 (still about 1/5 of the old 20-stud armrest length) so the existing texture applies and the pins hold at 15 textures.
- RearDoor mouth (VestibuleTrimRL) and FrontDoor/DoorGap unchanged from rounds 82 and 84.

## 2. Vent lights raised one step
- VentLeftLight and VentRightLight: brightness 2.0, range 9, colour (120, 190, 255), still on the two vent parts. Train lights stay at 8 of 12.

## 3. Counts (from check log)
- trial train static: parts=102 lights=8 emitters=3 textures=15
- trial train full wave: parts=230 lights=8 emitters=3
- plus the arena set untouched: 167/170 parts, 10/12 lights
- phone p95 not re-run (round 60: 17.87 ms)

## 4. Stills viewed
- v85_arena_t1_568.png (Bearer spawn, 568 wide, wave 1 up, timer 1:17): FrontDoor reads (bright cyan slab, left). VentRight shows as a small blue-outlined square glow on the floor at the right bench edge; it reads as a floor hatch but it is modest, not a strong mouth. VentLeft not visible from this angle; RearDoor not visible.
- v85_arena_vents_568.png and v85_arena_vents2_568.png (camera set to the front end of the car looking down the aisle, timers 1:16 and 1:15): the Bearer and the aisle are in frame, with a pale lamp pool on the left bench, but neither vent grate is clearly in frame or readable. The second angle did not get both vents into frame.
- Verdict: still weak. Per the brief no further idea was tried this round.

## 5. Next step for round 86
The hot top face on the grates reads dim in the dark, and the second camera position was wrong for framing both vents. Next round: make the hot face brighter (e.g. a Neon hot inner part colour instead of a texture tint, or a second small hot strip part from a swap) and frame the second still from above the aisle centre or from the rear vestibule looking forward.

## 6. Publish proof
Place_r85.rbxlx, persistedToCloud true, placeId 72188282576032. Join captured both sizes; v85_stamp_both_sizes.png saved (reads BUILD 85 at both sizes).
