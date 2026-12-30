# Round 42: brighter phone save strip, larger phone BUILD stamp

Stamp: BUILD 42. A fresh live join reads BUILD 42 at 1280x901 and 1920x1080.
Round 41 numbers are the baseline. No world part, light, emitter, beam, asset
or texture is added.

## 1. Phone save strip

The save strip is the three existing `SaveCell` labels in `MenuUI.luau`. The
compact (phone 568x320) cells used `TextSize` 9 at transparency 0.12. Round 42
sets the compact cells to `TextSize` 11 and `TextTransparency` 0. The desktop
cells stay at `TextSize` 12 and transparency 0.12. Cell order, cell count,
wording, the 18 px row height, the centered row and its dots are unchanged.

Runtime readout on the phone device (Studio Play, viewport 568x378):

| Cell | Text | TextSize | Transparency | Box |
| --- | --- | ---: | ---: | --- |
| SaveCell1 | `BEST TIME  1:30` | 11 | 0.00 | x 168..246, y 226..244 |
| SaveCell2 | `CLEARED 1 TIME` | 11 | 0.00 | x 261..333, y 226..244 |
| SaveCell3 | `MARKS  780` | 11 | 0.00 | x 348..400, y 226..244 |

### Measured before and after at 568x320

Glyph box and mean luma come from the same region of the 5 stills per round
(`v41_phone_hub_s0..s4` before, `v42_phone_hub_s0..s4` after). Luma is
0.2126 R + 0.7152 G + 0.0722 B on 0 to 255. The local panel is the fixed band
above and below the strip over x 175..413 (y 254..257 and y 270..273), with
text pixels excluded, identical before and after. Contrast is mean text luma
divided by mean panel luma.

| Round | Height | Width | Text luma | Panel luma | Contrast |
| --- | ---: | ---: | ---: | ---: | ---: |
| 41 (9 px, 0.12) | 5.8 px | 203.0 px | 154.8 | 27.2 | 5.69 |
| 42 (11 px, 0) | 7.4 px | 238.8 px | 171.9 | 27.1 | 6.33 |

Gain: height +1.6 px (+28%), width +35.8 px (+17.6%), text luma +17.1
(+11.0%), contrast +0.64 (+11.2%). The strip is drawn over the scene, so the
backdrop is not a solid panel; the fixed band keeps the comparison fair.

### Desktop save strip unchanged

Neutral-bright text box of the strip on the 5 live stills per size:

| Size | Round 41 | Round 42 |
| --- | --- | --- |
| 1280x901 | x 456..824, y 634..644, 369 x 11 px | x 456..824, y 634..644, 369 x 11 px |
| 1920x1080 | x 776..1144, y 799..809, 369 x 11 px | x 776..1144, y 799..809, 369 x 11 px |

The desktop save strip box is identical, 369 px wide at the same y.

## 2. Runner up: phone BUILD stamp

The bottom-right `BuildStamp` was 8 px tall on the phone at transparency 0.35.
Round 42 sets compact (phone) to `TextSize` 14 and `TextTransparency` 0.2. The
desktop stamp stays at `TextSize` 12 and transparency 0.35. The text reads
BUILD 42.

| Round | Height | Width | Text luma | Panel luma | Contrast |
| --- | ---: | ---: | ---: | ---: | ---: |
| 41 (12 px, 0.35) | 8.0 px | 44.0 px | 128.5 | 7.0 | 18.3 |
| 42 (14 px, 0.20) | 9.0 px | 54.0 px | 147.6 | 7.7 | 19.1 |

Gain: height +1 px, width +10 px, text luma +19.1 (+14.9%), contrast
18.3 -> 19.1. Runtime readout on the phone: `STAMP text BUILD 42 size 14
trans 0.20 box 432.0 350.0 552.0 368.0`. Both items fit in the same pass, so
nothing is left for round 43 from this pair.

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

## 4. Clean phone fps re-measure

PC state during the five runs: no Zoom call, no screen share and no meeting
window. Chrome was open and idle (15 processes, foreground tab "Chat — Muse"),
Microsoft Teams was in the background, and Studio was open on `Place_r42`.
Each run is `fps42.py 12`: Studio Play on the Small phone 568x320 device,
viewport 568x378, fresh hub granted by the dev bridge, one 12 s client
RenderStepped sample.

| Run | Frames | Avg | p95 | p99 | Worst | Over 33.3 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 685 | 16.67 ms | 17.77 ms | 18.30 ms | 18.77 ms | 0 |
| 2 | 686 | 16.67 ms | 18.09 ms | 18.60 ms | 20.35 ms | 0 |
| 3 | 685 | 16.67 ms | 17.70 ms | 18.06 ms | 18.82 ms | 0 |
| 4 | 685 | 16.67 ms | 18.08 ms | 18.59 ms | 19.15 ms | 0 |
| 5 | 685 | 16.67 ms | 17.77 ms | 18.25 ms | 18.56 ms | 0 |

