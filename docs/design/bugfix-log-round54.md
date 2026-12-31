# Round 54 bugfix log (BUILD 54)

Trial Two rebuild piece 6 of 6: proof and close-out. Spec:
`docs/design/trial-two-manhwa.md` section 4, build order item 6. Place file:
`build/Place_r54.rbxlx` (1,467,031 bytes; round 53 was 1,466,773; growth is
code). BUILD 53 is at `f2de817`. Trial One play, the hub and the round 47 and
48 combat files are untouched. No new light, emitter, ScreenGui, texture, mesh
or sound. No cap bump: trial arena 167 of 170 with 10 Silt, 47 static parts,
9 lights measured (7 field), 3 emitters, worst wave 191. Nothing per frame was
added. No gameplay change: the proof found no gameplay bug to fix.

## 1. Changes in this round

- `src/client/Menu/MenuUI.luau`: build stamp `BUILD 53` -> `BUILD 54`.
- `tests/trial.spec.luau`: the build stamp pin reads BUILD 54 (`r54 MenuUI
  build stamp reads BUILD 54`).
- `src/server/Services/DataService.luau`: the Studio-only `progress` dev
  readout (behind the dev flag, round 18) now also prints the saved Trial Two
  values after the old fields: `t2clears=%d t2best=%.1f t2patron=%s
  carried=%d last=%s signal=%s`. It is a read-only string used by the proof;
  it changes no save, no reward and no gameplay. The old five fields
  (`marks clears patron held trialOne`) are unchanged in name and order.

## 2. Proof runs, one client, Studio Play

All runs used `build/Place_r54.rbxlx` in Studio Play with the device simulator
on "Small phone 568x320" (viewport 568 x 378, stills cropped to 568 x 320 from
the raw 587 x 411 capture). Each Play session auto-started Trial One, then
`dev flag true`, `dev grant "{ hub = true, clearTrialOne = true, marks = 500,
clearCount = 1 }"` (marks 560), `dev menu`, CONTINUE into Trial Two. Saved
values were read with `dev progress` (section 1). A Trial Two clear always
lands at the 4:30 clock end (`dev clear` ends the clock), so the saved best
time is `t2best=270.0` (4:30) and the card shows `BEST TIME 4:30`.

### 2.1 Solo end to end (main run)

Run A (fresh session, full play, no skips beyond the wave jumps by dev hook):

| Step | What happened | Numbers |
| --- | --- | --- |
| Start | Trial Two from CONTINUE (0.7 s) | marks 560, flares 3, room seats=1 wave=0, clock 4:30, hp 100 |
| Brass Flare | `BuySignal` at the kiosk | marks 560 -> 480 (-80), flares 3 -> 4, HUD FLARE 4 + BRASS FLARE badge, toast `Brass Flare bought. One extra flare waits for you.`, kiosk card `BRASS FLARE / KEEPER: One flare kept in your coat for the next dark walk. / The brass is yours now. One more flare at every dark walk.`; saved `signal=true` |
| Wave 1 at 20 s | `dev wave 1` | 3 enemies: Silt0, Silt1, Loam2, all x1.00, no Warden |
| Wave 2 at 85 s | `dev wave 2`, read after 5.5 s | near Silt3/4/5 at x 0.9, z 7.6; far Loam6 stopped at x 13.6, z 6.1; no enemy in the 8.4 to 13.6 band; hp 83 (bites); room wave=2 elapsed=90 broken=false |
| Break at 150 s | Bearer at (8,3,14), `dev health 100`, `dev clock 150` | hp 100 -> 85 (bite 15), root moved to far slot 0 spawn 20.0, 8.0; room wave=3 elapsed=150 broken=true; banner `HIDDEN TRIAL // THE WARDEN BELOW` + toast `Wave 3. The Warden wears the brow. Cut the core.`; NearFloor/EvenSpan collision off; `wardens=1`, `Loam8:w3:WARDEN:15.4,-2.0:x1.15` |
| Core cut | Flare (flares 4 -> 3, Warden stunned 3 s), 3 Swings at 0.63 s (10 + 10 + 20 = 40) | `coreCut=true`, `wardens=0`, flares 3 -> 4 (+1), marks 480 unchanged, toast `Core cut. One flare returns to every coat.` |
| Wave 4 at 215 s | `dev wave 4` | 4 enemies (Silt11, Loam12, Silt13, Loam14), all x1.00, `wardens=0`, `coreCut=true` kept |
| Clear at 270 s | `dev clear` | toast `Trial cleared. +240 Marks.`, marks 480 -> 720 (+240 = 200 purse + 40 team bonus), timer 0:00, Patron Call card with 3 Patrons and the No Patron row |

