# Cinematic art direction: the Meridian opening

Research notes and the rules the opening cutscene follows. Written for the v7
cutscene pass (giant, streets, camera). Every link below was opened and read
while writing this file.

## 1. What makes Roblox cinematics read as high budget

Sources:

- Roblox Creator docs, post-processing effects (Bloom, Blur, DepthOfField,
  ColorCorrection, SunRays on Lighting or on a Camera):
  https://create.roblox.com/docs/environment/post-processing-effects
- Roblox Creator docs, Atmosphere (Density, Offset, StartDistance, Haze, Glare,
  Color, Decay):
  https://create.roblox.com/docs/environment/atmosphere and
  https://create.roblox.com/docs/reference/engine/classes/Atmosphere
- Roblox Creator docs, free camera (built for cinematic screenshots and video):
  https://create.roblox.com/docs/workspace/camera/free-camera
- Unified Lighting announcement (Future maps to LightingStyle = Realistic plus
  PrioritizeLightingQuality):
  https://devforum.roblox.com/t/let-there-be-unified-light-unified-lighting-is-fully-live/3401512
- Roblox Creator docs, PBR textures through SurfaceAppearance (color, normal,
  roughness, metalness, emissive; one material per mesh):
  https://create.roblox.com/docs/art/modeling/surface-appearance
- Roblox Creator docs, mesh specifications (20,000 triangles per mesh,
  watertight, quads) and texture specifications (size the map to the object):
  https://create.roblox.com/docs/art/modeling/specifications and
  https://create.roblox.com/docs/art/modeling/texture-specifications
- Frontlines (MAXIMILLIAN), Roblox newsroom interview: the team wanted to see
  if high fidelity was possible, and the sequel added reflective materials,
  higher quality models and bespoke assets:
  https://about.roblox.com/newsroom/2026/07/roblox-studio-fidelity-creator-interviews-twin-atlas-fluorlite-maximillian-ecos
  and https://www.pocketgamer.biz/maximilian-studios-on-the-success-of-frontlines-you-dont-need-a-3000-rig-or-a-500-console-you-can-boot-it-up-on-your-mobile-device
- Deadline (RECOIL Group) and Neon District (InfiniteEffect): both are live
  showcase experiences. Public material is wiki, video and community breakdown
  only. No official art direction writeup exists, so treat their look as
  evidence of what ships, not as a how-to.

Rules we take:

1. Grade per shot on the cutscene Camera and keep the Lighting objects
   consistent. A shot carries its own look, the game carries another.
2. Realistic lighting style with quality priority on. Soft style is only for a
   dream beat.
3. Atmosphere is the depth separator. Density, StartDistance, Haze and Glare
   set how far the far skyline sits behind the subject.
4. Every hero prop gets a normal map and a roughness value. Reflective wet
   surfaces are the single biggest fidelity jump named by the Frontlines team.
5. Keep each mesh under 20,000 triangles and size textures to the object. The
   phone frame is the budget that decides what ships.

## 2. The Omniscient Reader opening

Sources:

- TenAsia, behind the scenes with cinematographer Jeon Hye-jin (over 80 percent
  of cuts are VFX shots, heavy storyboard and pre-visualization, internal
  monologue shots framed very close):
  https://www.tenasia.com/movie/2025071123734
- TenAsia, the subway scenario cold open:
  https://www.tenasia.com/movie/2025080525304
- Chosun, director Kim Byung-woo: the subway set was flipped, and the opening
  monster was given no eyes so attention stays on the characters:
  https://www.chosun.com/english/kpop-culture-en/2025/07/25/KH2UXD6A4RGCTISSXKGYVSQ3EI
- Critics At Large, on frames that hold two times at once and a crane reveal:
  https://www.criticsatlarge.ca/2025/08/reductio-ad-absurdumomniscient-reader.html

Rules we take:

1. Grey-box and pre-visualize first. If the beat does not read without light,
   more light will not save it.
2. Push the reader's camera in. Hero and the phone are close and slightly off
   the lens axis, like a secret being shared.
3. Strip the threat's face. The giant's eyes are the only readable feature on
   a dark body, so the eye line carries the threat and the human carries the
   reaction.
4. Flip the familiar. The giant rises under the bridge the characters were
   just riding over, so an everyday place becomes wrong without a new set.

