# The Ninth Lamp: Scenario One plan, part 2

Sections 4 to 7. Part 1 is [scenario-one.md](scenario-one.md).

## 4. Bearers, Watchers and Patrons (the system)

This section describes the whole system the game is built toward. The last column or sentence of each part says what is in the first slice.

### The Bearer (the player's incarnation)

A Bearer is a person walking the trials. In game terms a Bearer has:

- **A body.** The player's own Roblox avatar (see section 8).
- **Three stats**, first pass: **Body** (health and baton damage), **Nerve** (move speed and dodge), **Sense** (finding hidden things and Gift cooldown). Each starts at level 1. First pass cost to go from level L to L+1 is 25 x L Marks. That makes level 2 cost 25 and the step to level 10 cost 225. Cap at 10 for Chapter 1. **Stats and upgrades wait for after the first slice.** The slice shows the three numbers in the status window but has only the two Kiosk items.
- **Titles.** Earned from deeds, shown under the name in the hub and to Watchers. Example: Kept Every Seat. Titles can make certain Watchers notice you. One title in the slice.
- **One Gift** from one Patron, or no Patron. A Gift is an active ability with one use per trial in the slice.
- **Marks** in a purse, and a **Record** of trials and serial Pages.

### Watchers: the audience

Watchers are the audience. They appear under a **Veil**, a title that hides their real name. In the first slice there are six Watchers. They are written characters with fixed lines, not AI.

| Watcher (Veil) | Likes | Offers Patronage? |
| --- | --- | --- |
| The Lamplighter of the Ninth Pier | Keeping others on their feet, staying close | Yes |
| The Tallyman of the Lower Ledger | Clean kills, not wasting anything, counting every Mark | Yes |
| The Gilded Moth | Bold play, finishing a wave in the open, being seen | Yes |
| The Bell Under the Water | Clever, quiet play and reading the fine print | No, audience only for now |
| The Hound at the Gate | Courage under pressure | No, audience only for now |
| The Girl Who Counts Stairs | Small kind acts and saves | No, audience only for now |

How they behave:

- **They watch.** A viewer count sits top right. A short feed of Watcher lines sits on the left. Lines fire on events: the window opens, first blood, a Bearer below 30 health, a save, a Page found, a wave cleared, a fall.
- **They react.** Each Watcher has a taste and a set of lines that match it. Lines are short, in character, and never tell a player what to do next.
- **They pay in Marks for interesting play.** A **tip** is 5 to 15 Marks. Each Watcher can tip at most 3 times per trial and has a 30 second gap between tips. First pass expectation: 25 to 50 Marks in tips for a normal solo clear, more for bold or kind play. A tip shows as a small gold toast: Watcher name, reason, amount. This is the audience approval hook from the research ([06-market.md](../orv/06-market.md), section 2; [07-wishlist.md](../orv/07-wishlist.md), section 4).
- **They do not control the player.** No Watcher can move, damage or save a Bearer in the slice. No AI chat. No custom free chat: fixed lines only, which keeps moderation simple.

### The Patron Call

At Pier Nine, after Trial One, one gold window opens: the **Patron Call**. Three Watchers offer Patronage. The player may choose one or decline. Each card shows the Veil name, one line of reputation, the Gift, the Term (what pleases and angers the Patron) and a **Debt** field that reads "???" until accepted. That is the ORV "negotiate with ???" idea and the fan wish for a sponsor choice with a cost ([01-story.md](../orv/01-story.md), section 2; [07-wishlist.md](../orv/07-wishlist.md), section 1).

| Patron | Gift (one use per trial) | Term (visible) | Debt (hidden until accepted) |
| --- | --- | --- | --- |
| The Lamplighter of the Ninth Pier | **Lamp**: place a lamp for 20 seconds. Silt within 12 studs slow by half and take 50 percent more damage from all Bearers. | "Keep the others on their feet. A lamp needs a wick." Likes: staying near others, drawing Silt off a Bearer. Dislikes: running ahead alone. | **Wick**: your maximum health is 85 instead of 100. |
| The Tallyman of the Lower Ledger | **Bottom Line**: for 15 seconds, every Silt killed by any Bearer pays you 5 Marks, and you see Silt health numbers. | "Count everything. Waste nothing. I always take my cut." Likes: clean kills, no damage taken in a wave. Dislikes: wasting flares. | **The Cut**: Watcher tips paid to you are 25 percent lower. |
| The Gilded Moth | **Encore**: for 10 seconds, baton swings are 50 percent faster and each kill during it pays you 5 Marks. | "Do it where everyone can see. I like a bright stage." Likes: open play, finishing a wave in front of the audience. Dislikes: hiding. | **Spotlight**: Silt prefer you as a target and pick you out from 1.5 times farther away. |
| No Patron | None. | "A free seat." | None. The player gets **30 Marks** now and keeps full tips. |