Solo clear time: 4:30 (270 s, clock end). Falls: 0. Core cut: fired, once
(1 of 1 Warden killed). Console: 0 error lines.

Run B (fresh session, saved reads, Brass Flare then ACCEPT):

| Step | Saved values (`dev progress`) |
| --- | --- |
| Start | `marks=560 clears=1 t2clears=0 t2best=0.0 t2patron= carried=0 last=clear signal=false`; flares 3 |
| Brass Flare bought | `marks=480 t2clears=0 signal=true`; HUD FLARE 4 |
| Clear at 270 s | `marks=720 t2clears=1 t2best=270.0 t2patron= last=clear signal=true`; card `+240 MARKS (200 purse + 40 team bonus)`, `BEST TIME 4:30`; still `v54_phone_clear_accept_card.png` |
| ACCEPT, first card (The Lamplighter of the Ninth Pier) | toast `PATRON ACCEPTED. Marked. The Lamplighter of the Ninth Pier watches.`; outcome beat `PATRON ACCEPTED / 50 Marks are yours. One flare waits for the next run.`; `marks=770 t2clears=1 t2best=270.0 t2patron=lamplighter held=true last=clear`; still `v54_phone_accept_beat.png` |

Run C (fresh session, clean accept and decline path; the Run B session was
stopped after the accept because the outcome beat had eaten the Return click,
see section 5):

| Step | What happened | Saved values |
| --- | --- | --- |
| Start | CONTINUE into Trial Two | `marks=560 t2clears=0 t2best=0.0 t2patron=`, flares 3 |
| Clear at 270 s | `dev clear` | `marks=800 t2clears=1 t2best=270.0 t2patron= last=clear`; toast `Trial cleared. +240 Marks.` |
| Patron ACCEPT | click first ACCEPT (Lamplighter), wait 6.5 s for the outcome beat to fold on its own | beat `PATRON ACCEPTED / 50 Marks are yours. One flare waits for the next run. / The Lamplighter of the Ninth Pier / Marked. The Lamplighter of the Ninth Pier watches.`; `marks=850 t2clears=1 t2best=270.0 t2patron=lamplighter held=true`; still `v54_phone_accept_beat.png` |
| Return to platform | click RETURN TO THE PLATFORM | `dev state Menu` at +1 s; menu shows `CLEARED 1 TIME`, `MARKS 770` (stale menu label from before; see note) and the CONTINUE button |
| Run 2 start | click CONTINUE | trial started in 0.1 s; **flares 2** (3 base - 1 pledged flare; no Brass Flare owned in this session), marks 850, `t2clears=1 t2patron=lamplighter` |
| Run 2 clear | `dev clear` | `marks=999 t2clears=2 t2best=270.0 t2patron=lamplighter last=clear` (850 + 240 capped at 999) |
| Patron DECLINE | click DECLINE (No Patron -20 Marks), wait 6.5 s | toast `DECLINED. The window folds. 20 Marks stay in the ledger.`; beat `PATRON DECLINED / 20 Marks stay in the ledger. No Mark. Your flares stay full. / The window folds. Your seat stays yours.`; `marks=999 -> 979 t2clears=2 t2best=270.0 t2patron=none held=false last=clear`; stills `v54_phone_clear_decline_card.png`, `v54_phone_decline_beat.png` |
| Return to platform | click RETURN TO THE PLATFORM | `dev state Menu`; saved values unchanged |

Run C console: 10 error lines, all Roblox asset CDN `HTTP 504 (Gateway
Time-out)` on sound assets (`rbxassetid://79182826136781` Door_Seal x3,
`rbxassetid://86546852701214` x3, `rbxassetid://81170939595862` ScenarioStart x3
plus `Failed to load sound rbxassetid://81170939595862: HTTP 504`). No script
error. Runs A and B: 0 error lines.

Note: the menu label `MARKS 770` in Run C is the last menu build (from the
dev menu moment before marks changed); the HUD and the save read 850 at that
point and the run 2 start read 850. Not a gameplay fault (the menu rebuilds
when it is shown; the menu was opened by the Return cut here).

### 2.2 Brass Flare path

- Kiosk price 80 Marks, once owned for good (`Progress.kiosk.signalFlare`).
- In-run: buying adds +1 flare to the current run (3 -> 4) and 80 Marks off
  (560 -> 480). The kiosk beat card shows the Keeper line and gold note
  (still `v54_phone_brass_flare.png`), and the HUD flare pill shows FLARE 4.
