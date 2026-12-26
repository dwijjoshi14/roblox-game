# 06. Game theory and the market

## 1. Why scenario survival and roguelike runs keep players

Roblox's own retention framework is the most actionable starting point. D1 (day one) depends on the core loop, first time experience and performance. D7 depends on the progression system. D30 depends on end game content: quests, social and narrative. [(Roblox retention docs)](https://create.roblox.com/docs/production/analytics/retention)

Other Roblox guidance that matters:

- Players should hit fun **within the first five minutes**.
- Quests, achievements and dailies give fresh goals and "reduce boredom". Dailies are short, 24 hour tasks suited to one session. [(Quest design)](https://create.roblox.com/docs/production/game-design/introduction-to-quest-design)
- Season passes should unlock and reset missions daily, vary in type and difficulty, and rarely repeat. [(Season pass design)](https://create.roblox.com/docs/production/game-design/season-pass-design)
- Roblox warns that progression slows content consumption, so "don't gate the fun". [(Strategies)](https://create.roblox.com/docs/get-started/strategies)
- Engagement rewards include daily login streaks and time in session rewards. [(Engagement rewards)](https://create.roblox.com/docs/en-us/resources/feature-packages/engagement-rewards.md)

Roguelike and roguelite theory:

- **Run variance** exists "to prevent repetitive, boring gameplay and to shift focus away from memorization... toward player skill and mastery". **Meta progression** (the upgrades you keep after a run) answers near guaranteed failure and widens access. ([(FDG 2025 paper)](https://dl.acm.org/doi/full/10.1145/3723498.3723721))
- **Daily runs with a shared seed** (Spelunky) raise stakes; Dead Cells' designer notes one shot dailies are "easily abusable" and records the day's top score with unlimited attempts. [(Game Developer on daily runs)](https://www.gamedeveloper.com/design/the-24-hour-ticket-examining-daily-runs-)
- **Ascension style difficulty** (Slay the Spire) is the modern lineage for player chosen, escalating difficulty. [(Game Developer on accessibility)](https://www.gamedeveloper.com/design/how-modern-roguelikes-are-becoming-more-accessible)
- **Fast restart** matters: Rogue Legacy's GDC talk notes a player life averages about a minute and the menus were streamlined so retry is near instant. [(GDC 2014 slides)](https://media.gdcvault.com/GDC2014/Presentations/Lee_Teddy_Rogue_Legacy_Design.pdf)
- **Mastery curve:** a steep ramp forces constant build adaptation, and designers should watch win streaks so runs stay varied. [(Grid Sage Games)](https://www.gridsagegames.com/blog/2025/08/designing-for-mastery-in-roguelikes-w-roguelike-radio)
- A thesis warns heavy meta progression sustains motivation at once but can hide the player's own mastery. [(DiVA thesis)](https://his.diva-portal.org/smash/get/diva2:2072480/FULLTEXT01.pdf)

How this maps to ORV: a scenario is a run (short, restartable), coins and stigmas and the shop are meta progression, and the D7 and D30 growth comes from the sponsor collection and the shop, not from adding more scenarios alone.

## 2. Why collection and sponsor systems hook people

- **Random rewards and rarity** are the well studied hook. Variable ratio reinforcement is the mechanism researchers compare loot boxes to; rarer rewards trigger stronger arousal and a stronger urge to keep opening. [(MDPI)](https://www.mdpi.com/2077-0383/10/10/2103), [(Springer)](https://link.springer.com/article/10.1007/s10899-019-09913-5)
- **Collection as its own motive:** players "place a higher value on items they need to complete their collection rather than necessarily on high rated items", and burnout comes when new content slows. [(DiVA student thesis)](https://uu.diva-portal.org/smash/get/diva2:1665022/FULLTEXT01.pdf)
- **Characters as identity:** gacha players invest in complete collections and treat characters as "a conduit for self expression". [(New Media and Society)](https://journals.sagepub.com/doi/10.1177/14614448211067756)
- **Prestige:** cosmetic and status signalling are a real motive cluster: "personal and achievement goals, social and belonging needs, prestige seeking and status signaling, and the pursuit of novelty". [(Journal of Consumer Behaviour)](https://onlinelibrary.wiley.com/doi/10.1002/cb.2490)
- **Set completion** exploits the feeling of linear progress and is regulated in Japan (kompu gacha is banned). [(DiGRA)](https://dl.digra.org/index.php/dl/article/download/1327/1327/1324)
- **Audience approval as a hook is built into ORV itself:** the fiction runs two hierarchies, "who is strong enough to clear scenarios" and "who is interesting enough to earn sponsorship". "A tactically brilliant survivor who bores their constellation is in trouble." [(ChapterBrief)](https://www.chapterbrief.net/blog/omniscient-readers-viewpoint-review)

Gap: we found no primary study on "pick your class or faction or sponsor" screens specifically. The evidence is adjacent (identity, signalling, gacha character attachment).

## 3. ORV mechanics mapped to game systems

| ORV element | Canon detail | Game system |
|---|---|---|
| Scenarios | Graded F to S, 99 numbered main scenarios, plus sub, hidden and bounty scenarios | A ladder of stages or runs with declared conditions and rewards. Main line is the campaign, sub and hidden scenarios are daily and secret events |
| Coins | Currency of the Star Stream, from scenarios and viewer donations, spent on stats and the Dokkaebi Bag, can become probability | Soft currency with an escalating stat price curve (cost rises every 10 levels) and a conversion sink |
| Constellations | Observers who watch like a gameshow and can sponsor with aid and stigmas | Roster of patrons with hidden or coded names. A sponsor is a choice with perks and expectations |
| Stigmas | Sponsor granted abilities, unique, cannot be created by incarnations, level slowly | Class defining cooldown and limited use abilities |
| Probability | The ceiling on intervention; overreach causes a probability storm | A hard per run power budget. The single most game like ORV idea: it limits over leveling and creates build tension |
| Channel | Dokkaebi run channels streaming incarnations to constellations who donate | Server or shard identity with a broadcast UI layer. The audience is visible in session |
| Viewers | Dokkaebi rank depends on viewership and donations | Performance rewards: risky or dramatic play raises the viewer payout |
| Nebulae | Groups of constellations. Founding needs 5 constellation supporters, 2 members and 100,000 coins | Guild or faction, with a sponsor collection milestone and coin cost |
| Star Stream rank | Constellation grades: historical, narrative or fable, myth; 5 legendary stories make an incarnation a constellation | Leaderboard plus ascension: earn N legendary achievements and become a sponsor yourself (a strong D30 hook) |
| Sponsor contract | Accepting an offer is "a choice about future obligations as well as an immediate advantage" | A real trade off at run start. Free players compete on knowledge and skill, not just spending |

Sources: [(Scenario wiki)](https://omniscient-readers-viewpoint.fandom.com/wiki/Scenario), [(Coin wiki)](https://omniscient-readers-viewpoint.fandom.com/wiki/Coin), [(Incarnation wiki)](https://omniscient-readers-viewpoint.fandom.com/wiki/Incarnation), [(Constellation glossary)](https://canonfork.com/guides/omniscient-readers-viewpoint), [(Nebula wiki)](https://omniscient-readers-viewpoint.fandom.com/wiki/Nebula), [(Constellation notes)](https://orvcelestialarchives.wordpress.com/three-ways-to-survive-in-a-ruined-world/settings/constellations).

## 4. The Roblox market

Platform scale (from Roblox SEC filings):

- FY2024: 82.9M average daily users, 73.5B hours, about 1.0M daily payers, more than 21 experiences tried per month. [(10-K)](https://www.sec.gov/Archives/edgar/data/1315098/000131509825000033/rblx-20241231.htm)
- FY2025: 127M average daily users, 123.9B hours, about 1.8M daily payers, more than 24 experiences per month, average daily bookings per payer $10.36. Roblox notes payers are a small minority and free users are key. [(10-K)](https://www.sec.gov/Archives/edgar/data/1315098/000131509826000024/rblx-20251231.htm)
- Q3 2025: 151.5M daily users, new experiences in the top 100 up more than 50 percent year over year. [(Shareholder letter)](https://www.sec.gov/Archives/edgar/data/1315098/000131509825000326/ex991-q32025shareholderl.htm)

How Roblox games make money:

- Creators keep 70 percent of Robux spent. Developer products (repeatable: currency, boosts) generally monetise better than passes (one time: VIP, bundles, battle pass). [(Monetisation docs)](https://create.roblox.com/docs/get-started/monetization), [(Developer products)](https://create.roblox.com/docs/production/monetization/developer-products)
- Subscriptions pay 70 percent in month one and 100 percent from month two if priced in local currency. [(Subscriptions)](https://create.roblox.com/docs/en-us/production/monetization/subscriptions)
- Creator Rewards (June 2025): 5 Robux when an active spender spends 10 or more minutes in your experience that day. [(DevForum)](https://devforum.roblox.com/t/introducing-creator-rewards-earn-more-by-growing-the-community/3777628)

Top anime games (third party estimates, for scale only): Blox Fruits, The Strongest Battlegrounds, 99 Nights in the Forest, Jujutsu Shenanigans, Blue Lock: Rivals, Anime Defenders, Anime Adventures, Anime Vanguards, Anime Pixel Legends. None are ORV. None are scenario broadcast RPGs. Per game revenue is never disclosed by Roblox; any dollar figure online is an estimate.

### Paid random items (the gacha rules)

This matters if sponsors are ever bought with Robux.

- Odds disclosure has been required since July 2019, including indirect purchases. [(DevForum)](https://devforum.roblox.com/t/guidelines-around-users-paying-for-random-virtual-items/307189)
- Since August 2024 the `ArePaidRandomItemsRestricted` API blocks paid random items for UK users under 18; September 2024 extended this to Australia. [(DevForum UK)](https://devforum.roblox.com/t/update-on-paid-random-items-restriction-for-uk-users-under-18/3072183), [(DevForum AU)](https://devforum.roblox.com/t/update-on-paid-random-items-restriction-for-australian-users/3153602)
- May 2026 clarification: a paid random item is anything bought directly or indirectly with Robux that gives a random outcome. That includes capsule types (spin, egg, chest), enhancement types (chance upgrades), combination types (fuse two into a chance at better), and probability adjustment items (luck boosts, pity systems, rate ups). Bundling a random item into a paid pack makes the whole bundle a paid random item. All odds must be shown before purchase and must total exactly 100 percent. [(DevForum 2026)](https://devforum.roblox.com/t/clarifying-requirements-for-paid-random-items/4654622), [(Paid random items docs)](https://create.roblox.com/docs/production/monetization/paid-random-items)
- Community standards: every outcome must give some benefit. Free random rewards are exempt. [(Community standards)](https://about.roblox.com/community-standards)

Design consequence: if coins are earned only, coin bought random sponsors are not paid random items. Any paid luck boost or pity purchase is itself a paid random item.

## 5. Pitfalls of licensed and unlicensed anime games on Roblox

- Roblox's IP policy prohibits unauthorised IP. Repeat or egregious infringers can lose their account. [(IP guidelines)](https://create.roblox.com/docs/production/publishing/ip-guidelines)
- DMCA notices are handled expeditiously, with account warnings, and repeat infringers must be terminated. [(DMCA guidelines)](https://create.roblox.com/docs/en-us/production/publishing/dmca-guidelines)
- Rights holders can report content through Rights Manager without any Roblox presence. [(Rights Manager)](https://create.roblox.com/docs/production/publishing/rights-manager)
- The official route is the Licenses Catalog, launch partners Netflix, Lionsgate, Sega, Kodansha. Licences are for whole experiences, with the rights holder setting content rules and revenue share. [(Roblox newsroom)](https://corp.roblox.com/newsroom/2025/07/roblox-launches-new-licensing-platform-for-experiences)
- Documented takedowns: Shinobi Life 2 (Naruto, 2020), several anime games in December 2023 around the My Hero Academia official launch, Anime Rangers X in April 2025, the Pokémon games. [(GameWave)](https://gamewave.fr/roblox/roblox-shinobi-life-2-supprime-en-raison-d-une-atteinte-au-droit-d-auteur), [(Pocket Tactics)](https://www.pockettactics.com/anime-adventures/private), [(Roonby)](https://roonby.com/2025/04/25/anime-rangers-x-deleted-reason-why-all-you-need-to-know)
- Official licensed anime games now exist and take the same shelf: My Hero Academia Battlegrounds, ONE PIECE GRAND ARENA (Bandai Namco), One Piece: East Blue Brawls (Netflix), Black Clover and Gintama (WAKA Inc.). [(Bandai Namco One Piece)](https://www.roblox.com/games/18139069423/ONE-PIECE-GRAND-ARENA), [(BusinessWire)](https://www.businesswire.com/news/home/20260910200375/en/)
- The practical line: mechanics and genre words (scenario, sponsor, coin, stigma, probability) are generic. Character names, "Star Stream", "Dokkaebi", scenario numbering and specific constellation modifiers identify the franchise. The takedowns above came from names and likeness, not from mechanics.

## 6. What we could not verify

- Any per experience revenue. Roblox never publishes it.
- Official numeric D1, D7 or D30 benchmarks for Roblox RPGs. Roblox explains how to improve them, not what "good" is.
- Regional paid random item blocks beyond the UK and Australia from Roblox's own pages.
- The current ORV rights holder chain and whether any ORV Roblox licence exists.
- A primary study on sponsor or class choice screens.
