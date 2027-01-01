# Round 125 bugfix log (BUILD 125): WLD-01, Pier Nine hub and Trial Two fire on

After round 124 (AUD-01 audio gaps, layers and ambience lanes). Place `build/Place_r125.rbxlx`. BUILD stamp = 125. `Config.BuildTrialTwoRework` turns **true** in this round (Step 0); `Config.BuildLampFloor` stays `false`.

The brief named `docs/design/WORLD_BUILDING_AND_GAMEPLAY.md`; that file does not exist in the repo. This round read `docs/roadmap/GAME_VISION_AND_ART_BIBLE.md`, `docs/design/menu-scene.md`, and the WLD-01 entry in `docs/roadmap/FREEBUFF_MASTER_ROADMAP.md` / `docs/roadmap/IMPLEMENTATION_ROADMAP.md` instead.

## 1. Step 0: Trial Two fire flag on

- `src/shared/Config.luau`: `BuildTrialTwoRework = true`. The Studio dev gate (`t2 on` / `t2 off` attribute `MeridianTrialTwoRun`, and `t2fx on` / `t2fx off`) is unchanged.
- Old pins that expected `false` now expect `true` in `tests/round120.spec.luau`, `tests/round121.spec.luau` and `tests/trial.spec.luau`.
- Round 120 fire cases and round 106 cases run against the flag on through `scripts/check.sh`.
- Phone budget for the Trial Two set is unchanged: 61 parts, 12 lights, 3 emitters; `tests/performance.spec.luau` passes.
- Runtime proof on `build/Place_r125.rbxlx` (Studio Play, BUILD 125, flag on): Trial Two entered from the hub Board (`HubStartTrial` -> `trial-two`). A live server probe of `TrialRoom_6` read `parts=61 lights=12 emitters=3 beams=0`. Client `workspace.TrialFxPool` held 18 parts: 6 deep `0.659,0.141,0.039` (h 1.72-1.98), 6 orange `1,0.478,0.122` (h 2.02-2.50) and 6 gold `1,0.820,0.361` (h 2.47-2.87) with moving heights. Console showed the roar (`[TrialTwoAudio] roar on cue=Trial_Fire_Roar id=139487082562952 dedicated=false crackle=Trial_Fire_Crackle frontX=-6031.0`), panel 1 warning then drop (shudder lead 1.50 s, `[TrialTwoAudio] panel 1 drop whoosh=SFX_Swing_01 crack=CUT_SFX_Crack fall=CUT_SFX_Panel_Tear`), fire kill at 2.3 s and fail. A 568x320 p95 frame-time profile was not re-run in this round; the unchanged trial budget and the round 107 A/B numbers stand (phone p95 18.02 ms with fire on at 568 wide, run on the Studio emulator).

## 2. WLD-01: Pier Nine hub

- **Hub overlay (`src/client/Menu/HubUI.luau`, `MenuUI.luau`):** one Signal card with five stations: Kiosk, Board, Shrines, Bench and Retrace. It opens from a floating `PIER NINE` button in the existing button focus group (keyboard, gamepad and touch) and from the footer with the same Button routing. It blocks clicks behind it while open. Phone rect matches the Stats panel (`HubLogic.panelRect(568, 320)` = 552 x 184 at 8, 8, bottom 192 above the thumb arcs); desktop is a centred 640 x 380 card.
- **Kiosk:** the Marks shop from round 121 stays on `K` and on the footer KIOSK button, and the Kiosk tab has `OPEN THE MARKS SHOP` -> existing `StatsPanel`, still `Stats.panelRect`.
- **Board:** reads `HubLogic.trialBoard` (best time and clear count from the save), has three trial selector buttons and a START button. Client asks `Net.HubStartTrial`; server `FlowService` validates with `HubLogic.pickTrial`, saves, sets `Playing` and fires `FlowSignals.TrialRequested`.
- **Shrines:** Lamplighter, Tallyman and Moth each have a shrine and their own line in `TextData.Hub.Shrines.Lines`. A shrine pick goes through `MenuPanels.choosePatron` -> `Net.PickPatron` -> `Progress.choosePatron` (save v7 `patronPick`), the same path as the Signal panel picker. `TrialService` pushes `PatronPickChanged`; `MenuUI` updates both the hub and the StatsPanel picker.
- **Bench:** reads Marks, total clears, each trial record, carried count, last return, Patron pick and upgrade levels via `HubLogic.benchRows`.
- **Retrace booth:** a GUI shutter over a round 3D booth reads past clears from `HubLogic.retraceEntries` using the existing save records only; no new save keys.
- **Reactive Watchers:** the existing three Watchers turn their heads toward the camera, blink, and their eyes turn gold after a clear. Head/eye updates are throttled to 20 Hz and reuse one state table per Watcher; no per-frame parts.
- **Post-clear world changes:** `HubLogic.worldState` drives a gold lantern that stays lit after a Trial One clear, a persistent wall-lamp boost, gold Watcher eyes, and the two sealed doors swinging open after Trial Two and Trial Three clears. The state derives from saved clears, so it survives a later fail and a rejoin.
- **3D set additions (`MenuHub.luau`):** three Patron shrines, a round Retrace booth with roller shutter and sign, and the brass lantern. The hub adds 23 parts (40 -> 63) and no new lights, emitters or beams. The whole menu scene is 429 parts, 12 lights, 8 emitters, 11 beams (low tier 427 parts), inside 450 / 12 / 8 / 14.

