# Round 47 bugfix log (BUILD 47)

Phone combat-feel round on `build/Place_r47.rbxlx` (1,388,744 bytes; round 46 was
1,370,424, growth is code). Scope: three-hit baton chain, hitstop, enemy
telegraphs. Trials, economy, rewards, menu and the dodge are unchanged. Knockback,
the hurt direction indicator and the dodge from section 3.3 of the handover are
not in this round.

## 1. Three-hit baton chain

`src/shared/TrialData.luau`, `TrialData.Baton`:

| Swing | Wind-up | Hit | Recovery | Total | Spacing | Reach | Damage | Iron | Hook |
| ----- | ------- | --- | -------- | ----- | ------- | ----- | ------ | ---- | ---- |
| 1 | 100 ms | 80 ms | 320 ms | 500 ms | 600 ms | 6.0 | 10 | 15 | 13 |
| 2 | 80 ms | 70 ms | 220 ms | 370 ms | 600 ms | 6.0 | 10 | 15 | 13 |
| 3 | 180 ms | 120 ms | 500 ms | 800 ms | 1100 ms | 7.5 | 20 | 30 | 26 |

Chain window: 300 ms (`ChainWindow = 0.30`). A press is accepted when the time
since the last accepted swing is at least that swing's spacing. Pressed inside
`spacing .. spacing + 0.30 s` it chains to the next swing; swung again after
that window the chain resets to swing 1. A press before the spacing is rejected.
After swing 3 the chain returns to swing 1 (wrap). Swing 3 is the heavy
overhead: 1.5 studs more reach, double damage and a 1.1 s spacing so the next
swing waits.

- `src/shared/TrialLogic.luau`: `swingStep(lastSwingAt, lastIndex, now) -> (allowed, nextIndex)`
  is the single rule. `swingConfig`, `swingDamage(base, index)`, `swingReach`,
  `inSwingReach` are new. `canSwing`, `batonDamage`, `weaponDamage` and `inReach`
  are unchanged.
- `src/server/Services/TrialService.luau`: the server owns the chain index.
  `handleSwing` calls `TrialLogic.swingStep(trial.lastSwing, trial.lastSwingIndex, now)`
  and stores `lastSwingIndex` and `swing`. The client still sends only
  `"Swing"`; no index or damage is client-trusted. The snapshot carries `swing`
  (`Net.TrialSnapshot.swing: number?`).
- `src/client/Trial/TrialController.luau`: local prediction uses the same
  `TrialLogic.swingStep` on a local chain clock, so the swing starts on the
  press frame. Echo suppression uses the snapshot `swing` index.
- `src/client/Trial/TrialHands.luau` and `TrialBody.luau`: each swing has its
  own pose and follow-through. Swing 1 is the old forehand, swing 2 is a
  mirrored backhand, swing 3 is the overhead (baton angle -92 to +158 degrees,
  body step 0.62). `src/shared/Anim.luau` has `SWING2`, `SWING3`, `Anim.Player.Chain`,
  `ChainCount = 3`; `Anim.validate()` checks the three swings fit their spacing.
- Player swing arc: one pooled gold Neon part `HandSwingArc` in
  `workspace.TrialHandRig` (client only), chest height, sized per swing. It is
  gold (1.0, 0.84, 0.43) and shows only during the hit phase and its 0.08 s fade.
- Inputs: M1, F and the phone `StrikeButton` all call the same
  `sendAction("Swing", nil)`. The phone HUD is unchanged.
- Balance: swing 3 spacing was tuned by the balance model. 1.2 s gave solo
  first-timer clear 43.2% (below the band); 1.0 s gave 60.4% and four good
  players fell below 1.0 hits per swing; 1.1 s passes every balance check.
  Measured: solo first-timer clear 50.4% (round 45: 50.3%), average health
  29.9, careless clear 1.7%, four weak players 100% clear / 96.2% standing,
  four good players 100% clear / 100% standing, 1.04 hits per swing, health 90.3.
