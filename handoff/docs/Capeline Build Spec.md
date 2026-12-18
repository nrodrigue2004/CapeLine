# Capeline build spec

Nov 13, 2026 · @nate

## Overview

This is the build-ready spec for [Capeline](https://claude.ai/artifact/5wYQtobd51Zo6a6kJNBi6S), slot 13 of 13, in the same format as the Thrift Flipper, Junkyard Empire, Hush Manor and Ragdoll Rides specs. Every number is a starting value to tune, kept in server-side tables under `Config.Capeline` and `Balance.*`. Where this spec and the old design doc disagree, this spec wins; where the design doc's Expanded vision section and its older sections disagreed, this spec follows the Expanded vision and the answers nate gave on 2026-11-13.

The game in one line: build your own hero or villain, fly and fight across a destructible comic-book city with up to 30 players, level 4 classes with 4 power sets and tiered gear, take on a world boss every 20 to 30 minutes, and flip a PvP switch when you want a real fight.

| Item | Value |
| --- | --- |
| Build slot | 13 of 13, last. Reuses Hive Hold enemy AI and boss framework, co-op survivor upgrade picks, and the Ragdoll Rides shared package (saves, shop, passes) |
| Estimate | 22 weeks (110 working days, 12 milestones) for Phase 1 with no cuts, as nate chose on 2026-11-13. The launch cuts in Milestones stay on the shelf as a fallback only. The design doc said 16 to 20; writing out the data model, the PvP safety rules and both story routes put the uncut total at 110 days |
| Players | Up to 30 per server (test at M4; fallback 24, then 20). Solo play always works |
| Map | 4,800 x 4,800 studs: handcrafted Brightharbor hub (1,600 x 1,600) inside a seeded procedural outskirts ring. Weekly seed |
| Sessions | 20 to 40 minutes, built around the world boss clock (one boss every 20 to 30 minutes) |
| Classes and sets | 4 classes at launch (Bruiser, Blaster, Speedster, Controller), 4 power sets (Volt, Frost, Titan, Pulse) with 8 abilities each, 4 movement styles |
| Level cap at launch | 40, then Legacy rebirth. Phases 2 and 3 each raise it by 5 |
| Gear | 5 tiers at launch (Common to Legendary), 8 slots, +1 to +10 upgrades, 5 stats. Earned only |
| Currencies | Credits (earned), Renown (XP, earned), Lumen Dust (salvage, earned), Fame and Infamy (earned). No Robux product grants any of them or any stat |
| Money | Looks, effects, extra slots and conveniences only: costume packs, starter pack, season pass, effect colors, emotes, character slot, Quick Swap pass, 2x Credits and Renown pass, private servers. No random paid items |
| Text | Hero title wheel plus Roblox username. No typed hero names at launch (see Open questions). No other typed text |
| Target devices | Phone first. 30+ fps on a mid-range phone at the low preset; PC and console at medium and high |

### How to read this spec

Tables tagged (tune) are tuning values. Server rules are marked Server; things the client only draws are marked Client. Anything not listed in Remotes does not cross the network. The Phase 1 launch scope is everything in this doc; Phase 2 to 4 content appears only in the Later phases section and is not built at launch.

### Choices baked in (veto any of them)

- Tone is the middle ground nate chose on 2026-11-13: bright readable powers and comic-book style, but a more grounded city with a day and night cycle, real story stakes and less silly villains. Combat stays cartoon with no blood. The coordinator note said tone was unanswered; the design doc and project memory show it was answered, so it is not an open question here.
- Enemies are machines only (drones, bots, mechs). Heroes and villains never hurt a citizen on screen. In PvP a defeated player is "overloaded": a spark burst and a respawn, no gore.
- Flight unlocks at level 3 (about minute 7), not level 5 as in the old doc, so the fantasy arrives inside the first sitting. The opening gives Leap and Glide before that.
- Missions are instanced as in-place sky pockets, not teleports to another place, so there is no 5 to 15 second load between a story mission and the city.
- PvP at launch is a toggle plus one forced zone (the Comet Crater). Control points arrive in Phase 2.
- Death is Downed for 10 s (PvE only), then a respawn at a safehouse. PvP defeat is immediate. No gear is ever lost.
- World boss damage is shared and heroes and villains fight it together, as nate specified.
- A 2x Credits and Renown pass is kept, matching your Junkyard Empire and Thrift Flipper answers. It multiplies earned Credits and Renown only, never gear or PvP stats.

## Rating, policy and design pillars

The rules check did not rate Capeline directly. These are the risks it implies and how this spec stays inside them.

| Topic | Rule in this spec |
| --- | --- |
| Age rating | Expect Moderate: player-versus-player fighting and sustained combat raise the rating (see the rules check). Moderate reaches 9 to 15 and 16+ but not Roblox Kids (5 to 8). The audience is already 9 to 15. Run the questionnaire at the end of M4 on the first playable build, not at launch, and answer honestly. Combat is cartoon: energy powers, no blood, no realistic guns, enemies are machines, defeated players overload into sparks |
| Free-form creation | The hero creator picks from a fixed catalog of pieces, colors and emblems. No uploads, no free-form building, no typed names (title wheel). This keeps it a piece-based creator like the Ragdoll Rides map sharing, which is outside the 16+ free-form creation rule |
| Social hangout risk | The city is an action game, not a hangout. No seating, no emote-only spaces beyond a 4-slot emote wheel, default Roblox chat only, quick-mute on every name plate |
| Paid random items | None. Loot drops are earned only, and no Robux product buys loot, Dust, Credits, ranks or stats, so the odds-and-PolicyService rules do not apply. Every Robux item is a fixed visible purchase |
| Trading | None at launch. Gear and styles are account-bound |
| PvP safety | Off by default, server-owned, with the rules in the PvP section. No player can be forced into PvP except by walking into the Comet Crater, which has a 5 s warning |
| IP | Original heroes, powers, villains, planets, emblems. DC Universe Online and Invincible are feel references only. No copied scenes, dialogue, characters, suits, symbols or names. The emblem set is fixed and original, with no uploads. Review the shop and the 40 emblems before each release against a list of famous symbols |
| UGC accessories | Postponed until after launch, as nate decided for every game |
| Not checked yet | Rewarded video ad rules and the fall 2026 creator roadmap. No ads at launch |

### Design pillars, applied

| Pillar | How this game meets it | Where tested |
| --- | --- | --- |
| First 30 seconds fun with no tutorial | The skippable cinematic plays over loading. Second 0: the player is already a Rookie dropped into a shard strike with one big Leap button. By second 15 they are gliding between rooftops; by second 30 they have stopped a falling tram car. Only verb buttons carry words | First 30 seconds table, 5 first-timers |
| Rewarding progression, clear goal | Renown bar with the next unlock silhouette, gear score on the hero card, skill tree with the next node glowing, Fame bar, story journal with one pinned step | Progression and Screens sections |
| No boring downtime | No wait over 5 s with nothing to do; every unavoidable wait shows a task or a Skip by second 3. Downed players crawl and ping. Respawn is 5 s. Fast travel is a 3 s flight cutscene you can skip | Wait table in Session flow |
| Social, reasons to interact | World boss shared bar, team-up combos, squads of 4, friend boost, Photo Mode, MVP card, PvP rivalry, faction side | Social table in Session flow |
| Every action feels satisfying | The juice table covers 31 actions, each with sound, motion and a number or glow, plus 5 clash moments | Audio, VFX and juice |

The North Star check: reach comes from shareable moments (flight clips, clash moments, Photo Mode, the boss MVP card, costumes that other players ask about) and from a lineup of verbs every kid already understands; revenue comes from looks people show off to 29 other players, plus the season pass and slots.

## Server lifecycle, world clock and session flow

One server holds one world. The server owns every clock; clients only draw. A fixed `World.Tick` of 10 Hz drives timers, spawners and replicated state; combat resolves on its own faster path (see Movement and combat).

### Server lifecycle

| Step | What happens | Budget (tune) |
| --- | --- | --- |
| 1. Boot | Read `Balance` table version, compute the weekly seed (ISO year and week), load kit data | 2 s |
| 2. Build hub | Brightharbor is a saved handcrafted model with streaming, so no build cost | 0 s |
| 3. Build outskirts | Seeded generator places 2,048 tiles in batches of 40 per frame while the first player is in the opening cinematic | 20 s max; players can join at second 3 |
| 4. Open | Player cap 30. Join is allowed during step 3; the map around the player streams in as tiles finish. The opening disaster happens in the hub, which is already there |  |
| 5. Run | World clock, event scheduler, boss scheduler, incident spawner, repair drones |  |
| 6. Shutdown | Roblox closes empty servers. Every profile saves on leave and on server close with a 4 s deadline |  |

### World clock

Day and night is one server clock shared by all players: 24 minutes per cycle (16 day, 3 dusk, 4 night, 1 dawn). Night makes the Docks and Old Town glow with lamps and neon and lets villain-side contracts spawn 30% more often. No gameplay is locked to night.

### Schedulers (all Server)

| Scheduler | Rule (tune) |
| --- | --- |
| Incident spawner | Every hero keeps 2 incidents within 300 studs. A new one appears within 10 s of one clearing. Max 90 active per server. Templates are data (see Opening and story) |
| Random events | One event every 4 to 6 minutes, max 2 at once, never the same type twice in a row, never inside a mission pocket |
| World boss | A boss starts 20 to 30 minutes after the last one ended. A new account that has not seen a boss yet makes the countdown clamp to 6 minutes. Banner at T minus 60 s with a siren, boss lands at T |
| Repair drones | 3 per hub district, each rebuilds one damaged building every 20 s after a building has been quiet for 180 s; collapsed buildings repair after 240 s |
| Weekly seed | Changes Monday 00:00 UTC. Servers started before it keep the old seed until restart, so a seed is never changed under live players |
| Autosave | Every 120 s and on level up, gear change, quest turn-in, purchase and leave |

### Players, joining and leaving

- Join: the player spawns straight into the opening disaster if new, or at their last safehouse or HQ if returning, with the nearest incident marked. No lobby.
- Late join during a boss: spawn at the nearest rooftop beacon and fight; rewards are scaled by contribution with a floor of 25%.
- Leave in combat: the hero stays 10 s in the world and counts as a defeat if the player left within 15 s of PvP damage.
- Server full: Roblox handles placement; private servers are supported.

### Wait table (no wait over 5 s with nothing to do)

| Where the player waits | Fix |
| --- | --- |
| Joining | Cinematic over loading; first-time players keep control in 3 s; returning players land with the nearest incident marked |
| Between incidents | New incident within 10 s and within 300 studs |
| Downed (PvE) | 10 s of crawling and pinging; allies revive in 3 s; tapping Give Up respawns in 2 s |
| Defeated | Respawn 5 s at a safehouse with a Choose Loadout button on screen |
| Boss countdown | Prep incidents spawn that weaken the boss when cleared |
| Long flights | Cruise speed 60 studs/s and boost 110 studs/s; fast travel between 12 beacons is a 3 s skippable flight |
| Cooldowns | Every set has a no-cooldown basic attack |
| Reward screens | Counts up in 5 s, skippable with one tap |
| Loading a mission pocket | Fade only, under 1 s, because pockets are in the same place |
| Away | HQ drones earn Credits offline, capped at 8 hours, collected with one tap |

### Social table

| Hook | Rule |
| --- | --- |
| Squads | Up to 4 players, shared incident rewards, squad emblem, squad ping |
| Friend boost | +10% Renown per friend in the server, max +30%. Free and earned only |
| Team-up combos | Two supers within 30 studs of each other in 3 s trigger a combo with +25% Renown (for example Frost plus Volt makes a lightning ice storm). 6 combos at launch |
| World boss | One shared bar; the MVP card shows the top 3 costumes |
| Photo Mode | Pose button, hide-UI toggle, backdrop. Nothing is recorded |
| Visit a friend's HQ | Update 2, not at launch |
| Rivalry | Defeated players see the attacker's name plate and a Rematch ping; no trash-talk text |

## Movement and combat rules

Movement is the core fun, so it is built and tested first (M1). Hero movement is client-owned (network ownership on the player's own character); the server samples it at 10 Hz and rejects impossible motion. Combat is server-authoritative with client prediction: effects play instantly, damage is confirmed by the server.

### Movement kit

| Move | Numbers (tune) | Unlock | Server check |
| --- | --- | --- | --- |
| Run | 20 studs/s | Start | Max 28 studs/s on ground |
| Leap | 0.25 s charge, apex 40 studs, range 80, cooldown 1.2 s | Start | Apex and range within 115% |
| Glide | Hold after the apex: fall 12 studs/s, forward 50 studs/s | Start | Speed cap 60 |
| Flight (style) | Cruise 60 studs/s, boost 110 studs/s (stamina), up 40, down 55, turn 120 degrees/s, auto-level | Level 3 | Cap 125 studs/s, 10 Hz position delta check |
| Super Speed (style) | Run 60 studs/s, sprint 90 for 5 s, wall-run up to 25 studs | Level 8 | Cap 100 |
| Super Leap (style) | Leap range 160, apex 80, cooldown 2 s | Level 12 | Range within 115% |
| Grapple Acrobat (style) | Hook range 120 to any tagged surface, swing speed up to 70, cooldown 0.8 s | Level 16 | Anchor must be a tagged surface in line of sight |
| Fast travel | 12 beacons, 3 s skippable flight, cooldown 20 s, not in combat | Start | Beacon discovered and out of combat |

Stamina: 100 points. Boost drains 14 per second (about 7 s of boost, 770 studs), regenerates 15 per second on the ground and 8 per second while gliding or cruising. Cruise flight is free. A hero picks one movement style per loadout and swaps at a safehouse.

Touch flight: the left stick moves, the right pad steers, a Fly button toggles flight, a Boost button holds. Tap a world marker to auto-fly to it along a 30-stud-clear arc at 75 studs/s (blocked by buildings: the path raycasts and slides over). Auto-aim on phones snaps to the nearest valid target within 25 degrees and 60 studs.

### Hit resolution (Server)

1. Client sends `Combat.Use { abilityId, aimDir, targetHint, seq }`. Rate limit 12 per second.
2. Server checks: ability is in the equipped loadout, cooldown (with 100 ms leeway for lag), range, line of sight, state (not Downed, not stunned).
3. Server finds targets: radius, cone or ray from the server position of the player rewound by up to 150 ms (position history at 30 Hz for the last 1 s). Hits on unflagged players, allies and citizens are skipped.
4. Server applies damage and effects, and sends `Combat.Result` to nearby players (within 150 studs): ids, amounts, crit flags, effect ids.
5. Client plays hit flash, number pop and 0.03 s hit-pause on the attacker only.

### Damage and stats formulas (Server)

```
Power(L) = 30 + 6 x L + Might
Damage = Power x ability coeff x class mult x (1 + 0.5 if crit) x (1 - mitigation)
Health(L) = (400 + 25 x L + 5 x Vitality) x class HP mult
Cooldown reduction = Focus / (Focus + 400), capped 40%
Crit chance = Precision / (Precision + 600), capped 50%, crit bonus +50%
CC duration multiplier = 1 - Resolve / (Resolve + 500), minimum 0.5
```

Mitigation comes only from class passives and abilities (Brace is 40%, Stand Firm 15%), never from a stat, so gear cannot make a hero immune. In PvP the formulas use the compressed stats described in the PvP section.

### Enemies (machines only, Phase 1)

Health and damage scale with the zone level: HP x (1 + 0.1 x (zone level - 1)); enemy damage = (20 + 4 x level) x coeff.

| Enemy | Base HP (L1) | Behaviour | Coeff and speed | Appears |
| --- | --- | --- | --- | --- |
| Burglar Bot | 150 | Runs to loot, shoots a short laser when cornered | 0.8, every 1.5 s, range 30 | Heists, contracts |
| Sneak Bot | 120 | Cloaks for 4 s, backstab | 1.0 from behind, 1.5 s cooldown | Vaults, Underside |
| Brute Bot | 600 | Slow slam with a 0.8 s warning ring | 2.0, radius 8, every 4 s, 20% mitigation | Rampages, contracts |
| Spark Drone | 100 | Flies at 30 studs/s and fires 3-shot bursts | 0.5 per shot, range 50 | Everywhere |
| Turret | 400 | Stationary, rotates 90 degrees/s, shield flickers every 6 s | 0.6 every 0.4 s, range 70 | Vaults, boss prep |
| Null Sentinel | 900 | Act 1 elite: blocks from the front, breaks on a flank hit | 1.5, radius 6 | Act 1 missions |
| Null War-Frame | 36,000 (4-player mission) | Act 1 finale, 3 phases | See Opening and story | M6 |

Caps: 90 enemies per server, 6 attacking one hero at a time, 40 simultaneous AI ticks per frame (the rest sleep). Enemies reuse the Hive Hold state machines (patrol, attack, flee) with the `Capeline.Enemy` data table.

### Clash moments (the fight feel, all original)

| Moment | Trigger | What happens | Cap |
| --- | --- | --- | --- |
| Knockback arc | A heavy hit (coeff 2.5 or more) on a target within 20 studs of a wall | Target flies along a scripted 0.6 s arc through the wall; the wall switches to Damaged | 3 per player per 10 s |
| Collision freeze | Two heavy attacks overlap within 0.15 s | Both attackers freeze 0.3 s, shockwave radius 14 studs, camera push 8% | Server counts one per pair per 5 s |
| Grab and slam | Titan Lift and Throw, or Bruiser Brawler grab, ends on the ground | Dive 0.4 s, crater decal radius 6 for 30 s, nearby props bounce | 12 craters per player view |
| Vehicle flip | Any heavy hit on a car or tram | Scripted flip arc of 1 s, resets after 30 s | 6 vehicles per district |
| Stomp wave | Super landing | Expanding ring, chunks drop from nearby facades | 3 supers' worth of debris at once |

All clash moments are Client effects plus a Server state change (building damage level, enemy knockback). They never carry real physics objects.

## Classes and power sets

Classes set role and stat growth. Power sets set the look and the ability pool. Any class can use any set. All four sets are unlocked by play: Volt at start, Frost at level 6, Titan at level 10, Pulse at level 14, each by finishing one short Rookie Trial (a 2-minute data-driven challenge, no gear needed).

### Classes at launch

| Class | Role | Health mult | Damage mult | Other | Passive |
| --- | --- | --- | --- | --- | --- |
| Bruiser | Tank and melee | 1.35 | 0.9 | Taunt radius 25 | Stand Firm: 15% less damage taken |
| Blaster | Ranged damage | 0.9 | 1.15 | Basic attack range 60 | Overcharge: every 5th hit deals +30% |
| Speedster | Mobility and burst | 1.0 | 1.0 | Move speed +10%, cooldowns -5% | Momentum: +1% damage per 10 studs/s of speed, max +10% |
| Controller | Support and crowd control | 1.0 | 0.9 | Shields and heals +25%, CC duration +20% | Anchor: allies within 25 studs take 8% less damage |

Subclasses (level 15) and the Gadgeteer class are Phase 2 and are not built at launch. Classes are chosen in the creator and can be changed at HQ for free every 30 minutes (stats and gear stay; skill points are refunded).

### Loadout rules

A loadout is: 1 basic attack (free, no cooldown), 4 skills, 1 super and 1 movement style. Skills cost budget points and a loadout's four skills may total at most 52 points, so the strongest picks cannot all be stacked. The super has a fixed 20 points outside that cap. Heroes get a second loadout at level 15 (free); the Quick Swap pass lets a player change loadouts anywhere outside combat, while free players swap at safehouses and HQ.

### The 32 launch abilities

Coeff is the multiplier in the damage formula, per hit unless noted. Cooldowns are before Focus.

| Set | Slot | Ability | What it does | Coeff | CD s | Range or radius | Pts |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Volt | Basic | Zap Bolt | Fast bolt, 2 per second | 0.6 | 0 | 45 | 0 |
| Volt | Skill | Chain Lightning | Jumps to 3 targets | 1.2 | 6 | 50 | 12 |
| Volt | Skill | Dash Strike | Dash 30 studs through a target | 1.5 | 8 | 30 | 11 |
| Volt | Skill | Static Field | 4 s field, ticks 4 per second | 0.3 per tick | 12 | r15 | 12 |
| Volt | Skill | Arc Flash | Cone blind, 0.8 s stun | 0.5 | 14 | cone 20 | 10 |
| Volt | Skill | Overcharge | +25% attack speed for 6 s | 0 | 20 | self | 9 |
| Volt | Skill | Ground Spark | Line of lightning along the ground | 1.0 | 5 | 60 | 8 |
| Volt | Super | Thunder Drop | Slam down from the air in a lightning ring | 4.0 | 90 | r25 | 20 |
| Frost | Basic | Ice Shard | Shard, 2 per second | 0.55 | 0 | 45 | 0 |
| Frost | Skill | Freeze Beam | 3 s channel, 40% slow, puts out fires | 0.35 per tick | 10 | 40 | 12 |
| Frost | Skill | Ice Slide | A skatable ramp for 6 s | 0 | 10 | 40 | 8 |
| Frost | Skill | Frost Nova | Burst that roots 1.5 s | 1.0 | 12 | r18 | 13 |
| Frost | Skill | Snow Wall | 3 wall pieces block shots for 5 s | 0 | 16 | 20 | 10 |
| Frost | Skill | Glacier Armor | Shield worth 20% of max health, 6 s | 0 | 18 | self | 11 |
| Frost | Skill | Shatter | Hits a slowed target for bonus damage | 2.2 | 8 | 40 | 14 |
| Frost | Super | Blizzard Dome | 8 s dome, enemies slowed 50%, allies +15% resist | 0.5 per second | 100 | r30 | 20 |
| Titan | Basic | Punch Combo | 3-hit combo | 0.7, 0.7, 1.1 | 0 | 8 | 0 |
| Titan | Skill | Lift and Throw | Lift a car, crate or robot and throw it on a scripted arc | 2.0 | 7 | 30 | 12 |
| Titan | Skill | Ground Slam | Knocks up for 0.8 s | 1.6 | 9 | r14 | 12 |
| Titan | Skill | Shoulder Charge | Dash 40 studs with knockback | 1.3 | 10 | 40 | 11 |
| Titan | Skill | Brace | 40% less damage for 3 s and a taunt | 0 | 14 | r25 | 10 |
| Titan | Skill | Haymaker | 1 s windup, huge single hit | 3.0 | 12 | 10 | 14 |
| Titan | Skill | Rally Roar | Allies +10% Might for 8 s | 0 | 24 | r30 | 10 |
| Titan | Super | Meteor Leap | Leap 100 studs and crash with a crater | 4.5 | 90 | r22 | 20 |
| Pulse | Basic | Push Wave | Cone knockback of 8 studs | 0.5 | 0 | 30 | 0 |
| Pulse | Skill | Pull | Yanks a target or citizen to you | 0.6 | 7 | 50 | 10 |
| Pulse | Skill | Float | Lifts an object, citizen or enemy for 3 s | 0 | 10 | 40 | 9 |
| Pulse | Skill | Gravity Well | Pulls enemies for 2 s | 0.4 per second | 14 | r16 | 13 |
| Pulse | Skill | Repulse | Burst knockback | 1.2 | 9 | r14 | 11 |
| Pulse | Skill | Weightless | Allies run +30% and jump higher for 6 s | 0 | 20 | r20 | 9 |
| Pulse | Skill | Crush | 1 s cast, single target | 2.4 | 11 | 40 | 14 |
| Pulse | Super | Singularity | Pulls all enemies into a ball, then bursts | 3.5 | 100 | r35 | 20 |

Each set has one signature mode used by incidents: Volt clears groups, Frost puts out fires and slows tram incidents, Titan lifts rubble and holds trams, Pulse floats citizens and objects. No set is needed for any incident, and every incident can be cleared with only a basic attack, just slower.

### Skill points, ranks and respec

A hero gets 1 Skill Point per level (40) and 8 more from Act 1 choices, 48 in all. Every skill has 5 ranks that cost 1, 1, 2, 2 and 3 points (9 total); supers have 3 ranks that cost 2, 3 and 4. Every rank also costs Credits: 100, 250, 600, 1,400, 3,200.

| Rank | Effect |
| --- | --- |
| 1 | Learn the skill |
| 2 | +10% coeff |
| 3 | Pick 1 of 2 mods (for example Chain Lightning: 5 targets, or the first target is stunned 1 s) |
| 4 | -8% cooldown |
| 5 | Capstone: a unique effect per ability |

Respec is free at HQ or a safehouse with a 10-minute cooldown, so players try builds without fear. Mods and capstones live in the `Balance.Abilities` table so each can be patched without an update.

### Team-up combos (6 at launch)

| Pair | Combo | Effect |
| --- | --- | --- |
| Frost + Volt | Storm | Lightning ice storm, r20, 3 s, 2.0 coeff |
| Titan + Pulse | Landslide | Lifted rubble crashes down, r18, 3.0 coeff |
| Volt + Pulse | Ion Well | Gravity well charged with lightning, stuns 1.5 s |
| Frost + Titan | Glacier Throw | Thrown ice boulder, freezes 2 s |
| Frost + Pulse | Whiteout | Slows 60% and pulls into a snow cloud |
| Volt + Titan | Thunder Fist | Shockwave punch, radius 16, 2.5 coeff |

Rule: both players must use supers within 3 s and 30 studs of each other. Both get +25% Renown from the kills in the next 10 s, and the combo does not fire in PvP between flagged opponents.

## Stats, gear, loot and upgrades

Gear is the long RPG chase. It is earned by play only and never sold for Robux: no Robux product grants gear, Lumen Dust, rank, stats or loot rolls. What you wear (style) and where your stats come from (gear) are separate, so the creator is always fully free.

### Stats

| Stat | Does | Formula |
| --- | --- | --- |
| Might | Raises Power | Power = 30 + 6 x L + Might |
| Vitality | Raises Health | Health = (400 + 25 x L + 5 x Vitality) x class mult |
| Focus | Cooldown reduction | Focus / (Focus + 400), max 40% |
| Precision | Crit chance | Precision / (Precision + 600), max 50% |
| Resolve | Crowd-control resistance | CC duration x (1 - Resolve / (Resolve + 500)), min x0.5 |

### Tiers, slots and piece budget

Item level (ilvl) is the zone level at drop plus or minus 2. Piece budget = round(ilvl x 1.5 x tier mult). One main stat takes 70% of the budget by slot; bonus stats split the rest.

| Tier | Color | Mult | Stats | Special |
| --- | --- | --- | --- | --- |
| Common | Grey | 1.00 | Main stat only | None |
| Uncommon | Green | 1.15 | Main + 1 bonus | None |
| Rare | Blue | 1.30 | Main + 2 bonus | None |
| Epic | Purple | 1.50 | Main + 2 bonus | Set tag: 2-piece and 4-piece bonuses |
| Legendary | Gold | 1.75 | Main + 2 bonus | One unique perk |
| Mythic (Phase 2) | Red | 2.00 | Main + 3 bonus | Perk plus aura; season world bosses only |

The 8 slots and their main stat: head (Precision), chest (Vitality), hands (Might), legs (Resolve), feet (Focus), back (Vitality), belt (Might), gadget (no stats; one active gadget: Grappling Hook, Smoke Bomb, Shield Drone or Decoy, each with a 30 to 60 s cooldown). Gear score is the sum of the 7 stat pieces' budgets including upgrades, shown on the hero card. A level 40 hero in full Legendary gear has about 840 stat points, so Might 170 adds about +63% to Power against the baseline of 270. The game is balanced so Common gear at level is fine for story and contracts.

### Drops (Server rolled, earned only)

| Source | Roll | Tier odds |
| --- | --- | --- |
| Incident clear | 12% chance of one piece | Common 70, Uncommon 28, Rare 2 |
| Radiant contract | Always one piece | Common 40, Uncommon 45, Rare 14, Epic 1 |
| Random event | One piece | Uncommon 50, Rare 40, Epic 10 |
| Story mission first clear | One Rare piece, plus an Epic on the finale | Fixed |
| World boss participant (10% of median contribution) | One piece | Rare 70, Epic 30 |
| World boss contributor (top 50%) | Two pieces | Epic chance 35% each |
| World boss MVP (top 3) | One Epic guaranteed | Legendary 8% |
| Pity | After 5 boss participations with no Epic, the next is Epic; after 15 with no Legendary among MVP rolls, the next MVP roll is Legendary | Counters saved per profile |

Drops are chosen on the server and the piece is sent to the inventory. The odds are shown in the Loot Info screen even though no Robux is involved.

### Epic sets (4 at launch, 4 pieces each: head, chest, hands, feet)

| Set | Bonus 2 pieces | Bonus 4 pieces |
| --- | --- | --- |
| Stormcaller (Volt) | Volt damage +8% | Chain Lightning hits 2 more targets |
| Rimeguard (Frost) | Frost damage +8% | Frost Nova also shields allies in range for 10% health |
| Ironclad (Titan) | Titan damage +8% | Ground Slam leaves a 3 s shockwave field |
| Orbitwear (Pulse) | Pulse damage +8% | Float also heals the lifted ally 3% per second |

### Legendary perks (8 at launch)

| Perk | Effect |
| --- | --- |
| Quakeheel | Landings from 30 studs or more send a shockwave (1.0 coeff, r10) |
| Cooling Kill | A kill refunds 20% of your super's cooldown |
| Second Wind | Revive yourself once per 5 minutes with 30% health |
| Magnet Palm | Citizen rescue range doubled; rescue speed +25% |
| Echo Trail | Your flight trail damages enemies lightly (0.1 coeff per second) |
| Lucky Strike | Every 8th hit is a guaranteed crit |
| Steady Beam | Channeled skills cannot be interrupted |
| Shared Spark | Allies within 20 studs gain 10% of your Might |

Legendary perks are disabled in PvP except Second Wind, Cooling Kill and Steady Beam, which are reduced by half.

### Style collection, salvage and upgrade

- Every piece looted unlocks its style forever, and any unlocked style can be shown on any slot over any gear.
- Salvage breaks a piece into Lumen Dust: Common 6, Uncommon 10, Rare 18, Epic 36, Legendary 80, times (1 + ilvl / 40). Salvaged styles stay unlocked.
- Upgrade +1 to +10 raises the piece's budget by 4% per step. Cost in Lumen Dust = round(12 x n^1.5 x tier mult) for step n, so +5 costs 134 and +10 costs 380 on a Common. There is no failure chance and no downgrade.
- Retune: 800 Credits x tier mult rerolls one bonus stat (not the main stat). Locked after 3 retunes per piece.

### Balance rules

- Power budget: every ability has a score from damage per second, control seconds, mobility and cooldown. A loadout's skills total at most 52 points, so stacking the strongest moves is impossible.
- Class roles: a Bruiser never out-damages a Blaster, and a Blaster never out-tanks a Bruiser; class multipliers are in the Classes table.
- Live data: abilities, gear, enemies and drops are server tables (`Balance.*`). Version stamp is read at boot and cached for the server's life. A hotfix ships by changing the table, not the game.
- Weekly review: pick rate and win rate by class, set and ability. One small balance patch a month, and an emergency patch only for a stat or ability above 15% over the median.

## PvP, death and anti-abuse rules

PvE is the default. PvP is a flag each player controls, enforced entirely on the server, so no client trick can turn it on for someone else or off mid-fight. This section is the M8 gate: a 30-minute exploit test must find nothing.

### The PvP flag

| Rule | Number (tune) | Why |
| --- | --- | --- |
| Default | Off | Safe by default |
| Turn on | Instant, but the client can ask at most once per 5 s | No spam |
| Turn off | After 60 s with no PvP damage dealt or taken; not allowed inside the Comet Crater | Cannot flip off to escape |
| Stored | On the server only, replicated as an attribute for name plates | No client spoofing |
| Hit check | Both players' flags are read at the moment of the hit | No leaks onto unflagged players |
| Visible | Flagged players get a ring and a name plate tag: blue ring for the League, red for the Syndicate | Nobody is surprised |
| Support | Unflagged players cannot heal, shield or buff a flagged player who is in combat | No invincible healers |
| Area damage | Area and chain effects skip unflagged players and allies | No accidental fights |
| Safe areas | HQ, safehouses (radius 40) and mission pockets: no PvP damage in either direction | Always somewhere calm |
| Spawn protection | 5 s after respawn, ended early if you attack | No spawn camping |
| Forced zone | The Comet Crater, a 400 x 400 stud landmark; a 5 s warning ring at the border and a Leave button; +50% Renown while inside | Opt-in-by-entering |

Any flagged player can fight any other flagged player, hero or villain. The game does not require PvP for any quest, reward, gear or story step.

### Stat compression in PvP

In a PvP fight each side uses its level capped at 40 and its gear compressed so the best gear is about 10% stronger than none:

```
effectiveStat = baseline(level) x (1 + 0.10 x clamp(gearStat / baseline(level) - 1, 0, 1))
```

Supers deal 60% damage to players. Stuns and roots have diminishing returns: each repeat within 8 s is halved, with 3 s of immunity after each. Legendary perks and set bonuses follow the Legendary perk table above.

### Defeat and death

| Situation | What happens |
| --- | --- |
| PvE health reaches 0 | Downed for 10 s. The hero can crawl and ping (a Help marker shows on allies' screens). An ally revives in 3 s (1.5 s for Warden Controllers). Tap Give Up to respawn in 2 s. After 10 s the hero is Defeated: respawn within 5 s at the nearest safehouse or HQ |
| PvP health reaches 0 | Defeated at once: the hero overloads into sparks and respawns in 5 s with 5 s spawn protection. No Downed state, so there is no finishing or camping a downed player |
| What is lost | Never gear. PvE costs time only. A PvP defeat costs a small part of unbanked Credits (5% of Credits above 500, max 300), which go to the winner under the reward rules |
| Banking | Credits above the 500 buffer are "on hand" and are banked in 3 s at any safehouse terminal; unbanked Credits are the only thing that can move in PvP |

### Anti-farming and anti-griefing

| Rule | Number |
| --- | --- |
| Rewards for defeating the same player | Pay on the first 2 wins in 30 minutes; zero after that |
| Level gap | No rewards if the target is 10 or more levels below you |
| Same-faction wins | 50% rewards, so friends cannot farm each other as easily |
| Alt farming | If account A beat B 3 times and B beat A 3 times within 60 minutes, both pairs' rewards go to zero and the pair is logged for review |
| Combat logging | Leaving within 15 s of PvP damage keeps the hero in the world for 10 s and counts as a defeat |
| Boss and event areas | PvP between flagged players continues but rewards for PvP inside a boss fight are halved, so nobody skips the boss to farm |
| Camping | The 5 s protection plus a random respawn point among 3 per safehouse |
| Reports | Report on every name plate; 3 reports from 3 different accounts in 10 minutes flags the account for review. Quick-mute on every plate |
| Exploits | Range, line of sight, cooldown and speed checked on the server for every ability (see Server architecture) |

### PvP rewards (small on purpose, so nobody feels forced)

Fame or Infamy +15 per win, Credits 40 + 2 x target level, no gear. A weekly PvP leaderboard gives cosmetics only.

## World, city generator and destruction budgets

A walkable round planet fights Roblox physics and cameras, so each planet is a large flat region that curves only visually. Every number here is a hypothesis for the M4 and M5 test places; the gate at M4 is that a phone holds 30+ fps flying across the whole map.

### Map layout

| Item | Value |
| --- | --- |
| Region | 4,800 x 4,800 studs, 48 x 48 tiles of 100 studs, ocean and a coast ring on the edge (2 tiles) |
| Hub | Brightharbor, tiles 16 to 31 on both axes (1,600 x 1,600), handcrafted and saved as one streamable model |
| Hub districts | Downtown (700 x 700, towers and rooftops, Beacon Tower HQ), the Docks (800 x 500, cranes, warehouses, the Foundry villain HQ), Old Town (600 x 600, narrow streets, clock tower) |
| Safehouses | 12 in the hub, 4 in the outskirts; each has a bank, loadout and respawn terminal |
| Fast-travel beacons | 12 rooftop and landmark beacons, discovered by touching |
| Flight ceiling | 600 studs (cloud layer at 500; a soft push back above). Orbit is Phase 3 |
| Landmarks at launch | Comet Crater (northeast, 400 x 400, forced PvP), Radio Hill (west, climbing and glide course), Old Quarry (south, boss arena for the second world boss) |
| Mission pockets | 7 sealed 400 x 400 areas at y = 3,000 studs, used by story missions for parties of up to 4; no PvP, no world scheduler inside |

### Procedural outskirts

The generator is deterministic. Seed = ISO year x 100 + ISO week. The same seed gives the same map on every server that week. The generator fills the 2,048 non-hub tiles with this pass order: terrain and coast, highways (every 6 tiles), local roads (every 3 tiles), zone fill, props.

| Zone | Where | Variants | Contents |
| --- | --- | --- | --- |
| Suburbs | Inner ring, 8 to 14 tiles from the hub edge | 12 | Houses, small shops, parks, fences (non-destructible except facade damage) |
| Farmland | Outer ring | 10 | Fields, barns, silos, windmills, tractors |
| Coast | Last 2 tiles | 4 | Beach, docks, lighthouse |
| Landmark tiles | Fixed positions | 3 | Comet Crater, Radio Hill, Old Quarry (hand-built, dropped into the grid) |

Rules: a tile is `{zone, variant, rotation}` in a packed 2-byte array, so the whole map is 4,608 bytes and can be compared across servers. Each tile creates 25 parts or fewer on average (merged meshes), about 51,000 parts for the outskirts. The server builds 40 tiles per frame in the background; tiles are visible to clients through StreamingEnabled. Players can join while the generator is still building: the hub is already there.

Test hash: after build, each server writes the SHA of the tile array to its log. M4 passes only when two servers with the same seed log the same hash.

### Streaming and device presets (Client)

| Setting | Phone low | Tablet and PC medium | High |
| --- | --- | --- | --- |
| Streaming target radius | 400 studs | 600 | 800 |
| Part budget in view | 6,000 | 12,000 | 20,000 |
| Debris pieces per device | 60 | 150 | 250 |
| Craters visible | 6 | 12 | 20 |
| Visible enemies drawn | 20 | 40 | 60 |
| Particle emitters per player | 3 | 3 | 5 |
| Shadows | Off | On | On |
| Players drawn at full detail | 12 | 20 | 30 |

The preset is picked from device memory and a 5 s frame-time test on first launch and can be changed in Settings. The server never depends on it.

### Destruction

Buildings are pre-split into 10 to 40 chunks with three states. The server stores only the state; the client creates all debris, so a collapse costs the server one number.

| State | Look | Trigger |
| --- | --- | --- |
| Intact | Whole | Start, or after repair |
| Damaged | Cracks, broken windows, 4 to 8 chunks fall away | 40% of structure HP lost |
| Collapsed | Rubble model, a dust cloud | 100% of structure HP lost |

| Rule | Number (tune) |
| --- | --- |
| Destructible buildings in the hub | 220 |
| Structure HP | Small (2 floors) 6,000; medium 10,000; tower 14,000 |
| Structure damage per hit | Ability field `structDmg`: Ground Slam 800, a heavy throw 1,200, supers 3,000, boss attacks 2,000 |
| Collapses at once per server | 3; a fourth wreck call is cut to Damaged |
| Collapse animation | 6 s on the client |
| Debris per device | Per the preset table above; extra chunks are skipped, not delayed |
| Craters | Decal for 30 s |
| Repair | 3 drones per district; Damaged buildings repair 180 s after the last hit, Collapsed after 240 s, one every 20 s per drone |
| State packing | 2 bits per building, 55 bytes for the hub; sent as a snapshot on join and as batched diffs at 2 Hz |
| Citizens | Max 60 server-owned citizens; they run to the nearest shelter before any collapse and are never shown hurt. Citizen incidents use "stuck" or "in danger", never injury |
| Cars and trams | 40 vehicles in the hub; flips are scripted arcs; reset 30 s later |
| Outskirts | Props and facade cracks only; no collapses |

Collapse cut: if M5 is behind, ship Intact and Damaged only, keep craters and flips (see Cut list).

## Opening, Act 1 story, quests, events and world boss

### The opening (all times Client unless noted)

The cinematic plays over loading and is skippable after 2 s. It is neutral so it works for heroes and villains: twenty years ago the Lumen Comet broke apart over the planet Veyra and gave ordinary people powers; some protected, some took; tonight the comet's core comes back and everyone wants it.

| Beat | Seconds | What the player sees |
| --- | --- | --- |
| 1 | 0 to 4 | Night sky, the comet breaking, a title card |
| 2 | 4 to 9 | Shards fall; a hero silhouette and a masked silhouette watch from two rooftops (neutral) |
| 3 | 9 to 14 | Brightharbor lights flicker; a huge shadow crosses the moon (Null's war-frame, shown from far) |
| 4 | 14 to 20 | Cut to the street; control is handed to the player |

### First 30 seconds and the playable disaster (0 to 3 minutes)

The pillar rule: a first-time player is moving and helping inside 30 seconds with no tutorial text.

| Time | What happens | What it teaches |
| --- | --- | --- |
| 0 to 5 s | The player stands in a plain Rookie suit on a rooftop at dusk; a shard strike shakes the street; one big Leap button pulses | Something is wrong and you can reach it |
| 5 to 15 s | Leap across to the next rooftop with a whoosh and a dust ring; Glide appears as a second pulsing button at the apex | Moving is fast and fun |
| 15 to 30 s | A tram car hangs off a broken rail. A pulsing Catch button; a tap holds the car and citizens climb out; cheers, +50 Renown pop | Helping pays |
| 30 to 90 s | Two Spark Drones attack; the Blast button appears; the first drone has 2 hits of health and never attacks back; the second attacks weakly | Powers are satisfying |
| 90 s to 2:30 | A glowing shard lands beside a trapped citizen. The choice appears with two big buttons: Save Her or Grab It | Choices matter; the side is chosen |
| 2:30 to 3:00 | Save: a rescue flight over the rooftops. Grab: an escape chase from drones over the Docks. Both end at Suit Up | Both sides are fun |

The only words on screen are verb buttons. Everything else is markers, sound and the mentor's voice (Old Beacon for heroes, the Velvet Paw for villains). The choice sets the creator's Hero or Villain, and the player can change it in the creator.

No-tutorial test: 5 first-timers stop the first drone within 30 seconds with no help. Fail the build if 1 of 5 needs help.

### Suit up and first mission (3 to 10 minutes)

- 3 to 6 min: the full creator opens (see Creator). A Create First button on the main menu skips the cinematic for returning players.
- 6 to 7 min: level 3 arrives from the disaster and the first mission rewards; Flight is granted with a one-time guided flight to the first beacon.
- 7 to 10 min: free patrol. A new account's first world boss starts within 8 minutes of joining (the boss clock clamps to 6 minutes for them); the mentor shows the first loadout slot and the first skill rank.

### Act 1: Shardfall (6 missions, 4-player pockets)

| Mission | Name | Time | Hero route | Villain route | Reward |
| --- | --- | --- | --- | --- | --- |
| 1 | Shardfall | 3 min | The playable disaster | Same | Rookie Trial pass, Level 3 |
| 2 | Hold the Line or Smash and Grab | 8 min | Defend 3 power stations in Downtown from drone waves | Steal 3 shard crates guarded by turrets | Rare piece, choice C1 |
| 3 | Signal Tower | 8 min | Climb the tower and restore the League signal, boss: Null Sentinel | Climb the tower and cut the League signal, same boss | Rare piece, 600 Renown |
| 4 | The Informant | 7 min | Meet a contact in Old Town; chase a Sneak Bot across rooftops | Meet the Velvet Paw's fence; chase a Sneak Bot | Choice C2, faction rep |
| 5 | Under the Docks | 10 min | A pocket dungeon: 3 rooms, a turret gauntlet, a shard vault | Same rooms; guards' lines differ | Choice C3, Rare piece |
| 6 | The War-Frame | 12 min | A 4-player boss of Null's war-frame with 3 phases | Same fight | Epic piece, finale cutscene; Act 1 grants 8 Skill Points in all (2 per choice plus 1 each for missions 1 and 6) |

Both routes use the same pockets and enemy data. Only the objective text, the NPC lines, the voice and the reward banner change, so there are 6 mission scripts and 12 data variants, not 12 missions.

### Act 1 choices (small and buildable)

Choices change a reward, a line of dialogue and one step of one mission, not the whole act. Each choice grants 2 Skill Points.

| Choice | Options | Effect |
| --- | --- | --- |
| C1 (mission 2) | Save the train, or chase the thief | Train: +100 City rep and a Rare gadget; thief: +100 route rep and an extra Credits bonus |
| C2 (mission 4) | Trust the informant, or test her | Trust: a shortcut in mission 5 and a lower chance of a trap; test: an extra enemy squad and an Epic crate chance of 10% |
| C3 (mission 5) | Spare the Sentinel core, or overload it | Spare: unlocks the Null Echo story perk (a small drone buddy); overload: a Credits and Renown bonus plus an arena effect in mission 6 |

Story perks live in the Journal. All choices can be replayed in the mission replay board at HQ for the first clear reward only once.

### Boss: Null War-Frame (mission 6)

36,000 HP at level 20, scaled by party median level. Phase 1 (100 to 66%): rockets and a ground sweep, the player destroys 2 shoulder cannons. Phase 2 (66 to 33%): it summons 6 Spark Drones, a shield that breaks with 3 hits to a weak point on the back. Phase 3 (33 to 0%): a floor-fire sweep and a charge-up laser the player can cover behind pillars. Defeat: the frame powers down and topples into parts. The reward is guaranteed even on a wipe-and-retry.

### Side quests (8 named arcs of 3 steps each)

| NPC | Arc | Reward |
| --- | --- | --- |
| Mayor Bellweather | Recover stolen city records, deliver a speech, escort a motorcade | Style: Mayor's Sash |
| Pip (a kid who wants to be a hero) | Fetch a helmet, spot 3 incidents, carry Pip over a gap | Emote: Salute |
| Maribel at the cafe | Her shop keeps getting wrecked: rebuild it, defend it, pick a menu | Credits and a cafe prop for HQ |
| Dock Boss Tamsin | Smuggler run, crate trace, a quiet chase | Style: Dock Coat |
| Professor Quill | Recover 3 shard readings, calibrate a beacon, fight a Sentinel | Rare piece |
| Iron Dee (a mechanic) | Fix a hero vehicle, test a gadget, race a drone | Gadget: Decoy |
| Skye (a news reporter) | Take photos, find a witness, broadcast | Photo frame style |
| Old Beacon | Three training drills | Skill Point |

The cut line is the first 4 (Mayor, Pip, Maribel, Old Beacon); the other four are Update 1.

### Radiant contracts (endless, server-generated)

Contracts come from the Contract Board at any safehouse. Each takes 2 to 6 minutes. The first 5 each day pay double, as a bonus rather than a penalty after.

| Contract | Goal | Level band | Base reward (L = zone level) |
| --- | --- | --- | --- |
| Drone sweep | Defeat 3 Drone squads | Zone | 40 + 4 L Credits, 60 + 5 L Renown |
| Rescue run | Carry 5 citizens to a safehouse | Zone | 36 + 3 L Credits, 50 + 5 L Renown |
| Shard recovery | Find 3 shards by radar | Zone | 50 + 4 L Credits |
| Escort | Walk a truck 600 studs | Zone | 44 + 4 L Credits |
| Vault job (villain) | Crack 2 vaults guarded by Turrets | Zone | 54 + 5 L Credits, +Infamy |
| Stakeout (hero) | Find and photograph 3 Sneak Bots | Zone | 40 + 4 L Credits, +Fame |

### Incidents (30 s to 2 min, spawned around each hero)

| Incident | What happens | Side |
| --- | --- | --- |
| Robot heist | 4 to 8 Burglar Bots at a shop | Hero |
| Tower fire | Smoke and flames, 3 citizens on balconies | Both |
| Runaway tram | A tram heads for a gap | Both |
| Falling sign | A billboard is about to drop | Both |
| Rooftop chase | A Velvet Paw bot runs across roofs | Both |
| Cat on a crane | Comedy rescue at the Docks | Both |
| Raid prep | Destroy drones that power the boss (each weakens the boss) | Both |
| Vault breach | A robot-guarded vault to crack | Villain |
| Shard crate | A crate guarded by 3 turrets | Villain |
| Comm sabotage | Disable a League relay with a timer | Villain |

In the Both incidents, villains play the same mechanics under a different banner ("Smoke cover", "Recover the shard") and still never hurt a citizen.

### Random events (one every 4 to 6 minutes, max 2 active)

| Event | What happens | Length |
| --- | --- | --- |
| Meteor shower | Shards fall in 6 spots; first to grab each gets a piece roll | 90 s |
| Robot rampage | A Brute Bot squad runs a district | 150 s |
| Tidal surge | Water rises at the coast; rescue 12 citizens | 120 s |
| Vault breach | A city vault opens; heroes alert, villains rush | 120 s |
| Train hijack | Stop or rob a train | 150 s |
| Blackout | A district goes dark; restore 4 generators | 180 s |

### World boss (every 20 to 30 minutes)

Two launch bosses alternate: Rustjaw Prime (a skyscraper-sized scrap-metal robot that lands in Downtown) and the Lumen Maw (a shard beast that comes up from the Old Quarry). Both are shared by heroes and villains. Flagged players can still fight each other, which is chaotic on purpose.

| Rule | Number (tune) |
| --- | --- |
| HP | 60,000 + 4,000 per participant within 600 studs at start, at level 20; scaled by median level of the server |
| Phases | 3 (66% and 33%), with weak points, one hazard per phase, shared bar |
| Contribution score | 50% damage share, 30% support (heals, shields, rescues, revives), 20% objectives (cannon and generator break) |
| Reward tiers | Participant at 10% of median contribution, Contributor in the top 50%, MVP top 3; a floor of 25% for late joiners |
| Rewards | Credits 150 to 400, Renown by tier, gear by the Drops table, a Rogues File page, the boss's cosmetic drops (1 in 20 shiny) |
| Lifespan | 8 minutes then it retreats; no defeat means no rewards, but a Retreat consolation of 25% Credits |

The MVP card shows the top 3 heroes with their costumes, ready to screenshot.

## Factions, Fame, Infamy and the villain route

A character is a Hero (the League) or a Villain (the Syndicate), chosen at creation and locked per character. Two character slots are free, so anyone can try both sides. Villains are mischief-makers in the comic-book sense: they steal shards and rob robot-guarded vaults, they sabotage hero tech and they fight heroes, but they never hurt citizens on screen.

### What differs by side

| Thing | Hero (League) | Villain (Syndicate) |
| --- | --- | --- |
| Mentor | Old Beacon | The Velvet Paw |
| HQ | Beacon Tower, Downtown | The Foundry, Docks |
| Name plate ring | Blue | Red |
| Reputation bar | Fame | Infamy |
| Own incidents | Robot heist, Stakeout | Vault breach, Shard crate, Comm sabotage |
| Mission text | Defend, restore, rescue | Steal, cut, escape |
| Night spawn rate | Normal | Villain-side incidents +30% at night |
| Powers, gear, classes, stats | Identical | Identical |

Balance rule: there is no side with a better power. The side only changes story text, cosmetics, mentor lines and which of the 10 incident types spawn as that side's own.

### Fame and Infamy

The bar is the same for both sides (called Fame for heroes, Infamy for villains).

| Source | Points |
| --- | --- |
| Incident clear | 5 |
| Citizen rescued | 2 (3 for villains, to reward the less-expected act) |
| Contract | 10 |
| Story mission | 40 |
| World boss participant, contributor, MVP | 20, 30, 50 |
| PvP win (reward rules apply) | 15 |

| Rank | Total points | Reward |
| --- | --- | --- |
| 1 | 0 | Starter title |
| 2 | 100 | Title and emote |
| 3 | 300 | Style piece |
| 4 | 700 | Title |
| 5 | 1,300 | Emblem frame and emote |
| 6 | 2,200 | Style piece |
| 7 | 3,500 | Title |
| 8 | 5,500 | Landing pose |
| 9 | 8,500 | Style piece |
| 10 | 13,000 | Gold name plate trim and title |

Phase 2 adds bounties on high-Infamy players and win-streak players; they are not built at launch and no player position is ever shown to others in Phase 1.

### Faction reputation

Three reputation tracks (the League, the Syndicate, the City) show in the Journal. Ranks 1 to 5 at 100, 300, 600, 1,000 and 1,500 points. Each rank of your own side gives +2% Renown on your side's incidents, up to +10%, and a style unlock. City rep comes from rescues and gives HQ prop unlocks. None of it gates content or stats.

## Creator, HQ, levels and Legacy

### Hero creator (about 120 pieces at launch)

The creator is a scene ("Who are you?") with a live hero. Pieces are accessories on a standard Roblox rig, not layered clothing (phone cost). Looks and stats are separate, so the whole catalog is available to any class.

| Tab | Pieces | Free starter | Loot-unlocked | Robux packs |
| --- | --- | --- | --- | --- |
| Suits | 14 | 5 | 5 | 4 |
| Capes | 12 | 3 | 5 | 4 |
| Masks and helmets | 16 | 5 | 6 | 5 |
| Gloves | 8 | 3 | 3 | 2 |
| Boots | 8 | 3 | 3 | 2 |
| Emblems | 40 | 8 | 20 | 12 |
| Auras | 6 | 0 | 4 | 2 |
| Flight trails | 8 | 2 | 4 | 2 |
| Voice-line packs (6 short sounds each) | 4 | 1 | 2 | 1 |
| Total | 116 | 30 | 52 | 34 |

Colors: 3 slots (primary, secondary, accent) from a fixed 24-color palette, saved as 3 small numbers. Hero name: pick a Title (12 choices such as Captain, Doctor, Storm, Iron) and a Noun (16 choices such as Falcon, Comet, Bolt, Raven) from wheels, so a hero is "Storm Falcon" with the Roblox username shown small below. Nothing is typed. The creator saves a look as a 32-byte record and 4 looks can be saved (4 mannequins at HQ).

A tester makes a hero in under 3 minutes.

### Character slots

2 free; slots 3 and 4 are 149 and 249 Robux (convenience, since the first 2 slots cover both sides). Gear and style unlocks are account-wide; level, skill points and reputation are per character.

### Levels

```
xpToNext(L) = round(100 x 1.12^(L - 1))
Cumulative XP to level 40 = about 68,400
```

Renown per source scales with zone level (see Economy) so level 40 takes about 20 to 25 hours across both sides' content.

| Level | Unlock |
| --- | --- |
| 1 | Leap, Glide, 2 skill slots, Credits and Renown |
| 3 | Flight, first guided flight |
| 4 | Contract Board, Rogues File |
| 5 | Skill slot 3 |
| 6 | Frost Rookie Trial |
| 8 | Super Speed style |
| 10 | Skill slot 4, Titan trial, PvP flag becomes available |
| 12 | Super Leap style |
| 14 | Pulse trial |
| 15 | Second loadout |
| 16 | Grapple Acrobat style |
| 20 | Super slot, Epic gear can drop |
| 30 | Legendary gear can drop |
| 40 | Level cap, Legacy available |

The PvP flag is locked below level 10 so new players are never ganked or confused.

### Hero HQ (Beacon Tower or the Foundry)

One HQ per side. Visiting is solo; friend visits come in Update 2.

| Room or feature | Level 1 | Upgrade |
| --- | --- | --- |
| Command table | Contracts, story replay, side quest log | No |
| Gizmo's shop | Base styles for Credits (500 to 3,000), Lumen Dust upgrade bench | No |
| Mannequins | 1 saved look | L2: 4 looks |
| Training room | A dummy with a DPS meter | L3: 4 dummies, a boss sim |
| Trophy wall | 3 trophies | L4: 12 trophies, MVP cards |
| Offline drones | Off | L5: on |
| Respec and class change | Yes | No |

HQ upgrade costs in Credits: 2,000, 5,000, 12,000, 25,000 and 50,000 for levels 2 to 6. Offline drones earn 2 Credits per minute at HQ level 5, rising to 10 at the last upgrade, for at most 8 hours (a tuning guess).

### Legacy rebirth

At level 40 a hero can retire to the Hall of Legends: the hero becomes a statue in HQ with its looks and stats, and the slot starts a new hero at level 1. The new hero keeps every unlocked style, set, title, Rogues File page and reputation. Each Legacy rank gives +10% Renown and a frame on the name plate, up to 5 ranks (+50%); beyond that only the frame cosmetic grows. Gear belongs to the account stash and can be equipped again as the new hero reaches its requirement (item level minus 5), so retiring does not delete progress. Stash cap 150 pieces, with salvage for the rest.

## Economy and monetization

One soft currency (Credits), one progression track (Renown), one crafting material (Lumen Dust), reputation tracks, and Robux for looks and conveniences. No trading. All numbers are tuning guesses and live in `Balance.Economy`.

### Currencies

| Currency | Sources | Sinks | Starting numbers |
| --- | --- | --- | --- |
| Credits | Incidents, rescues, contracts, missions, bosses, offline drones, PvP wins | Skill ranks, HQ upgrades, base styles, retune | About 1,800 per 30 minutes at level 10, about 3,800 at level 40 |
| Renown | Same actions | Level only; never spent | xpToNext = round(100 x 1.12^(L - 1)) |
| Lumen Dust | Salvage | Gear upgrades | Upgrade +10 on a Common costs 380 |
| Fame or Infamy | See the Fame table | Titles and styles; never spent | Rank 10 at 13,000 |
| Reputation | Missions, rescues | Perks; never spent | Rank 5 at 1,500 |
| Robux | Real purchase | Looks, slots, conveniences | See Revenue levers |

### Earn formulas (L = zone level)

| Action | Credits | Renown |
| --- | --- | --- |
| Incident clear | 20 + 1.5 L | 25 + 2 L |
| Rescue | 10 + 0.5 L | 15 + 1 L |
| Contract | See the contract table | 60 + 5 L |
| Story mission | 100 + 8 L | 200 + 10 L |
| World boss tiers | 150 / 250 / 400 | 400 + 15 L / 600 + 20 L / 900 + 25 L |
| Offline drones | 2 to 10 per minute, 8-hour cap | 0 |

Bonuses multiply, then round: friend boost (+10% per friend, max +30%), the first 5 contracts per day (x2), Legacy ranks (+10% each, max +50%), faction rank (+2% each, max +10%), the 2x pass (x2 Credits and Renown only). The maximum stack is capped at x4 so a bad config cannot run away. Rewards scale from the server's level, so a level 40 hero in a level 5 area earns the area's rewards, not a high-level reward.

### Sinks

| Sink | Cost |
| --- | --- |
| Skill rank (per skill) | 100, 250, 600, 1,400, 3,200 (5,550 total); supers 300, 900, 2,400 |
| A fully ranked 5-skill build | About 35,000 Credits, about 12 to 15 hours of play |
| Base styles | 500 to 3,000 each, 40 styles at launch |
| HQ levels | 2,000, 5,000, 12,000, 25,000, 50,000 |
| Retune | 800 x tier mult |
| Respec, loadout swap, fast travel, class change | Free |

### Revenue levers

Ranked by expected value against effort. Prices are guesses in Robux to test. Nothing here changes stats, loot, Lumen Dust, ranks or PvP outcome.

| Rank | Lever | Price (tune) | Effort | Launch |
| --- | --- | --- | --- | --- |
| 1 | Costume packs (5 launch packs, about 7 pieces each, 34 pieces in all) | 149, 199, 249, 299, 399 | M | Yes |
| 2 | Starter pack, shown once after the first world boss, easy to dismiss: a cape, a suit color, an emote | 79 (test 49 and 99) | S | Yes |
| 3 | Season pass with a free track and a costume track (28 tiers, 5 weeks, the new power set is free) | 399 | M | Update 2 |
| 4 | Effect colors and flight trails (10 at launch) | 49 to 199 | S | Yes |
| 5 | Quick Swap pass (change loadout anywhere outside combat) | 149 | S | Yes |
| 6 | 2x Credits and Renown pass (earned Credits and Renown only; not Lumen Dust, gear, Fame or PvP rewards) | 249 | S | Yes |
| 7 | Emotes and landing poses (12 at launch) | 25 to 99 | S | Yes |
| 8 | Character slots 3 and 4 | 149, 249 | S | Yes |
| 9 | Private servers | Per Roblox rules (verify) | M | Yes |
| 10 | Premium-friendly design (long sessions, cosmetic perks only) | n/a | S | Yes |
| 11 | Rewarded video ads | n/a | L | Not at launch |

A/B tests, one change per update: starter pack price (49, 79, 99); when it appears (after boss 1 or boss 2); pack size; shop button wording. Keep a log of what changed and the result.

### Pay-to-win check (all must stay true)

- No Robux item adds Might, Vitality, Focus, Precision, Resolve, gear score, a skill point, a loot roll or a faster boss damage.
- The 2x pass is earned-only and PvP rewards are small, so it cannot buy a PvP result.
- Quick Swap only moves a free action out of safehouses.
- If players call the 2x pass pay-to-win, soften it to x1.5 or drop it; do not hide it.

### Starting revenue model (unverified; check the current DevEx rate and fees)

| Scenario | Daily players | Monthly uniques | Payer conversion | Average spend per payer | Estimated earned Robux | Rough USD |
| --- | --- | --- | --- | --- | --- | --- |
| Slow | 500 | 6,000 | 1.5% | 250 | 15,750 | about $55 |
| Base | 1,500 | 18,000 | 2% | 300 | 75,600 | about $265 |
| Strong | 4,000 | 48,000 | 3% | 350 | 352,800 | about $1,235 |

The model uses 70% of spend as earned Robux and $0.0035 per earned Robux. The Capeline goal in the design doc is $200 to $700 per month by month 3, so the Base row is the realistic target and the Strong row is the stretch.

## Screens and UI

Phone first: tap targets at least 48 px, a 16 px safe area, nothing important in the bottom 80 px right (the flight pad). All screens reuse the shared UI kit. Every screen has loading, empty and error states, and every remote call has a pending state under 150 ms.

| Screen | Opens from | Shows | Buttons and rules |
| --- | --- | --- | --- |
| Main menu | Join | Create First, Play, Settings | Create First skips the cinematic for returning players |
| Opening HUD | New account | Only verb buttons (Leap, Glide, Catch, Blast, Save Her, Grab It) | No other text; skip cinematic after 2 s |
| Creator | After the choice | 9 tabs, live hero, 3 color slots, title and noun wheels, Hero or Villain toggle, class and set pickers | Done needs a title and noun and a class; Randomize; saves on Done via `Hero.Create` |
| Main HUD | Always | Health bar, stamina ring, 4 skill buttons plus basic, super button, movement button, Renown bar with next unlock silhouette, radar with incident markers, world clock, boss countdown, ping wheel | Cooldown sweeps; reduce-flashing mode; left-handed mirror |
| Map | M or tap radar | Hub and outskirts, beacons, safehouses, incidents, boss, Comet Crater, party | Tap a marker to auto-fly; fast travel to beacons |
| Loadout and Skills | HQ or safehouse | Class, set tabs, 8 abilities per set, rank dots, mod picks at rank 3, budget meter (52 cap), loadouts 1 and 2 | Rank up needs Skill Point and Credits; respec free with a 10 min cooldown; swap needs a safehouse unless Quick Swap |
| Hero card and Gear | I | Gear score, 8 slots, stats breakdown, stash grid (150) | Equip, Salvage, filters, compare tooltip |
| Gear detail | Tap a piece | Stats, tier, set, perk, upgrade bar +1 to +10, Dust cost | Upgrade, Retune, Salvage |
| Style Collection | From Hero card | Unlocked styles by slot, a Show Style picker | Apply is free |
| Command table | HQ | Contract Board, story replay, side quest log | Accept up to 3 contracts, abandon free |
| Gizmo's shop | HQ | Base styles for Credits, HQ upgrades | Buy with Credits only |
| Robux Shop | Menu | Tabs: Packs, Effects, Emotes, Passes, Slots; fixed prices and a preview on the hero | Only in HQ, safehouses and the menu, never mid-fight; a prompt shows after a purchase |
| Journal | J | Story steps with one pinned, choices made, faction rep, story perks | Pin, track on map |
| Rogues File | Journal | Every enemy and villain with an outline for unbeaten ones | A gold page for beating a boss at high difficulty |
| Fame and Rep | Hero card | Fame bar, ranks, titles, three reputation tracks | Equip title |
| Boss HUD | Boss starts | Shared health bar, phase pips, your contribution meter, countdown | MVP card on defeat, 5 s count-up skippable |
| Downed overlay | PvE health 0 | Crawl, ping, 10 s timer, Give Up | Revive progress ring for helpers |
| Respawn | Defeated | Safehouse choice list, 5 s timer | Choose Loadout button |
| Squad | Players list | Invite, 4 slots, ready ping, squad emblem | Leave any time |
| Players list | Tab | Roblox default list plus ring color, side, level, flag state | Quick-mute, Report |
| Settings | Menu | Accessibility, graphics preset, controls, audio, left-handed, voice off by default | Reduce flashing, text size 100% to 160% |
| Photo Mode | HQ or P | Hide UI, pose wheel (8 poses), time of day lock, backdrop frame | Save is a normal screenshot; nothing is recorded |
| Safehouse terminal | Safehouse | Bank Credits, loadout swap, class change, Contract Board shortcut | Bank takes 3 s |
| Loot Info | Any loot panel | The drop odds table from this spec | Read only |
| Mission pocket HUD | Mission | Party list, objectives, Leave | Leave returns you to the nearest safehouse |

UI numbers: HUD buttons 56 px, safe area 16 px; cooldown icons show seconds above 3 s and only a sweep below; the Renown bar is 12 px high; text 14 px minimum. A number pop appears at the hit point for 0.5 s and is capped at 10 per second per player.

## Data model and save rules

Profiles use the shared Ragdoll Rides saving package: one DataStore key per player, session locking, a version number and migrations. Target size 60 KB per profile, hard cap 400 KB (the DataStore limit is 4 MB). Autosave every 120 s and on level up, gear change, quest turn-in, choice, purchase and leave. Server close saves everyone with a 4 s deadline.

### Profile (`CapelineProfile_v1`, key `P_<userId>`)

| Field | Type | Notes |
| --- | --- | --- |
| version | int | Migrations run on load |
| stash | array of Piece, max 150 | Account-wide gear (see Piece record) |
| styles | bitset 512 | Unlocked styles, one bit each |
| emotes, titles, rogues | bitsets | One bit per item |
| currency | `{credits, banked, dust}` | Credits on hand are the PvP-lootable part; banked are safe |
| pity | `{epic, legendary}` | Counters from the Drops table |
| characters | array of Character, max 4 | 2 free, slots 3 and 4 by gamepass flags |
| purchases | `{passes, receipts[50]}` | Idempotent by receipt id |
| settings | table | Graphics preset, text size, left-handed, reduce flashing, mute list |
| daily | `{day, contractsDone}` | Resets at 00:00 UTC |
| seen | bitset | Tutorial and unlock flags |
| stats | table | Playtime, bosses joined, rescues, wins, for analytics only |

### Character

| Field | Type | Notes |
| --- | --- | --- |
| side | enum | hero or villain |
| classId | enum | bruiser, blaster, speedster, controller |
| level, xp | int | Level 1 to 40 |
| skillPoints | int | Unspent |
| ranks | map abilityId to 0..5 | At most 40 entries; mods stored as `modPick` per ability at rank 3 |
| loadouts | array of 2 | `{skills[4], superId, moveStyle}` |
| equipment | array of 8 | Piece ids or nil |
| looks | array of 4 | Each is the 116-bit piece list plus 3 colors |
| titleId, nounId | int | Name wheels |
| fame, rep | ints | Fame, three reputation tracks |
| hq | `{level, unlocks}` |  |
| legacy | int | 0 to 5 counts toward the bonus |
| story | `{act, flags, choices}` | Bitset and 3 choice values |
| contracts | array of up to 3 | Accepted and progress |
| lastSafehouse | int | Respawn point |

### Piece record (about 24 bytes)

`id` (u32), `slotType` (u8), `tier` (u8), `ilvl` (u8), `up` (u8, 0 to 10), `main` (u16), `bonus1`, `bonus2` (type u8 + value u16 each), `setId` (u8), `perkId` (u8), `styleId` (u16), `retunes` (u8), `seed` (u16 for display-only roll variety). A full stash is about 3.6 KB.

### Server-side tables (`Balance.*`, not saved)

Abilities, Mods, Classes, Enemies, Incidents, Contracts, Events, Boss, Gear, Drops, Sets, Perks, Economy, Levels, Fame, Shop. Each has a version. The server fetches the latest from a DataStore key `Balance_v<N>` at boot, falls back to the bundled copy on error, and logs the version in analytics. One content update can change numbers without a client update. The client never receives formulas; it receives only the values it displays.

### Global data

| Store | Use | Write rate |
| --- | --- | --- |
| `Weekly_<week>` ordered stores | Boss MVP count, rescues, PvP wins (cosmetic leaderboards) | Batched every 5 minutes per server |
| `Balance_v<N>` | Live tuning | Manual |
| Receipts | Part of the profile |  |

The weekly seed needs no store; it is derived from the date.

## Remote events

C2S is client to server, S2C is server to client. Anything not listed does not cross the network. Every C2S remote is validated on the server and rate limited per player; a failed validation counts a strike (see Anti-exploit). All remotes carry compact tables of numbers and ids, never strings except filtered preset ids.

| Remote | Dir | Payload | Server validation | Rate |
| --- | --- | --- | --- | --- |
| `Combat.Use` | C2S | abilityId, aimDir, targetHint, seq | Equipped, cooldown, range, line of sight, state, resources | 12/s |
| `Combat.Result` | S2C | hits\[\], crit flags, effectIds | n/a (sent to players within 150 studs, 10 Hz batch) | 10/s |
| `Combat.Cancel` | C2S | seq | Own channel only | 4/s |
| `Move.Boost` | C2S | on/off | Stamina, style is Flight | 4/s |
| `Move.Style` | C2S | styleId | Unlocked, at safehouse unless Quick Swap | 1/2s |
| `Move.FastTravel` | C2S | beaconId | Discovered, out of combat, cooldown | 1/20s |
| `Move.Correct` | S2C | position | Sent when a speed or position check fails | n/a |
| `Flag.Set` | C2S | on | Level 10 or more, not in safe area, not in Crater when turning off, 60 s rule | 1/5s |
| `Flag.State` | S2C | userId, on, ringColor | n/a | on change |
| `Hero.Create` | C2S | side, classId, setId, look, colors, titleId, nounId | Catalog ids exist, owned or free, slot free | 1/10s |
| `Hero.Select` | C2S | slot | Slot owned | 1/5s |
| `Hero.Loadout` | C2S | index, skills\[4\], superId, moveStyle | Points cap 52, unlocked, location rule | 2/s |
| `Skills.Rank` | C2S | abilityId | Points and Credits available, rank < 5 | 4/s |
| `Skills.Mod` | C2S | abilityId, pick | Rank 3, valid pick | 2/s |
| `Skills.Respec` | C2S | none | At HQ or safehouse, cooldown | 1/10 min |
| `Gear.Equip` | C2S | pieceId, slot | Owned, level requirement | 4/s |
| `Gear.Upgrade` | C2S | pieceId | Dust available, up < 10 | 4/s |
| `Gear.Salvage` | C2S | pieceIds\[\] (max 20) | Owned, not equipped | 1/s |
| `Gear.Retune` | C2S | pieceId, bonusIndex | Credits, retunes < 3 | 1/s |
| `Style.Apply` | C2S | slot, styleId | Unlocked | 4/s |
| `Bank.Deposit` | C2S | none | At a safehouse terminal, stays 3 s | 1/s |
| `Incident.Spawn` | S2C | id, templateId, position, side | n/a | event |
| `Incident.Update` | S2C | id, progress, state | n/a | 2/s |
| `Rescue.Pick` | C2S | citizenId | Range 12, state stuck, not already carried | 4/s |
| `Rescue.Drop` | C2S | zoneId | In a safe zone | 4/s |
| `Contract.Accept` | C2S | contractId | Board at safehouse, max 3 | 2/s |
| `Contract.Abandon` | C2S | contractId | Owned | 1/s |
| `Contract.Update` | S2C | contractId, progress | n/a | 2/s |
| `Mission.Enter` | C2S | missionId, partyId | Level, act, party size 4 or less, free pocket | 1/5s |
| `Mission.Leave` | C2S | none | In pocket | 1/5s |
| `Mission.State` | S2C | objective, progress, phase | n/a | 2/s |
| `Choice.Pick` | C2S | choiceId, option | Valid choice and unpicked | 1/s |
| `Boss.State` | S2C | bossId, hp, phase, countdown | n/a | 2/s |
| `Boss.Contribution` | S2C | score, tier | n/a | 1/s |
| `Boss.Result` | S2C | mvp\[3\], rewards | n/a | event |
| `Event.State` | S2C | eventId, phase | n/a | event |
| `Building.Snapshot` | S2C | packed bytes | n/a | on join |
| `Building.Diff` | S2C | ids and states | n/a | 2/s |
| `World.Clock` | S2C | time, seed | n/a | on join, then every 60 s |
| `Squad.Invite`, `Squad.Accept`, `Squad.Leave` | C2S | userId or squadId | Size 4, not in pocket | 1/s |
| `Squad.State` | S2C | members | n/a | on change |
| `Revive.Start` | C2S | targetUserId | Range 8, target Downed | 2/s |
| `Down.GiveUp` | C2S | none | Own Downed | 1/s |
| `Respawn.Choose` | C2S | safehouseId | Discovered | 1/s |
| `Combo.Fire` | S2C | comboId, position | n/a | event |
| `Shop.Buy` | C2S | itemId | Credits items only; Robux items use Marketplace | 2/s |
| `Shop.Granted` | S2C | itemId | n/a | event |
| `Ping.Place` | C2S | kind, position | Range and count | 2/s |
| `Report.Player` | C2S | userId, reasonId | One per target per 10 min | 1/10s |
| `Settings.Set` | C2S | key, value | Valid key | 2/s |
| `Profile.Sync` | S2C | partial profile | n/a | on change, batched |
| `Toast` | S2C | messageId, args | n/a | event |

The client never sends damage, rewards, positions of enemies, building states or loot results. The server sends a reward summary after it has already applied it.

## Server architecture, performance budgets and anti-exploit

### Services

| Service | Owns | Reuses |
| --- | --- | --- |
| `Boot` | Balance fetch, seed, service start order | Shared bootstrap |
| `Profiles` | Load, lock, save, migrate | Ragdoll Rides saving package |
| `WorldClock` | Day and night, schedulers | n/a |
| `TileGenerator` | Seeded outskirts, hash log | n/a |
| `Buildings` | Structure HP, states, repair drones, diffs | n/a |
| `Incidents`, `Contracts`, `Events` | Spawners and templates | Hive Hold wave spawner |
| `Enemies` | AI state machines, caps | Hive Hold enemy AI |
| `Combat` | Hit resolution, lag rewind, damage | Hive Hold hit feedback |
| `Abilities` | Cooldowns, ranks, mods, budget check | Co-op survivor upgrade picks |
| `Boss` | Phases, contribution, rewards | Hive Hold boss framework |
| `Missions` | Pockets, parties, choices | n/a |
| `Loot`, `Gear`, `Economy` | Rolls, pity, Dust, Credits, bank | Shared economy helpers |
| `Flag` | PvP flag and rules | n/a |
| `Squads` | Squads and boosts | Shared |
| `Shop` | Marketplace receipts and grants | Ragdoll Rides shop package |
| `Analytics` | Event schema and sampling | Shared AnalyticsService |
| `Guard` | Anti-exploit checks and strikes | Shared |

Every service reads from `Balance.*`; none contains a tuning number in code.

### Performance budgets (verify at M4 before building more)

| Budget | Target |
| --- | --- |
| Server frame at 30 players | 16 ms total, scripts 8 ms: enemies 2.5, combat 1.5, buildings 0.5, schedulers 0.5, replication 1.5, other 1.5 |
| Enemies alive | 90 per server, 6 attacking one hero, 40 AI updates per frame |
| Server network | 20 KB/s per player average; combat results only to players within 150 studs; building diffs at 2 Hz |
| Server memory | Under 2.5 GB at 30 players and a full map (verify the current limit) |
| Client frame | 30+ fps on a mid-range phone at the low preset flying across the map and fighting 20 enemies |
| Client memory | Under 1.5 GB on phones (verify) |
| Join to control | Under 10 s for a new player on a phone, under 6 s for a returning player |
| Server boot | Hub ready 2 s, outskirts 20 s |
| Parts | Hub 55,000; outskirts 51,000; mission pocket 4,000 each |
| Gate | If 30 players fail on phones, set the cap to 24, then 20, and keep the world; do not remove destruction first |

### Anti-exploit checks (Server)

A strike is a counted flag. 3 strikes in 10 minutes kicks the player with a generic message and logs the strike kind. Repeated kicks go to a manual review queue; there is no automatic ban.

| Check | Rule |
| --- | --- |
| Speed and teleport | Position delta over 0.1 s must not exceed the style speed cap x 1.15; fast travel and mission enter are the only allowed jumps |
| Flight | Flight needs the unlocked style; boost drains stamina on the server |
| Cooldowns | The server owns every cooldown with 100 ms leeway |
| Range and line of sight | Checked on the server position rewound by at most 150 ms |
| Damage and rewards | Computed on the server only; clients never send numbers |
| Drops | Rolled on the server, written to the stash, then synced |
| Purchases | Receipts are idempotent; Robux items grant only after ProcessReceipt returns |
| Flag | Read at the moment of every hit |
| Remotes | Rate limits in the Remotes table, payload type checks, rejection of NaN and inf, and payload size caps |
| Pocket access | Only the party's own pocket; party size 4 |
| Duplication | Equip and salvage use a transaction lock per profile; salvage of an equipped piece is rejected |
| Combat logging | See PvP rules |
| Reports | 3 reports from 3 accounts in 10 minutes flags the account |

## Audio, VFX, juice and accessibility

Sounds come from free Creator Store audio or are generated; check licenses. VFX use built-in emitters capped at 3 per player and about 20 particles each, and the reduce-flashing setting turns off flashes, shake and hit-pause. Every sound has a visual cue.

| Action | Sound | Motion | Visual feedback | Extra |
| --- | --- | --- | --- | --- |
| Leap | Charge hum then whoosh | Crouch, big arc | Dust ring | FOV widens 6% |
| Land | Heavy thud | Hero landing pose | Dust ring and a crack decal for 30 s | 0.1 s shake, short vibration |
| Glide | Soft air | Arms out | Faint trail | None |
| Fly cruise | Wind that rises with speed | Body leans into turns | Speed lines at boost | FOV stretch at boost |
| Boost on | Burst | Lean forward | Trail in your color | Stamina ring glows |
| Basic attack | Zap, punch or crackle by set | Quick strike | Hit flash on the enemy | 0.03 s hit-pause, number pop |
| Skill cast | Charge and release by set | Cast pose | Colored shape | Button pulse |
| Super | Big charge-up and boom | Hero glows | Shockwave ring in your color | 0.15 s hit-pause, screen punch |
| Crit | Higher ping | Number scales 1.5x | Gold number | 0.05 s pause |
| Enemy defeated | Pop and clatter | Parts fly | Sparks fade in 2 s | Credit coin burst |
| Citizen rescued | Cheer and chime | Hug or high-five | Safe zone glow | Renown pop |
| Incident cleared | Short fanfare | Pose | Medal stamp bronze, silver, gold | District meter pulse |
| Collapse | Rumble | 6 s dust and chunks | Dust plume | Camera rumble 0.3 s at under 80 studs |
| Crater | Crunch | Chunks bounce | Decal for 30 s | None |
| Clash freeze | Impact boom | Both freeze 0.3 s | Shockwave ring | Camera push 8% |
| Vehicle flip | Metal whoomp | 1 s arc | Dust | None |
| Downed | Muffled heartbeat | Hero kneels | Grey edge, pulse ring | Help ping button |
| Revive | Rising chime | Hero stands | Gold ring | +Renown for the helper |
| PvP flag on | Short horn | Ring grows | Ring and tag | None |
| Level up | Rising bell | Hero glows | Level badge spins | Silhouette of next unlock lights |
| Skill rank | Click and chime | Node fills | Icon glows | UI bounce |
| Gear drop | Item chime by tier | Item pops | Tier color beam | Legendary has a second chime |
| World boss warning | Siren and deep horn | Sky darkens | Red edge tint | Banner |
| Boss phase | Roar | Boss rears | Phase pips flip | Camera shake 0.4 s |
| Boss defeated | Fireworks | Boss topples into parts | City lights return | MVP card |
| Team-up combo | Chord | Both glow | Combo ring | Bonus Renown pop |
| Purchase | Soft bell | Item spins | NEW badge | None |
| Photo | Shutter | Hero pose | Flash only if reduce flashing is off | None |
| Fast travel | Whoosh | 3 s flight | Streaks | Skip button |
| Respawn | Rising hum | Rises | Protect shield ring for 5 s | None |
| Contract done | Chime | Stamp | Reward banner | None |

### Music

Three loops: city patrol (day and night versions), boss theme, victory sting. Music ducks 40% for the boss siren and voices.

### Accessibility

- Text size 100% to 160%, colorblind-safe markers (shapes plus color: circle for incident, diamond for boss, triangle for danger), reduce flashing, left-handed layout, controller support.
- Auto-aim on phones, optional tap-to-fly-to-marker, one-hand flight mode (right thumb only with auto-turn).
- No flash faster than 3 per second. Screen shake and hit-pause off in reduce-flashing mode.
- All voice lines have a subtitle icon; Roblox's own chat filter handles all text; voice chat only if Roblox offers it and is off by default.
- Colorblind PvP rings use a different shape per side (round for League, squared for Syndicate) in addition to blue and red.

## Art and assets

No paid artist. Creator Store models are restyled to one palette, simple parts fill gaps, and textures, icons, emblems and concept art are generated and cleaned up. Check every license before use. Original characters only (Old Beacon, the Velvet Paw, Gizmo, Sovereign Null, Rustjaw Prime, the Lumen Maw and the rest below); nothing from other games or comics.

| Category | Asset | Count | Source | Milestone |
| --- | --- | --- | --- | --- |
| City | Kit buildings, rooftops, roads, bridges, cranes | 35 | Simple stylized parts built in Studio, each pre-split into 10 to 40 chunks by the Chunker tool | M1 (greybox), M5 |
| City | Hub districts assembled from the kit (Downtown, Docks, Old Town) | 3 | Kit pieces and 6 hand-built landmarks | M1 to M5 |
| City | Outskirts tile variants (suburb 12, farm 10, coast 4, roads 6) | 32 | Kit pieces in simple parts | M4 |
| City | Landmarks: Comet Crater, Radio Hill, Old Quarry | 3 | Hand-built | M4 |
| City | Street props: cars, trams, signs, benches, crates | 40 | Creator Store, restyled to one palette; cars carry no real brands | M1 to M5 |
| City | Mission pockets: power station, tower interior, dock vault, war-frame arena | 4 interiors for 7 pockets | Simple parts | M7 |
| Enemies | Burglar, Sneak, Brute, Spark Drone, Turret, Null Sentinel | 6 | Simple parts with tweens | M2 |
| Bosses | Rustjaw Prime, Lumen Maw, Null War-Frame | 3 | Large simple-part rigs with 3 phase states, weak points and parts that fall away | M6, M7 |
| Characters | Old Beacon, the Velvet Paw, Gizmo, and 7 side quest NPCs | 10 | Standard bodies and accessories | M7 |
| Characters | Citizens | 6 color sets | Standard bodies | M5 |
| Hero | Suits, capes, masks and helmets, gloves, boots | 58 | Accessories from simple parts with generated textures; capes are small meshes with a sway tween | M9 |
| Hero | Emblems (original, flat) | 40 | Generated, hand-cleaned in one style; none resembles a famous symbol | M9 |
| Hero | Auras and flight trails | 14 | Built-in emitters and trails | M9 |
| Hero | Voice-line packs | 4 packs of 6 | Generated or free-licensed clips | M11 |
| Powers | Ability effect presets (basic plus 7 per set) | 32 | Built-in emitters and beams; 3 emitters on screen per player, about 20 particles each | M2 |
| Powers | Super effects (large rings and domes) | 4 | Meshes and emitters | M2 |
| Juice | Dust ring, crack decal, coin burst, confetti, medal stamp, collapse dust, shockwave ring | 10 | Emitters and UI tweens | M11 |
| Textures | Windows, brick, roads, grass, rubble, sky, decals | 24 | AI-assisted, tiled and cleaned | M1 to M5 |
| UI | Screens listed in Screens and UI | 26 | UI editor shapes plus generated icons in one style | M2 to M10 |
| Icons | Abilities, gear slots, tier frames, styles | 120 | Generated, cropped to one style | M2 to M9 |
| Animation | Leap, land, glide, fly lean, attack sets, cast poses, carry, cheer, downed, revive, emotes | 40 | Free Roblox animations plus tweens, poses made in the animation editor | M1 to M9 |
| Audio | Sound effects | 110 | Free-licensed Creator Store audio | M11 |
| Audio | Music loops | 3 | Free-licensed tracks | M11 |
| Marketing | Concept art, 3 icon variants, 3 thumbnails | 9 | Generated, hand-edited | M12 |

### Style guide (one page, written in M1)

Tone is the middle ground: a grounded comic-book city. Warm evening skies and cool neon at night, muted building colors with saturated hero colors so players pop against the city, clean shapes, no gore, nothing scary. Heroes read at phone size from a 3/4 camera: strong silhouettes, a color on the cape and emblem, no more than 6 colors per costume. Villain gear uses the same shapes with a darker palette so the look is a choice, not a different art quality. No text on any model except UI.

### Technical art rules

- Kit pieces: 800 triangles or fewer; each chunk is a part or a small mesh with a pivot at its base. Hero accessories: 400 triangles or fewer; capes 300 or fewer.
- One material per piece with a palette id so recolors change color, not mesh.
- Each destructible building has an intact model, a damaged model (chunks removed and a crack texture), and a rubble model sharing a pivot.
- Effects use built-in emitters and beams only; no custom shader or actor-per-particle systems.
- Every model has a licensed-source field in the asset sheet.

## Analytics and KPIs

All events go through the shared AnalyticsService with a schema check and 100% sampling at launch (reduced to 20% for combat events if volume is high). Event names are lowercase with underscores. No names, chat or free text ever appear; user ids are hashed by the shared service.

### Funnels

| Funnel | Steps |
| --- | --- |
| Opening | session\_start, first\_leap, first\_catch, first\_blast, choice\_made, creator\_open, creator\_done, first\_incident, level\_3, first\_boss\_join, first\_boss\_done, d1\_return |
| Combat | skill\_cast, skill\_rank, loadout\_swap, gear\_equip, gear\_upgrade, set\_bonus\_active |
| PvP | flag\_on, first\_pvp\_hit, pvp\_win, pvp\_loss, flag\_off |
| Story | mission\_start, choice\_pick, mission\_done, act\_done |
| Purchase | shop\_open, shop\_view\_item, shop\_buy\_prompt, shop\_buy\_ok |

### Custom events

| Event | Fields |
| --- | --- |
| session\_start | platform, device class, new or returning, side, level |
| first\_leap, first\_catch, first\_blast | seconds since join |
| choice\_made, choice\_pick | choiceId, option |
| creator\_done | seconds in creator, class, side, set |
| incident\_done | templateId, seconds, medal, participants |
| contract\_done | contractType, seconds, daily bonus |
| skill\_cast | abilityId, hit count (sampled) |
| skill\_rank | abilityId, rank |
| level\_up | level, seconds in session, total playtime |
| gear\_drop | tier, source, ilvl |
| gear\_upgrade | pieceTier, new level, dust |
| boss\_join | bossId, level, participants |
| boss\_done | bossId, tier, contribution, defeated or retreated |
| flag\_on, flag\_off | location, level |
| pvp\_hit, pvp\_win | attackerLevel, targetLevel, zone, rewards paid |
| defeat | cause (pve, pvp, boss), level |
| downed | seconds, revived or gave up |
| fast\_travel | beaconId, skipped |
| mission\_start, mission\_done | missionId, party size, seconds |
| report\_player | reasonId |
| anti\_exploit\_flag | kind, strikes |
| purchase | itemId, robux, kind |
| perf\_sample | device class, fps median, fps p5, memory, players, preset (every 60 s, sampled 10%) |
| leave | state, seconds in session |

### KPI targets (starting guesses, revise after real data)

| KPI | Target | Why |
| --- | --- | --- |
| Opening completion (first\_blast within 30 s) | 85% | The pillar |
| Creator completion | 90% of those who open it | Not too deep |
| Day-1 retention | 25% or more | Healthy for a big game |
| Day-7 retention | 8% or more | Long-term loop works |
| Average session | 25 minutes or more with at least 1 boss | Matches design |
| Boss participation | 60% of sessions over 15 minutes | The shared moment |
| Payer conversion | 1.5 to 3% of players per month | Revenue goal |
| PvP flag-on rate | 10 to 25% of sessions; alert above 40% | Opt-in stays opt-in |
| PvP reports per 1,000 sessions | Under 5 | Safety |
| Phone fps median | 30 or more | Playable |
| Crash-free sessions | 99% or more | Trust |
| Server fill | Average over 12 of 30 players | Feels alive |
| Capeline share of income goal | $200 to $700 per month by month 3 | The goal |

Kill or scale after 8 weeks of live play: scale when retention is met and revenue rises toward the lower end of the goal; one 4-week fix sprint on a single weak number if retention is near target but revenue is under half; pause and keep light maintenance if day-1 retention stays under 15% or monthly revenue is under about $50 after two fix cycles.

## Test checklists

Each list is run at its milestone and again at M12. A box ticked means a person ran it and wrote the result in the build log.

### First 30 seconds and opening (M7)

- [ ] 5 first-time testers stop the first drone within 30 seconds with no help; fail the build if 1 of 5 needs help.
- [ ] The only text on screen in the first 3 minutes is the verb buttons.
- [ ] Both choices (Save Her, Grab It) lead to Suit Up within 3:00 and set the creator side.
- [ ] A tester makes a hero in under 3 minutes and the look shows on other players' screens.
- [ ] Skipping the cinematic does not skip control hand-off or the first incident.

### Movement and combat (M1, M2)

- [ ] 4 of 5 testers say flying and hitting feel good on a phone.
- [ ] 30+ fps on a mid-range phone flying across the whole map at boost and fighting 20 enemies.
- [ ] Every class can solo a contract and has a clear role in a 4-player test; a Bruiser never out-damages a Blaster and a Blaster never out-tanks a Bruiser.
- [ ] No loadout can exceed 52 skill points, tested by sending forged `Hero.Loadout` remotes.
- [ ] Time to defeat at equal gear in PvP is 8 to 14 seconds; in PvE a Burglar Bot at level 10 takes 2 to 3 seconds.
- [ ] The server rejects a cooldown ignored by 200 ms, and accepts one ignored by 50 ms.

### Gear, loot and saves (M3)

- [ ] Every source in the Drops table drops at its listed odds across 10,000 simulated rolls (within 1% of the table).
- [ ] Pity triggers on the 5th boss participation without an Epic and the 15th Legendary roll.
- [ ] A tester wears any look over any gear; salvaging an equipped piece is rejected.
- [ ] Rejoin restores gear, ranks, styles, level, choices and unspent points; a second server cannot open the same profile.
- [ ] A forced server crash loses at most 120 s of progress.

### World and destruction (M4, M5)

- [ ] Two servers with the same seed log the same tile array hash.
- [ ] A full region streams at 30+ fps on a phone; server boot to open is under 20 s.
- [ ] 30 simulated players (bots) in one server hold the 16 ms server frame for 10 minutes.
- [ ] 10 players wreck a block for 10 minutes with no server spike over 50 ms and 30+ fps on phones.
- [ ] A 4th simultaneous collapse is cut to Damaged; every building repairs itself within 6 minutes.
- [ ] A late joiner sees the same building states as everyone else within 2 s of join.

### Events and world boss (M6)

- [ ] A new account's first boss starts within 8 minutes.
- [ ] A late joiner receives at least the 25% floor.
- [ ] A player who only heals and revives reaches Contributor tier.
- [ ] Heroes and villains share the boss bar; flagged players fighting each other still earn halved PvP rewards.
- [ ] 6 random events fire in order without overlap above 2.

### PvP and safety (M8, gate)

- [ ] A 30-minute exploit test (toggle spam, combat logging, alt farming, speed hacks, remote fuzzing, duplication) finds nothing.
- [ ] The flag cannot be turned off for 60 s after PvP damage, and cannot be turned off inside the Crater.
- [ ] An unflagged player cannot be damaged by any ability, area or chain effect from a flagged player.
- [ ] Rewards drop to zero after 2 wins on the same player in 30 minutes; 3-and-3 trades between two accounts pay zero both ways.
- [ ] A player below level 10 has no flag button and cannot be forced into the Crater.
- [ ] The 5 s spawn protection ends early on attack and cannot be reused.

### Economy and shop (M9)

- [ ] A simulation of 1,000 heroes over 10 hours reaches level 20 to 28 and spends within 15% of the Sinks table.
- [ ] Test purchases grant the right item once; replaying a receipt grants nothing.
- [ ] No Robux item changes a stat, loot roll or Credits balance except the 2x pass multiplier on earned Credits and Renown.
- [ ] Robux shop opens only in HQ, safehouses and the menu.

### Phone, accessibility and soak (M10 to M12)

- [ ] Device matrix: a low-end phone, a mid-range phone, a tablet, PC and a console controller each finish the opening, a contract and a boss.
- [ ] Reduce flashing removes shake, hit-pause and flashes; colorblind PvP rings read as round and squared.
- [ ] No idle wait over 5 seconds in a 30-minute session with 8 testers.
- [ ] 20 testers play with no crash report in one session week; analytics events show in Creator Dashboard.
- [ ] A leaked-name check finds no copied superhero names, emblems or color-and-symbol combinations in the shop or the 40 emblems.

## Milestones and cut list

Phase 1 is 110 working days (22 weeks), uncut, as nate chose. The With cuts column and the cut lists below are a fallback only, to be used if a gate slips. Each milestone has a gate that must pass before the next starts.

| Milestone | Scope | Days | With cuts | Done when |
| --- | --- | --- | --- | --- |
| M1 Move and fight slice | Leap, Glide and Flight with touch controls, 2 other styles stubbed, Volt basic plus 2 skills, clash hit feel, one enemy type, greybox Downtown, 30-player test place | 10 | 10 | 5 first-timers stop the first machine in 30 s with no help; 4 of 5 say flight and hits feel good on a phone; 30+ fps on a mid-range phone |
| M2 Classes, abilities and enemies | 4 classes, 4 sets with 32 abilities, ranks, mods, power budget, 6 enemies, data tables | 12 | 12 | Every class solos a contract and has a clear role in a 4-player test; no loadout exceeds the budget |
| M3 Gear, loot and saves | 5 tiers, 8 slots, stats, drops and pity, salvage, upgrade, style collection, profile and migrations | 8 | 8 | Drops match the table; a tester wears any look over any gear; rejoin restores everything |
| M4 World generator and 30-player gate | Hub, seeded outskirts (2 zone types), weekly seed, streaming, presets, 30-player bot test, age questionnaire run | 12 | 9 (cut B) | Two servers with the same seed log the same hash; 30+ fps flying across the map on a phone; 30 bots hold the server frame; questionnaire result recorded |
| M5 Destruction v1 | Chunker tool, 220 hub buildings with 3 states, device debris, craters, vehicle flips, repair drones, citizens evacuate | 8 | 5 (cut A) | 10 players wreck a block for 10 minutes with no server spike and 30+ fps on a phone; everything repairs |
| M6 Incidents, contracts, events and boss | Incident spawner with 10 templates, 6 contract types, 6 random events, world boss framework with 2 bosses, contribution rewards | 9 | 9 | First boss within 8 minutes; boss rewards by tier; no idle wait over 5 s |
| M7 Opening, Act 1 and missions | Cinematic, playable disaster, choice, 6 story missions with pockets, 3 choices, 8 side quests, journal | 14 | 10 (cut C) | 5 new testers finish the opening and suit up with no help; both routes reach the finale |
| M8 PvP, death and anti-exploit | Flag, Crater, downed and defeated, Fame and Infamy, rules table, strikes | 9 | 9 | The 30-minute exploit test finds nothing; PvP rules checklist passes |
| M9 Creator, HQ, shop and passes | Creator with 116 pieces, 2 HQs, Gizmo's shop, Robux shop, passes, slots, Legacy | 10 | 10 | A tester makes a hero in under 3 minutes; test purchases grant items once; looks show to others |
| M10 UI and phone pass | All screens finalized, settings, accessibility, presets, map, squad | 6 | 6 | Every screen has loading, empty and error states; device matrix passes |
| M11 Juice, audio and wait fillers | Juice table, sounds, music, offline drones, daze and downed polish, friend boost, Photo Mode | 5 | 5 | No idle wait over 5 seconds in a 30-minute session with 8 testers; every action has a sound and visual |
| M12 Test and launch prep | Playtests, balance, thumbnails, icon, analytics, soft launch plan | 7 | 7 | 20 testers play with no crash reports in one session week; analytics visible |
| Total |  | 110 | 100 |  |

### Launch cuts (fallback only, not applied)

- A. Cut the Collapsed state (3 days): ship Intact and Damaged, keep craters, flips, facade damage and repair.
- B. Ship one outskirts zone type (3 days): Suburbs and the coast ring; Farmland arrives in Update 1.
- C. Launch with 4 side quests (4 days): Mayor, Pip, Maribel and Old Beacon; the other four are Update 1.

### Further cuts if M7 or M8 runs long (in this order, about 8 days, to about 18.4 weeks)

- Grapple Acrobat movement style (2 days)
- HQ training room dummies and boss sim (2 days)
- Voice-line packs (1 day)
- Legendary perks from 8 to 4 (1 day)
- Radiant contracts from 6 to 4 types (1 day)
- Team-up combos from 6 to 3 (1 day)

Never cut: flight and combat feel, the creator, the story opening, the PvP safety rules, the anti-exploit checks, or the earned-only rule for gear and currency.

### Schedule with cuts (working days)

M1 ends day 10 (week 2); M2 day 22 (week 4.4); M3 day 30 (week 6); M4 day 39 (week 7.8, 30-player gate); M5 day 44 (week 8.8); M6 day 53 (week 10.6); M7 day 63 (week 12.6); M8 day 72 (week 14.4, exploit gate); M9 day 82 (week 16.4); M10 day 88 (week 17.6); M11 day 93 (week 18.6); M12 day 100 (week 20).

Schedule as built (no cuts, cumulative working days): M1 day 10, M2 day 22, M3 day 30, M4 day 42 (30-player gate), M5 day 50, M6 day 59, M7 day 73, M8 day 82 (exploit gate), M9 day 92, M10 day 98, M11 day 103, M12 day 110 (week 22).

## Phases 2 to 4 outline

These are not built at launch and are listed so Phase 1 data and code leave room for them. Between phases the cadence stays: one content update every 2 to 3 weeks and one season every 4 to 6 weeks.

| Phase | Weeks | Adds | Gate before starting | What Phase 1 must leave ready |
| --- | --- | --- | --- | --- |
| Update 1 (weeks 1 to 4 after launch) | 3 to 4 | Farmland zone and the 4 other side quests if cut, daily quests and login streak, the Doctor Drizzle boss, squads polish, creator codes, invite cosmetic, group-join cosmetic | Day-1 retention 20% or more | Event and quest templates are data |
| Update 2 (weeks 5 to 8) | 3 to 4 | First season pass with a new power set, visit a friend's HQ, weekly villain plot | Day-7 retention 6% or more | Pass and track tables exist in `Balance.Shop` |
| Phase 2: Ironmere | 8 to 10 | Subclasses (8), Gadgeteer class with 2 subclasses, map control (3 to 5 points per region, weekly reset), bounties, Bounty Hunter, Scout and HQ Operator jobs, second handcrafted city, Act 2, Mythic gear, level cap 45 | Day-7 retention holds; PvP reports per 1,000 sessions stay under 5 | Character record has `subclass`, jobs table, control point ids |
| Phase 3: The Far Shard | 8 to 12 | Orbit zone and fly-in planet travel (spaceport ship backup), moon Calder as a separate place, Act 3, the other 5 jobs, 2 new power sets, level cap 50 | Travel under 20 s door to door in a test; parties arrive together | Place ids in config, party teleport helper, orbit ceiling ready |
| Phase 4: Open space | Only if earning | Procedurally generated planets from biome kits, cross-planet events | Capeline earns its share of the income goal for 2 months in a row | Generator is parameterized by biome kit |

### Fly-in planet travel (Phase 3 design, so Phase 1 does not paint into a corner)

Fly up past the 500-stud cloud layer into the orbit zone at the top of the map, where other planets hang as large models against a space skybox. Fly toward one; inside its approach ring a 4 s atmosphere entry starts (heat streaks, rumble, clouds) and the server teleports the player. The next place shows the same entry effect as its loading screen, then the player bursts out of the clouds above the new planet, still flying. The server checks that the player is in the ring, has unlocked the planet and is out of combat; friends flying within 40 studs travel together. Players who cannot fly or are on low-end devices use a spaceport ship that does the same teleport with a 5 s cutscene. The only Phase 1 requirement is a ceiling at 600 studs and a config place table.

## Hero MMO features (added 2026-11-16)

nate picked ten ideas taken from the hero MMOs (City of Heroes, Champions Online, DC Universe Online) and asked for all of them, with one limit: sidekicking works only inside missions. Everything here is original to Capeline. No names, characters, powers or UI are copied from those games; only the kind of system is borrowed.

| Feature | Borrowed idea | What it does for Capeline |
| --- | --- | --- |
| Block, breaker, interrupt | Champions Online | Fights become reads, not button mashing; robots' wind-ups finally matter |
| Charge-up powers | Champions Online | Hold a power to hit harder; the full charge breaks a block |
| Pick up and throw | DC Universe Online | Cars, benches, rubble and downed robots become weapons; the city is the toy |
| Nemesis | Champions Online | A robot villain made just for you that comes back stronger until a showdown |
| Original mentors | DC Universe Online | One guide per hero, with a quest line and a cosmetic look, never stats |
| Sidekicking, missions only | City of Heroes | Friends of any level play missions together; the lower one is raised up |
| Task forces | City of Heroes | A 25 to 40 minute chain of missions for a squad, with a quick-join board |
| Badges and titles | City of Heroes | About 120 badges for doing things; each one is a title under your name |
| Collections | DC Universe Online | Sets of hidden finds and drops; a full set pays a style, title or HQ prop |
| Costume contests | City of Heroes (player made) | A plaza stage on a timer where players vote with stars |

The extras that came with them: travel power styles, a weekly episode, and the Hero Pass (a season track).

### Rules all of it follows

- Nothing sold changes stats. Every paid thing here is a look, a trail, an emote or a title.
- No free text. Nemesis names, taunts, titles, contest themes and badge names all come from fixed word lists.
- No paid random. The Hero Pass shows every reward up front.
- Phone first. One new button (Block). Charge-up is a hold on the ability button you already press.
- Pillars: the first 30 seconds stay the same (the triangle is taught by the robots' tells, not a tutorial), every new action gets a sound, a flash and a shake in the juice table, and every feature is better with friends.
- Old saves keep working: every new save field has a default and a migration in ProfileSchema.

### Block, breaker and interrupt

Three moves beat each other in a circle, for heroes, villains and robots alike:

- **Block beats normal hits.** Hold Block (F on keyboard, a new shield button above the jump button on phone, LB on gamepad). Hits from the front half take 70% less damage and no knockback. You move at 50% speed and cannot cast. Blocking drains a Guard bar (100, shown as a ring round the shield button): each blocked hit costs its damage as a share of your health times 100, and Guard refills 25 a second after 1 second of not blocking.
- **Breakers beat Block.** A heavy hit (coefficient 2.5 or more, the same line the camera shake uses), a full charge-up and a grab all shatter a block: the target is staggered for 1 second and takes the full hit. Guard at 0 also shatters.
- **Interrupts beat breakers.** Any hit that lands while someone is winding up a heavy or charging cancels it, if the hit is an interrupt: a light attack (coefficient under 0.8), a stun or a knock. The wind-up's cooldown is refunded by half.
- **Perfect block.** Starting a block within 0.2 seconds before a hit lands takes no damage, staggers the attacker for 0.6 seconds and gives 10 Awakening. Martial Arts and Parry Stance keep their own parry and riposte, which now count as perfect blocks.

Robots teach it with no tutorial. Every robot heavy already sets the windup flag: its eyes flash red and a rising whine plays (the robot tell). Brute Bots, Null Sentinels and the War-Frame block on a timer and shine blue while they do (hit them with a heavy). Sneak Bots charge a lunge (hit them with anything fast). The first time a hero blocks, breaks or interrupts, a comic word pops (BLOCKED, SHATTER, CUT OFF) with its own sound. PvP uses the same rules under stat compression; a block cannot be held inside a safe area.

### Charge-up powers

About 24 of the 136 abilities gain a hold: tap fires as now; hold charges for up to 1.2 seconds and release fires. Damage scales from 1x to 2.2x, the shape grows (a bolt gets wider, a nova or cone larger), and a full charge is a breaker. A ring fills on the ability button and the hero glows in their energy colour; at full charge a ping plays and the hero flashes. Charging slows you to 60% and an interrupt cancels it. Each path gets 1 or 2 charge powers (its big hitter), so every class has one: for example Volt's bolt, Titan's slam, Gunslinger's heavy shot, Pulse's nova. The list goes in Config.Abilities as `charge = { max = 1.2, mult = 2.2, grow = 1.5 }` on those rows, tuned in the playtest.

### Pick up and throw

Anyone can grab things in the world, not only the Titan:

| Weight | Examples | Who can lift | Thrown hit |
| --- | --- | --- | --- |
| Light | Bench, trash can, mailbox, rubble chunk, sign | Everyone | 0.8 coefficient, small knock |
| Medium | Lamp post, dumpster, vending machine, downed robot | Everyone | 1.6, knock and a small blast on walls |
| Heavy | Car, van, bus, a big rubble slab | Powerhouse paths, plus anyone in Awakening | 3.0, a breaker, a landing nova, and it breaks wall panels |

- A Grab prompt shows on the nearest liftable thing within 10 studs (tap it on phone, or E). The hero lifts it overhead in 0.3 seconds, carries it at 80% speed for up to 8 seconds (no flight boost while carrying), and throws with the attack button along the aim. Holding still and pressing Grab again sets it down.
- The flight of a thrown thing is a server arc like the existing vehicle flip arc: no free physics, so it costs little and looks the same for everyone. Where it lands it hits robots, breaks props, and blasts the Structure grid for heavy things.
- Citizens and heroes can never be picked up. A thrown thing only hurts players who are PvP flagged against the thrower.
- Cars come back through VehicleService's reset; props respawn after 60 seconds out of view. The Titan's Lift and Throw stays as the strong version: 20 stud reach, any weight, a bigger nova.

### Nemesis

From level 8 every hero has one robot villain made for them, and every villain has a League hunter made for them. It is built from their user id, so it is the same on every server, and it shows on their HQ board as a WANTED poster.

- **Who it is.** A name from two word lists (for example Rivet Hex, Major Static, Cobalt Widow), a body from the robot parts and the R15 rig (one of 4 builds, a colour set, a head and a cape or not), a voice pitch, and a fixed signature attack picked from 6 (drone swarm, chain hook, mine field, ground slam, sniper line, shield wall). Taunts come from a list of 40 lines, filled with your hero name: no free text.
- **When it shows up.** At most once per 30 minutes of play, and only after 15 minutes in a session. Never in a mission pocket, a safehouse, the Crater or during a world boss. It starts as an ambush incident near you: a comic panel taunt, 6 robots of its kind, then the nemesis itself. Squadmates near you can help and all get paid.
- **It grows.** In encounters 1 to 3 it escapes at 30% health in a teleport flash and gains a trait (armour plates, a second signature, a heal drone, a cloak, a summon). If it Downs you, it also gains a trait and gloats. Up to 5 traits; each one shows on its body (extra plates, a second arm cannon), so you see it getting worse.
- **Its weakness.** Each escape drops Intel. Three Intel show its weak point (a glowing core on its back or a cooling vent) that takes double damage, and they open the Showdown.
- **The Showdown.** A mission in a pocket, started from the Journal, solo or with your squad. A staged fight with its traits, its robots and a weak-point phase. Winning pays a mission reward at your level, a guaranteed Rare or better gear roll, its Nemesis Core (a collection item), its head as a trophy on your HQ wall, and the title Bane of (its name). Then a new nemesis, one rank tougher, appears in its place after a day. Ranks go up to 5.
- **Numbers.** It has 12x a Spark Trooper's health at your level (18x in a squad), hits like a Brute Bot, and pays 3x an incident. Tuned in the economy sim like the rest.

### Original mentors

After the opening, at Suit Up, each hero picks a mentor; the mentor can be changed later at any safehouse for free. Mentors are guides and a look, never stats.

| Mentor | Side | Who they are | Their look reward |
| --- | --- | --- | --- |
| Captain Meridian | Hero, League | A veteran flier who leads the League and believes in rules | A gold trail on flight and a salute emote |
| Old Beacon | Hero, City | The HQ drill coach from the side quests (already in the game), an old street hero who trusts people more than rules | A lantern glow aura and a wave emote |
| The Margrave | Villain, Syndicate | The Syndicate's boss, cold and rich, with too many gadgets | A violet smoke trail and a bow emote |
| The Velvet Paw | Villain, independent | Old Beacon's villain twin from the side quests (already in the game), a cat burglar who answers to no one | A spark crackle aura and a shrug emote |

- A mentor speaks in short comic panels at the first time for each big thing (first block, first nemesis, first task force) and at each 5 levels, with no blocking tutorial.
- Each mentor has a 4-part quest line (one part at levels 10, 20, 30 and 40) using the side quest steps that exist. The last part gives their look reward and the trophy Mentor's Pride.
- Your mentor appears as an ally NPC in their task force's final fight.
- The mentor shown in the Journal and on the Suit Up screen is all art and lines: placeholder art until the Blender pass, like every other character.

### Sidekicking (missions only)

nate's rule: sidekicking happens only inside missions (Act 1 missions, Nemesis Showdowns and task forces). The open world, contracts, incidents, events, the world boss and PvP stay as they are.

- **Mission level.** A party's mission level becomes the level of its highest member. Today it is the median; this replaces that for missions only. Robots and bosses in the pocket use the mission level and the party size.
- **Raised up.** Every member more than 1 level below is a sidekick: inside the pocket their stats, health and gear item levels count as mission level minus 1. They keep only the abilities and ranks they own, so a level 5 hero is strong but not a level 30 hero. A small star badge with SIDEKICK shows over their name plate.
- **Never lowered.** Nobody is pushed down, so the top player's gear always matters.
- **Pay at your own level.** Each member's Credits, Renown and gear drops use their own level, so no one gets gear far above their level. A sidekick gets +20% Renown in the pocket so playing with a friend speeds them up.
- **The mentor bonus.** The highest member gets +10% Renown when a sidekick is 5 or more levels lower, and the clear counts toward the Mentor badges.
- **Leaving.** Leaving the pocket, or the mission ending, ends the raise at once. A raised hero can never take the raise outside.
- Story gates still apply: a sidekick plays in the leader's story, and first-clear rewards still go only to members who are on that mission in their own story (as now).

### Task forces

A task force is a chain of 4 or 5 missions in a row in the pockets, built from the step kinds that already exist (hold, break, chase, reach, defeat, boss, warframe), with a story panel between each one. One run takes 25 to 40 minutes.

- **Who.** 1 to 4 players, level 12 or higher, after Act 1. Robots scale to party size, so solo is possible but hard, and a full squad is best. Sidekicking applies.
- **Launch set.** Two task forces, one per mentor pair: Meridian's Long Night (heroes: a robot factory under the Docks, ending in a War-Frame rematch) and The Margrave's Heist (villains: robbing a League vault, ending in a fight with a League hunter squad). More arrive with the weekly episodes.
- **Quick join.** A Task Force board at every safehouse and in the menu lists open squads looking for members. A Looking button puts you in the fullest open squad of your side within 2 levels of the task force's floor; a squad can lock its run to friends.
- **Leaving and rejoining.** A member who leaves or drops can rejoin within 3 minutes and keeps their place. If the leader leaves, the next member becomes leader; the run only ends when everyone leaves. This is new for task forces; Act 1 missions keep their rule.
- **Rewards.** Each mission in the chain pays a mission reward at your level. Finishing pays a guaranteed Epic gear roll at your level, the task force badge and title, and on the first clear each week double Renown. No new currency.
- **Pacing.** No timer at launch. A clear in under 20 minutes earns a speed badge.

### Badges and titles

About 120 badges at launch, earned by doing things. Every badge is also a title you can show under your name. The 5 story titles and the 14 HQ trophies stay; trophies become the rare top badges.

| Group | About | Examples |
| --- | --- | --- |
| Explore | 30 | Stand on each landmark's plaque, reach the top of the tallest tower, touch the Trench floor |
| Defeat | 18 | 100 and 1,000 of each robot kind, 10 elites, every world boss |
| Rescue | 10 | Citizens saved, cats saved, the Sunken Line riders |
| Story | 12 | Each Act 1 mission, both choices of a branch, every side quest |
| Combat | 12 | 100 perfect blocks, 50 interrupts, 100 throws, a car thrown at a boss |
| Groups | 12 | Task force clears, speed clears, 10 clears as a sidekick, 10 as a mentor |
| Nemesis | 6 | First Showdown, each nemesis rank |
| Show-off | 10 | Contest wins, full collections, 50 styles |
| PvP | 10 | Fame and Infamy ranks, wins in the Crater |

- A badge pops a big comic stamp, a chime and confetti, and a toast your squad sees too.
- A Badge Book in the Journal shows every badge: earned ones in colour, unearned ones as a grey outline with a one-line hint (never hidden, so players always have a next goal).
- **Accolades.** Six groups of badges each give an accolade when complete: a cosmetic aura, a name plate trim or an emote. Never stats.
- **Titles.** The title picker sits on the name plate screen. One title shows at a time. All titles are fixed text from the badge list.

### Collections

Twelve sets of 6 to 10 items (about 100 items) with a reward for each full set.

| Kind | Sets | How you get them |
| --- | --- | --- |
| Hidden finds | Comic Covers (Downtown), Lost Toys (Old Town), Ship Bells (Docks), Deep Relics (underwater), Roof Pigeons (high roofs) | Fixed spots in the hub and districts that sparkle within 40 studs with a soft chime |
| Weekly finds | Comet Shards | 8 spots in the outskirts placed by the weekly world seed, so they move each week |
| Drops | Robot Parts (one per robot kind), Boss Plates | A small chance from defeats, never paid |
| Earned | Nemesis Cores, Contest Ribbons, Mentor Keepsakes, Task Force Patches | From those features |

- A full set pays Renown, a style or HQ prop, and a badge. Rewards are shown before you start the set.
- The HQ Scanner upgrade (a new HQ station, 1 level) points to the nearest find you are missing in the area you are in.
- The Collections page lives in the Journal next to the Badge Book.

### Costume contests

Every 30 minutes a Costume Contest opens on a stage in the hub plaza.

1. **Call.** A plaza banner and a map ping 60 seconds before. The theme comes from a list of 30 (for example Fire and Ice, Retro Hero, Villain Chic, Ocean, Neon, Robot Fan). Up to 8 players step onto the stage pads.
2. **Show.** Each contestant gets 10 seconds in the spotlight with a camera spin, posing with any emote they own.
3. **Vote.** Everyone else in the server gets a vote card on screen with 1 to 5 stars for each contestant (big buttons for phone). Players outside the plaza can vote from the banner too.
4. **Results.** The top 3 take a podium with confetti. 1st gets Credits, a Contest Ribbon and the badge progress; 2nd and 3rd get Credits; every contestant gets a small amount.

- At least 3 contestants and 5 voters, or it is skipped with a small reward for showing up.
- Anti-abuse: only players who have been on the server for 2 minutes can vote; squadmates' votes for each other count half; a player can win at most once per hour.
- Looks come from the creator and the shop, so contests show off what people bought or earned, which helps the shop without selling power.

### Travel power styles

A style changes how a mobility looks and sounds, never how fast it is. Each of the 5 mobilities (flight, speed, leap, acrobat, swing) gets styles that show while moving: a trail, a take-off burst and a landing effect, and for swing the line itself.

- **Launch set.** 6 styles per mobility (30 in all): 2 earned (a badge accolade and a mentor reward), 2 in the shop at 99 to 199 Robux, 2 on the Hero Pass. Examples: Comet Tail, Static, Ink Splash, Petal Storm, Ghost Fire, Prism.
- They use the existing style system and the juice table, so they are cheap to add each season.

### Weekly episodes

Every week (the same Monday reset as the world seed) a short Episode goes live, free for everyone:

- A 3 panel comic intro from the mentors, a theme that changes the random events' mix for the week, 3 themed contracts, and either a new mission or a new task force step.
- Finishing the episode's steps pays Renown, Hero Pass XP and a weekly badge.
- Episodes are data in a new Config.Episodes table, so a new one is a config change and a playtest, not new code. Planned 8 per season, written ahead.
- Why: a reason to come back every week, a reason for content creators to post, and something new to show in the game's update log.

### The Hero Pass

An 8 week season track with 40 tiers.

- **Free track.** Every tier has a free reward: Credits, Lumen Dust, a title, an emote, a tint or a style (about 15 cosmetics a season).
- **Paid track.** One Robux product per season (499 Robux): about 30 more cosmetics, including 2 travel styles, a full costume set for the creator, a landing pose and a name plate trim. Every reward is shown before buying. Nothing changes stats and nothing is random.
- **Pass XP.** From everything: incidents, contracts, missions, task forces, the episode, contests and badges. A daily first win bonus. The 2x pass does not touch Pass XP.
- **Tier skips.** Not at launch (see Calls for nate).
- **After a season.** Paid rewards you did not reach stay locked; season cosmetics never come back as paid shop items, which keeps them special. Earned titles stay forever.
- Sits in the shop's own tab and on the end of each mission's results screen.

All three feed the revenue levers above: styles and the pass add steady cosmetic income, episodes keep day 7 and day 30 retention up, and contests show off what people bought.

### Data, remotes and services

New save fields (on the character unless marked profile), each with a default and a ProfileSchema migration:

| Field | Type | Holds |
| --- | --- | --- |
| `guard` | not saved | The Guard bar lives on the server hero only |
| `nemesis` | `{seed u32, rank u8, traits u8 bits, met u8, intel u8, readyAt u32}` | The current nemesis and its progress |
| `mentor` | u8 | 0 none, 1 to 4 |
| `mentorQuest` | u8 | Parts done |
| `badges` | profile, 32 bytes of bits | 256 badge bits (120 used) |
| `counts` | profile, small map of u32 | Counters badges need (blocks, interrupts, throws, kinds defeated) |
| `title` | u16 | The shown title (story titles and badge titles share one id space) |
| `collect` | profile, 16 bytes of bits | 128 collection item bits |
| `travelStyle` | 5 x u8 | One style per mobility |
| `pass` | profile, `{season u16, xp u32, paid bool, claimed 2 x 8 bytes}` | Hero Pass progress |
| `episode` | profile, `{week u32, steps u8 bits}` | This week's episode |
| `taskForce` | not saved | Run state lives in the pocket |

New remotes (Net, NetSchema and rate limits as always): `Combat.Block` {on} 10/s, `Combat.Charge` {slot, phase} 12/s, `World.Grab` {id} and `World.Throw` {aim} 4/s, `Nemesis.State` S2C, `Mentor.Pick` {id} 1/s, `TaskForce.List` / `TaskForce.Join` / `TaskForce.Look` 1/s, `Badge.Earned` S2C, `Title.Set` {id} 1/s, `Collect.Found` S2C, `Contest.Enter` {pad} 1/s, `Contest.Vote` {who, stars} 4/s, `Contest.State` S2C, `Pass.Claim` {tier, paid} 2/s, `Style.Travel` {mobility, id} 2/s.

New code, following the repo's split (pure maths in shared, run by Lune):

| Pure (shared) | Server service | Client |
| --- | --- | --- |
| `GuardMath` (block, breakers, interrupts, perfect block) | CombatService gains block and charge | Block button, charge ring |
| `ThrowMath` (weights, arcs, hits) | `ThrowService` (grab, carry, throw, respawn) | Grab prompt, carry pose |
| `NemesisMath` (name, look, traits, spawn rules) | `NemesisService` | Nemesis renderer on the R15 rig, WANTED poster |
| `MentorPlan` | StoryService gains mentors | Suit Up picker, comic panels |
| `SidekickRules` (mission level, raise) | MissionService | SIDEKICK badge |
| `TaskForcePlan` | `TaskForceService` (board, runs) | Board screen |
| `BadgeRules` (all badges, counters, accolades) | `BadgeService` | Badge Book, stamp toast |
| `CollectPlan` (spots, sets, weekly spots) | `CollectService` | Sparkles, Collections page |
| `ContestRules` (schedule, votes, anti-abuse) | `ContestService` | Stage, vote card |
| `PassMath` (tiers, XP) and `EpisodePlan` | `PassService` | Pass tab, episode panel |

Analytics: each feature adds its events and one funnel step to the FunnelKit (first block, first throw, first nemesis met, first task force, first badge, pass bought).

### Calls for nate

nate approved every recommended answer below on 2026-11-16, and the sections above are written with them. Building waits until nate asks for it.

| # | Question | Recommended | Why |
| --- | --- | --- | --- |
| 1 | Build all of it before launch, or some after? | Build all 8 milestones now, before the playtest week; the Hero Pass season 1 and contests switch on at launch | Coding is fast and your Studio time is the bottleneck, so one playtest covers everything. A pass on day one earns from the first wave of players |
| 2 | Who can lift cars? | Powerhouse paths always, everyone else during Awakening | Keeps Powerhouse special, and everyone still gets to throw a car sometimes |
| 3 | A new Block button on phone? | Yes, a shield button above jump | The triangle needs a held input; there is no gesture that is as clear |
| 4 | Hero Pass price and tier skips | 499 Robux, no tier skips at launch | 499 holds about 30 cosmetics, so it is worth more than the 399 pack; it is my guess, not checked against other games, and an A/B test at launch can settle it. Skips can be added later if players ask |
| 5 | Mentor names | Captain Meridian and The Margrave are new; Old Beacon and The Velvet Paw are the side quest coaches you already have | Reusing the two coaches keeps the cast small and gives their side quests more weight |
| 6 | Nemesis timing | From level 8, at most once per 30 minutes of play | Early enough to hook new players in the first session, rare enough to feel like an event |
| 7 | Costume contest timing | Every 30 minutes, needs 3 contestants and 5 voters | Busy servers get a regular show; quiet ones skip it without an empty stage |

### Build order (H1 to H8)

In this order because later ones count on earlier ones: badges count blocks and throws, task forces use sidekicking, the pass pays out styles and badges. Each milestone ends with lint clean, every test passing, the place building, and its Studio checks added to Tasks.md.

| # | Milestone | Done when (tests) | Studio checks for nate |
| --- | --- | --- | --- |
| H1 | Block, breaker, interrupt, perfect block, robot blocks and tells | GuardMath tests: each side of the triangle, Guard drain and refill, perfect block window, PvP compression | Block a Spark Trooper, break a Brute Bot's block with a heavy, interrupt a Sneak Bot's lunge, the phone button |
| H2 | Charge-up powers on about 24 abilities | Charge scaling, full charge is a breaker, an interrupt cancels and refunds half | Each class's charge power feels good, the ring reads on phone |
| H3 | Pick up and throw | ThrowMath: weights, who lifts what, arc hits, no citizens or heroes, PvP flag rule | Throw a bench, a dumpster and (as a Powerhouse) a car into a wall; respawns |
| H4 | Sidekicking in missions and task forces (2 at launch, the board, quick join) | Mission level is the top member's, raise is level minus 1 only in pockets, pay at own level, rejoin within 3 min, leader handoff | A level 5 and a level 30 clear a mission together; a full task force run |
| H5 | Nemesis and the Showdown | Same nemesis from the same seed, spawn rules, trait growth to 5, Intel, Showdown rewards, rank up | Meet a nemesis, see it escape and come back stronger, win the Showdown |
| H6 | Mentors (pick, panels, 4-part quest lines, look rewards) | Pick and change, quest gates at 10/20/30/40, rewards once | The Suit Up picker, a mentor panel at the first block |
| H7 | Badges and titles, collections, costume contests | 120 badges each reachable, counters, accolades, collection spots valid on every seed, contest votes and anti-abuse | Badge stamp, Badge Book, find a Comic Cover, a contest with 3 people |
| H8 | Travel styles, weekly episodes, Hero Pass | Pass XP and tiers, claims once, paid flag from a receipt, episode reset on Monday | Each style on each mobility, buy the pass in Studio's test purchase, claim a tier |

All new art is PLACEHOLDER ART (labelled in code and listed in Tasks) until the Blender pass. Nothing here is published, priced live or bought without nate's OK.

## Risks

| Risk | Likelihood | Where tested | Fallback |
| --- | --- | --- | --- |
| The scope is the biggest of the lineup and a solo build can slip past 20 weeks | High | M4, M8 gates | Launch cuts A to C, then the 6 further cuts; Phase 2 to 4 only after launch |
| Flight feels bad on touch screens | Medium | M1 gate | Tap-to-fly to marker, one-hand mode, auto-level, more auto-aim |
| Phones and 30-player servers lag with debris, enemies and effects | High | M4 gate, M5 | Cap to 24, then 20, lower presets, fewer drawn players, fewer enemies; destruction is cut last of the perf items only if the cap fails |
| PvP toggle abuse, kill farming, griefing or combat logging | High | M8 exploit test | Every rule in the PvP tables; flag locked below level 10; Crater is the only forced area; reports and quick-mute |
| PvP, villain play and sustained combat put the game in the Moderate band and exclude 5 to 8 year olds | High (expected) | M4 questionnaire | Accept Moderate (see Open questions); do not market to under 9 |
| Balance breaks across 4 classes, 32 abilities, mods and gear | High | M2, M12, weekly after launch | Power budget, class roles, compressed PvP, live tables, weekly pick-rate review |
| Costumes or emblems look like real heroes (IP takedown) | Medium | M9, each release | Fixed original emblem set and shape set, no uploads, review before each release, a hero-name filter |
| Superhero games are common on Roblox | High | Charts check before M1 | Lead with what is different: your own hero or villain, open-city flight, destruction, a server-wide world boss; avoid the click-to-train simulator template |
| Destruction tools take longer than 8 days | Medium | M5 | Cut A (no Collapsed state) |
| Story content for two routes inflates | Medium | M7 | Shared pockets and data variants; 4 side quests; cut C |
| Loot grind feels like a paywall in disguise | Low | M12 | No Robux sells loot, Dust, ranks; pity counters; Loot Info screen |
| The 2x pass reads as pay-to-win in a PvP game | Low to medium | After launch | Soften to x1.5 or drop it; PvP rewards are tiny and stats compressed |
| Huge map or place memory limits | Medium | M4 | Smaller region (3,600), fewer outskirts parts, lower streaming radius |
| Age or policy changes (Roblox rules on PvP, free-form creation, UGC) | Medium | Re-check at M4 and M12 | Re-run the rules check before each phase |
| Exploiters fly too fast or spam abilities | Medium | M8 | Server speed, cooldown and range checks, strikes, kicks, review queue |

## Open questions for nate

All 5 answered by nate on 2026-11-13. Nothing is open. Answers: (1) 22 weeks, no cuts; (2) toggle at level 10 plus the Comet Crater as the one forced zone; (3) accept a Moderate rating; (4) no typed hero names, preset Title and Noun wheels only; (5) level cap 40 at launch. The options below are kept for the record.

### 1. How long should Phase 1 be?

The spec lands at 110 days (22 weeks), not the 16 to 20 weeks in the design doc, because writing out the data, PvP safety and two story routes added work.

- Recommended: 20 weeks (100 days) with three launch cuts: no Collapsed building state, one outskirts zone type, 4 side quests. Nothing players see in the first hour is cut.
- 18.4 weeks (92 days): the 3 cuts plus 6 more (Grapple style, training room, voice packs, 4 Legendary perks, 4 contract types, 3 team-up combos).
- 22 weeks: no cuts.

### 2. What PvP exists at launch?

Control points are Phase 2, so the design doc's "forced PvP in control areas" has nowhere to live yet.

- Recommended: the flag toggle (level 10 and up) plus one forced zone, the Comet Crater, with +50% Renown inside and a 5 s warning.
- Toggle only, no forced zone at launch. Safest for rating and for new players.
- No PvP at launch, add it in Phase 2 with control points. Lowest risk, but it drops a core ask.

### 3. Do you accept a Moderate age rating?

PvP, sustained combat and villain play will probably rate Moderate, which reaches ages 9 to 15 and 16+ but not Roblox Kids (5 to 8). I run the real questionnaire at the end of M4, so this is a plan, not a result.

- Recommended: accept Moderate and aim at 9 to 15.
- Keep the open-city game Mild by moving all PvP into a separate arena place. That cuts your "PvP in the city" answer and adds a second place to build and keep in sync.

### 4. Can players type a hero name?

The rules check treats free-form creation as 16+, and typed names add moderation load.

- Recommended: no typed names at launch. Pick a Title and a Noun from preset wheels ("Storm Falcon") and the Roblox username shows small below. It matches Ragdoll Rides map names and Thrift Flipper room names.
- Typed names through Roblox's filter, with a Report button. More personality, more moderation.
- Wheels at launch and typed names later if the rating questionnaire allows it.

### 5. What is the level cap at launch?

The design doc says Legacy at level 50. That is about 25 hours of play before the first rebirth, with only one act of story.

- Recommended: cap 40 at launch (about 68,400 Renown, 20 to 25 hours), then Phase 2 raises it to 45 and Phase 3 to 50, so every phase gives long-time players new levels.
- Cap 50 at launch, with more grind per level and no new levels for 6 months.
- Cap 30 with a shorter first climb and Legacy sooner.

### Already decided (no question needed)

- Tone is the middle ground (grounded city, day and night, real stakes, less silly villains, cartoon combat): your 2026-11-13 answer in the design doc.
- Heroes and villains both at launch with a neutral cinematic and a save-or-grab choice; two free character slots.
- About 30 players per server; planets reached by flying in, not by ship (Phase 3); title Capeline for now.
- Gear, ranks, Dust and Credits are never sold for Robux; the 2x pass multiplies earned Credits and Renown only.
