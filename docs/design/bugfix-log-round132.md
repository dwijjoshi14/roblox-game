# Round 132 bugfix log (BUILD 130): moving night outside the train window

Leftover from round 107. The opening cutscene train window showed no outside view. The window was never meant to be a tunnel in this shot: `Tunnel` is the tunnel shot. The outside was simply missing from `Hero`.

## 1. Look first (`Hero` shot)

- **Shot:** `Hero`, local 26.0-34.0 s of the 93.4 s cutscene, the +Z carriage window at x = 7. `Tunnel` (local 34.0-36.0 s) intentionally shows tunnel walls, and `HarbourDark` is the separate harbour/Giant shot.
- **What the window showed:** only the old static `NightSea` sky pieces far outside (z 286-356): a blue nebula disc, two tiny stars and a blue constellation stick. The Giant was parked 600 studs below and the bridge sat low and out of frame.
- **Why nothing read:** no near geometry sat outside the glass; there was no ridge line, no land, no scattered lights and no motion. The glass was `SmoothPlastic` transparency 0.86 reflectance 0.08, the `Hero` light shaft in `CutsceneRig` was a pale Neon wedge (alpha 0.88) between the camera and the window, and the camera frames the avatar and phone in front of the window, leaving only a narrow sky band. The glass and shaft washed out what little was there.

## 2. Change

- **New `WindowNight` model:** `CutsceneSetD.buildWindowNight`, called from `CutsceneSet.buildWindowNight` and `CutsceneScene:build`. **59 parts** (cap `CutsceneData.Place.WindowNightPartCap = 60`).
- **Contents:** NightBackdrop, SkyGlow, HorizonGlow, three NebulaBand sheets, 14 SkyStar points, NearRidgeBase/FarRidgeBase, 5 NearRidgePeak + 5 FarRidgePeak tilted overlapping hills, 8 FarGoldLight + 6 NearGoldLight, ValleyMist, 6 PassingPole with 6 PassingPoleLamp caps. Land uses `Palette.Night` #05080F, sky glow uses `Palette.Cold` #7FB8FF and lights use `Palette.Gold` #FFC857.
- **Motion:** every part is a mover with a base CFrame and a leftward scroll speed: backdrop 0, sky glow 0.15, far ridge and lights 5.6, near ridge and lights 11.5, poles and lamps 20, stars 0.25, horizon 0.4, nebula 0.5-0.7, valley mist 1.4. `CutsceneScene:update` advances `windowNightT` and sets each part's CFrame every frame while the view is on.
- **Hero only:** `CutsceneSceneCues.onShot` sets `windowNightOn = id == "Hero"` and parks all WindowNight parts 500 studs below in every other shot, so `Tunnel`, `HarbourDark` and all other shots are unchanged.
- **Cost:** 0 lights, 0 emitters, 0 beams, 0 textures, 0 meshes added; no existing light was moved or added.
- **Glass and shaft:** `WindowGlass` is now `SmoothPlastic` transparency 0.96 reflectance 0; `SHAFTS.Hero.alpha` went 0.88 to 0.965.
- **Rules kept:** 15 shots, total 93.4 s (unchanged), once per player, no skip. Trial One 1:30 timer, part/light caps and server-owned damage/rewards unchanged.

## 3. Specs and checks

- `tests/cutscene.spec.luau`: asserts 15 shots, total <= 94.4 s, cap 60, builder exists and enforces the cap, palette colors and GOLD/COLD/NIGHT parts, no lights/emitters/beams strings in the builder, Hero-only visibility and every-frame motion.
- `tests/performance.spec.luau`: adds the `windowNight` row, asserts parts <= 60, lights 0, emitters 0, beams 0. `tools/perf/audit.luau` runs the `WindowNight` builder step.
- `tools/perf/audit.luau` / performance spec printed: `cutscene set parts=432 mesh=73 lights=12 emit=8 beams=6 trails=0 decals=0 tex=20` and `window night outside parts=59 lights=0 emit=0 beams=0`; `performance budget: all scenes within budget`.
- `bash scripts/check.sh`: exit 0, ALL CHECKS PASSED (format, lint, types, all Lune specs, Rojo build, performance budget).

## 4. Studio Play proof (BUILD 130)

- Opened `build/Place_r130.rbxlx` in Roblox Studio, ran the opening cutscene in Play, and captured the `Hero` shot after the transition from `WindowIn`.
- **Saved proof:** `~/Pictures/v130_cutscene_window.png` (composite). Top: desktop frame at 1920x1080 (Studio Play viewport 1920x1025, 16:9 scaled). Bottom: two Small phone 568x320 device frames (frame saved at 568x320 each) 0.6 s apart. Both sizes read the cold blue sky glow and nebula bands, stars, the dark ridge silhouette and scattered gold lights; the glass wash is gone.
- **Motion while the camera holds still:** live probe at 35.0 s and at 35.2 s (with the screen capture delay in between): near gold light x -183.52 -> -193.83, passing pole x -118.39 -> -136.31, near ridge x -51.52 -> -61.83, while the camera moved only x 1.614 -> 1.599 and z -2.395 -> -2.397.
- **Runtime counts:** Studio log `[BakeDiag] cutscene set built: parts=335 lights=12 ...` and `[Open] parts at Hero: 344 lights: 12`. Live probe of `workspace.CutsceneSet.WindowNight` at Hero: `parts=59 fx=0` (lights, beams, emitters, trails, fire, smoke, sparkles). `WindowIn` log read 357 parts / 13 lights (includes the `WindowIn` dressing); every shot stays under 450 / 12.
- **Phone device note:** Studio reports viewport 568x378 for the Small phone 568x320 device; the proof phone frames were cropped to the content band and saved at 568x320.
- **Desktop note:** Studio Play with toolbars collapsed and controller/device bars closed reached 1920x1025 physical; it could not reach a native 1920x1080 viewport because Studio chrome capped the window height. The desktop proof frame is that 1920-wide render cropped to 16:9 and scaled to 1920x1080.

## 5. Files changed

`src/client/Cutscene/CutsceneSetD.luau`, `src/client/Cutscene/CutsceneSet.luau`, `src/client/Cutscene/CutsceneScene.luau`, `src/client/Cutscene/CutsceneSceneCues.luau`, `src/client/Cutscene/CutsceneCarriage.luau`, `src/client/Cutscene/CutsceneRig.luau`, `src/shared/CutsceneData.luau`, `src/shared/BuildInfo.luau`, `tools/perf/audit.luau`, `tests/cutscene.spec.luau`, `tests/performance.spec.luau`, carry-forward BUILD 130 pins in old specs, `docs/STATE.md`, `docs/design/performance-budget.md`, this log.

## 6. Not tested / open

- Phone p95 frame time on the new view was not measured this round. The last valid phone A/B is round 107 (fire ON mean p95 18.02 ms at 568 wide); real-phone p95 remains open.
- Exact native 1920x1080 Studio Play render was not possible in this Studio layout (1920x1025 max capture, then 16:9 scale).
- `Tunnel` and `HarbourDark` were not re-captured in Studio this round; they are covered by source assertions that park WindowNight outside `Hero`.
- BUILD 130 was not published; live place stays BUILD 129.
