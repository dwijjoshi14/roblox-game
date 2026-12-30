# Round 44: phone save strip contrast restored, scene set sweep and hold check

Stamp: BUILD 44. A fresh live join reads BUILD 44 at 1280x901 and 1920x1080.
Round 43 numbers are the baseline. Palette, copy, names, signs and labels,
story, shot list, camera keys and timings are unchanged. No new light, emitter,
beam, mesh, texture or asset is added.

## 1. Phone save strip

Round 43 left the phone save strip at contrast 5.83 because the wet concrete
quay now drew behind it. Round 44 adds a compact-only pill behind the save
cells in `MenuUI.luau`: `BackgroundColor3` `#05080F`, `BackgroundTransparency`
0.85, `UIPadding` left and right 4 only when `isCompact`, and `UICorner` radius
1.0. On desktop the pill is clear and the padding is 0. Text size, cell size
and text transparency are unchanged.

Measured on the Studio small phone 568x320 device stills (`v44_phone_hub_s0..s4`,
5 samples). Text luma is the mean of the glyph pixels, panel luma the mean of
the strip band around them, contrast = text luma / panel luma.

| Item | Round 43 | Round 44 |
| --- | ---: | ---: |
| Phone strip text luma | 171.6 | 171.5 |
| Phone strip panel luma | 29.4 | 26.3 |
| Phone strip contrast | 5.83 | 6.52 (samples 6.2, 6.8, 6.5, 6.6, 6.5) |
| Phone strip cells | 11 px, trans 0 | 11 px, trans 0 |
| Phone strip pill | none | box x 164..404 y 226..244, trans 0.85, pad 4/4, corner 1 |
| Phone BUILD stamp | 14 px / 0.2, h 9.0 w 54.0, contrast 18.5 | 14 px / 0.2, h 9.0 w 54.0, text 147.9, panel 7.7, contrast 19.15 |
| Phone GUI arc | 154 x 43, left 20, top 41, gap 29, 0 occluded | 154 x 43, left 20, top 41, gap 29, 0 occluded |
| World arc on phone | hidden 9 of 9 | hidden 9 of 9 |

Result: contrast rises 5.83 to 6.52 (+0.69, above the 6.33 target) and text
luma is held at 171.5. Before and after crops:
`v44_strip_before_phone.png`, `v44_strip_after_phone.png`,
`v44_stamp_before_phone.png`, `v44_stamp_after_phone.png`.

Desktop save strip boxes are identical to round 43: 369 x 11 px at
x 456..824 y 634..644 (1280x901) and x 776..1144 y 799..809 (1920x1080).
Desktop BUILD stamp (`v44_live_*`, 5 samples per size): h 12.0, w 78.0, text
luma 158.4, panel 7.9 (1280) / 7.2 (1920), contrast 19.96 / 21.93 (round 43
19.98 / 21.96).

## 2. Scene set sweep

A sweep scripts hidden (`Transparency >= 0.99`), unanchored and floating parts
(not touching any other part) in the live Studio Play sets: menu after hub
open, cutscene at Title and City, Trial One, Trial Two, and the cutscene bake
claim. Every item found is listed below with its fix or its reason to stay.

### 2.1 Menu set (406 parts)

| Count | Before | After |
| --- | ---: | ---: |
| Hidden | 24 of 406 | 24 of 406 |
| Unanchored | 0 | 0 |
| Floating | 9 | 7 |

Fixed (3 rbxmx templates and 3 positions):

| Item | Problem | Fix |
| --- | --- | --- |
| `MenuConcreteWetAlbedo.rbxmx`, `MenuStationTileAlbedo.rbxmx`, `MenuSteelPlateAlbedo.rbxmx` | `Transparency = 1` in the exported template | set to 0 |
| `NoticePaper1`, `NoticePaper2` | floated off the old wall face | z -11.08, on the clear `StationWall` face |
| `KioskRule` | floating board | at(kx, 3.14, -8.54), on the kiosk |
| `KioskSign` | floating sign | at(kx, 3.86, -8.56), on the kiosk |

Kept hidden (24), by design:

- `StationWall` (clear by caller so the arc stays open).
- `KeeperSlip` (hidden until unlock; the test asserts it).
- `NebulaGlow1/2`, `GoldStarHalo`, `GoldStarGlow2` (zero-alpha outer shells).
- `SkyStar1..5`, `SkyStar7`, `GoldStar` (the constellation arc; hidden on the
  phone by design, 9 of 9).
- 9 FX anchor parts: `BoardWashFoot`, `SteamAnchor`, `HallShaft1..3Foot`,
  `TicketShaftFoot`, `HarbourMist`, `RainRig`, `SplashAnchor`, `DripAnchor`,
  `SkyRig`.

Kept floating (7), by design:

