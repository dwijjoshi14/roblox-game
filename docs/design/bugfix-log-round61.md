# Round 61 bugfix log (BUILD 61)

Reads after `docs/design/bugfix-log-round60.md`. Place file: `build/Place_r61.rbxlx`.
`bash scripts/check.sh` exit 0 (`%TEMP%\check61_1.log`). Caps unchanged: arena
167/170, 10/12 lights, 3/8 emitters; menu 406/450, 12/8; cutscene 373, 12/8;
train 230, 6/3. No texture, copy, camera key, shot list, WalkSpeed or top speed
change. The only code change is the BUILD 61 stamp in MenuUI and the spec pin.

## What this round did NOT deliver

- Step 1 (phone controls overlap at 568 x 320 and 360 x 640, annotated stills):
  not started.
- Step 2 (hub and train gold next action, contrast check, timed fresh profile):
  not started.
- Step 3 (run lean with touch-stick drive): not measured. Three probe attempts
  ran 94 s to trial start each. Studio Play on the "Small phone 568x320"
  viewport preset at 568 x 378 has no touch HUD at all: a full scan of PlayerGui
  found no `MovePad` (the screen is the desktop arrival UI), so the touch-stick
  path is not active there and cannot be driven. The preset only changes the
  viewport size; it does not put the client in touch mode. A touch drive needs
  Studio's device emulation in touch mode or a real phone; neither was done
  this round. Round 60 numbers stand: camera roll 2.71 deg at walk in a circle,
  5 deg run target unmeasured.
- Step 4 (movement stills at 1280 x 901): not taken. The 568 x 411 probe stills
  from this round are idle arrival frames and were not kept.

Nothing in items 1 to 4 was changed, so there are no before/after numbers this
round. No new Pictures entries besides the BUILD 61 readback below.

## Flare hitch
Left open as agreed (no work this round).

## Publish proof
BUILD 61 published through the full route. Title "MERIDIAN - Roblox Studio",
`persistedToCloud: true`, placeId 72188282576032. Fresh live join reads
**BUILD 61** at 1280 x 901 and 1920 x 1080 (`v61_live_1280x901_build61.png`,
`v61_live_1920x1080_build61.png`, `v61_stamp_both_sizes.png`).
