# Round 122 bugfix log (BUILD 122): GFT-01 Charge, Patron pick and Lantern Ring

After round 121 (ST-01). Place `build/Place_r122.rbxlx`. `scripts/check.sh` exit 0 (ALL CHECKS PASSED). BUILD stamp = 122, pinned in `tests/trial.spec.luau`. `Config.BuildTrialTwoRework` stays `false`.

## 1. What changed

- **Charge (`src/shared/GiftData.luau`, `src/server/Trial/Combat.luau`, `Hub.luau`, `Rooms.luau`, `Snapshot.luau`, `Hud/Bars.luau`, `Hud/Refresh.luau`, `Hud/Core.luau`):** Charge is 0..100, owned by the server and stored on the trial member. It starts at 0 each trial, gains on landed baton events only, and drains nothing on its own. A cast spends the gift cost. `Snapshot` sends `charge`; the client draws a thin gold bar (44 x 4 px) inside the diamond health badge under it, not a new card, inside the badge's own rect so it stays clear of the thumb arc.
- **Patron pick (`src/shared/Progress.luau`, `Migrations.luau`, `Config.luau`, `Net.luau`, `TrialService.luau`, `MenuPanels.luau`):** three approved Patrons only: Lamplighter, Tallyman, Moth. The pick is free and saved in the hub through `Net.PickPatron` (the client sends only the Patron id). The server refuses a pick while the player is in a trial (`reason = "trial"`), validates the id, calls `Progress.choosePatron`, saves, and returns the new pick and Marks. `"none"` is the default: no active gift, normal play.
- **Gift data (`src/shared/GiftData.luau`, new):** every gift from the roadmap table as data. Each Patron has one active, one passive and one ultimate (9 rows). Two ultimate slot fillers (`Closing Account` for Tallyman, `Bright Hour` for Moth) ship as data marked `fromTable = false`; the master table lists only Last Train as an ultimate.
- **One `TrialAction` (`src/server/Services/TrialService.luau`, `Combat.luau`, `TrialData.luau`, `TrialController.luau`):** the existing `TrialAction` remote gets one new action name `Gift`. The client sends intent only (`Gift`, no value). `handleGift(player, trial)` checks trial phase, Patron pick, equipped active gift, cooldown and Charge through `GiftData.canCast`; it never reads a target, position or damage from the client. The Lantern Ring centre is the server's own root position (`root.Position.X/Z`, ground `root.Position.Y - 3.0`).
- **Lantern Ring end to end (`GiftData.luau`, `FxData.luau`, `FxKit.luau`, `EnemyBrain.luau`, `TrialEffects.luau`, `TrialHands.luau`, `TrialController.luau`, `TrialLayout.luau`, `SignalRules.luau`, `UIKit.luau`):** Lamplighter active. Plant at the feet, 40 Charge, 14 s cooldown, lives 4 s, radius 4 studs, no damage, 25% mild slow for enemies inside. The ring is 8 / 12 / 16 flat Neon gold parts on the floor from a new `LanternRing` loop recipe resolved by FxKit (no new assets). Cast plays `CUT_SFX_PA_Chime`; a `CUT_SFX_Gold_Window_Hum` loop follows the 4 s life; hands play a low kneel pose and the camera dips 0.22 studs for 0.45 s.
- **Signal panel (`src/client/Menu/MenuPanels.luau`, `TextData.luau`, `MenuUI.luau`):** the Kiosk Signal panel (`StatsPanel`, opened from KIOSK or key K) now carries the Patron picker and one gift slot beside the three stat rows on wide panels (552 x 184 visible phone sheet at 568 x 320: stat rows in a 354 px left column, 2 x 2 picker and gift slot in a 176 px right column) and stacked under the rows on portrait. `layoutStats` lays out in visible screen space (subtracts `gui.AbsolutePosition` and uses the visible height): Studio DeviceSafeInsets reports the ScreenGui origin at y -58 with size 568 x 378 on the 320 px phone, and without the offset the sheet landed at screen y -50 with its title, Patron label and close button clipped above the screen. The gift slot shows the gift name, its Patron, one plain line, cost and cooldown: `Lantern Ring // Lamplighter`, `Plant a gold ring at your feet. Enemies inside slow 25% for 4 s.`, `40 Charge // 14s cooldown`. With no pick it shows `GIFT SLOT // NONE` and `No Patron picked. No active gift; play normally.`.
- **Input (`src/shared/InputMap.luau`, `TextData.luau`, `MenuPanels.luau`, `TrialLayout.luau`):** Gift is keyboard **R** and gamepad **ButtonR3** (right stick click), touch `GIFT`; glyphs `R` / `R3` / `GIFT`. Free keys: no existing action uses R or R3. `InputMap` now has 12 actions. Keyboard hint is `LMB/F Swing Q Dodge G Flare B Heal E Search C Pack R Gift K Kiosk T Talk` (72 chars, rule five limit), gamepad hint names `R3 Gift`, Settings shows a CONTROLS section with both hint lines, and the trial HUD button shows the cost and cooldown with the same round ring treatment as the other thumb arc buttons (48 px, `GiftButton`, caption `40 14s` / `40 12s` while cooling).
- **Strain is NOT shipped:** left off with a clear place. `GiftData.Strain = { Enabled = false, PerActiveCast = 1, Threshold = 4, EnemyLifeSeconds = 20 }` records the proposal, and the hook comment sits in `Combat.handleGift` immediately after a successful active cast (charges the 1 Strain, runs the Watcher check at 4). No Strain code runs this round.

