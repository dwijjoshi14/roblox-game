# MERIDIAN title sequence: loading screen and main menu

Research, art direction and build notes for the loading screen (`src/client/Menu/LoadingScreen.luau`, `LoadingLayout.luau`) and the main menu (`MenuUI.luau`, `MenuScene.luau`, `MenuStation.luau`, `MenuBackdrop.luau`, `MenuTrain.luau`, `MenuKit.luau`). No cutscene or trial file was edited. Nothing here was run in Studio or on a phone; layout fit is checked by maths in `tests/progress.spec.luau`.

## 1. Installed Roblox skills and tools

- The repo has 46 skills in `.agents/skills/` (not committed, third party). They come from `scripts/install-skills.sh`: 23 from [EL4CTEO/roblox-skills](https://github.com/EL4CTEO/roblox-skills) (MIT), 10 from [TabooHarmony/roblox-brain](https://github.com/TabooHarmony/roblox-brain), 12 from [nonlooped/roblox-suite](https://github.com/nonlooped/roblox-suite). There is no `roblox/skills-src` folder in this repo. I compared the installed set with the upstream `EL4CTEO/roblox-skills` clone in `/tmp/roblox-skills` (head `1cf65e4`, 2026-12-22): every upstream skill is already installed, so no new skill was added.
- Skills used this pass: `roblox-ui` (CanvasGroup, UIScale, UIGradient, TextScaled limits, touch targets, offset only for fixed details), `roblox-animation-vfx` (emitters capped at 100 per second on mobile, lifetime max 20 s, beams and highlights, effect cleanup), `roblox-vfx`, `roblox-building` (lighting style, the Future/Realistic flags, Atmosphere vs sky, shadows off on phones), `roblox-performance` (draw call and transparency rules), `roblox-world-building`.
- The repo tools are unchanged and were used: Rokit toolchain (stylua, selene, rojo, lune, luau-lsp), Blender 4.5 under `tools/blender`, `tools/bin/resvg` for SVG mockups, Pillow for `design/menu/make_textures.py`. Figma import is via the editable SVGs in `design/` (see `design/README.md`).

What the skills changed in this build:

- `CanvasGroup` is used for the menu gold window reveal, so one `GroupTransparency` tween fades the whole glass panel instead of tweening every pane and bar.
- `UIScale` drives the title snap and the reveal push in, not `Size` tweens, so layout stays stable.
- No `UIBlur` and no `ParticleEmitter2D`: both are Studio beta in December 2026 and cannot publish yet.
- No second emitter or light spam on the phone: the menu keeps 6 emitters, 8 lights, 12 beams, and touch only devices still drop clouds, DoF, dust and headlight motes.
- Touch targets stay at `Theme.TouchTarget + 4` (48 px).

## 2. Reference title sequences and what we took

| Reference | What works there | What we took |
| --- | --- | --- |
| [Persona 5 menu](https://personacentral.com/persona-5-panel-concept-development-ui) (Atlus panel, CEDEC+Kyushu 2017; [Eurogamer](https://www.eurogamer.net/lets-talk-about-persona-5s-menus)) | One dominant colour and one ground; a single guiding line draws the eye; transitions slash and slam instead of fading; type tilts off level; every menu item moves on its own beat. | One gold guiding rule that draws itself under MERIDIAN; one cyan accent only; tilted glass panel on the dial; the board rows are numbered and selected with a gold bar, not a glow box. The title snaps and jitters, it does not fade in. |
| [Omniscient Reader's Viewpoint opening and manhwa](https://www.crunchyroll.com/news/features/2022/2/21/feature-what-makes-an-anime-opening-great) | Cold blue world, one warm gold light, a sky with constellations as characters, system windows as part of the world, lots of negative space. | The loading dial is the sky and the clock at once; constellations draw in the far layer; the fourth wall panel is glass sitting on the clock; gold is the only warm colour on both screens. |
| [Cyberpunk 2077 loading screens](https://wiki.redmodding.org/cyberpunk-2077-modding/modding-guides/everything-else/custom-loading-screens) | Full bleed art, stark graphic bars, title and system text layered over a scene, glitch and scanline accents, no boxed dashboard. | The loading screen has no cards: percent sits in the hub, the progress bar is the second hand, and the phase line sits at the edge. Glitch is used once on the title, not everywhere. |
| [Honkai: Star Rail loading screen](https://honkai-star-rail.fandom.com/wiki/Loading_Screen) | A moving scene behind the load, lore text low on screen, a thin progress line and a symbol at the end, one hero element that carries the mood. | The moving scene is the clock you fall into; one rotating italic story line low on screen; the phase line is one bracketed row; the hub percent gives a single readable number. |
| Roblox loading screens and Studio/DevForum guides ([Roblox docs](https://create.roblox.com/docs/players/loading-screens), [DevForum feedback thread](https://devforum.roblox.com/t/feedback-on-loading-screens/493917), [polyspawn guide](https://polyspawn.de/guides/roblox-loading-screen-design)) | Real progress tied to `ContentProvider:PreloadAsync`, one hero logo, minimal clutter, mobile safe areas and scale based layout. | Progress still follows real preload and the server profile wait. Layout is pure maths from `LoadingLayout` and re-applied on viewport change. |

Roblox UI technology notes used: [UIGradient](https://create.roblox.com/docs/en-us/reference/engine/classes/UIGradient) (linear gradients only here, so no beta dependency), [UI animation docs](https://create.roblox.com/docs/ui/animation), [UI appearance modifiers](https://create.roblox.com/docs/ui/appearance-modifiers), [2D particle emitters (beta, not used)](https://create.roblox.com/docs/ui/2D-particle-emitters), [Styling Transitions](https://devforum.roblox.com/t/full-release-styling-transitions/4646867).

## 3. Loading screen: a clock face you fall into

**Idea.** The whole screen is one object: a brass clock dial you are falling into. Nothing is a separate box on top of it. The percent lives inside the hub. The progress bar is the second hand filling the outer ring from twelve o'clock. The fourth wall reads as a glass plate floating on the dial.

**Three 2D parallax layers** (each a Frame, moved in the one update loop at its own speed):

| Layer | Contents | Motion |
| --- | --- | --- |
| Far (`FarLayer`, speed 7 px / 4 px) | Navy field gradient, 3 nebula blobs, 12 stars in two constellations (7 and 5), 10 gold constellation links that draw in, 1 shooting star every 6.5 s | Slow ellipse drift, opposite phase to mid |
| Mid (`MidLayer`, speed 12 px / 6 px) | 3 brass gears with 2 teeth each, spinning at -9, 14 and -18 degrees per second; 10 paper pages (4 far, 3 mid, 3 near with ink rules) drifting inward | Faster ellipse drift; gears spin; pages tumble and respawn at the edge |
| Near (`NearLayer`, speed 3 px / 2 px) | The dial: outer rim stroke, 12 ring segments, 12 ticks, 12 Roman numerals as a real ring, inner ring, hub, hour hand, minute hand, second hand (progress), double rim bloom, face | The dial slowly pushes in (scale 0.92 to about 1.02) and turns backwards at 2.2 degrees per second; vignette edges sit above it |

**Title block.** MERIDIAN snaps in at 0.12 s with a cyan ghost copy that jitters sideways for 0.36 s and a scale from 1.18 down to 1. The gold rule draws itself from the centre from 0.18 s to 0.60 s. NOCTURNE typewrites from 0.50 s. The tagline fades up from 1.05 s.

**Glass fourth wall panel.** Tilted -3 degrees (compact) or -4 degrees (tall), a blue gradient glass with a cyan stroke, a diagonal sheen that slides slowly, two gold bracket corners and a gold glyph dot. It slides in from 0.45 s. Three lines type one character at a time with a `Guide_Blip` every third character; line 3 shows once and is about the reader. Its text rects stay out of the dial circle by layout rule.

**Big beats.**

| Beat | When | What happens |
| --- | --- | --- |
| Snap | First frame after real progress reaches 35 percent, or at 2.4 s on a fast load (never before 0.6 s) | The whole dial kicks forward 16 degrees (ease out over 0.16 s), the root gets a 5 px / -2 px screen kick, and a bright warm-white flash line crosses the dial for 0.16 s |
| Wisp | 1.5 s to 2.8 s | One glowing wisp with a two dot trail crosses in front of the dial, left to right on a low arc, once per load |
| Pages burst | When `fadeOut` starts | All pages accelerate into the hub over 0.38 s and fade out |
| 100 percent pulse | When target is 1.0 and shown is at least 0.985 | Ring segments, second hand and the hub percent pulse between gold and warm white for 1.1 s |
| Shutter wipe | `fadeOut(0.45)` | Two black shutter bars pivot on the dial centre and swing shut like clock hands (top and bottom, growing to the edges over the fade time), a black overlay closes over the last 45 percent; the wipe yields until the GUI is destroyed |

**Second by second on a fast join** (real work still drives 0.06 to 0.72 to 0.90 to 1.00 in `FlowController`):

| Time | What the player sees |
| --- | --- |
| 0.0 s | Far field, nebula, 12 stars and links start; mid gears and pages already turning; dial pushed slightly back with bloom; the board is still dim (percent 0 percent in the hub). Progress starts at 0.06 from real preload. |
| 0.12 s | MERIDIAN snaps in with the cyan ghost glitch; NOCTURNE starts typing at 0.50 s. |
| 0.18 to 0.60 s | Gold rule draws itself from the centre. |
| 0.45 to 0.60 s | Glass fourth wall panel slides onto the dial; line 1 starts typing at 0.60 s. |
| about 0.5 to 1.2 s | Second hand sweeps the outer ring as real preload items report in; ring segments light from XII clockwise; hub percent counts up. |
| 1.05 s | Tagline fades up. |
| 1.5 to 2.8 s | Wisp crosses in front of the dial once. First story line appears at 2.8 s. |
| about 2.0 to 2.6 s | At 35 percent real progress (or 2.4 s at the latest) the dial does its single forward snap with the screen kick and flash line. |
| about 2.5 to 4.2 s | Lines 2 and 3 type; constellations finish drawing; shooting star at 6.5 s if still open. |
| when work ends | Profile ready sets 0.90 (phase OPENING THE LINE), settle sets 1.00 (phase READY): ring, second hand and percent pulse gold for 1.1 s. |
| fade | The fade is allowed once line 2 is typed (about 4.0 s, capped by the 4.6 s typing limit). `fadeOut(0.45)` bursts the pages into the hub, closes the clock hand shutter, yields 0.5 s, destroys the GUI, then opens the boot gate. |

**Flow rules kept.** Progress still comes only from `FlowController` real work (`PreloadAsync` and the server profile wait). `LoadingScreen` has one `RenderStepped:Connect`. `fadeOut` yields until destroyed, and both the cutscene and the menu wait on `FlowController.waitForBoot()`. The cutscene never starts under the loading screen.

## 4. Main menu: a scene from the film

**Reveal.** No cut. `MenuScene` starts the camera behind a 3D gold window gate (9 parts and 1 warm PointLight standing on the platform at the site, 18 studs wide and 17 tall, two glass panes, gold pillars, mullion and transom). Over 2.6 s the camera pushes through the panes from (site - 62, 8.2, 9.5) looking at the gate to the low platform position (site - 30, 9.2, 14.5), look easing from the gate to the platform and tower, FOV 42 to 55, ease out cubic. Over the same opening `MenuUI` plays a warm glass pane with a gold frame: a `CanvasGroup` at ZIndex 70 that scales to 3.6 and fades via `GroupTransparency` over 1.7 s (1.2 s on touch), then hides. The two halves are timed to land together.

**The set** keeps everything from the previous menu scene (train, rounded roof, brass window frames, gradient window glow, door seals, headlight cone, wet platform, puddles, lamp reflections, clock tower, three skyline layers, ghost train, rain, fog, pages) and adds:

- **Gold window gate** and its light at x -44 on the reveal path.
- **Title sign:** a 17 x 3.2 stud gold-trimmed sign over the platform with MERIDIAN in gold Michroma and `NOCTURNE // HARBOR LINE · 21:07` under it, lit by its own warm neon strip.
- **Tower reflection:** two long gold and brass streaks on the wet floor under the tower dial line.
- **Rotating sky:** nebula, stars and constellation links now live in `SkySpin`, turned 0.012 rad per second around the harbour. System line billboards stay fixed.
- **Sky glow:** two large soft neon glow balls (violet and blue) behind the skyline, plus a brighter `SkyGlow` horizon.

**Grade raised for phone readability.** Ambient `#222C4A` (was `#080C16`), OutdoorAmbient `#3C4E7A` (was `#182640`), Brightness 2.6 (was 2.0), ExposureCompensation 0.0 (was -0.2), EnvironmentDiffuseScale 0.75, Atmosphere Density 0.42, Haze 3.0, Glare 0.25, colour `#22335A`, decay `#4A3A7A`, ColorCorrection brightness 0.0, contrast 0.14, saturation -0.04, Bloom 0.55 / 20 / threshold 0.9. On touch only devices clouds, GlobalWind, DoF, dust motes, headlight motes and (from before) half the rain still stay off.

**Departure board menu.** The four items are on a station departure board, not floating slabs: a navy glass board with a gold stroke, a `DEPARTURES // MARLOW STREET 21:07` header, a gold hairline, numbered row codes (`01` to `04`), a 3 px left accent bar (cyan idle, gold selected), warm gold selected text and each row at least `Theme.TouchTarget + 4` (48 px) tall. ENTER THE LINE, CONTINUE (only when `hasSave`), THE LEDGER and SETTINGS behave as before, with the same keyboard, gamepad and touch input. On touch only devices the idle flicker and ghost copy are off, and the row fill is more solid so it reads over the brighter scene.

**Phone counts.** Menu scene and loading screen are both counted on build: see `docs/design/menu-scene.md` for the scene counts and `docs/design/loading-menu-flow.md` for the loading counts and layout fit.

## 5. Files

| File | Role |
| --- | --- |
| `src/client/Menu/LoadingLayout.luau` | Pure layout, frame plan (127 of 130), timing, fit checks (including percent in hub) |
| `src/client/Menu/LoadingScreen.luau` | The clock you fall into: 3 layers, snap, wisp, pulse, burst, shutter wipe |
| `src/client/Menu/MenuScene.luau` | Push through the gate, low camera, rotating sky, raised grade |
| `src/client/Menu/MenuStation.luau` | Gold gate, title sign, tower reflection |
| `src/client/Menu/MenuBackdrop.luau` | Sky spin model, sky glow |
| `src/client/Menu/MenuUI.luau` | Window reveal overlay, departure board rows |
| `design/title/loading-clock.svg`, `design/title/menu-board.svg` | Editable Figma mockups of the two screens |
| `docs/design/title-sequence.md` | This file |
