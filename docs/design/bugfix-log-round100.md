# Round 100 bugfix log (BUILD 100): clear card countdown, quiet save readout

After round 99. Place `build/Place_r100.rbxlx`. check.sh exit 0 (ALL CHECKS PASSED). No new parts, textures, camera key or shot list change. Trial Two timer stays 4:30 (270 s), payout stays 240, wave times unchanged. Copy added only for the countdown, the tap toast and the save line. BUILD stamp = 100, pinned in `tests/trial.spec.luau`.

## 1. Clear card hold: dim countdown row, then buttons light up

Code (`src/client/Trial/TrialHud.luau` clearView):
- During the 6 s hold, the clear card buttons (`ReturnToPlatform`, and `StepThrough` when the trial has a next one) stay hidden, and one dim gold full-width row takes their place. It reads `READING THE LINE  N`, counting 6, 5, 4, 3, 2, 1, one step per second.
- At 0 s the countdown row is removed and the real buttons light up; they then work as before.
- A tap on the countdown row gives one short toast, `The line is still reading. N.`, with the seconds left, plus the toast sound. The server guard from round 99 (refuses `ReturnToPlatform` / `StepThrough` while `clearAt < 6 s`) stays in place.

Button state table, from a live BUILD 100 run (Studio play, Small phone 568x320, Trial Two cleared at T+299, marks 540 throughout; Trial Two has only the Return button, Trial One adds Step Through):

| Time after card opens | Card row shown | Tap result |
|---|---|---|
| ~+0.2 s | dim `READING THE LINE  6` | toast `The line is still reading. 6.` |
| ~+0.9 s to +1.5 s | dim `READING THE LINE  5` | toast `... 5.` |
| ~+2.1 s to +2.8 s | dim `READING THE LINE  4` | toast `The line is still reading. 3.` (seen at +2.8 s) |
| ~+3.5 s | dim `READING THE LINE  3` | toast `... 3.` |
| ~+4.7 s | dim `READING THE LINE  2` | toast `... 2.` |
| ~+5.3 s | dim `READING THE LINE  1` | toast `... 1.` |
| ~+5.9 s onward | countdown gone; `RETURN TO THE PLATFORM` lit and active | opens the menu |

Run proof: at +2.8 s countdown read `READING THE LINE  4`; tap gave toast `The line is still reading. 3.`; countdown carried on at +4.7 s (`2`) and +5.3 s (`1`); at +5.9 s the countdown was gone and the Return button was present. Clicking Return then opened the menu: `CLEARED 1 TIME`, `MARKS  540`, `dev progress` `marks=540 clears=1 trialOne=true t2clears=1 t2best=270.0 last=clear`. Card text unchanged from round 99: `TRIAL CLEARED`, `The Long Platform holds. The count is read.`, `+240 MARKS  (200 purse + 40 team bonus)`, toast `Trial cleared. +240 Marks.`

## 2. Save readout on the menu and one load log line

Server (`src/server/Services/DataService.luau`):
- `getStore` now returns the error text; the load captures the exact reason for a fallback (store error, session lock busy, or load failure).
- One line prints at load: `[Save] source=<DataStore|memory fallback> marks=… cleared=… trialTwoCleared=… trialTwoBest=… error=<exact error or none>`.

Client (`src/client/Menu/MenuUI.luau`, `MenuController.luau`):
- A small quiet mono line (`SaveNote`, 10 px on phone, 11 px on desktop, 0.35 text transparency) sits under the save strip on every menu:
  - with a save: `SAVE: 540 marks, cleared 1  //  DataStore` (cleared = Trial Two clears; source reads `DataStore` or `memory fallback`)
  - with no save yet: `SAVE: none yet  //  DataStore`
- It uses the menu snapshot's `fallback` flag and progress values; it is always shown (not only behind the dev flag), in the game's own mono caps style, not a debug dump.

Seen in Studio play (BUILD 100, fresh profile, menu): label read `SAVE: 40 marks, cleared 0  //  memory fallback` (visible, 232x14 px) and the console printed:
`[Save] source=memory fallback marks=0 cleared=0 trialTwoCleared=0 trialTwoBest=0 error=You must publish this place to the web to access DataStore.`
On the published place with DataStore working, the same line should read `[Save] source=DataStore marks=… cleared=… error=none` and the menu should show `SAVE: 540 marks, cleared 1  //  DataStore` after a Trial Two clear. That live-client reading still needs Dwij's real rejoin; the Studio play label and console line prove the format and the fallback path.

## 3. Check and build

- `scripts/check.sh`: ALL CHECKS PASSED, exit 0 (`%TEMP%\check100_2.log`): trial arena full wave parts=170 lights=12 emitters=3; trial two full wave parts=194 lights=12 emitters=3; trial train static parts=102 lights=8 emitters=3 textures=15.
- Place `build/Place_r100.rbxlx` published as BUILD 100; persistedToCloud true; placeId 72188282576032. Stamp read at 1280x901 and 1920x1080 in the live client (`v100_stamp_both_sizes.png`).
- Test note: a Python patch briefly wrote CRLF into source files and broke the HUD source-pattern check; files were restored to LF and the full check then passed.

## Weakest thing a player would notice
The save line sits in small, quiet mono text among the menu footer details, so a player who is not looking for it will miss it; it is readable but easy to skip.
