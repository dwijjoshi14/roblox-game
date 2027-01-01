# Round 118 bugfix log (BUILD 118): UI-01 Signal interface kit and new trial HUD

After round 117 (INP-01). Place `build/Place_r118.rbxlx`. `scripts/check.sh` exit 0 (ALL CHECKS PASSED). BUILD stamp = 118, pinned in `tests/trial.spec.luau`.

UI-01 only, plus the round 117 gamepad stick-label carry-over. The Signal kit was built first as one interface module and then applied to the trial HUD, the trial announcement, the old hub HUD, the settings panel and the ledger. No asset ids or textures were added; all shapes and icons are built from Frames and built-in Roblox fonts.

## Locked palette list

Only these five colours exist in the kit and in every trial screen; `tests/round118.spec.luau` rejects any other colour literal in the kit and HUD.

| Token | Hex | Use |
| --- | --- | --- |
| `Palette.Gold` | `FFC857` | player, warmth, ready actions, clock/announcement rule |
| `Palette.Cold` | `7FB8FF` | threat/cold blue, outlines, resting energy, lit flare pips |
| `Palette.Night` | `05080F` | ground, cards, dark button discs |
| `Palette.Enamel` | `0F384C` | panels and header washes |
| `Palette.Danger` | `FF3B4E` | low health, red rim, fail title |

No grey default Roblox panels remain in a trial screen.

## Kit inventory

One module `src/client/UI/UIKit.luau` with one set of scales in `src/shared/Theme.luau`; pure rules in `src/shared/SignalRules.luau`.

- **Palette** (`src/shared/Palette.luau`): the five locked colours above, no extra keys.
- **Theme scales**: one corner radius scale (`Small 4`, `Panel 8`, `Card 12`, `Pill 999`), one 4 px spacing scale (`Pad`/`Gap`), one stroke width (1.5 px for every outline), one shadow (`UIKit.shadow`, 1.5 px stroke shadow helper used by panels), one type scale (`Display 36`, `Title 26`, `Heading 20`, `Number 40`, `Body 15`, `Label 13`, `Small 11`, `Micro 10`, `Mono 12`), and built-in font families only.
- **Pieces**: `card`, `panel`, `bar`, `pipRow`, `button`, `tag`, `bigNumber`, `caption`, `softEdgeFade`, `ring`, `icon`, `segmented`, `label`, `chip`, `toggle`, `slider`, `progress`, `corner`, `stroke`, `padding`, `tween`.
- **`card` / `panel`**: Enamel fill with Night header wash; `card` parents before its shadow; `panel` keeps the centred default anchor used by Settings and Ledger.
- **`bar`**: track plus fill setter; **`pipRow`**: diamond pips with on/off setter; **`ring`**: segmented arc built from short Frames (no texture).
- **`button`**: kit button with radius, stroke, optional icon and primary/secondary/ghost variants; used by every menu, trial action and segmented option.
- **`tag` / `bigNumber` / `caption`**: kicker/status tag, numeric readout and small caption labels.
- **`softEdgeFade`**: palette Night gradient strip on the top and bottom edges of the play field.
- **Trial HUD modules** under `src/client/Trial/Hud/`: `Kit`, `Core`, `Bars`, `Layout`, `Refresh`, `View`, `Touch`, `Pack`, `Modals`, `ClearView`, `Beat`. The old legacy `UIKit` names still resolve so untouched panels keep working.

## Health badge and pips

- Plain health bar replaced by a diamond badge: rotated Night/Enamel diamond with the health number inside, Gold outline, thin segmented rim around it that drains cold blue to red as health falls (`SignalRules.healthDangerMix`), and a faint cold glow behind it.
- Low health (`SignalRules.healthLow`) switches the diamond outline, number and glow to Danger red and raises the glow; this pulls the eye without a full-screen flash.
- Under the diamond is a diamond pip row: five flare slots then one bandage slot (`SignalRules.chargePips`). Lit flare pips are cold blue, a lit bandage pip is gold, unlit slots are dim Night/Cold; `HudFlarePips` and `HudBandagePips` attributes match the row.
- On desktop (width >= 900) the badge is scaled 0.92 and the READ button sits 8 px lower so the pip row stays fully clear of the panel and readable under the rim.

## Touch thumb arc

