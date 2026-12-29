# Bugfix log: round 18

Round 18: hover that reads in one still, a dev readout flag, and the reward
aftermath after Trial One.

## 1. Hover: rest against hover

The inset fix and the invalid pointer fix from round 17 are untouched.

Rest (primary button): fill #061024 (deep panel, 0.12 transparency), thin gold
border (1.5 px at 0.12), cream label (255, 226, 176), halo 0.90, scale 1.00.

Hover (primary button): opaque warm gold lifted fill, `HOVER_FILL =
GOLD:Lerp(DEEP_PANEL, 0.52)` in `MenuButtons.luau`. Border 3 px, gold, opaque.
White label. Halo 0.35 behind the bar. Scale 1.04. Gold stays #FFC857 for
border, halo and accent bar. The 3 px border and the opaque fill are what a
1280 still can show without a pointer arrow.

Studio Play, real OS pointer on the Play pane (1455 x 671, device "Current
device"), stills `v18_hover_studio_off.png` and `v18_hover_studio_on.png`
(repeats `v18_hover_studio_off2.png` and `v18_hover_studio_on2.png`). Pixel
samples, rest against hover:
- fill at (500, 500): (9, 18, 35) against (126, 104, 60)
- label at (720, 510): (255, 226, 176) against (247, 246, 244)
- halo at (720, 460): (11, 13, 21) against (18, 21, 29)

Fill box (380, 450) to (1070, 580): 74,409 of 89,700 px changed by more than 6
levels. The bar grows from 420 x 46 to 437 x 48 GUI px.

Side finding fixed in the same file: the secondary button "underline" was a
full height gold bar (16 % wide at rest, 72 % wide when hot) drawn over the
label. On a hot secondary button the label was unreadable. It is now a 2 px
underline on the bottom edge that grows from 16 % to 72 % wide. See
`v18_hub_after_win.png`.

Stills: the hover pair above is Studio Play at the pane size. The live rest
state at 1280 x 901 and 1920 x 1080 is `v18_live_menu_1280.png` and
`v18_live_menu_1920.png`. The live hover check is Dwij's by hand with the flag
in section 2. No pointer automation was tried on the live Player this round.

## 2. Dev readout flag

`src/shared/Config.luau`: `HoverReadout = false`. Off in the published place.

While it is true, `MenuButtons.luau` prints one line per second while the menu
is up, and only then:

```
[HOVER] m=486,343 inset=0,58 p=486,285 valid=true bar=267,262 437x48 inside=true hov=true
```

m is the raw pointer, inset is `GuiService:GetGuiInset()`, p is the pointer
after the inset, bar is the primary button rectangle (x, y, width x height),
inside is the rectangle test, hov is the button's hovered state.

The three steps for the live check:
1. In `src/shared/Config.luau` set `HoverReadout = true` (one word), rebuild
   with `rojo build -o build/Place_r18.rbxlx`, open that file in Studio and
   publish it to place 72188282576032.
2. Join the live place from the desktop Player, wait for the menu, and move
   the pointer onto CONTINUE with the mouse.
3. Open `%LOCALAPPDATA%\Roblox\logs\` and read the newest `*Player*_last.log`.
   Search for `[HOVER]`. One line per second: m, inset, p, bar, inside, hov.
   With the pointer on the bar, inside=true and hov=true; off the bar,
   inside=false and hov=false. Set the flag back to false and publish again.

## 3. Reward aftermath after Trial One

Pattern and the next clear plan: `docs/design/reward-aftermath.md`.
New pure module `src/shared/Aftermath.luau`; `Progress.applyAftermath` applies
the choice; `TrialService` computes the stage at clear and handles
`AftermathAccept` / `AftermathDecline`; `TrialHud` shows the card; `HubLogic`
adds the `patronMark` board row.

Trial One clock and all balance numbers are unchanged: 1:30, purse 120, time
bonus 25.

Studio Play run (single session, `aftermath18.log`), saved values read through
the dev hook (marks, clears, patron, held):
- start: 40, 0, none, false
- clear 1: 185, 1, none, false. Card: THE WATCHERS NOTICE, "Marks +145. Gift:
  Lamp. The Lamplighter of the Ninth Pier turns an eye to your seat."
- clear 2: 330, 2, none, false. Card: A PATRON NOTICES, "PATRON: Twice you came
  back. I will keep a lamp lit at your seat.", ACCEPT +20 MARKS and
  DECLINE +5 MARKS.
- ACCEPT: 350, 2, lamplighter, true. Card: "ACCEPTED. The Lamplighter signs
  your seat. +20 Marks. Mark set."

Stills:
- First clear card: `v18_aftermath_notice.png` (the Watchers notice) and
  `v18_first_clear_card.png` (the clear card under it, with the existing
  Patron Call list).
- Patron offer: `v18_patron_offer.png`, one voice line, the Patron name, the
  note for both choices, ACCEPT and DECLINE. It stays until the player picks
  and ignores skip clicks.
- Accept state: `v18_patron_accept.png` (result line) and
  `v18_patron_accept_card.png` (clear card after the fold: "PATRON: The
  Lamplighter of the Ninth Pier. Your Debt stays hidden." / "Marked.").
- Hub mark: `v18_hub_board_after_b.png` (the record board in Studio Play,
  camera moved to the board for the still, menu hidden) reads "CLEARED 2 TIMES"
  and "PATRON MARK  //  LAMPLIGHTER". `v18_hub_board_before_b.png` (1 clear, no
  mark yet) reads "PATRON MARK  //  NONE". `v18_hub_patron_mark.png` is the hub
  menu just after the accept, with the saved strip "CLEARED 2 TIMES".
- Decline path in the pure test (`tests/aftermath.spec.luau`): +5 Marks, no
  mark, and a later decline never clears a held mark.

The Patron offer card hides the toast strip and the quiet line. In Studio Play
the local save fails, so the save failed line used to draw over the two choice
buttons; the client now keeps the toast hidden and sets a player attribute
`AftermathBeatOpen` so `FlowController` hides the quiet line while an aftermath
card is open.

## 4. Final build

BUILD 18 (stamp in the menu bottom right corner, `MenuUI.luau`).

- Live: published to place 72188282576032 at 15:56 UTC, then joined from the
  desktop Player at 1280 x 901 and 1920 x 1080. The bottom right corner reads
  BUILD 18 in both `v18_live_menu_1280.png` and `v18_live_menu_1920.png`.
  Publish note: the first publish dialog opened as "Publish As" and made a new
  private place "Untitled Experience" (place 79188921577293, universe
  10796889565) because the click on "Update existing experience..." did not
  register. The retry picked MERIDIAN in the list and overwrote place
  72188282576032 (log: dstPlaceId=72188282576032, Publish succeeded). The
  stray place is unused and can be deleted in the Creator Dashboard.
  Stale server note: joins between 15:52 and 16:11 reused one warm server
  (job 09f90605) started before the publish, so they still showed BUILD 17.3.
  After the Player was closed for 3 minutes, the next join got a new server
  (job d8fffa32) and showed BUILD 18.
- stylua: clean.
- `scripts/check.sh`: ALL CHECKS PASSED, 0 errors, 0 warnings, 0 parse errors
  (includes the new `tests/aftermath.spec.luau`).
- Studio Play loops on `build/Place_r18.rbxlx`, on the final build, both
  green with no console errors: run 1 Trial One at 104.8 s, win card 146.7 s,
  hub, Trial Two, Trial Two win card, hub; run 2 Trial One at 104.7 s, fail
  card 138.5 s, retry, win card 148.7 s, hub, Trial Two, Trial Two win card,
  hub.
- Aftermath sequence on the final build: `aftermath18.log`, values shown in
  section 3, console errors [].
- Budget: see `performance-budget.md`, Round 18. No count change.

## Weakest thing left

The live hover is still not confirmed by a live still. The visual proof is
Studio Play with a real pointer (section 1), and the live check is the three
steps in section 2, which only Dwij can do with a hand on the mouse.
