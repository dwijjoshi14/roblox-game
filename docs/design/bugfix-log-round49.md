# Round 49 bugfix log (BUILD 49)

Trial Two rebuild piece 1 of 6: copy and window only. Spec:
`docs/design/trial-two-manhwa.md`, section 3, build order item 1. Place file:
`build/Place_r49.rbxlx` (1,426,271 bytes; round 48 was 1,421,362; growth is
code). No wave, timer, reward, spawn, room or combat change. BUILD 48 is at
`72320b6`.

## 1. Copy

All copy is in `src/shared/TextData.luau`, `TextData.TrialTwo`. `TrialData.TrialTwo`
reads the same tables, so the game and the tests share one source:
`TrialData.TrialTwo.Span = T2.Span` and `TrialData.TrialTwo.Hidden = T2.Hidden`;
`Window`, `Hud` and `Lines` were already wired.

| Key | Text | Chars |
| --- | --- | ----- |
| `Window.Terms` and page 1 TERMS row | Cross the outer span and hold until the count ends. | 51 |
| `Window.Pages[2].rows[1]` CLAUSE | The clay comes slower. It hits harder. Watch the brow. | 54 |
| `Window.Pages[2].rows[2]` SPAN | Alone, one flare. No flare: 20 Marks at clear. | 47 |
| `Window.Pages[2].rows[3]` FLARES | Three to start. A Brass Flare adds one more. | 46 |
| `Window.Pages[2].rows[4]` CLOCK | The clock is already running. (kept) | 28 |
| `Lines.Wave2` | Wave 2. The outer span breaks. Cross on the light. | 51 |
| `Lines.Wave3` | Wave 3. The Warden wears the brow. Cut the core. | 49 |
| `Hidden.Title` | HIDDEN TRIAL // THE WARDEN BELOW | 32 |
| `Hidden.Line` | The deck is gone. Cut the core. Climb back to the line. | 55 |
| `Hidden.Warden` | THE WARDEN | 10 |
| `Hidden.CoreCut` | Core cut. One flare returns to every coat. | 43 |
| `Span.Even` | SPAN 2/2. THE COUNT HOLDS. | 26 |
| `Span.Odd` | SPAN 1/2. ONE FLARE LIGHTS TWO. | 31 |
| `Span.FlareSpent` | FLARE SPENT. THE SPAN HOLDS TWO. | 32 |
| `Span.Toll` | TOLL LIGHTS TWO. 20 MARKS AT CLEAR. | 35 |
| `Hud.ClearGainToll` | +{gain} MARKS  (200 purse + 40 team, {toll} fare) | 49 |
| `Hud.ClearGainToll` filled at 220 / 20 | +220 MARKS  (200 purse + 40 team, 20 fare) | 42 |

- Title stays "TRIAL TWO: THE LONG PLATFORM". Records, the hub board, save
  keys and set names are unchanged.
- Page 2 gains one row (SPAN) and keeps four short rows. FLARES changes from
  the old cupboard line to the start count and the Brass Flare. Terms page 1
  row 2 matches `Window.Terms`.
- The Warden nameplate is `Hidden.Warden` ("THE WARDEN"), used inside the
  hidden banner title and the Wave 3 line.
- No line has a hyphen, em dash, exclamation mark, ellipsis or ORV character
  name. Every new or changed line is 55 characters or less.
- `Hud.ClearGainToll` is a fare line, never a penalty. The plain gain line
  is "+{gain} MARKS  (200 purse + 40 team bonus)" (41 chars at 240, 261 px in
  Roboto Mono 14). The fare line at 220 / 20 is 42 chars and 281 px. On a 552
  card the gain label starts at x 20 and the BEST TIME label starts at x 398,
  so the fare line ends at x 301 and clears it.
- `MenuUI.luau`: build stamp is "BUILD 49".

Copy that has no game trigger yet (pieces 2, 4 and 5 wire the rules):
`Span.*`, `Hidden.*` and `Hud.ClearGainToll` ship as data and text only.
`Lines.Wave2`, `Lines.Wave3`, `Window.Terms` and page 2 rows are live copy and
show in the normal trial flow.

