# MERIDIAN handover from Buffy to Muse

> **Superseded.** This file describes BUILD 44/45. The code at the current BUILD wins. For the current build, flags and next task see [docs/STATE.md](STATE.md).

Date: 2026-12-30. Owner: Dwij Joshi. Prepared by Buffy so Muse can run the Meridian rounds for a while, then hand it back.

## What this is

MERIDIAN is Dwij's Roblox game, a dark harbour city called Brinewick, a last train at 21:07, gold versus cold blue, the Watchers, the Patrons, Trial One and Trial Two. He wants it always beautiful and cinematic, and it must run on phones. He keeps saying "keep fixing it till its betterrr". Rounds 4 to 44 have been done on his PC chat "Roblox play test on your PC".

## Where everything lives

- PC: WIN-TB36TOTPLPT, running as user dwijj. Freebuff Desktop, Claude Code, Codex and Antigravity are connected there.
- Repo: https://github.com/dwijjoshi14/roblox-game, branch main. Local copy: C:\Users\dwijj\Documents\roblox-game
- The PC chat that has all the history and tools: "Roblox play test on your PC" (id d572735a-77f6-4f8a-9e9b-bbc98bc9cc41), Code mode, runs on the PC.
- Live game: place 72188282576032, universe 10795591317. It is private and unrated. Public release needs Dwij's answers.
- Builds: build/Place_r17 to build/Place_r44. Desktop test harness: harness/desktop.* built to build/DesktopHarness.rbxlx.
- Screenshots: C:\Users\dwijj\Pictures\RobloxPlaytestScreens, sets v5 to v44, named like v43_live_1280x901_s0.png, v43_phone_hub_s0.png.
- Round logs: docs/design/bugfix-log-round9.md to round45.md, plus performance-budget.md, menu-scene.md, reward-aftermath.md.
- Blender 4.2.9: C:\Users\dwijj\Documents\roblox-game\tools\blender\blender-4.2.9-windows-x64\blender.exe
- Buffy's plan file with every round: plans/roblox-game.md in Buffy's folder.

## Where it stands right now

BUILD 44 is live and verified: a fresh live join reads BUILD 44 at 1280x901 and 1920x1080. Round 45 (BUILD 45) is done in the repo by Muse from the cloud, commit d2c364c on main, and is NOT live yet: it needs the PC publish and live join check in docs/design/bugfix-log-round45.md before anyone calls BUILD 45 live. Next round is 46, BUILD 46.

Round 45 did this (full detail in docs/design/bugfix-log-round45.md):
- Server authority and saves: closed a BootDone mid trial restart Marks farm, fixed the session lock release (nil transform cancels on Roblox, so locks survived their TTL and fast rejoins never saved), lock before profile read, Trial Two arena bounds, Trial Two start no longer destroys a live Trial One set, late joiners no longer collect the clear purse, save serialisation with generation counter, lock refresh demotion, cutscene Done minimum elapsed, per room pause with a 5 minute cap, kiosk phase check, snapshot spam cut.
- Trial One harder at the same 1:30: waves 12/29/46/70, Moth damage 8 and cooldown 1.6, extra pools hardened. Balance model solo first timer clear 57.7 to 50.3 percent, four weak all standing 98.2 to 94.5. Counts, calm window and economy unchanged.
- Pack opening rebuilt: CLOSE PACK used to leave the panel on screen shifted forever (the stray block), the hum leaked on early close, WindowOpen played twice. Beat tightened from about 1.6 to 2.0 s to readable in about 0.65 s, cards clip while folded, selection drives USE.
- Transitions: veils block input, menu exit veil lifts on the next screen arriving, black hold guards 4 s, audio beds fade at handoffs.
- Phone contrast, compact only: DEPARTURES pill like the round 44 save strip, secondary rest fill 0.55 to 0.25, serial/tagline/quiet/stamp dark text stroke.
- Feel and perf: local swing prediction, touch haptics, health ghost, Marks pop, MenuSky/TrialEffects/timer/hover per frame work removed.
- Trials board 8.5 vs 8.8 judged measurement noise from code (static text, LightInfluence 0, identical panel luma); remeasure at fixed elapsed time, median of N, on the PC.
- Ceilings held, counts identical to round 44: menu 406, touch 404, cutscene 373, lights 12, emitters 8, beams 11. scripts/check.sh exit 0, ALL CHECKS PASSED. No Studio, screenshots, phone runs or live publish in this round.

