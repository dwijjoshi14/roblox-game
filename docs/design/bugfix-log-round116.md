# Round 116 bugfix log (BUILD 116): CMB-02 counter and enemy poise with stagger

After round 115 (CMB-01). Place `build/Place_r116.rbxlx`. `scripts/check.sh` exit 0 (ALL CHECKS PASSED). BUILD stamp = 116, pinned in `tests/trial.spec.luau`.

CMB-02 only. A counter hit, server-owned enemy poise with a short stagger, visible stagger on the client, and distinct feedback that reuses only existing sound ids.

## Counter

- **Config:** `TrialData.Counter = { Window = 0.2, Slack = 0.1, DamageMultiplier = 1.02 }`.
- **Rule:** the server measures the swing start against the target's own `enemy.attackStartedAt` (set when the enemy enters Windup, server clock only). `inCounterWindow(delta)` accepts **0 to 0.3 s** (the 0.2 s window plus the 0.1 s clock slack). A swing before the attack began, or on a target not in Windup, never counters.
- **Damage multiplier 1.02:** normal baton 10 -> **10.2**, counter on swing 3 20 -> **20.4**, Hook 13 -> **13.3** (rounded to one decimal). It is intentionally small: a higher multiplier crosses the Hook + Loam 40-health two-hit breakpoint and pushes the solo first-timer clear rate above the 45-55 band (1.05 and above measured 56.7%+). At 1.02 with poise the model reads **54.6%**.
- **Server path:** `Combat.handleSwing` checks `enemy.state == "Windup"` and `TrialLogic.inCounterWindow(now - enemy.attackStartedAt)`, applies `TrialLogic.counterDamage` (one decimal), sets `trial.counterHit`, and sends the `Counter` event (or layers `counter = true` on a Kill/PoiseBreak event). Only the chosen target can be countered.
- **Client read:** counter hits use the distinct `Counter` event, a gold `!` damage number (`10.2!`), and a small gold `CounterMark` ring pulse at screen centre through the existing `TrialFeedback` / `TrialEffects` path; the full-screen flare flash is untouched.

## Poise and stagger

`TrialData.Baton.PoiseDamage = 2`. Each hit drains the target's poise; at zero the enemy enters Stagger and its current Windup is cancelled.

| Enemy | Poise | PoiseRecovery | Break count (2 poise damage per baton hit) |
| --- | ---: | ---: | ---: |
| Moth | 3 | 0.20 s | 2 hits |
| Silt | 4 | 0.25 s | 2 hits |
| Loam | 6 | 0.30 s | 3 hits |
| Warden (Trial Two) | 8 | 0.40 s | 4 hits |

Ordering is strict: Moth 3 < Silt 4 < Loam 6 < Warden 8. Silt and Moth are easy to break, Loam is heavy, Warden is the hardest. `TrialLogic.enemyPoise` / `enemyPoiseRecovery` read these per enemy.

- **Break action:** on a poise hit to zero with no flare stun, not already staggered and `room.bossPhase ~= true`, the server sets `enemy.state = "Stagger"`, `enemy.staggerLeft = enemy.poiseRecovery`, `enemy.windupLeft = 0`, `enemy.attackStartedAt = -10`, and broadcasts the enemy rows at once. No windup strike fires after the break. When the stagger timer ends the poise pool refills to max and the enemy walks again.
- **Flare and Warden overlap:** a flare stun clears any poise stagger (`staggerLeft = 0`) and refills poise at once; hits during a flare stun that reach zero poise refill poise instead of starting a timer, so the two staggers never add up. A future `room.bossPhase == true` refuses a poise stagger. The Warden kill reel keeps its own `staggerT`; poise uses a separate `poiseStaggerMix`, and `Kill` clears the poise mix, so the two do not fight.
- **Visible client stagger:** `EnemyNet.STATE_STAGGER = 3` carries the server state in the existing 10 Hz enemy rows. `TrialEnemyAnim` dips the body about 0.28 studs (Loam 0.38) with a slight forward lean over the short recovery, eases it back at 0.06 blend, pauses the walk/stride (`poiseHold`) while staggered, and suppresses the strike lunge on a Stagger row. Normal Walk rows fade the mix back to zero.

## Feedback (existing ids only, no new assets)