## 2. Window, banner and toast layout

`src/shared/TrialLayout.luau`:

- `TrialLayout.Banner` = { Height 54, MinW 240, MaxW 460, TitleSize 15,
  MinTitleSize 9, TitleTrack 0.56, LineSize 10, LineTrack 0.55, LinePad 20,
  LineMaxLines 2 }.
- `TrialLayout.bannerRect(W, H)`: width = clamp(floor(0.44 W), 240, 460),
  x = floor((W - w) / 2), y = floor(0.09 H); on a landscape screen (W > H)
  y = max(y, INSET + BAR_H + GDIM) = 41. Results: 568 x 320 and 568 x 276
  give (159, 41, 249, 54); 1280 x 720 gives (410, 64, 460, 54) (the old
  desktop slot, y = 64, w = 460).
- `TrialLayout.bannerTitleSize(title, bannerW)`: shrinks the title so it stays
  on one line. 568 wide, inner 229 px: WAVE 1/4 to WAVE 4/4 stay 15 px,
  CLOSE CALL 15 px, FINAL WARNING 15 px, the 32 character hidden title gets
  12 px. Never below 9 px.
- `TrialLayout.bannerLineLines(line, bannerW)`: wrap count at Code 10; the new
  lines wrap to two lines or fewer.
- `TrialLayout.toastRect`: on a landscape touch screen the toast strip now
  stays in the free band between the move pad (or the open card) and the
  DODGE button, under the READ row. Left = panel right + 8 when the card is
  open, move pad right + 8 when it is closed; right = DODGE x - 8. When the
  card is open and the strip is narrower than 200 px, the strip is 40 px tall
  instead of 28 px (the 139 px strip takes two Code 11 lines; some toasts take
  three lines). Portrait and desktop paths are unchanged.
- `src/client/Trial/TrialEffects.luau`: the wave banner uses
  `AnchorPoint (0, 0)` and is placed from `bannerRect(gui.AbsoluteSize)` on
  every show; the title size comes from `bannerTitleSize(title, rect.w)`.
  Desktop (1280 x 720) still puts the banner at y 64 with w 460, same as
  before.

Live probe rectangles at phone size (HUD layout coordinates):

| Element | 568 x 320 | 568 x 276 |
| --- | --- | --- |
| Top bar | (6, 6, 497, 30) | (6, 6, 497, 30) |
| Timer, health | (17, 12, 50, 30), (72, 12, 243, 30) | same |
| Wave, Marks, flares | (320, 12, 66, 30), (391, 12, 60, 30), (456, 12, 48, 30) | same |
| Pause | (508, 6, 54, 54) | same |
| READ, KIOSK | (282, 65, 106, 48), (393, 65, 88, 48) | same |
| READ card (open) | (6, 42, 218, 127) | (6, 42, 218, 127) |
| DODGE | (373, 118, 92, 64) | (373, 113, 92, 48) |
| PACK, BANDAGE | (373, 205, 92, 48), (373, 258, 92, 52) | (373, 161, 92, 48), (373, 214, 92, 52) |
| FLARE, BATON | (486, 153, 60, 60), (470, 218, 92, 92) | (488, 113, 56, 56), (470, 174, 92, 92) |
| Toast, card closed | (113, 119, 255, 28) | (99, 119, 269, 28) |
| Toast, card open | (229, 119, 139, 40) | (229, 119, 139, 40) |
| Wave banner | (159, 41, 249, 54) | (159, 41, 249, 54) |

Overlap checks:

- There is no "DEPARTURES pill" in the trial HUD; that pill exists only on
  the hub menu. The new panels were checked against every trial HUD top bar
  chip (timer, health, wave, Marks, flares, pause) and against READ, KIOSK,
  SEARCH, DODGE, PACK, BANDAGE, FLARE, BATON and the move pad.
