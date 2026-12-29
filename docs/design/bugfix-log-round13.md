# Bugfix log: round 13

Round 13 covers four items from the round 12 review: the CONTINUE bar hover, the
Trial One hero frame, the missing desktop harness captures and the Toll wash from
the gold light.

## 1. CONTINUE bar hover

Cause: `MenuButtons` relied on `TextButton.MouseEnter` and `MouseLeave` alone.
The engine re-tests hover only on pointer moves, and it can miss a button that
is scaled, revealed or covered at the moment the pointer crosses it. The primary
CONTINUE bar is the record that scales on reveal, so its enter event was lost
while ENTER THE LINE (the smaller secondary record) still fired.

Fix: `MenuButtons` now reads the pointer each frame. It takes
`UserInputService:GetMouseLocation()` and asks
`PlayerGui:GetGuiObjectsAtPosition` for the GUI objects under it, walks each one
up to a record and calls `setHovered(index, on)`. `MouseEnter` and `MouseLeave`
still call the same `setHovered` function, so the state only changes once. The
pointer read is gated on `UserInputService.MouseEnabled`.

Live proof (v13, live Player, foreground, same changed pixel comparison as round 12, threshold > 6 per channel):

| Move | 1280 x 901 CONTINUE bar (310,660,970,755) | 1920 x 1080 CONTINUE bar (630,839,1290,934) |
| --- | --- | --- |
| rest -> CONTINUE | 733 px | 656 px |
| CONTINUE -> rest | 733 px | 656 px |
| rest -> CONTINUE again | 519 px | 1113 px |
| rest -> move inside panel (noise) | small | small |

| Control | 1280 x 901 | 1920 x 1080 |
| --- | --- | --- |
| rest -> ENTER THE LINE (420,770,860,825) | 154 px | 1122 px |
| rest -> CONTINUE (animated scene box 300,100,980,225) | 13173 px | 12582 px |

In v12 the same test gave 445 px on the bar against 29411 px on the scene
control: the bar did not change. In v13 the bar changes on every approach and
returns on every leave (733 / 656 px, symmetric). The change is the gold border
thickening from 1.5 to 2.5 and the bar scaling to 1.02; the fill lift
(#061024 -> #1A3C80 at 0.92) reads only faintly. Strips:
`v13_live_bar_cmp_1280.png`, `v13_live_bar_cmp_1920.png`.

Weakest thing left: the change is small (733 px at 1280) and mostly the border
and the 2 % scale; the fill lift is hard to see in a still. The temporary
`[R13HOVER]` logging build was not played live before it was removed, so v13
has no live MouseEnter/MouseLeave log lines. The fix rests on the changed pixels
above.

## 2. Trial One hero frame

- Scenario card: `panelOpen` starts `false` in `TrialHud`. READ WINDOW opens it.
  ScenarioPanel covered 12.64 % of the 568 x 378 frame; folded it covers 2.37 %.
- Ceiling lamp: `TrialController` adds a fixed over-the-shoulder camera offset of
  1.6 studs to the right (removed when the trial ends). The camera sat under the
  near ceiling lamp and its left end was cut by the frame edge; the offset puts
  both lamp bars inside the frame.
- Wave: `TrialData.Waves[1].at == 12` is pinned by tests, so no enemy exists in
  the first 12 s. The 0.5 s, 1.5 s and 3.0 s frames show the carriage, the doors
  and the player. Enemy rim numbers are given on the wave 1 frame.

Numbers (568 x 378 Studio Play frame, brightness 0..255):

| Frame | Mean before | Mean after | Dark share (<20) before | after | Bright share (>=200) before | after |
| --- | --- | --- | --- | --- | --- | --- |
| 0.5 s | 29.6 | 23.9 | 63.6 % | 76.4 % | 2.48 % | 2.71 % |
| 1.5 s | 32.9 | 46.6 | 60.9 % | 33.1 % | 3.31 % | 3.20 % |
| 3.0 s | 50.0 | 47.8 | 15.2 % | 27.7 % | 3.78 % | 3.30 % |
| wave 1 | 52.0 | 46.3 | 15.1 % | 30.3 % | 4.76 % | 2.85 % |

The before frames came from a resumed profile (menu CONTINUE, no cutscene). The
after frames come from a fresh profile (cutscene, then Trial One). The 0.5 s
frame is still the wash lift in both.

Weakest thing left: the bright share went down a little (2.48 -> 2.71 at 0.5 s is
up, 3.78 -> 3.30 at 3.0 s is down) and the after frames carry the cutscene ->
trial wash, so the two runs are not the same start state.

## 3. Desktop harness captures

Added: kiosk and reward card at 1920 (canvas 1920 x 1080), reward summary card
at 1280 (canvas 1280 x 720). Every harness capture keeps the caption that says
it is a harness. The harness cannot show the CONTINUE hover state: its canvas
distorts hit positions, so hover is proved on the live Player at 1280 and 1920
instead.

## 4. Toll wash

Cause: the WindowOpens shot runs before Toll in cutscene order. `WindowOpen` set
`goldTarget = 2.0` and `WindowSettle` left 1.05 with `goldLight.Range = 16`, and
the light was still on through the Toll shot. Fix: at the `Toll` cue
`goldTarget = 0.3`, and `goldLight.Range` goes 16 -> 14.

| Toll 6.0 s frame | Mean | Dark share | Bright share (>=200) |
| --- | --- | --- | --- |
| v11 | 59.8 | 48.8 % | 3.42 % |
| v12 | 70.9 | 41.6 % | 7.79 % |
| v13 | 56.5 | 51.2 % | 3.32 % |

Gold beat kept: WindowOpens 5.0 s mean 54.4 (v12 59.4, v11 39.0), dark 23.1 %,
bright 4.15 %, pet bright pixels 413 (v12 504), orb 0.

Weakest thing left: Toll 6.0 s is 3.3 below v11 (56.5 vs 59.8); the seat glow
is a little lower than the earlier good frame.

## Checks

- stylua: clean.
- `scripts/check.sh`: ALL CHECKS PASSED.
- Live join on v13 at 1920 x 1080 and 1280 x 901: see screenshots `v13_live_*`.
