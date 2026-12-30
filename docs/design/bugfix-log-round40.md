# Round 40: matched gold end caps on CONTINUE, singular clear text

Stamp: BUILD 40. A fresh live join reads BUILD 40 at 1280x901 and 1920x1080.
Round 39 numbers are the baseline. No world part, light, emitter, beam, asset
or texture is added.

## 1. CONTINUE button accent

Round 39 left one gold bar on the inside left edge of CONTINUE. It started
flush at the border and merged with it, so it looked like a stray dash.

Round 40 replaces the single bar with two matched pill end caps in
`MenuButtons.luau`. `AccentCapLeft` and `AccentCapRight` are GUI frames on the
primary button, each 4 x 24 px at base size, inset 7 px from its own edge,
with a full pill `UICorner`. They use the existing Star Gold `#FFC857` family.
Rest uses 0.12 transparency; hover uses 0. The old 4 px label shift on hover
is removed, so the centred label keeps its exact letter shape and size at
both states and both caps stay symmetric.

### Measured bar size and inset from stills

| Size | Round 39: single left bar | Round 40: matched pair |
| --- | --- | --- |
| 1280x901 | 7 px wide (bar merged with 2 px border), 41 px tall, 0 px inset from outer left edge | left cap 6 x 36 px, right cap 6 x 36 px, 13 px from each outer edge (11 px clear gap after the 2 px border) |
| 1920x1080 | 7 px wide, 40 px tall, 0 px inset from outer left edge | left cap 6 x 36 px, right cap 6 x 36 px, 13 px from each outer edge (11 px clear gap after the 2 px border) |
| 568x320 | 5 px wide, 24 px tall, 0 px inset from outer left edge | left cap 4 x 24 px, right cap 4 x 24 px, 9 px from each outer edge (7 px clear gap after the 1 px border) |

Before and after button crops are saved for all three sizes as
`v40_btn_before_<size>.png` and `v40_btn_after_<size>.png` in
`C:\Users\dwijj\Pictures\RobloxPlaytestScreens`.

### Rest and hover

The hover state is unchanged in kind and is clearly different from rest:

| State | Fill | Border | Scale | Caps | Label |
| --- | --- | --- | --- | --- | --- |
| Rest (Studio Play readout) | `#061024` at 0.12 | 1.5 px gold | 1.00 | 0.12 transparency | `#FFE2B0` |
| Hover (Studio Play readout) | RGB 126, 104, 60 opaque | 3 px gold | 1.04 | 0 transparency | white, halo at 0.35 |

The readout was taken in Studio Play on the primary button: rest returned
background `0.0235, 0.0627, 0.1412` at 0.12, stroke 1.50, scale 1.00; hover
returned `0.4922, 0.4091, 0.2372` at 0, stroke 3.00, scale 1.04. Saved stills:
`v40_hover_compact_rest.png` / `v40_hover_compact_hover.png` (Studio desktop
Play, compact layout viewport 634x348, button height 46 px, same compact size
as the phone) and `v40_hover_noncompact_rest.png` /
`v40_hover_noncompact_hover.png` (viewport 1291x645, button height 54 px).
The hover stills include the Studio cursor crosshair across the middle; the
warm opaque fill and brighter thicker border are still clear against the dark
navy rest fill.

## 2. Next weak opening item: singular clear text

The v39 save strip and Record board read `CLEARED 1 TIMES`. Round 40 adds
`ClearedOne = "CLEARED 1 TIME"` in `TextData.luau` and selects it in
`HubLogic.boardRows` when a clear count is 1 for Trial One or Trial Two. Counts
of 2 or more keep `CLEARED {count} TIMES`. The two singular expectations in
`tests/hub.spec.luau` are updated. The v40 stills show `CLEARED 1 TIME` on the
save strip and the Record board.

## 3. Budget and checks

| Scene | Parts / 450 | Lights / 12 | Emitters / 8 | Beams / 14 | Status |
| --- | ---: | ---: | ---: | ---: | --- |
| Menu scene (default) | 412 | 12 | 8 | 11 | OK |
| Menu scene (touch low tier) | 410 | 12 | 8 | 11 | OK |
| Trial arena (10 Silt) | 163 | 9 | 3 | 0 | OK |
| Trial train (8 Loam) | 230 | 6 | 3 | 0 | OK |
| Cutscene set | 376 | 12 | 8 | 6 | OK |
| Place.rbxlx assets | - | - | - | - | 9 mesh parts, 8 SurfaceAppearances, 26 texture ids, 34.7 MiB at 512 |

