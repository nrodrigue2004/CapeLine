# Capeline economy check (gaps126, 2026-12-18)

Written from `lune run tests/econ_report.luau` (the live formulas: Progress.earn, ContractPlan.pay, SideQuestPlan, Config.Rivals) and EconomySim's 1,000-hero model (full: dailies, episodes, Heroic). Minutes per activity are the play model's guesses, not measurements.

## What each activity pays (Credits / Renown)
| Activity | Level 15 | Level 30 | Minutes | Credits a minute at 15 / 30 |
|---|---|---|---|---|
| Incident | 59 / 19 | 91 / 30 | 5 | 12 / 18 |
| Rescue | 25 / 11 | 35 / 16 | 2 | 12 / 18 |
| Contract | 140 / 47 | 224 / 74 | 20 (alongside other play) | 7 / 11 |
| World boss (contributor, plus its gear drop) | 350 / 315 | 350 / 420 | 6 | 58 / 58 |
| Story mission | 308 / 122 | 476 / 175 | 8 | 39 / 60 |
| Side quest chain (4 steps, one time each) | 882 / 296 | 1,410 / 465 | 12 | 74 / 118 |
| Rival duel won (open city, about once per 20 min) | 177 / 57 | 273 / 90 | 3 | 59 / 91 |

A typical 30 minutes of free play earns about 1,330 Credits at level 15 and 1,480 at level 30. Duel Board rematches pay nothing (practice), so they cannot be farmed.

## Prices and how long they take at that pace
| Sink | Price | Play at 1,330 a half hour |
|---|---|---|
| A skill rank (1 to 5) | 100 to 3,200 | 2 to 72 min |
| A full build (5 skills and the super) | 31,350 | 9.5 h (the sim) |
| A Weapon Rack weapon | 800 to 3,500 | 18 to 80 min |
| A Gizmo gear style | 500 to 2,000 | 11 to 45 min |
| HQ levels 2 to 6 | 2,000 to 50,000 | 45 min to about 19 h (the long sink) |
| Hero slots | 3 free, then 99 Robux each to 10 (nate 2026-11-20) | |

## Levels
Hours of play to reach a level (median): 10 at 0.5, 20 at 5.5, 30 at 13.5, 35 at 22, 40 at 37, 50 at 73. Inside the spec's pinned targets: 10 hours reaches 20 to 28 (M9), the cumulative 70,500 Renown to 40 (nate 2026-11-26) and 41 to 50 adding 35 to 55 hours.

## Findings
- Nothing is too fast: no repeatable activity out-earns a story mission a minute except one-time side quest chains and the rare rival duel; rematches and Heroic replays pay only what their rules say.
- The slow patch is 33 to 40 (2.5 to 3.5 h a level, only titles there). Starting the gentle late curve at 33 instead of 40 cut the cap from 73 h to 52 h, but it breaks nate's pinned 70,500 to level 40 and the 41-50 hours, so it is left for nate (NATE TO TUNE: Config.Economy.levels.lateFrom).
- A world boss's Credits do not grow with level (150/250/400 x 1.4; its gear drop is the main reward), so at 45 a boss pays fewer Credits than a story mission. Left as designed; nate can add a per-level Credits term in Config.Economy.earn.boss*.