- Tests: `tests/trial/one_core.luau` (chain window 300 ms, reject before 0.6 s,
  chain at 0.6 s and at the 0.9 s edge, late press resets to swing 1, swing 3
  spacing 1.1 s, wrap to swing 1, damage 10/10/20, Iron 15/15/30, Hook
  13/13/26, swing 3 reach 7.5). `tests/anim.spec.luau` (three chain swings,
  wind up / hit / recovery parts, swing 3 heavier, each swing fits its
  spacing). `tests/trial/balance_model.luau` now plays the chain.

## 2. Hitstop

Client only, never server time. `src/shared/TrialFeedback.luau`:

- `hitstopSeconds(kind)`: hit 0.06 s, heavy (swing 3) 0.10 s, kill 0.14 s, cap
  `HitstopMax = 0.14`.
- `requestHitstop(state, kind)`: `hitstop = min(max(hitstop, seconds), HitstopMax)`.
  Two requests in the same frame take the longer one and never sum.
- `step` returns the pre-decrement `hitstop` as `sample.hitstop`; frames with
  `sample.hitstop > 0` are held.

`TrialController` owns the clock: on a Hit or Kill event it picks the kind (kill
first, then swing 3 heavy, then hit), calls `requestHitstop`, and a RenderStepped
clock calls `setHeld(sample.hitstop > 0)` on `TrialHands`, `TrialBody` and
`TrialEnemyAnim`. Each held module returns early from its render, so pose and
timers freeze, then resume on the next unheld frame. `TrialEffects` camera kick
keeps running, so the camera is not frozen. The old one-frame `HitFreezeSeconds`
flash is untouched. `resetChain()` clears the chain and the hold at trial end.

Tests: `tests/trial/one_support.luau` (hitstop lengths 0.06 / 0.10 / 0.14, cap
0.14, stack guard: 0.06 + 0.06 stays 0.06, 0.14 + 0.06 stays 0.14, held frames
count, camera not held, source checks for `requestHitstop`, `setHeld` and the
server `swingStep` / `swingDamage` / `inSwingReach` / swing snapshot).

## 3. Enemy telegraphs

`src/shared/TrialData.luau`, `TrialData.Telegraph`: `MinLead = 0.35`. Each lead
equals the existing wind-up, so no wind-up got shorter:

| Enemy | Lead | Marker | Colour (RGB) |
| ----- | ---- | ------ | ------------ |
| Silt | 0.60 s | Disc on the floor under the enemy | ember (1.0, 0.36, 0.2) |
| Moth | 0.50 s | Blade strip on the floor, pointing along its facing | cyan (0.44, 0.88, 1.0) |
| Loam | 1.00 s | Square on the floor under the enemy | violet (0.78, 0.49, 1.0) |

- `src/client/Trial/TrialEnemyAnim.luau`: one pooled Neon floor part per living
  enemy in `workspace.TrialTelegraphs` (`TelegraphSilt`, `TelegraphMoth`,
  `TelegraphLoam`). Visible only while the enemy winds up; it grows with the
  charge and its transparency goes from about 0.6 down to about 0.1 as the
  charge grows (pulse 0.08). It is hidden when the enemy
  is not charging and destroyed with the track or on scatter. The player arc is
  a thin gold arc in the hand rig; colours, shapes and height differ.
- Pose tells added inside the existing wind-up poses: Silt crouch dip (root
  -0.2, shoulders drop, lean), Loam head lower (hood -0.26 * 0.7, tilt +0.26),
  Moth wingbeat rate multiplied by 1 + 1.4 * charge and a wing sweep of 0.34.
- Tests: `tests/anim.spec.luau` (minimum lead 0.35 s, Silt 0.6 s / Moth 0.5 s /
  Loam 1.0 s equal to the wind-up, each telegraph colour differs from the gold
  swing arc by more than 0.3, one shape per enemy, source checks for
  `TrialTelegraphs`, `updateMarker`, `TrialData.Telegraph[track.kind]` and
  `HandSwingArc`).

## 4. Publish and build stamp

- `src/client/Menu/MenuUI.luau`: `buildStamp.Text = "BUILD 47"`.

## 5. Verification

