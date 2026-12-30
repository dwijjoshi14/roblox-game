# Round 37: soft cold constellation stars, clearer Watcher iris

Stamp: BUILD 37. A fresh live join reads BUILD 37 at 1280x901 and 1920x1080.
Round 36 numbers are the baseline. Arc shape, star centres, beam positions,
gold halo, round 36 bench and boards are unchanged. No new asset, light,
emitter, beam or texture is added.

## 1. Cold constellation stars: soft rim and glint

Cold stars were flat pale discs with hard round edges. Each cold star now
draws as a soft point of light with a small cool-white diamond glint on its
upper-left shoulder.

- `MenuBackdrop.luau`: the six cold world `SkyStar` balls are kept for the beam
  attachments and arc geometry, but set to `Transparency = 1`. The gold star
  and its 24-ball halo are untouched.
- `MenuSky.luau`: new `addStarGlow` builds 20 nested round `Frame` layers per
  cold star. The cumulative alpha follows the gold halo profile,
  `target = alphaTotal * (1 - radius^2)^2`, from rim radius 1 (alpha 0) to
  core radius 0.08, `alphaTotal = 0.82`. Colour steps from `#BFD8FF` at the rim
  to `#F2F8FF` at the core. One rotated white diamond frame sits at 0.36, 0.34
  as the glint.
- Desktop cold stars are `BillboardGui` overlays built on the real
  `SkyStar1..5,7` parts on first use and sized from the camera projection each
  frame. They stay centred on the world star parts, so links and beams meet
  the star cores. They are disabled on the phone layout.
- Phone cold stars keep their existing `PhoneStar` frames for probe geometry.
  The frame is clear and carries the same 20 layers with `spread = 1.6` and the
  same glint, so the small 568x320 star still fades over several pixels.
- The gold star remains the only warm point.

Part counts do not change: the effect uses GUI frames and BillboardGui
overlays only.

### 2 px star edge falloff (luminance, step from previous sample)

All samples move outward from the star centre in 2 px steps toward clean sky.
RGB is the sample at that radius.

1920x1080, star S4, upward:

| radius px | 0 | 2 | 4 | 6 | 8 | 10 | 12 | 14 | 16 | 18 | 20 | 22 | 24 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| luminance | 137 | 140 | 137 | 128 | 112 | 96 | 80 | 55 | 40 | 28 | 22 | 20 | 20 |
| 2 px step | - | +3 | -3 | -9 | -16 | -15 | -17 | -25 | -15 | -12 | -7 | -1 | 0 |

RGB at r0 127,137,161; r8 101,112,138; r14 47,54,86; r20 17,20,51.
Max 2 px step 24.7. No positive step after r2 and no band. Star S3 upward
shows the same smooth falloff, max 2 px step 17.0, reaching sky at r26.

1280x901, star S4, right:

| radius px | 0 | 2 | 4 | 6 | 8 | 10 | 12 | 14 | 16 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| luminance | 142 | 127 | 113 | 90 | 71 | 40 | 27 | 20 | 20 |
| 2 px step | - | -15 | -14 | -23 | -20 | -31 | -13 | -8 | 0 |

RGB at r0 133,142,167; r6 79,90,129; r10 34,39,68; r14 16,18,45.
Max 2 px step 30.9. The profile falls monotonically to sky with no band.

568x320, star S4, upward (Studio capture size 587x411, 14 px star):

| radius px | 0 | 2 | 4 | 6 | 8 | 10 | 12 | 14 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| luminance | 215 | 200 | 144 | 108 | 61 | 28 | 23 | 23 |
| 2 px step | - | -15 | -56 | -36 | -47 | -34 | -5 | 0 |

RGB at r0 204,216,242; r4 131,145,174; r8 52,61,94; r12 18,21,54.
Star S3 upward: 189, 177, 151, 103, 68, 38, 22, 23; max 2 px step 48.4.
Larger step than desktop is expected at a 14 px star, but the fade spreads
over about 12 px, falls monotonically and has no hard edge or ring.

## 2. Part and scene budget

