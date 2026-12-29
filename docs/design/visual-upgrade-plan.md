# Meridian visual upgrade plan

Plan only. No code changes. Built on [roblox-visual-references.md](../research/roblox-visual-references.md) and the current opening in [cutscene-opening.md](cutscene-opening.md).

Goal: make the MERIDIAN opening and the world look like the best modern Roblox games, and still run on phones. The cutscene code in `src/client/Cutscene` is being tuned on Dwij's PC right now, so this plan adds to it, it does not replace it. Every change below is sized **cheap**, **medium** or **big**, and fits the existing data-driven design (`CutsceneData` for timings and tuning).

No Roblox asset IDs and no sound IDs are written here. Every mesh and texture is made in the repo with free tools (Blender, Python, resvg). The mesh and texture IDs get pasted in Studio, as with Toll today.

## 1. The look in one line

**A cold, wet, deep blue city at night. Gold is the only warm light. White paper pages and shards are the only moving light in the sky.** Empty blue sky and haze do the heavy lifting. Detail is concentrated on what the camera is close to.

Why this matches the ORV clips: the best ORV screens have one cold base, one accent colour, one moving motif, and lots of negative space. The present cutscene already has the colours. It needs more depth, more sky, and more close-up detail.

## 2. Colour and lighting grade

Colors come from `Palette` (`StarGold #FFC857`, `Paper #F5F1E8`, `CyanHolo #4FC3F7`, `Cobalt #1B3B8B`) plus the deep blues below. No ORV fan hex values.

### 2.1 The grade table

| Layer | Setting | Value | Why |
| --- | --- | --- | --- |
| Global | `LightingStyle` | `Realistic`, `PrioritizeLightingQuality = true` | Sharp light. Roblox falls back to Soft on weak phones by itself. |
| Global | `ClockTime` | 21.1 | The 21:07 line time. Low light angle. Sky and moon come from our own Sky object. |
| Global | `Ambient` | `8, 12, 22` | Cold, dark fill. Never pure black, so shapes still read. |
| Global | `OutdoorAmbient` | `24, 38, 64` | Deep blue night sky fill. |
| Global | `Brightness` | 2.0 | Enough to light the city; the grade pulls it dark. |
| Global | `EnvironmentDiffuseScale` | 0.6 | Sky colour bleeds into the world. |
| Global | `EnvironmentSpecularScale` | 0.9 | Wet and metal surfaces reflect the sky. The single biggest "wet" lever. |
| Global | `ExposureCompensation` | -0.2 | Keeps highlights from washing out. |
| Sky | Cube faces | Own 6-face night sky, `CelestialBodiesShown = false`, `StarCount = 0` during City | No default sun or moon. Dark navy at the horizon, near-black at the top. Stars are watchers only. |
| Atmosphere | `Density` | 0.36 | Enough haze to separate three depth layers. |
| Atmosphere | `Offset` | 0.22 for City flyover (endless, blended horizon), 0.4 for HarbourDark (clear silhouette against watcher sky) | Same object, two moods, tweened per shot. |
| Atmosphere | `Color`, `Decay` | `#1B2A44`, `#0A1220` | Blue-grey haze, dark feet. |
| Atmosphere | `Haze` 1.6, `Glare` 0.1 | | Soft glow at the horizon. Kept low. |
| Atmosphere | `StartDistance` | 60 to 120 | Keeps the train and platform crisp, haze only in the distance. |
| ColorCorrection | `Saturation` | -0.15 | Cold and restrained. |
| ColorCorrection | `Contrast` | 0.12 | Crushes the blacks a little. |
| ColorCorrection | `TintColor` | `#D6E4FF` | Cool cast over the whole frame. |
| Bloom | `Intensity` 0.35, `Size` 0.6, `Threshold` 0.86 | | Only gold, cyan and bright windows bloom. |
| DepthOfField | `FarIntensity` 0.25, `FocusDistance` on the phone | Hero shot only | See the phone, lose the carriage behind it. |
| SunRays | Off | | Over-used, costs frames. The gold window does our glow. |
| Tonemapper | `ColorGradingEffect` | Default, or a low strength custom | One consistent contrast curve. |

### 2.2 The four light colours

| Light | Colour | Where | Range | Shadows |
| --- | --- | --- | --- | --- |
| Cold key | `#BFD8FF` to `#FFFFFF` | Phone screen, cyan door seal, tunnel streaks | small | off |
| Cold fill | `#2E4E7E` | Carriage ceiling rows and platform lamps | 10 to 14 | off |
| **Gold, the only warm light** | `#FFC857` | Gold window, Toll, hero phone edge, the one gold lamp on the platform | 8 to 16 | off |
| Danger or signal | `#FF3B4E` only if a trial beat needs it | not in the opening | | |

### 2.3 Wet surface rules

