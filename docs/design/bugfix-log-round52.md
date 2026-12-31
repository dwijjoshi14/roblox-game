# Round 52 bugfix log (BUILD 52)

Trial Two rebuild piece 4 of 6: the Even Span rule. Spec:
`docs/design/trial-two-manhwa.md` sections 3.5 and 3.9, build order item 4.
Place file: `build/Place_r52.rbxlx` (1,455,559 bytes; round 51 was 1,443,199;
growth is code). BUILD 51 is at `ad1cabd`. Trial One play, the hub and the
round 47 and 48 combat files are untouched. No new light, emitter, ScreenGui,
texture, mesh or sound. No cap bump: trial arena 167 of 170 with 10 Silt, 47
static parts, 9 lights measured (7 field), 3 emitters, worst wave 191. Nothing
per frame was added.

## 1. Rule and pure helper

- `src/shared/TrialData.luau`: `TrialData.TrialTwo.EvenSpan` holds the rule
  numbers: span box x 9..13, z -7..19; center (11, 0, 6); flicker 1.5 s;
  shadow reset 1.0 s; toll 20 Marks. `TrialData.Events.Span = "Span"` is the
  toast event (mapped to the existing soft message cue in
  `TrialController`). Trial One has no `EvenSpan` and no `Span` table.
- `src/shared/TrialLogic.luau`:
  - `spanState(onSpan, shadows, flaresAvailable)` returns `"none"` (nobody on
    the span), `"hold"` (count = Bearers + lit shadows is 2 or more and even),
    `"spendFlare"` (odd count, a flare is available) or `"credit"` (odd count,
    no flare). Every odd result resolves to a hold or a credit, so no result
    blocks a crossing.
  - `tollReward(reward, toll)` returns `max(0, reward - toll)`: the 20 Mark
    fare comes off the clear reward and the reward never goes below 0.
- Unit tests in `tests/trial.spec.luau` (section "Round 52: Even Span rule")
  cover 1, 2, 3 and 4 Bearers with and without flares and with and without a
  lit shadow, the nobody-on-span case, the toll math (240 -> 220, 200 -> 180,
  0 -> 0, 12 -> 0, 20 -> 0, zero toll pays full, Trial One reward unchanged)
  and the four round 49 lines (`Even`, `Odd`, `FlareSpent`, `Toll`) plus the
  filled fare line `+220 MARKS  (200 purse + 40 team, 20 fare)`.

## 2. Zone check in TrialService

- `src/server/Services/TrialService.luau`:
  - `insideSpan(root, rule)`: root x 9..13, z -7..19, y -2..9 (the root sits
    about 3.2 studs above the deck when standing).
  - `spanTick(room, dt, set)` runs once per 0.1 s tick from the existing
    Trial Two block in `activeTick`, only while `room.gapOpen` and
    `room.elapsed < gap.BreakAt` (85 s to 150 s). It tests every standing
    member's root once (one pass over `memberList(room)`, sorted by slot), so
    each member gets one test per tick.
  - Count = Bearers on the span (+ `room.allySpan`, Studio dev only, below) +
    the lit second shadow (0 or 1). Even count: holds, a lit shadow goes out.
    Odd count with the shadow already lit: holds. Odd count, no shadow:
    - a flare on the span (lowest-slot Bearer on the span who has one):
      `fireFlare(holder, Vector3.new(11, 0, 6))`, the shadow lights, the span
      holds;
    - no flare on the span and the Toll credit not used yet: the gold span
      flickers 1.5 s (Neon colour only, `EvenSpan.Color` alternates between
      the gold and a dim gold on the existing tick), then the shadow lights,
      `tollDue = true`, `toll = 20` and the span holds;
    - Toll credit already used this run: the shadow lights from the ledger
      and no flare is spent and no second toll is set.
  - Nobody on the span: a running flicker stops, and a lit shadow goes out
    after 1 s (`spanEmpty >= 1.0`).
  - The room is marked dirty (`roomDirty`) only when `spanState`, `spanCount`
    or `spanShadows` changes. Flicker colour steps and timer-only frames do
    not dirty the room. Frames per tick: no per-frame work.
  - `breakDeck` (150 s) ends the rule: flicker, shadow, count and state reset
    and `EvenSpan.Color` returns to gold.
