# FREEBUFF master roadmap (MERIDIAN)

## A. Context
MERIDIAN is Dwij Joshi's original Roblox story game: a rain soaked harbour city, a last train, watching powers, sponsors with a price. It takes inspiration from the feeling of Omniscient Reader's Viewpoint but must not use its characters, scenes, art, music or signature terms. Goal: cinematic, readable co-op trials that run on phones.

Dwij's original brief asked for a direct ORV adaptation. This plan recommends staying original. Dwij decides; do not switch on your own.

## J. Constraints (read before anything)
- Locked unless Dwij says so: camera keys, timings, shot list, copy, palette, names (Meridian, Brinewick, Nocturne, Watchers, Patrons, Lamplighter, Tallyman, Bearers, Trials, Marks, Gifts, Favor, Retrace, Signal, Conductors, Toll), cutscene once with no skip, Trial One 1:30.
- Ceilings per set: 450 parts, 12 lights, 8 emitters, 14 beams. Phone p95 under 18 ms.
- Server decides damage, currency, rewards and progress.
- Do not publish, change visibility, delete places or upload assets without Dwij. Keep his personal data out of the repo.
- No full file rewrites, no duplicate modules, no silent removals. Inspect before editing. Never call something tested if you only read it.
- Keep one changelog entry per task (existing bug log format), bump BUILD, small commits.
- Anything marked proposal or "Dwij approves" waits for him.
- Older handovers are stale; the code at BUILD 106 wins.

---
## B. Existing architecture

Audited December 31, 2026 at commit `1e814d2` (Round 106, BUILD 106).

### Read this first
The repo is not an ORV game. It is **MERIDIAN**, an original story game (harbour city Brinewick, last train, Watchers, Patrons, Trials) that borrows ORV's emotional engine. It has its own locked names, palette, performance ceilings and a test suite. All recommendations build on it.

### How this was checked
- Static reading of the server core, networking, persistence, key shared modules and parts of the client.
- Ran the checks: StyLua passed, luau-lsp passed, every Lune spec passed, Rojo build and performance budget spec passed.
- **Not run:** selene (it could not download the Roblox API dump here).
- **Not tested:** Roblox Studio, live game, phone, multiplayer, audio, visuals.

