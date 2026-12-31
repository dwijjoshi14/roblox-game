# Trial Two rebuilt on the manhwa: research and spec

Research and design only. This document changes no code. Grounded in remote `main` at commit `36a9a59` (BUILD 47). Round 47 combat (three-hit baton chain, hitstop, telegraphs) is on main; this spec builds on it.

## 1. What happens in ORV after the first scenario

### 1.1 Citation key

- "ep N" is English WEBTOON episode N. On the fan wiki it is "Chapter N (webtoon)". The webtoons URL uses `episode_no = N + 1` because Episode 0 (Prologue) takes slot 1. The wiki infobox "Episode" is the novel arc group (for example Ep. 2, "Protagonist"), not the webtoon episode.
- "novel ch N" is the English fan translation chapter.
- "Uncertain" marks a placement I could not pin to one panel or episode.

### 1.2 The windows the characters see

| Window | Fields shown | Where |
| --- | --- | --- |
| Main Scenario #1: Proof of Value (context) | Main, F, kill one or more creatures, 30 min, 300 coins, failure Death | novel ch 5-6; webtoon ep 2-7 |
| Sponsor Selection (interlude, not a scenario) | Four sponsors offered; pick one or none | webtoon ep 7-8 (split uncertain); novel ch 7-8 |
| Sub Scenario: Escape | Sub, E, "Cross the broken bridge and enter Oksu Station.", 20 min, 200 coins, failure ??? | webtoon ep 9-10; novel ch 9-11 |
| Hidden Scenario: Commander Slayer | Hidden, A+, "Kill the ichthyosaur 'sea commander' and escape from its stomach.", 10 days, 9,000 coins, failure Death | webtoon ep 12-15 (window likely ep 13, uncertain); novel ch 12-15 |
| Geumho survival clause (not a named scenario) | 100 coins per night, death if unpaid, until Main Scenario #2 clears | novel ch 19; webtoon episode not pinned (Geumho first appears in webtoon Chapter 17) |
| Main Scenario #2: Meeting | Main, E, "Cross the tunnel and meet the survivors in the first main base.", no time limit, 500 coins, failure ??? | clears in webtoon ep 26; novel ch 26-27 |
| Sub Scenario: Phantom Prison (concurrent) | Sub, escape the prison within the limit, 1 hour, 300 coins, failure ??? | webtoon ep 26; novel ch 26 |
| Main Scenario #3: Green Zone (Day 3), later Emergency Defense | Main, C then B-, hold a green zone and survive the monsters that come each midnight for 7 days; updated to survive the flood of monsters, 8 hours, 1,000 coins, failure blank | webtoon ep 27-30 onward; novel ch 28-35 |

Sources: ORV wiki pages for Sub Scenario: Escape, Hidden Scenario: Commander Slayer, Main Scenario 2, Main Scenario 3 and Geumho Station; webtoons.com episode list; fandom webtoon chapter pages listed in section 6.

### 1.3 Key beats in order

1. **Main Scenario #1 closes.** Five survivors remain in carriage 3807: Kim Dokja, Yoo Sangah, Lee Hyunsung, Lee Gilyoung, Han Myungoh. (ep 7-8, clearance episode uncertain; novel ch 6)
2. **Sponsor Selection.** Bihyung opens the selection. Dokja is offered four constellations and chooses none. The others choose, and the constellations react. (ep 7-8, split uncertain; novel ch 7-8)
3. **Out of the carriage.** The group forces the door and steps onto Dongho Bridge. Dokja knows the bridge will break. (ep 8-9; novel ch 8-9)
4. **Sub Scenario: Escape appears.** Cross the broken bridge and enter Oksu Station, 20 min, 200 coins. The bridge is intact because they left early. (ep 9-10; novel ch 9)
5. **The bridge breaks.** A sea commander ichthyosaur destroys it behind the runners. Lee Hyunsung carries Lee Gilyoung across. Dokja, Yoo Sangah and Han Myungoh are stranded. (ep 10-11; novel ch 9-10)
6. **Demonic passengers.** The dead passengers, including Kim Namwoon as a Grade 9 demonic person, attack the stranded group. (ep 10-12; novel ch 10-11)
7. **Even Bridge.** Yoo Sangah's sponsor triggers "Deus Ex Machina: Even Bridge", a bridge of light. Only an even number can cross, so with three people one must stay. Myungoh carries Sangah across. Dokja pushes Kim Namwoon off the edge. (ep 10-12, Even Bridge panel ep 10 or 11 uncertain; novel ch 10-11)
8. **Yoo Joonghyuk arrives.** He kills the demonic people, interrogates Dokja, takes him across, then holds him over the edge and lets him fall into the river. Dokja lands in the sea commander's mouth and fails Escape. This is the turning point. (ep 11-12; novel ch 11-12)
9. **Hidden Scenario: Commander Slayer.** Kill the sea commander and escape from its stomach, 10 days, 9,000 coins, failure Death. (ep 12-15, window likely ep 13 uncertain; novel ch 12-13)
10. **Four days in the stomach.** Dokja buys stone hog's thorns and Ellain Forest Essence through the Dokkaebi Bag, drinks from a thorn and waits. The thorns kill the ichthyosaur. (ep 13-15; novel ch 13-15)
11. **Reward, core and contract.** Bihyung appears. Dokja gets 9,000 coins plus a 1,000 coin achievement (10,000 in the webtoon) and 500 coins from constellations. He cuts out the Ichthyosaur's Core and trades it for Broken Faith. He negotiates a stream contract (10:0 split, 5,000 coin advance, no sponsor) and cuts his way out. (ep 15; novel ch 15)
12. **After: Geumho Station.** Dokja meets Jung Heewon and Bang Cheolsoo and faces the station factions. The survival clause charges 100 coins per night and death if unpaid, until Main Scenario #2 clears. Later: ground rats, the Dark Keeper, the treasure trove ("Kill the Guard"), Cheon Inho's Hour of Judgement. (ep 16-25, Geumho first ep 17; novel ch 16-25, clause ch 19; webtoon clause episode not pinned)
13. **Toward the next scenario.** Main Scenario #2: Meeting (E, 500 coins, no limit) runs through the tunnel. Phantom Prison (Sub, 1 hour, 300 coins) hits on the way. They pass the Samyeongdang statue, fight specters, meet Lee Jihye and enter Chungmuro. (ep 25-27; novel ch 26-27)
14. **Main Scenario #3.** Green Zone (C, 1,000 coins, 7 days of midnight monsters) collapses into Emergency Defense (B-, 8 hours, 1,000 coins), with the Landlord Alliance and Gong Pildu. (ep 27-30 onward; novel ch 28-35)

