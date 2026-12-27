# Roblox visual references

What the best-looking Roblox games and intros do, and what each trick costs on a phone. Written for MERIDIAN. Every number has a source at the end. Facts we could not confirm are marked **UNCERTAIN**.

This is a reference file only. It changes no code. The upgrade plan built on it is [visual-upgrade-plan.md](../design/visual-upgrade-plan.md).

## 1. Method and what we could not verify

- Sources: Roblox Creator Hub docs, Roblox staff posts on the Developer Forum, community tutorials and teardowns with links, and Dwij's 12 TikTok clips plus 6 screenshots of ORV Roblox fan games.
- **The ORV fan games have no published technical breakdowns.** "Probability" (resplendencyrbx) is unreleased and has only a Discord. "ORV Blox" returned no results. We saw their look in stills and captions, not their settings. Everything said about them in section 2 is read from the screenshots, not from a developer.
- No developer of Deepwoken, Fisch, Doors, Pressure, Blade Ball or Jujutsu Shenanigans has published their Lighting, Atmosphere or VFX values. Where a claim comes from a community teardown or a third-party blog, it is marked as such.
- Roblox has no built-in planar or mirror reflection. "Wet asphalt reflection" is faked. Section 5 says how.
- We did not find a Roblox per-game VFX particle budget. The closest official numbers are the staff scene targets in section 6.

## 2. What the ORV clips show (read from Dwij's screenshots)

| Screen | What is good about it | What it maps to in MERIDIAN |
| --- | --- | --- |
| ORV Blox loading screen | Deep blue field. White book pages break into shards. A black figure falls through them. One white star compass logo. White caps title. Calm, almost no colour. | The `Title` shot and the watcher sky. Pages and shards as the one moving element. |
| azurrrre work in progress | A pale blue whiteout void. One character with a sword. Floating blue glass shards that hang in the air. One thin line of small text at the bottom. | Negative space sells scale better than detail. Few objects, large empty field, one accent. |
| Probability | Clean blue grid floor. Big bright sky with large clouds. Crisp dark blue HUD with stat bars and gold trim. Blue and gold logo. | The gold trim on a cold blue base. Our gold window already does this. The sky can carry more of the frame. |
| Probability flying ship clip | A ship crossing a dramatic cloud sky. Blade trails and a gold diamond HUD. | Cloud layer and depth haze behind a moving subject. Trails sell speed. |
| ORV ending train interior | Blue monochrome carriage built in a furniture system. Full depth: rails, hanging straps, poles, soft pools of light on seats. Five day build. | The single biggest gap in our carriage is detail depth: straps, poles, window frames, seat edges, light pools. |

Read together, the ORV look is: **cold blue world, white or gold accent, one moving motif (pages, shards), a clean minimal HUD, and a lot of empty blue sky.** It is not a busy look. It wins with restraint.

## 3. Lighting and sky: the stack that makes Roblox look good

| Technique | What it does | Source |
| --- | --- | --- |
| `Lighting.LightingStyle = Realistic` and `PrioritizeLightingQuality = true` | Sharp shadows and light detail. Roblox itself falls back to `Soft` on low-end phones. `Technology` is now superseded. | Unified Lighting announcement, LightStyle docs, artists onboarding |
| Low sun, not noon | A low sun gives long shadows and a clear light direction. Roblox tutorial recipe: `ClockTime = 9`, `GeographicLatitude = 78`. | Customize global lighting |
| `EnvironmentDiffuseScale` and `EnvironmentSpecularScale` | Sky colour bleeds into the world, and reflections appear on glossy surfaces. Staff say specular is what makes metal read as metal. | Lighting docs, skybox-in-Blender tutorial |
| `Atmosphere.Density` and `Offset` | Density is the amount of haze. High `Offset` gives a horizon silhouette. Low `Offset` blends distant objects into the sky, which reads as a huge, endless world. | Atmosphere docs, "make the map look big" thread |
| `Atmosphere.StartDistance` | New (December 2026). Keeps the first N studs clear, then haze builds. Sharp foreground and foggy distance. | StartDistance announcement |
| `Atmosphere.Haze`, `Glare`, `Decay`, `Color` | Coloured horizon band and a sun bloom in the haze. Glare and Decay need Haze above 0. Atmosphere needs a `Sky` to show. | Atmosphere reference, preset guide |
| `Sky` cube faces, `SkyboxOrientation`, `StarCount`, `CelestialBodiesShown` | Custom skybox from 6 images, or rotate one to move the mood. Turn off the default sun and moon. Staff rule: use far, distant horizons, not close objects. | Skybox docs, Custom Skyboxes 101, SkyboxOrientation beta |
| `Clouds` under `Terrain` (dynamic clouds) | Real moving cloud layer. `Cover`, `Density`, `Color`. Motion follows `Workspace.GlobalWind`. It needs an Atmosphere or it renders faint. | Clouds docs, skybox-in-Blender tutorial |
| `BloomEffect` | Makes bright colours glow. Restrained community recipe: Intensity 0.1, Size 0.4, Threshold 0.8. | Hyper-realistic lighting thread, post-processing docs |
| `ColorCorrectionEffect` and `ColorGradingEffect` | The "cinematic" look: saturation, contrast, tint, tonemapper. | Post-processing docs |
| `DepthOfFieldEffect` | Shallow focus on a hero object. Easy to overuse. Keep `FarIntensity` low. | Post-processing docs, showcase tips thread |
| `SunRaysEffect` | Visible light shafts. Easy to overuse. The showcase tips thread calls sun-rays the most common mistake. | Showcase tips thread |
| Post effects on `Camera` instead of `Lighting` | Effects parented to the cutscene camera affect only this player. Use this when the cutscene ends. | Post-processing docs |

