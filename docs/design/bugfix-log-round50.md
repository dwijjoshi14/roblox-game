# Round 50 bugfix log (BUILD 50)

Trial Two rebuild piece 2 of 6: deck split and break staging. Spec:
`docs/design/trial-two-manhwa.md`, sections 3.4, 3.6, 3.7 and build order
item 2. Place file: `build/Place_r50.rbxlx` (1,434,861 bytes; round 49 was
1,426,271; growth is code). BUILD 49 is at `c6d878e`. Trial One, the hub and
the round 47/48 combat files are untouched apart from the build stamp and the
Trial Two bounds fix below.

## 1. Deck split

`src/server/TrialSet.luau`, the Trial Two platform set:

| Part | Size (x, y, z) | Center | Covers | Notes |
| --- | --- | --- | --- | --- |
| `NearFloor` | 41, 2, 26 | (-11.5, -1, 6) | x -32..9, z -7..19 | top y 0, `concrete_wet`, Reflectance 0.38 |
| `NearStripe` | 41, 0.08, 0.9 | (-11.5, 0.04, -6.3) | x -32..9 | rust |
| `NearEdge` | 41, 2.6, 0.6 | (-11.5, -1.3, -7.28) | x -32..9 | Concrete, drop face |
| Gap | none | x 9..13 | 4 x 26 | trench only below |
| `EvenSpan` | 4, 0.2, 26 | (11, -0.1, 6) | x 9..13, z -7..19 | top flush at y 0, anchored |
| `FarFloor` | 19, 2, 26 | (22.5, -1, 6) | x 13..32, z -7..19 | top y 0, `concrete_wet`, Reflectance 0.38 |
| `FarStripe` | 19, 0.08, 0.9 | (22.5, 0.04, -6.3) | x 13..32 | rust |
| `FarEdge` | 19, 2.6, 0.6 | (22.5, -1.3, -7.28) | x 13..32 | Concrete, drop face |

- `PlatformFloor`, `PlatformStripe`, `PlatformEdge` (64 long) are replaced by
  the near and far halves: +3 parts. `EvenSpan` is +1 part. Static set 43 to
  47. The bay, kiosk, lamps, roof, pillars, track trench and signage are
  unchanged.
- `EvenSpan` phases. 0 to 85 s: deck look, dark SmoothPlastic rgb 20, 23, 29
  (the floor colour), Reflectance 0.38, Transparency 0, CanCollide true, so
  the deck reads whole and Bearers cannot fall through the gap. 85 to 150 s:
  the server sets it to gold Neon rgb 255, 200, 87, Reflectance 0, CanCollide
  true: the gap is open and the span is the lit bridge. At 150 s: CanCollide
  false on `EvenSpan` and the three near parts, and the client fades all four
  to Transparency 1 over 0.4 s. `EvenSpan` uses no texture; `NearFloor` and
  `FarFloor` reuse the existing `concrete_wet` texture id.
- New data points on `TrialSet.Handles.points`: `SpanEdge` (14.5, 0, -4),
  `KioskEnd` (27, 0, 13), `HallEnd` (28, 0, 6), `FarBack` (22, 0, 16).
  `CarriageFront`, `CarriageRear`, `PlatformLeft` and `PlatformRight` keep
  their values.
- New handles: `evenSpan`, `nearParts = { NearFloor, NearStripe, NearEdge,
  EvenSpan }`, `farSpawn = CFrame.new(20, 3, 8)`, `bounds` (whole platform
  before the break: x -32..32, z -13..19, floorY 0, ceilY 16) and `farBounds`
  (far deck only: x 13..32, z -7..19, floorY 0, ceilY 16).

`src/shared/TrialData.luau`, `TrialData.TrialTwo`:

- `Gap = { OpenAt = 85, BreakAt = 150, FadeSeconds = 0.4 }`.
- Wave 3 (150 s): Silt @ KioskEnd, Loam @ SpanEdge, Silt @ FarBack, Loam @
  HallEnd. Wave 4 (215 s): Silt @ KioskEnd, Loam @ SpanEdge, Silt @ HallEnd,
  Loam @ FarBack. Waves 1 and 2 keep their near deck and bay points. Kinds
  still 9 Silt and 6 Loam over four waves.
- `Budget`: `ArenaParts` 41 -> 47, `FullWaveParts` 187 -> 191.
  `ArenaLights` 7, `ArenaEmitters` 3 and `LoamParts` 16 are unchanged.

## 2. Break staging (TrialService and TrialEffects)

`src/server/Services/TrialService.luau`:

- `Room` gains `gapOpen` and `broken` flags, both false at room create.
- 85 s, once, in `activeTick` before the wave starts: `EvenSpan` turns gold
  Neon and stays collidable (`room.gapOpen = true`).
- 150 s, once, before the wave starts (`breakDeck`): every Bearer gets
  `member.spawn = farSpawn`; a Bearer whose root x is below 13 (near deck, gap
  or bay) is moved to the far spawn before collision drops; the four near
  parts get CanCollide false; every enemy with x below 13 is removed with no
  kill burst (`removeEnemyAt(room, i, false)`); pending spawns for earlier
  waves are cleared and any wave with spawns already sent and no enemy alive
  is marked cleared quietly, so no wave-clear line plays. Wave 3 then starts
  on the same tick on the far points. Nothing runs per frame after this tick.
- No bite damage, no Warden flag, no Even Span rule, no enemy side clamp in
  this piece (pieces 4 and 5). A Bearer who falls below y -12 still fails
  through the existing check.
- `startTrial` puts the deck back to its whole state on every Trial Two start
  (`resetPlatform`): near parts Transparency 0, CanCollide true; `EvenSpan`
  deck colour, SmoothPlastic, Reflectance 0.38. `makeMember` uses `farSpawn`
  for a Trial Two member when the room is already broken.

`src/client/Trial/TrialEffects.luau`:

- Caches `NearFloor`, `NearStripe`, `NearEdge`, `EvenSpan` from `TrialTwoSet`.
- When the snapshot clock has Trial Two Active with elapsed 150 s or more,
  `breakDeck()` runs once: one `Ease.tween(part, 0.4, { Transparency = 1 },
  "quad", "out")` per part (4 tweens created once; `Ease.tween` is the repo's
  only tween entry point). Nothing is added to the per-frame path.
- A new run (clock back under 150 s), a trial switch and `stop` cancel the
  tweens and clear the flag; the near parts are set back to Transparency 0.
- No new light, emitter, ScreenGui, texture, mesh or sound. All parts stay
  anchored; only CanCollide and Transparency change.

## 3. Round 49 bug: Trial Two had no bounds table

- Cause: `TrialSet.Handles` had no `bounds` (TrialTrain had one).
  `TrialService.clearRun` read `setFor(room.trialId).bounds` and passed it to
  `TrialLogic.boundsRoom`, which indexes `bounds.minX` and `bounds.minZ`. On
  Trial Two the first hit knockback or dodge raised
  `attempt to index nil with 'minX'` / `'minZ'` inside `activeTick`.
- Fix: `TrialSet.Handles` now carries `bounds` (whole platform before the
  break: x -32..32, z -13..19) and `farBounds` (far deck after: x 13..32,
  z -7..19). `TrialService` adds `roomBounds(room)`: Trial Two returns
  `farBounds` when `room.broken`, otherwise `bounds`; Trial One returns the
  train bounds as before. `clearRun` uses `roomBounds(room)`.
- Live check in Studio Play: a wave 2 hit knocked the Bearer from (3.0, 3.0,
  6.0) to (1.3, 3.2, 11.6) at the 1:30 still, and hit knockback pushed the
  Bearer after the 2:40 snap (24.0, 3.0, 10.0 -> 21.5, 3.2, 8.4): no tick
  error in the console (0 error lines in 134-line console logs).
- Regression tests that would have caught it:
  - `tests/trial/one_support.luau`: "Trial Two carries a bounds table for
    knockback and dodge" checks `handles.bounds` exists with the exact
    numbers; "Trial Two bounds let a dodge or push clear from spawn on all
    four sides" calls `TrialLogic.boundsRoom` on the built handles; "far
    bounds clamp to the far deck after the break" and "far spawn sits on the
    far deck inside far bounds" cover `farBounds` and `farSpawn`. On round
    49 code the first check fails (`handles.bounds == nil`).
  - `tests/trial.spec.luau`: "Trial Two knockback and dodge clamp to room
    bounds, not a missing table" checks `TrialService` uses
    `local bounds = roomBounds(room)` and no longer `setFor(room.trialId).bounds`.

## 4. Budget and numbers: target vs measured

