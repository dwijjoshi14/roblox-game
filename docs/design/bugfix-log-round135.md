# Round 135 bugfix log (BUILD 132): Trial Two exit gate and fire wall ramp

Round 135 makes Trial Two hard. The exit door stays shut until the four enemy groups are cleared. The door light turns from blue to gold when it opens, and the HUD and world sign show how many groups are left. The fire wall now ramps through four waves and reaches 19.0 studs/s in wave 4. The rework look is unchanged: three colour layers, embers, smoke, crackles and panel drops. No payouts, gift numbers, Trial One, Trial Three, part/light caps or phone budget changed.

## 1. Change

- **Server-owned exit gate:** `Room` gains `runGroupSpawned`, `runGroupAlive`, `runGroupCleared`, `runGroupsCleared` and `runDoorOpen`. Each run enemy carries its group id (`Enemy.group`, `SpawnItem.group`). `EnemyBrain.removeEnemyAt` lowers the alive count for the group. In `Waves.activeTickTwoRun`, a group clears when all three of its enemies spawned and are gone (killed or burned by the fire). `room.runDoorOpen` becomes true only when `TrialTwoRunRules.doorOpen(clearedGroups)` is true (all 4 groups). `clearRoom` requires `room.runDoorOpen` and every active Bearer at `DOOR_X` 28.
- **Door tell:** `TrialTwoRun.setDoor(set, open, groupsLeft)` reuses the existing `HallGlow` part and its `HallLight` at the exit, so the set adds no part and no light. It saves the old values in `Handles.savedGate` and restores them in `deactivate()`. The reused part becomes a full-width shutter at x 28 (size 0.6 x 7 x 26). Sealed: Neon blue (120, 190, 255), CanCollide true, light blue. Open: Neon gold (255, 200, 87), CanCollide false, transparency 0.82, light gold. A `BillboardGui` on the shutter reads `EXIT: N GROUPS LEFT`, `EXIT: 1 GROUP LEFT` or `EXIT OPEN`. `TrialSnapshot` adds `doorOpen` and `doorGroupsLeft`; the HUD wave label shows the same text.
- **Fire wall ramp:** `TrialTwoRunRules.FIRE_SPEED` is replaced by `FIRE_WAVE_SPEEDS = { 0.7, 1.2, 2.0, 19.0 }` and `FIRE_WAVE_SECONDS = { 20, 10, 8 }` after the unchanged 1.5 s grace. Wave 4 holds 19.0 studs/s to the door. `fireXAt` integrates the ramp; `fireTimeAtX` inverts it so the 1.5 s panel warning and drop times stay exact. Panels drop at 5.79 s (panel 1) to 40.03 s (panel 8). The existing warning tell, shudder, heat grade and all fire visuals are unchanged.
- **Why wave 1 starts at 0.7:** with the gate shut, the model takes about 37 s for a careful Bearer to clear all 12 enemies. A wall at the old 5.5 studs/s reaches the door at 12.2 s and wipes every profile at the sealed door. Wave 1 must stay slow so the gate fight is possible; wave 4 then hits 19.0 studs/s. Raising wave 1 near 5.5 needs a faster clear lever (lower enemy health, fewer enemies, or a partial door opening), not a fire tune.

## 2. Model inputs: real code constants vs guesses

**Real code constants:** `TrialTwoRunRules` fire waves and seconds, grace 1.5, panels 8 x 7, lead 1.5, `fireXAt`, `fireTimeAtX`, `panelDropAt`, `doorOpen`, `doorGroupsLeft`, `DOOR_X` 28, `START_X` -26, `FIRE_START_X` -31, catch margin 0.8, cap 6, four groups (2 Silt + 1 Loam each), Silt/Loam health, damage, speed, windup, cooldown, range, poise; `TrialData` baton, dodge, counter, bandage and flare numbers; `TrialSet` RunA-RunL points.

**Guesses:** player pathing policy (hold at the next group line, push off dropping panels, never strafe or dodge backward onto a dropped panel or into the fire), reaction delay, no enemy body blocking, no other players' bodies, no client latency, camera, animation locks or knockback travel. Profile speed is 15.5 studs/s (real base walk Speed is 24). Trial Two is modeled as solo only.

## 3. Before and after (1,000 seeded solo runs per profile)

| Profile | Before (BUILD 131) | After (BUILD 132) | Band |
| --- | --- | --- | --- |
| Cautious (heavy dodger) | 100.0% | **82.1%** | 78-86% |
| FirstTimer (average) | 95.2% | **47.9%** | 35-50% |
| Bold | 98.0% | 70.5% | - |
| Careless | 97.2% | 0.3% | - |

After detail: FirstTimer clears with 17.5 health left on average and 10.21 hits taken; fails are 273 Loam, 133 Fall, 115 Silt. Cautious clears with 53.2 health left and 6.76 hits taken; fails are 149 Fall, 16 Loam, 14 Silt. Trial One stays 83.1 / 54.8 / 52.1 / 2.7 and Trial Three stays 99.4 / 30.2 / 6.0 / 3.7. Bold clears more than FirstTimer in the model because it spends less time dodging and more time swinging.

## 4. Specs and checks

- `tests/balance.spec.luau`: Trial Two bands changed to heavy 78-86% and average 35-50%; asserts both bands, door gating helpers, fire wave constants, that Trial Two is harder than Trial One for the average player, Trial Three ordering, and prints the before/after table and model-input honesty lines. The Round 134 unresolved-gap assertion is removed.
- `tests/trial/balance_model.luau`: Trial Two models group clears, the sealed exit door, the fire wave ramp and panel drops. Trial One and Trial Three draws stay unchanged.
- `tests/trial.spec.luau` and `tests/round120.spec.luau`: fire wave constants, ramp positions, panel drop times, door helper checks and server door wiring. BUILD pins carry forward to 132.
- `bash scripts/check.sh`: **exit 0, ALL CHECKS PASSED** (format, lint, types, all Lune specs including `tests/trial.spec.luau`, `tests/round120.spec.luau` and the balance spec with 1,000 seeded runs per profile, Rojo build, performance budget). Trial Two worst-case budget stays 194 parts / 12 lights and all scenes stay within budget. Not tested: live publish, live Trial Two play, or a real phone run. The model does not cover four-player Trial Two rooms, flare or gift use in Trial Two, or player latency/camera.

## 5. Files changed

`src/shared/TrialTwoRunRules.luau`, `src/server/TrialTwoRun.luau`, `src/server/Trial/Hub.luau`, `src/server/Trial/EnemyBrain.luau`, `src/server/Trial/Rooms.luau`, `src/server/Trial/Waves.luau`, `src/server/Trial/Snapshot.luau`, `src/shared/Net.luau`, `src/shared/TextData.luau`, `src/client/Trial/Hud/Refresh.luau`, `src/shared/TrialData.luau`, `src/shared/BuildInfo.luau`, `tests/trial/balance_model.luau`, `tests/balance.spec.luau`, `tests/trial.spec.luau`, `tests/round120.spec.luau`, carry-forward BUILD pins in `tests/round121.spec.luau`, `tests/round123.spec.luau`, `tests/round124.spec.luau`, `tests/round125.spec.luau`, `tests/round126.spec.luau`, `tests/round127.spec.luau`, `tests/round128.spec.luau`, `tests/round130.spec.luau`, `docs/STATE.md`, this log.
