# Bugfix log: round 19

Round 19: the third clear and a Patron mark that survives a rejoin, Trial Two
depth (wave rhythm, kiosk Brass Flare, Patron accept and decline beats), and
a phone profile pass with numbers.

## 1. Third clear and the Patron mark across a rejoin

### 1.1 Third clear: a second Patron counts

`docs/design/reward-aftermath.md` is the plan; this round builds it.

- `Aftermath.stage(3) = "favor"`, `ThirdClear = 3`, `ThirdPatronId =
  "tallyman"`, `ThirdMarks = 10`, `gainFor("favor") = 10`.
- The card is one card, no choice: title A SECOND PATRON COUNTS, name THE
  TALLYMAN OF THE LOWER LEDGER, line "PATRON: Three clean clears. I add 10
  Marks to your seat.", note "NO CHOICE. THE TALLYMAN ADDS {gain} MARKS."
- Paid at clear by `Progress.applyFavor(save, marks, now)`. No choice is
  stored, so the Patron mark and the Patron id stay as they were. A seat that
  declined on clear 2 keeps no mark after clear 3.
- Clear 4 and later: no stage yet (`Aftermath.stage` returns nil). The plan
  for a fourth clear is written in `reward-aftermath.md`.
- Trial One clock and balance are unchanged: 1:30, purse 120, time bonus 25.

### 1.2 Replay entry so a third clear is reachable

Until now a save with Trial One cleared could not reach a third clear.
`HubLogic.continueTarget` keeps CONTINUE on Trial Two. ENTER THE LINE on the
hub now sends the player to Trial One for a replay: `FlowService` fires
`TrialRequested` with the trial id, `TrialService` accepts the requested
trial in the handler, and the cutscene-completed path sends `trial-one` as
before. Trial Two is untouched.

After a clear, the win card's RETURN TO MARLOW returns to the hub, and ENTER
THE LINE starts Trial One again.

### 1.3 Patron mark saved and read after a rejoin

Persistence path, unchanged from round 18: `Progress.SaveData.patronMark`
and `patronHeld` are written by `Progress.applyAftermath` on ACCEPT, saved by
`DataService` (`UpdateAsync` on PlayerRemoving and autosave), and read at
load. `HubLogic` sets the board row from the loaded save, so the board reads
"PATRON MARK  //  LAMPLIGHTER" on any later join.

Three separate Studio Play sessions on the published place 72188282576032
opened in Studio, with "Enable Studio Access to API Services" turned on for
the place. That setting only lets Studio reach the DataStores; it does not
change the live game or live player data. The server then uses the Studio
profile store (`PlayerProfile_studio`), not the memory fallback. The Studio
profile was wiped before the run. Values were read from the dev hook
(`dev("progress")`) and from the hub board and the hub strip.

- Session A, fresh profile: clear 1, THE WATCHERS NOTICE, "Marks +145. Gift:
  Lamp.". Saved: marks 185, clears 1, patron none, held false. Hub board:
  CLEARED 1 TIMES, PATRON MARK  //  NONE. Stills `v19_rejoin_a_notice.png`,
  `v19_rejoin_a_hub.png`.
- Session B, new Play (rejoin): loaded save marks 185, clears 1, held false;
  hub board CLEARED 1 TIMES, PATRON MARK  //  NONE. Replay via ENTER THE
  LINE, clear 2, A PATRON NOTICES, ACCEPT: "ACCEPTED. The Lamplighter signs
  your seat. +20 Marks. Mark set." Saved: marks 350, clears 2, patron
  lamplighter, held true. Hub board then read CLEARED 2 TIMES, PATRON MARK
  //  LAMPLIGHTER; strip MARKS 350. The session stayed in the hub past the
  120 s autosave so the write finished before Play stopped.
- Session C, new Play (rejoin after leaving): loaded save marks 350, clears
  2, patron lamplighter, held true. Hub board CLEARED 2 TIMES, PATRON MARK
  //  LAMPLIGHTER; strip MARKS 350. ENTER THE LINE replay, clear 3, A SECOND
  PATRON COUNTS, THE TALLYMAN OF THE LOWER LEDGER, note NO CHOICE. THE
  TALLYMAN ADDS 10 MARKS. Saved: marks 505 (350 + 120 purse + 25 time bonus
  + 10 favor), clears 3, patron lamplighter (unchanged), held true. Hub board
  CLEARED 3 TIMES, PATRON MARK  //  LAMPLIGHTER. The next Play loaded 505 /
  3 / lamplighter from the store, and the board close-up still shows it.

Stills:
- Before rejoin (end of session B): `v19_hub_mark_before_rejoin.png` (hub,
  strip CLEARED 2 TIMES, MARKS 350), `v19_rejoin_b_hub_after.png`,
  `v19_t1_clear2_offer.png`, `v19_t1_clear2_accepted.png`.
