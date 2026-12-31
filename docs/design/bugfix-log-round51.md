# Round 51 bugfix log (BUILD 51)

Trial Two rebuild piece 3 of 6: co-op rooms. Spec:
`docs/design/trial-two-manhwa.md` section 3.9 and build order item 3. Place
file: `build/Place_r51.rbxlx` (1,443,199 bytes; round 50 was 1,434,861; growth
is code). BUILD 50 is at `58543f9`. Trial One play, the hub and the round 47
and 48 combat files are untouched. Trial One's `TrialData.ExtraPerBearer` stays
2 and Trial One wave counts are unchanged.

## 1. Trial Two is a shared room

- `src/server/Services/TrialService.luau`:
  - `findOpenRoom(trialId)` now accepts `trial-one` and `trial-two`. It
    returns the oldest Active room of the same trial with
    `seatCount(room) < TrialData.MaxPlayers` (4). With no open room a new room
    starts, so solo is a room of one, as before.
  - `seatCount(room) = memberCount(room) + room.extraSeats`. `extraSeats` is a
    Studio dev only field (section 4); it is always 0 in live play, so
    `seatCount` equals `memberCount` live. Seat count drives room capacity,
    the pause rule (a room with 2 or more seats never pauses) and the wave
    extras. Room cleanup (`clearSilt`) and the clear team bonus still count
    real Bearers only.
  - `startTrial`: a new Trial Two room resets the deck
    (`resetPlatform(platformSet())`). A Bearer who joins an open Trial Two
    room keeps its deck state: whole or gold span before 150 s, broken deck
    after. `removeTrainSet()` still runs on every Trial Two start.
  - `makeMember`: Trial Two uses `set.spawns[slot + 1]` on the near deck, or
    `set.farSpawns[slot + 1]` when `room.broken` (after 150 s). Slot is the
    first free real seat (`freeSlot(room)`).
- `src/server/TrialSet.luau`: new handles `spawns` (4 CFrames on the near
  deck) and `farSpawns` (4 CFrames on the far deck). `spawn` stays
  (0, 3, 4) = `spawns[1]`; `farSpawn` stays (20, 3, 8) = `farSpawns[1]`.

| Slot | Near deck (`spawns`) | Far deck (`farSpawns`) |
| --- | --- | --- |
| 0 | (0, 3, 4) today's solo spawn | (20, 3, 8) today's far spawn |
| 1 | (-5, 3, 4) | (16, 3, 6) |
| 2 | (5, 3, 4) | (24, 3, 5) |
| 3 | (0, 3, 9) | (18, 3, 14) |

All eight sit inside the deck bounds, clear of bay walls, bench, puddle,
kiosk and gap (`tests/trial/one_support.luau` checks this on the built set).

## 2. Two Silt per wave per extra Bearer (Trial Two only)

- `src/shared/TrialData.luau`:
  - `TrialData.TrialTwo.MaxPlayers = TrialData.MaxPlayers` (4) and
    `TrialData.TrialTwo.ExtraPerBearer = 2` (a new Trial Two field; Trial One's
    `TrialData.ExtraPerBearer` is not touched).
  - Each Trial Two wave gains an `extra` pool, Silt only: wave 1 CarriageFront
    and PlatformLeft; wave 2 CarriageFront, CarriageRear and PlatformLeft;
    wave 3 KioskEnd and FarBack; wave 4 KioskEnd and HallEnd.
  - `TrialData.trialTwoWaveList(wave, bearers)` builds the wave list: the base
    `spawn` entries first (unchanged), then `ExtraPerBearer` times
    `bearers - 1` Silt cycling that wave's pool.
    `TrialData.trialTwoWaveTotal(bearers)` sums the four waves.
  - `TrialService.waveSpawnList` returns `TrialData.trialTwoWaveList(wave,
    seatCount(room))` for `trial-two`. Trial One's base plus pool path is
    unchanged.
- Spawn totals:

| Bearers | W1 | W2 | W3 | W4 | Total | Silt | Loam |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1 (solo) | 3 | 4 | 4 | 4 | 15 | 9 | 6 |
| 2 | 5 | 6 | 6 | 6 | 23 | 17 | 6 |
| 3 | 7 | 8 | 8 | 8 | 31 | 25 | 6 |
| 4 | 9 | 10 | 10 | 10 | 39 | 33 | 6 |

- The alive cap stays 8 (`TrialData.Silt.Cap`, `TrialLogic.spawnAllowed`), so
  extra enemies wait in `room.pending`. In Studio Play a 4-Bearer wave 1
  spawned 8 with 1 pending (`w1=8+1/9`), wave 2 to 4 spawned 8 with 2 pending.
- No new light, emitter, ScreenGui, texture, mesh or sound. No cap bump: trial
  arena 167 of 170 with 10 Silt, 47 static parts, 3 emitters (check.sh row and
  live Play). Live Play part counts on the built set: 47 parts at room start,
  111 with 5 enemies, 151 with 8 enemies (2 Loam 32 + 6 Silt 72 + 47); worst
  wave budget stays 191. Nothing per frame was added.

