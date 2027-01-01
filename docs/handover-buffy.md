# MERIDIAN hand-back brief for Buffy / freebuff

> **Superseded.** This file describes BUILD 44/45. The code at the current BUILD wins. For the current build, flags and next task see [docs/STATE.md](STATE.md).

Date: 2026-12-30. Owner: Dwij Joshi. Written by Muse after round 45. Dwij's direction, in
his words: freebuff does the rest now, and the game must become 10x better across effects,
animations, fighting style, movement, vibe, setting, the game itself, the trials, the
concept, other elements, and game building.

Read this with `docs/handover-muse.md` (state, numbers, hard rules) and `docs/design/bugfix-log-round45.md` (what round 45 changed and the PC steps). This file is the work order. Items
marked **proposal** do not exist in the game yet. Everything else is grounded in the current
code.

## 1. State of play

- BUILD 45 is pushed to `main`: round 45 commit `d2c364c`, handover record `b51b76c`. BUILD
  44 is still the live build. Nobody calls BUILD 45 live until the PC publish and fresh live
  join in section 2.
- Round 45 was a cloud round, repo only: no Studio, no screenshots, no phone runs, no live
  publish. That proof is owed on the PC.
- What round 45 fixed, briefly: a repeatable +30 Marks farm (BootDone mid-trial restart),
  session locks that never released (nil UpdateAsync transform cancels on Roblox, fast
  rejoins stopped saving), profile read before lock, Trial Two had no arena bounds, Trial
  Two start destroyed a live Trial One carriage, last-second room joins paid the full clear
  purse, save races, cutscene Done accepted instantly, server-wide pause, kiosk buys with no
  phase check, snapshot spam.
- What round 45 upgraded: Trial One harder at the same 1:30 (waves 12/29/46/70, Moth damage
  8, cooldown 1.6; solo first-timer clear 57.7% to 50.3% in the balance model, four weak
  all-standing 98.2% to 94.5%, economy untouched); pack opening rebuilt (the stuck panel and
  leaked hum are gone, readable in ~0.65 s, selection drives USE); transitions (veils block
  input, exit veil lifts on readiness, audio fades at handoffs); phone contrast on compact
  only (DEPARTURES pill, secondary fill 0.55 to 0.25, text strokes); swing prediction, touch
  haptics, health ghost, Marks pop; per-frame work removed from MenuSky, TrialEffects, HUD
  timer, hover poll.
- Verification: `scripts/check.sh` exit 0, ALL CHECKS PASSED (StyLua, selene 0 errors,
  luau-lsp clean, 18 lune spec lines, Rojo build). Performance counts identical to round 44:
  menu 406 of 450 parts, touch 404, cutscene set 373, lights 12, emitters 8, beams 11, arena
  163, train 230. Ceilings: 450 parts, 12 lights, 8 emitters, 14 beams per set. Lights and
  emitters are AT ceiling; beams have 3 spare; menu has 44 parts spare, cutscene 77.
- Weakest item carried into round 46: the shared physical set. Concurrent rooms overlap
  visually, and Trial Two can start beside a live Trial One carriage (kept alive on purpose
  in round 45).
- Second watch: Trials board contrast 8.5 vs 8.8 at 1920 was judged measurement noise from
  code (static text, `LightInfluence = 0`, panel luma 15.0 both rounds). Remeasure, do not
  repaint on a guess.

## 2. Do first on the PC, in this order

Buffy alone unless marked **[Dwij]**.

