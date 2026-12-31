# Round 63 bugfix log (BUILD 63)

Reads after `docs/design/bugfix-log-round62.md`. Place file: `build/Place_r63.rbxlx`.
`bash scripts/check.sh` exit 0 (`%TEMP%\check63_1.log`). Caps unchanged: arena
167/170, 10/12 lights, 3/8 emitters; menu 406/450, 12/8; cutscene 373, 12/8;
train 230, 6/3. No texture, copy, camera key, shot list, WalkSpeed or top speed
change. Step 1 only; gold states, lean, stills at other sizes and the flare
hitch were not touched.

## Label search (one pass, as asked)

CLAIM, BOARD, DEPART, TRIAL, KIOSK, LEDGER, SAVE, PILL across `src/client` and
`src/shared`. CLAIM, BOARD, DEPART and TRIAL do not exist as phone button
labels. BOARD only names boards (`BoardHeader`, `RouteBoard`, `BOARD_SCALE`,
`BOARD_PPS`); DEPART only in `BoardHeader = "DEPARTURES  //  {station}  {time}"`;
TRIAL only in titles and route lines; KIOSK is a trial HUD touch target;
LEDGER is the menu secondary button THE LEDGER; SAVE names `SaveStrip`; PILL
names `boardPill` / `savePill`. No hub or train touch-button file exists. The
phone action targets that exist are the `MenuUI` footer buttons built by
`MenuButtons.add` (primary CONTINUE or ENTER THE LINE; secondary ENTER THE
LINE, THE LEDGER, SETTINGS), and they sit beside the DEPARTURES pill and the
save strip. Fixed only those.

## The fix (cause, in the layout)

`MenuUI.applyLayout` stacked the DEPARTURES pill (14 px), `SaveStrip` (18 px)
and the action targets in one list with a single gap (6 px compact, 10 px
otherwise). That left 6 px between the save strip and the primary target at
568 x 320 and 10 px at 360 x 640, under the 12 px rule.

Round 63 adds an invisible `TargetBand` frame (LayoutOrder 3) between the save
strip and the primary target that carries only the missing pixels:
`BAND_GAP = 12`, `bandHeight = max(0, BAND_GAP - gap * 2)`. The list gap on
both sides of the band counts. Footer height now includes it. No number is
hardcoded to one size; the band falls out of the gap at any width. The primary
button moved from LayoutOrder 3 to 4 and the secondary row from 4 to 5.

## Before and after, full target list (computed from the layout code)

568 x 320 (compact, gap 6, bottom pad 32, column 420 wide at x 74..494)

| Item | Before | After |
| --- | --- | --- |
| Panel (top..bottom) | 148..288 (h 140) | 142..288 (h 146) |
| DEPARTURES pill | 148..162 | 142..156 |
| Save strip | 168..186 | 162..180 |
| Band | none | y 186, h 0 |
| Primary CONTINUE / ENTER THE LINE 420 x 46 | 192..238 | 192..238 (moved 0) |
| Secondary row h 44 | 244..288 | 244..288 (moved 0) |
| ENTER THE LINE 141 x 44, THE LEDGER 72 x 44, SETTINGS 89 x 44 | row 314 wide, x 127..441 | same (moved 0) |
| Strip to primary clearance | 6 px | 12 px |
| Pill to primary clearance | 30 px | 36 px |
| Primary centre y against lower third (213.3) | 215 | 215 |

360 x 640 (gap 10, bottom pad 51, column 320 wide at x 20..340)

| Item | Before | After |
| --- | --- | --- |
| Panel (top..bottom) | 429..589 (h 160) | 419..589 (h 170) |
| DEPARTURES pill | 429..443 | 419..433 |
| Save strip | 453..471 | 443..461 |
| Band | none | y 471, h 0 |
| Primary 320 x 54 | 481..535 | 481..535 (moved 0) |
| Secondary row h 44 | 545..589 | 545..589 (moved 0) |
| ENTER THE LINE 141 x 44, THE LEDGER 72 x 44, SETTINGS 89 x 44 | row 322 wide, x 19..341 | same (moved 0) |
| Strip to primary clearance | 10 px | 20 px |
| Pill to primary clearance | 38 px | 48 px |
| Primary centre y against lower third (426.7) | 508 | 508 |

## What moved and by how many pixels

- No action target moved at either size (0 px).
- Panel top moved up 6 px at 568 x 320 and 10 px at 360 x 640; the pill and
  save strip moved up 6 px and 10 px with it.
- Strip to primary clearance grew 6 to 12 px (568 x 320) and 10 to 20 px
  (360 x 640).
- Short sides: all targets 44 px or more, unchanged. Edge distance: secondary
  bottom 32 px (568 x 320) and 51 px (360 x 640) off the bottom edge, un-
  changed; secondary row 19 px off each side at 360 x 640, unchanged.

## Not done

- Annotated stills at 568 x 320 and 360 x 640 with sizes and edge distances
  written on them were NOT taken. The before and after tables above come from
  the layout code, not from a screen. `v63_live_*` and `v63_stamp_both_sizes`
  are the only v63 files in Pictures.
- Phone p95 not re-run (round 60: 17.87 ms).

## Publish proof
BUILD 63 published through the full route. Title "MERIDIAN - Roblox Studio",
`persistedToCloud: true`, placeId 72188282576032. Fresh live join reads
**BUILD 63** at 1280 x 901 and 1920 x 1080 (`v63_live_1280x901_build63.png`,
`v63_live_1920x1080_build63.png`, `v63_stamp_both_sizes.png`).