- Snapshot: `src/shared/Net.luau` `TrialSnapshot` gains `spanCount`,
  `spanShadows`, `spanState`, `tollDue` and `toll`; `send()` fills them from
  the room and trial. During the 1.5 s flicker the snapshot state is
  `"credit"`.
- Source checks in `tests/trial.spec.luau` cover the shared `fireFlare`, the
  85..150 s gate, one member loop per tick, the single `roomDirty` call behind
  the count/state/shadow compare, the lowest-slot flare holder, the once-per-run
  credit, the 1 s reset, the snapshot fields, the clear toll and the absence of
  any new instance in `spanTick`. `tests/devhook.spec.luau` checks the two new
  Studio hooks.

## 3. Auto flare, toll at clear and the round 49 lines

- `fireFlare(trial, origin)` is the old body of `handleFlare` lifted out of
  it: decrement flares, bump `flareId`, set `fxX/fxY/fxZ`, place the existing
  `FlareZone`, `FlareCore`, kick `FlareLight`, emit `FlareSmoke`, stun every
  enemy inside the trial's flare radius for the trial's stun seconds, set the
  `Flare` or `Stun` event. `handleFlare` keeps its checks and calls
  `fireFlare(trial, root.Position)`; the span rule calls it with the span
  center (11, 0, 6). Radius 15 and the 3 s stun are unchanged.
- Toasts: `spanToast` sets the line on every member (existing `say`); the
  flare spender keeps its `Flare`/`Stun` event so the flare sound, pose and
  3D blast still play, everyone else gets the `Span` event. Lines come from
  the round 49 copy: `SPAN 2/2. THE COUNT HOLDS.` (even count holds, or the
  ledger shadow holds a later odd crossing), `SPAN 1/2. ONE FLARE LIGHTS TWO.`
  (start of the 1.5 s flicker), `FLARE SPENT. THE SPAN HOLDS TWO.` (auto
  flare), `TOLL LIGHTS TWO. 20 MARKS AT CLEAR.` (toll credit set).
- Clear: `clearRoom` computes `baseReward` as before, then
  `toll = earnedRun and isTwo and room.tollDue and room.toll or 0` and
  `reward = TrialLogic.tollReward(baseReward, toll)`; `trial.toll = toll` and
  the snapshot carry it. A Bearer who joins after 67.5 s earns nothing and
  pays no toll (reward 0, late line). Marks never go negative.
- `src/client/Trial/TrialHud.luau` `clearView`: when `snapshot.toll > 0` and
  the gain is above 0 the gain line uses the round 49 `ClearGainToll`
  template. The card shows `+220 MARKS  (200 purse + 40 team, 20 fare)` at
  220 with a 20 fare (240 with the team bonus, 220 after the fare).

## 4. Studio Play proof (one client)

Run on `build/Place_r52.rbxlx`, Studio Play, Small phone 568 x 320, with two
Studio-only dev hooks (flag gated, off in live play): `dev("span")` prints the
Even Span state (state, count, shadows, lit, real Bearers on the span, ally
count, flicker left, empty timer, tollDue, toll, per-slot flares, stunned
enemies with the longest stun, nearest enemy distance to the span centre) and
`dev("spanally", N)` puts N simulated allies on the span (no avatar, no input,
no health) so one client can show an even count. Measured log
(`%TEMP%\r52.log`, 0 console errors, 133 line log):

- Before 85 s: Bearer placed at (11, 3, 6) on the closed deck. `span` read
  `state=none count=0 shadows=0 lit=false real=1 ally=0 ... tollDue=false
  toll=0 flares=[s1=3]`. The rule is off before 85 s. (Wave 0, elapsed 2 s.)
- At 85 s (`dev wave 2`): 4 enemies spawned, room `broken=false`, span gold
  (EvenSpan colour 255,200,87). Bearer off the span: `state=none count=0
  ... flares=[s1=3]`.
- Even crossing: `spanally 1`, Bearer placed at (11, 3, 6). Span read
  `state=hold count=2 shadows=0 lit=false real=1 ally=1 ... flares=[s1=3]`,
  toast `SPAN 2/2. THE COUNT HOLDS.`, HUD `FLARE 3`. No flare spent.
