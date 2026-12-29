# Bugfix log: round 21

Round 21: the card state bug found in round 20 (Trial One replay after a Trial
Two Patron ACCEPT), the 1280 x 901 board proof attempt, and frame time and
memory numbers for the round 20 and 21 build.

## 1. Card state bug after a Trial Two Patron ACCEPT

### 1.1 Cause

`src/client/Trial/TrialHud.luau` (round 20) held `def` (the trial
definition: clear card copy, Patron lines, aftermath copy) and `Hud` (the HUD
text block) as module level locals:

```lua
local def: any = TrialData.TrialOne
local Hud: any = TextData.Trial.Hud
```

`TrialController.dismiss()` destroys the HUD on the way back to the hub
(`view:destroy(); view = nil`), and `ensureView()` builds a new HUD for the
replay. A module local survives the destroyed HUD, so the new HUD started with
the trial definition the old HUD left behind.

`apply` decided to re-read the trial with

```lua
local switched = (nextSnapshot.trialId or "trial-one") ~= (snapshot.trialId or "trial-one")
```

A fresh HUD starts from the default snapshot, whose `trialId` is `"trial-one"`,
so the first snapshot of a Trial One replay (`"trial-one"`) compared equal and
`switched` was false. `def` stayed at Trial Two.

Effect: the Trial One clear card drew the Trial Two template ("The Long
Platform holds. The count is read.", the "200 purse + 40 team bonus" tooltip,
the Trial Two Patron accept line) with the Trial One numbers (+145, best time
1:30). The beat cards for the Trial One stages never showed: Trial Two's
`Clear.AftermathTitle` is nil (notice stage skipped), `AftermathFavorTitle` is
nil (favor, carry and ledger stages skipped), and the patron stage ran
`openPatronBeat` with empty strings, so the beat frame opened with no text.
The Marks still paid because the server was always right.

Round 20 stills that show the bug: `v20_carry_c3_favor_win.png`,
`v20_carry_c4_card_win.png` (Trial Two text with "+145 MARKS (200 purse + 40
team bonus)").

### 1.2 Exact state values before the fix (round 20 build)

| Point | Value |
| --- | --- |
| `def` after the Trial Two HUD was destroyed | `TrialData.Trials["trial-two"]` |
| `Hud` after the Trial Two HUD was destroyed | `TextData.Trial.TrialTwo.Hud` |
| New HUD default snapshot `trialId` | `"trial-one"` |
| First replay snapshot `trialId` | `"trial-one"` |
| `switched` in `apply` | `false`, so `def` stays trial-two |
| Beat flags in the new HUD | all false |
| Clear card `def` at the replay clear | trial-two (wrong), numbers from the trial-one snapshot |

### 1.3 Fix

- `def` and `Hud` are declared inside `TrialHud.new`: one pair per HUD
  instance. No card state is module level any more.
- The HUD keeps `trialNow` (the trial id it is drawing, starts `""`). `apply`
  sets `switched = trialId ~= trialNow`, so the first snapshot of every HUD
  always applies its own trial.
- On a switch it resets every trial scoped value: `def`, `Hud` text, `page`,
  `kioskOpen`, `modalSignature`, `declinePlayed`, `beatSeq`, `beatOpen`,
  `beatKind`, `beatSeen`, `beatPatronShown`, `beatPatronDone`,
  `beatFavorShown`, `beatOutcomeShown`, and hides the beat frame and its
  choice, name and note labels (`AftermathBeatOpen` false).
- A read only client attribute `HudState` is written when it changes:
  `trialNow|phase|beatKind|seen|patron|favor|outcome|patronDone|patronChosen|<first
  line of the open win card>`.
- Tests: `tests/trial/one_core.luau` adds six source checks (def and Hud text
  not module level, def per HUD, the trial id decides the def, a switch resets
  the beats, `HudState` present).

### 1.4 Proof in one Studio Play session (build/Place_r21.rbxlx, desktop pane 1911 x 942, viewport 1274 x 628)

No grants. Fresh memory save: cutscene, Trial One, clear 1, hub, CONTINUE,
Trial Two, clear, ACCEPT, hub, ENTER THE LINE, clear 2, hub, ENTER THE LINE,
clear 3, hub, ENTER THE LINE, clear 4, hub.

