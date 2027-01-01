# Round 109 bugfix log (BUILD 109): ARC-01 split TrialService and TrialHud

After round 108 and the roadmap docs commit. Place `build/Place_r109.rbxlx`. `scripts/check.sh` exit 0 (ALL CHECKS PASSED). BUILD stamp = 109, pinned in `tests/trial.spec.luau`. Refactor only: no gameplay number, cooldown, reach, timer, save field or remote changed.

## 1. Files created

Server modules in `src/server/Trial/`:

- `Hub.luau` (197 lines): shared types `Trial`, `Room`, `Member`, `Enemy`, plus `Hub.trials`, `Hub.rooms`, `Hub.limitAction`, `Hub.SPAN_GOLD` and `Hub.SPAN_GOLD_DIM`. No functions.
- `Snapshot.luau` (396 lines)
- `Rooms.luau` (659 lines)
- `Waves.luau` (646 lines)
- `Combat.luau` (674 lines)
- `EnemyBrain.luau` (562 lines)
- `Kiosk.luau` (88 lines)
- `Patrons.luau` (502 lines)
- `DevCommands.luau` (651 lines)

Client modules in `src/client/Trial/Hud/`:

- `Kit.luau` (227 lines)
- `Core.luau` (89 lines)
- `Beat.luau` (635 lines)
- `Touch.luau` (145 lines)
- `Bars.luau` (249 lines)
- `Pack.luau` (299 lines)
- `Modals.luau` (490 lines)
- `ClearView.luau` (278 lines)
- `Layout.luau` (120 lines)
- `Refresh.luau` (402 lines)
- `View.luau` (337 lines)

Other created files:

- `tests/source_files.luau`: reads the split server and HUD source as one string for the source-wiring specs.
- `tests/split.spec.luau`: checks the split module files exist, every moved module is required once by its router or entry module, Hub and Kit are required at most once per file, and both entry files stay under 700 lines.

Rewritten entry files (not new): `src/server/Services/TrialService.luau` (349 lines, thin router) and `src/client/Trial/TrialHud.luau` (71 lines, same `Rect`, `View`, `TouchCallbacks`, `TrialHud.new` interface).

## 2. Server functions moved where

Each module follows the same shape: moved functions at top level, `Mod.install(S)` publishes them to the router table, `Mod.bind(S)` binds the forward externs. `TrialService.luau` keeps `onAction`, `onCharacterAdded`, `activeTrialProbe`, `init`, `start`, the typed `_dev*` wrappers that delegate to `S._dev*`, and the `getHandles`/`getPlatformHandles` closures exported by `Rooms`. The remote handler table and `DevHook.register` behaviour are unchanged.

- `Hub.luau`: shared kernel only (state tables, rate limiter, types, colours).
- `Snapshot.luau`: paintWick, resetWicks, rootOf, humanoidOf, mirrorHealth, saveRecord, setEvent, fill, say, memberCount, memberList, seatCount, roomEvent, roomSay, roomDirty, pauseTrial, resumeTrial, send, flatDistance, shrinkHearth, resetHearth, nearestLitPost, wickPostList, togglePause.
- `Rooms.luau`: trainSet, platformSet, lampFloorSet, trialThreeOpen, trialTwoReworkOpen, removeTrainSet, setFor, resetPlatform, roomBounds, emitMotes, teleportToSpawn, resetFlareSet, detachMember, freeSlot, createRoom, findOpenRoom, makeMember, startTrial, returnToPlatform, keepInside, runTick.
- `Waves.luau`: clearEnemies, clearSilt, aliveInWave, waveSpawnList, breakDeck, activeTickTwoRun, activeTick.
- `Combat.luau`: failMember, clearRun, placeFlat, advanceMoves, handleDodge, damageBearer, coreCut, handleSwing, fireFlare, handleFlare, handleBandage, handleSearch (with its local helper anyLeft).
- `EnemyBrain.luau`: enemyDefFor, lookFor, makeRig, scaledLook, spawnEnemy, removeEnemyAt, aimPoint, moveEnemy, poseSilt, poseMoth, poseEnemy, nearestMember, updateDying, updateEnemies.
- `Kiosk.luau`: handleBuy.
- `Patrons.luau`: applyPatronMark, clearPatronMark, refreshPatronMark, clearRoom, insideSpan, spanToast, spanTick, handlePatron, handleAftermath.
- `DevCommands.luau`: applyWavePlan, _devJumpWave, _devClear, _devLateJoin, _devSpan, _devSpanAlly, _devSeats, _devRoom, _devRejoin, _devClock, _devCold, _devRerunThree, _devRun, _devFireFx, _devRerunTwo, _devSoot, _devHealth, _devWarden, and the DevHook.register block.

## 3. HUD functions moved where

