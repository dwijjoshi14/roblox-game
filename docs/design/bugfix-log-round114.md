# Round 114 bugfix log (BUILD 114): BAL-01 Trial One solo clear rate back to 51.1%

After round 113 (NET-01). Place `build/Place_r114.rbxlx`. `scripts/check.sh` exit 0 (ALL CHECKS PASSED). BUILD stamp = 114, pinned in `tests/trial.spec.luau`.

## 1. Knob changed

One game knob changed; Trial One stays at 1:30, the clear purse stays 120 Marks plus 25 team bonus, and Trial Two, Trial Three, save fields and room logic are untouched.

| Knob | Old | New | Source |
| --- | ---: | ---: | --- |
| `TrialData.Moth.Health` | 20 | 30 | `src/shared/TrialData.luau` |

Moth damage (8), windup (0.5 s), cooldown (1.6 s), speed (11) and attack range (3.0) are unchanged. At 30 health a Moth takes 3 plain baton hits (10 / 10 / 20), 3 Coupling Hook hits (13 / 13 / 26) and still 2 Iron Baton hits (15 / 15), the same hits-to-kill as Silt (30 health). Loam stays at 40. Player baton and dodge timings are unchanged.

## 2. Model

`tests/trial/balance_model.luau` is a deterministic, seeded headless model of Trial One (0.1 s tick, 1,000 solo runs per profile, 400 four-Bearer runs per room profile). It now runs the real dodge rules through `TrialLogic`:

- One dodge attempt per enemy windup, only when a strike is about to land; a successful dodge rolls the best open lane (normal walking paused during 0.24 s travel, i-frame window checked at strike time, recovery blocks swings, 0.90 s cooldown between dodges). Dodges and grazes (strikes avoided inside the i-frame window) are counted.
- Solo profiles: Cautious, Average (FirstTimer) and Bold. Four-player profiles remain Weak and Good; Careless is the solo floor check.
- Existing bands kept: first-timer clear 45-55%, health on clear 20-45, careless 1-30%, four weak clear >= 90% / all standing >= 75% / health >= 25, four good clear >= 95% / all standing >= 85% / hits >= 1.0 / health <= 92.

### Real inputs and where they come from

All game numbers are read from `src/shared/TrialData.luau` and `src/shared/TrialLogic.luau`; none are guessed:

| Number | Value | Source |
| --- | --- | --- |
| Clock | 90 s (1:30) | `TrialData.Clock.Seconds` |
| Waves (solo) | 4/6/7/8 at 12/29/46/70 s; gaps 12/17/17/24; 25 enemies | `TrialData.Waves`, `TrialLogic.waveCount` |
| Alive cap / extra Bearers | 8; +2 enemies per extra Bearer; 49 in a four-Bearer room | `TrialData.MaxAlive`, `TrialLogic.waveCount` |
| Silt | 30 hp, 9 damage, speed 8, windup 0.6 s, cooldown 2.0 s, range 3.2 | `TrialData.Silt` |
| Loam | 40 hp, 15 damage, speed 5.5, windup 1.0 s, cooldown 2.4 s, range 3.4 | `TrialData.TrialOne.Loam` |
| Moth | 30 hp (was 20), 8 damage, speed 11, windup 0.5 s, cooldown 1.6 s, range 3.0 | `TrialData.Moth` |
| Player | 100 health; hit recovery 0.10 s (absorbs hits inside one tick) | `TrialData.Health.Max`, `TrialData.Knockback.HurtRecovery` |
| Baton | 10 damage (Iron 15, Hook 13); swing cooldown 0.6/0.6/1.1 s, swing 3 double damage, chain window 0.30 s, reach 6/6/7.5 | `TrialData.Baton`, `TrialData.Tool` |
| Dodge | 8 studs travel, 0.24 s travel, i-frames 0.03-0.20 s (0.17 s window), 0.18 s recovery, 0.90 s cooldown, 1.2 stud edge margin | `TrialData.Dodge`, `TrialLogic.canDodge/dodgeBusy/dodgeInvulnerable/dodgeTravel/boundsRoom` |
| Flares | 3 carried + 2 in the search bag, 3 s stun, radius 15 | `TrialData.Flare`, `TrialData.Search.Spots` |
| Bandages | kiosk max 1 (price 20) + 1 in the seats, heal 30 | `TrialData.Bandage`, `TrialData.Search.Spots` |
| Search | reach 10; rack (hook), seats (bandage), cabinet (30 Marks), bag (2 flares) | `TrialData.Search`, `TrialTrain` spots |
| Clear payout | 120 Marks + 25 team bonus (unchanged) | `TrialData.Purse`, `TrialData.TeamBonus` |
| Arena | carriage bounds, spawn points and search-spot XZ | `TrialTrain.points`, `TrialService` carriage limits |