**The "world reads huge" recipe:** low `Atmosphere.Offset` (0.1 to 0.3), a far horizon in the skybox, a second ring of far silhouettes at low contrast, a mid ring with some detail, and a small foreground object close to the camera. Three depth layers, strong haze separation. A parallax backdrop mesh beats a painted skybox for the far ring.

**Lighting traps staff name:** stacking two effects of the same kind, high Bloom turning the screen milky, Depth of Field tuned on a big monitor and unreadable on a phone, and `Future` extra shadow lights. Keep one Bloom, one ColorCorrection, one Atmosphere, one Sky. Turn shadows off on anything that does not need them.

## 4. VFX: exact features and what they cost

| Feature | Use it for | Cost note | Source |
| --- | --- | --- | --- |
| `Beam` | Light shafts, streaks, seams, magic lines between two `Attachment`s. `TextureSpeed` scrolls a texture. | Each beam costs a draw call. Beams keep full segment count at all quality levels. | Beam docs, Design for performance |
| `Trail` | Ribbon behind a moving object. Two attachments. | Same as a beam. Good for fast motion. | Trail docs |
| `ParticleEmitter` | Rain, sparks, dust, pages, fog. | **Rate cap 100 per second per emitter on mobile** (400 on PC). Each emitter costs 1 draw call even if idle. Size costs fill rate. `:Emit(n)` bypasses the automatic optimiser. | Particle emitter docs, staff optimisation post |
| Flipbooks on particles | Animated particle sheets, e.g. a smoke puff. `FlipbookLayout` Grid2x2 to Grid8x8 (64 frames), or `Custom` for any grid. Two emitters slightly offset hide repetition. | Costs overdraw, not much else. Keep the sheet small. | Particle docs, volcano tutorial, custom flipbook beta |
| Neon parts and emissive masks | Glowing windows, lights, gold. `SurfaceAppearance` has an emissive mask with `EmissiveStrength`, now live for published places. | Neon is cheap. Real `PointLight` and `SpotLight` with shadows are not. | Emissive masks announcement, SurfaceAppearance docs |
| `Highlight` | Outline or overlay on one object, for example the hero seat or Toll. | Draw-call heavy in bulk. 255 allowed per DataModel. | Highlight docs |
| `SurfaceGui` and `BillboardGui` | Screens in world, signs. | Burn draw calls fast. Keep few and cull or hide when far. | Staff optimisation post |
| Texture streaming | Engine loads mips on demand. | Prefer unique textures unless the atlas sits on batchable instanced parts. One needed mip can stream a whole atlas. | Textures docs, Texture Streaming announcement |

**Beams versus particles for light shafts.** Layered beams with a noise texture give the softest god rays, then DOORS-style volumetric fog. The community post that ships and measures it says plainly: **beams are less performant than particles.** The phone-friendly version is `LightInfluence` particles with a noise texture, emitted by code. DOORS gets its famous lamp cone the same way: particles coloured to match the `PointLight`.

**The mobile VFX rule:** fewer, larger particles, lifetime over rate, emit bursts on events, keep total emitters on screen low, and avoid layers of semi-transparent parts (overdraw). Roblox staff list partial transparency as a draw-call cost.

## 5. Wet reflections, gold glow and sky tricks without a AAA engine

