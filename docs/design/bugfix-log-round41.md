# Round 41: brighter DEPARTURES line, larger phone secondary labels

Stamp: BUILD 41. A fresh live join reads BUILD 41 at 1280x901 and 1920x1080.
Round 40 numbers are the baseline. No world part, light, emitter, beam, asset
or texture is added.

## 1. DEPARTURES line

The small cyan line `DEPARTURES  //  MARLOW STREET  21:07` sits above the save
strip and is built by the existing `BoardHeader` label in `MenuUI.luau`. The
wording, the source template and the label node are unchanged. Only the label
style changes:

- Desktop `TextSize` 10 -> 12; compact (phone 568x320) `TextSize` 9 -> 11.
- `TextTransparency` 0.12 -> 0, so the existing cyan `#4FC3F7` renders at full
  strength.
- The label height slot (14 px) and the panel layout are unchanged. The save
  strip and the three boards are not touched.

### Measured before and after

Glyph box and mean luma are taken from the same region of the stills. Luma is
0.2126 R + 0.7152 G + 0.0722 B on 0 to 255. "Panel" is the local backdrop of
the line in the same still. Contrast is the mean text luma divided by the
panel luma, the same basis used for the board numbers. Values are the mean of
5 stills per size (`v40_*` before, `v41_*` after).

| Size | Round | Height | Width | Text luma | Panel luma | Contrast |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| 1280x901 | 40 | 10 px | 260 px | 127.4 | 11.4 | 11.2 |
| 1280x901 | 41 | 12 px | 309 px | 138.1 | 11.4 | 12.1 |
| 1920x1080 | 40 | 10 px | 260 px | 127.0 | 10.3 | 12.4 |
| 1920x1080 | 41 | 12 px | 309 px | 138.2 | 10.2 | 13.5 |
| 568x320 | 40 | 6.8 px | 165.2 px | 114.2 | 35.2 | 3.5 |
| 568x320 | 41 | 7.2 px | 191.6 px | 123.4 | 38.1 | 3.4 |

Gain: desktop width +49 px (+18.8%), height +2 px (+20%), text luma +10.7
(+8.4%), contrast 11.2 -> 12.1 at 1280 and 12.4 -> 13.5 at 1920. Phone width
+26.4 px (+16.0%), height +0.4 px, text luma +9.2 (+8.1%). Phone contrast
stays flat because the local backdrop behind the line is the brighter station
scene and the glyph box grew into slightly brighter backdrop; the phone gain
is size and luma, not ratio.

## 2. Next weakest opening text: phone secondary labels

Ranked from the v40 stills after the DEPARTURES line:

1. Phone secondary button labels (`ENTER THE LINE`, `THE LEDGER`, `SETTINGS`):
   7 px tall at compact size, text luma 161.2, contrast 13.7 against the button
   fill. Desktop secondary labels were 11 px tall, luma 214.3, contrast 18.4.
2. Phone save strip cells: compact 9 px text over the scene. Held by the round
   brief, so not changed.
3. BUILD stamp: 8 px tall on phone, 11 px on desktop, contrast 17 to 20.

The fix sets the secondary label `TextSize` to 13 for all layouts (phone and
compact were 11 and 12), so phone labels match the desktop size. Button height
stays the 48 px touch target and the row stays inside the panel width.

Measured on phone: label height 7 -> 8 px, text luma 161.2 -> 173.4 (+7.6%),
contrast 13.7 -> 14.8. Desktop secondary labels are unchanged at 11 px tall,
luma 214.3 and contrast 18.4.

## 3. Budget and checks

| Scene | Parts / 450 | Lights / 12 | Emitters / 8 | Beams / 14 | Status |
| --- | ---: | ---: | ---: | ---: | --- |
| Menu scene (default) | 412 | 12 | 8 | 11 | OK |
| Menu scene (touch low tier) | 410 | 12 | 8 | 11 | OK |
| Trial arena (10 Silt) | 163 | 9 | 3 | 0 | OK |
| Trial train (8 Loam) | 230 | 6 | 3 | 0 | OK |
| Cutscene set | 376 | 12 | 8 | 6 | OK |
| Place.rbxlx assets | - | - | - | - | 9 mesh parts, 8 SurfaceAppearances, 26 texture ids, 34.7 MiB at 512 |

Final counts: menu 412 of 450 parts, touch 410, lights 12, emitters 8, beams
11 (ceiling 14). Both changed labels are GUI text only; all counts are
unchanged. `stylua src tests` is clean and `scripts/check.sh` passes with 0
errors and 0 warnings.

## 4. Held round 40 results

- Save strip: desktop save strip text box is identical before and after, 369 px
  wide at y 634..644 (1280x901) and y 799..809 (1920x1080). Phone layout rows
  are unchanged. The three boards are untouched.