## 3. Late join rule

- `src/shared/TrialLogic.luau`: `earnsClear(joinedAtElapsed, clockSeconds)`
  returns `joinedAtElapsed <= clockSeconds * 0.25`. Trial Two 270 s gives 67.5 s;
  Trial One 90 s gives 22.5 s, the same as today. `TrialService.clearRoom` uses
  it (the inline comparison is gone).
- A Bearer who joins after 67.5 s pays 0: reward 0, no clear count, no Trial
  Two clear record, and the card reads `+0 MARKS  (joined late, no purse)`
  (existing `ClearGainLate`).
- A Bearer who joins after 150 s lands on the far deck (`farSpawns`), because
  the room is broken. Before 150 s the join takes the near `spawns`.

## 4. How 2, 3 and 4 Bearers were tested in Studio Play

One Studio Play client is one Bearer. There is no second avatar, no second
input and no second health pool. So the room size was simulated with three
Studio-only dev hooks (all behind `DevHook.enabled()`, off in live play):

- `dev("seats", N)` -> `TrialService._devSeats`: sets
  `room.extraSeats = N - 1` (simulated allies), N from 1 to 4. Simulated seats
  count for room capacity, the pause rule and the two Silt per extra Bearer
  per wave. They have no avatar, no input and no health.
- `dev("room")` -> `TrialService._devRoom`: read-only print of the room: seats,
  extra seats, real members, wave, elapsed, broken, slot, join time, root
  position and per wave `spawned+pending/plan`.
- `dev("rejoin")` -> `TrialService._devRejoin`: re-enters the caller's open
  Trial Two room through the real join path (`startTrial` -> `findOpenRoom` ->
  `makeMember` -> spawn pick -> `joinedAtElapsed`), like a late joiner does.
  It needs `seats 2` first so the room does not empty while the caller is out.

To let the caller leave without closing the room, `clearSilt` now checks
`seatCount(room) > 0` (equal to `memberCount` live, since `extraSeats` is 0).
This is a stand-in, not four accounts: it proves the room size feeds the wave
spawns, the join path, the spawn CFrames and the clear pay. It does not prove
four avatars moving, fighting or replicating.

Studio Play run on `build/Place_r51.rbxlx`, Small phone 568x320 (viewport
568 x 378), dev flag, grant `{ hub = true, clearTrialOne = true, marks = 780,
clearCount = 1 }`, dev menu, CONTINUE to Trial Two. Console: 0 error lines in
141.

| Step | Result |
| --- | --- |
| Solo room start | `seats=1 extra=0 members=1 wave=0 elapsed=1 broken=false slot=0`; plan `w1=0+0/3 w2=0+0/4 w3=0+0/4 w4=0+0/4`; 47 parts, 9 lights, 3 emitters |
| Solo waves 1 to 4 (`dev wave`) | `w1=3+0/3 w2=4+0/4 w3=4+0/4 w4=4+0/4` = 15. Still `v51_phone_solo_clear.png`: `+240 MARKS  (200 purse + 40 team bonus)`, marks capped 780 -> 999 |
| New room (dev menu, CONTINUE) | Deck reset: EvenSpan T 0.00, CanCollide true; 47 parts |
| Early rejoin before 150 s | `seats 2`, wave 1 (elapsed 20): `rejoin` -> `same=true slot=0 joined=20 broken=false spawn=0.0,3.0,4.0`; root at (0.0, 3.2, 4.0) on the near deck |
| 2 Bearer room | `seats=2 extra=1`: `w1=5+0/5 w2=6+0/6 w3=6+0/6 w4=6+0/6` = 23 |
| 3 Bearer room | `seats=3 extra=2`: `w1=7+0/7 w2=8+0/8 w3=8+0/8 w4=8+0/8` = 31 |
| 4 Bearer room | `seats=4 extra=3`: `w1=8+1/9 w2=8+2/10 w3=8+2/10 w4=8+2/10` = 39 |
| 4 Bearer wave 4 still | 8 enemies alive (2 Loam, 6 Silt), 151 parts, 9 lights, 3 emitters; `v51_phone_coop4_wave4.png`: timer 0:54, HP 100, WAVE 4/4, CLOSE CALL banner, one Bearer on the far deck, 8 enemies |
| Late join after 150 s | `seats 2`, wave 3: `broken=true elapsed=150`; `rejoin` -> `same=true slot=0 joined=150 broken=true spawn=20.0,3.0,8.0`; root at (20.0, 3.2, 8.0) on the far deck; `v51_phone_t2_late_join.png`: timer 1:58, HP 91, WAVE 3/4 |
| Late join clear | `+0 MARKS  (joined late, no purse)`, marks stay 999; `v51_phone_t2_late_clear.png` |

Stills at 568 x 320 are crops (origin 4, 82) of the 587 x 411 Studio capture;
the raw captures are saved as `v51_raw_*.png` in
`Pictures/RobloxPlaytestScreens`. Studio Play runs on this PC with a simulated
touch screen and device size; it is not a real phone. A still of two or more
Bearers on screen could not be taken: the simulated seats have no avatar, so
every still shows the one real Bearer, and the room size is shown by the HUD,
the enemy count and the `dev room` values above.