### 1.4 Setup facts for the mapping

- **Cost.** Escape promises 200 coins in 20 minutes and hides its failure line ("???"). The real cost is the fall: failing Escape leads to Commander Slayer, whose failure is Death. The sponsor deal follows. The Geumho night fee of 100 coins per night is the standing cost after that.
- **Clock.** 20 minutes for Escape. 10 days for Commander Slayer, cleared in about 4 days.
- **Characters.** Kim Dokja, Yoo Sangah, Han Myungoh, Lee Hyunsung, Lee Gilyoung, Yoo Joonghyuk, Kim Namwoon (demonic), Bihyung, Yoo Sangah's sponsor.
- **Monsters and threats.** The sea commander ichthyosaur; dead passengers turned demonic people, including Kim Namwoon; the broken bridge, the river and stomach acid. Later: ground rats, the Dark Keeper, specters.
- **Props and items.** Scenario windows, Dongho Bridge, the Even Bridge of light, the Dokkaebi Bag, coins, stone hog's thorns, Ellain Forest Essence, the Ichthyosaur's Core, Broken Faith, Kim Namwoon's knife.
- **Deaths.** Demonic passengers at Joonghyuk's hands (ep 11-12). Kim Namwoon falls off the bridge (ep 11-12; novel ch 10-11). Dokja's fall is a sub scenario failure, not a death, and he survives the hidden trial. The ichthyosaur dies (ep 15). The other stranded people survive Escape. Later arcs add many deaths in Geumho, outside Trial Two.
- **Turning point.** The Even Bridge (a rule that forces a choice) and the fall into the beast (failure becomes a hidden scenario). In the game these become the Even Span rule and the mid-trial hidden trial.

### 1.5 What I could not confirm

- The exact webtoon episode where Main Scenario #1 ends (wiki lists MS1 on Chapter 7; a recap places the clearance around ep 8; it is in ep 7-8).
- The exact split between MS1 ending and Sponsor Selection starting (Chapters 7 and 8 both list Sponsor Selection).
- The first panel of the Escape window (Chapter 9 lists it; the bridge break, Even Bridge and Joonghyuk arrival span ep 10-12).
- The first panel of the Commander Slayer window (likely ep 13; wiki references novel ch 12-15).
- The webtoon episode for the Geumho 100 coins per night clause (novel ch 19 confirmed; Geumho first appears in webtoon Chapter 17).
- The "Stone of Sin" name from some secondary summaries. The wiki and webtoon Chapter 15 use the Ichthyosaur's Core. I found no "Stone of Sin".

## 2. What the game has at BUILD 47