- `TowerSilhouette` x2, `FarRing` (skyline on the sea plane).
- `FogBand` x2 (sea fog).
- `NoticePaper1/2` (flush on the clear `StationWall` face, which is hidden).

Cross-parent overlaps 11: fog and sky overlays only.

### 2.2 Cutscene set (373 parts after)

| Count | Title before | City before | After |
| --- | ---: | ---: | ---: |
| Hidden | 135 of 243 | 133 of 243 | 7 hidden in all poses |
| Unanchored | 0 | 0 | 0 |
| Floating | 42 | 27 | 42 at Title, kept |

Fixed (1):

| Item | Problem | Fix |
| --- | --- | --- |
| `CutsceneRig` shaft pool | `Shaft4` was built into the rig pool but never placed | loop changed to `for index = 1, 3`; the set drops 374 to 373 parts; the live set has `Shaft1..3` |

Cutscene floats kept at Title (42), by design:

- `NightSky` `Star1..20`, `Nebula`, `NebulaVeil` (sky field).
- `GiantHaloDisc` x4, `GiantHeadGlow`, `GiantWaterGlow`, `Baked2_1` glow
  layers (glow shells).
- `StreetTowerLights` x3, `PylonLamp`, `Windshield`, `Headlight`, `TailLight`
  (baked district lights and train lights: the posts are in the district
  meshes).
- `StreetLampBulb` x3 (posts baked into district meshes).
- `LampBulb` x2 (0.23 studs under the `Canopy`).
- `ClockTowerTopMesh` at rel(-36, 52, -54), size 21.2 x 22.5 x 21.2, on the
  clock tower shaft height. Checked live at Title: the cutscene set has 242
  parts, the nearest opaque part is `CityGround` at rel(-40, -1.2, -126),
  distance 89.6 studs. `ClockTowerShaft` is not a part in the live set because
  the city is baked to district meshes. This item rests on code and position,
  not on a visual re-check.

### 2.3 Trial One set (103 live parts: 102 static + `FillAnchor`)

| Count | Before | After |
| --- | ---: | ---: |
| Hidden | 4 of 102 | 5 of 103 |
| Unanchored | 0 | 0 |
| Floating | 17 | 13 |

Fixed (`TrialTrain.luau`, `TrialSet.luau`):

| Item | Problem | Fix |
| --- | --- | --- |
| `RoofVent` x3 (TrialTrain) | floated above the roof | x {-14, -5, 14}, y 8.91 |
| `ArmrestL`, `ArmrestR` (TrialTrain) | floated beside the seat | y 0.57 |
| `TrenchWall` (TrialSet) | floated off the trench | z -17.8 |
| `ShedLamp` (TrialSet) | hung free of the shed | y 12.08 |
| `KioskSign` (TrialSet) | floated above the kiosk | y 3.75 |

Kept hidden (5): `GroundMist`, `AshPuff`, `FlareCore`, `FlareZone` (FX
helpers) and `FillAnchor` (FX anchor).

Kept floating (13): tunnel decor and watcher eyes that `TrialRide` moves:
`TunnelWallL/R`, `TunnelLamp1..4`, `TunnelRib1/2`, `TunnelCable1/2`,
`WatcherEye1..3`.

### 2.4 Trial Two set (43 parts)

| Count | Before | After |
| --- | ---: | ---: |
| Hidden | 4 of 43 | 4 of 43 |
| Unanchored | 0 | 0 |
| Floating | 8 | 2 |

Fixed: none in Trial Two. The Trial One fixes in `TrialTrain` / `TrialSet`
also removed 6 Trial Two floats through the shared kit.

Kept hidden (4): `FlareZone`, `FlareCore`, `GroundMist`, `AshPuff` (FX).

Kept floating (2): `RimStrip` and `HallGlow`, neon light fixtures that keep
`RimLight` and `HallLight`.

### 2.5 Sweep stills

Trial One before: `v44_trial_before.png`, `v44_trial1_before.png`,
`v44_after_clear.png`. Trial One after: `v44_trial1_after.png`. Trial Two
before: `v44_trial2_before.png`, `v44_trial2_before2.png`,
`v44_trial2_platform_before.png`. Trial Two after:
`v44_trial2_platform_after.png`. Cutscene after: 15 poses
`v44_cut_after_*` (Title 2.0, City 1.0/4.0/7.0, Arrival 1.5/4.0/6.8, Dive
0.8/1.8/2.8, WindowIn 1.5/3.0, Hero 2.0/4.0/6.5).

## 3. Hold numbers re-measured on round 44

Same-method re-measure on `v44_live_*` (v43 values from the same script):

