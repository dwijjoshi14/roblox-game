# Round 130 bugfix log (BUILD 129): dodge fatigue balance pass

Round 130 is a balance pass only. No new features, no new key or button. The dodge rule in `TrialData.Dodge` / `TrialLogic` now has a fatigue state after three dodges in a row, shared by Trial One, Trial Two and Trial Three. Trial One timer (90 s), wave counts, payouts and gift numbers are unchanged.

## 1. Model assumptions (before the change)

The only seeded balance simulation is `tests/trial/balance_model.luau`, run by `tests/balance.spec.luau`. It models **Trial One only** (1,000 solo runs per profile, 0.1 s ticks, real `TrialData` / `TrialLogic` numbers). There is no seeded survival model for Trial Two or Trial Three; those trials share the same dodge table and helpers, and their own specs are run by `scripts/check.sh`.

What the model assumes about dodge:

- **Profiles.** Heavy dodger = `Cautious` profile (dodges **95%** of visible strike tells; keeps 4.6 studs away, strafes, bandages at 70 health, smart flares). Average player = `FirstTimer` profile (dodges **10%** of visible tells; keeps 4.1 studs, no strafe, bandages at 55 health, smart flares).
- **Reaction and error rate.** Both react when `0.2 s` of enemy windup is left (`dodgeLead = 0.2`). Swings miss **12%** of the time for Cautious and **16%** for FirstTimer (`whiff`, varied 0.75x-1.25x per run). Movement decisions run every 0.30 s (Cautious) or 0.35 s (FirstTimer), varied 0.8x-1.3x per run.
- **Dodge uptime.** A dodge is one 0.24 s travel step of 8 studs. Movement and swings are paused during travel and the 0.18 s recovery. The player is **not** invulnerable for the whole travel: the i-frame window is `0.03 s` to `0.20 s` from dodge start, a **170 ms** window.
- **Cooldown.** Base cooldown is **0.90 s from dodge start** to the next dodge start (so at most one dodge every 0.90 s). Recovery upgrade steps scale it 4% per step (0.72 s at level 5).
- **Decision to dodge.** One dodge roll per enemy windup, only when the strike is within `AttackRange * 1.5` and about to land. Cautious rolls 95% of those tells and takes the best open lane; FirstTimer rolls 10%.
- **Not modeled.** Client latency, camera, animation locks, pause, kiosk UI time, knockback travel and other players' bodies.

## 2. Change

- `TrialData.Dodge` adds four values: `ChainLimit = 3`, `ChainGap = 3.00`, `FatigueCooldown = 4.50`, `WindedSeconds = 7.50`. Base `Cooldown = 0.90` and the `0.03-0.20` i-frame window are unchanged.
- Rule: three dodge starts in a row, each at most 3.00 s after the last, leave the Bearer **winded**. While winded, the next dodge waits **4.50 s** from the last dodge start instead of 0.90 s, and each dodge during winded restarts the 7.50 s timer; 7.50 s without a dodge clears it. Recovery steps scale the fatigue cooldown with the base cooldown (level 5: 0.72 x 5 = 3.60 s).
- `TrialLogic` adds `dodgeWinded`, `fatigueCooldown`, `effectiveDodgeCooldown`, `dodgeChainAfter` and `afterDodge`. `Combat.handleDodge` uses the effective cooldown, records the row on a real dodge start and sends the toast `Winded. Dodges recover slower until you rest.` the first time a row makes the player winded. Trial state adds `dodgeChain` and `dodgeWindedUntil`.
- Telegraph: the toast, the HUD stats line `DODGE` shows the real recovery time while winded, the touch dodge ring stretches to the fatigue time, and `HudDodgeWinded` / `HudDodgeRecovery` proof attributes are set. Client prediction mirrors the same helpers; the snapshot carries `dodgeWinded`.
- Levers not used: the i-frame window was tested at `0.03-0.14` and `0.03-0.10`; it dropped the average FirstTimer clear from 54.6% to 51.6% (making the average player worse), so it was rejected. Later-wave dodge tracking was not added; the fatigue rule alone reached the target bands.
- No new key or button: `InputMap.Actions` stays at 12 actions.

