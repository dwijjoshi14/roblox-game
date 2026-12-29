# Bugfix log: round 16

Round 16: hover instrumentation on the live Player, and a fixed trial arrival fade.

## 1. Hover: the live Player does not run the published build

Instrumentation added (temporary, `MenuButtons.luau`): for 6 s after the menu is
built, every 0.1 s it records:
- the pointer position (`UserInputService:GetMouseLocation()`),
- the Primary bar `AbsolutePosition` and `AbsoluteSize`,
- whether the pointer is inside that rectangle,
- the stored hovered state, modal, busy and `MouseEnabled`,
- the count and the list from `PlayerGui:GetGuiObjectsAtPosition` with each
  object's name, class, ZIndex and parent chain (5 levels).

The log went out twice: as `warn("[HOV16] ...")` and as an on-screen TextLabel
(GUI `HoverDebug16`, DisplayOrder 999). `check.sh` passed with the debug in.
The build was verified in the opened Studio with `execute_luau`: the
`MenuButtons` source contains `HOV16` (len 16838) and the built file contains
it (2 hits).

Publishing:
- File > Publish (quick) from the local `Place_r16.rbxlx` reports success in the
  Studio log, but the place version stayed on v36 for every quick publish.
- File > Publish > Update existing experience > MERIDIAN > Overwrite > Grant
  permissions: the Studio log shows
  `publishAs: currentUniverse=0 currentPlace=0 -> targetUniverse=10795591317
  targetPlace=72188282576032 isPublish=1`, `Publish succeeded` at 13:17:57Z,
  and the dialog showed "MERIDIAN is ready to test!".

Live joins after that publish (four fresh launches, `roblox://placeId=...` at
1280 x 901, one at full screen):
- Player log: no `[HOV16]` line at all, while the same log has the client's own
  warnings `[Open] client boot done` and `[Open] client flow state route: Menu`.
- Screen: the menu shows no `HoverDebug16` label and no debug boxes.

So the live client runs a build that does not contain the published code. The
place id in the join line is 72188282576032 and the publish target is the same
place id. The published version is not what the live server serves.

Consequence: the hover log could not be read from a live Player. The four
possible causes (pointer never on the rectangle, another object on top, wrong
rectangle, state set then cleared) are not decided. The live hover stills from
rounds 14 and 15 came from that same older build, so they do not measure the
round 13 to 15 hover code either.

## 2. Trial arrival fade

Cause found: `view.show()` started the arrival wash (`fadeFrom(BLACK, 1, 0.55)`),
then the first trial snapshot changed the phase to `Active`, and the retry
branch in `refresh` saw the wash visible and started `fadeFrom(BLACK, 1, 0.4)`
on the same frame. That cancelled the arrival tween after 7 ms (`[ARR16] end
elapsed=0.007` in two runs) and replaced it with the 0.4 s fade.

Change (`TrialHud.luau`):
- `arriveFade()` starts the wash only when the trial HUD is shown and
  `CutsceneGui` is gone (the cutscene overlay no longer covers the trial), and
  runs for a fixed 0.55 s.
- `arrivalOn` guards the retry branch so it no longer takes over the wash.
- The run logs `[ARR16] start=<clock> dur=0.55` and
  `[ARR16] end=<clock> elapsed=<s>`. A capture can target `start + 1.5 s` and
  `start + 3.0 s`.

Two fresh runs on `build/Place_r16.rbxlx` (new profile, cutscene first, frames
taken from the logged start):

| Run | start clock | end elapsed | 1.5 s mean | 1.5 s dark | 1.5 s bright | 3.0 s mean | 3.0 s dark | 3.0 s bright |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| a | 147.301 | 0.561 | 24.9 | 76.3 % | 2.79 % | 50.8 | 22.4 % | 4.56 % |
| b | 262.809 | 0.549 | 24.9 | 76.3 % | 2.80 % | 53.2 | 19.3 % | 4.75 % |
| difference | | | 0.0 | 0.0 | 0.01 | 2.4 | 3.1 | 0.19 |

At 1.5 s the two runs agree. At 3.0 s they differ by 2.4 points in mean and 3.1
points in dark share: just over the 2 point bar. The two 3.0 s frames look the
same (same camera, same scene, same HUD); the whole view is slightly brighter
in run b. That looks like a brightness still settling around 3 s, not the wash
(the wash ends at +0.55 s).

Note: the dark share at 1.5 s is high in both runs because the carriage is in
its dim arrival look at that moment (the HUD is fully visible, the ceiling
lamps are lit, the carriage walls and floor are dark). By 3.0 s the carriage is
fully lit. The wash itself ends at +0.55 s.

Weakest thing left: the hover cause is not found, because the live Player does
not run the published build; the fix for that is outside the place code
(publish/audience path or server version).

## Checks

- stylua: clean.
- `scripts/check.sh`: ALL CHECKS PASSED.
- Loops: two full loops on `build/Place_r16.rbxlx`. Loop 1: Trial One at 104.1 s, fail card 134.9 s, retry, dev clear, win card 144.5 s, hub, Trial Two, win card, hub, no console errors. Loop 2: Trial One at 104.6 s, fail card 135.1 s, retry, dev clear, win card 144.5 s, hub, Trial Two, win card, hub, no console errors. Loop 2 also logs a clean arrival fade: `[ARR16] start=631.829 dur=0.55` and `end=632.376 elapsed=0.547`.
- Publish: File > Publish > Update existing experience > MERIDIAN > Overwrite > Grant Permissions and Publish > Manage audience showed "MERIDIAN is ready to test!". A fresh live join still shows the old build (see item 1).
- Screenshots: `v16_*` in `C:\Users\dwijj\Pictures\RobloxPlaytestScreens`.