Round 44 did this:
- Phone save strip contrast 5.83 to 6.52 against the 6.33 target, using a compact only pill #05080F at 0.85 behind the cells. Text size, cell size and text luma held (171.6 to 171.5), panel luma 29.4 to 26.3.
- Swept the whole game for the round 43 defect class. Menu: 3 rbxmx templates set to Transparency = 0, and NoticePaper, KioskRule and KioskSign now sit on the wall and kiosk. Cutscene: Shaft4 removed from the rig shaft pool, set is now 373 parts. Trial One: RoofVent x3, ArmrestL/R, TrenchWall, ShedLamp and KioskSign placed on their supports, and the same kit fixes removed 6 Trial Two floats.
- Sweep counts left: menu hidden 24, unanchored 0, floats 9 to 7. Cutscene Title floats 42 kept on purpose, hidden 7 in all poses. Trial One hidden 5 of 103, floats 17 to 13. Trial Two hidden 4 of 43, floats 8 to 2. Every item is listed in the bug log with its fix or the reason it stays.
- Ceilings held: menu 406 of 450, touch 404, lights 12, emitters 8, beams 11. Arena 163, train 230, cutscene 373, city 165.
- Phone fps 3 clean runs: avg 16.66 / 16.67 / 16.67 ms, p95 18.08 / 17.89 / 17.85 ms, 0 frames over 33.3 ms, 0 console errors. stylua clean, scripts/check.sh exit 0. 54 v44 stills saved.

Commit history: 9dd7667 (BUILD 44), aa4f874 (43), b6abe6d (42), 7a8b10b (41), 4c4d842 (40), 751b125 (39), 3614aa4 (38).

Round 43 found the big one: the four baked menu MeshParts Platform, StationWall, KioskShutter, ConcourseEast carried Transparency = 1, so the wet floor, shutter and concourse never drew until now. It also replaced an opaque hard edged Nebula BillboardGui with 14 nested soft balls, grew the cutscene sky balls into full domes so no rim shows, added 4 brass board legs and 2 wall lamp posts, moved the bin, re-spaced buildings into one right cluster, removed 3 harbour cranes, hung the floating StationSign under the canopy, and made the train lighter.

## What Dwij asked for, in his words

- "Meridian must always be beautiful and super cinematic, with amazing VFX, modelling and animation, and must run on phones."
- Opening cutscene plays once for every player, no skip, shows his own avatar.
- "keep fixing it till its betterrr", keep improving overnight while the laptop stays on.
- Keep Trial One at 1:30 but make it harder. Fix the conductor's "4 minutes" line. Fix stray blocks and lines over the screen. The background was too disorganised and felt low budget. Pack opening looked bad. Better transitions. "we will follow the manhwa timeline for events."
- Use other models if needed, but keep making it better.
- Earlier: keep its look except requested fixes, slow smooth reveals, no Enter or event count cards, "20+" events.

## Hard rules that must not break

- Camera keys, timings, shot list, copy, palette and every name he set stay as they are unless he asks. Names: Meridian, Brinewick, serial Nocturne, Harbor Line, last train 21:07 at Marlow Street, Pier Nine, the Watchers, Patrons (Lamplighter, Tallyman of the Lower Ledger), Bearers, Trials, Marks, Gifts, Favor, Retrace, Signal, Conductors, Toll (Frequency 9), the Kiosk, the Passengers.
- AirRule: gold #FFC857, gold gradient #FFF0CC to #E0A040, fog 52/360, bloom threshold 0.8 or more, no SunRays, no DoF and no BlurEffect in the menu.
- Ceilings per part set: 450 parts, 12 lights, 8 emitters, 14 beams. Round 44 left the menu at 406 parts (touch 404), cutscene set 373, lights 12, emitters 8, beams 11. Stay inside these.
- Phone frame rate target: p95 under 18 ms at 568x320 with clean runs and no call or screen share running. Report three runs.
- Every round: stamp the new BUILD number on the HUD, run stylua and scripts/check.sh, save stills, write docs/design/bugfix-log-roundNN.md and update performance-budget.md, commit and push main, then publish in Studio and confirm a fresh live join reads the new BUILD at 1280x901 and 1920x1080.
- Publish route in Studio 0.751: right click the ribbon tab row, Add a tab, + Add tools, search "publish", tick Publish and Publish As, then Publish As > MERIDIAN card > Overwrite row > Grant Permissions > Publish > Done. Be careful: stray clicks made private places before, see below.
- Privacy: never upload Dwij's personal data anywhere, never push anything public without him. Do not delete the stray places yourself, they are his to remove.