Static checks: `stylua src tests` exit 0; `bash scripts/check.sh` exit 0, ALL
CHECKS PASSED (includes the new chain window, hitstop stack guard and
telegraph lead tests in `tests/trial/one_core.luau`, `one_support.luau`,
`tests/anim.spec.luau`, `tests/trial/balance_model.luau`).

### Chain, live in Studio Play (BUILD 47)

- Touch attack button, phone device 568 x 320: swing durations S1 0.476 to
  0.511 s, S2 0.346 to 0.380 s, S3 0.783 to 0.792 s (with hold). Touch gaps
  S1 to S2 0.700 s, S2 to S3 0.716 s. Early taps (about 0.20 to 0.36 s after a
  swing start) rejected, no new swing. Taps at 1.05 to 1.27 s after the swing
  start reset to swing 1.
- F key, phone device: chain 1 to 2 at 0.692 s, 2 to 3 at 0.715 s, wrap to
  S1 at 1.249 s, S1 to S2 at 0.704 s.
- M1, desktop device inside Studio Play (viewport 1274 x 521): S1, S2 (gap
  0.66 s), S3 (gap 0.89 s), wrap S1 (gap 1.33 s), S2 (gap 0.78 s); swing 3
  took 0.828 s with its hold (S1 0.514 s, S2 0.390 s). Early click landed at
  0.26 s: rejected. Click landed at 1.15 s: reset to S1, then S2 at 0.80 s.
  Same run: F gave S1 (0.483 s). Logs `r47_watch_chain_full.txt`,
  `r47_watch_t1.txt`, `r47_watch_t2.txt`, `r47_watch_desktop.txt`, `r47h.log`.

### Hitstop, live (Held attribute on TrialHandRig)

Config 0.06 s light, 0.10 s swing 3 non-kill, 0.14 s kill, cap 0.14 s. Measured
hold lengths are frame-quantized:

- light: 0.042 to 0.068 s;
- swing 3 non-kill: 0.113 s;
- kill: 0.127 to 0.166 s;
- highest hold seen in any run: 0.166 s (never stacked).
- Trial One wave 1 sequence: 0.066, 0.162 (kill), 0.067, 0.067, 0.066, 0.053,
  0.140 (kill), 0.127 (kill). Trial Two: 0.042, 0.068, 0.165 (kill), 0.113
  (heavy), 0.150 (kill), 0.068, 0.065, 0.166 (kill). Desktop run: 0.050,
  0.158, 0.149.

### Telegraphs, live

Leads equal the existing wind-ups (Moth 0.50 s, Silt 0.60 s, Loam 1.00 s), so
no wind-up got shorter. Marker visible time from wind-up start through the
strike: Moth 0.666 to 0.717 s (10 samples), Silt 0.752 to 0.822 s, Loam 1.185
to 1.269 s. A flare stun hides the marker early (one Moth sample cut at
0.261 s). Logged marker colours RGB: Moth 112, 224, 255; Silt 255, 91, 51;
Loam 198, 124, 255. The player swing arc is gold and lives in the hand rig.
Stills, phone: `v47_tele_moth_0..4.png` (Trial One: Silt ember disc and Moth
cyan blade), `v47_tele_loam_0..4.png` (Trial Two: violet Loam square);
`v47_t1_tele_moth_r1_0..5.png`, `r2`, `r3`, `r4` (fresh wave resets, cyan
blade at 0.19 to 0.58 transparency). Desktop: `v47_desktop_m1.png`.

### Phone frame time, 568 x 320 (viewport 568 x 378)

Studio Play, Trial One wave 1, flares fired at 0.11 / 2.91 / 5.91 s to keep
the Bearer alive, 4 enemies alive and on screen (3 Moths and 1 Silt), hp 60 at
the end of every run, 12 s RenderStepped samples, fresh Studio process per run,
685 frames each:

| Run | avg ms | p95 ms | p99 ms | max ms | frames > 20 ms | frames > 33 ms |
| --- | ------ | ------ | ------ | ------ | -------------- | -------------- |
| 1   | 16.66  | 18.45  | 19.21  | 20.97  | 2              | 0              |
| 2   | 16.66  | 18.41  | 19.24  | 43.25  | 3              | 1              |
| 3   | 16.66  | 18.21  | 18.94  | 20.09  | 1              | 0              |