## 2. Charge table

| Event | Charge gain | Cap | Notes |
| --- | --- | --- | --- |
| Landed baton hit (not a kill) | +6 | 100 | `GiftData.addCharge(charge, "hit")` from `Combat.handleSwing` |
| Kill (baton hit that kills) | +10 | 100 | Kill branch only; it does not also add the +6 |
| Counter hit (non-kill) | +25 | 100 | Counter branch only; it does not also add the +6 |
| Passive time | 0 | 100 | No drain on its own; Charge only drops when a gift is cast |
| Cast cost | -cost | 0..100 | Lantern Ring -40; checked before spending |

- Start: 0 each trial. Cap: 100.
- Server owns `trial.charge`; `Snapshot` copies it to `TrialSnapshot.charge`; the client only draws `GiftChargeBar` / `GiftChargeFill` and writes proof attributes `HudCharge`, `HudChargeRatio`, `HudGiftId`, `HudGiftCooldown`, `HudPatronPick`.

## 3. Patron rules

- Approved names and ids only: **Lamplighter** (`lamplighter`), **Tallyman** (`tallyman`), **Moth** (`moth`), plus `none`.
- Pick at the hub kiosk (`KIOSK` button or key K opens the Signal panel). Free: no Marks are spent; Marks, clears, stats and unknown fields stay.
- Changeable in the hub only. `Net.PickPatron.OnServerInvoke` refuses while `trials[player] ~= nil` with `reason = "trial"` and leaves the save unchanged.
- Never inside a trial: the trial member locks `patronPick` and `equippedGift` when the room member is built in `Rooms.luau`.
- No pick (`none`): no active gift, no passive, no ultimate; normal play; pressing Gift says `No Patron picked. Choose one at the hub kiosk.` (server reason `patron`).
- Saving: `Progress.choosePatron(save, pick, now)` returns `(newSave?, reason)` with `reason = ""`, `"patron"` for an unknown id. Invalid or missing saved values sanitize back to `"none"`.

## 4. Gift data shape (`src/shared/GiftData.luau`)

Every gift row has the same shape:

```lua
{
  id = "lantern_ring",          -- unique id
  name = "Lantern Ring",
  patron = "lamplighter",       -- lamplighter | tallyman | moth
  type = "active",              -- active | passive | ultimate
  cost = 40,                    -- Charge cost (0 for passives)
  cooldown = 14,                -- seconds (0 for passives)
  effect = { duration = 4, radius = 4, slow = 0.25, damage = 0 },
  fx = "LanternRing",           -- FxData recipe name
  soundId = "107552034194845",  -- existing uploaded audio asset id
  soundCue = "CUT_SFX_PA_Chime",-- existing AudioData cue name
  humSoundId = "104807740138600",
  summary = "Plant a gold ring at your feet. Enemies inside slow 25% for 4 s.",
  fromTable = true,
}
```

All nine rows shipped this round:

| Patron | Type | Gift | Cost | Cooldown | Effect summary | FX recipe | Sound cue (id) | From table |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Lamplighter | active | Lantern Ring | 40 | 14 s | duration 4 s, radius 4, slow 0.25, damage 0 | LanternRing | CUT_SFX_PA_Chime (107552034194845) + hum CUT_SFX_Gold_Window_Hum (104807740138600) | yes |
| Lamplighter | passive | Warm Return | 0 | 0 | allyBandageSpeedup 0.4 | WarmReturn | SFX_Sys_Reward_01 (126793123862168) | yes |
| Lamplighter | ultimate | Last Train | 100 | 0 | oncePerRun, windUp 0.6, damageMultiplier 4, staggersLane, cannotFinishBossPhase | LastTrain | CUT_SFX_Tunnel_Rush (119313644191369) | yes |
| Tallyman | active | Red Entry | 50 | 12 s | hits 3, repeatRatio 0.5, markDropsOnHit | RedEntry | CUT_SFX_Window_Type (96311550524296) | yes |
| Tallyman | passive | Compound Interest | 0 | 0 | interval 8, bonusPerTick 0.05, maxBonus 0.25 | CompoundInterest | UI_Click (138710065999510) | yes |
| Tallyman | ultimate | Closing Account | 100 | 0 | oncePerRun, damageMultiplier 2, stagger 1.5 | ClosingAccount | CUT_SFX_Crack (123733201769741) | no (slot filler) |
| Moth | active | False Light | 35 | 16 s | duration 3, lures, staggerOnEnd | FalseLight | SFX_Moth_Wings (107846615294313) | yes |
| Moth | passive | Dust Step | 0 | 0 | slow 0.2, slowDuration 1, puffs 6 | DustStep | SFX_Swing_01 (95640847714045) | yes |
| Moth | ultimate | Bright Hour | 100 | 0 | oncePerRun, duration 4, stagger 2 | BrightHour | SFX_Moth_Wings (107846615294313) | no (slot filler) |

Pure helpers on `GiftData`: `normalizePick`, `hasPatron`, `activeFor`, `passiveFor`, `ultimateFor`, `find`, `addCharge`, `spendCharge`, `canCast(state) -> (ok, reason)` with reasons `state | patron | gift | cooldown | charge`, and `speedScale(rings, x, z, now)` returning 0.75 inside a live ring (rings never stack).

## 5. Lantern Ring numbers

| Number | Value |
| --- | --- |
| Patron / type | Lamplighter / active |
| Charge cost | 40 |
| Cooldown | 14 s |
| Ring lifetime | 4 s |
| Ring radius | 4 studs (flat X/Z circle, inclusive edge) |
| Slow | 25% inside (`speedScale = 0.75`, no stack) |
| Damage | 0 |
| Plant position | server root X/Z, floor Y = root.Position.Y - 3.0 |
| Recipe | `LanternRing` loop in `FxData`: 8 / 12 / 16 flat Neon gold parts on LOW / MEDIUM / HIGH; thickness 0.16, length 0.85, height 0.06, alpha 0.9, pulse 0.14, spin 0.35 rad/s |
| Sounds | cast `CUT_SFX_PA_Chime` (107552034194845); hum loop `CUT_SFX_Gold_Window_Hum` (104807740138600) for the ring life |
| Client feel | low kneel pose 0.5 s in `TrialHands`; camera dip 0.22 studs over 0.45 s |
| Enemy log | `[Gift] enemy=<id> kind=<kind> insideRing=<true/false> speedBase=<n> speedNow=<n> slow=0.25` on each inside/outside transition |

Refusal logs: `[Gift] refused player=<name> reason=<state|patron|gift|cooldown|charge> pick=<pick> charge=<n> cooldownLeft=<s>`. Cast log: `[Gift] cast player=<name> gift=lantern_ring chargeBefore=<n> chargeAfter=<n> cost=40 cooldown=14 ringLife=4 slow=0.25 radius=4 ringId=<n>`.

## 6. Save shape v7

```lua
{
  version = 7,
  -- v6 fields stay in place (chapter, checkpoint, marks, health, gifts,
  -- unlockedChapters, savedAt, patron, kiosk, purseGranted, bestClearSeconds,
  -- clearCount, patronMarkHeld, trialOneCleared, trialTwo*, trialThree*,
  -- patronCarried, lastResult, freeCarry, trials, records, pages,
  -- stats = { health, speed, recovery }),
  patronPick = "none", -- "none" | "lamplighter" | "tallyman" | "moth"
  -- unknown profile and progress fields are copied through unchanged
}
```