- Saved `signal=true`; `TrialLogic.trialTwoFlares(base, patronChoice,
  hasSignalFlare)` = base - pledge + 1 when owned, so the Brass Flare adds one
  flare to every later run too. Proven live this round: the in-run +1 (Run A,
  Run B) and the pledge subtraction at the next run start (Run C: 3 -> 2 with
  no Brass Flare). A next-run start with Brass Flare owned and a Mark held
  (3 - 1 + 1 = 3) is covered by the unit tests only, not seen in a live run.

### 2.3 Patron accept and decline

- Accept (Lamplighter): +50 Marks, saved `t2patron=lamplighter held=true`,
  outcome beat and toast as above; next run starts with one flare less.
- Decline (No Patron): -20 Marks, saved `t2patron=none held=false`; no Mark;
  flares stay at the base.
- Marks cap 999 seen live on Run C after the second clear (850 + 240 -> 999).

## 3. 2, 3 and 4 Bearers: simulated seats and the rejoin hook

Only one real account exists here, so 2, 3 and 4 Bearers used the round 51
Studio-only hooks behind the dev flag: `dev seats N` (adds simulated seats to
the caller's room: `extraSeats = N - real`) and `dev rejoin` (detaches the
caller and re-enters the same open room through `startTrial`, which goes
through `findOpenRoom` and slot allocation). Each run: `dev seats N` at wave 0,
`dev wave 2` (elapsed 85), wait 3.2 s, `dev clock 100`, `dev rejoin` at
elapsed 100 (after the 67.5 s late-join line), place at the near back
(8, 3, 14), `dev health 100`, `dev clock 150`, read, `dev clear`.

| Run | Seats (extra) | Wave plans w1/w2/w3/w4 (total) | Wave 2 alive after 3.2 s | Rejoin at 100 s | Break at 150 s | Late clear |
| --- | --- | --- | --- | --- | --- | --- |
| 2 Bearers | 2 (1) | 5/6/6/6 (23) | 6 of 6: 5 Silt + Loam at x 13.6 | `same=true slot=0 joined=100 broken=false spawn=0.0,3.0,4.0`; room elapsed=101, seats=2 | hp 100 -> 85; root 20.0, 8.0; `broken=true`; w3 6 of 6; `wardens=1`, `Loam7:w3:WARDEN:16.8,1.0:x1.15` | `+0 Marks`; `marks=560 t2clears=0 t2best=0.0 t2patron=` unchanged; card `TRIAL CLEARED / +0 MARKS (joined late, no purse) / No Patron Call. Joined late, no purse.` |
| 3 Bearers | 3 (2) | 7/8/8/8 (31) | 8 of 8: 7 Silt + Loam at x 13.6 | `same=true slot=0 joined=100 broken=false spawn=0.0,3.0,4.0`; room elapsed=101, seats=3 | hp 100 -> 85; root 20.0, 8.0; `broken=true`; w3 7+1 of 8 (alive cap 8); `wardens=1`, `Loam9:w3:WARDEN:17.0,1.5:x1.15` | same: `+0 Marks`, saved values unchanged |
| 4 Bearers | 4 (3) | 9/10/10/10 (39) | 8 of 10: 8 alive (7 Silt + Loam at x 13.6), 2 pending (alive cap 8) | `same=true slot=0 joined=100 broken=false spawn=0.0,3.0,4.0`; room elapsed=101, seats=4 | hp 100 -> 85; root 20.0, 8.0; `broken=true`; w3 7+3 of 10; `wardens=1`, `Loam9:w3:WARDEN:16.8,1.0:x1.15` | same: `+0 Marks`, saved values unchanged |

- Extra counts: +2 Silt per wave per extra Bearer (solo 15, 2 Bearers 23,
  3 Bearers 31, 4 Bearers 39), one Warden in wave 3 at every seat count, far
  Loam stops at x 13.6 in wave 2 at every seat count.
- Rejoin hook: in all three rooms the detach kept the room open (the simulated
  seats stayed), the rejoin returned the same room and slot 0, and the late
  join was marked `joined=100` and paid `+0 Marks` with no Patron Call.
- Return to platform after the late clear: `dev state Menu` in 1.2 s, CONTINUE
  started a fresh run in 0.1 s; the fresh room is seats=1 extra=0 with solo
  plans 3/4/4/4 (simulated seats belong to the old room).