- **Trial One and combat (BUILD 47).** 90 s car, waves 12/29/46/70, solo 25 enemies (4/6/7/8), 120 + 25 Marks; clears unlock Trial Two. Three-hit chain: swings 1 and 2 are base hits (baton 10, hook 13, Iron 15, reach 6, 0.6 s). Swing 3 is heavy (2x damage, reach 7.5, 1.1 s recovery). A press within 0.30 s after the next swing opens chains. Hitstop 0.06 / 0.10 / 0.14 s. Telegraphs at least 0.35 s: Silt disc, Moth blade, Loam square. Solo first-timer clear 50.4 percent (round 45: 50.3).
- **Trial Two.** 270 s, warning at 30 s left, waves 20/85/150/215, 15 enemies (9 Silt, 6 Loam), wave 4 closeCall. 200 + 40 Marks, 60 starting Marks once. Kiosk 20/60/80. Flares 3, +1 Brass Flare, -1 held Trial Two Patron pledge. Patron Call on clear: accept +50 and Mark and 1 pledged flare on later runs; decline -20, no Mark, full flares.
- **Rooms and saves.** Trial Two is solo only today (`findOpenRoom` returns nil except trial-one). Trial One holds up to 4 Bearers, `ExtraPerBearer = 2`, and late join after 67.5 s pays 0. Marks cap 999.
- **Set.** 43 parts, 7 lights, 3 emitters. Deck 64 x 26 at y 0 (x -32 to 32, z -7 to 19), four lamps at x -21, -7, 7, 21 that die one per wave. Kiosk (24, 0, 12), spawn (0, 3, 4), bay behind, trench and tunnel in front. Trial arena cap 170 (43 + 10 Silt = 163 today). Scene ceilings 450 parts, 12 lights, 8 emitters.
- **Phone.** Target 568 x 320 (Studio layout viewport 568 x 378; webview 568 x 276). Round 45 clean runs: p95 17.83 / 17.72 / 17.67 ms. Round 47 phone run: p95 18.45 / 18.41 / 18.21 ms, avg 16.66 ms, 0.2 to 0.5 ms over the 18 ms target, one frame over 33 ms in run 2. Round 47 calls the p95 overage its weakest item for round 48. Measured in Studio Play on this PC, not a real phone.
- **Mismatch.** At BUILD 47 Trial One is the car only. Nothing in the repo is named "bridge test" or "paywall". This plan treats them as opening fiction and the trial window, and puts the manhwa bridge test in Trial Two. If they are planned elsewhere, they are not in `36a9a59`.

## 3. The rebuild: Escape and the hidden trial in one 4:30 clock

### 3.1 Pitch and what stays

Trial Two becomes two stages inside the same 4:30 clock. **Escape:** the outer span of the Long Platform breaks and the Even Span lights across the gap. **Hidden trial:** the deck falls away, the Bearer is swallowed into the belly under the last cold lamp, and the Warden Loam must be cut for its core before the final count.

What stays: title, set kit, 270 s, wave times 20/85/150/215, 15 enemies (9 Silt, 6 Loam), wave 4 closeCall, kiosk and prices, 200 + 40 purse, 60 starting Marks once, Patron numbers, phone controls. What changes: 4 new parts, a 4-stud gap, split deck, Even Span rule, co-op rooms, the 2:30 break, the Warden and core cut, and copy. No ORV names in game copy.

### 3.2 Beat to beat

Sizes: S under one round, M one round, L one to two rounds including tests and a phone run.

| ORV beat (citations) | In the game | Player does | Time | Reward or cost | Existing system | New work | Size |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Sponsor Selection (ep 7-8; novel ch 7-8) | Patron Call on the Trial Two clear card. Trial One keeps its own. | Tap ACCEPT or DECLINE after the clear. | After 4:30 | Accept +50 Marks, Mark set, 1 flare pledged on later runs. Decline -20 Marks, no Mark, full flares. | `TrialTwoPatronCall`, `applyTrialTwoPatron`, `trialTwoFlares` | Copy only, if any | S |
| Escape window (ep 9-10; novel ch 9) | Gold window at spawn: terms, 4:30, purse, span clause on page 2. | Read, fold, move. | 0:00-0:20 | Clock runs. 200 + 40 purse unchanged. | Window card and pages | New terms, page 2 rows, copy tests | S |
| Leave the carriage and run (ep 8-10; novel ch 8-9) | Spawn on the outer span in front of the sealed bay. Four cold lamps, kiosk gold, READ, KIOSK, PACK. | Learn the deck, buy if wanted, walk to the gap side. | 0:00-0:20 | Kiosk prices unchanged | Spawn, set, kiosk, Pack | Opening line only | S |
| Demonic passengers, Kim Namwoon (ep 10-12; novel ch 10-11) | Wave 1 at 0:20: 2 Silt + 1 Loam. Lamp 1 dies. | Baton chain, read telegraphs, stay off the edge. | 0:20-1:25 | No kill Marks. Kiosk 20/60/80 stays open. | Waves, Silt, Loam, TrialEffects | Wave line | S |
| Ichthyosaur breaks the bridge; group splits (ep 10-11; novel ch 9-10) | Wave 2 at 1:25: 3 Silt + 1 Loam. Gap opens at x 9 to 13. Near deck and far deck. Far Loam guards the kiosk side. | Pick when to cross. Fight the far Loam. | 1:25-2:30 | Crossing before 2:30 avoids the 15 damage bite. | Set, spawn points, enemy clamp | Split deck (+3 parts), span part (+1), gap state, far wave points | M |
| Even Bridge (ep 10-11; novel ch 10) | Even Span: even count holds. Odd count spends 1 flare for a second shadow. No flare in room: Toll credit, 20 Marks at clear. | Walk across alone or as a pair. Server lights the shadow. | 1:25-2:30 | -1 flare per odd crossing, or -20 Marks once per run if no flare | Flare (radius 15, 3 s stun), Marks | Span rule, helper, clear deduction, span toast | L |
| Namwoon fight; Joonghyuk arrives, questions, drops Dokja (ep 11-12; novel ch 11-12) | Replaced by the 2:30 break. Near deck and span drop. Near Bearers take 15 damage and move to the far deck. Near enemies fall. No cutscene, no NPCs. | Be on the far deck, or survive the bite. | 2:30, about 2 s beat | 15 health if still on the near deck. It can fail a Bearer under 16 health. | `damageBearer`, teleport paths | Break event, bounds clamp, hidden banner | M |
| Commander Slayer (ep 12-15; novel ch 12-15) | Hidden trial in the belly (far deck, last cold lamp, mist). Wave 3 at 2:30: 2 Silt + 2 Loam. One Loam is the Warden. | Cut the Warden. Survive the wave. | 2:30-3:35 | +1 flare to each standing Bearer on core cut. No 9,000 coins. | Wave 3, Loam rig, lamps, GroundMist | Warden flag, 1.15 scale, core cut, flare gain, banner | M |
| Dokkaebi Bag (ep 13-15; novel ch 13-15) | Kiosk stays open in the belly. Brass Flare at 80 is now a real decision. | Open KIOSK from the top row. Spend Marks. | Any time in Active | -20, -60 or -80 Marks. Brass Flare gives +1 flare every run. | Kiosk, purchase, save, Brass Flare | None, copy only | S |
| Bihyung contract; core for Broken Faith (ep 15; novel ch 15) | Patron Call covers the contract. The core pays the +1 flare, not a new weapon. Iron Baton stays the top weapon. | Choose ACCEPT or DECLINE. | After 4:30 | Same as the Patron row | Same as the Patron row | No new item | S |
| Geumho Station, food, 100 coins a night, ground rats, Dark Keeper, Hour of Judgement (ep 16-25; novel ch 16-25, clause ch 19) | Cut. The Long Platform head is the first base; the Patron pledge is the standing cost; Silt are the vermin, the Warden the guard, the Kiosk the bag. | None. | Not in 4:30 | Existing pledge: -1 flare on later runs if marked | Patron Call, Silt, Loam, Kiosk | Deferred to Trial Three | Cut |
| Main Scenario 2: Meeting, tunnel, Phantom Prison, specters, Lee Jihye, Chungmuro; then Green Zone and Emergency Defense (ep 25-30 onward; novel ch 26-35) | Not here. The clear ends at the Long Platform head; co-op Bearers meet there. Green Zone is a Trial Three seed: hold lit zones and survive waves. | None. | After Trial Two | None | Clear card, hub | Deferred to Trial Three | Cut |

