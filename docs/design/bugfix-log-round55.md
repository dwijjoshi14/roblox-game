# Round 55 bugfix log (BUILD 55)

Effects pass, first round of the 10x brief (`docs/handover-buffy.md` section 3,
item 1). Place file: `build/Place_r55.rbxlx` (1,493,688 bytes; round 54 was 1,467,031 bytes; growth is code). BUILD 54 is at `15baad8`. No new texture,
mesh, sound or ScreenGui. No cap bump. No gameplay change, no Trial One
number touched (Trial One static set is the same 47 parts), the hub and the
round 47 and 48 combat feel values are untouched, and no player copy was
rewritten.

Counts (measured by `tools/perf/audit.luau` through `bash scripts/check.sh`):

| Scene | Parts before | Parts after | Lights before | Lights after | Emitters before | Emitters after |
| --- | --- | --- | --- | --- | --- | --- |
| Trial arena (with 10 Silt) | 167 | 167 | 9 | 10 | 3 | 3 |
| Trial train (with 8 Loam) | 230 | 230 | 6 | 6 | 3 | 3 |
| Menu scene | 406 | 406 | 12 | 12 | 8 | 8 |
| Cutscene set | 373 | 373 | 12 | 12 | 8 | 8 |

Client-only effect pool: 13 parts in `workspace.TrialFxPool` (3 ArcBlade,
8 Spark, 2 FlashOrb), hidden off-screen when idle, plus one Frame
(`giftPlate`) inside the existing `TrialFeedbackGui`. Both are created on the
client and are not in the scene counts above (the same way the existing dust
pool and hit-flash pool are not). The only new light is `DeckLight`
(PointLight, Range 44, Brightness 0, gold) on the far deck in `TrialSet`; the
arena light field `TrialData.TrialTwo.Budget.ArenaLights` moved from 7 to 10
(measured 10 of the 12 cap, 2 spare). No new emitter: the existing `Ash` and
`FlareSmoke` emitters were retuned in place.

## 1. Audit: what read weak or cheap before this round

Trial One and Trial Two combat (same code path for both):

1. **No swing arc at all.** Swing 1, 2 and 3 differed only in the damage
   number and the hitstop. The baton moved in `TrialHands` and nothing drew a
   trail, so a swing read as a number popping up.
2. **Impact read was a full-body yellow fill.** The only hit flash was the
   Highlight fill on the whole enemy model, which flooded the silhouette
   pale yellow for the hitstop frames (see `v55_before_hit_a.png`). No
   point flash, no sparks. The kill dust was 3 small dark puffs, invisible
   against the carriage.
3. **Flare blast had no space.** The core grew 1.4 to 4.8 studs in 0.22 s, the
   gold floor disc snapped on at full radius at once, and the light only
   changed Brightness while its Range stayed at 34. There was no shockwave,
   no falloff, and the smoke was 14 small slow puffs that barely rose.
4. **Stun was passive.** A caught enemy got one static gold Highlight
   (FillTransparency 0.72, OutlineTransparency 0.25) that quietly faded in the
   last 0.6 s. In the fight it read as "the enemy is pale", not "stunned".
5. **Break at 150 s was silent.** The four near parts faded over 0.4 s and the
   banner appeared. No dust on the near deck, no light change: the deck left
   without a beat.
6. **Warden had no presence.** It was a x1.15 model with the wave banner and
   a toast. Nothing on the body or the deck said the Warden had arrived.
7. **Core cut was a toast and a number.** Flare count +1 and one copy line; no
   cut read, no flare gift landing on the Bearer.
8. **Ambient ash was noise.** Rate 12 in the arena and 10 on the train over a
   180 degree field of dark specks (about 60 and 50 alive): grain, not a
   lane. Dark motes against the lamps read as static.

Cutscene and menu, read only and not edited this round (see section 5).

## 2. What was upgraded