- `TrialData.Sounds.Counter = "CUT_SFX_Crack"` — existing uploaded id **123733201769741**.
- `TrialData.Sounds.PoiseBreak = "CUT_SFX_Power_Down"` — existing uploaded id **82378711064466**.
- `TrialData.Events.Counter = "Counter"`, `TrialData.Events.PoiseBreak = "PoiseBreak"`; snapshot fields `counter` and `poiseBroken` (`Net.TrialSnapshot`). Event priority is Kill (with flags) > Counter > PoiseBreak > Hit; the client layers both cues if a hit carries both flags.
- `TrialEffects` adds the gold `CounterMark` ring/dot and gold `10.2!` damage numbers through the same feedback path; parry/poise hitstop uses the existing hitstop kinds.

## Specs and balance

- `tests/round116.spec.luau` (wired into `scripts/check.sh`): swing 0.1 s after enemy attack start counters; 0.45 s does not; window/slack boundaries; one-decimal counter damage; poise drains and breaks at 2 / 2 / 3 / 4 hits for Moth / Silt / Loam / Warden; attack in progress is cancelled and state becomes Stagger with zero windup; poise refills after recovery; flare stun and poise stagger do not double up (flare clears stagger/refills poise); boss phase guard; Warden kill reel separation; source wiring and cue configuration.
- Balance model `tests/trial/balance_model.luau` updated with counter damage and poise drains/breaks. `lune run tests/balance.spec.luau` prints `SOLO_FIRST_TIMER_CLEAR_RATE 0.546 (54.6%)` (inside 45-55); cautious 98.3%, bold 52.1%, careless 2.6%; four weak 100% / 97.8% / health 57.3; four good 100% / 100% / hits 1.02 / health 90.1; first-timer health on clear 30.9, 15.18 hits, 454 fails. All checks pass.
- `bash scripts/check.sh`: **exit 0, ALL CHECKS PASSED** (StyLua, selene, sourcemap, luau-lsp, all Lune specs including `round116.spec`, Rojo build, performance budget).

## Studio proof on `build/Place_r116.rbxlx`

Studio Play of Trial One on the built place, cutscene played through; server dev hook used only for `wave 1` resets/heal, with normal client `Swing` actions. Camera type was corrected to `Custom` in the session because the Studio viewport camera had been left `Scriptable` from the earlier menu cutscene flow; no source change was made for that. Zero `[MoveCheck]` warnings.

- **Counter hit:** at client t=739.57 Moth id 0 started Windup; a client Swing fired at t=739.67 (0.10 s later). Server snapshot: `event = Counter`, `counter = true`, `hitId = 0`, `swing = 1`, `health = 100` at t=739.73. Client UI diagnostics: `CounterMark` visible from t=739.74 for about 0.2 s (size 67x67 growing), and the gold damage label read **`10.2!`** at screen (255, 235); hit flash was active.
- **Poise break cancels a swing:** in a later Trial One run, Moth id 8 entered Windup at t=1292.66 (server enemy change state 2), then a counter-window swing at t=1292.74 produced `PoiseBreak` (`poiseBroken = true`, `hitId = 8`) and the enemy row changed **state 2 Windup -> state 3 Stagger** at t=1292.74, then **state 1 Walk** at t=1292.88. The windup ended at 0.08 s instead of its 0.5 s Windup; no strike or Hurt from that Moth followed that Windup (`Hurt` events after are from other enemies). State rows confirm `Stagger` then `Walk`.
- **Body dip, walk pause and fade back:** a separate Moth id 0 poise break (`event = PoiseBreak`, t=1486.94) recorded state 3 Stagger samples at t=1486.97-1487.12 then state 1 Walk from 1487.15. Its Body Y fell from the held 2.04-2.09 to 1.86-1.79 during the stagger, then eased back to 2.18 as the Walk mix faded; the server row stayed fixed at x -6014.92, z 3.4 through the stagger, then walked/attacked again. Earlier run also measured Body Y dip 1.95 -> 1.71 and recovery to 2.10 after state 1.
- **Publish and live stamp:** published BUILD 116 to place `72188282576032` (`universeId 10795591317`, `persistedToCloud: true`). Live join read **BUILD 116** at 1280x901 and 1920x1080 (`~/Pictures/v116_stamp_both_sizes.png`).
- **Weakest thing a player would notice:** when a counter hit also breaks poise, the heavy counter hitstop holds the enemy pose through most of the short Moth stagger, so the body dip is partly hidden; the swing is still cancelled and the PoiseBreak cue still plays.
