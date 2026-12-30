# Round 27: BUILD 26 live, desktop after-loop stall bisect, the fifth clear card, BUILD 27

## 1. Publish route in Studio 0.751.0.7511608

File > Publish As is gone from the menus, the ribbon and the MCP tools. The
route that works is the ribbon custom tab:

1. Right click the ribbon, or open the "More tabs" list at the right end of the
   tab row, and add a new tab.
2. Give the new tab a name (it starts as "Untitled"; type a name and press
   Enter). A fresh custom tab shows "+ Add tools".
3. Search "publish". The list has Publish, Publish As, Publish as Plugin,
   Publish to Package and Publish to Roblox with Notes.
4. Tick Publish and Publish As, close the dialog, open the new tab and press
   the Publish As button.
5. Choose the MERIDIAN experience card, choose the Overwrite row, press
   Overwrite, then Grant Permissions and Publish, then Done on the Manage
   audience dialog.

With that route BUILD 26 went live on place 72188282576032 during the round.
A live join read the stamp BUILD 26 at the bottom right (1280x901 still
`v26_live_1280x901.png`, also 1920x1080 `v26_live_1920x1080.png`). BUILD 27
was published with the same route at the end of the round.

No API key or cookie was found on the machine, in the repo env files or in the
MCP server config, and none was created.

## 2. Desktop after-loop stall: bisect

All numbers are desktop Play, client viewport 1274x628, host quiet (OneDrive
process 2644 suspended, Lenovo Vantage not running). A RenderStepped monitor
in the client records 12 s samples. Loop = fail Trial One, RETRY, clear Trial
One, hub, clear Trial Two, hub. Samples are taken 15 s or more after the hub
opens.

Run 1 (first bisect, same build, same loop): no stall at all. Fresh hub 725
frames, avg 16.66 ms, p95 18.10 ms, 0 over. Hub after the loop: base 725
frames p95 17.99 ms, 0 over; every toggle stayed clean. The stall is
intermittent and did not show in run 1.

Run 2 (same script, refreshed viewport, Properties and Asset Manager docks
closed): the stall was there.

| Sample | Frames | Avg | p95 | p99 | Worst | Over 33.3 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Fresh hub | 726 | 16.64 ms | 17.77 ms | 18.19 ms | 24.62 ms | 0 |
| After loop, base | 694 | 17.39 ms | 33.18 ms | 39.44 ms | 42.16 ms | 32 |
| (a) every ScreenGui disabled (8) | 705 | 17.14 ms | 33.25 ms | 35.48 ms | 36.20 ms | 34 |
| Base again | 663 | 18.23 ms | 34.84 ms | 38.55 ms | 39.72 ms | 42 |
| (b) every SurfaceGui disabled (44) | 701 | 17.24 ms | 33.55 ms | 36.67 ms | 37.62 ms | 37 |
| (c) post effects off (5 objects, Atmosphere density 0) | 727 | 16.64 ms | 18.07 ms | 18.57 ms | 22.89 ms | 0 |
| (d) camera moved to empty sky | 661 | 18.31 ms | 37.39 ms | 40.32 ms | 41.52 ms | 102 |
| (e) every light disabled (21) | 688 | 17.55 ms | 33.61 ms | 35.32 ms | 38.42 ms | 38 |
| Base again | 695 | 17.38 ms | 34.18 ms | 36.89 ms | 40.77 ms | 42 |

(a), (b), (e) and even (d), a camera pointed at nothing, all stay over 33 ms:
the cost is not ScreenGuis, not the board and sign SurfaceGuis, not the lights
and not the 3D scene. (c) drops p95 to 18.07 ms with 0 frames over.

Probe on which post effect (same loop, same conditions):

| Sample | Frames | Avg | p95 | p99 | Worst | Over 33.3 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Base | 713 | 16.98 ms | 30.93 ms | 33.58 ms | 36.82 ms | 9 |
| Only MenuDof (DepthOfFieldEffect) disabled | 726 | 16.64 ms | 18.03 ms | 18.40 ms | 18.75 ms | 0 |
| Only MenuGrade (ColorCorrectionEffect) disabled | 650 | 18.62 ms | 37.66 ms | 41.72 ms | 45.33 ms | 107 |
| Only MenuBloom disabled | 598 | 20.18 ms | 61.24 ms | 78.73 ms | 88.71 ms | 58 |
| Only MenuAtmosphere density 0 | 583 | 20.84 ms | 65.67 ms | 79.15 ms | 86.04 ms | 64 |
| All three menu post effects disabled | 724 | 16.66 ms | 17.88 ms | 18.42 ms | 25.77 ms | 0 |
| All three back on | 523 | 23.24 ms | 72.39 ms | 86.35 ms | 96.01 ms | 80 |