### 3.3 Beats that cannot be made playable, and replacements

- **Named characters and dialogue.** No NPCs or cutscenes in the trial. Roles become systems: Watchers and Toll (dokkaebi voice), Patron (sponsor), Keeper and Kiosk (the bag), Warden Loam (sea commander). No ORV names in copy.
- **One of three must be left behind.** No player is locked out. An odd count is always fixed by one flare, or by Toll credit for 20 Marks at clear.
- **Four to ten days in the belly, with acid as a clock.** Compressed into the 65 s Wave 3 inside the existing 4:30.
- **9,000 coins, 10,000 total, Broken Faith.** Cut. Economy unchanged. The core pays one flare.
- **Factions, night fees, food, PvP, illusions, the statue, specters.** Cut here or deferred to Trial Three.
- **A bridge over the Han River.** Becomes the Long Platform 4-stud gap and light slab. Falls off the deck edge still fail.

### 3.4 Geometry, points and budget

Split the deck at x 9 to 13, full depth z -7 to 19:

- **NearDeck**: x -32 to 9 (41 long), z -7 to 19. Spawn at (0, 3, 4). Bay and carriage unchanged.
- **Gap**: x 9 to 13, z -7 to 19 (4 by 26). Only the dark and track trench below.
- **FarDeck**: x 13 to 32 (19 long), z -7 to 19. Kiosk at (24, 0, 12), hall glow at x 31.6, lamp 4 at x 21.
- **EvenSpan**: one slab, 4 x 0.2 x 26, top flush at y 0, centered (11, -0.1, 6), gold Neon. `CanCollide` true from 85 to 150 s; hidden before 85 (deck whole) and after 150 (gone).
- **Parts added**: split `PlatformFloor`, `PlatformStripe` and `PlatformEdge` into near and far halves (+3), add `EvenSpan` (+1). Static set: 43 to 47. Trial arena perf row: 47 + 120 = 167 of 170. Worst wave (6 Loam at 16 plus 4 Silt at 12): 191, was 187. Lights stay 7, emitters stay 3. Far under 450 parts at the worst wave.
- **Budget fields**: `TrialData.TrialTwo.Budget` says `ArenaParts = 41` and `FullWaveParts = 187`, while the perf spec measures 43 static. Update both to 47 and 191.
- **New points (data only)**: `SpanEdge` (14.5, 0, -4), `KioskEnd` (27, 0, 13), `HallEnd` (28, 0, 6), `FarBack` (22, 0, 16). Waves 1 and 2 keep current points. Wave 3: KioskEnd, SpanEdge (Warden), FarBack, HallEnd. Wave 4: KioskEnd, SpanEdge, HallEnd, FarBack. Kinds stay Silt, Loam, Silt, Loam.
- **Co-op spawns**: four CFrames near (0, 3, 4), for example (-4, 3, 4), (4, 3, 4) and (0, 3, 8). Late join after 150 s spawns on the far deck at, for example, (20, 3, 8).
- **Gap phases**: 0 to 85 s, deck whole, span hidden. 85 to 150 s, gap open, span on; near enemies clamp to x 8.4 or less, far enemies to x 13.6 or more; an enemy inside the gap band moves to the nearer side; bay enemies keep the doorway lane until they reach the near deck. 150 to 270 s, span and near parts off and non-collidable; Bearers and enemies clamp to the far deck (about x 13.2 to 31.4, z -6.5 to 18.5). Falls off the deck edge still fail through the existing y below -12 check.

