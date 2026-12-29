# MERIDIAN: bug and polish log, round 4 (Dwij live playthrough feedback)

Date: 2026-12-29. Build: live place 72188282576032.

## Bugs found and fixed

1. **M1 did nothing in Trial One.** `TrialController` bound only `F` and the on-screen
   buttons to `Swing`; there was no mouse binding at all. Added
   `Enum.UserInputType.MouseButton1` with `not gameProcessed` to `sendAction("Swing")`.
   Proven in Studio Play: real left clicks killed Moth0 and Moth1 (enemy rigs
   removed from `TrialOneSet`).
2. **Trial HUD came back over the menu after a trial.** `TrialHud.dismiss()` destroyed
   the HUD, but a late Clear/Fail snapshot re-ran `ensureSession()` and rebuilt it on top
   of the menu. `TrialController.dismiss()` now sets `dismissed = true`, ignores every
   non-Active snapshot until a new Active run, and `FlowController` clears the quiet line
   and hides the hub HUD on the Menu route.
3. **Hub HUD lost after the first trial.** `hideGameGui()` kept a permanent
   `GetPropertyChangedSignal("Enabled")` watcher that forced `GameUI.Enabled = false`
   forever. Replaced by a one-shot disable; `MenuController.close()` re-enables it.
4. **Trial HUD signal leak.** The HUD's `RenderStepped` and touch `InputBegan/Changed/
   Ended` connections were never disconnected. `destroy()` now disconnects all of them.
5. **P (pack) key did not open the inventory, then the old `I` key was swallowed by
   Studio Play** (W/F/G/K/T/E/B reached `UserInputService`, `I` did not). The pack now
   opens with `P` (and still `I` / `Backspace`).
6. **Key hints overlapped the KIOSK/SEARCH buttons.** Moved the hint row to
   `x = 148, y = H - 46`, clear of the button row.
7. **120 s leftovers.** `TrialData` waves were 14/31/48/70; corrected to 14/32/50/70.

## Changes

* Loading screen: calm title card. Sky reduced to 2 nebula discs, 1 dust lane, 7 stars,
  3 constellation links, 2 slow gears, 2 drifting pages, 1 page rule; clock dial 0.5 deg,
  minute hand 4.5 deg/s, hour hand 0.4 deg/s; shooting star every 11 s.
* Trial One: 90 s clock, 20 s final warning, 4 waves at 14, 32, 50, 70 s, +1 enemy per
  extra Bearer (22 solo, 34 with four), cap 8 alive, 120 Marks clear (+25 team bonus).
* Inventory: PACK panel listing bandages, flares, hook, iron baton, signal flare and
  Marks from the server snapshot, with USE (bandage when hurt, else flare); PACK button
  on touch; desktop key hints.
* Counts after this pass: menu scene 275 parts / 8 lights / 6 emitters; trial arena
  113 parts / 9 lights / 3 emitters; trial train 176 parts / 6 lights / 3 emitters;
  trial train static 112 parts; cutscene set 376 parts / 12 lights / 8 emitters / 6 beams.

## Not done in this round

Map size, scenery and animation upgrades (items 5 and 6 of the request) were not
changed in this pass; the loading screen was reduced instead of recomposed.
