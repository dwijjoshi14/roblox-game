# MERIDIAN Studio pass, 2026-12-28

# Sixth pass

Follow-up to the fifth pass (commit 81dc860, publish 07:44:16 UTC). This pass fixes the two phone
defects the fifth pass left alone: `DECLINE` wrapping inside its button, and the save-failure notice
drawing across the clear-card button row. Art direction, palette, card layout and every balance number
are unchanged. Published at **2026-12-28T08:49:07.213Z**, commit on `main` (see git log).

## 1. `DECLINE` on one line: both Patron buttons 54 -> 64 px wide, no label shrink, no word change

Measured in Studio Play, iPhone 13 Pro landscape (Michroma 12 labels, `TextBounds`): `ACCEPT` 53.0 px,
`DECLINE` 55.0 px. The 54 px button wrapped `DECLINE` as `DECLIN` / `E`. Both words now fit in a
64 px wide, 44 px tall button with 4 px to spare each side, so no label shrink and no shorter word
were needed. ACCEPT and DECLINE keep one width, one height, one right inset (6 px from the card's
right edge) and one vertical centre in their row (offer card 66 px: button y 11; No Patron card
58 px: button y 7). The Patron text column is 212 px (was 222): the longest name (`The Tallyman of
the Lower Ledger`, 161 px at Michroma 10) stays on one line, and the longest term takes 3 wrapped
lines in the 46 px term box (it took 2 at 222 px). Layout (`src/shared/TrialLayout.luau`):
`TrialLayout.PatronButton = { width = 64, height = 44, inset = 6, gap = 4, labelW = 55, labelPad = 4 }`,
`TrialLayout.patronRow(cardW)`; `TrialHud.luau` builds the clear-card Patron rows from it.

## 2. Save-failure notice in its own band inside the card, above the button row

`TrialLayout.cardRows(window)` gives the clear-card rows measured from the card: Patron list bottom
`h - 92`, sealed line `h - 88 .. h - 74`, notice band `h - 70 .. h - 56` (14 px), buttons
`h - 54 .. h - 10` (unchanged). Camera, Patron rows and button row did not move; the Patron list and
the sealed line moved up 12 px so the notice has its own band. The kiosk scroller also ends at
`h - 72`. The quiet line (`FlowController.luau`) moved from the trial HUD to `FlowGui/Safe`, so it
is on the same safe-area pixel space as the HUD, and is placed by
`TrialLayout.noticeRect(W, H, touch, cardOpen, textW)`. `TrialHud` sets the player attribute
`TrialCardOpen` (modal visible) in refresh, hide and destroy; `FlowController` reads it plus
`TrialLayout.isTouch`, re-places every 0.15 s for 5.4 s while the line shows, and uses size 12
(RobotoMono Medium) instead of 13: the save-failure text is 288 px at 12 (304 at 13), inside the
296 px card band. Other quiet lines at 12: 254, 254, 214 px. With no card open the line sits clear of
the controls: touch landscape centred at `bandageBtn.y - 22`, touch portrait above the lowest of the
move pad and action buttons, desktop right of the scenario column above the action row (or centred
when it does not fit).

Live numbers from Studio Play, clear card open, notice on screen (`trans = 0.00`):

| Screen | Card | Patron list | Sealed line | Notice | Buttons | DECLINE |
| --- | --- | --- | --- | --- | --- | --- |
| 749 x 388 device, root 749 x 330 | (214, 8) 320 x 314 | (226, 106) 296 x 124, posY 144 | abs y 234..248 | (226, 252) 296 x 14, text 288 x 12 | abs y 268..312: STEP THROUGH (226, 268) 88 x 44, RETURN TO MARLOW STREET (362, 268) 160 x 44 | abs (448, 179) 64 x 44, TextBounds 55 x 12, list ends at abs y 230 |
| 568 x 320 root (viewport 568 x 378, inset 0, 58) | (124, 8) 320 x 304 | (136, 106) 296 x 114, posY 154 | abs y 234..248 | (136, 242) 296 x 14, text 288 x 12 | abs y 258..302: STEP THROUGH (136, 258) 88 x 44, RETURN TO MARLOW STREET (272, 258) 160 x 44 | abs (358, 169) 64 x 44, TextBounds 55 x 12, list ends at abs y 220 |

ACCEPT `TextBounds` 53 x 12, same 64 x 44 button at (448, 17/87/157) on 749 and (358, 17/87/157) on 568.
Notice gap: 4 px below the sealed line, 2 px above the buttons, 12 px from each card edge; buttons
end 10 px above the card bottom on both screens.

## 3. How the 568 x 320 screen was run

Studio has no 568 x 320 preset. A custom device was added in Studio: device dropdown -> Manage devices
-> Mobile -> Custom "+", Name `Small phone 568x320`, Platform iOS, W 569, H 399, 160 PPI, then
**Apply** (the dialog opens with its Apply button below the bottom of a 1200 px screen; drag the
dialog title bar up to reach it. Closing the dialog with X cancels the new device). The entry then
appears in the device dropdown under Custom. Studio reports `ViewportSize = 568 x 378` with
`GetGuiInset = (0, 58)` for it (the emulator takes 1 px width and 20 px status strip off the entered
size), so the safe area the HUD lays out in is exactly 568 x 320. During Play, `TrialGui` root
`AbsoluteSize = 568 x 320`; the clear card is (124, 8) 320 x 304. Mouse input: the wheel took two
bursts (one at 0.25 s gap) to reach the list end at posY 154.

## 4. Frames (`v26_phone_*`, Studio Play)

| Frame | Size | What it shows |
| --- | --- | --- |
| `v26_phone_01_749x388_clear_card_notice_decline.jpg` | 908 x 419 capture, iPhone 13 Pro landscape (viewport 749 x 388) | clear card, Patron list at its end with `No Patron +30 Marks` / DECLINE on one line in its 64 x 44 button, save-failure notice `Progress is not being saved. The line still moves.` in the band above the buttons, STEP THROUGH and RETURN TO MARLOW STREET below it |
| `v26_phone_02_749x330_clear_card_notice_decline.jpg` | 806 x 355, crop of 01 to the safe area (749 x 330 at 1.0758) | same card in root 749 x 330: notice (226, 252), buttons 268..312 |
| `v26_phone_03_568x320_clear_card_notice_decline.jpg` | 568 x 320, crop of the 587 x 411 capture to the safe area, 1:1 px | same card at root 568 x 320: card (124, 8) 320 x 304, list at posY 154 with ACCEPT / DECLINE visible, notice at (136, 242), buttons at 258..302 |

The notice was not scripted: in Studio the clear save fails on the server (`SaveFailed`), so the quiet
line shows for 4.5 s from the moment CONTINUE starts the trial. The driver clicked CONTINUE with
mouse input, called `MeridianDev:Invoke("clear", pl, nil)` (dev flag set in memory only), wheel-scrolled
the Patron list to its end, and took the capture at 3.4 s (749) and 4.1 s (568) after CONTINUE, with
the line fully opaque (`TextTransparency 0.00`).

