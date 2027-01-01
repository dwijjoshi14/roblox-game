# Round 113 bugfix log (BUILD 113): NET-01 server owns enemy root, client poses limbs

After round 112 (SEC-01). Place `build/Place_r113.rbxlx`. `scripts/check.sh` exit 0 (ALL CHECKS PASSED). BUILD stamp = 113, pinned in `tests/trial.spec.luau`.

## 1. What changed

- New `src/shared/EnemyNet.luau` holds the wire row, interpolation, state clock and state blend as pure math. One row is nine numbers: `[id, x, y, z, facingX, facingZ, stateCode, animClock, stateClock]`. State codes: 1 Walk, 2 Windup. Cadence is 10 Hz (`SEND_INTERVAL` 0.1 s); a state change or a flare sends immediately.
- Server (`src/server/Trial/EnemyBrain.luau`) owns each enemy's root `pos`, flat facing `faceX/faceZ`, `state`, `bob` animation clock and `stateClock` seconds in the current state. It no longer runs `poseSilt`, `poseMoth` or `poseEnemy` and no longer writes rig part CFrames, sizes, colours or transparency during the enemy tick. `updateEnemies` marks `enemyDirty` on a state change, and `broadcastEnemies` packs the living rows into one packet `{ r = roomId, e = rows }` sent through `Net.TrialEnemyState` to room members. `Combat.fireFlare` resets the state clock and calls the immediate broadcast. `Combat` hit detection, damage, stagger, death and rewards are unchanged; there is no client hit test.
- Death cleanup: the server removes the enemy from the live list at once, keeps only the rig reference in `room.dying`, waits `look.DeathSeconds + DYING_GRACE` (0.5 s) and then destroys the rig. It writes no part properties while waiting. The client draws the collapse, fade and scatter.
- Client (`src/client/Trial/TrialEnemyAnim.luau`) keeps one `EnemyNet.Motion` per rig, seeded by the first server row. Each new row starts a 0.1 s segment from the currently displayed pose (never from the last raw server sample), so late state changes blend rather than snap. Rows are extrapolated for at most 0.25 s; a jump is rejected when it exceeds `speed * gap * 1.5 + 1.5`; a segment never moves faster than 1.35 times the enemy's real walk speed. `evaluate` advances the displayed animation clock and state clock (1x, reset at a state change); `approach` blends the windup charge over 0.14 s.
- The client poses legs, arms and body bob from the server animation clock, and blends the charge from the server state clock. Lantern glow, eye light flicker, Moth wing flutter and other small motion stay client side. Warden look scaling (1.15x) is applied on the client. On a Kill event the client scatters immediately, except the Warden which reels for its 0.34 s stagger first; `scatter` now builds from `track.lastBase`.
- `src/shared/Config.luau` and `src/shared/Net.luau` add the `TrialEnemyState` RemoteEvent. `Hub.luau`/`Rooms.luau` add `faceX`, `faceZ`, `stateClock`, `enemyDirty`, `enemySentAt`, `enemySentAny`.

## 2. Cost

### Replicated properties and remote calls per enemy per second

Before counts were measured in Studio on BUILD 112 through a fixed part-property proxy at the enemy tick (10 Hz, full walk or windup pose per tick):

| Enemy | Parts | Before: walk property writes/s | Before: windup property writes/s | After: rig part property writes/s | After: remote rows/s | After: remote calls/s |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Silt | 12 | 200 | 220 | 0 after spawn | 10 | 10 solo, 2.5 in a 4-enemy room |
| Loam | 16 | 250 | 280 | 0 after spawn | 10 | same packet as above |
| Moth | 11 | 160 | 180 | 0 after spawn | 10 | same packet as above |

- Before remote calls per enemy per second: 0. After: one packet per room per send; each living enemy gets one row per packet. In a solo room that is 10 remote calls/enemy/s; in a 4-enemy room 10 sends/s = 2.5 sends/enemy/s; in a 7-enemy room 10 sends/s = 1.43 sends/enemy/s. State changes and flares add an immediate row for the changed enemies.
- Measured Trial One packets: 139 packets, 820 rows, average gap 0.1109 s, max gap 0.1461 s, largest JSON packet 947 bytes for 7 enemies (about 135 bytes/enemy). Measured Trial Two wave 3: 86 packets, 343 rows, average gap 0.1113 s, max gap 0.1507 s, largest JSON packet 564 bytes for 4 enemies. The average gap is about 9 Hz because the server tick and the 0.005 s send guard quantise some sends.

### Server cost per enemy per second

Before (Studio benchmark on BUILD 112, one pose call = one enemy at the 10 Hz enemy tick):

| Enemy | Before pose cost | Before server cost/enemy/s at 10 Hz |
| --- | ---: | ---: |
| Silt | 18.25 µs | 0.1825 ms |
| Loam | 18.02 µs | 0.1802 ms |
| Moth | 10.82 µs | 0.1082 ms |

After (Studio server benchmark on BUILD 113, exact `broadcastEnemies` path with `EnemyNet.pack` and real `Net.TrialEnemyState:FireClient` to the live player; 1,000 sends after 100 warmup sends; pack only 0.417 µs/row):

