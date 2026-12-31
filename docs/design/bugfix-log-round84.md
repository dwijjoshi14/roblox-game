# Round 84 bugfix log (BUILD 84)

After round 83. Place `build/Place_r84.rbxlx`. check.sh exit 0. Swaps inside the train caps; no new parts, no new textures, no copy, layout or camera change.

## 1. Three swaps in TrialTrain.luau (same place, same size)
- VentLeft: `ArmrestL` (worn brass armrest along the left bench aisle edge, 20 x 0.14 x 0.32 at (0, 0.57, -3.62), next to the VentLeft point (-10, 0, -3.2)) is now a Neon part in dark cold rim (24, 52, 86) with the existing brass_patina face texture tinted hot cold blue (120, 190, 255) on Top. Non-essential trim: the bench, back and twin armrest stay; it reads as a glowing vent slot along the aisle floor edge.
- VentRight: `ArmrestR` (twin, at (0, 0.57, 3.62), next to the VentRight point (10, 0, 3.2)) treated the same way.
- RearDoor: `VestibuleTrimRL` (thin brass doorway trim, 0.16 x 6.9 x 0.14 at (20.66, 3.5, -2.14), on the rear vestibule doorway next to the RearDoor point (21.2, 0, 0)) is now a Neon part in hot cold blue (120, 190, 255). The other three vestibule trims stay brass.
## 2. Lights: two added on the vents
- `addLight(armrestL, "VentLeftLight", 7, 1.0, (120, 190, 255))` and `addLight(armrestR, "VentRightLight", 7, 1.0, (120, 190, 255))`: dim, range 7, cold blue. Train lights 6 -> 8 of 12 cap. The pin in tests/trial/one_support.luau changed from 'train lights are 6' to 'train lights are 8'.
## 3. Counts (from check log)
- trial train static: parts=102 lights=8 emitters=3 textures=15
- trial train full wave: parts=230 lights=8 emitters=3
- plus the arena set untouched: 167/170 parts, 10/12 lights
- phone p95 not re-run (round 60: 17.87 ms)
## 4. Stills viewed
- v84_arena_t1_568.png (Bearer spawn, 568 wide, wave 1 up, timer 1:17): FrontDoor reads (bright cyan slab, left); VentRight shows a faint cold blue line along the right bench aisle edge, weak; VentLeft not visible; RearDoor not visible.
- v84_arena_t1_vent_use_568.png (4.5 s later, timer 1:13, wave 1 up): a Bearer in frame and enemies out on the floor, FrontDoor bright; no clear view of an enemy at a vent mouth.
## 5. Publish proof
Place_r84.rbxlx, persistedToCloud true, placeId 72188282576032. Join captured both sizes; v84_stamp_both_sizes.png saved (reads BUILD 84 at both sizes).
