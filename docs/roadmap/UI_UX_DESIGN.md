# UI and UX: the Signal interface

## System
One card language: #05080F panel at 0.12 transparency, 1.5 px gold border, header strip in Michroma, body in BuilderSans, 8 px spacing grid, minimum touch target 44 px, safe area aware. Layout in scale plus size constraints. All motion through `Ease` and honours ReduceMotion.

## Trial announcement (the signature moment)
- **Layout:** top centre, width min(560 px, 90% of screen). Row 1 `SIGNAL 09 // TRIAL TWO`. Row 2 title. Row 3 goal. Row 4 failure condition and reward.
- **Timing:** 0.00 s chime and a 1 px gold line draws outward. 0.15 s panel opens vertically. 0.30 s title types at 40 characters per second. Holds 3 s. Then shrinks into the objective tracker at top left (0.35 s).
- **Behaviour:** tap to collapse. Never blocks input or covers enemies on a 568x320 screen (compact version is title and goal only).

## Screens
| Screen | Design |
|---|---|
| HUD | Bottom left health, bottom right action buttons in a thumb arc, top left objective, top right Marks and timer |
| Watcher feed (proposal) | Right edge, max 2 short lines, fades in 3 s, off switch |
| Profile | Patron sigil, Gifts, Records, best times |
| Gift choice | Three cards, each showing gain and price side by side |
| Kiosk and pack | Keep current rebuild; restyle only |
| Clear and fail | Grade, what you did well, one next goal, Retry |
| Party | 4 small health bars with Patron icon |
| Settings | Add Effects Quality (Auto, Low, High), Watcher feed, Damage numbers |
| Dialogue | Bottom card with speaker sigil, advance on tap |
| Save warning | When memory fallback is active, a persistent plain banner: progress will not save this session, rejoin |

## Input
Add gamepad (swing R2, dodge B, counter L2, gift Y, flare R1, interact X) and show the right glyph per device. Use the Input Action System if Freebuff confirms it in current docs.

## Clean up
Retire the old hub HUD that shows the generic round phase. Resolve P meaning both pack and settings by giving settings Esc style access outside trials.