## 5. Tests (`tests/trial/one_core.luau`)

- `Patron row {W}x{H} touch={t} DECLINE fits on one line`: button 64 x 44 (height >= 44), ACCEPT and
  DECLINE share column and right edge, button.w >= labelW + 2 * labelPad (55 + 8), and no button
  overlaps its text column.
- `Patron row ... text column keeps names and terms`: text column (212 px at card width 304/320)
  holds the longest name on one line and the longest term wrapped inside its box.
- `clear card ... list, sealed line, notice band and buttons in order`: list bottom, sealed line
  `h - 88 .. h - 74`, notice `h - 70 .. h - 56`, button top `h - 54`, 4 px and 2 px gaps.
- `notice card ... sits in the card band above the buttons`: notice rect = card band, 14 px tall,
  >= 288 px wide (`SaveFailed` at mono 12), inside the card 12 px margins, below the sealed line,
  above button top, and button bottom <= screen height - 8 (buttons stay on the card).
- `notice card ... covers no button, sealed line or list`: no overlap with STEP THROUGH, RETURN TO
  MARLOW STREET, sealed line or list rect (a notice across the button row fails here).
- `notice no card ... clear of controls and inside screen`: with no card, no overlap with the HUD
  controls and inside the screen.

All card checks run touch and desktop: Patron row checks over 8 screens (749 x 388, 749 x 330,
568 x 320, 568 x 276, 390 x 844, 844 x 390, 1280 x 720, 1920 x 1200); notice card checks over the
7 toast screens (749 x 330, 749 x 388, 844 x 390, 568 x 320, 568 x 276, 390 x 844, 1280 x 720); the
no-card notice check runs in that same loop.

## 6. Checks, publish, live join

- `bash scripts/check.sh`: ALL CHECKS PASSED (stylua, selene, sourcemap, luau-lsp types, every lune
  spec, place build, performance budget), exit 0, after the last code change.
- Published from Studio (Alt+P, update existing experience, MERIDIAN, overwrite, grant permissions):
  Open Cloud `GET /cloud/v2/universes/10795591317/places/72188282576032` returns
  `updateTime = 2026-12-28T08:49:07.213Z`.
- Live join `roblox://placeId=72188282576032` at 08:49:53 UTC: client log `[Open] client boot done`,
  `client flow state route: Menu`; 0 `MeridianDev` / `DevHook` lines, 0 `Failed to load` /
  `rbxassethash` lines.
- Not verified: touch input (move pad, drag scroll, taps) still cannot be emulated in Studio, so all
  clicks and the list scroll were mouse input. The 568 x 320 entry is a custom Studio device on this
  PC (569 x 399 -> viewport 568 x 378, safe area 568 x 320), not a physical phone. The Patron row
  columns at 568 were run in touch layout (TouchEnabled true on the device), the desktop layout is
  covered by the tests only.
- Note: the first Play attempts in this pass had a blank device view and clicks did not register;
  closing and reopening the place cleared it.

# Fifth pass

Follow-up to the fourth pass (commit 623e57f, publish 07:12:51 UTC). This pass measures the two
phone-size questions from the fourth pass instead of leaving them open, fixes the wave banner overlap
that the measurement found, and adds layout tests for the clear card at 749 x 388 and 568 x 320.
Published at **2026-12-28T07:44:16.793Z**, commit on `main` (see git log).

## 1. The "Studio draws GUIs 58 px lower" claim: measured, not a drawing offset

Probe in Studio Play, Edit device set to iPhone 13 Pro landscape (probe ScreenGuis only, created and
destroyed from the console, not game code).

- `camera.ViewportSize = 749, 388`; `GuiService:GetGuiInset() = Vector2(0, 58)` (second return `0, 0`);
  `TouchEnabled = true`, `KeyboardEnabled = true`, `MouseEnabled = true`.
- `screen_capture` Client returns 908 x 419, which is the 844 x 390 device scaled by 1.0758
  (749 + 2 x 47.5 margin = 844). The capture maps to the render area as
  `capture_x = 51 + 1.0758 * screen_x`, `capture_y = 1 + 1.0758 * screen_y`.
- ScreenGui A: `IgnoreGuiInset = true`, `ScreenInsets = DeviceSafeInsets`, AbsoluteSize 749 x 388.
  A 40 x 40 frame at Position (0,0) reports `AbsolutePosition = (0, -58)` and draws at the top row of
  the render area (capture y 0..40). The bottom frame, AnchorPoint (0,1) at Position (1,0), reports
  absolute y 290..330 and draws at screen y 348..388, the bottom of the 388 render area.
- ScreenGui B: `IgnoreGuiInset = false`, `ScreenInsets = CoreUISafeInsets`, AbsoluteSize 749 x 330.
  Same frames: top-left reports absolute (60, 0) and draws at screen y 58 (capture y 64); bottom reports
  absolute y 290..330 and draws at screen y 348..388.

| Frame | Reported AbsolutePosition | Drawn at screen | Difference |
| --- | --- | --- | --- |
| A top-left, IgnoreGuiInset true | (0, -58) | (0, 0) | +58 y |
| A bottom-left | (0, 290) | (0, 348) | +58 y |
| B top-left, CoreUISafeInsets | (60, 0) | (60, 58) | +58 y |
| B bottom-left | (60, 290) | (60, 348) | +58 y |

Conclusion: the engine draws exactly where it says. `drawn = AbsolutePosition + GetGuiInset()` for a
ScreenGui that does not ignore the inset; a ScreenGui with `IgnoreGuiInset = true` has its
AbsolutePosition in screen pixels already (`y = -58` for a frame at the top). The 58 px is the Roblox
top-bar inset, the same element a phone shows. The fourth pass "+58" came from comparing an
AbsolutePosition (measured below the top bar) with screen pixels (measured from the top of the display).
It is not an extra Studio shift, and a real phone applies the same rule, so no HUD can be drawn 58 px
below the safe area the layout uses. The trial HUD runs in `root.AbsoluteSize = 749 x 330` on this
device (safe area = 388 minus the 58 px top bar), so its layout already sits in the visible area.
Not measured on a physical phone.

## 2. Clear card at 749 wide: nothing is cut, no layout numbers changed

Live numbers from the clear card in Studio Play at 749 x 330 (absolute = below the top bar; screen y
= absolute + 58):

| Element | Absolute rect | Screen y |
| --- | --- | --- |
| Card (`Modal`) | (214, 8) 320 x 314 | 66..380 (8 px above 388) |
| Title / Next stop line | 16..36 / 42..56 | 74..94 / 100..114 |
| Marks line / Best time | 58..72 / 74..88 | 116..130 / 132..146 |
| Patron Call heading | 90..104 | 148..162 |
| Patron list (`Patrons` scroller) | (226, 106) 296 x 136 | 164..300 |
| Next sealed line | 250..264 | 308..322 |
| STEP THROUGH / RETURN TO MARLOW STREET | (226, 268) 88 x 44 / (362, 268) 160 x 44 | 326..370 (18 px margin) |
| DECLINE (last row of the list) | (458, 190) 54 x 44 at list end, inside 106..242 | 248..292 |