- `Config.DataStoreVersion = 7`, `Progress.Version = 7`, `Migrations.VERSION = 7`.
- `Progress.empty().patronPick = "none"`. `Progress.sanitize` maps missing/unknown values to `"none"` and keeps a valid id.
- `Migrations.v6ToV7` adds `patronPick = "none"` when absent and runs `Progress.sanitize`; it keeps Marks, clears, trials, records, pages, stats (`health`, `speed`, `recovery` levels 0..5), gifts, and unknown profile/progress fields, including unknown keys inside `stats`.
- `Progress.choosePatron` stamps `savedAt` and returns `(newSave?, reason)`; `"none"` is accepted to clear the pick.

## 7. Tests and build

- New `tests/round122.spec.luau` (added to `scripts/check.sh`): Charge gain on hit 6 / kill 10 / counter 25, cap 100, no passive drain, spend cost; Patron words/ids only, none means no gift; nine gift rows with every field, one active + passive + ultimate per Patron; Lantern Ring numbers and FxKit ring counts 8/12/16; Strain placeholder off; refused cast when Charge short (`charge`), during cooldown (`cooldown`), with no Patron (`patron`), outside Active (`state`), wrong equipped gift (`gift`); enemy inside ring at 0.75, edge slowed, outside 1.0, expired 1.0, no stack; v6 -> v7 migration sets `patronPick = "none"` and keeps Marks 879, clears, stats, gifts, records, unknown fields; sanitize and `choosePatron` rules; Gift R / ButtonR3 and glyphs; gift button 48 px and clean layout at 568x320, 568x276, 390x844 and desktop; HUD bar/round button wiring; server authority wiring (hit/kill/counter gains, canCast/spend, server root cast, intent-only action, hub-only save, speedScale log, snapshot fields, Signal panel, FX loop/kneel, check.sh run).
- Existing specs updated: `tests/round117.spec.luau` 12 actions, Gift R / R3, new KeyHints string; `tests/trial.spec.luau` BUILD 122 and layout Gift button clears all screens; `tests/round120.spec.luau` and `tests/round121.spec.luau` BUILD/version pins to 122 / 7; `tests/progress.spec.luau` and `tests/profile.spec.luau` schema version pins to 7; `tests/text.spec.luau` KeyHints line is 72 chars.
- Layout fixes found while testing: touch Gift button placed at 48 px in the arc, desktop Gift button lifts one row on narrow windows so it never overlaps STRIKE; Signal panel uses a 2 x 2 picker in the right column on 552 px wide panels and stacks on portrait. Studio proof found the DeviceSafeInsets origin offset (ScreenGui at 0, -58 and 568 x 378 on the 320 px device); `layoutStats` now positions the sheet in visible screen space so `Stats.panelRect(568, 320)` = 552 x 184 lands at absolute 8, 8 (bottom 192, clear of both 120 px thumb arcs starting at 200).
- `bash scripts/check.sh`: **exit 0, ALL CHECKS PASSED** (stylua, selene, rojo sourcemap, luau-lsp analyze, all Lune specs including `round122.spec`, Rojo build, performance budget). `build/Place_r122.rbxlx` built from final source.

## 8. Studio proof

Run on `build/Place_r122.rbxlx` in Studio Play, Small phone 568x320 landscape (Studio viewport 568 x 378 including the 58 px top inset; visible game area 568 x 320). Dev flag `true`. The local file has no place ID, so the session save used the memory fallback (`[Save] source=memory fallback ... You must publish this place to the web to access DataStore.`); no script errors.