- Odd crossing with flares: `spanally 0`, Bearer stepped off for 1.35 s, then
  placed on the span. Next tick the span read `state=hold count=1 shadows=1
  lit=true real=1 ally=0 ... tollDue=false toll=0 flares=[s1=2] stunned=4
  stunMax=2.6`, toast `FLARE SPENT. THE SPAN HOLDS TWO.`, HUD `FLARE 2`. One
  flare went (3 to 2), the burst fired at the span centre and all four wave 2
  enemies (nearest 1.3 studs from the centre) were stunned with about 3 s of
  stun left just after the tick.
- Odd crossing with no flare: Bearer stepped off (span reset to `state=none
  count=0 shadows=0`), two manual flares burned the last two (HUD `FLARE 0`,
  `flares=[s1=0]`), Bearer placed on the span. After 0.22 s the span read
  `state=credit count=1 shadows=0 lit=false flicker=1.4 tollDue=false toll=0`,
  toast `SPAN 1/2. ONE FLARE LIGHTS TWO.`. After the flicker: `state=hold
  count=1 shadows=1 lit=true flicker=0.0 tollDue=true toll=20 toll=... `,
  toast `TOLL LIGHTS TWO. 20 MARKS AT CLEAR.`.
- Credit once per run: Bearer stepped off for 1.4 s (`state=none count=0
  shadows=0 lit=false tollDue=true toll=20`), then back on the span:
  `state=hold count=1 shadows=1 lit=true tollDue=true toll=20 flares=[s1=0]`,
  toast `SPAN 2/2. THE COUNT HOLDS.`. No flare, no second toll.
- Clear: `dev clear`. Card text read `TRIAL CLEARED` and `+220 MARKS  (200
  purse + 40 team, 20 fare)`; HUD `MARKS 780` (560 before clear: 500 from the
  dev grant plus the 60 starting purse, plus 220 = 780). Clear toast
  `Trial cleared. +220 Marks.`.
- Frame budget in Play on the built set: 47 parts at room start, 99 parts
  with the 4 wave 2 enemies, 9 lights, 3 emitters (unchanged).

Second Play run (`%TEMP%\r52b.log`, 0 console errors, 133 line log) for the
clean even still and the 150 s end of the rule:

- Even crossing with the wave banner gone (3.6 s after `dev wave 2`): Bearer
  on the span with `spanally 1`: `state=hold count=2 shadows=0 lit=false
  real=1 ally=1 ... flares=[s1=3]`, toast `SPAN 2/2. THE COUNT HOLDS.`, HUD
  `FLARE 3`. Still `v52_phone_span_even_clean.png`.
- 150 s break (`dev wave 3`): room `wave=3 elapsed=150 broken=true`, Bearer
  moved to the far spawn (20, 3, 8), `EvenSpan` and `NearFloor` transparency
  1.00 and `CanCollide=false`, `FarFloor` solid. Span read `state=none
  count=0 shadows=0 lit=false real=0 ally=0 ... tollDue=false toll=0
  flares=[s1=3]`. With the Bearer then placed over the dropped span at
  (11, 3, 6) the rule did not count him and did not fire: `state=none
  count=0 ... real=1 ally=0 ... tollDue=false toll=0 flares=[s1=3]`. The
  rule runs only between 85 s and 150 s. Built set at 150 s: 103 parts
  (47 + 2 Loam + 2 Silt of wave 3), 9 lights, 3 emitters.

Stills in `Pictures/RobloxPlaytestScreens` (568 x 320 crops; raw 587 x 411
captures alongside as `v52_raw_...`):

- `v52_phone_span_even_clean.png`: Bearer on the gold span, toast `SPAN 2/2.
  THE COUNT HOLDS.`, HUD `FLARE 3`, no wave banner (`v52_phone_span_even.png`
  is the same crossing taken earlier with the wave banner still up).
- `v52_phone_span_odd_flare.png`: auto flare burst on the span, stunned Silt
  with their stun rings, toast `FLARE SPENT. THE SPAN HOLDS TWO.`, HUD
  `FLARE 2`.
- `v52_phone_span_odd_noflare.png`: toast `SPAN 1/2. ONE FLARE LIGHTS TWO.`,
  HUD `FLARE 0`.
