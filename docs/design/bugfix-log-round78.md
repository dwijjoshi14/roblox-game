# Round 78 bugfix log

After round 77. Place `build/Place_r78.rbxlx`. check.sh exit 0. Caps unchanged.

## 1. Warm brass default
Header titles normal colour changed from pale steel #C9D3E0 to warm brass #C9A45C (201,164,92) in MenuStation and MenuHub. Gold cue stays GoldMark.Ink #FFC857 (255,200,87). Colour distance brass vs gold = sqrt(54^2+36^2+5^2) = 65.
Sampled on stills: gold title modal (225,178,86) (trial still, 93 px within 40 of #FFC857; kiosk still 89 px, modal (225,178,86)). Brass header sampled value not separately isolated this round.

## 2. State stills (568 preset, menu up, mean 36.7 trial / 36.0 kiosk)
Trial still v78_trial.png: ROUTE BOARD header brass, TRIALS header gold (viewed in grid).
Kiosk still v78_kiosk.png: viewed in grid, boards and CONTINUE visible; record title gold not separately isolated. Raw client print lines for these two runs were not captured (poll probe did not print rects this round).

## 3. Publish
Studio list after publish: file Place_r78.rbxlx, MERIDIAN, placeId 72188282576032, persistedToCloud true.
Live stamp crop r78_build_both.png viewed: reads BUILD 77 at both 1280x901 and 1920x1080; claim/trial/kiosk stills also show BUILD 77 at bottom right. The visible stamp label still renders BUILD 77 even though buildStamp lines in MenuUI were set to BUILD 78; the source of the displayed stamp text was not found this round. So BUILD 78 is published but identifies itself as BUILD 77.