p95 is 18.2 to 18.5 ms: 0.2 to 0.5 ms over the 18 ms target, in the same band
as the round 45 fresh hub (17.8 to 18.1 ms); average is 60.0 fps. Earlier
samples taken while a leftover live RobloxPlayerBeta process was still running
on the host read p95 31.4 to 33.4 ms with the same 4 enemies, and 32.3 ms in
the same trial with no enemies alive; after that process was closed every
sample read 18.2 to 18.5 ms. Logs `fps47_phone_final.txt`, `fps47d_r2.log`,
`fps47d_r3.log`, `fps47d_r4.log`.

Console output: 0 error, stack or failed lines in every dump (129 lines each:
chain runs, frame runs r2 to r4, desktop run).

## 6. Publish and live joins

- Route: Studio "Untitled" ribbon tab > Publish As > MERIDIAN card only >
  "Overwrite or add a new place to MERIDIAN" > MERIDIAN row selected >
  Overwrite > "Some assets need permission to load" > Grant Permissions and
  Publish (the prompt showed twice: the first click opened "Upload in
  progress", the second finished it) > Manage audience > Done. No other place
  card was clicked and nothing was deleted. The desktop is 1280 x 800 and the
  Roblox dialogs opened wider than the screen; each dialog was moved on screen
  with SetWindowPos so its buttons could be clicked.
- After Done: `list_roblox_studios` shows name "MERIDIAN (placeId:
  72188282576032)", studio id ee15c224-da62-44f8-9a2d-03a110b7f75a, placeId
  72188282576032, universeId 10795591317, mode Edit, `persistedToCloud: true`;
  Studio window title "MERIDIAN - Roblox Studio"; document tab "MERIDIAN".
  Still `v47_studio_published.png`.
- Fresh live join (`roblox://placeId=72188282576032`, new RobloxPlayerBeta
  process launched after the publish): shots at 1280 x 901 and 1920 x 1080 on
  the hub, build stamp reads BUILD 47 in both, crops `v47_build_1280x901.png`
  and `v47_build_1920x1080.png`; the live profile reads TRIAL ONE CLEARED 1
  TIME, NO BEST TIME, MARKS 275. Saved `v47_live_1280x901_s0.png` and
  `v47_live_1920x1080_s0.png` in `C:\Users\dwijj\Pictures\RobloxPlaytestScreens`
  together with the key stills (`v47_tele_*`, `v47_t1_tele_*`, `v47_fps_r2..r4`,
  `v47_desktop_m1`, `v47_studio_published`, `v47_build_*`).

## 7. Not proven, and residual

- Hitstop hold lengths are frame-quantized: measured 0.042 to 0.166 s against
  0.06 / 0.10 / 0.14 s config. The guard is unit-tested (0.06 + 0.06 stays
  0.06, 0.14 + 0.06 stays 0.14) and no live hold went above 0.166 s, but a
  staged same-frame kill of two enemies was not run live.
- p95 is 0.2 to 0.5 ms over the 18 ms target. Measured in Studio Play on this
  PC, not on a phone; no Android MicroProfiler run.
- Frame runs kept the Bearer alive with flares fired from a client sampler
  through the TrialAction remote, not through the HUD FlareButton.
- M1 chain and F were proven inside Studio Play (desktop device, 1274 x 521;
  F chain on phone device), not on the live server. On the desktop run the F
  key landed 1.17 s after the call, so only its single S1 was captured there.
- Local Play used the memory profile fallback, not the live DataStore profile.
- Dodge, knockback and the hurt direction indicator were not touched (dodge
  waits on Dwij's yes; the other two are out of this round).
- Frame runs had 4 enemies on screen, which is at least three.

## 8. Weakest item for round 48

p95 sits just over the 18 ms target (18.2 to 18.5 ms) and has only been
measured on this PC; a real phone run and one cheap per-frame pass over the
trial HUD and enemy render loops would close it. Also carried over: dodge
needs Dwij's yes, knockback and hurt bearing, shared physical set across
concurrent rooms, and Dwij's items (`assets/audio/CUT_VO_Toll_Line1_v2.mp3`,
stray private places, public release).