- **Wet asphalt and water.** Roblox has no planar reflection. What works: a glossy dark base with high `EnvironmentSpecularScale`, plus fake reflection quads. For each lit window band, add a thin vertical streak below it, slightly transparent, the same colour, that dies with the light. Our current set already does this. Push it further with a subtle vertical gradient texture and one long horizontal "wet sheen" strip on the platform.
- **Puddles.** Flat, smooth parts with `Material = Glass` or a surface with low roughness, slightly above the road. They pick up the sky and nearby lights through the specular term.
- **Gold as the only warm light.** One warm `PointLight` per warm source, low range (8 to 16 studs), no shadows on phones. Warm Neon geometry does the rest. Keeping gold rare is what makes it read as special.
- **Starfield.** A dark `Sky` with `StarCount` above 0, or watcher lights as Neon parts. Parts stay visible on low graphics, Bloom does not. On a low setting watchers will be plain dots, so shape and spacing must carry it.
- **Fog cards.** For distant rain curtains or haze over water, use a few large, very transparent flat planes with a noise texture, or a single `Atmosphere`. Prefer the Atmosphere.

## 6. Mobile and phone budgets

Roblox staff numbers for **60 FPS on 90 percent or more of phones without auto-downgrade**, August 2024:

| Budget | Target |
| --- | --- |
| Triangles in scene | 500,000 |
| Draw calls in scene | 500 |
| Client memory | under 1.3 GB (for 2 GB phones class) |
| Network receive | under 50 KB/s |

The official docs give a looser method: find your own baseline, stay under about 1,000,000 triangles and 1,000 draw calls. These are whole-game numbers. A scripted cutscene is a small slice of a game and should stay well below them.

What else the sources say:

- **Each ParticleEmitter and each Beam costs one draw call.** Forty emitters on screen is forty draw calls. Beams and particles each cost one.
- **Instancing batches identical meshes** with the same mesh and material into one draw call. Kitbashing scale and rotation variation is nearly free. This is the main reason to move repeated pieces (towers, seats, cranes, pages) to shared meshes.
- **Unique TextureIds and DecalIds count as their own materials.** Fewer textures means fewer draw calls.
- **Overdraw is the real VFX cost.** Semi-transparent layers force repeated pixel work. Avoid partial transparency except 0 or 1 where you can, and keep particles small or few.
- **Lights:** shadows on lights are expensive in `Future` and `Realistic`. Staff advice: limit range and angle, use fewer lights, turn `Shadows` off on lights that do not need them, set `CastShadows = false` on detail parts.
- **Texture sizes:** 256 px for about 5 stud objects, 512 px for 10, 1024 px for 20. Max 4096. Default part materials are about 1024 px per 8 stud face. One shared atlas is enough for all our small cutscene meshes.
- **Scale VFX to device quality.** Read `UserSettings():GameSettings.SavedQualityLevel`, normalise by `MaximumQualityLevel`, and scale particle counts or emitter enable. Note `:Emit()` bypasses the automatic optimiser, so scale it yourself.
- **Measure on device, not in Studio.** Studio's device emulator is the first check. A midrange Android tablet is the realistic target. Use the MicroProfiler (it shows `updateParticles` and dynamic parts) and Scene Analysis (instance composition, memory labels).
- **StreamingEnabled** is a whole-game setting that cannot be turned on from a script. `Model.LevelOfDetail = SLIM` gives multi-LOD composite meshes and fewer draw calls for big models. For a client-built cutscene the nearest win is to build meshes, not thousands of parts, and to build them once before the title shows.

## 7. Game by game: what is verified and what is copied

