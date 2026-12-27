# MERIDIAN: cinematic art direction

Research and art direction only. No code changes. The next cutscene build turn follows this plan.

The four Gemini concept images were described to the writer by Dwij. The image files were not in this folder, so sections 3 and 5 use his description. No v2 screenshots are in the repo yet. Section 1 is read from the cutscene code and `exports/cutscene/toll_render.png`.

Dwij's note on the current cutscene: "too blocky and bland." He is right.

## 1. Blunt diagnosis

| Cause | Ours? | Evidence |
| --- | --- | --- |
| Plain boxes, no bevel | **True** | `CutsceneSet.newPart` makes every piece a `Part`. Walls, floor, seats, nose, platform, canopy, towers are sharp boxes. No `MeshPart` except optional Toll. The Blender Toll is 222 faces (448 tris) from primitives, no bevel. `toll_render.png` shows flat facets, a hard hat brim and square arms. |
| Flat untextured materials | **True** | Mostly `SmoothPlastic`. Zero `SurfaceAppearance`, `Decal`, `Texture` or `MaterialVariant`. Only textures: `toll_atlas.png` (256 px, four flat colours) and `rain_streak.png`. |
| No PBR maps | **True** | No colour, normal, roughness or metalness map. `Metal` parts reflect like plastic. `EnvironmentSpecularScale` is 0.4, so metal would not read anyway. |
| Simple Sky, no clouds or nebula | **True** | No cube faces, `StarCount = 0`, `CelestialBodiesShown = false`, no `Clouds`. One flat `Atmosphere` gradient in every exterior shot. |
| Flat window glass | **True** | `Glass`, transparency 0.62, no frame, rain, dirt or reflection. Train windows are flat `Neon` rectangles. |
| Few silhouette layers | **True** | 28 tower boxes in 4 bands, one far layer. 2 to 4 `Neon` strips per tower on +Z only, one fake water streak. 3 cranes, 1 boat, one flat water plane. No skyline ring. |
| Camera smooth, no framing drama | **Partly** | Bezier camera, eases and cuts are good. But almost every camera sits at eye height aimed at a subject centre. No extreme low or high angle. Foreground occlusion only in the window dive. Rack focus never used. FOV 30 to 64 vertical (about 45 to 19 mm). Shake 0.006 to 0.06 studs, under 0.1, reads as still. The Title is 4.2 s of static black. |

What else the code shows:

- **No shadows.** `GlobalShadows = false`, every light has `Shadows = false`. A point light on a box gives a soft gradient, not form. Parts float.
- **Soft post.** One `ColorCorrection` (contrast 0.14, saturation -0.06), one `Bloom` (intensity 1.0, size 26, threshold 0.82), one `Atmosphere` (density 0.42, offset 0.12). Big low-threshold bloom turns Neon edges milky. No per-shot grade, no `SunRays`. DoF is off for 9 of 12 shots.
- **Almost no VFX.** 3 emitters: rain 150, splash 36, one Toll spark burst. Zero `Beam`, `Trail`, `Highlight`, `Decal`. Watchers, tower lights, streaks all `Neon`. No shafts, dust, smoke, embers, shards, shockwaves.
- **Motion is camera-only.** Toll pops in with one `ScaleTo`. Doors snap shut in one frame. Watchers use `OutCubic`, our one good pop. No straps, coats or rain on glass.

**Verdict.** A clean greybox with a strong camera track and good timing, not a finished cinematic. In order of harm: 1) empty sky, 2) no bevel and no PBR, 3) no shadows and soft post.

## 2. Top ten separators, with the exact feature and source