Design rule for hidden costs: every Debt is hinted by the Term (a lamp needs a wick, a tallyman takes a cut, a spotlight singles you out) and becomes visible on the status window after the first trial with that Patron. A Debt is never random and never takes away marks already banked. One Patron at a time. Changing Patron is a later feature with a cost, not in the slice.

**Favor.** Each Patron has a Favor score from 0 to 100. First pass: starts at 40. Liked actions give +5, disliked actions give minus 5, capped at +15 and minus 15 per trial. At the end of a trial: Favor 60 or more pays **+20 Marks** from the Patron; Favor 20 or less sends a warning line only. Favor is saved and carried. Higher Favor unlocking stronger Gifts is designed for Chapter 2.

### Marks and the Kiosk

Marks are the only currency. Sources: trial purses, Watcher tips, the team bonus, the Patron Favor bonus, and the 30 Marks for declining a Patron. Sinks: the Kiosk at Pier Nine and, later, stat upgrades. First pass Kiosk stock for the slice:

| Item | Price | Effect |
| --- | --- | --- |
| Tin Bandage | 20 Marks | Carried once per trial. Use to restore 30 health. |
| Iron Baton | 60 Marks | Permanent. +5 baton damage. |

First pass economy check: one clear with a Patron pays about 150 purse, 25 team bonus, 25 to 50 tips, 0 to 20 Favor bonus, minus a Kiosk item. That is 3 to 5 clears to feel the first upgrade. Numbers are first pass and need a playtest. No item, Mark or stat is ever sold for Robux (section 8).

### What other players are in this system

| Role | Who plays it | In the first slice? |
| --- | --- | --- |
| **Bearer** | Every player. Other players in the same server share the trial car. | Yes, up to 8 per car. |
| **Fallen spectator** | A Bearer who fell in the current trial. Watches the surviving car, has one cheer button. | Yes, limited. |
| **Watcher audience** | Written characters played by the server. | Yes, 6 Watchers. |
| **Player Watcher or Patron** | A later role: an experienced player opens a Veil, watches new Bearers and tips them with earned Marks. | No. Post launch. |

On the later player Watcher role: the research says fans keep asking to play as a constellation who sponsors incarnations ([07-wishlist.md](../orv/07-wishlist.md), section 1), and the Star Stream rank idea suggests an ascension hook where a strong incarnation becomes a sponsor ([06-market.md](../orv/06-market.md), section 3). It is a strong long term hook, and it is not needed to prove the game. Guardrails when it comes: tips come only from earned Marks, a weekly tip budget, no control over a Bearer's body or trial, no paid power, no random rewards, and reporting for bad Patrons.

### Weight (the probability analogue)

Designed, not in the first slice. Every strong Gift or direct Patron help adds **Weight** to a trial, with a first pass cap of 3. If a Bearer pushes past the cap, the trial **Rebounds**: an extra Silt wave or a short blackout. The cap makes power a question of timing and restraint, which the research named as the single most game like ORV idea ([06-market.md](../orv/06-market.md), section 3) and one of the five strongest hooks ([07-wishlist.md](../orv/07-wishlist.md), section 4). Trial One's one use Gifts do not need Weight yet. Add it when a second Gift or Patron aid arrives in Chapter 2.

## 5. Tutorial or no tutorial

**Recommendation: no separate tutorial.** Use a short opening that teaches through the first trial. A tutorial that explains the world, the Watchers and the rules would break the ORV feeling. In ORV the system window is a shock, not a lesson, and the story is about a reader learning to read what is in front of him ([02-themes.md](../orv/02-themes.md), section 1). It would also delay the fun past the first minute, against Roblox's own guidance ([06-market.md](../orv/06-market.md), section 1). Let the window, the room and Toll do the teaching.

**What the player must know by the end of Trial One**

| Skill | How it is taught |
| --- | --- |
| Move and look | Normal Roblox controls. A single control line shows on the screen only until the player has moved. |
| Take and swing the baton | Baton glows in the seat holder. One prompt when the first Silt stands up: "Swing." |
| Read a window and turn its page | The gold window has a visible page arrow that pulses once. Toll says "read it all." Page 2 changes the trial. |
| Know the goal, clock and cost | All on page 1 of the window, in plain words. |
| Know health and falling | Health bar in the corner. The first hit flashes the bar and a short line: "Eight more and you fall." |
| Read a window again | A "Read again" button sits next to the clock. |
| Use Marks and the Kiosk | One toast when the trial clears: "150 Marks. You can spend them at the Kiosk." The hub has one sign with an arrow. |
| Know the Patron Call is yours | The Patron Call screen says "Yours alone. Others do not vote for you." |

**What stays a mystery in the first slice:** what the Signal is; who the Watchers are and why they pay; where the other passengers went; who wrote *The Long Night of Brinewick*; what a Patron's Debt is before you accept it; what falling really costs in the long run; what is behind the Chapter Two door.

