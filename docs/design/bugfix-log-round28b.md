# Round 28b: far look settled, after-loop swing measured, clear card voice

## a. The far look: one more try, then settled

Build 28 left the hub far read on fog 52/360 with no blur pass. Round 28b
tried one more cheap change to hold a softer far read: FogStart 44, FogEnd
300 and a stronger far colour (30, 52, 96) on desktop, on the existing
AirRule night grade, no new pass.

Desktop after-loop sample (1274x628, 12 s, 15 s or more after a full loop,
host quiet, Place_r28 with the 44/300 fog and colour):

| Run | Frames | Avg | p95 | p99 | Worst | Over 33.3 ms | Console errors |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Loop a, after loop | 710 | 17.17 ms | 29.29 ms | 30.95 ms | 32.13 ms | 0 | none |

Bar for keeping it: deskop after loop p95 under 22 ms and 0 frames over
33.3 ms on two loops. Not met on the first loop (p95 29.29 ms), and the hub
still did not read soft (far windows stay crisp). So the change was dropped
and the fog stays 52/360 on the AirRule colour.

Decision, recorded so it is not re-opened every round: the soft far look of
the old DepthOfFieldEffect is traded for frame time. Every soft pass tried
(DoF, BlurEffect Size 3 and 4, MenuBloom Size 44, haze, closer fog, stronger
fog colour) either broke the frame target after a loop or did not soften the
far city. The hub keeps fog 52/360 only.

Phone size: v28_phone_hub and v28_phone_clear are the kept build at the
"Small phone 568x320" device (Play viewport read 568 x 378, capture 587 x 411).

## b. The after-loop swing

Three after-loop samples in a row, same Play session, host quiet (OneDrive
process 2644 suspended, no Lenovo Vantage addins), Place_r28 build 28, desktop
1274x628, 12 s each, 5 s apart, starting 15 s after the hub reopened:

| Sample | Frames | Avg | p95 | p99 | Worst | Over 33.3 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Fresh hub, before the loop | 724 | 16.66 ms | 18.13 ms | 19.06 ms | 31.34 ms | 0 |
| After loop, sample 1 | 717 | 16.83 ms | 18.27 ms | 20.20 ms | 37.16 ms | 7 |
| After loop, sample 2 | 721 | 16.76 ms | 18.16 ms | 19.55 ms | 43.00 ms | 5 |
| After loop, sample 3 | 720 | 16.78 ms | 18.14 ms | 19.40 ms | 43.99 ms | 7 |

Lighting after the loop: MenuSky, MenuAtmosphere, MenuGrade on, MenuBloom on.
No console errors.

What this says: in one session the three samples do not swing (p95 18.14 to
18.27 ms). The 5 to 7 frames over 33.3 ms are isolated Studio hitches (worst
37 to 44 ms), not a different frame-time level. The swing seen across rounds
(p95 about 18 ms on some sessions, about 28 ms on others) is session to
session variation in Studio Play, not a change inside the hub. Floor and
ceiling are recorded in performance-budget.md.

## c. Content step: the Trial One clear card

Weakest card after the Keeper Brass Flare card: the Trial One TRIAL CLEARED
win card. Its only story line was a plain instruction ("Next stop: Pier
Nine. Keep your ticket.") with no speaker, and its footer was soft grey, so
it was the last card without a voice and without the gold accent.

Built now:

- `TextData.Trial.Clear.Line = "KEEPER: Ticket kept. Pier Nine is your next
  stop."` (49 characters; the Keeper speaks, like the Patron and Keeper lines
  on the other cards).
- The footer line under the Patron choices (`Clear.NextSealed`) now shows in
  gold, the same gold accent as the notice and close cards.
- Copy rules kept: under 72 characters, no hyphens, no exclamation marks, no
  emoji. Trial One stays 1:30, the manhwa timeline and all balance numbers
  are unchanged.

## Checks, loops, stills

- `stylua src tests` then `bash scripts/check.sh`: ALL CHECKS PASSED.
- Ceilings kept: menu 376 parts / 12 lights / 8 emitters / 11 beams, touch
  374 / 12 / 8 / 11, arena 163, train 230.
- Loops on the final build (fog 52/360, Keeper clear line, gold footer):
  loop a ran the cutscene, Trial One, fail card at 129.5 s, retry, clear and
  the win card (stilled: "KEEPER: Ticket kept. Pier Nine is your next stop."
  with the gold footer "The Long Platform waits behind the door."). The run
  stopped on a capture bridge error after that, so loop a has no after-loop
  sample of its own.
- Loop b (quick loop) on the final build: fresh hub 726 frames, avg 16.64 ms,
  p95 17.75 ms, max 18.51 ms, 0 over; after loop 709 frames, avg 17.04 ms,
  p95 31.68 ms, p99 34.11 ms, worst 39.44 ms, 9 over 33.3 ms. Lighting after
  the loop: MenuSky, MenuAtmosphere, MenuGrade, MenuBloom. No console errors.
  That after-loop number is above the recorded ceiling (28.2 ms) and is
  reported as measured.
- New checks in `tests/aftermath.spec.luau`: the Trial One clear line starts
  with KEEPER and is 72 characters or less, and the clear footer is the gold
  line `modalText(def.Clear.NextSealed, 0, 14, GOLD, 9)`.
- 568x320 stills on the final build: `v28b_phone_hub.png`, `v28b_phone_clear.png`
  (device "Small phone 568x320", Play viewport read 568 x 378, capture 587 x
  411), plus `v28b_win_card.png`.

## Weakest thing left

BUILD 28b is not published yet; the live place reads BUILD 28. The desktop after-loop number on the final quick loop read p95 31.68 ms, above the recorded ceiling, so the session-to-session swing is still open.
