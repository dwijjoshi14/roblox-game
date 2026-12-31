# Round 105 bugfix log (BUILD 105): Trial Three run, waves, Soot, Night Bell and clock

After round 104. Place `build/Place_r105.rbxlx`. `scripts/check.sh` exit 0 (ALL CHECKS PASSED). BUILD stamp = 105, pinned in `tests/trial.spec.luau`. Build step 5 of 7 in `docs/design/trial-three.md`. Still behind the build flag and off for players.

## 1. Constants

New shared module `src/shared/TrialThreeRules.luau`, pure constants and helpers at the top, one line each to change:

- `TrialThreeRules.CLOCK_SECONDS = 300` (5:00 clock and clear time)
- `TrialThreeRules.WAVE_1_AT = 20`, `WAVE_2_AT = 95`, `WAVE_3_AT = 170`, `WAVE_4_AT = 235`
- `TrialThreeRules.NIGHT_BELL_AT = 170` (Hearth halves, every Wick Post goes cold)
- `TrialThreeRules.FINAL_WARNING_AT = 270`, `SPAWN_STOP_AT = 270`
- `TrialThreeRules.CLEAR_AT = 300`
- `TrialThreeRules.ALIVE_CAP = 6`, `MAX_PLAYERS = 4`, `EXTRA_PER_BEARER = 2`
- `TrialThreeRules.PURSE = 280`, `TEAM_BONUS = 50`
- `TrialThreeRules.HALF_HEARTH_RADIUS = 2`

`TrialCold` gains `HALF_HEARTH_RADIUS = 2`; `inHearth` and `isLit` take an optional `half` flag and use the 4 x 4 square after the Bell.

## 2. Waves and clock

- Wave starts at 20, 95, 170 and 235. Solo list: wave 1 = 2 Silt + 1 Loam; wave 2 = 1 Soot + 2 Silt + 1 Loam; wave 3 = 3 Soot + 2 Silt + 2 Loam; wave 4 = 2 Soot + 3 Silt + 2 Loam. Solo total 21: 9 Silt, 6 Soot, 6 Loam. Up to 4 Bearers: each extra Bearer adds 1 Silt and 1 Soot to each wave from the wave's extra pool.
- Spawns use the existing timed stream and constant alive cap `TrialLogic.spawnAllowed(wanted, alive, 6)`. Spawns stop at 270. The existing enemy rigs and animation setup are reused; no new rig.
- Warning at 270 plays the final-warning event and toast and prints `[TrialThree] final warning ... spawns=stop server=...`. Clear at 300 calls `clearRoom`; it pays `TrialLogic.clearReward("trial-three", allStanding)` = 280 + 50 team bonus = 330 solo when every Bearer stands, once, through the existing clear card path and `Progress.recordTrialThreeClear`. Fail pays nothing. Trial One and Trial Two payouts are unchanged. No Trial Three Patron Call this round.
- Trial Three def copies the Trial Two lines, HUD, clear and service strings with Trial Three numbers (`+330 MARKS (280 purse + 50 team bonus)`).

## 3. Soot and the Night Bell

- **Soot:** same Silt rig, part set, stats and animations. Body recolored dark (26, 28, 34), marks ember orange (255, 112, 56). In `updateEnemies`, an unstunned Soot walks to the nearest lit Wick Post. At 1.3 studs it snuffs it: `wickLit[post] = false`, lens light and ring turn cold, a 3 second snuff lock starts, a toast says `Soot snuffs Wick Post N. The ring goes cold.` and the console prints `[TrialThree] Soot snuffed Wick Post N at elapsed=...`. With no lit post it chases the Bearer like Silt. The post can be relit with FLARE by the normal ring rule.
- **Night Bell at 170:** shrinks the existing Hearth slab to 4 x 4 and moves the same four gold rim bars to ±2.20 at the same 0.30 height, so the half edge reads like the full one. Clears all four Wick Posts to cold, fires the `NightBell` event, plays a warning bell sound, shows the Wave 3 toast and prints `[TrialThree] Night Bell at elapsed=... hearth=4x4 wicks=0 server=...`. A fresh run resets the Hearth and wicks.
- **Dev readout and hooks:** `cold` now prints `elapsed`, `wave`, `alive`, `spawned`, `half`. New Studio-only hooks: `soot` spawns one Soot at WestGate for the snuff case; `rerun` starts a fresh Trial Three room after a clear for the rerun case.

## 4. Proof cases with real numbers

Studio play on `build/Place_r105.rbxlx` with dev flag on, `t3 on`, grant both earlier trials cleared, menu CONTINUE. Entry printed `[TrialService] Trial Three Lamp Floor on entry: 58 parts, 6 lights, 2 emitters`.