| Step | Still | `HudState` | Marks |
| --- | --- | --- | --- |
| Trial One clear 1, beat | `v21_s1_t1_clear1_beat.png` | `trial-one\|Clear\|-\|-\|-\|-\|-\|false\|\|` | 40 -> 185 |
| Trial One clear 1, win card | `v21_s1_t1_clear1_win.png` | `trial-one\|Clear\|-\|seen\|-\|-\|-\|false\|\|Next stop: Pier Nine. Keep your ticket.` | |
| Trial Two clear, Patron Call | `v21_s2_t2_patron_call.png` | `trial-two\|Clear\|-\|-\|-\|-\|-\|false\|\|The Long Platform holds. The count is read.` | |
| Patron ACCEPT | `v21_s2_t2_accepted.png` | `trial-two\|Clear\|outcome\|-\|-\|-\|outcome\|true\|lamplighter\|The Long Platform holds. The count is read.` | 185 -> 535 |
| Back at the hub | `v21_s2_hub_after_accept.png` | last value of the destroyed HUD (`trial-two\|...`) | |
| Replay starts (ENTER THE LINE) | `v21_s3_replay_hud.png` | `trial-one\|Active\|-\|-\|-\|-\|-\|true\|lamplighter\|` | |
| Clear 2, beat | `v21_s4_replay_clear2_beat.png` | `trial-one\|Clear\|-\|-\|-\|-\|-\|true\|lamplighter\|` | |
| Clear 2 DECLINE, win card | `v21_s4_replay_clear2_win.png` | `trial-one\|Clear\|-\|-\|patron\|-\|-\|true\|lamplighter\|Next stop: Pier Nine. Keep your ticket.` | 535 -> 685 (+150 = 145 + 5) |
| Clear 3, beat | `v21_s5_replay_clear3_beat.png` | | |
| Clear 3, win card | `v21_s5_replay_clear3_win.png` | `trial-one\|Clear\|-\|-\|-\|favor\|-\|true\|lamplighter\|Next stop: Pier Nine. Keep your ticket.` | 685 -> 840 (+155 = 145 + 10) |
| Clear 4, beat | `v21_s6_replay_clear4_beat.png` | | |
| Clear 4, win card | `v21_s6_replay_clear4_win.png` | `trial-one\|Clear\|-\|-\|-\|favor\|-\|true\|lamplighter\|Next stop: Pier Nine. Keep your ticket.` | 840 -> 999 (cap; +165 = 145 + 20) |
| Hub at the end | `v21_s7_hub_end.png` | | |

Beat cards in order after the accept: clear 2 "A PATRON NOTICES" (the
Lamplighter, ACCEPT and DECLINE), clear 3 "A SECOND PATRON COUNTS" (the
Tallyman, +10), clear 4 "THE LAMPLIGHTER ANSWERS" (carry, no choice). Win card
copy on every replay: "Next stop: Pier Nine. Keep your ticket.", "+145 MARKS
(120 purse + 25 team bonus)", "PATRON: The Lamplighter of the Ninth Pier.
Your Debt stays hidden.", "Marked. The Lamplighter of the Ninth Pier watches."

## 2. The 1280 x 901 board proof was not captured

Stills of the board at 1280 x 901 do not exist. What was tried:

- Live join. BUILD 21 joined at 1280 x 901 and 1920 x 1080
  (`v21_live_1280x901.png`, `v21_live_1920x1080.png`, 1280 x 901 and
  1920 x 1080). The hub camera faces the platform front; the record board
  hangs on the hall wall at hub world (4, 3, -10.94) (`MenuHub.luau`) and is
  not in that frame, and the hub menu overlay has no control that shows the
  board alone. Round 19 is no longer live, so a live before still is also not
  possible.
- Studio "Current device" pane. Windows display scale is 150 % on this PC,
  and the pane renders the client at 150 %: the engine viewport is at most
  1274 x 628 logical in a 1920 x 1200 window (pane 1911 x 942). A window
  made taller than the screen is clamped by Windows (measured: rect
  0,-330 1920,896), so the logical height cannot reach 901.
- Studio device emulator. A custom device "Pad 1280x901" (1280 x 901) and a
  desktop custom "Desktop 1280x901" were added in the device manager and both
  appear in the manager list, but the device bar dropdown does not list
  either (not in the Mobile Custom list and not in the Desktop list), also
  after the place was closed and reopened.

Real sizes of every board still that exists:

| Still | Build | Size |
| --- | --- | --- |
| `v20_board_before_desk_full.png`, `_close.png`, `_hub.png` | r19 `build/Place_r19.rbxlx` | 1271 x 860 |
| `v20_board_after_1280_full.png`, `_close.png`, `_hub.png` | r20 | 1271 x 860 |
| `v20_board_568_after.png`, `_after_close.png` | r20 | 587 x 411 |
| `v20_board_360_before_full.png`, `v20_board_360_after_full.png` | r20 | 371 x 660 |
| `v21_live_1280x901.png`, `v21_live_1920x1080.png` | live r21 | 1280 x 901, 1920 x 1080 (board not in frame) |