## 3. Persona 5 and Cyberpunk 2077 in-game shots

Sources:

- Persona Central, Persona 5 UI panel concepts (a white centre line steers the
  eye, brightness maps to information priority, layout and angle change
  between tiers):
  https://personacentral.com/persona-5-panel-concept-development-ui
- Famitsu, the same CEDEC+KYUSHU talk:
  https://www.famitsu.com/news/201711/13145540.html
- Eurogamer, on why the style exists:
  https://www.eurogamer.net/lets-talk-about-persona-5s-menus
- Foundry, Cyberpunk 2077 lighting (physically correct PBR, fully dynamic
  lighting, a HUD that is part of the world):
  https://www.foundry.com/insights/film-tv/cyberpunk-2077-night-city-nuke
- 80.lv, lighting and environments for Night City (colour script per district,
  keep set dressing simple where shadows tell the story):
  https://80.lv/articles/creating-lighting-and-environments-for-cyberpunk-2077
- 80.lv, Night City built by hand, scenes composed and lit for whoever stands
  in them:
  https://80.lv/articles/interview-how-cyberpunk-2077-s-night-city-was-built-almost-entirely-by-hand
- Game Developer, cinematics merged with interactivity:
  https://www.gamedeveloper.com/design/hidden-choices-small-ripples-how-cdpr-merged-cinematics-and-interactivity-in-cyberpunk-2077

Rules we take:

1. One graphic line through the frame steers the eye. The gold seam, the
   bridge truss and the window mullion are those lines.
2. Brightness equals importance. The phone screen, the gold seam, the giant's
   eyes and the station sign are the brightest things in their frames. Nothing
   else competes.
3. Change layout and angle between beats, not only content.
4. Make the interface diegetic. The phone, the station sign and the gold window
   live in the world, not floating over it.
5. Give each place a colour script: cold blue outside, amber inside the
   carriage, gold only for the trial.

## 4. Unreal Engine and Unity guidance

Sources:

- Unreal Engine, cinematic cameras (Cine Camera Actor, focal length, F-stop,
  presets):
  https://dev.epicgames.com/documentation/unreal-engine/cinematic-cameras-in-unreal-engine
- Unreal Engine, Camera Cut Track (cuts and blends of transform, depth of
  field and focal length):
  https://dev.epicgames.com/documentation/unreal-engine/cinematic-camera-cut-track-in-unreal-engine
- Unreal Engine, cinematic depth of field (focal length, aperture, distance to
  subject):
  https://dev.epicgames.com/documentation/unreal-engine/cinematic-depth-of-field-in-unreal-engine
- Epic, UEFN composition techniques (rule of thirds) and camera movement and
  framing:
  https://dev.epicgames.com/documentation/en-us/fortnite/making-cinematics-1-composition-techniques-in-unreal-editor-for-fortnite
  and
  https://dev.epicgames.com/documentation/en-us/uefn/making-cinematics-3-camera-movement-and-framing-in-unreal-editor-for-fortnite
- Epic, UEFN lighting and colour (three-point lighting: key at 45 degrees,
  fill opposite, back light behind for contours, movable lights):
  https://dev.epicgames.com/documentation/fortnite/making-cinematics-2-lighting-and-color-in-unreal-editor-for-fortnite
- Unity Learn, a 35 mm lens for neutral framing, with 28 and 50 mm compares:
  https://learn.unity.com/tutorial/lesson-5-2-getting-started-with-cinemachine
- Unity Learn, per-shot post processing and Bokeh depth of field with focus
  distance set to the subject:
  https://learn.unity.com/course/real-time-animated-storytelling/unit/unit-6-adding-visual-fidelity-through-lighting/tutorial/lesson-6-4-adding-post-processing-effects-per-camera-shot

Rules we take:

1. One camera per shot, cut between them. Our shot list is already one camera
   per shot with its own position, look and focal length keys.
2. Depth of field is three values: focal length, aperture, focus distance.
   Focus distance is measured to the subject, never guessed.
3. 35 mm (about 40 degrees vertical field of view at 16:9) is the neutral
   lens. Wide shows space. Long isolates.
4. Block on the rule of thirds and name the shot by framing type.
5. Key at 45 degrees, fill opposite, rim behind. The rim is what separates a
   hero from a busy background.
