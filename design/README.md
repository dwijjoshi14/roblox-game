# Design mockups (editable SVG)

These files are clean vector mockups for a reusable Roblox UI kit. They are game-agnostic on purpose: no game name, no game-specific words. Edit them in Figma, Inkscape, Illustrator or a text editor.

## Files

| File | Size | What it is |
| --- | --- | --- |
| `ui-kit-board.svg` | 1600 x 1000 | One-sheet design system: colour swatches with hex labels, type scale, texture swatches and every component specimen (primary and secondary button, icon button, close button, toggle, slider, progress bar, stat chips, system voice bar, toast, panel/card, tab strip, comic caption, hologram tag, RGB split title). |
| `screen-hud-wireframe.svg` | 1600 x 900 | Generic in-game HUD layout over a placeholder scene: status area top-left, phase and timer strip top-centre, action bar bottom-centre, robot guide with hologram speech box bottom-right. The dashed line marks the safe area (`CoreUISafeInsets`). |
| `panel-settings.svg` | 1280 x 720 | Modal settings window: header, tabs, sliders, toggles, comic caption box, guide robot and footer buttons, over a dimmed scene. |
| `robot-guide.svg` | 512 x 512 | The small floating robot guide mascot. Original vector art, transparent background. Use it as a guide avatar, loading mascot or settings helper. |
| `title/loading-clock.svg` | 1600 x 900 | Title sequence mockup: the loading screen as a clock face you fall into, with parallax sky, Roman numeral ring, progress second hand, hub percent and the tilted glass fourth wall panel. |
| `title/menu-board.svg` | 1600 x 900 | Title sequence mockup: the departure board menu over the wet platform, gold title sign, clock tower, warm train windows and reflections. |
| `preview/*.png` | same sizes | Rendered previews of each SVG. Use these for quick review and as references. Do not import the PNGs into Figma if you want editable vectors. |

## Palette tokens

| Token | Hex | Use |
| --- | --- | --- |
| Red (primary) | `#D7263D` | Primary actions, headers, key accents, active state |
| Deep red | `#8C1024` | Shaded red, chest panel, pressed state |
| Signal red | `#FF3B4E` | Hover, alert, glow, highlight |
| Paper | `#F5F1E8` | Panels, cards, light surfaces, body text on dark |
| White | `#FFFFFF` | Highlights, pure contrast, small labels |
| Ink | `#14141A` | Outlines, shadows, dark text, dark panels |
| Cobalt | `#1B3B8B` | Secondary panels, visor glass, dark backgrounds |
| Signal blue | `#2E6BE6` | Toggles on, links, secondary fills |
| Hologram cyan | `#4FC3F7` | System voice, scanlines, holo frames, focus rings |
| Star gold | `#FFC857` | Rare rewards, stars, caption boxes. Use sparingly |

Rules of thumb: ink outline on every component (3 to 6 px), offset hard shadow in ink (4 to 8 px) for the comic print look, red for the one primary action per screen, cyan only for system and hologram content, gold for special moments.

## Type tokens

| Role | Font | Weight / size | Notes |
| --- | --- | --- | --- |
| Display | Bangers | regular, 40 to 86 px, tracked tight | Titles and big numbers. Always pair with a red or ink offset copy. |
| Heading / label | Oswald | 18 to 30 px, letter spacing 1 to 5 | Buttons, section titles, setting names. Uppercase. |
| System voice | Space Mono | bold 13 to 17 px, regular 10 to 12 px labels | The system's voice, timers, counters, captions. |
| Tech / holo tag | Michroma | 11 to 18 px, letter spacing 2 to 3 | Small hologram labels only (SYSTEM, HOLO, GUIDE UNIT). |

Roblox side: Bangers, Oswald, Space Mono and Michroma are not all built-in Roblox fonts. In Luau use the closest built-in fonts (Builder Sans / Builder Extended, or upload the OFL fonts from `assets/fonts` as Creator Store fonts) and keep the same sizes, weights and letter spacing. The font files are in `assets/fonts` (all SIL Open Font License, free for commercial use).

## Import into Figma

One click per file:

1. In Figma, open the file browser (Home).
2. Click **Import file**, pick the `.svg`, then wait for the import to finish. It opens as a new design file.
3. Alternative: open any design file and drag the `.svg` from your file manager onto the canvas, or use **Main menu (top-left) > File > Place image**.
4. SVG imports as editable vectors and text layers. Check fonts: Figma will substitute any missing font. Install Bangers, Oswald, Space Mono and Michroma from `assets/fonts` first (or pick them from Figma's Google Fonts list) so the text stays exact.
5. Group and rename layers as you like. Copy any component group into a new Figma component set (right-click > **Create component**).

The previews in `preview/` are not needed for Figma. Import the `.svg` files.

## Re-render the PNG previews

The repo has a small free SVG renderer at `tools/bin/resvg` (not tracked in git; see `docs/toolchain.md` for the download). Fonts need ASCII file names to load on some systems, so copy them to a temp folder first:

```bash
mkdir -p /tmp/designfonts
cp assets/fonts/Bangers-Regular.ttf /tmp/designfonts/Bangers-Regular.ttf
cp "assets/fonts/Oswald[wght].ttf" /tmp/designfonts/Oswald.ttf
cp assets/fonts/SpaceMono-Regular.ttf assets/fonts/SpaceMono-Bold.ttf assets/fonts/Michroma-Regular.ttf /tmp/designfonts/

for f in robot-guide ui-kit-board screen-hud-wireframe panel-settings; do
  tools/bin/resvg --skip-system-fonts --use-fonts-dir /tmp/designfonts \
    "design/$f.svg" "design/preview/$f.png"
done
```

Every SVG is standalone XML: explicit `width`, `height` and `viewBox`, embedded `<style>` classes, embedded `<pattern>` and `<clipPath>` defs, no external images and no scripts.