1. Pull `main` on the PC copy (`C:\Users\dwijj\Documents\roblox-game`). Confirm HEAD is
1. `b51b76c` or later and the menu code stamps BUILD 45 (`src/client/Menu/MenuUI.luau`).
2. Run `scripts/check.sh` on the PC. It must exit 0 before publish. Selene fetches its API
2. dump normally on the PC; the cloud cache workaround in the round 45 log is not needed
2. there.
3. Open the place in Studio, confirm the menu reads BUILD 45.
4. Publish with the ribbon route (Studio 0.751): right-click the ribbon tab row, Add a tab,
4. + Add tools, search "publish", tick Publish and Publish As, then Publish As > MERIDIAN
4. card > Overwrite row > Grant Permissions > Publish > Done. **Stray clicks made private
4. places before. Do not delete anything in this step, and do not click any other place
4. card.**
5. Fresh live join: confirm BUILD 45 at 1280x901 and 1920x1080. Save the v45 still sets
5. (phone hub, live 1280, live 1920, live 568x320, hover, build crops) next to the v5 to v44
5. sets.
6. Phone 568x320 checks: DEPARTURES pill readable on the wet floor, secondary buttons at
6. rest, serial/tagline/quiet/stamp strokes, pack open/close/reopen with P, CLOSE and the
6. touch PACK button, pack opened during combat, menu exit veil into Trial One, cutscene
6. into trial with no world flash and no scaffold GameUI flash.
7. Three clean phone frame-time runs at 568x320, no call or screen share running. Target p95
7. under 18 ms. Report avg, p95, frames over 33.3 ms, console errors, same format as round
7. 44.
8. Two-client checks: one Bearer in Trial One while another starts Trial Two (carriage must
8. survive); one solo pause while a stranger runs a trial (pause is per room now, 5 minute
8. cap); late join into a nearly finished Trial One room pays +0 and shows the clear card.
9. Remeasure the 1920 Trials board at fixed elapsed time, same profile, median of N frames,
9. glyph-core percentile. Close the 8.5 vs 8.8 question with a number, either way.
10. **[Dwij]** Upload `assets/audio/CUT_VO_Toll_Line1_v2.mp3` (4.65 s, "Ninety seconds")
10. from the Creator Dashboard, then set the id on CUT_VO_Toll_Line1. Toll voice stays muted
10. until then. Buffy wires the id once Dwij hands it over; never guess an asset id.
11. **[Dwij]** Delete the stray private places: "Untitled Experience" (universe 10796201390,
11. places 113598743035623 and 113598743035622) and place 79188921577293 from round 18. Muse
11. and Buffy do not delete these.
12. **[Dwij]** One real Android phone run with the MicroProfiler, and a listen by ear to the
12. sound feel. Buffy prepares the checklist, Dwij holds the phone.
13. **[Dwij]** Public release: maturity questionnaire answers and Release publicly. The
13. place is private and unrated until he says so. No public push of anything without him.

Only after steps 1 to 9 land does round 46 start. If any check fails, that failure is the
round 46 brief, ahead of everything in section 3.

## 3. The 10x brief

Rules for every item below: weakest item first; one round, one BUILD stamp, one bug log;
every visual change ships with stills; every number change ships with the balance model or a
timing run; server authority is never traded for feel. **Stop rule: if a change breaks a
ceiling, pushes phone p95 over 18 ms, or fails `scripts/check.sh`, it does not ship. Revert
or pay for it in the same round.**

### 3.1 Effects / VFX

Budget reality: lights 12 of 12, emitters 8 of 8, beams 11 of 14, menu 406 of 450, cutscene
373 of 450. Every item states its cost and what pays for it. Reuse pools before adding
instances.

