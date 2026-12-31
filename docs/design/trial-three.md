# Trial Three: The Lamp Floor (design plan, round 101)

Design only. This plan changes no game code. It sits on BUILD 100 (commit `f0d8dca`), where Trial One (the train car, 1:30) and Trial Two (The Long Platform, 4:30) are both proven from entry to clear, and the clear card and save readout are live.

The numbers in this plan are proposals for Dwij to approve or change before any build round starts.

## 1. The beat it adapts, and where it sits

### 1.1 The beat in our own words

In the source timeline, after the escape over the broken bridge and the hidden trial inside the beast, the survivors reach a base and then face a new scenario. That scenario orders them to hold one small safe zone while attacks come at them every night. The rule is simple and heavy: stay inside the safe ground while the dark presses in. Later the same scenario tightens into one long defence against a flood of monsters.

We adapt only that shape. A small square of lit ground in a cold room. Nights that arrive one at a time. A safe zone that shrinks at the bell. A last flood.

No source character, station, group, scenario or monster name appears in this plan or in any proposed copy. The things we leave out are listed in 1.3.

### 1.2 Where it sits after Trial Two

| Step | What the player meets | Length | Purse |
| --- | --- | --- | --- |
| Trial One: Next Stop | The train car. Hold the car until it reaches Pier Nine. Silt, Moth, Loam. | 1:30 | 120 marks, plus 25 team bonus |
| Trial Two: The Long Platform | The deck under the lamps. Wave 2 splits the deck and lights the Even Span. At 2:30 the near deck falls and the Warden waits below. | 4:30 | 200 marks, plus 40 team bonus |
| Trial Three: The Lamp Floor | The floor under Pier Nine. A gold square of light at the centre, four cold lamp posts, and the dark outside the light. | 5:00 | 280 marks, plus 50 team bonus |

In the player's path:

1. Trial One clears, unlock Trial Two.
2. Trial Two clears, unlock Trial Three.
3. Trial Three clears. The Trial Three clear card points to the next sealed floor, not built yet.

The player arrives here three ways: the STEP THROUGH button on the Trial Two clear card, the menu CONTINUE button when Trial Three is the next uncleared trial, or the first sealed door on the hub when Trial Two is cleared. Section 5 covers all three.

### 1.3 What we leave out of the adaptation

- Named companions, factions, landlords and bystanders. No NPCs, no dialogue. Roles stay as systems, the same as Trial Two.
- The night fee in a second currency, food, PvP, illusions, statues, tunnels and the prison.
- The literal count of seven nights. The run has four waves, the same shape as Trial Two.
- Any borrowing of the source's place or group names. We coin our own names instead (section 2).

One risk to state plainly. Earlier shipped copy from before this round already uses a few source words in the menu sky and cutscene lines (Fourth Wall, Star Stream, Constellations). This plan adds none of them and proposes none. Renaming the old lines is a separate copy round and is not part of Trial Three.

## 2. Coined names

Every new name in Trial Three is our own. The table lists each one and what it does.

| Name | What it is and what it does | Where it shows |
| --- | --- | --- |
| **The Lamp Floor** | The Trial Three place. A square iron depot floor under Pier Nine with a ring of four lamp posts. Also the trial title: `TRIAL THREE: THE LAMP FLOOR`. Trial id `trial-three`. | Window, banner, hub board, save |
| **The Hearth** | The gold square of lit floor at the centre. Starts 8 x 8 studs and shrinks to 4 x 4 at the Night Bell. It never goes out. Standing inside it is safe from the Cold. | Window, toasts, set |
| **The Cold** | The rule outside lit ground. After 3 seconds outside the Hearth or a lit Wick Ring, a Bearer loses 4 health per second. | Window page 2, toast, HP bar |
| **Wick Post** | One of four grey lamp posts on the floor. Cold at the start and after the Night Bell. | Set, window |
| **Wick Ring** | The gold ring at the foot of a Wick Post. Stand inside it and tap FLARE to light the post for 25 seconds. | Set, window, toast |
| **Light a wick** | The action of spending a flare in a Wick Ring. The flare still bursts and stuns in radius 15. | Toast, window page 2 |
| **Snuff** | What Soot does to a lit Wick Post. The post goes cold at once. | Toast, wave line |
| **The Night Bell** | The 3:00 break. A bell toll, the Hearth shrinks to half, every Wick Post goes cold, and Wave 3 opens. | Banner, toast, timeline |
| **Soot** | A Silt that runs for the nearest lit Wick Post instead of the Bearer and snuffs it. Same Silt rig and stats, only the colour is darker and the target is the lamp. With no lit post, Soot fights like a normal Silt. | Window, wave lines, HUD |
| **The Flood** | Wave 4. The four Floor Gates open and a mixed wave comes until the last 30 seconds. | Wave banner and line |
| **Floor Gates** | The four spawn mouths, one on each side of the floor. Data points only. | Wave data |
| **FIRST DARK** | Wave 1 name. | Wave banner and line |
| **THE COLD** | Wave 2 name. | Wave banner and line |
| **THE NIGHT BELL** | Wave 3 name. | Wave banner and line |
| **THE FLOOD** | Wave 4 name. | Wave banner and line |

