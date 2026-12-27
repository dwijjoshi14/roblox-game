# MERIDIAN: cinematic art direction

Research and art direction only. No code changes. The next cutscene build turn follows this plan.

The four Gemini concept images were described to the writer by Dwij. The image files were not in this folder, so sections 3 and 5 use his description. No v2 screenshots are in the repo yet. Section 1 is read from the cutscene code and `exports/cutscene/toll_render.png`.

Dwij's note on the current cutscene: "too blocky and bland." He is right.

## 1. Blunt diagnosis

True, false or partly, for our set:

| Cause | Ours? | Evidence |
| --- | --- | --- |
| Plain boxes, no bevel | **True** | `CutsceneSet.newPart` makes every piece a `Part`. Walls, floor, seats, nose, platform, canopy, towers are sharp boxes. No `MeshPart` except optional Toll. The Blender Toll is 222 faces (448 tris) from primitives, no bevel. `toll_render.png` shows flat facets, a hard hat brim and square arms. |
| Flat untextured materials | **True** | Mostly `SmoothPlastic`. Zero `SurfaceAppearance`, `Decal`, `Texture` or `MaterialVariant`. Only textures: `toll_atlas.png` (256 px, four flat colours) and `rain_streak.png`. |
| No PBR maps | **True** | No colour, normal, roughness or metalness map. `Metal` parts reflect like plastic. `EnvironmentSpecularScale` is 0.4, so metal would not read anyway. |
| Simple Sky, no clouds or nebula | **True** | No cube faces, `StarCount = 0`, `CelestialBodiesShown = false`, no `Clouds`. One flat `Atmosphere` gradient in every exterior shot. |
| Flat window glass | **True** | `Glass`, transparency 0.62, no frame, rain, dirt or reflection. Train windows are flat `Neon` rectangles. |
| Few silhouette layers | **True** | 28 tower boxes in 4 bands, one far layer. 2 to 4 `Neon` strips per tower on +Z only, one fake water streak. 3 cranes, 1 boat, one flat water plane. No skyline ring. |
| Camera smooth, no framing drama | **Partly** | Bezier camera, eases and cuts are good. But almost every camera sits at eye height aimed at a subject centre. No extreme low or high angle. Foreground occlusion only in the window dive. Rack focus never used. FOV 30 to 64 vertical (about 45 to 19 mm), all mid range. Shake 0.006 to 0.06 studs, under 0.1, reads as still. The Title is 4.2 s of static black. |

What else the code shows:

- **No shadows.** `GlobalShadows = false`, every light has `Shadows = false`. A point light on a box gives a soft gradient, not form. Parts float.
- **Soft post.** One `ColorCorrection` (contrast 0.14, saturation -0.06), one `Bloom` (intensity 1.0, size 26, threshold 0.82), one `Atmosphere` (density 0.42, offset 0.12). Big low-threshold bloom turns Neon edges milky. No per-shot grade, no `SunRays`. DoF is off for 9 of 12 shots.
- **Almost no VFX.** 3 emitters: rain 150, splash 36, one Toll spark burst. Zero `Beam`, `Trail`, `Highlight`, `Decal`. Watchers, tower lights, streaks all `Neon`. No shafts, dust, smoke, embers, shards, shockwaves.
- **Motion is camera-only.** Toll pops in with one `ScaleTo`. Doors snap shut in one frame. Watchers use `OutCubic`, our one good pop. No straps, coats or rain on glass.

**Verdict.** A clean greybox with a strong camera track and good timing, not a finished cinematic. In order of harm: 1) empty sky, 2) no bevel and no PBR, 3) no shadows and soft post.

## 2. Top ten separators, with the exact feature and source