Median p95 is 17.77 ms; 3 of 5 runs are under 18 ms and 2 read 18.08 and
18.09 ms, 0.08 to 0.09 ms over. Average is 16.67 ms and no frame is over
33.3 ms in any run. Round 40 read 17.72 ms and round 41 read 18.13 to 18.21
ms while the screen share ran. The clean runs return to the round 40 level
(median 17.77 against 17.72 ms, +0.05 ms), so the GUI text pass did not cause
the round 41 rise. The target sits on the 18 ms line on this host: the median
passes, single runs can read just over. This is host timing noise of about
+/-0.2 ms, not a text cost. Verdict: no regression from the round 42 text;
the under-18 ms target is met on median, not on every single run.

## 5. Held round 41 results

- DEPARTURES label re-measured on the v42 live stills: 12 px high x 309 px
  wide at 1280x901 with text luma 138.1, panel 11.4, contrast 12.1; 12 x 309 at
  1920x1080 with text luma 138.2, panel 10.2, contrast 13.5. Same as round 41.
- Secondary button labels stay 13 px (code unchanged from round 41).
- Tagline band: 13 px high x 218 px wide at both desktop sizes (rows 188..200
  x 530..747 at 1280x901; rows 234..246 x 851..1068 at 1920x1080).
- CONTINUE caps and hover: `MenuButtons.luau` is untouched. Studio desktop
  Play readout on BUILD 42: rest fill `#061024` at 0.12, stroke 1.5 at 0.12,
  scale 1.00, caps 0.12 / 0.12, label `#FFE2B0`, glow 0.90; hover fill RGB
  126, 104, 60 opaque, stroke 3 at 0, scale 1.04, caps 0 / 0, white label,
  glow 0.35; after pointer leave it returns to rest. Captures
  `v42_desktop_rest.png` / `v42_desktop_hover.png`.
- Phone probe, Studio Play viewport 568x378, device Small phone 568x320,
  Place_r42, 5 samples at wall 56 / 70 / 84 / 98 / 112 s:

| Item | Round 41 | Round 42 |
| --- | ---: | ---: |
| GUI arc stars | x 20..174, y 41..84 (154 x 43 px) | x 20..174, y 41..84 (154 x 43 px) |
| Arc left / top | 20 / 41 px | 20 / 41 px |
| Halo box / gap to wordmark | x 121..181, y 32..92 / 29 px | x 121..181, y 32..92 / 29 px |
| Stars occluded | 0 | 0 |
| World arc hidden | 9 of 9 | 9 of 9 |
| Console errors | 0 | 0 |

- Watcher eye socket ratios 0.46 / 0.45 / 0.19, board contrast 9.5 to 9.6,
  cold star 2 px edge steps and the desktop arc body left edge (at least
  20 px at 1280x901) are held: the scene, sky and board code is untouched and
  the v42 live stills show the same eye, three boards, star arc and bench.
  Bench is clean in all desktop stills (slats, gaps, arm posts, trim and
  sheen steady).

## 6. Publish, stills and close

- Owned both Studio Play loops: desktop Studio Play hover readout and captures
  (viewport 1291x645, button 420x54) and the phone Studio Play probe plus five
  clean 12 s fps runs (Small phone 568x320, viewport 568x378).
- Built `build/Place_r42.rbxlx`, published with the ribbon Publish As route to
  MERIDIAN (place 72188282576032). Studio reports `MERIDIAN (placeId:
  72188282576032)` persisted to cloud. A fresh live join reads BUILD 42 at
  1280x901 and 1920x1080 on bottom-right build crops.
- Saved in `C:\Users\dwijj\Pictures\RobloxPlaytestScreens`: 23 v42 files:
  `v42_phone_hub_s0..s4.png`, `v42_live_1280x901_s0..s4.png`,
  `v42_live_1920x1080_s0..s4.png`, `v42_build_1280x901/1920x1080.png`,
  `v42_save_before/after_568x320.png`, `v42_stamp_before/after_568x320.png`,
  and `v42_desktop_rest/hover.png`.
- Could not prove: hover at exact 568x320 (Studio phone device is touch only,
  and the desktop client minimum window is 1202x901 at this display scale);
  the eye, board, cold-star and desktop-arc hold numbers were not re-measured
  pixel by pixel because their code is unchanged; real-device phone viewing;
  and the phone p95 target at the 18 ms boundary (median passes, 2 of 5 runs
  read 0.08 to 0.09 ms over).

## 7. Weakest item for round 43

The desktop bottom-right BUILD stamp is now the weakest visible opening text:
`TextSize` 12 with 0.35 transparency, 11 px tall, text luma 144.6 against a
dark panel (contrast about 20). It is dimmer than the desktop save strip
(luma 174 to 214) and the DEPARTURES line. Round 42 fixed only the compact
stamp so the desktop stamp stays in its round 40 state. Lifting desktop to
the same 14 px / 0.2 style as the phone is the next small text step. The
Quiet message line (10 px compact, 12 px desktop) is the runner-up when it
shows loading or saving text.