- Water: near-black base, `SmoothPlastic` or a glossy material, high reflectance. Fake reflection streaks below every lit window band. Streaks die with their district.
- Platform: dark wet concrete. One long sheen strip picks up the platform lamps. Two or three flat puddle parts with `Glass` material just above the surface.
- Train shell: charcoal with a clear coat look. The rust orange stripe stays, desaturated.
- No surface gets more than one fully transparent layer over it. Overdraw is the real cost.

## 3. Shot by shot

Each row: what changes, size, and the phone cost added. "Set" means `CutsceneSet` (exterior), "Carriage" means `CutsceneCarriage` (interior), "Scene" means lighting and updates in `CutsceneScene`, "UI" means `CutsceneUI`.

| # | Shot | Upgrade | Kind | Size | Cost |
| --- | --- | --- | --- | --- | --- |
| 0 | Title (0.0 to 4.2) | A second layer behind MERIDIAN: 12 white page shards drifting slowly down behind the title, very low opacity, plus a thin gold rule drawing in from the centre. Title eases in with a small vertical rise. | UI | cheap | 12 2D frames or 1 atlas image. Negligible. |
| 1 | City (4.2 to 12.2) | (a) Three depth rings: far skyline silhouette mesh, mid district towers, near quay and viaduct. (b) `Atmosphere.Offset` 0.22 and `StartDistance` 80. (c) Dynamic `Clouds` layer, cover 0.45, dark blue-grey. (d) Moving rain sheets in the air (two long, faint scrolling planes across the harbour). (e) A row of page shards and mist over the water. | Set + Scene | medium | Far ring is one mesh, one draw call. Clouds cost is engine-side. Two emitters added. |
| 2 | Arrival (12.2 to 20.2) | (a) Platform gets wet sheen, puddles, a canopy edge with a rain drip line, two lamp cones made from particles. (b) Train shell becomes Blender mesh (rounded nose, roof curve, proper window cutouts). (c) Headlight: one SpotLight plus a soft cone of `LightInfluence` particles. (d) A faint reflection of the train in the puddles. | Set + meshes | medium | One SpotLight (have it). Particle cone adds 1 draw call. Mesh saves parts. |
| 3 | Dive (20.2 to 23.4) | (a) The dive pushes through a burst of page shards and rain spray. (b) A short speed streak: 3 beam trails from the camera corners, drawn for 0.6 s. | Set + VFX | cheap | 3 beams for under 1 s, one-shot `Emit(20)`. |
| 4 | WindowIn (23.4 to 27.0) | (a) A shallow `DepthOfField` during the pass through glass. (b) A glass hit: 6 small bright particles and a tiny FOV bump at `GlassCross`. (c) Window frames and glass edges get detail meshes. | Scene + Carriage | cheap | DoF only 1.5 s. |
| 5 | Hero (27.0 to 34.5) | (a) Interior depth: window frames, overhead luggage rails, hanging straps (instanced mesh), seat edge trim, grab poles. (b) A soft cold fill from the window behind the avatar, plus the phone point light on the face. (c) Phone screen gets a thin glass edge highlight and a tiny float animation. (d) A slow dust mote emitter in the phone light. | Carriage | medium | About 6 new instanced meshes, 1 emitter at rate 12. |
| 6 | Tunnel (34.5 to 42.5) | (a) Tunnel wall mesh with repeating ribs instead of flat walls, so the streaks have depth. (b) Streak lights shift from warm to cold as rows die. (c) FOV narrows slightly through the blackout. (d) Blackout: a single frame of near-black, not full black, so the eye keeps the car. | Carriage + Scene | cheap | Same parts, fewer than now. |
| 7 | HarbourDark (42.5 to 51.0) | (a) The watcher sky is the hero. 46 lights stay, but add a faint dot glow behind each (one shared particle emitter, `LightInfluence` off, slow pulse off). (b) A thin dark cloud band adds silhouette depth. (c) A last reflection streak in the water dies with the last district. (d) `Atmosphere.Offset` tweens up to 0.4 so the sky darkens behind the lights. (e) A single white page shard drifts past the window. | Carriage + Scene + VFX | medium | +1 emitter, no new parts. |
| 8 | StopPA (51.0 to 57.5) | (a) Door seal strip goes from flat cyan to a thin emissive mesh with a small glow. (b) One conditional light pulse in the car when the PA speaks. (c) Subtitle uses the same gold rule and mono font as the window. | Carriage + UI | cheap | None. |
| 9 | WindowOpens (57.5 to 66.5) | (a) 3D gold frame on the glass (thin Blender mesh, one atlas) instead of the 2D pane border only. (b) 12 white page shards rise behind the glass and hold still. (c) Gold sparks settle and fade. (d) One gold `PointLight` plus a faint warm `Beam` from the seam. | UI + Carriage + meshes | big | One beam, one emitter at rate 20 while open. |
| 10 | Toll (66.5 to 75.5) | (a) Toll uses the Blender mesh (already built, 222 faces). (b) A small ring of 6 page shards orbits slowly and stops when he stops. (c) Gold sparkle stays a one-shot burst. (d) The rack gets a damp gold reflection under Toll. | Carriage | medium | One mesh, one emitter. |
| 11 | Release (75.5 to 79.5) | (a) The gold glow dies in reverse, the shards fall and fade, the window folds. (b) A final single white page drifts across the last frame before the fade. | UI + Carriage | cheap | None. |