- Stills: `v54_phone_seats2_break.png`, `v54_phone_seats2_late_clear.png`,
  `v54_phone_seats3_break.png`, `v54_phone_seats3_late_clear.png`,
  `v54_phone_seats4_break.png`, `v54_phone_seats4_late_clear.png`.
- Console: 0 game errors in the seats runs (the seats 2 and 4 session log has
  one `Stack Begin` line from a failed assistant `place` call, script
  `AssistantCommand`, not game code).

What a real multi-player server could still change (a simulated seat is not a
member: it adds +2 Silt per wave and keeps the room open, nothing else):

- No second real character: no second Bearer to take a bite, move to its own
  far slot spawn (slot 1 to 3), swing, spend flares or be targeted by
  enemies. Enemy target choice between two or more real Bearers, real bite
  damage to every Bearer below x < 13 at the break, and the far-slot spawn
  for slots 1 to 3 are code and test coverage only.
- No real co-op events: the core cut's +1 flare to every standing Bearer and
  the CoreCut event to non-killers (the killer keeps the Kill beat), the +40
  team bonus when every real Bearer still stands, and each Bearer's own
  Patron accept or decline aftermath were not seen with a second player.
- No real pauses or votes: shared rooms never pause (seatCount > 1);
  Patron choices are per Bearer on each own clear card; both are code paths
  here.
- No real network: a live server adds replication delay, join and leave
  timing, the shared clock between clients, and DataStore saves for 2 to 4
  real players. Only a real 4-Bearer run on the live place can prove those;
  only Dwij can run it (four accounts or devices).

## 4. Copy check: ORV names in player-readable copy

Search: every `.luau` file in `src/` for 51 ORV names and terms (character,
station and group names, work names, coined terms: dokja, sangah, myungoh,
hyunsung, gilyoung, joonghyuk, namwoon, bihyung, omniscient, geumho,
chungmuro, phantom prison, yoo joonghyuk, kim dokja, han sooyoung, lee jihye,
shin yoosung, uriel, secretive plotter, dokkaebi, constellation, nebula,
stigma, incarnation, orv, ways of survival, green zone, dark keeper, ground
rat, stone of sin, ichthyosaur, broken faith, commander slayer, sponsor
selection, escape scenario, main scenario, plus fourth wall and star stream in
a second pass over every quoted string in `TextData.luau` and every quoted
string in `src/`).

Found:

1. No manhwa character, station or group name in any player-readable string.
   None of the 51 names appears in `TextData.luau` or in any card, toast,
   banner, HUD label or prompt. The round 49 name test (`tests/trial.spec.luau`)
   still passes, and the wider search over `src/` finds no hit outside the
   items below.
2. Three older lines, set by Dwij before round 49, carry ORV-coined terms and
   are player-readable in BUILD 53 and BUILD 54:
   - Loading screen (`TextData.Loading.FourthWall`, drawn by
     `src/client/Menu/LoadingScreen.luau` as `FourthWall`):
     `The Fourth Wall has your ticket.` / `The Fourth Wall says: She counted
     the windows.` / `The Fourth Wall says: The reader is at the glass.`
     "The Fourth Wall" (and the "The Fourth Wall says: ..." form) is ORV's
     Fourth Wall.
   - Opening cutscene, outside world act, sky line 1 (`TextData.Cutscene.Sky[1]`,
     drawn by `src/client/Cutscene/CutsceneUIGlass.luau` from
     `CutsceneData.Texts = TextData.Cutscene`, cues `SkyLine1` to `SkyLine4`):
     `[The Constellations are watching]`. The Constellations are ORV's
     sponsoring group, and the line is ORV's watching catchphrase. Lines 2 to
     4 (`[Row upon row, they take their seats]`, `[The harbour holds its
     breath]`, `[The page turns. The ink is still wet.]`) and line 3, also
     used as the stage strip caption in `CutsceneUIStage.luau`, hold no ORV
     name.
3. In `TextData` but not drawn by any current client code: `TextData.Menu.SystemLines`
   (copied to `MenuData.Menu.SystemLines`; no reader in `src/`):
   `The Constellations are watching.` / `The Star Stream runs above the line.`
   / `The Fourth Wall is still reading.` "Star Stream" is the ORV term the
   round 49 guardrail (`docs/design/scenario-one.md`) says not to use. Dead
   copy today; it would show if anything read it.
