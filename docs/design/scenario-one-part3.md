# The Ninth Lamp: Scenario One plan, part 3

Sections 8 to 10 and the key calls. Part 1 is [scenario-one.md](scenario-one.md). Part 2 is [scenario-one-part2.md](scenario-one-part2.md).

## 8. Roblox options

Platform facts in this section were checked on December 26, 2026. Official Roblox pages are linked where they are used. Numbers we pick for the game are marked first pass.

### Avatars

Use the player's own Roblox avatar. Roblox characters are built on a Humanoid model and appearance can be changed through a HumanoidDescription; the default is the player's own look ([character appearance docs](https://create.roblox.com/docs/characters/appearance)). Own avatars cost no asset work, give players identity and are what Roblox players expect. The cost is scale: players arrive in very different sizes and shapes. So the car is built wide, the aisle is clear, and seats are not collision traps. A free Harbor Line coat as an optional uniform can come later. The slice does not force a body.

**Server size.** Roblox lets creators set a server size of up to 200 players, a limit raised for everyone in April 2023 ([Roblox announcement](https://devforum.roblox.com/t/experience-join-improvements-server-size-join-queues-and-social-slots-reservations/2294621)). The limit is set per place in the Creator Dashboard ([Players.MaxPlayers](https://create.roblox.com/docs/reference/engine/classes/Players/MaxPlayers)). We choose **8** for the slice (section 7).

### System windows (ScreenGui)

- A new `SystemGui` ScreenGui sits beside the existing `GameUI`, so the scaffold's screens and styling stay as they are. The window controller, HUD and hub panels live in the new GUI.
- Look, from the visual research ([05-visuals.md](../orv/05-visuals.md), section 6): angular cut glass panels, stacked double borders, outer glow, uppercase headings, a typewriter reveal that can be skipped with a tap, and the small top right glyph row. Gold windows for Trials and the Patron Call. Cyan windows for status, Marks, Record and Rewards. Blue is information, gold is the story.
- Colours and fonts come from our own scaffold to keep the game original: `Palette.StarGold` and `Palette.CyanHolo`, with `Palette.Ink`, `Palette.Cobalt` and `Palette.Paper`, and `Theme.Font.Mono` for window text with `Theme.Font.Holo` for stamps and headings. The ORV fan CSS hex codes are not used.
- Built with `Frame`, `UIStroke`, `UIGradient`, `UIScale`, `UIShadow` and `TweenService`; no per element backdrop blur exists on Roblox, so a glassy look uses translucent panels plus a global `BlurEffect` when a window opens. Hide captions from a phone's notch with the safe insets the existing `ScreenManager` already uses. Touch targets stay at 44 px (`Theme.TouchTarget`). Body text is at least 14 px on phones, per the UI kit rule.
- Every window has **Read again** and a page indicator. Text is short enough to fit a phone in landscape. Nothing closes by itself before it can be read; the trial clock is the only pressure.
- The status window shows the three stats, Marks, Patron, Favor, Debt (after reveal) and title. One small gift button sits on the HUD.

### DataStore

- Extend the existing `DataService` profile. One key per player, as Roblox's best practices recommend ([best practices](https://create.roblox.com/docs/cloud-services/data-stores/best-practices)). The value limit is 4,194,304 characters per key ([limits](https://create.roblox.com/docs/cloud-services/data-stores/error-codes-and-limits)); our profile is tiny.
- Profile fields for the slice: schema version, Marks, patron id, favor, gift debt revealed flag, titles, trial clears and best result, Record pages, first ride seen, first trial mercy flag, settings. Existing fields stay.
- Save at checkpoints, not on every hit: trial clear or fail, Patron choice, Kiosk purchase, first record unlock, player leaving, server shutdown. The scaffold's 120 second autosave stays ([Config.luau](../../src/shared/Config.luau), `AutosaveSeconds`). Studio uses the separate studio store name so tests never touch live data.
- Official per key throughput limits exist (25 MB read and 4 MB write per minute per key in the limits table). A small profile saved at checkpoints stays far below them.
- Numbers a player can spend are server owned. The client only displays them.

### Paid features: none

**We are not selling anything.** No game passes, no developer products, no subscriptions, no premium currency, no loot boxes, no paid random items, no ads, no paid early access. Not in the first slice, not in Chapter 1. Marks are earned only. Reasons:

- Gacha is the single loudest fear in the ORV fandom. "If the first trailer shows a banner and a rate up, the fandom will call it a betrayal." ([07-wishlist.md](../orv/07-wishlist.md), section 2)
- Paid random items carry a stack of rules on Roblox: odds shown before purchase and adding to 100 percent, restrictions for UK and Australian under 18 users, and a 2026 clarification covering spin, chest, upgrade, fuse and odds boost items. Free random rewards are exempt, but we are not adding random rewards either. We avoid the whole area. ([06-market.md](../orv/06-market.md), section 4)
- A first game should prove the loop, not the shop. If Dwij ever wants revenue, that is a separate decision with a separate plan, and the likely door is one time cosmetic items only, never power or odds.

### Age rating and content

- Creators must complete Roblox's Maturity and Compliance Questionnaire. An experience without content maturity information is restricted for all players ([content maturity docs](https://create.roblox.com/docs/production/promotion/content-maturity)). The labels are Minimal, Mild, Moderate and Restricted ([help page](https://en.help.roblox.com/hc/en-us/articles/8862768451604-Content-Maturity-Ratings)). A creator who answers only the age restricted question and publishes gets Content May Vary, which is available to age checked users 16 and older in most regions. To reach players under 16 by default, the full questionnaire is needed.
- Plan: answer the full Maturity and Compliance Questionnaire honestly at publish time, and keep the content inside **Mild** if the answers allow it. Mild covers repeated mild violence, heavy unrealistic blood and repeated mild fear. We aim lower: no blood at all, Silt burst into black ash, hits are shoves and flashes, the dark is spooky rather than gory, no gambling, no alcohol, no custom free chat (Roblox's own chat stays Roblox's). The label is Roblox's call from our answers, not ours to pick.
- The darker story beats (a city going dark, people disappearing, a fall) stay in words and light, not in gore. This keeps the game open to the younger half of the Roblox audience and to the webtoon readers.

### Performance on phones

- Roblox's official guidance says lower end phones have severe memory limits and can crash from running out of memory. Pick at least one baseline device, test on it through development, and watch frame rate and memory. The docs give one example from a test: stay under 1,000 draw calls and 1,000,000 triangles for a baseline device ([design for performance](https://create.roblox.com/docs/performance-optimization/design)). That example is not a hard platform limit.
- First pass targets for the slice: one small carriage and one platform, a low part count (set a real number after profiling, not before), at most 10 Silt alive, pooled effects, light particles, one `ColorCorrectionEffect` for the dark moment and one `BloomEffect` only if it survives the baseline phone. UI stays light: one typewriter label, no full screen blur outside the Patron Call. Set the game's baseline phone target with Dwij before publishing.
- Test on a real phone, not only on a PC. A PC test does not show real heat and memory.

### Studio testing and checks

- This cloud VM cannot run Roblox Studio and cannot reach Dwij's Studio MCP server ([studio-workflow.md](../studio-workflow.md); [toolchain.md](../toolchain.md)). Code is written here and checked with `./scripts/check.sh` (StyLua, Selene, luau-lsp, Lune specs, Rojo build).
- Playtests happen on Dwij's PC in Studio, through the MCP workflow in [studio-workflow.md](../studio-workflow.md): start play, read Output, drive the character, capture the screen, stop play. Two player testing also happens on his PC, in Studio or on a private test place; the exact method gets picked when the slice is ready, and it has not been tested yet.
- Lune specs (run here, free and fast) cover pure logic: trial clock, wave scaling, purse and tip caps, Favor changes, Gift effects, Debt math, profile migration, purchase validation. The client never computes a number it can spend.
- Honest status: there is no game code yet, only the scaffold, so nothing in this plan has been played. The scaffold itself has not been playtested in Studio either ([README.md](../../README.md)).

## 9. Scope for the first playable

**The goal of the slice:** prove in one short session that the loop works. Ride the train, read a window, survive Trial One, pick a Patron or refuse, land at Pier Nine, spend Marks, want more.

### In

- The last Harbor Line car scene, tunnel strip and Pier Nine platform, all in one place.
- The opening ride: phone with the serial's last lines, lights out, city lights out, PA line, gold window, Toll's two lines. Skippable only after a first clear.
- Trial One: 4 minute clock, three waves, Silt, baton, 3 flares, health, fall, spectator camera with one cheer button, clear and fail windows, Retrace, instant retry.
- One serial Page hidden in the car or seat area, added to the Record.
- The gold and cyan window UI, with page turning, Read again, typewriter and skip on tap.
- Six written Watchers: viewer count, event lines, tip toasts and Marks. No AI.
- The Patron Call: 3 offers plus decline, one active Gift, Favor, Debt reveal after one trial.
- Marks, the Kiosk with the Tin Bandage and the Iron Baton, the title Kept Every Seat, the Record.
- Persistence of Marks, Patron, Favor, titles, Record, clears and first time flags.
- The hub door to Chapter Two, locked, with a "next chapter" sign. No content behind it.
- Server side checks and Lune tests for the trial, economy, Patron and profile logic.
- Minimal placeholder sound hooks for the train hum, window open, swing, Silt hit, tip, clear and fall. Real audio IDs come from the sound list later.

### Out (on purpose)

- Chapter 2 and every other trial or station. No bridge scene, no city, no open area.
- Stats upgrades, Weight and Rebound, a second Gift, more Patrons, Patron switching, Favor tiers, Chorus.
- Player Watcher or Patron roles, spectator tipping, leaderboards, daily trials, seasons, quests.
- Custom avatars or uniforms, custom meshes, custom animation sets.
- Free chat or AI lines. No trading. No PvP.
- Any paid item, pass, currency or random reward. Any ads.
- Extra languages. English only in the slice.
- Cross server features or multiple places.

### Build order and rough sizes

A session is one focused work block with the agent. Sizes are first pass guesses, not promises. Total first pass estimate: about 11 to 16 sessions.

| Step | What it includes | Size | Rough sessions |
| --- | --- | --- | --- |
| 1 | Shared data shape and trial config: all numbers in one place, pure logic functions, Lune specs for clock, waves, purse, tips, Favor, Debts. | M | 1 to 2 |
| 2 | Window and HUD UI: gold trial window with pages, cyan status, clock, health, viewer ticker, feed, toasts, abandon and read again. | M | 2 |
| 3 | Train car scene and opening ride: geometry, lighting, camera, doors, phone, Toll, seat countdown. | M | 2 |
| 4 | Trial One server loop: seats, waves, Silt, combat validation, scaling, clear, fall, spectator, Retrace. | L | 2 to 3 |
| 5 | Audience layer: six Watchers, event triggers, cooldowns, tip caps, viewer count. | M | 1 to 2 |
| 6 | Patron Call, Gifts, Favor and Debt reveal. | M | 2 |
| 7 | Pier Nine hub, Kiosk, Record, title, trial board, save and load through DataService. | M | 2 |
| 8 | Polish and playtest on Dwij's PC in Studio: placeholder sounds, phone check, bug fixes from real play. | S | 1 to 2 |

Text to write along the way: about 100 to 150 short lines (window copy, six Watchers with about 6 lines each, three Patron cards plus decline, the serial Page, hub signs). This is a small writing job and can be drafted in parallel.

### Definition of done for the slice

1. A new player with no ORV knowledge can join, ride the train, read the window, clear or fall, reach the Patron Call, choose a Patron or decline, arrive at Pier Nine and buy at the Kiosk without help.
2. Two players can clear the car together and both see correct Marks and Patron state.
3. Marks, Patron, Favor, title and Record survive leaving and rejoining (with API access on in Studio or on a test place).
4. A fall costs the purse and never banked Marks, and retry takes one press.
5. Page 2 and the serial Page give a real, measurable edge (clue, tips, marks) and are never required.
6. There is no paid item anywhere in the game.
7. One phone test on a real device has no crash and stable frame rate (target to be set with Dwij).

## 10. Open questions for Dwij

Each one has a recommended default. Say yes and they are all decided.

| # | Question | Recommended default |
| --- | --- | --- |
| 1 | Do you approve the working names and title? The Ninth Lamp, Brinewick, the Serial *The Long Night of Brinewick*, Watchers, Bearers, Patrons, Marks, Gifts, Retrace, the Passengers, Trial One: Next Stop. | **Yes, lock them for the slice.** Names are cheap to change before publish. Do a proper name and store search before we publish anything. |
| 2 | Does multiplayer start in the train car, or do we build solo first and add players later? | **Cooperative from the train car.** Up to 8 per car, server size 8, solo works in the same system. If sync slows us down, the 1 player fallback in section 7 keeps the design intact. |
| 3 | How dark do we go: aim for the widest rating, or push horror? | **Aim Mild.** Black ash instead of blood, spooky mood instead of gore, no gambling and no custom chat. Answer the full maturity questionnaire. |
| 4 | Do players keep their own Roblox avatar, or do we put every Bearer in a Harbor Line coat? | **Own avatar.** Cheapest, most Roblox native, best for identity. A free optional coat can come later. |
| 5 | The reader premise: is the player the only reader of an unfinished serial (close to ORV's premise), or an ordinary passenger who finds out about the serial later? | **Keep the reader premise**, with our own serial, city and plot, and none of ORV's names or plot turns. It is the heart of the feeling, and the design already limits the IP risk. |

## The key calls

- **An original world, not a fan game.** Own title, city, serial, trials and Patrons. We keep the mechanics and the feeling, and use none of ORV's names, characters, scenarios, quotes or plot turns.
- **Story with a station hub, not an open world.** Stations are chapters, trials are short sealed runs, Pier Nine is the prototype hub.
- **Trial One: Next Stop.** A 4 minute last train survival. The gold window has a second page, and turning it costs 3 seconds on a running clock. That is the first choice and the whole design in one moment. 150 Marks, black ash, instant Retrace.
- **The reader edge is knowledge, never access.** Serial Pages and window fine print pay in time, Marks and choices. No exclusive content for ORV readers, no trivia, and a first timer can clear on the first try.
- **Cooperative from the first minute.** Up to 8 Bearers per car, server size 8, solo works. The Patron Call, Favor, Marks, titles and Record are yours alone.
- **No separate tutorial.** The opening ride, the window and Toll teach by play. Skipping is only for returning players, and the design protects new players with a forgiving trial and one hidden emergency flare.
- **No paid anything.** No passes, no products, no gacha, no ads. Marks are earned only.
- **The first slice:** the train, Trial One, the windows, six written Watchers, the Patron Call, the Kiosk and the hub door. About 11 to 16 sessions, first pass guess.
- **Own avatars, Mild target, all numbers first pass.** Every number in this document needs a playtest before it is treated as real.