The fourth pass read DECLINE at absolute y 322..366 and took it for a screen-edge cut. That is the
unclipped position of a row inside the Patron scroller (the list viewport is absolute y 106..242). The
card scrolls the Patron list itself, the same way at desktop size: three 70 px offers plus the 58 px
DECLINE card (268 px canvas) inside a 136 px viewport. Two offers show at rest; a mouse wheel over
the list (real wheel input, posY 0 -> 132) brings the third offer and DECLINE fully inside the card
(`v25_phone_04_clear_card_decline.jpg`). The fixed card buttons, the Marks and best time lines and the
Next sealed line are all inside the card and inside the screen at 749 x 388. Layout numbers unchanged.

New layout tests in `tests/trial/one_core.luau` (touch and desktop, `TrialLayout.compute`):

| Screen | Window | Button row (StepThrough / ReturnToPlatform) | Margin below buttons | Patron list height |
| --- | --- | --- | --- | --- |
| 749 x 388 | (214, 34) 320 x 320 | y 300..344 | 44 px | 142 px |
| 749 x 330 (safe area below the 58 px top bar) | (214, 8) 320 x 314 | y 268..312 | 18 px | 136 px |
| 568 x 320 | (124, 8) 320 x 304 | y 258..302 | 18 px | 126 px |

Asserted for each: card inside the viewport with at least 8 px margin; button row inside the
viewport with at least 8 px margin and 12 px from each card edge; Patron list bottom above the sealed
line, sealed line above the buttons; list viewport inside the card and tall enough (>= 66 px) for a
full offer and the 58 px DECLINE card, so DECLINE is reachable by scrolling inside the card.

## 3. Wave banner over the fold-window card: real bug, fixed

Finding: `TrialLayout.toastRect(W, H, panelOpen, touch)` recomputed `TrialLayout.compute(W, H,
panelOpen, touch)` with no panel content. The card takes a base width (211 px) in that calculation,
but the HUD's own layout passes the card's title, page label and body, and Trial Two's card widens to
290 px. Measured in Studio Play, Trial Two start, 749 x 330: card absolute (6, 94) 290 x 117 (right
edge 296), toast absolute (225, 92) 518 x 28 (left edge 225). 71 px of the strip and the start of the
text sat under the card, which left "t the door. Something heavier behind them." visible.

Fix: `toastRect` takes an optional fifth argument `content` and passes it to `compute`;
`TrialHud.relayout` builds its panel content once and passes the same table to both calls. Measured
after the fix at 749 x 330: Trial Two card (6, 94) 290 x 117, toast (301, 92) 442 x 28 (5 px right of
the card, 6 px inset from the right edge); Trial One card (6, 94) 232 x 117, toast (243, 92) 500 x 28.
The wave 1 line fits on one line in the 442 px strip.

Tests added: Trial One and Trial Two content, 7 screens (749 x 330, 749 x 388, 844 x 390, 568 x 320,
568 x 276, 390 x 844, 1280 x 720), touch and desktop, card open and closed: toast inside the screen
and at least 80 px wide, no overlap with the card or the READ button, and with the card open it starts
at least 5 px right of the card (touch layout, and desktop from 520 px up).

## 4. Frames (`v25_phone_*`, Studio Play, iPhone 13 Pro landscape, 908 x 419 capture)

| Frame | What it shows |
| --- | --- |
| `v25_phone_01_menu.jpg` | hub menu at boot (unchanged) |
| `v25_phone_02_trial_one_hud.jpg` | Trial One HUD, start banner `The tunnel. 40 Marks. The doors hold shut.` in the toast at absolute (243, 92) 500 x 28, 5 px right of the 232 px card |
| `v25_phone_03_clear_card.jpg` | TRIAL CLEARED card at rest: next stop, +175 Marks, best time, Patron Call heading, the first two Patron offers, Next sealed line, STEP THROUGH and RETURN TO MARLOW STREET |
| `v25_phone_04_clear_card_decline.jpg` | same card after mouse-wheel scroll to the list end: third offer (The Gilded Moth) and `No Patron +30 Marks` with DECLINE, inside the card, sealed line and buttons still in place |
| `v25_phone_05_trial_two_wave_banner.jpg` | Trial Two wave 1 banner `Wave 1. Silt at the door. Something heavier behind them.` at absolute (301, 92) 442 x 28, fully right of the Trial Two card (290 px), full text on one line |

Studio-only overlays seen in the frames, not changed: the save-failure notice `Progress is not being
saved. The line still moves.` (`FlowService`, `SaveFailed`) shows across the button row for a few
seconds when the clear save fails in Studio (frame 03); it appears only when a save fails. `DECLINE`
wraps inside its 54 px button (`DECLIN` / `E`). Neither is caused by this pass.

## 5. Checks, publish, live join, dev hook

- `bash scripts/check.sh`: ALL CHECKS PASSED (stylua, selene, sourcemap, luau-lsp types, every lune spec
  including the new trial layout checks, place build, performance budget).
- Publish from Studio (Alt+P, update existing experience, MERIDIAN, overwrite): Open Cloud
  `GET /cloud/v2/universes/10795591317/places/72188282576032` returns
  `updateTime = 2026-12-28T07:44:16.793Z`.
- Dev hook attribute off in the published build: in Studio Play before any console call, the hook
  answered `false dev hook is off`; the flag had to be set in memory for the test run. Live client
  log has no `MeridianDev` / `DevHook` lines.
- Live join of `roblox://placeId=72188282576032` at 07:45:20Z: client log `[Open] client boot done`,
  `client flow state route: Menu`; hub menu on screen with CONTINUE; 0 `Failed to load`, 0
  `rbxassethash` errors in the last 200k characters of the log.
- Touch input still cannot be emulated in Studio: the touch HUD (MovePad, MoveKnob, pause button) is
  built at this device size, but every click and the list scroll in this pass were mouse input.

# Fourth pass

Follow-up to the third pass (commit 9b51488, publish 06:35 UTC). This pass fixes two state leaks,
changes the window drops to round beads, proves both fixes in one continuous playthrough, and runs the
first phone pass on a real small landscape emulated viewport. Published at **2026-12-28T07:12:51.246Z**.

## 1. Trial One carriage removed when Trial Two starts (`src/server/Services/TrialService.luau`)

Added `removeTrainSet()` beside the set helpers. It drops the cached `trainHandles` and destroys
`Workspace.TrialOneSet` (the whole folder: parts, lights, emitters, SurfaceGuis). `startTrial` calls it
when `trialId == "trial-two"`, before the room is built. A later Trial One run calls `trainSet()` and
builds the carriage again. Server log proof from the proof run: at Trial Two start
`TrialOneSet=absent TrialTwoSet=present(75)`; the client workspace showed the same (`one=absent two=present`).

