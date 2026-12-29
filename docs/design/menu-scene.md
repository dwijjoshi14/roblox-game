# Menu scene

The main menu 3D scene (`src/client/Menu`, site at (-2000, 0, 0)). Rebuilt to match
`docs/design/cinematic-art-direction.md`. This file holds the scene detail; the flow, UI
and playtest checklist live in `docs/design/loading-menu-flow.md`.

**3D scene behind the UI** (client only, its own site at (-2000, 0, 0), far from the cutscene set). Rebuilt to match `docs/design/cinematic-art-direction.md`:

- **Train.** No box cars. Rounded roof barrel, dark skirt, rust and brass trims, belt line, bogies and coupler. Camera side has an inset window band: dark recess, warm Neon strip with a SurfaceGui `WindowGlow` gradient (bright top, amber bottom), brass top frame and sill, five mullions. One door pair per car with a cyan rubber edge seal and a lit door glass. Rivets and panel lines are thin trim parts. The front end cap has a windscreen, marker lights, a headlight lens with a warm `SpotLight` (brightness 4.5, range 62, no shadows), a `HeadlightCone` Beam from the lens to a far anchor, and a small `HeadlightMotes` emitter inside the cone. The whole train idles with a slow sideways tilt, a small settle bob and a dip when the ghost passes.
- **Platform.** Tiled floor (13 dark grout strips), a glass `WetSheen` slab, 5 glass puddles with `Reflectance`, 4 warm Neon `LampReflection` streaks on the floor under the lamps. Canopy with fascias and gold edging, 4 truss bays (post, roof tie, diagonal `TrussBrace`), 4 hanging lamps (rod, shade, brass rim, bulb, halo) whose `PointLight`s flicker with a fast shimmer and a rare brownout dip. Two benches with lip, back and arm trims. A sign post with the `MARLOW STREET / 21:07` SurfaceGui in Michroma and gold mono (moved to x 5 so it sits right of the menu column). A route board on two posts with `MenuData.Menu.RouteBoard`. A rubbish bin with rim and slot.
- **Clock tower** at (68, 0, -26), right of the menu column and above the train: plinth, base, band, cornices, upper stage, three stepped roof slabs, metal spire, corner pilasters, 3 dark silhouette towers around it and a roof water tank behind the platform. The dial has a Neon gold `DialGlow` disc behind it, a brass `DialRim`, a dark `ClockFace` plate with a SurfaceGui of 12 ticks and 12 roman numerals from `MenuData.Menu.Numerals`, a gold hub, and a `DialGlass` disc in front of the hands. Hour, minute and second hands run backwards, and every 5.5 s all three snap forward for one frame. One gold `PointLight` sits behind the dial.
- **City, three layers.** 7 near blocks (`NearBuilding` + parapet) with lit window grids from the committed image `assets/menu/window_grid.png` applied as a `Texture` on the front face with colour above 1 so the windows read as emissive; when the texture slots are empty the blocks use 3 Neon window bars each as a fallback. 8 `MidTower`s with roof blocks and two cold Neon strips each. A 12 slab `FarRing` in haze. Plus the sky motifs from the loading screen: two `NebulaGlow` balls, 12 stars, 11 gold `ConstellationLink` Beams, 3 gold `SystemLine` BillboardGuis.
- **Sky and atmosphere.** `Terrain.Clouds` (Cover 0.5, Density 0.3, colour `#2A3858`) moved by `workspace.GlobalWind` (2, 0, -1). 4 drifting `FogBand` sheets low at the platform edge.
- **Weather.** `Rain` emitter on a rig that follows the camera (rate 70, 40 on touch only devices), `SplashRings` emitter on a puddle over a `Ring` texture and growth from 0.12 to 1.5 studs, `CanopyDrip` emitter at the canopy edge with gravity, `DustMotes` emitters in two lamp cones (off on touch only devices).
- **Ghost train.** 16 s loop: arrives from the west, holds and slides past the platform, leaves east and fades. Adds a cyan `GhostGlow` PointLight, a cyan `GhostHighlight`, and a soft camera shake plus a train dip as it arrives.
- **Camera.** Slow Lissajous drift, handheld breathing (about 0.1 stud at 0.4 to 0.6 Hz), a small roll sway, and the ghost shake. FOV 55. `DepthOfFieldEffect` (`MenuDof`, focus 38, FarIntensity 0.3, InFocusRadius 1.4, NearIntensity 0.12) on keyboard devices only.
- **Grade** from `docs/design/cinematic-art-direction.md`: Realistic lighting style where present, ClockTime 21.1, cold blue Ambient and OutdoorAmbient, EnvironmentDiffuseScale 0.6, EnvironmentSpecularScale 1.0, Sky with StarCount 3000 and CelestialBodiesShown true (Sun and Moon angular size 0), Atmosphere (density 0.36, offset 0.35, StartDistance 120, Haze 2.4, Glare 0.15, colour `#16223C`, decay `#3A2E66`), ColorCorrection (brightness -0.02, contrast 0.18, saturation -0.08, tint `#D6E2FF`), Bloom (intensity 0.55, size 18, threshold 0.95). Gold is the only warm light.
- **Code layout.** `MenuKit.luau` holds the palette, site origin and part helpers. `MenuTrain.luau` builds the train. `MenuStation.luau` builds the platform and clock tower. `MenuBackdrop.luau` builds the city, sky, fog, weather, ghost train and pages. `MenuScene.luau` grades the light, moves the clouds, runs the one update loop and counts the budget. `MenuUI.luau` and `MenuController.luau` are unchanged.
- **Texture slots.** `MenuData.Menu.Textures` (WindowGrid, Glow, Ring, RainStreak) start empty. To light up the committed images: open Studio, upload the four files in `assets/menu/` in the Asset Manager, and paste the ids into those slots. No id is invented in code. The files are made by `python3 design/menu/make_textures.py` (Pillow, deterministic, no network).
- **Everything is captured on start and restored on close:** camera type, CFrame and FOV, the Lighting properties, the LightingStyle flags, the effect objects (Sky, Atmosphere, ColorCorrection, Bloom, and DoF when made), Clouds (Cover, Density, Color) and GlobalWind.
- **Phone budget and counts.** The scene counts itself on build against `MenuScene.Budget` (360 parts, 8 lights, 7 emitters, 14 beams) and warns if it goes over. Counted from the builder: **310 parts, 7 lights, 6 emitters, 12 beams** with the window grid texture, **331 parts** with the Neon fallback bars. Before this pass: 93 parts, 3 lights, 1 emitter, 11 beams. No light casts shadows. Emitter rates are 70, 16, 14, 10, 10, 4 particles per second (all under the 100 cap). Touch only devices (no keyboard) turn off Clouds, GlobalWind, DoF, the 2 dust emitters and the headlight motes, and drop rain to 40 and splash to 9. One RenderStepped loop.

