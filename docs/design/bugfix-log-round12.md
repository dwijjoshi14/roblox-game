# Bugfix log: round 12 (gold beat halo, menu windows, desktop panels, Trial One frame)

Place: `build/Place.rbxlx` (check.sh build), published v12 to 72188282576032 with
"Update existing experience".

## 1. Gold beat halo: from orb prop to light in the carriage

What was wrong: the gold beat showed `GoldHalo`, a 0.28 stud sphere with
transparency 0.88, and a `PointLight` with Range 10. The sphere read as a small
floating yellow ball beside the pet, and the light did not reach the seat.

Fix (`CutsceneCarriage.luau`, `CutsceneSceneCues.luau`):

- `GoldHalo` size 0.28 to 0.10 (a faint glint), transparency 0.88 / 0.90 / 0.92.
- `goldLight` Range 10 to 16 so the light lands on the seat, the pet and the
  rider beside it.
- Cues: `goldTarget` 2.0 at WindowOpens and 1.05 at WindowSettle, warm fill
  0.8 at Toll and 0.4 at WindowOpens.
- Bloom: WindowOpen Intensity 1.0, Threshold 0.74; PanelTear 0.8 / 0.76;
  WindowClose restores the threshold.

Proof, same crop (200, 100, 470, 290) of the WindowOpens 5.0 s frame
(587 x 411, `CutscenePhoto` on the built place), v11 vs v12:

| measure | v11 | v12 |
| --- | --- | --- |
| full frame mean (0-255) | 39.0 | 59.4 |
| near-black share (< 20) | 39.9 % | 17.9 % |
| crop mean | 51.5 | 76.3 |
| crop near-black share | 24.0 % | 9.6 % |
| pet box (282, 160, 356, 236) mean | 73.8 | 108.9 |
| pet highlight px (lum >= 200) | 0 | 476 |
| orb box (360, 126, 402, 168) highlight px | 587 | 0 |
| orb box mean | 102.5 | 56.9 |
| seat warm px | 1909 | 5638 |

Side by side: `v12_gold_before_after.png`. The orb is gone (0 highlight px in
its box) and the pet, rider and seat are lit.

Known side effect: the Toll 6.0 s frame mean rises 59.8 to 70.9 because the
longer gold light also reaches the Toll pose. Not re-tuned this round.

## 2. Menu lit windows: gradient, curtain, variation, spill, dark panes

`MenuBackdrop.addWindowGrid(body, cols, rows, seed, rich)` gets a `rich` flag.
Near buildings (4 x 5) and mid towers (3 x 4) use rich panes; the far ring
stays plain. Each rich window is built from:

- `DarkPane` + `GlassCatch` for the dark windows (about 1 in 5, seeded);
- `LitPane` with an inner `UIGradient` (warm top to amber bottom),
- a `Curtain` band silhouette and a `Mullion` divider,
- a `Sill` and a `Spill` frame 2.3 x 2.2 at 0.88 transparency for bloom spill,
- per-window brightness shade 0.72 to 1.24, seeded, so the row does not repeat.

Counts and budget do not change: menu scene 375 parts, 12 lights, 8 emitters,
10 beams, 12.0 MiB (same as v11). Far ring panes are unchanged.

Proof, crop (0, 40, 230, 290) of the default menu frame (587 x 411), v11 vs v12:

| measure | v11 | v12 |
| --- | --- | --- |
| warm_bright px | 1664 | 1200 |
| warm_mid px | 787 | 1247 |
| warm_dim_spill px | 1586 | 2222 |
| distinct warm colours | 111 | 126 |
| cool px | 1187 | 635 |
| platform spill px | 995 | 1500 |
| eastwing spill px | 1208 | 1694 |

Menu brightness, full-frame mean (0-255): default 27.5 to 27.7, platform
26.7 to 26.5, eastwing 24.1 to 23.9. The row is not brighter overall; the light
is spread from flat bright panes into mid and spill tones. Side by side:
`v12_windows_before_after.png`.

## 3. Desktop proof and the CONTINUE hover

Studio Play cannot do desktop sizes here: the device list has no 1280 wide
entry (closest is Samsung Galaxy Tab A9 1340 x 800), and custom Desktop
devices are discarded when Manage Devices closes. Android TV 1080p renders
1920 x 1080 but ignores mouse and keyboard input, so the panels cannot be
driven there.