## 2. Trial HUD removed on the route back to the hub / menu (`TrialController.luau`, `FlowController.luau`)

- `TrialController.dismiss()`: stops the session (same teardown as the closed-state path) and then
  destroys the trial HUD (`TrialHud.View.destroy`, which already existed) and clears `view`. Safe to
  call at any time.
- `FlowController`: on a `FlowState` message with `route == "Menu"` it calls `TrialController.dismiss()`
  before the menu is opened. This does not depend on the order of the trial and flow messages, and it
  does not special-case scripts. The normal RETURN buttons land on the same route: server
  `returnToPlatform` sends the closed snapshot, then `FlowService.openMenu` sends `route = Menu`.
- Result in the proof run: after RETURN TO MARLOW STREET (Trial One) and after RETURN TO THE PLATFORM
  (Trial Two) the client reported `flow=Menu trialGui=absent`. Before starting a trial the next HUD is
  created fresh (`trialGui=disabled` until the first snapshot).

## 3. Window rain as round beads (`src/server/TrialTrain.luau`)

Same 25 drops and 5 runs, same SurfaceGui, no new parts (the budget line for the carriage set is unchanged).
Each drop is now an ellipse (a Frame with a half-radius `UICorner`), slightly taller than wide, with a
small bright glint bead on its upper left; each run is a tall capsule with a bead at its head. Colours
stay in the existing pale-blue ink range.

| Frame | What it shows |
| --- | --- |
| `v24_window_01_run_wide.png` | along the carriage, window band both sides |
| `v24_window_02_drops_mid.png` | mid distance: round drops with glints over the dark pane |
| `v24_window_06_band_wide.png` | the window band from the aisle: round beads, one run with a head bead, brass bead below |
| `v24_window_10_band_mid.png` | closer: two round drops and one run, clearly not rectangles |

## 4. One continuous proof playthrough (`v24_flow_*`)

One Studio Play session on the local build (commit 9b51488 + this pass). The dev hook was used at boot
for the save (marks 40, hub checkpoint, in memory only) and twice to move the clock to the end of Trial
One; every other step was a real mouse click on the normal button found by its on-screen position.
The trial HUD was not hidden by a script in any frame. End of the run: Trial Two stood idle until the
fail card came on its own.

| Frame | Step | Frame | Step |
| --- | --- | --- | --- |
| `v24_flow_01_menu_start.png` | boot route Menu (cutscene skipped through the dev save) | `v24_flow_05_trial_two_long_platform.png` | CONTINUE from the hub, Trial Two start, normal camera |
| `v24_flow_02_trial_one_start.png` | CONTINUE, Trial One active | `v24_flow_05b_trial_two_long_platform_wide.png` | same session: CONTINUE again about 5 s later, debug camera, no HUD hiding |
| `v24_flow_03_trial_one_clear_card.png` | dev clock to the end, TRIAL CLEARED card | `v24_flow_06_trial_two_fail_card.png` | idle run, TRIAL FAILED card |
| `v24_flow_04_hub_menu_after_trial_one.png` | RETURN TO MARLOW STREET: hub menu | `v24_flow_07_hub_menu_after_trial_two.png` | RETURN TO THE PLATFORM: hub menu |

- Long platform with no carriage: `v24_flow_05_trial_two_long_platform.png` (default camera at start),
  `v24_flow_05b_trial_two_long_platform_wide.png` (whole platform, bay wall board and kiosk, no
  carriage), and the background of the fail card `v24_flow_06_trial_two_fail_card.png`. None shows a carriage.
- Hub menu with no trial HUD: `v24_flow_04_hub_menu_after_trial_one.png` and
  `v24_flow_07_hub_menu_after_trial_two.png`; the client reported `trialGui=absent` at both.
- Server workspace at Trial Two start: `TrialOneSet=absent TrialTwoSet=present`.

## 5. Phone pass (first one on any build) - `v24_phone_*`

Route: Studio device emulator, built-in phone **iPhone 13 Pro** landscape (844x390 device; the list
offers iPhone 13 Pro, iPhone 14 and others). The viewport really changed: `camera.ViewportSize` printed
**749x388** (`MenuGui.AbsoluteSize 749x388`), `screen_capture` returned 908x419. In Play the device
reported `TouchEnabled = true`; the trial HUD came up in touch mode: `MovePad (6,215, 105x105)`,
`MoveKnob (36,245, 44x44)`, `PauseButton`, and touch action buttons. Input was a mouse: **touch
gestures were not emulated** (no finger drag on the knob or the camera).

| Frame | What it shows |
| --- | --- |
| `v24_phone_01_menu.png` | menu at 749x388: MERIDIAN, footer "NO BEST TIME / NOT YET CLEARED / MARKS 40", CONTINUE and ENTER THE LINE / THE LEDGER / SETTINGS all fully on screen (button rects checked inside 749x388) |
| `v24_phone_02_trial_one_hud.png` | Trial One, touch HUD: MovePad + knob, Pause, KIOSK / SEARCH / FOLD WINDOW, FLARE 3 / BATON / BANDAGE 0, fold-window panel, top bar; every button rect inside the screen |
| `v24_phone_03_trial_one_fail_card.png` | TRIAL FAILED card, RETRY and RETURN TO MARLOW STREET inside |
| `v24_phone_04_trial_one_clear_card.png` | TRIAL CLEARED card: "Next stop: Pier Nine. Keep your ticket.", "+175 MARKS", "BEST TIME 2:00", PATRON CALL list with ACCEPT / DECLINE / STEP THROUGH / RETURN (all rects inside), two Patron cards in view |
| `v24_phone_05_hub_menu_after_clear.png` | hub menu after RETURN TO MARLOW STREET, no trial HUD |
| `v24_phone_06_trial_two_start_hud.png` | Trial Two start in touch mode (no carriage; workspace `one=absent two=present`) |
| `v24_phone_07_trial_two_wave_banner.png` | wave banner line under the top bar at 749x388 |
| `v24_phone_08_trial_two_fail_card.png` | TRIAL FAILED card on the long platform, RETRY and RETURN TO THE PLATFORM inside |
| `v24_phone_09_notice.png` | carriage notice close-up |
| `v24_phone_10_ticket.png` | ticket close-up |

Checks at 749x388:
- Menu footer and Start button: fully on screen (`v24_phone_01_menu.png`).
- Wave banner vs top bar: the banner line sits below the top bar (`v24_phone_07_trial_two_wave_banner.png`),
  but at 749 wide its left part is covered by the fold-window panel title row: only "t the door.
  Something heavier behind them." is visible. That is a phone-width overlap to fix or accept.
- Clear and fail cards, Patron offer, Next sealed line: the clear card shows "Next stop: Pier Nine. Keep
  your ticket." and the Patron list. At this height the list is taller than the card: two of the three
  Patron rows are visible without scrolling; the third (No Patron) is below the fold, and the DECLINE
  button sits on the bottom screen edge: GUI rects say 322..366 inside 388, the frame shows it cut off
  (`v24_phone_04_trial_one_clear_card.png`). The fail cards fit (`v24_phone_03`, `v24_phone_08`).