## 3. Numbers before and after (Trial One model, 1,000 runs solo / 400 rooms)

| Profile | Before | After |
| --- | --- | --- |
| Solo cautious (heavy dodger) | 98.3% | **83.1%** |
| Solo first-timer (average) | 54.6% | **54.8%** |
| Solo bold | 52.1% | 52.1% |
| Solo careless | 2.6% | 2.7% |
| Four weak (room clear / all standing) | 100.0% / 97.8% | 100.0% / 97.8% |
| Four good (room clear / all standing) | 100.0% / 100.0% | 100.0% / 100.0% |

Target bands: heavy dodger 78-86% (83.1% passes), average 45-55% (54.8% passes, not worse than the 54.6% round 116 baseline). Trial One first-timer clear stays inside 45-55%.

Detail after: cautious dodges 23.83 -> 13.80, grazes 3.97 -> 2.44, hits taken 9.75 -> 12.78, health on clear 65.7 -> 44.6. First-timer dodges 3.52 -> 3.51, grazes 0.70 -> 0.69, hits 15.18 -> 15.20, health on clear 30.9 -> 30.7.

## 4. Specs and checks

- `tests/balance.spec.luau` prints `SOLO_FIRST_TIMER_CLEAR_RATE 0.548 (54.8%)`, `HEAVY_DODGER_CLEAR_RATE 0.831 (83.1%)` and the fatigue line, and asserts the heavy dodger 78-86% band, the average/first-timer 45-55% band, the average not below the 54.6% baseline, and the existing careless, weak and good room bands.
- `tests/round130.spec.luau` (new, wired into `scripts/check.sh`) covers the fatigue constants and helpers, the 4.50 s wait and 3.60 s level-5 scaling, row reset, winded refresh and rest, the shared rule and toast across Trial One, Trial Two and Trial Three, server/snapshot/client/HUD wiring, unchanged timer, wave counts, payouts, gift numbers and the 12-action input map. BUILD pin 129.
- `bash scripts/check.sh`: **exit 0, ALL CHECKS PASSED** (format, lint, types, all Lune specs, Rojo build, performance budget). Balance output: `SOLO_FIRST_TIMER_CLEAR_RATE 0.548 (54.8%)`, `HEAVY_DODGER_CLEAR_RATE 0.831 (83.1%)`.
- Not tested: no live client run and no published place this round (BUILD 129 is local only; live place stays BUILD 128). Trial Two and Trial Three have no seeded survival model, so their before/after survival percentages are not measured; only the shared dodge rule was checked there. HUD/touch ring telegraph was checked by source assertions, not by a live or Studio view.

## 5. Files changed

`src/shared/TrialData.luau`, `src/shared/TrialLogic.luau`, `src/shared/TextData.luau`, `src/shared/Net.luau`, `src/shared/BuildInfo.luau`, `src/server/Trial/Combat.luau`, `src/server/Trial/Hub.luau`, `src/server/Trial/Rooms.luau`, `src/server/Trial/Snapshot.luau`, `src/client/Trial/TrialController.luau`, `src/client/Trial/Hud/Bars.luau`, `src/client/Trial/Hud/Refresh.luau`, `tests/trial/balance_model.luau`, `tests/balance.spec.luau`, `tests/round130.spec.luau`, carry-forward BUILD pins in tests, `scripts/check.sh`, `docs/STATE.md`, this log.

Weakest thing a player would notice: a heavy dodge player now gets a 4.50 s dodge wait after three quick dodges and must rest 7.50 s to clear it; the first time it happens is only announced by a toast and the HUD dodge number reading 4.50, so a player who never looks at the stats line may notice the slow dodge only when the next dodge refuses.
