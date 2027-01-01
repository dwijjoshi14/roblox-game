# Round 112 bugfix log (BUILD 112): SEC-01 server movement check

After round 111 (DAT-01). Place `build/Place_r112.rbxlx`. `scripts/check.sh` exit 0 (ALL CHECKS PASSED). BUILD stamp = 112, pinned in `tests/trial.spec.luau`.

## 1. What the server checks

- New `src/server/Trial/MoveCheck.luau`. `Rooms.runTick` calls `MoveCheck.checkRoom(room)` once per tick before `activeTick`, only for active, unpaused, ready rooms. It loops `room.members` directly and never walks the server player list.
- Each ready member is compared on flat X/Z displacement with the last accepted point. Vertical movement is ignored so normal jumps stay legal; the existing room bounds still catch leaving vertically.
- State budgets from the trial rules: walk/run = `Anim.Player.Run.Speed` (24 studs/s); dodge = walk + `Dodge.Distance / Dodge.Duration` (33.33 studs/s); knockback = walk + `Knockback.Cap / Knockback.Duration` (28.57 studs/s), with the knockback allowance floored at `Knockback.Cap + Pad` (4.25 studs) for short ticks. Allowance adds `Tolerance` 1.15 and `Pad` 0.25 studs, and the elapsed time is clamped to 0.5 s.
- Grace: dodge `Duration + 0.5` = 0.74 s; knockback `Duration + 0.4` = 0.54 s; server teleport/entry 1.0 s. Dodge and knockback mark the grace in `Combat.handleDodge` and `Combat.damageBearer`.
- Server moves are never flagged: `MoveCheck.forgive` resets the accepted point to the new position and opens the teleport grace. `forgiveMove` is called by `teleportToSpawn`, room landing and entry, respawn in `TrialService.onCharacterAdded`, and every server teleport path that uses `teleportToSpawn` (bounds reset, hub return, Trial Two break). A changed root instance reseeds instead of counting a false move.
- A violation snaps the root back to the last accepted X/Y/Z with its rotation kept and zeroes `AssemblyLinearVelocity`, then counts it. Three violations within `ViolationWindow` 2.0 s block swings and dodges for `BlockSeconds` 3.0 s and log one line: `[MoveCheck] blocked player=<name> distance=<%.2f> state=<state>`. No player is ever kicked.
- `Combat.handleSwing` and `Combat.handleDodge` return early while blocked. The Trial fields live on the Trial table (`moveReady`, `moveSeeded`, `moveRoot`, `moveX/Y/Z`, `moveAt`, `moveGraceUntil`, `moveGraceState`, `moveViolations`, `moveFirstAt`, `moveBlockedUntil`, `moveLastDistance`, `moveLastState`); `moveReady` stays false until landing completes. No parts, lights or emitters were added.

## 2. Cost

- Studio server benchmark of `MoveCheck.checkRoom` with a fake 4-member room and a fake root Part: 2,000 warmup checks, then 50,000 room checks (200,000 member checks) in 0.172289 s.
- Measured cost: **3.446 µs per 4-player room tick** and **0.861 µs per player per tick**. The legal path allocates no tables and creates no parts.

## 3. Spec and check

- New `tests/movecheck.spec.luau` loads the real `MoveCheck` under `tools/perf/mock.luau` and checks: budgets from the shared trial rules, a legal run step, an illegal 6.5-stud tick snapping back and counting, a legal full 8-stud dodge across its grace window, a legal knockback at the cap, a server teleport across room sites that is never flagged, and three violations in the window blocking swings/dodges with exactly one log line. It also checks the server wiring (`Rooms`, `Combat`, `TrialService`, `handleSwing`/`handleDodge` gates) and that only room members are read.
- `MoveCheck` is in `tests/split.spec.luau`, `tests/source_files.luau` and the new `server movement check tests (lune)` step in `scripts/check.sh`. `tests/trial.spec.luau` pins BUILD 112.
- `scripts/check.sh` exit 0 (ALL CHECKS PASSED): StyLua, selene (0 errors, 0 warnings), luau-lsp analyze, all Lune specs including `movecheck.spec.luau`, Rojo build and performance budget spec.

## 4. Proof

- Published `build/Place_r112.rbxlx` to MERIDIAN (placeId `72188282576032`, universe `10795591317`); Studio MCP reports `persistedToCloud: true` and the published place name `MERIDIAN (placeId: 72188282576032)`.
- Studio Play on the cloud-linked place: `[Save] source=DataStore marks=999 cleared=5 trialTwoCleared=1 trialTwoBest=270 trialThreeCleared=0 trialThreeBest=0 error=none`; menu reads `SAVE: 999 marks, cleared 5  //  DataStore` and `BUILD 112` (`~/Pictures/v112_studio_menu.png`).
- Normal Trial One clear played on a legal-speed input bot (real `Humanoid:Move` walking/run, real Swing/Dodge/Flare/Bandage remotes, no CFrame jumps): **TRIAL CLEARED**, 61 swings, 27 dodges, 3 flares, 3 bandages, 12 hits taken, 81 health left, 101.6 s; console had **0** `[MoveCheck]` warning lines, so normal walking, dodging, knockback and landing produced no false snaps.
- Scripted client teleport test in an active Trial One room after landing: three `root.CFrame + 20` studs jumps, 0.4 s apart, were snapped back (measured displacement from origin after each: 2.40, 2.38, 2.36 studs, down from the 20-stud jump). The server console logged exactly one line: `[MoveCheck] blocked player=redzsz_14 distance=10.26 state=walk`. During the 3-second block, Swing and Dodge requests produced no server Swing or Dodge event; after the block expired, Swing (event id 2) and Dodge (event id 3) were accepted. The player stayed in the trial the whole time (`flow=Playing`, health 100), so no kick occurred.
- Live join stamp read on place `72188282576032`: `BUILD 112` at 1280x901 and 1920x1080 (`~/Pictures/v112_stamp_both_sizes.png`).

## Weakest thing a player would notice

A player who trips the movement check (for example after a severe lag spike) gets a hard rubber-band snap and loses swings and dodges for 3 seconds with no on-screen message, because the block is only logged on the server.
