# Round 25: the in-session hub stall hunt, the menu hover leak, and the notice card

Round 24 left one problem open: the hub is at 60 fps on a fresh Play, but a
12 s sample taken after a full loop in the same Play session read avg 20.75 ms,
p95 40.57 ms, worst 84.25 ms, 154 frames over 33.3 ms. Round 24 had ruled out
the BoardWash beam, the wall lamp writes and the board canvas. Round 25 hunted
the late-session drift with counts and toggles, fixed the one leak it found in
code, and added one content step: the first reward beat. No audio id, cutscene
shot timing, trial timer or balance number, lighting grade value or reward
number was touched. Menu budget stays 376 parts, 12 lights, 8 emitters, 11
beams (touch low tier 374 / 12 / 8 / 11); trial arena 163; trial train 230;
cutscene set 376.

## 1. The drift hunt

### What grows across a loop: nothing in the client counts

Studio Play on this PC, desktop pane 1911 x 942, viewport 1274 x 628, touch
off. A fresh Play, then one full loop (menu, cutscene, Trial One, fail, retry,
clear, hub, Trial Two, decline, hub). Profile taken in the client at the hub
after the win and again at the hub at the end of the loop, 15 s or more after
the loop, with a 12 s frame sample at each point (probe `probe25.py`).

| At the hub | ws descendants | Trial set | Menu set | PlayerGui | Lua heap | PointLight | Beam | Emitter | Frames | Avg | p95 | Worst | Over 33.3 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| First hub after the win (~145 s in) | 2327 | TrialOneSet 464 | 1507 | 461 | 500 KB | 18 | 11 | 11 | 590 | 20.51 ms | 58.09 ms | 89.45 ms | 71 |
| End of loop, hub 17 to 29 s after Trial Two (~190 s in) | 1943 | TrialTwoSet 80 | 1507 | 461 | 466 KB | 21 | 11 | 11 | 451 | 26.75 ms | 96.79 ms | 103.40 ms | 95 |

Nothing grows: the workspace gets smaller when the server swaps TrialOneSet
for TrialTwoSet, the PlayerGui keeps the same 8 ScreenGuis and 461
descendants, the Lua heap falls, and lights, beams and emitters do not grow.
Connection counts in code were checked by reading every `:Connect(` in
`src/client`: one leak was found (below). The Play client's sound count was 3
and flat; Lighting keeps the same 5 children (Sky, Atmosphere, ColorGrade,
Bloom, DepthOfField).

### What the toggles show

In one fresh Play, dev menu at 8 s, then samples at 20 s, 65 s and 115 s of
hub time with no input (`hubage25.py fast`):

| Hub time | Frames | Avg | p95 | Worst | Over 33.3 |
| --- | ---: | ---: | ---: | ---: | ---: |
| 20 to 32 s | 724 | 16.66 ms | 17.92 ms | 37.49 ms | 1 |
| 65 to 77 s | 560 | 21.62 ms | 69.25 ms | 97.11 ms | 74 |
| 115 to 127 s | 452 | 26.83 ms | 71.84 ms | 78.73 ms | 136 |

At all three samples the workspace has 2311 descendants, Lighting 5 children,
3 sounds, the same GUI set and the same 5 emitters; only the frame time
changed. Then the scene was toggled inside the heavy window (12 s each,
`bisect25.py`, 50 s after the dev menu):

| Toggle (cumulative) | Frames | Avg | p95 | Worst | Over 33.3 |
| --- | ---: | ---: | ---: | ---: | ---: |
| None (base) | 585 | 17.24 ms | 33.53 ms | 40.58 ms | 31 |
| Highlight off (ghost) | 566 | 17.79 ms | 33.58 ms | 34.50 ms | 36 |
| Ghost model removed from the workspace | 556 | 18.14 ms | 33.90 ms | 42.29 ms | 46 |
| MenuGui off | 574 | 17.61 ms | 34.03 ms | 36.73 ms | 40 |
| All 11 ParticleEmitters off | 601 | 16.76 ms | 17.84 ms | 41.86 ms | 8 |
| All 11 Beams off | 604 | 16.66 ms | 17.89 ms | 18.92 ms | 0 |
| All 17 lights off | 605 | 16.66 ms | 17.95 ms | 19.39 ms | 0 |
| MeridianMenuSet removed from the workspace | 606 | 16.67 ms | 17.97 ms | 18.71 ms | 0 |