Spec input line: `model inputs: clock=90s waves=[4/6/7/8] at=[12/29/46/70] gaps=[12/17/17/24] enemyHP=Silt 30/Loam 40/Moth 30 dodge=window 0.17s (0.03-0.20)/cooldown 0.90s/step 8.0 baton=10 chain=0.6/0.6/1.1 flares=3+bag 2 bandages=kiosk 1+seats 1 (heal 30)`.

### Player skill assumptions (not game constants)

The model's game mechanics are real; the player's skill is estimated. Profiles set how often a swing at an enemy in reach misses (whiff), how often the player tries to dodge a visible strike tell and how long before the strike it reacts, movement reaction time and speed, distance kept while fighting, attack distance, health to heal at, flare policy and strafing. Values used for the reported spread:

| Profile | Whiff | Dodge chance | Dodge lead | Reaction | Keep-away | Bandage at | Strafe |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| Cautious | 0.12 | 0.95 | 0.20 s | 0.30 s | 4.6 | 70 | yes |
| Average (FirstTimer) | 0.16 | 0.10 | 0.20 s | 0.35 s | 4.1 | 55 | no |
| Bold | 0.12 | 0.05 | 0.10 s | 0.35 s | 3.2 | 45 | no |

All solo profiles use the plain baton (no Iron Baton purchase), search all four spots in the calm window, use smart flares and start searching at 1.2 s. The model also assumes no client latency, camera or animation locks, pause, kiosk UI time, knockback travel or other players' bodies.

## 3. Numbers before and after

Model drift: round 48 added `HurtRecovery = 0.10` (one-tick hit absorption) to the model, which lifted the old first-timer model from about 50.4% to 59.3%; the rate was never re-tuned after that.

| Model | Moth health | Average / first-timer | Cautious | Bold |
| --- | ---: | ---: | ---: | ---: |
| Before round (old model, no dodge modeled) | 20 | 59.3% | not reported | not reported |
| Extended model, before game knob | 20 | 73.1% | 99.7% | 71.8% |
| Extended model, after game knob (this round) | 30 | **51.1%** | **98.1%** | **43.7%** |

Final spec output for the canonical solo first-timer: 1,000 runs, clear **51.1%**, health on clear 29.8 (p10 6, p50 26, p90 60), 15.45 hits taken (13.51 on clears), 5.00 flares used (3 carried + 2 from the bag), 1.99 bandages, 3.59 dodges, 0.75 grazes, 4.00 searches; 489 fails (36 in wave 3, 453 in wave 4; Loam 247, Moth 76, Silt 166). Other bands: careless 1.3%; four weak 100% room clear / 97.0% all standing / health 55.7; four good 100% room clear / 100% all standing / 1.02 hits / health 90.1.

Spec prints `SOLO_FIRST_TIMER_CLEAR_RATE 0.511 (51.1%)`, `solo skill spread: cautious 98.1%, average 51.1%, bold 43.7%`, and asserts the first-timer rate is inside 0.45-0.55. It also asserts the solo waves and 90 s clock, that dodges and grazes are modeled, that cautious clears at least as often as bold, that the model's wave lists match `TrialLogic.waveCount` (25 solo and 49 four-Bearer enemies), and that all four search spots are found.