### 3.1 What each shot must not do

- Do not fill the sky with stars. Watchers must feel like eyes, not a starfield.
- Do not add a second warm light source. One gold light family only.
- Do not stack Bloom, DoF and SunRays at once. Pick one hero effect per shot.
- Do not put small text on screen that needs reading during a moving shot. Only the phone and the window are read.

## 4. Meshes made in Blender

Free tool. Script pattern is already in `blender/cutscene_assets.py` (Blender 4.5.9 headless). One material per mesh, one shared atlas, low poly, flat shaded where possible. Face counts are faces, triangle count is about 2x for quads. Budgets are per unique mesh, before instancing.

| Mesh | Unique tris | Instances | Why | Size |
| --- | --- | --- | --- | --- |
| Skyline tower module A to D | 120 to 240 each (4 modules) | 28 total | Rounded roof, setback, rooftop water tank, lit window grid. Reads as a city, not boxes. | medium |
| Far skyline silhouette ring | 600 total (one mesh) | 1 | The "reads huge" far layer. No windows, only silhouettes. | medium |
| Crane | 180 | 3 | Lattice leg and jib. One of the best scale cues on a harbour. | cheap |
| Viaduct deck segment | 140 | 6 | Curved deck edge, railings, piers as separate 60-tri parts, 10 of them. | medium |
| Train car shell | 700 per car | 3 | Rounded nose, curved roof, real window cutouts, door seams. Replaces about 50 parts per car. | big |
| Seat bench | 90 | 8 | Rounded cushion, backrest angle, legs. Currently plain blocks. | cheap |
| Hanging strap and pole | 24 | 16 straps, 4 poles | The single most "train" detail in the ORV clip. | cheap |
| Window frame | 60 | 8 | Gives the window row depth from outside and inside. | cheap |
| Gold window frame (3D) | 160 | 1 | Thin mitred gold frame around the glass. Matches the 2D UI style. | medium |
| Floating page shard | 8 (a bent plane) | up to 40 | The moving white motif from the ORV Blox screen. Two variants. | cheap |
| Toll | 448 (built) | 1 | Already made. Import as is. | done |

**Total added geometry:** about 8,000 to 12,000 triangles at most, plus instancing. Well inside the phone budget.

**Face rules for the Blender scripts:**

- No bevel modifiers over 2 segments. One segment is enough at phone distance.
- No smoothing on flat faces. Smooth only cylinders (poles, straps, crane legs).
- Join all parts of one module into one mesh with one material.
- Export GLB. Import in Studio with World Forward = Front, World Up = Top, Scale Unit = Stud.
- Name each mesh `Mrd_<piece>` so the ID table is easy to keep.

## 5. Textures from the atlas

One shared texture atlas for all cutscene meshes. Current `assets/cutscene/toll_atlas.png` is 256 px with 4 blocks. Extend the builder to one `assets/cutscene/meridian_cutscene_atlas.png` at **1024 x 1024** with these regions:

| Region | Content | Size in atlas |
| --- | --- | --- |
| Toll | 4 colour blocks (keep) | 256 x 256 |
| Train shell | Charcoal body, rust stripe, window band, door seam | 512 x 256 |
| Tower window grid | 8 x 16 lit and unlit windows, two brightness rows | 256 x 256 |
| Seat fabric and metal | Charcoal fabric, worn edge, cold metal pole | 128 x 128 |
| Paper page | White paper with faint grey linework, one creased variant | 128 x 128 |
| Gold trim | Gold with a soft vertical gradient for the frame and rack edge | 64 x 64 |

Rules:

- One material on all cutscene meshes. Same mesh and same material batch into one draw call.
- Keep the atlas at 1024, not 4096. Our objects are small on screen.
- Texture streaming: an atlas is fine here because the meshes that use it are instanced and on screen together.
- The rain streak texture (`assets/cutscene/rain_streak.png`) stays separate because it is a particle, not a mesh.
- No download, no paid texture. All drawn in Python (Pillow) or resvg.

## 6. Particle and beam work

Small, few, and event-driven. On phones, a rate above 100 per second per emitter is capped by the engine, and every emitter and beam is a draw call. Use `:Emit(n)` bursts for one-shots. Scale counts by `UserSettings():GetService("UserSettings"):GameSettings.SavedQualityLevel`.