6. Hard cut when the story cuts. Blend depth of field and focal length with
   the camera so the eye does not jump.

## 5. How the v7 pass applies this

| Area | Rule from above | What the code does |
| --- | --- | --- |
| Blocked shots | Grey-box first, rule of thirds | Camera keys in `CutsceneData` moved for Title, City, Arrival, Dive, StillWater, StopPA, Toll, Release so no post, roof, ceiling, rack or page sits across the lens |
| Train windows | Brightness equals importance | Car windows dimmed from near-white to amber so blown-out panes stop filling Title, WindowIn and Dive |
| Shadows | Three-point lighting, shadows tell the story | `Lighting.GlobalShadows` on for the cutscene, tight shadow range |
| Rain | Atmosphere as a depth separator | Rain streaks thicker and brighter, wet surfaces keep their sheen |
| StillWater | Keep the middle clear | Paper shards moved to the left foreground instead of across the fin |
| Grade | Colour script per place | Cold exterior, amber carriage, gold only for the trial |

## 6. What is still open

- Baked normal and roughness maps for the giant (Blender bake and Studio
  SurfaceAppearance import) are specified above but not shipped this pass.
- Deadline and Neon District have no official art direction source. Any rule
  claimed from them would be invented, so none is used.

## 7. v8 pass: baked meshes, light rigs and set dressing

### Blender assets (blender/v8_assets.py, Blender 4.2.9, headless, no paid assets)

Each mesh is built from bevelled parts, smooth shaded with an angle split, UV
unwrapped, then Cycles bakes base colour, normal, roughness and AO at 256 or
512 px. The GLB carries albedo (base colour times AO), normal and roughness.
Studio's Import dialog uploaded the maps and created a SurfaceAppearance, so
every mesh below already has PBR maps applied. The .rbxmx files in
assets/models hold the MeshPart and its SurfaceAppearance ids.

| Mesh | Asset id | Colour / Normal / Roughness map ids | Used in |
| --- | --- | --- | --- |
| Mrd_GiantBody | 125533329340175 | 71340127491141 / 77177867899279 / 122757821331145 | Giant body, Giant and WatcherRows shots (CutsceneSet.buildGiant) |
| Mrd_MonsterFin | 107414874721058 | 129956492566942 / 100656759292535 / 122541523123463 | StillWater fin (CutsceneSet.buildNightSea) |
| Mrd_PlatformLamp | 113499153036743 | 77469139792679 / 99980647051539 / 119532104051539 | Marlow Street platform lamps, Arrival and Dive |
| Mrd_TrainCarriage | 126449474445251 | 111767292908306 / 132025592004003 / 137559191508588 | Hero car shell with cut windows and door frame, Arrival, Dive, City |
| Mrd_ClockTowerTop | 106354581514571 | 74531380316666 / 112769122056222 / 90111348599848 | Clock tower on the harbour front, City and Giant shots |
| GiantHeadMesh (v7) | 134212674564585 | none (flat colour) | Giant head |

### Light and air (CutsceneRig.luau)

- One named rig per shot: key, rim and soft fill, three SpotLights re-aimed
  from the shot table, so the phone pays for three extra lights in total.
- Dust motes in the carriage on the ten interior shots (one emitter).
- Platform steam at Marlow Street, Arrival and Dive (two emitters).
- Light shafts on Hero, WindowOpens, Toll and Tunnel (up to four thin beams).
- One small lens flare that only shows when its shot's light source is in frame.
- Rack focus on Hero, WindowIn, Toll, StillWater and Giant.
- Handheld float on City, Arrival, HarbourDark, StreetsOut, Giant, StillWater
  and WatcherRows; lens table of 17 focal lengths in CutsceneCamera.

### Set dressing (CutsceneSet.buildCity)

Warm and cool window grids on every tower, rooftop clutter, antenna masts with
red beacons, a tower crane with jib, tie rods and hook, a clock tower, a muted
nebula band and a linked constellation behind the far skyline (City shot only).

### Material library (Part 3)

assets/textures and docs/design/material-library.md from the cloud chat were not
on main when this pass ran, so the shared material upload step is left for the
next turn. The PBR maps that did ship are the baked maps on the five v8 meshes
above.