The board code did not change in round 21; the round 20 board stills are the
current board.

## 3. Frame time and memory (round 20 and 21 build)

Build `build/Place_r21.rbxlx`, Studio Play, desktop pane 1911 x 942, viewport
1274 x 628, touch off, keyboard on, this PC. 5 s per sample, 285 to 287 frames
after 15 warm up. Memory is the whole Studio client
(`Stats:GetTotalMemoryUsageMb`), not a phone footprint. Stills
`v21_perf_*.png` (1911 x 942).

| Screen | Avg | p95 | Worst | FPS | Memory | Lua heap |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Hub menu | 16.7 ms | 18.0 ms | 19.4 ms | 60 | 2887 MB | 0.2 MB |
| Trial One HUD | 16.7 ms | 17.7 ms | 18.6 ms | 60 | 2584 MB | 0.1 MB |
| Trial Two HUD | 16.7 ms | 17.9 ms | 18.7 ms | 60 | 2812 MB | 0.2 MB |
| Pack (Trial One) | 16.7 ms | 17.9 ms | 20.2 ms | 60 | 2588 MB | 0.2 MB |
| Kiosk (Trial One) | 16.7 ms | 18.3 ms | 19.1 ms | 60 | 2613 MB | 0.2 MB |
| Pack (Trial Two) | 16.7 ms | 17.8 ms | 18.9 ms | 60 | 2769 MB | 0.2 MB |
| Kiosk (Trial Two) | 16.7 ms | 17.9 ms | 19.1 ms | 60 | 2786 MB | 0.2 MB |

Against the budget: the target is 30 fps, 33.3 ms per frame. Every average is
at the 60 Hz cap of 16.7 ms, and the worst frame in any sample is 20.2 ms
(one frame in the Trial One pack sample). No screen misses the 33.3 ms budget.
The scene counts did not move: menu scene 375 parts, 12 lights, 8 emitters, 10
beams; trial train 230; trial arena 163; cutscene set 376 (ceilings 450 / 12 /
8 / 14 / 32 MiB); lighting grade untouched. The round 19 phone emulator table
(16.7 ms average on menu, Trial Two HUD, pack and kiosk; worst 20.1 ms; 2134
to 2197 MB) still stands for the same scenes on a phone sized viewport.

## 4. Final build

BUILD 21 (stamp in the menu bottom right corner, `MenuUI.luau`).

- stylua: clean.
- `scripts/check.sh`: ALL CHECKS PASSED, 0 errors, 0 warnings, 0 parse errors
  (new round 21 checks in `tests/trial/one_core.luau`).
- `rojo build -o build/Place_r21.rbxlx` built from the final source.
- Two full Studio Play loops on `build/Place_r21.rbxlx` (desktop, viewport
  1274 x 628), identical and green with no console errors: cutscene 104.6 s
  and 104.8 s, fail card 128.4 s and 129.2 s, RETRY, win card 140.3 s and
  141.6 s, marks 40 -> 185 (+145), clears 1, hub, THE LEDGER, CONTINUE, Trial
  Two, clear (+240) 245 -> 485, DECLINE (-20) -> 465, hub. Console errors:
  [] in both. Stills `v21_loopa_*`, `v21_loopb_*` (1911 x 942).
- Published to place 72188282576032 as "Update existing experience" with
  MERIDIAN picked (Publish As, MERIDIAN card, existing place row, Overwrite,
  "Grant Permissions and Publish", then "MERIDIAN is ready to test!"). No new
  place was created.
- Live join from the desktop Player at 1280 x 901 and 1920 x 1080: the bottom
  right corner reads BUILD 21 in `v21_live_1280x901.png` (1280 x 901) and
  `v21_live_1920x1080.png` (1920 x 1080). The hub strip on that join read
  "NO BEST TIME, CLEARED 1 TIMES, MARKS 275" for this account's real save.
- Budget: see `performance-budget.md`, Round 21. No count change.

## Weakest thing left

The 1280 x 901 board still does not exist: the Studio pane is capped at 1274 x
628 logical by the 150 % display scale, the custom 1280 x 901 emulator device
is not listed in the device bar, and the live hub camera does not face the
board. The next honest check is one live join with a way to aim the hub
camera at the board at 1280 x 901, or a 100 % display scale run.