- Keeper buttons are dark round discs in the lower-right thumb arc, icon only on phone, 5 px stroke, cold blue outline; ready actions use the Gold outline/icon and cooling actions sit dim with a segmented ring that fills back from empty to full.
- Disc diameters (`SignalRules.ArcSizes`): swing 88, dodge 56, flare 52, pack 46, search 44, bandage 42; largest nearest the thumb, then decreasing around the arc. Hit rectangles stay at least 44 px and the layout spec proves every arc button is inside the 568 x 320 screen and reachable.
- Portrait SEARCH moved from the left of BANDAGE (where it overlapped the move pad) to beside FLARE on the right arc.
- PACK and SEARCH remain visible keeper slots; PACK opens the pack panel; cooldown rings fill back for swing, dodge, flare, search and bandage.
- Clock and Marks: clock is the largest numeric text outside the health badge (24 px desktop, 21 px phone, Gold near warning); Marks is a quiet mono line near the pack (right arc on touch, action cluster on desktop).

## Trial announcement

- `src/client/UI/SignalCard.luau`: trial name, clock and one short existing Signal line (`TextData.Menu.SystemLines[3]`, "The Signal is still listening.") on a compact kit card at y 112, above the arrival wash (`zIndex 50`).
- Reveal: 0.30 s slow card fade-in with slight rise, 0.55 s thin gold rule drawing across, 1.15 s hold, 0.20 s soft settle = 2.2 s total. Existing `SFX_Sys_MessageAppear_01` cue.
- Any input (`UserInputService.InputBegan`, any input type including mouse, touch, keyboard and gamepad) dismisses it early; it never blocks play underneath. No new lore; title/clock/line use existing TextData/TrialData strings.

## Hub HUD and outside-trial panels

- Old hub HUD (`src/client/Controllers/UIController.luau`) restyled through the kit without changing its layout logic or information: it now uses the kit palette, Theme scales, kit buttons, bars and the Effects Quality segmented control.
- Settings and Ledger panels (`src/client/Menu/MenuPanels.luau`) restyled with Enamel/Night panels, Theme radius/spacing/stroke and Gold/Cold text; their anchor, scroll, layout and handlers are unchanged.
- Effects Quality option order is LOW, MEDIUM, HIGH (`UIListLayout.SortOrder = LayoutOrder`).

## Effects Quality setting

- `src/shared/Settings.luau`: `EffectsQuality` has `low`, `medium`, `high` (`EffectsQualityLevels`); stored default is `auto`. `resolveEffectsQuality("auto", isPhone)` returns **medium on a phone** and **high on a computer**.
- Wired through Settings schema, Net/RemoteService (`SettingValue` widened to string), AudioDirector, SoundHooks, TrialEffects, TrialController, UIController, MenuPanels and TextData ("Effects quality", LOW/MEDIUM/HIGH).
- `TrialController` resolves the value from the device and applies it to `LocalPlayer` attribute `EffectsQuality` and to `TrialEffects:setQuality`. `TrialEffects` sets `EffectsQuality` and `EffectsQualityScale` attributes on `TrialFeedbackGui`: low 0.45, medium 0.72, high 1.0; the effects code reads those attributes each frame (setting only this round, nothing hidden yet).

## Gamepad stick labels (round 117 carry-over)

- `InputMap.GamepadHint` now starts `L Move  R Look  `; `InputMap.StickHints` holds two entries `{ stickLeft, L, Move }` and `{ stickRight, R, Look }`.
- The HUD draws a stick icon plus one short word for each stick in a separate `StickHints` frame and strips the prefix from the button hint line, so the line reads `[L icon] MOVE  [R icon] LOOK   X Swing  B Dodge ... START Menu`.
- `Modals.setInputDevice` updates the stick hint when the device changes to gamepad; hidden on touch and when the hint line is hidden.
- Runtime check on the final build: keyboard hint `LMB/F Swing ...`; clicking Generic Gamepad X in the Studio Controller Emulator switched the button hint to `X Swing  B Dodge ... START Menu` with `StickHints.Visible = true` showing the two stick icons and MOVE / LOOK.

## Specs

`tests/round118.spec.luau` (wired into `scripts/check.sh`):
- kit uses only the five locked palette colours (no colour outside the palette in UIKit/HUD/Theme); one radius/spacing/stroke/type scale;
- every arc button rect is inside the 568 x 320 screen, at least 44 px, non-overlapping and reachable in the thumb arc; arc sizes are ordered swing > dodge > flare > pack > search > bandage;
- health badge number and rim fill match health values; low health flags and danger mix; pip row shows correct flare/bandage counts and attributes;
- announcement timings total 2.2 s (< 2.5 s), shows only existing wording and dismisses on any input type;
- Effects Quality defaults resolve medium on phone / high on computer, sanitize accepts low/medium/high/auto, and the attrs/scales are wired through;
- stick hint entries and hint prefix match InputMap and View wiring.

