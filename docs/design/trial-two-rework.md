# Trial Two Rework: The Burning Platform

Round 106. Plan and rules for the Trial Two replacement loop. The rework is
built behind `Config.BuildTrialTwoRework = false` (Studio dev gate `t2 on`).
Trial One and Trial Three are unchanged. Trial Two keeps its set, kiosk,
enemy rigs, keys, HUD controls and sound kit.

## The beat and the manhwa fit

Old Trial Two was "hold the Long Platform while the Watchers count you": Silt
at the door, the Even Span toll, the Warden at Wave 3. It read like Trial One
with a different floor plan because the answer was still stand and swing.

The new beat is the same place on the same night: the rear carriage catches
fire and the Long Platform starts to give way panel by panel. The Bearer is
already counted. The only way to stay ahead of the count is to reach the front
door before the fire and the dark do. That is the manhwa beat the old version
never used: the chase panel, the floor falling away behind the hero, the heavy
enemy who wants you to stop for one exchange. Trial One holds a line. Trial Two
never lets you stand still.

## The loop in plain words

You start at the rear of the Long Platform. A wall of fire starts behind you,
holds for 1.5 s, then rolls toward the front door at a steady 5.5 studs/s.
Eight floor panels form your lane. Each panel warns 1.5 s before it drops: it
turns hot orange Neon, then loses collision and falls into the dark. The fire
reaches each panel at the same pace, so the floor behind you disappears as you
run.

Four enemy groups wait ahead. Moving far enough down the lane opens the next
group: 2 Silt and 1 Loam each. They come at you while the fire is still
rolling. You can keep running, dodge, swing and kill on the move, use a flare
to stagger a pack, or spend a bandage. The fire burns any enemy it passes, so
the pressure keeps moving forward.

Reach x 28, the front door, and every standing Bearer clears. Touch the fire,
drop through a panel, or run out of health and you fail. There is no clock
clear, no Patron Call, and no Even Span toll on this path.

## Numbers as named constants

All values live in `src/shared/TrialTwoRunRules.luau`.

| Rule | Constant | Value |
| --- | --- | --- |
| Fire front speed | `FIRE_SPEED` | 5.5 studs/s |
| Fire hold before rolling | `FIRE_GRACE_SECONDS` | 1.5 s |
| Fire start x | `FIRE_START_X` | -31 |
| Fire contact reach | `FIRE_CATCH_MARGIN` | 0.8 studs |
| Panel drop lead time | `PANEL_LEAD_SECONDS` | 1.5 s before drop |
| Run length | `RUN_LENGTH` | 54 studs, x -26 to x 28 |
| Start line | `START_X` | -26 |
| Front door | `DOOR_X` | 28 |
| Door clear height | `DOOR_CLEAR_MAX_Y` | 6 (deck level; not above the deck) |
| Floor panels | `PANEL_COUNT`, `PANEL_LENGTH` | 8 panels, 7 studs each |
| Panel lane | `PANEL_Z_CENTER`, `PANEL_Z_SIZE` | z centre 4, width 10 (z -1..9) |
| Health | `HEALTH` | 100 |
| Purse | `PURSE`, `TEAM_BONUS` | 200, plus 40 if all Bearers stand |
| Enemies solo | `SILT_COUNT`, `LOAM_COUNT` | 8 Silt, 4 Loam = 12 |
| Enemy groups | `GROUPS` | 4 groups of 2 Silt + 1 Loam |
| Group trigger x | `GROUPS[n].triggerX` | -26, -14, -2, 10 |
| Alive cap | `ALIVE_CAP` | 6 |
| Party size | `MAX_PLAYERS` | 4 |

Timing derived from the constants: panel 1 warns at 0.55 s and drops at
2.05 s; panel 8 warns at 9.45 s and drops at 10.95 s; the fire reaches the door
line at 12.23 s. A standing Bearer is caught at about 2.3 s. Walking is
16 studs/s and Shift run is 24 studs/s, so a moving Bearer outpaces the fire.

Enemy groups (all points are data-only names on the existing TrialTwoSet):

| Group | Opens at x | Silt | Loam |
| --- | --- | --- | --- |
| 1 | -26 | RunA -10, RunB -8 | RunC -4 |
| 2 | -14 | RunD 4, RunE 6 | RunF 10 |
| 3 | -2 | RunG 14, RunH 16 | RunI 20 |
| 4 | 10 | RunJ 18, RunK 22 | RunL 24 |

Silt and Loam use their existing stats, rigs and tells. The alive cap stays 6,
and pending group members queue behind it.

## Flares, bandages, baton and kiosk while running

- **Flare**: the existing FLARE action fires from your current position while
  you are moving. Same radius, 3 s stun on Silt and Loam, same FlareZone and
  FlareLight on the platform set. Brass Flare from the kiosk adds one flare.
