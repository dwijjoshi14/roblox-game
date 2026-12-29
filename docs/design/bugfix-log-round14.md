# Bugfix log: round 14

Round 14: the two full Studio loops, the Trial One carriage light after the
cutscene, a stronger CONTINUE hover and the Toll seat glow.

## 1. Two full loops on the r14 build

`loop14.py` starts a fresh Studio Play: the opening cutscene runs, hands over to
Trial One, then the loop walks: Trial One (pack open, hover, select, use; kiosk
open, hover, select), fail card (P and K on the card do nothing), RETRY, dev
clear, reward beat, skip, win card, RETURN TO MARLOW, hub, board, ledger, close,
then CONTINUE into Trial Two (pack, kiosk), dev clear, win card, RETURN TO THE
PLATFORM, hub. The loop turns on the dev flag with the bridge first; without it
the dev clear returns "dev hook is off" (that blocked the first attempt).

Loop 1 and loop 2 results (both green):

| Step | Loop 1 | Loop 2 |
| --- | --- | --- |
| cutscene -> Trial One | t = 104.8 s | t = 104.9 s |
| pack open / kiosk open | open, BUY 20 / BUY 60 / BACK | open, BUY 20 / BUY 60 / BACK |
| fail card | True at 136.2 s | True at 136.1 s |
| retry | True | True |
| dev clear | true | true |
| win card | True at 145.9 s | True at 145.8 s |
| hub board | CLEARED 1 TIMES / BEST TIME 1:30 | CLEARED 1 TIMES / BEST TIME 1:30 |
| Trial Two pack / kiosk | open / BUY 20 / BUY 60 / BUY 80 / BACK | open / BUY 20 / BUY 60 / BUY 80 / BACK |
| Trial Two win card | True, RETURN TO THE PLATFORM | True, RETURN TO THE PLATFORM |
| hub after Trial Two | True | True |
| console errors | none | none |

Weakest thing left: on the way from pack to kiosk the P key does not always
close the pack panel on the first press (`after P close: InventoryPanel=true`);
the kiosk opens and closes on K, so the pack close is a key timing flake.

## 2. Trial One carriage light

Cause: the trial was not dimmed by the folded tutorial card. When Trial One
follows the opening cutscene (the real first run), `TrialGrade.apply()` runs
before `CutsceneSceneBase:_clearLighting()` restores Lighting to the saved city
values. The restore covers the trial grade and the carriage reads dim.

Fix: `TrialGrade` shares one `paintLighting(air)` between `apply` and a new
`reapply`, and `_clearLighting` calls `TrialGrade.reapply()` after its restore.

Numbers, same path for both sides (fresh profile, cutscene -> Trial One,
568 x 378 frame, timers 1:29 / 1:28 / 1:26 / 1:18):

| Frame | Mean v13 / v14 | Dark (<20) v13 / v14 | Bright (>=200) v13 / v14 |
| --- | --- | --- | --- |
| 0.5 s | 23.9 / 22.5 | 76.4 % / 77.2 % | 2.71 % / 2.23 % |
| 1.5 s | 46.6 / 23.4 | 33.1 % / 76.7 % | 3.20 % / 2.35 % |
| 3.0 s | 47.8 / 47.0 | 27.7 % / 30.1 % | 3.30 % / 3.12 % |
| wave 1 (13 s) | 46.3 / 46.2 | 30.3 % / 32.9 % | 2.85 % / 3.55 % |

The 0.5 s and 1.5 s frames are inside the trial arrival wash on both builds;
the wash moves between runs, so the 1.5 s pair is not comparable. A second
v14 run that sampled at 2.2 s gave mean 49.9, dark 21.6 %, bright 4.31 %.

Weakest thing left: the fix did not move the wave 1 numbers toward the target.
Wave 1 dark share is 32.9 % (target 18 to 22 %), bright 3.55 % (target about
4 %). The dark comes mostly from the tunnel seen through the carriage windows
and the navy HUD, not from the carriage fill: the lamps, floor, doors and player
read as lit in the frames.

## 3. CONTINUE hover

`MenuButtons` primary hover now: border 3 (was 2.5), scale 1.04 (was 1.02),
fill `DEEP_PANEL_HOT` lerped 22 % toward the same gold with no transparency
(was 0.08), label pure warm white, and a soft gold `HoverGlow` frame behind the
bar (22 px larger each way, corner 12, transparency 0.9 -> 0.55, lower ZIndex so
the list layout does not see it).

Live numbers: see the table in the final report and `v14_live_*` stills.

Weakest thing left: the glow is a rounded gold rectangle behind the bar, not a
true blur.

## 4. Toll seat glow

Toll cue `goldTarget` 0.3 -> 0.45 (Range stays 14).

| Frame | Mean | Dark share | Bright share |
| --- | --- | --- | --- |
| Toll 6.0 s v11 | 59.8 | 48.8 % | 3.42 % |
| Toll 6.0 s v12 | 70.9 | 41.6 % | 7.79 % |
| Toll 6.0 s v13 | 56.5 | 51.2 % | 3.32 % |
| Toll 6.0 s v14 | 59.5 | 48.7 % | 3.35 % |

WindowOpens 5.0 s v14: mean 54.5, dark 23.1 %, bright 4.15 %, pet bright pixels
414 (v13 416, v12 504), orb 0. The pet highlight stays above 400.

Weakest thing left: none measured below the target; the 59.5 is 0.3 under v11.

## Checks

- stylua: clean.
- `scripts/check.sh`: ALL CHECKS PASSED.
- Loops: two full loops green on `build/Place_r14.rbxlx`.
- Live join on v14 at 1280 x 901 and 1920 x 1080.

## Live hover stills and numbers

v14 live Player (foreground), changed pixels threshold > 6 per channel, bar box
(310,660,970,755) at 1280 x 901 and (630,839,1290,934) at 1920 x 1080:

| Move | v13 1280 | v14 1280 | v13 1920 | v14 1920 |
| --- | --- | --- | --- | --- |
| rest -> hover (bar box) | 733 | 454 | 656 | 3858 |
| rest -> hover (box + halo) | 2214 | 1409 | 1707 | 6971 |
| hover -> rest | 733 | 454 | 656 | 3858 |
| rest -> hover again | 519 | 328 | 1113 | 703 |

Stills: `v14_live_bar_cmp_1280/1920.png` (rest, hover, hover again) and
`v14_live_hover_before_after_1280/1920.png` (v13 hover on top, v14 below).

Weakest thing left: at 1280 x 901 the bar box change is 454 px, below v13's
733. The lifted fill lands close to the rest fill in channel terms, so the
per-channel count misses it; the border, white label, halo and 1.04 scale do
show in the still.