`bash scripts/check.sh`: **exit 0, ALL CHECKS PASSED** (StyLua, selene, sourcemap, luau-lsp, all Lune specs including `round118.spec`, Rojo build, performance budget). `tests/trial.spec.luau` pins BUILD 118.

## Studio proof

All runs used `build/Place_r118.rbxlx` in Studio Play with the dev hook for hub grant only; no source changes were made for the proofs.

- **1920 x 1080 (HD 1080, viewport 1919 x 1079, desktop):**
  - Announcement card captured over the trial arrival (`r118_hd_card_final.png`): SIGNAL kicker, `TRIAL ONE: NEXT STOP`, clock `1:30`, gold rule, line `The Signal is still listening.`, clear of the top bar and READ row.
  - HUD after it settles (`r118_hd_hud_final.png`): clock `1:30` largest number, diamond badge `100` with cold rim and pip row under it (3 lit flare diamonds + 3 dim slots), READ WINDOW, wave/progress, Marks 540 quiet at the lower right action cluster, KIOSK/SEARCH and BATON/FLARE/BANDAGE kit buttons.
  - Effects Quality default on computer: `LocalPlayer.EffectsQuality = "high"`, `TrialFeedbackGui.EffectsQualityScale = 1`. Clicking Settings → LOW in the kit panel changed the live attributes to `EffectsQuality = "low"`, `EffectsQualityScale = 0.45`, proving the value reaches the effects code. Settings panel on the phone shows MEDIUM selected; desktop settings shows HIGH selected by default.
  - Played Trial One to **Fail** from the new HUD using MCP clicks on StrikeButton (36 clicks), FlareButton and BandageButton; `HudState` ended `trial-one|Fail|...` (`hp=0`) and the client returned to Menu. Trial One run at 1920 reached Fail at 38.6 s.
- **568 x 320 (Small phone 568x320, viewport 568 x 378, touch mode, keyboard/mouse disabled):**
  - Announcement card captured (`r118_phone_card_final_568.png`): trial name, clock, Signal line, gold rule, card fits inside 568 x 320.
  - HUD captured after settle (`r118_phone_hud_final_568.png`): diamond badge `100`, six-pip diamond row under it (3 lit cold diamonds + 3 dim), clock `1:30`, Marks 540 near PACK, READ/KIOSK row, pause, move pad and all six round icon-only thumb buttons. Live geometry: Strike 470,218 92x92; Dodge 373,118 92x64; Flare 486,153 60x60; Pack 373,205 92x48; Search 320,262 48x48; Bandage 373,258 92x52; HealthBadge 72,12 48x44; ChargePips 72,40 48x7 — all inside 568 x 320.
  - Pips verified 3 flare lit, 0 bandage; phone default Effects Quality `medium` with `EffectsQualityScale = 0.72`.
  - Low health captured (`r118_phone_low_568.png`) at hp 7: badge and rim red, low-health glow, no full-screen flash.
  - Played Trial One to **Fail** from the phone HUD with MCP taps on the round StrikeButton (69 taps), FlareButton and BandageButton requests; `HudState` `trial-one|Fail|...` (`hp=0`) at 38.8 s, client returned to Menu.
  - Note: the 568 x 320 run was taken before the final two follow-up tweaks (desktop-only READ button drop and segmented `SortOrder`); the 568 width phone layout branch and its scale are unchanged by those tweaks.

## Publish and live stamp

- Published BUILD 118 from Studio (`File → Publish to Roblox → MERIDIAN → Overwrite → Grant Permissions and Publish`); Studio showed `MERIDIAN is ready to test` and the place was persisted to cloud (`persistedToCloud: true`), universe `10795591317`, place `72188282576032`.
- Live join of place `72188282576032` read **BUILD 118** at 1280x901 and 1920x1080; the menu also read `SAVE: 275 marks, cleared 0 // DataStore` (`~/Pictures/v118_stamp_both_sizes.png`, `v118_live_1280x901_s0.png`, `v118_live_1920x1080_s0.png`).
- **Weakest thing a player would notice:** on the 568 x 320 phone the announcement card spans almost the full width for its 2.2 s life and covers the top of the right thumb arc (Dodge and part of Flare) until it settles or the player taps; it dismisses on any input, but the first look hides part of the controls.
