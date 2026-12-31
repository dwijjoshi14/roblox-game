# Round 65 bugfix log (BUILD 65)

Reads after `docs/design/bugfix-log-round64.md`. Place file: `build/Place_r65.rbxlx`.
`bash scripts/check.sh` exit 0 (`%TEMP%\check65_1.log`). Caps unchanged: arena
167/170, 10/12 lights, 3/8 emitters; menu 406/450, 12/8; cutscene 373, 12/8;
train 230, 6/3. Only the BUILD 65 stamp changed in code; no layout change.

## Part A: annotated footer still (568 x 378) - done for one size

Save seeding: used the repo's own dev save function from a Studio command:
`MeridianDev` `grant {clearTrialOne=true, marks=120}` (in memory only). An
earlier grant with `trialOneCleared=true` had no effect because the hook reads
`clearTrialOne`; a checkpoint must exist for `Progress.isMeaningful`, which
`recordClear` sets. The save strip then showed.

Real screen, Studio Play, "Small phone 568x320" preset, menu opened with the
dev `menu` command, profile with a save (BUILD 64 in the capture; layout is
identical in BUILD 65):

- Viewport 568 x 378, touch enabled.
- Measured MenuGui rects: MenuPanel x 74 y 142 420 x 146; DEPARTURES pill
  x 185 y 142 198 x 14 (bottom 156); SaveStrip x 161 y 162 246 x 18 (bottom
  180); TargetBand x 284 y 186 1 x 0; Primary x 74 y 192 420 x 46 (bottom
  238); SecondaryRow x 74 y 244 420 x 44 (bottom 288).
- Pill bottom (156) to primary top (192) = **36 px** (need 12).
- Save strip bottom (180) to primary top (192) = **12 px** (need 12).
- Primary bottom (238) to secondary row top (244) = 6 px.
- Targets: primary 420 x 46; secondary row 420 x 44 (ENTER THE LINE 141 x 44,
  THE LEDGER 72 x 44, SETTINGS 89 x 44 by the layout formula; individual
  buttons not printed by the probe). Short sides 46 and 44.
- Edge distances: row left 74, right 74; bottom gap 90 to the viewport foot
  (378 - 288).
- Screen agrees with the Round 63 layout table (142..288, 156, 180, 192..238,
  244..288). No code change needed.
- Stills viewed: `v65_menu_568_save_raw.png` shows the MERIDIAN title, ROUTE
  BOARD and HARBOR LINE boards, the DEPARTURES pill "DEPARTURES // MARLOW
  STREET 21:07", the save strip "BEST TIME 1:30 - CLEARED 4 TIMES - MARKS
  760", the gold CONTINUE primary button and ENTER THE LINE / THE LEDGER /
  SETTINGS, with touch overlays. `v65_footer_568_annotated.png` is the same
  screen with boxes on the pill, strip, primary and secondary row and the
  measured numbers in a caption band (caption lines run past 587 px and are
  clipped at the right; all numbers are visible).

Not done: the 360 x 640 still (dropped under the half-turn cap), so no 568 x
640 comparison and no annotation for the taller size.

## Part B: hub and train gold next action - NOT DONE

No code change. No gold state (claim, board, trial, kiosk) exists yet, no
contrast ratio measured, no stills, no timed fresh-profile note. The label
pass in round 63 showed no CLAIM/BOARD/DEPART/TRIAL phone labels in code; the
hub and train actions live on the 3D station boards and signs in MenuStation,
MenuStationWing, MenuTrain and MenuHub, which were not opened this round.

## Phone p95
Not re-run (round 60: 17.87 ms).

## Publish proof
BUILD 65 published through the full route. Title "MERIDIAN - Roblox Studio",
`persistedToCloud: true`, placeId 72188282576032. Fresh live join reads
**BUILD 65** at 1280 x 901 and 1920 x 1080 (`v65_live_1280x901_build65.png`,
`v65_live_1920x1080_build65.png`, `v65_stamp_both_sizes.png`).
