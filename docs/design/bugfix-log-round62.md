# Round 62 bugfix log (BUILD 62)

Reads after `docs/design/bugfix-log-round61.md`. Place file: `build/Place_r62.rbxlx`.
`bash scripts/check.sh` exit 0 (`%TEMP%\check62_1.log`). Caps unchanged: arena
167/170, 10/12 lights, 3/8 emitters; menu 406/450, 12/8; cutscene 373, 12/8;
train 230, 6/3. No texture, copy, camera key, shot list, WalkSpeed or top speed
change. The only code change is the BUILD 62 stamp in MenuUI and the spec pin.

## What this round did NOT deliver

- Step 1 (phone controls overlap with DEPARTURES pill and save strip, thumb
  reach at 568 x 320 and 360 x 640, fixes, annotated stills, before/after
  target lists): not done. No layout change. No target moved.
- Step 2 (hub and train gold next action for claim, board, trial, kiosk;
  wayfinding contrast check; stills of gold states; timed fresh profile): not
  done. No colour or sign change.
- Run lean measurement and 1280 x 901 movement stills: not started.

No before/after numbers this round because no behaviour changed.

## What was read (no change made)

- `src/client/Menu/MenuUI.luau` is the 2D menu footer: BoardHeader (the
  DEPARTURES pill), SaveStrip, primary button, secondary row (ENTER THE LINE,
  LEDGER, SETTINGS). Its layout stacks the pill, strip and buttons in one list,
  so they cannot overlap each other. On paper at 568 x 320 compact the panel is
  140 px tall with a 32 px bottom pad; at 360 x 640 the secondary row widths
  (141 + 72 + 89 px plus 2 x 8 px padding = 318 px) fit the 320 px column.
- No separate hub or train touch-control module was found under `src/client`.
  The hub/train action words (claim, board, trial, kiosk) sit on 3D station
  boards and signs in `MenuStation`, `MenuStationWing`, `MenuTrain` and
  `MenuHub`; the phone-control overlap and the gold next action need a full
  turn with those files open first. They were not started this round.

## Flare hitch
Left open as agreed (no work this round).

## Publish proof
BUILD 62 published through the full route. Title "MERIDIAN - Roblox Studio",
`persistedToCloud: true`, placeId 72188282576032. Fresh live join reads
**BUILD 62** at 1280 x 901 and 1920 x 1080 (`v62_live_1280x901_build62.png`,
`v62_live_1920x1080_build62.png`, `v62_stamp_both_sizes.png`).