| Number | Target | Measured |
| --- | --- | --- |
| Trial Two static parts | 47 | 47 (`TrialSet` handles; live Studio Play count 47 parts base, 87/99/103 with 3/4/4 enemies) |
| Trial arena with 10 Silt | 167 of 170 cap | 167 (perf spec row, cap not raised; was 163) |
| Worst wave 6 Loam + 4 Silt | 191 | 191 (`Budget.FullWaveParts`; `one_support` 47 + 96 + 48) |
| Lights | 7 budget, no new | `Budget.ArenaLights` 7 unchanged; measured arena lights 9 (7 permanent + bay window + flare), same as round 49 |
| Emitters | 3, no new | 3 (perf spec and live Play) |
| New light, emitter, ScreenGui, texture, mesh, sound | none | none |
| Per-frame work after 150 s | none | none: one server tick of part writes; 4 client tweens created once |
| Unanchored physics | none | none: all parts anchored, only CanCollide and Transparency change |
| Cap bump | none | none (170 trial arena, 450 scene, 12 lights, 8 emitters unchanged) |

Tests: `tests/trial/one_support.luau` (counts, geometry, points, nearParts,
bounds/farBounds/farSpawn, 47/167/191/3), `tests/trial.spec.luau` (Gap
constants, wave 3/4 far points, waves 1/2 unchanged, budget fields, server
staging source checks, client tween source check), `tests/performance.spec.luau`
comment updated (167 of 170). `stylua --check src tests` clean, `bash
scripts/check.sh` exit 0, ALL CHECKS PASSED; trial arena row 167 parts, 9
lights, 3 emitters, all scenes within budget.

## 5. Studio Play stills at 568 x 320

Method: Studio Play on this PC with the Studio device simulator set to
"Small phone 568x320" from the Play client (`StudioDeviceSimulatorService`:
`SetDeviceAsync`). The HUD root is 568 x 320; the camera viewport is 568 x
378; MCP `screen_capture` returns 587 x 411. The 568 x 320 stills are crops
of the capture at origin (4, 82); the raw captures are saved as
`v50_raw_*.png`. Not composed; every still is from the live Play client.

Where Studio Play is not a real phone, plainly: it runs on the PC GPU and
CPU inside Roblox Studio, with a simulated touch HUD and simulated device
screen size. It is vsync-capped at 60 fps, has no phone thermal limit, no
phone memory limit, no real touch digitizer, and no cellular or Wi-Fi
network. It is good for layout, copy, world state and part counts; it is not
proof of phone frame time.

| Still | Beat | What it shows (probe values from the same run) |
| --- | --- | --- |
| `v50_phone_0m30.png` | 0:30, deck before the gap | Timer 4:00, HP 100, WAVE 1/4. Bearer at (5.0, 3.0, 7.0) on the near deck near the gap. `EvenSpan` T 0.00, CanCollide true, SmoothPlastic rgb 0.08, 0.09, 0.11 (deck look, deck whole). Near parts T 0.00, CanCollide true. 3 wave 1 enemies alive. |
| `v50_phone_1m30.png` | 1:30, open gap | Timer 3:00, HP 100, WAVE 2/4. `EvenSpan` T 0.00, CanCollide true, Neon rgb 1.00, 0.78, 0.34 (gold bridge). Near parts T 0.00, CanCollide true. 4 wave 2 enemies alive. |
| `v50_phone_2m30_break.png` | 2:30, break beat | Timer 2:00, HP 100, WAVE 3/4 banner: "Wave 3. The Warden wears the brow. Cut the core." Before the jump the Bearer stood at (5.0, 3.0, 7.0) on the near deck; after the tick the root was at the far spawn (20.0, 3.2, 8.0) with no input. Server: NearFloor, NearStripe, NearEdge, EvenSpan CanCollide false. Client: all four Transparency 1.00; FarFloor 0.00, CanCollide true. Wave 3 spawned on the far points (4 enemies). |
| `v50_phone_2m40.png` | 2:40, broken deck, far deck in use | Timer 1:50, HP 100, WAVE 3/4. Bearer at (24.0, 3.0, 10.0) on the far deck; wave 3 Loam and Silt at (26.5, 10.0) and (24.7, 9.5) mid-approach. Near parts stay faded (client T 1.00, CanCollide false). |
| `v50_phone_4m20.png` | 4:20, far deck in use | Timer 0:10, HP 100, WAVE 4/4. Bearer at (24.0, 3.0, 10.0); wave 4 Loam and Silt at (26.4, 10.0) and (26.2, 10.0). Near parts stay faded; FarFloor solid. |

Test-only interventions for the stills: the dev hook jumped to wave 2
(elapsed 85 s), wave 3 (150 s) and wave 4 (215 s) so the beats could be
reached in one Play session; the Bearer was placed by server `PivotTo` for
framing and parked at (30.9, 3, 10) between beats; the 2:40 and 4:20 stills
set the client camera to Scriptable (`CFrame.lookAt` from (33.5, 9, 16.5) to
(19, 0.5, 6); `TrialCamera` skips Scriptable cameras). No game code changed
for this. Console in the still runs: 0 error lines.

