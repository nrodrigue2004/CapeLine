# Scout tools for the marketing plan (proposal, 2026-11-26)

nate asked: "We can also try using RScout for our marketing plan." This note checks what that tool is and where it fits. It does not change the Paid Ads Playbook; it only proposes additions.

## What "RScout" turned out to be
No Roblox tool called exactly "RScout" could be found (web searches 2026-11-26; the only "rscout" hits are unrelated: a robotics team repo, a car dash cam, a Wikimedia user). The closest matches, and most likely what nate meant:

| Tool | What it does | Price | Notes |
|---|---|---|---|
| **BloxScout** (bloxscout.net) | Live CCU, visits, likes, favorites, 24h growth, estimated revenue; Discover chart rank changes; compare games; watchlists and alerts; creator pages; public API | Free (with ads: 100 watchlist, 50 alerts, 30-day history, compare 4). Pro $10/month, 7-day trial (1 year history, compare 8, export) | Third party, new (Sept 2026), data from Roblox's public APIs every ~10 min. Most likely "RScout". |
| BloxScout MCP (npm `bloxscout`, GitHub ivankuria/bloxscout) | CLI and MCP server: trend search by genre, scheduled snapshots, competitor compare, revenue calculators | Free, open source | 2 GitHub stars; unclear if linked to the site. Could let Claude pull trend data directly. |
| RoLearn (rolearn.dev) | Genre momentum and opportunity scores, CCU forecasts, clone detection, concept validation, connects to your own game via Open Cloud | Free tier (1 game, 7-day history). Creator $10-20/month (page unclear) | The only one that scores a game idea before building it. |
| Rotrends (Super Biz) | Daily trending lists, 100k+ games, history, estimated revenue | Core free, Pro price not listed | Around since Feb 2025. |
| UGC Insight (The Gang) | Top 100 monitor, genre views, compare, chart ranking insights | Free | Only games in the top 5,000. |
| RoScouts (X account @RoScouts) | Unknown; page could not be read | ? | Worth asking nate if this is the one. |

None of them do influencer or ad outreach. They are all trend and competitor trackers.

## Where it fits in our plan
Budget fit: the free tiers cover a solo studio; BloxScout Pro at $10/month is the most to pay, and only once a game is live. All fine for the $500-3,000/month goal.

1. **Before a game launches (pick genre, timing, look).** Watch 5-10 competitors per game in BloxScout (free watchlist), for example top superhero and anime RPGs for Capeline, top tower defense/wave games for Mossbell Stand. Note their CCU peaks by day and time to pick the quiet-launch day and the ad start day. Use RoLearn's free genre score as a second opinion before a new game goes into the lineup.
2. **Thumbnails and icons (Playbook step 3).** Look at what the top games in our genre on the Discover charts use, then make ours look better and different (nate's "no Roblox slop" rule still applies; never copy).
3. **During the quiet launch and ads (Playbook steps 4-5).** Add our own live game to the watchlist with an alert on CCU and Discover rank. A rank jump after an ad day shows whether ads are lifting organic reach. Ads Manager and FunnelKit stay the source of truth; scout numbers are estimates.
4. **Update timing.** Track when competitors push updates (CCU spikes) so our updates do not land on the same weekend as a big rival's.
5. **Weekly 10-minute check** per live game, next to the ~3 TikTok/Shorts clips a week: rank, competitor moves, one note in the campaign log.

## What it is not good for
- Estimated revenue is a guess; do not plan money on it.
- Does not replace Ads Manager (CTR, cost per play) or FunnelKit (whether players stay).
- No influencer finding. If nate wants creator outreach, that is a separate tool to look at.

## Proposed next step
Start on BloxScout Free now (no money), set up watchlists for Mossbell Stand's and Capeline's genres, and upgrade to Pro ($10/month) only when the first game goes live. Needs nate to sign up himself (account is his).

Sources: devforum.roblox.com/t/bloxscout-live-analytics-and-tracking-for-games-and-creators/4856966 ; mcpmarket.com/server/bloxscout ; rolearn.dev/pricing ; devforum.roblox.com/t/rotrends-analyze-trends-keywords-and-game-stats/3471292 ; devforum.roblox.com/t/ugc-insight-the-ultimate-analytics-tools-for-roblox-devs/3589650
