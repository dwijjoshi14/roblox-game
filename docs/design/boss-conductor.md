# The Conductor: boss design notes (Round 126, BOS-01; updated Round 127)

> **Round 127 update (BUILD 127):** The Conductor now has a real mesh body and frame set. `blender/conductor_assets.py` builds 14 MeshParts (12,668 triangles) in Blender 4.2.9; they are imported and committed as `assets/models/Conductor.rbxmx`. The chosen rig is a **compact rig** (14 MeshParts + 13 tell parts = 27 parts, 1 light, 0 emitters, 0 beams; worst wave 140 + 27 = 167 <= 170). Frames live in `src/shared/ConductorRig.luau`: Idle breathing, Walk, Turn, Baton raise, Baton strike, Coat off, Stagger and Death, plus one frame set per attack timed to its existing tell and recovery. Phase 3 plays the coat-off beat, hides the coat after 0.55 s and tints the arms to rolled shirt sleeves; the watch chain stays gold. See `docs/design/boss-art-note-round127.md` and `docs/design/bugfix-log-round127.md`. Damage, seat scaling, gifts and payout are unchanged.

The Conductor is MERIDIAN's first real boss. He runs the Line and is the reason the trials exist. He was once a Bearer and now calls the tune. He is a person, not a monster: a slim figure in a long navy coat, cap and white gloves, carrying a gold baton and one cold blue light. His calm is the point. He reads you in phase 1, calls the line in phase 2, and in phase 3 he takes his coat off and stops being calm.

The brief named the combat and skill design doc, the art bible and the Trial Three notes. `docs/design` has no standalone combat and skill design doc. This round read `docs/roadmap/GAME_VISION_AND_ART_BIBLE.md`, `docs/design/trial-three.md`, `docs/design/trial-two-manhwa.md`, `docs/orv/05-visuals.md` and the BOS-01 rows in `docs/roadmap/IMPLEMENTATION_ROADMAP.md` and `docs/roadmap/FREEBUFF_MASTER_ROADMAP.md`.

## 1. Placement: Trial Three ending

Chosen: **the Conductor closes Trial Three "The Lamp Floor"**. He is not a separate arena.

Why:

- The Lamp Floor is the square room under Pier Nine where the line keeps its lamps. The Conductor's arrival at 4:10 (250 s) turns the last 50 seconds of the trial into the boss beat. Wave 4 (THE FLOOD, 235 s) spawns its last enemies, then the boss takes the floor at 250 s, clears stragglers and stops new waves. There is no clock clear any more.
- One room, one set, one budget. A separate arena would need another 58-part set and another teleport door for a fight whose whole point is that the player already stands on his floor.
- `Config.BuildLampFloor` turns **on** this round. Trial Three opens once Trial One and Trial Two are cleared, so the boss and the ending are reachable in a normal run.
- `TrialThreeRules.CLEAR_AT = 300` stays as the run clock budget. `TrialThreeRules.BOSS_AT = 250` replaces it as the clear trigger: only the Conductor's death calls `clearRoom`.

Server wiring: `Boss.tick(room, dt)` runs from `Waves.luau` while the room is Active. `Boss.enter` sets `room.bossPhase = true`, marks `room.bossDefeated = false`, clears pending spawns and enemies, and calls `roomSay` with `TrialData.TrialThree.Lines.BossIn`. `Patrons.clearRoom` refuses to pay Trial Three unless `room.bossDefeated == true`.

## 2. How he looks and moves

- **Silhouette:** slim person height, long navy coat with a coat tail, cap and brim, white gloves, pale face, gold baton with one cold blue `PointLight`. Built client-side in `src/client/Trial/BossView.luau` from server snapshots. 12 body parts, no emitters, no beams.
- **Manhwa beat:** calm usher/conductor posture with the baton held low and the head slightly tilted, reading the room. Phase 2 straightens and the baton rises to call the line. Phase 3 throws the coat off (Coat and CoatTail hide), the pose squashes and quickens, and the baton light shifts to cold white.
- **Movement:** the body glides toward the nearest standing Bearer and stops 6.5 studs away. In phase 3 the pose quickens and his step speed rises from 5.0 to 7.0 studs/s. He never leaves room bounds (2.5 stud margin).
- **Tells:** 13 flat cold-blue parts draw the same arc, line and hollow ring language as the trial effects: 4 arc segments, 8 ring dashes, 1 line. Geometry comes from `BossData` (arc range and angle, line length and half width, ring radius). Tell parts hide outside Windup and fade out during Recover. Cold blue is the threat colour: `Color3.fromRGB(127, 184, 255)`, with a cold white flash at resolve.

## 3. Phases, tells and music