| Effect | Where | Method | Rate or count | Draw calls |
| --- | --- | --- | --- | --- |
| Rain | City, Arrival, Dive | 1 camera-parented emitter, stretched streak texture | 150 desktop, scale to 100 on low quality | 1 |
| Splash | Platform ground | 1 emitter, short lifetime | 36 | 1 |
| Platform lamp cones | Arrival | 2 `LightInfluence` particle emitters with a noise texture, not beams | 12 each | 2 |
| Rain sheets | City | 2 long faint scrolling planes over the harbour | none | 1 shared texture |
| Page shards in air | City, HarbourDark, WindowOpens | Instanced mesh parts moved by CFrame, plus 1 low-rate emitter for tiny paper dust | 40 parts, emitter rate 6 | 2 |
| Page burst on Dive | Dive | One-shot `Emit(18)` | 18 | 1 |
| Gold seam and window glow | WindowOpens | 1 gold PointLight and 1 short `Beam` with a gradient texture | 1 beam, 1 emitter at 20 while open | 2 |
| Toll sparkle | Toll | One-shot bursts `Emit(24)` twice | 2 bursts | 1 |
| Dust motes | Hero | 1 emitter inside the phone light | 12 | 1 |
| Tunnel streaks | Tunnel | Keep the 14 Neon streaks as parts. No beam. | 14 parts | existing |

Caps for the whole cutscene:

- No more than **10 particle emitters** alive at once.
- No more than **4 beams** alive at once.
- No more than **6 light objects** (PointLight or SpotLight) alive at once, all `Shadows = false` on phones.
- No semi-transparent part stacks. Two layers at most over any pixel.

## 7. Phone budget per shot

Target hardware: a midrange Android phone and a recent iPhone. Design target: **60 FPS in the emulator on a modern phone profile, never below 30 FPS on low quality**. Roblox staff whole-scene targets for 60 FPS are 500,000 triangles and 500 draw calls. The cutscene stays far below that.

Current baseline (first pass, not measured): about 380 parts, 5 or so lights, 2 emitters, 1 DoF, 1 Bloom, 1 ColorCorrection.

| Shot | Part or mesh count | Triangles (target max) | Draw calls (target max) | Emitters | Lights | Post | Target FPS |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Title | 1 UI layer | 0 | 1 | 0 | 0 | 0 | 60 |
| City | ~80 | 40,000 | 70 | 3 | 0 | Bloom, ColorCorrection, Atmosphere, Clouds | 50 to 60 |
| Arrival | ~90 | 35,000 | 70 | 3 | 3 (2 lamps, headlight spot) | same | 50 to 60 |
| Dive | ~90 | 35,000 | 72 | 3 | 3 | same, DoF on at end | 55 |
| WindowIn | ~80 | 30,000 | 65 | 1 | 2 | DoF, Bloom, ColorCorrection | 60 |
| Hero | ~85 | 30,000 | 65 | 2 | 2 | DoF, Bloom, ColorCorrection | 60 |
| Tunnel | ~70 | 25,000 | 55 | 0 | 2 | Bloom, ColorCorrection | 60 |
| HarbourDark | ~110 | 35,000 | 75 | 2 | 1 | Bloom, ColorCorrection, Atmosphere (Offset 0.4) | 55 |
| StopPA | ~85 | 30,000 | 65 | 0 | 2 | Bloom, ColorCorrection | 60 |
| WindowOpens | ~95 | 33,000 | 75 | 2 | 2 | Bloom, ColorCorrection | 55 |
| Toll | ~95 | 33,000 | 75 | 2 | 2 | Bloom, ColorCorrection | 55 |
| Release | ~85 | 30,000 | 65 | 1 | 2 | Bloom, ColorCorrection | 60 |

Worst case is HarbourDark at about 75 draw calls and 35,000 triangles, against a scene budget of 500 and 500,000. Headroom is large. The real risk is not triangle count but per-frame transparency, light count, and the opening build time (see section 9).

## 8. What to measure in Studio on a device emulator

Do this on the PC after the playtest tuning settles. Record each number per shot.

| Check | How | Pass |
| --- | --- | --- |
| FPS in each shot | Studio Test > Device, pick a phone profile. Run the cutscene. Note FPS per shot. | 60 on the modern phone profile, 30 or more on the lowest profile. |
| Triangles and draw calls | Studio settings, show rendering stats, or Scene Analysis. | Under the table in section 7. |
| MicroProfiler | `Ctrl+F6` in playtest. Look at `updateParticles`, dynamic parts, and the shadow passes. | No single tag over about 4 ms. |
| Memory | Task Manager in Studio, memory tab. | Under 1.3 GB total. Cutscene should add under 150 MB. |
| Build hitch before the title | Time from `play()` to title visible. | Under 1.0 s. If longer, build the interior during the title. |
| Low quality run | Set graphics quality to 1. Run again. | Still readable. Bloom and DoF are gone; shapes hold up. |
| Heat and battery | Real phone, 2 minutes of the cutscene looped. | No thermal throttle in 2 minutes. |
| Frame time in HarbourDark | Watch during watcher waves. | No spike when the 46 lights appear. |
| Text readability | Emulated small phone, then real phone. | Phone lines and window lines readable without zoom. |
| 4:3 and ultrawide | Device emulator sizes. | Gold window, Toll and subtitle do not overlap. |