## Title sequence pass (2026-12-27)

Spec and sources: [title-sequence.md](title-sequence.md).

- **Gold window reveal.** A 9 part gold window gate (two pillars, top, bottom, mullion, transom, two warm glass panes, one lamp) stands at x -44 on the reveal path, with one warm PointLight. `MenuScene` starts the camera behind it at (site - 62, 8.2, 9.5) looking at the gate and pushes through the panes over 2.6 s to the low platform position, look easing to the platform and tower, FOV 42 to 55, ease out cubic. `MenuUI` plays a warm glass pane with a gold frame in a `CanvasGroup` (ZIndex 70) that scales to 3.6 and fades via `GroupTransparency` (1.7 s, 1.2 s on touch), then hides.
- **Set additions.** Title sign above the platform (board, two gold trims, one warm neon strip, SurfaceGui with MERIDIAN in gold Michroma and `NOCTURNE // HARBOR LINE · 21:07`), two tower reflection streaks on the wet floor, two large `SkyGlow` neon glow balls behind the skyline, and `SkySpin`: nebula, stars and constellation links now turn 0.012 rad per second around the harbour. System line billboards stay fixed.
- **Grade raised.** Ambient `#222C4A`, OutdoorAmbient `#3C4E7A`, Brightness 2.6, ExposureCompensation 0.0, EnvironmentDiffuseScale 0.75, Atmosphere density 0.42, Haze 3.0, Glare 0.25, colour `#22335A`, decay `#4A3A7A`, ColorCorrection brightness 0.0, contrast 0.14, saturation -0.04, Bloom 0.55 / 20 / threshold 0.9.
- **Departure board menu (`MenuUI`).** Navy glass board with gold stroke, `DEPARTURES // MARLOW STREET 21:07` header, gold hairline, numbered rows `01` to `04`, a 3 px left accent bar (cyan idle, gold selected), warm gold selected text, rows at least `Theme.TouchTarget + 4` (48 px). On touch only devices the idle flicker and ghost copy are off and the row fill is more solid. CONTINUE still shows only when `hasSave` is true.
- **Counts with the additions.** 327 parts, 8 lights, 6 emitters, 12 beams (inside the 360 / 8 / 7 / 14 budget). No new emitters or beams. One new PointLight for the gate. No shadows. One RenderStepped loop. The counts come from the builder, not from a running place.

## Round 8: Voxel is the source of truth

`default.project.json` sets `Lighting.Technology = Voxel` (Rojo writes token
`1`; older builds wrote Compatibility) together with the base grade:
Brightness 2.6, ClockTime 0, ExposureCompensation 0.08,
EnvironmentDiffuseScale 0.85, EnvironmentSpecularScale 1, FogStart 56,
FogEnd 500, LightingStyle Realistic, PrioritizeLightingQuality true.

`build/Place_r8e.rbxlx` carries `<token name="Technology">1</token>`.
Do not go back to Compatibility: fix lighting problems under Voxel.