## 3. Checks

- `bash scripts/check.sh` — **exit 0, ALL CHECKS PASSED** (luau-lsp, selene 0 warnings, every Lune spec including `round125.spec.luau`, Rojo build, performance budget). `tests/round125.spec.luau` covers board, shrines, Patron sync, bench, Retrace, world state, Watcher lines, hub build cost and UI wiring. `tests/round120.spec.luau`, `tests/round121.spec.luau`, `tests/trial.spec.luau` pass with `BuildTrialTwoRework = true`.
- Performance budget: menu scene 429 parts, 12 lights, 8 emitters, 11 beams (touch low tier 427 parts); inside 450 / 12 / 8 / 14. Trial Two sets remain 61 static parts, 12 lights, 3 emitters.

## 4. Studio Play probe and publish

### Hub probe (build before the safe-inset tweak, same logic)

Local Studio Play on `build/Place_r125.rbxlx` (BUILD 125, viewport 970x521) drove the hub with the MCP keyboard, mouse and client probes:

- `K` opened `StatsPanel` (560x420 at 205,79) and Backspace closed it. Hub opened from the focus group (Down x5, Return) on the Board tab with all five tabs (KIOSK, TRIALS, SHRINES, BENCH, RETRACE) and the three trial cards.
- Keyboard Right moved to Shrines; Return picked Lamplighter: shrine changed to `CHOSEN`, foot line `Patron saved: Lamplighter.`, and the Stats panel picker immediately read `Lantern Ring  //  Lamplighter` (same v7 `patronPick`).
- Kiosk tab Return opened the Marks shop (`hub=false stats=true`). Mouse/touch clicks on the Bench and Retrace tabs switched views: Bench read MARKS 40, TOTAL CLEARS 0, upgrades row; Retrace read the empty-shutter line before any clear.
- Board Trial One START (mouse) entered Trial One through `Net.HubStartTrial` and closed the menu. After a dev-hook clear and Accept, Return to Platform opened the fresh menu with the world change applied: `WatcherEyes1-3` and `HubLanternBulb` both gold `(1, 0.784, 0.341)`, Lamplighter shrine orb gold, doors 1/2 removed by opening while `SealedDoor3/4` stayed at y 2.4. Board showed `CLEARED 2 TIMES // BEST TIME 1:30`, Watcher line `One clear written in gold. We saw where you stood.`; Bench read MARKS 265, TOTAL CLEARS 2, LAST RETURN CLEAR; Retrace showed `TRIAL ONE: NEXT STOP`, `CLEARED 2 TIMES // BEST 1:30`, `PATRON PLEDGED: Lamplighter`.
- Board then showed TRIAL TWO unlocked (`NOT YET CLEARED // NO BEST TIME`); mouse START entered Trial Two and produced the fire/roar/panel proof in section 1. TRIAL THREE stayed locked.
- In the first probe `HubDock` rendered at absolute y -40 because the ScreenGui origin sits at y -58 under the Studio top bar. `MenuUI` and `HubUI` now apply the same `GuiService:GetGuiInset()` correction as `MenuPanels.layoutStats` (dock and hub panel position use `inset - gui.AbsolutePosition`), so the dock and the 568x320 panel top row stay below the top bar. The rebuilt `build/Place_r125.rbxlx` passed `scripts/check.sh`; the fixed dock was confirmed on the live BUILD 125 frames (PIER NINE button visible below the top bar at top-left at 1280x901 and 1920x1080, `~/Pictures/v125_stamp_both_sizes.png`). A second Studio Play session at 568x320 was not run; the phone rect is covered by `HubLogic.panelRect` tests.

### Publish

- `build/Place_r125.rbxlx` built from the final source; `bash scripts/check.sh` exit 0, ALL CHECKS PASSED.
- Published BUILD 125 from Studio UI (`Publish Experience` -> update existing MERIDIAN -> overwrite place -> permission grant) to place `72188282576032` (`universeId 10795591317`); Studio showed **MERIDIAN is ready to test!**. A cloud re-open of place `72188282576032` read `place=72188282576032 game=10795591317 build=125 hasHub=true`.
- Live join of `roblox://placeId=72188282576032` after the publish read **BUILD 125** at 1280x901 and 1920x1080; stacked stamp crop `~/Pictures/v125_stamp_both_sizes.png` (`%TEMP%/shots125/v125_live_1280x901_s0.png`, `v125_live_1920x1080_s0.png`). Both frames show the new hub set on the live menu: PIER NINE button top-left, the three Patron shrines, the Retrace shutter booth, and the gold lantern lit from the real save (CLEARED 1 TIME, 275 Marks, Lamplighter Patron mark).

## Weakest thing a player would notice

The hub is a dense text card on the 568 wide phone still: five tabs, three trial cards and a footer inside 552 x 184 leave small labels tight, and the 3D shrines and Retrace booth sit behind the overlay where they are mostly hidden while a station is open.