Round 39 baseline: menu 412, touch 410, lights 12, emitters 8, beams 11. The
two caps are GUI frames only; all counts are unchanged. `stylua` is clean and
`scripts/check.sh` passes with 0 errors and 0 warnings.

## 4. Held round 39 results

Watcher eye: v40 s0 socket / panel luma ratios are 0.46 at 1280x901, 0.45 at
1920x1080 and 0.19 at 568x320 (round 39: 0.44, 0.49, 0.19); socket luma
11.1 / 12.6 / 17.5 against panel 24.0 / 28.0 / 89.7. The eye code is untouched.

Boards: panel luma 14.1 on both boards. Re-measured row mean lumas and
contrast: 1280 Route 136, 139, 132 (avg 135.8; 9.6), Trials 142, 138, 123
(avg 134.4; 9.5); 1920 Route 134, 140, 131 (avg 134.9; 9.6), Trials 141,
137, 123 (avg 133.9; 9.5). Header heights are 16 / 15 px at 1280x901 and
19 / 18 px at 1920x1080; row heights are 10 to 13 px and 12 to 16 px, matching
round 39.

Tagline text band stays 13 px high and 218 px wide at both desktop sizes.

Cold star max 2 px steps from v40 stills: 24.6 (1920 S4), 17.5 (1920 S3),
29.4 (1280 S4), 59.8 (568 S4), 46.4 (568 S3); all fall monotonically with no
hard edge or ring. Gold star halo stays the one warm point.

Phone Studio Play probe, 568x378 viewport, Place_r40, 5 samples: GUI arc stars
x 20..174 (154 px wide), y 41..84 (43 px tall), left 20, top 41; halo
x 121..181, y 32..92, gap 29 px; 0 occluded of 35 star ray checks; 0 console
errors; world arc hidden 9 of 9. Phone fps, 12 s client sample:

| Sample | Frames | Avg | p95 | p99 | Worst | Over 33.3 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Round 39 phone 568x320 fresh hub | 685 | 16.66 ms | 17.80 ms | 18.56 ms | 22.26 ms | 0 |
| Round 40 phone 568x320 fresh hub | 685 | 16.66 ms | 17.72 ms | 18.20 ms | 19.07 ms | 0 |

Desktop arc bright body left edge is 33 to 37 px at 1280x901 and 238 to
241 px at 1920x1080; with the soft rim the outer left stays above 20 px. The
bench scene is untouched; v40 desktop stills show steady slats, gaps, arm
posts, trim and sheen.

## 5. Publish, stills and close

- Owned both Studio Play loops: desktop Studio Play (hover readout and
  captures) and the Studio Play phone probe plus 12 s fps loop.
- Published from `Place_r40.rbxlx` with the ribbon Publish As route to
  MERIDIAN (existing place). A fresh live join reads BUILD 40 at 1280x901
  and 1920x1080, checked on bottom-right build crops.
- Saved in `C:\Users\dwijj\Pictures\RobloxPlaytestScreens`: 15 full stills
  `v40_phone_hub_s0..s4.png`, `v40_live_1280x901_s0..s4.png`,
  `v40_live_1920x1080_s0..s4.png`; six before/after button crops; four hover
  proof stills. 25 v40 files in total.
- Could not prove: hover at the exact 568x320 size and in the live player
  still. Studio's 568x320 device is touch only, so it has no hover state
  (mouse location reads -1, -21), and the desktop Roblox client refuses a
  client smaller than 1202x901 at the PC display scale. Hover was read and
  captured in Studio desktop Play in both compact and noncompact layouts, with
  the compact button at the same 46 px height as phone. The live client's
  hover readout under screenshot automation also returned no hover, so the
  saved hover stills are from Studio Play. Real-device phone portrait framing
  and physical display viewing are still unproven.

## 6. Weakest item for round 41

The small cyan line `DEPARTURES // MARLOW STREET 21:07` just above the save
strip is the weakest remaining opening text. It is dimmer and smaller than the
tagline that round 39 lifted. Round 41 can raise its size or contrast a step
inside the existing GUI labels only, holding the save strip and boards.