- READ card, both pages: the card is 127 px tall at 568 x 320 and at 568 x 276.
  Page 1 body (187 chars) and page 2 body (205 chars) both fit (TextFits true,
  body box 202 x 88, 8 lines at most). The card stays below the top bar
  (y 42 > 36), left of DODGE (x 224 < 373) and above the move pad.
- Toast, card closed: clears the top bar, READ row (y 119 > 113), DODGE
  (x 368 < 373) and the move pad. One line at 320 and at 276 for all five
  test lines.
- Toast, card open: 139 x 40 strip at x 229 to 368, y 119 to 159. Fits two
  Code 11 lines in the still ("Core cut. One flare / returns to every coat."
  at 320; "SPAN 1/2. ONE FLARE LIGHTS / TWO." at 276). At 276 the strip
  bottom is y 159 and PACK starts at y 161, so it stays clear of the thumb
  column.
- Wave banner: below the top bar (y 41 >= 37), above DODGE (y 95 <= 113 and
  <= 118). It covers the READ and KIOSK row (y 65 to 113) for the ~2.5 s it
  shows on a phone; this is the spec's banner slot moved down to clear the
  top bar. The user was told in the round 49 report. The stills show the
  banner over the READ row at 320 and at 276 (the READ button label is not
  readable while the banner is up; it does not take input away).
- Clear card, 552 x 304 at (8, 8): plain line "+240 MARKS  (200 purse + 40
  team bonus)" and the fare line "+220 MARKS  (200 purse + 40 team, 20 fare)"
  both fit (TextFits true). BEST TIME label starts at x 398.

## 3. Tests and checks

- `tests/trial.spec.luau`: Round 49 block (348 lines, 50 `check` sites that
  expand over loops):
  - every new or changed text line: string, 72 chars or less, no hyphen, no
    em dash, no exclamation mark, no ellipsis, no ORV character or work name,
    plain ASCII;
  - title kept, window terms and page 1 row match, page 2 has four rows
    (CLAUSE, SPAN, FLARES, CLOCK), span row names the flare cost and the 20
    Marks at clear, flares row keeps three flares and the Brass Flare;
  - Wave 2 and Wave 3 lines, hidden banner title, hidden line, Warden
    nameplate (and its use in the banner title and Wave 3 line), core cut
    line;
  - four span toasts (even, odd, flare spent, toll) plus core cut: 44 chars
    or less;
  - toll gain template takes gain and toll; filled line is
    "+220 MARKS  (200 purse + 40 team, 20 fare)", names a fare, no penalty
    word, keeps 220, 200, 40 and 20, and fits before the best time label;
  - READ card both pages, touch and desktop, at 568 x 320 and 568 x 276:
    body fits its box, `TrialLayout.validate` clean, clears timer, health,
    DODGE, READ, KIOSK, SEARCH; on touch also stays above the move pad and
    left of DODGE;
  - toast at 568 x 320 and 568 x 276, card closed and open: inside the
    screen, clears timer, health, wave, Marks, flares, pause, READ, KIOSK,
    SEARCH, DODGE, PACK, BANDAGE, FLARE, BATON, move pad and panel; every
    span toast and the core cut line wraps inside 2 lines at 28 px and 3
    lines at 40 px;
  - banner at both sizes: inside the screen, below the top bar, above DODGE,
    clears all top bar chips, READ, KIOSK, SEARCH, DODGE, PACK, BANDAGE,
    FLARE, BATON and the move pad; all 7 titles fit one line (Studio measured
    widths for WAVE 1/4 to 4/4, CLOSE CALL, FINAL WARNING, hidden title);
    Wave 2, Wave 3 and hidden lines wrap to 2 lines or fewer; desktop 1280 x
    720 keeps y 64 and w 460.
- `tests/text.spec.luau`: ALL CHECKS PASSED (the new copy is inside the
  longest line limit, 67 of 72 chars repo wide).
- `stylua src tests`: clean. `bash scripts/check.sh`: ALL CHECKS PASSED
  (stylua check, selene, rojo sourcemap, luau-lsp analyze, all lune specs,
  rojo build, performance spec). Trial arena parts 187, lights 9, emitters 3
  at the full wave: unchanged. `TrialData.TrialTwo.Budget` is unchanged this
  round (piece 2 updates it to 47 / 191 with the deck split).