- Move knob and action buttons: on screen (`v24_phone_02_trial_one_hud.png`), rects inside the viewport.
- Text sharp and readable: HUD labels, terms panel, card text, notice and ticket text read at 749x388.
  The notice and ticket frames (`v24_phone_09`, `v24_phone_10`) were taken while the fail card was up,
  so the card covers their middle; the text is readable in the visible parts.
- Touch input: not emulated. Unverified: knob drag movement, camera drag, real finger taps, pause via
  the touch pause button, frame time and real-device safe areas / notch. The emulated screen also draws
  GUIs about 58 px lower than the engine's own AbsolutePosition reports (same offset as the desktop
  Play view), which is why the DECLINE row is cut off in the frame; on a real phone this offset may not
  exist. Check the clear card and the banner on a real phone before changing layout numbers.

## 6. Checks, build and publish

| Item | Value |
| --- | --- |
| `bash scripts/check.sh` | exit 0, `ALL CHECKS PASSED` (after the code changes) |
| `rojo build -o build/Place.rbxlx` | 1,111,759 bytes, 2026-12-28 06:43 UTC (inside check.sh) |
| Publish (dev hook attribute left off) | place 72188282576032, `updateTime` **2026-12-28T07:12:51.246Z** |
| Live join after publish | 07:13:38 UTC: `[Open] client boot done`, `[Open] client flow state route: Menu`; menu on screen with footer and buttons; no `MeridianDev` / `DevHook` lines; 0 `Failed to load` / `rbxassethash` lines in the live log |

Note: the Studio window now shows a Lighting Technology Migration dialog when the local file is opened
(Compatibility to Voxel). The place file on disk is unchanged; the publish came from the Studio session
that ran the proof playthrough.

## Still open / unverified

1. Phone-width overlaps above: wave banner under the fold-window title at 749 wide; clear-card DECLINE at
   the bottom edge. Both were seen only in Studio device emulation, where GUI drawing sits 58 px lower
   than AbsolutePosition. Check on a real phone before changing the layout.
2. No touch gestures were tested (knob drag, camera drag, pause button, real finger taps).
3. The notice and ticket phone frames have the fail card over their middle.
4. Trial Two fail came from an idle player; the trial's own waves and clock produced it, no dev input.

# Third pass

# Third pass

## Studio-only test hook

| Item | What it does |
| --- | --- |
| `src/shared/DevHook.luau` | Pure rules (Lune-tested). `DevHook.enabled(env)` is true only when `env.isStudio == true` and the flag value is exactly `true`. `DevHook.canEditSave(record, env)` is true only when the flag is on AND the save is local (memory fallback or the Studio store). `grantProgress` (copies only; `Progress.recordClear`/`recordTrialTwoClear` with reward 0, then `HubEnter` beat; no balance number changes), `waveJump(def, wave)` and `clearJump(clock, waveCount)` plans. |
| `src/server/DevHook.luau` | Reads the one flag: `RunService:IsStudio()` AND the attribute `MeridianDevHook` on the Server script. The attribute is never written into the published place; Studio Play sets it at run time. Builds a Studio-only `BindableFunction` named `MeridianDev` in ServerScriptService (not built on a live server) that dispatches to registered commands; every command also checks the flag. |
| `DataService._devGrant` (command `grant`) | Refuses unless `canEditSave`. Applies `grantProgress` (`marks`, `clearTrialOne`, `clearTrialTwo`, `hub`), sets `cutsceneSeen = true`, then forces `fallback = true` and `dirty = false` so the session can never write a save after a grant. |
| `TrialService._devJumpWave` (command `wave`) | Studio only. Moves the active room clock to `Waves[n].at`, skips earlier waves, clears enemies, refills health, lets the next tick start wave n with its normal banner and effects. |
| `TrialService._devClear` (command `clear`) | Studio only. Runs the room clock to `Clock.Seconds` and stops new waves so the next tick writes the normal clear card. |
| `FlowService` (commands `menu`, `state`) | Opens the menu with the current snapshot; reports the flow state. |

How it was driven in Studio Play (Server command bar): `local b = game.ServerScriptService.MeridianDev; b:Invoke("flag", nil, true)`, then `b:Invoke("grant", player, { marks = 500, clearTrialOne = true, hub = true })`, `b:Invoke("wave", player, 3)`, `b:Invoke("clear", player, nil)`, `b:Invoke("menu", player, nil)`.

Tests (`tests/devhook.spec.luau`, added to `scripts/check.sh`):
- Flag is false with no env, false with `isStudio = false` even when the attribute is `true`, false with the attribute missing, `"true"` or `1`; true only with `isStudio = true` and attribute `true`.
- A real DataStore record (fallback false, no Studio store) is refused in Studio and on a live server; `grantProgress` leaves its input untouched and pays no reward Marks.
- Wave plan: wave 3 starts at the wave 3 time, wave 3 is the close call, bad waves rejected; clear plan ends the clock and stops waves.

## Look fixes (`src/server/TrialTrain.luau`)

- Paper moth: part colour darkened (`226,204,158` -> `176,150,104`), SurfaceGui `LightInfluence` raised `0.35` -> `0.78` so the lamp does not wash it out, crease ink darkened (`142,116,72` -> `74,52,26`), crease alphas raised (`0.35/0.40` -> `0.12/0.20`), creases slightly wider. The fold and creases now read in `v22_carriage_paper_moth.jpg`.
- Window drops: glass `SurfaceGui` pixels-per-stud `24` -> `32` and `LightInfluence` `0.25` -> `0.85` (the tunnel is dark, so the drops were being dimmed out); 9 drops -> 25 drops spread over the lower pane, wider (`0.14-0.34` studs) and higher contrast, plus 5 long runs; all are frames in the same SurfaceGui, no new parts or textures. They show as pale marks on the glass in `v22_carriage_windows_gasket_drops.jpg`. They read as blocky rectangles rather than round droplets.

No balance numbers, wave list, timing or art direction changed.

## Build, checks and publish

| Item | Value |
| --- | --- |
| `bash scripts/check.sh` | exit 0, `ALL CHECKS PASSED` (includes new dev hook step) |
| `rojo build -o build/Place.rbxlx` | 1,109,875 bytes, 2026-12-28 06:12 UTC |
| Publish (dev flag off) | place 72188282576032, universe 10795591317 |
| Publish time (Open Cloud `updateTime`) | **2026-12-28T06:35:06.745Z** |
| Live join after publish | 06:35:37 UTC: `[Open] client boot done` then `[Open] client flow state route: Menu`; menu shown (`v22_live_menu_after_publish.jpg`: gold MERIDIAN, MARLOW STREET 21:07, footer "NO BEST TIME • NOT YET CLEARED • MARKS 40", gold CONTINUE and ENTER THE LINE / THE LEDGER / SETTINGS all inside the screen) |
| Dev hook in live | Not built: `MeridianDev` exists only when `RunService:IsStudio()`. Live client log has no `MeridianDev`, `DevHook` or grant lines. The flag attribute is not in the published place. |