- After rejoin (start of session C): `v19_rejoin_c_hub.png`,
  `v19_hub_mark_after_rejoin.png` (hub, strip CLEARED 2 TIMES, MARKS 350).
- Board close-up on the saved profile (camera moved to the board, menu
  hidden): `v19_board_after_rejoin_board.png` and
  `v19_board_after_rejoin_board_close.png` read CLEARED 3 TIMES and PATRON
  MARK  //  LAMPLIGHTER.
- Clear 3 card: `v19_t1_clear3_favor.png`. Hub after it:
  `v19_hub_after_clear3.png` (strip CLEARED 3 TIMES, MARKS 505).

Studio session lock note: when Studio Play stops, the profile lock (180 s,
refreshed by the autosave loop) is not always released in time. A session
that starts while the lock is still held gets a memory only profile for that
session and writes nothing. The proof above waited for the lock to expire
between sessions. A live server releases the lock on PlayerRemoving as
designed; no game code changed for this.

## 2. Trial Two depth

Trial Two keeps the 270 s timer and every clear number exactly as they were.
What changed is that each moment now has a visible beat, a sound from an
existing cue, and a state that reads on a phone.

### 2.1 Wave rhythm

Waves start at 20, 85, 150 and 215 s (`TrialData`, unchanged). Each wave
start raises the existing wave banner, `WAVE {wave}/{total}`, and plays the
existing wave cue. Wave 4 carries `closeCall = true`, so its banner reads
CLOSE CALL in place of the wave number. Stills at the four wave times in
Studio Play, full client window on the final build:

- `v19_t2_wave1.png`: WAVE 1/4, clock 4:10.
- `v19_t2_wave2.png`: WAVE 2/4, clock 3:05.
- `v19_t2_wave3.png`: WAVE 3/4, clock 2:00.
- `v19_t2_wave4.png`: CLOSE CALL, clock 0:55.

### 2.2 Kiosk Brass Flare

The kiosk Brass Flare row was already there; buying it now raises a short beat
card (kind `kiosk`, skippable): title BRASS FLARE, line "One extra flare waits
for you each trial.", the existing purchase cue, and the kiosk flares count
and Marks update behind it. `TrialData.TrialTwo.KioskMoment` holds the lines.
Still: `v19_phone_brass_flare_card.png` and `v19_phone_kiosk_after_buy.png`
(phone emulator), `v19_trial_two_kiosk.png` (desktop Studio Play).

### 2.3 Patron accept and decline

The Trial Two Patron Call now answers with a beat card when the choice lands
(`snapshot.patronDone` on the Trial Two Clear, and the Buy event for a flare):

- Accept: title PATRON ACCEPTED, line "50 Marks are yours. One flare waits for
  the next run.", note "Marked. {name} watches." Still:
  `v19_phone_t2_patron_accepted.png`, fold state
  `v19_phone_t2_accepted_card.png`.
- Decline: title PATRON DECLINED, line "20 Marks stay in the ledger. No Mark.
  Your flares stay full.", note "The window folds. Your seat stays yours."
  Still: `v19_phone_t2_patron_declined.png`, fold state
  `v19_phone_t2_declined_card.png`.
- Patron Call list on the phone: `v19_phone_t2_patron_call.png` and
  `v19_phone_t2_patron_call_scrolled.png`.

Measured on the phone emulator, Studio Play, the Marks readout before and
after the choice: decline went from 420 to 400 (the 20 Mark cost of the empty
seat), accept from 640 to 690 (+50). The trial balance is unchanged from
round 18; these are the same numbers.

The Trial Two Patron Call beat lines live in `TrialData`'s own
`TrialTwoPatronCall` literal (the Trello copy `T2.PatronCall` is not what
`TrialData` serves). Console errors on every still run: none.

## 3. Phone profile pass

Device emulator in Studio, "Small phone 568x320" (569 x 399 display, GUI
viewport 568 x 378, `GetGuiInset()` 0,58, touch on). **These are emulator
numbers, not a real phone run.** Frame samples over 5 s each (287 frames after
15 warm up); memory is the whole Studio client, not a phone footprint.

| Screen | Avg frame | p95 | Worst | FPS | Memory | Lua heap |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Hub menu | 16.7 ms | 17.6 ms | 18.7 ms | 60 | 2197 MB | 0.2 MB |
| Trial Two HUD | 16.7 ms | 17.6 ms | 20.1 ms | 60 | 2151 MB | 0.2 MB |
| Pack open | 16.7 ms | 17.5 ms | 18.8 ms | 60 | 2151 MB | 0.2 MB |
| Kiosk open | 16.7 ms | 17.5 ms | 18.5 ms | 60 | 2134 MB | 0.2 MB |

16.7 ms is the 60 Hz cap. No screen was over the frame budget, so nothing was
cut. The scene part and light ceilings and the lighting grade values are
untouched: menu scene 375 parts, 12 lights, 8 emitters, 10 beams; trial train
230; trial arena 163; cutscene set 376 (ceilings 450 / 12 / 8 / 14 / 32 MiB).
The full table and per-target sizes are in `performance-budget.md`, Round 19.