## 4. Assumption that can break the prediction

The prediction assumes the average first-timer plays like the FirstTimer profile above. The biggest break is utility use: if a real first-timer **never dodges**, the model clear rate falls to **35.7%**; **never uses a flare**, **25.5%**; **never bandages**, **5.3%**; **never dodges and never uses a flare**, **15.2%**. These probes used the same Moth 30 build. A player who also misses the search bag (2 flares and 1 bandage) or skips search will do worse than 51.1%. In the other direction, a player who finds the Coupling Hook, buys the Iron Baton (both Moths and Silts die in 2 hits again) or lands more swings and dodges more than 10% of tells can finish above 55%. The profile's dodge rate (10% of visible strike tells), 0.2 s dodge lead, 16% whiff and heal at 55 health are model estimates, not measured player data.

## 5. Spec and check

- `src/shared/TrialData.luau`: `Moth.Health` 20 -> 30 with a round 114 comment.
- `tests/trial/balance_model.luau`: dodge rules, hit absorption, Cautious/Bold profiles, dodges and grazes counters, `flarePolicy = "never"` probe branch.
- `tests/balance.spec.luau`: 45-55 band assertion and failure outside it, skill spread print, model-input print, real-input and wave-list assertions.
- `tests/trial/one_core.luau`: Moth numbers updated to 30 health, 3 baton hits, 3 hook hits and 2 Iron Baton hits; full-chain check still drops Silt and Moth.
- `tests/trial.spec.luau` pins BUILD 114; `src/shared/BuildInfo.luau` is `Number = 114`.
- `scripts/check.sh` exit 0 (ALL CHECKS PASSED): StyLua, selene, luau-lsp analyze, all Lune specs, Rojo build and performance budget check.

## 6. Studio proof

- **Trial One play** (Studio Play on `build/Place_r114.rbxlx`, cutscene played through to Trial One with the 1:30 clock, plain baton, no dev-hook wave skips): the legal-speed bot played through the normal `Net.TrialAction` remotes and reached **TRIAL FAILED at 67.7 s** (wave 3 window), with 44 swings, 17 dodges, 3 flares, 10 bandage requests, 19 hits taken and hp 1. The fail returned to Menu showing `NOT YET CLEARED`, `MARKS 0`, `BUILD 114` (`~/Pictures/RobloxPlaytestScreens/r114_play_result.png`). Console had zero `[MoveCheck]` warnings.
- **Live numbers in the running place**: Studio server `execute_luau` read `BUILD 114 MothHealth 30 MothDamage 8 MothWindup 0.50 SiltHealth 30 LoamHealth 40`; Studio Edit read `Clock 90 Purse 120 TeamBonus 25 MothHealth 30 SiltHealth 30 LoamHealth 40 FlareCount 3 BandageHeal 30 BandageMax 1`.
- **Publish**: `build/Place_r114.rbxlx` published to MERIDIAN (placeId `72188282576032`, universe `10795591317`); Studio MCP `list_roblox_studios` reports `file: Place_r114.rbxlx`, `name: MERIDIAN (placeId: 72188282576032)`, `placeId: 72188282576032`, `universeId: 10795591317`, `persistedToCloud: true`.
- **Live join stamp**: read `BUILD 114` on place `72188282576032` at 1280x901 and 1920x1080 (`~/Pictures/v114_stamp_both_sizes.png`).

## Model trust note (round 115)

The least trusted part of the model is the high-dodge payoff: cautious clears 98.1% while the average first-timer clears 51.1%, so the model is probably too kind to a player who dodges often (dodge timing, i-frame grazing and enemy re-targeting after a dodge). A later round should tighten that part before trusting the cautious profile.

## Weakest thing a player would notice

Without the Coupling Hook or Iron Baton, a Moth now takes a third baton swing (30 health instead of 20), so the fast, weaving Moth feels noticeably tankier for a new player who has not upgraded their weapon.