Hero light pass (round 8): the gold ticket window / MERIDIAN sign is the one
hero light (ticketLight 3.3 base, range 30). Every other menu light is dimmer
and shorter: lamp 1.0 R16, clock 0.85 R16, quay 0.6 R10, tunnel 0.7 R16,
platform lamp 1.0 R20 (base 0.9), east wing 1.1 R22, ghost train 1.2 (cold blue
`#8FB4F0`, dimmer body and windows). The AirRule Menu space was raised for
Voxel: ambient {42,58,98}, outdoorAmbient {64,86,132}, brightness 2.6,
diffuse 0.85, exposure 0.08, haze 2.0, glare 0.09. Ordering rules in
`AirRule.validate()` still hold (density rising, fogEnd falling).

## Round 9: the dark middle fix

Under Voxel at ClockTime 0 the Menu grade was too heavy. Measured levers:
`Lighting.Ambient` and `ExposureCompensation` barely move the frame in Studio
Play, and `LightingStyle` is Soft in Play regardless of the place file (the
file carries token 0 = Realistic, Studio Play reports Soft). The working
levers are the colour correction lift and the Atmosphere colour.
`AirRule` Menu now carries `gradeBrightness = 0.09`, contrast 0.08, tint
{235,240,255}, air colour {64,96,170}, decay {52,84,150}, haze 1.2, glare 0.2,
and the menu lamps are 1.25/1.0/1.1/1.3 with the gold ticket window at 3.3 as
the hero. The ghost train light `GhostGlow` keeps a 0.7 base at range 46 as
the cool mid ground fill. Average screen brightness (0..255): default 23.3,
platform 23.7, east wing 19.6 (round 8: 14.1 / 14.7 / 12.0).

Round 10: the flat blue and pale cards in the menu frame were the sky shells, not
lighting. `MenuBackdrop` put a Texture on six faces of big Ball shells (a Texture
on a Ball draws as a flat quad) and three big Neon nebula balls whose flat colour
showed between the towers; the low Neon CityGlow plane also hazed into a pale
card. All five balls, the Textures and CityGlow are removed. The engine Sky
carries the star field, the constellation stars and lines stay on `SkyRig`, and
one soft NebulaGlow sprite (the uploaded Nebula image, transparency 0.7) rides
the rig. The world MERIDIAN sign moved from x = 4 to x = 13 so it clears the HUD
wordmark. Menu `gradeBrightness` 0.09 -> 0.12, Trial 0.07, Tunnel 0.06; the
trial and cutscene colour correction now read `air.gradeBrightness` instead of
0. Average screen brightness (0..255): default 27.3, platform 27.0, east wing
24.4 (round 9: 23.3 / 23.7 / 19.6). One pale hazed Set/Terrain corner still
shows at the top-left of the first crane key; open.

Round 11: the pale hazed corner at the top-left of the first crane key was not
terrain. Ray-casts from the first-key camera hit `FarRing` slab 4 (24 x 46 x 12
at local (2, 23, -20)) at 39 to 44 studs: the ring closed at z = 0, so its front
slabs stood beside the camera and hazed to a pale periwinkle quad. The ring
centre moves to z = -260 (z radius 130, x radius 215), so the ring runs z -390
to -130 and every slab stays at least about 145 studs away. All 12 slabs stay.
Corner crop (0, 0, 240, 60) mean: 45.7 -> 26.8; periwinkle pixels 3017 -> 158.

Round 12: lit menu windows rebuilt in `MenuBackdrop.addWindowGrid(rich = true)`
for the near buildings (4 x 5) and mid towers (3 x 4); the far ring stays plain.
Each rich pane gets a warm-to-amber `UIGradient`, a `Curtain` band, a `Mullion`,
a `Sill`, a 2.3 x 2.2 `Spill` frame, a seeded brightness shade 0.72 to 1.24, and
about 1 in 5 panes dark (`DarkPane` + `GlassCatch`). Counts unchanged: 375
parts, 12 lights, 8 emitters, 10 beams, 12.0 MiB. Window crop (0, 40, 230, 290):
warm_bright 1664 -> 1200, warm_mid 787 -> 1247, warm_dim_spill 1586 -> 2222,
distinct warm colours 111 -> 126, cool 1187 -> 635. Full-frame mean: default
27.5 -> 27.7, platform 26.7 -> 26.5, eastwing 24.1 -> 23.9.

Round 13: the primary CONTINUE bar hover is read from the pointer each frame in
`MenuButtons` (`GetMouseLocation` + `GetGuiObjectsAtPosition`, walked up to the
button record; `MouseEnter`/`MouseLeave` feed the same `setHovered`). Live
Player, changed pixels rest -> hover at 1280 x 901: CONTINUE bar 733 px (v12:
445), control box 13173 px; at 1920 x 1080: 656 px and 12582 px. No visual
change to the scene, counts or budget.

Round 14: primary CONTINUE hover: border 3, scale 1.04, fill DEEP_PANEL_HOT
lerped 22 % to gold at 0 transparency, label pure white, new gold HoverGlow
frame behind the bar (22 px larger each way, transparency 0.9 rest, 0.55 hover).
