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

## Third pass (2026-11-23)

Same why, the power fantasy: every power path's abilities, the 40 weapons' moves and combos, the mobility picks and travel powers, Awakening, team-up combos, forms, supers, hold to aim and charge, and the destruction powers do. Found by a headless sweep of every ability and weapon move at every rank and mod (CastPlan, HitQuery, AbilityRules, BuildingState, against a robot at 85% of the stated reach, on an open street) and by reading each path from the key press to the hit. Tests in `tests/polish_pass3_test.luau` (`ONLY="Polish pass 3"`; #0 is the sweep itself). Studio checks 1800-1815.

| # | Found | Fix | Test |
|---|-------|-----|------|
| 1 | A channel (Freeze Beam, Night Siphon, Thousand Cuts, Hundred Fists, Maul) kept ticking through a knock-up, a lift, a block, a carry or a fast travel; only a stun ended it. | `stepChannels` ends it on any disable, Downed, a block, a carry or a travel. | Polish pass 3 #1 |
| 2 | A channel that stopped early (key again, stun, target gone, a new cast) kept drawing its beam or flurry its full time on every screen. | An END record with `CHANNEL_END` (-9); devices stop the beam (others' and yours) and the flurry's slashes; others' cast pose stops. | Polish pass 3 #2 |
| 3 | A charge a stun or Downed dropped on the device left the Charging glow and the 60% slow on the server until its 1.7 s timeout. | A disabled hero's timed presses are cleared at once (`chargeEnded`). | Polish pass 3 #3 |
| 4 | A wind-up (Orb Nova, heavy swings) still went off when the hero was stunned, knocked up or lifted during it (only a heavy one a hit could cut). | Any wind-up released while disabled fizzles with the interrupt's refund and the device's stumble (`BlockService.cutWindup`). | Polish pass 3 #4 |
| 5 | Fields that follow the hero (auras, Lightforge Mech, Siege Mode, a ride's trail) kept ticking round a Downed hero, and followed them to the respawn point. | A follow field of a hero who is not alive ends quietly (no more ticks, no end blast). | Polish pass 3 #5 |
| 6 | A Downed or defeated hero stayed in its form (a kneeling Titan, a Grow giant, the mech look) until the timer ran out, on the respawned body too. | `HeroService.endForm`: the body back to size, the Form look off, its extras gone (`CombatService.heroDown` on Downed, defeat and a PvP defeat). | Polish pass 3 #6 #7 |
| 7 | A Downed hero's ride (Hoverboard, Rock Ride, Jet Stream) kept going and its board kept showing. | heroDown clears the ride buff and the Ride attribute; the device ends the ride (below). | Polish pass 3 #6 #7 |
| 8 | Downed mid-swing, on a wall or ceiling, climbing or running on water, the hero kept going until the key came up (MoveController's `held()` left Downed out, though its comment said it counted). | `held()` counts Downed: every such mode lets go and falls. | Polish pass 3 #8 |
| 9 | Swapping power and weapon (1 and 2, the pad's LS) while holding an aim or charge kept the pose, aim and slow until key up, then nothing went off; a held Searing Gaze kept pouring with the weapon in hand. | The device drops the hold and stops the beam (`CombatClient.dropHold`); the server ends the sweep, the channel (with its mark) and the charge. | Polish pass 3 #9 |
| 10 | Weapon and power combos restarted on network jitter: the device showed hit 3 while the server, timing arrivals against a hard 1.0 s gap, hit 1 (the finisher went off on the wrong press). | The device sends its step (CombatUse's 6th arg); the server takes it when it is a fresh string or the next step within the gap plus `Config.Combat.comboSlack` 0.3 s (`AbilityRules.comboClaim`), never a skip. | Polish pass 3 #10 |
| 11 | A combo's last hit (the finisher) felt as light as the jabs on the device, though the server throws it as a finisher. | The last step of a `hits` string is a heavy blow in the device's hit feel (hit-stop, kick, sparks). | Polish pass 3 #11 |
| 12 | A recast capstone (Double Back, Second Fold) whose 3 s window lapsed showed a ready button that did nothing for the rest of its cooldown. | `AbilityRules.recastLeft`: the HUD ring and number show the wait. | Polish pass 3 #12 |
| 13 | A leap with no `time` (Prowler Shift) landed its hit at 1.0 s on the server while the device flew it 1.1 s. | `CastPlan.LEAP_TIME` for both. | Polish pass 3 #13 |
| 14 | The aim ring of every field dropped at the feet or following the hero (Static Field, the Sentry, Ember Ring, Blade Storm, the supers) and of launches (Stone Pillar) showed out at the aim point, up to 40 studs from where the hit lands. | `CastPlan.previewKind`: a ring at the feet for those, at the aim for aim fields and placed things. | Polish pass 3 #14 #15 |
| 15 | Leaps and throws showed only a strip, not where they come down; a wall and a ramp showed a ring 40 studs out. | A landing ring: throws at the aim within range, leaps where `CastPlan.leapLand` puts them (the server's, the flight's and the ring's sums are one function now); walls 10 studs ahead, ramps at their middle (`CastPlan.previewReach`). | Polish pass 3 #14 #15 |
| 16 | Ground lines (Ground Spark, Mud Wave) previewed as a strip from the chest along the camera's aim, often into the sky or the street. | Flat along the street from the feet, its full range. | Polish pass 3 #16 |
| 17 | Arcs and cones hit only a robot whose centre was inside the wedge: a big robot half inside a slash was missed. | `HitQuery.coneAll` counts the body's edge (up to 15 degrees of slack). | Polish pass 3 #17 |
| 18 | Five weapon moves aimed at a spot had no range and came down on the hero: Cyclone Rang (Boomerang V), Bullet Storm (Twin Blasters V), Skyfall Volley (Bow V), Smoke Star (Throwing Stars C), Typhoon (War Fan V). | Ranges 40, 40, 45, 35, 40; any aim field with no range goes `CastPlan.AIM_RANGE` (40). | Polish pass 3 #18 |
| 19 | Rank 2's +10% missed every damage number but the main ones: Grenade Roll (all of it is dropCoeff) gained nothing from rank 2, nor Polarity Flip's clash, Pulse Bound's landing, Core Rip, Rust of Ages' decay, Frozen Moment's release, the burns, the minions. | `AbilityRules.RANKED`; the super multiplier stays on the old list. | Polish pass 3 #19 |
| 20 | An awakened super's +30% reached only `coeff`: Lightforge Mech's end blast and the field supers' end slams stayed plain. | Every SCALED number of the super. | Polish pass 3 #20 |
| 21 | Team-up combos (two supers meeting) broke nothing. | They break the block like a super (superStruct x superStructMult, at the combo's radius). | Polish pass 3 #21 |
| 22 | Echoes (Aftershock, Twin Quake) broke nothing. | They break at their share of the move's structure damage. | Polish pass 3 #22 |
| 23 | Counters (Parry Stance, Counter Palm, the weapons' counters) broke nothing. | The riposte cracks the wall or street behind the robot. | Polish pass 3 #23 |
| 24 | Marked bursts (Flashpoint, Night Mark, Overload Exit) broke nothing (only Wild Card's did). | Every one cracks what stands round the robot. | Polish pass 3 #24 |
| 25 | A held robot's drop or pop (Float's Drop, Bubble Prison's Pop) broke nothing. | It cracks the street under the robot. | Polish pass 3 #25 |
| 26 | A field's end blast (Apex Rampage, Crushing Mind, Mirror Clones' shatter, Soul Colossus) broke nothing (only Zero Hour's did). | Any field end blast breaks what stands in it. | Polish pass 3 #26 |
| 27 | A channel's last blow (Maul's hurl, Finishing Palm, Final Cut) broke nothing. | It cracks the wall or street at the robot. | Polish pass 3 #27 |
| 28 | Your own Pierce Shot and Railbreaker line drew only to the first wall, though they hit on through it. | Drawn to their full range. | Polish pass 3 #28 |
| 29 | Your own Twin Spark and Cross Wave drew one line; the second line's hits came from nowhere. | Your device draws the second line (`CastPlan.twinDir`, the server's own). | Polish pass 3 #29 |

Checked and fine (no change): every ability and weapon move hits at 85% of its stated reach and never twice in one cast; every damaging move has structure damage where it lands; mods and capstones only touch numbers their rows have (plus their own new keys); M1 strings all fit inside the combo gap (cd 0.30 to 0.80 s against 1.0 s); damage per cooldown by slot has no clear outlier left once single-target summons are read as single-target (Sentry, Wisp Orbit, Lightforge Mech); held touch buttons release wherever the finger lifts (the phone pass); every move key has a touch button.

Left as found (not changed here): Unstoppable's device dash still stops at the first wall while the server breaks along its full path (it needs a Studio look at the ram before it is changed); others' follow fields draw their full time after the caster is Downed (looks only; their hits stop).

## Fourth pass (2026-11-23)

Same why, enemies and bosses as the player sees them (nate earlier: robots that did not show damage, Skylance, flat mission bosses), plus pass 3's two leftovers and the robot mix. Found by the boss sims (BossSim, FakeBoss, the boss fights test), a variety sweep of every level band, and reading each path from the server's event to the screen. Tests in `tests/polish_pass4_test.luau` (`ONLY="Polish pass 4"`; #0 is the variety sweep). Studio checks 1830-1846.

| # | Found | Fix | Test |
|---|-------|-----|------|
| 1 | A world boss's phase line cleared its telegraphs on every device, but BossSim kept the pending attack: it still hit, from a floor that showed nothing (pass 1's test only checked that `sim.pending = {}` appeared somewhere: it was the death's). | The phase drops its pending attacks. | Polish pass 4 #1 #2 #3 |
| 2 | The phase "popped": the device played a 1.6 s stagger and roar while the boss walked and attacked on through it. | `Config.Boss.phaseBreak` 2.2 s: no step, turn or attack; still hittable; the phase event carries the time. | Polish pass 4 #1 #2 #3 |
| 3 | The cannons kept shelling through the break. | Their next shot waits for its end. | Polish pass 4 #1 #2 #3 |
| 4 | A boss winding up a cone or lanes kept turning after the crowd, so its swing faced away from the floor marks. | The drawn body holds the warned aim until the strike (WorldFx; the server's aim was already fixed at the warn). | Polish pass 4 #4 |
| 5 | A homing shot's reticle sat on you wherever you ran, though the shot follows only 60% of a move (at most 40 studs): it missed by 12 studs while looking like a hit. | The warn carries track and maxTrack; the reticle shows where it will land (`BossTelegraph.homed`). | Polish pass 4 #5 |
| 6 | Unstoppable on the device stopped 3 studs short of the first wall while the server broke buildings along all 55 studs (pass 3's leftover). | The device dashes the full range; each wall is a ram (opens at once, BuildingFx.predict), a pinned wall stops it like any ram. | Polish pass 4 #6 |
| 7 | Another hero's follow field (Blade Storm, the auras) kept drawing its full time round a Downed hero (pass 3's leftover). | It ends once they are Downed or defeated (`CombatFx.followCut`). | Polish pass 4 #7 #8 |
| 8 | Summons that ride on a hero kept going the same way. | The same stop check. | Polish pass 4 #7 #8 |
| 9 | A flung robot flew through walls and sank 6 studs into the street before it burst. | The arc is raycast; it bursts on the wall or ground it meets. | Polish pass 4 #9 |
| 10 | Robots sometimes just vanished on your kill: the unreliable packet without them could beat the reliable defeat event, so the body was gone when the event came (no throw, no pieces). | A robot missing from the packets holds still 0.35 s for its event. | Polish pass 4 #10 #11 |
| 11 | The other order: a packet from before the defeat could bring a dead robot back for a frame. | Defeated ids are ignored for 1.5 s. | Polish pass 4 #10 #11 |
| 12 | A pooled body kept its last robot's clip, strip, tell, freeze and speed (a new robot could arrive stripped or mid-swing). | `release` resets them. | Polish pass 4 #12 |
| 13 | A splatted, skidding or knocked-down robot ran Roblox's walk under its pose (its skid speed). | No walk while it lies in a landing pose. | Polish pass 4 #13 #14 |
| 14 | The code pose swung its legs the same way. | Legs still in a landing pose. | Polish pass 4 #13 #14 |
| 15 | A masked famous fake (Skylance, Radiant, Bulwark) showed no damage at all until its face cracked at half health. | Up to 3 hairline cracks across its face as it is hurt, each with a chip (`FakeRules.hairlines`). | Polish pass 4 #15 |
| 16 | A mini boss's defeat was a grunt's: thrown 50 studs and burst, or gone. | It sinks to its knees, topples away from the blow, lies a beat, then bursts (`EnemyRenderer.topple`, `Config.Fx.robots.topple`). | Polish pass 4 #16 |
| 17 | The health byte rounded: a Bulwark scratched by a light hit read full (its bar stayed hidden), a robot on its last sliver read empty. | Full only when whole, empty only when down (`EnemyBuffer.healthByte`). | Polish pass 4 #17 |
| 18 | Robot health bars were sized in studs only: a pixel or two tall on a phone at 60+ studs. | A few pixels on top. | Polish pass 4 #18 #19 |
| 19 | A far Captain's rally mark the same. | The same. | Polish pass 4 #18 #19 |
| 20 | The Warden never appeared in the open world (side quests only), though the Iron Curfew plot asks for Wardens. | A variety swap from level 10 (squads of 4+). | Polish pass 4 #20 |
| 21 | A scripted mission boss walked on through its dash lane's warning, then dashed to the lane's end from wherever it was, off the lane every device drew. | It braces at the lane's start for the warning (`EnemyService.brace`). | Polish pass 4 #21 |
| 22 | A boss beaten while it floated folded up in mid-air and sank from there. | It drops to its ground with a slam, then collapses. | Polish pass 4 #22 |

Checked and fine (no change): every robot kind's size against the hero (Swarmer 3 to Wind-Up Giant 10; the vans were made truck-sized by the missions lane); every AI has its hit, heavy hit, stagger and wind-up clips (NpcAnim.robotClip); boss telegraph shapes against BossSim.hitTest and FakeBoss.hits (rings, cones, lines, circles, columns, pulls); the boss bar's numbers (BossState every 0.5 s); the War-Frame's summons ring 40 studs round it on the floor; every level band brings each type it unlocks (#0).

Left as found: a walking world boss keeps its landing ground's height (BossSim has no ground under its feet, only building boxes); the arenas checked are flat, a sloped arena would need a ground query.

## Fifth pass (2026-11-23)

Same why (nate: "lacks so much polish", "dialogue isnt synced"), playing together: story missions and side quest steps with 2-4 heroes, their scenes, the shared world, robot and boss targeting with several heroes, pass 4's leftover (a walking world boss on sloped ground) and the network cost of the tracker. Found by sweeps (every mission camera beat's lines against their reading time; every world boss arena's ground across its leash), the headless sims (EnemySim and BossSim with two to eight heroes) and reading each party path (leave, rejoin, choice, scene, pay). Tests in `tests/polish_pass5_test.luau` (`ONLY="Polish pass 5"`). Studio checks 1860-1874 (most need Test > Clients and Servers with 2-3 players).

| # | Found | Fix | Test |
|---|-------|-----|------|
| 1 | "Dialogue isnt synced": 189 camera beat lines (78 of 102 beats) were cut by the next line or the beat's end before they could be read (5 s up for 6.4 s of text), so each device's guide box fell behind on its own. | `StoryPlan.sceneTimed`: a line starts at its `at` or once the line before has had its reading time (the guide box's own timing), whichever is later; the subtitles play those times. | Polish pass 5 #1 #2 |
| 2 | The server ended the beat at its `seconds` regardless. | `StoryPlan.sceneSeconds` (the longest of both sides and picks; at most +8.5 s) is the step's length; the packet carries it and the shot's push runs it. | Polish pass 5 #1 #2 |
| 3 | Each 0.5 s packet reset the device's step clock by its arrival jitter: the camera push stuttered and timed lines could flick past a cue, differently on each member's screen. | The clock moves only on a new step or a drift over 0.25 s (`StoryClient.MISSION_DRIFT`). | Polish pass 5 #3 |
| 4 | Network: every member got the full tracker packet every 0.5 s whether or not anything moved. | Sent on a change (every field but the clock, `MissionRules.packetKey`) and a 3 s keep-alive. | Polish pass 5 #4 |
| 5 | The leader pressing LEAVE, or dropping, ended a story mission for the whole party mid-boss, with no pay. | The next member leads (their side first, `MissionRules.nextLead`); a Showdown still ends, a task force already passed its lead. | Polish pass 5 #5 |
| 6 | A party of four that lost two kept fighting robots and the boss at four heroes' health (2.8x a solo's): close to a soft lock for whoever stayed. | Every robot and the War-Frame keep their share of health on the new size's row; later spawns use it (`MissionRules.partyScale`). | Polish pass 5 #6 #7 |
| 7 | A task force rejoin kept the city's world boss bar over the mission and the robots at the smaller party's health. | The bar goes (as on the way in) and health scales back up. | Polish pass 5 #6 #7 |
| 8 | A member who levelled up in the pocket was paid at the level they came in at. | The level they finish on (`MissionRules.payLevel`); the sidekick and mentor bonuses still read the entry levels. | Polish pass 5 #8 |
| 9 | A choice whose chooser never answered (walked away) held the party for good: SKIP AHEAD asked the same chooser again. | The card goes to the member who pressed SKIP AHEAD on that side. | Polish pass 5 #9 #10 |
| 10 | The branches after a choice read the leader's picks even when another member answered the card. | Who answered leads that side's branches (`run.chose`). | Polish pass 5 #9 #10 |
| 11 | A squadmate joining a side quest step already under way got its scene from the start, alone, mid-fight (or a scene long over). | The server says how far in (`t`): the scene starts at the group's moment (`CinemaClient` scene `offset`), and not at all once over. | Polish pass 5 #11 #12 |
| 12 | The same joiner got the step's lines long after the others heard them. | Lines are skipped past `stageLate` (8 s), like a mission stage's. | Polish pass 5 #11 #12 |
| 13 | Robots picked the nearest hero under the 6 cap: two heroes side by side, one took six while the other stood free. | Each robot already on a hero puts them `caps.spread` (9) studs farther in the pick. | Polish pass 5 #13 |
| 14 | A robot kept its first hero for good: a second hero running in got nothing from a crowd already chasing. | A chasing robot on a hero with 3+ others moves to one with 2+ fewer within its sight (`caps.rebalance`, every 2 s; never mid-attack, a taunt or a twin). | Polish pass 5 #14 |
| 15 | A mission boss or mini boss stayed on its first target while another hero did all the damage. | A fading threat tally: it turns to the top hero once they out-damage its target 1.5x and 3% of its health, at most every 4 s (`EnemySim.bossTurn`, `caps.bossAggro`). | Polish pass 5 #15 |
| 16 | A world boss's circles and lines took the first heroes in the server's list every time: in a crowd the same two or three were hunted all fight. | The list turns each attack (`BossSim.rotated`). | Polish pass 5 #16 #17 |
| 17 | Its homing volleys the same. | The next volley starts further along. | Polish pass 5 #16 #17 |
| 18 | Pass 4's leftover, now found real: the Quarry Titan's 220-stud leash reaches the quarry's 15-45 stud terraces, where it walked at the pit floor's height, sunk to the waist. | Its feet follow the ground (`BossSim.settle`, `followGround`: climbs 14 studs/s, a leap lands straight on it; BossService gives the world's height, capped at the quarry wall). The other walking bosses' arenas are city streets (flat). | Polish pass 5 #18 |
| 19 | Network: any sub-percent drift of a control point resent all 12 points to every device. | Only when the shown percent moves (`ControlRules.shownMoved`). | Polish pass 5 #19 |
| 20 | An incident's squad share paid a mate in a private run of their own (a map-site mission) who could not see it. | Only mates in the open world (`PhaseRules.sees`). | Polish pass 5 #20 #22 |
| 21 | In a mixed hero and villain party, a boss on one side's step pulled the other side's camera into its name card and finisher. | Those go to that side's members only (the War-Frame's landing, a body everyone sees, still goes to all). | Polish pass 5 #21 |
| 22 | The world boss MVP spotlight named heroes by their account display name, not the hero name on their plate. | Hero names (`HeroName`), as plates and squads. | Polish pass 5 #20 #22 |

Checked and fine (no change): the 6-on-one cap counts weighted chasers and attackers of that hero only (waiting robots carry no target); Downed heroes are out of robot, boss and hold-ring counts; a task force's last leg pays once (nextLeg never reaches its finish branch); incident and event pay guards (ended runs are removed first); a villain on a hero incident is never paid; only run members get a mission's scene (another pocket or the street never is); camera beats stand Downed members up (pass 2).

Left as found: the leader-passed moment has no toast of its own (toasts are another lane's); the "New robot types" test expects 9 kinds but pass 4's Warden made 10 (fails on the base branch too).

## Sixth pass (2026-11-23)

Same why (nate: "lacks so much polish", "missions glitchy"): hitches and frame drops read as jank. Performance and smoothness only, no new features and no change to how anything plays: the server's robot tick with 30 heroes and a full city, the state packets each player gets a second, the tables a phone makes a frame for robots, effects and rays, rows kept for heroes and players who are gone, and streaming on mission trips. Found by the headless sims (EnemySim with Config's 90 robots and 30 heroes packed in one block, `tests/bench_crowd.luau`; a fresh wave of 90 round 30 heroes), packet counts over a simulated minute, and reading every Heartbeat and RenderStepped path in the missions lane. Tests in `tests/polish_pass6_test.luau` (`ONLY="Polish pass 6"`). Studio checks 1890-1906 (1890 the MicroProfiler on a low-end phone).

| # | Found | Before | Fix | After | Test |
|---|-------|--------|-----|-------|------|
| 1 | A robot's target pick counted the robots on each hero in reach with a pass over every robot (attackersOf), so a pick next to 30 heroes was 30 passes over 90 robots. | A fresh wave of 90 round 30 heroes: 0.23 ms a step | One pass counts every hero at once (`EnemySim.attackTally`, the same sums in the same order) for the pick and the 2 s rebalance. | 0.155 ms a step (-33%); the crowded scene's worst step 1.2-1.5 -> 0.9-1.0 ms | Polish pass 6 #1 (same counts, 60,000+ compared), #1 wave (budget 1 ms), #1 #2 |
| 2 | Every Interceptor's pick read the ground under every hero again, each think. | 108.8 ground reads a step (test scene; 110 on the bench) | The ground under a hero is read once a step (weak-keyed by the hero's table, checked against its position). | 102.0 (103) | Polish pass 6 #1 #2 (budget 104) |
| 3 | A hero who left kept their boss threat row and a robot's suspicion of them for the robot's life. | rows kept | `forgetHero` drops both. | gone | #3 |
| 4 | Decoys, minions and copies (negative ids) left a spawn row and a burn row in EnemySim for the server's life (never sent through forgetHero). | 40 decoys: 41 rows for good | Rows nobody has been for 30 s go (swept every 10 s). | 1 row | #4 |
| 5 | EnemyRenderer.each() made a new 60-robot table for every caller (the lock, stealth marks, the combat aim, the HUD, music, the city), up to a dozen a frame. | ~12 tables a frame | One table a frame, a new one only when a robot is taken away mid-frame (so a caller's loop is never cut). | 1 | #5 |
| 6 | Every Enemy.Delta packet made a snapshot, a map and up to 65 row tables. | 660 tables a second | `EnemyBuffer.decodeInto`: the dropped snapshot's table, map and rows are used again. | 0 once warm (tested: the same rows as decode) | #6 |
| 7 | Every hit, burst, trail and charge built, sorted and filled its particle plan. | 3-6 tables and a sort a hit | `FxPlan.planKept`/`trailKept`: built once per element, moment, share and scale, frozen; capped at 512 lists. | 0 | #7 |
| 8 | FxLib built a key string per emit (a string.format and four concatenations) to find its pooled emitter. | 5 strings an emit | Looked up by numbers (kind, the colour's 16-level code, size); strings only when an emitter is made. | 0 | #8 |
| 9 | The aim preview hid all seven parts and showed them again every held frame, each looking up its picture by name twice. | 14 lookups, 2 writes a part a frame | Pictures found once; a frame hides only what it stopped drawing. | 0 lookups | #9 |
| 10 | EventState went to every player every second while an event was live, the same numbers but the time left (which the devices count themselves). | 1 a player a second | `Shared.SendGate`: sent when anything but the time left moves, or every `Config.Net.stateKeep` (5) s. | 0.2-0.3 a second | #10, #10-#20 budget |
| 11 | IncidentUpdate rows were built again for every player who knew the incident, and sent twice a second unchanged. | 2 a player a second | Built once a send; each player gets the rows that changed (time left aside) or the 5 s keep-alive; end, fail and gone always change them. | ~0.4 | #10-#20 budget |
| 12 | BossContribution went to every fighter every second. | 1 a fighter a second | On a change or every 5 s (players gone are forgotten). | ~0.3 | #10-#20 budget |
| 13 | A mission's War-Frame BossState was built again for each member and sent every 0.5 s whatever it said. | 2 a member a second | Built once a run, sent on a change (MissionRules.packetKey) or every 3 s; forgotten on leave. | on change | #10-#20 budget |
| 14 | Enemy.Delta and the combat events each walked every player's character for its root, twice a 10 Hz tick, each in a new table. | 2 passes, 2 tables a tick | One table a tick, shared. | 1 pass | #14 |
| 15 | Every effect's ground ray (shot marks, scorches, sparks: many a second in a crowd) looked up four folders, walked every player and copied a 30-entry filter into its params. | 1 list and copy a ray | The skip list is kept 0.25 s and set on the params only when it is a new list. | 4 a second | #15-#18 |
| 16 | The aim and a leap's land check did the same on every ray of every held frame. | 1 a ray | Kept 0.25 s (or at once on a new character), set on a change. | 4 a second | #15-#18 |
| 17 | The lock's sight ray and its back ray looked up City and set a new filter list each time (the back ray every locked frame). | 1 a frame | City kept; each params set only when the folder changes. | 0 | #15-#18 |
| 18 | The camera's swing, flight and cut-in pull rays set a new filter list every frame. | 1 a frame | Set only on a new character. | 0 | #15-#18 |
| 19 | A mission trip asked the pocket to stream in only at the move, after the fade, so a phone could stand in grey waiting for it. | stream after the fade | The landing starts streaming when the fade starts. | under the fade | #19 |
| 20 | ContractUpdate went twice a second to a hero with contracts, the same list when they stood still. | 2 a second | On a change (step, radar, clock second) or every 5 s; an emptied list (done, abandoned) starts the gate over. | ~0.2 still, ~1 timed | #10-#20 budget |
| 21 | BuildingService kept a clash list for every hero who ever clashed. | for good | Lists with nothing in the window go, every 30 s. | swept | #21-#23 |
| 22 | SafehouseService kept a fall row for every hero who ever fell out. | for good | Dropped on leave. | gone | #21-#23 |
| 23 | UnderwaterService kept every leaver's cache cooldowns, spent ones too. | for good | Spent ones go on leave (running ones still stay through a rejoin, pass 2's rule). | running only | #21-#23 |

All the state remotes together (incidents, contracts, the event, the boss standing) for 30 players in one block over a simulated minute: 5.0 packets a player a second before, under 1.5 after (the test's budget).

Checked and fine (no change): EnemySim's separate pass (90 x 90 at 10 Hz, about 0.05 ms a frame) and populate; MoveGuard and HeroService.simHeroes (already kept tables, perf pass 2026-11-18); FlagState (already sent on a change); CombatResult (batched per frame by resultRate); DebrisBudget leases always hand back; BuildingFx dust clouds are counted against the preset's emitters; CombatFx's per-effect RenderStepped connections all disconnect at their end; Enemy.Delta per device (perf pass 2026-11-18).

Left as found: CombatService's `cands` still makes a fresh candidate row per robot each cast and field tick (pooling them would let a knock mid-cast move a row another hit is using; it needs a per-frame version stamp on EnemySim first). The world boss's BossState goes every 0.5 s during a fight (its health moves that often). Citizen.Delta is Lane B's.

## Seventh pass (2026-11-23)

Progression and rewards (retention: the first 30 minutes, then days 1 to 7), no new features: gear, abilities, the pacing
sim, the daily and weekly loops in the missions lane's systems, save and load, and phones. Every fix has a test in
`tests/polish_pass7_test.luau` (`ONLY="Polish pass 7"`). Studio checks are 1920-1931 in Tasks.md.

| # | Found | Fix | Test |
|---|-------|-----|------|
| 1 | A drop's item level came from the zone level only, and a world boss's is the server's median: a level 8 rookie at a level 30 boss got item level 28-32 pieces it could not wear for 20 levels (story pieces and contract rewards the same). | `GearMath.dropLevel`: the zone level, capped so zone + spread never tops hero level + equipSlack. Every drop is wearable the moment it lands; a level 50 at a level 5 incident still gets level 5 gear. All three grant paths use it. | #1 |
| 2 | Nothing said a new drop was better than what you wear. | `GearMath.better` (one rule: wearable, bigger budget with upgrades; gadgets by tier; an empty slot): LootDrop carries `better`, State passes it to the toast. | #2 #3 |
| 3 | The stash list sorted by tier, so a low-level Epic sat above a better Rare with no hint. | The list marks BETTER pieces; the card says "BETTER: +N budget over your X" (or how far under). | #2 #3 |
| 4 | A full stash turned every new drop into Dust, an Epic or a Legendary too (only Mythic was kept). | A drop of a higher tier than the stash's weakest piece takes its place (`Inventory.weakest`: unworn, not upgraded, retuned, set, perk or Mythic; that piece becomes Dust). Kind "replaced". | #4 |
| 5 | SALVAGE was one tap on any piece, a Legendary or a +10 included: a misclick cost it for good. | A Rare or better piece, or one with upgrades, a retune, a set or a perk, asks TAP AGAIN TO SALVAGE first. | #5 #6 #7 |
| 6 | SALVAGE UNWORN COMMONS sent Commons another of your heroes wore; the server refused the whole request ("Take it off before salvaging"). | ClientView lists `wornElsewhere`; the bulk button leaves those (and invested pieces) out, the list marks them ALT. | #5 #6 #7 |
| 7 | The server took upgraded and Mythic pieces in a many-piece salvage. | A request of several pieces refuses any upgraded, retuned or Mythic one ("invested"); one at a time is still fine. | #5 #6 #7 |
| 8 | A piece an alt wears showed EQUIP and SALVAGE, both refused. | The card says another hero wears it and shows neither. | #5 #6 #7 |
| 9 | A piece above your level showed EQUIP, refused with "Your level is too low". | It shows NEEDS LV N instead. | #5 #6 #7 |
| 10 | On a phone the piece card's button grid had room for about one row: a Rare's RETUNE and SALVAGE sat past the panel's edge. | The buttons scroll inside the card. | #5 #6 #7 |
| 11 | A respec unlearned every skill but the two starters and the super: a level 30 hero left the safehouse with two skills and an empty super slot, and both loadouts were reset. | `AbilityRules.respecKeep`: every slotted skill and super stays at rank 1 in both loadouts; everything above rank 1, mods and unslotted skills come back as points and Credits (refund = old - kept). The active loadout stays. | #8 |
| 12 | A respec and a mod pick were not saved soon (a rank and a loadout were). | Both save soon. | #8 |
| 13 | On join, a loadout with one skill trimmed (past the borrow limit, a path no longer open) was refused whole: the hero met the starter kit with every other pick gone. | `AbilityRules.repairLoadout` takes the bad picks out and keeps the rest (slots, budget, super gate). | #9-#12 |
| 14 | The borrow-limit trim walked the ranks in hash order: which borrowed skills survived was luck, a slotted one could go while an unused one stayed. | A fixed order: slotted first, then the highest rank, then the id. | #9-#12 |
| 15 | A cross-class skill dropped by the cross limit still used up a borrow place, so a later same-archetype skill was dropped too. | Only kept skills count. | #9-#12 |
| 16 | Ranks dropped on join (a trim, a tuning change's free respec) gave their points back but not the Credits they cost. | The difference goes to the bank, once (the save then holds the trimmed ranks). | #9-#12 |
| 17 | Level 40's unlock line (level-up banner, next unlock) named only the trophy, not Mythic gear. | `Progress.unlockAt` lists Mythic with Epic and Legendary. | #13 |
| 18 | The other side's heroes who hit an incident's robots are not paid its clear, but still got its Hero Pass XP and episode counts, daily quest count, reputation and mentor count. | `IncidentService.paidPlayer`: the same side rule for all four. | #14 |
| 19 | The HQ drones' clock was cleared on join, before the haul was tapped or banked: a server that stopped in between lost the haul. | `droneAt` clears only when the haul is banked; a second Loaded (a slot switch, a Legacy restart) banks another hero's waiting haul first and never counts the same time twice. | #15 |
| 20 | The 1,000-hero pacing sim (`EconomySim.run`) left out the rookie boost the game pays below level 7 (firstSession had it). | run() boosts Renown like EconomyService.addRenown. | #16 |
| 21 | Save and load: nothing checked that today's fields (v19's travel word, v20 Heroic, v21 Mythic pity, v22 trials, v23 jobs) survive a v19 save, a JSON round trip and a second load. | Test only: all of them, plus pity, the drones' clock, the bank, the bounty week, today's contracts and an upgraded piece, survive two round trips. No schema change, no version bump. | #20 |
| 22 | The pacing sim (1,000 heroes, 160 hours): every story mission is done by level 20 (about 4.5 hours), and the next unlock line was level 30 (about 15 hours): some 10 hours, days 2 to 7 of a 2-hour-a-day player, with "NEXT LV 30" and nothing between, though level 25 opens skills from any class and 40 Heroic replays. | `Progress.unlockAt` names "Powers from any class" (Abilities.crossLevel) and "Heroic replays" (Heroic.minLevel). No tuning number changed. | #13 #22 |

The sim, median hours to each level (after #20): level 5 and 10 inside the first 30 minutes (the rookie boost), 15 at 2.0 h, 20 at 4.5 h, 25 at 8.0 h, 30 at 15.0 h, 40 at 43.5 h, the cap (50) at 89.5 h; the 10-hour band 20 to 28 and the hours to 40 (40 to 55) and the cap (+35 to 55) are inside their Config targets (tests M9 and Level cap 50). Credits a 30-minute block: about 1,150 at level 11, 1,540 at 21, 1,350 at 26 (the story missions' pay ends at 20), 1,800 at 41.

Left for nate (content, not polish): after level 25 the next unlock is 30, then 40 (about 28 hours apart in the sim); weapon mastery, HQ levels, Heroic and side quests fill it, but no level line names them. A new unlock in the 30s would be a feature.

For the HUD and toasts lane (not touched here): LootDrop now carries `better = true` when the drop beats the worn piece (State passes it to the "loot" toast as `data.better`), and a new kind "replaced" (a full stash gave up its weakest piece for this one: `data.dust` is that piece's Dust). Suggested toast lines: "BETTER than your <slot>!" on better drops, and "Stash full: your weakest piece became N Dust" on "replaced" (today it shows as a plain drop).

## Eighth pass (2026-11-23)

Same why (nate: "missions glitchy", "lacks so much polish"; pillars: no boring downtime, every action satisfying, the first 30 minutes fun with no tutorial): every story mission one by one (Acts 1 to 3), both task forces and the Nemesis Showdown, no new features and no story rewrites. The missions walker teleports and kills a robot a tick, so it proves a mission ends but not how it plays: `tests/polish_pass8_test.luau` adds a paced walk on the same real MissionService and StoryService: the party runs (Config.Move.run 20 studs/s, x1.3 for walls; a chase at the sprint), robots close in and fall to a level's Zap Bolt x1.5 for skills (x members) against Formulas.enemyHealth with the step's and party's health, prompts are held their seconds, people carried at 0.8 speed, choice cards read 4 s. Each tick is a fight (a step robot within 40 studs, a target being hit), a scene (camera beat, talk lines, choice card) or downtime. `ONLY="Polish pass 8"` runs the tests; `PACE_REPORT=1` prints the table below. The model's fights are quicker than a real new hero's (no dodging, no misses), so lengths read short (real play about 2x); the walks and the quiet stretches are what it measures. Studio checks 1950-1962.

Per mission (after the fixes; "before" is the same model on the base branch where a fix moved it):

| Mission | Length hero solo / squad of 3 (villain) | Longest downtime before -> after | Step kinds (hero / villain where they differ) | Issues found | Fixes |
|---|---|---|---|---|---|
| Safehouse | 110 / 109 s (134 / 122 s) | 13/11 s | scene, defeat / break, reach, talk, reach, scene, choice, scene, find | Villain side: only the old turrets to fight in the first story mission (3 robots to the hero's 7); the door reach is 14 studs from the talk spot (done at once) | #21 a drone at each relay; first hit 18 s (hero), 19 s (villain) |
| Framed | 160 / 145 s (153 / 129 s) | 12/6 s | talk, scene, hold / break, fake, find, scene, choice, branch, scene | - | #1 |
| TheCopy | 105 / 105 s (105 / 105 s) | 12/12 s | talk, find, scene, branch, twin, choice, scene | Shortest of the story (105 s) and the only Act 1 mission with no gear: matches | #1 |
| TheSignal | 139 / 127 s (137 / 127 s) | 21/21 -> 15/15 s | find, reach, scene, choice, branch, hold, boss, find, scene | Beacons walked round the tower the long way (360 studs) | #13 |
| Live | 187 / 168 s (195 / 165 s) | 16/10 s | talk, branch, hold / break, scene, fake, scene, warframe, choice, scene | Hold rings marked in list order across the plaza | #14 |
| MostWanted | 138 / 129 s (117 / 101 s) | 14/5 s | scene, talk, carry / break, find, choice, branch, boss, scene | Carry marker in list order | #16 |
| TheLine | 150 / 142 s (131 / 116 s) | 20/16 -> 17/17 s | scene, find, find / break, fake, find, scene, choice, branch, scene | Charges started at the line's far end (300 studs); find, find back to back (the plot's order) | #12 |
| TheArchive | 183 / 175 s (181 / 163 s) | 63/50 -> 35/21 s | scene, find, find / break, find, scene, hold / find, boss, scene, choice, scene | The stacks and drives zig-zagged across both wings (680 and 710 studs): the longest quiet walk in Act 2 (63 s); scanners out of order | #2 #3 #4 |
| OldGrounds | 174 / 165 s (172 / 163 s) | 47/38 -> 18/16 s | scene, defeat, find, chase, scene, boss, choice, branch, scene | Caches and the Spark tech spread over the whole grounds (640 and 650 studs); 47 s quiet (hero) | #8 #9 |
| Confession | 137 / 136 s (107 / 105 s) | 13/21 s | scene, talk, scene, hold / defeat, carry / find, chase, choice, scene | Carry marker in list order | #16 |
| StolenLight | 132 / 117 s (153 / 135 s) | 14/14 s | scene, carry / talk, choice, branch, boss, scene, scene | - | #1 #16 |
| Taken | 170 / 163 s (155 / 146 s) | 28/28 -> 15/17 s | scene, chase, carry / find, scene, choice, branch, boss, scene | Pods carried 870 studs there and back; one cell crate in the far corner | #6 #7 #15 |
| UneasyTruce | 125 / 123 s (125 / 123 s) | 11/30 -> 11/23 s | scene, branch, talk / find, scene, scene, talk, choice, defeat, chase, scene | Bug sweep started on the far roof (490 studs); 900 first-clear Renown on Act 3's shortest, least-fought mission; first hero fight at 99 s (talk-heavy by design, left) | #11 #20 |
| GuardianProtocol | 160 / 157 s (153 / 151 s) | 14/15 s | scene, defeat, choice, branch, find, hold, scene | find, find for one villain pick (the branch's own step) | #1 |
| HeroHall | 164 / 150 s (153 / 133 s) | 16/11 s | scene, boss, carry / find, boss, boss, choice, branch, scene | Three gatekeepers and no first-clear Renown | #20 |
| TheCore | 189 / 173 s (164 / 160 s) | 9/10 -> 8/9 s | scene, break / find, defeat, hold, scene, scene, scene, choice, branch, scene | Taps spread over three sides (530 studs) | #5 #15 |
| BecomeOne | 169 / 160 s (175 / 165 s) | 34/16 -> 15/15 s | scene, carry / find, boss, scene, choice, scene, scene | Captives carried 1,480 studs there and back: the longest quiet carry (34 s) | #4 |
| TF LongNight | 275 / 230 s | 20 s | 5 legs: hold+break, defeat+reach+defeat, reach+chase, reach+boss, warframe | Legs 2 to 5 never played (paid, then ran out at once); the foreman 116 s solo at level 12 | #17 #18 |
| TF Heist | 199 / 163 s | 17 s | legs: reach+chase, break+hold, reach+boss, ... | The same leg bug; the same foreman | #17 #18 |
| Showdown | 33 / 26 s | 3 s | defeat, boss | The nemesis fell in 13 to 17 s solo, a third of any story boss | #19 |

Act curve (the model's robots per mission, solo: robots spawned, and their health in seconds of one hero's damage, bosses apart): Act 1 3 to 16 robots (2 to 21 s), its fakes 41 to 47 s to crack; Act 2 5 to 25 (5 to 18 s), bosses 21 s and Skylance's fake 42 s; Act 3 6 to 23 (6 to 23 s), bosses 22 s each (Hero Hall's three 64 s), Crane 37 s. No spike: the Old Grounds' 25 robots are Swarmers (18 s of health, inside its neighbours' 11 to 18); every story boss sits in Boss cinema's 40 to 100 s solo band (BossCinema.soloSeconds, already pinned). The outliers were outside the story: the task forces' foreman (116 s) and the Showdown's nemesis (13 to 17 s).

| # | Found | Fix | Test |
|---|-------|-----|------|
| 1 | 53 tracker lines ran 41 to 62 characters (the phone's tracker cut them): "Radiant's drones followed you from the bridge: beat them". | Each one tightened to 40 or fewer, the meaning and the target kept ("Beat Radiant's drones that followed you"); every step of both sides, branches and task force steps pinned. | #1 |
| 2 | The Archive's stacks (Search the stacks) zig-zagged across both wings through the shelves: 680 studs with nothing to fight, the longest quiet walk in Act 2 (63 s). | All three in the west wing, in walking order (PocketLayout archive). | #0 #2-#13 |
| 3 | The Archive's drives (the villain's copy step, 710 studs) the same. | All three in the east wing, in order from the console. | #2-#13 |
| 4 | Become One: the last captives were carried from the summit's far side, 1,480 studs there and back (34 s quiet). | Their machines on the near half, past Crane's 85-stud floor: 700. | #2-#13 |
| 5 | The Core: the Syndicate's taps on three sides (530 studs). | Along the east conduit, in walking order: 270. | #2-#13 |
| 6 | Taken: the pods carried 870 studs there and back. | At the aisles' near ends: 660. | #2-#13 |
| 7 | Taken: a Spark cell crate in the far west corner, 280 studs from the other two. | On the east side, in walking order (610 -> 230). | #2-#13 |
| 8 | The Old Grounds' caches spread over the whole grounds (640 studs; 47 s quiet). | Down the west side from the gate: 320. | #2-#13 |
| 9 | The old Spark tech (the villain's branch, 650 studs). | Down the east side from the ring: 370. | #2-#13 |
| 10 | Uneasy Truce: the bug sweep (no robots) started on the far side of the meeting roof (490 studs of roof hopping, 30 s quiet). | Near roof first: 310. | #2-#13 |
| 11 | The Archive's scanners out of walking order (265 studs, best 190). | Nearest first. | #2-#13 |
| 12 | The Line's charges started at the line's far end (300, best 163). | From the copier core's end, where the choice is made. | #2-#13 |
| 13 | The Signal's beacons round the tower the long way (360, best 280). | The spawn's side first. | #2-#13 |
| 14 | A hold step's marker led to its rings in list order, though any ring counts (Live's cameras, Framed's people: back and forth across the plaza). | The nearest ring left (`MissionRules.nearest`, `MissionService` stepTarget). | #14-#16 |
| 15 | A break step's marker the same (The Core's conduits, Taken's racks). | The nearest target standing. | #14-#16 |
| 16 | A carry step's marker the same (Most Wanted, Confession, Stolen Light, Taken, Hero Hall). | The nearest person still to carry. | #14-#16 |
| 17 | Task forces: from leg 2 on every leg was read as a story mission (nextLeg dropped enterCustom's `custom` mark), found no stages and ended at once: a squad got 4 legs of pay and the comic panels with no play (Meridian's Long Night: 118 s, The Margrave's Heist: 27 s). | nextLeg marks each leg custom; all 5 legs play (275 s and 199 s at the pace). | #0 #17 |
| 18 | The task forces' foreman (NullSentinel x10) took 116 s solo at the floor level, past every story boss's 100 s top. | x8 (93 s). | #18 #19 |
| 19 | The Showdown's nemesis (2x a Brute Bot) fell in 13 to 17 s solo, a third of a story boss, at the end of a three-encounter hunt. | `Config.Nemesis.showdown.hpMult` 3 on top (about 52 s at level 8, 44 at 15, 41 at 20); city encounters unchanged. | #18 #19 |
| 20 | Uneasy Truce, Act 3's shortest and least-fought mission (125 s, one fight), paid 900 first-clear Renown; Hero Hall (three gatekeepers, 164 s) paid none. | The 900 moves to Hero Hall; the story's total (4,100) is kept. | #20 |
| 21 | The villain's first story mission had no robot to fight but the old turrets (3 robots to the hero's 7). | A scanner drone by each relay at the hero's 0.6x damage. | #21 |

Checked and fine (no change): the first story mission lands its first hit 18 s (hero) and 19 s (villain) after the trip in (under 30 s, pinned); no mission has three steps of one kind in a row or only fight steps (back-to-back finds in The Line, the Archive and one Guardian Protocol villain pick, and Hero Hall's boss, boss, are the plot's own order); every hold ring, carry person and pad is made when its step starts and every located step sends a marker (Mission QA); nothing in a mission needs a keyboard (prompts are ProximityPrompts with touch, the choice card, SKIP AHEAD and LEAVE are buttons; Mission QA's mobility walks); robot levels are the mission level for every robot (Heroic the bonus); a squad of 3's lengths are within 20% of solo (party health scaling holds); rewards otherwise follow length (The Copy, the shortest, is the only Act 1 mission without gear; finales pay storyFinale).

Left as found: Uneasy Truce's hero side is talk, two camera beats and a talk before its first fight (99 s): no downtime by the rule, but the passive stretch is the plot's, so for nate; The Core's three camera beats and choice in a row (about 70 s, the sacrifice) the same; the Safehouse's "Reach the safehouse door" is 14 studs from Lodestar's talk and done the moment it starts (removing the stage would move every later camera beat's seen bit); Hero Hall's cores lie at their own gates with each line naming its gatekeeper (not reordered); The Line's film, Stolen Light's office and the crossroads' relays are within 75 studs of their best order.

## Ninth pass (2026-11-23)

Why: a brand new hero's first 30 minutes on a phone (nate: missions "glitchy", the player "takes too much damage",
"too many popups", and the pillars: no boring downtime, every action satisfying, mobile players matter). Pass 8's
paced walk (tests/polish_pass8_test.luau) now also measures the story stretch: camera beats, talks (and the walk to
them) and choice cards with no fight and no other goal in between. Every fix has a test in
`tests/polish_pass9_test.luau` (`ONLY="Polish pass 9"`, numbered as below). Studio checks 2000-2014 in Tasks.md.

The story stretch per mission, before -> after (solo; a squad of 3 the same): Safehouse 62 -> 45 s, Uneasy Truce
50 -> 39 (its first hero fight 99 -> 47 s, the walk to the roof included), Confession 58 -> 40 (first fight 58 -> 42),
Stolen Light's villain 58 -> 33, The Core about 70 -> 38, Become One 51 -> 47; every other mission was already
43 s or less. The camera beats keep their order on both sides, so every seen bit (SKIP) is where it was.

| # | Found | Fix | Test |
|---|-------|-----|------|
| 1 | Uneasy Truce (hero): the intro, a walk to Lodestar on the far roof and his talk before the first fight; then the table, the mask, Vanta's terms and the choice ran 50 s. | Lodestar waits by the spawn (PocketLayout rooftops `lodestarIn`); Crane's hunters hit before the table; the drone that recorded the reveal flies off before Vanta's terms. Both sides. | #1-#7 |
| 2 | The Core: the shield beat, the sacrifice, the comic page, the choice and the after beat: about 70 s in a row. | The guards fight after the shield fails ("Clear Lodestar's way to the core"), before the sacrifice. | #1-#7 |
| 3 | The Safehouse's "Reach the safehouse door" was 14 studs past the gauntlet's end: a tracker line and radio call done as they began. | Removed (seen bits count beats, not stages). | #3 #4 |
| 4 | The Safehouse's lesson, offer, choice and reply: 62 s with nothing to do at the end of the first mission. | The lesson plays after the tunnel fight, by the door into the old line (new `lesson` point); Patch now points at the turrets. | #3 #4 |
| 5 | Confession: two camera beats and the talk before the first fight (58 s). | The hunters cut in between the talk and the truth beat. | #1-#7 |
| 6 | Stolen Light (villain): the 29 s broadcast, a walk and the runner's talk before any fight (58 s). | Riot bots by the stage, with the runner's three lines on the radio while you fight. | #1-#7 |
| 7 | Become One: 4 s of nothing after Crane's fall lines, 1.5 s after the last page's. | Each beat its lines' length (15 -> 11.5, 14 -> 12.5). | #1-#7 |
| 8 | Seven story squads had `dmg = 0.6`, set when the default share was 0.7; since the share is 0.5 they hit 20% harder than a normal step: the Safehouse tunnel fight (where nate died six times), the villain's relay guards, five choice ambushes. | 0.4. | #8 |
| 9 | Reach-step turrets without their own share (Most Wanted's roof branch) hit at full, twice every other story robot. | The story's share. | #9 |
| 10 | An event's robots stand at the server's median level: a level 3 hero beside level 20s took 50 a hit where its own level's robots do 16. | Hits on a hero more than 4 levels below land as from a robot 4 above it (Formulas.gapDamage, Config.Events.newHero). | #10 |
| 11 | A squad member who gave up came back at the pocket spawn: up to 40 s of walking back on the big pockets. | Beside a member still standing; a wipe still restarts at the spawn. | #11 |
| 12 | A story chase runner (24 a second) outran a phone hero on foot (20) and lapped the roofs. | It eases off once every hero is 25 studs behind (half speed at 50): a running hero stays in ranged reach, a sprint catches it (MissionRules.chaseSpeed). | #12 #13 |
| 13 | The city's Rooftop chase ran full speed (26) whenever a hero was within 120 studs, and got away from every hero without Flight or Superspeed. | The same easing. | #12 #13 |
| 14 | A mission hold ring counted its exact radius to the hero's middle: standing inside the drawn edge did not fill it (incident and event rings give 3 studs). | Radius + 3. | #14 |
| 15 | The rookie boost often jumps two levels (3 -> 5 after the Safehouse), but Patch's unlock line, the power-slot line and the board line named only the new level: Framed (level 4) was never named. | Each names what opened at any level the jump passed. | #15 |

Checked and fine (no change): open-world incidents at levels 3 to 8 against a standing hero (the hit feel sim): 77 to
100% health left except the Shield Wall (its shields face a hero who never flanks); PvP zones never force a hero under
level 10; the world boss's new-hero cap; Framed's first fight at 40 s and every other Act 1 mission's under 34 s; the
Safehouse's first hit at 18 s (pinned); every line under 120 characters.

Left as found: Become One's ending (fall, choice, ending beat, last page) is 47 s, the finale's epilogue; incident robots
at a zone floor above the hero keep their full hits (the zone is meant to be dangerous); a level 5 hero meets the
world boss's full hits up to 7 levels above it (the 8-level gap is nate's call, 2026-11-20).

For Lane B (not changed here): nothing new found in the prologue film, the creator, cosmetics, sounds or popups layout.

## Tenth pass (2026-11-24)

Why: nate, "choices don't matter". The choices pass (2026-11-23, notes/Choices Audit.md) gave every pick a result card
and one payoff, nearly always a `when` line in the very next mission's opening camera beat: a beat a returning hero
SKIPs, and nothing after it. Nobody named a pick again two missions on. This pass audits where each choice is read
(tests/polish_pass10_test.luau #1 scans every step's lines, radio and talks, every branch, the endings and the
Safehouse) and gives choices 1 to 16 a second payoff, two or more missions later, where it cannot be skipped: on the
radio mid-fight (Patch, Lodestar, the Chairman or Vanta naming the pick), in Lodestar's Safehouse talks, in Vanta's
terms, or as a different step. No new save version, title bits, cards or popups: the payoffs read the saved picks
(story.choices); the story's events and endings are as nate wrote them. All new lines are DRAFT (Claude's, nate to
approve). Every fix has a test in `tests/polish_pass10_test.luau` (`ONLY="Polish pass 10"`). Studio checks 2030-2059.

| # | Found | Fix | Test |
|---|-------|-----|------|
| 1 | A stage's radio lines ignored `when` and `side`: any pick-dependent radio line would play for everyone, so payoffs could only live in camera beats. | `GuidePlan.stageLines(step, side, picks)` reads both by StoryPlan.lineFor; GuideClient passes this hero's own picks (the Journal's). | #3 |
| 2 | A talk's lines ignored `when` (the person you walk up to could never remember a pick). | GuideClient's MissionTalk lines read `when` by your own pick. | #3 #9 |
| 3 | A talk waited for every line in its list, the other side's too. | `linesSeconds` skips the other side's lines and waits for one `when` line per choice (the longest). | #9 |
| 4 | The Journal and the validator only counted camera-beat and talk lines as payoffs. | `StoryPlan.payoff` counts radio `when` lines: the YOUR CHOICES list, the result card and validate see them. | #4 #10 |
| 5 | Lodestar's Safehouse talk was the same rotation whatever you chose. | Every second talk remembers one of your picks by name, newest first (Config.Story.guides.lodestar.remember: 32 lines, choices 1 to 16, both options). | #6 |
| 6 | After The Core, Patch at the memorial never mentioned the star you took or left, or June's message. | Patch's memorial talk remembers choices 17 and 18 and the face you showed on Live (gone.remember). | #6 |
| 7 | The Archive played the same whatever The Line's pick (a line in the opening beat only). | A branch the Trust/Test way: the line blown leaves Crane's old scrap bots on guard (a fight) / tracked: none; the Syndicate's core sold means no lookout (a fight) / handed over: none. Beats and seen bits kept. | #7 #8 |
| 8 | The Ceremony's pick (4) was named once, in the Safehouse's first beat. | Most Wanted: the kid you pulled clear wanted to help / the news crew films your rescue (carry); Crane's medal / the keycard copy opens the prison van (break). | #2 #3 |
| 9 | The Safehouse's pick (5) was named once, in Framed. | Confession: Lodestar on the name you told or kept (the hunters' hold); Uneasy Truce: Vanta's terms remember the deal or the bigger cut (talk). | #2 #9 |
| 10 | Framed's pick (1) ended at The Copy. | Live: the producer on your bridge rescue or chase; the stage screens' codes from Radiant's core / the van's cash paid the stagehand. | #2 |
| 11 | The Copy's pick (3) ended at The Signal. | The Line's Skylance fight: your twin's core taught Patch how fakes move / no copies left; the Echo Drone buzzes at Skylance / the twin's buyer wants Skylance. | #2 #3 |
| 12 | The Signal's pick (2) ended at Live. | The Archive: the insider's codes or her silence (relay hold); the shared feed's fame / the unpaid ransom (vault lock). | #2 |
| 13 | Live's pick (6) ended at Most Wanted and the act 1 news. | Taken: the taken Sparks know your face / your mask (carry); Crane still flinches at your threat / hunts the footage seller (drone chase). | #2 |
| 14 | Most Wanted's pick (7) ended at The Line; the Syndicate's never changed a step. | The Old Grounds' gate fight: the tunnel family's way in / the extra bots your roof run earned; your recruits hold the road / the Spark who owes you. | #2 |
| 15 | The Line's pick (8) ended at The Archive's opening. | Besides #7, Guardian Protocol: the footage of the line you blew up / your tracker still pinging; Vanta's fakes off her core / earning back the core you sold. | #2 #7 |
| 16 | The Archive's pick (9) ended at The Old Grounds. | Stolen Light: Lodestar read June's file before Crane told it / heard it on the news; the file on the Chairman's desk / your copy worth twice as much. | #2 |
| 17 | The Old Grounds' pick (10) ended at Confession. | Guardian Protocol: June's record goes out / only her file; Hero Hall: the Spark tech hums in the van / you fight bare. | #2 |
| 18 | Confession's pick (11) ended at Stolen Light. | Taken: Lodestar on the radio with you / out on his own; Uneasy Truce's hunters: the kept secret put the Vigil beside you / your leak made them need you. | #2 |
| 19 | Stolen Light's pick (12) ended at Taken and the act 2 news. | Hero Hall: the staff know your chase / were in the crowd you shielded; the lab plans show Bulwark's back / the member you freed runs the lifts. | #2 |
| 20 | Taken's pick (13) ended at Uneasy Truce. | The Core: the freed prisoners know the conduits / the smashed cells rebuilt as conduits; the stolen cells power the van / your freed people hold the stairs. | #2 |
| 21 | Uneasy Truce's pick (14) ended at Guardian Protocol. | The Core: Syndicate crews hold the stairs / the held-back maps' vent; Become One: Vanta on the kept truce / the betrayal on hold. | #2 |
| 22 | Guardian Protocol's pick (15) ended at Hero Hall. | Become One: the hospital's nurses / the school's kids at the summit; The Core: your hideout's crews / the looted toys in the lifts. | #2 |
| 23 | Hero Hall's pick (16) ended at The Core. | Become One's Crane fight: the cores you spared / no gatekeeper left; the reprogrammed gatekeeper circles the summit / nothing left to send. | #2 |
| 24 | The Journal's YOUR CHOICES rows held one payoff each. | Each new payoff is a `later` row (64): the Journal shows it once its mission is cleared and the result card names it. | #10 |

Every choice and where it is read now (Vigil / Syndicate; "next" is the next mission's opening beat, kept):

| # | Mission | Vigil options | Syndicate options | Read before | Now also |
|---|---|---|---|---|---|
| 4 | 1 The Ceremony | Pull the Kid Clear / Catch the News Crew | Grab the Medal / Grab the Keycard | Safehouse beat | Most Wanted radio (both); Lodestar's talk |
| 5 | 2 Safehouse | Tell Your Real Name / Keep It Secret | Take the Deal / Demand a Bigger Cut | Its reply, Framed beat | Confession radio (Lodestar); Uneasy Truce: Vanta's terms; Lodestar's talk |
| 1 | 3 Framed | Save the Bridge / Chase the Fake | Grab the Data Core / Grab the Cash | Its branch; The Copy's fight or none | Live radio (both); Lodestar's talk |
| 3 | 4 The Copy | Spare the Core / Destroy It | Reprogram It / Sell It | The Signal beat; the Echo Drone, Live's arena | The Line's Skylance radio (both); Lodestar's talk |
| 2 | 5 The Signal | Trust Her / Test Her | Share the Feed / Hold It for Ransom | Its branch; Live's fight or none, Live beat | The Archive radio (both); Lodestar's talk |
| 6 | 6 Live | Show Your Face / Keep the Mask On | Threaten Crane / Sell the Footage | Its beat, act 1 news, Most Wanted beat | Taken radio (both); Lodestar's talk; the memorial |
| 7 | 7 Most Wanted | Through the Tunnels / Across the Roofs | Recruit Them / Let Them Go, Owing You | Its branch (Vigil), The Line beat | The Old Grounds' gate radio (both); Lodestar's talk |
| 8 | 8 The Line | Blow Up the Line / Leave It Running | Hand It to the Chairman / Sell It Yourself | Its branch (Vigil), The Archive beat | The Archive's branch (both); Guardian Protocol radio (both); Lodestar's talk |
| 9 | 9 The Archive | Tell Lodestar / Wait Until You're Sure | Give It to the Chairman / Keep a Copy | The Old Grounds beat | Stolen Light radio (both); Lodestar's talk |
| 10 | 10 The Old Grounds | Save June's Record / Shut It Down | Take the Spark Tech / Wreck It | Its branch, Confession beat | Guardian Protocol radio (Vigil); Hero Hall radio (Syndicate); Lodestar's talk |
| 11 | 11 Confession | Stand by Him / Step Away for a While | Keep the Secret / Leak It to the News | Stolen Light beat | Taken radio (Vigil); Uneasy Truce radio (Syndicate); Lodestar's talk |
| 12 | 12 Stolen Light | Chase Crane / Shield the Crowd | Raid His Office / Free Our Member | Its branch, act 2 news, Taken beat | Hero Hall radio (both); Lodestar's talk |
| 13 | 13 Taken | Free the Prisoners First / Destroy the Cells First | Steal the Spark Cells / Free Your Own People | Its branch; Uneasy Truce's fight or none | The Core radio (both); Lodestar's talk |
| 14 | 14 Uneasy Truce | Share Patch's Intel / Hold Some Back | Honour the Truce / Plan a Betrayal | Guardian Protocol beat | The Core radio (Vigil); Become One radio (Syndicate); Lodestar's talk |
| 15 | 15 Guardian Protocol | Defend the Hospital / Defend the School | Defend Your Hideout / Loot While They're Busy | Its branch, Hero Hall beat | Become One radio (Vigil); The Core radio (Syndicate); Lodestar's talk |
| 16 | 16 Hero Hall | Spare Their Cores / Destroy Their Cores | Reprogram One / Melt Them for Parts | Its branch, The Core beat | Become One's Crane fight radio (both); Lodestar's talk |
| 17 | 17 The Core | Take His Star Emblem / Leave It With Him | Snatch a Stolen Spark / Let It Go | Its branch, Become One beat | The memorial (Patch, Vigil) |
| 18 | 18 Become One | Show Him June's Message / Just Finish the Fight | Keep the Crane Name / Put Your Own Name Up | Its ending scene, act 3 / act3s news | The memorial (Patch, Vigil) |

Reputation and rewards are as before (each option's rep, the Act 1 titles and Credits); nothing paid changes stats.

Checked and fine (no change): the result card (its lines are the pick's `result`), the news ticker's BRIGHTHARBOR
REMEMBERS lines, the camera beats' `when` lines, the Echo Drone and Live's arena; the story flags (`flag` on every
option) are names only, read by nothing in code: every payoff reads the saved option (story.choices) directly, which
keeps old saves' meaning.

Left as found: choices 17 and 18 (the finale) pay off in Become One, the endings and the memorial only, as the story
ends there; the Syndicate has no Safehouse guide (Lodestar keeps away from the Foundry), so its picks come back on the
radio and in Vanta's terms only; Most Wanted's Syndicate pick still changes no step (its lists would need a step
added on the Vigil side too); a lasting city change for a pick (a repaired bridge, a crowd that waves) needs art.

For Lane B (not changed here): citizens that react to a specific pick (the bridge crews, the shielded crowd, the
school's kids) would sell the callbacks in the open city; the prologue film, creator, cosmetics, sounds and the
popup layout were not touched.

## Eleventh pass (2026-11-24)

Why: nate, Everything Left 829: "having difficulty destroying terrain. Abilities and powers don't really seem to do it."
The destruction and impact pillar, audited path by path: every ability, super, weapon move, field, channel, slam, throw
and landing from the key press to BuildingService, CraterService, SlabService and the devices' BuildingFx and GroundFx.
No new features, no save change; pins (beacon hosts, side quest roofs) stay shells; the collapse cap (3 in 6 s), the
falling and debris budgets per preset and the hole part cap are unchanged. Tests in `tests/polish_pass11_test.luau`
(`ONLY="Polish pass 11"`; #9 is the table test over every damaging row of all 29 sets). Studio checks 2060-2075.

| # | Found | Fix | Test |
|---|-------|-----|------|
| 1 | The park's lawns and the seabed never dug for a skill: Terrain is written on a 4-stud voxel grid, and a 700-damage crater (3.2 studs, under 2 deep) carved 0 voxels, so it fell back to a drawn mark. | A Terrain bowl is at least `ground.terrainMin` (radius 5, 3.5 deep): every Terrain crater opens at least a 2 x 2 voxel hole (`CraterRules.terrainR`, `bowlDepth`). Part ground keeps its sizes. | #1 |
| 2 | Terrain dents never dug at all: a dent dug only from 3.5 studs (about 900 damage), but dents are hits under 600, and even then under 2 studs deep. | `marks.dig` 3.5 -> 2.2 and `marks.terrainMin` (4.5, 3 deep): every dent on the lawn digs. | #2 |
| 3 | The voxels read for a bowl's heal covered only the radius-scaled depth. | `CraterRules.region` reads down to the floor depth too, so the heal writes back everything dug. | #2 |
| 4 | A damaging field ticked robots for its whole life but broke things only at its cast (Blade Storm, Ember Ring, every summon and storm without its own tickStruct). | Every 2nd tick breaks 30% of the move's structure damage (at least 200) within 0.6 of its reach; a summon at the robot it strikes (`Destruction.tickStruct`, `BuildingState.tickStruct`, CombatService `tickBreak`). Not Zero Hour (its break lands at the end). | #7 |
| 5 | A held channel (Freeze Beam, Night Siphon, Hundred Fists, Maul) broke nothing until its last blow. | Its ticks cut the wall or street at its target the same way. | #7 |
| 6 | A super field's ticks would have carried the super's x3 and x1.5. | Ticks break as a skill's; the cast and end blasts keep the super's numbers (phones: no tick floods). | #7 |
| 7 | Ki Blast (coeff 2.0), Shockwave Stomp and five weapon moves had their own structDmg below what any skill of their damage breaks (600 against 1,300). | A row's own number is a floor-raiser only: never less than its slot and coefficient give (`BuildingState.abilityStruct`). | #4 |
| 8 | A skill bolt blasted within its aim's width (3 to 5 studs), so Shatter's 1,430 took one wall panel and the rest was lost. | Casts blast within at least `blastMin` (skill 7, super 10) (`BuildingState.blastRadius`): Shatter now takes 3+ pieces. | #5 |
| 9 | Lines (Heaven Splitter, High Noon, Heavenfall Beam, Tsunami, Mud Wave, Energy Lance, Root Eruption) broke only where they ended. | A spot every 16 studs on the way (at most 4), each 40% of its structure damage within 6 studs (a super's x3 and x1.5) (`BuildingState.lineSpots`). | #6 |
| 10 | Craters were 5 a second for the whole server; one line super now uses up to 5. | `ground.perSecond` 5 -> 8 (maxLive, the hole caps and the part cap unchanged). | #3 |
| 11 | Real holes stopped at 3 in a 32-stud cell though the craters' own cap went to 5 on 2026-11-23, so one fight on a road stopped digging. | `ground.slab.perCell` 3 -> 5. | #3 |
| 12 | A heavy hit 0.8 to about 2 hole radii from a live hole (where holes may not overlap) only scorched. | `deepen.near` 0.8 -> 1.5: it digs the hole there deeper and starts its life again. | #3 |
| 13 | Impact notices (cracks, the street knocked loose) were 6 a second for the whole server: in a busy server most heroes' hits showed nothing on the devices. | 6 a second in each 64-stud area, 18 a second on the server (`BuildingState.notice`). | #11 |
| 14 | A power's hit that knocked pieces out reached the devices with the next 2 Hz batch: the hole opened up to 0.5 s after the hit's flash and sound. | The pieces go out within 0.1 s (`Destruction.hitFlush`, BuildingService `flushSoon`), once a window. | #12 |
| 15 | The devices' crack and chip rays saw only the City folder: a Damaged building's drawn pieces (in CityFx) never cracked or chipped, so hitting what was left of a wreck showed nothing. | The rays see the Wreck_ pieces too (every other CityFx part is made unqueryable). | #13 |
| 16 | A crack on a wreck piece would hang in the air once that piece went. | A crack on a piece is parented to it and goes with it. | #13 |
| 17 | (same) knocked-out, falling and collapsing pieces. | `uncrack` on every piece that is knocked out, falls with a storey or comes down in a collapse. | #13 |
| 18 | A thrown bench, mailbox or cone (light) broke nothing and marked nothing where it landed. | `Throw.weights.light.struct` 0 -> 200: it scorches the street and chips walls. | #8 |
| 19 | A thrown dumpster, wreck or robot (medium) only scorched (300). | 300 -> 650: it knocks a piece out and digs a small hole. | #8 |

Checked and fine (no change): every damaging row of every set breaks at least one piece at a wall (basics in two hits) and marks the ground, skills and supers dig (#9); pinned buildings stay shells under tick breaks and line spots (#10); leaps, throws, echoes, counters, marked bursts and end blasts (pass 3) land where they should; rams, drops and pounds (ImpactService) pass their phase and caps; vehicles flip from any hit of a piece or more; the collapse hold (stepHeld) brings every held building down.

Left for Studio (not provable headless): how a 2 x 2 voxel Terrain bowl reads on the park lawn; whether 18 impact notices a second stay smooth on a Low phone in a crowd (Studio 2066).

## Twelfth pass (2026-11-24)

Why: nate's standing rule (2026-11-21, "we need to keep mobile players in mind"): every move playable and comfortable on
a phone and on a pad. Audited every keyboard action through InputController, MoveController, CameraController,
CombatClient, GadgetClient, LockClient, AimPreview and ChargeRules, the skill buttons' hold-to-aim and charge, grabs
and throws, and the PvP and Downed flows' controls, on touch (thumb reach, 44 px, the stick, the camera) and on a pad.
No new features, no save change, no new title bits. Tests in `tests/polish_pass12_test.luau` (`ONLY="Polish pass 12"`;
#18 is the table test that every keyboard action has a touch route (Config.Input.touch) and a pad route (PadScheme),
#19 lays out the HUD, REVIVE and the Crater warning headless on three phones). Studio checks 2200-2219.

| # | Found | Fix | Test |
|---|-------|-----|------|
| 1 | Touch and pad casts went through 0.45 of the whole screen while the crosshair is drawn at 0.45 of the HUD's safe area (under the top bar): a phone's cast aimed 25 to 30 px above the crosshair. | InputController.aimRay casts through the crosshair's real centre (ScreenPointToRay), else TouchLayout.aimPoint; Config.Ui.aimY holds the 0.45 for both. | #1 |
| 2 | The soft lock's camera ease told a player turn from its own by the yaw moving 0.3 degrees in a frame, so a slow thumb or right-stick turn (under 18 degrees a second) counted as no turn and the ease pulled against it. | InputController.looking(): a finger dragging the open screen, a held skill's aim drag, the right stick past its dead zone or the right mouse button dragging (Config.Input.look.recent 0.15 s); LockClient waits for it. | #2 |
| 3 | Losing focus mid-press left L3 or R3 counting as held (the next tap did nothing, or sneaked), the right-side touch stick pushing and the right stick turning. | WindowFocusReleased clears the stick clicks' tap-or-hold, the touch stick, the right stick and the camera touches. | #3 |
| 4 | "Any key or tap" skipped a super's cut-in and a boss's 2.2 s entrance, and a stick nudge or a thumb on the move stick counts: phone and pad players moving never saw them. | Moving does not skip (TouchLayout.skipsShot: thumbsticks, the mouse, a touch in the move stick's zone); buttons, keys and other taps still do. | #4 |
| 5 | The skill button's charge ring ran its own clock from the press with the plain charge numbers, so a key held on a cooldown showed a charge, and a charge-up power with its own charge.max would show full early. | The ring is the real hold's (CombatClient.holdState). | #5 |
| 6 | A skill still cooling down showed its aim, started the charge, the pose and the charge slow when held, then went off on nothing at the release. | No hold more than Config.Combat.charge.early (0.35 s) before ready; still held when it gets there, the hold starts then. | #6 |
| 7 | The left-handed and one-hand stick's ring was drawn a notch's width (47 px) off the thumb on notched phones. | Drawn at the touch less the HUD's own inset offset. | #7 |
| 8 | The gadget (Grappling Hook) went along the camera's look: above a phone's or pad's crosshair, and never where the mouse pointed. | GadgetClient.aimDir: from the hero toward what the aim ray hits. | #8 |
| 9 | Hands full, a pad could set a thing down only with B on the ground (B is Down in the air). | X (which casts nothing with the hands full) sets down anywhere; the prompt names it (Config.Input situational SetDown). | #9 |
| 10 | REVIVE took only a tap or a click: a pad could not revive a squadmate at all. | The interact key revives (B on PC, X on a pad, situational Revive); X casts nothing and grabs nothing beside a Downed hero; the button names the key. | #10 |
| 11 | On a pad GIVE UP, HELP, the respawn pick, CHOOSE LOADOUT, the Crater's LEAVE and the rematch card's ACCEPT and NO could not be reached. | Each registers with Kit.padFocus (no auto-select, so the stick still crawls): a tap of VIEW goes into it, B lets go (B says NO on the rematch card). | #11 |
| 12 | At a phone's fit (0.8) or the 80% Button size LOCK drew 40 px and SWAP, AWAKEN, GADGET and DOWN 43 px. | Slots 54 -> 55, LOCK 50 -> 55 moved 4 out and 6 down (clear of FLY): every cluster button 44 px or more on every phone, apart, off the stick. | #12 |
| 13 | REVIVE (bottom centre, 180 px up) lay over GADGET and BLOCK on a phone; REMATCH after respawn took the same spot. | On touch both take the corner card's box (Kit.cornerCard / TouchLayout.cornerCard: over the display-only radar and status card, above the stick). | #13, #19 |
| 14 | The Crater warning bar (420 px across the top centre) lay over BLOCK and AWAKEN on a phone, and its LEAVE took taps meant for BLOCK. | On touch it takes the corner card's box, LEAVE at least 44 px. | #14, #19 |
| 15 | Downed on a phone, GIVE UP lay in the move stick's zone: a thumb going down to crawl could give up the revive. | On touch GIVE UP sits on the side away from the stick and HELP on the stick's side (mirrored left-handed). | #15 |
| 16 | Left-handed and one-hand play: every push of InputController's own right-side stick also turned Roblox's camera (only Roblox's own stick's touches are left out of the camera's drag). | An Active see-through StickPad over its zone, under the buttons, takes the stick's touches; the stick starts on it unless a button over it took the tap (GetGuiObjectsAtPosition). | #16 |
| 17 | Only Gamepad1 was the pad: a controller back from a disconnect (Gamepad2 and up) skipped the quick and menu layers (B in a screen was Down) and never switched the HUD to pad hints. | Every Gamepad slot is the pad (InputController.isPad, by name). | #17 |
| 18 | Nothing listed how each action is reached on touch. | Config.Input.touch: every action's touch route (cluster, dock, stealth, hold, via, prompt), checked against the place's code with PadScheme's pad routes. | #18 |

Checked and fine (no change): flight up and down on touch (LEAP reads UP, DOWN reads DOWN while flying) and on a pad
(A, B); Barrel Roll on touch (stick sideways + ROLL) and a pad; the power slide and landing roll (one thumb: BOOST then
DOWN, or the stick at 95%); sneak, cloak and takedown on touch (StealthHud's column is 44 px or more on every phone);
LOCK held cycles targets on touch, Tab on PC, the right stick's flick on a pad; HoldPower and HoldWeapon through SWAP
(touch) and LS (pad); every screen through the top row and its MENU drawer (touch) and the VIEW layer (pad); Block on
LB and the shield button; hold-to-aim drag on every skill button and the super; beams pour while held on every device;
the prologue's QTEs answer a tap, a key and a pad button (Lane B's).

Left for Studio (not provable headless): the aim ray through the crosshair (2200), the stick pad keeping the camera still
in left-handed and one-hand play (2213), the ring under the thumb on a notched phone (2206).

Left for Lane B (not touched here): Hero Hall's terminal screens say "Press the button to ..." on touch
(InputController.promptKey's touch word) and are drawn once, so they keep a PC or pad key after the device changes; the
prologue's QTE prompts were not re-audited.

Left for nate: REMATCH after respawn has no pad route (a VIEW focus on it would take VIEW from the top row for 45 s; X is
Skill 1 then). The Crater warning and REVIVE share the touch corner box and could show together in the Crater's ring.

## Thirteenth pass (2026-11-24)

Why: balance across every power path (5 archetypes, 28 paths, weapons, mobility picks, borrowed skills, supers,
Awakening, gear perks) under the pillars: the power fantasy, variety, nothing sold changes stats, and no path a trap.
A pure Lune sim over the real data (`tests/balance_sim.luau`: Config.Abilities through AbilityRules.effective,
CastPlan's geometry, Formulas, GearMath, MorphRules) measures every path at levels 5, 15, 25 and 40 with a typical
build (the best loadout within the slots and the 52-point cap, ranks 1/2/3/5, the super from 25) and typical gear (7
pieces at the hero's level, Uncommon/Rare/Epic/Legendary): single-target damage a second, crowd damage a second on a
6-robot squad, time to kill each story boss kind (flyer, tank, duelist, brute), effective health over a minute with the
path's own defences, control seconds and mobility. Every fix is a number in an existing row (damage, power buff,
heal, cooldown share, cone); no new feature, no save change, no title bits, no Robux item or weapon touched. Tests in
`tests/polish_pass13_test.luau` (`ONLY="Polish pass 13"`; `BALANCE_REPORT=1` prints the whole table). Studio checks
2220-2239.

The band (each ratio to the roster median at that level, then to the archetype's own median): Rogue single target
0.75-1.25; every other archetype damage (geometric mean of single and crowd) 0.75-1.25; Powerhouse and Shapeshifter
effective health 0.65-1.8; a Mystic brings control or health at 0.75+; no trap (overall under 0.6, or damage and
health both under 0.8); nobody at 1.25+ in single, crowd and health together; from 25 one super cast's worth 0.65-1.6.

Before and after (each archetype's lowest and highest path, damage to its archetype median; Rogue single target):

| Level | Elemental | Rogue | Powerhouse | Mystic | Shapeshifter |
|-------|-----------|-------|------------|--------|--------------|
| 5 before | 0.49 Tide - 1.50 Nature | 0.81 - 1.10 | 0.92 - 1.11 | 0.84 Light - 1.39 Dark | 0.52 Mimic - 1.26 Colossus |
| 5 after | 0.85 - 1.21 | 0.83 - 1.17 | 0.94 - 1.10 | 0.89 - 1.20 | 0.75 - 1.10 |
| 15 before | 0.42 Tide - 1.39 Nature | 0.76 - 1.07 | 0.87 - 1.12 | 0.73 Light - 1.36 Dark | 0.56 Mimic - 1.30 Colossus |
| 15 after | 0.76 - 1.20 | 0.75 - 1.08 | 0.89 - 1.11 | 0.87 - 1.12 | 0.81 - 1.13 |
| 25 before | 0.48 Tide - 1.66 Nature | 0.89 - 1.19 | 0.81 - 1.09 | 0.84 Mind - 1.59 Dark | 0.60 Mimic - 1.30 Colossus |
| 25 after | 0.83 - 1.20 | 0.76 - 1.09 | 0.83 - 1.03 | 0.86 - 1.11 | 0.86 - 1.03 |
| 40 before | 0.62 Frost - 1.71 Nature | 0.98 - 1.22 | 0.79 - 1.13 | 0.61 Light - 1.76 Dark | 0.54 Mimic - 1.02 |
| 40 after | 0.86 - 1.24 | 0.85 - 1.10 | 0.84 - 1.11 | 0.76 - 1.15 | 0.82 - 1.02 |

Band flags 77 -> 0: damage outside the archetype band 29 -> 0, Powerhouse and Shapeshifter health 9 -> 0 (Colossus
1.95-2.91, Beast), traps 5 -> 0 (Reality at 5 and 25, Pulse at 15 and 25, Fire at 40), best at everything 5 -> 0
(Colossus at 5, 15, 25 and 40, Dark at 40), supers 29 -> 0 (one cast's worth 0.44-4.37 of the median -> 0.66-1.53).
Skills in no best build at any level: 3 (Overcharge, Quickening, Weightless) -> 1 (Weightless, pure travel).

| # | Found | Fix | Test |
|---|-------|-----|------|
| 1 | Summons out-hit every path: Sprout Brood and Umbral Legion's 5 minions at 0.45 each made Nature and Dark best at everything (Nature 1.50-1.71, Dark 1.36-1.76 of the Elemental and Mystic medians) and the top borrow for every archetype. | Sprout Brood minionCoeff 0.45 -> 0.12 (Thornback Brood 0.75 -> 0.18), Umbral Legion 0.45 -> 0.12 (Bone Legion 0.6 -> 0.2), Nightfall 0.5 -> 0.22, Elderwood Rising 0.9 -> 0.6. | #1 |
| 2 | Size (Colossus) was best at everything at 5 to 40 (health 1.95-2.91 of the Shapeshifter median): Grow's power stays after Shrink, and the tiny form crits every hit. | nate's Grow numbers kept (+45% power, 30% less damage taken, 15 s) and Shrink's 25 s kept (nate's "Shrink doesnt last long enough"): Grow cd 26 -> 34, heal 0.15 -> 0.05 (Growth Spurt 0.3 -> 0.1); Shrink cd 30 -> 34, evade 0.4 -> 0.3 (shapeshifter_test's floor), tinyBonus 0.1 -> 0.05 (Pinpoint Strike 0.4 -> 0.25), Long Shrink +10 -> +5 s; Car Toss 2.4 -> 1.95, Boulder Fist 2.2 -> 1.55; the giant's swipe 0.7/0.7/1.0 -> 0.6/0.6/0.9, cone 140 -> 120. | #2, #2b |
| 3 | Form supers' power buffs over 20-30 s were worth 2 to 4 times a super's median (Titan Form 3.43 at 40). | Titan Form power 0.5 -> 0.15; Chimera Stampede power 0.4 -> 0.15, coeff 0.35 -> 0.25, end 4.5 -> 3.5; Apex Rampage value and attack speed 0.5 -> 0.1, coeff 0.35 -> 0.25, end 3.0 -> 2.8 (still 3x any Beast skill, shapeshifter_test); Siege Mode power 0.4 -> 0.25; Mech Suit coeff 0.6 -> 0.25, power 0.25 -> 0.15. | #3, #3b |
| 4 | Plain damage supers were worth under 0.65 of the median. | Dawnburst 3.5 -> 5.5, Blizzard Dome 0.5 -> 0.75, Meteor Leap 4.5 -> 5.2, Heavenfall Beam 4.8 -> 5.4, Thunder Drop 4.0 -> 4.8, Tsunami 4.0 -> 4.8, Singularity end 4.0 -> 4.6, Psychic Storm end 4.0 -> 4.6, Heaven Splitter 4.2 -> 4.8. | #4 |
| 5 | Tide was half the Elemental median at every level (0.42-0.49). | Riptide 0.2 -> 0.55 and 3 -> 4 s, Bubble Prison 0.4 -> 0.8, Geyser 1.4 -> 2.0, Wave Surf trail 0.2 -> 0.35. | #5 |
| 6 | Frost fell to 0.62 at 40. | Frost Nova 1.0 -> 1.5, Shatter 2.2 -> 2.8 (Splinters splash 0.5 -> 0.75), Freeze Beam 0.35 -> 0.5, Rime Breath 0.12 -> 0.18. | #6 |
| 7 | Light (0.61-0.84), Mind, Pulse and Reality low; Pulse and Reality were traps. | Prism Beam 1.0 -> 1.5, Flash 0.3 -> 0.5, Halo Blades 0.3 -> 0.35, Gravity Well 0.2 -> 0.3, Repulse 1.2 -> 1.4, Telekinesis 2.0 -> 2.3, Rubber Reality 0.45 -> 0.6, Flip Panel 0.2 -> 0.28, Sketch Drop 1.5 -> 1.7, Glitch Slice 0.9 -> 1.0. | #7 |
| 8 | Earth low once Nature came down. | Stone Pillar 1.2 -> 1.4, Mud Wave 1.1 -> 1.3, Vine Snare 0.3 -> 0.4. | #8 |
| 9 | Beast's health over the Powerhouse band (Wild Mend's 30% every 20 s). | Wild Mend cd 20 -> 28 (nate's 6% x 5 = 30% kept); Primal Roar 0.9 -> 1.2 (was under every Beast pick). | #9 |
| 10 | The tanks Juggernaut (0.79-0.92) and Titan low in damage, with guards under their hits. | Brace 3 -> 4.5 s and 0.4 -> 0.5, Iron Hide 0.35 -> 0.45, Challenge 0.2 -> 0.3, Unstoppable 1.2 -> 1.4, Girder Swing 1.8 -> 2.0, Bulldoze 0.8 -> 1.0, Haymaker 3.0 -> 3.6. | #10 |
| 11 | Morph's forms: the Ramhorn's gore and the tendril basic out-hit the forms' own skills, the Ramhorn was no tougher, Many Arms was a dead pick. | Ramhorn basic 1.4 -> 1.25 (Config.Morph), Ramhorn mitigation 0.2 -> 0.3, Tendril Lash cone 130 -> 110, Prowler attack speed 0.3 -> 0.2, Many Arms 0.2 -> 0.3. | #11 |
| 12 | Mimic 0.52-0.60 of the Shapeshifter median before it has moves to copy. | Liquid Slide 0.55 -> 0.8, Material Skin 0.6 -> 0.9, Blade Arms 1.4 -> 1.9, Echo Shot 1.2 -> 1.4, Quicksilver Jab 0.6 -> 0.7. | #12 |
| 13 | Gadgeteer (Engineer) lowest Rogue, its damage all in the turret. | Turret Drop 0.4 -> 0.3, Grapple Yank 0.8 -> 1.1, Shock Mines 1.6 -> 1.8. | #13 |
| 14 | Shadow: the clones carried it; Wall Run Strike's end blast beat Night Mark at the same cost. | Shadow Clones 0.35 -> 0.28, Wall Run Strike end 1.4 -> 1.2. | #14 |
| 15 | Overcharge and Quickening were in no best build at any level. | Overcharge 0.25 -> 0.4 and 6 -> 10 s, Quickening 0.2 -> 0.3. | #15, the no-dead-picks test |
| 16 | Strictly worse than a path-mate at the same cost and role. | Pressure Front 1.2 -> 1.5, Repel Wave 1.1 -> 1.3, Primed Pitch 1.3 -> 1.5, Chain Lightning 1.2 -> 1.35, Dilation Dome 0.15 -> 0.22, Thousand Cuts 0.35 -> 0.45, Trick Shot 1.8 -> 2.0 (the Rogue skill ceiling). | #16 |
| 17 | Energy over the band at 40 (Burn Bright's detonations on every basic). | Burn Bright 0.45 -> 0.35 (Critical Mass 0.75 -> 0.55). | #17 |
| 18 | Fire a trap at 40 (overall 0.58: top damage, the lowest health). | Heat Haze 0.3 -> 0.4 and 5 -> 6 s. | #18 |
| 19 | Volt over the band at 40 once Chain Lightning came up. | Static Field 0.3 -> 0.22. | #19 |
| 20 | Nothing measured the paths against each other. | `tests/balance_sim.luau` and the band tests at 5, 15, 25 and 40, the trap and best-at-everything test, the super band and the no-dead-picks test. | the band tests |

Checked and fine (no change): Rogue single target was inside its band; Spirit and Sound needed nothing; Awakening
(15 s, filled from hits) and the archetype passives (Attunement, Opening crits, Stand Firm, Anchor, Adapt) sit inside
the band with every path; travel picks (Weightless and the mobility picks) are travel, not damage; weapons at 25 are
within about 0.75-1.25 of the median skill rate apart from the shields (below); gear perks scale every path alike.

Left for Studio: minion uptime (the sim keeps summons out 75% of their time, 2229); the form supers still feel like a
power-up (2224); Shrink's crits after the cut (2222).

Left for nate: borrowing one cross-archetype skill still gives 30-80% more single-target damage in the sim, mostly by
replacing a utility skill (Telekinesis, Shrink's tiny crits work for anyone; summons less now); the cap is
Config.Abilities crossMax 2, a design call. The Epic 2-piece +8% damage sets exist only for Volt, Frost, Titan, Pulse
and Blade (a set for every path is content, not a number). Shields read low on damage (Tower Shield 0.42 single,
Round Shield 0.63, Sai 0.75, Sword and Shield 0.77 of the median at 25) by design (they block); the Robux weapons
(Chain Whip, War Fan, Yo-yo, Rope Dart, Boomerang, Trick Cards) were not touched and Trick Cards sits at 1.24/1.50,
but they are sold, so nothing changed. Snow Wall and Fair Wind block shots and help allies, which the sim does not count.

## Fourteenth pass (2026-11-24)

Why: the weapons and gear, the follow-up to pass 13 (which measured only the power paths). A weapon pairs with any
power, so `tests/balance_sim.luau` now has `Sim.weaponMeasure`: every weapon's whole kit (its M1 and Z X C V,
ranked like skills at 1/2/3/5) on one neutral hero (a Powerhouse, no damage passive) with typical gear at levels 5,
15, 25 and 40; weapon moves keep their own numbers (no Combat.powerDamage) and no super is cast. It measures single
and crowd damage a second, effective health from the kit's own guards (mitigation, resist, stuns on the attacker:
the shields' blocking credited, all four keys being on the bar), the cover a kit gives allies, control, and each
move per cooldown and per second it holds the hero. Every fix is a number in an existing row (and two `splash`
values on bolts named for a blast, an existing field); no new feature, save change, title bit, price, Robux item or
shop change; every weapon keeps its look, moves and identity. Tests in `tests/polish_pass14_test.luau`
(`ONLY="Polish pass 14"`; `BALANCE_REPORT=1` prints the weapon table, the gear sets and the borrow report). Studio
checks 2240-2269.

The band (each ratio to the median of the earned weapons, Rack and free, at that level): every earned weapon's
damage (geometric mean of single and crowd) 0.75-1.25; every sold weapon (the six Exotics, Robux only: "nothing sold
changes stats") at or under the earned median in damage and under the earned band's top in single and crowd, at
every level and with only M1 and Z open; shields guard (effective health 1.1+) and damage x health 0.9+; no dead
pick (damage x health 0.85+); no move strictly worse than another on its weapon; every held move (a channel or a
0.4 s+ wind-up) beats its own weapon's M1 by 1.15x for the time it holds the hero; the Epic 2-piece sets keep their
paths inside pass 13's archetype band.

Before and after (earned weapons' lowest and highest damage; the strongest sold weapon; Trick Cards single /
damage; Tower Shield damage / effective health; Crossbow damage; band flags):

| Level | Earned range | Top sold | Trick Cards | Tower Shield | Crossbow | Flags |
|-------|--------------|----------|-------------|--------------|----------|-------|
| 5 before | 0.71 Crossbow - 1.26 Trident | 1.12 Trick Cards | 1.24 / 1.12 | 0.80 / 1.27 | 0.71 | 6 |
| 5 after | 0.78 Arm Cannon - 1.21 Greatsword | 0.94 Yo-yo | 0.98 / 0.88 | 0.91 / 1.27 | 0.79 | 0 |
| 15 before | 0.71 Crossbow - 1.27 Trident | 1.19 Trick Cards | 1.30 / 1.19 | 0.78 / 1.29 | 0.71 | 6 |
| 15 after | 0.79 Arm Cannon - 1.21 Greatsword | 0.95 Yo-yo | 1.01 / 0.93 | 0.88 / 1.29 | 0.82 | 0 |
| 25 before | 0.71 Crossbow - 1.29 Trident | 1.22 Trick Cards | 1.29 / 1.22 | 0.75 / 1.31 | 0.71 | 6 |
| 25 after | 0.81 Blaster Pistol - 1.22 Greatsword | 0.96 Yo-yo | 1.00 / 0.94 | 0.85 / 1.31 | 0.84 | 0 |
| 40 before | 0.75 Tower Shield - 1.29 Trident | 1.25 Trick Cards | 1.31 / 1.25 | 0.75 / 1.41 | 0.75 | 4 |
| 40 after | 0.86 Tower Shield - 1.22 Greatsword | 0.99 Trick Cards | 1.03 / 0.99 | 0.86 / 1.41 | 0.87 | 0 |

Pass 13's shield numbers (Tower Shield 0.42, Round Shield 0.63, Sai 0.75, Sword and Shield 0.77) were one move's
rate against the power skills; with the whole kit and the guards credited, Round Shield (0.89-0.93 damage, 1.12-1.18
health), Sword and Shield (1.00-1.04, 1.14-1.22) and Sai (0.98-1.02, 1.11-1.16) were already fine. Only Tower Shield
sat on the floor. Held moves under 1.15x their M1 before: 8 -> 0 (Whirlwind 0.98x single, Long Spin 0.90x and Dragon
Flurry 0.94x crowd, Windmill 1.01x). Strictly worse moves: 3 -> 0. Sold weapons over the earned median: 4 (Trick
Cards, War Fan, Rope Dart, Chain Whip) -> 0; with M1 and Z only, 3 -> 0.

| # | Found | Fix | Test |
|---|-------|-----|------|
| 1 | Trick Cards (Robux) the strongest weapon in the game: single 1.24-1.31, damage 1.12-1.25; Card Storm's field (6.2 single a cast) beat every other weapon's V. | Card Storm 0.5 -> 0.3 a tick, end 1.4 -> 1.0; Sticky Aces' pop 1.6 -> 1.2; Card Flick 0.42 -> 0.34; Fanned Deal 1.3 -> 1.2; Card Wall 1.6 -> 1.5. Look and moves kept. | #1, sold band |
| 2 | War Fan (Robux) over the earned median (1.09-1.10). | Wind Slash 1.6 -> 1.3, Gust 1.4 -> 1.3, Typhoon 0.55 -> 0.45, Fan Strikes 0.55 -> 0.48 (hits 0.48/0.48/0.57/0.88). | #2 |
| 3 | Rope Dart (Robux) over the median (1.11 at 5); 1.39 crowd with M1 and Z only; Long Spin under its own M1 in crowd. | Dart Spin 0.55 -> 0.42 (hits 0.42/0.42/0.49/0.77), Serpent Strike 2.6 -> 2.4, Viper Snap 1.7 -> 1.6; Long Spin 0.35 -> 0.4, Wrap and Pull 1.3 -> 1.5. | #3 |
| 4 | Chain Whip (Robux) crowd 1.26 at 5 (1.31 with M1 and Z), all from the lash's reach. | Lash Combo 0.6 -> 0.48 (hits 0.48/0.48/0.57/0.88), Pull Lash 1.3 -> 1.5. | #4 |
| 5 | Trident over the band (1.26-1.29): Riptide Return's echo and Geyser Spike out-hit every X and C. | Riptide Return 1.3 -> 1.1, Geyser Spike end 1.2 -> 0.9. | #5 |
| 6 | Crossbow a dead pick (0.71, no niche); Blast Bolt hit one robot and was strictly worse than Heavy Bolt. | Blast Bolt 1.6 -> 1.8 with splash 0.75 (it blasts now), Net Bolt 1.0 -> 1.3, Heavy Bolt 1.8 -> 2.0, Bolt Shot 0.75 -> 0.8. | #6, no dead picks |
| 7 | Blaster Rifle the lowest ranged pick (0.78). | Scatter Round 1.4 -> 1.6, Concussion Round splash 0.5. | #7 |
| 8 | Tower Shield at the band floor (0.75) even with its guards credited. | Shield Shove 0.65 -> 0.75 (hits 0.75/0.75/0.85/1.2), Ram 1.5 -> 1.8, Fortress Slam 2.5 -> 2.8. | #8, shields |
| 9 | Twin Blades' Whirlwind did less a second held than mashing M1 (0.98x single). | 0.3 -> 0.38. | held moves |
| 10 | Claws' Shred barely over the M1 (1.04x). | 0.3 -> 0.36. | held moves |
| 11 | Nunchucks' V, Dragon Flurry, under the M1 in a crowd (0.94x). | 0.45 -> 0.6. | held moves |
| 12 | Nunchucks' Whirl Chain about the M1 (1.1x). | 0.3 -> 0.36. | held moves |
| 13 | Tonfa's Spinning Strikes 1.17x single. | 0.35 -> 0.42. | held moves |
| 14 | Martial Arts' V, Hundred Fists, 1.21x the M1 and under Sweep Kick a cooldown. | 0.35 -> 0.42. | held moves |
| 15 | Greatsword's Spin Cleave strictly worse than Charged Overhead (longer cooldown, less in every way). | 0.45 -> 0.55. | strictly worse |
| 16 | Great Axe's Spinning Cleave about the M1 in a crowd. | 0.45 -> 0.55. | held moves |
| 17 | Bo Staff's Windmill equal to the M1 in a crowd. | 0.35 -> 0.42. | held moves |
| 18 | Power Gauntlets' Shockwave: Shock Punch's hit at a longer cooldown. | 1.6 -> 1.9. | #18 |
| 19 | Boomerang (Robux, under the median) Twin Rang strictly worse than Return Strike. | 1.5 -> 1.8 (Boomerang stays under the median). | strictly worse |
| 20 | The Epic 2-piece +8% put Volt over the Elemental band (1.30 at 25, 1.34 at 40). | Bolt Ride (DashStrike) 1.5 -> 1.2, Static Field cd 12 -> 15 (pass 13's Chain Lightning and Static Field pins kept); now 1.21 and 1.24 with the set. | #20, sets |
| 21 | Nothing measured the weapons. | `Sim.weaponMeasure` / `Sim.weaponTable` in tests/balance_sim.luau and the band tests. | the band tests |

Checked and fine (no change): Round Shield, Sword and Shield and Sai (above); every wind-up move (Charged Shot,
Power Shot, Railshot, Mega Beam, Charged Overhead, Executioner, Mountain Cleave, Valor Strike) is 1.9-3.4x its M1 a
second held; ranged weapons trade crowd (0.65-0.95) for reach and single target (0.9-1.2), which the sim does not
credit; buff keys (Brace Up, Wall Up, Block Stance, Guard Stance, Frenzy, Glide Step) are never cast in a damage
fight by design (their worth is in the health column or travel); Yo-yo and Boomerang were already under the median.

Gear sets: the Epic 2-piece (+8% to that set's powers) exists for Volt, Frost, Titan, Pulse and Blade only. With it
Frost 0.93, Titan 1.07-1.20, Pulse 1.10-1.24 and Blade 1.07-1.11 stay inside the band; Volt went over and was trimmed
(#20). The other 23 paths are not traps without one (pass 13's band holds bare), so they lose at most 8% against a
set path with two matching pieces, and only at Epic (Legendary pieces carry perks, which every path uses). A set
for every path is content (23 new set rows, 4-piece ability changes, set styles in GearArt and drops), not a number:
left for nate. The +8% itself is the spec's number and is kept.

Left for nate: borrowing one cross-archetype skill (crossMax 2, nate's call, unchanged) adds 0-42% single target at
25 (Mind x1.42, Spirit x1.36, Gadgeteer x1.32) and 2-80% at 40 (Sound x1.80, Magnet x1.59, Tide and Nature x1.57),
mostly Telekinesis, Savage Frenzy and Burn Bright replacing a utility skill; the borrowed skill is the path's best
pick almost everywhere. A cap per borrow (e.g. borrowed skills at x0.8) would be a design change. The sold weapons
come down (Trick Cards about 20%, War Fan, Rope Dart and Chain Whip 5-12%): players who bought them may notice;
nate may want a patch note.

## Fifteenth pass (2026-11-24)

Why: nate, "missions glitchy". A hunt for crashes, soft-locks and edge cases in the missions lane: a hero leaving,
dying, Downed, respawning, rejoining, switching slots, fast travelling or disconnecting in the middle of a step.
nate cannot read logs, so every case must end in a clear state (home, standing, a toast), never in silence. Each
problem was reproduced first on the real MissionService through the missions walker (`tests/missions_walk_test.luau`,
new stub fields only) or as a pure rule; the pass 15 tests fail 8 checks on the base code. No new feature, save
version or title bit. Tests in `tests/polish_pass15_test.luau` (`ONLY="Polish pass 15"`). Studio checks 2270-2289.

| # | Problem | Fix |
|---|---|---|
| 1 | A carried car, prop or held robot rode along into a mission pocket or the HQ on a server move | `SafehouseService.Moving` fires before every server move; ThrowService sets the carry down |
| 2 | A carried citizen went into the pocket too (or a mission citizen was sent home in the arms on LEAVE) | SiteKit sets a carried citizen down on Moving, prompt back on |
| 3 | A choice card stayed asked of a member who left the run (the vote waited on them) | releaseMember cancels the leaver's ask (`StoryService.cancelAsk`) |
| 4 | The leader dropping during the fade-in left the party in a pocket with no step | the travel callback starts the stage when the run is still the pocket's, not only the leader's |
| 5 | A member Downed when the run sent them home arrived still Downed | releaseMember stands them up (`DeathService.standUp`) |
| 6 | A member defeated in the pocket respawned at the pocket's map spot | `SafehouseService.backHome` moves the respawn to the run's entry |
| 7 | A member going home had a blank boss timer on the radar | releaseMember sends the real BossState (`BossService.packet`) |
| 8 | A nemesis ambush could start mid fast travel | `NemesisMath.When.traveling`, refused as "place" |
| 9 | The ambush robots stood 150 s when their owner entered a mission or the HQ | `NemesisMath.ownerAway` ends the encounter ("leave") |
| 10 | A fast-travel flight over the Crater or a control ring counted as being there | FlagService skips travelling heroes |
| 11 | An underwater commuter stayed carried into a scene | UnderwaterService lets go when `hero.scene` is set |
| 12 | A slot switch or retire left the old hero's contract sites in the world | the Loaded handler tears down the old list first |
| 13 | An event ring was held (and paid) by a hero flying over it | `SiteKit.heroesIn` skips travelling heroes |
| 14 | Defeated mid-flight left the travel screen up and the trip's after() never ran | BeaconService sends FastTravelDone and after(false) |
| 15 | Task force lobby members left out of a full run heard nothing | a missionRefused toast (busy) |
| 16 | Your Double's twin stayed when its hero left (the event never ended) | an orphaned, untouched twin ends the event |
| 17 | Skills could be cast during a mission camera beat | CombatClient refuses while a mission beat holds the camera |
| 18 | A hero could grab a block while carrying a citizen, or rescue while holding something | both refused ("hands") |
| 19 | The ambush could drop robots into a PvP zone or a safehouse | `NemesisMath.ambushSpot` tries 8 directions, skipping blocked spots |
| 20 | Stage radio lines kept playing after the run ended at home | GuideClient cancels on num 0 whatever the last packet was |

For Lane B (not changed): `SiteKit.heroesIn` now skips travelling heroes for side quest rings too (benign: a ring
cannot be held from the air). Seen and left: a stale other-side incident marker after a slot or side switch;
PhotoMode can freeze a held key (Lane B). For nate (design): an ally Downed ends the owner's nemesis encounter; world
boss rewards still go to a hero who left for a pocket mid-fight; a task force custom entry does not check inCombat,
so a channel carries into the pocket; a Downed hero who falls out of the world is not caught.

## Sixteenth pass (2026-11-24)

Why: nate, "missions glitchy", the second half of the glitch hunt. First pass 15's four leftovers (bugs, fixed),
then the device: a camera shot, a held key, a movement, a marker, a card or a glow that outlived the respawn, server
move, Downed or menu that should have ended it. nate cannot read logs, so each now ends in a clear state. Small and
safe: no new feature, save version or title bit. Plus nate's card of 2026-11-24 ("Borrowed skills hit at 80%").
Tests in `tests/polish_pass16_test.luau` (`ONLY="Polish pass 16"`): walks on the real MissionService (the walker),
pure rules, and source checks where only Studio can run it. Studio checks 2290-2319.

| # | Problem | Fix |
|---|---|---|
| 1 | A task force started from the board mid-fight: a channel or held beam carried on into the pocket | enterCustom for a task force refuses the leader mid-fight ("combat") and leaves a member mid-fight out (pass 15's busy toast); members go through `MissionRules.canJoin` (Downed, mid-flight) |
| 2 | Any server move (pocket, leg, HQ, fall set-down) kept a channel, held beam or wind-up hitting from the new spot | `CombatService.serverMoved` on `SafehouseService.Moving` ends them (rides and forms go with the body) |
| 3 | A Downed hero who fell out of the world was never caught (the fall catch needed alive) | the city's fall catch takes Downed heroes, set down still Downed |
| 4 | The same in a pocket; and a private run on the map caught nobody (the city skips scenes, the run skipped onMap) | the run's fall catch takes Downed members, and on a map site uses the world's fall line |
| 5 | World boss pay went in full to a hero who left for a pocket seconds in | `BossMath.awayTier`: away at the end and fought under `contribution.awayMin` (45 s): the floor (25%); otherwise the earned tier is kept |
| 6 | An ally Downed ended the owner's nemesis ambush (with a gloat and a new trait) | `NemesisMath.downEnds`: only the owner's own Downed (gloat); the owner defeated outright ends it quietly |
| 7 | A boss entrance or finisher shot, cut-in, blend-back, dip or kick carried across a respawn or a teleport | `CameraController.resetShots` on CharacterAdded and when the root jumps 150+ studs in a frame |
| 8 | A key held as Roblox's menu opened stayed held after it closed (sprint, climb, held aim, M1 auto-fire) | the focus-loss let-go also runs on `GuiService.MenuOpened` |
| 9 | A new body without a death (Give Up loads one) kept the old ghost phase, arc, Meteor aim and sling | MoveController's bind ends the phase and clears them |
| 10 | After a server move a Meteor arc or launch steered back to its old landing spot; a swing kept its anchor | MoveController sees the jump (allowing for a long frame) and drops arc, swing, dash and pound into the air |
| 11 | An incident whose GONE row was missed kept its marker and tracker for good | `IncidentPlan.stale`: no row for 4 keep periods (20 s): the device drops it |
| 12 | A side or slot switch left the other side's incidents up (seen in pass 15) | IncidentService sends GONE to a hero who no longer sees its side |
| 13 | Lying Downed counted as idling: Patch suggested a mission over the Downed count | no idle radio while Downed or knocked out |
| 14 | A choice card whose take-down was missed stayed on screen at home | home from a run, an open card goes |
| 15 | A device-started scene (a talk, a giver's shot) kept the camera on the old spot after a respawn | CinemaClient ends non-beat scenes on a new body |
| 16 | Downed while sneaking: the client kept sneaking (the body stays up at 1%), revived slow with no quiet | canSneak is false while Downed |
| 17 | The charge glow stayed on the old body after a respawn | ChargeFx rebuilds it on a new body |
| 18 | A held skill's aim, charge pose and slow stayed on under a mission camera beat, then cast nothing | the hold drops when a mission beat holds the camera |
| 19 | A plain Reset left a held beam, wind-up, form or ride running on the server | onReset's plain defeat cuts them like a Downed |
| 20 | A task force rejoin mid fast-travel flight went into the pocket with the trip still running | rejoin goes through `MissionRules.canJoin` |

nate's card (2026-11-24, "Borrowed skills hit at 80%"): `Config.Abilities.crossDamage = 0.8`. A skill learned from
another archetype's path (crossLevel, crossMax) deals 80% damage on every hit (robots and PvP); same-archetype borrows,
weapons, basics and supers are full (`AbilityRules.crossMult`; CombatService.rollDamage, only skills the hero learned,
so a Mimic copy is not a borrow). The skill card's damage number shows it ("0.94x (borrowed: 80%)"); the sim applies it.
Borrow report (tests/balance_sim.luau Sim.borrow, best one-skill swap, single target, BALANCE_REPORT=1 with pass 14):

| Level | Before | After |
|---|---|---|
| 25 | x1.00-1.42 (Mind 1.42, Spirit 1.36, Gadgeteer 1.32) | x1.00-1.42 (Mind 1.42, Spirit 1.36, Tide 1.31, Gadgeteer 1.30) |
| 40 | x1.02-1.80 (Sound 1.80, Magnet 1.59, Tide and Nature 1.57) | x1.00-1.57 (Sound 1.57, Light 1.55, Magnet and Dark 1.53) |

Left for nate: the 80% only touches damage, and the top borrows are mostly buffs (Savage Frenzy, Burn Bright raise all
your hits), which it does not change, so 17 paths at 40 and 4 at 25 still gain over 30% and the top is 1.57 (not under
40%). Scaling a borrowed buff's power and attack speed too (tried in the sim, not shipped) brings 40 to x1.00-1.57 still
(Sound's Telekinesis is damage) and 25 to 1.00-1.42; under 40% everywhere would need a lower number (about 0.6) or
caps on the buff borrows. That is nate's call.

For Lane B (not changed): `src/config/Story.luau` has the title key `Showstopper` twice (32 for the Showstopper chain,
then 65 for The Lost Reel, 2026-11-24): the second wins, so the Showstopper chain's title reads bit 65 (selene's one
error). Seen and left: a respawn while Awakened shows no form on the new body until the next Awakening (AuraFx).

## Seventeenth pass (2026-11-26)

Why: Awakening, forms, team-up combos and supers, end to end as one state machine (correctness, feel, readability).
Pass 16's leftover first (a respawn while Awakened showed no form on the new body), then each edge: the meter's gains
and losses, a form's size against the camera and the hit checks, the combos with 2 to 4 heroes, the supers' wind-ups
and cooldowns. Small and safe: no new feature, save version or title bit. Tests in `tests/polish_pass17_test.luau`
(`ONLY="Polish pass 17"`): pure rules (Awakening, ShiftRules, CinemaPlan) and source checks where only Studio can run
it. Studio checks 2320-2349.

| # | Problem | Fix |
|---|---|---|
| 1 | A respawn (or a rebuilt look) while Awakened: no power-up form on the new body until the next Awakening (pass 16's leftover) | AuraFx keeps the tier each Awakened hero reached; an Awakened body with no FormLook gets it back, silently |
| 2 | A hero already Awakened when a device first saw them (a joiner) showed no form | the watch starts them at their level's cap |
| 3 | An earlier Awakening's late tier steps could land on the next one | a token per Awakened change |
| 4 | Downed, a PvP defeat or a Reset kept the Awakening running (aura on the kneeling hero, power back after the respawn) | `CombatService.heroDown` ends it (`Awakening.stop`, `HeroService.endAwakening`); bots' defeat too |
| 5 | A slot switch or a Legacy retire carried the old character's Awakening, meter and form to the new one | a reload in `applyProfile` ends the Awakening, empties the meter and ends the form |
| 6 | An overkill blow filled the whole meter (the hurt gain counted the hit, not the health lost) | `Awakening.hurtShare`: only the health the hit took |
| 7 | Awaken worked on a fast-travel flight and in the creator (the 15 s ran out where nobody can fight) | `HeroService.awaken` refuses there and while Downed |
| 8 | "Skill cooldowns 35% faster" only held for casts made while awake; running cooldowns ran at the old speed | Awakening cuts each running skill cooldown by what the faster clock saves (`Awakening.cooldownCut`), the device told |
| 9 | The Awakened super hits 15% wider but the device drew (and aimed) the plain ring | `Awakening.boostSuper` (Abilities.awakening.superRadius 1.15) on the server, the device's cast and its held aim |
| 10 | A light wind-up was not kept on the hero, so a Downed, Reset or server move never cancelled it (a super's wind-up landed in the pocket) | every wind-up is kept (`light` ones are never interrupted by hits) |
| 11 | A super cut by a Downed mid wind-up cost its whole cooldown | the interrupt's share (`GuardMath.refund`), the device's sweep told |
| 12 | Awaken then the super at once: the device swept the plain cooldown (twice the server's) and locked the button | your CAST record's `aw` resets the sweep to the Awakened cooldown |
| 13 | Awaken pressed while Downed (refused) or under a mission camera beat (spent under the letterbox) | the device does not send it then |
| 14 | The AWAKEN button pulsed while Downed | hidden while Downed |
| 15 | PvP hit checks used a 2.5-stud ball for every body: a Titan (x4) was hard to hit, a tiny hero easy | `ShiftRules.bodyRadius` on the form's scale |
| 16 | A giant's camera sat inside its own chest (zoom 6 to 60 for every size) | `CinemaPlan.formZoom`: the zoom range grows with the body and comes back |
| 17 | The super cut-in's close shot was taken from inside a giant | `CinemaPlan.cutInShot` on the body's scale |
| 18 | A giant's outline stayed on the old body after a respawn or slot switch with the form on | FormFx restarts on a new body |
| 19 | Two heroes in different phases (a private run and the open world at one map site) made a team-up combo | `Awakening.noteSuper` pairs only the same phase key |
| 20 | (checked) 2 to 4 heroes: each super pairs once, the window and reach hold | tested as is |
| 21 | A combo's blast hit a flagged third player at full skill damage | it counts as a super in PvP (60%) |

Left for nate: (a) team-up combos exist for only 5 of the 28 paths (Storm, Frost, Brawler, Space, Blade: 10 pairs), so
most squads never see one; new pairs would be a feature. (b) The combo's "+25% Renown from kills for 10 s"
(`comboBonusUntil`) is never paid: robot kills pay no Renown at all, so there is nothing to raise; it needs a reward
call. (c) No form timer on the HUD (a form's time left shows nowhere). (d) The combo's 3 s window has no on-screen
hint that a partner's super is open; on a phone it is luck. (e) Awakening's meter is session-only, so a rejoin starts
at 0 (unchanged).

For Lane B (not changed): none found in their areas this pass.

## Eighteenth pass (2026-11-26)

Why: team-up combos as a real part of playing together (nate's pillars: social reasons to meet, every action
satisfying, the power fantasy, phones). Pass 17's four leftovers, extending the existing combo system
(`Shared.Awakening`, `CombatService.comboCheck`, `CombatFx.combo`) rather than adding a new one. No save version, no
title bit. Tests in `tests/polish_pass18_test.luau` (`ONLY="Polish pass 18"`). Studio checks 2350-2399.

| # | Problem | Fix |
|---|---|---|
| 1 | Combos existed for 5 of 28 paths (10 named pairs); most squads never saw one | every path is in one of 6 families (`Abilities.combos.familyOf`); any two supers make a combo: the named pair first, then two of the same path (Twin Surge), else the two families' row (`Awakening.comboFor`) |
| 2 | The record carried an index into the 10 pairs only | one numbered list (`Awakening.comboRows`: pairs 1-10 kept, then Twin Surge, then the 21 family rows); the device reads any row |
| 3 | Combos all drew in the caster's colour with no path look | family rows and Twin Surge draw in their `look` path's FxLib burst and colour (`CombatFx.combo(..., look)`); named pairs as before |
| 4 | "+25% Renown from kills" (`comboBonusUntil`) was never read, and robot kills pay no Credits or Renown | the 10 s window raises what fighting pays: incident, rescue, contract and sunken cache and rescue rewards x1.25 for both heroes (`EconomyService.comboPay`, `Awakening.comboPay`) |
| 5 | A combo paid nothing of its own | a one-time Renown bonus (20 + 1.5 x level, x the Renown scale; at or under an incident's), at most 6 an hour per user id (`Awakening.comboRenownOk`), bots nothing |
| 6 | On a phone a combo was luck: nothing said a partner's super was open | SUPER's pulsing gold ring and a one-line "COMBO!" chip while a nearby hero's super landed within 30 studs in the last 3 s and yours is ready (`CombatClient.comboHint`, `Awakening.comboHint`); never for a PvP opponent; never a popup or toast |
| 7 | Nothing showed the combo's pay window | the chip reads "COMBO +25%" while it runs (ComboBonus attribute) |
| 8 | A form's time left showed nowhere | a thin bar under SUPER for every timed form: a skill's (FormEnds and FormDur attributes from `HeroService.setForm`) or the Awakening's power-up form |

The combo table (coeff, radius, status; look):

| Families | Combo | Effect | Look |
|---|---|---|---|
| (named pairs) | Storm, Landslide, Ion Well, Glacier Throw, Whiteout, Thunder Fist, Storm Edge, Ice Bloom, Sky Breaker, Void Cut | unchanged (1.2-3.0) | caster's colour |
| same path | Twin Surge | 1.8, r16 | the caster's path |
| Sky + Sky | Tempest Crown | 1.8, r18, stun 1 s | Storm |
| Ground + Ground | Wildfront | 1.8, r18, slow 40% 3 s | Tide |
| Edge + Edge | Crossfire | 2.2, r14, stun 0.8 s | Marksman |
| Might + Might | Double Impact | 2.2, r16, knockup | Juggernaut |
| Arcane + Arcane | Eclipse Circle | 1.6, r18, stun 1.2 s | Dark |
| Shift + Shift | Stampede | 2.0, r16, knockback 12 | Morph |
| Sky + Ground | Thunderhead | 1.8, r18, slow 50% 3 s | Gale |
| Sky + Edge | Lightning Draw | 2.2, r14, stun 1 s | Energy |
| Sky + Might | Shockwave Slam | 2.0, r16, knockup | Sound |
| Sky + Arcane | Ion Halo | 1.6, r18, pull | Magnet |
| Sky + Shift | Cyclone Rider | 1.8, r16, knockback 12 | Storm |
| Ground + Edge | Thorn Volley | 2.0, r14, root 1.5 s | Nature |
| Ground + Might | Fault Line | 2.2, r16, knockup | Earth |
| Ground + Arcane | Spirit Tide | 1.6, r18, slow 40% 3 s | Soul |
| Ground + Shift | Ember Stampede | 1.8, r16, knockback 12 | Fire |
| Edge + Might | Breaker Rush | 2.4, r14, stun 1 s | Martial |
| Edge + Arcane | Phantom Cut | 2.0, r16, blind 2 s | Trickster |
| Edge + Shift | Copycat Ambush | 2.2, r14, stun 1 s | Mimic |
| Might + Arcane | Hammer of Hours | 2.0, r16, stun 1.2 s | Time |
| Might + Shift | Giant Stomp | 2.2, r18, knockup | Size |
| Arcane + Shift | Mirror Maze | 1.6, r16, blind 2 s | Reality |

Families: Sky (Storm, Gale, Sound, Energy, Magnetism), Ground (Frost, Fire, Earth, Tide, Nature), Edge (Swordsman,
Marksman, Engineer, Trickster), Might (Brawler, Martial Artist, Juggernaut, Beast), Arcane (Space, Mind, Soul, Light,
Time, Dark, Reality), Shift (Size, Morph, Mimic). Family rows sit at 1.6-2.4 (mean 1.95, under the named pairs' 2.18);
the combo blast on a flagged player still counts as a super (PvP 60%). The path balance band (pass 13) does not
count combos; they are a one-off on top of two supers.

Left for nate: (a) the family split and names are Claude's, NATE TO TUNE; (b) the combo bonus and the window's pay
have no on-screen number beyond the chip (no toast by design); (c) the hourly cap's ledger is per server, so a hop to
a new server starts a fresh hour (6 more, about 100 Renown at level 30 at most). For Lane B: nothing changed in their
areas (no toast, popup, sound or layout change; the combo reuses the "combo" juice row).

## Nineteenth pass (2026-11-26)

Why: the underwater areas end to end, played as a hero would (nate's pillars: physics, impact, power fantasy,
variety, an alive world, phone players): in and out of the water, swimming on touch and pad, the camera and the look
under the surface, every power path's skills under the sea, the sea robots, the Leviathan Engine over the Trench, the
Sunken Line rescues and sunken caches, and the soft-locks. Found by reading each path from the press to the server and
back, and by headless sims (CastPlan under the sea for every damaging skill, BossSim with a diver under the Leviathan,
the torpedo's steer). Small and safe: no new feature, save version or title bit. Tests in
`tests/polish_pass19_test.luau` (`ONLY="Polish pass 19"`; #20 is the table test). Studio checks 2400-2449.

| # | Problem | Fix |
|---|---|---|
| 1 | Leap pressed while swimming deep started a Leap crouch (6 studs a second) and then launched a full leap from the seabed, so "Leap rises" fought itself | deeper than `Move.swim.leapOut` (4) under the top Leap only swims up while held; near the top it still leaps out (`MoveMath.swimLeapsOut`) |
| 2 | On a phone the DOWN button was hidden in the water for most picks (only tilting the camera sank); SPRINT showed and did nothing | labels while swimming: DOWN "DIVE" for every pick, LEAP "UP" in deep water, no SPRINT |
| 3 | Down while swimming fired the Acrobat's flip, an air move, under the water | Down only dives while swimming |
| 4 | A hero bobbing at the surface got the area's name toast on every dip | named once a visit; the same area again only after 30 s dry (`DeepLayout.nameAgain`) |
| 5 | The Trench floor read near black on a phone (darkening -0.30 on top of an 0.85 haze): caches and robots lost | lighter at depth: haze 0.55-0.72, darkening 0.04-0.18 (`DeepLayout.lookAt`) |
| 6 | "TRAPPED! SWIM CLOSE" stayed over a commuter already being carried | hidden while carried |
| 7 | Bubbles: a new part and tween every 0.08 s on every preset | by preset (low 0.3 s, medium 0.14, high 0.08), at most 14 rising |
| 8 | Ten cache countdowns rewrote their text every frame | written only when the second changes |
| 9 | A camera bobbing on the waterline flipped the tint, fog and the sky's Atmosphere on and off every few frames | it leaves the underwater look only 0.6 over the surface (`DeepLayout.cameraUnder`) |
| 10 | Under the sea the server's ground was street height (its rays know only city parts, not the Terrain seabed): fields, leaps, throws, placed decoys and turrets, walls and minions cast under the water came down above the surface, far from every sea robot | the ground under the surface is the area's floor (`DeepLayout.seabed`, CombatService's groundY); a flier over the sea keeps the surface |
| 11 | The server's rays ran through the seabed: a leap under the water landed its hit at full range while the caster's device flew the hero to where its own ray met the seabed; aimed fields and missed shots went the whole range | world.rayDist stops on the seabed, the band steps toward the shore and the rock under the land (`DeepLayout.rayFloor`, 4-stud march, only for rays that start over the water) |
| 12 | Aiming from over the sea at something under it (a raft, the Leviathan's surface, a hover) with nothing locked: the crosshair's point stopped on the water's top | the crosshair's ray ignores the water (CombatClient aimParams) |
| 13 | Searing Gaze from over the sea stopped on the water's top (and a line's blast point dug nothing under the water) | the server's land point ignores the water (landParams); the frost breath keeps it to freeze the top |
| 14 | The device drew the eye beam stopping at the water's top | SweepFx's beam ray ignores the water too |
| 15 | Frost in the Sunken Line put its raft up in the Docks' street (a colliding slab in the road) | a raft only over open sea (`DeepLayout.openWater`) |
| 16 | The Leviathan hit and hunted heroes anywhere under it: a cache diver on the Trench floor took the tail sweep, the volley's circles and the harpoon from 200 studs above, drawn where they could not see them | heroes more than `below` (60) under it are out of its fight (`BossSim.outOfReach`); the fight round the hull is unchanged |
| 17 | A hero stuck under the seabed's Terrain had no way out (the fall catch is only under y -280) | 30+ studs under the area's floor (deeper than any crater): set back on the floor (`DeepLayout.stuckUnder`, SafehouseService) |
| 18 | Treading water at the quay's edge paid only on a bob (root 2 under the waterline at most) | 4 under counts as at the surface (`Deep.rescues.quay.surface`) |
| 19 | A slot switch or Give Up mid-rescue came up at a safehouse still holding the commuter (and could walk them to the quay) | a new body lets go |
| 20 | (table) every damaging skill of every path under the sea (the old ground lifted every ground field over the surface) | each one hits, moves the hero, or lands in the water on or over the floor; nothing lands over the surface |

Checked and fine as they are (no change): caches pay once per hero per 15 minutes (kept through a rejoin) and a
commuter once per delivery; Downed underwater lets go (alive is false while Downed), the Downed crawl speed holds in
the water and allies revive within 8 studs in 3D; fast travel from the water lets go of a commuter and its flight
passes through the Docks' street from the Sunken Line; torpedoes (40 studs a second, 60 degrees a second, 3.2 s) are
swum clear across their way at every mobility's swim speed and pop at the surface; the Leviathan's telegraphs (1.2 s
and more), the whirlpool's 14 studs a second drag against swim speeds of 36 and more, and its 3.6 to 2.5 s gaps; the
Coilfin's swim and the server's swim cap; sea robots stay wet and land robots out of the water; Tide, Fire, Earth,
Storm and Frost water reactions.

Left for nate: (a) a hero 60+ studs under the Leviathan with a long bolt can still reach its hull while out of its
reach (`below` is NATE TO TUNE); (b) ambient sea robots (Torpedo Sentries' torpedoes) still spawn round heroes
swimming in a world boss's arena, as land robots do round every boss; (c) the world bosses' health (60,000 + 4,000 a
hero) puts a solo Leviathan at about 5.5 minutes and 5 heroes at about 85 s: the 40-100 s band holds from about 5
heroes, the same for every world boss (unchanged). For Lane B (not changed): the underwater sounds and music are
theirs; the "Sunken cache opened!" and area-name toasts use the existing toast rows (no layout change); Fathom's Finds,
The Glow Reef and The Whale Song sites were not touched.

## Twentieth pass (2026-11-26)

Why: the world boss loop end to end (Config.Boss, BossMath, BossSim, BossService, BossRange, WorldClient's boss bar,
WorldFx's boss models, Radar's boss timer): its health against the heroes really fighting it, the warning, getting
there, the phases and the escape, credit for healers and tanks, low-level heroes beside a high-level boss, and the
phone's draws. Found by headless fights (BossSim against tests/balance_sim.luau's typical builds) and by reading the
loop from the schedule to the payout. Small and safe: no new feature, save version or title bit. Tests in
`tests/polish_pass20_test.luau` (`ONLY="Polish pass 20"`; `BALANCE_REPORT=1` prints the time table). Studio checks
2450-2465.

The band (test #0): one hero at the boss's level beats it in 90-150 s (median 105-135), 2 to 30 heroes in 60-120 s
(median 75-110); solo also at levels 5, 15 and 40. The model: each hero at the median damage a second of the 28 paths'
typical builds at that level (balance_sim `Sim.typical`), hitting 80% of the time, a fifth of the hits on weak points,
objectives first for every third hero (and most hits on an exposed core), half the warnings dodged, Downed 20 s at 0 HP.
It is a model with good rotations: real fights will run longer, so `Boss.hp.perHero` is NATE TO TUNE live.

Seconds to beat each world boss at level 25 (1h to 30h: heroes fighting; solo L5/L15/L40: one hero at that level):

| Boss | 1h | 2h | 5h | 10h | 20h | 30h | solo L5 | L15 | L40 |
|---|---|---|---|---|---|---|---|---|---|
| Rustjaw Prime, before | 67 | 31 | 14 | 8 | 6 | 5 | 192 | 115 | 39 |
| Rustjaw Prime, after | 127 | 84 | 85 | 80 | 80 | 80 | 139 | 135 | 114 |
| Lumen Maw, before | 66 | 34 | 16 | 9 | 6 | 5 | 180 | 108 | 37 |
| Lumen Maw, after | 116 | 94 | 84 | 82 | 81 | 79 | 134 | 129 | 105 |
| Leviathan Engine, before | 87 | 35 | 14 | 8 | 6 | 5 | 199 | 116 | 38 |
| Leviathan Engine, after | 124 | 87 | 84 | 81 | 80 | 77 | 137 | 142 | 119 |
| Storm Colossus, before | 72 | 34 | 16 | 9 | 6 | 5 | 168 | 104 | 43 |
| Storm Colossus, after | 105 | 88 | 86 | 79 | 82 | 79 | 127 | 115 | 96 |
| Swarm Queen, before | 133 | 33 | 12 | 7 | 5 | 4 | 480 | 214 | 59 |
| Swarm Queen, after | 115 | 70 | 73 | 68 | 69 | 67 | 121 | 120 | 109 |
| Quarry Titan, before | 87 | 36 | 14 | 9 | 6 | 5 | 207 | 118 | 46 |
| Quarry Titan, after | 114 | 99 | 84 | 76 | 76 | 75 | 141 | 122 | 121 |
| Doctor Drizzle, before | 70 | 32 | 15 | 8 | 6 | 5 | 203 | 125 | 43 |
| Doctor Drizzle, after | 134 | 87 | 86 | 83 | 81 | 80 | 145 | 134 | 115 |

(The Swarm Queen's "before" row was measured before the sim piled on its exposed core, which only makes it shorter.)

| # | Problem | Fix |
|---|---|---|
| 1 | The boss's health was set once at the landing from every hero within 600 studs (60,000 + 4,000 a hero): a crowd beat it in 4-16 s, a hero alone took 67-133 s at 25 and over 3 minutes at 5 | its health follows the heroes really fighting it (`BossSim.followCrowd`, `BossMath.crowdTarget`): a hero counts while near the fight and it hit, healed, shielded, rescued or blocked for it in the last 30 s (`hp.crowd.active`); the count rises 1 a second and falls 0.2 (`crowd.rise`, `crowd.fall`), at most 30 |
| 2 | Joining or leaving moved the max but not the health, so the fill jumped (a leaver refilled the bar's share) | the health moves at its share (`BossMath.rescale`): a late joiner adds health at the share left, nothing from a third on (`crowd.growUntil`); leavers shrink it at its share, never a refill |
| 3 | Health grew 1 + 0.1 a level (3.5x from 5 to 40) while a typical hero's damage grows 14x: fast at 40, slow at 5 | `hp.curve` (the typical damage at each level against level 20's, 0.112 at 1 to 4.675 at 50, `BossMath.hpScale`); `hp.base` 60,000 -> 5,000, `perHero` 4,000 -> 82,000; the live ranges in Config.Balance follow |
| 4 | A level 6 by a level 35 boss counted as a whole hero of health | a fighter counts by the curve's ratio of their level to the boss's (`BossMath.fighterWeight`, 0.15 to 1.5); the 8-level hit cap (`Boss.newHero`) unchanged and checked |
| 5 | The landing count took heroes in a scene (prologue, creator, a pocket) inside the range | only heroes out in the world count |
| 6 | The Swarm Queen alone: nearly half the fight re-breaking 24-hit nodes (208 s); a crowd: always exposed, the x3 core melted (37-44 s) | nodes 24 -> 6 hits, `guard.reform` 15 -> 22 s, its own `hpMult` 1.8 (`BossMath.maxHp` takes the boss) |
| 7 | Lumen Maw's and the Quarry Titan's generators healed the boss while everyone was Downed or gone | they heal only while a hero is fighting it |
| 8 | A boss at 3% walked off at its 8 minutes with a crowd on it | under 10% with a hero near, up to 30 s of overtime (`schedule.overtime`; never the War-Frame); the bar's timer counts it |
| 9 | A tank holding the front earned nothing for the hits it took | a strike a hero in melee reach blocks, shields, shrugs or dodges counts `contribution.absorbShare` (0.5) of what it did not take as support |
| 10 | A revive counted only the 35% stood up with (the M8 800 was never sent) | a revive counts at least `reviveSupport` (800) |
| 11 | Heals counted what was cast, not what landed: topping up full allies earned support | `HeroService.heal` returns the health given; buff casts, regen and ally heal ticks, healing fields and Soul Harvest count only that |
| 12 | The "rises in N minutes, tap the MAP" alert came 10 minutes early but the MAP drew no diamond until 60 s before | the idle Boss.State carries the coming boss's number and site from the first alert, sent with it; the MAP draws the diamond and its tap travels |
| 13 | A due boss landed and stood 8 minutes while every hero was in the prologue, creator, HQ or a pocket | it waits 30 s at a time until someone is out in the city |
| 14 | Every device built every boss telegraph, wherever it was | warnings and the Rock Throw's rocks only within `Fx.boss.drawRange` (1,000) flat studs of the camera |
| 15 | Strike effects (shakes, dust, flashes) built across the map | the same range; the body still swings |
| 16 | The boss's look sparks emitted across the map | the same range |
| 17 | A new max on the device read as damage: a flash, chunks and a flinch when a crowd left | WorldFx and `BossAnim.rebase` rescale the remembered health on a max change |
| 18 | The Swarm Queen's and Doctor Drizzle's bars said "generators up" | each boss's own objectives: cannons, generators, nodes, rods |
| 19 | The bar's timer read 0:00 through the overtime | it counts to the overtime's end |
| 20 | (table) the band at 1, 2, 5, 10, 20 and 30 heroes and solo at 5, 15, 25 and 40, for all 7 world bosses | test #0 pins it; `BALANCE_REPORT=1` prints the table |

Checked and fine as they are (no change): the arrival beat (2.2 s, no hit from a cleared mark); every warning 1.2 s or
more; the 45 s leaver rule from pass 16 (a hero who left for a pocket in the first seconds is paid as the floor);
loot and Renown paid once a fight per hero (the ledger and its payout); the 8-level gap (hits on a new hero capped,
the gap rule unchanged); fast travel to the boss site from the MAP and the banner; everyone Downed (the boss keeps its
health and retreats at its time; generators no longer heal it); the 30 s activity window keeps a healer who only heals
counted; Radar's boss timer.

Older tests updated on purpose: tests/run.luau M6 (the HP numbers: 87,000 solo, 825,000 for ten at 20, the level 30
curve), tests/balance_test.luau (`hp.base` 5,000), tests/boss_counter_test.luau, tests/bosses3_test.luau and
tests/boss_fights_test.luau (their heroes now hit at the typical hero's damage at 80% uptime with each boss's hpMult,
not Power a second, a seventh of it; bosses-3's squad floor 90 -> 60 s, the band's crowd floor; fliers still take
0.27-0.50 of their HP a minute), tests/boss_fights_test.luau's `newHeroHit` count pattern.

Left for nate: (a) the band is a sim with good rotations, so `Boss.hp.perHero` (82,000) is NATE TO TUNE live; (b) the
bar's numbers now run in the hundreds of thousands to millions; (c) in a crowd the objectives still break in a moment.
For Lane B (not changed): the "RISES IN N MINUTES" toast text and its rows (not sent in the last minute, as before) and
the boss result card are theirs; no sounds were added.

## Twenty-first pass (2026-11-26)

Why: owner nate wants up to 30 heroes in one city, social reasons to play together and no dead time. Pass 20 made a
world boss's health follow the heroes fighting it, but its objectives still broke in a moment in a crowd. This pass
audits every open-world activity (world boss objectives, incidents with SiteKit's squads, rings, breakables and
pickups, the random events, contracts, the Sunken Line's rescues and Control rings) with 1, 2, 4, 8 and 15 heroes on
one activity. For each it models how long the activity takes and what each hero earns, using tests/balance_sim.luau
`Sim.typical` as in passes 13 and 20. Small and safe: no new feature, save version or title bit. Tests in
`tests/polish_pass21_test.luau` (`ONLY="Polish pass 21"`; `BALANCE_REPORT=1` prints the table). Studio checks
2500-2512.

The model: every hero is at the median damage a second of the 28 paths' typical builds at level 25 (x0.8 uptime).
Reaching each robot costs 1 s, a rescue trip takes 12 s (14 s to an event's boats), a meteor shard takes 8 s, and
holds run at Incidents.holdRate. A third of the crowd hits a boss objective (all of it while the Swarm Queen's guard
stands). "Before" is the same model with this pass's crowd rows taken out.

Seconds at level 25, before > after (h: heroes there):

| Activity | 1h | 2h | 4h | 8h | 15h |
|---|---|---|---|---|---|
| Incidents, median template | 11.8 > 11.8 | 8.4 > 9.5 | 7.2 > 8.6 | 6.7 > 7.9 | 6.5 > 7.3 |
| Robot heist | 10 > 10 | 5 > 8 | 3 > 7 | 1 > 5 | 1 > 3 |
| Shield wall | 8 > 8 | 4 > 6 | 2 > 5 | 1 > 4 | 1 > 2 |
| Robot rampage (event) | 22 > 35 | 11 > 33 | 5 > 32 | 3 > 32 | 1 > 31 |
| Robot airship (event) | 12 > 12 | 7 > 12 | 5 > 12 | 4 > 12 | 4 > 12 |
| Train hijack (event) | 13 > 13 | 8 > 12 | 6 > 11 | 4 > 11 | 4 > 11 |
| Parade gone wrong (event) | 9 > 9 | 6 > 9 | 5 > 9 | 4 > 9 | 3 > 9 |
| Tidal surge (event, 120 s), citizens | 168 > 84 (12 > 6) | 84 > 56 (12 > 8) | 42 > 42 (12 > 11) | 28 > 28 | 14 > 14 |
| Harbour fog (event, 150 s), citizens | 140 > 70 (8 > 4) | 70 > 52 (8 > 6) | 35 > 35 | 18 > 18 | 18 > 18 |
| Meteor shower shards (event) | 6 > 6 | 6 > 7 | 6 > 8 | 6 > 11 | 6 > 12 |
| Sunken Line commuters a hero a minute | 1.00 > 1.00 | 0.50 > 1.00 | 0.25 > 1.00 | 0.12 > 0.50 | 0.07 > 0.27 |

One boss objective's break time, seconds (1h to 30h as in pass 20):

| Boss | 1h | 2h | 5h | 10h | 20h | 30h |
|---|---|---|---|---|---|---|
| Rustjaw Prime, before > after | 5.1 > 5.1 | 5.1 > 6.7 | 2.6 > 5.6 | 1.3 > 4.7 | 0.7 > 4.9 | 0.5 > 5.0 |
| Lumen Maw | 3.8 > 3.8 | 3.8 > 5.0 | 1.9 > 4.2 | 1.0 > 3.6 | 0.5 > 3.7 | 0.4 > 3.7 |
| Leviathan Engine | 4.6 > 4.6 | 4.6 > 6.0 | 2.3 > 5.1 | 1.2 > 4.3 | 0.7 > 4.4 | 0.5 > 4.5 |
| Swarm Queen (nodes, guard) | 0.8 > 0.8 | 0.4 > 0.5 | 0.2 > 0.3 | 0.1 > 0.3 | 0.0 > 0.3 | 0.0 > 0.2 |
| Doctor Drizzle | 3.3 > 3.3 | 3.3 > 4.3 | 1.7 > 3.7 | 0.8 > 3.1 | 0.5 > 3.2 | 0.3 > 3.2 |

Pay: an incident pays each helper in full, so each hero's Credits a minute barely move with the crowd: 188 alone,
226 before > 218 after for 15. Incidents spawn per hero and the flight between them dominates, so a crowd cannot
farm them. An event pays every participant the same and runs every 4 to 6 minutes. A Control take pays 110 Credits
to each hero, capped at 4 takes an hour. A Drone sweep contract at 25 pays its owner 196; a helper got 0 and now
gets 81, at most 6 an hour.

| # | Problem | Fix |
|---|---|---|
| 1 | World boss objectives had a fixed health: 10 heroes broke Rustjaw's cannons in 1.3 s, 30 heroes in 0.5 s | they follow the boss's smoothed crowd: one-hero health x (1 + `hp.crowd.objectives` (0.3) x (crowd - 1)) (`BossMath.objectiveHp`, `BossSim.scaleObjectives`); solo unchanged |
| 2 | A crowd leaving or joining would jump an objective's bar | each keeps its share (never a refill); a broken one stays broken and the Swarm Queen's nodes come back at the crowd's health; set at the landing's crowd |
| 3 | Incident squads were fixed: 8 heroes beat a heist's 4 to 8 robots in about 1 s and latecomers had nothing to hit or be paid for | reinforcements come down as heroes gather (`IncidentPlan.reinforce`, `crowdNeed`, `crowdRows`; `Incidents.crowd`): +0.6 of the squad a hero past the first, the most seen at once, up to 6 heroes and 12 more robots, while under half done, a batch a second, never taken back |
| 4 | An incident's breakable (the runaway tram, relays) broke in 2 s for a crowd | its health follows the heroes at it (+0.7 a hero past the first) at its share (`IncidentPlan.crowdHp`, `crowdStep`) |
| 5 | A healer, shielder or reviver at an incident was never paid (only robot hitters, carriers, holders and breakers) | `HeroService.Supported` near an incident someone is working counts them (IncidentService) |
| 6 | Event waves were fixed: a crowd beat a rampage's four waves in seconds | each wave and guard row still to come grows +0.35 a hero past the first, at most 8 more a row (`EventPlan.crowdN`; a robots event's goal grows with it) |
| 7 | A beaten wave called the next at once | never sooner than `crowd.earlyGap` (10 s) after it came (`EventPlan.waveDue`): a rampage lasts 31-35 s at every turnout |
| 8 | The airship, train, float and clamps broke in 4 s for a crowd | their health follows the crowd (x1 a hero, `EventPlan.crowdHp`) at its share: a crowd takes about as long as one hero |
| 9 | Tidal surge could not be finished alone (12 carries to boats 150 to 220 studs off: 168 s in a 120 s event); Harbour fog barely (140 s of 150) | rescue events start at half their citizens alone and add 1.5 a hero (`EventPlan.crowdCount`): 84 s and 70 s alone, full from 5 and 3 heroes |
| 10 | The rescue events' text named 12 and 8 citizens | "carry the citizens to the rescue boats" (the tracker shows the count) |
| 11 | A meteor shower always dropped 6 shards: a crowd of 15 raced for them and 9 got no roll | +0.7 shards a hero past the first, at most 12 |
| 12 | Heroes waiting at a shard's warning ring: the first in the server's list took it when it landed | a pickup's `tie` shares it with everyone who reached it on the same step (SiteKit), both roll |
| 13 | A meteor helper who got no shard got no gear roll (every other event gives one) | they get the event's one roll at the end |
| 14 | A Control take paid only heroes alive in the ring at the flip: one Downed a second before got nothing | heroes of the side inside in the last `pay.recent` (15 s) are paid (`ControlRules.credited`) |
| 15 | A hero who walked into the ring as it flipped was paid for the crowd's half minute | `pay.minIn` (5 s) inside on this take first; stays are forgotten when a ring is empty a while and on the weekly reset |
| 16 | A friend fighting a contract's robots beside its owner got nothing | a helper's share: an incident's pay at the contract's level (`ContractPlan.helped`, `helperOk`; `Contracts.helper`), at most 6 an hour, not a contract (no daily count, double, gear roll or trophy) |
| 17 | Four Sunken Line commuters and a 240 s wait: the fifth diver found nobody for four minutes | the wait splits between the heroes in the Line, at most 4 (`DeepLayout.rescueBack`): 60 s for 4+ |
| 18 | (table) times and pay at 1 to 15 heroes for every incident template, event, boss objective, the Sunken Line, Control and contracts | test #0 pins the bands; `BALANCE_REPORT=1` prints them |

Checked and fine as they are (no change): an event pays everyone within 150 studs at its end, so its healers and
tanks are already paid; incident and event robots credit every hero who hits them (EnemyService.Hit), not only the
killer, so two heroes on one robot both get the credit. Squadmates share incident pay (SquadService), and sunken
caches are per hero (no race). Control's capture runs 30 s alone and 15 s from 4 heroes (crowdMax 2). Holds stay at
`holdRate` (x2 at most). Contracts are personal and their robots count for the owner whoever beats them, which is
now paid as above.

Left for nate: (a) incident and event targets' health grows with Power (30 + 6 x L), but a typical hero's damage grows
14x from level 5 to 40. The big event targets (airship 70 hits, parade float 50, train 60) now take about 9 to 13 s
for anyone at 25, and less at 40, so their waves barely play. A pass-20-style curve (Boss.hp.curve) for
`IncidentPlan.objectHp` is the fix, and the hits are NATE TO TUNE. (b) Single-robot incident steps (leader, find,
tug, runner, unmask) still end on one robot, and a crowd ends them in a second. (c) Rescue incidents (Tower fire's 3
citizens) do not grow with a crowd. (d) The rare Double Trouble twin (x3 health) melts in a crowd. None of these was
changed.
For Lane B (not changed): the event toast still shows its own text (now with no count); no beat or toast was added
for reinforcements; no sounds were added.

## Twenty-second pass (2026-11-26)

Why: owner nate's pillars (no boring downtime, a power fantasy with weight, every action satisfying) at every level
and turnout. Pass 21 made activities follow the crowd and left four things for this pass: breakable targets' health
grew with Power (30 + 6 x L) while a typical hero's damage grows 14 times from level 5 to 40, so the big event
targets fell in 9 to 13 s at 25 (8 at 40) before their waves played; steps that end on one robot (leader, find, tug,
runner, the fake) ended in about a second for a crowd; rescue incidents did not grow with a crowd; the rare Double
Trouble twin melted in a crowd. The robots at incidents and events melted too: their health grows 6% a level (2.7
times from 5 to 40), so a Burglar Bot took 0.80 s of a typical hero's hits at 5, 0.26 s at 25 and 0.15 s at 40.
Small and safe: no new feature, save version or title bit. Tests in `tests/polish_pass22_test.luau`
(`ONLY="Polish pass 22"`; `BALANCE_REPORT=1` prints the tables). Studio checks 2550-2565.

The model is pass 21's (each hero at the median damage a second of the 28 paths' typical builds, tests/balance_sim.luau
`Sim.typical`, x0.8 uptime: 234 a second at 5, 653 at 15, 1404 at 25, 3284 at 40; 1 s to reach each robot; a rescue
trip 12 s; finding a hidden robot 8 s over up to 3 heroes, a chase 15 s over up to 2, a fake found in 10 s). "Before"
is the same model with this pass's rows taken out (pass 21's crowd rows kept).

The curve: a target's health is its `hits` of the Power at level 20 (150) x a `mult`, x the typical hero's damage at
its level against level 20's: Config.Boss.hp.curve, the curve pass 20 fitted to the same sim (BossMath.hpScale), so a
lone hero takes the same time at every level. Robots at incidents, events and contracts from level 15 up get the
heroes' damage growth over their own health growth (x1.62 at 25, x2.77 at 40): a robot takes level 15's time to beat.

Seconds alone, before > after:

| Target | Level 5 | 15 | 25 | 40 |
|---|---|---|---|---|
| Runaway tram, Tram grab (14 hits) | 5.6 > 13.2 | 4.6 > 13.2 | 3.8 > 13.2 | 3.2 > 13.2 |
| Comm sabotage relay, Water main valve (10) | 4.6 > 10.0 | 3.8 > 10.0 | 3.3 > 10.0 | 2.8 > 10.0 |
| Signal jam relay (8) | 4.1 > 8.4 | 3.5 > 8.4 | 3.0 > 8.4 | 2.7 > 8.4 |
| Robot airship, Data truck (70) | 21.0 > 47.8 | 15.9 > 47.8 | 12.0 > 47.8 | 8.8 > 47.8 |
| Train hijack (60) | 18.4 > 41.4 | 14.0 > 41.4 | 10.7 > 41.4 | 7.9 > 41.4 |
| Parade float (50) | 15.8 > 35.0 | 12.2 > 35.0 | 9.4 > 35.0 | 7.1 > 35.0 |
| A power plant clamp (16) | 4.1 > 10.2 | 2.9 > 10.2 | 2.1 > 10.2 | 1.3 > 10.2 |
| A contract pylon (18) | 4.6 > 7.2 | 3.3 > 7.2 | 2.3 > 7.2 | 1.5 > 7.2 |
| A Burglar Bot at an incident or event | 0.80 > 0.80 | 0.42 > 0.42 | 0.26 > 0.42 | 0.15 > 0.42 |

Lone-robot steps at level 25, seconds before > after (h: heroes at it; incidents count up to 6):

| Step | 1h | 2h | 4h | 6h | 15h |
|---|---|---|---|---|---|
| Down the Captain (Warband, Turf war) | 3.8 > 10.8 | 3.4 > 10.0 | 3.2 > 9.6 | 3.1 > 9.5 | 3.1 > 5.6 |
| Find the Mimic (Mimic in the crowd, Copycat) | 9.5 > 12.4 | 4.8 > 7.5 | 3.0 > 5.8 | 2.9 > 5.7 | 2.8 > 3.9 |
| Down the Grappler (Grappler tow, Getaway tow) | 5.7 > 10.6 | 4.8 > 9.6 | 4.4 > 9.0 | 4.3 > 8.9 | 4.1 > 5.9 |
| Catch the runner (Rooftop chase, Courier chase) | 15.2 > 18.5 | 7.6 > 10.8 | 7.6 > 10.7 | 7.5 > 10.7 | 7.5 > 9.7 |
| Stop the medics (Medic convoy) | 6.7 > 9.2 | 5.3 > 7.9 | 4.7 > 7.2 | 4.4 > 7.0 | 4.2 > 5.2 |
| Shield from the Bombers (barrage) | 7.0 > 10.7 | 5.5 > 9.3 | 4.7 > 8.5 | 4.5 > 8.3 | 4.2 > 5.7 |
| Crack the fake (Suspicious hero) | 11.1 > 13.7 | 5.6 > 8.3 | 5.3 > 8.1 | 5.2 > 8.1 | 5.1 > 6.2 |
| Scrap the fake | 1.1 > 3.7 | 0.6 > 3.3 | 0.3 > 3.1 | 0.2 > 3.1 | 0.1 > 1.2 |

Rescue incidents, people before > after (h: heroes there): Tower fire and Water main 3 > 3 (1h), 3 > 4 (2h), 3 > 5
(4h), 3 > 7 (6h+); Scaffold collapse 2 > 2, 3, 4, 6; Cat on a crane and the towed driver stay 1. The Double Trouble
twin, seconds before > after: alone 44.6 > 44.6 at 5, 23.7 > 23.7 at 15, 14.6 > 23.7 at 25, 8.5 > 23.7 at 40; 15
heroes at 25 1.0 > 19.2.

The median incident (every template open at the level), seconds and Credits a hero a minute, before > after: alone
14.4 > 14.9 s at 5, 12.0 > 13.3 s at 25, 11.6 > 13.3 s at 40; 6 heroes at 25 8.9 > 9.7 s; pay a minute alone at 25
188 > 174 (a step lasting longer; a crowd's pay keeps within pass 21's 0.5x-2.2x of a solo hero's).

| # | Problem | Fix |
|---|---|---|
| 1 | Incident breakables (tram, relays, valve) had 30 + 6 x L a hit: 2 to 6 s alone, shorter the higher the hero | `IncidentPlan.targetHp` on the level curve, `Incidents.targets` (atLevel 20, mult 5): 8-13 s alone at every level; pass 21's crowd share on top |
| 2 | The airship, train, parade float and data truck fell in 7-21 s alone, before their waves played | `Events.targets` (mult 4): 35-48 s alone at every level; they still stop well inside their routes (the test checks the float's and train's runs) |
| 3 | A power plant clamp broke in 1-4 s | the same row: about 10 s a clamp |
| 4 | Outpost raid pylons broke in 1.5-4.6 s | `Contracts.targets` (mult 2.5): about 7 s a pylon |
| 5 | Incident robots melted from level 15 up (a Burglar Bot 0.15 s at 40) | `IncidentPlan.squadMult` (`Incidents.squads.from` 15): x1.62 at 25, x2.77 at 40; under 15 as before |
| 6 | Event wave and guard robots the same | the same multiplier in EventService.addRobots |
| 7 | Contract robots the same | the same multiplier in ContractService.tagEnemies |
| 8 | Raising a robot's health went through EnemyService.tune, which also resets its damage and hit rules | `EnemyService.resize(id, maxHp)`: the share kept, never a refill, nothing else touched |
| 9 | Down the Captain: 3.8 s alone, about 3 s for any crowd; its rally (a raised arm, 0.8 s) rarely played | the leader's health x6 (`Incidents.single.leader`): about 11 s alone, its rally plays once or twice |
| 10 | Lone goal robots did not follow the crowd | `Incidents.crowd.single` (0.8 a hero past the first, cap 6, kept at its share): 6 heroes on a Captain 3.1 > 9.5 s |
| 11 | The found Mimic fell at once (2.9 s for 6 heroes, mostly finding) | x4: 5.7 s for 6 heroes |
| 12 | The tow's Grappler went down in 4-6 s for anyone | x5: about 10 s alone, well inside the tow's 44 s |
| 13 | A crowd caught the runner at its first hop | the runner x6 and, once spotted, a bolt at full speed for 3 s (`single.runner.lead`) before pass 9's ease-off |
| 14 | The convoy's two medics and the barrage's Bombers fell in one burst to a crowd | x3 each and the crowd share: 7 to 8 s for 6 heroes |
| 15 | The street fake cracked and fell in 4 s; a crowd scrapped it in 0.2 s | x2 on its row's 0.5 and the crowd share, its one-hero health carried from the crack to the scrap step: 17 s alone over both, the scrap 3.1 s for 6 |
| 16 | Rescue incidents stayed at 3 people: four heroes, one trip, half of them carried nobody | `Incidents.crowd.citizens` (0.75 a hero past the first, at most 4 more, while under half done; `IncidentPlan.crowdCitizens`); one-person rescues (the cat, the driver) stay one |
| 17 | (with 16) more people than balconies would stack a second ledge and fire inside the first | extra people share a balcony, a little to the side; one ledge and fire a balcony |
| 18 | Tower fire's text named 3 citizens | "Carry the citizens off the balconies" (the tracker shows the count) |
| 19 | The Double Trouble twin's x3 fell in 8.5 s alone at 40 and 1 s to 15 heroes | on the level curve at its hero's level, and `Events.crowd.twin` (0.8 a hero past the first near it, kept at its share): about 24 s alone at 15 to 40, 19 s for 15 heroes |
| 20 | (table) nothing pinned the time to break a target or beat a lone robot by level and turnout | test #0 pins the bands at 5, 15, 25 and 40 with 1, 2, 4, 6 and 15 heroes; `BALANCE_REPORT=1` prints them |

The bands pinned (#0): incident breakables 8-20 s alone and 5 s or more for a crowd up to the incident cap; the big
event targets 30-60 s alone (inside 60% of the event) and a crowd three quarters or more of that; a clamp 8-20 s; a
pylon 6-15 s; a robot 0.8-1.25 of level 15's time to beat at 25 and 40; lone-robot steps 6-30 s alone (the scrap step
2 s+) and 5 s+ for 2 to 6 heroes; every template alone inside 80% of its time, with a crowd inside 90%; the twin 15-90
s alone and a crowd three quarters or more of that; a crowd's incident pay a minute within 0.5x-2.2x of a solo hero's.

Checked and fine as they are (no change): the moving tram and float slow as they are hit, so a longer break still
stops the tram about 160 studs into its 420 and the float about 165 into its 360; Heroic incidents raise the robots'
level (HeroicRules.robotLevel), so they ride the same curve; incident and event pay are per clear, so longer steps
only trim pay a minute a little (188 > 174 at 25 alone). Pass 21's own band test still passes (its model has no
level curve, so its tables read as before).

Left for nate: (a) ambient street robots, story mission robots and side quest robots still follow the 6%-a-level
health (Formulas.enemyHealth) and melt at high level the same way; changing that is a game-wide balance call (story
pacing, pass 8's walks and the boss fights read it). (b) An incident counts up to 6 heroes (pass 21's cap): 15 heroes
on one relay break it in about 4 s. (c) The twin's damage was not touched; it hits as before. (d) The multipliers
(targets 5 / 4 / 2.5, single 6 / 4 / 5 / 6 / 3 / 3 / 2) are NATE TO TUNE after a playtest.
For Lane B (not changed): side quest breakables keep IncidentPlan.objectHp; no beat, toast or sound was added for the
runner's bolt or the extra rescue people.

## Twenty-third pass (2026-11-26)

Why: owner nate's pillars (a power fantasy with weight and impact, every action satisfying, rewarding progression;
early on he found "the player takes too much damage", so nothing early got harder). Pass 22 put only the robots at
incidents, events and contracts on the heroes' damage curve (IncidentPlan.squadMult) and left the rest: ambient
street robots, story mission robots and side quest robots still gained 6% health a level (Formulas.enemyHealth) while
a typical hero's damage grows about 14 times from level 5 to 40, so they melted at high level and fights stopped
meaning anything past 20. This pass gives the whole game one robot toughness curve. Small and safe: no new feature,
save version or title bit. Tests in `tests/polish_pass23_test.luau` (`ONLY="Polish pass 23"`; `BALANCE_REPORT=1`
prints the time-to-kill table per robot kind and level, and the side quest finale table). Studio checks 2600-2613.

The curve (Formulas.robotScale, Config.Enemies.scale.curve): every robot's health is its base x 1 + 0.06 x (L - 1)
up to level 15, as before; past 15 it grows with the typical hero's damage (Config.Boss.hp.curve, the curve pass 20
fitted to tests/balance_sim.luau `Sim.typical` and that world bosses and breakables already follow; read in one
place, Formulas.heroCurve) to the power 0.9, so a robot of the hero's level takes about as long to beat at 40 as at
15 (0.85 of it: the heroes keep a tenth of their growth as felt progress). Every robot spawns through
EnemySim.spawn -> Formulas.enemyHealth, so street robots, story squads and bosses, side quest robots and finales, the
nemesis, Heroic robots and the incident, event and contract robots all ride it; pass 22's squadMult is folded in.

The model (passes 20 to 22): one hero at the median single-target damage a second of the 28 paths' typical builds and
gear x 0.8 uptime, less the robot's mitigation (234 a second at 5, 653 at 15, 1,404 at 25, 3,284 at 40). A robot's
damage a second is measured in EnemySim on a hero standing in its reach at level 20 and scales with its hit
(10 + 2 x L); a typical hero's health is 596 at 5, 1,050 at 15, 1,609 at 25 and 2,587 at 40.

Seconds for a typical hero alone to beat one robot of its own level (x1 health), before > after (under 15 unchanged):

| Robot (tier) | Level 5 | 15 | 25 | 40 |
|---|---|---|---|---|
| Swarmer (grunt) | 0.18 | 0.10 | 0.06 > 0.09 | 0.04 > 0.08 |
| Spark Drone (grunt) | 0.53 | 0.28 | 0.17 > 0.26 | 0.10 > 0.24 |
| Burglar Bot (grunt) | 0.80 | 0.42 | 0.26 > 0.39 | 0.15 > 0.36 |
| Sniper (grunt) | 0.85 | 0.45 | 0.28 > 0.42 | 0.16 > 0.38 |
| Bomber (grunt) | 1.49 | 0.79 | 0.49 > 0.73 | 0.28 > 0.67 |
| Mimic (grunt) | 1.59 | 0.85 | 0.52 > 0.78 | 0.31 > 0.72 |
| Grappler (veteran) | 2.36 | 1.25 | 0.77 > 1.16 | 0.45 > 1.07 |
| Captain (veteran) | 2.44 | 1.30 | 0.80 > 1.20 | 0.47 > 1.10 |
| Brute Bot (veteran) | 3.98 | 2.11 | 1.30 > 1.96 | 0.76 > 1.80 |
| Null Sentinel (veteran) | 4.78 | 2.54 | 1.56 > 2.35 | 0.92 > 2.16 |
| Redline (elite) | 10.1 | 5.3 | 3.3 > 5.0 | 1.9 > 4.5 |
| Radiant (elite) | 15.3 | 8.1 | 5.0 > 7.5 | 2.9 > 6.9 |
| Evil Twin (elite) | 15.7 | 8.3 | 5.1 > 7.7 | 3.0 > 7.1 |
| Bulwark (elite) | 26.2 | 13.9 | 8.6 > 12.9 | 5.0 > 11.9 |

(Elites are fought with a mission's or chain's hpMult on top. Incident, event and contract robots read pass 22's
column before: x1.62 at 25 and x2.77 at 40 there, now x1.50 and x2.36 over the old line, the same curve as everyone.)

Robot damage, checked and kept: one robot's hits take a typical hero down in 0.88 to 0.96 of its level 5 time at 15,
25 and 40 (a Burglar Bot 56 / 49 / 50 / 54 s, a Bomber 36 / 32 / 32 / 35 s), because the hit (10 + 2 x L) grows like
the hero's health. Against the best defensive loadout's effective health (Sim.survival: 2.1x health at 5, 2.6x at 25,
4.1x at 40) a robot is about half as dangerous at 40 as at 5: that is rank 5 defences and Legendary gear doing their
job, so robot damage is not raised (nate's early "too much damage" stands).

The bands pinned (#0): grunts (base health up to 300) 0.15-1.7 s alone at 5 and 0.06-0.9 s from 15; veterans
(301-999) 1.5-5.5 s and 0.8-3 s; elites (1,000+, x1) 8-30 s and 4-15 s; past 15 each kind keeps 0.8-1.0 of its level
15 time (before: 0.47 at 25, 0.36 at 40); under 15 exactly as before; each robot's time to down a typical hero
0.75-1.25 of its level 5 time.

| # | Problem | Fix |
|---|---|---|
| 1 | Street robots gained 6% health a level while a typical hero's damage grows 14 times from 5 to 40: a Burglar Bot 0.42 s at 15, 0.26 s at 25, 0.15 s at 40 | `Formulas.robotScale` (Config.Enemies.scale.curve, from 15, follow 0.9): 0.39 s at 25, 0.36 s at 40; under 15 exactly as before |
| 2 | Story mission squads and bosses at the party's level (replays, a high member) melted the same way past 20 | the same curve: MissionService's robots spawn through EnemySim.spawn -> Formulas.enemyHealth |
| 3 | Side quest robots and finale villains (Lane B's chains, run at the hero's level) the same | the same curve, no side quest config touched; see "For Lane B" below |
| 4 | The nemesis in the city (2x a Brute Bot) fell in 1.5 s at 40 (4.2 s at 15) | the same curve: 3.6 s at 40 |
| 5 | Heroic robots (5 levels over the hero from 40) were only 9% tougher than a plain run on the 6% line | the same curve: about x1.15 at 45 (its 15% more time still fits) |
| 6 | Two sources: incident, event and contract robots had pass 22's own multiplier (IncidentPlan.squadMult, Incidents.squads) on top of the 6% line, every other robot none | folded into the one curve and removed |
| 7 | IncidentService resized squads, fakes, convoys and runners after spawning them (four call sites) | no second resize: they spawn at the curve's health |
| 8 | EventService resized wave and guard robots after spawning | the same |
| 9 | ...and the Double Trouble twin | the same (pass 22's crowd share on top unchanged) |
| 10 | ContractService resized its robots, and the bounty elite (spawned 3 levels up) took the multiplier of the contract's level | the same; the bounty rides the curve at its own level |
| 11 | The hero damage curve was read only inside BossMath.hpScale | `Formulas.heroCurve` reads Config.Boss.hp.curve in one place; BossMath.hpScale calls it (world bosses and breakables unchanged) |
| 12 | The War-Frame grew 10% a level at every level: a level 40 replay took a third of level 8's time | `Story.warframe` 13,500 at 20 -> 11,172 at 15 (the same health at 15 and under), past 15 the robots' curve (`Formulas.curveScale`): 15,828 -> 22,255 at 25, 22,810 -> 47,805 at 40 |
| 13 | BossCinema.soloSeconds (the story boss 40-100 s check) wrote the 6% line out | it reads Formulas.robotScale |
| 14 | With robots on the curve a level 5 hero beside a level 30 event's robots (the server median) took 2.8 s a Burglar Bot (0.8 s at its own level); Events.newHero only capped their hits | `Formulas.gapHit`: a hero more than 4 levels under an event robot hits it as a robot 4 levels above the hero: 0.95 s; its hits on the hero (gapDamage) unchanged; nobody above or within the gap changes |
| 15 | The curve could not be tuned live | Config.Balance ranges for `Enemies.scale.curve.from` (5-40) and `curve.follow` (0.5-1.1) |
| 16 | Comments still named the old formula (Formulas.enemyHealth's "1 + 0.1 x (L - 1)", BossMath's "the same scale robots use", Config.Heroic's "HP x (1 + 0.1 ...), damage 20 + 4 x L") | corrected |
| 17 | (table) nothing pinned a robot's time to beat by kind and level, or its time to down a hero | test #0 pins both; `BALANCE_REPORT=1` prints them, with the side quest finale table |

Pass 8's paced walk, before > after (missions at their minLevel; only past 15 can anything move; length solo / squad of
3, longest quiet solo, the pace model's boss seconds solo). Every other mission moved by 2 s or less.

| Mission (level) | Length hero | Length villain | Longest quiet (hero solo) | Boss (solo) |
|---|---|---|---|---|
| Guardian Protocol (16) | 160 / 157 > 160 / 157 s | 153 / 150 > 153 / 150 s | 13 > 14 s | (fights 23 > 25 s) |
| Hero Hall (17) | 161 / 150 > 185 / 153 s | 154 / 135 > 163 / 140 s | 17 > 16 s | 64 > 72 s |
| The Core (19) | 189 / 174 > 191 / 175 s | 165 / 161 > 168 / 163 s | 8 > 8 s | (fights 20 > 24 s) |
| Become One (20) | 165 / 154 > 172 / 159 s | 172 / 161 > 180 / 166 s | 15 > 35 s | 37 > 44 s |

Become One's longest quiet (the carry off the summit) grows in the model only: its Spark Drones live longer at 20, so
solo the wave cap holds the next wave while the carrying hero outruns the model's 12-studs-a-second robots (a real
drone flies 22). It stays under pass 8's 45 s cap; Studio check 2613 looks at it. Hero Hall's three gatekeepers at 17
add 24 s solo (each still inside the boss cinema band).

Re-runs (all pass): pass 8's paced walk (every mission, both sides, solo and a squad of 3, the task forces and the
Showdown: no quiet stretch over the cap, the Safehouse's first hit at 18 s), pass 9's story stretch, the boss cinema
band (every story boss 40-100 s in its model), pass 20's world boss band (unchanged: bosses keep their own curve),
pass 21's and pass 22's activity bands (pass 21's model now reads the curve; its bands still hold), Mission QA, the
missions walker, the hit feel sim, fun fights, M2 to M11, Heroic, H5, boss counters, Stealth, Act 3, story and side
quest fixes, the Lore and Alive suites.

Older tests updated on purpose: tests/polish_pass22_test.luau (its "before" takes the curve row out instead of
`Incidents.squads`; #2 checks the folded curve and that no service multiplies; #3 the twin), tests/run.luau M7 (the
War-Frame's health at its new anchor, 15, and past it on the curve), tests/hit_feel_test.luau (the wave model's
gearless hero grows with the typical hero's damage past 15, as the robots now do; its health stays gearless; worst
wave 57% left).

Checked and fine as they are (no change): robot damage (above); the HQ dummies (1e9 health) and the 60 s boss sim
(60,000, fixed) do not read robot health; the world boss 8-level gap and fighter weights (the boss curve did not
change); the flinch, takedown and Medic numbers are shares of a robot's health; Credits and Renown pay per clear,
never per kill, so the economy sim is unchanged; sidekicks are raised to the mission level; incident and event
timers (pass 22's bands still hold with follow 0.9).

Left for nate: (a) `curve.follow` (0.9) and `curve.from` (15) are NATE TO TUNE after a playtest (live in
Config.Balance). (b) Between 5 and 15 a robot still falls in about half the time (Uncommon to Rare gear, ranks 1 to
2); that early stretch was kept on purpose (nate's early "too much damage"). (c) The HQ boss sim is 60,000 at every
level (a typical hero beats it in 18 s at 40 and cannot at 10); putting it on the curve also needs the HQ panel's
"60,000 HP" text, which is HUD, so it was left. (d) A world boss and robots differ on purpose: bosses follow the hero
curve at 1.0, robots at 0.9.
For Lane B (not changed: their side quest config): every chain's robots and finale now ride the curve. Chains that
unlock past 15 got tougher at their own level: Salt Dogs (Captain Brine x3: 17.7 -> 21.1 s alone at 20), The Pit
(Bramblebeast 19.4 -> 23.0), Low Tide, Rockfall, Gull Raids, Big Dig, Bottle Maps, County Fair, Crystal Vein,
Sandcastle, Honey Heist, Rock Concert, Seal Rescue and Corn Maze (each about x1.2-1.4: worth a look). Found while
measuring and older than this pass: about 34 finales with hpMult 3 on a robot under 1,000 health fall in 1-7 s for a
typical hero alone at their level (Interceptor finales about 1 s: Blue Ribbon, Market Crash, Gull Raids, Crop Circles,
Lost Letters, Kite Festival, Crystal Vein, Honey Heist, Stargazers, Seal Rescue; Grappler and Captain finales 3-6 s),
against 20-40 s for the villain finales: a finale hpMult tune is theirs.

## Twenty-fourth pass (2026-11-26)

Why: PvP fairness and feel after the balance passes (pass 13's 104 ability numbers, pass 14's weapons, pass 16's
borrowed-skill scaling, pass 23's robot curve). PvP's compression (gear to +10%) was never re-checked against them.
No new feature, save version or title bit (ProfileSchema untouched). Tests in `tests/polish_pass24_test.luau`
(`ONLY="Polish pass 24"`, prints the tables); the model is `tests/pvp_sim.luau` over the balance sim. Studio checks
2650-2663.

The model: two flagged heroes one on one, the balance sim's typical gear and ranks by level, PvP's own rules (Power
and Health at PvpRules' compressed baselines, Focus and Precision at a quarter, no Combat.powerDamage, supers at 60%,
Awakening +10%, borrowed skills at 80%, no robot-only marks or stealth crits), the attacker opening with everything
ready and every hit landing, against the median PvP health of the 28 paths. Real fights (misses, blocks, dodges,
heals) run longer; what it pins is how levels, gear and paths compare.

Seconds to beat a typical flagged hero, before > after:

| Level | Median | Quickest path | Slowest path | Hardest cast (share of the frailest target) |
|---|---|---|---|---|
| 10 | 2.9 > 8.0 | 1.6 > 5.4 (Shadow) | 4.5 > 12.6 (Time) | 1.23 (Trick Shot) > 0.40 |
| 15 | 2.3 > 8.2 | 1.3 > 5.4 (Shadow) | 3.5 > 13.0 (Time) | 1.51 (Trick Shot) > 0.41 |
| 30 | 1.7 > 7.8 | 0.1 > 4.8 (Shadow) | 2.9 > 13.0 (Pulse) | 2.29 (High Noon) > 0.40 |
| 40 | 1.6 > 8.3 | 0.1 > 5.3 (Blade) | 2.2 > 14.0 (Light) | 2.65 (High Noon) > 0.40 |

Level gaps (the higher hero on the lower, the lower on the higher, the edge):

| Gap | Higher on lower | Lower on higher | Edge |
|---|---|---|---|
| 15 on 10 | 1.8 > 6.7 | 3.1 > 12.4 | 1.7x > 1.9x |
| 20 on 10 | 1.5 > 4.9 | 4.0 > 12.8 | 2.7x > 2.6x |
| 30 on 20 | 1.4 > 6.7 | 2.5 > 11.3 | 1.8x > 1.7x |
| 40 on 30 | 1.5 > 6.8 | 2.0 > 12.9 | 1.3x > 1.9x |
| 40 on 15 | 1.0 > 6.6 | 4.6 > 18.3 | 4.7x > 2.8x |
| 40 on 10 | 0.9 > 6.6 | 7.5 > 19.6 | 8.4x > 2.9x |

(A 10-level edge grows a little: in an opener's fight both sides one-shot each other; in a real one the higher hero's
ranks, mods and slots show. That is progression; the band stops 15 to 30 levels deciding everything.)

Gear at a level (the weakest kit, Common +0, against the best, Legendary +6): 2.9 / 2.7 > 8.0 / 7.8 s at 10,
1.8 / 1.6 > 9.7 / 8.3 s at 40: compression holds. Borrowed skills: the best borrow is 1.0-1.64x a path's own best in
PvP, the same as against robots. Holds: a stun, a float and a knockup chained by three players held a hero 12 of 12 s,
now 2.9 s. The Crater dance (in 4 s, out 2 s): forced into PvP 0 of 60 s, now 22.5 s.

| # | Fix |
|---|---|
| 1 | PvP damage scale at the fight's level (Pvp.damage.scale): a typical fight 1.6-2.9 s > 7.8-8.3 s at every level |
| 2 | One PvP hit takes at most 40% of the target's health (Pvp.damage.hitCap): no more super one-shots |
| 3 | Level band: the lower hero's baselines lifted to within 5 levels (Pvp.levelBand): 40 on 10 8.4x > 2.9x |
| 4 | Heals and shields in a PvP fight keep the fight's scale (HeroService.pvpHealScale); drains and Rewind skip it |
| 5 | A stun, a float and a knockup share one diminishing count in PvP (Pvp.dr.families) |
| 6 | Status reads Pvp.dr's window and immunity (were literals) |
| 7 | A knockup the count turns away no longer lifts the hero |
| 8 | A PvP hit fully avoided (dodge, parry, evade, full block) carries no hold or knockback, as robots' hits |
| 9 | Walking back into the Crater or a control ring within 30 s continues the old warning (Pvp.crater.rewarn) |
| 10 | LEAVE remembers the warning too |
| 11 | No hit-and-hide at a safehouse: 10 s after dealing PvP damage its ring does not cover you (Pvp.flag.safeHold) |
| 12 | Spawn protection counts from the first step out of the safehouse (Pvp.protectHoldMax) |
| 13 | A revived hero is protected from PvP hits for the revive grace (2.5 s) |
| 14 | A winner's paid wins capped at 12 an hour over every target (Pvp.farm.perHour): alt farming |
| 15 | A hero pays a defeat's Credits at most 3 times an hour (Pvp.loss.perHour) |
| 16 | Every Fame rank reached pays its missing rewards on load (rank 1's Rookie title was never paid) |
| 17 | The HQ boss sim on the level curve (HqRules.bossSimHp): about 50 s for a typical build at every level |
| 18 | Live tuning ranges for the PvP scale, hit cap and level band (Config.Balance) |

HQ boss sim (health, a typical hero's seconds at 85% uptime, before > after): level 10 60,000 > 21,600 HP, 140 > 50 s;
20 60,000 > 50,000, 60 > 50 s; 30 60,000 > 90,700, 33 > 50 s; 40 60,000 > 175,300, 17 > 50 s; 50 60,000 > 233,800,
13 > 50 s.

Checked and kept: Downed heroes take no PvP hits or holds (alive is false), spawn protection blocks holds and knocks
(applyStatus reads canHit), combat logging and Reset rules, the 3-and-3 trade rule, the 10-level reward gap, the loss
row, PvP pay (about an incident's), Fame rank rewards (every id has its bit), every PvP prompt a touch button.

For Lane B: PvpHud's CUT_TEXT has no line for the new "cap" reason (the result card shows 0 Credits with no reason);
HqHud's BOSS SIM row now reads the state's bossSimHp (a number reference only, its text unchanged).

## Twenty-sixth pass (2026-11-26)

Why: movement end to end, its feel and its edge cases: the 5 mobility picks and their travel, stamina and boost,
landings, walls and roofs, the server's speed budget (a legit fast hero is never pulled back; a fail only pulls back),
crossing districts and climbing towers, the camera at speed, touch and pad paths, the phone cost of movement effects.
No new feature, save version or title bit (ProfileSchema untouched). Tests in `tests/polish_pass26_test.luau`
(`ONLY="Polish pass 26"`, prints the tables). Studio checks 2750-2768.

The travel table (#0): per pick at levels 1, 15 and 40 (ranks 0, 2 and 5; Flight's level-10 boost perk), seconds and
the most stamina spent to cross Downtown (980), climb the landmark (820) and go the map edge to edge (4800), and the
largest legit speed against MoveGuard's budget (guardCap x tolerance 1.15). Flight holds BOOST the whole way (the boost
gate), Super-speed sprints and runs up the wall, Leaping chains full leaps and bounds up the face, the Acrobat sprints
and scurries up, the Swing is the swing bot down a Downtown street plus zips up.

| Pick | Lvl | Downtown s (stam) | Roof s (stam) | Edge s | Top legit / budget |
|---|---|---|---|---|---|
| Flight | 1 | 9.1 (127) | 13.9 (194) | 51.9 | 120 / 144 |
| Flight | 15 | 7.9 (110) | 13.9 (194) | 44.6 | 128 / 155 |
| Flight | 40 | 6.9 (62) | 13.8 (124) | 36.0 | 148 / 182 |
| Super-speed | 1 | 10.3 (0) | 13.7 (164) | 48.5 | 110 / 126 |
| Super-speed | 15 | 9.5 (0) | 13.7 (164) | 44.8 | 117 / 135 |
| Super-speed | 40 | 8.3 (0) | 11.4 (68) | 38.9 | 135 / 156 |
| Leaping | 1 | 11.5 (0) | 21.5 (0) | 56.5 | 177 / 203 |
| Leaping | 15 | 10.6 (0) | 21.1 (0) | 51.8 | 187 / 215 |
| Leaping | 40 | 9.1 (0) | 19.7 (0) | 44.7 | 213 / 245 |
| Acrobat | 1 | 25.8 (0) | 12.4 (124) | 126.3 | 78 / 126 |
| Acrobat | 15 | 25.8 (0) | 12.4 (124) | 126.3 | 78 / 126 |
| Acrobat | 40 | 25.8 (0) | 11.1 (111) | 126.3 | 86 / 126 |
| Swing | 1 | 15.9 (0) | 10.9 (0) | 77.9 | 120 / 138 |
| Swing | 15 | 13.8 (0) | 9.8 (0) | 67.4 | 120 / 138 |
| Swing | 40 | 13.6 (0) | 8.5 (0) | 66.8 | 135 / 167 |

Every pick's fastest legit move sits inside its budget at every rank, and every pick tops the tallest roof on one bar.
The Acrobat is the slowest across (its sprint is 38 at every rank: a wall and roof pick by design), so it is a Studio
check, not a change. Forms and buffs reach guardCap through the "speed" buff and class speed it already multiplies.

Before > after:

- Weightless (Zero Point, 6 s) then BOOST at Flight rank 5 on 40 stamina: 54 failed speed samples (pull-backs and
  strikes) > 0 (the server's stamina mirror drained through a zero-G the device flew free).
- 40 s of BOOST held flying: 28 on-off flips > 8, boosting 24.3 > 27.3 s.
- A fall with the stick held: 600 studs 95 > 28 studs/s of drift, the sky's ceiling (960) 121 > 28.
- Camera at Super-speed: 100 studs/s FOV 70 > 80.7 and pull-back 0 > 3.1 studs; 125: 70 > 84.0, 0 > 4.0. A trained
  cruise (Jet Stream, 74) read as "fast" against the base 60: pull-back 1.17 > 0.
- A +25% buffed Super-speed run of 156 hopped at 125 > 156 (inside the buffed cap).
- A Leap pressed in the last 0.07 s of the cooldown after a tapped leap: dropped > crouches when ready.

| # | Fix |
|---|---|
| 1 | Super-speed sprints on touch with the stick at its edge, on the street and the water run (ClimbMath.sprinting); the smash still needs BOOST |
| 2 | The camera's speed feel for every fast move off flight: runs, wall runs, rides, dashes, swings widen up to +20% and pull back up to 4 studs (Cinema.camera.runFov, CinemaPlan.speedView) |
| 3 | The camera reads the hero's trained cruise (FOV, pull-back, bank, rumble), not the base 60 |
| 4 | Everyone's light air control is capped: a fall's drift never builds past 28 (Move.air); a leap's own speed is kept, only turned |
| 5 | A Leap pressed while the leap cools down is kept 0.3 s and crouches when ready (Move.leap.buffer) |
| 6 | A stun or Downed in the crouch stops the leap |
| 7 | BOOST held at an empty bar no longer flickers: it restarts by itself at 60 (Move.stamina.restart, MoveMath.boostGate); a fresh press still needs boostMin |
| 8 | The same gate for the Acrobat's scurry |
| 9 | Super-speed's running jump keeps a buffed run's speed (MoveMath.speedHop top) |
| 10 | The Acrobat's wall run refills stamina like the air |
| 11 | MoveGuard's stamina mirror boosts free in any zero-G (Weightless), as the device |
| 12 | The mirror follows the device's held boost back on once it has stamina (no pull-back after a quick off-on) |
| 13 | Held travel buttons (BOOST, LEAP, DOWN, SWING) turn the camera by their drag on touch (Move.touch.dragTurn) |
| 14 | Tap-to-fly cruises at the spec's marker speed (75) and clearance (30, was a literal 40) |
| 15 | A dash, knock, grapple or launch mid-swing lets go of the line |
| 16 | A landing on water shows a pale water ring and no crack |
| 17 | Movement effects on phones: one shared RaycastParams (MoveFx, FeelFx), trail and speed-line properties written only on a change |
| 18 | The speed lines stay off under Reduce flashing (the boost FOV and trail stay) |

Checked and kept: every rank's speeds inside speedCap (MoveRanks.check); everyone's 109.5 leap floor covers a cruise
with UP held; letting go of a boost is covered by the bank; a boost cut out at the 960 ceiling falls inside the bank
(88 of 98.9 studs); forms through the speed buff; the 2000-stud ocean ring and the soft and hard ceiling.

Design note (no change): MoveCheck strikes still count toward GuardService's 3-in-10-minutes kick after a 2.5 s+
network stall at top speed (avail x 3 + 32). That sits uneasily with "speed fails only pull the hero back"; the kick
rule is nate's earlier call, so it is flagged, not changed.

For Lane B: TravelStyleFx (the cosmetic flight trails) draws every player's trail, motes and bursts at any distance and
on every preset; on phones it wants a camera range (like othersRange) and motes off on the low preset.

## Twenty-fifth pass (2026-11-26)

Why: the first 30 minutes and early progression after the balance passes (13's ability numbers, 14's weapons, 22's
activity lengths, 23's robot curve, 24's PvP). No new feature, save version or title bit (ProfileSchema untouched).
Tests in `tests/polish_pass25_test.luau` (`ONLY="Polish pass 25"`, prints the table; `FIRST30_REPORT=1` prints the
whole timelines). The model is `tests/first30_sim.luau`. Studio checks 2700-2713.

The model: a new hero walked from the prologue's end (Onboarding's timeline: 7:16 after joining) to level 15. It
follows the guide's pointer: the world boss when it is up, an open Act 1 mission (each mission's length and quiet
stretches measured by pass 8's paced walk on this branch), the Contract Board from its level (the day's first five
pay double), else the nearer of the two incidents kept round it (clock and spawns by Incidents.spawner). Pay through
Progress (the rookie boost, the daily quests, the day 1 login), gear through LootTable and GearMath (worn when
better, salvaged into Dust and upgrades), spending as a player would (the next skill when a slot opens, move
training, ranks lowest first). Damage from the balance sim (the hero's own skills and gear over the typical hero's).
"story-first" plays missions back to back; "mixed" clears 2 incidents or contracts between missions.

A new hero from the prologue's end (min:s), before > after:

| Run | L4-L5 | L10 | L15 | 1st gear | 1st new skill | 1st move rank | First boss | Least time left on an incident | Longest gap |
|---|---|---|---|---|---|---|---|---|---|
| Hero, story-first | 0:28 > 2:05 | 5:39 > 7:44 | 25:53 > 25:53 | 0:28 > 2:05 | 0:34 > 2:11 | 0:34 > 5:11 | in the prologue > 7:44 | 100% > 100% | 0 > 0 s |
| Hero, mixed | 0:28 > 2:05 | 8:17 > 11:37 | 30:07 > 29:13 | 0:28 > 2:05 | 0:34 > 2:11 | 0:34 > 2:43 | in the prologue > 7:35 | 56% > 100% | 89 > 67 s |
| Villain, mixed | 0:28 > 2:05 | 7:28 > 11:15 | 27:27 > 28:02 | 0:28 > 2:05 | 0:34 > 2:11 | 0:34 > 2:43 | in the prologue > 7:35 | 53% > 100% | 89 > 67 s |

Levels 2 and 3 come at the prologue's end (its exact top-up), and the first skill rank at 0:00 (the day 1 login's
300 Credits). Before, the first world boss was promised from joining: it landed during the prologue and a hero out
just then caught its last seconds at a level 15 server's pay, boosted x3.3 (levels 3 to 7 in one banner, before the
Safehouse, then nothing new for a long while: 523 s with nothing bought from 7:50); a hero who missed it waited for
the re-clamp. Now level 5 comes with the Safehouse's first clear at 2:05 and the first boss about 7:40 in; level 15
is unchanged at about 26-29 minutes. No level gate ever binds (the story's minLevels are always met first), no
incident runs out, the longest travel or wait is 9 s and the longest stretch without something new is a contract's
67 s (was the Escort's 89 s).

| # | Fix |
|---|---|
| 1 | Filling a slot that just opened (level 5's third skill, 10's fourth, the super at 20) works anywhere (AbilityRules.fillsOnly); a swap still needs a safehouse, HQ or Quick Swap |
| 2 | An incident's time limit starts when a hero who sees it comes within 90 studs, or 150 s after its spawn (Incidents.spawner.clock, IncidentPlan.holdClock): the second of a hero's two incidents had 10-25 s of 60-75 left |
| 3 | Nothing that can get away moves before the clock runs (runaway tram, tow, convoy, runner, barrage shells) |
| 4 | The first-boss promise (6 minutes) counts from a new account's prologue end, not its join (BossService) |
| 5 | The move training radio line waits until the hero can pay for the rank (GuidePlan.powerAt's credits; level 12's rank 2 costs 1,800) |
| 6 | A level-up's unlock line waits for the radio and is said after a mission pocket and its result card (it was refused there and lost) |
| 7 | The prologue's "The Safehouse mission is open!" plays: the line finds its mission when said, not before the Journal arrived |
| 8 | The POWERS, Contract Board and side quest lines' waits do not run in a pocket or the prologue |
| 9 | The world boss line also plays while the boss is still up (its 5 s landing passed in a pocket) |
| 10 | A level-up does not refill a Downed or defeated hero's health under the Downed ring |
| 11 | The rookie boost is left out of a reward paid more than 4 levels above the hero (a boss, its bounty, an event: Economy.rookie.gap) |
| 12 | The Escort truck 9 > 14 studs/s and the Getaway truck 10 > 15 (600 studs took 67 s of walking beside it) |
| 13 | Progress.unlockAt, unlocksBetween and nextUnlock take the hero's story: a mission is named only when open to play (the HUD's wiring is Lane B's) |

Older tests changed on purpose: `tests/pacing_test.luau` (the boost's call now takes the pay's level), `tests/polish_pass9_test.luau` #15 (the unlock line is queued and resolved when said) and `tests/first30_test.luau`'s POWERS line test (the unlock line is said on the radio's next tick; the hero holds rank 1's 150 Credits so the line is "powerBoth").

Checked and kept: the prologue's exact top-up to level 3; story minLevels (never the wall); time to a first gear
drop (the Safehouse's Rare, 2:05) and the first upgrade (2:43-7:50); robots and incidents at levels 1 to 8 (a new
hero's starter kit does 0.50-0.75 of the typical hero's damage, incidents 20-29 s alone, the slowest WaterMain at
53-70% of its 100 s); villain bounties and pylons (4-18 s); contracts on new villains; every early prompt a touch
button; the Daily login (claimed from its card).

Left for nate:
- Real story pace: missions take 2-3 minutes in the paced walk, but EconomySim's model uses Config.Story minutes of
  8.5-15, so level 15 comes about 33-37 minutes after joining (the pacing model says about 2 hours; the Pacing test's
  "short of 12 after 40 minutes" intent does not hold at the real pace), and Act 1 is played through in about an
  hour (level 21 at 50:46 story-first). A decision for nate, not retuned here.
- The Reality path's starter kit is the weakest (0.32-0.42 of the typical hero at levels 1-8; Blade the strongest).
- The first boss's arena rotation can pick a far one (the Leviathan over the Trench) for a new account.

For Lane B: Toasts, Hud and JuiceFx can pass the Journal to Progress.unlocksBetween, nextUnlock and unlockAt (the
new `story` argument) so the level-up toast and "NEXT LV" never name a mission out of order; LoadoutScreen's
"safehouse" reason could read as a swap (a newly opened slot now fills anywhere); the move training line can now play
later than its level-up, and its text starts "Level up!" (a "you can afford move training" line would fit); pass 24's
PvpHud "cap" line is still open.

## Twenty-seventh pass (2026-11-26)

Why: the robots' AI and how fights with them feel and read: the 9 humanoid AIs in Shared.EnemySim, sea robots and
torpedoes, EnemyService, EnemyRenderer, RobotDamage and Config.Enemies. Telegraphs (long enough, readable on a phone,
shown for ranged and area attacks), aggro and target picking with several heroes (tanks and taunts), robots stuck on
rubble, roofs and holes, leashing, spawning, knockback weight, ranged robots through walls, robot damage on pass 23's
curve, server cost with 30 players. No new feature, save version or title bit (ProfileSchema untouched). Tests in
`tests/polish_pass27_test.luau` (`ONLY="Polish pass 27"`, prints the tables). Studio checks 2800-2817.

The telegraph table (#0a): every big robot move's wind-up against what a phone player needs to see it and step out
(Config.Enemies.telegraph: 0.45 s to see and press, then out of the blow's reach at a run of 20, 24 swimming). Spare is
wind-up minus need; every row is now 0 or more.

| Robot | Move | Wind-up before | Wind-up now | Need | Spare before | Spare now |
|---|---|---|---|---|---|---|
| Sneak Bot | lunge | 0.65 | 0.75 | 0.73 | -0.08 | 0.02 |
| Warden (NullSentinel) | sweep | 0.60 | 0.70 | 0.68 | -0.08 | 0.02 |
| Interceptor | net | no tell | 0.66 | 0.65 | -0.09 | 0.01 |
| Grappler | hook | no tell | 0.66 | 0.62 | -0.07 | 0.03 |
| Brute Bot | slam | 0.80 | 0.80 | 0.73 | 0.07 | 0.07 |
| Shield Bearer | sweep | 0.70 | 0.70 | 0.65 | 0.05 | 0.05 |
| Anchor | slam | 0.90 | 0.90 | 0.76 | 0.14 | 0.14 |
| Sniper | aim | 1.25 | 1.25 | 0.45 | 0.80 | 0.80 |
| Bomber | grenade | 1.10 | 1.10 | 0.80 | 0.30 | 0.30 |
| Radiant | dive | 1.10 | 1.10 | 1.00 | 0.10 | 0.10 |
| Bulwark | slam / charge | 0.80 / 0.90 | same | 0.80 | 0.00 / 0.10 | same |
| Skylance, Redline | aim | 0.55 | 0.55 | 0.45 | 0.10 | 0.10 |
| Bramblebeast, Captain Brine | slam / charge | 0.80 / 0.90 | same | 0.80 | 0.00 / 0.10 | same |
| Headmaster Halo, Masque-a-Rade | dive | 1.20 | 1.20 | 1.00 | 0.20 | 0.20 |
| Wind-Up Giant | slam / charge | 0.90 / 1.10 | same | 0.80 | 0.10 / 0.30 | same |
| Harvest King | grenade | 1.00 | 1.00 | 0.85 | 0.15 | 0.15 |

(The net and hook rows count the 0.5 and 0.55 s tell plus the flight time to a hero 10 studs out.)

The damage table (#0b, checked and kept): one robot on a hero at levels 1, 15 and 40, seconds to down the frailest to
the toughest archetype (Formulas.health with the class healthMult on the typical hero, Sim.gear; packs counted whole).
Every kind stays within 0.6-1.6 of its level 1 time, so pass 23's toughness curve holds on the damage side too; robot
damage is unchanged.

| Robot | L1 s | L15 s | L40 s |
|---|---|---|---|
| Spark Drone | 61-87 | 46-66 | 51-72 |
| Burglar Bot | 63-90 | 48-68 | 53-75 |
| Sneak Bot | 69-98 | 53-75 | 58-82 |
| Brute Bot | 84-120 | 64-91 | 70-100 |
| Turret | 51-72 | 39-55 | 42-60 |
| Warden | 75-106 | 57-81 | 62-88 |
| Diver | 71-100 | 54-76 | 59-83 |
| Torpedo Sentry | 92-131 | 70-100 | 77-109 |
| Shield Bearer | 105-149 | 80-114 | 88-124 |
| Captain | 54-77 | 41-58 | 45-64 |
| Sniper | 84-120 | 64-91 | 70-100 |
| Bomber | 41-58 | 31-44 | 34-48 |
| Medic Unit | 168-239 | 128-182 | 140-199 |
| Swarmer (pack) | 30-43 | 23-32 | 25-36 |
| Mimic | 70-100 | 53-76 | 58-83 |
| Interceptor | 48-68 | 36-52 | 40-57 |
| Grappler | 56-80 | 43-61 | 47-66 |
| Wind-Up Toy (pack) | 181-257 | 138-195 | 151-214 |
| Salt Dog | 120-171 | 91-130 | 100-142 |

The spread table (#0c): six robots coming at three heroes 30 studs apart, from the middle and from two sides, who they
are on after 8 s. Every kind spreads over at least two heroes and never more than 4 on one. Before, six Mimics sprang
on one hero (stalking Mimics were not counted), and one sweep through an idle pack drew every robot hit onto one hero.

| Kind | From the middle | From the left | From the far side |
|---|---|---|---|
| Sneak Bot | 2 / 2 / 2 | 3 / 1 / 2 | 1 / 1 / 4 |
| Brute Bot | 2 / 2 / 2 | 3 / 1 / 2 | 1 / 2 / 3 |
| Warden | 2 / 2 / 2 | 3 / 1 / 2 | 2 / 1 / 3 |
| Grappler | 2 / 2 / 2 | 3 / 1 / 2 | 2 / 1 / 3 |
| Mimic | 2 / 2 / 2 (was 6 / 0 / 0) | 3 / 1 / 2 | 1 / 1 / 4 |

Server cost: 90 robots round 30 heroes run 0.37 ms a 20 Hz step in Lune (#14), with the closure, row and table
allocations below gone from the hot path.

| # | Fix |
|---|---|
| 1 | Every robot keeps the fading threat tally bosses had and turns to a hero hurting it 1.5x more than its target and 6% of its health in the window (Config.Enemies.caps.hitTurn), never mid wind-up, past the 6-on-one cap or off a taunt (EnemySim.hitTurn) |
| 2 | A hit on a robot with no target draws it only while that hero has under 6 robots on it; past the cap it waits its turn |
| 3 | A taunt leaves its hero 1.25x the top threat (caps.tauntHold, EnemySim.tauntThreat), so the robot stays on the tank after the taunt ends |
| 4 | The leash: 220+ studs from home, not hurt for 5 s, it lets go and walks home (no refill), turning to fight on any hit or taunt; twins and bosses never leash (caps.leash, EnemySim.leashes) |
| 5 | A robot EnemyService.place puts somewhere (mission failsafe, a throw's landing) takes that as home (no walk back to the first spawn) |
| 6 | The Grappler's hook gets a 0.55 s tell (arm back, red eyes, TELL on its hero) and fires at where its hero is then; a stun, throw or real hit cuts it |
| 7 | The Interceptor's net gets a 0.5 s tell; a stun or real hit cuts it |
| 8 | The Warden's sweep 0.6 > 0.7 s |
| 9 | The Sneak Bot's lunge 0.65 > 0.75 s |
| 10 | A robot's floor marker fades the moment its wind-up is cut (CombatFx.warn live check on the windup flag; no ring running out with no blow) |
| 11 | The floor marker reads on a phone: Neon edge, outline 0.3, fill 0.35, arc lines 0.6 (Config.Fx.robots.warn) |
| 12 | A Sniper starts its laser only along a clear line (EnemySim.lineClear, every stud, at most 48 looks) |
| 13 | A slam, sweep, shockwave or dive lands only on a hero with a clear line from the robot (or the dive's lock point): no hits round buildings or through walls |
| 14 | Knockback by build (Config.Enemies.knockWeight, KnockRules.plan opts.weight): Brute Bot and Grappler 0.75, titans 0.6, Swarmers 1.2; mini bosses keep their own rule |
| 15 | Robots on foot read real ground holes (SlabRules.robotFloor, CraterService.holeFloor, EnemyService.useHoles): they follow a hero down a 2-a-stud slope and back out |
| 16 | A collapsed building's rubble slopes up 2 studs a stud from its edge in the robots' heights (Destruction.rubble.slope): walking robots climb the heap |
| 17 | A site squad's walking robots come down within 2.5 studs of the site's floor (SiteKit floorSpot, Config.Enemies.spawnStep): never on a roof the ring crossed or the street under a rooftop site |
| 18 | A stalking (disguised) Mimic counts in the attacker tally, so Mimic packs spread |
| 19 | Perf: the Interceptor's airborne closure (made every think of every robot), a new threat row every hit, a table every dash and dodge, and BlockService's candidate rows (now EnemyService.robots with a kept seen set) are gone |

Checked and kept: robot damage at levels 1, 15 and 40 (table above); torpedoes already turn at a capped rate and end
on the ground, a wall or the surface; sea robots stay in the water; site and mission spawns already keep
Config.Story.spawnClear from heroes; the 6-on-one cap and its wait ring hold with the new turns; the flinch weights.

For Lane B: none needed (no HUD text, toast or sound change; the hook and net reuse the existing TELL whine).
For pass 25's files: none touched.

## Twenty-eighth pass (2026-11-26)

Why: weapons end to end, how they play and progress: the 40 weapons (M1 strings, Z X C V, holds, families, the
exotics), Mastery (perHit 1, perKill 20, 40 points a level, X at 25, C at 75, V at 150, max 300), weapon ranks in
POWERS, switching between the power (key 1) and the weapon (key 2), WeaponKit's holds, swing trails, and every weapon
move's feel and its touch and pad path. No new feature, save version or title bit (ProfileSchema untouched). Tests in
`tests/polish_pass28_test.luau` (`ONLY="Polish pass 28"`, `PACE_REPORT=1` prints the tables). Studio checks 2850-2864.

The Mastery pace (#0): minutes of play to open X, C and V and to reach max, for the free Bare Fists, the 800-Credit
Sword and Blaster Pistol, from the kit's real hits (tests/balance_sim.luau Sim.fight: M1 swings and the open moves on a
Burglar Bot of the hero's level, 80% landed, 1 s to the next robot), each robot paying its hits and the kill, the
hero fighting half of each minute with the weapon held (a player mixing power and weapon takes about twice as long).
X, C and V are unchanged; past V the levels cost more (#16), so "before" differs only at max and at the dummies (#1).

| Level | Weapon | Robot (time, hits) | Points a minute | X | C | V | Max before | Max after |
|---|---|---|---|---|---|---|---|---|
| 1 | Bare Fists | 3.5 s, 8 | 187 | 5.4 | 14.1 | 26.1 | 42.6 | 92.2 |
| 1 | Sword | 3.7 s, 8 | 179 | 5.6 | 14.8 | 26.8 | 43.3 | 92.9 |
| 1 | Blaster Pistol | 3.8 s, 9 | 181 | 5.5 | 15.4 | 29.2 | 51.8 | 119.7 |
| 15 | Bare Fists | 0.5 s, 2 | 440 | 2.3 | 5.8 | 11.0 | 21.5 | 52.9 |
| 15 | Sword | 0.7 s, 2 | 388 | 2.6 | 7.4 | 14.2 | 24.7 | 56.1 |
| 15 | Blaster Pistol | 0.5 s, 1 | 420 | 2.4 | 8.1 | 15.0 | 28.6 | 69.5 |
| 40 | Bare Fists | 1.0 s, 3 | 345 | 2.9 | 7.4 | 14.3 | 27.9 | 68.8 |
| 40 | Sword | 1.2 s, 3 | 314 | 3.2 | 8.0 | 14.9 | 25.3 | 56.8 |
| 40 | Blaster Pistol | 1.0 s, 2 | 330 | 3.0 | 8.8 | 18.8 | 41.4 | 109.2 |

Max was 21-29 minutes of fighting at levels 15 and 40 (about 45-60 minutes for a player mixing power and weapon): the
Mastered glow and the last trail inside one evening. #16 makes the levels past V cost 160 points (4x): max is now
53-120 minutes held, two to four sessions for a mixed player, and X, C and V open exactly as before.

Before: the same pace in a fight, plus the HQ and Hall dummies, the HQ boss sim and incidents' breakable props paying
every hit (the Sword's M1 on one dummy: 120 points a minute, X in 8.3 minutes, max in 100, faster along the row);
after: those pay nothing. The pace reads well: the first new move inside the first session at every level, V inside
half an hour of fighting with it, max a multi-session goal (#16). The swing trails (Mastery 5, 40, 90, 150,
220) come on the way. Kills carry most of the points (20 of 22-26 a robot), so the pace follows robots' health, which
pass 23 put on one curve: about the same minutes at levels 15 and 40.

Inside the families (#10; each weapon's damage, the geometric mean of single and crowd, over its family's median;
pass 14's whole-game band still holds):

| Weapon | Family | Before (5 / 15 / 25 / 40) | After (5 / 40) |
|---|---|---|---|
| Mace | one-handed | 0.81 / 0.82 / 0.81 / 0.81 | 0.91 / 0.90 |
| Sword | one-handed | 1.15 / 1.16 / 1.16 / 1.15 (1.20-1.22 of every earned weapon) | 1.08 / 1.09 |
| Sword and Shield | shield | 1.12 / 1.13 / 1.13 / 1.13 (as tough as Round Shield) | 1.08 / 1.09 |
| Nunchucks | dual | 1.15 / 1.16 / 1.14 / 1.07 | 1.10 / 1.04 |
| Twin Blasters | ranged | 1.16 / 1.18 / 1.18 / 1.18 | 1.07 / 1.11 |

| # | Found | Fix | Test |
|---|-------|-----|------|
| 1 | Weapon Mastery came from every hit on anything: HQ and Hall training dummies, the HQ boss sim, incidents' breakable props, Studio dummies, flagged players and Mirror Double copies. Mashing M1 at the HQ opened every move and the Mastered glow with nothing fought. | `CombatService.masteryCand`: EnemySim robots and the boss fights' targets (BossService marks them `fight`) only; hitArea returns the Mastery count beside the hit count and gainFor takes it (casts, areas, channels). | #1 |
| 2 | Breaking a prop or beating the HQ boss sim paid a kill's 20 Mastery. | WeaponService pays perKill for robots only (not `e.target`). | #2 |
| 3 | Swapping between every M1 fired the power's basic and the weapon's M1 each at its own full rate (about 1.9x one basic). | The basic that comes to hand waits out what is left of the one put away (`WeaponRules.swapBasic`, server and device). | #3 |
| 4 | Mashing 1 and 2 (or L3, or the swap button) past WeaponHold's rate (6 a second) dropped a swap on the server while the device had flipped: the device kept the other set's buttons (M1 swung on the device, the server refused it) until the next swap. | `Config.Weapons.swap.gap` (0.25 s): the device swaps at most once a gap and queues a press inside it. | #4 |
| 5 | A swap during a wind-up (Charged Overhead, Charged Shot, Valor Strike, a power's) let the strike land with the other set in hand, the weapon hidden, its pose held. | A swap pressed through a wind-up waits for it to land, on the server (CombatService.after) and the device. | #5 |
| 6 | A new body: HeroState went out just before Spawned set the power held, so a hero who died holding the weapon came back with the weapon's buttons on a hero holding the power. | WeaponService re-sends HeroState when the held set changed; the device holds the power on CharacterAdded. | #6 |
| 7 | On a phone a cast auto-aimed only 60 studs out: the ranged weapons' shots and beams (65-120: Rifle Shot 80, Railshot 120, Mega Beam 100) found no robot past 60 where a mouse's 6 degrees reached it. | Touch auto-aim follows the cast's range up to `Config.Move.touch.autoAimFar` (120), past 60 inside `autoAimFarAngle` (12 degrees). | #7 |
| 8 | A weapon's counter (Martial Arts' Counter Stance, Katana's Sheathe Counter, Sai's Catch) landed its riposte with no Mastery. | The riposte of a weapon row earns a Mastery hit. | #8 |
| 9 | A weapon's field (Bullet Storm, Card Storm, Typhoon, Cat's Cradle, the Orb Scepter's wisp) ticked with no Mastery for its whole time. | One hit a second per robot inside, like a channel. | #9 |
| 10 | Mace the weakest one-handed weapon by far (0.81 of the family, its health no better than the Baton's). | Mace Combo 0.7 -> 0.82 (hits 0.82/0.82/0.95/1.45), Spin Smash 0.45 -> 0.55. | #10 |
| 11 | The 800-Credit Sword 1.15-1.16 of the one-handed median and 1.20-1.22 of every earned weapon. | Sword Combo 0.6 -> 0.52 (0.52/0.52/0.62/0.95). | #10 |
| 12 | Sword and Shield 1.12-1.13 of the shields while as tough as Round Shield (Round Shield had no edge). | Slash and Bash 0.6 -> 0.56 (0.56/0.56/0.65/0.98). | #10 |
| 13 | Nunchucks 1.14-1.16 of the dual weapons. | Chuck Chain 0.42 -> 0.38 (0.38/0.38/0.46/0.76). | #10 |
| 14 | Twin Blasters 1.16-1.18 of the ranged weapons. | Twin Shots 0.45 -> 0.38, Bullet Storm 0.55 -> 0.5 a tick. | #10 |
| 15 | Nothing pinned each weapon move's feel and inputs. | A table test: every one of the 200 moves has a cooldown, its own look (weaponSigs), its weapon's cast and hit sounds, a knock kind on every damaging hit, a time on every lasting status, a Mastery gate on Z X C V, and every action a touch route. | #15 |
| 16 | Max Mastery (300) came 21-29 minutes of fighting after V at levels 15 and 40 (40 points a level all the way): the Mastered glow and the last swing trail were a one-evening goal. | `Config.Weapons.mastery.tail` {from 150, perLevel 160}: levels past V cost 160 points (max 30,000 points, was 12,000); X, C, V and the trails at 5, 40, 90 and 150 unchanged, the 220 trail later. One rule (`AbilityRules.masteryLevel` / `masteryPoints`) for WeaponRules, LabRules and LongGoals. | #0 #16 |

Older test changed on purpose: tests/run.luau's weapon test "points cap at max" expects
`WeaponRules.masteryPoints(Config, 300)` (30,000 points, #16) instead of 300 x 40.

Checked and fine (no change): Mastery's perHit, perKill and the X, C and V levels (above); weapon ranks (rank 1 free when Mastery opens a key, ranks 2 to
5 at a power's cost, kept through a respec, the PvP rank lift); the combo window (1.0 s, over every M1's cooldown);
every weapon move's cooldown runs on the server with the same leeway and recast rules as powers; charging (the modest
charge on aimed skills, no weapon is a charge-up power) and block rules (no casting while blocking) are the powers';
a held aim, charge, channel or beam drops with a swap (pass 3); the weapon shows only while held and the swing trail
lights only then; the exotic (Robux) weapons stay at or under the earned median (pass 14's band, rerun); hit stop,
knockback, sparks and the hit thud come from the shared hit path for every weapon move; citizens are never combat
targets. Pads' aim assist stays capped at 90 studs (Config.Input.assist, EL 890's light assist): Railshot and Mega
Beam past it need the crosshair on a pad.

For Lane B: the locked weapon key's note ("Mastery 25 opens X") could show the progress ("Mastery 12/25"); the HUD's
swap button could show a queued swap during a wind-up (it lands a beat later now).
For pass 27's files: EnemyService's Target type could declare `fight: boolean?` (BossService sets it; CombatService
reads it through EnemyService.target).

## Twenty-ninth pass (2026-11-26)

Why: nate's card today, "Slow levels 10 to 15 a bit" (Config.Economy.levels.mid x2.2: level 15 43 to 50 minutes after
the prologue, was 26 to 35). Pass 25 found the story's level gates never bound; after the card they do. This pass checks
Acts 1 to 3 against when typical heroes now reach each gate (tests/first30_sim.luau walked on to Act 3's end with
`stopStory`), and the missions' edges around it: picks and first clears in a party, sidekicks, a lead handed on, the act
endings, the Nemesis Showdown, task forces, the unlock line. No new feature, save version or title bit (ProfileSchema
untouched). Tests in `tests/polish_pass29_test.luau` (`ONLY="Polish pass 29"`; `PASS29_REPORT=1` prints the whole gate
table). Studio checks 2900-2908.

The gate table (#0; `PASS29_REPORT=1`): when each typical hero enters each mission after the prologue, and its level,
before this pass > after (both with nate's card), and the minutes it stood at the gate with nothing of the story to
play. Story-first plays the next mission the moment it opens; mixed clears 2 incidents between missions. Missions 2 to 13
did not move.

| # | Mission | Gate | Hero story-first | Hero mixed | Villain story-first | Villain mixed |
|---|---|---|---|---|---|---|
| 2-6 | Act 1 | 3-8 | 0:00-10:28, L3-10 | 0:00-18:43, L3-11 | as the hero | 0:00-18:26, L3-11 |
| 7 | Most Wanted | 9 | 13:55 L10 | 22:33 L11 | 13:55 L10 | 22:25 L11 |
| 8 | The Line | 10 | 16:33 L10 | 26:30 L11 | 16:33 L10 | 25:18 L11 |
| 9 | The Archive | 11 | 19:23 L12 | 30:40 L13 | 19:23 L12 | 28:40 L12 |
| 10 | The Old Grounds | 12 | 22:48 L12 | 35:33 L13 | 22:48 L12 | 32:32 L13 |
| 11 | Confession | 13 | 25:59 L13 | 39:22 L14 | 25:59 L13 | 36:34 L14 |
| 12 | Stolen Light | 14 | 32:11 L14 (waits 3.6) | 42:45 L14 | 32:11 L14 (waits 3.6) | 39:53 L14 |
| 13 | Taken | 15 | 43:14 L15 (waits 8.7) | 45:49 L15 (waits 0.7) | 44:42 L15 (waits 10.2) | 49:49 L15 (waits 7.6) |
| 14 | Uneasy Truce | 16 > 15 | 51:52 L16 (waits 5.5) > 46:23 L15 | 53:20 L16 (4.4) > 49:51 L15 | 54:02 L16 (6.2) > 47:51 L15 | 59:21 L16 (6.4) > 53:35 L15 |
| 15 | Guardian Protocol | 17 > 16 | 61:15 L17 (6.9) > 52:42 L16 (3.9) | 61:15 L17 (5.5) > 54:36 L16 (2.3) | 61:15 L17 (4.8) > 54:15 L16 (3.9) | 69:07 L17 (7.3) > 59:33 L16 (3.5) |
| 16 | Hero Hall | 18 > 17 | 67:49 L18 (3.6) > 61:15 L17 (5.5) | 69:20 L18 (5.1) > 61:38 L17 (4.0) | 71:57 L18 (7.7) > 61:49 L17 (4.6) | 80:05 L18 (8.0) > 69:28 L17 (6.9) |
| 17 | The Core | 19 > 18 | 71:15 L19 > 64:41 L18 | 73:05 L19 > 65:41 L18 | 75:23 L19 > 65:15 L18 | 84:01 L19 > 73:30 L18 |
| 18 | Become One | 20 | 74:46 L20 > 68:12 L20 | 77:11 L20 > 69:51 L20 | 78:54 L20 > 69:06 L20 | 88:33 L21 > 77:44 L20 |
| | Level 15 | | 43:14 (unchanged) | 45:49 | 44:42 | 49:49 |
| | Act 3 (Taken to Become One) | | 31.5 > 25.0 min | 31.4 > 24.0 | 34.2 > 24.4 | 38.7 > 27.9 |
| | Longest Act 3 wait | | 6.9 > 5.5 min | 5.5 > 4.0 | 7.7 > 4.6 | 8.0 > 6.9 |

Before nate's card (for scale, the same model): no gate bound at all; level 15 at 25:53 to 29:13, Act 3 16 min
story-first. Missions were 84% of Renown 10 to 15 then; after the card 66% (story-first) to 82% (mixed); Act 3 (levels
15 to 20) 92% before the card, 52% after it, with incidents the rest.

| # | Found | Fix | Test |
|---|-------|-----|------|
| 1 | After the card a story-first hero reached every Act 3 gate exactly at its level, one level a mission from 15: 4 to 8 minutes of incidents at each, Act 3 16 -> 31.5 min, 40% of its Renown from incidents (92% missions before) | Uneasy Truce 16 -> 15, Guardian Protocol 17 -> 16, Hero Hall 18 -> 17, The Core 19 -> 18; Taken 15 and Become One 20 kept (NATE TO TUNE) | #0 #1 |
| 2 | The sim stopped at level 15 | `stopStory` walks on until every mission is cleared; `missions` and `waits` per mission | #0 |
| 3 | A chooser who left handed the side to a member who never answered the card: the branch after it read their empty slot and the stage was skipped | the run keeps each side's picks (`run.picked`, `MissionRules.withPicks`) and the branches read them | #2 #3 |
| 4 | Only a side's chooser is asked; every other member cleared the mission with the card unanswered for good (Act 1's cards pay 2 Skill Points, later lines read it) | the first clear takes the run's pick into their story where it is empty (`MissionRules.picksToTake`) | #3 |
| 5 | The leader always got the first clear: a lead handed on to a friend behind in the story cleared that mission out of order (the story later skipped it) | every member's own story decides, the leader's too | #5 |
| 6 | A friend one level under the gate, the mission next in their story, played it all with the party and got nothing in the Journal (a level takes 4 to 9 minutes at 10 to 15 now) | up to `Sidekick.storySlack` (2) under the gate counts as at it (`SidekickRules.storyLevel`; NATE TO TUNE) | #6 |
| 7 | A chooser acts behind (their side's only member) saved the pick into a story that had not reached the mission: their own first play kept it and never asked them | the pick is saved only when the mission is theirs (cleared or open to them); else it is the run's only | #7 #15 |
| 8 | An act's ending broadcast ("PUBLIC ENEMY #1" and the name) went to helpers acts behind | only to members whose story has the mission cleared | #8 |
| 9 | The Showdown plays phased on the map (MapSites arena) but its Summon robots and Drone Swarm drones came down in the open world at the Live plaza: unreachable for the party, free to hunt passers-by | `NemesisService` robotAt puts them in the nemesis's phase | #9 |
| 10 | Those robots were never cleared when a Showdown ended | cleared with it | #9 |
| 11 | The Heal Drone's 1.5% a second against the Showdown's x3 health: a rank 2+ nemesis with plates and the drone outhealed a solo hero (never fell in the model) | `Nemesis.showdown.heal` 0.004 in a Showdown (`NemesisMath.healRate`); the city keeps 0.015 (NATE TO TUNE) | #11 |
| 12 | Each task force leg fired MissionService.Cleared: one run counted as 5 sidekick, mentor and mentor-quest clears | once, on the last leg | #12 |
| 13 | The weekly double ("the first clear each week pays double Renown") doubled the last leg alone, a fifth of the run | the whole run's Renown (`run.legRenown`) | #12 |
| 14 | `Progress.unlockAt` named only Act 1's missions: Act 2's last and Act 3's gates, what a hero waits on now, were never NEXT LV or on the banner | with the story, every act's (open ones only); without it as before | #14 |
| 15 | The poster's Showdown button mid-ambush or in a scene did nothing | the busy toast | #16 |

Checked and kept: mission robots and bosses at the level heroes really arrive: a run is at the party's level, so a gate
passed by never makes a mission easier; the hero's damage stays 0.80-1.06 of the typical hero's from 8 to 20; story bosses
37-50 s in Boss cinema's model from their gate to 5 over (Become One 89-107 s; that model overstates past 15, the
typical hero's own time holds flat); replays pay the mission row only (about an incident's rate); leaving, a wipe (a retry
at the spawn) and dropping mid-run (passes 5 and 15); the nemesis from level 8, once per 30 minutes, 15 minutes into a
session, never in a pocket, safehouse, the Crater, a boss fight or a trip.

Left for nate (numbers): Taken's 15 holds a story-first hero 8.7 (hero) to 10.2 (villain) minutes after Stolen Light
(959 Renown for 14 -> 15 is the card's own step; side quests and task forces are open then, the sim plays incidents);
the card did not lengthen Act 1 (it ends at level 10, 14 minutes after the prologue, before and after) but Act 2 (17 ->
29 min story-first); missions are 66-82% of Renown 10 to 15 (84% before); the city nemesis escapes after 3-7 s of hitting
(typical hero to a starter kit); 7 pockets serve up to 30 players (on-map runs still take one); the Showdown at rank 5
runs about 100-150 s solo with three traits (rank 2: 72-108 s).

For Lane B: Toasts, Hud (NEXT LV) and JuiceFx's level-up line can pass the Journal to `Progress.unlocksBetween`,
`nextUnlock` and `unlockAt` so Act 2 and 3 missions read as unlocks; the phone pill reads "MISSION 13 AT LEVEL 15" (Act 3
counts from 1 elsewhere: "Act 3, Mission 1"); Patch has no line during a level wait (the HUD's "Help out around the city!"
could name side quests or the Task Force board).

## Thirtieth pass (2026-11-26)

Why: the endgame and the long-term loops, what brings a player back on day 7 and day 30: levels 30 to 50, Legacy, gear
at the top end (upgrades, salvage, sets, Mythic, Lumen Dust), the Legendary and Mythic pity and gates, the daily and
weekly loops, the Hero Pass's pace, the long goals and the 1,000-hero pacing sim. No new feature, save version or title
bit (ProfileSchema untouched). Tests in `tests/polish_pass30_test.luau` (`ONLY="Polish pass 30"`, `LATE_REPORT=1`
prints the tables). Studio checks 2950-2961.

The late-game timeline (#0, #13, #14): median hours of play from a new hero (2 hours a day), EconomySim. "Spec" is the
spec's play model (Config.Economy.sim.per30, unchanged and still what the M9 and level cap tests read); "full" adds what
the game also pays and the spec model left out: the daily login and quests, the weekly episode and Heroic from 40
(EconomySim.run opts.full, new). Renown and Credits numbers are unchanged, so the hours are the same before and after;
what changed is what opens on the way.

| Level | Hours (spec) | Hours (full) | +h (full) | Opens there before | Opens there after |
|---|---|---|---|---|---|
| 30 | 17.5 | 14.0 | 1.5 | Move training 4, Legendary gear | same |
| 32 | 21.5 | 17.0 | 1.5 | Title: City Fixture | same |
| 35 | 28.5 | 22.5 | 1.5 | Title: Skyline Regular | same |
| 38 | 38.0 | 31.5 | 3.5 | Title: Old Hand | same |
| 40 | 46.5 | 38.0 | 3.5 | Level 40 trophy, Mythic gear, Heroic replays, Move training 5 | Level 40 trophy, Mythic gear, Heroic replays |
| 41-44 | 51-64 | 41-52 | 3-4 each | nothing | nothing |
| 45 | 68.5 | 55.5 | 3.5 | nothing | Move training 5 (and its choice move) |
| 46-49 | 73-87.5 | 59-70 | 3.5-4 each | nothing | nothing |
| 50 | 93.0 | 74.0 | 4.0 | Level cap, Legacy | same |

Before, 41 to 49 named nothing (about 36 hours of the full model with "NEXT LV 50"); now no stretch from 30 longer than
4 levels. A Legacy run (every mission already cleared, +10%): level 15 at 4.5 h (first run 3.5), 30 at 16, 40 at
37.5, the cap at 71 (first run 74). lateGrowth (1.03) keeps 3-4 hours a level from 40: about two play days a level,
level 30 by day 7 and about 46 by day 30 at 2 hours a day. Kept.

The hunt at level 45 (#4, #8; Config.Economy.sim.bossTiers 60% participant, 30% top 50%, 10% MVP, 1.2 bosses an hour):

| | Before | After |
|---|---|---|
| Hours a Legendary | 90 (MVP rolls only) | 10 |
| Hours a Mythic | 26 | 27 |
| Mythics for a full set of 7 | about 18 (random slots) | 7 |

The Hero Pass free track's last tier (#11; Pass XP from incidents, contracts and bosses, the daily first win, the weekly
episode's 4,000): 2 hours a day day 12 > 22, an hour a day day 18 > 36, half an hour a day day 25 > 50, of a 56-day
season.

| # | Found | Fix | Test |
|---|-------|-----|------|
| 1 | The Journal's Legacy goal read "of 10", but every Legacy reward (the bonus, the plate's stars, the creator's legacy pieces) stops at 5: ranks 6 to 10 gave nothing. | The bar ends at `Config.Hq.legacy.maxRanks` with the Hall of Legends note, "every rank earned" when full. | #1 |
| 2 | A Legacy retire wiped mobility training (mobRanks, mobMoves: up to 28,000 Credits a pick), added after the keep list. | `HqRules.retire` keeps both. | #2 |
| 3 | It wiped the job too (its ranks, titles and the ops still running, with their haul). | Kept. | #2 |
| 4 | Only a boss's MVPs (top 3) ever rolled a Legendary: a typical level 45 hero got one about every 90 hours and met the higher Mythic tier first. | `Config.Loot.legendary` (participant 2%, top 50% 4%; `LootTable.legendary`, `GearService.grantLegendary`), level 30+, on the MVP roll's pity. | #4 |
| 5 | The Loot Info's pity row named the MVP roll only. | It lists every tier's Legendary chance and the shared pity. | #4 |
| 6 | A boss's level is the server's median: a level 45 hero's Mythic (its pity spent) came at item level 10-20 on a server of new heroes. | A boss's Legendary and Mythic pieces roll at the hero's own level when higher (`Config.Loot.ownLevel`, `GearMath.pieceZone`); every other drop follows the zone. | #9 |
| 7 | A Mythic took a random slot: a second one in a slot is only Dust, so a full set needed about 18. | `GearMath.mythicSlot`: a slot the account has no Mythic in, then any. | #8 |
| 8 | Epic sets rolled uniformly over 5: 4 of every 5 set pieces did nothing for a hero whose path has a set. | Its own path's set at `Config.Loot.ownSet` (0.5). | #6 |
| 9 | Salvage paid the base value only: a +10 Legendary (about 3,000 Dust in it) salvaged for 160, so upgrading before the cap was a trap. | Half the upgrade Dust back (`Config.Gear.salvage.upgradeBack`, `GearMath.upgradeSpent`). | #7 |
| 10 | A Hero Pass season's roll wiped tiers reached and never claimed (Credits, Dust, titles, travel styles, the season's power path). | `PassRules.settle` claims them first, free and bought paid; PassService pays the Credits and Dust. | #10 |
| 11 | The free track finished in 12 to 25 days of an 8-week season at 30 minutes to 2 hours a day. | `Config.Pass.xpPerTier` 1000 > 2000 (days 22, 36, 50). | #11 |
| 12 | A hero with every side quest chain done could draw "Finish a side quest step" (and lose the day's bonus). | `DailyRules.picks`/`roll` take the keys the hero cannot count; DailyService passes "sideQuest" when no chain is in progress, open or replayable. | #12 |
| 13 | 41 to 49 named nothing (about 36 hours). | Move training 5 at 45 (was 40). | #0 #13 |
| 14 | The pacing sim left out the daily quests and login, the weekly episode and Heroic: it put level 40 at 46.5 h and the cap at 93 where the game's loops give about 38 and 74. | `EconomySim.run` opts.full (`Config.Economy.sim.full`); the spec model is unchanged without it. | #0 #14 |
| 15 | Nothing modelled a Legacy run. | opts.legacy (missions cleared, the bonus): the cap in about 71 hours. | #0 #14 |

Older tests changed on purpose: tests/run.luau's "M3: levels" test ("after 40 the next unlock is the cap and Legacy")
now expects move training 5 at 45, then the cap; tests/polish_pass7_test.luau #1 and #2 count GearService's drop paths
with grantLegendary (four LootDrop packets; three roll from GearMath.pieceZone's zone).

Checked and fine (no change): lateGrowth; Credits sinks late (mobility 28,000 a pick, HQ 94,000, 40 weapons, styles:
about 2,100 Credits a 30-minute block at 45 never runs out of things to buy); upgrade Dust (about 240 an hour at 45,
+5 Legendary about 590, +10 about 3,000: a long sink, not a wall); the Mythic gate (40) and pity (40); the Epic pity;
the daily streak (the UTC day, one missed day forgiven a week, an unclaimed reward paid at the next login); the weekly
bounty and firstContracts (account-wide, no alt farm); Fame ranks (rank 10 about 95 hours); the respec (free, refunds);
Heroic's pay; the Legacy bonus (+10% Renown and Credits, capped at 5).

Left for nate:
- After rank 5 a Legacy gives nothing more, and Renown at the cap is thrown away (no paragon-style track): both would be
  features.
- 22 of the 27 power paths have no Epic set (sets exist for Volt, Frost, Titan, Pulse and Blade): their Epic set
  pieces' bonuses do nothing. New sets would be content.
- Hero Pass season 3 is not written: from week 2986 (about 2027-03-22) the pass shows closed (PassService is honest about
  it), the episodes replay season 2's.
- The daily login track's Credits are flat (300-800): a level 45 earns that in about 5 minutes (2026-11-18's call).
- Every reset is 00:00 UTC (4 pm on the US west coast); the weekly grace covers a schedule that crosses it.

For pass 29 (story) and the first-30 lane: the weekly episode's step Renown is flat (600, done 1,500) and goes through
the rookie boost, so a new hero who clears 6 incidents on a Monday gets about 1,800 Renown at levels 1 to 3 and a level
12 hero about a level of nate's 2.2x band per step (first30_sim has no episode). Config.Story.levelTitles could add
titles at 42, 44, 46 and 48 (Config.Story is pass 29's).
For Lane B: the Legacy confirm (HqHud) could say mobility training and the job are kept; a toast when a season's end
claims tiers ("Hero Pass: N rewards claimed"); Creator lvl pieces between 41 and 49 would fill the band's level line.

## Thirty-first pass (2026-11-26)

Why: Lune runs the pure rules but never a Roblox service, remote or device, so a correctness review of passes 23 to 30
and nate's three cards (Pvp.damage.scale; Pvp.rankLift with PvpRules.rankFactor and FlagService.damage's `eff`;
Economy.levels.mid) for what only Studio would hit: 42 non-merge commits on src since 249f6ca6, Lane B's (side quest
chains, Toasts, Hud and HUD text, the creator, cosmetics and flight trails) left out. Read by hand, plus the luau-lsp
type check on every changed file, a require-cycle scan and every new config key's path against where it is read. No
new feature, tuning number or save change (ProfileSchema untouched). Tests in `tests/polish_pass31_test.luau`
(`ONLY="Polish pass 31"`). Studio checks 3000-3005.

| # | Problem (what Studio would do) | Fix |
|---|---|---|
| 1 | Pass 25's `AbilityRules.fillsOnly` let a loadout save through away from a safehouse when it only filled empty slots, but `setLoadout` also puts the saved loadout in hand: "filling" loadout 2's empty slot (level 20's super, a 4th skill) in the street swapped from loadout 1 to 2 there | the fill counts only for the loadout in hand (`index == hero.loadoutIndex`); every other save still needs canSwap's place |
| 2 | Pass 27's live check on a robot's floor marker (CombatFx.warn, CombatClient.windingUp) reads the windup flag, but an evil twin's travel warning lasts wind + air and its launch zeroes windupUntil: the landing ring (and the rush's lane) faded at take-off, the moment it mattered | windingUp also holds while the twin's travel runs: TRAVEL stage 1 to the planned launch (+0.35 s for the launch packet), stage 2 through the flight, stage 3 (landing) ends it; a stun in the crouch still fades it at about the launch |
| 3 | Pass 25's held incident clock moved `deadline` with `now` on the server only: the device counts the time left itself and the row's other fields never change while held, so SendGate sent it once a keep-alive: the tracker counted down and jumped back up every 5 s for up to 150 s | a held row (clock not running) goes every send (Incidents.spawner.updateRate, 2 a second) until the clock runs |
| 4 | Pass 24's `ledger.losses` (Pvp.loss.perHour) kept a list for every hero who ever lost a PvP fight on the server, pruned only when that hero lost again | PvpRules' prune (every win) drops a loser's list once its last entry is over an hour old |
| 5 | Pass 24's protectStep keeps spawn protection full in the safe area by moving protectUntil every tick with no packet: the device's PROTECTED badge (FlagState protectLeft) went after 5 s inside the safehouse while the server still protected, and the step out sent nothing | while held FlagState carries the most the hold can last; the hold's end is in the packet key, so the real 5 s goes out the moment the hero steps out |

Checked and fine (no change):
- nate's cards: every `FlagService.damage` call site passes `eff` (pvpHit with the super or combo flag, the Mirror copy path); `rankFactor` reads `AbilityRules.effective` (passed in, so PvpRules stays free of it), returns 1 for a basic, an unknown or combo id, the higher hero and inside the band; `liftRank` reads the other hero's capped level; Pvp.damage.scale, hitCap and levelBand are read only on the server (Config.Balance's "server only" holds: no client reads); `Progress.xpToNext` is the only place the level curve is computed, so Economy.levels.mid reaches the HUD bar, EconomySim and the server alike.
- Pass 24: DeathService.settle's ledger, loser id and `now` in scope; lossOk records only when it pays; the farm cap's hour fits the prune window (altWindow 3600); revive protection (FlagService.reviveProtect) required and called after sendDown; HeroService.cc returns the seconds applied, so a turned-away knockup lifts nothing; Status' families read Config.Pvp.dr; heals marked raw (drains, Rewind) skip pvpHealScale; Fame's catch-up is idempotent; HqRules.bossSimHp clamps the level and Formulas has no requires (no cycle).
- Pass 25: Progress requires StoryPlan, which requires nothing (no cycle; a scan of every top-level require in src found none); BossService's openingDone reads a new account's character 1 (story.opening 0) and `promised` is cleared on leave; EconomyService.addRenown's new payLevel reaches the boss, its bounty and events; IncidentService's `positions` and `S.clock` in scope; GuideClient's helpers are all defined before powerStep, State.profile has a default wallet, and its steps run at 1 Hz (sqStep's `till += 1` is a second).
- Pass 26: MoveController's `feel` functions are all defined before the frame step runs (feel.press after onPressed); M (MoveRanks.config) carries touch, air, leap.buffer and stamina.restart; one RaycastParams each in MoveFx and FeelFx, its filter reset when the character changes (MoveFx's folder is made before any ray); CameraController reads MoveController.config(); MoveGuard requires Status and re-arms boosting only for Flight.
- Pass 27: EnemySim.damage reads `EnemySim.attackTally`, set at load before any call; every robot has homeX and hurtAt; BlockService's direct sim list keeps the old filters (alive, disguised, untouchable) and EnemyService.get was the same sim table; EnemySim.knockWeight takes a nil cfg; CraterService.holeFloor's locals (S, G, book, filled) exist and only unphased slab holes count; SiteKit's floorSpot reads Config.Enemies.spawnStep at its real path; every other warn (slam, shockwave, sweep, dive, charge) lasts exactly its wind-up.
- Pass 28: masteryCand is defined before every caller; hitArea's second return reaches gainFor where it is passed straight through, and the three `local n = hitArea(...)` callers (perk bursts, throws, roof drops) carry no weapon; WeaponService's deferred swap fires after the wind-up's own timer clears hero.windup (scheduled 0.02 s later), and is dropped for a Downed or defeated hero; Killed's `e.target` is EnemyService.damage's target marker.
- Pass 29: MissionRules.withPicks and picksToTake, SidekickRules.storyLevel and the Run fields (`picked`, `sides`, `heroes`) exist where used; NemesisService's robotAt reads EnemyService.phaseOf/setPhase, clearRobots also clears the nemesis's own robotMults row (its id is in e.robots); TaskForce's legRenown lives on the run.
- Pass 30: Config.Loot.legendary's tiers match BossMath's (participant, contributor; the MVP rolls its own), GearService.grant still asserts an unknown loot source as LootTable.roll did, mythicSlot compares numeric slots, PassService's settle pays through EconomyService at load (the profile is loaded) and BadgeService.book exists; DailyService's SideQuestPlan calls match their signatures; HqRules.retire keeps keys the character really has.
- Config paths: every key added in these passes (Incidents.spawner.clock, Cinema.camera.runFov, Fx.robots.warn, Destruction.rubble.slope and ground.slab.robotSlope, Enemies.caps.hitTurn/tauntHold/leash, Enemies.knockWeight and spawnStep, Pvp.flag.safeHold, crater.rewarn, protectHoldMax, downed.reviveGrace, loss.perHour, farm.perHour, Move.touch.autoAimFar/autoAimFarAngle/dragTurn/markerFlySpeed/markerClearance, Weapons.swap.gap, Hq.bossSim.atLevel, Sidekick.storySlack, Nemesis.showdown.heal) is read at the path it is defined at.

For pass 32 (performance, not changed here): EnemyService's height function now calls CraterService.holeFloor, which walks every live crater, on every robot height look (walks, wall and step checks, lineClear's up to 48 looks a blow); a per-tick hole list or a cell lookup would cut it. #3's held incident rows go twice a second per held incident to each player who knows it (8 numbers; about 1-2 per player at most times). FlagService.send formats its key string for every player every 0.25 s. EnemySim.lineClear per hero per area blow.

For Lane B: WorldHud's tracker key for an incident includes `inc.deadline`, which every IncidentUpdate rewrites (`now + left`, a fresh float), so a tracker hidden with its X comes back on the next update of any incident (every keep-alive before, twice a second while a clock is held now); keying on the incident id instead would keep it hidden. GuideClient's cost-held move training line never expires: with the Guide radio off it waits behind the queue for good (harmless while the radio is off; said late when it is turned on).

## Thirty-second pass (2026-11-26)

Why: performance after passes 7 to 30, for a 30-player server and for phones. Many of those passes added work per hit,
per tick or per frame (crowd scaling, robot threat turns and sight lines, holes and rubble in the robots' heights, PvP
rank factors, Mastery checks, the movement camera and effects, the underwater checks). Same outputs, cheaper: no new
feature, no save change, no tuning number changed (one new perf range, Config.Deep.look.bobRange). Measured in Lune
against the code before the pass (destroy-all 12403a72) and pass 6's budgets, the best of several runs (the CPU was
shared); read the server's tick paths and the device's per-frame loops. Tests in `tests/polish_pass32_test.luau`
(`ONLY="Polish pass 32"`, `PASS32_REPORT=1` prints the timings). Studio checks 3050-3057.

| Path (Lune) | Before | After |
|---|---|---|
| A robot's height in the real holes, 64 craters live (CraterService.holeFloor), 20,000 reads | 52.7 ms (2.6 us a read) | 18.9 ms (0.94 us) |
| The same at the crowd's 106 height reads a 60 Hz step | about 0.28 ms a frame | about 0.10 ms a frame |
| A lower hero's PvP hit's rank factor (PvpRules.rankFactor), 7,160 hits | 16.1 ms (2 ability rows built a hit) | 2.6 ms (none after the first) |
| The robots' push pass (EnemySim separate), the crowd scene | 0.074 ms a step | 0.070 ms a step |
| The robot tick, pass 6's crowd (90 robots, 30 heroes, 60 Hz) | 0.157-0.18 ms a step | 0.156-0.178 ms a step (budget 1.5; pass 6 measured 0.15) |
| A world boss fight with 30 heroes (BossSim, 10 Hz) | 0.015 ms a step | 0.015 ms (fine) |

| Path (Roblox only) | Before | After |
|---|---|---|
| CityBuilder.heightAt (every robot height read) | 2 Instance lookups and a require a read | none (kept) |
| The boss's crowd rows (BossService, 10 Hz) | a row per hero on its list a tick (300+ tables a second) | 0 (kept rows) |
| Power on every hit (HeroService sharedMight) | the hero's position read every hit | only when a Shared Spark wearer is there |
| Underwater client (DeepClient, every frame, every device) | every waiting R15 commuter moved, a carriers table, a string a refilling cache | only commuters within 400 studs, 0 tables, a string a second |
| Building impacts (BuildingFx: cracks, chips, craters, body-through) | a new RaycastParams and list each | one, set again when City or the folder changes |

The checksums of every robot's place, health and target after 10 s of the crowd (two seeds) are the same before and
after (#8), and the hole floors and rank factors are compared value by value with the old code (#1, #3).

| # | Found | Fix | Test |
|---|-------|-----|------|
| 1 | Every robot height read walked every live crater calling SlabRules.robotFloor (three calls a hole) for every open slab hole: about 0.28 ms a frame at 64 craters, more than the whole robot tick. | `SlabRules.floorAmong`: each hole's square checked inline first, the same floors. | #1 |
| 2 | CityBuilder.heightAt looked up and required ParkBuilder on every read. | Found once. | #2 |
| 3 | PvpRules.rankFactor built two whole ability rows (clone and mods) on every PvP hit of a lower hero. | The ratio kept per config, effective, ability, ranks and pick. | #3 |
| 4 | Power on every hit read the hero's own position for Shared Spark even with nobody wearing it. | Read once another hero wearing it is found. | #4 |
| 5 | BossService made a crowd row per hero on the list ten times a second. | Rows kept and filled in place. | #5 |
| 6 | DeepClient moved every waiting commuter (an R15 rig each) every frame on every device, anywhere on the map, and made a carriers table and a countdown string a frame. | Only within `Config.Deep.look.bobRange` (400) of the camera (a far one stands where it last stood; a dropped one goes back to its pocket), one kept table, keys made once, the string once a second. | #6 |
| 7 | BuildingFx made a RaycastParams and its list on every impact. | One, set again on a change. | #7 |
| 8 | The robots' push pass did the full sums for every pair. | Pairs more than the two radii apart on x or z are passed over (the same pushes in the same order). | #8 |

Checked and fine (no change): EnemySim's whole tick (0.16-0.18 ms a 60 Hz step, budget 1.5); BossSim.followCrowd and
the boss tick; lineClear (called only for heroes already in a blow's reach, and the hole floor under it is now cheap);
hitTurn and bossTurn (every 1.5 s a robot); attackTally (once a pick); IncidentPlan's crowd steps (twice a second an
incident); EnemyService.resize; masteryCand; MoveGuard (cached move configs); FlagService's 4 Hz tick; CinemaPlan.speedView
and MoveFx (pass 26 already writes on change); the low preset's effect budgets (every new effect reads its preset count).

Left as found: CombatService's `cands` still builds a fresh candidate row per robot each cast and field tick (pass 6's
note: pooling them changes hit order); FlagService.send's key string (120 small strings a second; pass 31 edits that
function); SiteKit.heroesIn reads every hero's position for each incident's crowd step (twice a second); CityBuilder.heightAt
still walks every collapsed and part-fallen building on each read (a grid would help a server after a destroy-all spree).

For Lane B: Hud's and PvpHud's RenderStepped write every bar, text and colour every frame and build tables (State.kit()
twice, the action table literal, MoveController.labels(), the key line's parts, string.format for health): writing only
on a change would save a phone the most of anything found on the device.

## Thirty-third pass (2026-11-26)

Why: how the world and story boss fights feel and read, against pass 27's phone rule (0.45 s to react, then out of the
painted area at a run of 20, a swim of 24), with hits through walls or from out of view, phase changes and enrage,
anti-cheese counters, bosses after destruction, Downed heroes, targets in a crowd, and damage at levels 15, 30 and 40
(a typical hero should take 3 to 5 big hits). No new feature, no save change (ProfileSchema untouched). Tests in
`tests/polish_pass33_test.luau` (`ONLY="Polish pass 33"`; `BALANCE_REPORT=1` prints both tables). Studio checks
3100-3112.

Telegraph spare (warn minus the 0.45 s reaction minus the run out at 20, swim 24 for the Leviathan; only the rows that
were short; every other row of the 114 was already at 0 or over and is unchanged):

| Boss | Move | Warn before | Spare before | Warn now | Spare now |
|---|---|---|---|---|---|
| Rustjaw | Stomp | 1.6 | -0.10 | 1.75 | +0.05 |
| Rustjaw | Swipe | 1.2 | -0.02 | 1.3 | +0.08 |
| Rustjaw | Swat | 1.2 | -0.50 | 1.75 | +0.05 |
| Rustjaw | Leap | 1.8 | -0.45 | 2.3 | +0.05 |
| Lumen Maw | GravityPull (drag 14 to 10) | 1.6 | -0.95 | 1.6 | +0.05 |
| Lumen Maw | SnapUp | 1.2 | -0.32 | 1.6 | +0.08 |
| Lumen Maw | LureBeam | 1.6 | -0.10 | 1.75 | +0.05 |
| Leviathan | Surge | 1.6 | -0.93 | 2.6 | +0.07 |
| Leviathan | Breach | 1.2 | -0.50 | 1.75 | +0.05 |
| Leviathan | Whirlpool (drag 10) | 1.6 | +0.05 | 1.6 | +0.48 |
| Storm Colossus | Thunderhead | 1.2 | -0.68 | 1.9 | +0.02 |
| Storm Colossus | Vortex | 1.6 | -0.10 | 1.75 | +0.05 |
| Swarm Queen | FistSweep | 1.3 | -0.02 | 1.35 | +0.03 |
| Swarm Queen | GiantStomp | 1.7 | -0.50 | 2.25 | +0.05 |
| Swarm Queen | HiveCrush | 1.2 | -0.50 | 1.75 | +0.05 |
| Swarm Queen | DroneChain | 1.6 | -0.10 | 1.75 | +0.05 |
| Quarry Titan | GroundSlam | 1.7 | -0.15 | 1.9 | +0.05 |
| Quarry Titan | Eruption | r 85, 2.0 | -1.70 | r 70, 3.0 | +0.05 |
| Quarry Titan | MagmaGeyser | 1.2 | -0.50 | 1.75 | +0.05 |
| Quarry Titan | BoulderLeap | 1.8 | -0.45 | 2.3 | +0.05 |
| Doctor Drizzle | SpinCycle | 1.2 | -0.39 | 1.65 | +0.06 |
| Doctor Drizzle | HoseLasso | 1.6 | -0.10 | 1.75 | +0.05 |
| War-Frame | GroundSweep | 1.3 | -0.13 | 1.45 | +0.02 |
| War-Frame | FlakBurst | 1.2 | -0.14 | 1.4 | +0.06 |
| War-Frame | GrappleClaw | 1.6 | -0.10 | 1.75 | +0.05 |
| HQ boss sim | slam (r 14) | ring 1.2, lands up to 0.1 late | | 1.5, lands on time | +0.35 |

Big hits (an unmarked big move's hit as a share of max health; Formulas.health with Sim.gear Vitality; typical hero
1,076 / 1,909 / 2,653):

| Level | Before (20 + 4/level) typical | Now (12 + 6.5/level) frail | typical | tough | enraged | worst marked move | hero 7 levels under |
|---|---|---|---|---|---|---|---|
| 15 | 14.9% (7 hits) | 21% | 21% (about 5) | 15% | 27% (about 4) | 40% | 39% |
| 30 | 14.7% | 23% | 23% | 16% | 29% | 43% | 38% |
| 40 | 13.6% | 22% | 22% | 15% | 27% | 40% | 35% |

| # | Problem | Fix |
| 1 | Rustjaw's Stomp and Swipe gave a phone 0.02-0.10 s too little to get out | warns 1.75 and 1.3 |
| 2 | The 7 swat columns (Swat, SnapUp, Breach, HiveCrush, MagmaGeyser, SpinCycle, Thunderhead) warned 1.2 s for a ring a phone cannot leave in time | 1.6-1.9 s each |
| 3 | Rustjaw's Leap and the Titan's BoulderLeap landed 0.45 s before a phone could clear the ring | 2.3 s |
| 4 | The 5 tethers (LureBeam, Vortex, DroneChain, HoseLasso, GrappleClaw) were 0.10 s short | 1.75 s |
| 5 | The big ring hazards (Surge for swimmers, GiantStomp, GroundSlam, Eruption at r 85) could not be outrun at all | longer warns; Eruption r 70 and 3.0 s |
| 6 | FistSweep and the War-Frame's GroundSweep were a hair short | 1.35 and 1.45 s |
| 7 | GravityPull's drag of 14 beat a run of 20 by too much to escape in the warning | Config.Boss.pull.drag 10 (client and server read it) |
| 8 | The pull's drag on the device moved heroes faster than MoveGuard allowed, so the server could pull them back mid-fight | BossService grants the drag distance (drag x time + 10) on every pull warning |
| 9 | The pull dragged Downed heroes and fliers far above the boss | WorldFx skips the Downed and anyone higher than the pull reaches |
| 10 | A big hit was a seventh of a hero's health, so fights never threatened a hero | Config.Boss.scale 20/4 to 12/6.5 (about 5 hits, about 4 enraged); hp.perHero 82,000 to 78,000 so pass 20's solo band holds |
| 11 | Rings, cones, lines, pulls and gusts from the boss's body hit heroes standing behind a whole building | BossSim.sheltered: a standing box at least head height on the line from the body blocks it (Config.Boss.cover.head) |
| 12 | Circles and floor zones measured height from the street, so a hero on a roof or the quarry terrace was missed or always hit | BossSim.floorUnder: from the roof or ground under the hero |
| 13 | Those circles were drawn on the street under a hero on a roof | warn and strike events carry `floors`; WorldFx and BossTelegraph draw on them |
| 14 | The Lumen Maw fights in the Old Quarry but had no quarry ground | its sim gets the quarry ground like the Titan |
| 15 | A passer-by on the edge of the arena could be aimed at over the heroes fighting | BossSim.marks: heroes who hit or helped in the last `active` seconds first, everyone if none |
| 16 | The kite and air counters (leaps, homing shots) could fire at heroes who were not in the fight | only on fighters |
| 17 | The boss walked toward everyone in range, passers-by too | it walks toward the fighters |
| 18 | A burst that skipped a phase skipped its shield and summon | they fire for every phase passed |
| 19 | PHASE, ENRAGED, IT CALMS DOWN, IT'S COMING DOWN, CORE EXPOSED and THE SWARM RE-FORMS (with sounds) showed across the whole city | only where the boss bar shows (BossRange), story and mission bosses always; the animations still play everywhere |
| 20 | The HQ boss sim's slam ring showed 1.2 s but the slam could land up to a tick late or early | Config.Hq.bossSim.slamWarn 1.5, and it lands at the time the ring gave |

Checked and kept: story bosses' scripts (every telegraph already has room; their hurt is 8-20% of max health); revives
and the Downed (a Downed hero is not a mark or hit, as before); contribution for support and healers (BossMath scores 50% damage share, 30% support share
for heals, shields, rescues and revives, 20% objectives, so a healer alone in support takes its full 30%; a healer is a
"fighter" for #15 because healing sets the ledger's `last`); the Leviathan's depth limits (pass 21's); stuck bosses after
collapses (the ground function and the walls book now match the arena; no stuck case was found in the sims).

Older tests updated on purpose: M6's maxHp numbers for perHero 78,000 (83,000 solo, 785,000 for ten, prep clears
737,900, the 15% cap 667,250), and M6's Rustjaw stomp damage now reads Config.Boss.scale (284 at level 20, was
(20 + 4L) x 2 = 200).

For pass 32 (performance, not changed here): `pick` and `marks` build new lists every 0.1 s step; `sheltered` calls
BuildingState.boxesNear for each hit hero on every body strike; `floorUnder` runs for every high hero on circles warns
and resolves and on floor zone ticks; heroList looks up the ledger for each hero every step; the pull grant loops every
hero once per pull warning.

For Lane B: the boss bar does not show ENRAGED, so a hero who arrives late never sees it (the bar's text and phase
readout are Lane B's); "BOSS DEFEATED!" and "IT GOT AWAY!" still show across the whole city (WorldHud's result card,
not the banners gated here).

## Thirty-fourth pass (2026-11-26)

Why: how the open-world activities feel and vary minute to minute for a hero playing between missions: incidents
(IncidentPlan, IncidentSpots, IncidentService), the 6 random events and their 6 later ones (EventPlan, EventService),
the Contract Board (ContractPlan, ContractService), the deep's caches and Sunken Line rescues (UnderwaterService) and
SiteKit. No new feature, no save change; passes 21, 22 and 25's scaling and clocks kept. New sim
`tests/openworld_sim.luau` walks a hero and a squad of 3 through 30 minutes at levels 5, 20 and 40 on the real rules
(the pick and its avoid list, the event scheduler, the board's offers and seeds, pass 22's step times, Progress.earn,
EventPlan.pay, ContractPlan.pay, the medals), 4 seeds (Downtown and the outskirts in turn) x 3 policies (incidents
first, contracts first, mixed), events taken whenever one is up. A real clear is read as 1 to 2.2 times the model's
clean one for the medals only (OW.PLAY). Tests in `tests/polish_pass34_test.luau` (`ONLY="Polish pass 34"`,
`OPENWORLD_REPORT=1` prints the tables). Studio checks 3150-3165.

Variety, before > after (incident counts are clears over the 12 runs of a row):

| Level, heroes | Incidents: straight back / one of the last 3 | Contracts: straight back, same sites again | Events: same goal twice | Longest wait |
|---|---|---|---|---|
| 5, solo | 0 / 66 > 0 / 0 of 330 | 6, 68 > 0, 0 of 202 | 3 > 0 of 64 | 25 > 25 s |
| 5, squad of 3 | 38 / 106 > 5 / 19 of 468 | 8, 103 > 0, 0 of 258 | 3 > 0 of 65 | 22 > 22 s |
| 20, solo | 0 / 37 > 0 / 0 of 348 | 7, 72 > 0, 0 of 208 | 3 > 0 of 65 | 27 > 27 s |
| 20, squad of 3 | 30 / 68 > 4 / 12 of 490 | 8, 109 > 0, 0 of 260 | 3 > 0 of 66 | 22 > 22 s |
| 40, solo | 0 / 39 > 0 / 0 of 352 | 7, 72 > 0, 0 of 209 | 3 > 0 of 65 | 23 > 22 s |
| 40, squad of 3 | 26 / 63 > 4 / 9 of 496 | 8, 109 > 0, 0 of 262 | 3 > 0 of 66 | 22 > 22 s |

Credits and Renown a hero a minute by type (time on it, its travel in), before > after:

| Level, heroes | Incident | Event | Contract |
|---|---|---|---|
| 5, solo | 132 > 132 Cr, 42 > 43 R | 75 > 110 Cr, 103 > 38 R | 182 > 198 Cr, 61 > 67 R |
| 5, squad | 163 > 160 Cr, 52 > 51 R | 90 > 131 Cr, 124 > 46 R | 78 > 83 Cr, 26 > 28 R |
| 20, solo | 235 > 237 Cr, 80 > 81 R | 132 > 195 Cr, 189 > 70 R | 354 > 386 Cr, 117 > 129 R |
| 20, squad | 284 > 290 Cr, 95 > 97 R | 159 > 230 Cr, 227 > 82 R | 148 > 157 Cr, 49 > 52 R |
| 40, solo | 379 > 382 Cr, 130 > 132 R | 211 > 307 Cr, 306 > 111 R | 582 > 634 Cr, 191 > 211 R |
| 40, squad | 466 > 467 Cr, 158 > 158 R | 247 > 367 Cr, 359 > 133 R | 242 > 256 Cr, 80 > 84 R |

Incident medals (gold / silver / bronze), before > after: level 5 solo 270/52/6 > 93/195/42, squad 445/30/0 >
309/153/6; level 20 solo 297/40/3 > 185/157/6, squad 442/31/0 > 409/81/0; level 40 solo 305/34/4 > 201/145/6, squad
459/32/0 > 411/85/0. The deep (unchanged): caches 1,182-2,410 Cr and 86-164 R a minute, commuters 272-624 Cr and
109-287 R, the whole set in 2.1 min then 15 min of cooldown.

| # | Found | Fix | Test |
|---|-------|-----|------|
| 1 | A hero's next incident left out only their last spawn: with two kept round them, 11-20% of solo clears repeated one of the last 3. | `Incidents.spawner.recent` 4: none of the last 4 nor one up now (IncidentPlan.remember, avoidFor, pick's list). | #1 |
| 2 | A squad of 3 got the template just cleared straight back on 5-8% of clears (each hero's list was their own). | The ones up round the hero count whoever owns them (within the spawner's 300 studs), a helper remembers what they helped clear, and with too few templates the oldest are given up first. | #1, #14 |
| 3 | The event scheduler only stopped the same event twice in a row: two defends or two rescues came back to back. | `Events.scheduler.recent` 3 and never the last one's goal (EventPlan.fresh), while the pool keeps another. | #2 |
| 4 | Event pay skipped M9's Economy.scale: Renown a minute 2.3-2.5x an incident's, Credits 0.55x. | `Events.reward.scaled` through EventPlan.pay: 0.84-0.9x and 0.8x. | #3 |
| 5 | The contract radar covered 5 of the 12 kinds: a Vault Job, Drone Sweep, Stakeout, Rescue Run, Escort, Demolition or Generator Hold had no marker for its goal. | A radar goal for every kind (the Rescue Run's pad once a citizen is carried). | #4 |
| 6 | An incident's bar sat still through a one-goal step (the tram, a relay, the valve, a captain, the Mimic, the tow, the runner) and jumped at the end. | IncidentPlan.within: the goal's health moves the bar, up to 99%. | #5 |
| 7 | A one-target event read 0 / 1 until it fell. | EventPlan.shown: the target's health as a percentage. | #6 |
| 8 | The incident marker stayed where it spawned while the runner, the convoy, the tow car or the tram moved off. | IncidentUpdate carries the goal's x, y, z (2-stud steps); WorldClient moves the marker. | #7 |
| 9 | A lost incident vanished with no cue; an abandoned one was sent as a FAIL. | The `incidentLost` beat (questRetry) on a real fail; a quiet replace or abandon goes as GONE. | #8 |
| 10 | A lost event just ended. | The `eventLost` beat to every hero at it. | #8 |
| 11 | Mimic Crowd's find step had nothing to find: a tagged Mimic with no squadmate near showed itself at once. | `disguise.lone` 12: it hides until a hero walks up or it has had a target 12 s; with a squad as before. | #9 |
| 12 | A finished contract came back on the board with the same seed and the same sites for the rest of the 5-minute window. | ContractPlan.offers re-rolls on the day's count and leaves out the last 2 finished types. | #10 |
| 13 | A squadmate flying with a contract's owner was paid nothing unless they hit something. | IncidentService.share's squadmates within 250 studs get the capped helper share. | #11 |
| 14 | A villain slowed a hero's runner, spotted their convoy and blocked their shells (and the shell beat went to both sides). | IncidentPlan.holders on the runner, convoy and barrage; the beat to the incident's side. | #12 |
| 15 | A hero moved a villain's Escort truck, vault or defusal ring and Generator Hold (and the other way). | The same filter on every contract ring and the truck. | #12 |
| 16 | Every clear was gold (clean clears take 5-50% of the limit; gold was under half). | `medal.par` { gold 1.25, silver 2 } and a par on every template, capped by the old shares. | #13, run.luau M6 |
| 17 | WaterMain: a clean solo clear took 50 of its 100 s; a slower hero ran out. | Its time 120. | #13 |

Checked and fine (no change): the wait from one activity's end to the next being reachable is 22-27 s at every level
and turnout (incidents refill 1.5 s after a spawn slot frees, events every 4-6 min within a beacon hop); every type
pays Credits and Renown at every level (Renown a minute within 3x by type); no step needs anything a phone lacks (every
goal is hits, holds, carries or a flight; pass 25's touch checks); leaving and returning keeps a held clock (pass 25)
and a second hero joining scales the step (pass 21 and 22); IncidentSpots, SiteKit and UnderwaterService read fine.

Not changed, for nate: Incidents.helpRadius 90 is unused (a helper is paid wherever they hit its robots); a held clock
still starts after 150 s while the hero is at an event; squad contract pay is low (28-84 R a minute a hero, as only the
owner gets the contract's pay); the deep is a 2-minute burst (caches 6-9x an incident's pay a minute) behind a
15-minute cooldown. For Lane B: the two beats' lines are drafts; a one-target event's counter reads "43 / 100" and
could show "43%"; the lone Mimic change also holds for the side quests' find steps and the events' Mimic waves
(ParadeGoneWrong, HarbourFog); WorldHud's incident tracker key includes the deadline (pass 31's note). For pass 33:
nothing found.

## Thirty-fifth pass (2026-11-26)

Why: stealth and gadgets end to end, how they play and read: the sneak, robot sight cones and hearing, takedowns, the
Rogue's cloak, the meter, what breaks stealth, how robots search and give up, stealth in missions, incidents and
contracts, around other players and in PvP, bosses against the cloak; then every gadget's cooldown, use, aim and
effect on phones, pads and keyboards. Measured with small EnemySim runs (a robot planted at the origin, a sneaking hero
at the sneak's 11 studs a second, 60 Hz steps) against pass 27's phone rule (0.45 s to see and press) and the meter's
0.2 s send; read StealthService, StealthClient, the PvP aim, GearService's gadgets, GadgetClient and GadgetFx. No new
feature, no save change (ProfileSchema untouched). Tests in `tests/polish_pass35_test.luau` (`ONLY="Polish pass 35"`,
`PASS35_REPORT=1` prints the tables). Studio checks 3200-3213.

A sneaking hero standing in front of a Brute Bot in daylight (its cone 70 x 0.55 = 38.5 studs; EnemySim's 10 Hz think):

| Studs in front | "?" to "!" before | now | "!" after it first sees you, now |
| 5 | 0.32 s | 0.82 s | 0.95 s |
| 8 | 0.32 | 0.82 | 0.95 |
| 12 | 0.20 | 0.82 | 1.07 |
| 20 | 0.30 | 0.82 | 1.07 |
| 30 | 0.50 | 0.83 | 1.18 |
| 36 | 0.73 | 0.85 | 1.30 |

| Case | Before | Now |
|---|---|---|
| Sneak up from 20 behind to 6.5 at 11 a second: the takedown open (in reach, unaware) before the "?" | 0.10 s | stays open (6 s run); a hero who walks into its back (under 2 studs flat on a Brute) is noticed at 1.65 s |
| A robot fighting a hero who cloaks within 2.5 s of a cast: think steps it still targets the hero, "aware" events, in 1 s | targeted all 60 steps, 9 events | lets go on its next think (2 steps), 0 events |
| A takedown's blow, share of what it should take (a kill, an elite's 40%) | Shield Bearer from above in front 0%, Null Sentinel 20%, any of 18 robot kinds behind a Bearer's raised shield 40% | 100% each |
| A robot a thud turned "?": takedowns the server takes | every one in the thud's 16 studs (the device offered none) | none |

| 1 | A sneak up behind a robot: its peripheral sense (slow, within 0.3 of its range) covered its back, so the "?" came 0.10 s after the hero reached takedown reach and the prompt went with it: takedowns from behind were near impossible, on a phone always. | The back arc (takedown.behind, 75 degrees either side) senses a quiet hero only at touch range (StealthRules.inBackArc); its sides still sense slowly. | #0 #1 |
| 2 | Within 20 studs in front a sneaking hero's "?" turned "!" 0.20-0.32 s later: shorter than a phone player's reaction plus the meter's send, so the "?" warned nobody. | Config.Stealth.awareness.grace 0.75 (NATE TO TUNE): a "?" raised from unaware lasts at least that long before sight alerts it (e.susAt). A cast right by it, a search and a lure skip it. | #0 #2 |
| 3 | Cloaking within 2.5 s of a cast (the cloak's main use, getting out of a fight) left the hero loud: robots let go of the cloaked hero and took it back by distance on the same think, every think (it kept fighting, 10 "aware" events a second to every device near). | The cloak and Vanishing Act forget the fight before them (as Robot Guise already did); robots, a boss's turn and a crowd rebalance never take a cloaked hero past a bump. | #0 #3 #5 |
| 4 | Mobility move hits and perk bursts (CombatService.moveHit and burst: ground pound, dash strikes, Quakeheel, Echo Trail) never made the hero loud: a cloaked Rogue hit robots with them for the whole cloak, unseen, with Opening's crits. | A hit sets hero.loudAt; StealthService takes it like a cast (loud, a noise if quiet, the cloak breaks). | #4 |
| 5 | A takedown's blow went through EnemySim.damage with the hero's place as `from`: from above in front of a Shield Bearer it did 0 (its guard), a Null Sentinel took 20% of its share, a robot behind a Bearer's raised shield 40% (the kill failed), and a set-hits robot (the opening's drones) took one hit's share. | StealthRules.takedownAmount through mitigation, no `from` (the blow lands on its back panel, as the code's comment meant), a kill clears hitLife. An event robot's gap rule only raises a new hero's hit, so nothing there. | #0 #6 |
| 6 | A hero Downed in the 0.52 s beat still landed the blow. | No blow when Downed (the robot only reels). | #7 |
| 7 | The server took a takedown on a "?" robot though the device never offered one: a changed client could chain takedowns through the robots a thud had just turned. | canTakedown refuses any robot that is not unaware ("aware"). | #7 |
| 8 | A press inside the server's 1.2 s takedown cooldown showed the prompt and was refused with nothing on screen. | StealthClient shows no prompt until the cooldown is over; a refusal (not the cooldown) lets you press again. | #7 |
| 9 | The server trusted the device's "sneaking" and its move mode: a hacked walk or flying low with the mode faked was quiet at any speed. | Config.Stealth.sneak.pace 1.4 x the hero's own walk speed + 2 over 0.5 s (NATE TO TUNE, StealthRules.sneakPace): faster is not quiet (noticed by distance); never stood up or pulled back. | #10 |
| 10 | A cloak started unflagged kept its 6 s once the hero was flagged (the Crater's warning ran out, the PVP button). | StealthRules.cloakEnd: flagged mid-cloak it ends at most pvpTime (3 s) after it started. | #11 |
| 11 | A cloaked flagged enemy was auto-aimed by phones and pads and lock-on-able at any range, while a mouse had to find a 0.9-alpha shimmer by eye. | StealthRules.aimable and PvpClient.aimTargets: auto-aim and the lock take it only within the shimmer's 40 studs (a lock lets go past it), on every device; hand-aimed hits still land. | #12 |
| 12 | A gadget had only an alive check: a Downed hero hooked away, dropped a shield drone or a decoy; a stunned one hooked out of the stun; on a fast-travel flight, in the creator or carrying too. | The cast's gate (HeroService.disabled, traveling, the creator, carrying). | #13 |
| 13 | Every gadget use went to every player on the server: a private run's smoke, drone and decoy reached outsiders standing at the same spot, and the whole city drew far-off clouds. | Only within Config.Gear.gadgetSeen (300, new) in the user's own phase. | #14 |
| 14 | The Grappling Hook had no line: the hero flew to a point with only the throw clip. | GadgetFx.hook: a line and claw from the right hand to the hooked point through the pull, on every device. | #15 |
| 15 | A hook that found nothing in reach showed nothing at all. | The server marks the miss; the line shoots out to the hook's reach along the aim and winds back (no cooldown spent, as before). | #15 |

Checked and fine (no change):
- Allies fighting near a sneaking hero: robots on the loud ally never call the rest to the sneaker (a call goes only for a quiet target); a robot already fighting keeps its sense off, so a sneaker beside the fight stays hidden.
- Searching and giving up: a robot that loses its hero searches where it last saw it at half speed for awareness.hold (4 s), then goes back to its patrol; the leash's walk home forgets it; a robot called by another gets 1 s to find the hero before it searches.
- Missions, incidents and contracts: the quiet routes pay once with nobody in the party spotted; private runs' noises, takedowns and cloak events stay in their phase (solo keys); mission bosses refuse takedowns ("boss") and lose a cloaked hero past a bump like any robot (the first hit ends the cloak); the stakeout contract's Sneak Bots are unaffected.
- Bosses against the cloak: world bosses still see and hit a cloaked hero (Decisions: kept; a 6 s untargetable window every 28 s would be the strongest boss tool), Opening never crits in PvP, a PvP hit breaks the cloak, a flagged enemy sees the 40-stud shimmer and a cloaked hero's plate shows only to its squad.
- Smoke Bomb (blind 3 s and drop the target in 18 studs, its cloud drawn over that radius), Shield Drone (15% of max health for 8 s, the drone goes when the shield breaks) and Decoy (taunt in 30 studs for 5 s, a Rogue's lure 120) do what they show; cooldowns 30, 40, 45 and 60 s run from the server's book with the 0.1 s leeway; GADGET is a cluster button on touch, held RS on a pad, 3 on a keyboard; aim is the crosshair's (pass 12).

Left as found: Config.Stealth.noise.landing (35) and sneak.hush are never used: no landing makes a noise (a cloaked flier landing by robots, a drop from a roof onto one); wiring it would make the drop takedown noisier, so it is nate's call. A building collapse makes no noise for robots near it either (the cast that broke it already does). The client cannot tell a mission boss (EnemySim `boss`) or a scripted robot from a plain one (both wire bytes are full), so their TAKEDOWN prompt still shows and the server refuses it.

Older tests updated on purpose: Stealth's peripheral check now stands beside the robot (straight behind is the back arc, unseen; #1), and pass 12 #8 reads the gadget's aim kept as `lastAim` before it is sent (#15).

For Lane B: a refused takedown (StealthEvent k "refused", why aware, boss, far, front, busy, gone) shows nothing on any device: a short tag on the prompt ("IT SEES YOU", "TOO FAR") would say why. The stealth meter's text could name the grace ("IT'S LOOKING..." while a robot's "?" is up).

## Thirty-sixth pass (2026-11-26)

Why: nate, "missions glitchy". Pass 29 did the gates between missions; this pass is inside them, played as a hero would
on a phone: MissionService, the 7 pockets (PocketLayout), StoryPlan's steps, the fights, markers, fail and retry,
checkpoints, Downed, Give Up, leaving and dropping mid-run, squads (late, leaving, mixed sides, different progress),
the trips in and out, timers, soft-locks, robots out of reach, rewards once, and pacing. No new feature, no save change
(ProfileSchema untouched). New: a small pure sim of every story mission's steps in `tests/polish_pass36_test.luau` (#0;
`MISSION_REPORT=1` prints the table, `=2` every step): missions 2 to 18 on the real data (Config.Story's steps and
branches, PocketLayout's points, StoryPlan's stages and beat lengths, Formulas' robot health) at pass 8's pace (a run of
Config.Move.run with a third more for walls, a level's Zap Bolt x1.5, a choice card read in 4 s), for a solo Vigil, a
solo Syndicate, a squad of 3 and a mixed pair. Each step's time and its dead time: a walk with nothing to fight, a
letterbox past the member's own last line, a side waiting on the other. On-map sites are measured on the pocket's
points (MapSites lays them out under a yaw and a 0.95-1 scale). Fights in the model are quicker than a real new hero's
(pass 8: real play about 2x); the walks and the waits are what it measures. Studio checks 3250-3264.

Per mission, before > after (solo Vigil unless named; seconds; "back" is the walk from where a solo hero respawns to
the fight they died in, the worst of the mission; "far" the hold waves that came down more than 80 studs from where the
party was holding, out of every robot's sight):

| # | Mission | Solo total | Solo dead (longest) | Letterbox tails | Back after a wipe | Villain total, dead | Squad of 3 | Mixed pair, its wait | Far waves |
|---|---|---|---|---|---|---|---|---|---|
| 2 | Safehouse | 117 > 112 | 23 > 17 (12 > 10) | 3.1 > 0 | 14 > 7 | 144 > 142, 17 > 15 | 116 > 111 | 146 > 143, 25 | 0 |
| 3 | Framed | 170 > 170 | 22 > 22 (14) | 0.2 > 0 | 14 > 7 | 178 > 177, 21 > 20 | 136 | 189, 25 | 2 > 0 of 4 |
| 4 | The Copy | 117 > 116 | 21 > 20 (14) | 0.9 > 0 | 16 > 6 | 146, 45 | 117 > 116 | 117, 0 | - |
| 5 | The Signal | 147 > 145 | 24 > 21 (15) | 2.2 > 0 | 24 > 3 | 146 > 145, 20 | 138 > 136 | 140, 1 | 0 of 4 |
| 6 | Live | 221 > 220 | 31 > 30 (21) | 0.6 > 0 | 13 > 12 | 262, 55 > 54 | 176 > 175 | 234, 25 | 2 > 0 of 4 |
| 7 | Most Wanted | 169 | 13 (6) | 0 | 20 > 5 | 137, 20 > 19 | 115 | 172, 47 | - |
| 8 | The Line | 178 > 170 | 19 > 17 (11) | 1.3 > 0 | 18 > 2 | 163 > 161, 9 | 172 > 164 | 176 > 174, 18 > 22 | - |
| 9 | The Archive | 197 | 30 (19) | 0 | 19 > 10 | 192 > 194, 28 > 31 | 190 | 200, 19 > 20 | 0 of 4 |
| 10 | The Old Grounds | 184 > 180 | 26 > 23 (11) | 1.8 > 0 | 12 > 11 | 195 > 194, 56 > 55 | 176 > 173 | 183 > 181, 11 > 9 | 0 of 3 |
| 11 | Confession | 199 > 197 | 21 > 20 (12) | 1.5 > 0 | 12 > 7 | 152 > 135, 64 > 47 | 148 > 147 | 199, 52 > 55 | 0 of 3 |
| 12 | Stolen Light | 168 > 167 | 16 > 15 (8) | 0.7 > 0 | 12 > 8 | 157 > 156, 30 > 29 | 127 | 194 > 186, 56 > 49 | - |
| 13 | Taken | 182 > 181 | 24 > 23 (17) | 1.0 > 0 | 19 > 17 | 168 > 156, 15 | 146 > 145 | 177, 21 > 24 | 0 of 3 |
| 14 | Uneasy Truce | 141 | 24 (13) | 0 | 19 > 13 | 150 > 147, 41 > 38 | 139 | 161, 22 | - |
| 15 | Guardian Protocol | 183 > 178 | 12 (11) | 0 | 18 > 11 | 183 > 177, 13 > 12 | 181 > 176 | 182 > 177, 4 | 0 of 12 |
| 16 | Hero Hall | 235 > 223 | 49 > 37 (25 > 13) | 0.3 > 0 | 18 > 12 | 221 > 220, 38 > 37 | 180 > 168 | 219 > 207, 33 > 21 | - |
| 17 | The Core | 200 > 199 | 4 > 3 (3) | 0.5 > 0 | 11 > 8 | 171, 3 > 2 | 180 | 199 > 198, 31 | 0 of 8 |
| 18 | Become One | 181 | 10 (10) | 0.1 > 0 | 11 > 10 | 185 > 183, 12 > 11 | 138 | 175 > 173, 3 > 1 | - |

Summed over the 17: letterbox tails 14 > 0 s (solo Vigil), the worst walk back after a solo wipe about 270 > 150 s (each
after the 15 s of Downed and respawn; The Signal's 24 s was a re-climb of Crane Tower), far hold waves 4 > 0. A few rows
moved the other way by a second or three: the find marker's near end finishes some searches farther from the next step
(The Archive's drives, The Line's), and the mixed pair's wait grew where one side's step got shorter than the other's.
Three times the model's length of every mission is still inside its abandon timer (twice its minutes plus 5; checked).

| # | Found | Fix | Test |
|---|-------|-----|------|
| 1 | A camera beat ran for the longest lines of every side and pick (StoryPlan.sceneSeconds): a solo hero's letterbox sat empty up to 2.4 s after their last line (Safehouse's offer), 0.1-3.1 s a mission | The beat runs until the lines of the members watching are read, each by their own side and saved picks as their device times them (`present`; nobody named: as before); never under the camera's own seconds | #0 #1 |
| 2 | A hold step's waves went round its rings in list order whatever the party did: Framed's and Live's rings stand 75-260 studs apart, so waves landed at a ring already held or not reached, past every robot's sight (70-90), filling the run's robot cap | The ring still to hold nearest the party (MissionRules.holdWave); none held or nobody placed: the list's turn | #0 #2 |
| 3 | An unanswered choice card held a squad 150 s before SKIP AHEAD let a squadmate take it | `Config.Story.failsafe.stallBy.choice` 45 (MissionRules.stalled reads a kind's own wait; NATE TO TUNE) | #3 |
| 4 | A solo hero (or a wiped squad) came back at the pocket's spawn: 150-300 studs from every boss and fake, Crane Tower's Warden 180 studs up (a climb with no Flight), 10-24 s of walking after the 15 s of Downed and respawn | Each stage's checkpoint per side, where its first standing member is as the stage begins, on the floor under them (MissionRules.checkOk: not Downed, mid-trip, fallen or 30+ studs up); nobody standing: there (MissionRules.respawnAt); pass 9's beside-a-standing-member first; a task force's next leg forgets the old pocket's | #0 #4 (walker: The Signal's tower top) |
| 5 | The fake, boss or twins a camera beat holds for a later step were made at the party's size as the beat began; a member leaving during it left the step's robot at the old size (a squad of 3 down to 1 fought Radiant at 2.2x a solo's health) | rescale sizes the held actors too | #5 (walker: Framed) |
| 6 | rescale scaled the step's evil twins with the party (they are one hero's own copy at their health): a member leaving mid-twin weakened the others' twins | Twins are never party-scaled | #6 |
| 7 | A member who left during the scan beat left their held copy standing frozen through the whole twin fight | releaseMember drops the leaver's held twin | #7 (walker: The Copy) |
| 8 | A squadmate near the leader who was in a fight (or Downed, mid-trip) was dropped from the party with no word: the leader vanished on them | SquadService.partyOf keeps them, MissionService.enter leaves them out and tells them why (missionRefused combat or busy, MissionRules.leftOut) | #8 |
| 9 | The cracked fake held for its Film or Rip out step kept half its health and took every hit: a hero still swinging could kill it, and the camera beat after had nothing to look at | Untouchable while kept | #9 |
| 10 | A find or carry step's waves aimed at the run leader's goal: in a mixed pair the other side's waves came down at the leader's drop pad while the leader carried someone | That side's own member (its chooser, else its first) | #10 |
| 11 | A find step's marker always led to the list's first spot left: Hero Hall's party at the last gate was sent to the first core and back down (380 studs, a 25 s quiet walk) | The spots left are walked from the nearer end of the list (MissionRules.findNext), so pass 8's walking order holds from its own start | #0 #11 |
| 12 | A reach step ends when one member gets there: a squadmate with no Flight was left at the foot of Crane Tower for the camera beat, the hold and the Warden, all sized for the whole party (and behind on the Safehouse gauntlet) | The rest of the side comes up beside the point under the fade when more than 60 studs off or 20 under it (`Config.Story.regroup`, MissionRules.leftBehind; NATE TO TUNE) | #12 (walker: The Signal) |

Checked and fine (no change): every step kind ends (a full server waits, a switched-off robot moves the story on, an
empty layout list moves on; passes 5, 8, 9, 15, 16); stage to stage has no server gap (the next stage starts the tick
the last one ends; the kept-choice 1.5 s and the War-Frame's 3 s topple are the only waits); rewards are paid once
(finishRun is guarded, a task force pays each leg and fires Cleared once, Heroic marks once); leaving, dropping, the
leader going (passLead) and the fade-in drop (passes 5, 15, 16); a Downed member stands up for a beat, a talk or a
choice and goes home standing; robots out of reach come back (the failsafe: high, under the floor, 260 away) and the
leash never pulls a boss; the abandon timer (twice the minutes plus 5) is never near a real run; the War-Frame stands
still (speed 0), so its marker at the arena's point is right.

Not changed, for nate: a mixed pair waits 0-56 s a mission (sum) for the other side (the carries, finds and talks are
each side's own; letting a finished side help search or carry would cut most of it); Live opens with a 21 s quiet
walk from the spawn to backstage (320 studs), and the longest other quiet walks are the Syndicate's (Confession's
search 31 s, the Old Grounds' break 29, Stolen Light's fight 21, Uneasy Truce's search 23): moving story points is a
layout call; a solo hero Downed in a pocket waits the whole 10 s with nobody to revive (Give Up is there); a story run
has no late join (a squadmate who arrives after the trip in cannot follow; task forces can rejoin); `CHECK_DROP` 30 in
MissionService (how high over the floor a member may be and still set the checkpoint).

For Lane B: the Defeated screen's safehouse picker still shows in a pocket, and the pick does nothing there (the run's
checkpoint wins); a squadmate left out gets the plain "Not during a fight" or "Finish what you are doing first" (a line
naming the squad's mission would read better); the stall toast ("Stuck? Tap SKIP AHEAD") reads odd while your own
choice card is up after 45 s; the regroup fade on a reach step has no line ("Brought up to your squad").

## Thirty-seventh pass (2026-11-27)

Why: the destruction pillar ("destroy EVERYTHING, real terrain damage", with weight and impact) as a player lives it,
after the balance passes (13, 14, 22, 24, 33) moved many damage numbers. Pass 11 audited each ability's hit reaching
BuildingService; this pass is the whole loop: how long a hero of level 5, 15, 30 and 40 takes to hole a wall, drop a
storey and bring a building down, the ground, the collapse cap and its queue, falling storeys and what stands on them,
the repair drones' timing, getting round a wrecked block (holes, rubble, roofs gone, sites and pins), squads and 30
players, phones. No new feature, no save change (ProfileSchema untouched); pins (beacon hosts, side quest roofs) stay
shells. New: a small pure sim in `tests/polish_pass37_test.luau` (#0; `PASS37_REPORT=1` prints the tables) on the real
data: every path's moves through AbilityRules.effective, CastPlan and BuildingState.abilityStruct and blastRadius (pass
11 #9's reading of a cast), the real world's buildings (the median small, medium and tower box of WorldMap's 2,500+),
BuildingState.blast and Structure, CraterRules, stepHeld and stepDrones. A hero stands at a building's front and aims at
the nearest ground-storey pillar or wall still standing (it walks into its own holes), a cast every 0.4 s at most, each
move on its own cooldown (fields and lines count one blast, so they are under-counted). Studio checks 3300-3313.

The buildings (median by size): small 32 x 21 x 12 (11 pieces), medium 42 x 46 x 44 (80), tower 49 x 49 x 288 (240).

Casts of one kind alone to the collapse (median over the 28 paths, range), unchanged by this pass:

| Kind | Hole a wall (medium) | Small down | Medium down | Tower down | Crater radius |
|---|---|---|---|---|---|
| Basic | 2 | 16 | 24 | 28 | none (a scorch or dent) |
| Skill (the path's median) | 1 | 8 (4-8) | 12 (10-12) | 14 (7-14) | 3.3 |
| Charged skill (full) | 1 | 4 (3-8) | 10 (6-12) | 11 (4-14) | 4.8 |
| Super | 1 | 1 (1-2) | 2 (2-4) | 2 (1-5) | 14 |

Seconds with the whole kit (the basic, the skill slots the level opens, the super from 20; ranks 1, 2, 3, 5 and the
super's 1, 2, 3), median over the paths, unchanged by this pass:

| Level | Hole | Medium's storey | Small down | Medium down | Tower down |
|---|---|---|---|---|---|
| 5 | 0 (first cast) | 9 (8-9) | 4 (3-5) | 9 (8-9) | 10 (8-11) |
| 15 | 0 | 8 (7-9) | 4 (3-5) | 8 (7-9) | 9 (7-11) |
| 30 | 0 | 2 (1-7) | 0 (the super) | 2 (1-7) | 0 (0-8) |
| 40 | 0 | 2 (1-7) | 0 | 2 (1-7) | 0 (0-8) |

A spree on the real city (heroes on paths in turn, each bringing down the nearest building still standing, 40 studs a
second between them, 3 minutes, then the drones), before > after:

| Spree | Collapses | Held by the cap | Held wait, median (longest) | Most held at once | Wrecked at the end | All mended after |
|---|---|---|---|---|---|---|
| 1 hero, level 15, Downtown (209 buildings) | 15 | 0 | - | 0 | 16 | 257 > 257 s |
| 5 heroes, level 15, Downtown | 76 | 42 > 0 | 2.7 (5.2) > 0 s | 2 > 0 | 80 | 611 > 320 s |
| 10 heroes, level 30, Downtown | 139 | 122 > 3 | 79 (110) > 1.1 (1.8) s | 53 > 1 | 143 | 1,022 > 422 s |
| 10 heroes, level 30, Old Town (227) | 227 | 201 > 179 | 200 (301) > 30 (63) s | 145 > 50 | 227 | 1,581 > 561 s |

| # | Found | Fix | Test |
|---|-------|-----|------|
| 1 | A repair drone put a building's whole solid body back with a hero standing in it (in its rubble, or exploring a Damaged building's holes): on their device they were shut inside a building (BuildingService.setWrecked restores every part's collision) | A building with a hero in its box under its roof (`Destruction.repair.clear` pad 1.5, above 2; BuildingState.inBox) is passed over, and a job on it ends unmended; the drone takes it once they are out (BuildingState.stepDrones `inside`, BuildingService heroInside) | #1 |
| 2 | A storey giving way or a collapse left every ground robot over it at its old height until it next walked: a Turret, a nest's Sniper or a guard on the roof hung in the air over the rubble for good (BuildingService.Collapsed fired to nobody) | `BuildingService.Fell` (a collapse or a fallen storey) drops them: each robot over the footprint more than a stud above the new floor falls to it (a fall launch: it lands, is knocked down a beat, the landing marks the ground); one held, untouchable or never knocked is set down (EnemySim.floorGone, EnemyService.floorGone) | #2 |
| 3 | The collapse cap (3 started in 6 s) was the whole server's: in a spree a building whose ground storey was gone stood on nothing for a median 79 s (Downtown, 10 heroes) to 200 s (Old Town), up to 145 at once, and one fight in the Docks held up every collapse in Old Town | The 3 are within `collapseNear` (250) studs of the building, at most `collapseServer` (8) in 6 s on the server (BuildingState.capFull; a config without collapseNear keeps the old rule). Each device still caps its own falling pieces, dust and debris (Config.Presets). NATE TO TUNE | #3 #0 |
| 4 | A building the cap held up took no hits while it waited, so after 180 quiet seconds a drone could mend it: the collapse the hero earned never came | Never repairable while held (BuildingState.repairable) | #4 |
| 5 | 3 drones a district (8 in the outskirts), 20 s a building: a 3-minute spree by 10 heroes left Downtown in rubble for 17 minutes and Old Town for 26 | One more crew for every 8 wrecked buildings in a district, at most 9 more (`Destruction.repair.surge`; the extra drones exist from the start and work only while it is that wrecked). The quiet wait is unchanged, so a wreck stands 3 to 4 minutes; one hero's few wrecks are mended exactly as before (257 s). NATE TO TUNE | #5 #0 |
| 6 | Incident, contract, event and side quest sites on a building (a tower rescue's balconies, a billboard, a roof chase's hops, a sniper nest, the Rooftop Courier's drops) were picked from the world's boxes whatever state the building was in: people and robots stood in the air over rubble, a roof chase hopped to a roof that was gone | IncidentSpots picks only buildings standing whole (`IncidentSpots.standing`, set by BuildingService.init from its book; nil off the server), the roof chase's hops too | #6 |
| 7 | (same) a live site's building could be brought down under it mid-run | IncidentService holds the buildings a live incident stands on or at whole while it runs (IncidentSpots.holds: a nest's or a tower's building, the billboard's, every roof of a chase; BuildingService.pin, as the side quests' roofs): a shell, so its walls still break; let go in finish | #6 |

Checked and fine (no change): two basics hole a wall and basics never dig (a scorch or a dent, pass 11's light hits);
every skill digs a real hole (radius 3.3, charged 4.8) and a super a 14-stud one; a pinned building and a held site stay
shells under every kind; falling storeys and loose pieces hurt nobody (heroes, citizens and robots alike: no unfair
deaths, the cartoon rule), and the citizens near run from the 30% warning and the collapse (Danger, as before);
a collapsed building's rubble and real holes are walkable for robots (pass 27's slopes); the diff and snapshot budgets
(Destruction.load) and pass 11's caps per area are unchanged; drones' searches still walk only wrecked buildings; a
device draws a drone only near its camera (preset streamRadius), so the surge's extra crews cost a phone only where
they work; squads and 30 heroes share the same caps (the impact notices per 64-stud area, the cap now per place).

NATE TO TUNE, not changed: destruction does not grow from level 20 to 40 (structure damage reads a move's slot and
coefficient: a rank adds 10%, levels and gear add nothing), and from level 5 the kit brings a 288-stud tower down in
about 10 s and one super does it from level 20: only the ground storey's 20 to 24 weight counts, so a tower falls as
fast as a 44-stud block (`Destruction.hp`'s tower 14,000 is read only by the old HP path). A sturdier tower (its ground
storey's pieces costing more for each storey they carry) would give the skyline weight; 10 level-30 heroes still level
all of Old Town's small houses in 3 minutes, and there the cap still queues (about 30 s).

Left as found: a robot standing in a wreck's footprint when a drone mends it is put on the roof by its height (it
walks off and drops); the Rooftop Courier's drops are picked on standing roofs but not held whole while the contract
runs; knocked-out pieces collide with the hero on their own device (they fly in from the hit, and a collapse's spill
can bump a hero at its foot).

For Lane B: a side quest's roof chase (SideQuestService's "roof" spot) now picks only standing roofs through
IncidentSpots.standing, with no change to its file; a hero standing in a wreck gets no word that the drones wait for
them ("Repair crew waiting: step out" would read better); a one-super collapse warns the citizens at its foot in the same
moment it falls (the 30% warning and the collapse come together), so they run as it comes down.

## Thirty-eighth pass (2026-11-27)

Why: the Downed, revive and respawn loop end to end, everywhere a hero goes down (the open city, incidents, events,
contracts, world and story bosses, mission pockets, underwater, PvP and the Crater, the HQ): DeathService, HeroService's
health and grace, SafehouseService's respawns, Travel's respawn rule and the squad's help. Pass 36 left a solo hero in a
pocket waiting the whole 10 s for a revive nobody could give. No new feature, no save change (ProfileSchema untouched).
New: a small pure sim of the time out of the action in `tests/polish_pass38_test.luau` (#0; `DEATH_REPORT=1` prints
the tables): Downed, the respawn wait and the walk back to the fight on the real map (WorldMap seed 202647: the
safehouse pads and Travel.respawnAt, 240 incident streets from IncidentSpots at 60-300 studs from heroes all over the
map, every world boss arena, the Crater's border) at a run of 20 (a swim of 24 to the Leviathan), every safehouse
visited; and per level how long a revived hero stands under the pack that downed it (3 Crane Troopers' bursts on 35%
of Formulas.health) and the revive farm's Renown a minute. Studio checks 3350-3364.

Seconds out of the action, before > after (Downed, the respawn wait, the walk back, total):

| Situation | Downed | Respawn | Back | Total |
|---|---|---|---|---|
| City incident, solo, waits it out | 10 > 4 | 5 | 14 | 29 > 23 |
| City incident, solo, Give Up | 2 | 0 | 14 | 16 |
| City, a squadmate 2 s away revives | 5 | 0 | 0 | 5 |
| City, a revive started at 8.5 s | 10 > 11.5 (stands up) | 5 > 0 | 14 > 0 | 29 > 12 |
| Incident, solo, the farthest street | 10 > 4 | 5 | 58 | 73 > 67 |
| Mission pocket, solo (a story boss) | 10 > 4 | 5 > 0 | 0 (pass 36's checkpoint) | 15 > 4 |
| Mission pocket, the squad wiped | 10 > 4 | 5 > 0 | 0 | 15 > 4 |
| World boss, solo (median arena) | 10 > 4 | 5 | 12 | 27 > 21 |
| World boss, solo (the Leviathan, a swim) | 10 > 4 | 5 | 87 | 102 > 96 |
| PvP defeat in the Crater (no Downed) | 0 | 5 | 64 | 69 |

The walk back by boss: Swarm Queen 6 s, Rustjaw 8, Storm Colossus 8, Doctor Drizzle 12, the Quarry Titan and the Lumen
Maw 22, the Leviathan 87 (a swim from the coast's safehouse; fast travel or Flight cut every row). For 10% of the
incident streets the respawn pad stands within 90 studs (a robot's sight) of the fight that downed the hero (fix 6).
The HQ never downs a hero (the boss sim's slams stop at 1 health): 0.

Per level (a revived hero standing under 3 Crane Troopers, the grace counted; the revive farm: two friends trading a
Down and a revive by that pack; one incident's Renown for scale):

| Level | Stands after a revive | Revive farm, Renown a minute | One incident's Renown |
|---|---|---|---|
| 10 | 6.7 s | 248 > 6.7 | 16 |
| 20 | 6.0 s | 268 > 6.7 | 23 |
| 30 | 5.7 s | 277 > 6.7 | 30 |
| 40 | 5.5 s | 283 > 6.7 | 37 |

| 1 | With nobody who could revive them anywhere near (solo in the city, a pocket, a wiped squad) a Downed hero waited the whole 10 s, then the 5 s respawn | Nobody near: a player hero standing, not travelling, within `Config.Pvp.downed.helpRange` 150 who may support them (same phase, PvP's support rule): the count runs out `soloTime` 4 s after the last such helper was near (from the Down when none ever was); one coming back gives the full count back (PvpRules.downEnds; NATE TO TUNE) | #0 #1 |
| 2 | A revive started in the last 3 s of the count was lost to the clock: the hero was defeated with an ally kneeling over them (29 s out instead of 12) | A revive in progress holds the count until it finishes | #0 #2 |
| 3 | In a mission pocket (or the opening) the defeated hero waited 5 s on the Defeated screen for a safehouse pick that did nothing there, and the pick said it was set | Where the scene has its own respawn (SafehouseService.ownRespawn: the pocket's checkpoint or a standing squadmate, the opening's beat) the defeat respawns at once, as Give Up (PvpRules.respawnWait); no safehouse list is sent there and the pick is refused (the screen is Lane B's) | #0 #3 |
| 4 | The revive's 40 Renown pop had no limit: two friends by a robot pack traded a Down and a revive every 8-9 s for 248-283 Renown a minute, 7 to 15 times an incident's pay | At most 2 paid revives of one hero every 10 min and 10 an hour per helper (`Config.Pvp.downed.renownCap`, PvpRules.reviveRenown; NATE TO TUNE); the revive itself, its boss support and its badge count are never capped | #0 #4 |
| 5 | The revive grace (robot and boss hits miss for 2.5 s) ran on while the revived hero attacked: 2.5 s of swinging at a boss nothing could touch | Ended by the hero's first cast or throw, as PvP's spawn protection ends by attacking (PvpRules.graceOn, HeroService.reviveSafe) | #5 |
| 6 | A new body had no moment against robots: for 1 in 10 incident streets the respawn pad stands within the robots' sight of the fight that downed the hero, and they shot it as it stood | `Config.Pvp.downed.respawnGrace` 3 s from where the respawn lands it (robot and boss hits miss, ended by a cast or throw; NATE TO TUNE). PvP keeps its own 5 s spawn protection | #0 #6 |
| 7 | Downed while carrying an incident's citizen or a Sunken Line commuter let them go at once: back where they were found, the whole carry lost to a 3 s revive | A Downed carrier keeps hold (PvpRules.holdsCarry); let go at the defeat, delivered only standing (SiteKit, UnderwaterService) | #7 |
| 8 | Leaving the game while Downed by robots (or defeated by them, waiting to respawn) within 15 s of a PvP hit paid that player a PvP win and cost the leaver Credits, though a Reset there counts as Give Up | Leaving follows the Reset rule (PvpRules.resetOutcome): only a standing hero's leave is that PvP defeat | #8 |

Checked and kept: Downed heroes are never robot, boss or PvP marks and take no hits (alive is false); Downed mid-cast,
mid-wind-up, in a form, on a ride or with a held beam stops them (CombatService.heroDown); Downed in flight drops to a
crawl (the Downed attribute), Downed in a hole or off the map is set down still Downed (pass 16's fall pass), Downed
underwater crawls on (no air meter, no drowning); a mission camera beat stands a Downed member up (standUp) and the
opening's floor never downs its hero; mid-takedown ends the takedown; the revive's reach (start 8 + 2, keep 8 + 3
studs, the client shows REVIVE at 8), a hit on the helper does not break it, a cast or moving off does; Mystics revive
in 1.5 s; Dawnburst's area revive goes through the same revive (cap and grace included); PvP has no Downed (nobody is
finished or camped), the 5 s respawn and the 5 s protection held in the safehouse ring (pass 24), the 10 s safehouse
hold for attackers, the Crater's nearest safehouse 64 s away (no camping its exit); death penalties: a PvE defeat costs
nothing at any level, a PvP defeat 5% of on-hand Credits above 500 (at most 300, at most 3 an hour), gear never; a Reset
while Downed is Give Up, a Reset mid PvP fight is that defeat; rejoin after leaving Downed is a fresh body at the last
chosen safehouse.

Not changed, for nate: the Defeated screen's 5 s in the city (it is the safehouse pick's time: 9 s solo now, Give Up 2);
the walk back to a world boss after a respawn (the Leviathan's 87 s swim; a safehouse or beacon nearer the Trench is a
layout call); a Downed hero can still Give Up while an ally is mid-revive (their choice); the revive is not broken by
hits on the helper (fairer under a boss, a choice).

For Lane B: the Defeated and Downed screens still show the respawn picker in a pocket (the server now sends an empty
list there, so only NEAREST shows, and the pick is refused): hide `pickRow` when the list is empty; the helper's REVIVE
fill keeps filling when the server breaks the hold (a cast, moving off): clear `reviving` when the player's own
Reviving attribute goes; the "revived" toast reads "+0 Renown" past the cap (send renown 0: leave the Renown part off);
the Downed count jumps from 10 to 4 when the last helper walks away (a line such as "No one near to help" would read
better than the jump alone).

For Lane C: the GIVE UP button sits beside HELP in the Downed stack; with the solo count at 4 s a phone player has less
time to find it, so check it stays in the thumb's reach on small phones (Studio 3364).

## Thirty-ninth pass (2026-11-27)

Why: gear and loot minute to minute, as a player lives it from level 1 to 50 (GearMath, LootTable, Inventory,
GearService, Config.Gear and Config.Loot, the boss, incident, contract, event and story drops): how often a drop comes
and whether it is worth wearing, the numbers a player compares, pity and level gates, the first of each rarity, the
stash when full, salvage and Dust, upgrades and retunes against income, sets and perks, the best gear in PvP, drops in
squads, after a Downed or a leave, and server trust. Passes 2, 7 and 30 set the pity, the full stash and the endgame
hunt. No new feature, no save change (ProfileSchema untouched). New: a small pure sim of a hero's loot timeline in
`tests/polish_pass39_test.luau` (#0; `LOOT_REPORT=1` prints the tables): the spec's play model (Config.Economy.sim.per30:
6 incidents, 1.5 contracts, 0.6 world bosses a half hour, plus 1.2 random events, a model) at the level the pacing
sim's full model puts the hero at that hour, the story missions' first clears as they open, every drop on the live
rules (LootTable.roll, the boss tiers through BossMath.reward, the Legendary and Mythic rolls, GearMath.roll at
GearMath.dropLevel's item level); the hero wears what GearMath.better says beats its slot, salvages the rest and puts
its Dust into the cheapest next upgrade of what it wears; 120 heroes, medians. Beside it (#3) the drops a minute of
each activity on the real rules (tests/openworld_sim.luau's walk: the minutes an incident, a contract and an event
take). Studio checks 3400-3414.

The loot timeline, before > after (drops a minute in the window up to that time; the share of them worth wearing):

| At | Level | Drops a minute | Worth wearing | Upgrades taken | Dust earned | Dust on hand | Gear score |
|---|---|---|---|---|---|---|---|
| 30 min | 10 | 0.20 > 0.20 | 86% > 86% | 1 > 1 | 19 > 19 | 6 > 6 | 25 > 22 |
| 3 h | 14 | 0.17 > 0.13 | 57% > 65% | 21 > 17 | 484 > 364 | 23 > 23 | 181 > 175 |
| 10 h | 27 | 0.18 > 0.14 | 33% > 39% | 77 > 67 | 2,852 > 2,297 | 50 > 42 | 401 > 396 |

First of each rarity (median, unchanged): Rare 15 minutes (a random event's roll, else the Safehouse mission's fixed
Rare at level 3), Epic 2.3 hours (the Act 1 finale Live's fixed Epic at level 8; the Epic gate is 20 for random drops),
Legendary 24.5 hours (level 30 at 14.0 h, then about 10 hours of boss rolls with the shared pity), Mythic past 60 hours
(level 40 at 37 h; pass 30's hunt: about 25 hours a Mythic). The 150 stash never fills in 10 hours (84 to 108 drops in
all). Early almost every drop is an upgrade (86%); by 10 hours 1 in 3 or so, the rest Dust into upgrades of the 7 worn
pieces. The best gear's PvP edge at the cap (7 Mythic +10 against a fresh Rare set, compression, minorScale on crits
and cooldowns): 1.17x, inside pass 24's level-gap band.

Drops a minute of an activity's own play on the real rules (#3), before > after:

| Level | Incident | Contract | Event |
|---|---|---|---|
| 5 | 0.88 | 1.73 > 0.87 | 0.85 |
| 20 | 0.37 | 1.81 > 0.45 | 0.83 |
| 40 | 0.37 | 1.82 > 0.46 | 0.84 |

Events stay the richest minute but come only every 4 to 6 minutes (the scheduler), so they cannot be farmed.

| # | Found | Fix | Test |
|---|-------|-----|------|
| 1 | Magnet Palm ("Citizen rescue range doubled; rescue speed +25%"), one of the 9 Legendary and Mythic perks, did nothing: no code read it | The rescue prompt's reach x2 (the server's check, SiteKit) and its hold 25% quicker, each device setting its own prompts from the tagged base (GadgetClient; GearMath.rescueReach) | #1 |
| 2 | Steady Beam ("Channeled powers cannot be interrupted") did nothing either: 2 perks in 9 were dead | A stun, knockup or float never ends a channel or a held beam against robots and bosses; in PvP (the perk's "half") it cuts half of what was left (GearMath.steadyKeep, HeroService.cc and steady, CombatService's channel and sweep steps); Downed, blocking, carrying and travel still end it | #2 |
| 3 | Every Radiant contract dropped a piece: 1.8 pieces a minute of contracts, about 5 times an incident run (0.37) and twice an event's; the one gear farm, the stash full in under 1.5 hours of contracts | `Config.Loot.sources.contract.chance` 0.25, rookie 0.5 below level 10 (NATE TO TUNE): 0.45 a minute (0.87 below 10); the Loot Info row shows it | #0 #3 |
| 4 | A contract's helpers were paid an incident clear's Credits and Renown but no gear roll for the whole contract (an incident's helpers each roll their own) | The incident's gear roll with that pay, inside the same hourly helper ledger (6 an hour) | #4 |
| 5 | 6% of drops come out as the gadget slot at any tier, but a gadget is the same tool at every tier (no stats, set or perk): an Epic or Legendary gadget was a Common's worth, so about 1 boss Legendary in 17 (some 10 hours of bosses each) was lost | `Config.Loot.gadgetTop` "Rare" (GearMath.gadgetOk) in GearService.grant and grantLegendary; story gadgets are given by name as before | #5 |
| 6 | A higher-tier gadget of another kind was marked BETTER (loot toast and stash list) over the worn one, though its tier changes nothing (the piece card already left gadgets out) | GearMath.better: a gadget is BETTER only into an empty slot | #6 |
| 7 | A full stash compared tiers only: a level 45 Rare drop became Dust while a level 10 Rare sat in it; a new Mythic could take an upgraded Legendary before an untouched piece | Inventory.weakest by GearMath.keepWorth (budget, then tier), a drop takes the place when worth more (Inventory.earnsPlace) or is a gadget of a new kind; the last gadget of a kind is never taken; a Mythic takes an un-worked piece first | #7 |

Older tests changed on purpose: tests/run.luau's M3 inventory test fills the full stash's "salvaged" case with an item
level 1 Common (a level 30 Common is now worth a place, #7); tests/polish_pass7_test.luau #3 expects no gadget BETTER
over a worn gadget (#6); tests/polish_pass24_test.luau's knockup line passes `true` for PvP (#2).

Checked and kept: pity (the Epic's 5 bosses waits below 20, the Legendary's 15 rolls shared by every tier from 30,
the Mythic's 40 from 40), the level gates (a tier above the gate drops one lower; story, Heroic and task force rewards
named outright skip it), item levels (GearMath.dropLevel keeps every drop wearable: hero level + 3 at most), boss
Legendaries and Mythics at the hero's own level; GearMath.better and the piece card on the budget with upgrades;
salvage (tier Dust x (1 + ilvl / 40) plus half the upgrade Dust back), upgrade costs (a +10 Common about 1,700 Dust, a
Legendary about 3,000: a long sink, the sim spends all it earns on cheap steps); the Epic sets' 2- and 4-piece bonuses
(all five read: Chain Lightning's targets, Frost Nova's ally shield, Ground Slam's shockwave, Portal Gate's heal,
Parry Stance's riposte heal) and the other 7 perks (each read once, a Legendary and a Mythic with one perk do not
stack); the best gear in PvP (1.17x above); squads (incidents, events, bosses and missions roll each hero's own drop:
nothing to steal; a Downed hero is paid like a standing one; a player who leaves before the finish gets nothing, as
with pay); duplicates (piece ids from the save's counter, one Inventory.add per roll, every gear request under the
profile's lock); server trust (every Gear remote's schema checks integers and ranges, the salvage list is an array of
at most 20; Inventory checks ownership, the slot, the level, another hero's worn piece, worn and invested pieces for
salvage; a gear swap keeps the health share, no heal).

NATE TO TUNE: the contract's 25% (and 50% below 10); a retune is a flat 800 Credits x tier at every level, about 85
minutes of the play model's incident-rate pay at level 10, 59 at 20, 37 at 40 (a level 10 piece is usually replaced
inside an hour, so an early retune rarely pays back); Config.Gear.gadgetChance 6% now lands on Common to Rare drops
only (gadgets a little rarer at 20+, where most drops are Rare or better); 22 of the 28 paths still have no Epic set
(pass 30's note).

Left for nate: a meteor shower's shards are each a roll for whoever touches it first (pass 21's call), so the fastest
hero in a squad takes most of that event's gear; Rage is the strongest damage perk (+25% at full, half in PvP) and
Magnet Palm the weakest (rescues only), a content call; the BETTER mark and the piece card compare the budget only, so
a first Legendary with a perk under a worn upgraded Epic's budget reads as worse.

For Lane B: the piece card's comparison is "BETTER: +N budget": the stats a player knows (+Might, +Vitality and the
rest, each worn piece against the new one) would read better than a budget number; the loot toast could say why a
drop became Dust on a full stash ("Stash full: salvaged for N Dust") and name the piece a "replaced" drop gave up; the
Loot Info's contract row now has a chance, so its layout should fit a longer line; a Steady Beam channel now runs on
through a stun on every screen: check the stunned pose and the beam drawing together (3403).

For Lane C: a doubled Rescue prompt reach (24 studs) on a phone may overlap the robots' tap targets in a tight
incident; check the prompt's hold on touch (3414).

## Forty-first pass (2026-11-27)

Why: Awakening, forms, team-up combos and supers re-checked as one loop after the balance and feel passes that came
after pass 17 (22 and 23 the robot curve, 24 PvP compression and the 40% hit cap, 27 robot toughness, 33 boss damage
and telegraphs, 37 destruction, 38 Downed, 39 gear perks): how often the meter fills and whether an Awakening is still
a treat, what a super does now, forms against their cost, combos in a squad, the meter on Downed, respawn, pockets and
travel, the meter farms, supers in safe zones and cutscenes, and phones. No new feature, no save change (ProfileSchema
untouched). New: a small pure sim in `tests/polish_pass41_test.luau` (#0; `AWAKEN_REPORT=1` prints the tables): every
path's best loadout from `tests/balance_sim.luau` with no Awakening (its casts a second and the targets each cast
reaches), the real meter rules (Awakening.gain's first target in full and the rest at half, +6 a kill, +0.5 a 1% of
health lost), and four kinds of play at levels 5, 15, 30 and 40: a street squad of 6 (Burglar, Spark, Sneak and Brute
Bots at the level, 80% uptime, a model: half the robots on the hero, one downs a hero in about a minute), the incident
loop (`tests/openworld_sim.luau`'s 30 minutes: each template's robots, objects and fight seconds), a world boss with 6
heroes (BossMath's health, a big hit of 22% of health every 15 s, a model) and a PvP duel (`tests/pvp_sim.luau`'s
opener time x2, a model). Medians of the 28 paths. Studio checks 4000-4014.

The meter (unchanged numbers; the spec's 2026-11-16 gains, "tune"):

| Level | A street squad of 6 | Seconds of fighting a meter takes | Incident play between Awakenings | Boss fight (6 heroes) | Awakenings a boss fight | A 24-30 s duel |
|---|---|---|---|---|---|---|
| 5 | 8.3 s, 114 meter | 7 | 1.5 min (1.9 incidents) | 85 s, a meter in 22 s | 2.3 | both end full |
| 15 | 7.1 s, 113 | 7 | 1.2 min (1.6) | 87 s, 21 s | 2.4 | both full |
| 30 | 7.1 s, 127 | 6 | 1.2 min (1.5) | 95 s, 17 s | 3.0 | both full |
| 40 | 6.9 s, 162 | 4 | 0.9 min (1.1) | 96 s, 12 s | 3.5 | both full |

So an Awakening is a regular thing, not a rare treat: one street squad (6 kills are 36 of the 100, an area skill on 6
robots 14 a cast) more than fills it, an incident or so a meter, 40-55% of a boss fight Awakened, and both duelists
end every duel with a full meter (the loser's health lost alone is 50). It grows with level (more casts a second from
Focus, slots and ranks). Supers come every 81 s at 30, 61 s at 40 (unlocked at 20), half that when cast Awakened, so
about 2 a boss fight. This is the spec's number set; NATE TO TUNE below (a preview of a bigger meter is in the table).

Supers (median of the 28, plain > Awakened):

| Level | Cooldown | A solo world boss | Six heroes' boss | A street robot (the share of its health a super's hit on it takes) | PvP on a typical flagged hero: plain, Awakened before > after (#3) |
|---|---|---|---|---|---|
| 30 | 81 s | 4.3% > 6.7% | 0.8% > 1.2% | 562%, the squad of 6 cleared | 19% (most 41%); 27% (most 58%) > 24% (most 52%) |
| 40 | 61 s | 3.9% > 6.1% | 0.7% > 1.1% | 533%, cleared | 18% (most 38%); 25% (most 54%) > 22% (most 48%) |

No super one-shots a flagged hero, Awakened or not (each hit capped at 40%; the most a whole super takes is 52%). Two
squadmates' Awakened supers and their combo blast on one flagged player take about half of its health (48-52%). A
super clears any street squad 5 times over but is 4% of a solo boss (about 3 to 4 s of the hero's own damage).

Forms at level 30 (seconds on / cooldown with typical Focus): the super forms Mech Suit 12/81 (15%), Siege Mode, Titan
Form and Apex Rampage 10/81 (12%), the Chimera 8/81 (10%), twice that when cast Awakened; the skill forms Grow 15/27
(55%), Shrink 25/27 (91%), Wild Wings 7/13 (54%), Prowler Shift 12/11 and Ramhorn Charge 10/10 (always on: Morph's
forms are the path's way to play). The Awakening's power-up form is a look only.

Combos a 10 minutes in a boss fight (each super on its cooldown, fired 0 to 4 s after it is ready / held up to 10 s for
a partner's): a squad of 2 at 30: 0.0 / 9.3, at 40: 0.0 / 11.3; a squad of 4 at 30: 7.2 / 18.7, at 40: 10.7 / 23.2. Two
friends who just play never see a combo (their cooldowns keep the same gap); four do, often. A family combo's blast
(coeff 1.6-2.4 at the skill multiplier on robots) is about two thirds of a super, on top of the two supers; its pay is
the x1.25 street-work window and the capped Renown bonus (pass 18).

| # | Found | Fix | Test |
|---|-------|-----|------|
| 1 | Every hit filled the meter, so the HQ dummies (that never fall), the Hall and Studio dummies, the HQ boss sim and Mirror Double copies did too: 17 s of M1 and skills at an HQ dummy a meter, 111 Awakenings an hour, the Awaken 100 badge ("Always Awake") in 54 minutes of mashing | The meter's hits and kills count only within `Abilities.awakening.fightWindow` (1.5 s) of a hit on a real foe: a robot, a boss's body, weak point or objective (`fight`), a site's object (SiteKit's targets now `objective`: the tram, a relay) or a flagged player (CombatService.fightCand and fightMeter, Awakening.fighting). The hurt gain and the perfect block's +10 are unchanged | #1 |
| 2 | A combo paid with no foe anywhere: two friends trading supers in a safehouse or at the HQ made the hourly cap's 6 paid combos in 8 minutes (138 Renown an hour at 30, and the x1.25 window) | The combo's window and Renown bonus need a real foe within `combos.foeReach` (120 studs, High Noon's reach) of where the supers were cast (Awakening.foeNear); the blast and its look still play | #2 |
| 3 | Awakening is halved in PvP (pvpDamage 0.10 against 0.20), but an Awakened super's own +30% (superCoeff) went through in full: x1.43 on a player | On a player (and a Mirror Double copy) an Awakened super's hit is x Awakening.pvpSuper (1.15 / 1.30), so its boost is PvP's half too: x1.27; a field super's ticks keep the mark (CastPlan.tickEff). Median Awakened super 27% > 24% of a flagged hero at 30, the most 58% > 52% | #3 |
| 4 | A skill's form replaced a running super's form: Grow or Shrink in a Titan Form, Wild Wings, Prowler Shift or Ramhorn Charge in the Chimera ended the super's body at once (the Chimera's 8 s kept 2.8 s on average with Morph's form skills on their cooldowns, the Titan Form's 10 s 6.9 s) | ShiftRules.keepsForm: while a super's form runs, a skill's form leaves it on (the skill's hit, leap, charge and buffs still happen; the shift counts for Adapt) | #4 |

Older tests changed on purpose: none (`tests/pvp_sim.luau`'s PvP view now carries the Awakened super's PvP share,
pass 24's tables only read it lower).

Checked and kept: the meter on Downed (pass 17: the Awakening ends, the meter stays spent; nothing fills while Downed),
a respawn (the meter's charge is kept, the form comes back on the new body), a slot switch (empties it), leaving a
mission pocket or the HQ (kept; a server move ends channels, never the Awakening), a fast-travel flight (no Awaken on
it; one already running loses up to its 3 s), the creator (no Awaken); allies (no hit on a squadmate or an unflagged
hero lands, so nothing fills; heals fill nothing, as before); PvP friends (a real duel fills both meters like any
fight; pass 24's pay caps stop that farm's pay); supers in safe zones (they hit nothing there and cost their
cooldown; PvP's safehouse hold is pass 24's); supers and Awaken under a mission camera beat (refused on the device,
passes 15 to 17); the Awakened super's wider ring (pass 17); combos only between allies in one phase (17, 18); a combo
blast on a flagged player counts as a super and its hit is capped like any; super cooldowns and the Awakened halving.

NATE TO TUNE: (a) how often Awakening comes. The gains are the spec's (2026-11-16, "tune"); against today's robots one
squad fills it and a boss fight is 40-55% Awakened. A bigger meter with the same gains, from the sim (incident play
between Awakenings / Awakenings a 6-hero boss fight / street squads a meter, at 15 and 40): max 100 today 1.2 and 0.9
min / 2.4 and 3.5 / 0.9 and 0.6; max 200: 2.2 and 1.6 min / 1.5 and 2.4 / 1.8 and 1.3; max 250: 2.7 and 2.0 min / 1.3
and 2.1 / 2.3 and 1.6; max 300: 3.2 and 2.3 min / 1.1 and 1.8 / 2.7 and 1.9. Claude's pick would be 250 (about one an
incident run of 2 to 3 and one or two a boss fight); it moves the balance sim's Awakening uptime (every boss and robot
curve was fitted with today's), so it wants a full-suite run and a playtest. (b) A super is 4% of a solo world boss
and under 1% of a six-hero one, while it clears a street squad five times over (Combat.powerDamage.super 1.6 against
skills' 2.4). (c) The combo window (3 s): two friends who just play make none; a 5 s window gives a squad of 4 12-15 a
10 minutes (7-11 now) and a pair still about none, so it is coordination either way. (d) `combos.foeReach` 120.

For Lane B: (a) with the meter as it is, AWAKEN pulses through most of every fight (Hud's pulse while full); (b) a
combo with no foe near now pays nothing and shows no "COMBO +25%" chip (its blast still draws): check it reads right
(4004); (c) a Prowler Shift or Ramhorn Charge cast in the Chimera keeps the Chimera's body (the server leaves the Form
attribute): check MorphFx and CombatFx draw no Prowler or Ramhorn shell over it (4008); (d) the "COMBO!" hint still
shows where a combo will pay nothing (a safehouse, the HQ).

For Lane C: none in their areas (the super button and the combo ring are as pass 18 left them; the 3 s window on a
phone is NATE TO TUNE (c) above).

For the HQ lane (polish pass 40's area, not changed here): the HQ boss sim's slam takes 10% of health and never downs
(HqService), and the hurt gain still counts it: standing in its slams fills a meter in about 2 minutes (a slow
Awaken badge farm, about 27 an hour AFK).

## Forty-second pass (2026-11-27)

Why: playing as a squad (2 to 4 friends, mixed levels: a level 8 with a level 35) across every system, minute to
minute: SquadRules and SquadService (invite, join, kick, leave, the ally check, the share, pings and positions), the
level rules a mixed squad meets (ZoneLevel's floors, Formulas' robot curve and pass 9's gap rule, SidekickRules in
pockets, the boss's median), pay and loot (IncidentService.share, the contract helper share and its hourly cap,
Progress.rookie, the friend boost), incidents, contracts, events, world bosses and missions with a squad, revives, the
PvP flag and allies, pings and markers. No new feature, no save change (ProfileSchema untouched). New: a small pure
sim in `tests/polish_pass42_test.luau` (#0; `SQUAD_REPORT=1` prints the tables): (a) one street robot (Burglar, Brute,
Crane Trooper and Sneak Bot, pass 27's 30 s EnemySim walk on Formulas.enemyDamage's line, the median of the four) on a
typical low friend (balance_sim's health and damage a second) at the high friend's incident, an event, a story pocket
(SidekickRules' raise with the friend's own slots and ranks) and its own level; the high friend at the low one's
incident; the Renown a clear pays; (b) Credits and Renown a hero a minute for a squad of 1 to 4 on incidents and on
contracts taken in turn, from tests/openworld_sim.luau's hour (its pace a model: real play about half as quick);
(c) how far a moving incident's clear can be from its spawn. Studio checks 4050-4062.

The low friend (seconds, before > after; Renown a clear at the high friend's incident / at its own):

| Pair | A robot downs the low friend at the high one's incident (its own level; an event; a Heroic) | The low friend beats one (own) | Story pocket, raised: downed in, beats one (party x1.6) | The high friend beats one of the low one's (its own) | Renown a clear |
|---|---|---|---|---|---|
| 5 with 20 | 23 > 42 s (59; 42; 31) | 1.2 > 0.7 s (0.6) | 48 s, 0.6 s | 0.14 s (0.29) | 23 / 14 |
| 8 with 35 | 18 > 41 s (54; 41; 32) | 1.7 > 0.6 s (0.5) | 51 s, 0.6 s | 0.08 s (0.27) | 33 / 14 |
| 15 with 40 | 23 > 43 s (52; 43; 36) | 1.3 > 0.4 s (0.3) | 50 s, 0.7 s | 0.06 s (0.26) | 37 / 19 |

Nobody is one-shot: before, a level 35 Brute Bot's hit was 22% of a level 8's health (9% after). A level 3 with a level
35 squadmate: 109 > 33 Renown a clear (its own clear 36), a level a clear before.

A squad's pay a hero a minute (incidents / contracts an hour at the model's pace; contracts taken in turn, before >
after; with no cap at all):

| Level, squad | Incidents / contracts | Incidents | Contracts in turn | No cap |
|---|---|---|---|---|
| 8, 1 | 104 / 74 | 78 Cr, 24 R | 135 Cr, 44 R | 44 R |
| 8, 2 | 129 / 80 | 97 Cr, 30 R | 77 > 102 Cr, 25 > 33 R | 33 R |
| 8, 4 | 139 / 87 | 104 Cr, 32 R | 44 > 70 Cr, 15 > 22 R | 28 R |
| 20, 1 | 109 / 76 | 127 Cr, 42 R | 226 Cr, 74 R | 74 R |
| 20, 2 | 143 / 83 | 167 Cr, 55 R | 130 > 170 Cr, 43 > 56 R | 56 R |
| 20, 3 | 155 / 86 | 181 Cr, 59 R | 92 > 132 Cr, 30 > 43 R | 50 R |
| 20, 4 | 155 / 86 | 181 Cr, 59 R | 71 > 111 Cr, 23 > 36 R | 46 R |
| 40, 2 | 148 / 82 | 276 Cr, 91 R | 212 > 275 Cr, 68 > 89 R | 90 R |
| 40, 4 | 154 / 87 | 287 Cr, 95 R | 117 > 181 Cr, 38 > 59 R | 75 R |

(8, 3 and 40, 3 sit between their neighbours.) A squad on incidents earns more a hero than solo (every clear pays each
squadmate); on contracts even uncapped each member earns less than taking their own alone, so the old cap only cut
honest squads.

| # | Found | Fix | Test |
|---|-------|-----|------|
| 1 | Incident and contract robots stand at their owner's level with no gap rule (events and bosses have one): at a level 35 squadmate's incident one robot downed a level 8 in 18 s (its own level's 54) and took it 1.7 s to beat (0.5); a Brute Bot's hit was 22% of its health | Every incident robot (squads, reinforcements, the fake, the convoy, the runner) and every contract robot (squads, Stakeout sneaks, the Bounty's elite) fights a hero more than `Config.Incidents.newHero.gap` 4 levels under it as a robot 4 over that hero, never under the zone floor where it stands (a hero who walks into the coast still meets it) and keeping Heroic's and the elite's own levels (Formulas.gapLevel; EnemyService.capGap's rule; NATE TO TUNE). Its owner and heroes near its level meet it as before | #0a #1 |
| 2 | An incident clear, a contract's pay and helper share and every EconomyService.reward (rescues, the deep) skipped pass 25's payLevel: a level 3 at a level 35 squadmate's clear had the rookie x3.3 on that pay (109 Renown, a level a clear) | Paid at their level, so Progress.rookie leaves the boost out more than `rookie.gap` levels up, as at a boss or an event; solo heroes in the hub and suburbs keep it | #0a #2 |
| 3 | A contract helper's share was capped at 6 an hour for everyone: a squad taking contracts in turn hit it in about 10 minutes and helped the rest of the hour for nothing (a member of 4 paid 15-38 R a minute against 24-95 on incidents) | Shares from a squadmate's contract (the ally check) have their own ledger at `Contracts.helper.squadPerHour` 40 (the model's quickest pair helps about 40 an hour, real play about 20); strangers keep 6 (NATE TO TUNE) | #0b #3 |
| 4 | The incident squad share measured from the spawn spot: a tram rolls up to 400-500 studs and a convoy 240 before the clear, so a squadmate fighting beside the end of it, past 250 studs from the spawn, who had not hit a robot (a healer, a mate guarding the citizens) got nothing | The share also counts mates within 250 studs of where the goal was at the clear (IncidentService keeps `goalAt` each tick) | #0c #4 |
| 5 | A kick or a leave made ex-squadmates hittable the same moment: a member kicked in the Crater stood among flagged mates (allies cluster, as they cannot hit each other) who could hit it at once, and a leaver could open on them | Two heroes who just stopped being squadmates stay allies for hits and help for `Config.Squad.splitGrace` 5 s (SquadRules.splitAllies; NATE TO TUNE) | #5 |

Older tests changed on purpose: tests/polish_pass34_test.luau #11's and tests/polish_pass39_test.luau #4's source checks read helperOk's new squad argument (#3).

Checked and kept: a story pocket's sidekick raise holds for a mixed squad (the raised level 8 downed in 51 s, beats one
of the party-scaled robots in 0.6 s); events (pass 9 and 23's gap rule, all near paid) and world bosses (the median
level, Boss.newHero's 30% hit cap, damage, support and tanking credited) treat a low friend fairly; missions: no invite
or accept inside a run, a member near the leader in a fight is left out with a reason, the leader leaving passes the
lead, Downed members and drops (passes 36 and 38); an incident whose owner leaves the server stays while a squadmate is
near and pays them; loot is each hero's own roll everywhere (nothing to steal); the friend boost (+10% a Roblox friend
in the server, at most +30%) is on every pay; revives: anyone near revives, a Downed squadmate's HELP ping reaches the
squad at any range, the 4 s solo count gives a squadmate flying in from about 180 studs time to reach them (pass 38);
PvP: squadmates never hit each other, flagged or not; an unflagged squadmate cannot heal or revive a flagged one in PvP
combat (the spec's support rule); pings and squad positions never cross a private run's phase; squads of mixed sides
are paid only for their own side's content (they never see the other's).

NATE TO TUNE: `Incidents.newHero.gap` 4 (contracts use it); `Contracts.helper.squadPerHour` 40; `Squad.splitGrace` 5 s.
Not changed, for nate: a low friend at a high friend's incident is paid the high level (23-37 against 14-19 Renown a
clear, a carry; now it also fights there); the high friend at the low one's incident beats a robot in 0.06-0.14 s and is
paid the low level (rewards follow the zone), so a mixed squad levels the low friend fastest at the high one's
incidents; contracts in turn still pay a squad less a hero than incidents or solo contracts (only the owner gets the
contract's pay); the owner leaving the server ends a contract for the whole squad; there is no fast travel or regroup
to a squadmate in the open world (a feature); a PvP win pays the last hitter only, no assists (a feature); an AFK
squadmate within 250 studs is paid every incident clear (no server AFK rule; Roblox kicks after 20 idle minutes); the
revive Renown cap (2 of one hero in 10 min) and the combo's 6 paid an hour can bite an honest squad in a long boss
fight (only the bonus is lost).

For Lane B: after a kick or a leave the plates and the squad list drop the ex-mates at once while they stay unhittable
for 5 s (a "squadKicked" / "squadLeft" line could say so, or the plate keep its squad tint for the grace); a low friend
at a high squadmate's incident sees its level (35) on the tracker though its robots now fight it as a level 12 (a
small "scaled to you" mark would read better); the helper's reward toast for a squad contract share is the plain
"contract" one.

For Lane C: none in their areas.

## Fortieth pass (2026-11-27)

Why: the HQ and the safehouses as places a player comes back to: what a visit is for at each HQ level and whether every
station does something useful (HqRules, HqService, SafehouseService, Travel, BeaconService, VisitService, Config.Hq: the
two HQs, the terminals, where loadouts may change, the training dummies, the boss sim after pass 33's retune, drones, the
Trophy Wall, statues, Legacy, fast travel and beacons); getting in and out from anywhere, mid-fight, flagged, carrying,
mid-incident or mission, in a squad and on the other side's doorstep; exploits and soft-locks. No new feature, no save
change (ProfileSchema untouched). New: `tests/polish_pass40_test.luau` (`ONLY="Polish pass 40"`; `HQ_REPORT=1` prints
the tables): #0 measures each HQ level against a typical hero's income (EconomySim's full model), the training meter
against the true damage a second, the boss sim against a real world boss, and the trips from each HQ door on the real
map (WorldMap seed 202647). Studio checks 3450-3463.

Each HQ level (a typical hero's Credits an hour: 2,277 at level 10, 2,759 at 25, 3,914 at 40):

| Level | Cost | Total | Hours of income at 10 / 25 / 40 | Opens |
| 1 | 0 | 0 | | 1 mannequin, 1 dummy, 3 trophy slots |
| 2 | 2,000 | 2,000 | 0.9 / 0.7 / 0.5 | 4 mannequins |
| 3 | 5,000 | 7,000 | 2.2 / 1.8 / 1.3 | 4 dummies and the boss sim |
| 4 | 12,000 | 19,000 | 5.3 / 4.3 / 3.1 | 12 trophy slots, MVP cards (nothing draws them: below) |
| 5 | 25,000 | 44,000 | 11.0 / 9.1 / 6.4 | drones, 2 Credits a minute (960 a day away) |
| 6 | 50,000 | 94,000 | 22.0 / 18.1 / 12.8 | drones, 10 a minute (4,800 a day away) |

The drones pay back in 26 days (level 5) and 13 more (level 6) at one 8-hour absence a day: NATE TO TUNE (the spec's
"tuning guess"; not changed).

The training meter (a fight at the dummies read at the server's 2 Hz; the mean reading from 20 s on; 12 s after the last
hit), before > after:

| Fight | True DPS | Reading | 12 s after the last hit |
| A fast basic, every 0.4 s | 300 | 306 (+2%) > 300 | 302 > 0 |
| A skill rotation, every 1.2 s | 750 | 826 (+10%) > 750 | 831 > 0 |
| A heavy hitter, every 2 s | 1,200 | 1,420 (+18%) > 1,200 | 1,420 > 0 |
| A super opener, then every 1.2 s | 750 | 826 (+10%) > 750 | 831 > 0 |

The boss sim against a real world boss (a typical hero at 85% uptime; the sim's health is unchanged since pass 24):

| Level | Sim | A solo world boss | Slam, share of a typical hero's health | A boss's big hit |
| 10 | 21,600 HP, 50 s | 35,773 HP, 83 s | 10% > 19% | 19% |
| 20 | 50,000 HP, 50 s | 83,000 HP, 83 s | 10% > 22% | 22% |
| 30 | 90,700 HP, 50 s | 150,479 HP, 83 s | 10% > 22% | 22% |
| 40 | 175,300 HP, 50 s | 290,998 HP, 83 s | 10% > 21% | 21% |

The trips from each HQ door (a run of 20; fast travel is the 3 s flight plus the walk from the beacon nearest the goal):

| Door | Nearest safehouse | Nearest beacon | Boss arenas and the Crater: run, median | Fast travel, median / worst |
| The Safehouse (Vigil, plaza) | Plaza West, 121 studs (6 s) | Crane's Hero Hall, 74 studs flat, on the tower's top (y 642: the Hall's lift) | 59 s | 12 / 28 s |
| The Foundry (Docks) | Quay Gate, 250 studs (13 s) | Harbour Gantry, 286 studs flat (y 102) | 52 s | 12 / 28 s |

The HQs' safe areas (PvP-free, loadout swaps, no wrecking), before > after: the plaza, the Hall's floors and roof deck
and the Vigil's stairwell stay safe for both sides; a flier over the tower's top (+30) or at 2,000 over the plaza: safe >
not; the Foundry door for a villain: safe > safe; for a Vigil hero: safe > not; 80 studs over the Foundry door: safe > not.

| 1 | The HQ door turned away PvP combat only: mid-fight with robots or a boss (the Storm Colossus fights at the plaza, beside the Vigil's stairwell) a hero stepped into a sealed cell nothing reaches, healed by regen, and came out at the same spot | `HqService.enter` also needs `HeroService.inCombat` over, as fast travel and missions ("Not during a fight") | #1 |
| 2 | A friend's HQ visit lifted the visitor out of any robot or boss fight from anywhere on the map, and put them back at the same spot | `VisitService.free` needs the hero out of a fight (the HQ's own dummies excepted) | #2 |
| 3 | Every cast at the HQ dummies counted as a fight: the training room's POWERS row opened a loadout that refused every swap, respec and move swap for 5 s after each test, and a replay right after a test said "combat" | `SafehouseService.fighting`: `HeroService.inCombat` except in the HQ (dummies and the boss sim are practice); AbilityService (respec, skills, moves), WeaponService, MissionService and the prologue replay read it | #3 |
| 4 | A mobility move swap and carrying another weapon went through mid-fight (at a safehouse, at a rack, or with Quick Swap) while a skill swap and a respec waited it out | Both wait out a fight (reason "combat"); a rank's first move pick stays free anywhere, any time | #4 |
| 5 | The two HQ safe areas outside the cells were flat 80-stud circles of any height for either side: a flier at any height over the plaza was out of PvP (and could not wreck), and a Vigil hero on the Foundry's doorstep was PvP-safe and could swap loadouts there | `HqRules.safeAt` (`Config.Hq.safeArea`, NATE TO TUNE): the Hall's for everyone up to 30 studs over the tower's top, the Foundry door's for the Syndicate only within 30 studs of its height | #5 |
| 6 | The command table's JOURNAL (story replays) never started one: MissionService refused the HQ's scene as "busy", and the prologue's REPLAY did nothing at all | Both leave the HQ first (out by its door, `SafehouseService.leaveHq`), once every other rule passed; the run comes back outside the door, and squadmates by it come along | #6 |
| 7 | A Reset in your HQ or in a friend's moved the new body twice: into the cell, and to the safehouse nearest the cell's map spot (the respawn rule saw a defeat there), and whichever stream finished last won: a hero could land in the city still in the HQ's scene (no exit post in reach, no fast travel or missions, PvP-safe everywhere) | Both join `SafehouseService.spawnOverride` (one move, at the exit or the visit's entry); the Defeated screen lists no safehouses there | #7 |
| 8 | The training meter divided by the span from the oldest hit still in the window: slow hitters read 10-18% high for good, and it was sent only when the total moved, so it froze at its last reading once you stopped (the Hall's stopped at a small number) | `HqRules.meter`/`meterAdd`: the span from the run's first hit, the falling reading sent down to 0; the Hall's dummies read the same meter | #0 #8 |
| 9 | The boss sim's slam took a flat 10% of max health while pass 33 made a real boss's big hit about 21%, and as a plain hit a flip or Shrink's evade could not dodge it; standing in it (it never Downs) filled the Awakening meter in about 2 minutes, an AFK fill (pass 41's find) | `HqRules.bossSimSlam`: a world boss's big hit at the hero's level (`Config.Hq.bossSim.slamCoeff` 2, NATE TO TUNE), taken as a boss's hit (`boss`) with no block (`quiet`: no perfect-block badge farm every 6 s), still stopping at 1 health; a `practice` hit fills no Awakening meter (HeroService.damage) | #0 #9 |
| 10 | The Trophy Wall showed picks only: a new trophy waited for a trip to the panel, and a second hero slot's wall was bare with every trophy earned | `HqRules.shownTrophies`: with nothing picked, the earned trophies in the wall's order up to its slots (a visit's copy too); picks rule once made | #10 |

Checked and kept: the door refuses Downed, scenes and the other side (the Vigil's reads as a locked service door);
carrying is set down at the door (SafehouseService.Moving); mid-incident and in a squad a visit is solo and comes back
where it went in; a flagged hero may go in out of PvP combat and the 60 s flag-off rule is the same inside; the cell
never Downs (the slam stops at 1 health); leaving mid-sim ends it and its bar; stations close on leaving; Legacy at the
Hall of Legends (pass 30's keep list), statues (the last 20); dummies, the boss sim and Hall dummies give no Mastery
(pass 28), Renown, quest, contract or Hero Pass progress (their hits fire no robot kill); hitting the dummies fills
the Awakening meter as robots do, so a hero can leave the HQ with a full meter, which a street fight gives as well
(hits are pass 41's topic; being hit by the slam no longer fills it, fix 9; the team-up combo's Renown is capped, pass 18); every trophy can be earned (95 styles for
"50 Styles"); fast travel is free on a 20 s cooldown, refused in a fight, a scene or mid-flight; after leaving the HQ it
works at once (the HQ's practice is no fight); respawns: a defeat at the nearest visited safehouse, a join at the last
chosen, the HQ never a respawn point (pass 38's rules); the HQ's contract board, Gizmo and the scanner work only inside.

Left for nate: HQ level 4's MVP cards are sent (HqState mvpCards) but nothing draws them, so level 4 opens only the 12
trophy slots (a feature); the drones' rates (2 and 10 a minute) pay back in 26 and 13 days (NATE TO TUNE); the Vigil's
nearest beacon is on the Beacon Tower's top 640 studs up (the Hall's lift comes down), and the Foundry's is 286 studs
off on the gantry: a beacon at street level by either door would be a layout call; the meter sums every dummy, so an
area build reads up to 4 times its single-target damage on the row (the boss sim is the single-target read).

For Lane B: the move swap's and the weapon rack's "combat" refusals show the generic lines ("Can't pick that yet", "Try
again"): LoadoutScreen's MoveChosen table and WeaponRack's REASONS could say "Not while fighting (wait 5 s)"; the HQ's
UPGRADE row names the price only, never what the next level opens (HqRules.mannequins, dummies, bossSim, trophySlots,
dronePerMinute have it); the boss sim row could say its slam now hits like a boss; CreatorService's slot switch and the
creator still read the plain fight check, so HEROES right after a test at the dummies says "Not during a fight" for 5 s
(SafehouseService.fighting is there for it); a squadmate in the HQ is sent at the cell's map spot (x 9,000, off the map)
on the squad map (SquadService could hide it, as it hides a mate in another phase).

For Lane C: the HQ's station panel (HqHud, 0.42 of the screen, at least 300 wide) on a small phone in landscape covers
most of the training room while the boss sim runs (its bar sits under the panel when POWERS or the trophy list is open).

Studio checks (Tasks.md "Polish pass 40", 3450-3463): the door and a friend's visit mid-fight (3450, 3451); swaps right
after a dummy test (3452) and moves and weapons mid-fight (3453); the Foundry door per side and a flier over the plaza
(3454, 3455); the Journal's replays from the HQ (3456, 3457); a Reset in your HQ and in a friend's (3458, 3459); the
meter (3460), the slam (3461) and a Trophy Wall with nothing picked (3462); all of it by touch on a phone (3463).

## Forty-fourth pass (2026-11-27)

Why: the underwater areas (Config.Deep, DeepLayout, UnderwaterService, the sea robots in EnemySim, the Leviathan
Engine) re-checked as a player lives them, after the balance passes since pass 19 built most of their fixes (13, 14,
22, 23, 27, 33, 38, 39, 41, 42 moved robot, boss, Downed, gear and pay numbers): moving for every mobility pick and
travel power, every path's abilities under the water, the sea robots against the retuned street robots, the Leviathan
after pass 33, caches and Sunken Line rescues, Downed and respawn, PvP, perks and Awakening, the zone floors and the
speed check. No new feature, no save change (ProfileSchema untouched). New: a small pure sim in
`tests/polish_pass44_test.luau` (#0; `DEEP_REPORT=1` prints the tables) on the real rules: MoveMath and MoveCheck for
the swims, pass 27 and 42's 30 s EnemySim walk against balance_sim's typical hero for the robots, EnemySim for the
Diver's reach and the torpedoes, the paths' rows against the Leviathan's hull, DeepLayout's caches with Progress.earn,
AbilityRules' cooldowns for Earth's silt, and EnemySim.populate round a swimmer on DeepLayout's areas. Studio checks
4150-4165.

The biggest find: outside the side quests' underwater chains the open Deep had no robots at all. Decisions (2026-11-16)
has sea robots spawn round a swimming hero from Config.Deep.mix through EnemySim.populate, but M6 turned that spawner
off for the streets the same day (incidents took over) and nothing else ever spawned in the open water: caches and
commuters were never contested, a level 1 swam to the Trench for level 35 pay, and the sea robots' numbers were met
only in Lane B's chains.

Moving (rank 0; swim speed against the pick's land top, the 600-stud ring, a dive to the Trench floor 240 down at the
swim's 0.7 vertical share; a +25% speed buff before > after fix 3):

| Pick | Land top | Swim | Share | +25% buff | Ring | Trench dive |
|---|---|---|---|---|---|---|
| Flight | 110 | 50 | 46% | 50 > 62 | 12 s | 6.8 s |
| Super-speed | 110 | 60 | 55% | 60 > 75 | 10 s | 5.7 s |
| Leaping | 177 | 36 | 20% | 36 > 45 | 17 s | 9.5 s |
| Acrobat | 110 | 45 | 41% | 45 > 56 | 13 s | 7.6 s |
| Swing | 120 | 45 | 38% | 45 > 56 | 13 s | 7.6 s |

Every pick at its full 3D swim, buffed (class +10%, speed +25%) or as the Coilfin, through MoveCheck at 10 Hz with
jittered samples: 0 pull-backs.

One robot against a typical hero (seconds to down it / seconds to beat one; unchanged by this pass):

| Robot | Level 15 | Level 30 | Level 40 |
|---|---|---|---|
| Burglar Bot | 49 / 0.34 | 50 / 0.31 | 54 / 0.29 |
| Brute Bot | 66 / 1.69 | 66 / 1.54 | 72 / 1.44 |
| Crane Trooper | 48 / 0.23 | 48 / 0.20 | 52 / 0.19 |
| Sneak Bot | 54 / 0.27 | 55 / 0.25 | 59 / 0.23 |
| Diver | 55 / 0.29 | 56 / 0.27 | 60 / 0.25 |
| Anchor | 66 / 2.10 | 66 / 1.91 | 72 / 1.79 |
| Torpedo Sentry | 72 / 1.01 | 73 / 0.92 | 79 / 0.86 |

The sea robots sit in the street robots' band (the Anchor a Brute Bot with a little more armour, the Torpedo Sentry the
slowest killer). A torpedo is 5.3%, 5.3% and 4.9% of a typical hero's health at 15, 30 and 40; a Torpedo Sentry 50 studs
off hit a hero standing still 13 of 14 times, one swimming across its front 6 of 13 at 36 a second, 5 of 13 at 45 and 2
of 13 at 60 (dodgeable and readable as pass 19 found). The Leviathan's big hits (Surge, Whirlpool, coeff 2.0 on pass
33's Config.Boss.scale) are 21%, 22% and 21% of a typical hero's health: about 5 hits, as pass 33 set. A squad of 6
meets pass 20's crowd health (about 80 s for 5 or more heroes); its telegraphs keep pass 33's swim-24 spare; there is no
cover at sea by design.

| Measure | Before | After |
|---|---|---|
| Sea robots round a swimmer after 60 s (the shelf / the Trench's depths) | 0 / 0 | 4 at level 12 / 3 at level 35 |
| The Diver within 9 studs of a hero standing in the water, of 30 s (swimming at it at 36) | 0.0 s (29.3) | 25.5 s (29.5) |
| Damaging skills that reach the Leviathan's hull from 61 under it, out of its reach | 21 of 93 (16 of 28 paths) hurt it | 0 |
| Robots lose an Earth hero under the water (levels 15 / 30 / 40) | 61% / 66% / 70% of a fight | 25% / 22% / 24% |
| A whole round of the ten caches, level 1 (one level 1 incident: 30 Cr, 9 R) | 1,897 Cr, 134 R | 1,230 Cr, 90 R |
| The same at level 5 / 15 | 1,897 / 2,016 Cr | 1,460 / 1,782 Cr |
| The same at level 30 / 40 | 2,604 / 3,080 Cr | unchanged |
| Magnet Palm's reach for a Sunken Line commuter | 8 studs (the perk did nothing) | 16 |

| # | Found | Fix | Test |
|---|-------|-----|------|
| 1 | The open Deep had no robots: the only spawner that knew Config.Deep.mix (EnemySim.populate) has been off since M6, so caches and commuters were never contested and a level 1 swam the Trench alone | `Config.Deep.ambient` (on, count 3 within 150 studs, 70 off, one every 4 s; NATE TO TUNE): EnemyService keeps the open Deep's sea robots round every hero under the water (DeepLayout.ambientFor: not in a story scene, a private run, a pocket, or a live world boss's arena plus 60, which BossService names), each at the area's zone level for the hero it came for (DeepLayout.zoneLevel); EnemySim.populate takes `opts` and its sweep clears only the robots it made (`ambient`), never another service's; the land spawner stays off | #0 #1 |
| 2 | The Diver kept the old flyer rules nate changed for the Crane Trooper (2026-11-21, "way too hard to catch" for melee): a 16-28 orbit and a flee at 20%, so it was never within 9 studs of a hero standing in the water in 30 s | The Trooper's `fair` (it swims in beside the hero after each burst, a hit stalls it), orbit 10-18, no flee; a staggered sea robot stalls where it is instead of sinking to the seabed (20 to 200 studs under a mid-water swimmer); NATE TO TUNE | #0 #2 |
| 3 | Under the water the swim speed left out the class's run bonus and every speed buff (Weightless, Feather, the Mystic's +25%, Tide Mirror, Glide Step did nothing there), while MoveGuard's cap already counted them | `MoveMath.swimSpeed`: the pick's swim times the class bonus, the speed buff and the Coilfin's swim buff, then slows and scale (MoveController); an honest buffed swimmer is never pulled back | #0 #3 |
| 4 | A hero more than the Leviathan's `below` (60) under it was out of its reach (pass 19) but could still hurt it: 21 skills of 16 paths reach its hull's skin from there, a fight with no danger | Its targets take nothing from a hero out of its reach (BossService.linkTargets' hit, only for a boss with `below`); both ways now | #0 #4 |
| 5 | Quakeheel read the floor (FloorMaterial), which the water does not set: a dive from the surface to the seabed (10 to 240 studs) sent its shockwave at the bottom, one every 2 s diving up and down by the Anchors; Echo Trail's trail was the same guess | Under the water a swim is never a fall (the peak follows the swimmer, so a fall into the sea breaks too); Echo Trail trails a fast swim as a fast flight | #5 |
| 6 | Earth's silt cloud came with every skill under the water: robots lost an Earth hero 61-70% of a fight at levels 15-40 | At most one every `Deep.reactions.earthEvery` 8 s (DeepLayout.siltReady; NATE TO TUNE): 22-25% | #0 #6 |
| 7 | A cache is no fight, yet paid the area's level to anyone: a level 1 hero at the Trench's depths took level 35 pay (280 Credits a cache, a level 1 incident 30) | At most `Deep.caches.over` 6 levels over the hero (DeepLayout.cacheLevel; NATE TO TUNE); heroes at 30 and up are paid as before; the gear roll is unchanged (GearMath.dropLevel already holds it to the hero) | #0 #7 |
| 8 | Magnet Palm ("rescue range doubled", wired for the street's citizens in pass 39) did nothing for a Sunken Line commuter | The commuter's pick-up reach goes through GearMath.rescueReach (8 > 16) | #8 |

Checked and kept: diving, surfacing and the swim's up and down share (0.7) for every pick; Leap near the top leaps out
and deeper swims up, the dolphin leap (pass 19 and the feel moves); the floor (DeepLayout.floorAt and pass 19's stuck
rule: 30 under the floor is set back on it); every damaging skill of every path hits, moves the hero or lands in the
water on or over the floor (pass 19 #20, unchanged: CastPlan and the seabed ground); the water reactions (Storm's
longer chains, Fire's blinding steam and push, Frost's raft over open sea, Tide x1.25 and faster, the Coilfin, Material
Skin's water; the other 21 paths have none and work as on land); held beams (pass 19 #13); every reaction on a player
goes through the PvP status rules (compressed or halved as on land); the Coilfin's swim cap; sea robots stay wet and land
robots dry; torpedoes pop at the surface; the leash (pass 27) holds sea robots too; caches once per hero per 15 minutes
(no race between two heroes), a commuter per carrier with the wait split by the divers (pass 21), a Downed carrier keeps
hold (pass 38); Downed underwater: the crawl, no air meter and no drowning (supers), a mate revives within 8 studs in 3D,
the 4 s solo count with nobody within 150, the respawn at the nearest visited safehouse and the Leviathan's 87 s swim back
(pass 38); Awakening and the perks other than fix 5 and 8 work the same under the water; zone floors (basin 3, line 6,
sea 10, shelf 12, Trench 25, its depths 35) are the Deep's level gates, and the ambient robots now hold them.

NATE TO TUNE: `Deep.ambient` (count 3, radius 150, minDistance 70, respawn 12, bossPad 60); the Diver's `fair` and orbit
10-18; `Deep.reactions.earthEvery` 8; `Deep.caches.over` 6.

Left for nate (not changed): a cache round is still 40 to 50 times a low-level incident's Credits (a cache's base pay is
3 times an incident's; pass 34's 2-minute burst behind a 15-minute cooldown), now behind sea robots; the Leaping pick
swims at 36 (20% of its land top) where the others swim at 38-55% (`mobility.leap.swim`); mobility ranks raise the land
speeds and never the swim; Tide's x1.25 under the water counts in PvP too (a home-water edge by design); only 5 of 28
paths have a water reaction (a new reaction per path would be a feature); the Trench's side walls are rock only up to 3
under the surface and the far sea has no Terrain, so a swimmer can climb out over a wall top and drop to the fall catch
(Studio 4161).

For Lane B (not changed): the ambient sea robots reach side quest sites on the shelf between steps (the chains' own
squads count toward the 3, so a fight in progress gets none; unless a giver's talk sets a scene, a Diver can swim up
while the giver talks: Studio 4152); a hit on the Leviathan from past its reach now does nothing on the server, and the device
still draws the hit's number and flash ("TOO DEEP" on the boss bar or the hit would say why); the Diver's look reads
"stalled" only by its stopped jets after a hit (a dazed bubble burst would read better); DeepClient's markers do not show
the sea robots coming (EnemyRenderer draws them as any robot).

For Lane C: up to 3 more robots round each swimmer (90 a server at most, Enemies.caps.perServer, as before): a phone
in the Deep draws more robots than before (EnemyRenderer's per preset caps hold); Studio 4165.

## Forty-third pass (2026-11-27)

Why: the whole level 1 to 50 power curve as a player lives it, after all the balance passes (13 the paths, 20 and 23
the robot and boss curve, 25 and 29 the first 30 minutes and the story's gates, nate's "Slow levels 10 to 15 a bit"
card, 30 the endgame, 39 gear, 41 Awakening, 42 squads): how long each level band takes for a casual, a typical and a
grinding player and which activity carries it, the hero's power at each level (ranks, the super, gear, move
training) against the robots and bosses met there, dead zones and spikes, the cap, Credits sinks against income, and
the first 30 minutes. nate's pace is kept (Economy.levels.mid x2.2 for 10 to 15; Pass xpPerTier 2000). No new feature,
no save change (ProfileSchema untouched). New: a small pure sim in `tests/polish_pass43_test.luau` (#0a to #0f;
`CURVE_REPORT=1` prints the tables): EconomySim's full model (pass 30) for three players (casual 0.5 h a day, skill
0.6-0.8; typical 2 h, 0.7-1.3; grinder 4 h, 1.2-1.4; 120 heroes, 220 hours) read block by block through a new
`opts.watch` (Renown by activity; the run's own results unchanged); on the same pace a hero "as lived" that spends as
it goes (a new slot's skill, the super, move training, then the cheapest rank, on its own Credits and points, Act 1's
choice points too) and wears its own drops (pass 39's loot timeline in short), its damage and health through
`tests/balance_sim.luau` beside Sim.typical (the build the robot and boss curve follows); one street robot (pass 42's
EnemySim walk) and a 6-hero world boss at each level; the first 30 minutes and the real pace to 25 from
`tests/first30_sim.luau`. Studio checks 4100-4110.

Minutes of play a band (EconomySim's full model, 30-minute blocks, so 1 to 10 reads as one block; the real pace is
below), and the hours and play day to the cap:

| Player | 1-5 | 5-10 | 10-15 | 15-20 | 20-30 | 30-40 | 40-50 | To 50 |
|---|---|---|---|---|---|---|---|---|
| Casual (0.5 h a day) | 30 | 0 | 60 > 90 | 60 > 90 | 390 | 1,170 > 1,140 | 1,830 > 1,740 | 59 > 58 h, day 118 > 116 |
| Typical (2 h a day) | 30 | 0 | 180 | 120 | 510 | 1,410 | 2,190 | 74 h, day 37 |
| Grinder (4 h a day) | 30 | 0 | 180 | 90 | 480 | 1,380 | 1,980 | 69 h, day 18 |

A level takes about 51 minutes of play in the 20s, 141 in the 30s and 219 in the 40s for the typical player. The
casual player reaches the cap in fewer play hours than the typical one: every short session still gets the daily login,
quests and the week's episode, which are 40-50% of its Renown from level 10 on.

The real pace (first30_sim; minutes from the prologue's end; the top activity's share of the band's Renown):

| Run | Level at 30 min after joining | 1-5 | 5-10 | 10-15 | 15-20 | Carried by (1-5 / 5-10 / 10-15 / 15-20) |
| Story-first | 12 | 2 | 6 | 36 | 25 | story 100% / 81% / 69% / 75% |
| Mixed | 11 | 2 | 10 | 35 | 24 | story 100% / 50% / 77% / 76% |

Level 15 lands 44 minutes after the prologue, where nate's card put it. Past the story (Become One at 20) a level at the
real pace goes from 4.7 to 11.8 minutes (x2.5): the story's clears were most of the Renown from 5 to 20. In the play
model the 1 to 20 bands are carried by world bosses (23-31%), contracts, story clears and incidents; from 20 by bosses,
contracts and incidents about a quarter each (the grinder) or the daily loop and the episode (the casual).

The first 30 minutes (after joining): the first skill rank 7:16 (the prologue's end, the day 1 login's Credits), first
gear 9:21, first new skill 9:27, first move rank 10:00-12:27, first world boss 14:51-15:01, level 11-12 at 30 minutes.

The hero as lived (typical player, median) against Sim.typical, and what it meets there:

| Level | Hours | Skill rank / super / move | Worn gear | Damage lived / typical | Beat a street robot (lived / typical) | Downed by one | 6-hero world boss |
|---|---|---|---|---|---|---|---|
| 5 | 0.5 | 1.5 / 0 / 1 | 2 Rare, rest Common, Uncommon | 0.83 | 0.69 / 0.57 s | 53 / 59 s | 81 / 67 s |
| 10 | 0.5 | 1.8 / 0 / 1 | 2.4 Rare | 0.79 | 0.52 / 0.41 s | 44 / 52 s | 85 / 67 s |
| 12 | 2.0 | 2.8 / 0 / 2 | 4 Rare | 0.98 | 0.39 / 0.38 s | 48 / 51 s | 73 / 72 s |
| 15 | 3.5 | 3.8 / 0 / 2 | 5.2 Rare, 0.8 Epic | 0.99 | 0.31 / 0.30 s | 48 / 52 s | 68 / 67 s |
| 20 | 5.5 | 4.2 / 1 / 2 | 5.6 Rare, 0.8 Epic | 1.02 | 0.29 / 0.29 s | 47 / 50 s | 66 / 67 s |
| 25 | 8.0 | 4.2 / 2 / 3 | 4.3 Rare, 2.7 Epic | 0.88 | 0.32 / 0.28 s | 47 / 53 s | 76 / 67 s |
| 30 | 14.0 | 4.8 / 2 / 4 | 3 Rare, 4.4 Epic | 0.89 | 0.31 / 0.28 s | 47 / 52 s | 75 / 67 s |
| 35 | 23.0 | 5 / 2 / 4 | 5.3 Epic, 0.4 Legendary | 1.06 | 0.26 / 0.27 s | 48 / 52 s | 63 / 67 s |
| 38 | 31.5 | 5 / 3 / 4 | 5.2 Epic, 1.1 Legendary | 1.14 | 0.29 / 0.33 s | 48 / 51 s | 75 / 86 s |
| 40 | 37.5 | 5 / 3 / 4 | 5 Epic, 1.4 Legendary | 0.80 | 0.32 / 0.26 s | 48 / 56 s | 84 / 67 s |
| 45 | 55.0 | 5 / 3 / 5 | 4.2 Epic, 2.3 Legendary, 0.3 Mythic | 0.82 | 0.31 / 0.26 s | 49 / 56 s | 82 / 67 s |
| 50 | 74.2 | 5 / 3 / 5 | 3.3 Epic, 2.7 Legendary, 1 Mythic | 0.86 | 0.29 / 0.25 s | 50 / 56 s | 78 / 67 s |

So the curve as lived is flat and fair: from 12 to 50 one street robot falls in 0.26-0.33 s and takes 47-50 s to down
the hero, a world boss with 6 such heroes runs 63-84 s (pass 20's 67-99 s), and no level jumps the lived damage more
than x1.24 a level (3 to 5: the third slot and the first ranks; 10 to 12: ranks 2 and 3 and Rare gear, catching up
with the model). The real pace's kit is 0.69 of the typical at 5, 0.73 at 10, 0.85 at 15, 0.91 at 20 (fewer drops in
fewer minutes). A hero walking into a harder area early: a level 12 on the coast (floor 20) beats one in 0.60 s and is
downed in 33 s, a level 20 in the Trench (25) 0.42 s and 39 s, a level 30 in the deep Trench (35) 0.36 s and 41 s.
Skill points, not Credits, bind from 12 to 38 (0 to 6 on hand); the super is learned at 20 (the median hero has its 2
points from Act 1's choices); every move training rank is bought within half an hour of its level.

Credits earned / spent on power (ranks, the super, move training) a band, typical: 10-15 8k / 8k, 15-20 7k / 6k, 20-30
33k / 12k, 30-40 102k / 14k, 40-50 195k / 14k; on hand at 50 about 296k (casual 288k, grinder 284k).

What arrives (ability, gear tier, area floor, story beat) and the longest stretch with none, typical (casual):

| Kind | Longest stretch |
|---|---|
| Ability (slots, super, borrow, any class, second loadout, move training) | 30 to 45: 41 h, 20 days (34 h, 67 days) |
| Gear tier | 40 to 50: 36.5 h, 18 days (29 h, 58 days) |
| Area floor (city and deep) | 35 to 50: 51 h, 26 days (41.5 h, 83 days) |
| Story (missions and side quests) | 23 to 50: 67 h, 34 days (53 h, 106 days) |
| Anything of these | 45 to 50: 19 h, 10 days |

| 1 | Flat Renown lumps that are not on the level curve got the rookie boost (x3 to x3.3 at levels 1 to 3) though their toasts showed the plain number: a level 3 hero's weekly episode step ("Clear 6 incidents") paid 1,980 Renown (levels 3 to 11), the episode's done 4,950 (to 14), a lore page 495 (to 6), a collection set 4,950 (to 14), past nate's first-30 pace and Act 1's gates | Paid as is (EconomyService.addRenown exact) in PassService (episode steps and done), LoreService (pages, sets, the whole lot), CollectService (sets) and PlotService (the weekly plot): 600 (to 7), 1,500 (to 10), 150 (to 4), 1,500 (to 10). Level-scaled pay (incidents, contracts, missions, the daily quests, bosses, events) keeps the boost. EconomySim's full model pays the episode the same way (a casual's band 1-5 was 48% episode, now 22%) | #1 |
| 2 | Level 20 opens the super, the biggest power of all, and no POWERS line named it: GuidePlan.powerAt counted the skill slots and move training only, so 20's line was move training 3's, held until its 4,000 Credits (about half an hour on) | powerAt counts Abilities.superLevel as a slot: "powerSlot" at once, "powerBoth" once move training 3 can be paid; a jump past 20 names it once | #2 |

Also corrected: Progress's header (levels 1 to 40 about 70,500 Renown, 1 to 50 about 158,100; it said 68,400 and
156,000 from before nate's card) and Economy's note on 68,400. No number changed.

Older tests changed on purpose: none.

Checked and kept: nate's levels 10 to 15 card (level 15 at 44 minutes after the prologue at the real pace, 3.5 hours
in the play model; the first 30 minutes unchanged); Pass xpPerTier 2000; the robot curve against the lived hero (above:
flat from 12 to 50); the zone floors (a hero walking in early is never downed in seconds); move training's prices
against income (each rank within half an hour of its level); the super's points at 20; the rookie boost on level-scaled
pay; Legacy (pass 30: ranks restart with no Credits back, about 25,600 Credits of ranks and the super, while a level 50
holds about 296k); Renown at the cap (thrown away, pass 30's note); EconomySim's own spending model (it treats learning
slots 3 and 4 and the super as free and shifts the super's prices a rank, the same 9 points and 3,600 Credits in all:
the M9 sinks check reads it; the curve sim spends at AbilityRules.rankCost's real prices).

NATE TO TUNE:
- (a) The weekly episode, lore pages and collection sets pay flat Renown at every level: unboosted an episode step is
  still about 4 levels at level 3, a fifth of a level at 30 and a fifteenth at 45; for a half-hour-a-day player the
  episode and dailies are 40-50% of its Renown from 10 on. Paying them as "contracts' worth" at the hero's level, as the
  daily quests do (DailyRules.contractPay), would make them the same share at every level (PassHud shows the numbers:
  Lane B).
- (b) The 30s are the long band: 141 minutes of play a level against 51 in the 20s (the 12% step growth runs to 40
  while pay grows 2-3% a level; lateGrowth 1.03 from 40 makes the 40s 219). Starting lateGrowth at 35 would shorten
  30 to 40 by several hours (it reshapes the curve and the M9 and level cap tests' hours).
- (c) The story's end at 20: the real pace's minutes a level go 4.7 > 11.8 (x2.5) right after Become One, and story or
  side quest content ends at 23 (27 levels, 67 hours, day 34 typical; day 106 casual). Content, not a number.
- (d) The robot and world boss curve's 40 point (Boss.hp.curve 3.506) is fitted to the balance sim's hero, which wears 7
  Legendary +6 pieces and holds rank 5 exactly at 40; the lived hero at 40 wears 5 Epic and 1.4 Legendary (0.80 of the
  model, 1.14 at 38): a street robot 0.29 > 0.32 s, a world boss 75 > 84 s from 38 to 40. Following the lived hero
  would be about 2.85 at 40, 3.3 at 45 and 4.0 at 50 (robots and world bosses about 15-20% less health from 40); the
  felt step is small, so kept.
- (e) Credits pile up from 30: a power-first player earns 102k in the 30s and 195k in the 40s against 14k a band on
  power, 296k on hand at 50; what is left to buy is the HQ (94k), other mobility picks (28k each), styles and retunes.
- (f) Ability unlocks stop at 30 until 45 (41 hours), gear tiers at 40, area floors at 35 (content calls).

For Lane B: (a) GuideClient could pass the hero's free Skill Points to GuidePlan.powerAt so the super's POWERS line
waits for its 2 points as move training's waits for its Credits (the median hero has them at 20; one who spent every
point is told "Tap POWERS" with none); (b) the episode, lore page, collection set and plot toasts now show what lands
at every level (before, levels 1 to 6 got up to 3.3x their number): check them (4100-4103); (c) if nate takes NATE TO
TUNE (a), PassHud's step and done numbers would read from the level.

For Lane C: none in their areas.

## Forty-fifth pass (2026-11-27)

Why: the first hour of play as a brand-new hero, from the combat and rules side, after all the balance passes (nate's
pillars: the first 30 seconds fun with no tutorial, the first 30 minutes and retention on top, power fantasy, impact and
weight): the prologue's fight and the starter kits, the first street robots, the first incident and contract, level
gates and zone floors, the first unlock, rank and drop, the first Downed, the first world boss, the first Awakening,
moving at level 1, and griefing of new heroes. No new feature, no save change (ProfileSchema untouched). New: a small
pure sim in `tests/polish_pass45_test.luau` (#0; `FIRST_HOUR_REPORT=1` prints the tables) on the real rules: first30_sim's
Sim.dps on each path's two starter skills with no gear, Formulas' robot health and damage with pass 27's 30 s EnemySim
walk, first30_sim's incident model, BossMath's promise, hits and tiers, IncidentSpots on the real map (seed 202647),
the nemesis's ambush, MoveRanks and PvpRules. Studio checks 4200-4212.

The starter kits with no gear (damage a second on one robot / a crowd; the prologue's Skylance cracks at half of 2,070;
seconds to beat one robot; seconds of fighting Skylance alone to a first Awakening; checked and kept):

| Path (archetype) | L1 one / crowd | Skylance | Burglar / Brute / Crane Trooper | L5 Skylance | Awakening |
|---|---|---|---|---|---|
| Blade (Rogue, the strongest) | 133 / 817 | 7.8 s | 1.1 / 4.5 / 0.8 s | 5.8 s | 31 s |
| Volt (Elemental) | 120 / 343 | 8.6 s | 1.2 / 5.0 / 0.8 s | 6.4 s | 30 s |
| Morph (Shapeshifter) | 105 / 589 | 9.8 s | 1.4 / 5.7 / 1.0 s | 7.3 s | 38 s |
| Titan (Powerhouse) | 104 / 569 | 9.9 s | 1.4 / 5.8 / 1.0 s | 7.4 s | 33 s |
| Gunslinger (Rogue) | 80 / 204 | 12.9 s | 1.9 / 7.5 / 1.2 s | 9.6 s | 29 s |
| Time (Mystic) | 72 / 121 | 14.4 s | 2.1 / 8.3 / 1.4 s | 10.7 s | 34 s |
| Reality (Mystic, the weakest) | 56 / 113 | 18.6 s | 2.7 / 10.8 / 1.8 s | 13.9 s | 34 s |

By archetype at level 1: Elemental 88-128 a second (median 105), Rogue 80-133 (107), Powerhouse 91-104 (95), Shapeshifter
84-105 (95), Mystic 56-96 (80). Every one of the 28 kits cracks Skylance inside a quarter of the fight's 100 s stuck timer
and beats a Burglar Bot in 3 s or less; a crowd is never worse than one robot. The prologue's three script moves (pass
33's table never read them: they sit under `opening.boss.attacks` with no `shape`) against the phone rule: the dash 0.35
s to spare (0.10 at phase 3's 0.75 s), the spear rain 0.50, the cyclone 0.15; each takes a tenth of health at most and the
fight never defeats its hero.

The first street robots (a squad of 2 Burglar Bots, a Crane Trooper and a Brute Bot; the frailest archetype, no gear;
checked and kept at the hero's own level):

| Level | Health | The squad downs it standing still | The hero clears it (weakest / median kit) | At the farmland's floor 12 / the coast's 20 (median kit) |
|---|---|---|---|---|
| 1 | 425 | 18 s | 27 / 17 s, never downed | downed in 6 s / 4 s, before it clears |
| 3 | 475 | 15 s | 23 / 15 s, never downed | 7 s / 5 s, before it clears |
| 5 | 525 | 13 s | 21 / 14 s, never downed | 8 s (the median kit clears it) / 5 s |

Incidents alone with the weakest kit (Reality): 23 templates at level 1, the slowest RooftopChase at 55% of its time; 23 at
3 (TramGrab 57%); 24 at 5 (RunawayTram 62%). The hub (Downtown, the Docks, Old Town, the park, Radio Hill) is floor 1
everywhere, the suburbs and Uptown 5, the Crater 10, the farmland 12, the coast and the Old Quarry 20; the Deep's basin 3.
Level gates: the Contract Board 4, The Copy event and fake incidents 6, the nemesis 8, PvP 10, Heroic 40; robot kinds
arrive one a level from 3 (Swarmer) to 10 (Warden). First unlocks (pass 25's timeline, unchanged): level 5 and the first
gear at 2:05 after the prologue, the first new skill 2:11, the first move rank 2:43-5:11.

The first world boss (the boss a new account's 6-minute promise brings, by the server's turn; its arena's distance from
the Downtown plaza and its area's floor), before > after fix 1:

| Turn | Before | After |
|---|---|---|
| 0 | Rustjaw Prime, 84 studs, floor 1 | same |
| 1 | the Lumen Maw, 1,649 studs, the Old Quarry's floor 20 | the Storm Colossus, 60 studs, floor 1 |
| 2 | the Leviathan Engine, 3,284 studs, the Trench's 25 | the Storm Colossus, 60, floor 1 |
| 3 | the Storm Colossus, 60, floor 1 | same |
| 4 | the Swarm Queen, 1,126, floor 1 | same |
| 5 | the Quarry Titan, 1,649, floor 20 | Doctor Drizzle, 810, floor 1 |
| 6 | Doctor Drizzle, 810, floor 1 | same |

A big boss hit (coeff 2.0) on a typical new hero by levels under the boss (BossMath.newHeroHit's 30% cap from 8 under,
checked and kept): a level 15 boss 21% on its own level, 26% 4 under, 31% 7 under, 30% from 8; a level 30 boss 22 / 25 /
29 / 30% (no cliff at the cap with typical gear). Pay: a level 3 at a level 10 boss and a level 5, 8 or 12 beside five
level 30s all reach "participant" (paid in full at the boss's level, its gear roll), never the 25% floor.

Incident spawns round heroes standing in a live world boss's arena (IncidentSpots.find as the spawner places them, 60
draws an arena), inside the arena plus 60 studs, before > after fix 2: Rustjaw 83% > 0, the Storm Colossus 78% > 0, the
Swarm Queen 75% > 0, Doctor Drizzle 80% > 0, the Quarry Titan 78% > 0, the Lumen Maw 57% > 0 (10 to 26 of 60 spots stay
clear farther out).

A nemesis ambush (6 ring robots and the nemesis) on a hero walking past, seconds to down it, before > after fix 3: a
level 3 by a level 40's 2 > 6 s (its own level's ambush 9; the level 40 owner 72, unchanged); a level 5 by a level 25's
3 > 6 (8); a level 8 by a level 30's 3 > 6 (8).

Moving at level 1 (each pick's top speed at rank 0 > rank 5): Flight 120 > 148 (81%), Super-speed 110 > 135 (81%),
Leaping 177 > 213 (83%), Acrobat 78 > 86 (91%), Swing 120 > 135 (89%): a new hero keeps up with a trained friend, every
pick beats a plain sprint by far and reaches a roof (Leaping's 90 apex and bounds, the Acrobat's crawl, Super-speed's wall
run, Swing's zips, Flight). PvP: no hero under level 10 can flag or is ever forced in the Crater however long it stays.
The first solo Downed in the city: 4 s (pass 38).

| # | Found | Fix | Test |
|---|-------|-----|------|
| 1 | A new account's promised first world boss was whichever came next: 3 of the 7 turns brought one far off (the Lumen Maw or the Quarry Titan 1,650 studs out in the Old Quarry among level 20 incidents, the Leviathan Engine 3,280 out over the Trench), against a level 5 about 7:40 after the prologue; pass 25 left it for nate | The promise brings a boss that fights within `Config.Boss.schedule.firstNear` 1,200 studs of the plaza: the next in turn when it does, else the first one after it that does (BossMath.firstNear, BossService's `firstOverride`), chosen only before the 60 s banner names it; the turn is kept, so the far boss comes right after (NATE TO TUNE) | #0e #1 |
| 2 | Every hero at a world boss kept its 2 incidents within 300 studs, so 57-83% of their spawns came down inside the boss's arena (its squads in the boss's telegraphs, at the area's floor: level 20 robots at the Old Quarry beside a level 5's first boss), and a random event could centre on a hero at the fight | No incident spawns inside a live boss's arena plus `Config.Incidents.spawner.bossPad` 60 studs (BossMath.inArenas on EnemyService.bossArenas, as pass 44's sea robots), and an event never centres on a hero there (NATE TO TUNE) | #0f #2 |
| 3 | A nemesis ambush in the open city (from level 8) fought every hero near it at its owner's level: a level 3 walking past a level 40's was downed in about 2 s by its ring and its body, and its signature areas hit in full (pass 42's gap rule covered incidents and contracts only) | Its robots (the ring, summons, drones, the nemesis) and its signatures fight a hero more than `Incidents.newHero.gap` 4 levels under them as robots 4 levels over that hero, never under the zone floor where it came down (Formulas.gapLevel, EnemyService.capGap, NemesisService.gapRule); its owner and anyone near its level meet it as before | #0g #3 |

Checked and kept: every starter kit at levels 1 to 5 (no path whiffs: each has a damaging skill or a basic that lands, the
weakest a control kit); the prologue's fight length and its telegraphs; the first street robots and every early incident
alone; gap rules for every robot a new hero meets beside higher heroes (incidents, contracts, events, boss hits); boss
pay and tiers for new heroes; the 30% new-hero boss cap (no cliff at 8 levels); world bosses summon no robots; no fall,
collapse or rubble damage on heroes; another hero's skills, throws, knocks and pulls reach a new hero only through PvP's
flag rules (level 10); the revive and respawn graces; mobility at rank 0; the Awakening is open from the prologue's fight
(30-38 s of fighting Skylance alone fills it, 7 s in a street squad at 5 per pass 41).

Left for nate (not changed): (a) the zone floors are walls for a new hero who wanders: a level 1 at the farmland's
floor 12 is downed in about 6 s by its own incident's squad of four (4 s at the coast's 20), before the median kit can
clear it; the incident gap rule keeps the floor on purpose (pass 9 and 42: "the zone is meant to be dangerous"), nothing
warns before it, and a Flight or Leaping hero reaches the farmland in under a minute. (b) The Reality starter kit stays
the weakest at a third of Blade's damage (18.6 s to crack Skylance against 7.8; its toys are its strength: pass 25 left it
too); the Mystics' starters sit about a fifth under the other archetypes. (c) A new hero's respawn is its home safehouse
until it walks onto another pad (Config.World.safehouse.homeSafehouse, the spec): a level 3 downed in Old Town comes back
about 700 studs away (its incidents come round it again there).

NATE TO TUNE: `Boss.schedule.firstNear` 1,200; `Incidents.spawner.bossPad` 60; the nemesis gap rides `Incidents.newHero.gap` 4.

For Lane B (not changed): the incident marker could name its level or warn when it sits far over the hero (the farmland
and coast walls above); the 10-minute "rises in" alert can name a far boss that a new account's promise then swaps for a
near one (the 5-minute alert, the banner and the radar name the right one): check the toast reads well (4203); a level 3's
hits on a level 40's nemesis now show real numbers.

For Lane C: none in their areas (no touch, menu or budget change; the boss arena has fewer incident markers on the radar).

For pass 43 (pacing, not changed here): a new hero's first boss now always fights near the plaza, so first30_sim's
`BOSS_AWAY` 400 holds for the first boss (the far ones came later anyway); the promised boss pays at the server's level
without the rookie boost (pass 25's gap rule), unchanged.

## Forty-sixth pass (2026-11-27)

Why: parity between every power path (5 archetypes, 28 paths) at levels 15, 30 and 50 after all the balance passes
(13 the paths, 14 weapons, 16 borrows, 20 and 23 the robot and boss curve, 24 PvP, 27 robots, 33 bosses, 39 gear, 41
Awakening, 43 the power curve, 44 the Deep). Pass 13 compared each path only to its own archetype's median at 5, 15,
25 and 40 and never past 40, so the rank 5 capstones (50) and the archetypes against each other were never checked.
No new feature, no save change (ProfileSchema untouched). New: a pure sim in `tests/polish_pass46_test.luau` (#0;
`PARITY_REPORT=1` prints the tables, `PARITY_DEBUG=Set,Set` a path's loadouts and each skill's worth, `PARITY_TRY=
"Id.field=value"` a changed config) over balance_sim (pass 13's model: the real rows through AbilityRules.effective,
CastPlan, Formulas, GearMath; Sim.hero's typical build: ranks 2 / 3 / 5, gear Rare +2 / Epic +4 / Legendary +6, the
super from 20) and pvp_sim (pass 24). Each path at each level, against the median of the 28: single target on a street
robot (60 s, its best loadout), on a world boss (120 s, melee 80% or ranged 85% uptime, no holds), area damage on a
squad of 6, seconds a street squad of 6 (Enemies.mix weights, pass 27's 30 s EnemySim walk) takes to down it with the
loadout that keeps it up longest (Sim.survival now takes the fight's own window, 4 to 60 s, so a squad's few seconds
count each long cooldown about once; a minute is the default and every older test is unchanged), support in a squad
of 4 (heals and shields given, damage cut and damage buffs on 3 friends, marks on the foe their hits take, revives;
in friend-heroes' worth), mobility and control (Sim.mobility, Sim.control), seconds to beat a same-level flagged hero
(pass 24's band), and the Deep (CombatService's wetReaction on the rows: Storm's jump x1.5, Fire's blind and push,
Earth's silt once every 8 s, Tide x1.25 and x0.8 cooldowns). "Overall" is the fourth root of damage (single, boss and
crowd) squared x toughness x the better of support or control (at least 1). Studio checks 4250-4262.

After, each path's ratio to the roster median (pvp: quicker is higher; support: against the paths that give any;
the medians: single 816 / 2,123 / 5,473 a second, a squad downs the median hero in 16 / 23 / 36 s, PvP 11.8 / 11.9 /
12.3 s):

| Path | Single 15/30/50 | Crowd | Downed by a squad | Support | Control | PvP | Deep | Overall |
|---|---|---|---|---|---|---|---|---|
| Volt | 1.12 / 1.09 / 1.06 | 0.99 / 1.23 / 1.14 | 0.55 / 0.53 / 0.42 | 0 / 0 / 0.38 | 0.36 / 1.29 / 1.37 | 1.01 / 1.00 / 0.99 | 0.76 / 0.78 / 0.68 | 0.90 / 0.94 / 0.87 |
| Frost | 1.18 / 1.04 / 0.90 | 0.76 / 0.74 / 0.73 | 0.69 / 0.63 / 0.63 | 0 / 0.07 / 0.09 | 3.64 / 2.69 / 2.22 | 1.09 / 0.96 / 0.99 | 0.80 / 0.74 / 0.71 | 1.09 / 0.97 / 0.90 |
| Fire | 1.19 / 1.19 / 1.01 | 1.26 / 1.25 / 0.91 | 0.77 / 0.66 / 0.51 | 0 / 0 / 0.95 | 0 / 0.06 / 0.72 | 1.08 / 1.33 / 1.03 | 0.97 / 0.90 / 0.70 | 1.04 / 0.99 / 0.84 |
| Earth | 0.89 / 0.88 / 0.96 | 0.96 / 0.99 / 1.06 | 0.97 / 0.73 / 0.87 | 0.52 / 0.96 / 0.88 | 3.28 / 2.90 / 2.09 | 0.83 / 0.93 / 0.96 | 1.05 / 0.91 / 1.03 | 1.11 / 1.00 / 1.05 |
| Tide | 1.07 / 1.07 / 1.08 | 0.56 / 0.76 / 0.99 | 1.46 / 2.06 / 2.73 | 1.41 / 2.34 / 2.40 | 1.06 / 1.09 / 1.02 | 1.11 / 1.14 / 1.01 | 1.43 / 2.00 / 2.30 | 1.07 / 1.29 / 1.47 |
| Nature | 1.16 / 1.22 / 1.13 | 0.85 / 0.99 / 0.77 | 0.90 / 0.79 / 0.92 | 2.04 / 3.10 / 3.90 | 1.77 / 1.45 / 1.48 | 1.12 / 1.44 / 1.24 | 0.94 / 0.93 / 0.93 | 1.09 / 1.16 / 1.16 |
| Sound | 0.93 / 0.91 / 0.88 | 1.01 / 1.01 / 0.97 | 0.79 / 0.68 / 0.60 | 0.16 / 0.23 / 0.39 | 1.85 / 1.40 / 1.30 | 0.90 / 0.96 / 0.83 | 0.87 / 0.81 / 0.75 | 1.00 / 0.92 / 0.87 |
| Magnet | 1.12 / 1.06 / 1.17 | 1.07 / 1.05 / 1.21 | 0.79 / 0.67 / 0.59 | 0.22 / 0.36 / 0.47 | 1.41 / 0.91 / 0.95 | 0.99 / 1.12 / 1.09 | 0.93 / 0.84 / 0.83 | 1.04 / 0.93 / 0.96 |
| Energy | 1.06 / 1.02 / 1.13 | 1.05 / 1.13 / 1.05 | 0.75 / 0.68 / 0.51 | 0 | 0.19 / 0.18 / 0.12 | 1.03 / 1.12 / 1.18 | 0.89 / 0.85 / 0.75 | 0.96 / 0.94 / 0.88 |
| Gale | 1.02 / 0.98 / 0.94 | 1.07 / 1.12 / 1.01 | 0.74 / 0.63 / 0.48 | 0.07 / 0.11 / 0.19 | 1.85 / 1.36 / 1.04 | 0.98 / 1.00 / 1.02 | 0.88 / 0.81 / 0.69 | 1.02 / 0.94 / 0.83 |
| Blade | 1.31 / 1.30 / 1.48 | 1.75 / 1.82 / 1.48 | 0.68 / 0.56 / 0.42 | 0 | 0.39 / 0.38 / 0.50 | 1.33 / 1.44 / 1.41 | 1.01 / 0.93 / 0.78 | 1.08 / 1.03 / 0.96 |
| Gunslinger | 1.43 / 1.56 / 1.59 | 1.33 / 1.31 / 1.55 | 0.57 / 0.43 / 0.33 | 0 | 0.55 / 0.53 / 0.57 | 1.02 / 0.86 / 0.84 | 0.89 / 0.78 / 0.72 | 1.04 / 0.98 / 0.95 |
| Gadgeteer | 1.00 / 1.07 / 1.31 | 0.42 / 0.47 / 0.54 | 0.92 / 1.54 / 1.61 | 2.83 / 4.03 / 4.14 | 0 / 0.07 / 0.15 | 1.04 / 1.14 / 1.31 | 0.77 / 1.04 / 1.16 | 0.97 / 1.20 / 1.33 |
| Shadow | 1.35 / 1.56 / 1.55 | 1.31 / 1.45 / 1.40 | 1.25 / 1.08 / 1.01 | 0 | 2.61 / 2.54 / 1.83 | 1.27 / 1.73 / 1.46 | 1.29 / 1.28 / 1.22 | 1.40 / 1.40 / 1.31 |
| Titan | 0.99 / 0.88 / 0.94 | 1.18 / 1.06 / 1.12 | 1.28 / 1.12 / 1.33 | 0.09 / 0.16 / 1.03 | 0.45 / 0.43 / 0.40 | 0.99 / 0.87 / 0.92 | 1.18 / 1.04 / 1.17 | 1.09 / 0.98 / 1.07 |
| Martial | 0.91 / 0.98 / 0.93 | 1.09 / 1.17 / 0.93 | 1.23 / 1.02 / 1.51 | 0 | 0.33 / 0.37 / 0.45 | 0.91 / 0.93 / 0.95 | 1.11 / 1.05 / 1.19 | 1.03 / 1.00 / 1.06 |
| Juggernaut | 0.74 / 0.69 / 0.69 | 1.02 / 0.93 / 0.87 | 1.43 / 1.56 / 1.37 | 0 | 0.50 / 0.49 / 0.59 | 0.80 / 0.87 / 0.95 | 1.11 / 1.12 / 1.03 | 0.99 / 0.97 / 0.93 |
| Beast | 0.90 / 0.94 / 0.91 | 1.01 / 1.03 / 0.88 | 1.57 / 1.86 / 2.51 | 0 | 1.20 / 1.21 / 1.34 | 1.04 / 1.21 / 1.21 | 1.22 / 1.35 / 1.50 | 1.10 / 1.15 / 1.22 |
| Pulse | 0.71 / 0.76 / 0.99 | 0.96 / 0.97 / 1.12 | 0.73 / 0.62 / 0.48 | 0 | 1.24 / 1.38 / 1.06 | 0.68 / 0.69 / 0.78 | 0.77 / 0.73 / 0.71 | 0.85 / 0.84 / 0.85 |
| Mind | 0.68 / 0.72 / 0.92 | 0.67 / 0.76 / 1.09 | 1.21 / 1.34 / 1.38 | 4.89 / 8.20 / 10.06 | 0.21 / 0.18 / 0.12 | 0.66 / 0.69 / 0.98 | 0.90 / 1.00 / 1.17 | 1.06 / 1.19 / 1.42 |
| Spirit | 0.73 / 0.74 / 0.78 | 0.97 / 0.94 / 0.89 | 1.56 / 1.52 / 1.78 | 2.23 / 3.67 / 4.39 | 0.09 / 0.06 / 0.18 | 0.85 / 0.84 / 0.76 | 1.14 / 1.12 / 1.22 | 1.10 / 1.16 / 1.23 |
| Light | 0.81 / 0.87 / 0.77 | 0.60 / 0.82 / 0.68 | 1.11 / 1.09 / 1.87 | 3.76 / 6.89 / 11.25 | 0.94 / 0.91 / 2.06 | 0.76 / 0.75 / 0.72 | 0.88 / 0.96 / 1.16 | 1.05 / 1.20 / 1.34 |
| Time | 0.81 / 0.93 / 1.03 | 0.74 / 0.95 / 1.14 | 1.06 / 1.08 / 0.99 | 0.59 / 1.00 / 1.00 | 1.71 / 1.32 / 0.98 | 0.64 / 0.66 / 0.64 | 0.90 / 1.01 / 1.04 | 0.97 / 1.02 / 1.02 |
| Dark | 0.82 / 0.96 / 0.96 | 0.60 / 0.67 / 0.92 | 0.98 / 0.98 / 1.64 | 0 | 3.95 / 3.46 / 2.67 | 0.74 / 1.39 / 1.22 | 0.83 / 0.89 / 1.24 | 1.03 / 1.08 / 1.26 |
| Reality | 0.82 / 0.80 / 0.92 | 0.91 / 0.93 / 0.98 | 1.02 / 0.94 / 0.85 | 0 | 3.94 / 3.40 / 2.79 | 0.79 / 0.87 / 0.84 | 0.94 / 0.90 / 0.90 | 1.11 / 1.05 / 1.06 |
| Colossus | 1.22 / 1.16 / 1.11 | 1.43 / 1.29 / 1.20 | 1.74 / 2.08 / 2.14 | 0 | 0.57 / 0.55 / 0.88 | 1.33 / 1.28 / 1.18 | 1.52 / 1.60 / 1.57 | 1.29 / 1.31 / 1.30 |
| Morph | 1.02 / 1.04 / 1.25 | 1.33 / 1.37 / 1.18 | 1.26 / 1.16 / 1.01 | 0 | 1.67 / 1.45 / 1.15 | 1.16 / 1.48 / 1.29 | 1.21 / 1.18 / 1.11 | 1.19 / 1.17 / 1.12 |
| Mimic | 1.00 / 1.06 / 1.16 | 0.90 / 0.93 / 0.84 | 1.64 / 1.49 / 1.17 | 0 | 0.46 / 0.50 / 0.64 | 1.07 / 1.36 / 1.24 | 1.25 / 1.22 / 1.07 | 1.11 / 1.10 / 1.06 |

(The world boss column follows single target within about 0.1 everywhere, a melee kit's 80% uptime a little under;
mobility is the travel picks' and every hero also has a mobility pick, so it is shown only in PARITY_REPORT.)

Before > after (only Light and Mind moved; every other path and every median unchanged):

| Level | Light overall | Light downed by a squad | Light support | Mind support |
| 15 | 1.02 > 1.05 | 1.11 | 3.10 > 3.76 | 4.71 > 4.89 |
| 30 | 1.17 > 1.20 | 1.09 | 5.75 > 6.89 | 7.98 > 8.20 |
| 50 | 1.50 > 1.34 | 2.62 > 1.87 | 14.09 > 11.25 | 9.79 > 10.06 |

PvP (seconds to beat a same-level typical flagged hero; pass 24's band 10-14 median, at least 5, at most 24): level 15
median 11.8, quickest 8.9 (Blade), slowest 18.5 (Time); 30 11.9, 6.9 (Shadow), 18.0 (Time); 50 12.3, 8.4 (Shadow),
19.3 (Time). Inside the band at every level; unchanged by this pass.

| 1 | Sanctuary's rank 5 capstone, Holy Ground (Light), heals `allyHeal` 0.03 a tick, and Sanctuary ticks every 0.25 s: 12% of max health a second, 36-48% a cast, while everyone inside is untouchable (resist 1). Healing Rain and Drone Buddy, the other heal fields, heal 3-6% a second at 1 s ticks. At 50 Light took a squad 2.62x the median to down and gave a squad 14.1 (Mind, the support path, 9.8); overall 1.50 | Holy Ground allyHeal 0.03 > 0.01 a tick (4% a second, 12-16% a cast); nothing below rank 5 changes. Light at 50: downed by a squad 2.62 > 1.87, support 14.09 > 11.25, overall 1.50 > 1.34 | #1 |
| 2 | A Mystic's heals and shields on friends are 25% stronger (Classes.Mystic.supportBonus: CombatService.supportMult on field heals, Soul Harvest's heals, shield and buff values), but a buff's `heal` on a friend skipped it: Radiant Heal (Light) and Psychic Link (Mind), the two Mystic heals on friends, healed them at the caster's own share | applyBuff's heal on a friend goes through supportMult; the caster's own heal unchanged. Light's support 3.10 > 3.76 at 15, 5.75 > 6.89 at 30; Mind's 4.71 > 4.89, 7.98 > 8.20, 9.79 > 10.06 | #2 |
| 3 | Nothing measured the paths against each other past level 40, or on a boss, a squad's few seconds, support, the Deep or PvP side by side | the parity sim and its bands (#0, #0a: overall 0.8-1.55 at 15, 30 and 50, damage 0.6+, no trap, a Mystic brings support or control, a Rogue's single target at the median, a Powerhouse at least median tough, a world boss 0.6+, PvP's band) and the kit checks (#0b, #0b2); Sim.survival and Sim.defence take an optional fight window | #0 #0a #0b #0b2 |

Kit checks (#0b):
- Rank-ups: rank 2 (+10% to the damage numbers, AbilityRules.RANKED: the spec's "2 +10% coeff") adds nothing to 41 of
  the 170 path skills, every buff, shield, heal, wall and travel skill with no damage (Overcharge, Ice Slide, Snow
  Wall, Glacier Armor, Brace, Rally Roar, Portal Gate, Zero Point, Healing Rain, Tide Mirror, Bullet Time, Hoverboard,
  Drone Buddy, Sky Step, Spirit Focus, Iron Hide, Challenge, Grow, Shrink, Psi Platform, Mind Shield, Psychic Link,
  Foresight, Guardian Rush, Soul Harvest, Light Rail, Radiant Heal, Sanctuary, Wild Mend, Savage Frenzy, Heartwood
  Bloom, Rewind, Quickening, Sonic Shield, Wild Wings, Many Arms, Robot Guise, Kinetic Sink, Hex Barrier, Burn Bright,
  Fair Wind): their rank 2 costs points and Credits for nothing. Ranks 3, 4 and 5 change something on every skill.
  A spec number: NATE TO TUNE (a).
- Skills in no best build on any axis at 15, 30 or 50: none (pass 13's one, Weightless, is a travel pick).
- Mods: 121 at 30 and 145 at 50 are never the better pick in the sim, but almost all are reach mods (Wide, Big,
  Long Reach, Far) the 6-robot squad at 6 studs cannot tell apart, or durations of looks; no mod is a clear trap the
  sim can see, so none changed. 28-55 more change nothing the sim measures (a super's Quick Charge against Wide,
  stuns on a boss). Studio 4258.
- Marks from different paths on one target multiply: Echo Pulse's expose (Sound) x Rust of Ages (Time) x Plate
  Ripper's strip (Magnet) x Frozen Moment's bank (Time) are separate books in CombatService, so one squad stacks x1.42
  at 15, x1.79 at 30 and x2.44 at 50 on a robot or a world boss's targets (expose +25% 100% up, rust +25% 100%, strip
  +30% 100%, stasis +50% 41% at 50). No cap exists to break: NATE TO TUNE (b).
- Guards from different paths on one friend: the three best (Light 42%, Fire's Shared Haze 38%, Earth's Sandstorm 36%
  at 50) leave a friend 23% of a squad's damage (36% at 30, 53% at 15); resists of one kind take the strongest, never
  stack (Status.apply), and mitigation, bark, resist, Anchor and Stand Firm multiply as before. Kept.
- A raised weak point (the War-Frame's back, 40 up, the phase 2 shield's 3 hits): every kit but Titan, Juggernaut,
  Beast and Colossus has a damaging move that reaches it from the ground; those four climb or fly to it with their
  mobility pick (Studio 4259). Every kit's basic counts a hit, so no kit is shut out of a shield phase; objectives
  break on damage, which follows single target (above).

Checked and kept (no change): pass 13's archetype bands (every path stays inside them; the after table is pass 13's
model at new levels and weights); world boss damage against single target (within 0.1, melee a little under: the
uptime by design); PvP's band at 15, 30 and 50; the Deep's reactions (Tide 1.43-2.30 there, pass 44's home-water edge;
the other 23 paths as on land); every Mystic brings support or control (Pulse's control 1.06-1.38, Time's 0.98-1.71
and support 0.59-1.0); Gadgeteer the Rogue with support and toughness (it pays in crowd 0.42-0.54); Mind the support
path (support 4.9-10.1, it pays in damage and control); the Powerhouse tanks (Juggernaut the lowest single target of the
roster, 0.69-0.74, pays with 1.37-1.56 toughness; inside pass 13's band).

NATE TO TUNE:
- (a) Rank 2 adds nothing to 41 skills (list above). Rank 2 could also raise a skill's heal, shield or buff value by
  10% (AbilityRules.RANKED: `heal`, `allyHeal`, `selfShield`, `allyShield`, a buff's `value`), a spec change.
- (b) Marks stack across paths to x2.44 at 50 (x1.79 at 30) on robots and world bosses' targets; the boss health
  curve (pass 20) is fitted to a squad without them. Marks of different kinds could take the strongest one, or the
  product could be capped (about x1.5).
- (c) The Rogue out-hits the Elemental at area damage: the Rogue's crowd median is 1.32 / 1.38 / 1.44 of the roster
  against the Elemental's 1.00 / 1.03 / 1.00 at 15 / 30 / 50 (Blade 1.48-1.82, Gunslinger 1.31-1.55), while the
  Elemental's role is "ranged and area damage". The frail Elementals sit lowest overall at 50 (Gale 0.83, Fire 0.84,
  Volt and Sound 0.87, Energy 0.88): damage at the median with the roster's least toughness (0.42-0.63). Archetype
  numbers (Classes damageMult, the sim's tight squad favours melee arcs), a design call.
- (d) Shadow (Trickster) is the top path at every level (overall 1.31-1.40: single 1.35-1.56, crowd 1.31-1.45, downed
  by a squad 1.01-1.25 where Blade and Gunslinger are 0.33-0.68, control 1.83-2.61, PvP quickest at 30 and 50 at
  6.9-8.4 s). At 15 it is 1.25+ in single, crowd and toughness together (pass 13's "best at everything" line, by this
  sim's toughness). Its toughness is Switcheroo's three swaps (each 1 s hidden and a 2.5 s decoy, about 94% decoy cover
  a cooldown) and Vanishing Act's 3 s cloak, the Trickster's identity, spread so no one number moves it: Switcheroo's
  decoy 2.5 > 1.5 with its cloak 1 > 0.5 s left its toughness as it was and took only damage (overall 1.40 > 1.37 at 15,
  1.31 > 1.27 at 50). A kit call.
- (e) Colossus (Size) 1.29-1.31 overall (single 1.11-1.22, crowd 1.20-1.43, toughness 1.74-2.14, the Deep 1.5-1.6),
  above every Powerhouse in toughness and damage both: Grow's 30% mitigation and +45% power for 15 s and Shrink's 25 s
  of 30% evade are nate's numbers (pass 13 kept them).
- (f) Tide is an Elemental with the roster's top toughness at 30 and 50 (2.06 and 2.73, the Elemental median 0.6) from
  Healing Rain's self-heal (Heavy Rain 30% a cast), Tide Mirror's decoy and Bubble Prison's stun; overall 1.29-1.47. One
  number does not move it (Tide Mirror decoy 5 > 4: 2.73 > 2.48; Healing Rain 0.04 > 0.03: 2.49), so it is left whole.
- (g) Pulse (Space) is the lowest overall at 15 and 30 (0.84-0.85: single 0.71-0.99, toughness 0.48-0.73, PvP 0.68-0.78)
  but its Portal Gate (robot shots sent back out at robots, the sim credits nothing for it) is its guard; Studio 4257
  before any number moves.
- (h) Beast's toughness at 50 (2.51, Thick Hide's +25% mitigation on Wild Mend) and Light's at 50 after fix 1 (1.87) are
  the capstones' jumps from 30 (1.86 and 1.09).

For Lane B (not changed): (a) a skill card that shows rank 2 as "+10% damage" on the 41 skills above upgrades nothing
the player can see (LoadoutScreen's rank text); (b) Sanctuary's card, if it shows Holy Ground's heal, now reads 1% a
tick (4% a second); (c) Radiant Heal's and Psychic Link's cards show the heal on friends at the caster's share, now 25%
more on friends for a Mystic (as their shields already were).

For Lane C: none in their areas.

## Forty-seventh pass (2026-11-27)

Why: Lune runs the pure rules but never a Roblox service, remote, Instance or device, so a correctness review of the code
passes 31 to 45 added or changed (the 39 non-merge "Polish pass 31" to "Polish pass 45" commits on src from 19762251's
parent 12403a72), for what only Studio or a live server would hit. Lane B's and Lane C's commits left out. Read by hand,
plus the luau-lsp type check on the whole of src against the code before pass 31 (new errors only: all were table-union
and type-shape noise), a require-cycle scan of every Services module and shared module (each loop found goes through a
require inside a function), and every Config path the passes' new lines read (79 paths, aliases expanded) checked
against Config in Lune. No new feature, tuning number or save change (ProfileSchema untouched). Tests in
`tests/polish_pass47_test.luau` (`ONLY="Polish pass 47"`). Studio checks 4300-4306.

| # | Problem (what Studio or a live server would do) | Fix |
|---|---|---|
| 1 | Pass 39's Magnet Palm reach: each device lowers its rescue prompts from the server's 24 studs to its hero's own (12 without the perk) through CollectionService's added signal, which fires only for prompts added after the device starts. A hero without the perk who joined (or whose controllers started) beside a live rescue saw those citizens' prompts at 24, held one from 13 to 24 studs, and the server's Triggered check (12 + 4) refused it with nothing on screen; the perk watch only walked the tagged prompts when the perk changed | GadgetClient.init sets every RescuePrompt already tagged once at start, before the perk watch |
| 2 | Pass 45's promised near boss keeps the far boss's turn, but every fight's end promises again for any account on the server still at 0 bosses joined (and DataService.Loaded for every new joiner): on a live server, where some never-fought account is nearly always on, the next far boss (the Lumen Maw, the Leviathan Engine, the Quarry Titan: 3 of the 7) was skipped every time and the turn never moved again: replayed on the real order with one such account on, the Storm Colossus fought 27 of 28 fights (Rustjaw the other), the Swarm Queen, Doctor Drizzle and every far boss never | A turn is skipped at most once (`BossMath.firstNear`'s `skipped`, BossService's `skippedTurn` set as begin brings the near boss): the far boss comes next. Same replay: every boss comes (the Colossus 9, Drizzle 5, the rest 2-3 each; 8 far bosses in 28) |
| 3 | Pass 38 meant a Downed carrier to keep a Sunken Line commuter and deliver it only standing, but UnderwaterService gives a position to any hero alive, and a Downed hero is alive: it crawled to a cache and opened it, picked a commuter up and delivered one at the quay while Downed (SiteKit's citizens already wait) | No position (so no cache, pick-up or delivery) while Downed; the hold itself is kept (PvpRules.holdsCarry), let go at the defeat or a trip as before |

Checked and fine (no change):
- Roblox semantics: the rescue prompt's server distance is the perk's (today's fix c589a517) and the server check holds each hero to their own; only Enabled changes after (a property change replicates alone, so a device's lowered reach stays); PhaseClient's hidden prompts (reach 0) are left alone and restored to what the device set. Player attributes (Cloaked, Downed, InHq) replicate to every client, so PvpClient.aimTargets and WorldFx's Downed check read real values. SafehouseService.place yields (RequestStreamAroundAsync, the root's WaitForChild), so HqService.leave inside MissionService.enter and the prologue replay has the hero outside before the run reads its position. The spawnOverride chain (Opening, Mission, Hq, Visit) is wrapped in boot order with no overwrite and no side effects, so ownRespawn may call it every Downed send. Pass 37's heroInside clears its position list with task.defer, once a drone step.
- Leaving: DeathService's onLeaving (pass 38 #8) runs on DataService.Leaving, before HeroService removes the hero (the hero and its Downed row are still there); ContractService's `finished` and HqService's and VisitService's visits go on PlayerRemoving; SquadService's leave on disconnect starts the 5 s split grace (pass 42), pruned after 60 s on the next leave; MissionService's regroup and left-out toasts check `p.Parent`; IncidentService's held buildings (pass 37) are let go in finish, which every end takes (a win, a loss, a quiet replace, clearAll), and pins count holders, so two incidents or a side quest on one roof never let go of each other's.
- Nil and dead: BossService's out-of-reach check (pass 44) and every new HeroService.position read handle no body; PerkService skips a hero with no Humanoid; NemesisService's gap rule reads CityBuilder.world guarded; pass 34's goal marker falls back to the step's spot; pass 41's fight window and combo foe check read candidates that all carry an id and a place.
- Requires and fields: no new top-level require loop (NemesisService > CityBuilder, IncidentService > BuildingService, EventService > BossMath); EnemyService.bossArenas and FlagService.allyCheck are set before they are read and every reader guards nil; keyOf, POCKET_Y and DeepLayout are defined above the sea robots' options; the missions walk harness's new SafehouseService stubs (fighting, ownRespawn) match the real functions; callcheck 0.
- Cost at 30 players and 90 robots: the open Deep's sea robots (pass 44) run at Enemies.tickRate over wet heroes only (heroes x robots distance checks, about 2,700 at worst a tick) and their sweep clears only `ambient` robots; DeathService's helpNear walks the heroes for each Downed hero at 10 Hz; the incident goal's spot is one read a tick; the training meter (HqRules.meter) at 2 Hz a visit. SquadRules.splitAllies makes a pair key string on every allyCheck of two non-mates (each PvP hit and cast): small, left as found.
- Long servers: pass 38's revive Renown book and pass 42's squad helper ledger stay per user id for the server's life (a few small rows each); both are caps that must survive a rejoin, so they are kept.
- Remotes: no remote, schema or rate limit changed in these passes (IncidentUpdate's new x, y, z are server to client).

For Lane B: none new in their files (the "revived" toast past the cap, missionRefused and missionRegroup already read right).
For nate: with a never-fought account on the server, the far boss a promise skips comes one fight later, and the near boss it brought can come again soon after (the first near one after a far turn is often the Storm Colossus); the 6-minute promise is pass 25's.
