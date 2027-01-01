# Round 119 bugfix log (BUILD 119): VFX-01 FxKit, FxData and Effects Quality

After round 118 (UI-01). Place `build/Place_r119.rbxlx`. `scripts/check.sh` exit 0 (ALL CHECKS PASSED). BUILD stamp = 119, pinned in `tests/trial.spec.luau`.

VFX-01 only, plus the round 118 announcement carry-over. One data sheet `src/shared/FxData.luau` now describes every combat effect as stages and one pooled runner `src/client/Fx/FxKit.luau` draws them. Hit, heavy hit, kill, dodge, counter, hurt, flare and flare-caught are routed through the kit. No asset ids were added; sound entries are cue names already present in `src/shared/AudioData.luau`.

## Kit inventory

- **`src/shared/FxData.luau` (pure data, no Roblox globals):**
  - `FxData.Colors`: locked palette tokens Gold `FFC857`, Cold `7FB8FF`, Night `05080F`, Enamel `0F384C`, Danger `FF3B4E`, plus effect tokens White `FFF4D6`, Warm `FFB347`, Orange `FF8A3D`, DustGold `D8B36A`, Mist `9CC8FF`, Smoke `6F7F94`.
  - `FxData.Budget`: fixed per-tier part cap, burst cap and shake scale.
  - `FxData.Recipes`: Baton1, Baton2, Baton3, Hit, HeavyHit, Kill, Dodge, Counter, Hurt, Flare, FlareCaught, ColdArc, OrangeBurst, Gift, CoreCut, WardenSpawn and Tell. Each recipe is a list of stages with start time, duration, draw kind (`part`, `emitter`, `highlight`, `overlay`), shape, colour token, size/alpha curve, count per tier, optional hold/lag/span/width/thick/speed/radius/gravity, sound cue, hitstop and camera kick.
  - `resolve(name, tier)`, `recipePartCount(name, tier)`, `sameTimings(a, b)`, `normalizeTier`, `budget(tier)` and the run ledger helpers `newLedger`, `configureLedger`, `resetRun`, `resetPool`, `allowBurst`, `acquirePart`, `releasePart`, `noteCreated`. `fixed = true` recipes (Hurt and Tell) bypass the burst cap so readable feedback never drops.
  - **Tell is fixed on every tier:** same stage count, size and timing on LOW, MEDIUM and HIGH. `TrialEnemyAnim.luau` is untouched and does not read EffectsQuality, FxKit or qualityScale.
- **`src/client/Fx/FxKit.luau` (pooled runner):**
  - Creates one folder `workspace.TrialFxPool` with attributes `FxQuality` and `FxMaxParts`; pooled parts are `FxPoolPart<N>`, pooled emitters are child `ParticleEmitter`s on those parts.
  - Never creates more slots than the tier cap; overflow requests are counted as `dropped` by the ledger, not leaked. Parts are parked at `CFrame.new(0, -30, 0)` and reused.
  - Active entries auto-release on their own deadline every `update(dt)` and on a `task.wait(0.5)` safety timer. `clear()` runs on that timer when stopped and on `Players.LocalPlayer.CharacterAdded`. `stop()` clears active entries and destroys the whole `TrialFxPool` folder, so no FX part stays in the workspace after a trial. `destroy()` disconnects the character connection and removes the folder.
  - Arc trail sampling lives in the kit (`arcTrailPoint`, `sampleTrail`), using the live baton tip and pooled neon blocks.
  - Rings are drawn from eight pooled neon dashes so they read as hollow rings; each dash takes a slot from the same cap.
  - Overlay hooks let TrialEffects keep its 2-frame gold body highlight (`Highlight`), red bearing hurt edge and counter mark without duplicating them.