4. Not player-readable: source comments (for example `TrialData.luau` line
   401 "no ORV shapes"), code identifiers (`Nebula`, `ConstellationLine` sky
   parts, `SFX_Sys_ScenarioStart_01` sound key), tests, scripts and design
   docs (the writing bible, `loading-menu-flow.md`, `scenario-one.md`, the
   `docs/orv/` research).

Action taken: none. The hard rule is that copy Dwij set stays as it is unless
he asks. These three lines are his copy from the loading screen, the opening
cutscene and the menu sky, so they are recorded here and in the handover open
list for his word. A swap is a one-line edit each in `TextData.luau`
(`Loading.FourthWall`, `Cutscene.Sky[1]`, `Menu.SystemLines`) and no gameplay
change. Do not read this as a pass: the exit line "no ORV names in copy" is
not met until Dwij decides on these three.

## 5. Findings from the proof (no gameplay bug fixed)

- The Patron outcome beat (5 s, skippable by a click) swallows a click that
  lands on the clear card underneath: the first Return to Platform click
  after ACCEPT only closed the beat, so the card stayed open (Run B session
  in 2.1). Waiting for the beat to fold on its own (6.5 s) or clicking once
  and waiting lets the card take the click. This is the round 19/27 beat
  design, not a new fault; logged so the proof scripts wait.
- The hub menu's Continue button on a clear card path needs the menu flow
  state to be `Menu` before the click; the Return cut reaches it in about
  1 s on this PC. Not a gameplay issue.

## 6. Phone frame time

Studio Play, Small phone 568 x 320 (viewport 568 x 378), 12 s RenderStepped
sample, solo Trial One wave 1 with 4 enemies alive and on screen, flares at
0.11 to 0.12 / 2.91 to 2.92 / 5.91 to 5.92 s, RobloxPlayerBeta killed before
each run. Each frame also recorded the Lua heap movement, TrialState snapshot
arrivals and enemy spawns.

| Run | avg ms | p95 ms | p99 ms | max ms | frames > 20 ms | frames > 33 ms | hp | frames | snaps |
| --- | ------ | ------ | ------ | ------ | -------------- | -------------- | -- | ------ | ----- |
| 54-1 solo | 16.66 | 17.99 | 18.59 | 40.64 | 3 | 1 | 60 | 685 | 8 |
| 54-2 solo | 16.69 | 18.12 | 18.74 | 53.39 | 3 | 1 | 68 | 684 | 7 |
| 54-3 solo | 16.69 | 17.94 | 18.82 | 48.88 | 1 | 1 | 60 | 683 | 8 |

All three runs: 0 console errors. Solo p95 mean is 18.02 ms (round 53: 17.96,
round 52: 18.14, round 51: 18.22, round 50: 17.96); 2 of 3 runs under 18 ms
(54-2 is 0.12 ms over).

