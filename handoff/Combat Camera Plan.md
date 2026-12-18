# Fights: why they don't feel cinematic, and the plan (2026-12-16)

nate: "Feel like I need the fighting to be more cinematic" / "maybe we need to change the whole combat/camera system" / "it's not the effects it's the way the fights go down".

## How a street fight plays today (gaps115, from the code)
- Up to 6 robots attack one hero at the same time (Config.Enemies.caps.attackingOneHero = 6); a 7th circles 16 studs out. Their attacks overlap, so a fight is mostly mashing while getting hit from several sides at once, with no rhythm to read.
- Your basic attack and most skills fire where you aim. You stand and swing or shoot; nothing carries you from one robot to the next, so a fight looks like standing in a crowd.
- Blocking has a perfect-block riposte, but nothing invites it: no clear "now" cue tied to a robot's swing, so counters are rare.
- Robots go down mid-crowd; only elites, bosses and the last robot get a moment.
- The camera is Roblox's follow camera with small offsets (lock-on helps one target at a time).
- (The effects are already there: hit stop, slow-mo finishers, shake, push-ins. Not the problem, per nate.)

## The redesign: "freeflow" fights (the style of cinematic brawlers, our own version)
1. **Turns, not a pile-on.** One or two robots attack at a time; the rest circle, posture, shoot from range or line up. The next one steps in as one goes down. Brutes and elites take a turn alone.
2. **Readable cues.** Every melee swing shows a short cue (a flash over the robot's head, about 0.5 s before it lands). Tap BLOCK in that window and you counter: an automatic counter move into that robot, with a hit stop. Mobile: the BLOCK button flashes too.
3. **Strikes that travel.** A basic attack aimed at a robot within about 15 studs carries you to it (a quick lunge, checked by the server like a dash), so a combo flows from robot to robot across the group instead of swinging at air.
4. **Takedowns.** A robot that's dazed (from a counter, a combo ender or a stun) can be finished with a short takedown move. Big ones get a slow-mo shot.
5. **A fight camera.** While fighting, the camera frames the group rather than just your back. It pulls back for packs, comes closer for a duel, and swings to a side angle for counters, takedowns and supers before blending back.
6. **Pacing.** Squads arrive in two or three waves with a leader, and the last robot of a wave gets the slow-mo it already has.

Phones: the cue, counter and takedown work with the existing BLOCK and attack buttons (no new buttons), and the camera follows the Camera motion setting.

## nate's pick (2026-12-16 04:59Z "Yes that one"): the Storm-style duel
A lock-on camera tight on you and your target that circles the fight, the fight staged round the two fighters, dash in and dash out, camera cuts on big attacks and finishers.

### Several enemies
- One main target (auto locked when you attack); Tab, the stick flick or the cycle button switches; when it goes down the lock moves to the nearest robot.
- 3 or more robots round you: the camera pulls out to show the pack. Elites and bosses get the close duel framing.
- Weak robots take turns: at most 2 attack you at once, the rest circle and wait (robots only; never players).
- Supers cut in and catch the robots near you. Phones: tap LOCK, plus the cycle button.

### Online, PvP, robots and bots (build order, safest first)
1. The camera is client-side only: nothing it does reaches the server, so it can't desync or be exploited. (Built first, gaps116.)
2. Dash-in strikes: the device asks, the server checks distance, speed and line of sight like any dash (MoveGuard), and moves nothing it wouldn't allow a normal dash.
3. Turn-taking is a robot rule in EnemySim (server); players and bots are never held back.
4. Cinematic cuts and slow-mo play only on your own screen; they never freeze, lock or slow another player, and in PvP the victim keeps full control.

## What it changes
- EnemySim's attack cap and turn-taking (Config.Enemies.caps), robot melee cues, BlockService counters, CombatClient basic attacks (the lunge), a takedown move, and CameraController's fight mode.
- Balance: fewer robots hitting at once means less damage taken, so robot damage gets retuned (the balance tests pin it).
- About 3-4 batches. It touches every fight, so it waits for nate's yes, and the first batch would be turns + cues + counters, for him to play before the rest.
