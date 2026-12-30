# Round 43: desktop BUILD stamp lifted, menu view and first cutscene shots tidied

Stamp: BUILD 43. A fresh live join reads BUILD 43 at 1280x901 and 1920x1080.
Round 42 numbers are the baseline. Palette, copy, names, signs and labels,
story, shot list, camera keys and timings are unchanged. No new light, emitter,
beam, mesh, texture or asset is added.

## 1. Desktop BUILD stamp

`BuildStamp` in `MenuUI.luau` was 12 px at transparency 0.35 on desktop and
14 px at 0.2 on the compact phone. Round 43 sets both branches to `TextSize`
14 and `TextTransparency` 0.2, and the text reads BUILD 43.

Measured on the live stills (5 per size and round: `v42_live_*` before,
`v43_live_*` after). Neutral-bright glyph box in the bottom-right region; text
luma is the mean of those glyph pixels, panel luma the median of a fixed band
above the box, contrast = text luma / panel luma.

| Size | Round | Height | Width | Text luma | Panel luma | Contrast |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| 1280x901 | 42 (12 px, 0.35) | 11.0 px | 67.0 px | 119.7 | 7.2 | 16.56 |
| 1280x901 | 43 (14 px, 0.2) | 12.0 px | 78.0 px | 158.7 | 7.9 | 19.98 |
| 1920x1080 | 42 (12 px, 0.35) | 11.0 px | 67.0 px | 119.7 | 7.2 | 16.56 |
| 1920x1080 | 43 (14 px, 0.2) | 12.0 px | 78.0 px | 158.7 | 7.2 | 21.96 |

At both sizes the stamp grows +1 px of glyph height, +11 px of width, +39 luma
(+32.6%) and +3.4 / +5.4 contrast. Panel luma at 1280 rises 0.7 because more
glyph edge pixels fall in the fixed band, not because the floor changed. The
stamp now sits at the save strip weight, not below it.

## 2. Menu camera view

### Root cause found

The four baked MeshParts cloned by `MenuTextures.bakedPart` (`Platform`,
`StationWall`, `KioskShutter`, `ConcourseEast`) carried `Transparency = 1`
from the exported rbxmx templates. The wet concrete quay, the kiosk shutter and
the east concourse had never drawn. `bakedPart` now resets `Transparency = 0`
so a baked part draws unless its caller overrides it.

The other root cause was the sky. `SkyDome` and the `SkyStarDome` shell on the
menu sky were fine, but the blue nebula glow was one large `BillboardGui`
`ImageLabel` holding the Nebula texture, which has no alpha fade: an opaque
blue-violet card with hard straight edges. With the old left and centre towers
gone, that card edge read as a hard seam across the sky behind the wordmark.

### What changed (menu)

| Item | Before | After |
| --- | --- | --- |
| `Platform` (baked mesh) | invisible (transparency 1) | draws, wet concrete quay with `WetSheen` over it |
| `StationWall` (baked mesh) | invisible | stays clear (transparency 1 by caller): a full wall hid the arc |
| `KioskShutter`, `ConcourseEast` | invisible | draw |
| `BoardPost` x4 (new) | Route and Trials boards floated 2 studs above the floor | four brass posts, 0.16 x 2 x 0.16 at x -17.55 / -13.45 and -11.15 / -7.65, y 1.0, z -11.0 |
| `WallLampPost` x2 (new) | `WallLampBulb1` and `WallLampBulb2` hung in the air (their wall was invisible) | slim charcoal post 0.14 x 5.34 x 0.14 from the floor to each bulb |
| `BinBody` / `BinRim` / `BinSlot` | x 1.8, sliced by the 16:9 right edge | moved 1.4 studs left to x 0.4, whole in frame |
| `NearBuilding` x6 | row x -16 .. 110 across the whole shore, panes behind the wordmark | one receding cluster x 18 .. 116, z -58 .. -76; facade grain dimmed (0.42 to 0.34) |
| `MidTower` x8 | x -36 .. 146, three towers behind the wordmark | cluster moved right to x 48 .. 174 |
| `FarRing` slabs | 12 slabs around the whole arc | only slabs with rx >= 55 are built (right half) |
| harbour cranes x3 (21 parts) | legs and booms crossed the arc, wordmark and eye | removed; the quay and the two buoys keep the harbour edge |
| `NebulaGlow` | one hard-edged blue card (`BillboardGui`) | 14 nested Neon balls (`NebulaGlow1..14`) at the same centre and size, smooth alpha falloff to zero at the rim; no edge |
| `LoosePaper` (front) | white sheet in the lit floor at centre, read as a glowing tile under PRIMARY | moved to x -14.2, z -6.4, yaw 24, tone `#B4AFA2` |

Menu parts: 412 to 406 (touch low tier 410 to 404): -21 cranes, -5 far slabs,
+4 board posts, +2 lamp posts, +14 nebula balls. Ceilings held: 406 of 450,
lights 12, emitters 8, beams 11.

