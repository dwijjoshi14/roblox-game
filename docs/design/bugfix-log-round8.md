# Bugfix log: round 8 (looks round)

Place: `build/Place_r8e.rbxlx`, published v8 to 72188282576032.

## 0. Lighting: Voxel in the repo

- `default.project.json` now sets `Lighting.Technology = Voxel` with the base
  grade (Brightness 2.6, ClockTime 0, ExposureCompensation 0.08,
  EnvironmentDiffuseScale 0.85, Specular 1, FogStart 56, FogEnd 500).
- `build/Place_r8e.rbxlx` verified `<token name="Technology">1</token>`.
- Documented in `docs/design/menu-scene.md`.

## 1. Station composition and hero light

- Hero: gold ticket window and MERIDIAN sign (3.3, R30). All other lights
  dimmed and shortened (lamp 1.0 R16, clock 0.85 R16, quay 0.6 R10, tunnel 0.7
  R16, platform lamp 1.0 R20, east wing 1.1 R22, ghost 1.2).
- Ghost train recoloured cold blue `#8FB4F0`, body and windows dimmer.
- Cut 10 parts of noise: 8 PageShards and 2 NearPages (spec lists set empty).
- AirRule Menu grade raised for Voxel (ambient {42,58,98}, outdoorAmbient
  {64,86,132}, brightness 2.6, diffuse 0.85, exposure 0.08, haze 2.0, glare
  0.09) so the mid station reads in Voxel at ClockTime 0.
- Framed shots: `v8_menu_default.jpg`, `v8_menu_platform.jpg`,
  `v8_menu_eastwing.jpg`.

## 2. Pack and kiosk panels

- Pack: rows rebuilt from TextData (chip + dot icon, name, note, count), no
  body text block; new CLOSE button; open slide/scale-in tween (0.18 Back,
  WindowOpen sound); close slides out; hover/press highlight through
  `makeButton` and row InputBegan.
- Kiosk: colour chip + dot per row, name on its own line, price right-aligned
  left of BUY (name and price no longer collide at 568x320), gold row stroke on
  hover or press. Modal opens with a short scale/slide tween.
- Shots: `v8_pack_open.jpg`, `v8_pack_use.jpg`, `v8_kiosk_open.jpg`.

## 3. Transitions

- `TrialHud` adds a full-screen `SceneWash` frame: trial opens from a 0.55 s
  black fade (cutscene -> trial, retry); fail card fades from a black wash;
  clear flashes a gold wash (0.5 peak, 0.5 s out); Retry / Return / Step
  Through cut through a 0.14 s black wash before the action.
- Beat card tweens in (0.2 Back) from below; Reduce Motion skips the tweens
  (`UIKit.tween`, `sceneCut` calls the action directly).

## 4. Reward beat after a trial

- `AftermathBeat`: solid black card, gold rule, title "THE WATCHERS NOTICE",
  one line ("Marks +{gain}. Gift: {gift}. {name} turns an eye to your seat."),
  "CLICK TO SKIP". Five seconds, any click/tap/key skips. Shown only on the
  first clear (`clearCount <= 1`, `beatSeen`), Trial One only.
- Text keys added to `TextData.Trial.Clear`: `AftermathTitle`,
  `AftermathLine`, `AftermathSkip`. No constellation pick.

## 5. Voice

- New clip made with the sound tools (George, calm, measured; 4.65 s) and
  saved to `assets/audio/CUT_VO_Toll_Line1_v2.mp3`. New text matches
  `TextData.Window.Line1`.
- Upload was refused: Studio's Asset Manager Import only accepts 3D files
  (FBX/OBJ/GLB), the mp3 was not imported and no asset id was issued. The cue
  stays on the `TollAppear` tick in `CutsceneAudio`; `CUT_VO_Toll_Line1` id is
  unchanged until the clip is uploaded from the Creator Dashboard.

## Checks

- `stylua src tests`, `scripts/check.sh`: ALL CHECKS PASSED.
- Full loops (menu -> trial one -> fail -> retry -> clear -> hub -> ledger ->
  trial two -> win -> hub): console empty, panels correct.
- Balance numbers unchanged from round 7 (no wave or economy change).