## 4. Phone stills (Studio Play, device simulator "Small phone 568x320")

Captured at 587 x 411 (the 568 x 320 phone plus bezel and a 568 x 378
viewport). Every still was saved from the live Studio Play client through
MCP `screen_capture`, not composed. The 568 x 276 reference was made by
resizing the HUD root `Safe` from 568 x 320 to 568 x 276 in the client (the
device viewport stayed 568 x 378); the `_ref.png` files are 568 x 276 crops
of the capture with the HUD origin at capture (4, 82), measured from the top
bar border, the health fill and the toast box.

| Still | What it shows |
| --- | --- |
| `v49_phone_page1.png` | READ card page 1 open, 320: terms row, fits, toast closed |
| `v49_phone_page2.png` | READ card page 2 open, 320: CLAUSE, SPAN, FLARES, CLOCK |
| `v49_phone_toast_even.png` | "SPAN 2/2. THE COUNT HOLDS." in the 255 x 28 strip, 320 |
| `v49_phone_toast_odd.png` | "SPAN 1/2. ONE FLARE LIGHTS TWO." 320 |
| `v49_phone_toast_flarespent.png` | "FLARE SPENT. THE SPAN HOLDS TWO." 320 |
| `v49_phone_toast_toll.png` | "TOLL LIGHTS TWO. 20 MARKS AT CLEAR." 320 |
| `v49_phone_toast_corecut.png` | "Core cut. One flare returns to every coat." 320 |
| `v49_phone_toast_open_corecut.png` | card open plus the 139 x 40 toast strip, 320, two lines |
| `v49_phone_wave2.png` | Wave 2 banner, 320: title 15 px, line two lines, sits at y 41 |
| `v49_phone_wave3.png` | Wave 3 banner, 320 |
| `v49_phone_hidden_banner.png` | hidden trial banner preview at 320: title 12 px one line, line two lines |
| `v49_phone276_page1_ref.png` | READ card page 1 at 568 x 276 (raw: `v49_phone276_page1.png`) |
| `v49_phone276_page2_ref.png` | READ card page 2 at 568 x 276 |
| `v49_phone276_toast_open_odd_ref.png` | card open plus 139 x 40 toast, 276, two lines |
| `v49_phone276_toast_corecut_ref.png` | toast strip 269 x 28 closed, 276, one line |
| `v49_phone276_hidden_banner_ref.png` | hidden banner preview at 276 (banner stays at y 41, DODGE top 113) |
| `v49_phone_clear_plain.png` | real clear card after dev clear: "+240 MARKS  (200 purse + 40 team bonus)", BEST TIME 4:30 |
| `v49_phone_clear_toll.png` | clear card with the fare line preview "+220 MARKS  (200 purse + 40 team, 20 fare)" |

Notes on the stills:

- Run 1 stills for the span toasts and the open card strip came after the
  Bearer had died (the TRIAL FAILED card was behind the toast), so they were
  discarded and the whole set was recaptured in run 2 while Alive (38.1 s of
  Active time, hp 100 in every still, timer 4:30 to 4:11).
- The span toasts and the core cut line have no server trigger this round
  (pieces 4 and 5). They were fired through `Net.TrialStart:FireClient` from
  the server side, which is the real `view:say` path that `TrialHud` uses for
  toasts. A snapshot line change can clear an injected toast in the same
  frame; the script retried up to 3 times and all five lines showed.
- The hidden banner preview and the fare line preview have no trigger yet.
  The hidden banner still overrides the `Title` and `Line` labels of a real
  Wave 2 banner (through `TrialLayout.bannerTitleSize` for the title size)
  and forces `Visible` true; the toll still overrides the gain label on the
  real clear card. Both are marked as previews here and in the report.
- The plain clear card shows +240 Marks (200 + 40), not the 220 fare, because
  the span rule is not built until piece 4. Best time 4:30 shows because no
  best time was saved in the memory profile before this clear.

