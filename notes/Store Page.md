# Store Page: icon, thumbnails, description (M12)

Briefs for the experience icon, the 3 thumbnails and the store text. The spec's asset list says marketing is "concept art, 3 icon variants, 3 thumbnails: generated, hand-edited". Nothing here is made or uploaded without nate's OK. Everything must be original: no real hero, no anime character, no famous emblem, colour-and-symbol combo or pose that copies one.

## Rules for every image
- Our characters only: a player-made hero and villain in creator pieces, Lodestar, Crane's Spark Troopers and robots, the world bosses (Rustjaw Prime, the Lumen Maw, the Leviathan Engine; the other three only once nate OKs their drafts), the War-Frame, the famous fakes (Radiant, Bulwark, Skylance), Gizmo. (2026-11-22, EL 679: Old Beacon, the Velvet Paw and Sovereign Null are the old lore; do not use them.)
- Robots only as enemies, sparks not blood. Cartoon, bright, readable at 150 px on a phone.
- Show both looks the game sells: one Comic hero (bold outline, primary colours, a cape) and one Anime hero (sharp hair, glowing aura, speed lines). nate asked for both audiences.
- Text on images: at most 3 words, big, and never a claim Roblox would reject ("best", "free Robux", fake update badges).
- Generate, then hand-clean in one style; check the generator's licence allows commercial use (note it in Tools.md).

## Icon (512 x 512), 3 variants to A/B test
1. **Hero in flight**: a Comic hero flying at the camera, fist forward, cape snapping, a burst of blue Volt (lightning path) behind, Brightharbor towers small below. Strong silhouette, no text.
2. **Hero vs villain clash**: an Anime hero (white hair, gold aura) and a Syndicate villain (purple, horned mask) meeting fists in the centre, a white shockwave ring between them. No text.
3. **Boss hook**: a hero tiny against the huge Rustjaw Prime robot head filling the frame, red eye glow, sparks. Word "CAPELINE" at the bottom only if it stays readable at small size.
Test with Roblox's experience icon A/B tool if it is available (verify), 1 week each, keep the best click-through.

## Thumbnails (1920 x 1080), 3
1. **Fly the city**: a hero banking between towers at sunset, speed lines, a building collapsing in the background with dust and chunks. Caption: "FLY. FIGHT. SAVE."
2. **Build your hero**: the creator line-up: the 5 archetypes side by side (Elemental, Rogue, Powerhouse, Mystic, Shapeshifter), Comic and Anime looks mixed, each with one path's effect (for example Fire, Trickster, Titan, Time, Morph). Caption: "HERO OR VILLAIN?"
3. **World boss**: 10+ players flying around the Lumen Maw over the Docks, the boss bar at the top, fireworks. Caption: "20-MINUTE WORLD BOSS" (check the number matches Config.Boss before upload).
Optional 4th: the 28 s trailer art/export/intro/Trailer.mp4 (EL 681, made 2026-11-22 by art/intro/trailer.py from the cold open, the store art and the comic panels; Roblox allows video thumbnails, verify the rules; needs the ID check, Launch Checklist).

## Concept art (3, for the group page and update posts)
Lodestar on a Downtown roof at dusk with the Vigil's signal behind him; a Syndicate crew on a crane at the Docks; Crane's War-Frame in its arena. (Rewritten 2026-11-22 for the current lore, EL 679.)