All numbers live in `TrialData.Fx` (`src/shared/TrialData.luau`); the client
code is `src/client/Trial/TrialEffects.luau`; the server side is
`TrialSet.luau`, `TrialTrain.luau` and `TrialService.luau`.

- **Combat hits** (`Hit`): each swing draws a 3-blade gold crescent
  (`ArcBlade` parts, 2.1 / 1.9 / 1.7 studs long, 0.2 wide) that sweeps
  through the swing's own arc and tilt: swing 1 forehand right to left
  (78 to -78 degrees, radius 3.3, 0.2 s), swing 2 backhand (-82 to 72
  degrees, radius 3.55, 0.22 s), swing 3 a wide overhead tilt (62 to -34
  degrees, radius 4.0, 0.26 s). On every hit a white-gold impact flash
  (`FlashOrb`) pops at the hit point plus gold sparks: 2 / 3 / 6 by swing
  index, 8 on a kill, with a bigger orb on swing 3 (1.45) and on a kill
  (1.9). The existing whole-model Highlight flash and the hitstop timing are
  unchanged. Reduce Motion (cameraKickEnabled false) skips the arc and the
  orb and halves the sparks.
- **Flare blast** (`Flare`): the core now swells to radius 7.0 in 0.22 s; the
  gold floor zone opens as a shock ring from 0.32 to full stun radius in
  0.28 s (Size is written only while it changes); `flareLight.Range` now
  falls off with the light: 16 while idle to 42 at full flare
  (`16 + 26 * flareLight`); the gold screen flash is a little stronger
  (0.16 to 0.24); the retuned `FlareSmoke` emitter throws 22 puffs, faster,
  wider and longer lived, gold at the head to grey at the tail. Each enemy
  the flare catches gets a pulsing gold Highlight at 5.5 Hz
  (`FillTransparency = 0.4 - 0.2 * pulse`, bright 0.12 on the catch frame)
  and 2 sparks.