## Log evidence for the PBR warnings (Step 5)

- Live client log `%LOCALAPPDATA%\Roblox\logs\0.751.0.7511605_20261228T055826Z_Player_6429D_last.log` (21468 lines, covers the 05:58 join on the 05:41 build and the 06:35 join on the 06:35 build): grep for `failed to load`, `rbxassethash`, `MeridianMenuSet`, `.Material` -> **0 lines**. (The first-pass log from 05:10 UTC had the 3 `Failed to load Workspace.MeridianMenuSet...` lines.)
- Studio log `%LOCALAPPDATA%\Roblox\logs\0.751.0.7511605_20261227T161353Z_Studio_B9B10_last.log` (covers all Studio Play sessions today, 7 server starts): `Failed to load` -> **0 lines** in the whole file. `rbxassethash` -> 8 lines, all at 05:04 UTC from the local-file open (`Request must have a PlaceId set`), **0 lines after 06:00 UTC**.
- So no PBR material warnings were logged in Studio Play or on the live joins after the `MenuTextures` preload fix.

## New Studio Play shots (`v22_*`, local `build/Place.rbxlx`)

All in `C:\Users\dwijj\Pictures\RobloxPlaytestScreens` (1455x942 client captures, JPG q90). Made with the dev hook in Studio Play.

| File | What it shows |
| --- | --- |
| `v22_hub_wide.jpg` | Pier Nine hub with a save: MERIDIAN wordmark, NOCTURNE line, MARLOW STREET 21:07 station, footer "NO BEST TIME • 1 CLEAR • MARKS 500", gold CONTINUE, ENTER THE LINE / THE LEDGER / SETTINGS. |
| `v22_hub_station_art.jpg` | Same hub scene without UI: station canopy, lamps, clock tower and pages. |
| `v22_hub_route_board.jpg` | Route board on the station wall: "ROUTE BOARD / HARBOR LINE 21:07 / PIER NINE DELAYED / MARLOW STREET THIS STOP". |
| `v22_hub_trials_board.jpg` | Wall board "TRIALS // DESTINATIONS": TRIAL ONE: NEXT STOP, TRIAL TWO: THE LONG PLATFORM, PIER NINE // HARBOR LINE. |
| `v22_hub_kiosk_shutter.jpg` | Hub kiosk: "THE KIOSK" sign, gold rule, shutter and hatch, wall notices. |
| `v22_trial_one_wave3_close_call_banner.jpg` | Trial One wave 3 (jumped with the hook): gold "CLOSE CALL" banner and "Wave 3. The lamps gutter. A heavy step at the door." under the top bar, carriage interior and ceiling lamps. |
| `v22_trial_one_wave3_lamp_gutter.jpg` | Wave 3 a moment later: lamps dimmed by the gutter, banner still up. |
| `v22_trial_one_clear_card.jpg` | Trial One clear card: "TRIAL CLEARED / Next stop: Pier Nine. Keep your ticket. / +175 MARKS (150 purse + 25 team bonus) / BEST TIME 2:00 / PATRON CALL" with the three Patron cards (ACCEPT), STAY UNNAMED and RETURN TO MARLOW STREET. |
| `v22_carriage_paper_moth.jpg` | Paper moth close-up after the tone fix: beige paper with dark centre and wing creases readable, no white-out. |
| `v22_carriage_windows_gasket_drops.jpg` | Window band after the drops fix: dark gasket, brass bead and pale drop marks and runs on the glass. |
| `v22_trial_two_platform_art.jpg` | Trial Two long platform without UI: shed roof and beams, ceiling lamps, bay walls and tracks. |
| `v22_trial_two_platform_wide.jpg` | Trial Two platform from the other end with the player avatar. |
| `v22_trial_two_wave1_banner.jpg` | Trial Two wave 1: gold "WAVE 1. Cut at the door. Something heavier behind that." banner under the top bar with the platform and HUD. |
| `v22_trial_two_wave1_enemy.jpg` | Trial Two wave 1 with the Loam enemy on the platform. |
| `v22_trial_two_fail_card.jpg` | Trial Two fail card: "TRIAL FAILED / The count closes over you. / Walk back to the platform. The line will wait." with RETRY and RETURN TO THE PLATFORM. |
| `v22_trial_two_patron_offer_card.jpg` | Trial Two clear card with the Patron offer: "TRIAL CLEARED / The Long Platform holds. The count is read. / +240 MARKS (200 purse + 40 team bonus) / BEST TIME 4:30 / PATRON CALL", Patron cards with ACCEPT, STAY UNNAMED, RETURN TO THE PLATFORM. |
| `v22_trial_two_kiosk_sign.jpg` | Trial Two kiosk sign: glowing "HARBOR LINE / KIOSK". |
| `v22_trial_two_bay_wall_board.jpg` | Trial Two bay wall board: "HARBOR LINE / THE LONG PLATFORM" on the dark bay wall. |
| `v22_live_menu_after_publish.jpg` | Live join of the 06:35 publish: menu with the whole footer and buttons inside the screen. |

## Phone pass (568x320) - NOT DONE

No `v23_phone_*` frames. Tried to add the profile through Studio (Test tab -> device list -> Manage devices -> Mobile -> Custom "+"): created "Phone 568x320" (W 568, H 320); the entry showed in the Manage devices list, but the Play device list never offered it, the rendered viewport stayed 970x628 once Play started, and the custom entry was gone from the Custom section after the dialog closed. Touch input was not emulated either. So these are unverified on this build: footer and Start button at 568x320, banner vs top bar, result card with a full Patron card and the Next sealed line above the buttons, move knob on screen, text sharpness on plate/notice/ticket, frame time with a full wave. What the layout tests cover at 568x320: Trial terms card fits and clears the read button, and the HUD knob is clamped in the pad (`tests/trial/one_core.luau`); the menu footer layout tests cover 568x320 (`tests/menu.spec.luau`).

## Still wrong / to check

1. **Trial One carriage set is not removed when Trial Two starts.** `TrialOneSet` stays in workspace and overlaps the Trial Two platform (both near the origin). In this Studio session the default Trial Two camera sat inside the old carriage; I destroyed `TrialOneSet` on the client for the Trial Two shots. The normal player path (Trial One clear, return to hub, Continue to Trial Two) may show the same overlap; check it in a real playthrough.
2. **Trial HUD stays visible after returning to the menu from a trial.** Firing ReturnToPlatform from the script left `TrialGui` enabled and drawing over the hub menu; I moved it out of PlayerGui for the hub shots. Check whether pressing RETURN TO MARLOW STREET normally hides it.
3. Visual bug check in hostile flow: when I invoked Continue directly (menu open), the server started Trial Two while the menu UI stayed in front; only the normal button click closes the menu. Not a player path, noted only.
4. Window drops read as pale rectangles, not round droplets; count and contrast are fixed, shape is simple.
5. Phone pass and touch checks still to do (see above). A practical way: add the 568x320 device and confirm it is applied before Play, or test on a real phone.
6. The PBR preload is proven by absent log lines, not by reading Material texture pixels; the first pass's live log had the 3 errors, the logs since have none.

