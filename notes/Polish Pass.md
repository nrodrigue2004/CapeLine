# Polish Pass (2026-11-23)

Why: nate's playtest today ("there is just soemthing wrong with this game", "it just lacks so much polish"). No new
features: rough edges in combat, movement, powers, robots, bosses and missions (Acts 1-3), each found by
playing a new hero's first hour in the headless sims (EnemySim, FakeBoss, MissionRules, LockRules) or by
reading the code path. Every fix has a test in `tests/polish_pass_test.luau` (`ONLY="Polish pass"`, numbered as
below). Studio checks are 1750-1765 in Tasks.md.

| # | Found | Fix | Test |
|---|-------|-----|------|
| 1 | Robots kept shooting and swinging through your combos ("robots not reacting to damage"): the recoil was drawn on the device only. | A real hit (4%+ of a plain robot's health, not blocked) makes it flinch 0.25 s: no step, no new attack, a strike on its way is cut (`EnemySim.flinches`, `Config.Enemies.flinch`). Bosses, mini bosses, fakes, twins and planted sentries never flinch. | Polish pass 1 |
| 2 | A flinch on every hit would stun-lock a robot. | At most one flinch each 0.8 s: under a non-stop combo a robot still gets shots off. | Polish pass 2 |
| 3 | Swarmers, Wind-Up Toys and Salt Dogs stood inside the hero (26 s of 27 for a circling hero): they walked to the hero's centre and hopped onto it. | They close to a bite ring at the hero's edge (`EnemySim.standOff`), hop to the edge, and step back out when the hero walks into them. | Polish pass 3 |
| 4 | A robot pushed by its pack off a kerb kept its old height (floating or sunk until it walked). | `separate` re-grounds the pushed robot. | Polish pass 4 |
| 5 | Mission squads could come down in the party's lap: a defeat step's squad round the arrival point, a ring pulled in by a small roof (down to 1.5 studs from the point). | `MissionRules.ringSpot` skips spots under `Config.Story.spawnClear` (10) studs from any member; with no clear floor spot it takes the floor spot farthest from them. | Polish pass 5 |
| 6 | The failsafe put a stuck robot back at its flat distance from the hero: one straight over or under them landed inside them. | Always `spawnClear` studs off, the way it was (or a spread way from its id) (`MissionRules.besideSpot`). | Polish pass 6 |
| 7 | Act 2 and 3 bosses' fast telegraphs ran as short as 0.85 s on a new hero. | Every mission boss script's `warnFast` is 1.0 s or more (Skylance II, Crane, the riot captain, Radiant II, the Collector, the Keeper). | Polish pass 7 |
| 8 | A boss's phase break (or its fall) wiped its pending attack on the server, but the telegraph stayed on the floor and ran out with no hit (boss phases "pop"). | `BossTelegraph.clear(key)` on every phase and dead event, only for that boss (world boss by number, mission boss by robot id). | Polish pass 8 |
| 9 | Stamina froze in swing, climb, bound, ride, flip, pound, dash and water modes: a Swing hero chaining lines never refilled. | `MoveMath.restsStamina`: those modes refill like the air after the regen delay. | Polish pass 9 |
| 10 | The soft lock flip-flopped between two robots side by side, frame to frame (lock-on "jumping targets"). | The held target scores `Config.Combat.lock.soft.stick` better (`LockRules.pick`); a clearly better robot still takes it. | Polish pass 10 |
| 11 | A Sniper's 1-second laser and its round could not be answered by hitting it: only a stun broke the aim. | The flinch breaks a Sniper's aim and any burst on its way; the laser goes off on every device (the aim flag). | Polish pass 11 |
| 12 | A held charge kept its pose, aim and slow when the hero was stunned, lifted, Downed or defeated (until the key came up). | The hold drops at once and the charge pose stops (CombatClient `updateHold`). | Polish pass 12 |
| 13 | Robots past the 6-on-one-hero cap had no target and wandered off round their home mid-fight ("standing idle"). | They circle the fight at `caps.waitRing` (16) studs facing the hero and step in when a place frees up (`waitTurn`). | Polish pass 13 |
| 14 | A revived hero came up at 35% health in the middle of the robots that downed them and went straight down again. | Robot and boss hits miss for `Config.Pvp.downed.reviveGrace` (2.5 s) after a revive (PvP hits are not covered). | Polish pass 14 |
| 15 | A hold step had no marker at all; a defeat step's last robots had none to lead to them (a straggler behind a prop stalled the step). | A hold step marks its next ring; a defeat step marks its nearest robot from `Config.Story.markLast` (3) left, or always when it has no point (`MissionRules.markRobot`). | Polish pass 15 |
| 16 | Overlapping Bomber fire patches each ticked: two Bombers burned a hero up to four times as hard. | A hero burns at most once a tick whatever the number of patches. | Polish pass 16 |
| 17 | A mission boss's floor slams (lanes, circles, rings) hit a hero flying high over them. | Strikes reach `Config.Story.bossHitHeight` (18) studs over the floor (`MissionRules.strikeReaches`); a leap still gets hit. | Polish pass 17 |
| 18 | Fast travel's arrival snapped the camera from the chase shot to behind the hero. | It eases out like a cutscene's end (`CameraController.blendFrom`). | Polish pass 18 |
| 19 | Downed or defeated, the lock kept turning the camera after a robot. | The lock lets go and the camera is yours. | Polish pass 19 |
| 20 | A parried, dodged or fully blocked Grappler hook still yanked the hero in (and nets, bashes and punch throws still landed). | A robot hit carries its throw, net, hook or bash only when it hurt (`EnemyService.hitLands`). | Polish pass 20 |

Checked and fine as they are (no change): robot damage per second at level 1-10 against Config (one robot 2 to 10
a second on a 425-health hero; the superhero pass already halved it); world boss telegraphs (1.2 s and more) and the
new-hero boss hit cap; camera shakes and kicks (the strongest wins, they never stack); held touch buttons (let go
wherever the finger lifts); keys on a lost window focus; the prologue's Skylance (another lane's).