| Game | What looks good | Verified technique | Mobile cost |
| --- | --- | --- | --- |
| **Deepwoken** | Vast sea, weather, moody light | Co-dev: custom skinned mesh ocean with PBR textures, "truly infinite ocean". Camera-parented snow particles for weather. Community threads copy its lighting with fog and per-zone emitters. | Skinned mesh plus PBR is a real cost on low-end phones. Higher quality tiers of the engine simplify it. |
| **Fisch** | Realistic maps, glowing fish | Dev post: skins use sparkle and glow particles with a vague light source. Community: the look leans on the pre-2022 default materials (`MaterialService.Use2022Materials = false`). Day/night cycle about 25 minutes. | Light. Particles are few. Day/night cycle is a tweak of `ClockTime`. |
| **Doors** | Pitch dark rooms lit by placed lamps, light cones | The room is near black. Placed lamps do the lighting. Dark-room effect = tween `FogStart/FogEnd` plus a camera `ColorCorrectionEffect`. The light cone is particles blended with the lamp `PointLight`. | Low. A handful of lights with no shadows, one emitter per cone. |
| **Pressure** | Cold underwater horror, bioluminescence, wet surfaces | **UNCERTAIN**, third-party analysis only: dark ambient, selective local lights, cold blue-green grade, wet surfaces, fog and colour correction swapped per depth band. | Zone swaps are cheap. |
| **Blade Ball** | Fast readable trails and hits | **UNCERTAIN**, community teardown: Trail plus PointLight, colour shift with speed, parry flash and ring, Highlight on the target. Design priority is readability. | Trails and Highlights are cheap in small numbers. |
| **Jujutsu Shenanigans** | Sharp, clear combat VFX | Verified: the game ships a skill builder with a Particle Emitter block and 47 built-in visual effects. VFX is data-driven and reuses loaded assets. Teardown: bright core, dark outline, short lifetime, hitstop and weighted shake. | Low, because effects are shared and short. |
| **ORV fan clips** | Cold blue restraint, pages, shards, clean HUD | No source. Read from screenshots in section 2. | Not measured. |

## 8. Cinematic intro techniques

- **Scripted camera:** `Camera.CameraType = Scriptable`, set `CFrame` each frame or tween it with `TweenService`, then restore `Custom` at the end. This is what our cutscene already does.
- **Keyframed camera path:** store `CFrame` keys and step them on `RenderStepped`. Good for hand-tuned arcs. Our bezier math gives the same result without keys.
- **Handheld feel:** a small deterministic shake, decayed over time. Too much shake reads as noise.
- **Menu or intro scenery:** park a camera part, Scriptable, narrow FOV, slow drift. A `BlurEffect` tweened on the camera is the standard menu blur.
- **Title cards:** `ViewportFrame` with its own camera and `WorldModel`, or a 2D `ScreenGui` with a `UIGradient` reveal. Letterbox bars tweened in as a frame.
- **Rule of the shot:** one idea per shot, clean cuts, and an ease on every move. Roblox community guidance says Sine or Quad InOut and 0.25 to 0.6 s for UI, longer for camera. Slow in, settle, cut.
- **Capture versus ship:** showcase clips are recorded at max graphics and 4K. Players on phones see lower quality. Ship for the phone frame and test at graphics level 1.

## 9. Sources

Roblox official:

- Unified Lighting live: https://devforum.roblox.com/t/let-there-be-unified-light-fully-live/3401512
- Global lighting: https://create.roblox.com/docs/environment/lighting
- Lighting class: https://create.roblox.com/docs/reference/engine/classes/Lighting
- LightingStyle enum: https://create.roblox.com/docs/reference/engine/enums/LightingStyle
- Artists onboarding: https://create.roblox.com/docs/onboarding/artists
- Atmosphere: https://create.roblox.com/docs/environment/atmosphere
- Atmosphere class: https://create.roblox.com/docs/reference/engine/classes/Atmosphere
- StartDistance announcement: https://devforum.roblox.com/t/atmosphere-fog-can-now-start-away-from-the-camera/5025106
- Skyboxes: https://create.roblox.com/docs/environment/skybox
- Sky class: https://create.roblox.com/docs/reference/engine/classes/Sky
- SkyboxOrientation beta: https://devforum.roblox.com/t/studio-beta-beyond-static-skies-rotate-your-worlds-with-skyboxorientation/3674945
- Dynamic clouds: https://create.roblox.com/docs/environment/clouds
- Clouds class: https://create.roblox.com/docs/reference/engine/classes/Clouds
- Post-processing effects: https://create.roblox.com/docs/environment/post-processing-effects
- Beams: https://create.roblox.com/docs/effects/beams
- Trails: https://create.roblox.com/docs/effects/trails
- Particle emitters: https://create.roblox.com/docs/effects/particle-emitters
- Custom flipbook layouts: https://devforum.roblox.com/t/client-beta-optimize-your-particle-animations-with-custom-flipbook-layouts/4005128
- Volcano VFX tutorial: https://create.roblox.com/docs/tutorials/building/effects/creating-volcanoes
- Emissive masks live: https://devforum.roblox.com/t/emissive-masks-are-now-live-for-published-experiences/4357705
- SurfaceAppearance: https://create.roblox.com/docs/art/modeling/surface-appearance
- Material reference: https://create.roblox.com/docs/art/modeling/material-reference
- Highlight class: https://create.roblox.com/docs/reference/engine/classes/Highlight
- Highlight limit update: https://devforum.roblox.com/t/lights-camera-more-highlights/4061534
- Texture specs: https://create.roblox.com/docs/art/modeling/texture-specifications
- Textures and decals, texture streaming: https://create.roblox.com/docs/parts/textures-decals
- Texture streaming announcement: https://devforum.roblox.com/t/introducing-texture-streaming/4144855
- Design for performance: https://create.roblox.com/docs/performance-optimization/design
- Improve performance: https://create.roblox.com/docs/performance-optimization/improve
- Instance streaming: https://create.roblox.com/docs/workspace/streaming
- Model.LevelOfDetail and SLIM: https://create.roblox.com/docs/reference/engine/classes/Model/LevelOfDetail
- MicroProfiler: https://create.roblox.com/docs/performance-optimization/microprofiler
- Scene Analysis: https://create.roblox.com/docs/performance-optimization/scene-analysis
- Test on hardware: https://create.roblox.com/docs/performance-optimization/test-on-hardware