# Second pass

## Fixes (in the order requested)

| # | Bug | Fix | Files |
| --- | --- | --- | --- |
| 1 | Menu footer below the screen edge at 1920x1200; mouse-only players cannot click Start/Continue | `applyLayout` now computes the whole footer height (`header 14 + saveStrip 18 + primary + TouchTarget + gaps`), shrinks the bottom pad when needed (compact 32, else `max(48, 8% of height)`) and sets the panel to that height, bottom-anchored above the UI inset. The primary button and the secondary row stay inside the safe area with a gap under the last element, from 568x320 to 1920x1200. | `src/client/Menu/MenuUI.luau` |
| 2 | Trial One terms card header cut at the right edge ("PAGE 1 OF…"), card overlapping FOLD WINDOW | Pure-math text metrics in `TrialLayout` (title track 0.72, page track 0.64, body 0.63 x 10 px, line 11); the card is sized to fit the header and the wrapped body, `shapePanel` returns the height, the page label drops to a second row when the 45% column is too narrow, and the card is clamped above the bottom controls so it stays clear of the button. `TrialHud.relayout` passes the real card content. New tests in `tests/trial/one_core.luau`: header fits and card clears the READ button at 568x320, 568x276, 390x844, 844x390, 1280x720, 1920x1200, touch and desktop. | `src/shared/TrialLayout.luau`, `src/client/Trial/TrialHud.luau`, `tests/trial/one_core.luau` |
| 3 | Move knob can land off screen in touch emulation (`TrialHud.luau:326`) | Knob stays a child of the pad and is positioned in pad-local space by `setKnobLocal`, clamped to the pad bounds for any pad size; `updateTouchMove` converts root coordinates to pad-local and clamps travel to `(pad - knob) / 2`. | `src/client/Trial/TrialHud.luau` |
| 4 | Three PBR warnings on a live join: `MeridianMenuSet.Set.Platform`, `StationWall`, `HubMemory.KioskShutter` `.Material` | `MenuTextures.ensureLoaded(folder)` preloads each baked `SurfaceAppearance` through `ContentProvider`, retries failed ones up to 3 times (0.7 s apart) by swapping in a fresh clone of the template SurfaceAppearance found by matching ColorMap, and warns only if it still fails. Called in `task.spawn` at the end of `MenuScene.new`. | `src/client/Menu/MenuTextures.luau`, `src/client/Menu/MenuScene.luau` |

Extra bug found and fixed while testing: the opening cutscene crashed on main
(`CutsceneSceneCues:205: attempt to call missing method '_setTunnelWalls' of table`). Cue helpers are
functions on the module-local `Scene` table, but `CutsceneScene` passes the scene instance as `self`.
`CutsceneSceneCues.luau` now copies the helpers onto the scene (`bind(scene)`) before `onShot`/`onCue`.

No features added, no balance numbers changed, art direction unchanged.

## Build and publish

| Item | Value |
| --- | --- |
| `bash scripts/check.sh` | exit 0, `ALL CHECKS PASSED` (after `stylua src tests`) |
| `rojo build -o build/Place.rbxlx` | 1,097,968 bytes, 2026-12-28 05:48 UTC (includes the cutscene bind fix) |
| Publish 1 | 2026-12-28T05:41:37.134Z (fixes 1-4, without the cutscene bind fix) |
| Publish 2 (final) | place 72188282576032, universe 10795591317 |
| Publish 2 time (Open Cloud `updateTime`) | **2026-12-28T06:00:08.135Z** |

Studio Play ran from the local `build/Place.rbxlx`, not from the live place. The Studio DataStore wipe
fails with 403 (API access off in Studio), which makes Studio Play fall back to a fresh default
profile, so the opening cutscene plays (live account has `cutsceneSeen = true` and Trial Two locked).

## Studio Play shots (new `v20_*` files)

All in `C:\Users\dwijj\Pictures\RobloxPlaytestScreens`. Source frames are Studio Play client captures
at 1455x942 (saved as JPG quality 90).

| File | What it shows |
| --- | --- |
| `v20_cutscene_01_title.jpg` | Title shot: gold MERIDIAN wordmark over the harbour, bracket lines. |
| `v20_cutscene_02_arrival_hall.jpg` | Arrival hall: platform scene with the train and lit boards. |
| `v20_cutscene_03_dive_window.jpg` | Dive: the camera pushes through the carriage window into the interior. |
| `v20_cutscene_04_avatar_hero_moth.jpg` | Avatar close-up: red cap, scarf, paper moth at the shoulder. |
| `v20_cutscene_05_avatar_phone.jpg` | Avatar reading the ticket/phone in the carriage. |
| `v20_cutscene_06_tunnel_lamps.jpg` | Tunnel wall lamps and the NOCTURNE NEXT STOP window overlay. |
| `v20_cutscene_07_giant_harbour.jpg` | Giant silhouette between the harbour frames. |
| `v20_cutscene_08_watcher_rows.jpg` | Watcher rows with constellation lines. |
| `v20_cutscene_09_stop_pa_avatar.jpg` | Stop PA: avatar in the carriage, "This line is closed. Your name is on the list." |
| `v20_cutscene_10_comic_panel.jpg` | Comic panel page: panels with NOCTURNE and "CHAPTER 1,173 // THE NEXT STOP". |
| `v20_cutscene_11_window_opens_nocturne.jpg` | NOCTURNE NEXT STOP overlay over the avatar as the window opens. |
| `v20_cutscene_12_release_window.jpg` | Release: the window view opens and the gold light goes out. |
| `v20_trial_one_sealed_carriage_studio.jpg` | Trial One start in Studio Play (new build): sealed carriage, avatar, LUGGAGE RACK / UNDER THE SEATS labels, HUD top bar and gold wave banner, terms card with "PAGE 1 OF 2" fully visible. |
| `v20_trial_one_fail_card_studio.jpg` | Trial One fail card: "TRIAL FAILED / The dark keeps your seat." with RETRY and RETURN TO MARLOW STREET. |
| `v20_carriage_nocturne_plate.jpg` | Carriage close-up: gold "SERIAL NOCTURNE" plate on the cabinet. |
| `v20_carriage_wall_notice.jpg` | Carriage close-up: taped "HARBOR LINE NOTICE — IF THE LAMPS GO OUT, KEEP YOUR..." paper on the end wall. |
| `v20_carriage_lost_ticket.jpg` | Carriage close-up: lost ticket "HARBOR LINE / PIER NINE 21:07 / ADMIT ONE BEARER ONE WAY". |
| `v20_carriage_paper_moth.jpg` | Carriage close-up: bright paper moth with fold creases on the seat. |
| `v20_carriage_armrests.jpg` | Carriage close-up: bench, gold rail armrest and "UNDER THE SEATS" label. |
| `v20_carriage_seat_bench.jpg` | Carriage close-up: bench side and gold armrest rail along the wall. |
| `v20_carriage_windows_gasket.jpg` | Carriage close-up: window band with the dark gasket and gold trim. |

