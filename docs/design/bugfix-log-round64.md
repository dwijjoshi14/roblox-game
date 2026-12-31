# Round 64 bugfix log (BUILD 64)

Reads after `docs/design/bugfix-log-round63.md`. Place file: `build/Place_r64.rbxlx`.
`bash scripts/check.sh` exit 0 (`%TEMP%\check64_1.log`). Caps unchanged: arena
167/170, 10/12 lights, 3/8 emitters; menu 406/450, 12/8; cutscene 373, 12/8;
train 230, 6/3. Only the BUILD 64 stamp changed in code; no layout change.

## Step 1: annotated footer stills - NOT finished

What I got on a real screen (Studio Play, "Small phone 568x320" preset, menu
forced open with the MeridianDev `menu` command):

- The preset reports a viewport of **568 x 378**, not 568 x 320, while
  `UserInputService.TouchEnabled = true` (the touch flag is on).
- Only a no-save profile could be opened: `grant` did not make the save strip
  appear, so `SaveStrip.Visible = false` in every capture.
- MenuGui absolute rects at that preset (real screen, not the formula):
  MenuPanel x 74 y 166 420 x 122; BoardHeader pill x 185 y 166 198 x 14;
  SaveStrip hidden (x 74 y 166 8 x 18); TargetBand x 284 y 186 1 x 0;
  Primary x 74 y 192 420 x 46; SecondaryRow x 74 y 244 420 x 44;
  BuildStamp x 432 y 292 120 x 18. The 122 px panel height matches the Round
  63 formula with the strip hidden (14 + 0 + 0 + 46 + 44 + 6 x 3).
- The still (`v64_menu_568_nosave_raw.png`, viewed) shows the MERIDIAN title,
  the ROUTE BOARD and HARBOR LINE boards, the cyan
  "DEPARTURES // MARLOW STREET 21:07" pill, the gold ENTER THE LINE primary
  button and THE LEDGER and SETTINGS buttons, with no save strip.

Not done: no save-strip capture, no 360 x 640 capture (preset not switched),
no annotation overlay, no measured pill-to-primary and strip-to-primary
clearance on screen. No code fix was needed or made from the screen data; the
screen agreed with the layout table for the no-save case.

## Step 2: hub and train navigation clarity - NOT started

Per the brief, step 2 waits until step 1 is finished and pushed. It is not.

## Phone p95
Not re-run (round 60: 17.87 ms).

## Publish proof
BUILD 64 published through the full route. Title "MERIDIAN - Roblox Studio",
`persistedToCloud: true`, placeId 72188282576032. Fresh live join reads
**BUILD 64** at 1280 x 901 and 1920 x 1080 (`v64_live_1280x901_build64.png`,
`v64_live_1920x1080_build64.png`, `v64_stamp_both_sizes.png`).
