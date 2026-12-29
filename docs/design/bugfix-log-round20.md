# Bugfix log: round 20

Round 20: small screen layout audit and fix (568x320 and 360x640), clear 4 of
the reward pattern (carry or ledger), and the hub record board visual pass.

## 1. Small screen layout audit and fix

All stills are Studio device emulator captures on the round 20 build unless a
line says "published". Emulator, not a real phone run.

### 1.1 Patron Call at 568x378

The Trial Two Patron Call card is now a grid (`TrialLayout.modalRect` gives the
card size, `TrialHud` builds a grid named `Patrons`). No scroller, no scroll.

- 568 x 378 (2 x 2 grid): ACCEPT (212,102) 64x44, ACCEPT (480,102) 64x44,
  ACCEPT (212,179) 64x44, DECLINE (480,179) 64x44, RETURN (372,258) 176x44.
  Button report: no control off screen, none under 44 px. Still
  `v20_p568_t2_patron_call.png` (587 x 411 with bezel).
- 360 x 640 (one column): ACCEPT y 136, 215, 294, DECLINE y 373, all 64x44
  inside the screen. Still `v20_p360_t2_patron_call.png` (371 x 660).

Round 19 known limit is closed: DECLINE no longer sits below the fold.

### 1.2 Top bar at 360x640

`TrialLayout.topBar` narrows its cells when the bar is under 330 px wide (gap
3, timer 40, wave 58, marks 62, flares 48, health takes the rest). The FLARE
count no longer runs under the pause button. Still `v20_p360_t1_hud.png`.

### 1.3 Clear card grid

`TrialLayout.clearList(win, count)` replaces the scroller: two columns when the
card is 480 px wide or more, one column under that. `cardRows` sits on it.

- 568 x 320 win card (clear 5 on the published Studio save): STEP THROUGH
  (20,258) 88x44 and RETURN TO MARLOW STREET (388,258) 160x44, BAD []. Still
  `v20_p568_win_card.png` (587 x 411).
- 360 x 640 ledger clear 4 card and win card: all text and both buttons inside
  the screen. Stills `v20_clear4_ledger_card.png`, `v20_clear4_ledger_win_card.png`.

### 1.4 Full audit stills

360 x 640 (371 x 660 each): `v20_p360_t1_hud`, `v20_p360_t1_pack`,
`v20_p360_t1_kiosk`, `v20_p360_t1_fail`, `v20_p360_beat_notice`,
`v20_p360_t2_hud`, `v20_p360_t2_pack`, `v20_p360_t2_kiosk`,
`v20_p360_t2_patron_call`, `v20_p360_t2_declined`, `v20_p360_hub`,
`v20_board_360_after_full`, `v20_clear4_ledger_card`,
`v20_clear4_ledger_win_card`.

568 x 320 (587 x 411 each): `v20_p568_t1_hud`, `v20_p568_t1_pack`,
`v20_p568_t1_kiosk`, `v20_p568_t1_fail`, `v20_p568_beat_notice`,
`v20_p568_t2_hud`, `v20_p568_t2_pack`, `v20_p568_t2_kiosk`,
`v20_p568_t2_patron_call`, `v20_p568_t2_declined`, `v20_p568_hub`,
`v20_p568_win_card`, `v20_board_568_after`.

## 2. Clear 4: carry or ledger

`docs/design/reward-aftermath.md` is the plan; this round builds clear 4 and
writes the clear 5 plan for later.

- `Aftermath.stage(clearCount, markHeld)`: at 4 it returns `"carry"` when the
  Patron mark is held and `"ledger"` otherwise; at 5 and later nil.
  `FourthClear = 4`, `CarryMarks = 20`, `LedgerMarks = 5`,
  `gainFor("carry") = 20`, `gainFor("ledger") = 5`.
