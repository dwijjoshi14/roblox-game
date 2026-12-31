# Round 53 bugfix log (BUILD 53)

Trial Two rebuild piece 5 of 6: the break bite and the Warden core. Spec:
`docs/design/trial-two-manhwa.md` sections 3.4 and 3.6, build order item 5.
Place file: `build/Place_r53.rbxlx` (1,466,773 bytes; round 52 was 1,455,559;
growth is code). BUILD 52 is at `e933a3a`. Trial One play, the hub and the
round 47 and 48 combat files are untouched. No new light, emitter, ScreenGui,
texture, mesh or sound. No cap bump: trial arena 167 of 170 with 10 Silt, 47
static parts, 9 lights measured (7 field), 3 emitters, worst wave 191. Nothing
per frame was added.

## 1. Break bite, side clamp and near enemy cleanup

- `src/shared/TrialData.luau`, `TrialData.TrialTwo`:
  - `Break = { BiteDamage = 15 }`: the bite at the 150 s break.
  - `Gap` gains `NearClamp = 8.4` and `FarClamp = 13.6` beside the existing
    `OpenAt = 85`, `BreakAt = 150` and `FadeSeconds = 0.4`.
  - Wave 3's Loam at `SpanEdge` carries `warden = true`; wave 3 carries
    `hidden = true`. Counts are unchanged: solo 15 enemies (9 Silt, 6 Loam),
    four Bearers 39 (33 Silt, 6 Loam). `trialTwoWaveList` copies the `warden`
    flag on the base list, so the Warden stays one Loam from solo to four.
  - Trial One has no `Break`, no `Warden`, no `hidden` wave and no warden
    entries.
- `src/server/Services/TrialService.luau`, `breakDeck` now runs in this order
  at 150 s, once:
  1. Sets `room.broken`, resets the Even Span fields and restores the gold
     span (round 52 block unchanged).
  2. Removes every enemy with `pos.X < farBounds.minX` (13) through
     `removeEnemyAt(room, i, false)`: no burst, no sound.
  3. Bites every active Bearer whose root X is below 13 (near deck or bay)
     through `damageBearer(member, room.def.Break.BiteDamage, nil, nil)`.
     At 16 health or less the bite is 15 and leaves 1 or 0. At 0,
     `damageBearer` runs the normal `failMember` path: Fail card, seat leaves
     the room, room closes when it is empty.
  4. Moves every living Bearer to the far-deck spawn for its slot, in slot
     order (`set.farSpawns[slot + 1] or farSpawn`), and clears `member.move`
     so the bite knockback cannot pull the Bearer back. This also fixes round
     51's teleport where every Bearer used `farSpawn`.
  5. Drops collision on the four near parts.
  It still marks a fully removed wave `waveCleared` silently, so no wave-clear
  line fires for near enemies.
- `activeTick`: after `breakDeck(room, set)` a guard returns when
  `memberCount(room) == 0`, because the bite can fail the last Bearer and
  `failMember` does not set `room.phase`. Before this guard Wave 3 could start
  in a closed room.
- `moveEnemy`: in the platform branch (z at or above the door line), for
  Trial Two, not broken, with `elapsed` in 85 to 150 s, the next X is held at
  the edge of the side the enemy is on. `pos.X < 11` clamps to 8.4 or less,
  otherwise to 13.6 or more. An enemy inside the band is pushed out to its
  nearer side. Bay enemies (z below -7.9) keep the doorway lane and are not
  clamped until they reach the near deck.

## 2. Warden and core cut

- `src/shared/TrialData.luau`: `Warden = { Scale = 1.15, CoreFlares = 1 }`;
  `Events.Hidden = "Hidden"` and `Events.CoreCut = "CoreCut"`;
  `SpawnItemDef.warden`.
