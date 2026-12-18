# Capeline audit plan (2026-12-18)

nate, 2026-12-18: "i need you to find a way to audit the entire campagin and all the quests for capeline, because im not doign allat", "i need the audit to be smart and deep", "think of all thediffernet aspects and factors of the game, the player, the enemies, the map, way more", "every weapon too".

Two layers. **Headless** (`lune run tests/audit.luau build/Capeline.rbxl`, about a minute): runs on the game's own data and rules for several weekly city seeds and writes `notes/Audit Report.md`, every finding ranked by how badly it would hurt a player. **In Studio** (Dev panel, AUTO-TEST ALL): the same points checked against the city the server really built, plus every side quest walked step by step on the real services; one press, a report card on screen.

Severity: **Critical** a player is stuck or loses progress; **High** a step looks broken or plays wrong (inside a wall, floating, through a building, the wrong place); **Medium** confusing or unfair (a lore slip, a spike, a far walk); **Low** polish.

What only nate's eyes can judge stays on the Studio lists: how a shot, a pose or an effect looks.

## 1. The map and the world
| Check | How | Layer |
|---|---|---|
| Every prologue jump (big leap, each chase hop, the ledge, the drop): takes off and lands on a roof, the arc never passes through a building, the ledge is on a real wall | PrologueCine's own segments against the world's building boxes, every seed | headless + Studio (real parts) |
| The prologue's street run and the tunnel: never inside a building | the run paths against the boxes | headless |
| Every side quest site, door and giver: on open ground, not inside a building, not floating or buried, near its district | SideQuestSites for every chain and seed | headless + Studio |
| Every side quest step's goal spot (fights, finds, carries, holds, races, escorts): on walkable ground and reachable | the real SideQuestService's goals in Studio (they are placed at run time) | Studio |
| Race rings and rooftop courses: each ring reachable from the last | SideQuestSites.course / hopOk | headless |
| Destruction: no quest or story prop's building can come down | BuildingState pins | existing (city audit) |
| Underwater spots in water, coast spots on shore | Deep checks | existing (pass 44) + headless |

## 2. The campaign (18 story missions, both sides, every choice)
| Check | How | Layer |
|---|---|---|
| Every mission plays to its result card for both sides and every branch | Missions walk | existing |
| A choice's consequence shows later | act tests, choices tests | existing |
| Lines name only people and things the player has met by then | each name's first mission against every line's mission | headless |
| Level gates against the zone floors and the time to reach them | pass 29 gate table | existing |

## 3. Side quests (73 chains)
| Check | How | Layer |
|---|---|---|
| Every chain walks step by step for both sides, SKIP AHEAD when stuck | Mission QA walk | existing |
| Unlocks: the story mission and level are reachable, the level sits at or over its district's floor, a lock names its mission | unlock vs zone floor table | headless |
| Text: names someone the player has not met by its unlock | first-mission table | headless |
| Pay sane for its level; no bit used twice | pay table, bits | headless |

## 4. The player
| Check | How | Layer |
|---|---|---|
| Every archetype and power path clears its first incidents and bosses at 15/30/50 | parity sims | existing (passes 43, 45, 46) |
| Movement states entering and leaving missions, death, respawn | fix_respawn, flow, pass 40 | existing |
| A move that skips a step (flying over a trigger, carrying a quest item off, phasing a wall) | step kinds against mobility kinds | headless (rules) |

## 5. Enemies and bosses
| Check | How | Layer |
|---|---|---|
| Turn taking, damage vs level, boss phases, stuck or untouchable states | balance and boss tests | existing |
| Robots spawned for a step on open ground, never inside a building | Studio spawn check per step | Studio |

## 6. Weapons (every weapon)
| Check | How | Layer |
|---|---|---|
| Mesh, hold and grip for every weapon; nothing floating | WeaponMesh, weapon art tests | existing |
| Damage in band against the others and by level; PvP numbers | weapon sim | existing + headless summary |
| Own look and sound for every move | weapon fx audit | existing |

## 7. Systems
Saves and rejoin (DataService tests), squads and the 30-bot load (LoadBots, squads tests), PvP kept out of missions (phase tests), economy (economy sim), markers and UI (uishot, phone tests), performance (perf.luau). The headless report lists which suite covers each and its last result.

## 8. Content
Fixed text lengths, no placeholder words left in player text, names spelled one way, and the lore order above.