Existing names that carry over without change: Silt, Loam, Marks, Bearers, Watchers, Keeper, Ledger, Patron, Kiosk, Tin Bandage, Iron Baton, Brass Flare, FLARE, PACK, READ WINDOW.

New save fields: `trialThreeClearCount`, `trialThreeBestSeconds`, `trialThreePatron`.

## 3. The place

### 3.1 What it is

The Lamp Floor is a cold square room under the Pier Nine freight shed. It is the floor where the line keeps its lamps. A gold square of lit floor sits at the centre, the Hearth. Four grey Wick Posts stand around it, one near each corner, each with a thin gold ring at its foot. Four Floor Gates sit at the middle of each wall. A Kiosk stands on the Hearth edge.

It looks and feels different from the two places before it in one clear way. The train car is a long box you look down. The Long Platform is a long deck you run along and cross. The Lamp Floor is a square room you circle. The enemy does not come from one end. The dark comes from every side, and the floor itself decides where you can stand.

### 3.2 Geometry and points (first pass)

| Piece | Size and place | Reads as |
| --- | --- | --- |
| Floor | 44 x 44 studs at y 0, x -22 to 22, z -22 to 22 | Cold iron floor, same material family as the platform |
| Hearth | Gold slab, 8 x 8 at centre (x -4 to 4, z -4 to 4), top flush at y 0. Shrinks to 4 x 4 at the Night Bell. | The only warm light. Gold Neon edge, soft gold light |
| Wick Posts (4) | At (14, 0, 14), (-14, 0, 14), (14, 0, -14), (-14, 0, -14), post 6 studs tall | Grey lamp post, cold lens. Gold lens and gold pool when lit |
| Wick Rings (4) | Thin gold Neon ring, radius 3, flat on the floor at each post foot | Stand here to light the post |
| Floor Gates (4) | North (0, 0, -21), South (0, 0, 21), West (-21, 0, 0), East (21, 0, 0) | Open dark mouths in the wall, reuse the carriage doorway frame |
| Kiosk | On the Hearth edge at (0, 0, 3) | Same Kiosk, inside the light so it stays reachable after the Hearth shrinks |
| Spawn | (0, 3, -1), on the Hearth. Team spawn slots near it. Late join after 150 s spawns on the Hearth at (0, 3, 0). | Safe entry |

Walls are the room boundary. Collision keeps every Bearer inside x -21.4 to 21.4 and z -21.4 to 21.4. There is no edge to fall from. A Bearer fails here only from lost health.

### 3.3 What it reuses

- Trial Two deck kit: floor panels, stripes and edging for the Lamp Floor ground. The EvenSpan slab becomes the Hearth slab, resized down at the Night Bell.
- Trial Two deck lamps and DeckLight: the four Wick Posts are the lamp part plus a ring; the Hearth glow and Kiosk glow carry the rest.
- The carriage doorway frame from Trial One or the bay frame from Trial Two as the four Floor Gates.
- FlareZone, FlareCore, FlareLight and FlareSmoke: the existing flare pool does the Wick Post burst, its light and its stun. No new light part.
- GroundMist and AshPuff: low floor mist and embers.
- Silt rig for Soot. Same parts, same stats, darker colour. No new rig.
- TrialHud, TrialLayout, TrialService rooms and waves, Kiosk, PACK, bandages, window card, wave banner, toast strip, clear and fail cards, clear card hold and countdown, Patron Call, save line.

### 3.4 Budget

Current measured pins in the tests:

| Set | Static parts | Full wave parts | Lights | Emitters | Textures |
| --- | --- | --- | --- | --- | --- |
| Trial arena (pin) | - | 170 | 12 | 3 | - |
| Trial Two (pin) | 50 | 194 | 12 | 3 | - |
| Trial train (pin) | 102 | 230 | 8 | 3 | 15 |

