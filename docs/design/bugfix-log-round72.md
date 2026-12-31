# Round 72 bugfix log (BUILD 72)

After round 71. Place `build/Place_r72.rbxlx`. check.sh exit 0. Caps unchanged; no new part/light/emitter/texture/copy.

## 1. Runtime proof
Not run in Play this round; no client print lines were captured.

## 2. Scene answer (from code)
- MenuScene.new (src/client/Menu/MenuScene.luau line 123): builds `MenuStation.build(folder, lowTier, textures, hubOptions)` and `MenuBackdrop.build(folder, station.set, ...)`.
- MenuStation.build calls `MenuHub.build(set, hubOptions)` (line 1137) and `MenuStationWing.build(set, lowTier, textures, lamps, nextAction)` (line 1148), then returns `station.hub` and `station.wing` to MenuScene.
- So MenuStation, MenuStationWing and MenuHub ARE in the menu scene. MenuTrain is NOT: `MenuTrain.build` has no caller anywhere in src or tests. The train cue is out of the scene (expected).
- Therefore the kiosk cue (RecordFrame, MenuHub) can show in the menu view; the empty kiosk still is not explained by a missing module.

## 3. Gold cue rendering
Change: RouteGoldCue SurfaceGui now created through the same `addSurface(routeHeader, Enum.NormalId.Back, 48, 0)` helper that renders the board canvases (which use Back and do show on screen), plus AlwaysOnTop, Enabled only on claim. Frame still Palette.StarGold.
Claim still v72_claim_s3.png, crop rows 98-122 x 55-180:
- 1st try modal RGB (158, 172, 123); s4 (159, 172, 119); s5 (159, 171, 121). Unchanged from round 71, so the SurfaceGui frame still does not render on the band.
- Warmest band pixel (214, 154, 92); CONTINUE button text sample (250, 229, 184) (cream white, not gold).
- Distance from the button text sample: about 150. Cue does NOT match the button.
No amber-base iteration was done (no remaining budget this round).
Likely cause to test next: the band pixels may be the lit metal part, with the SurfaceGui frame hidden or zero-sized (addSurface may leave SizingMode FixedSize with a tiny default canvas).

## 4. Trial still, EastWing temporary-camera still, timed note: not done this round.

## Publish proof
BUILD 72 published through the Publish As route. Fresh join read BUILD 72 at 1280x901 and 1920x1080 (v72_stamp_both_sizes.png viewed).