Every phase has its own attack set, its own lines and its own music cue. Cues play through `AudioDirector` on the Music lane via the round 124 `AudioMixer`; tell and resolve sounds are one-shots. Every lethal tell is at least `BossData.MinLead` (0.35 s); the shortest used is 0.55 s.

| Phase | Health band (solo 600) | Name | Attacks (tell in seconds) | Music cue |
| --- | --- | --- | --- | --- |
| 1 | above 400 | READING | `read_arc` 0.75 (counterable), `read_line` 0.85 (targeted) | `MUS_Conductor_Read` |
| 2 | 201 to 400 | CALLING THE LINE | `call_arc` 0.8 (counterable), `held_ring` 1.6 (long ring), `read_line` 0.85 (targeted) | `MUS_Conductor_Call` |
| 3 | 200 down to 1 | DEPARTURE | `frayed_arc` 0.55 (counterable), `last_call` 0.65 (targeted), `departure_ring` 1.2 (long ring) | `MUS_Conductor_Finale` |

- Phase thresholds: `BossData.phaseForHealth` puts phase 2 at `floor(max * 2 / 3)` and phase 3 at `floor(max / 3)`. A phase change interrupts the current attack, staggers him for 0.9 s, sets the new music cue, says the phase line and sets `coatOff` in phase 3.
- Music swaps on phase change: the old cue fades out over 0.35 s, the new one fades in over 0.45 s, and a warning sting plays. When he dies the cue fades out over 0.6 s and `stopSession` stops it. All three cue ids reuse existing uploaded MERIDIAN tracks; no new audio uploads.
- Tells in the snapshot: `attack`, `attackId` (changes on each windup), `resolveId` (changes on each resolve), `tellLeft`, `tellTotal`, `tellEndsAt` (server clock), `phaseId`. `TrialController` plays `SFX_Tell_Close` on a new `attackId` and the attack's resolve cue on a new `resolveId`.
- **Counterplay:** arcs marked counterable can be countered in the normal server counter window using the existing Iron Baton counter; all attacks can be dodged with the existing dodge and flare tools. No new inputs were added, so keyboard, gamepad and touch keep working.
- **Damage:** `read_arc` 14, `read_line` 16, `call_arc` 17, `held_ring` 22, `frayed_arc` 20, `last_call` 20, `departure_ring` 26 at one seat. Dodge invulnerability and hurt recovery are checked before damage, the same helpers the trials use.

## 4. Seat scaling

