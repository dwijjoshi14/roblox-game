# Round 104 bugfix log (BUILD 104): Trial Three light rules (build step 4)

After round 103. Place `build/Place_r104.rbxlx`. `scripts/check.sh` exit 0 (ALL CHECKS PASSED). BUILD stamp = 104, pinned in `tests/trial.spec.luau`. This is build step 4 of 7 in `docs/design/trial-three.md`. Still no enemies, no waves and no timer. The flag stays off for players; Studio dev flag `t3 on` opens the path for the proof.

## 1. Constants

New shared module `src/shared/TrialCold.luau`, pure helpers and named constants at the top, one line each to change:

- `TrialCold.HEARTH_RADIUS = 4` (half width of the 8 x 8 Hearth slab)
- `TrialCold.POST_RADIUS = 7` (lit pool radius around a lit Wick Post)
- `TrialCold.COLD_GRACE = 3` (seconds in the dark before health drains)
- `TrialCold.COLD_DRAIN = 4` (health per second after grace)
- `TrialCold.RING_RADIUS = 1.7` (inside this radius of a post is its gold ring)

Helpers: `inHearth`, `inRing`, `isLit(px, pz, posts)`, `nearestUnlitRing(px, pz, posts)`, `step(grace, lit, dt)` and `tint(grace)`. `isLit` is true inside the Hearth square or within 7 studs of a lit post. `step` resets grace on lit ground and drains 4 health per second only for time past 3 seconds.

## 2. Hearth and Wick Posts

- **Hearth edge:** the four existing gold `HearthRim` bars now stand 0.30 studs tall (was 0.08) at y 0.16 so the safe edge reads from standing height. Same four bars, no new part. Hearth safe ground is the 8 x 8 square at the rim, x and z from -4 to 4.
- **Lit post:** a lit Wick Post is shown with the existing lens light only. Lens and light turn warm gold (255, 200, 87), light brightness 0.75 to 2.4, range 7 to 11, and its gold ring bars go solid. The warm pool on the wet floor is the lit patch of ground out to radius 7. No part or light is added or moved.
- **FLARE:** `handleFlare` has a trial-three branch before the normal flare path. With flares left, a tap inside an unlit post's gold ring lights the nearest unlit post in that ring, spends one flare and sets the line "The wick takes the flame." Outside every ring, or inside an already lit ring, it returns with no flare spent and no effect. With 0 flares the fourth tap does nothing. No new key and no new button; `TrialCold.nearestUnlitRing` chooses the post.
- **Reset:** a fresh Trial Three room sets all four posts cold and resets the set visuals. No flare burst pool is used, because the Lamp Floor set has no flare pool parts and counts must not change.

## 3. The Cold

- `TrialService.activeTick` has a trial-three branch. Every tick each Bearer's ground point (root x, z) is checked with `TrialCold.isLit`. In the dark, `TrialCold.step` fills grace. Under 3 seconds nothing happens except one line, "The cold is in your coat." From second 3 on health drops 4 per second. Health is rounded to one decimal so the HP label stays clean.
- **Screen tint:** `TrialEffects` gains four cold blue edge frames in the existing feedback ScreenGui (no new ScreenGui). The tint builds through the 3 second grace and turns strong (about 0.62) with a slow pulse while health drains. `TrialController` passes `cold` and `coldDrain` from the snapshot. `TrialHud` turns the health frame stroke and HP label cold blue while `coldDrain` is true; the health bar fill follows `snapshot.health`.
- **No self-heal:** nothing heals in light. The bandage handler is unchanged (`handleBandage`). Health goes back up only from a bandage, as before.
- **Death from the Cold:** at 0 health the normal `failMember` runs with the Trial Three fail line "The cold takes what the lamp does not hold." Same fail rules as Trial One and Trial Two: `lastResult = fail` saved, flow returns to the menu, no purse and no marks change. Next CONTINUE starts a fresh room on the Hearth at full health with all posts cold again.
- **Room state:** `Room.wickLit` holds the four post flags, `Trial.coldGrace` holds the Bearer's dark time. Snapshot adds optional `cold` and `coldDrain`. `TrialData.TrialThree.Lines` now carries its own Arrived, Fall and Retry lines.
- **Dev readout:** Studio command `cold` prints `hp`, `cold` grace, `drain`, `lit`, `flares` and lit post count. The `hp` value is server `trial.health`, the same number the HUD health bar draws.