### Inspection inventory
| Area | Depth |
|---|---|
| Server boot, RemoteService, Net, Validate, RateLimiter, DataService, SessionLock, GameLoopService | Read |
| TrialService (about 4,000 lines) | Combat, lifecycle, snapshot, purchase and action paths read; rest mapped by function |
| Progress, Config, Settings, DeviceTier, Palette | Read (Progress mostly) |
| TrialController, TrialEnemyAnim, TrialEffects, UIController, AudioData | Targeted sections only |
| Menu/*, Cutscene/*, TrialHud, TrialHands, TrialBody, TrialRide, set builders | Sizes, headers and counts only |
| assets, blender, tools, most of the 100+ round logs, design SVGs | Not inspected (except handovers, logs 105 and 106, parts of docs/orv) |

### Architecture map
```
Client                                   Server
init.client -> Controllers               init.server -> Services
  FlowController  <-- FlowState ----------- FlowService <-- FlowSignals <-- CutsceneService
  Menu/* (loading, station, panels)        DataService -> SessionLock -> DataStore
  Cutscene/* (15 shot opening)             RemoteService (profile, settings, ping)
  Trial/TrialController -- TrialAction --> TrialService (rooms, waves, combat, kiosk, patrons)
    TrialHud/Hands/Body/Effects/Anim <---- TrialState snapshot
  UIController (hub HUD, settings)         GameLoopService (generic round loop)
Shared: TrialData, TrialLogic, Progress, HubLogic, TextData, AudioData, Anim, Ease, AirRule
Sets built in code: TrialTrain, TrialSet, TrialLampFloor, TrialTwoRun
```

### System by system
| System | State | Files | Keep or change |
|---|---|---|---|
| Networking | Good. Typed `Net`, one action remote, rate limit 30/s, server owns results | Net, TrialService.onAction | Keep the pattern |
| Persistence | Good with gaps. UpdateAsync, retries, session lock, merge guard | DataService, SessionLock, Progress | Harden (P1) |
| Combat | Three-hit baton chain, server dodge with i-frames, knockback, hurt recovery, flare, bandage | TrialService, TrialLogic, TrialData | Extend, do not replace |
| Enemies | Silt, Loam, Moth, Soot, Warden variant. Direct movement and windup attacks | TrialService, TrialSet, TrialEnemyAnim | Extend |
| Trials | One (90 s), Two (270 s), Three behind `BuildLampFloor=false`, Two rework behind `BuildTrialTwoRework=false` | TrialData, TrialService | Finish before adding more |
| Progression | Marks (cap 999), kiosk goods, Patron marks, best times, `gifts` list | Progress | Expand with a migration |
| Animation | Procedural CFrame only. No `Animator` or `LoadAnimation` anywhere | TrialHands, TrialBody, TrialEnemyAnim | Keep for creatures; consider rigged clips for Bearers |
| Audio | Central cue table; two cues have empty ids (one is the dodge) | AudioData, AudioDirector | Fill and extend |
| UI | Large hand-built HUD plus an older scaffold hub HUD | TrialHud, UIKit, UIController | Consolidate |
| Accessibility and input | ReduceMotion, CameraKick, volume, keyboard, mouse, touch. No trial gamepad bindings found | Settings, TrialController | Add gamepad and quality tiers |
| NPCs, dialogue, open world | None found (no ProximityPrompt, dialogue system or walkable town) | n/a | New work |

### Findings, most important first
1. **Franchise terms in shipped copy (P0, decision).** `TextData.luau` has Fourth Wall loading lines, `[The Constellations are watching]`, and unused Constellations and Star Stream lines.
2. **Docs disagree with code (P0).** Handover files describe BUILD 44/45. The repo is BUILD 106. An agent trusting them will redo finished work (dodge, three-hit chain and hurt bearing already exist). The live build number is unverified.
3. **One physical set per server (P0 for multiplayer).** Rooms share geometry, so concurrent runs overlap, and Trial Two has to remove the train set. This blocks parties and raids.
4. **Balance has drifted (P1).** The balance model now gives a solo first timer 59.3% clear. The work order asks for 45 to 55% (round 45 logged 50.3%). The spec still passes, so it does not enforce that band. Careless solo 2.7%, four weak players 100% room clear.
5. **Position is client owned (P1).** Swing reach reads the character's `HumanoidRootPart.Position`. I found no server speed or teleport check, so a cheater can likely teleport to targets.
6. **Enemy parts are posed on both sides (P1, verify in Studio).** The server writes part CFrames on a 0.1 s tick while the client animates the same parts each frame. Expect possible snapping and wasted bandwidth.
7. **Save edge cases (P1).** A lock-blocked player stays memory only for the whole session. If every save retry fails on leave, the record is still dropped and the lock released.
8. **Oversized modules (P1).** TrialService about 4,000 lines, TrialHud about 3,000.
9. **Schema will not scale (P1).** Separate fields per trial (`trialTwo...`, `trialThree...`).
10. **Scaffold leftovers (P2).** GameLoopService runs an Idle/Active loop unrelated to Trials, and UIController's hub HUD displays it.
11. **Trial Two rework looks unfinished (P2).** Round 106 log: fire is three flat Neon sheets with no light, smoke or sound.
12. **Phone performance is stale (P1).** Last valid p95 was 17.86 ms at round 93 per log 106. Target is under 18 ms, so there is almost no headroom.

### What should stay unchanged
Server authoritative damage and economy, `Net`, pure shared logic with Lune specs, SessionLock tombstone release, the dev hook gating, the opening cutscene, and locked names and camera timings.

---
## C and D. Required changes and sequence

## Order and why
1. DOC-01, DEC-01: stop wrong assumptions before code.
2. ARC-01: split files so later edits are safe.
3. ARC-02, DAT-01: rooms and saves decide how everything else is built.
4. SEC-01, NET-01, BAL-01: trustworthy, smooth, measured.
5. CMB-01, CMB-02, INP-01, GFT-01: the fun.
6. VFX-01, TRL-02, AUD-01, UI-01: polish on a stable base.
7. WLD-01, BOS-01, then QA-01.

---
## E. Tasks

## Milestone 1: foundation

### DOC-01: One source of truth
- **Priority:** P0
- **Current state:** Handovers say BUILD 44/45; repo is BUILD 106
- **Problem:** Agents act on old facts
- **Desired outcome:** One current state file
- **Relevant files:** docs/handover-*.md, src/shared/BuildInfo.luau
- **Modify:** README.md, old handovers (add a superseded note)
- **New files:** docs/STATE.md (new)
- **Depends on:** None
- **Instructions:** Record repo BUILD, last verified live BUILD (ask Dwij or read it in a live join), flags, open items, hard rules. Link it from README.
- **Gameplay:** None
- **Visual:** None
- **Animation:** None
- **Sound:** None
- **Performance:** None
- **Security:** Never put personal data or secrets in it
- **Test:** Read every claim against code
- **Accept:** A new agent can state build, flags and next task from one file

### DEC-01: Franchise terms in copy
- **Priority:** P0
- **Current state:** TextData has Fourth Wall, Constellations and Star Stream lines
- **Problem:** Identifies another franchise
- **Desired outcome:** Original wording
- **Relevant files:** src/shared/TextData.luau
- **Modify:** src/shared/TextData.luau, text specs
- **New files:** None
- **Depends on:** Dwij's approval (he set this copy)
- **Instructions:** List each line with a proposed replacement such as 'The Watchers are watching'. Change only approved lines. Search all src for the terms.
- **Gameplay:** None
- **Visual:** Same layout; check length on phone
- **Animation:** None
- **Sound:** None
- **Performance:** None
- **Security:** None
- **Test:** lune run tests/text.spec.luau; view loading and cutscene
- **Accept:** No franchise term in any player-readable string, or Dwij's written decision to keep it

### ARC-01: Split TrialService and TrialHud
- **Priority:** P1
- **Current state:** About 4,000 and 3,000 lines
- **Problem:** Every edit is risky
- **Desired outcome:** Small modules, same behaviour
- **Relevant files:** src/server/Services/TrialService.luau, src/client/Trial/TrialHud.luau, tests/trial/*
- **Modify:** src/server/Services/TrialService.luau, TrialHud.luau, specs that read source text
- **New files:** src/server/Trial/{Rooms,Waves,Combat,EnemyBrain,Kiosk,Patrons,Snapshot,DevCommands}.luau; src/client/Trial/Hud/* (all new)
- **Depends on:** DOC-01
- **Instructions:** Move one concern per commit. Run checks after each. Some specs may assert on source strings: update them to test behaviour. No balance or visual change.
- **Gameplay:** Identical
- **Visual:** Identical
- **Animation:** Identical
- **Sound:** Identical
- **Performance:** No new per-frame work
- **Security:** Dev commands stay Studio gated
- **Test:** scripts/check.sh per commit; one full run of Trials One and Two in Studio
- **Accept:** No module over about 800 lines; all specs green; playthrough matches

### ARC-02: Per-room sets
- **Priority:** P0
- **Current state:** One train and one platform set shared per server; rooms overlap
- **Problem:** Concurrent runs collide; no parties
- **Desired outcome:** Each room owns its geometry
- **Relevant files:** src/server/Services/TrialService.luau, src/server/TrialTrain.luau, TrialSet.luau, TrialLampFloor.luau; client set lookups
- **Modify:** The files listed, TrialEffects, TrialEnemyAnim, TrialRide, TrialGrade
- **New files:** src/server/Trial/SetPool.luau (new)
- **Depends on:** ARC-01
- **Instructions:** Set builders take an origin CFrame. Make every hard-coded coordinate (bounds, spawns, span box, fire) relative to it. Name set folders by room id and put that id in the snapshot so the client stops finding sets by fixed name. Cap 2 live rooms at first, queue with a clear message. Destroy on empty. Request streaming at the destination before teleport.
- **Gameplay:** Same layouts and timing
- **Visual:** No visible neighbouring room
- **Animation:** Same
- **Sound:** Sounds local to room
- **Performance:** Count parts, lights and emitters per server with 2 rooms; measure phone p95
- **Security:** Server assigns rooms; client never picks an origin
- **Test:** Studio with 2 and 4 clients: start both trials together, leave, rejoin
- **Accept:** No overlap; counts return to baseline after rooms close

### DAT-01: Harden saves and schema v5
- **Priority:** P1
- **Current state:** Lock-blocked player stays memory only; failed leave save still releases; per-trial fields; Marks cap 999
- **Problem:** Silent progress loss; schema does not scale
- **Desired outcome:** Safe, visible, extensible saves
- **Relevant files:** src/server/Services/DataService.luau, src/server/SessionLock.luau, src/shared/Progress.luau
- **Modify:** Those files, src/shared/Net.luau, profile and progress specs
- **New files:** src/shared/Migrations.luau (new)
- **Depends on:** ARC-01
- **Instructions:** Retry lock acquire in background and reload before writing. On failed final save, log and keep the lock until TTL. Show a persistent session-only banner. Add trials map, gifts, records, pages; migrate every old version; keep unknown fields. Review why Marks caps at 999.
- **Gameplay:** No progress lost on upgrade
- **Visual:** Plain warning banner
- **Animation:** None
- **Sound:** None
- **Performance:** Respect DataStore request budgets
- **Security:** Client never writes progress
- **Test:** Specs with real v1 to v4 shapes; Studio store rejoin and two-server test
- **Accept:** Old saves load with the same values; failure is visible

### SEC-01: Server movement check
- **Priority:** P1
- **Current state:** Swing reach and bounds trust client position; no speed check found
- **Problem:** Likely teleport-to-hit
- **Desired outcome:** Impossible movement cannot earn hits
- **Relevant files:** src/server/Services/TrialService.luau (Combat after ARC-01)
- **Modify:** Combat, Rooms
- **New files:** src/server/Trial/MoveCheck.luau (new)
- **Depends on:** ARC-01
- **Instructions:** Each tick compare flat displacement with walk speed times dt plus tolerance and any server dodge or knockback. On violation, set the character back and ignore swings for 0.5 s. Log only at first. Evaluate Roblox Server Authority separately in a branch.
- **Gameplay:** No false positives at 300 ms latency
- **Visual:** None
- **Animation:** None
- **Sound:** None
- **Performance:** One vector check per player per tick
- **Security:** This is the security task
- **Test:** Specs for the pure rule; Studio latency simulation
- **Accept:** No false flags in 20 clean runs; scripted teleport gets no hit

### NET-01: Stop double posing enemies
- **Priority:** P1
- **Current state:** Server writes enemy parts on 0.1 s tick; client also writes each frame
- **Problem:** Likely snapping and wasted traffic
- **Desired outcome:** Smooth enemies
- **Relevant files:** src/server/Services/TrialService.luau poseSilt, poseMoth, src/client/Trial/TrialEnemyAnim.luau
- **Modify:** Both
- **New files:** None
- **Depends on:** ARC-01
- **Instructions:** First record it in Studio with 2 clients to confirm. Then the server moves only a root or publishes position and state; client owns all part poses.
- **Gameplay:** Hit positions unchanged
- **Visual:** Tells at least as clear
- **Animation:** Same poses, interpolated
- **Sound:** None
- **Performance:** Measure receive KB/s before and after
- **Security:** Server position stays authoritative
- **Test:** Latency test; death scatter; Warden
- **Accept:** No visible snapping; bandwidth down

### BAL-01: Restore balance band
- **Priority:** P1
- **Current state:** Model: solo first timer 59.3% clear; target 45 to 55%
- **Problem:** Too easy and unguarded by tests
- **Desired outcome:** In band and enforced
- **Relevant files:** src/shared/TrialData.luau, tests/trial/balance_model.luau, tests/balance.spec.luau
- **Modify:** TrialData, balance.spec
- **New files:** None
- **Depends on:** None
- **Instructions:** Find which round moved it. Tune one value at a time (damage or cooldown first, not counts or economy without Dwij). Add an assert for the band.
- **Gameplay:** Careless stays low; co-op stays fair
- **Visual:** None
- **Animation:** None
- **Sound:** None
- **Performance:** None
- **Security:** Economy values untouched
- **Test:** lune run tests/balance.spec.luau
- **Accept:** Band asserted and green; 3 human playtests noted

## Milestone 2: combat and progression

### CMB-01: Facing, buffer, dodge cancel
- **Priority:** P1
- **Current state:** Swing hits nearest enemy in any direction
- **Problem:** Aim does not matter; inputs feel dropped
- **Desired outcome:** Responsive aimed combat
- **Relevant files:** src/shared/TrialLogic.luau, Combat, src/client/Trial/TrialController.luau
- **Modify:** Those and specs
- **New files:** None
- **Depends on:** BAL-01, NET-01
- **Instructions:** Server checks a 140 degree arc (180 for hit 3) from root look vector. Client buffers 0.15 s. Allow dodge only in recovery. Soft turn toward a near target on touch.
- **Gameplay:** Balance stays in band
- **Visual:** Arc matches hit area
- **Animation:** Recovery can be cancelled
- **Sound:** No change
- **Performance:** Negligible
- **Security:** All checks server side
- **Test:** Specs for arc and timing; phone playtest
- **Accept:** Behind enemies are not hit; no eaten inputs

### CMB-02: Counter and poise
- **Priority:** P1
- **Current state:** No parry or stagger system
- **Problem:** Limited mastery
- **Desired outcome:** A skill ceiling
- **Relevant files:** src/shared/TrialData.luau, TrialLogic.luau, Combat
- **Modify:** Those, HUD, controller
- **New files:** None
- **Depends on:** CMB-01; Dwij approves
- **Instructions:** Counter window 0.2 s, latency allowance max 0.1 s, miss costs 0.5 s. Poise per enemy; counter and hit 3 break it. Add key, gamepad and touch button.
- **Gameplay:** Optional for clearing Trial One
- **Visual:** Gold snap ring
- **Animation:** Counter and stagger poses
- **Sound:** Distinct ring
- **Performance:** Reuses pools
- **Security:** Server judges timing
- **Test:** Specs at window edges; latency test
- **Accept:** Fair at 200 ms; balance band holds

### INP-01: Gamepad and key clash
- **Priority:** P1
- **Current state:** No trial gamepad bindings found; P means pack and settings
- **Problem:** Console players cannot play; confusion
- **Desired outcome:** Full input on 3 device types
- **Relevant files:** src/client/Trial/TrialController.luau, src/client/Controllers/UIController.luau, src/shared/Config.luau
- **Modify:** Those, HUD
- **New files:** None
- **Depends on:** ARC-01
- **Instructions:** One action map. Check current docs for Input Action System. Glyphs follow last input.
- **Gameplay:** Same actions everywhere
- **Visual:** Correct glyphs
- **Animation:** None
- **Sound:** None
- **Performance:** None
- **Security:** Same server validation
- **Test:** Controller, keyboard, touch emulator
- **Accept:** Trial One finishable on each

### GFT-01: Gifts and Patron path
- **Priority:** P1
- **Current state:** Patron choice and gifts field exist; no abilities
- **Problem:** Choice has little effect
- **Desired outcome:** First 3 actives and 3 passives
- **Relevant files:** src/shared/Progress.luau, TrialData.luau, Aftermath.luau, Combat
- **Modify:** Those, Net types, HUD
- **New files:** src/shared/GiftData.luau, src/server/Trial/Gifts.luau (new)
- **Depends on:** DAT-01, CMB-01; Dwij approves names
- **Instructions:** Follow COMBAT_AND_SKILL_DESIGN.md. Ship Lantern Ring first end to end, then the rest, then Strain, then ultimate. Add one TrialAction named Gift. Server owns Charge, cooldown, targets.
- **Gameplay:** Each gift does a different job
- **Visual:** Patron shape language
- **Animation:** Per gift table
- **Sound:** Per gift table
- **Performance:** Pooled; no new lights
- **Security:** Reject unowned or unequipped gifts
- **Test:** Specs per gift; balance with each; 4 client test
- **Accept:** No gift changes solo clear rate by more than 8 points

## Milestone 3: visual and audio

### VFX-01: FxKit and quality setting
- **Priority:** P2
- **Current state:** Effects live inside TrialEffects; no quality option
- **Problem:** Hard to extend or scale down
- **Desired outcome:** Data driven pooled effects
- **Relevant files:** src/client/Trial/TrialEffects.luau, src/shared/Settings.luau, DeviceTier.luau
- **Modify:** Those, settings UI
- **New files:** src/client/Fx/FxKit.luau, src/shared/FxData.luau (new)
- **Depends on:** ARC-01
- **Instructions:** Build pool, budget and cleanup. Move hit, kill, dodge, flare. Add EffectsQuality (needs numeric or enum support in Settings.sanitize). Add hit feedback per blueprint.
- **Gameplay:** Tells never reduced
- **Visual:** Blueprint effect sheet
- **Animation:** Hitstop client only
- **Sound:** Cue field per recipe
- **Performance:** Low tier caps; no growth after 10 restarts
- **Security:** Cosmetic only
- **Test:** Leak test; phone p95
- **Accept:** p95 under 18 ms; no leaked instances

### TRL-02: Finish burning platform rework
- **Priority:** P2
- **Current state:** Behind BuildTrialTwoRework=false; 3 flat Neon fire sheets
- **Problem:** Unfinished look
- **Desired outcome:** Shippable run
- **Relevant files:** src/server/TrialTwoRun.luau, src/shared/TrialTwoRunRules.luau, TrialData.luau
- **Modify:** TrialTwoRun, client effects, AudioData
- **New files:** None
- **Depends on:** VFX-01, ARC-02
- **Instructions:** Layered moving fire, smoke, one repositioned light, roar loop, heat grade. Then playtest and flip the flag only with Dwij's yes.
- **Gameplay:** Rules already logged in round 106
- **Visual:** Reads as fire at phone size
- **Animation:** Panel shudder before drop
- **Sound:** Fire, crack, fall
- **Performance:** Name the light and emitters reused
- **Security:** Fire kill stays server side
- **Test:** 9 proof cases from round 106 plus stills
- **Accept:** Full run clean; Dwij approves

### AUD-01: Sound layers
- **Priority:** P2
- **Current state:** Central table; empty ids
- **Problem:** Quiet or flat moments
- **Desired outcome:** Layered audio
- **Relevant files:** src/shared/AudioData.luau, src/client/Audio/AudioDirector.luau, docs/sound-list.md
- **Modify:** Those
- **New files:** None
- **Depends on:** Dwij uploads or approves audio
- **Instructions:** Fill dodge first. Add beds, tells, low health, boss silence, subtitles for voice.
- **Gameplay:** Tells audible
- **Visual:** Subtitles
- **Animation:** None
- **Sound:** The task
- **Performance:** Limit concurrent voices
- **Security:** Permitted assets only
- **Test:** audio spec; listen on phone speaker
- **Accept:** No empty id used by a live action

### UI-01: Signal UI kit
- **Priority:** P2
- **Current state:** Mixed styles, red primary palette, scaffold HUD still present
- **Problem:** Feels assembled from parts
- **Desired outcome:** One language
- **Relevant files:** src/client/UI/UIKit.luau, src/shared/Palette.luau, Theme.luau, src/client/Controllers/UIController.luau, src/server/Services/GameLoopService.luau
- **Modify:** Those, HUD, panels
- **New files:** src/client/UI/SignalCard.luau (new)
- **Depends on:** ARC-01, INP-01
- **Instructions:** Build the card and trial announcement from UI_UX_DESIGN.md. Confirm nothing else reads LoopPhase, then remove the round loop and its HUD readout.
- **Gameplay:** Never blocks input
- **Visual:** Spec in UI doc
- **Animation:** 0.3 s in, 0.2 s out, ReduceMotion fades
- **Sound:** Chime
- **Performance:** No per-frame layout
- **Security:** None
- **Test:** 568x320, 1280x901, 1920x1080
- **Accept:** No overlap; old HUD gone; specs updated

## Milestones 4 to 6: world, boss, polish

### WLD-01: Pier Nine hub and reactive Watchers
- **Priority:** P2
- **Current state:** Menu scene only; no walkable space
- **Problem:** No sense of place
- **Desired outcome:** Small living hub
- **Relevant files:** src/client/Menu/*, src/shared/HubLogic.luau, src/server/Services/FlowService.luau
- **Modify:** FlowService, FlowController, HubLogic
- **New files:** src/server/Hub/HubSet.luau, src/shared/WatcherLines.luau (new)
- **Depends on:** ARC-02, UI-01; Dwij approves
- **Instructions:** Kiosk, board, shrines, party bench. Server flags pick one Watcher line per deed. 3 Torn Pages per trial.
- **Gameplay:** Skippable; continue still one tap
- **Visual:** Art bible
- **Animation:** Idle prompts
- **Sound:** Ambient bed
- **Performance:** Own part budget, proposal 450
- **Security:** Server grants pages
- **Test:** First-time and returning walkthrough
- **Accept:** Next goal found in 15 s without help

### BOS-01: The Conductor
- **Priority:** P2
- **Current state:** Warden is the only elite
- **Problem:** No peak moment
- **Desired outcome:** 3 phase boss
- **Relevant files:** src/shared/TrialData.luau, Waves, EnemyBrain
- **Modify:** Those, client anim, audio
- **New files:** src/server/Trial/Boss.luau (new)
- **Depends on:** CMB-02, VFX-01; Dwij approves where it sits
- **Instructions:** Data driven phases per COMBAT doc; reuse panel drop logic.
- **Gameplay:** Every attack has a tell of at least 0.35 s
- **Visual:** Silhouette first, then light
- **Animation:** One pose set per attack
- **Sound:** Theme after silence
- **Performance:** Within per-room ceiling
- **Security:** Server health and phase
- **Test:** Solo and 4 player; wipe and rejoin
- **Accept:** Clearable solo; no soft lock

### QA-01: Release gate
- **Priority:** P1
- **Current state:** Frame time last measured round 93 per log 106; co-op proven with simulated seats
- **Problem:** Unknown real performance
- **Desired outcome:** Verified release
- **Relevant files:** src/shared/BuildInfo.luau, docs/design/performance-budget.md
- **Modify:** Docs
- **New files:** None
- **Depends on:** All shipped tasks
- **Instructions:** Real Android phone, 4 real clients, unexplained 33 ms frame, selene, maturity questionnaire answered by Dwij.
- **Gameplay:** No blockers
- **Visual:** Stills
- **Animation:** Check
- **Sound:** Listen
- **Performance:** p95 under 18 ms
- **Security:** Exploit pass on every remote
- **Test:** Checklist below
- **Accept:** Dwij signs off; nothing claimed untested

---
## F. Visual specification: art

### Pitch
You ride the last train. Something is watching, and it pays. Survive the Trials, decide whose light you carry, and find out what the Watchers want.

### Pillars
1. **You are being watched.** Every good or cowardly act gets a visible reaction.
2. **Every gift has a price.** Patron power is always a trade.
3. **Readable first, spectacular second.** A phone player sees the threat before the glow.
4. **The city remembers.** The world changes after each Trial.

### Colour
| Role | Value | Meaning |
|---|---|---|
| Gold | #FFC857 (gradient #FFF0CC to #E0A040) | Player, safety, next action |
| Cold blue | around #7FB8FF (proposal) | Threat, spawn mouths, cold |
| Night | #05080F | Ground of every panel |
| Enamel | #0F384C | Records and boards |
| Danger red | #FF3B4E | Damage to you only |

`Palette.luau` still calls red the primary. Re-point it to this table so UI and world agree (task UI-01).

### Faction identity (proposal)
| Patron | Shape | Motion | Sound | Material |
|---|---|---|---|---|
| Lamplighter | Circles, rising columns | Slow rise, soft settle | Glass chime, breath of flame | Warm Neon, brass |
| Tallyman | Ruled lines, squares | Snap, stepped | Pen scratch, abacus click | Paper, ink, cold steel |
| Moth | Triangles, scatter | Flutter, sudden dart | Wing rustle | Dust, translucent parts |

### Rules
- **Type:** existing `Theme.luau` fonts. Michroma for Signal headers, Oswald for labels, BuilderSans for body, RobotoMono for numbers. Keep Bangers to damage pops only.
- **Lighting:** dark base, warm pools, cold mouths. One variable change per round with before and after stills. Bloom threshold 0.8 or more; no SunRays, DoF or blur in the menu (existing AirRule).
- **Materials:** wet concrete, enamel, brass, soot stone. Reuse uploaded textures first.
- **Effects hierarchy:** 1 threat tell, 2 your hit, 3 Patron power, 4 ambience. Lower tiers dim when a higher one plays.
- **Camera:** never takes control mid-fight. Existing cutscene keys stay locked.
- **Sound:** harbour water, rail rhythm, one bell, one radio voice. Silence before bosses. Only owned or permitted audio.

---
## F. Effects, animation, sound

### Architecture: one client FX kit
New `src/client/Fx/FxKit.luau` (pools, budgets, cleanup, quality tier) and `src/shared/FxData.luau` (recipes). An effect is data: stages with time, pooled part or emitter, colour, size curve, sound cue, camera kick. The server sends only the event and position (it already does). TrialEffects keeps working and moves onto the kit one effect at a time.

Each effect defines: wind-up, activation, main, impact, secondary, recovery, cleanup. Cleanup returns to the pool on a timer and also on trial stop and character reset.

### Effect sheet
| Moment | Look | Timing | Cheap tier |
|---|---|---|---|
| Baton 1 and 2 | Thin gold arc | 0.12 s | Arc only |
| Baton 3 | Wide overhead arc, floor dust ring | 0.18 s wind-up | No ring |
| Hit | 2 frame Highlight, 6 sparks, 50 ms hitstop | 0.15 s | 3 sparks |
| Kill | Body scatters (exists), cold mist folds inward | 0.5 s | Scatter only |
| Dodge | Short trail, dust | Dodge length | Trail |
| Counter | Gold ring snap, 80 ms hold | 0.25 s | Ring |
| Hurt | Red edge from hit bearing | 0.4 s | Same |
| Enemy tell | Gold marks plus rising pitch (tell stays readable with effects off) | Windup | Never reduced |
| Fire wall | Layered Neon with jittering heights, 1 moved light, 2 emitters, roar loop | Continuous | Sheets and sound |
| Signal card | Line draws, panel opens, text types | 0.3 s in, 0.2 s out | Fade |

### Budgets (existing ceilings, per set: 450 parts, 12 lights, 8 emitters, 14 beams)
The menu and arena are at the light ceiling, and the menu at the emitter ceiling. The train uses 8 lights and 3 emitters, so it has room. Pay for every new light or emitter by naming the one removed. Proposal for live FX: at most 60 pooled FX parts and 4 bursts per second per client on the low tier.

### Animation
- Keep procedural animation for creatures.
- For Bearers, prototype rigged clips (idle, run, 3 swings, dodge, counter, hurt, down, revive) with Animator, priorities and markers, against the current procedural version. Switch only if it looks better on a phone. Uploading animations needs your account.
- Markers drive sound and VFX. The server never trusts them for damage.
- Stop the server from posing enemy limbs; it moves a root, the client poses (task NET-01).

### Camera and cinematics
Boss intro at most 4 s, skippable for repeat viewers, never while anyone in the room is taking damage. Finishers are visual overlays with no movement lock. Opening cutscene rules stay.

### Lighting and environment
Scenario grades via existing TrialGrade: calm (warm), wave (cooler), boss (desaturated with gold key). Ambient: hanging signs, water glints, distant silhouettes, stopped clock that moves once after a clear.

### Sound
| Layer | Content |
|---|---|
| Bed | Harbour water (menu), rail rhythm (One), platform wind (Two) |
| Feet | Wet metal, wood, stone |
| Combat | Swing, hit, kill, counter, per enemy tell |
| UI | Card open, choice, Marks |
| Voice | Toll (radio filtered), Patron whispers with subtitles |
| State | Low health heartbeat, boss silence then theme |
Fill the empty dodge id first. Duck beds under voice.

---
## F. Interface

### System
One card language: #05080F panel at 0.12 transparency, 1.5 px gold border, header strip in Michroma, body in BuilderSans, 8 px spacing grid, minimum touch target 44 px, safe area aware. Layout in scale plus size constraints. All motion through `Ease` and honours ReduceMotion.

### Trial announcement (the signature moment)
- **Layout:** top centre, width min(560 px, 90% of screen). Row 1 `SIGNAL 09 // TRIAL TWO`. Row 2 title. Row 3 goal. Row 4 failure condition and reward.
- **Timing:** 0.00 s chime and a 1 px gold line draws outward. 0.15 s panel opens vertically. 0.30 s title types at 40 characters per second. Holds 3 s. Then shrinks into the objective tracker at top left (0.35 s).
- **Behaviour:** tap to collapse. Never blocks input or covers enemies on a 568x320 screen (compact version is title and goal only).

### Screens
| Screen | Design |
|---|---|
| HUD | Bottom left health, bottom right action buttons in a thumb arc, top left objective, top right Marks and timer |
| Watcher feed (proposal) | Right edge, max 2 short lines, fades in 3 s, off switch |
| Profile | Patron sigil, Gifts, Records, best times |
| Gift choice | Three cards, each showing gain and price side by side |
| Kiosk and pack | Keep current rebuild; restyle only |
| Clear and fail | Grade, what you did well, one next goal, Retry |
| Party | 4 small health bars with Patron icon |
| Settings | Add Effects Quality (Auto, Low, High), Watcher feed, Damage numbers |
| Dialogue | Bottom card with speaker sigil, advance on tap |
| Save warning | When memory fallback is active, a persistent plain banner: progress will not save this session, rejoin |

### Input
Add gamepad (swing R2, dodge B, counter L2, gift Y, flare R1, interact X) and show the right glyph per device. Use the Input Action System if Freebuff confirms it in current docs.

### Clean up
Retire the old hub HUD that shows the generic round phase. Resolve P meaning both pack and settings by giving settings Esc style access outside trials.

---
## F. Combat and Gifts

### What exists (do not rebuild)
Three-hit chain (cooldowns 0.6, 0.6, 1.1 s; third hit does 2x with 7.5 reach, others 6), server dodge (0.9 s cooldown, i-frames), knockback, post-hit recovery, windup tells, flare stun, bandage, search, kiosk.

### Problems to fix first
- Clear rate above the target band (59.3% against 45 to 55%).
- Swing picks the nearest enemy in a full circle, so facing and aiming do not matter.
- Server moves the character for dodge and knockback while the client owns physics. Test at 150 and 300 ms simulated latency.

### Changes
1. **Facing arc:** hits need the target within about 140 degrees in front (third hit 180). Validate server side.
2. **Buffering:** accept an input up to 0.15 s early and play it on cooldown end.
3. **Dodge cancel:** allow dodge during swing recovery, never during windup or strike.
4. **Counter (proposal):** block tap 0.2 s before a hit. Success staggers the enemy and fills Charge. Miss costs 0.5 s of recovery. Server judges, with a small latency allowance capped at 0.1 s.
5. **Stagger:** each enemy has poise; heavy hits and counters break it.

### Gifts (all proposal)
Resource: **Charge**, 0 to 100, gained by hits (6), kills (10), counters (25). One equipped active plus one passive, one ultimate after the third Patron stage. Damage is relative to one baton hit (1x). All numbers are starting points for the balance model.

| Name | Type | Purpose | Activation | Cost / cooldown | Anim and VFX | Sound | Upgrades and balance |
|---|---|---|---|---|---|---|---|
| Lantern Ring (Lamplighter) | Active | Zone control | Plant at feet, 4 s | 40 / 14 s | Low kneel; gold ring, flat parts | Chime, hum | Longer or wider, not both. No damage |
| Warm Return (Lamplighter) | Passive | Team rescue | Bandaging an ally is 40% faster | none | Paper wrap with gold thread | Soft bell | Later: ally gets 1 s of speed. No solo value on purpose |
| Red Entry (Tallyman) | Active | Burst on one target | Mark it; 3 hits then repeat 50% of them | 50 / 12 s | Ink tally strokes over the head | Pen scratch ×3, snap | More window or more repeat. Mark drops if you are hit |
| Compound Interest (Tallyman) | Passive | Reward clean play | Each unhit 8 s gives +5% damage, max 25% | none | Small ledger ticks on HUD | Click | Resets on damage |
| False Light (Moth) | Active | Lure enemies | Throw a flickering decoy 3 s | 35 / 16 s | Underhand throw; dusty triangles | Wing rustle | Explode into stagger, or last longer |
| Dust Step (Moth) | Passive | Mobility | Dodge leaves dust that slows 20% for 1 s | none | 6 pooled puffs | Hush | Never adds i-frames |
| Last Train (ultimate) | Ultimate | Turn a lost wave | Call a spectral carriage through one lane | 100 / once per run | 0.6 s raise of baton, lantern flash, train silhouette sweeps, client only shake | Horn, rails, silence | Staggers all in lane, 4x damage, cannot finish a boss phase |

**Strain (proposal):** each Patron active adds 1 Strain. At 4, the Watchers "intervene": one extra cold blue enemy. It visibly falls after 20 s without use. This gives power a cost players understand.

### Boss (proposal): The Conductor
- **Phase 1, tickets:** punch sweeps with a 0.8 s tell; counterable.
- **Phase 2, lights out:** only your flare and lantern show him; audio cue gives direction.
- **Phase 3, departure:** floor panels drop using the existing TrialTwoRun panel logic.
- Health scales by seat count. One attempt reward per clear. No new currency.

### Multiplayer and damage
Server computes all damage: base weapon × swing scale × capped buffs. Never accept a damage, target or position value from a client. Team effects should need two people and never be mandatory solo.

---
## F. World and features

### Player journey
| Moment | Sees / hears | Learns | Feeling to leave |
|---|---|---|---|
| Join | Station in rain, last train board | Tonight matters | Curious |
| Opening | Own avatar in cutscene (exists) | You are watched | Uneasy |
| Trial One | Carriage, vents, Toll | Move, hit, flare | Capable but scared |
| First clear | Watchers notice | Actions are seen | Proud |
| Patron offer | Two lights, two prices | Choice costs | Torn |
| Hub | City changed | The world remembers | Wants to check |

### World (proposal): Pier Nine as the one hub
A small walkable hub beats a big empty city: kiosk, departures board, Patron shrines, party bench, Retrace booth. After each clear one visible thing changes (a lamp relights, a clock moves, a notice appears).

### Discovery
- **Torn Pages:** 3 per trial, found by searching. Each reveals one boss or enemy tell. Knowledge is the reward.
- Stopped clocks showing a time that matters later.
- A hidden objective per trial (never lose a lamp, all stand on the span).

### Features
| Feature | What and why | Interaction and links | Tech | Size | Priority | Risk |
|---|---|---|---|---|---|---|
| Patron path | Core identity | Choose, earn Favor, unlock Gifts | Progress migration | M | P1 | Balance |
| Records | Your play becomes a title | Clear conditions grant titles and a passive cosmetic | Server flags | S | P2 | Grind |
| Parties | Friends are the Roblox draw | Bench, ready up, private room | Room instancing first | M | P1 | Set overlap |
| Grades | Replay reason | Time, hits, rescues | Exists partly | S | P2 | Punishing new players |
| Weekly Signal | Fresh rules | One modifier, cosmetic reward | Date keyed config | S | P2 | Time zones, use server time |
| The Conductor boss | A peak | Trial finale | Boss state machine | L | P2 | Scope |
| Spectate after death | Stops quitting | Camera follows teammates, flare vote once | Client camera, server cap | S | P2 | Leaking hidden info |
| Retrace | Regression idea | Practice a wave with page knowledge, no purse | Dev hook logic reused safely | M | P3 | Exploit via dev paths, write a separate path |
| World events, trading, nebula guilds | Scale features | Later | n/a | XL | P3 | Too early |

### Skip for now
Trading, gacha, big open map, PvP. They add risk and dilute the identity.

### Unsolicited ideas that could make this game exceptional
1. **The city reads you.** Watcher lines refer to what you actually did: "That one saved a stranger." Cheap: a table of server flags to lines. High value.
2. **Clip-ready moments.** The Last Train ultimate and the Patron choice framed well on a vertical phone. Free marketing if players share.
3. **One shared choice.** At a calm window the party votes: save a passenger (harder wave) or take supplies. Nobody forgets this.
4. **The empty seat.** When someone falls, their seat keeps a lantern. Survivors can carry it to the end for a small Favor bonus.
5. **Honest Toll.** The radio's rules are always true but incomplete. Torn Pages fill the gaps. This is the reader fantasy without borrowing anyone's story.
6. **Quiet ride.** 20 seconds of just rain and rails between trials. Restraint reads as professional.

**What would make it feel cheap:** flat Neon fire, floating parts, text walls, buttons over the action, effects that hide tells, borrowed franchise names. **Professional:** every hit answers, every sound has a source, nothing pops in, phone first.

---
## G. Technical specification

### Target layout (split gradually, specs green after each move)
```
server/Trial/ Rooms, Waves, Combat, EnemyBrain, Kiosk, Patrons, Snapshot, DevCommands
server/Services/TrialService   (thin router)
shared/Trials/<id>.luau        (data per trial)   shared/GiftData, FxData
client/Fx/FxKit                client/Trial/Hud/*
```

### Decisions
| Topic | Decision |
|---|---|
| Room instancing | Build one set per room at a large offset, max 2 rooms per server to start, destroy on empty. Simple queue when full. Check StreamingEnabled: request streaming around the destination before teleport. Alternative: reserved servers per party (more setup, cleaner) |
| Cheat resistance | Server side displacement check per tick in trials with tolerance for dodge and knockback; reject swings after a violation. Evaluate Roblox Server Authority in a branch: [it is now released as opt-in](https://devforum.roblox.com/t/full-release-ship-fair-and-competitive-games-with-server-authority/4727993), costs server time and uses newer input APIs. Read current docs first |
| Enemy replication | Server moves one anchored root per enemy (or sends positions at 10 Hz); client interpolates and poses |
| Saves | Version 5: `trials[id] = {clears,best,patron}`, `gifts`, `records`, `pages`. Write a migration and specs with real old shapes. Keep a lock-blocked player retrying; never release the lock as if saved when save failed |
| Remotes | Keep one `TrialAction`; per-action argument checks and per-action limits |
| Types | Replace `any` in Trial, Room and snapshot paths during the split |
| Testing | Keep pure logic in shared; add specs for facing arc, gifts, migration; make balance spec assert the 45 to 55% band |

### Performance strategy
- Gate: phone p95 under 18 ms at 568x320, three clean runs, and also a real Android phone before release.
- Effects Quality setting drives FxKit counts. Tells, hitboxes and timings are identical on every tier.
- Pool everything spawned in combat. No per-frame `FindFirstChild` scans; cache handles.
- Investigate the unexplained 33 ms or longer frame after the first flare (round 54) with MicroProfiler.
- Watch memory across 10 trial restarts; counts must return to baseline.

### Verify in current Creator Hub docs before building
Server Authority, Input Action System, animation upload and ownership rules, streaming APIs, Highlight limits. I did not open those doc pages in this audit.

---
## H and I. Testing and completion

## Quality gate for every milestone
| Test | What passes |
|---|---|
| Functional | scripts/check.sh exit 0 (all steps, including selene), task acceptance met |
| Visual | Stills or recording at 568x320 and 1920x1080 from Studio |
| Performance | Phone p95 under 18 ms, 3 clean runs; instance counts within ceilings |
| Multiplayer | 2 and 4 clients for anything touching rooms, combat or saves |
| Regression | Trial One and Two start, clear, fail, retry, leave, rejoin |
| Acceptance | Report done, not done, and not tested as three separate lists |

| Milestone | Extra gate |
|---|---|
| 1 | Old save shapes load unchanged; two rooms never overlap |
| 2 | Balance band green with each gift; 200 ms latency playtest |
| 3 | No instance growth after 10 restarts; tells visible on Low |
| 4 to 6 | First-time player timed to first swing; real phone run |

A task is complete only when its Accept line is met, checks pass, the changelog is written and untested items are listed. A milestone is complete when all its P0 and P1 tasks are complete and its gate passes.