- **Span break at 150 s** (`Break`): `startBreakFx` runs on the client when
  `breakDeck` fires: 6 long-lived dust puffs rise off the near deck
  (1.3 s), the new `DeckLight` jumps 0 to 2.8 in 0.35 s and settles to 0.7
  over 1.8 s where it stays (the deck's settling gold light); the server
  `breakDeck` also emits 16 ash motes near the deck centre through the
  existing emit path.
- **Warden** (`Warden`): the server marks the Warden model
  (`SetAttribute("Warden", true)`). The existing 0.5 s Loam scan on the
  client catches the spawn and fires `wardenSpawnFx`: a gold `WardenAura`
  Highlight (Fill 0.86, Outline 0.05), a dust ring, 8 sparks, a gold orb and
  a `DeckLight` pulse (2.6 for 1.5 s). The core cut is caught on the Kill of
  the Warden model, or on the `CoreCut` event for Bearers that did not land
  it, and runs `coreCutFx` (gold orb at 2.4 scale, 8 sparks, the toast) and
  `flareGiftFx`: a gift orb descends 2.6 studs over 0.55 s onto the Bearer
  with 4 landing sparks and a low-alpha `giftPlate` flash.
- **Ambient lane** (`TrialData.Ambient`): the existing `Ash` emitter in both
  `TrialSet` and `TrialTrain` is now one slow lane: narrow spread (2, 3),
  slow speed (0.18 to 0.4), long life (8 to 13 s), pale warm color, fade in
  and out, drifting along the scene, Rate 3 (about 30 alive, down from about
  60 in the arena and 50 on the train). LightEmission stays 0.
- **MenuUI**: build stamp `BUILD 54` to `BUILD 55`.
- **Tests**: `tests/trial.spec.luau` (stamp pin, ArenaLights 10, r55 source
  and FX checks) and `tests/trial/one_support.luau` (budget pins 10 lights,
  arena lights == 10, r55 DeckLight and ash lane checks).

Per-frame work: nothing new is added per frame. `updateFx` (already bound to
the existing render step) now also advances active pool parts and the stun
rings; with nothing active it loops nothing. The flare floor zone and the
caught-enemy pulse write only while a pulse is in flight.

## 3. Proof runs (Studio Play, small phone 568 x 320)

All runs on `build/Place_r55.rbxlx` in Studio Play with the device simulator
on "Small phone 568x320" (viewport 568 x 378, stills cropped to 568 x 320).

### 3.1 Trial One swings (freeze stills)

A Studio-side freeze helper (`FxHold55`, bound one step after the trial
camera) reads `workspace.TrialFxPool` and, at the peak of a chosen swing,
holds the active pool parts for 2.6 s so one frame can be captured. Run
`r55arc3` (BUILD 55 with the long blades):

| Swing | Hold reading | Still |
| --- | --- | --- |
| 1 | `arcs=3 sparks=2 orbs=1 peaks=1` | `v55a_arc_swing1.png` |
| 2 | `arcs=3 sparks=5 orbs=1 peaks=2` | `v55a_arc_swing2.png` |
| 3 (kill) | `arcs=3 sparks=8 orbs=1 big=1 peaks=3` | `v55a_arc_swing3.png` |

Console: 0 error lines. Sheet `r55_arc_after.jpg` / `r55_arc_after2.jpg`.

An earlier run (`r55arc2`) proved the same arcs at the first, smaller blade
size (0.95 studs): the sweep read as short dashes, so the blades were made
long and overlapping (2.1 / 1.9 / 1.7 studs) and the arc height raised to
0.45 studs above the char centre; the stills above are the final size.

### 3.2 Flare blast, bay and span

Run `r55after` (fresh Play, Trial One then Trial Two, console 0 errors):

| Effect | Still | What it shows |
| --- | --- | --- |
| Bay flare | `v55a_flare_bay_a/b/c.png` | white-gold core burst, gold floor zone, smoke plume, caught Silt with a gold stun shell, FLARE 3 to 2 |
| Span flare | `v55a_flare_span_a/b/c.png` | the same on the open span, light pool on the deck |
| Break | `v55a_break_pre/t0/t1/t2/t3/t4.png` | HIDDEN TRIAL // THE WARDEN BELOW banner, near deck leaving, dust, gold light settle; Warden aura on the wave 3 model |
| Warden spawn | `v55a_warden_a.png` | Warden with gold `WardenAura` outline on the far deck |

### 3.3 Core cut and flare gift

Run `r55arc2` (BUILD 55, round 54 core-cut recipe: place beside the Warden
at (14.3, 3, 0), Flare (flares 3 to 2, hp 100), re-place at (14.0, 3, 0.4),
3 Swings at 0.63 s):

- `dev warden` after the chain: `coreCut=true wardens=0 flares=3
  hp=100` (flares 2 to 3, +1 gift).
- Toast: `Core cut. One flare returns to every coat.`
- Freeze hold at 0.15 s into the gift: `held core arcs=3 sparks=8 orbs=2
  big=1` (core orb plus the descending gift orb).
- Stills: `v55a_core_freeze.png` (toast, FLARE 3, frozen core orb and sparks)
  and `v55a_core_toast.png` (the gift orb beside the Bearer on its way down).
- Console: 0 error lines.

## 4. Phone p95 (Studio Play, 568 x 320, 12 s RenderStepped sample)

Studio Play, fresh open from `build/Place_r55.rbxlx` before each run,
Small phone 568 x 320, viewport 568 x 378, 12 s RenderStepped sample; solo =
Trial One wave 1 with 4 enemies alive and on screen, flares fired at
0.11-0.12 / 2.90-2.93 / 5.91-5.92 s; sample only, no swings (same harness as
round 54).

| Run | avg ms | p95 ms | p99 ms | max ms | frames > 20 ms | frames > 33 ms | hp | frames | snaps |
| --- | ------ | ------ | ------ | ------ | -------------- | -------------- | -- | ------ | ----- |
| 55-1 solo | 16.69 | 17.84 | 18.42 | 55.28 | 3 | 1 | 68 | 684 | 7 |
| 55-2 solo | 16.71 | 18.01 | 19.18 | 64.28 | 4 | 1 | 68 | 683 | 7 |
| 55-3 solo | 16.71 | 17.95 | 19.08 | 62.45 | 4 | 1 | 68 | 683 | 7 |

All three runs: 0 console errors. Solo p95 mean is 17.93 ms (round 54: 18.02,
round 53: 17.96). Two runs are under 18 ms; 55-2 is 0.01 ms over, inside
run-to-run noise. No effect cost was cut.

Long frames (25 ms or more, from each run's own sample):

- 55-1: t = 1.15 s, 55.3 ms, heap +4 KB. First Flare snapshot 970 ms earlier,
  first flare fire 1031 ms earlier, no enemy spawn near.
- 55-2: t = 1.43 s, 64.3 ms, heap +2 KB. A Hurt snapshot arrives 1032 ms
  later; first flare fire 1320 ms earlier; no enemy spawn near.
- 55-3: t = 2.87 s, 62.4 ms, heap +2 KB, and t = 3.06 s, 26.1 ms, heap +3 KB.
  The second flare fire happens 65 ms after the 62.4 ms frame starts, and
  the Flare snapshot arrives 115 ms after it; the 26.1 ms frame is 84 ms
  after that snapshot. No enemy spawn near.

Reading: each run still has one 33 ms+ frame with a small heap move and no
GC drop, the same unnamed early-frame pattern as round 54 (there 0.70 to
1.15 s after the first flare fire; here 1.0 to 1.3 s after the first flare in
two runs, and on the second flare fire/snapshot edge in the third). It was
not named this round. In 55-3 the sample ended with onscreen=0 (the camera
was not on the enemies when the sample closed; alive=4).

## 5. Stills, and what they cannot show

Stills are in `Pictures/RobloxPlaytestScreens` (568 x 320):

- Combat hits before: `v55_before_hit_a/b/c/d.png` (BUILD 54 burst frames:
  damage number and the yellow whole-model fill, no arc, no sparks).
- Combat hits after: `v55a_arc_swing1/2/3.png` (frozen at the arc peak).
- Flare after: `v55a_flare_bay_a/b/c.png`, `v55a_flare_span_a/b/c.png`.
- Break after: `v55a_break_pre/t0/t1/t2/t3/t4.png`.
- Warden after: `v55a_warden_a.png`, `v55a_core_freeze.png`,
  `v55a_core_toast.png`.
- Sheets: `r55_arc_after2.jpg`, `r55_after_flare.jpg`, `r55_after_break.jpg`,
  `r55_core_after.jpg`, `r55_swing_sheet.jpg`.
- Idle lanes: `v55a_t1_idle.png` (train), `v55a_t2_span_idle.png` (span),
  `v55b_t1_idle.png` (BUILD 54 before).

Before stills for the bay flare, span flare, break and core cut come from
shipped BUILD 52 to 54 stills (`v52_phone_span_odd_flare.png`,
`v50_phone_2m30_break.png`, `v54_phone_core_cut.png`): the round 55 before
capture for Trial Two failed (the capture script crashed on the place hook's
integer yaw and the trial then ended with hp 0), so no fresh BUILD 54 bay,
break or Warden stills exist. The before state is also described in section 1
from the BUILD 54 source.

What stills cannot show:

- Motion: the arc sweep, the shock ring opening, the light falloff, the
  descending gift orb and the pulsing stun shell are all time-based. One
  still (or three frozen peaks) cannot show how they move.
- Smoke fade from gold head to grey tail, and the dust settling.
- The 0.12 s catch frame on stunned enemies and the 5.5 Hz pulse.
- The hitstop frames and how the arc reads over them in real time.
- Frame cost: stills say nothing about frame time; section 4 does.

Not captured: **1280 x 901 effect stills**. Studio's device simulator only
offers the Small phone 568x320 preset, and the live client cannot reach the
trials in a short join session, so the only 1280 x 901 and 1920 x 1080
captures this round are the live-join BUILD 55 stamp checks (section 6).

## 6. Publish

- Code commit on main before publish: `a706364`; the publish record update is
  the next commit.
- Studio: `build/Place_r55.rbxlx` open from disk (the build after round 55
  checks), Test tab, Publish As, MERIDIAN card, MERIDIAN row selected,
  Overwrite. Studio showed the asset permission dialog ("Some assets need
  permission to load"); "Grant Permissions and Publish" was clicked, as in
  rounds 52 to 54. The Studio log reads `Go to
  PublishGrantAssetsPermissions` at 09:49:21.091Z, `Go to PublishSuccessful`
  at 09:49:23.695Z, `PublishToDifferentGame srcPlaceId=0,
  dstPlaceId=72188282576032, srcUniverse=0, dstUniverse=10795591317` at
  09:49:23.730Z, `Published "MERIDIAN" to Roblox.` at 09:49:23.740Z and
  `PublishPlaceTime : 44.1837 sec`. The Manage audience dialog ("MERIDIAN is
  ready to test!") was closed with Done; the Studio window title changed to
  "MERIDIAN - Roblox Studio". No audience setting was changed.
- Live join: `roblox://placeId=72188282576032` in a fresh RobloxPlayerBeta.
  At 1280 x 901 the hub menu shows `BUILD 55` at the bottom right
  (`v55_live_1280x901_s0.png`, crop `v55_build_1280x901.png`). At 1920 x 1080
  the same stamp reads `BUILD 55` (`v55_live_1920x1080_s0.png`, crop
  `v55_build_1920x1080.png`). All four files are in
  `Pictures/RobloxPlaytestScreens`. The player was closed after the check.

## 7. What still looks weak

- **Cutscene and menu ambient lanes were not done.** The lane is in Trial One
  and Trial Two only. The menu is at 8 of 8 emitters, 12 of 12 lights, 11
  beams, 406 of 450 parts, and the hub is off-limits by rule this round. The
  cutscene is at 8 of 8 emitters and 12 of 12 lights; it has a dust emitter
  among them that could be retuned into a lane without a new instance, but
  that needs its own proof pass (cutscene stills and budget) and was left
  out.
- **Warden spawn has no dedicated sound or screen beat.** The presence read
  is the aura, dust ring, sparks, orb and a light pulse from the existing
  DeckLight; no new emitter or light was added, so it is quieter than the
  flare.
- **Core cut read is carried by a white-gold orb, 8 sparks and the toast.**
  It does not reshape or break the Warden model (that would need parts or a
  mesh change, both out of scope).
- **Combat arcs are 3 straight blades, not a mesh ribbon.** From the default
  camera they read as a bright gold crescent; seen from the side in the same
  frame as a kill orb the blades can still look like bars.
- **1280 x 901 effect stills are missing** (see section 5).
- **Real phone not tested.** Studio Play is vsync-capped at 60 fps and is not
  a phone; the p95 numbers are a Studio proxy for the phone frame budget.
- **Carried over from round 54:** the unnamed single 33 ms+ frame 0.5 to
  1.1 s after the first flare (intermittent; see the Round 54 block in
  `docs/design/performance-budget.md`), the real 4-Bearer run, the real phone
  check, and three older ORV-coined copy lines left as-is.

## 8. Waiting on Dwij

- Whether the menu and cutscene need their own ambient lanes next (menu needs
  an emitter freed first; cutscene can reuse its dust emitter).
- Whether the 1280 x 901 effect stills are wanted from a desktop Play session
  (reachable only by hand or with a longer capture session).
- The three ORV-coined copy lines from round 54 are still as written, waiting
  on his call.
