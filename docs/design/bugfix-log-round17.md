# Bugfix log: round 17

Round 17: the publish path, the hover cause, and the build stamp.

## 1. What the live game serves: BUILD 17

A text-only label `BuildStamp` was added to the menu, bottom right corner, no
frame (`MenuUI.luau`). Stamp text by build:
- BUILD 17: the debug build with the first `[HOV17]` log (published, joined).
- BUILD 17.2: the same with the hover fix and the log (published, joined).
- BUILD 17.3: the final build: fix in, log out (published, joined).

Outcome: the label reads BUILD 17 on the live menu at 1280 x 901
(`v17_live_menu_1280.png`). The publish works. The stale joins of round 16 were
stale servers: this time Studio was opened fresh from the new file and the
publish went through File > Publish > Update existing experience > MERIDIAN >
Overwrite > Grant permissions and publish > Manage audience ("MERIDIAN is ready
to test!"), and the very next join showed the new label.

Checks a to d were needed only if the label was missing. Recorded anyway:
- a. `grep -c 72188282576032 build/Place_r17.rbxlx` = 0: the local build file
  holds no place id. The id is in the Studio cloud link: `list_roblox_studios`
  reports placeId 72188282576032 for the open place, and the publish log shows
  `targetPlace=72188282576032`.
- b. Creator Dashboard start place: the Manage audience page is for experience
  10795591317, place 72188282576032; the Studio publish log shows
  `publishAs ... targetUniverse=10795591317 targetPlace=72188282576032`.
- c. Join link `roblox://placeId=72188282576032`; the Player log line says
  `Joining game '...' place 72188282576032`.
- d. One place in the experience; Studio has `Place_r17.rbxlx` open, linked to
  72188282576032.

## 2. Hover cause, Studio Play with a real mouse

Setup: Test tab, desktop device tab, device "Current device" (actual
resolution), Play pane 1455 x 672 (about 1280 x 720). Studio Play, fresh
profile: cutscene, then at Trial One the dev hook opened the menu
(`MeridianDev` "flag" then "menu"). The real pointer was moved onto the bar.

Studio log (fix build, real mouse), pointer on the bar:
`m=536,278 inset=0,0 bar=267,262 size=437,48 inside=true hov=true` and it
sticks for every sample. Pointer moved off the bar:
`m=232,108 inside=false hov=false`. So in Studio with a valid pointer in the
same coordinate space as the button, the hover sets and sticks.

Live log (BUILD 17.2, live Player, 1280 x 901 client = 853 x 600 GUI px):
`m=... inset=0,58 bar=217,387 size=420,54`. The live client has a top bar inset
of 58 GUI px. `GetMouseLocation` returns screen pixels that include the top
bar; `AbsolutePosition` is in the inset area. The round 13 tracker compared
them directly, so in the live client the bar rectangle sat 58 px (one top bar)
too high: the reported rectangle (y 387 to 441) and the visible bar (screen y
445 to 499) did not overlap. A pointer visually on the bar could never read as
inside, and the tracker then cleared, in the same frame, any hover state that
`MouseEnter` had set. That is the cause: the rectangle is wrong by the top bar
inset, and the state is set (by MouseEnter) and cleared in the same frame.

Live log also shows: `GetMouseLocation` returns -1,-1 until the game window is
focused and has received a real mouse move (synthetic `SetCursorPos` moves are
not seen by the client; only real input moves are). The first live log run read
-1,-1 for all 60 samples for that reason, and the old tracker read that as
"outside" and cleared the hover every frame.

Fix (`MenuButtons.luau`):
- subtract `GuiService:GetGuiInset()` from the pointer before the rectangle
  test, so pointer and `AbsolutePosition` are in the same space;
- test each record's own `AbsolutePosition` / `AbsoluteSize` rectangle;
- skip the update when the pointer is invalid (x or y below 0), so an
  unfocused window or a lost mouse cannot clear the hover state.

Studio stills (real mouse, fix build, `v17_studio_on.png` / `v17_studio_off.png`):
fill box changed 59,786 of 59,800 px (mean 125,118,102 against 26,30,38);
label box 5,599 px changed. The lift reads at a glance.

Live stills (BUILD 17.2, pointer steered by real input events):
fill pixel (9,18,35) at rest and on; no lift seen. The steering could not hold
the engine pointer on the bar for the whole window (the engine pointer lagged
the synthetic moves), so the live hover is not confirmed in this round.

## 3. Final build

BUILD 17.3: the log is removed, the fix and the stamp stay. Published and
joined fresh at 1280 x 901 and 1920 x 1080. The bottom right corner of both
`v17_live_menu_1280.png` and `v17_live_menu_1920.png` reads BUILD 17.3.
Live hover on BUILD 17.3: still fill changed 0 px at 1280 and 37 of 67,500 px
at 1920 (noise), so the live hover is not confirmed.

Weakest thing left: the hover fix is proven in Studio Play with a real mouse
but not yet on the live Player, because the synthetic pointer moves do not
reach the live client reliably; the next live check needs a real hand on the
bar or a pointer path the client accepts.

## Checks

- stylua: clean.
- `scripts/check.sh`: ALL CHECKS PASSED.
- Loops: two full loops on `build/Place_r17.rbxlx`, both green. Trial One
after cutscene 101.9 s / 101.5 s, fail card, retry, win card 145.8 s /
145.5 s, hub, Trial Two kiosk, Trial Two win card, hub, console errors [] in
both runs.
- Screenshots: `v17_*` in `C:\Users\dwijj\Pictures\RobloxPlaytestScreens`.