- `src/server/Services/TrialService.luau`:
  - `Enemy.warden`, `SpawnItem.warden` and `Room.coreCutDone` are new fields.
    `spawnEnemy(room, wave, kind, point, warden)` sets the flag and, for the
    Warden only, scales the rig once at spawn: `scaledLook` copies `LoamLook`
    with its length fields (offsets, hem size, wobble, rise, breath) times
    1.15 and every part in `rig.parts` gets `part.Size *= 1.15`. The pose
    loop still reads `enemy.look`, so nothing per frame changed. Same rig,
    same stats (40 health), 16 parts, no new part or boss bar.
  - Wave start: `waveDef.hidden == true` sends `Events.Hidden` and the Wave 3
    line instead of `Events.Wave`.
  - `coreCut(room, killer)`: called from `handleSwing` right after a killed
    enemy with `warden == true` is removed. It returns if `room.coreCutDone`;
    otherwise it sets `room.coreCutDone = true`, adds
    `room.def.Warden.CoreFlares` (1) to `member.flares` for every active
    member, says `def.Hidden.CoreCut` to the room, and sends `Events.CoreCut`
    to everyone except the killer, who keeps its own Kill beat (heavy hit and
    kill burst). No Marks, no clear-count change, no drop in the world.
    Because the flag lives on the enemy, the core cut can still happen after
    215 s, and the Warden is not needed for the clear.
- `src/shared/TextData.luau`: `TrialTwo.PatronCall.LateLine = "No Patron Call.
  Joined late, no purse."` (38 characters). The banner, core-cut and nameplate
  copy was already in `TrialTwo.Hidden` from round 49 and is used as is.
- `src/client/Trial/TrialEffects.luau`: `HIDDEN_BANNER_SECONDS = 2.5`.
  `showBanner` draws `def.Hidden.Title` / `def.Hidden.Line` for
  `Events.Hidden`; `onEvent` now calls `showBanner` for `Events.Hidden`.