1. **Hit and kill feedback package** (TrialEffects, TrialHands). Baton connect: short gold
1. arc flash on the enemy, 6 to 10 pooled spark particles, damage number already pooled.
1. Kill: enemy folds into cold blue mist, one beam tether to the Bearer's Marks counter for
1. 0.3 s. Cost: 0 new lights, 0 new emitters (reuse the flare and hurt pools), +2 beams
1. worst case, paid from the 3 spare beams. Accept: stills at connect and kill frames, phone
1. p95 unchanged, Reduce Motion path kills shake and flash but keeps the mist.
2. **Watcher presence** (menu, hub). The eye already reads; add a slow iris tracking sway
2. toward the cursor or touch point and a faint gold rim pulse on the socket when a Patron
2. card is available. Cost: 0 parts, 0 lights, script only. Accept: before/after stills at
2. 1280 and 568x320, no contrast loss on tagline or stamp.
3. **Rain and wet floor life** (MenuScene, MenuStation). Round 43 finally drew the wet
3. floor; now sell it: pooled ripple rings on the platform (flat decals, recycled), lamp
3. reflections already in the baked mesh get a slow intensity breathe. Cost: +12 parts max
3. in menu (406 to 418, still under 450), 0 lights, 0 emitters. Accept: stills, p95 three
3. runs, ripples invisible in Reduce Motion.
4. **Train arrival and departure** (MenuTrain, TrialRide). Steam or harbour mist burst at
4. the carriage doors on arrival, gold window hum already wired; departure leaves a cold
4. blue light trail that fades in the fog. Cost: 1 emitter moved from the least-seen menu
4. emitter, name which one in the log; +1 beam. Accept: stills at arrival, doors, departure;
4. emitter count stays 8.
5. **Cutscene atmosphere pass** (CutsceneSet A to D). Within the 77 spare cutscene parts:
5. harbour water glints, distant crane silhouettes already trimmed in round 43 stay trimmed,
5. Patron entrances get a gold edge light from an existing light repositioned, not a new
5. one. Cost: parts stated per shot, lights stay 12. Accept: frame grabs at each of the 15
5. shot cues, real-time watch, not photo poses (see 3.7).
6. **Flare and bandage readability** (TrialEffects, TrialHud). Brass Flare already blinds;
6. add a rising gold column visible through the carriage so teammates read it as a signal,
6. bandage shows a soft paper-white wrap ring on the Bearer. Cost: +1 beam, 0 emitters.
6. Accept: two-client still, flare read at phone size.

### 3.2 Animations

No camera key, timing, or shot list changes without Dwij. Animation work is inside the
existing timings: anticipation, follow-through, easing, overlap.

1. **Baton swing set** (TrialHands, Anim, Ease). Three-swing chain (see 3.3) with distinct
1. arcs: horizontal, backhand, overhead. Anticipation 60 to 90 ms, fast strike, follow-
1. through overshoot, hands settle with a small lag. Swing prediction from round 45 must
1. keep working; server echo suppression window retested. Accept: frame grabs at
1. anticipation, contact, settle for each swing; `tests/anim.spec.luau` extended; no input
1. delay added.
2. **Enemy locomotion and tells** (TrialEnemyAnim). Moth: wingbeat rate rises before a dive
2. (the telegraph). Silt: drags, then lunges with a shoulder dip. Loam: slow plant, head
2. lowers before the heavy swing. Death: fold and mist, never a ragdoll pop. Accept: a new
2. player can name the incoming attack from the tell in a playtest note; stills per tell;
2. alive cap 8 unchanged.
3. **Bearer body** (TrialBody). Lean into turns, baton arm counter swings while running,
3. hurt flinch that does not steal control, bandage and search poses that read at phone
3. size. WalkSpeed and run speeds unchanged unless Dwij approves; this is pose, not stats.
3. Accept: stills running, turning, hurt, searching.
4. **Watchers and Patrons** (menu, aftermath, kiosk). Watcher eye blink on a slow irregular
4. timer, Patron card entrances slide with the pack beat language from round 45 (fast build,
4. ease-out land), Lamplighter and Tallyman get distinct entrance motion: warm rise vs cold
4. ledger snap. Accept: stills, no copy changes.
5. **Train and station motion** (MenuTrain, MenuStation, MenuSky). Departures board flip
5. animation on the minute, hanging sign sway already placed in round 43 gets a slow
5. pendulum, StarDust drift stays 22 dots. Cost: 0 parts. Accept: stills, board contrast
5. remeasured after any board touch.
6. **Menu and cutscene motion polish** (MenuFx, CutsceneRig). Slow smooth reveals are Dwij's
6. standing direction: audit every menu panel open/close for linear tweens and move them to
6. the shared Ease curves; cutscene character entrances get anticipation inside the locked
6. shot timings. Accept: tween inventory in the log, before/after stills, timings table
6. unchanged.

### 3.3 Fighting style

Server owns every number. Feel is client prediction plus feedback. Trial One stays 1:30,
economy unchanged unless Dwij approves.

