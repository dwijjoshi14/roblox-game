# Round 102 bugfix log (BUILD 102): Trial Three Lamp Floor static set (build step 1)

After round 101. Place `build/Place_r102.rbxlx`. `scripts/check.sh` exit 0 (ALL CHECKS PASSED). BUILD stamp = 102, pinned in `tests/trial.spec.luau`. This is build step 1 of `docs/design/trial-three.md`: the place itself, static geometry only. No enemies, no Cold, no wick lighting rules, no timer, no rows in TrialData, no menu or hub entry. Trial One, Trial Two, the hub, menu, timer, payout and wave times are untouched.

## 1. What was built

New module `src/server/TrialLampFloor.luau`, same style as `TrialTrain.luau` and `TrialSet.luau`, so Trial Three never edits the other two sets. It builds one folder `TrialThreeSet` in Workspace from parts only:

- **Floor:** 44 x 44 stud room under Pier Nine, floor top at y 0, wet concrete library material. Four rust guide stripes run from the centre to the gates.
- **Hearth:** 8 x 8 gold Neon slab flush at the centre with a four bar gold rim and one warm gold light (`HearthLight`).
- **Wick Posts (4):** at (14, 14), (-14, 14), (14, -14), (-14, -14). Dark shaft, steel cap, cold white Neon lens, one dim cold light each (range 7, brightness 0.75). Each stands in a gold Wick Ring built from four thin bars. All four are cold; lit state comes in step 4.
- **Floor Gates (4):** dark mouths with a steel arch at North, South, West and East wall centres, with data points inside the room.
- **Walls and roof:** four soot stone walls (10 studs high), a roof and two charcoal beams. Walls, roof and floor reuse the existing `MaterialLibrary` materials, including the existing `soot_stone` set (its `soot_stone_normal` id stays the library's, unchanged). No texture upload, no new texture id.
- **Kiosk:** body, counter and gold Neon sign at (0, 1.4) on the Hearth edge, inside the 4 x 4 centre the Hearth will shrink to at the Night Bell, with one gold light.
- **Air:** two existing style emitters, AshPuff (ash drift) and GroundMist (low mist). No flare pool and no hit motes in this step.
- **Handles:** folder, spawn (0, 3, -1.2) and four spawns on the Hearth, points (Hearth, Kiosk, four gates, four wick posts), hearth slab and rim, wick posts, gates, bounds, emitters, and measured counts.

## 2. Flag

`Config.BuildLampFloor = false` in `src/shared/Config.luau`. `TrialService.init` builds the set only when the flag is true and then prints one line. With the flag off nothing is built and no folder exists, so menu, hub and the other two trials do not change. The published place has the flag off.

## 3. Counts and Studio proof

Measured by the perf test (Mock) and confirmed in the Studio server console, printed from the module handles:

`trial three lamp floor static: parts=58 lights=6 emitters=2 textures=12`

| Item | Actual | Plan budget | Result |
| --- | --- | --- | --- |
| Static parts | 58 | 59 or fewer | Under by 1 |
| Lights | 6 | 10 or fewer | Under by 4 |
| Emitters | 2 | 3 or fewer | Under by 1 |
| Textures | 12 Texture instances, 2 ids (concrete_wet, soot_stone) | 0 new | All existing library ids, 0 new uploads |
| Meshes | 0 | 0 | - |

Studio play proof with the flag on (temporary local build `Place_proof102.rbxlx`, flag flipped on only for the proof, then restored to false before the final build and publish). Console lines:

- `[TrialService] Trial Three Lamp Floor: 58 parts, 6 lights, 2 emitters`
- Server check on `workspace.TrialThreeSet`: `parts=58 lights=6 emitters=2 textures=12 textureIds=2`, Hearth / WickPost1 / NorthGate / KioskBody / LampFloor / FloorStripeN found, `TrialOneSet=true TrialTwoSet=false`.
- No script error in the console. The only error text is the known Studio DataStore fallback line from round 100 (`[Save] source=memory fallback ...`).

Other trials stay as pinned: arena full wave 170 parts / 12 lights / 3 emitters; trial two full wave 194 / 12 / 3; train static 102 parts / 8 lights / 3 emitters / 15 textures; train full wave 230 / 8 / 3.

## 4. Check, build and publish

- `scripts/check.sh`: ALL CHECKS PASSED, exit 0 (`%TEMP%\check102_4.log`, final run with the flag off).
- Tests added in `tests/trial/one_support.luau`: folder name, parts 58, lights 6, emitters 2, four Wick Posts with lens light and four bar ring each, four Floor Gates, four Hearth rim bars, textures from the library only, no meshes, flag present in Config.
- `build/Place_r102.rbxlx` published as BUILD 102; `persistedToCloud` true; placeId 72188282576032. Stamp read at 1280x901 and 1920x1080 in the live client (`v102_stamp_both_sizes.png`).
- Publish note: this Studio launch opened in the new ribbon layout with the window 30 px lower, so the old toolbar Publish click missed. The publish went through File, Publish, Update existing experience, MERIDIAN, Grant Permissions and Publish. The published file is Place_r102 with the flag off.

## Weakest thing a player would notice
Nothing yet: the set is behind a flag that is off, so a player cannot see the Lamp Floor until a later build step opens it.
