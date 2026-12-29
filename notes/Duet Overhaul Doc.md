# Capeline: full audit and overhaul (doc for Claude Duet)

Written 2026-12-25 and updated through 2026-12-29 (final pass 12-29 00:55Z) from nate's own messages in the Roblox Games project (22 to 29 Dec 2026), the project notes and this repo. It is self-contained: Duet cannot see that project, so everything nate asked for, approved or cut is here. Where something was only suggested to him and never approved, it is marked **PITCHED**; section 5 says which of those Duet settles itself and which need nate.

**Branch:** `claude/project-thread-sqowtx` in `nrodrigue2004/CapeLine`. It is the overhaul branch `claude/project-thread-v9rg83` (commit 75388aa3, from gaps156) plus this doc. **Duet's own work is on `claude/capeline-overhaul-if89fv`** (42 commits past this doc by 12-26: fight pass, bosses and giant robot, tone pass, grey 3x map with six new districts and every side quest re-placed); merge this branch into it for the 12-29 doc updates (doc and Everything Left only, no code). Newest build nate has is **gaps155**. Next build number **gaps157**, next Studio check number **4451**.

Read first: `CLAUDE.md`, `notes/Overhaul Plan.md` (12-24, older than the map, mobility, showdown and giant robot decisions below), `notes/Pre-release Audit.md`, `notes/Decisions.md`, `notes/Working Agreement.md`.

**Order between the games:** nate wants one game at a time, Slowdraw first, then Capeline.

---