### 3.5 The Even Span rule

Active only from 85 to 150 s, in x 9 to 13, z -7 to 19, for standing Bearers with feet inside it.

1. **Count** = standing Bearers on the span + lit second shadows (0 or 1). The span holds when the count is 2 or more and even.
2. **Odd count with a flare.** Spend 1 flare from the lowest-slot Bearer on the span who has one. It lights a second shadow. Factor the body of `handleFlare` into a small `fireFlare(trial, origin)` helper and call it with origin at the span center (11, 0, 6). It still burns as a normal flare: radius 15, 3 s stun on Silt and Loam. It moves the existing `FlareZone`, `FlareCore`, `FlareLight` and `FlareSmoke`. No new part or light.
3. **Odd count with no flare in the room.** The span flickers 1.5 s (Neon color only), then Toll lights the shadow on the ledger. That sets `tollDue = true` once per run. At clear, each standing Bearer who earned the run pays 20 Marks from the reward, floor 0. The gain line shows the deduction.
4. **Reset.** With nobody on the span, the shadow goes out after 1 s and the count resets.
5. **Enemies never cross.** The side clamp in 3.4 holds them. At 150 s, near-side enemies fall and are removed without a wave-clear line.
6. **No direct fail.** Only the 2:30 bite, enemy damage, and falling off the deck edge can fail a Bearer.

Examples: solo, one Bearer steps on (count 1), one flare is spent, shadow lit (count 2), cross. Solo with no flare: 1.5 s flicker, credit, cross, 20 Marks less at clear. Pair or four: free. Trio: all three on (count 3) spends one flare for the fourth count, or 2 cross free and the third crosses alone on a flare or the credit. Credit is charged once per run, however many odd crossings follow.

Pure helper: `spanState(onSpan: number, shadows: number, flaresAvailable: boolean)` returns hold, spendFlare or credit. The server checks the zone once per tick per member and marks the room dirty only when the count or state changes. Draft toasts: "SPAN 1/2. ONE FLARE LIGHTS TWO.", "SPAN 2/2. THE COUNT HOLDS.", "TOLL LIGHTS TWO. 20 MARKS AT CLEAR."

### 3.6 The 2:30 break, the Warden and the core

At 150 s, in this order:

1. Set the belly state. Hide the span. Fade the near deck, stripe and edge to transparent and drop collision with a 0.4 s client tween on 4 anchored parts. Clamp bounds to the far deck.
2. Remove every near-side enemy. Bearers still on the near deck or in the bay take 15 damage through `damageBearer`; at 16 health or less they fall here. Bearers on the far deck take no damage. Move every living Bearer to far-deck spawn slots, in slot order, before collision drops.
3. Start Wave 3 on the far points. The Loam at SpanEdge carries `warden = true`, gets a 1.15 model scale and is named in the wave banner and line. Same rig, same stats, no new parts, no boss bar.
4. Lamp 3 dies as today. Lamp 4 stays over the far deck until Wave 4 at 215 s. Kiosk gold, rim amber and hall glow carry the rest. No new light or emitter.
5. Wave banner (draft): title "HIDDEN TRIAL // THE WARDEN BELOW", line "The deck is gone. Cut the core. Climb back to the line." Wave 3 line (draft): "Wave 3. The Warden wears the brow. Cut the core."
6. **Core cut.** When the Warden dies, once per run, each standing Bearer gains 1 flare. Toast (draft): "Core cut. One flare returns to every coat." No Marks, no clear-count change, no drop. If the Warden lives past 215 s, Wave 4 starts as normal and core cut can still happen.
7. Clear happens at 270 s on the clock. The Warden is not required for the clear.

Existing lamps, GroundMist and AshPuff do the visual work. A brief bump of the existing GroundMist rate at 150 s is optional polish only; skip it if phone p95 moves.

### 3.7 Full timeline, spawn to clear card

