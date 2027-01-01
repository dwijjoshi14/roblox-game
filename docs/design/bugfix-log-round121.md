# Round 121 bugfix log (BUILD 121): ST-01 hub Stats and save schema v6

After round 120 (TRL-02). Place `build/Place_r121.rbxlx`. `scripts/check.sh` exit 0 (ALL CHECKS PASSED). BUILD stamp = 121, pinned in `tests/trial.spec.luau`. `Config.BuildTrialTwoRework` stays `false`.

## 1. What changed

- **Stats rules (`src/shared/Stats.luau`, new):** three lines only, `health`, `speed`, `recovery`. Five steps per line (`MaxLevel = 5`). Costs `{ 40, 80, 140, 220, 320 }` Marks; no other currency and no levels. Base stats are unchanged at level 0: max health 100, walk speed 24 (`Anim.Player.Run.Speed`), dodge cooldown 0.90 s, bandage time 1.00 s (`TrialData.Bandage.Time`, added as 1.0 for the existing 1 s bandage gate). Trial One stays 1:30 (90 s) and the new-player balance numbers do not move. `Stats.trialValues(def, levels)` returns the four server numbers; `Stats.preview` feeds the panel copy; `Stats.panelRect` / `Stats.thumbArcs` own the phone layout rule.
- **Save schema v6 (`src/shared/Progress.luau`, `src/shared/Migrations.luau`, `src/shared/Config.luau`):** `Config.DataStoreVersion = 6`, `Progress.Version = 6`, `Migrations.VERSION = 6`. `Progress.empty()` starts `stats = { health = 0, speed = 0, recovery = 0 }`. `Stats.sanitize` clamps levels 0..5 and keeps unknown keys inside `stats`. `Migrations.v5ToV6` sets the three levels to zero and runs `Progress.sanitize`, so Marks, clears, unlocks, kiosk goods, pages and unknown profile/progress fields load unchanged. `Progress.buyStat(save, line, now)` returns `(newSave?, reason)` with reasons `""`, `"marks"`, `"max"`, `"line"`; `mergeRecovered` keeps the higher level per line.
- **Server owns the numbers (`src/server/Services/TrialService.luau`, `src/server/Trial/Rooms.luau`, `Snapshot.luau`, `Combat.luau`, `MoveCheck.luau`, `Hub.luau`, `DevCommands.luau`):** new `Net.BuyStat` RemoteFunction (`Config.Remotes.BuyStat = "BuyStat"`, limit 6/s). The client sends only the line name. The server validates line, level and cost through `Progress.buyStat`, spends the Marks, writes the save (`DataService.save`), and returns `{ ok, reason, stats, marks, level, cost }`. Room members are built with `Stats.trialValues(def, progress.stats)`; landing and respawn set the character's max/current health to `trial.maxHealth`. `Combat` uses `trial.dodgeCooldown`, `trial.bandageTime` and `trial.maxHealth`; `TrialLogic.canDodge` takes the cooldown; `MoveCheck` allowance uses `trial.walkSpeed`. `Snapshot` sends `maxHealth`, `walkSpeed`, `dodgeCooldown` and `bandageTime` every snapshot.
- **Client trial uses server values (`TrialController.luau`, `TrialBody.luau`, `Hud/Core.luau`, `Hud/Bars.luau`, `Hud/Layout.luau`, `Hud/Refresh.luau`):** the controller mirrors the snapshot numbers, passes `dodgeCooldownNow` to `TrialLogic.canDodge`, and calls `body:setRunSpeed(walkSpeedNow)`; `TrialBody` scales walk and run top speed by `walkSpeed / 24` (clamped 1..2) and restores base on stop. The HUD shows `MAX <hp>` beside the diamond badge and a `StatsLine` under the top bar with the real numbers: `HP {hp}/{max}  WALK {walk}  DODGE {dodge}s  BAND {band}s` (walk two decimals). Dodge and bandage cooldown rings use the real durations. Refreshed each snapshot; `Refresh` also sets `HudMaxHealth`, `HudWalkSpeed`, `HudDodgeCooldown` and `HudBandageTime` attributes for proof reads.
- **Hub Stats panel (`src/client/Menu/MenuPanels.luau`, `MenuUI.luau`, `TextData.luau`, `MenuData.luau`, `Config.Keybinds`):** opened from the new secondary `KIOSK` button in the menu and from key `K` (`Config.Keybinds.Stats = Enum.KeyCode.K`, same key as InputMap Kiosk; InputMap still has exactly 11 actions). Signal kit panel (`UIKit.panel`, `UIKit.button`, Theme type scale, `Theme.Motion` fade). Header `STATS`, subtitle `MARKS BUY UPGRADES`, Marks total beside the 44x44 close button. Three 44 px rows, each with a diamond badge holding the level, stat name, exact next-step preview (`MAX HP 100 -> 110`, `WALK 24.00 -> 25.44`, `DODGE 0.90 -> 0.86s  BANDAGE 1.00 -> 0.95s`), five 10x10 square pips, and a 104x44 buy button. Gold stroke when the next step is affordable, muted cyan stroke when not. First tap arms `CONFIRM {cost}` for 4 s; second tap invokes `Net.BuyStat` with the line only. Success updates levels/Marks/previews, plays a short gold `PipPulse` on the pip that fills, and pulses the badge number by UIScale 1.35 -> 1. Short Marks shows one plain line: `Not enough Marks.`; level 5 shows `MAX` and `Highest step.`; unknown/no result shows `Not enough Marks.`.
- **Phone layout:** `Stats.panelRect(568, 320)` = `{ x = 8, y = 8, w = 552, h = 190 }`, bottom 198, clear of both 120x120 bottom thumb arcs (start y 200). Every touch target is 44 px or more (close 44x44, buy buttons 104x44, rows 44). In landscape the rows sit on one line each; in portrait the sheet uses `{ x = 8, y = center, w = w - 16, h = 360 }`.

