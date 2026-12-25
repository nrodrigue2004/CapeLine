-- Remembers: "The city remembers" (nate's lore, build plan step 12). Vigil Trust (heroes) and Syndicate Fear
-- (villains) each open their own cosmetic rewards by tier; everything here is looks only, nothing sold or
-- unlocked changes a stat. Pure data; Shared.RepTiers reads it.
-- * Tiers: the 5 reputation ranks of Config.Story.rep.ranks (100, 300, 600, 1,000 and 1,500 points), read on the
--   hero's own side's track (Vigil Trust for heroes, Syndicate Fear for villains). One ladder, so the Journal's
--   RANK and the tier are the same number.
-- * Each tier opens: 2 side styles at Gizmo's bench (bought with earned Credits, never Robux; rows in
--   Config.Gear.styles with tier "Rep" and rep = { track, tier }), a title (the H7 title list) and a hideout
--   upgrade (the HQ cell's dressing, Shared.RepTiers.dressing).
-- * Earn: own-side reputation from the repeatable activities too (Act 1's missions and choices already pay it),
--   paced so rank 3 comes within a few hours past Act 1 and rank 5 is a long-term goal (pace below; tested).
return {
	tracks = { hero = "vigil", villain = "syndicate" },

	-- Own-side reputation per activity (on top of Act 1's missions and choices; StoryService.addRep "side")
	earn = {
		incident = 1, -- each hero who took part in a cleared incident
		contract = 2, -- a finished contract
		event = 2, -- taking part in a world event that cleared
		sideEvent = 6, -- taking part in a side-vs-side event (either side, win or lose)
		sideWin = 6, -- more for the winning side
		sideStep = 2, -- a side quest chain step
		sideFinale = 10, -- a chain's finale step
	},
	-- The pacing model: what a typical hero does in an hour of open-world play (Config.Economy.sim: 6 incidents
	-- and 1.5 contracts a 30 minutes; a hero joins about 2 events an hour and the side events run about once an
	-- hour a server). Shared.RepTiers.pace turns it into hours to each tier after Act 1.
	pace = { incidents = 12, contracts = 3, events = 2, sideEvents = 0.75, winShare = 0.5, sideSteps = 0.5 },
	-- what the pacing test holds it to: hours of play after Act 1 (with its fewest side points)
	paceGoal = { tier3 = { 0, 12 }, tier5 = { 30, 80 } },

	-- Titles (the H7 title list, Shared.BadgeRules.titles): id titleBase + track index x 10 + tier, kept for
	-- as long as the points are there (reputation never goes down)
	titleBase = 4000,
	titles = {
		vigil = { "Friendly Face", "Trusted Name", "City Guardian", "Vigil Champion", "Heart of the City" },
		syndicate = { "Street Menace", "Feared Name", "Shadow Boss", "Syndicate Kingpin", "Boss of the City" },
	},

	-- The hideout upgrade each tier opens (the HQ cell's dressing; same stations, same budgets).
	-- PLACEHOLDER ART: every piece is a part-built box, cylinder or ball until the art pass.
	hideout = {
		vigil = {
			"Thank-You Wall",
			"Patch's Hacking Rig",
			"Hero Relic Display",
			"Relic Spotlight",
			"The City's Thanks",
		},
		syndicate = {
			"Loot Vault",
			"Trophy Screen",
			"Captured Crane Robot",
			"Vault Expansion",
			"Kingpin's Spotlight",
		},
		notesPerTier = 6, -- thank-you notes on the Vigil's wall per tier (fixed icons, never text)
		-- the notes' fixed icons: { colour, shape } (Ball, Block or Wedge)
		icons = {
			{ { 235, 70, 90 }, "Ball" }, -- a heart
			{ { 255, 205, 60 }, "Wedge" }, -- a star
			{ { 90, 170, 255 }, "Block" }, -- a cape
			{ { 110, 220, 140 }, "Ball" }, -- a smile
			{ { 255, 140, 60 }, "Wedge" }, -- a sun
		},
	},

	-- Citizens react to a hero by side and tier (on the device, CitizenRenderer): the Vigil get cheers, the
	-- Syndicate get flinches. Light touch: only citizens walking or standing (never fleeing) near enough.
	citizens = {
		minTier = 2, -- from this tier citizens notice you
		range = 24, -- studs
		highTier = 4, -- from this tier they notice you from further
		highRange = 40,
		every = 0.25, -- seconds between scans for heroes nearby
	},

	-- The news ticker and Patch's radio name heroes at this tier and up (their safe hero names, never text):
	-- once when they reach it and once a session when they join
	mention = { tier = 4, joinDelay = 20 },

	-- Patch's radio lines (fixed text; %s is a safe hero name). self[tier]: your own tier-up. about: a
	-- high-tier hero of `same` or the `other` side in the server (once a session each). Read by side.
	radio = {
		self = {
			hero = {
				"The first thank-you notes are up on the Safehouse wall, %s. People noticed you.",
				"Word on the street: %s is someone you can trust. I set you up a hacking rig.",
				"We found an old hero's relics in the rubble, %s. They're in the Safehouse now. You earned it.",
				"Half the city knows %s by name. Crane hates that.",
				"%s, you're the heart of this city now. Try to stay alive.",
			},
			villain = {
				"Citizens cross the street when you pass, %s. Good start. Check the Foundry vault.",
				"%s, the Foundry's got a proper trophy screen now. Fill it.",
				"We hung a captured Crane robot in the Foundry, %s. Nobody's asked us for anything since.",
				"Shopkeepers lock up when %s walks by. The vault got bigger to match.",
				"%s, the whole city lowers its voice when you pass. That's power.",
			},
		},
		about = {
			hero = {
				same = "Good news: %s is out tonight. One of the most trusted heroes in the city.",
				other = "Heads up: %s is in town. The Syndicate's most feared. Stay sharp.",
			},
			villain = {
				same = "%s is in the city tonight. The Syndicate's finest. Make them proud.",
				other = "Careful: %s is out tonight. The Vigil's golden child.",
			},
		},
	},
	-- The city remembers your picks (Lane B, 2026-11-24; the missions lane's pass 10 idea, nate: "choices don't
	-- matter"): on your own device, now and then a calm citizen near you says one line about a story choice you
	-- already made (never one you haven't reached), newest picks first, each line once a session before any
	-- repeats. A speech bubble over the citizen's head, never during the prologue or a mission. Fixed text by
	-- choice number, side and option (Config.Story.choices); Shared.PickVoices picks, Fx.PickVoices shows.
	-- DRAFT text for nate to approve.
	picks = {
		first = 25, -- seconds into a session before the first line
		every = 50, -- seconds between lines
		range = 22, -- studs: the citizen is this near you
		near = 4, -- and at least this far (not one you are standing in)
		show = 6, -- seconds the bubble stays up
		maxChars = 72,
		lines = {
			[1] = {
				hero = {
					"My bus was on that bridge. You held it up. I'll never forget that.",
					"You let the bridge go to catch that fake? Bold. Hope it was worth it.",
				},
				villain = {
					"Word is you ripped the core right out of that fake hero.",
					"You cracked an armored cash van? Somebody's spending big this week.",
				},
			},
			[2] = {
				hero = {
					"Heard you trusted the insider at the mast. Takes guts to trust someone.",
					"You tested her, and the guards came running? Messy night, I bet.",
				},
				villain = {
					"You put the truth feed on every screen, free. I watched the whole thing.",
					"You held the city's feed for ransom. My mother thought the war had started.",
				},
			},
			[3] = {
				hero = {
					"You spared your own robot twin? That's kinder than I'd have been.",
					"I saw sparks crackle round you. Is that what's left of your twin?",
				},
				villain = {
					"That drone following you. It moves like you. I don't like it.",
					"Someone out there owns a robot with your face. I couldn't sleep.",
				},
			},
			[4] = {
				hero = {
					"Crane said you grabbed that kid. I don't believe a word of it.",
					"I saw you catch the news crew live on TV. You're the real thing.",
				},
				villain = {
					"You took Crane's own medal, right in front of the whole Hall.",
					"Weren't you one of the victims at the Hall? Lucky you got away.",
				},
			},
			[5] = {
				hero = {
					"They say your mentor knows who you really are. Good to have someone.",
					"Nobody knows your real name, huh? Your secret's safe with me.",
				},
				villain = {
					"Working for the Chairman now? Keep your head down, friend.",
					"I heard you asked the Chairman for a bigger cut. People have gone missing for less.",
				},
			},
			[6] = {
				hero = {
					"I saw your real face on Live. You're just a person. That helped.",
					"You kept your mask on at Live. Smart. Everyone's guessing who you are.",
				},
				villain = {
					"You threatened Crane on every screen in town. Nobody's done that and stayed.",
					"They replay that robot's fall every hour. And you got paid for it?",
				},
			},
			[7] = {
				hero = {
					"My cousin's family came out through the tunnels with you. Thank you.",
					"You took everyone over the roofs. My aunt still can't look at a ladder.",
				},
				villain = {
					"Those freed Sparks joined the Syndicate? The city's getting crowded.",
					"You let the freed Sparks go, owing you. That's a lot of favours.",
				},
			},
			[8] = {
				hero = {
					"No more fakes from that copier plant. I can sleep at night again.",
					"You left the copier line running? I hope you know what you're doing.",
				},
				villain = {
					"The Chairman can build faces now? I'm checking everyone twice.",
					"You sold the copier core yourself? The Chairman won't like that.",
				},
			},
			[9] = {
				hero = {
					"You told your mentor about June's file. That can't have been easy.",
					"You're sitting on something big. I can see it on your face.",
				},
				villain = {
					"The Chairman's got something on Crane now. Everyone's whispering.",
					"Keeping your own copy of June's file? You always have a plan B.",
				},
			},
			[10] = {
				hero = {
					"You saved June's record. Now everyone can see what really happened.",
					"The old replay's gone dark for good. Some things are better buried.",
				},
				villain = {
					"The Syndicate's got the old Vigil Spark tech now. I bought a second lock.",
					"You wrecked the old Spark tech so nobody gets it. Fair enough.",
				},
			},
			[11] = {
				hero = {
					"You stood by your mentor through all that. That's real friendship.",
					"Taking a little time away from your mentor? We all need a break.",
				},
				villain = {
					"You know something about the Vigil's leader. I can tell. I won't ask twice.",
					"It's on every channel. You leaked that? The whole city's talking.",
				},
			},
			[12] = {
				hero = {
					"You chased Crane's drone and it was a decoy? Rotten luck.",
					"You shielded us at the rally. I was there. Thank you, really.",
				},
				villain = {
					"Crane's office got raided. Was that you? Don't answer that.",
					"You broke your friend out of the hunters' cage? Loyal. I like it.",
				},
			},
			[13] = {
				hero = {
					"My brother was one of those prisoners. He got out because of you.",
					"I saw the Sparks fly home when you smashed the cells. Beautiful.",
				},
				villain = {
					"A whole van of Crane's Spark cells, gone? That was you, wasn't it?",
					"You went back for your own people first. That's real crew loyalty.",
				},
			},
			[14] = {
				hero = {
					"Sharing your intel with the Syndicate? Strange times we live in.",
					"Keeping a few maps back, just in case? Can't say I blame you.",
				},
				villain = {
					"You kept the truce with the Vigil? Never thought I'd see that.",
					"Something tells me that truce won't last. Am I right?",
				},
			},
			[15] = {
				hero = {
					"The nurses at the hospital still talk about you. So do I.",
					"My kid's school was safe because of you. I don't have the words.",
				},
				villain = {
					"Your hideout stood through all that? Tough place.",
					"Every till in my street was empty that night. Funny coincidence.",
				},
			},
			[16] = {
				hero = {
					"You pulled those gatekeepers' cores out whole? Gentle hands, hero.",
					"You smashed the gatekeepers for good. No coming back from that.",
				},
				villain = {
					"Skylance flies for the Syndicate now? I'm staying indoors.",
					"Melted Crane's heroes down for parts? That's cold.",
				},
			},
			[17] = {
				hero = {
					"Is that your mentor's star emblem? Wear it proudly.",
					"You left his star where he stood. That was a kind thing to do.",
				},
				villain = {
					"Is that a Spark humming in your pocket? Point it somewhere else.",
					"You let the loose Spark fly home? Didn't think you had it in you.",
				},
			},
			[18] = {
				hero = {
					"They say Crane heard June's message before the end. Is that true?",
					"You finished it. I watched the Sparks pour out over the whole city.",
				},
				villain = {
					"The Crane name's still on the tower, but we all know who owns it.",
					"Your name's up on Crane Tower now. You can see it from my kitchen.",
				},
			},
		},
	},
}