- `src/client/Trial/TrialHud.luau`: the toast step no longer swallows the
  snapshot line when the event is `Events.Hidden`, so the Wave 3 line ("Wave
  3. The Warden wears the brow. Cut the core.") shows in the toast strip under
  the hidden banner.
- `src/client/Trial/TrialController.luau`: `Events.Hidden` plays the existing
  wave warning cue; `Events.CoreCut` plays the soft message cue. No new sound.

## 3. Late-join Patron Call fix (carried from rounds 46 and 51)

- `TrialService.clearRoom`: a Trial Two member who did not earn the run
  (`earnsClear` false) now gets `trial.patronChosen = ""` and
  `trial.patronDone = true` instead of a fresh Patron offer. `handlePatron`
  already returns when `patronDone` is true, so the server turns away both
  Decline and AcceptPatron.
- `TrialHud.clearView`: when `patronDone` and `patronChosen` is empty, the
  card draws `def.PatronCall.LateLine` at the place of the Patron grid and
  builds no Patron buttons. The Trial Two outcome beat no longer opens when
  `patronChosen` is empty.
- `TrialData.TrialTwoPatronCall` gains `LateLine = T2.PatronCall.LateLine`.
  Without this copy the first live run of the late card raised "Unable to
  assign property Text. string expected, got nil" in `clearView` and the card
  lost its Return button. The line is in the Trial Two table now and the
  second live run had 0 console errors.
- An earned Trial Two clear still offers the full Patron Call (proven live in
  the same session, section 4).

## 4. Studio Play proof (one client)

All runs used `build/Place_r53.rbxlx` in Studio Play with the device simulator
on "Small phone 568x320" (viewport 568 x 378, stills cropped to 568 x 320 from
the raw 587 x 411 capture). Studio-only dev hooks were added, all behind the
dev flag: `clock` (run the room clock forward to a second), `health` (set the
caller's health 1 to max) and `warden` (read `coreCut`, the caller's flares
and health, and each live enemy with wave, warden flag, position and body
scale against the stock rig).

- Side clamp, 85 to 150 s (wave 2 started with `dev wave 2`, Bearer at
  (0, 3, 4)): after 5.5 s the enemies read near Silt0/1/2 at x 0.9, z 7.6 and
  far Loam3 at x 13.6, z 5.9 (spawned at PlatformRight 24.5, 4.0 and stopped
  at 13.6). No enemy stood with x between 8.4 and 13.6. `dev span` read
  `state=none`, `dev room` read `wave=2 elapsed=90 broken=false`. Still
  `v53_phone_clamp.png`.
- Break at 150 s, surviving Bearer: Bearer placed on the near deck at
  (8, 3, 14), `dev health 100`, then `dev clock 150`. At the break tick:
  - `dev warden`: `hp=85` (100 minus the 15 bite), `root=20.0,8.0` (far slot
    0 spawn), `wave=3`, `broken=true`, `elapsed=150`.
  - The wave-2 near Silt were gone with no burst and no wave-clear line; the
    far Loam3 stayed; the 4 wave-3 enemies had spawned.
  - Banner: title `HIDDEN TRIAL // THE WARDEN BELOW`, line `The deck is gone.
    Cut the core. Climb back to the line.`, visible, gone after 2.5 s. Toast:
    `Wave 3. The Warden wears the brow. Cut the core.` Still
    `v53_phone_hidden_banner.png`.
  - Near parts faded from transparency 0.00 to 1.00 over 0.4 s and collision
    was off (`NearFloor`, `EvenSpan` `Col=false`).
- Warden count: wave 2 `wardens=0` (two probes); wave 3 at the break
  `wardens=1`, `Loam5:w3:WARDEN:15.2,-2.5:x1.15` (the wave 3 Loam at
  SpanEdge, body 1.15 times the stock Loam); wave 4 (`dev wave 4`)
  `wardens=0` with four enemies all non-warden, including the wave 4 Loam at
  SpanEdge at x1.00, and `coreCut=true` stayed set.
- Core cut: the Bearer burned one flare (3 to 2, all enemies stunned 3 s),
  stood beside the stunned Warden and landed three baton hits (10 + 10 + 20 =
  40 = Loam health). After the third hit: `coreCut=true`, `wardens=0`,
  `flares` went 2 to 3 (+1), marks stayed 560, the toast read `Core cut. One
  flare returns to every coat.` and stayed 4.2 s. Still
  `v53_phone_core_cut.png`.
- Earned clear in the same run (`dev clear`): `+240 MARKS (200 purse + 40 team
  bonus)`, marks 560 to 800, and the Patron Call card still shows the three
  Patrons and the No Patron row. Still `v53_phone_clear_earned.png`.
- Late join clear (fresh run, `dev late`, `dev clear`): card reads
  `TRIAL CLEARED`, `+0 MARKS (joined late, no purse)`,
  `No Patron Call. Joined late, no purse.`, plus the Return button. Zero
  Patron buttons on the card. Firing `Decline` and `AcceptPatron` (id
  lamplighter) from the client changed nothing: marks 560, same text, no
  outcome beat. Still `v53_phone_clear_late.png`. 0 console errors.
- Break bite fail path (fresh run): Bearer on the near deck at (0, 3, 4),
  `dev wave 2`, `dev health 15`, `dev clock 150`. The bite took 15 to 0 and
  the normal fail path ran: HUD health 1, toast line `Your feet gave. The
  count closes over you.`, Fail card `TRIAL FAILED` with `The count closes
  over you.`, `Walk back to the platform. The line will wait.`, `The count
  stopped at wave 2 of 4.`, and RETRY / RETURN TO THE PLATFORM buttons.
  `dev warden` read `hp=0 coreCut=false enemies=[]`, room members 0. Clicking
  RETRY started a fresh Trial Two run (`wave=0 coreCut=false hp=100`, timer
  4:30; still `v53_phone_bite_retry.png`). No soft lock.
- Console: 0 error lines in the main, late-clear and fail runs.

What one client could not prove:

- A second real Bearer. The far-deck Bearer takes no bite, the `+1 flare to
  each standing Bearer` in 2 to 4 Bearer rooms and the killer keeping its Kill
  beat while another member gets the CoreCut event are covered by source
  checks only. Simulated seats have no trial member and no flares.
- A silent wave clear at the break: in a solo room wave 2 always has the
  PlatformRight Loam on the far deck at 150 s, so the wave is not cleared at
  the break. The silent marking for a fully removed wave is a source check
  (and round 50's test).
- A second core cut in the same run: there is only one Warden per run, so the
  `coreCutDone` guard cannot be triggered twice live. The flag stays set
  across wave 4 and the clear, and the once-per-run guard is a source check.
- A Warden that lives past 215 s and is cut in wave 4, and a clear with the
  Warden still alive: same code path as proven, not played live.

## 5. Phone frame time

Studio Play, Small phone 568 x 320 (viewport 568 x 378), 12 s RenderStepped
sample, solo Trial One wave 1 with 4 enemies alive and on screen, flares at
0.11 / 2.91 / 5.91 s, RobloxPlayerBeta killed before each run. Each frame also
recorded the Lua heap movement, TrialState snapshot arrivals and enemy spawns.

| Run | avg ms | p95 ms | p99 ms | max ms | frames > 20 ms | frames > 33 ms | hp | frames | snaps |
| --- | ------ | ------ | ------ | ------ | -------------- | -------------- | -- | ------ | ----- |
| 53-1 solo | 16.67 | 17.98 | 18.36 | 19.65 | 0 | 0 | 68 | 685 | 7 |
| 53-2 solo | 16.69 | 17.88 | 18.47 | 51.76 | 3 | 1 | 68 | 684 | 7 |
| 53-3 solo | 16.69 | 18.03 | 18.77 | 49.86 | 2 | 1 | 68 | 684 | 7 |

All three runs: 0 console errors. Solo p95 mean is 17.96 ms (round 52: 18.14,
round 51: 18.22, round 50: 17.96); 3 of 3 runs under 18 ms.

Long frame trace (frames of 25 ms or more):

- 53-1: none.
- 53-2: t = 0.67 s 51.8 ms (Lua heap -76 KB), t = 0.80 s 26.1 ms (+2 KB).
  Nearest snapshot: the first Flare event 485 / 619 ms earlier; flare fired
  545 / 679 ms earlier; no enemy spawn near.
- 53-3: t = 0.60 s 49.9 ms (+2 KB), t = 0.73 s 30.1 ms (+2 KB). Nearest
  snapshot: the first Flare event 417 / 550 ms earlier; flare fired 487 / 620
  ms earlier; no enemy spawn near.

Studio frame breakdown attempt: the MicroProfiler was toggled on in Studio
Play (Ctrl+Alt+F6 on the client; the overlay was confirmed in the Studio
viewport by desktop capture, `v53_mp_probe.png`, since the client screen
capture does not include Studio overlays). With MicroProfiler on, 6 samples
were recorded in the same session: one full wave 1 flare sample (p95 17.98,
max 21.64 ms, 0 frames over 33 ms), one more wave 1 flare sample (p95 18.07,
max 19.28 ms) and 4 empty-scene flare samples (max 18.60 to 19.48 ms). None
reproduced a frame of 33 ms or more, so no timeline spike existed to open and
the cause of the 51.8 and 49.9 ms frames is not named.

What the clean-run trace shows: both long frames land 0.42 to 0.49 s after the
first Flare snapshot (0.49 to 0.55 s after the Flare fire). The client plays
the flare blast sound `FLARE_BLAST_DELAY = 0.4` s after the Flare event in
`TrialController`, which lines up with that window, and 53-2's frame carries a
-76 KB Lua heap drop (one GC step is possible) while 53-3 carries +2 KB.
53-1 ran the same sequence with no long frame, and the MicroProfiler-on
samples did not reproduce it, so the trigger is intermittent and stays
unnamed. The breakdown capture zoom is `v53_mp_after_zoom.png`.

Budget: unchanged. Live counts on the built set: 47 parts at room start, 99
with 4 wave-2 enemies (3 Silt, 1 Loam), 119 with the wave-2 far Loam plus the
4 wave-3 enemies (2 Loam, 2 Silt, Warden included as a scaled Loam), 103 with
the 4 wave-4 enemies, 9 lights, 3 emitters. No new part, light, emitter,
ScreenGui, texture, mesh or sound was added; the Warden is the same 16-part
Loam rig, scaled once at spawn.

## 6. Publish BUILD 53 and live join

- Studio: `build/Place_r53.rbxlx` opened from disk, Test tab, Publish As,
  MERIDIAN card, MERIDIAN row selected, Overwrite. Studio then showed the
  asset permission dialog ("Some assets need permission to load");
  "Grant Permissions and Publish" was clicked, as in round 52. The Studio log
  reads `Go to PublishGrantAssetsPermissions` at 07:44:28.218Z, `Go to
  PublishSuccessful` at 07:44:30.886Z, `PublishToDifferentGame srcPlaceId=0,
  dstPlaceId=72188282576032, dstUniverse=10795591317` at 07:44:30.992Z,
  `Published "MERIDIAN" to Roblox.` at 07:44:31.000Z and `PublishPlaceTime :
  98.1153 sec`. The Manage audience dialog ("MERIDIAN is ready to test!") was
  closed with Done; the Studio window title changed to "MERIDIAN - Roblox
  Studio". No audience setting was changed. As in rounds 50 to 52 the Studio
  log shows `Commit Failure: Publish Assets - HTTP 429` lines from
  VersionHistory after the upload; the place publish itself succeeded.
- Live join: `roblox://placeId=72188282576032` in a fresh RobloxPlayerBeta.
  At 1280 x 901 the hub menu shows `BUILD 53` at the bottom right
  (`v53_live_1280x901_s0.png`, 4x crop `v53_build_1280x901.png`). At
  1920 x 1080 the same stamp reads `BUILD 53` (`v53_live_1920x1080_s0.png`,
  4x crop `v53_build_1920x1080.png`). All four files are in
  `Pictures/RobloxPlaytestScreens`. The player was closed after the check.

## 7. Open items and waiting on Dwij

- p95 was 17.98 / 17.88 / 18.03 ms (mean 17.96; round 52 mean 18.14, round 51
  mean 18.22, round 50 mean 17.96). All three runs were under 18 ms this
  round. The piece 6 gate (three clean solo p95 runs under 18 ms and a real
  4-Bearer run) still needs the real 4-Bearer run, and Studio Play is
  vsync-capped at 60 fps and is not a phone.
- Long frames: 53-2 had one frame of 33 ms or more (51.8 ms at t = 0.67 s)
  and 53-3 one (49.9 ms at t = 0.60 s), both about 0.5 s after the first flare
  and about 0.4 s after its snapshot. The Studio frame breakdown attempt with
  the MicroProfiler on did not reproduce a frame of 33 ms or more (max
  21.64 ms), so the cause is not named. The timing points at the 0.4 s
  delayed flare blast cue and 53-2 had a -76 KB Lua heap drop; 53-1 ran the
  same sequence clean. Closing this needs a phone or MicroProfiler capture
  that catches the frame.
- One client is one Bearer: the far-deck Bearer takes no bite, the +1 flare to
  each standing Bearer in 2 to 4 Bearer rooms, the silent wave clear when the
  break removes a whole wave, a second core cut in the same run, and a core
  cut after 215 s are proven by unit and source tests only. Real 2 to 4
  Bearer runs are not done.
- Frame times and stills are from this PC with the device simulator, not a
  real phone. A real phone check of BUILD 53 is waiting on Dwij.
- Found in the Play proof and fixed in this round: the late clear card raised
  an error because `LateLine` was missing from `TrialData.TrialTwoPatronCall`,
  which also dropped the card's Return button. Fixed, re-proven, 0 console
  errors.
- Not in this round, by plan: piece 6 (proof and close-out: solo and 2 to 4
  Bearer runs, core-cut rate, Patron accept and decline live, Brass Flare
  path, three clean phone p95 runs, handover docs).
