# Round 28: soft hub without the DoF stall, phone stills, the kiosk card, BUILD 28

## 1. The hub DepthOfFieldEffect: what was checked

Round 27 named the hub's `MenuDof` (DepthOfFieldEffect) as the after-loop cost.
This round first looked for a reason in the numbers and the objects.

Diagnostic run (diag28, Place_r27, desktop 1274x628, host quiet, 12 s samples):

| Sample | Frames | Avg | p95 | Worst | Over 33.3 ms |
| --- | ---: | ---: | ---: | ---: | ---: |
| Fresh hub, MenuDof on | 725 | 16.66 ms | 17.86 ms | 18.64 ms | 0 |
| After loop, base, MenuDof on | 695 | 17.35 ms | 33.36 ms | 34.65 ms | 35 |
| After loop, FarIntensity 0 (near 0.12) | 683 | 17.70 ms | 36.86 ms | 40.10 ms | 63 |
| After loop, FarIntensity 0 and NearIntensity 0, effect on | 725 | 16.66 ms | 17.93 ms | 20.97 ms | 0 |
| After loop, effect disabled | 726 | 16.63 ms | 18.18 ms | 26.99 ms | 0 |
| After loop, all numbers put back, effect on | 682 | 17.73 ms | 34.51 ms | 36.05 ms | 79 |

What the dumps read, fresh and after the loop:

- MenuDof numbers are identical: FarIntensity 0.30, NearIntensity 0.12,
  FocusDistance 38.00, InFocusRadius 1.40, Enabled true. No script rewrites
  them per frame (grep: only MenuScene creates it; AirRule only sets the flags).
- One DepthOfFieldEffect in Lighting in both states. Lighting children after
  the loop: MenuSky, MenuAtmosphere, MenuGrade, MenuBloom, MenuDof (the old
  TrialHurtDesat leak was fixed in round 27).
- Camera position and field of view the same (about (-2001, 4.3, 1.0), FOV 56).
- Lighting properties after the loop: no difference from fresh. A second run
  (diag28b) compared Ambient, OutdoorAmbient, Brightness, ClockTime,
  ExposureCompensation, EnvironmentDiffuseScale, EnvironmentSpecularScale,
  FogStart, FogEnd, FogColor, GlobalShadows, Technology, LightingStyle,
  PrioritizeLightingQuality and more: `DIFFS:` empty. Putting all values back
  changed nothing (p95 31.42 ms, 16 over).
- The cost follows the blur amount: with the effect on but zero near and far
  intensity the hub is clean (p95 17.93 ms), with nonzero values it stalls.

So the numbers and the object do not churn. The same pass costs about 15 ms
only in the after-loop hub and not on a fresh hub. The reason in the renderer
was not found this round, and the MicroProfiler Flamegraphs still could not be
reached.

### What was tried and what was kept

`MenuScene` no longer creates a DepthOfFieldEffect. On desktop (AirRule
`air.dof` true) it only sets a tighter far fog on the fog the menu already
pays for:

- Lighting.FogStart = min(air.fogStart, 52), FogEnd = min(air.fogEnd, 360)
  (was 80 and 500).
- Touch only phones are unchanged (air.dof false).
- No new post effect: Lighting children are MenuSky, MenuAtmosphere,
  MenuGrade, MenuBloom, the same four as a fresh hub before this round.

Three soft passes on top of the fog were measured and dropped, because each
one brings the after-loop cost back (desktop 1274x628, 12 s, 15 s or more
after a loop):

| Build (fog 52/360 plus) | Frames | Avg | p95 | Worst | Over 33.3 ms |
| --- | ---: | ---: | ---: | ---: | ---: |
| BlurEffect MenuSoft Size 4 | 715 | 17.03 ms | 26.76 ms | 76.69 ms | 3 |
| BlurEffect MenuSoft Size 4 | 702 | 17.21 ms | 29.16 ms | 31.70 ms | 0 |
| BlurEffect MenuSoft Size 3 | 703 | 17.16 ms | 29.27 ms | 62.69 ms | 2 |
| MenuBloom Size 44, Intensity 0.55, Threshold 0.84 | 709 | 17.03 ms | 29.44 ms | 31.27 ms | 0 |
| Haze 2.16, fog 28/200, fog 18/130 (stills only) | | | | | |

The haze and closer-fog stills were looked at and did not soften the far city
(its far windows stay crisp). The blur and wide bloom stills did soften it,
but they broke the frame target. The soft look is traded for frame time: the
far read is now the tighter fog only, which is weaker than the DoF look.

### Proof samples, desktop 1274x628, host quiet, 12 s, 15 s or more after a full loop

Final build (fog 52/360, no DoF, no blur), Place_r28:

| Run | Frames | Avg | p95 | p99 | Worst | Over 33.3 ms | Console errors |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Loop a (full loop with stills), after loop | 718 | 16.94 ms | 28.20 ms | 30.14 ms | 34.65 ms | 1 | none |
| Loop b (quick loop), after loop | 720 | 16.78 ms | 28.02 ms | 30.65 ms | 31.36 ms | 0 | none |
| Fresh hub, before loop b | 724 | 16.66 ms | 18.06 ms | 18.75 ms | 19.80 ms | 0 | none |

Earlier fog-only runs on the same build shape (before the soft pass trials):
731 frames avg 16.66 ms p95 18.02 ms worst 18.71 ms 0 over; 731 frames p95
17.81 ms worst 19.21 ms 0 over; 731 frames p95 18.61 ms worst 29.41 ms 0 over.

Target: p95 under 28 ms and 0 frames over 33.3 ms on two separate loops. Not
held: loop a reads p95 28.20 ms with 1 frame over. The same build reads p95
18.0 to 18.6 ms on earlier runs today, so the after-loop number swings run to
run (recorded in performance-budget.md).

## 2. Phone stills at 568x320

Studio device emulation "Small phone 568x320" (569 x 399 display), Place_r28,
final build. Camera viewport read in Play: 568 x 378. Captures are the Play
window, 587 x 411 pixels, the same shape as the earlier phone stills.

- `v28_phone_hub.png`: touch hub with the MERIDIAN title, CONTINUE, ENTER THE
  LINE, THE LEDGER, SETTINGS and the BUILD 28 stamp.
- `v28_phone_clear.png`: the TRIAL CLEARED card with the Patron Call rows
  (ACCEPT / DECLINE), STEP THROUGH and RETURN TO MARLOW STREET, all on one
  screen with no scroll. The first capture came out on the aftermath notice
  (THE LINE CLOSES THE COUNT, 5 s), so the script now waits for the notice to
  pass before the capture.
- No console errors during the run. Loop stills are in
  `C:\Users\dwijj\Pictures\RobloxPlaytestScreens` as `v28_loop*`.

## 3. Content step: the kiosk Brass Flare card

Weakest remaining card after THE LINE CLOSES THE COUNT: the kiosk Brass Flare
card (`openBrassBeat`, round 19). It was weakest because it had no voice and
no gold line: its note was the purchase toast `Lines.BuySignal` ("Brass Flare
bought. One extra flare waits for you."), which said the same thing as its
line ("One extra flare waits for you each trial."). Every other aftermath and
outcome card now has a speaker line and a gold accent; this one repeated
itself.

Built now:

- `TextData.TrialTwo.KioskMoment.FlareLine = "KEEPER: One flare kept in your
  coat for the next dark walk."` (the Keeper speaks, like the Patron lines).
- `KioskMoment.FlareNote = "The brass is yours now. One more flare at every
  dark walk."` shown as the card's gold line (gold, 11 px), the same gold note
  treatment as the notice and close cards.
- `openBrassBeat` passes `moment.FlareNote` with the gold flag and holds the
  card 3.6 s. Copy rules kept: 59 and 59 characters, no hyphens, no
  exclamation marks, no emoji.
- Trial One stays 1:30, the manhwa timeline and all balance numbers are
  unchanged.

## Checks, loops, stills

- `stylua src tests` then `bash scripts/check.sh`: ALL CHECKS PASSED.
- Ceilings kept: menu 376 parts / 12 lights / 8 emitters / 11 beams, touch
  374 / 12 / 8 / 11, arena 163, train 230.
- Loops: loop a (full loop, final build) ran cutscene, Trial One, fail card at
  129.0 s, retry, clear, win card, hub, Trial Two, Patron Call decline, hub,
  then the after-loop sample: no console errors. Loop b (quick loop) ran the
  same shape: no console errors.
- New checks in `tests/aftermath.spec.luau`: Keeper line, gold note, client
  passes `moment.FlareNote`, no `Instance.new("DepthOfFieldEffect")` or
  `effect.Name = "MenuDof"` in MenuScene, no `Instance.new("BlurEffect")` in
  MenuScene, and the fog line `Lighting.FogEnd = math.min(air.fogEnd, 360)`.

## Publish and live join

- BUILD 28 published with Publish As on the MERIDIAN experience (Overwrite),
  then Grant Permissions and Publish.
- Live join stills: `v28_live_1280x901.png`, `v28_live_1920x1080.png`,
  `v28_live_natural.png`. The 1280x901 still reads **BUILD 28** bottom right
  on the hub, with CONTINUE, ENTER THE LINE, THE LEDGER and SETTINGS.

## Weakest thing left

The after-loop hub p95 swings run to run between about 18 ms and 28 ms without
any DoF in the hub, and the fog-only far look is weaker than the old soft
look. The cause of the swing inside Studio's renderer is still unknown.