The Lamp Floor plan:

| Item | Plan | Cap | How |
| --- | --- | --- | --- |
| Static parts | 59 | none separate; full wave is the gate | Trial Two kit 47 plus 12: Hearth slab 1, Hearth gold rim 1, Wick Rings 4, Wick Posts 4, Floor Gate frames 2 reused in pairs |
| Enemies alive at once | 6 (max 2 Loam, 2 Silt, 2 Soot) | alive cap 6, same as Trial Two | 2 Loam at 16 plus 4 Silt or Soot at 12 = 80 parts |
| Full wave parts | 139 | 170 | 59 static + 80 enemy parts. Pin a new perf row at 139 or lower |
| Lights | 10 | 12 | 8 static (Hearth, 4 Wick Post lenses, Kiosk, rim, DeckLight) plus FlareLight and one enemy light. A lit Wick Post changes its existing lens colour and brightness, it never creates a light |
| Emitters | 3 | 3 | GroundMist, AshPuff, ember |
| Textures | 0 new | 15 total | Reuse the existing kit textures only |
| Sounds | 0 new | - | Reuse Toast, Message, Flare, Hit, Bell from the existing sound set |
| Screen Guis | 0 new | - | Same TrialHud root, same modal, same top bar |

If the built set cannot fit 59 static parts, cut the four Wick Rings first and show the ring as a gold Neon outline on the post base. Do not raise the 170 part cap.

## 4. The shape of the run

### 4.1 The numbers, in Trial Two form

- Timer: 5:00 (300 seconds). Final warning at 4:30 (30 seconds left, 270 s).
- Waves: 4, at 0:20, 1:35, 3:00 and 3:55 (20, 95, 170, 235 seconds).
- Break: the Night Bell at 3:00 (170 seconds), on the Wave 3 banner.
- Clear: 5:00 (300 seconds), on the clock. The room clears when the timer reaches zero and the Bearer still stands. No boss kill is needed for the clear.
- Purse: 280 Marks, plus 50 if every Bearer in the room still stands. Solo pays 330.
- Starting purse: 80 Marks once, on first arrival to Trial Three.
- Kiosk: same three items and prices. Tin Bandage 20, Iron Baton 60, Brass Flare 80.
- Flares: 3 at spawn, plus 1 if Brass Flare is owned, minus 1 if a Trial Three Patron Mark is held.
- Patron Call: after the clear, same card and numbers as Trial Two. Accept pays +50 Marks, sets the Mark, and pledges 1 flare on each later Trial Three run. Decline takes 20 Marks, leaves no Mark, and keeps full flares.
- Late join: after 75 seconds (first quarter of 300 s) a Bearer sees the clear card, earns 0 Marks and no clear count, same as Trial Two.
- Team rooms: up to 4 Bearers. Each extra Bearer adds 2 enemies to every wave from that wave's extra pool (1 Silt and 1 Soot). Spawn totals: 1 Bearer 21, 2 Bearers 29, 3 Bearers 37, 4 Bearers 45. Alive cap 6 throttles the room.
- Solo enemy totals: 21. Silt 9, Soot 6, Loam 6.

### 4.2 Waves

| Wave | At | Banner | Spawn (solo) | What changes |
| --- | --- | --- | --- | --- |
| 1 | 0:20 | `FIRST DARK` | 2 Silt, 1 Loam from two gates | The Hearth is lit. The Cold is off. Plain fight, learn the room. |
| 2 | 1:35 | `THE COLD` | 1 Soot, 2 Silt, 1 Loam | The Cold turns on. From here, 3 seconds outside lit ground costs 4 health per second. Wick Posts can be lit with FLARE for 25 seconds. Soot runs to the nearest lit Wick Post and snuffs it. |
| 3 | 3:00 | `THE NIGHT BELL` | 3 Soot, 2 Silt, 2 Loam from all four gates | The Night Bell rings. The Hearth shrinks from 8 x 8 to 4 x 4 over 0.4 seconds. Every Wick Post goes cold at once. The Cold stays on. Bearers get the normal 3 second grace, no instant damage. |
| 4 | 3:55 | `THE FLOOD` | 2 Soot, 3 Silt, 2 Loam from all four gates | The four Floor Gates stay open. Spawns stop at 4:30 (final warning). Hold the Hearth and any wick you light until 5:00. |