## 4. Five proof cases with real numbers

Studio play on `build/Place_r104.rbxlx` with dev flag on, grant both earlier trials cleared, menu CONTINUE. Entry printed `[TrialService] Trial Three Lamp Floor on entry: 58 parts, 6 lights, 2 emitters`; set check gave `parts=58 lights=6 emitters=2 textures=12 | rimH=0.30 | wick1Lens=0.839216, 0.894118, 0.92549`.

| Case | What was done | Readout at end | Result |
| --- | --- | --- | --- |
| 1. Standing on the Hearth 10 s | Placed at (0, 0), waited 10 s | start `hp=100.0 cold=0.0 drain=false lit=true`; end `hp=100.0 cold=0.0 drain=false lit=true` | No damage, no heal |
| 2. Two studs outside the Hearth edge | Placed at (6, 0); Hearth edge is x = 4. At 2.8 s `hp=100.0 cold=2.6 drain=false`; at 3.3 s `hp=99.6 cold=3.1 drain=true`; end `hp=82.4 cold=7.4 drain=true lit=false` | `hp=82.4` | Grace 3 s, then 4.4 s x 4 = 17.6 health lost at 4 hp/s |
| 3. Light a post inside its ring while draining | Moved to (13, 14) inside Wick Post 1 ring: before `hp=80.0 cold=8.0 drain=true`; FLARE sent; 1 s later `hp=79.6 cold=0.0 drain=false lit=true flares=2 wicks=1`; end after 4 s `hp=79.6 cold=0.0 lit=true` | `hp=79.6` | Drain stopped; no heal over 4 s |
| 4. FLARE outside every ring | On Hearth (0, 0), tapped FLARE; before `flares=2 wicks=1`, end `hp=79.6 cold=0.0 flares=2 wicks=1` | `hp=79.6` | Nothing happened, no flare spent |
| 5. Fourth FLARE tap | Lit post 2 at (-13, 14) and post 3 at (13, -14): `flares=0 wicks=3 hp=79.6`. Tapped FLARE at post 4 ring (-13, -14): `hp=79.6 cold=1.3 drain=false flares=0 wicks=3` | `hp=79.6` | No fourth post lit, no flare spent. Posts 1 to 3 `warm=true range=11 bright=2.40`; post 4 `warm=false range=7 bright=0.75` |

Extra case, death from the Cold: set health 5 at (10, 0), waited 5.5 s. Flow returned to `Menu`, `room: false no room`, progress `last=fail`, marks did not change. Menu CONTINUE started a fresh room: `hp=100.0 cold=0.0 drain=false lit=true flares=3 wicks=0` on the Hearth.

## 5. Counts, tests, build and publish

- Counts unchanged: arena full wave 170 parts / 12 lights; Trial Two full wave 194 / 12; train static 102 parts / 8 lights / 3 emitters / 15 textures; Lamp Floor static 58 parts / 6 lights / 2 emitters / 12 textures. Hearth rim and Wick Post changes reuse existing parts and lights.
- `tests/trial.spec.luau` gains Trial Three light-rule checks: constants, Hearth edge, post pool 7 studs, ring choice, grace and drain numbers, lit reset and tint. `scripts/check.sh`: ALL CHECKS PASSED, exit 0 (`%TEMP%\check104_3.log`).
- `build/Place_r104.rbxlx` published as BUILD 104 to MERIDIAN; `persistedToCloud` true; placeId 72188282576032. Stamp read at 1280x901 and 1920x1080 in the live client (`~/Pictures/v104_stamp_both_sizes.png`, both show BUILD 104).

## Weakest thing a player would notice

The lit post's safe ground has no painted edge at 7 studs. Its edge is the warm light pool on the floor plus the solid gold ring at the post. The Hearth edge is a clear raised gold rim. Trial pages still show Trial Two copy until the copy round.
