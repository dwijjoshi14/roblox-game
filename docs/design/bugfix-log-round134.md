# Round 134 bugfix log (BUILD 131): balance model for Trials Two and Three

Round 134 is a balance round. It extends the seeded survival model to all three trials, reports before numbers, makes one small Trial Three finale change, and records the Trial Two gap instead of making a change that is too big. No new keys, buttons, payouts, gift numbers or wave counts changed. The Trial One 1:30 timer is unchanged.

## 1. Model inputs: real code constants vs guesses

**From real code constants (the model reads these tables and helpers directly):**

- **Profiles, shared combat:** `TrialData.Dodge` (0.90 s cooldown, 0.03-0.20 s i-frames, 0.24 s travel, 8 studs, Round 130 fatigue: 3 in a row, 3.00 s gap, 4.50 s cooldown, 7.50 s winded), `TrialData.Baton` (10 base damage, 0.6/0.6/1.1 s chain, 6/6/7.5 reach), `TrialData.Counter`, `TrialData.Knockback.HurtRecovery` 0.10 s, `TrialData.Silt` / `Loam` / `Moth` health, damage, speed, windup, cooldown, attack range, poise, `TrialLogic` damage, counter, poise, dodge, bandage, spawn and flare helpers, `TrialData.Bandage` (30 heal, one kiosk bandage), `GiftData.Charge` (hit 6, kill 10, counter 25, max 100).
- **Trial One:** the existing model is unchanged; it reads waves, cap 8, 90 s clock, search spots, enemy points and limits.
- **Trial Two (burning-platform rework):** `TrialTwoRunRules.FIRE_SPEED` 5.5 studs/s, `FIRE_GRACE_SECONDS` 1.5, `PANEL_COUNT` 8, `PANEL_LENGTH` 7, `PANEL_LEAD_SECONDS` 1.5, `fireXAt`, `panelLeft`, `panelDropAt` (2.05 s to 10.95 s), `panelWarnAt`, `fireAtDoor` 12.23 s, `DOOR_X` 28, `START_X` -26, `FIRE_START_X` -31, `FIRE_CATCH_MARGIN` 0.8, `ALIVE_CAP` 6, the four `GROUPS` (2 Silt + 1 Loam each, 12 solo) and the `RunA`-`RunL` points from `TrialSet`.
- **Trial Three:** `TrialThreeRules` waves at 20/95/170/235 s, alive cap 6, `NIGHT_BELL_AT` 170, `SPAWN_STOP_AT` 270, `BOSS_AT` 250, solo wave list 21 enemies (9 Silt, 6 Soot, 6 Loam), gate points from `TrialLampFloor`; `TrialThree.Enemies` stats (Soot is a clone of Silt); `TrialCold` Hearth 4, half Hearth 2 after the Night Bell, grace 3 s, drain 4/s; `BossData` solo 600 HP, phase lines at 2/3 and 1/3, phase attack lists, tells, recovery times, cadence (phase 3 now 0.3 s), ranges, angles, lane widths, 0.9 s phase-entry stagger, `EnterSeconds` 1.6, `MoveStopRange` 6.5, swing counter 1.5; `BossData.lastTrainDamage` (4x weapon base, 1.5x in phase 3 = 60), `lastTrainHp` (phase floors 401 / 201 / 1), `lastTrainStagger` (0.8 s, 2.0 s in phase 3); `GiftData.LastTrain` length 30, half-width 2.2, max height 6, wind-up 0.6 s, cost 100, once per run; `GiftData.inLane`.

**Guesses in the model (not code constants):**

- Player pathing and kiting policy in Trial Two and the open Trial Three arena, including the 8-direction kite scoring and the line/arc/ring sidestep choice.
- Reaction delay to the Conductor's tells uses the profile `reaction` field (0.30-0.50 s x per-run 0.8-1.3 multiplier); manual telegraph evasion is extra to the seeded dodge roll.
- Trial Three players hold the Hearth: no Wick Ring lighting, no flare use in Trial Three (the real Trial Three flare rule only lights a wick), and only the Hearth counts as lit. Soot therefore never snuffs a lit wick in this model.
- Last Train is assumed available (Lamplighter ultimate) and saved as a phase 3 finisher: cast once when phase 3 boss HP is at or below its 60 damage, so the 1 HP clamp fires in nearly every cast. In real play a player may cast it earlier for the 2 s stagger or not carry Lamplighter.
- Trial Two runs at the same 15.5 studs/s profile speed used by the Trial One model (real base walk Speed is 24); the trial is a straight dash to the door.
- No enemy body blocking, no other players' bodies, no client latency, camera, animation locks, pause, kiosk UI time or knockback travel.

## 2. Before numbers (no game change, 1,000 seeded solo runs per profile)