PvP zones (FIXED by the missions lane, Config.Pvp.crater.outGrace 1.5 s): the Crater border flicker (a hero on the line restarts the 5 s warning) was found but left to the
coordinator's control zone rework of FlagService (not changed here).

## Second pass (2026-11-23)

Same why, the missions lane's areas the first pass did not cover: the open-world loop (incidents, contracts, events, the world boss), Downed in missions, PvP zones, travel and respawns, and the first hour's drops. Tests in `tests/polish_pass2_test.luau` (`ONLY="Polish pass 2"`). Studio checks 1782-1799.

| # | Found | Fix | Test |
|---|-------|-----|------|
| 1 | A boss's Epic pity (the 5th boss in a row with no Epic) was spent below level 20: the gate turned the pity's Epic back into a Rare and reset the count. | Below the Epic gate a boss roll leaves the pity where it is (`LootTable.roll`). | Polish pass 2 #1 |
| 2 | The MVP's Legendary pity was spent the same way below level 30. | Below the Legendary gate the MVP roll neither counts nor spends it. | Polish pass 2 #2 |
| 3 | First-hour drops felt like nothing: an incident gives a piece 12% of the time, so about half of new heroes got no gear from their first six incidents (0.88^6). | `Config.Loot.sources.incident.rookie`: 30% below level 10 (about 1 in 9 see nothing); Loot Info says so. | Polish pass 2 #3 |
| 4 | Incident, event, contract and side quest squads came down at fixed ring spots, inside a hero standing there ("spawning on top of players"). | `MissionRules.clearRing`: each robot slides round its ring to a spot 10 studs (`Config.Story.spawnClear`) from every hero (`SiteKit.squad`). | Polish pass 2 #4 |
| 5 | A defeat with no body to read (fell out of the world) ignored the Defeated screen's safehouse pick and came back on the plaza. | The pick is used; without one, the last chosen safehouse (`SafehouseService.onSpawned`). | Polish pass 2 #5 #20 |
| 6 | Falling out of the world (a healing hole, the map's edge) was a death and a plaza respawn. | Below `Config.World.fallCatch.below` (-280, under the Trench's -240 floor) a 10 Hz check sets the hero down at the nearest visited safehouse. | Polish pass 2 #6 |
| 7 | A control point's hourly pay cap (4 paid takes) reset on a rejoin. | The ledger is by user id and kept through a rejoin (`ControlService`). | Polish pass 2 #7 |
| 8 | A hero in a safehouse's radius (nobody can hit them) held a control point. | A safe hero (`FlagService.safe`) never counts for a point. | Polish pass 2 #8 |
| 9 | The Crater's +50% Renown paid during the 5 s warning and to heroes under level 10, who are never forced into PvP. | Only while the hero is really flagged (`EconomyService.bonus`). | Polish pass 2 #9 |
| 10 | The Contract Board read yesterday's count after midnight, so the day's x2 did not show. | The board rolls the day when it opens (`ContractService.view`). | Polish pass 2 #10 |
| 11 | A member Downed when a mission's camera beat, talk or choice began counted down under the letterbox (nobody can kneel by them) and went back to the pocket's start mid-scene. | They stand up at revive health with its grace (`DeathService.standUp`, `MissionRules.standOnScene`). | Polish pass 2 #11 |
| 12 | The radar's "boss in" timer went stale: idle packets went out only near the banner, so after a fight's result, or when a new hero pulled the landing in, every device kept the old time. | A moved landing time goes out at once (`BossMath.timerMoved`). | Polish pass 2 #12 |
| 13 | A villain standing in the Vigil's incident hold ring (which their device never shows) sped it up and was never paid. | Only heroes who see the incident hold it (`IncidentPlan.holders`). | Polish pass 2 #13 |
| 14 | Tapping a beacon on the MAP while Downed did nothing at all. | The server answers "downed" and the map says "Not while Downed". | Polish pass 2 #14 |
| 15 | A hero Downed in the Crater by a robot dropped out of it after 1.5 s and got up to a fresh 5 s warning with PvP off. | A Downed hero stays where they fell (`FlagService` tick). | Polish pass 2 #15 |
| 16 | Sunken caches' 15 minute cooldowns were wiped on a rejoin: all ten opened again, each with Credits and a 35% gear roll. | The cooldowns stay with the player (`UnderwaterService`). | Polish pass 2 #16 |
| 17 | A Drone Sweep contract could never finish: a squad the server cap stopped was kept as an empty set, and a spot the search missed was never tried again. | Empty squads are dropped and missing ones put out again every 3 s (`ContractPlan.sweepShort`, `ContractService.stepRun`). | Polish pass 2 #17 |
| 18 | A carried citizen rode along on a fast travel (a rescue run's citizen flown across the map in 3 s). | A flight lets go, as underwater (`SiteKit` carryStep). | Polish pass 2 #18 |
| 19 | Incidents and contract sites could sit inside the Crater or a control ring: a new hero's own marker led them into a PvP zone. | Never inside one (`FlagService.pvpZone`). | Polish pass 2 #19 #21 |
| 20 | A safehouse picked on the Defeated screen in a mission pocket stayed, and steered a later city respawn far from where the hero fell. | A pocket respawn drops the pick. | Polish pass 2 #5 #20 |
| 21 | An "anchor" random event could centre on a hero standing in the Crater, putting the whole server's event in a PvP zone. | Heroes in PvP zones are never an event's anchor (`EventService`). | Polish pass 2 #19 #21 |

Checked and fine (no change): hero ids are user ids, so a boss contribution and the PvP anti-farming ledger already survive a rejoin; Downed heroes are already out of boss targeting and hold rings; event and incident pay double-pay guards (complete() removes the run first); every prompt touched here is a ProximityPrompt or a button (touch works).

Found, FIXED by Lane B (lane-b-levels d35b824e: one banner lists every unlock since `from`): a multi-level jump (a boss reward at level 3) shows only the final level's unlocks on the level-up banner (Toasts and GuideClient read `Progress.unlockAt` of the new level only), so Skill slot 3 and Move training at level 5 can go unannounced.