Temporary harness: `harness/desktop.project.json` + `harness/desktop.client.luau`,
built to `build/DesktopHarness.rbxlx`. It takes the real `TrialGui` `Safe` root
and lays it out on a 1280 x 720 or 1920 x 1080 canvas, scaled to fit the Studio
pane, with a caption on screen: "HARNESS - real TrialGui on a 1280x720 canvas,
scaled x0.44 to fit". It is a harness, not the live desktop client: the layout
tier inside the canvas follows the pane size, and text is small.

Captured with the harness in Studio Play:

- 1280 x 720 canvas, scale 0.44: pack open (`v12_harness_1280_pack.png`, buttons
  USE FLARE / CLOSE), kiosk open (`v12_harness_1280_kiosk.png`, BUY 20 / BUY 60
  / BACK), reward beat (`v12_harness_1280_reward.png`).
- 1920 x 1080 canvas, scale 0.30: pack open (`v12_harness_1920_pack.png`).
- Not captured: kiosk and reward card on the 1920 canvas (the trial ended
  before those steps), and the reward summary card on the 1280 canvas.

Real desktop Player (`RobloxPlayerBeta.exe`, live place): the menu holds at
1280 x 901 and 1920 x 1080 (`v12_live_menu_1280.png`, `v12_live_menu_1920.png`).

CONTINUE bar hover: still open. `MenuButtons` got a stronger hot state
(`DEEP_PANEL_HOT` #102756 to #1A3C80, hot stroke 2.5 on the primary bar instead
of 1.5, label nudge 4 px). It showed in Studio Play (phone tier, focused window:
bar box (300, 645, 980, 770) changed 16020 px on hover against 2373 px in the
control region).

On the live Player at 1280 x 901, with the window in front and a real cursor
hover, the bar does not change:

| test on live Player, 1280 x 901 | bar box px changed | control box px changed |
| --- | --- | --- |
| rest to mouse on CONTINUE (640, 707) | 445 | 29411 |
| rest to mouse on ENTER THE LINE (secondary) | 5900 | 2842 |

Bar inner mean stays (14.7, 21.8, 37.2) on hover, identical to rest within 0.2.
The secondary button answers the mouse at once, so mouse input arrives. The
primary bar's `MouseEnter` does not fire its hot state on the desktop client.
Root cause not found this round; next step is a targeted check of the Primary
TextButton hit test on desktop (log `MouseEnter`/`MouseLeave` on the record, and
test `GuiService`/`GetGuiObjectsAtPosition` over the bar).

## 4. Trial One gameplay frame

`TrialEnemyAnim` adds a persistent `EnemyRim` Highlight in `newTrack`
(FillTransparency 1, OutlineColor 176, 208, 240, OutlineTransparency 0.5,
AlwaysOnTop) and destroys it in `restoreTrack`. Each enemy now carries a cool
pale outline against the dark carriage. The existing `EnemyGoldTell` is
untouched.

Captured in Studio Play (`v12_trial_one.png` at 2.2 s, `v12_trial_enemies.png`
at about 14.7 s, wave 1): no console errors. Full-frame mean 51.8, dark share
12.1 % (v11: 53.7, 11.5 %). Button hints and the tutorial card are unchanged.

A camera zoom change (max zoom 10, min 6) was tried and reverted: the measured
avatar bounds did not change (v11 64 x 177 px, v12 65 x 176 px), so it gave no
framing gain. The 587 x 411 phone frame still shows the tutorial card over the
left third and the ceiling light bar clipped at the top. Framing and foreground
depth are not improved this round.

## Loops and checks

- `stylua src tests harness` clean; `scripts/check.sh` ALL CHECKS PASSED.
- Budgets: menu 375 parts / 12 lights / 8 emitters / 10 beams / 12.0 MiB;
  trial train 230; arena 163; cutscene set 376.
- `loop12.py` in Studio Play: menu, pack, kiosk, fail card at 84.6 s, reward
  beat, win card 94.2 s, hub, trial two pack / kiosk / win, console errors [].
- Live join of v12 on 72188282576032: menu rendered at natural client size,
  1280 x 901 and 1920 x 1080.