Long frame trace (frames of 25 ms or more, from the run's own sample):

- 54-1: t = 1.15 s 31.9 ms (+3 KB), t = 1.19 s 40.6 ms (+3 KB). Nearest
  snapshot: the first Flare event 969 / 1006 ms earlier. Nearest flare fire
  1029 / 1066 ms earlier. No enemy spawn near.
- 54-2: t = 0.70 s 53.4 ms (+3 KB). Nearest snapshot: the first Flare event
  535 ms earlier. Nearest flare fire 588 ms earlier. No enemy spawn near.
- 54-3: t = 1.05 s 48.9 ms (+3 KB). Nearest snapshot: the first Flare event
  868 ms earlier. Nearest flare fire 928 ms earlier. No enemy spawn near.

Studio frame breakdown attempt: the MicroProfiler overlay was confirmed on in
the Studio viewport by desktop capture (`v54_mp2_before.png`, header reads
`MicroProfiler  Mode Groups  Avg time 16.69  Avg/step 16.66  Max 19.10`). The
first Ctrl+Alt+F6 this round turned the overlay off (round 53 left it on), so
a second toggle turned it on and the capture confirmed it before sampling.
With it on, 4 samples ran in the same Play session: attempt 1 was a full wave
1 sample (4 enemies alive and on screen, hp 68, flares 0.10 / 2.90 / 5.90):
685 frames, avg 16.67, p95 18.06, p99 18.81, max 19.31, 0 frames over 33 ms;
attempt 2 was wave 1 again and the Bearer fell to the fail card at the end
(hp 3, 0 enemies alive at the read): 685 frames, p95 18.00, max 19.57, 0
frames over 33 ms; attempts 3 and 4 ran on the fail card scene (no active
trial, no enemies, 3 snapshots): p95 17.91 and 17.98, max 18.75 and 19.04, 0
frames over 33 ms. None reproduced a frame of 33 ms or more (highest frame
19.57 ms), so no timeline spike existed to open and the cause of the 40.6,
53.4 and 48.9 ms frames is not named.

Reading: all three clean runs had one frame of 33 ms or more (40.6, 53.4 and
48.9 ms), each 0.59 to 1.07 s after the first flare fire and 0.53 to 1.00 s
after the first Flare snapshot, each with a +3 KB Lua heap move (no GC drop).
Round 53 had the same kind of single early hitch in 2 of 3 runs (49.9 and
51.8 ms, 0.49 to 0.55 s after the flare fire, one with a -76 KB heap drop).
The trigger is intermittent, it shifts between about 0.5 and 1.1 s after the
first flare, and it stays unnamed.

Budget: unchanged. Live counts on the built set: 47 parts at room start; solo
87 with wave 1, 99 with wave 2, 119 at the break (wave-2 far Loam plus the 4
wave-3 enemies, Warden included as a scaled Loam), 103 with wave 4; seats 2:
123 with wave 2, 143 at the break; seats 3 and 4: 147 with wave 2, 155 at
the break; 9 lights, 3 emitters. No new part, light, emitter, ScreenGui,
texture, mesh or sound was added.

## 7. Publish BUILD 54 and live join

- Studio: `build/Place_r54.rbxlx` open from disk (the build after round 54
  checks), Test tab, Publish As, MERIDIAN card, MERIDIAN row selected,
  Overwrite. Studio showed the asset permission dialog ("Some assets need
  permission to load"); "Grant Permissions and Publish" was clicked, as in
  rounds 52 and 53. The Studio log reads `Go to
  PublishGrantAssetsPermissions` at 08:36:48.861Z, `Go to PublishSuccessful`
  at 08:36:51.560Z, `PublishToDifferentGame srcPlaceId=0,
  dstPlaceId=72188282576032, srcUniverse=0, dstUniverse=10795591317` at
  08:36:51.591Z, `Published "MERIDIAN" to Roblox.` at 08:36:51.601Z and
  `PublishPlaceTime : 48.0578 sec`. The Manage audience dialog ("MERIDIAN is
  ready to test!") was closed with Done; the Studio window title changed to
  "MERIDIAN - Roblox Studio". No audience setting was changed. As in rounds
  50 to 53 the Studio log shows `Commit Failure: Publish Assets - HTTP 429`
  lines from VersionHistory after the upload; the place publish itself
  succeeded.
- Live join: `roblox://placeId=72188282576032` in a fresh RobloxPlayerBeta.
  At 1280 x 901 the hub menu shows `BUILD 54` at the bottom right
  (`v54_live_1280x901_s0.png`, 4x crop `v54_build_1280x901.png`). At
  1920 x 1080 the same stamp reads `BUILD 54` (`v54_live_1920x1080_s0.png`,
  4x crop `v54_build_1920x1080.png`). All four files are in
  `Pictures/RobloxPlaytestScreens`. The player was closed after the check.
- Commit on main before publish: `df45d43`; the publish record update is the
  next commit.

## 8. Open items and waiting on Dwij

- Real 4-Bearer run on a live server. Only Dwij can run it. All 2 to 4 Bearer
  proof is simulated seats (section 3); the weakest thing left in Trial Two.
- Real phone check of BUILD 54. Frame times are from this PC with the device
  simulator, not a phone; Studio Play is vsync-capped at 60 fps.
- One frame of 33 ms or more in each of the three phone runs (40.6, 53.4,
  48.9 ms) 0.59 to 1.07 s after the first flare; the MicroProfiler attempt
  MP_SHORT did not catch a 33 ms frame (4 samples with the MicroProfiler
  on, highest frame 19.57 ms); cause not named.
- Copy: three older ORV-coined lines in shipped copy (section 4), kept
  because Dwij set them. Needs his word: loading `Fourth Wall` lines (3),
  cutscene sky `[The Constellations are watching]`, and the unused
  `Menu.SystemLines` (3 lines, one with `Star Stream`).
- Co-op balance is not modelled (counts only: +2 Silt per wave per extra
  Bearer); the three design questions in `trial-two-manhwa.md` section 5
  (title, odd-crossing cost, end point) are still his to confirm.
- Next-Bearer flare count with Brass Flare owned and a Patron Mark held
  (3 - 1 + 1 = 3) is unit-tested only.