| Profile | Trial One | Trial Two (Burning Platform) | Trial Three |
| --- | --- | --- | --- |
| Cautious (heavy dodger) | 83.1% | 100.0% | 99.4% |
| FirstTimer (average) | 54.8% | 95.2% | 19.2% |
| Bold | 52.1% | 98.0% | 2.6% |
| Careless | 2.7% | 97.2% | 5.0% |

Target bands: Trial One fixed at 78-86% cautious and 45-55% average. For the other two trials the average player band is set below Trial One (Trial Two target 35-44%, Trial Three 25-35%, Trial Three the hardest), with Trial Three kept compatible with clearing after a few tries (25% is about 4 tries, 35% about 3).

**Trial Two finding (not tuned):** the fire wall is far slower than player speed and the door is a pure run, so all four profiles clear 95-100% with almost no hits (average 0.10 hits taken). The model shows the run can be outrun even while fighting groups. A small tune does not move this: the wall would need to move near or above player walk speed (about 18-30 studs/s from 5.5, a 3x-5x change) to threaten a direct run, or the door would need to require the four groups to be cleared. Both are too big for this round, so Trial Two is unchanged and its target band is recorded as unresolved in the balance spec.

## 3. Change (Trial Three only)

- `BossData.Phases[3].cadence`: **0.4 -> 0.3 s**. The DEPARTURE phase attacks 25% sooner between beats. This is the one small player-feelable change; it brings the average player from 19.2% to 30.2% inside the 25-35% band (about 3.3 tries).
- Nothing else changed: Trial Two fire, panels, groups and speeds stay at their real values; Trial One timer, wave counts, payouts and gift numbers are unchanged.

## 4. After numbers (1,000 seeded solo runs per profile)

| Profile | Trial One | Trial Two | Trial Three |
| --- | --- | --- | --- |
| Cautious | 83.1% | 100.0% | 99.4% |
| FirstTimer (average) | 54.8% | 95.2% | **30.2%** |
| Bold | 52.1% | 98.0% | 6.0% |
| Careless | 2.7% | 97.2% | 3.7% |

Trial Three detail after: average boss phase reached 1.61, Last Train casts 0.31 per run, clamp fired 0.30 per run; heavy dodger clears 99.4% because the open arena lets it kite and dodge. That heavy dodger result is reported as a finding: Trial Three is the hardest trial on the average-player band, but it is easier than Trial One for the heavy dodger profile. Changing that needs a bigger boss/arena change, not a small tune.

## 5. Specs and checks

- `tests/trial/balance_model.luau` adds `Balance.runTwo` and `Balance.runThree` with the same 1,000 seeded runs per profile. Trial Two models the fire wall, panel drops, four groups, enemy burn, fire/fall contact, door clear. Trial Three models waves and cap, Night Bell, Cold, the Conductor's three phases and attack resolution, Last Train damage/stagger/phase floors and the 1 HP clamp.
- `tests/balance.spec.luau` runs all three trials at 1,000 solo runs per profile (plus the existing 400 rooms), prints the before/after table and model-input honesty lines, keeps all Trial One checks, checks the Trial Three average band 25-35% and its ordering below Trial Two target 35-44% and Trial One 45-55%, checks Trial Three wave counts/constants and the Last Train 1 HP clamp, and records the Trial Two gap as an explicit unresolved assertion instead of a false pass.
- BUILD bumped 130 -> 131 (`src/shared/BuildInfo.luau`) and carry-forward BUILD pins in old specs updated.
- `bash scripts/check.sh`: **exit 0, ALL CHECKS PASSED** (format, lint, types, all Lune specs, Rojo build, performance budget). Balance output: `TRIAL_TWO_AVERAGE_CLEAR_RATE 0.952 (95.2%) target band 35-44% (unresolved)`, `TRIAL_THREE_AVERAGE_CLEAR_RATE 0.302 (30.2%) band 25-35% | bossPhase avg=1.61 lastTrain casts=0.31 clamped=0.30`. Not tested: live publish or live Trial Two/Three play. The model does not cover Cold-wick play, optimal Trial Two dashing separately from the recorded policy, or four-player Trial Two/Three rooms.

## 6. Files changed

`src/shared/BossData.luau`, `src/shared/BuildInfo.luau`, `tests/trial/balance_model.luau`, `tests/balance.spec.luau`, carry-forward BUILD pins in `tests/round120.spec.luau`, `tests/round121.spec.luau`, `tests/round123.spec.luau`, `tests/round124.spec.luau`, `tests/round125.spec.luau`, `tests/round126.spec.luau`, `tests/round127.spec.luau`, `tests/round128.spec.luau`, `tests/round130.spec.luau`, `tests/trial.spec.luau`, `docs/STATE.md`, this log.