## 2. Cost table and what each step does

Marks are the only spend. Costs are per line, identical for Health, Speed and Recovery.

| Step (level) | Cost (Marks) | Total spent | Health max hp | Speed walk speed | Recovery dodge cooldown | Recovery bandage time |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | 40 | 40 | 110 | 25.44 | 0.864 s (shown 0.86 s) | 0.95 s |
| 2 | 80 | 120 | 120 | 26.88 | 0.828 s (shown 0.83 s) | 0.90 s |
| 3 | 140 | 260 | 130 | 28.32 | 0.792 s (shown 0.79 s) | 0.85 s |
| 4 | 220 | 480 | 140 | 29.76 | 0.756 s (shown 0.76 s) | 0.80 s |
| 5 | 320 | 800 | 150 | 31.20 | 0.720 s (shown 0.72 s) | 0.75 s |

- Health: `+10` max hp per step on base 100 (`100 + 10 * level`).
- Speed: `+6%` walk speed per step on base 24 (`24 * (1 + 0.06 * level)`); scales the client walk/run top speed and the server `MoveCheck` allowance for that trial.
- Recovery: `-4%` dodge cooldown per step on base 0.90 s (`0.90 * (1 - 0.04 * level)`) and `-5%` bandage time per step on base 1.00 s (`1.00 * (1 - 0.05 * level)`).
- All costs total 800 Marks per line, 2400 for all three lines. Panel previews round to two decimals; the server math keeps full float precision and the trial HUD shows walk speed to two decimals and dodge/bandage to two decimals.

## 3. Save shape v6

```lua
{
  version = 6,
  -- existing v5 fields stay in place (chapter, checkpoint, marks, health,
  -- gifts, unlockedChapters, savedAt, patron, kiosk, purseGranted,
  -- bestClearSeconds, clearCount, patronMarkHeld, trialOneCleared,
  -- trialTwo*, trialThree*, patronCarried, lastResult, freeCarry,
  -- trials, records, pages),
  stats = { health = 0, speed = 0, recovery = 0 }, -- each level 0..5
  -- unknown profile and progress fields are copied through unchanged
}
```

- `Progress.sanitize` accepts any old table, fills missing fields, clamps `stats` levels to 0..5, and keeps unknown keys inside `stats` and outside it.
- `Migrations.migrateProfile` runs every version below 6 in order; the new `v5ToV6` sets `stats` to zeros through `Progress.sanitize`. A v5 save loads with the same Marks and clears.
- `Progress.buyStat` sanitizes, rejects an unknown line (`"line"`), rejects level 5 (`"max"`), rejects Marks below the cost (`"marks"`), then deducts the cost, increments the line, stamps `savedAt` and returns the new save.

## 4. Tests and build

- New `tests/round121.spec.luau` (added to `scripts/check.sh`): three lines only; cost table 40/80/140/220/320; cost nil at cap; buy 1..5 reaching level 5 and spending 800; level cap refusal and unchanged save; short Marks refusal with save untouched; exact 40 Marks purchase; base stats unchanged (max 100, walk 24, dodge 0.90, bandage 1.00, Trial One clock 90 s); every step effect at levels 0..5; dodge cooldown check 0.864 vs 0.90; v5 -> v6 migration sets zero stats and keeps Marks, clears, unlocks, kiosk goods, gifts, pages and unknown fields; unknown stat keys kept; server wiring (Rooms/Stats.trialValues, Snapshot fields, Combat per-trial numbers, MoveCheck walk speed, TrialService BuyStat validates and saves, client line only); client wiring (TrialController snapshot, TrialBody setRunSpeed, HUD real numbers/attributes/StatsLine); panel look (Signal kit, badge, pip pulse, confirm, refusal, gold/muted strokes, KIOSK + K); panel geometry at 568x320 clears both thumb arcs, touch targets 44 px; BUILD 121 pin and Trial Two flag off.
- Existing specs updated: `tests/progress.spec.luau` and `tests/profile.spec.luau` version pins to 6 (profile harness loads Stats, Anim, Ease); `tests/trial.spec.luau` and `tests/round120.spec.luau` BUILD pin to 121.
- `bash scripts/check.sh`: **exit 0, ALL CHECKS PASSED** (stylua, selene 0 warnings, rojo sourcemap, luau-lsp analyze, all Lune specs including `round121.spec`, Rojo build, performance budget). `build/Place_r121.rbxlx` built from the final source.
- One UI polish after the first Studio look: the Marks label in the Stats header was right-aligned past the panel edge and clipped; it is now anchored to the right edge left of the close button, so `MARKS 999` shows in the header. The trial HUD walk number was one decimal; it now prints two decimals (`WALK 25.44`).