- **Bandage**: the existing BANDAGE action heals 30 (up to 100) from your
  carried bandage or a run-found bandage, with the same 1 s use gap. You can
  tap it while running; it does not stop the fire or the panels.
- **Baton**: the kiosk Iron Baton raises swing damage to 15 for the whole run
  (3 hits on Loam, 1 on Silt). Plain swings still work. Swings use the same
  reach, chain and hit rules, and the server accepts a swing while you move.
- **Kiosk**: the kiosk and its client buttons stay live for the whole Active
  phase, so buying a bandage or flare mid-run works exactly as it did on the
  old deck. It does not pause the fire, and the kiosk behind you is the first
  thing the fire reaches.
- **Dodge**: the existing Dodge step is unchanged; the server still owns its
  cooldown, distance, i-frames and clear-space sweep. Forward and sideways
  dodges land on intact panels if you are ahead of the warning; a dodge into a
  dropped panel is a fall.
- **Enemies near the lane**: on the rework path the old near/far zone check is
  ignored, so Silt and Loam attack across the lane. The fire removes any enemy
  whose x falls behind the front.

No new key, no new button, no new texture upload: the run uses 11 new BaseParts
(8 panels and a 3-part Neon fire wall), zero new lights, zero new emitters and
zero textures.

## The teach moment in the first 20 seconds

1. At 0.0 s the fire wall is visible 5 studs behind the start mark. It holds
   for 1.5 s, giving a clear look at what is behind you.
2. At 0.55 s panel 1 turns hot orange Neon. At 1.5 s the fire starts rolling
   and panel 1 drops at 2.05 s. Group 1 is already open: two Silt 16 and 18 studs
   ahead, and a Loam at x -4. The first choice is "keep moving and swing",
   not "stand and clear".
3. By 3.3 s panel 2 drops and group 2 opens at x -14. By 5.9 s panels 3 and 4
   have warned or dropped. The player has learned both rules: the hot panel is
   a 1.5 s countdown, and the fire is slower than walking but never stops.
4. A solo walking player reaches the door around 3.4 s of pure walking from
   -26 at 16 studs/s (longer with fights), well before the 12.2 s fire door
   time. A snoozing player dies at about 2.3 s, which is the whole lesson.

## How it fails and what kills the player

- **Fire**: root x at or below `fireX + 0.8`. `[TrialTwo] fire kill`.
- **Fall**: root y below -6 after dropping through a panel or leaving the lane.
  `[TrialTwo] fall kill`.
- **Enemy**: health reaches zero from Silt or Loam hits while running.
  `[TrialTwo] enemy kill`.
- Fail pays nothing, clears no room reward, and returns to the menu as usual.
  The clear requires every active Bearer at x >= 28; a late join earns no
  purse. Clear pays 200 (plus 40 with everyone standing) once per run.

## Why it is fun in one sentence

The floor is falling behind you and a wall of fire is pushing you past a pack
of enemies you would normally stand and fight.

## Budget

| Item | Parts | Lights | Emitters | Textures |
| --- | --- | --- | --- | --- |
| TrialTwoSet static deck (existing) | 50 | 12 | 3 | 0 |
| Run parts: 8 panels + 3 fire sheets | +11 | 0 | 0 | 0 |
| Static run total | 61 | 12 | 3 | 0 |
| Worst solo wave under cap 6: 6 Loam x 16 parts | +96 | 0 | 0 | 0 |
| Full wave total | 157 | 12 | 3 | 0 |
| Budget ceiling | 194 | 12 | 3 | 0 |

Full wave 157 parts is under the 194 cap with 37 parts spare; 12 lights and
3 emitters equal the existing ceilings (the fire adds none). Existing set
budget rows for the legacy path are unchanged because the 11 run parts build
only when the rework flag opens, and 194 stays the pinned legacy worst wave.
Frame time: the run adds no lights, emitters, textures, MeshParts or per-frame
allocation. The only new per-tick work is 8 panel checks, 3 CFrame moves, a
reverse enemy sweep and a linear member sweep. On phone the p95 target stays
near 18 ms; if field data shows the three Neon sheets cost overdraw, the cut
order below covers it without touching gameplay.

## Cut order if the fire costs frame time

1. Drop `FireWallGlow` (the middle Neon sheet) and keep two sheets: 10 run
   parts, 156 full wave parts.
2. Drop `FireWallTop` too and keep one tall `FireWallLow` sheet scaled to
   5.6 high: 9 run parts, 155 full wave parts. The front, contact and panel
   timing do not change.
3. Reduce the fire visual to `Transparency = 0.35` on the remaining sheet to
   lower overdraw before touching any light or emitter.
4. Do not add lights or particles to compensate; the fire reads as Neon without
   them. Never cut panels or fire gameplay logic for frame time: the budget
   ceiling is not the constraint, fill rate is.