| Time | Phase | Server and world | Player sees and does | Phone cue |
| --- | --- | --- | --- | --- |
| 0:00 | Spawn | Active, clock 4:30. Spawn at (0, 3, 4) or a co-op slot. Four lamps on. | Window arrives. READ, KIOSK, PACK open. Buy or read. | Top bar: timer, health, WAVE 0/4, MARKS, FLARE |
| 0:00-0:20 | Calm | No enemies. Wave 1 armed at 20 s. | Read page 2. Move to the gap side. Check Pack and flares. | READ card fits 568 x 320 |
| 0:20 | Wave 1 | 2 Silt (CarriageFront, PlatformLeft) + 1 Loam (PlatformRight). Lamp 1 dies. Wave line. | Fight. Stay off edges. | Wave 1 banner. WAVE 1/4 |
| 1:25 | Wave 2 and split | 3 Silt (CarriageFront, CarriageRear, PlatformLeft) + 1 Loam (PlatformRight). Lamp 2 dies. Gap opens, span on, side clamps. | Cross alone on a flare, or with a partner for free. Far Loam guards the kiosk side. | Span toast. WAVE 2/4 |
| 1:25-2:30 | Escape crossing | Span rule active. Kiosk still usable anywhere in Active, as today. | Cross, heal, fight the far Loam, cross back if needed. | Span toasts. Flare burst on the span |
| 2:30 | Break and hidden trial | Span off, near deck fades, bounds clamp. Near enemies fall. Near Bearers take 15 and fail if health drops. Living Bearers placed on far deck. Wave 3: 2 Silt + 2 Loam, Warden at SpanEdge. Lamp 3 dies. | Be across, or survive the bite. Meet the Warden. Cut it for a flare. | Banner "HIDDEN TRIAL // THE WARDEN BELOW". WAVE 3/4. Core-cut toast |
| 2:30-3:35 | Belly | Wave 3, core cut armed. | Kill the Warden. Clear Silt and Loam. | Warden named in the wave line |
| 3:35 | Wave 4 | 2 Silt + 2 Loam on far points. Lamp 4 dies. Wave line. | Hold the far deck. | WAVE 4/4 |
| 4:00 | Final warning | 30 s left. Existing warning line. | Hold. | Existing warning banner |
| 4:30 | Clear | Enemies clear. Clear time, reward (200 or 240, less 20 if toll due), save, clear count. Patron Call opens. | Clear card, then ACCEPT or DECLINE. | Clear card, gain line, Patron modal |
| Any fall | Fail | `failMember`. Fail card. Room loses allStanding. Solo room fails. | Fail card, retry or return. | Existing fail card |

### 3.8 Rewards and costs

| Source | Marks | Flares and items | Health | When | Status |
| --- | --- | --- | --- | --- | --- |
| First Trial Two run | +60 once | | | First join | Existing |
| Run start | | 3 flares, +1 if Brass Flare owned, -1 if a Trial Two Patron Mark is held | 100 | On spawn | Existing |
| Kiosk Tin Bandage | -20 | One bandage, usable once this run | +30 on use | Active only | Existing |
| Kiosk Iron Baton | -60 | Permanent baton damage 10 to 15 | | Active only | Existing |
| Kiosk Brass Flare | -80 | Plus 1 flare now and at the start of every later run | | Active only | Existing |
| Even Span odd crossing, flare spent | | -1 flare from the lowest-slot Bearer on the span who has one. The flare still stuns. | | 85 to 150 s | New |
| Even Span odd crossing, no flare in room | -20 from the clear reward for each earning Bearer, floor 0, once per run | Toll credit (`tollDue`) | | At clear | New |
| Warden core cut | | +1 flare to every standing Bearer, once per run | | When the Warden dies | New |
| Trial Two clear | +200, plus 40 if every Bearer in the room still stands | | | At 4:30 | Existing |
| Patron Call, accept | +50 | Mark set. -1 flare on each later Trial Two run. | | After clear | Existing |
| Patron Call, decline | -20, floor 0 | No Mark. Full flares. | | After clear | Existing |

- A solo clear counts as all standing, so solo pays 240. A clean co-op clear pays 240 to each Bearer. If one Bearer fell in co-op, every remaining Bearer gets 200. A Bearer who joined after 67.5 s gets 0 and pays no toll.
- No kill Marks, no Warden Marks, no 9,000 coin payout, no new currency, no new weapon. Marks cap stays 999.
- Trial One rewards, its Patron Call, and the Trial One Patron carry on a Trial Two fall are untouched.

### 3.9 Solo and co-op

Trial Two becomes a shared trial like Trial One: up to 4 Bearers per room, oldest open room with a free seat, same first-quarter late-join rule (join after 67.5 s pays 0, clear count unchanged). Solo is a room of one. No party UI.

| Point | Solo | Co-op (2 to 4 Bearers) |
| --- | --- | --- |
| Even Span | One Bearer is odd, so the server spends 1 flare on the first step onto the span. With no flare, Toll credit costs 20 Marks at clear. | 2 or 4 on the span cross free. A trio or late odd count spends one flare from the lowest-slot Bearer on the span who has one, or falls back to the once-per-run credit. |
| Break at 2:30 | The Bearer takes 15 damage if still on the near deck, then moves to the far deck. | Same per Bearer. A Bearer who falls here leaves the room and costs it the 40 team bonus. |
| Enemies | 15 total (9 Silt, 6 Loam), unchanged. | Two extra Silt per wave per extra Bearer (`ExtraPerBearer = 2`, Silt only). 2 Bearers: 23. 3: 31. 4: 39. Silt alive cap 8 still throttles spawns. No extra Loam until a balance run says otherwise. |
| Spawns | Current (0, 3, 4). | Four CFrames on the near deck. A late join after 150 s spawns on the far deck. |
| Gear and Patron | Marks, kiosk buys, Pack, bandages, baton and flares are yours alone. Patron Call is per player at clear. | Same. |
| Core cut | +1 flare. | +1 flare to each standing Bearer. |
| Team bonus | 40 always on a clear, since a solo clear is all standing. | 40 each only if nobody fell. |

Co-op is what makes the Even Span rule shine: pairs cross free while others hold the deck. It is also the main frame-time risk (3.11).

### 3.10 Phone layout at 568 x 320