| Case | What was done | Real numbers at end | Result |
| --- | --- | --- | --- |
| 1. Soot snuffs post 2, then relight | FLARE at post 2 (-13, 14): `flares=2 wicks=1 lit=true`. `dev soot` at WestGate: `alive=1`. Soot walked to post 2 in 2.0 s; console `[TrialThree] Soot snuffed Wick Post 2 at elapsed=8.8`. State `wicks=0`, post ring cold. FLARE at the same ring: `flares=1 wicks=1 lit=true` at elapsed 10.2. | `hp=91.0 cold=0.0 drain=false lit=true flares=1 wicks=1 elapsed=10.2` | Snuff reads on screen, ring goes cold, FLARE relights it |
| 2. Wave 1 at 20 | Clock ran naturally from 0. Console `[TrialThree] wave 1 start elapsed=20.0 server=1798754487 pending=3`. | `elapsed=20.3 wave=1 alive=4 spawned=3` | Started at 20.0 against server clock |
| 3. Wave 2 at 95 | `clock 94.7`, waited. Console `[TrialThree] wave 2 start elapsed=95.1 server=1798754488 pending=4`. | `elapsed=95.3 wave=2 alive=6 spawned=5` | Started at 95.1, alive stopped at cap 6 |
| 4. Wave 3 and Night Bell at 170 | `clock 169.7`, waited. Console `[TrialThree] Night Bell at elapsed=170.1 hearth=4x4 wicks=0 server=1798754490` and `[TrialThree] wave 3 start elapsed=170.1 server=1798754490 pending=7`. Server geometry: `Hearth size=(4.00,0.12,4.00)`, `HearthRimN/S pos z=±2.20 size=(4.40,0.30,0.22)`, `HearthRimW/E pos x=±2.20 size=(0.22,0.30,4.40)`. | `elapsed=170.5 wave=3 alive=6 half=true`; state after 0.7 s `wicks=0 half=true` | Bell rang at 170.1, Hearth 4 x 4, raised gold rim visible, all wicks cold |
| 5. Wave 4 at 235 | `clock 234.7`, waited. Console `[TrialThree] wave 4 start elapsed=235.1 server=1798754492 pending=7`. | `elapsed=235.5 wave=4 alive=6 half=true` | Started at 235.1 |
| 6. Warning at 270 | `clock 269.7`, waited. Console `[TrialThree] final warning at elapsed=270.0 spawns=stop server=1798754494`. After 0.8 s `spawned=5` unchanged, `alive=6`. | `elapsed=271.0 wave=4 alive=6 spawned=5 half=true` | Warning at 270, spawns stopped |
| 7. Clean clear at 300 | `clock 299.5`, waited. Console `[TrialThree] clear elapsed=300.0 reward=330 marks=370 t3clears=1`. Progress before `marks=40 t3clears=0 t3best=0.0`; after `marks=370 t3clears=1 t3best=300.0` (+330). After 4.5 s more: `marks=370 t3clears=1 t3best=300.0`. | `marks=370 clears=1 t3clears=1 t3best=300.0 last=clear` | Paid 330 once, no second payout |
| 8. Rerun then fail | `dev rerun` -> `rerun started elapsed=0.0 alive=0`. At start `marks=370 t3clears=1`. Placed at (10, 0), `health 5`; Cold drained to death: probe `flow=Menu`, progress `last=fail`, `marks=370 t3clears=1 t3best=300.0`, `cold` read `false no trial`. | `marks=370 t3clears=1 last=fail` | Rerun paid nothing; fail pays nothing; cannot pay twice |

Alive count across every poll in the first run peaked at 6 (`alive max seen in first run: 6`); wave pending counts 3 + 4 + 7 + 7 = 21 match the solo enemy list.

Console lines from the same run:

- `[TrialThree] Soot snuffed Wick Post 2 at elapsed=8.8`
- `[TrialThree] wave 1 start elapsed=20.0 server=1798754487 pending=3`
- `[TrialThree] wave 2 start elapsed=95.1 server=1798754488 pending=4`
- `[TrialThree] Night Bell at elapsed=170.1 hearth=4x4 wicks=0 server=1798754490`
- `[TrialThree] wave 3 start elapsed=170.1 server=1798754490 pending=7`
- `[TrialThree] wave 4 start elapsed=235.1 server=1798754492 pending=7`
- `[TrialThree] final warning at elapsed=270.0 spawns=stop server=1798754494`
- `[TrialThree] clear elapsed=300.0 reward=330 marks=370 t3clears=1`

## 5. Counts, tests, build and publish

- Counts unchanged: arena full wave 170 parts / 12 lights; Trial Two full wave 194 / 12; train static 102 parts / 8 lights / 3 emitters / 15 textures; Lamp Floor static 58 parts / 6 lights / 2 emitters / 12 textures; Lamp Floor full wave 138 parts / 6 lights / 2 emitters (cap 139 parts, 10 lights, 3 emitters; 138 = 58 static + 2 Loam rigs (32) + 4 Silt/Soot rigs (48)); train full wave 230 / 8 / 3.
- `tests/trial.spec.luau` gains Trial Three checks: constants, solo wave list 21 with 9 Silt / 6 Soot / 6 Loam, alive cap 6 via `spawnAllowed`, clear reward 330 solo / 280 not all standing, Night Bell half Hearth and wick reset logic, Soot def/look, and the full-wave Lamp Floor budget. `tests/trial/one_support.luau` counts 58 static and 138 full wave. `scripts/check.sh` exit 0.
- `build/Place_r105.rbxlx` published as BUILD 105 to MERIDIAN; `persistedToCloud` true; placeId 72188282576032. Stamp read at 1280x901 and 1920x1080 in the live client (`~/Pictures/v105_stamp_both_sizes.png`).

## Weakest thing a player would notice

Soot uses the Silt body with only a dark recolor and ember marks. In a mixed wave it reads as Silt until the ember marks turn toward your wick.