Roblox staff and community:

- Real world building and scripting optimization (Roblox staff): https://devforum.roblox.com/t/real-world-building-and-scripting-optimization-for-roblox/3127146
- How to optimize your builds checklist: https://devforum.roblox.com/t/how-to-optimize-your-builds-checklist/3232350
- Custom Skyboxes 101 (Roblox staff): https://devforum.roblox.com/t/custom-skyboxes-101/2849003
- Texture atlases, foliage and meshes (Roblox staff): https://devforum.roblox.com/t/texture-atlases-creating-foliage-texture-and-meshes/3171224
- Creating custom skyboxes with Blender: https://devforum.roblox.com/t/creating-custom-skyboxes-using-blender-crafting-stunning-atmospheres/3134324
- Customize global lighting tutorial: https://create.roblox.com/docs/tutorials/curriculums/core/building/customize-global-lighting
- Building and showcase tips: https://devforum.roblox.com/t/building-and-showcase-tips-update/639045
- Volumetric lighting and fog implementation: https://devforum.roblox.com/t/new-volumetric-lighting-fog-implementation/3164737
- Make the map look big: https://devforum.roblox.com/t/how-do-i-make-the-map-look-big/854832
- Background terrain meshes for scale: https://devforum.roblox.com/t/how-to-optimally-use-special-meshes-for-background-terrain/2698599
- Open world map tutorial: https://devforum.roblox.com/t/ruskis-tutorial-5-how-to-design-an-open-world-map/3554962
- DoF and SunRays caution: https://devforum.roblox.com/t/improve-lighting-step-by-step/1387033
- Camera cutscenes: https://devforum.roblox.com/t/how-to-create-camera-cutscenes/1629318
- Camera animations: https://devforum.roblox.com/t/camera-animations-for-cutscenes-and-gameplay/1181691
- Menu scenery shot: https://devforum.roblox.com/t/advanced-main-menu-with-cool-scenery/1362146
- Intro with ViewportFrames: https://devforum.roblox.com/t/intro-ui-i-made-using-viewportframes/664210
- Performance scaling with quality level: https://devforum.roblox.com/t/performance-considerations-improvements-and-optimizations-when-making-a-game/817499

Game notes (weak sources marked **UNCERTAIN** in the table):

- Deepwoken ocean: https://x.com/ArchRBX/status/1338639001780162562
- Deepwoken style lighting thread: https://devforum.roblox.com/t/achieving-this-particle-effect/2185980
- Fisch feedback post: https://devforum.roblox.com/t/feedback-on-my-fishing-game-fisch/2996415
- Fisch pre-2022 materials: https://devforum.roblox.com/t/fischabyss-texture-help/4375842
- Doors dark room: https://devforum.roblox.com/t/doors-like-dark-room-system/2546304
- Doors volumetric light: https://devforum.roblox.com/t/how-to-make-volumetric-light-like-in-the-last-room-from-the-game-doors/3139990
- Jujutsu Shenanigans particle emitter: https://allthings.how/jujutsu-shenanigans-how-to-use-the-particle-emitter-in-the-skill-builder
- Pressure lighting analysis (third party, uncertain): https://trendsmask.com/how-did-the-game-pressure-in-roblox-do-its-lighting-roblox-studio-692267.html
- Community VFX teardown notes (third party, uncertain): https://github.com/Filhao2019/Roblox-Obsidian-Vault
- ORV Probability Discord: https://discord.com/servers/in-dev-probability-1451248754001711198
- ORV Roblox fan projects: https://www.reddit.com/r/OmniscientReader/comments/1f0x602/making_an_orv_roblox_game_heres_the_full_gameplay
