# Round 117 bugfix log (BUILD 117): INP-01 gamepad support, key clash fix, device glyphs

After round 116 (CMB-02). Place `build/Place_r117.rbxlx`. `scripts/check.sh` exit 0 (ALL CHECKS PASSED). BUILD stamp = 117, pinned in `tests/trial.spec.luau`.

INP-01 only, plus two round 116 carry-overs. Standard gamepad support for every trial action through one shared map, the P key clash fixed, live device glyph switching with rest/twitch grace, touch input untouched. Touch code (`src/client/Trial/Hud/Touch.luau`) was not edited.

## Final key and button list

| Action | Keyboard / mouse | Gamepad | Touch (unchanged) |
| --- | --- | --- | --- |
| Move | W A S D | Left stick (`Thumbstick1`) | Move pad (`MovePad`) |
| Look | Mouse movement | Right stick (`Thumbstick2`) | Touch drag (`LookDrag`) |
| Swing | LMB / F | X (`ButtonX`) | Strike button (`StrikeButton`) |
| Dodge | Q | B (`ButtonB`) | Dodge button (`DodgeButton`) |
| Flare | G | Y (`ButtonY`) | Flare button (`FlareButton`) |
| Pack | **C** | A (`ButtonA`) | Pack button (`PackButton`) |
| Search | E | L1 (`ButtonL1`) | Search button (`SearchButton`) |
| Bandage | B | R1 (`ButtonR1`) | Bandage button (`BandageButton`) |
| Kiosk | K | L2 (`ButtonL2`) | Kiosk button (`KioskButton`) |
| Talk / Terms | T | R2 (`ButtonR2`) | Read window (`ReadButton`) |
| Menu / pause | Settings P stays Settings (not a trial action) | START (`ButtonStart`) | Pause button (`PauseButton`) |

- **Key clash:** Settings keeps **P**. Pack moved to **C**. `I` was tried first but Roblox's own UI consumes `I` and `O` (pressing them delivers `InputBegan` with `gameProcessed = true`). Pack on `I` would be swallowed in a live game, so Pack uses `C`, which is free and not consumed. No key appears twice in the hints.
- **Gamepad:** every trial action has a gamepad binding in `src/shared/InputMap.luau`: face X/Y/B/A are Swing/Flare/Dodge/Pack, L1/R1 are Search/Bandage, L2/R2 are Kiosk/Talk, START is Menu. Left stick moves, right stick looks (Roblox default gamepad camera; no extra camera code). Shared UI map: D-pad navigates, A confirms, B backs, START opens the pause/settings menu. Modals show a focus ring and press the existing HUD buttons.
- **Gamepad processed guard:** gamepad button dispatch runs before the `gameProcessed` return in `TrialController`; Roblox marks `ButtonA` and sometimes `ButtonStart` processed for its own UI navigation, which previously swallowed Pack and Pause. The shared HUD focus ring owns modal input, so `InputMap` decides.

## Device glyphs

- `src/shared/InputGlyphs.luau` is a pure tracker shared by the client and specs. It remembers the last device that produced real input (`keyboard`, `gamepad`, `touch`) and returns the matching glyph or hint from `InputMap`.
- Deadzone 0.3 on sticks; mouse distance threshold 12 px (24 px counts as strong); grace window 0.4 s after a switch where weak input from another device is ignored; strong input (>= 0.7 stick or >= 24 px mouse) can switch immediately. This stops a resting stick or a small mouse twitch from flipping the prompt back and forth.
- Live switching: keyboard/mouse, gamepad buttons/sticks and touch events feed the tracker in `TrialController`; `View:setInputDevice` / `setGlyphs` update the on-screen hint live. Hints:
  - Keyboard: `LMB/F Swing Q Dodge G Flare B Bandage E Search C Pack K Kiosk T Terms` (69 chars, within the 72-char line).
  - Gamepad: `X Swing  B Dodge  Y Flare  A Pack  L1 Search  R1 Bandage  L2 Kiosk  R2 Terms  START Menu`.
  - Touch: `STICK Move  DRAG Look  TAP Buttons` (no key prompt; the hint label stays hidden on touch).

## Movement and touch

- Stick movement goes through the same camera-relative `humanoid:Move(direction, false)` path as keyboard WASD. `MoveRule.stickVector` clamps the stick vector to magnitude 1 and applies the 0.18 deadzone. `tests/round117.spec.luau` runs legal stick movement through the real server `MoveCheck` module: 12 ticks diagonal full stick and a half-stick walk produce zero violations and no snap; an over-speed step is still caught.
- Touch code is untouched (`Touch.luau` has no InputMap, InputGlyphs or gamepad code). Touch taps still feed the glyph tracker so a touch player sees the touch hint and never a key prompt. Touch drag/look and move pad behavior are unchanged.

## Round 116 carry-overs