## 6. Phone p95 runs (Studio Play, Small phone 568 x 320)

Method: same as round 49. Three fresh Play sessions, Trial One wave 1 with
flares, 12 s RenderStepped sample at viewport 568 x 378 (device simulator
"Small phone 568x320"):

| Run | avg ms | p95 ms | p99 ms | max ms | frames > 20 ms | frames > 33 ms | hp | frames |
| --- | ------ | ------ | ------ | ------ | -------------- | -------------- | -- | ------ |
| 50-1 | 16.69 | 17.95 | 18.60 | 48.80 | 2 | 1 | 59 | 684 |
| 50-2 | 16.69 | 18.08 | 18.96 | 32.73 | 4 | 0 | 68 | 684 |
| 50-3 | 16.66 | 17.86 | 19.45 | 29.47 | 4 | 0 | 68 | 686 |

All three clean runs: 4 enemies alive and on screen at the end, flares fired
at 0.10 to 0.12 / 2.91 to 2.92 / 5.90 to 5.92 s, hp 59 / 68 / 68, 0 console
errors (128-line console logs). p95 mean is 17.96 ms against 18.28 ms in
round 49 (0.32 ms lower). The target p95 under 18 ms was met in 2 of 3 runs
(17.95, 17.86); one run was 18.08 ms, 0.08 ms over. p99 mean is 19.00 ms
against 19.15 ms; average 16.68 ms against 16.68 ms; frames over 20 ms 2 / 4
/ 4 against 0 / 2 / 3; frames over 33 ms 1 / 0 / 0 against 0 / 1 / 1 (one
48.80 ms outlier, not traced). Round 50 adds no per-frame work to Trial One
and no parts to Trial One, and the mean is below both 18 ms and round 49, so
this is not a stop condition; the piece 6 gate (three clean p95 runs under
18 ms) is not met in this round (2 of 3).

Two earlier runs in this round (p95 36.41 and 37.09 ms, average 18.90 and
18.59) were discarded: a leftover RobloxPlayerBeta from the round 49 live
join was still rendering the live game on the same PC. After it was closed,
the three runs above were recorded fresh, with no other Roblox player
process running.

Studio Play is vsync-capped at 60 fps on this PC and is not a phone: these
numbers say how the build runs in Studio Play here, not how it runs on a
phone.

## 7. Publish BUILD 50 and live join

- Studio: `build/Place_r50.rbxlx` opened from disk, Test tab, Publish As,
  MERIDIAN card, MERIDIAN row, Overwrite. The Studio log reads
  `PublishToDifferentGame srcPlaceId=0, dstPlaceId=72188282576032,
  dstUniverse=10795591317`, `Published "MERIDIAN" to Roblox.`, and
  `PublishPlaceTime : 36.4920 sec` at 05:30:52Z. The Manage audience dialog
  ("MERIDIAN is ready to test! Only available to you and your
  collaborators.") was closed with Done; the Studio window title changed to
  "MERIDIAN - Roblox Studio". No audience setting was changed.
- Right after the place upload the Studio log shows a burst of
  `Commit Failure: Publish Assets - HTTP 429 (Too Many Requests)` from
  VersionHistory. The place publish itself succeeded (log lines above and the
  live join below); the 429 lines are about asset history, not the place.
- Live join: `roblox://placeId=72188282576032` in a fresh RobloxPlayerBeta.
  At 1280 x 901 the hub menu shows `BUILD 50` at the bottom right
  (`v50_live_1280x901_s0.png`). At 1920 x 1080 the same stamp reads `BUILD 50`
  (`v50_live_1920x1080_s0.png`, 4x crop `v50_build_1920x1080.png`). Both
  files are in `Pictures/RobloxPlaytestScreens`. The player was closed after
  the check.

## 8. Open items and waiting on Dwij

- p95 under 18 ms: met in 2 of 3 clean runs (mean 17.96 ms, under the 18 ms
  target and 0.32 ms below round 49). Piece 6's gate asks for three clean
  runs under 18 ms; that is still open.
- Studio Play stills and p95 numbers are from Studio Play with the device
  simulator on this PC, not from a phone. A real phone check of BUILD 50
  (deck look, gold span at 1:25, break at 2:30, far deck waves) is waiting on
  Dwij.
- Not in this round, by plan: no bite damage, no Warden, no Even Span rule,
  no enemy side clamp in the 85 to 150 s window, and no change to Trial One,
  the hub or the round 47/48 combat files.
- If a later Studio session stalls in Play at a 1 x 1 viewport, Studio needs
  a sign-in from Dwij; nothing in this round needs it.
