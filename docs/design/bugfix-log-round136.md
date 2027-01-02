# Round 136 bugfix log (BUILD 133): Trial Three Cut Line

Round 136 stops the Trial Three heavy-dodger kite without nerfing the player.
The Conductor now keeps the line and the floor in phase 2 and 3: every dodge
marks a cold blue lane for 3.0 seconds, and a second dodge inside that mark is
cut for 38 base damage (scaled by room seats). The average player barely dodges
the Conductor, so the change lands on the heavy dodger and leaves the average
band almost unchanged. No payouts, gift numbers, Trials One and Two, the part
and light ceilings, the phone budget or the Trial One 1:30 timer changed. Round
135's slow wave-1 fire is untouched.

## 1. What the arena answers today

- **Arena:** 44 x 44 open floor with gameplay bounds at x/z +/-21.2. No cover
  except the small kiosk and the four Wick Post shafts.
- **Cold:** outside lit ground, after 3 s grace, drains 4 health/s. The Hearth
  is 8 x 8 at centre (radius 4) and shrinks to 4 x 4 (radius 2) at Night Bell
  (170 s).
- **Wick Posts:** four posts at (+/-14, +/-14). A FLARE spent in a post's 1.7
  stud ring lights it for 25 s and gives a 7 stud safe pool. Soot can snuff a
  lit post; all posts are cold after Night Bell. The balance model assumes no
  wick lighting.
- **Conductor reach:** 600 HP solo, move speed 5.0 / 5.8 / 7.0 studs/s, stops
  6.5 from his target and is clamped 2.5 inside the room bounds. His attacks are
  anchored to the windup origin. He cannot reach past arc range 7.5-8.5, line
  length 16-18 or ring radius 8.5-10.5. Phase 3 cadence is 0.3 s.
- **Why it kites:** the model player moves at 15.5 studs/s (real base walk is
  24). Every attack tell is outrun or dodged. The heavy dodger takes about 4.7
  wave hits and almost no boss hits, clearing with about 70 health; the boss
  stays near the centre and both successful profiles run 98-99% of ticks.

## 2. Change: The Cut Line

- **Rule:** in Conductor phase 2 and 3, every real dodge starts a line mark for
  `BossData.LineCut.Window` 3.0 s. A second real dodge while the mark is live
  deals `BossData.lineCutDamage(seats)` = 38 base damage (38 / 44 / 49 / 55 for
  1 / 2 / 3 / 4 seats). The mark is refreshed by the second dodge too, so
  dodge-spam keeps cutting; a 3 s rest clears it. Phase 1 has no mark or cut.
- **Server:** `Combat.handleDodge` owns the trigger after a real, accepted
  dodge (clear space, cooldown and swing lock all passed). The cut calls the
  existing `damageBearer` path with `BossData.Id` and is not cancelled by dodge
  i-frames: it is the marked floor, not the baton strike. The mark lane geometry
  is server-owned: a 12 x 4.8 stud lane starting at the dodge point along the
  dodge direction (`MarkLength` 12.0, `MarkHalfWidth` 2.4). `Room`/`Trial` hold
  the mark and cut timers; `Snapshot` pauses them with the room clock and sends
  `lineMarked`, `lineMarkX/Y/Z`, `lineMarkDirX/Z`, `lineMarkEndsAt` and
  `lineCutEndsAt`.
- **Tell:** one new flat Neon part, `BossCutLineTell` (14 tell parts total, 28
  boss parts with the 14 mesh body). While marked the lane is cold blue
  `#7FB8FF`, pulsing softly. On the second dodge the lane flashes gold `#FFC857`
  for 0.35 s while the cut lands. A new HUD row under the boss bar reads
  `LINE MARKED  //  N.N s` in cold blue, then `LINE CUT` in gold. The boss bar
  is 252 wide inside the 568-wide phone layout, and the row uses TextSize 10
  Code, same alignment as the phase label.
- **Copy:** phase 2 and 3 lines in `TrialData.TrialThree.Lines` and `BossData`
  now say `Dodge twice in 3 s and the line cuts.`
- **Budget:** worst Trial Three wave 140 + 28 = **168 parts** (under the 170 cap),
  lights 7 + 1 = **8** (under 12), emitters 3, beams 0. No new lights, emitters
  or beams; the one added part is the cut-line tell.