### Menu before and after

Before: `v42_live_1280x901_s0..s4` and `v42_live_1920x1080_s0..s4`.
After: `v43_live_1280x901_s0..s4` and `v43_live_1920x1080_s0..s4`.
Clean 2:1 scene frames (GUIs hidden): `v43_menu_clean_2to1.png` in Studio Play.
Ray checks on the live menu set (Studio Play): the ray at the former bin spot
returns `BinRim`, the former floating lamp returns `WallLampBulb1` with its
`WallLampPost` beneath it, the left board foot returns `BoardPost` at
rel(-17.5, 0.4, -11.0), and the old dark card region now returns sky (the card
is gone). `StationWall` reads transparency 1, `Platform` 0.

The wordmark now sits on open night sky with the soft blue nebula pool behind
the constellation arc on the left and no straight edge anywhere in the sky.
The right skyline is a single receding cluster; nothing crosses the title,
the arc or the boards.

### Phone framing

Phone framing is unchanged. The phone camera, the wordmark, the GUI arc and
the save strip are untouched; the phone stills (`v43_phone_hub_s0..s4`) show
the same layout as round 42, now over the tidied sky and visible quay. The
phone arc reads 154 x 43 px at left 20, top 41, halo gap 29 px, 0 occluded,
world arc hidden 9 of 9, 0 console errors.

## 3. First cutscene shots (City, Arrival, Dive)

Shot list, camera keys, timings, text and the train story are unchanged. Only
placement and light/dim values changed. Title, WindowIn and Hero (and the
later shots) are untouched; their before frames stand.

### City (touched)

| Item | Before | After |
| --- | --- | --- |
| `SkyNebulaCore`, `SkyNebulaBlue` inner shells | 2 Neon balls, dark base filled the ball outline | removed |
| `SkyStarDome` | 446 ball centred (-160, 160, -470): its rim crossed the City frame as a black planet disc with a bright edge | 1680 ball centred (-160, 160, -700): the City camera now stands inside it, no rim in frame; star tile 170 to 580 (same grain) |
| `SkyDome` | 470 ball at -470 | 1700 ball at -700; nebula tile 240 to 800 |
| `SkyDustLane1/2` | inside the shells | kept at z -446 / -444 |
| `TowerLights` bands | 2 to 4 long bands from near the waterline, transparency 0.1, width 0.5 to 0.8 of the tower | 1 to 2 short bands in the upper half, height 0.5 to 1.0, width 0.34 to 0.58, transparency 0.35 |
| `WindowGrid` panes | 2 columns x 2 to 3 rows, 0.22 w x 1.6 h, from y 6, transparency 0.22 | 3 columns x 2 to 3 rows, 0.11 w x 0.9 h, from y 15, fewer lit, transparency 0.38 |

Result: one continuous deep star field with the constellation arc and the gold
star; dark tower silhouettes with small lit windows instead of large bright
rectangles sitting on the water. Pair: `v43_pair_City.jpg` (before row / after
row at 1.0 s, 4.0 s, 7.0 s; singles `v43_cut_before_City_*`, `v43_cut_after_City_*`).

### Arrival (touched)

| Item | Before | After |
| --- | --- | --- |
| `StationSign` | x 52, y 46.2, z -14.9: 16 studs left of the canopy (x 68 .. 132), hanging in open air | x 80, y 46.15, z -14.2: hung under the canopy, top edge on the canopy underside at y 47.95 |
| `LampBulb` | 1.6 x 0.35 x 0.8 Neon slab, big white glare | 1.0 x 0.24 x 0.55, reads as a lantern under the canopy |
| Train body (`CutsceneSetB`) | RGB 34, 36, 44 | RGB 48, 52, 64 |
| Train nose (`CutsceneSetB`) | RGB 28, 30, 38 | RGB 60, 64, 78 |

Result: the sign is no longer a floating board; the lamp is a small round
fixture with a tight shaft; the train body reads against the night platform.
Pair: `v43_pair_Arrival.jpg` (1.5 s, 4.0 s, 6.8 s).

### Dive (touched)

Dive shows the same platform and sign edge as Arrival. The `StationSign` move
and the smaller `LampBulb` remove the sign that crossed the Dive frame in open
air; the lighter train nose carries into the dive down the carriage. No other
Dive part moved. Pair: `v43_pair_Dive.jpg` (0.8 s, 1.8 s, 2.8 s).

### Proof: no stray block, seam or line

- City: the old disc rim (a circular edge across the upper sky in every City
  frame) is gone; the star field reaches every frame edge in all three City
  poses. Lit window bars are now small marks on the towers.
- Arrival and Dive: the sign edge and bulb edge sit under the canopy line; no
  board, pole or pane stands free of the platform or canopy.