| Scene | Parts / 450 | Lights / 12 | Emitters / 8 | Beams / 14 | Status |
| --- | ---: | ---: | ---: | ---: | --- |
| Menu scene (default) | 412 | 12 | 8 | 11 | OK |
| Menu scene (touch low tier) | 410 | 12 | 8 | 11 | OK |
| Trial arena (10 Silt) | 163 | 9 | 3 | 0 | OK |
| Trial train (8 Loam) | 230 | 6 | 3 | 0 | OK |
| Cutscene set | 376 | 12 | 8 | 6 | OK |
| Place.rbxlx assets | - | - | - | - | 9 mesh parts, 8 SurfaceAppearances, 26 texture ids, 34.7 MiB at 512 |

Round 36 baseline: menu 412, touch 410, lights 12, emitters 8, beams 11.
Counts are unchanged; nothing new is added to any ceiling. `scripts/check.sh`
passes with 0 errors and 0 warnings.

## 3. Held round 36 results

Phone probe, Studio Play viewport 568x378, Place_r37, 5 samples:

- GUI arc stars x 20..174 (154 px wide), y 41..84 (43 px tall); left 20 px,
  top 41 px.
- Halo x 121..181, y 32..92; wordmark left 210; gap 29 px.
- 6 arc link lines; gold core 150..152 x 61..63.
- World arc hidden 9 of 9 named parts; 0 occluded of 35 star ray checks.
- 0 console errors.

Phone frame time, Studio Play, 12 s client RenderStepped sample, fresh hub:

| Sample | Frames | Avg | p95 | p99 | Worst | Over 33.3 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Round 36 phone 568x320 fresh hub | 685 | 16.67 ms | 17.86 ms | 18.28 ms | 18.60 ms | 0 |
| Round 37 phone 568x320 fresh hub | 685 | 16.66 ms | 17.75 ms | 18.41 ms | 22.19 ms | 0 |

Desktop live stills, 5 samples 14 s apart per size. Arc bright-body bounds
use the beam, warm halo and pale star mask; the soft rim adds about 10 px each
side at 1280 and about 13 px each side at 1920, so the outer bounds match the
round 36 arc box.

| Size | Arc bright-body x range | Left body clearance | Outer left, rim included | Wordmark box |
| --- | --- | ---: | ---: | --- |
| 1280x901 | 33..307 to 38..307 (274 px wide) | 33 to 38 px | about 23 to 28 px | x 404..874 |
| 1920x1080 | 238..562 to 241..562 (324 px wide) | 238 to 241 px | about 225 to 228 px | x 610..1309 |

At 1280 sample s4 the left sky is under lamp wash; the crop shows the full
arc and leftmost star, and the clear left edge stays above 20 px. Gold halo
geometry and 24-ball glow are unchanged and still read soft at both sizes. All
10 desktop stills show the round 36 bench with steady slats, gaps, arm posts,
trim and sheen, with no flicker or z-fighting seen.

## 4. Next weakest look item: Watcher eye

Round 36 stills showed the Watcher eye as a dark pill with a thin grey ring and
a warm dot; the iris was too dark to read as an eye in the first seconds.

`MenuSky.luau` now uses an opaque `#124A70` iris fill and a 2 px `STAR_CYAN`
iris stroke at 0.1 transparency (was 1 px at 0.45). The pupil, warm glint,
blink scaling and outer socket are unchanged. In the v37 stills the blue iris
and pale ring now read clearly around the dark pupil at 1280x901 and
1920x1080.

## 5. Files and stills

Code: `src/client/Menu/MenuBackdrop.luau`, `src/client/Menu/MenuSky.luau`,
`src/client/Menu/MenuUI.luau` (BUILD 37 stamp).

Stills copied to `C:\Users\dwijj\Pictures\RobloxPlaytestScreens`:
`v37_phone_hub_s0..s4.png`, `v37_live_1280x901_s0..s4.png`,
`v37_live_1920x1080_s0..s4.png`.

## 6. Round 38 weakest item and needs from Dwij

Weakest item for round 38: the Route Board and Trials Board text reads dim
and small at 1280x901 beside the brighter framed Record board, so the two left
boards look like flat navy slabs in the opening seconds. Round 38 should raise
row text contrast and header hierarchy on those boards without adding parts.

Needed from Dwij: nothing blocking. Optional: a second phone aspect check
(portrait) on a real device when available, since the Studio touch layout is
the 568x320 landscape proof.