1. **Bevel and real mesh silhouettes.** Replace hero `Part` boxes with Blender `MeshPart`s. Bevel every edge at 2 or 3 segments: the bevel line is what tells the eye "real object". Instanced mid pieces take 1 segment, far pieces none. [SurfaceAppearance docs](https://create.roblox.com/docs/art/modeling/surface-appearance).
2. **PBR on hero surfaces.** `SurfaceAppearance` with `ColorMap`, `NormalMap`, `RoughnessMap`, `MetalnessMap`, grayscale `EmissiveMaskContent` and `EmissiveStrength`. `MeshPart` only. Metalness needs `Lighting.EnvironmentSpecularScale = 1`. Official ranges: pure metal roughness 0.2 to 0.3, metalness 1.0; cotton and canvas 0.8 to 0.9, metalness 0. Wet roads use a low roughness map or a wet `MaterialVariant`. [MetalnessMap](https://create.roblox.com/docs/reference/engine/classes/SurfaceAppearance/MetalnessMap), [material reference](https://create.roblox.com/docs/art/modeling/material-reference), [wet material pack](https://devforum.roblox.com/t/how-to-make-surfaces-appear-wet-material-pack-incl/2476461).
3. **Realistic lighting with real shadows, few lights.** `Lighting.LightingStyle = Realistic`, `PrioritizeLightingQuality = true` (the new `Future`). Phones fall back to `Soft`. Shadow casting on 4 to 6 lights on PC, 1 or 2 on phone. [Unified Lighting live](https://devforum.roblox.com/t/let-there-be-unified-light-unified-lighting-is-fully-live/3401512), [Future tutorial](https://create.roblox.com/docs/en-us/tutorials/use-case-tutorials/lighting/enhance-outdoor-environments-with-future-lighting).
4. **A real sky.** `Sky` with six cube faces (`SkyboxBk`, `Dn`, `Ft`, `Lf`, `Rt`, `Up`), stars baked into the faces, plus `Clouds` under `Terrain` (`Cover`, `Density`, `Color`, moved by `GlobalWind`). `StarCount` needs `CelestialBodiesShown = true`; `SunAngularSize = 0` hides the sun. Free CC0: [Kenney Skyboxes Space](https://kenney.nl/assets/skyboxes-space), [OpenGameArt](https://opengameart.org/content/space-skybox-1). Faces from a panorama: [Custom Skyboxes 101](https://devforum.roblox.com/t/custom-skyboxes-101/2849003).
5. **Depth in layers.** `Atmosphere.Offset` makes a horizon silhouette. `Atmosphere.StartDistance` keeps near studs sharp. A real far skyline mesh behind the mid towers gives parallax; a skyline only on the skybox does not. [Atmosphere](https://create.roblox.com/docs/environment/atmosphere), [StartDistance](https://devforum.roblox.com/t/atmosphere-fog-can-now-start-away-from-the-camera/5025106), [background meshes](https://devforum.roblox.com/t/how-to-optimally-use-special-meshes-for-background-terrain/2698599).
6. **Cheap emissive window grids.** One dark `Decal` or `Texture` with only the windows bright, `Color3.new(700, 700, 700)` so it glows like Neon with no extra parts, or a `SurfaceGui` with `LightInfluence = 0`. On hero meshes use the emissive mask. [Skyline windows](https://devforum.roblox.com/t/how-can-i-create-background-skyscrapers-like-this/3277133).
7. **Wet streets that reflect.** No mirror reflection in Roblox. Low roughness road with a wet normal map, flat `Glass` puddles, thin reflection streaks under each light, `EnvironmentSpecularScale = 1`. Terrain water with `WaterReflectance = 1` fakes a wet floor. [Shiny wet asphalt](https://devforum.roblox.com/t/how-to-make-shiny-wet-asphalt/1898779), [wet pack](https://devforum.roblox.com/t/how-to-make-surfaces-appear-wet-material-pack-incl/2476461).
8. **Beams, trails, particles.** `Beam` for constellation lines and shafts, `Trail` for shooting stars, `ParticleEmitter` for rain, dust, embers, smoke, `Highlight` for aura. Each emitter and beam is one draw call. Mobile cap: 100 particles per second per emitter, lifetime max 20 s. `:Emit(n)` ignores quality scaling. DoF also changes on low quality. [Beams](https://create.roblox.com/docs/effects/beams), [particles](https://create.roblox.com/docs/effects/particle-emitters), [quality scaling gone](https://devforum.roblox.com/t/particle-emitters-no-longer-change-rate-with-graphics-quality/4834736), [Roblox shooting star](https://github.com/Roblox/resources/blob/main/experiences/glass-lake/src/StarterPlayerScripts/ShootingStar.luau).
9. **Lens language.** `Camera.FieldOfView` is vertical degrees. `f = 12 / tan(fov / 2)` for 36 x 24: 14 mm is about 81 degrees, 24 mm 53, 35 mm 38, 50 mm 27, 85 mm 16. Low angle: camera 1 to 2 studs up, pitched up 15 to 35 degrees. High angle: 3 to 8 studs above eye height, down 20 to 45. A foreground object in the lower third. Rack focus is a tween on `DepthOfFieldEffect.FocusDistance`; set `Camera.Focus` by hand in Scriptable mode. [Camera](https://create.roblox.com/docs/reference/engine/classes/Camera), [DoF](https://create.roblox.com/docs/reference/engine/classes/DepthOfFieldEffect), [camera cutscenes](https://devforum.roblox.com/t/how-to-create-camera-cutscenes/1629318). Focal numbers are maths. Community FOV threads disagree, so these are our taste.
10. **Motion craft.** Non-linear eases. `Enum.EasingStyle.Back` overshoots and settles. Secondary action: strap, coat hem, cap brim lag the body by 2 to 4 frames. Shake: `math.noise` scaled by trauma squared, applied each frame and removed around the camera step. Letterbox bars tween in. [EasingStyle](https://create.roblox.com/docs/reference/engine/enums/EasingStyle), [curve editor](https://create.roblox.com/docs/animation/curve-editor), [camera shake guide](https://www.rocode.app/guides/roblox-camera-shake). Shake pattern and lag numbers are community guidance.

<!-- PART2 -->
