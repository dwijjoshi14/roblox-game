# Round 115 bugfix log (BUILD 115): CMB-01 baton chain facing, input buffer and dodge cancel

After round 114 (BAL-01). Place `build/Place_r115.rbxlx`. `scripts/check.sh` exit 0 (ALL CHECKS PASSED). BUILD stamp = 115, pinned in `tests/trial.spec.luau`.

CMB-01 only. The baton chain gets server-authoritative facing, a one-slot input buffer and dodge cancellation during recovery. Chain timings stay **0.6 / 0.6 / 1.1 s**; swing 3 keeps reach **7.5** and double damage; other reaches, damage and all dodge numbers are unchanged.

## Frame windows (written out)

Times are seconds from the start of the current swing. Hit = windup + strike (the active hit frames where damage is applied). Recovery = the animation recovery after the strike. A swing's chain window opens when its cooldown ends (0.60 / 0.60 / 1.10 s).

| Swing | Cooldown / next open | Active hit frames (not dodge-cancellable) | Recovery (dodge-cancellable) | Facing turn | Buffer accepted presses |
| --- | ---: | ---: | ---: | ---: | --- |
| Hit 1 | 0.60 s | **0.00–0.18 s** (windup 0.00–0.10, strike 0.10–0.18) | **0.18–0.50 s** | 0.00–0.10 s | **0.18–0.60 s** (recovery 0.18–0.50 plus last 0.15 s 0.45–0.60) |
| Hit 2 | 0.60 s | **0.00–0.15 s** (windup 0.00–0.08, strike 0.08–0.15) | **0.15–0.37 s** | 0.00–0.08 s | **0.15–0.37 s** and **0.45–0.60 s** |
| Hit 3 | 1.10 s | **0.00–0.30 s** (windup 0.00–0.18, strike 0.18–0.30) | **0.30–0.80 s** | 0.00–0.18 s | **0.30–0.80 s** and **0.95–1.10 s** |

- **Facing arc:** hits 1 and 2 face the nearest enemy within **140°** of the flat look vector; hit 3 widens that to **180°**. The target direction is fixed at swing start. The turn is on the server at swing start and interpolates over the windup row above (shortest way round, clamped to 0..1, no overshoot). No enemy in arc: no turn and no hit; the swing keeps current facing.
- **Buffer:** a press in the accepted presses column is remembered in one slot only; further presses do not queue or refresh it. It fires at the next swing opening frame (**0.60 / 0.60 / 1.10 s**). If it still cannot start then (blocked, knockback, dodge, pause), it drops **0.15 s after that opening frame** (**0.75 / 0.75 / 1.25 s**). Presses in active hit frames or in the gap between recovery and the last 0.15 s (hit 2: 0.37–0.45 s; hit 3: 0.80–0.95 s) are ignored. Pausing clears the buffer.
- **Dodge cancel:** a dodge cannot start during active hit frames (**0.00–0.18 / 0.00–0.15 / 0.00–0.30 s**). From the recovery start onward (**0.18 / 0.15 / 0.30 s**) a dodge cancels the rest of the swing pose and clears the buffer and any swing turn. Damage is applied at swing start, so a cancelled swing keeps the damage it already earned (no rollback). The dodge keeps its own 0.90 s cooldown, 0.24 s travel, 0.03–0.20 s i-frames and 0.18 s recovery.

## What changed