## 5. Frame time

Per-frame work added: none. The banner is placed from `TrialLayout.bannerRect`
and its title size from `TrialLayout.bannerTitleSize` only on a wave show
event (about 2.5 s once per wave). `TrialLayout.toastRect` adds a few
arithmetic ops on relayout, not per frame. The new copy is static strings.
No new parts, lights, emitters, ScreenGuis or textures: Trial arena 187
parts, 9 lights, 3 emitters at the full wave, unchanged.

Method: same harness as round 48 (`%TEMP%\fps49.py`, the round 48 sampler).
Studio Play, Device Simulator "Small phone 568x320", viewport 568 x 378,
Trial One wave 1 (dev wave reset to 1), Bearer standing still, flares fired
through the `TrialAction` remote at 0.10 to 0.12, 2.90 to 2.92 and 5.90 to
5.92 s, 12 s `RenderStepped` sample, 4 enemies alive and on screen at the
end, one Studio process, three fresh Play sessions.

| Run | frames | avg ms | p95 ms | p99 ms | max ms | frames > 20 ms | frames > 33 ms | hp | enemies alive / on screen |
| --- | ------ | ------ | ------ | ------ | ------ | -------------- | -------------- | -- | ------------------------- |
| 49-1 | 685 | 16.67 | 18.45 | 19.39 | 19.86 | 0 | 0 | 60 | 4 / 4 |
| 49-2 | 684 | 16.69 | 18.08 | 18.89 | 53.62 | 2 | 1 | 68 | 4 / 4 |
| 49-3 | 684 | 16.69 | 18.31 | 19.17 | 52.93 | 3 | 1 | 68 | 4 / 4 |

Round 48 for comparison (same method, 683 to 686 frames):

| Run | avg ms | p95 ms | p99 ms | max ms | frames > 20 ms | frames > 33 ms |
| --- | ------ | ------ | ------ | ------ | -------------- | -------------- |
| 48-1 | 16.69 | 18.04 | 19.04 | 57.09 | 2 | 1 |
| 48-2 | 16.72 | 18.26 | 19.84 | 63.77 | 5 | 2 |
| 48-3 | 16.67 | 17.93 | 18.79 | 26.94 | 1 | 0 |

- p95 mean: 18.28 ms (18.45 / 18.08 / 18.31) against 18.08 ms in round 48
  (0.20 ms higher) and 18.36 ms in round 47. The target p95 under 18 ms was
  met in 0 of 3 runs; the best run is 18.08 ms (0.08 ms over). Round 48 met
  it in 1 of 3 (17.93 ms).
- p99 mean: 19.15 ms against 19.22 ms. Average: 16.68 ms against 16.69 ms.
- Frames over 20 ms: 0 / 2 / 3 (5 total) against 2 / 5 / 1 (8 total). Frames
  over 33 ms: 0 / 1 / 1 (2 total) against 1 / 2 / 0 (3 total), from two
  outliers at 53.62 and 52.93 ms that were not traced (round 48 had 57.09 and
  63.77 ms outliers). Run 1 had no frame over 20 ms.
- 0 console errors in all three runs (`r49_console_fps_r1..r3.txt`).
- The 0.20 ms p95 difference is inside the run-to-run spread of both rounds
  (round 48 runs span 0.33 ms, round 49 runs span 0.37 ms) and no per-frame
  work was added, so there is no round 49 cost to cut. Studio Play is
  vsync-capped at 60 fps and the p95 tail is mostly rendering. Measured in
  Studio on this PC, not on a phone. The spec gate for piece 6 stays: three
  clean runs under 18 ms on a real 4-Bearer run; stop if p95 is 18 ms or more.

## 6. Publish and live joins

- Route: Studio ribbon with the place tab active > Publish As (131, 172) >
  Publish Experience dialog > MERIDIAN card only (1178, 525) > "Overwrite or
  add a new place to MERIDIAN" > MERIDIAN row (600, 630) > Overwrite (1293,
  905) > "Manage audience" ("MERIDIAN is ready to test!") > Done (1372, 954).
  The "Some assets need permission to load" dialog did not appear this
  round; the Overwrite click went straight to "Manage audience". No other
  place card was clicked and nothing was deleted. Stills: `v49_pub_step1.png`
  to `v49_pub_step4.png`, `v49_studio_published.png`.