**How a new player is protected if they skip.** Only a player who has already cleared Trial One can skip the opening ride. When they skip, the car starts with a one page controls card in the corner (move, swing, flare, read again). The protections are in the design, not in the tutorial:

- Trial One is forgiving. 100 health, slow Silt, a 0.6 second wind up and 3 hits to kill each Silt. A player can back away down the aisle.
- **Emergency flare.** In a player's first ever trial, if health drops below 25 for the first time, a free flare fires on its own, once. The toast reads "The car protects its own." It never fires again after that first trial.
- **No lost progress on a fall.** Banked Marks stay. The Record keeps what you found. Retry is one button.
- **Nothing needed from the tutorial is needed to win.** Page 2 and the serial Page are advantages, not keys. The Kiosk sign points to the Kiosk.
- **No trivia.** Nothing asks about ORV.

## 6. Structure: story, not open world

**Recommendation: a story game with a small hub between chapters. Not an open world.** Stations are chapters. Each trial is a short, sealed scene. Between chapters the player stands on a small station platform, spends Marks, reads the Record, chooses a Patron and boards the next train.

Why:

- **The pull is the story.** ORV fans say it directly: the drama matters more than the mechanics, and a gacha style game would betray it. "ORV thrives on drama, not the actual mechanics of the world." ([04-games.md](../orv/04-games.md), section 4; [07-wishlist.md](../orv/07-wishlist.md), section 1)
- **The early route is already stations.** A carriage, a bridge, a river, Oksu, Geumho, Chungmuro. The book's own shape is a line with stops, not a map to wander ([05-visuals.md](../orv/05-visuals.md), section 4).
- **Small scope, fast loop.** A sealed trial can restart in seconds, which matters for a replay loop ([06-market.md](../orv/06-market.md), section 1). An open city needs a full map, traffic, interiors and a reason to walk around. None of that is in the first slice.
- **First five minutes.** The player starts in the story, not in a menu or a field.

**How the two could combine later.** Pier Nine is the prototype hub: a platform, one closed shop (the Kiosk), a trial board and a door. Later stations can be the same shape at a larger scale: a platform hub, 2 to 4 trials around it, and a corridor or street strip that opens for one side scene. If a free roam area ever arrives, it comes after Chapter 3 exists, and it is a reward for the story, not a replacement for it.

**In the first slice there are three spaces, all in one place:** the train car (opening and Trial One), a short tunnel strip for the opening camera, and the Pier Nine platform (hub). No city.

## 7. Multiplayer

**Recommendation: cooperative from the first minute in the train car. One to 8 Bearers per car. Server size 8.** Solo play works in the same system with no special mode. The car is the social core: in ORV the story starts with a carriage of strangers, and the audience is the point. Roblox's own winners are social loops ([04-games.md](../orv/04-games.md), section 3). Eight is small enough to fill, light enough for phones and big enough for a real team.

**Server size.** Set the place to 8 players, our choice, not a Roblox limit (Roblox allows up to 200 per server; see section 8). One server is one car group. There is no separate lobby place.

**How the car fills.** When the first player sits, a 45 second seat countdown starts. The gold window shows "3 of 8 seated." After 10 seconds any seated player can press **Start now**, which gives a 5 second warning to everyone. Late joiners during the wait take an empty seat. If a server has one player and they do not want to wait, Start now is there.

**What happens when the count changes during a trial:**

| Change | Result |
| --- | --- |
| A player joins during the trial | They enter as a late Bearer through the next wave (up to 8 Bearers). They get a baton and count for the team bonus only if they never fall. |
| A player leaves during the trial | Their seat empties and their Bearer is removed. They are not counted as fallen. The next wave scales down. The team bonus can still be earned. |
| A player falls | They become a spectator. They lose the purse and the team bonus. The rest of the car plays on. |
| Every Bearer in the car falls | The trial fails for the car. Everyone gets the failed window and Retraces. |
| A player joins while others are in the hub | They spawn at Pier Nine. If the server is mid trial, the hub is quiet until the car returns. |
| A player wants to replay | From the trial board at Pier Nine, they board a fresh car. Other players may join the same car or stay in the hub. |

**What stays single player:** the Patron Call and the Patron choice; Favor and the hidden Debt; Marks, Kiosk buys and titles; serial Pages and the Record; the window reading moment (it is on your own screen); and the story reveals about who wrote the serial. The Patron Call window says so. No one can vote for you or spend your Marks.

**The fallback.** If cooperative sync pushes the first playable too far, ship the slice with 1 player per car and add seats before any other feature. Every system is designed to work with one Bearer from the start, so this changes timing, not the design.


The plan continues in [part 3](scenario-one-part3.md): sections 8 to 10 and the key calls.
