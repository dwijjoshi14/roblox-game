# Round 83 bugfix log (BUILD 83)

After round 82. Place `build/Place_r83.rbxlx`. check.sh exit 0.

## Budget conflict found: Trial One is the 'trial train', not the 'trial arena'
Trial One mouths live in `src/server/TrialTrain.luau`. The free budget in the brief (parts 167 -> 170, lights 10 -> 12) belongs to the set the perf audit calls `trial arena` (TrialSet, 167 parts, 10 lights). `TrialTrain` is already at its cap: static 102 parts / 6 lights, full wave with 8 Loam 230 parts; perf/trial caps are 230 parts, 12 lights, and the trial spec pins static 102 parts and 6 lights.
Adding the three mouths and two vent lights to TrialTrain gave: trial train static 105 parts, 8 lights; full wave 233 parts -> 3 spec failures: 'train static parts are 102', 'train lights are 6', 'train full wave (8 Loam) is 230 parts under the 240 part cap'.
So the additions were reverted to keep the build clean. No parts, lights or colours changed this round beyond the stamp (BuildInfo Number = 83).

## Stills
No new arena still: Trial One is as in v82_arena_t1_568.png (FrontDoor cold blue reads; VentLeft, VentRight, RearDoor dark). Second still with enemies leaving a vent not taken.

## Counts
Arena 167/170 parts, 10/12 lights. Trial train 230/230 parts (cap), 6/12 lights. Phone p95 not re-run (round 60: 17.87 ms).

## Publish proof
Place_r83.rbxlx, persistedToCloud true, placeId 72188282576032. Join captured both sizes; v83_stamp_both_sizes.png saved.

## Needed to finish Trial One
Either allow a swap in TrialTrain (e.g. replace a non-essential trim part per mouth) or confirm that the 3 parts / 2 lights budget applies to TrialSet and that the Trial One mouths should go there.
