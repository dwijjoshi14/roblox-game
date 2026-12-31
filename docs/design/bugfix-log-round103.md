# Round 103 bugfix log (BUILD 103): Trial Three save fields and way in (build step 2)

After round 102. Place `build/Place_r103.rbxlx`. `scripts/check.sh` exit 0 (ALL CHECKS PASSED). BUILD stamp = 103, pinned in `tests/trial.spec.luau`. This is build step 2 of 7 in `docs/design/trial-three.md`. The flag stays off for players; no Cold, no lighting rules, no timer, no enemies and no purse this round.

## 1. Save fields

- `Progress.SaveData` gains `trialThreeBestSeconds` and `trialThreeClearCount`. The existing shared `lastResult` field ("", "clear", "fail") carries the Trial Three result, the same way Trial Two uses it. No Trial Three purse field this round.
- `Progress.empty` starts both at 0. `Progress.sanitize` treats a missing or bad value as 0 and drops a best time over the Trial Three clock (300 s), so an old save with none of these fields loads clean without an error.
- Save version bump: `Config.DataStoreVersion` 3 to 4. DataService still reconciles old saves through sanitize.
- `Progress.isTrialThreeUnlocked(save)` is true only when `trialOneCleared` is true and `trialTwoClearCount > 0`.
- Load line now prints the Trial Three fields the same way as the others:
  `[Save] source=memory fallback marks=0 cleared=0 trialTwoCleared=0 trialTwoBest=0 trialThreeCleared=0 trialThreeBest=0 error=You must publish this place to the web to access DataStore.`

## 2. Unlock rule and four cases

`HubLogic.trialUnlocked` now accepts `trial-three` through `Progress.isTrialThreeUnlocked`. `HubLogic.continueTarget` picks the next uncleared trial in order (Trial One, then Trial Two, then Trial Three) and returns `platform` when all three are cleared. `HubLogic.nextAction` already calls `continueTarget`, so the two never disagree.

Tests in `tests/hub.spec.luau` (all pass in `scripts/check.sh`):

1. No trials cleared: `continueTarget` = `trial-one`, `nextAction` = `trial`, Trial Three locked.
2. Trial One only: `continueTarget` = `trial-two`, `nextAction` = `trial`, Trial Three locked.
3. Both cleared: `continueTarget` = `trial-three`, `nextAction` = `trial`, Trial Three unlocked.
4. Both cleared and Trial Three cleared: `continueTarget` = `platform`, `nextAction` = `board`.
5. Old save with no Trial Three fields: `Progress.sanitize({ marks = 12, clearCount = 2 })` loads clean at 0 / 0.

## 3. Flag and Lamp Floor on entry

- `Config.BuildLampFloor` stays false for players. The boot build from round 102 is removed, so the boot thread stays light and the round 97 stall cannot come back. `TrialService.init` only prints `[TrialService] Trial Three Lamp Floor builds on entry`.
- `TrialService.setFor("trial-three")` calls `lampFloorSet()`, which builds `TrialThreeSet` the first time a player enters Trial Three and prints `[TrialService] Trial Three Lamp Floor on entry: 58 parts, 6 lights, 2 emitters`.
- Dev flag for Studio testing: dev command `t3 on` / `t3 off` sets the `MeridianTrialThree` attribute on ServerScriptService. Both `TrialService` and `FlowService` check `Config.BuildLampFloor == true`, or Studio plus that attribute. In a live place it is always shut while the config flag is false. Dev command `leave` calls the normal `ReturnToPlatform` action for the proof.
- `startTrial` refuses Trial Three when it is locked or closed, removes the Trial One carriage on entry, and gives no starting purse. `activeTick` returns early for Trial Three after keeping Bearers inside the room bounds: no clock tick, no waves, no Cold. The snapshot sends a fixed 5:00 clock with `endsAt = 0`, and the room elapsed stays 0.
- Leaving an active Trial Three room through `ReturnToPlatform` sets the trial Idle, removes the room and calls `FlowService.openMenu`, which puts the player back on the platform.
- `FlowService.onContinue` falls back to `platform` if `continueTarget` names Trial Three while the flag is shut, so existing players with both earlier trials cleared see no change.

## 4. Menu path

- Record board (`HubLogic.boardRows` plus `MenuHub`) gains a third trial block: `TRIAL THREE: THE LAMP FLOOR`, the locked line `CLEAR BOTH LINES FIRST` until both earlier lines are cleared, then `NOT YET CLEARED` / `CLEARED n TIMES` and the best time. Text is in `TextData.Hub.Board.TrialThree` and `LockedThree`. The three blocks, marks and Patron band share the board with tighter spacing. `tests/aftermath.spec.luau` row count changed from 10 to 13.
- Minimal `TrialData.TrialThree` def with no waves, clock 300 s and a walk-only flag. The window title reads `TRIAL THREE: THE LAMP FLOOR` and the clock reads 5:00; the trial pages and HUD toast copy still reuse Trial Two strings until the Trial Three copy round. Players cannot see this while the flag is off.

## 5. Counts and Studio proof

Counts unchanged from the pinned lines in `scripts/check.sh`:

- `trial arena full wave: parts=170 lights=12 emitters=3`
- `trial two full wave: parts=194 lights=12 emitters=3`
- `trial train static: parts=102 lights=8 emitters=3 textures=15`
- `trial three lamp floor static: parts=58 lights=6 emitters=2 textures=12`
- `trial train full wave: parts=230 lights=8 emitters=3`

Studio play proof on `build/Place_r103.rbxlx` with the dev flag on (`flag true`, `t3 on`, grant `clearTrialOne` + `clearTrialTwo`, then menu CONTINUE):

- `[TrialService] Trial Three Lamp Floor builds on entry` (boot log, no build at boot)
- `[TrialService] Trial Three Lamp Floor on entry: 58 parts, 6 lights, 2 emitters`
- `SERVER SET: parts=58 lights=6 emitters=2 textures=12 | pos=0.0,3.2,-1.2 | TrialOneSet=false TrialTwoSet=false` (spawn on the Hearth; `TrialThreeSet` did not exist before entry)
- `room: true seats=1 extra=0 members=1 wave=0 elapsed=0 broken=false slot=0 joined=0 root=0.0,-1.2 []`
- `probe: cut=false timer=5:00 hudhp=100 sets=t1:false t2:false flow=Playing` (clock does not count)
- Pause and Pause again accepted (`sent Pause` both ways).
- `leave: true returned to platform`; after leave `flow=Menu`, `room: false no room`.
- No script error in the console. The only error text is the known Studio DataStore fallback line.

## 6. Check, build and publish

- `scripts/check.sh`: ALL CHECKS PASSED, exit 0 (`%TEMP%\check103_3.log`).
- `build/Place_r103.rbxlx` published as BUILD 103 to MERIDIAN; `persistedToCloud` true; placeId 72188282576032. Stamp read at 1280x901 and 1920x1080 in the live client (`~/Pictures/v103_stamp_both_sizes.png`, both read BUILD 103).
- Publish note: the new Studio dialog layout has the MERIDIAN radio lower than the old script assumed. One click created an extra place `redzsz_14's Place: 12312026_1` (placeId 102273696582921) in the same experience before the publish was aimed at MERIDIAN itself. MERIDIAN (72188282576032) then published with "Successfully published! MERIDIAN". The extra place can be deleted from the experience page.

## Weakest thing a player would notice

Nothing yet while the flag is off except a third row on the record board that reads CLEAR BOTH LINES FIRST. The empty room itself shows Trial Two page text in dev play until the copy round.