## Numbers to hold (round 43 and 44, latest)

- Menu 406 of 450 parts, touch 404. Cutscene set 373. Lights 12, emitters 8, beams 11.
- Desktop BUILD stamp 14 px at 0.2 transparency, height 12, width 78, contrast 19.98 at 1280x901 and 21.96 at 1920x1080.
- Phone BUILD stamp 14 px at 0.2, height 9, width 54, contrast 18.5.
- Phone save strip cells 11 px, transparency 0, text luma 171.5, contrast 6.52 on a compact only pill #05080F at 0.85. Target is 6.33 or better.
- Desktop save strip box 369 x 11 px at x 456..824 y 634..644 and x 776..1144 y 799..809.
- DEPARTURES cyan label 12 px desktop at 309 px wide, transparency 0, contrast 12.1 at 1280 and 13.5 at 1920; compact 11 px; phone 7.2 px at contrast about 3.5 on the bright scene. Secondary labels 13 px.
- CONTINUE button: two gold pill caps 6x36 px 13 px inset desktop, 4x24 px 9 px inset phone. Rest fill #061024 at 0.12 with 1.5 px gold border, scale 1.00. Hover RGB 126,104,60 opaque, 3 px border, scale 1.04, white label, glow 0.35.
- Phone menu arc 154 x 43 px at 568x320, left 20, top 41, halo gap 29, 0 occluded. StarDust 22 faint dots.
- Desktop wordmark min(w x 0.0495, h x 0.15), box 404..874 at 1280x901 and 610..1309 at 1920x1080. Tagline band 13 x 218 px.
- Watcher eye socket to panel ratios 0.46, 0.45, 0.19, iris #124A70. Tagline 15 px. Boards 96 px per stud, contrast 9.5 to 9.6.
- Board bay at (-4, 3, -10.94), BOARD_SCALE 1.65, canvas 500x400 px at PixelsPerStud 121.21.
- RecordEnamel SEAL #0F384C. Gold core 24 studs at 0.76 colour (255,150,60), halo 32 studs at 0.92 colour (255,125,42), link transparency 0.55/0.22. Nebula tint (140,116,228) at 0.44. Facade brightness 0.42.
- Hub camera keys at the loop start framing: yaw about -7.5, sway 0.12, FOV breathe 0. Arc span 37 studs, gaps 7.5 to 8, x -231..-182, drift yaw 0.00015, tilt 0.010.
- Lighting: Voxel, Brightness 2.6, ClockTime 0, ExposureCompensation 0.08. Grade brightness 0.12, TrialGrade 0.07, tunnel 0.06, gold target 0.45.
- Trial One: 1:30, waves at 12, 29, 46, 70 s (round 45; solo 25 enemies, four Bearers 49, alive cap 8), calm window 12 s, purse 120 Marks plus 25 team. Older handover numbers (14/32/50/70, 25/47/62/82) never matched the code.
- Trial Two "The Long Platform": 270 s, waves at 20/85/150/215, clear 200 plus 40, kiosk Brass Flare 80, Patron accept 50 Marks and 1 flare, decline 20.
- Reward pattern: clear 1 THE WATCHERS NOTICE; clear 2 Lamplighter ACCEPT +20 or DECLINE +5; clear 3 Tallyman +10; clear 4 THE LAMPLIGHTER ANSWERS (+20, freeCarry) or THE LEDGER CLOSES (+5); clear 5 THE LINE CLOSES THE COUNT flat 25 Marks; Trial One clear card Keeper voice; kiosk Brass Flare card has a Keeper line.
- Keys: M1 swings baton, F attack, P pack, K kiosk, G flare, E search, B bandage, T talk.
- Sound ids: PA_Line 140239454875906, Toll_Line1 73847036230874 (old "four minutes" clip, still set), Toll_Line2 114879876634507, Gold_Window_Hum 104807740138600, Toll_Appear 81591323978649, Glass_Slide 91726382774839, clock_tick 86546852701214, meridian_theme 117750375199372, flare_blast 135264180140232.
- Meshes: giant head 134212674564585, body 125533329340175, fin 107414874721058, lamp 113499153036743, menu block 112861057019289, soot_stone_normal 76665152794677.

