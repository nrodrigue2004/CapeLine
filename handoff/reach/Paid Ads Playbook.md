# Paid Ads Playbook (every game)

nate's rule, 2026-11-17: every paid push follows this playbook. Each game's Launch Checklist has a short "Marketing: paid ads" section that points here and names that game's own funnel steps. Planning only: no Robux is spent and nothing is published without nate's OK on that campaign.

## The rule (nate's five steps)
1. **Split the budget over days.** Example: a 10,000 Robux budget runs as about 1,400 to 2,000 Robux a day for 5 to 7 days, never all in one day. Steady spend lets the system judge the game fairly.
2. **Target broadly at first.** All players, all regions, all devices. Let the system find who likes the game before narrowing anything.
3. **Test 2 to 3 thumbnails or icons** in the same campaign and compare click-through rate (CTR).
4. **Check the stats on day 1 and day 2.** Aim for a CTR of 2.5% or higher, and check that players actually stay.
5. **Pause when players join and leave within seconds.** Stop the campaign, fix core bugs, the opening or the gameplay, then run ads again.

## How it maps onto Roblox Ads Manager (checked 2026-11-17 against create.roblox.com/docs/production/promotion/ads-manager; re-check before each campaign)
- **Pay with Robux as ad credits.** The conversion cannot be undone, so convert only the campaign's budget. The payment method cannot change after the campaign is published.
- **Budget:** set a **daily** budget (step 1), not a lifetime one. Roblox states no official minimum. One third-party guide (rowatcher.com, June 2026) claims about 5,000 Robux a day is needed to compete; treat that as unverified and start with nate's 1,400 to 2,000 a day.
- **Objective and audience (step 2):** objective **Plays**, audience **All Players**, Advanced Targeting (location, age, gender, genre, device) left open. Narrow only after a full campaign shows a clear winner (for example phones convert far better), one change per campaign.
- **Bidding:** automated only; there is no bid to set.
- **Thumbnails (step 3):** a campaign holds up to 10 thumbnails, shown evenly, at 16:9. Upload 2 or 3, read the per-thumbnail breakdown, and turn off the loser after day 2. Allow 48 hours for thumbnail moderation and 24 hours for campaign review, so submit 3 days before the start date.
- **What it reports:** amount spent, impressions, clicks (so CTR = clicks / impressions), plays, playtime and cost per play (CPP). Impressions and clicks are live; plays can lag up to 48 hours.
- **CTR target:** 2.5% is nate's goal from the advice. Roblox publishes no benchmark and the same third-party guide assumes 1 to 2% is typical, so read 2.5% as "good", 1.5 to 2.5% as "keep testing thumbnails", and under 1.5% after day 2 as "the thumbnail or icon is the problem".

## Tie-in to FunnelKit (whether players stay)
Ads Manager says whether people click. FunnelKit says whether they stay. Custom analytics show on the Creator Dashboard about 24 hours late, so the day 1 check reads ad stats only, and the day 2 check reads day 1's funnel data.

| Check | Where | Starting line (revise with real data) | Action |
|---|---|---|---|
| CTR per thumbnail | Ads Manager, campaign details | 2.5% or more | Under 1.5% by day 2: turn that thumbnail off; if all are low, pause and remake them |
| Join-and-leave rate | `first_session_end`, field 3 length bucket "under 1m" | under 25% of first sessions | Over 35%: **pause** (step 5) |
| Quit reason in the first session | `first_session_end`, field 2 (activity) and field 3 (reason) | none | The activity where most quit is the first fix |
| First real stage | Progress funnel: Joined to the game's first stage (table below) | 70% or more | Under 50%: **pause**, fix the opening |
| Day-1 return | Returns funnel: session 1 to session 2 | 20% or more | Under 15% after the campaign: do not run the next one until fixed |
| Cost per play | Ads Manager | falls or holds over the days | Rising every day with flat CTR: the audience is used up; end early |

Per-game first stages (from each game's FunnelDef):
- **Ragdoll Rides:** Joined → First round → 5 rounds. Also the Onboarding funnel.
- **Mossbell Stand:** Joined → First run → 3 runs → First win. Also the FirstSession funnel.
- **Capeline:** Joined → Opening done → Hero created → Level 5. Also the Opening funnel (first_blast within 30 s).
- **Queued games:** use the first two stages of their FunnelDef once their analytics milestone lands.

## When a game is ready for ads
- The playtest and the quiet public launch are done (no ads during the quiet launch), and Day-1 return from organic players is at least 15%.
- No known crash in the opening, and the Studio test list passes on a low-end phone.
- Icon and 2 to 3 ad thumbnails exist (in-game renders, original characters only, no real people or brands).
- Analytics shows data on the live game (FunnelKit events and funnels visible on the dashboard).

## Campaign log (one line per campaign, filled after each run)
| Game | Dates | Budget per day | Thumbnails | CTR | Join-and-leave | Day-1 return | CPP | Result |
|---|---|---|---|---|---|---|---|---|

## Marketing themes (nate's answers, 2026-11-16)
- **Icons and thumbnails:** each game gets its own look, built to compete with the best games in its genre. It must never look like generic Roblox slop: no stock red arrows, no copy-paste shocked faces, no walls of text, no cheap AI renders. Clean, polished, original art.
- **Videos:** 15 to 20 second clips that open on the funniest or wildest moment in the first second (ads, TikTok, Shorts), plus one 30-second tour video for each game page.
- **Social:** TikTok and YouTube Shorts, about 3 clips a week per live game. One Roblox community group for the whole studio, so each new game starts with the last game's fans. No Discord or X for now.
- **Soft launch testers:** 5 to 10 friends for a private bug week, then a quiet public launch with no ads. Group fans join testing from game 2 on.
- **Launch order:** Mossbell Stand first (after its movement rework, so clips show the movement), then Capeline. Ragdoll Rides later.
- **Mossbell Stand art:** the icon is one hero up close (for example Marlo gliding). The 3 ad thumbnails test hero vs swarm vs boss (a team of 4).
- **Capeline art:** the icon is a hero in action. The 3 ad thumbnails test a face-off (a Vigil hero vs a Dread Syndicate rogue), the fake-hero twist (a face half torn away to show the robot) and destruction.
- **Launch week:** one launch-week cosmetic, a free-item code in every TikTok clip, and an invite-a-friend reward. All cosmetic, nothing that changes stats. Each game needs these built before its launch (a code redeem screen, the launch cosmetic, the invite reward), and checked against Roblox's current rules on codes and rewards.