The hub camera holds a DepthOfFieldEffect (`MenuDof`) on desktop. With that
one effect off, or all menu post effects off, the hub after the loop reads
p95 18.0 ms; switched back on in the same session it fell to p95 72 ms. The
fresh hub with the same effect on reads p95 17.8 ms. The listing of Lighting
after one loop is TrialHurtDesat (disabled), MenuSky, MenuAtmosphere,
MenuGrade, MenuBloom, MenuDof: no extra menu effect is created per loop, so
the pass itself becomes the tipping cost only in the after-loop state. The
MicroProfiler was not driven to Flamegraphs this round: the flamegraph menu
still cannot be reached by the keyboard harness or the MCP bridge, so the
bisect above is the evidence.

### Fix made

`TrialController.dismiss` now destroys the trial effect set (`fx`) with the
trial. Its `TrialHurtDesat` ColorCorrectionEffect was parented to Lighting on
the first trial start and stayed there for the rest of the session, so the
hub came back with one post effect more than it started with (4 post effects
in Lighting after one loop against 3 fresh). It is rebuilt on the next start.

### Result after the fix

Two full loops on Place_r27 (loop a and loop b), host quiet, desktop
1274x628, 12 s sample 15 s or more after the hub reopened:

| Run | Frames | Avg | p95 | p99 | Worst | Over 33.3 ms | Console errors |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Loop a, after loop | 717 | 16.99 ms | 31.53 ms | 33.63 ms | 36.16 ms | 9 | 0 |
| Loop b, after loop | 716 | 17.04 ms | 31.75 ms | 34.37 ms | 38.01 ms | 18 | 0 |

p95 is under 33 ms in both loops, but 9 and 18 frames still pass 33.3 ms, so
the 0 over target is not met. The DepthOfFieldEffect pass named by the bisect
is still on in the hub, because removing it changes the look (soft far
skyline and near pages). That is the open item.

## 3. Content step: the fifth clear card

Weakest beat after THE WATCHERS NOTICE: clear 5 and later had no aftermath
stage at all (`Aftermath.stage` returned nil), so the sequence round 19 and
round 20 built stopped at clear 4 and the fifth clear fell back to the plain
clear card. `docs/design/reward-aftermath.md` already named the shape for it.

Built now, following that doc:

- `Aftermath.FifthClear = 5`, `Aftermath.CloseMarks = 25`.
- `Aftermath.stage(5)` returns "close" for any mark state; clear 6 and later
  return nil again. `Aftermath.gainFor("close")` is 25.
- Server: at clear, stage "close" pays `Progress.applyFavor(progress, 25)` at
  once (flat Marks, no new state), and sends `aftermathPlain = true` in the
  snapshot when the saved `patronCarried` count is 0.
- Card: THE LINE CLOSES THE COUNT, THE TALLYMAN OF THE LOWER LEDGER. Voice
  line "PATRON: The book is closed. 25 Marks to the seat." when a carried
  fall was used, "No fall was carried. The book is closed. 25 Marks to the
  seat." otherwise. The note is the card's gold line, like the notice card:
  "NO CHOICE. THE TALLYMAN CLOSES THE COUNT WITH 25 MARKS." (gold, 11 px).
  One card, no choice, folds on its own after five seconds or on a click.
- Trial One stays 1:30, the manhwa timeline and all balance numbers are
  unchanged.
- Dev hook: `grant` accepts `clearCount` and `patronCarried` so the card can
  be reached in one Studio run.

## Checks, loops, stills

`bash scripts/check.sh` clean: stylua, selene, sourcemap, luau-lsp analyze,
all lune specs (aftermath, text, air, anim, menu, hub, devhook and the rest)
and the dev hook tests. Ceilings unchanged: menu 376 parts / 12 lights / 8
emitters / 11 beams, touch 374 / 12 / 8 / 11, arena 163, train 230.

Two full loops (a, b) on Place_r27 with no console errors. Stills in
`C:\Users\dwijj\Pictures\RobloxPlaytestScreens`: `v27_loopa_*`, `v27_loopb_*`
(desktop hub and card stills), `v27_clear5_*` (the new card), and the live
stills `v27_live_1280x901.png`, `v27_live_1920x1080.png`, `v27_live_natural.png`
(a live join after the publish read the stamp BUILD 27 at 1280x901).

## Weakest thing left

The hub's DepthOfFieldEffect pass after a full loop: p95 is 31.5 and 31.8 ms
but 9 and 18 frames in 12 s still pass 33.3 ms, and the bisect names the DoF
pass, not code or content. Next round: either find the DoF property the
after-loop hub sets differently, or replace the hub's far softness with
something that does not run a per pixel DoF pass, and hold 0 frames over 33.3.