Spawn points for data: Wave 1 uses NorthGate and SouthGate. Wave 2 uses WestGate and EastGate plus one mixed gate. Waves 3 and 4 use all four gates. Exact point per enemy is set in the build round.

### 4.3 The break: the Night Bell

At 170 seconds, on the Wave 3 banner, in this order:

1. The Night Bell tolls once, through the existing bell sound at low volume. The four cold lamp lenses gutter for 0.6 seconds.
2. The Hearth shrinks from 8 x 8 to 4 x 4 with a 0.4 second tween on one slab and one rim. No new part. Bearers outside the new 4 x 4 get the normal Cold grace of 3 seconds.
3. Every lit Wick Post goes cold at once. Soot already on the floor keeps its target rule.
4. Wave 3 opens on all four gates. The banner reads `THE NIGHT BELL` with the line `Wave 3. The Night Bell rings. Half the Hearth is gone.`
5. Kiosk stays inside the new 4 x 4 Hearth edge, so the Pack and the Kiosk stay reachable.

### 4.4 The Cold and Wick Posts

- Lit ground is the Hearth (8 x 8 before the bell, 4 x 4 after) or any lit Wick Ring and its pool (circle radius 7 around a lit post). A Bearer with feet on lit ground is warm.
- A Bearer outside lit ground builds Cold. For the first 3 seconds nothing happens except one toast, `The cold is in your coat.` From second 3 on, health drops 4 per second through the existing damage path. Cold damage cannot be dodged and ignores nothing. At 0 health the normal fail path runs.
- The Cold is off in Wave 1 and the calm before it. It turns on at 1:35 with Wave 2 and stays on to the clear.
- Tap FLARE while standing in a Wick Ring: the flare is spent, the post lights for 25 seconds, its lens turns gold, its pool lights radius 7, and the normal flare burst fires (radius 15, 3 second stun on Silt, Soot and Loam). The FLARE count in the top bar drops by 1.
- Tap FLARE away from a Wick Ring: normal combat flare, same as today.
- A lit post that reaches 0 seconds, or is snuffed by Soot, goes cold at once: pool off, lens grey. It can be lit again for 1 flare.
- Safety valve for tuning, kept in reserve: if Dwij finds solo flare starvation too harsh, a cold post relights when a Bearer stands in its ring for 3 seconds, no flare. The first pass ships the flare cost only.

### 4.5 Clear, payout and fail

- Clear at 5:00 on the clock. Toast `Trial cleared. 280 Marks, plus 50 for the team.` Clear card title `TRIAL CLEARED`, line `The lamp holds. The dark is counted.` Gain line `+330 MARKS  (280 purse + 50 team bonus)` (with the same hold, countdown and post payout marks as round 99 and 100). Next line `The next floor is not open.`
- Fail only from health reaching 0, by enemy hits or by the Cold. Fail card same as Trial Two, with `The cold takes what the lamp does not hold.` as the fail line and `The count stopped at wave {wave} of {total}.`
- No clear-count change on a fail. No fail from standing outside the light, only the health drain.

### 4.6 Draft copy (all lines 72 characters or fewer)

- Window page 1: grade `E`. TERMS `Hold the lit ground until the count ends.` CLOCK `5:00`. PURSE `280 Marks. Plus 50 if every Bearer still stands.` FORFEIT `The cold takes what the lamp does not hold.`
- Window page 2: CLAUSE `Grey posts wait cold. A flare lights one for 25 seconds.` COLD `Outside the light, the cold takes 4 health a second after 3 seconds.` SOOT `Soot runs for the lamps, not for you.` CLOCK `The clock is already running.`
- Wave lines: Wave 1 `Wave 1. Silt at the gate. Hold the Hearth.` Wave 2 `Wave 2. The cold is in the room. Light a wick.` Wave 3 `Wave 3. The Night Bell rings. Half the Hearth is gone.` Wave 4 `Wave 4. The Flood. Hold what light is left.` Final warning `30 seconds left. No new Silt. Hold the light.`
- Toasts: `Wick lit. 25 seconds.` `Wick out.` `The cold is in your coat.` `Hearth holds half.` `Soot snuffs the wick.` `Wave clear. The line writes it down.` (existing).
- Patron Call: subtitle `The Lamp Floor keeps its own ledger.` Decline and accept lines reuse the Trial Two shape with Trial Three numbers.
- Hub board row: `TRIAL THREE: THE LAMP FLOOR`.

## 5. New mechanics, and how a phone player reaches them

### 5.1 What is new against Trial One and Trial Two

