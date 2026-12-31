# Round 99 bugfix log (BUILD 99): clear card held 6 s, payout read on the card, save proof status

After round 98. Place `build/Place_r99.rbxlx`. check.sh exit 0 (ALL CHECKS PASSED). No new parts, textures, copy, camera key or shot list change. Trial Two timer stays 4:30 (270 s).

## 1. Clear card hold and payout reading (BUILD 99, Studio play, Small phone 568x320)

Code changed:
- `src/client/Trial/TrialHud.luau` clearView: both clear-card buttons (`ReturnToPlatform`, `StepThrough`) ignore taps for the first 6 s after the card is shown (`clearShownAt = os.clock()`).
- `src/server/Services/TrialService.luau`: `clearAt = os.clock()` is stamped when `trial.phase = "Clear"`; the `ReturnToPlatform` and `StepThrough` actions are refused (the clear snapshot is re-sent) while `os.clock() - clearAt < 6`. So a player cannot skip the payout card by tap, and the hold is enforced on the server too.
- Stamp `src/shared/BuildInfo.luau` = 99, pinned in `tests/trial.spec.luau`.

Card reading (from `TextData.luau` Hud strings and `TrialHud.clearView`):
- Title: `TRIAL CLEARED`
- Line: `The Long Platform holds. The count is read.`
- Gain line: `+240 MARKS  (200 purse + 40 team bonus)` (fill of `Hud.ClearGain` with `snapshot.reward` = 240 after the team bonus)
- Toast: `Trial cleared. +240 Marks.`
- Best time label: `270.0 s` (new best)

Live run (BUILD 99, fresh profile, kiosk 460 -> 300 Marks: 4x BUY 20, BUY 60, BUY 80):
- T+299 (timer 0:00): clear fires; `marks: 540` immediately in the snapshot. Card text at +1.5 s: `TRIAL TWO: THE LONG PLATFORM`, `WAVE 4/4`, `MARKS 540`, `FLARE 4`, toast `Trial cleared. +240 Marks.`
- Card still up and unchanged at ~+3.0 s, ~+4.5 s, ~+6.0 s, ~+7.5 s.
- Early click on the RETURN button at ~+3 s: ignored, `flow=Playing`, `marks=540`, toast unchanged; server re-sent the clear snapshot.
- Click on RETURN at ~+8 s: `flow=Menu`; menu reads `CLEARED 1 TIME`, `MARKS  540`.
- `dev progress`: `marks=540 clears=1 trialOne=true t2clears=1 t2best=270.0 last=clear`.
- Run log: 7 hits total (T+25, T+27 in wave 1; T+169, T+172, T+175 in wave 3; T+241, T+242 in wave 4), 0 hits in wave 2, 0 dev health top-ups. First run of the round stopped 5 s before the clear (script timeout at T+292); the second run above is the full clear.

So: the card stays until dismissed, and never less than 6 s; the Marks it shows are the post-payout 540 (gain line +240 = 200 purse + 40 team), not the old 300.

## 2. Save proof on the published place (real rejoin)

NOT PROVEN in a real rejoin. The round could not drive gameplay or the dev bridge inside the published live client: Studio MCP tools only attach to Studio play, and the live-client join script captures the BUILD stamp only. The save was verified in Studio local play only (`dev progress` above, marks 540, t2clears=1, t2best=270.0), and Studio local play does not write to DataStore:
`[DataService] DataStore unavailable, using memory fallback: You must publish this place to the web to access DataStore.`
What Dwij must switch on to test in Studio play: Studio -> Game Settings -> Security -> turn on "Enable Studio Access to API Services" (and be signed in with an account that has edit access to the published place). On the published place itself DataStore needs nothing extra from the game code. To prove the real rejoin: join the live place, enter Trial Two (grant or normal), clear it or write marks, leave the game completely, join again; menu should read marks 540 and CLEARED 1 TIME.

## 3. Check and build

- `scripts/check.sh`: ALL CHECKS PASSED, exit 0 (`%TEMP%\check99_2.log`): trial arena full wave parts=170 lights=12 emitters=3; trial two full wave parts=194 lights=12 emitters=3; trial train static parts=102 lights=8 emitters=3 textures=15.
- Place `build/Place_r99.rbxlx` published as BUILD 99; persistedToCloud true; placeId 72188282576032. Stamp read at 1280x901 and 1920x1080 (`v99_stamp_both_sizes.png`).

## Weakest thing a player would notice
A player still has to wait 6 s on the clear card before the buttons respond, with no countdown or dimmed state on them, so an early tap looks like a dead button.