- Menu: the previous hard vertical + horizontal edge behind the wordmark (the
  Nebula card and the star shell behind it) is gone; the sky has no straight
  edge in the live 1280x901 and 1920x1080 stills.

## 4. Numbers held (round 43 readings)

| Item | Round 42 | Round 43 |
| --- | --- | --- |
| DEPARTURES | 12 px x 309 px, contrast 12.1 / 13.5 | text and style code unchanged; not re-measured this round |
| Secondary labels | 13 px | unchanged code |
| Desktop save strip box | 369 x 11 at x 456..824 y 634..644 (1280) and x 776..1144 y 799..809 (1920) | identical on `v43_live_*` |
| Phone save strip cells | 11 px, trans 0, contrast 6.33 | 11 px, trans 0, text luma 171.6 (was 171.9), panel luma 29.4 (was 27.1), contrast 5.83 |
| Phone BUILD stamp | 14 px, 0.2, h 9.0 w 54.0, contrast 19.1 | 14 px, 0.2, h 9.0 w 54.0, luma 145.6, contrast 18.5 |
| Phone GUI arc | 154 x 43, left 20, top 41, gap 29, 0 occluded | 154 x 43, left 20, top 41, gap 29, 0 occluded |
| World arc on phone | hidden 9 of 9 | hidden 9 of 9 |
| Desktop arc left clearance | >= 20 px at 1280 | left-most cold star at x 37 px on `v43_live_1280x901_s0` |
| Board contrast, eye socket ratios, cold star steps | 9.5 to 9.6, 0.46 / 0.45 / 0.19, round 42 steps | boards, eye and star GUI code unchanged; 0 console errors |
| Hover readout | rest `#061024` 0.12, stroke 1.5/0.12, scale 1.00, caps 0.12; hover RGB 126, 104, 60, stroke 3, scale 1.04, caps 0, white label, glow 0.35 | identical (`v43_desktop_rest.png`, `v43_desktop_hover.png`) |

One number slipped: the phone save strip contrast is 5.83, not 6.33 (-0.50,
-7.9%). The cells are still 11 px at transparency 0 and the text luma is
unchanged (171.9 to 171.6). The panel band around the strip is 2.3 luma
brighter because the wet concrete quay now draws behind it (the `Platform`
mesh was invisible before). This is the one requirement of the round that is
not held, and it is the weakest item for round 44.

## 5. Counts and checks

- Menu scene 406 parts (ceiling 450), touch low tier 404 (ceiling 450),
  lights 12, emitters 8, beams 11.
- Cutscene set 374 parts (was 376), city subset 165, lights 12, emitters 8,
  beams 6. Trial scenes unchanged (arena 163, train 230).
- `stylua src tests` clean; `bash scripts/check.sh` exit 0, 0 errors,
  0 warnings, ALL CHECKS PASSED.
- Phone frame time, Studio Play small phone 568x378, 12 s RenderStepped
  samples, clean (no call or screen share):

| Run | Frames | Avg | p95 | p99 | Worst | Over 33.3 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 685 | 16.67 ms | 17.69 ms | 18.14 ms | 18.91 ms | 0 |
| 2 | 685 | 16.67 ms | 17.99 ms | 18.53 ms | 18.75 ms | 0 |
| 3 | 685 | 16.67 ms | 17.72 ms | 18.25 ms | 19.19 ms | 0 |

- Owned both Studio Play loops: desktop menu loop (hover readout, 2:1 clean
  capture, desktop stills) and phone device loop (probe 5 samples, 3 fps runs).
- Published with the ribbon Publish As route to MERIDIAN (place
  72188282576032, `persistedToCloud` true). Fresh live join reads BUILD 43 at
  1280x901 and 1920x1080 (`v43_build_1280x901.png`, `v43_build_1920x1080.png`).
- Stills in `C:\Users\dwijj\Pictures\RobloxPlaytestScreens`: 46 v43 files
  (`v43_phone_hub_s0..s4`, `v43_live_1280x901_s0..s4`,
  `v43_live_1920x1080_s0..s4`, `v43_live_568x320_rest/hover`,
  `v43_live_hover_*`, `v43_desktop_rest/hover`, `v43_menu_clean_2to1`,
  `v43_menu_gui_2to1`, `v43_pair_City/Arrival/Dive.jpg`,
  `v43_cut_before/after_*` for City, Arrival and Dive, `v43_build_*`,
  `pub43_after`).

## 6. Not proven

- Board contrast, the Watcher eye ratios and the cold star edge steps were not
  re-measured this round; they rest on unchanged code and clean console.
- The live 568x320 join window is clamped by the Roblox client window minimum
  (1202x901), so the phone live still is a layout reference only; all phone
  measurements come from the Studio small phone 568x320 device.
- The cutscene after stills are photo-mode poses (rebuilt scene at each pose,
  same cameras and cues); the full real-time cutscene was not re-watched end
  to end in this round.