| Room size | Cost per send | After server cost/enemy/s at 10 Hz |
| --- | ---: | ---: |
| 1 enemy | 12.32 µs | 0.1232 ms |
| 4 enemies | 17.40 µs | 0.0435 ms |
| 7 enemies | 26.92 µs | 0.0385 ms |

The solo figure is above the old Moth pose cost (0.1232 vs 0.1082 ms) and below Silt/Loam because the per-packet remote call is paid by one enemy; in the 4- and 7-enemy rooms the server cost drops to roughly a quarter of the old pose cost. Rig property replication is eliminated in every room size.

### Client cost per enemy

Measured in Studio Play on BUILD 113 around the `TrialEnemyAnim` RenderStep bind (timestamps at Camera+2 and Camera+4), with one player:

| Live enemies in room | Frames | Average draw-pass time |
| --- | ---: | ---: |
| 0 | 287 | 0.2218 ms/frame |
| 4 | 288 | 1.1371 ms/frame |
| 7 | 515 | 1.7797 ms/frame |

Incremental cost is **0.223 ms/enemy/frame** at 7 enemies and **0.229 ms/enemy/frame** at 4 enemies (about 0.23 ms/enemy/frame; at 60 fps this is about 13.7 ms/enemy/s, derived). No client cost baseline existed for this pass before the round because the limbs were posed and replicated by the server.

## 3. Spec and check

- New `tests/enemynet.spec.luau`: row packing and state codes, 10 Hz constants, interpolation over one packet interval, short extrapolation cap, dropped/duplicate rows, jump rejection and no teleport, speed slack catch-up, clock continuity and state-clock reset, state blend, and approach easing. It is wired into `scripts/check.sh` as the enemy net spec step.
- `tests/trial.spec.luau` pins BUILD 113 and now slices the rewritten enemy movement helper. `tests/trial/one_support.luau` checks the new death-cleanup path (`updateDying` + `DYING_GRACE` + destroy). `tests/split.spec.luau` includes `EnemyNet.luau`.
- `scripts/check.sh` exit 0 (ALL CHECKS PASSED): StyLua, selene (0 errors, 0 warnings), luau-lsp analyze, all Lune specs including `enemynet.spec.luau`, Rojo build and the performance budget check.

## 4. Studio proof

- **Trial One** (Studio Play on `build/Place_r113.rbxlx`, waves 1 and 3 via the Studio dev hook, live observation over 288 and 515 frames):
  - Walking Silt: Silt3 in wave 1 moved on 259 of 288 frames (longest stop 19 frames), travelled 39.14 studs, with leg Y range 0.1732, arm Y range 0.2610 and body bob range 0.3650. Wave 3 Silts travelled 13.97-41.35 studs with the same leg/arm ranges. None froze or slid while walking; the Silt that stopped was in its windup/strike pose.
  - Moth in the air: Moth bodies stayed at Y 1.760-2.286 (hover 1.45 above the 0.45 root, plus bob/dive), travelled 7.85-27.33 studs, body bob range 0.447-0.525, wing edge Y range 0.0002-0.0005 (local flutter). No Moth touched the floor or froze.
  - Loam heavy step: Loam10 walked for 182 of 515 frames, travelled 11.86 studs before stopping to attack, with leg Y range 0.1450, arm Y range 0.3058 and a heavy body bob range of 0.6317. It did not slide while stopped.
- **Trial Two** (Studio Play, wave 3 with the Warden):
  - Warden: Loam4 had body size 2.64 x 1.32 x 1.90 (1.15x the stock Loam 2.30 x 1.15 x 1.65). It rose from the span edge (body Y range 3.10 including the rise), walked about 5.6 studs toward the player with leg Y range 0.1485 and arm Y range 0.3134, and tracked the player. It was not frozen or sliding.
  - Hit detection and death: the test bot fired the normal client Swing remote; server events recorded 37 hits and kills for the wave 3 Silt/Loam/Warden ids through the unchanged `Combat` path. On the Warden kill the server sent Kill for Warden id 1, the core-cut message `Core cut. One flare returns to every coat.` appeared and the flare count rose 3 -> 4; the Warden held its highlighted heap during the 0.34 s stagger, then the client scattered it (`r113_t2_kill_12.png` / `r113_t2_kill_8.png`). Silt and Loam kills also collapsed and scattered. Server rig cleanup ran after `DeathSeconds + 0.5` with no per-tick property writes.
  - Packets arrived at 0.1113 s average / 0.1507 s max gap; client draw cost with 4 enemies averaged 0.9992 ms/frame over 550 frames.
- **Publish**: `build/Place_r113.rbxlx` published to MERIDIAN (placeId `72188282576032`, universe `10795591317`); Studio MCP `list_roblox_studios` reports `persistedToCloud: true` and the published place name `MERIDIAN (placeId: 72188282576032)`.
- **Live join stamp**: read `BUILD 113` on place `72188282576032` at 1280x901 and 1920x1080 (`~/Pictures/v113_stamp_both_sizes.png`).

## Weakest thing a player would notice

On a bad connection a windup tell can arrive up to one 0.1 s send late and blends in over 0.14 s, so a Silt, Loam or Warden strike can look slightly quicker than it did in round 112 even though the server's timing and hit check are unchanged.