- `src/shared/TrialData.luau`: `Baton.FacingArc = 140`, `Baton.FacingArcHeavy = 180`, `Baton.BufferWindow = 0.15`. Existing swing timings, reaches, damage scale and dodge numbers untouched.
- `src/shared/TrialLogic.luau`: pure round 115 helpers: `swingInterval`, `swingActiveEnd`, `swingRecoveryEnd`, `swingBlocksDodge`, `inSwingRecovery`, `canBufferSwing`, `swingOpenAt`, `swingBufferExpiresAt`, `bufferReady`, `bufferExpired`, `swingArcDegrees`, `inFacingArc`, `canHitSwing`, `turnFacing` (shortest-angle interpolation, clamped).
- `src/server/Trial/Combat.luau`: `handleSwing` now takes `fromBuffer`, checks reach **and** facing arc, picks the nearest enemy in arc, fixes a turn target at swing start and stores one buffered press. `advanceSwingTurns` turns the server root CFrame over the swing windup on Heartbeat; `advanceSwings` fires or expires the one buffered press on Heartbeat. `handleDodge` rejects during `swingBlocksDodge` and clears the swing turn and buffer when a dodge starts. Damage is still applied at swing start; source-check pins (`canSwing`, `swingStep`, `swingDamage`, `inSwingReach`, `warden`, `coreCut` inside `handleSwing`) are preserved.
- `src/server/Trial/Hub.luau`, `Rooms.luau`: `swingTurnActive`, `swingTurnFromX/Z`, `swingTurnToX/Z`, `swingBuffered`, `swingBufferedAt`.
- `src/server/Trial/Snapshot.luau`: pausing clears the buffered press (`swingBuffered = false`).
- `src/client/Trial/TrialController.luau`: mirrors the one-slot buffer (accepts only recovery/last 0.15 s, does not spam early presses, predicts once at the opening frame), blocks local `tryDodge` during active hit frames, clears the buffer on dodge/new swing/reset. Server stays authoritative.
- `src/shared/BuildInfo.luau`: `Number = 115`; `tests/trial.spec.luau` pins 115.
- `tests/combat.spec.luau` (new, wired into `scripts/check.sh`): arcs (130 hit, 200 miss, 160 out for 1/2 and in for 3, reach limits), smooth shortest turn (start, midpoint, no overshoot, short way round), all frame helpers, buffer timing helpers, simulation of a last-0.15 s press firing once, two quick presses giving one extra hit, active-frame presses ignored, 47-press / 3 s mash giving only 5 timed swings over the full 0.6/0.6/1.1/0.6 chain, recovery dodge allowed, hit-frame dodge blocked, unchanged numbers, and server/client source wiring.

## Spec and check

- `lune run tests/combat.spec.luau`: `combat specs passed`.
- `bash scripts/check.sh`: **exit 0, ALL CHECKS PASSED** (StyLua, selene 0 errors/0 warnings, luau-lsp analyze, all Lune specs including `combat.spec` and `trial.spec`, Rojo build, performance budget).

## Studio proof

Studio Play of Trial One on `build/Place_r115.rbxlx` (cutscene played through, server dev hook used only to reset the wave clock and place test attacks/stun via the legal `wave` command and normal client `Flare`/`Swing`/`Dodge` actions; movement was glided below the server 24 studs/s check, zero `[MoveCheck]` warnings in console):

- **Behind-shoulder turn and hit (130°):** lined up 4.03 studs from a stunned Moth with the player's look 130.0° off the enemy direction (player yaw -64.1°, enemy bearing 165.9°). One client `Swing` produced `Hit(1)` at +0.049 s. The server root yaw turned in visible intermediate updates from -64.1° to -167.2°, -172.0°, -177.0°, -179.4° across +0.050 to +0.149 s (turned behind the shoulder, no snap), and the enemy took the hit.
- **Mash cannot chain faster:** 47 `Swing` actions sent every 0.05 s over 2.75 s at a far corner (flare-stunned enemies) produced only **4 swing starts** in the snapshot stream: `Swing(1)` at 0.048 s, `Swing(2)` at 0.648 s, `Hit(3)` at 1.265 s, `Kill(1)` at 2.415 s. Intervals between starts: **0.600 s, 0.617 s, 1.150 s**, all at or above the 0.6 / 0.6 / 1.1 s chain timings (snapshot poll is 10 Hz, so arrivals can sit up to 0.1 s late); 43 extra presses produced no extra swings.
- **Dodge after the hit cancels; dodge in hit frames does not:** `REC` swing hit at +0.050 s (`Hit(1)`), dodge requested at +0.250 s (inside recovery 0.18–0.50 s) was accepted (`Dodge(1)` event at +0.316 s) and moved the root +8.51, -2.69 studs along the dodge direction (0.96, -0.30); damage stayed applied. `ACT` swing hit at +0.049 s (`Hit(1)`), dodge requested 0.06 s after swing start (inside active hit frames 0.00–0.18 s) was rejected (no `Dodge` event) and the root moved only 0.18 studs; the hit still landed.

## Publish and live join

- `build/Place_r115.rbxlx` published to MERIDIAN (placeId `72188282576032`, universe `10795591317`); Studio MCP `list_roblox_studios` reports `file: Place_r115.rbxlx`, `name: MERIDIAN (placeId: 72188282576032)`, `placeId: 72188282576032`, `universeId: 10795591317`, `persistedToCloud: true`.
- Live join on place `72188282576032`: stamp read **BUILD 115** at 1280x901 and 1920x1080 (`~/Pictures/v115_stamp_both_sizes.png`).

## Weakest thing a player would notice

A dodge pressed during the 0.15–0.30 s active hit frames now does nothing at all, so a player who mashes dodge early can eat a hit with a full dodge meter and no feedback that the press was refused.