- **Counter hitstop:** a counter hit no longer forces the heavy hitstop. Light hits and counters use the 0.06 s hitstop; swing 3 uses 0.10 s and a kill uses 0.14 s. The 0.06 s counter hitstop is shorter than the 0.20 s Moth poise stagger, so the body dip is no longer held over.
- **Counter multiplier:** kept at **1.02**. Raising it to 1.03 / 1.04 was tried in the balance model and each pushed the solo first-timer clear rate to 55.5%, outside the 45 to 55 band. At 1.02 the model stays at **54.6%**. Not folded, by design.

## Specs

`tests/round117.spec.luau` (wired into `scripts/check.sh`):
- mapping table has unique action ids, every action has a gamepad binding, no duplicate keyboard or gamepad binding, face buttons are X/B/Y/A, shoulders L1/R1, L2/R2 and START work, sticks map to Move/Look, shared UI has confirm/back/dpad/menu;
- Pack is C, P is not a trial action, I/O are not pack keys, hints name every action once and contain `C Pack` not `P Pack`; TrialData hints use the same line; touch hint has no key prompt;
- glyph switcher picks the right device live, ignores resting stick drift and tiny mouse twitches, honors the grace window for weak input, switches on strong input, switches on touch and back to keyboard;
- legal stick movement under the real MoveCheck has zero violations; over-speed still violates;
- wiring checks: one shared InputMap, no scattered gamepad `Enum.KeyCode.Button*` in controller/menu/modals/UI, focus ring/modal nav hooks, touch file untouched, paused card no longer checks touch mode;
- carry-over checks: counter hitstop lighter than Moth poise stagger, counter no longer forces heavy hitstop, multiplier stays 1.02.

`bash scripts/check.sh`: **exit 0, ALL CHECKS PASSED** (StyLua, selene, sourcemap, luau-lsp, all Lune specs including `round117.spec`, Rojo build, performance budget). `lune run tests/balance.spec.luau` prints `SOLO_FIRST_TIMER_CLEAR_RATE 0.546 (54.6%)` inside 45-55.

## Studio proof on `build/Place_r117.rbxlx`

Studio Play of Trial One on the built place, cutscene played through; server dev hook used only for the wave flag and health refills. The Studio viewport camera had been left `Scriptable` by the menu/cutscene flow (and the MCP Luau runner restores CameraType after each call), so a session-only client loop kept the camera `Custom` for the right-stick test; no source change was made for that. Zero `[MoveCheck]` console lines.

- **Glyph switch keyboard -> gamepad:** initial hint `LMB/F Swing Q Dodge G Flare B Bandage E Search C Pack K Kiosk T Terms`. Pressing gamepad X at t=327.33 switched the hint live to `X Swing  B Dodge  Y Flare  A Pack  L1 Search  R1 Bandage  L2 Kiosk  R2 Terms  START Menu`.
- **Right stick turns the camera:** right-stick drag at the Controller Emulator centre (Thumbstick2 1.00, 0.00 while held) rotated camera LookVector `-0.000,-0.259,-0.966 -> 0.896,-0.259,0.362`.
- **Left stick moves on the server paths:** left-stick up moved root `-6010.26, 3.22, 0.00 -> -6002.19, 3.22, 3.87` through the same `humanoid:Move` path. Server room read `seats=1 members=1 wave=1 elapsed=17`; console had no `[MoveCheck]` warning.
- **Gamepad actions:** Pack A opened the inventory (`panel=true btn=CLOSE`) and closed it (`panel=false btn=PACK`); B Dodge, Y Flare, L1 Search, R1 Bandage, L2 Kiosk (`Modal:true Focus:true`, B closed focus ring), R2 Talk toggled `READ WINDOW -> FOLD WINDOW`; START opened the pause card (`Modal:true Focus:true`) and B resumed (`Modal:false Focus:false`). Input log recorded ButtonX, ButtonA x2, ButtonB, ButtonY, ButtonL1, ButtonR1, ButtonL2, ButtonR2 x2, ButtonStart (`gp=true`, handled before the gameProcessed guard), ButtonB.
- **Keyboard run and glyph swap gamepad -> keyboard -> gamepad:** closed the Controller Emulator widget, then Studio keyboard input `C` delivered `Keyboard C gp=false`: the hint switched live from the gamepad line back to the keyboard line and Pack opened (`panel=true btn=CLOSE`); a second `C` closed it (`panel=false btn=PACK`). Reopened the widget and pressed gamepad X at t=343.31; the hint switched back to the gamepad line. Hints log: keyboard t=324.62, gamepad t=327.33, keyboard t=340.84, gamepad t=343.31.
- **Publish and live stamp:** published BUILD 117 to place `72188282576032` (`universeId 10795591317`, `persistedToCloud: true`). Live join read **BUILD 117** at 1280x901 and 1920x1080 (`~/Pictures/v117_stamp_both_sizes.png`).
- **Weakest thing a player would notice:** the gamepad hint line lists every button but never labels the left and right sticks, so a new controller player has to discover move and look on their own.
