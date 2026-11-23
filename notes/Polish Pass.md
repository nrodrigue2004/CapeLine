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
