# UI kit

Code: `src/client/UI/UIKit.luau`, `src/client/UI/ScreenManager.luau`.
Mockups: `design/` (SVG) and `design/preview/` (PNG, local only).

## Palette (red primary, paper white, blue)

| Name | Hex | Use |
| --- | --- | --- |
| Red | `#D7263D` | Primary buttons, active state, top rule, progress fill |
| RedDeep | `#8C1024` | Pressed/dark accent |
| RedSignal | `#FF3B4E` | Live/alert accent (Active phase) |
| Paper | `#F5F1E8` | Light panels, light text on ink |
| White | `#FFFFFF` | Text on red |
| Ink | `#14141A` | Outlines, dark panels, text on paper |
| Cobalt | `#1B3B8B` | Secondary panels, readouts |
| BlueSignal | `#2E6BE6` | Small accents on paper |
| CyanHolo | `#4FC3F7` | Hologram borders and system voice |
| StarGold | `#FFC857` | Rare highlight only |

## Fonts (Roblox built-in, nothing to upload)

| Token | Family | Use |
| --- | --- | --- |
| `Theme.Font.Display` | Bangers | Big comic titles |
| `Theme.Font.Heading` / `Label` | Oswald | Headings, buttons, labels |
| `Theme.Font.Mono` | Roboto Mono | System voice, readouts, chips |
| `Theme.Font.Holo` | Michroma | Hologram tags, guide name |
| `Theme.Font.Body` | Builder Sans | Body text |

## Components

| Function | Returns | Notes |
| --- | --- | --- |
| `UIKit.panel(props)` | Frame | Styles `paper` (ink outline + red rule + blue tick), `ink`, `holo`. `shadow = true` adds the comic offset shadow. |
| `UIKit.button(props)` | TextButton | Variants `primary`, `secondary`, `ghost`. Uses `Activated` (mouse, touch, gamepad). Hover/press scale, disabled by Reduce Motion. |
| `UIKit.label(props)` | TextLabel | Auto height unless `size` given. |
| `UIKit.chip(props)` | Frame, set(text, color) | Mono status chip. |
| `UIKit.toggle(props)` | Frame, set(value) | Row with pill switch. 44 px touch target. |
| `UIKit.slider(props)` | Frame, set(value) | Mouse and touch drag. Does not yet support gamepad left/right; add a gamepad binding when a game needs it. |
| `UIKit.progress(props)` | Frame, set(alpha) | Thin bar. |
| `UIKit.caption(parent, tag, text)` | TextLabel | Comic caption box. |
| `UIKit.systemVoice(parent, position, size)` | Frame, say(text) | Cyan hologram bar with typewriter. |
| `UIKit.toast(parent, text, color?)` | TextLabel | Auto-dismiss message. |
| `UIKit.setReduceMotion(on)` | - | Global motion switch. |
| `UIKit.setClickHook(fn)` | - | Wired to SoundHooks UI_Click. |

## ScreenManager

```lua
local screens = ScreenManager.new()
screens:add({ name = "Hud", build = function(root) ... end, onUpdate = fn })
screens:add({ name = "Settings", modal = true, build = function(root) ... end })
screens:show("Hud", true)
screens:toggle("Settings")
```

- One `ScreenGui` named `GameUI` in `PlayerGui`, `ResetOnSpawn = false`, `ScreenInsets = CoreUISafeInsets`.
- Each screen is a full-size `CanvasGroup`: fades in, pops from 0.96 with Back easing.
- Modal screens show an ink dim layer behind them.
- `setReduceMotion(true)` makes every show/hide instant.

## Rules for new UI

1. Build with Scale + constraints, never pure pixel offsets for layout. Offsets are for padding/strokes.
2. Keep interactive elements inside the safe area; `UIKit.TouchTarget` is 44 px.
3. Use `Activated` on buttons, not `MouseButton1Click`.
4. Respect `ReduceMotion`; no essential feedback only through motion.
5. One text size rule: body >= 14 px on phones.
6. Server text is the only source of truth for numbers the player can spend.

## Mockups -> Figma

`design/*.svg` are standalone vectors. In Figma: **Home > Import file**, pick the SVG, or drag it onto the canvas. Text stays editable if the fonts are installed on the machine (Bangers, Oswald, Space Mono, Michroma are free Google Fonts; `.ttf` files are in `assets/fonts/`, fetch with `./scripts/fetch-fonts.sh`). Roblox itself uses its own built-in fonts, listed above.
