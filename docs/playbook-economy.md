# Research playbook part 4: concrete numbers with sources

Part of [research-playbook.md](research-playbook.md). Section 5.

## 5. Concrete numbers with sources

### 5.1 Retention and session benchmarks

Roblox publishes **no** absolute retention target. Its docs say to compare against the similar
game benchmark in Creator Analytics, which is not public. Source:
https://create.roblox.com/docs/production/analytics/retention and
https://create.roblox.com/docs/cloud/guides/analytics/benchmarks

The numbers below are third party: GameAnalytics 2026 Roblox Benchmark Report. Sample: 538 titles
that passed 1 million monthly active users between August 2025 and July 2026, 4.76 billion
sessions. These are already successful games, so they are a high bar. Source:
http://www.gameanalytics.com/reports/2026-roblox-report and
http://www.gameanalytics.com/benchmarks-hub

| Metric | P25 | P50 (median) | P75 | P90 | P95 | P99 |
| --- | --- | --- | --- | --- | --- | --- |
| D1 retention | 8.4% | **10.3%** | 12.9% | 15.9% | 18.0% | 22.2% |
| D7 retention | 1.0% | **1.6%** | 2.5% | 3.9% | 5.3% | 9.1% |
| D30 retention | 0.3% | **0.5%** | 0.9% | 2.0% | 3.0% | 4.7% |
| Session length | 7.3 min | **9.8 min** | 12.0 | 14.7 | 16.6 | 21.1 |
| Sessions per day | 1.34 | **1.56** | 2.07 | 3.22 | 4.06 | 8.30 |
| ARPPU (USD) | - | **$0.70** | $1.25 | $2.33 | $4.80 | about $55 |

Notes:

- The 2025 report showed lower medians (D1 4.31%, D7 0.41%) because it included smaller games.
  Source: http://www.gameanalytics.com/reports/2025-roblox-report
- Claims like "good D1 is 30 to 40 percent" sit above the P99 of 1M+ MAU games. **UNCERTAIN**.
  Source: https://earnaldo.com/blog/roblox-day-1-day-7-retention
- Qualified play session: Roblox defines it only in words. It is a meaningful play session that
  filters out accidental clicks and quick bounces. No numeric threshold is published. QPS is the
  average number of qualified play sessions per user. Source: https://create.roblox.com/docs/discovery

### 5.2 DevEx rates and cash out

| Rate | Value | Since |
| --- | --- | --- |
| Standard | **$0.0038 per Earned Robux** ($114 per 30,000 Robux, the minimum cash out) | 5 September 2025 (raised from $0.0035, +8.5%) |
| US 18+ rate | **$0.0054 per Robux** (+42%) for eligible spend by age checked 18+ US players in eligible games | 8 June 2026 |

Sources: https://create.roblox.com/docs/production/monetization/developer-exchange,
https://devforum.roblox.com/t/increasing-devex-creators-will-now-earn-85-more/3920159,
https://devforum.roblox.com/t/introducing-the-us-18-devex-rate-earn-42-more-on-spend-from-18-us-players/4607091,
https://create.roblox.com/docs/production/monetization/18-plus-devex-rate

There was no 2026 increase to the standard rate. It is still $0.0038 in December 2026.

### 5.3 Robux pricing and the money path

