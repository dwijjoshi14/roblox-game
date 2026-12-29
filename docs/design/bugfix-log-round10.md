# Bugfix log: round 10 (sky cards, world sign, loading ghost, cutscene window, proofs, perf)

Place: `build/Place_r10f.rbxlx`, published v10 to 72188282576032.

## 1. Four seen flaws and the duplicate search

### a. Flat blue card (top left) and pale card (top centre) in the menu frame

What they were (checked by hiding parts one group at a time in a live Play):

- The flat blue patch was `NebulaBlue`, a 300 stud Neon Ball (`#1F3A8A`, alpha 0.42)
  in `MenuBackdrop`. Between the tower silhouettes its flat colour showed as a
  bright blue card. `NebulaCore` and `NebulaRose` are the same kind of ball.
- The pale card was a `Texture` on the `SkyDome` / `StarDome` / nebula Balls.
  Roblox draws a Texture on a Ball as flat quads, so each face showed as a pale
  rectangle. With the shells gone, the `CityGlow` Neon plane (320 x 42, alpha 0.8,
  at z = -212) also showed as a pale hazed card between the towers.

What changed (`MenuBackdrop.luau`):

- Removed `shellTexture` and all six-face Textures, the `SkyDome` and `StarDome`
  balls, and the three nebula balls. The engine `Sky` keeps the star field; the
  constellation stars and lines sit on `SkyRig` as before.
- One soft nebula glow sprite (`NebulaGlow`, the uploaded Nebula image at
  transparency 0.7) now rides `SkyRig`. Its image fades at the edges, so it
  reads as sky glow with no hard edge. It costs no extra part.
- Removed the `CityGlow` plane. Lowered and darkened the `FarRing` slabs
  (height 30-49, `#0A1120`).
- Menu scene: 381 -> 375 parts, textures 14.7 -> 12.0 MiB (the removed Texture
  faces and the dome/nebula assignments dropped asset weight too).

Still open: in the first crane key a pale hazed corner of `Set`/`Terrain`
geometry is still visible at the top-left edge (see `v10_menu_default`). It is
not a sky shell (hiding `SkyDressing` does not remove it; hiding `Set` does) and
it was there in round 9 too. Not fixed in round 10.

### b. In-world MERIDIAN sign behind the HUD wordmark

`MenuStation.TitleSign` (board, trims, glow) moved from x = 4 to x = 13, over
the right half of the canopy. In the default frame the world sign now sits under
the wordmark (about 295-345 px) and no longer overlaps it. Captured:
`v10_menu_default.png`, `v10_menu_1..5.png`.

### c. Small bubble glyph on the loading dial rim

`LoadingBuild` ghost is now 20 x 22 px with 4 x 5 eyes and a 46 px halo (was
14 x 16, 3 x 4, 34). `LoadingScreen` orbits it at radius * 1.45 instead of
radius * 1.08, so it floats clear of the rim (Reduce Motion: 1.38 / 1.1). The
blink eye size follows the new eye size. Captured: `v10_loading_a/b/c.png`.

### d. Cutscene window panel letting the avatar bleed through

`CutsceneUIGlass.buildWindow` panes were `BackgroundTransparency = 0.1` with a
UIGradient from 0.05 to 0.32. The panes are now opaque (`0`) with the gradient
0 / 0.04 / 0.10. Captured on a real run of the opening cutscene:
`v10_win_03.png` shows the NEXT STOP panel solid over the avatar.

### Duplicate placement search (menu, loading, cutscene)

- Found and removed: the window chrome row `-  ❐  ✖` (`Glyphs`) in
  `CutsceneUIGlass.buildWindow`. It sat in the same footer row as the footer
  text and read as two stray marks above the header.
- No other world or UI pair was found in the same place in the menu, loading or
  cutscene sources or in the captures.

## 2. Desktop viewports and hover proof

Studio could not deliver the desktop captures:

- The play-mode device dropdown only lists device presets (Flagship, Mid-range,
  Entry level, Other, Manage devices, Small phone 568x320). There is no desktop
  preset in it.
- The "Desktop" tab inside Manage devices lists HD 1080 (1920x1080) and HD 720
  (1280x720), but selecting one there does not add it to the play dropdown.
