# Capeline: everything left until it ships

Written 2026-11-19 from a read-only audit of build gaps7 (commit b977c7e) against these sources: the build spec (every section, including the Hero MMO features and Phases 2 to 4), the lore doc, the creator and weapons plan, the classes, mobility and underwater plan, notes/Tasks.md (its milestones, all 155 Studio lists and the placeholder list), the Launch Checklist, the Playtest Kit (42 checks), the Store Page, the Soft Launch Plan, Decisions, Current Progress, Open Calls, the Gap Check, nate's playtest notes, and a search of the code for placeholders and empty ids.

**Status key:** **Missing** = not built. **Partial** = some of it is built. **Built, unproven** = in the code but nobody has seen it work in Studio. **Needs nate** = only nate can do it or decide it. Lune tests passing does not mean it is visible in Studio, so nothing here counts as done until nate has seen it.

Line numbers run through the whole document, so you can say "do 1-20".

## Most important (nate's pillars)

"This game relies on physics, impact, weightiness, high quality effects and animations, variety, customization, and power fantasy aspects like destruction. These are so important." (nate, 2026-11-19)
Every line below is weighed by these first: **physics, impact, weightiness, high-quality effects and animations, variety, customization, power-fantasy destruction.**

**Totals:** 816 lines (690-740 added 2026-11-21: sections 29 and 30; 741-768 section 31, nate's 02:36Z and 02:46Z lists; 769-786 section 32 and 796-806 section 35, the hero coverage audit). Missing 161, Partial 106, Built but unproven in Studio 392, Needs nate 107, Deferred 1 (736, planets) (plus 1 ongoing pillar, 1 liked). 794-795 section 34.

## 1. nate's asks today (2026-11-19), in his words

nate played build gaps7 at 16:45 and sent more asks between 16:52 and 17:33. His words are in quotes. Everything here stays open until nate sees it work in Studio. Fixes for most of the 16:45 list are being worked on now and are not in any build yet.

1. **Built, needs Studio (stale entry, checked by Lane B 2026-11-22: fix-anims 2026-11-19: the Avatar Joint Upgrade root cause; see Decisions):** was Missing: "No attack/power animations visible", "that you said you did". When you cast or swing in Studio, nothing plays. Being fixed now; not in a build yet.
2. **Built, needs Studio (stale entry, checked by the missions lane 2026-11-22: Decisions fix-weapons MeshFix):** was Missing: "Weapons have floating pieces" (parts hanging away from the weapon and the hand). Being fixed now.
3. **Done (checked 2026-11-22, Lane B: Config.Creator.bodyStep = true, the BODY step is back; Studio still to confirm):** "Can't change body type/size/gender": bring back the creator's body step (Male or Female, Small to Titan, 5 heights). It is switched off today; nate reversed his 11-17 call.
4. **Done (checked 2026-11-22, Lane B: Shared.FlowPlan since 2026-11-19 fix-flow: exposition comic page, then creator, then prologue):** The flow must be "exposition -> creator -> prologue". Today the prologue runs while you are still in the creator.
5. **Done (checked 2026-11-22, Lane B: leap, chase and descend are a cinematic with QTE prompts since 2026-11-19 fix-flow; gaps31 made Skylance a three-phase boss fight):** The Skylance rooftop chase must be a "cutscene with QTEs until the fight". Today "he could just kill her" early.
6. **Built, needs Studio (stale entry, checked by Lane B 2026-11-22: fix-carry 2026-11-19: held in the hands, telekinesis floats; see Decisions):** was Missing: "Carried objects must be held in hands". Telekinesis paths float them, which is right only for those paths (give it a clear glow).
7. **Built, needs Studio (stale entry, checked by Lane B 2026-11-22: fix-flow 2026-11-19: GO TO THE STAGE fast travels; see Decisions):** was Missing: "Go to the stage button does nothing."
8. **Built, needs Studio (stale entry, checked by Lane B 2026-11-22: fix-hud 2026-11-19: every popup has X, tap, Backspace and a life; pt-ui one queue; see Decisions):** was Missing: "Popups need dismissing": every popup needs a close button or a tap, and a timeout.
9. **Built, needs Studio (stale entry, checked by Lane B 2026-11-22: fix-hud 2026-11-19: the boss bar shows only near the fight (Config.Boss); see Decisions):** was Missing: "Boss bar shows when far away." Show it only near the fight.
10. **Built, needs Studio (stale entry, checked by Lane B 2026-11-22: destroy-all 2026-11-20: fly through buildings; see Decisions):** was Missing: "Fly straight through buildings" ("power fantasy"), smashing through them.
11. **Built, needs Studio (stale entry, checked by the missions lane 2026-11-22: Decisions fix-destroy chunkCost 600 to 400):** was Missing: "Destruction a bit easier."
12. **Built, needs Studio (stale entry, checked by Lane B 2026-11-22: destroy-all 2026-11-20 and the 2026-11-21 real terrain damage; see Decisions):** was Missing: "MORE DESTRUCTION, everything destructible incl. silos and terrain": barns, farm props, outskirts houses, lamp posts, trees and craters in the ground. Today the outskirts only crack and nothing there collapses.
13. **Partial:** "Too many simple shapes." "Still too many simple shapes/textures." Many models exist, but nate still sees blocks and flat colours across the city, the props and the effects.
14. **Built, re-marked (Lane B 2026-11-23; the note below was stale):** car traffic (CityLife: cars drive the lanes, stop at lights, honk, flee fights and U-turn, get flung by big hits; heroes can surf them), weather (Config.Weather, WeatherFx, wet streets, lightning), pigeons and gulls that scatter, manhole steam, roof flags, news drones filming collapses, shop and lamp glow at night, smashed props that spray and spill, citizens that cheer or flinch, park life (ParkLife). Was: "MORE interactivity and a much more alive world." Some street and roof pieces react and citizens walk near the camera, but there is no car traffic, no weather and little that happens on its own.
15. **Built, needs Studio (stale entry, checked by Lane B 2026-11-22: lore pages since 2026-11-19, Config.Lore, LoreCard, the Journal's LORE tab, lore book meshes):** was Missing: "Lore books" and collectibles that explain the landmarks (for example the Crater), "since the game never tells you their lore". Today collections are items with no lore text.
16. **Built, needs Studio (stale entry, checked by the missions lane 2026-11-22: 5 ranks per mobility, 20 choice moves):** was Partial: "Mobility upgrades": nate sees none. One upgrade per mobility exists at level 10 or 12 (flight's faster boost, the damaging speed trail, the bigger ground pound, Acrobat's third jump) but nothing shows it. The class plan's other upgrades (sonic-boom dive, longer stamina, phase through robots, higher leaps, glides, double zip, slingshot) are missing.
17. **Done (gaps48, Lane B: incidents now split too: hero jobs for heroes, 7 Syndicate twins for villains, Raid Prep and Suspicious Hero for both; contracts 8 a side and the one-side chains from gaps47; the older chains already had per-side goals and lines):** Side quests and radiant quests "must be different for hero vs villain", and you only see your own side's. 9 of the 12 contract types are "both" today, and most incidents are shared with a different banner.
18. **Built, needs Studio (stale entry, checked by the missions lane 2026-11-22: fix-models, model_fit_test):** was Missing: "Many models are fine but misconfigured": pieces are not placed right. For example the Leviathan Engine's parts aren't placed properly, and it is "consistent across gear/weapons/etc." Needs a fit check of every imported model in Studio.
19. **Built, needs Studio (stale entry, checked by Lane B 2026-11-22: list-combat 2026-11-20, Everything Left 268-270; see Decisions):** was Missing: Billboard words are not lined up, and they "keep showing after the building is destroyed".
20. **Built, needs Studio (stale entry, checked by Lane B 2026-11-22: Config.Move stamina 100 to 200 (2026-11-19); see Decisions):** was Missing: The player should have "about double the stamina" (100 today, so 200).
21. **Built, needs Studio (stale entry, checked by Lane B 2026-11-22: list-combat 2026-11-20, Everything Left 247; see Decisions):** was Missing: The boss result card covers the phone's top buttons (found in the pt-ui pass, not fixed).
22. **Done (re-marked by Lane B 2026-11-23: the line has its energy-cord texture since list-combat, EL 393; Config.Move swing feel.texture, SwingFx):** Pick a texture for the swing line (it is a plain white line today).
23. **Done (re-marked by Lane B 2026-11-23: swingShoot, swingRelease and swingMiss are recorded clips in the World atlas, Config.AudioClips):** Pick sounds for swinging (shoot, release, miss). Today these are built-in Roblox click and whoosh sounds.
24. **Needs nate:** Tab opens both our squad list and Roblox's player list. Pick which one Tab should open.

Asked at 13:11 and built in gaps7 (in his words; still unproven in Studio):

25. **Built, unproven:** "Some buildings have no textures": fixed.
26. **Built, unproven:** Lock-on (soft and hard modes, a LOCK button and a lock camera that moves with the fight).
27. **Built, unproven:** "Omnidirectional movement, including while flying": move in any direction, including sideways and backwards while flying, gliding, swimming and locked on.
28. **Built, unproven:** "Strong knockback per move: send enemies flying through buildings."
29. **Built, unproven:** "Alt to block doesn't work": Block is on Q now.
30. **Built, unproven:** "Boss gets stuck between buildings: it should destroy buildings it runs into." Bosses no longer get stuck between buildings: Rustjaw smashes through, slides round pinned ones and leaps out if boxed in.
31. **Built, unproven:** "Bosses must be able to fight any power/mobility; flying + ranged cheeses most bosses." Bosses now fight fliers, hoverers and kiters: homing shots, column swats, leaps and tether pulls, and they enrage if you cheese them.
32. **Built, unproven:** "Too many popups at once": one popup line: at most 1 card and 2 toasts at once (1 on phones), quieter in fights, no offers during a fight.
33. **Built, unproven:** "Contest skipped card stays on screen": it closes on its own now.
34. **Built, unproven:** "Swinging must feel like Spider-Man": lines attach only to real walls and roof corners ahead of you, swing along the street, chain lines and zip up.
35. **Built, unproven:** "Downtown and Uptown larger" ("skyscraper fights are the fun"): Downtown is 980 x 1,120 studs and Uptown 750 x 750, with 56 and 29 towers.
36. **Built, unproven:** "Map more interactive, more detailed, higher quality, more textures, fewer simple shapes" (first round): street and roof pieces you can play with: bouncy awnings, water towers that fall, billboards, roof units, tower perches, news boxes and food carts.
37. **Built, unproven:** Ground-pound building smash (nate's idea 1, approved).
38. **Built, unproven:** Grab a robot and swing it as a weapon (nate's idea 2, approved).
39. **Built, unproven:** "Many weapons and customization pieces aren't modelled properly / don't sit on the player right": creator pieces and weapons refitted to Roblox's real blocky body. They were stretched by up to 1.43 times before.
40. **Built, unproven:** "Give 3 possible heroes to have": 3 free hero save slots, with slot 4 sold for Robux.
41. **Built, unproven:** "Animations for everything: player, NPCs, enemies, bosses" and "weapon and power animations... also mid-air/flying, some two-handed": robots, bosses, givers and citizens now have their own attack, hit, stagger and gesture moves (hand-made in code). This sits under the "animations don't show" problem above.

## 2. nate's earlier asks (2026-11-16 to the morning of 2026-11-19), in his words, still to be proven in Studio

42. **Partial:** "ALL models need a huge revamp, effects and abilities need a huge rehaul, the game must look good AND run well" (11-16). Much of the art has been remade; the effects are still part-built (see sections 7 and 19).
43. **Partial:** "I want all our assets with blender or at least most. It looks much higher quality." Most models are Blender now; the city's buildings, props and pockets are still partly plain parts.
44. **Built, re-marked (Lane B 2026-11-23):** the lighting pass is in (EL 854-858: Future lighting, time-of-day keys with dawn, golden hour, sunset and blue hour, bloom, grade, sun rays, atmosphere, skybox) and the city kit materials ship in the build (MaterialService Kit variants from Rojo). Was: Reference Blox Fruits for "its map, looks and feel" (inspired by, never copied). nate said Unity looked better "because of lighting/materials": a lighting and materials pass on the whole city is still open.
45. **Built, unproven:** "Destruction like Red Faction Guerrilla" (11-16): pillars, panels and storeys that fall.
46. **Built, unproven:** Robots "more humanoid, Terminator style", and the Trooper was "not humanoid enough": robots are now people on Roblox's body, and the metal shows only as they break.
47. **Built, needs Studio (stale entry, checked by the missions lane 2026-11-22: EnemyRenderer eyes glow):** was Partial: "Make the eyes look human before turning": with catalog faces now, check the robots still turn (glowing eyes) after their first wind-up.
48. **Built, unproven:** "Dont want enemies to get repetitive": 3 uniform versions per robot kind and 9 new robot types.
49. **Built, unproven:** "Very superhero but also anime oriented": a Comic or Anime style for effects and creator pieces, Awakening, and the Swordsman and Martial Artist paths.
50. **Built, unproven:** "Every character must be R15", in "the blocky version like r6".
51. **Built, unproven:** "I dont want the player to keep anything about their avatar. They wear our clothes, our gear, our accessories."
52. **Built, unproven:** Faces, hair, facial hair and eyes from the Roblox catalog only: "why do you keep creating faces, hair, and facial hair like roblox doesnt already have a shit ton... Eyes too."
53. **Built, unproven:** "Our game needs to be longer": level cap 50.
54. **Partial (gaps47, Lane B: 21 chains now, 5 new story chains with twists and their own villains; Lane B 2026-11-23: 34 chains with The Market Crash (Uptown's second district chain, Studio 1584) , The Grey Harbour (the Docks' second, Studio 1585) and The Sweet Shop War (Old Town's second, Studio 1587) Off the Air (Radio Hill's second, Studio 1589) The Lost Pets (the Suburbs' third, Studio 1590) The Gull Raids (the Coast's third, Studio 1592) The Crop Circles (the Farmland's third, Studio 1593) The Big Dig (the Old Quarry's third, Studio 1594) The Glow Reef (the Underwater district's third, Studio 1595) The Forgeries (Uptown's third, Studio 1596) The Lost Letters (Old Town's third, Studio 1597) The Firebug (Downtown's fourth, Studio 1598) The Kite Festival (Radio Hill's third, Studio 1599) The Bottle Maps (the Coast's fourth, Studio 2101) The County Fair (Farmland's fourth, Studio 2102) The Hollow Ghost (the Suburbs' fourth, Studio 2104) The Crystal Vein (the Old Quarry's fourth, Studio 2105) The Whale Song (the Underwater district's fourth, Studio 2106) The Lost Reel (Old Town's fourth, Studio 2107) The Sandcastle Contest (the Coast's fifth, Studio 2108) The Honey Heist (Farmland's fifth, Studio 2110) The Science Fair (the Suburbs' fifth, Studio 2111) The Stargazers (Radio Hill's fourth, Studio 2112) The Rock Concert (the Old Quarry's fifth, Studio 2113; the Rogues File grew to 256 bits for it) The Kelp Forest (the Underwater district's fifth, Studio 2114) The Seal Rescue (the Coast's sixth, Studio 2115) The Corn Maze (Farmland's sixth, Studio 2116) The Big Parade (Downtown's sixth, Studio 2117) The Puppet Show (Old Town's sixth, Studio 2118) The Surf Contest (the Coast's seventh, Studio 2121) The Night Market (the Coast's eighth, on the Zinc Wharf pier, Studio 2124) The Glass Sub (the Underwater district's sixth, Studio 2128) The Sheep Show (Farmland's seventh, Studio 2129) The Monster Truck Rally (the Old Quarry's sixth, Studio 2130) The Ice Rink (Farmland's eighth, a frozen pond, Studio 2131) and The Pearl Farm (the Underwater district's seventh, Studio 2133), The Pony Rescue (the Farmland district's ninth, Studio 2134) and The Climbing Club (the Old Quarry's seventh, Studio 2135), The Carousel (the city park's first, on a new park site kind, Studio 2139), The Wishing Fountain (the park's second, Wendell and Mortimer Mint, Studio 2140), The Summer Concert (the park's third, Olive and Prudence Prim, Studio 2142), The Chess Tables (the park's fourth, Greta and Lionel Gambit, Studio 2143), The Flower Show (the park's fifth, on the rink's apron, Poppy and Cyril Thorne, Studio 2145), The Paintball Cup (the Old Quarry's eighth, Becca and Major Splatt, Studio 2146): 75 chains; every district now has two or more):** "WAY more content, many real side quests (story quests, not chores)": 16 chains are built. The lore plan sized about 100 side quests (56 district, 20 character, 25 origin); count what's in and compare. **Lane B 2026-11-23 (Studio 1547):** The Curfew Bell, Old Town's own district chain (8 steps, both sides, the Bellman as its villain): 22 chains now. **Lane B 2026-11-23 (Studio 1548):** The Iron Tide, the Docks' own district chain (8 steps, both sides, the Harbourmaster as its villain): 23 chains now. **Lane B 2026-11-23 (Studio 1549):** The Glass Ghost, Uptown's own district chain (8 steps, both sides, the Architect as its villain): 24 chains now; every city district (Downtown, Uptown, the Docks, Old Town) has its own chain. **Lane B 2026-11-23 (Studio 1550):** The Perfect Street, the Suburbs' second district chain (Milo and the President): 25 chains with the missions lane's Gale Warning event. **Lane B 2026-11-23 (Studio 1551):** The Low Tide, the Coast's second district chain (Lifeguard Bree and the Beachcomber): 27 chains. **Lane B 2026-11-23 (Studio 1552):** The Blue Ribbon, Farmland's second district chain (Granny Odessa and the Seed Baron): 28 chains. **Lane B 2026-11-23 (Studio 1553):** The Last Train, Downtown's third district chain (Rico the busker and the Conductor): 29 chains. **Lane B 2026-11-23 (Studio 1554):** The Rockfall, the Old Quarry's second district chain (Hollis the blaster and the Surveyor): 30 chains. **Lane B 2026-11-23 (Studio 1555):** Fathom's Finds, the Underwater district's second chain (Juno the diver and the Salvage King): 31 chains. Next: more district chains (Old Quarry, Underwater, Downtown, Docks) toward the lore plan's 56.
55. **Built, unproven:** "More cinematic"; the old prologue "is a joke": the Ceremony prologue was remade with in-engine scenes, news and comic panels.
56. **Built, unproven:** Names "must sound like real orgs, not kiddish": the Vigil, the Dread Syndicate, Crane Industries.
57. **Built, unproven:** UI was "AI slop": comic restyle (nate: "i prefer comic").
58. **Built, unproven:** Vehicles "look like trash": remade.
59. **Built, unproven:** "Wayyy too much on screen" and unreliable buttons: decluttered.
60. **Built, needs Studio (missions lane, gaps69, with 204-206: every attack and power plays an uploaded animation track; Studio 1630-1639):** "Every attack/power needs a character animation" (11-18): still not visible in Studio (see section 1).
61. **Built, unproven:** "Prologue must be fully scripted (no world events/spawns during it)."
62. **Built, unproven:** "Creator needs rotate, Play/Done buttons flaky": drag to turn your hero, and the PLAY and DONE buttons now always answer.
63. **Built, unproven:** "More names and origins": more hero names (40 titles x 56 nouns) and 10 origins.
64. **Built, unproven:** Heroes, NPCs and robots on Roblox's own blocky body, with Roblox catalog faces and hair only (nate's hard rule).
65. **Built, unproven:** Our own clothes "don't fit / look right yet" (11-18): now uploaded as real Shirt and Pants on the Roblox body. Check them again.
66. **Built, unproven:** Catalog beards: 8 checked Roblox facial-hair items, free in the creator and worn by 15 of the cast.
67. **Built, unproven:** "Super-speed jump should keep momentum while holding jump."
68. **Built, unproven:** "Enemies walk through walls (subway fight)": robots stop at walls (the subway fight, every mission room, thin walls, fliers and shots).
69. **Built, unproven:** "Crane's prologue line must not reveal heroes are machine-made."
70. **Built, unproven:** Less on screen (details): SHOP, MAP, GEAR, POWERS and MENU on top and everything else in the MENU grid; buttons release on the right screen.
71. **Built, unproven:** Robots walk with Roblox's own idle, walk and run animations.
72. **Built, unproven:** Wheels roll and steer, and escort trucks drive.

## 3. Game flow and onboarding

73. **Built, unproven:** Main menu with Play, Create First (skips the intro for returning players) and Settings.
74. **Done (checked 2026-11-22, Lane B: the exposition comic page plays before the creator, FlowPlan):** A short intro story before the creator, in the order nate wants. Only the prologue exists today.
75. **Built, unproven:** Creator first: face, hair, suit, side, origin, mobility, powers and weapon.
76. **Built, unproven:** The Ceremony prologue: 13 beats, about 4 minutes. Crane's medal ceremony goes wrong, you are spotted, then a chase over 6 roofs and into the subway, the suit snaps on, you crack the fake's face, Lodestar rescues you, and it ends on Crane's billboard and the title.
77. **Built, unproven:** Powers wake differently by side: the Vigil shield a kid from debris; the Syndicate blast someone who shoves them.
78. **Needs nate:** First-30-seconds test: 5 first-time players stop the first robot within 30 seconds with no help. The build fails if 1 of 5 needs help.
79. **Done (Lane B, 2026-11-22):** "Only verb buttons as text in the first 3 minutes" (spec). Checked: nate's 2026-11-18 kid-proof prologue ask replaced this rule, so each beat keeps one short instruction next to the pulsing verb button and nothing else shows (Decisions 2026-11-22).
80. **Built, unproven:** The guided first flight to the first beacon at level 3.
81. **Built, unproven:** A new player's first world boss starts within 8 minutes (the boss clock drops to 6 minutes for them).
82. **Built, unproven:** Mentor pick at Suit Up, then mentor comic panels the first time you block, meet your nemesis or join a task force, and every 5 levels.
83. **Built, unproven:** Returning players spawn at their last safehouse or HQ, with the nearest incident marked.
84. **Built, unproven:** The loading screen: a comic splash with 10 rotating tips.
85. **Built, needs nate's OK (stale entry, checked by Lane B 2026-11-22):** A drawn CAPELINE logo for the loading screen, menu and store. Drawn and uploaded 2026-11-20 (art/ui/logo.py, Config.Ui.logo); it shows on the menu and the prologue title card and is marked DRAFT until nate OKs it.
86. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 86"; status fixed by Lane B 2026-11-22):** was Partial: Help for deeper systems (gear, loadouts, borrowing powers, block and break, the Hero Pass): there are loading tips and mentor panels, but no "how to play" page in the menu.
87. **Built, unproven:** A first-session funnel for analytics, including first_session_end for players who quit early.
88. **Needs nate:** Opening completion target: 85% reach the first power within 60 seconds. Read it after the playtest week.
89. **Needs nate:** Studio check: skipping the intro does not skip handing control to the player or the first incident.
90. **Needs nate:** Studio check: both sides reach Suit Up and the creator side is set (spec check 3).
91. **Built, unproven:** No wait over 5 seconds with nothing to do: idle-wait logging and fillers are in.
92. **Needs nate:** 8-tester, 30-minute session with no idle wait over 5 seconds (spec check 40).

## 4. Hero creator

93. **Built, unproven:** The creator has 7 tabs: Body, Side, Mobility, Powers, Weapon, Appearance and Play. The spec and the creator plan asked for 9 steps.
94. **Built, needs Studio (stale entry, checked by Lane B 2026-11-22: fix-flow 2026-11-19 put the Body step back, Config.Creator.bodyStep = true):** was Missing: Body step: Male and Female, 4 builds (Small, Medium, Large, Titan) and 5 heights. It is switched off; nate wants it back (see section 1).
95. **Built, needs Studio (stale entry, checked by Lane B 2026-11-22: fix-flow and fix-bodies 2026-11-19 wear the body sets' torsos on Roblox's own body, LookKit.wearBodySet, with Config.Creator.builds and heights):** was Partial: The 8 body shapes (2 genders x 4 builds) exist as Blender models but are not used, because heroes are on Roblox's own body now. Pick a way to do builds and heights on the Roblox body.
96. **Built, unproven:** Same hit box for every body, so a small hero is no harder to hit in PvP. Re-check this once builds come back.
97. **Built, unproven:** About 500 pieces of our own (the plan said about 520), all free or earned.
98. **Built, unproven:** 44 catalog faces and 49 catalog hairs.
99. **Done (Lane B, gaps54: 15 catalog beards, the plan's number: Full Brown Trimmed, Black Full Trimmed and Brown Full Trimmed added after a render check; Studio 1501):** Facial hair: 8 catalog beards (the plan said 15). Four more added (villain and gentleman moustaches, captain's beard, short goatee), each checked as a catalog face accessory; the free catalog listings Claude can reach have few more, so the last 3 wait for more catalog finds.
100. **Needs nate:** Makeup and face paint (the plan said 20) was removed because of the catalog-only rule. Confirm it stays out.
101. **Done (stale, checked by Lane B 2026-11-22):** Legs slot: still needs its own art (pants, shorts, greaves, skirts, hakama). Built 2026-11-20: every legs piece has its own classic Pants overlay (art/clothes/legs.py, Config.Creator.legsArt).
102. **Built, unproven:** 46 suits drawn as Shirt and Pants overlays.
103. **Built, unproven:** 65 emblems built from 20 marks and 3 backings.
104. **Built, unproven:** Masks, helmets, headwear, ears, necks, shoulders, gloves, rings and bracelets, arms, belts, boots, capes, coats, scarves and back bling are real models.
105. **Done (stale, checked by Lane B 2026-11-22):** Auras (6) and flight trails (8) use Roblox's default particle textures (placeholder art). Every aura now has its own uploaded effects textures (Config.Creator.auraFx) and every trail its own uploaded strip (trailFx).
106. **Built, needs Studio (Lane B 2026-11-23, Studio 1574: Kenney's Voiceover Pack (CC0) re-voiced into the 4 packs' 24 lines, Voice atlas 77011763625417 uploaded (moderation Reviewing); preview capeline/audio/voice-packs-preview.mp3):** Voice-line packs: 4 packs of 6 clips each, and every clip is empty. Each needs a licence that allows commercial use.
107. **Built, unproven:** 48-colour palette with main, trim and glow colours, and a material for each slot.
108. **Built, unproven:** Comic or Anime effect style pick.
109. **Built, unproven:** Hero or Villain pick (The Vigil or the Dread Syndicate).
110. **Built, unproven:** Origin pick (Lab, Star-Blood, Relic, Tech, Dojo) with its crest.
111. **Built, unproven:** Name from the Title and Noun wheels (no typing), with the Roblox username shown small below.
112. **Needs nate:** Review every name pair for real hero or anime names and add any match to the blocked list.
113. **Built, unproven:** Randomize, with DONE jumping to whatever is missing.
114. **Built, unproven:** Phone layout with a drawer.
115. **Built, unproven:** Edit your look later for free at the safehouse mirror.
116. **Built, unproven:** Picture tiles for every piece (479 cells).
117. **Needs nate:** Studio check: a tester makes a hero in under 3 minutes, and the look shows on other players' screens (spec check 4).
118. **Built, unproven:** Saved looks on HQ mannequins (spec: 1 look, 4 at HQ level 2).
119. **Built, unproven:** Playing as your own Roblox avatar is off (nate's call). The code is kept but unused.
120. **Done (stale, checked by Lane B 2026-11-22):** The Hero Pass season 1 costume set (Opening Night) reuses existing pieces and needs pieces of its own. All four have their own art now: the suit (suits.py night_tux), the cape (CapeArt night), the mask (HeadArt nightMask) and the boots (BootArt nightBoots).
121. **Needs nate:** IP review of every creator piece, emblem, glyph and the 13 Gizmo styles against famous hero and anime looks (spec rule, Launch Checklist).

## 5. Movement

122. **Built, unproven:** Run, Leap, Glide and Flight with the spec numbers: cruise 60, boost 110 using stamina, auto-level.
123. **Built, needs Studio (stale entry, checked by Lane B 2026-11-22: Config.Move stamina 100 to 200 (2026-11-19); see Decisions):** was Missing: Double the stamina, 100 to 200 (nate: "about double the stamina").
124. **Built, unproven:** 5 mobility picks: Flight, Super-speed, Leaping, Acrobat and Swing. Swap free at a safehouse.
125. **Built, needs Studio (stale entry, checked by the missions lane 2026-11-22: choice moves in Config.Move):** was Partial: nate: "mobility upgrades" (he sees none; see section 1). Flight upgrades by level: the faster boost at level 10 is built. Longer stamina and a sonic-boom dive (class plan) are missing.
126. **Built, needs Studio (stale entry, checked by the missions lane 2026-11-22: choice moves in Config.Move):** was Partial: Super-speed upgrades: the damaging speed trail at level 12 is built. Longer wall runs and phasing through robots are missing.
127. **Built, needs Studio (stale entry, checked by the missions lane 2026-11-22: choice moves in Config.Move):** was Partial: Leaping upgrades: the bigger ground pound at level 10 and wall bounces are built. Higher leaps and a short glide are missing.
128. **Built, needs Studio (stale entry, checked by the missions lane 2026-11-22: choice moves in Config.Move):** was Partial: Acrobat upgrades: the third jump at level 10 is built. Faster climbing and a longer glide are missing.
129. **Built, needs Studio (stale entry, checked by the missions lane 2026-11-22: choice moves in Config.Move):** was Partial: Swing upgrades: longer lines, a double zip and a slingshot launch (class plan) are not built as level upgrades.
130. **Built, unproven:** Each mobility has its own swim. There is no air meter.
131. **Built, unproven:** A travel power in every path (17 in all), checked against its own speed limit.
132. **Built, unproven:** Touch flight: move stick, steer pad, FLY and BOOST buttons.
133. **Built, unproven:** Tap a marker to auto-fly there, one-hand mode and auto-aim on phones.
134. **Built, unproven:** Fast travel between 12 beacons as a 3-second flight you can skip, which other players see.
135. **Built, unproven:** Flight ceiling raised for the skyscrapers (920 and 960).
136. **Built, unproven:** Dynamic camera (wide on take-off, shake on landing, lean in fast flight) with a Camera motion setting.
137. **Built, unproven:** The server checks speed and pulls cheaters back. It never bans.
138. **Built, needs Studio (stale entry, checked by Lane B 2026-11-22: destroy-all 2026-11-20 (see 10); see Decisions):** was Missing: Fly through buildings (see section 1).
139. **Built, unproven:** Gamepad controls for every move.
140. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 140"; status fixed by Lane B 2026-11-22):** was Missing: Rebind keys on PC.
141. **Needs nate:** Feel test: 4 of 5 testers say flying feels good on a phone (spec check 6).
142. **Built, unproven:** 30 travel styles (6 per mobility), each a trail, a take-off burst and a landing effect.
143. **Done (stale, checked by Lane B 2026-11-22):** Travel styles use Roblox's default particle textures (placeholder art).

## 6. Combat

144. **Built, unproven:** The server owns every hit: it rewinds up to 150 ms for lag, checks range and line of sight, and limits 12 casts a second.
145. **Built, unproven:** Damage and stat formulas. Mitigation comes only from passives (Brace, Stand Firm).
146. **Built, unproven:** Every hit has a flash, a number and a short hit-pause; number pops are capped at 10 a second.
147. **Built, unproven:** Clash moments: knockback through walls, the collision freeze, grab and slam with a crater, vehicle flips and the stomp wave.
148. **Built, unproven:** Block, breaker and interrupt triangle with a perfect block and the Guard bar. Robots show tells: red eyes and a rising whine.
149. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 149"; status fixed by Lane B 2026-11-22):** was Partial: Block has no pose: the shield is a flat glowing disc and the hero keeps walking (placeholder).
150. **Built, unproven:** 24 charge-up powers (hold to charge: up to 2.2x damage and 1.5x size; a full charge breaks a block).
151. **Built, unproven:** Hold to aim, with an aim preview.
152. **Built, unproven:** Pick up and throw: light, medium and heavy things. Cars only for Powerhouse paths or anyone in Awakening.
153. **Built, needs Studio (stale entry, checked by the missions lane 2026-11-22: carry and heave clips):** was Partial: Carry and throw: no carry or throw pose, and things float above the hero instead of sitting in the hands (see section 1).
154. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 154"; status fixed by Lane B 2026-11-22):** was Partial: Throwable props are single plain blocks (benches, bins, mailboxes, signs, lamp posts, dumpsters, vending machines, slabs).
155. **Built, unproven:** Lock-on (see section 1).
156. **Built, unproven:** Slow-motion finishers on bosses and elites: impact words and hit stop for Comic, freeze frames and speed lines for Anime.
157. **Built, unproven:** Team-up combos: 6 pairs that fire when two players use supers within 3 seconds and 30 studs of each other.
158. **Built, unproven:** The Awakening meter and power-up for everyone.
159. **Built, unproven:** Downed for 10 seconds (crawl, ping, Give Up), a 3-second revive, then a 5-second respawn at a safehouse.
160. **Built, unproven:** Damage numbers setting.
161. **Needs nate:** 4-player test: every class can solo a contract and has a clear role, a Powerhouse never out-damages an Elemental, and no damage dealer out-tanks a Powerhouse (spec check 8).
162. **Needs nate:** Feel test: 4 of 5 testers say hitting feels good on a phone (spec check 6).
163. **Built, unproven:** Time-to-defeat targets checked by tests: PvP 8 to 14 seconds, a Burglar Bot at level 10 in 2 to 3 seconds.
164. **Built, unproven:** Cooldown leeway checked by tests: 200 ms early is refused, 50 ms early is allowed.
165. **Needs nate:** Weekly balance review after launch: pick rate and win rate by path and ability, one small patch a month.

## 7. Powers: every path

136 abilities in all: 17 paths x 8 (a basic attack, 6 skills, 1 super), each with 5 ranks, a mod pick at rank 3 and a capstone. Every path has its own Comic and Anime look and its own body moves in code. In every path the effects are part-built shapes over particle sheets (placeholder art), the sounds are built-in Roblox clips pitched per path (placeholder sound), and the moves are hand-made in code, not real animations. The lines below add each path's own gaps.

166. **Done (re-marked by Lane B 2026-11-23: every path's cast, super, hit and charge play recorded CC0 clips in the Hits and Moves atlases, 407 such clips in Config.AudioClips):** Path sounds: 68 licensed sounds, 4 per path (cast, super, hit, charge). Today all are placeholder clips.
167. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 167"; status fixed by Lane B 2026-11-22):** was Partial: Storm (was Volt): the look is approved by nate. Effects are still part-built shapes; Bolt Ride's lightning streak needs its own effect.
168. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 168"; status fixed by Lane B 2026-11-22):** was Partial: Frost: Snow Wall and the Ice Slide ramp are dressed blocks with no ice textures or models.
169. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 169"; status fixed by Lane B 2026-11-22):** was Partial: Fire: Flame Jets, Ember Ring and Sunfall are part-built effects.
170. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 170"; status fixed by Lane B 2026-11-22):** was Partial: Earth: Rock Ride's slab, Stone Pillar and Overgrowth's thorn tree are a few blocks each.
171. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 171"; status fixed by Lane B 2026-11-22):** was Partial: Tide: Tide Mirror (the water copy) is a simple stand-in, and the Tsunami wave has no water model.
172. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 172"; status fixed by Lane B 2026-11-22):** was Partial: Swordsman (was Blade): the effects are part-built.
173. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 173"; status fixed by Lane B 2026-11-22):** was Partial: Gunslinger: the bullets are glowing parts; Bullet Time has no screen effect of its own.
174. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 174"; status fixed by Lane B 2026-11-22):** was Partial: Gadgeteer: the Hoverboard, Turret Drop, Fix-It Drone, Holo Decoy and the Mech Suit are a few blocks each. The Mech Suit needs a real model.
175. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 175"; status fixed by Lane B 2026-11-22):** was Partial: Shadow: Shadow Clones are simple stand-ins; Eclipse's screen darkening needs checking on phones.
176. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 176"; status fixed by Lane B 2026-11-22):** was Partial: Brawler (was Titan): Lift and Throw's crate is a dressed planked box.
177. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 177"; status fixed by Lane B 2026-11-22):** was Partial: Martial Artist: the Ki Blast and Heavenfall Beam are part-built.
178. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 178"; status fixed by Lane B 2026-11-22):** was Partial: Juggernaut: Girder Swing's girder and lamp post are blocks.
179. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 179"; status fixed by Lane B 2026-11-22):** was Partial: Colossus: Grow and Titan Form just scale the hero up. There is no giant look.
180. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 180"; status fixed by Lane B 2026-11-22):** was Partial: Gravity (was Pulse): Singularity is part-built.
181. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 181"; status fixed by Lane B 2026-11-22):** was Partial: Mind: Psi Platform's debris is blocks, and Telekinesis carry needs the floating-with-a-glow look (section 1).
182. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 182"; status fixed by Lane B 2026-11-22):** was Partial: Spirit: the guardian is a few blocks. It needs a real spirit model for Guardian Jab, Spirit Ride and Ascended Guardian.
183. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 183"; status fixed by Lane B 2026-11-22):** was Partial: Light: the Light Rail and Halo Blades are part-built.
184. **Built, unproven:** Borrow up to 5 abilities from other paths of the same archetype from level 15.
185. **Built, unproven:** Elements react in water: Storm chains go farther, Fire makes steam, Frost makes ice platforms, Earth makes silt, Tide gets stronger.
186. **Built, unproven:** Archetype passives: Attunement, Opening, Stand Firm and Anchor.
187. **Built, unproven:** Free respec at HQ or a safehouse (10-minute cooldown); path change free once before level 10.
188. **Needs nate:** Feel and balance of every path and mobility on nate's PC (class plan: about 1 week of tuning).

## 8. Weapons

189. **Built, unproven:** 36 weapons in 7 families, 180 moves, all playable. Mastery unlocks X, C and V, and the Weapon Rack is the 5th safehouse terminal.
190. **Built, unproven:** Weapon models are imported into the game.
191. **Built, needs Studio (stale entry, checked by the missions lane 2026-11-22: Decisions fix-weapons MeshFix):** was Missing: Floating pieces on weapons (see section 1).
192. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 192"; status fixed by Lane B 2026-11-22):** was Partial: Weapons are flat colours with no texture maps.
193. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 193"; status fixed by Lane B 2026-11-22):** was Partial: 4 model styles per weapon family (the plan says about 144 shapes): check that every style really changes the shape in game.
194. **Built, unproven:** Finishes: Steel, Gold, Obsidian, Crystal, Wood and Energy, plus a glow colour.
195. **Done (checked 2026-11-22, Lane B: WeaponKit.emblemPiece puts the hero's emblem on the piece each weapon's art marks):** Your emblem on the blade, shield or grip (creator plan).
196. **Done (checked 2026-11-22, Lane B: Config.Weapons.swingTrail, 5 looks earned by weapon mastery, Fx.SwingTrailFx):** Swing trails per weapon, earned or sold for Robux (creator plan).
197. **Built, needs Studio (stale entry, checked by the missions lane 2026-11-22: Shared.TetherMath rope and pendulum swing):** was Missing: The chain whip, nunchucks, yo-yo and rope dart are stiff, with no swinging physics.
198. **Built, needs Studio (stale entry, checked by the missions lane 2026-11-22: Weapon Fx Audit 0 look-alikes):** was Partial: Weapon moves still use the power effects in a steel colour, with no slash effects of their own.
199. **Built, needs Studio (missions lane, gaps71: every weapon's stance plays as a layered track, 227 combo and skill clips re-baked with wind-up holds, whips into contact, impact holds and carry; PLACEHOLDER ANIMATION until hand-keyed; Studio 1640-1649):** Weapon stances and combos are hand-made code poses (placeholder animation).
200. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 200"; status fixed by Lane B 2026-11-22):** was Partial: Two-handed holds: the off hand lands 0.13 to 0.45 studs away from the grip.
201. **Built, unproven:** Using weapons in mid-air and while flying, on an upper-body layer.
202. **Done (gaps48, Lane B: a Weapons atlas with each of the 40 weapon looks' own swing and hit clips, CC0):** Weapon sounds for each family (slash, clang, shot). Today the swings use the shared hit sounds.
203. **Needs nate:** Robux product ids for the 5 Exotic weapons (all 0 today).

## 9. Animation (nate: "animations for everything")

No real animations have been made or uploaded. Every move in the game is posed by code, except Roblox's own walk, run, idle and jump.

204. **Built, needs Studio (missions lane, gaps69: all hero clips baked with a polish pass and 673 uploaded as Animations, Config.AnimIds; HeroAnimator plays them, code poses stay the fallback; smoothed from code clips, so PLACEHOLDER ANIMATION until hand-keyed; Studio 1630-1639):** Make and upload real animations for the hero: flight, hover, glide, leaps, dashes, wall runs, swings, swimming, rides, the Downed kneel, revive, the flinch and every cast. Today these are code poses.
205. **Built, needs Studio (missions lane, with 204: combos and skills play uploaded tracks; weapon stances still code poses):** Real animations for every weapon family's 4-hit combo and skills.
206. **Built, needs Studio (missions lane, with 204: every cast plays an uploaded track):** Real animations for all 136 power casts. Today these are code poses, and nate can't see them in Studio.
207. **Built, needs Studio (stale entry, checked by the missions lane 2026-11-22: block pose (EL 149)):** was Missing: A block pose.
208. **Built, needs Studio (stale entry, checked by the missions lane 2026-11-22: carry and throw clips):** was Missing: Carry and throw poses.
209. **Built, needs Studio (stale entry, checked by the missions lane 2026-11-22: Shared.NpcAnim):** was Missing: Robot animations: aim, wind-up, attack, hit and stagger for every robot kind. Today these are code poses.
210. **Built, needs Studio (missions lane, gaps70: Shared.BossRig bending chains with spring follow-through, idle breathing, weight on steps, anticipation and recoil, hit bends, folding defeats for every world boss and the War-Frame; Maw tail 5 links, Leviathan neck 4, Bosses.fbx re-uploaded; phone budgets; PLACEHOLDER ANIMATION until authored clips; Studio 1650-1660):** Bosses: segment models posed by code. The joints are rigid, nothing bends, and there are no real clips.
211. **Built, needs Studio (missions lane sweep 2026-11-22, Studio 1464):** was Partial: The 12 new boss counter attacks have simple code poses.
212. **Built, needs Studio (Lane B 2026-11-23: the near citizens' cheer plays the captured cheer and the flinch moves (duck, shake) and since 21:35Z plays captured fear (CMU 79_73, Studio 1582), the flee's arms flail; Studio 1530, 1533):** Citizens: Roblox's walk, run and idle near the camera. Far away, and for fleeing, cheering and flinching, they use code poses.
213. **Done (Lane B, gaps56: the givers', helpers' and citizens' wave, talk and shrug are real motion capture now (CMU mocap, free for commercial use, retargeted onto the R15 upper body by art/anims/mocap.py into Shared.NpcMocap); pointing, beckoning, arms crossed and look-around stay hand-keyed; Studio 1503):** Givers, helpers and mentors: code gestures only.
214. **Partial (Lane B 2026-11-23 21:20Z: checked the CMU library for the 7 emotes still keyed (Salute, Thumbs Up, Cape Swish, Sharp Salute, Double Thumbs Up, Team Huddle, Spotlight Spin): it has no salute, thumbs or huddle, and spins need a body turn the capture cannot carry, so these stay keyed; Lane B 2026-11-23 19:45Z: Power Up and Comic Pose now play real motion capture too (CMU 55_22 superhero, Studio 1572), so 17 of the 30 emotes are captured; Lane B 2026-11-23: every other emote and the landing poses now play keyed motion (Shared.EmoteMotion, Studio 1531-1532); photo poses stay still on purpose (a photo wants a still pose); Lane B, gaps58: the Wave, Big Wave, Shrug, Laugh, Bow, Grand Bow, Flex and Rookie Cheer emotes now play real motion capture (Shared.NpcMocap via EmotePoses.MOTION; Studio 1504, 1510); the other emotes, the landing poses and the photo poses are still held joint angles, as the free capture library has no salute, bow, flex or cheer to use):** Emotes, landing poses and photo poses: real animations. Today they are joint angles.
215. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 215"; status fixed by Lane B 2026-11-22):** was Partial: Set pieces don't move: the chandelier, the toy train, the music box and the Pit crowd (flat cutouts) all stand still.
216. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 216"; status fixed by Lane B 2026-11-22):** was Missing: The cat on the crane has no animation.
217. **Built, needs Studio (missions lane sweep 2026-11-22, Studio 1461-1463):** was Missing: Animations for the side quest creatures (the Bramblebeast, the Voidhound and the Wind-Up Giant).
218. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 218"; status fixed by Lane B 2026-11-22):** was Missing: The nemesis's own body and moves. Today it is a Brute Bot with extra blocks.
219. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 219"; status fixed by Lane B 2026-11-22):** was Missing: Capes, coats and scarves sway with movement (spec: a sway tween). Check it is in.
220. **Needs nate:** Check in Studio that every animation actually plays, including other players' casts (see section 1).

## 10. Enemies

221. **Built, unproven:** The 6 original robots (Burglar Bot, Sneak Bot, Brute Bot, Spark Drone, Turret, Null Sentinel) remade as human-looking androids whose shell breaks off to show metal.
222. **Built, unproven:** 9 newer robot types (riot shield, officer, rifle, medic, jet, hook launcher, the Mimic and more).
223. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 223"; status fixed by Lane B 2026-11-22):** was Partial: The newer robots' gear (shield, cap, rifle, visor, bandolier, backpack, wings, hook launcher) is plain blocks.
224. **Built, unproven:** Sea robots: the Diver, the Anchor and the Torpedo Sentry, with homing torpedoes.
225. **Built, unproven:** The famous fakes: Radiant, Bulwark and Skylance. Their faces crack at 50% health and then read FAKE.
226. **Built, needs Studio (checked by Lane B 2026-11-22):** The fakes' cracked faces (6 drawn images): all 6 are uploaded (Config.NpcLooks.faces cracked ids), and since gaps35 they draw flat on the face card like every face. Studio: unmask a fake and see the cracked face, not the block overlay.
227. **Built, unproven:** Your evil twin: copies your look and path. It is an Act 1 mission and a rare open-world event.
228. **Built, unproven:** Side quest enemies: wind-up toys, the Salt Dogs crew, scarecrow bots and the Pit fighters.
229. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 229"; status fixed by Lane B 2026-11-22):** was Partial: Enemy props are plain blocks: the toys' wind-up keys, the Salt Dogs' hook, Captain Brine's anchor, the Tidewright's trident and Skylance's spear.
230. **Built, unproven:** Limits: 90 robots per server, 6 attacking one hero, 40 thinking at once.
231. **Built, unproven:** Robot blocks and lunges: the Brute Bot, the Warden and the War-Frame block; the Sneak Bot winds up a lunge.
232. **Built, unproven:** Downed robots leave wrecks you can throw.
233. **Done (Lane B, re-checked 2026-11-22: aimLock, rally, lungeWind, braceWarn, wreckSpark and wreckPop play their own atlas clips; robot swings own clip in gaps51):** Robot sounds (whine, hum, spark, pop, aim lock, grenade, rally) are built-in clips.
234. **Built, unproven:** Nemesis: a robot villain made for you from level 8. It grows traits, escapes and drops Intel, and ends in a Showdown mission.
235. **Built, needs Studio (stale entry, checked by the missions lane 2026-11-22: nemesis body (EL 218)):** was Missing: The nemesis on its own body. It is a Brute Bot with blocks today.
236. **Needs nate:** The nemesis's 40 taunt, gloat and escape lines are drafts.
237. **Built, unproven:** Rogues File: a page for every robot and villain, a black outline until beaten, and a gold page for a boss beaten at high difficulty.

## 11. Bosses

238. **Built, unproven:** 3 world bosses that take turns: Rustjaw Prime (Downtown), Lumen Maw (the Old Quarry) and Leviathan Engine (the sea).
239. **Built, unproven:** Boss rules: health grows with the number of players, 3 phases with weak points, one shared bar for heroes and villains, and scores from damage (50%), support (30%) and objectives (20%).
240. **Built, unproven:** Reward tiers: Participant, Contributor and MVP top 3, with a 25% floor for late joiners. It retreats after 8 minutes with a 25% Credits consolation.
241. **Built, unproven:** MVP card with the top 3 costumes.
242. **Built, unproven:** The boss's own cosmetic drops, with a 1 in 20 shiny version.
243. **Built, unproven:** Boss entrance: a breaking-news flash to the whole server and a 3-second name card.
244. **Built, unproven:** The siren banner 60 seconds before, and prep incidents that weaken the boss.
245. **Built, unproven:** Bosses smash buildings and counter fliers (see section 1).
246. **Built, needs Studio (stale entry, checked by Lane B 2026-11-22: fix-hud 2026-11-19 (see 9); see Decisions):** was Missing: The boss bar shows from far away (see section 1).
247. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 247"; status fixed by Lane B 2026-11-22):** was Missing: The boss result card covers the phone's top buttons (see section 1).
248. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 248"; status fixed by Lane B 2026-11-22):** was Partial: Bosses use rigid segments (no bending), part-built telegraph edges and a part-built water wave.
249. **Built, needs Studio (stale entry, checked by Lane B 2026-11-22: our own tracks since 2026-11-20, orchestral since gaps35: art/audio/music.py patrol day and night, boss theme, victory sting):** was Missing: Boss music: the boss theme is silent (no track picked).
250. **Built, needs Studio (missions lane, merged to destroy-all 2026-11-22, Studio 1340-1353; name and look DRAFT for nate):** was Missing: Doctor Drizzle, the 4th world boss (spec Update 1). The open pick is to build him as a standalone boss.
251. **Built, unproven:** Mission boss: the War-Frame / Bulwark's battle form in The Live mission.
252. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 252"; status fixed by Lane B 2026-11-22):** was Partial: Bulwark's battle form still has the neutral machine look; it needs its own look.
253. **Needs nate:** The War-Frame's title: 3 choices were offered (The Last Wall, Bulwark Unbound, The Iron Oath).
254. **Built, needs Studio (missions lane, Act 3 merged to destroy-all 2026-11-22, Studio 1400-1426; DRAFT lines, placeholder pockets and comic pages):** was Missing: Act 2 and Act 3 bosses, including the final fight with Crane in a body of stolen powers (Act 3, Become One).
255. **Built, needs Studio (missions lane, Act 3 merged to destroy-all 2026-11-22, Studio 1400-1426; DRAFT lines, placeholder pockets and comic pages):** was Missing: Act 3: Radiant, Bulwark and Skylance return upgraded as gatekeepers (Hero Hall).
256. **Built, unproven:** The 3 side quest finale creatures: the Bramblebeast, the Voidhound and the Wind-Up Giant.
257. **Done (stale, checked by Lane B 2026-11-22):** The Bramblebeast and the Pitboss are creator looks on a big blocky body, not creature models. The Bramblebeast has its own creature model since 2026-11-18 (art/blender/finales.py, Config.FinaleArt, EnemyRenderer). The Pitboss is a stone-skinned man, not a creature, so his catalog look on the big body is right.
258. **Needs nate:** Studio check: the first boss within 8 minutes, a healer reaching Contributor, and heroes and villains sharing the bar (spec checks 23, 25, 26).

## 12. City and world: size, detail, life

259. **Built, unproven:** A 4,800 x 4,800 stud map: the Brightharbor hub inside a seeded ring of outskirts that changes every week, with the same map on every server that week.
260. **Built, unproven:** Downtown (980 x 1,120), Uptown (750 x 750), the Docks (800 x 500) and Old Town (600 x 600).
261. **Needs nate:** Uptown and its tallest skyscraper still have placeholder names.
262. **Built, unproven:** Outskirts: suburbs, farmland and coast in 32 tile types; landmarks: the Crater, Radio Hill and the Old Quarry.
263. **Partial (gaps47, Lane B: the farm windmill's ball cap is now a ribbed mesh; trees and silo domes already had meshes):** Outskirts houses, shops, parks, farms and coast are simple parts dressed with the city kit; trees and domes are balls. **Lane B 2026-11-23 (Studio 1545):** outskirts houses now have window rows, front windows, a porch roof and a chimney (BoxKit.houseDress), all breaking with the house. Shops: roof edge moulding and side windows; barns: double doors, loft door, cupola. Parks: cobbled path, lamps, planter, bin. Window rows give way to the kit fronts once those textures are in. The chimney, porch, barn doors, loft door and cupola are Blender meshes (Art.Shapes). **Lane B 2026-11-27 (Studio 2136):** the Farmland chains' field sites (pony paddock, frozen pond rink, sheep show, county fair) were a giver on a crop field; each now has its own set (fences, shelter, ice and boards, pen and podium, fair stalls, breakable pieces) on bare soil. **Lane B 2026-11-27 (Studio 2138):** their 16 Blender looks are made, uploaded and pulled in (fence with an open gate, red-roofed lean-to, trough, round bales, saddle rack; rink ice, markings and boards, benches, skate rack; hurdles, numbered podium, judges' table with rosettes, straw bales; striped prize booth, ring toss, pie table, bunting); built, needs Studio.
264. **Built, unproven:** 16 safehouses, each with a bank, loadout, respawn, contracts and the Weapon Rack.
265. **Built, unproven:** 12 fast-travel beacons.
266. **Built, unproven:** Day and night on a 24-minute cycle, with the Docks and Old Town glowing at night.
267. **Built, unproven:** The city kit look: 19 textures and 21 kinds of street props across every district.
268. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 268"; status fixed by Lane B 2026-11-22):** was Partial: The rooftop row's dressing is plain boxes (AC units, water tanks, a blank billboard, a washing line).
269. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 269"; status fixed by Lane B 2026-11-22):** was Missing: Billboard faces have no designs (they are blank).
270. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 270"; status fixed by Lane B 2026-11-22):** was Missing: Billboard words don't line up, and they stay floating after the building is destroyed (nate, section 1).
271. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 271"; status fixed by Lane B 2026-11-22):** was Missing: Vehicles have no lettering or signs.
272. **Done (re-checked by Lane B 2026-11-22: Fx.CityLife drives Art.Vehicles cars on Downtown and Uptown lanes with lights, gaps, honks, fear and U-turns):** Cars drive around the streets as traffic. Today cars are parked props that can be flipped.
273. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 273"; status fixed by Lane B 2026-11-22):** was Missing: Weather (rain, fog banks, storms) for a livelier city. Only the Harbour fog event exists.
274. **Done (Lane B, gaps53: people at windows: about one lit window in six at night now shows someone, standing, waving, a pair or a cat on the sill, in all 13 fronts' lit pictures; Studio 1500. Earlier: pigeons, gulls, manhole and roof steam, roof flags, news drones, chimney smoke and park dogs):** Ambient life: birds, pigeons on roofs, dogs, steam from vents, people at windows.
275. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 275"; status fixed by Lane B 2026-11-22):** was Partial: Citizens: 60 people in real clothes who walk near the camera (8 on phones). They don't do anything else (shop, chat, sit, react to you).
276. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 276"; status fixed by Lane B 2026-11-22):** was Missing: Citizens react to the hero: wave, take photos, cheer on a rescue, run from a fight. Some cheers and flees exist; more is needed for an "alive" city.
277. **Done (gaps47 to gaps48, Lane B: every landmark sign is a side quest site sign, and those now have post, frame and lamp meshes):** Signs: most are comic sign boards, but some are still plain parts with a text label (the Halo Academy, the bank, the farm signs, Radio Hill, the lab).
278. **Built, unproven:** Map screen: a comic city map with zoom and pan.
279. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 279"; status fixed by Lane B 2026-11-22):** was Partial: The map's outskirts patterns are generic, not each tile's real lots. The piers, Radio Hill and the Quarry are plain badges.
280. **Built, unproven:** Underwater: the Sunken Line, the Coral Shelf and the Trench as Blender models with swaying kelp.
281. **Built, unproven:** Mission and side quest rooms dressed in the cartoon kit.
282. **Built, needs Studio (stale entry, checked by Lane B 2026-11-22):** Leftover plain props: the Crater's 4 small husks and its straight rim, the Halo Academy sign, the field trip bus, the ice cream truck and the ferry van (still the motorcade box). The bus, ice cream truck and ferry van have their own Blender looks (VehicleArt, SetPieceKit.TRUCKS), the husks are CraterHusk meshes and the academy has a comic sign board (PocketKit). Studio: look at the Crater's rim.
283. **Checked, needs Studio (Lane B 2026-11-23: all 158 set-piece meshes in Config.SetPieceArt are in art/models/SetPieces.rbxm, so SetPieceKit draws the models, not the boxes):** Side quest set pieces (the Museum Gala, the Racers' Meet): check that the imported models show over the grey boxes.
284. **Needs nate:** Studio check: the whole map streams at 30+ fps on a phone and the server opens in under 20 seconds (spec check 18).
285. **Needs nate:** Studio check: two servers with the same seed give the same map (spec check 17).

## 13. Destruction

286. **Built, unproven:** Red Faction style buildings: pillars, wall panels and floors. Holes come from hits, a storey falls when its supports go, and a ground-floor hit brings it all down.
287. **Built, unproven:** Every building in the hub can break. Rams and throws break walls.
288. **Built, unproven:** At most 3 collapses at once per server; a 4th is cut to Damaged.
289. **Built, unproven:** Repair drones rebuild damaged buildings after 180 seconds and collapsed ones after 240 seconds.
290. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 290"; status fixed by Lane B 2026-11-22):** was Partial: Repair drones are a box with 4 rotor discs and a beam.
291. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 291"; status fixed by Lane B 2026-11-22):** was Partial: Building chunks and rubble are plain boxes in the building's colour.
292. **Built, unproven:** Craters and facade cracks use comic ink decals.
293. **Built, needs Studio (stale entry, checked by Lane B 2026-11-22: destroy-all 2026-11-20 and 2026-11-21 terrain damage (see 12); see Decisions):** was Missing: Easier destruction, everything breakable including terrain, and flying through buildings (see section 1).
294. **Built, unproven:** Citizens run to shelter before a collapse and are never shown hurt.
295. **Built, unproven:** Vehicle flips on a scripted arc that resets after 30 seconds.
296. **Done (re-checked by Lane B 2026-11-22: a flip lands in the effects library's textured dust, sparks and chips, glass pops in shards):** The flip's dust and sparks are plain parts.
297. **Needs nate:** 10 players wreck a block for 10 minutes with no server spike over 50 ms and 30+ fps on phones (spec check 20).
298. **Needs nate:** A late joiner sees the same building states within 2 seconds (spec check 22).

## 14. Story and missions

299. **Built, unproven:** Act 1 (6 missions): The Ceremony, Safehouse, Framed, The Copy, The Signal and Live, co-op with a different goal per side.
300. **Built, unproven:** Act 1 story choices for both sides (Framed, The Copy, The Signal).
301. **Done (re-checked by Lane B 2026-11-22: Patch asks about the kids in the torn photo by the Safehouse door and Lodestar dodges it, the look-round step shows the torn photo, and Crane says "the Vigil buries its mistakes" on air after Live):** Act 1 hints at Lodestar's secret (decided 11-19): he dodges questions about his old students, a torn photo in the safehouse, and Crane's Live TV line "the Vigil buries its mistakes".
302. **Built, unproven:** Journal with "Act 2: coming soon" and "Act 3: coming soon" rows.
303. **Built, needs Studio (missions lane, merged to destroy-all 2026-11-22, Studio 1310-1333; DRAFT lines and placeholder comic pages):** was Missing: Act 2, The Past (6 missions): Most Wanted, The Line, The Archive, The Old Grounds, Confession and Stolen Light. The list is approved; none of it is built.
304. **Built, needs Studio (missions lane, Act 3 merged to destroy-all 2026-11-22, Studio 1400-1426; DRAFT lines, placeholder pockets and comic pages):** was Missing: Act 3, Become One (6 missions): Taken, Uneasy Truce, Guardian Protocol, Hero Hall, The Core and Become One. The list is approved; none of it is built.
305. **Needs nate:** Act 2 and Act 3 story choices per side (open call).
306. **Needs nate:** What happens after Act 3 (open call). The decided hook is a stolen Spark still glowing, and the robots keep coming on autopilot.
307. **Built, needs Studio (missions lane, merged to destroy-all 2026-11-22, Studio 1310-1333; DRAFT lines and placeholder comic pages):** was Missing: Juniper (June) Crane's flashback panels, the Old Grounds hologram replay, and Lodestar's sacrifice scene.
308. **Built, needs Studio (missions lane, Act 3 merged to destroy-all 2026-11-22, Studio 1400-1426; DRAFT lines, placeholder pockets and comic pages):** was Missing: The Chairman, a masked Syndicate boss who sends orders in Acts 1 and 2, unmasked as Duchess Vanta at the Act 3 truce.
309. **Built, needs Studio (missions lane, Act 3 merged to destroy-all 2026-11-22, Studio 1400-1426; DRAFT lines, placeholder pockets and comic pages):** was Missing: Lodestar leaves the HQ after Act 3.
310. **Built, needs Studio (missions lane, Act 3 merged to destroy-all 2026-11-22, Studio 1400-1426; DRAFT lines, placeholder pockets and comic pages):** was Missing: Both endings for Crane: Vigil (arrested, human again) and Syndicate (locked in his Spark Vault, and you take his tower).
311. **Built, unproven:** Short in-engine cutscenes, TV news broadcasts and comic-panel flashbacks (64 drawn panels).
312. **Done (checked 2026-11-22, Lane B: one cutscene player, CinemaClient + Shared.CinemaPlan, with drift, jump cuts and depth of field since gaps23):** The camera beats are one slow push-in shot each until a fuller cutscene player exists.
313. **Missing:** Voice lines for Lodestar, Patch, Crane, the insider and the fakes. Today each has a radio blip only (nate will voice them later).
314. **Built, unproven:** Guides: Lodestar in person and Patch on the radio, with drawn portraits.
315. **Built, unproven:** 7 mission rooms high in the sky, for parties of up to 4.
316. **Built, unproven:** Sidekicking inside missions only: the party plays at the top member's level, and lower members are raised to that level minus 1.
317. **Built, unproven:** Mission replay board at HQ (first-clear reward once).
318. **Needs nate:** Studio check: both sides reach the Act 1 finale (milestone M7).

## 15. Side content

319. **Built, unproven:** 16 side quest chains: Hero Academy, Gala Heist and Rooftop Racers, Wind-Up Lane, the Harvest King, the Salt Dogs, the Pit, the Sunken City, 4 character lines (The Last Partner, Finding Lark, Hostile Takeover, The Scoop) and 5 origin lines.
320. **Done (Lane B, gaps55: the side quest pockets' last box details are Blender meshes: the sea cave's lantern posts and stalactites, Iron Hall's paper lanterns and weapon rack, the academy's wall clocks; desks, chairs, lockers, kennels, cabinets and the rest already had theirs (Config.PocketProps); Studio 1502):** Each chain's set pieces and rooms are dressed, but some props are still boxes (see section 12).
321. **Done (re-marked by Lane B 2026-11-23: all 7 quest sounds are recorded clips in the Ui atlas, and questDone plays with the music's victory sting):** Side quest juice sounds (7) are placeholder clips, and the victory sting is silent.
322. **Built, unproven:** 25 incident types spawned near every hero, 2 within 300 studs, a new one within 10 seconds of clearing.
323. **Built, unproven:** 16 random events, one every 4 to 6 minutes, at most 2 at once.
324. **Done (gaps47, Lane B: 16 types, every one a single side, 8 hero and 8 villain; you only see your side's):** 12 contract types from the Contract Board, with the first 5 a day paying double. nate wants hero and villain quests to be different and to see only your own side's; 9 of the 12 types are shared.
325. **Built, unproven:** The Heroic tier from level 40 (x1.5 pay).
326. **Built, unproven:** Suspicious Hero: spot and unmask fakes in the open world.
327. **Built, unproven:** Task forces: 2 at launch (Meridian's Long Night and The Margrave's Heist), with a board, quick join, rejoin within 3 minutes and a new leader if the leader leaves.
328. **Needs nate:** The task forces' panels, step text and names are placeholder content.
329. **Built, unproven:** Mentors: Captain Meridian, Old Beacon, The Margrave and The Velvet Paw, each with a 4-part quest line at levels 10, 20, 30 and 40.
330. **Needs nate (Lane B 2026-11-23: the parts now have draft names in each mentor's voice, e.g. Captain Meridian's "Drill One: Patrol" to "Final Drill: Big Iron", the Velvet Paw's "Cat's Cradle" to "The Grand Heist"; Studio 1578):** The mentors' lines and quest part names are drafts (the parts were called "Part 1" to "Part 4"). nate can rename any.
331. **Built, unproven:** About 120 badges in 9 groups, the Badge Book, titles and 6 accolades.
332. **Needs nate:** Badge names and hints are drafts.
333. **Built, needs Studio (stale entry, checked by Lane B 2026-11-22: lore pages since 2026-11-19, Config.Lore, LoreCard, the Journal's LORE tab, lore book meshes):** was Missing: Lore books: collectible pages that tell each landmark's story (the Crater, Radio Hill, the Old Quarry, the Sunken City), as nate asked (section 1).
334. **Built, unproven:** Collections: 12 sets and 89 items (hidden finds, weekly finds, robot and boss drops), and the HQ Scanner.
335. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 335"; status fixed by Lane B 2026-11-22):** was Partial: Collection finds are glowing balls with default sparkles.
336. **Built, unproven:** Costume contests every 30 minutes on the plaza stage, with 1 to 5 star votes.
337. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 337"; status fixed by Lane B 2026-11-22):** was Partial: The contest stage, pads, podium and spotlight are plain parts.
338. **Needs nate:** Contest theme names are drafts.
339. **Built, unproven:** Weekly episodes: 8 for season 1 with a Monday reset.
340. **Needs nate:** The episodes' panel lines are drafts.
341. **Built, needs Studio (missions lane sweep 2026-11-22, Studio 1459-1460):** was Missing: A new mission or task force step each week (episode step 4). Today it reuses existing ones.
342. **Built, unproven:** Daily login streak and 3 daily quests.
343. **Needs nate:** PvP daily quests are off (nate's call). Confirm.
344. **Built, unproven:** Weekly leaderboards on the plaza board (cosmetic rewards only).

## 16. MMO and social features

345. **Built, unproven:** Squads of 4: invite, ready ping, squad emblem, shared incident rewards.
346. **Built, unproven:** Friend boost: +10% Renown per friend in the server, up to +30%.
347. **Built, unproven:** Visit a friend's HQ (up to 4 visitors; the other side can visit too).
348. **Built, unproven:** REMATCH after a PvP defeat (no typed text).
349. **Built, unproven:** Favorite prompt after a boss win.
350. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 350"; status fixed by Lane B 2026-11-22):** was Missing: Invite friends to the game (Roblox's invite prompt is not used anywhere).
351. **Needs nate:** Invite reward cosmetic: offer it only after a Roblox policy check (open call 7).
352. **Built, unproven:** Group-join reward and creator codes (both off until nate sets them).
353. **Built, unproven:** Photo Mode: hide UI, 8 poses, time-of-day lock, backdrops.
354. **Done (checked 2026-11-22, Lane B: printed backdrop art, Config.Ui.photoBackdrops):** Photo Mode backdrops are plain frames.
355. **Missing:** Private servers: no special handling or price yet. Roblox's own private servers work; the price is nate's.
356. **Built (missions lane, 2026-11-22, Studio 1360-1369; stale entry re-marked 2026-11-23): MessagingService rosters, far news, the boss alert.** Talk between servers (MessagingService) for global news, boss alerts or friends finding each other. Not used anywhere.
357. **Built in part (missions lane, 2026-11-22, Studio 1361-1366; re-marked 2026-11-23): JOIN a friend in another server (TeleportToPlaceInstance) and the party teleport helper; Phase 2-3 places do not exist yet.** Teleporting between places (needed for Phase 2 and 3 places and for joining friends in another server). Not used anywhere.
358. **Built, needs Studio (missions lane sweep 2026-11-22, Studio 1456-1458):** was Missing: Bounties on high-Infamy and win-streak players (spec Phase 2).

## 17. UI

359. **Built, unproven:** Comic restyle of the main screens (nate picked comic).
360. **Done (checked 2026-11-22, Lane B: the comic UI look on every Kit screen, ink outlines, hard shadows, paper and halftone, 476112ea):** Many screens still use the plain placeholder look: the world tracker, Contract Board, Journal, Hero Pass, weekly boards, Mentor, Nemesis, Daily, PvP, Gear, Shop, Photo Mode, Task Force, Badges, HUD, Main Menu, Radar, Squad, HQ, name plates and Settings.
361. **Built, unproven:** Comic icons for all 136 powers, 36 weapons, mobility, gadgets, gear slots and tier frames, and every incident, event, contract and boss.
362. **Done (checked 2026-11-22, Lane B: the style tiles sheet, Config.Ui.styleTiles, GearScreen.stylePic):** Style tiles in the STYLES tab are text only (no picture per style).
363. **Built, unproven:** Every screen has loading, empty and error states, and every server call shows a pending state.
364. **Built, unproven:** Phone layout: buttons at least 48 px, a 16 px safe area, a Button size setting.
365. **Built, needs Studio (stale entry, checked by Lane B 2026-11-22: fix-hud 2026-11-19 (see 8); see Decisions):** was Missing: Popups need a close button and a timeout (see section 1).
366. **Built, needs Studio (stale entry, checked by Lane B 2026-11-22: list-combat 2026-11-20 (see 247); see Decisions):** was Missing: The boss result card covers phone buttons (see section 1).
367. **Needs nate:** Device matrix: a low-end phone, a mid phone, a tablet, a PC and a controller each finish the opening, a contract and a boss, and 160% text fits every screen (spec check 38).
368. **Built, unproven:** Gamepad navigation in menus.
369. **Needs nate (Lane B 2026-11-23: the game is ready for Roblox's automatic translation: player and hero names opt out, and the Launch Checklist's Translations section lists the Creator Dashboard switches and 14 languages; Studio 1573):** Localization: there are no translations. Every word is English, and Roblox's translation tools are not set up.

## 18. Audio

Every sound in the game is a built-in Roblox clip pitched per action, or silent.

370. **Done (Lane B, re-checked 2026-11-22): every juice row plays our own CC0 mix from the Hits, World, Ui and Loops atlases (art/audio/build.py); the last five borrowed rows (robot swing, takedown, cloak, ghost run, rage) got their own clips in gaps51:** 32 core juice sounds need licensed Creator Store sounds (leap, land, hits, rescue, level up and the rest).
371. **Done (Lane B, re-checked 2026-11-22: all 379 sound rows resolve to our own atlas clips; the voice lines are 106, 313, 374, 375):** About 150 sound rows in all are placeholders (the juice, destruction, boss, story, side quest, robot, swing and UI sounds).
372. **Built, needs Studio (stale entry, checked by Lane B 2026-11-22: our own tracks since 2026-11-20, orchestral since gaps35: art/audio/music.py patrol day and night, boss theme, victory sting):** was Missing: Music: the patrol day and night tracks, the boss theme and the victory sting are all silent.
373. **Done (gaps48, Lane B: the 12 newer paths have their own cast, hit, charge and super clips, and the Sound, Reality, Magnetism, Mimic and Energy moves their own; CC0, Hits atlas):** The 68 path sounds (see section 7).
374. **Built, needs Studio (Lane B 2026-11-23, with 106, Studio 1574):** Voice-line packs: 24 clips (see section 4).
375. **Missing:** Mentor and guide voice lines (see section 14).
376. **Done (gaps48, Lane B: see 202):** Weapon sounds per family (see section 8).
377. **Done (Lane B, re-checked 2026-11-22: district beds for Downtown, Uptown, Old Town, the Docks with gulls, the outskirts, the park and rooftop wind by height, from the sounds pass):** Ambient city sound: traffic, crowds, wind on rooftops, sea and gulls at the Docks.
378. **Built, unproven:** Sound groups with music ducking by 40% for the siren and voices.
379. **Built, unproven:** Every sound has a visual cue (accessibility).
380. **Needs nate:** Check every sound licence and note it in Tools.md.

## 19. Art: every placeholder still in the game

381. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 381"; status fixed by Lane B 2026-11-22):** was Partial: Ability effects for all 17 paths are part-built shapes and beams over particle sheets.
382. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 382"; status fixed by Lane B 2026-11-22):** was Partial: Summons and rides are a few parts each: turret, drone, clones, totem, guardian, mines, holo decoy, jets, rock, board, platform, rail.
383. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 383"; status fixed by Lane B 2026-11-22):** was Partial: Gadgets: the shield drone is plain parts. Smoke and the hologram decoy are done.
384. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 384"; status fixed by Lane B 2026-11-22):** was Partial: Block shield, robot block ball, shatter and perfect-block flashes are glowing discs and balls.
385. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 385"; status fixed by Lane B 2026-11-22):** was Partial: PvP flag rings and the Downed ring are flat glowing discs.
386. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 386"; status fixed by Lane B 2026-11-22):** was Partial: Juice effects (coin burst, stamps, level badge, tier beams, fireworks, confetti, shield ring, dazed stars) are plain parts and frames.
387. **Done (checked 2026-11-22, Lane B: auras use the uploaded effects textures, Config.Creator.auraFx, and mentor trails their own strips, MentorFx):** Auras and the mentor trails use Roblox's default particle textures.
388. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 388"; status fixed by Lane B 2026-11-22):** was Partial: The charge glow is a plain highlight.
389. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 389"; status fixed by Lane B 2026-11-22):** was Partial: The aim preview is glowing parts.
390. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 390"; status fixed by Lane B 2026-11-22):** was Partial: Throwable props are single blocks.
391. **Done (re-checked by Lane B 2026-11-22: repair drones wear the Fix-It Drone's Blender look, rubble is Art.Rubble heaps, dust the textured smoke sheet):** Repair drones, chunks, rubble and flip dust are plain parts.
392. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 392"; status fixed by Lane B 2026-11-22):** was Partial: The tether and rope links are plain links (no rope model).
393. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 393"; status fixed by Lane B 2026-11-22):** was Partial: The swing line is a plain white line (no web texture).
394. **Done (re-checked by Lane B 2026-11-22: the data truck wears its Blender look ActDataTruck from art/blender/activity.py, Art.Activity):** The armoured data truck is boxes with cylinder wheels.
395. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 395"; status fixed by Lane B 2026-11-22):** was Partial: The farm truck's wheels don't roll (baked into its model).
396. **Done (re-checked by Lane B 2026-11-22: the contest stage is Art.Stage from art/blender/contest.py; finds draw their meshes in CollectClient; the prologue podium is PrologueArtKit's Podium):** Collection finds, the contest stage and the podium are plain parts.
397. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 397"; status fixed by Lane B 2026-11-22):** was Partial: The WANTED poster's paper and SurfaceGui, and the nemesis heads' eyes, domes, antennas and cannons, are plain parts.
398. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 398"; status fixed by Lane B 2026-11-22):** was Partial: 20 side styles (reputation gear in side colours) reuse old block gear shapes.
399. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 399"; status fixed by Lane B 2026-11-22):** was Partial: The cat on the crane is plain parts.
400. **Partial:** Load-test bots use plain bodies (Studio only, fine to leave).
401. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 401"; status fixed by Lane B 2026-11-22):** was Partial: Giver "!" markers and the map's giver dots are plain dots.
402. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 402"; status fixed by Lane B 2026-11-22):** was Partial: The Patch relay giver is a post, a box and a screen.
403. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 403"; status fixed by Lane B 2026-11-22):** was Partial: Places on the news cards have no picture (text on the plate), for example the Crater.
404. **Built, needs Studio (stale entry, checked by the missions lane 2026-11-22: fix-models):** was Missing: Leviathan Engine: parts not placed properly (nate). Its own art pass is also pending.
405. **Built, needs Studio (stale entry, checked by the missions lane 2026-11-22: fix-models):** was Missing: Fit check of every imported model in Studio (gear, weapons, bosses, props): nate says many models are "fine but misconfigured".
406. **Done (checked 2026-11-22, Lane B: the crowd wears the citizens' Roblox look since 2026-11-20, Decisions):** Prologue crowd: plain people. Check whether the Roblox-body crowd is in.
407. **Needs nate:** Concept art for the group page and update posts (Store Page). None exists.
408. **Needs nate:** nate approves the final looks of the vehicles, weapons, set pieces, bosses, finale creatures, Rogues File cards and side quest people (each is marked "placeholder until nate approves").
409. **Built, unproven:** Placeholder labels in code: about 200 PLACEHOLDER comments in about 110 files. Each should be gone or signed off before launch.
410. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 410"; status fixed by Lane B 2026-11-22):** was Partial: Tasks.md's placeholder list is out of date: it still says weapons, set pieces, bosses and finale creatures "wait for import", but they are all imported.

## 20. Performance

411. **Built, unproven:** Frame timing on every per-frame loop, device presets (phones low), and a slow phone steps down a preset by itself.
412. **Needs nate:** 30 bots hold the 16 ms server frame for 10 minutes (spec check 19).
413. **Needs nate:** 30+ fps on a mid-range phone flying the whole map at boost and fighting 20 robots (spec check 7).
414. **Needs nate:** Server memory under 2.5 GB at 30 players, and phone memory under 1.5 GB.
415. **Needs nate:** Join to control in under 10 seconds for a new player on a phone, and under 6 seconds for a returning player.
416. **Needs nate:** The hub's triangle count (about 264,000 with the new vehicles) on phones. The fallback is a lower render detail.
417. **Needs nate:** If 30 players fail on phones, set the cap to 24, then 20 (spec gate).
418. **Missing:** The server's player cap (30) is set in the game's settings when it is published.
419. **Needs nate:** Server network: 20 KB/s per player on average.
420. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 420"; status fixed by Lane B 2026-11-22):** was Missing: Preload the important art on the loading screen so it doesn't pop in. Preloading is used in only one place.

## 21. Multiplayer, PvP and safety rules

421. **Built, unproven:** PvP flag: off by default, from level 10, can't turn off for 60 seconds after PvP damage or inside the Crater. Blue ring for the Vigil, red for the Syndicate, round and square shapes for colourblind players.
422. **Built, unproven:** The Crater: forced PvP with a 5-second warning ring, a Leave button and +50% Renown.
423. **Built, unproven:** Safe areas: HQ, safehouses (radius 40) and mission rooms.
424. **Built, unproven:** 5 seconds of spawn protection that ends when you attack; respawn at one of 3 points per safehouse.
425. **Built, unproven:** PvP stat compression, supers at 60%, and diminishing stuns.
426. **Built, unproven:** Anti-farming: pay for only the first 2 wins on the same player in 30 minutes, nothing if 10+ levels below, half for the same side, and alt trades pay zero.
427. **Built, unproven:** Combat logging: leaving within 15 seconds of PvP damage counts as a defeat.
428. **Built, unproven:** PvP defeat costs a little unbanked Credits (5% above 500, max 300); bank them in 3 seconds at a safehouse.
429. **Needs nate:** The 30-minute exploit test: toggle spam, combat logging, alt farming, speed hacks, remote fuzzing, duplication (spec check 28, the M8 gate).
430. **Built, unproven:** The PvP leaderboard pays cosmetics only.

## 22. Economy and monetization

431. **Built, unproven:** Currencies: Credits (on hand and banked), Renown, Lumen Dust, Fame and Infamy, and Trust and Fear reputation.
432. **Built, unproven:** Earn formulas and sinks; bonuses capped at x4.
433. **Built, unproven:** Economy sim: 1,000 heroes over 10 hours reach a median of level 24.
434. **Needs nate:** Balance: nate kept Credits x1.4 and Renown x0.35 until soft-launch data. Revisit after the playtest.
435. **Built, unproven:** Level cap 50 (about 46.5 hours to 40 and 91.5 hours to 50 in the sim) and Legacy rebirth at 50.
436. **Built, unproven:** Gear: 5 tiers, 8 slots, upgrades +1 to +10, salvage, retune, 5 Epic sets and 8 Legendary perks. Every look is a real model.
437. **Built, unproven:** Drop odds shown in LOOT INFO, with pity counters.
438. **Needs nate:** Review the loot odds shown to players against the live config.
439. **Built, unproven:** HQ for each side with stations, the Trophy Wall, dummies, the boss sim, offline drones (8-hour cap) and Legacy statues.
440. **Built, unproven:** Gizmo's shop: base styles for Credits.
441. **Built, unproven:** Level unlock ladder (Contract Board and Rogues File at 4, PvP flag at 10, second loadout at 15, Epic drops from 20, Legendary from 30, the Legacy cap).
442. **Built, unproven:** Fame and Infamy ranks 1 to 10 with titles, emotes, styles, a landing pose and a gold plate trim; Trust and Fear reputation, ranks 1 to 5.
443. **Built, unproven:** Legacy rebirth: the hero becomes an HQ statue, keeps every unlock, up to 5 ranks (+10% Renown each), with a 150-piece stash.
444. **Built, unproven:** HQ upgrades for Credits (levels 2 to 6) and free class or path respec rules.
445. **Built, unproven:** Second loadout, and Quick Swap (change loadout anywhere outside combat) as a pass.
446. **Built, unproven:** Respawn screen: a safehouse choice list, a 5-second timer and a Choose Loadout button.
447. **Built, unproven:** Robux shop with 6 tabs, open only in HQ, safehouses and the menu.
448. **Needs nate:** Create every Robux product and pass on the dashboard and put the ids in the game. 49 products are 0 today: 7 costume packs, the starter pack, slot 4, 10 tints, 8 emotes, 4 landing poses, 5 Exotic weapons, the Hero Pass and 10 travel styles.
449. **Needs nate:** Create the 2 game passes (Quick Swap 149 and 2x Credits and Renown 249) and put their ids in. Both are 0.
450. **Needs nate:** Set the prices (all are guesses). The starter pack is ready for a 49 / 79 / 99 test.
451. **Built, unproven:** Hero Pass: 8 weeks, 40 tiers, a free track with 15 looks and a paid track with 30 looks for 499 Robux, no tier skips.
452. **Needs nate:** Set the Hero Pass season 1 start week to the launch Monday. Today it guesses 2026-11-30.
453. **Partial (Lane B, gaps58, 2026-11-22: season 2 "Riptide" built; the new power set is the missions lane's, EL 486):** Hero Pass season 2 and later: rewards, looks and a new power set each season (spec Update 2). Season 2 has 8 weekly episodes, 40 free and 40 paid tiers, 5 motion-captured dances (The Twist, Curtsey, High Five, Happy Dance, Chicken Dance), the Tidecaller suit, cape, mask and boots, 15 titles, 4 trims, 5 sea tints, 4 HQ props and 10 travel styles (Sea Spray, Riptide; save v19). Season 3 needs pass.titles words(2) and new looks. Studio 1512-1516.
454. **Needs nate:** Private server price.
455. **Needs nate:** Re-check Roblox's rules on paid random items and DevEx. Nothing is random or stat-changing.
456. **Built, unproven:** Live tuning: change numbers in a DataStore without a new build, within safe ranges.
457. **Missing:** Rewarded video ads: not at launch (spec). Re-check the rules later.

## 23. Saves and data

458. **Built, unproven:** Session-locked saves with versions and repair on load, autosave every 120 seconds and on big events, and saving everyone within 4 seconds when the server closes.
459. **Needs nate:** Turn on Studio access to API services and test saves in a published place.
460. **Needs nate:** Rejoin restores gear, ranks, styles, level, choices and points, and a second server can't open the same profile (spec check 15).
461. **Needs nate:** A forced server crash loses at most 120 seconds of progress (spec check 16).
462. **Built, unproven:** Purchases are granted once and never twice from a replayed receipt.
463. **Needs nate:** Test purchases in Studio grant once (spec check 35).
464. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 464"; status fixed by Lane B 2026-11-22):** was Missing: A data-deletion (right to erasure) handler for Roblox's requests. No process is written down.
465. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 465"; status fixed by Lane B 2026-11-22):** was Missing: A backup and restore plan for player data if a bad build corrupts saves (migration rollback). Only repair on load exists.

## 24. Safety and moderation

466. **Built, unproven:** No typed text anywhere: names from wheels, and contest themes, nemesis taunts and badges from fixed lists.
467. **Built, unproven:** Report on every name plate with fixed reasons, quick-mute, and Roblox's own Report Abuse.
468. **Built, unproven:** Strikes: 3 in 10 minutes kicks the player with a plain message. Repeats go to a review queue; there are no automatic bans.
469. **Needs nate:** Read the review queue by hand now and then.
470. **Needs nate:** Confirm the in-game Report, mute and default chat meet Roblox's current rules.
471. **Needs nate:** Run the Roblox content maturity questionnaire on the playable build. Expect Moderate (9+).
472. **Needs nate:** Re-check Roblox's PvP rules (opt-in, nothing forced below level 10).
473. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 473"; status fixed by Lane B 2026-11-22):** was Missing: Age and region checks (PolicyService) for paid items and social features. Not used anywhere.
474. **Needs nate:** Name and look check: no copied superhero or anime names, emblems or colour-and-symbol combos in the shop or the emblems (spec check 42).

## 25. Analytics

475. **Built, unproven:** Custom events and 5 funnels (Onboarding, Combat, PvP, Story, Purchase) with MMO steps, inside a per-minute budget.
476. **Built, unproven:** Device telemetry: fps samples by device class.
477. **Needs nate:** Check Roblox's current limits on custom events against the game's 116 event and field names, including promo_claim and rogues_page.
478. **Needs nate:** Confirm the events and funnels show in the Creator Dashboard a day after the first testers.
479. **Needs nate:** Soft Launch Plan: point the D1 KPI at the dashboard's Retention page (a one-line edit in nate's doc).
480. **Built, needs Studio (stale entry: built by the list-combat pass, see Decisions "Everything Left 480"; status fixed by Lane B 2026-11-22):** was Missing: Error reporting: server errors appear in Studio's red box and are counted, but nothing reports client errors to analytics or tracks crash-free sessions.

## 26. Later phases and updates from the spec (all missing unless marked)

481. **Built, unproven:** Update 1: Farmland zone, all 8+ side quests (16 chains built), daily quests and login streak, creator codes and the group cosmetic.
482. **Built, needs Studio (see 250, Studio 1340-1353):** was Missing: Update 1: Doctor Drizzle world boss.
483. **Done (Lane B 2026-11-23, Studio 1546):** Update 1: squads polish. Squad mates' health bars, DOWNED and distance on the squad list, sent at once when a mate goes down; a LOOKING FOR A SQUAD toggle that tags you [LOOKING] on others' lists (sorted first).
484. **Done (Lane B, gaps58, 2026-11-22):** Update 1: invite cosmetic. Built as "play with a friend" (decision card, coordinator picked my recommendation while nate is away; nate can change it): the Pair emblem (mark at 1 session with a Roblox friend on the server, badge at 3, crest at 5). Studio 1505.
485. **Built, unproven:** Update 2: visit a friend's HQ.
486. **Built, unproven (missions lane, destroy-all 9267c0de, Studio 1380-1395):** Gale, the wind path (the Elemental's tenth, 8 abilities, Howling Funnel super), free on season 2 Riptide tier 11, never sold; icons sheet 22 needs nate's upload, wind sounds are placeholders for Lane B. Was partial: Update 2: the first season pass is built, but the new power set it should bring is missing.
487. **Built (Lane B, gaps58, 2026-11-23):** Update 2: the weekly villain plot. 8 Syndicate plots, one a week (Config.Plots, Shared.PlotRules, Server.PlotService): villains' incidents and contracts push the server's plot on, heroes' push it back (the plot's own incidents count triple); pulled off starts its city event and pays the villains who pushed, foiled pays the heroes; shown in PASS > EPISODE and by toasts. Studio 1517.
488. **Covered (missions lane decision 2026-11-23): the 5 archetypes' 28 power paths are the subclasses; no extra class layer unless nate asks.** Phase 2 (Ironmere): 8 subclasses.
489. **Covered (missions lane decision 2026-11-23): the Gadgeteer is the Rogue's Engineer path; a separate class only if nate asks.** Phase 2: the Gadgeteer class with 2 subclasses (Gadgeteer exists today only as a Rogue path).
490. **Missing:** Phase 2: map control (3 to 5 control points per region, weekly reset) and forced PvP in those areas. **Built (Lane B, 2026-11-23, c3049a77, bundle lane-b-control):** 12 control rings (3 a district) as forced-PvP zones with the Crater warning and LEAVE first, level 10+ only; captures pay (4 an hour cap), weekly district holders; rings, columns, PVP ZONE signs and radar diamonds. Studio 1542-1544.
491. **Built, needs Studio (missions lane sweep 2026-11-22, Studio 1456-1458):** was Missing: Phase 2: bounties on players (high Infamy and win streaks) and the Bounty Hunter job.
492. **Built (Lane B, 2026-11-23, lane-b d2fae467, Studio 1539-1541):** Phase 2: the Scout and HQ Operator jobs. Journal JOBS tab, one job at a time with ranks 1-10, utility perks and titles; Scout earns from beacons, sunken caches and lore pages, and its Danger ping sweeps robots into squad markers; HQ Operator earns from drone hauls and an ops desk of real-time ops for Credits and Dust (Config.Jobs, Shared.JobRules, JobService; Decisions 2026-11-23). Bounty Hunter job built too (Lane B, 2026-11-23 lane-b 58176385, Studio 1566): earns from collected bounties, paid PvP wins and control points; radar bounty marks, more bounty Credits, the top bounty tracker. Not built: Phase 3's five jobs (503). The save bump to v23 lands on gaps68.
493. **Missing:** Phase 2: Ironmere, a second handcrafted city as its own place.
494. **Built, needs Studio (missions lane, Act 3 merged to destroy-all 2026-11-22, Studio 1400-1426; DRAFT lines, placeholder pockets and comic pages):** was Missing: Phase 2: Act 2 (see section 14).
495. **Built, needs Studio (missions lane, 2026-11-23, next place gaps65: a defeated world boss rolls a Mythic piece by contribution 1/2/4%, level 40, pity 40 fights, never sold; red aura PLACEHOLDER ART; Studio 1427-1429, 1445-1449):** Mythic drops from world bosses (level 40+, pity), 3 bonuses, a perk and a red aura, never sold. Was partial: Phase 2: Mythic gear (red, main plus 3 bonuses, a perk and an aura from season world bosses). It is only a tier row today.
496. **Built, unproven:** Phase 2: level cap 45. Done early: the cap is already 50.
497. **Missing:** Phase 3 (The Far Shard): the orbit zone above the clouds, with other planets hanging in a space sky.
498. **Missing:** Phase 3: fly-in planet travel: fly into a planet's ring, a 4-second atmosphere entry, the teleport, then burst out of the clouds above the new planet still flying. Friends within 40 studs travel together.
499. **Missing:** Phase 3: a spaceport ship for players who can't fly or are on low-end phones (5-second cutscene, same teleport).
500. **Missing:** Phase 3: the moon Calder as its own place (the place table has an empty slot for it).
501. **Built (missions lane, 2026-11-22; re-marked 2026-11-23): the party teleport helper and place ids in Config.Places.** Phase 3: the party teleport helper and place ids in the config.
502. **Built, needs Studio (missions lane, Act 3 merged to destroy-all 2026-11-22, Studio 1400-1426; DRAFT lines, placeholder pockets and comic pages):** was Missing: Phase 3: Act 3 (see section 14).
503. **Missing:** Phase 3: the other 5 jobs.
504. **Built, unproven (missions lane, re-marked 2026-11-23):** far more than 2 new power sets are in: Nature, Time, Dark, Sound, Morph, Reality, Magnetism, Mimic, Energy and Gale (28 paths). Was: Phase 3: 2 new power sets.
505. **Built, unproven:** Phase 3: level cap 50. Done early.
506. **Needs nate:** Phase 3 test: travel under 20 seconds door to door, with parties arriving together.
507. **Missing:** Phase 4 (only if earning): procedurally generated planets from biome kits.
508. **Missing:** Phase 4: cross-planet events.
509. **Needs nate:** Open call 5: Ironmere, orbit and Calder become the Act 2 and 3 places, or new places from the lore, or are cut.
510. **Needs nate:** Open call 4: the first system after launch (recommended: bounties and jobs).
511. **Needs nate:** Open call 6: who writes the weekly content (recommended: Claude writes standalone task force legs).
512. **Needs nate:** Open call 9: a paid AI 3D tool or Blender only (recommended: Blender only, which costs nothing).
513. **Needs nate:** Draft names: reply "old -> new" in Draft Names.md, or approve them.
514. **Needs nate:** Open calls 9 to 25 in Open Calls.md (friend HQ visits, prologue chase repair, no skip on the ceremony, prologue timing, the unbreakable building under beacon 2, how often weekly boards save, PvP funnel order, the Rogues File event, renaming "Sprocket", the Deep Diver and Cooling Down renames, British spelling, the store icon test, escort vehicle models, the fakes' looks, the city vehicles). Each is built with a recommended pick and waits on an OK.

## 27. Testing in Studio

1,322 Studio checks sit in 155 lists in Tasks.md. None of them is ticked: no person has run a list and written down the result. Each list is one line below.

515. **Built, unproven:** Studio list: "Spider-Man swinging (2026-11-19, pt-swing)" (10 checks)
516. **Built, unproven:** Studio list: "Villain name cards and catalog beards (2026-11-19, gap-villains)" (5 checks)
517. **Built, unproven:** Studio list: "News screens and name card art (2026-11-19, gap-news)" (7 checks)
518. **Needs nate:** Play build: "Playtest gaps7: start here (2026-11-19, build playtest-gaps7)" (8 checks)
519. **Needs nate:** Play build: "Playtest gaps6: start here (2026-11-19, build playtest-gaps6)" (2 checks)
520. **Needs nate:** Play build: "Playtest gaps5: start here (2026-11-19, build playtest-gaps5)" (2 checks)
521. **Needs nate:** Play build: "Playtest gaps4: start here (2026-11-19, build playtest-gaps4)" (3 checks)
522. **Needs nate:** Play build: "Playtest gaps3: start here (2026-11-19, build playtest-gaps3)" (3 checks)
523. **Needs nate:** Play build: "Playtest gaps2: start here (2026-11-19, build playtest-gaps2)" (5 checks)
524. **Needs nate:** Play build: "Playtest gaps1: start here (2026-11-19, build playtest-gaps1)" (6 checks)
525. **Built, unproven:** Studio list: "Ceremony prologue art (2026-11-19, gap-prologue)" (7 checks)
526. **Built, unproven:** Studio list: "Hideout art pass: the HQ room shells and textures (2026-11-19, branch gap-hideout)" (8 checks)
527. **Needs nate:** Play build: "Playtest combined 2: start here (2026-11-19, build playtest-combined2)" (3 checks)
528. **Needs nate:** Play build: "Playtest combined: round 1 (2026-11-19, build playtest-combined)" (7 checks)
529. **Needs nate:** Play build: "Playtest art3: start here (2026-11-18, build playtest-art5)" (5 checks)
530. **Needs nate:** Play build: "Playtest art2: the first-session list (2026-11-18)" (13 checks)
531. **Built, unproven:** Studio list: "Comic icons 2: the open world and the books (2026-11-19, gap-icons2)" (11 checks)
532. **Built, unproven:** Studio list: "Rogues File portraits (2026-11-18, art pass)" (7 checks)
533. **Built, unproven:** Studio list: "HQ meshes: the Safehouse and the Foundry (2026-11-18)" (11 checks)
534. **Built, unproven:** Studio list: "Vehicle meshes: the escorts and the hub's cars (remade 2026-11-19 after "vehicles look like trash")" (5 checks)
535. **Built, unproven:** Studio list: "Seams review: travel, wrecks, popups, analytics, HQ visits (2026-11-18)" (8 checks)
536. **Built, unproven:** Studio list: "Hero creator art: suits, emblems, masks and capes (2026-11-18, overnight item 12)" (8 checks)
537. **Built, unproven:** Studio list: "Calls batch: chase row repair, two renames, rogues_page (2026-11-18, interim picks for nate to OK)" (5 checks)
538. **Built, unproven:** Studio list: "Hero creator art round 2: helmets, gloves, boots, coats, auras and trails (2026-11-18)" (9 checks)
539. **Built, unproven:** Studio list: "Hero creator art round 3: belts, shoulders, back bling, headwear, hair, eyes and the small slots (2026-11-18)" (8 checks)
540. **Built, unproven:** Studio list: "Weapon meshes and holds (2026-11-18)" (10 checks)
541. **Built, unproven:** Studio list: "Set piece meshes (2026-11-18, overnight item 10)" (11 checks)
542. **Built, unproven:** Studio list: "Text pass: wording, spelling and old names (2026-11-18)" (8 checks)
543. **Built, unproven:** Studio list: "Onboarding: the first 60 seconds (2026-11-18)" (12 checks)
544. **Built, unproven:** Studio list: "Robot looks: the famous fakes, toys and Salt Dogs (2026-11-18, overnight item 11)" (7 checks)
545. **Built, unproven:** Studio list: "Travel audit: underwater, vehicles, citizens, travel (2026-11-18)" (9 checks)
546. **Built, unproven:** Studio list: "WP12: visit a friend's HQ (2026-11-18)" (12 checks)
547. **Built, unproven:** Studio list: "Side quest juice and beacon roofs (2026-11-18)" (9 checks)
548. **Built, unproven:** Studio list: "City and destruction audit (2026-11-18)" (8 checks)
549. **Built, unproven:** Studio list: "Audit: analytics and funnels (2026-11-18)" (8 checks)
550. **Built, unproven:** Studio list: "WP10: group-join piece and creator codes (2026-11-18)" (9 checks)
551. **Built, unproven:** Studio list: "WP11: story acts (2026-11-18)" (6 checks)
552. **Built, unproven:** Studio list: "WP8: live tuning from Balance_v<N> (2026-11-18)" (7 checks)
553. **Built, unproven:** Studio list: "WP9: HQ WANTED poster and nemesis heads (2026-11-18)" (8 checks)
554. **Built, unproven:** Studio list: "WP6: robot combat depth (2026-11-18)" (8 checks)
555. **Built, unproven:** Studio list: "Rogues File and Journal tabs (2026-11-18, WP3 and WP7)" (9 checks)
556. **Built, unproven:** Studio list: "Weekly boards (2026-11-18, WP2)" (9 checks)
557. **Built, unproven:** Studio list: "Perf fixes (2026-11-18)" (8 checks)
558. **Built, unproven:** Studio list: "WP4 and WP5: MMO funnel, favorite prompt, REMATCH, Suspicious Hero (2026-11-18)" (9 checks)
559. **Built, unproven:** Studio list: "WP1: daily login streak and daily quests (2026-11-18)" (10 checks)
560. **Built, unproven:** Studio list: "Combat fixes: speed caps, leaps, PvP rules, cooldowns (2026-11-18)" (8 checks)
561. **Built, unproven:** Studio list: "Comic UI look (2026-11-18, branch quality-ui)" (5 checks)
562. **Built, unproven:** Studio list: "UI fixes: panels, keys, phones (2026-11-18)" (12 checks)
563. **Built, unproven:** Studio list: "Side quest people and finale models (2026-11-18, art pass)" (9 checks)
564. **Built, unproven:** Studio list: "Data fixes: saves, Robux, moderation, HQ (2026-11-18)" (10 checks)
565. **Built, unproven:** Studio list: "Story fixes: missions and the prologue (2026-11-18)" (9 checks)
566. **Built, unproven:** Studio list: "Open-world fixes (2026-11-18)" (10 checks)
567. **Built, unproven:** Studio list: "Side quest server fixes (2026-11-18)" (7 checks)
568. **Built, unproven:** Studio list: "Lore step 12: the city remembers (2026-11-17, nate's lore)" (11 checks)
569. **Built, unproven:** Studio list: "Lore step 9: The Crater and your double (2026-11-17, nate's lore)" (7 checks)
570. **Built, unproven:** Studio list: "Lore step 8: world bosses (2026-11-17, nate's lore)" (11 checks)
571. **Built, unproven:** Studio list: "Origin lines: The Ashgrove Test, Starblood Calling, The Last Owner, Suit Recall, The Taken Master (2026-11-17, nate's lore, build plan step 11)" (9 checks)
572. **Built, unproven:** Studio list: "Character lines: The Last Partner, Finding Lark, Hostile Takeover, The Scoop (2026-11-18, nate's lore, build plan step 11)" (10 checks)
573. **Built, unproven:** Studio list: "Chain 7: The Sunken City, Underwater (2026-11-17, nate's lore, build plan step 11)" (13 checks)
574. **Built, unproven:** Studio list: "Chain 6: The Pit, the Old Quarry (2026-11-17, nate's lore, build plan step 11)" (12 checks)
575. **Built, unproven:** Studio list: "Chain 5: The Salt Dogs, the Coast (2026-11-17, nate's lore, build plan step 11)" (13 checks)
576. **Built, unproven:** Studio list: "Chain 3: Wind-Up Lane, the Suburbs (2026-11-17, nate's lore, build plan step 11)" (12 checks)
577. **Built, unproven:** Studio list: "Chain 1: the Hero Academy (2026-11-17, nate's lore, build plan step 11)" (11 checks)
578. **Built, unproven:** Studio list: "Chain 2: the Gala Heist (2026-11-17, nate's lore, build plan step 11)" (11 checks)
579. **Built, unproven:** Studio list: "Chain 4: The Harvest King (2026-11-17, nate's lore, build plan step 11, Farmland)" (11 checks)
580. **Built, unproven:** Studio list: "Lore step 10: side quest framework (2026-11-17)" (9 checks)
581. **Built, unproven:** Studio list: "Lore step 7: cinematic layer (2026-11-17, nate's lore K1 to K3)" (11 checks)
582. **Built, unproven:** Studio list: "Vigil HQ under the plaza (2026-11-17, nate's lore plan Q1/Q2)" (7 checks)
583. **Built, unproven:** Studio list: "Lore step 6: guides (2026-11-17)" (10 checks)
584. **Built, unproven:** Studio list: "Weighty hits (2026-11-17, build playtest-hits)" (6 checks)
585. **Built, unproven:** Studio list: "Uploaded art (2026-11-17, build playtest-art)" (6 checks)
586. **Built, unproven:** Studio list: "Lore step 5: Act 1 (2026-11-17)" (11 checks)
587. **Built, unproven:** Studio list: "Lore step 3: the Ceremony prologue (2026-11-17)" (17 checks)
588. **Built, unproven:** Studio list: "Lore step 4: famous fakes and your twin (2026-11-17)" (8 checks)
589. **Built, unproven:** Studio list: "Lore step 2: creator first and origins (2026-11-17)" (10 checks)
590. **Built, unproven:** Studio list: "Lore step 1: renames (2026-11-17)" (6 checks)
591. **Built, unproven:** Studio list: "New robot types: review fixes (2026-11-17)" (8 checks)
592. **Built, unproven:** Studio list: "More activities (2026-11-17)" (6 checks)
593. **Built, unproven:** Studio list: "New robot types: looks and effects (2026-11-17)" (10 checks)
594. **Built, unproven:** Studio list: "Level cap 50 (2026-11-17)" (7 checks)
595. **Built, unproven:** Studio list: "M1 Move and fight slice" (22 checks)
596. **Built, unproven:** Studio list: "M2 Classes, abilities, enemies" (15 checks)
597. **Built, unproven:** Studio list: "M3 Gear, loot, saves" (19 checks)
598. **Built, unproven:** Studio list: "M4 World generator, 30-player gate" (12 checks)
599. **Built, unproven:** Studio list: "M5 Destruction v1" (11 checks)
600. **Built, unproven:** Studio list: "Red Faction destruction (2026-11-16)" (8 checks)
601. **Built, unproven:** Studio list: "Superhuman android robots (2026-11-16)" (7 checks)
602. **Built, unproven:** Studio list: "Blender robot meshes (2026-11-16)" (8 checks)
603. **Built, unproven:** Studio list: "Hero body on the R15 rig (2026-11-16)" (8 checks)
604. **Built, unproven:** Studio list: "Hero creator and weapons, first slice (2026-11-16)" (10 checks)
605. **Built, unproven:** Studio list: "Remade bosses (2026-11-17)" (10 checks)
606. **Built, unproven:** Studio list: "Downtown kit block (2026-11-17)" (10 checks)
607. **Built, unproven:** Studio list: "City kit: the whole city (2026-11-17)" (11 checks)
608. **Built, unproven:** Studio list: "Bigger Downtown and Uptown (2026-11-17)" (8 checks)
609. **Built, unproven:** Studio list: "Skyscrapers (2026-11-17)" (5 checks)
610. **Built, unproven:** Studio list: "Heroes: a Roblox character in our own clothes (2026-11-17)" (7 checks)
611. **Built, unproven:** Studio list: "Robots: try both looks in game (2026-11-17)" (10 checks)
612. **Built, unproven:** Studio list: "Remade Spark Trooper (2026-11-17)" (8 checks)
613. **Built, unproven:** Studio list: "Phone pass (2026-11-17)" (7 checks)
614. **Built, unproven:** Studio list: "All power paths: new effects (2026-11-17)" (20 checks)
615. **Built, unproven:** Studio list: "H1 Block, breaker, interrupt (2026-11-17)" (10 checks)
616. **Built, unproven:** Studio list: "H2 Charge-up powers (2026-11-17)" (6 checks)
617. **Built, unproven:** Studio list: "H3 Pick up and throw (2026-11-17)" (8 checks)
618. **Built, unproven:** Studio list: "H4 Sidekicking and task forces (2026-11-17)" (10 checks)
619. **Built, unproven:** Studio list: "H5 Nemesis (2026-11-17)" (8 checks)
620. **Built, unproven:** Studio list: "H6: Mentors (2026-11-17)" (9 checks)
621. **Built, unproven:** Studio list: "H7: Badges, collections, costume contests (2026-11-17)" (12 checks)
622. **Built, unproven:** Studio list: "H8: Travel styles, weekly episodes, Hero Pass (2026-11-17)" (11 checks)
623. **Built, unproven:** Studio list: "Hold to aim and charge (2026-11-17)" (6 checks)
624. **Built, unproven:** Studio list: "Effects library (2026-11-17)" (5 checks)
625. **Built, unproven:** Studio list: "Hero animations (2026-11-17)" (6 checks)
626. **Built, unproven:** Studio list: "Creator pieces to 503 (2026-11-17)" (5 checks)
627. **Built, unproven:** Studio list: "All 36 weapons playable (2026-11-17)" (5 checks)
628. **Built, unproven:** Studio list: "Body sets (2026-11-17)" (4 checks)
629. **Built, unproven:** Studio list: "Everyone on R15 (2026-11-16)" (6 checks)
630. **Built, unproven:** Studio list: "17 paths, mobility and underwater (2026-11-16)" (12 checks)
631. **Built, unproven:** Studio list: "M12 Test and launch prep" (12 checks)
632. **Built, unproven:** Studio list: "M11 Juice, audio and wait fillers" (13 checks)
633. **Built, unproven:** Studio list: "M10 UI and phone pass" (16 checks)
634. **Built, unproven:** Studio list: "M9 Creator, HQ, shop, passes" (18 checks)
635. **Built, unproven:** Studio list: "M8 PvP, death, anti-exploit" (15 checks)
636. **Built, unproven:** Studio list: "M7 Opening, Act 1, missions" (14 checks)
637. **Built, unproven:** Studio list: "M6 Incidents, contracts, events, boss" (12 checks)
638. **Built, unproven:** Studio list: "Enemy motion (2026-11-18)" (3 checks)
639. **Built, unproven:** Studio list: "Creator and looks fixes (2026-11-18, nate's playtest)" (7 checks)
640. **Built, unproven:** Studio list: "NPC looks and creator Next (2026-11-19, nate's playtest 2)" (8 checks)
641. **Built, unproven:** Studio list: "kid-proof prologue (2026-11-18)" (6 checks)
642. **Built, unproven:** Studio list: "walls, speed jump, power animations (2026-11-18)" (4 checks)
643. **Built, unproven:** Studio list: "declutter and button reliability (2026-11-19)" (5 checks)
644. **Built, unproven:** Studio list: "nate's 2026-11-19 combat list (movement, destruction, effects, animation)" (9 checks)
645. **Built, unproven:** Studio list: "the comic icon set (gap-icons, 2026-11-19)" (5 checks)
646. **Built, unproven:** Studio list: "vehicles alive (2026-11-19, gap-vehicles)" (5 checks)
647. **Built, unproven:** Studio list: "Boss pass (2026-11-19: boss animation, telegraphs, the surge and the Blackout)" (11 checks)
648. **Built, unproven:** Studio list: "gap polish (2026-11-19)" (8 checks)
649. **Built, unproven:** Studio list: "city life and the comic map (2026-11-19)" (7 checks)
650. **Built, unproven:** Studio list: "Pocket kit (2026-11-19)" (7 checks)
651. **Built, unproven:** Studio list: "activity props and destruction decals (2026-11-19)" (6 checks)
652. **Built, unproven:** Studio list: "gap review fixes (2026-11-19)" (5 checks)
653. **Built, unproven:** Studio list: "gear looks as meshes (2026-11-19)" (8 checks)
654. **Built, unproven:** Studio list: "Deep art (2026-11-19)" (7 checks)
655. **Built, unproven:** Studio list: "picture tiles (2026-11-19)" (7 checks)
656. **Built, unproven:** Studio list: "comic art (2026-11-19)" (4 checks)
657. **Built, unproven:** Studio list: "pose tiles (2026-11-19)" (5 checks)
658. **Built, unproven:** Studio list: "Wrecks and the Crater (2026-11-19, gap-wrecks)" (7 checks)
659. **Built, unproven:** Studio list: "catalog faces and hair for the named cast (2026-11-19, gap-hairfit)" (6 checks)
660. **Built, unproven:** Studio list: "story props and the Echo Drone (2026-11-19, gap-story)" (6 checks)
661. **Built, unproven:** Studio list: "Pocket props and the plaza board (2026-11-19, gap-props2)" (6 checks)
662. **Built, unproven:** Studio list: "Crater ground and throw particles (2026-11-19, gap-fx3)" (5 checks)
663. **Built, unproven:** Studio list: "Pocket props, the second set (2026-11-19, gap-props3)" (6 checks)
664. **Built, unproven:** Studio list: "Boss stuck and anti-cheese (2026-11-19, pt-bosses)" (10 checks)
665. **Built, unproven:** Studio list: "lock-on, omnidirectional movement, knockback, block key, drops, swinging robots (2026-11-19, pt-combat)" (13 checks)
666. **Built, unproven:** Studio list: "popups, the contest card and building textures (2026-11-19, pt-ui)" (4 checks)
667. **Built, unproven:** Studio list: "bigger city and interactive street (pt-city, 2026-11-19)" (7 checks)
668. **Built, unproven:** Studio list: "Animation audit and pt-anims (2026-11-19, nate's playtest)" (5 checks)
669. **Built, unproven:** Studio list: "fit on Roblox's body (2026-11-19, pt-fit)" (5 checks)

## 28. Launch

670. **Needs nate:** Create the GitHub repo nrodrigue2004/Capeline and add it to the project. The code lives only in local copies and bundles today.
671. **Needs nate:** Publish the place privately from Studio and fill in the place ids (Brightharbor, and Calder later).
672. **Needs nate:** Check that Dev unlocks (unlock all styles, free ranks) are off before publishing. Both are off today.
673. **Needs nate:** Enable Studio access to API services.
674. **Needs nate:** Make the Roblox community group (an original name and emblem), put its id in the game and link it on the game page.
675. **Needs nate:** OK the group reward (the Spark Badge) and add creator codes.
676. **Needs nate:** Re-check Roblox's rules for group rewards and promo codes before turning them on.
677. **Needs nate:** Store icon: pick 2 or 3 to test (icon_maw is recommended, against icon_fake and icon_titan, plus the earlier icon_clash and icon_smash).
678. **Needs nate:** Thumbnails: pick from thumb_build, thumb_boss, thumb_twist, thumb_maw, thumb_deep, thumb_fakes and thumb_giant. thumb_boss and thumb_twist re-rendered 2026-11-23 with the final boss and fake art (copies in capeline/store/); nate picks.
679. **Done (Lane B, gaps53: Store Page.md's description, character list, line-up thumbnail and concept art briefs rewritten for the Vigil, the Syndicate, Crane, 5 archetypes and 27 paths and the world bosses):** The store description in Store Page.md still uses the old lore (4 classes, Volt, Frost, Titan, Pulse and Blade, Old Beacon, the Velvet Paw, the Null War-Frame). Rewrite it for the Vigil, the Syndicate, Crane, the 17 paths and the 3 world bosses.
680. **Needs nate:** Captions must match the live numbers (for example the boss timer).
681. **Built, needs nate (Lane B, gaps58, 2026-11-22):** A trailer video (an optional 4th thumbnail). A 28 s trailer (art/intro/trailer.py: the cold open chase and smashes, the store art and comic panels with feature lines, the CAPELINE slam, an end card with the DRAFT logo and PLAY NOW; the game's own chase music and victory sting) at art/export/intro/Trailer.mp4 and capeline/video/Trailer-gaps58.mp4. Uploading needs nate's Roblox ID check (Launch Checklist).
682. **Needs nate:** The playtest week: 20 testers on a private place, with at least 4 low-end phones, 6 mid phones, 2 tablets, 6 PCs and 2 controllers, and no crash report in one week. Write each session in the Build Log (it is empty today).
683. **Needs nate:** Quiet public launch with no ads for 2 weeks, then the first update.
684. **Needs nate:** Paid ads only after organic Day-1 return of at least 15%, following the Paid Ads Playbook. nate approves every budget.
685. **Needs nate:** Weekly 15-minute KPI routine, and the kill-or-scale call at 8 weeks live (scale, one 4-week fix sprint, or pause).
686. **Needs nate:** Live tuning: edit numbers through the Balance DataStore, and bump the balance version with each change.
687. **Needs nate:** Re-check Roblox's rules before launch (PvP, free-form creation, rewarded ads).
688. **Built, needs Studio (Lane B, 2026-11-22, Studio 1230):** Update log and news: a way to tell players what's new in each update (in-game news or a changelog). WHAT'S NEW in the MENU drawer plus one row on the WELCOME BACK card until read; update the notes each release (Launch Checklist).
689. **Done (Lane B, gaps58, 2026-11-22: notes/Content Calendar.md, copy in capeline/notes/; 6-week seasons need Config.Pass.weeks 8 to 6, nate's call):** A content calendar for after launch: an update every 2 to 3 weeks and a season every 4 to 6 weeks.


## 29. nate's asks on 2026-11-20 and 21, in his words (added 2026-11-21 00:20Z)

Owners: **Missions** = thread "Fix Capeline missions". **Prologue** = thread "Polish Capeline prologue and cinematics". **Hero Hall** = its own new thread. Everything stays open until nate sees it work in Studio.

From his 21:58Z playtest (build gaps21):
690. **Built, unproven (gaps24, Missions):** "got stuck after I told lodestar a fake name... can't get out safehouse". Fixed: LEAVE works with the choice card up.
691. **Built, unproven (gaps24, Missions):** "each mission needs to make sense for both sides" and "Too many missions just drop you straight into combat. No dialogue". People to talk to, clues and rescues, side-specific goals in missions 2-6.
692. **Built, unproven (gaps24, Missions):** "Warden in mission is way too tanky", "Bulwark big phase too tanky". About half the HP now.
693. **Built, unproven (gaps25, Missions):** "missions bring me to separate areas... should be places on the map... other players shouldn't be able to interrupt ur story". On the map, private, squads hidden from outsiders (nate: "Hide you fully").
694. **Built, unproven (gaps24, Missions):** Act 2 missions 1-2 (Most Wanted, The Line), DRAFT lines.
695. **Built, needs Studio (missions lane sweep 2026-11-22, Studio 1450-1455):** was Missing (Missions, later): "Evil twin should have same mobility, power, weapon? Appearance, everything". Today it copies the look and path only.
696. **Built, unproven (Creator/shop thread, 2026-11-21, gaps28):** No weapons in the Robux shop except the 5 Exotics (nate's card 03:08Z: "Robux only"); extra hero slots 99 Robux each, slots 4 to 10, bought in order; Robux items look higher quality (gold foil shop cards with a shine and PREMIUM tag, a gold star on pack pieces in the creator). Still to do: pack pieces themselves get a premium art pass in game (only their tiles changed). Studio list "Creator and shop fixes (gaps28)". Owner now Lane B (prologue/cinematics thread) for the premium art pass.
697. **Built, unproven (Creator/shop thread, 2026-11-21, gaps28):** Creator: faces (the head now always has a face decal to change; the real cause needs Studio), 14 more fantasy skins (Leaf, Moss, Sprout, Bark and more), every mask refit around the catalog eyes plus 8 masks remade in Blender, the emblem drawn with decals so it shows in the preview, angel and devil wings, 6 anime outfits (Academy Blazer, Sailor Top, Pilot Suit, Wanderer Haori, High Collar Jacket, Officer Coat), Shirts and Pants merged into the Top and Legs lists. Studio list "Creator and shop fixes (gaps28)".
698. **Built, unproven (Missions, 2026-11-21, next playtest place):** "i still dont see weapon powers". nate picked Mix (00:24Z): Mastery from use opens each weapon skill (Z X C V, at Mastery 0/25/75/150), then RANK UP 2 to 5 in POWERS, new WEAPON tab beside MOBILITY, same points and Credits as a power. Studio list 790-792.
699. **Built, unproven (Missions, 2026-11-21, next playtest place):** "a way for me to test everything easier" / "dev creator sends me to the prologue". Studio Test Lab (LAB beside DEV): any of the 36 weapons with Z X C V open, any path at level 40 and max ranks with TRY per ability, any mobility at any rank and move pick, cheats (god, cooldowns off, endless stamina, supers ready, heal), dummies with a damage readout, any robot, your evil twin, each world boss; START tab has Skip prologue and LEAVE LAB restores your build. Studio list 780-787.
700. **Built, unproven (hall1, Hero Hall):** Enterable Hall built in the Beacon Tower's base, plaza dressed as a hub; Studio 514-530. "still cant enter building by hub area and it doesnt look like a hub area". Hero Hall lobby, training floor, rooftop pad (nate 22:04Z).
701. **Built, needs Studio (Lane B, gaps43, Studio 1220-1223):** popups were already one queue (2026-11-19); the DAILY card now sits at the right edge on PC and tablets (centred on phones), and the daily tracker steps aside from the mission and quest trackers (the mission tracker already sits right under the top button row). Original: HUD: "too many popups", the mission tracker higher, the daily card out of the middle of the screen.
702. **Built, unproven (gaps22-23, Prologue):** untimed prologue QTEs, cutscene polish, context music, impact frames.

From his 00:15Z note on gaps25:
703. **Built, unproven (gaps26, Prologue):** "cutscenes and qtes get glitchy because there are active things going on in the world like cars and people walking... cameras get stuck in things... going through walls and objects constantly."
704. **Built, unproven (gaps26, Prologue):** "I absolutely hate that alarm noise." No siren anywhere now: the boss warning is a brass horn.
705. **Built, unproven (gaps26, Prologue):** "The zooming into the building after the prologue with capeline title is lame... Maybe the crane building." The title now rises up Crane Tower.
706. **Built, unproven (Missions, 2026-11-21, next playtest place):** end walls; the third room is now the Vigil HQ (pillars, stair, map wall, monitors, command table, couch, lockers, weapon rack); the tunnels dressed as an old maintenance line (rails, crates, barrels, rubble, puddles, red lamps). Box parts where no Blender look stands (PLACEHOLDER ART). "Safehouse still looks bad. why are there no walls? i can literally see the skybox." The tunnel's end walls are added in code; the look pass is next.
707. **Built, unproven (Missions, 2026-11-21, next playtest place):** "I can see the boss and i can see the park from really far but not the buildings or skyscrapers. Thats way more important." Every hub building (567) now draws a far stand-in in its own kit look with window bands (glass by day, lit after dusk) past the streaming edge. Streaming radius kept at 600 (Studio 766: try 800). Studio list 760-771.
708. **Built, unproven (gaps26, Prologue):** "Im still getting the silas crane tv on my screen i thought you fixed this." The HUD corner TV is off now (it had never been turned off).
709. **Built, unproven (Missions, 2026-11-21, next playtest place):** "The big words on the screen in the yellow font are too big... And the unlocks on the screen are too big." Stamps 260x80 to 210x60 (34 px word), level badge 150 to 116, big toasts 54/40 to 42/30 px, NEW MOVE card 360x240.

## 30. nate's asks from 2026-11-19 17:33Z to 2026-11-20 21:58Z that were never listed (added 2026-11-21 after a re-read of every thread, resolved ones too)

Re-read: the gap-list thread (all pages), this missions thread, the prologue thread, the Hero Hall thread and the project chat. The older resolved threads (lore, art merge, combat, UI/vehicles, creator, kid-proof prologue, overhaul) end before the 2026-11-19 audit, which already holds their asks in sections 1 and 2. "Built, unproven" here means notes/Decisions.md records it as built; nate has not seen it work.
710. **Built, unproven:** 11-19 20:06Z "how do i lock on with button?" (lock-on key exists; check it is shown on the HUD and in Settings).
711. **Built, unproven:** 11-19 20:42Z "unresponsive buttons when trying to talk to npcs or start side quests."
712. **Built, unproven:** 11-19 20:42Z "uptown buildings look weird with crazy colors and textures."
713. **Built, unproven:** 11-19 20:42Z "add a large park between uptown and downtown. like central park" (Brightwood Park, PLACEHOLDER NAME).
714. **Built, unproven:** 11-19 20:42Z "Clothes dont fit on certain body sizes."
715. **Built, unproven:** 11-19 20:42Z leap "wall climb similar to the old incredible hulk game" (grab a piece of the building, big vertical jump, grab the next).
716. **Built, unproven:** 11-19 20:42Z "only the flight can go through buildings. i want leap and superspeed as well but i also want to wall run."
717. **Partial:** 11-19 20:42Z "need better sounds badly" (sound passes done; nate has not judged them). Lane B 2026-11-22 (gaps46): 11 reward and story stingers now played by the orchestra (Studio 1232-1233).
718. **Built, unproven:** 11-19 20:42Z "i died and respawn and my gear didnt really fit me... my size reset."
719. **Built, unproven:** 11-19 20:42Z "whats the point of the player picking acrobat? it just seems so much worse."
720. **Built, unproven:** 11-19 20:42Z swinging onto invisible things when not in the city (Sky Hook), and wall crawling.
721. **Built, unproven:** 11-19 20:43Z "what are the mobility upgrades?" (20 mobility moves, ranks 3 and 5 a choice, approved 11-20 17:26Z "I like all of these ideas").
722. **Built, unproven:** 11-19 20:46Z "everyone should get a sprint with shift, superspeed is just way faster."
723. **Built, unproven:** 11-19 20:50Z "Next button in character creator is still super unresponsive" (and 21:01Z "i just have to keep spamming until it works").
724. **Built, unproven:** 11-19 21:01Z "dont have the player run to the gold marker. whole prologue needs to be cutscene with qtes until subway."
725. **Built, unproven:** 11-19 21:07Z "pools need to look better as well."
726. **Built, unproven:** 11-19 21:10Z "more bosses" (three DRAFT world bosses; names and looks wait on nate).
727. **Built, unproven:** 11-20 00:03Z "stamina/boost should refill quicker."
728. **Built, unproven:** 11-20 06:58Z music starts at 2 and sound effects at 5.
729. **Built, needs Studio (stale entry, checked by the missions lane 2026-11-22: real terrain damage (EL 734)):** was Partial: 11-20 06:58Z "weapons/powers aren't really causing any sort of destruction. the mobility is" (built in gaps12; nate's 11-21 00:20Z "still not noticing any terrain damage or craters" says it still doesn't read in play, see 734).
730. **Partial (ongoing pillar):** 11-20 07:11Z "the first 30 minutes are the most important part of the game. Needs to be fun, gripping, intriguing, for all players", 07:13Z "the first 30 seconds are almost as important", and "Keeping a recurring player base", with ideas welcome. First-30 rounds 1-4 and retention rounds built; keep proposing more.
731. **Built, unproven:** 11-20 07:15Z the opening: "Instead of making comic quicker either change it or make it look better... maybe just turn it into cutscenes... it didn't explain enough. Exposition needs to be short but the player should understand the world better and why they are there", 07:16Z "make sure it looks very nice and isn't boring."
732. **Built, unproven (gaps26, Prologue):** 11-20 19:56Z "not a fan of the silas crane live tv" (same as 708, still showing on 11-21).
733. **Built, unproven (Missions, 2026-11-21, next playtest place):** 11-20 21:58Z "Need further draw distance and windows should appear from further away" (with 707): far skyline stand-ins with window bands; lit windows reach 260/420/700 to 360/600/900 studs.
734. **Built, unproven (Missions, 2026-11-21, next playtest place):** 11-21 00:20Z "Also I'm still not noticing any terrain damage or craters." Hits under the 1,500 crater line now leave scorches (basic hits) and dents with rim chips (skills, thrown cars, slammed robots, hard landings), 45 s, capped; big dents dig park lawn and seabed Terrain and fill back. Hard ground landings (90+ studs/s) now hit robots and can crater. Studio list 760-771.
735. **Built, unproven (Weathers, 2026-11-21, gaps29):** 11-20 21:59Z "Add in different weathers too." nate picked all six on 22:05Z. Built: snow (flakes, white roof caps and pale lawns as it settles, melting after), blizzard (after snow), heatwave (orange haze, heat shimmer), windy days (leaves and paper blowing, flags whipping, wind at street level), lightning storms (bolts break pieces off roofs near heroes, never hurt anyone), aurora nights. Weather name on the radar clock; DEV Weather and Lightning strike buttons. Studio list 840-857. Owner: "Add Capeline weathers and alien planet" thread.
736. **Deferred (nate 2026-11-21 02:48Z: "you can wait on the different planets until later"):** 11-20 22:00-22:02Z planet travel: the spec's 3 places (Ironmere, the orbit zone, the moon Calder) and one alien planet. nate picked "Space in this place" on the card. Already coded and tested but switched OFF (Config.Space.on = false, in gaps29): the Orbit Gate over the Hero Hall roof, a spaceport counter, the Orbit Station with every planet and approach ring, 4 s entry and arrival burst, friends travel together, the moon Calder and the alien planet Thalyx (DRAFT name, crystal jungle look not yet picked). Left when resumed: nate's alien planet look and name, what to do on each world, a Studio pass. Owner: "Add Capeline weathers and alien planet" thread.
737. **Built, needs Studio (Lane B, gaps58, 2026-11-22; the hub round the Hall was already built, Config.Hall.plaza; now four hangouts with real doors: Starlite Diner, The Rusty Hook (villains), Vigil Rec Room (heroes), Crane Tower lobby; seats, hosts, jukebox, boards, squads and contracts; map markers; Studio 1506-1509; names DRAFT):** 11-20 22:06Z "the area around the enterable building should be a hub too. Maybe we add more enterable areas around the map" (Mix: a diner, a Syndicate bar in the Docks, a Vigil rec room in Uptown, Crane Tower's lobby).
738. **Built, unproven (Prologue):** 11-20 22:06Z "Do we have impact frames as well?" (gaps22).
739. **Needs nate:** 11-20 22:01Z "So if we don't load the entire map at the start you're telling me it will be faster" (streaming question; answered in chat; the far-loading fix is 707/733).
740. **Built (missions lane, gaps57; re-marked 2026-11-23): all 6 Act 2 and 6 Act 3 missions, both endings; Studio 1310-1333, 1400-1426.** Acts 2 and 3: 6 missions each (approved 11-19 in "Plan Capeline Acts 2 and 3"); Act 2's first 2 are built (694), 4 of Act 2 and all 6 of Act 3 are left.

## 31. nate's asks on 2026-11-21 02:36Z (gaps27 playtest), in his words

741. **Built, unproven (Missions, 2026-11-21, next playtest place):** "swing doesnt work when carrying objects only throw does." Carried props now swing too (click swings, hold throws). Studio 820.
742. **Built, unproven (Missions, 2026-11-21, next playtest place):** "I think the phase ability is kinda lame for flying." Phase Rush: double-tap Boost in flight dashes 70 studs along the stick or camera, stuns what it passes, shockwave at the end. Studio 821.
743. **Built, unproven (Missions, 2026-11-21, next playtest place):** "I think you misunderstood when i said i wanted terrain damage. I want ACTUAL terrain damage not just decals." (gaps27 scorches and dents are not enough: the ground itself must break.) Ground parts (roads, sidewalks, plazas, fields, hub grass) now cut real holes on the server you can stand in: dirt walls, rock floor, rubble, tilted broken slabs, flying chunks; skills, thrown cars, pounds, landings and slammed robots dig (600+ structure damage, holes 4.8 to 22 studs, up to 15 deep after repeat hits); basic hits stay scorches; capped; exact restore after 180 s; never near spawns, beacons, safehouses or mission sites; private runs never cut the shared ground. Studio 850-859. Known gap: robots may float over holes.
744. **Built, unproven (Missions, 2026-11-21, next playtest place gaps33):** "Should we add any stealth mechanics?" (Mix) Every hero can sneak (CapsLock, a held L3 or the SNEAK button). Robots have sight cones and hearing and react "?" then "!". Sneak takedowns from behind or above. The Rogue gets a 6 s cloak and stronger decoys. Quiet-route bonuses are on the Safehouse gauntlet and The Line alarms. Studio 890-899.
745. **Built, unproven (Lane B, 2026-11-22, playtest gaps44):** "We should probably add more anime customization." An anime pack of 16 earned pieces with real meshes: cloth face mask, shadow hood, oni half mask, kitsune mask, training and plate headbands, wanderer's kasa, side mask, back katana, twin blades, giant blade, jutsu scroll, battle wraps, plated bracers, long scarf, turned-up collar. Studio 1224-1228.
746. **Built, unproven (Missions, 2026-11-21, next playtest place):** "Some of the two handed animations get wonky and his arms get twisted up." AnimIK rewritten: hand stays on the weapon, forearm takes the roll, no elbow flips, extra in-between frames. Studio 830 (a few very fast sweeps may still snap).
747. **Built, unproven (Missions, 2026-11-21, next playtest place):** "Maybe work on some names. Like the shield. all the abilities start with shield so they all say shield on the hud." 21 moves renamed (DRAFT names) so no weapon or path repeats a first word; HUD words fall back to the last word. Studio 840.
748. **Built, unproven (Missions, 2026-11-21, next playtest place gaps42):** "I think some abilities could be more distinct and look more distinct. A lot of them look very samey." Each of the 11 original paths now has its own signature on every cast and hit: forked arcs, rime crystals, flame tongues, ground cracks, surf, shock rings, speed lines, forge sparks, psychic ripples, prisms, sword-light. The 88 moves have new looks and 16 new cast poses. Every super opens with letterbox bars and its own screen effect and boom. Look-alike pairs went from 216 to 0 (repo notes/Fx Audit.md). Looks only. Studio 1180-1199.
749. **Built, unproven (Missions, 2026-11-21, next playtest place gaps42):** "Some weapons have multiple abilities that look too similar and just overall like weapons across the same category have very similar looking attacks/effects. Need more distinct/variety and needs to look a little bit bettter and look more distinct." All 40 weapons now have their own colour, sound, comic words and particles. All 200 weapon moves have their own signature effect, and every V move gets a cinematic impact frame. The audit went from 106 look-alike groups to 0 (repo notes/Weapon Fx Audit.md). Looks only. Studio 1200-1219.
750. **Ongoing pillar:** "Our effects and abilities and powers and attacks need to be distinct, cinematic, high quality."
751. **Liked (keep):** "I didnt even realize i could hold abilities to preview them thats great." (hold-to-aim preview: keep; make it easier to discover) Lane B 2026-11-22: now a loading-screen tip and on HOW TO PLAY > FIGHT.
752. **Built, unproven (Missions, all paths through gaps41; Nature BUILT, unproven, next playtest place gaps34, Studio 900-919: 8 moves incl. Sprout Brood minions, Root Eruption, Heartwood Bloom, the Elderwood Rising super; Size and Beast built; Time BUILT, unproven, gaps36, Studio 960-979: Second Hand, Skip Ahead, Dilation Dome, Frozen Moment, Rewind, Quickening, Rust of Ages, the Zero Hour time-stop super; Soul and Space reworks BUILT, unproven, Studio 1000-1019):** "We should add a power with plants maybe. nature." nate picked Mix 02:47Z: rework weak paths now (Spirit -> Soul, Gravity -> Space, Gadgeteer -> Engineer, Shadow -> Trickster, Gunslinger -> Marksman, Colossus -> Beast; Rogue fights with conjured weapons), then new paths (Mystic: Time, Dark, Reality; Elemental: Nature, Sound, Magnetism, Energy; Shapeshifter: Size, Morph, Mimic). Order: Size, Nature, Time, then the rest. Missions thread.
753. **Built, unproven (Missions, 2026-11-21, next playtest place gaps38):** "For rogue maybe we go trickster, marksman, engineer." Gunslinger is now Marksman (Light Rifle, Grapple Shot, Pierce Shot, Weak Spot, the Railbreaker super). Gadgeteer is now Engineer (Sentry Construct, Light Bridge, Piston Fist, Drone Buddy, Shield Dome, the Lightforge Mech super). Shadow is now Trickster (Trick Knives, Switcheroo, Vanishing Act, Mirror Clones, Wild Card, Card Trap, the Hall of Mirrors super). Saves are kept. Studio 1020-1039.
754. **Built, unproven (Missions, 2026-11-21, next playtest place gaps33):** "for powerhouse we can go beast." Powerhouse's Beast path (8 moves: claws, pounce, roar, maul, a feral super) takes Colossus's place. Studio 870-881.
755. **Built, unproven (Missions, 2026-11-21, gaps36-40):** "For mystic we can go dark, time, space, reality, soul." Time is built (gaps36). Space and Soul are reworked (gaps37). Dark is built (next playtest place gaps38): Gloom Spike, Umbra Walk, the Umbral Legion shadow soldiers, Ink Grasp, Dread Pulse (fear), Pitch Veil, Night Siphon, and the Nightfall super with a giant shadow hand. Studio 1040-1054. Reality is built, next playtest place gaps40: Panel Pop, Unreal Step (dash through walls), Rubber Reality (robots become rubber ducks), Flip Panel, Sketch Drop (draws a car, boulder or bus to throw), Glitch Slice, What-If Double, and the Page Tear super. Studio 1100-1114.
756. **Built, unproven (Missions, 2026-11-21, gaps39-41):** "I feel like we are missing shapeshifting, sound, energy, magnetism. idk if that would be powers or abilities. Maybe technology too." Shapeshifting is the 5th class: Size is built. Morph is built in gaps39 (hawk, big cat, horned beast, swimmer forms, tendrils, Many Arms, the Chimera Stampede super; Studio 1080-1097). Sound is built in gaps39: Sonic Clap, Supersonic, Bass Drop, Shatter Shriek, Resonance, Echo Pulse, Sonic Shield, and the Bassquake super. Studio 1060-1079. Technology is covered by the Engineer rework. Magnetism is built, next playtest place gaps40: Lodestone Shot, Scrap Surf, Attract (pulls robots or cars), Polarity Flip, Scrap Orbit, Plate Ripper (strips robot armour), Repel Wave (throws cars into walls), and the Iron Maelstrom super. Studio 1120-1137. Mimic (the Shapeshifter's 3rd) is built, next playtest place gaps41: Quicksilver Jab, Liquid Slide, Robot Guise (robots take you for one of them), Material Skin (brick, steel, water), Blade Arms, Mirror Double, Echo Shot, and the Grand Mimicry super (a giant chrome copy of the strongest robot). Studio 1140-1159. Energy is built in gaps41: Kinetic Bolt, Pulse Bound, Kinetic Sink (stores damage, then blasts), Primed Pitch (throws a charged car), Energy Lance, Hex Barrier, Burn Bright, and the Go Nova super. Studio 1160-1179. All the asked-for paths are built.
757. **Built, unproven (Missions, 2026-11-21, next playtest place):** "I think the supers need to feel more important too those abilities should do crazy damage and destruction." Supers x1.6 damage, x3 structure damage, x1.5 blast radius, up to 45 pieces a super. Studio 841.
758. **Built, unproven (Missions, 2026-11-21, next playtest place gaps38):** "I think rogue class needs to have conjured up weapons." Every Rogue move now summons its weapon out of hard light: a flash, then glowing see-through panels in the hand, and it fades to particles after. Turrets, the drone, the board and the mech are hard light too. Studio 1020-1039.
759. **Built, unproven (Missions, 2026-11-21, gaps32 and gaps33):** "Shrink doesnt last long enough at all. and im not sure if it fits that class." Shrink is now a 25 s form in the Shapeshifter's Size path (tiny, fast, hard to hit, harder tiny hits). Studio 825, 870-881.
760. **Built, unproven (Missions, 2026-11-21, next playtest place gaps33):** "Maybe we do shapeshifting class thats kinda like ant man + beast boy." Shapeshifter is the 5th archetype (passive Adapt). Its first path is Size (old Colossus heroes move there, save v17); Morph and Mimic come next. Studio 870-881.
761. **Built, unproven (Missions, 2026-11-21, next playtest place):** "Whats the point of weightless if i have flight?" Weightless also floats nearby robots helpless for 2.5 s. Studio 822.
762. **Built, unproven (Missions, 2026-11-21, next playtest place):** "Spirit abilites are kinda lame." Spirit is now **Soul**: Phantom Palm, Out of Body, Spectral Double, Soul Chains, Soul Fire, Soul Harvest, Core Rip, and the Soul Colossus super. Gravity is now **Space**: Star Shards, Fold Strike, Portal Gate, Wormhole, Rift Burst, Zero Point, Pocket Dimension, and the Black Rift super. Saves are kept. Studio 1000-1019.
763. **Built, unproven (Missions, 2026-11-21, next playtest place):** "I feel like the movement abilities shouldnt just make you go forward you should still have freedom to move around." Dashes, boosts, rides and travel powers steer up to 240 degrees a second and aim where you steer. Studio 823.
764. **Built, unproven (Missions, 2026-11-21, next playtest place):** "I still dont think we added omnidirectional..." (message cut off here; omnidirectional movement, same ask as playtest 3's "omni move") Hero faces the camera while strafing or moving back; see 765. Studio 823-824.
765. **Built, unproven (Missions, 2026-11-21, next playtest place):** 02:46Z "i still dont think we added omnidirectional movement. Like if im flying and i go backwards i wanna lean back not turn around ya know." New flyBack pose: flying backward leans back instead of turning around. Studio 824.
766. **Built, unproven (Missions, 2026-11-21, next playtest place):** "Walls break a little too easily. like im trying to grab onto a wall and i break it 90% of time. I dont think gliding into one should break it." Gliding never rams; a plain wall grab does no damage; Leaping smash needs 95 studs/s (68 with Boost). Studio 826.
767. **Built, unproven (Missions, 2026-11-21, next playtest place):** "swinging should also add wall crawling." Swing gets wall crawl (walk, jump or swing into a wall with the stick at it). Studio 827.
768. **Built, unproven (Missions, 2026-11-21, next playtest place):** "i dont think yank works either." Yank: wider aim, range from the camera, works in the air, snaps robots in front, objects grab from further. Studio 828.

## 32. Hero coverage audit gaps (2026-11-21 02:49Z ask), proposed, not approved

nate asked: "do we have enough customization for the player to recreate this list of superheroes/villains" (and "dont forget about popular anime characters too"). Report: capeline/notes/Hero Coverage Audit.md. Every line below is **proposed, not approved**. No character names or logos go in the game.

769. **Built, unproven (Missions, 2026-11-21, next playtest place gaps35):** Eye beams (APPROVED 03:04Z). A BEAMS: HANDS / EYES button on the POWERS screen, saved per hero. It fires Light Lance, Prism Beam, Freeze Beam, Dragon Blast, Heavenfall Beam and Psi Bolt from the eyes as twin rays that merge, with glowing eyes (on masks too) and head-forward poses. Looks only. Studio 920-927.
770. **Built (missions lane, gaps32; re-marked 2026-11-23): borrow up to 2 skills from any class.** Borrowing already exists, but only within your own class (from level 15, up to 5 skills from the same class's other paths). Proposal: Borrow 1 or 2 skills from ANY class, not just your own (spec number change). Unlocks the flying brawler with energy beams (7 characters). **Built, unproven (Missions, 2026-11-21):** from level 25 up to 2 skills from any class (inside the 5 borrow limit), POWERS > CLASSES tab. Studio 842.
771. **Built, unproven (Lane B, gaps33 2026-11-21, Studio 860-866):** Creature full heads (animal, alien, goblin, rhino horn, lion, tree bark, insect crest) through heads.py (10 characters).
772. **Built, unproven (Lane B, gaps33 2026-11-21, Studio 860-866):** Big-lens full masks and cowls with fins, ears or wings (9 characters).
773. **Built, unproven (Lane B, gaps33 2026-11-21, Studio 860-866):** Tail set, 4 to 6 meshes (5 characters).
774. **Built, unproven (Lane B, gaps33 2026-11-21, Studio 860-866):** Back pieces for tendrils, mechanical arms and a second pair of arms (5 characters).
775. **Built, unproven (Missions, 2026-11-21, gaps39):** A tendril skill set (grab, lash, spike, wrap) and extra arms (APPROVED 03:04Z). They are in the Shapeshifter Morph path: Tendril Lash, Tendril Grab (it pulls in robots, cars or props), Tendril Snare (spikes that root), and Many Arms (extra arms add punches to every combo). Studio 1080-1097.
776. **Built, unproven (Missions, 2026-11-21, next playtest place gaps33):** Self-healing (APPROVED 03:04Z): Wild Mend in the Beast path heals the caster over time. Nature's Heartwood Bloom heals you and nearby allies and gives bark armour. Studio 900-919. Studio 870-881.
777. **Done (gaps47, Lane B: Web Line, Checker, Cloud Print and Swirl suits, all earned):** Printed suit pattern overlays (web lines, checker, clouds, swirl) through suits.py (4 characters).
778. **Built, unproven (Lane B, gaps33 2026-11-21, Studio 860-866):** (inside the look-alike set) Anime head props: straw hat, blindfold, bamboo-style muzzle (3 characters).
779. **Built, unproven (Lane B, gaps33 2026-11-21, Studio 860-866):** (inside the look-alike set) Small singles: one-arm pieces (stone fist, metal arm), a flaming-skull head, huge prong helmets, a winged helmet, a dome helmet, a sack mask, a beetle shell back, a question-mark emblem.
780. **Missing (proposed, not approved; Missions):** Giant size: let Titan Form reach 3 to 4x for its duration (data only; 4 characters).
781. **Built, unproven (missions lane, 2026-11-23, gaps64: the Gale path, Hero Pass season 2 free track):** An air or wind path (3 characters).
782. **Missing (proposed, not approved; Missions):** A speedster path: fast hits, spin dash, phasing (3 characters).
783. **Built, unproven (missions lane, the Energy path 2026-11-21, re-marked 2026-11-23):** Energy constructs (giant fist, wall, hammer shapes): check the planned Energy path covers them (3 characters).
784. **Missing (proposed, not approved; Missions):** A hoverboard as a travel style through TravelStyles (surfer and glider looks).
785. **Missing (proposed, not approved; Missions):** A hammer skin on the Hand Axe's throw and recall.
786. **Missing (proposed, not approved; Missions):** Low priority: web attacks, stretchy limbs, a chainsaw weapon, three-sword style.

## 33. nate's asks on 2026-11-21 03:03Z (creator), in his words
787. **Built, unproven (Creator/shop thread, gaps30; owner now Lane B):** "for the creator. the customization stuff that has the arrows next to it like for the weapons. i cant see the text in the middle so idrk what its trying to change." (gaps30: the words fill the tile, the outer thirds are the arrows; Studio 814.)
788. **Built, needs Studio (Lane B, gaps35, Studio 953-955):** "Faces dont change btw no matter what i pick." No cause found outside Studio: the pick reaches the head's face decal in every test. gaps30 keeps the face (puts it back if anything overwrites it, hides a second face) and prints "[Face]" lines in Studio Output naming the face and anything odd on the head (FaceControls, a mesh texture). Next: nate runs Studio 815 and sends the [Face] lines; then fix what they name. 2026-11-21 04:36Z new evidence (nate): "the faces show up on like the top corner of each head model but the middle one is just the regular roblox smile." 04:40Z nate: every model in the game shows it, not just his. Built in gaps35 (Shared.FlatFace, Studio 953-955): the face drawn flat on the head's front (no mesh UVs, so no corner), the leftover default smile removed, and the Face tiles checked.
789. **Built, unproven (Creator/shop thread, gaps30):** "Exotic weapons ARE LOCKED unless bought with robux. I mean we dont have to change it yet just know." nate's card 03:08Z: "Robux only". gaps30 puts the 5 Exotics back as Robux products (locked until bought).

From his 03:03Z note (prologue thread, added 2026-11-21 03:10Z):
790. **Built, unproven (gaps31, Prologue):** "the 'capeline' text is in the way of exposition cutscene."
791. **Built, unproven (gaps31, Prologue):** "The prologue qte dont really work half the time. Like the jumps aren't landing properly and things of that nature."
792. **Built, unproven (gaps31, Prologue):** "could another player try to mess with me mid prologue. It needs to work like the missions do." Make the prologue private like the missions.
793. **Built, unproven (gaps31, Prologue):** "Skylance fight is very dissapointing." Make it a proper boss fight.

## 34. nate's 03:03Z asks this thread owns (missions lane)
794. **Built, unproven (Missions, 2026-11-21, next playtest place):** "The wall grab leaps for leaping ability should go higher." Each wall leap rises 48 studs (was 30), grip 0.3 s; Skybound 54. Studio 829.
795. **Needs nate (planets, later):** "i think when you fly onto the other planets it brings you to that server for that planet but yeah we should have our own solar system the player can fly around in" (planets paused per 02:48Z; design note: a flyable solar system, each planet its own place/server).

## 35. Hero coverage audit, round 2 (nate 03:05Z Mix and 03:06Z "any more")

Checked against gaps29; these already exist, so they are not gaps: glow eyes (20), Magma Veins, Glow Lines and Cyber Lines, Flame Hair, Halo, Halo Ring, Orbit Orbs, 5 wing sets, 6 auras, 8 trails, Ram Horns, Horned Helm, the Fangs face, Shadow Clones, Chain Whip, Fire Whip, Rope Dart, Chain Sickle, the Round Shield's throw that comes back, Greatsword, Twin Blades. Copy, absorb and clones are covered by the planned Trickster and Mimic.

796. **Built, unproven (Lane B, gaps33 2026-11-21, Studio 860-866):** Horns, ears and antennae set: demon and devil horns, elf ears, animal ears, crests, antennae (a few of each).
797. **Built, unproven (Lane B, gaps33 2026-11-21, Studio 860-866):** Glowing parts and extra eyes: glowing cores and veins, rows of eyes, a third eye, glow lines on a body part.
798. **Built, unproven (Lane B, gaps33 2026-11-21, Studio 860-866):** Body-part swaps: robot arm, stone fist, crystal limb, bone claws, mech legs, on one side or both.
799. **Built, unproven (look by Lane B in gaps33, trigger by the Missions thread, next playtest place):** nate 03:06Z: "any more extra customizable or powers/weapons from that list. Or just from other heroes/villains/anime." Power-up forms: when Awakened, the hero powers up a tier at a time (tier 1, tier 2 from level 15, tier 3 from level 35) with the hair glow, aura, eyes and voice cue. Looks only. Studio 866, 950.
800. **Built, unproven (Missions, 2026-11-21, next playtest place gaps35):** A rage passive: hits taken build damage (APPROVED 03:08Z). It is a 9th Legendary gear perk, Rage: losing a third of your health fills it, for up to +25% damage (half in PvP). It drains after 4 s out of combat. It has a RAGE row on the HUD, a red-orange heat aura and a RAGE! stamp. Studio 928-930.
801. **Built, unproven (Missions, 2026-11-21, next playtest place gaps37):** New weapons: a trident, a magic staff or scepter with an orb, throwing cards, an oversized anime-style great blade (APPROVED 03:08Z). Trident, Orb Scepter, Trick Cards and Skyrend, 2,500-3,500 Credits at the Rack (not Robux). Each has 4 distinct moves that break buildings. Both hands stay on the two-handed grips. Meshes, icons and pictures are uploaded. Studio 980-999.
802. **Built, unproven (Lane B, gaps33 2026-11-21, Studio 860-866):** A floating weapon halo back piece (blades orbiting behind the hero).
803. **Built, unproven (Lane B, gaps33 2026-11-21, Studio 860-866):** A battle-damaged finish (torn edges, scuffs, cracks) on any top or legs.
804. **Built, unproven (Lane B, gaps33 2026-11-21, Studio 860-866):** Elemental effects on catalog hair (flame, frost, spark particles); our own hair stays off by nate's rule.
805. **Built, unproven (Missions, 2026-11-21, gaps34 and next playtest place gaps38):** Summoned minions (APPROVED 03:08Z). Nature has its plant creatures: Sproutlings and the Elder Treant. Dark has shadow soldiers (Umbral Legion, 5 from Nightfall) and cartoon ink-bone brutes (Bone Legion capstone). Limits are 5 per hero and 24 per server. Studio 900-919, 1040-1054.
806. **Built, unproven (Lane B, gaps33 2026-11-21, Studio 860-866):** More auras and trails (dark smoke, ki flare, petals, sand, cosmic).
807. **Built, unproven (Missions, 2026-11-21, next playtest place gaps32):** 03:28Z "idk what enemies these are but the flying ones you fight in the safehouse aren't fun to go against at all and are way too hard to catch. Fix them all around the game." nate 03:29Z named it: "CRANE TROOPER"; 03:29Z "it is so hard to catch them if you are melee" (melee heroes must be able to reach and land hits on them). Notes from the weathers thread: the Safehouse fight's flyers are most likely the Crane Trooper (Config.Enemies.SparkDrone, ai "flyer": hover 14-40 studs, strafes at 22-38 studs, 3-shot bursts every 2.6 s, backs off below 20% health for 1.5 s; Story waves { "SparkDrone", 2 } and the 7-drone swarm at Config.Story line ~1216), plus Interceptors where a stage adds them (speed 52, hover 30-60, net every 7 s, flee below 25%). Other "flyer" brains: Radiant and the finale flyers. Movement lives in Shared.EnemySim (the `e.ai == "flyer"` branches, ~lines 806-960, 1134, 1349). Likely fixes: lower hover and orbit distance indoors, shorter flee, a stagger or knockdown that grounds them on a hit, and slower strafing. Crane Trooper slower and lower, swoops beside you after each burst, staggers to the ground when hit, never flees. Studio 843.
809. **Built, unproven (Missions, 2026-11-21, next playtest place gaps32):** 03:29Z "the soft lock on needs to be a bit harder but not too much" (which way is on a card). nate picked Mix: stronger hold on the robot you are fighting, lets go when you turn the camera away. Studio 846.
810. **Built, unproven (Missions, 2026-11-21, next playtest place gaps32):** 03:29Z the flyers are the "CRANE TROOPER", and "it is so hard to catch them if you are melee" (with 807). (see 807)
811. **Built, unproven (Missions, 2026-11-21, next playtest place gaps32):** 03:32Z "ive died like 6 times in this mission wtf is this" (card open asking which; tuning the Safehouse and mission damage and checkpoints). nate picked The Safehouse: 2 Troopers (was 3) and 2 Burglars at 0.6x damage, 3 turrets (was 4) at 0.5x. Studio 843-844.
812. **Standing rule (all threads):** 03:31Z "we need to keep mobile players in mind for sure" (touch controls for every move, power, QTE and menu; readable on small screens; phone performance; nothing keyboard-only).
813. **Built, unproven (missions lane, block cut 0.7 to 0.9, re-marked 2026-11-23):** 11-21 03:33Z "block should block way more damage" (raise the block's damage cut; tune with the lock-on and difficulty items 809-811). 03:34Z follow-up: "yeah no i take no fucking damage this is so shit" (most likely a typo for "so much damage": blocking barely helps, so incoming damage feels far too high).
814. **Checked (Prologue/creator thread, Lane B, with 812):** 11-21 03:35Z mobile check of my work: the prologue QTE prompts already read TAP, TAP FAST and HOLD on a phone and the prompt itself is the button (Config.Ui.touchTarget x 3.2); the Skylance boss fight adds no new control (dodge with the existing move buttons). The new look-alike pieces and the Tail tab use the creator's existing phone drawer and picture tiles. Studio check on a phone emulator goes on the Studio list with the cosplay build.
815. **Built, unproven (Missions, 2026-11-21, next playtest place gaps32):** 03:33Z "block should block way more damage": block takes 90% off (was 70%), Guard lasts about 5 big hits (was 3). Studio 845.
816. **Needs nate (Missions):** 03:34Z "yeah no i take no fucking damage this is so shit" (read as: his hits did nothing to the Troopers floating out of reach; asked him to confirm).
817. **Planning (Standalone plan thread, 2026-11-21):** 03:53Z "the scope of the game is so huge i kinda wish we were making this into an actual game" and 03:54Z "very similar to this except more mature, darker, and more player-choices". Plan in capeline/notes/Standalone Capeline Plan.md (Unity 6, vertical slice first); 3 questions sent to nate. No Roblox code touched.
818. **Standing rule (all threads, with 812):** 11-21 04:15Z nate: "we just need to make sure it is playable and fun on mobile." Lane B applies it to every new piece and screen; gaps33's phone pass is Studio 865.
819. **Built, unproven (Missions thread, with 812):** 11-21 04:15Z "we just need to make sure it is playable and fun on mobile." My lane: the soft lock is 1.35x wider on touch; the power-up form is light on phones; a phone Studio list (Tasks 940-950) covers terrain, flight, dash steer, Phase Rush, Yank, wall crawl, carry, borrowed skills, block, soft lock and forms on touch.
820. **Built, needs Studio (Lane B, gaps35, Studio 951-952, 956):** 04:29Z nate: "I THINK THE MUSIC COULD BE MORE ORCHESTRA. like lego batman" (rework the context music loops toward a big, playful heroic orchestra: brass, strings, timpani, choir hits, rising stingers; our own original tunes, same context switching and volume defaults).
821. **Done (Lane B, gaps47; open parts tracked in 13, 17, 54, 263, 277):** 16:01Z nate: "Just do all of them I don't care about the order. Make sure side quests are interesting though. I did tell you that heroes and villains have different side quests right" (the Mix pick: city art (13, 263, 277), more story side quests (54), printed suit patterns (777, now approved), and hero and villain side quests and contracts kept apart (17, 324)).
822. **In progress (Lane B and the missions lane, 2026-11-22):** 18:04Z nate: "Did I not say to cont in ur the list until everything is done and not get hung up or get stuck doing nothing until the list is done?" and 18:05Z "I will be on vacation all week so when I'm back I want a full game done". Lane B keeps working the list without stopping between batches (self-reminders to resume), one numbered playtest place per batch; what only nate can do (Studio checks, licensed sounds, publishing, spending) is gathered for his return.
823. **Built, needs Studio (missions lane, gaps49, Studio 1220, 1260-1273, 1290-1305):** 18:37Z nate: "titan ability isnt making me larger, mmaybe because i used grow first. the morph abilities look terrible. the animals dont look good. mimic ability should have some sort of ability that creates a copy of player." (Titan Form vs Grow stacking, Morph look pass, Beast/Morph animal forms look pass, a Mimic move that makes a copy of the player; Mimic's Mirror Double exists: check it copies the player's own look.)
824. **In progress (Lane B, gaps48: the game side is done (Config.Story.opening.film.video, Fx.IntroFilm plays it when loaded, the in-engine cold open stays the fallback) and the video is rendering in Blender; uploading it needs nate to verify his Roblox ID first (Launch Checklist)):** 18:37Z nate: "Is there a way the prologue can be made but not use actual gameplay." then 18:38Z "Oh i mean the cold open actually the prologue is mostly fine'" (the cold open film made as its own cinematic, not from the live game). 18:44Z nate: "Pre-rendered video. I do like animated comic panels though maybe we can use that for other scenarios": the cold open becomes a Blender-rendered video shown in a VideoFrame (the in-engine film stays as the fallback until the video is uploaded and approved; no Robux spent without nate's OK).
825. **Done for Lane B (gaps48: the prologue plays as a movie with only 3 taps (spark, leap, Suit Up); the Skylance fight and the enemy and boss fun pass are the missions lane's 827 (Lane B's own Skylance fix was dropped for theirs)):** 18:43Z nate: "Well the prologue still has issues maybe we do the movie plus taps. Also that first boss fight with skylance is not satisfying to play. Get a few hits in, teleports behind you, get a few hits in, teleports. It's not fun. Make sure other enemies and bosses are fun and satisfying to fight" (Lane B: the prologue as a film with a few one-tap moments, and the prologue's Skylance fight; the missions lane: every other enemy and boss fight's fun pass.)
826. **Done (Lane B, gaps51: every comic page now plays as a motion comic: the pictures drift and push in, the captions type on, the words pop; new story moments can use it; gaps52: the five one-side chains (Night Shift, Double Cross, Fan Mail, Ghost Ferry, Showstopper) now play their twist as a new motion-comic story page, 20 rendered panels, Studio 1309):** 18:44Z nate: "I do like animated comic panels though maybe we can use that for other scenarios" (motion-comic panels from the panel art pipeline for other story moments: mission intros, side quest openers, Act 2 flashbacks).
827. **Built, needs Studio (missions lane, gaps49, Studio 1280-1285; the combat half of 825):** 18:43Z nate: "that first boss fight with skylance is not satisfying to play. Get a few hits in, teleports behind you, get a few hits in, teleports. It's not fun. Make sure other enemies and bosses are fun and satisfying to fight" (Skylance: no sidestep blinks in the fight, its Lance Dash stops just past the hero and sticks for a 2.4 s opening, dizzy after the Cyclone, hits in an opening deal 1.5x, an OPENING word; its own AI plants after throws and lets a hero close in. Then a fun pass on every other enemy and boss: telegraphs, openings, no cheap blinks.)
828. **Built, needs Studio (missions lane, gaps60, Studio 1289):** ~01:15Z nate (in the creator lane): "having difficulty destroying terrain. Abilities and powers dont really seem to do it." (Every power, ability and weapon must visibly and reliably damage the ground: real craters and holes in Terrain, roads, sidewalks and ground parts.) Done: a shot or slash stops where its line meets Terrain or the ground (it used to fly on under or past it), the ground check skips lamps, cars and props in the way, heavy hits beside walls dig the street too, and mission runs dig real shared holes (they only left private marks).

829. **Same as 828, built (gaps60):** 2026-11-23 01:20Z nate: "haviugn difficulty destroying terrain. Abilites and powers dont really seem to do it." Abilities and powers must visibly destroy terrain. 2026-11-24 polish pass 11 (gaps89): root cause found: a skill's Terrain crater (about 3 studs wide, under 2 deep) carved 0 of Terrain's 4-stud voxels and dents never dug; now a minimum Terrain bowl (radius 5, 3.5 deep), every dent digs, fields/channels/lines break as they tick (Studio 2060-2075).
830. **In progress (Lane B; 2026-11-23 polish: the crowd and citizens walk and run on captured gaits, and the Ceremony crowd cheers on a captured loop, Studio 1570, 1575; Crane talks with captured gestures (1580) and the stage waits with a captured folded-arm loop (1581)):** 2026-11-23 01:20Z nate: "im still not happy with the prologue what were the other options" then "its extremely poor quality, theres a black bar a t the top of the screen. The naimations are shit. sometimes the cmaera just goes inside the characters". Options card sent (recommended: motion comic + 3 taps); the black bar at the top and the camera inside characters are fixed for every cutscene either way.
831. **Built, preview ready (Lane B, 2026-11-23 08:27Z: capeline/video/prologue-film-2026-11-23.mp4, 640x360 preview render; the final full-size render and the Roblox video upload follow nate's OK and his ID check):** 2026-11-23 01:22Z nate picked "Pre-rendered video" for the prologue (830): the directed prologue (ceremony to the subway) becomes a Blender movie like the cold open, with the taps kept, the voice and lines timed to its frames, no in-game camera, animations or jumps to break. 01:23Z nate: "the prologue again is just like glitchy im jumping through shit", "the dialogue isnt synced with the new prologue", "so shit". Fallback until the video upload works: fix the in-engine one (black bar, camera inside bodies, line timing, clipping jumps). Progress 2026-11-23 02:25Z: art/blender/prologue_film.py renders it (game set, game looks, full-body motion capture, cameras checked to never sit inside people or buildings), cues generate Config.PrologueFilm, Fx.PrologueVideo plays it in game with the taps, the choice card and the lines on the video's clock (off until a video id; Roblox video upload needs nate's ID check). Full render next.
832. **Fixed, needs Studio (missions lane, 2026-11-23, Studio 1286-1287):** 2026-11-23 01:23Z nate: "im not even damaging skylance" in the prologue's subway fight. Cause: after its first phase break (84% health) Skylance stayed untouchable for good (the server compared with an open check made at the same instant). The same bug hit every Act 2 and 3 scripted boss. Fixed in both (FakeBoss.reopen, Fun fights test).
833. **Built, needs Studio (missions lane, gaps60, Studio 1465):** 2026-11-23 01:27Z nate: "mission are so glitchy. dissapointing is an understatement" and "the scanner count in safehouse mission is incorrect". Cause: the tracker showed the mission's step number (2/9), not the count. It now shows the step's own count (0/4 drones, 0/3 relays) and the step moves to the title.
834. **Built, needs Studio (missions lane, gaps60, Studio 1465-1468):** 2026-11-23 01:27Z nate (relayed): a stability pass on missions 1-18 before more features: play each start to finish in the walk tests, fix stuck states, bad triggers, camera and animation glitches, each fix logged here with a Studio check. The Safehouse scanner count (833) first. Done: every counted goal matches what spawns (walk test over all 18 missions, both sides); squads spawn on their step's floor (Uneasy Truce's roof fight spawned on the street; Most Wanted inside walls); goals come from what was built; a hero leaving mid-twin takes their twin and the count.
835. **Built, needs Studio (missions lane, 2026-11-23, Studio 1288):** 2026-11-23 01:28Z nate: "the ctrl flip isnt even a flip". Cause: the flip's animation was read at the game clock's time, always past its end, so it showed its last key (upright) and never turned. It now plays from its own start, a whole tucked front flip, and lasts 0.45 s (was 0.32) so it reads.
840. **Built, unproven (missions lane, gaps60 + next playtest place, Studio 1289, 1482-1491):** Choices now matter: a consequence card after every pick, the next mission remembers it, three later missions play differently, ending news lines, the Journal shows what each pick caused; the city's news ticker remembers your 3 latest picks (Studio 1492); citizens cheer or flinch by reputation. 2026-11-23 01:30Z nate: "i still take so much fucking damage from nothing... Im a fucking superhero bro. And these armored cars in mission 3 are tiny"; 01:31Z "the choices dont even matter either". Balance: see 837 and 841. Mission 3 armored cars and the choices are on the missions lane's list next. Trucks: drawn and hit 2.4x (truck-sized). Choices: in progress (missions lane agent: a consequence card after each pick, a later payoff per choice, the Journal list). 2026-11-24 polish pass 10 (gaps88): every choice 1-16 now comes back on the radio mid-fight two or more missions later, Lodestar's Safehouse talk and Patch at the memorial remember picks, The Archive plays differently by The Line's pick, Journal 'later' rows (Studio 2030-2059; new lines DRAFT for nate). **Lane B 2026-11-24 (Studio 2100):** the city remembers your picks: now and then a calm citizen near you says a line about a story choice you already made, in a speech bubble (72 DRAFT lines, one per option per side; your device only, never in the prologue or a mission).
836. **Built, needs Studio (Lane B, gaps59, Studio 1516-1517):** 2026-11-23 01:30Z nate: "everytime i try to start a side quest it says some shit about cant load" (SideQuestService refuse "loading": hero.loaded false or no char; asked nate for the Output errors). Done 2026-11-23: HeroService.applyProfile runs guarded (a bad save field can no longer leave hero.loaded false, the cause of "loading"), and Studio shows every server and device error on screen in a red box (Controllers.ErrorBox), so no Output hunting.
837. **Built, needs Studio (missions lane, gaps60, Studio 1289):** 2026-11-23 01:35Z nate: "check power/weapon damage. The weapon damage isnt horrible but my powers do barely any damage". (Config: power skills avg coeff 0.66, weapon moves 1.39, basics 0.59.) Done: a power's hits on robots x Combat.powerDamage (skills x2.4, about 1.6 average, above the weapons; basics x1.4; supers x1.6); weapons and PvP unchanged.
838. **Built, needs Studio (Lane B, gaps59):** 2026-11-23 01:36Z nate: "my attacks and powers arent making noise either" (sounds are Lane B). Done 2026-11-23: the Effects slider's 5 is full volume (was half), every power, path, weapon and move sound about 1.6x, your own hit thuds play right on you, a sound atlas that fails to load plays its fallbacks.
839. **Built, needs Studio (Lane B sounds done 2026-11-23: own combo stamp, wall splat, bounce, knockdown and strike tell in the Feel atlas, Studio 1557; missions lane part, gaps75: Shared.HitFeel reaction classes, capped hit-stop and camera kick, combo counter, juggles, bounces, skids, wall splats, smoke and limp wear, part bursts, wave-clear finisher, strike tells, slide and roll dodges, hurt grace, wave damage 0.7 to 0.5; Studio 1700-1710; Lane B: sounds):** [Missions lane part built 2026-11-23, Studio 1356-1357: kill flings, chips off on big blows, slow-mo beats, super cut-in.] 2026-11-23 01:37Z nate: "game just isnt satisfying to play besides flying through buildings" (combat feel: damage, sound, hit feedback).
841. **Built, needs Studio, TOP GOAL (missions lane, gaps60, Studio 1289):** 01:34Z nate: "i do no damage and one bot can kill me. Literally if i just stand there and attack with him the fucking regular robots win", 01:37Z "I want to FEEL like a superhero. PLEASE". Done so far: robot damage halved (10 + 2 x level, was 20 + 4 x level), robot health grows 6% a level (was 10%), powers x2.4 (837). Next: a scripted fight check (a hero against 3 robots and against Skylance must win easily), robots thrown and breaking on heavy hits, no new content until it ships. gaps60 adds: skills throw robots further (strike 18 studs, more powers count as heavy), the Turret trades fairer, a test proves a level 5 hero standing and trading basics loses at most 15% health to any regular robot. World bosses keep their raid scale.
842. **Part built, needs Studio (missions lane: movement and powers; Lane B: graphics, world, films):** 03:12Z he answered Lane B's options card with "i dont really want any of theses to be honest"; asked which moment felt least cinematic. 2026-11-23 03:12Z nate: "game still needs to be more cinematic. I love how cinematic this prologue is." Missions get cinematic moments: boss intro shots and name cards, finisher slow-mo, slow-mo on big hits, camera moves on supers, mission start and end shots. Lane B (03:15Z): the rendered-film side (mission intros and outros, the Act turns, boss entrances, the ending) with the prologue film pipeline, and cutscene cameras and grading; nate asked on a card which comes first (live play or films). 03:12Z nate on the options offered (slow-mo finishers, super cameras, boss intros, grading, rendered story films): "i dont really want any of theses to be honest"; 03:13Z "I think the movement needs to feel more cinematic" (movement: missions lane). 03:13Z "And the abiliteis/powers" (missions lane) "and maybe the graphics/world" (Lane B: lighting, atmosphere, post effects, grade, sky, city look). 03:13Z "Maybe a better skybox could help with better bloom im not sure though" and "But make sure the game is still optimized and runs well" (Lane B: a custom skybox rendered from the film's sky with clouds, bloom, grade and sun rays retuned, heavy effects only on the higher presets). 03:13Z nate: "I think the movement needs to feel more cinematic", "And the abilities/powers", "and maybe the graphics/world" (graphics and world: Lane B). Missions lane built (Studio 1354): flight banks into turns and widens with speed, boost rumble, landing dip, skill and super casts push in, a slow-mo beat on your own heavy, crit and super hits; all with Camera motion and Reduce flashing settings, no new parts (phones unaffected). 03:32Z nate: "Great, what other ways will we make it cinematic" (after the skybox): plan posted; Lane B world list (golden and blue hour light, light shafts and street haze, night windows, neon and lamps, wet streets and lightning light, hanging dust); movement and power ideas sent to the missions lane.
843. **Built, needs Studio (missions lane, Studio 1354):** 2026-11-23 03:33Z nate loved the cinematic ideas ("making MOVEMENT cinematic is very important"; part of 842): Flight camera: FOV widens with speed and the camera pulls back a little at speed.
844. **Built, needs Studio (missions lane, Studio 1354):** 2026-11-23 03:33Z nate loved the cinematic ideas ("making MOVEMENT cinematic is very important"; part of 842): Camera banks into hard turns while flying.
845. **Built, needs Studio (missions lane, Studio 1354):** 2026-11-23 03:33Z nate loved the cinematic ideas ("making MOVEMENT cinematic is very important"; part of 842): Landing camera dip on hard landings (dust ring already plays).
846. **Built, needs Studio (missions lane, Studio 1354):** 2026-11-23 03:33Z nate loved the cinematic ideas ("making MOVEMENT cinematic is very important"; part of 842): Power wind-up push-in on skill and super casts, then the camera kick on the hit (the black and white flash frames already cut on supers and crits).
847. **Built, needs Studio (missions lane, Studio 1354):** 2026-11-23 03:33Z nate loved the cinematic ideas ("making MOVEMENT cinematic is very important"; part of 842): Slow-mo beat on your own heavy, crit and super hits.
848. **Built, unproven (missions lane, next playtest place, Studio 1357):** 2026-11-23 03:33Z nate loved the cinematic ideas ("making MOVEMENT cinematic is very important"; part of 842): Wind streaks: speed lines at high flight speed for every style (were boost and Anime only).
849. **Built, unproven (missions lane, next playtest place, Studio 1357):** 2026-11-23 03:33Z nate loved the cinematic ideas ("making MOVEMENT cinematic is very important"; part of 842): Sonic-boom ring at top speed (a ring round the flight line, camera kick, sound from Lane B).
850. **Built, unproven (missions lane, next playtest place, Studio 1357):** 2026-11-23 03:33Z nate loved the cinematic ideas ("making MOVEMENT cinematic is very important"; part of 842): Close-pass whoosh when flying fast past buildings (sound from Lane B).
851. **Built, unproven (missions lane, next playtest place, Studio 1357):** 2026-11-23 03:33Z nate loved the cinematic ideas ("making MOVEMENT cinematic is very important"; part of 842): Slow-mo on super landings (a superhero landing from a big fall).
852. **Built, unproven (missions lane, next playtest place, Studio 1356):** your killing blow flings the robot in a tumbling arc with a short slow-mo beat, it bursts where it lands. Was: 2026-11-23 03:33Z nate loved the cinematic ideas ("making MOVEMENT cinematic is very important"; part of 842): Big-kill slow-mo: the killing blow launches the robot in a long arc (robots used to vanish the moment they died).
853. **Built, unproven (missions lane, next playtest place, Studio 1358):** 2026-11-23 03:33Z nate loved the cinematic ideas ("making MOVEMENT cinematic is very important"; part of 842): Super cut-in shot: a short close shot of the hero's pose before a super, skippable, off on Camera motion Off.
854. **Built, needs Studio (Lane B, lane-b ce9173c8, Studio 1521, ships in gaps61):** 2026-11-23 03:34Z nate: "Really good ideas. And yeah i think making movement cinematic is very important", "any other movement ideas", "did you add these ideas to the checklist too" (part of 842). World: golden-hour and blue-hour light by the clock (warm low sun before dusk, cool blue after sunset, pink dawn), on every preset at no frame cost.
855. **Built, needs Studio (Lane B, lane-b ce9173c8, Studio 1521; shafts are the low sun's SunRays, Medium and up):** 2026-11-23 03:34Z nate: "Really good ideas. And yeah i think making movement cinematic is very important", "any other movement ideas", "did you add these ideas to the checklist too" (part of 842). World: light shafts through the street canyons and a soft street haze (higher presets only; Low unchanged).
856. **Built, needs Studio (Lane B, Fx.LampGlow, Studio 1524):** 2026-11-23 03:34Z nate: "Really good ideas. And yeah i think making movement cinematic is very important", "any other movement ideas", "did you add these ideas to the checklist too" (part of 842). World: night windows, neon signs and street lamps glow with bloom (lit windows and lamps exist; tune them for the new bloom).
857. **Built, needs Studio (Lane B, lane-b 0dcd4455, Fx.WetStreets, Studio 1523):** 2026-11-23 03:34Z nate: "Really good ideas. And yeah i think making movement cinematic is very important", "any other movement ideas", "did you add these ideas to the checklist too" (part of 842). World: wet, shiny streets with reflections and puddles in rain and storms.
858. **Built, needs Studio (Lane B, Studio 1522):** 2026-11-23 03:34Z nate: "Really good ideas. And yeah i think making movement cinematic is very important", "any other movement ideas", "did you add these ideas to the checklist too" (part of 842). World: lightning lights the whole city for a moment in storms (sky flash and a shadowed skyline).
859. **Built, unproven (missions lane, next playtest place, Studio 1359):** 2026-11-23 03:34Z nate: "Really good ideas. And yeah i think making movement cinematic is very important", "any other movement ideas", "did you add these ideas to the checklist too" (part of 842). World: dust and embers hanging in the air after big destruction, catching the light.
860. **Built, needs Studio (Lane B, lane-b 93f683ec, ships in gaps61):** 2026-11-23 03:34Z nate: "Really good ideas. And yeah i think making movement cinematic is very important", "any other movement ideas", "did you add these ideas to the checklist too" (part of 842). Sounds for the missions lane's movement moments: sonicBoom, passWhoosh (3 variants), superLand, castCharge.
861. **Built, unproven (missions lane, next playtest place, Studio 1357):** 2026-11-23 03:34Z nate: "Really good ideas. And yeah i think making movement cinematic is very important", "any other movement ideas", "did you add these ideas to the checklist too" (part of 842). Takeoff burst: launching into flight from the ground cracks the pavement, kicks up dust and the camera drops low and tilts up as you go.
862. **Built, unproven (missions lane, next playtest place, Studio 1357):** 2026-11-23 03:34Z nate: "Really good ideas. And yeah i think making movement cinematic is very important", "any other movement ideas", "did you add these ideas to the checklist too" (part of 842). Dive bomb: flying straight down builds a wind roar and edge shake, and the landing leaves a crater (ties in with the super landing, 851).
863. **Built, unproven (missions lane, next playtest place, Studio 1357):** 2026-11-23 03:34Z nate: "Really good ideas. And yeah i think making movement cinematic is very important", "any other movement ideas", "did you add these ideas to the checklist too" (part of 842). Air brake: a hard stop in the air flares the cape, puffs the air and the camera settles behind you.
864. **Built, unproven (missions lane, next playtest place, Studio 1357):** 2026-11-23 03:34Z nate: "Really good ideas. And yeah i think making movement cinematic is very important", "any other movement ideas", "did you add these ideas to the checklist too" (part of 842). Surface skims: flying low over water leaves a spray wake; skimming close to a building rattles windows and throws scrape sparks.
865. **Built, unproven (missions lane, next playtest place, Studio 1359; cloud look stays Lane B):** 2026-11-23 03:34Z nate: "Really good ideas. And yeah i think making movement cinematic is very important", "any other movement ideas", "did you add these ideas to the checklist too" (part of 842). Cloud punch-through: flying up through the cloud layer leaves mist on the camera and a hole in the cloud.
866. **Built, unproven (missions lane, next playtest place, Studio 1357):** 2026-11-23 03:34Z nate: "Really good ideas. And yeah i think making movement cinematic is very important", "any other movement ideas", "did you add these ideas to the checklist too" (part of 842). Speed afterimages: ghost copies behind you at top speed for speed travel (afterimages exist in moves; extend to travel).
867. **Built, unproven (missions lane, next playtest place, Studio 1357):** 2026-11-23 03:34Z nate: "Really good ideas. And yeah i think making movement cinematic is very important", "any other movement ideas", "did you add these ideas to the checklist too" (part of 842). Swing and leap camera: the camera swings wide at the bottom of a swing and hangs a beat at the top of a release or big leap.
868. **Built, unproven (missions lane, next playtest place, Studio 1355):** on foot and in jumps the hero now faces the camera while moving: backpedal (runBack) and side-step (strafeL/strafeR) clips, touch stick the same, lock-on unchanged. Was: 2026-11-23 03:36Z nate: "i love this. you still havne't added omnidirectional movement btw" (after 27, 764, 765 were marked built). Lane B check of the code: flight and glide already face the camera and lean (Config.Move.omni), but on the ground the hero still turns round to run unless locked on (Humanoid.AutoRotate), and fast forward flight turns to face its travel. To do: on foot face the camera's look and strafe or backpedal with proper strafe and back run clips (no lock needed), the same feel on every mode, mobile stick included; then prove it in Studio.
869. **Built, unproven (missions lane, next playtest place, Studio 1378): triple jump from the start, 5 jumps in a row from level 5, rank 5 +1, chained jumps keep their speed (the rank-5 jump was ignored under level 10).** 2026-11-23 04:08Z nate: "so what makes acrobat even a decent choice? i thought i get 5 jumps at level 5 but im not". Today (Config.Move.mobility.acrobat): 1 air jump (a double jump), 2 from level 10, 3 at rank 5 (Triple Jump, level 40); rank 1 at level 5 is Spider Grip (faster crawl), trained for 150 Credits on POWERS > MOBILITY. Acrobat needs to feel strong early.
870. **Built, unproven (missions lane, next playtest place, Studio 1379): the MOBILITY tab shows each pick's level perk, the level-up toast announces it.** 2026-11-23 04:09Z nate: "oh i didnt realize my level also makes my mobility better, is it like that for the other mobility options" (yes: each pick's `up` bonus, level 10, Super Speed 12). The level bonus is shown nowhere: add a "Level 10: ..." row to the MOBILITY tab (locked or unlocked) and a toast when it unlocks.
871. **Built, unproven (missions lane, next playtest place, Studio 1378):** Acrobat sprint 38 (everyone 28, Super-speed 100). 2026-11-23 04:16Z nate: "maybe make acrobat have faster sprint too but obviously not too fast". Everyone's sprint is 28 (Config.Move.sprint), Super Speed 100+. Suggested: Acrobat sprint 38 (about a third faster), well under Super Speed; the server's run cap for the Acrobat must allow it.
872. **Fixed, unproven (missions lane + Lane B, next playtest place):** CraterService.dig iterated ReadVoxels' Size key; counted loops now. 2026-11-23 04:16Z nate: "i get an error everytime i tryo to destroy the terrain between the two cities, the central park area." (Terrain digs: CraterService and the park's Terrain.)

873. **Built, needs Studio (missions lane, gaps72: Gale Warning, a free 6-step event chain at BHN 24 Studios (giver Winnie Weatherby, villain Captain Squall), opens once season 2 is over, level 5+, grants Gale once per account, replays pay Credits only; Config.SideQuests.events.early for testing; Squall's look and sounds PLACEHOLDER; Studio 1661-1669):** 2026-11-23 05:47Z nate picked "Earn it in a later free event" for how players get Gale after season 2: a free event or quest chain that awards the Gale path (never sold).

874. **Built, needs Studio (missions lane, gaps66, Studio 1493-1499): Phase becomes Barrel Roll (nate 06:58Z picked it: a dodge roll that flings nearby robots).** 2026-11-23 06:36Z nate (via coordinator): he doesn't like the Phase ability on Flight; remove it or replace it with something better.

875. **Built, needs Studio (missions lane, next place gaps65):** Trick Cards (weapon 39) moved to the Exotic tier: Robux only (Config.Shop weaponCards, 199 Robux; nate makes the product id), never the free pick; anyone who already took it from the Rack keeps it. 2026-11-23 06:36Z nate: a Trick Card power/weapon on the Exotic tier.

876. **Fixed, needs Studio (missions lane, next place gaps65):** the cause: the look's shape guard (LookService.guardShape) saw Titan's Model:ScaleTo as "something resized the body" and rebuilt the look at normal size. LookKit.shapeBody and shapeLost now work at the model's scale (BodyShape.lost), so Grow and Titan really grow the body and a look rebuilt while giant stays giant. 2026-11-23 06:36Z nate: Titan still isn't making his character larger; fix the scale on the actual character (R15 scale values and the rig), not just stats.
873. **Fixed, needs Studio (Lane B a6281119, ships in gaps64):** 2026-11-23 06:35Z nate: "theres like a really large transparent square in the sky" (gaps63). The skybox's top face was the floor view (Blender's resting camera looks down), so a pale flat square sat overhead; Up and Dn swapped (the same approved images), all three skies (day, night, cloudy) fixed, test added. Studio 1518.

877. **Fixed, needs Studio (missions lane, next place gaps65):** a refused grab now says why on screen (too heavy, too far, blocking, dazed, someone has it, robot not stunned...; Config.Throw.refuse), the server checks reach from the thing's live position (a blast or knock moved it), and B always sets down what you hold before a takedown. 2026-11-23 06:39Z nate: "grab button not wokring" (the GRAB key and touch button; show the reason on screen when a grab is refused).
878. **Fixed, needs Studio (Lane B, ships in gaps65, Studio 1525):** 2026-11-23 06:46Z nate: "attempt to hide nil with number error for shop, its empty". The shop's profile view had no weaponsOwned (the Exotic weapons' cards), so building the list errored; also pieces, emotes and travel styles read too few words. Test over every product.
879. **Built, needs Studio (missions lane: feel moves, pole swing, pound bounce and dolphin leaps in gaps67, Studio 1248-1259; Swing car and tram surfing, squadmate carry and 5 mobility time trials with weekly boards and ghosts in gaps68, Studio 1610-1629; code poses and reused sounds PLACEHOLDER until Lane B's clips; nate 06:56Z: build all EXCEPT the glide suit, and skip drafting since Slipstream covers it; power slide, landing roll, wall kick-jumps and ledge vault are feel moves for every pick, not powers):** 2026-11-23 06:53Z nate: "any other mobility ideas?" Lane B offered: power slide, wall kick-jumps, landing roll that keeps speed, ground-pound bounce, ledge vault, car and tram surfing, drafting in a friend's wake, carrying a squadmate, lamp-post swing, dolphin leaps, glide suit for non-fliers, mobility time trials.

880. **Rejected (nate 06:58Z: most already exist as power abilities): no new mobility picks; Skyrail, Quake Surf, Polarity, Frostline, Wall Crawl, Warp, Shadow Swim and Rocket Boots are dropped. The 879 moves are still built.** Was: 2026-11-23 06:56Z nate (via coordinator): he meant NEW mobility picks, new movement powers next to Flight, Leap, Swing, Acrobat and Super-speed, not only feel moves. Lane B offered Skyrail, Quake Surf, Polarity, Frostline, Wall Crawl, Warp, Shadow Swim and Rocket Boots (waiting on his picks; missions lane starts Warp and Skyrail meanwhile). 879 split as nate said: feel moves 1-4 for every pick; lamp-post swing Acrobat, ground-pound bounce Leap, dolphin leaps Super-speed, car and tram surfing Swing, squadmate carry, time trials.
887. **Answered (nate 06:58Z: no new mobility picks, EL 880; Barrel Roll replaced Phase, EL 874; the 879 moves are built):** 2026-11-23 06:56Z nate: "I like these , we already have drafting with slip stream, i dont really care for glide siut. I like everything else but what is 1-4?" and "I was asking about new mobilities. We also still need to replace phase". From 879 he wants all but drafting (slipstream exists) and the glide suit: power slide, landing roll, wall kick-jumps, ledge vault (feel for every pick), lamp-post swing (Acrobat), ground-pound bounce (Leap), dolphin leaps (Super-speed), car and tram surfing (Swing), hero carry, mobility time trials. New mobility picks offered: Skyrail, Quake Surf, Polarity, Frostline, Wall Crawl, Warp, Shadow Swim, Rocket Boots. Phase replacement ideas (874): Barrel Roll, Afterburner Loop, Gravity Dive.

881. **Fixed, needs Studio (missions lane, gaps66: Config.Story.waveCap, at most 6 up +2 a hero, waves wait for room, wave hits x0.7, Framed's waves 3/3/2):** 2026-11-23 07:03Z nate: Mission 3 spawns about 50 robots and he keeps dying; cut the wave size sharply, stagger waves, scale to a superhero.

882. **Fixed, needs Studio (missions lane, gaps66: boosting is omni too, no swooping turn, quicker eases):** 2026-11-23 07:03Z nate: Flight must be omnidirectional (free 3D movement in any direction, strafe, back, up, down; not turn-then-go).

883. **Fixed, needs Studio (missions lane, gaps66: mini-boss and boss hit bodies x1.5 + 1.5; the boss feel pass is 884):** 2026-11-23 07:03Z nate: he can barely hit Radiant; fix boss hit detection, hitbox size, aim assist and damage vs bosses.

884. **Built, needs Studio (missions lane, gaps67, Studio 1274-1279, 1334-1339, 1469): every boss (world bosses, War-Frame, Acts 1-3 mission bosses, the fakes, Skylance, the twin) gets a name card with bossIntro, a landing slam and a camera push-in, glowing wind-ups with a rising whine, openings with dazed stars and bigger hits, phase staggers with bossStagger, chunks, camera punch and hit-stop, hit-stop on heavy hits, and a finisher orbit with BOSS DEFEATED; Act 1's fakes got scripted attacks; short fights got more health (Shared.BossCinema, Fx.BossFightFx, Config.Cinema.boss):** 2026-11-23 07:03Z nate: boss fights are not cinematic, fun or satisfying ("already told us"). Full boss redesign pass: cinematic intro (name card, camera push-in), telegraphed attacks with big effects and sound, clear weak-point windows, hit-stop and slow-mo on big hits, phase-break moments, a finisher; Radiant, Bulwark, Skylance and all bosses. Before more new content.
885. **Fixed, needs Studio (missions lane, gaps73 QA pass: Radiant's cracked face now drops to the floor so Film / Rip out are in reach without Flight, plus out-of-reach robot return, SKIP AHEAD after 150 s, on-screen errors, street race rings at street level, mission 3 vans car-sized; Studio 1670-1678; earlier gaps66: a stunned flyer falls to the ground, a high flyer comes down beside a grounded hero; Config.Combat.flyerReach):** 2026-11-23 07:04Z nate: "i cant even film radiant because i hurt him while he was in mid air and i dont have flight. you need to lock tf in" Radiant (and every flyer boss) must always be finishable by a hero without Flight: knockback never lifts a flyer out of reach, it settles back to leap reach, grounded punish window after its dive, staggers knock it down, out-of-reach timeout pulls it back.
886. **Built, needs Studio (missions lane, gaps68: Searing Gaze for Fire and Rime Breath for Frost, held and swept with the camera, Lane B's sounds, icons uploaded; Studio 1600-1609; beam and breath looks PLACEHOLDER ART):** 2026-11-23 07:09Z nate: "add a heat ray vision like cyclops and a frost breath like superman abilities." A channelled eye beam swept with the camera (burns robots, scorches and melts terrain and buildings) and a cone frost breath (slows then freezes robots solid, ices the ground); original names and looks, hold-to-aim, phone buttons.
888. **Built (Lane B, handed over by the missions lane 2026-11-23 09:35Z, part of 842):** power-cast juice and sounds for every path (bar Searing Gaze and Rime Breath), boss arena dressing (props, lighting; not the boss models), mission start and end shots, city detail near mission spots, and 492 (the Scout and HQ Operator jobs). Done so far: mission start and end shots (Fx.MissionShots, lane-b 6e592a14, Studio 1534); the eleven older supers' own sounds (Studio 1535); boss arena dressing (Fx.ArenaDress: barricades, flashing police lamps, sweeping searchlights, lane-b d0357bc6, Studio 1536); city detail at the mission sites (Fx.SiteDress: Harbour Bridge lamps and bulb cables, Crane Tower boards and flags, plant sign and floodlights, lane-b 2f3496ff, Studio 1537); power-cast sounds: every basic and skill on the 22 paths that shared one path sound now casts and hits with its own recording (154 moves, the Moves atlas 130718941102532, Config.MoveSounds, Studio 1538); 492 built (lane-b d2fae467, Studio 1539-1541). All five parts done.
889. **Answered (missions lane, 2026-11-23 14:25Z):** 2026-11-23 14:23Z nate: "How do you crouch on phones". SNEAK on touch (STAND to rise); HOLD ON while surfing; no other crouch.
890. **Built, unproven (missions lane, 2026-11-23 16:45Z, in destroy-all c8a9cdbb for gaps78; Studio 1720-1731):** 2026-11-23 14:23Z nate: "Should we add console support too". Recommended yes: a full gamepad pass (every move and power on a button, D-pad and selection menu navigation, controller glyphs on QTEs and prompts, couch-readable text), on top of the existing gamepad bindings.

891. **Built, needs Studio (Lane B, 2026-11-23, Studio 1556: cutscenes stream in each far shot's spot, Config.Cinema.stream; the missions lane says only the insider, Patch on the radio and BHN anchors are meant to be unseen):** 14:48Z nate: "cutscenes dont show characters a good bit of the time" (in-engine cutscenes: people missing from the shot).
892. **Partial (Lane B, 2026-11-23, Studio 1556: the in-game prologue fixed meanwhile: the run takes a street route 6 studs clear of buildings and every directed move vaults over cars, barriers and props instead of passing through; the movie itself still waits on nate's Roblox ID check):** 14:48Z nate: "the prologue looks really bad i wont lie and the character just walks through walls. just add it and i will see how it looks in game but if idont like it we will just revert." then "not if its gonna take 3 hours agian": add the pre-rendered prologue movie (831) as already rendered (1280x720, 67.5 s), no new 3-hour render. Upload refused 14:50Z: Roblox needs nate's ID verification (Settings > Account Info > Verify My Age); asked him. Fallback meanwhile: fix the in-engine prologue (walking through walls).
893. **Built, needs Studio (Lane B, 2026-11-23, Studio 1557):** 14:58Z nate (missions thread): "im getting attacked in the character creator" then "maybe jsut give player god mode during character creation". Done: god mode while the creator is open (no damage, robots lose you), ended by closing it, a cast, or 10 minutes.
894. **Built, needs Studio (Lane B, 2026-11-23, Studio 1559):** 15:00Z nate (missions thread): "again dialogue isnt synced. and it keeps getting in the way of other popups." Done: a side quest step's scene (ten chains' twists played the city shot whose own Patch lines cut over the chain's) keeps its stock lines out, a new mission stage or side quest step drops the old one's leftover lines (the line showing ends within 1.5 s), new lines wait while a result card is up, and the toasts move under the dialogue box.
895. **Built, needs Studio (Lane B, 2026-11-23, Studio 1558):** 15:01Z nate: "popups overlap each other all the time." then "ANd im not sure what but there is just soemthing wrong with this game", "it just lacks so much polish". 15:04Z: "like there are 5 ediffernt popups on my screen at once when i finish a mission this isnt acceptable". Done: one big card at a time and one toast at a time, no toast over a card, half a second of clear screen between cards, the combo count steps aside under a card, and the toasts and the stealth meter stack under the mission box and the dialogue box instead of on them.
896. **Built, needs Studio (Lane B, 2026-11-23, Studio 1560):** 15:02Z nate: "THE mission box should be higher on the screen" (the mission tracker; see 701). Done: the mission box sits at the very top where the button row leaves the top centre free (a PC or tablet), else just under the row.
897. **Built, needs Studio (Lane B, 2026-11-23, Studio 1560):** 15:03Z nate: "and get the daily box out of my hud put it somewher else" (the DAILY card and tracker; see 701). Done: the small daily box is off the HUD; its count rides on the DAILY button and the quests are on the DAILY card.
898. **Built, needs Studio (Lane B, 2026-11-23, Studio 1561):** 15:11Z nate (missions thread): "like the copy or radiant doesnt show up on the cutscenes but they show up after it ends". Done (Lane B, client): the scenes that frame Radiant, Bulwark or your copy before the fight draw a stand-in at the shot's focus (your own hero for the copy), stepping away when the real one is drawn there. The missions lane is also pre-spawning them on the server.
899. **Built, needs Studio (Lane B, 2026-11-23, Studio 1558):** 15:17Z nate: "right now i have the hiddne pop up, the daily popup, and the mission popup all overlappng"; 15:19Z: "and now i have "its open hit it now", my weapon mastery level, and the mission popup all overolapping". Done: the stealth meter and the toasts stack under the mission box (a headless layout check at two PC sizes, two phones and a tablet now proves none of the mission box, meter, guide line and toast sit on each other; on a phone with no room left a toast waits instead of dropping onto the buttons; news notes like a weapon's mastery level and a job rank wait their turn instead of pushing in as if they answered a tap); a boss's "IT'S OPEN: HIT IT NOW!" cue goes first, shows even over a card, and pushes a waiting note (like the mastery level) off.
900. **Built, needs Studio (Lane B, 2026-11-23, Studio 1562):** 15:17Z nate: "civilians running away get glitchy i think theyre suppose to run with their hands up but their body starts like controting". Done: the hands-up run is one held shape (arms up and a little out, elbows bent, waist and wrists off the run clip, both arms bob together slowly) instead of fast scissoring arms over a twisting run.
901. **Fixed, needs Studio (missions lane, gaps76):** 2026-11-23 14:53Z nate: "barrel roll doesnt work". On keys, a double tap of A or D now rolls while W is held (it was blocked by the stick's forward limit); a refused roll says why (recharging, tired, no room) and a Flight hero without it is told how to get it (Flight rank 5, then POWERS > MOBILITY).
902. **Fixed, needs Studio (missions lane, gaps76):** 14:55Z nate: "pvp zones are too small" and "aren't positioned well. theres like 3 right enxt to each other but then nothing near them. space them out". Control rings 34 -> 80 studs, every point 420+ studs from the next, and a fifth region (THE OUTSKIRTS, 5 points) so north, east, south and west of the hub each have one (tests/control_test.luau checks spacing and spread).
903. **Fixed, needs Studio (missions lane, gaps76):** 15:17Z nate: "i dont like that white popup on the screen that looks like a spiderweb". The black and white impact frames with ink lines (crits, supers, finishers) are off (Config.Cinema.impactFrames.on = false); hit stop and camera kick stay.
904. **Fixed, needs Studio (missions lane, gaps78; Studio 1740-1745):** 15:11Z nate: "like the copy or radiant doesnt show up on the cutscenes but they show up after it ends". Server side: spawn the focus character frozen and unhurtable at scene start and hand it to the next step.
905. **First pass built (missions lane, gaps79: 20 fixes in notes/Polish Pass.md; Studio 1750-1765, 1781); a second pass continues:** 15:01Z nate: "there is just soemthing wrong with this game" / "it just lacks so much polish". A polish-only pass (no new features): play through the first hour and fix every rough edge (overlaps, timing, feedback, camera).
906. **Built, needs Studio (Lane B, 2026-11-23, Studio 1564):** 16:57Z nate (missions thread): "Yeah wer need to do somethign about these popups there is just so many. We dont need this many. the player has eyes." Beyond queueing (895), cut the count: audit every popup, card and toast kind, drop or merge the ones that only repeat what is already on screen (mastery notes, minor unlocks, tips, area names, progress ticks), and keep only what the player must act on or truly wants. Done: Config.Ui.popups.cut. 12 toast kinds never show because the screen already says it (side quest and episode steps, skip ahead, respawn picked, hero slot switched, look worn, PvP off, SneakBot photos, the incident CLEARED toast that the medal stamp already says). Every moment is one line (a level up was 4 toasts, now one LEVEL line, and the level badge names what it opened; a new week was 3). No +CREDITS toast under a mission's result card or a rescue's pop. No HERO PASS +XP card after a mission (a tier up still pops). Weapon mastery speaks only when a level opens something. A move's name is stamped once a session (was twice). Headless test: a mission's end with pay, level up, episode step, side quest step and a new week shows 2 lines in all, one at a time. Also (polish): news toasts wait out cutscenes, the prologue and menus; and the cutscene camera never shows the inside of your own hero or a scene stand-in (Studio 1565).
907. **Fixed, needs Studio (missions lane, for gaps78; Studio 1780):** 5 points (was 17), rings 150 radius, all clear of quest spots. 17:02Z nate: "i want less pvp zones" / "just larger" / "and not in the way of other stuffl ike quests". Fewer, larger control zones, kept clear of mission, side quest, incident and safehouse spots (test checks the clearance).
908. **Answered (missions lane, 2026-11-23 17:05Z):** 16:57Z nate: "can heroes fight heroes or only heroes vs villains." Any two flagged players can fight, same side pays half (PvpRules). Also "the copy and radiant missing is consistent through all missions btw. all characters" folded into 904 (lane-actors covers every mission and side quest finale).
909. **Fixed, needs Studio (missions lane, gaps81; Studio 1782b):** 21:01Z nate: "im confused how pvp zones will work, could someone cheese it if they keep running in and out of it?" Answered (warning, only PvP-on heroes capture, 1.5 s out grace, pay cap). Fixing the hit-and-run cheese: a hero who hit or was hit by a player stays PvP-on for 10 s after leaving a ring. Pass 24 (gaps102, Studio 2650-2663): re-entering the Crater or a control ring within 30 s continues the old warning, so stepping in and out no longer dodges PvP; a safehouse stops covering a hero for 10 s after they deal PvP damage.
910. **Built, needs Studio (missions lane, gaps85; Studio 1980):** 2026-11-23 nate's card "Fill the quiet stretch between level 25 and level 40?" (coordinator: go with the recommendation): earned titles at levels 28, 32, 35, 38 (title bits 47-50).

911. **Built, needs Studio (missions lane, gaps94; Studio 2290-2319):** 2026-11-24 10:58Z nate's card "Limit how much one borrowed skill from another class can add?": "Borrowed skills hit at 80%". A skill borrowed from another archetype deals 80% of its damage (Config.Abilities.crossDamage), so borrowing gains stay under about 40%.

912. **Built, needs Studio (missions lane, gaps103; Studio 2650):** 2026-11-26 13:20Z nate's card "How long should a fair PvP fight between two heroes last?": "About 12 seconds". Config.Pvp.damage.scale lowered so same-level fights take about 12 s at every level (11.8-12.1 s in tests/pvp_sim.luau), one hit still at most 40%.

913. **Built, needs Studio (missions lane, gaps103; Studio 2650):** 2026-11-26 13:29Z nate: "What if there is a big level difference between two people in pcp or one has way more powers leveled up" and "Or weapo master gap". Answered with the PvP sim's numbers; his card "Close the PvP gap further": "Tighter: ranks count less". Built: levelBand 5 > 3 and Pvp.rankLift (a lower hero's power and weapon skill ranks hit like the higher hero's typical ranks). Edge now 1.3x to 1.4x when both have a super, 1.8x to 1.9x when the lower hero is under level 20. Weapon Mastery only opens moves (X 25, C 75, V 150), no extra damage; not lifted.

914. **Built, needs Studio (missions lane, gaps103):** 2026-11-26 14:16Z nate's card "Slow down leveling so Act 1 and level 15 last longer?": "Slow levels 10 to 15 a bit". Built: Config.Economy.levels.mid (levels 10 to 15 take 2.2x the Renown); level 15 now lands 43 to 50 minutes after the prologue (was 26 to 35), the first 30 minutes unchanged.

915. **In progress (Lane C, mobile and performance thread, started 2026-11-26 22:55Z; Studio 3500+):** 2026-11-26 22:54Z nate: "could we do all 3 on capeline. I feel like we're almost done with the game". A third lane works beside the missions lane and Lane B: (1) a mobile pass (a touch control for every move, QTE and menu, readable small-screen UI, nothing keyboard-only), (2) a performance pass (phone budgets, instance and effect counts, streaming), (3) first-30-minutes and retention polish on menus, shop and Hero Pass that no other lane owns. Each batch is logged here as 916+.

916. **Built, needs Studio (Lane C, Studio 3500-3501):** part of 915 (mobile). On a phone the world boss bar lay across the top centre over the action cluster; it is now its own box at the top left under the radar row, over the tracker, with 15 px text lines (Lane C 1 and 2 tests across five phone sizes, left-handed and three button sizes).

917. **Built, needs Studio (Lane C, Studio 3502, 3505-3507):** part of 915 (mobile). Small-phone readability: gear names wrap, the costume contest's stars card goes to the top-left corner on touch (it covered SUPER, the skills and BASIC for every hero on the server) with the countdown in its head, tracker rows keep 10 px text, and the loading card's caption keeps 30 px. Rendered headless at 667x375, 736x302 and 844x390 with no text under 10 px except the gadget button's fallback word (the icon shows in game).

918. **Built, needs Studio (Lane C, Studio 3503-3504):** part of 915 (performance). 54 art sets that never collide (gear, hair, weapons, powers, morph, bosses, finales, HQ, set pieces, pockets, deep) shipped their MeshPart collision hulls: 10 MB of the 16.4 MB place. art/upload/strip_hulls.py empties them (pull_models.py runs it for every set in art/upload/hull_sets.txt); the place is now 8.1 MB, every stripped set compared identical in parts, sizes, positions, colours, meshes and attributes. Studio must confirm the art still draws and nothing collides differently, and note join time and memory.

919. **Built, needs Studio (Lane C, Studio 3508):** part of 915 (mobile). On 640 to 700 px wide phones (common Androids, iPhone SE) the GADGET button sat on the status card's right end; the card, wallet and buffs now narrow (never under 150 px) to stay clear of every cluster button, and the narrowed card's renown line reads "0/100  LV 3: Safehouse". Lane C 6 test across nine phone sizes, left-handed and three button sizes.

920. **Built, needs Studio (Lane C, Studio 3509):** part of 915 (mobile and tablets). On a 1024 x 768 iPad the world boss bar fell back to the centre over the radar with 8 px numbers, and incident rows' lines were 8 px on PC and tablets too. The bar now sits between the radar and the tracker with the short words, and a tracker line that would not fit at 10 px closes its gaps, shortens "studs" and then drops the distance.

921. **Built, needs Studio (Lane C, Studio 3510):** part of 915 (first-30 polish; "never ask nate for logs; show errors on screen"). Eight panels (Hero Pass, badge book, jobs, journal, mentor, nemesis poster, Rogues File, lore archive) spun "Loading..." for ever when the server never answered. Every loading note now turns into a red on-screen "No answer from the server yet. Close this and open it again." after 6 s, and the Hero Pass gets its own error with RETRY.

922. **Done (missions lane, nate card 2026-11-27 03:30Z):** "Should towers take longer to destroy, and destruction grow with level?" nate chose "Keep it as is": a level 5 hero still drops a tower in about 10 s, one super does it from level 20, and building damage stays flat after about level 20 (polish pass 37 measured it). No change; recorded in notes/Decisions.md.

923. **Built, needs Studio (Lane C, Studio 3511 with 3364):** from the missions lane's pass 38 (solo Downed window 4 s). On every phone GIVE UP lay over FLY, SUPER and DOWN, so a habit tap on SUPER gave up at once. On touch it is now a 0.5 s hold with a fill ("HOLD: GIVE UP"); mouse, keys and pad keep the tap. Lane C 9 test.

924. **Built, needs Studio (Lane C, Studio 3512):** part of 915 (mobile, first 30 minutes: the hero creator is the first screen). On a phone the creator's picture tiles shrank long names to 6 px and a locked tile's how-to-earn line to 4 px. Names now wrap to up to three lines, the lock line to two or three, and a cycler's pick to two. Lane C 10 test.

925. **Built, needs Studio (Lane C, Studio 3513):** part of 915 (mobile). On a 568 x 320 phone the journal's tabs shrank to 7 to 8 px (QUESTS, STORY, PERKS, SHOWDOWN) behind their icons. A tab now drops its icon when its name would shrink below about 12 px. Lane C 11 test.

926. **Built, needs Studio (Lane C, Studio 3514):** part of 915 (mobile, first 30 minutes). The intro comic page a new hero reads first, and every story page, had 7 to 9 px captions on a 667 x 375 phone. On a phone the caption box now spans most of the panel. Lane C 12 test.

927. **Built, needs Studio (Lane C, Studio 3515):** part of 915 (mobile, first 30 minutes). HOW TO PLAY ran off a 20:9 phone and its tabs were 39 px tall. The card now shortens to fit, and its tabs and page scroll. The phone check now also opens WELCOME BACK and WHAT'S NEW at every size (both pass). Lane C 13 test.

928. **Built, needs Studio (Lane C, Studio 3516):** from the missions lane's pass 40. On a phone the HQ station panel covered the training room during the boss sim. It now steps aside while the sim runs, the sim's bar shows the DPS, and the panel comes back when the sim ends. Lane C 14 test.

929. **Built, needs Studio (Lane C, Studio 3517):** part of 915 (mobile, first 30 minutes), asked by the missions lane. On a phone, the prologue's Skylance boss bar covered the status card, and the join ask and nemesis taunt covered the status card or tracker. On touch the Skylance bar now takes the boss bar's spot at the top of the tracker's column, and the join ask and taunt take the top-left corner card's spot. Lane C 15 test.

930. **Built, needs Studio (Lane C, Studio 3518):** part of 915 (mobile). On a phone the stealth eye meter covered the status card's right end, and the combo count sat over SUPER and the skill buttons (and was capped at 12 px text). The meter now heads the tracker column. The count sits in the open strip under the top row when there is room, else at the tracker column's top on a dark box, and draws big. Lane C 16 test.

931. **Built, needs Studio (missions lane, Studio 4015):** nate 2026-11-27 13:38Z, card "Should Awakening come less often? Right now it is up most of every fight." -> "Every 2-3 min". Config.Abilities.awakening.max 100 -> 250, gains unchanged (destroy-all, goes out in gaps113 or the next place).

932. **Built, needs Studio (Lane B, Studio 2137, 2141):** the missions lane's "For Lane B" notes from polish passes 39 to 44 (2026-11-27). 39-42 (2137): the gear card shows real stat changes, the loot toast names the piece it replaced, fight refusal lines, what an HQ upgrade opens, each dummy's own DPS, HQ mates on the squad map, the COMBO! hint only where a combo pays, squad split and share lines. 43-44 (2141): the super's POWERS line at 20 waits for its Skill Points, TOO DEEP on the boss bar under the Leviathan, a stalled Diver reads dazed, no open-Deep sea robots by an underwater giver; pass 43's Renown toasts checked (they match). 45-46 and the Awakening max 250 (2144): incident markers name their level (TOUGH far over you), a CHANGE OF PLANS alert when a new hero's near first boss replaces a named one, a second tap on a rank-up that changes no number (rank 2 on 41 skills), the AWAKENING bar shows its %.

933. **Built, needs Studio (Lane C, Studio 3519):** part of 915 (mobile). On a phone the toasts (LEVEL UP, loot, unlocks) came up across the top centre over BLOCK, GADGET and SUPER, and their tap-to-dismiss took the tap meant for the button under them in a fight. They now sit in the widest band at their height that no action button reaches into (over the radar and status card, which take no tap), step under a JOIN ask, trial or carry card there (on tablets too), and stay centred when no band is wide enough. Owner: Lane C (mobile7).

934. **Built, needs Studio (Lane C, Studio 3520):** part of 915 (performance, phones). Highlight outlines (charge glow, forms, auras, robots' hit flashes, throws, boss and event looks) were drawn with no limit. Roblox draws at most 31 at once (past that some silently drop, maybe your own), and each one is a GPU pass. A new Fx.HighlightBudget keeps each device to its preset's share (low 8, medium 16, high 28; Config.Presets highlights): your own hero's outlines first, then HlPriority, then the nearest. The rest wait off until there is room, and an outline its owner turns off stays off. Owner: Lane C (mobile8).

935. **Built, needs Studio (single lane, gaps115, Studio 4200-4202):** 2026-12-16 nate: "I'd actually like for you to automate finishing the rest of the game but keep usage low." One lane now works down this list. gaps115 = gaps114 + the unmerged Lane B park2 and Lane C mobile7/mobile8 + 931 (Awakening 250) with the balance retune it needed. Whether the city builds at start (nate's gaps113 empty sky) is still unproven: Studio 4200.

936. **Built (single lane, gaps116):** 2026-12-16 04:13Z nate: "sidequest service issue still exists". One giver failing to build stopped SideQuestService.init before its remotes and hooks connected; now hooks connect first, each giver builds on its own, a failing giver is named in the red error box. Needs Studio: if a giver is named there, send it.

937. **In progress (single lane, after gaps116):** 2026-12-16 04:56Z nate: "Feel like I need the fighting to be more cinematic".

938. **In progress (single lane, gaps116+):** 2026-12-16 04:57-04:59Z nate: "maybe we need to change the whole combat/camera system", "Nah it's not the effects it's the way the fights go down", then "Yes that one" to a Naruto Ultimate Ninja Storm-style fight: a lock-on camera tight on the target that circles the fight, staged round the two fighters, dash in and out, camera cuts on big attacks and finishers. Plan: notes/Combat Camera Plan.md. Phones must work.
- 939. (2026-12-16 16:03Z, nate: "Just stuck on starting loading screen" / "none of the side quests working either") Status: fixed in gaps117 (side quests build over frames on their own thread), needs Studio 4206. Owner: Capeline lane.
- 940. (2026-12-16 16:15Z, nate: "let teh game load more with loading screen ... cut to game and like nothing was loaded and was super slow") Status: gaps118 card waits for the built world and givers, needs Studio 4209. Owner: Capeline lane.
- 941. (2026-12-16 22:06Z, nate: "capeline stuck on building the city 98%") Status: gaps119 fixed (side quest site picks cached, under 1 s), needs Studio 4211. Owner: Capeline lane.
- 942. (2026-12-16 22:18Z, nate: side quests "just says still loading. try again in a moment") Status: gaps120 self-heal + cause in red box, needs Studio 4212. Owner: Capeline lane.
- 943. (2026-12-16 22:18Z, nate: "i want superspeed to run up buildings insetad of crawl") Status: gaps120 wall sprint, needs Studio 4213. Owner: Capeline lane.
- 944. (2026-12-16 22:21Z, nate: "let the leap mobility crawl up walls but slow") Status: gaps120 slow crawl on grab, needs Studio 4214. Owner: Capeline lane.
- 945. (2026-12-16 23:27Z, nate: "I do like the camera maybe just needs some polishing") Status: "Sometimes it feels too close" -> gaps121 pullMin 6, needs Studio 4215. Owner: Capeline lane.
- 946. (2026-12-18 19:21Z, nate: "why do all side quests in cape line tell me to play further in the story first. also how many side quests do we have", then "Do both" to naming the mission and opening some after mission 1) Status: gaps122 built: the toast and Journal name the mission; 10 chains open after the prologue (The Last Train, The Big Parade, The Curfew Bell at level 3, The Carousel 4, The Perfect Street 5, the 5 origin lines 5). 73 chains (74 with the framework sample). Needs Studio 4216-4217. Owner: Capeline lane.
- 947. (2026-12-18 19:22Z, nate: "also it feels pretty good, camera could maybe use a little more polish but yeah"; 19:22Z "nothing really i just wanna make sure it doesnt get glitchy or buggy think deeply about the game") Status: gaps122 camera robustness pass built (walls, cut-ins, screens, respawn, hidden timer, PvP auto lock, NaN, hitches), needs Studio 4220-4222. Owner: Capeline lane.
- 949. (2026-12-18 19:33Z, nate: "finish the rest of hte code on capeline and lets launch it") Status: in progress: the fight plan, the launch-build Partial and Missing items, launch readiness and a launch-day list, build by build after gaps123. Owner: Capeline lane.
- 950. (2026-12-18 19:36Z, nate: "and lets make sure each game is playable and polished for all devices") Status: open: a device pass (phone, tablet, PC, gamepad) in the launch readiness builds. Owner: Capeline lane.
- 951. (2026-12-18 19:37Z, nate: "each games needs to focus on getting max ctr, replayablity, any other roblox metric") Status: open: a Roblox metrics pass (click-through, first 5 minutes, D1/D7, sessions, social, FunnelKit) in the launch builds. Owner: Capeline lane.
- 952. (2026-12-18 19:39Z, nate: "we need to work on the intro and prologue for capeline i wont lie", "looks unifinished and unpolished. the cutscenes, the quick time events, evevrything") Status: gaps123 pass 1 built (the comic QTE plate, a black cover on the prologue's jumps, cutscene moves that land), needs Studio 4223-4228; more beats after nate names the worst. Owner: Capeline lane.
- 953. (2026-12-18 19:55Z, nate: "no it wasnt the circle bro it was what was happening during it. put it back to how it was"; "Like the jumping one at the prologue, he wasnt jumping onto the proper locations"; "like he was going through buildings") Status: gaps124 built: the prompt reverted; jumps land on the real roofs and clear buildings, needs Studio 4229-4231. Owner: Capeline lane.
- 954. (2026-12-18 19:59Z, nate: "i need you to find a way to audit the entire campagin and all the quests for capeline, because im not doign allat"; "but i need the audit to be smart and deep"; "like think of all thediffernet aspects and factors of the game, the player, the enemies, the map, way more"; "every weapon too") Status: gaps124 built: tests/audit.luau (notes/Audit Report.md: 0 Critical, 0 High) plus the deep walks (every mission, side quest chain, weapon, boss, act, choice) all passing, and the Dev panel's AUTO-TEST ALL for the real city; needs Studio 4233. Owner: Capeline lane.
- 955. (2026-12-18 20:2xZ, nate: "did you do a ui, menu audit too?", "i meant like full game audit") Status: gaps124 built: tests/ui_audit.sh draws 35 screens at 5 device sizes (notes/UI Audit.md: 0 Critical, 0 High after the fixes: menu panels clear the top row, the emote picker's X, the trial board kept on screen); needs Studio 4234. Owner: Capeline lane.
- 956. (2026-12-18 20:2xZ, nate: "with the same level fo depth that you did for hte audit on capeline, i need that for the other two games") Status: open: Mossbell and Slowdraw audits, routed by the coordinator to those games' threads. Owner: coordinator.
- 957. (2026-12-18 20:41Z, nate on the coordinator's plan to publish privately first and test real servers: "i agree with what you said though. Ok yeah great idea") Status: gaps124 built: LIVE CHECK (saves, Robux items, a 30-hero load; Studio 4235), the notifications opt-in and friend invite after the first boss win (4236), a hero-face thumbnail brief (notes/Store Page.md). First minute: nate picked "1." (faster, same order, 20:48Z): gaps124 built: a 20 s film, the creator on a ready-made hero with PLAY first, a 12 s ceremony (Studio 4237). Owner: Capeline lane.
- 948. (2026-12-18 19:27Z, nate: "maybe it should be a little easier to snap out of the lock on") Status: gaps122 built: a camera swipe or drag of about 40 degrees, or running or flying off, lets go (LOCK still does); needs Studio 4218-4219. Owner: Capeline lane.
- 958. (2026-12-18, nate: "Superhero City") Status: done in gaps125: the store title is "Capeline: Superhero City" and the loading card reads SUPERHERO CITY. Owner: Capeline lane.
- 959. (2026-12-18, nate: "Is the economy balanced for all 3?") Status: answered for Capeline in gaps126 (notes/Economy Check.md, no change needed). Owner: Capeline lane.
- 960. (2026-12-18, nate's RailYard.rbxm upload from Studio) Status: done in gaps127: the rail yard draws in his models (Art.RailYard, 74 meshes); needs Studio 4244. Owner: Capeline lane.
- 961. (2026-12-19, nate: "npcs in capeline kinda just floating. if thats meant to be then thats okay, but at least give them believable idle poses", "i mean quest givers") Status: gaps128 built: givers, helpers, mission talk people (were 1.5 studs up), Lodestar and stranded citizens settle on the real ground; a living stand under every gesture (four stances, breathing, weight shifts, the head turning to you); needs Studio 4245. Owner: Capeline lane.
- 962. (2026-12-19 00:25Z, nate: "yeah youre definitely gonna have to do more audits. i dont even know how to complete tidal surge quest unles its broken. i try to rescue npc, they get on my back, i bring them out of water. nothing happens. am i supposed to do somethign else? if so then why dont i, the player, know that? or is it just broken") Status: gaps128 built: Tidal surge's boats were up to 250 studs off with no mark and some people and boats stood on the harbour's water; now nobody on the water, BOAT marks, and while carrying a drop-off mark, green pillar and tracker line. The pass also fixed: every event's what-to-do on its tracker row (it showed once), the far generators, gates and clamps marked, side quest carry steps marking the person first (57 chains) and fetch steps the next piece (71 chains). Needs Studio 4246-4248. Owner: Capeline lane.
- 963. (2026-12-19 01:28Z, nate: "customize the cursor on capeline. dont use default") Status: built (gaps129): a comic arrow cursor (normal, hover over buttons, press) on every screen with a mouse, the aim reticle unchanged; shows once nate uploads the three cursor images (upload-gaps129) and apply_gaps129.py sets their ids. Studio 4249. Owner: Capeline lane.
- 964. (2026-12-19 01:28Z, nate on Dex the Firefighter in gaps128: "This is sloppy", "the model and the bland popup") Status: built (gaps129): every prompt is a comic card (role icon, SIDE QUEST or STORY tag, name, TALK, the device's key or TAP, pop-in and fade, hold bar), smaller on phones; givers' arms hang at their sides; Dex and the others wear tidy plain outfit colours until the upload, then their drawn Shirt and Pants. Studio 4250-4251. Owner: Capeline lane.
- 965. (2026-12-19 01:32Z, nate: "and the clothes aren't on him correctly either", "this is a common issue throughout the game") Status: built (gaps130): the 102 side quest people now wear Roblox catalog Shirt and Pants (no upload needed; story cast keeps its suits; was: built (gaps129), waiting on nate's upload: 106 of 157 people outfits wait on their Shirt and Pants (upload-gaps129) and wear plain colours meanwhile, never slabs; tests/gaps129_outfits_test.luau checks every people outfit, robot uniform, giver look and creator kit on 24 bodies (0 off); contact sheet in capeline/previews/gaps129. Studio 4251. Owner: Capeline lane.
- 966. (2026-12-19 01:32Z, nate: "honestly just get rid of the anime option in this game", "we will do anime game") Status: done (gaps129): the EFFECT STYLE choice is out of the creator, Dev panel and Test Lab; saves load as Comic. Kept until nate says: the Spirit Blade pack, the an_ costume kits, the anime suits and the catalog hair named Anime. Studio 4253. Owner: Capeline lane.
- 967. (2026-12-19 01:37Z, nate: "ah the problem with these new fights are that the superheroes dont share any mobility powers. This may be difficult to code since you have to make them fight differently.") Status: built (gaps129): rivals fly, speed, leap, flip and swing with the players' own picks and fight by them. Studio 4414-4416. Owner: Capeline lane.
- 968. (2026-12-19 01:37Z, nate: "The shops arent showing the previews for anything") Status: built (gaps129): the preview copied the live character (empty with no character) and only packs changed it; now it builds its own hero and every item shows (pack, weapon, effect, emote, travel style), and Gizmo, the Weapon Rack and the Hero Pass got previews. Studio 4252. Owner: Capeline lane.
- 969. (2026-12-19 18:13Z, nate: "amke it easier to get up crane towers") Status: done (gaps132): lift pads at the Docks cranes and Crane Tower. Owner: Claude.
- 970. (2026-12-19 18:19Z, nate: "sometimes the characters are in the ground like act 2 mission 1 ... the producer"; "maybe the game should have music for different context") Status: done (gaps133): mission people settle onto the real floor; fights and bosses play the battle loops. Owner: Claude.
- 971. (2026-12-19 18:21Z, nate: "for the grab objects. swing still doesnt work ... just stick to throw") Status: done (gaps134). Owner: Claude.
- 972. (2026-12-19 18:24Z, nate: "the cutscene camera that is supposed to show the line factory for mission 2 act 2 just shows like a neighborhood") Status: done (gaps134). Owner: Claude.
- 973. (2026-12-19 18:27Z, nate: "id prefer the opening use [comic book cutscenes] instead of the cutscene with lodestar running from those bots. so that opening, then the cutscene with silas and ur character, character creator, qte, fight, then to open world") Status: built, needs Studio (gaps136: rendered comic page, Ceremony, creator, then the rest; Studio 4428-4429). Owner: Claude.
- 974. (2026-12-19 18:29Z, nate: "sometimes npcs dissapear in cutscenes too ... like lodestar in act 2 ... mission 5 and 4") Status: built (gaps134): Lodestar on the real floor; needs Studio. Owner: Claude.
- 975. (2026-12-19 18:30Z, nate: "i still have npcs sinking into the grass at the central park") Status: built, needs Studio (gaps135: no grass blades under paths, picnics, buskers; Studio 4427). Owner: Claude.
- 976. (2026-12-19 18:34Z, nate: "cranes's lab design is kinda lame. should be rows of those pods. floating people in them. act 3 mission 1") Status: built, needs Studio (gaps137: 59 glass pods with floating people; Studio 4430). Owner: Claude.
- 977. (2026-12-19 18:42Z, nate: "a lot of these cutscenes aren't cinematic enough ... especially these last two ... throughout the game" (in-engine ones; the comic scenes are good)) Status: built, needs Studio (gaps138: every mission cutscene cut on its lines; Studio 4431). The prologue's beats were reworked in gaps123. Side quest scenes cut too (gaps144; Studio 4437). Owner: Claude.
- 978. (2026-12-19 18:43Z, nate: "some area designs too like this final mission area ... very empty and undetailed") Status: built, needs Studio (gaps139: summit dressed; Studio 4432). Owner: Claude.
- 979. (2026-12-19 18:44Z, nate: "im not a fan of the medic voiceline when you get downed") Status: done (gaps134). Owner: Claude.
- 979. (2026-12-19 19:44Z, nate: "i dont want any messages from patch until the prologue skylance boss is finished, make sure of this. and you may have to chagne some lines too") Status: built, needs Studio (gaps140: Patch first speaks after Skylance's face cracks; Crane taunts before; Studio 4433). Owner: Claude.
- 980. (2026-12-19 19:46Z, nate: "the photo mode should also let me rotate camera") Status: built, needs Studio (gaps141; Studio 4434). Owner: Claude.
- 981. (2026-12-19 19:47Z, nate: "some glitchy textures by hero hall" + 2 screenshots) Status: fountain built, needs Studio (gaps142; Studio 4435); contest stage moved onto the plaza top with a plinth (gaps143; Studio 4436). Owner: Claude.
- 982. (2026-12-20 20:28Z, nate: "mobile is unplayable on capeline theres so much on my screen" + phone screenshot; 20:39Z: "get rid of the Roblox health bar that pops up in top right, we already have our own") Status: built, needs Studio (gaps149; Studio 4438). Then (20:52Z) "the after is still way too much, too many buttons", picked 4 buttons keep BLOCK: built (gaps150; Studio 4439). Owner: Claude.
- 983. (2026-12-20 21:59Z, nate: "thats still too much" / "the buttons are fine" / "but the stuff on hte left side of the screen are too much"; picked the bare screen) Status: built, needs Studio (gaps151; Studio 4440). Owner: Claude.
- 984. (2026-12-20 22:59Z, nate: "i dotn see how to swtich to weapon on mobile. also didnt know that i had to double tap leap to fly"; 23:01Z "remember the weapons has a set of powers too") Status: built, needs Studio (gaps152; Studio 4441). Owner: Claude.
- 985. (2026-12-21 21:58Z, nate: "for capeline i cant see other player's models at all, just their name. also the whole prologue with the qte's are messed up. the cutscene after the skylance fight is usually messed or in like one of those train cars on the railyard map. and get rid of the crane cutscene when it zooms in on his building after the fight.") Status: name tags, post-Skylance shot and Crane shot built, needs Studio (gaps153; Studio 4442-4444); QTE problem: asked nate what is wrong. Owner: Claude.
- 986. (2026-12-22 02:22Z, nate: "the npcs around the central park area are still like walking normally but half their body is inside the terrain") Status: built, needs Studio (gaps154; Studio 4445). Owner: Claude.