1. **Bevel and real mesh silhouettes.** Replace hero `Part` boxes with Blender `MeshPart`s. Bevel every edge at 2 or 3 segments: the bevel line is what tells the eye "real object". Instanced mid pieces take 1 segment, far pieces none. [SurfaceAppearance docs](https://create.roblox.com/docs/art/modeling/surface-appearance).
2. **PBR on hero surfaces.** `SurfaceAppearance` with `ColorMap`, `NormalMap`, `RoughnessMap`, `MetalnessMap`, grayscale `EmissiveMaskContent` and `EmissiveStrength`. `MeshPart` only. Metalness needs `Lighting.EnvironmentSpecularScale = 1`. Official ranges: pure metal roughness 0.2 to 0.3, metalness 1.0; cotton and canvas 0.8 to 0.9, metalness 0. Wet roads use a low roughness map or a wet `MaterialVariant`. [MetalnessMap](https://create.roblox.com/docs/reference/engine/classes/SurfaceAppearance/MetalnessMap), [material reference](https://create.roblox.com/docs/art/modeling/material-reference), [wet pack](https://devforum.roblox.com/t/how-to-make-surfaces-appear-wet-material-pack-incl/2476461).
3. **Realistic lighting with real shadows, few lights.** `Lighting.LightingStyle = Realistic`, `PrioritizeLightingQuality = true` (the new `Future`). Phones fall back to `Soft`. Shadow casting on 4 to 6 lights on PC, 1 or 2 on phone. [Unified Lighting live](https://devforum.roblox.com/t/let-there-be-unified-light-unified-lighting-is-fully-live/3401512), [Future tutorial](https://create.roblox.com/docs/en-us/tutorials/use-case-tutorials/lighting/enhance-outdoor-environments-with-future-lighting).
4. **A real sky.** `Sky` with six cube faces (`SkyboxBk`, `Dn`, `Ft`, `Lf`, `Rt`, `Up`), stars baked into the faces, plus `Clouds` under `Terrain` (`Cover`, `Density`, `Color`, moved by `GlobalWind`). `StarCount` needs `CelestialBodiesShown = true`; `SunAngularSize = 0` hides the sun. Free CC0: [Kenney Skyboxes Space](https://kenney.nl/assets/skyboxes-space), [OpenGameArt](https://opengameart.org/content/space-skybox-1). Faces from a panorama: [Custom Skyboxes 101](https://devforum.roblox.com/t/custom-skyboxes-101/2849003).
5. **Depth in layers.** `Atmosphere.Offset` makes a horizon silhouette. `Atmosphere.StartDistance` keeps near studs sharp. A real far skyline mesh behind the mid towers gives parallax; a skyline only on the skybox does not. [Atmosphere](https://create.roblox.com/docs/environment/atmosphere), [StartDistance](https://devforum.roblox.com/t/atmosphere-fog-can-now-start-away-from-the-camera/5025106), [background meshes](https://devforum.roblox.com/t/how-to-optimally-use-special-meshes-for-background-terrain/2698599).
6. **Cheap emissive window grids.** One dark `Decal` or `Texture` with only the windows bright, `Color3.new(700, 700, 700)` so it glows like Neon with no extra parts, or a `SurfaceGui` with `LightInfluence = 0`. On hero meshes use the emissive mask. [Skyline windows](https://devforum.roblox.com/t/how-can-i-create-background-skyscrapers-like-this/3277133).
7. **Wet streets that reflect.** No mirror reflection in Roblox. Low roughness road with a wet normal map, flat `Glass` puddles, thin reflection streaks under each light, `EnvironmentSpecularScale = 1`. Terrain water with `WaterReflectance = 1` fakes a wet floor. [Shiny wet asphalt](https://devforum.roblox.com/t/how-to-make-shiny-wet-asphalt/1898779), [wet pack](https://devforum.roblox.com/t/how-to-make-surfaces-appear-wet-material-pack-incl/2476461).
8. **Beams, trails, particles.** `Beam` for constellation lines and shafts, `Trail` for shooting stars, `ParticleEmitter` for rain, dust, embers, smoke, `Highlight` for aura. Each emitter and beam is one draw call. Mobile cap: 100 particles per second per emitter, lifetime max 20 s. `:Emit(n)` ignores quality scaling. DoF also changes on low quality. [Beams](https://create.roblox.com/docs/effects/beams), [particles](https://create.roblox.com/docs/effects/particle-emitters), [quality scaling gone](https://devforum.roblox.com/t/particle-emitters-no-longer-change-rate-with-graphics-quality/4834736), [Roblox shooting star](https://github.com/Roblox/resources/blob/main/experiences/glass-lake/src/StarterPlayerScripts/ShootingStar.luau).
9. **Lens language.** `Camera.FieldOfView` is vertical degrees. `f = 12 / tan(fov / 2)` for 36 x 24: 14 mm is about 81 degrees, 24 mm 53, 35 mm 38, 50 mm 27, 85 mm 16. Low angle: camera 1 to 2 studs up, pitched up 15 to 35 degrees. High angle: 3 to 8 studs above eye height, down 20 to 45. A foreground object in the lower third. Rack focus is a tween on `DepthOfFieldEffect.FocusDistance`; set `Camera.Focus` by hand in Scriptable mode. [Camera](https://create.roblox.com/docs/reference/engine/classes/Camera), [DoF](https://create.roblox.com/docs/reference/engine/classes/DepthOfFieldEffect), [camera cutscenes](https://devforum.roblox.com/t/how-to-create-camera-cutscenes/1629318). Focal numbers are maths. Community FOV threads disagree, so these are our taste.
10. **Motion craft.** Non-linear eases. `Enum.EasingStyle.Back` overshoots and settles. Secondary action: strap, coat hem, cap brim lag the body by 2 to 4 frames. Shake: `math.noise` scaled by trauma squared, applied each frame and removed around the camera step. Letterbox bars tween in. [EasingStyle](https://create.roblox.com/docs/reference/engine/enums/EasingStyle), [curve editor](https://create.roblox.com/docs/animation/curve-editor), [camera shake guide](https://www.rocode.app/guides/roblox-camera-shake). Shake pattern and lag numbers are community guidance.

## 3. Art direction: Meridian

From the four Gemini concepts (34 train car and blue panel, 35 rooftop and constellation sky, 36 ruined street and monsters, 37 broken bridge and shark) and the *Omniscient Reader's Viewpoint* manhwa's cold blue and gold.

1. **Inside is cold. Gold is the one warm light inside.** Charcoal, slate, deep navy. Gold only on the window, Toll, a ceiling edge, the phone edge. No orange fire inside the train.
2. **Fire is the outside world breaking.** Orange-red fire, embers and red panels belong to StreetsOut, Giant, StillWater and Panel only.
3. **The sky is a character.** Every exterior shot has nebula, constellation lines, one or two shooting stars, gold bracketed system lines.
4. **Every shot has three depth layers.** Foreground object near the lens (strap, shoulder, lamp post, road edge, window frame), detailed middle, low-contrast far silhouette behind haze.
5. **Panels are cut, not rounded.** 45 degree chamfered corner, blue gradient, gold inner stroke, glow frame behind, Michroma and Roboto Mono, webtoon speed line burst on reveal. No rounded corners, no drop shadows.

| Colour | Hex | Where |
| --- | --- | --- |
| Ink | `#14141A` (`Palette.Ink`) | outlines, deepest interior |
| Night navy | `#0B1426` | sky base, water, shadows |
| Interior steel | `#2C3A52` | walls, seats, train body |
| Interior grey | `#6E7C92` | lit wall panels, floor sheen |
| Nebula violet | `#3A2A6E` | sky band near horizon |
| Star cyan | `#BFD8FF` | stars, cold window glow |
| Holo cyan | `#4FC3F7` (`Palette.CyanHolo`) | panel edge, door seal |
| Star gold | `#FFC857` (`Palette.StarGold`) | the one warm light, system lines, Toll, window |
| Paper | `#F5F1E8` (`Palette.Paper`) | page shards, panel text, title |
| Fire orange | `#FF6B2E` | outside shots only: fire, embers, red panel core |

Panel blue runs `#0C2A6E` to `#123E9A`, edge `#4FC3F7` at 60 percent, stroke `#FFC857` at 1 to 2 px.

**The sky, built once and reused in every outside shot**

- **Sky box:** one CC0 nebula set cut into six 1024 px faces. Lower third is the violet band with the dense cluster, upper half deep navy with a dense star field baked in. `StarCount = 0` because stars in the faces work on every quality level. No sun or moon.
- **Clouds:** `Clouds` under `Terrain`, `Cover 0.5`, `Density 0.3`, `Color` cold `#2A3858`, `GlobalWind` (2, 0, -1). They frame the nebula and move. Fine if the phone drops them.
- **Constellations:** 2 groups, 7 and 5 stars. Each star is a `Neon` part 650 to 900 studs away, 1.4 to 2.4 studs wide, 1 to 3 px on a phone. Each line is a `Beam`, `Width0 = Width1 = 0.07`, `LightEmission = 1`, `LightInfluence = 0`, `FaceCamera = true`, `TextureSpeed = 0`, gold at transparency 0.45. A second beam at 0.45 studs, transparency 0.9, gives the glow. 11 lines total.
- **Shooting stars:** 2 per exterior shot, 0.6 s travel, segmented `Beam` chain on an anchored invisible part (the glass-lake pattern), one every 5 s.
- **System lines:** 3 lines in the sky as 2D `TextLabel`s on a `ScreenGui`, not 3D. Gold, `Theme.Font.Mono`, 18 to 22 px, `[ ]` brackets, soft `UIStroke` glow, tiny gold star above. Type in 0.5 s, hold 3 s, fade. Upper third only, never over the hero subject. Three labels, free.

**Materials**

| Surface | Feature | Maps | Key values |
| --- | --- | --- | --- |
| Train body paint | `SurfaceAppearance` | colour, normal, roughness | `#2A3242`, roughness 0.35, metalness 0, normal gives rivets and seams |
| Glass | `Glass` + rain `Decal` | none | transparency 0.72, reflectance 0.35 |
| Gold (Toll, window frame, trims) | `SurfaceAppearance` | colour, normal, roughness, metalness, emissive | `#FFC857`, roughness 0.25, metalness 1.0, needs specular 1.0 |
| Steel poles, rails | `SurfaceAppearance` | roughness, metalness | 0.3, 1.0 |
| Seat fabric, straps | `SurfaceAppearance` | colour, normal, roughness | blue-grey weave, 0.85, metalness 0 |
| Interior walls and ceiling | `SurfaceAppearance` on hero walls | colour, normal, roughness | 0.4, normal gives seams, roughness breaks the sheen |
| Wet road | `MaterialVariant` | colour, normal, roughness | low roughness, same studs per tile as dry |
| Puddles | flat `Glass` parts | none | 0.02 studs above the road |
| Concrete platform, viaduct, quay | `MaterialVariant` | colour, normal, roughness | cold grey, wet variant on top faces |
| Far towers, skyline ring | `Decal` / `Texture` window mask | one grid | dark body, windows near white on the decal, `Color` above 255 |
| Giant, shark | plain matte | none | `#05070C`, roughness 1, metalness 0, no bevel |

Two 1024 px atlases. Atlas A interior and train (colour, normal, roughness, metalness). Atlas B exterior props and city (colour, normal, roughness). A solid map is a 1 x 1 pixel. Share materials so Roblox batches.

## 4. Rebuild list for the cutscene, shot by shot

Keeps the 12 shots and 79.5 s. The five new shots are in section 5.

### 4.1 Master lighting and post (all shots)

| Item | Value | Why |
| --- | --- | --- |
| `LightingStyle` | `Realistic`, `PrioritizeLightingQuality = true` | real shadows and specular. Phones use Soft |
| `ClockTime` | 0 | full night |
| `Brightness` | 2.5 | low base so lights read |
| `Ambient` / `OutdoorAmbient` | `#10182A` / `#141C32` | dark cold fill, never grey |
| `EnvironmentDiffuseScale` / `SpecularScale` | 0.6 / **1.0** | metalness needs specular 1.0 |
| `GlobalShadows` | true on PC, false on lowest tier | shadowed lights: 4 PC, 1 phone |
| `Atmosphere` | density 0.36, offset 0.35, StartDistance 120, Haze 2.4, Glare 0.15, colour `#16223C`, decay `#3A2E66` | horizon silhouette, violet glow, sharp foreground |
| `ColorCorrection` exterior | brightness -0.02, contrast 0.18, saturation -0.08, tint `#D6E2FF` | cold blue grade |
| `ColorCorrection` interior | brightness 0.0, contrast 0.12, saturation -0.12, tint `#DCE6FA` | flat cold interior, gold pops |
| `Bloom` | intensity 0.55, size 18, threshold 0.95 | glow only on true highlights, no milk |
| `DepthOfField` | `FarIntensity` 0.35, `NearIntensity` 0.2, `InFocusRadius` 1.2. On for WindowIn, Hero, HarbourDark, Toll. Tween `FocusDistance` for rack focus | shallow focus looks filmed |
| `SunRays` | none | no sun at night. God rays are `Beam` plus dust |
| Post parent | cutscene `Camera`, not `Lighting` | effects leave with the cutscene |
| Letterbox | 0.11, tween in | keep |

### 4.2 Blender prop list

In `blender/cutscene_assets.py` or a new `blender/cutscene_meshes.py`. One stud = one metre. GLB. Bevel = Blender modifier, segments and width in studs. Every prop keeps its part fallback until its ID is in `CutsceneData.AssetIds`.

| Mesh | Tris | Bevel | Used in | Tier |
| --- | --- | --- | --- | --- |
| `SM_TrainCar` | 4,000 to 6,000 | 2 seg, 0.06 | Arrival, Dive | hero |
| `SM_TrainNose` | 1,500 | 2 seg, 0.06 | Arrival, Dive | hero |
| `SM_SeatBay` (2 seats, frame, armrest) | 1,200 | 2 seg, 0.05 | all interior | hero |
| `SM_WindowFrame` (8 x 4.2, chamfer) | 200 | 1 seg, 0.04 | interior | mid |
| `SM_CeilingPanel` (7 x 7.5, diffuser trim) | 150 | 1 seg, 0.03 | Tunnel, StopPA | mid |
| `SM_LuggageRack` (3.5 stud, brackets) | 300 | 1 seg, 0.03 | Toll, Hero | mid |
| `SM_StrapRow` (rail + 3 straps) | 180 | 1 seg, 0.02 | Hero, WindowIn, StopPA | x3 |
| `SM_GrabPole` | 120 | 1 seg, 0.02 | interior | x6 |
| `SM_Toll` (rebuilt) | 2,000 | 1 seg, 0.02 | Toll | hero |
| `SM_StationCanopy` (16 stud, brackets) | 1,500 | 1 seg, 0.05 | Arrival | x4 |
| `SM_PlatformLamp` | 400 | 1 seg, 0.03 | Arrival | x4 |
| `SM_TowerMid` (3 variants, roof lip, plant) | 400 to 600 | 1 seg, 0.08 | City, HarbourDark | x24 |
| `SM_TowerFar` (2 variants) | 80 to 150 | none | City, HarbourDark | x40 |
| `SM_SkylineRing` (600 stud strip) | 1,200 | none | City, HarbourDark | 1 mesh |
| `SM_Crane` | 500 | 1 seg, 0.04 | City | x3 |
| `SM_ViaductPier` | 250 | 1 seg, 0.05 | City, Arrival | x10 |
| `SM_BoatHull`, `SM_BoatCabin` | 500 | 1 seg, 0.05 | City | mid |
| `SM_QuayWall` (20 stud) | 300 | 1 seg, 0.05 | Arrival, Dive | x8 |
| `SM_RoadPanel` (12 stud wet road, curb, drain) | 300 | 1 seg, 0.04 | Arrival, StreetsOut | x10 |
| `SM_CarWreck` (2 variants) | 600 | 1 seg, 0.04 | StreetsOut, Panel | x6 |
| `SM_PageShard` | 8 | none | Title, Dive, Release | x60 or particle |
| `SM_TunnelRib` | 24 | none | Tunnel | x8 |
| `SM_Giant` | 900 | none | Giant | far |
| `SM_SharkBack` | 700 | none | StillWater, Giant | far |
| `SM_BridgeBroken` (two halves, pylons) | 1,800 | none | StillWater, Giant | 1 mesh |

About 35,000 tris added, far below the staff 500,000 scene target. Repeats become one mesh, so draw calls drop as the look goes up.

New `AssetIds` slots when imported: `TrainCar`, `TrainNose`, `SeatBay`, `WindowFrame`, `CeilingPanel`, `Rack`, `StrapRow`, `GrabPole`, `Canopy`, `PlatformLamp`, `TowerMid`, `TowerFar`, `SkylineRing`, `Crane`, `Pier`, `QuayWall`, `RoadPanel`, `CarWreck`, `TunnelRib`, `Giant`, `SharkBack`, `BridgeBroken`, `AtlasA_Color`, `AtlasA_Normal`, `AtlasA_Rough`, `AtlasA_Metal`, `AtlasB_Color`, `AtlasB_Normal`, `AtlasB_Rough`, `SkyBk`, `SkyDn`, `SkyFt`, `SkyLf`, `SkyRt`, `SkyUp`, `PanelBlue`, `Screentone`. No asset ID is invented; they stay empty until an upload exists.

### 4.3 Shot by shot

Focal lengths are full frame 36 x 24 for the vertical FOV.

**0. Title (0 to 4.2 s). Cheap.** Static, FOV 30 (45 mm). Navy gradient, gold rule, MERIDIAN in Michroma upper third. Sky fades up behind it: 5 constellation stars and 2 beams draw in at 1.6 s, one shooting star at 1.3 s. 24 `SM_PageShard` pages drift down from upper right at 0.4 to 1.2 studs per second, three cross the lens. One system line types at 2.4 s: `[ Harbor Line 21:07 ]`. Cost: low.

**1. City (4.2 to 12.2 s). Big.** Camera low over the water so towers rise: (150, 9, 155) -> control (100, 26, 128) -> control (20, 62, 100) -> end (-90, 72, 64). Look (70, 46, 0) -> (0, 44, 10) -> (-40, 42, 18). FOV 64 to 50 (19 to 26 mm). 16 degree roll in the first 2 s, then level. Noise shake 0.05. Three layers: foreground buoy light and a crane arm at the left edge; mid viaduct on beveled piers leading to the station, wet quay, 28 `SM_TowerMid` with decal window grids; far `SM_SkylineRing` at z -260 plus `SM_TowerFar`, low contrast in haze. Sky: nebula upper right, constellations at 5.5 and 6.4 s, shooting star at 6.0 s, system lines at 6.2 s (`[ The Constellations are watching. ]`) and 8.6 s (`[ The Star Stream has begun. ]`). Water: low roughness plane, one long sheen strip, reflection streaks under each window grid, 3 glass puddles on the quay. VFX: rain, 1 low fog emitter over water (rate 12, lifetime 4 s), 2 slow searchlight `Beam`s. No embers; the city is still alive. Phone: medium. Fog and clouds off on low tier.

**2. Arrival (12.2 to 20.2 s). Medium.** Camera low and off axis: (87, 41.4, -12.4) -> (80, 41.2, -10.8). Look (-200, 43.5, -1) -> (40, 44.5, -1). FOV 52 to 40 (25 to 33 mm). Platform edge and yellow line lead from the lower left corner to the train. Foreground: a wet lamp post and its light cone at the left edge, 3 puddles in the lower third with a long warm reflection of each lamp. Train: `SM_TrainCar` and `SM_TrainNose` with body paint PBR and beveled roof. Hero car A has real glass so the lit interior shows; cars B and C use emissive window quads with a passenger silhouette texture. 1 headlight `SpotLight` (shadow on PC only) with a warm `Beam` shaft, 2 red rear glows. Station: `SM_StationCanopy` x4, `SM_PlatformLamp` x4, beveled sign mesh with the SurfaceGui sign. Sky mostly hidden; one constellation, shooting star at 3.0 s. VFX: rain 150, 2 lamp cone emitters (rate 14, mixed with the PointLight, Doors style), brake steam `Emit(12)` at 18.8 s, rail spark burst at 17.5 s, wiper sweep on the nose. Shake 0.02, rising with the rumble. Phone: medium. Off on low tier: cones, wiper, shadow.

**3. Dive (20.2 to 23.4 s). Cheap.** (76, 44.6, -8.6) -> control (54, 57, -11) -> control (20, 53, 5) -> (7.4, 45.7, 9.0), look swinging from nose to the lit window at x = 7. FOV 50 to 66 (25 to 18 mm). 6 degree dutch roll builds over the last 0.6 s, noise shake 0.08. VFX: 6 thin speed streaks at the frame edges (short `Beam`s, 0.4 s), 4 paper shards cross the lens in the last second, heavier rain, the roof edge sweeps over the top of the frame as foreground. Cost: low.

**4. WindowIn (23.4 to 27.0 s). Medium.** Carriage rebuild, base for shots 4 to 11: `SM_SeatBay` x8 (hero seat is still a real `Seat`), `SM_WindowFrame` x8, `SM_CeilingPanel` x5, `SM_LuggageRack` x4, `SM_StrapRow` x3, `SM_GrabPole` x6, beveled floor with roughness map and two wet footprint `Decal`s by the rear door, ribbed ceiling edge, backlit ad strip above each window. Walls get PBR panel seams, seats blue-grey fabric PBR. Gold only on the rack lip and a thin ceiling line. Camera through the glass: (7.2, 45.55, 9.2) -> control (7.05, 45.5, 6.6) -> control (8.1, 45.42, 3.9) -> (10.4, 44.9, 1.7). FOV 62 to 36 (20 to 37 mm). Rack focus: DoF from rain on the glass (1.5 studs) to the hero face at 6.4 studs over 1.2 s. Glass droplet overlay (2D frame from the `GlassOverlay` slot) fades out over the crossing, 1.0 to 1.5 s, after a few drops slide. Window frame fills the right third until we are inside. Phone: medium. About 200 parts but instanced; 2 shadowed lights on PC (warm ceiling, cold window).

**5. Hero (27.0 to 34.5 s). Cheap.** (10.4, 44.9, 1.7) -> (9.6, 45.5, 1.0) -> (4.6, 46.4, 0.8) -> (3.1, 46.1, 2.2), look from chest to phone screen. FOV 36 to 28 (37 to 48 mm). Rack focus from face to phone at 0.4 s. Shake 0.006. Framing: phone lower right third, face upper left, strap silhouettes at top, window and nebula behind at low exposure. Light: one cold god ray from the ceiling row across the aisle (1 `Beam`, soft noise texture, `LightEmission = 1`, `LightInfluence = 0`, transparency 0.88, width 3 studs) with a dust emitter inside (rate 18, lifetime 6 s, slow upward drift). Phone `PointLight` `#BED7FF`, brightness 0.9. Secondary motion: 2 straps swing 0.6 degrees out of phase, phone bob 0.018, 3 paper shards drift outside the window. Phone UI: keep text and gold edge, chamfered phone body, blue screen glow. Phone: low to medium. Cut dust on low tier, keep the beam.

**6. Tunnel (34.5 to 42.5 s). Medium.** Camera low start so seat backs are foreground: (17.5, 45.0, 0.2) -> (14.5, 45.6, 0.8) -> (8.4, 45.6, 2.2). Look (3.5, 45.4, 3.9) -> (5.0, 45.0, 3.6). FOV 56 to 44 (22.6 to 29.7 mm), shake 0.04. Set: curved wall with 8 `SM_TunnelRib` rings, hanging cables, grime decal. 8 warm `Trail` ribbons rush past the windows. Each of the 5 rows has one small PointLight (no shadow) and one `SM_CeilingPanel` diffuser: each row out flickers twice over 0.12 s, drops 6 sparks and a smoke puff (`Emit(2)`), then dies. Warm fill 2.4 to 0, cold fill 1.4 to 0.3, `Blackout` 0.45 s. Hold black with two tiny cold emergency LEDs and the phone glow on the face. Phone: medium. 2 short bursts, 1 shadowed light on PC.

**7. HarbourDark (42.5 to 51.0 s). Medium.** Frame the window: (5.8, 45.25, 1.0) -> (5.3, 45.35, 2.4) -> (4.7, 45.45, 3.3). Look (18, 54, 62) -> (8, 58, 62). FOV 42 to 34 (31 to 39 mm), slight telephoto compresses the skyline. Shake 0.02. Foreground: avatar shoulder and seat back lower left, window frame, hanging strap at top. Districts go out one band at a time by tweening decal brightness and reflection streaks together. Substation spark burst at 44.3 s. 46 watcher lights rise in 3 waves as today, plus a glow sprite on the front 12. Then the sky takes over: constellation lines at 1.6 s, shooting star at 3.4 s, system lines at 4.6, 6.2 and 7.8 s. Light rain. Phone: medium.

**8. StopPA (51.0 to 57.5 s). Cheap.** Doors left of centre, aisle leading line, avatar shoulder lower right: (12.8, 45.2, 0.4) -> (10.4, 45.5, 0.9). Look (2.0, 45.2, 2.6) -> (3.6, 45.0, 3.3). FOV 46 to 40 (28 to 33 mm), shake 0.012. Doors are beveled meshes with a rubber gasket and chamfered frame. They close in 0.18 s with a Back overshoot of 0.05 studs and one camera kick of 0.04. A thin beam through the gap narrows and shuts. Cyan seal lights, then softens. Gasket steam `Emit(10)` at 51.9 s. PA subtitle as today. Cost: low.

**9. WindowOpens (57.5 to 66.5 s). Cheap.** Low start, tilt up 4 degrees, slow push: (12.8, 45.0, 0.5) -> (10.4, 45.5, 0.9). Look (4.0, 45.5, 2.4) -> (4.6, 45.9, 2.7). FOV 44 to 34 (30 to 39 mm), shake 0.015. Keep the two panes, gradient and gold strokes; change outer corners to chamfered cuts and add a soft glow frame behind. A gold shaft (2 `Beam`s from the seam across the aisle) and a dust emitter start with `WindowOpen`. Gold reflection streak on the floor. 6 paper shards pull into the seam in 0.6 s. Cost: low. Cut dust on low tier.

**10. Toll (66.5 to 75.5 s). Medium.** Rebuild `SM_Toll` to 2,000 tris: robe folds as geometry, beveled cap brim and crown, separate gold trim faces with a metalness map, eyes and lamp on the emissive mask, 1024 atlas (colour, normal, roughness, metalness). Keep the part fallback. Camera: (10.6, 45.1, 0.9) -> (8.4, 46.2, 1.2) -> (6.8, 50.4, 1.7). Look (4.6, 45.9, 2.9) -> (6.0, 49.0, 3.8) -> (4.5, 51.35, 4.5). FOV 34 to 24 (39 to 56 mm), compressing the rack against the far wall. 4 degree dutch at the end. Shake 0.01, stops when he settles. Framing: Toll right of centre on the beveled rack, gold window docked lower left, strap silhouette as foreground. Small gold rim PointLight on the rack lip (no shadow). On `TollAppear`: a gold ring expands from 0.3 to 2.4 studs in 0.25 s and fades, one spark emitter `Emit(18)`, bloom pulse 0.55 to 0.8 and back. Cap brim lags the bow by 2 frames, lamp flickers once. `TollGone` reverses the burst. Phone: low to medium.

**11. Release (75.5 to 79.5 s). Cheap.** (6.8, 50.4, 1.7) -> (8.4, 46.4, 1.1) -> (9.6, 45.9, 1.0). FOV 34 to 52 (39 to 25 mm), shake 0.006. Rack focus from Toll to the avatar's face over 0.5 s. One last shooting star crosses the far window as the gold dies. One paper shard crosses the lens at 1.5 s. Fade to black at 3.0 s over 1.0 s, with the thin gold rule from the title flickering once in the last quarter second. Cost: low.

## 5. The five outside world shots, rewritten to the reference images

These replace the first draft in [visual-upgrade-plan.md](visual-upgrade-plan.md) section 11. Same slot: `HarbourDark` splits open after `TrainStop`, four exterior shots play, then `StopPA`, then `Panel` leads into `WindowOpens`. New total 99.5 s across 17 shots. Update `CutsceneData.Total`, `tests/cutscene.spec.luau` and the shot table in `cutscene-opening.md` together. Image match: StreetsOut = 36, Giant = 36 and 35, StillWater = 37, WatcherRows = 35, Panel = 34.

**7a. StreetsOut (4.5 s). Medium. Image 36.** The city does not only switch off; it breaks and burns. Camera low on the wet street under the viaduct, 1.3 studs up, slow dolly forward 5 studs, FOV 50 to 40 (26 to 33 mm), shake 0.03 and growing. Cracked road fills the lower half, broken skyline the upper half. Beats: 0 to 1.8 s street lamps die far to near, one gold lamp at the frame edge dies last; 0.6 to 2.4 s the road cracks in three pulses from a drain cover, each turning 45 degrees and branching (`SM_RoadPanel` seams plus a crack `Decal`, cyan glow on the seam that dies in 0.5 s); 1.4 s fires start in two wrecks and a shop front, the first orange outside, with 2 ember emitters (rate 30, lifetime 1.5 to 2.5 s, upward) and 2 smoke emitters with a flipbook (rate 10, lifetime 2.5 s); 2.2 s three distant red panel walls flicker on behind the smoke (Neon plus glow frame, `#C81E32`, no readable text yet); 3.6 s a small insect creature silhouette (300 tri mesh or black part cluster) scuttles across the far end, fire rim only. Foreground: bent lamp post and wet curb. Puddles reflect the fire as moving orange streaks. Phone: medium. 2 emitters live, 1 shadowed fire light on PC only, 3 glass puddles.

**7b. Giant (6.0 s). Big impact, cheap on the phone. Images 36 and 35.** Something enormous stands up behind the bridge, and it has too many eyes. Camera on the quay, low angle, tilting up 4 to 24 degrees over 5 s, FOV 44 to 30 (30 to 45 mm) so it grows in frame; broken bridge deck across the lower third; shake 0.03 that stops when it settles. Beats: 0 to 0.8 s dark, fire haze behind the bridge; 0.8 to 1.6 s the eyes ignite, 9 eyes, two large and seven small, in irregular pairs, three waves 0.25 s apart, each a gold-white `Neon` point 0.7 to 1.6 studs wide with a tiny glow. This is the first beat. 1.6 to 3.8 s `SM_Giant` (900 tris, matte `#05070C`, 90 studs tall) rises from behind the bridge, backlit by one large warm fire `SpotLight` from behind at low brightness plus a violet sky rim, feet hidden in haze. No roar, no music hit until the eyes open. 3.8 to 6.0 s the head turns 8 degrees toward the train, one small eye blinks out of sequence, smoke crosses in front with parallax. At 4.6 s one system line above it: `[ A constellation is watching you. ]` Scale recipe: small on screen against a huge nebula sky, haze cutting its feet, nothing else at its scale, fire at its base. VFX: 9 eye points, 1 backlight, 1 smoke emitter from the base fires, 1 shooting star at 5.2 s; optional backlight `Beam` off on low tier. Phone: 1 mesh, 1 emitter, 1 light. Cheap.

**7c. StillWater (3.5 s). Cheap. Image 37.** The harbour stops moving, and a shark like shape rises under the broken bridge without a ripple. Back inside the carriage at the window, slow push to the glass, FOV 46 to 36 (28 to 37 mm), window frame and strap as foreground. Through the glass: the broken suspension bridge, fire on the far half, the gap between the halves. Beats: 0 to 1.0 s the water's small wave parts stop; rain over the water slows from 150 to 20 per second and lives longer so drops hang; reflection streaks freeze into mirror still lines, fire as one red-gold column, the nebula as a violet sheet. 1.0 to 2.4 s `SM_SharkBack` (700 tris, matte black, fin and long back) rises 14 studs out of the black water under the bridge gap with no splash; water rings spread 0.3 studs and stop; one red fire rim light along its top edge. 2.4 to 3.5 s it sinks back, two small cold eye glints show for 0.3 s, a few paper shards float past the glass. VFX: no new emitters, lower rain rate by tween, 3 shard parts. Phone: low, fewer particles at the end.

**7d. WatcherRows (5.0 s). Medium. Image 35.** The lights in the sky are an audience, seated in rows, under constellations drawn like a map. Camera exterior from the water line looking up over the broken bridge, slow tilt up 10 to 28 degrees, FOV 56 to 46 (23 to 28 mm), bridge pylons lower left as foreground, shake 0.015. Sky, the reference image shot: violet nebula upper right, 2 constellations fully drawn (11 gold `Beam` lines lit in order over 1.2 s), 2 shooting stars at 1.2 and 3.4 s, clouds low. System lines at 0.4, 2.2 and 3.8 s: `[ The Constellations are watching. ]`, `[ The Star Stream has begun. ]`, `[ The Constellation "Demon-like Judge of Fire" is interested. ]`. Watchers: the 46 scattered lights stay, plus about 60 more in 5 flat level rows at rising height, like a stadium in the dark, in 4 waves 0.55 s apart. Stillness is the scare: no twinkle, no drift. Six lights blink once. The giant's 9 eyes sit above every row and do not blink. VFX: about 60 `Neon` parts in one folder, 0 emitters, reuse the front-row glow sprites. Total watchers under 120. Phone: medium. All parts, no lights. If frames drop, cut back rows first, never the front row.

**7e. Panel (2.5 s). Big impact, free on the phone. Image 34.** One beat of a manhwa page: the blue scenario panel before the gold window opens. Camera static in the aisle, FOV 40, the car dims behind the panel. Build: 2D `Frame` layers only. Blue gradient `#0C2A6E` to `#123E9A`, 45 degree chamfered corners on outer and inner frames, gold inner stroke 2 px, cyan outer edge at 60 percent, soft glow frame behind. Screentone band on the left, one diagonal speed line group, a small window icon (three dots) top right, as in the reference. Text: top-left small mono `MAIN SCENARIO #1`, heading `PROVE YOUR WORTH` in Michroma, gold countdown `04:00` ticking the last digit once, body `Kill one or more living things to survive.` in paper white, and a small glowing blue creature icon bottom centre (40 px sprite, no asset ID). Beats: 0 to 0.4 s panel slides in from the right like a page turn, snaps with a Back overshoot of 0.05, one camera kick of 0.1 studs, scanline reveal top to bottom; 0.4 to 2.0 s holds, countdown ticks, creature pulses, one system line fades in: `[ The Star Stream has begun. ]`; 2.0 to 2.5 s the paper tears along the centre seam and the gold window opens behind it, replacing the old `SeamGlow` start of `WindowOpens`. Colours: paper `#F5F1E8`, ink `#14141A`, panel blue above, one gold accent, screentone cool grey-blue. No ORV fan hexes. Phone: near zero.

## 6. The hero trailer frame of each shot

One line per shot. Chase this frame, not the whole move.

| # | Shot | Hero frame |
| --- | --- | --- |
| 0 | `Title` | MERIDIAN over a navy field, gold rule, paper shards falling through light, a thin constellation behind the lettering. |
| 1 | `City` | Low wide over black water: wet quay in the lower third, viaduct leading to glowing window grids, violet nebula and gold constellation lines above. |
| 2 | `Arrival` | Low platform corner: wet yellow line as a leading line, lamp post cone in the foreground, warm-lit train out of the rain with a headlight shaft. |
| 3 | `Dive` | The train roof under the lens, rain streaking past, two white page shards crossing a lit carriage window. |
| 4 | `WindowIn` | Clearing rain-covered glass into a cold blue carriage: strap row, pole, warm ceiling panels, the player's avatar seated in the middle. |
| 5 | `Hero` | Over the shoulder: the face lit cold by the phone, the NOCTURNE screen glowing gold-edged lower right, one god ray and dust in the strap row above. |
| 6 | `Tunnel` | A dark car cut by one warm light row and warm streaks at the windows, seat backs in front, one row flickering out in sparks. |
| 7 | `HarbourDark` | Framed by the window: black harbour, last district lights dying, a violet sky drawing its first gold constellation lines over still watcher lights. |
| 8 | `StopPA` | Doors meeting in the middle of the aisle, a thin cyan seal line, one white subtitle in the black bar. |
| 9 | `WindowOpens` | A gold window unfolding in a cold dark car, gold shafts on the floor, paper shards pulled into the seam. |
| 10 | `Toll` | Toll on the rack in a gold cap, eyes glowing, right of centre against the docked gold window, one white line typed on the glass below. |
| 11 | `Release` | Low angle down the car to the seated avatar, the last gold light dying on a face, one shooting star outside the far window. |

New shots, one line each: `StreetsOut` is the cracked wet road catching fire under dead lamps with red panels far off in the smoke. `Giant` is a matte black giant behind the bridge with nine gold eyes. `StillWater` is the broken bridge and a black fin rising from mirror still water with fire reflected as a red column. `WatcherRows` is the reference sky frame: straight rows of lights under mapped constellations and three gold bracketed system lines. `Panel` is the blue cut-cornered scenario panel with `PROVE YOUR WORTH` and a gold countdown.

## 7. Build order for the next cutscene pass

1. **Sky and master post.** Sky box, clouds, constellations, shooting stars, system lines, new lighting and post in `CutsceneScene`. No new meshes. Cheap, and it changes every exterior shot.
2. **Master materials and the two atlases.** Wet asphalt `MaterialVariant`, glass, gold, fabric, concrete. Re-texture existing parts first.
3. **Blender meshes, interior first.** Seats, window frames, straps, poles, ceiling panels, rack, Toll, train, city, outside props. Paste IDs into `AssetIds` one by one, keep the part fallback.
4. **Camera, focus and timing.** New keys, rack focus, noise shake, dutch rolls from section 4.3.
5. **VFX per shot.** Beams and emitters from sections 4.3 and 5, with the quality tier switch.
6. **The five outside shots.** Update `CutsceneData.Total` to 99.5 s, the shot order list in `tests/cutscene.spec.luau`, and `cutscene-opening.md` together.
7. **Phone test.** Lowest tier: no clouds, dust or fog, 1 shadowed light, watchers under 120, emitters disabled when off screen.

Files when built: `src/shared/CutsceneData.luau`, `src/client/Cutscene/CutsceneScene.luau`, `CutsceneSet.luau`, `CutsceneCarriage.luau`, `CutsceneUI.luau`, `CutsceneCamera.luau`, a new `blender/cutscene_meshes.py` and atlas script, `tests/cutscene.spec.luau`, `docs/design/cutscene-opening.md` and `part2`. This turn touched no code, no mesh and no asset. Another pass is editing those now.

## 8. Sources

Roblox docs: [SurfaceAppearance](https://create.roblox.com/docs/art/modeling/surface-appearance), [MetalnessMap](https://create.roblox.com/docs/reference/engine/classes/SurfaceAppearance/MetalnessMap), [material reference](https://create.roblox.com/docs/art/modeling/material-reference), [texture specs](https://create.roblox.com/docs/en-us/art/modeling/texture-specifications), [Future tutorial](https://create.roblox.com/docs/en-us/tutorials/use-case-tutorials/lighting/enhance-outdoor-environments-with-future-lighting), [post-processing](https://create.roblox.com/docs/environment/post-processing-effects), [Bloom](https://create.roblox.com/docs/reference/engine/classes/BloomEffect), [DepthOfFieldEffect](https://create.roblox.com/docs/reference/engine/classes/DepthOfFieldEffect), [Atmosphere](https://create.roblox.com/docs/environment/atmosphere), [Skybox](https://create.roblox.com/docs/environment/skybox), [Sky](https://create.roblox.com/docs/reference/engine/classes/Sky), [Clouds](https://create.roblox.com/docs/environment/clouds), [Global wind](https://create.roblox.com/docs/environment/global-wind), [Beams](https://create.roblox.com/docs/effects/beams), [Trails](https://create.roblox.com/docs/effects/trails), [particles](https://create.roblox.com/docs/effects/particle-emitters), [Highlight](https://create.roblox.com/docs/effects/highlighting), [textures and decals](https://create.roblox.com/docs/parts/textures-decals), [Camera](https://create.roblox.com/docs/reference/engine/classes/Camera), [EasingStyle](https://create.roblox.com/docs/reference/engine/enums/EasingStyle), [curve editor](https://create.roblox.com/docs/animation/curve-editor), [performance design](https://create.roblox.com/docs/performance-optimization/design).

Roblox staff and community: [Unified Lighting live](https://devforum.roblox.com/t/let-there-be-unified-light-unified-lighting-is-fully-live/3401512), [emissive masks live](https://devforum.roblox.com/t/emissive-masks-are-now-live-for-published-experiences/4357705), [Atmosphere StartDistance](https://devforum.roblox.com/t/atmosphere-fog-can-now-start-away-from-the-camera/5025106), [Custom Skyboxes 101](https://devforum.roblox.com/t/custom-skyboxes-101/2849003), [showcase tips](https://devforum.roblox.com/t/building-and-showcase-tips-update/639045), [wet material pack](https://devforum.roblox.com/t/how-to-make-surfaces-appear-wet-material-pack-incl/2476461), [wet roads](https://devforum.roblox.com/t/how-to-make-roads-wet/718771), [shiny wet asphalt](https://devforum.roblox.com/t/how-to-make-shiny-wet-asphalt/1898779), [skyline windows](https://devforum.roblox.com/t/how-can-i-create-background-skyscrapers-like-this/3277133), [skyscrapers](https://devforum.roblox.com/t/how-would-i-create-these-types-of-skyscraper/3893607), [skybox with skyscrapers](https://devforum.roblox.com/t/how-can-i-make-a-skybox-that-works-with-tall-buildings-such-as-skyscrapers/336088), [background meshes](https://devforum.roblox.com/t/how-to-optimally-use-special-meshes-for-background-terrain/2698599), [water properties](https://devforum.roblox.com/t/new-water-properties/20309), [building guide](https://devforum.roblox.com/t/guide-of-how-to-improve-your-buildings-long/1606301), [staff optimisation](https://devforum.roblox.com/t/real-world-building-and-scripting-optimization-for-roblox/3127146), [emitters no longer auto-scale](https://devforum.roblox.com/t/particle-emitters-no-longer-change-rate-with-graphics-quality/4834736), [camera cutscenes](https://devforum.roblox.com/t/how-to-create-camera-cutscenes/1629318), [volumetric light like DOORS](https://devforum.roblox.com/t/how-to-make-volumetric-light-like-in-the-last-room-from-the-game-doors/3139990), [Future lighting](https://devforum.roblox.com/t/future-lighting-is-weird/1979419), [PBR texture tutorial](https://devforum.roblox.com/t/creating-physically-based-rendering-textures-surfaceapperance/784444), [camera shake guide](https://www.rocode.app/guides/roblox-camera-shake), [Roblox shooting star](https://github.com/Roblox/resources/blob/main/experiences/glass-lake/src/StarterPlayerScripts/ShootingStar.luau).

Games and awards, community sources flagged in section 2: [2026 Innovation Awards](https://about.roblox.com/newsroom/2026/09/2026-roblox-innovation-awards), [2025 winners](https://variety.com/2025/awards/news/grow-a-garden-roblox-innovation-awards-2025-winners-1236510387), [2024 winners](https://devforum.roblox.com/t/roblox-innovation-awards-2024-winners/3152047), [Fisch feedback](https://devforum.roblox.com/t/feedback-on-my-fishing-game-fisch/2996415), [Fisch water](https://devforum.roblox.com/t/need-help-designing-water/3094458), [Deepwoken Highlight](https://devforum.roblox.com/t/how-is-this-color-effect-made/2129383), [Pressure lighting](https://www.reddit.com/r/ROBLOXStudio/comments/1m9g6pi/how_do_i_make_lighting_like_in_pressure), [DOORS wiki](https://doorsgame.wiki/wiki/DOORS), [Jujutsu Shenanigans skill builder](https://jjsskillbuilder.com/mesh-ids), [A Dusty Trip](https://www.roblox.com/games/16389395869/a-dusty-trip), [Pilgrammed](https://www.roblox.com/games/6735572261/Pilgrammed-Early-Sunset-Ex-Machina). Those games do not publish their lighting or VFX values. Pilgrammed ships a flashing-light warning. Blade Ball has no teardown beyond a third-party GitHub note.

Free sky packs, check the licence at download: [Kenney Skyboxes Space, CC0](https://kenney.nl/assets/skyboxes-space), [OpenGameArt space skybox, CC0](https://opengameart.org/content/space-skybox-1), [OpenGameArt seamless space, CC0](https://opengameart.org/content/seamless-space-backgrounds).