- Carry: card THE LAMPLIGHTER ANSWERS, THE LAMPLIGHTER OF THE NINTH PIER, line
  "PATRON: The Tallyman counted. I carry your next fall myself.", note "NO
  CHOICE. ONE TRIAL TWO FALL CARRIED AT NO COST." Paid at clear by
  `Progress.applyCarry(save, marks, now)` (+20 Marks, `freeCarry = true`).
  `Progress.recordFail(save, now, fromTrialTwo)` consumes `freeCarry` on the
  next Trial Two fall and adds one to `patronCarried`; the mark stays.
- Ledger: card THE LEDGER CLOSES, THE TALLYMAN OF THE LOWER LEDGER, line
  "PATRON: No mark on your seat. I close the count with 5 Marks.", note "NO
  CHOICE. THE LEDGER CLOSES WITH 5 MARKS." Paid +5 Marks at clear.
- One card each way, same beat card as the earlier stages, no choice, Marks
  only. `freeCarry` is saved with the profile (`SaveData.freeCarry`).

Proof of carry, on the published place's Studio save (marks 505, clears 3,
patron lamplighter, held true loaded from the store):

- BEFORE: marks 505, clears 3, patron lamplighter, held true.
- ENTER THE LINE, Trial One, clear: beat card "THE LAMPLIGHTER ANSWERS" at
  +0.1 s with the lines above. Still `v20_clear4_carry_card.png` (1911 x 942).
- AFTER: marks 670, clears 4, patron lamplighter, held true. Delta +165 = 145
  clear (120 purse + 25 team bonus) + 20 carry. Hub stills
  `v20_carry_pub_hub_before.png`, `v20_carry_pub_hub_after.png`.

Proof of ledger, local Play on the round 20 build, 360 x 640 touch, grants
`{ hub = true, marks = 100 }` then three `{ clearTrialOne = true }`:

- BEFORE: marks 100, clears 3, patron none, held false.
- Clear 4 card: "THE LEDGER CLOSES", text above. Still
  `v20_clear4_ledger_card.png`.
- AFTER: marks 250, clears 4. Delta +150 = 145 clear + 5 ledger.

A third run (local Play, no grants, desktop) walked clear 1 to clear 4 through
the real path: Trial One clear 1 (+145, decline +30), Trial Two clear (+240)
and ACCEPT (+50, held true), replays clear 2 (+150), clear 3 (+155), clear 4
cleared the uncapped value 870 + 165 and stopped at the cap `Progress.MaxMarks
= 999` (seen +129). So clear 4 paid 145 + 20 there too.

Found, not fixed (round 20): in that same desktop session, after a Trial Two
Patron ACCEPT, later Trial One replays keep showing the Trial Two accepted win
card and their beat cards do not appear (the Marks are still paid and the
clear count moves). The stills `v20_carry_c2_patron_win.png`,
`v20_carry_c3_favor_win.png`, `v20_carry_c4_card_win.png` show it. A fresh
session or a rejoin clears it. The carry proof above used the published place's
Studio save, where clear 4 is the first clear of the session.

## 3. Hub board visual pass

Same parts, same SurfaceGui: `PixelsPerStud 100`, canvas 250 x 200. The GUI on
it is redrawn (`MenuHub.luau`):

- a gold pinstripe frame (UIStroke),
- a dark header band (10,8,230,22) with gold "THE RECORD" (Holo 11) and gold
  diamond pips,
- two trial blocks: small dim label left, best time mono 9 right, count Holo
  10 / 12, ink rule under each,
- a Marks block: "MARKS  n" (Holo 14, ink) at y 108, carry line (mono 8, dim)
  at y 126, ink rule at y 144,
- a patron band (12,151,226,34) with gold stroke, pips, and the existing
  `Record_patronMark` text in gold Holo 10, centred.

`HubLogic.boardRows` adds one `{ key = "marks", text = "MARKS  {marks}" }` row
before the patron row, so the board now has 10 text rows. The patron row text
is unchanged: `PATRON MARK  //  LAMPLIGHTER` / `PATRON MARK  //  NONE`.

