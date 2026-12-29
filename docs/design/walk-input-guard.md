# Walk input guard (Trial One movement)

## What was tested

Studio Play desktop client (`KeyboardEnabled = true`, `TouchEnabled = false`), W held
with a real OS key hold, position read from the character on the client:

- Before the cutscene (hub): W moved the character from Z 0 to Z -6.01.
- Trial One, after the cutscene: W moved the character from X -9.00 to X -9.04,
  Z 0 to -5.16 (it stopped at the carriage wall), D to X 5.07, A to X -10.89.
- Menu CONTINUE, then Trial One: W moved the character against the wall.

Desktop keyboard movement worked in every state tested. The failure that was
reproduced was a Controls state where `controlsEnabled` and the action handler are on,
but the keyboard action bindings are unbound. That state came from reading
`PlayerModule:GetControls()` from an external probe (a second Controls instance), and a
plain `Disable(); Enable()` rebind restored movement. The same half-disabled state is
possible after any code that disables controls and does not finish re-enabling them.

## The guard

- `src/shared/MoveRule.luau`: pure rules. `keyVector`, `shouldDrive`, `needsDrive`,
  `repairAction`, `RepairInterval`, `AlignThreshold`, `MoveThreshold`.
- `src/client/Controllers/MoveGuard.luau`: bound on `RenderStep` after the character.
  It reads W/A/S/D, skips touch-only devices, scriptable cameras, an open trial card, a
  focused TextBox and a dead, anchored, sitting or platform-standing humanoid. If the
  PlayerModule is not delivering movement, it calls `humanoid:Move` camera-relative.
  Every second it checks the Controls state and calls `ctl:Disable(); ctl:Enable()`
  when the state is half-disabled. It logs `[MoveGuard]` warnings when it acts.
- `src/client/Trial/TrialHud.luau`: the touch move pad hit zone is 28 px wider on
  every side, so a thumb near the pad edge still grabs it on small phones.

## Test

`tests/moveguard.spec.luau` (run by `scripts/check.sh`): pure rules plus source checks
that the guard is bound on RenderStep and that touch input is not handled by the guard.

## Limits

Nothing here was run on a real phone. The live-client position cannot be read from the
outside; the live check is the Play log lines and the screenshots.