## 5. Phone frame time

Method: Studio Play, Small phone 568x320, viewport 568 x 378, 12 s
RenderStepped sample. Every frame script runs `taskkill` on RobloxPlayerBeta
first, so no leftover live join player draws on the PC during the runs.
Runs 51-1 to 51-3 are the usual solo baseline (Trial One wave 1, flares at
0.11 to 0.12 / 2.92 / 5.92 s, 4 enemies alive and on screen). Run 51-4B is
the four Bearer room (Trial Two, `seats 4`, wave 4 on the far deck: 8 enemies
alive and all 8 on screen, 151 parts; the Bearer placed at (24, 3, 10);
flares at 0.10 / 2.90 / 5.90 s).

| Run | avg ms | p95 ms | p99 ms | max ms | > 20 ms | > 33 ms | hp | frames | enemies |
| --- | ------ | ------ | ------ | ------ | ------- | ------- | -- | ------ | ------- |
| 51-1 solo | 16.67 | 18.48 | 19.20 | 20.84 | 2 | 0 | 68 | 685 | 4 / 4 on screen |
| 51-2 solo | 16.69 | 18.28 | 20.06 | 53.63 | 7 | 1 | 68 | 684 | 4 / 4 on screen |
| 51-3 solo | 16.69 | 17.91 | 18.53 | 52.31 | 3 | 1 | 59 | 685 | 4 / 4 on screen |
| 51-4B four Bearer | 16.67 | 18.11 | 18.74 | 21.13 | 1 | 0 | 77 | 685 | 8 / 8 on screen |

All four runs: 0 console errors (128 to 131 line logs).

p95 reached 18 ms or more in 2 of 3 solo runs and in the four Bearer run:
solo p95 18.48 / 18.28 / 17.91 ms, mean 18.22 ms (round 50 mean 17.96, round
49 mean 18.28). The four Bearer run read 18.11 ms, lower than the solo mean
on the same build even with 8 enemies alive and on screen, so the co-op load
itself did not move p95 up. No per-frame work was added in this round and
Trial One's wave path did not change. Because the extra Silt did not add a
measurable cost, Trial Two's `ExtraPerBearer` stays 2 and the totals stay 15,
23, 31, 39; the spec's fallback (1 per extra Bearer, totals 15, 19, 23, 27)
was not applied. If Dwij reads the gate as any run at 18 ms or more, that
fallback is a one line change to `TrialData.TrialTwo.ExtraPerBearer`.

## 6. Publish BUILD 51 and live join

- Studio: `build/Place_r51.rbxlx` opened from disk, Test tab, Publish As,
  MERIDIAN card, MERIDIAN row, Overwrite. The Studio log reads
  `Go to PublishSuccessful`, `PublishToDifferentGame srcPlaceId=0,
  dstPlaceId=72188282576032, dstUniverse=10795591317`,
  `Published "MERIDIAN" to Roblox.`, `PublishPlaceTime : 33.3958 sec` at
  06:03:17Z. The Manage audience dialog ("MERIDIAN is ready to test!") was
  closed with Done; the Studio window title changed to "MERIDIAN - Roblox
  Studio". No audience setting was changed. As in round 50 the Studio log
  shows `Commit Failure: Publish Assets - HTTP 429` lines from VersionHistory
  after the upload; the place publish itself succeeded.
- Live join: `roblox://placeId=72188282576032` in a fresh RobloxPlayerBeta.
  At 1280 x 901 the hub menu shows `BUILD 51` at the bottom right
  (`v51_live_1280x901_s0.png`). At 1920 x 1080 the same stamp reads `BUILD 51`
  (`v51_live_1920x1080_s0.png`, 4x crop `v51_build_1920x1080.png`). Both
  files are in `Pictures/RobloxPlaytestScreens`. The player was closed after
  the check.

## 7. Open items and waiting on Dwij

- p95 reached 18 ms or more in 3 of 4 runs: solo 18.48 / 18.28 / 17.91 ms
  (mean 18.22), four Bearer 18.11 ms. The numbers are reported as measured.
  Trial Two's `ExtraPerBearer` stays 2, so the totals stay 15, 23, 31, 39;
  the spec fallback (1 per extra Bearer) was not applied because the co-op
  run was not slower than the solo runs on the same build. Say if you want
  the fallback.
- The 2, 3 and 4 Bearer proof used Studio-only simulated seats (no other
  avatars) on one Play client, and the late join used the Studio-only
  `rejoin` hook through the real join path. Four real accounts on the live
  server, and a still with more than one Bearer on screen, are still open.
- Studio Play stills and frame times are from this PC with the device
  simulator, not a real phone. A real phone check of BUILD 51 is waiting on
  Dwij.
- Not in this round, by plan: no Even Span rule, no break bite, no Warden,
  no enemy side clamp between 85 and 150 s, no core cut (pieces 4 and 5).
- The late join clear card still shows the Trial Two Patron Call, as it did
  in round 46; accepting it would pay the Patron bonus. Not changed here.
