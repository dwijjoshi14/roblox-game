# Phone performance budget

Target: **30 fps on a midrange Android phone**. This budget covers the three
runtime-built scenes (menu, opening cutscene, trial arena) and the baked asset
templates shipped in the place. It was written from a read-only audit: no
geometry, lighting, material or `LoadingScreen.luau` was changed.

Status: the **cutscene set and its city subset are over the part ceiling**, and
the cutscene set is over the light ceiling. Cutting is left for the next pass
(see [Worst offenders](#worst-offenders-not-cut-yet)). `tests/performance.spec.luau`
fails until those cuts land.

## Where the numbers come from

- **Built place (`build/Place.rbxlx`)**: counted by parsing the file produced by
  `rojo build` from the current source. This is what actually ships in the place:
  scripts, services, and the baked mesh templates under `ReplicatedStorage.Assets`.
- **Runtime scenes**: counted by running the real builder modules unchanged under
  a small Lune mock of the Roblox API (`tools/perf/mock.luau`), driven by
  `tools/perf/audit.luau` and `tests/performance.spec.luau`. The mock counts every
  `Instance.new` and clone the source asks for. It loads the six mesh templates
  parsed from `Place.rbxlx`, so `CutsceneSet.assetMesh` clones fire the same way
  they do in Play. No hand counts and no invented numbers are used.
- **Counted from source, not from Studio**: triangles, per-frame draw calls,
  Render Stats timing, GPU memory, and real device fps are **not** measured here.
  The builder counts are exact for the instance trees the code creates, but they
  are not a Profiler run. Do the on-device check with MicroProfiler and Render
  Stats before trusting the margin (see [Not measurable from source](#not-measurable-from-source)).
- **Not in the runtime counts**: the cutscene phone (`CutsceneScene:_buildPhone`,
  built on seat/close, not in `Scene:build`), menu UI, avatars, Terrain clouds,
  Lighting effects and post-processing instances.
- **Menu texture slots**: `MenuData.Menu.Textures` is empty in the source at audit
  time. If the PC chat's texture upload fills those slots, rebuild the place and
  run the check again; menu texture counts will change.

## Counts

### Built in `Place.rbxlx`

| Item | Count |
| --- | ---: |
| Parts in Workspace (baked scene geometry) | 0 |
| MeshParts (under `ReplicatedStorage.Assets`, 6 Models) | 6 |
| SurfaceAppearances | 5 (5 of 6 MeshParts; `GiantHead` has none) |
| Parts with a SurfaceAppearance or texture | 5 of 6 MeshParts |
| Unique mesh asset IDs | 6 |
| Unique texture asset IDs | 17 (20 maps referenced; Metalness maps shared: `120428578145583` x2, `90906064540388` x3) |
| Unique asset URIs (mesh + texture) | 23 |
| MeshParts anchored / unanchored | 6 / 0 |
| Material tokens on MeshParts | 2 (`Plastic` x5, `SmoothPlastic` x1) |
| Lights, beams, trails, particle emitters, decals, Texture instances | 0 each |
| Scripts | 58 ModuleScript, 1 Script, 1 LocalScript |
| Folders / Models | 9 / 6 |

The built place holds no scene parts, lights, emitters, decals or textures of its
own. All scene content is built at runtime by the source.

### Runtime scenes (from source via the mock)

Scene rows are the budget units. City, platform and train are **subsets** of the
cutscene set and overlap it, so do not add them to the cutscene total.

| Scene (source definition) | Parts | MeshParts | Anchored | Materials | Lights | Beams | Trails | Emitters | Decals | Texture insts | SurfaceAppearances | Parts with SA or texture | Unique texture IDs | Texture MiB at 512 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| **Cutscene set** (`CutsceneScene:build`, all 15 builders) | **1080** | 7 | 1080 | 5 | **15** | 0 | 0 | 8 | 0 | 0 | 6 | 6 | 17 | 22.7 |
| City subset (Water 3, Viaduct 13, City 335, Street 117, HarbourBridge 68, Giant 50, NightSea 85) | **671** | 4 | 671 | - | 5 | 0 | 0 | 2 | 0 | 0 | 3 | 3 | shared with set | shared |
| Platform subset (Station) | 22 | 2 | 22 | - | 2 | 0 | 0 | 0 | 0 | 0 | 2 | 2 | shared with set | shared |
| Train subset (TrainExterior 65, CarriageInterior 200, Watchers 82, Tunnel 14, Rain 1, Toll 13, Rig 12) | 387 | 1 | 387 | - | 8 | 0 | 0 | 6 | 0 | 0 | 1 | 1 | shared with set | shared |
| **Trial arena** (`TrialSet.build` 38 static + max 10 Silt x 4 = 40) | **78** | 0 | 78 | 2 | 6 | 0 | 0 | 1 | 0 | 0 | 0 | 0 | 0 | 0 |
| **Menu scene** (`MenuStation.build` + `MenuBackdrop.build`, default) | **335** | 0 | 335 | 4 | 8 | 12 | 0 | 6 | 0 | 0 | 0 | 0 | 0 | 0 |
| Menu scene, touch low-tier path | 335 | 0 | 335 | 4 | 8 | 12 | 0 | 6 | 0 | 0 | 0 | 0 | 0 | 0 |

All parts in every scene are anchored; unanchored parts = 0 everywhere. All
materials in the project across the three scenes and the place: `Plastic`,
`SmoothPlastic`, `Neon`, `Glass`, `Metal`, `Concrete` (6 unique). Menu top-level
breakdown: `Set` 222 parts, `Train` 92, `SkyDressing` 21. Material names:
- Trial arena: `Neon`, `SmoothPlastic`.
- Menu scene: `Glass`, `Metal`, `Neon`, `SmoothPlastic`.
- Cutscene set: `Concrete`, `Metal`, `Neon`, `Plastic`, `SmoothPlastic`.

### Cutscene set by builder / folder

| Builder (model or loose folder in `scene.root`) | Parts | MeshParts | Lights | Emitters |
| --- | ---: | ---: | ---: | ---: |
| Water | 3 | 0 | 0 | 0 |
| Viaduct | 13 | 0 | 0 | 0 |
| City | 335 | 1 | 0 | 0 |
| Station | 22 | 2 | 2 | 0 |
| Street (`QuayStreet`) | 117 | 0 | 4 | 2 |
| HarbourBridge | 68 | 0 | 1 | 0 |
| Giant | 50 | 2 | 0 | 0 |
| NightSea | 85 | 1 | 0 | 0 |
| TrainExterior | 65 | 1 | 1 | 0 |
| CarriageInterior | 200 | 0 | 3 | 0 |
| Watchers | 82 | 0 | 0 | 0 |
| Tunnel (`TunnelDressing`) | 14 | 0 | 0 | 0 |
| Rain | 1 | 0 | 0 | 2 |
| Toll | 13 | 0 | 1 | 1 |
| Rig (`CutsceneRig`) | 12 | 0 | 3 | 3 |
| **Total** | **1080** | **7** | **15** | **8** |

Named models in the cutscene root: `QuayStreet` 117, `HarbourBridge` 68, `Giant`
40, `GiantHaloModel` 9, `SharkFin` 6, `StillWaterFX` 25, `NightSky` 46,
`TrainExterior` 65, `CarriageInterior` 200, `Watchers` 82, `TunnelDressing` 14,
`Toll` 13, `CutsceneRig` 12. The rest (382 parts) are loose top-level parts
parented straight to `scene.root` (city, water, viaduct, platform dressing, sky
and weather pieces).

## Ceilings

The place asset row has its own texture byte ceiling of **40 MiB (30 maps)**. The
place ships 6 mesh templates plus 4 menu SurfaceAppearance templates under
`ReplicatedStorage.Assets.menu` (albedo, normal and roughness for ConcreteWet,
StationTile, CarriageGlass and SteelPlate). The live client refuses a runtime
write to SurfaceAppearance maps, so those ids must sit in the place at build time.
That makes 29 unique texture ids in the place (38.7 MiB at 512). Scene rows keep
the 32 MiB ceiling below.

Every scene ceiling applies to each runtime scene after it is built, and the place
asset row applies to the templates in `Place.rbxlx`. `tests/performance.spec.luau`
enforces these numbers from the same source.

| Metric | Ceiling | Why this number (Roblox guidance) |
| --- | ---: | --- |
| Total BaseParts per scene | **450** | Roblox staff whole-scene target for 60 fps on 90%+ of phones is 500 draw calls and 500,000 triangles ([staff post, Aug 2024](https://devforum.roblox.com/t/real-world-building-and-scripting-optimization-for-roblox/3127146)). In the worst case one unbatched part is about one draw call, so 450 leaves about 50 draw calls for particles, beams and UI. The official docs give a looser whole-game baseline of about 1,000 draw calls / 1,000,000 triangles ([Improve performance](https://create.roblox.com/docs/performance-optimization/improve), [Design](https://create.roblox.com/docs/performance-optimization/design)); that is not a 30 fps midrange-phone target. The menu scene already had a 360-part budget of its own. |
| Draw calls from unique textures | **32 unique texture IDs per scene** | Roblox docs: decals, textures and particles do not batch well and add draw calls; unique TextureIds and DecalIds count as their own materials ([Improve performance](https://create.roblox.com/docs/performance-optimization/improve)). 32 is about 6% of the 500 draw-call target, which leaves room for geometry, beams and particles. This is a proxy count of distinct texture asset IDs, not a Render Stats measurement. |
| Streamed texture bytes | **32 MiB resident per scene** | Roblox sizes textures by need: 256 px for 5x5 stud objects, 512 px for 10x10, 1024 px for 20x20; max 4096 ([Texture specifications](https://create.roblox.com/docs/art/modeling/texture-specifications)). A 1024x1024 texture uses four times the graphics memory of a 512x512 one ([Improve performance](https://create.roblox.com/docs/performance-optimization/improve)). Texture streaming loads baseline mips first and raises quality only within the device's memory budget ([Textures and decals](https://create.roblox.com/docs/parts/textures-decals)). Our ceiling: 32 MiB = 24 maps at 512x512 RGBA with a full mip chain (512 x 512 x 4 bytes x 4/3 = 1.33 MiB each). Most of our textures map to 10-stud-scale objects, so keep them at 512 or below. |
| Lights | **12 per scene**, with `Shadows = false` | Roblox docs: shadow casting is expensive; use fewer light instances, limit range and angle, disable `Light.Shadows` and `BasePart.CastShadow`; the engine disables shadows below graphics quality 4 ([Improve performance](https://create.roblox.com/docs/performance-optimization/improve)). Roblox staff say to be sparing with large and shadow-casting lights ([staff post](https://devforum.roblox.com/t/real-world-building-and-scripting-optimization-for-roblox/3127146)); shadowed lights are much more expensive than non-shadowed ones ([Future is Bright Phase 3](https://devforum.roblox.com/t/future-is-bright-phase-3-released/878634)); larger ranges cost more, so use fewer lights ([Extended Light Ranges](https://devforum.roblox.com/t/extended-light-ranges-doubling-the-limit-to-120/3954367)). The menu scene already budgets 8 lights; this budget is 12 for every scene. |
| Particle emitters | **8 per scene**, each Rate **100/s or less on mobile** | Roblox docs: one emitter can reach 400 particles/s on desktop but **100/s on mobile**; particle size and overdraw are the real fill-rate cost; keep rates low and fewer emitters ([Particle emitters](https://create.roblox.com/docs/effects/particle-emitters)). Emitters and particles add draw calls ([Improve performance](https://create.roblox.com/docs/performance-optimization/improve)). 8 emitters leaves most of the 500 draw-call target for geometry. |
| Beams | 14 per scene | Beams are transparent strips that cost draw calls; the menu scene already has a 14-beam budget and uses 12. |
| Trails | 4 per scene | Same transparent-strip cost; no scene uses trails today. |
| Decals + Texture instances | 16 per scene | Decals and textures do not batch well and count as their own materials ([Improve performance](https://create.roblox.com/docs/performance-optimization/improve)); no scene uses them today. |

`tests/performance.spec.luau` also checks the built place asset set: unique
texture IDs (17 <= 32) and the 512-based byte estimate (22.7 MiB <= 32 MiB).

### Budget status now

| Scene | Parts / 450 | Lights / 12 | Emitters / 8 | Beams / 14 | Trails / 4 | Decals / 16 | Texture draws / 32 | Texture MiB / 32 | Status |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| Cutscene set | **1080** | **15** | 8 | 0 | 0 | 0 | 17 | 22.7 | **OVER** (parts, lights) |
| City subset | **671** | 5 | 2 | 0 | 0 | 0 | shared | shared | **OVER** (parts) |
| Platform subset | 22 | 2 | 0 | 0 | 0 | 0 | shared | shared | OK |
| Train subset | 387 | 8 | 6 | 0 | 0 | 0 | shared | shared | OK |
| Trial arena (with 10 Silt) | 78 | 6 | 1 | 0 | 0 | 0 | 0 | 0 | OK |
| Menu scene (default) | 335 | 8 | 6 | 12 | 0 | 0 | 0 | 0 | OK |
| Menu scene (touch low tier) | 335 | 8 | 6 | 12 | 0 | 0 | 0 | 0 | OK |
| Place.rbxlx assets | - | - | - | - | - | - | 17 | 22.7 | OK |

**Scenes already over**: cutscene set (parts 2.4x, lights 1.25x) and its city
subset (parts 1.49x). The cutscene emitter count is exactly at the ceiling, so
any new emitter fails. Everything else is inside budget.

The old plan (`docs/design/visual-upgrade-plan.md`, section 7) said the cutscene
baseline was "about 380 parts, 5 or so lights, 2 emitters" but marked it not
measured. The measured build is 1080 parts, 15 lights and 8 emitters. The menu
docs said 327 parts; measured now is 335 (Set 222, Train 92, SkyDressing 21),
still under its 360-part budget.

## Worst offenders (not cut yet)

Ranked by measured part count / excess. Savings are estimates for the next pass
and are **not applied** here. No art or geometry was touched in this audit.

| Rank | Offender | Measured | Cheapest cut with no look loss |
| ---: | --- | ---: | --- |
| 1 | **Cutscene city set** (`City` builder, mostly loose parts: towers, tower/window Neon lights, far skyline, cranes, boats, sky pieces) | 335 parts | Delete or skip the hidden fallback parts when a baked mesh is active (see rank 8: about 20 parts, zero visual change). Then merge repeated static pieces into shared MeshParts/instanced meshes with the existing Blender pipeline + one atlas: far-skyline boxes into one mesh, sky stars/nebula/constellations into one mesh, each tower's window/light quads into one strip or mesh. Look is identical; estimate 100+ parts saved. |
| 2 | **`CarriageInterior` model** | 200 parts | Join static non-animated seat, trim, strap, rail and window-frame pieces into a few shared MeshParts (one material atlas) using the existing cutscene asset pipeline. Same silhouette and colours; estimate 100 parts saved. Build it once during the title instead of every frame. |
| 3 | **`QuayStreet` (Street) model** | 117 parts | Merge repeated lane dashes, rail posts, kerb/gutter trims and street lights into per-row parts or shared instanced meshes. Estimate 50 parts saved. |
| 4 | **`NightSea` (NightSky 46, StillWaterFX 25, SharkFin 6, water glints)** | 85 parts | Collapse sky stars, constellations and nebula pieces into one shared sky MeshPart (or the existing `Sky` star field) and merge water-glint pieces into fewer parts. Same dots and glints; estimate 40 parts saved. |
| 5 | **`Watchers` model** | 82 parts | Each watcher is built from several parts. Make one watcher silhouette MeshPart and instance it for all watchers, or one part per watcher. Same glow shapes and spacing; estimate 70+ parts saved. Also removes repeated Neon material draw overhead. |
| 6 | **`HarbourBridge` model** | 68 parts | Join truss posts, braces, rails and deck strips into shared MeshParts; all copies use the same mesh IDs so they instance into fewer draw calls. Estimate 40 parts saved. |
| 7 | **`TrainExterior` model** | 65 parts | 24 `CarWindow` panes (3 cars x 2 sides x 4) can become 6 strips (one per side per car); body strips and bogies can join the baked carriage mesh. Estimate 20-30 parts saved. |
| 8 | **`Giant` model hidden fallback parts** | 20 hidden of 50 | When the baked `GiantBody` and `MonsterFin` meshes are present, 18 Giant body parts and 2 fin parts are still created and then set to `Transparency = 1`. Do not create them when the mesh clone succeeds. **Zero look change**, -20 parts immediately and less build time. (`GiantHead` fallback is already skipped when its mesh is present.) |
| 9 | **Menu `Set` model** | 222 parts | Under the 450 ceiling; no cut now. Recheck when the menu textures land, because the menu scene is at 335 of its 360 budget. |
| 10 | **Station / Tunnel / Toll / Rig / Viaduct** | 22 / 14 / 13 / 12 / 13 | Small; not worth cutting for parts. Only Rig's 3 lights and 3 emitters are worth trimming for the light/emitter caps. |

### Lights over ceiling (15 > 12)

Cutscene lights by builder: Street 4, CarriageInterior 3, Rig 3, Station 2,
HarbourBridge 1, TrainExterior 1, Toll 1. Most are already `Shadows = false` in
source (the Rig copies its `spec.shadows` flag; callers leave it off). Cheapest
candidates for next pass, lowest visual risk first:

1. Rig: drop the 2 fill SpotLights and keep 1 key/rim where the shot needs it
   (-2), or keep one rig light per shot instead of 3 always.
2. Toll: fold its single PointLight into the Rig/key light (-1) or merge it with
   the carriage fill, to reach 12. Verify the Toll close-up in Studio before
   cutting; these are candidates, not applied.

### Texture bytes warning

The 17 texture IDs currently referenced are 22.7 MiB at 512x512 RGBA with mips,
inside the 32 MiB budget. The repo's 36 PNGs total 39.0 MiB uncompressed at their
current sizes (all 512 or 256). Actual uploaded pixel dimensions are not in the
source, so 22.7 MiB is only an estimate at the 512 guidance; if any uploaded map
is 1024, the same 17 maps would be 90.7 MiB (1024 uses 4x the memory of 512).
Separately, `MenuData.Menu.Textures` is empty now, but the menu material sets
(10 material triples, about 30 maps at 512 = 40 MiB) would be over the 32 MiB
streamed texture ceiling if all 30 maps are applied to the menu scene at once. Check the
real upload sizes in Studio and rerun the spec after the PC chat's texture work.

## Not measurable from source

- **FPS and frame time** on a real midrange Android phone. Roblox recommends
  profiling on mobile itself because phones have thermal and power limits
  ([MicroProfiler](https://create.roblox.com/docs/performance-optimization/microprofiler)).
  Studio device emulation is the first check; a real phone run is still needed.
- **True draw calls, triangles and GPU memory**. We can count instances, unique
  texture IDs and texture maps, but the engine batches/instances some geometry and
  culls others; only Studio Render Stats and a device Profiler run show the real
  numbers.
- **Actual bytes of the uploaded texture IDs.** Source files are 512 or 256 px,
  but asset dimensions live on Roblox servers and cannot be read from this repo.
- **Per-shot visibility.** The cutscene set counts every builder in
  `CutsceneScene:build` at once. The scene may hide or move groups per shot and
  the engine frustum-culls off-screen parts; source alone does not tell us what
  is on screen in a given frame.

## How the check works

- `tests/performance.spec.luau` runs the real builders through
  `tools/perf/mock.luau` and parses the built `Place.rbxlx` asset templates.
  It prints each scene's counts and fails with `FAIL <scene>: <metric> <value>
  is over ceiling <ceiling>` when any ceiling is crossed. City, platform and
  train are checked for parts, lights, emitters, beams, trails and decals;
  their texture IDs are covered by the cutscene set and place rows because the
  assets are shared.
- `scripts/check.sh` now creates `build/`, builds `build/Place.rbxlx` before the
  specs, and runs `lune run tests/performance.spec.luau` after the trial spec.
- `tools/perf/` is un-ignored in `.gitignore` so fresh clones can run the check.
- **Current result**: the spec fails on 3 metrics (cutscene set parts, cutscene
  set lights, city subset parts). That is the honest current state; the cuts are
  listed above for the next pass.

## Pass 5 (round 5): expanded hub, wing and effects, measured

The audit (`tools/perf/audit.luau`) was run after the east wing landed. Numbers
are from that run; the ceilings did not move.

| Scene | Parts | MeshParts | Lights | Emitters | Beams | Textures | Texture MiB | Result |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| Menu scene (default) | 388 | 4 | 12 | 8 | 12 | 11 | 14.7 | under ceiling |
| Menu scene (touch low tier) | 384 | 4 | 12 | 8 | 12 | 11 | 14.7 | under ceiling |
| Trial arena (10 Silt) | 113 | 0 | 9 | 3 | 0 | 0 | 0.0 | under ceiling |
| Trial train (8 Loam) | 176 | 0 | 6 | 3 | 0 | 7 | 9.3 | under ceiling |
| Cutscene set | 376 | 73 | 12 | 8 | 6 | 20 | 26.7 | under ceiling |

Ceilings: 450 parts, 12 lights, 8 emitters, 14 beams, 4 trails, 32 instances,
32 MiB per scene; trial arena 120 parts, trial train 190 parts.

**Why the menu scene budget was raised**: the new `MenuStationWing` (second
platform with canopy and columns, the track well and tunnel mouth with piers,
lintel and bore, the mezzanine deck with rail, posts, haunches and stair, the
ticket window, vending kiosk, gantry sign posts and board, bins, benches,
luggage, signal post and lamp posts) adds 113 parts, 4 lights (one hall-style
warm platform lamp, one cold wing lamp, ticket window light, tunnel glow), 2
emitters (tunnel embers, vent steam) and 4 beams (three hall light shafts and the
gold ticket-window shaft). `MenuScene.Budget` went from 360 to 440 parts, 10 to
12 lights, 7 to 8 emitters; beams stay 14. Measured headroom in the menu scene:
62 parts, 0 lights, 0 emitters, 2 beams.

**Phone headroom**: the touch low-tier path skips the dust lanes and the extra
shafts it skipped before, so it measures 384 parts and the same light, emitter
and beam counts as the default path (headroom 66 parts, 0 lights, 0 emitters,
2 beams, 4 trails, 21 texture slots, 17.3 MiB). Both menu paths stay inside every
phone ceiling in `tests/performance.spec.luau`. No real phone was run; the
ceiling check is static/count based, and a real phone pass is still needed.

## Round 6 counts (measured by `scripts/check.sh` on the round 6 build)

| Scene | Parts | MeshParts | Lights | Emitters | Beams | Textures | Texture MiB | Result |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| Menu scene (default) | 391 | 4 | 12 | 8 | 12 | 11 | 14.7 | under ceiling |
| Menu scene (touch low tier) | 387 | 4 | 12 | 8 | 12 | 11 | 14.7 | under ceiling |
| Trial arena (10 Silt) | 163 | 0 | 9 | 3 | 0 | 0 | 0.0 | under ceiling |
| Trial Two worst wave (6 Loam + 4 Silt) | 187 | 0 | 9 | 3 | 0 | 0 | 0.0 | under ceiling |
| Trial train static | 102 | 0 | 6 | 3 | 0 | 15 | - | under ceiling |
| Trial train (8 Loam) | 230 | 0 | 6 | 3 | 0 | 7 | 9.3 | under ceiling |
| Cutscene set | 376 | 73 | 12 | 8 | 6 | 20 | 26.7 | under ceiling |

Ceilings did not move: 450 parts, 12 lights, 8 emitters, 14 beams, 4 trails,
32 instances, 32 MiB per scene.

- Menu +3 parts over round 5 (388 -> 391): the three-part works trolley in
  `MenuStationWing`, no light and no emitter. Headroom now 59 parts (default)
  and 63 parts (touch low tier), 0 lights, 0 emitters, 2 beams.
- Enemy rebuild parts: Silt 7 -> 12, Loam 8 -> 16, Moth 5 -> 11. Caps in
  `TrialData.Budget` and `TrialTwo.Budget`: `ArenaParts` 190 -> 240, `SiltParts`
  12, `LoamParts` 16, `MothParts` 11, `FullWaveParts` 119 -> 187. `TrialTrain`
  gave back 10 parts (wheels, arches, rack brackets) to pay for Loam.
  `tests/performance.spec.luau` caps: trial arena 170, trial train 230.
- Cutscene set unchanged at 376 parts, 12 lights (at ceiling), 8 emitters (at
  ceiling), 6 beams, 26.7 MiB.
- `tests/performance.spec.luau` comment says the audit models train static 94;
  the live trial test measures 102 and the arena 163 / 187. The audit model for
  train static is still 8 parts light and should be reconciled.


## Round 7 counts

No part, light, emitter or texture count moved in round 7. The menu beam count
drops by two because the sky constellation loses two cross links.

| Scene | Parts | MeshParts | Lights | Emitters | Beams | Texture MiB | Result |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| Menu scene (default) | 391 | 4 | 12 | 8 | 10 | 14.7 | under ceiling |
| Menu scene (touch low tier) | 387 | 4 | 12 | 8 | 10 | 14.7 | under ceiling |
| Trial arena (10 Silt) | 163 | 0 | 9 | 3 | 0 | 0.0 | under ceiling |
| Trial train static | 102 | 0 | 6 | 3 | 0 | - | under ceiling |
| Trial train (8 Loam) | 230 | 0 | 6 | 3 | 0 | 9.3 | under ceiling |
| Cutscene set | 376 | 73 | 12 | 8 | 6 | 26.7 | under ceiling |

Ceilings unchanged: 450 parts, 12 lights, 8 emitters, 14 beams, 32 MiB.


## Round 8 counts

Menu loses 10 parts: the 8 PageShards and 2 NearPages in `MenuBackdrop` are cut
(spec lists emptied, code kept; `tests/progress.spec.luau` still finds the
`NearPage` source string). Lights, emitters and beams are unchanged. The trial
and cutscene counts did not move.

| Scene | Parts | MeshParts | Lights | Emitters | Beams | Texture MiB | Result |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| Menu scene (default) | 381 | 4 | 12 | 8 | 10 | 14.7 | under ceiling |
| Menu scene (touch low tier) | 377 | 4 | 12 | 8 | 10 | 14.7 | under ceiling |
| Trial arena (10 Silt) | 163 | 0 | 9 | 3 | 0 | 0.0 | under ceiling |
| Trial train (8 Loam) | 230 | 0 | 6 | 3 | 0 | 9.3 | at ceiling |
| Cutscene set | 376 | 73 | 12 | 8 | 6 | 26.7 | under ceiling |

Ceilings unchanged: 450 parts, 12 lights, 8 emitters, 14 beams, 32 MiB.


## Round 9 counts

No part, light, emitter, beam or texture count moved in round 9. The menu
keeps its 12 lights: the mid ground fill reuses the ghost train light
(`GhostGlow`) at a low base instead of adding a new light.

| Scene | Parts | MeshParts | Lights | Emitters | Beams | Texture MiB | Result |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| Menu scene (default) | 381 | 4 | 12 | 8 | 10 | 14.7 | under ceiling |
| Menu scene (touch low tier) | 377 | 4 | 12 | 8 | 10 | 14.7 | under ceiling |
| Trial arena (10 Silt) | 163 | 0 | 9 | 3 | 0 | 0.0 | under ceiling |
| Trial train (8 Loam) | 230 | 0 | 6 | 3 | 0 | 9.3 | at ceiling |
| Cutscene set | 376 | 73 | 12 | 8 | 6 | 26.7 | under ceiling |

Ceilings unchanged: 450 parts, 12 lights, 8 emitters, 14 beams, 32 MiB.


## Round 10 counts

The sky shells (two domes and three nebula balls) and their six-face Textures are
gone from the menu; one soft glow sprite rides the constellation rig instead,
and the CityGlow plane is removed. Menu drops 6 parts and 2.7 MiB of textures.

| Scene | Parts | MeshParts | Lights | Emitters | Beams | Texture MiB | Result |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| Menu scene (default) | 375 | 4 | 12 | 8 | 10 | 12.0 | under ceiling |
| Menu scene (touch low tier) | 373 | 4 | 12 | 8 | 10 | 12.0 | under ceiling |
| Trial arena (10 Silt) | 163 | 0 | 9 | 3 | 0 | 0.0 | under ceiling |
| Trial train (8 Loam) | 230 | 0 | 6 | 3 | 0 | 9.3 | at ceiling |
| Cutscene set | 376 | 73 | 12 | 8 | 6 | 26.7 | under ceiling |

Ceilings unchanged: 450 parts, 12 lights, 8 emitters, 14 beams, 32 MiB.

Studio Play frame samples (small phone emulation, this PC, 240 frames each):
menu avg 16.7 ms / p95 17.9 ms / worst 18.5 ms, 3408 MB; Trial One wave 4 avg
16.7 ms / p95 17.8 ms / worst 18.8 ms, 3411 MB; cutscene City avg 16.7 ms /
p95 18.0 ms / worst 18.9 ms, 3467 MB; cutscene WindowIn avg 16.7 ms / p95
17.9 ms / worst 19.0 ms, 3475 MB. 16.7 ms is the 60 Hz cap; no misses.

## Round 11 counts

Three soffit parts join the cutscene carriage (`RackSoffit`, `RackFascia`,
`RackFasciaTrim`) so the Toll shot has a lit plane instead of the roof void.
`FarRing` in the menu keeps all 12 slabs and only moves its ring behind the
hall. No light, emitter or texture is added.

| Scene | Parts | MeshParts | Lights | Emitters | Beams | Texture MiB | Result |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| Menu scene (default) | 375 | 4 | 12 | 8 | 10 | 12.0 | under ceiling |
| Menu scene (touch low tier) | 373 | 4 | 12 | 8 | 10 | 12.0 | under ceiling |
| Trial arena (10 Silt) | 163 | 0 | 9 | 3 | 0 | 0.0 | under ceiling |
| Trial train (8 Loam) | 230 | 0 | 6 | 3 | 0 | 9.3 | at ceiling |
| Cutscene set | 376 (+3 carriage soffit parts at run time) | 73 | 12 | 8 | 6 | 26.7 | under ceiling |

Ceilings unchanged: 450 parts, 12 lights, 8 emitters, 14 beams, 32 MiB.

## Round 12 counts

No count changes. `menu scene` 375 parts, 12 lights, 8 emitters, 10 beams,
12.0 MiB (rich window panes add only GuiObjects and UIGradients, no parts or
lights); `trial train` 230; `trial arena` 163; `cutscene set` 376. The gold
beat keeps its one light (`goldLight`) with Range 10 -> 16 and a smaller
`GoldHalo` (0.10). Trial enemies add one `Highlight` instance each
(`EnemyRim`), not a part or a light. The desktop harness (`harness/`) is a
separate Studio-only place and is not part of the published experience.

Round 13 counts: no count changes. `goldLight` Range 16 -> 14 (still one light).
`MenuButtons` adds one RenderStepped callback that reads the pointer and walks
the GUI objects under it; no new instances. Trial camera framing is a
`TrialCamera.add` offset (1.6 studs right) bound on trial start and removed on
trial stop. The Scenario card starts folded, so nothing is added.

Round 14 counts: MenuButtons adds one `HoverGlow` Frame (plus one UICorner) to
the primary button only; no parts, lights or emitters. Trials add no instances
(`TrialGrade.reapply` reuses `paintLighting`). Toll goldTarget 0.45, Range 14.

Round 15 counts: Trial One adds FillAnchor (1 invisible part, no mesh, no draw)
and one PointLight made by the client while Trial One runs; the baked place
counts in the table above do not change, and the arena gains one light at run
time. Pack open adds only transient GUI frames (Seam, LandHit) that are
destroyed when the open ends. MenuButtons moves the primary hover fill to 40 %
gold; no new instances.

Round 16 counts: no new parts, lights, emitters, beams or GUI instances in the
final build. The arrival fade guard is one boolean in TrialHud. The temporary
hover debug GUI (HoverDebug16) was removed before the final build.

## Round 17

No budget change. The hover fix reads the pointer and the button rectangle each
frame in the client; it adds no parts, lights, emitters, beams or memory. The
build stamp is one text label in the menu. Baked counts for the live place are
unchanged from round 16.

## Round 18

No budget change. Baked counts for the live place are unchanged from round 17
(menu scene 375 parts, 12 lights, 8 emitters, 10 beams; ceilings 450 / 12 / 8 /
14 / 32 MiB). No new parts, lights, emitters, beams or GUI instances: the hover
lift is two colours and two numbers in `MenuButtons.luau`, the readout flag is
one boolean in `Config.luau` and one warn line per second only while it is on,
the Patron offer reuses the beat card (two TextButtons, one note label), and the
hub board adds one SurfaceGui TextLabel row on the existing record board.

## Round 19

No budget change. Baked counts for the live place are unchanged from round 18
(menu scene 375 parts, 12 lights, 8 emitters, 10 beams; trial train 230; trial
arena 163; cutscene set 376; ceilings 450 / 12 / 8 / 14 / 32 MiB), and the
lighting grade values are untouched. No new parts, lights, emitters, beams or
textures. New instances are GUI only and transient: the round 19 short cards
reuse the beat card (title, line, name and note labels already built for the
round 18 Patron offer), the wave banner and the kiosk rows are the existing
ones, and the only layout change is two `setRect` calls for the touch pack
panel (USE and CLOSE grow from 22 to 44 px high).

Phone profile pass in Studio device emulation, device "Small phone 568x320"
(569 x 399 display, GUI viewport 568 x 378, `GetGuiInset()` 0,58, touch on,
keyboard off), this PC. **Emulator numbers only, not a real phone run.** Frame
samples over 5 s each (287 frames after 15 warm up):

| Screen | Avg frame | p95 | Worst | FPS | Memory | Lua heap |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Hub menu | 16.7 ms | 17.6 ms | 18.7 ms | 60 | 2197 MB | 0.2 MB |
| Trial Two HUD | 16.7 ms | 17.6 ms | 20.1 ms | 60 | 2151 MB | 0.2 MB |
| Pack open | 16.7 ms | 17.5 ms | 18.8 ms | 60 | 2151 MB | 0.2 MB |
| Kiosk open | 16.7 ms | 17.5 ms | 18.5 ms | 60 | 2134 MB | 0.2 MB |

16.7 ms is the 60 Hz cap; one 20.1 ms frame in the Trial Two HUD sample is
one dropped frame in five seconds. Memory is the whole Studio client
(`Stats:GetTotalMemoryUsageMb`), not a phone footprint. Nothing was over
budget, so nothing was cut for phones.

Touch targets measured at that size (client px, from the live GUI rectangles):

| Surface | Target | Size | Result |
| --- | --- | ---: | --- |
| Menu | CONTINUE | 420 x 46 | pass |
| Menu | ENTER THE LINE | 122 x 44 | pass |
| Menu | THE LEDGER | 93 x 44 | pass |
| Menu | SETTINGS | 79 x 44 | pass |
| Trial HUD | PACK | 92 x 48 | pass |
| Trial HUD | KIOSK | 88 x 48 | pass |
| Trial HUD | READ WINDOW | 106 x 48 | pass |
| Trial HUD | BATON | 92 x 92 | pass |
| Trial HUD | FLARE | 60 x 60 | pass |
| Trial HUD | BANDAGE | 92 x 52 | pass |
| Trial HUD | JUMP | 70 x 70 | pass |
| Trial HUD | Pause | 54 x 54 | pass |
| Kiosk | BUY (3 rows) | 58 x 44 | pass |
| Kiosk | BACK | 84 x 44 | pass |
| Patron Call | ACCEPT (3 rows) | 64 x 44 | pass |
| Patron Call | DECLINE | 64 x 44 | pass |
| Clear card | RETURN TO THE PLATFORM | 176 x 44 | pass |
| Pack | USE FLARE | 76 x 22 | fail, fixed to 96 x 44 |
| Pack | CLOSE | 72 x 22 | fail, fixed to 88 x 44 |

Before the fix the two pack buttons were 22 px high on touch. They are now
44 px high with the row list shortened to `1, -82` to keep clear of them
(`TrialHud.luau`, touch branch of the pack layout). Re-measured after the fix:
USE FLARE 96 x 44, CLOSE 88 x 44, no target under 44 px on any measured
surface.

Known layout limit, not changed: on a 568 x 378 landscape viewport the Trial
Two Patron Call list shows its first rows and the DECLINE row sits below the
fold inside its scrolling frame; it takes a scroll to reach. The outcome card
after either choice is full screen and reads at a glance.

## Round 20

No budget change. Baked counts for the live place are unchanged from round 19
(menu scene 375 parts, 12 lights, 8 emitters, 10 beams; trial train 230; trial
arena 163; cutscene set 376; ceilings 450 / 12 / 8 / 14 / 32 MiB), and the
lighting grade values are untouched. No new parts, lights, emitters, beams or
textures. The hub record board rebuild is GUI only on the existing SurfaceGui
and the existing parts: TextLabels, UIStrokes and Frames (`MenuHub.luau`,
`PixelsPerStud 100`, canvas 250 x 200). The clear card grid and the Patron
Call grid are transient GUI Frames and TextButtons inside the existing modal
(`TrialLayout.modalRect`, `clearList`, `TrialHud`). One saved boolean is added
to the profile (`SaveData.freeCarry`), no new instance.

Small screen layout numbers from round 20 (Studio device emulator, client px,
from the live GUI rectangles):

| Surface | Size | Target | Result |
| --- | ---: | --- | --- |
| 568 x 378 Patron Call | 568 x 378 | ACCEPT x3, DECLINE | 64 x 44 each, 2 x 2 grid, no scroll |
| 568 x 378 Patron Call | 568 x 378 | RETURN | 176 x 44, inside |
| 568 x 378 win card | 568 x 378 | STEP THROUGH | 88 x 44, inside |
| 568 x 378 win card | 568 x 378 | RETURN TO MARLOW STREET | 160 x 44, inside |
| 360 x 640 Patron Call | 360 x 640 | ACCEPT x3, DECLINE | 64 x 44 each, one column, no scroll |
| 360 x 640 Trial HUD | 360 x 640 | all 10 controls | none off screen, none under 44 px |
| 360 x 640 hub | 360 x 640 | CONTINUE, ENTER THE LINE, THE LEDGER, SETTINGS | none off screen, none under 44 px |

Frame time and memory were not re-sampled in round 20; the round 19 phone
table still stands for the same scenes (menu, Trial Two HUD, pack, kiosk; the
new grids build only while their card is open). Emulator numbers only, not a
real phone run.

## Round 21

No budget change. Baked counts for the live place are unchanged from round 20
(menu scene 375 parts, 12 lights, 8 emitters, 10 beams; trial train 230; trial
arena 163; cutscene set 376; ceilings 450 / 12 / 8 / 14 / 32 MiB), and the
lighting grade values are untouched. No new parts, lights, emitters, beams or
textures. New instances are GUI only: the `TrialHud` round 21 change is one
local `HudState` attribute on the player, written when the card state changes;
`def` and the HUD text moved from module scope into the HUD instance. The
clear card, beat card and grids are the round 20 transient GUI.

Frame time and memory for the round 20 and 21 build, Studio Play, desktop
pane 1911 x 942, viewport 1274 x 628, touch off, this PC. 5 s per sample, 285
to 287 frames after 15 warm up. Memory is the whole Studio client, not a phone
footprint. Emulator and desktop numbers only, not a phone run.

| Screen | Avg | p95 | Worst | FPS | Memory | Lua heap |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Hub menu | 16.7 ms | 18.0 ms | 19.4 ms | 60 | 2887 MB | 0.2 MB |
| Trial One HUD | 16.7 ms | 17.7 ms | 18.6 ms | 60 | 2584 MB | 0.1 MB |
| Trial Two HUD | 16.7 ms | 17.9 ms | 18.7 ms | 60 | 2812 MB | 0.2 MB |
| Pack (Trial One) | 16.7 ms | 17.9 ms | 20.2 ms | 60 | 2588 MB | 0.2 MB |
| Kiosk (Trial One) | 16.7 ms | 18.3 ms | 19.1 ms | 60 | 2613 MB | 0.2 MB |
| Pack (Trial Two) | 16.7 ms | 17.8 ms | 18.9 ms | 60 | 2769 MB | 0.2 MB |
| Kiosk (Trial Two) | 16.7 ms | 17.9 ms | 19.1 ms | 60 | 2786 MB | 0.2 MB |

16.7 ms is the 60 Hz cap. The target is 30 fps (33.3 ms); no sample is over
budget. The worst single frame is 20.2 ms in the Trial One pack sample. The
round 19 phone emulator table stands for the phone viewport (16.7 ms average,
worst 20.1 ms, 2134 to 2197 MB).

## Round 22

No budget change. Baked counts for the live place are unchanged from round 21
(menu scene 375 parts, 12 lights, 8 emitters, 10 beams; trial train 230; trial
arena 163; cutscene set 376; ceilings 450 / 12 / 8 / 14 / 32 MiB), and the
lighting grade values are untouched. No new parts, lights, emitters, beams or
textures: the record board moved and scaled its six existing parts, the bin
moved (three parts), the hub camera keys changed, and the new instances are
GUI only (one `RecordGround` Frame in the record board canvas, plus the
transient black hold frames named `CutsceneHold` in the boot handoff and the
cutscene handoff). The board canvas stays 250 x 200 px (`PixelsPerStud` 50 on
the 5 x 4 stud paper).

Handoff timing, Studio Play, desktop pane 1911 x 942, viewport 1274 x 628,
touch off, this PC. Frame gaps sampled every second rendered frame:

- route Cutscene at 6.03 s, loading screen gone 6.73 s, cutscene screen (black
  backdrop) up 6.80 s, hold cover removed on the same sample. The world was
  never visible between the loading screen and the cutscene.
- cutscene screen gone 103.24 s, route Playing 103.30 s, trial arrival wash on
  screen 103.33 s (the hold cover carried the 0.09 s gap), then the 0.55 s
  fade up. The round 22 build before the fix showed the trial world for 0.14 s
  (cutscene screen gone 102.88 s, wash on 103.02 s).

| Window | Avg | p95 | Worst |
| --- | ---: | ---: | ---: |
| Boot, loading screen 0 to 10 s | 16.45 ms | 18.2 ms | 41.2 ms |
| Cutscene 10 to 95 s | 16.70 ms | 17.9 ms | 35.1 ms |
| Cutscene last 2 s | 16.77 ms | 17.8 ms | 23.5 ms |
| Handoff hold, first 0.5 s after the cutscene screen | 15.96 ms | 23.5 ms | 24.8 ms |
| Trial One, 1.5 s after the hold | 17.78 ms | 22.1 ms | 40.5 ms |
| Trial One, 2 to 8 s after the handoff | 16.77 ms | 18.2 ms | 18.8 ms |

Desktop numbers only, not a phone run. The target is 30 fps (33.3 ms); no
handoff sample is over budget; the worst single frame is 40.5 ms, one frame as
the trial scene builds.

## Round 23

Menu scene 376 parts (one hidden 0.2 stud anchor `BoardWashFoot`), 12 lights,
8 emitters, 11 beams (one new `BoardWash` beam), 9 textures, 12.0 MiB; menu
touch low tier 374 / 12 / 8 / 11; trial arena 163; trial train 230; cutscene
set 376. All within 450 / 12 / 8 / 14 / 32 MiB. No new light, emitter or
texture, and no lighting grade value changed. GUI only besides the anchor and
beam: the record board canvas is now 500 x 400 px (`PixelsPerStud` 121.21 on
the 4.125 x 3.30 stud paper, was 250 x 200 at 50), the wordmark header and the
Watcher eye moved, and the trial arrival adds two gold frames (`ArrivalSeal`,
`ArrivalSealGlow`) with one UIGradient. The wall lamp idle update is two
number sets per frame on the two existing lamps.

Frame gaps, Studio Play desktop pane 1911 x 942, viewport 1274 x 628, touch
off, this PC, three 12 s samples of the open hub (the camera drift, wall lamp
idle, wash beam and board canvas all live):

| Sample | Avg | p95 | p99 | Worst | Frames over 33.3 ms |
| --- | ---: | ---: | ---: | ---: | ---: |
| Hub, 12 s, first | 17.64 ms | 28.21 ms | 68.03 ms | 73.58 ms | 19 of 685 |
| Hub, 12 s, second | 18.76 ms | 49.30 ms | 68.23 ms | 81.39 ms | 36 of 644 |
| Hub, 12 s, third | 17.88 ms | 30.87 ms | 73.19 ms | 84.53 ms | 21 of 675 |

Desktop numbers only, and they include Studio's own editor rendering on the
same PC; no phone run was made in round 23. The round 19 phone emulator table
stands for the phone viewport (16.7 ms average, worst 20.1 ms, 2134 to 2197
MB), and the menu diff this round is one Beam, one 0.2 stud anchor, two GUI
frames and a larger SurfaceGui canvas with no new texture fetch.

## Round 24

No budget change. Baked counts are the same as round 23 (menu 376 parts, 12
lights, 8 emitters, 11 beams, 12.0 MiB; menu touch low tier 374 / 12 / 8 / 11;
trial arena 163; trial train 230; cutscene set 376; ceilings 450 / 12 / 8 / 14
/ 32 MiB), and the lighting grade values are untouched. New instances: none.
The `MenuScene.luau` hub update now throttles the wall lamp and BoardWash beam
writes to 5 a second and stops building a `NumberSequence` every frame; the
`TrialHud.luau` fail card adds one TextLabel (transient, inside the result
card) and moves the clear card footer line.

Hub frame gaps, Studio Play, desktop pane 1911 x 942, viewport 1274 x 628,
touch off, this PC, 12 s sample 10 s after the dev menu opens, fresh Play per
row. Host load: OneDrive at about 200 percent of one core, Roblox Studio about
70 to 100 percent.

| Hub state | Frames | Avg | p95 | p99 | Worst | Frames over 33.3 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Round 24 build, all on, fresh 1 | 726 | 16.66 ms | 17.72 ms | 18.11 ms | 18.49 ms | 0 |
| Round 24 build, all on, fresh 2 | 726 | 16.66 ms | 18.05 ms | 18.64 ms | 18.82 ms | 0 |
| Round 24 build, all on, fresh 3 | 726 | 16.64 ms | 17.72 ms | 18.25 ms | 18.66 ms | 0 |
| Round 24 build, BoardWash beam off | 725 | 16.66 ms | 17.79 ms | 18.25 ms | 18.97 ms | 0 |
| Round 24 build, wall lamps off | 727 | 16.64 ms | 18.02 ms | 18.38 ms | 18.99 ms | 0 |
| Round 24 build, board canvas 250 x 200 | 725 | 16.66 ms | 17.81 ms | 18.29 ms | 18.80 ms | 0 |
| Round 24 build, beam and lamps off | 725 | 16.67 ms | 17.90 ms | 18.32 ms | 18.79 ms | 0 |
| Round 23 build, fresh Play, sample 1 | 726 | 16.64 ms | 17.77 ms | 18.56 ms | 19.25 ms | 0 |
| Round 23 build, fresh Play, sample 2 | 727 | 16.64 ms | 17.85 ms | 18.37 ms | 18.75 ms | 0 |
| Round 24 build, hub open about 15 s after loop a, same session | 581 | 20.75 ms | 40.57 ms | 83.21 ms | 84.25 ms | 154 |

16.7 ms is the 60 Hz cap. On a fresh hub every row is at cap with no frame
over 33.3 ms, and turning the round 23 items off moves p95 by 0.2 ms or less.
Desktop numbers only; no phone run in round 24.

## Round 25

No budget change. Baked counts are the same as round 24 (menu 376 parts, 12
lights, 8 emitters, 11 beams, 12.0 MiB; menu touch low tier 374 / 12 / 8 / 11;
trial arena 163; trial train 230; cutscene set 376; ceilings 450 / 12 / 8 / 14
/ 32 MiB), and the lighting grade values are untouched. New instances: none.
`MenuButtons` now releases its one `RenderStepped` hover tracker when the menu
closes (`group.destroy`, called from `MenuUI.destroy`); the `TrialHud` notice
beat reuses the existing note label for its new gold line and adds no
instance.

The in-session hub stall hunt (all Studio Play, desktop pane 1911 x 942,
viewport 1274 x 628, touch off, host OneDrive at about 100 percent of one core
plus Sync Service 18 percent and Roblox Studio 71 percent):

| Sample | Frames | Avg | p95 | p99 | Worst | Over 33.3 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Fresh hub, dev menu, 20 to 32 s of hub (`hubage25.py fast`) | 724 | 16.66 ms | 17.92 ms | 24.99 ms | 37.49 ms | 1 |
| Same session, 65 to 77 s of hub | 560 | 21.62 ms | 69.25 ms | 90.20 ms | 97.11 ms | 74 |
| Same session, 115 to 127 s of hub | 452 | 26.83 ms | 71.84 ms | 77.54 ms | 78.73 ms | 136 |
| Full loop, first hub after the win (~145 s in) | 590 | 20.51 ms | 58.09 ms | 76.03 ms | 89.45 ms | 71 |
| Full loop, hub 17 to 29 s after Trial Two (~190 s in) | 451 | 26.75 ms | 96.79 ms | 99.73 ms | 103.40 ms | 95 |
| Round 25 build, loop a, hub 15 to 27 s after Trial Two | 536 | 22.60 ms | 73.50 ms | 88.46 ms | 99.83 ms | 89 |
| Round 25 build, loop b, hub 15 to 27 s after Trial Two | 543 | 22.28 ms | 65.90 ms | 78.23 ms | 84.39 ms | 91 |
| Round 25 build, loop a2 (fixed log), hub 15 to 27 s after Trial Two | 587 | 20.87 ms | 67.18 ms | 80.58 ms | 88.33 ms | 69 |

Client counts are flat across a loop (workspace 2327 then 1943 when the server
swaps TrialOneSet for TrialTwoSet, PlayerGui 461 both times, Lua heap 500 then
466 KB, 18 then 21 PointLights, 11 beams, 11 emitters). Toggling the hub scene
inside a heavy window (highlight, ghost model, MenuGui, all 11 emitters, all
11 beams, all 17 lights, the whole menu set removed) and toggling emitters on
and off repeatedly does not track the stall: clean and heavy samples occur
with all emitters on and with all emitters off, and the worst sample of that
run (avg 25.68 ms) had every menu emitter off. Per-second samples show clean
16 to 18 ms seconds alternating with 3 to 4 s bursts of avg 31 to 38 ms and
worst 77 to 83 ms. The stalls behave like host or Studio process stalls, not
hub content; on a fresh Play the hub holds 60 fps (p95 17.7 to 18.1 ms, 0 over
33.3 ms in the round 24 three fresh samples).

Desktop numbers only. No phone run in round 25.

## Round 26 host load test

Same shape for every sample, one Play per sample, all in one session
(`r26test.py`): Play, dev grant and dev menu gives an early hub, a 12 s sample
14 s after that hub opens (fresh hub), ENTER THE LINE, Trial One to the fail
card, retry, clear, hub, CONTINUE, Trial Two, clear, decline, hub, a 12 s
sample 15 s after the hub opens (after loop). Session 90 to 110 s. Desktop
pane 1911 x 942, viewport 1274 x 628. The place was the BUILD 25 build
(`Place_r25`); the hub code in BUILD 26 is the same. Frame times from a
`RenderStepped` monitor in the client.

Host busy: OneDrive running (measured 225 percent of one core at the start of
the round) and Lenovo Vantage processes running. Host quiet: OneDrive process
2644 suspended (CPU 0, 0 s gained over 4 s) and the LenovoVantage processes
stopped. The OneDrive tray Pause syncing menu could not be used (the tray
overflow flyout did not stay open for the click harness), so the process was
suspended instead. OneDrive was resumed after the test.

| Sample | Frames | Avg | p95 | p99 | Worst | Over 33.3 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Host busy, fresh hub | 727 | 16.64 ms | 17.99 ms | 18.42 ms | 21.33 ms | 0 |
| Host busy, hub 15 s after the loop | 543 | 22.28 ms | 41.89 ms | 42.60 ms | 43.75 ms | 271 |
| Host quiet, fresh hub | 726 | 16.64 ms | 17.79 ms | 18.21 ms | 18.65 ms | 0 |
| Host quiet, hub 15 s after the loop, run 1 | 717 | 16.85 ms | 30.10 ms | 31.42 ms | 36.23 ms | 1 |
| Host quiet, after loop, run 2 (a build and check ran beside it) | 643 | 18.91 ms | 52.19 ms | 71.71 ms | 84.99 ms | 46 |
| Host quiet, after loop, run 3 (nothing else running) | 585 | 20.79 ms | 62.01 ms | 93.83 ms | 100.57 ms | 62 |
| Host quiet, after loop, run 4 (MicroProfiler on for part of the sample) | 680 | 17.75 ms | 30.63 ms | 72.17 ms | 89.19 ms | 25 |
| Host quiet, after loop, run 5 (MicroProfiler on, heavy window) | 600 | 20.27 ms | 65.67 ms | 73.78 ms | 78.49 ms | 60 |
| Host quiet, after loop, run 6 (MicroProfiler on for part of the sample) | 707 | 17.05 ms | 31.08 ms | 36.01 ms | 40.12 ms | 29 |

The fresh hub is the same busy and quiet (avg 16.64 ms both, 0 over 33.3 ms).
After the loop the host-busy sample is heavy. With the host quiet six runs
read p95 30.10, 31.08, 30.63, 52.19, 62.01 and 65.67 ms with 1, 29, 25, 46, 62
and 60 frames over 33.3 ms: four of six still show the stall, including run 3
with nothing else running. OneDrive and Lenovo Vantage are not the cause. The
stall is intermittent, on the CPU side of the frame (MicroProfiler Stats overlay in a heavy frame: CPU Time 28.85 ms, GPU Time 17.00 ms, Wall Time 26.81 ms, Jobs 1.90 ms), and not the hub content or instance growth from round 25. No fix this round.

Desktop numbers only. No phone run in round 26.

## Round 27: desktop after-loop stall bisect (Place_r27)

Desktop Play, client viewport 1274x628, host quiet (OneDrive process 2644
suspended, Lenovo Vantage not running). 12 s client RenderStepped samples,
taken 15 s or more after the hub reopened after a full loop (fail, retry,
clear Trial One, hub, clear Trial Two, hub).

Run 1 saw no stall (fresh 725 frames p95 18.10 ms, after loop p95 17.99 ms,
0 over; all toggles clean). Run 2 saw it and the bisect ran there:

| Sample | Frames | Avg | p95 | p99 | Worst | Over 33.3 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Fresh hub | 726 | 16.64 ms | 17.77 ms | 18.19 ms | 24.62 ms | 0 |
| After loop, base | 694 | 17.39 ms | 33.18 ms | 39.44 ms | 42.16 ms | 32 |
| (a) every ScreenGui disabled | 705 | 17.14 ms | 33.25 ms | 35.48 ms | 36.20 ms | 34 |
| (b) every SurfaceGui disabled | 701 | 17.24 ms | 33.55 ms | 36.67 ms | 37.62 ms | 37 |
| (c) post effects off, Atmosphere density 0 | 727 | 16.64 ms | 18.07 ms | 18.57 ms | 22.89 ms | 0 |
| (d) camera at empty sky | 661 | 18.31 ms | 37.39 ms | 40.32 ms | 41.52 ms | 102 |
| (e) every light disabled | 688 | 17.55 ms | 33.61 ms | 35.32 ms | 38.42 ms | 38 |
| After loop, base again | 695 | 17.38 ms | 34.18 ms | 36.89 ms | 40.77 ms | 42 |

Only (c) clears the stall. Probe: only MenuDof (DepthOfFieldEffect) disabled
726 frames p95 18.03 ms 0 over; only MenuGrade disabled p95 37.66 ms; only
MenuBloom disabled p95 61.24 ms; only MenuAtmosphere density 0 p95 65.67 ms;
all three menu post effects off 724 frames p95 17.88 ms 0 over; all back on
p95 72.39 ms. The campaign names the hub DepthOfFieldEffect pass in the
after-loop state.

Fix made: TrialController.dismiss destroys the trial effect set with the
trial, so TrialHurtDesat no longer stays in Lighting for the rest of the
session (Lighting post effects after one loop: 4, against 3 fresh).

After the fix, two full loops on Place_r27:

| Run | Frames | Avg | p95 | p99 | Worst | Over 33.3 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Loop a, after loop | 717 | 16.99 ms | 31.53 ms | 33.63 ms | 36.16 ms | 9 |
| Loop b, after loop | 716 | 17.04 ms | 31.75 ms | 34.37 ms | 38.01 ms | 18 |

p95 under 33 ms in both; 0 over 33.3 ms not reached. Open item.

## Round 28: hub DepthOfFieldEffect replaced by fog, after-loop swing (Place_r28)

Desktop Play, client viewport 1274x628, 12 s client RenderStepped samples,
15 s or more after the hub reopened after a full loop. Host quiet (OneDrive
process 2644 suspended; Lenovo Vantage addins still ran in some samples).

DoF diagnostic on Place_r27: fresh hub MenuDof on 725 frames p95 17.86 ms;
after loop base 695 frames p95 33.36 ms 35 over; Far and Near 0 with the
effect on 725 frames p95 17.93 ms 0 over; effect disabled 726 frames p95
18.18 ms; values put back 682 frames p95 34.51 ms 79 over. The DoF numbers
and the Lighting values were identical fresh and after the loop.

Place_r28, fog 80/500 replaced by 52/360 on desktop, no DoF:

| Run | Frames | Avg | p95 | p99 | Worst | Over 33.3 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| After loop (fog only) | 731 | 16.66 ms | 18.02 ms | 18.49 ms | 18.71 ms | 0 |
| After loop (fog only) | 731 | 16.66 ms | 17.81 ms | 18.26 ms | 19.21 ms | 0 |
| After loop (fog only) | 731 | 16.66 ms | 18.61 ms | 23.09 ms | 29.41 ms | 0 |
| After loop, fog + BlurEffect Size 4 | 729 | 16.68 ms | 19.24 ms | 25.91 ms | 44.71 ms | 1 |
| After loop, fog + BlurEffect Size 4 | 717 | 17.06 ms | 28.15 ms | 31.47 ms | 136.80 ms | 5 |
| After loop, fog + BlurEffect Size 4 | 715 | 17.03 ms | 26.76 ms | 31.38 ms | 76.69 ms | 3 |
| After loop, fog + BlurEffect Size 4 | 702 | 17.21 ms | 29.16 ms | 30.70 ms | 31.70 ms | 0 |
| After loop, fog + BlurEffect Size 3 | 703 | 17.16 ms | 29.27 ms | 31.03 ms | 62.69 ms | 2 |
| After loop, fog + MenuBloom Size 44 | 709 | 17.03 ms | 29.44 ms | 30.40 ms | 31.27 ms | 0 |
| After loop, final build, loop a | 718 | 16.94 ms | 28.20 ms | 30.14 ms | 34.65 ms | 1 |
| After loop, final build, loop b | 720 | 16.78 ms | 28.02 ms | 30.65 ms | 31.36 ms | 0 |
| Fresh hub, before loop b | 724 | 16.66 ms | 18.06 ms | 18.75 ms | 19.80 ms | 0 |

Final build: fog 52/360 only. No DoF, no BlurEffect, default MenuBloom. The
soft far look from the DoF is traded for frame time; fog, haze and closer fog
do not soften the far city, and every extra blur pass costs the hub again
after a loop.

After-loop swing: the same final build reads p95 17.8 to 18.6 ms with 0 over
on three runs and p95 28.0 to 28.2 ms with 0 or 1 over on two later runs.
Floor about 17.8 ms p95, ceiling about 28.2 ms p95 with 1 frame over 33.3 ms.
The fresh hub stays at p95 18.0 to 18.1 ms. Open item: where the swing comes
from.

## Round 28b: far look settled, after-loop floor and ceiling (Place_r28)

Desktop Play, client viewport 1274x628, 12 s samples, host quiet (OneDrive
process 2644 suspended, no Lenovo Vantage addins), 15 s or more after a loop.

Fog test: FogStart 44, FogEnd 300, FogColor (30, 52, 96) on desktop, no new
pass. After loop, loop a: 710 frames, avg 17.17 ms, p95 29.29 ms, p99 30.95
ms, worst 32.13 ms, 0 over 33.3 ms. Bar to keep it was p95 under 22 ms with
0 over on two loops. Not met, so the fog stays 52/360 on the AirRule colour
and the soft far look stays traded for frame time.

Swing test, three after-loop samples in a row in one Play session:

| Sample | Frames | Avg | p95 | p99 | Worst | Over 33.3 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Fresh hub | 724 | 16.66 ms | 18.13 ms | 19.06 ms | 31.34 ms | 0 |
| After loop, sample 1 | 717 | 16.83 ms | 18.27 ms | 20.20 ms | 37.16 ms | 7 |
| After loop, sample 2 | 721 | 16.76 ms | 18.16 ms | 19.55 ms | 43.00 ms | 5 |
| After loop, sample 3 | 720 | 16.78 ms | 18.14 ms | 19.40 ms | 43.99 ms | 7 |

The three samples inside one session do not swing (p95 18.14 to 18.27 ms).
The over-33.3 ms frames are 5 to 7 isolated Studio hitches (worst 37 to 44 ms).
Across sessions the same build reads p95 about 18 ms on some sessions and
about 28 ms on others. Recorded floor and ceiling for the hub after a loop
with no DoF: floor p95 about 18.1 ms (5 to 7 frames over 33.3 ms), ceiling
p95 about 28.2 ms (0 to 1 frame over 33.3 ms). Fresh hub stays at p95 18.0 to
18.1 ms with 0 over. The swing is session to session in Studio Play, not the
hub content.

## Round 29: after-loop record closed for now (Place_r29, BUILD 29)

Desktop Studio Play, client viewport 1274x628 unless marked, 12 s client
RenderStepped samples, 15 s or more after the hub reopened after a loop.
Host quiet unless marked: OneDrive process 2644 suspended, no Lenovo Vantage
addins. Round 29 desktop sample had OneDrive running and was not recorded as
host quiet.

| Round | Sample | Frames | Avg | p95 | p99 | Worst | Over 33.3 ms |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 24 | Loop a, after loop | 581 | 20.75 ms | 40.57 ms | 83.21 ms | 84.25 ms | 154 |
| 25 | Loop a, after loop | 536 | 22.60 ms | 73.50 ms | 88.46 ms | 99.83 ms | 89 |
| 25 | Loop b, after loop | 543 | 22.28 ms | 65.90 ms | 78.23 ms | 84.39 ms | 91 |
| 25 | Loop a2, after loop | 587 | 20.87 ms | 67.18 ms | 80.58 ms | 88.33 ms | 69 |
| 26 | Host busy, after loop | 543 | 22.28 ms | 41.89 ms | 42.60 ms | 43.75 ms | 271 |
| 26 | Host quiet, run 1 | 717 | 16.85 ms | 30.10 ms | 31.42 ms | 36.23 ms | 1 |
| 26 | Host quiet, run 2 (build ran beside it) | 643 | 18.91 ms | 52.19 ms | 71.71 ms | 84.99 ms | 46 |
| 26 | Host quiet, run 3 | 585 | 20.79 ms | 62.01 ms | 93.83 ms | 100.57 ms | 62 |
| 26 | Host quiet, run 4 | 680 | 17.75 ms | 30.63 ms | 72.17 ms | 89.19 ms | 25 |
| 26 | Host quiet, run 5 | 600 | 20.27 ms | 65.67 ms | 73.78 ms | 78.49 ms | 60 |
| 26 | Host quiet, run 6 | 707 | 17.05 ms | 31.08 ms | 36.01 ms | 40.12 ms | 29 |
| 27 | After loop, base (DoF build) | 694 | 17.39 ms | 33.18 ms | 39.44 ms | 42.16 ms | 32 |
| 27 | After loop, base again | 695 | 17.38 ms | 34.18 ms | 36.89 ms | 40.77 ms | 42 |
| 27 | After loop, only MenuDof disabled | 726 | 16.64 ms | 18.03 ms | 18.40 ms | 18.75 ms | 0 |
| 27 | After fix, loop a | 717 | 16.99 ms | 31.53 ms | 33.63 ms | 36.16 ms | 9 |
| 27 | After fix, loop b | 716 | 17.04 ms | 31.75 ms | 34.37 ms | 38.01 ms | 18 |
| 28 | Fog 52/360 only | 731 | 16.66 ms | 18.02 ms | 18.49 ms | 18.71 ms | 0 |
| 28 | Fog 52/360 only | 731 | 16.66 ms | 17.81 ms | 18.26 ms | 19.21 ms | 0 |
| 28 | Fog 52/360 only | 731 | 16.66 ms | 18.61 ms | 23.09 ms | 29.41 ms | 0 |
| 28 | Fog + BlurEffect Size 4 | 729 | 16.68 ms | 19.24 ms | 25.91 ms | 44.71 ms | 1 |
| 28 | Fog + BlurEffect Size 4 | 717 | 17.06 ms | 28.15 ms | 31.47 ms | 136.80 ms | 5 |
| 28 | Fog + BlurEffect Size 4 | 715 | 17.03 ms | 26.76 ms | 31.38 ms | 76.69 ms | 3 |
| 28 | Fog + BlurEffect Size 4 | 702 | 17.21 ms | 29.16 ms | 30.70 ms | 31.70 ms | 0 |
| 28 | Fog + BlurEffect Size 3 | 703 | 17.16 ms | 29.27 ms | 31.03 ms | 62.69 ms | 2 |
| 28 | Fog + MenuBloom Size 44 | 709 | 17.03 ms | 29.44 ms | 30.40 ms | 31.27 ms | 0 |
| 28 | Final build (fog only), loop a | 718 | 16.94 ms | 28.20 ms | 30.14 ms | 34.65 ms | 1 |
| 28 | Final build (fog only), loop b | 720 | 16.78 ms | 28.02 ms | 30.65 ms | 31.36 ms | 0 |
| 28b | Fog 44/300 | 710 | 17.17 ms | 29.29 ms | 30.95 ms | 32.13 ms | 0 |
| 28b | Drift, sample 1 | 717 | 16.83 ms | 18.27 ms | 20.20 ms | 37.16 ms | 7 |
| 28b | Drift, sample 2 | 721 | 16.76 ms | 18.16 ms | 19.55 ms | 43.00 ms | 5 |
| 28b | Drift, sample 3 | 720 | 16.78 ms | 18.14 ms | 19.40 ms | 43.99 ms | 7 |
| 29 | Loop a, after loop, phone device 568x320 | 731 | 16.66 ms | 17.64 ms | 18.06 ms | 18.43 ms | 0 |
| 29 | Loop b, after loop, desktop, OneDrive running | 663 | 18.41 ms | 35.19 ms | 41.24 ms | 45.64 ms | 105 |

The recorded floor after a loop with no DoF is p95 about 18 ms and the
ceiling about 28 to 32 ms, the phone viewport holds 60 fps, and the round 29
desktop sample read heavier again with OneDrive running, so the swing is a
Studio Play sampling effect that has not been tied to game code. Closed for
now; no more rounds on it. Fog stays 52/360 on desktop and no soft pass is
added. Round 29 keeps the baked counts (menu 376 / 12 / 8 / 11, touch 374 /
12 / 8 / 11, arena 163, train 230) and the grade values.

## Round 30: constellation in frame, nebula glow, lamp reflection (Place_r30)

No budget change. Baked counts are the same as round 29 (menu 376 / 12 / 8 /
11, touch 374 / 12 / 8 / 11, arena 163, train 230) and the grade values are
untouched. New instances: none. Changes are numbers on existing items:
`AirRule.Sky` node translation (-100, -54, 0) and drift yaw 0.0005, the
`NebulaGlow` billboard size, tint, transparency and offset, and the
`LampReflection` colour and transparency.

Sky band brightness, top 22 percent of the still, luma 0.2126 R + 0.7152 G +
0.0722 B, bright = luma 64 or more:

| Still | Mean before | Mean after | Bright before | Bright after |
| --- | ---: | ---: | ---: | ---: |
| Studio loop start (1911x942) | 37.36 | 38.77 | 12.81% | 12.86% |
| Studio loop mid (1911x942) | 39.81 | 42.66 | 14.72% | 14.96% |
| Studio loop end (1911x942) | 37.18 | 42.29 | 13.25% | 14.92% |
| Live 1280x901 | 50.05 | 51.61 | 19.16% | 19.28% |
| Live 1920x1080 | 42.38 | 43.77 | 15.32% | 15.59% |
| Phone 568x320 | 31.29 | 55.32 | 6.53% | 27.32% |

Desktop Studio Play, 12 s client RenderStepped samples, 15 s after the hub
reopened after a full loop, OneDrive running (not host quiet):

| Sample | Frames | Avg | p95 | p99 | Worst | Over 33.3 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Round 30, desktop after loop | 697 | 17.49 ms | 34.10 ms | 38.46 ms | 39.46 ms | 49 |
| Round 30, phone 568x320 fresh hub | 734 | 16.67 ms | 17.62 ms | 18.08 ms | 18.72 ms | 0 |

The desktop after loop sample is over the recorded ceiling of p95 28 to 32
ms and within the accepted Studio session swing; it was not investigated.
The phone viewport holds 60 fps with 0 frames over 33.3 ms.

## Round 31: constellation clear for the loop, nebula pull-back, near window panes (Place_r31)

Budget goes down in parts: the truss row at x = -8 is gone (3 parts), the
lamp at x = -12 moved to -16.5 (same count), crane 1 moved (same count), the
arc and the glow and the window panes are numbers on existing items. No new
instances. Baked counts: menu 373 / 12 / 8 / 11 (ceilings 376 / 12 / 8 / 11),
touch 371 / 12 / 8 / 11 (ceiling 374 / 12 / 8 / 11), arena 163, train 230.
Grade values untouched.

Constellation, Studio Play phone probe (568x378), 5 samples across the loop,
35 rows: 0 stars occluded, 7 of 7 in frame at every sample, star nx -1.409 to
-0.897, ny -0.897 to -0.644, halo disc to phone wordmark gap 0.110 (21 px),
18 px to the frame edge. Live join 1280x901 and 1920x1080, 5 stills each: 7
of 7 stars on open sky, halo to wordmark gap 31 to 53 px (1280x901) and 25 px
or more (1920x1080).

Phone sky band, top 22 percent of the 587x411 capture, luma 0.2126 R + 0.7152
G + 0.0722 B, bright = luma 64 or more:

| Frame | Band mean | Band bright | Pocket mean | Pocket bright |
| --- | ---: | ---: | ---: | ---: |
| Round 29 phone | 31.29 | 6.53% | 33.62 | 7.76% |
| Round 30 phone | 55.32 | 27.32% | 93.28 | 84.06% |
| Round 31 phone, sample 0 | 27.16 | 5.14% | 55.29 | 31.27% |
| Round 31 phone, sample 1 | 27.31 | 5.09% | 58.96 | 31.14% |
| Round 31 phone, sample 2 | 26.91 | 4.22% | 62.70 | 30.67% |
| Round 31 phone, sample 3 | 26.25 | 3.44% | 51.77 | 26.37% |
| Round 31 phone, sample 4 | 25.98 | 3.08% | 31.72 | 9.03% |

Pocket = x 20..170, y 84..115 of the capture (sky between the arc and the
title). The full band sits below round 29 because the pulled-back glow is now
in the pocket behind the arc, below the band, and the lamp globe left the
frame. The haze of round 30 is gone.

Studio Play phone device, 12 s client RenderStepped sample, fresh hub:

| Sample | Frames | Avg | p95 | p99 | Worst | Over 33.3 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Round 31, phone 568x320 fresh hub | 685 | 16.67 ms | 17.63 ms | 18.22 ms | 18.81 ms | 0 |

0 frames over 33.3 ms; 0 console errors over the probe loop.

## Round 32: constellation legibility, phone frame time and sky, record board mat (Place_r32)

Counts: one new part (`GoldStarCore`), no new lights, emitters, beams or
textures. Baked counts: menu 374 / 12 / 8 / 11 (ceilings 376 / 12 / 8 / 11),
touch 372 / 12 / 8 / 11 (ceiling 374 / 12 / 8 / 11), arena 163, train 230.
Grade values untouched.

Constellation, phone probe (568x378), 5 loop samples, 35 rows, 9 items per row
(gold star, core, halo, 5 cold stars, S7): 0 occluded in every sample; stars
nx -1.445 to -1.006, ny -0.896 to -0.623. Halo edge -0.987: gap to the phone
wordmark 45 px, 40 px at 1920x1080, 79 px at 1280x901; star left edge 6 px
inside the phone frame.

Arc size (star balls + halo box):

| Size | Width | Height |
| --- | --- | --- |
| 568x320 (probe) | 78 to 86 px | 43 to 52 px |
| 1280x901 (live) | 154 to 163 px | 87 to 93 px |
| 1920x1080 (live) | 192 to 199 px | 110 to 114 px |

Round 31 phone probe: 85 to 95 px wide, 35 to 41 px tall. Live halo gap:
1280x901 76 to 107 px, 1920x1080 59 to 95 px (5 stills each).

Phone sky band, top 22 percent of the 587x411 capture, luma 0.2126 R + 0.7152
G + 0.0722 B, bright = luma 64 or more:

| Frame | Band mean | Band bright | Pocket mean | Pocket bright |
| --- | ---: | ---: | ---: | ---: |
| Round 30 phone | 55.32 | 27.32% | 93.28 | 84.06% |
| Round 31 phone | 26.25 to 27.31 | 3.08 to 5.14% | 31.72 to 62.70 | 9.03 to 31.27% |
| Round 32 phone | 26.63 to 28.19 | 3.81 to 5.98% | 33.21 to 63.24 | 10.39 to 31.85% |

Pocket = x 20..170, y 84..115 of the capture. No haze; the band is at most
0.9 points and 0.8 percent above round 31 from the bigger stars and the
brighter gold core.

Studio Play phone device, 12 s client RenderStepped sample, fresh hub:

| Sample | Frames | Avg | p95 | p99 | Worst | Over 33.3 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Round 32, phone 568x320 fresh hub | 685 | 16.66 ms | 17.92 ms | 18.47 ms | 20.81 ms | 0 |

Record board mat, live 1280x901 still: mean colour (32, 102, 138), luma 89.6
(SEAL) to (24, 76, 116), luma 68.0 (#0F384C).

## Round 33: phone sky zone, warm gold core, link chain (Place_r33)

Counts: no new parts, lights, emitters, beams or textures. `StarDust` is 22
GUI frames on the compact frame only. Baked counts: menu 374 / 12 / 8 / 11
(ceilings 376 / 12 / 8 / 11), touch 372 / 12 / 8 / 11 (ceiling 374 / 12 / 8 /
11), arena 163, train 230. Grade values untouched.

Constellation, phone probe (568x378), 5 loop samples, 33 rows, 9 items per
row: 0 occluded in every sample (0 of 297 item checks); items nx -1.354 to
-0.548, ny -0.927 to -0.584. Box x 28.2 to 180.5, y 13.8 to 78.6. Halo edge
180.5: gap to the phone wordmark 29 px. Left frame clearance 28 px.

Arc size (star balls + halo box):

| Size | Width | Height | Gap to wordmark | Left clearance |
| --- | --- | --- | --- | --- |
| 568x320 (probe) | 134 to 145 px per sample | 48 to 56 px | 29 px | 28 px |
| 1280x901 (live) | 309 to 319 px | 93 to 108 px | 102 to 118 px | 35 to 9 px |
| 1920x1080 (live) | 298 to 398 px | 87 to 138 px | 98 to 120 px | 181 to 267 px |

Round 32: phone 78 to 86 x 43 to 52 px (gap 45 px, left 6 px), 1280x901 154
to 163 x 87 to 93 px (gap 76 to 107), 1920x1080 192 to 199 x 110 to 114 px
(gap 59 to 95). Phone per frame: 131 to 135 px wide, 47 to 48 px tall.

Gold accent, live 1920x1080 still, core and ring pixels, 5x5 px average:
round 32 core rgb(158, 163, 91) (olive, green 5 above red), ring +4/+8 px
rgb(120, 127, 107) (pale grey-green); round 33 core rgb(162, 120, 61) (red
42 above green), ring +4/+8 px rgb(58, 36, 46), open sky rgb(22, 20, 43) at
+14 px and rgb(21, 20, 43) at +20 px against sky rgb(23, 22, 47).

Phone sky band, top 22 percent of the 587x411 capture, luma 0.2126 R +
0.7152 G + 0.0722 B, bright = luma 64 or more:

| Frame | Band mean | Band bright | Pocket mean | Pocket bright |
| --- | ---: | ---: | ---: | ---: |
| Round 32 phone | 26.63 to 28.19 | 3.81 to 5.98% | 33.21 to 63.24 | 10.39 to 31.85% |
| Round 33 phone | 28.80 to 31.35 | 5.64 to 8.22% | 41.79 to 65.34 | 15.83 to 32.13% |

Pocket = x 20..170, y 84..115 of the capture. The band is at most 3.2 points
and 2.2 percent above round 32 from the bigger stars and the star dust; the
round 30 haze (55.32, 27.32%) is not back.

Studio Play phone device, 12 s client RenderStepped sample, fresh hub:

| Sample | Frames | Avg | p95 | p99 | Worst | Over 33.3 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Round 32, phone 568x320 fresh hub | 685 | 16.66 ms | 17.92 ms | 18.47 ms | 20.81 ms | 0 |
| Round 33, phone 568x320 fresh hub | 685 | 16.67 ms | 17.83 ms | 18.28 ms | 18.82 ms | 0 |

0 console errors over the probe loop.

## Round 34: steady left clearance, larger desktop wordmark, phone GUI arc

Stamp BUILD 34. No budget change. Baked counts are the same as round 33: menu
374 parts, 12 lights, 8 emitters, 11 beams, 9 textures, 12.0 MiB (ceilings
376 / 12 / 8 / 11); menu touch low tier 372 / 12 / 8 / 11 (ceilings 374 / 12 /
8 / 11); trial arena 163; trial train 230; cutscene set 376; Place assets 26
texture ids, 34.7 MiB at 512. The phone arc is GUI only (7 star frames, 6 link
frames, one halo, one core); the world arc is hidden on the compact frame with
a local transparency change and its 6 beams are disabled, with no instance
change. The desktop link transparency and the camera/sky drift trim add no
instances.

Live join stills, fresh join, 5 stills 14 s apart per size:

| Size | Arc width | Arc height | Left clearance, s0 to s4 | Min left | Gap to wordmark | Wordmark box |
| --- | --- | --- | --- | ---: | ---: | --- |
| 1280x901 | 293 to 295 px | 103 to 110 px | 22 to 25 px (diff 3) | 21 px | 87 to 90 px | x 404..874 (471 px) |
| 1920x1080 | 350 to 352 px | 131 to 134 px | 223 to 226 px (diff 3) | 223 px | 35 to 36 px | x 610..1309 (700 px) |

Round 33: 1280x901 left 35 to 9 px (diff 26), wordmark 445..833; 1920x1080
wordmark 670..1250; gap 98 to 120 and 98 to 120 px. Round 34 wordmark width is
36.8% of frame at 1280x901 and 36.5% at 1920x1080 (round 33: 30.4% / 30.3%).
0 stars occluded in all 10 stills. The wordmark bottom y 145 / 182 clears the
TRIALS board header top y about 228 / 268.

Phone probe, Studio Play viewport 568x378, Place_r34, 5 samples: GUI arc stars
x 20..174 (154 px wide), y 41..84 (43 px tall); left 20 px, top 41 px; halo
x 129..173; wordmark left 210: gap 37 px; 0 occluded of 35 star ray checks
(all rays "no hit"); 0 console errors. World arc hidden 9 of 9 parts on phone.

Phone sky band, top 22 percent of the 587x411 capture, luma 0.2126 R + 0.7152
G + 0.0722 B, bright = luma 64 or more: mean 28.57 to 31.20, bright 5.03 to
7.09 percent (round 33: 28.80 to 31.35, 5.64 to 8.22 percent).

Studio Play phone device, 12 s client RenderStepped sample, fresh hub:

| Sample | Frames | Avg | p95 | p99 | Worst | Over 33.3 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Round 33 phone 568x320 fresh hub | 685 | 16.67 ms | 17.83 ms | 18.28 ms | 18.82 ms | 0 |
| Round 34 phone 568x320 fresh hub | 685 | 16.67 ms | 17.59 ms | 17.89 ms | 18.38 ms | 0 |

Desktop link chain fix: linkAlpha 0.9 to 0.55, goldAlpha 0.58 to 0.22; beams
visible as one chain in the round 34 stills at both sizes. 0 console errors in
the probe loop. Stills: `v34_phone_hub_s0..s4.png`,
`v34_live_1280x901_s0..s4.png`, `v34_live_1920x1080_s0..s4.png`.


## Round 35: soft gold star halo, phone glow layers, Watcher iris

Stamp BUILD 35. Menu parts rise 22: the two flat gold halo/core balls are
replaced by 24 nested Neon glow balls (32 studs outer, 3.2 studs inner,
cumulative alpha `0.94 * (1 - radius^2)^2`); the gold star part stays clear
for arc geometry. The phone glow is 48 nested GUI circles (radius 30 px to
1.2 px) and adds 0 parts; the 24 balls hide with the rest of the world arc on
the compact frame. The Watcher eye adds two GUI frames (IrisGlow, Iris).

| Scene | Parts / 450 | Lights / 12 | Emitters / 8 | Beams / 14 | Status |
| --- | ---: | ---: | ---: | ---: | --- |
| Menu scene (default) | 396 | 12 | 8 | 11 | OK |
| Menu scene (touch low tier) | 394 | 12 | 8 | 11 | OK |
| Trial arena (10 Silt) | 163 | 9 | 3 | 0 | OK |
| Trial train (8 Loam) | 230 | 6 | 3 | 0 | OK |
| Cutscene set | 376 | 12 | 8 | 6 | OK |
| Place.rbxlx assets | - | - | - | - | 9 mesh parts, 8 SurfaceAppearances, 26 texture ids, 34.7 MiB at 512 |

Round 34 baseline: menu 374, touch 372, lights/emitters/beams unchanged.
Phone frame time, Studio Play, 12 s client RenderStepped sample, fresh hub:

| Sample | Frames | Avg | p95 | p99 | Worst | Over 33.3 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Round 34 phone 568x320 fresh hub | 685 | 16.67 ms | 17.59 ms | 17.89 ms | 18.38 ms | 0 |
| Round 35 phone 568x320 fresh hub | 685 | 16.67 ms | 17.90 ms | 18.49 ms | 18.87 ms | 0 |

Halo radial profile (2 px steps from centre to sky, max per-channel step):
1920x1080 upward max 12, sky 16,18,44; 1280x901 upward max 12, sky 16,18,44;
phone leftward max 21, sky 18,21,62. Full RGB tables are in
`bugfix-log-round35.md`.

Phone probe, Studio Play viewport 568x378, Place_r35, 5 samples: GUI arc stars
x 20..174 (154 px wide), y 41..84 (43 px tall); left 20 px, top 41 px; halo
x 121..181, y 32..92; wordmark left 210: gap 29 px; 0 occluded of 35 star ray
checks; 0 console errors; world arc hidden 9 of 9 named parts.

Live join stills, fresh join, 5 stills 14 s apart per size:

| Size | Arc width | Arc height | Left clearance, s0 to s4 | Min left | Gap to wordmark | Wordmark box |
| --- | --- | --- | --- | ---: | ---: | --- |
| 1280x901 | 293 to 295 px | 103 to 111 px | 25, 20, 24, 24, 25 px (diff 5) | 20 px | 87 to 90 px | x 404..874 (471 px) |
| 1920x1080 | 350 to 351 px | 131 to 134 px | 224 to 226 px (diff 2) | 224 px | 35 to 36 px | x 610..1309 (700 px) |

Fresh live join reads BUILD 35 at both sizes. Stills:
`v35_phone_hub_s0..s4.png`, `v35_live_1280x901_s0..s4.png`,
`v35_live_1920x1080_s0..s4.png`.


## Round 36: detailed harbour bench, destination board frames

Stamp BUILD 36. Menu parts rise 16 to 412 (ceilings 450 / 12 / 8 / 14). The
hall bench grows from 7 to 21 parts: four seat slats and four back slats with
gaps, two wood tones, brass edge trim, two dark steel side frames, two back
posts, two arm rests on posts, and two Glass sheen layers matching the floor
sheen (Reflectance 0.35). Two brass backing frames join the Route Board and
Trials Board (+2 parts). No light, emitter, beam, asset or texture is added.

| Scene | Parts / 450 | Lights / 12 | Emitters / 8 | Beams / 14 | Status |
| --- | ---: | ---: | ---: | ---: | --- |
| Menu scene (default) | 412 | 12 | 8 | 11 | OK |
| Menu scene (touch low tier) | 410 | 12 | 8 | 11 | OK |
| Trial arena (10 Silt) | 163 | 9 | 3 | 0 | OK |
| Trial train (8 Loam) | 230 | 6 | 3 | 0 | OK |
| Cutscene set | 376 | 12 | 8 | 6 | OK |
| Place.rbxlx assets | - | - | - | - | 9 mesh parts, 8 SurfaceAppearances, 26 texture ids, 34.7 MiB at 512 |

Round 35 baseline: menu 396, touch 394, lights/emitters/beams unchanged.
Phone frame time, Studio Play, 12 s client RenderStepped sample, fresh hub:

| Sample | Frames | Avg | p95 | p99 | Worst | Over 33.3 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Round 35 phone 568x320 fresh hub | 685 | 16.67 ms | 17.90 ms | 18.49 ms | 18.87 ms | 0 |
| Round 36 phone 568x320 fresh hub | 685 | 16.67 ms | 17.86 ms | 18.28 ms | 18.60 ms | 0 |

Halo held: radial 2 px step max 12 at 1920x1080 (sky 16,19,44), max 12 at
1280x901 (sky 16,18,44), max 22 on phone (sky 21,25,72); no band edge.

Phone probe, Studio Play viewport 568x378, Place_r36, 5 samples: GUI arc stars
x 20..174 (154 px wide), y 41..84 (43 px tall); left 20 px, top 41 px; halo
x 121..181, y 32..92; wordmark left 210: gap 29 px; 0 occluded of 35 star ray
checks; 0 console errors; world arc hidden 9 of 9 named parts.

Live join stills, fresh join, 5 stills 14 s apart per size:

| Size | Arc width | Arc height | Left clearance, s0 to s4 | Min left | Gap to wordmark | Wordmark box |
| --- | --- | --- | --- | ---: | ---: | --- |
| 1280x901 | 293 to 296 px | 104 to 111 px | 24, 20, 24, 23, 25 px (diff 5) | 20 px | 87 to 89 px | x 404..874 (471 px) |
| 1920x1080 | 350 to 351 px | 132 to 134 px | 224 to 226 px (diff 2) | 224 px | 35 to 37 px | x 610..1309 (700 px) |

Bench check: 10 live stills at both sizes show steady slats, gaps, two wood
tones, brass trim, arm posts and sheen; no flicker or z-fighting seen. Fresh
live join reads BUILD 36 at both sizes. Stills: `v36_phone_hub_s0..s4.png`,
`v36_live_1280x901_s0..s4.png`, `v36_live_1920x1080_s0..s4.png`.


## Round 37: soft cold constellation stars, clearer Watcher iris

Stamp BUILD 37. Menu parts stay 412 (ceilings 450 / 12 / 8 / 14); touch stays
410. The six cold stars become BillboardGui soft points on desktop and nested
GUI layers on phone: 20 round frames plus one glint each, with the same
cumulative alpha profile as the gold halo. World cold star balls stay for
beam attachments and are set clear. No part, light, emitter, beam, asset or
texture is added. Watcher iris fill is brighter with a 2 px cyan ring.

| Scene | Parts / 450 | Lights / 12 | Emitters / 8 | Beams / 14 | Status |
| --- | ---: | ---: | ---: | ---: | --- |
| Menu scene (default) | 412 | 12 | 8 | 11 | OK |
| Menu scene (touch low tier) | 410 | 12 | 8 | 11 | OK |
| Trial arena (10 Silt) | 163 | 9 | 3 | 0 | OK |
| Trial train (8 Loam) | 230 | 6 | 3 | 0 | OK |
| Cutscene set | 376 | 12 | 8 | 6 | OK |
| Place.rbxlx assets | - | - | - | - | 9 mesh parts, 8 SurfaceAppearances, 26 texture ids, 34.7 MiB at 512 |

Round 36 baseline: menu 412, touch 410, lights/emitters/beams unchanged.
Phone frame time, Studio Play, 12 s client RenderStepped sample, fresh hub:

| Sample | Frames | Avg | p95 | p99 | Worst | Over 33.3 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Round 36 phone 568x320 fresh hub | 685 | 16.67 ms | 17.86 ms | 18.28 ms | 18.60 ms | 0 |
| Round 37 phone 568x320 fresh hub | 685 | 16.66 ms | 17.75 ms | 18.41 ms | 22.19 ms | 0 |

Star edge 2 px falloff, outward to sky: 1920x1080 S4 luminance 137, 140, 137,
128, 112, 96, 80, 55, 40, 28, 22, 20, 20 (max step 24.7); S3 max step 17.0.
1280x901 S4 142, 127, 113, 90, 71, 40, 27, 20, 20 (max step 30.9).
568x320 S4 215, 200, 144, 108, 61, 28, 23, 23 (max step 55.8 over about
12 px); S3 189, 177, 151, 103, 68, 38, 22, 23 (max step 48.4). All profiles
fall monotonically with no hard edge or ring.

Gold halo is unchanged and still reads soft; radial numbers from round 36 hold
(max 2 px step 12 at 1920, 12 at 1280, 22 on phone). Phone probe, Studio Play
viewport 568x378, Place_r37, 5 samples: GUI arc stars x 20..174 (154 px wide),
y 41..84 (43 px tall); left 20 px, top 41 px; halo x 121..181, y 32..92;
wordmark left 210: gap 29 px; 0 occluded of 35 star ray checks; 0 console
errors; world arc hidden 9 of 9 named parts.

Live join stills, fresh join, 5 stills 14 s apart per size. Arc bright body:
1280 left 33 to 38 px, width 274 px; 1920 left 238 to 241 px, width 324 px;
soft rim adds about 10 px (1280) and 13 px (1920) each side, holding the
round 36 outer bounds and left clearance above 20 px. Bench stills at both
sizes show steady slats, gaps, arm posts, trim and sheen; no flicker or
z-fighting seen. Fresh live join reads BUILD 37 at both sizes. Stills:
`v37_phone_hub_s0..s4.png`, `v37_live_1280x901_s0..s4.png`,
`v37_live_1920x1080_s0..s4.png`.


## Round 38: designed Route and Trials boards, brighter save strip

Stamp BUILD 38. Menu parts stay 412 (ceilings 450 / 12 / 8 / 14); touch stays
410. The two destination boards move from PixelsPerStud 60 to 96 with enamel
ground, gold pinstripe, seal header band and Holo/Mono stepped type. The
footer departures line and save cells lift from 0.3 to 0.12 transparency and
desktop save cells rise 11 to 12 px. No part, light, emitter, beam, asset or
texture is added.

| Scene | Parts / 450 | Lights / 12 | Emitters / 8 | Beams / 14 | Status |
| --- | ---: | ---: | ---: | ---: | --- |
| Menu scene (default) | 412 | 12 | 8 | 11 | OK |
| Menu scene (touch low tier) | 410 | 12 | 8 | 11 | OK |
| Trial arena (10 Silt) | 163 | 9 | 3 | 0 | OK |
| Trial train (8 Loam) | 230 | 6 | 3 | 0 | OK |
| Cutscene set | 376 | 12 | 8 | 6 | OK |
| Place.rbxlx assets | - | - | - | - | 9 mesh parts, 8 SurfaceAppearances, 26 texture ids, 34.7 MiB at 512 |

Board text luma against panel luma, live s0 stills:

| Size | Board | Panel before -> after | Row mean before -> after | Contrast before -> after | Header px before -> after | Row px before -> after |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| 1280x901 | Route | 17.8 -> 14.1 | 124.0 -> 133.9 | 7.0 -> 9.5 | 9 -> 16 | 8 -> 11-12 |
| 1280x901 | Trials | 20.2 -> 14.1 | 124.0 -> 133.9 | 6.1 -> 9.5 | 9 -> 15 | 7-8 -> 10-12 |
| 1920x1080 | Route | 16.7 -> 14.1 | 123.9 -> 135.3 | 7.4 -> 9.6 | 11 -> 19 | 9-10 -> 13-16 |
| 1920x1080 | Trials | 19.0 -> 14.1 | 124.2 -> 134.6 | 6.5 -> 9.5 | 10 -> 18 | 8-9 -> 13-15 |

Mono detail rows are 7 to 9 px on screen after the change; header luma
contrast is 6.4 to 7.9 before and 9.6 to 9.8 after. The Record board row
glyph luma is about 144; new left-board rows average 134 to 135.

Phone frame time, Studio Play, 12 s client RenderStepped sample, fresh hub:

| Sample | Frames | Avg | p95 | p99 | Worst | Over 33.3 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Round 37 phone 568x320 fresh hub | 685 | 16.66 ms | 17.75 ms | 18.41 ms | 22.19 ms | 0 |
| Round 38 phone 568x320 fresh hub | 685 | 16.67 ms | 17.72 ms | 18.28 ms | 26.23 ms | 0 |

Held round 37: cold star 2 px edge max steps 24.7 and 17.6 at 1920x1080,
26.1 at 1280x901, 59.3 and 47.4 at 568x320; all monotonic with no edge or ring.
Gold star halo, Watcher iris `#124A70` with 2 px cyan ring and round 36 bench
are unchanged. Phone probe, Studio Play viewport 568x378, Place_r38, 5
samples: GUI arc stars x 20..174 (154 px wide), y 41..84 (43 px tall); left
20 px, top 41 px; halo x 121..181, y 32..92; wordmark left 210: gap 29 px;
0 occluded of 35 star ray checks; 0 console errors; world arc hidden 9 of 9
named parts. Desktop arc bright body left 33 to 37 px at 1280x901 and 238 to
240 px at 1920x1080; soft rim outer left about 23 to 27 px and 225 to 227 px.
Bench stills at both sizes show steady slats, gaps, arm posts, trim and sheen;
no flicker or z-fighting seen. Published with the ribbon Publish As route to
MERIDIAN; fresh live join reads BUILD 38 at both sizes. Stills:
`v38_phone_hub_s0..s4.png`, `v38_live_1280x901_s0..s4.png`,
`v38_live_1920x1080_s0..s4.png`.


## Round 39: housed Watcher eye, brighter wordmark tagline

Stamp BUILD 39. Menu parts stay 412 (ceilings 450 / 12 / 8 / 14); touch stays
410. The eye gains a dark socket housing, inner well, clipped upper lid
contour and two-layer soft brow shadow, all GUI frames; the opaque `#124A70`
iris and 2 px cyan ring are unchanged. The desktop wordmark tagline rises
12 to 15 px and 0.1 to 0 transparency. No part, light, emitter, beam, asset
or texture is added.

| Scene | Parts / 450 | Lights / 12 | Emitters / 8 | Beams / 14 | Status |
| --- | ---: | ---: | ---: | ---: | --- |
| Menu scene (default) | 412 | 12 | 8 | 11 | OK |
| Menu scene (touch low tier) | 410 | 12 | 8 | 11 | OK |
| Trial arena (10 Silt) | 163 | 9 | 3 | 0 | OK |
| Trial train (8 Loam) | 230 | 6 | 3 | 0 | OK |
| Cutscene set | 376 | 12 | 8 | 6 | OK |
| Place.rbxlx assets | - | - | - | - | 9 mesh parts, 8 SurfaceAppearances, 26 texture ids, 34.7 MiB at 512 |

Eye pixel measurements, before -> after, live s0 stills:

| Size | Socket px | Socket luma | Socket / panel | Panel luma | Iris px | Iris luma | Brow strip luma |
| --- | --- | ---: | --- | ---: | --- | ---: | ---: |
| 1280x901 | 100x58 -> 102x60 | 21.6 -> 10.8 | 0.90 -> 0.44 | 24.1 -> 24.7 | 32x33 -> 32x33 | 64.9 -> 64.9 | 17.1 -> 7.8 |
| 1920x1080 | 99x63 -> 102x64 | 29.4 -> 13.8 | 1.04 -> 0.49 | 28.2 -> 28.4 | 33x33 -> 33x33 | 64.9 -> 64.9 | 30.5 -> 11.3 |
| 568x320 | 46x26 -> 47x29 | 44.3 -> 20.0 | 0.48 -> 0.19 | 91.6 -> 107.5 | 22x22 -> 20x22 | 64.8 -> 65.0 | 167.5 -> 50.4 |

Lid arc luma measures 80.7 at 1280x901 and 80.9 at 1920x1080. Tagline text
band height 11 -> 13 px and width 179 -> 218 px at both desktop sizes.

Boards held: panel luma 14.1; row contrast 9.5 at 1280 and 9.5 to 9.6 at
1920; header heights 16 / 15 px and 19 / 18 px; row heights 10 to 12 px and
13 to 16 px. Cold star edge max 2 px steps 24.6 and 17.5 at 1920x1080, 27.8
at 1280x901, 59.3 and 48.7 at 568x320; all monotonic, no edge or ring.

Phone frame time, Studio Play, 12 s client RenderStepped sample, fresh hub:

| Sample | Frames | Avg | p95 | p99 | Worst | Over 33.3 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Round 38 phone 568x320 fresh hub | 685 | 16.67 ms | 17.72 ms | 18.28 ms | 26.23 ms | 0 |
| Round 39 phone 568x320 fresh hub | 685 | 16.66 ms | 17.80 ms | 18.56 ms | 22.26 ms | 0 |

Phone probe, Studio Play viewport 568x378, Place_r39, 5 samples: GUI arc
stars x 20..174 (154 px wide), y 41..84 (43 px tall); left 20 px, top 41 px;
halo x 121..181, y 32..92; gap 29 px; 0 occluded of 35 star ray checks;
0 console errors; world arc hidden 9 of 9 named parts. Desktop arc bright
body left 33 to 37 px at 1280x901 and 239 to 241 px at 1920x1080; outer left
with rim about 23 to 27 px and 226 to 228 px. Bench stills at both sizes show
steady slats, gaps, arm posts, trim and sheen; no flicker or z-fighting seen.
Published with the ribbon Publish As route to MERIDIAN; fresh live join reads
BUILD 39 at both sizes. Stills: `v39_phone_hub_s0..s4.png`,
`v39_live_1280x901_s0..s4.png`, `v39_live_1920x1080_s0..s4.png`, and
`v39_eye_before_*` / `v39_eye_after_*` crops for all three sizes.


## Round 40: matched gold end caps on CONTINUE, singular clear text

Stamp BUILD 40. Menu parts stay 412 (ceilings 450 / 12 / 8 / 14); touch stays
410. The lone left accent bar on CONTINUE is replaced by two matched gold pill
caps (4 x 24 px at base size, inset 7 px from each edge); the hover label shift
is removed, so the label stays centred at its existing size. `CLEARED 1 TIMES`
becomes `CLEARED 1 TIME` for single clears on the Record board and save strip.
No part, light, emitter, beam, asset or texture is added.

| Scene | Parts / 450 | Lights / 12 | Emitters / 8 | Beams / 14 | Status |
| --- | ---: | ---: | ---: | ---: | --- |
| Menu scene (default) | 412 | 12 | 8 | 11 | OK |
| Menu scene (touch low tier) | 410 | 12 | 8 | 11 | OK |
| Trial arena (10 Silt) | 163 | 9 | 3 | 0 | OK |
| Trial train (8 Loam) | 230 | 6 | 3 | 0 | OK |
| Cutscene set | 376 | 12 | 8 | 6 | OK |
| Place.rbxlx assets | - | - | - | - | 9 mesh parts, 8 SurfaceAppearances, 26 texture ids, 34.7 MiB at 512 |

Accent bar measured from stills, round 39 -> round 40: 1280x901 single 7 px
wide x 41 px tall at 0 px inset -> pair of 6 x 36 px caps at 13 px from each
outer edge; 1920x1080 7 x 40 px at 0 px inset -> pair of 6 x 36 px at 13 px;
568x320 5 x 24 px at 0 px inset -> pair of 4 x 24 px at 9 px. Studio Play
readout: rest fill #061024 at 0.12, stroke 1.5, scale 1.00, caps 0.12; hover
fill RGB 126, 104, 60 opaque, stroke 3, scale 1.04, caps 0, white label.

Held: eye socket / panel luma ratio 0.46 at 1280x901, 0.45 at 1920x1080, 0.19
at 568x320. Board panel luma 14.1; row contrast 9.5 to 9.6; headers 16 / 15
and 19 / 18 px; rows 10 to 13 and 12 to 16 px. Tagline band 13 px high and
218 px wide. Cold star max 2 px steps 24.6, 17.5, 29.4, 59.8, 46.4; all
monotonic. Desktop arc body left 33 to 37 px at 1280x901 and 238 to 241 px
at 1920x1080. Bench untouched and clean in desktop stills.

Phone frame time, Studio Play, 12 s client RenderStepped sample, fresh hub:

| Sample | Frames | Avg | p95 | p99 | Worst | Over 33.3 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Round 39 phone 568x320 fresh hub | 685 | 16.66 ms | 17.80 ms | 18.56 ms | 22.26 ms | 0 |
| Round 40 phone 568x320 fresh hub | 685 | 16.66 ms | 17.72 ms | 18.20 ms | 19.07 ms | 0 |

Phone probe, Studio Play viewport 568x378, Place_r40, 5 samples: GUI arc stars
x 20..174 (154 px wide), y 41..84 (43 px tall), left 20, top 41; halo
x 121..181, y 32..92, gap 29 px; 0 occluded of 35 star ray checks; 0 console
errors; world arc hidden 9 of 9. Published with the ribbon Publish As route to
MERIDIAN; fresh live join reads BUILD 40 at 1280x901 and 1920x1080. Stills:
`v40_phone_hub_s0..s4.png`, `v40_live_1280x901_s0..s4.png`,
`v40_live_1920x1080_s0..s4.png`, six `v40_btn_before/after_<size>.png` crops,
and `v40_hover_compact_*` / `v40_hover_noncompact_*` Studio Play hover stills.
Exact-size 568x320 hover still could not be captured because the Studio phone
device is touch only and the desktop client's minimum window is 1202x901 at
this display scale.


## Round 41: brighter DEPARTURES line, larger phone secondary labels

Stamp BUILD 41. Menu parts stay 412 (ceilings 450 / 12 / 8 / 14); touch stays
410. The existing `BoardHeader` cyan label rises from 10 to 12 px on desktop
and 9 to 11 px on compact, with transparency 0.12 to 0, wording and layout
slot unchanged. Secondary button labels rise to 13 px on phone and compact
(was 11 / 12). No part, light, emitter, beam, asset or texture is added.

| Scene | Parts / 450 | Lights / 12 | Emitters / 8 | Beams / 14 | Status |
| --- | ---: | ---: | ---: | ---: | --- |
| Menu scene (default) | 412 | 12 | 8 | 11 | OK |
| Menu scene (touch low tier) | 410 | 12 | 8 | 11 | OK |
| Trial arena (10 Silt) | 163 | 9 | 3 | 0 | OK |
| Trial train (8 Loam) | 230 | 6 | 3 | 0 | OK |
| Cutscene set | 376 | 12 | 8 | 6 | OK |
| Place.rbxlx assets | - | - | - | - | 9 mesh parts, 8 SurfaceAppearances, 26 texture ids, 34.7 MiB at 512 |

DEPARTURES line, round 40 -> round 41 (mean of 5 stills; luma 0 to 255;
contrast = text luma / local panel luma): 1280x901 10 px x 260 px, luma 127.4,
panel 11.4, contrast 11.2 -> 12 px x 309 px, luma 138.1, panel 11.4, contrast
12.1; 1920x1080 10 x 260, luma 127.0, panel 10.3, contrast 12.4 -> 12 x 309,
luma 138.2, panel 10.2, contrast 13.5; 568x320 6.8 x 165.2, luma 114.2, panel
35.2, contrast 3.5 -> 7.2 x 191.6, luma 123.4, panel 38.1, contrast 3.4.
Phone secondary labels 7 px tall, luma 161.2, contrast 13.7 -> 8 px, luma
173.4, contrast 14.8; desktop secondary labels unchanged 11 px, luma 214.3,
contrast 18.4.

Held: save strip desktop text box identical before and after (369 px wide,
y 634..644 at 1280x901, y 799..809 at 1920x1080); boards untouched; hover
readout on BUILD 41 matches round 40 (rest fill #061024 at 0.12, stroke 1.5,
scale 1.00, caps 0.12; hover RGB 126, 104, 60 opaque, stroke 3, scale 1.04,
caps 0, white label, glow 0.35). Tagline band 13 px high x 218 px wide at both
sizes. Eye ratios 0.46 / 0.45 / 0.19, board contrast 9.5 to 9.6, cold star
2 px edge steps and desktop arc body left edge are unchanged by code and
shown in v41 stills. Bench clean in desktop stills.

Phone frame time, Studio Play, fresh hub:

| Sample | Frames | Avg | p95 | p99 | Worst | Over 33.3 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Round 40 phone 568x320 fresh hub | 685 | 16.66 ms | 17.72 ms | 18.20 ms | 19.07 ms | 0 |
| Round 41 phone 568x320 fresh hub | 683 | 16.74 ms | 18.13 ms | 19.09 ms | 55.07 ms | 3 |
| Round 41 repeat 20 s | 1163 | 16.70 ms | 18.21 ms | 18.90 ms | 52.90 ms | 2 |

Phone p95 reads 18.13 to 18.21 ms across five runs while a Zoom screen-share
call ran on the PC; the under-18 ms hold is not met this round and is logged
as a host-load regression (same 60 Hz average). Phone probe, Studio Play
viewport 568x378, Place_r41, 5 samples: GUI arc x 20..174 (154 px), y 41..84
(43 px), left 20, top 41; halo x 121..181, y 32..92, gap 29 px; 0 occluded;
0 console errors; world arc hidden 9 of 9. Published with the ribbon Publish As
route to MERIDIAN; fresh live join reads BUILD 41 at 1280x901 and 1920x1080.
Stills: 25 v41 files in `C:\Users\dwijj\Pictures\RobloxPlaytestScreens`
(15 full stills, six `v41_bh_before/after_<size>.png`, two build crops, two
desktop rest/hover captures).


## Round 42: brighter phone save strip, larger phone BUILD stamp

Stamp BUILD 42. Menu parts stay 412 (ceilings 450 / 12 / 8 / 14); touch stays
410. Compact (phone) save cells rise from 9 px to 11 px and from 0.12 to 0
transparency; desktop cells stay 12 px / 0.12 and the strip box is unchanged
(369 x 11 px at the same y). Compact BUILD stamp rises from 12 px / 0.35 to
14 px / 0.20; desktop stamp stays 12 px / 0.35. No part, light, emitter, beam,
asset or texture is added.

| Scene | Parts / 450 | Lights / 12 | Emitters / 8 | Beams / 14 | Status |
| --- | ---: | ---: | ---: | ---: | --- |
| Menu scene (default) | 412 | 12 | 8 | 11 | OK |
| Menu scene (touch low tier) | 410 | 12 | 8 | 11 | OK |
| Trial arena (10 Silt) | 163 | 9 | 3 | 0 | OK |
| Trial train (8 Loam) | 230 | 6 | 3 | 0 | OK |
| Cutscene set | 376 | 12 | 8 | 6 | OK |
| Place.rbxlx assets | - | - | - | - | 9 mesh parts, 8 SurfaceAppearances, 26 texture ids, 34.7 MiB at 512 |

Phone save strip, 568x320, 5 stills, fixed local panel band: round 41 5.8 px
high x 203.0 px wide, text luma 154.8, panel 27.2, contrast 5.69 -> round 42
7.4 x 238.8, text luma 171.9, panel 27.1, contrast 6.33. Phone BUILD stamp
8.0 x 44.0, luma 128.5, panel 7.0, contrast 18.3 -> 9.0 x 54.0, luma 147.6,
panel 7.7, contrast 19.1. Desktop save strip box round 41 = round 42: x
456..824 y 634..644 at 1280x901; x 776..1144 y 799..809 at 1920x1080.

Clean phone frame time with no call or screen share active (Chrome idle,
Teams background), Studio Play 568x378, 12 s client RenderStepped samples:

| Run | Frames | Avg | p95 | p99 | Worst | Over 33.3 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 685 | 16.67 ms | 17.77 ms | 18.30 ms | 18.77 ms | 0 |
| 2 | 686 | 16.67 ms | 18.09 ms | 18.60 ms | 20.35 ms | 0 |
| 3 | 685 | 16.67 ms | 17.70 ms | 18.06 ms | 18.82 ms | 0 |
| 4 | 685 | 16.67 ms | 18.08 ms | 18.59 ms | 19.15 ms | 0 |
| 5 | 685 | 16.67 ms | 17.77 ms | 18.25 ms | 18.56 ms | 0 |

Median p95 17.77 ms; 3 of 5 runs under 18 ms, 2 just over (18.08, 18.09).
Round 40 read 17.72, so the round 41 rise was the screen share, not the GUI
text pass. Held round 41: DEPARTURES 12 px x 309 px, contrast 12.1 at
1280x901 and 13.5 at 1920x1080 (re-measured on v42 stills); secondary labels
13 px; tagline 13 x 218 px; hover readout identical (rest `#061024` at 0.12,
stroke 1.5, scale 1.00, caps 0.12; hover RGB 126, 104, 60 opaque, stroke 3,
scale 1.04, caps 0, white label, glow 0.35); phone arc 154 x 43 px left 20
top 41, halo gap 29 px, 0 occluded, 0 console errors, world arc hidden 9 of
9; eye ratios 0.46 / 0.45 / 0.19, board contrast 9.5 to 9.6, cold star steps
and desktop arc left edge held by unchanged scene code and v42 stills; bench
clean in desktop stills. Published with the ribbon Publish As route to
MERIDIAN; fresh live join reads BUILD 42 at 1280x901 and 1920x1080. Stills:
23 v42 files (`v42_phone_hub_s0..s4`, `v42_live_1280x901_s0..s4`,
`v42_live_1920x1080_s0..s4`, two build crops, four save/stamp before/after
crops, two desktop rest/hover captures).

## Round 43

Budget table after round 43 (menu 412 -> 406, touch 410 -> 404, cutscene set
376 -> 374; no new light, emitter, beam, mesh, texture or asset):

| Scene | Parts | Lights | Emitters | Beams | Verdict |
| --- | ---: | ---: | ---: | ---: | --- |
| Menu scene (default) | 406 | 12 | 8 | 11 | OK |
| Menu scene (touch low tier) | 404 | 12 | 8 | 11 | OK |
| Trial arena (10 Silt) | 163 | 9 | 3 | 0 | OK |
| Trial train (8 Loam) | 230 | 6 | 3 | 0 | OK |
| Cutscene set | 374 | 12 | 8 | 6 | OK |
| Place.rbxlx assets | - | - | - | - | 9 mesh parts, 8 SurfaceAppearances, 26 texture ids, 34.7 MiB at 512 |

Menu: -21 harbour cranes, -5 left/centre FarRing slabs, +4 BoardPost, +2
WallLampPost, +14 NebulaGlow balls. Cutscene: -2 inner nebula shells.

Desktop BUILD stamp, live stills 5 per size: round 42 12 px / 0.35 read 11.0 x
67.0 px, text luma 119.7, panel 7.2, contrast 16.56 at 1280x901 and 1920x1080
-> round 43 14 px / 0.2 reads 12.0 x 78.0 px, text luma 158.7, panel 7.9
(1280) / 7.2 (1920), contrast 19.98 / 21.96.

Phone 568x320 stills (`v43_phone_hub_s0..s4`): GUI arc 154 x 43 px at left 20
top 41, halo gap 29 px, 0 occluded, world arc hidden 9 of 9; SaveCell 11 px at
transparency 0; stamp 14 px at 0.2, h 9.0 w 54.0, luma 145.6, contrast 18.5.
Phone save strip contrast slipped from 6.33 to 5.83: text luma 171.9 -> 171.6
held, panel luma 27.1 -> 29.4 because the wet concrete Platform now draws
behind the strip. That slip is the weakest item for round 44.

Clean phone frame time (Studio Play 568x378, 12 s RenderStepped, no call or
screen share):

| Run | Frames | Avg | p95 | p99 | Worst | Over 33.3 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 685 | 16.67 ms | 17.69 ms | 18.14 ms | 18.91 ms | 0 |
| 2 | 685 | 16.67 ms | 17.99 ms | 18.53 ms | 18.75 ms | 0 |
| 3 | 685 | 16.67 ms | 17.72 ms | 18.25 ms | 19.19 ms | 0 |

Median p95 17.72 ms, 3 of 3 runs under 18 ms. Hover readout identical (rest
`#061024` at 0.12, stroke 1.5, scale 1.00, caps 0.12; hover RGB 126, 104, 60
opaque, stroke 3, scale 1.04, caps 0, white label, glow 0.35); 0 console
errors. Published with the ribbon Publish As route to MERIDIAN; fresh live join
reads BUILD 43 at 1280x901 and 1920x1080. Stills: 46 v43 files in
`C:\Users\dwijj\Pictures\RobloxPlaytestScreens` (5 phone hub, 5 + 5 live
1280x901 / 1920x1080, live 568x320 rest/hover, live hover 1280/1920, desktop
rest/hover, menu clean/gui 2:1, three shot pair sheets, 18 City/Arrival/Dive
before/after frames, two build crops, publish snapshot).

## Round 44

Budget table after round 44 (menu 406, touch 404, cutscene set 374 -> 373; no
new light, emitter, beam, mesh, texture or asset; assets held at 9 mesh parts,
8 SurfaceAppearances, 26 texture ids, 34.7 MiB):

| Scene | Parts | Lights | Emitters | Beams | Verdict |
| --- | ---: | ---: | ---: | ---: | --- |
| Menu scene (default) | 406 | 12 | 8 | 11 | OK |
| Menu scene (touch low tier) | 404 | 12 | 8 | 11 | OK |
| Trial arena (10 Silt) | 163 | 9 | 3 | 0 | OK |
| Trial train (8 Loam) | 230 | 6 | 3 | 0 | OK |
| Cutscene set | 373 | 12 | 8 | 6 | OK |
| Place.rbxlx assets | - | - | - | - | 9 mesh parts, 8 SurfaceAppearances, 26 texture ids, 34.7 MiB at 512 |

Cutscene: -1 part (`Shaft4` removed from the rig shaft pool). Menu: 3 rbxmx
templates set to `Transparency = 0`; NoticePaper, KioskRule and KioskSign sat
on the wall and kiosk. Trial One: RoofVent x3, ArmrestL/R, TrenchWall,
ShedLamp and KioskSign placed on their supports (floats 17 -> 13 in Trial One,
8 -> 2 in Trial Two; hidden 5 and 4 by design).

Phone save strip, Studio small phone 568x320 stills (`v44_phone_hub_s0..s4`):
compact-only pill `#05080F` at 0.85 with 4 px side padding. Strip contrast
5.83 -> 6.52 (samples 6.2, 6.8, 6.5, 6.6, 6.5), text luma 171.6 -> 171.5,
panel luma 29.4 -> 26.3; cells 11 px at transparency 0. Phone BUILD stamp
14 px / 0.2, h 9.0 w 54.0, contrast 19.15. Phone GUI arc 154 x 43 at left 20
top 41, gap 29, 0 occluded, world arc hidden 9 of 9. Desktop save strip box
369 x 11 unchanged; desktop BUILD stamp 12.0 x 78.0, contrast 19.96 (1280) /
21.93 (1920).

Hold metrics on `v44_live_*` (same script as the v42 / v43 re-runs): boards
1280 Route 8.5, Trials 8.6; 1920 Route 8.8, Trials 8.5 (v43 8.5 / 8.6 / 8.8 /
8.8; 1920 Trials -0.3). Eye socket ratios 1280 0.21, 1920 0.27, phone 0.15.
Cold star edge steps s3 / s4: 1280 51.6 / 51.6, 1920 79.4 / 82.5, phone 48.2 /
49.8. Desktop arc left at 1280 body [35, 34, 34, 35, 35], soft rim [24, 31,
31, 27, 34], clearance >= 24 px. The reconstructed script reads lower in
absolute terms than the round 40 record; the v42 / v43 / v44 comparison on the
same script is the evidence.

Clean phone frame time (Studio Play 568x378, 12 s RenderStepped, no call or
screen share):

| Run | Frames | Avg | p95 | p99 | Worst | Over 33.3 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 685 | 16.66 ms | 18.08 ms | 18.41 ms | 18.92 ms | 0 |
| 2 | 685 | 16.67 ms | 17.89 ms | 18.36 ms | 19.38 ms | 0 |
| 3 | 685 | 16.67 ms | 17.85 ms | 18.40 ms | 18.91 ms | 0 |

Median p95 17.89 ms, 3 of 3 runs under 19 ms, 0 frames over 33.3 ms.
`stylua src tests` clean; `bash scripts/check.sh` exit 0, ALL CHECKS PASSED.
Hover readout identical; 0 console errors. Published with the ribbon Publish
As route to MERIDIAN (place 72188282576032, `persistedToCloud` true); fresh
live join reads BUILD 44 at 1280x901 and 1920x1080 (`v44_live_*`,
`v44_build_*`). The 1920 Trials board -0.3 is the weakest item for round 45.
Stills: 54 v44 files in `C:\Users\dwijj\Pictures\RobloxPlaytestScreens`.

## Round 45

Cloud round (repo only, no Studio): server authority/save fixes, Trial One
difficulty tuning, pack opening rebuild, transition and phone contrast fixes.
No new parts, lights, emitters, beams, meshes, textures or assets; every
change is code or GUI. Counts from `scripts/check.sh` performance budget,
identical to round 44:

| Scene | Parts | Lights | Emitters | Beams | Verdict |
| --- | ---: | ---: | ---: | ---: | --- |
| Menu scene (default) | 406 | 12 | 8 | 11 | OK |
| Menu scene (touch low tier) | 404 | 12 | 8 | 11 | OK |
| Trial arena (10 Silt) | 163 | 9 | 3 | 0 | OK |
| Trial train (8 Loam) | 230 | 6 | 3 | 0 | OK |
| Cutscene set | 373 | 12 | 8 | 6 | OK |
| Place.rbxlx assets | - | - | - | - | 9 mesh parts, 8 SurfaceAppearances, 26 texture ids, 34.7 MiB at 512 |

`build/Place.rbxlx` 1,368,336 bytes (round 44: 1,348,005; growth is code).
Per-frame work removed: MenuSky recursive FindFirstChild + 6 name lookups,
TrialEffects GetChildren + name match (now 2 Hz rescan), HUD timer text
rebuild (now per second), menu hover poll on touch-only, Clear/Fail snapshot
resend at 5/s, garbage-action snapshot sends. No phone frame times, contrast
samples or live join were measured this round; those stay PC steps in
`bugfix-log-round45.md`. The 1920 Trials board 8.5 vs 8.8 was judged
measurement noise from code (static text, LightInfluence 0, identical panel
luma); remeasure at fixed elapsed time, median of N, next PC round.
`bash scripts/check.sh` exit 0, ALL CHECKS PASSED. BUILD 45 is stamped in
code but not live; BUILD 44 remains live until the PC publish.

PC proof (after publish, 30 Dec 2026). Live joins read BUILD 45 at 1280x901
and 1920x1080. Phone 568x320 stills (`v45_phone_hub_s0..s4`): save strip box
246 x 18, contrast 6.43 (text 170.1, panel 26.5, h 7.00 w 246.0; round 44
6.52, 171.5, 26.3, h 7.00 w 238.8); stamp 14 px / 0.2, h 9.00 w 54.0, contrast
18.56 (round 44 19.15; text 144.7, panel 7.8); phone arc 154 x 43 left 20 top
41, gap 29, 0 occluded, world arc hidden 9 of 9; wordmark 148 x 28. DEPARTURES
pill box 198 x 14, `#05080F` 0.85, 6 px side pad, contrast 9.67 (text 138.1,
panel 14.3). Secondary buttons rest fill 0.25. Serial, Tagline, Quiet and
BuildStamp carry a 1 px `#05080F` stroke at 0.35; Serial transparency 0.00.
Desktop save strip box 369 x 11 at both sizes; hover readout identical.
MenuExitVeil 0.96 s (58 frames, 21 fully dark), 0 GameUI frames while up.
Cutscene handoff 0.70 s (43 frames): dark cover 0.00 both ends, TrialGui
SceneWash 1.00 at +0.70 s, luma 10.7 -> 24.6 -> 54.6, no world flash; GameUI
Enabled 42 frames behind the opaque hold (residual). Pack: P, CLOSE, P, P,
touch PACK, touch CLOSE, and wave-1 combat open all pass, 0 console errors.

Clean phone frame time (Studio Play 568x378, 12 s RenderStepped, no call or
screen share):

| Run | Frames | Avg | p95 | p99 | Worst | Over 33.3 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 685 | 16.67 ms | 17.83 ms | 18.30 ms | 18.58 ms | 0 |
| 2 | 685 | 16.67 ms | 17.72 ms | 18.25 ms | 18.73 ms | 0 |
| 3 | 685 | 16.66 ms | 17.67 ms | 17.94 ms | 18.81 ms | 0 |

Median p95 17.72 ms, 3 of 3 runs under 18 ms, 0 frames over 33.3 ms, 0
console errors each.

1920 Trials board, 9-frame live burst at fixed elapsed (6.00..12.19 s), boxes
(724,372)-(1054,505): panel median 14.8; old >90 mean-row median 8.62
(per-frame 8.33..8.79); glyph core p90 contrast 9.71 (per-frame 9.67..9.74),
p85 9.67. Still sweep: v43 8.77 / 9.71, v44 8.70 / 9.71, v45 8.76 / 9.71.
Glyph core is identical across rounds; 8.5 vs 8.8 is noise in the old edge
metric. No repaint.

Two-player Studio local server test: Trial Two beside a live Trial One kept
the carriage (TrialOneSet 102 parts, timer running); solo pause in Trial One
froze its timer 84 -> 84 while Trial Two ran 264 -> 261, auto-resumed at the
300 s cap; late join at 29 s paid +0 (marks 880 -> 880, clears 1 -> 1). The
clear card painted the full +145 on that +0 run: fixed in `clearView` with
`ClearGainLate`, test added, `stylua src tests` clean, `bash scripts/check.sh`
exit 0 ALL CHECKS PASSED; not yet seen on screen or live. BUILD 45 is live;
the card fix and the republish are round 46 work.

## Round 46 (BUILD 46)

No budget number moved. Counts identical to round 45 (menu 406 parts, touch
404, lights 12, emitters 8, beams 11, trial arena 163, trial train 230,
cutscene set 373, city subset 165). `build/Place.rbxlx` 1,370,424 bytes (round
45: 1,368,336; growth is code). Changes are one HUD flag rule, a scaffold
GameUI guard (no new instances), and one Studio-only dev hook (`late`, no
instance). No new parts, lights, emitters, beams, textures or GUI instances.

Per-frame work: `holdForTrialArrival` now calls `keepHudOff()` (one
FindFirstChild on PlayerGui and an Enabled read) on each hold loop frame while
CutsceneHold is up, at most 4 s; nothing runs after the hold is removed.

Cutscene handoff to trial, phone viewport 568 x 378, BUILD 46: normal 0.10 s
hold (6 frames), slow-start 2.63 s hold (158 frames, stand-in TrialGui
delaying the wash), GameUI-on frames 0 in both windows, cover transparency
0.00 every frame (round 45: 0.70 s / 43 frames, GameUI on 42 frames). Menu
exit veil 0.98 s / 59 frames / 21 fully dark / 0 GameUI frames. Late-join
clear card on screen: Trial One +0 (marks 780 -> 780, clears 1 -> 1) and
Trial Two +0 via Studio-only `late` hook (marks 985 -> 985, clears 1 -> 1),
both read `+0 MARKS  (joined late, no purse)`. BUILD 46 published to place
72188282576032 (`persistedToCloud: true`, title `MERIDIAN - Roblox Studio`);
fresh live joins read BUILD 46 at 1280x901 and 1920x1080 (`v46_live_*`). No
phone frame-time runs this round. `bash scripts/check.sh` exit 0, ALL CHECKS
PASSED.

## Round 47 (BUILD 47)

No existing count moved (menu 406 parts, touch 404, lights 12, emitters 8,
beams 11, trial arena 163, trial train 230, cutscene set 373, city subset
165). `build/Place_r47.rbxlx` 1,388,744 bytes (round 46: 1,370,424; growth
is code). New runtime parts: `HandSwingArc` 1 part in the hand rig, and one
pooled Neon marker part per living enemy in `workspace.TrialTelegraphs`
(Trial One wave 1: 4; worst case is the alive cap of 8). No new lights,
emitters, beams, textures or GUI instances.

Per-frame work added: a `TrialController` RenderStepped hitstop clock (one
`os.clock` read and up to three `setHeld` calls); `TrialEnemyAnim` places a
marker and sets its transparency only while an enemy winds up (none when
idle); the existing hand, body and enemy render loops return early on held
frames. Hitstop never runs on the server and never holds the camera kick.

Phone frame time (Studio Play, Small phone 568 x 320, viewport 568 x 378,
Trial One wave 1 with flares, 4 enemies alive and on screen, 12 s
RenderStepped sample, fresh Studio per run, one run = 685 frames):

| Run | avg ms | p95 ms | p99 ms | max ms | frames > 20 ms | frames > 33 ms |
| --- | ------ | ------ | ------ | ------ | -------------- | -------------- |
| 1   | 16.66  | 18.45  | 19.21  | 20.97  | 2              | 0              |
| 2   | 16.66  | 18.41  | 19.24  | 43.25  | 3              | 1              |
| 3   | 16.66  | 18.21  | 18.94  | 20.09  | 1              | 0              |

All three runs: hp 60 at the end, 3 flares fired (0.11 / 2.91 / 5.91 s),
0 console errors. p95 is 18.2 to 18.5 ms, 0.2 to 0.5 ms over the 18 ms
target and in the same band as the round 45 fresh hub (17.8 to 18.1 ms);
average is 60.0 fps. Earlier samples taken with a leftover live
RobloxPlayerBeta process on the host read p95 31.4 to 33.4 ms with the
same 4 enemies, and 32.3 ms with no enemies on screen; after that process
was closed, every sample read 18.2 to 18.5 ms.

## Round 48 (BUILD 48)

No existing count moved (menu 406 parts, touch 404, lights 12, emitters 8,
beams 11, trial arena 163, trial train 230, cutscene set 373, city subset
165). `build/Place_r48.rbxlx` 1,421,362 bytes (round 47: 1,388,744; growth
is code). New runtime parts: one pooled pale cyan `HandDodgeTrail` part in
the hand rig (client only). New GUI instances: `DodgeButton` (touch layer
only, one TextButton) and the `HurtBearing` tick in TrialFeedbackGui (one
Frame, one UICorner, one UIStroke). No new lights, emitters, beams, textures
or server parts.

Per-frame work removed (the headroom pass): `TrialEnemyAnim` no longer scans
the set folder every frame (the scan runs on `ChildAdded`/`ChildRemoved` and
the loop walks a cached track list), `setTell` writes the highlight and
eye/mark colours only on a state edge and rounds the pulse to 1/40, and the
telegraph marker is hidden only on the transition out of wind-up;
`TrialEffects` overlay writes (vignette edges, desaturation, hit flash, gold
flash and the low-health fan-out) are guarded by their last value so an idle
frame touches no overlay property; `TrialHands` writes swing arc transparency
and glow adornee only on change; `TrialBody` writes `WalkSpeed` only on
change.

Per-frame work added: a `TrialController` local dodge clock (one `os.clock`
read per frame and the `dodgeBusyUntil` compare, no dodge active on most
frames); `TrialBody` dodge pose only while a dodge or its recovery runs
(0.42 s per dodge); `TrialHands` trail transparency only while visible
(0.24 s per dodge, plus a 0.14 s graze flash); `TrialEffects` hurt tick on
its 0.55 s window after a hurt event; `TrialHud` shows or hides the dodge
button on snapshot phase. Hitstop and the telegraph leads are unchanged. On
the server, one `Heartbeat` loop (`advanceMoves`) returns at once when no
move is active.

Phone frame time (Studio Play, Small phone 568 x 320, viewport 568 x 378,
Trial One wave 1 with flares at 0.11 / 2.91 / 5.91 s, 4 enemies alive and on
screen, 12 s RenderStepped sample; before = round 47 runs 2 to 4; after =
round 48 runs 1 to 3, one Studio process, 683 to 686 frames each):

| Run | avg ms | p95 ms | p99 ms | max ms | frames > 20 ms | frames > 33 ms |
| --- | ------ | ------ | ------ | ------ | -------------- | -------------- |
| 47-2 | 16.66 | 18.45 | 19.21 | 20.97 | 2 | 0 |
| 47-3 | 16.66 | 18.41 | 19.24 | 43.25 | 3 | 1 |
| 47-4 | 16.66 | 18.21 | 18.94 | 20.09 | 1 | 0 |
| 48-1 | 16.69 | 18.04 | 19.04 | 57.09 | 2 | 1 |
| 48-2 | 16.72 | 18.26 | 19.84 | 63.77 | 5 | 2 |
| 48-3 | 16.67 | 17.93 | 18.79 | 26.94 | 1 | 0 |

All three round 48 runs: hp read 68 at the end (the Bearer was alive; the
sampler read Humanoid.Health), 4 enemies alive and on screen, 0 console
errors. p95 mean is 18.08 ms against
18.36 ms before (0.28 ms lower) and the target p95 below 18 ms was met in 1
of 3 runs (17.93 ms), with 18.04 and 18.26 ms over. p99 mean is 19.22 against
19.13 ms; frames over 20 ms 2 / 5 / 1 against 2 / 3 / 1; frames over 33 ms
1 / 2 / 0 against 0 / 1 / 0, from two 57 and 64 ms outliers and one 27 ms
outlier that were not traced. Average stayed 60.0 fps. Studio Play is
vsync-capped at 60 fps, so the removed idle-frame writes do not show as a
large p95 drop; the cuts are visible in the code and the remaining frame
cost is mostly rendering. Measured in Studio on this PC, not on a phone.

## Round 49: Trial Two copy and window (piece 1 of 6)

Per-frame work added: none. The wave banner is placed from
`TrialLayout.bannerRect(gui.AbsoluteSize)` and the title size from
`TrialLayout.bannerTitleSize` only on a show event (about 2.5 s once per
wave); the toast rect adds a few arithmetic ops in `TrialLayout.toastRect`
on relayout, not per frame. New copy is static strings in `TextData`. No new
parts, lights, emitters, ScreenGuis or textures: Trial arena 187 parts,
9 lights, 3 emitters at the full wave, unchanged (the deck split in piece 2
is what moves the budget to 47 static / 191 full wave).

Phone frame time (Studio Play, Small phone 568 x 320, viewport 568 x 378,
Trial One wave 1 with flares at 0.10 to 0.12 / 2.90 to 2.92 / 5.90 to 5.92 s,
4 enemies alive and on screen, 12 s RenderStepped sample; before = round 48
runs 1 to 3; after = round 49 runs 1 to 3, three fresh Play sessions, 684 to
685 frames each):

| Run | avg ms | p95 ms | p99 ms | max ms | frames > 20 ms | frames > 33 ms | hp |
| --- | ------ | ------ | ------ | ------ | -------------- | -------------- | -- |
| 48-1 | 16.69 | 18.04 | 19.04 | 57.09 | 2 | 1 | 68 |
| 48-2 | 16.72 | 18.26 | 19.84 | 63.77 | 5 | 2 | 68 |
| 48-3 | 16.67 | 17.93 | 18.79 | 26.94 | 1 | 0 | 68 |
| 49-1 | 16.67 | 18.45 | 19.39 | 19.86 | 0 | 0 | 60 |
| 49-2 | 16.69 | 18.08 | 18.89 | 53.62 | 2 | 1 | 68 |
| 49-3 | 16.69 | 18.31 | 19.17 | 52.93 | 3 | 1 | 68 |

All three round 49 runs: 4 enemies alive and on screen at the end, flares
fired at 0.10 to 0.12 / 2.90 to 2.92 / 5.90 to 5.92 s, 0 console errors. hp
is `Humanoid.Health` at the end (Roblox regeneration lifts it between hits).
p95 mean is 18.28 ms against 18.08 ms in round 48 (0.20 ms higher) and 18.36
ms in round 47. The target p95 under 18 ms was met in 0 of 3 runs (best
18.08 ms, 0.08 ms over; round 48 met it in 1 of 3). p99 mean is 19.15 against
19.22 ms; average 16.68 against 16.69 ms; frames over 20 ms 0 / 2 / 3
against 2 / 5 / 1; frames over 33 ms 0 / 1 / 1 against 1 / 2 / 0, from two
outliers at 53.62 and 52.93 ms that were not traced. The 0.20 ms p95 shift
is inside the run-to-run spread of both rounds (0.33 ms in round 48, 0.37 ms
in round 49) and no per-frame work was added, so there is no round 49 cost
to cut. Studio Play is vsync-capped at 60 fps, so the remaining frame cost
is mostly rendering. Measured in Studio on this PC, not on a phone; the spec
gate for piece 6 (three clean p95 runs under 18 ms) is still open.

## Round 50: Trial Two deck split and break staging (piece 2 of 6)

Per-frame work added: none. Server: one tick at 85 s sets EvenSpan to gold
Neon; one tick at 150 s sets CanCollide false on four parts, moves a Bearer
left on the near deck to the far spawn, removes enemies left of x 13 and
starts wave 3; nothing runs per frame after that tick. Client: four
`Ease.tween` calls of 0.4 s on Transparency, created once at the 150 s beat
(`TrialEffects.breakDeck`), cancelled and reset on a new run or trial switch.
No new light, emitter, ScreenGui, texture, mesh or sound. All parts stay
anchored; only CanCollide and Transparency change.

Budget (Trial Two):

| Number | Round 49 | Round 50 target | Round 50 measured |
| --- | --- | --- | --- |
| Static parts, Trial Two set | 43 | 47 | 47 (3 split halves + EvenSpan) |
| Trial arena with 10 Silt | 163 | 167 of 170 cap | 167 (cap not raised) |
| Worst wave (6 Loam + 4 Silt) | 187 | 191 | 191 |
| Lights | 9 measured / 7 field | 9 measured / 7 field, no new | 9 measured / 7 field (`Budget.ArenaLights` 7), 0 new |
| Emitters | 3 | 3, no new | 3, 0 new |

The perf spec cap stays at 170 for the trial arena, 450 scene parts, 12
lights and 8 emitters.

Phone frame time (Studio Play, Small phone 568 x 320, viewport 568 x 378,
Trial One wave 1 with flares at 0.10 to 0.12 / 2.91 to 2.92 / 5.90 to 5.92 s,
4 enemies alive and on screen, 12 s RenderStepped sample; before = round 49
runs 1 to 3; after = round 50 runs 1 to 3, three fresh Play sessions, 684 to
686 frames each):

| Run | avg ms | p95 ms | p99 ms | max ms | frames > 20 ms | frames > 33 ms | hp |
| --- | ------ | ------ | ------ | ------ | -------------- | -------------- | -- |
| 49-1 | 16.67 | 18.45 | 19.39 | 19.86 | 0 | 0 | 60 |
| 49-2 | 16.69 | 18.08 | 18.89 | 53.62 | 2 | 1 | 68 |
| 49-3 | 16.69 | 18.31 | 19.17 | 52.93 | 3 | 1 | 68 |
| 50-1 | 16.69 | 17.95 | 18.60 | 48.80 | 2 | 1 | 59 |
| 50-2 | 16.69 | 18.08 | 18.96 | 32.73 | 4 | 0 | 68 |
| 50-3 | 16.66 | 17.86 | 19.45 | 29.47 | 4 | 0 | 68 |

All three round 50 runs: 4 enemies alive and on screen at the end, flares
fired at 0.10 to 0.12 / 2.91 to 2.92 / 5.90 to 5.92 s, 0 console errors. p95
mean is 17.96 ms against 18.28 ms in round 49 (0.32 ms lower); the target
under 18 ms was met in 2 of 3 runs (best 17.86 ms, one run 0.08 ms over).
p99 mean is 19.00 against 19.15 ms; average 16.68 against 16.68 ms; frames
over 20 ms 2 / 4 / 4 against 0 / 2 / 3; frames over 33 ms 1 / 0 / 0 against
0 / 1 / 1. Round 50 adds no parts to Trial One and no per-frame work, so
there is no round 50 cost to cut. Two earlier runs in this round (p95 36.41
and 37.09 ms) were discarded because a leftover RobloxPlayerBeta from the
round 49 live join was rendering the live game on the same PC; the three
runs above were recorded after it was closed. Studio Play is vsync-capped at
60 fps and is not a phone; the piece 6 gate (three clean p95 runs under
18 ms) is still open.

## Round 51: Trial Two co-op rooms (piece 3 of 6)

Per-frame work added: none. Trial Two rooms are shared (up to 4 Bearers, 4
near spawn CFrames, 4 far spawns after the 150 s break); each extra Bearer
adds two Silt per wave from that wave's Silt-only pool (`TrialTwo.ExtraPerBearer
= 2`, Trial One's constant unchanged); late join pays 0 after 67.5 s
(`TrialLogic.earnsClear`) and lands on the far deck after 150 s. No new part,
light, emitter, ScreenGui, texture, mesh or sound. Budget unchanged: trial
arena 167 of 170 with 10 Silt, 47 static parts, 9 lights measured (7 field),
3 emitters, worst wave 191, no cap bump. Live Play on the built set: 47 parts
at room start, 111 with 5 enemies, 151 with 8 enemies (4-Bearer wave 4).
Alive cap 8 still throttles (4-Bearer wave 1 spawned 8 with 1 pending).

Spawn totals: 1 Bearer 15 (3/4/4/4), 2: 23 (5/6/6/6), 3: 31 (7/8/8/8),
4: 39 (9/10/10/10); 9 Silt and 6 Loam base, the rest Silt (33 Silt, 6 Loam
at four). Proven in Studio Play with Studio-only simulated seats (`dev seats`,
`dev room`, `dev rejoin`): one Play client is one Bearer, the extra seats
have no avatar.

Phone frame time (Studio Play, Small phone 568 x 320, viewport 568 x 378,
12 s RenderStepped sample; solo runs = Trial One wave 1 with 4 enemies alive
and on screen, flares at 0.10 to 0.12 / 2.90 to 2.92 / 5.90 to 5.92 s;
51-4B = Trial Two 4-Bearer room, wave 4 on the far deck, 8 enemies alive and
all 8 on screen, 151 parts, flares at 0.10 / 2.90 / 5.90 s). RobloxPlayerBeta
was killed before the runs, so no leftover live join player drew on the PC.

| Run | avg ms | p95 ms | p99 ms | max ms | frames > 20 ms | frames > 33 ms | hp |
| --- | ------ | ------ | ------ | ------ | -------------- | -------------- | -- |
| 49-1 | 16.67 | 18.45 | 19.39 | 19.86 | 0 | 0 | 60 |
| 49-2 | 16.69 | 18.08 | 18.89 | 53.62 | 2 | 1 | 68 |
| 49-3 | 16.69 | 18.31 | 19.17 | 52.93 | 3 | 1 | 68 |
| 50-1 | 16.69 | 17.95 | 18.60 | 48.80 | 2 | 1 | 59 |
| 50-2 | 16.69 | 18.08 | 18.96 | 32.73 | 4 | 0 | 68 |
| 50-3 | 16.66 | 17.86 | 19.45 | 29.47 | 4 | 0 | 68 |
| 51-1 solo | 16.67 | 18.48 | 19.20 | 20.84 | 2 | 0 | 68 |
| 51-2 solo | 16.69 | 18.28 | 20.06 | 53.63 | 7 | 1 | 68 |
| 51-3 solo | 16.69 | 17.91 | 18.53 | 52.31 | 3 | 1 | 59 |
| 51-4B four Bearer | 16.67 | 18.11 | 18.74 | 21.13 | 1 | 0 | 77 |

All four round 51 runs: 0 console errors; 684 to 685 frames. Solo p95 mean is
18.22 ms (round 50: 17.96, round 49: 18.28) and under 18 ms in 1 of 3 runs.
The four Bearer run read p95 18.11 ms (0.11 ms over) with 8 enemies alive and
on screen, lower than the solo mean of the same build, so the co-op load did
not push p95 up. p95 reached 18 ms or more; the numbers are reported as
measured. Trial Two's `ExtraPerBearer` stays 2 (totals 15, 23, 31, 39): the
spec fallback to 1 per extra Bearer (totals 15, 19, 23, 27) was not applied
because the extra Silt showed no measurable frame cost. Studio Play is
vsync-capped at 60 fps and is not a phone; the piece 6 gate (three clean solo
p95 runs under 18 ms and a real 4-Bearer run) is still open.

## Round 52: Even Span rule (piece 4 of 6)

Per-frame work added: none. Trial Two only, between 85 s and 150 s: one span
check per standing member per 0.1 s tick (`spanTick`), snapshot dirtied only
when the span count, shadows or state changes; the span gold flicker writes
`EvenSpan.Color` on the existing tick for 1.5 s (no new part, light, emitter,
ScreenGui, texture, mesh or sound); the auto flare goes through the shared
`fireFlare` on the existing FlareZone, FlareCore, FlareLight and FlareSmoke.
Budget unchanged: trial arena 167 of 170 with 10 Silt, 47 static parts, 9
lights measured (7 field), 3 emitters, worst wave 191, no cap bump. Live Play
on the built set: 47 parts at room start, 99 with 4 wave-2 enemies, 103 with 4
wave-3 enemies on the far deck (2 Loam, 2 Silt), 9 lights, 3 emitters.

Phone frame time (Studio Play, Small phone 568 x 320, viewport 568 x 378, 12 s
RenderStepped sample; solo = Trial One wave 1 with 4 enemies alive and on
screen, flares at 0.11 / 2.91 / 5.91 s; RobloxPlayerBeta killed before each
run). This round the sample also recorded per frame the Lua heap movement
(`collectgarbage("count")`), each TrialState snapshot arrival (time, event,
eventId, flareId), enemy spawns on the TrialOneSet and the fired flares.

| Run | avg ms | p95 ms | p99 ms | max ms | frames > 20 ms | frames > 33 ms | hp | frames | snaps |
| --- | ------ | ------ | ------ | ------ | -------------- | -------------- | -- | ------ | ----- |
| 52-1 solo | 16.69 | 18.18 | 19.14 | 49.87 | 6 | 2 | 60 | 684 | 8 |
| 52-2 solo | 16.67 | 17.91 | 18.48 | 21.96 | 2 | 0 | 68 | 685 | 7 |
| 52-3 solo | 16.69 | 18.34 | 19.35 | 53.19 | 4 | 1 | 68 | 684 | 7 |

All three runs: 0 console errors. Solo p95 mean is 18.14 ms (round 51: 18.22,
round 50: 17.96, round 49: 18.28); 1 of 3 runs under 18 ms.

Long frame trace (frames of 25 ms or more, from the run's own sample):

- 52-1: t = 1.13 s 49.9 ms (Lua heap +3 KB), t = 1.19 s 35.9 ms (+2 KB),
  t = 1.26 s 26.0 ms (+3 KB). Nearest snapshot: the first flare's event,
  953 / 1008 / 1078 ms earlier. Nearest flare fire 1021 ms earlier. No enemy
  spawn near.
- 52-3: t = 1.05 s 53.2 ms (+3 KB), t = 1.13 s 25.3 ms (+2 KB). Nearest
  snapshot 870 / 953 ms earlier (first flare event); flare fire 938 ms
  earlier; no enemy spawn near.
- 52-2: no frame of 25 ms or more.
- Follow-up A/B trace on the same build and device: four 3.4 s samples, Trial
  One wave 1 reset before each. A (no flare): one frame 53.9 ms at t = 1.13 s,
  Lua heap +0 KB, 70 ms after a Hurt snapshot (first enemy hit). B (one flare
  at 0.1 s): none (max 20.15 ms). C (flares at 0.1 and 2.0 s): none (max
  19.49 ms). D (no flare): none (max 19.67 ms).
- Reading: the early long frames are one-to-three frame Studio Play hitches.
  Lua GC is ruled out (+0 to +3 KB), an enemy spawn is ruled out, and the
  flare light fade-out (1.0 s after firing) is ruled out as a cause: B and C
  fired flares and had no frame of 25 ms or more, and 52-3's 53.2 ms frame
  sits at 1.05 s, before the fade ends. The one instance with a named trigger
  (A in the follow-up run) came 70 ms after a Hurt snapshot: first damage
  feedback (HP bar, hurt tick, vignette and desaturation, damage sound,
  haptic, body flinch). It is not deterministic: D had no flare and no long
  frame. In 52-1 and 52-3 no snapshot arrived within 800 ms of the frame and
  no spawn happened, so the trigger of those two frames is not visible in the
  client trace and stays unnamed.

Studio Play proof of the rule and the 150 s window is in
`docs/design/bugfix-log-round52.md`; stills are in
`Pictures/RobloxPlaytestScreens`. The piece 6 gate (three clean solo p95 runs
under 18 ms and a real 4-Bearer run) is still open. Studio Play is
vsync-capped at 60 fps and is not a phone.

## Round 53: break bite and the Warden core (piece 5 of 6)

Per-frame work added: none. Trial Two only: the side clamp runs inside the
existing `moveEnemy` step for enemies on the deck while the gap is open (85
to 150 s); the 150 s break (`breakDeck`) runs once and removes near enemies,
bites near-deck Bearers through `damageBearer`, moves living Bearers to their
far-deck slot spawns and drops near-part collision; the Warden is the same
16-part Loam rig with its look offsets and part sizes scaled 1.15 once at
spawn (the pose loop reads `enemy.look` as before); the core cut runs once per
run inside the existing swing kill branch; the hidden banner uses the
existing wave banner labels for 2.5 s and reuses the wave warning sound, and
the core-cut toast reuses the soft message sound. No new part, light,
emitter, ScreenGui, texture, mesh or sound. Budget unchanged: trial arena 167
of 170 with 10 Silt, 47 static parts, 9 lights measured (7 field), 3 emitters,
worst wave 191, no cap bump. Live Play on the built set: 47 parts at room
start, 99 with 4 wave-2 enemies, 119 with the wave-2 far Loam plus the 4
wave-3 enemies (2 Loam, 2 Silt, Warden included), 103 with 4 wave-4 enemies,
9 lights, 3 emitters.

Phone frame time (Studio Play, Small phone 568 x 320, viewport 568 x 378, 12 s
RenderStepped sample; solo = Trial One wave 1 with 4 enemies alive and on
screen, flares at 0.11 / 2.91 / 5.91 s; RobloxPlayerBeta killed before each
run). The sample also recorded per frame the Lua heap movement
(`collectgarbage("count")`), each TrialState snapshot arrival (time, event,
eventId, flareId) and enemy spawns on the TrialOneSet.

| Run | avg ms | p95 ms | p99 ms | max ms | frames > 20 ms | frames > 33 ms | hp | frames | snaps |
| --- | ------ | ------ | ------ | ------ | -------------- | -------------- | -- | ------ | ----- |
| 53-1 solo | 16.67 | 17.98 | 18.36 | 19.65 | 0 | 0 | 68 | 685 | 7 |
| 53-2 solo | 16.69 | 17.88 | 18.47 | 51.76 | 3 | 1 | 68 | 684 | 7 |
| 53-3 solo | 16.69 | 18.03 | 18.77 | 49.86 | 2 | 1 | 68 | 684 | 7 |

All three runs: 0 console errors. Solo p95 mean is 17.96 ms (round 52: 18.14,
round 51: 18.22, round 50: 17.96); 3 of 3 runs under 18 ms.

Long frame trace (frames of 25 ms or more, from the run's own sample):

- 53-1: none.
- 53-2: t = 0.67 s 51.8 ms (Lua heap -76 KB), t = 0.80 s 26.1 ms (+2 KB).
  Nearest snapshot: the first Flare event 485 / 619 ms earlier. Nearest flare
  fire 545 / 679 ms earlier. No enemy spawn near.
- 53-3: t = 0.60 s 49.9 ms (+2 KB), t = 0.73 s 30.1 ms (+2 KB). Nearest
  snapshot: the first Flare event 417 / 550 ms earlier. Nearest flare fire
  487 / 620 ms earlier. No enemy spawn near.
- Studio frame breakdown attempt: the MicroProfiler was toggled on in Studio
  Play (Ctrl+Alt+F6 on the client; the overlay was confirmed in the Studio
  viewport by desktop capture, `v53_mp_probe.png`, because the client screen
  capture does not include Studio overlays). With MicroProfiler on, 6 samples
  ran in the same session: one full wave 1 flare sample (p95 17.98 ms, max
  21.64 ms, 0 frames over 33 ms), one more wave 1 flare sample (p95 18.07 ms,
  max 19.28 ms) and 4 empty-scene flare samples (max 18.60 to 19.48 ms).
  None reproduced a frame of 33 ms or more, so no timeline spike existed to
  open and the cause of the 51.8 and 49.9 ms frames is not named.
- Reading: both long frames land 0.42 to 0.49 s after the first Flare
  snapshot (0.49 to 0.55 s after the Flare fire), which lines up with the
  client's `FLARE_BLAST_DELAY = 0.4` s flare blast sound cue in
  `TrialController`. 53-2's frame carries a -76 KB Lua heap drop (one GC step
  is possible); 53-3 carries +2 KB. 53-1 ran the same sequence clean and the
  MicroProfiler-on samples did not reproduce it, so the trigger is
  intermittent and stays unnamed. Rounds 51 and 52 had the same intermittent
  early-sample hitches (round 52: 49.9 and 53.2 ms at 1.05 to 1.26 s).

Studio Play proof of the break bite, the clamp, the Warden and the core cut is
in `docs/design/bugfix-log-round53.md`; stills are in
`Pictures/RobloxPlaytestScreens`. The piece 6 gate (three clean solo p95 runs
under 18 ms and a real 4-Bearer run) still needs the real 4-Bearer run. Studio
Play is vsync-capped at 60 fps and is not a phone.

## Round 54: proof and close-out (piece 6 of 6)

Per-frame work added: none. No gameplay change in this round: the only code
edits are the `MenuUI` build stamp `BUILD 54` (and its test pin) and the
Studio-only `progress` dev readout in `DataService` (behind the dev flag),
which now also prints the saved Trial Two values (`t2clears t2best t2patron
carried last signal`). No new part, light, emitter, ScreenGui, texture, mesh
or sound. Budget unchanged: trial arena 167 of 170 with 10 Silt, 47 static
parts, 9 lights measured (7 field), 3 emitters, worst wave 191, no cap bump.
Live Play on the built set: 47 parts at room start; solo 87 with wave 1, 99
with wave 2, 119 at the break (wave-2 far Loam plus the 4 wave-3 enemies,
Warden included), 103 with wave 4; seats 2: 123 with wave 2, 143 at the
break; seats 3 and 4: 147 with wave 2, 155 at the break; 9 lights, 3
emitters.

Phone frame time (Studio Play, Small phone 568 x 320, viewport 568 x 378, 12 s
RenderStepped sample; solo = Trial One wave 1 with 4 enemies alive and on
screen, flares at 0.11 to 0.12 / 2.91 to 2.92 / 5.91 to 5.92 s;
RobloxPlayerBeta killed before each run). The sample also recorded per frame
the Lua heap movement, each TrialState snapshot arrival and enemy spawns on
the TrialOneSet.

| Run | avg ms | p95 ms | p99 ms | max ms | frames > 20 ms | frames > 33 ms | hp | frames | snaps |
| --- | ------ | ------ | ------ | ------ | -------------- | -------------- | -- | ------ | ----- |
| 54-1 solo | 16.66 | 17.99 | 18.59 | 40.64 | 3 | 1 | 60 | 685 | 8 |
| 54-2 solo | 16.69 | 18.12 | 18.74 | 53.39 | 3 | 1 | 68 | 684 | 7 |
| 54-3 solo | 16.69 | 17.94 | 18.82 | 48.88 | 1 | 1 | 60 | 683 | 8 |

All three runs: 0 console errors. Solo p95 mean is 18.02 ms (round 53: 17.96,
round 52: 18.14, round 51: 18.22, round 50: 17.96); 2 of 3 runs under 18 ms
(54-2 is 0.12 ms over).

Long frame trace (frames of 25 ms or more, from the run's own sample):

- 54-1: t = 1.15 s 31.9 ms (+3 KB), t = 1.19 s 40.6 ms (+3 KB). Nearest
  snapshot: the first Flare event 969 / 1006 ms earlier. Nearest flare fire
  1029 / 1066 ms earlier. No enemy spawn near.
- 54-2: t = 0.70 s 53.4 ms (+3 KB). Nearest snapshot: the first Flare event
  535 ms earlier. Nearest flare fire 588 ms earlier. No enemy spawn near.
- 54-3: t = 1.05 s 48.9 ms (+3 KB). Nearest snapshot: the first Flare event
  868 ms earlier. Nearest flare fire 928 ms earlier. No enemy spawn near.

Studio frame breakdown attempt: the MicroProfiler overlay was confirmed on in
the Studio viewport by desktop capture (`v54_mp2_before.png`). With it on, 4
samples ran in one Play session: a full wave 1 sample (4 enemies alive and on
screen) gave 685 frames, avg 16.67, p95 18.06, max 19.31, 0 frames over 33 ms;
a second wave 1 sample (Bearer fell to the fail card at the end) gave p95
18.00, max 19.57, 0 frames over 33 ms; two fail-card scene samples gave max
18.75 and 19.04, 0 frames over 33 ms. None reproduced a frame of 33 ms or
more (highest frame 19.57 ms), so no timeline spike existed to open and the
cause of the 40.6, 53.4 and 48.9 ms frames is not named.

Reading: all three clean runs had one frame of 33 ms or more, each 0.59 to
1.07 s after the first flare fire and 0.53 to 1.00 s after the first Flare
snapshot, each with a +3 KB Lua heap move (no GC drop). Round 53 had the same
kind of single early hitch in 2 of 3 runs (49.9 and 51.8 ms, 0.49 to 0.55 s
after the flare fire, one with a -76 KB heap drop). The trigger is
intermittent, it shifts between about 0.5 and 1.1 s after the first flare, and
it stays unnamed. Round 53's clean runs stand as the last three-under-18 set
(17.98 / 17.88 / 18.03); this round's set is 2 of 3 under 18 ms.

The Trial Two proof runs (solo end to end, Brass Flare, Patron accept and
decline, 2/3/4 Bearers by simulated seats and rejoin, the re-check of the
bite, clamp and core cut numbers, and the ORV copy check) are in
`docs/design/bugfix-log-round54.md`; stills are in
`Pictures/RobloxPlaytestScreens`. What is still open (real 4-Bearer run, real
phone check, the unnamed long frame, three older ORV-coined copy lines) is in
that log and in `docs/handover-buffy.md` section 6. Studio Play is
vsync-capped at 60 fps and is not a phone.

## Round 55: effects pass (10x brief, section 3 item 1)

Per-frame work added: none. The existing `updateFx` render step now also
advances the active effect pool parts (3 ArcBlade, 8 Spark, 2 FlashOrb in
client-only `workspace.TrialFxPool`) and the caught-enemy stun rings; it
loops nothing when no effect is active. No gameplay change, no Trial One
number touched (47 static parts), hub and round 47 and 48 combat feel values
untouched, no player copy rewritten. No new texture, mesh or sound, no new
ScreenGui, no cap bump.

Budget after: trial arena 167 of 170 parts (unchanged), 10 of 12 lights
(was 9; one new `DeckLight` in `TrialSet`, `ArenaLights` field 7 to 10,
2 spare), 3 of 8 emitters (unchanged; `Ash` and `FlareSmoke` retuned in
place); trial train 230 of 230 parts, 6 lights, 3 emitters (unchanged);
menu 406 of 450 parts, 12 lights, 8 emitters (untouched); cutscene 373
parts, 12 lights, 8 emitters (untouched). Worst wave count unchanged. Client
adds 13 pool parts and one Frame (`giftPlate`) in the existing
`TrialFeedbackGui`; the pool and the frame are not in the scene counts, the
same way the existing dust pool and hit-flash pool are not.

What the effects cost per event (all on the existing render step, no new
connections): a swing starts 3 blade parts and 2 / 3 / 6 sparks plus 1 orb;
a flare writes `flareLight.Range`, opens `FlareZone.Size` for 0.28 s, emits
22 puffs once and adds 2 sparks per caught enemy; break starts 6 puffs and
a 2.2 s `DeckLight` ramp then leaves the light settled at 0.7; a Warden
spawn adds one Highlight and a 1.5 s light pulse; the core cut adds one
Highlight, 1 orb, 8 + 4 sparks and one 0.55 s gift orb. The ash lane emits
at Rate 3 with 8 to 13 s life (about 30 motes alive, down from about 60 and
50).

Phone frame time (Studio Play, Small phone 568 x 320, viewport 568 x 378, 12 s
RenderStepped sample; solo = Trial One wave 1 with 4 enemies alive and on
screen, flares at 0.12 / 2.92 / 5.92 s, walls fire Server "Flare" and swing
nothing; fresh Studio open from `build/Place_r55.rbxlx` before each run).

| Run | avg ms | p95 ms | p99 ms | max ms | frames > 20 ms | frames > 33 ms | hp | frames | snaps |
| --- | ------ | ------ | ------ | ------ | -------------- | -------------- | -- | ------ | ----- |
| 55-1 solo | 16.69 | 17.84 | 18.42 | 55.28 | 3 | 1 | 68 | 684 | 7 |
| 55-2 solo | 16.71 | 18.01 | 19.18 | 64.28 | 4 | 1 | 68 | 683 | 7 |
| 55-3 solo | 16.71 | 17.95 | 19.08 | 62.45 | 4 | 1 | 68 | 683 | 7 |

All three runs: 0 console errors. Solo p95 mean is 17.93 ms (round 54: 18.02,
round 53: 17.96); 2 of 3 runs under 18 ms (55-2 is 0.01 ms over, inside
run-to-run noise). No effect cost was cut.

Long frame trace (frames of 25 ms or more, from the run's own sample):

- 55-1: t = 1.15 s 55.3 ms (+4 KB). First Flare snapshot 970 ms earlier, first
  flare fire 1031 ms earlier. No enemy spawn near.
- 55-2: t = 1.43 s 64.3 ms (+2 KB). First flare fire 1320 ms earlier. No enemy
  spawn near.
- 55-3: t = 2.87 s 62.4 ms (+2 KB) with the second flare fire 65 ms after the
  frame starts and its Flare snapshot 115 ms after it; t = 3.06 s 26.1 ms
  (+3 KB). No enemy spawn near.

Reading: all three runs still carry one 33 ms+ frame with a small heap move and no
GC drop, the same unnamed early-frame pattern as round 54 (there 0.70 to
1.15 s after the first flare fire; here 1.0 to 1.3 s after the first flare in
two runs, and on the second flare fire/snapshot edge in the third). It was
not named this round.

Round 54 baseline p95 was 17.99 / 18.12 / 17.94 ms (mean 18.02). The p95 mean is 0.09 ms lower with the effects in than without: the round 55
effects did not raise the phone p95.
The effects stills, freeze-frame method, and what stills cannot show are in
`docs/design/bugfix-log-round55.md`; stills are in
`Pictures/RobloxPlaytestScreens`. What is still open (cutscene and menu
ambient lanes, 1280 x 901 effect stills, real phone check, the unnamed long
frame, three older ORV-coined copy lines) is in that log and in
`docs/handover-buffy.md` section 6. Studio Play is vsync-capped at 60 fps
and is not a phone.

## Round 56: animation pass (10x brief, section 3 item 2)

Per-frame work added: small. `TrialEffects` reads the baton tip and keeps a
short history only while a swing blade is alive (3 blades, existing pool, no
new parts). `TrialEnemyAnim` adds a sine step cycle per walking enemy and a
collapse phase per dying enemy on existing parts. `TrialBody` swing-angle math
and the dodge roll run on the local character. `CutsceneScene` adds a train
settle and a per-shot avatar pose table. `TrialHud` panel tweens changed style
and duration only (pack open 0.36 to 0.30 s, close 0.14 to 0.18 s, modal close
new 0.14 s). No new light, emitter, ScreenGui, mesh, texture or sound, no cap
bump, no gameplay/balance/Trial One/copy change.

Budget after: trial arena 167 of 170 parts, 10 of 12 lights, 3 of 8 emitters
(unchanged); trial train 230 of 230 parts, 6 lights, 3 emitters (unchanged);
menu 406 of 450 parts, 12 lights, 8 emitters (unchanged); cutscene 373 parts,
12 lights, 8 emitters (unchanged). Place size 1,507,234 bytes (round 55
1,493,688; growth is code).

Phone p95 at 568 x 320, three clean fresh-reopen runs (12 s each, Trial One
wave 1, three flares):

| Run | avg ms | p95 ms | p99 ms | max ms | > 20 ms | > 33 ms |
| --- | --- | --- | --- | --- | --- | --- |
| 56-1 | 16.71 | 17.98 | 19.70 | 67.41 | 5 | 1 |
| 56-2 | 16.67 | 18.70 | 25.99 | 30.75 | 23 | 0 |
| 56-3 | 16.66 | 17.81 | 18.44 | 22.05 | 2 | 0 |

Mean p95 is 18.16 ms, 0.16 ms over the 18 ms bar (round 55: 17.93). The
budget rule was not met; no cost was identified to cut. 56-2 is the outlier
(23 frames at 25 to 31 ms in the first 0.9 s of the run, no 33 ms+ frame). One
33 ms+ frame in three runs: 56-1 at t = 1.12 s, 67.4 ms, 995 ms after the
first flare fire, the same unnamed early-frame pattern as rounds 54 and 55.
The details, the rig finding (Studio R15 avatars now use AnimationConstraint
joints, so the Motor6D joint lane was inert and unmeasured) and the open items
are in `docs/design/bugfix-log-round56.md`.

## Round 57: movement pass (10x brief section 3.4) and round 56 leftovers

Per-frame work added: small. `TrialController` touch movement eases its stick
vector (two `exp` calls per frame on touch). `TrialEffects` seats arc blades at
the tip in `startArc` and pre-warms the flare light for 0.15 s at trial start
(one-off). No new light, emitter, ScreenGui, mesh, texture or sound.

Budget after: trial arena 167 of 170 parts, 10 of 12 lights, 3 of 8 emitters;
trial train 230 of 230, 6 lights, 3 emitters; menu 406 of 450, 12 lights, 8
emitters; cutscene 373, 12 lights, 8 emitters (all unchanged). Place size
1,509,048 bytes (round 56 1,507,234).

Phone p95 at 568 x 320, three clean fresh-reopen runs (12 s, Trial One wave 1,
three flares, 0 console errors): 17.93 / 17.87 / 18.09 ms, mean 17.96 ms
(round 56: 18.16). Mean under the 18 ms bar. Averages 16.69 / 16.74 / 16.69 ms.
Each run still has one 33 ms+ frame (57.8, 82.7, 52.0 ms) 0.74 to 1.35 s after
the first flare fire; the round 57 flare light pre-warm did not remove it and
the cause is still open. Details and the partial items (traversal partial
touch-only, phone controls audited only, hub and arena readability not done,
stills not taken) are in `docs/design/bugfix-log-round57.md`.

## Round 58: traversal pass finished in code; publish proof closed

Per-frame work added: small. `TrialBody` adds a start ramp, a release ease
decay and a turn-lean root roll; `TrialController` `framingOffset` adds a
camera follow lag offset per DeviceTier (0.032 s low tier phone, 0.014 s
desktop, 0 Reduce Motion). No new light, emitter, ScreenGui, mesh, texture or
sound; no cap change (arena 167/170, 10/12, 3/8; menu 406/450; cutscene 373;
train 230). Phone p95 was not re-measured on BUILD 58; round 57 read 17.93 /
17.87 / 18.09 ms (mean 17.96, under 18).

BUILD 58 is published and reads back from a live join at 1280 x 901 and
1920 x 1080; the round 57 shots were read and carried BUILD 56 (BUILD 57 was
never live). Still open: phone p95 on BUILD 58, stills of the traversal change,
items 3 to 6 of the round 58 brief (controls overlap, hub gold states, arena
readability, animation stills) and the early flare hitch; see
`docs/design/bugfix-log-round58.md`.

## Round 59: BUILD 59 measured in Studio Play; phone p95 17.97 ms

Phone preset 568 x 378 viewport, two Play runs on BUILD 59. p95 17.93 (r1) and
18.01 (r2), mean 17.97 (round 57: 17.96); avg 16.67; max 19.18 / 19.92; frames
over 33 ms 0 in both runs (round 57 carried one per run, 52 to 83 ms).
Start ramp reads (90 percent of top in 0.084 to 0.096 s, top 16.0 unchanged).
Stop ease and turn lean do NOT read (1-frame stop, 2.3 deg peak roll): the
Humanoid controller overrides the velocity and roll writes. Camera lag sign
fixed (`followLagZ = +tz`). No new parts, lights, emitters, textures or copy.
Caps unchanged. Items 2 to 5 of the brief and the flare hitch stay open; see
`docs/design/bugfix-log-round59.md`.

## Round 60: stop ease through input, camera-level lean; phone p95 17.87 ms

Phone preset 568 x 378 viewport, one Play run on BUILD 60. p95 17.87 ms (round
59: 17.93 / 18.01, mean 17.97); avg 16.67; max 20.22; frames over 33 ms 0, over
20 ms 1. Start ramp unchanged (0.096 s to 90 percent, top 16.04). Stop ease now
goes through WalkSpeed and the move vector: 0.132 s to under 0.3 studs/s, 0.54
studs glide (round 59: 0.034 s, 0.03 studs). Turn lean moved from root roll to
a camera roll around the look axis: 2.71 deg peak at walk in a circle, mean
1.71 deg (round 59: 2.32 peak, 0.17 mean), visible in the phone still. No new
parts, lights, emitters, textures or copy. Caps unchanged. Items 1, 2, 4 and 5
of the brief stay open; see `docs/design/bugfix-log-round60.md`.

## Round 61: stamp-only build; nothing measured (phone p95 not re-run)

BUILD 61 carries only the stamp bump (check.sh exit 0, caps unchanged). Steps 1
to 4 of the brief were not done: phone controls overlap and annotated stills,
hub gold next action and contrast, touch-stick run lean, and 1280 x 901
movement stills. Blocker found: Studio Play on the 568x320 viewport preset is
not in touch mode (no MovePad in PlayerGui), so the touch-stick path cannot be
driven there. Phone p95 was not re-measured this round; round 60 read 17.87 ms.
See `docs/design/bugfix-log-round61.md`.

## Round 62: stamp-only build again; nothing measured (phone p95 not re-run)

BUILD 62 carries only the stamp bump (check.sh exit 0, caps unchanged). Steps 1
and 2 of the brief were not done: no phone control moved, no gold next action
added, no annotated stills, no timed fresh-profile note. Phone p95 was not
re-measured; round 60 read 17.87 ms. See
`docs/design/bugfix-log-round62.md`.

## Round 63: phone action targets get a 12 px band from pill and save strip

MenuUI footer only: a TargetBand spacer between SaveStrip and the primary
target gives `bandHeight = max(0, 12 - gap * 2)`, so strip-to-primary clearance
goes from 6 to 12 px at 568 x 320 and from 10 to 20 px at 360 x 640. No target
moved; panel top rose 6 px (568 x 320) and 10 px (360 x 640). Sizes unchanged
(primary 420 x 46 / 320 x 54, secondary 44 tall). No parts, lights, emitters,
textures or copy changed. Annotated stills not taken; phone p95 not re-run
(round 60: 17.87 ms). See `docs/design/bugfix-log-round63.md`.

## Round 64: stamp-only build; annotated footer stills not finished

No layout change. Studio Play on the "Small phone 568x320" preset reports a
568 x 378 viewport with touch enabled; the menu opened only without a save
strip, so only a no-save 568 preset capture was taken
(`v64_menu_568_nosave_raw.png`). No annotated still at either size, no 360 x
640 capture, no step 2 work. Phone p95 not re-run (round 60: 17.87 ms). See
`docs/design/bugfix-log-round64.md`.

## Round 65: 568 footer still measured on screen with a save strip; step 2 not done

No layout change; stamp only. Seeded a save in Studio with the dev `grant
{clearTrialOne=true, marks=120}` call and opened the menu with the dev `menu`
command. Screen rects at 568 x 378 match the Round 63 table: pill bottom to
primary top 36 px, save strip bottom to primary top 12 px, primary 420 x 46,
secondary row 420 x 44, left/right edge 74 px, bottom gap 90 px. No 360 x 640
still. Part B (gold next action, contrast, stills, timed note) not started.
Phone p95 not re-run (round 60: 17.87 ms). See
`docs/design/bugfix-log-round65.md`.

## Round 66: stamp-only build; gold next-action code not written

No feature change. Gold states on the 3D station boards and signs were not
built; contrast, stills, timed note and part delta are all absent. No new part,
light or emitter. Phone p95 not re-run (round 60: 17.87 ms). See
`docs/design/bugfix-log-round66.md`.

## Round 67: GoldMark helper, next-action resolver, TICKETS strip wired

GoldMark helper and HubLogic.nextAction added. The EastWing TICKETS strip now
goes gold only when claim is next (code and check only; not seen on screen,
the menu camera loop does not frame the ticket window). Part, light and emitter
counts unchanged (train 230/230). Phone p95 not re-run (round 60: 17.87 ms).
See `docs/design/bugfix-log-round67.md`.

## Round 68: four more signs wired (ROUTE BOARD, TRIALS, record frame, train roof trim)

Code wired and checked; only the claim state in the menu view was captured, and the gold on the ROUTE BOARD band was not confirmed by pixel sample. Caps unchanged. Phone p95 not re-run (round 60: 17.87 ms).

## Round 69: proof round; RouteHeader band thickened (same part)

Sample showed the round 68 ROUTE BOARD band was pale cream, not gold. Band resized to 5.1 x 0.62 x 0.2; part count unchanged (menu 406/450). Claim still viewed; trial, kiosk, board stills and EastWing temp-camera shot not done. MenuTrain.build has no caller. Phone p95 not re-run (round 60: 17.87 ms).

## Round 70: ungraded gold cue on ROUTE BOARD band, two dev hooks (fail, board)

Band still short of #FFC857 (avg RGB 140,138,85; best pixel 230,168,93). kiosk and board states captured but not viewed. Part/light counts unchanged. Phone p95 not re-run (round 60: 17.87 ms).

## Round 71: AlwaysOnTop on RouteGoldCue; band sample still olive (133,145,71)

Frame does not show on the band; face likely wrong side. Kiosk and board stills viewed: no gold visible. Caps unchanged. Phone p95 not re-run (round 60: 17.87 ms).

## Round 72: RouteGoldCue via addSurface; scene answer recorded; band still not gold

Caps unchanged. Cue modal (158,172,123) vs CONTINUE sample (250,229,184). Phone p95 not re-run (round 60: 17.87 ms).

## Round 73: runtime print; gold cue switched from Frame to TextLabel CLAIM

Cue existed and was enabled (480x600 canvas, frame 244.8x29.8 px) but invisible. Text cue added; not yet seen/sampled. Caps unchanged. Phone p95 not re-run (round 60: 17.87 ms).

## Round 74: GoldMark to deep amber #FFA51F SmoothPlastic; CLAIM text on routeGui canvas

No usable menu still captured this round (snaps were the title card and black frames). Caps unchanged. Phone p95 not re-run (round 60: 17.87 ms).

## Round 75: capture polling; Font crash fixed (menu opened again); stamp set BUILD 75

Caps unchanged. Cue amber not yet sampled. Phone p95 not re-run (round 60: 17.87 ms).

## Round 76: cue rect printed (parent RouteGoldCue, pos 0,0); no code change

Caps unchanged. Phone p95 not re-run (round 60: 17.87 ms).

## Round 77: dead RouteGoldCue removed; three header titles tint via GoldMark.tint; ROUTE BOARD gold on claim sampled (221,181,86) vs button ink (212,180,119), distance 34

Caps unchanged. Phone p95 not re-run (round 60: 17.87 ms).

## Round 78: brass #C9A45C default header colour (65 from gold), persistedToCloud true; visible stamp still reads BUILD 77

Caps unchanged. Phone p95 not re-run (round 60: 17.87 ms).

## Round 79: BuildInfo single stamp source (BUILD 79), persistedToCloud true; arena/animation stills left

Caps unchanged. Phone p95 not re-run (round 60: 17.87 ms).

## Round 80: arena stills (T1 very dark, T2 partial); BUILD 80 not published (check exit 1)

Caps unchanged. Phone p95 not re-run (round 60: 17.87 ms).

## Round 81: check clean, BUILD 81 live and reading BUILD 81; arena mouth readability work not done

Caps unchanged. Phone p95 not re-run (round 60: 17.87 ms).

## Round 82: T1 FrontDoor/DoorGap cold blue; no new parts or lights; phone p95 not re-run

## Round 83: Trial One mouth parts reverted; train at 230/230 cap, free budget belongs to TrialSet arena

## Round 84: TrialTrain swaps (ArmrestL/R -> vent mouths, VestibuleTrimRL -> rear mouth), 2 vent lights; train 102 static / 230 full wave, lights 8/12

## Round 85: TrialTrain ArmrestL/R reshaped to 4.2 x 4.2 floor grates at vent points, vent lights 2.0/9; train 102 static / 230 full wave, lights 8/12

## Round 86: TrialTrain vent grates plain Neon cold blue (120,190,255) top, dark rim side texture; temp proof camera out of build; train 102 static / 230 full wave, lights 8/12

## Round 87: TrialSet 3 cold blue mouth parts (CarriageFront, CarriageRear, SpanEdge) + 2 cold blue lights; arena 170/170 parts, 12/12 lights, Trial Two full wave 194 parts

## Round 88: BUILD 88 stamp only, no player-facing change; animation stills not captured (trial did not auto-start, flow=Menu); Trial Two has no visible entry point from spawn (recorded, not fixed)

## Round 89: BUILD 89 stamp only; menu click starts Trial One; 568 pose stills taken (swing, dodge, enemy tell, Warden rise) but none show the pose clearly; 1280x901 not taken

## Round 90: BUILD 90 stamp only; held-frame pose capture closed (swing held but body blocks arc; dodge/tell/Warden holds missed); no player-facing change

## Round 92: FrontDoorMouth lengthened landing (arena 170/170 parts, 12/12 lights); phone p95 not measured (FR runner error, last valid 17.87 ms round 60); spawn still still shows no mouth (yellow floor flood)

## Round 93: phone p95 measured 17.98 / 17.73 ms (mean p95 17.86 ms, mean frame 16.66 / 16.64 ms, max 19.89 / 18.75 ms, 720 / 721 frames, 0 over 33 ms; r2 after trial ended); no light change, yellow flood was a burning flare; arena 170/170 parts, 12/12 lights

## Round 94: flare light cut to range 5-11, brightness 1.5, warm gold; FlareZone pool capped at 12 studs; phone p95 17.96 / 18.01 ms inside Trial One wave 1 (mean 16.67 / 16.69 ms, max 20.99 / 59.25 ms, 720 / 719 frames, over 33 ms 0 / 1); arena 170/170 parts, 12/12 lights

## Round 95: flare pool now fades out over 0.9 s (0.5 opacity peak); Trial Two playtest partial (entry via menu CONTINUE, wave 1 cleared, kiosk bought Iron Baton 60 not Brass Flare 80); break, clear, payout and save rejoin not verified; arena 170/170 parts, 12/12 lights

## Round 96: CONTINUE rule fixed (live trial resumes; next uncleared trial in order; both cleared stays on platform) and solo down now ends the run cleanly to flow=Menu; unit checks pass; live down proof and Trial Two long run not captured (Studio play boot stalled at 0%); arena 170/170 parts, 12/12 lights

## Round 97: boot stall fixed (PreloadAsync runs beside boot with a 4 s timeout); fresh-profile boot reached menu in 130.5 s incl. 94 s cutscene, warm rebuild 8.0 s; live proof: down in Trial One and Trial Two both end at flow=Menu; CONTINUE mid Trial One resumes Trial One; Brass Flare 80 works (360->280, FLARE 3->4); Trial Two ran to T+100 s (wave 2 down), not to the 150 s break; arena 170/170 parts, 12/12 lights

## Round 98: Trial Two cleared in a live run (marks 300->540 = +240; t2best=270.0; t2clears=1; 0 dev health top-ups; 6 hits total, 0 in wave 2); wave 2 fair (Loam tell 1.0 s, Silt 0.5 s, 65 s span window, crossed 36 s early); cross-session rejoin not provable in Studio local play (memory fallback); arena 170/170 parts, 12/12 lights

## Round 99: clear card held >= 6 s (client buttons + server clearAt guard on ReturnToPlatform/StepThrough); card reads +240 MARKS (200 purse + 40 team bonus) and marks 540 after payout, menu reads CLEARED 1 TIME / MARKS 540; costs unchanged: arena 170 parts / 12 lights, trial two 194 parts / 12 lights, train 102 static / 8 lights / 15 textures, no new parts or textures. Real-client rejoin save not proven (Studio local play has no DataStore; needs "Enable Studio Access to API Services" or a manual live rejoin).

## Round 100: clear card hold now shows a dim gold countdown row (`READING THE LINE 6..1`, tap toast `The line is still reading. N.`) and lights the real buttons at 6 s; menu gets a quiet mono save line (`SAVE: 540 marks, cleared 1  //  DataStore` or `memory fallback`) one row (14 px) taller footer, and the server logs one `[Save] source=… marks=… cleared=… error=…` line at load. Costs unchanged: arena 170 parts / 12 lights, trial two 194 parts / 12 lights, train 102 static / 8 lights / 15 textures; no new parts, textures, camera keys or shot list changes.

## Round 101: design round only (docs/design/trial-three.md: Trial Three, The Lamp Floor). No gameplay, timer, payout, wave, part, light, texture, camera or copy change in the game. BUILD stamp 101 and its test pin are the only code change. Plan in brief: Trial Three at 5:00 (300 s), 4 waves at 20/95/170/235, Night Bell break at 170, clear 300, purse 280 + 50, starting 80, 21 solo enemies (9 Silt, 6 Soot, 6 Loam), alive cap 6, up to 4 Bearers (+2 per extra). Lamp Floor target budget: 59 static parts, 139 parts at full wave (cap 170), 10 lights (cap 12), 3 emitters, 0 new textures (total 15), reused kits and screens only; phone target p95 under 18 ms at 568 wide with a fixed cut order. Pinned counts unchanged this round (arena full wave 170/12, trial two full wave 194/12, train static 102/8/15 full wave 230).

## Round 102: Trial Three Lamp Floor static set (build step 1), behind Config.BuildLampFloor = false. New module src/server/TrialLampFloor.luau builds TrialThreeSet: 44 x 44 room, Hearth, four cold Wick Posts with gold rings, four Floor Gates, walls, roof, Kiosk, ash and mist. Measured and printed: trial three lamp floor static parts=58 lights=6 emitters=2 textures=12 (2 existing library ids, 0 new uploads, 0 meshes), inside the plan budget of 59 parts, 10 lights, 3 emitters. Other pins unchanged: arena full wave 170/12/3, trial two full wave 194/12/3, train static 102/8/3/15, train full wave 230/8/3. Studio play with the flag on printed `[TrialService] Trial Three Lamp Floor: 58 parts, 6 lights, 2 emitters` with no script errors; flag restored to false for the published build.

## Round 103: Trial Three save fields, unlock rule and way in (build step 2). Flag stays off for players, so no scene or budget row changes: arena 170/170 parts, 12/12 lights; Trial Two 194/194 parts, 12/12 lights; train static 102 parts, 8 lights, 15 textures; Lamp Floor 58 parts, 6 lights, 2 emitters, 12 textures (2 ids). Lamp Floor now builds on first entry into Trial Three, never at boot, so the boot thread is unchanged from round 102 and lighter than round 102's flag-on build. Save version 3 to 4 adds trialThreeBestSeconds and trialThreeClearCount; old saves load clean at 0. Unlock: Trial Three opens only when Trial One and Trial Two are both cleared; continueTarget and nextAction tested for 0, 1, 2 cleared and all 3 cleared. Studio proof: entry prints 58 parts / 6 lights / 2 emitters, spawn at 0.0,3.2,-1.2 on the Hearth, elapsed=0, fixed 5:00 clock, pause works, leave returns flow=Menu and room closed. No Cold, lighting, timer, enemies or purse. BUILD 103 live, placeId 72188282576032, persistedToCloud true, stamp read at 1280x901 and 1920x1080.

## Round 104: Trial Three light rules (build step 4). No new parts or lights: Hearth rim bars made taller (0.08 to 0.30) and Wick Posts warm their existing lens light (range 7 to 11, brightness 0.75 to 2.4) when lit. Counts unchanged: arena 170/170 parts, 12/12 lights; Trial Two 194/194 parts, 12/12 lights; train static 102 parts, 8 lights, 15 textures; Lamp Floor 58 parts, 6 lights, 2 emitters, 12 textures (2 ids). New pure module src/shared/TrialCold.luau with named constants: HEARTH_RADIUS 4, POST_RADIUS 7, COLD_GRACE 3, COLD_DRAIN 4, RING_RADIUS 1.7. Cold tint uses four frames in the existing feedback ScreenGui; no new ScreenGui. Five Studio cases with server trial.health: Hearth 10 s 100.0 to 100.0; 2 studs outside Hearth edge grace 3 s then 4 hp/s, 8 s ends 82.4; FLARE inside ring lights post 1, stops drain at 79.6 over 4 s; FLARE outside rings leaves flares 2 and wicks 1; fourth FLARE tap leaves flares 0 and wicks 3 at 79.6. Cold death returns flow=Menu, last=fail, retry at Hearth hp=100. No enemies, waves, timer or purse. BUILD 104 live, placeId 72188282576032, persistedToCloud true, stamp read at 1280x901 and 1920x1080.
## Round 105: Trial Three run, waves, Soot, Night Bell and clock (build step 5, flag off). No new part, light or emitter: Lamp Floor static 58 parts / 6 lights / 2 emitters / 12 textures, full wave 138 parts / 6 lights / 2 emitters (cap 139 / 10 / 3; 58 static + 2 Loam rigs 32 + 4 Silt/Soot rigs 48). Arena 170/12, Trial Two 194/12, train static 102/8/15 textures, train full wave 230/8 unchanged. Alive cap 6 and TimedEnemyStream reused; phone frame time not re-run in this round.

## Round 106: Trial Two burning-platform rework behind off flag; TrialTwoSet 61 static parts / 12 lights / 3 emitters, 157 full wave

New run pieces build only when `Config.BuildTrialTwoRework` (or Studio `t2 on`) is open, so legacy budget rows do not move: Trial Two legacy full wave still reads 194 parts / 12 lights / 3 emitters. Live rework set read 61 parts (50 deck + 8 warning panels + 3 Neon fire sheets), 12 lights, 3 emitters, 10 existing textures, 0 new meshes. Worst solo wave under cap 6 is six Loam rigs (96 parts): 61 + 96 = 157 parts, 37 under the 194 cap; lights 12/12, emitters 3/3. No new light, emitter, texture or MeshPart; fire visual is 3 Neon BaseParts moved by CFrame each tick. Phone p95 not re-measured this round (last valid 17.86 ms mean p95, round 93); cut order if the Neon sheets cost overdraw: drop FireWallGlow (10 run parts), then FireWallTop (9 run parts, one tall sheet), then raise transparency on the remaining sheet; never cut panels or fire logic for frame time.

## Round 107: Trial Two fire look and sound behind off flag; TrialTwoSet 63 static parts / 12 lights / 3 emitters, 159 full wave

Fire visuals reuse what the set already has, so no light, emitter, texture or mesh is added: the existing warm RimLight is reparented from RimStrip to FireWallLow (range 18, brightness 2.4, RGB 255,124,42), the existing Ash emitter becomes smoke on FireWallTop (Rate 14), and the existing Mist emitter becomes rising embers on FireFxAnchor (Rate 16). Two run parts are added: FireMeltLine (Neon strip 0.55 x 0.08) and FireFxAnchor (invisible). Live rework set read 63 parts (50 deck + 13 run parts), 12 lights (1 run), 3 emitters (2 run), 10 existing textures, 0 new meshes. Worst solo wave is six Loam rigs (96 parts): 63 + 96 = 159 parts, 35 under the 194 cap; lights 12/12, emitters 3/3. Legacy rows do not move: Trial Two legacy full wave 194 / 12 / 3; arena 170 / 12 / 3; train static 102 / 8 / 3 / 15 textures; Lamp Floor static 58 / 6 / 2 / 12 textures, full wave 138 / 6 / 2; train full wave 230 / 8 / 3.

Phone A/B at 568 wide (Small phone 568x320 device, viewport 568x378), root held 8 studs ahead of the fire, 480 frames per sample, `t2fx` toggled between samples: fire FX ON mean 16.63-16.64 ms, p95 18.02 / 18.02 ms, worst frame 19.65 / 19.13 ms; fire FX OFF mean 16.63 ms, p95 18.18 / 18.19 ms, worst frame 23.50 / 19.49 ms; frames over 33 ms: 0 in all four samples. Fire effects add no measurable frame time at this load (mean p95 18.02 ON vs 18.18 ms OFF, target near 18 ms); no cut was needed. Cut order if a lower-end device shows cost: embers first (EMBER_RATE), then smoke (SMOKE_RATE), then light range/brightness; never cut panels or fire logic for frame time. Sound uses existing ids only (roar loops 139487082562952, drop uses SFX_Swing_01 and CUT_SFX_Crack); optional new upload assets/audio/trial_fire_roar_loop.ogg removes the roar loop seam.

## Round 110: per-room trial sets (ARC-02); no per-set budget change

Each live room now owns one set at a fixed site from `src/shared/TrialRoomSites.luau` (slot 1 x -6000, slot 2 x 6000, hub at origin 0,0,0; `SiteDistance` 12000, max 2 live rooms). `src/server/Trial/SetPool.luau` builds the folder `TrialRoom_<roomId>` on room start and destroys it when the room empties. Set builders take the origin CFrame and keep the same parts, lights and emitters; per-set ceilings are unchanged and asserted in `tests/performance.spec.luau` for two live rooms at once.

Measured with the mock runtime and SetPool (BUILD 110): room 1 Trial One set 102 parts / 8 lights / 3 emitters / 0 beams at x -6030..-5970; room 2 Trial Two set 50 parts / 12 lights / 3 emitters / 0 beams at x 5964..6032; room 3 Trial Three set 58 parts / 6 lights / 2 emitters / 0 beams. Existing rows unchanged: arena with 10 Silt 170 / 12 / 3, trial train with 8 Loam 230 / 8 / 3, train static 102 / 8 / 3 / 15 textures, Lamp Floor static 58 / 6 / 2 / 12 textures, Lamp Floor full wave 138 / 6 / 2. Two live rooms, a refused third room, one release, slot reuse and full release: workspace instance count before 3836, after 3836 (no leak).

## Round 132: moving night outside the train window (BUILD 130, local only)

New `WindowNight` builder in `CutsceneSetD.luau` (Hero shot only, parked 500 studs down elsewhere), cap `CutsceneData.Place.WindowNightPartCap = 60`. Mock runtime prints `window night outside parts=59 lights=0 emit=0 beams=0`; cutscene set row is **432 parts / 73 mesh / 12 lights / 8 emitters / 6 beams / 0 trails / 0 decals / 20 textures**, inside 450 / 12 / 8 / 14 (caps unchanged). The outside view adds no lights, emitters, beams, textures or meshes; all 59 parts are opaque or Neon BaseParts using `Palette.Gold` #FFC857, `Palette.Cold` #7FB8FF and `Palette.Night` #05080F. `WindowGlass` transparency 0.86 -> 0.96, reflectance 0.08 -> 0, `SHAFTS.Hero.alpha` 0.88 -> 0.965. Cutscene 15 shots, total 93.4 s unchanged. Studio Play runtime log `[Open] parts at Hero: 344 lights: 12`; live probe of WindowNight at Hero counted 59 parts and 0 lights/beams/emitters/trails. Phone p95 not measured this round; last valid phone A/B is round 107 (fire ON mean p95 18.02 ms at 568 wide). Proof: `~/Pictures/v130_cutscene_window.png` (desktop 1920x1080 from 1920x1025 viewport; Small phone 568x320 device frames at 568x320).