- **Routing in `src/client/Trial/TrialEffects.luau`:**
  - `startArc(swingIndex)` plays Baton1/Baton2/Baton3 through FxKit using `batonTip`; `impactFx` plays Hit/HeavyHit, `spawnBurst` plays Kill, counter plays Counter; Dodge uses `data.dodgeX/dodgeZ` and `TrialData.Dodge.Distance`; Hurt and Flare route through `fxKit:play("Hurt"/"Flare")`; FlareCaught plays per caught enemy.
  - Camera offset is multiplied by `fxKit:getShakeScale()`; heavier kick comes from `TrialFeedback.requestKick` with each recipe's kick. Hitstop stays 50 ms (`TrialData.Feedback.HitstopHit = 0.05`).
  - `setQuality(level)` sets the kit tier; `stop()` and `destroy()` stop and remove the folder. The old arc/spark pools were removed; the dust pool remains for Loam footfall, Warden and break puffs.
  - Old `TrialFxPool` name, `startArc`, `impactFx`, `spawnBurst` and `counterMark` hooks remain so existing source checks keep working.
- **Cosmetic only:** the server still sends event and position. No damage, reward, tell or server combat code was changed.

## Recipes and look

Times in seconds. Counts are LOW / MEDIUM / HIGH; `0` drops that stage on that tier.

| Recipe | Stages | Low / Med / High counts | Time | Notes |
| --- | --- | --- | --- | --- |
| Baton1 / Baton2 | gold arc (White core on higher), tip spark | arc 1/2/3, spark 1/2/3 | 0.12 | kick 0.0035 / 0.12 s, `SFX_Swing_01` |
| Baton3 | wind-up glint, wide overhead arc, gold floor dust | glint 1/1/1, arc 1/2/3, dust 0/4/6 | wind-up 0.18, arc 0.18, dust 0.45 | dust colour DustGold, radius 2.2 |
| Hit | 2-frame gold highlight, sparks, warm orb | sparks 3/4/6, orb 1 | highlight 2/60, sparks 0.26, orb 0.13 | 6 sparks on HIGH, hitstop 0.05, kick 0.011 / 0.16 s |
| HeavyHit | highlight, sparks, warm orb, orange ground ring | sparks 4/5/6, ring 0/1/2 | ring 0.34, hold 0.06 | orange burst variant |
| Kill | highlight, sparks, white orb, orange ring, mist, mist emitter | sparks 3/4/6, ring 0/1/2, mist 0/6/10, emitter 0/1/1 emit 0/8/14 | mist 0.04 for 0.50 | body scatter stays; cold mist folds inward |
| Dodge | gold trail, dust | trail 2/4/6, dust 0/3/4 | trail 0.24, dust 0.40 | distance = `TrialData.Dodge.Distance` |
| Counter | gold ring snap, white sparks, counter mark | ring 1, sparks 0/1/2, overlay 1 | ring 0.25, hold 0.08 | 80 ms hold, kick 0.022 / 0.20 s |
| Hurt | red bearing overlay | overlay 1/1/1 (`fixed`) | 0.40 | same on every tier, kick 0.015 / 0.24 s |
| Flare | burst core, cold arc ring, sparks, smoke emitter, orange dust | ring 1/1/2, sparks 4/8/12, smoke 0/1/2 emit 0/10/16, dust 0/3/5 | core 0.22, ring 0.28, dust 0.35, smoke 0.60 | cold blue arc + orange ground burst; kick 0.018 / 0.32 s |
| FlareCaught | one spark per caught enemy | 1/1/2 | 0.22 | |
| ColdArc / OrangeBurst | named reference variants | ColdArc 1/2/3; OrangeBurst ring 0/1/2, dust 0/4/6 | 0.16 / 0.34-0.40 | available in FxData for flare and heavy hits |

## Budget numbers

| Tier | Pooled FX parts cap | Bursts per second | Shake scale |
| --- | --- | --- | --- |
| LOW | 40 | 4 | 0.45 |
| MEDIUM | 52 | 6 | 0.72 |
| HIGH | 60 | 8 | 1.00 |

LOW is under the brief ceiling (at most 60 parts alive, 4 bursts per second). The ledger caps actual pool slots and actual part acquisitions; rings spend eight slots, so the cap still holds.

## What each tier drops

