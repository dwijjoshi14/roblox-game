# Round 111 bugfix log (BUILD 111): DAT-01 harden saves and schema v5

After round 110 (ARC-02). Place `build/Place_r111.rbxlx`. `scripts/check.sh` exit 0 (ALL CHECKS PASSED). BUILD stamp = 111, pinned in `tests/trial.spec.luau`.

## 1. Schema v5

- `Progress.SaveData` now carries `version = 5`, `trials[trialId] = { clears, best, patron }` for `trial-one`, `trial-two` and `trial-three`, `gifts`, `records = { patronCarried, lastResult }` and `pages`. Every field has a one-line comment.
- Every field the game reads today stays in place (flat trial fields, Marks, health, Gifts, unlocked chapters, savedAt, Patron, kiosk, purse flags, free carry, Patron Mark), synced with the v5 tables by `Progress.sanitize` and the record functions.
- Unknown profile fields and unknown progress fields are copied through migration, sanitize and save. Marks cap stays 999: HUD, board and old saves use three digits, so this round only records the review note and changes no economy.

## 2. Migrations

- New `src/shared/Migrations.luau` migrates every old shape in order: v1 profile only, v2 cutscene flag, v3 progress holder with early and Trial One/Two field growth, v4 Trial Three fields, v5 map. It also accepts the old shorthand readout keys `trialOne`, `t2clears`, `t2best` and `signal`.
- `Migrations.inspect` classifies a corrupt or partial payload and returns the reason: not a table, empty profile table, invalid version, progress not a table, settings not a table, or no profile fields. Missing fields are not corrupt.
- `tests/progress.spec.luau` writes the v1, v2, v3 early, v3 trial, v4 and old readout shapes as literal tables, plus corrupt payload checks, and asserts the migrated values.
- `DataService` keeps corrupt or partial raw payloads under `User_<id>_backup`, loads defaults and logs one line naming the reason. The `[Save] source=... error=...` load line format is unchanged.

## 3. Lock rule and saves

- Blocked lock: `DataService` starts memory-only and retries in the background on a 15 s loop. `_retryBlocked` takes the lock, reloads the stored profile first, merges in-session progress with `Progress.mergeRecovered`, then saves. Recovered sessions become writable; the banner clears.
- Failed write: `DataService.save` keeps `dirty` and sets `saveFailed`; `release` never releases the lock on a failed final save. It logs `Final save failed ... keeping session lock until TTL`, queues the snapshot in `_retryPending`, saves in the background, and releases the lock only after the write lands (or the TTL ends). A player never loses progress from a failed write.
- Save events are trial clear (`FlowService.autosave` from `Patrons`), trial fail (`Combat.failMember`), kiosk purchase (`Kiosk.handleBuy`) and leaving (`DataService.release`). `DataService.touch` only marks dirty; no per-tick save was added.

## 4. Persistent session-only banner

- New `Net.SessionNotice` remote (`Config.Remotes.SessionNotice`) carries `(sessionOnly, reason)` with reasons `locked`, `memory` and `save-failed`.
- `UIController` shows a plain persistent top warning banner (`SessionNoticeGui`) with copy from `TextData.Ui.SessionBannerLocked`, `SessionBannerMemory` and `SessionBannerRetry`; it hides after recovery.

## 5. Specs and check

- `tests/profile.spec.luau` adds corrupt payload backup and reason, missing-field migration with unknown fields kept, blocked-lock background retry with reload and merge, and failed final save keeping the lock then recovering on retry. Existing lock, leave, rejoin and fallback checks unchanged.
- `tests/progress.spec.luau` adds literal v1 to v4 shape migration checks, old readout shape, corrupt payload, v5 round trip and source checks for the banner and save events.
- `scripts/check.sh` exit 0 (ALL CHECKS PASSED): StyLua, selene (0 errors, 0 warnings), luau-lsp analyze, all Lune specs, Rojo build and performance budget spec. Build pin 111.

## 6. Proof

- Studio run (cloud-linked `Place_r111.rbxlx`, DataStore live): first Play load line `[Save] source=DataStore marks=700 cleared=4 trialTwoCleared=0 trialTwoBest=0 trialThreeCleared=0 trialThreeBest=0 error=none`; menu read `SAVE: 700 marks, cleared 4  //  DataStore` and `BUILD 111` (`~/Pictures/v111_studio_menu.png`).
- Trial One started in `TrialRoom_1` at root `-6011.2,0.0`; dev clear moved progress to `marks=870 clears=5 ... last=clear`. Play stopped then started again (leave and rejoin): load line `[Save] source=DataStore marks=870 cleared=5 ... error=none`; menu read `SAVE: 870 marks, cleared 5  //  DataStore` and `BUILD 111` (`~/Pictures/v111_studio_rejoin_menu.png`).
- Round 110 weak spots checked in Studio: Trial Two started from Continue in `TrialRoom_1` (`-6000`, root `-6000.0,4.0`), cleared to `t2clears=1 t2best=270.0` with `marks=999` cap, and `ReturnToPlatform` returned to `Menu` with no `TrialRoom_` folders left. With the Studio attribute `MeridianTrialThree=true`, Continue opened Trial Three in `TrialRoom_2` at `-6000` (78 descendants, root `-6000.0,-1.2`). The fail return path was not separately driven; fail already calls `FlowService.openMenu` and its save is covered by specs.
- `build/Place_r111.rbxlx` published as BUILD 111 to MERIDIAN; `persistedToCloud` true; placeId 72188282576032, universe 10795591317. Live join reads BUILD 111 at 1280x901 and 1920x1080 (`~/Pictures/v111_stamp_both_sizes.png`).

## Weakest thing a player would notice

A player whose save lock is blocked sees the plain warning banner over the top of the screen and plays memory-only until the background retry takes the lock and reloads.