That looked like the emitters, so a second run toggled emitters on and off
again and again in one hub (`ab25.py`, 9 s each):

| Emitters | Hub time | Frames | Avg | p95 | Worst | Over 33.3 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| All off | 54 s | 525 | 17.33 ms | 33.38 ms | 38.87 ms | 27 |
| All on | 64 s | 415 | 21.87 ms | 77.93 ms | 88.42 ms | 47 |
| All off | 73 s | 486 | 18.73 ms | 53.54 ms | 73.98 ms | 36 |
| All on | 82 s | 538 | 16.87 ms | 30.78 ms | 32.52 ms | 0 |
| Trial set emitters off (3) | 91 s | 490 | 18.57 ms | 52.20 ms | 73.49 ms | 30 |
| All on | 101 s | 483 | 18.92 ms | 55.92 ms | 83.45 ms | 33 |
| Menu emitters off (8) | 110 s | 355 | 25.68 ms | 64.97 ms | 71.34 ms | 110 |
| All on | 120 s | 544 | 16.69 ms | 18.08 ms | 39.30 ms | 3 |

Heavy and clean windows alternate with the emitters all off and with them all
on, and the worst sample of the run is with every menu emitter off. So the
late-session stalls are not caused by emitter content, the ghost, the
Highlight, the GUI, the beams or the lights. A per-second record in one hub
(`corr25.py`) shows the same shape: clean 16.2 to 18.5 ms seconds, then 3 to
4 s bursts of avg 31 to 38 ms and worst 77 to 83 ms, then clean again. The
host load during all of this was OneDrive at 99.6 percent of one core plus
OneDrive Sync Service at 18 percent and Roblox Studio at 71 percent (checked
with `Get-Counter`), and Studio Play runs the client and the server in the
Studio process. The bursts line up with host stalls, not with scene content.

What is left after the fix: these transient bursts still appear late in a
Studio Play session on this PC, and they are outside the game code as far as
this round could measure (flat counts, flat memory, toggles do not clear
them). They are not caused by a hub instance leak, a per-frame allocation, or
a leaked connection.

## 2. The leak that was fixed

`MenuButtons.new()` added a `RunService.RenderStepped` hover tracker each time
the menu opened, and nothing ever disconnected it. One Play session opens the
menu three times per loop (start, after the win, after Trial Two), so two
dead trackers were still polling the mouse and the last hub's button records
every frame at the end of a loop, and the count grew with every loop. Round
25 keeps the connection and adds `group.destroy()`, and `MenuUI.destroy()`
calls `buttons.destroy()` with the rest of the menu teardown.

## 3. Content step: the first reward beat

Picked: THE WATCHERS NOTICE card, the beat shown right after the first clear
of Trial One. Why: it is the second card a new player reads after the fail
card (fixed in round 24) and the first reward they get. It was a title, one
line and CLICK TO SKIP on a black veil, with nothing that said where the
clear went. The fail card got a gold line in round 24; the notice card now
has one too.

- `TextData.luau` `Clear.AftermathNotice = "The clear is in the ledger. Your
  best time is on the record board."` (65 characters).
- `TrialHud.luau` `openBeat`: one gold mono line 46 px under the card centre,
  under the existing line, tweened in with the rest of the card. The Patron,
  favour, carry, ledger, outcome and kiosk cards reset the same label to the
  soft 9 px note they already used. Layout is centred with fixed pixel
  offsets inside the full-screen veil, so it fits 1280 x 901 and 568 x 320
  the same way (title, rule, line, gold line, skip; about 110 px tall).
- The stamp reads BUILD 25. Text size of the existing lines, the reward
  numbers and the Patron rules are unchanged.

Stills: `v25_loopa_reward_beat.png`, `v25_loopb_reward_beat.png` (gold line
under THE WATCHERS NOTICE).

## 4. Checks, loops, publish