- Studio state after Done: `list_roblox_studios` shows name "MERIDIAN (placeId:
  72188282576032)", studio id 790a8751-1f82-40ea-bf11-d52ed404c5dd, placeId
  72188282576032, universeId 10795591317, mode Edit, `persistedToCloud: true`;
  window title "MERIDIAN - Roblox Studio", tab "MERIDIAN". Studio log:
  "Publish succeeded for placeId 0; marking as published", "PublishToDifferentGame
  srcPlaceId=0, dstPlaceId=72188282576032", "Published \"MERIDIAN\" to Roblox."
  at 04:22:08Z (23:22 local).
- Fresh live join (`roblox://placeId=72188282576032`, a new RobloxPlayerBeta
  process started after the publish; the previous player process was closed
  first): stills at 1280 x 901 and 1920 x 1080 on the hub. The build stamp
  reads BUILD 49 in both (crops `v49_build_1280x901.png`,
  `v49_build_1920x1080.png`). The hub reads TRIAL ONE CLEARED 1 TIME, TRIAL
  TWO NOT YET CLEARED, NO BEST TIME, MARKS 275. The hub also shows the
  DEPARTURES line and the Trials board with TRIAL TWO: THE LONG PLATFORM; the
  DEPARTURES pill is a hub element only and is not in the trial HUD.
  `v49_live_1280x901_s0.png` and `v49_live_1920x1080_s0.png` are saved in
  `C:\Users\dwijj\Pictures\RobloxPlaytestScreens` with the other v49 stills
  (35 files: phone HUD stills at 320 and 276, frame runs, publish steps,
  build crops, live joins).

## 7. Pre-existing bug found this round, not fixed

Trial Two fails a server tick when the Bearer is hit or dodges. In
`src/server/Services/TrialService.luau`, `clearRun` reads
`local bounds = setFor(room.trialId).bounds` (line 962). For Trial One,
`trainSet()` returns `TrialTrain.bounds` (set at `TrialTrain.luau:1221`). For
Trial Two, `platformSet()` returns `TrialSet.Handles`, which has no `bounds`
field. `TrialLogic.boundsRoom` (line 525, `bounds.minX`; line 530,
`bounds.minZ`) then errors and `runTick` logs
`[TrialService] tick failed: ReplicatedStorage.Shared.TrialLogic:525: attempt
to index nil with 'minX'` (or 530 `minZ`). The dodge and knockback clamp in
Trial Two call `clearRun`, so a knockback on hit or a dodge can abort that
tick. Phone run 2 logged 8 such lines (phone run 1 logged 10); Trial One is
not affected. The bug is in the round 48 dodge and knockback code path and
is not caused by round 49 copy. It was not fixed here because round 49 is
copy only and must not change room rules. It needs a small follow-up: give
`setFor("trial-two")` a bounds table (near deck first) or have `clearRun`
fall back to the platform bounds.

## 8. Not proven, and residual

- Studio Play with the Device Simulator is not a real phone. The 587 x 411
  capture includes the emulator bezel; the 568 x 276 pass was a HUD root
  resize inside the 568 x 378 viewport, not a real 568 x 276 device.
- The banner overlap with the READ and KIOSK row for the ~2.5 s it is up is
  visible in the stills and is in the report; the spec's phone banner slot
  (y 29 at 568 wide) would sit on the top bar, so y 41 was chosen to clear
  the timer and health.
- The hidden trial banner and the toll fare line are previews over real
  labels (see section 4). The deck split, the Even Span rule and the Warden
  core are pieces 2, 4 and 5; no rule or reward moved this round.
- Frame time was measured in Studio Play on this PC, not on a phone; see
  section 5.
- The Trial Two bounds error in section 7 is real, pre-existing and not
  fixed.