If a shot drops frames, the order of cuts is: rain rate first, then the page shards, then the far skyline ring, then Bloom size. Do not cut the watcher lights or the hero phone text. They are the story.

## 9. Build order and risk

**Do first, in this order:**

1. **Lighting grade pass** (cheap). The grade table in section 2, Atmosphere, Sky and ColorCorrection values, tuned per shot. It is data only, it lifts every shot at once, and it needs no new assets.
2. **City depth and wet look** (medium). Three rings, clouds, `StartDistance`, wet sheen and puddles. This is the shot that says "this game looks great" in the first 8 seconds.
3. **Toll and seat detail meshes** (medium). The existing Toll mesh, seat bench, straps, window frames. This is what the camera is closest to for 40 seconds.

Then: the gold window frame and page shards in the sky, then the train shell, then the last particle touches.

**Risks:**

- Adding Atmosphere and Clouds adds engine cost on the lowest phones. Test low quality before shipping.
- Dynamic `Clouds` renders faint without Atmosphere. Keep both.
- Page shards are small bright objects. Too many read as snow. Keep them under 40.
- `DepthOfField` on a phone can look like blur on the whole scene. Keep `FarIntensity` at 0.25 or less.
- A 3D gold frame that does not line up with the 2D window UI looks worse than no frame. Either replace the 2D border or skip the mesh.

## 10. Files this touches when built

No code is changed in this turn. When the plan is built, the likely files are:

| File | Change |
| --- | --- |
| `src/shared/CutsceneData.luau` | New tuning values, new asset slots for the atlas and meshes, optional per-shot grade values |
| `src/client/Cutscene/CutsceneScene.luau` | Grade per shot, quality scaling, new emitters |
| `src/client/Cutscene/CutsceneSet.luau` | Skylines, cranes, wet surfaces, mesh use with part fallback |
| `src/client/Cutscene/CutsceneCarriage.luau` | Seats, straps, frames, tunnel ribs, page shards, watcher glow |
| `src/client/Cutscene/CutsceneUI.luau` | Title shards, gold frame, subtitle style |
| `blender/cutscene_assets.py` | New mesh builders with face budgets |
| `blender/make_cutscene_atlas.py` | One 1024 px atlas |
| `docs/design/cutscene-opening.md`, `part2` | Update the set, asset and budget sections |

Every mesh keeps a part-based fallback until its ID is pasted in `CutsceneData.AssetIds`, so the cutscene never blocks on an import.

## 11. The world outside becomes the novel

New cutscene beats Dwij asked for. **Not built this turn.** This is the spec for the cutscene pass that comes after the PC playtest lands. The existing opening stays as is until then. When these are built, `CutsceneData.Total` grows from 79.5 s to about 99.5 s and `tests/cutscene.spec.luau` updates with it.

These beats follow the manhwa's shot structure with our own art. The outside world stops being a city and starts behaving like a page of *Nocturne*. Same grade as the rest of the opening: cold deep blues, gold as the only warm light, white page shards.

Where they go: **HarbourDark splits open.** After the watcher lights rise (the existing `WatchersRise1` to `3`), the train has stopped. The camera leaves the window and the next five shots play before `StopPA`. Then `StopPA` runs with the PA line, and `WindowOpens` now starts from the panel beat.

| # | Shot id | Length | Insert after | Size |
| --- | --- | --- | --- | --- |
| 7a | `StreetsOut` | 4.5 s | HarbourDark (after TrainStop) | medium |
| 7b | `Giant` | 6.0 s | StreetsOut | big |
| 7c | `StillWater` | 3.5 s | Giant | cheap |
| 7d | `WatcherRows` | 5.0 s | StillWater | medium |
| 7e | `Panel` | 2.5 s | StopPA (before WindowOpens) | big |

### 7a. StreetsOut (4.5 s)
- **Idea:** the city does not just switch off. It breaks.
- **Camera:** exterior, low on the wet quay under the viaduct. Slow dolly forward at 1.4 studs per second, FOV 50 to 44. The camera is 1.2 studs above the wet asphalt so the reflections fill the lower third.
- **What happens:**
  - 0.0 s: the last row of street lamps ahead of the camera dies from far to near. Warm sweeps to cold, then off. One lamp at the frame edge is the last gold light and dies at 1.8 s.
  - 0.6 s to 3.6 s: roads crack in three pulses. Each pulse is a thin cold-white `Beam` (or Neon seam) that races out from a drain cover, turns at 45 degrees, and branches. No dust, no debris. The seams glow cyan for half a second and then go dark.
  - 3.2 s: the water reflection streaks die with the lamps. Black water.
- **VFX:** 3 crack groups, each 4 to 6 thin seam parts, one-shot. 1 rain emitter continues. No new lights.
- **Phone cost:** about 20 small parts, 1 draw call per seam texture if shared. Fits inside the existing harbour exterior budget.