- Android TV 1080p 1920x1080 can be selected; it renders at 1728x972 in the
  Studio window but forces the Roblox TV overlay (menu button, Shop) over the
  game, so the game HUD cannot be captured there.
- Result: no 1280x720 or 1920x1080 captures of the menu, pack, kiosk or reward
  card. All round 10 captures are 568x320 phone emulation (587x411 with frame).

Hover: in phone emulation Studio does not deliver a mouse hover to GuiObjects.
Moving the pointer with a real cursor move reported `hovered=0` for both the
kiosk and the pack rows (same as round 9). The pointer-down "selected" state
uses the same highlight function and is captured (`v10_pack_selected.png`,
`v10_kiosk_selected.png`).

Harness: `harness/hover.project.json` + `harness/hover.client.luau` draws the
three row states side by side with the exact TrialHud values (normal: GLASS_DARK
0.25, stroke hidden; hover: HOVER_ROW 0.05, gold stroke 0.0; selected:
HOVER_ROW 0.05, gold stroke 0.35). Build with
`rojo build harness/hover.project.json -o build/HoverHarness.rbxlx`. Captured:
`v10_hover_harness.png`.

## 3. Performance (Studio Play, small phone emulation, this PC)

Sampled with a RenderStepped loop in the client (240 frames per sample, 20
frame warm-up, Stats memory):

| Scene | Avg frame | p95 | Worst | FPS | Memory | Lua heap |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Menu (loop key 1) | 16.7 ms | 17.9 ms | 18.5 ms | 60 | 3408 MB | 0.2 MB |
| Trial One, wave 4 (~66-72 s) | 16.7 ms | 17.8 ms | 18.8 ms | 60 | 3411 MB | 0.2 MB |
| Cutscene, City shot | 16.7 ms | 18.0 ms | 18.9 ms | 60 | 3467 MB | 0.2 MB |
| Cutscene, WindowIn shot | 16.7 ms | 17.9 ms | 19.0 ms | 60 | 3475 MB | 0.2 MB |

16.7 ms is the 60 Hz cap; no frame was missed in any sample. Nothing was over
budget, so nothing was cut for phones. (Not a real phone: desktop CPU, Studio
Play. The part/light/emitter/beam/texture ceilings are checked by
`tests/performance.spec.luau`; menu weight fell 2.7 MiB this round.)

## 4. Look pass

- Menu: `AirRule` Menu `gradeBrightness` 0.09 -> 0.12 (after the sky cards went,
  the frame could take the extra lift). Average brightness (crop 25,45-555,365,
  0..255): default 23.3 -> 27.3, platform 23.7 -> 27.0, east wing 19.6 -> 24.4
  (round 9 -> round 10).
- Trial carriage: `AirRule` Trial `gradeBrightness = 0.07`; `TrialGrade` now
  sets `correction.Brightness = air.gradeBrightness` (was hard 0). Trial One
  frame brightness 49.0 -> 57.0 (`v9_trial_one` -> `v10_trial_one`).
- Tunnel / cutscene tunnel: `AirRule` Tunnel `gradeBrightness = 0.06`;
  `CutsceneSceneBase` sets `correction.Brightness = air.gradeBrightness`.
- Toll shot: not redone. The `CutscenePhoto` hook at `Toll:9.00` returned a
  near-black frame in round 10, so there is no new before/after Toll hero
  image. The cutscene panel fix is shown on `v10_win_03.png` instead.

## Verification

- `stylua src tests harness`, `bash scripts/check.sh`: ALL CHECKS PASSED
  (0 selene errors, 0 warnings; menu 375/12/8/10, 12.0 MiB; arena 163; train
  230; cutscene 376/26.7 MiB).
- Two full loops on `build/Place_r10f.rbxlx` (menu -> trial one fail card at
  78 s -> retry -> dev clear -> win card at 88 s -> hub -> ledger -> trial two ->
  win -> hub), both with `errors in console: []`.
- Published v10 with "Update existing experience" to 72188282576032 (title bar
  "MERIDIAN - Roblox Studio").
- Screenshots in `C:\Users\dwijj\Pictures\RobloxPlaytestScreens\v10_*.jpg`.