Rectangles from `TrialLayout.compute` for touch, landscape, at 568 x 320. No new buttons or panels.

| Element | Rect (x, y, w, h) | Notes |
| --- | --- | --- |
| Top bar | (6, 6, 497, 30) | Timer 11 to 61, health 66 to 309, wave 314 to 380, Marks 385 to 445, flares 450 to 498 |
| Pause | (508, 6, 54, 54) | Unchanged |
| READ, KIOSK, SEARCH slot | READ (282, 65, 106, 48); KIOSK (393, 65, 88, 48); SEARCH (486, 65, 76, 48) | SEARCH hidden in Trial Two today; leave the slot empty |
| READ card (open) | x 6, y 42, w 214 (grows to 248 max), h up to 164 | Never reaches the move pad at y 208. Page 2 must fit here and at 568 x 276. |
| Toast strip | (393, 119, 169, 28), closed card; moves left to x 225 when the card is open | Span count lines at 568 x 320 |
| Wave banner | Centered, 250 x 54 at y 29 at 568 wide | Existing slot for wave, warning and the hidden trial banner |
| Move pad, swing, flare | Move (6, 208, 102, 102); swing (470, 218, 92, 92); flare (486, 153, 60, 60) | Unchanged. The span auto-spends, so flare keeps its combat job. |
| Bandage, Pack | Bandage (373, 258, 92, 52); Pack (373, 205, 92, 48) | Unchanged |
| Clear, fail, Patron cards | Up to 320 x 304 | Existing modal and 2x2 Patron grid. Only the gain line text changes for toll. |

- The Even Span never asks for a new tap. The player walks on; the server spends the flare and plays the existing flare burst on the span. The top bar FLARE count drops at once.
- Span toasts (draft, 36 chars or less): "SPAN 1/2. ONE FLARE LIGHTS TWO.", "SPAN 2/2. THE COUNT HOLDS.", "TOLL LIGHTS TWO. 20 MARKS AT CLEAR."
- Hidden trial reveal uses the wave banner slot for about 2.5 s. Core cut uses the toast strip, so it does not cover the wave line.
- Page 2 gains one short row. Keep four short rows and check it through `TrialLayout` with real strings at 568 x 320 and 568 x 276. If it clips, cut words. No scrolling, no smaller type.
- At 568 x 276 the flare button rises to y 113 to 169, close to the toast strip. Check that still so the span toast does not sit under the thumb. If it clashes, use world color, the flare burst and the FLARE count only at that size.
- Every control stays at 48 px or more.

### 3.11 Frame-time and parts risks

| Risk | Today | Limit | What to do |
| --- | --- | --- | --- |
| p95 already over target | Round 47 phone run p95 18.45 / 18.41 / 18.21 ms (round 45 median 17.72 ms). One frame over 33 ms. | p95 under 18 ms | Close the round 47 overage first (round 48 per-frame pass or a real phone run). No new lights, emitters, ScreenGuis or per-frame part work. Three clean runs after pieces 2, 4, 5. Stop if p95 is 18 ms or more. |
| Parts | 43 static, 163 with 10 Silt. Plan: 47 static, 167 with 10 Silt, 191 at the worst wave. | Trial arena 170, scene 450 | Four parts only. Do not raise the cap to fit extras. If more parts are truly needed, re-baseline with a measured run. |
| Lights and emitters | 7 lights, 3 emitters. No change. | 12 lights, 8 emitters scene wide | Span uses Neon plus the existing flare parts and FlareLight. Belly uses existing lamps, GroundMist and AshPuff. |
| Co-op load | Up to 39 enemies total, Silt alive cap 8, 4 avatars and 4 flare effects. Perf row only tests 10 Silt. | p95 under 18 ms on a real 4-Bearer run | If p95 breaks, first set Trial Two's extra count to 1 per extra Bearer in TrialData (do not change Trial One's constant), then consider a lower Trial Two Silt cap. |
| Break beat | Fade 4 anchored parts once at 150 s, after Bearers move. | No long frame at 2:30 | 0.4 s tween on transparency and collision. No unanchored physics, no per-frame part writes after the beat. Near enemies removed the same tick. |
| Server tick | One zone test per member per tick from 85 to 150 s. | No snapshot growth | Mark dirty only when span count or state changes. Keep span state in the existing snapshot. |
| READ card and toasts | Page 2 grows by one row. | Fits at 568 x 320 and 568 x 276 | Check with real copy. Shorten words before changing layout or type size. |

No new textures, meshes, sounds, rigs or paid services.

## 4. Build order for the PC chat

Round 47 combat is on main (BUILD 47, `36a9a59`), so balance runs test final combat. Pieces 1 and 2 do not touch combat and can start now. Each piece ships alone with tests green, a still and a budget line. Five build rounds plus one proof round. Gate: round 47 reads p95 0.2 to 0.5 ms over 18 ms; clear that first.