## 1. nate's rules for this work
- **QUALITY BAR (nate, 2026-12-29):** "visual stuff need to look better like the ui, box spacing, etc. needs to be higher quality like those two games. our game has headstart with story and customization but our game needs to feel and play and look as good as theirs." = Capeline must feel, play and look as good as the rival games he named (read as Superhero Sim and Marvel's Spider-Man PS4; being confirmed with him). Story and customization are our head start. Plan in 3Q.
- **TONE (nate, 2026-12-29):** "our game needs to feel weighty and impacty like think of making a game about the boys and how raunchy that is, now take out all the gore. thats our game." = weighty, impactful, The Boys without the gore, with original characters only. Near all ages and no blood still stand. (Coordinator's reading, not nate's words: Roblox rules out sexual content and strong swearing, so the edge comes from attitude, dark humour, corrupt celebrity heroes and consequences.)
- **Main pillar:** get players and keep them. Near all ages, but **not kiddish**: a power fantasy where you really feel how much destruction your character causes. Fair, fluid and fun for everyone.
- **"Especially the kiddish part of Capeline"** is the top priority.
- **Audit every aspect:** gameplay, currency, combat, PvP, camera, bugs, online, quests, cutscenes, animations, UI, 3D models, particles, effects, sound, "literally everything". Improve, add or remove where it helps.
- **Quality:** senior engineer and senior designer level thinking. nate wanted Opus 5.6 at high effort.
- **ONE build at the end**, with ONE exception: a feel-test build after step 3 of 3O (nate picked "Character first, one feel test", 12-29). No other partial builds. **Before and after pictures** along the way. **Don't break anything.**
- **PC and mobile** fully work, UI uncluttered on both, edge cases on both, controller too. Touch controls for every move, QTE and menu.
- **Extras he approved (12-23):** first 5 minutes, nearly empty and full servers (30 players), cheaters, saves, controller, drop-off tracking, **every purchase works correctly**.
- **Check before building:** some approved ideas may already exist. Check the code first and improve what is there instead of building it twice.
- **No holding content back for updates** (12-25: "I don't wanna hear no update bs"). The whole 3x map ships in one drop.
- Standing rules (CLAUDE.md and project notes): faces, hair, facial hair and eyes come from the Roblox catalog; robots look humanoid, metal only shows when damaged; no blood ever (light bursts, sparks, metal); original characters and powers; nothing sold changes stats; downloads allowed with licences noted in `notes/Tools.md`; never spend money or publish without nate. Every new ask goes into `handoff/Everything Left.md` the same turn, in his words, with a status. Never edit nate's docs; spec changes go in `notes/Decisions.md`.

## 2. Already done in code (not in any build, not seen in Studio)
- **gaps156 WIP:** "ferocious" hit sound layers, and impact sounds when you hit walls, ground and street objects. nate (12-22): impact sounds on objects and buildings only; **misses should NOT make impact sounds**. Also: side quest incident steps start and mark their incident; this likely fixes the side quest a friend found broken (**Fan Mail**: the "stop the attack" step never started). Summit towers kitted.
- **Overhaul (12-24):** 28 childish side quests benched in `Config.SideQuests.bench` (sheep show, puppet show, sweet shop...), by id, reversible. Givers don't stand, Rogues File drops their pages, AutoTest skips them. **NOT TESTED.** nate was told on 12-24 and didn't object; new side quests are meant to replace them (section 3F).
- **Test baseline at gaps156** stopped at 9 of 24 shards: 1, 3, 4, 6, 8 pass; 2 and 7 never finished (Lune froze); 5 has 11 failures in "H8: weekly episodes" (probably stale since Hero Pass season 1 moved to 2026-12-21; not checked); 9-24 not run.
- Earlier (gaps155, in nate's build): the Ceremony choice plays out on screen for both sides, clean chase hops, textured prologue debris. The prologue is now being rebuilt anyway (3C).

## 3. What's left: everything nate approved

### A. First: make the suite green with the bench
Update tests that count chains and pages (tests/rogues_test.luau, first30_test, side_content_test, park_sites_test, gaps122_test, polish_b_test, mission_qa_test, audit.luau, run.luau: search "chains"); check villain portraits still match their pages; lint, callcheck, place build. Look into shard 5 and run the rest. Use `tests/run.sh` (one Lune run at a time).

### B. Not kiddish (top priority)
nate (12-24): it feels kiddish because of **the cutscenes, the sound effects, the visual effects, the NPCs, maybe the city look**.
- From `notes/Overhaul Plan.md` (part of the approved audit): JuiceFx confetti, coin bursts, dazed stars, medal stamps and word pops become embers, dust and sparks; heavier sounds; shorter, darker cutscenes; adult voices; robot uniforms, trees and city palette muted; darken the lines of kept chains that read young (Wind-Up Lane, Fan Mail, Perfect Street); Rustjaw Prime and the other bosses' looks darkened.
- **Tone DECIDED (12-29), replacing the 12-24 pitch:** The Boys without the gore: weighty and impactful, raunchy in attitude, original characters, no blood, near all ages (see section 1). The details below were pitched on 12-24 and still fit as ways to get there: Cutscenes shorter, darker, lower camera, fewer lines, cut to gameplay mid-punch; heavy low hits with metal and concrete, a split second of quiet before the biggest; less glow, more dust, sparks, debris, smoke, cracks that stay; NPCs in normal clothes who talk like adults, dry jokes; muted grimy city, wet streets, stronger shadows, damage that sticks around.

### C. Prologue rebuild (approved 12-24 on a voice call: "Yeah, I'm fine with that change")
nate: "Entire prologue scene needs a lot of work." Rebuild, don't patch:
- The ceremony is already being torn apart in the first 5 seconds.
- You smash something big within about 20 seconds, with full powers for a moment.
- About 2 minutes total (was about 4).
- Real gameplay instead of a cutscene with taps (this replaces his November "cutscene with quick taps until the subway" ask).
- You rip Skylance's face open and there is metal underneath (first dismemberment moment).
- Ends with Crane blaming you on every screen in the city, then the title.

### D. Combat and interactive ideas
nate (12-24): "there should be more fun/interactive stuff", robot dismemberment "since they're robots", throwing your weapon. Approved: "These are all great ideas", then "Mostly good ideas... I think we already have some" (check the code first).
- Robot dismemberment.
- Rip and use: tear off a robot's arm and beat the next one with it, or fire its arm cannon.
- Damaged robots keep coming: no legs means it crawls at you, no head means it swings blind.
- Grab anyone: throw them through a window, slam them into a car, drag them along a wall while flying.
- City as a weapon: swing lampposts, throw cars, drop a billboard on a crowd.
- Finishers that use what's nearby (a wall, a car, a ledge each gives a different one).
- Weapon throw.
- Power clash: two big attacks meet, both mash, loser goes through a building.
- Air juggling: launch someone, fly up after them, spike them into the street.
- Team-up moves: a friend throws you at a boss like a missile.
- Climb the giants and rip pieces off while they try to shake you.
- Skin tears off: robots look human until the fight peels them down to metal, more with every hit.
- People react: crowds film, cheer or run depending on what you've done.
- Already in the game per the 12-24 read (improve only): throwing cars, props and wrecks; grabbing and slamming robots; takedowns; robot shells breaking to metal; team combos; fleeing citizens.

Also approved 12-23 ("i like all the ideas"):
- **60 s rampage timer:** wreck as much as possible, damage total in dollars, leaderboard. Also the store hook (12-24): lead with "wreck the city for cash", better with friends.
- **Escalating response:** the more you destroy, the bigger what they send after you, up to a boss.
- **Bigger scale moments:** throw a bus, punch someone through three buildings, level a skyscraper (check which work, make them hit harder).
- **Private servers** (nothing set up yet).

### E. Ragdoll (nate 12-24)
- **Players ragdoll ONLY when defeated**, never from hits mid-fight. The final hit decides how they fly.
- **Enemies and NPCs** knocked into a ragdoll **must get back up properly** and keep fighting unless defeated. Test they never stay stuck on the ground, in walls or on ledges.
- PITCHED: limit the ragdoll count on phones.

### F. Map: 3x bigger, whole map overhaul (nate 12-25)
nate: "way too small and kinda copy and paste. The large set piece areas just don't look great... map needs to be way bigger... with more variety." "All the set pieces are bad." "I want all the districts." "Map needs to be huge." "We'd probably have to add new side quests and maybe adjust some main quests." **"Let's do 3x our map."** He is scared it breaks main quests, side quests or anything else, so it must not.
- **Size: 3x the current map** (not 4x). Measure today's playable area first and record the target in Decisions.md.
- **All the districts:** downtown glass towers (for flying), cramped old town (rooftop chases), harbor with cranes and ships to wreck, factory zone, rich hillside, beach with a pier. Docks, Old Town and Coast already exist by name: rebuild them, don't duplicate. Factory zone and rich hillside are new.
- **Redo every set piece.** One big breakable landmark per district, good enough for a thumbnail.
- **Whole map in ONE drop.** No districts held back.
- **Not breaking quests (approved approach):** quests find places by name, not fixed positions; build one district at a time internally; after each district, an automated check that every main and side quest spot is reachable, spawns and can finish; main missions get full Studio playthroughs (on nate's Studio test list).
- **New side quests** in the districts, replacing the 28 benched ones (e.g. a smuggling ship at the harbor, a hillside mansion break-in: PITCHED examples). Adjust main quests to fit. PITCHED: the story moves through the districts one by one, big moments on the new set pieces.
- Bigger but not empty: crimes, fights and secrets in every district (PITCHED). Phones only load what's near (PITCHED, needed for speed). Faster travel between visited districts (PITCHED).
- **Grey 3x map: done by Duet 12-25** (4,800 to 8,400 studs a side, 3.06x area; six new districts Midtown, Old Quarter, Harbor, Ironworks, Crestline, Boardwalk; side quests re-placed and checked by tests/overhaul_map_test.luau). With the character-first order (3O), keep tuning street widths, building gaps and size against how swinging and flying feel before detail goes in. **No test place and no waiting for nate to check the size** (nate 12-25: "No I don't want test map"); keep going, and he sees it in the one build at the end. Before and after pictures along the way are still wanted.

### G. Mobility rework (nate 12-25)
"The mobility might need a rework too with this change." Swinging feels worst: do it first. "I think they could all be polished."
- **Swinging (approved 12-25, "Love it"):** the line uses a building when one is close and **grabs the air when there isn't** (never drop out over a park, water or a wide street); each swing builds on the last, up to about flying speed; a timed release launches you well above the rooftops (a bad one still gives some height); a few good swings take you from the street to a skyscraper top; a mid-swing line yank for a boost. **Test: a swinger can race a flyer across the city and have a real shot at winning.** nate's diagnosis: swinging doesn't get you high enough or fast enough.
- **Every other type gets its own feel-good moves too** (nate 12-29: "the other mobilites need to have feel good stuff like that too"). **Signature moves, all APPROVED** (leap from his own words; the rest on the decision card "Add all of them", 12-29 00:51Z). Original look and animations only, no copied character:
  - **Leap: targeted jumps** ("think of the incredible hulk"): aim at a spot, rooftop, robot or the plane and land there, with heavy weight and a big impact. Design detail the coordinator suggested (fits the approved move): hold to charge with a landing marker; the street craters and cars bounce on takeoff; a landing shockwave throws robots and cars, and landing on an enemy drives them into the ground; jump again right on landing to go further; miss a roof and you slam into the wall, dig in and launch off it.
  - **Flight:** a sonic boom that shatters windows, and skimming the street so cars drag behind you.
  - **Super-speed:** the world slows down around you at top speed, so you can weave through traffic and grab people before a blast. **The slow-mo is only on your own screen** (other players can't be slowed): the server keeps real time, and your hero simply moves very fast.
  - **Swing:** slingshot off two buildings, or hook onto the plane (3L) and get towed.
  - **Acrobat:** bounce between walls, cars and enemies' heads without touching the ground, faster with each one.
  - Basic versions of some exist (Leap's landing slam `pound`, Flight's sonic boom): make those hit far harder, don't build them twice.
- **Feel to match (nate 12-29):** "the swinging and the wallruning feel so good on this and superhero sim". Use the rival's swinging and wall-running as the feel bar for ours (feel only; original look, animations and code). **Swing reference (nate 00:29Z): "literally just think of swinging off marvel spiderman ps4"** = the feel target for swinging (feel only; original look, animations and code, no copied character). Breakdown of that reference into behaviours (the coordinator's breakdown, not nate's words): hold one button to swing; speed builds from the dive at the bottom of the arc; release timing decides height versus distance; a quick forward line-pull to keep speed near rooftops; point launch (zip to a ledge or pole, then jump on contact to fling forward); swinging into a wall becomes a wall run with speed kept, and corners carry you round; dive for speed, then catch the swing late; camera pulls back and widens with speed and tilts into turns; tricks in the air. nate's approved rule still stands: the line grabs the air when no building is near.
- **All other types polished.** Duet's mobility rework (12-25) already added momentum for every pick, swing v2, per-pick tricks, city reactions and phone steering help; build on it. Further details (the coordinator's, fit the approved goals): speed builds the longer you move (wind, sonic boom, windows shake) and drops in fights; each type has its own long-distance trick (flyers dive, swingers slingshot, runners run up walls and across water); momentum kept through landing, jumping, turning; hard landings crack the street and knock robots over; all cross the city in about the same time; one button to go fast on phones.

### H. Cinematic and power fantasy (nate 12-25: "Whole game could be a bit more cinematic and like power fantasy type shit")
PITCHED details (nate raised no objection): weak robots break in one or two hits in crowds, elites and bosses stay hard; camera shakes, punches in and follows someone you sent through a building; slow-mo only for finishers and huge moments; hero entrances (drop in, ground cracks, cars bounce); windows rattle and car alarms go off as you pass; visible power growth (dent a car at level 1, throw it through a building at max).

### I. Bosses and difficulty (nate 12-23)
"Not a fan of a lot of the boss fights or the really big boss fight like the robot. The design and attacks are poop and it's super easy. Game is slightly too easy."
- **Overhaul the boss fights**, and make **the whole game slightly harder**; first minutes stay welcoming. Existing balance tests pin solo 90-150 s and crowd 60-120 s fights.
- **Giant robot redesign (approved 12-25: "Good ideas"):** it marches through the city stepping on cars and smashing buildings, and you must stop it before downtown; climb it and rip off the arm cannon, the shoulder launchers, then the chest plate, each removing one of its attacks; pick up the torn-off cannon and fire it back; 3 phases (march and stomp; damaged, faster, angry; crawling on one arm with the core exposed); readable big attacks (stomp shockwave you jump, beam that cuts through buildings, a grab that throws you across the city); finish by flying into its chest and blowing it up from inside; harder by dodging and picking the right part, not a health sponge; more players make it tougher. Overhaul Plan C: redesign Rustjaw Prime in `art/blender/bosses.py` (dark, rusted, hunched junk titan, molten core; keep rig segments, pivots and target spheres; at most 16,000 triangles).

### J. City showdowns and events (nate 12-25)
- **City showdowns approved:** heroes and villains fight over something big (a runaway train, a bank vault), giving the server a reason to meet up.
- nate: "this is a lot of live events for players so balance that." Told him: one big event at a time server-wide on a shared schedule; a showdown takes an existing event's slot; list every current event and cut or merge the weak ones; easy to skip, one small notice, never interrupts a mission or side quest.

### K. Audits still to do (all approved)
Every side quest and mission start to finish, cutscenes, animations, 3D models, particles, effects, sound, UI, PvP, camera, currency, purchases (all products), saves, cheating, empty and full servers, controller, phone speed, funnel and drop-off tracking, thumbnails and icon reworked to pop and look higher quality.

### L. Ideas from a rival game (nate, 2026-12-29, after playing Superhero Sim)
nate's words: "the side quests are like real life interactive shit that happens. the game feels way smoother, looks way more cinematic, powers look cooler. but i guess ours has better diversity and customization and a story. but i think we need to take some of these ideas. like a plane is flying around and i can literally just fly to it and enter. or grab it and destroy it. we need to think of a bunch more ideas."
Then: "the inside of the buildings have things in them when you break in."
- **His own example (wanted):** a plane flying around the city that you can fly to and enter, or grab and destroy.
- **His observations to act on:** their side quests are things that just happen in the world; theirs feels smoother, looks more cinematic, powers look cooler. Capeline's strengths to keep: diversity, customization, story. Smoothness, camera and power effects come first (fits 3G, 3H, 3K).
- **Building interiors:** today Capeline's city buildings are open shells (`Shared.Structure`: pillars, wall panels, floor slabs; a hole shows the floors behind it, nothing inside). Only separate rooms (mission pockets, HQs, hangout rooms) have furniture. nate noticed the rival's buildings have things inside when you break in. **Decided 12-29 (card "All filled, some special"): every building gets breakable furniture; key ones (bank, diner, gym, arcade and similar) get full rooms.** How: 3O step 6.
- **APPROVED (12-29, decision card "All twelve"): all 12** world events that start on their own, which heroes can save and villains can wreck or steal, turning into PvP without a menu: 1 passenger plane (land on it, walk in, fight hijackers, carry it down or rip a wing off); 2 news helicopter (follows chaos, puts you live on the city screens, pose for it or throw it); 3 cargo plane (tear the back open, loot rains down); 4 runaway train (stop it with your body or derail it); 5 armored truck chase (peel the door off, return or keep the cash); 6 collapsing crane (hold it up or swing it); 7 bridge snapping (hold it while friends pull cars off); 8 burning tower (carry people out before it falls); 9 prison break (heroes catch, villains recruit); 10 falling satellite (catch it together or steer it into a building); 11 cruise ship heading for the pier; 12 tanker fire (one spark takes out the block). All 12 ship in the same final build. Suggested internal order (not nate's): build one shared event system first, then the plane, train and armored truck, then the other nine on it. Must fit the event balance in 3J (one big event at a time).
- nate may add more notes while he plays; check `handoff/Everything Left.md` from 989.

### M. Player models (nate, 2026-12-29: "maybe our player models could look better too, especially larger ones idk.")
How bodies are made today: one blocky R15 hero body (`art/blender/hero.py`, `art/models/Hero.rbxm`); the 8 sets (Male/Female x Small, Medium, Large, Titan) have their own reshaped torso, arm and leg meshes from `art/blender/bodies.py` (`art/models/Bodies.rbxm`; head, hands and feet always shared), and every part is then scaled by `Config.Creator` build factors through `Shared.BodyShape` (Titan: 1.6 wide, 1.4 deep, limbs 1.5, head 0.9, 1.15 tall; Large 1.25 / 1.15 / 1.2 / 1.0 / 1.05). The collider never changes size. So large bodies are their own meshes, still blocky, stretched by those factors. nate then (00:27Z): "but they need to work with all the other powers/abilities/etc. i think the body shape" = it is the **body shape** of larger heroes that looks off, and any new shape must work with every power, ability, weapon, cape, gear piece, emote, animation and Morph/Mimic form. **Style DECIDED (nate 12-29 00:37Z):** "all of our bodies should look like roblox avatars but maybe added outlines like ur talking about idk", "like muscular ones", "superher comic book" = every body, all sizes, still reads as a Roblox avatar, with muscular, comic-book superhero definition and maybe outlines. Suggested way (the coordinator's, not nate's): keep the blocky R15 outline; carve muscle shapes into the torso, arm and leg meshes in `bodies.py`/`hero.py`; inked shading lines on the suits; more definition as the build gets bigger; Titan reshaped instead of stretched, with matching hands and feet. **Show nate a before/after picture of all 8 sets before the powers are fitted to them.** OPEN for nate: the coordinator suggested inked shading lines on the suits but no thick black outline round the whole body (it can look cartoony); nate said "maybe added outlines" and hasn't answered that.

### N. Feel targets, fluid movement, Arkham combat (nate, 2026-12-29)
The coordinator suggested a reference per system; nate answered "genius" and swapped none, so these are the **feel targets**. Take the feel only: looks, moves, animations, characters and code stay original.
| System | Feel target |
|---|---|
| Swing | Marvel's Spider-Man (PS4) (nate's own pick; breakdown in 3G) |
| Leap | The Incredible Hulk: Ultimate Destruction (targeted, heavy jumps, 3G) |
| Flight | Superman in the Man of Steel movie: speed and sonic booms |
| Super-speed | Quicksilver's slow-mo scenes in the X-Men films |
| Acrobat | Batman: Arkham mixed with Mirror's Edge |
| Punches and hits | Invincible, for the weight, with no blood |
| Destruction | Red Faction Guerrilla |
| City events | Superhero Sim (3L) |

nate also said: **"our combat can take ideas from arkham games too actually"** (approved: fold Arkham-style combat ideas into the combat overhaul) and **"our movement has to be 10x more fluid than it is now"** (approved goal for every mobility type and the base movement). He observed: "its like they're building their characters animations/movement/fluidity/combat and then building the game around it."
- Arkham ideas the coordinator suggested (fit his approved "take ideas from arkham"; nate judges them in the feel test): point at anyone and attack to glide to them, even across the street; a quick warning before a robot hit, then one button to counter (into a building, with powers); combos build up faster and stronger while you aren't hit, up to a big takedown; dodge or counter out of almost any swing; slow-mo and a camera push on the last enemy; **against real players the glide is shorter so it stays fair.** Every move should blend into the next: swing, wall run, leap, land, punch, all one motion.
- **APPROVED (12-29, decision card "Character first, one feel test"): character feel first.** Movement, animation, combat and camera feel come before map detail, events and content, so the rest is built around it. Order in 3O and section 6.

### O. How everything from 12-29 gets built (implementation plan, written 12-29 from Duet's branch `claude/capeline-overhaul-if89fv` at 20913f61)
nate asked: "how will we implement every thing i talked about with you ... with a senior level design/engineer/thought process/complexity."
**The step ORDER below is APPROVED** (nate picked "Character first, one feel test" on 12-29). **After step 3, nate gets ONE feel-test build** to play for about 10 minutes (moving and fighting; the rest may look unfinished). It is the single exception to one build at the end; fix what he finds before step 4. The goals inside each step are nate's (3G, 3L, 3M, 3N, tone). Details marked PITCHED are suggestions.

**Ground rules for every step**
- Server stays the judge of damage, cooldowns, speed and money. The client may *show* things early, never *decide* them. Every new remote goes through `Shared.Net`/`NetSchema` with a rate limit.
- Fair PvP: anything that makes you faster or more precise must also exist for the other side and pass `MoveCheck`; lag rewind stays `PosHistory` (30 Hz).
- Phones: every new effect, body or ragdoll is counted against `Config.Presets` budgets and `DebrisBudget`; target 30 FPS on a low phone, client memory under 1.2 GB. Every new control has a touch and gamepad path.
- 30 players: per-player work on the server stays O(players); new per-frame broadcasts use the existing batches (`EnemyBuffer`, attributes) instead of new remotes.
- Don't break powers or quests: run the full suite plus `tests/overhaul_map_test.luau`; every power path has a smoke test that casts each move on ground, in the air, swinging and wall-running.
- Before/after pictures or short clips of every visible change; anything only Studio proves goes on the Tasks.md Studio list from 4451.

**Step 1: movement and animation base** (3N "10x more fluid", feel targets)
- Today: ground walk, run, idle and jump are Roblox's stock Animate; `HeroAnimator` layers `Shared.HeroAnim` clips over it by writing Motor6D.Transform (action fade in 0.06 s, out 0.14 s, mode crossfade 0.2 s; 673 uploaded clips in `Config.AnimIds` via `Shared.AnimTracks`). No run starts or stops, turn leans or foot planting. Duet has rebuilt momentum, swing v2 and per-pick tricks in `MoveController`/`MoveMath`/`SwingMath` but only touched HeroAnimator lightly.
- Design: replace stock Animate with our own locomotion layer in HeroAnimator: a speed- and direction-driven blend (idle, walk, jog, run, sprint), start and stop clips, turn-in-place and lean from angular velocity, landing by fall speed, and foot planting (a light IK on the legs, like `RigMath` joints; PITCHED technique). Every mode change goes through one blend graph with per-pair transition times instead of fixed fades. Camera (`CameraController`, `CinemaPlan`): speed-scaled distance and FOV, tilt into turns, a soft lag so it never snaps; keep Duet's fight shots and phone steering help.
- Risks: other players' heroes must look the same (drive the blend from the replicated Move attribute and velocity, as today); bodies of every build (`BodyShape`) and Morph/Mimic forms must still fit the clips; phones: blend cost per visible hero, so far heroes drop to fewer layers.
- Done when: no stock Animate left; a recorded run-turn-stop-jump-land has no pose pop over 1 frame; every mobility mode enters and leaves through a blend; 30 heroes on screen stay within the phone frame budget.

**Step 2: combat** (Arkham ideas, Invincible weight)
- Today (`CombatClient`, `CombatService`, `AbilityRules`, `HitQuery`, `Config.Combat`): bolts, cones, punches and dashes are predicted; fields, beams, throws, walls, landings and combos only draw when the server's 10 Hz result arrives. Combo strings allow a 1.0 s gap (+0.3 s slack, `AbilityRules.comboClaim`). No input buffering for attacks (only weapon swaps queue) and no cancel windows. Soft and hard lock exist; phone/pad auto-aim snaps within 25 degrees and 60 studs. Duet added finishers, clashes, air combos, weapon and friend throws (FinisherService, ClashService, AirCombo, WeaponThrowService).
- Design: an input buffer (~0.2 s, PITCHED value) so a press during a move fires at the next cancel window; per-move cancel windows in data (`Config.Abilities`: startup, active, recovery, cancel-into dodge/next hit); Arkham-style free-flow targeting: the stick or mouse direction picks the next robot, and the hero closes the gap with a short lunge (server-checked like dashes); counter prompts on robot swings (the counter cue in the old Combat Camera Plan); instant local hit feedback (hitstop, flash, sound, shake) on contact with the predicted hit, while damage numbers and kills still wait for the server; draw the remaining move kinds locally too.
- Risks: PvP: the lunge and auto-target must not lock onto flagged players in a way they can't escape (free-flow targets robots first; PvP keeps the current rules); cheating: the server re-checks lunge distance and cancel timing (`MoveCheck` style budgets); feedback shown on a hit the server rejects must stay small (no damage number, no kill).
- Done when: a press made 150 ms early still fires; every move lists its windows in data and a test checks them; a crowd of 10 robots can be chained without stopping, by mouse, touch and gamepad; hit feedback appears within one frame of contact on the device.

**Step 3: impact and tone** (The Boys without the gore, Red Faction destruction)
- Files: `Juice`/`JuiceFx`, `FxLib`, `CombatFx`, `Shared.FxTone` and `Config.Grime` (Duet's tone pass), `Config.Audio`, `ImpactRules`/`ImpactService`, `BuildingFx`, `CraterRules`, cutscenes in `CinemaPlan`/`StoryHud`, NPC lines.
- Design: hitstop and screen weight scaled by hit size; heavy layered sounds; debris and dust that stay; attitude in writing (dark humour, corrupt celebrity heroes, consequences: coordinator's reading). Check what Duet's tone pass already changed before redoing it.
- Done when: before/after clips of light, heavy and super hits; no confetti, stars or cartoon pops left; lines reviewed against the tone.

**Step 4: every mobility and power up to that level** (3G, 3N)
- Swing to the Spider-Man PS4 feel breakdown in 3G (on top of Duet's swing v2), plus its signature move (slingshot, tow off the plane); leap with targeted Hulk-style jumps; flight with Man of Steel speed and its sonic boom and street skim; super-speed with its own-screen slow-mo (server in real time, `MoveCheck` caps for the speed); acrobat Arkham + Mirror's Edge with the chain bounce; wall-running to the Superhero Sim feel. All five signature moves in 3G are approved. Then each of the 28 power paths gets the step 1-3 animation, cancel and impact treatment.
- Risks: travel speeds and `MoveCheck` caps must rise together or honest players get pulled back; PvP chase balance between picks; phones get simple inputs (one hold to swing, tap to target a leap).
- Done when: the swinger vs flyer race test from 3G passes; each pick's approved signature move works on the 3x map on PC, phone and gamepad, and super-speed's slow-mo never changes another player's time; every power path's smoke test passes in every mode.

**Step 5: bodies** (3M; style decided 12-29: Roblox avatar look, muscular comic-book definition, all sizes)
- Today: own blocky meshes per set from `art/blender/bodies.py`, stretched by `BodyShape` factors; collider never changes.
- Design: per 3M, all 8 sets get muscle definition (more on bigger builds) and maybe inked outlines; reshape the Large and Titan sets (and any new clips they need) so they read heavy, keeping the R15 joints, attachments and collider so every power, weapon, cape, gear piece, emote and form still fits.
- **Refit every gear piece** to the new bodies (nate 12-29: "would have to fix gear prolly but its ok"): suits' Shirt/Pants overlays, capes, masks and helmets, gloves, boots, coats, belts, shoulders, backs, hats, hair, eyes and trinkets (the `art/blender/*.py` and `art/clothes/*.py` sets), weapons' grips and holds.
- Done when: front/side pictures of all 8 sets before and after; a test equips every gear piece, kit and weapon on every set with nothing floating or clipping past limits.

**Step 6: interiors and world events** (3L)
- **Interiors** (nate 12-29: "how could we do the furniture but not make it laggy"; **DECIDED on his card "All filled, some special": every building gets breakable furniture, and key ones (bank, diner, gym, arcade and similar) get full rooms** that give a reason to break in). Today: open shells in `Shared.Structure` (storeys of corner pillars, wall panels and floor slabs, no inner walls; at most 256 pieces a building, one bit a piece in `BuildingState` diffs and snapshots). Design (the coordinator's, PITCHED):
  - Intact windows show a room image (a decal or SurfaceGui per window panel) until a wall panel opens; nothing 3D is inside a sealed building.
  - When a panel opens, the device builds only the storey (and part of the floor) visible through it, on the client, from a fixed seed per building id and storey (`Rng`, like `CityKit`'s seeded picks), so every player sees the same layout without the server sending it. Since Structure has no inner walls, "rooms" are zones of a storey's slab: the layout must also add light partition walls (client-only, breakable, not part of the Structure grid, so they never change supports or HP).
  - About 40 shared meshes (desks, chairs, shelves, sofas, beds, counters, vending machines, plants, screens, lamps), one Blender script like the other kits, recoloured per building kind; anchored, CanCollide off for small items and CanQuery for hits, no physics until hit; a hit swaps the piece for a few pooled chunks (`DebrisBudget`), then it stays broken.
  - Hard caps per device tier (`Config.Presets`): rooms built at once, pieces per room, chunks alive; far rooms are torn down; streaming (`StreamingEnabled`, target radius 600) already drops far buildings, so client interiors must be built and freed with their building, keyed to the same stream-in/out.
  - **Smashed stays smashed:** each building keeps a furniture bitset beside its piece bits (one bit per furniture slot of the seeded layout; e.g. 64 slots = 8 bytes), sent in the existing BuildingState diff/snapshot batches only after a piece is smashed; the server checks the hit is near (no trust in the client). A repair (drones) clears it with the walls. Cost: nothing for buildings nobody broke.
  - Server-side only what gameplay needs: vault cash, people to rescue, robots, quest props; these come from the server as today (SiteKit), never from the client layout.
  - Conflicts to handle: a storey that gives way or a full collapse must drop or hide its furniture at once (read `settle`'s result); pinned buildings (beacon hosts, side quest roofs) are shells and may still be filled; side quest and mission spots inside buildings must keep their clear space; robots' paths and `ray` line of sight ignore client furniture (fair in PvP: furniture never blocks shots differently on two screens, so it stays non-blocking for bullets, or the server must know it).
  - Key buildings (bank, diner, gym, arcade and similar) get hand-made full rooms (a kit per kind, still client-built and capped), with gameplay where it fits (vault cash on the server).
  - Done when: every building kind has a seeded layout and each key kind its full room; a low phone breaks into 5 buildings in a row with no frame drop below 30; two players see the same layout and the same smashed pieces; a collapse leaves no floating furniture.
- The plane (nate's own example): an aircraft on a flight path you can fly to, enter, grab or wreck; built on `Vehicles`/`VehiclePose` and the event scheduler (`EventPlan`, `Config.Events`) with one big event at a time (3J). All 12 events in 3L are approved; build them on one shared event system (spawn, flight or road path, save/wreck/steal outcomes for heroes and villains, rewards, cleanup), plane, train and armored truck first, then the other nine, all in the final build.
- Risks: part counts on phones; interiors must not block quest spots or robot paths; events never interrupt missions.
- Done when: all 12 events run start to finish on a 30-player server with bots on both sides, each with its hero and villain outcome; part budget per tile holds; a 30-player server runs an event without a frame drop on a low phone.

**Step 7b: barren moons** (see 3P). After the map is done.

**Step 7: map, quests and bosses on top**
- Duet already built the grey 3x map (six new districts, re-placed side quests checked in eight weeks), climbing the giants (TitanService), the giant robot redesign and the boss and difficulty pass. Finish district detail, set pieces, new side quests, main quest adjustments and bosses on the new feel, then the full audits in 3K and the one build.
- Done when: section 7 checks pass and nate gets one build.

### P. Barren destructible moons (nate, 2026-12-29)
nate: "we should add moon planets in the galaxy that are basically barren, but destructible. so shouldnt be too hard. how would we do the destruction. and i mean they should look decent texture, model, etc wise." **Approved:** barren, destructible moon-type planets that look good (textures, models). Planets were parked on 2026-11-21 (Everything Left 736, 795); only this barren kind is reopened. The alien planet Thalyx and the Act 2 city Ironmere stay parked.

**What exists (Duet's branch):** `Config.Space` (on = false), `Shared.SpaceLayout`, `SpaceService`, `SpaceClient`: the Orbit Gate over the Hero Hall roof, a spaceport, a 4 s entry, the Orbit Station at y 9000, sky spheres (Part balls, max 2048 radius), and **the moon Calder** as a **flat region far off the map** (zone at x 14000, 1,400 studs across, curves only visually), with its own sky, light and no weather, incidents or PvP. PLACEHOLDER ART (part-built). The 3x map reaches x 4,200, so the zones at plus or minus 14,000 are still clear. `CraterRules`/`CraterService` already dig Terrain bowls (ReadVoxels/WriteVoxels at 4-stud voxels), but only where Terrain exists (under water today; city ground is parts), with caps (per second, per cell, max live), craters never overlapping, and every crater healing by writing back the voxels it read.

**Design (the coordinator's approach, PITCHED), with corrections:**
- Each moon is Roblox Terrain (custom MaterialVariants for regolith, dark rock, ice, plus Blender rock, cliff and crater-rim meshes), on the existing flat zones that curve only visually. **Walk on a gently curved area, not round the whole sphere:** Roblox Humanoids, MoveMath, MoveCheck, ragdolls, robots and every power assume gravity straight down, so a true sphere would mean a custom gravity system through all of them. The curve is faked by the horizon, fog and the distant sphere.
- Hits carve Terrain on the server through a capped, batched queue (extend CraterService with a "moon" kind); Terrain edits replicate to every device by themselves, so the server sends nothing extra. Each device draws chunks, dust and slow, low-gravity debris.
- **Correction:** today's crater rules (no overlap, heal by writing back) don't fit a moon meant to be torn up: overlapping hits would be refused. Moons need cumulative damage with no per-crater heal, and a whole-moon reset instead: save the pristine moon as a `TerrainRegion` (`Terrain:CopyRegion`) once, and reform with `PasteRegion` in slices over several frames.
- (Needs nate, see section 5) Big enough damage reaches a glowing core and the moon breaks into large prebuilt pieces (meshes), then reforms later. **Correction:** players stand on it, so the break needs a warning, a cinematic and somewhere to put them (fling everyone into orbit, still flying), and it must be server-wide state like a boss phase; it should be a rare event, one at a time (3J).
- Costs: Terrain on a 1,400-stud moon at 4-stud voxels is fine for memory, but edits are the cost: cap voxels written per second server-wide, merge nearby hits into one write, and keep each write small (a few thousand voxels). Phones: streaming (target radius 600) already streams Terrain; low presets get fewer chunks and dust.
- 30 players: the write cap is server-wide, so 30 players breaking at once wait in the queue rather than spike the server; damage feedback is local and instant.
- **Same place vs separate server:** the code is built for the same place (Config.Places keeps ids for a later move). Recommend the same place for now: parties stay together, no teleport wait, the moon counts as part of the one world; move to a separate place only if memory on phones fails the budget.
- Done when: 30 players carve a moon for 5 minutes with server heartbeat steady and a low phone at 30 FPS; the core break and reform run start to finish; before/after pictures of the moon look; turning `Config.Space.on` on breaks no city test.

### Q. Visual quality: UI, HUD, lighting, city look (nate, 2026-12-29; plan PITCHED)
nate's ask is in section 1 (quality bar). **What exists:** `Ui/Kit` is already the one UI kit (Config.Ui colours, `Kit.font` Oswald since the 12-24 tone pass, body font GothamBold, corner 2, gaps, 56 px touch targets, safe areas, text and button size settings, ink outlines), and `tests/ui_audit.sh` draws 36 screens headless at 5 sizes (PC, Tablet, Phone, SmallPhone, TallPhone) into `notes/UI Audit.md`. Its last run found 21 Low issues: 8-10 px text in the creator ("Drag to turn", hair names) and gear list, and the Radar sitting under the Journal's tabs on every size. **But many screens bypass the kit:** raw `Color3.fromRGB` and fixed pixel sizes counted on Duet's branch: CinemaHud 249 raw colours, Hud 32 colours and 60 fixed offsets, GuideHud 27, LoadoutScreen 26 and 38 offsets, Toasts 17, WorldHud 13 and 33, PvpHud 8 and 32, Radar 10 and 22, MapScreen, GearScreen and RoguesPage 9-13 each. Those are the likeliest to look uneven (spacing, colour and size drifting screen to screen).
**Plan (the coordinator's, PITCHED):**
- One token set in Config.Ui/Kit for spacing (a 4/8 px scale), text sizes (a fixed type ramp), colours, corners, strokes and button styles; every screen uses it, no raw colours or pixel sizes left (a test greps for them in `src/client/Ui`).
- HUD cut to what's needed while moving or fighting (health, Focus/Awakening, the moves, the target); everything else fades in on demand. Phone layout from `TouchLayout`; nothing under a thumb.
- Every screen checked on phone and PC with before/after pictures (extend `tests/ui_audit.sh`; target 0 Low findings).
- Lighting, materials and city look: Lighting/atmosphere per time of day (WorldClient), Duet's `Config.Grime` and tone pass, city MaterialVariants (`art/city/materials.py`), shadows and post effects within phone presets; before/after pictures of the same spots.
- **Timing:** a first pass of the HUD and lighting lands **before the feel-test build** (3O step 3); every other screen and the full city look after it.
- Done when: 0 findings in the UI audit at all 5 sizes; no raw colours or offsets in Ui files; before/after sheets for every screen and 10 city spots; phone FPS unchanged.

## 4. Cut by nate (do not build)
- Boss signature tricks for every other boss, and boss drops/trophy parts (cut 12-25). The general boss overhaul and the giant robot stay.
- Flop button and best dive replay (Slowdraw ideas, cut 12-24).
- Releasing districts as updates; 4x map size (he chose 3x).
- Players ragdolling from hits mid-fight (only when defeated).
- Swing lines that only grab buildings (air grabs required).

## 5. What is still PITCHED or OPEN (final pass, 12-29)
Everything nate decided is marked APPROVED or DECIDED in its section. What's left splits in two.

**A. Technical choices Duet settles itself** (pick the best one, record it in Decisions.md; none changes what players get):
- Input-buffer length, cancel-window values, free-flow lunge range (shorter in PvP), blend times and foot-IK technique (3O steps 1-2).
- The UI token set, HUD trim and the order screens move onto it (3Q); lighting and material settings within phone presets.
- Interiors' technical design: room images in windows, client-built seeded layouts, ~40 shared meshes, furniture bitset in BuildingState diffs, caps per device tier (3O step 6).
- One shared event system and the build order inside step 6 (plane, train, armored truck first).
- Moons: Terrain plus MaterialVariants and meshes, a gently curved area instead of a sphere, the server-wide voxel write cap, CopyRegion/PasteRegion reset, same place (3P).
- Phone ragdoll limit (3E); how muscle is carved into the meshes (3M).
- Design details inside approved goals that nate will judge in the feel test or the final build: the Arkham details in 3N, the leap details in 3G, the cinematic list in 3H, the tone details in 3B, example side quests and the story route through the districts in 3F. Build them; show them in pictures and the feel test.

**B. Needs nate's answer** (changes what players get):
1. **"Those two games"** in his quality bar: Superhero Sim and Marvel's Spider-Man PS4? (being confirmed)
2. **Body outline:** inked shading lines only (coordinator's pick), or a full outline round each body as he floated ("maybe added outlines")?
3. **Moon core break:** should enough damage crack a whole moon apart (everyone flung into orbit, a rare server-wide event, then it reforms), or should moons only take craters?
4. Later, before ads (not part of the build): friend playtests and target numbers.

## 6. Build order (approved 12-29: character first, one feel test)
Steps 1-7 are section 3O; each step's design, risks and "done when" are there.
0. Section 3A: suite green with the bench. Keep what Duet already built (grey 3x map, fight pass, bosses, tone pass) working while the steps below change the base under it.
1. **Movement and animation base** (3O step 1).
2. **Combat** (3O step 2).
3. **Impact and tone** (3O step 3; also the not-kiddish items in 3B), plus the **first pass of HUD and lighting** (3Q).
4. **FEEL-TEST BUILD for nate** (about 10 minutes of moving and fighting). Fix what he reports before going on. This is the only build before the end.
5. **Every mobility and power** up to that level (3O step 4; swinging per 3G).
6. **Bodies** (3O step 5, 3M): all 8 sets, before/after picture to nate before fitting powers.
7. **Interiors and world events** (3O step 6, 3L), city showdowns and event balance (3J), rampage timer, escalating response, bigger scale moments, private servers (3D).
8. **Map, quests and bosses on top** (3O step 7): district detail and set pieces (3F), new side quests and main quest adjustments, prologue rebuild (3C), ragdoll and combat ideas finished (3D, 3E), bosses and difficulty (3I). Then the barren moons (3P, 3O step 7b).
9. PvP, camera, currency, purchases, saves, cheating, server sizes, controller, funnel, phone speed (3K).
10. UI on phone and PC (rest of 3Q: every screen on the token set, city look), thumbnails and icon.
11. Notes (Decisions.md, Tasks.md Studio list, Everything Left), lint, full suite, ONE final build with before and after pictures.

## 7. How to tell each part is done
- **Every part:** `tests/run.sh build/Capeline.rbxl` passes (one run at a time; `ONLY=` for targeted runs), `selene src tests` clean, `stylua src tests` (twice), `python3 tests/callcheck.py .`, luau-lsp type check on changed files, `rojo build default.project.json -o build/Capeline.rbxl` works. Studio-only proof goes on the Studio list in `notes/Tasks.md` from number 4451.
- **Map:** measured area is about 3x today's; the quest location check passes for every main and side quest after each district; main missions play through in Studio; a phone keeps its frame-rate target while crossing the city.
- **Swinging:** a test or recorded run shows street to skyscraper top in a few swings, air grabs over open ground, and a swinger finishing a cross-city race close to a flyer.
- **Prologue:** about 2 minutes; first big smash under ~20 s; no tap-only cutscene sections; Skylance face reveal and the Crane broadcast play; works on touch.
- **Ragdoll:** players never ragdoll before defeat; an automated test knocks robots into ground, walls and ledges and they always get up.
- **Giant robot:** each part ripped off removes its attack; 3 phases trigger; solo and crowd fights land in the pinned time windows; it isn't won by standing still.
- **Not kiddish:** before/after pictures of effects, UI stamps, NPCs, city and bosses; no confetti, stars or cartoon pops left; benched chains stay benched.
- **Events:** never more than one big event at a time; none interrupts a mission.
- **Purchases:** every product grants once and survives a rejoin.
- **Final:** one build file, nate plays it.