1. **Three-hit baton chain** (**proposal**, TrialHands + TrialService validation). M1/F
1. chain: hit 1 and 2 standard, hit 3 overhead with wider arc and longer recovery. Damage
1. per hit tuned so total DPS matches today; balance model must show solo first-timer clear
1. staying in the 45 to 55% band. Server validates swing index and cooldown per Bearer; no
1. client-trusted damage. Accept: balance spec updated and green, exploit pass on the swing
1. remote.
2. **Hitstop and knockback** (TrialEffects, TrialFeedback). 40 to 70 ms local hitstop on
2. connect (client only, never server time), enemies knocked back by type: Moth far, Silt
2. medium, Loam barely. Camera micro-shake scaled by hit, off in Reduce Motion. Accept:
2. stills, p95 unchanged, careless-player clear rate does not rise.
3. **Enemy telegraphs and fairness** (TrialEnemyAnim, TrialData). Every damaging move gets a
3. readable tell at least 0.35 s out: Moth dive screech pitch, Silt lunge dip, Loam head
3. lower. Hurt direction indicator on the HUD needs the snapshot bearing field flagged in
3. round 45; add it server-side, render a gold edge tick. Accept: hurt bearing correct in
3. two-client test, no snapshot spam regression (send on change only).
4. **Dodge and positioning** (**proposal**, needs Dwij's yes). A short sidestep on double-
4. tap direction or a dedicated key, 0.25 s, no i-frames in v1, cooldown server-checked. If
4. Dwij says no, skip cleanly; positioning through arena layout is the fallback (see 3.6).
4. Accept: MoveGuard and moveguard spec cover it, phone control still one thumb plus
4. buttons.
5. **Co-op interplay** (TrialService, TrialHud). Flare marks enemies for teammates (gold
5. outline through walls, 3 s), bandaging a teammate is faster than self-bandage, reviving
5. or covering during search pays Favor, not Marks, so the economy holds. Accept: four-
5. Bearer balance bands hold, Favor sources listed in the log.
6. **Search under pressure** (TrialHud). Search progress ring (flagged in round 45) plus a
6. rising tick pitch like the pack land ticks; interrupted search keeps partial progress for
6. 5 s. Accept: stills at 25/50/100%, phone readable.

### 3.4 Movement

1. **Traversal feel** (TrialBody, MoveRule, MoveGuard). Acceleration and turn smoothing so
1. starting and stopping feel weighted, not icy; keep top speeds. Camera follow lag tuned
1. per DeviceTier. Accept: moveguard spec green, no speed validation false positives in live
1. join, stills of turn lean.
2. **Phone controls** (TrialHud, UIController). Baton, flare, bandage, pack, search and talk
2. targets at least 44 px, thumb-reach layout checked at 568x320, no button under the
2. DEPARTURES pill or save strip. Accept: annotated phone still with target sizes.
3. **Hub and train navigation clarity** (MenuHub, HubLogic). The next action is always lit
3. gold: claim, board, trial, kiosk. Wayfinding signs already in the set get contrast checks
3. like the boards. Accept: a first-time player reaches Trial One from the menu without a
3. hint popup, timed in a playtest note.
4. **Trial arena readability** (TrialLayout, TrialSet). Lanes, doors and vents read as spawn
4. sources before waves land; floor markings in cold blue, safe ground in warm light. No
4. layout dimension changes without a balance rerun. Accept: stills from Bearer spawn at
4. both trials, wave entry points named in the log.

### 3.5 Vibe and setting

Palette, names and copy are locked. This is depth inside the look: Brinewick harbour, gold
versus cold blue, fog 52/360, bloom threshold 0.8 or more, no SunRays, no DoF, no BlurEffect
in the menu.

1. **Ambient life** (MenuScene, MenuStation). Distant Passenger silhouettes on the far
1. platform, a harbour bell on the minute, gull cries far off, paper notices fluttering on
1. the kiosk wall. Cost: +10 parts max, paid from menu spare; silhouettes are flat parts, no
1. rigs. Accept: stills, sound ids only from the sound list rules (owned or free Creator
1. Store audio, ids recorded in `docs/sound-list.md` before code).
2. **Wet and worn materials** (MaterialLibrary, MenuTextures). Push the existing PBR sets:
2. wet concrete sheen under lamps, brass patina on the kiosk, carriage enamel chips near
2. doors. No new texture uploads without Dwij; reuse the 17 texture ids already in the
2. place. Accept: close stills at 1920, texture count unchanged in the performance budget.
3. **Signage and story dressing** (MenuStation, TextData). Departures board, Pier Nine and
3. Marlow Street signs, Harbor Line marks: every sign either tells the player where to go or
3. deepens the serial Nocturne mystery, none is filler. Copy changes need Dwij; placement
3. and contrast do not. Accept: sign inventory with contrast numbers, like the board
3. measurements.
4. **Sound design pass** (AudioDirector, SoundHooks, sound-plan). Layer the beds: harbour
4. water under the menu, carriage creak and rail rhythm in Trial One, platform wind and
4. distant Toll in Trial Two. Fades from round 45 are the floor, not the ceiling: crossfade
4. on phase change, duck beds under Patron lines. Toll voice waits for Dwij's clip. Accept:
4. Dwij listens by ear (section 2 step 12), no hard cuts in a full loop recording note.
5. **Lighting discipline** (AirRule, TrialGrade). Grade values in the handover (brightness
5. 0.12, TrialGrade 0.07, tunnel 0.06, gold target 0.45) are the baseline; any change is one
5. variable at a time with before/after stills and contrast remeasures. Accept: log table of
5. values, phone stills included.

### 3.6 Trials

1. **Round 46 design decision: the shared physical set.** Options: (a) one active room per
1. trial per server with a queue: simple, safe, caps concurrency, queue UI needed; (b) a set
1. instance per room at an offset: best feel, parts multiply per room, needs a room cap and
1. cleanup proof; (c) keep shared set, hide other rooms' rigs client-side: cheapest, search
1. spots and flares still shared server-side. **Dwij decides.** Buffy brings part counts and
1. p95 estimates for each before asking. Accept: two-client proof for whichever ships,
1. performance budget updated.
2. **Trial One depth** (TrialData, TrialLogic). Keep 1:30, counts and purse. Add wave
2. identity: wave 2 tests positioning (Silt lanes), wave 3 tests target priority (Moth dives
2. during Silt pressure), wave 4 tests nerve (Loam at RearDoor). Optional **proposal**: a
2. mid-trial Patron whisper choice at the calm window, Favor only, no Marks. Accept: balance
2. bands hold, wave intent written in the log, first-timer clear stays 45 to 55%.
3. **Trial Two depth** (TrialData, TrialService). 270 s, waves 20/85/150/215, bounds from
3. round 45 stay. Give each wave a platform story beat: lights fail sector by sector, the
3. Kiosk Brass Flare at 80 Marks becomes a real decision, Patron accept 50 plus flare vs
3. decline 20 stays. Accept: clear and decline paths both played in stills, economy table
3. unchanged.
4. **Patron choices and aftermath** (Aftermath, Progress). Fix the flagged design calls:
4. Patron double-dip, lost aftermath choice on disconnect, best clear time always reading
4. the full clock. Reward pattern in the handover (clears 1 to 5) is the spine; do not
4. renumber it without Dwij. Accept: aftermath spec covers disconnect mid-choice, progress
4. survives rejoin.
5. **Replay reasons** (**proposal**). Grade targets per trial (time, health, searches) shown
5. on the clear card, a weekly Signal modifier (for example fog thicker, Moths faster, purse
5. unchanged), and Retrace as the practice loop with no purse. All Favor or cosmetic rewards
5. unless Dwij approves economy changes. Accept: clear card stills, modifier list in the
5. log, no new currency.

### 3.7 Concept and the game itself

1. **First five minutes.** Menu, cutscene once with own avatar, hub, Trial One. Time each
1. beat on a fresh profile; the player must be swinging the baton inside five minutes with
1. zero reading of instructions. Cutscene is unskippable by Dwij's rule, so the hub to trial
1. path carries the speed. Accept: timed run note, fresh profile, phone and desktop.
2. **Cutscene proof.** A real-time end-to-end watch of the 15 shots with frame grabs at each
2. cue, not photo-mode poses. Fix any shot that reads wrong in motion inside the locked
2. timings. Accept: cue sheet with grabs, hidden/floating sweep updated.
3. **Loop clarity.** One sentence a player can repeat: ride the last train, survive the
3. Trials, earn the Patrons' Favor, learn what the Watchers want. Every screen either
3. advances that sentence or is decoration on probation. Accept: screen inventory in the log
3. with keep/cut calls for Dwij.
4. **Progression** (Progress, Aftermath, HubLogic). Marks buy, Gifts equip, Favor unlocks
4. Patron attention, Retrace rehearses, Signal modifies. Each needs a visible next goal in
4. the hub: short (next clear), mid (next Patron stage), long (serial Nocturne answers). No
4. gates in front of core play. Accept: hub stills showing all three goal layers, progress
4. spec green.
5. **Manhwa timeline events.** Dwij's direction: follow the manhwa timeline for events,
5. "20+" events, no Enter or event count cards. Build the event spine as data (Aftermath and
5. Progress already carry stages), one new event beat per round maximum, each with a still
5. and a copy line approved by Dwij. Accept: event table in the log, count grows without
5. card spam.
6. **Return tomorrow.** Daily Signal modifier, Patron stage waiting, a hub board that
6. changed overnight (departures, notices). Nothing punishes absence: no streak loss, no
6. decay. Accept: two-day profile test, board stills day one and day two.

### 3.8 Other elements and game building

1. **Performance discipline.** `tests/performance.spec.luau` and `docs/design/performance-
1. budget.md` update every round with real counts. Phone p95 under 18 ms, three clean runs,
1. reported every round that touches scene, effects or per-frame code.
2. **Test coverage.** Every fix lands with a spec or an extended spec: profile, trial,
2. balance, anim, audio, hub, menu, performance. The round 45 lesson stands: mocks must
2. match real Roblox semantics (nil UpdateAsync transform cancels). Audit one mock per round
2. against the real API.
3. **Round discipline.** BUILD stamp up by one, bug log per round, stills per visual change,
3. commit and push main, publish, fresh live join at both desktop sizes, weakest item named
3. for the next round. No round ships on code alone.
4. **Exploit pass per round.** One focused pass: remotes validated and rate limited, no
4. client-trusted currency or progress, DevHook gated to Studio plus attribute, bounds on
4. every arena. Speed validation beyond bounds only with live tuning data.
5. **Privacy and release.** Never upload Dwij's personal data, never push anything public
5. without him, stray places are his to delete, maturity answers and public release are his
5. call.

### 3.9 Round sequence

- **Round 46 (BUILD 46):** land BUILD 45 on the PC (section 2 steps 1 to 9), shared-set
  decision with Dwij and its implementation or queue, Trials board remeasure, hurt bearing
  plus search ring. Weakest item first: the shared set.
- **Round 47 (BUILD 47):** fighting style core: three-hit chain, hitstop and knockback,
  enemy tells, swing and enemy animation sets. Balance bands and phone p95 are the gates.
- **Round 48 (BUILD 48):** vibe and setting: ambient life, wet materials, signage contrast,
  sound beds, train arrival package. Stills and Dwij's ear are the gates.
- **Round 49+:** trials depth and concept: wave identity, Patron aftermath fixes, grade
  targets, Signal modifier, manhwa event beats one per round, first-five-minutes timing.
  Reorder freely if a weaker item appears; name it in the log and chase it first.

## 4. Hard rules, restated

- Camera keys, timings, shot list, copy, palette and every name he set stay as they are
  unless he asks. Names: Meridian, Brinewick, serial Nocturne, Harbor Line, last train 21:07
  at Marlow Street, Pier Nine, the Watchers, Patrons (Lamplighter, Tallyman of the Lower
  Ledger), Bearers, Trials, Marks, Gifts, Favor, Retrace, Signal, Conductors, Toll
  (Frequency 9), the Kiosk, the Passengers.
- AirRule: gold #FFC857, gold gradient #FFF0CC to #E0A040, fog 52/360, bloom threshold 0.8
  or more, no SunRays, no DoF and no BlurEffect in the menu.
- Ceilings per part set: 450 parts, 12 lights, 8 emitters, 14 beams. Round 44 left the menu
  at 406 parts (touch 404), cutscene set 373, lights 12, emitters 8, beams 11. Stay inside
  these.
- Phone frame rate target: p95 under 18 ms at 568x320 with clean runs and no call or screen
  share running. Report three runs.
- Every round: stamp the new BUILD number on the HUD, run stylua and scripts/check.sh, save
  stills, write docs/design/bugfix-log-roundNN.md and update performance-budget.md, commit
  and push main, then publish in Studio and confirm a fresh live join reads the new BUILD at
  1280x901 and 1920x1080.
- Publish route in Studio 0.751: right click the ribbon tab row, Add a tab, + Add tools,
  search "publish", tick Publish and Publish As, then Publish As > MERIDIAN card > Overwrite
  row > Grant Permissions > Publish > Done. Be careful: stray clicks made private places
  before.
- Privacy: never upload Dwij's personal data anywhere, never push anything public without
  him. Do not delete the stray places yourself, they are his to remove.
- Opening cutscene plays once for every player, no skip, shows his own avatar. Trial One
  stays 1:30. Build numbers only go up.

## 5. Hand-back checklist for Buffy

Every round, before calling it done:

- [ ] BUILD stamp incremented and visible in the live join stills.
- [ ] `scripts/check.sh` exit 0 on the PC, output noted in the log.
- [ ] Stills saved for every visual change, phone and desktop.
- [ ] Three clean phone p95 runs reported when scene, effects or per-frame code changed.
- [ ] `docs/design/bugfix-log-roundNN.md` written: findings, changes with file references,
  numbers before and after, not-done list with reasons, weakest item for the next round.
- [ ] `docs/design/performance-budget.md` counts updated from the real build, ceilings
  checked.
- [ ] Commit pushed to `main`, SHA recorded in the log.
- [ ] Published in Studio, fresh live join reads the new BUILD at 1280x901 and 1920x1080.
- [ ] `docs/handover-muse.md` state section updated: latest round, BUILD, commit SHA,
  weakest item, round chase list.
- [ ] This file updated if Dwij's direction changes; proposals that shipped stop being
  marked proposal.
- [ ] Buffy plan file `plans/roblox-game.md` brought up to date with every round, whoever
  ran it.
- [ ] Dwij told in one short line when a round lands or something needs him. No hyphen in
  messages to him, lowercase, short.


## 6. Trial Two close-out (round 54, BUILD 54)

Round 54 proved Trial Two end to end on one client and closed the rebuild
(pieces 1 to 6, rounds 49 to 54). The full record is in
`docs/design/bugfix-log-round54.md`; the counts and frame times are in
`docs/design/performance-budget.md` (Round 49 to Round 54 blocks). No gameplay
code changed in round 54; the proof found no gameplay bug.

**What Trial Two now does.** `TRIAL TWO: THE LONG PLATFORM`, clock 4:30, four
waves, 15 enemies solo (9 Silt, 6 Loam). Pay 60 Marks to enter; purse 200 Marks
plus 40 when every Bearer still stands (+240 solo). Two Silt more per wave for
each extra Bearer (2 Bearers 23, 3 Bearers 31, 4 Bearers 39). 85 to 150 s: the
outer span opens on the gold light; near enemies hold at x 8.4 or less, far
enemies at 13.6 or more. At 150 s the near deck falls away: every Bearer on it
takes 15 damage and moves to the far deck; wave 3 is hidden and its SpanEdge
Loam is the Warden (1.15 scale, 40 health, same rig). Kill the Warden once per
run for the core cut: +1 flare to every standing Bearer (toast `Core cut. One
flare returns to every coat.`). Wave 4 closes the count. A late join (after
67.5 s) clears with +0 Marks and no Patron Call. The clear card offers the
Patron Call: accept gives +50 Marks and a Mark that pledges one flare off every
later Trial Two run; decline costs 20 Marks and stays clean. The kiosk sells
Bandage 20, Iron Baton 60 and Brass Flare 80 (Brass Flare is owned for good
and adds one flare to every run).

**Numbers that back it** (Studio Play, small phone 568 x 320, one client,
`build/Place_r54.rbxlx`):

- Solo: Brass Flare bought 560 -> 480 Marks, flares 3 -> 4. Wave 2 clamp: near
  Silt x 0.9, far Loam x 13.6. Break: health 100 -> 85, Bearer moved to far
  slot 0 (20.0, 8.0), Warden `Loam8:w3:WARDEN:x1.15`, 1 warden. Core cut:
  flare 4 -> 3 -> 4, marks stay 480, toast shown, `coreCut=true` kept into
  wave 4; wave 4 has no Warden. Clear: +240 Marks (480 -> 720), saved
  `t2clears=1 t2best=270.0` (4:30 clock end). Patron accept (Lamplighter):
  +50 Marks (800 -> 850 in the clean repeat), saved `t2patron=lamplighter
  held=true`; the next run starts with 2 flares (3 - 1 pledge). Patron
  decline: -20 Marks (999 -> 979), saved `t2patron=none held=false`. Falls: 0
  in every clear run.
- 2, 3 and 4 Bearers by simulated seats and the rejoin hook (`dev seats`,
  `dev rejoin`): wave plans 23 / 31 / 39; wave 2 spawned 6 / 8 / 8 + 2
  pending; rejoin late at 100 s lands `same=true slot=0 joined=100
  spawn=0.0,3.0,4.0`; break bite 100 -> 85 and move to far slot 0 in all
  three; one Warden at x1.15 (second Loam); late clear +0 Marks with saved
  `t2clears` and `t2best` unchanged; a fresh run after CONTINUE starts solo
  (seats=1).
- Copy: no manhwa character, station or group name in any player-readable
  string. Three older lines carry ORV-coined terms (Dwij's own copy, kept,
  listed below).
- Phone frame time (Trial One wave 1, 12 s, three runs): p95 17.99 / 18.12 /
  17.94 ms, mean 18.02 ms, 2 of 3 under 18 ms; one frame of 33 ms or more in
  each run (40.6 / 53.4 / 48.9 ms); the MicroProfiler attempt did not
  reproduce a 33 ms frame (highest 19.57 ms), cause unnamed. 0 console errors.

**Still open** (what only Dwij or a later round can do):

- Real 4-Bearer run on a live server (only Dwij can run it: four accounts or
  devices). All 2 to 4 Bearer proof is simulated seats: a simulated seat only
  adds +2 Silt per wave and keeps the room open. There is no second
  character, so co-op bites, far-slot spawns for slots 1 to 3, enemy
  targeting, the core-cut event and +1 flare to other standing Bearers, the
  +40 team bonus with several real Bearers, each Bearer's own Patron
  aftermath, and real network timing are code and test coverage only.
- Real phone check of BUILD 54. Frame times are from this PC with the device
  simulator; Studio Play is vsync-capped at 60 fps.
- One frame of 33 ms or more in each of the three phone runs (40.6, 53.4,
  48.9 ms), 0.59 to 1.07 s after the first flare; the MicroProfiler did not
  catch a 33 ms frame; cause not named.
- Copy: three ORV-coined terms from earlier rounds in shipped copy, kept
  because Dwij set them. Loading screen (`TextData.Loading.FourthWall`, shown
  every boot): `The Fourth Wall has your ticket.` / `The Fourth Wall says:
  She counted the windows.` / `The Fourth Wall says: The reader is at the
  glass.` Opening cutscene sky line (`TextData.Cutscene.Sky[1]`): `[The
  Constellations are watching]`. Not drawn today: `TextData.Menu.SystemLines`
  (`The Constellations are watching.` / `The Star Stream runs above the
  line.` / `The Fourth Wall is still reading.`). One line edit each in
  `TextData.luau` when Dwij says so; no gameplay change.
- Co-op balance is unmodelled (extra counts only); the three design questions
  in `trial-two-manhwa.md` section 5 (title, odd-crossing cost, end point) are
  still Dwij's to confirm.
- Next-run flare count with Brass Flare owned and a Patron Mark held
  (3 - 1 + 1 = 3) is unit-tested only.