## What round 46 should chase

First, land round 45 on the PC: publish BUILD 45 with the ribbon route, fresh live join at 1280x901 and 1920x1080, v45 stills, phone 568x320 pack/contrast/transition checks and three clean p95 runs. Exact steps are at the end of docs/design/bugfix-log-round45.md.

Weakest item from round 45: the shared physical set. Concurrent rooms still overlap visually, and Trial Two can now start beside a live Trial One carriage (kept alive on purpose so its rigs are not destroyed). Decide one active room per trial per server with queueing, or a set instance per room at an offset, then verify with two clients. Second watch: remeasure the 1920 Trials board at fixed elapsed time, same profile, median of N frames, to close 8.5 vs 8.8.

After that, in rough order:
1. The cutscene itself: a real time end to end watch of the 15 shots with frame grabs at each cue, not photo mode poses.
2. Anything still hidden or floating in the menu, cutscene or Trials.
3. Patron double dip and lost aftermath choice on disconnect; best clear time always reading the full clock. Design calls flagged in the round 45 log.
4. Search progress feedback; hurt direction needs a snapshot bearing field.
5. Sound and feel: Toll voice is muted until Dwij uploads the new clip, see below.

## Still needs Dwij (do not try to do these yourself)

- Upload the new Toll line clip assets/audio/CUT_VO_Toll_Line1_v2.mp3 (4.65 s, "Ninety seconds") from the Creator Dashboard, then set the id on CUT_VO_Toll_Line1. Until then Toll voice is muted.
- Delete the stray private places made by wrong publish clicks: "Untitled Experience" (universe 10796201390, place 113598743035623 and 113598743035622) and place 79188921577293 from round 18.
- One real Android phone run with the MicroProfiler, and a listen by ear to the sound feel.
- Public release answers for the maturity questionnaire, and Release publicly (the place is private and unrated now).
- Real hardware items unrelated to Meridian sit with him too, not Muse's job.

## How Buffy ran it

- One round per message to the PC chat, with watch on, ended the turn, never polled.
- After each round: read the reply and its numbers, check it against the brief, log it in plans/roblox-game.md, text Dwij one short line only when a round landed or something needed him. No hyphen in any message to him. Lowercase, short.
- If the laptop is off (Freebuff cannot reach WIN-TB36TOTPLPT), the turn fails before it reads anything. Do not resend in a loop. Wait until the PC is on and Desktop is open, then resend the same round.
- If a round falls short, answer its question from the facts and send it back, at most twice for one piece; then stop and tell Dwij.
- Build numbers only go up. Round 45 is BUILD 45 (in repo, not live until the PC publish), so the next round is 46, BUILD 46.

## Handing back

When Dwij says hand it back, Buffy needs: the latest round number and BUILD, the commit SHA, this file updated, and the last weakest item. The plan file plans/roblox-game.md should also be brought up to date with every Muse round.

Handed back 2026-12-30 after round 45: Buffy's work order is `docs/handover-buffy.md` (state of play, PC steps to land BUILD 45, Dwij's 10x brief by category, round 46 to 49 sequence, hand-back checklist). Latest round 45, BUILD 45 in repo (commits d2c364c, b51b76c), BUILD 44 still live, weakest item the shared physical set.