- **LOW:** 1 arc blade and no white core on swings; 1 tip spark; Baton3 wind-up glint and 1 wide arc, **no gold floor dust ring**; 3 hit sparks and 3 kill sparks; no dodge dust (2 trail pieces); no orange ground bursts (HeavyHit, Kill and OrangeBurst ring count 0); **no kill mist and no mist emitter**; no Flare smoke or orange dust, one cold arc ring and 4 sparks; no counter sparks; 0.45 shake; bursts over 4/s dropped. Hurt and Tell are unchanged.
- **MEDIUM (phone default):** 2 arc blades with white core, 4 hit/kill/heavy sparks, 4 trail pieces plus 3 dust, Baton3 4 dust pieces, 1 orange ground ring, Kill 6 inward mist parts + 1 emitter (8 particles), Flare 1 smoke emitter (10 particles) + 3 orange dust, 1 cold arc ring, 8 Flare sparks, 1 counter spark; 0.72 shake.
- **HIGH (computer default):** 3 arc blades with white core, 6 hit/heavy/kill sparks, 6 trail pieces + 4 dust, Baton3 6 dust pieces, 2 orange ground rings, Kill 10 inward mist parts + 1 emitter (14 particles), Flare 2 smoke emitters (16 particles) + 5 orange dust, 2 cold arc rings, 12 Flare sparks, 2 counter sparks; 1.0 shake.
- Timings, wind-up, holds and recipe structure are identical on all three tiers; only counts and the dropped pieces change.

## Announcement fix at 568 x 320

- `src/shared/SignalRules.luau`: `AnnouncementCard` and `announcementCardRect(W, H)`. On a landscape phone (`W < 700 and W > H`) the card is `x = 6`, `y = 42`, `w = clamp(floor(W * 0.44), 200, 250)`, `h = 68`.
- At 568 x 320 the card occupies x 6..256, y 42..110. The right thumb arc buttons are Dodge x 373..465, y 118..182 and Flare x 486..546, y 153..213, so both are clear from the moment the trial starts. `SignalCard.luau` uses this rect and title width.
- Desktop keeps the centred card layout.

## Specs

`tests/round119.spec.luau` (added to `scripts/check.sh`) covers:
- fixed positive tier caps at or under 60 and LOW bursts at 4/s; ledger overflow drops instead of leaking; quality change reconfigures the ledger cap;
- 10 trial restart cycles with pool acquire/release and stop cleanup: no growth in ledger live/created counts and no leftover `TrialFxPool` parts in the simulated workspace;
- LOW recipe part count is less than HIGH for Baton1/2/3, Hit, HeavyHit, Kill, Dodge, Counter and Flare; rings and mist drop by count 0 on LOW without timing changes; `sameTimings` across tiers;
- Tell recipe is identical on every tier and `TrialEnemyAnim.luau` does not read EffectsQuality/FxKit/qualityScale;
- Effects Quality reaches the kit (`TrialController` resolves and calls `fx:setQuality`, `TrialEffects` forwards `setQuality`, shake scale read, FxQuality/FxMaxParts attributes);
- look sheet checks: Baton 1/2 white core and tip spark, Baton 3 0.18 s wind-up and gold dust, Hit 6 sparks + 2-frame highlight + 50 ms hitstop, small kick vs heavy/counter, Kill 0.5 s cold inward mist, Dodge trail/dust, Counter 80 ms hold, Hurt 0.4 s bearing overlay, cold arc + orange burst variants, Flare uses coldArc, route strings, sound cues exist in `AudioData`, no `rbxassetid` in FxData/FxKit, AnnouncementCard rect clear of Dodge/Flare at 568x320 and 568x276.

`tests/trial.spec.luau` pins BUILD 119; `tests/trial/one_support.luau` uses the 0.05 s hitstop; existing r56/r57 arc checks now read FxKit. `bash scripts/check.sh`: **exit 0, ALL CHECKS PASSED** (StyLua, selene, sourcemap, luau-lsp, all Lune specs, Rojo build, performance budget).

## Studio proof

All runs used `build/Place_r119.rbxlx` in Studio Play with the dev hook for health only where noted; no source changes were made for the proofs.