All per-instance state that used to be locals inside `TrialHud.new` now lives on one `V` table created by the entry module. Closures read `V.*` so each HUD instance stays isolated.

- `Kit.luau`: setRect, glassFrame, makeLabel, makeButton, addBrackets, fill, pageText, pageLabel, longestPageText, and the colour/constant table GLASS, GLASS_DARK, STROKE, SOFT, GOLD, CYAN, ERROR_RED, MOVE_PAD_SLOP.
- `Core.luau`: per-instance HUD state and creation (localPlayer, playerGui, def, Hud, trialNow, hudStateNow, gui, root, snapshot, panel/page/kiosk state, toast state, modalSignature). No named functions.
- `Beat.luau`: fadeFrom, arriveFade (with its local helper begin), shortGift, closeBeat, openBeat, openPatronBeat, closePatronBeat, showBeatCard, beatPatronName, openFavorBeat, openStageBeat, openOutcomeBeat, openBrassBeat, sceneCut.
- `Touch.luau`: resetTouchInput, setKnobLocal, togglePause, updateTouchMove, plus the touch layer, move pad, knob, pause button and touch mode/slop state.
- `Bars.luau`: top bar, toast strip, scenario window, action buttons and the lower key-hint/label layout. No named functions.
- `Pack.luau`: stopPackOpen, startPackOpen, closePack, plus the pack panel, rows and use/close buttons.
- `Modals.luau`: clearModal, resetDeclineVisuals, shrinkWindow, modalTitle, modalText, kioskView (with local helper highlight), patronName, declineView, failView, pauseView, rebuildModal.
- `ClearView.luau`: clearView (with local helper addChoice) and the clear card fields and choices.
- `Layout.luau`: relayout.
- `Refresh.luau`: refresh (with local helpers splitRow, addRow, hilite).
- `View.luau`: isBannerLine, `View.build` (the returned view table methods show, hide, apply, say, togglePanel, toggleInventory, toggleKiosk, destroy) and `View.finish` (touch input wiring with local helper localPoint, size signal, first relayout, window sound, RenderStepped timer/ghost/toast loop, first refresh, return the view).
- `TrialHud.luau`: keeps the `Rect`, `View` and `TouchCallbacks` types and `TrialHud.new`, which creates `V`, stores onAction/touchCallbacks, calls the module builders in order and returns `View.finish(V)`.

## 4. Specs and check

- Source-reading specs now read `SourceFiles.server()` or `SourceFiles.hud()`: `tests/trial.spec.luau`, `tests/trial/one_support.luau`, `tests/trial/one_core.luau`, `tests/aftermath.spec.luau`, `tests/devhook.spec.luau`, `tests/hub.spec.luau`, `tests/text.spec.luau`, `tests/craft.spec.luau`, `tests/moveguard.spec.luau`, `tests/anim.spec.luau`. Source-string expectations that changed only because of the `V.` prefix or the moved declaration were updated, with the same intent. `anim.spec` checks the three Hud modules that now hold `Ease.tween` calls.
- `scripts/check.sh` adds `split module wiring tests (lune)` running `tests/split.spec.luau`.
- `Rooms` and `DevCommands` keep the existing local alias `TrialTwoRules` for the shared `TrialTwoRunRules` module where it is used.

## 5. Proof

- Entry line counts: `TrialService.luau` 349 lines, `TrialHud.luau` 71 lines. Largest modules: Combat 674, Rooms 659, DevCommands 651, Waves 646, Beat 635 lines. Trial module total 4375 lines; HUD module total 3266 lines.
- `scripts/check.sh` exit 0 (ALL CHECKS PASSED): StyLua, selene (0 errors, 0 warnings), luau-lsp analyze, all Lune specs including `split spec: all checks passed`, Rojo build and performance budget spec (`performance budget: all scenes within budget`).
- Legacy scene counts unchanged (arena with 10 Silt 170 / 12 / 3, trial train with 8 Loam 230 / 8 / 3, train static 102 / 8 / 3 / 15 textures, lamp floor full wave 138 / 6 / 2).
- `build/Place_r109.rbxlx` published as BUILD 109 to MERIDIAN; `persistedToCloud` true; placeId 72188282576032. Live join reads BUILD 109 at 1280x901 and 1920x1080 (`~/Pictures/v109_stamp_both_sizes.png`).
- Studio playtest on `Place_r109.rbxlx`: Play reached the menu in 9.0 s, `ENTER THE LINE` opened Trial One in 1.2 s; HUD read `timer=1:30`, `MARKS 700`, `FLARE 3`, the scenario card and `TRIAL ONE: NEXT STOP`; no script errors in the Studio console.

## Weakest thing a player would notice

Nothing should change in play this round; if the HUD wiring order slipped, a panel or touch control would fail to appear on the first trial open.