## 3. Model inputs: real code constants vs guesses

**Real code constants:** `BossData.LineCut` (`PhaseFrom` 2, `Window` 3.0,
`Damage` 38, `MarkLength` 12.0, `MarkHalfWidth` 2.4, `CutFlashSeconds` 0.35),
`BossData.lineCutActive`, `BossData.lineCutDamage`, `TrialThreeRules` waves,
`TrialCold`, `BossData` phases, attacks, HP, seat scaling and Last Train
numbers, `TrialData.Dodge`.

**Guesses (unchanged policy, stated in the spec output):** player pathing and
kiting policy, reaction delay to boss tells, manual telegraph evasion, holding
the Hearth (no Wick Ring lighting, flares unused in Trial Three), saving Last
Train as a phase 3 finisher, profile speed 15.5 studs/s, no enemy body
blocking, no client latency or knockback travel. The Cut Line follows the
`BossData` constants: dodges come only from the profile's existing dodge
policy; no extra line-avoidance policy was added.

## 4. Before and after (1,000 seeded solo runs per profile)

| Profile | Before (BUILD 132) | After (BUILD 133) | Band |
| --- | --- | --- | --- |
| Cautious (heavy dodger) | 99.4% | **83.2%** | 78-88% |
| FirstTimer (average) | 30.2% | **29.5%** | 25-35% |
| Bold | 6.0% | 6.0% | - |
| Careless | 3.7% | 3.5% | - |

After detail: Cautious clears with 52.3 health left on average, 4.80 hits
taken, 18.61 dodges; its 168 fails are 166 Conductor, 1 Loam, 1 Silt. FirstTimer
clears with 27.4 health left, 10.00 hits taken, 2.64 dodges; fails are 296
Conductor, 255 Loam, 108 Silt, 45 Soot, 1 Cold. Trial One stays 83.1 / 54.8 /
52.1 / 2.7 and Trial Two stays 82.1 / 47.9 / 70.5 / 0.3.

## 5. Specs and checks

- `tests/trial/balance_model.luau`: models The Cut Line from `BossData` after
  each real boss-phase dodge; the phase 2/3 mark and damage are real constants.
- `tests/balance.spec.luau`: Trial Three heavy band 78-88%, average band
  25-35%, Cut Line constant checks, model-input line `LineCut=38/3.0s`, and the
  Round 136 before/after table. Both Trial Three bands pass.
- `tests/trial.spec.luau`: Round 136 checks for constants, server wiring,
  snapshot/Net fields, the cold blue/gold tell, HUD row and 168/8 budget.
- `tests/round126.spec.luau` and `tests/round127.spec.luau`: carry-forward rig
  budget pins updated to 14 tells / 28 parts / 168 worst wave. BUILD pins carry
  forward to 133 across the round specs and `tests/trial.spec.luau`.
- `tests/combat.spec.luau` and `tests/round130.spec.luau`: dodge-body slice now
  ends at the forwarded `damageBearer = function(` definition; their dodge
  assertions are unchanged.
- `bash scripts/check.sh`: **exit 0, ALL CHECKS PASSED** (format, lint, types,
  all Lune specs including 1,000 seeded runs per profile, Rojo build and
  performance budget). Not tested: live Studio play, live publish, real phone
  568 width, four-player Trial Three rooms, Wick Post/flare play, Soot
  snuffing, or player latency/camera.

## 6. Files changed

`src/shared/BossData.luau`, `src/shared/TrialData.luau`, `src/shared/Net.luau`,
`src/shared/BuildInfo.luau`, `src/server/Trial/Combat.luau`,
`src/server/Trial/Hub.luau`, `src/server/Trial/Rooms.luau`,
`src/server/Trial/Snapshot.luau`, `src/client/Trial/BossView.luau`,
`tests/trial/balance_model.luau`, `tests/balance.spec.luau`,
`tests/trial.spec.luau`, `tests/combat.spec.luau`,
`tests/round120.spec.luau`, `tests/round121.spec.luau`,
`tests/round123.spec.luau`, `tests/round124.spec.luau`,
`tests/round125.spec.luau`, `tests/round126.spec.luau`,
`tests/round127.spec.luau`, `tests/round128.spec.luau`,
`tests/round130.spec.luau`, `docs/STATE.md`, this log.