Close-ups used a Scriptable camera inside the Trial One carriage set (`TrialOneSet`) with the trial
HUD hidden for the shot.

Live check of the 05:41 publish (not a new file): a plain live join at 05:58 UTC shows the menu with
the whole footer inside the screen — gold CONTINUE button and the three secondary buttons
(ENTER THE LINE, THE LEDGER, SETTINGS) above the bottom edge with a gap under them. The final publish
(06:00:08Z) adds only the cutscene bind fix on top of that.

## Still missing (requested, not captured)

| Shot | Why |
| --- | --- |
| Pier Nine hub wide, route board, kiosk shutter | Needs a cleared Trial One (hub is reached after the trial) or a save that allows it. My client-side survival script (teleport away from Silt, swing, flare) did not keep the avatar alive past wave 1: it died at clock 1:30 three times. Hub not reached. |
| Trial One during a wave with the gold wave banner and guttering lamps (wave 3 close call) | Same reason: never survived to wave 3 (close call is wave 3, clock 1:18). Only the wave 1 banner appears in `v20_trial_one_sealed_carriage_studio.jpg`. |
| Trial One clear end card | Same reason: never cleared Trial One. |
| Trial Two long platform, wave, kiosk sign, bay wall board, Patron offer card, fail card | Trial Two opens after Trial One clear; never reached. |
| 568x320 phone pass (`v21_phone_*`) | Not run. Studio has no 568x320 device profile (device list: Desktop, MacBook 1440x900, Windows 1366x768, HD 1080, HD 720, VGA 640x480); adding one needs Manage devices and I ran out of time this pass. Footer/button at 568x320, banner vs top bar, full Patron card with Next sealed line, knob on screen, text sharpness and wave frame time are therefore NOT verified on the new build, apart from the layout unit tests (card and knob at 568x320) and the live 1920x1200 menu shot. |
| Seat pattern close-up, windows with drops | Only partial: `v20_carriage_seat_bench.jpg` shows the bench side, not the fabric pattern up close; `v20_carriage_windows_gasket.jpg` shows the dark window band, the rain drops do not read clearly. |

Note: the paper moth shot is over-bright (the moth's own glow washes out the creases).

## Errors seen in Studio Play

- No script errors in the final (cutscene-fixed) Play run; cutscene played to the end and Trial One
  started (`[Open] client cutscene play returned: true`).
- Studio Edit console still shows the 8 `rbxassethash://... Request must have a PlaceId set` lines
  for a local open (Studio artifact, not game code).
- I did not read the Studio Play output log for `Failed to load ... Material` PBR warnings this pass,
  and did not collect a fresh live join log. The PBR preload fix is not verified by a log yet.

## Still wrong / to check

1. Trial One still kills a standing or badly moving player at wave 1; a human needs to play it to
   capture the wave 3 banner, clear card, hub and Trial Two.
2. PBR preload retry has no log proof yet: a fresh live join log (or Studio Play output) with the
   `MenuTextures` lines was not collected.
3. Phone pass for the new build still to do (add a 568x320 custom device in Studio Manage devices).

# First pass (05:08 UTC publish, commit 905e32b)

## Build and publish

| Item | Value |
| --- | --- |
| Commit | `905e32b9b4019a200f3b7090958d147b5f9eef50` ("Piece 8: trial wave beats, platform signs and phone Patron card") |
| `bash scripts/check.sh` | exit 0, `ALL CHECKS PASSED` |
| `rojo build -o build/Place.rbxlx` | 1,086,827 bytes, 2026-12-28 00:01 local (05:01 UTC) |
| Publish | MERIDIAN, place 72188282576032, universe 10795591317, published from Studio (Overwrite) |
| Publish time (Open Cloud) | `updateTime` = **2026-12-28T05:08:35.600Z** |
| Live join window | first join 05:10:38 UTC, Roblox 0.751.0.7511605, 1920x1200 |

## Live screenshots captured

All in `C:\Users\dwijj\Pictures\RobloxPlaytestScreens`.

| File | What it shows |
| --- | --- |
| `v19_live_01_menu_night.jpg` | Menu at night: gold MERIDIAN wordmark, NOCTURNE line, MARLOW STREET 21:07 board, footer "DEPARTURES // MARLOW STREET 21:07". Only the top border of the primary button on screen (old layout bug). |
| `v19_live_02_menu_dusk.jpg` | First join, F11 fullscreen: same menu at dusk, cool blue station, cyan train accent. Footer as above. |
| `v19_live_03_loading_held.jpg` | Loading screen at 84 "SEATING THE WINDOWS": gold clock dial, progress bar, bracket lines. |
| `v19_live_04_loading_wipe.jpg` | Loading screen gold cross wipe with the MERIDIAN wordmark. |
| `v19_live_05_trial_one_sealed_carriage.jpg` | Trial One start (clock 1:58, HP 100, WAVE 1/4, MARKS 40, FLARE 3): sealed carriage, terms card top-left (old header cut off). |
| `v19_live_06_trial_one_damage_flash.jpg` | Same carriage at clock 1:56 with the red damage vignette. |
| `v19_live_07_trial_one_failed.jpg` | Trial failed card at clock 1:29: "TRIAL FAILED / The dark keeps your seat." with RETRY and RETURN TO MARLOW STREET. |

## Errors and warnings found (first pass)

1. Studio Edit console (local open): 8 lines `ContentId: rbxassethash://<hash> failed due to: Request must have a PlaceId set.` Studio artifact, not a game bug.
2. Live Player log at Trial One start, 3 PBR errors: `Failed to load Workspace.MeridianMenuSet.Set.Platform.Material`, `...StationWall.Material`, `...HubMemory.KioskShutter.Material` (fixed in the second pass).
3. Expected empty audio ids (CreatorWarning): 16 distinct ids (`AMB_Trial_Clock_Loop`, `AMB_Trial_LowHealth_Loop`, `CUT_Amb_Train_Loop`, `CUT_SFX_Gold_Window_Open`, `CUT_SFX_Tunnel_Rush`, `Guide_Blip`, `MUS_Menu_Theme_01`, `SFX_Guide_Alert_01`, `SFX_Loading_Dial_Snap`, `SFX_Loading_Gold_Pulse`, `SFX_Loading_Page_Burst`, `SFX_Moth_Wings`, `SFX_Shutter_Wipe`, `SFX_Stinger_Defeat_01`, `SFX_Sys_ScenarioStart_01`, `UI_Click`).
4. Roblox engine noise only: one blocked DLL line, a few telemetry timeouts.
