# Round 87 bugfix log (BUILD 87)

After round 86. Place `build/Place_r87.rbxlx`. check.sh exit 0. No new textures, no copy, layout, camera-key or shot-list change.

## 0. Point-name mismatch found first
`FrontDoor`, `RearDoor`, `WindowGapL`, `Rack` are Trial One points (TrialTrain.luau lines ~1255-1260), not TrialSet points. Trial Two (TrialSet.luau) wave points are CarriageFront, CarriageRear, PlatformLeft, PlatformRight, KioskEnd, HallEnd, FarBack and SpanEdge (TrialSet.luau ~648-656; TrialData.trialTwoWaveList). Of the five names in the brief only SpanEdge is in TrialSet. FrontDoor (round 82) and RearDoor (round 84, VestibuleTrimRL) were already treated in TrialTrain; WindowGapL and Rack were left alone (train at 102/102 parts, no free parts, no swap chosen this round).

## 1. Trial Two entry points: 3 free parts used where nothing existed (TrialSet.luau, after Cupboard)
- `FrontDoorMouth` = CarriageFront. New part, Neon cold blue (120, 190, 255): Vector3.new(5.0, 0.08, 0.6) at (0, 0.05, -7.9), a threshold strip across the bay doorway gap (x -2.5..2.5) on the floor.
- `RearDoorMouth` = CarriageRear. New part, Neon cold blue: Vector3.new(0.12, 1.8, 2.6) at (11.55, 0.9, -10.7), a low glowing gap at the base of the bay right wall. Carries `RearMouthLight`.
- `SpanEdgeMouth` = SpanEdge. New part, Neon cold blue: Vector3.new(0.5, 0.08, 8) at (13.0, 0.05, -4), a strip at the far-deck step edge beside the SpanEdge point (14.5, 0, -4). Carries `SpanEdgeLight`.
- All three: CanCollide false, CastShadow false. No existing trim at these points, so all 3 free parts were spent here.
- Not treated: PlatformLeft, PlatformRight, KioskEnd, HallEnd (HallGlow already glows cold at the hall), FarBack. No parts or lights left.

## 2. Lights: 2 free lights spent
- `addLight(rearMouth, "RearMouthLight", 8, 1.6, (120, 190, 255))` and `addLight(spanMouth, "SpanEdgeLight", 8, 1.6, (120, 190, 255))`: cold blue, brightness 1.6, range 8 (dim, short). Arena lights 10 -> 12 of 12.

## 3. Counts (from check log)
- trial arena full wave: parts=170 lights=12 emitters=3 (170/170 parts, 12/12 lights)
- trial two full wave (6 Loam + 4 Silt): parts=194 lights=12 emitters=3
- static Trial Two 50 parts / 12 lights (was 47 / 10); TrialData.TrialTwo.Budget and the pins in tests/trial/one_support.luau and tests/trial.spec.luau updated to 50 static, 194 worst wave, 12 lights.
- Trial train untouched: 102 static, 230 full wave, 8 lights, 15 textures.
- phone p95 not re-run (round 60: 17.87 ms).

## 4. Temporary proof camera (test session only, NOT in the build)
- Temporary cameras set on the live test client with R.cam after entering Trial Two: A (0.6, 3.2, -8.6) -> (11, 0.6, -10.9) inside the bay at the right wall; B (-6, 4.5, 5) -> (14, 0.3, -6) wide toward the bay and deck; C (18, 4.2, 3) -> (12.5, 0, -4) at the deck step; D (-24, 3.5, 0) -> (8, 0.6, -10.7) from the far-left platform through the bay doorway. They existed only in the Studio play test and were removed when the session stopped; they are out of the build. No camera key or shot list changed.

## 5. Stills viewed (568 wide, wave 1 up, "Wave 1. Silt at the door...")
- v87_arena_t2_568.png (Trial Two Bearer spawn, default view): the bay doorway sits behind the Bearer and banner; no entry point clearly reads as a source from here. The bright vertical glow at the right edge is the bay window/kiosk light, not a mouth.
- v87_arena_t2_bay_568.png (temp cam A, inside the bay): RearDoor (RearDoorMouth) reads clearly: bright cyan strip at the wall base on the left with a cold blue pool on the floor. CarriageRear enemies stand beside it.
- v87_arena_t2_gate_568.png (temp cam D, from far-left platform through the doorway): FrontDoor (FrontDoorMouth) shows as a thin cyan line across the doorway threshold at floor level; it reads as a lit threshold, modest, partly behind the Bearer.
- v87_arena_t2_wide_568.png (temp cam B, wide): the doorway is a dark opening with a faint cyan sliver at its base; weak. Red damage vignette over the frame.
- v87_arena_t2_span_568.png (temp cam C, deck step): SpanEdge (SpanEdgeMouth) does NOT read clearly; the cyan edge strip is hidden behind the Bearer and HUD; the bright pink square under the enemy is the hit/selection highlight, not a mouth. Weak.
- Verdict: RearDoor (Trial Two) reads. FrontDoor (Trial Two bay threshold) is modest. SpanEdge is weak. WindowGapL and Rack are Trial One points and were not touched this round. Default spawn view shows no mouth clearly.

## 6. Publish proof
Place_r87.rbxlx, persistedToCloud true, placeId 72188282576032. Join captured both sizes; v87_stamp_both_sizes.png saved (reads BUILD 87 at both sizes).
