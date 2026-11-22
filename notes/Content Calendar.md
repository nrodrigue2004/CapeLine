# Capeline content calendar (after launch)

Everything Left 689 (Lane B, 2026-11-22). A plan, not a promise: Soft Launch Plan.md's kill-or-scale call
decides whether any of it runs. Rhythm from the spec and the Soft Launch Plan: a content update every 2 to 3
weeks, a season every 4 to 6 weeks. Week 0 = the launch Monday (Config.Pass.startWeek).

Note for nate: the Hero Pass is 8 weeks long today (Config.Pass.weeks = 8). The calendar below runs 6-week
seasons, the top of the 4 to 6 week range, which needs Config.Pass.weeks set to 6 before season 2. Your call;
nothing is changed in the code.

## Rules for every drop
- Every update has one headline thing to put in the title and thumbnail ("NEW BOSS", "NEW DISTRICT", "SEASON 2").
- Ship Thursday evening US time (weekend peak), never a Friday; patch notes in the WHAT'S NEW card (Config.Ui).
- One limited-time event a season (EventPlan) so lapsed players have a reason to come back.
- Nothing sold changes stats. Every season has free tiers worth playing for.
- Before each drop: full test suite, the Studio test list rows for what changed, a phone playtest.

## Weeks 0 to 12

| Week | Drop | Headline | What is in it | Built? |
|---|---|---|---|---|
| 0 | Launch | Capeline | Act 1, 3 world bosses, 4 districts, Farmland, creator, Hero Pass season 1 (Opening Night) | Built |
| 2 | Update 1 | NEW BOSS: Doctor Drizzle | 4th world boss (EL 250), squads polish (EL 483), Pair emblems for playing with a friend (EL 484) | Boss built, needs Studio |
| 3 | Event | Rain Week | Doctor Drizzle doubles, storm weather every evening, a rain-themed free cosmetic | Needs the event row |
| 5 | Update 2 | ACT 2: The Past | Act 2's 6 missions (EL 303), visit a friend's HQ (EL 485), the weekly villain plot (EL 487) | Act 2 built, plot missing |
| 6 | Season 2 | SEASON 2 | Hero Pass season 2: 40 tiers, new looks and a new power set (EL 453, 486) | Missing |
| 8 | Update 3 | NEW PLACES | More enterable buildings (EL 737), the Hero Hall hub area | In progress |
| 9 | Event | Villain Week | Infamy x2, Syndicate contracts doubled, bounties on top villains (EL 358) | Bounties built |
| 11 | Update 4 | ACT 3 | Act 3's missions (EL 304-310), voice lines if nate has recorded them (EL 313) | Act 3 built, voices missing |
| 12 | Season 3 | SEASON 3 | Hero Pass season 3 and a second new power set | Missing |

## After week 12 (only if the game is scaling)
- Phase 2: Ironmere, the second city, as its own place (EL 493), teleports between places (EL 357), the Gadgeteer
  class (EL 489), map control (EL 490), Scout and HQ Operator jobs (EL 492).
- Phase 3: the orbit zone and planet travel (EL 497-501).
- Keep the 2 to 3 week update rhythm with smaller drops in between: a new side quest chain, a new suit set, a
  new contract kind, a balance pass.

## What to watch after each drop (Soft Launch Plan.md KPIs)
- Day 1 and day 7 return the week after the drop compared with the week before.
- Session length and how many players reach the new content (the analytics funnels).
- Pass buys in the first 3 days of a season; if under target, look at the free tiers and the pass page first.