- stylua: clean (`stylua src tests`).
- `scripts/check.sh`: ALL CHECKS PASSED, 0 errors, 0 warnings. Counts unchanged:
  menu 376 parts, 12 lights, 8 emitters, 11 beams, 12.0 MiB; menu touch low
  tier 374 / 12 / 8 / 11; trial arena 163; trial train 230; cutscene set 376.
- `rojo build -o build/Place_r25.rbxlx` from the final source, stamp BUILD 25
  in the build before any loop ran.
- Loop a (log `loop25a2.log`): Play, cutscene, Trial One start 104.7 s, fail
  card 128.2 s, win card 140.5 s, hub 144.4 s, Trial Two start, Patron Call,
  decline, hub 170.5 s; console errors: []. The reward beat still shows THE
  WATCHERS NOTICE with the new gold line "The clear is in the ledger. Your
  best time is on the record board." (`v25_loopa_reward_beat.png`).
- Loop b (log `loop25b.log`): Trial One start 104.5 s, fail 129.0 s, win 141.6 s,
  hub after win, Trial Two, Patron Call, hub 171.0 s; Studio output after the
  loop: 134 lines, 0 lines with Error or Stack Begin (`console_b.txt`). The
  reward beat gold line is the same (`v25_loopb_reward_beat.png`).
- The first run of each loop crashed in the harness after the hub sample while
  writing its log file (a path with a backslash in the file name), before it
  printed the console line and before it stopped Play. Loop b's console check
  was taken from the Studio output directly after that run; loop a was run
  again with the fixed harness (loop a2 above).
- Hub sample 15 s after the loop, same Play session, 12 s, BUILD 25: loop a
  536 frames, 22.60 ms avg, p95 73.50 ms, worst 99.83 ms, 89 over; loop b 543,
  22.28 ms, p95 65.90 ms, worst 84.39 ms, 91 over; loop a2 587, 20.87 ms, p95
  67.18 ms, worst 88.33 ms, 69 over. **The target (p95 under 33 ms, no frame
  over 33.3 ms after a full loop in the same session) was not reached.** The
  three samples agree with each other and with round 24 (avg 20.75, p95 40.57).
  What the toggle data shows is that the stall does not follow the hub scene
  content (section 1), and the client counts and Lua heap do not grow.
- Publish: from Edit on `Place_r25.rbxlx` (final build), File, Publish As,
  MERIDIAN card, "Overwrite or add a new place to MERIDIAN" with the MERIDIAN
  row selected, Overwrite, then "Some assets need permission to load", Grant
  Permissions and Publish. Studio came back with the title "MERIDIAN - Roblox
  Studio" and "MERIDIAN is ready to test!", then Done.
- Live join: one fresh join of place 72188282576032 after the publish, at
  1280 x 901 and 1920 x 1080. The stamp reads BUILD 25 at the bottom right in
  both, the scene is sharp, and the board reads THE RECORD, TRIAL ONE: NEXT
  STOP, CLEARED 1 TIMES, NO BEST TIME, TRIAL TWO: THE LONG PLATFORM, NOT YET
  CLEARED, NO BEST TIME, MARKS 275, CARRIED BACK BY A PATRON 2, PATRON MARK //
  LAMPLIGHTER (clear at 1920 x 1080, legible at 1280 x 901). The live Player log
  search for BUILD found nothing; the stamp is read from the stills.

## Which still is which build

- `v25_live_1280x901.png` (1280 x 901), `v25_live_1920x1080.png` (1920 x 1080),
  `v25_live_natural.png` (1920 x 1094): BUILD 25, live join after the publish,
  stamp on, sharp.
- `v25_loopa_*`, `v25_loopb_*` (1911 x 942): BUILD 25, Studio Play, desktop
  pane. The fail card, win card and reward beat (with the new gold line) are
  in both sets; the reward beat still is the content proof for this round.

## Weakest thing left

The late-session hub stalls after a full loop are still open. Three 12 s
samples after a loop on BUILD 25 read avg 20.9 to 22.6 ms, p95 65.9 to 73.5 ms
and 69 to 91 frames over 33.3 ms, and this round could show what they are not
(counts, memory, emitters, beams, lights, ghost, Highlight, GUI) but not what
they are. A fresh Play hub still holds 60 fps (p95 17.7 to 18.1 ms, 0 over).