- `v52_phone_span_toll.png`: toast `TOLL LIGHTS TWO. 20 MARKS AT CLEAR.`.
- `v52_phone_clear_fare.png`: clear card with `+220 MARKS  (200 purse + 40
  team, 20 fare)`.

What one client proved and could not prove:

- Proved on the built game with one real Bearer: the rule is off before 85 s
  and after 150 s; an even count holds free; an odd crossing with a flare
  spends exactly one flare automatically at the span centre, stuns enemies in
  the radius and holds; an odd crossing without a flare flickers 1.5 s then
  sets the Toll credit once; later odd crossings use the credit for free; the
  clear pays 240 minus 20 = 220 with the fare line; the HUD and the toasts
  read correctly; no errors and no new parts, lights or emitters.
- Simulated with Studio-only helpers: the even count used one simulated ally
  on the span (`spanally 1`), not a second avatar. Counts of 3 and 4 and the
  "no flare" credit for 3 are covered by unit tests, not by avatars.
- Floor at 0: covered by unit tests (`tollReward(0, 20) = 0`,
  `tollReward(12, 20) = 0`, `tollReward(20, 20) = 0`). In live play an
  earning clear is always 240 or 200 minus 20 = 220 or 180, so the floor
  cannot be reached from a clear card; a late join earns 0 and pays no toll.
- Not proven with one client: two or more real Bearers crossing together, a
  three or four Bearer odd crossing with a real second claimant, and which
  Bearer pays when several are on the span (the code takes the lowest slot
  on the span who has a flare; only one real Bearer existed).
- Enemies still walk onto the span to reach a Bearer on it (wave 2 Loam stood
  at 11.0, 6.0 in the toll still); the enemy side clamp is a later piece.

## 5. Phone frame time

Method: Studio Play, Small phone 568 x 320, viewport 568 x 378, 12 s
RenderStepped sample, solo = Trial One wave 1 with 4 enemies alive and on
screen, flares at 0.11 / 2.91 / 5.91 s. `RobloxPlayerBeta` was killed before
each run. This round the sample also recorded per frame: Lua heap movement
(`collectgarbage("count")`), each TrialState snapshot arrival (time, event,
eventId, flareId), enemy spawns on the TrialOneSet, and the fired flares.

| Run | avg ms | p95 ms | p99 ms | max ms | > 20 ms | > 33 ms | hp | frames | snaps |
| --- | ------ | ------ | ------ | ------ | ------- | ------- | -- | ------ | ----- |
| 52-1 solo | 16.69 | 18.18 | 19.14 | 49.87 | 6 | 2 | 60 | 684 | 8 |
| 52-2 solo | 16.67 | 17.91 | 18.48 | 21.96 | 2 | 0 | 68 | 685 | 7 |
| 52-3 solo | 16.69 | 18.34 | 19.35 | 53.19 | 4 | 1 | 68 | 684 | 7 |

All three runs: 0 console errors (128 line logs). Solo p95 mean 18.14 ms
(round 51: 18.22, round 50: 17.96, round 49: 18.28); 1 of 3 runs under 18 ms.