- **Signal panel (hub):** KIOSK opened `StatsPanel` at absolute `8, 8`, size `552 x 184`; `onScreen=true`, `clearRows=true` (last stat row right edge 366 < picker left 376), `clearPanel=true` (picker right 552 <= panel right 560, cost bottom 191 <= panel bottom 192). Picker is 2 x 2, 86 x 44 each at x 376/466, y 51/97; the gift slot is at x 376, y 153..191. Before pick: `GIFT SLOT // NONE`. Click `LAMPLIGHTER`: `Patron saved: Lamplighter.`, slot shows `Lantern Ring // Lamplighter`, `Plant a gold ring at your feet. Enemies inside slow 25% for 4 s.` (TextBounds 170 x 14, fits the 176 x 17 label), `40 Charge // 14s cooldown`. Snapshot: `%TEMP%/shots13/r122_panel_after.png`.
- **Trial start HUD:** `HudPatronPick=lamplighter`, `HudGiftId=lantern_ring`, `HudCharge=0`, `HudGiftCooldown=0.00`; `GiftButton` visible 48 x 48 at 320, 209, caption `40 14s`; `GiftChargeBar` 44 x 4 at 74, 49 inside `HealthBadge` 72, 12 48 x 44; `FxFireParts=0`.
- **Short Charge refusal:** pressing Gift at Charge 0 logged `[Gift] refused player=redzsz_14 reason=charge pick=lamplighter charge=0 cooldownLeft=0.00` and showed toast `Lantern Ring needs 40 Charge.` (the placeholder bug from the earlier draft was fixed before this run). `HudCharge` stayed 0.
- **Charge and cast:** bot landed swings with the plain baton in Trial One until `HudCharge=47` (hit 6 / kill 10 / counter 25 rules in `GiftData.addCharge`; charge bar fill 21 px); cast Gift: server log `[Gift] cast player=redzsz_14 gift=lantern_ring chargeBefore=47 chargeAfter=7 cost=40 cooldown=14 ringLife=4 slow=0.25 radius=4 ringId=1`. Charge drop **47 -> 7 (-40)**; `HudGiftCooldown=13.77` right after cast; toast `Lantern Ring planted. 40 Charge spent. Ring holds 4 s.`; charge bar fill fell to 3 px.
- **Cooldown refusal:** second Gift at cooldown left 13.40 logged `[Gift] refused player=redzsz_14 reason=cooldown pick=lamplighter charge=7 cooldownLeft=13.40`; toast `Lantern Ring is cooling down.`; Charge stayed 7.
- **Ring lifetime:** `FxFireParts=16` (high tier ring count) from t=0.15 s after cast (cooldown 13.98) through t=3.86 s (cooldown 10.28), first zero at t=4.11 s (cooldown 10.06). Observed span: wall 3.96 s, cooldown-derived 3.92 s; expiry at cooldownLeft 10.06 = 3.94 s spent, matching the 4 s life. HUD cooldown counted down 13.77 -> 9.82 and gift caption `40 14s` -> `40 10s`.
- **Slow inside vs outside:** enemies inside the ring logged `[Gift] enemy=7 kind=Silt insideRing=true speedBase=8.00 speedNow=6.00 slow=0.25` and Moth `speedBase=11.00 speedNow=8.25 slow=0.25` (7 enemies inside); after expiry the same enemies logged `insideRing=false speedNow=8.00` and `11.00` (7 outside). No damage: Charge stayed 7 and all 7 enemies were still alive at expiry.
- **Save note:** Patron pick stayed Lamplighter across menu and a second trial in the same session (`Patron saved`, HUD attr carried). Persisting `patronPick` to a real DataStore row and the v6 -> v7 migration on a live row were not driven in Studio because the local place uses memory fallback; both are covered by `tests/round122.spec.luau` (Marks 879, clears, stats, gifts, records, unknown fields kept).

## 9. Publish and live stamp

- `build/Place_r122.rbxlx` built from final source after the panel offset fix; `bash scripts/check.sh` exit 0, ALL CHECKS PASSED.
- Published BUILD 122 from Studio UI to place `72188282576032` (`universeId 10795591317`); `list_roblox_studios` reports `persistedToCloud: true`, `placeId 72188282576032`, and the Studio Edit DataModel reports `place=72188282576032 game=10795591317`.
- Live join of `roblox://placeId=72188282576032` read **BUILD 122** at 1280x901 and 1920x1080; stacked stamp crop: `~/Pictures/v122_stamp_both_sizes.png`.
- `Config.BuildTrialTwoRework` stays `false`; `GiftData.Strain.Enabled` stays `false`.

## Weakest thing a player would notice

Picking Tallyman or Moth shows a live gift button with that Patron's cost and cooldown (for example `50 12s` / `35 16s`), but the active gift behaviour is not wired yet, so pressing Gift with enough Charge gets the refusal `Red Entry is not wired yet.` / `False Light is not wired yet.`. Only Lamplighter's Lantern Ring casts this round.