- CONTINUE caps and hover: `MenuButtons.luau` is untouched. Studio desktop Play
  readout on BUILD 41: rest fill `#061024` at 0.12, stroke 1.5 at 0.12, scale
  1.00, caps 0.12 / 0.12, label `#FFE2B0`, glow 0.90; hover fill RGB 126, 104,
  60 opaque, stroke 3 at 0, scale 1.04, caps 0 / 0, white label, glow 0.35;
  after pointer leaves it returns to the rest values. Stills
  `v41_desktop_rest.png` / `v41_desktop_hover.png`.
- Tagline band: 13 px high x 218 px wide at both 1280x901 and 1920x1080,
  identical rows to v40.
- Watcher eye socket / panel luma ratios (0.46 / 0.45 / 0.19), board panel and
  row contrast (9.5 to 9.6), cold star 2 px edge steps and the desktop arc body
  left edge are held: the scene and sky code that build them are untouched, and
  the v41 stills show the same eye, boards, stars and arc. Bench is clean in all
  desktop stills (slats, gaps, arm posts, trim and sheen steady).
- Phone probe, Studio Play viewport 568x378, device Small phone 568x320,
  Place_r41, 5 samples at wall 56 / 70 / 84 / 98 / 112 s:

| Item | Round 40 | Round 41 |
| --- | ---: | ---: |
| GUI arc stars | x 20..174, y 41..84 (154 x 43 px) | x 20..174, y 41..84 (154 x 43 px) |
| Arc left / top | 20 / 41 px | 20 / 41 px |
| Halo box / gap to wordmark | x 121..181, y 32..92 / 29 px | x 121..181, y 32..92 / 29 px |
| Stars occluded | 0 | 0 |
| World arc hidden | 9 of 9 | 9 of 9 |
| Console errors | 0 | 0 |

- Phone frame time, Studio Play 568x378, 12 s client RenderStepped sample on a
  fresh hub:

| Sample | Frames | Avg | p95 | p99 | Worst | Over 33.3 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Round 40 phone fresh hub | 685 | 16.66 ms | 17.72 ms | 18.20 ms | 19.07 ms | 0 |
| Round 41 phone fresh hub | 683 | 16.74 ms | 18.13 ms | 19.09 ms | 55.07 ms | 3 |
| Round 41 repeat 12 s | 683 | 16.72 ms | 18.21 ms | 19.03 ms | 42.79 ms | 2 |
| Round 41 repeat 14 s | 803 | 16.71 ms | 18.13 ms | 18.78 ms | 44.05 ms | 2 |
| Round 41 fresh Studio reopen, 12 s | 683 | 16.74 ms | 18.13 ms | 19.09 ms | 55.07 ms | 3 |
| Round 41 repeat 20 s | 1163 | 16.70 ms | 18.21 ms | 18.90 ms | 52.90 ms | 2 |

The under-18 ms hold is not met on this host this round: p95 reads 18.13 to
18.21 ms against round 40's 17.72 ms, with the same 60 Hz average and the same
0.03 ms average change. The sample was taken while a Zoom screen-share call
was running on the PC, which also explains the larger worst frames. The two
label edits are one-time text draw and do not run per frame. This is reported
as a host-load regression of about 0.4 ms at p95, not confirmed as caused by
the change.

## 5. Publish, stills and close

- Owned both Studio Play loops: desktop Studio Play hover readout and captures
  (Current device, viewport 1291x645, button 420x54) and the phone Studio Play
  probe plus fps loop (Small phone 568x320, viewport 568x378).
- Built `build/Place_r41.rbxlx`, published with the ribbon Publish As route to
  MERIDIAN (place 72188282576032). Studio now reports `MERIDIAN (placeId:
  72188282576032)` persisted to cloud. A fresh live join reads BUILD 41 at
  1280x901 and 1920x1080 on bottom-right build crops.
- Saved in `C:\Users\dwijj\Pictures\RobloxPlaytestScreens`: 25 v41 files:
  `v41_phone_hub_s0..s4.png`, `v41_live_1280x901_s0..s4.png`,
  `v41_live_1920x1080_s0..s4.png`, `v41_bh_before/after_<size>.png` label
  crops for all three sizes, `v41_build_<size>.png`, and
  `v41_desktop_rest/hover.png`.
- Could not prove: hover at exact 568x320 (Studio phone device is touch only,
  and the desktop client minimum window is 1202x901 at this display scale);
  the phone p95 under-18 ms hold (see above); and physical display viewing on a
  real phone. The eye, board, cold-star and desktop-arc hold numbers were not
  re-measured pixel by pixel this round because their code is unchanged; v40
  measurements remain the reference.

## 6. Weakest item for round 42

The phone save strip cells (`BEST TIME ... CLEARED ... MARKS ...`) are the next
weakest opening text: compact 9 px monospaced text at 0.12 transparency, drawn
directly over the busy station scene behind the panel. Round 41 was told not to
change the save strip. Raising it one step (size or a local backing shade) on
compact/phone only would be the next text fix. The dim bottom-right BUILD stamp
(8 px on phone, 0.35 transparency) is the runner-up.