Long frame trace (frames of 25 ms or more, from the run's own sample):

- 52-1: t = 1.13 s 49.9 ms (Lua heap +3 KB), t = 1.19 s 35.9 ms (+2 KB),
  t = 1.26 s 26.0 ms (+3 KB). Nearest snapshot: the first flare's event,
  953 / 1008 / 1078 ms earlier. Nearest flare fire 1021 ms earlier. No enemy
  spawn near.
- 52-3: t = 1.05 s 53.2 ms (+3 KB), t = 1.13 s 25.3 ms (+2 KB). Nearest
  snapshot 870 / 953 ms earlier (first flare event); flare fire 938 ms earlier;
  no enemy spawn near.
- 52-2: no frame of 25 ms or more.
- Follow-up A/B trace on the same build and device (`%TEMP%\r52trace.log`):
  four 3.4 s samples with Trial One wave 1 reset before each. A (no flare):
  one frame 53.9 ms at t = 1.13 s, Lua heap +0 KB, 70 ms after a Hurt
  snapshot (first enemy hit). B (one flare at 0.1 s): none (max 20.15 ms).
  C (flares at 0.1 and 2.0 s): none (max 19.49 ms). D (no flare): none (max
  19.67 ms).
- Reading: the early long frames are one-to-three frame Studio Play hitches.
  Lua GC is ruled out (+0 to +3 KB), an enemy spawn is ruled out, and the
  flare light fade-out (1.0 s after firing) is ruled out as a cause: B and C
  fired flares and had no frame of 25 ms or more, and 52-3's 53.2 ms frame
  sits at 1.05 s, before the fade ends. The one instance with a named trigger
  (A in the follow-up run) came 70 ms after a Hurt snapshot: the first damage
  feedback (HP bar, hurt tick, vignette and desaturation, damage sound,
  haptic, body flinch). It is not deterministic: D had no flare and no long
  frame. In 52-1 and 52-3 no snapshot arrived within 800 ms of the frame and
  no spawn happened, so the trigger of those two frames is not visible in the
  client trace and stays unnamed.

## 6. Publish BUILD 52 and live join

- Studio: `build/Place_r52.rbxlx` opened from disk, Test tab, Publish As,
  MERIDIAN card, MERIDIAN row selected, Overwrite. The Studio log reads
  `Go to PublishSuccessful` at 06:44:11.625Z, `PublishToDifferentGame
  srcPlaceId=0, dstPlaceId=72188282576032, dstUniverse=10795591317` at
  06:44:11.716Z, `Published "MERIDIAN" to Roblox.` at 06:44:11.728Z and
  `PublishPlaceTime : 35.5352 sec`. The Manage audience dialog ("MERIDIAN is
  ready to test!") was closed with Done; the Studio window title changed to
  "MERIDIAN - Roblox Studio". No audience setting was changed. As in rounds 50
  and 51 the Studio log shows `Commit Failure: Publish Assets - HTTP 429`
  lines from VersionHistory after the upload; the place publish itself
  succeeded.
- Live join: `roblox://placeId=72188282576032` in a fresh RobloxPlayerBeta.
  At 1280 x 901 the hub menu shows `BUILD 52` at the bottom right
  (`v52_live_1280x901_s0.png`, 4x crop `v52_build_1280x901.png`). At
  1920 x 1080 the same stamp reads `BUILD 52` (`v52_live_1920x1080_s0.png`,
  4x crop `v52_build_1920x1080.png`). All four files are in
  `Pictures/RobloxPlaytestScreens`. The player was closed after the check.

## 7. Open items and waiting on Dwij

- p95 was 18.18 / 17.91 / 18.34 ms (mean 18.14; round 51 mean 18.22, round
  50 mean 17.96). One of three runs was under 18 ms. The piece 6 gate (three
  clean solo p95 runs under 18 ms and a real 4-Bearer run) is still open; the
  numbers are reported as measured.
- Long frames: 52-1 had two frames of 33 ms or more (49.9 and 35.9 ms) and
  52-3 one (53.2 ms), all 1.05 to 1.26 s into the sample, about 0.9 to 1.0 s
  after the first flare event. They are traced (section 5): not Lua GC, not
  an enemy spawn, not the snapshot, not the flare light fade. The follow-up
  A/B run's one long frame (53.9 ms) came 70 ms after a Hurt snapshot (first
  damage feedback). The trigger of the 52-1 and 52-3 frames is not visible in
  the client trace and is not named; pinning it down needs a Studio frame
  breakdown (script, physics, render) of the same 12 s sample.
- One Play client is one Bearer: the even crossing used one Studio-only
  simulated ally on the span (`spanally 1`), and real 2 to 4 Bearer crossings
  (two real avatars on the span, who pays the flare when several stand on
  it) are not proven live. Counts 3 and 4 and the reward floor at 0 are
  proven by unit tests only.
- Studio Play stills and frame times are from this PC with the device
  simulator, not a real phone. A real phone check of BUILD 52 is waiting on
  Dwij.
- Not in this round, by plan: enemy side clamp between 85 s and 150 s (wave 2
  and 3 enemies can still walk onto the span to reach a Bearer), break bite
  damage, the Warden, the core cut (pieces 5 and 6).
- Carried from round 51: the Trial Two clear card still offers the Patron
  Call (and a late-clear card offers it too); accepting it pays the Patron
  bonus. Not changed here.