No new parts and no light, beacon or lighting grade change.

Before and after, same grant state (marks 780, Trial One cleared 2, Trial Two
cleared 1, no mark), same camera (pane, desktop input), Studio Play:

- BEFORE, round 19 build `build/Place_r19.rbxlx`: plain row list, 9 rows
  (`Record_title`, `Record_trialOne`, `Record_trialOneBest`,
  `Record_trialOneCleared`, `Record_trialTwo`, `Record_trialTwoBest`,
  `Record_trialTwoCleared`, `Record_patron`, `Record_patronMark`). Stills
  `v20_board_before_desk_full.png`, `v20_board_before_desk_close.png` (both
  1271 x 860).
- AFTER, round 20 build: the designed board with the new 10th row
  `Record_marks = MARKS  780`. Stills `v20_board_after_1280_full.png`,
  `v20_board_after_1280_close.png` (both 1271 x 860).

Size note: this PC runs Windows display scale 150 %, and Studio's "Current
device" pane renders the client at 150 % (pane capture 1271 x 860, engine
viewport 847 x 573 logical). An exact 1280 x 901 Studio pane is not possible on
this screen; the 1280 x 901 stills are the live joins below, where the hub menu
covers the board.

Board at 568 x 320: `v20_board_568_after.png` (587 x 411, landscape). Board at
360 x 640: `v20_board_360_after_full.png` (371 x 660), state marks 250, clears 4;
before state in the same session `v20_board_360_before_full.png` (marks 100,
clears 3).

## 4. Final build

BUILD 20 (stamp in the menu bottom right corner, `MenuUI.luau`).

- stylua: clean.
- `scripts/check.sh`: ALL CHECKS PASSED, 0 errors, 0 warnings, 0 parse errors
  (`tests/aftermath.spec.luau` covers stage 4 carry and ledger, `applyCarry`,
  `recordFail` carry, the new copy lines, the 10 row board and the marks row;
  `tests/trial/one_core.luau` covers the clear card grid, `cardRows` and the
  narrow top bar fit).
- `rojo build -o build/Place_r20.rbxlx` built from the final source.
- Two full Studio Play loops on `build/Place_r20.rbxlx` (desktop "Current
  device", touch off, keyboard on, viewport 970 x 448 logical / 1455 x 672
  pane), both identical and green with no console errors: cutscene 104 s, fail
  card 128 s, RETRY, win card 139.8 s, marks 40 -> 185 (+145), clears 1, hub,
  THE LEDGER, CONTINUE, Trial Two, clear (+240) 245 -> 485, DECLINE (-20) ->
  465, hub. Console errors: [] in both. Stills `v20_loopa_*`, `v20_loopb_*`.
- Published to place 72188282576032 as "Update existing experience" with
  MERIDIAN picked in the list (existing place row, Overwrite, "Grant
  Permissions and Publish", then "MERIDIAN is ready to test!"). No new place
  was created.
- Live join from the desktop Player, at 1280 x 901 and 1920 x 1080: the bottom
  right corner reads BUILD 20 in `v20_live_after_1280x901.png` (1280 x 901) and
  `v20_live_after_1920x1080.png` (1920 x 1080). The hub strip on that join read
  "NO BEST TIME, CLEARED 1 TIMES, MARKS 275" for this account's real save. The
  build 19 live still before publish is `v20_live_before_1280x901.png`
  (1280 x 901, BUILD 19).
- The clear 4 carry proof used the Studio only store `PlayerProfile_studio` on
  the published place; the live player store `PlayerProfile` was not touched.
- Budget: see `performance-budget.md`, Round 20. No count change.

## Weakest thing left

The 1280 x 901 board before and after stills are Studio pane captures at
1271 x 860, not 1280 x 901, because of the 150 % display scale; the live
1280 x 901 joins have the board behind the hub menu. Also open: the stale win
card after a Trial Two Patron ACCEPT on a Trial One replay (section 2).