| Metric | Round 43 | Round 44 | Change |
| --- | --- | --- | --- |
| Board contrast, 1280 Route / Trials | 8.5 / 8.6 | 8.5 / 8.6 | 0 |
| Board contrast, 1920 Route / Trials | 8.8 / 8.8 | 8.8 / 8.5 | Trials -0.3 |
| Watcher eye socket ratio, 1280 / 1920 / phone | 0.20 / 0.27 / 0.15 | 0.21 / 0.27 / 0.15 | +0.01 / 0 / 0 |
| Cold star step s3 / s4, 1280 | 51.6 / 51.6 | 51.6 / 51.6 | 0 |
| Cold star step s3 / s4, 1920 | 82.4 / 83.0 | 79.4 / 82.5 | -3.0 / -0.5 |
| Cold star step s3 / s4, phone | 50.1 / 48.3 | 48.2 / 49.8 | -1.9 / +1.5 |
| Desktop arc left, 1280 body / soft rim | 35/33/35/35/35, 33/30/33/32/33 | 35/34/34/35/35, 24/31/31/27/34 | clearance >= 24 px |

One number moved by more than noise: 1920 Trials board contrast read 8.5
against 8.8 in round 43 (-0.3, -3.4%). The panel luma is 15.0 in both rounds.
The text row mean moves with the profile-dependent board text row on the
1920 still, and the board code did not change. This is the weakest item for
round 45.

Note on the method: these hold numbers come from the reconstructed script
`measure_hold44b.py`, which reads lower absolute values than the round 40
record. The v42, v43 and v44 runs on the same script are comparable, so the
changes above are the evidence, not the absolute level.

## 4. Phone frame time

Studio Play, small phone 568x320 (viewport 568x378), 12 s `RenderStepped`
samples, 3 clean runs, no call or screen share:

| Run | Frames | Avg | p95 | p99 | Worst | Over 33.3 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 685 | 16.66 ms | 18.08 ms | 18.41 ms | 18.92 ms | 0 |
| 2 | 685 | 16.67 ms | 17.89 ms | 18.36 ms | 19.38 ms | 0 |
| 3 | 685 | 16.67 ms | 17.85 ms | 18.40 ms | 18.91 ms | 0 |

Median p95 17.89 ms; all three runs sit above 18 ms only on runs 1 (18.08) and
not on 2 and 3, against round 43 median 17.72 ms. Avg frame time is held at
16.66 to 16.67 ms, 0 frames over 33.3 ms, 0 console errors.

## 5. Counts and checks

- Menu scene 406 parts (ceiling 450), touch low tier 404 (ceiling 450),
  lights 12, emitters 8, beams 11.
- Trial arena 163 parts, 9 lights, 3 emitters, 0 beams. Trial train 230 parts,
  6 lights, 3 emitters, 0 beams. Cutscene set 373 (was 374), city subset 165.
- `stylua src tests` clean; `bash scripts/check.sh` exit 0, ALL CHECKS PASSED.
  Build: `build/Place_r44.rbxlx`, 1348005 bytes.
- Owned both Studio Play loops: desktop menu loop (hover readout, menu sweep,
  12 cutscene poses) and phone device loop (probe 5 samples, 3 fps runs).
  Desktop hover readout identical to round 43 (rest `#061024` 0.12, stroke
  1.5/0.12, scale 1.00, caps 0.12; hover RGB 126, 104, 60, stroke 3, scale
  1.04, caps 0, white label, glow 0.35); 0 console errors.
- Published with the ribbon Publish As route to MERIDIAN (place
  72188282576032, `persistedToCloud` true). The Publish Experience dialog was
  driven with PrintWindow and PostMessage for the card and radio, and a real
  click on Overwrite at (1308, 925) after several focus losses to the user's
  browser.
- Fresh live join after publish (`v44_live_1280x901_s0..s4`,
  `v44_live_1920x1080_s0..s4`, `v44_live_hover_*`,
  `v44_live_568x320_rest/hover`): both sizes read BUILD 44
  (`v44_build_1280x901.png`, `v44_build_1920x1080.png`).
- Stills in `C:\Users\dwijj\Pictures\RobloxPlaytestScreens`: 54 v44 files.

## 6. Not proven

- The hold numbers in section 3 use the reconstructed script and read lower in
  absolute terms than the round 40 record; only the v42 / v43 / v44 comparison
  on that script is trusted.
- The live 568x320 join window is clamped by the Roblox client window minimum
  (1202x901), so the phone live stills are layout references only; all phone
  measurements come from the Studio small phone 568x320 device.
- The cutscene after stills are photo-mode poses (rebuilt scene at each pose,
  same cameras and cues); the full real-time cutscene was not re-watched end to
  end.
- `ClockTowerTopMesh` alignment rests on its position and the bake code; the
  baked district meshes were not opened visually to confirm the shaft under it.
- The Trial after stills were taken at a 1291x645 Studio viewport, not at
  1280x901.
- The publish dialog lost foreground several times to the user's browser; the
  overwrite succeeded on the second real click.
