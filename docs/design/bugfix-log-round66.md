# Round 66 bugfix log (BUILD 66)

Reads after `docs/design/bugfix-log-round65.md`. Place file: `build/Place_r66.rbxlx`.
`bash scripts/check.sh` exit 0 (`%TEMP%\check66_1.log`). Caps unchanged: arena
167/170, 10/12 lights, 3/8 emitters; menu 406/450, 12/8; cutscene 373, 12/8;
train 230, 6/3. Only the BUILD 66 stamp changed in code; no layout change, no
new part, light or emitter.

## Part B: the gold next action - NOT DONE

No gold state code landed. The four gold states (claim, board, trial, kiosk) on
the 3D station boards and signs in MenuStation, MenuStationWing, MenuTrain and
MenuHub were not added. No contrast ratio measured (gold or normal), no stills
of the four states, no timed fresh-profile note, no part count delta beyond 0.

What was confirmed by reading only:
- The gold of the ENTER THE LINE primary button is `Palette.StarGold`
  (`#FFC857`), used in `MenuButtons.luau`.
- The train scene sits at its cap (230/230 parts), so any gold on the train
  has to recolour or brighten an existing trim part, not add a part.
- `HubLogic` exposes `boardRows`, `keeperLine`, `returnBeat`, `trialUnlocked`
  and `continueTarget`; it has no claim/board/trial/kiosk next-action resolver
  yet, and `MenuController` passes a plain options table to `MenuScene.new`.
- The sign construction points read: `MenuStationWing` line ~467 to 505 builds
  the TICKETS sign with a warm gold strip and one gold light; `MenuStation` has
  the TRIALS and destination boards; `MenuHub` has the record board; `MenuTrain`
  holds the train car signage. None of their trim parts was opened or changed.

## Phone p95
Not re-run (round 60: 17.87 ms).

## Publish proof
BUILD 66 published through the full route. Title "MERIDIAN - Roblox Studio",
`persistedToCloud: true`, placeId 72188282576032. Fresh live join reads
**BUILD 66** at 1280 x 901 and 1920 x 1080 (`v66_live_1280x901_build66.png`,
`v66_live_1920x1080_build66.png`, `v66_stamp_both_sizes.png`).