## Title and description
- Title: **Capeline: Superhero City** (nate's pick, 2026-12-18; the brand stays Capeline, and the loading card reads CAPELINE over SUPERHERO CITY). For an update add a short tag only: "Capeline: Superhero City [WORLD BOSS]"; no all-caps spam.
- Description (draft, under 1,000 characters; rewritten 2026-11-22 for the current lore, EL 679; check the numbers against the live config before upload):
  > Make your own hero or villain and take to the skies over Brightharbor, a comic-book city you can smash to rubble. Join the Vigil and protect it, or join the Syndicate and run it, while Crane's machines hunt everyone with a Spark.
  > - Build your look: comic capes or anime auras, or mix both.
  > - 5 archetypes and 27 power paths, from fire and lightning to time and shapeshifting, with an Awakening super mode.
  > - Fly, swing, leap or run across the city, and break walls, roads and whole buildings.
  > - Story missions, side quests with real twists, contracts and underwater areas.
  > - Every 20 to 30 minutes a giant world boss arrives and the whole server fights it together.
  > - PvP is opt-in from level 10.
  > Looks are cosmetic: nothing sold changes your stats.
- Genre: Action (verify the current genre list), Fighting/RPG tags if offered.
- Age: the content questionnaire answers decide it (expected Moderate, 9+). Do not market to under 9s.

## Before upload
- [ ] nate picks the art tool and approves each image.
- [ ] The leaked-name and look check (Playtest Kit #42) passes for every image.
- [ ] The numbers in captions match the live config.

## Store art refresh (2026-11-18, overnight queue item 13)
New icon variants and ad thumbnails with the newer villains and bosses, made the same way as the 2026-11-17 picks (the game's own Blender meshes posed for a poster, ink outlines on the figures, the effects library's cards, then the same grade, speed lines and caption style). Files: `art/export/store2/` (upload sizes), renders before the finish in `art/export/store2/raw/`, previews `art/export/store2/preview_sheet.png` (each icon at 400, 150 and 50 px) and `preview_small.png` (each thumbnail at 480 and 240 px wide). Rebuild with `bash art/store/make2.sh` (one image: `bash art/store/make2.sh icon_maw`; `--draft` for a quick half-size pass). Nothing was uploaded.

Icons (512 x 512, no text): three hooks for the icon A/B test (target CTR 2.5% or better, Paid Ads Playbook).
- `icon_maw.png` (recommended first): the Anime hero (white spikes, gold aura, red jacket) punching a gold blast into the Lumen Maw's glowing jaws at night. A hero in action (nate's icon rule), one focal point, gold against cyan and navy, reads at 50 px.
- `icon_fake.png`: the twist up close: the Comic hero's red fist landing on Radiant's face, cracked half open to the metal plate and a red eye. The strongest small-size read (one face, one red dot); test it against icon_maw.
- `icon_titan.png`: the boss hook (icon brief 3): the Comic hero rising at the camera, Volt crackling round his fist, in front of Rustjaw Prime nearly in silhouette against a red sunset, its eyes burning red. Busier at 50 px; the third arm of the test.

Thumbnails (1920 x 1080, 3 words each):
- `thumb_maw.png`, "GIANT WORLD BOSSES": the Comic hero's Volt lightning into the Lumen Maw's jaws over the Old Quarry (its arena) at night, a squad diving in, the boss bar. For the boss arm of the ad test (with or instead of thumb_boss).
- `thumb_deep.png`, "FROM THE DEEP": the Leviathan Engine rearing out of the sea at the Trench (its arena, at the water's surface), spray and foam, the hero's lightning on its head, the boss bar. Sells the sea and the underwater side.
- `thumb_fakes.png`, "SPOT THE FAKE": the famous fakes posing as heroes on a Downtown roof at sunset, Radiant in front with its face cracked to the plate and a red eye, Bulwark and Skylance behind. The fake-hero twist arm (with or instead of thumb_twist).
- `thumb_giant.png`, "TOPPLE THE GIANT": Wind-Up Lane's finale in the Suburbs: the Wind-Up Giant stomping down the street (its 10-stud body), the hero punching in, the Bramblebeast and the Voidhound (the other finale creatures) behind. Sells the side quests.

Before upload (adds to the list above):
- [ ] The finale creatures (art/export/finales/*.fbx) and the world bosses (art/export/Bosses.fbx) are imported and showing in the game, so the images only show what players will see; re-render after any change to those looks (`bash art/store/make2.sh`).
- [ ] Bulwark's and Skylance's store looks are close stand-ins for their creator pieces (Plated Suit, Great Pauldrons, Wind Scarf, High Ponytail) drawn on the blocky body; compare them with the game once and say if anything should change.
- [ ] Pick 2 or 3 per test; the old picks (art/export/store) stay valid.

## Thumbnail brief 3: hero faces (2026-12-18, the coordinator's Roblox metrics research; nate: "Ok yeah great idea")
The store title is "Capeline: Superhero City" (nate, 2026-12-18): a caption may say SUPERHERO CITY, and the name in any corner logo is CAPELINE.
Roblox's home page now ranks by click-through and players coming back, and the thumbnails that win on it show a face close up with a strong look on it. Five new 1920 x 1080 thumbnails, made the same way as store2 (the game's own meshes posed in Blender, ink outlines, the effects library, the same grade and caption style). Nothing is made into a live upload without nate's OK.
Rules for all five (on top of "Rules for every image" above):
- The hero's face fills a third to half of the frame, eyes toward the camera or the action, one clear feeling (fierce, grinning, shocked, determined). Readable at 240 px wide.
- No gun or weapon pointing at any character, hero, villain or robot: Roblox's thumbnail rules don't allow it. A Marksman or Engineer weapon may show held up, aimed off frame or at the sky only. Powers (lightning, fire, frost) hitting a robot or a boss are fine.
- At most 3 words, the same caption style as store2.
1. **"SPARK AWAKENS"**: the Comic hero's face close up, eyes glowing Volt blue, lightning running up the cheek, the Ceremony's crowd blurred behind. Sells the origin moment.
2. **"HERO OR VILLAIN?"**: split face down the middle: the Anime hero's half (gold aura, white spikes, grin) and the same face as a Syndicate villain (purple mask, red eye). Sells the choice.
3. **"SPOT THE FAKE"**: Radiant's face filling the frame, cracked open to the metal plate and the red eye, the hero's shocked face small in the corner. A close-up version of thumb_fakes.
4. **"GIANT WORLD BOSSES"**: the hero's face up close, teeth gritted, lit by the Lumen Maw's cyan glow, the boss's jaws huge behind. A close-up version of thumb_maw.
5. **"FLY THE CITY"**: the hero mid-flight, face and fist toward the camera, cape snapping, Brightharbor's towers falling away below at sunset.
The store2 set already passes the gun rule (no weapon in any of the four); keep them as the other arm of the test.