| Mechanic | Trial One | Trial Two | Trial Three |
| --- | --- | --- | --- |
| Ground rule | None. Hold the car. | The outer span breaks; cross on the Even Span. | Lit ground. Stand in the Hearth or a lit Wick Ring or the Cold drains health. |
| Mid run break | None. | At 2:30 the near deck falls; near Bearers take 15 damage; the Warden waits below. | At 3:00 the Night Bell shrinks the Hearth to half and blows every Wick Post cold. No fall, no instant damage. |
| Lamp posts | None. | Four lamps die one per wave, decoration and mood. | Four Wick Posts are usable. Spend a flare in a Wick Ring to light one for 25 seconds. |
| Dark rule | None. | The belly is dark but harmless. | The Cold: 4 health per second after 3 seconds outside lit ground, from Wave 2 on. |
| Special enemy | Moth. | Loam Warden with the core flare cut. | Soot, a Silt that snuffs lit Wick Posts instead of chasing the Bearer. |
| Final wave | Last Silt. | Close Call. | The Flood from all four gates. |
| Clear | Kill or survive 1:30. | Last the 4:30 (Warden optional). | Last the 5:00 (Hearth never goes out, so no soft lock). |

What stays familiar: the same baton chain, the same Silt and Loam telegraphs, the same flare stun, the same bandage, Pack, Kiosk, Patron Call and clear card hold.

### 5.2 Phone controls at 568 x 320 (no new keys, no new buttons)

| What the player does | Control | What changes on screen |
| --- | --- | --- |
| Stay safe | Move pad, walk onto the gold Hearth or into a gold Wick Ring | Gold floor under the feet, HP bar stays white |
| Light a post | Stand in the gold ring at a Wick Post, tap FLARE | FLARE count drops by 1, post lens turns gold, pool lights, normal flare burst fires, toast `Wick lit. 25 seconds.` |
| Fight | BATON, FLARE, DODGE, bandage, Pack, all unchanged | Same top bar and toasts |
| Read the rules | READ WINDOW, page 1 and page 2 | Adds the COLD and SOOT rows on page 2 |
| Buy | KIOSK from the top row, on the Hearth edge | Same Kiosk card, same three items |

- No new button, panel, key or top bar field. The FLARE button carries both jobs: relight near a Wick Ring, burst in combat anywhere else.
- The Cold shows as health loss plus one toast. The HP bar already turns red at 30 percent. No new meter.
- Toast lines are 30 characters or fewer. Page 2 adds two rows and must be checked against `TrialLayout` with the real strings at 568 x 320 and 568 x 276. If it clips, cut words, not type size.
- Every control stays at 48 px or more.

## 6. Phone budget

Target: p95 frame time under 18 ms at 568 wide, measured in Studio play on this PC the same way as every round. The last clean phone p95 inside Trial One was 17.96 / 18.01 ms (round 94). That leaves no room for a new light, emitter, ScreenGui or per frame part write.

What this plan costs: 59 static parts, 6 enemies alive at once, 139 parts at the full wave, 10 lights, 3 emitters, 0 new textures, 0 new sounds, 0 new ScreenGuis. The Wick Post lens is the existing lamp part with its colour and brightness changed. The Hearth shrink is one 0.4 second tween on two anchored parts, once per run. The Cold check runs once per tick per Bearer (max 4) and the Soot target scan once per second per Soot (max 3), both on the server. Snapshots mark dirty only when a wick or the Hearth changes state.

Cut order if p95 reaches 18 ms or more:

1. Cut Soot's snuff rule. Soot becomes plain Silt, or is removed from the waves. No new code, lowest player impact.
2. Two Wick Posts instead of four (diagonal corners). Static parts drop by 2.
3. Replace the Hearth shrink tween with an instant hide of the outer rim and a snap resize of the slab.
4. Lower the alive cap from 6 to 4.
5. Reduce the Flood to two gates.
6. Drop the mist bump at the Night Bell.

Never cut: the 6 second clear card hold and countdown, the save line, the timer, the payout. Stop and re-baseline before raising the 170 part or 12 light caps.

## 7. Build order and risks

Each step is small enough for one round: copy, tests, check exit 0, counts and the budget line. Do not start step 2 until step 1 passes.

