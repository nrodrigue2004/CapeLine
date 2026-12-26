-- Cinema (nate's lore, build plan step 7: the cinematic layer; "bright world, serious story, anime fights").
-- Pure data; Shared.CinemaPlan and Shared.NewsPlan hold the rules, the client plays them.
-- * scenes: every cutscene the player plays (camera shots, letterbox, subtitles through the guide line box).
--   `bit` is the scene's place in the save's seen set (profile.seen, ProfileSchema.SEEN_WORDS words): a
--   scene may be skipped once that bit is set. Bits 0 to 15 are the named scenes (then extraBits, 120 to
--   127, once 0 to 15 were full, and wideBits, 128 to 255, since save v12); missions use
--   missionBits (base + (mission - 1) * perMission + (stage - 1)). Never reuse or move a bit.
--   `beat`: a prologue camera beat (OpeningPlan.CUT; its length is Config.Story.opening.beats). `client`: the
--   device starts it (it then sends SceneSeen). Scenes run 5 to 20 s (`length`); the Ceremony beat keeps
--   nate's 30 s (4 shots of 4.5 to 9 s) and says so with `long`.
-- * safe: a device-started scene only plays when no fight would leave the hero defenceless.
-- * camera: the dynamic camera in fights (Settings "Camera motion": Full, Reduced halves, Off removes).
-- * finisher: slow-mo finishers on bosses and elites (Comic: impact word + hit stop; Anime: freeze frame +
--   speed lines), the finisher's own and a shorter one for players nearby. The server is never slowed.
-- * nameCard: a world boss's (or a fake's battle form's) 3 s name card for players who arrive at the fight.
--   The world bosses' titles are nate's lore (2026-11-17, build plan step 8); the battle form's (THE IRON
--   OATH) is nate's pick of 2026-11-19. A world boss's BREAKING flash names it with its title too (NewsPlan).
-- * news: in-city news broadcasts (big screens, the HUD's corner TV, BREAKING NEWS and the ticker). Fixed
--   templates only; a hero's name comes from the safe name system (CreatorRules.heroName ids), never text.
-- * comic: comic-panel flashback pages (PLACEHOLDER ART: panels drawn from frames until the art pass).
return {
	length = { min = 5, max = 20 }, -- seconds a scene may run
	-- (EL 891, nate 2026-11-23: "cutscenes dont show characters a good bit of the time") a scene asks the world to
	-- stream in round each shot further than `near` studs from the hero (at most `max` spots, `timeout` s each)
	stream = { near = 160, max = 4, timeout = 2 },
	-- (first-30 polish 2026-11-20) the side HUD screens a letterboxed scene hides while its bars are up (each comes
	-- back as it was); never the subtitles (GuideHud, StoryHud), the prompts (Qte), the finisher or news screens
	hideScreens = {
		"Plates",
		"Toasts",
		"NemesisHud",
		"BadgeHud",
		"MentorHud",
		"TaskForceHud",
		"PvpHud",
		"Squad",
		"Daily",
		"DailyTracker",
		"BoardHud",
		"ContestHud",
		"HelpHud",
		"MoveTutor",
		"PassHud",
		"WeaponRack",
		"LoreCard",
	},
	skipDelay = 0.8, -- the SKIP button shows this long after a seen scene starts (no accidental taps)
	letterbox = { size = 0.12, tween = 0.25 }, -- bar height (share of the screen) and slide time

	scenes = {
		ceremony = { bit = 0, beat = "ceremony", long = true }, -- nate's prologue beat: 4 shots
		scan = { bit = 1, beat = "scan" },
		rescue = { bit = 2, beat = "rescue" },
		title = { bit = 3, beat = "title" },
		-- the exposition before the creator (fix-flow, 2026-11-19): played by the server's OpeningIntro, SKIP any time
		-- after Config.Story.opening.intro.skipAfter (bit 131: Cinema.wideBits)
		intro = { bit = 131, client = true, seconds = 18, comic = "intro" },
		-- the Dev panel's sample in-engine scene: a slow orbit round the hero, a push up and a look out at
		-- the city, with two of Patch's lines (any safe moment)
		cityWatch = {
			bit = 4,
			client = true,
			seconds = 8.6,
			shots = {
				{
					kind = "orbit",
					t0 = 0,
					t1 = 3.6,
					radius = 18,
					height = 3,
					yaw0 = 0.2,
					yaw1 = 1.6,
					lift = 1.2,
				},
				{
					kind = "dolly",
					t0 = 3.6,
					t1 = 6.5,
					from = { 0, 4.4, 22 },
					to = { 0, 22, 40 },
					at = { 0, 3, 0 },
					at2 = { 0, 20, -60 },
				},
				{ kind = "cut", t0 = 6.5, t1 = 8.6, from = { -30, 33, 30 }, at = { 60, 50, -160 } },
			},
			lines = {
				{
					at = 0.3,
					who = "patch",
					text = "Big city, bright lights. And every screen is watching you.",
				},
				{ at = 4.5, who = "patch", text = "Somewhere up there, Crane is smiling for the cameras." },
			},
		},
		-- the comic-panel flashback sample (Dev panel only): "The old heroes' last stand"
		lastStand = { bit = 5, client = true, seconds = 16, comic = "lastStand" },
		-- The Hero Academy (side quest chain, lore step 11): the gates on step 1, Wren's story as a comic page
		-- on step 5, and the bell before Headmaster Halo's finale
		academyGates = {
			bit = 6,
			client = true,
			seconds = 7.2,
			shots = {
				{
					kind = "orbit",
					t0 = 0,
					t1 = 2.9,
					radius = 20,
					height = 2.5,
					yaw0 = -0.4,
					yaw1 = 0.8,
					lift = 0.8,
				},
				{
					kind = "dolly",
					t0 = 2.9,
					t1 = 7.2,
					from = { 0, 3.3, 26 },
					to = { 0, 16.5, 44 },
					at = { 0, 4, 0 },
					at2 = { 0, 40, -40 },
				},
			},
			lines = {
				{
					at = 0.3,
					who = "halo",
					text = "Welcome to Halo Academy, where every Spark has a future. Enrol today.",
				},
				{
					at = 3.6,
					who = "Gus",
					text = "Same speech every morning. Then the honours class goes downstairs.",
				},
			},
		},
		wrenStory = { bit = 7, client = true, seconds = 14, comic = "wrenStory" },
		haloBell = {
			bit = 8,
			client = true,
			seconds = 5.8,
			shots = {
				{ kind = "cut", t0 = 0, t1 = 2.2, from = { 14, 2.2, 14 }, at = { 0, 5, 0 } },
				{
					kind = "orbit",
					t0 = 2.2,
					t1 = 5.8,
					radius = 16,
					height = 2,
					yaw0 = 0.6,
					yaw1 = 2.2,
					lift = 1.6,
				},
			},
			lines = {
				{
					at = 0.2,
					who = "halo",
					text = "You've seen the basement. I'm sorry. Nobody who sees the basement goes home.",
				},
				{
					at = 2.9,
					who = "patch",
					text = "That's Halo himself. Every screen is on him. Make it count.",
				},
			},
		},
		-- The Gala Heist (side quest chain 2, lore step 11): the gala's red carpet on step 1, the bank alarm in
		-- Uptown on step 6, and the curtain call before Redline and Madame Masque-a-rade's finale
		galaNight = {
			bit = 9,
			client = true,
			seconds = 7.2,
			shots = {
				{
					kind = "dolly",
					t0 = 0,
					t1 = 3.6,
					from = { 0, 2.2, 30 },
					to = { 0, 4.4, 12 },
					at = { 0, 6, 0 },
					at2 = { 0, 10, -20 },
				},
				{
					kind = "orbit",
					t0 = 3.6,
					t1 = 7.2,
					radius = 22,
					height = 4,
					yaw0 = 0.3,
					yaw1 = 1.4,
					lift = 2.4,
				},
			},
			lines = {
				{
					at = 0.3,
					who = "masque",
					text = "Good evening, Brightharbor. Please remain seated. This won't take long.",
				},
				{
					at = 4,
					who = "Benny",
					text = "Masks at the gala, racers on the roofs. Something's going down tonight.",
				},
			},
		},
		bankJob = {
			bit = 10,
			client = true,
			seconds = 5.8,
			shots = {
				{ kind = "cut", t0 = 0, t1 = 2.2, from = { 16, 2.8, 16 }, at = { 0, 6, 0 } },
				{
					kind = "dolly",
					t0 = 2.2,
					t1 = 5.8,
					from = { 0, 4.4, 24 },
					to = { 0, 22, 40 },
					at = { 0, 6, 0 },
					at2 = { 0, 60, -30 },
				},
			},
			lines = {
				{
					at = 0.2,
					who = "redline",
					text = "Engines are warm, Madame. Roof to roof, all the way to the meet.",
				},
				{
					at = 2.9,
					who = "patch",
					text = "Alarms all over Uptown. The crew's inside the bank.",
				},
			},
		},
		curtainCall = {
			bit = 11,
			client = true,
			seconds = 5.8,
			shots = {
				{ kind = "cut", t0 = 0, t1 = 2.2, from = { -14, 2.2, 14 }, at = { 0, 5, 0 } },
				{
					kind = "orbit",
					t0 = 2.2,
					t1 = 5.8,
					radius = 18,
					height = 2.5,
					yaw0 = -0.6,
					yaw1 = 1.0,
					lift = 1.6,
				},
			},
			lines = {
				{
					at = 0.2,
					who = "redline",
					text = "You followed us all the way here? Fine. Last lap. Winner takes all.",
				},
				{
					at = 2.9,
					who = "masque",
					text = "I planned this for two years. I won't lose it to you.",
				},
			},
		},
		-- Wind-Up Lane (the Suburbs' side quest chain, lore step 11): the Lane outside Tick-Tock Toys on step 1,
		-- Toby's story as a comic page on step 5, and the Toymaker winding his giant before the finale. Bits 13
		-- to 15 (the top of the named range, clear of the Downtown chains')
		tickTockLane = {
			bit = 13,
			client = true,
			seconds = 7.2,
			shots = {
				{
					kind = "dolly",
					t0 = 0,
					t1 = 3.6,
					from = { -30, 13.2, 40 },
					to = { 10, 5.5, 24 },
					at = { 0, 4, 0 },
					at2 = { 0, 3, 0 },
				},
				{
					kind = "orbit",
					t0 = 3.6,
					t1 = 7.2,
					radius = 18,
					height = 2,
					yaw0 = 0.3,
					yaw1 = 1.4,
					lift = 0.8,
				},
			},
			lines = {
				{
					at = 0.3,
					who = "toymaker",
					text = "Bring me the boy. The street has been quiet for far too long.",
				},
				{
					at = 4,
					who = "Scoops",
					text = "That's the Toymaker. Forty years on this street, and nobody ever asked what he was building.",
				},
			},
		},
		tobyStory = { bit = 14, client = true, seconds = 11, comic = "tobyStory" },
		windupGiant = {
			bit = 15,
			client = true,
			seconds = 5.8,
			shots = {
				{ kind = "cut", t0 = 0, t1 = 2.2, from = { -16, 1.7, 16 }, at = { 0, 9, 0 } },
				{
					kind = "orbit",
					t0 = 2.2,
					t1 = 5.8,
					radius = 22,
					height = 3,
					yaw0 = -0.4,
					yaw1 = 1.2,
					lift = 2.4,
				},
			},
			lines = {
				{
					at = 0.2,
					who = "toymaker",
					text = "My life's work. I turned every gear by hand. It doesn't need the boy. Only me.",
				},
				{
					at = 2.9,
					who = "patch",
					text = "Four storeys of clockwork and no off switch. Bring it down.",
				},
			},
		},
		-- The Harvest King (side quest chain 4, lore step 11, Farmland): dusk over Furrow Farm on step 1, the
		-- Harvest King's comic page on step 5, and the beast waking at the King's Acre before the finale. Bit 12
		-- (the last free named bit), then 120 and 121 (Cinema.extraBits: the named range was full)
		farmDusk = {
			bit = 12,
			client = true,
			seconds = 7.2,
			shots = {
				{
					kind = "dolly",
					t0 = 0,
					t1 = 3.6,
					from = { 0, 3.3, 34 },
					to = { 0, 5.5, 16 },
					at = { 0, 6, 0 },
					at2 = { 0, 14, -40 },
				},
				{
					kind = "orbit",
					t0 = 3.6,
					t1 = 7.2,
					radius = 24,
					height = 4.5,
					yaw0 = -0.4,
					yaw1 = 0.8,
					lift = 2.4,
				},
			},
			lines = {
				{
					at = 0.3,
					who = "Dot",
					text = "Every night at dusk the ground shakes. Then the corn is just gone.",
				},
				{
					at = 4,
					who = "harvest",
					text = "Eat. Every field from here to the sea is yours.",
				},
			},
		},
		kingStory = { bit = 120, client = true, seconds = 14, comic = "kingStory" },
		kingsHarvest = {
			bit = 121,
			client = true,
			seconds = 5.8,
			shots = {
				{ kind = "cut", t0 = 0, t1 = 2.2, from = { 16, 2.8, 16 }, at = { 0, 6, 0 } },
				{
					kind = "orbit",
					t0 = 2.2,
					t1 = 5.8,
					radius = 20,
					height = 3,
					yaw0 = 0.4,
					yaw1 = 1.8,
					lift = 2.4,
				},
			},
			lines = {
				{
					at = 0.2,
					who = "harvest",
					text = "You hurt my crops, my bots, my fields. You will not hurt what I made.",
				},
				{
					at = 2.9,
					who = "patch",
					text = "The ground's moving. That's not a hill. That's the beast.",
				},
			},
		},
		-- The Salt Dogs (the Coast's side quest chain, lore step 11): fog over Gull Point Pier on step 1, the
		-- legend of Captain Brine as a comic page on step 5, and Brine riding the tide in before the finale.
		-- Bits 122 to 124 (Cinema.extraBits, after chain 4's)
		gullPoint = {
			bit = 122,
			client = true,
			seconds = 7.2,
			shots = {
				{
					kind = "dolly",
					t0 = 0,
					t1 = 3.6,
					from = { -40, 12.1, 30 },
					to = { -6, 4.4, 18 },
					at = { 0, 4, 0 },
					at2 = { 0, 3, 0 },
				},
				{
					kind = "orbit",
					t0 = 3.6,
					t1 = 7.2,
					radius = 20,
					height = 2.5,
					yaw0 = -0.5,
					yaw1 = 0.7,
					lift = 1.2,
				},
			},
			lines = {
				{
					at = 0.3,
					who = "brine",
					text = "To every ferry in the bay. Captain Brine sails tonight. Leave your cargo on deck and get off.",
				},
				{
					at = 4,
					who = "Nell",
					text = "Forty years on this pier, and I never believed in ghosts. Until the robots came with it.",
				},
			},
		},
		brineLegend = { bit = 123, client = true, seconds = 14, comic = "brineLegend" },
		brineRig = {
			bit = 124,
			client = true,
			seconds = 5.8,
			shots = {
				{ kind = "cut", t0 = 0, t1 = 2.2, from = { -18, 2, 18 }, at = { 0, 7, 0 } },
				{
					kind = "orbit",
					t0 = 2.2,
					t1 = 5.8,
					radius = 20,
					height = 2.5,
					yaw0 = 0.4,
					yaw1 = 1.8,
					lift = 2,
				},
			},
			lines = {
				{
					at = 0.2,
					who = "brine",
					text = "The tide answers to me. Everything it takes, I keep.",
				},
				{
					at = 2.9,
					who = "patch",
					text = "Diving rig the size of a truck, riding a wave straight at us. Sink him.",
				},
			},
		},
		-- The Pit (the Old Quarry's side quest chain 6, lore step 11): night over the quarry gate on step 1, the
		-- Pitboss's story as a comic page on step 5, and the Pitboss stepping up for the finale. Bits 125 to 127
		-- (Cinema.extraBits, after the Coast's)
		quarryNight = {
			bit = 125,
			client = true,
			seconds = 7.2,
			shots = {
				{
					kind = "dolly",
					t0 = 0,
					t1 = 3.6,
					from = { 0, 22, -60 },
					to = { 0, 7.7, -16 },
					at = { 0, 6, 0 },
					at2 = { 0, 2, 60 },
				},
				{
					kind = "orbit",
					t0 = 3.6,
					t1 = 7.2,
					radius = 22,
					height = 3.5,
					yaw0 = -0.6,
					yaw1 = 0.6,
					lift = 1.6,
				},
			},
			lines = {
				{
					at = 0.3,
					who = "pitboss",
					text = "Welcome to the Pit. Two Sparks go in, one walks out, and the house always wins.",
				},
				{
					at = 4,
					who = "Brick",
					text = "Hear that? It comes up through the quarry floor every night. I used to be the one in that ring.",
				},
			},
		},
		pitStory = { bit = 126, client = true, seconds = 14, comic = "pitStory" },
		fightNight = {
			bit = 127,
			client = true,
			seconds = 5.8,
			shots = {
				{ kind = "cut", t0 = 0, t1 = 2.2, from = { 14, 1.7, 18 }, at = { 0, 8, 0 } },
				{
					kind = "orbit",
					t0 = 2.2,
					t1 = 5.8,
					radius = 22,
					height = 3,
					yaw0 = 0.3,
					yaw1 = 1.7,
					lift = 2.4,
				},
			},
			lines = {
				{
					at = 0.2,
					who = "pitboss",
					text = "You busted my Pit and robbed my house. Fine. Main event. You against me.",
				},
				{
					at = 2.9,
					who = "patch",
					text = "His skin's solid stone and that rig punches like a truck. Hit the rig, not the rock.",
				},
			},
		},
		-- The Sunken City (the Underwater side quest chain, lore step 11): Velmara's lights waking under the reef
		-- on step 1, the Tidewright's tale as a comic page on step 5, and the Tidewright rising before the
		-- finale. Bits 128 to 130: the first of Cinema.wideBits (save v12's second half of the seen set)
		velmaraLights = {
			bit = 128,
			client = true,
			seconds = 7.2,
			shots = {
				{
					kind = "dolly",
					t0 = 0,
					t1 = 3.6,
					from = { 0, 7.7, 40 },
					to = { 0, 2.2, 16 },
					at = { 0, -6, -30 },
					at2 = { 0, -10, -40 },
				},
				{
					kind = "orbit",
					t0 = 3.6,
					t1 = 7.2,
					radius = 22,
					height = 2,
					yaw0 = -0.6,
					yaw1 = 0.6,
					lift = 0.8,
				},
			},
			lines = {
				{
					at = 0.3,
					who = "Pearl",
					text = "There, under the reef. Lights that have been dark for a thousand years, all switching on.",
				},
				{
					at = 4,
					who = "tidewright",
					text = "Velmara wakes. Velmara remembers. Surface-dwellers, your time on the shore is over.",
				},
			},
		},
		tidewrightTale = { bit = 129, client = true, seconds = 14, comic = "tidewrightTale" },
		tidewrightRises = {
			bit = 130,
			client = true,
			seconds = 5.8,
			shots = {
				{ kind = "cut", t0 = 0, t1 = 2.2, from = { -16, -2, 20 }, at = { 0, 6, 0 } },
				{
					kind = "orbit",
					t0 = 2.2,
					t1 = 5.8,
					radius = 24,
					height = 1.5,
					yaw0 = 0.3,
					yaw1 = 1.9,
					lift = 2.4,
				},
			},
			lines = {
				{
					at = 0.2,
					who = "tidewright",
					text = "I kept Velmara a thousand years. I will keep it from you. Let the tide rise.",
				},
				{
					at = 2.9,
					who = "patch",
					text = "That's not a robot someone built last week. That's the city's guardian. And it's enormous.",
				},
			},
		},
		-- The character lines (lore step 11: one chain per character; Cinema.wideBits 160 to 171): an opening shot
		-- at the giver's site, the villain's story as a comic page, and the villain stepping up before the finale.
		-- The Last Partner (Lodestar's line): the Night Owl diner, Vesper's story, the two stars
		nightOwl = {
			bit = 160,
			client = true,
			seconds = 7.2,
			shots = {
				{
					kind = "dolly",
					t0 = 0,
					t1 = 3.6,
					from = { 0, 16.5, 60 },
					to = { 0, 4.4, 18 },
					at = { 0, 4, 0 },
					at2 = { 0, 3, -20 },
				},
				{
					kind = "orbit",
					t0 = 3.6,
					t1 = 7.2,
					radius = 22,
					height = 3.5,
					yaw0 = -0.6,
					yaw1 = 0.6,
					lift = 1.6,
				},
			},
			lines = {
				{
					at = 0.3,
					who = "lodestar",
					text = "Same booth, every night after patrol. Two coffees. Hers has gone cold for a year now.",
				},
				{
					at = 4,
					who = "patch",
					text = "Old Star never talks about his partner. Not once, in all the years I've known him.",
				},
			},
		},
		-- (missions lane 2026-11-22) The Last Partner after Lodestar is gone: the same shots on his empty booth, Patch
		-- on the relay (DRAFT lines; bits 172 and 173, after the character lines' block)
		nightOwlGone = {
			bit = 172,
			client = true,
			seconds = 7.2,
			shots = {
				{
					kind = "dolly",
					t0 = 0,
					t1 = 3.6,
					from = { 0, 16.5, 60 },
					to = { 0, 4.4, 18 },
					at = { 0, 4, 0 },
					at2 = { 0, 3, -20 },
				},
				{
					kind = "orbit",
					t0 = 3.6,
					t1 = 7.2,
					radius = 22,
					height = 3.5,
					yaw0 = -0.6,
					yaw1 = 0.6,
					lift = 1.6,
				},
			},
			lines = {
				{
					at = 0.3,
					who = "patch",
					text = "His booth. Two coffees, both cold now. He never got to close his last case.",
				},
				{
					at = 4,
					who = "patch",
					text = "Somebody's wearing his partner's face. We finish this for both of them.",
				},
			},
		},
		vesperStory = { bit = 161, client = true, seconds = 14, comic = "vesperStory" },
		twoStars = {
			bit = 162,
			client = true,
			seconds = 5.8,
			shots = {
				{ kind = "cut", t0 = 0, t1 = 2.2, from = { 14, 1.7, 18 }, at = { 0, 8, 0 } },
				{
					kind = "orbit",
					t0 = 2.2,
					t1 = 5.8,
					radius = 22,
					height = 3,
					yaw0 = 0.3,
					yaw1 = 1.7,
					lift = 2.4,
				},
			},
			lines = {
				{
					at = 0.2,
					who = "vesper",
					text = "Lodestar? You look old. I don't remember you. Should I?",
				},
				{
					at = 2.9,
					who = "lodestar",
					text = "That's her face and her voice, and none of her. Crack it. Show the city what's under it.",
				},
			},
		},
		twoStarsGone = {
			bit = 173,
			client = true,
			seconds = 5.8,
			shots = {
				{ kind = "cut", t0 = 0, t1 = 2.2, from = { 14, 1.7, 18 }, at = { 0, 8, 0 } },
				{
					kind = "orbit",
					t0 = 2.2,
					t1 = 5.8,
					radius = 22,
					height = 3,
					yaw0 = 0.3,
					yaw1 = 1.7,
					lift = 2.4,
				},
			},
			lines = {
				{
					at = 0.2,
					who = "vesper",
					text = "Two stars on the clouds. Nobody's coming.",
				},
				{
					at = 2.9,
					who = "patch",
					text = "That's her face and her voice, and none of her. Crack it. For both of them.",
				},
			},
		},
		-- Finding Lark (Patch's line): Lark's empty flat, her story, Catchpole's net gun
		larkFlat = {
			bit = 163,
			client = true,
			seconds = 7.2,
			shots = {
				{
					kind = "dolly",
					t0 = 0,
					t1 = 3.6,
					from = { 0, 16.5, 60 },
					to = { 0, 4.4, 18 },
					at = { 0, 4, 0 },
					at2 = { 0, 3, -20 },
				},
				{
					kind = "orbit",
					t0 = 3.6,
					t1 = 7.2,
					radius = 22,
					height = 3.5,
					yaw0 = -0.6,
					yaw1 = 0.6,
					lift = 1.6,
				},
			},
			lines = {
				{
					at = 0.3,
					who = "patch",
					text = "This was our flat. Her jacket's still on the hook. She went out for milk a year ago.",
				},
				{
					at = 4,
					who = "patch",
					text = "Tonight her old radio came on. Just one word. Pound. I need your help. Please.",
				},
			},
		},
		larkStory = { bit = 164, client = true, seconds = 14, comic = "larkStory" },
		netGun = {
			bit = 165,
			client = true,
			seconds = 5.8,
			shots = {
				{ kind = "cut", t0 = 0, t1 = 2.2, from = { -14, 1.7, 18 }, at = { 0, 8, 0 } },
				{
					kind = "orbit",
					t0 = 2.2,
					t1 = 5.8,
					radius = 22,
					height = 3,
					yaw0 = 0.3,
					yaw1 = 1.7,
					lift = 2.4,
				},
			},
			lines = {
				{
					at = 0.2,
					who = "catchpole",
					text = "You opened my pound? Every Spark in there was worth a bounty. You owe me a fortune.",
				},
				{
					at = 2.9,
					who = "lark",
					text = "Patch? Is that you on the radio? I'm out. And he's not putting me back.",
				},
			},
		},
		-- Hostile Takeover (the Syndicate boss's line): the Opal Room, the Torch Crew's story, Sal Scorch's flames
		opalRoom = {
			bit = 166,
			client = true,
			seconds = 7.2,
			shots = {
				{
					kind = "dolly",
					t0 = 0,
					t1 = 3.6,
					from = { 0, 16.5, 60 },
					to = { 0, 4.4, 18 },
					at = { 0, 4, 0 },
					at2 = { 0, 3, -20 },
				},
				{
					kind = "orbit",
					t0 = 3.6,
					t1 = 7.2,
					radius = 22,
					height = 3.5,
					yaw0 = -0.6,
					yaw1 = 0.6,
					lift = 1.6,
				},
			},
			lines = {
				{
					at = 0.3,
					who = "Vanta",
					text = "Twenty years I've run Old Town from this room, and nobody burned a single shop.",
				},
				{
					at = 4,
					who = "scorch",
					text = "Times change, Duchess. Old Town wants a new boss. Hot, bright and on fire. Me.",
				},
			},
		},
		scorchStory = { bit = 167, client = true, seconds = 14, comic = "scorchStory" },
		torchOut = {
			bit = 168,
			client = true,
			seconds = 5.8,
			shots = {
				{ kind = "cut", t0 = 0, t1 = 2.2, from = { 14, 1.7, -18 }, at = { 0, 8, 0 } },
				{
					kind = "orbit",
					t0 = 2.2,
					t1 = 5.8,
					radius = 22,
					height = 3,
					yaw0 = 0.3,
					yaw1 = 1.7,
					lift = 2.4,
				},
			},
			lines = {
				{
					at = 0.2,
					who = "scorch",
					text = "My garages, my crew, my lieutenant. You're the Duchess's new help? Then you burn first.",
				},
				{
					at = 2.9,
					who = "Vanta",
					text = "His suit runs hot. Keep moving and let it cook him. Then tell him who sent you.",
				},
			},
		},
		-- The Scoop (the reporter's line): the BHN 24 news desk, the cut stories, the uplink on air
		newsDesk = {
			bit = 169,
			client = true,
			seconds = 7.2,
			shots = {
				{
					kind = "dolly",
					t0 = 0,
					t1 = 3.6,
					from = { 0, 22, 60 },
					to = { 0, 5.5, 18 },
					at = { 0, 6, 0 },
					at2 = { 0, 30, -20 },
				},
				{
					kind = "orbit",
					t0 = 3.6,
					t1 = 7.2,
					radius = 22,
					height = 3.5,
					yaw0 = -0.6,
					yaw1 = 0.6,
					lift = 1.6,
				},
			},
			lines = {
				{
					at = 0.3,
					who = "Nora",
					text = "Three of my stories cut mid-sentence this month. Somebody is choosing what this city sees.",
				},
				{
					at = 4,
					who = "censor",
					text = "Good evening, Brightharbor. Nothing happened today. Nothing ever happens. Sleep well.",
				},
			},
		},
		cutStory = { bit = 170, client = true, seconds = 14, comic = "cutStory" },
		onAir = {
			bit = 171,
			client = true,
			seconds = 5.8,
			shots = {
				{ kind = "cut", t0 = 0, t1 = 2.2, from = { -14, 1.7, -18 }, at = { 0, 8, 0 } },
				{
					kind = "orbit",
					t0 = 2.2,
					t1 = 5.8,
					radius = 22,
					height = 3,
					yaw0 = 0.3,
					yaw1 = 1.7,
					lift = 2.4,
				},
			},
			lines = {
				{
					at = 0.2,
					who = "censor",
					text = "You put it on air. The whole city is watching. Then they can watch you get cut.",
				},
				{
					at = 2.9,
					who = "Nora",
					text = "Keep fighting, the camera's rolling. That's the Censor, Brightharbor. Live.",
				},
			},
		},
		-- The origin lines (lore step 11): each line's story as a comic page on step 5 (the truth about your origin,
		-- ending on the same Spark panel in every line), and its villain stepping up for the finale. Bits 192 to
		-- 201 (Cinema.wideBits; 192 to 255 kept for the origin lines)
		kindlerTruth = { bit = 192, client = true, seconds = 14, comic = "kindlerTruth" },
		hollowayRig = {
			bit = 193,
			client = true,
			seconds = 5.8,
			shots = {
				{ kind = "cut", t0 = 0, t1 = 2.2, from = { 14, 1.7, 18 }, at = { 0, 7, 0 } },
				{
					kind = "orbit",
					t0 = 2.2,
					t1 = 5.8,
					radius = 22,
					height = 3,
					yaw0 = 0.3,
					yaw1 = 1.7,
					lift = 2,
				},
			},
			lines = {
				{
					at = 0.2,
					who = "holloway",
					text = "Subject One. My Kindler woke you, so your Spark belongs to me. Step back into the light.",
				},
				{
					at = 2.9,
					who = "patch",
					text = "His rig runs on Kindling cells. Break that front shield, then hit him from the side.",
				},
			},
		},
		podMessage = { bit = 194, client = true, seconds = 14, comic = "podMessage" },
		voidhoundLands = {
			bit = 195,
			client = true,
			seconds = 5.8,
			shots = {
				{ kind = "cut", t0 = 0, t1 = 2.2, from = { -14, 2.2, 18 }, at = { 0, 7, 0 } },
				{
					kind = "orbit",
					t0 = 2.2,
					t1 = 5.8,
					radius = 22,
					height = 3,
					yaw0 = -0.3,
					yaw1 = 1.3,
					lift = 2,
				},
			},
			lines = {
				{
					at = 0.2,
					who = "voidhound",
					text = "STAR BLOOD CONFIRMED. ONE SPARK, UNCLAIMED. THE HUNT ENDS NOW.",
				},
				{
					at = 2.9,
					who = "Ruth",
					text = "It chased that ship across the stars for a thousand years. Send it home in pieces, kid.",
				},
			},
		},
		relicTruth = { bit = 196, client = true, seconds = 14, comic = "relicTruth" },
		morrowCurtain = {
			bit = 197,
			client = true,
			seconds = 5.8,
			shots = {
				{ kind = "cut", t0 = 0, t1 = 2.2, from = { 12, 1.7, 20 }, at = { 0, 7, 0 } },
				{
					kind = "orbit",
					t0 = 2.2,
					t1 = 5.8,
					radius = 22,
					height = 3,
					yaw0 = 0.4,
					yaw1 = 1.8,
					lift = 2,
				},
			},
			lines = {
				{
					at = 0.2,
					who = "morrow",
					text = "You were all so good to come. The next thing that disappears will be you.",
				},
				{
					at = 2.9,
					who = "ambrose",
					text = "Mirrors and wires, old friend. Always mirrors and wires. Break his mirrors.",
				},
			},
		},
		coreTruth = { bit = 198, client = true, seconds = 14, comic = "coreTruth" },
		clawbackClaim = {
			bit = 199,
			client = true,
			seconds = 5.8,
			shots = {
				{ kind = "cut", t0 = 0, t1 = 2.2, from = { -12, 1.7, 20 }, at = { 0, 7, 0 } },
				{
					kind = "orbit",
					t0 = 2.2,
					t1 = 5.8,
					radius = 22,
					height = 3,
					yaw0 = -0.2,
					yaw1 = 1.4,
					lift = 2,
				},
			},
			lines = {
				{
					at = 0.2,
					who = "clawback",
					text = "Final notice. Clawback Recovery is taking the suit, the core and whatever's inside it.",
				},
				{
					at = 2.9,
					who = "Tess",
					text = "That hook pulls you in. Keep moving, and hit him hard every time it misses.",
				},
			},
		},
		masterLesson = { bit = 200, client = true, seconds = 14, comic = "masterLesson" },
		-- The one-side chains' twists (EL 826, nate 2026-11-22: "I do like animated comic panels though maybe we can
		-- use that for other scenarios"): each chain's twist step plays its story as a motion comic page. Bits 240
		-- to 244 (Cinema.wideBits, kept for Lane B's side content)
		nightShiftStory = { bit = 240, client = true, seconds = 14, comic = "nightShiftStory" },
		doubleCrossStory = { bit = 241, client = true, seconds = 14, comic = "doubleCrossStory" },
		fanMailStory = { bit = 242, client = true, seconds = 14, comic = "fanMailStory" },
		ghostFerryStory = { bit = 243, client = true, seconds = 14, comic = "ghostFerryStory" },
		showstopperStory = { bit = 244, client = true, seconds = 14, comic = "showstopperStory" },
		-- Gale Warning (the free event chain, missions lane 2026-11-23, EL 873; Cinema.wideBits 174 to 176, after the
		-- character lines' 160 to 173): the dead-calm city at the weather desk, Captain Squall stepping up before
		-- the finale, and the wind coming home to the hero once he falls (the chain's doneScene)
		galeStill = {
			bit = 174,
			client = true,
			seconds = 7.2,
			shots = {
				{
					kind = "dolly",
					t0 = 0,
					t1 = 3.6,
					from = { 0, 6.6, 26 },
					to = { 0, 22, 46 },
					at = { 0, 4, 0 },
					at2 = { 0, 30, -80 },
				},
				{ kind = "cut", t0 = 3.6, t1 = 7.2, from = { -24, 27.5, 20 }, at = { 40, 46, -120 } },
			},
			lines = {
				{
					at = 0.3,
					who = "WeatherDesk",
					text = "Brightharbor, this is your weather. There isn't any. Not a breath for seven days.",
				},
				{
					at = 3.9,
					who = "patch",
					text = "Look at the roofs. Those cans are pulling the sky in like a drain.",
				},
			},
		},
		squallRises = {
			bit = 175,
			client = true,
			seconds = 5.8,
			shots = {
				{ kind = "cut", t0 = 0, t1 = 2.2, from = { 12, 2.2, 16 }, at = { 0, 7, 0 } },
				{
					kind = "orbit",
					t0 = 2.2,
					t1 = 5.8,
					radius = 20,
					height = 3,
					yaw0 = -0.4,
					yaw1 = 1.2,
					lift = 2,
				},
			},
			lines = {
				{
					at = 0.2,
					who = "squall",
					text = "CAPTAIN SQUALL, WEATHER COLLECTION. YOUR WIND IS NOW COMPANY PROPERTY.",
				},
				{
					at = 2.9,
					who = "WeatherDesk",
					text = "That tank on his back sounds like a hurricane. Crack it open.",
				},
			},
		},
		galeGift = {
			bit = 176,
			client = true,
			seconds = 7.2,
			shots = {
				{
					kind = "orbit",
					t0 = 0,
					t1 = 4.3,
					radius = 16,
					height = 2,
					yaw0 = 0,
					yaw1 = 2.2,
					lift = 2.4,
				},
				{
					kind = "dolly",
					t0 = 4.3,
					t1 = 7.2,
					from = { 0, 3.3, 18 },
					to = { 0, 16.5, 36 },
					at = { 0, 4, 0 },
					at2 = { 0, 26, -60 },
				},
			},
			lines = {
				{
					at = 0.3,
					who = "WeatherDesk",
					text = "Every flag in the city just snapped straight. And look, the wind is curling round you.",
				},
				{
					at = 4,
					who = "patch",
					text = "A whole season of wind, and it picked you. Brightharbor has a new forecast, kid.",
				},
			},
		},
		galeChallenge = {
			bit = 201,
			client = true,
			seconds = 5.8,
			shots = {
				{ kind = "cut", t0 = 0, t1 = 2.2, from = { 14, 1.7, 16 }, at = { 0, 7, 0 } },
				{
					kind = "orbit",
					t0 = 2.2,
					t1 = 5.8,
					radius = 22,
					height = 3,
					yaw0 = 0.3,
					yaw1 = 1.7,
					lift = 2,
				},
			},
			lines = {
				{
					at = 0.2,
					who = "gale",
					text = "Hoshi's favourite. I trained harder than you ever did. My rig says I win.",
				},
				{
					at = 2.9,
					who = "hoshi",
					text = "Speed with no patience trips over itself. Let him rush past you, then strike.",
				},
			},
		},
	},
	missionBits = { base = 16, perMission = 8, missions = 13 }, -- bits 16 to 119
	-- (Act 3, 2026-11-22) missions 14 to 18's camera beats, once 16 to 119 were full: 6 a mission from bit 208 (208 to
	-- 237), a hole in the wide bits that named scenes may not use (CinemaPlan.namedBit). Bits 240 to 249 are Lane
	-- B's side quest pages; 202 to 207, 238, 239 and 250 to 255 stay free for named scenes.
	lateBits = { from = 14, base = 208, perMission = 6, missions = 18 },
	-- More named scenes once bits 0 to 15 were full (lore step 11, chain 4): the seen set's last 8 bits,
	-- above the missions' (CinemaPlan.namedBit)
	extraBits = { from = 120, to = 127 },
	-- (2026-11-18) the seen set's second half once 0 to 127 were full: save v12 gives profile.seen its own 8
	-- words (ProfileSchema.SEEN_WORDS), so named scenes may use 128 to 255 too (the Underwater chain first,
	-- then the character and origin lines). CinemaPlan.namedBit accepts both ranges.
	wideBits = { from = 128, to = 255 }, -- less Act 3's lateBits block, 208 to 237 (2026-11-22)

	safe = {
		quietSeconds = 6, -- no hit taken for this long
		enemyRange = 90, -- no robot drawn this close
		waitSeconds = 30, -- a scene that cannot play yet waits this long for a quiet moment, then drops
	},

	camera = {
		options = { "Full", "Reduced", "Off" }, -- Settings "Camera motion" (choice index 0, 1, 2)
		scale = { 1, 0.5, 0 }, -- by option: Reduced halves, Off removes
		lean = { max = 0.06, rise = 9, fall = 4 }, -- radians of roll into a dash; blend in and out per second
		push = { heavy = 0.05, finisher = 0.1, time = 0.28 }, -- FOV narrowed by this share (a gentle push in)
		orbit = { super = 0.32, time = 0.9 }, -- radians a super swings the camera round the hero
		-- cinematic movement and powers (nate 2026-11-23: "the movement needs to feel more cinematic", "And the
		-- abilities/powers"). All scaled by Camera motion (Off: none); shakes and the rumble off with Reduce flashing.
		-- * bank: flying, the camera rolls into a turn (radians at full turn rate and cruise speed), eased in and out
		-- * speedFov: flying fast past cruise widens the view up to this share more (on top of Fx.fov.leap)
		-- * rumble: boosting, a fine shake of `amount` studs that grows with speed
		-- * landDip: a hard landing (minFall+ studs/s) drops the camera `studs` (more by fall, at most max) and
		--   springs it back over `time` s
		-- * cast: a skill or super cast pushes the view in this share (the release punch follows on the hit)
		-- * beat: your own heavy, crit or super hit slows this device's animations and effects to `slow` for
		--   `seconds` (FinisherFx.beat; a finisher's own slow wins); at most one every `gap` s
		bank = { max = 0.1, rise = 4, fall = 3 },
		speedFov = 0.12,
		-- (polish pass 26) the same speed feel off flight (CinemaPlan.speedView): running, wall runs, rides, dashes, leaps
		-- and swings at a flat speed past `from` widen the view up to `fov` more and pull the camera back up to `pull`
		-- studs at `full` (Super-speed's 100-125 studs/s run had the plain view of a walk). NATE TO TUNE
		runFov = { from = 34, full = 120, fov = 0.2, pull = 4 },
		rumble = { amount = 0.05 },
		landDip = { studs = 0.9, max = 2.2, minFall = 40, time = 0.4 },
		cast = { skill = 0.035, super = 0.09 },
		-- the super cut-in (CameraController.cutIn, 853): a close front shot `dist` studs out, `side` across,
		-- `height` up at the head, for `time` s, at most once every `gap` s; flyPull: studs the camera pulls back
		-- flying at twice cruise (Fx.SpeedFx's streaks show the speed too)
		cutIn = { dist = 6.5, side = 1.6, height = 1.6, time = 0.42, gap = 6 },
		-- (polish pass 17) the follow camera's zoom range (Roblox's 6 to 60) on a scaled form's body: the nearest
		-- zoom grows with the scale (a Titan at 4: 24) up to `maxMin`, the farthest keeps `room` past it
		formZoom = { min = 6, max = 60, maxMin = 30, room = 40 },
		flyPull = 5,
		-- (the mobility rework, 2026-12-25) at full travel speed (TravelSpeed.k) the view widens `fov` more and the camera
		-- sits `pull` studs farther back, for every pick
		travel = { fov = 0.07, pull = 5 },
		beat = {
			heavy = { slow = 0.55, seconds = 0.12 },
			crit = { slow = 0.6, seconds = 0.1 },
			super = { slow = 0.3, seconds = 0.32 },
			-- kill: your killing blow, the flung robot hangs a beat (EnemyRenderer.fling); land: a super landing
			-- (Fx.SpeedFx, a fall past move.superLand.fall); apex: the top of a big leap or swing fling (Fx.SpeedFx)
			kill = { slow = 0.45, seconds = 0.16 },
			land = { slow = 0.35, seconds = 0.26 },
			apex = { slow = 0.6, seconds = 0.22 },
			gap = 0.6,
		},
		-- (first-30 polish 2026-11-20) a cutscene's field of view, held for the whole scene (the gameplay FOV's
		-- leap and boost widening no longer pumps the zoom mid-shot), and the seconds its end eases from the last
		-- shot to the follow camera instead of snapping behind the hero
		-- (tone pass, nate 2026-12-24: cutscenes shorter, darker, lower, cut to gameplay mid-punch) a longer lens, and a
		-- scene that a fight follows ends `hard`: the camera lunges at the subject over `lunge` s, a blow lands (kick: the
		-- shake's seconds and studs, the view's push) and you are already playing, blended in `blend` s
		fov = 56,
		blendOut = 0.4,
		hard = { lunge = 0.35, reach = 0.35, blend = 0.1, kick = { 0.3, 0.8 }, push = 0.16 },
		-- a scene's own grade over the picture: colder, harder, darker (all presets: one ColorCorrection)
		grade = {
			saturation = -0.22,
			contrast = 0.16,
			brightness = -0.05,
			tint = { 236, 240, 246 },
			ease = 0.3,
		},
		-- (round 2) every shot drifts a little: `push` of the way to its subject over the shot, a `sway` (studs)
		-- breathing at `rate` Hz; a jump cut (the next shot starting within `dist` studs and `angle` degrees of
		-- the last frame) eases across in `ease` s instead of cutting
		drift = { push = 0.05, sway = 0.08, rate = 0.22, jumpCut = { dist = 10, angle = 30, ease = 0.4 } },
		-- (round 2) a scene's shots get a soft depth of field: sharp within `radius` of the subject's distance, the
		-- far city blurred by `far`, eased over `ease` s; never on the low preset
		dof = { on = true, radius = 0.45, far = 0.35, ease = 0.4 },
		-- (nate's playtest 2026-11-21: cameras stuck in cars and people, cutscenes through walls) Client.CamClear:
		-- only anchored, solid parts at least minSize studs across block a scene's camera (up to `tries` smaller or
		-- moving hits are skipped); a blocked camera stands `pad` studs in front of the wall, never nearer than
		-- `near` to the subject, and eases back out at `outRate` per second. While a scene runs no city car is
		-- driven within `gap` studs of the camera, no citizen drawn within `people`, and other heroes, robots and
		-- hub vehicles within `fade` studs are faded on this device.
		clear = {
			minSize = 8,
			tries = 6,
			pad = 1.5,
			near = 4,
			outRate = 3,
			gap = 22,
			people = 9,
			fade = 7,
			inside = 1.2,
		},
	},

	finisher = {
		near = 120, -- studs: players this close see the shorter version
		gap = 1.5, -- seconds between finishers on one screen
		killer = { slow = 0.25, seconds = 0.9 }, -- the finisher's own: time scale and how long it holds
		nearby = { slow = 0.5, seconds = 0.45 },
		comic = { hitStop = 0.14, wordSeconds = 1.1 },
		anime = { freeze = 0.2, lines = 24, lineSeconds = 0.75 },
		-- the impact words (original sound words, Comic style); picked by the event's seed
		-- (tone pass) plain, not sound effects
		words = { "FINISHED", "PUT DOWN", "BROKEN", "SCRAPPED", "IT'S OVER", "LIGHTS OUT" },
		phaseWords = { "BREAKING", "CRACKED", "GIVING WAY" }, -- a phase's end (not the last blow)
	},

	-- Impact frames (first-30, nate 2026-11-20: "Do we have hit stop/freeze frames/flash frames. Remember that the
	-- game being cinematic is also one of the most important things"): on the big blows the whole screen cuts
	-- for 2 to 4 frames to stark black and white with ink lines bursting from the hit (Shared.ImpactFrames,
	-- Fx.ImpactFrameFx). Comic: a blown-out white frame then an inked black one, thick tapered lines and the hit
	-- star; Anime: a negative-style black frame first, many thin speed lines. The game holds still under them
	-- (your own clip freezes). Reduce flashing: no frames, a gentle hit stop instead. Your own blows only, or a
	-- finisher near you (FinisherFx).
	impactFrames = {
		-- OFF (nate 2026-11-23 playtest: "i dont like that white popup on the screen that looks like a spiderweb"):
		-- the black and white cut with its ink lines; hit stop, camera kick and the hit feel pass stay
		on = false,
		frame = 1 / 30, -- seconds a frame holds (two screen frames at 60 fps)
		frames = { crit = 2, super = 3, finisher = 4 }, -- how many frames each kind cuts to
		-- seconds since the last impact frames before this kind may cut again (a bigger kind never waits for a
		-- smaller one): a hail of crits cuts once, never strobes
		gap = { crit = 1.6, super = 0.5, finisher = 0 },
		order = { crit = 1, super = 2, finisher = 3 },
		-- the frames' looks by style, in order (each "white" or "black"), cycled when a kind has more frames
		looks = {
			Comic = { "white", "black", "white", "black" },
			Anime = { "black", "white", "black", "white" },
		},
		lines = { Comic = 16, Anime = 30 }, -- ink lines bursting from the hit's point on screen
		width = { Comic = { 6, 14 }, Anime = { 2, 5 } }, -- line thickness range (px)
		inner = 0.06, -- the lines start this share of the screen's height from the point (the hit shows)
		white = { saturation = -1, contrast = 1.6, brightness = 0.32 }, -- the white frame's ColorCorrection
		black = { saturation = -1, contrast = 2.2, brightness = -0.42, cover = 0.45 }, -- cover: the black wash
		gentle = 0.08, -- Reduce flashing: the hit stop held instead (seconds)
	},

	nameCard = {
		seconds = 3,
		reach = 150, -- studs past the arena's edge that count as arriving at the fight
		check = 0.5, -- seconds between checks
		-- names come from Config.Boss; the world bosses' titles are nate's lore (build plan step 8), the card reads
		-- e.g. RUSTJAW PRIME / THE JUNKYARD TITAN; the battle form's title is nate's pick (2026-11-19)
		titles = {
			RustjawPrime = "THE JUNKYARD TITAN",
			LumenMaw = "THE LIGHT EATER",
			LeviathanEngine = "THE DEEP MACHINE",
			StormColossus = "THE WEATHER MACHINE", -- bosses-3 (2026-11-20): DRAFT titles until nate OKs them
			SwarmQueen = "THE HIVE CORE",
			QuarryTitan = "THE MAGMA GOLEM",
			DoctorDrizzle = "THE STORM MAKER", -- 2026-12-25 (tone pass; was "the mad meteorologist"): DRAFT title until nate OKs it
			NullWarFrame = "THE IRON OATH",
		},
		-- lore step 9: place and event cards in the same style (CinemaHud.card): the Crater the first time a
		-- session a hero walks in, and Your double on the copied hero's own device. { name, title, colour }
		places = {
			crater = { name = "THE CRATER", title = "WHERE THE OLD HEROES FELL", color = { 110, 200, 225 } },
		},
		events = {
			YourDouble = {
				name = "DOUBLE TROUBLE",
				title = "A FAKE WEARING YOUR FACE",
				color = { 235, 70, 70 },
			},
			-- lore step 12: the side-vs-side events' cards, for everyone as they start
			DataTruck = {
				name = "DATA TRUCK STANDOFF",
				title = "ESCORT IT OR CRACK IT",
				color = { 150, 110, 255 },
			},
			UptownVault = {
				name = "UPTOWN VAULT STANDOFF",
				title = "BLOCK THE RING OR CRACK THE VAULT",
				color = { 150, 110, 255 },
			},
			SparkShipment = {
				name = "SPARK CRYSTAL RAID",
				title = "SEIZE THE CRYSTALS OR SAVE THE CARGO",
				color = { 150, 110, 255 },
			},
		},
		-- (2026-11-23, EL 884) the mission bosses' card titles (BossCinema.introCard), by the step's `card`, its boss
		-- script or its robot; a fake's own `fake.title` and a dress's title come first. Kept apart from `titles`
		-- (the world bosses' list, where every key needs a news portrait). DRAFT titles until nate OKs them.
		mission = {
			NullSentinel = "THE TOWER WARDEN",
			Captain = "THE HUNTER CAPTAIN",
			EvilTwin = "A FAKE WEARING YOUR FACE",
			keeper = "KEEPER OF THE ARCHIVE",
			drill = "THE REWIRED BRUTE",
			riot = "CAPTAIN OF THE RIOT LINE",
			collector = "THE SPARK COLLECTOR",
		},
	},

	-- Boss fights (2026-11-23, Everything Left 884; nate: "these boss fights aren't hitting because they aren't
	-- cinematic at all and aren't fun or satisfying"). Every boss fight (the world bosses, the War-Frame, the
	-- mission bosses, the famous fakes and the evil twin) gets the same six beats; Shared.BossCinema holds the rules,
	-- Fx.BossFightFx plays them on the device (this device only: the server is never slowed). Everything is scaled by
	-- Camera motion (Off: no camera moves) and Reduce flashing (no hit stop, flashes or shakes), and counts by preset.
	-- the world boss's arena dressed for the fight (2026-11-23, Lane B, EL 888 "boss arena dressing"; Fx.ArenaDress):
	-- while a boss is live and the camera is within `near` arena radii, police barricades with flashing red and blue
	-- lamps ring the arena's edge and searchlight beams sweep the sky from it (strong at night, faint by day). Drawn
	-- on the device only, never on the water, counts by preset (Low: barricades only, no lamps or beams).
	arena = {
		near = 2.5, -- arena radii from the boss's first spot
		ring = 1.05, -- the barricades' ring, in arena radii
		barricades = { low = 6, medium = 12, high = 20 },
		lamps = { low = 0, medium = 6, high = 10 }, -- barricades with a flashing lamp
		lights = { low = 0, medium = 4, high = 6 }, -- searchlights
		beam = { height = 320, lean = 120, width = { 3, 40 }, speed = 0.25, day = 0.9, night = 0.55 },
		blink = 2.2, -- lamp flashes a second
		colors = {
			barricade = { 235, 120, 40 },
			stripe = { 245, 245, 240 },
			red = { 255, 50, 50 },
			blue = { 60, 110, 255 },
			beam = { 255, 244, 220 },
		},
	},
	-- mission start and end shots (2026-11-23, Lane B, EL 842 "game still needs to be more cinematic"; Fx.MissionShots):
	-- as a story mission starts, a high wide shot behind the hero sweeps down to over the shoulder while the
	-- MISSION card slams in; as it ends, the camera orbits the hero in close before the result card. Device-started
	-- (CinemaClient, owner "client": only in a quiet moment, a hit stops it), letterboxed, off with Camera motion Off.
	-- gaps138 (nate 2026-12-19: "a lot of these cutscenes aren't cinematic enough for me. especially these last two.
	-- but throughout the game as well"): a mission's camera beat was one slow dolly from high behind the hero for the
	-- whole beat (15 to 20 s). CinemaPlan.beat cuts it like a film instead: an `open` crane-down onto the focus, then
	-- a new shot on each line (a speaker in the scene in a close shot from the hero's side; otherwise over the
	-- hero's shoulder, a low reaction shot on the hero, an orbit round the focus or a high wide, never the same twice
	-- running), every shot at least `minShot` s and none past `maxShot` s (a long one splits). Studs and seconds.
	beat = {
		-- (tone pass, nate 2026-12-24) shorter and lower: the opening comes in along the street, not down from the sky; the
		-- close shots sit under the eyeline; low shots first
		open = 2.2,
		minShot = 1.7,
		maxShot = 4.2,
		wide = { dist = 38, up = 8, endDist = 22, endUp = 2.6, lookUp = 4 },
		close = { dist = 5, up = -0.9, side = 1.9, head = 4.3, push = 0.22 }, -- head: studs over the feet
		ots = { back = 5, side = 2.2, up = 1.1, push = 0.18 },
		low = { dist = 6, side = 2, down = -2.1, look = 1.6, slide = 1.8 },
		orbit = { radius = 17, height = 2.4, lift = 1.2, turn = 0.45 },
		order = { "low", "ots", "orbit", "wide" },
		-- gaps144: the named scenes with shots (side quest steps, a chain's closing scene) cut the same way, the
		-- speaker close when their rig stands within speakerRange studs of the hero
		scenes = true,
		speakerRange = 160,
	},
	missionShots = {
		start = { seconds = 2.2, back = 26, up = 6, endBack = 9, endUp = 1.8, side = 3.2, ahead = 14 },
		finish = { seconds = 2.4, radius = 9, height = 1.2, turn = 90, look = 2.8 },
		sting = "questVillain", -- the start card's orchestral sting (Config.Audio.sounds)
	},
	boss = {
		-- a world boss's landing push-in waits this long after the land event (Boss.schedule.landing x 0.8 + 0.2;
		-- devices keep the bundled Config and never read the live Boss.schedule: tests/boss_cinema_test checks it)
		landShot = 4.2,
		-- 1. the entrance: the name card, the boss's landing slam (a ring, dust, a shake) and a short camera push in
		-- on it from behind your hero: `delay` s after the fight starts, eased in over `ease`, held, eased back out,
		-- `seconds` long in all; the eye stands `back` studs behind the hero and `up` above, then moves `share` of
		-- the way toward the boss (never nearer than `near` studs to it, never through a wall). Any key, click or tap
		-- skips it; it waits up to `wait` s for a cutscene to end, and only plays within `reach` studs of the boss.
		intro = {
			delay = 0.5,
			seconds = 2.2,
			ease = 0.45,
			back = 14,
			up = 6,
			share = 0.55,
			near = 14,
			look = 0.6, -- the shot looks at this share of the boss's height
			wait = 4,
			reach = 240,
			slam = { ring = 26, shake = { 0.6, 1.4 }, dust = 18 },
			pose = "slam", -- the robot's entrance clip (EnemyRenderer.act)
			roarWord = "!!", -- no free text: a fixed mark over it as it lands
		},
		-- 2. the wind-up of every telegraphed attack: the boss glows (a Highlight, `glow` fill at the hit, eased up
		-- from `glowFrom`), and a rising whine plays `whine.n` times over the warning, its pitch climbing from
		-- `from` to `to` (Lane B's bossWindup: one rising 1.5 s whine, so it plays once). `hit.shake`: the strike's shake near it.
		windup = {
			glowFrom = 0.85,
			glow = 0.35,
			color = { 255, 90, 60 },
			whine = { n = 1, from = 1, to = 1, volume = 0.7, row = "bossWindup" },
			hit = { shake = { 0.45, 1.1 }, near = 90 },
		},
		-- 3. the punish window after a big attack (the server's EnemyService.expose / Config.Boss.opening: it stands
		-- still and takes `mult` x): gold dazed stars circle its head (`stars` by preset), it shows a gold outline,
		-- OPENING! reads over it and your hits on it read bigger (`numberScale` x) while it lasts
		opening = {
			stars = { low = 2, medium = 3, high = 5 },
			starSize = 1.6,
			spin = 3, -- turns a second
			outline = { 255, 210, 60 },
			numberScale = 1.5,
		},
		-- 4. a stagger at every phase line: on top of the finisher's bossPhase beat (hit stop, slow-mo, impact
		-- frames), a camera punch, shell chunks flung off it (`chunks` by preset, inside the debris budget) and
		-- Lane B's bossStagger sting. A boss with no phases of its own (the evil twin) staggers on this device at
		-- `lines` (health shares)
		stagger = {
			punch = 0.18,
			shake = { 0.5, 1.6 },
			chunks = { low = 3, medium = 6, high = 10 },
			chunkLife = 2.4,
			chunkSpeed = 34,
			lines = { 0.66, 0.33 },
		},
		-- 5. hits on a boss: your heavy hits and crits hold a hit stop of `stop` s (at most one every `gap` s), spray
		-- `sparks` x the sparks, make it flinch like a heavy hit, and read `numberScale` x bigger
		hit = { stop = 0.1, gap = 0.22, sparks = 2, numberScale = 1.3, near = 30 },
		-- 6. the finisher: the finisher's bossDead slow-mo (Cinema.finisher), then `delay` s on the camera orbits the
		-- boss for `seconds` (`radius`, `up`, `turn` radians) while the victory sting (`sting`) plays and the BOSS
		-- DEFEATED banner reads; the result card follows as before
		finish = { delay = 0.3, seconds = 2.4, radius = 20, up = 7, turn = 1.4, sting = "bossDefeated" },
		-- the solo check (tests/boss_cinema_test.luau): a mission boss at its mission's level takes one hero `min` to
		-- `max` s at `power` x Power a second with `uptime` (Decisions 2026-11-20's model), less the openings' share
		solo = { power = 1.8, uptime = 0.7, min = 40, max = 100 },
		-- 7. the joints (EL 210, Shared.BossRig over Shared.BossPose, run by Fx.BossAnim): by preset, `links` springs
		-- a chain runs (links past it follow rigidly but still curve, sway and fold), at most `springs` a boss,
		-- sub-stepped every `step` s. A hit bends the segment it lands on with `hit` of its full push (heavy hits
		-- and crits `heavy`), at most once every `hitGap` s a segment
		rig = {
			-- subs: the most spring sub-steps a pose (the missions lane's phone pass, 2026-11-23: a slow phone frame
			-- or a far boss's 8 Hz pose no longer runs a sub-step for every `step` it skipped)
			low = { links = 2, springs = 10, step = 1 / 30, subs = 2 },
			medium = { links = 4, springs = 20, step = 1 / 45, subs = 4 },
			high = { links = 8, springs = 40, step = 1 / 60, subs = 6 },
			hit = 0.5,
			heavy = 1,
			hitGap = 0.12,
		},
	},

	news = {
		-- your picks on this device's ticker (StoryPlan.newsLines, EL 840): the latest `remember` of them, after this
		-- prefix (DRAFT words)
		remember = 3,
		rememberPrefix = "BRIGHTHARBOR REMEMBERS: ",
		feed = 8, -- facts kept for the ticker
		repeatGap = 90, -- the same kind for the same hero is news once in this many seconds
		breaking = 12, -- seconds a fresh flash stays on BREAKING NEWS
		reel = { crane = 9, ticker = 14 }, -- the screens' rotation: Crane's segment, then the ticker
		tickerSpeed = 0.06, -- share of the ticker's width a second
		streak = { gap = 300, at = { 3, 5, 10, 20 } }, -- incident clears in a row (each within gap seconds)
		channel = "BHN 24 / BRIGHTHARBOR NEWS",
		-- Crane on TV (fixed lines, his segment rotates through them)
		crane = {
			"Silas Crane: A registered hero is a safe hero. Register your powers today.",
			"Silas Crane: Crane Industries keeps Brightharbor bright. Every street, every night.",
			"Silas Crane: Rogue Sparks put your family at risk. Report them. We will do the rest.",
			"Silas Crane: The heroes on my stage are the best this city has. Trust them.",
		},
		-- the templates: %s is the hero name (CreatorRules.heroName) and %t the thing (a boss, a fake, a
		-- mission, a number); no other text ever goes in
		templates = {
			boss = "BREAKING: IT'S %t. HEROES AND VILLAINS ON THE WAY", -- %t: its name and title
			bossDown = "%s BRINGS DOWN %t",
			bossAway = "%t ESCAPES. CITY CLEANS UP",
			unmask = "%s CRACKS %t'S FACE. IT'S A ROBOT FAKE",
			streak = "%s CLEARS %t INCIDENTS IN A ROW",
			heist = "%s STOPS A ROBOT HEIST",
			heistVillain = "%s PULLS OFF A ROBOT HEIST",
			act1 = '%s FINISHES "%t"',
			double = "BREAKING: A FAKE OF %s IS LOOSE IN THE CITY", -- lore step 9: Your double starts
			doubleDown = "%s CRACKS THEIR OWN DOUBLE",
			-- lore step 12 (the city remembers): a hero reaching a high reputation rank (%t: the rank and its
			-- title), a side-vs-side event starting and its result (%t: the event's card name)
			repVigil = "THE CITY TRUSTS %s: VIGIL TRUST %t",
			repSyndicate = "THE CITY FEARS %s: SYNDICATE FEAR %t",
			sideStart = "BREAKING: VIGIL AND SYNDICATE CLASH IN THE %t",
			sideVigil = "%s AND THE VIGIL WIN THE %t",
			sideSyndicate = "%s AND THE SYNDICATE TAKE THE %t",
			sideDraw = "NO WINNER IN THE %t",
			-- WP5: a Suspicious Hero's mask cracked in the street (no flash: it is everyday news; drafts)
			fakeVigil = "%s UNMASKS A FAKE HERO: IT WAS A ROBOT ALL ALONG",
			fakeSyndicate = "PANIC IN THE STREETS: %s CRACKS A HERO'S FACE AND FINDS METAL",
			-- Everything Left 487, the weekly villain plot (%t: the plot's headline, its name and a stage, or the bar)
			plotStart = "THIS WEEK: %t",
			plotVigil = "THE VIGIL PUSHES BACK %t",
			plotSyndicate = "THE SYNDICATE CASHES IN ON %t",
			plotNow = "WEEKLY PLOT: %t",
		},
		-- Everything Left 356: a fact from another server starts with this (DRAFT)
		farPrefix = "ELSEWHERE IN BRIGHTHARBOR: ",
		farTemplates = { boss = "ELSEWHERE IN BRIGHTHARBOR: %t LANDS. HEROES AND VILLAINS ON THE WAY" },
		-- these also flash on every HUD (toast + corner TV)
		flash = { boss = true, unmask = true, double = true, sideStart = true },
		-- the corner TV: a flash plays this long; any other new fact shows on its ticker for `fact` s; with nothing
		-- new, Crane's segment airs every `craneEvery` s for `crane` s (never in the prologue, a mission or a scene)
		-- on = false (nate's playtests 2026-11-20 "no TV", 2026-11-21 "still getting the silas crane tv on my
		-- screen"): the corner TV never shows; a boss landing still toasts, the big city screens keep the news
		tv = { on = false, seconds = 7, fact = 5, crane = 8, craneEvery = 180, scroll = 10 },
		-- the big screens: where they hang (NewsPlan.screens picks the buildings from the world)
		screens = {
			downtown = 3, -- the Downtown towers nearest the plaza that get a screen
			minTop = 60, -- a screen building's roof is at least this high above the street
			size = { 36, 20 }, -- studs
			plaza = { size = { 28, 16 }, height = 22, back = 70 }, -- the plaza's own screen on its frame
			uptown = { size = { 70, 40 } }, -- the Crane billboard on Uptown's landmark
		},
	},

	comic = {
		-- (tone pass) a dusty wash over every rendered panel: the uploads are brighter than the film around them
		wash = { 184, 176, 166 },
		pages = {
			-- The exposition a brand-new hero sees before the creator (fix-flow, 2026-11-19; Config.Story.opening.intro):
			-- who you are, Brightharbor, the Spark, the hunt and Crane's machines, in the lore's own facts (Crane's
			-- ceremony line, Lodestar's safehouse line). gaps136: rendered like Act 2's pages (art/blender/scenes.py
			-- S_intro; Config.ComicArt "intro.<n>") and the game's opening again (the intro film is off).
			intro = {
				title = "BRIGHTHARBOR",
				panels = {
					{
						rect = { 0.03, 0.12, 0.45, 0.4 },
						sky = { 115, 139, 158 },
						ground = { 50, 54, 62 },
						scene = "city",
						caption = "Brightharbor: a bright city by the sea, cheering for its famous heroes.",
						at = 0,
					},
					{
						rect = { 0.52, 0.12, 0.45, 0.4 },
						sky = { 160, 136, 105 },
						ground = { 46, 42, 50 },
						scene = "blast",
						caption = "Ten years ago the Spark woke powers in people, and it nearly tore the city apart.",
						at = 3.5,
					},
					{
						rect = { 0.03, 0.56, 0.45, 0.38 },
						sky = { 70, 46, 50 },
						ground = { 27, 24, 31 },
						scene = "scan",
						caption = "Now Crane Industries scans for the Spark, and Crane's machines hunt anyone who has it.",
						at = 7.5,
					},
					{
						rect = { 0.52, 0.56, 0.45, 0.38 },
						sky = { 169, 163, 147 },
						ground = { 60, 56, 60 },
						scene = "spark",
						caption = "Today the Spark woke in you. Nobody knows yet. So... who are you?",
						at = 11.5,
					},
				},
			},
			-- "The old heroes' last stand" (the Crater lore: a Crane lab blew up in the battle where the old
			-- heroes fell). A neutral sample; Crane's own backstory pages wait for nate (Act 2).
			lastStand = {
				title = "THE OLD HEROES' LAST STAND",
				panels = {
					{
						rect = { 0.03, 0.12, 0.45, 0.4 },
						sky = { 160, 136, 105 },
						ground = { 46, 42, 50 },
						scene = "city",
						caption = "Years ago, the Crater was a busy city block.",
						at = 0,
					},
					{
						rect = { 0.52, 0.12, 0.45, 0.4 },
						sky = { 70, 46, 50 },
						ground = { 27, 24, 31 },
						scene = "stand",
						caption = "The old heroes made their last stand there against the machines.",
						at = 3,
					},
					{
						rect = { 0.03, 0.56, 0.3, 0.38 },
						sky = { 169, 163, 147 },
						ground = { 60, 56, 60 },
						scene = "blast",
						caption = "Mid-battle, a Crane Industries lab went up in a flash.",
						at = 6.5,
					},
					{
						rect = { 0.36, 0.56, 0.61, 0.38 },
						sky = { 50, 55, 67 },
						ground = { 21, 21, 25 },
						scene = "crater",
						caption = "When the dust settled, the old heroes were gone. Only the Crater was left.",
						at = 10,
					},
				},
			},
			-- June's flashback (Act 2 missions 3 to 6, 2026-11-22): the lore doc's six approved pages (nate 2026-11-19), three
			-- on each comic page, read in The Archive from Crane's own drawings of her. Captions follow the doc's panel
			-- words; the quoted lines are the doc's own. Rendered art since 2026-11-22 (art/blender/scenes.py; Config.ComicArt
			-- "juneOne.<n>", "juneTwo.<n>", "stolenLight.<n>"): June's Spark is a light flash, her memorial umbrellas and a star.
			juneOne = {
				title = "JUNE",
				panels = {
					{
						rect = { 0.03, 0.12, 0.45, 0.4 },
						sky = { 164, 147, 121 },
						ground = { 57, 49, 45 },
						scene = "radio",
						caption = "Two kids: young Silas fixes an old radio in the garage. Little June hands him the wrong tools.",
						at = 0,
					},
					{
						rect = { 0.52, 0.12, 0.45, 0.4 },
						sky = { 171, 169, 153 },
						ground = { 57, 49, 45 },
						scene = "glow",
						caption = "June's Spark flares for the first time and lights up the whole garage. Silas is amazed, and a little scared.",
						at = 4.5,
					},
					{
						rect = { 0.03, 0.56, 0.94, 0.38 },
						sky = { 111, 127, 148 },
						ground = { 50, 54, 62 },
						scene = "vigil",
						caption = "The Vigil comes: a younger Lodestar offers to train her. Silas begs her not to go. She goes anyway, grinning.",
						at = 9,
					},
				},
			},
			juneTwo = {
				title = "JUNE",
				panels = {
					{
						rect = { 0.03, 0.12, 0.45, 0.4 },
						sky = { 166, 161, 146 },
						ground = { 131, 123, 111 },
						scene = "letters",
						caption = "Letters home, full of doodles: \"Star says I'm the strongest he's ever trained!\"",
						at = 0,
					},
					{
						rect = { 0.52, 0.12, 0.45, 0.4 },
						sky = { 64, 68, 76 },
						ground = { 35, 37, 41 },
						scene = "funeral",
						caption = 'A rainy funeral. The Vigil says "an accident in the field" and nothing more.',
						at = 4.5,
					},
					{
						rect = { 0.03, 0.56, 0.94, 0.38 },
						sky = { 122, 134, 147 },
						ground = { 57, 61, 69 },
						scene = "ribbon",
						caption = 'Years later, Silas cuts the ribbon on Crane Industries: "No more Sparks. No more accidents."',
						at = 9,
					},
				},
			},
			-- Act 2's last page (Stolen Light): the broadcast ends, a Crane lab lights up, Crane walks out glowing with a
			-- stolen Spark (the lore's Act 3 finale: Crane in a suit lit by stolen Sparks). DRAFT captions
			stolenLight = {
				title = "STOLEN LIGHT",
				panels = {
					{
						rect = { 0.03, 0.12, 0.45, 0.4 },
						sky = { 28, 28, 40 },
						ground = { 21, 21, 25 },
						scene = "tv",
						caption = "The broadcast ends. The whole city is talking about the Vigil.",
						at = 0,
					},
					{
						rect = { 0.52, 0.12, 0.45, 0.4 },
						sky = { 25, 33, 46 },
						ground = { 21, 21, 25 },
						scene = "lab",
						caption = "Across town, every light in a Crane lab flickers at once.",
						at = 4,
					},
					{
						rect = { 0.03, 0.56, 0.94, 0.38 },
						sky = { 16, 21, 33 },
						ground = { 17, 17, 21 },
						scene = "glowing",
						caption = "Silas Crane walks out, glowing with a Spark that was never his.",
						at = 8,
					},
				},
			},
			-- Act 3 (2026-11-22, Everything Left 304, 308, 309, 310): the truce's unmasking, Lodestar's light, each side's
			-- ending and the last stolen Spark (the lore's hook). DRAFT captions. Rendered art since 2026-11-22
			-- (art/blender/scenes.py; Config.ComicArt "vantaMask.<n>", "lodestarLight.<n>", "vigilEnd.<n>",
			-- "syndicateEnd.<n>", "lastSpark.<n>"); Lodestar's light is a gold dome then his star, never a body.
			vantaMask = {
				title = "THE CHAIRMAN",
				panels = {
					{
						rect = { 0.03, 0.12, 0.45, 0.82 },
						sky = { 24, 16, 28 },
						ground = { 37, 29, 33 },
						scene = "unmask",
						caption = "On the roofs of Old Town, the Chairman lifts the mask that nobody has ever seen under.",
						at = 0,
					},
					{
						rect = { 0.52, 0.12, 0.45, 0.82 },
						sky = { 42, 26, 50 },
						ground = { 37, 29, 33 },
						scene = "duchess",
						caption = "Duchess Vanta. The Opal Room's queen ran the Syndicate all along.",
						at = 6,
					},
				},
			},
			lodestarLight = {
				title = "LODESTAR",
				panels = {
					{
						rect = { 0.03, 0.12, 0.45, 0.4 },
						sky = { 166, 156, 128 },
						ground = { 41, 41, 50 },
						scene = "sacrifice",
						caption = "Lodestar gives the shield every last bit of his Spark.",
						at = 0,
					},
					{
						rect = { 0.52, 0.12, 0.45, 0.4 },
						sky = { 142, 155, 165 },
						ground = { 41, 41, 50 },
						scene = "glow",
						caption = "For a moment he is as bright as June was. Then the shield breaks.",
						at = 4.5,
					},
					{
						rect = { 0.03, 0.56, 0.94, 0.38 },
						sky = { 29, 30, 41 },
						ground = { 35, 35, 43 },
						scene = "emblem",
						caption = "When the light fades, only his star is left, still warm.",
						at = 9,
					},
				},
			},
			vigilEnd = {
				title = "HUMAN AGAIN",
				panels = {
					{
						rect = { 0.03, 0.12, 0.45, 0.4 },
						sky = { 144, 160, 167 },
						ground = { 48, 48, 56 },
						scene = "spark",
						caption = "The stolen Sparks pour out of Crane and streak home across the city.",
						at = 0,
					},
					{
						rect = { 0.52, 0.12, 0.45, 0.4 },
						sky = { 87, 95, 111 },
						ground = { 48, 48, 56 },
						scene = "arrest",
						caption = "What is left is just Silas: no Spark, no suit, very tired.",
						at = 6,
					},
					{
						rect = { 0.03, 0.56, 0.94, 0.38 },
						sky = { 161, 139, 119 },
						ground = { 55, 55, 63 },
						scene = "city",
						caption = "At sunrise the Vigil walks him down the tower steps, and the city watches.",
						at = 11,
					},
				},
			},
			syndicateEnd = {
				title = "NEW MANAGEMENT",
				panels = {
					{
						rect = { 0.03, 0.12, 0.45, 0.4 },
						sky = { 30, 34, 46 },
						ground = { 28, 28, 34 },
						scene = "vaultdoor",
						caption = "The Spark Vault's door swings shut. Silas Crane is on the wrong side of it.",
						at = 0,
					},
					{
						rect = { 0.52, 0.12, 0.45, 0.4 },
						sky = { 42, 26, 50 },
						ground = { 28, 28, 34 },
						scene = "duchess",
						caption = "Duchess Vanta takes his chair at the top of the tower.",
						at = 6,
					},
					{
						rect = { 0.03, 0.56, 0.94, 0.38 },
						sky = { 19, 15, 28 },
						ground = { 21, 21, 25 },
						scene = "tower",
						caption = "Over the city, the tower's sign lights up for its new owners.",
						at = 11,
					},
				},
			},
			lastSpark = {
				title = "ONE MORE",
				panels = {
					{
						rect = { 0.03, 0.12, 0.94, 0.82 },
						sky = { 9, 10, 14 },
						ground = { 14, 14, 18 },
						scene = "lastspark",
						caption = "Far under the city, in a Crane lab nobody has found, one stolen Spark is still glowing.",
						at = 0,
					},
				},
			},
			-- Wren's story (The Hero Academy, step 5): how the honours class works
			wrenStory = {
				title = "WREN'S FIRST WEEK AT HALO ACADEMY",
				panels = {
					{
						rect = { 0.03, 0.12, 0.45, 0.4 },
						sky = { 115, 139, 158 },
						ground = { 64, 72, 60 },
						scene = "school",
						caption = "Halo Academy said I was special. Free lessons for kids with Sparks.",
						at = 0,
					},
					{
						rect = { 0.52, 0.12, 0.45, 0.4 },
						sky = { 166, 156, 128 },
						ground = { 48, 48, 56 },
						scene = "stand",
						caption = "Headmaster Halo picked me for the honours class. Everyone clapped.",
						at = 3.5,
					},
					{
						rect = { 0.03, 0.56, 0.45, 0.38 },
						sky = { 30, 34, 42 },
						ground = { 21, 21, 25 },
						scene = "scan",
						caption = "Downstairs, a machine measured my Spark. A robot stood up with my powers.",
						at = 7,
					},
					{
						rect = { 0.52, 0.56, 0.45, 0.38 },
						sky = { 150, 103, 83 },
						ground = { 39, 35, 39 },
						scene = "city",
						caption = "So I ran. And I kept running until I found you.",
						at = 10.5,
					},
				},
			},
			-- Toby's story (Wind-Up Lane, step 5): how the Toymaker uses him. (tone pass, 2026-12-25) three panels,
			-- not four: the bright toy blocks on the lawn are gone
			tobyStory = {
				title = "TOBY",
				panels = {
					{
						rect = { 0.03, 0.12, 0.45, 0.4 },
						sky = { 126, 147, 161 },
						ground = { 84, 108, 76 },
						scene = "toyshop",
						caption = "The clockmaker on our street said I was special. He asked what I was afraid of.",
						at = 0,
					},
					{
						rect = { 0.52, 0.12, 0.45, 0.4 },
						sky = { 61, 56, 73 },
						ground = { 46, 42, 46 },
						scene = "tantrum",
						caption = "I told him. So every night he locks me in with it, until I am.",
						at = 3.5,
					},
					{
						rect = { 0.03, 0.56, 0.94, 0.38 },
						sky = { 28, 28, 36 },
						ground = { 21, 21, 25 },
						scene = "tap",
						caption = "There's an engine in the basement. It runs on me. When I'm scared, they march.",
						at = 7,
					},
				},
			},
			-- The Harvest King's story (The Harvest King, step 5): the drought, his Spark, the beast he grew
			kingStory = {
				title = "THE SUMMER THE RAIN STOPPED",
				panels = {
					{
						rect = { 0.03, 0.12, 0.45, 0.4 },
						sky = { 160, 138, 101 },
						ground = { 106, 90, 70 },
						scene = "farm",
						caption = "Three summers without rain. Every farm out here was drying up.",
						at = 0,
					},
					{
						rect = { 0.52, 0.12, 0.45, 0.4 },
						sky = { 115, 139, 158 },
						ground = { 68, 89, 56 },
						scene = "sprout",
						caption = "Then my Spark woke up. Anything I touched would grow. Anything.",
						at = 3.5,
					},
					{
						rect = { 0.03, 0.56, 0.45, 0.38 },
						sky = { 91, 107, 127 },
						ground = { 48, 69, 44 },
						scene = "beast",
						caption = "So I grew a guardian to keep the crows off. It grew. And grew.",
						at = 7,
					},
					{
						rect = { 0.52, 0.56, 0.45, 0.38 },
						sky = { 150, 103, 83 },
						ground = { 50, 58, 42 },
						scene = "farm",
						caption = "Now it's always hungry. But it's mine. Nobody hurts what I made.",
						at = 10.5,
					},
				},
			},
			-- The legend of Captain Brine (The Salt Dogs, step 5): Nell tells how the ghost ship works
			brineLegend = {
				title = "THE LEGEND OF CAPTAIN BRINE",
				panels = {
					{
						rect = { 0.03, 0.12, 0.45, 0.4 },
						sky = { 113, 133, 147 },
						ground = { 56, 84, 105 },
						scene = "pier",
						caption = "Brine was a salvage diver off Gull Point. One day his Spark woke in the deep.",
						at = 0,
					},
					{
						rect = { 0.52, 0.12, 0.45, 0.4 },
						sky = { 44, 48, 60 },
						ground = { 27, 39, 52 },
						scene = "salvage",
						caption = "He pulled old diving robots off the sea floor and made them his crew.",
						at = 3.5,
					},
					{
						rect = { 0.03, 0.56, 0.45, 0.38 },
						sky = { 30, 34, 42 },
						ground = { 22, 33, 41 },
						scene = "ghostship",
						caption = "Then the ghost ship came out of the fog. Sailors jumped ship. Brine took the rest.",
						at = 7,
					},
					{
						rect = { 0.52, 0.56, 0.45, 0.38 },
						sky = { 21, 21, 25 },
						ground = { 16, 20, 24 },
						scene = "seacave",
						caption = "Every crate goes to his sea cave. Nobody who went looking ever found it.",
						at = 10.5,
					},
				},
			},
			-- The Pitboss's story (The Pit, step 5): the old quarry, his stone Spark, the ring, the debts
			pitStory = {
				title = "THE BOSS OF THE PIT",
				panels = {
					{
						rect = { 0.03, 0.12, 0.45, 0.4 },
						sky = { 155, 120, 92 },
						ground = { 98, 89, 81 },
						scene = "quarry",
						caption = "When the Old Quarry shut down, the Gravel family kept the mine tunnels under it.",
						at = 0,
					},
					{
						rect = { 0.52, 0.12, 0.45, 0.4 },
						sky = { 60, 56, 68 },
						ground = { 73, 69, 67 },
						scene = "stone",
						caption = "Then the eldest son's Spark woke up. His skin turned to quarry stone.",
						at = 3.5,
					},
					{
						rect = { 0.03, 0.56, 0.45, 0.38 },
						sky = { 27, 24, 31 },
						ground = { 77, 69, 61 },
						scene = "ring",
						caption = "He never lost a fight. So he dug a ring, sold tickets and took the bets.",
						at = 7,
					},
					{
						rect = { 0.52, 0.56, 0.45, 0.38 },
						sky = { 38, 18, 19 },
						ground = { 57, 49, 45 },
						scene = "ring",
						caption = "Lose in the Pit and you owe the family. So you fight again. Nobody walks out.",
						at = 10.5,
					},
				},
			},
			-- The Sunken City (the Underwater chain, step 5): the tale of Velmara and its guardian, from the
			-- mosaics in the drowned city's halls
			tidewrightTale = {
				title = "THE LAST GUARDIAN OF VELMARA",
				panels = {
					{
						rect = { 0.03, 0.12, 0.45, 0.4 },
						sky = { 114, 139, 151 },
						ground = { 137, 129, 109 },
						scene = "velmara",
						caption = "Long ago Velmara stood in the sun, a city of bronze towers by the bay.",
						at = 0,
					},
					{
						rect = { 0.52, 0.12, 0.45, 0.4 },
						sky = { 37, 41, 53 },
						ground = { 29, 46, 62 },
						scene = "flood",
						caption = "Then a great storm drowned it. Its people swam for the shore and never came back.",
						at = 3.5,
					},
					{
						rect = { 0.03, 0.56, 0.45, 0.38 },
						sky = { 20, 32, 45 },
						ground = { 18, 26, 34 },
						scene = "guardian",
						caption = "They left the Tidewright to keep the city safe. It waited, and waited, and slept.",
						at = 7,
					},
					{
						rect = { 0.52, 0.56, 0.45, 0.38 },
						sky = { 20, 27, 35 },
						ground = { 17, 23, 29 },
						scene = "dredger",
						caption = "Last week a salvage drill cracked the seal. The guardian woke up angry.",
						at = 10.5,
					},
				},
			},
			-- The Last Partner (Lodestar's line, step 5): the two stars, the diner, the fire, a stranger with her face
			vesperStory = {
				title = "THE EVENING STAR",
				panels = {
					{
						rect = { 0.03, 0.12, 0.45, 0.4 },
						sky = { 31, 35, 55 },
						ground = { 21, 21, 29 },
						scene = "twostars",
						caption = "For twelve years Lodestar and Vesper kept Brightharbor's night sky safe.",
						at = 0,
					},
					{
						rect = { 0.52, 0.12, 0.45, 0.4 },
						sky = { 21, 21, 34 },
						ground = { 39, 35, 39 },
						scene = "diner",
						caption = "After every patrol: the Night Owl diner, two coffees, the booth by the window.",
						at = 3.5,
					},
					{
						rect = { 0.03, 0.56, 0.45, 0.38 },
						sky = { 66, 33, 29 },
						ground = { 42, 30, 30 },
						scene = "blast",
						caption = "Then the harbour fire, last winter. Vesper flew in for the last family and never came out.",
						at = 7,
					},
					{
						rect = { 0.52, 0.56, 0.45, 0.38 },
						sky = { 164, 141, 154 },
						ground = { 77, 65, 77 },
						scene = "tv",
						caption = "Last month she was back: rich, famous, on every screen. She walked right past him.",
						at = 10.5,
					},
				},
			},
			-- Finding Lark (Patch's line, step 5): two kids on a roof, the net vans, the pound, the radio
			larkStory = {
				title = "THE SPARK POUND",
				panels = {
					{
						rect = { 0.03, 0.12, 0.45, 0.4 },
						sky = { 157, 127, 102 },
						ground = { 53, 49, 53 },
						scene = "sisters",
						caption = "Lark raised her kid brother alone. Patch could fix any radio. Lark could fly.",
						at = 0,
					},
					{
						rect = { 0.52, 0.12, 0.45, 0.4 },
						sky = { 41, 41, 50 },
						ground = { 34, 34, 38 },
						scene = "van",
						caption = "Then the net vans came. Catchpole hunts Sparks for the bounty on their heads.",
						at = 3.5,
					},
					{
						rect = { 0.03, 0.56, 0.45, 0.38 },
						sky = { 28, 30, 34 },
						ground = { 48, 49, 52 },
						scene = "cage",
						caption = "Twelve cages in a Docks warehouse. A collar on every Spark, so none can fight back.",
						at = 7,
					},
					{
						rect = { 0.52, 0.56, 0.45, 0.38 },
						sky = { 16, 21, 33 },
						ground = { 28, 28, 36 },
						scene = "city",
						caption = "For a year Patch searched every radio wave in the city. Tonight one answered.",
						at = 10.5,
					},
				},
			},
			-- Hostile Takeover (the Syndicate boss's line, step 4): the Torch Crew, the fires, the Duchess, the job
			scorchStory = {
				title = "THE TORCH CREW",
				panels = {
					{
						rect = { 0.03, 0.12, 0.45, 0.4 },
						sky = { 153, 114, 86 },
						ground = { 57, 49, 45 },
						scene = "garage",
						caption = "Sal Scorch started with one tow truck and a lighter. Now his Torch Crew owns the garages.",
						at = 0,
					},
					{
						rect = { 0.52, 0.12, 0.45, 0.4 },
						sky = { 66, 33, 29 },
						ground = { 42, 30, 30 },
						scene = "blast",
						caption = "Pay the Crew, or your shop catches fire. Nobody in Old Town says no twice.",
						at = 3.5,
					},
					{
						rect = { 0.03, 0.56, 0.45, 0.38 },
						sky = { 34, 17, 26 },
						ground = { 53, 37, 33 },
						scene = "club",
						caption = "For twenty years Duchess Vanta ran Old Town from the Opal Room. Scorch wants her chair.",
						at = 7,
					},
					{
						rect = { 0.52, 0.56, 0.45, 0.38 },
						sky = { 26, 22, 34 },
						ground = { 33, 29, 37 },
						scene = "city",
						caption = "So the Duchess wants him gone, by someone nobody in Old Town knows. You.",
						at = 10.5,
					},
				},
			},
			-- The Scoop (the reporter's line, step 5): the news, the cuts, the last van, the uplink
			cutStory = {
				title = "THE STORIES THAT NEVER AIRED",
				panels = {
					{
						rect = { 0.03, 0.12, 0.45, 0.4 },
						sky = { 95, 119, 144 },
						ground = { 50, 54, 62 },
						scene = "tv",
						caption = "Every night BHN 24 tells Brightharbor what happened today. Most of it, anyway.",
						at = 0,
					},
					{
						rect = { 0.52, 0.12, 0.45, 0.4 },
						sky = { 21, 21, 25 },
						ground = { 28, 28, 32 },
						scene = "blackout",
						caption = "Some stories never air. Tapes vanish. Screens go black in the middle of a sentence.",
						at = 3.5,
					},
					{
						rect = { 0.03, 0.56, 0.45, 0.38 },
						sky = { 159, 132, 104 },
						ground = { 55, 55, 59 },
						scene = "van",
						caption = "Nora Bright has one van, one camera and one uplink the Censor can't reach.",
						at = 7,
					},
					{
						rect = { 0.52, 0.56, 0.45, 0.38 },
						sky = { 24, 28, 44 },
						ground = { 28, 28, 36 },
						scene = "city",
						caption = "If the uplink holds, every screen in the city shows the truth at once.",
						at = 10.5,
					},
				},
			},
			-- The Ashgrove Test (the Lab origin line, step 5): the test, the flash, the shut lab, the one Spark
			kindlerTruth = {
				title = "THE ASHGROVE TEST",
				panels = {
					{
						rect = { 0.03, 0.12, 0.45, 0.4 },
						sky = { 112, 133, 145 },
						ground = { 64, 68, 76 },
						scene = "lab",
						caption = "Ashgrove Labs paid volunteers to sit in the Kindler, a ring of light. Most felt nothing.",
						at = 0,
					},
					{
						rect = { 0.52, 0.12, 0.45, 0.4 },
						sky = { 30, 34, 51 },
						ground = { 44, 48, 60 },
						scene = "kindler",
						caption = "Then it was your turn. The ring flashed, and something inside you lit up.",
						at = 3.5,
					},
					{
						rect = { 0.03, 0.56, 0.45, 0.38 },
						sky = { 42, 42, 54 },
						ground = { 35, 35, 43 },
						scene = "city",
						caption = "By morning the lab was shut and its files wiped. The director kept testing in secret.",
						at = 7,
					},
					{
						rect = { 0.52, 0.56, 0.45, 0.38 },
						sky = { 168, 160, 133 },
						ground = { 40, 36, 48 },
						scene = "spark",
						caption = "The Kindler never made a Spark. Every powered person has one. It only woke yours.",
						at = 10.5,
					},
				},
			},
			-- Starblood Calling (the Alien origin line, step 5): the falling ship, the pilot who stayed, the song
			podMessage = {
				title = "STARBLOOD",
				panels = {
					{
						rect = { 0.03, 0.12, 0.45, 0.4 },
						sky = { 21, 19, 33 },
						ground = { 49, 53, 45 },
						scene = "starfall",
						caption = "Long ago a little ship fell from the stars and came down past Radio Hill.",
						at = 0,
					},
					{
						rect = { 0.52, 0.12, 0.45, 0.4 },
						sky = { 161, 139, 119 },
						ground = { 79, 91, 66 },
						scene = "seedship",
						caption = "Its pilot stayed, and had a family. The star blood was passed down and down.",
						at = 3.5,
					},
					{
						rect = { 0.03, 0.56, 0.45, 0.38 },
						sky = { 34, 30, 50 },
						ground = { 64, 72, 56 },
						scene = "radiomast",
						caption = "This week the old pod woke up, and began to sing to its family.",
						at = 7,
					},
					{
						rect = { 0.52, 0.56, 0.45, 0.38 },
						sky = { 168, 160, 133 },
						ground = { 40, 36, 48 },
						scene = "spark",
						caption = "Its message: every Spark is one Spark. Star blood only woke the one in you.",
						at = 10.5,
					},
				},
			},
			-- The Last Owner (the Magic origin line, step 5): the great magician, his relic, his rival, the one Spark
			relicTruth = {
				title = "THE LAST OWNER",
				panels = {
					{
						rect = { 0.03, 0.12, 0.45, 0.4 },
						sky = { 60, 28, 36 },
						ground = { 42, 30, 30 },
						scene = "stage",
						caption = "Forty years ago, Ambrose the Astonishing filled every theatre in Old Town.",
						at = 0,
					},
					{
						rect = { 0.52, 0.12, 0.45, 0.4 },
						sky = { 27, 22, 39 },
						ground = { 38, 29, 38 },
						scene = "relic",
						caption = "His secret was a little relic. Whenever he held it, his Spark woke up.",
						at = 3.5,
					},
					{
						rect = { 0.03, 0.56, 0.45, 0.38 },
						sky = { 34, 17, 26 },
						ground = { 30, 22, 26 },
						scene = "stage",
						caption = "Jealous Morrow had no Spark. He tried to steal it, so Ambrose vanished for good.",
						at = 7,
					},
					{
						rect = { 0.52, 0.56, 0.45, 0.38 },
						sky = { 168, 160, 133 },
						ground = { 40, 36, 48 },
						scene = "spark",
						caption = "The relic was never magic. It only woke the Spark in its owner. Now that is you.",
						at = 10.5,
					},
				},
			},
			-- Suit Recall (the Tech origin line, step 5): the garage, the dead core, the repo crew, the one Spark
			coreTruth = {
				title = "SUIT RECALL",
				panels = {
					{
						rect = { 0.03, 0.12, 0.45, 0.4 },
						sky = { 163, 145, 120 },
						ground = { 79, 75, 71 },
						scene = "tinkergarage",
						caption = "You built the suit in Tinker Tess's garage, from scrapyard parts and a dead core.",
						at = 0,
					},
					{
						rect = { 0.52, 0.12, 0.45, 0.4 },
						sky = { 41, 41, 50 },
						ground = { 60, 58, 56 },
						scene = "suitup",
						caption = "The core stayed dead until you strapped in. Then it lit up.",
						at = 3.5,
					},
					{
						rect = { 0.03, 0.56, 0.45, 0.38 },
						sky = { 141, 112, 84 },
						ground = { 67, 65, 63 },
						scene = "repo",
						caption = "Clawback's robots take back anything that glows. Now they want yours.",
						at = 7,
					},
					{
						rect = { 0.52, 0.56, 0.45, 0.38 },
						sky = { 168, 160, 133 },
						ground = { 40, 36, 48 },
						scene = "spark",
						caption = "The core never made your power. It runs on your Spark, and it always has.",
						at = 10.5,
					},
				},
			},
			-- The Taken Master (the Training origin line, step 5): the dojo, the dawn, the student who fell, the one Spark
			masterLesson = {
				title = "THE TAKEN MASTER",
				panels = {
					{
						rect = { 0.03, 0.12, 0.45, 0.4 },
						sky = { 165, 151, 130 },
						ground = { 100, 84, 67 },
						scene = "dojo",
						caption = "For years you trained at Master Hoshi's dojo on Willow Street.",
						at = 0,
					},
					{
						rect = { 0.52, 0.12, 0.45, 0.4 },
						sky = { 155, 121, 96 },
						ground = { 87, 70, 58 },
						scene = "dojo",
						caption = "Then, one dawn, after a thousand falls, your Spark woke up.",
						at = 3.5,
					},
					{
						rect = { 0.03, 0.56, 0.45, 0.38 },
						sky = { 32, 40, 48 },
						ground = { 34, 34, 38 },
						scene = "suitup",
						caption = "Gale trained just as hard. His Spark never woke, so he built a racing rig.",
						at = 7,
					},
					{
						rect = { 0.52, 0.56, 0.45, 0.38 },
						sky = { 168, 160, 133 },
						ground = { 40, 36, 48 },
						scene = "spark",
						caption = "No one can give you a Spark. Training only wakes the one that was always there.",
						at = 10.5,
					},
				},
			},
			-- Night Shift (Rosa's chain, hero side, step 5): the ward, the doctor who hired her, the drained patients, the signature
			nightShiftStory = {
				title = "THE NIGHT DOCTOR",
				panels = {
					{
						rect = { 0.03, 0.12, 0.45, 0.4 },
						sky = { 30, 34, 51 },
						ground = { 43, 47, 56 },
						scene = "lab",
						caption = "Night shift at St. Brigid's. For six years Rosa has watched over the city's Spark patients.",
						at = 0,
					},
					{
						rect = { 0.52, 0.12, 0.45, 0.4 },
						sky = { 42, 42, 58 },
						ground = { 48, 48, 56 },
						scene = "place",
						caption = "Dr. Vane hired her. On her first night he held her hand and said every patient matters.",
						at = 3.5,
					},
					{
						rect = { 0.03, 0.56, 0.45, 0.38 },
						sky = { 21, 21, 34 },
						ground = { 35, 35, 43 },
						scene = "scan",
						caption = "Then patients started waking up empty: no Spark, no memory. Every transfer slip had one signature.",
						at = 7,
					},
					{
						rect = { 0.52, 0.56, 0.45, 0.38 },
						sky = { 34, 17, 26 },
						ground = { 26, 22, 30 },
						scene = "villain",
						caption = "His. Tonight's name is on Dr. Vane's list, and his orderly bots are already rolling her away.",
						at = 10.5,
					},
				},
			},
			-- Double Cross (Tilly's chain, villain side, step 5): the pitch, the plan, the empty truck, the bounty hunter
			doubleCrossStory = {
				title = "THE JOB OF THE YEAR",
				panels = {
					{
						rect = { 0.03, 0.12, 0.45, 0.4 },
						sky = { 159, 132, 104 },
						ground = { 59, 55, 55 },
						scene = "garage",
						caption = "Tilly Two-Tone had the job of the year: the Mint's coin truck, one guard bot, no capes.",
						at = 0,
					},
					{
						rect = { 0.52, 0.12, 0.45, 0.4 },
						sky = { 163, 145, 120 },
						ground = { 68, 68, 72 },
						scene = "city",
						caption = "You cased the route, stole the uniforms and posted the lookout. Everything went to plan.",
						at = 3.5,
					},
					{
						rect = { 0.03, 0.56, 0.45, 0.38 },
						sky = { 41, 41, 50 },
						ground = { 41, 41, 45 },
						scene = "van",
						caption = "Then the truck doors swung open. No coins. Just a camera, pointed right at you.",
						at = 7,
					},
					{
						rect = { 0.52, 0.56, 0.45, 0.38 },
						sky = { 69, 45, 33 },
						ground = { 43, 35, 31 },
						scene = "villain",
						caption = "Marshal Kane Brass collects on rookies. Tilly sold you to him for her own bounty.",
						at = 10.5,
					},
				},
			},
			-- Fan Mail (Penny's chain, hero side, step 5): the club, the tips, the camera bot, the vice president
			fanMailStory = {
				title = "HE WANTS YOUR LIFE",
				panels = {
					{
						rect = { 0.03, 0.12, 0.45, 0.4 },
						sky = { 165, 151, 130 },
						ground = { 94, 77, 69 },
						scene = "club",
						caption = "Penny's group: forty people who meet every week and read every letter you get.",
						at = 0,
					},
					{
						rect = { 0.52, 0.12, 0.45, 0.4 },
						sky = { 113, 133, 149 },
						ground = { 75, 75, 79 },
						scene = "city",
						caption = "Every letter said where robots would strike next. Every tip came true.",
						at = 3.5,
					},
					{
						rect = { 0.03, 0.56, 0.45, 0.38 },
						sky = { 164, 141, 154 },
						ground = { 77, 65, 77 },
						scene = "tv",
						caption = "A camera bot filmed every rescue and sent the footage to one garage near the shop.",
						at = 7,
					},
					{
						rect = { 0.52, 0.56, 0.45, 0.38 },
						sky = { 48, 32, 52 },
						ground = { 40, 35, 44 },
						scene = "villain",
						caption = "The garage is Rex Archer's. One of their own, with a copy of your suit on the wall.",
						at = 10.5,
					},
				},
			},
			-- Ghost Ferry (Maisie's chain, hero side, step 4): the wreck, the ghost lamps, Sunny, the false beacon
			ghostFerryStory = {
				title = "THE GHOST OF THE SUNRISE",
				panels = {
					{
						rect = { 0.03, 0.12, 0.45, 0.4 },
						sky = { 24, 28, 44 },
						ground = { 30, 34, 42 },
						scene = "ghostship",
						caption = "Long ago the ferry Sunrise ran onto the rocks, the night a harbour light went wrong.",
						at = 0,
					},
					{
						rect = { 0.52, 0.12, 0.45, 0.4 },
						sky = { 16, 21, 33 },
						ground = { 29, 33, 38 },
						scene = "pier",
						caption = "Now every night at three, her lamps blink past Maisie's grandpa's old light.",
						at = 3.5,
					},
					{
						rect = { 0.03, 0.56, 0.45, 0.38 },
						sky = { 34, 46, 54 },
						ground = { 38, 46, 50 },
						scene = "salvage",
						caption = "The ghost is no ghost. It's the Sunrise's guide robot, half rust and still on its route.",
						at = 7,
					},
					{
						rect = { 0.52, 0.56, 0.45, 0.38 },
						sky = { 51, 31, 27 },
						ground = { 32, 28, 28 },
						scene = "villain",
						caption = "For forty years it has warned ships away from a false beacon someone keeps lighting.",
						at = 10.5,
					},
				},
			},
			-- Showstopper (Roxy's chain, villain side, step 5): the glitter show, the photobombs, the badge, the hard drive
			showstopperStory = {
				title = "THE SHOW MUST GO ON",
				panels = {
					{
						rect = { 0.03, 0.12, 0.45, 0.4 },
						sky = { 159, 124, 149 },
						ground = { 75, 59, 75 },
						scene = "stage",
						caption = "Limelight robs a jewel shop and the whole city calls it a show.",
						at = 0,
					},
					{
						rect = { 0.52, 0.12, 0.45, 0.4 },
						sky = { 164, 145, 129 },
						ground = { 72, 63, 72 },
						scene = "tv",
						caption = "So you beat her rooftop record and walked into her live shots. Roxy's channel ran all of it.",
						at = 3.5,
					},
					{
						rect = { 0.03, 0.56, 0.45, 0.38 },
						sky = { 38, 30, 42 },
						ground = { 44, 36, 44 },
						scene = "stage",
						caption = "Then, in her dressing room, under the costumes: a Vigil badge.",
						at = 7,
					},
					{
						rect = { 0.52, 0.56, 0.45, 0.38 },
						sky = { 30, 34, 51 },
						ground = { 35, 35, 43 },
						scene = "villain",
						caption = "Every stunt was a stakeout. Her hard drive holds footage of every crew in town. Yours too.",
						at = 10.5,
					},
				},
			},
		},
		panelIn = 0.4, -- seconds a panel takes to slide in
		-- (EL 826, nate 2026-11-22: "I do like animated comic panels though maybe we can use that for other
		-- scenarios") every page plays as a motion comic (Shared.ComicMotion, CinemaHud): the picture starts `zoom[1]`
		-- of the panel and pushes to `zoom[2]` while drifting up to `pan` of the panel (each panel its own way, or a
		-- panel's own `move` = { x, y, zoom }), over `hold` s or until the next panel lands; the caption types on at
		-- `type` letters a second; the sound word pops `wordAt` s after its panel (a back-out over `wordPop` s, then
		-- a small wobble)
		motion = {
			on = true,
			zoom = { 1.08, 1.2 },
			pan = 0.05,
			hold = 6,
			type = 45,
			wordAt = 0.45,
			wordPop = 0.28,
			wobble = 3,
		},
		ink = { 20, 18, 26 }, -- the ink borders
		paper = { 250, 244, 228 },
	},
	-- cinematic movement (Fx.SpeedFx, 2026-11-23, nate: "the movement needs to feel more cinematic", "making
	-- MOVEMENT cinematic is very important"; Everything Left 848-851)
	-- * streaks: wind lines past the camera from `from` studs/s (full at `full`), `count` per preset, `len` long,
	--   `radius` studs round the travel, from `ahead` to `behind` the eye, moving `rel` of your speed past it, at most
	--   `alpha` opaque; a flash (the boom, a close pass) fades at `flashFade` a second
	-- * ring: the sonic boom's ring, `from` to `to` studs across in `time` s, `alpha` at the start; the view
	--   punches `punch` wide
	-- * pass: every `every` s at `speed`+ in `modes`, a wall or robot within `side` studs at your side whooshes
	--   (the passWhoosh row), shakes, flashes the streaks; at most once every `gap` s
	-- * superLand: a landing from a fall faster than `fall` studs/s slows for a beat (camera.beat.land), thumps
	--   (superLand row) and blows a ground ring `ring` studs across in `time` s
	move = {
		streaks = {
			from = 75,
			full = 160,
			count = { low = 4, medium = 8, high = 12 },
			len = 7,
			width = 0.06,
			radius = { 5, 12 },
			ahead = 45,
			behind = 6,
			rel = 0.6,
			alpha = 0.55,
			flashFade = 2.5,
		},
		ring = { from = 4, to = 34, time = 0.4, alpha = 0.35, punch = 0.07 },
		pass = {
			every = 0.1,
			speed = 70,
			side = 9,
			gap = 0.7,
			shake = { 0.12, 0.12 },
			flash = 0.8,
			modes = { fly = true, dash = true, ride = true, water = true, ground = true },
		},
		superLand = { fall = 90, ring = { 3, 30 }, time = 0.45 },
		-- 861-866 (nate 03:34Z, "any other movement ideas"): takeoff from the ground into flight; a dive at `vy`
		-- studs/s or steeper rumbles every `every` s; an air brake from `from` to under `to` within `within` s;
		-- skimming water under `height` studs at `speed`+; afterimages past `speed`, every `every` s, `max` at once
		takeoff = { ring = { 3, 22 }, time = 0.4, punch = 0.05, shake = { 0.12, 0.15 } },
		dive = { vy = -85, every = 0.2, shake = { 0.2, 0.08 } },
		brake = { from = 80, to = 25, within = 0.5, gap = 1, push = 0.04 },
		skim = { speed = 70, height = 9, every = 0.12, ring = 14 },
		apex = { rise = 55 },
		-- the cloud punch (865): crossing City.ceilingCloudY within `band` studs at `vy`+ studs/s up or down, Clouds
		-- cover `minCover`+: a white wash `alpha` x cover, gone in `time` s, at most every `gap` s
		cloud = { band = 40, vy = 40, minCover = 0.3, alpha = 0.75, time = 0.6, gap = 2 },
		ghosts = { speed = 120, every = 0.07, max = 5, life = 0.28, alpha = 0.55, color = { 190, 225, 255 } },
	},
}