## 5. Studio proof

Studio Play on `build/Place_r121.rbxlx` (cloud-linked, DataStore live), Small phone 568x320 device in `LandscapeLeft` (viewport 568x378), no dev grant; save loaded with `[Save] source=DataStore marks=999 cleared=6 ... error=none`. Real purchase flow used the live save's Marks.

| Step | What was done | Real numbers seen |
| --- | --- | --- |
| Base Trial One | Menu `ENTER THE LINE` with stats 0/0/0; read player attributes, HUD text and the character Humanoid on client and server. | `HudMaxHealth=100.00 HudWalkSpeed=24.00 HudDodgeCooldown=0.900 HudBandageTime=1.000`; client humanoid `MaxHealth=100.0 Health=100.0 WalkSpeed=16.00`; server humanoid `MaxHealth=100.0 Health=100.0`. |
| Hub Stats panel | Clicked `KIOSK`, then closed with `X` and reopened with key `K`. | Panel visible 552x190 at the top band; `MARKS 999`; rows `HEALTH MAX HP 100 -> 110`, `SPEED WALK 24.00 -> 25.44`, `RECOVERY DODGE 0.90 -> 0.86s  BANDAGE 1.00 -> 0.95s`; badge `0`; 5 empty pips per row; buttons `BUY 40` 104x44, close `X` 44x44; all three rows gold stroked at 999 Marks (`~/Pictures/v121_panel_kiosk.png`). Keyboard `K` opened it after close (`vis=true`). |
| Buy Health | Clicked `BUY 40` once, saw `CONFIRM 40`, clicked again. | First tap only armed (`CONFIRM 40`, Marks still 999, level 0). Second tap: filled pips 1, `PipPulse` 1 during the gold pulse, badge UIScale read 1.07 mid-pulse, badge `1`, Marks 959, next `MAX HP 110 -> 120`, button `BUY 80` (`~/Pictures/v121_after_health.png`). |
| Buy Speed and Recovery | Same two-tap flow on each line. | All three rows reached level 1 and one filled pip; Marks 879 (999 - 40 - 40 - 40); next lines `MAX HP 110 -> 120`, `WALK 25.44 -> 26.88`, `DODGE 0.86 -> 0.83s  BANDAGE 0.95 -> 0.90s`; buttons `BUY 80`. |
| Upgrade Trial One | Closed panel, clicked `ENTER THE LINE`, read client/server after teleport into Trial One. | Attributes `HP=110.00 WALK=25.44 DODGE=0.864 BAND=0.950`; client humanoid `MaxHealth=110.0 Health=110.0 WalkSpeed=16.96` (16 * 1.06); server humanoid `MaxHealth=110.0 Health=110.0`; HUD `StatsLine=[HP 110/110  WALK 25.44  DODGE 0.86s  BAND 0.95s]`, `HealthMax=[MAX 110]` (`~/Pictures/v121_trial_upgraded.png`). Final build re-read the same: `StatsLine=[HP 110/110  WALK 25.44  DODGE 0.86s  BAND 0.95s]`, `HealthMax=[MAX 110]`. |
| Rejoin from save | Stopped Play and started Play again on the cloud-linked place. | Load line `[Save] source=DataStore marks=879 cleared=6 ... error=none`; Stats panel data after rejoin: levels `1 / 1 / 1`, `MARKS 879`, filled pips 1 each, next `MAX HP 110 -> 120`, `WALK 25.44 -> 26.88`, `DODGE 0.86 -> 0.83s  BANDAGE 0.95 -> 0.90s`, `BUY 80`. Levels and Marks came back from the save; unknown auth/v5 migration is covered by specs and was not driven against a live v5 DataStore row. |

## 6. Publish and live stamp

- Published BUILD 121 from Studio (`File -> Publish to Roblox -> MERIDIAN -> Overwrite -> Grant Permissions and Publish`); `list_roblox_studios` reports `persistedToCloud: true`, `placeId: 72188282576032`, `universeId: 10795591317`.
- Live join of place `72188282576032` read **BUILD 121** at 1280x901 and 1920x1080 (`~/Pictures/v121_stamp_both_sizes.png`).

## Weakest thing a player would notice

On the 568 wide phone the trial HUD stats line is 8 px mono under the top bar, so the exact numbers are easy to miss during a fight; the big visible cues are still the diamond badge max and the faster walk/cooldown rings. Buying also takes two taps with a 4 s confirm window that resets if the player hesitates.