### 7b. Giant (6.0 s)
- **Idea:** something enormous stands up behind the bridge. Backlit. Eyes first.
- **Camera:** on the quay, low angle. Position tilts up from 4 to 22 degrees over 5 s, FOV 44 to 38, slight shake 0.03 that stops when the figure settles. The bridge deck crosses the lower third of the frame.
- **What happens:**
  - 0.0 s to 0.6 s: two cold-white points ignite in the dark behind the bridge. Nothing else moves. They are the eyes. This is the first beat the player sees.
  - 0.6 s to 3.0 s: the silhouette rises, backlit by the rain haze. A single large Blender mesh (far silhouette, 400 to 600 tris) slides up from behind the bridge, 80 studs tall, at z = -160. Its material is near-black matte. The backlight is one large, very faint cold `SpotLight` or a bright haze band behind it, not a lit front.
  - 3.0 s to 6.0 s: rain passes in front of it. The eyes stay open. One slow head turn of about 8 degrees toward the train. The silhouette holds still. No roar, no music hit until the eyes open.
- **VFX:** 2 Neon eye points with a small glow emitter each, 1 one-shot burst when they ignite (`Emit(8)`). Rain unchanged. A faint `Beam` backlight cone is optional; skip on low quality.
- **Scale recipe:** silhouette small on screen against a big sky, haze cutting its feet, nothing in front at its scale. That is what makes it read as huge.
- **Phone cost:** 1 mesh, 2 emitters, 1 light. Cheap.

### 7c. StillWater (3.5 s)
- **Idea:** the harbour stops moving.
- **Camera:** back inside the carriage, on the window. Slow push toward the glass, FOV 46 to 40. The glass has one thin reflection line.
- **What happens:**
  - 0.0 s to 1.0 s: the water's small wave parts stop animating. The fake reflection streaks freeze and sharpen to a mirror-still line.
  - 0.5 s to 2.5 s: the rain slows in the window view. Rain particles over the water drop from 150 to 20 per second and their lifetime stretches, so drops seem to hang for a frame. A few white page shards float past the glass, standing in for the rain.
  - 3.0 s: total quiet. The watcher lights are reflected in the still water as a second row.
- **VFX:** no new emitters. Lower rain rate with a tween. 3 shard parts.
- **Phone cost:** negative (fewer particles at the end).

### 7d. WatcherRows (5.0 s)
- **Idea:** the lights in the sky are an audience, and they are seated in rows.
- **Camera:** exterior, from the water line looking up at the sky over the bridge. Slow upward tilt 10 to 28 degrees, FOV 56 to 48.
- **What happens:**
  - The 46 scattered watcher lights stay, plus about 60 more in 4 to 5 clearly straight horizontal rows at increasing height, like a stadium or a bank of windows in the dark. They appear in 4 waves of one row each, 0.55 s apart.
  - Rows are evenly spaced and perfectly level. The stillness is the scare. Six lights blink once.
  - The giant's eyes sit above all rows and do not blink.
- **VFX:** about 60 Neon parts (cheap) in one folder, 4 wave timings. No emitters needed; reuse the existing glow emitter for the front rows. Hold still: no twinkle, no drift.
- **Phone cost:** about 60 small Neon parts, no lights. Under one draw call each only if they share mesh and colour; otherwise 60 small parts is fine. Measure in Studio.
- **Budget rule:** total watcher lights stay under 120. If a phone drops frames, cut the back rows first, never the front row.

### 7e. Panel (2.5 s)
- **Idea:** one beat of a manhwa page on screen before the gold window opens.
- **Camera:** static in the car aisle, FOV 40. The world dims behind the panel.
- **What happens:**
  - 0.0 s to 0.5 s: a full-screen paper panel slides in from the right like a page turn. Paper texture (warm white, `Paper`), a black ink border, screentone dots in the corners, one thin diagonal speed line group, and a small caption box: `CHAPTER 1,173 // THE NEXT STOP`. These are 2D `Frame` layers plus one paper texture from the atlas; no asset upload beyond the shared atlas.
  - The panel is built from 2D frames: paper base, ink border, screentone gradient, caption box, vote panel. Same door as the gold window UI, but paper instead of glass.
  - 0.5 s to 2.0 s: the panel holds. The gold seam starts to glow at the panel's centre without cutting it a corner. The panel peels away from the centre seam as the gold window opens behind it.
  - 2.0 s to 2.5 s: the paper tears along the seam and the gold window takes the screen. This replaces the old `SeamGlow` opening of `WindowOpens`.
- **Colours:** paper white `#F5F1E8`, ink `#14141A`, one gold accent only, screentone in cool grey-blue. No ORV fan hexes.
- **VFX:** 1 screentone texture (from the shared atlas or a generated PNG), 2D only.
- **Phone cost:** a handful of 2D frames, no 3D cost.

