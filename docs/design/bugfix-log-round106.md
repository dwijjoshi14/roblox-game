# Round 106 bugfix log (BUILD 106): Trial Two burning-platform rework

After round 105. Place `build/Place_r106.rbxlx`. `scripts/check.sh` exit 0 (ALL CHECKS PASSED). BUILD stamp = 106, pinned in `tests/trial.spec.luau`. Plan and rules: `docs/design/trial-two-rework.md`. Rework is behind `Config.BuildTrialTwoRework = false` and Studio dev gate `t2 on`; off for players. Trial One and Trial Three are unchanged.

## 1. What changed

- New shared pure module `src/shared/TrialTwoRunRules.luau`: named constants and helpers (`fireXAt`, `panelLeft`, `panelDropAt`, `panelWarnAt`, `fireAtDoor`, `runProgress`, `clearMarks`).
- New server module `src/server/TrialTwoRun.luau`: builds `TrialTwoRunSet` under the existing `TrialTwoSet` folder with 8 floor panels (7 x 0.4 x 10) and a 3-part Neon fire wall. No new lights, emitters, textures or meshes. `activate` hides `NearFloor`, `FarFloor`, `EvenSpan`, `NearStripe`, `FarStripe` and resets the run; `deactivate` removes the run folder and restores the deck; `setFire`, `warnPanel` (hot orange Neon), `dropPanel` (collision off, transparent, falls 12 studs) move the pieces.
- `src/server/Services/TrialService.luau`: new `trialTwoReworkOpen()`, room fields `twoRework`, `runFireX`, `panelWarned`, `panelDropped`, `runGroups`, `activeTickTwoRun` branch before the legacy Trial Two tick, rework spawn at x -26, fire contact / fall / enemy fail logging, door clear only at deck height (`DOOR_CLEAR_MAX_Y = 6`) when every active Bearer is at x >= 28, rework clear pays 200 + 40 team once and skips Even Span toll, Patron Call and aftermath. Legacy Trial Two code path stays intact when the flag is off.
- `src/server/TrialSet.luau`: 12 data-only run spawn points `RunA..RunL` in the lane (no parts). `src/shared/TextData.luau`: `TrialTwo.Lines.Fire` and `RunStart`. Enemy zone check is bypassed on the rework path so Silt and Loam attack across the lane; the fire removes enemies it passes.
- Studio-only dev hooks: `t2 on/off` (attribute gate), `rerun2` (fresh rework room; closes any live one first), `run` (hp, elapsed, x, y, fireX, doorX, warned, dropped, panel2 state, alive, spawned, groups, swing, hitId, phase, rework, runParts, runLights).
- Three defects found and fixed during Studio proof: `liveHandles` compared the wrong parent and rebuilt the run folder every tick (parts never moved); the start mark sat on the panel edge and slid off (moved to -26, run length 54); an elevated root could trigger the door clear (added deck-height gate).

## 2. Constants

- `FIRE_SPEED = 5.5` studs/s, `FIRE_GRACE_SECONDS = 1.5`, `FIRE_START_X = -31`, `FIRE_CATCH_MARGIN = 0.8`
- `PANEL_LEAD_SECONDS = 1.5`, `PANEL_COUNT = 8`, `PANEL_LENGTH = 7`, `PANEL_FIRST_X = -28`, `PANEL_Z_CENTER = 4`, `PANEL_Z_SIZE = 10`
- `RUN_LENGTH = 54`, `START_X = -26`, `DOOR_X = 28`, `DOOR_CLEAR_MAX_Y = 6`
- `ALIVE_CAP = 6`, `HEALTH = 100`, `PURSE = 200`, `TEAM_BONUS = 40`, `MAX_PLAYERS = 4`
- `SILT_COUNT = 8`, `LOAM_COUNT = 4`; four groups of 2 Silt + 1 Loam at trigger x -26, -14, -2, 10.

## 3. Proof cases with real numbers

Studio play on `build/Place_r106.rbxlx`, dev flag on, `t2 on`, grant `{ hub = true, clearTrialOne = true }`, menu CONTINUE entered Trial Two (`flow=Playing`, timer 4:29, `rework=true runParts=11 runLights=0`). Each case used `rerun2` for a fresh rework room. No screenshots were used for proof.