The server reads the seats in the room through `seatCount(room)` (TrialService's room member count) and looks up `BossData.SeatProfiles`. The client never sends health, phase, damage or seats; it draws the `seats`, `hp` and `maxHp` the server puts in the snapshot.

| Seats | Health | Damage multiplier | Example `read_arc` | Example `departure_ring` |
| --- | --- | --- | --- | --- |
| 1 | 600 | 1.00x | 14 | 26 |
| 2 | 900 | 1.15x | 16 | 30 |
| 3 | 1200 | 1.30x | 18 | 34 |
| 4 | 1500 | 1.45x | 20 | 38 |

Three seats sit between two and four. Damage rounds with `floor(base * mult + 0.5)` and is at least 1. Tells never shrink with seats.

## 5. Gifts true in numbers

The gift rows in `GiftData` are unchanged. The boss reads them and applies them in `BossData` / `Boss.luau` / `Combat.luau`.

- **Last Train (Lamplighter ultimate):** 100 Charge, once per run, `damageMultiplier = 4`, `staggersLane = true`, `cannotFinishBossPhase = true`. On the Conductor, base damage is 4x the weapon base in phases 1 and 2 and 6x in phase 3 (x1.5), rounded. Stagger is 0.8 s in phases 1 and 2 and 2.0 s in phase 3. HP is clamped to the phase floor: phase 1 stops at `floor(max * 2 / 3) + 1`, phase 2 at `floor(max / 3) + 1`, phase 3 at 1. So it can never finish a phase or kill him, and saving it for phase 3 pays with more damage and a 2.0 s stagger that interrupts a telegraph. `Combat.resolveLastTrain` calls `Boss.lastTrain` when the boss lies in the lane and counts it as a hit / stagger in the log.
- **Lantern Ring (Lamplighter active):** 40 Charge, 14 s cooldown, 4 s life, radius 4, slow 25%. The boss reads live rings from every member's server ring record. Inside a live ring `BossData.slowAt` returns the gift's slow; the boss ticks both movement and windup at `callSpeed = 1 - 0.25 = 0.75`. A `held_ring` telegraph of 1.6 s lasts 1.6 / 0.75 = 2.133 s inside a live ring; `departure_ring` goes from 1.2 s to 1.6 s. Planting the ring on his landing spot or around the long windup is worth the cooldown.
- **False Light (Moth active):** 35 Charge, 16 s cooldown, 3 s life, lure radius 12. On a targeted line (`read_line`, `last_call`), `BossData.lineDecoy` looks for the nearest live decoy within 12 studs of the boss or of the target. If one exists, the server consumes that decoy (`member.giftDecoyUntil = 0`), logs `[Gift] false_light absorbed boss=conductor`, deals no damage to any Bearer, and finishes the attack. One decoy eats exactly one targeted line; it never eats arcs or rings.

## 6. Ending, payout, hub change and Retrace beat

- **Death:** `Boss.die` sets `boss.dead`, `room.bossDefeated = true`, `room.bossPhase = false`, clears enemies, says `TrialData.TrialThree.Lines.BossDown`, fires the Kill event, logs `[Boss] defeated elapsed=...`, and calls `clearRoom(room)`.
- **Payout:** the normal Trial Three clear path runs through `Patrons.clearRoom`: `TrialThreeRules.clearReward(allStanding)` = 280 Marks plus 50 team bonus (330 all standing), `Progress.recordTrialThreeClear` adds Marks, count and best time, then `FlowService.autosave(player, "TrialClear")`.
- **Hub world change:** `HubLogic.worldState` reads saved clears. With Trial One, Two and Three cleared, `doorThreeOpen = true` (the second hub door swings open), `watcherEyesGold = true`, `stage = 3`, and the gold lantern and lamp boost stay on. It survives a later fail and a rejoin because no new save keys were added.
- **Retrace beat:** `HubLogic.retraceEntries` adds an optional `beatText` for Trial Three clears: `TextData.Hub.Retrace.ConductorBeat = "THE CONDUCTOR FELL. THE LINE RUNS QUIET."`. `HubUI` draws it as a gold line `RetraceBeat<index>` in the Retrace booth. It is written from the existing `trialThreeClearCount > 0` record, so it persists with the clear.

## 7. Budget and performance

- **Static set:** Lamp Floor set 60 parts, 7 lights, 3 emitters, 0 beams. Round 126 adds the same flare handles the other two sets carry (`FlareZone`, `FlareCore`, `FlareLight`, `FlareSmoke`: two parts, one light, one emitter) because Trial Three now runs live with a signal flare on its kiosk list; `Rooms.resetFlareSet` also guards missing handles. The boss adds nothing on the server set.
- **Client boss (Round 127):** `BossData.Rig` = 14 body MeshParts + 13 tell parts, 1 light (`BatonLight`), 0 emitters, 0 beams = 27 parts. One small health bar GUI (no parts).
- **Worst Trial Three wave:** 140 parts (60 static + 80 wave) + 27 boss parts = **167**, inside the 170 arena parts cap and below the 450 / 12 / 8 / 14 ceilings. Total lights 7 + 1 = 8 <= 12, emitters 3 + 0 = 3 <= 8, beams 0 <= 14.
- **Phone p95:** the boss adds 25 anchored, non-colliding, non-querying parts and one short loop light, reuses the FxKit pool (no new emitters/beams) and sends snapshots at the existing throttled rate. A fresh 568x320 p95 profile with the boss live was not re-run on a real phone; Studio emulator / live evidence is recorded in the round log.
- **Snapshot rate:** `Snapshot.send` keeps its 0.2 s throttle; tells are drawn from `tellEndsAt` against `workspace:GetServerTimeNow()` each frame, so the drawn tell length does not stretch with snapshot gaps.

## 8. Dev hooks and test hooks (Studio only)

Server dev hooks in `DevCommands.luau`:

- `boss` with no argument jumps the active Trial Three run to `BOSS_AT` (250 s) or enters the boss if the room is already Active at 250 s. `boss kill` defeats the boss through the normal death path.
- `bosshp <n>` sets the boss HP through normal phase entry / death rules (0 kills).
- Existing `seats <n>` still controls room seats for testing scaling.
- `_devClear` on Trial Three kills the boss instead of bypassing the fight.

Logs: `[Boss] enter`, `[Boss] tell`, `[Boss] resolve`, `[Boss] hit`, `[Boss] phase`, `[Boss] defeated`; gift lines `[Gift] last_train boss=conductor ...`, `[Gift] false_light absorbed boss=conductor ...`.

## 9. Known limits

- Round 126's flat-part silhouette is replaced in Round 127 by a compact rig of 14 Blender MeshParts with keyed frames (`ConductorRig.luau`). Mesh detail is intentionally simple: no face textures, no cloth simulation, rigid two-part legs (no knees) and rigid coat tails.
- Boss music reuses existing uploaded MERIDIAN tracks; if dedicated conductor stems are uploaded later, change only `BossData.Phases[n].musicCue` and the `AudioData` row.
- Real-phone p95 with the boss and lights live still needs a run on a phone.
