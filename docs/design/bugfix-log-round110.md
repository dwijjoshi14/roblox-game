# Round 110 bugfix log (BUILD 110): ARC-02 per-room sets

After round 109 (ARC-01 split). Place `build/Place_r110.rbxlx`. `scripts/check.sh` exit 0 (ALL CHECKS PASSED). BUILD stamp = 110, pinned in `tests/trial.spec.luau`.

## 1. Files created

- `src/shared/TrialRoomSites.luau`: one source for room placement. Hub stays at origin `{0, 0, 0}`. Room slots are fixed: slot 1 `{-6000, 0, 0}`, slot 2 `{6000, 0, 0}`, `SiteDistance = 12000`, `MAX_ROOMS = 2`. `folderName(roomId)` returns `TrialRoom_<roomId>`. Helpers return origin CFrames and positions.
- `src/server/Trial/SetPool.luau`: per-room set owner. `acquire(roomId, trialId)` picks the first free slot, builds `TrialTrain`, `TrialSet` or `TrialLampFloor` at the slot origin inside `TrialRoom_<roomId>`, and returns the entry. `release(roomId)` runs `TrialTwoRun.deactivate` for a Trial Two set, destroys the folder and frees the slot. A third acquire returns nil. `SetPool.install(S)` publishes `acquireSet`, `releaseSet`, `hasFreeSetSlot`, `latestSet`, `setFor`; the router requires the module once.

## 2. Server changes

- `TrialTrain.luau`, `TrialSet.luau`, `TrialLampFloor.luau`: `build(origin: CFrame?, folderName: string?)` keeps old defaults for tests, transforms every BasePart and every handle coordinate (spawns, points, kiosk, spots, doors, wick ring centres, gates, ash home, bounds) by the site, adds `origin` to Handles and sets folder attributes `RoomOriginX/Y/Z`. Counts stay the same.
- `TrialTwoRun.luau`: handle map keyed by set folder, all panel, fire, melt and FX anchor coordinates offset by the set origin. `isFxOn` and `counts` take an optional set.
- `Rooms.luau`: room fields `origin`, `folderName`, `ready`. `createRoom` acquires a set; third room refused with `FlowService.openMenu` and `TextData.Trial.Lines.Busy` ("Every room is live. Wait for one to clear."). New `landMember` waits for character and room parts, calls `RequestStreamAroundAsync` when `StreamingEnabled`, pivots to the room spawn, retries and checks the root is inside the room bounds. `runTick` waits for `room.ready` before ticking. `returnToPlatform`, `clearSilt`, `failMember`, disconnect and dev rerun paths release the room set.
- `EnemyBrain.luau`, `Waves.luau`, `Snapshot.luau`, `Patrons.luau`, `Combat.luau`, `DevCommands.luau`: all trial logic uses `setFor(room)` and room-local coordinates for clamps, fire checks, Trial Three bounds and Cold, Trial Two door lane and deck staging, Even Span inside test and flare centre, hearth bars, nearest lit post, dev readouts. `Snapshot.send` adds `roomId = room.id` to the snapshot. `TextData.Trial.Lines.Busy` added (42 chars).

## 3. Client changes

- `TrialController.luau`: tracks `currentRoomId` from snapshots (restarts the session when trial or room changes), finds set parts by `TrialRoomSites.folderName(currentRoomId)`, passes room id to effects, ride and enemy animation. `TrialStart` message only writes to an existing HUD view.
- `TrialEffects.luau`: folder lookup by active room id, `setActiveTrial(trialId, roomId?)`, `setClock(..., roomId?)`, event and flare room id; `FillAnchor` and break dust positions use folder origin attributes.
- `TrialEnemyAnim.luau`, `TrialRide.luau`: folder lookup by active room id; ride sway attachments offset by folder origin; set connections and decor clean up on stop or room change.

## 4. Specs and check

- `tests/split.spec.luau` and `tests/source_files.luau` include `SetPool`.
- `tests/trial.spec.luau` and `tests/trial/one_support.luau` source pins updated for the pool, room-local coordinates and room id lookups; BuildInfo pin is 110.
- `tests/performance.spec.luau` adds ARC-02 checks through the perf mock and SetPool: two live rooms at fixed sites `-6000` and `+6000` (`distance=12000`), a third room refused, per-set ceilings kept (room 1 Trial One 102 parts / 8 lights / 3 emitters, room 2 Trial Two 50 / 12 / 3, room 3 Trial Three 58 / 6 / 2; beams 0), no part outside its own site area, release removes only its folder, freed slot reused, and workspace instance count before 3836 and after 3836. Existing rows unchanged (arena with 10 Silt 170 / 12 / 3, trial train with 8 Loam 230 / 8 / 3).
- `scripts/check.sh` exit 0 (ALL CHECKS PASSED): StyLua, selene (0 errors, 0 warnings), luau-lsp analyze, all Lune specs including split spec, Rojo build and performance budget spec.

## 5. Proof

- Studio playtest on `Place_r110.rbxlx`: Play reached the menu in 127.3 s, dev flag on, clicked `ENTER THE LINE`; Trial One opened in 0.1 s with `timer=1:30`, HUD read `MARKS` and `TRIAL ONE: NEXT STOP`, server dev room read `seats=1 ... root=-6011.2,0.0`, workspace had only `TrialRoom_2` (465 descendants), client and server root both landed at `-6011.2, 3.2, 0.0`. No script errors beyond the expected local DataStore memory fallback line.
- `build/Place_r110.rbxlx` published as BUILD 110 to MERIDIAN; `persistedToCloud` true; placeId 72188282576032, universe 10795591317. Live join reads BUILD 110 at 1280x901 and 1920x1080 (`~/Pictures/v110_stamp_both_sizes.png`).
- Two-room concurrency and full destroy proof is in the performance spec with the real builders and SetPool under the mock runtime; Studio solo play cannot open two real player clients.

## Weakest thing a player would notice

When two rooms are already live, a third player is sent back to the menu with "Every room is live. Wait for one to clear." instead of getting a trial place.

## Item to check in a real two-player test

A real two-client live session was not run in this round; the two-room proof uses the server SetPool and builders under the mock runtime. Check two live players entering at once and each returning to the hub with its folder gone.
