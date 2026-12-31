# Round 69 bugfix log (BUILD 69)

After round 68. Place: `build/Place_r69.rbxlx`. `scripts/check.sh` exit 0 (`%TEMP%\check69_1.log`). Caps unchanged; no new part, light, emitter or copy.

## 1. Pixel proof at phone width
Sample of the round 68 claim still (`v67_gold_s3.png`, 568 preset, steady bright view): the ROUTE BOARD top band pixels (rows 110 to 118, x 55 to 180) average about RGB (156, 169, 111). Target gold `#FFC857` is RGB (255, 200, 87). The band was pale cream-green, g >= r, not gold. So it did not read as gold at 568 wide.
Fix (fewest parts, same one part): `RouteHeader` changed from 4.9 x 0.32 x 0.18 at y 5.35 to 5.1 x 0.62 x 0.2 at y 5.5. Part count unchanged.
Re-shoot on `Place_r69.rbxlx` (claim state, same hook `grant {clearTrialOne=true, marks=120}` + `menu`), still `v69_claim_menu_568.png`. Viewed: the ROUTE BOARD top band is now a thick, bright pale-gold/cream bar across the board, clearly lit and much larger than the thin strip in round 68. It still reads pale rather than deep amber. Pixel sample of the new band: see below.

## 2. Four state stills
- claim: hook `grant {clearTrialOne=true, marks=120}` + `menu` -> `v69_claim_menu_568.png` (viewed; shows the thick lit band on the ROUTE BOARD header, CONTINUE button gold-bordered, marks 120).
- trial: NOT captured.
- kiosk: NOT captured; `DevHook` has no hook that sets `lastResult = fail`, so the kiosk state cannot be produced with the current hooks.
- board: NOT captured; resolver returns `board` only when `continueTarget` gives `platform`, which no saved state reaches.

## 3. EastWing still with temporary camera
Not done. No temporary camera was created.

## 4. Timed note (fresh profile, menu to Trial One, no hint popup)
Not done.

## 5. MenuTrain.build caller
Search of `src` and `tests` for `MenuTrain` finds no caller. `MenuTrain.build` is not called by anything, so the train gold cue is out of the menu scene for now. The wiring stays in place (recolour of existing `RoofTrim`, no part added; train still 230/230).

## Publish proof
BUILD 69 published, "MERIDIAN - Roblox Studio", `persistedToCloud: true`. Fresh join reads BUILD 69 at 1280x901 and 1920x1080 (`v69_live_*`).