Touch targets measured at that size (client px):

| Surface | Target | Size | Result |
| --- | --- | ---: | --- |
| Menu | CONTINUE | 420 x 46 | pass |
| Menu | ENTER THE LINE | 122 x 44 | pass |
| Menu | THE LEDGER | 93 x 44 | pass |
| Menu | SETTINGS | 79 x 44 | pass |
| Trial HUD | PACK | 92 x 48 | pass |
| Trial HUD | KIOSK | 88 x 48 | pass |
| Trial HUD | READ WINDOW | 106 x 48 | pass |
| Trial HUD | BATON | 92 x 92 | pass |
| Trial HUD | FLARE | 60 x 60 | pass |
| Trial HUD | BANDAGE | 92 x 52 | pass |
| Trial HUD | JUMP | 70 x 70 | pass |
| Trial HUD | Pause | 54 x 54 | pass |
| Kiosk | BUY (3 rows) | 58 x 44 | pass |
| Kiosk | BACK | 84 x 44 | pass |
| Patron Call | ACCEPT (3 rows) | 64 x 44 | pass |
| Patron Call | DECLINE | 64 x 44 | pass |
| Clear card | RETURN TO THE PLATFORM | 176 x 44 | pass |
| Pack | USE FLARE | 76 x 22 | fail, fixed to 96 x 44 |
| Pack | CLOSE | 72 x 22 | fail, fixed to 88 x 44 |

Fix: the two pack buttons were 22 px high on touch. They are now 44 px high
and the row list starts at `1, -82` so the rows clear them (`TrialHud.luau`,
touch branch of the pack layout). Re-measured after the fix: USE FLARE 96 x
44, CLOSE 88 x 44; no target under 44 px on any measured surface.

Phone stills: `v19_phone_menu.png`, `v19_phone_hub.png`,
`v19_phone_trial_two_hud.png`, `v19_phone_pack.png`, `v19_phone_kiosk.png`,
`v19_phone_kiosk_after_buy.png`, `v19_phone_brass_flare_card.png`,
`v19_phone_t2_patron_call.png`, `v19_phone_t2_patron_call_scrolled.png`,
`v19_phone_t2_patron_accepted.png`, `v19_phone_t2_patron_declined.png`,
`v19_phone_t2_accepted_card.png`, `v19_phone_t2_declined_card.png`.

Known layout limit, not changed: on a 568 x 378 landscape viewport the Trial
Two Patron Call list shows its first rows and the DECLINE row sits below the
fold inside its scrolling frame; it takes a scroll to reach. The outcome card
after either choice is full screen and reads at a glance.

## 4. Final build

BUILD 19 (stamp in the menu bottom right corner, `MenuUI.luau`).

- stylua: clean.
- `scripts/check.sh`: ALL CHECKS PASSED, 0 errors, 0 warnings, 0 parse errors
  (`tests/aftermath.spec.luau` covers the favor stage, `applyFavor`, the
  replay wiring, the Trial Two beat lines, the wave 4 close call and the 44 px
  pack rects).
- `rojo build -o build/Place_r19.rbxlx` built from the final source.
- Studio Play loops on `build/Place_r19.rbxlx`, on the final build, both
  green with no console errors: run 1 cutscene 104.8 s, fail card 138.2 s,
  retry, win card 148.5 s, hub, Trial Two, hub (`loop19_1.log`); run 2
  cutscene 104.5 s, fail 138.1 s, retry, win 148.3 s, hub, Trial Two, hub
  (`loop19_2.log`).
- Published to place 72188282576032 as "Update existing experience" with
  MERIDIAN picked in the list: `publishAs: currentUniverse=0 currentPlace=0
  -> targetUniverse=10795591317 targetPlace=72188282576032`,
  `PublishToDifferentGame dstPlaceId=72188282576032`, `Published "MERIDIAN"
  to Roblox` at 17:07:02 UTC. No new place was created.
- Live join from the desktop Player, job `48bceac5-5708-41ee-89b9-
  c86d7faf1091`, at 1280 x 901 and 1920 x 1080: the bottom right corner
  reads BUILD 19 in both `v19_live_menu_1280.png` and
  `v19_live_menu_1920.png` (`_stamp.png` are the corner crops). The hub strip
  on that join read "NO BEST TIME, CLEARED 1 TIMES, MARKS 275" for this
  account's real save.
- The rejoin proof used the Studio only store `PlayerProfile_studio`; the
  live player store `PlayerProfile` was not touched.
- Budget: see `performance-budget.md`, Round 19. No count change.

## Weakest thing left

The phone numbers come from the Studio device emulator, not a real phone, and
the Trial Two Patron Call list still needs a scroll to reach DECLINE at
568 x 378. The next honest check is one real Android run with the MicroProfiler
and a hand on the screen.
