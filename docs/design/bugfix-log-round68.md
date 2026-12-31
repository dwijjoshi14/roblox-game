# Round 68 bugfix log (BUILD 68)

After round 67 (`docs/design/bugfix-log-round67.md`). Place: `build/Place_r68.rbxlx`. `scripts/check.sh` exit 0 (`%TEMP%\check68_4.log`). Caps unchanged (menu 406/450, train 230/230). No new part, light, emitter or copy.

## Signs now wired to GoldMark (one action each)
- `RouteHeader` (ROUTE BOARD top band, `MenuStation`, menu-visible): gold on `claim`. Normal: dull brass `#5A4A2E` Metal, Transparency 0.2.
- `TrialsHeader` (TRIALS board top band, `MenuStation`): gold on `trial`. Normal: dull brass.
- `RecordFrame` (record board frame, `MenuHub`): gold on `kiosk`. Normal: BRASS Metal.
- `RoofTrim` (camera-side roof hairline, `MenuTrain`): gold on `board`. Recolour of an existing part; no part added. Normal: dull brass. NOTE: `MenuTrain.build` has no caller in `src`, so this trim is built only if something calls it; it is not in the menu scene.
- `TicketGlow` (TICKETS strip, `MenuStationWing`): gold on `claim` (round 67).

## Contrast (WCAG, strip against board face `#0F384C`)
- gold `#FFC857` vs `#0F384C`: **8.08 : 1**
- normal `#5A4A2E` vs `#0F384C`: **1.45 : 1**
Record frame and roof trim backgrounds were not resolved in code this round: not measured.

## Seen on screen
Play on `Place_r68.rbxlx`, dev `flag true`, grant `{clearTrialOne=true, marks=120}`, `menu`. Progress read `last=clear`, so the action is `claim`. Still `v68_claim_menu_568.png` (568 preset, real menu camera): the left ROUTE BOARD top band is lit and brighter than the centre board bar, but I could not confirm it reads gold at that size; no pixel sample was taken. EastWing shot with temporary camera: not done (the temporary camera was not created).

## Still to do
- confirm the ROUTE BOARD gold reads gold at 568 wide (pixel sample) and measure its on-screen contrast
- EastWing TICKETS strip still with a temporary camera (never committed)
- stills for trial, kiosk, board states
- timed fresh-profile menu to Trial One note (walking needs stick drive; not driven)
- `MenuTrain.build` caller check

## Publish proof
BUILD 68 published, "MERIDIAN - Roblox Studio", `persistedToCloud: true`. Fresh join reads BUILD 68 at 1280x901 and 1920x1080 (`v68_live_*`, `v68_stamp_both_sizes.png`).
