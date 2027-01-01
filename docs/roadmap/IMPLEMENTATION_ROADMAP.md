# Implementation roadmap

## Order and why
1. DOC-01, DEC-01: stop wrong assumptions before code.
2. ARC-01: split files so later edits are safe.
3. ARC-02, DAT-01: rooms and saves decide how everything else is built.
4. SEC-01, NET-01, BAL-01: trustworthy, smooth, measured.
5. CMB-01, CMB-02, INP-01, GFT-01: the fun.
6. VFX-01, TRL-02, AUD-01, UI-01: polish on a stable base.
7. WLD-01, BOS-01, then QA-01.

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