- **1920 x 1080 (HD 1080, viewport 1919 x 1079, desktop):**
  - Trial One announcement captured (`~/Pictures/v119_hd_card.png`): card sits at the top centre, clear of the top bar and the action HUD.
  - Bot played Trial One on the high tier; FxKit folder read `FxQuality = high`, `FxMaxParts = 60`. Monitor read: `Hit 14`, `Kill 12`, `Counter 1`, `PoiseBreak 7`, `Dodge 3`, `Flare 4`, `Hurt 3`, `Swing 3`; pool peaked at 52 live pooled parts (under the 60 cap), no FxKit/FxData errors in console.
  - Viewport frames captured gold ring/orb/spark bursts, the white/blue heavy flash and the red hurt bearing edge (`~/Pictures/v119_hd_fight.png`). Camera position delta sampled spikes around hits/kills (max 1.90; typical hit bursts 0.15-0.45), matching the hit/counter/heavy kick wiring.
  - A previous full HD bot run reached the Trial One clear card (`TRIAL CLEARED`, 145 Marks) with 33 swings, 18 dodges, 3 flares and 15 landed hits.
- **568 x 320 (Small phone 568x320, viewport 568 x 378, touch mode, keyboard/mouse disabled, phone default tier):**
  - Announcement captured (`~/Pictures/v119_phone_card_568.png`): card occupies the top-left below the timer and is clear of the right thumb arc from the first frame; Dodge and Flare discs are visible and unobstructed for the whole 2.2 s life. Live geometry: card x 6..256, y 42..110; Dodge x 373..465, y 118..182; Flare x 486..546, y 153..213.
  - FxKit folder read `FxQuality = medium`, `FxMaxParts = 52`; pool peaked at 27 live pooled parts during the sampled run (under the 52 cap).
  - Bot played Trial One on the phone tier to `TRIAL CLEARED` (145 Marks) with 86 swings, 46 dodges, 33 hits and 3 flares on the session counters; second entry also reached the clear card.
  - A 28.5 s 60 fps `video_capture` of the phone fight was extracted to frames (`~/Pictures/v119_phone_video_frames.png`): gold arcs/beams, gold ring snaps (solid disc before the ring polish), white tip/impact sparks, the red hurt bearing vignette, gold kill/flare bursts and the cold blue flash are visible, and camera delta spikes up to 2.49 show the shake. The Flare core filled a large part of the phone frame in these frames (`~/Pictures/v119_phone_flare_prepolish.png`).
- **Polish after the visual pass:** the ring shape was changed from one solid cylinder to eight pooled neon dashes (hollow ring) and the Flare core orb was reduced from 1.4-5.5 to 0.8-2.4 studs with lower alpha, because the phone frames showed a solid gold disc for the counter ring and a screen-filling gold bubble for Flare. `bash scripts/check.sh` passed after the change, `build/Place_r119.rbxlx` was rebuilt and reopened, and the final build was played again at HD: folder `FxQuality = high`, `FxMaxParts = 60`, children peaked at the 60 cap (no overflow), events `Counter 6`, `Kill 11`, `Hit 11`, `Hurt 12`, `Flare 5`, `Dodge 4`, `Swing 3`, no Fx errors. Final-build screen stills of the hollow ring and smaller Flare core were not re-captured (the reopened Studio viewport returned blank frames in `screen_capture`), so the ring/Flare proof images above are from the pre-polish build.

## Publish and live stamp

- Published BUILD 119 from Studio (`File -> Publish to Roblox -> MERIDIAN -> Overwrite -> Grant Permissions and Publish`); Studio showed `MERIDIAN is ready to test!` (`~/Pictures/v119_pub_done.png`), `persistedToCloud: true`, universe `10795591317`, place `72188282576032`.
- Live join of place `72188282576032` read **BUILD 119** at 1280x901 and 1920x1080 (`~/Pictures/v119_stamp_both_sizes.png`, `v119_live_1280x901_s0.png`, `v119_live_1920x1080_s0.png`).
- **Weakest thing a player would notice:** on a connecting third swing the spark burst and damage number land at swing start while Baton3's wide overhead arc and gold floor dust ring wait out the 0.18 s wind-up, so the heavy arc finishes after the hit has already registered.