### Summary for the next cutscene pass
- New total: about 99.5 s across 17 shots (12 existing plus 5). Update `CutsceneData.Total`, the shot order list in `tests/cutscene.spec.luau` and the shot list table in `cutscene-opening.md` together.
- New meshes: far giant silhouette (400 to 600 tris), crack seam strip (24 tris, instanced 15). Both from the Blender script, both with a part fallback.
- New textures: screentone tile and paper tile in the shared atlas.
- New lights: 1 backlight. New emitters: 1 eye glow (one-shot bursts). Watcher parts grow from 46 to about 106.
- Nothing here touches `src/client/Cutscene` in this turn. The PC playtest and tune of the current 79.5 s cutscene finishes first.

## 12. Craft pass 3: references and what was taken from each

This pass made the loading screen, menu, cutscene beats, trial arena and trial
train read as hand-built. Only technique was copied: no assets, no logos, no
names from any source work.

### 12.1 Roblox cinematic lighting and VFX showcases

| Reference | Link | Technique taken |
| --- | --- | --- |
| Beyond the Dark (Vistech showcase) | https://devforum.roblox.com/t/beyond-the-dark-a-vistech-showcase/1517795 and https://create.roblox.com/docs/resources/beyond-the-dark | One dominant light motif per zone, with props lit only by its bounce. Used for the warm rim lane and hall glow in the trial arena (`RimLight`, `HallLight`) against the cold bay lamps. |
| The Mystery of Duvall Drive (Vistech showcase) | https://devforum.roblox.com/t/the-mystery-of-duvall-drive-a-vistech-showcase/1976263 | A single strong colour key per room so silhouettes read at a glance. Used for the Silt hood contrast against the amber strip. |
| DOORS | https://www.roblox.com/games/6516141723 | Light state as gameplay telegraph. The shed lamps still die wave by wave; the warm rim stays on so the player can always read the floor. |
| Pressure | https://www.roblox.com/games/12411473842 | Selective highlights and flickering emergency light. Kept the lamp flicker and its brownout dip in `MenuScene`, and the wave-by-wave lamp kill in `TrialSet`. |
| Volumetric Lighting / Fog implementation | https://devforum.roblox.com/t/new-volumetric-lighting-fog-implementation/3164737 | Beams and particles as god-rays. Kept the beam and emitter budget per scene and added no new emitters. |
| Global Illumination Showcase | https://devforum.roblox.com/t/global-illumination-showcase/346797 | Warm practical lamps against cold fill. Used in the grand carriage: two end lamps plus cove strips against the tunnel blue. |
| Wooded Creek realistic lighting | https://devforum.roblox.com/t/wooded-creek-realistic-lighting/413948 | Concrete property values for `Atmosphere`, `ColorCorrection` and light range. The new lights use `Shadows = false` and short ranges like the existing ones. |
| Improve Lighting Step by Step | https://devforum.roblox.com/t/improve-lighting-step-by-step/1387033 | Contrast first, effects last: the arena pass added light contrast before any new particles. |
| Building and Showcase Tips | https://devforum.roblox.com/t/building-and-showcase-tips-update/639045 | Restraint rule: every added carriage part has a job (depth, gear, silhouette) and no new emitters or textures. |

### 12.2 Cutscene technique and camera

| Reference | Link | Technique taken |
| --- | --- | --- |
| How to create camera cutscenes | https://devforum.roblox.com/t/how-to-create-camera-cutscenes/1629318 | Scriptable camera, one frame-driven update per shot. Already the base of `CutsceneCamera`. |
| Smooth camera tween from multiple points | https://devforum.roblox.com/t/create-a-smooth-camera-tween-from-multiple-points/448276 | Bezier paths with eased progress. Already used for position, look and FOV. |
| EZ Camera Shake V2 | https://devforum.roblox.com/t/ez-camera-shake-v2-an-easy-to-use-camera-shake-module/4671745 | Decaying shake impulse. Used for the new per-beat camera kicks (FOV push, shove, roll shiver) keyed to cue ids in `CutsceneCamera`. |
| TuffCameraShake | https://devforum.roblox.com/t/tuffcamerashake-a-simple-camera-shake-module/5020461 | Shake scaled to event weight. Each kick has its own arrive time and decay. |
| GG Camera Shake | https://devforum.roblox.com/t/gg-camera-shake-a-smooth-camera-shake-module/4731267 | Shake that settles to zero, never a strobe. The kick envelope is a rise then a decay. |
| How to make a cinematic Roblox movie | https://www.youtube.com/watch?v=TmEzN0Ae7ys | Cuts land on settled frames with held beats and letterbox bars. Kept and reinforced with beat kicks. |
| VFX Guide #1: Particles | https://www.youtube.com/watch?v=xzZeP65SSlA | Emit on the beat, not continuously. The cue-driven structure already does this; kicks now share the same cue id. |
| VFX Guide #2: Trails and Beams | https://www.youtube.com/watch?v=rIXyQ4RAwws | Thin beams read as motion. Curtain and strap beams were re-scaled to the grand carriage. |
| Complete Beginner's Guide to VFX | https://www.youtube.com/watch?v=60y0CkZj9nA | Layering light and particle and sound on one frame. The beat kicks fire on the cue frame. |