| Case | What was done | Real numbers at end | Result |
| --- | --- | --- | --- |
| 1. Budget on the live set | Fresh rework room, server count of `TrialTwoSet` excluding enemy Models. | `t2 deck+run parts=61 runParts=11 lights=12 runLights=0 emitters=3 textures=10`; worst wave 61 + 6 Loam x 16 = 157 <= 194. | Under part cap; lights and emitters unchanged |
| 2. Fire front speed over 10 s | Held the root at x 27.4, y 8 while the front rolled; one server loop read `run` at start and end. | `startElapsed=1.60 startFireX=-30.40 endElapsed=11.60 endFireX=24.50 dt=10.00 dFireX=54.90 speed=5.490 studs/s maxAlive=6`; end state `warned=8 dropped=8 phase=Active` | 54.90 studs in 10.00 s = 5.49 studs/s (0.1-stud readout rounding; tuned 5.5) |
| 3. Panel 2 warning to drop | Waited on panel 5 at (3, 4), polled `panel2` and server geometry. | Console `panel 2 warning elapsed=1.9 dropAt=3.32 lead=1.50`, `panel 2 dropped elapsed=3.4`; warning time 1.50 s. Warn geometry `y=-0.20 collide=true transparency=0.00 neon=true`; drop geometry `y=-12.20 collide=false transparency=1.00 neon=true`. | 1.5 s warning, hot Neon, then collision off and fell 12 studs |
| 4. Dodge, swing and melee while moving | Live run, dodge `{x=1,z=0}` from x -15; later swung while moving x -10.5 to -10.2. | Dodge: elapsed 0.5 `x=-15.0` -> elapsed 1.0 `x=-7.0` (8 studs). Swing: `swing=1 hitId=2 phase=Active` at elapsed 3.0, `x=-10.2`, `fireX=-22.7`, `alive=6`. | Server moved dodge step and registered melee hit while the room and root kept moving |
| 5. Death by fire | Placed on panel 1 at (-27, 4), health 100, no movement. | Console `fire kill elapsed=2.1 x=-27.0 fireX=-27.7`, `fail elapsed=2.1 line="The fire takes the car."`; probe `flow=Menu hudhp=1`; run `false no trial`. | Fire contact killed at 2.1 s |
| 6. Death by falling | Placed off the panel lane at (0, 14), health 100. | Console `fall kill elapsed=0.8 x=0.0 y=-10.2`, `fail elapsed=0.8 line="You went over the platform edge."`; run `false no trial`. | Fell through hidden deck at 0.8 s |
| 7. Death by enemy while running | Placed at (-4, 4) next to the first Loam, `health 5`. | Console `enemy kill elapsed=1.3 kind=Silt amount=9 hp=0`, `fail elapsed=1.3 line="Your feet gave. The count closes over you."`; probe `flow=Menu hudhp=1`; run `false no trial`. | Enemy hit took the last 5 health at 1.3 s; no fire or fall line |
| 8. Clean clear pays once | Fresh room, progress before `marks=100 t2clears=0 t2best=0.0`; placed at (28.2, 4) at the door, waited 3 s. | Console `door reached elapsed=0.4 x=28.2`, `clear elapsed=0.4 reward=240 marks=340 t2clears=1 best=0.4`. After: `marks=340 t2clears=1 t2best=0.4 last=clear`. After +3 s: unchanged `marks=340 t2clears=1 t2best=0.4`. | Paid +240 once, no Patron Call, no second payout |
| 9. Flag off | `t2 off`, then `rerun2`. | `trial two run dev flag off`; `rerun2 -> false trial two run flag off`. | Rework refuses to start outside the flag |

Console lines from the same run:

- `[TrialTwo] panel 2 warning elapsed=1.9 dropAt=3.32 lead=1.50`
- `[TrialTwo] panel 2 dropped elapsed=3.4`
- `[TrialTwo] fire kill elapsed=2.1 x=-27.0 fireX=-27.7`
- `[TrialTwo] fall kill elapsed=0.8 x=0.0 y=-10.2`
- `[TrialTwo] enemy kill elapsed=1.3 kind=Silt amount=9 hp=0`
- `[TrialTwo] door reached elapsed=0.4 x=28.2`
- `[TrialTwo] clear elapsed=0.4 reward=240 marks=340 t2clears=1 best=0.4`
- `[TrialTwo] fail elapsed=2.1 line="The fire takes the car."`
- `[TrialTwo] fail elapsed=0.8 line="You went over the platform edge."`
- `[TrialTwo] fail elapsed=1.3 line="Your feet gave. The count closes over you."`

## 4. Counts, tests, build and publish

- Legacy counts unchanged (`scripts/check.sh` exit 0): arena full wave 170 parts / 12 lights / 3 emitters; Trial Two legacy full wave 194 / 12 / 3; train static 102 / 8 / 3 / 15 textures; Lamp Floor static 58 / 6 / 2 / 12 textures; Lamp Floor full wave 138 / 6 / 2; train full wave 230 / 8 / 3. Runtime rework set: 61 static parts, 12 lights, 3 emitters, 10 existing textures.
- `tests/trial.spec.luau` gains Round 106 checks: constants (speed, grace, lead, run length 54, start -26, door 28, clear height 6, panel count/length, cap, health, purse, counts), 4 groups = 8 Silt + 4 Loam, fire and panel timing helpers, clear pay 240/200, budget 50 + 11 = 61 and 61 + 96 = 157 <= 194, off build flag, Studio gate/dev hooks, `liveHandles` parent check, fire/fall/enemy logs, run points and Fire line. `tests/trial/one_support.luau` still prints the old counts. `scripts/check.sh` exit 0.
- `build/Place_r106.rbxlx` published as BUILD 106 to MERIDIAN; `persistedToCloud` true; placeId 72188282576032; Studio title reads MERIDIAN. Stamp read BUILD 106 at both captured sizes (`~/Pictures/v106_stamp_both_sizes.png`).
- Phone frame time was not re-measured this round; last valid p95 is 17.86 ms (round 93). The run adds no lights, emitters, textures or meshes; cut order is in the plan doc.

## Weakest thing a player would notice

The fire is three flat Neon sheets with no light, smoke or sound of its own, so it reads as a moving orange wall rather than living flame.