1. **Copy and data skeleton (S).** Text block for Trial Three in `TextData`, the `TrialData.TrialThree` table (clock, waves, purse, Patron, budget fields), text tests. No behaviour change. Exit: all copy 72 characters or fewer; window page 2 fits 568 x 320 and 568 x 276 with real strings; no borrowed names in the new copy.
2. **Save, unlock and the menu path (M).** `Progress` fields `trialThreeClearCount`, `trialThreeBestSeconds`, `trialThreePatron`; unlock after Trial Two clears; `HubLogic.continueTarget` order Trial One, Trial Two, Trial Three; hub board third row and first door; Trial Two clear card `HasNext = true` with `NextSealed` `The next floor is counting lamps.`; Ledger row; tests. Exit: old saves load clean; CONTINUE picks Trial Three only when Trial Two is cleared; no change to Trial One or Trial Two timing.
3. **The Lamp Floor set and perf row (M).** New set builder reusing the Trial Two kit, Hearth slab, Wick Rings, Wick Posts, Floor Gates, shrink state; perf budget test pins; no enemies yet. Exit: 59 static parts, 10 lights, 3 emitters, 0 new textures; three clean phone p95 runs at 568 x 320 before enemies are added.
4. **Hearth, the Cold, Wick Post FLARE (L).** Pure helpers in `TrialLogic` (lit ground test, Cold tick, wick state), server tick, FLARE relight through the existing `fireFlare`, HUD toasts. Exit: unit tests for inside, outside, grace, drain, relight, stun still works, solo survives 3 seconds outside then loses 4 per second; no soft lock; phone p95.
5. **Soot and the wave schedule (M).** Soot flag on the Silt rig (colour only), target the nearest lit Wick Post, snuff, waves 1 and 2 at 20 and 95, spawn points. Exit: Soot walks past Bearers to a lit post; with no lit post it fights like Silt; counts stay inside the plan; phone p95.
6. **Night Bell, the Flood, clear and reward (M/L).** Break at 170 with the shrink, posts cold, waves 3 and 4 at 170 and 235, spawns stop at 270, clear at 300, 280 plus 50 payout, save record, Patron Call, clear card copy and hold, fail line. Exit: a full solo run to clear; clear card reads `+330 MARKS  (280 purse + 50 team bonus)` and marks after payout; three clean phone runs; two Bearer room test.
7. **Team rooms and close out (M).** Up to 4 Bearers, +2 per extra Bearer (1 Silt and 1 Soot), late join after 75 s, spawn and Hearth sharing, budget doc, bugfix log, names audit. Exit: no borrowed names in any new string; three p95 runs under 18 ms; counts pinned.

### Risks

| Risk | Why it matters | First response |
| --- | --- | --- |
| Name and takedown risk | The source is a known manhwa. Any borrowed place or group name invites a takedown. | New copy uses only coined names. Old sky and cutscene lines with source words get a separate rename round before launch. |
| Two light rules at once | Hearth plus Wick Rings plus the Cold is more to learn than Trial Two. | Wave 1 is calm and safe with the Cold off. Page 2 states both rules in four short rows. One toast when the Cold first turns on. |
| Flare starvation | Solo has 3 flares and every relight costs 1, while flares also save a hit. | Brass Flare 80 in the Kiosk. Keep in reserve: a 3 second hold in the Wick Ring relights for free. Tune after the first solo runs. |
| Cold tuning | 4 health per second can feel unfair, or too weak to matter. | 3 second grace, one warning toast, HP bar red at 30 percent. Tune between 3 and 6 in step 4, before waves are added. |
| Phone p95 | 4 Wick Post lights plus Hearth plus flares is 10 lights, near the 12 cap with no margin. | Lights reuse existing parts. Follow the cut order in section 6. Stop if p95 is 18 ms or more. |
| Soot soft lock | Soot could snuff every post during the Flood. | The Hearth never goes out, so Soot can never remove all safe ground. |
| Economy | 330 plus 50 Patron per clear is above Trial Two's 240 plus 50, and 80 starting Marks. | Kiosk prices stay, Marks cap stays 999. Watch totals after two clears. |
| Co-op sharing | Four Bearers share 2 Loam and 9 Silt while Soot hunts lamps. | Extra pool is 1 Silt and 1 Soot per extra Bearer. Alive cap 6. No extra Loam without a balance run. |
| Scope creep | It is easy to add new rigs, keys and panels. | No new rig, texture, sound, key or ScreenGui. Reuse only. Small steps, each one round. |

## Weakest thing a player would notice

Two light rules in one room: standing in light and relighting posts means a new player will spend the first night of Wave 2 learning where the floor is safe while the Cold is already draining health.