### 12.3 Source work (technique only, no names or assets copied)

| Reference | Link | Technique taken |
| --- | --- | --- |
| Omniscient Reader anime announcement and key art | https://www.crunchyroll.com/news/announcements/2024/7/7/omniscient-reader-anime-announced-aniplex-crunchyroll | Thin wide-set type on a near-black title lockup. Kept in the loading title and wordmark. |
| Aniplex news page | https://news.aniplex.co.jp/detail.html?id=65732 | Title card restraint: one wordmark, one rule, one tagline. |
| Official anime site | https://zendokushi-anime.com | Dark field with one gold accent. Loading screen gold pulse and rule follow it. |
| Original webtoon art (Sleepy-C / REDICE) | https://www.webtoons.com/en/action/omniscient-reader/list?title_no=2154 | System windows as cool blue panels over faces; gold as the rare accent. Kept as our blue screen UI and gold beats. |
| Fan animation: train carriage and dokkaebi entrance | https://www.youtube.com/watch?v=upnVXUrpetM | A carriage that feels long: repeated bays, hanging straps, deep window line. Drove the grand carriage mullions, arches, sills and inlays. |
| Live-action VFX breakdown coverage | https://www.soompi.com/article/1760341wpp/tvxqs-omniscient-readers-viewpoint-drops-stunning-first-teaser-poster | Subway rig on a gimbal with its own sway, and a distinct tone per station. Matches `TrialRide` sway and the arena's cold/hot split. |
| Cineplay article on the live-action set | https://cineplay.co.kr/en-us/articles/19410 | Each location has its own light temperature. Arena warm rim, carriage warm practicals. |

### 12.4 UI and loading screen

| Reference | Link | Technique taken |
| --- | --- | --- |
| Roblox loading screens guide | https://create.roblox.com/docs/players/loading-screens | Full-bleed `IgnoreGuiInset` and safe-area insets. Already in `LoadingScreen`. |
| Game design UI/UX | https://create.roblox.com/docs/production/game-design/ui-ux-design | Motion that gives feedback: typed progress text and the gold pulse now show real load state. |
| Adaptive design | https://create.roblox.com/docs/production/publishing/adaptive-design | Layout driven by one computed layout table; the new effects only change positions and sizes inside it. |
| Designing UI: tips and best practices | https://devforum.roblox.com/t/designing-ui-tips-and-best-practices/3074034 | Depth with layered parallax. Pages now grow as they near the lens and flutter sideways. |
| UI design guide | https://devforum.roblox.com/t/ui-design-guide/2975811 | Type on a fixed cadence. The progress label types at 46 characters per second and restarts cleanly on a stage change. |
| Creator Spotlight: unroot | https://devforum.roblox.com/t/creator-spotlight-how-unroot-designs-ui-for-marbles-mermaids-and-more/3077233 | One clear focus per screen. The brass clock stays the hero; the new pulse and typing stay small. |

### 12.5 What changed in this pass

- **Loading screen (`LoadingScreen.luau`)**: typed progress text with a caret, gold halo
  pulse on the dial snap and a soft ready breath, and pages that grow and flutter as they
  drift toward the lens (depth-of-field feel). No new GUI frames.
- **Menu (`MenuScene.luau`)**: hero camera now arcs slowly around the ghost train with a
  very slow push in, under the existing breath and noise shake. No new parts or lights.
- **Cutscene (`CutsceneCamera.luau`)**: per-beat camera kicks on 15 cue ids (train
  arrival, brake hiss, dive, glass, gold window, panel tear, blackout, Toll appear and
  tip, giant wake, eyes and rise, street fires, first watcher row, PA line). Reduce
  Motion skips all of them.
- **Trial train (`TrialTrain.luau`, `TrialRide.luau`, `TrialData.TrainScale`)**: the
  carriage is 1.24 longer, 1.20 taller and 1.26 wider. New: 9 ceiling arches, 2 cove
  light strips, 6 window mullions, 2 sills, 6 rack brackets, 2 end lamps with lights,
  4 vestibule pilasters with 4 brass trims, 2 aisle inlays, 4 roof units, 3 roof vents,
  4 bogie beams, 8 flanged wheels. Spawns, enemy points, kiosk, search spots and bounds
  scale with it. Trial train scene: 176 parts with 8 Loam, 6 lights, 3 emitters
  (was 120 parts, 4 lights; cap raised 120 to 190, scene ceiling stays 450).
- **Trial arena (`TrialSet.luau`)**: 1 warm rim strip with a light and 1 hall glow with a
  light. Arena scene: 112 parts with 10 Silt, 9 lights, 3 emitters.
- **Walk input (`MoveRule.luau`, `MoveGuard.luau`, `TrialHud.luau`)**: see
  `docs/design/walk-input-guard.md`.