1. **Copy and window (S).** `TextData`, `TrialData`, trial tests. Terms, page 2 rows, Wave 2 and 3 lines, hidden banner, core-cut line, span toasts, toll gain line. No behavior change. Exit: text tests pass; READ card fits 568 x 320 and 568 x 276; Dwij answers the title question.
2. **Deck split and break staging (M).** `TrialSet`, `TrialEffects`, `TrialService` timeline flags, `TrialData`, perf spec and budget doc. Split deck, stripe, edge; add EvenSpan and 4 far points; gap opens at 85 s; at 150 s span and near deck fade off and Bearers move to the far deck, no bite or Warden yet; waves 3 and 4 spawn far; update Budget fields. Exit: 167 of 170 parts, 47 static, 7 lights, 3 emitters; no cap bump; stills at 0:30, 1:30, 2:40, 4:20; p95 check.
3. **Co-op rooms (M).** `TrialService`, `TrialData`, trial tests. Allow trial-two in `findOpenRoom`; four spawn CFrames; two Silt per wave per extra Bearer; same late-join rule; far spawn after 150 s. Exit: solo unchanged; 2, 3 and 4 Bearer rooms work; spawn totals 15, 23, 31, 39; late join after 67.5 s pays 0; 4-Bearer phone run logged.
4. **Even Span rule (M).** `TrialLogic`, `TrialService`, `TrialHud`, `TrialLayout` if needed, trial tests. Pure span helper; zone check; auto flare through shared `fireFlare`; toll credit once per run; clear deduction; span state in snapshot; toast and toll gain line. Exit: unit tests for 1, 2, 3 and 4 on the span with and without flares; flare still stuns; toll 20 each, once, floor 0; no soft lock; three clean phone runs.
5. **Break bite and Warden core (M).** `TrialData`, `TrialService`, `TrialEffects`, `TrialHud`, trial tests. 15 damage for near-deck Bearers at 150 s; near enemy cleanup; Warden flag, 1.15 scale, wave line and banner; core cut +1 flare to each standing Bearer once. Exit: break damage and fail path tested; Warden once; counts stay 9 Silt and 6 Loam; no budget change; stills of hidden banner and core cut.
6. **Proof and close-out (S/M).** Budget doc, bugfix log, handover docs. Solo and 2, 3, 4 Bearer runs; record clear time, falls, core-cut rate, Patron accept and decline, Brass Flare path; three clean phone p95 runs at 568 x 320. Exit: no ORV names in copy; three p95 runs under 18 ms; no console errors; PC chat publishes in Studio as usual.

Do not build here: Geumho factions, ground rats, Dark Keeper, the statue, Phantom Prison, the Green Zone, new rigs, a new weapon, a new currency, or any new light, emitter or ScreenGui. Do not edit Trial One, the hub, or round 47 combat files for this. If time is short, pieces 1, 2, 4 and 5 make a complete solo rebuild; piece 3 turns the Even Span into a team rule.

## 5. Three questions for Dwij's taste

1. **Title and fiction.** Keep "TRIAL TWO: THE LONG PLATFORM" and put the escape on its outer span, or rename the trial to "The Broken Span"? **Recommendation: keep the title.** Records, the hub board, save keys and set names stay stable, and the window terms and wave lines tell the bridge story. A rename can be a later pass after he plays it.
2. **Cost of an odd crossing.** When a Bearer crosses alone or the count is odd, should the span take one flare, with Toll credit for 20 Marks at clear when the room has no flare (recommended), or should Toll always hold the span for one at no cost? **Recommendation: flare first, 20 Mark credit as the safety net.** It gives the Brass Flare and the Patron pledge real weight, never locks anyone out, and matches the 20 Mark decline price so it reads as a fare. If 20 feels harsh for a solo first-timer, 10 Marks keeps the decision. Free does not.
3. **End point.** Stop at the escape and the Warden inside 4:30 (recommended), or run on into the tunnel toward a first Meeting room, for example 6:00? **Recommendation: stop at 4:30.** It keeps the timer, four waves and 15 enemies, keeps the phone budget safe, and leaves Geumho, the tunnel, Phantom Prison and the Green Zone for Trial Three.

## 6. Sources and confirmation status

- **ORV:** ORV wiki (`omniscient-readers-viewpoint.fandom.com`) pages for Sub Scenario: Escape, Hidden Scenario: Commander Slayer, Main Scenario 1, 2 and 3, Geumho Station and Sponsor Selection, plus webtoon chapters 7 to 15 and 26; webtoons.com episode list (`title_no=2154`, pages 1 to 3); `orv.pages.dev` chapters 6 to 30; archive.org English novel copy (Sponsor Selection window); wuxia recaps for chapters 1 to 10 (ordering only).
- **Game at `main` commit `36a9a59` (BUILD 47):** `TrialData`, `TrialLogic`, `TextData`, `Progress`, `TrialLayout`, `TrialSet`, `TrialService`, `TrialEffects`, `TrialHud`; `tests/trial.spec.luau`, `tests/performance.spec.luau`; `docs/design/performance-budget.md`, `bugfix-log-round45.md`, `bugfix-log-round47.md`, `docs/handover-buffy.md`.

Still not confirmed: the research placements listed in 1.5, including the "Stone of Sin" name (no such item; the item is the Ichthyosaur's Core); co-op balance for Trial Two (no balance model today; extra counts, the 15 damage bite and the +1 core flare are proposals needing real solo and 4-Bearer runs after round 47); and the phone p95 effect of 4 new parts and a 4-Bearer room (part counts are arithmetic; frame time is a risk until measured).