- Robux packs (US, from trackers that read Roblox's public price list): $2.99 for 270, $4.99 for
  500, $9.99 for 1,000, $14.99 for 1,500, $19.99 for 2,000, $34.99 for 3,625, $49.99 for 5,250,
  $99.99 for 11,000, $199.99 for 24,000. Web is about 1 cent per Robux. In app, $9.99 buys only
  800 Robux (about 1.25 cents per Robux). Roblox's own Help Center says web, PC and gift cards get
  up to 25 percent more Robux than in app. Sources: https://bloxtoolbox.com/pages/tools/robux-bundle-value.html,
  https://en.help.roblox.com/hc/en-us/articles/203313200-How-to-Get-Robux. **UNCERTAIN** because the
  pack table is third party.
- Revenue split: game passes, developer products and in-game items pay the creator **70 percent**.
  Roblox takes a 30 percent marketplace fee. Source: https://create.roblox.com/docs/get-started/monetization
- Subscriptions: 70 percent of earnings. Local currency subscriptions pay 70 percent in month 1
  and 100 percent from month 2. Source: https://create.roblox.com/docs/production/monetization/subscriptions
- Simple money path: a player pays about 1 cent per Robux. You receive 70 percent of the sale.
  You cash out at $0.0038. So you net about $0.00266 per 1 cent of player spend, about 27 percent
  of gross consumer spend, before the US 18+ rate.
- Managed pricing changes the price per user for regional pricing and optimization. Never hardcode
  Robux prices in your shop UI. Read live prices with `GetProductInfoAsync`.

### 5.4 What game passes and developer products earn

- Game pass: one-time permanent perk. Grant only after a server side ownership check
  (`GetPassOwnershipAsync`). Re-check after purchase.
- Developer product: repeatable purchase. Grant only inside a single `MarketplaceService.ProcessReceipt`
  handler. Return `PurchaseGranted` only after the grant is saved. Be idempotent by `PurchaseId`.
- Pass free trials went live 2 December 2026. Grant permanent items only when `Owned` is true.
- Contextual offers (revive on death, boost when stuck) beat static menus. Source:
  https://create.roblox.com/docs/production/monetization
- Premium Payouts were retired on 24 July 2025 and replaced by **Creator Rewards**. Source:
  https://create.roblox.com/docs/creator-rewards
- Creator Rewards, Daily Engagement: 5 Robux per day for an active spender (spent $9.99 or more on
  Roblox in the last 60 days) who plays your game 10 minutes or more that day, if your game is one
  of the first three they open that day. Paid after a 60 day hold.
- Creator Rewards, Audience Expansion: 35 percent of a new or reactivated player's first $100 of
  platform spend within 60 days, when attributed by direct link or name search and at least 10
  minutes played. The 100 daily user and ID verification conditions come from third parties.
  **UNCERTAIN**. Sources: https://create.roblox.com/docs/creator-rewards,
  https://devforum.roblox.com/t/introducing-creator-rewards-earn-more-by-growing-the-community/3777628
- Roblox Plus: launched 30 April 2026, $4.99 per month. Subscribers get 10 percent off, 20 percent
  from month 3. Roblox pays the discount, so creators still get 70 Robux on a 100 Robux item. That
  is an effective 78 to 88 percent share. Creators earn up to 750 Robux per Plus sign up from their
  game. Sources: https://about.roblox.com/newsroom/2026/04/introducing-roblox-plus-subscription,
  https://create.roblox.com/docs/production/monetization/roblox-plus
- No per-minute payout rate exists any more. The old engagement based payout formula was never
  published.

### 5.5 Thumbnails, icons and titles: what moves click rate

- Thumbnail personalization: keep 2 or more active thumbnails (up to 5). Roblox reallocates
  impressions hourly by qualified play-through rate per user group. Roblox reported **+8.5 percent
  average qPTR, some games +50 percent** at launch. By February 2025 staff cited **+12 percent
  average, up to +56 percent**. Sources: https://create.roblox.com/docs/production/publishing/thumbnails,
  https://devforum.roblox.com/t/live-now-personalize-your-thumbnails-to-attract-more-users/3257233,
  https://devforum.roblox.com/t/5-tips-from-roblox-staff-to-get-the-most-out-of-thumbnail-personalization/3471689
- Staff tips: wait at least 7 days before restarting a test, keep several thumbnails active, show
  real gameplay or new content, avoid clickbait, use **16:9 at 1920x1080**, keep the theme
  consistent, and keep text away from the bottom edge because player count metadata covers it.
- The 16:9 thumbnail experiment gave **+7.2 percent unique plays from recommendations**. Using the
  default thumbnail lowers conversion. Source:
  https://devforum.roblox.com/t/169-experience-thumbnails-are-coming-to-home-in-april-%E2%80%93-update-yours-now/2875237
- Thumbnail file: 16:9, ideally 1920x1080, under 3 MB for Home. Source:
  https://create.roblox.com/docs/production/publishing/thumbnails
- Icon: square, at least 512x512, and it is checked at 150x150, so it must read tiny. It must
  express the theme, tone and genre and match what players see. Source:
  https://create.roblox.com/docs/production/publishing/experience-icons
- Titles and metadata: duplicate or misleading titles, thumbnails or descriptions reduce
  recommendation priority, search visibility and can remove a game from Home and Charts. Source:
  https://devforum.roblox.com/t/improving-user-experience-by-reducing-exposure-of-low-quality-content/3299107
- There is **no official good PTR number**. PTR depends on where the impression appeared. A
  community post calls about 13 percent strong. **UNCERTAIN**. Source:
  https://devforum.roblox.com/t/qualified-play-through-rate/3408353

### 5.6 2026 platform facts that affect a new game

- Publishing to 16+ needs an age check, an account at least 2 days old and in good standing, and
  since October 2026 a single confirmation question instead of a 30 question maturity form. To
  reach all ages (Kids and Select) you also need ID verification or facial age estimation, 2FA,
  an active Plus or Premium plan (or a refundable 1,000 Robux fee), and an evaluation. The
  reach condition is 100 Highly Engaged Players. Sources:
  https://devforum.roblox.com/t/new-publishing-requirements-evaluation-process-for-games/4573166,
  https://create.roblox.com/docs/production/publishing/publish-games-and-places,
  https://devforum.roblox.com/t/a-simpler-path-to-publish-plus-invite-early-testers/4930524
- Age checks use facial age estimation or government ID (13+). 16+ experiences are labelled
  "Content May Vary". Roblox Kids and Select went global on 16 June 2026. Source:
  https://about.roblox.com/newsroom/2026/06/age-based-roblox-kids-and-select-accounts-now-globally-available
- Discovery surfaces beyond Home: **Moments**, a short form gameplay video feed where viewers tap
  to play. US wide since September 2026, age checked 16+. Sources:
  https://about.roblox.com/newsroom/2026/07/moments-new-homepage-unlocks-gaming-for-all,
  https://about.roblox.com/newsroom/2026/09/rdc-2026-the-world-needs-more-play
- There is no product called "Roblox Shorts". The video feed is Moments.
- Analytics expose RFY signals as metrics and API (`RFYPlayThroughRate`, `RFYDuration0To60`,
  `RFYD2To7PlayDays`, `RFYD8To28Playtime`, co-play, spend). Source:
  https://create.roblox.com/docs/cloud/guides/analytics/metrics
- Early testers: invite up to 10 age checked friends from the publish flow (October 2026).
- Pre-roll video ads were announced at RDC 2026: skippable, mobile first, revenue shared.
  **UNCERTAIN** until live. Source: https://devforum.roblox.com/t/rdc26-what-we-announced/4865880
