# Research playbook part 3: the market, player needs and discovery

Part of [research-playbook.md](research-playbook.md). Section 4.

## 4. The Roblox market and player needs today

### 4.1 Scale

- Q3 2026: 138 million daily active users, down 9 percent year over year, and about 34 billion
  hours engaged, down 15 percent. Source:
  https://www.sec.gov/Archives/edgar/data/1315098/000162828026068235/ex991-q32026earningsshar.htm
- Full year 2026 framing: over 130 million daily active users and over 90 billion hours. Source:
  https://about.roblox.com/newsroom/2026/12/the-2026-roblox-replay-what-players-searched-wore-and-watched-and-what-comes-next

### 4.2 What works

- Top games of 2026 by playtime: Brookhaven RP, Steal An Egg, 99 Nights in the Forest, Blox
  Fruits, Adopt Me! Fastest growing genres by playtime: action, shooter and RPG. Source: Roblox
  Replay 2026 (link above).
- Roblox says one time-on-device threshold cannot judge a good game. Five minutes can be a bounce
  in a deep game and a peak in a casual one. Source: https://devforum.roblox.com/t/how-we-are-improving-home-this-year/4502571/100
- Third-party median session length by genre (2,998 games): RPG 16.6 min, Roleplay 10.8,
  Simulation 10.2, Action 9.9, Shooter 9.0, Survival 8.9, Party/Casual 7.8, Obby and Platformer
  7.1. Source: https://bloxtest.com/guides/session. **UNCERTAIN** as a ranking input.
- Age checked groups are now structural: Roblox Kids (5 to 8), Roblox Select (9 to 15), Roblox
  16+ with Trusted Friends, and 18+ for restricted content. A game reaches wider catalog only by
  passing the content rating and evaluation path. Sources:
  https://en.help.roblox.com/hc/en-us/articles/39143693116052-Understanding-Age-Checks-on-Roblox and
  https://create.roblox.com/docs/production/publishing/kids-and-select

### 4.3 Discovery: how the algorithm ranks games

Two stages: retrieval and ranking. Home uses Recommended For You (RFY).

- Retrieval pulls candidate games using engagement, retention and monetization signals from any
  source.
- Ranking orders them per player. Roblox does **not** count engagement from players who came from
  ads, curation, friends, search or social media. Only organic RFY joiners count.
- Source: https://create.roblox.com/docs/discovery

Published RFY signals after the June 2026 update (source: Discovery docs and
https://create.roblox.com/docs/discovery-faq):

| Priority | Signal | Window |
| --- | --- | --- |
| Most important | Play through rate (PTR) | - |
| Most important | First play bounce rate (negative signal) | under 60 s and 61 to 180 s |
| Most important | Play days per user | Day 1, Day 2 to 7, Day 8 to 28 |
| Most important | Playtime per user (capped at 60 min per user per game per day) | Day 1, 2 to 7, 8 to 28 |
| Important | Intentional co-play days per user | Day 1, 2 to 7, 8 to 28 |
| Important | Qualified play sessions per user | Day 1, 2 to 7, 8 to 28 |
| Important | Spend days per user | Day 1, 2 to 7, 8 to 28 |
| Important | Robux spent per user | Day 1, 2 to 7, 8 to 28 |

Key facts:

- 15 June 2026: RFY moved from a 7 day view to a 28 day view (D1, D2 to 7, D8 to 28). qPTR was
  removed. PTR and first play bounce rate were added. Source:
  https://devforum.roblox.com/t/recommended-for-you-algorithm-improvements-that-better-value-long-term-retention/4684575
  and https://about.roblox.com/newsroom/2026/06/optimizing-discovery-great-games-reach-millions-players-roblox
- Home rollout completed 20 August 2026. Games strong in both retention and monetization do best.
  Source: https://devforum.roblox.com/t/boost-your-discovery-by-building-games-people-want-to-play/4779042
- Signals are per user averages, not totals, so small games are not penalized. Source:
  https://devforum.roblox.com/t/boost-your-discovery-with-the-improved-recommended-for-you-algorithm-and-analytics-for-creators/3587441
- 12 October 2026: impressions and clicks from Home, Search and Charts moved to a new measurement
  pipeline. Expect higher impressions and a small PTR drop. Ranking did not change. Source:
  https://devforum.roblox.com/t/improved-discovery-measurement-in-creator-analytics/4930122
- Creator docs advice: bring D1 retention and session time, and payer conversion and ARPPU, to or
  above your similar-game benchmark. Home is usually where most players find games. Sources:
  https://create.roblox.com/docs/production/analytics/acquisition and
  https://create.roblox.com/docs/production/analytics
- Quality filters: near-duplicate thumbnails, titles, descriptions or place files lose
  recommendation priority. Implied Robux giveaways and content that does not match its metadata
  lose distribution. Source: https://devforum.roblox.com/t/improving-user-experience-by-reducing-exposure-of-low-quality-content/3299107
- Search ranking is different: query match first, then popularity, trends, your activity, spend
  history, language and region. Source:
  https://en.help.roblox.com/hc/en-us/articles/21416941036564-Recommendations-and-Ranking-on-Roblox
- Like ratio is **not** in the published RFY signal list. A DevForum thread says the old Learn and
  Explore sort needed a like ratio above 50 percent and 15 concurrent users. Treat that as
  historical and **UNCERTAIN**.
