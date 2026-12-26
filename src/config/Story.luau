-- Story (spec: Opening, Act 1 story, quests; Act 1 choices; Side quests; nate's lore doc, build plan steps 3
-- and 5). Pure data: the Ceremony prologue's beats and lines, the 6 Act 1 missions (mission 1 is the prologue
-- itself), the 3 choices with each side's own options and the 7 mission pockets (side quests live in
-- Config.SideQuests, lore step 10). Every number is a starting value to tune. All names and characters are original.
--
-- Act 1 missions (nate's lore, build plan step 5): every mission is co-op. `hero` and `villain` list the same
-- number of stages; a stage whose entry is the very same table in both lists is shared (one boss, one camera
-- beat, one goal for the whole party, with each side's own objective text: `text` and `villainText`), and a
-- stage with two different entries runs both at once in the same pocket, each side on its own job. The party
-- moves on when every side present has finished the stage. Camera beats (kind "scene") are short in-engine
-- moments with fixed subtitled lines: `who` names a speaker in guides.speakers; a line with `hero` and
-- `villain` texts reads by the side (nothing free-typed).
-- Guide lines (lore step 6): a stage's `radio` lines play through the guide line queue as the stage starts
-- (Patch on the radio, Lodestar in person where he stands), the same line shape without `at`.

-- Shared stages (the same table in both lists)
local SAFEHOUSE_TUNNELS = {
	kind = "scene",
	seconds = 14,
	focus = "door",
	lodestar = "door", -- Lodestar stands here (in person)
	lines = {
		{
			at = 0.5,
			who = "lodestar",
			text = "Stay close. These tunnels ran under the city long before Crane did.",
		},
		{
			at = 5,
			who = "patch",
			text = "Hi again! Patch, your friendly voice in the walls. Old Star, did you warn them about the drones?",
		},
		-- choices pass (2026-11-23): the earlier pick remembered (DRAFT lines, nate to approve)
		{
			at = 9.5,
			who = "lodestar",
			side = "hero",
			when = { 4, 1 },
			text = "That kid you pulled clear at the Hall? Patch found her. Safe at home, telling everyone about you.",
		},
		{
			at = 9.5,
			who = "patch",
			side = "hero",
			when = { 4, 2 },
			text = "The news crew you caught put you on every channel. Half the city thinks you're a hero now. Half.",
		},
		{
			at = 9.5,
			who = "patch",
			side = "villain",
			when = { 4, 1 },
			text = "Crane's stolen medal is on every news show. 'Taken by a rogue.' The Syndicate loved it.",
		},
		{
			at = 9.5,
			who = "patch",
			side = "villain",
			when = { 4, 2 },
			text = "That keycard you lifted opens Crane's service doors. I already copied it. You're welcome.",
		},
	},
}
local SAFEHOUSE_GAUNTLET = {
	kind = "reach",
	at = "gauntletEnd",
	-- nate 2026-11-21 03:32Z ("ive died like 6 times in this mission"; card: The Safehouse): 3 turrets (was 4)
	-- at 0.5x damage
	turrets = 3,
	dmg = 0.5,
	room = 2,
	text = "Get past the old security line",
	quiet = "gauntlet", -- stealth (2026-11-21): the optional quiet route, Config.Stealth.quiet.routes
	radio = {
		{ who = "lodestar", text = "Old turrets. They track heat, not faces. Keep moving and stay low." },
	},
}
local SAFEHOUSE_OFFER = {
	kind = "scene",
	seconds = 20,
	focus = "door",
	lodestar = "door",
	lines = {
		{
			at = 0.5,
			who = "lodestar",
			text = "Everyone with the Spark is being hunted. Crane's machines scan for it, so nobody can hide.",
		},
		{
			at = 5.5,
			who = "lodestar",
			hero = "The Vigil protects this city, even while it hunts us. Stand with us.",
			villain = "I know what you are. Crane wants your Spark as much as mine. Share the hideout, and keep your hands off my people.",
		},
		{
			at = 10.5,
			who = "patch",
			hero = "Welcome to the Vigil! I made you a badge. It's mostly tape.",
			villain = "A Syndicate crook in our safehouse? Fine. I'm hiding the snacks, Old Star.",
		},
		-- act1-choices (nate, 2026-11-19): the set-up for the Safehouse choice. A line with `side` reads for that
		-- side only (StoryPlan.sceneLines): Lodestar asks the Vigil's name; the Syndicate's offer comes from the
		-- Chairman, the masked boss who sends the Syndicate's orders in Acts 1 and 2 (lore "More decisions")
		{
			at = 15,
			who = "lodestar",
			side = "hero",
			text = "One more thing, rookie. I like to know who I'm trusting. What's your real name?",
		},
		{
			at = 15,
			who = "chairman",
			side = "villain",
			text = "This is the Chairman. Keep the old hero's roof, but you work for me now. A fair cut of every job.",
		},
	},
}
-- act1-choices: after the Safehouse choice. A line with `when = { choice, option }` reads only for a hero whose
-- own pick in that save slot is that option (and only on its `side`: each side has its own options). Act 1's
-- hints at Lodestar's secret (lore, 2026-11-19): the torn photo by the door (PocketLayout's dungeon) and how he
-- dodges Patch's question about his old students. Nobody explains it until Act 2.
local SAFEHOUSE_AFTER = {
	kind = "scene",
	seconds = 13,
	focus = "door",
	lodestar = "door",
	lines = {
		{
			at = 0.5,
			who = "lodestar",
			side = "hero",
			when = { 5, 1 },
			text = "A real name. Thank you. I'll keep it safe, the way I keep you safe.",
		},
		{
			at = 0.5,
			who = "lodestar",
			side = "hero",
			when = { 5, 2 },
			text = "Keep it, then. A mask keeps the people you love out of this.",
		},
		{
			at = 0.5,
			who = "chairman",
			side = "villain",
			when = { 5, 1 },
			text = "Smart. The Syndicate looks after its own. Don't make me regret it.",
		},
		{
			at = 0.5,
			who = "chairman",
			side = "villain",
			when = { 5, 2 },
			text = "A bigger cut? Bold. Fine. Earn every coin of it, or I take it all back.",
		},
		{
			at = 5,
			who = "patch",
			hero = "Hey, Old Star, who are the kids in that torn photo by the door? Your old students?",
			villain = "Don't touch the torn photo by the door. Old Star gets weird about it. Trust me.",
		},
		{
			at = 9,
			who = "lodestar",
			hero = "Old friends. A long time ago. Patch, show our rookie the bunks.",
			villain = "That photo is none of your business. Rest up. Then get out of my safehouse.",
		},
	},
}

local FRAMED_BRIDGE = {
	kind = "scene",
	cast = { kind = "Radiant", hover = 14 }, -- EL 898: who stands at the focus while it plays (StoryFx; the real one replaces it)
	seconds = 15.5,
	focus = "boss",
	lines = {
		{ at = 0.5, who = "patch", text = "Radiant's over the bridge, and the cables are snapping!" },
		{ at = 4, who = "radiant", text = "Stay back, citizens! A rogue Spark hero did this!" },
		{ at = 7.5, who = "patch", text = "A rogue Spark? Those are Radiant's own light bolts!" },
		-- choices pass (2026-11-23): the earlier pick remembered (DRAFT lines, nate to approve)
		{
			at = 11,
			who = "patch",
			side = "hero",
			when = { 5, 1 },
			text = "Old Star kept your real name off every file, like he promised. Crane's scanners have nothing on you.",
		},
		{
			at = 11,
			who = "patch",
			side = "hero",
			when = { 5, 2 },
			text = "No name, no file. Even I don't know who you are. Old Star says that's how it should be.",
		},
		{
			at = 11,
			who = "chairman",
			side = "villain",
			when = { 5, 1 },
			text = "My people kept your face off Crane's news, as agreed. Now earn it on that bridge.",
		},
		{
			at = 11,
			who = "chairman",
			side = "villain",
			when = { 5, 2 },
			text = "You wanted a bigger cut. Here's your chance to earn it. Don't come back empty-handed.",
		},
	},
}
local FRAMED_FAKE = {
	kind = "fake",
	enemy = "Radiant",
	at = "boss",
	hpMult = 1.8, -- (EL 884: was 0.8; about 40 s+ solo at the mission level, BossCinema.soloSeconds)
	dmg = 0.6,
	script = "radiant", -- (EL 884) telegraphs, openings and phase breaks (Config.Story.bossScripts, Shared.FakeBoss)
	text = "Crack Radiant's face on camera",
	villainText = "Knock Radiant down for its data core",
	radio = {
		{
			who = "patch",
			hero = "Radiant's coming down! Hit hard and crack that golden face on camera!",
			villain = "Radiant's coming down. Knock it flat. That core is worth a fortune.",
		},
	},
}
local FRAMED_PROOF = {
	kind = "scene",
	cast = "Radiant", -- EL 898: who stands at the focus while it plays (StoryFx; the real one replaces it)
	seconds = 8,
	focus = "fake",
	lines = {
		{
			at = 0.3,
			who = "patch",
			hero = "Its face! It's metal! And you got it ALL on camera!",
			villain = "Metal under the gold. And there's a data core glowing in its chest.",
		},
		{ at = 4.5, who = "radiant", text = "Identity compromised. Retreat." },
	},
}
local FRAMED_NEWS = {
	kind = "scene",
	seconds = 10,
	focus = "spawn",
	lines = {
		{
			at = 0.5,
			who = "crane",
			text = "Radiant reports a rogue Spark wrecked the bridge. Crane Industries is helping every victim.",
		},
		{
			at = 5.5,
			who = "patch",
			hero = "Lies. But we've got the footage, and Old Star is going to love it.",
			villain = "Lies. Not that you care, as long as you got paid.",
		},
	},
}

local COPY_SCAN = {
	kind = "scene",
	cast = "twin", -- EL 898: who stands at the focus while it plays (StoryFx; the real one replaces it)
	seconds = 15.5,
	focus = "copy",
	lines = {
		{ at = 0.5, who = "patch", text = "Hold still. Something on that roof is scanning you." },
		{
			at = 4,
			who = "patch",
			text = "It copied your Spark. Your face, your powers. That's YOU over there!",
		},
		{ at = 8, who = "copy", text = "Copy complete. I'll take your life from here." },
		-- choices pass (2026-11-23): the earlier pick remembered (DRAFT lines, nate to approve)
		{
			at = 11,
			who = "patch",
			side = "hero",
			when = { 1, 1 },
			text = "The people you saved on the bridge keep posting sightings of this thing. It's wearing your good name.",
		},
		{
			at = 11,
			who = "patch",
			side = "hero",
			when = { 1, 2 },
			text = "Bad news: Radiant's drones followed you here after that chase. Incoming, right now!",
		},
		{
			at = 11,
			who = "patch",
			side = "villain",
			when = { 1, 1 },
			text = "Radiant's data core scrambles Crane's scanners up here. Nobody is coming to help your copy.",
		},
		{
			at = 11,
			who = "patch",
			side = "villain",
			when = { 1, 2 },
			text = "Bad news: that cash van had a tracker in it. Crane's guards are coming up the stairs.",
		},
	},
}
local COPY_TWIN = {
	kind = "twin",
	at = "copy",
	text = "Beat your evil twin across the rooftops",
	villainText = "Beat the copy wearing your face",
	radio = {
		{
			who = "patch",
			hero = "It fights like you, so think like you! Find the move it hasn't copied yet!",
			villain = "It fights like you and cheats like you. So cheat harder!",
		},
	},
}
local COPY_AFTER = {
	kind = "scene",
	seconds = 9,
	focus = "copy",
	lines = {
		{
			at = 0.5,
			who = "patch",
			hero = "Whoever can copy you can copy anyone. The city needs proof it can see.",
			villain = "Somebody out there copies anyone they like. Someone should show the whole city, for a price.",
		},
		{ at = 5, who = "patch", text = "Crane Tower has the biggest broadcast mast in town. Just saying." },
	},
}

local SIGNAL_CLIMB = {
	kind = "reach",
	at = "top",
	text = "Climb Crane Tower",
	radio = {
		{
			who = "patch",
			hero = "Crane Tower. Biggest mast in town. Climb, and smile for nobody.",
			villain = "Crane Tower. Every screen in town runs through that mast. Climb.",
		},
	},
}
local SIGNAL_INSIDER = {
	kind = "scene",
	seconds = 13,
	focus = "mast",
	lines = {
		{
			at = 0.5,
			who = "insider",
			text = "You don't know me. I work for Crane, and I've seen what's in his vaults.",
		},
		{ at = 5, who = "insider", text = "The broadcast mast is open for the next ten minutes. Use it." },
		{
			at = 9,
			who = "patch",
			hero = "A Crane insider? Could be a trap. Your call.",
			villain = "A Crane insider handing us every screen in the city? Your call, boss.",
		},
	},
}
local SIGNAL_WARDEN = {
	kind = "boss",
	enemy = "NullSentinel", -- the Warden
	-- missions lane (nate 2026-11-20: "Warden in mission is way too tanky"): 8 -> 4.5, about 60-90 s solo at
	-- level 6 (Decisions.md)
	hpMult = 4.5,
	adds = { "SparkDrone", 3 },
	script = "warden", -- (EL 884)
	text = "Beat the tower's Warden",
	radio = {
		{
			who = "patch",
			hero = "The tower's Warden! Big, slow and angry. Hit it while it turns!",
			villain = "The tower's Warden. Big, slow, and guarding our payday. Smash it.",
		},
	},
}
local SIGNAL_ON_AIR = {
	kind = "scene",
	seconds = 15,
	focus = "mast",
	lines = {
		{
			at = 0.5,
			who = "patch",
			hero = "We're on every screen! Now we need a fake to unmask, live, where nobody can deny it.",
			villain = "Your feed is on every screen. Crane pays, or the city sees what you saw.",
		},
		{
			at = 6,
			who = "crane",
			text = "Brightharbor, criminals hijacked our towers tonight. Tomorrow, Bulwark speaks at the Hero Hall.",
		},
		-- choices pass (2026-11-23): the earlier pick remembered (DRAFT lines, nate to approve)
		{
			at = 10.5,
			who = "patch",
			side = "hero",
			when = { 3, 1 },
			text = "Your twin's core showed me this tower's signal path. Sparing it paid off.",
		},
		{
			at = 10.5,
			who = "patch",
			side = "hero",
			when = { 3, 2 },
			text = "Your twin's core is scrap, so no more copies of you. Its sparks still crackle on you, though.",
		},
		{
			at = 10.5,
			who = "patch",
			side = "villain",
			when = { 3, 1 },
			text = "Your little Echo Drone cracked the tower's door codes. Cute AND useful.",
		},
		{
			at = 10.5,
			who = "patch",
			side = "villain",
			when = { 3, 2 },
			text = "The buyer of your twin's core just paid up. Somewhere a rich man keeps your face in a box.",
		},
	},
}

local LIVE_EVENT = {
	kind = "scene",
	cast = "Bulwark", -- EL 898: who stands at the focus while it plays (StoryFx; the real one replaces it)
	seconds = 16.5,
	focus = "boss",
	lines = {
		{ at = 0.5, who = "crane", text = "Brightharbor! The hero who never falls: Bulwark!" },
		{
			at = 4.5,
			who = "bulwark",
			text = "Citizens. I am your shield. Every rogue Spark will be brought in.",
		},
		{ at = 8.5, who = "patch", text = "Cameras rolling. The whole city is watching. Crack that face!" },
		-- choices pass (2026-11-23): the earlier pick remembered (DRAFT lines, nate to approve)
		{
			at = 12,
			who = "patch",
			side = "hero",
			when = { 2, 1 },
			text = "The insider from the tower sent this producer our way. Trusting her paid off.",
		},
		{
			at = 12,
			who = "patch",
			side = "hero",
			when = { 2, 2 },
			text = "The insider won't answer my calls since you tested her. We're on our own tonight.",
		},
		{
			at = 12,
			who = "patch",
			side = "villain",
			when = { 2, 1 },
			text = "The feed you shared won us fans. Half this crowd is cheering for the Syndicate tonight.",
		},
		{
			at = 12,
			who = "patch",
			side = "villain",
			when = { 2, 2 },
			text = "Crane sent guards for the ransom crew and lost them. Now let's give him something worse.",
		},
	},
}
local LIVE_FAKE = {
	kind = "fake",
	enemy = "Bulwark",
	at = "boss",
	hpMult = 1.4, -- (EL 884: was 1; about 40 s+ solo at the mission level, BossCinema.soloSeconds)
	dmg = 0.7,
	script = "bulwark", -- (EL 884)
	news = "unmask", -- the crack goes out on every screen in the server (a news flash for everyone)
	text = "Crack Bulwark's face live on camera",
	villainText = "Crack Bulwark's face for the whole city",
	radio = {
		{
			who = "patch",
			hero = "Bulwark's on stage. Crack that face for the whole city to see!",
			villain = "Bulwark's on stage. Break it on live TV and the city will fear us.",
		},
	},
}
local LIVE_UNMASKED = {
	kind = "scene",
	cast = "Bulwark", -- EL 898: who stands at the focus while it plays (StoryFx; the real one replaces it)
	seconds = 8,
	focus = "fake",
	lines = {
		{ at = 0.3, who = "patch", text = "Every screen in the city just saw that! Bulwark is a ROBOT!" },
		{ at = 4.5, who = "bulwark", text = "Exposure detected. Battle form." },
	},
}
-- act1-choices: after the Live choice, Crane answers on air before the ending broadcast. His "the Vigil buries its
-- mistakes" is Act 1's TV hint at Lodestar's secret (lore, 2026-11-19); `when` lines read by the hero's own pick.
local LIVE_AFTER = {
	kind = "scene",
	seconds = 14,
	focus = "boss",
	lines = {
		{
			at = 0.5,
			who = "patch",
			side = "hero",
			when = { 6, 1 },
			text = "You took the mask off on live TV! Now the whole city sees a real person, not a robot.",
		},
		{
			at = 0.5,
			who = "patch",
			side = "hero",
			when = { 6, 2 },
			text = "Mask stays on. Smart. The city saw the robot fall, not your face.",
		},
		{
			at = 0.5,
			who = "patch",
			side = "villain",
			when = { 6, 1 },
			text = "You threatened Crane on live TV. In front of everyone. That was terrifying. Nice.",
		},
		{
			at = 0.5,
			who = "patch",
			side = "villain",
			when = { 6, 2 },
			text = "Footage sold. The buyer paid double, and now every channel in town will play it.",
		},
		{
			at = 5,
			who = "crane",
			text = "Brightharbor, don't be fooled by cheap tricks. Ask your heroes why the Vigil buries its mistakes.",
		},
		{
			at = 10,
			who = "patch",
			hero = "Buries its mistakes? What's he talking about, Old Star? ...Old Star?",
			villain = "Buries its mistakes? Ha. Sounds like a secret worth selling one day.",
		},
	},
}
local LIVE_BATTLE = {
	kind = "warframe",
	text = "Bring down Bulwark's battle form",
	villainText = "Wreck Bulwark's battle form",
	radio = {
		{
			who = "patch",
			hero = "Battle form! Hit the glowing spot on its back, and duck behind the pillars!",
			villain = "Battle form! Its back is the weak spot, and the pillars stop its laser.",
		},
	},
}

-- missions lane (2026-11-20, nate: "Too many missions just drop you straight into combat. No dialogue, no actual
-- mission or story"; "each mission needs to make sense for both sides"). DRAFT lines for nate to edit. New
-- non-combat goals: `talk` (walk up to someone, press the prompt: their lines play; `npc = "lodestar"` is
-- Lodestar in person, else a person from their speaker card), `find` (spots to search, film, hack or plant: a
-- prompt each, held for `seconds`, each with its own `clues` line) and `carry` (people to carry to a drop pad).
-- (polish pass 9: after the tunnel fight, by the door to the old security line; it came after the line, so the
-- lesson, the offer, the choice and the reply ran 62 s with nothing to do)
local SAFEHOUSE_LESSON = {
	kind = "talk",
	at = "lesson",
	who = "lodestar",
	npc = "lodestar",
	text = "Talk to Lodestar",
	lines = {
		{
			who = "lodestar",
			text = "Your Spark is a light only you carry. Crane's machines can copy it, but they can't make one.",
		},
		{
			who = "lodestar",
			hero = "That's why he hunts us. Every Spark he catches makes his fakes stronger.",
			villain = "That's why he hunts you too, crook or not. A Spark is a Spark to Crane.",
		},
		{
			who = "patch",
			hero = "And that's why we hide, and why we fight. The safehouse is past the old turrets!",
			villain = "So even crooks need a roof. It's past the old turrets. Don't steal the doorknob.",
		},
	},
}
-- After the choice, a look round the safehouse before you go: the torn photo (Act 1's hint at Lodestar's secret),
-- Patch's radio desk and the bunks
local SAFEHOUSE_TOUR = {
	kind = "find",
	list = "tour",
	points = 3,
	verb = "Look",
	text = "Look around your new safehouse",
	villainText = "Case the safehouse while nobody looks",
	clues = {
		{
			who = "patch",
			hero = "That photo's torn right down the middle. Old Star won't say who was in the other half.",
			villain = "A torn photo. Half of it's missing. Old Star guards it like treasure. Interesting.",
		},
		{
			who = "patch",
			hero = "My radio desk! I hear every robot in the city from here. Also three cooking shows.",
			villain = "My radio desk. Touch a dial and I tell Old Star you snore. I'll make it convincing.",
		},
		{
			who = "lodestar",
			hero = "Pick any bunk. You're one of us now. Rest. Crane won't.",
			villain = "That bunk is yours while you behave. The lock on my door is new, by the way.",
		},
	},
}

-- Framed: before the bridge's camera beat, each side gets the job from someone on the deck
local FRAMED_WITNESS = {
	kind = "talk",
	at = "witness",
	who = "driver",
	text = "Talk to the bus driver",
	lines = {
		{
			who = "driver",
			text = "A gold hero blasted the cables! Then pointed at us and yelled about a rogue Spark!",
		},
		{ who = "patch", text = "Gold hero, light bolts... that's Radiant. A famous hero. Something's off." },
		{ who = "driver", text = "There are still people stuck out there. Please, help them!" },
	},
}
local FRAMED_LOOKOUT = {
	kind = "talk",
	at = "lookout",
	who = "lookout",
	text = "Talk to the Syndicate lookout",
	lines = {
		{
			who = "lookout",
			text = "Armored trucks, stuck on the deck. The drivers ran when the cables went.",
		},
		{
			who = "lookout",
			text = "Chairman says the trucks are yours. Be quick, before the real cops come.",
		},
		{
			who = "patch",
			text = "Also, a famous hero is wrecking a bridge. Which is weird. Keep an eye on that.",
		},
	},
}
-- Framed: with Radiant's face cracked and the fake held still, the Vigil films it and the Syndicate pulls its core
local FRAMED_FILM = {
	kind = "find",
	at = "boss",
	points = 1,
	seconds = 3,
	verb = "Film",
	object = "Radiant",
	keepFake = true, -- the cracked fake stays still through this step and the camera beat after it
	text = "Film Radiant's metal face for proof",
	clues = {
		{ who = "patch", text = "Recording! Hold steady. The whole city is going to see this face." },
	},
}
local FRAMED_CORE = {
	kind = "find",
	at = "boss",
	points = 1,
	seconds = 3,
	verb = "Rip out",
	object = "Data core",
	keepFake = true,
	text = "Rip out Radiant's data core",
	clues = {
		{
			who = "patch",
			text = "Got it! That core is full of Crane secrets. Somebody will pay a LOT for it.",
		},
	},
}

-- The Copy: someone has already used your face today
local COPY_GROCER = {
	kind = "talk",
	at = "contact",
	who = "grocer",
	text = "Answer the rooftop alarm",
	lines = {
		{
			who = "grocer",
			text = "YOU! You smashed my shop an hour ago and flew off laughing! Same cape and all!",
		},
		{
			who = "patch",
			text = "That wasn't you. You were with me all morning. Someone is wearing your face.",
		},
		{ who = "grocer", text = "...Then who did I see? It went over those roofs. Go get it!" },
	},
}
local COPY_FENCE = {
	kind = "talk",
	at = "contact",
	who = "fence",
	text = "Meet the fence on the rooftop",
	lines = {
		{ who = "fence", text = "You again? You sold me this same haul an hour ago. Same face, same cape." },
		{ who = "patch", text = "You didn't. Someone is selling as you. Bad for business. Bad for you." },
		{ who = "fence", text = "Your double went over those roofs. Bring me the real goods next time." },
	},
}
local COPY_TRAIL = {
	kind = "find",
	list = "trail",
	points = 3,
	verb = "Search",
	text = "Follow the trail across the roofs",
	villainText = "Follow the stolen goods across the roofs",
	waves = { { "SparkDrone", 2 } },
	waveGap = 18,
	clues = {
		{
			who = "patch",
			hero = "Scorch marks. Your Spark's colour, only colder. Like a copy of a copy.",
			villain = "Dropped jewels. It doesn't even keep the loot. That's just rude.",
		},
		{
			who = "patch",
			hero = "A smashed cash box, left behind. It isn't stealing. It's making you LOOK bad.",
			villain = "It's not robbing anyone. It's wrecking your name. Who does that?",
		},
		{
			who = "patch",
			text = "Fresh footprints. Your size. It's close. Really close.",
		},
	},
}

-- The Signal: Crane's tower scanners go dark before the climb
local SIGNAL_SCANNERS = {
	kind = "find",
	list = "beacons",
	points = 3,
	seconds = 1.5,
	verb = "Disable",
	villainText = "Plant jammers on the tower's scanners",
	text = "Knock out the tower's scanner beacons",
	waves = { { "SparkDrone", 2 }, { "BurglarBot", 2 } },
	waveGap = 16,
	clues = {
		{
			who = "patch",
			hero = "One down! The tower can't see your Spark on that side now.",
			villain = "One jammer in. That scanner sees nothing but static.",
		},
		{ who = "patch", text = "Two down. The guards are getting jumpy." },
		{
			who = "patch",
			hero = "All dark! Crane's tower is blind. Climb!",
			villain = "All jammed! Crane's tower is blind. Climb, boss.",
		},
	},
}
-- The Signal, after the Warden: the Vigil sends the bridge footage out, the Syndicate starts its ransom broadcast
local SIGNAL_UPLOAD = {
	kind = "find",
	at = "mast",
	points = 1,
	seconds = 4,
	verb = "Upload",
	object = "Mast console",
	text = "Upload the bridge footage at the mast",
	clues = {
		{ who = "patch", text = "Uploading... uploading... it's going out on every screen in Brightharbor!" },
	},
}
local SIGNAL_RANSOM = {
	kind = "find",
	at = "relay",
	points = 1,
	seconds = 4,
	verb = "Broadcast",
	object = "Relay console",
	text = "Start the ransom broadcast at the relay",
	clues = {
		{ who = "patch", text = "You're live. Crane pays, or the whole city sees what he's hiding. Smile!" },
	},
}

-- Live: someone backstage lets each side in
local LIVE_PRODUCER = {
	kind = "talk",
	at = "backstage",
	who = "producer",
	text = "Meet the producer backstage",
	lines = {
		{
			who = "producer",
			text = "You're Patch's friend? Good. I run tonight's show, and I've seen Bulwark's bolts.",
		},
		{
			who = "producer",
			text = "Get my cameras on their marks. When Bulwark slips, I go live to every screen.",
		},
		{ who = "patch", text = "See? Not everyone at Crane's parties loves Crane." },
	},
}
local LIVE_STAGEHAND = {
	kind = "talk",
	at = "stagehand",
	who = "stagehand",
	text = "Meet the stagehand the Chairman paid",
	lines = {
		{ who = "stagehand", text = "The stage screens are yours. The Chairman paid. Never say my name." },
		{
			who = "stagehand",
			text = "Hijack them before Bulwark talks, and the whole city watches YOUR show.",
		},
		{
			who = "chairman",
			text = "Crack Crane's golden boy on live TV, and Brightharbor learns to fear us.",
		},
	},
}

-- Act 2, The Past (nate's lore, approved 2026-11-19; nate 2026-11-20: build missions 1-2 first, he plays them
-- before the other four). DRAFT lines for nate to edit.
-- Most Wanted: the registration law is in force and Crane's hunter squads sweep the city. The hideout moves.
local WANTED_OPEN = {
	kind = "scene",
	seconds = 20,
	focus = "spawn",
	lines = {
		{
			at = 0.5,
			who = "crane",
			text = "Registration is the law now. Every Spark registers, or is brought in.",
		},
		{
			at = 5.5,
			who = "crane",
			text = "And to the rookie who attacked Bulwark: every hunter in the city knows your face.",
		},
		{
			at = 11,
			who = "patch",
			hero = "Hunter squads on every street. Old Star says the safehouse is blown. We're moving everyone.",
			villain = "Hunter squads on every street. The Chairman has a job for you. A big one.",
		},
		-- choices pass (2026-11-23): the earlier pick remembered (DRAFT lines, nate to approve)
		{
			at = 15.5,
			who = "patch",
			side = "hero",
			when = { 6, 1 },
			text = "Since you showed your face on TV, strangers keep thanking me for you. The hunters noticed too.",
		},
		{
			at = 15.5,
			who = "patch",
			side = "hero",
			when = { 6, 2 },
			text = "Your mask kept you off the hunters' list. They're hunting a costume, not a person.",
		},
		{
			at = 15.5,
			who = "patch",
			side = "villain",
			when = { 6, 1 },
			text = "Since you threatened Crane on air, the Syndicate's new recruits ask for you by name.",
		},
		{
			at = 15.5,
			who = "patch",
			side = "villain",
			when = { 6, 2 },
			text = "The footage money's spent. The Chairman wants to know where his share went.",
		},
	},
}
local WANTED_FAMILY = {
	kind = "talk",
	at = "family",
	who = "parent",
	text = "Talk to the Spark family in the alley",
	lines = {
		{ who = "parent", text = "They took our neighbour this morning. A scanner van, then hunters. Gone." },
		{ who = "parent", text = "My kids both have the Spark. Please. Get us somewhere safe." },
		{
			who = "patch",
			text = "The new safehouse is across town. Get them to the truck. I'll keep the line open.",
		},
	},
}
local WANTED_TIPOFF = {
	kind = "talk",
	at = "lookout",
	who = "lookout",
	text = "Meet the lookout at the corner",
	lines = {
		{ who = "lookout", text = "A prison van full of registered Sparks rolls through here in a minute." },
		{ who = "lookout", text = "Chairman wants it opened. Every Spark in it owes us after tonight." },
		{
			who = "chairman",
			text = "Crane collects Sparks. So do we. The difference is, ours say thank you.",
		},
	},
}
local WANTED_HUNTER = {
	kind = "boss",
	enemy = "Captain", -- the hunter squad's captain
	hpMult = 6.5, -- (EL 884: was 4; about 40 s+ solo at the mission level, BossCinema.soloSeconds)
	script = "hunter", -- (EL 884)
	adds = { "Interceptor", 2 },
	text = "Beat the hunter captain",
	villainText = "Smash the hunter captain",
	radio = {
		{
			who = "patch",
			hero = "Hunter captain! It has the families' scan on file. Break it before it calls more!",
			villain = "Hunter captain! It scanned your Sparks. Break it before it reports in!",
		},
	},
}
local WANTED_AFTER = {
	kind = "scene",
	seconds = 14,
	focus = "spawn",
	lines = {
		{
			at = 0.5,
			who = "patch",
			side = "hero",
			when = { 7, 1 },
			text = "Through the tunnels, slow and quiet. Every family made it. Old Star's waiting at the new safehouse.",
		},
		{
			at = 0.5,
			who = "patch",
			side = "hero",
			when = { 7, 2 },
			text = "Over the roofs, fast and loud. Everyone made it. Barely. My heart is still on that last roof.",
		},
		{
			at = 0.5,
			who = "chairman",
			side = "villain",
			when = { 7, 1 },
			text = "New Sparks in the Syndicate. Feed them, train them, and keep them away from Crane.",
		},
		{
			at = 0.5,
			who = "chairman",
			side = "villain",
			when = { 7, 2 },
			text = "Let go, owing you a favour. Generous. Make sure they remember whose favour it is.",
		},
		{
			at = 6,
			who = "lodestar",
			hero = "We're safe here, for now. Crane's hunting harder than I've ever seen. Like it's personal.",
			villain = "You freed Sparks tonight. Crook or not, thank you. Crane's hunting like it's personal.",
		},
		{
			at = 10.5,
			who = "patch",
			text = "Personal? Funny. I found something on those hunters' parts. Serial numbers.",
		},
	},
}

-- The Line: Patch traces fake parts to a Crane plant at the Docks: the copier line where the fakes are built
local LINE_OPEN = {
	kind = "scene",
	seconds = 17.5,
	focus = "screen",
	lines = {
		{
			at = 0.5,
			who = "patch",
			text = "Every fake part has a serial number. Every number leads here. A Crane plant.",
		},
		{
			at = 5,
			who = "patch",
			hero = "Inside is the line where the fakes get built. Film it, and nobody can say they aren't Crane's.",
			villain = "Inside is the line where the fakes get built. Its copier core is worth more than the plant.",
		},
		{
			at = 9.5,
			who = "patch",
			text = "Alarm boxes on the walls. Cut those first, or the whole place locks down.",
		},
		-- choices pass (2026-11-23): the earlier pick remembered (DRAFT lines, nate to approve)
		{
			at = 13,
			who = "patch",
			side = "hero",
			when = { 7, 1 },
			text = "A mum from the tunnel families used to work here. She drew us a map. Slow and safe paid off.",
		},
		{
			at = 13,
			who = "patch",
			side = "hero",
			when = { 7, 2 },
			text = "Your roof run put Crane's turrets on alert. They doubled the guards here. Keep your head down.",
		},
		{
			at = 13,
			who = "patch",
			side = "villain",
			when = { 7, 1 },
			text = "Your three new recruits are on watch outside. They owe the Syndicate. They'll warn us.",
		},
		{
			at = 13,
			who = "patch",
			side = "villain",
			when = { 7, 2 },
			text = "One of the Sparks you let go works here now. She owes you. She left the side door open.",
		},
	},
}
local LINE_ALARMS = {
	kind = "find",
	list = "alarms",
	points = 3,
	seconds = 1.5,
	verb = "Cut",
	object = "Alarm box",
	text = "Cut the plant's alarm boxes",
	villainText = "Cut the alarms before you rob the place",
	quiet = "alarms", -- stealth (2026-11-21): the optional quiet route, Config.Stealth.quiet.routes
	waves = { { "SparkDrone", 2 }, { "SneakBot", 2 } },
	waveGap = 16,
	clues = {
		{ who = "patch", text = "One alarm down. The security bots are sniffing around. Quick." },
		{ who = "patch", text = "Two down. One more and the plant is deaf." },
		{ who = "patch", text = "That's all of them! Nobody's calling for help now. Not even Crane." },
	},
}
local LINE_FILM = {
	kind = "find",
	list = "film",
	points = 3,
	seconds = 2.5,
	verb = "Film",
	object = "Copier line",
	text = "Film the copier line",
	waves = { { "BurglarBot", 2 }, { "Sniper", 1 } },
	waveGap = 18,
	clues = {
		{ who = "patch", text = "Faces in jars. Real heroes' faces, copied. That's Radiant's mould. Gross." },
		{
			who = "patch",
			text = "The power cells. Each one is labelled with a stolen Spark. This is the proof.",
		},
		{
			who = "patch",
			text = "Crane's logo on every crate. Got it all. Nobody can call this a trick now.",
		},
	},
}
local LINE_CASING = {
	kind = "break",
	at = "core",
	points = 1,
	hits = 24,
	guards = { "ShieldBearer", 2 },
	text = "Crack the copier core's casing",
	radio = {
		{
			who = "patch",
			text = "That glowing box is the copier core. Crack the casing. Carefully. It's worth millions.",
		},
	},
}
local LINE_SKYLANCE = {
	kind = "fake",
	enemy = "Skylance",
	at = "boss",
	hpMult = 2.7, -- (EL 884: was 0.9; about 40 s+ solo at the mission level, BossCinema.soloSeconds)
	dmg = 0.7,
	script = "skylance", -- (EL 884)
	text = "Stop the half-built Skylance",
	villainText = "Wreck the half-built Skylance",
	radio = {
		{
			who = "patch",
			hero = "That's Skylance! The one who chased you at the Ceremony! They're rebuilding it! Stop it!",
			villain = "Skylance, half-built and angry. Wreck it before it wakes up properly!",
		},
		{
			who = "patch",
			side = "hero",
			when = { 3, 1 },
			text = "Your twin's core taught me how these fakes move. Watch its lance hand. It always leads!",
		},
		{
			who = "patch",
			side = "hero",
			when = { 3, 2 },
			text = "You smashed your twin's core, so Crane can't copy you. He's stuck rebuilding old fakes!",
		},
		{
			who = "patch",
			side = "villain",
			when = { 3, 1 },
			text = "Your Echo Drone is buzzing at Skylance. It knows a fake when it sees one!",
		},
		{
			who = "patch",
			side = "villain",
			when = { 3, 2 },
			text = "The buyer with your twin in a box wants Skylance too. Crack it, don't flatten it!",
		},
	},
}
local LINE_SEND = {
	kind = "find",
	at = "screen",
	points = 1,
	seconds = 3,
	verb = "Send",
	object = "Footage",
	text = "Send the footage to Patch",
	clues = {
		{
			who = "patch",
			text = "Got it! The whole copier line, on file. Crane can't wriggle out of this one.",
		},
	},
}
local LINE_CORE = {
	kind = "find",
	at = "core",
	points = 1,
	seconds = 4,
	verb = "Pull out",
	object = "Copier core",
	text = "Pull out the copier core",
	clues = { { who = "patch", text = "You've got the core! It's humming. That's... probably fine. Run!" } },
}
local LINE_SCREEN = {
	kind = "scene",
	seconds = 14,
	focus = "screen",
	lines = {
		{
			at = 0.5,
			who = "crane",
			text = "You found my little factory. Clever. Your mentor taught you well.",
		},
		{ at = 5, who = "crane", text = "Then ask your mentor what happened to my sister." },
		{
			at = 9.5,
			who = "patch",
			hero = "...His sister? Old Star never said anything about a sister. Old Star?",
			villain = "His sister? Now that's a secret worth more than the core. Old Star knows something.",
		},
	},
}
local LINE_AFTER = {
	kind = "scene",
	seconds = 10,
	focus = "screen",
	lines = {
		{
			at = 0.5,
			who = "patch",
			side = "hero",
			when = { 8, 1 },
			text = "The line is scrap. No new fakes from this plant. Crane is going to be furious.",
		},
		{
			at = 0.5,
			who = "patch",
			side = "hero",
			when = { 8, 2 },
			text = "The line keeps running, and every fake it builds now carries my tracker. Sneaky. I love it.",
		},
		{
			at = 0.5,
			who = "chairman",
			side = "villain",
			when = { 8, 1 },
			text = "The copier core. Good. With this, the Syndicate builds its own faces now.",
		},
		{
			at = 0.5,
			who = "patch",
			side = "villain",
			when = { 8, 2 },
			text = "Sold to the highest bidder. The Chairman will hear about it. Hope it was worth it.",
		},
		{
			at = 5.5,
			who = "lodestar",
			text = "...Come back to the safehouse. There's something I should have told you.",
		},
	},
}
-- Act 2 missions 3 to 6 (nate's lore "Act 2 draft, The Past", missions 3-6; Everything Left 303 and 307, 2026-11-22).
-- The twist: Crane's little sister Juniper ("June") died when her Spark overloaded while Lodestar trained her. June's
-- flashback pages are the lore doc's approved panels (2026-11-19, word for word in Config.Cinema.comic.pages juneOne
-- and juneTwo); the Old Grounds' hologram replay is the accident itself (the doc: "players see it as the hologram
-- replay"). Lodestar's sacrifice is set up for Act 3 (his lines in Confession and Stolen Light), never played here.
-- Every line below is DRAFT (Claude's words, nate to approve); the choices are the doc's draft rows 2-3 to 2-6.

-- The Archive: Crane's private archive under his Uptown offices (a sealed vault, so it keeps a pocket)
local ARCHIVE_OPEN = {
	kind = "scene",
	seconds = 19.5,
	focus = "vault",
	lines = {
		{
			at = 0.5,
			who = "patch",
			text = "Crane's private archive, three floors under his Uptown offices. If he had a sister, she's in here.",
		},
		{
			at = 5.5,
			who = "patch",
			hero = "I can crack her file, but I need a relay in the reading room and time. Get me in there.",
			villain = "The Chairman wants every page Crane keeps on that sister. Leverage, he says. Get in.",
		},
		{
			at = 10.5,
			who = "crane",
			text = "Visitors in my archive? These are private memories. Leave them alone.",
		},
		-- choices pass (2026-11-23): the earlier pick remembered (DRAFT lines, nate to approve)
		{
			at = 15,
			who = "patch",
			side = "hero",
			when = { 8, 1 },
			text = "Since you blew the copier line, Crane's down to old fakes. He's guarding this place with scrap bots.",
		},
		{
			at = 15,
			who = "patch",
			side = "hero",
			when = { 8, 2 },
			text = "My trackers in the fakes say three are guarding this archive. I know exactly where they stand.",
		},
		{
			at = 15,
			who = "chairman",
			side = "villain",
			when = { 8, 1 },
			text = "The copier core is in my workshop. Our first faces roll off it next week. Thanks to you.",
		},
		{
			at = 15,
			who = "chairman",
			side = "villain",
			when = { 8, 2 },
			text = "You sold my copier core without asking. Remember that I remember.",
		},
	},
}
local ARCHIVE_PAGE_ONE = {
	kind = "scene",
	seconds = 17,
	focus = "console",
	comic = "juneOne", -- June's flashback, pages 1 to 3 (Config.Cinema.comic.pages)
	lines = {
		{
			at = 0.5,
			who = "patch",
			text = "Opening it. There are drawings in here. Like a comic somebody made for her.",
		},
		{ at = 11, who = "crane", text = "...Put that down. That was hers." },
	},
}
local ARCHIVE_KEEPER = {
	kind = "boss",
	enemy = "NullSentinel", -- the archive's Keeper: a Warden with the keeper script on top
	hpMult = 3.5,
	adds = { "SparkDrone", 2 },
	script = "keeper", -- telegraphs and openings (Config.Story.bossScripts, Shared.FakeBoss)
	text = "Beat the archive's Keeper",
	villainText = "Scrap the archive's Keeper",
	radio = {
		{
			who = "patch",
			hero = "The archive's Keeper woke up! When it rushes and sticks in the shelves, that's your opening!",
			villain = "The Keeper wants your copies back. When it rushes and gets stuck, smash it!",
		},
	},
	-- what the boss's voice says at each phase break (MissionTalk "shout")
	shouts = {
		[2] = { who = "crane", text = "Those are my memories. You don't get to read them." },
		[3] = { who = "crane", text = "Keeper! Burn every page if you have to!" },
	},
}
local ARCHIVE_PAGE_TWO = {
	kind = "scene",
	seconds = 17,
	focus = "console",
	comic = "juneTwo", -- pages 4 to 6
	lines = {
		{ at = 0.5, who = "patch", text = "The rest of it. Her letters home. Then... a funeral." },
		{
			at = 11,
			who = "patch",
			hero = "'An accident in the field.' That's all the Vigil ever said. And Old Star signed it.",
			villain = "'An accident in the field.' Signed by the Vigil. Signed by Lodestar himself.",
		},
	},
}
local ARCHIVE_AFTER = {
	kind = "scene",
	seconds = 13,
	focus = "console",
	lines = {
		{
			at = 0.5,
			who = "patch",
			side = "hero",
			when = { 9, 1 },
			text = "Sending it to Old Star now. ...He went quiet. Then he said: 'The Old Grounds. Tonight.'",
		},
		{
			at = 0.5,
			who = "patch",
			side = "hero",
			when = { 9, 2 },
			text = "Okay. We keep it to ourselves, for now. But one place keeps coming up in it: the Old Grounds.",
		},
		{
			at = 0.5,
			who = "chairman",
			side = "villain",
			when = { 9, 1 },
			text = "June Crane's file. The one soft spot Crane has, in my hand. Well done.",
		},
		{
			at = 0.5,
			who = "patch",
			side = "villain",
			when = { 9, 2 },
			text = "One copy for the Chairman, one under your mattress. Dangerous. Smart, but dangerous.",
		},
		{
			at = 6.5,
			who = "crane",
			text = "You've read about my sister. Now go and see where she died. The Old Grounds remember.",
		},
	},
}

-- The Old Grounds: the Vigil's abandoned training grounds, where it happened (a ruined yard far out of town: a
-- pocket). Crane's machines replay the lesson as a hologram while the party fights through the ruins.
local GROUNDS_OPEN = {
	kind = "scene",
	seconds = 19.5,
	focus = "gate",
	lines = {
		{
			at = 0.5,
			who = "patch",
			text = "The Vigil's old training grounds. Closed for years. Crane's robots got here first.",
		},
		{
			at = 5.5,
			who = "patch",
			hero = "His machines are playing something back. Holograms. Of that day, I think.",
			villain = "Crane's machines are playing old footage. Footage the Chairman would pay a lot for.",
		},
		{
			at = 10.5,
			who = "crane",
			text = "Welcome to the Old Grounds. Watch closely. This is where the Vigil made me.",
		},
		-- choices pass (2026-11-23): the earlier pick remembered (DRAFT lines, nate to approve)
		{
			at = 15,
			who = "patch",
			side = "hero",
			when = { 9, 1 },
			text = "Old Star read June's file because you shared it. He hasn't slept since. Let's get him answers.",
		},
		{
			at = 15,
			who = "patch",
			side = "hero",
			when = { 9, 2 },
			text = "Old Star still doesn't know we have June's file. Let's be sure first. Like you said.",
		},
		{
			at = 15,
			who = "chairman",
			side = "villain",
			when = { 9, 1 },
			text = "Crane's sister's file is on my desk. Leverage. Now let's see what the Old Grounds add to it.",
		},
		{
			at = 15,
			who = "chairman",
			side = "villain",
			when = { 9, 2 },
			text = "A little bird says you kept a copy of that file. Keep it safe. I'd hate for it to go missing.",
		},
	},
}
local GROUNDS_GATE = {
	kind = "defeat",
	squads = { { "BurglarBot", 2 }, { "Grappler", 1 }, { "SparkDrone", 2 } },
	at = "gate",
	text = "Fight through the ruined gate",
	villainText = "Smash Crane's robots at the gate",
	radio = {
		{
			who = "patch",
			hero = "Robots at the gate! Clear them out and we can get in.",
			villain = "Crane's robots at the gate. Make some noise. Nobody's here to hear it.",
		},
		{
			who = "patch",
			side = "hero",
			when = { 7, 1 },
			text = "The tunnel family showed me a way round the side. Clear the gate and we're in!",
		},
		{
			who = "patch",
			side = "hero",
			when = { 7, 2 },
			text = "The hunters still talk about your roof run. They put extra bots on this gate for you!",
		},
		{
			who = "chairman",
			side = "villain",
			when = { 7, 1 },
			text = "Your recruits from the prison van are holding the road behind you. Take the gate.",
		},
		{
			who = "chairman",
			side = "villain",
			when = { 7, 2 },
			text = "A Spark who owes you told us about this gate. Debts are such useful things.",
		},
	},
}
local GROUNDS_DRONE = {
	kind = "chase",
	enemy = "SparkDrone",
	hops = 6,
	speed = 22,
	text = "Catch the drone with the recording's end",
	villainText = "Catch the drone before it beams to Crane",
	radio = {
		{
			who = "patch",
			hero = "That drone has the end of the recording! Don't let it get away!",
			villain = "That drone's sending everything back to Crane. Knock it out of the sky!",
		},
	},
}
-- the hologram replay of the overload (Fx.StoryFx draws it at `holo`: young Lodestar and June in blue light, her
-- Spark swelling to a white flash; a cartoon burst of light, nobody hurt on screen). The recording's own lines.
local GROUNDS_REPLAY = {
	kind = "scene",
	seconds = 19,
	focus = "ring",
	holo = "ring",
	lines = {
		{
			at = 0.5,
			who = "lodestar",
			text = "(recording) Again, June. Harder. The city needs heroes who never stop.",
		},
		{
			at = 4.5,
			who = "june",
			text = "(recording) Star, it's too much today. Something's wrong. It's too bright!",
		},
		{
			at = 8.5,
			who = "lodestar",
			text = "(recording) Push through it! You're the strongest I've ever trained!",
		},
		{ at = 12, who = "june", text = "(recording) STAR!" },
		{
			at = 15,
			who = "patch",
			hero = "...Her Spark overloaded. And he was the one pushing her.",
			villain = "Her Spark overloaded, and Lodestar pushed her into it. Now THAT is a secret.",
		},
	},
}
local GROUNDS_DRILL = {
	kind = "boss",
	enemy = "BruteBot", -- the grounds' old training robot, rewired by Crane
	hpMult = 5.5, -- (EL 884: was 4; about 40 s+ solo at the mission level, BossCinema.soloSeconds)
	adds = { "Interceptor", 2 },
	script = "drill",
	text = "Beat Crane's rewired training robot",
	villainText = "Scrap the old training robot",
	radio = {
		{
			who = "patch",
			hero = "The grounds' old drill robot! Its fist quake runs down a line. Sidestep it, then hit it while it's stuck!",
			villain = "Big old training robot, rewired by Crane. Dodge the quake line, then wreck it while its fist is stuck!",
		},
	},
	shouts = {
		[2] = { who = "crane", text = "Again. Harder. Isn't that how the Vigil trains?" },
		[3] = { who = "crane", text = "Don't stop now. Heroes never stop, remember?" },
	},
}
local GROUNDS_AFTER = {
	kind = "scene",
	seconds = 15,
	focus = "ring",
	lodestar = "lodestar",
	lines = {
		{
			at = 0.5,
			who = "patch",
			side = "hero",
			when = { 10, 1 },
			text = "Got the whole record. Proof of what really happened. ...I wish I didn't have it.",
		},
		{
			at = 0.5,
			who = "patch",
			side = "hero",
			when = { 10, 2 },
			text = "It's dark. The robots stopped. The record's gone, but we saw it. We can't unsee it.",
		},
		{
			at = 0.5,
			who = "chairman",
			side = "villain",
			when = { 10, 1 },
			text = "Old Vigil Spark tech, in Syndicate hands. Today is a good day.",
		},
		{
			at = 0.5,
			who = "chairman",
			side = "villain",
			when = { 10, 2 },
			text = "Wrecked. Crane gets nothing. Neither do we. Tidy, I suppose.",
		},
		{
			at = 5.5,
			who = "lodestar",
			hero = "You saw it. All of it. Come to the park tomorrow night, by the old stone. I owe you the truth.",
			villain = "So you saw. Then you know what I am. The park, tomorrow night. Even you deserve the truth.",
		},
		{ at = 11.5, who = "patch", text = "Old Star? ...He's gone. He just walked off into the dark." },
	},
}

-- Confession: Lodestar admits everything at the old stone in Brightwood Park (on the map: the Great Lawn)
local CONFESS_OPEN = {
	kind = "scene",
	seconds = 15,
	focus = "memorial",
	lodestar = "memorial",
	lines = {
		{
			at = 0.5,
			who = "patch",
			hero = "Brightwood Park, by the old stone. Old Star's already here. He hasn't moved in an hour.",
			villain = "Brightwood Park. The old hero asked for you. Alone. I'm listening in anyway.",
		},
		{
			at = 6,
			who = "lodestar",
			text = "Thank you for coming. What I have to say is long overdue.",
		},
		-- choices pass (2026-11-23): the earlier pick remembered (DRAFT lines, nate to approve)
		{
			at = 10.5,
			who = "lodestar",
			side = "hero",
			when = { 10, 1 },
			text = "Patch showed me the record you saved. I watched all of it. I owe you the rest of the story.",
		},
		{
			at = 10.5,
			who = "lodestar",
			side = "hero",
			when = { 10, 2 },
			text = "You shut the replay down. Thank you. I couldn't have watched it again.",
		},
		{
			at = 10.5,
			who = "lodestar",
			side = "villain",
			when = { 10, 1 },
			text = "Your Syndicate has the old Vigil tech now. Be careful with it. It's what she trained with.",
		},
		{
			at = 10.5,
			who = "lodestar",
			side = "villain",
			when = { 10, 2 },
			text = "You wrecked the old tech so Crane can't use it. That was kinder than you know.",
		},
	},
}
local CONFESS_TALK = {
	kind = "talk",
	at = "memorial",
	who = "lodestar",
	npc = "lodestar",
	text = "Hear Lodestar out",
	villainText = "Hear the old hero's confession",
	lines = {
		{
			who = "lodestar",
			text = "June Crane was my student. The brightest Spark I ever trained. And the kindest.",
		},
		{
			who = "lodestar",
			text = "I pushed her. Every day, harder. I thought pressure was how you made a hero.",
		},
		{
			who = "lodestar",
			text = "Her Spark grew past what she could hold. I saw it happening. I told her to keep going.",
		},
	},
}
local CONFESS_TRUTH = {
	kind = "scene",
	seconds = 16,
	focus = "memorial",
	lodestar = "memorial",
	lines = {
		{
			at = 0.5,
			who = "lodestar",
			text = "It wasn't an accident in the field. It was me. I took Silas Crane's sister from him.",
		},
		{
			at = 6,
			who = "lodestar",
			text = "The Vigil buried it to save its name, and I let them. Every machine he builds starts with me.",
		},
		{
			at = 11.5,
			who = "patch",
			hero = "...Old Star. Why didn't you ever tell us?",
			villain = "Crane's whole war is grief. And the old hero just handed you the reason.",
		},
	},
}
local CONFESS_DRONE = {
	kind = "chase",
	enemy = "Interceptor",
	hops = 6,
	speed = 22,
	text = "Catch the drone with the confession",
	villainText = "Catch the drone before Crane gets it",
	radio = {
		{
			who = "patch",
			hero = "A hunter drone recorded everything Old Star said! Stop it before it reaches Crane!",
			villain = "That drone recorded the confession. Your leverage is flying away. Catch it!",
		},
	},
}
-- the setup for Act 3 (lore "More decisions": Lodestar gives up his own Spark in The Core): his promise only
local CONFESS_AFTER = {
	kind = "scene",
	seconds = 16,
	focus = "memorial",
	lodestar = "memorial",
	lines = {
		{
			at = 0.5,
			who = "lodestar",
			side = "hero",
			when = { 11, 1 },
			text = "You're staying? ...Then I'll spend whatever I have left making this right.",
		},
		{
			at = 0.5,
			who = "lodestar",
			side = "hero",
			when = { 11, 2 },
			text = "I understand. Take the time you need. The Vigil's door stays open, even if mine shouldn't.",
		},
		{
			at = 0.5,
			who = "chairman",
			side = "villain",
			when = { 11, 1 },
			text = "We keep it quiet. A secret like that is worth more every day nobody hears it.",
		},
		{
			at = 0.5,
			who = "patch",
			side = "villain",
			when = { 11, 2 },
			text = "You leaked it to the news? ...It's on every channel. Crane didn't even have to lift a finger.",
		},
		{
			at = 6,
			who = "lodestar",
			hero = "If it ever comes to it, I have one thing left to give him. My own Spark. Remember that.",
			villain = "When Crane comes for me, I'll pay him what I owe. All of it. My Spark too, if it takes that.",
		},
		{ at = 11.5, who = "patch", text = "...Old Star, don't talk like that. Please." },
	},
}

-- Stolen Light (the act's end): Crane tells the whole city on every screen from Crane's Hero Hall plaza, where the
-- Ceremony was; the crowd turns on the Vigil. Cliffhanger: Crane walks out of a lab glowing with his first stolen
-- Spark (a comic page, Config.Cinema.comic.pages.stolenLight), then the Act 2 ending broadcast.
local LIGHT_OPEN = {
	kind = "scene",
	seconds = 20,
	focus = "screen",
	lines = {
		{
			at = 0.5,
			who = "crane",
			text = "Brightharbor. Tonight you deserve the truth about the heroes you cheer for.",
		},
		{
			at = 5,
			who = "crane",
			text = "Years ago the Vigil trained my little sister, June. Their best hero pushed her until her Spark gave out.",
		},
		{
			at = 10.5,
			who = "crane",
			text = "They called it an accident. They lied to you. And Lodestar still leads them.",
		},
		{
			at = 14.5,
			who = "patch",
			hero = "He's telling the whole city. The crowd's turning on us. On Old Star.",
			villain = "The whole city just turned on the Vigil. Sweet, sweet chaos. Time to work.",
		},
		-- choices pass (2026-11-23): the earlier pick remembered (DRAFT lines, nate to approve)
		{
			at = 17,
			who = "patch",
			side = "hero",
			when = { 11, 1 },
			text = "You stood by Old Star, so he's here. On the roof, right behind you. He won't hide from this.",
		},
		{
			at = 17,
			who = "patch",
			side = "hero",
			when = { 11, 2 },
			text = "You stepped away, so Old Star came alone. He's on the roof. He looks so tired.",
		},
		{
			at = 17,
			who = "patch",
			side = "villain",
			when = { 11, 1 },
			text = "We kept the secret, and Crane told everyone anyway. All that leverage, gone in one broadcast.",
		},
		{
			at = 17,
			who = "patch",
			side = "villain",
			when = { 11, 2 },
			text = "Your leak beat Crane to it. Now he has to tell it his way. He's furious. Everyone's listening.",
		},
	},
}
local LIGHT_RIOT = {
	kind = "boss",
	enemy = "Captain", -- Crane's riot captain, with the riot script on top
	hpMult = 7.5, -- (EL 884: was 4.5; about 40 s+ solo at the mission level, BossCinema.soloSeconds)
	adds = { "ShieldBearer", 2 },
	script = "riot",
	text = "Beat Crane's riot captain",
	villainText = "Smash Crane's riot captain",
	radio = {
		{
			who = "patch",
			hero = "Riot captain! When it shield-rushes and wedges in the floor, that's your opening. Hit it hard!",
			villain = "Riot captain, loud and proud. Dodge the shield rush, then smash it while it's wedged!",
		},
	},
	shouts = {
		[2] = { who = "crane", text = "Look at them, Brightharbor. Your heroes, brawling in the street." },
		[3] = { who = "crane", text = "Enough. I don't need the screens anymore." },
	},
}
local LIGHT_AFTER = {
	kind = "scene",
	seconds = 15,
	focus = "screen",
	lodestar = "backstage",
	lines = {
		{
			at = 0.5,
			who = "patch",
			side = "hero",
			when = { 12, 1 },
			text = "The drone was empty! A decoy. Crane was never in it. So where IS he?",
		},
		{
			at = 0.5,
			who = "patch",
			side = "hero",
			when = { 12, 2 },
			text = "The crowd's safe. A few of them even said thank you. Quietly. ...Where did Crane go?",
		},
		{
			at = 0.5,
			who = "chairman",
			side = "villain",
			when = { 12, 1 },
			text = "Lab plans and an address. Crane's been building something for himself. Find out what.",
		},
		{
			at = 0.5,
			who = "chairman",
			side = "villain",
			when = { 12, 2 },
			text = "Our member walks free. Loyalty, on a night like this. The Syndicate remembers.",
		},
		{
			at = 6,
			who = "lodestar",
			hero = "Let them boo me. They're right to. But when Crane comes, I'll be the one standing in front.",
			villain = "The city wants my head. Fair. But when Crane comes for real, stay behind me. Not beside.",
		},
		{
			at = 11,
			who = "patch",
			text = "Wait. Something's lighting up on the edge of town. That's a Crane lab. Look!",
		},
	},
}
local LIGHT_CLIFF = {
	kind = "scene",
	seconds = 15,
	focus = "screen",
	comic = "stolenLight", -- the cliffhanger page
	lines = {
		{
			at = 0.5,
			who = "crane",
			text = "Ten years I studied what took her from me. Tonight I finally understand it.",
		},
		{ at = 8.5, who = "crane", text = "No more Sparks? No. One more. Mine." },
	},
}

-- Act 3, "Become One" (nate's lore "Act 3 draft, Become One", approved 2026-11-19; Everything Left 304, 254, 255, 308,
-- 309, 310, 2026-11-22). Sparks vanish into Crane's Spark Vault; the Vigil and the Syndicate meet in a truce and the
-- Chairman's mask comes off (Duchess Vanta, the Syndicate's own reveal); Crane switches on every fake in the city;
-- Radiant, Bulwark and Skylance come back upgraded as Hero Hall's gatekeepers; Lodestar gives his own Spark to break
-- Crane's shield at the core (he is gone from the HQ after); Crane fights in a body of stolen powers (stolen light, the
-- Spark cells, the overload) and each side gets its own ending (Vigil: arrested, human again; Syndicate: locked in his
-- own Spark Vault, his tower taken), both closing on one stolen Spark still glowing. Every line below is DRAFT
-- (Claude's words, nate to approve); the choices are the doc's draft rows 3-1 to 3-6.

-- Taken: abduction drones carry Sparks to Crane's Spark Vault under Crane Tower (a sealed vault: a pocket)
local TAKEN_OPEN = {
	kind = "scene",
	seconds = 19.5,
	focus = "gate",
	lines = {
		{
			at = 0.5,
			who = "patch",
			text = "Sparks are vanishing all over the city. Drones grab them and fly them here. Under Crane Tower.",
		},
		{
			at = 5.5,
			who = "patch",
			hero = "The Spark Vault. Whoever he took is in there. Let's get them out.",
			villain = "The Chairman says Crane keeps their Sparks in cells. Bottled power. Worth a fortune.",
		},
		{
			at = 10.5,
			who = "crane",
			text = "Every Spark I keep is one accident that never happens. You should be thanking me.",
		},
		-- choices pass (2026-11-23): the earlier pick remembered (DRAFT lines, nate to approve)
		{
			at = 15,
			who = "patch",
			side = "hero",
			when = { 12, 1 },
			text = "The decoy drone you chased had a flight log. It's how I found this vault. Good chase after all.",
		},
		{
			at = 15,
			who = "patch",
			side = "hero",
			when = { 12, 2 },
			text = "The people you shielded at the plaza are calling in Spark sightings. They trust us again. A little.",
		},
		{
			at = 15,
			who = "chairman",
			side = "villain",
			when = { 12, 1 },
			text = "The lab plans from Crane's office led us here. Project Stolen Light. Let's see it for ourselves.",
		},
		{
			at = 15,
			who = "chairman",
			side = "villain",
			when = { 12, 2 },
			text = "The member you freed was held in these vaults. She drew us the way in. Loyalty pays.",
		},
	},
}
local TAKEN_DRONE = {
	kind = "chase",
	enemy = "Interceptor",
	hops = 6,
	speed = 22,
	text = "Follow the abduction drone to the vault",
	villainText = "Tail the abduction drone to the cells",
	radio = {
		{
			who = "patch",
			hero = "That drone's carrying someone's Spark! Follow it and knock it down!",
			villain = "That drone knows the way to the cells. Follow it, then knock it down.",
		},
		{
			who = "lodestar",
			side = "hero",
			when = { 11, 1 },
			text = "I'm on the radio with you tonight, rookie. You stood by me. Now I stand by you.",
		},
		{
			who = "patch",
			side = "hero",
			when = { 11, 2 },
			text = "Old Star's out on his own again. He said you'd come round when you were ready.",
		},
		{
			who = "chairman",
			side = "villain",
			when = { 6, 1 },
			text = "Crane still flinches when he hears your threat from Live. Give him a new reason.",
		},
		{
			who = "patch",
			side = "villain",
			when = { 6, 2 },
			text = "Crane's still hunting whoever sold the Live footage. Head down. Follow that drone!",
		},
	},
}
local TAKEN_VAULT = {
	kind = "scene",
	seconds = 15,
	focus = "vault",
	lines = {
		{
			at = 0.5,
			who = "patch",
			hero = "Rows and rows of glowing cells. Every one of them is somebody's Spark.",
			villain = "Look at it. Every cell in here is a Spark, bottled. Crane's been busy.",
		},
		{
			at = 5.5,
			who = "crane",
			text = "Careful. Those cells are the safest those Sparks have ever been.",
		},
		{
			at = 10.5,
			who = "crane",
			text = "My Collector will see you out. Collector? Collect them.",
		},
	},
}
local TAKEN_COLLECTOR = {
	kind = "boss",
	enemy = "BruteBot", -- the vault's Collector: a Brute Bot with a tractor claw, the collector script on top
	hpMult = 6, -- (EL 884: was 5; about 40 s+ solo at the mission level, BossCinema.soloSeconds)
	adds = { "SparkDrone", 2 },
	script = "collector",
	text = "Beat the Collector",
	villainText = "Scrap the Collector",
	radio = {
		{
			who = "patch",
			hero = "The Collector! When its grab beam burns out or it spins itself dizzy, hit it hard!",
			villain = "Big ugly Collector. Dodge the grab beam, then smash it while it cools down!",
		},
	},
	shouts = {
		[2] = { who = "crane", text = "Collector, those are mine. Take them back." },
		[3] = { who = "crane", text = "Fine. Take theirs too." },
	},
}
local TAKEN_AFTER = {
	kind = "scene",
	seconds = 15,
	focus = "vault",
	lines = {
		{
			at = 0.5,
			who = "patch",
			side = "hero",
			when = { 13, 1 },
			text = "Everyone's out and safe. Some of them can't even remember being taken.",
		},
		{
			at = 0.5,
			who = "patch",
			side = "hero",
			when = { 13, 2 },
			text = "The cells are smashed. Every Spark flew straight home. The people will follow.",
		},
		{
			at = 0.5,
			who = "chairman",
			side = "villain",
			when = { 13, 1 },
			text = "A van full of bottled Sparks. Crane did the hard part for us.",
		},
		{
			at = 0.5,
			who = "chairman",
			side = "villain",
			when = { 13, 2 },
			text = "Our people, back where they belong. The Syndicate looks after its own.",
		},
		{
			at = 6,
			who = "patch",
			text = "There's a message on every screen. The Syndicate wants a meeting. With the Vigil.",
		},
		{
			at = 11,
			who = "crane",
			text = "Take what you like. I only need enough for one.",
		},
	},
}

-- Uneasy Truce: the Vigil and the Syndicate meet on Old Town's roofs (the Syndicate's turf), because neither can beat
-- Crane alone. The Chairman takes the mask off: Duchess Vanta (lore "More decisions": the Syndicate's own reveal)
local TRUCE_OPEN = {
	kind = "scene",
	seconds = 19.5,
	focus = "contact",
	lodestar = "lodestar",
	lines = {
		{
			at = 0.5,
			who = "patch",
			hero = "Old Town's roofs. Syndicate turf. Old Star says we hear them out. I say we keep one eye open.",
			villain = "The Chairman wants the Vigil on our roofs tonight. A truce. I know, I know.",
		},
		{
			at = 6,
			who = "lodestar",
			text = "Crane is taking Sparks from both sides. Alone, we lose. That's all tonight is.",
		},
		{
			at = 11,
			who = "chairman",
			text = "Punctual. Good. Let's see if the Vigil keeps its word better than its secrets.",
		},
		-- choices pass (2026-11-23): the earlier pick remembered (DRAFT lines, nate to approve)
		{
			at = 15,
			who = "patch",
			side = "hero",
			when = { 13, 1 },
			text = "The prisoners you freed first are keeping watch on these roofs. Nobody sneaks up on us tonight.",
		},
		{
			at = 15,
			who = "patch",
			side = "hero",
			when = { 13, 2 },
			text = "Crane's collector drones followed the Sparks you set loose. They're on the roofs. Get ready.",
		},
		{
			at = 15,
			who = "chairman",
			side = "villain",
			when = { 13, 1 },
			text = "Crane wants his Spark cells back. His collectors tracked the van here. Deal with them.",
		},
		{
			at = 15,
			who = "chairman",
			side = "villain",
			when = { 13, 2 },
			text = "The people you freed are watching the stairs. Loyalty buys time. We'll need it.",
		},
	},
}
local TRUCE_TABLE = {
	kind = "scene",
	seconds = 16,
	focus = "contact",
	lodestar = "lodestar",
	lines = {
		{
			at = 0.5,
			who = "lodestar",
			text = "We share what we know about Crane. We fight him together. After that, we go back to normal.",
		},
		{
			at = 6,
			who = "chairman",
			text = "Normal. Charming. Trust works both ways, old hero. So let's stop hiding.",
		},
		{
			at = 11.5,
			who = "patch",
			hero = "Wait. Is the Chairman... taking off the mask?",
			villain = "No way. Nobody has ever seen the Chairman's face. NOBODY.",
		},
	},
}
-- the reveal (lore "The masked boss's codename": players assume a man): a comic page over the shot, then her lines
local TRUCE_MASK = {
	kind = "scene",
	seconds = 16,
	focus = "contact",
	comic = "vantaMask",
	lines = {
		{ at = 0.5, who = "chairman", text = "You've followed the Chairman for a long time. Meet her." },
		{
			at = 6,
			who = "vanta",
			text = "Duchess Vanta. Yes, darling, the Opal Room was always mine. So was every order you followed.",
		},
		{
			at = 11.5,
			who = "patch",
			hero = "The Chairman is DUCHESS VANTA? She's been running both halves of Old Town!",
			villain = "Duchess Vanta. All this time. ...Okay, that's actually amazing.",
		},
	},
}
local TRUCE_HUNTERS = {
	kind = "defeat",
	squads = { { "Interceptor", 2 }, { "ShieldBearer", 1 }, { "BurglarBot", 2 } },
	at = "contact",
	text = "Fight Crane's hunters with the Syndicate",
	villainText = "Fight off Crane's hunters with the Vigil",
	radio = {
		{
			who = "patch",
			hero = "Crane's hunters found the meeting! Back to back with the Syndicate. Weird, but go!",
			villain = "Hunters! Side by side with the Vigil, just this once. Don't get used to it.",
		},
		{
			who = "patch",
			side = "villain",
			when = { 11, 1 },
			text = "You kept Old Star's secret, and now his Vigil fights beside us. Funny how that works.",
		},
		{
			who = "patch",
			side = "villain",
			when = { 11, 2 },
			text = "Your leak is why the city boos the Vigil. Now they need us. Funny how that works.",
		},
	},
}
local TRUCE_DRONE = {
	kind = "chase",
	enemy = "Interceptor",
	hops = 6,
	speed = 24,
	text = "Catch the drone that recorded the truce",
	villainText = "Catch the drone before Crane hears",
	radio = {
		{
			who = "patch",
			hero = "A hunter drone recorded everything! Catch it before it reaches Crane!",
			villain = "That drone heard every word. Knock it out of the sky.",
		},
	},
}
local TRUCE_AFTER = {
	kind = "scene",
	seconds = 15,
	focus = "contact",
	lodestar = "lodestar",
	lines = {
		{
			at = 0.5,
			who = "patch",
			side = "hero",
			when = { 14, 1 },
			text = "I sent the Syndicate everything. Crane's factories, his archive, all of it. Feels wrong. Works, though.",
		},
		{
			at = 0.5,
			who = "patch",
			side = "hero",
			when = { 14, 2 },
			text = "I kept the factory maps back. Just in case the Duchess gets ideas.",
		},
		{
			at = 0.5,
			who = "vanta",
			side = "villain",
			when = { 14, 1 },
			text = "We honour it. Until Crane falls. A Duchess keeps her word, darling. Mostly.",
		},
		{
			at = 0.5,
			who = "vanta",
			side = "villain",
			when = { 14, 2 },
			text = "Smile at the Vigil. Shake their hands. And when Crane falls, we're ready for them.",
		},
		{
			at = 6,
			who = "lodestar",
			hero = "A truce with the Syndicate. June would have laughed at me. Then she'd have said do it.",
			villain = "For now we're on the same side. Don't make me regret it, rookie.",
		},
		{
			at = 11,
			who = "patch",
			text = "Uh oh. Every fake on my scanner just switched on. ALL of them. At once.",
		},
	},
}

-- Guardian Protocol: Crane switches on every fake in the city at once (on the map: the Downtown crossroads). Defend the
-- streets and put the factory and archive proof on every screen to win the public back
local GUARD_OPEN = {
	kind = "scene",
	seconds = 19.5,
	focus = "mast",
	lines = {
		{
			at = 0.5,
			who = "crane",
			text = "Brightharbor, for your safety, Guardian Protocol is now active. Please stay indoors.",
		},
		{
			at = 5.5,
			who = "patch",
			hero = "Every fake hero in the city is in the streets. They're herding people like cattle!",
			villain = "Every fake in town is out. And every shop is wide open. Just saying.",
		},
		{
			at = 10.5,
			who = "patch",
			hero = "Hold the streets. Then we put the factory and archive proof on every screen in town.",
			villain = "Vanta wants our mark on that broadcast. If the city's watching, it watches us.",
		},
		-- choices pass (2026-11-23): the earlier pick remembered (DRAFT lines, nate to approve)
		{
			at = 15,
			who = "patch",
			side = "hero",
			when = { 14, 1 },
			text = "The Syndicate used my intel. Their crews are holding the east streets. For once, they're helping.",
		},
		{
			at = 15,
			who = "patch",
			side = "hero",
			when = { 14, 2 },
			text = "The factory maps I held back just showed us where the fakes come from. Worth keeping.",
		},
		{
			at = 15,
			who = "vanta",
			side = "villain",
			when = { 14, 1 },
			text = "The truce holds, darling. Vigil to the east, us to the west. How civilised.",
		},
		{
			at = 15,
			who = "vanta",
			side = "villain",
			when = { 14, 2 },
			text = "Smile at the Vigil today. I've marked every one of their safehouses for tomorrow.",
		},
	},
}
local GUARD_STREET = {
	kind = "defeat",
	squads = { { "Interceptor", 2 }, { "BurglarBot", 2 }, { "Grappler", 1 }, { "SparkDrone", 2 } },
	at = "mast",
	text = "Take the crossroads back from the fakes",
	villainText = "Smash Crane's fakes off our streets",
	radio = {
		{
			who = "patch",
			hero = "Clear the crossroads! We need it to set up the broadcast.",
			villain = "Clear the crossroads. Nobody herds people on Syndicate streets but us.",
		},
		{
			who = "patch",
			side = "hero",
			when = { 10, 1 },
			text = "June's record goes out today with the rest. The one you saved at the Old Grounds!",
		},
		{
			who = "patch",
			side = "hero",
			when = { 10, 2 },
			text = "You shut June's replay down, so all we have is her file. It'll have to be enough.",
		},
		{
			who = "vanta",
			side = "villain",
			when = { 8, 1 },
			text = "The fakes off my copier core watch the roads tonight. You're welcome, darling.",
		},
		{
			who = "vanta",
			side = "villain",
			when = { 8, 2 },
			text = "You sold my copier core once. Tonight you earn it back. Clear that crossroads.",
		},
	},
}
local GUARD_MAST = {
	kind = "hold",
	points = 1,
	seconds = 30,
	radius = 16,
	at = "mast",
	waves = { { "Interceptor", 2 }, { "Grappler", 1 }, { "SparkDrone", 2 }, { "Bomber", 1 } },
	waveGap = 10,
	text = "Hold the crossroads while proof uploads",
	villainText = "Hold the crossroads for the broadcast",
	radio = {
		{
			who = "patch",
			hero = "Uploading the factory footage and June's file to every screen. Hold the ring for me!",
			villain = "Broadcast's going out with our mark on it. Hold the ring and look good doing it.",
		},
		{
			who = "patch",
			side = "hero",
			when = { 8, 1 },
			text = "The copier line you blew up is gone, so this footage is the last proof of it!",
		},
		{
			who = "patch",
			side = "hero",
			when = { 8, 2 },
			text = "My tracker in Crane's line still pings. Every fake heading here, I see it coming!",
		},
	},
}
local GUARD_AFTER = {
	kind = "scene",
	seconds = 17,
	focus = "mast",
	lines = {
		{
			at = 0.5,
			who = "patch",
			side = "hero",
			when = { 15, 1 },
			text = "The hospital held. Every nurse in there is cheering. For us. On camera.",
		},
		{
			at = 0.5,
			who = "patch",
			side = "hero",
			when = { 15, 2 },
			text = "The school's safe. Two hundred kids just watched the Vigil save the day. Again.",
		},
		{
			at = 0.5,
			who = "vanta",
			side = "villain",
			when = { 15, 1 },
			text = "The hideout stands. Crane's toys couldn't touch it. Good work, darling.",
		},
		{
			at = 0.5,
			who = "vanta",
			side = "villain",
			when = { 15, 2 },
			text = "Every till in Downtown, emptied while the fakes looked the other way. Delicious.",
		},
		{
			at = 6,
			who = "patch",
			text = "It's out. The copier line, the fakes, June's file. Every screen in the city.",
		},
		{
			at = 11.5,
			who = "crane",
			text = "So they've seen it. It doesn't matter anymore. Come to Hero Hall. I'll be waiting.",
		},
	},
}

-- Hero Hall: storm Crane's tower (the Beacon Tower's hall on the Downtown plaza; on the map). Radiant, Bulwark and
-- Skylance come back upgraded as the gatekeepers (Mk II looks over the famous fakes' suits and brains)
local HALL_OPEN = {
	kind = "scene",
	seconds = 19.5,
	focus = "gateOne",
	lines = {
		{
			at = 0.5,
			who = "patch",
			hero = "Hero Hall. Crane's up top. And something's coming down to meet us.",
			villain = "Hero Hall. Vanta wants the tower. First we have to get through the front door.",
		},
		{
			at = 5.5,
			who = "crane",
			text = "You remember my heroes. I rebuilt them. Better. Radiant, Bulwark, Skylance: the doors.",
		},
		{
			at = 10.5,
			who = "radiant",
			text = "Radiant Mark Two. Twice as bright. Three times as angry.",
		},
		-- choices pass (2026-11-23): the earlier pick remembered (DRAFT lines, nate to approve)
		{
			at = 15,
			who = "patch",
			side = "hero",
			when = { 15, 1 },
			text = "The nurses from the hospital are outside Hero Hall. Cheering. With signs. They've got our backs.",
		},
		{
			at = 15,
			who = "patch",
			side = "hero",
			when = { 15, 2 },
			text = "The school kids made you a banner. It's hanging off the bus stop outside Hero Hall.",
		},
		{
			at = 15,
			who = "vanta",
			side = "villain",
			when = { 15, 1 },
			text = "Our hideout stood, so every crew in it is behind you tonight. Don't waste them.",
		},
		{
			at = 15,
			who = "vanta",
			side = "villain",
			when = { 15, 2 },
			text = "The tills paid for new toys for every crew. Crane's heroes won't know what hit them.",
		},
	},
}
local HALL_RADIANT = {
	kind = "boss",
	enemy = "Radiant",
	at = "gateOne",
	dress = "RadiantMk2", -- the upgraded look (Config.Story.dress), Radiant's flyer brain under it
	hpMult = 1.4, -- (EL 884: was 1.2; about 40 s+ solo at the mission level, BossCinema.soloSeconds)
	adds = { "SparkDrone", 2 },
	script = "radiant2",
	text = "Beat Radiant Mk II, the first gatekeeper",
	villainText = "Scrap Radiant Mk II, gatekeeper one",
	radio = {
		{
			who = "patch",
			hero = "Radiant's dive lane! Sidestep it. When it smacks the ground, it's grounded. Go!",
			villain = "Shiny new Radiant. Dodge the dive, then hit it while it's stuck in the floor!",
		},
		{
			who = "patch",
			side = "villain",
			when = { 10, 1 },
			text = "The old Spark tech you took is humming in the van. June's gear, at Hero Hall. Feels right.",
		},
		{
			who = "patch",
			side = "villain",
			when = { 10, 2 },
			text = "You wrecked the old Spark tech, so we fight Radiant with what we've got. Go!",
		},
	},
	shouts = {
		[2] = { who = "radiant", text = "Prism mode! Let's see you dodge THIS." },
		[3] = { who = "radiant", text = "Full brightness! Look at me!" },
	},
}
local HALL_BULWARK = {
	kind = "boss",
	enemy = "Bulwark",
	at = "gateTwo",
	dress = "BulwarkMk2",
	hpMult = 0.9, -- (EL 884: was 0.8; about 40 s+ solo at the mission level, BossCinema.soloSeconds)
	adds = { "ShieldBearer", 2 },
	script = "bulwark2",
	text = "Beat Bulwark Mk II, gatekeeper two",
	villainText = "Scrap Bulwark Mk II, gatekeeper two",
	radio = {
		{
			who = "patch",
			hero = "Bulwark charges down a lane and wedges in the wall. Sidestep, then hit it from behind!",
			villain = "The big one again. Let it charge, step aside, smash it while it's wedged.",
		},
		{
			who = "patch",
			side = "villain",
			when = { 12, 1 },
			text = "The lab plans from Crane's office had Bulwark's wiring in them. Its back is soft!",
		},
		{
			who = "patch",
			side = "villain",
			when = { 12, 2 },
			text = "The member you freed at Stolen Light is running the lifts for us. Bulwark's all yours!",
		},
	},
	shouts = {
		[2] = { who = "bulwark", text = "Mark Two shield online. Nothing passes." },
		[3] = { who = "bulwark", text = "I. Do. Not. Fall." },
	},
}
local HALL_SKYLANCE = {
	kind = "boss",
	enemy = "Skylance",
	at = "gateThree",
	dress = "SkylanceMk2",
	hpMult = 1.6, -- (EL 884: was 1.3; about 40 s+ solo at the mission level, BossCinema.soloSeconds)
	adds = { "Interceptor", 2 },
	script = "skylance2",
	text = "Beat Skylance Mk II, the last gatekeeper",
	villainText = "Scrap Skylance Mk II, the last gate",
	radio = {
		{
			who = "patch",
			hero = "Skylance! No more blinking away: when its lance sticks in the floor, it's yours!",
			villain = "The fast one. Dodge the lance, then wreck it while it's stuck.",
		},
	},
	shouts = {
		[2] = { who = "crane", text = "Skylance. Storm mode. Don't hold back." },
		[3] = { who = "crane", text = "Is this what heroes are? Wreckers? Then wreck me if you can." },
	},
}
local HALL_AFTER = {
	kind = "scene",
	seconds = 15,
	focus = "gateThree",
	lodestar = "backstage",
	lines = {
		{
			at = 0.5,
			who = "patch",
			side = "hero",
			when = { 16, 1 },
			text = "Three cores, out in one piece. Maybe one day they can be something better than fakes.",
		},
		{
			at = 0.5,
			who = "patch",
			side = "hero",
			when = { 16, 2 },
			text = "Three cores, smashed. No more Radiant, no more Bulwark, no more Skylance. Ever.",
		},
		{
			at = 0.5,
			who = "vanta",
			side = "villain",
			when = { 16, 1 },
			text = "Skylance works for us now. Every queen needs a fast messenger.",
		},
		{
			at = 0.5,
			who = "vanta",
			side = "villain",
			when = { 16, 2 },
			text = "Melted down. Crane's finest heroes, sold by the pound. How fitting.",
		},
		{
			at = 6,
			who = "lodestar",
			hero = "The lifts go all the way to the top. To the core. Whatever happens up there, stay close.",
			villain = "The core's at the top. Whatever Crane has waiting, let me go in first.",
		},
		{ at = 11, who = "patch", text = "Old Star? You've got that voice again. The one I don't like." },
	},
}

-- The Core: the summit of Crane Tower, where Crane fuses the stolen Sparks behind a shield. Lodestar gives up his own
-- Spark to break it (lore "Lodestar's fate", 2026-11-19: he sacrifices himself and dies, paying off his guilt over
-- June; after Act 3 he is gone from the HQ). Cartoon: his light pours into the shield and he fades to light; a star
-- emblem is all that is left. No injury is shown.
local CORE_OPEN = {
	kind = "scene",
	seconds = 19.5,
	focus = "core",
	lodestar = "lodestar",
	lines = {
		{
			at = 0.5,
			who = "patch",
			text = "The top of Crane Tower. That light in the middle... it's every Spark he took. Fused into one.",
		},
		{
			at = 6,
			who = "crane",
			text = "Almost done. A few more minutes and I'll never need to be afraid of a Spark again.",
		},
		{
			at = 11,
			who = "lodestar",
			text = "Cut the power to that core. Whatever it takes. Go!",
		},
		-- choices pass (2026-11-23): the earlier pick remembered (DRAFT lines, nate to approve)
		{
			at = 15,
			who = "lodestar",
			side = "hero",
			when = { 16, 1 },
			text = "You spared the gatekeepers' cores. Good. Whatever Crane made them, they can be something better.",
		},
		{
			at = 15,
			who = "lodestar",
			side = "hero",
			when = { 16, 2 },
			text = "Three cores smashed. Crane has no heroes left to send. It's just him now.",
		},
		{
			at = 15,
			who = "vanta",
			side = "villain",
			when = { 16, 1 },
			text = "Skylance is circling the summit for us. Our own fast messenger. Your gift, darling.",
		},
		{
			at = 15,
			who = "vanta",
			side = "villain",
			when = { 16, 2 },
			text = "Crane's heroes, melted for parts. He has nothing left but that core. And us, coming.",
		},
	},
}
local CORE_GUARDS = {
	kind = "defeat",
	squads = { { "NullSentinel", 1 }, { "ShieldBearer", 2 }, { "Interceptor", 2 } },
	at = "core",
	-- (polish pass 9: now after the shield fails, so the guards stand between Lodestar and the core)
	text = "Clear Lodestar's way to the core",
	villainText = "Smash the guards in Lodestar's way",
	radio = {
		{
			who = "patch",
			hero = "Wardens are closing on Old Star! Flank them, their shields only face forward.",
			villain = "Guards between Old Star and the core. Go round the shields, smash them from behind.",
		},
		{
			who = "vanta",
			side = "villain",
			when = { 15, 1 },
			text = "Every crew whose hideout you held is on the lower floors. They've got your back.",
		},
		{
			who = "vanta",
			side = "villain",
			when = { 15, 2 },
			text = "Those toys you looted during the broadcast? Patch wired them into the lifts. Cute.",
		},
	},
}
local CORE_HOLD = {
	kind = "hold",
	points = 1,
	seconds = 25,
	radius = 18,
	at = "core",
	waves = { { "SparkDrone", 2 }, { "Grappler", 1 }, { "Interceptor", 2 } },
	waveGap = 10,
	text = "Hold the core's edge while Patch hacks",
	villainText = "Guard the core's edge for Patch",
	radio = {
		{
			who = "patch",
			text = "Shield's up round the core! I'm cracking it. Stand in the ring and keep them off me!",
		},
		{
			who = "patch",
			side = "hero",
			when = { 14, 1 },
			text = "The Syndicate crews you shared my intel with are holding the stairs. Weird. Nice!",
		},
		{
			who = "patch",
			side = "hero",
			when = { 14, 2 },
			text = "The maps you held back show a vent into the core. That's how I'm in. Thanks, you!",
		},
		{
			who = "vanta",
			side = "villain",
			when = { 13, 1 },
			text = "The Spark cells you stole from the Vault power our van tonight. Hold that edge.",
		},
		{
			who = "vanta",
			side = "villain",
			when = { 13, 2 },
			text = "The people you freed from the pen are on the stairs. Nobody gets behind you.",
		},
	},
}
local CORE_SHIELD = {
	kind = "scene",
	seconds = 14,
	focus = "core",
	lodestar = "lodestar",
	lines = {
		{
			at = 0.5,
			who = "patch",
			text = "It's not working! The shield feeds on Sparks. Every hit just makes it stronger!",
		},
		{
			at = 5,
			who = "crane",
			text = "You can't break it with a Spark. Unless you give it every last bit of one.",
		},
		{
			at = 10,
			who = "lodestar",
			text = "...Then that's what I'll do.",
		},
	},
}
-- the sacrifice (Fx.StoryFx draws it at `sacrifice`: Lodestar's light pours into the shield, a white flash, his
-- figure fades to light and leaves his star emblem on the floor)
local CORE_SACRIFICE = {
	kind = "scene",
	seconds = 19,
	focus = "core",
	lodestar = "lodestar",
	sacrifice = "core",
	lines = {
		{
			at = 0.5,
			who = "lodestar",
			hero = "Patch. Rookie. I told you I had one thing left to give. This is it.",
			villain = "I told you to stay behind me. Stay there. This one's mine.",
		},
		{
			at = 5,
			who = "lodestar",
			text = "June, I pushed you too far. Tonight I'll go as far as it takes. For you.",
		},
		{
			at = 10,
			who = "patch",
			text = "Old Star, NO! Stop! Your Spark won't come back!",
		},
		{
			at = 14,
			who = "lodestar",
			text = "Silas... this is for her. Let them go.",
		},
	},
}
local CORE_PAGE = {
	kind = "scene",
	seconds = 15,
	focus = "emblem",
	comic = "lodestarLight",
	lines = {
		{
			at = 0.5,
			who = "patch",
			text = "...He's gone. The shield's gone. There's just his star on the floor.",
		},
		{
			at = 9,
			who = "crane",
			text = "He gave it all. For June. ...Why didn't he do that ten years ago?",
		},
	},
}
local CORE_AFTER = {
	kind = "scene",
	seconds = 15,
	focus = "core",
	lines = {
		{
			at = 0.5,
			who = "patch",
			side = "hero",
			when = { 17, 1 },
			text = "Keep his star safe. He'd pretend to hate a fuss. He'd love it.",
		},
		{
			at = 0.5,
			who = "patch",
			side = "hero",
			when = { 17, 2 },
			text = "We'll leave it where he stood. The brightest thing up here. Like him.",
		},
		{
			at = 0.5,
			who = "vanta",
			side = "villain",
			when = { 17, 1 },
			text = "A stolen Spark in your pocket. Keep it quiet. And keep it.",
		},
		{
			at = 0.5,
			who = "vanta",
			side = "villain",
			when = { 17, 2 },
			text = "You let it fly home? ...The old hero would have liked that. Don't tell anyone I said so.",
		},
		{
			at = 6,
			who = "crane",
			text = "The shield is gone. Fine. I don't need it anymore. I'll hold them all myself.",
		},
		{
			at = 11,
			who = "patch",
			text = "He's pulling the Sparks INTO himself! He's becoming one with them!",
		},
	},
}

-- Become One (the finale): Crane in a body made of stolen powers, on the summit (the lore's 3 approved phases: Stolen
-- Light, Free the Sparks, Overload; Config.Story.bossScripts.crane), then each side's own ending
local ONE_OPEN = {
	kind = "scene",
	seconds = 20,
	focus = "boss",
	lines = {
		{
			at = 0.5,
			who = "crane",
			text = "Look at me. Every Spark this city ever feared, in one body. In MY control.",
		},
		{
			at = 6,
			who = "patch",
			hero = "That's not a suit. Those are people's Sparks. We get them back. All of them.",
			villain = "Vanta says the tower is ours once he's down. So, you know. Get him down.",
		},
		{
			at = 11.5,
			who = "crane",
			text = "No more accidents. No more heroes. Only me.",
		},
		-- choices pass (2026-11-23): the earlier pick remembered (DRAFT lines, nate to approve)
		{
			at = 15.5,
			who = "patch",
			side = "hero",
			when = { 17, 1 },
			text = "Old Star's emblem is in your pocket. I swear it's glowing. He's still with us.",
		},
		{
			at = 15.5,
			who = "patch",
			side = "hero",
			when = { 17, 2 },
			text = "We left his star where he stood. It's shining up here. He's watching this fight.",
		},
		{
			at = 15.5,
			who = "vanta",
			side = "villain",
			when = { 17, 1 },
			text = "That stolen Spark in your pocket is humming. Don't let Crane smell it on you.",
		},
		{
			at = 15.5,
			who = "vanta",
			side = "villain",
			when = { 17, 2 },
			text = "You let that Spark go. One fewer for Crane. Sentimental. Fine. Just win.",
		},
	},
}
local ONE_CRANE = {
	kind = "boss",
	enemy = "BruteBot", -- the body under the dress: the brute brain (slams, a warning ring), Crane's look on top
	dress = "CraneStolen",
	hpMult = 11,
	dmg = 1.4,
	finisher = true, -- the last hit plays the slow-mo boss finisher on the hero who landed it
	adds = { "SparkDrone", 2 },
	script = "crane",
	text = "Defeat Silas Crane",
	villainText = "Bring down Silas Crane",
	radio = {
		{
			who = "patch",
			hero = "He switches stolen powers every few seconds. Read the floor, dodge, then hit him when he's spent!",
			villain = "He keeps swapping powers. Watch the floor, dodge, and punish him every time he's spent.",
		},
		{
			who = "patch",
			side = "hero",
			when = { 16, 1 },
			text = "Somewhere in his machines are the cores you spared. Real Sparks. Let's bring them home!",
		},
		{
			who = "patch",
			side = "hero",
			when = { 16, 2 },
			text = "No Radiant, no Bulwark, no Skylance left to save him. You made sure. It's just Crane now!",
		},
		{
			who = "vanta",
			side = "villain",
			when = { 14, 1 },
			text = "You kept the truce, so the Vigil fights with us, not at our backs. Go!",
		},
		{
			who = "vanta",
			side = "villain",
			when = { 14, 2 },
			text = "Your little betrayal can wait. Crane first. Then we talk about the Vigil's safehouses.",
		},
		{
			who = "patch",
			side = "villain",
			when = { 16, 1 },
			text = "Your reprogrammed gatekeeper is circling the summit. It's on our side now!",
		},
		{
			who = "patch",
			side = "villain",
			when = { 16, 2 },
			text = "You melted his gatekeepers for parts. Nothing left to send. Crane's alone up there!",
		},
	},
	shouts = {
		[2] = { who = "crane", text = "Stay away from the cells! Those Sparks are MINE!" },
		[3] = { who = "crane", text = "It's too much... too bright... no. NO. Not like June. Not like her!" },
	},
}
local ONE_FALL = {
	kind = "scene",
	-- (polish pass 9: was 15; its two lines are read by 11.3 s, then 4 s of nothing before the finale's choice)
	seconds = 11.5,
	focus = "boss",
	lines = {
		{
			at = 0.5,
			who = "crane",
			text = "I can't hold them. It's what happened to her. I'm burning up just like June did.",
		},
		{
			at = 6,
			who = "patch",
			hero = "His Spark body is overloading! Talk to him. Or finish it. It's your call.",
			villain = "He's done. Vanta wants the tower, and the tower wants a new name.",
		},
	},
}
-- the Vigil's ending (lore "Crane's fate": the stolen Sparks leave him and he is arrested, human again)
local ONE_VIGIL = {
	kind = "scene",
	seconds = 18,
	focus = "boss",
	comic = "vigilEnd",
	text = "Silas Crane, human again",
	lines = {
		{
			at = 0.5,
			who = "june",
			side = "hero",
			when = { 18, 1 },
			text = "(recording) Silas, if Star ever shows you this: it's not your fault. Go fix radios. Be happy.",
		},
		{
			at = 0.5,
			who = "patch",
			side = "hero",
			when = { 18, 2 },
			text = "One last hit and the Sparks pour out of him. Every one, flying home.",
		},
		{
			at = 7,
			who = "crane",
			side = "hero",
			text = "They're leaving. All of them. ...I'm just Silas again. Take me in. I'm tired.",
		},
		{
			at = 12.5,
			who = "patch",
			side = "hero",
			text = "Silas Crane, under arrest. Human. Old Star, we did it. You did it.",
		},
	},
}
-- the Syndicate's ending (lore: you lock him in his own Spark Vault and take his tower)
local ONE_SYNDICATE = {
	kind = "scene",
	seconds = 18,
	focus = "boss",
	comic = "syndicateEnd",
	text = "Silas Crane, locked in his own Spark Vault",
	lines = {
		{
			at = 0.5,
			who = "vanta",
			side = "villain",
			text = "Into the Spark Vault with him. Let him keep his precious Sparks company. From the inside.",
		},
		{
			at = 6.5,
			who = "vanta",
			side = "villain",
			when = { 18, 1 },
			text = "Leave the Crane name on the tower. Let the city see whose tower it really is now. Ours.",
		},
		{
			at = 6.5,
			who = "vanta",
			side = "villain",
			when = { 18, 2 },
			text = "Take the Crane name down. Put yours up there instead. Big letters, darling.",
		},
		{
			at = 12.5,
			who = "patch",
			side = "villain",
			text = "Crane Tower belongs to the Syndicate. The whole skyline is yours.",
		},
	},
}
-- both endings close on one stolen Spark still glowing somewhere (the lore's hook for a later story update)
local ONE_LAST = {
	kind = "scene",
	seconds = 12.5, -- (polish pass 9: was 14; its lines are read by 12.4 s)
	focus = "boss",
	comic = "lastSpark",
	lines = {
		{
			at = 0.5,
			who = "patch",
			hero = "Wait. My scanner just pinged one Spark we didn't free. It's somewhere under the city.",
			villain = "Wait. One Spark isn't on any list. It's glowing somewhere under the city.",
		},
		{
			at = 8,
			who = "patch",
			text = "...And now it's gone dark. Whoever has it, this isn't over.",
		},
	},
}

return {
	-- The Ceremony prologue (nate's lore, build plan step 3; mission 1): about 4 minutes, right after the creator.
	-- Silas Crane hands out medals at Crane's Hero Hall in the Downtown plaza; his scanner finds the new hero's
	-- Spark; a run through the panic, a rooftop chase by Skylance, a subway full of falling tunnel, a fight that
	-- cracks the fake's face to metal, a swarm of security robots, and Lodestar's rescue. Then the billboard and the
	-- CAPELINE title card. Every line is fixed text here (nothing free-typed); a line with `hero` and `villain`
	-- texts reads by the side picked in the creator. OpeningPlan.STEPS is the beat order.
	opening = {
		clockTime = 14.5, -- a bright afternoon on the client while it runs (bright world, serious story)
		-- a stuck prologue finishes itself (straight to the title and the rewards) after this (prologue-cine,
		-- 2026-11-20: 330 -> 480, so a player who misses every prompt to the 3rd-miss help still gets the fight;
		-- tests/cine_test.luau sums that worst case)
		timeout = 480,
		reach = 14, -- studs from a target that count as there (missions use it too)
		-- timed beats (seconds); the skip button shows on them only on a replay or for a returning account
		-- (onboarding check 2026-11-18: ceremony 30 -> 22 and scan 8 -> 7.5 with the same lines re-timed to their
		-- reading time, so the first control comes at 29.5 s, not 38; rescue 9 -> 13 so its three lines can be read)
		-- (prologue-cine, 2026-11-20: the suit is a HOLD prompt now, so it moved to the stuck timers: the device
		-- says when the suit has snapped on, OpeningAct 7)
		-- (gaps124, nate 2026-12-18 picked "faster, same order") ceremony 22 -> 12: first control at 19.5 s
		-- (gaps153, nate 2026-12-21: "get rid of the crane cutscene when it zooms in on his building after the fight")
		-- title 10 -> 5: no Crane Tower shot (titleShot.off), a short push in on the hero back in the city under CAPELINE
		beats = { ceremony = 12, scan = 7.5, rescue = 13, title = 5 },
		-- gaps123 (nate 2026-12-18: the prologue "looks unifinished and unpolished"): when the hero is moved more than
		-- `jump` studs in one frame while the prologue runs (its place changes: the roofs, the subway, the title), that
		-- frame is black, held `hold` s, then fades back in over `fade` s (Ui.StoryHud), so no cut pops or shows the
		-- world streaming in
		cover = { jump = 60, hold = 0.12, fade = 0.35 },
		-- (nate's playtest 2026-11-21) the title beat's rise up Crane Tower (Fx.PrologueFx): from fromD studs out
		-- and fromY up, looking at lookFrom of the deck's height, to toD out and toY over the top deck, looking
		-- lookUp over it at the relay; turned in `turn`-degree steps until no building is in the way
		titleShot = {
			off = true,
			fromD = 340,
			fromY = 30,
			lookFrom = 0.55,
			toD = 75,
			toY = 14,
			lookUp = 18,
			turn = 20,
		},
		-- a beat the hero has not finished in this long moves on by itself (the hero is placed at the next one)
		-- (prologue-cine, 2026-11-20: every beat to the subway fight is a directed cinematic with prompts; each
		-- timer is longer than that beat's worst case, every prompt missed to the 3rd-miss help, which
		-- tests/cine_test.luau checks: spark 12 -> 30, chase 90 -> 130)
		stuck = {
			run = 45,
			spark = 30,
			leap = 45,
			chase = 130,
			suit = 24,
			descend = 50,
			tunnel = 75,
			fight = 100,
			swarm = 11,
		},
		-- a hero who misses a hop in the leap or the chase and lands this far below the roof they left is put back
		-- on it after `after` seconds (no street wait until the beat's stuck timer)
		fall = { drop = 10, after = 1.2 },
		-- a returning account's held ceremony (the main menu's CREATE FIRST or PLAY THE PROLOGUE) waits at most
		-- this long, then takes the Create First path (the rewards, straight to the city), so it never soft-locks
		holdMax = 120,
		-- the beats on the rooftop row: while any prologue is on one, the row's buildings are held whole (other
		-- players' fights cannot knock out a roof a new hero is about to land on); released as each run moves on
		holdRow = { leap = true, chase = true, suit = true },
		-- the plaza: the stage in front of Crane's Hero Hall, the crowd on the street before it
		plaza = {
			stage = { gap = 4, depth = 14, width = 44, height = 4 }, -- from the Hall's face, studs
			crowd = { count = 30, low = 14, rows = 4, near = 8, far = 34, seed = 91000 }, -- low: the phone preset's crowd; seed: their citizen looks (CitizenRenderer.dressRig)
			start = 18, -- the hero stands this far from the stage, among the crowd
			kid = 4, -- the kid (Vigil) or the shover (Syndicate) stands this far from the spark point
		},
		run = { minD = 60, maxD = 110 }, -- the spark point: open ground this far from the start, away from the stage
		-- fires on Basic (or by itself); the shove flies 70; the beat then holds for the Ceremony's choice (`pick`)
		-- (prologue-cine: the Spark is a prompt now, so `auto` 6 -> 16 waits out its worst case before firing)
		spark = { reach = 18, auto = 16, blast = 70 },
		-- the chase: the first `count` roofs of the rooftop row (Config.City.downtown.row, nate 2026-11-17); if
		-- the row is missing, a chain of `fallback` ordinary Downtown roofs near the spark point
		roofs = {
			count = 6,
			fallback = 3,
			minH = 18,
			maxH = 200,
			near = { 20, 160 },
			gap = { 30, 75 },
			climb = 12,
		},
		-- the guided hops (kid-proof, nate's playtest 2026-11-18; OpeningPlan.HOPS): a Leap press on a roof is a set
		-- arc to the beat's target. Its time is flat / speed + drop / fall (clamped to `time`), its height above
		-- the higher end flat * lift (clamped to `height`); the server grants the travel (MoveGuard)
		hop = { speed = 62, fall = 160, time = { 0.8, 2.2 }, lift = 0.22, height = { 8, 22 }, grant = 30 },
		chase = { fake = "Skylance", behind = 26, throwEvery = 3.2, warn = 0.7 }, -- harmless telegraphed spears
		-- The rooftop chase as a cinematic with quick-time prompts (fix-flow, nate's playtest 2026-11-19: "I can
		-- literally just kill skylance while im doing rooftop stuff. It should be a cutscene with QTE's"; Shared.QtePlan,
		-- Fx.PrologueQte, Ui.QteHud). On the `beats` the hero's own controls rest and the camera is the chase camera;
		-- (EL 892, nate 2026-11-23: "the character just walks through walls") the directed run off the plaza
		-- (Shared.OpeningPlan.streetPath): a street route on a `step`-stud grid that keeps `pad` studs from every
		-- building (so the DODGE roll's sideways step stays in the street too), searched inside the box round its
		-- ends grown by `margin` studs, giving up after `budget` cells
		runRoute = { pad = 6, step = 4, margin = 160, budget = 12000 },
		-- every hop is a prompt: JUMP (the Leap key, A, or a tap on the prompt) and, on the `dodge` hops of the chase,
		-- a DODGE first (the Block key, LB, or a tap) as Skylance's spear comes in. The prompt shows `lead` s after
		-- the hero lands and is open for `window` s (`ease` times longer after a miss); a press before it shows is
		-- ignored, a wrong prompt key or no press is a miss: the hero teeters (no damage) and the prompt comes back
		-- `retry` s later; after `assist` misses in a row the hop happens by itself, so nobody is stuck. Skylance
		-- cannot be hurt, stunned, knocked or grabbed until the fight (EnemyService.tune untouchable).
		qte = {
			-- the beats with prompts, played as directed cinematics with the runner's camera (prologue-cine,
			-- 2026-11-20: every beat from the ceremony to the subway fight; the ceremony, the scan and the Ceremony's
			-- choice keep their own camera shots, OpeningPlan.CUT and PrologueFx)
			beats = {
				run = true,
				spark = true,
				leap = true,
				chase = true,
				suit = true,
				descend = true,
				tunnel = true,
			},
			camera = {
				run = true,
				spark = true,
				leap = true,
				chase = true,
				suit = true,
				descend = true,
				tunnel = true,
			},
			-- (2026-11-22, nate: "the prologue still has issues maybe we do the movie plus taps") only these beats
			-- keep their prompts: the Spark (SHIELD or SMASH), the big leap (JUMP) and the suit (SUIT UP); every other
			-- beat to the subway plays as film (PrologueCine.beat drops its prompts)
			keep = { spark = true, leap = true, suit = true },
			lead = 0.6,
			-- (first-30, nate's playtest 2026-11-20: "Qtes shouldn't be timed in prologue") every prompt waits for
			-- its press: no window runs out, a wrong key is ignored, nothing is missed. While a prompt waits the
			-- server holds the beat's stuck clock and the whole prologue's timeout (OpeningAct 8 up, 9 down), up
			-- to `waitMax` s in all (an away player's prologue still ends). After `nag.after` s the prompt pulses
			-- every `nag.every` s and the key glows. `window`, `ease`, `retry` and `assist` apply only with wait off.
			wait = true,
			waitMax = 600,
			nag = { after = 3, every = 1.6 },
			window = 2.4,
			ease = 1.5,
			retry = 1.2,
			assist = 3,
			dodge = { [4] = true, [6] = true }, -- chase hops (route roof numbers) with a DODGE before the JUMP
			side = 3.5, -- studs the DODGE side-step moves
			camSide = 24, -- the chase camera: studs to the side of the hop, up and behind
			camUp = 11,
			camBack = 10,
			camEase = 5, -- how fast the camera follows (per second)
			-- the prompt's verb (UI words; prologue-cine adds GRAB, the Spark's SHIELD and SMASH, the mash and the suit)
			words = {
				Leap = "JUMP!",
				Block = "DODGE!",
				drop = "DROP!",
				Catch = "GRAB!",
				shield = "SHIELD!",
				smash = "SMASH!",
				mash = "BREAK FREE!",
				suit = "SUIT UP!",
			},
			-- prologue-cine (nate, 2026-11-20: "dont have the player run to the gold marker. whole prologue needs to
			-- be cutscene with qtes until subway"): every beat from the ceremony to the subway fight is directed
			-- (Shared.PrologueCine: the hero's authored path, clips and camera shots; Fx.PrologueQte runs it). The
			-- prompt kinds: a press (JUMP, DODGE, GRAB, SHIELD or SMASH), a mash (SMASH! `mash.count` presses
			-- inside `mash.window` s) and a hold (SUIT UP: the key held `hold.seconds`, inside `hold.window` s).
			-- A prompt shows `lead` s before the move in front of it ends, so a quick player never stops.
			mash = { count = 6, window = 3.4 },
			hold = { seconds = 1.0, window = 4 },
			-- the chase hop (route roof number) that falls short: GRAB the ledge, then climb. (gaps155, nate 2026-12-22: "at
			-- one point he jumps inside the building. then inside the building he double jumps back on top of that
			-- building") 5 -> 0: the ledge hang sat in the facade, so every hop now lands clean on the roof
			grab = 0,
			-- the authored motion: studs a second on the runs (the server grants the travel, MoveGuard), the arcs'
			-- heights, the slow-mo leap's length and the drop's
			speed = { run = 30, tunnel = 34, roll = 16 },
			arc = { vault = 6, roll = 1.5, climb = 4, leap = 26, leapTime = 1.9 },
			-- the camera shots (PrologueCine.camera): studs out, up and ahead for each kind
			shot = {
				track = { back = 13, up = 6, ahead = 10 },
				front = { ahead = 13, up = 4, side = 3 },
				low = { side = 10, up = 1.2, back = 4 },
				wide = { side = 0.3, up = 16, rise = 0.1 }, -- to the side of the arc, near its peak, close on the hero
				top = { up = 16, back = 7 }, -- above and behind the hero, riding the drop down
				ledge = { back = 10, side = 5, up = 3 }, -- out from the wall the hero hangs on, a little above
				over = { back = 8, side = 6, up = 5 },
				orbit = { radius = 11, up = 3, turn = 100 },
			},
			grantRate = 140, -- studs a second of travel the server grants on the directed beats (the drop falls fast)
			suitMin = 1.0, -- the suit beat's least seconds before the device's "suit snapped" counts
			startReach = 30, -- a directed move waits until the body is this near its start (a cut's placing arrived)
			-- (nate's playtest 2026-11-21: "the jumps aren't landing properly") a move's landing (Fx.PrologueQte settle):
			-- a body more than `flat` studs to the side of its spot or `high` above or below the real surface there
			-- (looked for from `above` over the spot down to `below` under it) is set on that surface as it lands
			land = { flat = 4, high = 3, above = 14, below = 20 },
			-- gaps124 (nate 2026-12-18: the jump "wasnt jumping onto the proper locations", "like he was going through
			-- buildings"; Shared.PrologueCine.landSpot and clearArc): before each jump the landing is the real roof
			-- under the spot (within `match` studs of the route's height; else the nearest such spot on rings of `ring`
			-- studs, round a hut or a tank), and the arc is raised `raise` studs at a time (at most `raiseMax`) until
			-- the body's line between `samples` points along it passes no building; a raised arc takes longer by the
			-- square root of its height's growth, at most `slower` times
			path = { match = 4, ring = { 3, 6, 9 }, samples = 16, raise = 4, raiseMax = 36, slower = 1.6 },
			-- (EL 892, nate 2026-11-23: "the character just walks through walls") a directed run or arc never passes through
			-- a car, a barrier or a prop: the body rides up over anything solid under it, up to `lift` studs, rising at
			-- `rise` and settling at `fall` studs a second
			over = { lift = 9, rise = 60, fall = 30, look = 10 },
			slowMo = 0.35, -- the hero's clips run this slow on the device while a prompt waits (and on the big leap)
			fightWord = "FIGHT!", -- the handoff banner as the subway fight starts (control and the HUD come back)
		},
		-- The exposition before the creator (fix-flow, nate's playtest 2026-11-19: "The game should open with some
		-- sort of exposition that tells the player whats going on. get to the customization, then prologue"): a
		-- brand-new character's first thing is the comic page Config.Cinema.comic.pages[page] (Config.Cinema.scenes
		-- .intro; SKIP from `skipAfter` s, even the first time), then the creator, then the Ceremony prologue after
		-- PLAY (Shared.FlowPlan). The server opens the creator by itself if the device never answers in `timeout` s.
		-- gaps136 (nate 2026-12-19: "i like the comic book cutscenes in act 2. id prefer the opening use that instead of
		-- the cutscene with lodestar running from those bots. so that opening, then the cutscene with silas and ur
		-- character, character creator, qte, fight, then to open world"): `creatorAfter` is the Ceremony beat after
		-- which a brand-new hero's creator opens (Shared.FlowPlan ceremonyFirst; the prologue waits, then goes on
		-- from the next beat after PLAY); nil puts the creator back before the prologue.
		intro = { page = "intro", scene = "intro", skipAfter = 1.5, timeout = 60, creatorAfter = "scan" },
		-- The intro film (list-combat 2026-11-20, nate: a cold open "before anything else", then short in-engine
		-- cutscenes instead of the intro comic; Shared.IntroFilm, Fx.IntroFilm): played in the real city round the
		-- hero's spot, a tower within `reach` studs between minHeight and maxHeight tall and minWidth wide; the
		-- street `streetOut` studs off its face. `film = false` falls back to the comic page.
		film = {
			-- (nate's playtest 2026-11-21) the cold open's CAPELINE slam holds `hold` s, then fades and is gone in
			-- `out` s (outline too), before the world's exposition shots start
			titleHold = { hold = 1.2, out = 0.35 },
			-- (EL 824, nate 2026-11-22: "Pre-rendered video") the cold open's video (art/export/intro/ColdOpen.mp4 from
			-- art/blender/coldopen.py): 0 until nate's Roblox account is ID verified and the upload is approved;
			-- then Fx.IntroFilm plays it for the first coldOpen seconds and the in-engine cold open is the fallback
			video = 0,
			videoVolume = 1,
			on = false, -- gaps136: the opening is the comic page (Config.Cinema.comic.pages.intro), not this film
			seconds = 45,
			-- (gaps124, nate 2026-12-18 picked "faster, same order") the film plays only these spans of its 45 s, back
			-- to back (Shared.IntroFilm.cut): the 13 s cold open, the hunted runner and the drone's scan (3.5 s), the
			-- Spark waking in you and the flash into the creator (3.5 s): 20 s in all. Crane, his fakes and the two
			-- sides are met in the prologue itself. The captions and the scan's word for the short cut (source s).
			cut = {
				spans = { { 0, 13 }, { 13, 16.5 }, { 41.5, 45 } },
				captions = {
					{ t0 = 13.3, t1 = 16.3, text = "Powered people are being hunted.", from = "lore" },
					{ t0 = 41.6, t1 = 43.2, text = "Today the Spark woke in you.", from = "game" },
					{ t0 = 43.3, t1 = 44.9, text = "Nobody knows yet. So... who are you?", from = "game" },
				},
				words = { { t = 15.6, kind = "word", text = "SPARK DETECTED", actor = "runner" } },
			},
			reach = 320,
			minWidth = 24,
			minHeight = 60,
			maxHeight = 260,
			streetOut = 26,
			tries = 6,
			-- the Dread Syndicate on the tower's roof (a masked crook in earnable Syndicate pieces; DRAFT look for nate)
			syndicate = {
				gender = 1,
				build = 2,
				height = 4,
				skin = 3,
				hair = 22,
				colors = { 22, 15, 6 }, -- black, plum, lime
				pieces = {
					suit = "Rib Frame",
					back = "Tattered Cape",
					head = "Half Mask",
					hands = "Gloves",
					feet = "Tall Boots",
					emblem = "Moon",
					visage = "Man Face", -- Roblox catalog face
				},
				tints = {},
				mats = {},
			},
			you = 5, -- the crowd look (PrologueFx.cast "citizen") the you-in-the-crowd figure wears
			glow = { 255, 220, 90 }, -- the hero's trail and the spark's light
		},
		-- The Ceremony's choice (act1-choices, 2026-11-19; Config.Story.choices[choice]): `delay` s after the Spark
		-- fires (the shield pops, the shover flies) the moment freezes into a short camera beat with the choice card
		-- (Fx.PrologueFx, never during the rooftop quick-time prompts); a hero who has not picked in `wait` s moves
		-- on with the slot left open (a REPLAY asks again); `after` s after the pick the leap begins. A slot already
		-- picked (a replay) is not asked again.
		pick = { choice = 4, delay = 1.2, wait = 20, after = 3.5 },
		-- The prologue as a pre-rendered film (EL 831, nate 2026-11-23: "Pre-rendered video"; art/blender/prologue_film.py,
		-- Config.PrologueFilm's cues, Fx.PrologueVideo): `id` the uploaded video (0 until nate's Roblox account is ID
		-- verified and the upload is approved; the in-engine prologue plays until then). The device waits `load` s for
		-- it to load, else plays the in-engine prologue; a pick card waits `pickWait` s; the server caps the whole film
		-- at `maxSeconds` (taps and the card included), then moves on to the descent.
		video = { id = 0, volume = 1, load = 6, pickWait = 20, maxSeconds = 300 },
		suit = { pieceGap = 0.16 }, -- the suit snaps on piece by piece this fast
		entrance = { minD = 20, maxD = 80 }, -- the subway steps: open ground below the last roof
		-- the subway pocket: Config.Story.pockets index count + 1 (missions never take it), one lane per prologue
		subway = {
			lanes = 6,
			pitch = 64, -- lane centres this far apart
			width = 26,
			height = 24,
			-- (2026-12-18, nate picked the rail yard: "we should honestly take a new direction to the prologue anyway since
			-- it might be hard to fight in an enclosed space with the new camera") a shorter tunnel opens out into an open-air
			-- rail yard (was 300 to a 56-stud chamber under a ceiling)
			length = 170, -- start to the yard
			chamber = 60, -- the yard's width (x); its depth and walls are `yard`
			-- the rail yard at the tunnel's end: a deep cutting `depth` studs long with retaining walls `wall` studs high
			-- (city facades on their upper half) and open sky (a clear lid keeps a leaping or flying hero in), three
			-- tracks (x offsets, `gauge` between the rails; the middle one runs on from the tunnel), parked carriages and
			-- a box wagon for cover, a footbridge `bridge` studs up across it, signals, catenary masts, cabinets
			yard = {
				depth = 140,
				wall = 64,
				tracks = { -19, 0, 19 },
				gauge = 6,
				seg = 30, -- a track look's run
				apron = 16, -- the walkway past the buffer stops (the signal cabin stands on it)
				bridge = 26,
				mastEvery = 32,
				fly = 24, -- how high a flyer in the yard may climb (Skylance's room, OpeningPlan.chamber)
			},
			-- tunnel collapses (kid-proof, nate's playtest 2026-11-18): the tunnel caves in BEHIND the hero, never
			-- on them: a slab falls across the lane `at` studs in once the hero is `behind` studs past its far edge,
			-- so every run plays the same chase-by-rubble and nothing blocks or knocks the hero back
			collapses = {
				{ at = 45 },
				{ at = 90 },
				{ at = 135 },
			},
			behind = 6,
			slab = 10, -- studs deep
			rubble = 4, -- the pile left behind is this tall (it shuts the way back)
		},
		-- (nate's playtest 2026-11-21: "Skylance fight is very disappointing") a longer fight: more health (still
		-- ending at the face crack, half of it), a boss bar, and the telegraphed attacks below on top of its AI.
		-- lowHealth: the hero this low ends the fight early (the swarm); it was 0.3 and the script's hits would
		-- cut the fight short at that
		-- (2026-12-18, nate: yes to Skylance on the duel brain) `duel`: Shared.DuelBrain fights it like a player (moves,
		-- combos, blocks, dodges, its super); the boss script below keeps only its phase breaks and the drones
		fight = { fake = "Skylance", hpMult = 0.9, dmg = 0.3, lowHealth = 0.2, duel = true }, -- ends at the face crack
		-- the fight's boss script (Shared.FakeBoss): phase lines (health fractions; it cracks at 0.5), the first
		-- attack after `first` s, `gap` s between attacks by phase, a phase break's `breakFor` s untouchable plus
		-- `afterBreak` before the next attack; each attack's telegraph (`warn` s), size and damage (a fraction of
		-- the hero's max health; the prologue's floor never lets the hero fall)
		boss = {
			phases = { 0.84, 0.67 },
			first = 2.5,
			gap = { 1.6, 1.4, 1.1 }, -- after the opening (the dash's stuck or the cyclone's dizzy time)
			breakFor = 1.8,
			afterBreak = 0.8,
			drones = { phase = 2, kind = "SparkDrone", count = 2, dmg = 0.1 },
			attacks = {
				-- the dash stops `past` studs beyond the hero (at least `min`, at most `length`) and sticks: `stuck` s open
				dash = {
					length = 56,
					min = 18,
					past = 8,
					width = 8,
					warn = 1.0,
					warnFast = 0.75,
					hurt = 0.1,
					spread = 22,
					stuck = 2.4,
				},
				rain = { count = 4, spread = 11, r = 6, warn = 1.25, hurt = 0.08 },
				cyclone = { r = 15, warn = 1.1, hurt = 0.1, dizzy = 1.6 },
			},
			exposed = 1.5, -- hits in an opening deal 1.5 times
			-- each phase break's name card: Skylance's name with the phase's word, its line under it (DRAFT words)
			lines = {
				[2] = "You're quick. I'm QUICKER.",
				[3] = "Enough! Overdrive!",
			},
			cards = { [2] = "SPEAR RAIN", [3] = "OVERDRIVE" },
		},
		-- the Crane Troopers; in the subway each starts at least `margin` studs inside the fight chamber's walls
		swarm = { kind = "SparkDrone", count = 7, ring = 22, margin = 5, dmg = 0.12, lowHealth = 0.35 },
		reward = { level = 3, skillPoints = 1 }, -- level 3 and Flight, as the old opening paid
		next = 2, -- the hook: mission 2 (Safehouse, lore step 5) is what the Journal pins next
		-- the billboard for the last shot: a tall building's face toward the plaza
		billboard = { minH = 80, near = { 140, 380 }, size = { 70, 40 } },
		-- Lodestar (veteran Vigil hero; Patch calls him "Old Star"): a fixed look from earnable creator pieces
		lodestar = {
			name = "LODESTAR",
			title = "THE VIGIL",
			look = {
				gender = 1,
				build = 3,
				height = 5,
				skin = 4,
				hair = 19, -- silver
				colors = { 11, 19, 4 }, -- navy, silver, gold
				pieces = {
					suit = "Split Tone",
					back = "Classic Cape",
					hands = "Gloves",
					feet = "Tall Boots",
					emblem = "Star",
					beard = "Styled Beard Black", -- a Roblox catalog beard (gap-villains, 2026-11-19)
					shoulders = "Mantle",
					belt = "Utility Belt",
					visage = "Man Face", -- Roblox catalog face (picked for the character, 2026-11-19)
					hair = "Black Braid", -- Roblox catalog hair
				},
				tints = { back = { 11, 4, 0 } },
				mats = {},
			},
		},
		-- the voices are Config.Story.guides.speakers (lore step 6: one guide system for every line)
		-- subtitled lines by beat: `at` seconds into the beat
		lines = {
			-- (gaps124, nate 2026-12-18 picked "faster, same order": the ceremony 22 -> 12 s) Crane's speech in three lines
			-- of his own words, each up for its reading time; the 20 s intro film no longer shows his famous heroes, so
			-- he names them here
			ceremony = {
				{ at = 0.3, who = "crane", text = "Ten years ago, the Spark nearly tore this city apart." },
				{ at = 4.4, who = "crane", text = "Meet your heroes: Radiant! Bulwark! Skylance!" },
				{ at = 8.1, who = "crane", text = "With my scanners, no rogue Spark hurts you again." },
			},
			scan = {
				{ at = 0.4, who = "crane", text = "Scanners on, everyone. Big smiles!" },
				{ at = 3.6, who = "crane", text = "Well, well. It seems we have a guest. Officers?" },
			},
			run = {
				{
					at = 1,
					who = "crane",
					text = "Please remain calm! Crane Industries has this under control!",
				},
			},
			spark = {
				{
					at = 0.5,
					who = "crane",
					hero = "Officers! Get that rogue away from the child!",
					villain = "You see? A rogue Spark, attacking citizens! This is why we scan!",
				},
			},
			-- gaps140 (nate 2026-12-19: "i dont want any messages from patch until the prologue skylance boss is
			-- finished"): Patch first speaks once Skylance's face cracks (swarm) and introduces himself there; until then
			-- Crane taunts the hero over the city's screens and Skylance's speaker
			leap = {
				{ at = 1, who = "crane", text = "Skylance, fetch. I want that Spark in one piece." },
			},
			chase = {
				{
					at = 0.5,
					who = "crane",
					hero = "Shielding children now? Adorable. Skylance, bring them down.",
					villain = "Throwing my citizens around? Skylance, bring them down.",
				},
				{ at = 9, who = "crane", text = "Every screen in Brightharbor is watching you run, rookie." },
				{ at = 18, who = "crane", text = "Nowhere left to jump up there. Skylance, end it." },
			},
			suit = {
				{ at = 0.4, who = "crane", text = "A suit? How theatrical. Don't scratch it, Skylance." },
			},
			descend = {
				{
					at = 0.5,
					who = "crane",
					text = "The subway? Fine. No cameras down there to see you lose.",
				},
			},
			tunnel = {},
			fight = {
				{ at = 0.5, who = "crane", text = "Skylance has his orders, rookie. Hand over the Spark." },
			},
			swarm = {
				{
					at = 0.3,
					who = "patch",
					text = "Hey, you with the Spark! I'm Patch, I hacked your phone. His face... it's METAL!",
				},
				{
					at = 5,
					who = "patch",
					text = "Skylance is a FAKE! Bots incoming. Hang on, I'm calling Old Star!",
				},
			},
			rescue = {
				{
					at = 1.2,
					who = "lodestar",
					hero = "Easy, rookie. You fought like the Vigil. Let an old star take it from here.",
					villain = "Mean little Spark you've got. Crane wants it. Tonight, he doesn't get it.",
				},
				{ at = 6.6, who = "patch", text = "Old Star! I knew you'd come!" },
				{ at = 9.7, who = "lodestar", text = "Hold on tight. We're going underground." },
			},
			title = {}, -- (gaps153: Crane's tower shot is gone, and his line with it)
		},
		-- the scan's banner and the billboard (fixed text)
		detected = "SPARK DETECTED",
		slogan = "A SAFER CITY, ONE SPARK AT A TIME",
		brand = "CRANE INDUSTRIES",
		hall = "CRANE'S HERO HALL",
		-- the printed pictures (art/prologue/ads.py, uploaded Image ids; 0 = not uploaded: the fixed text above is
		-- drawn on the part instead): the Hall's banner behind the stage and the Crane Industries billboard ad
		art = { banner = 72802172729417, billboard = 96457001071583 },
	},

	-- Mission pockets: sealed 400 x 400 areas at y = 3,000 (no PvP, no world schedulers)
	pockets = { count = 7, size = 400, y = 3000, z = 1900, firstX = -1800, gap = 600, wall = 60 },

	-- The story's acts in play order (WP11, gap G14; Shared.StoryPlan reads them). Every mission and choice
	-- names its act. An act with soon = true is a locked row in the Journal ("Act 2: coming soon"): it has no
	-- missions, no choices and no story text, and nothing in it can be entered or pinned. Adding an act is
	-- data only: its missions go after the last act's (the next numbers, each with its own act; the save's
	-- mission bits hold saveRoom.missions), its choices take the next save slots (saveRoom.choices), the act's last
	-- mission names its ending in `ending` below, and its row here drops soon. No beats are written for acts
	-- 2 and 3: their story is nate's to decide (drafts only under "Proposals (NOT decided)" in the notes).
	acts = {
		{ num = 1 },
		{ num = 2 }, -- missions lane: Most Wanted and The Line (2026-11-20), missions 3 to 6 (2026-11-22, Everything Left 303)
		{ num = 3 }, -- missions lane: Become One, missions 13 to 18 (2026-11-22, Everything Left 304)
	},
	-- the only words a coming-soon act shows (its tab and its locked row)
	actText = { tab = "ACT %d", soon = "Act %d: coming soon", locked = "LOCKED" },
	-- the save's room (ProfileSchema repairs to it): mission first-clear bits and choice slots across all acts
	saveRoom = { missions = 24, choices = 24 }, -- choices 12 -> 24 for Act 3 (save v18, 2026-11-22)

	-- Act 1 (nate's lore, build plan step 5): minLevel and the order gate entry; first clears pay once. Levels,
	-- minutes and rewards are the old Act 1's at the same index, so pacing and totals do not move.
	-- the mission robot cap (nate 2026-11-23, Everything Left 881: "keep dying ... there are like 50 robots";
	-- Shared.MissionRules.waveRoom): at most `alive` of a run's wave robots up at once (+`perHero` for each hero past
	-- the first), a wave waits until `minRoom` fit, and every wave robot hits at `dmg` x (a superhero shrugs off
	-- small fry; a step's own dmg wins). dmg 0.7 -> 0.5 (missions lane 2026-11-23, EL 839, nate: the player "takes too
	-- much damage"): tests/hit_feel_test.luau's sim has a level-matched solo hero standing in a normal mission wave
	-- keep at least half its health (it kept 36% of it at 0.7 against drones, Sneak Bots and Brute Bots)
	waveCap = { alive = 6, perHero = 2, minRoom = 2, dmg = 0.5 },
	-- (polish pass 2026-11-23) a squad's robot never comes down closer than this to a member (MissionRules.ringSpot)
	spawnClear = 10,
	-- (polish pass 9) a chase runner eases off once every member is `far` studs behind, to `slow` of its speed at
	-- twice that (MissionRules.chaseSpeed): a phone hero on foot runs 20 a second, most runners 24, so one who only
	-- runs now stays about 33 studs behind (in reach of a ranged power) and a sprint or a leap closes in
	chaseLead = { far = 25, slow = 0.5 },
	-- (polish pass 36) a reach step one member finishes brings the rest of their side up beside its point under the
	-- fade when they are more than `far` studs from it or `below` under it (MissionRules.leftBehind): the climb up Crane
	-- Tower left a squadmate with no Flight at its foot for the hold and the Warden. NATE TO TUNE
	regroup = { far = 60, below = 20 },
	-- (polish pass) a defeat step's marker goes to its nearest robot once this few are left (MissionRules.markRobot)
	markLast = 3,
	-- (polish pass) a mission boss's floor strikes reach this high over the floor (a leap still gets hit)
	bossHitHeight = 18,
	-- the mission failsafes (missions lane QA, 2026-11-23; nate: missions are "glitchy", a hero without flight
	-- stuck under a boss, "I didn't know what to do"; Shared.MissionRules.outOfReach and stalled): every `every` s a
	-- step's robot that stands more than `high` studs over its floor (and no member flies), sinks `below` under it
	-- (fell through) or is more than `far` studs from every member, for `after` s running, comes back down beside
	-- the nearest member. A step with no progress (its count, a ring held, a hit on one of its robots) for `stall` s
	-- offers SKIP AHEAD to its members, once with a toast; a camera beat never (it ends on its clock). A member out
	-- of a sealed pocket (`lost` studs under its floor: a failed trip, a fall) is put back at its spawn.
	failsafe = {
		every = 1,
		high = 16,
		below = 12,
		far = 260,
		after = 8,
		stall = 150,
		-- (polish pass 36) a kind's own wait: an unanswered choice card offers SKIP AHEAD (the card to whoever
		-- presses it) after 45 s, not 150 (a squad stood waiting on a chooser who walked away). NATE TO TUNE
		stallBy = { choice = 45 },
		noSkip = { scene = true },
		lost = 150,
	},
	-- scene actors (missions lane 2026-11-23, nate's playtest: "the copy or radiant doesnt show up on the
	-- cutscenes but they show up after it ends"; Shared.StoryPlan.sceneActor and sceneBodies, MissionService): a
	-- camera beat whose focus is the spot a later step's fake, boss or evil twin spawns at (before the next scene or
	-- choice) has that very robot standing there from its first tick, held (no AI, no hits, untouchable) facing the
	-- party; the step adopts it. A person-style speaker with no body (`foes` have theirs; Lodestar where the beat
	-- sets `lodestar`) stands `beside` studs off the focus, or at a layout point named `<who>At`, and a talk step
	-- at that point keeps the same person. `comms`: [mission][stage] = { who = true }, a person who only calls in
	-- that beat (no body). Patch, the insider, June and the Chairman are radio, Crane a broadcast, by style.
	sceneActors = {
		foes = { radiant = true, bulwark = true, skylance = true, copy = true },
		comms = { [8] = { [9] = { lodestar = true } } }, -- The Line's end: "Come back to the safehouse"
		beside = 7,
		streamSeconds = 4, -- RequestStreamAroundAsync's wait for the focus at a beat's start
		-- a side quest finale's scene (SideQuestService): its villain is held for the scene's seconds plus this
		-- (the device waits for a quiet moment before it plays)
		sideQuestWait = 3,
	},
	missions = {
		{
			num = 1,
			act = 1, -- WP11: the act this mission belongs to (Config.Story.acts)
			id = "Ceremony",
			name = "The Ceremony",
			minLevel = 1,
			opening = true, -- the prologue (lore step 3), in the city and the subway pocket, not the board
			skillPoints = 1,
			blurb = "Crane's medal ceremony goes wrong. Your Spark wakes up.",
		},
		{
			num = 2,
			act = 1,
			id = "Safehouse",
			name = "Safehouse",
			minLevel = 3,
			layout = "dungeon",
			minutes = 8.5, -- missions lane: +0.5 for Lodestar's talk and the look round
			loot = "story",
			blurb = "Lodestar takes you underground. Patch is on the radio.",
			hero = {
				SAFEHOUSE_TUNNELS,
				{
					kind = "defeat",
					-- 2026-11-21 (nate died 6 times here): 2 Crane Troopers (was 3) and 2 Burglar Bots at 0.6x damage (0.4 from polish pass 9)
					squads = { { "SparkDrone", 2 }, { "BurglarBot", 2 } },
					dmg = 0.4, -- (polish pass 9: was 0.6, over the 0.5 default)
					room = 1,
					text = "Clear the scanner drones from the tunnel",
					radio = {
						{
							who = "patch",
							text = "Scanner drones! If they see your Spark, Crane sees it too. Knock them out!",
						},
					},
				},
				SAFEHOUSE_LESSON,
				SAFEHOUSE_GAUNTLET, -- (polish pass 9: the door 14 studs past its end was a step of its own, done as it began)
				SAFEHOUSE_OFFER,
				{ kind = "choice", choice = 5, text = "Tell Lodestar your real name?" },
				SAFEHOUSE_AFTER,
				SAFEHOUSE_TOUR,
			},
			villain = {
				SAFEHOUSE_TUNNELS,
				{
					kind = "break",
					points = 3,
					hits = 12,
					list = "relays",
					-- (polish pass 8: a scanner drone by each relay at the hero's damage share; the villain's first story
					-- mission had no robot to fight but the old turrets, the hero's four)
					guards = { "SparkDrone", 1 },
					dmg = 0.4, -- (polish pass 9: was 0.6, over the 0.5 default)
					text = "Smash Crane's scanner relays",
					radio = {
						{
							who = "patch",
							text = "Those relays feed Crane's scanners. Smash them and we all go dark.",
						},
					},
				},
				SAFEHOUSE_LESSON,
				SAFEHOUSE_GAUNTLET, -- (polish pass 9: the door 14 studs past its end was a step of its own, done as it began)
				SAFEHOUSE_OFFER,
				{ kind = "choice", choice = 5, text = "The Chairman's offer" },
				SAFEHOUSE_AFTER,
				SAFEHOUSE_TOUR,
			},
		},
		{
			num = 3,
			act = 1,
			id = "Framed",
			name = "Framed",
			minLevel = 4,
			layout = "bridge",
			minutes = 8.5, -- missions lane: +0.5 for the talk and filming the fake
			loot = "story",
			renown = 600,
			blurb = "Radiant wrecks a bridge and blames a real hero.",
			hero = {
				FRAMED_WITNESS,
				FRAMED_BRIDGE,
				{
					kind = "hold",
					points = 3,
					seconds = 10,
					radius = 12,
					waves = { { "SparkDrone", 3 }, { "SparkDrone", 3 }, { "BurglarBot", 2 } }, -- (was 4, 5, 3: EL 881)
					waveGap = 14,
					people = true, -- a person pinned under a girder at each ring (StoryFx; cosmetic)
					text = "Get the people off the bridge",
					radio = {
						{
							who = "patch",
							text = "People are stuck on the deck! Stand in each ring till they're safe.",
						},
					},
				},
				FRAMED_FAKE,
				FRAMED_FILM,
				FRAMED_PROOF,
				{ kind = "choice", choice = 1, text = "The bridge or the fake?" },
				{ kind = "branch", choice = 1 },
				FRAMED_NEWS,
			},
			villain = {
				FRAMED_LOOKOUT,
				FRAMED_BRIDGE,
				{
					kind = "break",
					points = 3,
					hits = 14,
					guards = { "Turret", 2 },
					look = "StoryVan", -- the armored trucks' look (Shared.StoryArtKit; cosmetic)
					text = "Loot the armored trucks in the chaos",
					radio = {
						{
							who = "patch",
							text = "Armored trucks, no drivers, total chaos. You didn't hear it from me.",
						},
					},
				},
				FRAMED_FAKE,
				FRAMED_CORE,
				FRAMED_PROOF,
				{ kind = "choice", choice = 1, text = "The data core or the cash?" },
				{ kind = "branch", choice = 1 },
				FRAMED_NEWS,
			},
			-- what each side's pick puts in at the branch (option 1, option 2)
			branches = {
				hero = {
					{
						kind = "break",
						points = 1,
						hits = 30,
						train = true,
						text = "Stop the runaway train before the gap",
						radio = {
							{
								who = "patch",
								text = "Runaway train heading for the gap! Hit it till it stops!",
							},
						},
					},
					{
						kind = "chase",
						enemy = "Radiant",
						fake = true,
						hops = 7,
						speed = 24,
						text = "Chase Radiant down",
						radio = {
							{
								who = "patch",
								text = "Radiant's running! Don't lose it over the towers!",
							},
						},
					},
				},
				villain = {
					{
						kind = "chase",
						enemy = "Radiant",
						fake = true,
						hops = 7,
						speed = 24,
						text = "Run Radiant down for its data core",
						radio = {
							{
								who = "patch",
								text = "Radiant's running off with that core. Run it down!",
							},
						},
					},
					{
						kind = "break",
						points = 1,
						hits = 30,
						at = "van",
						text = "Crack the armored cash van",
						radio = {
							{
								who = "patch",
								text = "Cash van, locked tight. Crack it before the real cops show up.",
							},
						},
					},
				},
			},
		},
		{
			num = 4,
			act = 1,
			id = "TheCopy",
			name = "The Copy",
			minLevel = 5,
			layout = "rooftops",
			minutes = 8, -- missions lane: +1 for the talk and the searches
			rep = 120, -- own-side reputation on the first clear
			blurb = "A fake copies your look and powers. Fight your evil twin.",
			hero = {
				COPY_GROCER,
				COPY_TRAIL,
				COPY_SCAN,
				{ kind = "branch", choice = 1 }, -- choices pass (2026-11-23): an earlier pick changes this mission (DRAFT lines): Framed's pick
				COPY_TWIN,
				{ kind = "choice", choice = 3, text = "Your twin's core" },
				COPY_AFTER,
			},
			villain = {
				COPY_FENCE,
				COPY_TRAIL,
				COPY_SCAN,
				{ kind = "branch", choice = 1 }, -- choices pass (2026-11-23): an earlier pick changes this mission (DRAFT lines): Framed's pick
				COPY_TWIN,
				{ kind = "choice", choice = 3, text = "Your twin's core" },
				COPY_AFTER,
			},
			-- choices pass (2026-11-23): Framed's pick (choice 1) comes back here. Saving the bridge or pulling the
			-- core leaves you a clear roof; chasing the fake or grabbing the cash brings a squad after you (DRAFT)
			branches = {
				hero = {
					{ kind = "none" }, -- the people you saved report your twin: nobody follows you
					{
						kind = "defeat",
						squads = { { "SparkDrone", 3 } },
						dmg = 0.4, -- (polish pass 9: was 0.6, over the 0.5 default)
						text = "Beat Radiant's drones that followed you",
						radio = {
							{
								who = "patch",
								text = "You chased Radiant, so its drones chased you. They followed you all the way here!",
							},
						},
					},
				},
				villain = {
					{ kind = "none" }, -- Radiant's core scrambles Crane's scanners: nobody follows you
					{
						kind = "defeat",
						squads = { { "BurglarBot", 2 }, { "SparkDrone", 1 } },
						dmg = 0.4, -- (polish pass 9: was 0.6, over the 0.5 default)
						text = "Beat the guards the van's tracker led in",
						radio = {
							{
								who = "patch",
								text = "That cash had a tracker in it! Crane's guards followed it straight to us!",
							},
						},
					},
				},
			},
		},
		{
			num = 5,
			act = 1,
			id = "TheSignal",
			name = "The Signal",
			minLevel = 6,
			layout = "tower",
			minutes = 11, -- missions lane: +1 for the talk and the searches
			loot = "story",
			blurb = "Take Crane's broadcast tower so the city sees the truth.",
			hero = {
				SIGNAL_SCANNERS,
				SIGNAL_CLIMB,
				SIGNAL_INSIDER,
				{ kind = "choice", choice = 2, text = "Trust the insider?" },
				{ kind = "branch", choice = 2 },
				{
					kind = "hold",
					points = 1,
					seconds = 20,
					radius = 10,
					at = "mast",
					waves = { { "SparkDrone", 3 }, { "BurglarBot", 3 } },
					waveGap = 12,
					text = "Guard Patch's uplink at the mast",
					radio = {
						{
							who = "patch",
							text = "I'm patching into the mast! Keep the bots off me for twenty seconds!",
						},
					},
				},
				SIGNAL_WARDEN,
				SIGNAL_UPLOAD,
				SIGNAL_ON_AIR,
			},
			villain = {
				SIGNAL_SCANNERS,
				SIGNAL_CLIMB,
				SIGNAL_INSIDER,
				{ kind = "choice", choice = 2, text = "The truth feed" },
				{ kind = "branch", choice = 2 },
				{
					kind = "hold",
					points = 1,
					seconds = 20,
					radius = 10,
					at = "relay",
					waves = { { "BurglarBot", 3 }, { "SparkDrone", 3 } },
					waveGap = 12,
					text = "Plant the Syndicate feed on the relay",
					radio = {
						{
							who = "patch",
							text = "Plant the feed on the relay and hold it. I'll make it look pretty.",
						},
					},
				},
				SIGNAL_WARDEN,
				SIGNAL_RANSOM,
				SIGNAL_ON_AIR,
			},
			branches = {
				hero = {
					{ kind = "none" }, -- trust: straight on
					{
						kind = "defeat",
						squads = { { "BurglarBot", 4 }, { "SparkDrone", 2 } },
						at = "top", -- on the tower's deck, where the party stands
						text = "Beat the guards her test tipped off",
						radio = {
							{
								who = "patch",
								text = "Testing her tipped off the guards! Told you it could be a trap!",
							},
						},
					},
				},
				villain = { { kind = "none" }, { kind = "none" } },
			},
		},
		{
			num = 6,
			act = 1,
			id = "Live",
			name = "Live",
			minLevel = 8,
			layout = "arena",
			minutes = 13, -- missions lane: +1 for the talk and the searches
			loot = "storyFinale",
			skillPoints = 1,
			finale = true,
			ending = "act1", -- the ending broadcast plays after it (Config.Story.ending)
			blurb = "Unmask a famous fake live on every screen in the city.",
			hero = {
				LIVE_PRODUCER,
				{ kind = "branch", choice = 2 }, -- choices pass (2026-11-23): an earlier pick changes this mission (DRAFT lines): The Signal's pick (the Vigil's plays out in The Signal itself)
				{
					kind = "hold",
					points = 3,
					seconds = 6,
					radius = 10,
					list = "cams",
					waves = { { "SparkDrone", 3 }, { "BurglarBot", 2 } },
					waveGap = 16,
					text = "Set up the cameras around the stage",
					radio = {
						{
							who = "patch",
							text = "Set the cameras on their marks. I need every angle of that stage!",
						},
						{
							who = "patch",
							side = "hero",
							when = { 1, 1 },
							text = "The producer saw your bridge rescue. The people you saved still phone in to her show!",
						},
						{
							who = "patch",
							side = "hero",
							when = { 1, 2 },
							text = "The producer loved your chase across the towers. She wants that energy on stage tonight.",
						},
					},
				},
				LIVE_EVENT,
				LIVE_FAKE,
				LIVE_UNMASKED,
				LIVE_BATTLE,
				{ kind = "choice", choice = 6, text = "The cameras are on you" },
				LIVE_AFTER,
			},
			villain = {
				LIVE_STAGEHAND,
				{ kind = "branch", choice = 2 }, -- choices pass (2026-11-23): an earlier pick changes this mission (DRAFT lines): The Signal's pick
				{
					kind = "break",
					points = 3,
					hits = 14,
					list = "screens",
					guards = { "Turret", 1 },
					text = "Hijack the stage screens",
					radio = {
						{
							who = "patch",
							text = "Hijack the stage screens. When Bulwark cracks, it's our show.",
						},
						{
							who = "patch",
							side = "villain",
							when = { 1, 1 },
							text = "Radiant's data core had these screens' codes in it. Hijacking just got easier!",
						},
						{
							who = "patch",
							side = "villain",
							when = { 1, 2 },
							text = "The cash from that van paid our stagehand. Money well spent. Hijack those screens!",
						},
					},
				},
				LIVE_EVENT,
				LIVE_FAKE,
				LIVE_UNMASKED,
				LIVE_BATTLE,
				{ kind = "choice", choice = 6, text = "Crane is still on air" },
				LIVE_AFTER,
			},
			-- choices pass (2026-11-23): The Signal's pick (choice 2) comes back for the Syndicate: a ransom makes
			-- Crane send guards backstage; a shared feed won the crowd. The Vigil's pick changes Live's lines (DRAFT)
			branches = {
				hero = { { kind = "none" }, { kind = "none" } },
				villain = {
					{ kind = "none" }, -- the feed you shared won the crowd: nobody comes backstage
					{
						kind = "defeat",
						squads = { { "BurglarBot", 2 }, { "SparkDrone", 2 } },
						dmg = 0.4, -- (polish pass 9: was 0.6, over the 0.5 default)
						text = "Beat Crane's guards hunting the crew",
						radio = {
							{
								who = "patch",
								text = "Crane paid your ransom and wants payback. His guards are backstage, looking for you!",
							},
						},
					},
				},
			},
		},
		-- Act 2, The Past (nate's lore; DRAFT lines): missions 1 and 2 first (nate 2026-11-20)
		{
			num = 7,
			act = 2,
			id = "MostWanted",
			name = "Most Wanted",
			minLevel = 9,
			layout = "station",
			minutes = 10,
			loot = "story",
			blurb = "The registration law is in force. Hunter squads sweep the city for Sparks.",
			hero = {
				WANTED_OPEN,
				WANTED_FAMILY,
				{
					kind = "carry",
					list = "people",
					points = 3,
					to = "truck",
					waves = { { "Interceptor", 2 }, { "Grappler", 1 } },
					waveGap = 18,
					text = "Get the family to the truck",
					radio = {
						{
							who = "patch",
							text = "Carry them to the truck one at a time. Hunters are closing in. Hurry!",
						},
						{
							who = "patch",
							side = "hero",
							when = { 4, 1 },
							text = "The kid you pulled clear at the Ceremony wanted to help tonight. I told her to stay home!",
						},
						{
							who = "patch",
							side = "hero",
							when = { 4, 2 },
							text = "That news crew you caught at the Ceremony is filming from the corner. Let the city see this!",
						},
					},
				},
				{ kind = "choice", choice = 7, text = "The tunnels or the roofs?" },
				{ kind = "branch", choice = 7 },
				WANTED_HUNTER,
				WANTED_AFTER,
			},
			villain = {
				WANTED_OPEN,
				WANTED_TIPOFF,
				{
					kind = "break",
					at = "van",
					points = 1,
					hits = 30,
					guards = { "ShieldBearer", 2 },
					text = "Break open the prison van",
					radio = {
						{
							who = "patch",
							text = "Prison van, armored and guarded. Crack it open before it gets away!",
						},
						{
							who = "patch",
							side = "villain",
							when = { 4, 1 },
							text = "Crane's still on TV about his stolen medal. Every guard on this van knows your work!",
						},
						{
							who = "patch",
							side = "villain",
							when = { 4, 2 },
							text = "My copy of that Ceremony keycard opens the van's back panel. Mostly. Hit it!",
						},
					},
				},
				{
					kind = "find",
					list = "cuffs",
					points = 3,
					seconds = 1.5,
					verb = "Break",
					object = "Spark cuffs",
					text = "Break the Sparks' cuffs",
					clues = {
						{ who = "freed", text = "You're not Vigil. Who ARE you? ...Never mind. Thank you." },
						{ who = "freed", text = "These cuffs drain your Spark. I could barely stand." },
						{ who = "freed", text = "Everyone's out. What happens to us now?" },
					},
				},
				{ kind = "choice", choice = 7, text = "The freed Sparks" },
				WANTED_HUNTER,
				WANTED_AFTER,
			},
			branches = {
				hero = {
					{
						kind = "defeat",
						squads = { { "SneakBot", 3 }, { "Grappler", 1 } },
						at = "tunnel",
						text = "Clear the hunters out of the tunnels",
						radio = {
							{
								who = "patch",
								text = "Slow and safe. Clear the tunnel and the families walk right through.",
							},
						},
					},
					{
						kind = "reach",
						at = "roofEnd",
						turrets = 3,
						text = "Lead the way over the roofs",
						radio = {
							{
								who = "patch",
								text = "Fast and risky! Scanner turrets on the roofs. Keep moving and they'll follow you!",
							},
						},
					},
				},
			},
		},
		{
			num = 8,
			act = 2,
			id = "TheLine",
			name = "The Line",
			minLevel = 10,
			layout = "factory",
			minutes = 11,
			loot = "story",
			renown = 800,
			blurb = "Patch traces fake parts to a Crane plant at the Docks.",
			hero = {
				LINE_OPEN,
				LINE_ALARMS,
				LINE_FILM,
				LINE_SKYLANCE,
				LINE_SEND,
				LINE_SCREEN,
				{ kind = "choice", choice = 8, text = "The copier line" },
				{ kind = "branch", choice = 8 },
				LINE_AFTER,
			},
			villain = {
				LINE_OPEN,
				LINE_ALARMS,
				LINE_CASING,
				LINE_SKYLANCE,
				LINE_CORE,
				LINE_SCREEN,
				{ kind = "choice", choice = 8, text = "The copier core" },
				{ kind = "branch", choice = 8 },
				LINE_AFTER,
			},
			branches = {
				hero = {
					{
						kind = "find",
						list = "charges",
						points = 3,
						seconds = 1.5,
						verb = "Plant",
						object = "Charge",
						text = "Plant charges on the copier line",
						clues = {
							{ who = "patch", text = "One charge on the line. Two more." },
							{ who = "patch", text = "Two. Don't stand too close to that one." },
							{ who = "patch", text = "Three! Get clear. Three, two, one..." },
						},
					},
					{ kind = "none" }, -- leave it running: Patch tracks every fake it builds
				},
				villain = { { kind = "none" }, { kind = "none" } },
			},
		},
		-- Act 2 missions 3 to 6 (Everything Left 303 and 307, 2026-11-22; DRAFT lines): The Archive, The Old Grounds,
		-- Confession and Stolen Light, the act's end
		{
			num = 9,
			act = 2,
			id = "TheArchive",
			name = "The Archive",
			minLevel = 11,
			layout = "archive",
			minutes = 12,
			loot = "story",
			blurb = "Break into Crane's private archive and find his sister's file.",
			hero = {
				ARCHIVE_OPEN,
				{ kind = "branch", choice = 8 }, -- (polish pass 10) The Line's pick changes this mission: a fight or none (DRAFT)
				{
					kind = "find",
					list = "scanners",
					points = 3,
					seconds = 1.5,
					verb = "Shut off",
					object = "Scanner post",
					text = "Shut off the archive's Spark scanners",
					waves = { { "SparkDrone", 2 }, { "BurglarBot", 1 } },
					waveGap = 18,
					clues = {
						{ who = "patch", text = "One down. The archive's half blind now." },
						{ who = "patch", text = "Two. The drones are getting suspicious. Quick." },
						{ who = "patch", text = "All three! Nothing in here can scan your Spark now." },
					},
				},
				{
					kind = "find",
					list = "stacks",
					points = 3,
					seconds = 2,
					verb = "Search",
					object = "Records stack",
					text = "Search the stacks for his sister's file",
					clues = {
						{ who = "patch", text = "Crane, Silas. Top of every class. Not it. Keep looking." },
						{
							who = "patch",
							text = "The very first Spark registry. The first name on it is... a Crane?",
						},
						{
							who = "patch",
							text = "Found it! Crane, Juniper. 'June'. Sealed by order of the Vigil.",
						},
					},
				},
				ARCHIVE_PAGE_ONE,
				{
					kind = "hold",
					points = 1,
					seconds = 30,
					radius = 14,
					at = "relay",
					waves = { { "SparkDrone", 2 }, { "Grappler", 1 }, { "Bomber", 1 } },
					waveGap = 11,
					text = "Guard Patch's relay while it decrypts",
					radio = {
						{
							who = "patch",
							text = "The rest is locked tight. My relay's cracking it. Stand in the ring and keep the bots off it!",
						},
						{
							who = "patch",
							side = "hero",
							when = { 2, 1 },
							text = "The insider from Crane Tower sent me the archive's codes. Trusting her keeps paying off!",
						},
						{
							who = "patch",
							side = "hero",
							when = { 2, 2 },
							text = "No codes from the insider. You tested her, she went quiet. We do it the hard way!",
						},
					},
				},
				ARCHIVE_KEEPER,
				ARCHIVE_PAGE_TWO,
				{ kind = "choice", choice = 9, text = "What do you do with June's file?" },
				ARCHIVE_AFTER,
			},
			villain = {
				ARCHIVE_OPEN,
				{ kind = "branch", choice = 8 }, -- (polish pass 10) The Line's pick changes this mission: a fight or none (DRAFT)
				{
					kind = "break",
					at = "door",
					points = 1,
					hits = 26,
					guards = { "ShieldBearer", 2 },
					text = "Crack the vault door's lock",
					radio = {
						{
							who = "patch",
							text = "Vault lock, Crane's very best. Hit it till it gives. Mind the shield bots.",
						},
						{
							who = "patch",
							side = "villain",
							when = { 2, 1 },
							text = "The feed you shared made you famous. Even the archive guards look nervous!",
						},
						{
							who = "patch",
							side = "villain",
							when = { 2, 2 },
							text = "Crane still hasn't paid your ransom. Let's take it out of his archive instead!",
						},
					},
				},
				{
					kind = "find",
					list = "stacks",
					points = 3,
					seconds = 2,
					verb = "Rifle through",
					object = "Records stack",
					text = "Rifle the stacks for leverage",
					clues = {
						{ who = "chairman", text = "Crane's tax files. Cute, but not why you're there." },
						{
							who = "chairman",
							text = "The first Spark registry, with a Crane on page one. Interesting.",
						},
						{
							who = "patch",
							text = "Crane, Juniper. 'June'. Sealed by the Vigil. The Chairman will love it.",
						},
					},
				},
				ARCHIVE_PAGE_ONE,
				{
					kind = "find",
					list = "drives",
					points = 3,
					seconds = 3,
					verb = "Copy",
					object = "Archive drive",
					text = "Copy June's file onto the archive drives",
					waves = { { "SparkDrone", 2 }, { "Bomber", 1 } },
					waveGap = 15,
					clues = {
						{ who = "chairman", text = "One copy. Keep going." },
						{
							who = "chairman",
							text = "Two. Crane can burn the originals now. It won't help him.",
						},
						{ who = "chairman", text = "Three copies. Now that is leverage." },
					},
				},
				ARCHIVE_KEEPER,
				ARCHIVE_PAGE_TWO,
				{ kind = "choice", choice = 9, text = "Who gets June's file?" },
				ARCHIVE_AFTER,
			},
			-- (polish pass 10, nate: "choices don't matter") The Line's pick (choice 8) comes back here, the Trust/Test
			-- way: blowing up the line leaves Crane only old scrap bots to guard his archive (a fight; leaving it running
			-- means Patch's trackers see them coming: none); selling the Chairman's core yourself means no Syndicate
			-- lookout on the door (a fight; handing it over: none). DRAFT lines.
			branches = {
				hero = {
					{
						kind = "defeat",
						squads = { { "BurglarBot", 3 } },
						dmg = 0.4,
						text = "Knock out Crane's old scrap bots",
						radio = {
							{
								who = "patch",
								text = "No more fakes off the line you blew up, so Crane's guarding this place with scrap bots!",
							},
						},
					},
					{ kind = "none" }, -- Patch's trackers in the line show where the archive's guards stand: none
				},
				villain = {
					{ kind = "none" }, -- the Chairman's lookout keeps the door
					{
						kind = "defeat",
						squads = { { "BurglarBot", 2 }, { "SparkDrone", 1 } },
						dmg = 0.4,
						text = "Beat the guards nobody warned you of",
						radio = {
							{
								who = "chairman",
								text = "You sold my core yourself, so my lookout stayed home tonight. Deal with the guards.",
							},
						},
					},
				},
			},
		},
		{
			num = 10,
			act = 2,
			id = "OldGrounds",
			name = "The Old Grounds",
			minLevel = 12,
			layout = "grounds",
			minutes = 12,
			loot = "story",
			renown = 900,
			blurb = "The Vigil's abandoned training grounds, where it happened.",
			hero = {
				GROUNDS_OPEN,
				GROUNDS_GATE,
				{
					kind = "find",
					list = "projectors",
					points = 3,
					seconds = 2,
					verb = "Play",
					object = "Hologram projector",
					text = "Follow the hologram replays in the ruins",
					waves = { { "SparkDrone", 2 }, { "Swarmer", 4 } },
					waveGap = 18,
					clues = {
						{
							who = "june",
							text = "(recording) Star! Watch this! I lit the whole yard up on my own!",
						},
						{
							who = "lodestar",
							text = "(recording) Good. Now again, twice as bright. A hero never stops at good.",
						},
						{
							who = "june",
							text = "(recording) My hands are shaking, Star. It feels too big today.",
						},
					},
				},
				GROUNDS_DRONE,
				GROUNDS_REPLAY,
				GROUNDS_DRILL,
				{ kind = "choice", choice = 10, text = "June's record" },
				{ kind = "branch", choice = 10 },
				GROUNDS_AFTER,
			},
			villain = {
				GROUNDS_OPEN,
				GROUNDS_GATE,
				{
					kind = "find",
					list = "caches",
					points = 3,
					seconds = 2,
					verb = "Crack",
					object = "Old Vigil locker",
					text = "Crack the Vigil lockers for Spark tech",
					waves = { { "SparkDrone", 2 }, { "Swarmer", 4 } },
					waveGap = 18,
					clues = {
						{
							who = "chairman",
							text = "Old Vigil gear. Training suits, Spark dampers. Worth a fortune.",
						},
						{
							who = "june",
							text = "(recording) Star! Watch this! I lit the whole yard up on my own!",
						},
						{ who = "patch", text = "A Spark damper with a name tag on it. 'J. Crane'. Huh." },
					},
				},
				GROUNDS_DRONE,
				GROUNDS_REPLAY,
				GROUNDS_DRILL,
				{ kind = "choice", choice = 10, text = "The old Spark tech" },
				{ kind = "branch", choice = 10 },
				GROUNDS_AFTER,
			},
			branches = {
				hero = {
					{
						kind = "hold",
						points = 1,
						seconds = 25,
						radius = 14,
						at = "ring",
						waves = { { "SparkDrone", 3 }, { "BurglarBot", 2 } },
						waveGap = 11,
						text = "Guard the projector while Patch saves it",
						radio = {
							{
								who = "patch",
								text = "Saving the whole recording. It's proof. Keep them off the projector!",
							},
						},
					},
					{
						kind = "break",
						at = "projector",
						points = 1,
						hits = 20,
						guards = { "BurglarBot", 2 },
						text = "Smash the projector core to stop robots",
						radio = {
							{
								who = "patch",
								text = "Shut it down. Smash the projector core and every robot here goes quiet.",
							},
						},
					},
				},
				villain = {
					{
						kind = "find",
						list = "tech",
						points = 3,
						seconds = 2,
						verb = "Load",
						object = "Spark tech crate",
						text = "Load the Spark tech for the Syndicate",
						waves = { { "SparkDrone", 2 } },
						waveGap = 16,
						clues = {
							{ who = "chairman", text = "One crate. Careful, it's older than you are." },
							{ who = "chairman", text = "Two. The Vigil kept good toys." },
							{ who = "chairman", text = "Three. Load it up and let's go." },
						},
					},
					{
						kind = "break",
						list = "tech",
						points = 3,
						hits = 8,
						text = "Wreck the Spark tech so Crane can't",
						radio = {
							{
								who = "patch",
								text = "Wreck it all. If you can't have it, neither can Crane.",
							},
						},
					},
				},
			},
		},
		{
			num = 11,
			act = 2,
			id = "Confession",
			name = "Confession",
			minLevel = 13,
			layout = "memorial",
			minutes = 11,
			loot = "story",
			blurb = "Lodestar asks to meet in the park. He has something to admit.",
			-- (polish pass 9) Crane's hunters cut in halfway through the confession, before the truth itself: the first
			-- fight came 58 s in, after two camera beats and the talk
			hero = {
				CONFESS_OPEN,
				CONFESS_TALK,
				{
					kind = "hold",
					points = 1,
					seconds = 25,
					radius = 14,
					at = "memorial",
					waves = { { "Interceptor", 2 }, { "Grappler", 1 }, { "BurglarBot", 2 } },
					waveGap = 11,
					text = "Shield Lodestar from Crane's hunters",
					radio = {
						{
							who = "lodestar",
							text = "They followed me here. Of course they did. Stay close and keep them off me.",
						},
						{
							who = "lodestar",
							side = "hero",
							when = { 5, 1 },
							text = "You trusted me with your real name once. Tonight you get the whole truth from me.",
						},
						{
							who = "lodestar",
							side = "hero",
							when = { 5, 2 },
							text = "You kept your name from me. After tonight you'll understand why I never blamed you.",
						},
					},
				},
				CONFESS_TRUTH,
				{
					kind = "carry",
					list = "visitors",
					points = 3,
					to = "gate",
					waves = { { "SparkDrone", 2 } },
					waveGap = 18,
					text = "Carry the park's visitors to the gate",
					radio = {
						{
							who = "patch",
							text = "People in the park! Carry them to the gate before the hunters scare them silly.",
						},
					},
				},
				CONFESS_DRONE,
				{ kind = "choice", choice = 11, text = "Lodestar" },
				CONFESS_AFTER,
			},
			villain = {
				CONFESS_OPEN,
				CONFESS_TALK,
				{
					kind = "defeat",
					squads = { { "Interceptor", 2 }, { "Grappler", 1 }, { "Bomber", 1 } },
					at = "memorial",
					text = "Run off the hunters after your leverage",
					radio = {
						{
							who = "chairman",
							text = "Crane's hunters want the old hero. He's worth more to us free. Drive them off.",
						},
					},
				},
				CONFESS_TRUTH,
				{
					kind = "find",
					list = "logs",
					points = 3,
					seconds = 1.5,
					verb = "Pull",
					object = "Hunter scanner log",
					text = "Pull scanner logs from wrecked hunters",
					clues = {
						{ who = "chairman", text = "A scanner log. Crane's hunting routes. Useful." },
						{ who = "chairman", text = "Two. Every Spark they're watching, on one list." },
						{ who = "patch", text = "Three. Crane's been tailing Old Star for weeks. Creepy." },
					},
				},
				CONFESS_DRONE,
				{ kind = "choice", choice = 11, text = "Lodestar's secret" },
				CONFESS_AFTER,
			},
		},
		{
			num = 12,
			act = 2,
			id = "StolenLight",
			name = "Stolen Light",
			minLevel = 14,
			layout = "arena",
			minutes = 13,
			loot = "storyFinale",
			finale = true,
			ending = "act2", -- the Act 2 ending broadcast plays after it (Config.Story.ending)
			blurb = "Crane tells the whole city the story on air. The crowd turns on the Vigil.",
			hero = {
				LIGHT_OPEN,
				{
					kind = "carry",
					list = "crowd",
					points = 3,
					to = "exit",
					waves = { { "ShieldBearer", 1 }, { "BurglarBot", 2 } },
					waveGap = 16,
					text = "Carry people out of the angry crowd",
					radio = {
						{
							who = "patch",
							text = "Riot bots are pushing into the crowd! Get people out to the side street!",
						},
						{
							who = "patch",
							side = "hero",
							when = { 9, 1 },
							text = "Old Star read June's file before Crane could say a word. Because you showed him first.",
						},
						{
							who = "patch",
							side = "hero",
							when = { 9, 2 },
							text = "Old Star is hearing about June's file on the news, like everyone. You never told him.",
						},
					},
				},
				{ kind = "choice", choice = 12, text = "Crane or the crowd?" },
				{ kind = "branch", choice = 12 },
				LIGHT_RIOT,
				LIGHT_AFTER,
				LIGHT_CLIFF,
			},
			villain = {
				LIGHT_OPEN,
				{
					-- (polish pass 9) the riot reaches the Chairman's runner by the stage: the villain side had the 29 s
					-- broadcast, a walk and the runner's talk before its first fight (58 s); the runner's news is now on
					-- the radio while you fight
					kind = "defeat",
					squads = { { "BurglarBot", 2 }, { "ShieldBearer", 1 } },
					at = "stagehand",
					dmg = 0.4,
					text = "Get the riot bots off the runner",
					radio = {
						{
							who = "lookout",
							text = "Crane's on every screen and his office is empty. Everyone's out here watching.",
						},
						{
							who = "lookout",
							text = "And the hunters grabbed one of ours in the riot. There's a cage by the pillars.",
						},
						{ who = "chairman", text = "Two jobs, one night. Pick one. Make it count." },
						{
							who = "chairman",
							side = "villain",
							when = { 9, 1 },
							text = "June's file is on my desk. Tonight Crane tells it himself. Let him waste it.",
						},
						{
							who = "chairman",
							side = "villain",
							when = { 9, 2 },
							text = "Keep your little copy of June's file safe. After tonight it's worth twice as much.",
						},
					},
				},
				{ kind = "choice", choice = 12, text = "The office or our own?" },
				{ kind = "branch", choice = 12 },
				LIGHT_RIOT,
				LIGHT_AFTER,
				LIGHT_CLIFF,
			},
			branches = {
				hero = {
					{
						kind = "chase",
						enemy = "Interceptor",
						hops = 6,
						speed = 26,
						text = "Chase Crane's getaway drone",
						radio = {
							{ who = "patch", text = "Crane's leaving in a drone! Over the plaza, go!" },
						},
					},
					{
						kind = "hold",
						list = "crowd",
						points = 3,
						seconds = 10,
						radius = 12,
						people = true,
						waves = { { "ShieldBearer", 1 }, { "SparkDrone", 3 }, { "BurglarBot", 2 } },
						waveGap = 12,
						text = "Shield the crowd from the riot bots",
						radio = {
							{
								who = "patch",
								text = "Stand in each ring and hold the riot back. Even if they boo you.",
							},
						},
					},
				},
				villain = {
					{
						kind = "find",
						list = "office",
						points = 3,
						seconds = 2,
						verb = "Search",
						object = "Crane's office",
						text = "Raid Crane's office during the broadcast",
						waves = { { "BurglarBot", 2 } },
						waveGap = 16,
						clues = {
							{ who = "chairman", text = "Crane's desk. Empty, except for a lab key card." },
							{
								who = "patch",
								text = "Lab plans. 'Project Stolen Light'. Spark cells... inside a person?",
							},
							{
								who = "chairman",
								text = "A lab on the edge of town. Crane isn't here at all. He's THERE.",
							},
						},
					},
					{
						kind = "break",
						at = "cage",
						points = 1,
						hits = 24,
						guards = { "ShieldBearer", 2 },
						text = "Free our member from the hunters' cage",
						radio = {
							{
								who = "chairman",
								text = "One of ours in a hunter cage. Nobody cages the Syndicate. Break it open.",
							},
						},
					},
				},
			},
		},
		-- Act 3, Become One (nate's lore "Act 3 draft", 2026-11-19; Everything Left 304, 2026-11-22). Levels 15 to 20
		{
			num = 13,
			act = 3,
			id = "Taken",
			name = "Taken",
			minLevel = 15,
			layout = "vault",
			minutes = 12,
			loot = "story",
			blurb = "Sparks are vanishing. Follow the drones to Crane's Spark Vault.",
			hero = {
				TAKEN_OPEN,
				TAKEN_DRONE,
				{
					kind = "carry",
					list = "pods",
					points = 3,
					to = "exit",
					waves = { { "SparkDrone", 2 }, { "BurglarBot", 1 } },
					waveGap = 16,
					text = "Carry the taken Sparks out of their pods",
					radio = {
						{
							who = "patch",
							text = "People in those pods! Carry them to the vault door. Gently. They're dizzy.",
						},
						{
							who = "patch",
							side = "hero",
							when = { 6, 1 },
							text = "They know your face from Live. Let them see it. They'll trust you faster.",
						},
						{
							who = "patch",
							side = "hero",
							when = { 6, 2 },
							text = "Dizzy prisoners and a masked stranger. Talk softly. They can't see who's carrying them.",
						},
					},
				},
				TAKEN_VAULT,
				{ kind = "choice", choice = 13, text = "The prisoners or the cells?" },
				{ kind = "branch", choice = 13 },
				TAKEN_COLLECTOR,
				TAKEN_AFTER,
			},
			villain = {
				TAKEN_OPEN,
				TAKEN_DRONE,
				{
					kind = "find",
					list = "racks",
					points = 3,
					seconds = 2,
					verb = "Pry open",
					object = "Spark cell rack",
					text = "Pry open the Spark cell racks",
					waves = { { "SparkDrone", 2 }, { "BurglarBot", 1 } },
					waveGap = 16,
					clues = {
						{
							who = "chairman",
							text = "Bottled Sparks, labelled and stacked. Crane is tidy, I'll give him that.",
						},
						{
							who = "chairman",
							text = "Two racks. A Spark like this could light Old Town for a month.",
						},
						{
							who = "patch",
							text = "Three. Some of these labels have Syndicate names on them. Ours.",
						},
					},
				},
				TAKEN_VAULT,
				{ kind = "choice", choice = 13, text = "The cells or our own?" },
				{ kind = "branch", choice = 13 },
				TAKEN_COLLECTOR,
				TAKEN_AFTER,
			},
			branches = {
				hero = {
					{
						kind = "hold",
						points = 1,
						seconds = 25,
						radius = 14,
						at = "exit",
						waves = { { "SparkDrone", 2 }, { "Grappler", 1 } },
						waveGap = 10,
						text = "Hold the vault door for the freed Sparks",
						radio = {
							{
								who = "patch",
								text = "Everyone's running for the door! Hold it open till the last one's out!",
							},
						},
					},
					{
						kind = "break",
						list = "racks",
						points = 3,
						hits = 10,
						text = "Smash the Spark cell racks to free them",
						radio = {
							{
								who = "patch",
								text = "Smash the racks! A freed Spark flies straight back to its person.",
							},
						},
					},
				},
				villain = {
					{
						kind = "find",
						list = "loads",
						points = 3,
						seconds = 2,
						verb = "Load",
						object = "Spark cell crate",
						text = "Load the Spark cells into the van",
						waves = { { "SparkDrone", 2 } },
						waveGap = 14,
						clues = {
							{ who = "chairman", text = "One crate. Handle with care, it hums." },
							{ who = "chairman", text = "Two. The van's getting heavy." },
							{ who = "chairman", text = "Three. Go, before Crane counts them." },
						},
					},
					{
						kind = "break",
						at = "pen",
						points = 1,
						hits = 24,
						guards = { "ShieldBearer", 2 },
						text = "Break our people out of the holding pen",
						radio = {
							{
								who = "chairman",
								text = "Syndicate members in a Crane pen. Unacceptable. Break it open.",
							},
						},
					},
				},
			},
		},
		{
			num = 14,
			act = 3,
			id = "UneasyTruce",
			name = "Uneasy Truce",
			-- (polish pass 29) Act 3's gates after nate's levels 10 to 15 card: one level a mission from 15 held a
			-- story-first hero 4 to 8 minutes at every gate (Act 3 16 -> 31 min, 40% of its Renown from incidents);
			-- 16 -> 15, Guardian Protocol 17 -> 16, Hero Hall 18 -> 17, The Core 19 -> 18, Become One stays 20
			-- (tests/first30_sim.luau stopStory: Act 3 25 min, the longest wait in it 5.5 min). NATE TO TUNE.
			minLevel = 15,
			layout = "rooftops",
			minutes = 12,
			loot = "story",
			-- (polish pass 8: its first-clear 900 Renown went to Hero Hall: this is Act 3's shortest mission, mostly
			-- talk and one fight, and the three-gatekeeper mission paid no extra)
			blurb = "Neither side can beat Crane alone. A truce on the rooftops.",
			-- (polish pass 9; nate: no more than about 45 s of scenes without a fight) Lodestar meets the hero by the
			-- spawn, Crane's hunters hit the meeting before the table and the drone that recorded the reveal flies off
			-- before Vanta's terms: 99 s to the hero's first fight was 42, the longest story stretch 50 -> 42. The
			-- camera beats keep their order (and their seen bits); both sides move together.
			hero = {
				TRUCE_OPEN,
				{ kind = "branch", choice = 13 }, -- choices pass (2026-11-23): an earlier pick changes this mission (DRAFT lines): Taken's pick
				{
					kind = "talk",
					at = "lodestarIn", -- (polish pass 9: by the spawn, on the way up; was on the meeting roof)
					who = "lodestar",
					npc = "lodestar",
					text = "Talk to Lodestar before the meeting",
					lines = {
						{
							who = "lodestar",
							text = "I know what the Syndicate is. Tonight that doesn't matter.",
						},
						{
							who = "lodestar",
							text = "Keep your hands where they can see them. And watch theirs.",
						},
						{
							who = "lodestar",
							text = "If this goes wrong, you get Patch out first. Promise me.",
						},
					},
				},
				TRUCE_HUNTERS,
				TRUCE_TABLE,
				TRUCE_MASK,
				TRUCE_DRONE,
				{
					kind = "talk",
					at = "vantaAt",
					who = "vanta",
					text = "Hear Duchess Vanta's terms",
					lines = {
						{
							who = "vanta",
							text = "My terms are simple. Crane goes down. What's his gets shared out after.",
						},
						{
							who = "vanta",
							text = "And the Vigil stops raiding my Opal Room. For the length of the truce.",
						},
					},
				},
				{ kind = "choice", choice = 14, text = "Patch's intel" },
				TRUCE_AFTER,
			},
			villain = {
				TRUCE_OPEN,
				{ kind = "branch", choice = 13 }, -- choices pass (2026-11-23): an earlier pick changes this mission (DRAFT lines): Taken's pick
				{
					kind = "find",
					list = "bugs",
					points = 3,
					seconds = 1.5,
					verb = "Sweep",
					object = "Rooftop vent",
					text = "Sweep the roofs for Crane's bugs",
					clues = {
						{ who = "chairman", text = "A Crane bug in the vent. Crush it. Quietly." },
						{
							who = "chairman",
							text = "Another one. He's been listening to Old Town for months.",
						},
						{ who = "patch", text = "Last one! Nobody hears this meeting but us." },
					},
				},
				TRUCE_HUNTERS,
				TRUCE_TABLE,
				TRUCE_MASK,
				TRUCE_DRONE,
				{
					kind = "talk",
					at = "vantaAt",
					who = "vanta",
					text = "Take your orders from Duchess Vanta",
					lines = {
						{
							who = "vanta",
							text = "Twenty years I gave orders from behind a mask. You earned the face.",
						},
						{
							who = "vanta",
							text = "The truce holds until Crane falls. After that, his tower is ours.",
						},
						{
							who = "vanta",
							side = "villain",
							when = { 5, 1 },
							text = "I picked you the day you took my deal in the tunnels. I never second-guess myself.",
						},
						{
							who = "vanta",
							side = "villain",
							when = { 5, 2 },
							text = "You demanded a bigger cut on your first day. I liked that. I still do.",
						},
					},
				},
				{ kind = "choice", choice = 14, text = "The truce" },
				TRUCE_AFTER,
			},
			-- choices pass (2026-11-23): Taken's pick (choice 13) comes back on the roofs: the people you freed
			-- keep watch, while Sparks set loose or cells stolen bring Crane's collectors after you (DRAFT)
			branches = {
				hero = {
					{ kind = "none" }, -- the prisoners you freed keep watch: no ambush
					{
						kind = "defeat",
						squads = { { "SparkDrone", 2 }, { "Interceptor", 1 } },
						dmg = 0.4, -- (polish pass 9: was 0.6, over the 0.5 default)
						text = "Beat the Collector drones that followed",
						radio = {
							{
								who = "patch",
								text = "The Sparks you set loose flew home, and the collectors followed them. Here!",
							},
						},
					},
				},
				villain = {
					{
						kind = "defeat",
						squads = { { "SparkDrone", 2 }, { "Interceptor", 1 } },
						dmg = 0.4, -- (polish pass 9: was 0.6, over the 0.5 default)
						text = "Beat the collectors after our cells",
						radio = {
							{
								who = "chairman",
								text = "Crane tracked his stolen cells to our roofs. Send his collectors home in pieces.",
							},
						},
					},
					{ kind = "none" }, -- the people you freed watch the stairs: no ambush
				},
			},
		},
		{
			num = 15,
			act = 3,
			id = "GuardianProtocol",
			name = "Guardian Protocol",
			minLevel = 16, -- (polish pass 29: was 17; see Uneasy Truce) NATE TO TUNE
			layout = "station",
			minutes = 13,
			loot = "story",
			blurb = "Crane wakes every fake in the city. Defend the streets.",
			hero = {
				GUARD_OPEN,
				GUARD_STREET,
				{ kind = "choice", choice = 15, text = "Who do you defend?" },
				{ kind = "branch", choice = 15 },
				{
					kind = "find",
					list = "relays",
					points = 3,
					seconds = 2,
					verb = "Plant",
					object = "Broadcast relay",
					text = "Plant proof uploaders on street relays",
					waves = { { "Interceptor", 2 }, { "BurglarBot", 1 } },
					waveGap = 15,
					clues = {
						{ who = "patch", text = "Uploader one is live. The copier line footage is queued." },
						{
							who = "patch",
							text = "Two. June's file is queued too. Old Star said yes. He's sure.",
						},
						{
							who = "patch",
							text = "Three! Every screen in the city is ours in thirty seconds.",
						},
					},
				},
				GUARD_MAST,
				GUARD_AFTER,
			},
			villain = {
				GUARD_OPEN,
				GUARD_STREET,
				{ kind = "choice", choice = 15, text = "The hideout or the loot?" },
				{ kind = "branch", choice = 15 },
				{
					kind = "find",
					list = "relays",
					points = 3,
					seconds = 2,
					verb = "Splice",
					object = "Broadcast relay",
					text = "Splice our mark into the street relays",
					waves = { { "Interceptor", 2 }, { "BurglarBot", 1 } },
					waveGap = 15,
					clues = {
						{
							who = "vanta",
							text = "One relay. When the city sees the truth, it sees our mark beside it.",
						},
						{ who = "vanta", text = "Two. Fear and gratitude. The same face, darling." },
						{
							who = "patch",
							text = "Three. The Syndicate's mark is in the feed. The Vigil won't notice. Probably.",
						},
					},
				},
				GUARD_MAST,
				GUARD_AFTER,
			},
			branches = {
				hero = {
					{
						kind = "hold",
						points = 1,
						seconds = 25,
						radius = 14,
						at = "hospital",
						waves = { { "Interceptor", 2 }, { "Grappler", 1 }, { "SparkDrone", 2 } },
						waveGap = 10,
						text = "Defend the hospital doors",
						radio = {
							{
								who = "patch",
								text = "The fakes are at the hospital doors! Stand in the ring and hold!",
							},
						},
					},
					{
						kind = "hold",
						points = 1,
						seconds = 25,
						radius = 14,
						at = "school",
						waves = { { "Interceptor", 2 }, { "Grappler", 1 }, { "SparkDrone", 2 } },
						waveGap = 10,
						text = "Defend the school gates",
						radio = {
							{
								who = "patch",
								text = "Kids at the school windows! Hold the gates. Nobody gets in.",
							},
						},
					},
				},
				villain = {
					{
						kind = "hold",
						points = 1,
						seconds = 25,
						radius = 14,
						at = "hideout",
						waves = { { "Interceptor", 2 }, { "Grappler", 1 }, { "SparkDrone", 2 } },
						waveGap = 10,
						text = "Defend the Syndicate hideout",
						radio = {
							{
								who = "vanta",
								text = "The fakes found our hideout. Hold the door. Nobody takes what's mine.",
							},
						},
					},
					{
						kind = "find",
						list = "shops",
						points = 3,
						seconds = 2,
						verb = "Empty",
						object = "Shop till",
						text = "Empty the tills while the fakes are busy",
						waves = { { "BurglarBot", 2 } },
						waveGap = 14,
						clues = {
							{ who = "vanta", text = "One till. Busy fakes make lazy guards." },
							{ who = "vanta", text = "Two. The whole street's looking the other way." },
							{ who = "vanta", text = "Three. Now go and look heroic for the cameras." },
						},
					},
				},
			},
		},
		{
			num = 16,
			act = 3,
			id = "HeroHall",
			name = "Hero Hall",
			minLevel = 17, -- (polish pass 29: was 18; see Uneasy Truce) NATE TO TUNE
			layout = "arena",
			minutes = 14,
			loot = "story",
			renown = 900, -- (polish pass 8: was Uneasy Truce's, the longer fight pays it)
			blurb = "Storm the tower. Radiant, Bulwark and Skylance guard the doors.",
			hero = {
				HALL_OPEN,
				HALL_RADIANT,
				{
					kind = "carry",
					list = "crowd",
					points = 3,
					to = "exit",
					waves = { { "SparkDrone", 2 } },
					waveGap = 16,
					text = "Get the Hall's staff out to safety",
					radio = {
						{
							who = "patch",
							text = "There are tour guides trapped on the plaza! Carry them to the side street.",
						},
						{
							who = "patch",
							side = "hero",
							when = { 12, 1 },
							text = "The staff saw you chase Crane's drone on the news. When you say run, they'll run!",
						},
						{
							who = "patch",
							side = "hero",
							when = { 12, 2 },
							text = "Some of these staff were in the crowd you shielded. One is waving at you. Carry them out!",
						},
					},
				},
				HALL_BULWARK,
				HALL_SKYLANCE,
				{ kind = "choice", choice = 16, text = "The gatekeepers' cores" },
				{ kind = "branch", choice = 16 },
				HALL_AFTER,
			},
			villain = {
				HALL_OPEN,
				HALL_RADIANT,
				{
					kind = "find",
					list = "office",
					points = 3,
					seconds = 2,
					verb = "Crack",
					object = "Security panel",
					text = "Crack Hero Hall's security codes",
					waves = { { "SparkDrone", 2 } },
					waveGap = 16,
					clues = {
						{
							who = "vanta",
							text = "One panel. Crane's codes are his birthday. Sentimental man.",
						},
						{ who = "vanta", text = "Two. The lifts answer to us now." },
						{
							who = "patch",
							text = "Three! Every door in Hero Hall just unlocked for the Syndicate.",
						},
					},
				},
				HALL_BULWARK,
				HALL_SKYLANCE,
				{ kind = "choice", choice = 16, text = "The gatekeepers" },
				{ kind = "branch", choice = 16 },
				HALL_AFTER,
			},
			branches = {
				hero = {
					{
						kind = "find",
						list = "cores",
						points = 3,
						seconds = 2,
						verb = "Pull out",
						object = "Gatekeeper core",
						text = "Pull the gatekeepers' cores out whole",
						clues = {
							{ who = "patch", text = "Radiant's core. Still warm. Careful." },
							{ who = "patch", text = "Bulwark's. Heavy. Like a bowling ball made of grumpy." },
							{
								who = "patch",
								text = "Skylance's. All three safe. No more fakes, but no more wrecking either.",
							},
						},
					},
					{
						kind = "break",
						list = "cores",
						points = 3,
						hits = 8,
						text = "Smash the gatekeepers' cores for good",
						radio = {
							{ who = "patch", text = "Smash the cores. Crane never rebuilds them again." },
						},
					},
				},
				villain = {
					{
						kind = "find",
						at = "gateThree",
						points = 1,
						seconds = 4,
						verb = "Reprogram",
						object = "Skylance's core",
						text = "Reprogram Skylance for the Syndicate",
						clues = {
							{
								who = "patch",
								text = "Done. Skylance answers to Duchess Vanta now. Creepy. Useful.",
							},
						},
					},
					{
						kind = "break",
						list = "cores",
						points = 3,
						hits = 8,
						text = "Melt the gatekeepers down for parts",
						radio = {
							{
								who = "vanta",
								text = "Strip them. Melt them. Crane's heroes, sold for scrap.",
							},
						},
					},
				},
			},
		},
		{
			num = 17,
			act = 3,
			id = "TheCore",
			name = "The Core",
			minLevel = 18, -- (polish pass 29: was 19; see Uneasy Truce) NATE TO TUNE
			layout = "core",
			minutes = 14,
			loot = "story",
			renown = 900,
			blurb = "Climb to the core of the tower. Lodestar makes his last call.",
			hero = {
				CORE_OPEN,
				{
					kind = "break",
					list = "conduits",
					points = 3,
					hits = 14,
					guards = { "BurglarBot", 1 },
					text = "Cut the Spark conduits feeding the core",
					radio = {
						{
							who = "patch",
							text = "Three conduits pump Sparks into the core. Cut them and it starves!",
						},
						{
							who = "patch",
							side = "hero",
							when = { 13, 1 },
							text = "The prisoners you freed are calling in. They know exactly where these conduits run!",
						},
						{
							who = "patch",
							side = "hero",
							when = { 13, 2 },
							text = "Those cell racks you smashed? Crane rebuilt them as conduits. Cut them again!",
						},
					},
				},
				CORE_HOLD,
				CORE_SHIELD,
				CORE_GUARDS, -- (polish pass 9: after the shield fails, so Lodestar's last call is not 70 s of camera beats)
				CORE_SACRIFICE,
				CORE_PAGE,
				{ kind = "choice", choice = 17, text = "Lodestar's star" },
				{ kind = "branch", choice = 17 },
				CORE_AFTER,
			},
			villain = {
				CORE_OPEN,
				{
					kind = "find",
					list = "taps",
					points = 3,
					seconds = 2,
					verb = "Siphon",
					object = "Conduit valve",
					text = "Siphon Sparks off the core's conduits",
					waves = { { "SparkDrone", 2 } },
					waveGap = 14,
					clues = {
						{ who = "vanta", text = "One valve. A little off the top never hurt anyone." },
						{ who = "vanta", text = "Two. The core is flickering. Good." },
						{
							who = "patch",
							text = "Three. The core's running on fumes. Now we just have to get to it.",
						},
					},
				},
				CORE_HOLD,
				CORE_SHIELD,
				CORE_GUARDS, -- (polish pass 9: after the shield fails, so Lodestar's last call is not 70 s of camera beats)
				CORE_SACRIFICE,
				CORE_PAGE,
				{ kind = "choice", choice = 17, text = "The loose Spark" },
				{ kind = "branch", choice = 17 },
				CORE_AFTER,
			},
			branches = {
				hero = {
					{
						kind = "find",
						at = "emblem",
						points = 1,
						seconds = 2,
						verb = "Take",
						object = "Lodestar's star emblem",
						text = "Take Lodestar's star emblem",
						clues = { { who = "patch", text = "It's still warm. Like he's still holding it." } },
					},
					{
						kind = "find",
						at = "emblem",
						points = 1,
						seconds = 2,
						verb = "Kneel by",
						object = "Lodestar's star emblem",
						text = "Leave Lodestar's star where he stood",
						clues = { { who = "patch", text = "Rest, Old Star. We've got it from here." } },
					},
				},
				villain = {
					{
						kind = "find",
						at = "spark",
						points = 1,
						seconds = 1.5,
						verb = "Snatch",
						object = "Loose stolen Spark",
						text = "Snatch a stolen Spark as the core breaks",
						clues = { { who = "vanta", text = "Got it. Pocket it before anyone sees." } },
					},
					{
						kind = "find",
						at = "spark",
						points = 1,
						seconds = 1.5,
						verb = "Let go of",
						object = "Loose stolen Spark",
						text = "Let the loose Spark fly home",
						clues = { { who = "patch", text = "There it goes. Back to whoever it belongs to." } },
					},
				},
			},
		},
		{
			num = 18,
			act = 3,
			id = "BecomeOne",
			name = "Become One",
			minLevel = 20,
			layout = "core",
			minutes = 15,
			loot = "storyFinale",
			finale = true,
			-- each side's own ending broadcast (Config.Story.ending; StoryPlan.ending reads the side)
			ending = { hero = "act3", villain = "act3s" },
			blurb = "The final fight: Silas Crane in a body made of stolen powers.",
			hero = {
				ONE_OPEN,
				{
					kind = "carry",
					list = "captives",
					points = 3,
					to = "exit",
					waves = { { "SparkDrone", 2 } },
					waveGap = 14,
					text = "Carry the last Sparks off the summit",
					radio = {
						{
							who = "patch",
							text = "Three people still strapped to his machines! Get them to the lift before the fight!",
						},
						{
							who = "patch",
							side = "hero",
							when = { 15, 1 },
							text = "The nurses from the hospital you held are waiting at the lift. Get them there!",
						},
						{
							who = "patch",
							side = "hero",
							when = { 15, 2 },
							text = "The kids from the school you held are watching on every screen. Show them how it's done!",
						},
					},
				},
				ONE_CRANE,
				ONE_FALL,
				{ kind = "choice", choice = 18, text = "June's last message" },
				ONE_VIGIL,
				ONE_LAST,
			},
			villain = {
				ONE_OPEN,
				{
					kind = "find",
					list = "consoles",
					points = 3,
					seconds = 2,
					verb = "Hack",
					object = "Tower console",
					text = "Lock Crane Tower's systems to us",
					waves = { { "SparkDrone", 2 } },
					waveGap = 14,
					clues = {
						{ who = "vanta", text = "The lifts. Ours." },
						{ who = "vanta", text = "The screens. Ours." },
						{ who = "vanta", text = "The Spark Vault's door. Ours. Now let's give it a tenant." },
					},
				},
				ONE_CRANE,
				ONE_FALL,
				{ kind = "choice", choice = 18, text = "The name on the tower" },
				ONE_SYNDICATE,
				ONE_LAST,
			},
		},
	},

	-- Choices (nate's lore: one per side in every Act 1 mission; Framed, The Signal and The Copy first, then The
	-- Ceremony, Safehouse and Live, act1-choices 2026-11-19). Each side has its own two options; the first three
	-- grant 2 Skill Points once (the later three none). An option records its story flag and pays reputation,
	-- and a few add a cosmetic (the Echo Drone, the crackling arena) or a title or Credits (`reward`): nothing
	-- that changes stats. The choice number is the save slot, kept from the old Act 1 so older picks keep their
	-- meaning (1 the first mission choice, 2 the trust test, 3 the robot core; 4 to 6 the new ones).
	-- choices pass (nate's playtest 2026-11-23: "the choices dont even matter either"): every option also has
	-- `result` (the consequence card right after the pick: what you chose and what it caused) and `later` (each
	-- payoff, { mission, ending?, text }: the Journal's YOUR CHOICES list shows its text once that mission is
	-- cleared, and the mission's result card names the first one). StoryPlan.validate checks every `later` is
	-- real: a `when` line for that pick in that mission's scenes (or the named ending broadcast), or a branch of
	-- this choice there that plays differently by option. All of it DRAFT text for nate to approve.
	choices = {
		{
			num = 1,
			act = 1, -- WP11: the act this choice belongs to (Config.Story.acts)
			mission = 3,
			skillPoints = 2,
			hero = {
				{
					label = "Save the Bridge",
					flag = "bridgeSaved",
					result = "The bridge held, and everyone on it got home.",
					later = {
						{ mission = 3, text = "You stopped the runaway train before the gap." },
						{
							mission = 4,
							text = "The people you saved reported your twin. Nobody followed you.",
						},
						{ mission = 6, text = "The bridge people still call Live's producer about you." },
					},
					rep = { "city", 100 },
				},
				{
					label = "Chase the Fake",
					flag = "fakeChased",
					result = "You ran Radiant down. The bridge was left to the train.",
					later = {
						{ mission = 3, text = "You chased Radiant across the towers." },
						{ mission = 4, text = "Radiant's drones followed you into The Copy." },
						{ mission = 6, text = "Live's producer wanted your fake chase on stage." },
					},
					rep = { "side", 100 },
				},
			},
			villain = {
				{
					label = "Grab the Data Core",
					flag = "coreStolen",
					result = "Radiant's data core is yours. Crane's fakes have a weak spot.",
					later = {
						{ mission = 3, text = "You ran Radiant down and ripped out its core." },
						{ mission = 4, text = "The core scrambled Crane's scanners. Nobody followed you." },
						{ mission = 6, text = "Radiant's core held the Live stage screens' codes." },
					},
					rep = { "side", 100 },
				},
				{
					label = "Grab the Cash",
					flag = "cashGrabbed",
					result = "The cash is yours. So is the tracker hidden in it.",
					later = {
						{ mission = 3, text = "You cracked the armored cash van." },
						{ mission = 4, text = "The van's tracker led Crane's guards to you in The Copy." },
						{ mission = 6, text = "The van's cash paid the stagehand at Live." },
					},
					rep = { "side", 100 },
				},
			},
		},
		{
			num = 2,
			act = 1,
			mission = 5,
			skillPoints = 2,
			hero = {
				{
					label = "Trust Her",
					flag = "insiderTrusted",
					result = "You trusted the insider. She kept the mast quiet for you.",
					later = {
						{ mission = 5, text = "Trusting her: no guards on the deck." },
						{ mission = 6, text = "The insider sent Live's producer your way." },
						{ mission = 9, text = "The Signal's insider sent the archive's codes." },
					},
					rep = { "side", 100 },
				},
				{
					label = "Test Her",
					flag = "insiderTested",
					result = "You tested her, and the tower's guards came running.",
					later = {
						{ mission = 5, text = "Testing her tipped off the guards." },
						{ mission = 6, text = "The insider stopped answering Patch's calls." },
						{ mission = 9, text = "No codes from the insider you tested: the hard way." },
					},
					rep = { "city", 100 },
				},
			},
			villain = {
				{
					label = "Share the Feed",
					flag = "feedShared",
					result = "You gave the truth feed to the whole city for free.",
					later = {
						{
							mission = 6,
							text = "The shared feed won the crowd. Nobody came backstage at Live.",
						},
						{ mission = 9, text = "The shared feed made the archive guards nervous." },
					},
					rep = { "city", 100 },
				},
				{
					label = "Hold It for Ransom",
					flag = "feedRansomed",
					result = "You held the feed for ransom. Crane paid, and he is furious.",
					later = {
						{
							mission = 6,
							text = "Crane sent guards backstage at Live to hunt the ransom crew.",
						},
						{ mission = 9, text = "Crane never paid the ransom: you raided his archive." },
					},
					rep = { "side", 100 },
				},
			},
		},
		{
			num = 3,
			act = 1,
			mission = 4,
			skillPoints = 2,
			hero = {
				{
					label = "Spare the Core",
					flag = "twinStudied",
					result = "You spared your twin's core. Patch is studying it.",
					later = {
						{ mission = 5, text = "The twin's core showed Patch the tower's signal path." },
						{ mission = 8, text = "Your twin's core taught Patch how Skylance moves." },
					},
					rep = { "side", 100 },
				},
				{
					label = "Destroy It",
					flag = "twinDestroyed",
					result = "Your twin is scrap. Its sparks still crackle around you.",
					later = {
						{ mission = 5, text = "No more copies of you: Patch confirmed it." },
						{ mission = 8, text = "With your twin gone, Crane rebuilt Skylance instead." },
					},
					rep = { "city", 100 },
					arena = true,
				}, -- Live's
				-- arena pillars crackle (a cosmetic arena effect)
			},
			villain = {
				{
					label = "Reprogram It",
					flag = "twinMinion",
					result = "Your twin's core is now a little drone that follows you.",
					later = {
						{ mission = 5, text = "Your Echo Drone cracked the tower's door codes." },
						{ mission = 8, text = "Your Echo Drone buzzed at Skylance in the plant." },
					},
					rep = { "side", 100 },
					perk = "NullEcho",
				}, -- the
				-- twin's core as a little drone minion (cosmetic)
				{
					label = "Sell It",
					flag = "twinSold",
					result = "You sold your twin's core. Someone out there owns your face.",
					later = {
						{ mission = 5, text = "The buyer paid up. A rich man keeps your face in a box." },
						{ mission = 8, text = "Your twin's buyer wanted Skylance for the collection." },
					},
					rep = { "side", 100 },
				},
			},
		},
		-- act1-choices (nate, 2026-11-19: "every mission should get a choice, for act 1 too"; the lore doc's
		-- "Story choices draft" rows 1-1, 1-2 and 1-6, approved as written). Save slots 4 to 6 (old saves read 0,
		-- "not yet": nothing they picked moves). Each option changes lines (`say`: said right after the pick, and
		-- the scenes' `when` lines), pays reputation (one option of each side's pair pays the side's own track and
		-- the other City Reputation, so Act 1's least own-side total and the rank pace stay put; the Vigil's
		-- Safehouse pair both pay Trust) and a reward that is a title or Credits only: no Skill Points, nothing
		-- that changes stats (Act 1 still grants 8 Skill Points). The rewards and amounts are Claude's (the doc
		-- names none), for nate to approve.
		{
			num = 4,
			act = 1,
			mission = 1, -- The Ceremony: asked in the prologue's spark beat, right after the Spark fires
			skillPoints = 0,
			hero = {
				{
					label = "Pull the Kid Clear",
					flag = "kidPulled",
					result = "The kid is safe, but Crane told the city you grabbed her.",
					later = {
						{
							mission = 2,
							text = "Lodestar found the kid you saved. She tells everyone about you.",
						},
						{ mission = 7, text = "The kid from the Ceremony wanted to help at Most Wanted." },
					},
					rep = { "side", 60 },
					reward = { title = "First Save" },
					say = {
						{ who = "crane", text = "That rogue just grabbed a child! Officers, stop them!" },
					},
				},
				{
					label = "Catch the News Crew",
					flag = "crewCaught",
					result = "You saved the news crew, live. The city saw the real you.",
					later = {
						{ mission = 2, text = "The crew's footage put you on every channel." },
						{ mission = 7, text = "The crew you caught filmed your Most Wanted rescue." },
					},
					rep = { "city", 60 }, -- saved on camera: the city saw it
					reward = { credits = 100 },
					say = {
						{ who = "crane", text = "Cut the cameras! Cut the feed! Officers, get that rogue!" },
					},
				},
			},
			villain = {
				{
					label = "Grab the Medal",
					flag = "medalGrabbed",
					result = "Crane's medal is yours, and the whole Hall saw you take it.",
					later = {
						{ mission = 2, text = "The stolen medal made the news. The Syndicate noticed." },
						{ mission = 7, text = "Crane's stolen medal made the prison van guards jumpy." },
					},
					rep = { "side", 60 },
					reward = { title = "Medal Snatcher" },
					say = { { who = "crane", text = "My medal! That rogue is a thief too! Officers!" } },
				},
				{
					label = "Grab the Keycard",
					flag = "keycardGrabbed",
					result = "Crane's keycard is yours. To the crowd you're just one more victim.",
					later = {
						{
							mission = 2,
							text = "Patch copied the keycard: Crane's service doors open for you.",
						},
						{ mission = 7, text = "The keycard copy from the Ceremony opened the prison van." },
					},
					rep = { "city", 40 }, -- quiet work: to the crowd you are one more of Crane's scanner victims
					reward = { credits = 150 },
					say = {
						{ who = "crane", text = "Guards! Where is your keycard? Lock the Hall down, now!" },
					},
				},
			},
		},
		{
			num = 5,
			act = 1,
			mission = 2, -- Safehouse: after the offer scene
			skillPoints = 0,
			hero = {
				{
					label = "Tell Your Real Name",
					flag = "nameTold",
					result = "Lodestar knows your real name, and swore to keep it safe.",
					later = {
						{ mission = 3, text = "Lodestar kept your name off every file." },
						{ mission = 11, text = "Lodestar remembered you trusted him with your name." },
					},
					rep = { "side", 100 },
					reward = { title = "True Name" },
				},
				{
					label = "Keep It Secret",
					flag = "nameKept",
					result = "Your name stays secret, even from your friends.",
					later = {
						{ mission = 3, text = "No name, no file: Crane's scanners know nothing." },
						{ mission = 11, text = "Lodestar understood why you kept your name." },
					},
					rep = { "side", 50 },
					reward = { credits = 150 },
				},
			},
			villain = {
				{
					label = "Take the Deal",
					flag = "dealTaken",
					result = "You work for the Chairman now, and he hides your face.",
					later = {
						{ mission = 3, text = "The Chairman kept your face off Crane's news." },
						{ mission = 14, text = "Vanta picked you the day you took her deal." },
					},
					rep = { "city", 50 }, -- the Chairman's people keep your face off Crane's news
					reward = { title = "Chairman's Pick" },
				},
				{
					label = "Demand a Bigger Cut",
					flag = "cutDemanded",
					result = "A bigger cut, and the Chairman is watching you closely.",
					later = {
						{ mission = 3, text = "The Chairman made you earn your bigger cut." },
						{ mission = 14, text = "Vanta still liked the bigger cut you demanded." },
					},
					rep = { "side", 100 },
					reward = { credits = 250 },
				},
			},
		},
		{
			num = 6,
			act = 1,
			mission = 6, -- Live: after Bulwark's battle form falls, still on every screen
			skillPoints = 0,
			hero = {
				{
					label = "Show Your Face",
					flag = "faceShown",
					result = "The whole city saw your real face. You're a person, not a robot.",
					later = {
						{
							mission = 6,
							ending = "act1",
							text = "Crane's news says every scanner has your face.",
						},
						{ mission = 7, text = "Strangers thank Patch for you. The hunters noticed too." },
						{ mission = 13, text = "The taken Sparks knew your face from Live." },
					},
					rep = { "city", 150 }, -- proof you're real, live
					reward = { title = "Face of Hope" },
				},
				{
					label = "Keep the Mask On",
					flag = "maskKept",
					result = "Your mask stayed on. The city saw the robot fall, not you.",
					later = {
						{
							mission = 6,
							ending = "act1",
							text = "Crane's news asks what your mask is hiding.",
						},
						{ mission = 7, text = "Your mask kept you off the hunters' list." },
						{ mission = 13, text = "You carried the dizzy prisoners out behind your mask." },
					},
					rep = { "side", 100 },
					reward = { credits = 250 },
				},
			},
			villain = {
				{
					label = "Threaten Crane",
					flag = "craneThreatened",
					result = "You threatened Crane, live, on every screen.",
					later = {
						{ mission = 6, ending = "act1", text = "Crane answered your threat on the news." },
						{ mission = 7, text = "New Syndicate recruits ask for you by name." },
						{ mission = 13, text = "Crane still flinched at your Live threat in Taken." },
					},
					rep = { "side", 150 },
					reward = { title = "Prime Time Threat" },
				},
				{
					label = "Sell the Footage",
					flag = "footageSold",
					result = "You sold the footage. Every channel replays Bulwark's fall.",
					later = {
						{
							mission = 6,
							ending = "act1",
							text = "Crane swore on the news to find the seller.",
						},
						{ mission = 7, text = "The Chairman wants his share of the footage money." },
						{ mission = 13, text = "Crane was still hunting the footage seller in Taken." },
					},
					rep = { "city", 50 }, -- the buyer airs it: the city sees Bulwark fall again
					reward = { credits = 400 },
				},
			},
		},
		-- Act 2 (nate's lore "Story choices draft", rows 2-1 and 2-2; DRAFT rewards: reputation only)
		{
			num = 7,
			act = 2,
			mission = 7,
			skillPoints = 0, -- as Act 1's last three (act1-choices): reputation, no points
			hero = {
				{
					label = "Through the Tunnels",
					flag = "tunnelsTaken",
					result = "Through the tunnels, slow and safe. Every family made it.",
					later = {
						{ mission = 7, text = "You cleared the hunters out of the tunnels." },
						{ mission = 8, text = "A tunnel family drew Patch a map of the Crane plant." },
						{ mission = 10, text = "The tunnel family showed Patch a way into the Old Grounds." },
					},
					rep = { "side", 100 },
				},
				{
					label = "Across the Roofs",
					flag = "roofsTaken",
					result = "Over the roofs, fast and loud. Everyone made it. Barely.",
					later = {
						{ mission = 7, text = "You led the families over the turret roofs." },
						{ mission = 8, text = "Your roof run put the plant's guards on alert." },
						{ mission = 10, text = "Your roof run put extra bots on the Old Grounds' gate." },
					},
					rep = { "city", 100 },
				},
			},
			villain = {
				{
					label = "Recruit Them",
					flag = "sparksRecruited",
					result = "The freed Sparks joined the Syndicate.",
					later = {
						{ mission = 8, text = "Your recruits kept watch outside the Crane plant." },
						{ mission = 10, text = "Your recruits held the road at the Old Grounds." },
					},
					rep = { "side", 100 },
				},
				{
					label = "Let Them Go, Owing You",
					flag = "sparksOwe",
					result = "The freed Sparks walked free, owing you a favour.",
					later = {
						{ mission = 8, text = "A Spark who owed you left the plant's side door open." },
						{ mission = 10, text = "A Spark who owed you told the Syndicate about the gate." },
					},
					rep = { "city", 100 },
				},
			},
		},
		{
			num = 8,
			act = 2,
			mission = 8,
			skillPoints = 0,
			hero = {
				{
					label = "Blow Up the Line",
					flag = "lineBlown",
					result = "The copier line is scrap. No new fakes from that plant.",
					later = {
						{ mission = 8, text = "You planted charges on the copier line." },
						{ mission = 9, text = "Crane guards his archive with old scrap bots now." },
						{ mission = 15, text = "Your footage of the line you blew up went to every screen." },
					},
					rep = { "city", 100 },
				},
				{
					label = "Leave It Running",
					flag = "lineTracked",
					result = "The line runs on, and every fake carries Patch's tracker.",
					later = {
						{ mission = 8, text = "You left the line running with Patch's tracker in it." },
						{ mission = 9, text = "Patch's trackers showed where the archive's fakes stand." },
						{ mission = 15, text = "Patch's tracker in Crane's line warned of every fake." },
					},
					rep = { "side", 100 },
				},
			},
			villain = {
				{
					label = "Hand It to the Chairman",
					flag = "coreToChairman",
					result = "The Chairman has the copier core. The Syndicate can build faces.",
					later = {
						{ mission = 9, text = "The Chairman's first faces roll off the core next week." },
						{ mission = 15, text = "Vanta's fakes from the copier core watched the roads." },
					},
					rep = { "side", 100 },
				},
				{
					label = "Sell It Yourself",
					flag = "coreSold",
					result = "You sold the copier core yourself. The Chairman wasn't asked.",
					later = {
						{ mission = 9, text = "The Chairman remembers that you sold his core." },
						{ mission = 15, text = "Vanta made you earn back the copier core you sold." },
					},
					rep = { "city", 100 },
				},
			},
		},
		-- Act 2 missions 3 to 6 (nate's lore "Story choices draft", rows 2-3 to 2-6; DRAFT rewards: reputation only,
		-- one option of each pair the side's own track and the other City Reputation, as rows 2-1 and 2-2)
		{
			num = 9,
			act = 2,
			mission = 9, -- The Archive
			skillPoints = 0,
			hero = {
				{
					label = "Tell Lodestar",
					flag = "fileShared",
					result = "You shared June's file. Lodestar knows you know.",
					later = {
						{ mission = 10, text = "Lodestar read June's file and hasn't slept since." },
						{ mission = 12, text = "Lodestar read June's file before Crane told the city." },
					},
					rep = { "side", 100 },
				},
				{
					label = "Wait Until You're Sure",
					flag = "fileHeld",
					result = "You're keeping June's file quiet until you're sure.",
					later = {
						{ mission = 10, text = "Lodestar still doesn't know you have June's file." },
						{ mission = 12, text = "Lodestar heard about June's file from Crane's news." },
					},
					rep = { "city", 100 },
				},
			},
			villain = {
				{
					label = "Give It to the Chairman",
					flag = "fileToChairman",
					result = "The Chairman has June's file. Leverage on Crane.",
					later = {
						{ mission = 10, text = "June's file sits on the Chairman's desk." },
						{ mission = 12, text = "June's file on the Chairman's desk lost its shine." },
					},
					rep = { "side", 100 },
				},
				{
					label = "Keep a Copy",
					flag = "fileCopied",
					result = "You kept a secret copy of June's file.",
					later = {
						{ mission = 10, text = "The Chairman knows about your copy of the file." },
						{ mission = 12, text = "Your copy of June's file doubled in worth." },
					},
					rep = { "city", 100 },
				},
			},
		},
		{
			num = 10,
			act = 2,
			mission = 10, -- The Old Grounds
			skillPoints = 0,
			hero = {
				{
					label = "Save June's Record",
					flag = "recordSaved",
					result = "June's record is saved: proof of what really happened.",
					later = {
						{ mission = 10, text = "You guarded the projector while Patch saved the record." },
						{ mission = 11, text = "Lodestar watched the record you saved, all of it." },
						{ mission = 15, text = "The record you saved went out in Guardian Protocol." },
					},
					rep = { "city", 100 },
				},
				{
					label = "Shut It Down",
					flag = "recordShut",
					result = "The replay is dark. The record is gone.",
					later = {
						{ mission = 10, text = "You smashed the projector core." },
						{ mission = 11, text = "Lodestar thanked you for shutting the replay down." },
						{ mission = 15, text = "Without June's record, the city got only her file." },
					},
					rep = { "side", 100 },
				},
			},
			villain = {
				{
					label = "Take the Spark Tech",
					flag = "techTaken",
					result = "The old Vigil Spark tech belongs to the Syndicate now.",
					later = {
						{ mission = 10, text = "You loaded the old Spark tech for the Syndicate." },
						{ mission = 11, text = "Lodestar warned you: June trained with that tech." },
						{ mission = 16, text = "The Spark tech you took hummed at Hero Hall." },
					},
					rep = { "side", 100 },
				},
				{
					label = "Wreck It",
					flag = "techWrecked",
					result = "The old Spark tech is wrecked. Nobody gets it.",
					later = {
						{ mission = 10, text = "You wrecked the old Spark tech." },
						{ mission = 11, text = "Lodestar called wrecking the tech a kindness." },
						{ mission = 16, text = "No old Spark tech at Hero Hall: you fought bare." },
					},
					rep = { "city", 100 },
				},
			},
		},
		{
			num = 11,
			act = 2,
			mission = 11, -- Confession
			skillPoints = 0,
			hero = {
				{
					label = "Stand by Him",
					flag = "stoodBy",
					result = "You stood by Lodestar. He'll spend everything to make it right.",
					later = {
						{ mission = 12, text = "Lodestar stood right behind you at Stolen Light." },
						{ mission = 13, text = "Lodestar was on the radio with you in Taken." },
					},
					rep = { "side", 100 },
				},
				{
					label = "Step Away for a While",
					flag = "steppedAway",
					result = "You stepped away from Lodestar for a while.",
					later = {
						{ mission = 12, text = "Lodestar came to Stolen Light alone." },
						{ mission = 13, text = "Lodestar went after Crane's drone alone." },
					},
					rep = { "city", 100 },
				},
			},
			villain = {
				{
					label = "Keep the Secret",
					flag = "secretKept",
					result = "You kept Lodestar's secret. Leverage for later.",
					later = {
						{ mission = 12, text = "Crane told the secret anyway. Your leverage was gone." },
						{ mission = 14, text = "Keeping Lodestar's secret put the Vigil beside you." },
					},
					rep = { "side", 100 },
				},
				{
					label = "Leak It to the News",
					flag = "secretLeaked",
					result = "You leaked Lodestar's secret to every channel.",
					later = {
						{ mission = 12, text = "Your leak forced Crane to tell the story his way." },
						{ mission = 14, text = "Your leak made the Vigil need the Syndicate." },
					},
					rep = { "city", 100 },
				},
			},
		},
		{
			num = 12,
			act = 2,
			mission = 12, -- Stolen Light
			skillPoints = 0,
			hero = {
				{
					label = "Chase Crane",
					flag = "craneChased",
					result = "You chased Crane's drone. It was a decoy.",
					later = {
						{ mission = 12, ending = "act2", text = "Crane mocked your chase on the news." },
						{ mission = 13, text = "The decoy's flight log led Patch to the Spark Vault." },
						{ mission = 16, text = "Hero Hall's staff knew you from your chase." },
					},
					rep = { "side", 100 },
				},
				{
					label = "Shield the Crowd",
					flag = "crowdShielded",
					result = "You shielded the crowd. A few of them said thank you.",
					later = {
						{
							mission = 12,
							ending = "act2",
							text = "Crane had to admit on air that you shielded the crowd.",
						},
						{ mission = 13, text = "The people you shielded call in Spark sightings now." },
						{ mission = 16, text = "The crowd you shielded worked in Hero Hall." },
					},
					rep = { "city", 100 },
				},
			},
			villain = {
				{
					label = "Raid His Office",
					flag = "officeRaided",
					result = "You raided Crane's office: lab plans and an address.",
					later = {
						{
							mission = 12,
							ending = "act2",
							text = "Crane answered your office raid on the news.",
						},
						{ mission = 13, text = "The lab plans led the Syndicate to the Spark Vault." },
						{ mission = 16, text = "Crane's lab plans showed Bulwark's soft back." },
					},
					rep = { "side", 100 },
				},
				{
					label = "Free Our Member",
					flag = "memberFreed",
					result = "You broke our captured member out of the hunters' cage.",
					later = {
						{
							mission = 12,
							ending = "act2",
							text = "Crane told the city to lock its doors against you.",
						},
						{ mission = 13, text = "The member you freed drew the way into the vaults." },
						{ mission = 16, text = "The member you freed ran Hero Hall's lifts." },
					},
					rep = { "city", 100 },
				},
			},
		},
		-- Act 3 (nate's lore "Story choices draft", rows 3-1 to 3-6; DRAFT rewards: reputation only, as Act 2's, one
		-- option of each pair the side's own track and the other City Reputation). Slots 13 to 18 (save v18)
		{
			num = 13,
			act = 3,
			mission = 13, -- Taken
			skillPoints = 0,
			hero = {
				{
					label = "Free the Prisoners First",
					flag = "prisonersFreed",
					result = "You freed the prisoners first. Every one of them got out.",
					later = {
						{ mission = 13, text = "You held the vault door while the prisoners ran." },
						{ mission = 14, text = "The freed prisoners kept watch at the truce: no ambush." },
						{ mission = 17, text = "The prisoners you freed showed the core's conduits." },
					},
					rep = { "city", 100 },
				},
				{
					label = "Destroy the Cells First",
					flag = "cellsSmashed",
					result = "You smashed the cells. Every Spark flew home.",
					later = {
						{ mission = 13, text = "You smashed the Spark cell racks." },
						{ mission = 14, text = "Collector drones followed the freed Sparks to the truce." },
						{ mission = 17, text = "Crane rebuilt the cells you smashed as conduits." },
					},
					rep = { "side", 100 },
				},
			},
			villain = {
				{
					label = "Steal the Spark Cells",
					flag = "cellsStolen",
					result = "You stole a van full of Crane's Spark cells.",
					later = {
						{ mission = 13, text = "You loaded the Spark cells into the van." },
						{ mission = 14, text = "Crane's collectors tracked the stolen cells to the truce." },
						{ mission = 17, text = "The cells you stole powered the Syndicate's van." },
					},
					rep = { "side", 100 },
				},
				{
					label = "Free Your Own People",
					flag = "ownFreed",
					result = "You freed your own people first.",
					later = {
						{ mission = 13, text = "You broke your people out of the holding pen." },
						{ mission = 14, text = "Your freed people guarded the truce's stairs: no ambush." },
						{ mission = 17, text = "The people you freed guarded The Core's stairs." },
					},
					rep = { "city", 100 },
				},
			},
		},
		{
			num = 14,
			act = 3,
			mission = 14, -- Uneasy Truce
			skillPoints = 0,
			hero = {
				{
					label = "Share Patch's Intel",
					flag = "intelShared",
					result = "You shared Patch's intel. The Syndicate knows what you know.",
					later = {
						{ mission = 15, text = "Syndicate crews used the intel to hold the east streets." },
						{ mission = 17, text = "Syndicate crews held The Core's stairs for you." },
					},
					rep = { "city", 100 },
				},
				{
					label = "Hold Some Back",
					flag = "intelHeld",
					result = "You kept the factory maps back, just in case.",
					later = {
						{ mission = 15, text = "The maps you held back showed where the fakes came from." },
						{ mission = 17, text = "Your held-back maps showed Patch a vent into the core." },
					},
					rep = { "side", 100 },
				},
			},
			villain = {
				{
					label = "Honour the Truce",
					flag = "truceHonoured",
					result = "You honoured the truce. For now.",
					later = {
						{ mission = 15, text = "Vanta kept the truce: Vigil east, Syndicate west." },
						{ mission = 18, text = "Your kept truce had the Vigil at your side." },
					},
					rep = { "city", 100 },
				},
				{
					label = "Plan a Betrayal",
					flag = "betrayalPlanned",
					result = "You're planning a betrayal for when Crane falls.",
					later = {
						{ mission = 15, text = "Vanta marked every Vigil safehouse for later." },
						{ mission = 18, text = "Vanta put your betrayal on hold for Crane." },
					},
					rep = { "side", 100 },
				},
			},
		},
		{
			num = 15,
			act = 3,
			mission = 15, -- Guardian Protocol
			skillPoints = 0,
			hero = {
				{
					label = "Defend the Hospital",
					flag = "hospitalHeld",
					result = "The hospital held. The nurses cheered you on camera.",
					later = {
						{ mission = 15, text = "You held the hospital doors." },
						{ mission = 16, text = "The nurses came to cheer you on at Hero Hall." },
						{ mission = 18, text = "The hospital's nurses waited at the summit lift." },
					},
					rep = { "city", 100 },
				},
				{
					label = "Defend the School",
					flag = "schoolHeld",
					result = "The school is safe. Two hundred kids saw it.",
					later = {
						{ mission = 15, text = "You held the school gates." },
						{ mission = 16, text = "The school kids hung a banner for you outside Hero Hall." },
						{ mission = 18, text = "The school's kids watched you on the summit." },
					},
					rep = { "side", 100 },
				},
			},
			villain = {
				{
					label = "Defend Your Hideout",
					flag = "hideoutHeld",
					result = "The Syndicate hideout stands.",
					later = {
						{ mission = 15, text = "You held the hideout door." },
						{ mission = 16, text = "Every crew from the hideout backed you at Hero Hall." },
						{ mission = 17, text = "The crews whose hideout you held backed you at The Core." },
					},
					rep = { "side", 100 },
				},
				{
					label = "Loot While They're Busy",
					flag = "fakesLooted",
					result = "You emptied the tills while the fakes looked away.",
					later = {
						{ mission = 15, text = "You emptied Downtown's tills." },
						{ mission = 16, text = "The tills bought new toys for every crew at Hero Hall." },
						{ mission = 17, text = "Patch wired your looted toys into the tower lifts." },
					},
					rep = { "city", 100 },
				},
			},
		},
		{
			num = 16,
			act = 3,
			mission = 16, -- Hero Hall
			skillPoints = 0,
			hero = {
				{
					label = "Spare Their Cores",
					flag = "coresSpared",
					result = "You pulled the gatekeepers' cores out whole.",
					later = {
						{ mission = 16, text = "You pulled out three cores in one piece." },
						{ mission = 17, text = "Lodestar was glad you spared the cores." },
						{ mission = 18, text = "The cores you spared were in Crane's machines." },
					},
					rep = { "city", 100 },
				},
				{
					label = "Destroy Their Cores",
					flag = "coresSmashed",
					result = "You smashed the gatekeepers' cores for good.",
					later = {
						{ mission = 16, text = "You smashed three cores." },
						{ mission = 17, text = "With its heroes smashed, Crane had nobody left to send." },
						{ mission = 18, text = "No gatekeeper was left to save Crane." },
					},
					rep = { "side", 100 },
				},
			},
			villain = {
				{
					label = "Reprogram One",
					flag = "gatekeeperTaken",
					result = "Skylance works for the Syndicate now.",
					later = {
						{ mission = 16, text = "You reprogrammed Skylance." },
						{ mission = 17, text = "Skylance circled the summit for the Syndicate." },
						{ mission = 18, text = "Your reprogrammed gatekeeper circled the summit." },
					},
					rep = { "side", 100 },
				},
				{
					label = "Melt Them for Parts",
					flag = "gatekeepersMelted",
					result = "Crane's heroes, melted down for parts.",
					later = {
						{ mission = 16, text = "You melted the gatekeepers down." },
						{ mission = 17, text = "Crane had nothing left but his core." },
						{ mission = 18, text = "Melted gatekeepers left Crane alone on the summit." },
					},
					rep = { "city", 100 },
				},
			},
		},
		{
			num = 17,
			act = 3,
			mission = 17, -- The Core
			skillPoints = 0,
			hero = {
				{
					label = "Take His Star Emblem",
					flag = "emblemTaken",
					result = "You carry Lodestar's star emblem.",
					later = {
						{ mission = 17, text = "You took Lodestar's star." },
						{ mission = 18, text = "Patch says the star in your pocket glows." },
					},
					rep = { "side", 100 },
				},
				{
					label = "Leave It With Him",
					flag = "emblemLeft",
					result = "Lodestar's star stays where he stood.",
					later = {
						{ mission = 17, text = "You left Lodestar's star where he stood." },
						{ mission = 18, text = "His star shone over the final fight." },
					},
					rep = { "city", 100 },
				},
			},
			villain = {
				{
					label = "Snatch a Stolen Spark",
					flag = "sparkSnatched",
					result = "A stolen Spark hums in your pocket.",
					later = {
						{ mission = 17, text = "You snatched a stolen Spark." },
						{ mission = 18, text = "Vanta warned you: Crane can smell that Spark." },
					},
					rep = { "side", 100 },
				},
				{
					label = "Let It Go",
					flag = "sparkFreed",
					result = "You let the loose Spark fly home.",
					later = {
						{ mission = 17, text = "You let the Spark go free." },
						{ mission = 18, text = "Vanta called you sentimental. One fewer for Crane." },
					},
					rep = { "city", 100 },
				},
			},
		},
		{
			num = 18,
			act = 3,
			mission = 18, -- Become One
			skillPoints = 0,
			hero = {
				{
					label = "Show Him June's Message",
					flag = "juneShown",
					result = "Crane heard June's message before the end.",
					later = {
						{ mission = 18, text = "June's recording played for Silas." },
						{
							mission = 18,
							ending = "act3",
							text = "The news says Silas asked for a radio to fix.",
						},
					},
					rep = { "city", 100 },
				},
				{
					label = "Just Finish the Fight",
					flag = "fightFinished",
					result = "You finished the fight. The Sparks poured out of him.",
					later = {
						{ mission = 18, text = "One last hit freed every Spark." },
						{
							mission = 18,
							ending = "act3",
							text = "The news says Silas never heard June's message.",
						},
					},
					rep = { "side", 100 },
				},
			},
			villain = {
				{
					label = "Keep the Crane Name",
					flag = "craneNameKept",
					result = "The Crane name stays up. The tower is the Syndicate's.",
					later = {
						{ mission = 18, text = "Vanta left the Crane name up for everyone to see." },
						{
							mission = 18,
							ending = "act3s",
							text = "Vanta told the city the name isn't his any more.",
						},
					},
					rep = { "city", 100 },
				},
				{
					label = "Put Your Own Name Up",
					flag = "ownNameUp",
					result = "Your own name goes up on Crane Tower.",
					later = {
						{ mission = 18, text = "Your name went up on the tower." },
						{ mission = 18, ending = "act3s", text = "Vanta told the city to learn your name." },
					},
					rep = { "side", 100 },
				},
			},
		},
	},
	-- choices pass (2026-11-23): the consequence card after a pick (StoryHud, Ui.popups.cards.choiceResult) and the
	-- Journal's YOUR CHOICES words. DRAFT text for nate to approve.
	choiceCard = {
		head = "YOU CHOSE",
		footer = { hero = "Brightharbor will remember this.", villain = "The Syndicate will remember this." },
		title = "YOUR CHOICES",
		notYet = "not yet",
		later = "LATER: ",
		waiting = "What it changes shows up as you play on.",
		remembered = "YOUR CHOICE: ", -- the result card's line in the mission where a pick pays off
		points = "+%d SKILL POINTS",
		rep = "+%d %s",
		titleWord = "TITLE: %s",
		credits = "+%d CREDITS",
	},
	perks = {
		NullEcho = {
			bit = 1,
			name = "Echo Drone",
			text = "A little drone made from a robot core follows you",
		},
	},

	-- The end of Act 1 (nate's lore: Crane answers on TV; the registration law passes and the hero is public
	-- enemy number 1): a news-style screen on the HUD after Live, back in the city. Fixed lines; the hero's
	-- own name goes under PUBLIC ENEMY #1.
	ending = {
		act1 = {
			seconds = 20,
			channel = "CRANE NEWS NETWORK",
			breaking = "BREAKING NEWS",
			headline = "HERO REGISTRATION ACT PASSES",
			ticker = "Every Spark must register and be scanned by Crane Industries  *  Unregistered Sparks will be hunted",
			lines = {
				{
					at = 1,
					who = "crane",
					text = "Tonight a criminal used a cheap trick to attack Bulwark on live TV.",
				},
				{
					at = 8,
					who = "crane",
					text = "So tonight the Hero Registration Act is law. Every Spark registers.",
				},
				{
					at = 11.5,
					who = "crane",
					text = "And the one behind this attack is now public enemy number one.",
				},
				-- choices pass (2026-11-23): Live's pick on the news, before the card (the lines after it moved 6 -> 8, 11 -> 11.5) (DRAFT lines, nate to approve)
				{
					at = 4.5,
					who = "crane",
					side = "hero",
					when = { 6, 1 },
					text = "And yes, Brightharbor, you saw the face. Every scanner in the city has it now.",
				},
				{
					at = 4.5,
					who = "crane",
					side = "hero",
					when = { 6, 2 },
					text = "A masked criminal. Ask yourselves what else that mask is hiding.",
				},
				{
					at = 4.5,
					who = "crane",
					side = "villain",
					when = { 6, 1 },
					text = "To the thug who threatened me on live TV: I am not afraid of you.",
				},
				{
					at = 4.5,
					who = "crane",
					side = "villain",
					when = { 6, 2 },
					text = "Whoever sold that footage to every channel in town: I will find you.",
				},
			},
			enemyAt = 13, -- seconds: the PUBLIC ENEMY #1 card slams in
			enemy = "PUBLIC ENEMY #1",
			sign = "TO BE CONTINUED",
		},
		-- The end of Act 2 (nate's lore: Crane tells the whole city the story on air and the public turns on the
		-- Vigil; Stolen Light): the same news screen after Stolen Light. The card names Lodestar (fixed text), so
		-- the hero's own name is not shown under it (`nameless`). DRAFT lines.
		act2 = {
			seconds = 20,
			channel = "CRANE NEWS NETWORK",
			breaking = "BREAKING NEWS",
			headline = "THE VIGIL'S BURIED SECRET",
			ticker = "Lodestar trained June Crane  *  The Vigil called it an accident  *  Crane Industries: no more accidents",
			lines = {
				{
					at = 1,
					who = "crane",
					text = "Tonight Brightharbor heard the truth about the Vigil and my sister, June.",
				},
				{
					at = 6,
					who = "crane",
					text = "Crane Industries will make sure no Spark is ever pushed that far again.",
				},
				{
					at = 11,
					who = "crane",
					text = "From tonight, every Spark in this city is mine to keep safe. Every one.",
				},
				-- choices pass (2026-11-23): the act's last pick on the news (DRAFT lines, nate to approve)
				{
					at = 15,
					who = "crane",
					side = "hero",
					when = { 12, 1 },
					text = "One of the Vigil chased my drone through the plaza tonight. It was empty. Of course it was.",
				},
				{
					at = 15,
					who = "crane",
					side = "hero",
					when = { 12, 2 },
					text = "Yes, one of them shielded the crowd. One. The rest of the Vigil lied to you.",
				},
				{
					at = 15,
					who = "crane",
					side = "villain",
					when = { 12, 1 },
					text = "And to whoever ransacked my office tonight: you took nothing I can't replace.",
				},
				{
					at = 15,
					who = "crane",
					side = "villain",
					when = { 12, 2 },
					text = "Syndicate thugs broke a prisoner out of my custody tonight. Lock your doors.",
				},
			},
			enemyAt = 14,
			enemy = "WANTED: LODESTAR",
			nameless = true,
			sign = "TO BE CONTINUED",
		},
		-- The end of Act 3 (nate's lore "Crane's fate", 2026-11-19): split by side, after Become One. The Vigil's: the
		-- stolen Sparks leave Crane and he is arrested, human again (Patch on every screen); the Syndicate's: he is
		-- locked in his own Spark Vault and the Syndicate takes his tower (Duchess Vanta on every screen). The hero's
		-- name goes under the card. DRAFT lines.
		act3 = {
			seconds = 20,
			channel = "BRIGHTHARBOR NEWS",
			breaking = "BREAKING NEWS",
			headline = "SILAS CRANE ARRESTED",
			ticker = "The stolen Sparks are home  *  Crane is in custody, human again  *  His factories still send robots",
			lines = {
				{
					at = 1,
					who = "patch",
					text = "This is Patch, on every screen in the city. Silas Crane is in custody. Human again.",
				},
				{
					at = 6,
					who = "patch",
					text = "Every Spark he stole is flying home. Old Star would have loved to see this.",
				},
				{
					at = 11,
					who = "patch",
					text = "His factories are still sending robots, so we're not done. But tonight, we won.",
				},
				-- choices pass (2026-11-23): the act's last pick on the news (DRAFT lines, nate to approve)
				{
					at = 15,
					who = "patch",
					side = "hero",
					when = { 18, 1 },
					text = "And Silas heard June's message. They say he asked for a radio to fix. Just one.",
				},
				{
					at = 15,
					who = "patch",
					side = "hero",
					when = { 18, 2 },
					text = "Silas never heard June's message. Maybe one day someone will play it for him.",
				},
			},
			enemyAt = 14,
			enemy = "HERO OF BRIGHTHARBOR",
			sign = "TO BE CONTINUED",
		},
		act3s = {
			seconds = 20,
			channel = "SYNDICATE BROADCAST",
			breaking = "BREAKING NEWS",
			headline = "CRANE TOWER UNDER NEW MANAGEMENT",
			ticker = "Silas Crane: missing  *  The Dread Syndicate runs the skyline  *  Crane's robots still on the streets",
			lines = {
				{
					at = 1,
					who = "vanta",
					text = "Good evening, Brightharbor. Silas Crane won't be joining us. Ever again.",
				},
				{
					at = 6,
					who = "vanta",
					text = "His tower, his screens, his city. All under new management. Mine.",
				},
				{
					at = 11,
					who = "vanta",
					text = "His robots still roam. Let them. Every city needs a reason to pay for protection.",
				},
				-- choices pass (2026-11-23): the act's last pick on the news (DRAFT lines, nate to approve)
				{
					at = 15,
					who = "vanta",
					side = "villain",
					when = { 18, 1 },
					text = "The Crane name stays on the tower. Every time he looks up, he'll know it isn't his.",
				},
				{
					at = 15,
					who = "vanta",
					side = "villain",
					when = { 18, 2 },
					text = "Look up, Brightharbor. There's a new name on the skyline. Learn it.",
				},
			},
			enemyAt = 14,
			enemy = "THE NEW FACE OF CRANE TOWER",
			sign = "TO BE CONTINUED",
		},
	},
	-- The guides (nate's lore, build plan step 6): Lodestar, the veteran Vigil hero, in person (Patch calls him
	-- "Old Star"); Patch, the hacker kid, on the radio; Silas Crane's broadcast voice. Every line in the game
	-- (the prologue, the missions' camera beats and stage lines, the open-world radio, Lodestar's talk) plays
	-- through one line queue on the device (Ui.GuideHud, Shared.GuidePlan): one line at a time with its
	-- speaker's portrait, name colour and blip. Subtitles and a blip now, real voice lines later (nate). All
	-- text is fixed here; a line with `hero` and `villain` texts reads by the side (nothing free-typed).
	-- EL 898 (nate 2026-11-23: "the copy or radiant doesnt show up on the cutscenes"): a scene step's `cast` stand-in
	-- (StoryFx): steps away when a real fake or twin is drawn within `near` studs of the focus; seed: the fake's
	-- look pick; a hovering flyer bobs `bob` studs at `bobSpeed`
	sceneCast = { near = 40, seed = 7, bob = 0.8, bobSpeed = 1.6 },
	guides = {
		-- style: "person" (in person), "radio" (a RADIO tag, a static flicker on the portrait) or "broadcast"
		-- (Crane on the stage, the plaza speakers and TV: an ON AIR tag). blip: a Config.Audio.sounds key,
		-- played as each line starts. portrait: drawn from frames on the device (PLACEHOLDER ART until the art
		-- pass): bg, skin and hair colours, a hair shape and extras.
		speakers = {
			lodestar = {
				name = "LODESTAR",
				color = { 150, 190, 255 },
				style = "person",
				blip = "guideLodestar",
				portrait = {
					bg = { 30, 42, 86 },
					skin = { 214, 160, 120 },
					hair = { 205, 210, 220 },
					shape = "slick",
					extras = { "beard", "scar", "star" },
				},
			},
			patch = {
				name = "PATCH",
				color = { 120, 230, 255 },
				style = "radio",
				blip = "radio",
				portrait = {
					bg = { 18, 60, 72 },
					skin = { 241, 194, 160 },
					hair = { 120, 78, 40 },
					shape = "messy",
					extras = { "cap", "headset" },
				},
			},
			crane = {
				name = "SILAS CRANE",
				color = { 255, 210, 60 },
				style = "broadcast",
				blip = "guideCrane",
				portrait = {
					bg = { 64, 50, 18 },
					skin = { 232, 190, 160 },
					hair = { 70, 64, 58 },
					shape = "slick",
					extras = { "tie" },
				},
			},
			-- Act 1's cast (lore step 5): the insider is a voice on the radio; the fakes speak in person
			insider = {
				name = "CRANE INSIDER",
				color = { 230, 160, 255 },
				style = "radio",
				blip = "guideInsider",
				portrait = {
					bg = { 50, 30, 70 },
					skin = { 200, 150, 120 },
					hair = { 30, 30, 36 },
					shape = "hood",
					extras = {},
				},
			},
			radiant = {
				name = "RADIANT",
				color = { 255, 220, 120 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 96, 74, 20 },
					skin = { 255, 222, 176 },
					hair = { 255, 214, 90 },
					shape = "slick",
					extras = { "mask" },
				},
			},
			bulwark = {
				name = "BULWARK",
				color = { 200, 205, 215 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 60, 62, 72 },
					skin = { 200, 182, 160 },
					hair = { 150, 156, 170 },
					shape = "helmet",
					extras = { "visor" },
				},
			},
			-- The Chairman (lore "More decisions", 2026-11-19): the Dread Syndicate's masked boss, who sends its
			-- orders through Acts 1 and 2 by radio (the mask comes off at Act 3's truce: Duchess Vanta, the reveal
			-- nate kept for the Syndicate). A creator look for the cast art: a full face plate over a catalog face,
			-- a wide brim, no hair, a black tuxedo and a high-collared cape that hide the build.
			chairman = {
				name = "THE CHAIRMAN",
				color = { 220, 70, 80 },
				style = "radio",
				blip = "guideInsider",
				portrait = {
					bg = { 44, 14, 22 },
					skin = { 160, 105, 70 },
					hair = { 24, 24, 28 },
					shape = "hood",
					extras = { "mask" },
				},
				look = {
					gender = 2,
					build = 3,
					height = 5,
					skin = 5,
					hair = 22, -- black (no hair piece shows)
					colors = { 22, 38, 4 }, -- black, maroon, gold
					pieces = {
						suit = "Tuxedo",
						head = "Full Face Plate",
						hat = "Wide Brim", -- a crime boss's brim over the plate
						back = "High Collar Cape",
						hands = "Gloves",
						feet = "Loafers",
						visage = "Sinister", -- Roblox catalog face (under the plate)
					},
					hairless = true, -- no catalog hair: the plate and the brim cover the head
					tints = { back = { 22, 38, 0 } }, -- a black cape lined in maroon
					mats = {},
				},
			},
			copy = {
				name = "THE COPY",
				color = { 255, 110, 110 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 80, 20, 24 },
					skin = { 150, 152, 162 },
					hair = { 40, 40, 44 },
					shape = "messy",
					extras = { "visor" },
				},
			},
			-- missions lane (2026-11-20, DRAFT names for nate): the people each side talks to in Act 1's missions
			driver = {
				name = "BUS DRIVER",
				color = { 255, 190, 120 },
				style = "person",
				blip = "guideInsider",
				portrait = {
					bg = { 70, 50, 30 },
					skin = { 160, 110, 80 },
					hair = { 60, 40, 30 },
					shape = "messy",
					extras = { "cap" },
				},
			},
			lookout = {
				name = "SYNDICATE LOOKOUT",
				color = { 220, 90, 100 },
				style = "person",
				blip = "guideInsider",
				portrait = {
					bg = { 40, 16, 24 },
					skin = { 214, 170, 140 },
					hair = { 24, 24, 28 },
					shape = "slick",
					extras = {},
				},
			},
			grocer = {
				name = "SHOP OWNER",
				color = { 255, 220, 120 },
				style = "person",
				blip = "guideInsider",
				portrait = {
					bg = { 60, 60, 30 },
					skin = { 236, 196, 160 },
					hair = { 150, 80, 40 },
					shape = "messy",
					extras = {},
				},
			},
			fence = {
				name = "THE FENCE",
				color = { 200, 120, 255 },
				style = "person",
				blip = "guideInsider",
				portrait = {
					bg = { 40, 24, 56 },
					skin = { 120, 84, 60 },
					hair = { 20, 20, 24 },
					shape = "slick",
					extras = {},
				},
			},
			producer = {
				name = "SHOW PRODUCER",
				color = { 140, 220, 255 },
				style = "person",
				blip = "guideInsider",
				portrait = {
					bg = { 20, 44, 70 },
					skin = { 200, 150, 116 },
					hair = { 20, 20, 24 },
					shape = "messy",
					extras = { "headset" },
				},
			},
			stagehand = {
				name = "STAGEHAND",
				color = { 230, 140, 90 },
				style = "person",
				blip = "guideInsider",
				portrait = {
					bg = { 50, 30, 20 },
					skin = { 226, 180, 146 },
					hair = { 90, 60, 40 },
					shape = "hood",
					extras = {},
				},
			},
			-- Act 2 (missions lane, DRAFT names): Most Wanted's people
			parent = {
				name = "SPARK PARENT",
				color = { 255, 200, 150 },
				style = "person",
				blip = "guideInsider",
				portrait = {
					bg = { 60, 40, 50 },
					skin = { 140, 96, 70 },
					hair = { 30, 22, 18 },
					shape = "messy",
					extras = {},
				},
			},
			-- Act 2 missions 3 to 6 (2026-11-22): June Crane, Silas Crane's little sister, heard only in the Old
			-- Grounds' hologram recordings (a radio-style card: the recording's static)
			june = {
				name = "JUNE CRANE",
				color = { 255, 230, 140 },
				style = "radio",
				blip = "guideInsider",
				portrait = {
					bg = { 40, 60, 100 },
					skin = { 241, 194, 160 },
					hair = { 140, 96, 60 },
					shape = "messy",
					extras = {},
				},
			},
			-- Act 3 (2026-11-22): Duchess Vanta in person once the Chairman's mask comes off at the truce (the side quest
			-- giver's own card, Config.SideQuests.givers.Vanta, and portrait: Config.ComicArt alias)
			vanta = {
				name = "DUCHESS VANTA",
				color = { 190, 110, 240 },
				style = "person",
				blip = "guideInsider",
				portrait = {
					bg = { 50, 20, 60 },
					skin = { 160, 105, 70 },
					hair = { 175, 180, 190 },
					shape = "slick",
					extras = { "pearls" },
				},
			},
			freed = {
				name = "FREED SPARK",
				color = { 160, 255, 200 },
				style = "person",
				blip = "guideInsider",
				portrait = {
					bg = { 20, 60, 50 },
					skin = { 230, 190, 150 },
					hair = { 200, 90, 40 },
					shape = "messy",
					extras = {},
				},
			},
			-- the side quest chains' own cast (lore step 11; the givers speak from Config.SideQuests.givers)
			-- The Hero Academy: Headmaster Halo on the school speakers and in person, and Wren, the runaway student
			halo = {
				name = "HEADMASTER HALO",
				color = { 120, 200, 255 },
				style = "broadcast",
				blip = "guideFake",
				portrait = {
					bg = { 30, 60, 100 },
					skin = { 245, 214, 186 },
					hair = { 205, 210, 220 },
					shape = "slick",
					extras = { "mask" },
				},
			},
			wren = {
				name = "WREN",
				color = { 255, 170, 120 },
				style = "person",
				blip = "guideInsider",
				portrait = {
					bg = { 90, 50, 40 },
					skin = { 160, 110, 80 },
					hair = { 40, 28, 24 },
					shape = "messy",
					extras = { "cap" },
				},
			},
			-- The Gala Heist (chain 2): Madame Masque-a-rade in person (a gold masquerade mask), and Redline on
			-- the racers' radio (a red visor)
			masque = {
				name = "MADAME MASQUE-A-RADE",
				color = { 200, 120, 255 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 60, 24, 80 },
					skin = { 241, 194, 160 },
					hair = { 70, 20, 110 },
					shape = "slick",
					extras = { "mask" },
				},
			},
			redline = {
				name = "REDLINE",
				color = { 255, 80, 60 },
				style = "radio",
				blip = "guideInsider",
				portrait = {
					bg = { 90, 20, 20 },
					skin = { 160, 105, 70 },
					hair = { 220, 40, 40 },
					shape = "helmet",
					extras = { "visor" },
				},
			},
			-- Wind-Up Lane (the Suburbs): the Toymaker, an old inventor, on his shop's music-box speakers and in
			-- person, and Toby, the boy whose Spark winds clockwork when he is upset
			toymaker = {
				name = "THE TOYMAKER",
				color = { 230, 190, 90 },
				style = "broadcast",
				blip = "guideCrane",
				portrait = {
					bg = { 70, 40, 30 },
					skin = { 241, 194, 160 },
					hair = { 235, 235, 240 },
					shape = "messy",
					extras = { "beard", "visor" },
				},
			},
			toby = {
				name = "TOBY",
				color = { 120, 200, 255 },
				style = "person",
				blip = "guideInsider",
				portrait = {
					bg = { 40, 70, 110 },
					skin = { 255, 224, 196 },
					hair = { 230, 170, 70 },
					shape = "messy",
					extras = {},
				},
			},
			-- The Harvest King (chain 4, Farmland): the farmer in person, a crown of wheat on a grey shock of hair
			harvest = {
				name = "THE HARVEST KING",
				color = { 230, 190, 60 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 70, 90, 30 },
					skin = { 198, 140, 100 },
					hair = { 175, 180, 190 },
					shape = "messy",
					extras = { "beard", "crown" },
				},
			},
			-- The Salt Dogs (the Coast): Captain Brine on his ship's loudhailer and buoy speakers and in person (a
			-- diving helm portrait with his beard and scar), and Finn, Skipper Nell's deckhand grandson
			brine = {
				name = "CAPTAIN BRINE",
				color = { 40, 190, 170 },
				style = "broadcast",
				blip = "guideCrane",
				portrait = {
					bg = { 20, 50, 60 },
					skin = { 224, 172, 130 },
					hair = { 240, 225, 200 },
					shape = "helmet",
					extras = { "beard", "scar" },
				},
			},
			finn = {
				name = "FINN",
				color = { 255, 180, 90 },
				style = "person",
				blip = "guideInsider",
				portrait = {
					bg = { 40, 80, 110 },
					skin = { 198, 140, 100 },
					hair = { 80, 50, 30 },
					shape = "messy",
					extras = { "cap" },
				},
			},
			-- The Sunken City (the Underwater chain): the Tidewright, Velmara's guardian machine, its voice carried
			-- through the water (a bronze helm with glowing eyes and a crown), and Dace, the salvage diver whose
			-- dredger cracked the city's seal
			tidewright = {
				name = "THE TIDEWRIGHT",
				color = { 60, 200, 190 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 10, 40, 60 },
					skin = { 170, 120, 70 },
					hair = { 170, 255, 200 },
					shape = "helmet",
					extras = { "beard", "crown" },
				},
			},
			dace = {
				name = "DACE",
				color = { 240, 170, 40 },
				style = "person",
				blip = "guideInsider",
				portrait = {
					bg = { 30, 70, 100 },
					skin = { 160, 105, 70 },
					hair = { 30, 26, 24 },
					shape = "slick",
					extras = { "goggles" },
				},
			},
			-- The Pit (chain 6, the Old Quarry): the Pitboss on the Pit's loudspeakers and in person (stone-grey skin,
			-- slicked black hair, his showman's top hat and a handlebar moustache), and Flint, a young Spark fighter
			-- the Gravel family keeps fighting off a debt (a plaster across the nose)
			pitboss = {
				name = "THE PITBOSS",
				color = { 200, 60, 50 },
				style = "broadcast",
				blip = "guideFake",
				portrait = {
					bg = { 70, 26, 30 },
					skin = { 150, 140, 130 },
					hair = { 24, 24, 28 },
					shape = "slick",
					extras = { "tophat", "moustache" },
				},
			},
			flint = {
				name = "FLINT",
				color = { 255, 150, 60 },
				style = "person",
				blip = "guideInsider",
				portrait = {
					bg = { 60, 50, 46 },
					skin = { 224, 172, 130 },
					hair = { 200, 90, 40 },
					shape = "messy",
					extras = { "bandage" },
				},
			},
			-- The character lines (lore step 11): Vesper, Lodestar's old partner, or the famous stranger wearing her
			-- face (silver-white hair, a star at the brow); Lark, Patch's big sister, on her old radio from the
			-- pound (a cap like her brother's); Catchpole the Spark catcher (a hood and goggles); Sal Scorch of
			-- the Torch Crew (a scar and a flame-red crop); and the Censor, a black bar where his eyes should be
			vesper = {
				name = "VESPER",
				color = { 220, 150, 255 },
				style = "broadcast",
				blip = "guideFake",
				portrait = {
					bg = { 50, 30, 80 },
					skin = { 236, 196, 170 },
					hair = { 235, 235, 245 },
					shape = "slick",
					extras = { "star" },
				},
			},
			lark = {
				name = "LARK",
				color = { 255, 200, 80 },
				style = "radio",
				blip = "radio",
				portrait = {
					bg = { 70, 50, 30 },
					skin = { 241, 194, 160 },
					hair = { 120, 78, 40 },
					shape = "messy",
					extras = { "cap", "bandage" },
				},
			},
			catchpole = {
				name = "CATCHPOLE",
				color = { 150, 200, 90 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 40, 50, 36 },
					skin = { 198, 150, 110 },
					hair = { 90, 70, 50 },
					shape = "hood",
					extras = { "goggles", "beard" },
				},
			},
			scorch = {
				name = "SAL SCORCH",
				color = { 255, 120, 40 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 80, 30, 20 },
					skin = { 214, 160, 120 },
					hair = { 230, 70, 30 },
					shape = "messy",
					extras = { "scar" },
				},
			},
			-- 2026-11-22 (Lane B): the one-side chains' villains. Night Shift: Dr. Vane, the Night Doctor (Vigil)
			vane = {
				name = "DR. VANE",
				color = { 120, 200, 255 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 20, 30, 50 },
					skin = { 225, 190, 160 },
					hair = { 190, 195, 205 },
					shape = "slick",
					extras = { "spectacles" },
				},
			},
			-- The Curfew Bell (Old Town, 2026-11-23): Abner Tolle, the Bellman
			bellman = {
				name = "THE BELLMAN",
				color = { 230, 190, 100 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 40, 34, 30 },
					skin = { 220, 180, 150 },
					hair = { 200, 200, 205 },
					shape = "slick",
					extras = { "beard" },
				},
			},
			-- The Iron Tide (Docks, 2026-11-23): Orla Harrow, the Harbourmaster
			harbourmaster = {
				name = "THE HARBOURMASTER",
				color = { 240, 140, 50 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 25, 40, 60 },
					skin = { 140, 95, 70 },
					hair = { 200, 200, 205 },
					shape = "messy",
					extras = {},
				},
			},
			-- The Glass Ghost (Uptown, 2026-11-23): Nadia Vale, the Architect
			architect = {
				name = "THE ARCHITECT",
				color = { 120, 200, 255 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 30, 40, 60 },
					skin = { 225, 185, 160 },
					hair = { 30, 28, 30 },
					shape = "slick",
					extras = {},
				},
			},
			-- The Perfect Street (Suburbs, 2026-11-23): Primrose Hale, the President
			primrose = {
				name = "THE PRESIDENT",
				color = { 190, 160, 230 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 50, 70, 40 },
					skin = { 240, 210, 190 },
					hair = { 230, 225, 200 },
					shape = "slick",
					extras = {},
				},
			},
			-- The Low Tide (Coast, 2026-11-23): Amos Penhallow, the Beachcomber
			beachcomber = {
				name = "THE BEACHCOMBER",
				color = { 220, 190, 110 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 40, 80, 90 },
					skin = { 210, 160, 120 },
					hair = { 230, 230, 225 },
					shape = "slick",
					extras = { "beard" },
				},
			},
			-- The Blue Ribbon (Farmland, 2026-11-23): Cornelius Thrapp, the Seed Baron
			thrapp = {
				name = "THE SEED BARON",
				color = { 230, 190, 70 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 70, 60, 20 },
					skin = { 230, 190, 170 },
					hair = { 30, 28, 30 },
					shape = "slick",
					extras = {},
				},
			},
			-- The Last Train (Downtown, 2026-11-23): Mabel Grint, the Conductor
			conductor = {
				name = "THE CONDUCTOR",
				color = { 220, 90, 100 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 60, 20, 30 },
					skin = { 160, 105, 70 },
					hair = { 200, 200, 205 },
					shape = "slick",
					extras = {},
				},
			},
			-- The Rockfall: Vera Marlow, the Surveyor (Old Quarry district chain, 2026-11-23)
			surveyor = {
				name = "THE SURVEYOR",
				color = { 120, 220, 190 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 50, 45, 30 },
					skin = { 225, 180, 150 },
					hair = { 110, 70, 40 },
					shape = "slick",
					extras = {},
				},
			},
			-- Fathom's Finds: Dash Fathom, the Salvage King (Underwater district chain, 2026-11-23)
			fathom = {
				name = "THE SALVAGE KING",
				color = { 240, 200, 90 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 20, 30, 60 },
					skin = { 235, 190, 160 },
					hair = { 120, 80, 45 },
					shape = "slick",
					extras = {},
				},
			},
			-- The Market Crash: Sloane Mercer, the Crasher (Uptown district chain, 2026-11-23)
			crasher = {
				name = "THE CRASHER",
				color = { 240, 200, 80 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 30, 30, 36 },
					skin = { 245, 210, 185 },
					hair = { 250, 240, 200 },
					shape = "slick",
					extras = {},
				},
			},
			-- The Grey Harbour: Mortimer Haze, the Fogmaker (Docks district chain, 2026-11-23)
			fogmaker = {
				name = "THE FOGMAKER",
				color = { 190, 200, 215 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 50, 55, 65 },
					skin = { 245, 215, 190 },
					hair = { 25, 25, 28 },
					shape = "slick",
					extras = {},
				},
			},
			-- The Sweet Shop War: Augusta Sweet, the Confectioner (Old Town district chain, 2026-11-23)
			confectioner = {
				name = "THE CONFECTIONER",
				color = { 255, 140, 200 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 120, 40, 80 },
					skin = { 240, 200, 175 },
					hair = { 190, 160, 230 },
					shape = "messy",
					extras = {},
				},
			},
			-- Off the Air: Vaughn Hale, the Static (Radio Hill district chain, 2026-11-23)
			static = {
				name = "THE STATIC",
				color = { 230, 60, 70 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 50, 50, 60 },
					skin = { 240, 205, 180 },
					hair = { 25, 25, 28 },
					shape = "slick",
					extras = {},
				},
			},
			-- The Lost Pets: Gideon Pike, the Kennel King (Suburbs district chain, 2026-11-23)
			kennelking = {
				name = "THE KENNEL KING",
				color = { 235, 190, 60 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 60, 25, 90 },
					skin = { 240, 205, 180 },
					hair = { 25, 25, 28 },
					shape = "slick",
					extras = {},
				},
			},
			-- The Gull Raids: Lionel Crump, the Gull King (Coast district chain, 2026-11-23)
			gullking = {
				name = "THE GULL KING",
				color = { 255, 200, 60 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 40, 80, 120 },
					skin = { 240, 205, 180 },
					hair = { 250, 225, 140 },
					shape = "messy",
					extras = {},
				},
			},
			-- The Crop Circles: Barnaby Glimmer, the Saucerman (Farmland district chain, 2026-11-23)
			saucerman = {
				name = "THE SAUCERMAN",
				color = { 120, 255, 140 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 30, 60, 40 },
					skin = { 240, 205, 180 },
					hair = { 120, 90, 220 },
					shape = "messy",
					extras = {},
				},
			},
			-- The Big Dig: Cordelia Shale, the Fossil Queen (Old Quarry district chain, 2026-11-23)
			fossilqueen = {
				name = "THE FOSSIL QUEEN",
				color = { 240, 150, 40 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 30, 60, 40 },
					skin = { 240, 205, 180 },
					hair = { 150, 35, 30 },
					shape = "messy",
					extras = {},
				},
			},
			-- The Glow Reef: Ignatius Gill, the Angler (Underwater district chain, 2026-11-23)
			angler = {
				name = "THE ANGLER",
				color = { 90, 240, 255 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 15, 25, 55 },
					skin = { 240, 205, 180 },
					hair = { 25, 25, 28 },
					shape = "slick",
					extras = {},
				},
			},
			-- The Forgeries: Celeste Moreau, the Forger (Uptown district chain, 2026-11-23)
			forger = {
				name = "THE FORGER",
				color = { 255, 90, 120 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 40, 40, 50 },
					skin = { 240, 205, 180 },
					hair = { 25, 25, 28 },
					shape = "slick",
					extras = {},
				},
			},
			-- The Lost Letters: Edgar Pell, the Postmaster (Old Town district chain, 2026-11-24)
			postmaster = {
				name = "THE POSTMASTER",
				color = { 255, 210, 80 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 50, 50, 70 },
					skin = { 240, 205, 180 },
					hair = { 110, 70, 40 },
					shape = "slick",
					extras = {},
				},
			},
			-- The Firebug: Cyrus Pyle, the Firebug (Downtown district chain, 2026-11-24)
			firebug = {
				name = "THE FIREBUG",
				color = { 255, 140, 30 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 90, 30, 10 },
					skin = { 240, 205, 180 },
					hair = { 25, 25, 28 },
					shape = "slick",
					extras = {},
				},
			},
			-- The Kite Festival: Hugo Drayton, the Sky Baron (Radio Hill district chain, 2026-11-24)
			skybaron = {
				name = "THE SKY BARON",
				color = { 120, 220, 255 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 30, 40, 80 },
					skin = { 240, 205, 180 },
					hair = { 25, 25, 28 },
					shape = "slick",
					extras = {},
				},
			},
			-- The Bottle Maps: Fenwick Crabb, Captain Goldtooth (Coast district chain, 2026-11-24)
			goldtooth = {
				name = "CAPTAIN GOLDTOOTH",
				color = { 255, 210, 60 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 90, 20, 25 },
					skin = { 240, 205, 180 },
					hair = { 25, 25, 28 },
					shape = "slick",
					extras = {},
				},
			},
			-- The County Fair: Madame Oriel, the Fortune Teller (Farmland district chain, 2026-11-24)
			oriel = {
				name = "MADAME ORIEL",
				color = { 220, 120, 255 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 60, 25, 90 },
					skin = { 240, 205, 180 },
					hair = { 25, 25, 28 },
					shape = "slick",
					extras = {},
				},
			},
			-- The Hollow Ghost: Basil Grimsby (Suburbs district chain, 2026-11-24)
			hollowghost = {
				name = "THE HOLLOW GHOST",
				color = { 120, 255, 150 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 30, 40, 45 },
					skin = { 240, 205, 180 },
					hair = { 40, 40, 45 },
					shape = "messy",
					extras = {},
				},
			},
			-- The Crystal Vein: Lady Facet (Old Quarry district chain, 2026-11-24)
			facet = {
				name = "LADY FACET",
				color = { 120, 230, 230 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 30, 60, 70 },
					skin = { 225, 185, 160 },
					hair = { 30, 30, 35 },
					shape = "slick",
					extras = {},
				},
			},
			-- The Whale Song: Barnaby Barnacle, the Barnacle Baron (Underwater district chain, 2026-11-24)
			barnacle = {
				name = "THE BARNACLE BARON",
				color = { 110, 200, 160 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 20, 70, 60 },
					skin = { 225, 185, 160 },
					hair = { 110, 70, 40 },
					shape = "slick",
					extras = {},
				},
			},
			-- The Lost Reel: Sterling Crowe, the Critic (Old Town district chain, 2026-11-24)
			critic = {
				name = "THE CRITIC",
				color = { 230, 70, 80 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 40, 20, 30 },
					skin = { 240, 205, 180 },
					hair = { 30, 30, 35 },
					shape = "slick",
					extras = {},
				},
			},
			-- The Sandcastle Contest: Sir Sandford Gritt (Coast district chain, 2026-11-24)
			gritt = {
				name = "SIR SANDFORD GRITT",
				color = { 230, 200, 120 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 70, 150, 200 },
					skin = { 240, 205, 180 },
					hair = { 230, 200, 120 },
					shape = "slick",
					extras = {},
				},
			},
			-- The Honey Heist: Bettina Buzz, Baroness Buzz (Farmland district chain, 2026-11-25)
			buzz = {
				name = "BARONESS BUZZ",
				color = { 250, 210, 60 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 60, 50, 20 },
					skin = { 240, 205, 180 },
					hair = { 240, 230, 200 },
					shape = "messy",
					extras = {},
				},
			},
			-- The Science Fair: Doctor Dazzle (Suburbs district chain, 2026-11-26)
			dazzle = {
				name = "DOCTOR DAZZLE",
				color = { 190, 130, 255 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 50, 30, 80 },
					skin = { 225, 185, 160 },
					hair = { 235, 235, 240 },
					shape = "messy",
					extras = {},
				},
			},
			-- The Stargazers: Rex Rockwell, Mister Meteor (Radio Hill district chain, 2026-11-26)
			meteor = {
				name = "MISTER METEOR",
				color = { 255, 150, 60 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 20, 25, 60 },
					skin = { 240, 205, 180 },
					hair = { 110, 70, 40 },
					shape = "slick",
					extras = {},
				},
			},
			-- The Rock Concert: Maxx Volume (Old Quarry district chain, 2026-11-26)
			volume = {
				name = "MAXX VOLUME",
				color = { 255, 80, 200 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 40, 20, 50 },
					skin = { 225, 185, 160 },
					hair = { 120, 80, 220 },
					shape = "slick",
					extras = {},
				},
			},
			-- The Kelp Forest: Admiral Dredge (Underwater district chain, 2026-11-26)
			dredge = {
				name = "ADMIRAL DREDGE",
				color = { 90, 130, 230 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 20, 30, 70 },
					skin = { 200, 150, 115 },
					hair = { 30, 30, 34 },
					shape = "short",
					extras = {},
				},
			},
			-- The Seal Rescue: Duke Undertow (Coast district chain, 2026-11-26)
			undertow = {
				name = "DUKE UNDERTOW",
				color = { 60, 200, 255 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 20, 60, 90 },
					skin = { 225, 185, 160 },
					hair = { 30, 30, 34 },
					shape = "slick",
					extras = {},
				},
			},
			-- The Corn Maze: Baron Von Husk (Farmland district chain, 2026-11-26)
			husk = {
				name = "BARON VON HUSK",
				color = { 255, 150, 40 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 60, 20, 50 },
					skin = { 255, 224, 196 },
					hair = { 30, 30, 34 },
					shape = "slick",
					extras = {},
				},
			},
			-- The Big Parade: Count Confetti (Downtown district chain, 2026-11-26)
			confetti = {
				name = "COUNT CONFETTI",
				color = { 200, 120, 255 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 50, 20, 70 },
					skin = { 255, 224, 196 },
					hair = { 120, 80, 220 },
					shape = "slick",
					extras = {},
				},
			},
			-- The Puppet Show: Madame Marionette (Old Town district chain, 2026-11-26)
			marionette = {
				name = "MADAME MARIONETTE",
				color = { 220, 120, 200 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 60, 20, 50 },
					skin = { 240, 210, 190 },
					hair = { 25, 20, 25 },
					shape = "slick",
					extras = {},
				},
			},
			-- The Surf Contest: Wipeout Wade (Coast district chain, 2026-11-26)
			wade = {
				name = "WIPEOUT WADE",
				color = { 255, 150, 60 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 90, 40, 10 },
					skin = { 225, 170, 120 },
					hair = { 240, 200, 80 },
					shape = "messy",
					extras = {},
				},
			},
			-- The Night Market: Franchise Frank (Coast district chain, 2026-11-26)
			frank = {
				name = "FRANCHISE FRANK",
				color = { 240, 200, 60 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 100, 20, 20 },
					skin = { 240, 200, 170 },
					hair = { 110, 70, 40 },
					shape = "slick",
					extras = {},
				},
			},
			-- The Glass Sub: Bilgewater Bram (Underwater district chain, 2026-11-27)
			bram = {
				name = "BILGEWATER BRAM",
				color = { 230, 140, 60 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 30, 50, 60 },
					skin = { 240, 200, 170 },
					hair = { 110, 70, 40 },
					shape = "messy",
					extras = {},
				},
			},
			-- The Sheep Show: Madame Mohair (Farmland district chain, 2026-11-27)
			mohair = {
				name = "MADAME MOHAIR",
				color = { 240, 130, 180 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 70, 30, 60 },
					skin = { 240, 200, 170 },
					hair = { 240, 220, 170 },
					shape = "messy",
					extras = {},
				},
			},
			-- The Monster Truck Rally: Lugnut Lou (Old Quarry district chain, 2026-11-27)
			lugnut = {
				name = "LUGNUT LOU",
				color = { 250, 210, 40 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 40, 40, 44 },
					skin = { 200, 150, 110 },
					hair = { 30, 25, 20 },
					shape = "short",
					extras = {},
				},
			},
			-- The Ice Rink: Slush Sullivan (Farmland district chain, 2026-11-27)
			slush = {
				name = "SLUSH SULLIVAN",
				color = { 240, 120, 40 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 80, 30, 20 },
					skin = { 240, 200, 170 },
					hair = { 110, 70, 40 },
					shape = "slick",
					extras = {},
				},
			},
			-- The Pearl Farm: Percival Pearl-Eye (Underwater district chain, 2026-11-27)
			percival = {
				name = "PERCIVAL PEARL-EYE",
				color = { 240, 236, 220 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 20, 20, 60 },
					skin = { 240, 210, 190 },
					hair = { 120, 90, 200 },
					shape = "slick",
					extras = {},
				},
			},
			-- The Pony Rescue: Bronco Bixby (Farmland district chain, 2026-11-27)
			bixby = {
				name = "BRONCO BIXBY",
				color = { 150, 80, 200 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 60, 30, 70 },
					skin = { 200, 150, 110 },
					hair = { 110, 70, 40 },
					shape = "short",
					extras = {},
				},
			},
			-- The Climbing Club: Granite Gorman (Old Quarry district chain, 2026-11-27)
			gorman = {
				name = "GRANITE GORMAN",
				color = { 230, 190, 60 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 40, 40, 50 },
					skin = { 230, 190, 160 },
					hair = { 30, 25, 25 },
					shape = "slick",
					extras = {},
				},
			},
			-- The Carousel: Silas Sterling (the park's district chain, 2026-11-27)
			sterling = {
				name = "SILAS STERLING",
				color = { 196, 150, 60 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 80, 50, 30 },
					skin = { 241, 194, 160 },
					hair = { 120, 75, 45 },
					shape = "slick",
					extras = {},
				},
			},
			-- The Wishing Fountain: Mortimer Mint (the park's district chain, 2026-11-27)
			mint = {
				name = "MORTIMER MINT",
				color = { 230, 190, 60 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 30, 70, 50 },
					skin = { 255, 224, 196 },
					hair = { 240, 240, 245 },
					shape = "short",
					extras = {},
				},
			},
			-- The Summer Concert: Prudence Prim (the park's district chain, 2026-11-27)
			prim = {
				name = "PRUDENCE PRIM",
				color = { 170, 140, 200 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 70, 50, 100 },
					skin = { 255, 224, 196 },
					hair = { 240, 230, 200 },
					shape = "slick",
					extras = {},
				},
			},
			-- The Chess Tables: Lionel Gambit (the park's district chain, 2026-11-27)
			gambit = {
				name = "LIONEL GAMBIT",
				color = { 230, 230, 235 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 40, 40, 50 },
					skin = { 224, 172, 130 },
					hair = { 90, 60, 160 },
					shape = "slick",
					extras = {},
				},
			},
			-- The Double Cross: Marshal Kane Brass, the bounty hunter (Syndicate)
			brass = {
				name = "MARSHAL BRASS",
				color = { 230, 180, 80 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 60, 45, 20 },
					skin = { 200, 150, 110 },
					hair = { 90, 60, 35 },
					shape = "messy",
					extras = { "beard", "star" },
				},
			},
			-- round 2 (2026-11-22): Fan Mail's Superfan (Vigil), The Ghost Ferry's Wrecker (Vigil), Showstopper's
			-- Glitterbomb (Syndicate)
			superfan = {
				name = "REX ARCHER",
				color = { 90, 150, 255 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 20, 40, 90 },
					skin = { 230, 180, 140 },
					hair = { 250, 220, 120 },
					shape = "messy",
					extras = {},
				},
			},
			wrecker = {
				name = "THE WRECKER",
				color = { 255, 160, 60 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 30, 40, 30 },
					skin = { 220, 170, 130 },
					hair = { 30, 30, 30 },
					shape = "messy",
					extras = { "beard" },
				},
			},
			glitter = {
				name = "GLITTERBOMB",
				color = { 255, 120, 220 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 90, 30, 80 },
					skin = { 170, 120, 90 },
					hair = { 200, 170, 240 },
					shape = "slick",
					extras = { "mask" },
				},
			},
			-- Gale Warning's villain (the free event, 2026-11-23, EL 873): a weather-crew robot officer that bottles the
			-- city's wind; talks in capitals like the other machines
			squall = {
				name = "CAPTAIN SQUALL",
				color = { 150, 220, 210 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 30, 60, 70 },
					skin = { 150, 160, 175 },
					hair = { 60, 70, 80 },
					shape = "slick",
					extras = { "cap" },
				},
			},
			censor = {
				name = "THE CENSOR",
				color = { 200, 200, 210 },
				style = "broadcast",
				blip = "guideFake",
				portrait = {
					bg = { 20, 20, 26 },
					skin = { 210, 200, 196 },
					hair = { 40, 40, 46 },
					shape = "slick",
					extras = { "tie", "blackbar" },
				},
			},
			-- The origin lines (lore step 11). The Ashgrove Test: Doctor Holloway on the lab's speakers and in his
			-- rig (silver slicked hair, spectacles).
			holloway = {
				name = "DOCTOR HOLLOWAY",
				color = { 80, 220, 230 },
				style = "broadcast",
				blip = "guideFake",
				portrait = {
					bg = { 26, 40, 60 },
					skin = { 241, 194, 160 },
					hair = { 175, 180, 190 },
					shape = "slick",
					extras = { "spectacles" },
				},
			},
			-- Starblood Calling: the Voidhound's cold machine voice (an antenna helm, a single purple visor)
			voidhound = {
				name = "THE VOIDHOUND",
				color = { 190, 90, 255 },
				style = "broadcast",
				blip = "guideFake",
				portrait = {
					bg = { 20, 16, 40 },
					skin = { 70, 60, 110 },
					hair = { 40, 44, 60 },
					shape = "helmet",
					extras = { "visor" },
				},
			},
			-- The Last Owner: Morrow the Mirage (top hat, masquerade mask) and Ambrose the Astonishing, the
			-- relic's last owner, an old stage magician with a white beard
			morrow = {
				name = "MORROW",
				color = { 120, 80, 220 },
				style = "broadcast",
				blip = "guideFake",
				portrait = {
					bg = { 30, 20, 50 },
					skin = { 255, 236, 220 },
					hair = { 24, 24, 28 },
					shape = "slick",
					extras = { "tophat", "mask" },
				},
			},
			ambrose = {
				name = "AMBROSE",
				color = { 230, 190, 60 },
				style = "person",
				blip = "guideLodestar",
				portrait = {
					bg = { 60, 30, 50 },
					skin = { 224, 172, 130 },
					hair = { 245, 245, 245 },
					shape = "messy",
					extras = { "beard" },
				},
			},
			-- Suit Recall: Clawback on his repo crew's loudspeakers (ball cap, horseshoe moustache)
			clawback = {
				name = "CLAWBACK",
				color = { 230, 190, 60 },
				style = "broadcast",
				blip = "guideFake",
				portrait = {
					bg = { 50, 46, 30 },
					skin = { 198, 140, 100 },
					hair = { 80, 50, 30 },
					shape = "slick",
					extras = { "cap", "moustache" },
				},
			},
			-- The Taken Master: Gale (a wild mane, a headband, a scar) and Master Hoshi (a grey beard, a headband)
			gale = {
				name = "GALE",
				color = { 40, 190, 170 },
				style = "person",
				blip = "guideFake",
				portrait = {
					bg = { 20, 50, 56 },
					skin = { 224, 172, 130 },
					hair = { 55, 58, 66 },
					shape = "messy",
					extras = { "headband", "scar" },
				},
			},
			hoshi = {
				name = "MASTER HOSHI",
				color = { 245, 245, 245 },
				style = "person",
				blip = "guideLodestar",
				portrait = {
					bg = { 50, 40, 36 },
					skin = { 241, 194, 160 },
					hair = { 175, 180, 190 },
					shape = "slick",
					extras = { "beard", "headband" },
				},
			},
		},
		-- the three guides: each has its own blip and portrait
		guides = { "lodestar", "patch", "crane" },
		tags = { radio = "RADIO", broadcast = "ON AIR" },
		maxChars = 120, -- a line fits a phone's subtitle box (3 to 4 short rows)
		-- the queue: a line shows base + chars * perChar seconds (min to max); a camera beat's lines stay until
		-- the next (at most `hold`); open-world lines wait while a camera beat runs, and go stale after `ttl`
		-- handover (EL 894): when a mission stage ends, the line still showing from it ends within this many seconds
		queue = {
			base = 1.2,
			perChar = 0.055,
			min = 3,
			max = 7,
			hold = 6,
			ttl = 25,
			catchUp = 6,
			handover = 1.5,
		},
		-- the box: centred under the letterbox on a camera beat; in play, the widest free spot clear of the
		-- action buttons, the HUD's status corner and the top row (Shared.GuidePlan.box)
		box = { maxW = 560, minW = 250, h = 84, hCompact = 78, portrait = 56, letterbox = 0.1 },
		-- where the lore doc puts each guide (mission numbers): Lodestar pulls you out in the prologue and runs
		-- the safehouse; Patch is on the radio in every mission
		appears = { lodestar = { 1, 2, 10, 11, 12, 14, 16, 17 }, patch = { 1, 2, 3, 4, 5, 6 } },
		-- Patch on the radio in the open world (outside missions and the prologue; the "Guide radio" setting
		-- turns it off): at most one line every `gap` seconds; firstIncident and firstBoss once a session;
		-- unlock[n] when a level-up opens mission n; idle[n] when the hero stands still `idle` seconds with
		-- mission n pinned in the Journal (again after `idleRepeat`); afterAct1 `afterAct` seconds after the
		-- ending broadcast. A stage line in a mission plays only if the stage began under `stageLate` s ago.
		radio = {
			gap = 45,
			idle = 75,
			idleRepeat = 300,
			idleMove = 8, -- studs: moving less than this counts as standing still
			afterAct = 3,
			stageLate = 8,
			powerWait = 120, -- first-30: a level-up's POWERS line waits this long for the radio to be free
			lines = {
				firstIncident = {
					who = "patch",
					hero = "Trouble on the radar! Somebody needs a hand. Go be a hero!",
					villain = "Trouble on the radar. Messy, loud and profitable. Your kind of thing.",
				},
				-- first-30 (2026-11-20): the level the Contract Board opens at (GuidePlan.boardAt), once a session
				boardOpen = {
					who = "patch",
					hero = "Level up! The Contract Board is open at every safehouse. Look for the S on your MAP!",
					villain = "Level up! The Contract Board is open. Paying jobs at any safehouse, the S on your MAP.",
				},
				firstBoss = {
					who = "patch",
					hero = "Something HUGE just landed! Not one of Crane's, I think. Team up!",
					villain = "Something huge just landed. Big things drop big loot. Just saying.",
				},
				unlock = {
					[2] = {
						who = "patch",
						hero = "Old Star's waiting under the plaza. The Safehouse mission is open!",
						villain = "Old Star wants a word under the plaza. The Safehouse mission is open.",
					},
					[3] = {
						who = "patch",
						hero = "Level up! Something's wrong at the bridge. Framed is in your Journal.",
						villain = "Level up! A bridge, a fake and armored trucks. Framed is in your Journal.",
					},
					[4] = {
						who = "patch",
						hero = "Level up! A rooftop alarm keeps pinging your name. The Copy is open.",
						villain = "Level up! A fence wants a rooftop meet. The Copy is open.",
					},
					[5] = {
						who = "patch",
						hero = "Level up! Crane Tower's mast is calling. The Signal is open.",
						villain = "Level up! Crane Tower runs every screen in town. The Signal is open.",
					},
					[6] = {
						who = "patch",
						hero = "Level up! Bulwark's big show is coming. Live is open. Time to crack a face.",
						villain = "Level up! Bulwark's big show is coming. Live is open. Let's ruin it.",
					},
					[7] = {
						who = "patch",
						hero = "Level up! Act 2 is here. Hunters are sweeping the city. Most Wanted is open.",
						villain = "Level up! Act 2. The Chairman has a prison van job. Most Wanted is open.",
					},
					[8] = {
						who = "patch",
						hero = "Level up! I traced the fakes' parts to a plant at the Docks. The Line is open.",
						villain = "Level up! A Crane plant at the Docks, with a priceless core. The Line is open.",
					},
					[9] = {
						who = "patch",
						hero = "Level up! I found where Crane keeps his secrets. The Archive is open.",
						villain = "Level up! Crane's private archive, full of leverage. The Archive is open.",
					},
					[10] = {
						who = "patch",
						hero = "Level up! June's file points at the Vigil's old training grounds. The Old Grounds is open.",
						villain = "Level up! Old Vigil Spark tech, just lying in some ruins. The Old Grounds is open.",
					},
					[11] = {
						who = "patch",
						hero = "Level up! Old Star wants to talk. In the park. Confession is open.",
						villain = "Level up! The old hero has a confession to make. Confession is open.",
					},
					[12] = {
						who = "patch",
						hero = "Level up! Crane's going on air at the Hero Hall tonight. Stolen Light is open.",
						villain = "Level up! Crane's big broadcast. His office will be empty. Stolen Light is open.",
					},
					-- Act 3 (2026-11-22, DRAFT)
					[13] = {
						who = "patch",
						hero = "Level up! Act 3. Sparks are vanishing all over the city. Taken is open.",
						villain = "Level up! Act 3. Crane's bottling Sparks in a vault. Taken is open.",
					},
					[14] = {
						who = "patch",
						hero = "Level up! The Syndicate wants a truce. I know. Uneasy Truce is open.",
						villain = "Level up! The Chairman wants to meet the Vigil. Uneasy Truce is open.",
					},
					[15] = {
						who = "patch",
						hero = "Level up! Every fake in town just switched on. Guardian Protocol is open.",
						villain = "Level up! Crane's fakes are on our streets. Guardian Protocol is open.",
					},
					[16] = {
						who = "patch",
						hero = "Level up! Time to storm Crane's tower. Hero Hall is open.",
						villain = "Level up! Crane's tower, ripe for the taking. Hero Hall is open.",
					},
					[17] = {
						who = "patch",
						hero = "Level up! The core's at the top of the tower. The Core is open.",
						villain = "Level up! The core's full of stolen Sparks. The Core is open.",
					},
					[18] = {
						who = "patch",
						hero = "Level up! This is it. For Old Star. Become One is open.",
						villain = "Level up! One fight left, then the tower is ours. Become One is open.",
					},
				},
				idle = {
					[2] = {
						who = "patch",
						hero = "Psst. Old Star's waiting under the plaza. The Safehouse is pinned in your Journal!",
						villain = "Psst. Old Star's deal is still on the table. Safehouse, in your Journal.",
					},
					[3] = {
						who = "patch",
						hero = "Radiant's up to something at the bridge. Framed is pinned in your Journal.",
						villain = "Those armored trucks won't loot themselves. Framed is in your Journal.",
					},
					[4] = {
						who = "patch",
						hero = "That rooftop alarm is still going off. The Copy is in your Journal.",
						villain = "Your fence is still waiting on that roof. The Copy is in your Journal.",
					},
					[5] = {
						who = "patch",
						hero = "Crane Tower's mast won't hack itself. The Signal is in your Journal.",
						villain = "Every screen in town, for a price. The Signal is in your Journal.",
					},
					[6] = {
						who = "patch",
						hero = "Bulwark's show is tonight. Live is pinned in your Journal. Let's go!",
						villain = "Bulwark's show is tonight. Live is in your Journal. Bring a crowbar.",
					},
					[7] = {
						who = "patch",
						hero = "A Spark family is hiding from the hunters. Most Wanted is pinned in your Journal.",
						villain = "That prison van won't open itself. Most Wanted is in your Journal.",
					},
					[8] = {
						who = "patch",
						hero = "The fake factory is still running. The Line is pinned in your Journal.",
						villain = "That copier core is still sitting there. The Line is in your Journal.",
					},
					[9] = {
						who = "patch",
						hero = "Crane's archive is still sealed. The Archive is pinned in your Journal.",
						villain = "That archive won't rob itself. The Archive is in your Journal.",
					},
					[10] = {
						who = "patch",
						hero = "The Old Grounds are waiting. I don't want to go either. It's in your Journal.",
						villain = "Old Vigil tech, rusting away. The Old Grounds is in your Journal.",
					},
					[11] = {
						who = "patch",
						hero = "Old Star's still waiting in the park. Confession is pinned in your Journal.",
						villain = "The old hero's confession won't wait forever. It's in your Journal.",
					},
					[12] = {
						who = "patch",
						hero = "Crane's broadcast is about to start. Stolen Light is pinned in your Journal.",
						villain = "Crane's office, empty all night. Stolen Light is in your Journal.",
					},
					[13] = {
						who = "patch",
						hero = "People are still missing. Taken is pinned in your Journal.",
						villain = "All those bottled Sparks, just sitting there. Taken is in your Journal.",
					},
					[14] = {
						who = "patch",
						hero = "The Syndicate's still waiting on the roofs. Uneasy Truce is in your Journal.",
						villain = "Don't keep the Chairman waiting. Uneasy Truce is in your Journal.",
					},
					[15] = {
						who = "patch",
						hero = "The fakes are still herding people. Guardian Protocol is in your Journal.",
						villain = "Fakes on our turf. Guardian Protocol is in your Journal.",
					},
					[16] = {
						who = "patch",
						hero = "Hero Hall won't storm itself. It's pinned in your Journal.",
						villain = "Vanta wants that tower. Hero Hall is in your Journal.",
					},
					[17] = {
						who = "patch",
						hero = "Old Star's waiting at the lifts. The Core is in your Journal.",
						villain = "The core won't wait. The Core is in your Journal.",
					},
					[18] = {
						who = "patch",
						hero = "Crane's still up there. For Old Star. Become One is in your Journal.",
						villain = "One fight from the top of the city. Become One is in your Journal.",
					},
				},
				-- first-30 (2026-11-20): a level-up that opens a skill slot or a move training rank (GuidePlan.powerAt);
				-- nothing else told a new hero about the third slot and rank 1 at level 5. Once a session per level;
				-- waits out the gap (after a mission unlock line on the same level) for up to `powerWait` s.
				-- first-30: a side quest chain opened (GuidePlan.newSideQuest): %s is the chain's name (fixed text)
				sqOpen = {
					who = "patch",
					hero = "A new side quest just opened! Look for the gold mark on your MAP.",
					villain = "A new job just opened. Find the gold mark on your MAP.",
				},
				powerBoth = {
					who = "patch",
					hero = "Level up! A new power slot AND move training just opened. Tap POWERS!",
					villain = "Level up. New power slot, new move training. Tap POWERS and get scarier.",
				},
				powerSlot = {
					who = "patch",
					hero = "Level up! You've got room for another power. Tap POWERS!",
					villain = "Level up. Room for one more power. Tap POWERS.",
				},
				-- (2026-11-26, Lane B: the rank line now waits until the hero can pay for the rank, the missions lane's
				-- pass 25, so it may play well after the level-up: it says you can afford it, not "Level up!")
				powerRank = {
					who = "patch",
					hero = "You can afford new move training now! Open POWERS and go faster, hero!",
					villain = "You've got the Credits for move training. Open POWERS. Faster getaways!",
				},
				-- lore step 9: the rare Your double world event starts on this hero (it skips the gap; GuidePlan.URGENT)
				double = {
					who = "patch",
					hero = "Uh oh. There are TWO of you on my scanner. A fake copied you again. Crack its face!",
					villain = "Two of you on my scanner? A fake stole your face. Nobody steals from you. Smash it!",
				},
				afterAct1 = {
					who = "patch",
					hero = "Public enemy number one? Old Star says that means we're winning. Lie low, hero.",
					villain = "Public enemy number one! The Syndicate is throwing you a party. Probably.",
				},
			},
		},
		-- Lodestar in person in the Vigil's HQ, The Safehouse (the hero's HQ cell; he keeps away from the Foundry): a Talk
		-- prompt `at` (x, z from the cell centre), each talk the next line of the rotation for the story so
		-- far (the first tier whose `from` is at or under the next mission's number; 7 when Act 1 is done).
		lodestar = {
			at = { 14, -30 },
			range = 12,
			prompt = "Talk",
			spawnFor = 60, -- seconds the Dev panel's Lodestar stays
			talk = {
				{
					from = 1,
					lines = {
						"You found the Safehouse. Rest a minute. The tunnel run is in your Journal.",
						"The kid talks a lot. Listen anyway. Patch is never wrong about Crane.",
						"Your Spark woke up the hard way. Mine did too.",
					},
				},
				{
					from = 3,
					lines = {
						"The fakes stage the disasters, then take the bows. Watch for the cracks.",
						"Save people first. Footage second. Pride never.",
						"Patch made you a badge? Wear it. It means a lot to the kid.",
					},
				},
				{
					from = 5,
					lines = {
						"If the city won't believe us, we show them. Every screen at once.",
						"I once fought a fake wearing a friend's face. Don't let it stop your swing.",
						"Old Star. The kid thinks I don't know about that name.",
					},
				},
				{
					from = 7,
					lines = {
						"Public enemy number one. Welcome to the Vigil, for real this time.",
						"A new law changes nothing. We protect this city anyway.",
						"Crane's next move is coming. Rest while you can, rookie.",
					},
				},
				-- Act 2 (2026-11-22, DRAFT): after The Line asks about Crane's sister, after the Old Grounds, after
				-- the confession (he keeps his promise to Act 3 in the last line), and after Act 2
				{
					from = 9,
					lines = {
						"Crane said that about his sister? ...Not now, rookie. Soon.",
						"Some doors are hard to open. Patch will find this one before I'm ready.",
						"Train hard. But listen to your Spark. Never push it past what it can hold.",
					},
				},
				{
					from = 11,
					lines = {
						"You saw the Old Grounds. I won't make you wait any longer. The park.",
						"I've had years to find the words. They're still not good enough.",
						"Whatever you think of me tomorrow, you earned the truth.",
					},
				},
				{
					from = 12,
					lines = {
						"I can't give June back. But I can stand between Crane and the rest of you.",
						"If it comes to it, my Spark is the last thing I have to give. I'll give it.",
						"Thank you for still being here. It means more than I can say.",
					},
				},
				{
					from = 13,
					lines = {
						"Crane has a Spark of his own now. A stolen one. This is on me to stop.",
						"The city boos me. Good. Let them watch me make it right.",
						"Rest, rookie. What comes next will need all of us.",
					},
				},
				-- Act 3 (2026-11-22, DRAFT): after Taken, the truce, Guardian Protocol and Hero Hall (his last words
				-- before The Core). After The Core he is gone (`gone` below)
				{
					from = 14,
					lines = {
						"Crane's bottling Sparks like June's. I won't let one more of them go out.",
						"The Syndicate wants to talk. I don't like it. I'll go anyway.",
						"Patch hasn't slept in two days. Make him eat something.",
					},
				},
				{
					from = 15,
					lines = {
						"Duchess Vanta. Twenty years I chased the Chairman. Should have checked the Opal Room.",
						"A truce isn't trust. But tonight it's enough.",
						"Whatever Crane does next, he'll do it big. Be ready.",
					},
				},
				{
					from = 16,
					lines = {
						"The city saw the truth. Some of them even waved at me today.",
						"Hero Hall. I took my oath in that lobby, a long time ago.",
						"Radiant, Bulwark, Skylance. He'll send them all. Don't let their faces fool you.",
					},
				},
				{
					from = 17,
					lines = {
						"If I don't come back down from that tower, the Safehouse is yours. Look after Patch.",
						"June would be older than you now. She'd have been the best of us.",
						"I've been carrying this for ten years. Tomorrow I put it down.",
					},
				},
			},
			-- (polish pass 10, nate: "choices don't matter") every second talk remembers one of your picks by name, the
			-- newest first: a row plays once its `from` (the next mission's number) is reached and your pick matches.
			-- DRAFT lines, nate to approve.
			remember = {
				{
					when = { 4, 1 },
					from = 3,
					text = "The kid you pulled clear at the Ceremony drew you a picture. Patch pinned it up.",
				},
				{
					when = { 4, 2 },
					from = 3,
					text = "That news crew you caught still runs your save on loop. Crane hates it.",
				},
				{
					when = { 5, 1 },
					from = 4,
					text = "You trusted me with your real name. I haven't said it out loud once. I never will.",
				},
				{
					when = { 5, 2 },
					from = 4,
					text = "Keep your name close, rookie. I kept mine for years. It kept me alive.",
				},
				{
					when = { 1, 1 },
					from = 5,
					text = "The bridge crews waved at me today. They remember who stopped that train.",
				},
				{
					when = { 1, 2 },
					from = 5,
					text = "You went after the fake on the bridge. Bold. Just never let the people pay for it.",
				},
				{
					when = { 3, 1 },
					from = 6,
					text = "Patch keeps your twin's core on his desk. He talks to it. Don't tell him I told you.",
				},
				{
					when = { 3, 2 },
					from = 6,
					text = "No more copies of you out there. Good. One of you is plenty, rookie.",
				},
				{
					when = { 2, 1 },
					from = 7,
					text = "You trusted the insider and she came through. Trust is a muscle. Keep using it.",
				},
				{
					when = { 2, 2 },
					from = 7,
					text = "You tested the insider. Smart. Lonely, sometimes, but smart.",
				},
				{
					when = { 6, 1 },
					from = 8,
					text = "Your face is on every scanner now. You did it so people would believe. I know the cost.",
				},
				{
					when = { 6, 2 },
					from = 8,
					text = "Keep the mask on. The day it comes off should be your choice, not Crane's.",
				},
				{
					when = { 7, 1 },
					from = 9,
					text = "The tunnel families send soup to the Safehouse now. Patch eats all of it.",
				},
				{
					when = { 7, 2 },
					from = 9,
					text = "Over the roofs with a whole family behind you. I couldn't have run it better.",
				},
				{
					when = { 8, 1 },
					from = 10,
					text = "You blew up Crane's copier line. Every fake he loses now is one he can't replace.",
				},
				{
					when = { 8, 2 },
					from = 10,
					text = "Patch's tracker is still in Crane's line. Every new fake, we know where it stands.",
				},
				{
					when = { 9, 1 },
					from = 11,
					text = "You brought me June's file. I read it every night. It was time someone made me.",
				},
				{
					when = { 9, 2 },
					from = 12,
					text = "You held June's file back until you were sure. I'd have done the same.",
				},
				{
					when = { 10, 1 },
					from = 12,
					text = "I watched June's record again last night. Thank you for saving it.",
				},
				{
					when = { 10, 2 },
					from = 12,
					text = "You shut that replay down. Some nights I'm glad I can't watch it again.",
				},
				{
					when = { 11, 1 },
					from = 13,
					text = "You stood by me when the whole city didn't. I won't forget it, rookie.",
				},
				{
					when = { 11, 2 },
					from = 13,
					text = "You stepped away for a while. Fair. You came back. That's what counts.",
				},
				{
					when = { 12, 1 },
					from = 14,
					text = "You chased Crane's drone and got the flight log. That's how we found the Vault.",
				},
				{
					when = { 12, 2 },
					from = 14,
					text = "The crowd you shielded calls the Safehouse line now. Sightings, thank-yous. Patch logs them all.",
				},
				{
					when = { 13, 1 },
					from = 15,
					text = "The prisoners you freed are home. One asked me to thank you. So. Thank you.",
				},
				{
					when = { 13, 2 },
					from = 15,
					text = "You smashed those cells first. Hard call. Crane can't bottle anyone in them again.",
				},
				{
					when = { 14, 1 },
					from = 16,
					text = "You shared Patch's intel with the Syndicate. I'd never have dared. It worked.",
				},
				{
					when = { 14, 2 },
					from = 16,
					text = "You kept Patch's best maps from Vanta. Good instinct. She'd do the same to us.",
				},
				{
					when = { 15, 1 },
					from = 17,
					text = "The hospital nurses sent a card. It's addressed to 'the one who stayed'.",
				},
				{
					when = { 15, 2 },
					from = 17,
					text = "The kids' banner from the school is up in the Safehouse. Don't let Patch take it down.",
				},
				{
					when = { 16, 1 },
					from = 17,
					text = "You spared the gatekeepers' cores. There are real Sparks in them. That matters.",
				},
				{
					when = { 16, 2 },
					from = 17,
					text = "You smashed the gatekeepers' cores. Whatever Crane builds next, it won't be from those.",
				},
			},
			-- Act 3 (lore "Lodestar's fate": after The Core he is gone from the HQ): once The Core is cleared (the next
			-- mission at or past `from`) his figure is not drawn; his star stands where he used to, and Patch talks
			-- there instead (GuideClient's memorial: Art.Story2 StoryMemorial, the plinth with his star). DRAFT lines.
			gone = {
				from = 18,
				prompt = "Remember",
				lines = {
					"He used to stand right here and pretend not to listen to me. ...I miss that.",
					"Old Star left the Safehouse to you, you know. Don't let the plants die.",
					"Every time a Spark comes home, I think: that one's for him.",
				},
				-- (polish pass 10) Patch at the memorial remembers your picks too (every second talk; DRAFT)
				remember = {
					{
						when = { 6, 1 },
						from = 18,
						text = "You showed your face to the whole city on Live. Old Star was so proud of that.",
					},
					{
						when = { 17, 1 },
						from = 18,
						text = "You've still got his star, haven't you? Keep it. He'd want it flying.",
					},
					{
						when = { 17, 2 },
						from = 18,
						text = "You left his star with him. It shines right here every night. Thank you.",
					},
					{
						when = { 18, 1 },
						from = 19,
						text = "You played Silas June's message. Old Star would have cried. He'd say he didn't.",
					},
					{
						when = { 18, 2 },
						from = 19,
						text = "Silas never heard June's message. I keep a copy, in case you change your mind.",
					},
				},
			},
		},
	},
	-- Every-screen news flashes (a toast for everyone in the server); %s is the fake's name
	news = { unmask = "BREAKING: %s IS A ROBOT FAKE" },
	-- What a side that finished its job reads while the other side is still on theirs
	wait = {
		hero = "Cover the Syndicate while they finish their job",
		villain = "Let the Vigil finish their job",
	},

	-- Reputation tracks (spec: Faction reputation): ranks at 100, 300, 600, 1,000 and 1,500. The save keeps
	-- the points as a list in this order (vigil was "league" before nate's lore, 2026-11-17: same slot).
	-- labels: what players read (Vigil rep is Trust, Syndicate rep is Fear); word: the short form.
	rep = {
		order = { "vigil", "syndicate", "city" },
		labels = { vigil = "Vigil Trust", syndicate = "Syndicate Fear", city = "City Reputation" },
		words = { vigil = "Trust", syndicate = "Fear", city = "Reputation" },
		ranks = { 100, 300, 600, 1000, 1500 },
		rescue = 5,
		mission = 50,
	},

	-- Act 2's boss-lite fights (Everything Left 303, 2026-11-22): a mission `boss` step with `script` runs Shared.FakeBoss
	-- on one of these (the same shape as opening.boss; MissionService.scriptTick drives it). Its robot keeps its own
	-- AI; on top, one telegraphed move every few seconds aimed at the nearest member: phase 1 the lane (`dash`),
	-- phase 2 the circles (`rain`) between lanes, phase 3 the ring (`cyclone`) and a twin lane, faster. A lane ends
	-- a few studs past the hero and leaves the boss STUCK, a ring leaves it DIZZY: it stands still `stuck` / `dizzy`
	-- s taking `exposed` times damage (EnemyService.expose; the device's word is openWords[id]). A phase break holds
	-- it untouchable `breakFor` s while its voice shouts (the step's `shouts`) and `drones` come in. `arena`: how far
	-- from the step's boss point a lane may carry it. `hurt` is a fraction of the hero's max health. Its own sidestep is
	-- off (no blinking away mid-combo). Moves and names are DRAFT (Claude's, nate to approve).
	-- (2026-12-25) what follows a scripted boss's move from phase 2 on, at levels the difficulty curve reaches
	-- (Shared.FakeBoss.after): the lane it charged breaks open along its length, and in phase 3 the ground bursts under
	-- the hero after a ring. warn: seconds to get out; hurt: a share of the hero's health
	bossAfter = {
		wake = { id = "FloorBreak", count = 4, r = 7, warn = 1.15, hurt = 0.07, short = 12 },
		echo = { id = "GroundBurst", count = 4, spread = 12, r = 6, warn = 1.2, hurt = 0.07 },
	},
	bossScripts = {
		-- Act 1's fights (2026-11-23, Everything Left 884; nate: "these boss fights aren't hitting"): the famous fakes
		-- and the Act 1 bosses on move lists too (Shared.FakeBoss.build), slower to read than Act 2's for new heroes
		-- (1.3 s+ warnings, a tenth of health a hit at most), every phase with a move that leaves an opening. A
		-- fake's fight ends at its face crack (Config.Enemies.fakes.crack, half health), so its phase lines sit
		-- above it. DRAFT move names.
		-- Radiant, the golden flyer: a sun dive down a lane that grounds it, light bolts on and round you, then a
		-- flare off its whole body
		radiant = {
			phases = { 0.84, 0.67 },
			first = 3,
			gap = { 2.6, 2.3, 2 },
			breakFor = 1.6,
			afterBreak = 1,
			arena = 70,
			moves = { { "dive", "bolts" }, { "bolts", "dive", "cross" }, { "flare", "dive", "bolts" } },
			attacks = {
				dive = {
					id = "GoldenDive",
					shape = "lines",
					reach = true,
					dash = true,
					length = 60,
					min = 20,
					past = 6,
					width = 9,
					warn = 1.5,
					warnFast = 1.2,
					hurt = 0.1,
					open = 3,
				},
				bolts = {
					id = "SunBolts",
					shape = "circles",
					count = 4,
					spread = 12,
					r = 6,
					warn = 1.6,
					hurt = 0.08,
				},
				cross = {
					id = "SunCross",
					shape = "lines",
					n = 4,
					around = true,
					length = 50,
					width = 7,
					warn = 1.5,
					hurt = 0.09,
				},
				flare = { id = "GoldenFlare", shape = "ring", r = 15, warn = 1.5, hurt = 0.1, open = 2.6 },
			},
			exposed = 1.6,
		},
		-- Bulwark, the giant tank: a shield charge that wedges, shield quakes down three lanes, then a stomp
		bulwark = {
			phases = { 0.84, 0.67 },
			first = 3,
			gap = { 2.8, 2.4, 2.1 },
			breakFor = 1.8,
			afterBreak = 1,
			arena = 70,
			moves = {
				{ "charge", "quake" },
				{ "quake", "charge", "rubble" },
				{ "stomp", "charge", "rubble" },
			},
			attacks = {
				charge = {
					id = "TowerCharge",
					shape = "lines",
					reach = true,
					dash = true,
					length = 56,
					min = 20,
					past = 6,
					width = 10,
					warn = 1.5,
					warnFast = 1.2,
					hurt = 0.11,
					open = 3.2,
				},
				quake = {
					id = "TowerQuake",
					shape = "lines",
					n = 3,
					fan = 30,
					length = 55,
					width = 8,
					warn = 1.6,
					hurt = 0.09,
				},
				rubble = {
					id = "TowerRubble",
					shape = "circles",
					count = 4,
					spread = 13,
					r = 7,
					warn = 1.7,
					hurt = 0.08,
				},
				stomp = { id = "TowerStomp", shape = "ring", r = 17, warn = 1.5, hurt = 0.11, open = 2.8 },
			},
			exposed = 1.6,
		},
		-- Skylance, the fast spear thrower (half built): a lance dash that sticks, a spear fan, then a cyclone
		skylance = {
			phases = { 0.84, 0.67 },
			first = 3,
			gap = { 2.4, 2.1, 1.9 },
			breakFor = 1.6,
			afterBreak = 1,
			arena = 70,
			moves = { { "lance", "fan" }, { "rain", "lance", "fan" }, { "cyclone", "lance", "rain" } },
			attacks = {
				lance = {
					id = "LanceDash",
					shape = "lines",
					reach = true,
					dash = true,
					length = 64,
					min = 20,
					past = 6,
					width = 8,
					warn = 1.4,
					warnFast = 1.1,
					hurt = 0.1,
					open = 2.8,
				},
				fan = {
					id = "LanceFan",
					shape = "lines",
					n = 3,
					fan = 22,
					reach = true,
					length = 60,
					min = 22,
					past = 6,
					width = 7,
					warn = 1.4,
					hurt = 0.08,
				},
				rain = {
					id = "SpearRain",
					shape = "circles",
					count = 5,
					spread = 12,
					r = 6,
					warn = 1.5,
					hurt = 0.08,
				},
				cyclone = { id = "Cyclone", shape = "ring", r = 14, warn = 1.4, hurt = 0.1, open = 2.6 },
			},
			exposed = 1.6,
		},
		-- The Signal's Warden (big, slow, a front shield): a shield ram, a slam down a lane, then a spin
		warden = {
			phases = { 0.7, 0.4 },
			first = 3,
			gap = { 2.8, 2.4, 2.1 },
			breakFor = 1.8,
			afterBreak = 1,
			arena = 70,
			drones = { phase = 2, kind = "SparkDrone", count = 2 },
			moves = { { "ram", "slam" }, { "slam", "ram", "sparks" }, { "spin", "ram", "sparks" } },
			attacks = {
				ram = {
					id = "WardenRam",
					shape = "lines",
					reach = true,
					dash = true,
					length = 56,
					min = 20,
					past = 6,
					width = 10,
					warn = 1.5,
					warnFast = 1.2,
					hurt = 0.11,
					open = 3,
				},
				slam = {
					id = "WardenSlam",
					shape = "lines",
					reach = true,
					length = 60,
					min = 24,
					past = 8,
					width = 9,
					warn = 1.6,
					hurt = 0.1,
					open = 2,
				},
				sparks = {
					id = "WardenSparks",
					shape = "circles",
					count = 4,
					spread = 12,
					r = 6,
					warn = 1.6,
					hurt = 0.08,
				},
				spin = { id = "WardenSpin", shape = "ring", r = 15, warn = 1.5, hurt = 0.1, open = 2.6 },
			},
			exposed = 1.6,
		},
		-- Wanted's hunter captain: a tackle that skids out, a net volley, then a rally shout ring
		hunter = {
			phases = { 0.7, 0.4 },
			first = 3,
			gap = { 2.6, 2.3, 2 },
			breakFor = 1.6,
			afterBreak = 1,
			arena = 70,
			drones = { phase = 2, kind = "Interceptor", count = 2 },
			moves = { { "tackle", "nets" }, { "nets", "tackle", "fan" }, { "shout", "tackle", "nets" } },
			attacks = {
				tackle = {
					id = "HunterTackle",
					shape = "lines",
					reach = true,
					dash = true,
					length = 56,
					min = 20,
					past = 6,
					width = 9,
					warn = 1.4,
					warnFast = 1.1,
					hurt = 0.1,
					open = 2.8,
				},
				nets = {
					id = "NetVolley",
					shape = "circles",
					count = 4,
					spread = 12,
					r = 6,
					warn = 1.5,
					hurt = 0.08,
				},
				fan = {
					id = "HunterFan",
					shape = "lines",
					n = 3,
					fan = 24,
					reach = true,
					length = 56,
					min = 22,
					past = 6,
					width = 7,
					warn = 1.4,
					hurt = 0.08,
				},
				shout = { id = "RallyRoar", shape = "ring", r = 15, warn = 1.4, hurt = 0.1, open = 2.6 },
			},
			exposed = 1.6,
		},
		-- The Archive's Keeper (a Warden): rushes down the aisle and jams in the shelves, then a storm of burning
		-- pages (cartoon paper and sparks), then a shredder spin
		keeper = {
			ids = { dash = "ShelfCharge", rain = "PageStorm", cyclone = "ShredSpin" },
			phases = { 0.7, 0.4 },
			first = 3,
			gap = { 2.2, 1.9, 1.6 },
			breakFor = 1.8,
			afterBreak = 1,
			arena = 70,
			drones = { phase = 2, kind = "SparkDrone", count = 2 },
			attacks = {
				dash = {
					length = 60,
					min = 20,
					past = 8,
					width = 9,
					warn = 1.2,
					warnFast = 1.0, -- (polish pass 2026-11-23: every mission boss telegraph 1 s or more)
					hurt = 0.14,
					spread = 24,
					stuck = 3,
				},
				rain = { count = 5, spread = 12, r = 6, warn = 1.4, hurt = 0.1 },
				cyclone = { r = 15, warn = 1.2, hurt = 0.14, dizzy = 2.2 },
			},
			exposed = 1.6,
		},
		-- The Old Grounds' drill robot (a Brute Bot rewired by Crane): a fist slammed into the ground sends a quake
		-- down the lane (it stays put, fist stuck in the dirt), mortar drills, then a spinning-top whirl
		drill = {
			ids = { dash = "FistQuake", rain = "DrillMortar", cyclone = "SpinTop" },
			phases = { 0.7, 0.4 },
			first = 3,
			gap = { 2.4, 2, 1.7 },
			breakFor = 2,
			afterBreak = 1,
			arena = 80,
			drones = { phase = 2, kind = "Interceptor", count = 2 },
			attacks = {
				dash = {
					length = 70,
					min = 30,
					past = 10,
					width = 10,
					warn = 1.3,
					warnFast = 1,
					hurt = 0.15,
					spread = 26,
					stuck = 3,
					move = false,
				},
				rain = { count = 5, spread = 14, r = 7, warn = 1.5, hurt = 0.11 },
				cyclone = { r = 17, warn = 1.3, hurt = 0.15, dizzy = 2.4 },
			},
			exposed = 1.6,
		},
		-- Stolen Light's riot captain: a shield rush that wedges in the stage floor, a foam barrage (cartoon riot
		-- foam: it splats, never hurts more than a hit), then a shock ring off the shield
		riot = {
			ids = { dash = "ShieldRush", rain = "FoamBarrage", cyclone = "ShockRing" },
			phases = { 0.7, 0.4 },
			first = 3,
			gap = { 2, 1.8, 1.5 },
			breakFor = 1.8,
			afterBreak = 1,
			arena = 90,
			drones = { phase = 2, kind = "ShieldBearer", count = 2 },
			attacks = {
				dash = {
					length = 64,
					min = 22,
					past = 8,
					width = 9,
					warn = 1.1,
					warnFast = 1.0, -- (polish pass 2026-11-23: every mission boss telegraph 1 s or more)
					hurt = 0.14,
					spread = 22,
					stuck = 2.8,
				},
				rain = { count = 6, spread = 13, r = 6, warn = 1.3, hurt = 0.1 },
				cyclone = { r = 16, warn = 1.1, hurt = 0.14, dizzy = 2.2 },
			},
			exposed = 1.6,
		},
		-- Act 3's fights (Everything Left 254, 255, 2026-11-22): scripts with their own move list per phase (`moves`,
		-- Shared.FakeBoss.build: every row its own shape). Every move telegraphs 1 s or more and every phase has a move
		-- that leaves an opening (`open`: stuck, dizzy or spent, hits deal `exposed` times). DRAFT names.
		-- Taken's Collector (a Brute Bot with a tractor claw): a grab beam down a lane that burns out, dropped cells,
		-- a three-claw sweep, then a vacuum spin
		collector = {
			phases = { 0.7, 0.4 },
			first = 3,
			gap = { 2.2, 1.9, 1.6 },
			breakFor = 1.8,
			afterBreak = 1,
			arena = 75,
			drones = { phase = 2, kind = "SparkDrone", count = 2 },
			moves = { { "grab", "drop" }, { "drop", "grab", "sweep" }, { "vacuum", "sweep", "grab" } },
			attacks = {
				grab = {
					id = "GrabBeam",
					shape = "lines",
					reach = true,
					length = 60,
					min = 20,
					past = 6,
					width = 8,
					warn = 1.2,
					warnFast = 1.0, -- (polish pass 2026-11-23: every mission boss telegraph 1 s or more)
					hurt = 0.13,
					open = 2.6,
				},
				drop = {
					id = "CellDrop",
					shape = "circles",
					count = 5,
					spread = 12,
					r = 6,
					warn = 1.4,
					hurt = 0.1,
				},
				sweep = {
					id = "ClawSweep",
					shape = "lines",
					n = 3,
					fan = 25,
					reach = true,
					length = 55,
					min = 20,
					past = 6,
					width = 7,
					warn = 1.3,
					hurt = 0.12,
				},
				vacuum = { id = "VacuumSpin", shape = "ring", r = 15, warn = 1.3, hurt = 0.14, open = 2.2 },
			},
			exposed = 1.6,
		},
		-- Hero Hall's gatekeepers, Mk II (lore: "Radiant, Bulwark and Skylance return upgraded as the gatekeepers"):
		-- each fake's old signature move grown up, plus two new ones
		radiant2 = {
			phases = { 0.7, 0.4 },
			first = 3,
			gap = { 2.1, 1.8, 1.5 },
			breakFor = 1.8,
			afterBreak = 1,
			arena = 70,
			drones = { phase = 2, kind = "SparkDrone", count = 2 },
			moves = { { "dive", "prism" }, { "prism", "dive", "cross" }, { "halo", "cross", "dive" } },
			attacks = {
				dive = {
					id = "SunDive",
					shape = "lines",
					reach = true,
					dash = true,
					length = 65,
					min = 24,
					past = 8,
					width = 9,
					warn = 1.2,
					warnFast = 1.0, -- (polish pass 2026-11-23: every mission boss telegraph 1 s or more)
					hurt = 0.14,
					open = 2.8,
				},
				prism = {
					id = "PrismRain",
					shape = "circles",
					count = 6,
					spread = 13,
					r = 6,
					warn = 1.4,
					hurt = 0.1,
				},
				cross = {
					id = "SolarCross",
					shape = "lines",
					n = 4,
					around = true,
					length = 55,
					width = 7,
					warn = 1.3,
					hurt = 0.13,
				},
				halo = { id = "HaloBurst", shape = "ring", r = 16, warn = 1.2, hurt = 0.14, open = 2.2 },
			},
			exposed = 1.6,
		},
		bulwark2 = {
			phases = { 0.7, 0.4 },
			first = 3,
			gap = { 2.3, 2, 1.7 },
			breakFor = 2,
			afterBreak = 1,
			arena = 70,
			drones = { phase = 2, kind = "ShieldBearer", count = 2 },
			moves = {
				{ "charge", "quake" },
				{ "rubble", "charge", "quake" },
				{ "stomp", "rubble", "charge" },
			},
			attacks = {
				charge = {
					id = "WallCharge",
					shape = "lines",
					reach = true,
					dash = true,
					length = 60,
					min = 20,
					past = 6,
					width = 10,
					warn = 1.2,
					warnFast = 1,
					hurt = 0.15,
					open = 3,
				},
				quake = {
					id = "ShieldQuake",
					shape = "lines",
					n = 3,
					fan = 30,
					length = 60,
					width = 8,
					warn = 1.4,
					hurt = 0.13,
					open = 2,
				},
				rubble = {
					id = "RubbleRain",
					shape = "circles",
					count = 5,
					spread = 14,
					r = 7,
					warn = 1.5,
					hurt = 0.11,
				},
				stomp = { id = "TitanStomp", shape = "ring", r = 18, warn = 1.3, hurt = 0.15, open = 2.4 },
			},
			exposed = 1.6,
		},
		skylance2 = {
			phases = { 0.7, 0.4 },
			first = 3,
			gap = { 2, 1.7, 1.5 },
			breakFor = 1.8,
			afterBreak = 1,
			arena = 70,
			drones = { phase = 2, kind = "Interceptor", count = 2 },
			moves = { { "lance", "fan" }, { "rain", "lance", "fan" }, { "cyclone", "rain", "lance" } },
			attacks = {
				lance = {
					id = "StormLance",
					shape = "lines",
					reach = true,
					dash = true,
					length = 70,
					min = 20,
					past = 8,
					width = 8,
					warn = 1.1,
					warnFast = 1.0, -- (polish pass 2026-11-23: every mission boss telegraph 1 s or more)
					hurt = 0.14,
					open = 2.6,
				},
				fan = {
					id = "SpearFan",
					shape = "lines",
					n = 3,
					fan = 22,
					reach = true,
					length = 64,
					min = 24,
					past = 6,
					width = 7,
					warn = 1.2,
					hurt = 0.12,
				},
				rain = {
					id = "SpearStorm",
					shape = "circles",
					count = 6,
					spread = 12,
					r = 6,
					warn = 1.3,
					hurt = 0.1,
				},
				cyclone = { id = "GaleCyclone", shape = "ring", r = 15, warn = 1.1, hurt = 0.14, open = 2.2 },
			},
			exposed = 1.6,
		},
		-- Become One: Silas Crane in a body of stolen powers (the lore's approved finale, 2026-11-19):
		-- * phase 1 STOLEN LIGHT: one copied power from each archetype, a new one every 20 s (`forms`: a form event
		--   names it, and he calls in Crane Troopers each time), each form its own pair of moves;
		-- * phase 2 FREE THE SPARKS: Spark cells open on his body (`cells`: weak points; his body can't be hurt while
		--   any stand, each one broken frees a Spark and takes his health down, hit them in his openings); a SPARK
		--   GRAB ring on a hero steals one of their skills for a few seconds (`steal`);
		-- * phase 3 OVERLOAD: too many Sparks, too little control (`overload`: slower, hits harder); the floor breaks
		--   up round him and an overload nova leaves him spent the longest. The last hit is the slow-mo finisher.
		crane = {
			phases = { 0.66, 0.33 },
			first = 3.5,
			gap = { 2, 2, 2.4 },
			breakFor = 3,
			afterBreak = 1.2,
			arena = 85,
			forms = {
				every = 20,
				calls = { "SparkDrone", 2 }, -- he calls his troopers in as each new power comes (not the first)
				list = {
					{ id = "Might", name = "STOLEN MIGHT", moves = { "slam", "quake" } }, -- Powerhouse
					{ id = "Storm", name = "STOLEN STORM", moves = { "bolts", "lance" } }, -- Elemental
					{ id = "Rift", name = "STOLEN RIFT", moves = { "star", "bolts" } }, -- Mystic
					{ id = "Shade", name = "STOLEN SHADOW", moves = { "knives", "lance" } }, -- Rogue
					{ id = "Shape", name = "STOLEN SHAPE", moves = { "giant", "quake" } }, -- Shapeshifter
				},
			},
			moves = {
				{ "slam", "lance" },
				{ "grab", "bolts", "star", "lance" },
				{ "collapse", "nova", "quake", "collapse", "lance" },
			},
			cells = { phase = 2, count = 4, hits = 8, ring = 7, lift = 6, spin = 0.6 },
			overload = { phase = 3, dmg = 1.35, slow = 0.7 },
			attacks = {
				slam = { id = "StolenSlam", shape = "ring", r = 15, warn = 1.2, hurt = 0.14, open = 2.2 },
				quake = {
					id = "StolenQuake",
					shape = "lines",
					n = 2,
					fan = 26,
					reach = true,
					length = 70,
					min = 30,
					past = 10,
					width = 9,
					warn = 1.3,
					warnFast = 1,
					hurt = 0.14,
					open = 2.4,
				},
				bolts = {
					id = "StolenBolts",
					shape = "circles",
					count = 5,
					spread = 13,
					r = 6,
					warn = 1.4,
					hurt = 0.1,
				},
				lance = {
					id = "StolenLance",
					shape = "lines",
					reach = true,
					dash = true,
					length = 70,
					min = 22,
					past = 8,
					width = 9,
					warn = 1.2,
					warnFast = 1.0, -- (polish pass 2026-11-23: every mission boss telegraph 1 s or more)
					hurt = 0.14,
					open = 2.6,
				},
				star = {
					id = "StolenStar",
					shape = "lines",
					n = 6,
					around = true,
					jitter = 1,
					length = 60,
					width = 7,
					warn = 1.4,
					hurt = 0.13,
					open = 1.8,
				},
				knives = {
					id = "StolenKnives",
					shape = "lines",
					n = 3,
					fan = 18,
					reach = true,
					length = 64,
					min = 26,
					past = 6,
					width = 6,
					warn = 1.1,
					hurt = 0.12,
				},
				giant = { id = "StolenGiant", shape = "ring", r = 19, warn = 1.4, hurt = 0.15, open = 2.4 },
				grab = {
					id = "SparkGrab",
					shape = "ring",
					onHero = true,
					r = 8,
					warn = 1.2,
					hurt = 0.08,
					steal = 5,
				},
				collapse = {
					id = "FloorBreak",
					shape = "circles",
					scatter = true,
					count = 8,
					spread = 70,
					r = 9,
					warn = 1.8,
					hurt = 0.18,
				},
				nova = { id = "OverloadNova", shape = "ring", r = 24, warn = 1.7, hurt = 0.2, open = 3.2 },
			},
			exposed = 1.6,
		},
	},
	-- the word over a boss in its opening, by move id (FinisherFx; the prologue's spear and cyclone too). DRAFT
	openWords = {
		LanceDash = "STUCK! HIT IT!",
		-- Act 1's fights (EL 884)
		GoldenDive = "GROUNDED! HIT IT!",
		GoldenFlare = "BURNT OUT! HIT IT!",
		TowerCharge = "WEDGED! HIT IT!",
		TowerStomp = "OFF BALANCE! HIT IT!",
		WardenRam = "WEDGED! HIT IT!",
		WardenSlam = "SHIELD STUCK! HIT IT!",
		WardenSpin = "DIZZY! HIT IT!",
		HunterTackle = "SKIDDED OUT! HIT IT!",
		RallyRoar = "WINDED! HIT IT!",
		Cyclone = "DIZZY! HIT IT!",
		ShelfCharge = "JAMMED! HIT IT!",
		ShredSpin = "DIZZY! HIT IT!",
		FistQuake = "FIST STUCK! HIT IT!",
		SpinTop = "DIZZY! HIT IT!",
		ShieldRush = "WEDGED! HIT IT!",
		ShockRing = "SPENT! HIT IT!",
		-- Act 3 (2026-11-22)
		GrabBeam = "BURNT OUT! HIT IT!",
		VacuumSpin = "DIZZY! HIT IT!",
		SunDive = "GROUNDED! HIT IT!",
		HaloBurst = "BURNT OUT! HIT IT!",
		WallCharge = "WEDGED! HIT IT!",
		ShieldQuake = "SHIELD DOWN! HIT IT!",
		TitanStomp = "DIZZY! HIT IT!",
		StormLance = "STUCK! HIT IT!",
		GaleCyclone = "DIZZY! HIT IT!",
		StolenSlam = "DIZZY! HIT HIM!",
		StolenQuake = "FIST STUCK! HIT HIM!",
		StolenLance = "STUCK! HIT HIM!",
		StolenStar = "SPENT! HIT HIM!",
		StolenGiant = "DIZZY! HIT HIM!",
		OverloadNova = "OVERLOADED! HIT HIM!",
	},
	-- Act 3: a mission boss's own look, name and title over its robot (EnemyService.dress, Shared.FakeRules.dress:
	-- the same rows as Config.SideQuests.dress). The gatekeepers' Mk II looks go over the famous fakes' own suits
	-- (`famous`: their faces still crack and read FAKE); Crane's body of stolen powers goes over a Brute Bot (`robot`:
	-- he never cracks, no robot underneath shows: a powered suit lit by stolen Sparks). PLACEHOLDER ART: the creator
	-- pieces and colours until the art pass gives them their own suits. DRAFT names.
	dress = {
		RadiantMk2 = {
			name = "Radiant Mk II",
			title = "Gatekeeper of Hero Hall",
			creature = false,
			famous = true,
			body = {
				metal = { 200, 180, 120 },
				eye = { 255, 120, 60 },
				suit = { 40, 36, 30 },
				trim = { 255, 210, 60 },
			},
			look = {
				gender = 1,
				build = 2,
				height = 4,
				skin = 2,
				hair = 4,
				colors = { 22, 4, 47 }, -- black, gold, electric yellow: the upgrade
				pieces = {
					suit = "Chevron Suit",
					back = "Long Cape",
					hands = "Long Cuffs",
					feet = "Winged Boots",
					emblem = "Burst",
					hat = "Halo",
					shoulders = "Epaulettes",
					belt = "Sash",
					trail = "Sparkle Trail",
					visage = "Shiny Teeth",
					hair = "Blonde Spiked Hair",
				},
				tints = { back = { 22, 4, 0 }, belt = { 4, 0, 0 } },
				mats = { shoulders = "Metal", hands = "Metal" },
			},
		},
		BulwarkMk2 = {
			name = "Bulwark Mk II",
			title = "Gatekeeper of Hero Hall",
			creature = false,
			famous = true,
			body = {
				metal = { 90, 100, 120 },
				eye = { 255, 90, 60 },
				suit = { 30, 30, 40 },
				trim = { 255, 210, 60 },
			},
			look = {
				gender = 1,
				build = 4,
				height = 5,
				skin = 4,
				hair = 22,
				colors = { 21, 4, 1 }, -- charcoal, gold, red
				pieces = {
					suit = "Plated Suit",
					hands = "Armored Gauntlets",
					feet = "Combat Boots",
					shoulders = "Great Pauldrons",
					belt = "Champion Belt",
					arms = "Arm Plates",
					emblem = "Hex Badge",
					visage = "Man Face",
					hair = "Black Short Parted Hair",
				},
				tints = { shoulders = { 4, 21, 0 } },
				mats = { suit = "Metal", shoulders = "Metal" },
			},
		},
		SkylanceMk2 = {
			name = "Skylance Mk II",
			title = "Gatekeeper of Hero Hall",
			creature = false,
			famous = true,
			body = {
				metal = { 170, 185, 200 },
				eye = { 190, 90, 255 },
				suit = { 44, 40, 70 },
				trim = { 80, 255, 255 },
			},
			look = {
				gender = 2,
				build = 1,
				height = 4,
				skin = 3,
				hair = 12,
				colors = { 44, 46, 48 }, -- midnight, cyan glow, ultraviolet
				pieces = {
					suit = "Racer Stripe",
					back = "Wind Scarf",
					hands = "Fingerless Gloves",
					feet = "Tall Boots",
					emblem = "Ring Star",
					shoulders = "Wingtips",
					arms = "Bracers",
					trail = "Streak Trail",
					visage = "Blinky",
					hair = "True Blue Hair",
				},
				tints = { back = { 46, 44, 0 } },
				mats = { arms = "Metal" },
			},
		},
		CraneStolen = {
			name = "Silas Crane",
			title = "Become One",
			creature = false,
			robot = true,
			path = "Light", -- a body of stolen Sparks: drawn in light
			height = 10,
			dmgMult = 1.4,
			body = {
				metal = { 60, 60, 80 },
				eye = { 200, 250, 255 },
				suit = { 30, 34, 50 },
				trim = { 80, 255, 255 },
			},
			look = {
				gender = 1,
				build = 3, -- Heavy: the stolen powers fill him out
				height = 5,
				skin = 1,
				hair = 16,
				colors = { 22, 46, 4 }, -- black, cyan glow, gold
				pieces = {
					suit = "Starfield Suit", -- a suit lit from inside by stolen Sparks
					back = "Long Cape",
					hands = "Armored Gauntlets",
					feet = "Armored Boots",
					shoulders = "Great Pauldrons",
					emblem = "Burst",
					visage = "Know-It-All Grin", -- Crane's own catalog face and hair (Config.NpcLooks.cast.crane)
					hair = "Brown Charmer Hair",
				},
				tints = { back = { 22, 46, 0 } },
				mats = { hands = "Neon", shoulders = "Metal" },
			},
		},
	},
	-- Act 3's SPARK GRAB: what a hero reads when Crane steals one of their skills for a few seconds (%s: its name)
	stealText = "STOLEN: %s!",

	-- Bulwark's battle form (Live, mission 6; the old mission 6 fight reused): 13,500 HP at level 20, scaled by
	-- the party's median level. A BossSim boss with a back shield in phase 2 and pillars that block its laser in
	-- phase 3. (The key stays "warframe" so saves and data stay put.)
	warframe = {
		-- missions lane (nate 2026-11-20: "Bulwark big phase too tanky"): 36,000 -> 13,500, about 7,900 HP for
		-- a level 8 solo hero (60-90 s of hitting plus the shield and pillar phases; Decisions.md)
		-- (polish pass 23) 13,500 at level 20 on 10% a level -> 11,172 at 15 (the same health at 15 and under: about
		-- 7,900 at 8); past 15 it follows the robots' one level curve (BossMath.warframeHp, Formulas.curveScale)
		hp = 11172,
		atLevel = 15,
		summon = { "SparkDrone", 6 }, -- when phase 2 starts
		shieldHits = 3, -- hits on the back weak point that break the phase 2 shield
		pillars = { { -70, -40 }, { 70, -40 }, { -70, 50 }, { 70, 50 }, { 0, -100 }, { 0, 110 } }, -- x, z from the centre
		pillarRadius = 7,
	},
	-- Unlock bits for story and side quest rewards that are not gear (profile.emotes, profile.frames,
	-- profile.props, profile.titles; side quest chains name them in Config.SideQuests)
	-- Bit numbers for unlocks that rewards name (story here, Fame ranks in Config.Pvp). Titles and poses are
	-- M9's wheels; the bits are reserved now so saves never move.
	-- (missions lane 2026-11-23) the quiet stretch from level 25 to 40 (about 35 hours, days 2 to 7: the pacing sim
	-- named nothing between 30 and 40) gets an earned title every few levels; the level-up banner names it
	levelTitles = {
		[28] = "Street Seasoned",
		[32] = "City Fixture",
		[35] = "Skyline Regular",
		[38] = "Old Hand",
	},
	unlocks = {
		emotes = { Salute = 1, Bow = 2, SuperLanding = 20 }, -- landing poses share the emote bits from 20
		frames = { PhotoFrame = 1, FameFrame = 2 },
		props = { CafeSign = 1 },
		-- titles; plate trims share the title bits from 100
		titles = {
			Rookie = 1,
			["Local Name"] = 2,
			Headliner = 3,
			["Big Deal"] = 4,
			["Living Legend"] = 5,
			["Class Dismissed"] = 6, -- side quest chain: The Hero Academy (lore step 11)
			["Curtain Call"] = 7, -- side quest chain: The Gala Heist (lore step 11, chain 2)
			Unwound = 8, -- side quest chain: Wind-Up Lane (lore step 11)
			Uprooted = 9, -- side quest chain: The Harvest King (lore step 11, chain 4)
			Brinebreaker = 10, -- side quest chain: The Salt Dogs (lore step 11, the Coast)
			Undisputed = 11, -- side quest chain: The Pit (lore step 11, chain 6, the Old Quarry)
			["Tide Turner"] = 12, -- side quest chain: The Sunken City (lore step 11, the Underwater chain)
			["True North"] = 13, -- side quest chain: The Last Partner (lore step 11, Lodestar's character line)
			["Found Family"] = 14, -- side quest chain: Finding Lark (lore step 11, Patch's character line)
			Fireproof = 15, -- side quest chain: Hostile Takeover (lore step 11, the Syndicate boss's line)
			["Front Page"] = 16, -- side quest chain: The Scoop (lore step 11, the reporter's character line)
			["Test Passed"] = 17, -- origin line: The Ashgrove Test (Lab, lore step 11)
			Starborn = 18, -- origin line: Starblood Calling (Alien)
			["Relic Keeper"] = 19, -- origin line: The Last Owner (Magic)
			["No Returns"] = 20, -- origin line: Suit Recall (Tech)
			["Lesson Learned"] = 21, -- origin line: The Taken Master (Training)
			-- act1-choices (2026-11-19): the new Act 1 choices' titles (one option of each pair)
			["First Save"] = 22, -- The Ceremony, Vigil: pull the kid clear
			["Medal Snatcher"] = 23, -- The Ceremony, Syndicate: grab the medal
			["True Name"] = 24, -- Safehouse, Vigil: tell Lodestar your real name
			["Chairman's Pick"] = 25, -- Safehouse, Syndicate: take the Chairman's deal
			["Face of Hope"] = 26, -- Live, Vigil: show your face on air
			["Prime Time Threat"] = 27, -- Live, Syndicate: threaten Crane on air
			["Night Light"] = 28, -- side quest chain: Night Shift (Vigil only, 2026-11-22)
			["Double Crosser"] = 29, -- side quest chain: The Double Cross (Syndicate only, 2026-11-22)
			["Fan Favourite"] = 30, -- side quest chain: Fan Mail (Vigil only, 2026-11-22)
			Lightkeeper = 31, -- side quest chain: The Ghost Ferry (Vigil only, 2026-11-22)
			Showstopper = 32, -- side quest chain: Showstopper (Syndicate only, 2026-11-22)
			["Lights On"] = 33, -- side quest chain: The Curfew Bell (Old Town, 2026-11-23)
			["Pier Pressure"] = 34, -- side quest chain: The Iron Tide (Docks, 2026-11-23)
			Windborne = 35, -- event chain: Gale Warning (the free event, 2026-11-23, EL 873)
			["Fire Code"] = 36, -- side quest chain: The Glass Ghost (Uptown, 2026-11-23; 35 is the missions lane's)
			["Good Neighbour"] = 37, -- side quest chain: The Perfect Street (Suburbs, 2026-11-23)
			["High Water"] = 38, -- side quest chain: The Low Tide (Coast, 2026-11-23)
			["Seed Keeper"] = 39, -- side quest chain: The Blue Ribbon (Farmland, 2026-11-23)
			["Mind The Gap"] = 40, -- side quest chain: The Last Train (Downtown, 2026-11-23)
			["Bedrock"] = 41, -- side quest chain: The Rockfall (Old Quarry, 2026-11-23)
			["Deep Water"] = 42, -- side quest chain: Fathom's Finds (Underwater, 2026-11-23)
			["Blue Chip"] = 43, -- side quest chain: The Market Crash (Uptown, 2026-11-23)
			["Fog Cutter"] = 44, -- side quest chain: The Grey Harbour (Docks, 2026-11-23)
			["Sweet Tooth"] = 45, -- side quest chain: The Sweet Shop War (Old Town, 2026-11-23)
			["Clear Signal"] = 46, -- side quest chain: Off the Air (Radio Hill, 2026-11-23)
			-- level milestones (missions lane 2026-11-23, nate's card "Fill the quiet stretch between level 25 and 40":
			-- earned rewards from items that exist; Config.Story.levelTitles names the levels). Bit 46 is Lane B's
			["Street Seasoned"] = 47, -- level 28
			["City Fixture"] = 48, -- level 32
			["Skyline Regular"] = 49, -- level 35
			["Old Hand"] = 50, -- level 38
			["Pack Leader"] = 51, -- side quest chain: The Lost Pets (Suburbs, 2026-11-23)
			["Gull Chaser"] = 52, -- side quest chain: The Gull Raids (Coast, 2026-11-23)
			["UFO Spotter"] = 53, -- side quest chain: The Crop Circles (Farmland, 2026-11-23)
			["Fossil Finder"] = 54, -- side quest chain: The Big Dig (Old Quarry, 2026-11-23)
			["Reef Keeper"] = 55, -- side quest chain: The Glow Reef (Underwater, 2026-11-23)
			["Art Detective"] = 56, -- side quest chain: The Forgeries (Uptown, 2026-11-23)
			["Special Delivery"] = 57, -- side quest chain: The Lost Letters (Old Town, 2026-11-24)
			["Smoke Eater"] = 58, -- side quest chain: The Firebug (Downtown, 2026-11-24)
			["High Flyer"] = 59, -- side quest chain: The Kite Festival (Radio Hill, 2026-11-24)
			["Turtle Guard"] = 60, -- side quest chain: The Bottle Maps (Coast, 2026-11-24)
			["Fair Play"] = 61, -- side quest chain: The County Fair (Farmland, 2026-11-24)
			["Ghost Hunter"] = 62, -- side quest chain: The Hollow Ghost (Suburbs, 2026-11-24)
			["Rock Steady"] = 63, -- side quest chain: The Crystal Vein (Old Quarry, 2026-11-24)
			["Whale Friend"] = 64, -- side quest chain: The Whale Song (Underwater, 2026-11-24)
			["Reel Hero"] = 65, -- side quest chain: The Lost Reel (Old Town, 2026-11-24; was a second "Showstopper" key, which took bit 32's place)
			["Sand Master"] = 66, -- side quest chain: The Sandcastle Contest (Coast, 2026-11-24)
			["Bee Keeper"] = 67, -- side quest chain: The Honey Heist (Farmland, 2026-11-25)
			["Fair Scientist"] = 68, -- side quest chain: The Science Fair (Suburbs, 2026-11-26)
			["Star Watcher"] = 69, -- side quest chain: The Stargazers (Radio Hill, 2026-11-26)
			["Show Saver"] = 70, -- side quest chain: The Rock Concert (Old Quarry, 2026-11-26; "Headliner" was bit 3's)
			["Kelp Keeper"] = 71, -- side quest chain: The Kelp Forest (Underwater, 2026-11-26)
			["Seal Guardian"] = 72, -- side quest chain: The Seal Rescue (Coast, 2026-11-26)
			["Maze Master"] = 73, -- side quest chain: The Corn Maze (Farmland, 2026-11-26)
			["Grand Marshal"] = 74, -- side quest chain: The Big Parade (Downtown, 2026-11-26)
			["Puppet Master"] = 75, -- side quest chain: The Puppet Show (Old Town, 2026-11-26)
			["Wave Rider"] = 76, -- side quest chain: The Surf Contest (Coast, 2026-11-26)
			["Market Keeper"] = 77, -- side quest chain: The Night Market (Coast, 2026-11-26)
			["Sub Captain"] = 78, -- side quest chain: The Glass Sub (Underwater, 2026-11-27)
			["Top Shepherd"] = 79, -- side quest chain: The Sheep Show (Farmland, 2026-11-27)
			["Ramp Jumper"] = 80, -- side quest chain: The Monster Truck Rally (Old Quarry, 2026-11-27)
			["Ice Dancer"] = 81, -- side quest chain: The Ice Rink (Farmland, 2026-11-27)
			["Pearl Keeper"] = 82, -- side quest chain: The Pearl Farm (Underwater, 2026-11-27)
			["Pony Pal"] = 83, -- side quest chain: The Pony Rescue (Farmland, 2026-11-27)
			["Cliff Climber"] = 84, -- side quest chain: The Climbing Club (Old Quarry, 2026-11-27)
			["Carousel Keeper"] = 85, -- side quest chain: The Carousel (the park, 2026-11-27)
			["Wish Keeper"] = 86, -- side quest chain: The Wishing Fountain (the park, 2026-11-27)
			["Park Maestro"] = 87, -- side quest chain: The Summer Concert (the park, 2026-11-27)
			["Grand Champion"] = 88, -- side quest chain: The Chess Tables (the park, 2026-11-27)
			GoldTrim = 100,
		},
	},
}
