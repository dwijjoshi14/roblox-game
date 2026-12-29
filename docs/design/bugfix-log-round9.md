# Bugfix log: round 9 (dark middle, transitions, panels, feel, tiny flaws)

Place: `build/Place_r9g.rbxlx`, published v9 to 72188282576032.

## 1. The dark middle (Voxel)

What was wrong: under Voxel at ClockTime 0 the grade was too heavy. Raising
Lighting.Ambient and ExposureCompensation barely moved the frame (measured:
exposure 0.9 -> 0.0 change, ambient 140/160/210 -> 0.0 change at a fixed
camera), and LightingStyle is Soft in Play no matter what the place file or a
LocalScript says (`Enum.LightingStyle.Realistic.Value = 0` in the file, Studio
Play still shows Soft). The levers that do work are the colour correction and
the Atmosphere.

What changed:
- `AirRule` Menu space: `gradeBrightness = 0.09` (new optional field, colour
  correction lift, 0 in every other space), contrast 0.18 -> 0.08, tint
  {235,240,255}, atmosphere air colour {64,96,170}, decay {52,84,150}, haze
  1.2, glare 0.2, ambient {56,74,116}, outdoorAmbient {64,88,134},
  brightness 2.8, diffuse 0.9, exposure 0.34, FogStart 80, FogColor
  {20,34,64}. Density stays 0.38 and FogEnd stays 500 so the depth order
  checks still pass.
- Menu lights: lamps 1.0 -> 1.25 (range 18), clock 0.85 -> 1.0 (range 18),
  platform lamp 0.9 -> 1.1 (range 22), east wing 1.1 -> 1.3 (range 24). Hero
  gold ticket window stays 3.3 (range 30), the brightest by far.
- Mid ground soft fill: the ghost train's cold light (`GhostGlow`,
  `#8FB4F0`) keeps a base 0.7 and range 46 when the ghost is away (was 0 and
  34), so the middle platform always has a cool fill under the pass.
- `ArRule` Menu grade applied in `MenuScene` via `correction.Brightness`.
- Server boot pins `LightingStyle = Realistic` and quality priority for real
  clients (no effect in Studio Play, kept for published servers).

Average screen brightness (0..255, phone screen area of the 587x411 capture):

| Frame | Round 8 | Round 9 |
| --- | ---: | ---: |
| Menu default | 14.1 | 23.3 |
| Platform | 14.7 | 23.7 |
| East wing | 12.0 | 19.6 |

## 2. Hub -> cutscene transition

`MenuController.exitThroughVeil`: pure black (was `#03060F`), rise 0.42 -> 0.16 s,
hold 0.12 -> 0.22 s, lift 0.7 -> 0.55 s. Same wash timing as the trial opener
(`TrialHud` fade from black 0.55 s); the cutscene keeps its own fade up from
black. Reduce Motion still skips the veil.

## 3. Pack and kiosk finish

- Hover: rows lift to a blue `#162C4E` fill and a full gold edge (was a
  transparency nudge only). Verified with a real pointer move.
- Selected: the last pressed row keeps a gold edge (0.35) until another row is
  pressed or the panel closes.
- Pack rows get the same gold edge; kiosk name, price (right aligned left of
  BUY) and blurb unchanged from round 8.
- Desktop: the HUD is a full screen root with responsive relayout
  (`relayout(size)`), so the panels scale with the viewport. NOT checked with
  a desktop screenshot this round (Studio was left in 568x320 phone emulation).

## 4. Sound and feel

- Reward beat: one soft hit (`SFX_Sys_MessageAppear_01`, volume 0.75) when the
  card appears; the gold rule opens from 20% to 56% width and the title, line
  and skip hint slide up 6 px in 0.34 s.
- Gold wash on clear: low whoosh from `CUT_SFX_Dive` at 0.55 volume, pitch
  0.82.
- Tick under the lost Toll line: the `TollAppear` tick now carries a pulse,
  two softer lower ticks at 0.8 s (0.62, pitch 0.9) and 1.6 s (0.4, pitch
  0.8). No new cue was made; every sound is an existing cue.

## 5. Tiny flaws fixed (menu, loading, cutscene pass)

1. Menu: the in-world MERIDIAN sign had a second line ("NOCTURNE // HARBOR
   LINE · 21:07") that stacked a third copy of the line and time right under
   the HUD tagline. The sign is now the wordmark only.
2. Menu: the pack and kiosk hover state was nearly invisible (transparency
   change on a dark glass fill). Now a colour lift plus gold edge.
3. Menu/trial: the pack and kiosk rows had no persistent selected state after
   a press. Added.
4. Trial: Retry, Return and Step Through were hard cuts from the cards. Now a
   0.14 s black wash.
5. Trial: the gold clear wash had no sound; added the low whoosh.

Seen but NOT fixed this round (need a scene pass, listed so they are not lost):
- The menu sky shows a bright flat blue card top-left in the default frame
  (a sky shell edge) and a pale card top-centre; it reads as a stray panel.
- The in-world MERIDIAN sign sits directly behind the HUD wordmark in the
  default and hub frames; the two words stack.
- Loading screen: a small bubble glyph sits on the dial rim bottom-right.
- Cutscene window panel: the dark page fill lets the avatar's shirt text
  bleed through the panel title on the WindowIn shots.
- Desktop screenshots of the pack and kiosk were not taken.

## Checks

- `stylua src tests`, `scripts/check.sh`: ALL CHECKS PASSED. Counts unchanged
  from round 8 (menu 381 / 12 / 8 / 10, 14.7 MiB; arena 163; train 230).
- Balance numbers unchanged from round 7 (no wave or economy change).
