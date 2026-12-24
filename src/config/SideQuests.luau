-- SideQuests (nate's lore, build plan step 10: the side quest framework). Pure data; Shared.SideQuestPlan holds
-- the rules and SideQuestService runs them. nate's rules: side quests are real story quests, not chores, in three
-- layers: district story chains (6 to 10 quests with a mini villain finale), character quest lines and an origin
-- quest line per origin (Lab, Alien, Magic, Tech, Training); mostly standalone from the main story; each side
-- gets its own flavour (Vigil: rescues and exposing fakes; Syndicate: heists and sabotage).
--
-- A chain: id (never change), bit (its place in the save's done set, 1 to 127; never reuse or move), name,
-- layer, giver (a row in givers), unlock rules, villain (the finale's name card), reward, lines and 5 to 10
-- steps. The real chains come in step 11, one at a time; `dev` chains are offered only in Studio with
-- Config.Dev.sideQuestSample on (the Dev panel gives them anyway).
-- * unlock: level (the hero's), story (that Act 1 mission cleared), after (another chain finished), origin
--   (Config.Creator.origins index; origin lines need it), side ("hero" or "villain": a line for one side
--   only), npc (true: accepted only by talking to the giver, never from the Journal: character lines).
-- * a step: hero and villain goals (the very same table in both is one shared goal), optional `lines`
--   (guide lines as it starts: { who, text } or { who, hero, villain }) and `scene` (a Config.Cinema client
--   scene id played in the next quiet moment). A goal: kind, the kind's numbers, text (and villainText on a
--   shared goal). The last step is the finale (kind "finale"), and only the last.
-- * kinds (Shared.SideQuestPlan.KINDS): talk, fight, incident, chase, deliver, fetch, hold, escort, carry,
--   race, reach, find, photo, beacon, pocket (a mission-shaped run in a mission pocket) and finale (the mini
--   villain: a boss-lite fight on an elite robot or a famous fake, with a name card).
-- * pay: every step pays like a contract at the hero's level (pay.contract x pay.step), the finale more, and
--   the chain's end its reward: a share of contract pay (at most pay.maxShare) and one cosmetic or title.
--   Nothing sold, nothing that changes stats beyond normal Renown.
-- * lines: what the giver says on the Talk prompt (offer, resume, done), each side its own text.
-- * (lore step 11, chain 2) a step's `at`: the site (sites) its goals are built round (else the giver); a race
--   or chase goal's `course`: a rooftop course (courses) instead of rings in the air or nearby roofs; a
--   finale's `card` (its first villain's name card) and `encore` (a second villain who lands when the first
--   falls; the chain's `villain` card is the last one standing).
-- * (lore step 11, chain 4) Farmland sites on this week's outskirts tiles (sites with `farm` or `road`), and an
--   escort's `road`: the truck drives down a real farm road toward town (Shared.SideQuestSites.roadPath).
-- * (lore step 11, chain 6) Old Quarry sites on the landmark itself (sites with `quarry`: its gate, or an open
--   spot on its floor; Shared.SideQuestSites.quarry), and a finale villain's `dress` (dress: a fixed look, name
--   and title worn over an existing costumed villain's suit, so a chain needs no robot type of its own).
-- * (lore step 11, the Underwater chain) deep sites on the sea floor (sites with `deep`, picked from
--   Shared.DeepLayout): a chain at a deep site builds its goals in the open water round it (`deep` below lists
--   the kinds that work there), and a finale's dress may go over a plain sea robot (dress `robot`).
-- * (lore step 11, the character lines) chains with layer "character" and npc unlocks, at Docks and Old Town
--   buildings too (sites keep `away.site` from each other); a line for one side only (unlock.side) keeps its
--   goals on that side's key alone; a dress with `famous` goes over a famous fake (it cracks and reads FAKE);
--   a giver may be a relay box (`relay`) and have its own `none` line.
-- No free text anywhere: every string is fixed, with no format holes.
return {
	range = 12, -- talk range to a giver (the Talk prompt)
	-- (Lane B, after polish pass 44) within this of an underwater giver the open Deep's ambient sea robots
	-- (Config.Deep.ambient) leave a swimmer be (EnemyService.seaCalm): a Diver swam up while the giver talked
	deepCalm = 40,
	gap = 3, -- seconds after a step before the next one is built
	coop = 220, -- studs: a squadmate on the same chain and step this close to its site shares it
	minSteps = 5,
	maxSteps = 10,
	maxText = 60, -- tracker text cap (a phone's tracker row)
	layers = { "district", "character", "origin", "event" }, -- "event": a free event chain (2026-11-23, EL 873)
	-- where a district chain may be set (the city's districts, the outskirts rings, the quarry, the deep)
	districts = {
		"Downtown",
		"Uptown",
		"Docks",
		"OldTown",
		"Suburbs",
		"Farmland",
		"Coast",
		"OldQuarry",
		"Underwater",
		"RadioHill", -- the hand-placed hill west of the city (the origin lines, Starblood Calling)
		"Park", -- the city park between Downtown and Uptown (Config.Park; the park chains, 2026-11-27)
	},
	sides = { "hero", "villain" },
	-- The free event chains (layer "event", missions lane 2026-11-23, EL 873): a chain with `event = { path }` opens
	-- once the Hero Pass season that held that power path's free tier is over (Config.Abilities.passPaths: Gale's
	-- season 2, Riptide; Shared.PassRules.season on Config.Pass) and stays open (`lastSeason`: the last season it runs,
	-- nil for good); its giver (`event = true`) stands only while it is open. `replay`: a finished chain may be
	-- played again, and a hero who already owns the path (or finished it) plays for Credits only. `early`: open
	-- every event chain now (testing; DevService "eventchains 1/0" flips it in Studio).
	events = { early = false },
	-- benched (the 2026-12-24 overhaul, nate: "especially the kiddish part of capeline"): chains the game no longer
	-- offers, by id. Their giver does not stand, the Journal and the map leave them out, and their villains leave the
	-- Rogues File. A hero already on one may finish it, and a finished one still counts. Take a line out to bring
	-- that chain back; nothing else has to change.
	bench = {
		BlueRibbon = true,
		SweetShopWar = true,
		LostPets = true,
		GullRaids = true,
		GlowReef = true,
		LostLetters = true,
		KiteFestival = true,
		BottleMaps = true,
		CountyFair = true,
		LostReel = true,
		Sandcastle = true,
		HoneyHeist = true,
		ScienceFair = true,
		Stargazers = true,
		KelpForest = true,
		SealRescue = true,
		CornMaze = true,
		BigParade = true,
		PuppetShow = true,
		SurfContest = true,
		SheepShow = true,
		IceRink = true,
		PearlFarm = true,
		PonyRescue = true,
		Carousel = true,
		WishingFountain = true,
		SummerConcert = true,
		ChessTables = true,
	},
	-- a street race's rings stand this far over the street (missions QA 2026-11-23: every pick reaches them;
	-- Shared.SideQuestSites.raceRings)
	raceLift = 5,
	-- side quest failsafes (missions lane 2026-11-23, on Config.Story.failsafe's numbers and Shared.MissionRules'
	-- outOfReach and stalled): a step robot, finale villain or chase runner out of reach of a party without Flight
	-- (under the sea everyone swims: height never counts) for failsafe.after s comes back down beside the nearest
	-- member (a runner on a street run from there); a step with no progress for failsafe.stall s offers SKIP AHEAD
	-- (the quest tracker's button, one toast), never on these kinds, and its clock waits while a member is in a
	-- scene (a pocket run has its own: MissionService). A finale moved past pays at the step rate with no chain
	-- share (its cosmetic and an event's path still come: the chain is done).
	failsafe = { noSkip = { choice = true, scene = true } },
	pocketNum = 160, -- MissionState num for a side quest pocket run (after the Showdown's 150)
	none = "Nothing for you right now. Come back later.", -- a giver with nothing to offer this hero yet
	pocketMinutes = { 4, 15 },
	finale = {
		reach = 150, -- studs from the finale that show the name card
		-- the boss-lite's health multiplier (a mission boss is 8). 2026-11-26 (Lane B, after the missions lane's pass 23):
		-- up to 70, so every finale lasts about 25 s for a typical hero alone at its chain's level; the light
		-- Interceptor (140 HP) needs about 50 to 68 for that, the Captain and Grappler 10 to 21
		hpMult = { 2, 70 },
		enemies = {
			"NullSentinel",
			"Captain",
			"Grappler",
			"Interceptor",
			"Radiant",
			"Bulwark",
			"Skylance",
			"HeadmasterHalo",
			-- The Gala Heist's costumed villains in their powered suits (lore step 11, chain 2)
			"Redline",
			"MasqueARade",
			"WindupGiant", -- the Toymaker's giant clockwork soldier (Wind-Up Lane)
			-- The Harvest King's chain (lore step 11, chain 4): his crop beast, then the King in his thresher suit
			"Bramblebeast",
			"HarvestKing",
			"CaptainBrine", -- the Coast chain's pirate captain in his powered diving rig (The Salt Dogs)
			-- the Underwater chain (The Sunken City): the sea's heavy seabed brute, in the Tidewright's dress
			"Anchor",
		},
	},
	-- Goals at a deep site (lore step 11, the Underwater chain): built in the open water round it
	-- (Shared.SideQuestSites.deepSpot and deepPath), never on the streets. `kinds`: the step kinds that work
	-- under the sea (no trucks, roofs, beacons, incidents or Sneak Bot photos); `arena`: studs every goal keeps
	-- from the Leviathan Engine's arena; `lift`: a swim's rings and legs sit this share of the way up from the
	-- seabed to the surface.
	deep = {
		kinds = {
			"talk",
			"fight",
			"fetch",
			"hold",
			"carry",
			"race",
			"reach",
			"deliver",
			"find",
			"chase",
			"pocket",
			"finale",
		},
		areas = { "shelf" }, -- where a deep site may be (the Coral Shelf: its zone floor is the chain's)
		arena = 60,
		lift = 0.5,
	},
	pay = {
		contract = "DroneSweep", -- the yard stick: this contract's pay at the hero's level
		step = 0.6, -- a step pays this share of it
		finale = 1.5, -- the finale
		maxShare = 4, -- a chain's end reward may be at most this share (reward.share)
	},
	-- The 8 side quest arcs before step 10 (retired by nate, 2026-11-17): only their count and what a finished
	-- one gave stay, by number, so old saves lose nothing (Shared.SideQuestPlan.settle): a finished arc keeps
	-- its unlocks and counts toward the chain pieces; an arc in progress pays stepCredits a finished step.
	retired = {
		arcs = 8,
		stepCredits = 200,
		rewards = {
			[1] = { style = "GoldSash" },
			[2] = { emote = "Salute" },
			[3] = { prop = "CafeSign" },
			[5] = { style = "DockCoat" },
			[8] = { frame = "PhotoFrame" },
		},
	},

	-- Where chains happen inside the city's existing buildings (lore step 11): Shared.SideQuestSites picks the
	-- building from the seeded layout (the Downtown building nearest `near`, metres from the Beacon Tower's
	-- plaza, that keeps every `away` distance and the height range) and its door (the face that opens on a
	-- street, nearest the plaza). A giver with anchor "site" stands at that door; the map marks it by `name`.
	sites = {
		-- nate's decision (2026-11-17): the Hero Academy is an existing Downtown building, not an open square
		-- (those are The Gala Heist's): west of the plaza, clear of the ceremony, the 6-roof chase row and the
		-- Safehouse stairwell. Inside it is the "academy" pocket (Shared.PocketLayout).
		Academy = {
			name = "HALO ACADEMY",
			district = "Downtown",
			near = { -254, -26 },
			height = { 80, 200 }, -- a big school block, not a tower (no skyscraper crown either)
			away = { plaza = 220, row = 150, door = 180, open = 80 },
		},
		-- The Gala Heist (chain 2, nate's decisions 2026-11-17): both of Downtown's open squares, kept empty for
		-- this chain, hold its set pieces (Shared.SideQuestSets, built by SideQuestService): the City Museum's
		-- gala marquee with the opera's open-air stage in the north row's square, and Redline's racers' meet in
		-- the west column's. `square`: a Config.City.downtown.open id; `spot`: where the giver stands and the
		-- steps start, studs from the square's middle.
		Gala = {
			name = "THE MUSEUM GALA",
			district = "Downtown",
			square = "OpenNorth",
			set = "gala",
			spot = { 0, 34 },
		},
		MeetUp = {
			name = "THE RACERS' MEET",
			district = "Downtown",
			square = "OpenWest",
			set = "meet",
			spot = { 0, 10 },
		},
		-- nate: the bank job happens in Uptown (Crane Tower's district): an existing Uptown building near its
		-- landmark tower (`near` from the tower, at least away.landmark from it), so the escape runs over
		-- Uptown's roofs. A sign by its door like the academy's.
		Bank = {
			name = "BRIGHTHARBOR BANK",
			district = "Uptown",
			near = { 150, 0 },
			height = { 60, 170 },
			away = { landmark = 90 },
		},
		-- The Suburbs chain (Wind-Up Lane): Tick-Tock Toys, the Toymaker's shop, is an existing outskirts shop lot
		-- (a Suburbs tile's "shop", with its clapboard front, mailboxes and power poles around it). The outskirts
		-- are seeded weekly, so the pick is a rule (Shared.SideQuestSites.outskirts): of the shop lots on Suburbs
		-- tiles in `rings` (tiles out from the hub edge), the one nearest `near` (map studs, x and z) that keeps
		-- `away` studs from every safehouse pad, beacon, landmark, city district and other chain site. Same seed,
		-- same shop. Inside it is the "toyshop" pocket (Shared.PocketLayout).
		ToyShop = {
			name = "TICK-TOCK TOYS",
			district = "Suburbs",
			lot = "shop",
			near = { 1150, 450 }, -- east of the hub, between Eastfield and the Southmoor road
			rings = { 2, 5 },
			height = { 10, 20 }, -- a one-storey shop front
			away = { pad = 150, beacon = 150, landmark = 300, district = 200, site = 400 },
		},
		-- The Harvest King (chain 4, Farmland; nate's lore, build plan step 11): sites on the Farmland outskirts
		-- tiles, picked by rule from this week's seeded tiles (Shared.SideQuestSites.farm). `farm` names the lot:
		-- "barn" (a red clapboard barn; the way in is its front door), "silo" (a pair of grain silos) or "field"
		-- (a crop field); `road` (true) a spot on a farm road. Every pick is on a Farmland tile, `away` studs
		-- from each safehouse, beacon and landmark (the Crater's PvP square with it) and from the sites in
		-- `apart`: the one nearest `near` (studs from the map's middle, the hub's centre) within `reach`, or,
		-- with `from`, the one nearest that site inside `range`. `sign` false: no sign (the map marks it anyway).
		Homestead = {
			name = "FURROW FARM",
			district = "Farmland",
			farm = "barn",
			near = { 1700, 300 }, -- east of the hub, in the middle of the Farmland rings
			reach = 700,
			away = { safehouse = 160, beacon = 160, landmark = 450, site = 0 },
		},
		Fields = {
			name = "THE CORN FIELDS",
			district = "Farmland",
			farm = "field",
			from = "Homestead",
			range = { 90, 360 },
			sign = false,
			away = { safehouse = 120, beacon = 120, landmark = 450, site = 0 },
		},
		FarmRoad = {
			name = "THE FARM ROAD",
			district = "Farmland",
			road = true,
			from = "Homestead",
			range = { 0, 320 },
			sign = false,
			away = { safehouse = 120, beacon = 120, landmark = 450, site = 0 },
		},
		Silos = {
			name = "FURROW SILOS",
			district = "Farmland",
			farm = "silo",
			from = "Homestead",
			range = { 60, 450 },
			away = { safehouse = 120, beacon = 120, landmark = 450, site = 0 },
		},
		-- the Harvest King's own farm, further out toward the coast (never the giver's farm)
		KingsAcre = {
			name = "THE KING'S ACRE",
			district = "Farmland",
			farm = "barn",
			near = { 2000, 800 },
			reach = 700,
			apart = { "Homestead" },
			away = { safehouse = 160, beacon = 160, landmark = 450, site = 400 },
		},
		-- The Coast chain (The Salt Dogs): Gull Point Pier, the old ferry pier Captain Brine's crew raids, is an
		-- existing coast tile's pier (Shared.WorldGen.COAST: a "pier" tile on the map's edge ring runs its deck
		-- out over the sea, with the harbour hut at its end). The coast is seeded weekly too, so the pick is a rule
		-- (Shared.SideQuestSites.outskirts with `shore`): of the coast tiles with that feature in `rings`, the one
		-- nearest `near` (map studs) that keeps `away` studs from every safehouse pad, beacon, landmark, city
		-- district and other chain site. The giver stands on the sand at the pier's foot. The west shore: far from
		-- the Docks (the Syndicate's Foundry and the Spark crystal raid) and the south sea (the Coral Shelf, the
		-- Trench). Inside Brine's sea cave is the "seacave" pocket (Shared.PocketLayout).
		GullPier = {
			name = "GULL POINT PIER",
			district = "Coast",
			shore = "pier",
			near = { -2350, 450 }, -- the west shore, south of Radio Hill
			rings = { 16, 16 }, -- piers stand on the edge ring only (their deck runs out over the sea)
			away = { pad = 150, beacon = 150, landmark = 300, district = 200, site = 400 },
		},
		-- The Underwater chain (The Sunken City): three spots on the Coral Shelf's sea floor, picked by rule from
		-- Shared.DeepLayout (Shared.SideQuestSites.deep; the underwater world is fixed, so they never move): on a
		-- `grid` within `reach` of `near` (map studs), the seabed spot nearest it in the `deep` area with water
		-- `depth` studs deep, `away`.edge from the area's sides and clear of every sunken cache, Sunken Line
		-- rescue, the Leviathan Engine's arena (past its edge), every reef, kelp stand and wreck, and the other deep
		-- sites. West of the Trench, away from the Leviathan Engine; the shelf's zone floor (12) is the chain's.
		-- Doc Pearl's reef station in the shallows off the south beach, where the giver stands
		ReefStation = {
			name = "REEF STATION",
			district = "Underwater",
			deep = "shelf",
			near = { -760, 2470 },
			reach = 400,
			grid = 8,
			depth = { 8, 14 }, -- the shallows: the first band off the beach
			away = { cache = 90, rescue = 90, arena = 200, reef = 14, edge = 30, site = 0 },
		},
		-- the drowned gate where the shelf drops away, Velmara's way in (the "velmara" pocket)
		DrownedGate = {
			name = "THE DROWNED GATE",
			district = "Underwater",
			deep = "shelf",
			near = { -620, 2930 },
			reach = 400,
			grid = 8,
			depth = { 36, 46 }, -- the shelf's deepest band, over the city
			away = { cache = 90, rescue = 90, arena = 200, reef = 14, edge = 30, site = 300 },
		},
		-- the tide engine's spire east along the drop, where the Tidewright rises for the finale
		TideSpire = {
			name = "THE TIDE SPIRE",
			district = "Underwater",
			deep = "shelf",
			near = { -1080, 2850 },
			reach = 400,
			grid = 8,
			depth = { 28, 46 },
			away = { cache = 90, rescue = 90, arena = 200, reef = 14, edge = 30, site = 300 },
		},
		-- The Pit (chain 6, the Old Quarry; nate's lore, build plan step 11): spots on the Old Quarry landmark
		-- itself, read from its own boxes (Shared.SideQuestSites.quarry; the landmark is hand-placed, so the spots
		-- never move with the weekly seed). `quarry` "gate": the gap in its north wall, the way in from town;
		-- "floor": of the open floor points `clear` studs from every wall, terrace and boulder, the one nearest
		-- `spot` (studs from the quarry's middle, x east and z south). The fight club itself is underground: the
		-- "pit" pocket (Shared.PocketLayout), reached by the old mine lift.
		QuarryGate = {
			name = "THE OLD QUARRY",
			district = "OldQuarry",
			quarry = "gate",
		},
		MineLift = {
			name = "THE MINE LIFT",
			district = "OldQuarry",
			quarry = "floor",
			spot = { -60, -110 }, -- the floor's north-west corner, inside the gate, clear of the boulders
			clear = 10,
		},
		QuarryRing = {
			name = "THE QUARRY FLOOR",
			district = "OldQuarry",
			quarry = "floor",
			spot = { 0, 75 }, -- south of the boulders, in front of the terraces (the crowd's seats)
			clear = 14,
			sign = false,
		},
		-- The character lines (nate's lore, build plan step 11: one chain per character, "about 5 quests each"):
		-- existing city buildings picked by the same rules as the academy's and the bank's, each `away.site` studs
		-- from every other chain's building or square (Shared.SideQuestSites). A Docks or Old Town building: of
		-- that district's buildings in the height range, the one nearest `near` (studs from the district's middle,
		-- x east and z south) at least away.pad from every safehouse pad and away.door from both HQ doors (the
		-- Safehouse's and the Foundry's), with a street door (the face whose ground is open, nearest the middle).
		-- The Last Partner (Lodestar's line): the Night Owl, the all-night diner where Lodestar and his partner met
		-- after every patrol, a low Downtown block south-east of the plaza
		NightOwl = {
			name = "THE NIGHT OWL DINER",
			district = "Downtown",
			near = { 150, 260 },
			height = { 24, 80 }, -- a low block with the diner on its ground floor
			away = { plaza = 200, row = 150, door = 180, open = 80, site = 250 },
		},
		-- Vesper's penthouse: a tall Uptown tower, the famous stranger's home
		Penthouse = {
			name = "VESPER'S PENTHOUSE",
			district = "Uptown",
			near = { -140, -200 },
			height = { 100, 520 },
			away = { landmark = 120, site = 250 },
		},
		-- Finding Lark (Patch's line): the Old Town flat over a shop where Patch and his sister Lark grew up
		LarkFlat = {
			name = "LARK'S OLD FLAT",
			district = "OldTown",
			near = { -150, 150 },
			height = { 18, 44 },
			away = { pad = 60, door = 120, site = 200 },
		},
		-- the Spark Pound: Catchpole's Docks warehouse (inside it, the "pound" pocket: Shared.PocketLayout)
		Pound = {
			name = "THE SPARK POUND",
			district = "Docks",
			near = { 200, 100 },
			height = { 20, 40 },
			away = { pad = 60, door = 120, site = 200 },
		},
		-- Hostile Takeover (the Syndicate boss's line, villains only): Duchess Vanta's club in Old Town, and the
		-- Torch Crew's garage across the district
		OpalRoom = {
			name = "THE OPAL ROOM",
			district = "OldTown",
			near = { 150, -150 },
			height = { 24, 44 },
			away = { pad = 60, door = 120, site = 200 },
		},
		TorchGarage = {
			name = "THE TORCH CREW GARAGE",
			district = "OldTown",
			near = { -150, -200 },
			height = { 18, 44 },
			away = { pad = 60, door = 120, site = 200 },
		},
		-- The Scoop (the reporter's line): BHN 24's studio tower, Downtown, its uplink on the roof
		Studio = {
			name = "BHN 24 STUDIOS",
			district = "Downtown",
			near = { 270, -300 },
			height = { 90, 200 },
			away = { plaza = 200, row = 150, door = 180, open = 80, site = 250 },
		},
		-- The origin lines (nate's lore, build plan step 11): one home site a line, picked by the same rules. The
		-- city ones keep `away.site` studs from every other chain's city site; their ids sort after the
		-- character lines' (a site keeps clear of those earlier by id), so no earlier chain's pick moves.
		-- The Ashgrove Test (Lab): an existing Downtown building south-east of the plaza (`near` from it), off
		-- the museum and opera runners' roofs. Inside it is the "ashlab" pocket (Shared.PocketLayout).
		Underlab = {
			name = "ASHGROVE LABS",
			district = "Downtown",
			near = { 300, 260 },
			height = { 50, 160 }, -- a research block, not a tower
			away = { plaza = 220, row = 150, door = 180, open = 80, site = 250 },
		},
		-- Starblood Calling (Alien): the first terrace of Radio Hill on its town side, under the old radio mast on
		-- the hand-placed landmark west of the city (`hill` "terrace": Shared.SideQuestSites.hill reads it from
		-- the landmark's boxes, so it never moves with the weekly seed). The beacon on top is the step 2 climb.
		RadioMast = {
			name = "RADIO HILL",
			district = "RadioHill",
			hill = "terrace",
		},
		-- The Last Owner (Magic): Auntie Moth's curio shop, an existing Old Town building east of Clock Square
		-- (`near` from the district's middle), its door on an open street
		VintageCurios = {
			name = "MOTH & MOON CURIOS",
			district = "OldTown",
			near = { 220, 160 },
			height = { 18, 44 },
			away = { pad = 60, door = 120, site = 300 },
		},
		-- The Taken Master (Training): an outskirts shop lot west of the hub, the Willow Street Dojo (the same rule
		-- as Tick-Tock Toys; sorted after it, so the toy shop's pick never moves)
		WillowDojo = {
			name = "WILLOW STREET DOJO",
			district = "Suburbs",
			lot = "shop",
			near = { -1150, 600 },
			rings = { 2, 5 },
			height = { 10, 20 },
			away = { pad = 150, beacon = 150, landmark = 300, district = 200, site = 400 },
		},
		-- Suit Recall (Tech): Tinker Tess's garage, an outskirts house lot south of the hub
		Workshop = {
			name = "TINKER'S GARAGE",
			district = "Suburbs",
			lot = "house",
			near = { 700, 1250 },
			rings = { 2, 5 },
			height = { 6, 30 },
			away = { pad = 150, beacon = 150, landmark = 300, district = 200, site = 400 },
		},
		-- 2026-11-22 (Lane B, nate: "heroes and villains have different side quests", "make sure side quests are
		-- interesting"): the one-side chains' homes. Night Shift (Vigil only): St. Brigid's, Uptown's hospital, a
		-- tall block; The Double Cross (Syndicate only): Tilly's all-night garage in the Docks.
		Hospital = {
			name = "ST. BRIGID'S HOSPITAL",
			district = "Uptown",
			near = { 60, 220 },
			height = { 60, 200 },
			away = { landmark = 120, site = 250 },
		},
		TillyGarage = {
			name = "TWO-TONE MOTORS",
			district = "Docks",
			near = { -242, -57 }, -- the north-west warehouse (the Docks: see the note on ZoneTugBerth)
			height = { 14, 50 },
			away = { pad = 60, door = 80, site = 100 },
		},
		-- 2026-11-22, round 2: Fan Mail (Vigil only): Panel & Page Comics, an Old Town shop where Penny runs your fan
		-- club; The Ghost Ferry (Vigil only): the Docks' old harbour light; Showstopper (Syndicate only): the
		-- Rumour Mill, Roxy Rumour's gossip show studio, a low Downtown block. Their ids sort before the
		-- origin lines' sites, so removing those never moves them; each is placed so no older pick moves.
		ComicShop = {
			name = "PANEL & PAGE COMICS",
			district = "OldTown",
			near = { -30, -20 },
			height = { 18, 44 },
			away = { pad = 60, door = 120, site = 300 },
		},
		HarbourLight = {
			name = "THE OLD HARBOUR LIGHT",
			district = "Docks",
			near = { -250, -120 },
			height = { 20, 60 },
			away = { pad = 60, door = 120, site = 200 },
		},
		-- 2026-11-23 (Lane B, Everything Left 54: Old Town's own district chain): the Old Market Hall, a low Old
		-- Town block off the cobbled squares where Lamplighter Ines keeps her ladder and her oil.
		OldMarket = {
			name = "THE OLD MARKET HALL",
			district = "OldTown",
			near = { -200, 220 }, -- the north-west corner, clear of Panel & Page and Moth & Moon (no older pick moves)
			height = { 16, 60 },
			away = { pad = 60, door = 120, site = 250 },
		},
		-- 2026-11-23 (Lane B, Everything Left 54: the Docks' own district chain): the Pier Nine co-op's yard office,
		-- a low dockside block where crane operator Marisol and the night shift clock in. Its id sorts after every
		-- older site (the origin lines' too), so no older pick moves.
		YardOffice = {
			name = "THE PIER NINE CO-OP",
			district = "Docks",
			near = { -130, -178 }, -- the middle south warehouse
			height = { 14, 60 },
			away = { pad = 60, door = 120, site = 100 },
		},
		-- 2026-11-23 (Lane B, Everything Left 54: Uptown's own district chain): the Zenith Tower's lobby, a tall
		-- Uptown glass tower where night guard Des keeps the desk. Its id sorts after every older site, so no
		-- older pick moves.
		ZenithTower = {
			name = "THE ZENITH TOWER",
			district = "Uptown",
			near = { 120, -150 }, -- the south-east, clear of the bank, Vesper's penthouse and St. Brigid's
			height = { 60, 220 },
			away = { landmark = 120, site = 250 },
		},
		-- 2026-11-23 (Lane B, Everything Left 54: a second Suburbs chain): Maple Close, a neat outskirts house lot
		-- (the same rule as Tinker's Garage). Its id sorts after every older site, so no older pick moves.
		ZoneMaple = {
			name = "MAPLE CLOSE",
			district = "Suburbs",
			lot = "house",
			near = { -700, -1250 }, -- north-west of the hub, far from the toy shop, the dojo and the garage
			rings = { 2, 5 },
			height = { 6, 30 },
			away = { pad = 150, beacon = 150, landmark = 300, district = 200, site = 400 },
		},
		-- 2026-11-23 (Lane B, Everything Left 54: a second Coast chain): Sandpiper Pier, a lifeguard pier on the east
		-- shore (the same rule as Gull Point Pier). Its id sorts after every older site, so no older pick moves.
		ZoneSandpiper = {
			name = "SANDPIPER PIER",
			district = "Coast",
			shore = "pier",
			near = { 2350, -450 }, -- the east shore, far from Gull Point
			rings = { 16, 16 },
			away = { pad = 150, beacon = 150, landmark = 300, district = 200, site = 400 },
		},
		-- 2026-11-23 (Lane B, Everything Left 54: a second Farmland chain): the Old Grange, a barn lot on the west
		-- Farmland rings where Granny Odessa keeps the seed library. Its id sorts after every older site.
		ZoneGrange = {
			name = "THE OLD GRANGE",
			district = "Farmland",
			farm = "barn",
			near = { -1700, -300 }, -- west of the hub, far from Furrow Farm and the King's Acre
			reach = 700,
			apart = { "Homestead", "KingsAcre" },
			away = { safehouse = 160, beacon = 160, landmark = 450, site = 400 },
		},
		-- 2026-11-23 (Lane B, Everything Left 54: Downtown's third district chain): Fulton Street station, a low
		-- Downtown block over the old subway where Rico busks. Its id sorts after every older site.
		ZoneStation = {
			name = "FULTON STREET STATION",
			district = "Downtown",
			near = { 0, 200 }, -- north of the Beacon Tower, the same block in the old and grown Downtown
			height = { 14, 140 },
			away = { plaza = 200, row = 150, door = 180, open = 80, site = 150 },
		},
		-- 2026-11-23 (Lane B, Everything Left 54: the Old Quarry's second district chain): the old blasting shed on
		-- the quarry floor's north-east side, where retired blaster Hollis keeps his charts and his kettle. A quarry
		-- spot is read from the hand-placed landmark, so it never moves with the weekly seed.
		ZoneBlastShed = {
			name = "THE BLASTING SHED",
			district = "OldQuarry",
			quarry = "floor",
			spot = { 60, -60 }, -- the north-east floor, clear of the mine lift and the ring
			clear = 10,
		},
		-- 2026-11-23 (Lane B, Everything Left 54: the Underwater district's second chain): Juno's salvage buoy over
		-- the shelf's middle band, between the Reef Station and the drop, where the newest wrecks lie.
		ZoneWreckBuoy = {
			name = "JUNO'S SALVAGE BUOY",
			district = "Underwater",
			deep = "shelf",
			near = { -900, 2650 },
			reach = 400,
			grid = 8,
			depth = { 14, 30 },
			away = { cache = 90, rescue = 90, arena = 200, reef = 14, edge = 30, site = 200 },
		},
		-- 2026-11-23 (Lane B, Everything Left 54: Uptown's second district chain): the Brightharbor Exchange, a
		-- tall Uptown block with the stock ticker over its doors, where runner Priya works the trading floor. Its
		-- id sorts after every older site, so no older pick moves.
		ZoneExchange = {
			name = "BRIGHTHARBOR EXCHANGE",
			district = "Uptown",
			near = { 150, 100 }, -- the one older Uptown block 250 clear of the other Uptown sites
			height = { 40, 220 },
			away = { landmark = 120, site = 250 },
		},
		-- 2026-11-23 (Lane B, Everything Left 54: the Docks' second district chain): Captain Ludo's tug berth, a
		-- warehouse where his old tugboat ties up. The Docks have six warehouses in two rows (112 apart across, 120
		-- between rows) and the Foundry's door by the two north-west ones, so each Docks site has its own: the old
		-- light and the Spark Pound as before, Two-Tone Motors (door 80) north-west, Pier Nine middle south, this
		-- berth middle north (door 110), and the Rusty Hook hangout keeps the south-east (Config.Hangouts, site 110).
		ZoneTugBerth = {
			name = "LUDO'S TUG BERTH",
			district = "Docks",
			near = { -130, -57 }, -- the middle north warehouse
			height = { 14, 60 },
			away = { pad = 60, door = 110, site = 100 },
		},
		-- 2026-11-23 (Lane B, Everything Left 54: Old Town's second district chain): Fenn's Bakery, his gran's old
		-- shop on a low Old Town block. Its id sorts after every older site, so no older pick moves.
		ZoneBakery = {
			name = "FENN'S BAKERY",
			district = "OldTown",
			near = { -50, -250 }, -- the south side; Old Town is full at 200 apart, so 120 (its own building still)
			height = { 16, 60 },
			away = { pad = 60, door = 120, site = 120 },
		},
		-- 2026-11-23 (Lane B, Everything Left 54: Radio Hill's second district chain): Hilltop 99 FM, Kofi's
		-- community station in the old weather hut on Radio Hill's far side, the side facing away from town (`hill`
		-- "back": the first terrace like the Radio Mast's spot, but on the hill's other face, so the two never meet)
		ZoneHillHut = {
			name = "HILLTOP 99 FM",
			district = "RadioHill",
			hill = "back",
		},
		-- 2026-11-23 (Lane B, Everything Left 54: a third Suburbs chain): Pawprint Vets, Dr. Bea's clinic, an
		-- outskirts shop lot north-east of the hub (the same rule as Tick-Tock Toys). Its id sorts after every older
		-- site, so no older pick moves.
		ZonePetVet = {
			name = "PAWPRINT VETS",
			district = "Suburbs",
			lot = "shop",
			near = { 1100, -1000 }, -- north-east of the hub, far from the toy shop, the dojo, the garage and Maple Close
			rings = { 2, 5 },
			height = { 10, 20 },
			away = { pad = 150, beacon = 150, landmark = 300, district = 200, site = 400 },
		},
		-- 2026-11-23 (Lane B, Everything Left 54: a third Coast chain): Gannet Pier, Mags' fish stall, a pier on the
		-- north shore (the same rule as Gull Point Pier). Its id sorts after every older site, so no older pick moves.
		ZoneGannet = {
			name = "GANNET PIER",
			district = "Coast",
			shore = "pier",
			near = { -450, -2350 }, -- the north shore, far from Gull Point and Sandpiper
			rings = { 16, 16 },
			away = { pad = 150, beacon = 150, landmark = 300, district = 200, site = 400 },
		},
		-- 2026-11-23 (Lane B, Everything Left 54: a third Farmland chain): Thistledown Farm, Farmer Clem's barn on the
		-- south Farmland rings (the same rule as the Old Grange). Its id sorts after every older site.
		ZoneThistle = {
			name = "THISTLEDOWN FARM",
			district = "Farmland",
			farm = "barn",
			near = { 300, 1800 }, -- south of the hub, far from Furrow Farm, the King's Acre and the Old Grange
			reach = 900,
			apart = { "Homestead", "KingsAcre", "ZoneGrange" },
			away = { safehouse = 160, beacon = 160, landmark = 450, site = 400 },
		},
		-- 2026-11-23 (Lane B, Everything Left 54: a third Old Quarry chain): the dig camp on the quarry floor's west
		-- side, where Rory's museum crew dug out a T-rex (a floor spot, read from the hand-placed landmark).
		ZoneDigCamp = {
			name = "THE DIG CAMP",
			district = "OldQuarry",
			quarry = "floor",
			spot = { -70, 20 }, -- the west floor, clear of the mine lift, the ring and the blasting shed
			clear = 10,
		},
		-- 2026-11-23 (Lane B, Everything Left 54: a third Underwater chain): the Glow Reef, Coralie's patch of glowing
		-- coral on the Coral Shelf west of Juno's buoy (the same rule as the Reef Station: a seabed spot picked from
		-- Shared.DeepLayout, so it never moves).
		ZoneGlowReef = {
			name = "THE GLOW REEF",
			district = "Underwater",
			deep = "shelf",
			near = { -1250, 2600 },
			reach = 400,
			grid = 8,
			depth = { 14, 30 },
			away = { cache = 90, rescue = 90, arena = 200, reef = 14, edge = 30, site = 200 },
		},
		-- 2026-11-23 (Lane B, Everything Left 54: Uptown's third district chain): the Halloway Gallery, an Uptown
		-- block on the west side where Odile guides the tours. Its id sorts after every older site, so no older
		-- pick moves; the west blocks are the ones still 250 clear of the bank, the penthouse, St. Brigid's, the
		-- Zenith Tower and the Exchange.
		ZoneGallery = {
			name = "THE HALLOWAY GALLERY",
			district = "Uptown",
			near = { -330, 100 },
			height = { 40, 220 },
			away = { landmark = 120, site = 250 },
		},
		-- 2026-11-24 (Lane B, Everything Left 54: Old Town's third district chain): the old post office, where
		-- Hattie sorts Old Town's letters. Old Town is full at 200 apart, so 120 like Fenn's Bakery (its own
		-- building still). Its id sorts after every older site, so no older pick moves.
		ZonePostOffice = {
			name = "THE OLD POST OFFICE",
			district = "OldTown",
			near = { 200, -250 },
			height = { 16, 60 },
			away = { pad = 60, door = 120, site = 120 },
		},
		-- 2026-11-24 (Lane B, Everything Left 54: Downtown's fourth district chain): Engine 9, the Downtown
		-- firehouse where Dex works, a tall block south of the Beacon Tower (the same block in the old and grown
		-- Downtown). Its id sorts after every older site, so no older pick moves.
		ZoneFirehouse = {
			name = "ENGINE 9 FIREHOUSE",
			district = "Downtown",
			near = { 26, -253 },
			height = { 14, 140 },
			away = { plaza = 200, row = 150, door = 180, open = 80, site = 200 },
		},
		-- 2026-11-24 (Lane B, Everything Left 54: Radio Hill's third district chain): the kite field on Radio
		-- Hill's first terrace, on the side between the town-facing terrace and Hilltop 99 FM (`hill` "side"),
		-- where Suki runs the kite club.
		ZoneKiteField = {
			name = "THE KITE FIELD",
			district = "RadioHill",
			hill = "side",
		},
		-- 2026-11-24 (Lane B, Everything Left 54: a fourth Coast chain): Turtle Cove Pier, on the south shore where
		-- Ranger Tali watches the sea turtles' nesting beach. Far from Gull Point, Sandpiper and Gannet.
		ZoneTurtleCove = {
			name = "TURTLE COVE PIER",
			district = "Coast",
			shore = "pier",
			near = { 450, 2350 }, -- the south shore, far from the other three piers
			rings = { 16, 16 },
			away = { pad = 150, beacon = 150, landmark = 300, district = 200, site = 400 },
		},
		-- 2026-11-24 (Lane B, Everything Left 54: a fourth Farmland chain): the county fairground, a crop field on
		-- the north Farmland rings where Hank runs the rides each autumn (the same rule as Thistledown Farm). Its id
		-- sorts after every older site.
		ZoneFairground = {
			name = "THE COUNTY FAIR",
			district = "Farmland",
			farm = "field",
			set = "fair", -- its field set (Shared.SideQuestSets, 2026-11-27)
			near = { -300, -1800 }, -- north of the hub, far from the other Farmland chains' farms
			reach = 900,
			apart = { "Homestead", "KingsAcre", "ZoneGrange", "ZoneThistle" },
			away = { safehouse = 160, beacon = 160, landmark = 450, site = 400 },
		},
		-- 2026-11-24 (Lane B, Everything Left 54: a fourth Suburbs chain): the old house on Hollow Lane, an outskirts
		-- house lot north-west of the hub where Wes's family just moved in (the same rule as Maple Close). Its id
		-- sorts after every older site.
		ZoneHollowHouse = {
			name = "THE HOUSE ON HOLLOW LANE",
			district = "Suburbs",
			lot = "house",
			near = { -1200, -900 }, -- north-west of the hub, clear of the dojo, Maple Close and the Old Orchard point
			rings = { 2, 5 },
			height = { 6, 30 },
			away = { pad = 150, beacon = 150, landmark = 300, district = 200, site = 400 },
		},
		-- 2026-11-24 (Lane B, Everything Left 54: a fourth Old Quarry chain): Ozzie's rock-hound camp on the quarry
		-- floor's south-east side, under the wall where the glowing crystal vein showed after a rockfall (a floor
		-- spot, read from the hand-placed landmark, so it never moves).
		ZoneCrystalVein = {
			name = "THE CRYSTAL VEIN",
			district = "OldQuarry",
			quarry = "floor",
			spot = { 70, 40 }, -- the south-east floor, clear of the ring, the mine lift, the shed and the dig camp
			clear = 10,
		},
		-- 2026-11-24 (Lane B, Everything Left 54: a fourth Underwater chain): Doc Ana's listening post, a sonar
		-- bell on the Coral Shelf where she follows the bay's whale family (the same rule as the Reef Station: a
		-- seabed spot picked from Shared.DeepLayout, so it never moves).
		ZoneWhaleBell = {
			name = "THE LISTENING BELL",
			district = "Underwater",
			deep = "shelf",
			near = { -1300, 2400 },
			reach = 400,
			grid = 8,
			depth = { 14, 30 },
			away = { cache = 90, rescue = 90, arena = 200, reef = 14, edge = 30, site = 200 },
		},
		-- 2026-11-24 (Lane B, Everything Left 54: Old Town's fourth district chain): the Starlight Cinema,
		-- Old Town's last old cinema, where Benji runs the projector. Old Town is full at 200 apart, so 120 like
		-- the post office (its own building still). Its id sorts after every older site, so no older pick moves.
		ZoneStarlight = {
			name = "THE STARLIGHT CINEMA",
			district = "OldTown",
			near = { -280, -60 }, -- the west side, 250 clear of Vintage Curios
			height = { 16, 60 },
			away = { pad = 60, door = 120, site = 120 },
		},
		-- 2026-11-24 (Lane B, Everything Left 54: a fifth Coast chain): Castle Beach Pier, on the north-west shore
		-- where Kai sculpts for the summer sandcastle contest. Far from the other four piers.
		ZoneCastleBeach = {
			name = "CASTLE BEACH PIER",
			district = "Coast",
			shore = "pier",
			near = { -2350, -1500 }, -- the north-west shore, far from the other four piers
			rings = { 16, 16 },
			away = { pad = 150, beacon = 150, landmark = 300, district = 200, site = 400 },
		},
		-- 2026-11-25 (Lane B, Everything Left 54: a fifth Farmland chain): Clover Hill Apiary, Abe's bee farm on the
		-- east Farmland rings, a barn among the clover where his hives stand (the same rule as Thistledown Farm). Its
		-- id sorts after every older site.
		ZoneApiary = {
			name = "CLOVER HILL APIARY",
			district = "Farmland",
			farm = "barn",
			near = { 1800, -600 }, -- east of the hub, far from the other Farmland chains' farms
			reach = 900,
			apart = { "Homestead", "KingsAcre", "ZoneGrange", "ZoneThistle", "ZoneFairground" },
			away = { safehouse = 160, beacon = 160, landmark = 450, site = 400 },
		},
		-- 2026-11-26 (Lane B, Everything Left 54: a fifth Suburbs chain): the Maker Club, a garage workshop on an
		-- outskirts shop lot east of the hub where Theo's science club builds for the county science fair (the same
		-- rule as Tick-Tock Toys). Its id sorts after every older site.
		ZoneMakerClub = {
			name = "THE MAKER CLUB",
			district = "Suburbs",
			lot = "shop",
			near = { 1300, 300 }, -- east of the hub, clear of the garage, the dojo and every control point
			rings = { 2, 5 },
			height = { 10, 20 },
			away = { pad = 150, beacon = 150, landmark = 300, district = 200, site = 400 },
		},
		-- 2026-11-26 (Lane B, Everything Left 54: Radio Hill's fourth chain): the stargazers' lookout on Radio Hill's
		-- first terrace, across the hill from the kite field (`hill` "flank"), where Luna's astronomy club sets up
		-- its telescopes.
		ZoneStarLookout = {
			name = "THE STAR LOOKOUT",
			district = "RadioHill",
			hill = "flank",
		},
		-- 2026-11-26 (Lane B, Everything Left 54: a fifth Old Quarry chain): the Quarry Stage, a band stage on the
		-- quarry floor's west side, under the terraces the fans sit on (a floor spot, read from the hand-placed
		-- landmark, so it never moves).
		ZoneQuarryStage = {
			name = "THE QUARRY STAGE",
			district = "OldQuarry",
			quarry = "floor",
			spot = { -90, -40 }, -- the west floor, clear of the ring, the shed, the dig camp and the crystal vein
			clear = 10,
		},
		-- 2026-11-26 (Lane B, Everything Left 54: a fifth Underwater chain): Isla's kelp farm, rows of kelp lines
		-- on the Coral Shelf's east side, the first site east of the Trench (the same rule as the Reef Station: a
		-- seabed spot picked from Shared.DeepLayout, so it never moves).
		ZoneKelpFarm = {
			name = "ISLA'S KELP FARM",
			district = "Underwater",
			deep = "shelf",
			near = { 800, 2550 },
			reach = 400,
			grid = 8,
			depth = { 14, 30 },
			away = { cache = 90, rescue = 90, arena = 200, reef = 14, edge = 30, site = 200 },
		},
		-- 2026-11-26 (Lane B, Everything Left 54: a sixth Coast chain): Seal Rock Pier, the south-east shore's pier
		-- by the rocks where the seal colony hauls out, with Remy's little seal rescue at its root. Far from the
		-- other five piers.
		ZoneSealRock = {
			name = "SEAL ROCK PIER",
			district = "Coast",
			shore = "pier",
			near = { 2350, 1500 }, -- the south-east shore, far from the other five piers
			rings = { 16, 16 },
			away = { pad = 150, beacon = 150, landmark = 300, district = 200, site = 400 },
		},
		-- 2026-11-26 (Lane B, Everything Left 54: a sixth Farmland chain): Peggy's corn maze, a field on the west
		-- Farmland rings where her family cuts a new maze every autumn (the same rule as the County Fair). Its id
		-- sorts after every older site.
		ZoneCornMaze = {
			name = "PEGGY'S CORN MAZE",
			district = "Farmland",
			farm = "field",
			near = { -1800, 700 }, -- west of the hub, far from the other Farmland chains' farms
			reach = 900,
			apart = { "Homestead", "KingsAcre", "ZoneGrange", "ZoneThistle", "ZoneFairground", "ZoneApiary" },
			away = { safehouse = 160, beacon = 160, landmark = 450, site = 400 },
		},
		-- 2026-11-26 (Lane B, Everything Left 54: a sixth Downtown chain): the parade barn, a low Downtown block
		-- south-west of the plaza where Ramon's crew builds the floats and keeps the giant balloons (the same
		-- block in the old and grown Downtown). Its id (the parade yard) sorts after every older site, so no older pick moves.
		ZoneYardParade = {
			name = "THE PARADE BARN",
			district = "Downtown",
			near = { -120, -150 },
			height = { 14, 140 },
			away = { plaza = 200, row = 150, door = 180, open = 80, site = 200 },
		},
		-- 2026-11-26 (Lane B, Everything Left 54: Old Town's sixth district chain): the Little Yew Theatre, Otto's
		-- tiny puppet theatre on a west Old Town block under the old yew tree. Old Town is full at 200 apart, so 120
		-- like the bakery (its own building still). Its id sorts after every older site, so no older pick moves.
		ZoneYewTheatre = {
			name = "THE LITTLE YEW THEATRE",
			district = "OldTown",
			near = { -300, 100 }, -- the west side, 250 clear of Vintage Curios, 150 from the cinema and the market
			height = { 16, 60 },
			away = { pad = 60, door = 120, site = 120 },
		},
		-- 2026-11-26 (Lane B, Everything Left 54: a seventh Coast chain): Zephyr Point Pier, the north-east shore's
		-- pier where the big waves break and Lani runs her surf school and the yearly surf contest. Far from the
		-- other six piers. Its id sorts after every older site, so no older pick moves.
		ZoneZephyrPoint = {
			name = "ZEPHYR POINT PIER",
			district = "Coast",
			shore = "pier",
			near = { 1500, -2350 }, -- the north-east shore, far from the other six piers
			rings = { 16, 16 },
			away = { pad = 150, beacon = 150, landmark = 300, district = 200, site = 400 },
		},
		-- 2026-11-26 (Lane B, Everything Left 54: the Coast's eighth chain): the Zinc Wharf, an old fishing wharf on
		-- the south-west shore where Rocco and the stall cooks hang their lanterns after the boats come in. Far from
		-- the other seven piers (the Docks' six warehouses all hold a site or a hangout). Its id sorts after every
		-- older site, so no older pick moves.
		ZoneZincWharf = {
			name = "ZINC WHARF NIGHT MARKET",
			district = "Coast",
			shore = "pier",
			near = { -1500, 2350 }, -- the south-west shore, far from the other seven piers
			rings = { 16, 16 },
			away = { pad = 150, beacon = 150, landmark = 300, district = 200, site = 400 },
		},
		-- 2026-11-27 (Lane B, Everything Left 54: a sixth Underwater chain): Delphine's sub dock, a glass-bottom tour
		-- submarine's mooring on the Coral Shelf between Juno's buoy and Isla's kelp farm (the same rule as the Reef
		-- Station: a seabed spot picked from Shared.DeepLayout, so it never moves). Its id sorts after every older
		-- site, so no older pick moves.
		ZoneZodiacDock = {
			name = "BUBBLE TOURS SUB DOCK",
			district = "Underwater",
			deep = "shelf",
			near = { 150, 2600 },
			reach = 400,
			grid = 8,
			depth = { 14, 30 },
			away = { cache = 90, rescue = 90, arena = 200, reef = 14, edge = 30, site = 200 },
		},
		-- 2026-11-27 (Lane B, Everything Left 54: a seventh Farmland chain): Hazel's sheep fold, a field on the
		-- south-west Farmland rings where she keeps the county's prize flock (the same rule as the County Fair). Its
		-- id sorts after every older site.
		ZoneZwoolFold = {
			name = "HAZEL'S SHEEP FOLD",
			district = "Farmland",
			farm = "field",
			set = "fold", -- its field set (Shared.SideQuestSets, 2026-11-27)
			near = { -1300, 1300 }, -- south-west of the hub, far from the other Farmland chains' farms
			reach = 900,
			apart = {
				"Homestead",
				"KingsAcre",
				"ZoneGrange",
				"ZoneThistle",
				"ZoneFairground",
				"ZoneApiary",
				"ZoneCornMaze",
			},
			away = { safehouse = 160, beacon = 160, landmark = 450, site = 400 },
		},
		-- 2026-11-27 (Lane B, Everything Left 54: the Old Quarry's sixth chain): the rally pits, the north-east
		-- corner of the quarry floor where Roxie's crew parks the monster trucks between shows, clear of the gate, the
		-- blasting shed and the walls (the same rule as the Blasting Shed). Its id sorts after every older site.
		ZoneZwRallyPits = {
			name = "THE RALLY PITS",
			district = "OldQuarry",
			quarry = "floor",
			spot = { 110, -135 }, -- the north-east floor, clear of the gate, the shed and the walls
			clear = 10,
		},
		-- 2026-11-27 (Lane B, Everything Left 54: Farmland's eighth chain): the frozen pond rink, a field on the
		-- north-east Farmland rings where Ingrid floods the meadow pond every winter for the skating carnival (the
		-- same rule as the County Fair; Old Town has no building left 300 clear of its origin shops, and the
		-- Suburbs' shop lots move round the origin lots week to week). Its id sorts after every older site.
		ZoneZwRink = {
			name = "THE FROZEN POND RINK",
			district = "Farmland",
			farm = "field",
			set = "rink", -- its field set (Shared.SideQuestSets, 2026-11-27)
			near = { 1300, -1300 }, -- north-east of the hub, far from the other Farmland chains' farms
			reach = 900,
			apart = {
				"Homestead",
				"KingsAcre",
				"ZoneGrange",
				"ZoneThistle",
				"ZoneFairground",
				"ZoneApiary",
				"ZoneCornMaze",
				"ZoneZwoolFold",
			},
			away = { safehouse = 160, beacon = 160, landmark = 450, site = 400 },
		},
		-- 2026-11-27 (Lane B, Everything Left 54: a seventh Underwater chain): Kailani's pearl farm, rows of oyster
		-- cages on the Coral Shelf between the Bubble Tours dock and Isla's kelp farm (the same rule as the Reef
		-- Station: a seabed spot picked from Shared.DeepLayout, so it never moves). Its id sorts after every older
		-- site, so no older pick moves.
		ZoneZwPearlFarm = {
			name = "KAILANI'S PEARL FARM",
			district = "Underwater",
			deep = "shelf",
			near = { 480, 2800 },
			reach = 400,
			grid = 8,
			depth = { 14, 30 },
			away = { cache = 90, rescue = 90, arena = 200, reef = 14, edge = 30, site = 200 },
		},
		-- 2026-11-27 (Lane B, Everything Left 54: Farmland's ninth chain): Daisy's pony paddock, a field on the
		-- north-west Farmland rings where she keeps the rescued ponies (the same rule as the County Fair). Its id
		-- sorts after every older site.
		ZoneZwPaddock = {
			name = "DAISY'S PONY PADDOCK",
			district = "Farmland",
			farm = "field",
			set = "paddock", -- its field set (Shared.SideQuestSets, 2026-11-27)
			near = { -1300, -1300 }, -- north-west of the hub, far from the other Farmland chains' farms
			reach = 900,
			apart = {
				"Homestead",
				"KingsAcre",
				"ZoneGrange",
				"ZoneThistle",
				"ZoneFairground",
				"ZoneApiary",
				"ZoneCornMaze",
				"ZoneZwoolFold",
				"ZoneZwRink",
			},
			away = { safehouse = 160, beacon = 160, landmark = 450, site = 400 },
		},
		-- 2026-11-27 (Lane B, Everything Left 54: the Old Quarry's seventh chain): Petra's climbing wall, on the
		-- quarry floor's south-west side under the old cut face, where the free climbing club bolts its routes. A
		-- quarry spot is read from the hand-placed landmark, so it never moves with the weekly seed.
		ZoneZwCragWall = {
			name = "PETRA'S CLIMBING WALL",
			district = "OldQuarry",
			quarry = "floor",
			spot = { -80, 80 }, -- the south-west floor under the cut face, clear of the walls and the other sites
			clear = 10,
		},
		-- 2026-11-27 (Lane B, Everything Left 54: the park's first chain): Lottie's carousel in the city park, on the
		-- paved round south of the carousel, where the path from the south-west gate comes in. A park spot is read
		-- from the hand-placed park (Config.Park.places), so it never moves with the weekly seed.
		ZoneZwzCarousel = {
			name = "LOTTIE'S CAROUSEL",
			district = "Park",
			park = "Carousel",
			spot = { 0, 22 }, -- on the paved round (r 26), outside the carousel's roof (r 17.5)
		},
		-- 2026-11-27 (Lane B, Everything Left 54: the park's second chain): the big fountain on its terrace by the
		-- lake, where Wendell skims the wish coins out every month for the children's hospital. On the paved round's
		-- south side, toward the carousel and the Mall.
		ZoneZwzFountain = {
			name = "THE WISHING FOUNTAIN",
			district = "Park",
			park = "Terrace",
			spot = { 0, 25 }, -- on the paved round (r 30), outside the basin (r 19.4)
		},
		-- 2026-11-27 (Lane B, Everything Left 54: the park's third chain): the bandshell's lawn seats on the Mall, where
		-- Olive's band plays the free summer concerts. On the lawn's paving, toward the Mall.
		ZoneZwzzBandshell = {
			name = "THE BANDSHELL",
			district = "Park",
			park = "Bandshell",
			spot = { 50, 12 }, -- on the lawn seats' paving (the rect at x + 45)
		},
		-- 2026-11-27 (Lane B, Everything Left 54: the park's fourth chain): the chess tables round the small fountain in
		-- the park's north-east corner, under Cave Hill, where Greta's club plays free games every afternoon.
		ZoneZwzzzChess = {
			name = "THE CHESS TABLES",
			district = "Park",
			park = "FountainNE",
			spot = { 0, 13 }, -- on the small fountain's paved round (r 18), outside its basin
		},
		GossipMill = {
			name = "THE RUMOUR MILL",
			district = "Downtown",
			near = { -200, -250 },
			height = { 24, 80 },
			away = { plaza = 200, row = 150, door = 180, open = 80, site = 250 },
		},
	},

	-- Rooftop race courses (chain 2: Rooftop Racers over both skylines, nate): Shared.SideQuestSites.course
	-- picks `count` real roofs from the one nearest the `from` site (or the site's own roof), heading toward
	-- `toward` (a site, or studs from the start), every hop inside the 6-roof chase row's rules
	-- (Config.Story.opening.roofs: gap[1] apart at least, no rise past `climb`) and an edge-to-edge jump of at
	-- most `jump` (the row's rule, 75 studs centre to centre, on its narrowest 20-stud roofs: one Leap). Getting
	-- up onto the first roof takes your mobility pick (all five reach a roof: the doc's "powered races"); from
	-- there the base Leap runs the course. Each checkpoint is a ring over a roof.
	courses = {
		jump = 55,
		startNear = 170, -- the first roof is at most this far from the start site
		ringUp = 6, -- a checkpoint ring floats this far over its roof
		GalaRun = { from = "Gala", toward = "MeetUp", count = 7 }, -- the museum crew's getaway (Downtown)
		-- the opera runner's roofs (Downtown), none of the museum run's
		OperaRun = { from = "Gala", toward = { 420, 120 }, count = 5, avoid = { "GalaRun" } },
		BankRun = { from = "Bank", toward = { -60, -320 }, count = 7 }, -- the bank crew over Uptown
	},

	-- The set pieces in the open squares (Shared.SideQuestSets): their breakable pieces are combat targets that
	-- take about `hits` blows from a hero of `level` and come back after `rebuild` seconds. `parts`: the most
	-- parts one set may have (they stand all the time, on every device, so they count against the phone's
	-- budget); `clear`: studs kept free inside the square's ring of benches and planters.
	sets = { parts = 60, hits = 6, level = 15, rebuild = 45, clear = 3 },

	-- Finale dresses (lore step 11, chain 6): a chain villain who needs no robot type of their own (Enemy.Delta
	-- packs a type in 5 bits and all 32 are used): the finale's `enemy` is an existing costumed villain's
	-- powered suit (Config.Enemies, fake.costumed) for its fighting brain and numbers, and `dress` names a row
	-- here: the fixed creator look it wears (earnable pieces, Shared.FakeRules.lookFrom, validated by
	-- CreatorRules), the name and title on its plate, `creature` (false: a machine that sparks apart) and `body`
	-- (the robot colours under the costume: metal, eye, suit, trim). EnemyService.dress sends it as the robot's
	-- EnemyIdentity, the evil twin's wire, so every device draws it. Lore step 11, the Underwater chain: `robot`
	-- puts a dress over a plain finale robot instead (no costumed suit swims), drawn like a costumed villain
	-- (never cracks or reads FAKE) in its `path`'s look; `height` (studs) and `trident` change its drawing and
	-- `dmgMult` (1 to 2) lifts its damage into the boss-lite band.
	dress = {
		-- The Pit's finale (chain 6): the Pitboss in his powered prize-fighter rig, a big stone-skinned showman
		-- in a maroon tuxedo, top hat and iron boxing gloves, wearing his own title belt. The suit and brain are
		-- the Bramblebeast's (Bulwark's brute numbers without the shield: slams, a shockwave stomp, a charge),
		-- as a machine: no light burst, it sparks apart like the other costumed villains.
		Pitboss = {
			name = "The Pitboss",
			title = "Head of the Gravel Family",
			creature = false,
			body = {
				metal = { 120, 125, 135 },
				eye = { 255, 90, 60 },
				suit = { 110, 20, 25 },
				trim = { 240, 196, 64 },
			},
			look = {
				gender = 1,
				build = 4, -- Titan: the suit's build (the Bramblebeast's titan frame)
				height = 5,
				skin = 25, -- Stone: his Spark turned his skin to quarry stone
				hair = 22, -- black
				colors = { 38, 4, 22 }, -- maroon, gold, black
				pieces = {
					suit = "Tuxedo",
					hat = "Top Hat",
					hands = "Boxing Gloves",
					shoulders = "Riveted Pads",
					belt = "Champion Belt",
					beard = "Fancy Moustache", -- a Roblox catalog beard (gap-villains, 2026-11-19)
					neck = "Chain",
					feet = "Armored Boots",
					visage = "Know-It-All Grin", -- Roblox catalog face (picked for the character, 2026-11-19)
					hair = "Black Ponytail", -- Roblox catalog hair
				},
				tints = { hat = { 22, 38, 0 } }, -- a black top hat with a maroon band
				mats = { hands = "Metal", shoulders = "Metal" }, -- iron gloves and riveted pads: the rig
			},
		},
		-- The Sunken City's finale (the Underwater chain): the Tidewright, Velmara's last guardian, an ancient
		-- machine of bronze and coral. No costumed suit swims, so his dress goes over the sea's heavy seabed brute
		-- (`robot`: the Anchor's brain, health and slam, kept in the water), drawn like a costumed villain (never
		-- cracks or reads FAKE) in the Tide path's look, 9 studs tall with a trident (PLACEHOLDER ART), his
		-- damage lifted into the boss-lite band.
		Tidewright = {
			name = "The Tidewright",
			title = "Last Guardian of Velmara",
			creature = false,
			robot = true,
			path = "Tide",
			height = 9,
			trident = true,
			dmgMult = 1.6,
			body = {
				metal = { 170, 120, 70 },
				eye = { 120, 255, 230 },
				suit = { 30, 110, 120 },
				trim = { 190, 140, 60 },
			},
			look = {
				gender = 1,
				build = 3, -- Heavy: an ancient guardian machine
				height = 5,
				skin = 26, -- the Metal skin: no person inside, a machine all through
				hair = 31, -- sea foam
				colors = { 32, 27, 31 }, -- deep teal, bronze, sea foam
				pieces = {
					suit = "Plated Suit",
					back = "Long Cape",
					hat = "Iron Crown",
					hands = "Armored Gauntlets",
					feet = "Armored Boots",
					shoulders = "Shell Pads",
					arms = "Scale Guards",
					ears = "Fin Ears",
					eyes = "Ice Glow",
					emblem = "Orb Crest",
					beard = "Styled Beard White", -- a Roblox catalog beard (gap-villains, 2026-11-19)
					visage = "Alien", -- Roblox catalog face (picked for the character, 2026-11-19)
					hair = "Blue Anime Hair", -- Roblox catalog hair
				},
				tints = { back = { 31, 27, 0 } }, -- a sea-foam cape with bronze trim
				mats = { suit = "Metal" },
			},
		},
		-- The Last Partner's finale (Lodestar's line): the famous stranger who came back wearing Vesper's face, in
		-- a starfield suit and a star cape, white hair and a star at the brow. `famous`: the dress goes over a
		-- famous fake (Radiant's suit and brain: a Light flyer's dives and bursts), so her face cracks to metal
		-- and her plate turns FAKE over her own name like any famous fake's. Not news: the Unmasked headline names
		-- the suit's fake, so a dressed fake skips it (EnemyService).
		Vesper = {
			name = "Vesper",
			title = "The Evening Star",
			creature = false,
			famous = true,
			body = {
				metal = { 150, 150, 170 },
				eye = { 220, 150, 255 },
				suit = { 70, 20, 110 },
				trim = { 240, 240, 250 },
			},
			look = {
				gender = 2,
				build = 2, -- Normal: the suit's build (Radiant's frame)
				height = 4,
				skin = 10,
				hair = 18, -- white
				colors = { 35, 13, 18 }, -- deep purple, lilac, white
				pieces = {
					suit = "Starfield Suit",
					back = "Star Cape",
					hands = "Gloves",
					feet = "Tall Boots",
					emblem = "Star Crest",
					makeup = "Star Mark",
					visage = "Woman Face", -- Roblox catalog face (picked for the character, 2026-11-19)
					hair = "Platinum Blonde Bundles", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- Finding Lark's finale (Patch's line): Catchpole the Spark catcher in his powered catcher's rig, a big
		-- man in a ranger harness, a duster coat and a tracker lens, nets slung from the rig. The suit and brain
		-- are the Harvest King's (a heavy lobber: his throws are Catchpole's nets), as a machine that sparks apart.
		Catchpole = {
			name = "Catchpole",
			title = "The Spark Catcher",
			creature = false,
			body = {
				metal = { 110, 105, 90 },
				eye = { 170, 255, 90 },
				suit = { 90, 110, 40 },
				trim = { 120, 75, 45 },
			},
			look = {
				gender = 1,
				build = 3, -- Heavy: the suit's build (the Harvest King's frame)
				height = 4,
				skin = 4,
				hair = 39, -- chocolate
				colors = { 29, 16, 4 }, -- olive, brown, yellow
				pieces = {
					suit = "Ranger Harness",
					back = "Duster Coat",
					hat = "Tracker Lens",
					hands = "Work Gloves",
					feet = "Combat Boots",
					belt = "Tool Belt",
					beard = "Stubble Beard [Black]", -- a Roblox catalog beard (gap-villains, 2026-11-19)
					visage = "Stare", -- Roblox catalog face (picked for the character, 2026-11-19)
					hair = "Cool Boy Hair", -- Roblox catalog hair
				},
				tints = {},
				mats = { hands = "Leather" },
			},
		},
		-- Hostile Takeover's finale (the Syndicate boss's line): Sal Scorch, boss of the Torch Crew, in a suit of
		-- glowing magma veins with flame gloves and flame hair. The suit and brain are Redline's (a slim Fire
		-- racer: his dashes leave fire), as a machine that sparks apart.
		Scorch = {
			name = "Sal Scorch",
			title = "Boss of the Torch Crew",
			creature = false,
			body = {
				metal = { 90, 80, 80 },
				eye = { 255, 160, 40 },
				suit = { 200, 60, 20 },
				trim = { 30, 30, 34 },
			},
			look = {
				gender = 1,
				build = 1, -- Slim: the suit's build (Redline's frame)
				height = 3,
				skin = 3,
				hair = 24, -- orange-red
				colors = { 24, 22, 4 }, -- orange-red, black, yellow
				pieces = {
					suit = "Magma Veins",
					hands = "Flame Gloves",
					shoulders = "Flame Pads",
					feet = "Combat Boots",
					belt = "Chain Belt",
					neck = "Chain",
					beard = "Red Down Facing Moustache", -- a Roblox catalog beard (gap-villains, 2026-11-19)
					visage = "Beast Mode", -- Roblox catalog face (picked for the character, 2026-11-19)
					hair = "Crimson Shaggy 2.0", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- Night Shift's finale (Vigil only, 2026-11-22): Dr. Ambrose Vane, St. Brigid's kindly night director, whose
		-- own Spark is going out; he drains sleeping patients' Sparks to keep it lit. A long black surgeon's coat with
		-- violet piping and a row of glowing Spark vials, a surgeon's mask. The suit and brain are Masque-a-Rade's (a Shadow
		-- floater: the Night Doctor works in the dark), as a machine that sparks apart.
		NightDoctor = {
			name = "The Night Doctor",
			title = "St. Brigid's Night Director",
			creature = false,
			body = {
				metal = { 150, 160, 175 },
				eye = { 120, 200, 255 },
				suit = { 235, 238, 242 },
				trim = { 30, 40, 60 },
			},
			look = {
				gender = 1,
				build = 1, -- Slim: the suit's build (Masque-a-Rade's frame)
				height = 4,
				skin = 2,
				hair = 19, -- silver
				colors = { 18, 22, 9 }, -- white, black, lamp blue (sky)
				pieces = {
					suit = "Lab Coat",
					head = "Respirator", -- the surgeon's mask
					hands = "Tech Gloves",
					feet = "Loafers",
					visage = "Good Intentioned", -- Roblox catalog face
					hair = "Black Short Parted Hair", -- Roblox catalog hair (tinted silver)
				},
				tints = {},
				mats = {},
			},
		},
		-- The Double Cross's finale (Syndicate only, 2026-11-22): Marshal Kane Brass, a thrown-out Vigil marshal
		-- turned bounty hunter who baits Syndicate rookies into fake jobs and collects on them. A long duster, a
		-- brass-plated helm, armoured gauntlets and a star on his chest. The suit and brain are the Bramblebeast's
		-- titan brute (slams, a stomp, a charge), as a machine that sparks apart.
		MarshalBrass = {
			name = "Marshal Kane Brass",
			title = "He Collects On Rookies",
			creature = false,
			body = {
				metal = { 160, 130, 70 },
				eye = { 255, 200, 80 },
				suit = { 110, 80, 50 },
				trim = { 220, 180, 80 },
			},
			look = {
				gender = 1,
				build = 4, -- Titan: the suit's build (the Bramblebeast's titan frame)
				height = 5,
				skin = 4,
				hair = 6, -- brown
				colors = { 16, 4, 22 }, -- brown, gold, black
				pieces = {
					suit = "Officer Coat",
					back = "Duster Coat",
					hands = "Armored Gauntlets",
					shoulders = "Riveted Pads",
					feet = "Combat Boots",
					belt = "Chain Belt",
					beard = "Captain's Beard Black", -- a Roblox catalog beard (2026-11-22)
					visage = "Mildly Irritated Face", -- Roblox catalog face
					hair = "Messy Samurai Ponytail in Brown", -- Roblox catalog hair
				},
				tints = {},
				mats = { hands = "Metal", shoulders = "Metal" },
			},
		},
		-- The Curfew Bell's finale (Old Town district chain, 2026-11-23): Abner Tolle, the Bellman, Old Town's
		-- beloved clock keeper, in a powered keeper's coat with a bell-brass collar, a top hat and the tower's key on a
		-- chain. The suit and brain are Masque-a-Rade's (a slim, quick duellist), as a machine that sparks apart.
		Bellman = {
			name = "The Bellman",
			title = "Keeper Of The Curfew",
			creature = false,
			body = {
				metal = { 170, 140, 80 },
				eye = { 255, 190, 90 },
				suit = { 40, 36, 44 },
				trim = { 200, 160, 80 },
			},
			look = {
				gender = 1,
				build = 1, -- Slim: the suit's build (Masque-a-Rade's frame)
				height = 5,
				skin = 3,
				hair = 19, -- silver
				colors = { 22, 4, 16 }, -- black, bell brass, brown
				pieces = {
					suit = "Trench Coat",
					hat = "Top Hat",
					neck = "Scarf",
					hands = "Tech Gloves",
					feet = "Loafers",
					beard = "Gentleman's White Moustache", -- a Roblox catalog moustache
					visage = "Mildly Irritated Face", -- Roblox catalog face
					hair = "Black Short Parted Hair", -- Roblox catalog hair (tinted silver)
				},
				tints = {},
				mats = {},
			},
		},
		-- The Iron Tide's finale (Docks district chain, 2026-11-23): Orla Harrow, the Harbourmaster, the Docks'
		-- beloved harbour chief, in a powered crane loader suit (an exo frame with gear pads) and her harbour cap.
		-- Over the Grappler's heavy frame (it grabs and throws like a crane), on the Earth path for its slams.
		Harbourmaster = {
			name = "The Harbourmaster",
			title = "Queen Of The Iron Tide",
			creature = false,
			robot = true,
			path = "Earth",
			height = 8,
			dmgMult = 1.1,
			body = {
				metal = { 70, 90, 110 },
				eye = { 255, 170, 60 },
				suit = { 30, 50, 80 },
				trim = { 230, 120, 40 },
			},
			look = {
				gender = 2,
				build = 3, -- Heavy: the Grappler's frame
				height = 5,
				skin = 6,
				hair = 19, -- silver
				colors = { 11, 28, 22 }, -- navy, mustard, black
				pieces = {
					suit = "Exo Frame",
					hat = "Ball Cap",
					hands = "Armored Gauntlets",
					feet = "Armored Boots",
					shoulders = "Gear Pads",
					visage = "Mildly Irritated Face", -- Roblox catalog face
					hair = "Supermodel Sidepart Hair (Black)", -- Roblox catalog hair (tinted silver)
				},
				tints = {},
				mats = { hands = "Metal", shoulders = "Metal" },
			},
		},
		-- The Glass Ghost's finale (Uptown district chain, 2026-11-23): Nadia Vale, the Architect, who designed the
		-- Zenith Tower and was blamed for its opening night fire, back in a powered site suit wired into her own
		-- building's systems: a charcoal coat over blueprint lines and site goggles. Over the Captain's frame
		-- (it hangs back and rallies the tower's drones), on the Volt path for the building's power.
		Architect = {
			name = "The Architect",
			title = "Ghost Of The Zenith Tower",
			creature = false,
			robot = true,
			path = "Volt",
			height = 7,
			dmgMult = 1.1,
			body = {
				metal = { 150, 170, 190 },
				eye = { 120, 210, 255 },
				suit = { 40, 44, 52 },
				trim = { 90, 160, 230 },
			},
			look = {
				gender = 2,
				build = 1, -- Slim
				height = 5,
				skin = 2,
				hair = 22, -- black
				colors = { 21, 10, 23 }, -- charcoal, blue, ice
				pieces = {
					suit = "Trench Coat",
					hat = "Flight Goggles",
					hands = "Tech Gloves",
					feet = "Armored Boots",
					visage = "Bad News Face", -- Roblox catalog face
					hair = "Black Trendy Messy Buns", -- Roblox catalog hair
				},
				tints = {},
				mats = { hands = "Metal" },
			},
		},
		-- The Perfect Street's finale (Suburbs district chain, 2026-11-23): Primrose Hale, the President of the Maple
		-- Close Residents' Association, in a powered gardening rig with a rule book shield: a lilac twinset, pearls,
		-- a sun hat. Over the Warden's frame (a guard android with a front shield), on the Nature path for the
		-- hedges and lawns she turns on you.
		Primrose = {
			name = "The President",
			title = "Queen Of Maple Close",
			creature = false,
			robot = true,
			path = "Nature",
			height = 7,
			dmgMult = 1.1,
			body = {
				metal = { 200, 190, 210 },
				eye = { 160, 255, 140 },
				suit = { 180, 150, 210 },
				trim = { 90, 160, 80 },
			},
			look = {
				gender = 2,
				build = 2,
				height = 4,
				skin = 1,
				hair = 19, -- silver
				colors = { 13, 7, 22 }, -- lilac, green, black
				pieces = {
					suit = "Plain Tee",
					hat = "Straw Sun Hat",
					hands = "Work Gloves",
					feet = "Loafers",
					visage = "Smile", -- Roblox catalog face: the smile never moves
					hair = "Platinum Blonde Bundles", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- The Low Tide's finale (Coast district chain, 2026-11-23): Amos Penhallow, the Beachcomber, the Coast's
		-- kindly old shell seller, in a powered dredging rig: a sun-bleached oilskin, a fisherman's cap, a metal
		-- detector on his back. Over the Grappler's heavy frame (it grabs and throws), on the Tide path.
		Beachcomber = {
			name = "The Beachcomber",
			title = "King Of The Low Tide",
			creature = false,
			robot = true,
			path = "Tide",
			height = 8,
			dmgMult = 1.1,
			body = {
				metal = { 150, 140, 110 },
				eye = { 120, 230, 220 },
				suit = { 200, 170, 90 },
				trim = { 60, 110, 120 },
			},
			look = {
				gender = 1,
				build = 3, -- Heavy: the Grappler's frame
				height = 5,
				skin = 3,
				hair = 19, -- silver
				colors = { 28, 8, 16 }, -- mustard, teal, brown
				pieces = {
					suit = "Trench Coat",
					hat = "Bucket Hat",
					hands = "Work Gloves",
					feet = "Armored Boots",
					visage = "Know-It-All Grin", -- Roblox catalog face
					beard = "Styled Beard White", -- a Roblox catalog beard
				},
				hairless = true,
				tints = {},
				mats = {},
			},
		},
		-- The Blue Ribbon's finale (Farmland district chain, 2026-11-23): Cornelius Thrapp, the Seed Baron, owner of
		-- Thrapp Seeds, in a powered crow-wing rig: a mustard three-piece suit, a gold seed-packet pin, a top hat.
		-- Over the Interceptor's frame (a fast flyer that hunts heroes in the air and nets them, like his crows), on
		-- the Nature path.
		Thrapp = {
			name = "The Seed Baron",
			title = "Lord Of The Blue Ribbon",
			creature = false,
			robot = true,
			path = "Nature",
			height = 7,
			dmgMult = 1.1,
			body = {
				metal = { 40, 40, 46 },
				eye = { 255, 210, 60 },
				suit = { 200, 160, 50 },
				trim = { 30, 30, 36 },
			},
			look = {
				gender = 1,
				build = 1, -- Slim
				height = 5,
				skin = 2,
				hair = 22, -- black
				colors = { 28, 22, 4 }, -- mustard, black, gold
				pieces = {
					suit = "Trench Coat",
					hat = "Top Hat",
					hands = "Tech Gloves",
					feet = "Loafers",
					visage = "Take Over the World", -- Roblox catalog face
					hair = "Cool Boy Hair", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- The Last Train's finale (Downtown district chain, 2026-11-23): Mabel Grint, the Conductor, the subway's
		-- beloved announcer whose voice was replaced by a recording, in a powered conductor's rig: a maroon
		-- conductor's coat with brass buttons, a peaked cap, a ticket punch. Over the Warden's shield frame (the
		-- train doors she slams shut), on the Volt path for the third rail.
		Conductor = {
			name = "The Conductor",
			title = "Driver Of The Last Train",
			creature = false,
			robot = true,
			path = "Volt",
			height = 7,
			dmgMult = 1.1,
			body = {
				metal = { 120, 110, 100 },
				eye = { 255, 220, 120 },
				suit = { 120, 30, 45 },
				trim = { 210, 170, 70 },
			},
			look = {
				gender = 2,
				build = 2,
				height = 4,
				skin = 5,
				hair = 19, -- silver
				colors = { 2, 4, 22 }, -- crimson, gold, black
				pieces = {
					suit = "Trench Coat",
					hat = "Ball Cap",
					hands = "Tech Gloves",
					feet = "Loafers",
					visage = "Aghast", -- Roblox catalog face
					hair = "Black Braid", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- The Rockfall's finale (Lane B, 2026-11-23): Vera Marlow, the Surveyor, the city's quarry surveyor in a
		-- khaki field coat, theodolite goggles and a drill rig, on the Grappler's frame with Earth powers.
		Surveyor = {
			name = "The Surveyor",
			title = "Claim Jumper Of The Deep Vein",
			creature = false,
			robot = true,
			path = "Earth",
			height = 7,
			dmgMult = 1.1,
			body = {
				metal = { 90, 80, 60 },
				eye = { 120, 230, 200 },
				suit = { 170, 150, 100 },
				trim = { 60, 120, 110 },
			},
			look = {
				gender = 2,
				build = 1, -- Slim
				height = 5,
				skin = 3,
				hair = 16, -- brown
				colors = { 16, 8, 21 }, -- brown, teal, charcoal
				pieces = {
					suit = "Trench Coat",
					hat = "Flight Goggles",
					hands = "Tech Gloves",
					feet = "Loafers",
					visage = "Know-It-All Grin", -- Roblox catalog face
					hair = "Messy Samurai Ponytail in Brown", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- Fathom's Finds' finale (Lane B, 2026-11-23): Dash Fathom, the Salvage King, the undersea TV host in a
		-- navy and gold dive suit with a camera on his shoulder, on the Anchor's frame with Tide powers.
		SalvageKing = {
			name = "The Salvage King",
			title = "Star Of Fathom's Finds",
			creature = false,
			robot = true,
			path = "Tide",
			height = 7,
			dmgMult = 1.1,
			body = {
				metal = { 60, 70, 90 },
				eye = { 255, 210, 80 },
				suit = { 30, 45, 90 },
				trim = { 220, 180, 70 },
			},
			look = {
				gender = 1,
				build = 2,
				height = 5,
				skin = 2,
				hair = 16, -- brown
				colors = { 11, 4, 5 }, -- navy, gold, cream
				pieces = {
					suit = "Trench Coat",
					hands = "Tech Gloves",
					feet = "Armored Boots",
					visage = "Shiny Teeth", -- Roblox catalog face
					hair = "Brown Charmer Hair", -- Roblox catalog hair: the TV host's swoop
				},
				tints = {},
				mats = {},
			},
		},
		-- The Market Crash's finale (Lane B, 2026-11-23): Sloane Mercer, the Crasher, the Uptown fund boss who stages
		-- robot attacks on the companies she bets against: a black power suit with gold pinstripes and a falling
		-- chart on the back, platinum hair. Over the Interceptor's frame (she flies her own drone rig over the
		-- trading floor), on the Magnetism path for the coins and steel she flings.
		Crasher = {
			name = "The Crasher",
			title = "Queen Of The Market Crash",
			creature = false,
			robot = true,
			path = "Magnet",
			height = 7,
			dmgMult = 1.1,
			body = {
				metal = { 70, 70, 80 },
				eye = { 255, 200, 70 },
				suit = { 24, 24, 30 },
				trim = { 230, 190, 60 },
			},
			look = {
				gender = 2,
				build = 1, -- Slim
				height = 5,
				skin = 1,
				hair = 5, -- cream (platinum)
				colors = { 22, 4, 18 }, -- black, gold, white
				pieces = {
					suit = "Trench Coat",
					hands = "Tech Gloves",
					feet = "Armored Boots",
					visage = "Sinister", -- Roblox catalog face
					hair = "Platinum Blonde Bundles", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- The Grey Harbour's finale (Lane B, 2026-11-23): Mortimer Haze, the Fogmaker, owner of Haze Towing, in a
		-- grey oilskin coat with fog tanks on his back, a thin moustache. Over the Captain's frame (it hangs back
		-- and rallies its drones), on the Dark path for the fog that swallows the light.
		Fogmaker = {
			name = "The Fogmaker",
			title = "Lord Of The Grey Harbour",
			creature = false,
			robot = true,
			path = "Dark",
			height = 7,
			dmgMult = 1.1,
			body = {
				metal = { 110, 115, 125 },
				eye = { 200, 230, 255 },
				suit = { 90, 95, 105 },
				trim = { 220, 180, 70 },
			},
			look = {
				gender = 1,
				build = 1, -- Slim
				height = 5,
				skin = 1,
				hair = 22, -- black
				colors = { 20, 21, 4 }, -- steel, charcoal, gold
				pieces = {
					suit = "Trench Coat",
					hat = "Top Hat",
					hands = "Tech Gloves",
					feet = "Armored Boots",
					visage = "Meanie", -- Roblox catalog face
					beard = "Villain Moustache", -- a Roblox catalog moustache
					hair = "Supermodel Sidepart Hair (Black)", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- The Sweet Shop War's finale (Lane B, 2026-11-23): Augusta Sweet, the Confectioner, SweetCo's candy queen,
		-- in a pink and white striped coat with a lollipop crest and a giant whisk on the back. Over the Warden's
		-- frame (a guard android with a front shield: her giant lollipop), on the Frost path (her freezer rig ices
		-- the shop fronts).
		Confectioner = {
			name = "The Confectioner",
			title = "Queen Of SweetCo",
			creature = false,
			robot = true,
			path = "Frost",
			height = 7,
			dmgMult = 1.1,
			body = {
				metal = { 230, 200, 215 },
				eye = { 150, 230, 255 },
				suit = { 240, 110, 170 },
				trim = { 250, 245, 245 },
			},
			look = {
				gender = 2,
				build = 2,
				height = 5,
				skin = 2,
				hair = 13, -- lilac
				colors = { 14, 18, 36 }, -- pink, white, hot pink
				pieces = {
					suit = "Trench Coat",
					hands = "Tech Gloves",
					feet = "Armored Boots",
					visage = "Alright", -- Roblox catalog face
					hair = "Lavender Updo", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- Off the Air's finale (Lane B, 2026-11-23): Vaughn Hale, the Static, the shock jock every station in the city
		-- fired, in a long coat of grey TV static with a black collar, a microphone crest and a broken antenna on
		-- the back. Over the Grappler's frame (he grabs the mic and won't let go), on the Sound path (he jams the city
		-- with noise and shouts you flat).
		Static = {
			name = "The Static",
			title = "King Of The Airwaves",
			creature = false,
			robot = true,
			path = "Sound",
			height = 7,
			dmgMult = 1.1,
			body = {
				metal = { 150, 150, 160 },
				eye = { 255, 60, 70 },
				suit = { 135, 135, 145 },
				trim = { 25, 25, 30 },
			},
			look = {
				gender = 1,
				build = 2,
				height = 5,
				skin = 2,
				hair = 22, -- black
				colors = { 20, 22, 1 }, -- steel, black, red
				pieces = {
					suit = "Trench Coat",
					hands = "Tech Gloves",
					feet = "Armored Boots",
					visage = "Sinister", -- Roblox catalog face
					beard = "Short Goatee", -- a Roblox catalog goatee
					hair = "Clean Shiny Spikes", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- The Lost Pets' finale (Lane B, 2026-11-23): Gideon Pike, the Kennel King, a pet-show champion, in a
		-- royal-purple judge's coat with gold braid, a red sash, a gold rosette and a crown over a bone on the back.
		-- Over the Captain's frame (he barks orders), on the Beast path (his rig howls, pounces and claws).
		KennelKing = {
			name = "The Kennel King",
			title = "Lord Of The Show Ring",
			creature = false,
			robot = true,
			path = "Beast",
			height = 7,
			dmgMult = 1.1,
			body = {
				metal = { 200, 180, 120 },
				eye = { 255, 200, 60 },
				suit = { 90, 40, 130 },
				trim = { 235, 190, 60 },
			},
			look = {
				gender = 1,
				build = 2,
				height = 5,
				skin = 1,
				hair = 22, -- black
				colors = { 35, 28, 1 }, -- deep purple, gold, red
				pieces = {
					suit = "Trench Coat",
					hands = "Tech Gloves",
					feet = "Armored Boots",
					visage = "Know-It-All Grin", -- Roblox catalog face
					beard = "Fancy Moustache", -- a Roblox catalog moustache
					hair = "Black Short Parted Hair", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- The Gull Raids' finale (Lane B, 2026-11-23): Lionel Crump, the Gull King, the bird-show man the city shut
		-- down, in a long white feathered coat with a yellow beak collar, a crown crest and grey gull wings on the
		-- back. Over the Interceptor's frame (it flies like his flock), on the Gale path (he whips up the wind).
		GullKing = {
			name = "The Gull King",
			title = "Lord Of The Flock",
			creature = false,
			robot = true,
			path = "Gale",
			height = 7,
			dmgMult = 1.1,
			body = {
				metal = { 220, 222, 228 },
				eye = { 255, 190, 40 },
				suit = { 240, 240, 240 },
				trim = { 150, 155, 165 },
			},
			look = {
				gender = 1,
				build = 1,
				height = 5,
				skin = 1,
				hair = 7, -- blonde
				colors = { 18, 19, 4 }, -- white, silver, yellow
				pieces = {
					suit = "Trench Coat",
					hands = "Tech Gloves",
					feet = "Armored Boots",
					visage = "Know-It-All Grin", -- Roblox catalog face
					hair = "Blonde Spiked Hair", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- The Crop Circles' finale (Lane B, 2026-11-23): Barnaby Glimmer, the Saucerman, host of the TV show
		-- "They're Here!", in a silver sequin showman's jacket with an alien-head badge and a flying saucer on the
		-- back. Over the Interceptor's frame (his saucer rig flies), on the Light path (spotlights and beams).
		Saucerman = {
			name = "The Saucerman",
			title = "Star Of They're Here",
			creature = false,
			robot = true,
			path = "Light",
			height = 7,
			dmgMult = 1.1,
			body = {
				metal = { 190, 195, 210 },
				eye = { 110, 255, 130 },
				suit = { 185, 190, 205 },
				trim = { 25, 25, 30 },
			},
			look = {
				gender = 1,
				build = 2,
				height = 5,
				skin = 1,
				hair = 12, -- violet
				colors = { 19, 22, 6 }, -- silver, black, lime
				pieces = {
					suit = "Trench Coat",
					hands = "Tech Gloves",
					feet = "Armored Boots",
					visage = "Shiny Teeth", -- Roblox catalog face
					hair = "Purple and Blue Male Hair Slick", -- Roblox catalog hair (a TV host's quiff)
				},
				tints = {},
				mats = {},
			},
		},
		-- The Big Dig's finale (Lane B, 2026-11-23): Cordelia Shale, the Fossil Queen, a fossil professor who sells
		-- museum finds to private collectors, in a deep-green safari coat with an amber pendant and crossed pickaxes
		-- on the back. Over the Grappler's frame (she grabs and won't let go), on the Earth path (rock and quake).
		FossilQueen = {
			name = "The Fossil Queen",
			title = "Queen Of The Dig",
			creature = false,
			robot = true,
			path = "Earth",
			height = 7,
			dmgMult = 1.1,
			body = {
				metal = { 170, 150, 110 },
				eye = { 255, 160, 40 },
				suit = { 40, 80, 55 },
				trim = { 225, 185, 70 },
			},
			look = {
				gender = 2,
				build = 2,
				height = 5,
				skin = 1,
				hair = 24, -- red
				colors = { 7, 4, 3 }, -- green, gold, orange
				pieces = {
					suit = "Trench Coat",
					hat = "Wide Brim",
					hands = "Tech Gloves",
					feet = "Armored Boots",
					visage = "Check It", -- Roblox catalog face
					hair = "Belle Of Belfast Long Red Hair", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- The Glow Reef's finale (Lane B, 2026-11-23): Ignatius Gill, the Angler, a lamp tycoon, in a deep-navy
		-- long coat with a jagged white collar like a grin of teeth, a glowing bulb crest and a rod with a glowing
		-- lure over the back. Over the Anchor's heavy seabed frame, on the Tide path (he pulls you in like a fish).
		Angler = {
			name = "The Angler",
			title = "Lord Of The Lure",
			creature = false,
			robot = true,
			path = "Tide",
			height = 7,
			dmgMult = 1.1,
			body = {
				metal = { 60, 70, 100 },
				eye = { 90, 240, 255 },
				suit = { 20, 30, 60 },
				trim = { 240, 240, 235 },
			},
			look = {
				gender = 1,
				build = 3,
				height = 5,
				skin = 1,
				hair = 22, -- black
				colors = { 11, 8, 18 }, -- navy, teal, white
				pieces = {
					suit = "Trench Coat",
					hands = "Tech Gloves",
					feet = "Armored Boots",
					visage = "Sinister", -- Roblox catalog face
					beard = "Short Goatee", -- a Roblox catalog goatee
					hair = "Black Short Parted Hair", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- The Forgeries' finale (Lane B, 2026-11-23): Celeste Moreau, the Forger, a famous painter who copies the
		-- masterpieces she is paid to restore, in a paint-splattered white smock over a black turtleneck, with two
		-- identical paintings on the back. Over the Captain's frame (she gives the orders), on the Reality path
		-- (her painted copies come to life).
		Forger = {
			name = "The Forger",
			title = "Queen Of Copies",
			creature = false,
			robot = true,
			path = "Reality",
			height = 7,
			dmgMult = 1.1,
			body = {
				metal = { 200, 195, 185 },
				eye = { 255, 90, 120 },
				suit = { 235, 232, 225 },
				trim = { 215, 175, 70 },
			},
			look = {
				gender = 2,
				build = 2,
				height = 5,
				skin = 1,
				hair = 22, -- black
				colors = { 18, 22, 4 }, -- white, black, gold
				pieces = {
					suit = "Trench Coat",
					hands = "Tech Gloves",
					feet = "Armored Boots",
					visage = "Sinister", -- Roblox catalog face
					hair = "Black Ponytail", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- The Lost Letters' finale (Lane B, 2026-11-24): Edgar Pell, the Postmaster, who reads Old Town's letters
		-- to learn whose house stands empty, in a charcoal postmaster's coat with a gold stamp crest and a storm of
		-- envelopes on the back. Over the Interceptor's frame (he flies like special delivery), on the Gale path
		-- (his letters fly in a whirlwind).
		Postmaster = {
			name = "The Postmaster",
			title = "King Of Lost Letters",
			creature = false,
			robot = true,
			path = "Gale",
			height = 7,
			dmgMult = 1.1,
			body = {
				metal = { 110, 110, 120 },
				eye = { 255, 210, 80 },
				suit = { 55, 55, 65 },
				trim = { 215, 175, 70 },
			},
			look = {
				gender = 1,
				build = 3,
				height = 5,
				skin = 1,
				hair = 19, -- silver
				colors = { 22, 4, 1 }, -- black, gold, red
				pieces = {
					suit = "Trench Coat",
					hands = "Tech Gloves",
					feet = "Armored Boots",
					visage = "Meanie", -- Roblox catalog face
					hair = "Brown Charmer Hair", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- The Firebug's finale (Lane B, 2026-11-24): Cyrus Pyle, the Firebug, who sells FlameStop sprinklers and
		-- sends robots to start the fires that sell them, in a slick orange suit with a flame tie and a sprinkler
		-- on the back. Over the Grappler's frame (he grabs and won't let go), on the Fire path.
		Firebug = {
			name = "The Firebug",
			title = "Salesman Of Sparks",
			creature = false,
			robot = true,
			path = "Fire",
			height = 7,
			dmgMult = 1.1,
			body = {
				metal = { 150, 90, 50 },
				eye = { 255, 140, 30 },
				suit = { 235, 120, 30 },
				trim = { 250, 210, 40 },
			},
			look = {
				gender = 1,
				build = 2,
				height = 5,
				skin = 1,
				hair = 22, -- black
				colors = { 3, 22, 4 }, -- orange, black, gold
				pieces = {
					suit = "Trench Coat",
					hands = "Tech Gloves",
					feet = "Armored Boots",
					visage = "Take Over the World", -- Roblox catalog face
					hair = "Black Short Parted Hair", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- The Kite Festival's finale (Lane B, 2026-11-24): Hugo Drayton, the Sky Baron, whose delivery drones want
		-- Radio Hill's sky to themselves, in a navy pilot's coat with gold wings and a propeller on the back. Over
		-- the Interceptor's frame (he flies), on the Volt path (his drones run on lightning).
		SkyBaron = {
			name = "The Sky Baron",
			title = "King Of The Drone Lanes",
			creature = false,
			robot = true,
			path = "Volt",
			height = 7,
			dmgMult = 1.1,
			body = {
				metal = { 120, 130, 150 },
				eye = { 120, 220, 255 },
				suit = { 30, 40, 80 },
				trim = { 215, 175, 70 },
			},
			look = {
				gender = 1,
				build = 2,
				height = 5,
				skin = 1,
				hair = 22, -- black
				colors = { 11, 4, 9 }, -- navy, gold, sky
				pieces = {
					suit = "Trench Coat",
					hands = "Tech Gloves",
					feet = "Armored Boots",
					visage = "Know-It-All Grin", -- Roblox catalog face
					hair = "Clean Shiny Spikes", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- The Bottle Maps' finale (Lane B, 2026-11-24): Fenwick Crabb, Captain Goldtooth, a treasure-tour boss who
		-- plays a pirate for the tourists, in a red pirate coat with gold braid, a skull-and-coins crest and a
		-- treasure map on the back. Over the Captain's frame (he gives the orders), on the Blade path (his cutlass).
		Goldtooth = {
			name = "Captain Goldtooth",
			title = "Terror Of The Tour Boats",
			creature = false,
			robot = true,
			path = "Blade",
			height = 7,
			dmgMult = 1.1,
			body = {
				metal = { 140, 110, 70 },
				eye = { 255, 210, 60 },
				suit = { 170, 30, 35 },
				trim = { 215, 175, 70 },
			},
			look = {
				gender = 1,
				build = 3,
				height = 5,
				skin = 1,
				hair = 22, -- black
				colors = { 1, 4, 22 }, -- red, gold, black
				pieces = {
					suit = "Trench Coat",
					hands = "Tech Gloves",
					feet = "Armored Boots",
					visage = "Shiny Teeth", -- Roblox catalog face: the gold-tooth grin
					beard = "Short Goatee", -- a Roblox catalog goatee
					hair = "Messy Samurai Ponytail in Brown", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- The County Fair's finale (Lane B, 2026-11-24): Madame Oriel, the Fortune Teller, who foretells accidents at
		-- the fair and has her robots make them happen, in a violet fortune teller's robe with gold stars, a crystal
		-- ball crest and an eye in a crescent moon on the back. Over the Warden's heavy frame, on the Mind path.
		Oriel = {
			name = "Madame Oriel",
			title = "Teller Of Bad Fortunes",
			creature = false,
			robot = true,
			path = "Mind",
			height = 7,
			dmgMult = 1.1,
			body = {
				metal = { 120, 100, 150 },
				eye = { 220, 120, 255 },
				suit = { 90, 40, 130 },
				trim = { 215, 175, 70 },
			},
			look = {
				gender = 2,
				build = 2,
				height = 5,
				skin = 1,
				hair = 22, -- black
				colors = { 12, 4, 35 }, -- violet, gold, deep purple
				pieces = {
					suit = "Trench Coat",
					hands = "Tech Gloves",
					feet = "Armored Boots",
					visage = "Woman Face", -- Roblox catalog face
					hair = "Long Straight Hair (Black)", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- The Hollow Ghost's finale (Lane B, 2026-11-24): Basil Grimsby, who plays the ghost of Hollow Lane to scare
		-- the new family out of his late aunt's house, in a ragged grey ghost sheet over a black suit, glowing
		-- green eye holes and a chain of old keys on the back. Over the Grappler's frame, on the Spirit path.
		HollowGhost = {
			name = "The Hollow Ghost",
			title = "Haunter Of Hollow Lane",
			creature = false,
			robot = true,
			path = "Spirit",
			height = 7,
			dmgMult = 1.1,
			body = {
				metal = { 150, 160, 170 },
				eye = { 120, 255, 150 },
				suit = { 200, 205, 210 },
				trim = { 40, 40, 45 },
			},
			look = {
				gender = 1,
				build = 1,
				height = 5,
				skin = 1,
				hair = 21, -- charcoal
				colors = { 19, 22, 7 }, -- silver, black, green
				pieces = {
					suit = "Trench Coat",
					hands = "Tech Gloves",
					feet = "Armored Boots",
					visage = "Stare", -- Roblox catalog face
					hair = "Black Short Parted Hair", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- The Crystal Vein's finale (Lane B, 2026-11-24): Lady Facet, the jeweler whose "Brightharbor Star" pendants
		-- are cut glass while her robots strip the quarry's real crystals for private buyers, in a glittering
		-- teal gown cut like a gem, a prism tiara's shine and a jeweler's loupe. Over the Interceptor's frame, on the
		-- Light path.
		Facet = {
			name = "Lady Facet",
			title = "The Jeweler",
			creature = false,
			robot = true,
			path = "Light",
			height = 7,
			dmgMult = 1.1,
			body = {
				metal = { 170, 230, 230 },
				eye = { 200, 255, 255 },
				suit = { 40, 160, 170 },
				trim = { 230, 240, 250 },
			},
			look = {
				gender = 2,
				build = 1,
				height = 4,
				skin = 2,
				hair = 21, -- charcoal
				colors = { 8, 18, 19 }, -- teal, white, silver
				pieces = {
					suit = "Trench Coat",
					hands = "Tech Gloves",
					feet = "Armored Boots",
					visage = "Winky", -- Roblox catalog face
					hair = "Black Y2K Aesthetic Ponytail", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- The Whale Song's finale (Lane B, 2026-11-24): Barnaby Barnacle, the Barnacle Baron, owner of the Splash
		-- Kingdom water park, in a ringmaster's sea-green tailcoat crusted with barnacles, a gold anchor crest and
		-- a giant net over the back. Over the Anchor's heavy seabed frame, on the Gadgeteer path (his sub's gadgets).
		Barnacle = {
			name = "The Barnacle Baron",
			title = "King Of The Splash Kingdom",
			creature = false,
			robot = true,
			path = "Gadgeteer",
			height = 7,
			dmgMult = 1.1,
			body = {
				metal = { 90, 130, 110 },
				eye = { 255, 210, 90 },
				suit = { 40, 110, 90 },
				trim = { 220, 180, 80 },
			},
			look = {
				gender = 1,
				build = 3,
				height = 4,
				skin = 2,
				hair = 16, -- brown
				colors = { 7, 4, 18 }, -- green, gold, white
				pieces = {
					suit = "Trench Coat",
					hands = "Tech Gloves",
					feet = "Armored Boots",
					visage = "Mr. Chuckles", -- Roblox catalog face
					beard = "Fancy Moustache", -- a Roblox catalog moustache
					hair = "Hair Base In Brown", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- The Lost Reel's finale (Lane B, 2026-11-24): Sterling Crowe, the Critic, the city's sharpest film critic,
		-- in a black velvet dinner jacket, a red cravat, a press pass and a film reel crest, with a giant thumbs-down
		-- on the back. Over the Captain's frame (he directs his robots), on the Shadow path (the dark of the stalls).
		Critic = {
			name = "The Critic",
			title = "Two Thumbs Down",
			creature = false,
			robot = true,
			path = "Shadow",
			height = 7,
			dmgMult = 1.1,
			body = {
				metal = { 70, 60, 80 },
				eye = { 255, 80, 90 },
				suit = { 30, 25, 35 },
				trim = { 200, 40, 50 },
			},
			look = {
				gender = 1,
				build = 1,
				height = 5,
				skin = 1,
				hair = 22, -- black
				colors = { 22, 1, 18 }, -- black, red, white
				pieces = {
					suit = "Trench Coat",
					hands = "Tech Gloves",
					feet = "Armored Boots",
					visage = "Bad News Face", -- Roblox catalog face
					beard = "Villain Moustache", -- a Roblox catalog moustache
					hair = "Supermodel Sidepart Hair (Black)", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- The Sandcastle Contest's finale (Lane B, 2026-11-24): Sir Sandford Gritt, ten summers the sandcastle
		-- champion, in a gold-trimmed sand-colored blazer with a trophy crest and a row of champion's ribbons, and
		-- a giant castle tower on the back. Over the Grappler's frame, on the Earth path (sand and stone).
		Gritt = {
			name = "Sir Sandford Gritt",
			title = "Ten-Time Champion",
			creature = false,
			robot = true,
			path = "Earth",
			height = 7,
			dmgMult = 1.1,
			body = {
				metal = { 210, 190, 140 },
				eye = { 255, 220, 90 },
				suit = { 200, 170, 110 },
				trim = { 230, 190, 70 },
			},
			look = {
				gender = 1,
				build = 2,
				height = 5,
				skin = 1,
				hair = 4, -- blonde (gold)
				colors = { 17, 4, 18 }, -- tan, gold, white
				pieces = {
					suit = "Trench Coat",
					hands = "Tech Gloves",
					feet = "Armored Boots",
					visage = "Check It", -- Roblox catalog face
					hair = "Blonde Spiked Hair", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- The Honey Heist's finale (Lane B, 2026-11-25): Bettina Buzz, the Baroness of BuzzCo Candy, in a striped
		-- yellow-and-black ball gown, a honeycomb collar and a gold crown crest, with clear wings on the back. Over
		-- the Interceptor's flying frame, on the Nature path (her drone swarm).
		Buzz = {
			name = "Baroness Buzz",
			title = "Queen Of BuzzCo Candy",
			creature = false,
			robot = true,
			path = "Nature",
			height = 7,
			dmgMult = 1.1,
			body = {
				metal = { 230, 190, 60 },
				eye = { 255, 230, 120 },
				suit = { 30, 30, 30 },
				trim = { 250, 210, 60 },
			},
			look = {
				gender = 2,
				build = 1,
				height = 4,
				skin = 1,
				hair = 5, -- cream
				colors = { 4, 22, 18 }, -- gold, black, white
				pieces = {
					suit = "Trench Coat",
					hands = "Tech Gloves",
					feet = "Armored Boots",
					visage = "Happy D", -- Roblox catalog face
					hair = "Platinum Blonde Bundles", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- The Science Fair's finale (Lane B, 2026-11-26): Doctor Dazzle, the TV science showman, in a sparkling
		-- purple lab coat with a bow tie, a gold star badge and goggles, and a giant glowing light bulb on the back.
		-- Over the Captain's frame (he runs a crew), on the Volt path (every show ends with a big spark).
		Dazzle = {
			name = "Doctor Dazzle",
			title = "Star Of Science TV",
			creature = false,
			robot = true,
			path = "Volt",
			height = 7,
			dmgMult = 1.1,
			body = {
				metal = { 150, 110, 200 },
				eye = { 255, 240, 120 },
				suit = { 100, 60, 160 },
				trim = { 255, 210, 60 },
			},
			look = {
				gender = 1,
				build = 1,
				height = 5,
				skin = 2,
				hair = 18, -- white
				colors = { 12, 4, 18 }, -- violet, gold, white
				pieces = {
					suit = "Trench Coat",
					hands = "Tech Gloves",
					feet = "Armored Boots",
					visage = "Shiny Teeth", -- Roblox catalog face
					beard = "Styled Beard White", -- a Roblox catalog beard
				},
				hairless = true,
				tints = {},
				mats = {},
			},
		},
		-- The Stargazers' finale (Lane B, 2026-11-26): Rex Rockwell, Mister Meteor, the souvenir king who sells
		-- painted rocks as "real meteorites", in a star-spangled showman's jacket, a rock crest on a chain and a
		-- flaming meteor on the back. Over the Interceptor's flying frame, on the Space path (Pulse, its id).
		Meteor = {
			name = "Mister Meteor",
			title = "King Of Space Rocks",
			creature = false,
			robot = true,
			path = "Pulse",
			height = 7,
			dmgMult = 1.1,
			body = {
				metal = { 90, 80, 120 },
				eye = { 255, 160, 60 },
				suit = { 30, 40, 90 },
				trim = { 255, 140, 40 },
			},
			look = {
				gender = 1,
				build = 2,
				height = 5,
				skin = 1,
				hair = 16, -- brown
				colors = { 11, 3, 4 }, -- navy, orange, gold
				pieces = {
					suit = "Trench Coat",
					hands = "Tech Gloves",
					feet = "Armored Boots",
					visage = "Awkward", -- Roblox catalog face
					beard = "Brown Full Trimmed Beard", -- a Roblox catalog beard
					hair = "Brown Charmer Hair", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- The Rock Concert's finale (Lane B, 2026-11-26): Maxx Volume, the stadium promoter, in a black leather
		-- tour jacket with lightning-bolt studs, a VIP pass and dark glasses, and a giant speaker stack on the back.
		-- Over the Captain's frame (he runs his crew), on the Sound path.
		Volume = {
			name = "Maxx Volume",
			title = "The Promoter",
			creature = false,
			robot = true,
			path = "Sound",
			height = 7,
			dmgMult = 1.1,
			body = {
				metal = { 60, 60, 70 },
				eye = { 255, 60, 200 },
				suit = { 25, 25, 30 },
				trim = { 220, 220, 230 },
			},
			look = {
				gender = 1,
				build = 2,
				height = 5,
				skin = 2,
				hair = 12, -- violet
				colors = { 22, 14, 19 }, -- black, pink, silver
				pieces = {
					suit = "Trench Coat",
					hands = "Tech Gloves",
					feet = "Armored Boots",
					visage = "Beast Mode", -- Roblox catalog face
					hair = "Purple and Blue Male Hair Slick", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- The Kelp Forest's finale (Lane B, 2026-11-26): Admiral Dredge, the trawler king, in a navy admiral's
		-- coat with gold braid, a net slung over one shoulder and an anchor on the back, a black captain's beard.
		-- Over the Anchor's frame (he walks the seabed in his diving rig), on the Tide path.
		Dredge = {
			name = "Admiral Dredge",
			title = "The Trawler King",
			creature = false,
			robot = true,
			path = "Tide",
			height = 7,
			dmgMult = 1.1,
			body = {
				metal = { 70, 80, 100 },
				eye = { 255, 200, 60 },
				suit = { 30, 40, 90 },
				trim = { 230, 190, 80 },
			},
			look = {
				gender = 1,
				build = 3,
				height = 5,
				skin = 3,
				hairless = true,
				hair = 22, -- black (the beard)
				colors = { 11, 4, 18 }, -- navy, gold, white
				pieces = {
					suit = "Trench Coat",
					hands = "Tech Gloves",
					feet = "Armored Boots",
					beard = "Captain's Beard Black", -- a Roblox catalog beard
					visage = "Take Over the World", -- Roblox catalog face
				},
				tints = {},
				mats = {},
			},
		},
		-- The Seal Rescue's finale (Lane B, 2026-11-26): Duke Undertow, the resort tycoon, in a white linen blazer over
		-- a loud wave-print shirt, gold sunglasses and a gold wave crest on the back. Over the Interceptor's frame
		-- (he likes to strike fast and be gone), on the Tide path.
		Undertow = {
			name = "Duke Undertow",
			title = "The Resort Tycoon",
			creature = false,
			robot = true,
			path = "Tide",
			height = 7,
			dmgMult = 1.1,
			body = {
				metal = { 200, 200, 210 },
				eye = { 60, 200, 255 },
				suit = { 235, 235, 225 },
				trim = { 230, 190, 80 },
			},
			look = {
				gender = 1,
				build = 2,
				height = 5,
				skin = 2,
				hair = 22, -- black
				colors = { 18, 9, 4 }, -- white, sky, gold
				pieces = {
					suit = "Trench Coat",
					hands = "Tech Gloves",
					feet = "Armored Boots",
					visage = "Good Intentioned", -- Roblox catalog face
					hair = "Clean Shiny Spikes", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- The Corn Maze's finale (Lane B, 2026-11-26): Baron Von Husk, owner of Spooky Acres, in a long plum
		-- showman's coat with corn-husk fringe, a pumpkin crest and a jack-o'-lantern on the back. Over the
		-- Grappler's frame (he likes to grab and throw), on the Dark path.
		Husk = {
			name = "Baron Von Husk",
			title = "Lord Of Spooky Acres",
			creature = false,
			robot = true,
			path = "Dark",
			height = 7,
			dmgMult = 1.1,
			body = {
				metal = { 90, 70, 60 },
				eye = { 255, 150, 40 },
				suit = { 110, 40, 90 },
				trim = { 230, 200, 110 },
			},
			look = {
				gender = 1,
				build = 3,
				height = 5,
				skin = 1,
				hairless = true, -- under the top hat
				hair = 22, -- black (the moustache)
				colors = { 15, 3, 5 }, -- plum, orange, cream
				pieces = {
					suit = "Trench Coat",
					hands = "Tech Gloves",
					feet = "Armored Boots",
					hat = "Top Hat",
					beard = "Villain Moustache", -- a Roblox catalog beard
					visage = "Slickfang", -- Roblox catalog face
				},
				tints = {},
				mats = {},
			},
		},
		-- The Big Parade's finale (Lane B, 2026-11-26): Count Confetti, the party planner, in a sequinned violet tail
		-- coat spattered with confetti dots, a gold party-popper crest and a giant gift box bow on the back. Over
		-- the Captain's frame (he runs his crew), on the Light path.
		Confetti = {
			name = "Count Confetti",
			title = "The Party Planner",
			creature = false,
			robot = true,
			path = "Light",
			height = 7,
			dmgMult = 1.1,
			body = {
				metal = { 150, 120, 200 },
				eye = { 255, 230, 90 },
				suit = { 120, 70, 200 },
				trim = { 240, 200, 70 },
			},
			look = {
				gender = 1,
				build = 1,
				height = 5,
				skin = 1,
				hair = 12, -- violet
				colors = { 12, 4, 14 }, -- violet, gold, pink
				pieces = {
					suit = "Tuxedo",
					hands = "Tech Gloves",
					feet = "Armored Boots",
					visage = "Know-It-All Grin", -- Roblox catalog face
					hair = "Purple and Blue Male Hair Slick", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- The Puppet Show's finale (Lane B, 2026-11-26): Madame Marionette, the toy tycoon, in a plum velvet gown
		-- coat with gold cross-bar epaulettes, silver strings trailing from her gloves and a jointed wooden mask.
		-- Over the Interceptor's frame (quick, darting, like a puppet on strings), on the Mind path.
		Marionette = {
			name = "Madame Marionette",
			title = "The String Puller",
			creature = false,
			robot = true,
			path = "Mind",
			height = 7,
			dmgMult = 1.1,
			body = {
				metal = { 170, 120, 150 },
				eye = { 230, 200, 255 },
				suit = { 110, 40, 90 },
				trim = { 230, 190, 80 },
			},
			look = {
				gender = 2,
				build = 1,
				height = 5,
				skin = 2,
				hair = 22, -- black
				colors = { 15, 4, 19 }, -- plum, gold, silver
				pieces = {
					suit = "Tuxedo",
					hands = "Tech Gloves",
					feet = "Armored Boots",
					visage = "Sinister", -- Roblox catalog face
					hair = "Black Trendy Messy Buns", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- The Surf Contest's finale (Lane B, 2026-11-26): Wipeout Wade, the sore-loser champion, in a sun-faded
		-- orange wetsuit jacket covered in old contest patches, a cracked gold trophy crest and a snapped surfboard
		-- strapped to his back. Over the Grappler's frame (a big bully who barges through), on the Juggernaut path.
		Wade = {
			name = "Wipeout Wade",
			title = "The Sore Loser",
			creature = false,
			robot = true,
			path = "Juggernaut",
			height = 7,
			dmgMult = 1.1,
			body = {
				metal = { 200, 140, 90 },
				eye = { 255, 200, 80 },
				suit = { 230, 120, 40 },
				trim = { 40, 160, 200 },
			},
			look = {
				gender = 1,
				build = 3,
				height = 5,
				skin = 3,
				hair = 4, -- gold
				colors = { 3, 8, 4 }, -- orange, teal, gold
				pieces = {
					suit = "Tuxedo",
					hands = "Tech Gloves",
					feet = "Armored Boots",
					visage = "Meanie", -- Roblox catalog face
					hair = "Blonde Spiked Hair", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- The Night Market's finale (Lane B, 2026-11-26): Franchise Frank, the fast-food tycoon, in a mustard-yellow
		-- suit jacket with a red ketchup-drip trim, a giant gold burger crest and a flashing OPEN sign on his back.
		-- Over the Anchor's frame (a heavy who plants and won't budge), on the Earth path.
		Frank = {
			name = "Franchise Frank",
			title = "The Franchise King",
			creature = false,
			robot = true,
			path = "Earth",
			height = 7,
			dmgMult = 1.1,
			body = {
				metal = { 200, 170, 90 },
				eye = { 255, 90, 60 },
				suit = { 230, 190, 50 },
				trim = { 200, 40, 40 },
			},
			look = {
				gender = 1,
				build = 3,
				height = 4,
				skin = 2,
				hair = 9, -- brown
				colors = { 4, 2, 19 }, -- gold, red, silver
				pieces = {
					suit = "Tuxedo",
					hands = "Tech Gloves",
					feet = "Armored Boots",
					visage = "Shiny Teeth", -- Roblox catalog face
					hair = "Hair Base In Brown", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- The Glass Sub's finale (Lane B, 2026-11-27): Bilgewater Bram, the sacked sub engineer, in a rust-orange
		-- diving coverall with brass rivets, a dented brass porthole on the chest, a wrench belt and a treasure map
		-- rolled in a tube on his back. Over the Anchor's frame (a heavy diver who plants on the seabed), on the
		-- Magnetism path (he pulls scrap and treasure alike).
		Bram = {
			name = "Bilgewater Bram",
			title = "The Treasure Tinkerer",
			creature = false,
			robot = true,
			path = "Magnet",
			height = 7,
			dmgMult = 1.1,
			body = {
				metal = { 150, 110, 70 },
				eye = { 120, 255, 200 },
				suit = { 200, 100, 40 },
				trim = { 210, 170, 80 },
			},
			look = {
				gender = 1,
				build = 3,
				height = 5,
				skin = 2,
				hairless = true,
				hair = 16, -- brown (the beard)
				colors = { 17, 4, 16 }, -- orange, gold, brown
				pieces = {
					suit = "Tuxedo",
					hands = "Tech Gloves",
					feet = "Armored Boots",
					beard = "Brown Full Trimmed Beard", -- a Roblox catalog beard
					visage = "Beast Mode", -- Roblox catalog face
				},
				tints = {},
				mats = {},
			},
		},
		-- The Sheep Show's finale (Lane B, 2026-11-27): Madame Mohair, the knitwear designer, in a towering pink
		-- knitted gown with cable stitches, a ball-of-yarn brooch, giant knitting needles crossed on her back and
		-- striped knitted tights. Over the Interceptor's frame (quick, she darts in and out), on the Nature path.
		Mohair = {
			name = "Madame Mohair",
			title = "The Knitwear Queen",
			creature = false,
			robot = true,
			path = "Nature",
			height = 7,
			dmgMult = 1.1,
			body = {
				metal = { 220, 170, 190 },
				eye = { 255, 120, 200 },
				suit = { 240, 130, 180 },
				trim = { 250, 240, 220 },
			},
			look = {
				gender = 2,
				build = 2,
				height = 5,
				skin = 2,
				hair = 4, -- gold
				colors = { 11, 18, 4 }, -- pink, white, gold
				pieces = {
					suit = "Tuxedo",
					hands = "Tech Gloves",
					feet = "Armored Boots",
					visage = "Sinister", -- Roblox catalog face
					hair = "Blonde Curly Celebrity Hair", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- The Monster Truck Rally's finale (Lane B, 2026-11-27): Lugnut Lou, the demolition derby boss, in a
		-- black and yellow hazard-striped racing suit covered in sponsor patches of his own face, a giant lug nut
		-- medallion, a dented crash helmet painted on the back and checkered racing trousers. Over the Captain's frame
		-- (a brawler who shouts orders), on the Fire path.
		Lugnut = {
			name = "Lugnut Lou",
			title = "The Derby Boss",
			creature = false,
			robot = true,
			path = "Fire",
			height = 7,
			dmgMult = 1.1,
			body = {
				metal = { 120, 120, 128 },
				eye = { 255, 200, 40 },
				suit = { 30, 30, 34 },
				trim = { 250, 210, 40 },
			},
			look = {
				gender = 1,
				build = 3,
				height = 5,
				skin = 3,
				hair = 1, -- black
				colors = { 1, 4, 19 }, -- black, gold, silver
				pieces = {
					suit = "Tuxedo",
					hands = "Tech Gloves",
					feet = "Armored Boots",
					visage = "Meanie", -- Roblox catalog face
					hair = "Clean Shiny Spikes", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- The Ice Rink's finale (Lane B, 2026-11-27): Slush Sullivan, the heater salesman, in a flame-orange sales
		-- suit with a sweat-stained collar, a row of thermometers clipped to his chest pocket, a big red SUNDOME
		-- sun badge on the back with heat waves round it and tan trousers. Over the Grappler's frame (he grabs and
		-- squeezes), on the Fire path.
		Slush = {
			name = "Slush Sullivan",
			title = "The Heatwave Man",
			creature = false,
			robot = true,
			path = "Fire",
			height = 7,
			dmgMult = 1.1,
			body = {
				metal = { 200, 120, 60 },
				eye = { 255, 120, 40 },
				suit = { 240, 120, 40 },
				trim = { 210, 60, 40 },
			},
			look = {
				gender = 1,
				build = 3,
				height = 4,
				skin = 2,
				hair = 16, -- brown
				colors = { 17, 2, 16 }, -- orange, red, brown
				pieces = {
					suit = "Tuxedo",
					hands = "Tech Gloves",
					feet = "Armored Boots",
					visage = "Good Intentioned", -- Roblox catalog face
					hair = "Hair Base In Brown", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- The Pearl Farm's finale (Lane B, 2026-11-27): Percival Pearl-Eye, the jewel thief, in a midnight-blue
		-- velvet diving tailcoat with pearl buttons, a monocle-shaped porthole on the chest, ropes of stolen pearls
		-- across the back and striped silk trousers. Over the Anchor's frame (a heavy diver who plants on the seabed),
		-- on the Light path (pearls that flash).
		Percival = {
			name = "Percival Pearl-Eye",
			title = "The Pearl Thief",
			creature = false,
			robot = true,
			path = "Light",
			height = 7,
			dmgMult = 1.1,
			body = {
				metal = { 210, 210, 220 },
				eye = { 240, 240, 255 },
				suit = { 30, 30, 80 },
				trim = { 240, 236, 220 },
			},
			look = {
				gender = 1,
				build = 2,
				height = 5,
				skin = 1,
				hair = 18, -- white
				colors = { 9, 18, 4 }, -- navy, white, gold
				pieces = {
					suit = "Tuxedo",
					hands = "Tech Gloves",
					feet = "Armored Boots",
					visage = "Slickfang", -- Roblox catalog face
					hair = "Purple and Blue Male Hair Slick", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- The Pony Rescue's finale (Lane B, 2026-11-27): Bronco Bixby, the rodeo crook, in a gaudy purple rodeo shirt
		-- with silver fringe, rhinestone stars, a huge belt buckle shaped like a horseshoe, a lasso coiled on the back
		-- and black chaps over his jeans. Over the Captain's frame (he barks orders at his robot wranglers), on the
		-- Earth path.
		Bixby = {
			name = "Bronco Bixby",
			title = "The Rodeo Crook",
			creature = false,
			robot = true,
			path = "Earth",
			height = 7,
			dmgMult = 1.1,
			body = {
				metal = { 170, 140, 100 },
				eye = { 255, 220, 120 },
				suit = { 110, 50, 150 },
				trim = { 220, 220, 230 },
			},
			look = {
				gender = 1,
				build = 3,
				height = 5,
				skin = 3,
				hair = 16, -- brown
				colors = { 14, 19, 16 }, -- purple, silver, brown
				pieces = {
					suit = "Tuxedo",
					hands = "Tech Gloves",
					feet = "Armored Boots",
					visage = "Sinister", -- Roblox catalog face
					beard = "Fancy Moustache", -- a Roblox catalog moustache
					hair = "Brown Charmer Hair", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- The Climbing Club's finale (Lane B, 2026-11-27): Granite Gorman, the gym tycoon, in a glossy black and gold
		-- tracksuit with his own mountain logo on the chest and back, a gold whistle, a stopwatch on a lanyard and gold
		-- stripes down the trousers. Over the Interceptor's frame (quick, a climber himself once), on the Volt path.
		Gorman = {
			name = "Granite Gorman",
			title = "The Gym Tycoon",
			creature = false,
			robot = true,
			path = "Volt",
			height = 7,
			dmgMult = 1.1,
			body = {
				metal = { 140, 140, 150 },
				eye = { 255, 210, 60 },
				suit = { 25, 25, 30 },
				trim = { 230, 190, 60 },
			},
			look = {
				gender = 1,
				build = 2,
				height = 5,
				skin = 2,
				hair = 1, -- black
				colors = { 1, 4, 18 }, -- black, gold, white
				pieces = {
					suit = "Tuxedo",
					hands = "Tech Gloves",
					feet = "Armored Boots",
					visage = "Slickfang", -- Roblox catalog face
					beard = "Short Goatee", -- a Roblox catalog beard
					hair = "Clean Shiny Spikes", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- The Carousel's finale (Lane B, 2026-11-27): Silas Sterling, the auctioneer, in a mustard-check three-piece
		-- suit with a red bow tie, a gold pocket watch, a LOT tag on his lapel and a big gold gavel on his back. Over
		-- the Captain's frame (he gives the orders), on the Sound path (an auctioneer's voice: "going, going, gone").
		Sterling = {
			name = "Silas Sterling",
			title = "The Auctioneer",
			creature = false,
			robot = true,
			path = "Sound",
			height = 7,
			dmgMult = 1.1,
			body = {
				metal = { 180, 150, 90 },
				eye = { 255, 200, 90 },
				suit = { 196, 150, 60 },
				trim = { 190, 30, 40 },
			},
			look = {
				gender = 1,
				build = 2,
				height = 5,
				skin = 2,
				hair = 16, -- brown
				colors = { 4, 16, 1 }, -- gold, brown, red
				pieces = {
					suit = "Tuxedo",
					hands = "Tech Gloves",
					feet = "Armored Boots",
					visage = "Take Over the World", -- Roblox catalog face (the dealer's smirk)
					beard = "Villain Moustache", -- a Roblox catalog moustache
					hair = "Brown Charmer Hair", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- The Wishing Fountain's finale (Lane B, 2026-11-27): Mortimer Mint, the coin collector, in a bottle-green
		-- velvet frock coat with gold coin buttons, a sash of gold coins, a jeweller's loupe on a chain and a giant gold
		-- coin on his back. Over the Grappler's frame (heavy with coins), on the Magnetism path (he pulls in metal).
		Mint = {
			name = "Mortimer Mint",
			title = "The Coin Collector",
			creature = false,
			robot = true,
			path = "Magnet",
			height = 7,
			dmgMult = 1.1,
			body = {
				metal = { 200, 170, 90 },
				eye = { 255, 220, 100 },
				suit = { 30, 80, 60 },
				trim = { 230, 190, 60 },
			},
			look = {
				gender = 1,
				build = 3,
				height = 4,
				skin = 1,
				hair = 18, -- white
				colors = { 7, 4, 18 }, -- green, gold, white
				pieces = {
					suit = "Tuxedo",
					hands = "Tech Gloves",
					feet = "Armored Boots",
					visage = "Check It", -- Roblox catalog face (the smug collector)
					beard = "Gentleman's White Moustache", -- a Roblox catalog moustache
				},
				hairless = true, -- bald and shiny as a new coin
				tints = {},
				mats = {},
			},
		},
		-- The Summer Concert's finale (Lane B, 2026-11-27): Prudence Prim, the Noise Warden, owner of Prim Towers beside
		-- the park, in a lilac skirt suit with a pearl necklace, a silver ear trumpet on a chain and a giant crossed-out
		-- music note on the back. Over the Null Sentinel's frame, on the Frost path (she wants the park frozen silent).
		Prim = {
			name = "Prudence Prim",
			title = "The Noise Warden",
			creature = false,
			robot = true,
			path = "Frost",
			height = 7,
			dmgMult = 1.1,
			body = {
				metal = { 200, 190, 220 },
				eye = { 170, 230, 255 },
				suit = { 170, 140, 200 },
				trim = { 245, 245, 250 },
			},
			look = {
				gender = 2,
				build = 1,
				height = 5,
				skin = 1,
				hair = 18, -- platinum
				colors = { 12, 18, 9 }, -- violet, white, light blue
				pieces = {
					suit = "Tuxedo",
					hands = "Tech Gloves",
					feet = "Armored Boots",
					visage = "Mildly Irritated Face", -- Roblox catalog face
					hair = "Platinum Blonde Bundles", -- Roblox catalog hair: a tight bun
				},
				tints = {},
				mats = {},
			},
		},
		-- The Chess Tables' finale (Lane B, 2026-11-27): Lionel Gambit, the Grandmaster, the park's chess champion who
		-- cheats to keep his title, in a black-and-white checked waistcoat over a white shirt, a gold king on a chain and
		-- a giant chessboard knight on the back. Over the Interceptor's frame, on the Mind path (he reads every move).
		Gambit = {
			name = "Lionel Gambit",
			title = "The Grandmaster",
			creature = false,
			robot = true,
			path = "Mind",
			height = 7,
			dmgMult = 1.1,
			body = {
				metal = { 230, 230, 235 },
				eye = { 255, 220, 100 },
				suit = { 30, 30, 36 },
				trim = { 240, 240, 245 },
			},
			look = {
				gender = 1,
				build = 1,
				height = 5,
				skin = 3,
				hair = 22, -- black
				colors = { 22, 18, 4 }, -- black, white, gold
				pieces = {
					suit = "Tuxedo",
					hands = "Tech Gloves",
					feet = "Armored Boots",
					visage = "Sinister", -- Roblox catalog face
					hair = "Purple and Blue Male Hair Slick", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- Fan Mail's finale (Vigil only, 2026-11-22): Rex Archer, the Superfan, your fan club's vice president, in a
		-- knock-off of a hero's suit with a cape too long for him and a grin for the cameras. The suit and brain are
		-- Redline's (a fast Fire racer: he does everything for the show), as a machine that sparks apart.
		Superfan = {
			name = "The Superfan",
			title = "Your Number One Fan",
			creature = false,
			body = {
				metal = { 170, 175, 190 },
				eye = { 255, 220, 90 },
				suit = { 40, 110, 220 },
				trim = { 255, 210, 60 },
			},
			look = {
				gender = 1,
				build = 1, -- Slim: the suit's build (Redline's lean racer)
				height = 4,
				skin = 3,
				hair = 7, -- blonde
				colors = { 10, 4, 18 }, -- blue, gold, white
				pieces = {
					suit = "Rookie Suit",
					back = "Long Cape",
					head = "Masquerade",
					hands = "Gloves",
					feet = "Boots",
					belt = "Utility Belt",
					emblem = "Star",
					visage = "Shiny Teeth", -- Roblox catalog face: the camera grin
					hair = "Clean Shiny Spikes", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- The Ghost Ferry's finale (Vigil only, 2026-11-22): the Wrecker, third of a family of wreckers who light a
		-- false beacon on the rocks and loot the ships that run aground. A salvage coat over a diver's rig. The
		-- suit and brain are Captain Brine's (the heavy diving rig), as a machine that sparks apart.
		Wrecker = {
			name = "The Wrecker",
			title = "He Lights The Wrong Way Home",
			creature = false,
			body = {
				metal = { 120, 110, 95 },
				eye = { 255, 160, 60 },
				suit = { 60, 70, 60 },
				trim = { 180, 120, 40 },
			},
			look = {
				gender = 1,
				build = 3, -- Heavy: the suit's build (Captain Brine's diving rig)
				height = 4,
				skin = 3,
				hair = 22, -- black
				colors = { 29, 27, 22 }, -- olive, bronze, black
				pieces = {
					suit = "Wetsuit",
					back = "Field Coat",
					hands = "Work Gloves",
					feet = "Tall Boots",
					belt = "Tool Belt",
					shoulders = "Shell Pads",
					beard = "Villain Moustache", -- a Roblox catalog moustache (2026-11-22)
					visage = "Bad News Face", -- Roblox catalog face
					hair = "Black Messy Hairstyle", -- Roblox catalog hair
				},
				tints = {},
				mats = { shoulders = "Metal" },
			},
		},
		-- Showstopper's finale (Syndicate only, 2026-11-22): Glitterbomb, the glamorous villain who steals every
		-- headline, really an undercover Vigil agent. A sequinned stage suit, a mask and a short cape. The suit and
		-- brain are Masque-a-Rade's (a Shadow floater: smoke and mirrors), as a machine that sparks apart.
		Glitterbomb = {
			name = "Glitterbomb",
			title = "She Steals The Show",
			creature = false,
			body = {
				metal = { 200, 190, 220 },
				eye = { 255, 120, 220 },
				suit = { 240, 110, 190 },
				trim = { 255, 230, 120 },
			},
			look = {
				gender = 2,
				build = 2, -- Normal: the suit's build (Masque-a-Rade's frame)
				height = 3,
				skin = 5,
				hair = 13, -- lilac
				colors = { 36, 4, 18 }, -- hot pink, gold, white
				pieces = {
					suit = "Opening Night Suit",
					back = "Short Cape",
					head = "Masquerade",
					hands = "Gloves",
					feet = "Tall Boots",
					ears = "Gem Studs",
					visage = "Winky", -- Roblox catalog face
					hair = "Lavender Updo", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- The Scoop's finale (the reporter's line): the Censor, a man in a black tuxedo and a long black cape with
		-- a mono visor like a black bar over his eyes. The suit and brain are Masque-a-Rade's (a Shadow floater:
		-- his darkness is the Censor's blackouts), as a machine that sparks apart.
		Censor = {
			name = "The Censor",
			title = "He Decides What You See",
			creature = false,
			body = {
				metal = { 60, 60, 70 },
				eye = { 240, 240, 250 },
				suit = { 24, 24, 28 },
				trim = { 200, 200, 210 },
			},
			look = {
				gender = 1,
				build = 2, -- Normal: the suit's build (Masque-a-Rade's frame)
				height = 4,
				skin = 9,
				hair = 22, -- black
				colors = { 22, 18, 20 }, -- black, white, grey
				pieces = {
					suit = "Tuxedo",
					back = "Long Cape",
					head = "Mono Visor",
					hands = "Gloves",
					feet = "Loafers",
					neck = "High Collar",
					visage = "Chill", -- Roblox catalog face (picked for the character, 2026-11-19)
					hair = "Black Celebrity Gamer Hair", -- Roblox catalog hair
				},
				tints = { head = { 22, 22, 0 }, back = { 22, 20, 0 } }, -- an all-black visor (the bar), a black cape
				mats = {},
			},
		},
		-- The origin lines' finale villains (lore step 11): none needs a robot type of its own.
		-- The Ashgrove Test (Lab): Doctor Holloway in his shielded lab rig, a silver-haired director in a lab coat
		-- with steel plates, a gear rig on his back and a visor. No Spark of his own: the rig is the Warden's
		-- (`robot`: its guard brain, front shield and health), in the Light path's look, damage into the band.
		Holloway = {
			name = "Doctor Holloway",
			title = "Director of Ashgrove Labs",
			creature = false,
			robot = true,
			path = "Light",
			height = 7,
			dmgMult = 1.4,
			body = {
				metal = { 200, 205, 215 },
				eye = { 80, 255, 255 },
				suit = { 245, 245, 245 },
				trim = { 70, 60, 160 },
			},
			look = {
				gender = 1,
				build = 3, -- Heavy: the Warden's frame
				height = 4,
				skin = 2,
				hair = 19, -- silver
				colors = { 18, 34, 46 }, -- white, indigo, cyan glow
				pieces = {
					suit = "Lab Coat",
					shoulders = "Layered Plates",
					hands = "Tech Gloves",
					backpack = "Cog Rig",
					head = "Mono Visor",
					feet = "Armored Boots",
					visage = "Err...", -- Roblox catalog face (picked for the character, 2026-11-19)
					hair = "Cool Boy Hair", -- Roblox catalog hair
				},
				tints = {},
				mats = { shoulders = "Metal", backpack = "Metal" },
			},
		},
		-- Starblood Calling (Alien): the Voidhound, an ancient hunting machine from the stars in a starfield shell,
		-- an antenna helm, a one-eyed visor and a meteor cape. Over the Captain (`robot`: it hangs back and
		-- rallies its drones), in the Pulse path's look, damage into the band.
		Voidhound = {
			name = "The Voidhound",
			title = "Hunter from the Stars",
			creature = false,
			robot = true,
			path = "Pulse",
			height = 8,
			dmgMult = 1.1,
			body = {
				metal = { 70, 60, 110 },
				eye = { 190, 90, 255 },
				suit = { 40, 44, 60 },
				trim = { 190, 90, 255 },
			},
			look = {
				gender = 1,
				build = 2, -- Normal: the Captain's frame
				height = 5,
				skin = 26, -- the Metal skin: a machine all through
				hair = 22,
				colors = { 35, 44, 48 }, -- deep purple, midnight, ultraviolet
				pieces = {
					suit = "Starfield Suit",
					head = "Antenna Helm",
					eyes = "Cyclops Visor",
					back = "Meteor Cape",
					shoulders = "Crystal Shards",
					hands = "Talon Gloves",
					feet = "Hover Boots",
					visage = "Blizzard Beast Mode", -- Roblox catalog face (picked for the character, 2026-11-19)
				},
				hairless = true, -- no catalog hair: a machine under its antenna helm
				tints = {},
				mats = { suit = "Metal" },
			},
		},
		-- The Last Owner (Magic): Morrow the Mirage, a jealous old stage illusionist in a tuxedo, a high-collared
		-- cape, a top hat and a masquerade mask, in Madame Masque-a-rade's powered suit of mirrors and wires.
		Morrow = {
			name = "Morrow the Mirage",
			title = "The Jealous Illusionist",
			creature = false,
			body = {
				metal = { 175, 180, 190 },
				eye = { 190, 110, 240 },
				suit = { 24, 24, 28 },
				trim = { 120, 80, 220 },
			},
			look = {
				gender = 1,
				build = 2, -- Normal: the suit's build
				height = 4,
				skin = 9,
				hair = 22, -- black
				colors = { 22, 12, 19 }, -- black, violet, silver
				pieces = {
					suit = "Tuxedo",
					back = "High Collar Cape",
					hat = "Top Hat",
					head = "Masquerade",
					hands = "Gloves",
					beard = "Fancy Moustache", -- a Roblox catalog beard (gap-villains, 2026-11-19)
					eyes = "Violet Glow",
					visage = "Slickfang", -- Roblox catalog face (picked for the character, 2026-11-19)
					hair = "Long Straight Hair (Black)", -- Roblox catalog hair
				},
				tints = { back = { 22, 12, 0 } }, -- a black cape lined in violet
				mats = {},
			},
		},
		-- Suit Recall (Tech): Clawback, the repo king, a big man in a hooked exo frame with iron gauntlets, a
		-- ball cap and a rack of gears on his back. Over the Grappler (`robot`: its hook pulls a hero in), in the
		-- Gadgeteer path's look, damage into the band.
		Clawback = {
			name = "Clawback",
			title = "The Repo King",
			creature = false,
			robot = true,
			path = "Gadgeteer",
			height = 8,
			dmgMult = 1.1,
			body = {
				metal = { 110, 115, 125 },
				eye = { 255, 140, 40 },
				suit = { 230, 190, 60 },
				trim = { 55, 58, 66 },
			},
			look = {
				gender = 1,
				build = 3, -- Heavy: the Grappler's frame
				height = 5,
				skin = 4,
				hair = 39, -- chocolate
				colors = { 28, 21, 3 }, -- mustard, charcoal, orange
				pieces = {
					suit = "Exo Frame",
					hat = "Ball Cap",
					hands = "Armored Gauntlets",
					belt = "Tool Belt",
					shoulders = "Gear Pads",
					backpack = "Gear Rack",
					beard = "Full Black Trimmed Beard", -- a Roblox catalog beard (gap-villains, 2026-11-19)
					feet = "Armored Boots",
					visage = "Meanie", -- Roblox catalog face (picked for the character, 2026-11-19)
				},
				hairless = true, -- no catalog hair: bald under his ball cap
				tints = {},
				mats = { hands = "Metal" },
			},
		},
		-- The Taken Master (Training): Gale, Master Hoshi's angriest old student, lean and fast in a fighter's
		-- sash, a headband, fighter's wraps and a long wind scarf. His Spark never woke, so he wears Redline's
		-- powered racing suit (its dashes and speed) as a speed rig.
		Gale = {
			name = "Gale",
			title = "The Master's Fallen Student",
			creature = false,
			body = {
				metal = { 85, 95, 110 },
				eye = { 80, 255, 255 },
				suit = { 24, 24, 28 },
				trim = { 40, 190, 170 },
			},
			look = {
				gender = 1,
				build = 1, -- Slim: the suit's build (Redline's lean racer)
				height = 3,
				skin = 3,
				hair = 21, -- charcoal
				colors = { 8, 18, 22 }, -- teal, white, black
				pieces = {
					suit = "Sash Fighter",
					hat = "Hachimaki",
					hands = "Fighter Wraps",
					legs = "Hakama",
					back = "Wind Scarf",
					eyes = "Ice Blades",
					feet = "Tabi Boots",
					visage = "ROAR", -- Roblox catalog face (picked for the character, 2026-11-19)
					hair = "Black Messy Hairstyle", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
	},

	-- Who gives chains: a person on the R15 rig at an anchor ("plaza", "hq", a Config.City district, or "site"
	-- with `site`: a row in sites) plus an offset; also a guide speaker (GuideHud lines). `look` (optional): a
	-- fixed hero look from earnable creator pieces (Shared.FakeRules.lookFrom, validated by CreatorRules) drawn
	-- by LookKit; without one, plain colours (PLACEHOLDER ART until the art pass). Lore step 11, the character
	-- lines: `relay` (true, a "radio" giver with no look) is a voice heard through a relay box SideQuestService
	-- draws instead of a person (Patch); `none` (optional, a fixed line or one per side) is what this giver says
	-- instead of the shared `none` line when it has nothing for the hero (Vanta to a Vigil hero).
	givers = {
		-- The Hero Academy's giver: the academy's grumpy night janitor, who found the stairs nobody uses. He wants
		-- the kids safe (the Vigil) and his three years of back pay out of Halo's vault (the Dread Syndicate).
		Gus = {
			name = "JANITOR GUS",
			anchor = "site",
			site = "Academy",
			color = { 120, 170, 210 },
			style = "person",
			blip = "guideLodestar",
			portrait = {
				bg = { 40, 58, 80 },
				skin = { 200, 150, 110 },
				hair = { 190, 190, 196 },
				shape = "messy",
				extras = { "cap", "beard" },
			},
			look = {
				gender = 1,
				build = 3,
				height = 3,
				skin = 4,
				hair = 19, -- silver
				colors = { 10, 19, 47 }, -- blue, silver, yellow
				pieces = {
					shirt = "Flannel Shirt",
					pants = "Cargo Trousers",
					beard = "Styled Beard Brown", -- a Roblox catalog beard (gap-villains, 2026-11-19)
					hat = "Ball Cap",
					belt = "Utility Belt",
					feet = "Boots",
					visage = "Err...", -- Roblox catalog face (picked for the character, 2026-11-19)
				},
				hairless = true, -- no catalog hair: bald under his ball cap
				tints = {},
				mats = {},
			},
		},
		-- The Gala Heist's giver: the gala's valet, who parks the racers' cars too, so he has seen the masks and
		-- the getaway roofs. He wants the crew stopped before someone gets hurt (the Vigil), or a cut of the
		-- take for his tips (the Dread Syndicate).
		Benny = {
			name = "VALET BENNY",
			anchor = "site",
			site = "Gala",
			color = { 200, 40, 60 },
			style = "person",
			blip = "guideLodestar",
			portrait = {
				bg = { 90, 24, 36 },
				skin = { 160, 105, 70 },
				hair = { 30, 26, 24 },
				shape = "slick",
				extras = { "tie" },
			},
			look = {
				gender = 1,
				build = 2,
				height = 3,
				skin = 5,
				hair = 22, -- black
				colors = { 2, 4, 18 }, -- crimson, gold, white
				pieces = {
					shirt = "Blazer and Tie",
					pants = "Slacks",
					feet = "Boots",
					hands = "Gloves",
					visage = "Awkward", -- Roblox catalog face (picked for the character, 2026-11-19)
					hair = "Black Short Parted Hair", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- Wind-Up Lane's giver: Scoops, who drives the Suburbs' ice cream truck and parks outside Tick-Tock Toys every
		-- afternoon. She knows every kid on the street and has seen the toys walk. She wants the kids safe (the
		-- Vigil), or a cut of the Toymaker's gold clockwork with her truck as the getaway (the Dread Syndicate).
		Scoops = {
			name = "SCOOPS",
			anchor = "site",
			site = "ToyShop",
			color = { 240, 110, 190 },
			style = "person",
			blip = "guideInsider",
			portrait = {
				bg = { 90, 40, 70 },
				skin = { 160, 105, 70 },
				hair = { 80, 50, 30 },
				shape = "messy",
				extras = { "cap" },
			},
			look = {
				gender = 2,
				build = 2,
				height = 3,
				skin = 5,
				hair = 39, -- chocolate
				colors = { 14, 31, 18 }, -- pink, mint, white
				pieces = {
					shirt = "Polo",
					pants = "Chinos",
					hat = "Ball Cap",
					neck = "Kerchief",
					feet = "Boots",
					visage = "Laughing Fun", -- Roblox catalog face (picked for the character, 2026-11-19)
					hair = "Red Long Hair", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- The Harvest King's giver (chain 4, Farmland): the Harvest King's neighbour, whose corn field and tractor
		-- the beast ate. She wants the farms safe (the Vigil), or the King ruined and his seed vault emptied, she
		-- doesn't much care by whom (the Dread Syndicate).
		Dot = {
			name = "FARMER DOT",
			anchor = "site",
			site = "Homestead",
			color = { 120, 170, 70 },
			style = "person",
			blip = "guideLodestar",
			portrait = {
				bg = { 50, 80, 40 },
				skin = { 224, 172, 130 },
				hair = { 80, 50, 30 },
				shape = "messy",
				extras = { "strawhat" },
			},
			look = {
				gender = 2,
				build = 2,
				height = 3,
				skin = 3,
				hair = 39, -- chocolate
				colors = { 29, 16, 5 }, -- olive, brown, cream
				pieces = {
					shirt = "Flannel Shirt",
					pants = "Denim Jeans",
					hat = "Wide Brim",
					neck = "Kerchief",
					hands = "Work Gloves",
					feet = "Boots",
					visage = "Freckled Grin", -- Roblox catalog face (picked for the character, 2026-11-19)
					hair = "Braided Ponytail Redhead", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- The Salt Dogs' giver: Skipper Nell, who has run the Gull Point ferry for forty years. Captain Brine's crew
		-- raided her ferry and carried off her deckhand grandson Finn. She wants Finn home and the ghost ship
		-- stopped (the Vigil), or Brine's treasure split two ways with her ferry as the getaway boat (the Dread
		-- Syndicate).
		Nell = {
			name = "SKIPPER NELL",
			anchor = "site",
			site = "GullPier",
			color = { 90, 170, 220 },
			style = "person",
			blip = "guideInsider",
			portrait = {
				bg = { 30, 60, 90 },
				skin = { 198, 140, 100 },
				hair = { 225, 225, 230 },
				shape = "slick",
				extras = { "cap", "scar" },
			},
			look = {
				gender = 2,
				build = 2,
				height = 2,
				skin = 4,
				hair = 40, -- bone white
				colors = { 11, 18, 1 }, -- navy, white, red
				pieces = {
					shirt = "Knit Sweater",
					pants = "Cargo Trousers",
					hat = "Beanie",
					neck = "Whistle",
					back = "Field Coat",
					feet = "Boots",
					visage = "Happy D", -- Roblox catalog face (picked for the character, 2026-11-19)
					hair = "Blonde Royal Braid", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- The Sunken City's giver: Doc Pearl, the marine biologist who runs the Reef Station on the Coral Shelf. She
		-- heard the reef hum, then saw Velmara's lights come on. She wants the coast safe and the guardian
		-- stopped (the Vigil), or she will trade her maps of the drowned city's vaults for a cut of its gold to
		-- fund her station (the Dread Syndicate). She stands on the sea floor in her dive gear.
		Pearl = {
			name = "DOC PEARL",
			anchor = "site",
			site = "ReefStation",
			color = { 60, 200, 220 },
			style = "person",
			blip = "guideInsider",
			portrait = {
				bg = { 20, 70, 100 },
				skin = { 120, 80, 55 },
				hair = { 30, 26, 24 },
				shape = "messy",
				extras = { "goggles" },
			},
			look = {
				gender = 2,
				build = 2,
				height = 3,
				skin = 6,
				hair = 22, -- black
				colors = { 8, 26, 18 }, -- teal, peach, white
				pieces = {
					suit = "Wetsuit",
					hat = "Flight Goggles",
					backpack = "Air Tanks",
					feet = "Flippers",
					hands = "Gloves",
					visage = "Anime Surprise", -- Roblox catalog face (picked for the character, 2026-11-19)
					hair = "Lush Wavy Hair (Blonde)", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- PLACEHOLDER (Dev only): the framework sample's giver
		-- The Pit's giver (chain 6, the Old Quarry): Brick, the Pit's old champion, who would not throw a fight
		-- and now walks the quarry at night as its watchman. He wants the young fighters out and the Pit shut (the
		-- Vigil), or every purse the Pitboss cheated him out of back from the family's vault (the Dread Syndicate).
		Brick = {
			name = "BRICK",
			anchor = "site",
			site = "QuarryGate",
			color = { 200, 70, 60 },
			style = "person",
			blip = "guideLodestar",
			portrait = {
				bg = { 60, 62, 70 },
				skin = { 120, 78, 52 },
				hair = { 175, 180, 190 },
				shape = "messy",
				extras = { "beard", "bandage" },
			},
			look = {
				gender = 1,
				build = 3,
				height = 4,
				skin = 6,
				hair = 19, -- silver
				colors = { 43, 1, 18 }, -- slate, red, white
				pieces = {
					shirt = "Tank",
					pants = "Track Bottoms",
					beard = "Full Black Trimmed Beard", -- a Roblox catalog beard (gap-villains, 2026-11-19)
					hat = "Beanie",
					hands = "Hand Wraps",
					neck = "Whistle",
					feet = "High Tops",
					visage = "Tired Face", -- Roblox catalog face (picked for the character, 2026-11-19)
				},
				hairless = true, -- no catalog hair: a shaved head under his beanie
				tints = {},
				mats = {},
			},
		},
		-- The Last Partner's giver (Lodestar's line): Lodestar himself, in his booth at the Night Owl diner, in his
		-- fixed look (Config.Story.opening.lodestar.look; tested to match) and his guide portrait. His partner of
		-- twelve years, Vesper, died in the harbour fire last winter; last month she came back, famous, and
		-- doesn't know his name. He wants the stranger unmasked (the Vigil), or will pay a Syndicate crook with
		-- everything in her penthouse to do it (the Dread Syndicate).
		LodestarGiver = {
			name = "LODESTAR",
			anchor = "site",
			site = "NightOwl",
			-- (2026-11-22) only seen by heroes whose Lodestar still lives (before The Core); after, NightOwlRelay
			story = { who = "lodestar", shown = "alive" },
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
		-- Finding Lark's giver (Patch's line): Patch is a voice on the radio, so his giver is a relay box he wired
		-- to a lamp post outside his sister's old flat (`relay`: SideQuestService draws the box in its Blender look, Art.SiteProps RelayPost/RelayBox/RelayAerial).
		-- His big sister Lark, a flier, raised him alone until a Spark catcher's net van took her a year ago.
		-- The Last Partner after Lodestar is gone (missions lane 2026-11-22; Act 3's The Core): Patch's relay box on
		-- Lodestar's booth at the Night Owl, two cold coffees beside it. Patch is radio only, as in Finding Lark, and
		-- finishes his old friend's last case (the chain's `gone` overlay). Seen only by heroes past The Core.
		NightOwlRelay = {
			name = "PATCH'S RELAY",
			anchor = "site",
			site = "NightOwl",
			dx = 4, -- beside the booth's door, where Lodestar used to stand
			story = { who = "lodestar", shown = "gone" },
			color = { 150, 190, 255 },
			style = "radio",
			relay = true,
			blip = "radio",
			portrait = {
				bg = { 18, 60, 72 },
				skin = { 241, 194, 160 },
				hair = { 120, 78, 40 },
				shape = "messy",
				extras = { "cap", "headset" },
			},
		},
		PatchRelay = {
			name = "PATCH'S RELAY",
			anchor = "site",
			site = "LarkFlat",
			color = { 120, 230, 255 },
			style = "radio",
			relay = true,
			blip = "radio",
			portrait = {
				bg = { 18, 60, 72 },
				skin = { 241, 194, 160 },
				hair = { 120, 78, 40 },
				shape = "messy",
				extras = { "cap", "headset" },
			},
		},
		-- Hostile Takeover's giver (the Syndicate boss's line, villains only): Duchess Vanta, who has run Old Town's
		-- rackets from the Opal Room for twenty years without one fire. Sal Scorch's Torch Crew burns the shops
		-- that pay her. She wants him gone, by a face nobody in Old Town knows. A Vigil hero gets her `none` line.
		Vanta = {
			name = "DUCHESS VANTA",
			anchor = "site",
			site = "OpalRoom",
			color = { 190, 110, 240 },
			style = "person",
			blip = "guideInsider",
			none = {
				hero = "A hero in the Opal Room? You're lost, darling. The door is right behind you.",
				villain = "Not yet, darling. Make a name for yourself first. Then come and see me.",
			},
			portrait = {
				bg = { 50, 20, 60 },
				skin = { 160, 105, 70 },
				hair = { 175, 180, 190 },
				shape = "slick",
				extras = { "pearls" },
			},
			look = {
				gender = 2,
				build = 2,
				height = 4,
				skin = 5,
				hair = 19, -- silver
				colors = { 35, 28, 22 }, -- deep purple, gold, black
				pieces = {
					suit = "Royal Coat",
					neck = "Bead Necklace",
					wrist = "Gem Ring",
					ears = "Gem Studs",
					makeup = "Lipstick",
					feet = "Loafers",
					visage = "Sinister", -- Roblox catalog face (picked for the character, 2026-11-19)
					hair = "Supermodel Sidepart Hair (Black)", -- Roblox catalog hair
				},
				tints = { neck = { 18, 18, 0 } }, -- white beads: her pearls
				mats = {},
			},
		},
		-- The Scoop's giver (the reporter's line): Nora Bright, BHN 24's night reporter, whose stories keep getting
		-- cut mid-sentence. She wants the truth on air (the Vigil), or will trade every secret she never got to
		-- air for help getting it out (the Dread Syndicate). Her hand mic is on her portrait.
		Nora = {
			name = "NORA BRIGHT",
			anchor = "site",
			site = "Studio",
			color = { 90, 170, 255 },
			style = "person",
			blip = "guideInsider",
			portrait = {
				bg = { 30, 50, 90 },
				skin = { 198, 140, 100 },
				hair = { 80, 50, 30 },
				shape = "messy",
				extras = { "mic" },
			},
			look = {
				gender = 2,
				build = 2,
				height = 3,
				skin = 4,
				hair = 39, -- chocolate
				colors = { 10, 18, 1 }, -- blue, white, red
				pieces = {
					suit = "Trench Coat",
					ears = "Comms Earpiece",
					neck = "Pendant",
					feet = "Sneakers",
					makeup = "Freckles",
					visage = "Mildly Irritated Face", -- Roblox catalog face (picked for the character, 2026-11-19)
					hair = "Y2K uneven bob", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- The origin lines' givers (lore step 11), each at their line's home site.
		-- The Ashgrove Test (Lab): Dr. Okafor, the night-shift scientist who ran the Kindler on the night of your
		-- test. She was fired when she asked why the lab shut; she wants the volunteers out (the Vigil), or her
		-- back pay out of the research (the Dread Syndicate).
		Okafor = {
			name = "DR. OKAFOR",
			anchor = "site",
			site = "Underlab",
			color = { 240, 240, 245 },
			style = "person",
			blip = "guideInsider",
			portrait = {
				bg = { 30, 60, 80 },
				skin = { 86, 56, 38 },
				hair = { 24, 24, 28 },
				shape = "messy",
				extras = { "spectacles" },
			},
			look = {
				gender = 2,
				build = 2,
				height = 3,
				skin = 7,
				hair = 22, -- black
				colors = { 18, 8, 43 }, -- white, teal, slate
				pieces = {
					suit = "Lab Coat",
					feet = "Sneakers",
					visage = "Bad News Face", -- Roblox catalog face (picked for the character, 2026-11-19)
					hair = "Goddess Box Braids", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- Starblood Calling (Alien): Radio Ruth, a retired radio ham who lives by the old mast on Radio Hill and
		-- has been taping a song from the sky all week.
		Ruth = {
			name = "RADIO RUTH",
			anchor = "site",
			site = "RadioMast",
			color = { 230, 190, 60 },
			style = "person",
			blip = "radio",
			portrait = {
				bg = { 44, 40, 70 },
				skin = { 241, 194, 160 },
				hair = { 245, 245, 245 },
				shape = "slick",
				extras = { "headset" },
			},
			look = {
				gender = 2,
				build = 2,
				height = 2,
				skin = 2,
				hair = 18, -- white
				colors = { 28, 16, 9 }, -- mustard, brown, sky
				pieces = {
					shirt = "Knit Sweater",
					pants = "Cargo Trousers",
					hat = "Headphones",
					backpack = "Radio Pack",
					feet = "Boots",
					visage = "Glee", -- Roblox catalog face (picked for the character, 2026-11-19)
					hair = "Loose White Anime Side Buns", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- The Last Owner (Magic): Auntie Moth, who keeps the curio shop in Old Town where your relic sat on a
		-- shelf for forty years, until it picked you.
		Moth = {
			name = "AUNTIE MOTH",
			anchor = "site",
			site = "VintageCurios",
			color = { 150, 40, 110 },
			style = "person",
			blip = "guideLodestar",
			portrait = {
				bg = { 50, 30, 60 },
				skin = { 198, 140, 100 },
				hair = { 175, 180, 190 },
				shape = "hood",
				extras = {},
			},
			look = {
				gender = 2,
				build = 2,
				height = 2,
				skin = 4,
				hair = 19, -- silver
				colors = { 15, 13, 4 }, -- plum, lilac, gold
				pieces = {
					shirt = "Turtleneck",
					pants = "Long Skirt",
					back = "Hooded Cape",
					neck = "Pendant",
					wrist = "Bangles",
					feet = "Sandals",
					visage = "Adoration", -- Roblox catalog face (picked for the character, 2026-11-19)
					hair = "Light Brown Ethereal Hairstyle", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- Suit Recall (Tech): Tinker Tess, the mechanic whose garage you built your suit in, from scrapyard parts
		-- and a dead power core.
		Tess = {
			name = "TINKER TESS",
			anchor = "site",
			site = "Workshop",
			color = { 255, 140, 40 },
			style = "person",
			blip = "guideInsider",
			portrait = {
				bg = { 60, 50, 40 },
				skin = { 160, 105, 70 },
				hair = { 24, 24, 28 },
				shape = "messy",
				extras = { "goggles" },
			},
			look = {
				gender = 2,
				build = 2,
				height = 3,
				skin = 5,
				hair = 22, -- black
				colors = { 3, 10, 21 }, -- orange, blue, charcoal
				pieces = {
					suit = "Overalls",
					hat = "Flight Goggles",
					hands = "Work Gloves",
					belt = "Tool Belt",
					feet = "Combat Boots",
					visage = "Silly Fun", -- Roblox catalog face (picked for the character, 2026-11-19)
					hair = "Loose Black Anime Side Buns", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- The Taken Master (Training): Kiko, Master Hoshi's youngest student, who sweeps the Willow Street Dojo and
		-- saw the man in the fire rig take him.
		Kiko = {
			name = "KIKO",
			anchor = "site",
			site = "WillowDojo",
			color = { 235, 60, 60 },
			style = "person",
			blip = "guideLodestar",
			portrait = {
				bg = { 70, 40, 40 },
				skin = { 241, 194, 160 },
				hair = { 24, 24, 28 },
				shape = "slick",
				extras = { "headband" },
			},
			look = {
				gender = 2,
				build = 1,
				height = 1,
				skin = 10,
				hair = 22, -- black
				colors = { 18, 1, 22 }, -- white, red, black
				pieces = {
					suit = "Dojo Gi",
					hat = "Hachimaki",
					belt = "Obi",
					feet = "Sandals",
					visage = "Good Intentioned", -- Roblox catalog face (picked for the character, 2026-11-19)
					hair = "Black Y2K Aesthetic Ponytail", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- PLACEHOLDER (Dev only): the framework sample's giver
		SampleGiver = {
			name = "TEST GIVER",
			dev = true,
			anchor = "plaza",
			dx = -60,
			dz = 70,
			color = { 120, 200, 140 },
			style = "person",
			blip = "radio",
			portrait = {
				bg = { 40, 70, 50 },
				skin = { 224, 180, 140 },
				hair = { 60, 40, 30 },
				shape = "messy",
				extras = {},
			},
		},
		-- Night Shift's giver (Vigil only, 2026-11-22): Nurse Rosa, St. Brigid's night nurse. Her Spark-powered
		-- patients wake up drained and remember nothing of the night; the transfer slips all carry one signature.
		-- A Syndicate hero gets her `none` line.
		Rosa = {
			name = "NURSE ROSA",
			anchor = "site",
			site = "Hospital",
			color = { 120, 210, 200 },
			style = "person",
			blip = "guideLodestar",
			none = {
				hero = "Not tonight, hero. Come back when you've got a few more fights behind you.",
				villain = "Visiting hours are over. And you're not on any list I'd let in.",
			},
			portrait = {
				bg = { 30, 70, 80 },
				skin = { 120, 80, 55 },
				hair = { 40, 30, 28 },
				shape = "slick",
				extras = {},
			},
			look = {
				gender = 2,
				build = 2,
				height = 3,
				skin = 8,
				hair = 22, -- black
				colors = { 8, 18, 22 }, -- teal, white, black
				pieces = {
					suit = "Plain Tee", -- teal scrubs
					feet = "Sneakers",
					wrist = "Wrist Watch",
					visage = "Tired Face", -- Roblox catalog face: three night shifts in a row
					hair = "Black Braid", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- The Double Cross's giver (Syndicate only, 2026-11-22): Tilly Two-Tone, the Docks' best getaway driver, who
		-- runs an all-night garage. She offers a rookie a big job on the Mint's coin truck and sells them to the
		-- bounty hunter who set it up. A Vigil hero gets her `none` line.
		Tilly = {
			name = "TILLY TWO-TONE",
			anchor = "site",
			site = "TillyGarage",
			color = { 250, 170, 60 },
			style = "person",
			blip = "guideInsider",
			none = {
				hero = "Cape and a smile? Shop's closed, sunshine. Try the next pier down.",
				villain = "You're green, kid. Pull a few jobs, then come talk to Tilly.",
			},
			portrait = {
				bg = { 70, 40, 20 },
				skin = { 230, 180, 140 },
				hair = { 230, 120, 40 },
				shape = "messy",
				extras = { "goggles" },
			},
			look = {
				gender = 2,
				build = 2,
				height = 3,
				skin = 2,
				hair = 24, -- orange-red
				colors = { 24, 22, 4 }, -- ember, black, gold
				pieces = {
					suit = "Overalls",
					hands = "Work Gloves",
					feet = "High Tops",
					visage = "Slickfang", -- Roblox catalog face
					hair = "Braided Ponytail Redhead", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- The Curfew Bell's giver (Old Town district chain, 2026-11-23): Ines Varga, Old Town's last lamplighter,
		-- who lights the gas lamps by hand every dusk and has watched them go dark at the first stroke of curfew.
		Ines = {
			name = "LAMPLIGHTER INES",
			anchor = "site",
			site = "OldMarket",
			color = { 255, 200, 110 },
			style = "person",
			blip = "guideLodestar",
			none = {
				hero = "The lamps can wait a little longer, hero. Come back with a few more fights behind you.",
				villain = "Old Town's quiet tonight. Come back when you've got a name worth whispering.",
			},
			portrait = {
				bg = { 60, 45, 25 },
				skin = { 200, 150, 115 },
				hair = { 90, 60, 40 },
				shape = "messy",
				extras = {},
			},
			look = {
				gender = 2,
				build = 2,
				height = 3,
				skin = 5,
				hair = 6, -- brown
				colors = { 16, 4, 22 }, -- brown, brass, black
				pieces = {
					suit = "Plain Tee",
					hands = "Work Gloves",
					feet = "Sneakers",
					neck = "Scarf",
					visage = "Tired Face", -- Roblox catalog face: up every dusk and every dawn
					hair = "Hair Base In Brown", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- Fan Mail's giver (Vigil only, 2026-11-22): Penny, who runs your fan club out of Panel & Page Comics. A
		-- Syndicate player gets her `none` line.
		-- The Iron Tide's giver (Docks district chain, 2026-11-23): Marisol Vega, crane operator at the Pier Nine
		-- co-op, the dockworkers' own yard, who watched the cranes start running on their own at night.
		Marisol = {
			name = "CRANE OPERATOR MARISOL",
			anchor = "site",
			site = "YardOffice",
			color = { 250, 170, 60 },
			style = "person",
			blip = "guideLodestar",
			none = {
				hero = "The cranes can wait a few more nights, hero. Come back with more fights behind you.",
				villain = "Nothing moving on Pier Nine for you yet. Come back when the Docks know your name.",
			},
			portrait = {
				bg = { 30, 50, 70 },
				skin = { 170, 120, 90 },
				hair = { 40, 30, 25 },
				shape = "messy",
				extras = {},
			},
			look = {
				gender = 2,
				build = 2,
				height = 3,
				skin = 4,
				hair = 39, -- chocolate
				colors = { 11, 28, 22 }, -- navy, mustard, black
				pieces = {
					suit = "Plain Tee",
					hands = "Work Gloves",
					feet = "Armored Boots",
					visage = "Chill", -- Roblox catalog face: steady hands on the crane levers
					hair = "Black Ponytail", -- Roblox catalog hair (tinted chocolate)
				},
				tints = {},
				mats = {},
			},
		},
		-- The Glass Ghost's giver (Uptown district chain, 2026-11-23): Desmond "Des" Okoro, the Zenith Tower's
		-- night guard, who has watched the tower lock its own doors and light its own screens after midnight.
		Des = {
			name = "NIGHT GUARD DES",
			anchor = "site",
			site = "ZenithTower",
			color = { 120, 200, 255 },
			style = "person",
			blip = "guideLodestar",
			none = {
				hero = "The tower can wait a few more nights, hero. Come back with more fights behind you.",
				villain = "Nothing in the Zenith Tower for you yet. Come back when Uptown knows your name.",
			},
			portrait = {
				bg = { 25, 35, 60 },
				skin = { 120, 80, 60 },
				hair = { 30, 25, 20 },
				shape = "slick",
				extras = {},
			},
			look = {
				gender = 1,
				build = 3,
				height = 4,
				skin = 7,
				hair = 22, -- black
				colors = { 11, 28, 22 }, -- navy, mustard, black
				pieces = {
					suit = "Plain Tee",
					feet = "Loafers",
					visage = "Joyful Smile", -- Roblox catalog face: the friendliest guard in Uptown
					hair = "Black Short Parted Hair", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- The Perfect Street's giver (Suburbs district chain, 2026-11-23): Milo Brandt, eleven, whose treehouse was the
		-- first thing on Maple Close to get a fine, and who has been keeping a notebook ever since.
		Milo = {
			name = "MILO",
			anchor = "site",
			site = "ZoneMaple",
			color = { 120, 220, 120 },
			style = "person",
			blip = "guideLodestar",
			none = {
				hero = "My notebook says you need a few more fights first. Come back soon, okay?",
				villain = "Mum says not to talk to villains I don't know yet. Come back when you're famous.",
			},
			portrait = {
				bg = { 40, 70, 40 },
				skin = { 230, 190, 160 },
				hair = { 200, 120, 60 },
				shape = "messy",
				extras = {},
			},
			look = {
				gender = 1,
				build = 2,
				height = 1,
				skin = 2,
				hair = 27, -- bronze (ginger)
				colors = { 7, 3, 11 }, -- green, orange, navy
				pieces = {
					suit = "Plain Tee",
					feet = "Sneakers",
					visage = "Big Sad Eyes", -- Roblox catalog face: the kid nobody listens to
					hair = "Crimson Shaggy 2.0", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- The Low Tide's giver (Coast district chain, 2026-11-23): Bree Kalani, head lifeguard at Sandpiper Pier,
		-- who has pulled three kids off the sandbars this week because the sea keeps going out too far.
		Bree = {
			name = "LIFEGUARD BREE",
			anchor = "site",
			site = "ZoneSandpiper",
			color = { 240, 80, 70 },
			style = "person",
			blip = "guideLodestar",
			none = {
				hero = "The beach is calm today, hero. Come back with a few more fights behind you.",
				villain = "Nothing washing up for you yet. Come back when the Coast knows your name.",
			},
			portrait = {
				bg = { 30, 90, 120 },
				skin = { 170, 120, 85 },
				hair = { 40, 30, 25 },
				shape = "messy",
				extras = {},
			},
			look = {
				gender = 2,
				build = 2,
				height = 3,
				skin = 4,
				hair = 22, -- black
				colors = { 1, 4, 23 }, -- red, gold, ice
				pieces = {
					suit = "Plain Tee",
					feet = "Sneakers",
					visage = "Glee", -- Roblox catalog face: sunny, until somebody's in the water
					hair = "Black Flowy Pigtails", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- The Blue Ribbon's giver (Farmland district chain, 2026-11-23): Granny Odessa Bell, who has kept the
		-- Farmland seed library in the Old Grange for fifty years: every farm's own seeds, handed down.
		Odessa = {
			name = "GRANNY ODESSA",
			anchor = "site",
			site = "ZoneGrange",
			color = { 150, 210, 90 },
			style = "person",
			blip = "guideLodestar",
			none = {
				hero = "Come back when you've a few more fights behind you, dear. The seeds will keep.",
				villain = "Nothing in my seed library for the likes of you yet. Come back when you're famous.",
			},
			portrait = {
				bg = { 70, 60, 30 },
				skin = { 110, 75, 55 },
				hair = { 230, 230, 230 },
				shape = "messy",
				extras = { "spectacles" },
			},
			look = {
				gender = 2,
				build = 2,
				height = 2,
				skin = 7,
				hair = 19, -- silver
				colors = { 7, 5, 16 }, -- green, cream, brown
				pieces = {
					suit = "Plain Tee",
					hat = "Straw Sun Hat",
					hands = "Work Gloves",
					feet = "Sneakers",
					visage = "Joyful Smile", -- Roblox catalog face
					hair = "Platinum Blonde Bundles", -- Roblox catalog hair (white with age)
				},
				tints = {},
				mats = {},
			},
		},
		-- The Last Train's giver (Downtown district chain, 2026-11-23): Rico Vance, a busker who plays sax at the
		-- bottom of Fulton Street station every night and has watched the last train run with nobody driving.
		Rico = {
			name = "RICO THE BUSKER",
			anchor = "site",
			site = "ZoneStation",
			color = { 250, 190, 80 },
			style = "person",
			blip = "guideLodestar",
			none = {
				hero = "Come back with a few more fights behind you, friend. The trains aren't going anywhere.",
				villain = "Nothing on my line for you yet. Come back when Downtown hums your tune.",
			},
			portrait = {
				bg = { 50, 30, 60 },
				skin = { 140, 95, 70 },
				hair = { 30, 25, 20 },
				shape = "messy",
				extras = {},
			},
			look = {
				gender = 1,
				build = 2,
				height = 4,
				skin = 6,
				hair = 22, -- black
				colors = { 35, 4, 22 }, -- deep purple, gold, black
				pieces = {
					suit = "Plain Tee",
					hat = "Bucket Hat",
					feet = "Sneakers",
					visage = "Chill", -- Roblox catalog face: three chords and a smile
					hair = "Black Short Parted Hair", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		Hollis = {
			name = "HOLLIS THE BLASTER",
			anchor = "site",
			site = "ZoneBlastShed",
			color = { 255, 160, 60 },
			style = "person",
			blip = "guideLodestar",
			none = {
				hero = "The quarry's no place for a rookie, hero. Come back with some grit on your boots.",
				villain = "Nothing down here for you yet. Come back when the quarry knows your name.",
			},
			portrait = {
				bg = { 70, 50, 30 },
				skin = { 200, 150, 120 },
				hair = { 200, 200, 200 },
				shape = "short",
				extras = {},
			},
			look = {
				gender = 1,
				build = 3,
				height = 4,
				skin = 3,
				hair = 19, -- silver
				colors = { 3, 9, 16 }, -- orange, sky, brown
				pieces = {
					suit = "Plain Tee",
					hat = "Beanie",
					feet = "Sneakers",
					visage = "Mildly Irritated Face", -- Roblox catalog face
					beard = "Gentleman's White Moustache", -- a Roblox catalog beard
				},
				hairless = true, -- no catalog hair comes in his silver: bald under his beanie
				tints = {},
				mats = {},
			},
		},
		Juno = {
			name = "JUNO THE DIVER",
			anchor = "site",
			site = "ZoneWreckBuoy",
			color = { 80, 210, 220 },
			style = "person",
			blip = "guideLodestar",
			none = {
				hero = "The shelf's no place for a beginner. Come back when you can hold your breath a bit longer.",
				villain = "Nothing on my buoy for you yet. Come back when the shelf knows your name.",
			},
			portrait = {
				bg = { 20, 50, 70 },
				skin = { 120, 80, 55 },
				hair = { 30, 25, 20 },
				shape = "short",
				extras = {},
			},
			look = {
				gender = 2,
				build = 2,
				height = 4,
				skin = 6,
				hair = 22, -- black
				colors = { 8, 3, 22 }, -- teal, orange, black
				pieces = {
					suit = "Plain Tee",
					feet = "Sneakers",
					visage = "Laughing Fun", -- Roblox catalog face
					hair = "Black Ponytail", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		Priya = {
			name = "PRIYA THE RUNNER",
			anchor = "site",
			site = "ZoneExchange",
			color = { 120, 220, 140 },
			style = "person",
			blip = "guideLodestar",
			none = {
				hero = "The trading floor's no place for a rookie, hero. Come back when the city knows your name.",
				villain = "Nothing on the floor for you yet. Come back when Uptown's heard of you.",
			},
			portrait = {
				bg = { 20, 60, 40 },
				skin = { 160, 110, 80 },
				hair = { 120, 75, 45 },
				shape = "short",
				extras = {},
			},
			look = {
				gender = 2,
				build = 1,
				height = 3,
				skin = 5,
				hair = 16, -- brown
				colors = { 7, 18, 4 }, -- green, white, gold
				pieces = {
					suit = "Plain Tee",
					feet = "Sneakers",
					visage = "Friendly Grin", -- Roblox catalog face
					hair = "Shimmering Brown French Braids", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		Ludo = {
			name = "CAPTAIN LUDO",
			anchor = "site",
			site = "ZoneTugBerth",
			color = { 255, 200, 80 },
			style = "person",
			blip = "guideLodestar",
			none = {
				hero = "The harbour's no place for a greenhorn, hero. Come back when you've got your sea legs.",
				villain = "Nothing at my berth for you yet. Come back when the Docks know your name.",
			},
			portrait = {
				bg = { 30, 50, 70 },
				skin = { 210, 160, 130 },
				hair = { 235, 235, 235 },
				shape = "short",
				extras = {},
			},
			look = {
				gender = 1,
				build = 3,
				height = 3,
				skin = 2,
				hair = 18, -- white
				colors = { 3, 11, 5 }, -- orange, navy, cream
				pieces = {
					suit = "Plain Tee",
					hat = "Bucket Hat",
					feet = "Sneakers",
					visage = "Chill", -- Roblox catalog face
					beard = "Styled Beard White", -- a Roblox catalog beard
				},
				hairless = true, -- no catalog hair comes in his white: bald under his hat
				tints = {},
				mats = {},
			},
		},
		Fenn = {
			name = "FENN THE BAKER",
			anchor = "site",
			site = "ZoneBakery",
			color = { 255, 210, 140 },
			style = "person",
			blip = "guideLodestar",
			none = {
				hero = "The ovens aren't ready for heroes yet. Come back when the city knows your name.",
				villain = "Nothing in my bakery for you yet. Come back when Old Town's heard of you.",
			},
			portrait = {
				bg = { 90, 50, 30 },
				skin = { 240, 200, 170 },
				hair = { 190, 100, 60 },
				shape = "messy",
				extras = {},
			},
			look = {
				gender = 1,
				build = 2,
				height = 4,
				skin = 1,
				hair = 3, -- orange (cinnamon)
				colors = { 18, 16, 26 }, -- white, brown, peach
				pieces = {
					suit = "Plain Tee",
					feet = "Sneakers",
					visage = "Happy Wink", -- Roblox catalog face
					hair = "Cinnamon Hair", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		Kofi = {
			name = "DJ KOFI",
			anchor = "site",
			site = "ZoneHillHut",
			color = { 190, 140, 255 },
			style = "person",
			blip = "guideLodestar",
			none = {
				hero = "Hilltop 99's on air, but I've got no shout-outs for new heroes yet. Make some noise first.",
				villain = "This is a community station, friend. Come back when the city knows your name.",
			},
			portrait = {
				bg = { 60, 30, 100 },
				skin = { 120, 80, 60 },
				hair = { 25, 25, 28 },
				shape = "slick",
				extras = {},
			},
			look = {
				gender = 1,
				build = 2,
				height = 4,
				skin = 7,
				hair = 22, -- black
				colors = { 35, 3, 4 }, -- deep purple, orange, yellow
				pieces = {
					suit = "Plain Tee",
					feet = "Sneakers",
					visage = "Laughing Fun", -- Roblox catalog face
					hair = "Cool Boy Hair", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		Bea = {
			name = "DR. BEA THE VET",
			anchor = "site",
			site = "ZonePetVet",
			color = { 150, 230, 200 },
			style = "person",
			blip = "guideLodestar",
			none = {
				hero = "My waiting room's full of worried owners. Come back when the city knows your name, hero.",
				villain = "This is a clinic, not a hideout. Come back when the Suburbs have heard of you.",
			},
			portrait = {
				bg = { 30, 90, 80 },
				skin = { 230, 185, 150 },
				hair = { 200, 90, 50 },
				shape = "messy",
				extras = {},
			},
			look = {
				gender = 2,
				build = 2,
				height = 4,
				skin = 3,
				hair = 24, -- red
				colors = { 31, 18, 10 }, -- sea foam, white, blue
				pieces = {
					suit = "Plain Tee",
					feet = "Sneakers",
					visage = "Joyful Smile", -- Roblox catalog face
					hair = "Braided Ponytail Redhead", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		Mags = {
			name = "MAGS THE FISHMONGER",
			anchor = "site",
			site = "ZoneGannet",
			color = { 120, 180, 255 },
			style = "person",
			blip = "guideLodestar",
			none = {
				hero = "Fresh fish, love, but no jobs for new heroes. Come back when the city knows your name.",
				villain = "I sell fish, not trouble. Come back when the coast has heard of you.",
			},
			portrait = {
				bg = { 25, 45, 90 },
				skin = { 240, 200, 175 },
				hair = { 235, 235, 240 },
				shape = "messy",
				extras = {},
			},
			look = {
				gender = 2,
				build = 3,
				height = 3,
				skin = 2,
				hair = 18, -- white
				colors = { 11, 18, 4 }, -- navy, white, yellow
				pieces = {
					suit = "Plain Tee",
					feet = "Sneakers",
					visage = "Freckled Grin", -- Roblox catalog face
					hair = "Loose White Anime Side Buns", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		Clem = {
			name = "FARMER CLEM",
			anchor = "site",
			site = "ZoneThistle",
			color = { 255, 120, 100 },
			style = "person",
			blip = "guideLodestar",
			none = {
				hero = "Nothing here for a new hero yet, friend. Come back when the city knows your name.",
				villain = "This is an honest farm. Come back when the valley's heard of you.",
			},
			portrait = {
				bg = { 110, 40, 35 },
				skin = { 225, 180, 140 },
				hair = { 230, 230, 230 },
				shape = "lines",
				extras = {},
			},
			look = {
				gender = 1,
				build = 3,
				height = 4,
				skin = 3,
				hair = 18, -- white
				colors = { 1, 10, 16 }, -- red, blue, brown
				pieces = {
					suit = "Plain Tee",
					hat = "Wide Brim",
					feet = "Sneakers",
					visage = "Good Intentioned", -- Roblox catalog face
					beard = "Gentleman's White Moustache", -- a Roblox catalog moustache
				},
				hairless = true, -- no catalog hair comes in his white: bald under his hat
				tints = {},
				mats = {},
			},
		},
		Rory = {
			name = "RORY THE DIGGER",
			anchor = "site",
			site = "ZoneDigCamp",
			color = { 230, 200, 140 },
			style = "person",
			blip = "guideLodestar",
			none = {
				hero = "This dig needs a seasoned hero. Come back when the city knows your name!",
				villain = "Nothing here but old rocks and dust. Come back when the quarry's heard of you.",
			},
			portrait = {
				bg = { 90, 70, 40 },
				skin = { 150, 100, 70 },
				hair = { 30, 25, 25 },
				shape = "messy",
				extras = {},
			},
			look = {
				gender = 1,
				build = 1,
				height = 3,
				skin = 5,
				hair = 22, -- black
				colors = { 16, 1, 5 }, -- brown, red, cream
				pieces = {
					suit = "Plain Tee",
					feet = "Sneakers",
					visage = "Awkward Grin", -- Roblox catalog face
					hair = "Black Short Parted Hair", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		Coralie = {
			name = "CORALIE THE REEF KEEPER",
			anchor = "site",
			site = "ZoneGlowReef",
			color = { 110, 240, 200 },
			style = "person",
			blip = "guideLodestar",
			none = {
				hero = "The reef needs a hero who can hold their breath a long time. Come back when you're known!",
				villain = "Nothing down here for you yet. Come back when the shelf's heard of you.",
			},
			portrait = {
				bg = { 20, 80, 90 },
				skin = { 170, 120, 85 },
				hair = { 50, 35, 25 },
				shape = "messy",
				extras = {},
			},
			look = {
				gender = 2,
				build = 1,
				height = 3,
				skin = 4,
				hair = 39, -- chocolate
				colors = { 8, 14, 4 }, -- teal, pink, gold
				pieces = {
					suit = "Plain Tee",
					feet = "Sneakers",
					visage = "Smile", -- Roblox catalog face
					hair = "Goddess Box Braids", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		Odile = {
			name = "ODILE THE GUIDE",
			anchor = "site",
			site = "ZoneGallery",
			color = { 200, 60, 90 },
			style = "person",
			blip = "guideLodestar",
			none = {
				hero = "The gallery needs a hero the city trusts. Come back when they know your name!",
				villain = "Nothing on these walls for you yet. Come back when Uptown has heard of you.",
			},
			portrait = {
				bg = { 110, 30, 50 },
				skin = { 230, 190, 160 },
				hair = { 60, 40, 30 },
				shape = "messy",
				extras = {},
			},
			look = {
				gender = 2,
				build = 1,
				height = 3,
				skin = 2,
				hair = 39, -- chocolate
				colors = { 1, 18, 4 }, -- red, white, gold
				pieces = {
					suit = "Plain Tee",
					feet = "Sneakers",
					visage = "Joyful Smile", -- Roblox catalog face
					hair = "Shimmering Brown French Braids", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		Hattie = {
			name = "HATTIE THE POSTIE",
			anchor = "site",
			site = "ZonePostOffice",
			color = { 70, 120, 220 },
			style = "person",
			blip = "guideLodestar",
			none = {
				hero = "This round needs a hero Old Town trusts. Come back when they know your name!",
				villain = "No mail for you yet. Come back when the county has heard of you.",
			},
			portrait = {
				bg = { 40, 70, 140 },
				skin = { 200, 150, 110 },
				hair = { 200, 90, 40 },
				shape = "messy",
				extras = {},
			},
			look = {
				gender = 2,
				build = 1,
				height = 3,
				skin = 3,
				hair = 3, -- orange
				colors = { 10, 1, 18 }, -- blue, red, white
				pieces = {
					suit = "Plain Tee",
					feet = "Sneakers",
					visage = "Glee", -- Roblox catalog face
					hair = "Braided Ponytail Redhead", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		Dex = {
			name = "DEX THE FIREFIGHTER",
			anchor = "site",
			site = "ZoneFirehouse",
			color = { 230, 60, 40 },
			style = "person",
			blip = "guideLodestar",
			none = {
				hero = "This job needs a hero the city trusts. Come back when they know your name!",
				villain = "Nothing burning for you yet. Come back when Downtown has heard of you.",
			},
			portrait = {
				bg = { 140, 30, 30 },
				skin = { 120, 80, 55 },
				hair = { 30, 25, 25 },
				shape = "messy",
				extras = {},
			},
			look = {
				gender = 1,
				build = 3,
				height = 4,
				skin = 6,
				hair = 22, -- black
				colors = { 16, 4, 1 }, -- brown, gold, red
				pieces = {
					suit = "Plain Tee",
					feet = "Sneakers",
					visage = "Friendly Grin", -- Roblox catalog face
					hair = "Black Short Parted Hair", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		Suki = {
			name = "SUKI THE KITE MAKER",
			anchor = "site",
			site = "ZoneKiteField",
			color = { 250, 120, 180 },
			style = "person",
			blip = "guideLodestar",
			none = {
				hero = "The kite club needs a hero the city knows. Come back when they know your name!",
				villain = "No kites for you yet. Come back when the hill's heard of you.",
			},
			portrait = {
				bg = { 120, 190, 240 },
				skin = { 235, 200, 165 },
				hair = { 25, 25, 28 },
				shape = "messy",
				extras = {},
			},
			look = {
				gender = 2,
				build = 1,
				height = 2,
				skin = 2,
				hair = 22, -- black
				colors = { 9, 14, 4 }, -- sky, pink, gold
				pieces = {
					suit = "Plain Tee",
					feet = "Sneakers",
					visage = "Silly Fun", -- Roblox catalog face
					hair = "Black Trendy Messy Buns", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		Tali = {
			name = "RANGER TALI",
			anchor = "site",
			site = "ZoneTurtleCove",
			color = { 90, 200, 150 },
			style = "person",
			blip = "guideLodestar",
			none = {
				hero = "The turtles need a hero the coast knows. Come back when they know your name!",
				villain = "Nothing on this beach for you yet. Come back when the coast's heard of you.",
			},
			portrait = {
				bg = { 60, 140, 120 },
				skin = { 160, 110, 75 },
				hair = { 30, 25, 25 },
				shape = "messy",
				extras = {},
			},
			look = {
				gender = 2,
				build = 2,
				height = 3,
				skin = 5,
				hair = 22, -- black
				colors = { 7, 16, 5 }, -- green, brown, cream
				pieces = {
					suit = "Plain Tee",
					feet = "Sneakers",
					visage = "Smiling Girl", -- Roblox catalog face
					hair = "Black Ponytail", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		Hank = {
			name = "HANK THE RIDE MAN",
			anchor = "site",
			site = "ZoneFairground",
			color = { 240, 170, 40 },
			style = "person",
			blip = "guideLodestar",
			none = {
				hero = "The fair needs a hero folks trust. Come back when they know your name!",
				villain = "No rides for you yet. Come back when the farms have heard of you.",
			},
			portrait = {
				bg = { 170, 60, 40 },
				skin = { 235, 190, 150 },
				hair = { 120, 80, 50 },
				shape = "messy",
				extras = {},
			},
			look = {
				gender = 1,
				build = 3,
				height = 4,
				skin = 2,
				hair = 16, -- brown
				colors = { 1, 4, 5 }, -- red, gold, cream
				pieces = {
					suit = "Plain Tee",
					feet = "Sneakers",
					visage = "Happy D", -- Roblox catalog face
					hair = "Hair Base In Brown", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		Wes = {
			name = "WES THE NEW KID",
			anchor = "site",
			site = "ZoneHollowHouse",
			color = { 120, 200, 255 },
			style = "person",
			blip = "guideLodestar",
			none = {
				hero = "My house needs a real hero. Come back when everyone knows your name!",
				villain = "Nothing here for you yet. Come back when the Suburbs have heard of you.",
			},
			portrait = {
				bg = { 40, 50, 90 },
				skin = { 200, 150, 110 },
				hair = { 230, 200, 120 },
				shape = "messy",
				extras = {},
			},
			look = {
				gender = 1,
				build = 1,
				height = 1,
				skin = 3,
				hair = 4, -- blonde (gold)
				colors = { 9, 3, 18 }, -- sky, orange, white
				pieces = {
					suit = "Plain Tee",
					feet = "Sneakers",
					visage = "Err...", -- Roblox catalog face
					hair = "Blonde Spiked Hair", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		Ozzie = {
			name = "OZZIE THE ROCK HOUND",
			anchor = "site",
			site = "ZoneCrystalVein",
			color = { 120, 230, 220 },
			style = "person",
			blip = "guideLodestar",
			none = {
				hero = "This vein needs a real hero. Come back when the quarry knows your name!",
				villain = "Nothing here for you yet. Come back when the Old Quarry has heard of you.",
			},
			portrait = {
				bg = { 60, 50, 40 },
				skin = { 180, 125, 90 },
				hair = { 110, 70, 40 },
				shape = "messy",
				extras = {},
			},
			look = {
				gender = 1,
				build = 2,
				height = 3,
				skin = 4,
				hair = 16, -- brown
				colors = { 29, 3, 22 }, -- olive, orange, black
				pieces = {
					suit = "Plain Tee",
					feet = "Armored Boots",
					visage = "Check It", -- Roblox catalog face
					hair = "Brown Charmer Hair", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		Ana = {
			name = "DOC ANA, WHALE WATCHER",
			anchor = "site",
			site = "ZoneWhaleBell",
			color = { 120, 190, 255 },
			style = "person",
			blip = "guideLodestar",
			none = {
				hero = "The whales need a hero who can swim with them. Come back when the bay knows your name!",
				villain = "Nothing down here for you yet. Come back when the shelf's heard of you.",
			},
			portrait = {
				bg = { 20, 60, 100 },
				skin = { 200, 150, 115 },
				hair = { 110, 70, 40 },
				shape = "messy",
				extras = {},
			},
			look = {
				gender = 2,
				build = 1,
				height = 3,
				skin = 3,
				hair = 16, -- brown
				colors = { 9, 18, 3 }, -- sky, white, orange
				pieces = {
					suit = "Plain Tee",
					feet = "Sneakers",
					visage = "Happy Wink", -- Roblox catalog face
					hair = "Messy Samurai Ponytail in Brown", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		Benji = {
			name = "BENJI THE PROJECTIONIST",
			anchor = "site",
			site = "ZoneStarlight",
			color = { 255, 200, 90 },
			style = "person",
			blip = "guideLodestar",
			none = {
				hero = "The Starlight needs a real hero. Come back when the county knows your name!",
				villain = "Nothing showing for you yet. Come back when the county has heard of you.",
			},
			portrait = {
				bg = { 70, 30, 40 },
				skin = { 160, 110, 80 },
				hair = { 40, 30, 25 },
				shape = "messy",
				extras = {},
			},
			look = {
				gender = 1,
				build = 1,
				height = 2,
				skin = 4,
				hair = 16, -- brown
				colors = { 1, 4, 22 }, -- red, gold, black
				pieces = {
					suit = "Plain Tee",
					feet = "Sneakers",
					visage = "Awkward Grin", -- Roblox catalog face
					hair = "Hair Base In Brown", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		Kai = {
			name = "KAI THE SAND SCULPTOR",
			anchor = "site",
			site = "ZoneCastleBeach",
			color = { 255, 210, 120 },
			style = "person",
			blip = "guideLodestar",
			none = {
				hero = "My castle needs a real hero. Come back when the beach knows your name!",
				villain = "Nothing here for you yet. Come back when the coast has heard of you.",
			},
			portrait = {
				bg = { 60, 140, 200 },
				skin = { 190, 140, 100 },
				hair = { 230, 200, 120 },
				shape = "messy",
				extras = {},
			},
			look = {
				gender = 2,
				build = 1,
				height = 1,
				skin = 3,
				hair = 4, -- blonde (gold)
				colors = { 9, 3, 18 }, -- sky, orange, white
				pieces = {
					suit = "Plain Tee",
					feet = "Sneakers",
					visage = "Laughing Fun", -- Roblox catalog face
					hair = "Blonde Action Ponytail", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		Abe = {
			name = "OLD ABE THE BEEKEEPER",
			anchor = "site",
			site = "ZoneApiary",
			color = { 250, 200, 60 },
			style = "person",
			blip = "guideLodestar",
			none = {
				hero = "My bees need a real hero. Come back when the county knows your name!",
				villain = "Nothing here for you yet. Come back when Farmland has heard of you.",
			},
			portrait = {
				bg = { 120, 160, 70 },
				skin = { 200, 150, 115 },
				hair = { 235, 235, 230 },
				shape = "short",
				extras = {},
			},
			look = {
				gender = 1,
				build = 2,
				height = 3,
				skin = 3,
				hair = 18, -- white
				colors = { 18, 4, 29 }, -- white, gold, olive
				pieces = {
					suit = "Plain Tee",
					hat = "Bucket Hat",
					feet = "Armored Boots",
					visage = "Alright", -- Roblox catalog face
					beard = "Gentleman's White Moustache", -- a Roblox catalog moustache
				},
				hairless = true,
				tints = {},
				mats = {},
			},
		},
		Theo = {
			name = "THEO THE INVENTOR",
			anchor = "site",
			site = "ZoneMakerClub",
			color = { 120, 220, 255 },
			style = "person",
			blip = "guideLodestar",
			none = {
				hero = "Our club needs a real hero. Come back when the Suburbs know your name!",
				villain = "Nothing here for you yet. Come back when the Suburbs have heard of you.",
			},
			portrait = {
				bg = { 40, 80, 120 },
				skin = { 120, 80, 55 },
				hair = { 110, 70, 40 },
				shape = "short",
				extras = {},
			},
			look = {
				gender = 1,
				build = 1,
				height = 1,
				skin = 5,
				hair = 16, -- brown
				colors = { 10, 4, 18 }, -- blue, gold, white
				pieces = {
					suit = "Plain Tee",
					feet = "Sneakers",
					visage = "Anime Surprise", -- Roblox catalog face
					hair = "Hair Base In Brown", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		Luna = {
			name = "LUNA THE STARGAZER",
			anchor = "site",
			site = "ZoneStarLookout",
			color = { 150, 170, 255 },
			style = "person",
			blip = "guideLodestar",
			none = {
				hero = "The stars need a real hero. Come back when the hill knows your name!",
				villain = "Nothing up here for you yet. Come back when Radio Hill has heard of you.",
			},
			portrait = {
				bg = { 20, 25, 60 },
				skin = { 230, 190, 160 },
				hair = { 235, 205, 110 },
				shape = "short",
				extras = {},
			},
			look = {
				gender = 2,
				build = 1,
				height = 1,
				skin = 2,
				hair = 4, -- gold
				colors = { 11, 4, 18 }, -- navy, gold, white
				pieces = {
					suit = "Plain Tee",
					feet = "Sneakers",
					visage = "Adoration", -- Roblox catalog face
					hair = "Blonde Royal Braid", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		Jojo = {
			name = "JOJO THE ROADIE",
			anchor = "site",
			site = "ZoneQuarryStage",
			color = { 255, 120, 80 },
			style = "person",
			blip = "guideLodestar",
			none = {
				hero = "The show needs a real hero. Come back when the quarry knows your name!",
				villain = "Nothing here for you yet. Come back when the Old Quarry has heard of you.",
			},
			portrait = {
				bg = { 70, 40, 40 },
				skin = { 200, 150, 115 },
				hair = { 230, 130, 50 },
				shape = "messy",
				extras = {},
			},
			look = {
				gender = 2,
				build = 1,
				height = 3,
				skin = 3,
				hair = 2, -- crimson
				colors = { 22, 3, 18 }, -- black, orange, white
				pieces = {
					suit = "Plain Tee",
					feet = "Armored Boots",
					visage = "Blinky", -- Roblox catalog face
					hair = "Braided Ponytail Redhead", -- Roblox catalog hair (eyes clear of bangs)
				},
				tints = {},
				mats = {},
			},
		},
		Isla = {
			name = "ISLA THE KELP FARMER",
			anchor = "site",
			site = "ZoneKelpFarm",
			color = { 80, 200, 120 },
			style = "person",
			blip = "guideLodestar",
			none = {
				hero = "The farm needs a real hero. Come back when the shelf knows your name!",
				villain = "Nothing here for you yet. Come back when the deep has heard of you.",
			},
			portrait = {
				bg = { 20, 70, 60 },
				skin = { 150, 100, 70 },
				hair = { 30, 25, 25 },
				shape = "lines",
				extras = {},
			},
			look = {
				gender = 2,
				build = 1,
				height = 3,
				skin = 5,
				hair = 22, -- black
				colors = { 7, 5, 8 }, -- green, cream, teal
				pieces = {
					suit = "Plain Tee",
					feet = "Armored Boots",
					visage = "Happy Wink", -- Roblox catalog face
					hair = "Goddess Box Braids", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		Remy = {
			name = "REMY OF THE SEAL RESCUE",
			anchor = "site",
			site = "ZoneSealRock",
			color = { 90, 170, 230 },
			style = "person",
			blip = "guideLodestar",
			none = {
				hero = "The seals need a real hero. Come back when the coast knows your name!",
				villain = "Nothing here for you yet. Come back when the coast has heard of you.",
			},
			portrait = {
				bg = { 30, 70, 100 },
				skin = { 225, 185, 160 },
				hair = { 120, 75, 45 },
				shape = "messy",
				extras = {},
			},
			look = {
				gender = 1,
				build = 1,
				height = 3,
				skin = 2,
				hair = 16, -- brown
				colors = { 9, 18, 3 }, -- sky, white, orange
				pieces = {
					suit = "Plain Tee",
					feet = "Armored Boots",
					visage = "Friendly Grin", -- Roblox catalog face
					hair = "Brown Charmer Hair", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		Peggy = {
			name = "PEGGY OF THE CORN MAZE",
			anchor = "site",
			site = "ZoneCornMaze",
			color = { 240, 190, 60 },
			style = "person",
			blip = "guideLodestar",
			none = {
				hero = "The maze needs a real hero. Come back when the farms know your name!",
				villain = "Nothing here for you yet. Come back when the county has heard of you.",
			},
			portrait = {
				bg = { 90, 70, 30 },
				skin = { 241, 194, 160 },
				hair = { 240, 210, 120 },
				shape = "messy",
				extras = {},
			},
			look = {
				gender = 2,
				build = 1,
				height = 2,
				skin = 2,
				hair = 4, -- gold
				colors = { 4, 3, 16 }, -- gold, orange, brown
				pieces = {
					suit = "Plain Tee",
					feet = "Armored Boots",
					visage = "Joyful Smile", -- Roblox catalog face
					hair = "Blonde Action Ponytail", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		Ramon = {
			name = "RAMON THE PARADE MARSHAL",
			anchor = "site",
			site = "ZoneYardParade",
			color = { 240, 80, 80 },
			style = "person",
			blip = "guideLodestar",
			none = {
				hero = "The parade needs a real hero. Come back when Downtown knows your name!",
				villain = "Nothing here for you yet. Come back when Downtown has heard of you.",
			},
			portrait = {
				bg = { 100, 30, 40 },
				skin = { 198, 140, 100 },
				hair = { 30, 25, 25 },
				shape = "short",
				extras = {},
			},
			look = {
				gender = 1,
				build = 2,
				height = 4,
				skin = 4,
				hair = 22, -- black
				colors = { 1, 4, 18 }, -- red, gold, white
				pieces = {
					suit = "Plain Tee",
					feet = "Armored Boots",
					visage = "Laughing Fun", -- Roblox catalog face
					hair = "Black Short Parted Hair", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		Otto = {
			name = "OTTO THE PUPPETEER",
			anchor = "site",
			site = "ZoneYewTheatre",
			color = { 120, 170, 80 },
			style = "person",
			blip = "guideLodestar",
			none = {
				hero = "The show needs a real hero. Come back when the county knows your name!",
				villain = "Nothing here for you yet. Come back when the county has heard of you.",
			},
			portrait = {
				bg = { 40, 70, 40 },
				skin = { 240, 200, 170 },
				hair = { 235, 235, 235 },
				shape = "ring",
				extras = {},
			},
			look = {
				gender = 1,
				build = 2,
				height = 4,
				skin = 2,
				hairless = true,
				hair = 18, -- white (the moustache)
				colors = { 7, 16, 5 }, -- green, brown, cream
				pieces = {
					suit = "Plain Tee",
					feet = "Armored Boots",
					beard = "Gentleman's White Moustache", -- a Roblox catalog beard
					visage = "Happy D", -- Roblox catalog face
				},
				tints = {},
				mats = {},
			},
		},
		Lani = {
			name = "LANI THE SURF COACH",
			anchor = "site",
			site = "ZoneZephyrPoint",
			color = { 60, 190, 210 },
			style = "person",
			blip = "guideLodestar",
			none = {
				hero = "The contest needs a real hero. Come back when the coast knows your name!",
				villain = "Nothing here for you yet. Come back when the coast has heard of you.",
			},
			portrait = {
				bg = { 20, 80, 100 },
				skin = { 160, 110, 75 },
				hair = { 25, 20, 20 },
				shape = "slick",
				extras = {},
			},
			look = {
				gender = 2,
				build = 1,
				height = 4,
				skin = 4,
				hair = 22, -- black
				colors = { 8, 4, 18 }, -- teal, gold, white
				pieces = {
					suit = "Plain Tee",
					feet = "Armored Boots",
					visage = "Joyful Smile", -- Roblox catalog face
					hair = "Black Ponytail", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		Rocco = {
			name = "ROCCO THE STALL COOK",
			anchor = "site",
			site = "ZoneZincWharf",
			color = { 240, 140, 60 },
			style = "person",
			blip = "guideLodestar",
			none = {
				hero = "The market needs a real hero. Come back when the coast knows your name!",
				villain = "Nothing here for you yet. Come back when the coast has heard of you.",
			},
			portrait = {
				bg = { 80, 40, 20 },
				skin = { 200, 150, 110 },
				hair = { 30, 25, 20 },
				shape = "short",
				extras = {},
			},
			look = {
				gender = 1,
				build = 3,
				height = 4,
				skin = 3,
				hairless = true, -- a shaved head under the market's lanterns
				hair = 1, -- black (the beard)
				colors = { 17, 2, 18 }, -- orange, red, white
				pieces = {
					suit = "Plain Tee",
					feet = "Armored Boots",
					beard = "Full Black Trimmed Beard", -- a Roblox catalog beard
					visage = "Friendly Grin", -- Roblox catalog face
				},
				tints = {},
				mats = {},
			},
		},
		Delphine = {
			name = "DELPHINE THE SUB PILOT",
			anchor = "site",
			site = "ZoneZodiacDock",
			color = { 80, 200, 230 },
			style = "person",
			blip = "guideLodestar",
			none = {
				hero = "My tours need a real hero. Come back when the bay knows your name!",
				villain = "Nothing here for you yet. Come back when the bay has heard of you.",
			},
			portrait = {
				bg = { 10, 60, 90 },
				skin = { 200, 150, 110 },
				hair = { 230, 225, 215 },
				shape = "ring",
				extras = {},
			},
			look = {
				gender = 2,
				build = 1,
				height = 4,
				skin = 3,
				hair = 18, -- white (platinum)
				colors = { 8, 4, 18 }, -- teal, gold, white
				pieces = {
					suit = "Plain Tee",
					feet = "Armored Boots",
					visage = "Check It", -- Roblox catalog face
					hair = "Platinum Blonde Bundles", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		Hazel = {
			name = "HAZEL THE SHEPHERD",
			anchor = "site",
			site = "ZoneZwoolFold",
			color = { 140, 200, 90 },
			style = "person",
			blip = "guideLodestar",
			none = {
				hero = "My flock needs a real hero. Come back when the county knows your name!",
				villain = "Nothing here for you yet. Come back when the county has heard of you.",
			},
			portrait = {
				bg = { 60, 100, 40 },
				skin = { 160, 110, 80 },
				hair = { 40, 30, 25 },
				shape = "short",
				extras = {},
			},
			look = {
				gender = 2,
				build = 1,
				height = 3,
				skin = 4,
				hair = 1, -- black
				colors = { 7, 16, 18 }, -- green, brown, white
				pieces = {
					suit = "Plain Tee",
					feet = "Armored Boots",
					visage = "Freckled Grin", -- Roblox catalog face
					hair = "Black Trendy Messy Buns", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		Roxie = {
			name = "ROXIE THE TRUCK DRIVER",
			anchor = "site",
			site = "ZoneZwRallyPits",
			color = { 240, 90, 60 },
			style = "person",
			blip = "guideLodestar",
			none = {
				hero = "The rally needs a real hero. Come back when the quarry knows your name!",
				villain = "Nothing here for you yet. Come back when the quarry has heard of you.",
			},
			portrait = {
				bg = { 90, 40, 30 },
				skin = { 240, 200, 170 },
				hair = { 200, 60, 40 },
				shape = "short",
				extras = {},
			},
			look = {
				gender = 2,
				build = 2,
				height = 4,
				skin = 2,
				hair = 2, -- red
				colors = { 2, 1, 18 }, -- red, black, white
				pieces = {
					suit = "Plain Tee",
					feet = "Armored Boots",
					visage = "Laughing Fun", -- Roblox catalog face
					hair = "Braided Ponytail Redhead", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		Ingrid = {
			name = "INGRID THE SKATE COACH",
			anchor = "site",
			site = "ZoneZwRink",
			color = { 140, 200, 250 },
			style = "person",
			blip = "guideLodestar",
			none = {
				hero = "My rink needs a real hero. Come back when the county knows your name!",
				villain = "Nothing here for you yet. Come back when the county has heard of you.",
			},
			portrait = {
				bg = { 30, 60, 100 },
				skin = { 240, 210, 190 },
				hair = { 240, 220, 170 },
				shape = "short",
				extras = {},
			},
			look = {
				gender = 2,
				build = 1,
				height = 4,
				skin = 1,
				hair = 4, -- gold
				colors = { 5, 18, 3 }, -- blue, white, light blue
				pieces = {
					suit = "Plain Tee",
					feet = "Armored Boots",
					visage = "Smiling Girl", -- Roblox catalog face
					hair = "Straight Blonde Hair", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		Kailani = {
			name = "KAILANI THE PEARL FARMER",
			anchor = "site",
			site = "ZoneZwPearlFarm",
			color = { 240, 220, 230 },
			style = "person",
			blip = "guideLodestar",
			none = {
				hero = "My oysters need a real hero. Come back when the bay knows your name!",
				villain = "Nothing here for you yet. Come back when the bay has heard of you.",
			},
			portrait = {
				bg = { 20, 70, 90 },
				skin = { 170, 120, 90 },
				hair = { 30, 25, 25 },
				shape = "short",
				extras = {},
			},
			look = {
				gender = 2,
				build = 2,
				height = 4,
				skin = 4,
				hair = 1, -- black
				colors = { 8, 18, 11 }, -- teal, white, pink
				pieces = {
					suit = "Plain Tee",
					feet = "Armored Boots",
					visage = "Joyful Smile", -- Roblox catalog face
					hair = "Long Straight Hair (Black)", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		Daisy = {
			name = "DAISY THE PONY RESCUER",
			anchor = "site",
			site = "ZoneZwPaddock",
			color = { 250, 200, 90 },
			style = "person",
			blip = "guideLodestar",
			none = {
				hero = "My ponies need a real hero. Come back when the county knows your name!",
				villain = "Nothing here for you yet. Come back when the county has heard of you.",
			},
			portrait = {
				bg = { 90, 70, 30 },
				skin = { 230, 190, 160 },
				hair = { 160, 60, 40 },
				shape = "short",
				extras = {},
			},
			look = {
				gender = 2,
				build = 2,
				height = 3,
				skin = 2,
				hair = 2, -- red
				colors = { 4, 16, 18 }, -- gold, brown, white
				pieces = {
					suit = "Plain Tee",
					feet = "Armored Boots",
					visage = "Freckled Grin", -- Roblox catalog face
					hair = "Belle Of Belfast Long Red Hair", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		Petra = {
			name = "PETRA THE CLIMBING COACH",
			anchor = "site",
			site = "ZoneZwCragWall",
			color = { 90, 200, 160 },
			style = "person",
			blip = "guideLodestar",
			none = {
				hero = "The wall needs a real hero. Come back when the city knows your name!",
				villain = "Nothing here for you yet. Come back when the quarry has heard of you.",
			},
			portrait = {
				bg = { 40, 90, 80 },
				skin = { 200, 150, 110 },
				hair = { 30, 25, 25 },
				shape = "slick",
				extras = {},
			},
			look = {
				gender = 2,
				build = 2,
				height = 3,
				skin = 3,
				hair = 1, -- black
				colors = { 7, 13, 18 }, -- green, orange, white
				pieces = {
					suit = "Plain Tee",
					feet = "Armored Boots",
					visage = "Happy Wink", -- Roblox catalog face
					hair = "Blonde Action Ponytail", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		Lottie = {
			name = "LOTTIE OF THE CAROUSEL",
			anchor = "site",
			site = "ZoneZwzCarousel",
			color = { 210, 40, 50 },
			style = "person",
			blip = "guideLodestar",
			none = {
				hero = "The carousel needs a real hero. Come back when the city knows your name!",
				villain = "Nothing here for you yet. Come back when the park has heard of you.",
			},
			portrait = {
				bg = { 120, 30, 40 },
				skin = { 160, 105, 70 },
				hair = { 24, 24, 28 },
				shape = "long",
				extras = {},
			},
			look = {
				gender = 2,
				build = 2,
				height = 3,
				skin = 5,
				hair = 1, -- black
				colors = { 1, 18, 11 }, -- red, white, navy
				pieces = {
					suit = "Plain Tee",
					feet = "Armored Boots",
					visage = "Angelic", -- Roblox catalog face
					hair = "Black Ponytail", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		Wendell = {
			name = "WENDELL THE GROUNDSMAN",
			anchor = "site",
			site = "ZoneZwzFountain",
			color = { 70, 130, 70 },
			style = "person",
			blip = "guideLodestar",
			none = {
				hero = "The fountain needs a real hero. Come back when the city knows your name!",
				villain = "Nothing here for you yet. Come back when the park has heard of you.",
			},
			portrait = {
				bg = { 40, 90, 50 },
				skin = { 241, 194, 160 },
				hair = { 110, 70, 40 },
				shape = "short",
				extras = {},
			},
			look = {
				gender = 1,
				build = 2,
				height = 4,
				skin = 2,
				hair = 16, -- brown
				colors = { 7, 4, 16 }, -- green, gold, brown
				pieces = {
					suit = "Plain Tee",
					feet = "Armored Boots",
					visage = "Joyful Smile", -- Roblox catalog face
					hair = "Hair Base In Brown", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		Olive = {
			name = "OLIVE THE BANDLEADER",
			anchor = "site",
			site = "ZoneZwzzBandshell",
			color = { 200, 40, 50 },
			style = "person",
			blip = "guideLodestar",
			none = {
				hero = "The concert needs a real hero. Come back when the city knows your name!",
				villain = "Nothing here for you yet. Come back when the park has heard of you.",
			},
			portrait = {
				bg = { 120, 30, 40 },
				skin = { 198, 140, 100 },
				hair = { 250, 220, 120 },
				shape = "messy",
				extras = {},
			},
			look = {
				gender = 2,
				build = 2,
				height = 3,
				skin = 4,
				hair = 6, -- blonde
				colors = { 1, 4, 18 }, -- red, gold, white
				pieces = {
					suit = "Plain Tee",
					feet = "Armored Boots",
					visage = "Smiling Girl", -- Roblox catalog face
					hair = "Blonde Curly Celebrity Hair", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		Greta = {
			name = "GRETA THE CHESS CHAMP",
			anchor = "site",
			site = "ZoneZwzzzChess",
			color = { 60, 110, 170 },
			style = "person",
			blip = "guideLodestar",
			none = {
				hero = "The chess club needs a real hero. Come back when the city knows your name!",
				villain = "Nothing here for you yet. Come back when the park has heard of you.",
			},
			portrait = {
				bg = { 40, 60, 100 },
				skin = { 224, 172, 130 },
				hair = { 30, 30, 35 },
				shape = "short",
				extras = {},
			},
			look = {
				gender = 2,
				build = 2,
				height = 3,
				skin = 3,
				hair = 22, -- black
				colors = { 5, 22, 16 }, -- blue, black, brown
				pieces = {
					suit = "Plain Tee",
					feet = "Armored Boots",
					visage = "Smile", -- Roblox catalog face
					hair = "Black Ponytail", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		Penny = {
			name = "PENNY",
			anchor = "site",
			site = "ComicShop",
			color = { 255, 150, 200 },
			style = "person",
			blip = "guideLodestar",
			none = {
				hero = "You're new! Do a few more rescues and I'll start your fan club. I'm SO ready.",
				villain = "Um. This is a hero fan club. Villains have their own. Probably. Bye!",
			},
			portrait = {
				bg = { 90, 40, 80 },
				skin = { 240, 200, 170 },
				hair = { 250, 220, 120 },
				shape = "messy",
				extras = {},
			},
			look = {
				gender = 2,
				build = 1,
				height = 2,
				skin = 2,
				hair = 7, -- blonde
				colors = { 14, 10, 18 }, -- pink, blue, white
				pieces = {
					suit = "Varsity Jacket",
					feet = "High Tops",
					hat = "Headphones",
					visage = "Glee", -- Roblox catalog face
					hair = "Blonde Flowy Pigtails", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- The Ghost Ferry's giver (Vigil only, 2026-11-22): Juniper, who keeps her grandpa's harbour light. A
		-- Syndicate player gets her `none` line.
		Juniper = {
			name = "MAISIE", -- (2026-11-22) shown as Maisie: Juniper is June Crane's name in the lore; the id stays
			anchor = "site",
			site = "HarbourLight",
			color = { 255, 210, 120 },
			style = "person",
			blip = "guideLodestar",
			none = {
				hero = "The light's quiet tonight. Come back when you've seen a bit more of the city, hero.",
				villain = "Grandpa said never let a Syndicate type up the light. Sorry. Off you go.",
			},
			portrait = {
				bg = { 20, 50, 80 },
				skin = { 220, 170, 130 },
				hair = { 180, 60, 40 },
				shape = "messy",
				extras = {},
			},
			look = {
				gender = 2,
				build = 2,
				height = 3,
				skin = 3,
				hair = 24, -- red
				colors = { 28, 11, 18 }, -- mustard, navy, white
				pieces = {
					suit = "Sweater",
					feet = "Tall Boots",
					neck = "Kerchief",
					visage = "Smiling Girl", -- Roblox catalog face
					hair = "Red Long Hair", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- Showstopper's giver (Syndicate only, 2026-11-22): Roxy Rumour, host of the Rumour Mill, the Syndicate's
		-- gossip show and tip line. A Vigil hero gets her `none` line.
		Roxy = {
			name = "ROXY RUMOUR",
			anchor = "site",
			site = "GossipMill",
			color = { 255, 90, 150 },
			style = "person",
			blip = "guideInsider",
			none = {
				hero = "A hero on my show? Darling, the ratings would never recover. Shoo!",
				villain = "Nobody knows your name yet, darling. Make some noise and come back.",
			},
			portrait = {
				bg = { 80, 20, 60 },
				skin = { 150, 100, 70 },
				hair = { 30, 20, 20 },
				shape = "slick",
				extras = {},
			},
			look = {
				gender = 2,
				build = 2,
				height = 4,
				skin = 6,
				hair = 22, -- black
				colors = { 37, 22, 4 }, -- magenta, black, gold
				pieces = {
					suit = "Tuxedo",
					feet = "Loafers",
					wrist = "Bangles",
					ears = "Gem Studs",
					visage = "Know-It-All Grin", -- Roblox catalog face
					hair = "Supermodel Sidepart Hair (Black)", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		-- Gale Warning's giver (the free event, missions lane 2026-11-23, EL 873): Winnie Weatherby, BHN 24's weather
		-- presenter, on the station's weather desk relay by the studio door (she is up on the roof with her
		-- instruments, so she is a radio voice: `relay`, the box in its Blender look, Art.SiteProps). Placed only while the event is
		-- open (Config.SideQuests.events, SideQuestPlan.eventOpen).
		WeatherDesk = {
			name = "WINNIE WEATHERBY",
			anchor = "site",
			site = "Studio",
			dx = 6, -- beside Nora's door, not on it
			event = true,
			color = { 170, 240, 200 }, -- Gale's mint air
			style = "radio",
			relay = true,
			blip = "radio",
			none = {
				text = "BHN 24 weather desk. Skies are calm today. Check back when the wind acts up!",
			},
			portrait = {
				bg = { 40, 90, 110 },
				skin = { 200, 150, 110 },
				hair = { 230, 200, 120 },
				shape = "messy",
				extras = { "headset" },
			},
		},
	},

	chains = {
		-- PLACEHOLDER TEXT (Dev only): "Framework sample", 5 steps that run every runtime path once (talk, a
		-- fight and a heist run, an incident and a chase, a pocket run, the finale with its name card and a
		-- scene). Real chains come in build plan step 11.
		{
			id = "Sample",
			bit = 1,
			name = "Framework sample",
			layer = "district",
			district = "Downtown",
			giver = "SampleGiver",
			dev = true,
			unlock = { level = 1 },
			villain = { name = "THE TEST VILLAIN", title = "FRAMEWORK SAMPLE" },
			reward = { share = 2, emote = "Bow" },
			lines = {
				offer = {
					hero = "Sample chain. Five steps to test the framework.",
					villain = "Sample chain. Five jobs to test the framework.",
				},
				resume = { text = "Back for the sample? Pick up where you left off." },
				done = { text = "Sample done. Every step kind ran." },
			},
			steps = {
				{
					hero = { kind = "talk", text = "Sample: talk to the test giver" },
					villain = { kind = "talk", text = "Sample: talk to the test giver" },
					lines = {
						{
							who = "SampleGiver",
							hero = "Step one: talk. Done.",
							villain = "Step one: talk. Done.",
						},
					},
				},
				{
					hero = {
						kind = "fight",
						squads = { { "BurglarBot", 3 } },
						range = { 60, 150 },
						text = "Sample: stop the robots",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Sample: run the loot to the drop",
					},
					lines = { { who = "patch", text = "Sample radio line: each side has its own job here." } },
				},
				{
					hero = { kind = "incident", count = 1, text = "Sample: clear an incident" },
					villain = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Sample: catch the runner bot",
					},
				},
				{
					hero = {
						kind = "pocket",
						layout = "arena",
						minutes = 8,
						text = "Sample: clear the pocket",
						villainText = "Sample: clear the pocket",
						steps = {
							{
								kind = "defeat",
								squads = { { "SparkDrone", 4 } },
								text = "Sample: beat the drones",
							},
							{
								kind = "boss",
								enemy = "Captain",
								hpMult = 3,
								text = "Sample: beat the captain",
							},
						},
					},
					villain = "same", -- the hero's goal, shared (see SideQuestPlan.goal)
				},
				{
					hero = {
						kind = "finale",
						enemy = "NullSentinel",
						hpMult = 4,
						adds = { { "SparkDrone", 3 } },
						range = { 80, 180 },
						text = "Sample: beat the test villain",
						villainText = "Sample: beat the test villain",
					},
					villain = "same",
					scene = "cityWatch",
				},
			},
		},

		-- Downtown chain 1 (nate's lore, build plan step 11): The Hero Academy. nate's draft: "A famous fake runs a
		-- 'hero academy' that secretly recruits kids with Sparks (ties to Crane). Headmaster Halo, a fake teacher
		-- hero." 8 quests (the draft's count). Halo Academy, a free hero school in an existing Downtown building,
		-- measures every new kid's Spark; the "honours class" goes down hidden stairs to a Crane copier workshop.
		-- The Vigil photograph the recruiters, get a field trip home, find the runaway student Wren, free the kids
		-- and put the proof on every screen; the Dread Syndicate steal the Spark files, rob the bursar bot, fence
		-- the list, rip out the copier cores and loot the tuition safes. Both crack Halo's face at the end.
		{
			id = "HeroAcademy",
			bit = 2,
			name = "The Hero Academy",
			layer = "district",
			district = "Downtown",
			giver = "Gus",
			site = "Academy",
			unlock = { story = 2 }, -- after Act 1's Safehouse
			villain = { name = "HEADMASTER HALO", title = "THE FAKE TEACHER" },
			reward = { share = 3, title = "Class Dismissed", style = "CrackedHalo" },
			-- the Journal page: one line of the story so far, by side
			blurb = {
				hero = "Halo Academy trains Spark kids for free. Some come back from class... different.",
				villain = "Halo Academy sits on Spark files, Crane tech and a vault. Help yourself.",
			},
			lines = {
				offer = {
					hero = "You look like the real thing. Halo Academy takes Spark kids, and some don't come back right.",
					villain = "You look like trouble. Good. Halo owes me three years of pay, and his vault is right here.",
				},
				resume = {
					hero = "Back again? Those kids are still in there. Let's go.",
					villain = "Back for the rest of the loot? It isn't going anywhere. Neither is Halo.",
				},
				done = {
					hero = "The kids are home and the halls are quiet. Not bad, hero. Not bad at all.",
					villain = "Vault's empty, Halo's scrap and I got my pay. Pleasure doing crimes with you.",
				},
			},
			steps = {
				-- 1. Enrolment day: the academy at the gates, Gus's story
				{
					hero = { kind = "talk", text = "Hear Janitor Gus out at Halo Academy" },
					villain = { kind = "talk", text = "Get Janitor Gus's tip at Halo Academy" },
					scene = "academyGates",
					lines = {
						{
							who = "Gus",
							hero = "Every Spark kid gets free lessons. The honours class goes downstairs. Nobody comes up the same.",
							villain = "Halo keeps a vault, a list of every Spark kid and a basement nobody's allowed in. Interested?",
						},
						{
							who = "patch",
							hero = "Headmaster Halo? He's on every cereal box. Free hero school for Spark kids? Too good to be true.",
							villain = "Free tuition for Spark kids? Nobody gives anything away for free. Find the angle.",
						},
					},
				},
				-- 2. The Vigil expose the recruiters; the Syndicate steal the Spark files
				{
					hero = {
						kind = "photo",
						count = 3,
						range = { 40, 140 },
						text = "Photograph Halo's recruiter bots",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 60, 180 },
						guards = { "BurglarBot", 2 },
						text = "Swipe the academy's Spark files",
					},
					lines = {
						{
							who = "patch",
							hero = "Those 'recruiters' handing out flyers are robots. Get them on camera. Proof first!",
							villain = "Those files list every Spark kid in the city. That list is worth a fortune.",
						},
					},
				},
				-- 3. A field trip to nowhere / the bursar bot with the vault key
				{
					hero = {
						kind = "escort",
						goal = 160,
						speed = 9,
						near = 40,
						text = "Get the field trip bus home safe",
					},
					villain = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Catch the bursar bot with the vault key",
					},
					lines = {
						{
							who = "lodestar",
							hero = "A field trip with no teachers on board? Stay on that bus, kid. I'll watch the roofs.",
							villain = "That bursar bot carries Halo's vault key. Whatever you want it for, don't hurt the kids.",
						},
						{
							who = "patch",
							hero = "The honours class is on a bus to the docks. The docks! Get it home!",
							villain = "The key's on the run. Catch that bot and the vault is ours.",
						},
					},
				},
				-- 4. The runaway student / fence the files
				{
					hero = {
						kind = "find",
						range = { 100, 250 },
						witness = true,
						text = "Find Wren, the student who ran away",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Fence the Spark files at the drop",
					},
					lines = {
						{
							who = "patch",
							hero = "One kid ran from the honours class. Wren. Her phone pinged somewhere around here.",
							villain = "Buyer's waiting at the drop. Bring the files and don't get followed.",
						},
					},
				},
				-- 5. Inside Halo Academy: classrooms, the training hall and the workshop under it
				{
					hero = {
						kind = "pocket",
						layout = "academy",
						minutes = 12,
						text = "Get inside Halo Academy",
						villainText = "Break into Halo Academy",
						steps = {
							{
								kind = "defeat",
								room = 1,
								squads = { { "ShieldBearer", 2 }, { "BurglarBot", 2 } },
								text = "Clear the hall monitor bots from class",
								villainText = "Scrap the hall monitor bots",
							},
							{
								kind = "hold",
								at = "hall",
								points = 1,
								seconds = 20,
								radius = 16,
								waves = { { "SparkDrone", 3 } },
								waveGap = 10,
								text = "Shield the students in the training hall",
								villainText = "Hold the gym while the vault drill runs",
							},
							{
								kind = "reach",
								at = "workshop",
								text = "Take the hidden stairs under the gym",
								villainText = "Follow the stairs to the real money",
							},
							{
								kind = "break",
								list = "pods",
								points = 4,
								hits = 3,
								text = "Smash the Spark scanners. Free the kids!",
								villainText = "Rip the copier cores out of the scanners",
							},
							{
								kind = "boss",
								enemy = "Grappler",
								hpMult = 3,
								adds = { "SparkDrone", 2 },
								text = "Beat the workshop's foreman bot",
								villainText = "Scrap the foreman bot for parts",
							},
						},
					},
					villain = "same",
					scene = "wrenStory",
					lines = {
						{
							who = "wren",
							hero = "He measured my Spark with a machine. Then a robot used MY powers! The workshop is under the gym.",
							villain = "You're not heroes, are you? Doesn't matter. The workshop's under the gym. Please hurry.",
						},
					},
				},
				-- 6. Out with the kids / out with the cores; Halo on the school speakers
				{
					hero = { kind = "carry", range = { 80, 160 }, text = "Fly a freed kid to safety" },
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Rush the copier cores to your fence",
					},
					lines = {
						{
							who = "halo",
							text = "Attention, students. We have intruders. Detention is now... permanent.",
						},
						{
							who = "lodestar",
							hero = "That workshop copies kids' Sparks. That's Crane's work. I'd bet my cape on it.",
							villain = "Copier cores, in your hands. I don't like it. Just keep them away from kids.",
						},
					},
				},
				-- 7. The proof on every screen / the tuition safes
				{
					hero = {
						kind = "hold",
						seconds = 20,
						radius = 10,
						high = true,
						text = "Guard Patch's uplink on the roof",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 60, 160 },
						guards = { "ShieldBearer", 1 },
						text = "Loot Halo's tuition safes",
					},
					lines = {
						{
							who = "patch",
							hero = "Uploading the workshop footage. Twenty seconds and every screen in the city sees it!",
							villain = "Halo's emptying his tuition safes before he runs. Beat him to them.",
						},
						{
							who = "wren",
							hero = "Everyone at school is watching the feed. They believe us now!",
							villain = "Everyone's watching the feed. Nobody's watching the safes. Clever.",
						},
					},
				},
				-- 8. The finale: Headmaster Halo on the academy steps
				{
					hero = {
						kind = "finale",
						enemy = "HeadmasterHalo",
						hpMult = 2,
						adds = { { "ShieldBearer", 2 }, { "SparkDrone", 2 } },
						range = { 60, 140 },
						text = "Crack Headmaster Halo's face. Class dismissed!",
						villainText = "Topple Headmaster Halo and take his school",
					},
					villain = "same",
					scene = "haloBell",
					lines = {
						{
							who = "halo",
							hero = "You think you can teach ME a lesson? Class is in session!",
							villain = "Thieves in my halls? You'll be graded on a curve. A FALLING curve!",
						},
					},
				},
			},
		},

		-- Downtown chain 2 (nate's lore, build plan step 11): The Gala Heist with Rooftop Racers. nate's pick: "A
		-- costumed crew hits the museum, the opera and the bank, and escapes each time by racing across the
		-- rooftops, so you chase them over the skyline." Villains Madame Masque-a-rade and Redline. 8 quests (the
		-- draft's count). Madame Masque-a-rade plans the jobs and leads the masked crew (the heist half); Redline
		-- runs the getaways over the roofs (the racers' half). Both fight in powered suits, so the fights are
		-- machines that spark apart (nate's rule: machine enemies). Standalone: not Crane's. The Vigil stop the
		-- robberies and chase the crew down; the Dread Syndicate rob the robbers and race them for the loot. Both
		-- face Redline, then Madame Masque-a-rade herself, at the racers' meet.
		{
			id = "GalaHeist",
			bit = 3,
			name = "The Gala Heist",
			layer = "district",
			district = "Downtown",
			giver = "Benny",
			site = "Gala",
			unlock = { story = 2, level = 5 }, -- after Act 1's Safehouse; level 5 for Uptown's floor (the bank)
			villain = { name = "MADAME MASQUE-A-RADE", title = "THE MASKED THIEF" },
			reward = { share = 3, title = "Curtain Call", style = "MasqueradeMask" },
			blurb = {
				hero = "A masked crew robs the city's grandest nights, then races off over the roofs.",
				villain = "A masked crew is robbing the city's richest nights. Rob them first.",
			},
			lines = {
				offer = {
					hero = "You look quick. Masked thieves hit the gala tonight and fled over the roofs. Help me stop them?",
					villain = "You look crooked. Good. A masked crew's robbing the gala. Rob them first and cut me in.",
				},
				resume = {
					hero = "Back? The masks are still out there. So are the racers.",
					villain = "Back for your cut? The crew's still loaded. Go take it.",
				},
				done = {
					hero = "Masks off, engines cold. The city sleeps easy tonight. Thanks, hero.",
					villain = "The crew's loot is yours and my tips are fat. Encore any time.",
				},
			},
			steps = {
				-- 1. Gala night: the museum's treasures under the marquee; Benny saw the masks
				{
					hero = { kind = "talk", text = "Meet Valet Benny at the Museum Gala" },
					villain = { kind = "talk", text = "Get Valet Benny's tip at the Museum Gala" },
					at = "Gala",
					scene = "galaNight",
					lines = {
						{
							who = "Benny",
							hero = "Masked guests, no invitations, and a racer idling on every roof. Tonight they rob the gala.",
							villain = "Masked crew, museum jewels, rooftop getaway. You want in before they cash out?",
						},
						{
							who = "patch",
							hero = "The City Museum's gala, the opera, and Brightharbor Bank all this week. Big targets.",
							villain = "Gala, opera, then the bank? Somebody's planned a whole heist season.",
						},
					},
				},
				-- 2. The museum job: the Vigil stop the crew; the Syndicate snatch the jewels first
				{
					hero = {
						kind = "fight",
						home = true,
						squads = { { "BurglarBot", 3 }, { "SneakBot", 2 } },
						text = "Stop the masked crew robbing the gala",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 30, 90 },
						guards = { "BurglarBot", 2 },
						text = "Snatch the museum's jewels before the crew",
					},
					at = "Gala",
					lines = {
						{
							who = "masque",
							hero = "Bonsoir, darlings! Do enjoy the show. My crew will be taking the jewels.",
							villain = "A rival in a cheap mask? How sweet. The jewels are spoken for, darling.",
						},
					},
				},
				-- 3. The first getaway: over Downtown's roofs toward the racers' meet
				{
					hero = {
						kind = "race",
						course = "GalaRun",
						checkpoints = 7,
						time = 80,
						text = "Chase the crew's racer over the rooftops",
						villainText = "Race the crew's runner to the loot drop",
					},
					villain = "same",
					at = "Gala",
					lines = {
						{
							who = "redline",
							text = "Catch me? On MY roofs? Cute. Every jump's a Leap. Try to keep up.",
						},
						{
							who = "patch",
							hero = "That racer is Redline. He runs the getaways. Follow the rings!",
							villain = "That racer is Redline, the crew's driver. Beat him to the drop!",
						},
					},
				},
				-- 4. Opera night on the gala stage: the Vigil shield the audience; the Syndicate find the stash
				{
					hero = {
						kind = "hold",
						home = true,
						seconds = 25,
						radius = 14,
						text = "Shield the opera's audience from the smoke bombs",
					},
					villain = {
						kind = "find",
						range = { 60, 160 },
						text = "Find where the crew stashed the opera loot",
					},
					at = "Gala",
					lines = {
						{
							who = "masque",
							text = "Tonight's aria is called Hand Over the Diamonds. Masks on, my darlings!",
						},
						{
							who = "Benny",
							hero = "Smoke on the stage! Keep the crowd calm. I'll get the doors.",
							villain = "The crew swapped the diva's diamonds while everyone watched the smoke. Find the stash!",
						},
					},
				},
				-- 5. The second getaway: catch the runner over the roofs
				{
					hero = {
						kind = "chase",
						course = "OperaRun",
						enemy = "SneakBot",
						hops = 5,
						speed = 24,
						text = "Catch the runner with the opera's diamonds",
						villainText = "Catch the runner and keep the diamonds",
					},
					villain = "same",
					at = "Gala",
					lines = {
						{
							who = "redline",
							hero = "My runner's faster than your whole team, hero. Bye now!",
							villain = "Stealing from thieves? Respect. You still won't catch my runner.",
						},
						{
							who = "lodestar",
							hero = "Rooftop crews always run the same line. Cut the corners, kid.",
							villain = "Stealing from thieves is still stealing. Just keep the civilians out of it.",
						},
					},
				},
				-- 6. The bank job in Uptown: the Vigil fly a teller out; the Syndicate crack the vault first
				{
					hero = {
						kind = "carry",
						range = { 60, 160 },
						text = "Fly a trapped teller out of the bank",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 30, 100 },
						guards = { "ShieldBearer", 1 },
						text = "Empty the vault before the crew does",
					},
					at = "Bank",
					scene = "bankJob",
					lines = {
						{
							who = "masque",
							text = "The grand finale: Brightharbor Bank! No encores. Well... maybe one.",
						},
						{
							who = "patch",
							hero = "They're in the bank, right under Crane Tower. Tellers are trapped inside!",
							villain = "The bank's vault is open and the crew's busy. Go, go, go!",
						},
					},
				},
				-- 7. The last getaway: over Uptown's skyline
				{
					hero = {
						kind = "race",
						course = "BankRun",
						checkpoints = 7,
						time = 80,
						text = "Chase the bank crew over Uptown's rooftops",
						villainText = "Beat the bank crew across Uptown's roofs",
					},
					villain = "same",
					at = "Bank",
					lines = {
						{
							who = "redline",
							text = "New skyline, same result. Last one to the meet buys the fuel!",
						},
						{
							who = "Benny",
							hero = "They always end up at the racers' meet. That's where they split the take.",
							villain = "Win this and the whole take's waiting at the racers' meet. Cut me in!",
						},
					},
				},
				-- 8. The finale at the racers' meet: Redline, then Madame Masque-a-rade herself
				{
					hero = {
						kind = "finale",
						enemy = "Redline",
						hpMult = 3,
						card = { name = "REDLINE", title = "KING OF THE ROOFTOPS" },
						adds = { { "BurglarBot", 2 }, { "SneakBot", 2 } },
						encore = { enemy = "MasqueARade", hpMult = 3, adds = { { "SneakBot", 2 } } },
						range = { 10, 40 },
						text = "Stop Redline, then Madame Masque-a-rade",
						villainText = "Beat Redline and Madame Masque-a-rade for the take",
					},
					villain = "same",
					at = "MeetUp",
					scene = "curtainCall",
					lines = {
						{
							who = "redline",
							hero = "End of the line, hero. Nobody passes Redline on the last lap!",
							villain = "Want the take? Win it. Last race, winner keeps everything!",
						},
						{
							who = "masque",
							text = "Bravo! Bravo! Now for my favourite part of the show. The curtain call!",
						},
					},
				},
			},
		},

		-- Suburbs chain (nate's lore, build plan step 11): Wind-Up Lane. nate's draft: "A powered kid's tantrums are
		-- bringing toys and lawn gnomes to life across the neighborhood. The Toymaker, an old inventor using the
		-- kid." 8 quests (the draft's count). Toby's Spark makes clockwork run when he is upset; the Toymaker, who
		-- runs Tick-Tock Toys, gave him a wind-up bear, keeps him crying and drinks the winding through a machine in
		-- his basement (the Tantrum Tap) to power a clockwork army. The Vigil stop the toys, find Toby, get the
		-- kids home, shield him inside the shop, smash the Tap and help him calm down; the Dread Syndicate grab
		-- the gold mainsprings, steal the basement key, fence the springs, rip out the Tap's gold and lift the
		-- blueprints. Both topple the Toymaker's giant at the end. Standalone: no Crane in it.
		{
			id = "WindUpLane",
			bit = 4,
			name = "Wind-Up Lane",
			layer = "district",
			district = "Suburbs",
			giver = "Scoops",
			site = "ToyShop",
			unlock = { story = 2, level = 5 }, -- after Act 1's Safehouse, at the Suburbs' level floor
			villain = { name = "THE TOYMAKER", title = "THE OLD INVENTOR" },
			reward = { share = 3, title = "Unwound", style = "ClockworkPack" },
			blurb = {
				hero = "Toys and lawn gnomes are coming alive in the Suburbs. A crying kid is always nearby.",
				villain = "An old toymaker found a way to power clockwork with a kid's Spark. Steal it all.",
			},
			lines = {
				offer = {
					hero = "Toys are walking on this street, hero. And every time, little Toby is crying nearby. Help?",
					villain = "The old toymaker's basement is full of gold clockwork. My truck's fast. Want in?",
				},
				resume = {
					hero = "Back again? The toys are still winding up out there. Let's go.",
					villain = "Back for more gold? The Toymaker's still got plenty.",
				},
				done = {
					hero = "Toby's laughing again and the gnomes are just gnomes. Ice cream's on me, hero.",
					villain = "Gold, blueprints and a whole toy army. And free ice cream. Best job ever.",
				},
			},
			steps = {
				-- 1. Afternoon on the Lane: Scoops's story outside Tick-Tock Toys
				{
					hero = { kind = "talk", text = "Hear Scoops out at Tick-Tock Toys" },
					villain = { kind = "talk", text = "Get Scoops's tip at Tick-Tock Toys" },
					scene = "tickTockLane",
					lines = {
						{
							who = "Scoops",
							hero = "Gnomes walking. Toy soldiers marching. And little Toby is always crying nearby. It's not right.",
							villain = "Tick-Tock Toys has a basement full of gold clockwork, and the old man is up to something.",
						},
						{
							who = "patch",
							hero = "Toys coming alive in the Suburbs? Okay. That's either a Spark or I need more sleep.",
							villain = "Clockwork that walks on its own? Somebody's going to sell that tech. Make it us.",
						},
					},
				},
				-- 2. The toy stampede / the gold mainsprings
				{
					hero = {
						kind = "fight",
						squads = { { "WindupToy", 6 } },
						range = { 60, 150 },
						text = "Stop the wind-up toys stampeding the street",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 60, 180 },
						guards = { "WindupToy", 3 },
						text = "Grab the gold mainsprings from the toy crates",
					},
					lines = {
						{
							who = "patch",
							hero = "Tin soldiers, lawn gnomes and a plush bear with a bad attitude. Stop them before they reach the kids!",
							villain = "Every one of those toys runs on a gold mainspring. Actual gold! Grab the crates.",
						},
					},
				},
				-- 3. The boy who ran off / the runaway toy with the basement key
				{
					hero = {
						kind = "find",
						range = { 100, 250 },
						witness = true,
						text = "Find Toby, the boy who ran off crying",
					},
					villain = {
						kind = "chase",
						enemy = "WindupToy",
						hops = 5,
						speed = 20,
						text = "Catch the wind-up toy with the basement key",
					},
					lines = {
						{
							who = "Scoops",
							hero = "The Toymaker gave Toby another present, and it broke. Again. He ran off crying.",
							villain = "One of those toys carries the key to the Toymaker's basement. Don't let it get home!",
						},
						{
							who = "patch",
							hero = "Every time Toby cries, the toys wind up harder. Find him and the street calms down.",
							villain = "It hops when it's scared. Ha. Same as you when Lodestar shows up.",
						},
					},
				},
				-- 4. Toby's story begins; the kids home / fence the springs
				{
					hero = {
						kind = "escort",
						goal = 160,
						speed = 9,
						near = 40,
						text = "Get Scoops's truck of kids home safe",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Fence the gold mainsprings at the drop",
					},
					lines = {
						{
							who = "toby",
							hero = "I didn't mean to! When I get sad, the toys just... wake up. All of them.",
							villain = "Are you bad guys? You don't look like bad guys. You look like cool guys.",
						},
						{
							who = "lodestar",
							hero = "Toys are swarming the bus stop. Stay with that truck, kid. I'll watch the street.",
							villain = "Selling toy parts, are we? Fine. Just keep those things away from the kids.",
						},
					},
				},
				-- 5. Inside Tick-Tock Toys: the aisles, the playroom and the basement workshop under it
				{
					hero = {
						kind = "pocket",
						layout = "toyshop",
						minutes = 12,
						text = "Get inside Tick-Tock Toys",
						villainText = "Break into Tick-Tock Toys",
						steps = {
							{
								kind = "defeat",
								room = 1,
								squads = { { "WindupToy", 6 } },
								text = "Clear the toy soldiers from the aisles",
								villainText = "Scrap the toy guards in the aisles",
							},
							{
								kind = "hold",
								at = "playroom",
								points = 1,
								seconds = 20,
								radius = 16,
								waves = { { "WindupToy", 4 } },
								waveGap = 10,
								text = "Shield Toby in the playroom",
								villainText = "Hold the playroom while the till cracks",
							},
							{
								kind = "reach",
								at = "workshop",
								text = "Take the trapdoor under the counter",
								villainText = "Follow the trapdoor to the gold",
							},
							{
								kind = "break",
								list = "winders",
								points = 4,
								hits = 3,
								text = "Smash the Tantrum Tap's winders",
								villainText = "Rip the gold out of the Tantrum Tap",
							},
							{
								kind = "boss",
								enemy = "WindupToy",
								hpMult = 8,
								adds = { "WindupToy", 3 },
								text = "Beat the Toymaker's nutcracker captain",
								villainText = "Scrap the nutcracker captain for parts",
							},
						},
					},
					villain = "same",
					scene = "tobyStory",
					lines = {
						{
							who = "toby",
							hero = "He gave me a bear that winds up when I cry. Then he MAKES me cry. The machine is downstairs!",
							villain = "You want the gold? It's downstairs, in the crying machine. Break it too? Please?",
						},
					},
				},
				-- 6. Out of the shop: a scared kid / the springs to the truck; the Toymaker on his music box
				{
					hero = {
						kind = "carry",
						range = { 80, 160 },
						text = "Fly a scared kid out of the toy stampede",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Rush the gold springs to Scoops's truck",
					},
					lines = {
						{
							who = "toymaker",
							text = "Who's been stomping in my shop? Naughty, naughty! My toys will tuck you in!",
						},
						{
							who = "lodestar",
							hero = "A grown man making a kid cry for power. That's low. Even for this city.",
							villain = "That old man's machine runs on a kid's tears. Take his gold. Then end it.",
						},
					},
				},
				-- 7. Toby calms down / the Toymaker's blueprints
				{
					hero = {
						kind = "hold",
						seconds = 20,
						radius = 10,
						text = "Stay with Toby while he calms down",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 60, 160 },
						guards = { "WindupToy", 2 },
						text = "Swipe the Toymaker's toy army blueprints",
					},
					lines = {
						{
							who = "toby",
							hero = "Deep breaths, like Mom says. In... and out. Hey, look! The gnomes stopped moving!",
							villain = "You took his drawings? Good. Then nobody can make me cry for a machine again.",
						},
						{
							who = "patch",
							hero = "It's working! Toby's calm and the toys are winding down all over the street!",
							villain = "Those blueprints show a toy army on every street in the city. Don't tell Toby.",
						},
					},
				},
				-- 8. The finale: the Toymaker winds up his giant himself
				{
					hero = {
						kind = "finale",
						enemy = "WindupGiant",
						hpMult = 3,
						adds = { { "WindupToy", 4 } },
						range = { 60, 140 },
						text = "Topple the Wind-Up Giant. Game over, Toymaker!",
						villainText = "Topple the Toymaker and take his toy army",
					},
					villain = "same",
					scene = "windupGiant",
					lines = {
						{
							who = "toymaker",
							hero = "You took my little power source? Then I'll wind up the BIG one myself!",
							villain = "Thieves in MY toy box? Time for a play date with my biggest toy!",
						},
					},
				},
			},
		},

		-- Farmland's chain (nate's lore, build plan step 11, chain 4): The Harvest King. nate's draft: "A giant
		-- beast born from a crop-growing power is eating the farms. The Harvest King, a farmer who won't let anyone
		-- hurt his creation." 8 quests (the draft's count). After three dry summers a farmer's Spark woke: anything
		-- he touches grows. He grew a guardian for his fields, the Bramblebeast, a giant of vines and pumpkins,
		-- and it never stops eating. He calls himself the Harvest King, rigs his old farm machines into scarecrow
		-- bots and drives everyone else off the land. The Vigil save the farm folk and the town's grain; the Dread
		-- Syndicate steal his prize crops and his Spark seeds. Both face the beast at his farm (a cartoon creature:
		-- it bursts into light and shrinks back to a seed), then the King himself in his thresher suit (a machine).
		-- Standalone: not Crane's.
		{
			id = "HarvestKing",
			bit = 5,
			name = "The Harvest King",
			layer = "district",
			district = "Farmland",
			giver = "Dot",
			site = "Homestead",
			unlock = { story = 2, level = 12 }, -- after Act 1's Safehouse; level 12, Farmland's floor
			villain = { name = "THE HARVEST KING", title = "LORD OF THE FIELDS" },
			reward = { share = 3, title = "Uprooted", style = "HarvestCrown" },
			blurb = {
				hero = "A farmer's Spark grew a giant crop beast, and now it's eating every farm in sight.",
				villain = "A farmer's Spark grows anything, even monsters. His seeds are worth a fortune.",
			},
			lines = {
				offer = {
					hero = "A hero? Thank goodness. Something big as a barn ate my corn last night. And my tractor.",
					villain = "You look like you'd steal anything. Good. My neighbour grows gold out there. Take it all.",
				},
				resume = {
					hero = "Back? The ground's still shaking out there. Let's go.",
					villain = "Back for the rest of his harvest? It's ripe for the picking.",
				},
				done = {
					hero = "The beast's a seed again and my corn's growing back. Thank you, hero.",
					villain = "The King's off his throne and my fields are safe. I won't ask where his seeds went.",
				},
			},
			steps = {
				-- 1. Dusk at Furrow Farm: the beast's shadow over the fields, Dot's story
				{
					hero = { kind = "talk", text = "Hear Farmer Dot out at Furrow Farm" },
					villain = { kind = "talk", text = "Get Farmer Dot's tip at Furrow Farm" },
					at = "Homestead",
					scene = "farmDusk",
					lines = {
						{
							who = "Dot",
							hero = "It came at dusk. Big as a barn, made of vines, and it ATE my corn. My neighbour grew it.",
							villain = "My neighbour calls himself the Harvest King. His Spark grows anything. Even monsters.",
						},
						{
							who = "patch",
							hero = "A Spark that grows crops? That's a new one. Whatever he grew, it's hungry.",
							villain = "A Spark that grows anything? Giant pumpkins sell for a LOT. Just saying.",
						},
					},
				},
				-- 2. The beast's trail: the Vigil find the farmhand who saw it; the Syndicate grab the prize crops
				{
					hero = {
						kind = "find",
						range = { 30, 120 },
						witness = true,
						text = "Find the farmhand who saw the beast",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 30, 120 },
						guards = { "BurglarBot", 2 },
						text = "Grab the Harvest King's prize pumpkins",
					},
					at = "Fields",
					lines = {
						{
							who = "harvest",
							text = "Off my land! Every row out here belongs to the Harvest King!",
						},
						{
							who = "patch",
							hero = "A farmhand ran into the corn when it hit. Find him before it comes back!",
							villain = "Those prize pumpkins win every fair in the state. His scarecrow bots guard them.",
						},
					},
				},
				-- 3. Down the farm road: the Vigil get the farm folk to town; the Syndicate catch the seed runner
				{
					hero = {
						kind = "escort",
						road = true,
						goal = 160,
						speed = 9,
						near = 40,
						text = "Get the farm folk's truck down the road to town",
					},
					villain = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Catch the King's seed runner bot",
					},
					at = "FarmRoad",
					lines = {
						{
							who = "lodestar",
							hero = "Farm folk are leaving with what's left. Keep that truck rolling. I'll watch the fields.",
							villain = "That runner carries the King's seeds. Take them if you must. Leave the farm folk be.",
						},
						{
							who = "patch",
							hero = "The beast's tracks cross the farm road. Stay with the truck!",
							villain = "His seed runner bot is making for the road. Grab its seed pouch!",
						},
					},
				},
				-- 4. The scarecrow bots raid Dot's farm / sell the haul
				{
					hero = {
						kind = "fight",
						home = true,
						squads = { { "BurglarBot", 3 }, { "BruteBot", 1 } },
						text = "Scrap the scarecrow bots raiding Furrow Farm",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Sell the pumpkins and seeds at the crossroads",
					},
					at = "Homestead",
					lines = {
						{
							who = "harvest",
							text = "My scarecrow bots will see you off. Nobody touches the King's crops!",
						},
						{
							who = "Dot",
							hero = "They're in my yard! He wants every last farmer gone!",
							villain = "Buyer's waiting at the crossroads. Sell fast, before the King finds out.",
						},
					},
				},
				-- 5. The silo yard: the Vigil free a farmer from the vines; the Syndicate crack the seed vault.
				-- The Harvest King's comic page: how the drought woke his Spark.
				{
					hero = {
						kind = "carry",
						range = { 60, 160 },
						text = "Fly a farmer out of the beast's vines",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 20, 90 },
						guards = { "ShieldBearer", 1 },
						text = "Crack the King's silo vault for his Spark seeds",
					},
					at = "Silos",
					scene = "kingStory",
					lines = {
						{
							who = "harvest",
							text = "You don't understand! It's only hungry. I grew it to SAVE these farms!",
						},
						{
							who = "patch",
							hero = "Vines all over the silo yard, and somebody's caught in them. Fly him out!",
							villain = "His seed vault's in the silos. Those seeds would grow anything we wanted.",
						},
					},
				},
				-- 6. The town's last silo: the Vigil hold off the beast; the Syndicate run the seeds to a fence
				{
					hero = {
						kind = "hold",
						home = true,
						seconds = 25,
						radius = 14,
						text = "Shield the town's last silo from the beast",
					},
					villain = {
						kind = "race",
						checkpoints = 5,
						gap = 60,
						time = 50,
						text = "Run the stolen seeds over the fields to your fence",
					},
					at = "Silos",
					lines = {
						{
							who = "Dot",
							hero = "That silo feeds half the city this winter. Don't let it get eaten!",
							villain = "The beast's busy with the silo. Run the seeds now, while nobody's looking!",
						},
						{
							who = "lodestar",
							hero = "That's a living creature, kid, not a robot. Hold it off. It doesn't know any better.",
							villain = "That thing's alive, not some robot. Get your seeds and stay out of its way.",
						},
					},
				},
				-- 7. The King's Acre: the Vigil get his bots on camera; the Syndicate wreck his harvester rigs
				{
					hero = {
						kind = "photo",
						count = 3,
						range = { 40, 140 },
						text = "Photograph the King's bots wrecking farms",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "BruteBot", 1 },
						text = "Steal the fuel cells from his harvester rigs",
					},
					at = "KingsAcre",
					lines = {
						{
							who = "patch",
							hero = "The news says the farms just had a bad year. Get proof on camera!",
							villain = "No fuel, no harvester rigs. Pull the cells and his bots stop dead in the rows!",
						},
						{
							who = "harvest",
							text = "Thieves AND snoops on my acre? My beauty will deal with the lot of you!",
						},
					},
				},
				-- 8. The finale at the King's Acre: the Bramblebeast, then the Harvest King himself
				{
					hero = {
						kind = "finale",
						enemy = "Bramblebeast",
						hpMult = 2,
						card = { name = "THE BRAMBLEBEAST", title = "THE HUNGRY HARVEST" },
						adds = { { "BurglarBot", 2 } },
						encore = { enemy = "HarvestKing", hpMult = 3, adds = { { "BruteBot", 1 } } },
						range = { 20, 60 },
						text = "Calm the Bramblebeast, then topple the Harvest King",
						villainText = "Beat the Bramblebeast and rob the Harvest King",
					},
					villain = "same",
					at = "KingsAcre",
					scene = "kingsHarvest",
					lines = {
						{
							who = "harvest",
							hero = "Wake up, my beauty! Supper's here, and it brought a hero!",
							villain = "Wake up, my beauty! Supper's here, and it brought thieves!",
						},
						{
							who = "Dot",
							hero = "Careful! Hurt that beast and he'll come for you himself.",
							villain = "Beat his beast and he'll come out to fight. Then his vault's wide open.",
						},
					},
				},
			},
		},

		-- Coast chain (nate's lore, build plan step 11): The Salt Dogs. nate's draft: "Powered pirates raid ships
		-- and hide treasure in sea caves. Captain Brine and the Salt Dogs crew." 8 quests (the draft's count).
		-- Captain Brine was a salvage diver whose Spark woke in the deep: he moves the tide. He fights in a powered
		-- brass diving rig and crews his ship with the Salt Dogs, old diving robots he patched up into pirates
		-- (machines only). His "ghost ship" is a hologram projected off his mast so sailors panic and jump ship;
		-- the plunder goes to his sea cave. The Vigil push the raiders off the pier, find the ferry's mate, get
		-- the crew to safety, free Nell's grandson Finn from the cave, expose the ghost ship and guard the beach
		-- while the ferries run; the Dread Syndicate grab the raided cargo, steal Brine's map, fence the haul, rob
		-- his vault, run off with the ghost lights' crystals and dig up his buried caches. Both sink Brine at the
		-- end. Standalone: no Crane in it.
		{
			id = "SaltDogs",
			bit = 6,
			name = "The Salt Dogs",
			layer = "district",
			district = "Coast",
			giver = "Nell",
			site = "GullPier",
			unlock = { story = 2, level = 20 }, -- after Act 1's Safehouse, at the coast's level floor
			villain = { name = "CAPTAIN BRINE", title = "CAPTAIN OF THE SALT DOGS" },
			reward = { share = 3, title = "Brinebreaker", style = "TatteredSail" },
			blurb = {
				hero = "Robot pirates raid the ferries and a ghost ship sails out of the fog. A deckhand is gone.",
				villain = "Captain Brine hides his plunder in a sea cave. A pirate's treasure, waiting for a thief.",
			},
			lines = {
				offer = {
					hero = "The Salt Dogs raided my ferry and took my grandson Finn. Every sailor's too scared to help. Will you?",
					villain = "Brine's sea cave is full of other folks' plunder. My ferry's fast. Split it with me?",
				},
				resume = {
					hero = "Back on the pier? Good. The tide won't wait, and neither will Finn.",
					villain = "Back for the treasure? Brine hasn't moved it yet. Let's go.",
				},
				done = {
					hero = "Finn's home, the ghost ship's a light show and Brine's rig is scrap. Free ferry rides, forever.",
					villain = "Pirate gold, ghost lights and a sunk captain. You'd make a fine pirate. Don't tell Finn.",
				},
			},
			steps = {
				-- 1. Fog on Gull Point: Nell's story at the pier
				{
					hero = { kind = "talk", text = "Hear Skipper Nell out at Gull Point Pier" },
					villain = { kind = "talk", text = "Get Skipper Nell's tip at Gull Point Pier" },
					scene = "gullPoint",
					lines = {
						{
							who = "Nell",
							hero = "A ghost ship rolls out of the fog, and the Salt Dogs strip my ferry bare. Last night they took Finn.",
							villain = "Captain Brine stashes every raided crate in his sea cave. I know which cave. You've got the muscle.",
						},
						{
							who = "patch",
							hero = "A ghost ship? Ghosts don't show up on radar, and this one does. Something very solid is out there.",
							villain = "Pirates with a robot crew and a cave full of loot? Honestly the best tip all week.",
						},
					},
				},
				-- 2. The raid on the pier / the raided cargo
				{
					hero = {
						kind = "fight",
						squads = { { "SaltDog", 6 } },
						range = { 60, 150 },
						text = "Fight off the Salt Dogs raiding the pier",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 60, 180 },
						guards = { "SaltDog", 3 },
						text = "Grab the raided cargo before the Salt Dogs do",
					},
					lines = {
						{
							who = "patch",
							hero = "Salt Dogs: old diving robots patched up as pirates. Hooks, bandanas, zero manners. Push them back!",
							villain = "Those crates came off Nell's ferry. Grab them before the robot pirates haul them out to sea.",
						},
					},
				},
				-- 3. The mate who swam ashore / the robot with Brine's map
				{
					hero = {
						kind = "find",
						range = { 100, 250 },
						witness = true,
						text = "Find the ferry's mate who swam ashore",
					},
					villain = {
						kind = "chase",
						enemy = "SaltDog",
						hops = 5,
						speed = 20,
						text = "Catch the Salt Dog carrying Brine's map",
					},
					lines = {
						{
							who = "Nell",
							hero = "My mate Rook jumped overboard when they boarded. He swam for the dunes. Find him, please.",
							villain = "One of those tin sailors carries Brine's treasure map. Don't let it reach the water!",
						},
						{
							who = "lodestar",
							hero = "Cold water, long swim. Check the dunes and the driftwood first, kid.",
							villain = "A map to a pirate's treasure. Of course that's the part you heard.",
						},
					},
				},
				-- 4. Brine on his loudhailer; the ferry crew to safety / fence the haul
				{
					hero = {
						kind = "escort",
						goal = 160,
						speed = 9,
						near = 40,
						text = "Get the ferry crew's van to the coast road",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Fence the raided cargo at the drop",
					},
					lines = {
						{
							who = "brine",
							text = "Ahoy, landlubbers! Every crate on this coast belongs to Captain Brine. Hands off my plunder!",
						},
						{
							who = "patch",
							hero = "That voice is coming off a buoy speaker. Classic pirate move: yell from very far away.",
							villain = "The fence pays double for anything with Brine's mark on it. Pirates have a brand. Who knew?",
						},
					},
				},
				-- 5. Inside Brine's sea cave: the tide pools, the wharf and the hidden grotto under it
				{
					hero = {
						kind = "pocket",
						layout = "seacave",
						minutes = 12,
						text = "Sneak into Brine's sea cave",
						villainText = "Raid Brine's treasure cave",
						steps = {
							{
								kind = "defeat",
								room = 1,
								squads = { { "SaltDog", 6 } },
								text = "Clear the Salt Dogs from the tide pools",
								villainText = "Scrap the Salt Dog lookouts",
							},
							{
								kind = "hold",
								at = "wharf",
								points = 1,
								seconds = 20,
								radius = 16,
								waves = { { "SaltDog", 4 } },
								waveGap = 10,
								text = "Guard Finn on the wharf while Patch frees him",
								villainText = "Hold the wharf while the vault lock drills",
							},
							{
								kind = "reach",
								at = "grotto",
								text = "Climb down to Brine's hidden grotto",
								villainText = "Follow the rock steps down to the treasure",
							},
							{
								kind = "break",
								list = "projectors",
								points = 4,
								hits = 3,
								text = "Smash the ghost ship's hologram projectors",
								villainText = "Rip the crystals out of the ghost projectors",
							},
							{
								kind = "boss",
								enemy = "SaltDog",
								hpMult = 8,
								adds = { "SaltDog", 3 },
								text = "Beat the Salt Dogs' iron bosun",
								villainText = "Scrap the iron bosun for parts",
							},
						},
					},
					villain = "same",
					scene = "brineLegend",
					lines = {
						{
							who = "Nell",
							hero = "Finn's in that cave, I can hear him banging on a cage. Hold on, Finn. Help's coming.",
							villain = "Brine's vault is at the back of the cave. Finn's in there too. Grab him on the way out?",
						},
					},
				},
				-- 6. Out of the cave: Finn home / the ghost lights' crystals; Finn tells the ghost ship's secret
				{
					hero = {
						kind = "carry",
						range = { 80, 160 },
						text = "Fly Finn to the lifeboat station",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Race the stolen crystals past the tide",
					},
					lines = {
						{
							who = "finn",
							hero = "The ghost ship? It's just lights! Brine shines it off his mast so sailors panic and jump ship.",
							villain = "You smashed his ghost lights? Brine's going to be SO mad. Can I watch? From really far away?",
						},
						{
							who = "brine",
							text = "My ghost lights! My beautiful ghost lights! You'll be swimming with the crabs for that!",
						},
					},
				},
				-- 7. The ferries run for harbour / Brine's buried caches
				{
					hero = {
						kind = "hold",
						seconds = 20,
						radius = 10,
						text = "Hold the beach while the ferries get clear",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 60, 160 },
						guards = { "SaltDog", 2 },
						text = "Dig up Brine's buried treasure caches",
					},
					lines = {
						{
							who = "Nell",
							hero = "Every ferry on this coast is running for harbour. Keep the Salt Dogs off the beach till they're clear!",
							villain = "Brine buries the best stuff in the sand. Three X marks. The man really commits to the bit.",
						},
						{
							who = "lodestar",
							hero = "The tide's turning. When Brine comes, he comes in with it. Be ready.",
							villain = "You're robbing a pirate. Just remember who taught you to watch your back.",
						},
					},
				},
				-- 8. The finale: Captain Brine rides the tide in, in his powered diving rig
				{
					hero = {
						kind = "finale",
						enemy = "CaptainBrine",
						hpMult = 3,
						adds = { { "SaltDog", 4 } },
						range = { 60, 140 },
						text = "Sink Captain Brine's powered diving rig",
						villainText = "Take down Captain Brine and claim his hoard",
					},
					villain = "same",
					scene = "brineRig",
					lines = {
						{
							who = "brine",
							hero = "You freed my prisoner AND broke my ghost? Then face the real thing: Captain Brine himself!",
							villain = "Thieves robbing a pirate? Bold! Now taste the tide, you barnacles!",
						},
					},
				},
			},
		},

		-- The Old Quarry's chain (nate's lore, build plan step 11, chain 6): The Pit. nate's draft: "An underground
		-- fight club for powered brawlers, run by a crime family. The Pitboss." 8 quests (the draft's count). When
		-- the Old Quarry closed, the Gravel family kept the mine tunnels under it and dug the Pit: a ring where
		-- powered fighters brawl for the crowd's bets. The family's eldest, the Pitboss, has a Spark that turned
		-- his skin to quarry stone; he never loses, the fights are rigged, and a fighter who loses owes the family
		-- and must fight again. The Vigil get the young fighters out, get the family's bouncer bots on camera and
		-- smash the rigged odds machines; the Dread Syndicate rob the collectors, steal the betting book, crack the
		-- odds machines and empty the family's vault. Both beat the Pitboss in his powered prize-fighter rig on the
		-- quarry floor (a machine: Config.SideQuests.dress over an existing costumed suit, so no new robot type).
		{
			id = "ThePit",
			bit = 7,
			name = "The Pit",
			layer = "district",
			district = "OldQuarry",
			giver = "Brick",
			site = "QuarryGate",
			unlock = { story = 2, level = 20 }, -- after Act 1's Safehouse, at the Old Quarry's level floor
			villain = { name = "THE PITBOSS", title = "HEAD OF THE GRAVEL FAMILY" },
			reward = { share = 3, title = "Undisputed", style = "UndisputedBelt" },
			blurb = {
				hero = "A crime family runs a fight club under the Old Quarry. Its young fighters can never leave.",
				villain = "A crime family runs a fight club under the Old Quarry. All those bets go to one vault.",
			},
			lines = {
				offer = {
					hero = "There's a fight club under this quarry, hero. Kids with Sparks fight for a crime family. They never get out.",
					villain = "The Pitboss cheated me out of every purse I ever won. His vault's under that quarry. Want half?",
				},
				resume = {
					hero = "Back at the gate? Good. The Pit's still open tonight. Let's shut it for good.",
					villain = "Back for the Pitboss's money? It's still down there. Let's go get it.",
				},
				done = {
					hero = "The Pit's shut and every fighter walked out free. Nobody owes the Gravels a thing now. Thank you.",
					villain = "The Pitboss is flat on the canvas and his vault is empty. Pleasure doing business, champ.",
				},
			},
			steps = {
				-- 1. Night at the Old Quarry: the Pit's crowd roars under the floor; Brick's story at the gate
				{
					hero = { kind = "talk", text = "Hear Brick out at the Old Quarry gate" },
					villain = { kind = "talk", text = "Get Brick's tip at the Old Quarry gate" },
					at = "QuarryGate",
					scene = "quarryNight",
					lines = {
						{
							who = "Brick",
							hero = "Every night they fight down there. Kids with Sparks, owing the family money they can never pay back.",
							villain = "The Gravel family runs the Pit, and the Pitboss runs the family. Every bet ends up in his vault.",
						},
						{
							who = "patch",
							hero = "An underground fight club for Sparks? Okay, that's illegal about nine different ways.",
							villain = "A fight club with a betting vault? Somebody's sitting on a LOT of cash down there.",
						},
					},
				},
				-- 2. The fighter who ran / the collectors' cash bags
				{
					hero = {
						kind = "find",
						range = { 40, 140 },
						witness = true,
						text = "Find the young fighter who ran from the Pit",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "BurglarBot", 2 },
						text = "Grab the cash bags off the family's collector bots",
					},
					at = "QuarryGate",
					lines = {
						{
							who = "pitboss",
							text = "Flint! Back in the ring, kid. You still owe the house, and the house ALWAYS collects.",
						},
						{
							who = "Brick",
							hero = "That's Flint, the best young fighter they've got, and she just ran. Find her before the bouncers do!",
							villain = "The family's collector bots haul tonight's take up the lift. Three bags. Grab them!",
						},
					},
				},
				-- 3. The mine lift: the Vigil get the bouncer bots on camera; the Syndicate catch the bookie's runner
				{
					hero = {
						kind = "photo",
						count = 3,
						range = { 30, 120 },
						text = "Photograph the bouncer bots guarding the mine lift",
					},
					villain = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Catch the bookie bot with the betting book",
					},
					at = "MineLift",
					lines = {
						{
							who = "flint",
							hero = "The lift goes down to the Pit. Get those bouncer bots on camera and the whole city sees it.",
							villain = "You're not here to save me, are you? Fine. The bookie bot's book shows every fight is rigged.",
						},
						{
							who = "patch",
							hero = "Bouncer bots dragging fighters to a secret lift. That's a headline. Snap it!",
							villain = "That runner bot carries the betting book. Every fix the family ever pulled is in there.",
						},
					},
				},
				-- 4. The family comes for Flint / sell the book to a rival
				{
					hero = {
						kind = "fight",
						home = true,
						squads = { { "BurglarBot", 3 }, { "BruteBot", 1 } },
						text = "Scrap the bouncer bots sent after Flint",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Sell the betting book to a rival bookie",
					},
					at = "QuarryGate",
					lines = {
						{
							who = "pitboss",
							text = "Nobody walks out on the Gravel family! Boys, bring her back. And whoever's helping her.",
						},
						{
							who = "lodestar",
							hero = "Bouncers coming for the girl. Stand your ground, kid. Nobody drags her back down there.",
							villain = "Selling a crook's secrets to other crooks. Just don't let that girl get caught in it.",
						},
					},
				},
				-- 5. Down the mine lift into the Pit: the tunnel, the betting hall, the odds machines, the ring.
				-- The Pitboss's comic page: the quarry, his stone Spark, the ring and the debts.
				{
					hero = {
						kind = "pocket",
						layout = "pit",
						minutes = 12,
						text = "Ride the mine lift down into the Pit",
						villainText = "Ride the mine lift down and rob the Pit",
						steps = {
							{
								kind = "defeat",
								room = 1,
								squads = { { "BruteBot", 2 }, { "BurglarBot", 3 } },
								text = "Clear the bouncer bots out of the mine tunnel",
								villainText = "Scrap the bouncer bots guarding the tunnel",
							},
							{
								kind = "hold",
								at = "bets",
								points = 1,
								seconds = 20,
								radius = 16,
								waves = { { "BurglarBot", 4 } },
								waveGap = 10,
								text = "Hold the betting hall while the fighters slip out",
								villainText = "Hold the betting hall while the cash box cracks",
							},
							{
								kind = "break",
								list = "odds",
								points = 4,
								hits = 3,
								text = "Smash the Pit's rigged odds machines",
								villainText = "Crack the odds machines' cash drawers",
							},
							{
								kind = "reach",
								at = "ring",
								text = "Take the steps down into the ring",
								villainText = "Drop into the ring where the big money is",
							},
							{
								kind = "boss",
								enemy = "BruteBot",
								hpMult = 8,
								adds = { "BurglarBot", 3 },
								text = "Beat the Pit's undefeated house champion bot",
								villainText = "Scrap the house champion and take its winnings",
							},
						},
					},
					villain = "same",
					at = "MineLift",
					scene = "pitStory",
					lines = {
						{
							who = "flint",
							hero = "There are more fighters down there, locked in cages till their next fight. Please, get them out.",
							villain = "The house cash is in the odds machines. Rob them blind. Just open the cages on your way past?",
						},
					},
				},
				-- 6. Up out of the Pit: the hurt fighters / the cash over the walls; the Pitboss on his speakers
				{
					hero = {
						kind = "carry",
						range = { 60, 160 },
						text = "Fly a hurt fighter up to the medics",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Run the Pit's cash out over the quarry walls",
					},
					at = "QuarryGate",
					lines = {
						{
							who = "pitboss",
							text = "My Pit! My machines! My CHAMPION! You'll pay for that, every last coin, with interest!",
						},
						{
							who = "Brick",
							hero = "Some of these kids have fought every night for a year. Get the hurt ones to the medics first.",
							villain = "The family's coming up the lift. Run the cash out over the walls, now!",
						},
					},
				},
				-- 7. The quarry floor: the freed fighters / the Pitboss's title belts; he comes up himself
				{
					hero = {
						kind = "hold",
						home = true,
						seconds = 25,
						radius = 14,
						text = "Guard the freed fighters on the quarry floor",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 30, 120 },
						guards = { "ShieldBearer", 1 },
						text = "Steal the Pitboss's gold title belts",
					},
					at = "QuarryRing",
					lines = {
						{
							who = "flint",
							hero = "We're all out! But he's coming up himself. Nobody's ever beaten him. Nobody.",
							villain = "He keeps his title belts in crates by the lift. Solid gold. He loves them more than people.",
						},
						{
							who = "lodestar",
							hero = "Stone skin in a powered rig. Big, slow and proud. Make him come to you, kid.",
							villain = "Taking a man's trophies right before he fights you. You've got nerve, I'll give you that.",
						},
					},
				},
				-- 8. The finale on the quarry floor: the Pitboss in his powered prize-fighter rig
				{
					hero = {
						kind = "finale",
						enemy = "Bramblebeast", -- the suit and brain; the Pitboss's own look, name and title: dress
						dress = "Pitboss",
						hpMult = 2,
						adds = { { "BruteBot", 2 } },
						range = { 10, 40 },
						text = "Beat the Pitboss on the quarry floor",
						villainText = "Knock out the Pitboss and empty the family vault",
					},
					villain = "same",
					at = "QuarryRing",
					scene = "fightNight",
					lines = {
						{
							who = "pitboss",
							hero = "A hero in MY quarry? The crowd's going to love this. Ding ding, little hero!",
							villain = "Thieves in MY quarry? The house always wins. Ding ding, thief!",
						},
						{
							who = "Brick",
							hero = "Watch his right hand. Took me three years to learn that. You've got about three seconds.",
							villain = "Watch his right hand. And when he's down, the vault key's on his belt.",
						},
					},
				},
			},
		},
		-- Underwater chain (nate's lore, build plan step 11): The Sunken City. nate's draft: "An ancient sunken city
		-- wakes up, and its guardian wants the surface gone. The Tidewright, the city's last guardian." 8 quests (the
		-- district drafts' count). Velmara, a city of bronze towers, drowned in a great storm long ago; its people
		-- swam for the shore and never came back, leaving the Tidewright, a guardian machine, to keep it safe. A
		-- salvage dredger's drill cracked the city's seal last week; the Tidewright woke, took the surface for the
		-- enemy and is turning Velmara's tide engines on to raise a wave that washes the shore away. Its sentries are
		-- the sea's own robots (Divers, Anchors, Torpedo Sentries: machines only). The Vigil drive the sentries off
		-- the reef, find the salvage diver Dace, plant Doc Pearl's scanner at the drowned gate, jam the tide engines
		-- inside Velmara, swim a reef keeper clear of the first surge and hold the Tide Spire while Patch jams it; the
		-- Dread Syndicate grab the reef's relics, catch the sentry with the gate key, crack the gate, loot the city's
		-- vaults and the engines' cores, run the gold past the surge and find the guardian's treasury. Both stop the
		-- Tidewright at the end. Every step is on the Coral Shelf's sea floor (deep sites). Standalone: no Crane.
		{
			id = "SunkenCity",
			bit = 8,
			name = "The Sunken City",
			layer = "district",
			district = "Underwater",
			giver = "Pearl",
			site = "ReefStation",
			unlock = { story = 2, level = 12 }, -- after Act 1's Safehouse, at the Coral Shelf's level floor
			villain = { name = "THE TIDEWRIGHT", title = "LAST GUARDIAN OF VELMARA" },
			reward = { share = 3, title = "Tide Turner", style = "CoralCrest" },
			blurb = {
				hero = "A drowned city is waking under the reef, and its guardian wants to wash the shore away.",
				villain = "A lost city of bronze and gold, sealed for a thousand years. Its doors just opened.",
			},
			lines = {
				offer = {
					hero = "The reef's humming, the sea floor split, and something under it wants the shore gone. Help me?",
					villain = "I've mapped a drowned city's vaults. You crack them, I fund my station. Deal?",
				},
				resume = {
					hero = "Back in the water? Good. The tide's rising a little more every hour.",
					villain = "Back for the gold? Velmara's vaults aren't going anywhere. Its guardian might.",
				},
				done = {
					hero = "The tide's down, the shore is safe and Velmara can sleep. The reef thanks you. So do I.",
					villain = "A guardian beaten and a city's gold in your pockets. My station's funded for years. Pleasure.",
				},
			},
			steps = {
				-- 1. Lights under the reef: Doc Pearl's story at the Reef Station
				{
					hero = { kind = "talk", text = "Hear Doc Pearl out at the Reef Station" },
					villain = { kind = "talk", text = "Get Doc Pearl's tip at the Reef Station" },
					scene = "velmaraLights",
					lines = {
						{
							who = "Pearl",
							hero = "Three nights the reef hummed. Then the sea floor cracked open and a whole city lit up under it.",
							villain = "There's a city under this reef. Sealed a thousand years, vaults and all. I have the maps.",
						},
						{
							who = "patch",
							hero = "A city under the sea? On it. And hey, you swim, I'll stay dry. That's teamwork.",
							villain = "Sunken treasure AND a lost city? Okay, I'm listening. I'm listening very hard.",
						},
					},
				},
				-- 2. The sentries wake on the reef / the reef's relics
				{
					hero = {
						kind = "fight",
						squads = { { "Diver", 4 }, { "Anchor", 1 } },
						range = { 60, 150 },
						text = "Drive off the sentries swarming the reef",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 60, 180 },
						guards = { "Diver", 2 },
						text = "Grab the glowing relics off the reef",
					},
					lines = {
						{
							who = "tidewright",
							text = "Surface-dwellers. You broke the seal of Velmara. My sentries will see you off the reef.",
						},
						{
							who = "patch",
							hero = "Those sea bots are old. Like, older-than-the-city-above-you old. And they're angry.",
							villain = "The relics are glowing on the reef. Glowing means valuable. Probably. Grab them!",
						},
					},
				},
				-- 3. Dace, the salvage diver / the sentry with the gate key
				{
					hero = {
						kind = "find",
						range = { 100, 250 },
						witness = true,
						text = "Find the salvage diver lost in the kelp",
					},
					villain = {
						kind = "chase",
						enemy = "Diver",
						hops = 5,
						speed = 18,
						text = "Catch the sentry carrying the gate key",
					},
					lines = {
						{
							who = "Pearl",
							hero = "A salvage crew was drilling here when it all began. One of their divers never came up.",
							villain = "One sentry swims with a bronze key on its back. That key opens Velmara's gate. Catch it!",
						},
						{
							who = "lodestar",
							hero = "Kelp and silt hide a lot. Search low and slow, kid.",
							villain = "Chasing a robot for its key. Just don't lose the robot in the kelp, kid.",
						},
					},
				},
				-- 4. The drowned gate: Doc Pearl's scanner / cracking the gate
				{
					at = "DrownedGate",
					hero = {
						kind = "deliver",
						range = { 40, 100 },
						text = "Plant Doc Pearl's scanner by the drowned gate",
					},
					villain = {
						kind = "hold",
						home = true,
						seconds = 25,
						radius = 12,
						text = "Hold the drowned gate while the key turns",
					},
					lines = {
						{
							who = "dace",
							hero = "We only drilled for scrap! Then the reef split open and the lights came on. Something woke up.",
							villain = "Our drill cracked that gate. Whatever's behind it is old, gold and very, very big.",
						},
						{
							who = "tidewright",
							text = "The gate of Velmara stays shut. Turn back, or the sea will turn you back.",
						},
					},
				},
				-- 5. Inside Velmara under its air dome: the market, the fountain, the great stair and the engine hall
				{
					at = "DrownedGate",
					hero = {
						kind = "pocket",
						layout = "velmara",
						minutes = 12,
						text = "Swim into the drowned city of Velmara",
						villainText = "Loot the drowned city of Velmara",
						steps = {
							{
								kind = "defeat",
								room = 1,
								squads = { { "Anchor", 2 }, { "TorpedoSentry", 2 } },
								text = "Beat the sentries in Velmara's market",
								villainText = "Scrap the sentries guarding the market",
							},
							{
								kind = "hold",
								at = "fountain",
								points = 1,
								seconds = 20,
								radius = 16,
								waves = { { "Anchor", 2 } },
								waveGap = 10,
								text = "Hold the old fountain while Patch maps the city",
								villainText = "Hold the fountain while the vault lock drills",
							},
							{
								kind = "reach",
								at = "engines",
								text = "Take the great stair down to the engine hall",
								villainText = "Follow the great stair down to the vaults",
							},
							{
								kind = "break",
								list = "pumps",
								points = 4,
								hits = 3,
								text = "Jam the four tide engines",
								villainText = "Rip the glowing cores out of the tide engines",
							},
							{
								kind = "boss",
								enemy = "Anchor",
								hpMult = 8,
								adds = { "TorpedoSentry", 2 },
								text = "Beat Velmara's iron gate warden",
								villainText = "Scrap the gate warden for its bronze",
							},
						},
					},
					villain = "same",
					scene = "tidewrightTale",
					lines = {
						{
							who = "Pearl",
							hero = "The city's air dome still holds. Breathe easy in there, and stop those tide engines.",
							villain = "Vaults on the top floor, engine cores at the bottom. Take your time. Not too much time.",
						},
					},
				},
				-- 6. The first surge: a reef keeper caught in it / the gold past the surge
				{
					hero = {
						kind = "carry",
						range = { 80, 160 },
						text = "Swim a stranded reef keeper back to the station",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Race Velmara's gold past the first surge",
					},
					lines = {
						{
							who = "tidewright",
							text = "You stopped four engines. Velmara has forty. The tide will rise, and the shore will be sea.",
						},
						{
							who = "Pearl",
							hero = "The first surge hit the reef! One of my keepers is stuck out there. Bring her home!",
							villain = "The surge is coming in fast. Get that gold past it before the current takes it!",
						},
					},
				},
				-- 7. The Tide Spire, the engine that drives the wave / the guardian's treasury
				{
					at = "TideSpire",
					hero = {
						kind = "hold",
						home = true,
						seconds = 25,
						radius = 12,
						text = "Hold the Tide Spire while Patch jams it",
					},
					villain = {
						kind = "find",
						range = { 60, 160 },
						text = "Find the Tidewright's sunken treasury",
					},
					lines = {
						{
							who = "patch",
							hero = "This spire drives the whole wave. Keep the sentries off me while I scramble it!",
							villain = "Every guardian guards something. Find what this one keeps under its spire.",
						},
						{
							who = "lodestar",
							hero = "It isn't evil, kid. It's lonely, and it's scared. Stop it anyway.",
							villain = "You're robbing a thousand-year-old guardian. Make sure it's asleep first.",
						},
					},
				},
				-- 8. The finale: the Tidewright rises from the spire
				{
					at = "TideSpire",
					hero = {
						kind = "finale",
						enemy = "Anchor",
						dress = "Tidewright",
						hpMult = 10,
						adds = { { "Diver", 4 } },
						range = { 40, 100 },
						text = "Stop the Tidewright before the wave rises",
						villainText = "Beat the Tidewright and claim Velmara's crown",
					},
					villain = "same",
					scene = "tidewrightRises",
					lines = {
						{
							who = "tidewright",
							hero = "You jammed my spire. Then I will raise the tide myself. Velmara will not drown twice!",
							villain = "Thieves in my treasury. The last guardian of Velmara will not let you leave.",
						},
					},
				},
			},
		},
		-- Character line (nate's lore, build plan step 11): The Last Partner. nate's draft: "the veteran's last
		-- partner was replaced by a fake." Lodestar flew with Vesper, the Evening Star, for twelve years. Last
		-- winter she flew into the harbour fire for the last family and never came out; last month she came back,
		-- rich and famous, and walked right past him. The Vigil photograph her escort drones, find the fire crew
		-- captain who saw her fall, light the old two-star signal and scrap the drones she sends; the Dread
		-- Syndicate rob her trophy van, catch the courier with her key card, race it to her penthouse and run her
		-- memory chip to Lodestar. Both crack the fake's face at the end (a famous fake under her dress). Lines
		-- for both sides, from Lodestar's diner and her Uptown tower. Standalone: who built her is left open.
		{
			id = "LastPartner",
			bit = 9,
			name = "The Last Partner",
			layer = "character",
			giver = "LodestarGiver",
			site = "NightOwl",
			unlock = { story = 4, level = 8, npc = true }, -- after Act 1's fourth mission; only from Lodestar
			villain = { name = "VESPER", title = "THE EVENING STAR" },
			reward = { share = 3, title = "True North", style = "TwinStarCape" },
			-- After The Core (missions lane 2026-11-22, Act 3: Lodestar gives his own Spark): the chain plays as a
			-- remembrance. Patch's relay in Lodestar's booth gives it, Patch reads Lodestar's case notes where Lodestar
			-- spoke, and the finale is for both stars. Same steps, sites and rewards (Shared.SideQuestPlan.lens).
			-- DRAFT lines for nate.
			gone = {
				who = "lodestar",
				giver = "NightOwlRelay",
				blurb = {
					hero = "Lodestar never finished his last case: the fake wearing his partner's face. Patch will.",
					villain = "Lodestar left a standing deal: unmask the fake Vesper and her penthouse is yours.",
				},
				lines = {
					offer = {
						hero = "This was his booth. Two coffees, every night. He never got to finish this one. Help me finish it for him.",
						villain = "He left a note in his case file: whoever unmasks her gets her penthouse. Even a Syndicate crook. His words.",
					},
					resume = {
						hero = "Back at the booth. Let's finish what Old Star started.",
						villain = "Still in? Her penthouse is still full, and his deal still stands.",
					},
					done = {
						hero = "That thing was never Vesper. Now the whole city knows how she really went. Two stars on the clouds, kid. For both of them.",
						villain = "Fake's scrap, penthouse is empty. He'd hate that it was you. He'd still say thanks. So... thanks.",
					},
				},
				steps = {
					[1] = {
						hero = { text = "Answer Patch's relay in Lodestar's booth" },
						villain = { text = "Hear Patch's offer in Lodestar's booth" },
						scene = "nightOwlGone",
						lines = {
							{
								who = "patch",
								hero = "He told me about the harbour fire once. She went in for the last family. He got them out. Not her.",
								villain = "Twelve years they flew together. Then she stepped out of a limo and smiled at him like a stranger.",
							},
							{
								who = "patch",
								hero = "Now Vesper's on every billboard in Uptown, and her escort drones follow her everywhere.",
								villain = "Vesper's penthouse is full of awards. Gold ones. He'd want her robbed blind. Probably.",
							},
						},
					},
					[3] = {
						lines = {
							{
								who = "patch",
								hero = "His case notes say the fire crew's captain was there that night. Nobody ever asked him what he saw.",
								villain = "His case notes say her courier bot carries the penthouse key card. It runs past here every night.",
							},
							{
								who = "patch",
								hero = "Found him in the old fire report. He retired near here. Go talk to him!",
								villain = "That courier bot is quick. Don't let it reach Uptown!",
							},
						},
					},
					[4] = {
						lines = {
							{
								who = "patch",
								hero = "Their signal. Two stars on the clouds. The real Vesper always came. Let's see what does.",
								villain = "Get that card into her tower before she cancels it. Roofs are faster than roads.",
							},
						},
					},
					[5] = {
						villain = { text = "Run Vesper's memory chip to Lodestar's booth" },
						lines = {
							{
								who = "vesper",
								text = "Somebody lit that dusty old signal. How rude. Drones? Make them go away.",
							},
							{
								who = "patch",
								hero = "She came, and she sent drones in first. His notes say Vesper never once sent anyone in ahead of her.",
								villain = "Her memory chip. If she's a machine, it's all in there. Bring it to the booth.",
							},
						},
					},
					[6] = {
						scene = "twoStarsGone",
						lines = {
							{
								who = "vesper",
								hero = "Two stars on the clouds? How retro. Nobody's coming for me, darling.",
								villain = "Robbing my penthouse? I'm a HERO, darling. Heroes always win on camera.",
							},
							{
								who = "patch",
								hero = "He wrote it down: same light, same moves, but she always led with her left. Watch for the cracks.",
								villain = "Hit it till it cracks. Whatever's in there isn't her.",
							},
						},
					},
				},
			},
			blurb = {
				hero = "Lodestar's partner died last winter. Now she's back, famous, and doesn't know his name.",
				villain = "A famous hero wears a dead woman's face. Lodestar will pay to see her unmasked.",
			},
			lines = {
				offer = {
					hero = "Vesper was my partner for twelve years. She died in a fire. Now she's on every screen, and she doesn't know me.",
					villain = "I don't work with your kind. But she's no hero. Unmask her, and everything in her penthouse is yours.",
				},
				resume = {
					hero = "Back, kid? Good. Let's find out who is wearing my partner's face.",
					villain = "Still interested? Her penthouse is still full. Let's go.",
				},
				done = {
					hero = "That thing was never her. Vesper went down saving a family, and now the whole city knows it. Thank you, kid.",
					villain = "Her penthouse is empty and that fake is scrap. We're square. Don't let me catch you on a bad night.",
				},
			},
			steps = {
				-- 1. The Night Owl diner: Lodestar's booth, two coffees
				{
					hero = { kind = "talk", text = "Meet Lodestar at the Night Owl diner" },
					villain = { kind = "talk", text = "Hear Lodestar's offer at the Night Owl" },
					at = "NightOwl",
					scene = "nightOwl",
					lines = {
						{
							who = "lodestar",
							hero = "The harbour fire. She went in for the last family and the roof came down. I got the family out. Not her.",
							villain = "Twelve years we flew together. Last month she stepped out of a limo and smiled at me like a stranger.",
						},
						{
							who = "patch",
							hero = "Vesper's on every billboard in Uptown. And her escort drones follow her everywhere she goes.",
							villain = "Vesper's penthouse is full of awards. Gold ones. Just saying.",
						},
					},
				},
				-- 2. Uptown: her escort drones on camera / her trophy van
				{
					hero = {
						kind = "photo",
						count = 3,
						range = { 30, 120 },
						text = "Photograph Vesper's escort drones over Uptown",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "ShieldBearer", 1 },
						text = "Grab the gold awards off Vesper's trophy van",
					},
					at = "Penthouse",
					lines = {
						{
							who = "vesper",
							text = "Smile for the drones, Uptown! Every photo of me is a memory you get to keep.",
						},
						{
							who = "patch",
							hero = "Those drones were built, not bought. Somebody made them. Get pictures and I'll trace the parts.",
							villain = "Her trophy van's parked out front. Solid gold awards. Who even gives a hero gold?",
						},
					},
				},
				-- 3. The fire crew captain who saw her fall / the courier with her key card
				{
					hero = {
						kind = "find",
						range = { 40, 140 },
						witness = true,
						text = "Find the fire captain who saw Vesper fall",
					},
					villain = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Catch the courier bot with her key card",
					},
					at = "NightOwl",
					lines = {
						{
							who = "lodestar",
							hero = "The fire crew's captain was there that night. Nobody ever asked him what he saw.",
							villain = "Her courier bot carries the key card to the penthouse. It runs past here every night.",
						},
						{
							who = "patch",
							hero = "Found him in the old fire report. He retired near here. Go talk to him!",
							villain = "That courier bot is quick. Don't let it reach Uptown!",
						},
					},
				},
				-- 4. The two-star signal on the diner's roof / the key card over the roofs
				{
					hero = {
						kind = "hold",
						seconds = 20,
						radius = 10,
						high = true,
						text = "Light Lodestar's old two-star signal",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Race the key card over the roofs",
					},
					at = "NightOwl",
					lines = {
						{
							who = "lodestar",
							hero = "Our signal. Two stars on the clouds. The real Vesper always came. Let's see what does.",
							villain = "Get that card into her tower before she cancels it. Roofs are faster than roads.",
						},
					},
				},
				-- 5. Uptown: her drones come for the signal-lighters / the memory chip; her story as a comic page
				{
					hero = {
						kind = "fight",
						squads = { { "SparkDrone", 4 }, { "ShieldBearer", 1 } },
						range = { 60, 150 },
						text = "Scrap the drones guarding Vesper's tower",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Run Vesper's memory chip to Lodestar",
					},
					at = "Penthouse",
					scene = "vesperStory",
					lines = {
						{
							who = "vesper",
							text = "Somebody lit that dusty old signal. How rude. Drones? Make them go away.",
						},
						{
							who = "lodestar",
							hero = "She came, and she sent drones in first. Vesper never once sent anyone in ahead of her.",
							villain = "Her memory chip. If she's a machine, it's all in there. Bring it to me.",
						},
					},
				},
				-- 6. The finale outside her tower: the fake Vesper, cracked to metal
				{
					hero = {
						kind = "finale",
						enemy = "Radiant", -- a famous fake's suit and brain; Vesper's look, name and title: dress
						dress = "Vesper",
						hpMult = 3,
						adds = { { "SparkDrone", 3 } },
						range = { 20, 60 },
						text = "Crack the fake Vesper's face for the city",
						villainText = "Unmask the fake Vesper and rob her blind",
					},
					villain = "same",
					at = "Penthouse",
					scene = "twoStars",
					lines = {
						{
							who = "vesper",
							hero = "Lodestar sent you? How sweet. Tell him the old Vesper isn't coming back.",
							villain = "Robbing my penthouse? I'm a HERO, darling. Heroes always win on camera.",
						},
						{
							who = "lodestar",
							hero = "Same light, same moves. But she always led with her left. Watch for the cracks.",
							villain = "Hit it till it cracks. Whatever's in there isn't her.",
						},
					},
				},
			},
		},
		-- Character line (nate's lore, build plan step 11): Finding Lark. nate's draft: "the hacker kid is hunting
		-- for a missing sister." Patch's big sister Lark, a flier, raised him alone; a year ago she stopped a
		-- mugging on camera, and two days later Catchpole the Spark catcher's net van took her. Tonight her old
		-- radio said one word: pound. The Vigil find the neighbour who saw the van, photograph the vans at the
		-- Spark Pound (a Docks warehouse), clear its gate, break in and open every cage, fly the weakest to the
		-- medics; the Dread Syndicate, paid with everything Patch has, steal the bounty files, catch the catcher
		-- bot with the gate code, hold the gate while Patch jams the cameras, rob the pound's safe and run the
		-- bounty money out. Both open Lark's cell and stop Catchpole. Patch's giver is a relay box (he's radio only).
		{
			id = "FindingLark",
			bit = 10,
			name = "Finding Lark",
			layer = "character",
			giver = "PatchRelay",
			site = "LarkFlat",
			unlock = { story = 3, level = 6, npc = true }, -- after Act 1's third mission; only from Patch's relay
			villain = { name = "CATCHPOLE", title = "THE SPARK CATCHER" },
			reward = { share = 3, title = "Found Family", style = "RelayVisor" },
			blurb = {
				hero = "Patch's big sister Lark vanished a year ago. Tonight her old radio said one word: pound.",
				villain = "A Spark catcher keeps a pound full of bounties. Patch will pay anything to free Lark.",
			},
			lines = {
				offer = {
					hero = "I never ask for stuff. I'm asking. My sister Lark is alive, and I know where she is. Sort of.",
					villain = "I know you're not a good guy. I don't care. My sister's in a cage. I'll pay everything I have.",
				},
				resume = {
					hero = "You came back! Okay. Okay. Let's keep going. Lark's still in there.",
					villain = "You came back. I'm still paying. Let's get her out.",
				},
				done = {
					hero = "She's home. She's eating all my cereal. Best night of my whole life. I owe you forever.",
					villain = "Lark's home and Catchpole's broke. You kept your end. Here's mine. Thank you. Really.",
				},
			},
			steps = {
				-- 1. Lark's old flat in Old Town: her jacket on the hook, her radio waking up
				{
					hero = { kind = "talk", text = "Answer Patch's relay at Lark's old flat" },
					villain = { kind = "talk", text = "Hear Patch's offer at Lark's old flat" },
					at = "LarkFlat",
					scene = "larkFlat",
					lines = {
						{
							who = "patch",
							hero = "She stopped a mugging with her Spark, on camera. Two days later a van with a net on top took her.",
							villain = "A net van took her. A Spark catcher. He sells Sparks like they're stray dogs.",
						},
						{
							who = "lark",
							text = "Patch? If you can hear this... the pound. The Docks. Hurry.",
						},
					},
				},
				-- 2. Old Town: the neighbour who saw the van / the bounty files
				{
					hero = {
						kind = "find",
						range = { 40, 140 },
						witness = true,
						text = "Find the neighbour who saw the net van",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "BurglarBot", 2 },
						text = "Steal the bounty files off the catcher's bots",
					},
					at = "LarkFlat",
					lines = {
						{
							who = "catchpole",
							text = "Another Spark seen in Old Town? Mark it. Net it. Bag it. The bounty's good this week.",
						},
						{
							who = "patch",
							hero = "The old lady downstairs sees everything. If anybody saw that van, it's her.",
							villain = "His bots collect tips all over Old Town. Their files say where the pound is.",
						},
					},
				},
				-- 3. The Spark Pound in the Docks: the net vans on camera / the catcher bot with the gate code
				{
					hero = {
						kind = "photo",
						count = 3,
						range = { 30, 120 },
						text = "Photograph the net vans at the Spark Pound",
					},
					villain = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Catch the catcher bot with the gate code",
					},
					at = "Pound",
					lines = {
						{
							who = "patch",
							hero = "That's the pound. A real warehouse, right in the Docks. Get the vans on camera. Proof!",
							villain = "His catcher bot knows the gate code. Grab it and we're in.",
						},
						{
							who = "catchpole",
							text = "Who's snooping round my pound? Every Spark in there is paid for. Fair and square.",
						},
					},
				},
				-- 4. The pound's gate: its guard bots / the gate held while Patch jams the cameras
				{
					hero = {
						kind = "fight",
						home = true,
						squads = { { "BurglarBot", 3 }, { "Bomber", 1 } },
						text = "Scrap the guard bots at the pound's gate",
					},
					villain = {
						kind = "hold",
						seconds = 20,
						radius = 12,
						text = "Hold the gate while Patch jams the cameras",
					},
					at = "Pound",
					lines = {
						{
							who = "patch",
							hero = "They saw us. Guard bots at the gate. Clear them and the way in is open.",
							villain = "Hold there, I'm jamming the cameras. Twenty seconds. Don't let them near the gate box!",
						},
					},
				},
				-- 5. Inside the Spark Pound: the intake office, the kennel hall, the collar scanners, Lark's cell.
				-- Lark's story as a comic page.
				{
					hero = {
						kind = "pocket",
						layout = "pound",
						minutes = 12,
						text = "Break into the Spark Pound",
						villainText = "Break into the Spark Pound and rob it",
						steps = {
							{
								kind = "defeat",
								room = 1,
								squads = { { "BurglarBot", 3 }, { "ShieldBearer", 1 } },
								text = "Clear the guard bots out of the intake office",
								villainText = "Scrap the guard bots in the intake office",
							},
							{
								kind = "hold",
								at = "kennels",
								points = 1,
								seconds = 20,
								radius = 16,
								waves = { { "SparkDrone", 3 } },
								waveGap = 10,
								text = "Hold the kennel hall while the cages open",
								villainText = "Hold the kennel hall while the safe cracks",
							},
							{
								kind = "break",
								list = "collars",
								points = 4,
								hits = 3,
								text = "Smash the four collar scanners",
								villainText = "Smash the scanners and grab the bounty chips",
							},
							{
								kind = "reach",
								at = "cell",
								text = "Reach Lark's cell at the end of the hall",
								villainText = "Reach the last cell, and Lark",
							},
							{
								kind = "boss",
								enemy = "Grappler",
								hpMult = 4,
								adds = { "SparkDrone", 2 },
								text = "Beat the pound's warden bot",
								villainText = "Scrap the warden bot and take its keys",
							},
						},
					},
					villain = "same",
					at = "Pound",
					scene = "larkStory",
					lines = {
						{
							who = "patch",
							hero = "Every cage has a Spark in it. Twelve of them. Get them all out. Lark's at the end.",
							villain = "The bounty money's in the office safe. Take it. But Lark's in the last cell. Please.",
						},
					},
				},
				-- 6. Out of the pound: the weakest Spark to the medics / the bounty money over the roofs
				{
					hero = {
						kind = "carry",
						range = { 60, 160 },
						text = "Fly a freed Spark to the medics",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Run the bounty money out over the Docks",
					},
					at = "Pound",
					lines = {
						{
							who = "lark",
							text = "I'm out! Patch, I'm OUT! But Catchpole's van is coming back. Move!",
						},
						{
							who = "patch",
							hero = "Some of them can barely stand after a year in a collar. The medics are a block away.",
							villain = "Catchpole's back early! Get the money clear, I'll steer you.",
						},
					},
				},
				-- 7. The finale outside the pound: Catchpole in his catcher's rig
				{
					hero = {
						kind = "finale",
						enemy = "HarvestKing", -- the suit and brain (a heavy lobber); Catchpole's look, name and title: dress
						dress = "Catchpole",
						hpMult = 2,
						adds = { { "BurglarBot", 3 } },
						range = { 20, 60 },
						text = "Stop Catchpole before he nets Lark again",
						villainText = "Beat Catchpole and take his bounty book",
					},
					villain = "same",
					at = "Pound",
					scene = "netGun",
					lines = {
						{
							who = "catchpole",
							hero = "That girl's my best bounty all year. You don't get to keep her, hero.",
							villain = "A crook robbing a crook? Nothing's free, thief. There's a bounty on you now too.",
						},
						{
							who = "lark",
							text = "He fires nets, then reels you in. Keep moving. I'll call the shots from up here!",
						},
					},
				},
			},
		},
		-- Character line (nate's lore, build plan step 11): Hostile Takeover, for the Dread Syndicate only. nate's
		-- draft: "a Syndicate boss wants a rival removed (villain side only)." Duchess Vanta has run Old Town's
		-- rackets from the Opal Room for twenty years without one fire; Sal Scorch's Torch Crew now burns the shops
		-- that pay her. Villains steal back the protection money, catch the Crew's bookkeeper bot, plant its
		-- ledger on Scorch's own lieutenant so the Crew turns on itself, hit the garage and beat Scorch in front
		-- of his crew. Every goal and line sits on the villain key (unlock.side "villain"; a Vigil hero is locked
		-- out and gets Vanta's `none` line). "Removed": beaten and run out of town, cartoon style.
		{
			id = "HostileTakeover",
			bit = 11,
			name = "Hostile Takeover",
			layer = "character",
			giver = "Vanta",
			site = "OpalRoom",
			unlock = { story = 2, level = 6, side = "villain", npc = true }, -- after Act 1's Safehouse; villains
			villain = { name = "SAL SCORCH", title = "BOSS OF THE TORCH CREW" },
			reward = { share = 3, title = "Fireproof", style = "ScorchproofGauntlets" },
			blurb = {
				villain = "The Torch Crew burns Old Town shop by shop. Duchess Vanta wants their boss gone.",
			},
			lines = {
				offer = {
					text = "You're new, so nobody knows your face. Perfect. Sal Scorch wants my Old Town. I want him gone.",
				},
				resume = {
					text = "Back, darling? Sal is still in business. Let's change that.",
				},
				done = {
					text = "The Torch Crew is finished and Old Town is mine again. Your booth at the Opal Room is always waiting.",
				},
			},
			steps = {
				-- 1. The Opal Room: the Duchess's booth, the Torch Crew's threat
				{
					villain = { kind = "talk", text = "Meet Duchess Vanta at the Opal Room" },
					at = "OpalRoom",
					scene = "opalRoom",
					lines = {
						{
							who = "Vanta",
							text = "Old Town pays me to keep it quiet. Scorch burns the shops that pay me, and laughs.",
						},
						{
							who = "patch",
							text = "Duchess Vanta runs half of Old Town. If she wants Scorch gone, he's a big deal.",
						},
					},
				},
				-- 2. The Torch Crew's garage: the protection money
				{
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "BurglarBot", 2 },
						text = "Take back the Torch Crew's protection money",
					},
					at = "TorchGarage",
					lines = {
						{
							who = "Vanta",
							text = "Every shop in Old Town paid Scorch this week. Take it back. It was mine anyway.",
						},
						{
							who = "scorch",
							text = "Somebody's knocking over my collectors? Find them. Toast them.",
						},
					},
				},
				-- 3. The bookkeeper bot with the Crew's ledger
				{
					villain = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Catch the Torch Crew's bookkeeper bot",
					},
					at = "TorchGarage",
					lines = {
						{
							who = "Vanta",
							text = "His bookkeeper bot keeps the Crew's ledger. Every bribe, every fire. Get it.",
						},
						{
							who = "patch",
							text = "That bot's running for the Docks. Cut it off!",
						},
					},
				},
				-- 4. The ledger planted on Scorch's lieutenant; the Torch Crew's story as a comic page
				{
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Plant the ledger on Scorch's lieutenant",
					},
					at = "OpalRoom",
					scene = "scorchStory",
					lines = {
						{
							who = "Vanta",
							text = "Slip his ledger into his lieutenant's car. Sal will think his best man sold him out.",
						},
						{
							who = "scorch",
							text = "Who took my ledger?! Somebody in my own crew? Nobody trusts nobody till I find out!",
						},
					},
				},
				-- 5. The garage while the Crew fights itself
				{
					villain = {
						kind = "fight",
						home = true,
						squads = { { "BurglarBot", 3 }, { "Bomber", 2 } },
						text = "Scrap the Torch Crew's bots at the garage",
					},
					at = "TorchGarage",
					lines = {
						{
							who = "Vanta",
							text = "His crew is turning on itself. Hit the garage now, while nobody is watching his back.",
						},
						{
							who = "scorch",
							text = "My own garage? In MY town? Crew, light them up!",
						},
					},
				},
				-- 6. The finale in front of the garage: Sal Scorch in his magma suit
				{
					villain = {
						kind = "finale",
						enemy = "Redline", -- the suit and brain (a slim Fire racer); Scorch's look, name and title: dress
						dress = "Scorch",
						hpMult = 3,
						adds = { { "Bomber", 2 } },
						range = { 20, 60 },
						text = "Beat Sal Scorch in front of his own crew",
					},
					at = "TorchGarage",
					scene = "torchOut",
					lines = {
						{
							who = "scorch",
							text = "You work for the Duchess? Then tell her Old Town burns tonight. Starting with you!",
						},
						{
							who = "Vanta",
							text = "Beat him in front of his own crew. Nobody follows a boss who lost.",
						},
					},
				},
			},
		},
		-- Character line (nate's lore, build plan step 11): The Scoop. nate's draft: "a news reporter tries to get
		-- the truth out." Nora Bright, BHN 24's night reporter, keeps getting cut mid-sentence: a masked man in
		-- the control room, the Censor, decides what Brightharbor sees, and his blackout drones jam every screen
		-- that shows the rest. The Vigil find her vanished eyewitness, get her news van to the uplink and
		-- photograph the drones; the Dread Syndicate, promised every secret she never aired, grab the cut tapes,
		-- catch the bot with the control room key and sell a copy to a rival channel. Both hold the uplink on the
		-- studio roof while the story goes out, and fight the Censor live on air. Standalone: who the Censor
		-- works for is left open.
		{
			id = "TheScoop",
			bit = 12,
			name = "The Scoop",
			layer = "character",
			giver = "Nora",
			site = "Studio",
			unlock = { story = 6, level = 10, npc = true }, -- after Act 1's sixth mission; only from Nora
			villain = { name = "THE CENSOR", title = "HE DECIDES WHAT YOU SEE" },
			reward = { share = 3, title = "Front Page", style = "PressVest" },
			blurb = {
				hero = "Somebody cuts Brightharbor's news before it airs. Reporter Nora Bright wants it out.",
				villain = "A masked man decides what BHN 24 airs. A reporter will trade her secrets for help.",
			},
			lines = {
				offer = {
					hero = "Nora Bright, BHN 24. My stories keep getting cut, live, mid-sentence. I need someone the Censor can't scare.",
					villain = "You're not the kind I interview. But you get things done. Help me, and every secret I never aired is yours.",
				},
				resume = {
					hero = "Back for the story? Good. The Censor hasn't stopped, and neither have we.",
					villain = "Back? Good. The secrets are still yours once the story gets out.",
				},
				done = {
					hero = "The whole city saw it, live. No more cuts. That's the best story I ever ran. Thank you.",
					villain = "We're on air and the Censor's off it. A deal's a deal: every secret I never aired is yours.",
				},
			},
			steps = {
				-- 1. The BHN 24 news desk, the night a story goes black
				{
					hero = { kind = "talk", text = "Meet Nora Bright at BHN 24 Studios" },
					villain = { kind = "talk", text = "Hear Nora Bright out at BHN 24 Studios" },
					at = "Studio",
					scene = "newsDesk",
					lines = {
						{
							who = "Nora",
							hero = "Every time a story makes someone powerful look bad, the screen goes black. Every single time.",
							villain = "There's a man inside BHN 24 who decides what airs. He sits on a lot of secrets.",
						},
						{
							who = "patch",
							hero = "Wait, the news gets CUT? I thought my TV was just broken. Okay, I'm in.",
							villain = "A guy who controls the news? That's not a crook. That's the boss level.",
						},
					},
				},
				-- 2. The eyewitness from the cut story / the cut tapes
				{
					hero = {
						kind = "find",
						range = { 40, 140 },
						witness = true,
						text = "Find the eyewitness from the story that got cut",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "ShieldBearer", 1 },
						text = "Grab the cut tapes off the courier bots",
					},
					at = "Studio",
					lines = {
						{
							who = "censor",
							text = "Some stories are too loud for Brightharbor. Turn them down.",
						},
						{
							who = "Nora",
							hero = "My eyewitness went quiet after the cut. Find her before someone else does.",
							villain = "The cut tapes go out on courier bots, to be shredded. Three of them. Grab them.",
						},
					},
				},
				-- 3. The news van to the uplink / the control room key
				{
					hero = {
						kind = "escort",
						goal = 160,
						speed = 9,
						near = 40,
						text = "Get Nora's news van to the uplink safely",
					},
					villain = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Catch the bot with the control room key",
					},
					at = "Studio",
					lines = {
						{
							who = "censor",
							text = "A news van? How quaint. Drones, cut its signal. And its tyres.",
						},
						{
							who = "Nora",
							hero = "My van has the one uplink he can't cut. Keep it in one piece till we're set up.",
							villain = "The control room key rides on a runner bot. Catch it and we're inside.",
						},
					},
				},
				-- 4. The blackout drones on camera / a copy to a rival channel
				{
					hero = {
						kind = "photo",
						count = 3,
						range = { 30, 120 },
						text = "Photograph the blackout drones",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Sell a copy of the tapes to a rival channel",
					},
					at = "Studio",
					lines = {
						{
							who = "Nora",
							hero = "Those drones jam every screen on the block. Pictures, please. That's my proof.",
							villain = "The rival channel across town will pay for these. Then they'll air them. Everyone wins.",
						},
						{
							who = "patch",
							text = "Blackout drones! So that's why my cartoons cut out last Tuesday!",
						},
					},
				},
				-- 5. The uplink on the studio roof (both sides); the cut stories as a comic page
				{
					hero = {
						kind = "hold",
						seconds = 25,
						radius = 10,
						high = true,
						text = "Guard Nora's uplink on the studio roof",
						villainText = "Guard the uplink while the story goes live",
					},
					villain = "same",
					at = "Studio",
					scene = "cutStory",
					lines = {
						{
							who = "Nora",
							text = "Uplink's on the roof. Twenty-five seconds to reach every screen in the city. Hold it!",
						},
						{
							who = "censor",
							text = "Turn that off. TURN IT OFF. Nothing airs without me!",
						},
					},
				},
				-- 6. The finale live on air: the Censor in his shadow suit
				{
					hero = {
						kind = "finale",
						enemy = "MasqueARade", -- the suit and brain (a Shadow floater); the Censor's look, name and title: dress
						dress = "Censor",
						hpMult = 3,
						adds = { { "SparkDrone", 3 } },
						range = { 20, 60 },
						text = "Beat the Censor live on air",
						villainText = "Beat the Censor and take his secret files",
					},
					villain = "same",
					at = "Studio",
					scene = "onAir",
					lines = {
						{
							who = "censor",
							hero = "You think people want the truth? They want quiet. I give them quiet.",
							villain = "Secrets are worth more unseen. You of all people should know that.",
						},
						{
							who = "Nora",
							hero = "Camera's on you! Hit him hard, the whole city is watching!",
							villain = "Camera's rolling. Make it a good show and the files are yours.",
						},
					},
				},
			},
		},

		-- The origin lines (nate's lore, build plan step 11): one personal line per origin, offered only to heroes of
		-- that origin (unlock.origin, Config.Creator.origins). nate's drafts: lab "find the lab that woke you",
		-- alien "a signal from your bloodline", magic "the relic's last owner", tech "someone wants your suit
		-- back", training "your old master was taken". 6 quests each (the layer's 5 to 8), mostly standalone,
		-- each side its own flavour. All five end on the shared Spark lore: the origin never made the Spark, it
		-- only woke the one that was always there (each line's comic page ends on the same panel). Each finale
		-- villain wears a dress over an existing robot or costumed suit (no new enemy type).

		-- Lab origin: The Ashgrove Test. Ashgrove Labs paid volunteers to sit in the Kindler, a ring of light; on a
		-- Lab-Born hero's turn the machine lit up and woke their Spark, and the lab shut by morning. Now it runs
		-- again in secret: Doctor Holloway, its director, has no Spark and tests volunteers to learn to take one.
		-- The Vigil free the volunteers and smash the Kindlers; the Dread Syndicate steal the Kindling cells and
		-- sell the research. Both face Holloway in his shielded lab rig.
		{
			id = "AshgroveTest",
			bit = 13,
			name = "The Ashgrove Test",
			layer = "origin",
			giver = "Okafor",
			site = "Underlab",
			unlock = { origin = 1, story = 1, level = 5 }, -- Lab-Born heroes, after the prologue (gaps122, nate 2026-12-18; was the Safehouse)
			villain = { name = "DOCTOR HOLLOWAY", title = "DIRECTOR OF ASHGROVE LABS" },
			reward = { share = 3, title = "Test Passed", style = "KindlingCore" },
			blurb = {
				hero = "The lab that woke your Spark shut down overnight. Now its lights are back on.",
				villain = "The lab that woke your Spark is open again. Its research is worth a fortune.",
			},
			lines = {
				offer = {
					hero = "You're the one from the Ashgrove test. I was on shift that night. The lab is open again, and people go in.",
					villain = "You're the one from the Ashgrove test. The director owes us both, and his research sells.",
				},
				resume = {
					hero = "Back again? The volunteers are still in there. Let's finish this.",
					villain = "Back for the rest? Holloway's research won't steal itself.",
				},
				done = {
					hero = "The volunteers are home and the Kindlers are scrap. You passed the test. The real one.",
					villain = "The research is sold, the lab is dark and I got my back pay. Pleasure doing crimes.",
				},
			},
			steps = {
				-- 1. Dr. Okafor's story: the night of the test
				{
					hero = { kind = "talk", text = "Hear Dr. Okafor out at Ashgrove Labs" },
					villain = { kind = "talk", text = "Get Dr. Okafor's tip at Ashgrove Labs" },
					lines = {
						{
							who = "Okafor",
							hero = "The night of your test, the Kindler flashed and you lit up like a star. They shut the lab by morning.",
							villain = "The night of your test, the Kindler flashed and you lit up. Holloway hid it. I got fired.",
						},
						{
							who = "patch",
							hero = "Ashgrove's files were wiped the same week. Somebody really wanted that night forgotten.",
							villain = "Wiped files mean something worth hiding. Or worth selling.",
						},
					},
				},
				-- 2. A volunteer who ran / the courier with the director's keycard
				{
					hero = {
						kind = "find",
						range = { 100, 250 },
						witness = true,
						text = "Find a volunteer who ran from the lab",
					},
					villain = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Catch the courier bot with the director's keycard",
					},
					lines = {
						{
							who = "patch",
							hero = "A volunteer got out last night, still glowing. Her phone pinged somewhere around here.",
							villain = "That courier bot carries Holloway's keycard. Catch it and every door in the lab opens.",
						},
					},
				},
				-- 3. Into the lab: Okafor's old badge / the Kindling cells on the loading dock
				{
					hero = {
						kind = "hold",
						seconds = 20,
						radius = 12,
						text = "Shield Dr. Okafor while she opens the lab",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 60, 180 },
						guards = { "ShieldBearer", 1 },
						text = "Lift three Kindling cells from the loading dock",
					},
					lines = {
						{
							who = "Okafor",
							hero = "My old badge still works on the side door. Mostly. Keep the guard bots off me!",
							villain = "Kindling cells power the machine that woke you. Each one is worth a car.",
						},
						{
							who = "lodestar",
							hero = "A machine that wakes Sparks, back in business? I don't like it, kid. Watch your back in there.",
							villain = "Whatever you carry out of there, keep it away from people. That machine hurts folks.",
						},
					},
				},
				-- 4. Inside Ashgrove Labs: reception, the test chamber and the sublevel under it
				{
					hero = {
						kind = "pocket",
						layout = "ashlab",
						minutes = 12,
						text = "Get inside Ashgrove Labs",
						villainText = "Break into Ashgrove Labs",
						steps = {
							{
								kind = "defeat",
								room = 1,
								squads = { { "ShieldBearer", 2 }, { "BurglarBot", 2 } },
								text = "Clear the security bots from reception",
								villainText = "Scrap the security bots at the front desk",
							},
							{
								kind = "hold",
								at = "chamber",
								points = 1,
								seconds = 20,
								radius = 16,
								waves = { { "SparkDrone", 3 } },
								waveGap = 10,
								text = "Shield the volunteers in the test chamber",
								villainText = "Hold the chamber while the safe cracker runs",
							},
							{
								kind = "reach",
								at = "sublevel",
								text = "Take the sealed stairs to the sublevel",
								villainText = "Follow the stairs to the good stuff",
							},
							{
								kind = "break",
								list = "kindlers",
								points = 4,
								hits = 3,
								text = "Smash the Kindlers. Nobody else gets tested!",
								villainText = "Rip the Kindling cores out of the machines",
							},
							{
								kind = "boss",
								enemy = "Grappler",
								hpMult = 3,
								adds = { "SparkDrone", 2 },
								text = "Beat the lab's containment bot",
								villainText = "Scrap the containment bot for parts",
							},
						},
					},
					villain = "same",
					lines = {
						{
							who = "holloway",
							text = "Intruders in the test wing. Subject One, is that you? Come in. Let's finish your test.",
						},
					},
				},
				-- 5. Out with the volunteers / out with the cores; the truth about the Kindler
				{
					hero = { kind = "carry", range = { 80, 160 }, text = "Fly a volunteer home safe" },
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Rush the Kindling cores to your buyer",
					},
					scene = "kindlerTruth",
					lines = {
						{
							who = "Okafor",
							hero = "He tested hundreds. It only lit up people who already had a Spark. It never made one. Never.",
							villain = "It only ever woke a Spark someone already had. That's why he wants yours. Sell fast.",
						},
						{
							who = "holloway",
							text = "My Kindler woke them all. Not one Spark was mine. So I'll take the one I woke in you!",
						},
					},
				},
				-- 6. The finale: Doctor Holloway in his shielded lab rig at the lab's door
				{
					hero = {
						kind = "finale",
						enemy = "NullSentinel",
						dress = "Holloway",
						hpMult = 8,
						adds = { { "ShieldBearer", 2 }, { "SparkDrone", 2 } },
						range = { 60, 140 },
						text = "Stop Doctor Holloway. The test is over!",
						villainText = "Topple Holloway and take his lab",
					},
					villain = "same",
					scene = "hollowayRig",
					lines = {
						{
							who = "holloway",
							hero = "Every Spark I ever woke walked away from me. Not you, Subject One. You're coming back to the lab!",
							villain = "You took my cells, my files, my lab. Fine. I'll take the Spark my test woke in you!",
						},
					},
				},
			},
		},

		-- Alien origin: Starblood Calling. A song from the stars plays on Radio Hill's old mast, and only star blood
		-- hears it: an old pod, the ship a Star-Blooded hero's ancestor came down in long ago, has started to sing
		-- again. The Voidhound, an ancient star-hunting machine that followed that ship across the stars (not
		-- Crane's: standalone), hears it too. The Vigil boost the song, find the pod and guard its message; the
		-- Dread Syndicate grab the star-metal and steal the pod's core. Both face the Voidhound on the hill.
		{
			id = "StarbloodCalling",
			bit = 14,
			name = "Starblood Calling",
			layer = "origin",
			giver = "Ruth",
			site = "RadioMast",
			unlock = { origin = 2, story = 1, level = 5 }, -- Star-Blooded heroes, after the prologue (gaps122, nate 2026-12-18; was the Safehouse)
			villain = { name = "THE VOIDHOUND", title = "HUNTER FROM THE STARS" },
			reward = { share = 3, title = "Starborn", style = "StarfallWings" },
			blurb = {
				hero = "A song from the stars is playing on Radio Hill. Only star blood can hear it.",
				villain = "A song from the stars leads to star-metal nobody on Earth owns. Get there first.",
			},
			lines = {
				offer = {
					hero = "Radio Ruth. My old set has caught a song from the stars all week, and you're the only one who hums along.",
					villain = "Radio Ruth. Something up there is singing to you, and star-metal sells by the ounce.",
				},
				resume = {
					hero = "The song's still playing. Ready to follow it?",
					villain = "Still singing, still worth a fortune. Let's go.",
				},
				done = {
					hero = "The hunter is scrap and the song is quiet. Your people said hello, kid. Come back and visit.",
					villain = "Star-metal sold, hunter scrapped, and my radio's paid off. Nice doing business, starlight.",
				},
			},
			steps = {
				-- 1. Radio Ruth's story: the song on the old mast
				{
					hero = { kind = "talk", text = "Hear Radio Ruth out on Radio Hill" },
					villain = { kind = "talk", text = "Get Radio Ruth's tip on Radio Hill" },
					lines = {
						{
							who = "Ruth",
							hero = "Listen. That tune comes from the sky, and your Spark lights up every time it plays.",
							villain = "Hear that? A song from the stars. Wherever it leads, there's star-metal.",
						},
						{
							who = "patch",
							hero = "That signal isn't from any station on Earth. And it gets louder when YOU stand near the mast.",
							villain = "Whatever that signal comes from, nobody on Earth owns it yet. That makes it ours.",
						},
					},
				},
				-- 2. The hilltop beacon / the star-metal shards on the hillside
				{
					hero = { kind = "beacon", seconds = 20, text = "Boost the song at the hilltop beacon" },
					villain = {
						kind = "fetch",
						count = 3,
						range = { 60, 180 },
						guards = { "BurglarBot", 1 },
						text = "Grab the star-metal shards on the hillside",
					},
					lines = {
						{
							who = "Ruth",
							hero = "Hold the beacon up top and my set can tune right in. Twenty seconds should do it.",
							villain = "Bits of star-metal fell all over this hill. Somebody else is picking them up too.",
						},
					},
				},
				-- 3. The hunter's drones arrive
				{
					hero = {
						kind = "fight",
						squads = { { "SparkDrone", 4 }, { "BurglarBot", 2 } },
						range = { 60, 150 },
						text = "Drive off the hunter drones on the hill",
					},
					villain = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Catch the hunter drone with a star shard",
					},
					lines = {
						{
							who = "voidhound",
							text = "STAR BLOOD DETECTED. THE HUNT BEGINS. COLLECTION IS CERTAIN.",
						},
						{
							who = "patch",
							hero = "Those drones aren't from around here. They're tracking the song. They're tracking YOU.",
							villain = "Those drones are tracking the song, and the shards. Don't let them get away with yours.",
						},
					},
				},
				-- 4. The pod / the collector
				{
					hero = { kind = "find", range = { 100, 250 }, text = "Find the pod the song comes from" },
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Sell the star shards to a collector",
					},
					lines = {
						{
							who = "Ruth",
							hero = "The song is loudest past the hill. Something fell out there, a long, long time ago.",
							villain = "A collector's waiting at the drop. Star-metal, cash only, no questions.",
						},
					},
				},
				-- 5. The pod's message / the pod's core
				{
					hero = {
						kind = "hold",
						seconds = 25,
						radius = 12,
						text = "Guard the pod while it plays its message",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 70,
						time = 45,
						text = "Outrun the hunter with the pod's star core",
					},
					scene = "podMessage",
					lines = {
						{
							who = "Ruth",
							hero = "It's a message: 'Every Spark is one Spark. Our blood only woke yours.' Kid, your people knew.",
							villain = "The pod says every Spark is one Spark, and star blood woke yours. The hunter wants it. RUN.",
						},
					},
				},
				-- 6. The finale: the Voidhound lands on Radio Hill
				{
					hero = {
						kind = "finale",
						enemy = "Captain",
						dress = "Voidhound",
						hpMult = 14,
						adds = { { "SparkDrone", 3 } },
						range = { 60, 140 },
						text = "Stop the Voidhound. The hunt ends here!",
						villainText = "Scrap the Voidhound and sell its parts",
					},
					villain = "same",
					scene = "voidhoundLands",
					lines = {
						{
							who = "voidhound",
							hero = "ONE SPARK FROM THE STARS, STILL UNCLAIMED. HOLD STILL, STAR BLOOD.",
							villain = "THIEF WITH STAR BLOOD. DOUBLE BOUNTY. HOLD STILL.",
						},
					},
				},
			},
		},

		-- Magic origin: The Last Owner. A Relic-Bound hero's relic was Ambrose the Astonishing's, a stage magician
		-- who vanished on stage forty years ago. Auntie Moth, who sold it, says he is alive, hiding in Old Town, and
		-- his old rival Morrow the Mirage (a jealous illusionist with no Spark, in a powered rig of mirrors and
		-- wires) is hunting the relic. The Vigil find Ambrose, expose Morrow's robots and get him out; the Dread
		-- Syndicate rob Ambrose's hidden trunks and his vault. Both face Morrow's last trick.
		{
			id = "LastOwner",
			bit = 15,
			name = "The Last Owner",
			layer = "origin",
			giver = "Moth",
			site = "VintageCurios",
			unlock = { origin = 3, story = 1, level = 5 }, -- Relic-Bound heroes, after the prologue (gaps122, nate 2026-12-18; was the Safehouse)
			villain = { name = "MORROW THE MIRAGE", title = "THE JEALOUS ILLUSIONIST" },
			reward = { share = 3, title = "Relic Keeper", style = "MoonstoneCirclet" },
			blurb = {
				hero = "Your relic had an owner before you: Ambrose the Astonishing. Someone is hunting him.",
				villain = "Your relic's last owner hid forty years of stage gold. A rival wants it too.",
			},
			lines = {
				offer = {
					hero = "That relic picked you off my shelf, dear. Before you, it was Ambrose's. He's in trouble.",
					villain = "That relic was Ambrose the Astonishing's. He hid the rest of his fortune. All of it.",
				},
				resume = {
					hero = "Back again? Ambrose is counting on you. So am I.",
					villain = "Back for more gold? Ambrose hid plenty.",
				},
				done = {
					hero = "Ambrose is safe and Morrow's mirrors are in pieces. The relic chose well, dear.",
					villain = "Trunks emptied, vault cracked, Morrow scrapped. I'll take my cut in gold, dear.",
				},
			},
			steps = {
				-- 1. Auntie Moth's story: the relic's last owner
				{
					hero = { kind = "talk", text = "Hear Auntie Moth out at her curio shop" },
					villain = { kind = "talk", text = "Get Auntie Moth's tip at her curio shop" },
					lines = {
						{
							who = "Moth",
							hero = "Your relic belonged to Ambrose the Astonishing. He's alive, hiding in Old Town, and someone is hunting him.",
							villain = "Ambrose hid his trunks of stage gold all over Old Town. Forty years. Still locked.",
						},
						{
							who = "patch",
							hero = "Ambrose the Astonishing? Old posters say he vanished on stage forty years ago. Like, actually vanished.",
							villain = "Forty years of hidden stage gold? Somebody's about to get rich. Might as well be us.",
						},
					},
				},
				-- 2. Ambrose in hiding / his locked trunks
				{
					hero = {
						kind = "find",
						range = { 100, 250 },
						witness = true,
						text = "Find Ambrose, the relic's last owner",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 60, 180 },
						guards = { "BurglarBot", 1 },
						text = "Pick the locks on Ambrose's hidden trunks",
					},
					lines = {
						{
							who = "Moth",
							hero = "Look for an old man feeding the pigeons, with playing cards up his sleeves.",
							villain = "Each trunk is locked with a trick. Each one is also full. Go on, dear.",
						},
					},
				},
				-- 3. Morrow's robots close in / the stagehand with the map
				{
					hero = {
						kind = "photo",
						count = 3,
						range = { 40, 140 },
						text = "Photograph the shadow bots stalking Ambrose",
					},
					villain = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Catch the stagehand bot with Ambrose's map",
					},
					lines = {
						{
							who = "ambrose",
							hero = "So the relic found you. Good. My old rival Morrow hunts it, and his robots are everywhere.",
							villain = "After my trunks, are you? Ha! Morrow's robots want them too. And my relic.",
						},
						{
							who = "morrow",
							text = "Ambrose, old friend. Forty years in hiding. Give me the relic, and I'll make you vanish properly.",
						},
					},
				},
				-- 4. Out of Old Town / the stage gold
				{
					hero = {
						kind = "escort",
						goal = 160,
						speed = 9,
						near = 40,
						text = "Get Ambrose's old show van out of Old Town",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Fence Ambrose's stage gold at the drop",
					},
					lines = {
						{
							who = "lodestar",
							hero = "An old magician, a jealous rival and a relic. Get the old man somewhere safe. I'll watch the roofs.",
							villain = "Steal from the old man if you must. But if Morrow grabs him, you'll answer to me.",
						},
					},
				},
				-- 5. Morrow's troupe strikes / the race to the vault; the truth about the relic
				{
					hero = {
						kind = "fight",
						squads = { { "ShieldBearer", 1 }, { "BurglarBot", 3 } },
						range = { 60, 150 },
						text = "Stop Morrow's troupe grabbing Ambrose",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Beat Morrow's runners to the vault",
					},
					scene = "relicTruth",
					lines = {
						{
							who = "ambrose",
							hero = "The relic was never magic. It only woke the Spark I already had. Yours too. Morrow has none.",
							villain = "A secret, thief: the relic has no power. It only woke your Spark. Morrow can't stand it.",
						},
					},
				},
				-- 6. The finale: Morrow's last trick
				{
					hero = {
						kind = "finale",
						enemy = "MasqueARade",
						dress = "Morrow",
						hpMult = 3,
						adds = { { "BurglarBot", 2 }, { "SparkDrone", 2 } },
						range = { 60, 140 },
						text = "Break Morrow's last trick!",
						villainText = "Rob Morrow blind at his own show",
					},
					villain = "same",
					scene = "morrowCurtain",
					lines = {
						{
							who = "morrow",
							hero = "My greatest trick! The relic's new owner... VANISHES!",
							villain = "A thief at my show? Watch closely. Your pockets are about to vanish!",
						},
					},
				},
			},
		},

		-- Tech origin: Suit Recall. A Suit-Forged hero built the suit in Tinker Tess's garage from scrapyard junk and
		-- a dead power core that only lit up when they strapped in. Now Clawback, a repo king whose robots
		-- "recover" anything that glows, says the core is his. The Vigil chase off the repo bots, save Tess's parts
		-- and expose the fake repo orders; the Dread Syndicate rob Clawback's crew and his yard. Both face Clawback
		-- in his hooked repo rig.
		{
			id = "SuitRecall",
			bit = 16,
			name = "Suit Recall",
			layer = "origin",
			giver = "Tess",
			site = "Workshop",
			unlock = { origin = 4, story = 1, level = 5 }, -- Suit-Forged heroes, after the prologue (gaps122, nate 2026-12-18; was the Safehouse)
			villain = { name = "CLAWBACK", title = "THE REPO KING" },
			reward = { share = 3, title = "No Returns", style = "ClawbackGauntlet" },
			blurb = {
				hero = "The scrap core in your suit lit up when you put it on. Now a repo king wants it.",
				villain = "A repo king wants your suit back. His yard is full of other people's things.",
			},
			lines = {
				offer = {
					hero = "Remember the dead core we pulled from the scrap? A repo king says it's his. His robots took my garage door!",
					villain = "Clawback's repo crew wants your suit. His yard is stuffed with stolen gear. Shopping trip?",
				},
				resume = {
					hero = "Back? Good. The repo bots haven't given up, and neither have I.",
					villain = "Back for another load? The yard isn't empty yet.",
				},
				done = {
					hero = "Clawback's rig is scrap and the core stays with you. No returns, no refunds.",
					villain = "His yard's empty, his rig's scrap and my garage has a new door. Nice work.",
				},
			},
			steps = {
				-- 1. Tinker Tess's story: the suit from the scrapyard
				{
					hero = { kind = "talk", text = "Hear Tinker Tess out at her garage" },
					villain = { kind = "talk", text = "Get Tinker Tess's tip at her garage" },
					lines = {
						{
							who = "Tess",
							hero = "That core was dead scrap until you strapped in. Then it lit up. Now a repo crew wants it back.",
							villain = "Clawback repossesses anything that glows. Your suit glows. So does everything in his yard.",
						},
						{
							who = "patch",
							hero = "Clawback Recovery? They 'recover' stuff that was never theirs. Lots of it.",
							villain = "Clawback Recovery. A yard full of other people's stuff and not nearly enough guards.",
						},
					},
				},
				-- 2. The repo bots at the garage / the parts they took
				{
					hero = {
						kind = "fight",
						squads = { { "BurglarBot", 3 }, { "BruteBot", 1 } },
						range = { 40, 120 },
						text = "Chase the repo bots away from the garage",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 60, 180 },
						guards = { "BruteBot", 1 },
						text = "Steal back the parts the repo bots took",
					},
					lines = {
						{
							who = "clawback",
							text = "This is Clawback Recovery. That suit is overdue. Hand it over, or we take the whole garage.",
						},
					},
				},
				-- 3. Tess's parts truck / the tow truck keys
				{
					hero = {
						kind = "escort",
						goal = 160,
						speed = 9,
						near = 40,
						text = "Drive Tess's parts truck somewhere safe",
					},
					villain = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Catch the repo bot with the tow truck keys",
					},
					lines = {
						{
							who = "Tess",
							hero = "Every spare part I own is in that truck. Keep the tow bots off it!",
							villain = "Their tow truck keys are on that runner bot. A tow truck of our very own.",
						},
					},
				},
				-- 4. The fake repo orders / the tow truck's parts
				{
					hero = {
						kind = "photo",
						count = 3,
						range = { 40, 140 },
						text = "Get the repo bots' fake orders on camera",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Sell the tow truck's parts at the drop",
					},
					lines = {
						{
							who = "patch",
							hero = "Their 'repo orders' are fakes. Snap the bots carrying them and I'll put the proof online.",
							villain = "Tow trucks sell by the piece. The buyer's waiting. Don't scratch it.",
						},
					},
				},
				-- 5. Locking the core / the yard's stolen gear; the truth about the core
				{
					hero = {
						kind = "hold",
						seconds = 20,
						radius = 12,
						text = "Guard Tess while she locks down your core",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Rush the yard's stolen gear past the drones",
					},
					scene = "coreTruth",
					lines = {
						{
							who = "Tess",
							hero = "The core was dead when I found it. It never made your power. It only woke the Spark already in you.",
							villain = "Clawback thinks the core makes the power. Nope. It only woke your Spark. Without you it's a doorstop.",
						},
					},
				},
				-- 6. The finale: Clawback in his repo rig
				{
					hero = {
						kind = "finale",
						enemy = "Grappler",
						dress = "Clawback",
						hpMult = 14,
						adds = { { "BruteBot", 1 }, { "BurglarBot", 2 } },
						range = { 60, 140 },
						text = "Stop Clawback. This suit is not for sale!",
						villainText = "Repossess Clawback's rig for scrap",
					},
					villain = "same",
					scene = "clawbackClaim",
					lines = {
						{
							who = "clawback",
							hero = "Final notice! That suit, that core, that Spark. Clawback Recovery takes it ALL back!",
							villain = "You robbed my yard? Then you're overdue, thief. I'm repossessing YOU!",
						},
					},
				},
			},
		},

		-- Training origin: The Taken Master. A Self-Made hero trained for years at Master Hoshi's dojo on Willow
		-- Street until their Spark woke one dawn. Now Hoshi has been taken by Gale, his angriest old student,
		-- whose Spark never woke: he built a speed rig instead and runs a rich fight school, the Iron Hall, and he
		-- wants the "secret" he thinks Hoshi hid. The Vigil find the witness, free Hoshi and fly him home; the Dread
		-- Syndicate rob the school's purses and trophies and ransom Hoshi's scroll. Both face Gale.
		{
			id = "TakenMaster",
			bit = 17,
			name = "The Taken Master",
			layer = "origin",
			giver = "Kiko",
			site = "WillowDojo",
			unlock = { origin = 5, story = 1, level = 5 }, -- Self-Made heroes, after the prologue (gaps122, nate 2026-12-18; was the Safehouse)
			villain = { name = "GALE", title = "THE MASTER'S FALLEN STUDENT" },
			reward = { share = 3, title = "Lesson Learned", style = "MastersBelt" },
			blurb = {
				hero = "Master Hoshi trained you until your Spark woke. Now someone has taken him.",
				villain = "Your old master was taken. His kidnapper's fight school runs on prize money.",
			},
			lines = {
				offer = {
					hero = "You're one of Master Hoshi's old students! He's gone. A man in a racing rig took him in the night.",
					villain = "You trained with Master Hoshi too? He's been taken. The man who did it runs a rich fight school.",
				},
				resume = {
					hero = "Back to train? Master Hoshi would say: again, and better.",
					villain = "Back for more of Gale's prize money? There's plenty.",
				},
				done = {
					hero = "Master Hoshi is home, and Gale's rig is cold. He says you've learned the last lesson.",
					villain = "Gale's school is broke and the master is home. You're still a bad student, though.",
				},
			},
			steps = {
				-- 1. Kiko's story: the dojo, the master, the dawn your Spark woke
				{
					hero = { kind = "talk", text = "Hear Kiko out at the Willow Street Dojo" },
					villain = { kind = "talk", text = "Get Kiko's tip at the Willow Street Dojo" },
					lines = {
						{
							who = "Kiko",
							hero = "Master Hoshi says you trained longer than anyone, until your Spark woke one dawn. Please find him!",
							villain = "Master Hoshi always said you'd go your own way. The man who took him calls himself Gale.",
						},
						{
							who = "lodestar",
							hero = "Hoshi? He taught half the old heroes how to fall without breaking. Whoever took him wants something.",
							villain = "Hoshi taught me to fall without breaking, years back. Help the kid, whatever your reasons.",
						},
					},
				},
				-- 2. The witness / the prize purses
				{
					hero = {
						kind = "find",
						range = { 100, 250 },
						witness = true,
						text = "Find the student who saw the master taken",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 60, 180 },
						guards = { "BruteBot", 1 },
						text = "Swipe three prize purses from Gale's fighters",
					},
					lines = {
						{
							who = "Kiko",
							hero = "One of the big kids saw everything. He ran and hid. He'll trust you.",
							villain = "Gale pays his fighters in cash. The purses are all over the street.",
						},
					},
				},
				-- 3. The master's old rooftop course, both sides
				{
					hero = {
						kind = "race",
						checkpoints = 5,
						gap = 60,
						time = 50,
						text = "Run Master Hoshi's old training course",
						villainText = "Run the course faster than Gale's runners",
					},
					villain = "same",
					lines = {
						{
							who = "Kiko",
							hero = "This was his favourite course. Run it like he taught you. His trail starts at the end.",
							villain = "Gale's runners use the master's old course. Beat them to the end and follow them.",
						},
					},
				},
				-- 4. Inside the Iron Hall: the locker room, the training floor and the inner dojo under it
				{
					hero = {
						kind = "pocket",
						layout = "ironhall",
						minutes = 12,
						text = "Break into Gale's Iron Hall",
						villainText = "Rob Gale's Iron Hall",
						steps = {
							{
								kind = "defeat",
								room = 1,
								squads = { { "BruteBot", 2 }, { "BurglarBot", 2 } },
								text = "Beat the sparring bots in the locker room",
								villainText = "Scrap the sparring bots by the lockers",
							},
							{
								kind = "hold",
								at = "hall",
								points = 1,
								seconds = 20,
								radius = 16,
								waves = { { "BurglarBot", 3 } },
								waveGap = 10,
								text = "Hold the training floor for the captive students",
								villainText = "Hold the floor while the safe drill runs",
							},
							{
								kind = "reach",
								at = "inner",
								text = "Take the iron stairs down to the inner dojo",
								villainText = "Follow the stairs to the trophy vault",
							},
							{
								kind = "break",
								list = "chains",
								points = 4,
								hits = 3,
								text = "Break the chains holding Master Hoshi",
								villainText = "Break the chains off the prize cage",
							},
							{
								kind = "boss",
								enemy = "NullSentinel",
								hpMult = 3,
								adds = { "BurglarBot", 2 },
								text = "Beat the Iron Gatekeeper. Strike its side!",
								villainText = "Scrap the Iron Gatekeeper",
							},
						},
					},
					villain = "same",
					lines = {
						{
							who = "hoshi",
							hero = "You came. Good. Remember: a wall has two sides, and so does every guard. Go around it.",
							villain = "You came for gold, not for me. Still. Hit that iron guard from the side, student.",
						},
					},
				},
				-- 5. Master Hoshi home / his scroll at the drop; the master's last lesson
				{
					hero = { kind = "carry", range = { 80, 160 }, text = "Fly Master Hoshi home to the dojo" },
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Ransom Master Hoshi's scroll at the drop",
					},
					scene = "masterLesson",
					lines = {
						{
							who = "hoshi",
							hero = "Gale thinks I hid a secret that makes a Spark. There is none. Training only wakes what is there.",
							villain = "Ransom my scroll? It says only this: no one gives you a Spark. Training wakes what is there.",
						},
						{
							who = "gale",
							text = "You took the old man back? Then fight me, and I'll beat his secret out of you!",
						},
					},
				},
				-- 6. The finale: Gale in his racing rig
				{
					hero = {
						kind = "finale",
						enemy = "Redline",
						dress = "Gale",
						hpMult = 3,
						adds = { { "BruteBot", 2 } },
						range = { 60, 140 },
						text = "Beat Gale. Show him the last lesson!",
						villainText = "Beat Gale and take his school",
					},
					villain = "same",
					scene = "galeChallenge",
					lines = {
						{
							who = "gale",
							hero = "Hoshi's favourite! I trained harder than you, and my Spark never woke. So I built one. Fight me!",
							villain = "A thief from Hoshi's dojo? You're no better than me. Let's see whose fists are faster!",
						},
					},
				},
			},
		},
		-- 2026-11-22 (Lane B; nate 16:01Z: "Make sure side quests are interesting though. I did tell you that heroes
		-- and villains have different side quests right"): one-side chains, each its own story for its side only.
		-- Night Shift (Vigil only, character line): St. Brigid's Spark-powered patients wake drained, remembering
		-- nothing. Nurse Rosa's trail of night transfers leads to orderly bots, a hidden ward and, at the end, the
		-- hospital's kindly night director, Dr. Vane, whose own Spark is going out. The twist lands at step 5:
		-- every transfer slip carries his signature.
		{
			id = "NightShift",
			bit = 22,
			name = "Night Shift",
			layer = "character",
			giver = "Rosa",
			site = "Hospital",
			unlock = { story = 3, level = 8, side = "hero", npc = true }, -- after Act 1's third mission; Vigil only
			villain = { name = "THE NIGHT DOCTOR", title = "ST. BRIGID'S NIGHT DIRECTOR" },
			reward = { share = 3, title = "Night Light" },
			blurb = {
				hero = "Spark patients at St. Brigid's wake up drained. Nurse Rosa wants to know who visits.",
			},
			lines = {
				offer = {
					text = "Three of my Spark patients woke up empty this week. No Spark, no memory. Something visits them at night.",
				},
				resume = {
					text = "You're back. Good. Another patient woke up drained last night.",
				},
				done = {
					text = "Dr. Vane is getting real help now, and my patients' Sparks are coming back. Thank you, hero.",
				},
			},
			steps = {
				-- 1. Rosa at the hospital door: the drained patients
				{
					hero = { kind = "talk", text = "Meet Nurse Rosa at St. Brigid's" },
					at = "Hospital",
					lines = {
						{
							who = "Rosa",
							text = "Every one of them was moved in the night. Different wards, same story. They don't remember a thing.",
						},
						{
							who = "patch",
							text = "Sparks don't just switch off. Somebody is taking them. Let's find out who.",
						},
					},
				},
				-- 2. The back lot: what the night visitor dropped
				{
					hero = {
						kind = "find",
						range = { 60, 160 },
						text = "Search the hospital's back lot for clues",
					},
					at = "Hospital",
					lines = {
						{
							who = "Rosa",
							text = "The night porter saw lights out back around three. Look where the ambulances park.",
						},
						{
							who = "patch",
							text = "A glass vial, still glowing. That's a Spark in a bottle. Somebody's collecting.",
						},
					},
				},
				-- 3. The orderly bots on their rounds
				{
					hero = {
						kind = "photo",
						count = 3,
						range = { 60, 180 },
						text = "Photograph the orderly bots on their night rounds",
					},
					at = "Hospital",
					lines = {
						{
							who = "Rosa",
							text = "We don't own any orderly bots. But I've seen them in the halls after midnight.",
						},
						{
							who = "patch",
							text = "Get their serial plates on camera. Somebody had to sign for them.",
						},
					},
				},
				-- 4. The bot with the night's transfer list
				{
					hero = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Catch the orderly bot with the transfer list",
					},
					at = "Hospital",
					lines = {
						{
							who = "patch",
							text = "One of them's running with a clipboard. That's tonight's list. Don't let it reach the river!",
						},
					},
				},
				-- 5. The twist: the signature on every slip; carry tonight's patient back
				{
					hero = {
						kind = "carry",
						range = { 120, 220 },
						text = "Fly tonight's patient back to Rosa",
					},
					at = "Hospital",
					scene = "nightShiftStory",
					lines = {
						{
							who = "Rosa",
							text = "These slips... they're all signed by Dr. Vane. He hired me. He held my hand at my first night shift.",
						},
						{
							who = "patch",
							text = "Tonight's name is on that list, and the bots already took her. Get her back before they start.",
						},
					},
				},
				-- 6. The hidden ward under the hospital
				{
					hero = {
						kind = "fight",
						squads = { { "SparkDrone", 3 }, { "BurglarBot", 2 } },
						range = { 40, 140 },
						text = "Break up the night ward's guard bots",
					},
					at = "Hospital",
					lines = {
						{
							who = "patch",
							text = "Old boiler rooms under the east wing. Bots, and a machine full of glowing vials.",
						},
						{
							who = "vane",
							text = "Please don't touch the machine. Those Sparks grow back in a week. Mine never will.",
						},
					},
				},
				-- 7. Hold the ward while Rosa sends the Sparks home
				{
					hero = {
						kind = "hold",
						seconds = 25,
						radius = 12,
						text = "Guard Rosa while she sends the Sparks home",
					},
					at = "Hospital",
					lines = {
						{
							who = "Rosa",
							text = "If I open every vial at once, each Spark should find its way home. Keep his bots off me!",
						},
						{
							who = "vane",
							text = "Rosa, stop! Without them I'm gone by morning. You of all people know what that means!",
						},
					},
				},
				-- 8. The finale on the hospital roof: Dr. Vane in the dark
				{
					hero = {
						kind = "finale",
						enemy = "MasqueARade",
						dress = "NightDoctor",
						hpMult = 3,
						adds = { { "SparkDrone", 2 } },
						range = { 20, 60 },
						text = "Stop the Night Doctor on the roof",
					},
					at = "Hospital",
					lines = {
						{
							who = "vane",
							text = "Thirty years I healed this city. Is one more night so much to ask? Lights out, hero.",
						},
						{
							who = "Rosa",
							text = "Don't hurt him more than you have to. He's sick. He was a good doctor once.",
						},
					},
				},
			},
		},
		-- The Double Cross (Syndicate only, character line): Tilly Two-Tone, the Docks' best getaway driver, offers a
		-- rookie a big score: the Brightharbor Mint's coin truck. The casing, the stolen uniforms and the lookout all
		-- go to plan until the truck opens empty: the job is a bounty hunter's sting, and Tilly sold you to clear
		-- her own bounty. You catch her drone with the contract and take the bounty hunter down in front of her.
		{
			id = "DoubleCross",
			bit = 23,
			name = "The Double Cross",
			layer = "character",
			giver = "Tilly",
			site = "TillyGarage",
			unlock = { story = 3, level = 8, side = "villain", npc = true }, -- after Act 1's third mission; villains only
			villain = { name = "MARSHAL KANE BRASS", title = "HE COLLECTS ON ROOKIES" },
			reward = { share = 3, title = "Double Crosser" },
			blurb = {
				villain = "Tilly Two-Tone has a big job: the Mint's coin truck. Everything about it is too easy.",
			},
			lines = {
				offer = {
					text = "Kid, I've got the job of the year. The Mint's coin truck, one guard, no capes. I drive, you lift.",
				},
				resume = {
					text = "Back for the truck? It still runs Thursdays. So do we.",
				},
				done = {
					text = "No hard feelings? Fine, hard feelings. Here's your cut, and here's Brass's badge. Frame it.",
				},
			},
			steps = {
				-- 1. Tilly's garage: the pitch
				{
					villain = { kind = "talk", text = "Hear Tilly's pitch at Two-Tone Motors" },
					at = "TillyGarage",
					lines = {
						{
							who = "Tilly",
							text = "Every Thursday the Mint moves coins down Harbour Road. One truck, one guard bot. Easy money.",
						},
						{
							who = "patch",
							text = "The Mint's truck with one guard? Somebody's either lazy or very clever.",
						},
					},
				},
				-- 2. Casing the route
				{
					villain = {
						kind = "photo",
						count = 3,
						range = { 60, 180 },
						text = "Photograph the truck's guard bots along the route",
					},
					at = "TillyGarage",
					lines = {
						{
							who = "Tilly",
							text = "Snap the guard posts on the route. I want to know every bolt on every bot.",
						},
						{
							who = "patch",
							text = "Funny. Those aren't Mint bots. The paint's fresh over the old Vigil stars.",
						},
					},
				},
				-- 3. The uniforms
				{
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "BurglarBot", 2 },
						text = "Lift three Mint guard uniforms from the depot",
					},
					at = "TillyGarage",
					lines = {
						{
							who = "Tilly",
							text = "We walk up dressed as the Mint's own crew. Nobody shoots their own crew.",
						},
					},
				},
				-- 4. The lookout
				{
					villain = {
						kind = "reach",
						high = 40,
						range = { 120, 260 },
						text = "Get to the overpass lookout before the truck",
					},
					at = "TillyGarage",
					lines = {
						{
							who = "Tilly",
							text = "Get up high on the overpass. Signal me when the truck turns the corner.",
						},
						{
							who = "patch",
							text = "Tilly's van just drove the other way. Wasn't she the driver?",
						},
					},
				},
				-- 5. The job: plant the tracker and open the truck (the twist: it's empty)
				{
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Plant Tilly's tracker on the coin truck",
					},
					at = "TillyGarage",
					scene = "doubleCrossStory",
					lines = {
						{
							who = "patch",
							text = "The truck's empty. No coins, no guard. Just a camera pointed right at you.",
						},
						{
							who = "brass",
							text = "Smile, rookie. Tilly sold you for her own bounty. You're worth more to me than any coin truck.",
						},
					},
				},
				-- 6. The sting springs
				{
					villain = {
						kind = "fight",
						squads = { { "ShieldBearer", 2 }, { "BurglarBot", 3 } },
						range = { 40, 140 },
						text = "Fight your way out of Brass's sting",
					},
					at = "TillyGarage",
					lines = {
						{
							who = "brass",
							text = "Bounty bots, bag the rookie. Gently. I get paid more if they can still talk.",
						},
					},
				},
				-- 7. Tilly's drone with the bounty contract
				{
					villain = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 24,
						text = "Catch Tilly's drone with the bounty contract",
					},
					at = "TillyGarage",
					lines = {
						{
							who = "Tilly",
							text = "It's not personal, kid! Brass had my name on a list. Now he has yours. That's the business!",
						},
						{
							who = "patch",
							text = "That drone has the contract with Brass's name on it. Catch it and you own both of them.",
						},
					},
				},
				-- 8. The finale on the docks: Marshal Brass in his bounty rig, Tilly watching
				{
					villain = {
						kind = "finale",
						enemy = "Bramblebeast",
						dress = "MarshalBrass",
						hpMult = 4,
						adds = { { "ShieldBearer", 1 } },
						range = { 20, 60 },
						text = "Beat Marshal Brass in front of Tilly",
					},
					at = "TillyGarage",
					lines = {
						{
							who = "brass",
							text = "Twelve rookies this year and not one got away. You'll look good on my wall.",
						},
						{
							who = "Tilly",
							text = "Okay, okay! He's slow on the left. Always was. Now we're even, right? Right?",
						},
					},
				},
			},
		},
		-- Fan Mail (Vigil only, character line): Penny runs your fan club out of Panel & Page Comics. Fan letters tip
		-- off robot attacks before they happen, and a drone films every rescue. The twist at step 5: the club's
		-- own vice president, Rex Archer, picks every meetup spot. He stages the attacks so he can "save the day"
		-- on camera in a knock-off of your suit, and his next show puts the whole fan club in danger.
		{
			id = "FanMail",
			bit = 24,
			name = "Fan Mail",
			layer = "character",
			giver = "Penny",
			site = "ComicShop",
			unlock = { story = 4, level = 10, side = "hero", npc = true }, -- after Act 1's fourth mission; Vigil only
			villain = { name = "THE SUPERFAN", title = "YOUR NUMBER ONE FAN" },
			reward = { share = 3, title = "Fan Favourite" },
			blurb = {
				hero = "You have a fan club now! Penny runs it, and the fan letters keep knowing too much.",
			},
			lines = {
				offer = {
					text = "Oh my gosh, it's you! I run your fan club! Can I show you something weird about our letters?",
				},
				resume = {
					text = "You came back! The club has been SO busy. And another weird letter showed up.",
				},
				done = {
					text = "The club voted. You're still our favourite. Rex is getting help, and we got a new vice president: me!",
				},
			},
			steps = {
				-- 1. Penny at the comic shop: the club and its letters
				{
					hero = { kind = "talk", text = "Meet Penny at Panel & Page Comics" },
					at = "ComicShop",
					lines = {
						{
							who = "Penny",
							text = "Forty members! We meet every week. But look: every letter says where robots will show up next.",
						},
						{
							who = "patch",
							text = "A fan who knows the future? That's not a fan. That's a plan. Let's read the rest.",
						},
					},
				},
				-- 2. The letters in the club's drop boxes around the block
				{
					hero = {
						kind = "fetch",
						count = 3,
						range = { 60, 180 },
						text = "Collect the fan letters from the club's drop boxes",
					},
					at = "ComicShop",
					lines = {
						{
							who = "Penny",
							text = "We put drop boxes on three corners so fans can write to you. Bring them back and we'll read them together!",
						},
					},
				},
				-- 3. The tip comes true
				{
					hero = {
						kind = "incident",
						count = 1,
						text = "Stop the attack the fan letter warned about",
					},
					at = "ComicShop",
					lines = {
						{
							who = "patch",
							text = "One letter says robots hit a street near here at noon. It's 11:58. Go!",
						},
					},
				},
				-- 4. The drone filming the rescue
				{
					hero = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Catch the bot that filmed the attack",
					},
					at = "ComicShop",
					lines = {
						{
							who = "patch",
							text = "A bot with a camera was recording the whole fight. Somebody wanted footage. Grab it!",
						},
					},
				},
				-- 5. The twist: the footage goes to the club's vice president
				{
					hero = {
						kind = "find",
						range = { 60, 160 },
						text = "Find where the camera bot sends its footage",
					},
					at = "ComicShop",
					scene = "fanMailStory",
					lines = {
						{
							who = "patch",
							text = "The upload goes to a garage near the shop. The account belongs to... Rex Archer?",
						},
						{
							who = "Penny",
							text = "Rex is our vice president! He picks every meetup spot. He made us all matching capes!",
						},
					},
				},
				-- 6. The staged attack, before it starts
				{
					hero = {
						kind = "fight",
						squads = { { "BurglarBot", 3 }, { "SparkDrone", 2 } },
						range = { 40, 140 },
						text = "Smash Rex's staged robot attack before it starts",
					},
					at = "ComicShop",
					lines = {
						{
							who = "patch",
							text = "He's hacked a whole crew of bots and parked them by the comic shop. Tonight's 'attack' is the fan club.",
						},
						{
							who = "superfan",
							text = "Hey! Those are MY robots! Do you know how long it took to set up this rescue?",
						},
					},
				},
				-- 7. Get the club out
				{
					hero = {
						kind = "escort",
						goal = 160,
						speed = 9,
						near = 40,
						text = "Get the fan club's bus out of Rex's trap",
					},
					at = "ComicShop",
					lines = {
						{
							who = "Penny",
							text = "Everyone's on the club bus for the meetup Rex picked. He said it was a surprise!",
						},
						{
							who = "patch",
							text = "Stay with that bus. Whatever Rex planned for the meetup, it's not cake.",
						},
					},
				},
				-- 8. The finale on the comic shop's street: the Superfan in his copy of your suit
				{
					hero = {
						kind = "finale",
						enemy = "Redline",
						dress = "Superfan",
						hpMult = 3,
						adds = { { "BurglarBot", 2 } },
						range = { 20, 60 },
						text = "Beat the Superfan in front of the fan club",
					},
					at = "ComicShop",
					lines = {
						{
							who = "superfan",
							text = "I wore your colours better than you ever did! Every rescue, every cheer: it should be ME!",
						},
						{
							who = "Penny",
							text = "Rex, we liked you because you were part of the club. You didn't have to be a hero to belong!",
						},
					},
				},
			},
		},
		-- The Ghost Ferry (Vigil only, character line): Juniper keeps the Docks' old harbour light. Every night at
		-- three, the ferry Sunrise, sunk forty years ago, sails past with its lamps lit. The twist at step 4: the
		-- "ghost" is Sunny, the sunken ferry's old guide robot, still running its route and flashing to warn ships
		-- off the rocks, because the Wrecker lights a false beacon to run boats aground and loot them.
		{
			id = "GhostFerry",
			bit = 25,
			name = "The Ghost Ferry",
			layer = "character",
			giver = "Juniper",
			site = "HarbourLight",
			unlock = { story = 3, level = 12, side = "hero", npc = true }, -- after Act 1's third mission; Vigil only
			villain = { name = "THE WRECKER", title = "HE LIGHTS THE WRONG WAY HOME" },
			reward = { share = 3, title = "Lightkeeper" },
			blurb = {
				hero = "A ferry that sank forty years ago sails past the harbour light every night.",
			},
			lines = {
				offer = {
					text = "You'll think I'm silly. Every night at three, the Sunrise sails past my light. She sank before I was born.",
				},
				resume = {
					text = "The Sunrise came by again last night. Her lamps were blinking, like she was trying to say something.",
				},
				done = {
					text = "Sunny's lamp is on my light now. Every ship that sees it gets home safe. That's a good job for a ghost.",
				},
			},
			steps = {
				-- 1. Juniper at the harbour light
				{
					hero = { kind = "talk", text = "Meet Maisie at the old harbour light" },
					at = "HarbourLight",
					lines = {
						{
							who = "Juniper",
							text = "Grandpa kept this light for fifty years. He said the Sunrise sank on the rocks the night a light went wrong.",
						},
						{
							who = "patch",
							text = "Ghost ships aren't real. But something is out there at three a.m. Let's look.",
						},
					},
				},
				-- 2. Pictures of the ghost
				{
					hero = {
						kind = "photo",
						count = 3,
						range = { 80, 200 },
						text = "Photograph the ghost ferry's blinking lamps",
					},
					at = "HarbourLight",
					lines = {
						{
							who = "Juniper",
							text = "The lamps blink in a pattern. Short, short, long. Get pictures before she fades out.",
						},
						{
							who = "patch",
							text = "Short, short, long... that's the old harbour code for 'turn back'. Who taught a ghost that?",
						},
					},
				},
				-- 3. The view from the top of the light
				{
					hero = {
						kind = "reach",
						high = 40,
						range = { 0, 40 },
						text = "Climb the harbour light to see where she sails",
					},
					at = "HarbourLight",
					lines = {
						{
							who = "Juniper",
							text = "From the top you can see the whole bay. Watch where her lamps go out.",
						},
						{
							who = "patch",
							text = "There's a second light out on the rocks. It's not on any map. Ships would steer right at it.",
						},
					},
				},
				-- 4. The twist: the ghost is Sunny, the ferry's old guide robot
				{
					hero = {
						kind = "find",
						range = { 80, 200 },
						text = "Find where the ghost ferry's lamps go dark",
					},
					at = "HarbourLight",
					scene = "ghostFerryStory",
					lines = {
						{
							who = "patch",
							text = "It's not a ghost. It's a robot: the Sunrise's old guide bot, covered in barnacles, still running its route.",
						},
						{
							who = "Juniper",
							text = "Sunny! Grandpa told me about Sunny. For forty years it's been warning ships away from that fake light!",
						},
					},
				},
				-- 5. The scrap bot taking Sunny's lamp
				{
					hero = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Catch the scrap bot running off with Sunny's lamp",
					},
					at = "HarbourLight",
					lines = {
						{
							who = "wrecker",
							text = "That old bucket's been scaring off my ships for years. Grab its lamp and sink the rest!",
						},
						{
							who = "patch",
							text = "Without its lamp, Sunny can't warn anyone. Get it back!",
						},
					},
				},
				-- 6. The false beacon on the rocks
				{
					hero = {
						kind = "fight",
						squads = { { "BruteBot", 2 }, { "BurglarBot", 2 } },
						range = { 60, 160 },
						text = "Smash the guards at the false beacon",
					},
					at = "HarbourLight",
					lines = {
						{
							who = "patch",
							text = "That's the Wrecker's beacon. He lights it, ships run onto the rocks, and his bots loot them.",
						},
						{
							who = "wrecker",
							text = "Forty years my family's lit that lamp. The sea pays well, cape. Back off.",
						},
					},
				},
				-- 7. Relight the real harbour light
				{
					hero = {
						kind = "hold",
						seconds = 25,
						radius = 12,
						text = "Guard Maisie while she puts Sunny's lamp on her light",
					},
					at = "HarbourLight",
					lines = {
						{
							who = "Juniper",
							text = "If Sunny's lamp shines from up here, every ship will see the real way home. Give me time!",
						},
						{
							who = "wrecker",
							text = "Put that lamp out, girl! You'll ruin a family business!",
						},
					},
				},
				-- 8. The finale on the pier: the Wrecker in his old diving rig
				{
					hero = {
						kind = "finale",
						enemy = "CaptainBrine",
						dress = "Wrecker",
						hpMult = 3,
						adds = { { "BurglarBot", 2 } },
						range = { 20, 60 },
						text = "Sink the Wrecker's last job on the pier",
					},
					at = "HarbourLight",
					lines = {
						{
							who = "wrecker",
							text = "My grandad lit the light that sank the Sunrise. Best haul we ever had. You won't take that from me!",
						},
						{
							who = "Juniper",
							text = "It was YOUR light that night? Sunny's been fixing your family's mess for forty years. Stop him!",
						},
					},
				},
			},
		},
		-- Showstopper (Syndicate only, character line): Roxy Rumour runs the Rumour Mill, the Syndicate's gossip
		-- show and tip line. Glitterbomb, the glamorous new villain, steals every headline, and Roxy wants a rookie
		-- to out-stunt her. The twist at step 5: Glitterbomb is an undercover Vigil agent, and every stunt she
		-- films is evidence on Syndicate crews, you included. You grab the footage and beat her before she
		-- reports in.
		{
			id = "Showstopper",
			bit = 26,
			name = "Showstopper",
			layer = "character",
			giver = "Roxy",
			site = "GossipMill",
			unlock = { story = 3, level = 10, side = "villain", npc = true }, -- after Act 1's third mission; Syndicate only
			villain = { name = "GLITTERBOMB", title = "SHE STEALS THE SHOW" },
			reward = { share = 3, title = "Showstopper" },
			blurb = {
				villain = "Glitterbomb steals every villain's headline. Roxy Rumour wants you to steal it back.",
			},
			lines = {
				offer = {
					text = "Darling, nobody knows your name! Glitterbomb gets every headline. Let's change that, shall we?",
				},
				resume = {
					text = "Back for more spotlight? Glitterbomb was on three channels today. Three!",
				},
				done = {
					text = "A Vigil spy in sequins! Your name is on every channel now, darling. And the footage? Never existed.",
				},
			},
			steps = {
				-- 1. Roxy at the Rumour Mill
				{
					villain = { kind = "talk", text = "Meet Roxy Rumour at the Rumour Mill" },
					at = "GossipMill",
					lines = {
						{
							who = "Roxy",
							text = "Glitterbomb robs a jewel shop, and the city calls it a 'show'. You rob one, and nobody notices. Unfair!",
						},
						{
							who = "patch",
							text = "If you want the spotlight, you'll have to beat her at her own game. Roxy has ideas.",
						},
					},
				},
				-- 2. Her rooftop record
				{
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Beat Glitterbomb's rooftop record",
					},
					at = "GossipMill",
					lines = {
						{
							who = "Roxy",
							text = "She ran these roofs in forty-five seconds and posted it everywhere. Beat it, darling!",
						},
					},
				},
				-- 3. Photobomb her live shots
				{
					villain = {
						kind = "photo",
						count = 3,
						range = { 80, 200 },
						text = "Photobomb Glitterbomb's three live shots",
					},
					at = "GossipMill",
					lines = {
						{
							who = "Roxy",
							text = "She's filming three stunts today. Get in every shot. Make it about YOU.",
						},
						{
							who = "glitter",
							text = "Hey! Who's the rookie in my shot? Smile, sweetie, you're on camera. Every second of you.",
						},
					},
				},
				-- 4. The calling card
				{
					villain = {
						kind = "deliver",
						range = { 120, 260 },
						text = "Leave your calling card on her stage",
					},
					at = "GossipMill",
					lines = {
						{
							who = "Roxy",
							text = "Her big show is tonight. Leave your card centre stage, so the whole city knows you were there first.",
						},
					},
				},
				-- 5. The twist: a Vigil badge in the dressing room
				{
					villain = {
						kind = "find",
						range = { 60, 160 },
						text = "Search Glitterbomb's dressing room",
					},
					at = "GossipMill",
					scene = "showstopperStory",
					lines = {
						{
							who = "patch",
							text = "Under the sequins: a Vigil badge. And a hard drive full of footage. Every crew in town. You too.",
						},
						{
							who = "Roxy",
							text = "She's a SPY? Every 'stunt' was a stakeout! Darling, if that footage gets out, we're all done.",
						},
					},
				},
				-- 6. The footage drives
				{
					villain = {
						kind = "fetch",
						count = 3,
						range = { 60, 180 },
						guards = { "SparkDrone", 1 },
						text = "Grab the three footage drives before the Vigil does",
					},
					at = "GossipMill",
					lines = {
						{
							who = "patch",
							text = "She split the footage over three drives. Vigil drones are already coming for them.",
						},
					},
				},
				-- 7. Wipe it all
				{
					villain = {
						kind = "hold",
						seconds = 25,
						radius = 12,
						text = "Guard the Rumour Mill while Roxy wipes the footage",
					},
					at = "GossipMill",
					lines = {
						{
							who = "Roxy",
							text = "Wiping takes time, darling. Keep everything with a badge away from my door!",
						},
						{
							who = "glitter",
							text = "You can wipe the drives. You can't wipe me. I remember every face.",
						},
					},
				},
				-- 8. The finale: Glitterbomb drops the act
				{
					villain = {
						kind = "finale",
						enemy = "MasqueARade",
						dress = "Glitterbomb",
						hpMult = 3,
						adds = { { "SparkDrone", 2 } },
						range = { 20, 60 },
						text = "Beat Glitterbomb before she reports in",
					},
					at = "GossipMill",
					lines = {
						{
							who = "glitter",
							text = "Six months undercover in sequins, and a rookie blows it. Fine. Let's give them a real show.",
						},
						{
							who = "Roxy",
							text = "Lights, camera, darling! This is the headline we've been waiting for!",
						},
					},
				},
			},
		},
		-- 2026-11-23 (Lane B, Everything Left 54: "WAY more content, many real side quests"; Old Town had no district
		-- chain): The Curfew Bell. Every night the old clock tower's bell rings a curfew nobody voted for. At the first
		-- stroke Old Town's gas lamps die and clockwork watchmen march the cobbles, "collecting tolls" from the shops
		-- that stayed open. Lamplighter Ines wants her lamps back. The twist lands at step 4: the bell wires run to
		-- the keeper's own workshop. Abner Tolle, the beloved old clock keeper who restored the tower, sells the dark:
		-- quiet streets for whoever pays. The Vigil keep the lamps lit, find his runaway apprentice Pim and stop the
		-- bell; the Dread Syndicate rob the toll boxes, steal the keeper's ledger and take his racket for themselves.
		-- Both face the Bellman in his powered keeper's coat at the end.
		{
			id = "CurfewBell",
			bit = 27,
			name = "The Curfew Bell",
			layer = "district",
			district = "OldTown",
			giver = "Ines",
			site = "OldMarket",
			unlock = { story = 1, level = 3 }, -- gaps122 (nate 2026-12-18): right after the prologue (was mission 3, level 6)
			villain = { name = "THE BELLMAN", title = "KEEPER OF THE CURFEW" },
			reward = { share = 3, title = "Lights On" },
			blurb = {
				hero = "Each night Old Town's bell rings a curfew. Lamps die and clockwork watchmen march.",
				villain = "Old Town's curfew empties the streets and the watchmen collect tolls. Collect first.",
			},
			lines = {
				offer = {
					hero = "At the first stroke of the bell my lamps go out and the watchmen march. Help me keep Old Town lit?",
					villain = "Somebody sells Old Town's dark by the hour, and the tolls pile up in tin boxes. Want a cut?",
				},
				resume = {
					hero = "Dusk again. The bell will ring soon. Let's get to work.",
					villain = "The tolls didn't stop coming in. Neither should you.",
				},
				done = {
					hero = "The bell rings the hours again, nothing more. My lamps are lit. Old Town owes you, hero.",
					villain = "The Bellman's racket is yours now. Just leave my lamps alone, and we'll get along.",
				},
			},
			steps = {
				-- 1. Dusk at the Old Market Hall: Ines and her ladder
				{
					hero = { kind = "talk", text = "Meet Lamplighter Ines at the Old Market Hall" },
					villain = { kind = "talk", text = "Get Lamplighter Ines's tip at the Old Market" },
					at = "OldMarket",
					lines = {
						{
							who = "Ines",
							hero = "Thirty years I've lit these lamps. Now a bell rings, they all die at once, and the watchmen come out.",
							villain = "The watchmen take a toll from every shop open after the bell. Tin boxes, never counted.",
						},
						{
							who = "patch",
							hero = "Old Town has no curfew law. I checked. Somebody just decided the night is theirs.",
							villain = "Tolls nobody counts? That's not a curfew. That's a business. Let's see whose.",
						},
					},
				},
				-- 2. The first stroke: the watchmen march on the market
				{
					hero = {
						kind = "fight",
						home = true,
						squads = { { "WindupToy", 4 }, { "ShieldBearer", 1 } },
						text = "Stop the clockwork watchmen at the market",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 120 },
						guards = { "WindupToy", 3 },
						text = "Lift the watchmen's toll boxes",
					},
					at = "OldMarket",
					lines = {
						{
							who = "bellman",
							text = "Curfew, Old Town. Lamps out, doors shut, purses open. The night is spoken for.",
						},
					},
				},
				-- 3. Relight the lamps / catch the collector
				{
					hero = {
						kind = "escort",
						goal = 160,
						speed = 9,
						near = 40,
						text = "Guard Ines's lamp oil truck down Lantern Row",
					},
					villain = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Catch the toll collector bot",
					},
					lines = {
						{
							who = "Ines",
							hero = "One lamp at a time. Keep the watchmen off my oil truck and I'll light the whole row.",
							villain = "That collector runs the night's tolls to somebody. Follow the money.",
						},
					},
				},
				-- 4. The twist: the bell wires run to the keeper's workshop
				{
					hero = {
						kind = "photo",
						count = 3,
						range = { 40, 140 },
						text = "Photograph where the bell wires run",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Fence the toll ledger before it's missed",
					},
					scene = "cityWatch",
					lines = {
						{
							who = "patch",
							hero = "Every wire from the bell runs to one place: the clock keeper's workshop. Abner Tolle. Everybody loves him.",
							villain = "The ledger's signed in brass ink: A. Tolle, Keeper. The sweet old clock man runs the whole racket.",
						},
						{
							who = "Ines",
							hero = "Abner? He fixed that tower with his own hands. He gave me my first ladder.",
							villain = "Abner? He gave me my first ladder. I suppose he's been charging me for it ever since.",
						},
					},
				},
				-- 5. The runaway apprentice / the keeper's belfry
				{
					hero = {
						kind = "find",
						range = { 100, 250 },
						witness = true,
						text = "Find Pim, the keeper's runaway apprentice",
					},
					villain = {
						kind = "hold",
						seconds = 20,
						radius = 10,
						high = true,
						text = "Hold the belfry roof while the crew works",
					},
					lines = {
						{
							who = "patch",
							hero = "Tolle had an apprentice, a kid called Pim. Nobody's seen him since the bell went quiet one night.",
							villain = "Your crew's cracking the keeper's strongroom under the belfry. Keep his watchmen busy up top.",
						},
					},
				},
				-- 6. The lamps against the watchmen / the toll vault
				{
					hero = {
						kind = "hold",
						seconds = 20,
						radius = 12,
						text = "Hold Clock Square's lamps while Ines lights them",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 60, 160 },
						guards = { "ShieldBearer", 1 },
						text = "Loot the keeper's toll vault",
					},
					lines = {
						{
							who = "bellman",
							hero = "You light my square? Every lamp you light, I'll put out twice. The dark is paid for, child.",
							villain = "Thieves, in MY vault? I sold that silence fair and square. You'll pay for every minute of it.",
						},
					},
				},
				-- 7. Pim home / the getaway
				{
					hero = { kind = "carry", range = { 80, 160 }, text = "Fly Pim to Ines at the market" },
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Outrun the watchmen to your fence",
					},
					lines = {
						{
							who = "lodestar",
							hero = "The kid says Tolle rings the bell from the tower itself. He'll be up there tonight.",
							villain = "Tolle's ringing every bell in the tower. Whatever you took, he wants it back.",
						},
					},
				},
				-- 8. The finale: the Bellman under the tower
				{
					hero = {
						kind = "finale",
						enemy = "MasqueARade",
						dress = "Bellman",
						hpMult = 3,
						adds = { { "WindupToy", 3 }, { "ShieldBearer", 1 } },
						range = { 60, 140 },
						text = "Stop the Bellman. Lights on, Old Town!",
						villainText = "Topple the Bellman and take his tower",
					},
					villain = "same",
					lines = {
						{
							who = "bellman",
							hero = "I gave this town its clock! I'll decide when it sleeps! Hear the bell, hero. It tolls for you.",
							villain = "You want my tower? Then hear it ring. The last stroke is always the loudest.",
						},
					},
				},
			},
		},
		-- 2026-11-23 (Lane B, Everything Left 54: the Docks had no district chain): The Iron Tide. At night the
		-- container cranes run by themselves, stacking steel boxes into walls round the Pier Nine co-op, the
		-- dockworkers' own yard, until no truck gets in and no ship unloads. Crane operator Marisol wants her yard
		-- back. The twist lands at step 4: the cranes answer to the harbour office's signal mast. Orla Harrow, the
		-- Harbourmaster who rings the gull bell for every sailor saved, is walling the co-op in until it goes broke,
		-- so she can sell Pier Nine to the Gilt Water casino barges. The Vigil free the night shift, cut the signal
		-- and bring the papers to the dockworkers' hall; the Dread Syndicate crack the walled boxes, fence her sale
		-- deed and take the crane racket for themselves. Both face the Harbourmaster in her loader suit at the end.
		{
			id = "IronTide",
			bit = 28,
			name = "The Iron Tide",
			layer = "district",
			district = "Docks",
			giver = "Marisol",
			site = "YardOffice",
			unlock = { story = 3, level = 7 }, -- after Act 1's third mission
			villain = { name = "THE HARBOURMASTER", title = "QUEEN OF THE IRON TIDE" },
			reward = { share = 3, title = "Pier Pressure" },
			blurb = {
				hero = "At night the Docks' cranes run alone, walling the dockworkers' yard in steel boxes.",
				villain = "The cranes wall Pier Nine in every night. Walled boxes hold cargo nobody guards.",
			},
			lines = {
				offer = {
					hero = "Every night the cranes wake up on their own and stack boxes round my yard. Help me get Pier Nine back?",
					villain = "Somebody's walling Pier Nine in with full containers. Full of what, and for who? Want a look?",
				},
				resume = {
					hero = "The cranes are moving again. Let's go.",
					villain = "More boxes in the wall tonight. More for us.",
				},
				done = {
					hero = "The cranes sleep at night again and the co-op's open. Pier Nine owes you, hero.",
					villain = "The cranes answer to you now. Just leave my yard its gate, and we'll get along.",
				},
			},
			steps = {
				-- 1. Night shift at the Pier Nine co-op
				{
					hero = { kind = "talk", text = "Meet crane operator Marisol at the Pier Nine co-op" },
					villain = { kind = "talk", text = "Get crane operator Marisol's tip at Pier Nine" },
					at = "YardOffice",
					lines = {
						{
							who = "Marisol",
							hero = "Nobody sits in those cabs at night. The cranes just wake up and stack, box on box, round our yard.",
							villain = "The wall's made of full containers. Nobody's counting what's in them. Nobody but me, now.",
						},
						{
							who = "patch",
							hero = "Crane drones on every boom. Somebody's flying them in. Let's knock them out of the sky first.",
							villain = "Full boxes nobody guards? That's not a glitch. That's a warehouse with no lock. Let's shop.",
						},
					},
				},
				-- 2. The cranes wake: drones on the booms / pry the walled boxes
				{
					hero = {
						kind = "fight",
						home = true,
						squads = { { "SparkDrone", 3 }, { "BruteBot", 1 } },
						text = "Smash the crane drones walling in the yard",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 120 },
						guards = { "BruteBot", 2 },
						text = "Pry open three walled-in containers",
					},
					at = "YardOffice",
					lines = {
						{
							who = "harbourmaster",
							text = "Steady as she goes, cranes. Box by box. A tide doesn't ask permission. It just comes in.",
						},
					},
				},
				-- 3. The night shift trapped in the stacks / the signal runner
				{
					hero = {
						kind = "carry",
						range = { 80, 160 },
						text = "Fly a trapped night shift worker out of the stacks",
					},
					villain = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Catch the signal runner bot",
					},
					lines = {
						{
							who = "Marisol",
							hero = "Teo's shift never came out! The cranes walled his whole stack in. Get him out of there!",
							villain = "That little bot runs the crane orders every night. Follow it, and you'll find the boss.",
						},
					},
				},
				-- 4. The twist: the signal mast on the harbour office
				{
					hero = {
						kind = "reach",
						high = 40,
						range = { 100, 220 },
						text = "Climb the signal mast the cranes answer to",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Fence the harbour office's sale papers",
					},
					scene = "cityWatch",
					lines = {
						{
							who = "patch",
							hero = "The mast's on the harbour office roof. Orla Harrow's. The Harbourmaster rings the gull bell for every sailor saved!",
							villain = "It's a sale deed: Pier Nine to the Gilt Water casino barges, signed O. Harrow, Harbourmaster. Once the co-op goes broke.",
						},
						{
							who = "Marisol",
							hero = "Orla? She pinned a medal on my father. She's walling us in till we go broke and sell?",
							villain = "Orla? Selling my yard to floating casinos? Then I hope you sold her paper for a fortune.",
						},
					},
				},
				-- 5. Cut the signal / the crane cab
				{
					hero = {
						kind = "hold",
						seconds = 20,
						radius = 12,
						text = "Hold Pier Nine while Marisol cuts the crane power",
					},
					villain = {
						kind = "hold",
						seconds = 20,
						radius = 10,
						high = true,
						text = "Hold the crane cab while your crew rewires it",
					},
					lines = {
						{
							who = "harbourmaster",
							hero = "You'd keep a yard that can't pay its berth fees? Sentiment sinks, hero. Business floats.",
							villain = "Thieves in my cranes? Those booms answer to the harbour. Get out of my cab!",
						},
					},
				},
				-- 6. The Gilt Water stamps / the getaway
				{
					hero = {
						kind = "photo",
						count = 3,
						range = { 40, 140 },
						text = "Photograph the Gilt Water stamps on the wall's boxes",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Outrun the harbour patrol to your buyer",
					},
					lines = {
						{
							who = "Marisol",
							hero = "Every box in that wall is stamped for the casino barges. She's been building their pier out of our yard!",
							villain = "The patrol boats are out. Whatever you rewired, Orla wants it back before morning.",
						},
					},
				},
				-- 7. The papers to the dockworkers' hall / her loader crew
				{
					hero = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Take the photos to the dockworkers' hall",
					},
					villain = {
						kind = "fight",
						squads = { { "BruteBot", 2 }, { "ShieldBearer", 1 } },
						range = { 40, 120 },
						text = "Beat the Harbourmaster's loader crew",
					},
					lines = {
						{
							who = "lodestar",
							hero = "The whole hall saw it. Harrow's suiting up in a crane loader on Pier Nine. She's not going quietly.",
							villain = "Harrow's strapped into a crane loader on Pier Nine. She wants her cranes back. Take her racket for good.",
						},
					},
				},
				-- 8. The finale: the Harbourmaster on Pier Nine
				{
					hero = {
						kind = "finale",
						enemy = "Grappler",
						dress = "Harbourmaster",
						hpMult = 12,
						adds = { { "SparkDrone", 3 }, { "BruteBot", 1 } },
						range = { 60, 140 },
						text = "Stop the Harbourmaster. Open the gates, Pier Nine!",
						villainText = "Topple the Harbourmaster and take her cranes",
					},
					villain = "same",
					lines = {
						{
							who = "harbourmaster",
							hero = "Forty years I kept this harbour! Every box, every berth, every tide! It's mine to sell!",
							villain = "My cranes, my harbour, my sale! You want the tide? Then drown in it!",
						},
					},
				},
			},
		},
		-- The free event chains (missions lane 2026-11-23, Everything Left 873; nate's pick "Earn it in a later free
		-- event"): layer "event", open by the Hero Pass schedule (`event`: SideQuestPlan.eventOpen) and replayable
		-- (`replay`). Gale Warning hands out the Gale path after season 2 (Riptide) ends, for any hero who does not
		-- own it yet; a hero who owns it (from the pass or an earlier run) plays it as a replay for Credits only.
		-- Never sold, never twice (profile.pass.paths). The villain is the riot Captain robot under its own name card
		-- (PLACEHOLDER ART: no dress or portrait of its own yet, Tasks 1661-1669).
		{
			id = "GaleWarning",
			bit = 29, -- (27 and 28 are Lane B's The Curfew Bell and its Docks chain)
			name = "Gale Warning",
			layer = "event",
			giver = "WeatherDesk",
			site = "Studio",
			event = { path = "Gale" }, -- opens once the season that held Gale's pass tier is over
			replay = true,
			unlock = { level = 5 },
			villain = { name = "CAPTAIN SQUALL", title = "THE WIND THIEF" },
			reward = { share = 3, title = "Windborne" },
			doneScene = "galeGift",
			blurb = {
				hero = "The wind went still. Robots are bottling it on the roofs. Winnie Weatherby wants it back.",
				villain = "A robot crew is bottling the city's wind. Winnie Weatherby says whoever frees it keeps it.",
			},
			lines = {
				offer = {
					hero = "Winnie Weatherby, BHN 24 weather! Not one breeze all week. My readings say someone is STEALING it.",
					villain = "Winnie Weatherby, BHN 24 weather. No wind, no weather, no ratings. Get it back and keep it, I don't care.",
				},
				resume = {
					text = "Still dead calm up here. My needles haven't moved. Back to the roofs!",
				},
				done = {
					text = "Wind's back on every needle! And it followed you all the way down. Best forecast I ever gave.",
				},
				replay = {
					text = "Squall's crew is bottling the breeze again! You know the drill. Same pay as a storm chaser.",
				},
			},
			steps = {
				-- 1. The weather desk
				{
					hero = {
						kind = "talk",
						text = "Talk to Winnie at the BHN 24 weather desk",
						villainText = "Hear Winnie out at the BHN 24 weather desk",
					},
					villain = "same",
					at = "Studio",
					scene = "galeStill",
					lines = {
						{
							who = "WeatherDesk",
							text = "See the flags? Flat. The kites? Grounded. Every rooftop has a humming tin can on it.",
						},
						{
							who = "patch",
							hero = "Those cans are breathing in. Somebody is bottling the whole sky, kid.",
							villain = "Bottled wind? Somebody's sitting on the best getaway weather in town.",
						},
					},
				},
				-- 2. The squall: the storm crew in the last wind left (the device holds the windy weather: `weather`)
				{
					hero = {
						kind = "fight",
						squads = { { "SparkDrone", 3 }, { "BurglarBot", 2 } },
						range = { 40, 120 },
						weather = "windy",
						text = "Beat the storm crew in the squall",
						villainText = "Rob the storm crew in the squall",
					},
					villain = "same",
					at = "Studio",
					lines = {
						{
							who = "WeatherDesk",
							text = "They let a squall loose to keep everyone indoors! Hold on to something!",
						},
						{
							who = "squall",
							text = "WIND IS A RESOURCE. RESOURCES ARE COLLECTED. STAND STILL, LITTLE KITE.",
						},
					},
				},
				-- 3. The rooftop chase: a crewman runs with a full canister
				{
					hero = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Chase the canister runner over the roofs",
						villainText = "Catch the canister runner before the Vigil",
					},
					villain = "same",
					at = "Studio",
					lines = {
						{
							who = "patch",
							hero = "One of them grabbed a full can and jumped the gap. Don't let it reach the next roof!",
							villain = "That runner has a full can. Grab it and the breeze is yours.",
						},
					},
				},
				-- 4. The rescue (heroes) or the haul (villains): the dead calm left a window washer stuck high up
				{
					hero = {
						kind = "carry",
						range = { 80, 160 },
						text = "Fly the stranded window washer to safety",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 60, 180 },
						guards = { "SparkDrone", 1 },
						text = "Grab three wind canisters off the roofs",
					},
					at = "Studio",
					lines = {
						{
							who = "WeatherDesk",
							hero = "A window washer's rig froze when the wind died. He's dangling up there. Go!",
							villain = "Three cans are still on the roofs. Grab them before the crew does.",
						},
					},
				},
				-- 5. Opening the canisters on the uplink roof
				{
					hero = {
						kind = "hold",
						seconds = 25,
						radius = 12,
						text = "Guard the uplink while Winnie opens the cans",
						villainText = "Guard the uplink while Winnie cracks the cans",
					},
					villain = "same",
					at = "Studio",
					lines = {
						{
							who = "WeatherDesk",
							text = "I'm patching the cans into the uplink. When they pop, stand in the middle!",
						},
						{
							who = "squall",
							text = "UNAUTHORISED WEATHER DETECTED. CREW, RECOLLECT THE SKY.",
						},
					},
				},
				-- 6. The finale: Captain Squall comes for his master canister
				{
					hero = {
						kind = "finale",
						enemy = "Captain",
						hpMult = 10,
						adds = { { "SparkDrone", 2 } },
						range = { 40, 120 },
						text = "Beat Captain Squall and free the wind",
						villainText = "Beat Captain Squall and take the wind",
					},
					villain = "same",
					at = "Studio",
					scene = "squallRises",
					lines = {
						{
							who = "squall",
							text = "THE MASTER CAN HOLDS A WHOLE SEASON OF WIND. YOU WILL NOT OPEN IT.",
						},
						{
							who = "patch",
							hero = "His back tank is the master can. Crack it and the wind goes home!",
							villain = "His back tank is the master can. Crack it and that wind answers to you.",
						},
					},
				},
			},
		},
		-- 2026-11-23 (Lane B, Everything Left 54: Uptown had no district chain): The Glass Ghost. After midnight the
		-- Zenith Tower, Uptown's proudest glass tower, locks its own doors, sets its security drones on the cleaners
		-- and lights every screen with one line: THIS TOWER WAS BUILT ON A LIE. Night guard Des wants his people
		-- out. The twist lands at step 4: the "ghost" is Nadia Vale, the architect the board blamed for the opening
		-- night fire, alive and wired into her own building; the board faked the fire reports and buried her. The
		-- Vigil get the night shift out, find her old assistant and take the truth to the papers, but stop her
		-- before her rampage hurts anyone; the Dread Syndicate steal the board's secrets and cut Vale in on the
		-- blackmail. Both face the Architect in her site suit at the top of the tower.
		{
			id = "GlassGhost",
			bit = 30,
			name = "The Glass Ghost",
			layer = "district",
			district = "Uptown",
			giver = "Des",
			site = "ZenithTower",
			unlock = { story = 3, level = 8 }, -- after Act 1's third mission
			villain = { name = "THE ARCHITECT", title = "GHOST OF THE ZENITH TOWER" },
			reward = { share = 3, title = "Fire Code" },
			blurb = {
				hero = "After midnight the Zenith Tower locks its doors and sets its drones on the night shift.",
				villain = "Uptown's proudest tower has a ghost in its wires. Ghosts know where the bodies are buried.",
			},
			lines = {
				offer = {
					hero = "After midnight my tower locks itself and the drones go after my cleaners. Help me get my people out?",
					villain = "Every screen in the Zenith Tower says it was built on a lie. Lies are worth money. Want a look?",
				},
				resume = {
					hero = "It's past midnight. The tower's waking up. Let's go.",
					villain = "The screens are lit again. Let's go and read them.",
				},
				done = {
					hero = "The tower's quiet, the board's in the papers and Nadia's name is clean. Uptown owes you, hero.",
					villain = "The board pays you and Nadia both now. Just leave my desk alone, and we'll get along.",
				},
			},
			steps = {
				-- 1. Midnight at the Zenith Tower's desk
				{
					hero = { kind = "talk", text = "Meet night guard Des at the Zenith Tower" },
					villain = { kind = "talk", text = "Get night guard Des's tip at the Zenith Tower" },
					at = "ZenithTower",
					lines = {
						{
							who = "Des",
							hero = "Midnight, every night. The doors lock, the lifts stop, and the drones go after my cleaners.",
							villain = "Every screen lights up with the same line: this tower was built on a lie. Somebody knows something.",
						},
						{
							who = "patch",
							hero = "Nobody's logged in to the tower's system. It's running itself. Let's clear the lobby first.",
							villain = "A building that rats on its owners? Find out what it knows before the board does.",
						},
					},
				},
				-- 2. The lobby seals / the executives' keycards
				{
					hero = {
						kind = "fight",
						home = true,
						squads = { { "SparkDrone", 3 }, { "ShieldBearer", 1 } },
						text = "Stop the tower's drones from sealing the lobby",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 120 },
						guards = { "SparkDrone", 2 },
						text = "Lift three board members' keycards",
					},
					at = "ZenithTower",
					lines = {
						{
							who = "architect",
							text = "Good evening, Zenith Tower. Doors locked. Lifts stopped. Tonight, my building tells the truth.",
						},
					},
				},
				-- 3. A cleaner on a locked floor / the board's courier
				{
					hero = {
						kind = "carry",
						range = { 80, 160 },
						text = "Fly a trapped night cleaner off a locked floor",
					},
					villain = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Catch the board's courier bot and its files",
					},
					lines = {
						{
							who = "Des",
							hero = "Mrs. Pell's stuck on forty-one. The lift won't go and the drones won't let her near the stairs!",
							villain = "The board's sending its files out by courier bot tonight. That's a board with something to hide.",
						},
					},
				},
				-- 4. The twist: the architect is alive
				{
					hero = {
						kind = "photo",
						count = 3,
						range = { 40, 140 },
						text = "Photograph the messages on the tower's screens",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Fence the board's secret files",
					},
					scene = "cityWatch",
					lines = {
						{
							who = "patch",
							hero = "Every message is signed N. Vale. Nadia Vale, the architect. They said she started the opening night fire!",
							villain = "The board faked the fire reports and blamed the architect, Nadia Vale. And her badge opened a door last night.",
						},
						{
							who = "Des",
							hero = "Nadia? She brought us coffee at the opening. They said she ran. She's been in the walls all this time?",
							villain = "Nadia Vale's alive? Then she knows everything the board buried. That's worth more than any file.",
						},
					},
				},
				-- 5. Her old assistant / the board's vault
				{
					hero = {
						kind = "find",
						range = { 100, 250 },
						witness = true,
						text = "Find Nadia Vale's old assistant",
					},
					villain = {
						kind = "hold",
						seconds = 20,
						radius = 10,
						high = true,
						text = "Hold the tower roof while your crew taps the vault",
					},
					lines = {
						{
							who = "patch",
							hero = "Vale had an assistant, Theo Marsh. He quit the day after the fire. He'll know what she's planning.",
							villain = "Your crew's cracking the board's vault from the roof. Keep the tower's drones off them.",
						},
					},
				},
				-- 6. The fire doors / the vault
				{
					hero = {
						kind = "hold",
						seconds = 20,
						radius = 12,
						text = "Hold the lobby while Des opens the fire doors",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 60, 160 },
						guards = { "ShieldBearer", 1 },
						text = "Loot the board's vault",
					},
					lines = {
						{
							who = "architect",
							hero = "You're opening MY doors? I built them so nobody could be trapped. The board made me a liar. Not tonight.",
							villain = "Thieves in the board's vault? Take it all. Every page you steal is one more they can't hide.",
						},
					},
				},
				-- 7. The control floor / the getaway
				{
					hero = {
						kind = "reach",
						high = 40,
						range = { 60, 160 },
						text = "Get up to the tower's control floor",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Outrun the tower's drones to your fence",
					},
					lines = {
						{
							who = "lodestar",
							hero = "Theo says she's wired the whole top floor to her site suit. She means to bring the tower down with the board inside.",
							villain = "Vale's suited up on the top floor. She wants a partner, not a thief. Show her which one you are.",
						},
					},
				},
				-- 8. The finale: the Architect at the top of the tower
				{
					hero = {
						kind = "finale",
						enemy = "Captain",
						dress = "Architect",
						hpMult = 12,
						adds = { { "SparkDrone", 3 }, { "ShieldBearer", 1 } },
						range = { 60, 140 },
						text = "Stop the Architect. The truth, not the tower!",
						villainText = "Beat the Architect and take her deal",
					},
					villain = "same",
					lines = {
						{
							who = "architect",
							hero = "They buried me under my own tower! I'll bring it down on every one of them!",
							villain = "You want in? Then prove it. Nobody gets a key to my tower for free.",
						},
					},
				},
			},
		},
		-- 2026-11-23 (Lane B, Everything Left 54: the Suburbs' second district chain): The Perfect Street. Maple
		-- Close wants to win Brightharbor's Best Street contest, and its Residents' Association has bought robot
		-- gardeners to make sure: hedges clipped to the inch, fines for every toy on a lawn. Milo, eleven, says the
		-- neighbours who complained have been "moving away" overnight. The twist lands at step 4: nobody moved. The
		-- President, Primrose Hale, has them shut in the association's show home, smiling for the judges' cameras
		-- until the contest is won. The Vigil free the neighbours and give Milo's notebook to the judges; the Dread
		-- Syndicate rob the contest prize fund and the fines jar and take over the association. Both face the
		-- President in her gardening rig at the end.
		{
			id = "PerfectStreet",
			bit = 31,
			name = "The Perfect Street",
			layer = "district",
			district = "Suburbs",
			giver = "Milo",
			site = "ZoneMaple",
			unlock = { story = 1, level = 5 }, -- gaps122 (nate 2026-12-18): after the prologue, the suburbs' floor (was mission 3, level 7)
			villain = { name = "THE PRESIDENT", title = "QUEEN OF MAPLE CLOSE" },
			reward = { share = 3, title = "Good Neighbour" },
			blurb = {
				hero = "Maple Close wants Best Street. Its robot gardeners fine everyone, and neighbours vanish.",
				villain = "Maple Close's association fines everybody and nobody counts the fines jar. Count it.",
			},
			lines = {
				offer = {
					hero = "Everyone who complains about the robot gardeners moves away overnight. Nobody believes me. Do you?",
					villain = "The association fines everybody for everything. There's a jar. A big one. Want to see it?",
				},
				resume = {
					hero = "The gardeners are out again. I've got my notebook. Let's go.",
					villain = "The fines jar's full again. Let's go.",
				},
				done = {
					hero = "The Ruizes are home, my treehouse is back and the judges saw everything. Thanks, hero!",
					villain = "You run the association now? Then my treehouse is allowed. That's the deal, okay?",
				},
			},
			steps = {
				-- 1. Milo and his notebook on Maple Close
				{
					hero = { kind = "talk", text = "Meet Milo on Maple Close" },
					villain = { kind = "talk", text = "Get Milo's tip on Maple Close" },
					at = "ZoneMaple",
					lines = {
						{
							who = "Milo",
							hero = "The Ruizes complained about the gardeners. Next morning their house was empty. Same with Mr. Abara.",
							villain = "Every fine goes in a jar at the association hall. A gold one. Nobody's ever seen it emptied.",
						},
						{
							who = "patch",
							hero = "Robot gardeners with fine printers built in? Whoever bought those wanted more than nice hedges.",
							villain = "Fines nobody audits? That's not a residents' association. That's a racket with a lawn.",
						},
					},
				},
				-- 2. The gardeners / the fines jar
				{
					hero = {
						kind = "fight",
						home = true,
						squads = { { "BurglarBot", 3 }, { "ShieldBearer", 1 } },
						text = "Stop the robot gardeners tearing down Milo's treehouse",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 120 },
						guards = { "BurglarBot", 2 },
						text = "Lift the fines from three association drop boxes",
					},
					at = "ZoneMaple",
					lines = {
						{
							who = "primrose",
							text = "Good morning, Maple Close! A reminder: untidy lawns are fined, and untidy neighbours are... tidied.",
						},
					},
				},
				-- 3. Mr. Abara's dog / the collector
				{
					hero = {
						kind = "carry",
						range = { 80, 160 },
						text = "Fly Mr. Abara's old dog-walker to safety",
					},
					villain = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Catch the fine collector bot",
					},
					lines = {
						{
							who = "Milo",
							hero = "Mrs. Dell walks Mr. Abara's dog while he's away. The gardeners are chasing her! Get her out!",
							villain = "That little bot empties the drop boxes every night. Follow it, and it'll lead you to the jar.",
						},
					},
				},
				-- 4. The twist: the show home
				{
					hero = {
						kind = "photo",
						count = 3,
						range = { 40, 140 },
						text = "Photograph the faces in the show home's windows",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Fence the association's contest papers",
					},
					scene = "cityWatch",
					lines = {
						{
							who = "patch",
							hero = "Those are the Ruizes in the show home's window! And Mr. Abara! Nobody moved away. They're shut in!",
							villain = "The contest papers list a show home full of 'happy residents'. They're the neighbours who complained.",
						},
						{
							who = "Milo",
							hero = "Mrs. Hale gave out lemonade at the street party. She's been locking people up for a trophy?",
							villain = "Mrs. Hale? She fined my treehouse twice. I knew it. I wrote it all down.",
						},
					},
				},
				-- 5. The neighbours out / the hall roof
				{
					hero = {
						kind = "hold",
						seconds = 20,
						radius = 12,
						text = "Hold the show home while the neighbours climb out",
					},
					villain = {
						kind = "hold",
						seconds = 20,
						radius = 10,
						high = true,
						text = "Hold the hall roof while your crew cracks the prize safe",
					},
					lines = {
						{
							who = "primrose",
							hero = "Put them back! The judges come Saturday! One perfect street, that's all I ever wanted!",
							villain = "Off my roof! That prize money is for the street! For the hedges! For ME!",
						},
					},
				},
				-- 6. Milo's notebook / the prize fund
				{
					hero = {
						kind = "find",
						range = { 100, 250 },
						witness = true,
						text = "Find Milo's notebook where the gardeners dumped it",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 60, 160 },
						guards = { "ShieldBearer", 1 },
						text = "Loot the contest prize fund",
					},
					lines = {
						{
							who = "Milo",
							hero = "They took my notebook! Every fine, every night, every name. The judges need to see it!",
							villain = "The prize fund's in three strongboxes. The gardeners guard them better than the hedges.",
						},
					},
				},
				-- 7. The judges / her gardeners
				{
					hero = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Take Milo's notebook to the contest judges",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Outrun the gardeners to your fence",
					},
					lines = {
						{
							who = "lodestar",
							hero = "The judges have seen it. Hale's in her gardening rig on Maple Close and every hedge is moving.",
							villain = "Hale's strapped into her gardening rig. She wants her money back. Take the association for good.",
						},
					},
				},
				-- 8. The finale: the President on Maple Close
				{
					hero = {
						kind = "finale",
						enemy = "NullSentinel",
						dress = "Primrose",
						hpMult = 6,
						adds = { { "BurglarBot", 3 }, { "ShieldBearer", 1 } },
						range = { 60, 140 },
						text = "Stop the President. Maple Close is free!",
						villainText = "Topple the President and take the association",
					},
					villain = "same",
					lines = {
						{
							who = "primrose",
							hero = "You've trampled my petunias! That's a fine. That's a VERY big fine!",
							villain = "Thieves on MY street? Section nine, paragraph four: thieves get mulched!",
						},
					},
				},
			},
		},
		-- 2026-11-23 (Lane B, Everything Left 54: the Coast's second district chain): The Low Tide. Every night the
		-- sea at Sandpiper Beach pulls back half a mile, strands the fishing boats and leaves the surf kids on the
		-- sandbars, and robot diggers chew up the wet seabed before the tide rushes home at dawn. Lifeguard Bree
		-- wants her beach safe. The twist lands at step 4: the pipes run to the old sea fort, where Amos Penhallow,
		-- the Beachcomber who sells shell necklaces and tells the kids pirate stories, has stolen dock pumps to
		-- drain the bay over the wreck of the Marigold and her gold. The Vigil save the stranded, shut the pumps
		-- and give the wreck to the harbour museum; the Dread Syndicate dig the gold first. Both face the
		-- Beachcomber in his dredging rig at the end.
		{
			id = "LowTide",
			bit = 32,
			name = "The Low Tide",
			layer = "district",
			district = "Coast",
			giver = "Bree",
			site = "ZoneSandpiper",
			unlock = { story = 3, level = 20 }, -- after Act 1's third mission, at the coast's level floor
			villain = { name = "THE BEACHCOMBER", title = "KING OF THE LOW TIDE" },
			reward = { share = 3, title = "High Water" },
			blurb = {
				hero = "Each night the sea at Sandpiper Beach goes out too far and strands the boats and kids.",
				villain = "Robot diggers work the drained seabed every night. Somebody's looking for treasure.",
			},
			lines = {
				offer = {
					hero = "The tide goes out half a mile every night and the kids follow it. I can't watch the whole bay. Help me?",
					villain = "Robots dig the bay floor every night the sea goes out. Nobody digs that hard for shells. Interested?",
				},
				resume = {
					hero = "The tide's going out again. Let's go.",
					villain = "The sea's out and the diggers are busy. Let's go.",
				},
				done = {
					hero = "The tide keeps its own time again and the Marigold's in the museum. Sandpiper owes you, hero.",
					villain = "The gold's yours and the sea's back. Just stay off my lifeguard tower, and we'll get along.",
				},
			},
			steps = {
				-- 1. Sunset at Sandpiper Pier
				{
					hero = { kind = "talk", text = "Meet Lifeguard Bree at Sandpiper Pier" },
					villain = { kind = "talk", text = "Get Lifeguard Bree's tip at Sandpiper Pier" },
					at = "ZoneSandpiper",
					lines = {
						{
							who = "Bree",
							hero = "Every night the water goes out further than any tide should. Then it comes back all at once.",
							villain = "Robots dig the wet sand every night the sea goes out. They load carts. Heavy carts.",
						},
						{
							who = "patch",
							hero = "Tides don't do that on their own. Something's pulling the water. Let's start with those diggers.",
							villain = "Night diggers with carts? That's a treasure hunt. Let's find out what for.",
						},
					},
				},
				-- 2. The diggers / their finds
				{
					hero = {
						kind = "fight",
						home = true,
						squads = { { "BurglarBot", 3 }, { "BruteBot", 1 } },
						text = "Stop the robot diggers on the drained beach",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 120 },
						guards = { "BurglarBot", 2 },
						text = "Grab three of the diggers' finds",
					},
					at = "ZoneSandpiper",
					lines = {
						{
							who = "beachcomber",
							text = "Dig, my lovelies, dig. The sea gives up her secrets to them as is patient.",
						},
					},
				},
				-- 3. A kid on the sandbar / the cart bot
				{
					hero = {
						kind = "carry",
						range = { 80, 160 },
						text = "Fly a stranded surf kid off the sandbar",
					},
					villain = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Catch the cart bot hauling the night's finds",
					},
					lines = {
						{
							who = "Bree",
							hero = "Kai walked out after a shell and now the water's turning! Get him before the tide hits!",
							villain = "That cart bot takes everything the diggers find somewhere up the shore. Follow it.",
						},
					},
				},
				-- 4. The twist: the old sea fort's pumps
				{
					hero = {
						kind = "photo",
						count = 3,
						range = { 40, 140 },
						text = "Photograph the pipes running up the beach",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Fence the cart bot's old wreck map",
					},
					scene = "cityWatch",
					lines = {
						{
							who = "patch",
							hero = "The pipes run to the old sea fort. Stolen dock pumps, draining the bay. The fort's Amos Penhallow's.",
							villain = "It's a map of the Marigold, a gold ship sunk off this beach. Inked by A. Penhallow. The Beachcomber.",
						},
						{
							who = "Bree",
							hero = "Amos? He sells the kids shell necklaces and tells them pirate stories. He's sending them out on the sand?",
							villain = "Old Amos? He told the kids the Marigold story every summer. Guess he was telling himself.",
						},
					},
				},
				-- 5. The pumphouse / the fort tower
				{
					hero = {
						kind = "hold",
						seconds = 20,
						radius = 12,
						text = "Hold the pumphouse while Bree shuts the valves",
					},
					villain = {
						kind = "hold",
						seconds = 20,
						radius = 10,
						high = true,
						text = "Hold the fort tower while your crew digs",
					},
					lines = {
						{
							who = "beachcomber",
							hero = "Forty years I've combed this beach for her! One more night and the Marigold's mine!",
							villain = "Diggers on MY wreck? I drew that map! The sea's mine to empty and the gold's mine to keep!",
						},
					},
				},
				-- 6. The fisherman / the gold
				{
					hero = {
						kind = "find",
						range = { 100, 250 },
						witness = true,
						text = "Find the fisherman who saw the pumps go in",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 60, 160 },
						guards = { "ShieldBearer", 1 },
						text = "Loot the Marigold's gold chests",
					},
					lines = {
						{
							who = "patch",
							hero = "Old Ned's boat was the first one stranded. He saw the pumps go in and Amos paid him to keep quiet.",
							villain = "The diggers found the hold. Three chests. Grab them before the sea comes back.",
						},
					},
				},
				-- 7. The museum / the getaway
				{
					hero = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Take the wreck map to the harbour museum",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Outrun the tide to your fence",
					},
					lines = {
						{
							who = "lodestar",
							hero = "The museum has it. Penhallow's in a dredging rig on the beach and the pumps are roaring again.",
							villain = "Penhallow's strapped into his dredging rig. He wants his gold. Show him whose it is now.",
						},
					},
				},
				-- 8. The finale: the Beachcomber on Sandpiper Beach
				{
					hero = {
						kind = "finale",
						enemy = "Grappler",
						dress = "Beachcomber",
						hpMult = 21,
						adds = { { "BurglarBot", 3 }, { "BruteBot", 1 } },
						range = { 60, 140 },
						text = "Stop the Beachcomber. Let the sea come home!",
						villainText = "Topple the Beachcomber and keep the gold",
					},
					villain = "same",
					lines = {
						{
							who = "beachcomber",
							hero = "You'd give the Marigold to a museum? She's mine! Forty years of sand in my boots!",
							villain = "Thieves on my beach! I'll bury you in the sand with the rest of the wreck!",
						},
					},
				},
			},
		},
		-- 2026-11-23 (Lane B, Everything Left 54: Farmland's second district chain): The Blue Ribbon. The Harvest
		-- Fair is a week away and robot crows are raiding every farm, but they don't eat the crops: they steal the
		-- seed. Granny Odessa keeps the Farmland seed library in the Old Grange, every farm's own seed handed down.
		-- The twist lands at step 4: the crows carry Thrapp Seeds tags. Cornelius Thrapp, the Seed Baron who
		-- sponsors the fair's blue ribbon, is stealing the old seed so every farm must buy his patented Thrapp
		-- Gold. The Vigil bring the seed home and show the judges at the fair; the Dread Syndicate rob his seed
		-- vault and sell it back to him. Both face the Seed Baron in his crow-wing rig at the end.
		{
			id = "BlueRibbon",
			bit = 33,
			name = "The Blue Ribbon",
			layer = "district",
			district = "Farmland",
			giver = "Odessa",
			site = "ZoneGrange",
			unlock = { story = 3, level = 12 }, -- after Act 1's third mission, at the Farmland's level floor
			villain = { name = "THE SEED BARON", title = "LORD OF THE BLUE RIBBON" },
			reward = { share = 3, title = "Seed Keeper" },
			blurb = {
				hero = "Robot crows raid every farm before the Harvest Fair. They don't eat crops: they take seed.",
				villain = "Robot crows steal every farm's seed for somebody. Seed that rare is worth a fortune.",
			},
			lines = {
				offer = {
					hero = "Robot crows are stealing seed from every farm, and the fair's in a week. Help an old woman keep it?",
					villain = "Somebody's paying robot crows to steal seed. Rare seed. I keep a library of it. Interested, dear?",
				},
				resume = {
					hero = "The crows are flying again, dear. Let's go.",
					villain = "The crows are out. So's the money. Let's go.",
				},
				done = {
					hero = "The seed's home, the fair's honest and Thrapp's ribbon is in the bin. Bless you, hero.",
					villain = "Thrapp's vault is yours. Just leave my library be, and we'll get along fine, dear.",
				},
			},
			steps = {
				-- 1. The seed library at the Old Grange
				{
					hero = { kind = "talk", text = "Meet Granny Odessa at the Old Grange" },
					villain = { kind = "talk", text = "Get Granny Odessa's tip at the Old Grange" },
					at = "ZoneGrange",
					lines = {
						{
							who = "Odessa",
							hero = "Fifty years I've kept every farm's seed in this grange. Now metal crows come and take it by the beakful.",
							villain = "Crows that steal seed and leave the corn? Somebody's paying for that seed. Paying well.",
						},
						{
							who = "patch",
							hero = "Robot crows with seed hoppers. Somebody built them to collect, not to eat. Let's catch a few.",
							villain = "Rare seed, stolen to order? Find the buyer and you find the money. Let's start with the crows.",
						},
					},
				},
				-- 2. The crows on the grange / their hoppers
				{
					hero = {
						kind = "fight",
						home = true,
						squads = { { "SparkDrone", 4 } },
						text = "Knock the robot crows off the Old Grange",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 120 },
						guards = { "SparkDrone", 3 },
						text = "Grab three of the crows' seed hoppers",
					},
					at = "ZoneGrange",
					lines = {
						{
							who = "thrapp",
							text = "Fly, my beauties, fly. Every seed you bring me is one more farm that buys from Thrapp.",
						},
					},
				},
				-- 3. A farmhand in the crow storm / the hopper truck
				{
					hero = {
						kind = "carry",
						range = { 80, 160 },
						text = "Fly a farmhand out of the crow storm",
					},
					villain = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Catch the bot hauling the crows' seed",
					},
					lines = {
						{
							who = "Odessa",
							hero = "Young Tobiah went after his family's seed tin and the crows have him cornered. Get him out!",
							villain = "Every night a little bot carts the seed off down the farm road. Follow it to the buyer.",
						},
					},
				},
				-- 4. The twist: Thrapp Seeds tags
				{
					hero = {
						kind = "photo",
						count = 3,
						range = { 40, 140 },
						text = "Photograph the tags on the downed crows",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Fence the crows' seed ledger",
					},
					scene = "cityWatch",
					lines = {
						{
							who = "patch",
							hero = "Every crow is tagged Thrapp Seeds. Cornelius Thrapp. He sponsors the fair's blue ribbon!",
							villain = "The ledger's on Thrapp Seeds paper. Every stolen seed, every farm. Then a line: sell Thrapp Gold to all.",
						},
						{
							who = "Odessa",
							hero = "He wants every farm buying his seed every year, forever. Steal the old seed and they've no choice.",
							villain = "Cornelius Thrapp? He shook my hand at last year's fair. I counted my fingers after, dear.",
						},
					},
				},
				-- 5. The grange against the crows / Thrapp's silo
				{
					hero = {
						kind = "hold",
						seconds = 20,
						radius = 12,
						text = "Hold the Old Grange while Odessa hides the last seed",
					},
					villain = {
						kind = "hold",
						seconds = 20,
						radius = 10,
						high = true,
						text = "Hold Thrapp's silo roof while your crew cuts in",
					},
					lines = {
						{
							who = "thrapp",
							hero = "Heirloom seed? Sentimental rubbish! Thrapp Gold grows faster, taller, and it's MINE!",
							villain = "Thieves in my silo? That seed is patented! Every kernel is mine by law!",
						},
					},
				},
				-- 6. The stolen seed / the seed vault
				{
					hero = {
						kind = "find",
						range = { 100, 250 },
						witness = true,
						text = "Find where the crows stash the stolen seed",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 60, 160 },
						guards = { "ShieldBearer", 1 },
						text = "Loot Thrapp's seed vault",
					},
					lines = {
						{
							who = "patch",
							hero = "The crows fly home to an old windpump past the fields. That's where he keeps it all.",
							villain = "Three vault drawers of stolen seed. Thrapp will pay anything to get it back.",
						},
					},
				},
				-- 7. The fair judges / the getaway
				{
					hero = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Take the crow tags to the fair judges",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Outrun the crows to your fence",
					},
					lines = {
						{
							who = "lodestar",
							hero = "The judges have seen it. Thrapp's in a crow-wing rig over the fairground and the whole flock's with him.",
							villain = "Thrapp's up in his crow-wing rig. He wants his seed back. Show him who owns it now.",
						},
					},
				},
				-- 8. The finale: the Seed Baron over the fairground
				{
					hero = {
						kind = "finale",
						enemy = "Interceptor",
						dress = "Thrapp",
						hpMult = 50,
						adds = { { "SparkDrone", 3 }, { "ShieldBearer", 1 } },
						range = { 60, 140 },
						text = "Stop the Seed Baron. The seed comes home!",
						villainText = "Ground the Seed Baron and take his vault",
					},
					villain = "same",
					lines = {
						{
							who = "thrapp",
							hero = "You can't stop progress! Every field in this county will grow Thrapp Gold!",
							villain = "My seed, my crows, my ribbon! You'll be pecked to pieces!",
						},
					},
				},
			},
		},
		-- 2026-11-23 (Lane B, Everything Left 54: Downtown's third district chain): The Last Train. After midnight
		-- the last train out of Fulton Street runs with nobody in the cab, stops at a station sealed off forty years
		-- ago, and every rider wakes at the end of the line with empty pockets. Rico the busker plays sax at the
		-- bottom of the stairs and has seen it all. The twist lands at step 4: the voice calling the stops is Mabel
		-- Grint, the subway's beloved announcer for thirty years, replaced by a recording and let go; she has
		-- wired herself into the line and robs the riders to buy back her voice. The Vigil get the riders out, find
		-- her old cab and take the ledger to the transit board; the Dread Syndicate take over her ghost line. Both
		-- face the Conductor in her rig at the ghost station.
		{
			id = "LastTrain",
			bit = 34,
			name = "The Last Train",
			layer = "district",
			district = "Downtown",
			giver = "Rico",
			site = "ZoneStation",
			unlock = { story = 1, level = 3 }, -- gaps122 (nate 2026-12-18): right after the prologue (was mission 3, level 6)
			villain = { name = "THE CONDUCTOR", title = "DRIVER OF THE LAST TRAIN" },
			reward = { share = 3, title = "Mind The Gap" },
			blurb = {
				hero = "After midnight Downtown's last train runs with no driver. Its riders wake up robbed.",
				villain = "Downtown's last train robs its riders every night. Somebody's running a ghost line.",
			},
			lines = {
				offer = {
					hero = "The last train runs with nobody driving, and the riders wake up with empty pockets. Ride it with me?",
					villain = "Every night the last train picks the riders' pockets clean. That's a business. Want a ticket?",
				},
				resume = {
					hero = "Midnight's coming. The last train's due. Let's go.",
					villain = "The last train's due, and so's the take. Let's go.",
				},
				done = {
					hero = "The last train has a driver again and Mabel's voice is back on the line. Thanks, friend.",
					villain = "The ghost line's yours. Just leave my stairs to me and my sax, and we'll get along.",
				},
			},
			steps = {
				-- 1. Rico at the bottom of the stairs
				{
					hero = { kind = "talk", text = "Meet Rico the busker at Fulton Street station" },
					villain = { kind = "talk", text = "Get Rico the busker's tip at Fulton Street" },
					at = "ZoneStation",
					lines = {
						{
							who = "Rico",
							hero = "Twelve years I've played these stairs. Last month the last train started running with an empty cab.",
							villain = "The riders come back up at dawn with nothing in their pockets. Somebody's collecting fares the hard way.",
						},
						{
							who = "patch",
							hero = "There's no driver logged on that train, and turnstile bots are guarding the platform. Let's clear them.",
							villain = "A train that robs its riders? Somebody's making a fortune underground. Let's find them.",
						},
					},
				},
				-- 2. The turnstile bots / the fare boxes
				{
					hero = {
						kind = "fight",
						home = true,
						squads = { { "BurglarBot", 3 }, { "ShieldBearer", 1 } },
						text = "Stop the turnstile bots herding riders onto the last train",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 120 },
						guards = { "BurglarBot", 2 },
						text = "Crack three of the platform's fare boxes",
					},
					at = "ZoneStation",
					lines = {
						{
							who = "conductor",
							text = "This is the last train. All aboard, please. Mind the gap, and mind your pockets. Not that it helps.",
						},
					},
				},
				-- 3. A sleeping rider / the collector
				{
					hero = {
						kind = "carry",
						range = { 80, 160 },
						text = "Fly a sleeping rider out of the last carriage",
					},
					villain = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Catch the bot carrying off the night's take",
					},
					lines = {
						{
							who = "Rico",
							hero = "Mrs. Okon's asleep in the last carriage and the doors are closing! Get her off before it leaves!",
							villain = "A little bot carries the night's take up the old tunnel. Follow it and you'll find the boss.",
						},
					},
				},
				-- 4. The twist: Mabel's voice
				{
					hero = {
						kind = "photo",
						count = 3,
						range = { 40, 140 },
						text = "Photograph the wires at the sealed ghost station",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Fence the ghost line's take ledger",
					},
					scene = "cityWatch",
					lines = {
						{
							who = "patch",
							hero = "The wires run to an old announcer's booth. That voice isn't a recording. It's Mabel Grint, live!",
							villain = "The ledger's signed M. Grint. Mabel Grint, who called the stops for thirty years before the recording.",
						},
						{
							who = "Rico",
							hero = "Mabel? She used to hum along to my sax over the speakers. They let her go when they put in the recording.",
							villain = "Mabel? She called every stop like it was a song. Guess she's singing for her supper now.",
						},
					},
				},
				-- 5. The platform / the tunnel
				{
					hero = {
						kind = "hold",
						seconds = 20,
						radius = 12,
						text = "Hold the platform while Rico gets the riders upstairs",
					},
					villain = {
						kind = "hold",
						seconds = 20,
						radius = 10,
						high = true,
						text = "Hold the station roof while your crew taps her line",
					},
					lines = {
						{
							who = "conductor",
							hero = "Thirty years I called these stops! They swapped me for a tape! Every fare is MINE now!",
							villain = "Thieves on my line? This is my train. Get off at the next stop. All of you!",
						},
					},
				},
				-- 6. Her old cab / her strongbox
				{
					hero = {
						kind = "find",
						range = { 100, 250 },
						witness = true,
						text = "Find the old driver who worked Mabel's line",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 60, 160 },
						guards = { "ShieldBearer", 1 },
						text = "Loot the ghost station's strongboxes",
					},
					lines = {
						{
							who = "patch",
							hero = "Old Sam drove her line for twenty years. If anyone can talk her down, it's him.",
							villain = "Three strongboxes in the ghost station. A month of fares. Take them all.",
						},
					},
				},
				-- 7. The transit board / the getaway
				{
					hero = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Take the photos to the transit board",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Outrun the turnstile bots to your fence",
					},
					lines = {
						{
							who = "lodestar",
							hero = "The board's seen it, and they want her voice back on the line. But she's in a conductor's rig at the ghost station.",
							villain = "Grint's suited up at the ghost station. She wants her line back. Show her who drives it now.",
						},
					},
				},
				-- 8. The finale: the Conductor at the ghost station
				{
					hero = {
						kind = "finale",
						enemy = "NullSentinel",
						dress = "Conductor",
						hpMult = 6,
						adds = { { "BurglarBot", 3 }, { "ShieldBearer", 1 } },
						range = { 60, 140 },
						text = "Stop the Conductor. End of the line!",
						villainText = "Topple the Conductor and take her line",
					},
					villain = "same",
					lines = {
						{
							who = "conductor",
							hero = "Next stop: nowhere! This train doesn't stop for heroes!",
							villain = "Tickets, please! Oh, you haven't got one? Then you're thrown off!",
						},
					},
				},
			},
		},
		-- 2026-11-23 (Lane B, Everything Left 54: the Old Quarry's second district chain): The Rockfall. The old
		-- quarry has started falling in: rockfalls every night, the walls cracking, hikers trapped on the terraces,
		-- and the city wants it fenced off for good. Hollis, the blaster who worked the quarry for forty years,
		-- knows rock doesn't fall like that on its own. The twist lands at step 4: the survey stakes carry the
		-- city surveyor's own mark. Vera Marlow found a Spark crystal vein under the floor and is setting off the
		-- rockfalls so the quarry is closed and sold to her shell company cheap. The Vigil get the hikers out,
		-- shore up the wall, and take her charge map to the land office; the Dread Syndicate rob her crystal
		-- crates, steal her claim map, and jump her claim. Both face the Surveyor in her drill rig on the floor.
		{
			id = "Rockfall",
			bit = 35,
			name = "The Rockfall",
			layer = "district",
			district = "OldQuarry",
			giver = "Hollis",
			site = "ZoneBlastShed",
			unlock = { story = 3, level = 22 }, -- after Act 1's third mission, past the Old Quarry's floor
			villain = { name = "THE SURVEYOR", title = "CLAIM JUMPER OF THE DEEP VEIN" },
			reward = { share = 3, title = "Bedrock" },
			blurb = {
				hero = "The Old Quarry falls in every night. Its old blaster says rock never falls like that.",
				villain = "Someone keeps bringing the Old Quarry down. Whatever's under it must be worth a lot.",
			},
			lines = {
				offer = {
					hero = "Forty years I blasted this quarry. Rock doesn't fall like this unless somebody tells it to. Help me find who.",
					villain = "Somebody's caving in my old quarry on purpose. Nobody does that for nothing. Want to find out what for?",
				},
				resume = {
					hero = "The walls are groaning again. Let's go.",
					villain = "Something's buried down there, and it's ours to dig. Let's go.",
				},
				done = {
					hero = "The walls are holding and the quarry stays open. You've got the makings of a blaster, kid.",
					villain = "The vein's yours. Just leave me my shed and my kettle, and don't blow up my quarry.",
				},
			},
			steps = {
				-- 1. Hollis at his blasting shed
				{
					hero = { kind = "talk", text = "Meet Hollis the blaster at his shed in the Old Quarry" },
					villain = { kind = "talk", text = "Get Hollis the blaster's tip at his shed" },
					at = "ZoneBlastShed",
					scene = "quarryNight",
					lines = {
						{
							who = "Hollis",
							hero = "Three rockfalls this week, every one at night, every one right where nobody's looking. That's no accident.",
							villain = "The city wants this quarry fenced off for good. Funny. Somebody's been digging here every night.",
						},
						{
							who = "patch",
							hero = "There are drill bots on the terraces, and the hikers up there are stuck. Let's clear them out.",
							villain = "Crates are going up the mine lift at night. Let's see what's in them before somebody else does.",
						},
					},
				},
				-- 2. The drill bots / the crystal crates
				{
					hero = {
						kind = "fight",
						home = true,
						squads = { { "BurglarBot", 3 }, { "BruteBot", 1 } },
						text = "Scrap the drill bots cracking the quarry walls",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "BurglarBot", 2 },
						text = "Crack three crates going up the mine lift",
					},
					at = "MineLift",
					lines = {
						{
							who = "surveyor",
							text = "Unsafe ground, I'm afraid. Unstable walls. This whole quarry is condemned. Off you go.",
						},
					},
				},
				-- 3. A hiker on the terrace / the courier drone
				{
					hero = {
						kind = "carry",
						range = { 60, 140 },
						text = "Fly a trapped hiker down from the cracking terrace",
					},
					villain = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Catch the courier bot carrying crystal samples",
					},
					at = "QuarryRing",
					lines = {
						{
							who = "Hollis",
							hero = "There's a hiker on the top terrace, and that ledge is going to go! Get them down before it does!",
							villain = "Those crates glow. That's Spark crystal! Follow the bot taking the samples and find the buyer.",
						},
					},
				},
				-- 4. The twist: the surveyor's stakes
				{
					hero = {
						kind = "photo",
						count = 3,
						range = { 30, 120 },
						text = "Photograph the charges hidden behind the survey stakes",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Fence the crystal samples in town",
					},
					at = "QuarryGate",
					scene = "cityWatch",
					lines = {
						{
							who = "patch",
							hero = "Every charge sits behind a survey stake, and every stake is stamped V. MARLOW. The city's own surveyor!",
							villain = "The buyer paid in Marlow Holdings cash. Vera Marlow, the city surveyor who said this place was unsafe.",
						},
						{
							who = "Hollis",
							hero = "Vera Marlow? She's the one who wrote the report saying the quarry has to close. She's blowing it up herself!",
							villain = "Marlow! She found a crystal vein and wants the quarry closed so she can buy it for pennies.",
						},
					},
				},
				-- 5. Shore up the wall / jump the claim
				{
					hero = {
						kind = "hold",
						seconds = 20,
						radius = 12,
						text = "Hold the cracked wall while Hollis braces it",
					},
					villain = {
						kind = "hold",
						seconds = 20,
						radius = 10,
						high = true,
						text = "Hold the quarry rim while your crew stakes the claim",
					},
					at = "ZoneBlastShed",
					lines = {
						{
							who = "surveyor",
							hero = "That vein is MINE! I found it, I measured it, and nobody else is getting a single crystal!",
							villain = "Claim jumpers? On my vein? I've filed every paper in the city. You've got nothing!",
						},
					},
				},
				-- 6. The last charge / her plans
				{
					hero = {
						kind = "find",
						range = { 40, 140 },
						witness = true,
						text = "Find the quarry worker who saw where the last charge went",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "ShieldBearer", 1 },
						text = "Steal Marlow's claim maps from her survey tents",
					},
					at = "QuarryGate",
					lines = {
						{
							who = "patch",
							hero = "A worker saw her drill rig head for the floor with one big charge left. Find them!",
							villain = "Three tents, three maps. Whoever holds the maps holds the vein. Grab them all.",
						},
					},
				},
				-- 7. The land office / the getaway
				{
					hero = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Take the photos to the city land office",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Outrun Marlow's drill bots to the claims office",
					},
					at = "QuarryGate",
					lines = {
						{
							who = "lodestar",
							hero = "The land office has frozen her sale. But she's in a drill rig on the quarry floor. Stop her before she brings it down.",
							villain = "Your claim's filed. Marlow's in her drill rig on the floor, and she wants her vein back. Show her it's yours.",
						},
					},
				},
				-- 8. The finale: the Surveyor on the quarry floor
				{
					hero = {
						kind = "finale",
						enemy = "Grappler",
						dress = "Surveyor",
						hpMult = 19,
						adds = { { "BurglarBot", 3 }, { "BruteBot", 1 } },
						range = { 40, 120 },
						text = "Stop the Surveyor before she brings the quarry down",
						villainText = "Topple the Surveyor and take her vein",
					},
					villain = "same",
					at = "QuarryRing",
					lines = {
						{
							who = "surveyor",
							hero = "I measured every inch of this rock! I know exactly where to make it fall on you!",
							villain = "You think you can dig in MY vein? I'll bury you under a ton of gravel!",
						},
					},
				},
			},
		},
		-- 2026-11-23 (Lane B, Everything Left 54: the Underwater district's second chain): Fathom's Finds. Every
		-- week the city's favourite undersea show finds a fresh wreck full of treasure, and every week another
		-- cargo boat goes down off the shelf (crews always pulled out in time). Juno, a salvage diver who has
		-- worked the shelf for twenty years, says wrecks don't line up for the cameras. The twist lands at step 4:
		-- the boats were holed by the show's own camera drones. Dash Fathom, the show's host, sinks the cargo
		-- himself, then "finds" it on air. The Vigil pull the crews out, catch the drones on tape and send the
		-- footage to the coast guard; the Dread Syndicate raid the planted treasure, steal his dive logs and run
		-- the loot to a fence. Both face the Salvage King in his diving rig at the wreck field.
		{
			id = "FathomsFinds",
			bit = 36,
			name = "Fathom's Finds",
			layer = "district",
			district = "Underwater",
			giver = "Juno",
			site = "ZoneWreckBuoy",
			unlock = { story = 3, level = 14 }, -- after Act 1's third mission, past the Coral Shelf's floor
			villain = { name = "THE SALVAGE KING", title = "STAR OF FATHOM'S FINDS" },
			reward = { share = 3, title = "Deep Water" },
			blurb = {
				hero = "A boat sinks off the shelf every week, and a TV show finds it the next day. Suspicious.",
				villain = "A TV show finds sunken treasure every single week. Whoever plants it has a lot more.",
			},
			lines = {
				offer = {
					hero = "Twenty years I've dived this shelf. Wrecks don't line up for the cameras. Help me find out who sinks them?",
					villain = "That TV show finds a new treasure wreck every week. Funny, nobody else ever does. Want a look?",
				},
				resume = {
					hero = "Another boat's due to go down tonight. Let's go.",
					villain = "The show films again tomorrow. Let's get to the treasure first.",
				},
				done = {
					hero = "No more boats on the bottom, and the shelf's quiet again. You'd make a fine salvage diver.",
					villain = "His treasure's in your pockets and his show's off the air. Leave me my buoy, and we're square.",
				},
			},
			steps = {
				-- 1. Juno at her salvage buoy
				{
					hero = { kind = "talk", text = "Meet Juno the salvage diver at her buoy" },
					villain = { kind = "talk", text = "Get Juno the salvage diver's tip at her buoy" },
					lines = {
						{
							who = "Juno",
							hero = "Four boats in four weeks, all sunk off this shelf, and the TV show finds every one the next day.",
							villain = "Fathom's Finds digs up a treasure wreck every week. Nobody's that lucky. Somebody plants it.",
						},
						{
							who = "patch",
							hero = "Sentries are circling the newest wreck, and its crew's still in the water. Let's go!",
							villain = "Sentries guarding a wreck that hasn't been 'found' yet? Somebody's protecting the set.",
						},
					},
				},
				-- 2. The sentries on the wreck / the planted chests
				{
					hero = {
						kind = "fight",
						squads = { { "Diver", 4 }, { "Anchor", 1 } },
						range = { 60, 150 },
						text = "Drive the sentries off the newest wreck",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 60, 180 },
						guards = { "Diver", 2 },
						text = "Grab the treasure chests planted on the wreck",
					},
					lines = {
						{
							who = "fathom",
							text = "Hello, deep-sea fans! Dash Fathom here, and tonight we dive the wreck of a lifetime!",
						},
					},
				},
				-- 3. A deckhand in the water / the camera drone
				{
					hero = {
						kind = "carry",
						range = { 60, 140 },
						text = "Swim a stranded deckhand up to the surface",
					},
					villain = {
						kind = "chase",
						enemy = "Diver",
						hops = 5,
						speed = 20,
						text = "Catch the camera drone with tonight's footage",
					},
					lines = {
						{
							who = "Juno",
							hero = "The deckhand's tangled in the rigging and running out of air! Get her up, fast!",
							villain = "That drone films every dive before it airs. Grab it and we see the show before the city does.",
						},
					},
				},
				-- 4. The twist: the drones hole the boats
				{
					hero = {
						kind = "find",
						range = { 60, 160 },
						witness = true,
						text = "Find the cargo captain who saw the drones",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Sell the footage to a rival channel",
					},
					scene = "cityWatch",
					lines = {
						{
							who = "patch",
							hero = "The captain saw it. The show's camera drones cut the hull before it sank. Fathom sinks them himself!",
							villain = "The raw footage shows his drones cutting the boat's hull. Dash Fathom sinks his own wrecks!",
						},
						{
							who = "Juno",
							hero = "Dash Fathom? He used to dive with me, before the cameras. Now he sinks ships for ratings.",
							villain = "So the treasure's his own, planted for the show. Which means he's got a whole vault of it.",
						},
					},
				},
				-- 5. The next boat / the set
				{
					hero = {
						kind = "hold",
						seconds = 20,
						radius = 12,
						text = "Guard tonight's cargo boat from the drones",
					},
					villain = {
						kind = "hold",
						seconds = 20,
						radius = 10,
						text = "Hold the show's underwater set while your crew loots it",
					},
					lines = {
						{
							who = "fathom",
							hero = "Cut! Cut! Who let a hero onto my set? This is a LIVE show!",
							villain = "Thieves on my set? Don't you know who I am? I'm Dash Fathom!",
						},
					},
				},
				-- 6. The dive logs / the vault
				{
					hero = {
						kind = "fight",
						squads = { { "Diver", 3 }, { "TorpedoSentry", 2 } },
						range = { 60, 150 },
						text = "Scrap the drones he sends after the cargo boat",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 60, 180 },
						guards = { "Anchor", 1 },
						text = "Crack Fathom's three treasure lockers",
					},
					lines = {
						{
							who = "patch",
							hero = "He's sending everything he's got. Smash those drones before they reach the boat!",
							villain = "Three lockers, a whole season of 'treasure'. Every coin is real. Take it all.",
						},
					},
				},
				-- 7. The coast guard / the getaway
				{
					hero = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Take the footage to the coast guard",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Outswim his sentries to your fence",
					},
					lines = {
						{
							who = "lodestar",
							hero = "The coast guard has the footage. Fathom's suited up in his diving rig at the wreck field. End this.",
							villain = "Fathom's in his diving rig at the wreck field, and he wants his treasure back. Show him who found it.",
						},
					},
				},
				-- 8. The finale: the Salvage King at the wreck field
				{
					hero = {
						kind = "finale",
						enemy = "Anchor",
						dress = "SalvageKing",
						hpMult = 8,
						adds = { { "Diver", 3 } },
						range = { 40, 100 },
						text = "Stop the Salvage King. That's a wrap!",
						villainText = "Topple the Salvage King and take his treasure",
					},
					villain = "same",
					lines = {
						{
							who = "fathom",
							hero = "You've ruined my show! No matter. A hero lost at sea makes GREAT television!",
							villain = "You stole my treasure? This episode ends with YOU on the bottom!",
						},
					},
				},
			},
		},
		-- 2026-11-23 (Lane B, Everything Left 54: Uptown's second district chain): The Market Crash. Robots keep
		-- smashing Uptown companies' lobbies, and every time the company's shares crash. Priya, a runner on the
		-- Exchange floor, noticed that somebody always bets against the company minutes before the robots arrive.
		-- The twist lands at step 4: the robots' control chips carry Mercer Capital's serials. Sloane Mercer, the
		-- fund boss everyone calls a genius, stages the attacks to win her bets. The Vigil guard the next target,
		-- catch the chips on camera and hand Mercer's trade slips to the Exchange's watchdog; the Dread Syndicate
		-- muscle in on her scheme, rob her payout and take her betting book. Both face the Crasher in her drone rig
		-- over the Exchange.
		{
			id = "MarketCrash",
			bit = 37,
			name = "The Market Crash",
			layer = "district",
			district = "Uptown",
			giver = "Priya",
			site = "ZoneExchange",
			unlock = { story = 3, level = 10 }, -- after Act 1's third mission
			villain = { name = "THE CRASHER", title = "QUEEN OF THE MARKET CRASH" },
			reward = { share = 3, title = "Blue Chip" },
			blurb = {
				hero = "Robots smash an Uptown company every week, and someone always bets on the crash first.",
				villain = "Someone in Uptown gets rich every time robots smash a lobby. Time we got a cut.",
			},
			lines = {
				offer = {
					hero = "Every time robots smash a company, somebody bet against it minutes before. Nobody's that lucky. Help me?",
					villain = "Somebody on the floor makes a fortune off every robot attack. I can show you whose. For a share.",
				},
				resume = {
					hero = "The board says another company's in trouble. Let's go.",
					villain = "The market opens soon, and so does her next payday. Let's go.",
				},
				done = {
					hero = "The robots are quiet and the market's calm. Want a job on the floor? You've got the nerve for it.",
					villain = "Her fortune's yours and her fund's gone bust. Just leave my job alone, and we're square.",
				},
			},
			steps = {
				-- 1. Priya at the Exchange
				{
					hero = { kind = "talk", text = "Meet Priya the runner at the Brightharbor Exchange" },
					villain = {
						kind = "talk",
						text = "Get Priya the runner's tip at the Brightharbor Exchange",
					},
					at = "ZoneExchange",
					lines = {
						{
							who = "Priya",
							hero = "Four attacks, four crashes. And every time, someone bet against the company ten minutes before. I checked!",
							villain = "Somebody makes millions every time robots smash a lobby. They know the attack's coming before anyone else.",
						},
						{
							who = "patch",
							hero = "Robots are smashing the Halcyon Foods lobby right now, and its staff are still inside. Let's go!",
							villain = "Robots are hitting a lobby right now. Whoever sent them has cash moving. Let's follow it.",
						},
					},
				},
				-- 2. The lobby robots / the payout bags
				{
					hero = {
						kind = "fight",
						home = true,
						squads = { { "BurglarBot", 3 }, { "BruteBot", 1 } },
						text = "Scrap the robots smashing the company lobby",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "SparkDrone", 2 },
						text = "Grab three bags of payout cash from the courier vans",
					},
					at = "ZoneExchange",
					lines = {
						{
							who = "crasher",
							text = "What a terrible shame for that company. Sell, sell, sell! Ha!",
						},
					},
				},
				-- 3. A trader on the ledge / the order runner
				{
					hero = {
						kind = "carry",
						range = { 60, 140 },
						text = "Fly a trader down from the smashed lobby's ledge",
					},
					villain = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Catch the courier bot carrying the sell orders",
					},
					at = "ZoneExchange",
					lines = {
						{
							who = "Priya",
							hero = "A trader climbed out onto the ledge to get away from the robots, and now she's stuck up there! Get her down!",
							villain = "That courier bot carries the orders to the floor! Grab them and see who's selling!",
						},
					},
				},
				-- 4. The twist: Mercer Capital's chips
				{
					hero = {
						kind = "photo",
						count = 3,
						range = { 30, 120 },
						text = "Photograph the control chips in the scrapped robots",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Sell the stolen sell orders to a broker in town",
					},
					at = "ZoneExchange",
					scene = "cityWatch",
					lines = {
						{
							who = "patch",
							hero = "Every chip has the same serial: MERCER CAPITAL. Sloane Mercer's fund owns these robots!",
							villain = "The broker read the orders and went white. They're all from Mercer Capital. Sloane Mercer!",
						},
						{
							who = "Priya",
							hero = "Sloane Mercer? They call her the genius of Uptown! She's not a genius. She's sending the robots herself!",
							villain = "Mercer! She sends the robots, bets on the crash and cashes out. That's her whole genius!",
						},
					},
				},
				-- 5. Guard the next target / hold the vault
				{
					hero = {
						kind = "hold",
						seconds = 20,
						radius = 12,
						text = "Guard the next company's lobby while its staff get out",
					},
					villain = {
						kind = "hold",
						seconds = 20,
						radius = 10,
						high = true,
						text = "Hold the rooftop while your crew empties Mercer's cash vault",
					},
					at = "ZoneExchange",
					lines = {
						{
							who = "crasher",
							hero = "Do you know what I lose every second you stand there? Move! The market waits for no one!",
							villain = "That's MY money! I earned every coin of it! Fair and square! Well, square, anyway!",
						},
					},
				},
				-- 6. The witness / the betting book
				{
					hero = {
						kind = "find",
						range = { 40, 140 },
						witness = true,
						text = "Find the clerk who saw Mercer's trade slips",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "ShieldBearer", 1 },
						text = "Steal the three pages of Mercer's betting book",
					},
					at = "ZoneExchange",
					lines = {
						{
							who = "patch",
							hero = "A clerk filed her trade slips this morning, all stamped before the attacks. Find them!",
							villain = "Her book lists every bet and every attack to come. Three pages. Grab them all.",
						},
					},
				},
				-- 7. The watchdog / the getaway
				{
					hero = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Take the photos and slips to the Exchange's watchdog",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Outrun Mercer's drones to your fence with the book",
					},
					at = "ZoneExchange",
					lines = {
						{
							who = "lodestar",
							hero = "The watchdog froze her fund. But she's in a drone rig over the Exchange, and she's furious. Stop her.",
							villain = "Her book's sold and her fund's frozen. She's in a drone rig over the Exchange, out for you. Show her who's boss.",
						},
					},
				},
				-- 8. The finale: the Crasher over the Exchange
				{
					hero = {
						kind = "finale",
						enemy = "Interceptor",
						dress = "Crasher",
						hpMult = 47,
						adds = { { "SparkDrone", 3 }, { "ShieldBearer", 1 } },
						range = { 40, 120 },
						text = "Bring the Crasher down over the Exchange",
						villainText = "Topple the Crasher and take her fortune",
					},
					villain = "same",
					at = "ZoneExchange",
					lines = {
						{
							who = "crasher",
							hero = "I've never lost a bet in my life, and I'm betting everything on you going DOWN!",
							villain = "Steal from ME? I'll sink you faster than a penny stock!",
						},
					},
				},
			},
		},
		-- 2026-11-23 (Lane B, Everything Left 54: the Docks' second district chain): The Grey Harbour. A thick fog
		-- rolls over the Docks every night and ships run aground on the breakwater, and Haze Towing's tugs charge
		-- a fortune to pull them off. Ludo, an old tug captain, says the fog smells of machine oil, not the sea.
		-- The twist lands at step 4: the fog comes from machines stencilled HAZE TOWING. Mortimer Haze makes the
		-- fog himself so ships ground and pay his tow fees. The Vigil pull the crews off, relight the old harbour
		-- light and hand the proof to the harbour patrol; the Dread Syndicate loot the grounded cargo, take his
		-- fog formula and sell it on. Both face the Fogmaker in his fog rig on the breakwater.
		{
			id = "GreyHarbour",
			bit = 38,
			name = "The Grey Harbour",
			layer = "district",
			district = "Docks",
			giver = "Ludo",
			site = "ZoneTugBerth",
			unlock = { story = 3, level = 9 }, -- after Act 1's third mission
			villain = { name = "THE FOGMAKER", title = "LORD OF THE GREY HARBOUR" },
			reward = { share = 3, title = "Fog Cutter" },
			blurb = {
				hero = "Every night a fog rolls in, ships run aground, and one tow company gets rich. Odd.",
				villain = "Ships run aground in the Docks every night. Grounded ships are full of cargo.",
			},
			lines = {
				offer = {
					hero = "Fifty years on these waters, and I never smelled fog like this. It's oil, not sea. Help me find who's making it?",
					villain = "Ships keep running aground off my berth, full to the brim. Somebody's making that fog. Want in?",
				},
				resume = {
					hero = "The fog's rolling in again. Let's go.",
					villain = "Fog's coming, and so's another ship. Let's go.",
				},
				done = {
					hero = "Clear water, clear skies, and the old light burning. You'd make a fine tug captain.",
					villain = "His fog's yours and his tugs are sunk. Just leave my old tug be, and we're square.",
				},
			},
			steps = {
				-- 1. Ludo at his tug berth
				{
					hero = { kind = "talk", text = "Meet Captain Ludo at his tug berth" },
					villain = { kind = "talk", text = "Get Captain Ludo's tip at his tug berth" },
					at = "ZoneTugBerth",
					lines = {
						{
							who = "Ludo",
							hero = "Five ships aground this month, all on foggy nights, and Haze Towing there first every time. That fog's wrong.",
							villain = "Every foggy night another ship hits the breakwater. Its cargo just sits there till the tow comes.",
						},
						{
							who = "patch",
							hero = "There are bots on the pier, and a crew's still on that grounded freighter. Let's go!",
							villain = "Bots guard every grounded ship before the tugs arrive. Somebody wants that cargo kept safe.",
						},
					},
				},
				-- 2. The fog bots / the grounded cargo
				{
					hero = {
						kind = "fight",
						home = true,
						squads = { { "SparkDrone", 3 }, { "BruteBot", 1 } },
						text = "Scrap the fog drones over the pier",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "BurglarBot", 2 },
						text = "Grab three crates off the grounded freighter",
					},
					at = "ZoneTugBerth",
					lines = {
						{
							who = "fogmaker",
							text = "Dreadful weather tonight. Haze Towing, at your service. For a small fee, of course.",
						},
					},
				},
				-- 3. A sailor on the mast / the tow bills
				{
					hero = {
						kind = "carry",
						range = { 60, 140 },
						text = "Fly a sailor down from the grounded freighter's mast",
					},
					villain = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Catch the courier bot carrying the tow bills",
					},
					at = "ZoneTugBerth",
					lines = {
						{
							who = "Ludo",
							hero = "A sailor climbed the mast when she hit the rocks, and the fog's too thick for him to see down. Get him!",
							villain = "That bot carries Haze's bills to the ship owners. See how much he's charging. Catch it!",
						},
					},
				},
				-- 4. The twist: Haze Towing's fog machines
				{
					hero = {
						kind = "photo",
						count = 3,
						range = { 30, 120 },
						text = "Photograph the fog machines hidden along the quay",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Sell the freighter's cargo to a fence in town",
					},
					at = "ZoneTugBerth",
					scene = "cityWatch",
					lines = {
						{
							who = "patch",
							hero = "Every fog machine has the same stencil: HAZE TOWING. Mortimer Haze is making the fog himself!",
							villain = "The fence says Haze Towing buys up every grounded cargo cheap. Mortimer Haze makes the fog!",
						},
						{
							who = "Ludo",
							hero = "Haze! He makes the fog, the ships hit the rocks, and he charges them to pull them off. The crook!",
							villain = "Mortimer Haze! He grounds the ships, then tows them for a fortune. I always said he had no sea legs!",
						},
					},
				},
				-- 5. Relight the harbour light / hold his barge
				{
					hero = {
						kind = "hold",
						seconds = 20,
						radius = 12,
						text = "Guard the old harbour light while Ludo relights it",
					},
					villain = {
						kind = "hold",
						seconds = 20,
						radius = 10,
						high = true,
						text = "Hold the barge roof while your crew loads his fog tanks",
					},
					at = "HarbourLight",
					lines = {
						{
							who = "fogmaker",
							hero = "Put that light out! A clear night costs me thousands! THOUSANDS!",
							villain = "Those tanks are my life's work! Do you know how hard it is to bottle a fog?",
						},
					},
				},
				-- 6. The witness / the fog formula
				{
					hero = {
						kind = "find",
						range = { 40, 140 },
						witness = true,
						text = "Find the deckhand who saw Haze's barge set out the machines",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "ShieldBearer", 1 },
						text = "Steal the three pages of Haze's fog formula",
					},
					at = "ZoneTugBerth",
					lines = {
						{
							who = "patch",
							hero = "A deckhand saw his barge drop the machines off every evening. Find them!",
							villain = "His formula's split over three lockers on the barge. Get all three pages.",
						},
					},
				},
				-- 7. The harbour patrol / the getaway
				{
					hero = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Take the photos to the harbour patrol",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Outrun Haze's tugs to your buyer with the formula",
					},
					at = "ZoneTugBerth",
					lines = {
						{
							who = "lodestar",
							hero = "The harbour patrol has seized his tugs. But he's in a fog rig on the breakwater. Stop him before a ship goes down.",
							villain = "The formula's sold and his tugs are seized. He's in a fog rig on the breakwater. Show him whose Docks these are.",
						},
					},
				},
				-- 8. The finale: the Fogmaker on the breakwater
				{
					hero = {
						kind = "finale",
						enemy = "Captain",
						dress = "Fogmaker",
						hpMult = 13,
						adds = { { "SparkDrone", 3 }, { "ShieldBearer", 1 } },
						range = { 40, 120 },
						text = "Stop the Fogmaker before another ship runs aground",
						villainText = "Topple the Fogmaker and take the harbour",
					},
					villain = "same",
					at = "ZoneTugBerth",
					lines = {
						{
							who = "fogmaker",
							hero = "Can't see your hand in front of your face? Neither can you see THIS coming!",
							villain = "My fog, my harbour, my profits! I'll bury you in grey!",
						},
					},
				},
			},
		},
		-- 2026-11-23 (Lane B, Everything Left 54: Old Town's second district chain): The Sweet Shop War. One by one
		-- Old Town's little bakeries and sweet shops are wrecked at night: ovens rigged, sugar swapped for salt,
		-- shop fronts frozen solid. Fenn, who runs his gran's old bakery, is next on the list. The twist lands at
		-- step 4: the wrecking bots are SweetCo's own delivery bots. Augusta Sweet, the candy factory queen whose
		-- shops fill every mall, wants Old Town's family shops gone so only SweetCo is left. The Vigil save the
		-- bakers, guard Fenn's ovens and take her orders to the city; the Dread Syndicate raid her delivery vans,
		-- steal her secret recipe book and sell it to the highest bidder. Both face the Confectioner in her
		-- powered candy rig in Old Town.
		{
			id = "SweetShopWar",
			bit = 39,
			name = "The Sweet Shop War",
			layer = "district",
			district = "OldTown",
			giver = "Fenn",
			site = "ZoneBakery",
			unlock = { story = 3, level = 11 }, -- after Act 1's third mission
			villain = { name = "THE CONFECTIONER", title = "QUEEN OF SWEETCO" },
			reward = { share = 3, title = "Sweet Tooth" },
			blurb = {
				hero = "Old Town's little bakeries are wrecked one by one. The one with the best buns is next.",
				villain = "Someone's wrecking Old Town's sweet shops. Whoever's behind it has a vault of sugar money.",
			},
			lines = {
				offer = {
					hero = "Four bakeries wrecked in two weeks, and my gran's ovens are next. Help me keep this place open?",
					villain = "Somebody wants every sweet shop in Old Town gone, and they pay well for it. Want to know who?",
				},
				resume = {
					hero = "The ovens are warm and the street's too quiet. Let's go.",
					villain = "The vans roll at dawn. Let's go.",
				},
				done = {
					hero = "The ovens are safe and the street smells of fresh bread again. First bun's always on the house for you.",
					villain = "Her vault's yours and her factory's shut. Leave my bakery out of it, and the buns are free.",
				},
			},
			steps = {
				-- 1. Fenn at his bakery
				{
					hero = { kind = "talk", text = "Meet Fenn the baker at his gran's bakery" },
					villain = { kind = "talk", text = "Get Fenn the baker's tip at his gran's bakery" },
					at = "ZoneBakery",
					lines = {
						{
							who = "Fenn",
							hero = "Rigged ovens, salt in the sugar sacks, shop fronts frozen solid. Somebody wants us all shut down.",
							villain = "Every sweet shop that gets wrecked sells out to the same buyer a week later. Funny, that.",
						},
						{
							who = "patch",
							hero = "Bots are wrecking the cake shop round the corner right now, with the baker still inside! Go!",
							villain = "Bots are hitting a cake shop now. Whoever sent them has delivery vans parked close by.",
						},
					},
				},
				-- 2. The wrecking bots / the delivery vans
				{
					hero = {
						kind = "fight",
						home = true,
						squads = { { "BurglarBot", 3 }, { "BruteBot", 1 } },
						text = "Scrap the bots wrecking the cake shop",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "BurglarBot", 2 },
						text = "Grab three crates off the parked delivery vans",
					},
					at = "ZoneBakery",
					lines = {
						{
							who = "confectioner",
							text = "Such a shame about these quaint little shops. Never mind. There's a SweetCo just down the road.",
						},
					},
				},
				-- 3. A baker on the roof / the price list
				{
					hero = {
						kind = "carry",
						range = { 60, 140 },
						text = "Fly the cake shop's baker down from the frozen roof",
					},
					villain = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Catch the courier bot carrying the buyout offers",
					},
					at = "ZoneBakery",
					lines = {
						{
							who = "Fenn",
							hero = "Mrs. Okoro climbed onto her roof to get away, and now it's frozen over! Get her down before she slips!",
							villain = "That bot carries the buyout offers to the wrecked shops. See who's buying. Catch it!",
						},
					},
				},
				-- 4. The twist: SweetCo's own delivery bots
				{
					hero = {
						kind = "photo",
						count = 3,
						range = { 30, 120 },
						text = "Photograph the wrecking bots' delivery hatches",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Sell the van crates to a fence in town",
					},
					at = "ZoneBakery",
					scene = "cityWatch",
					lines = {
						{
							who = "patch",
							hero = "Every wrecking bot has a SweetCo delivery hatch. They're Augusta Sweet's own delivery bots!",
							villain = "The crates are full of SweetCo lollipops, and the buyout offers are all signed Augusta Sweet!",
						},
						{
							who = "Fenn",
							hero = "Augusta Sweet? The candy queen? She wants every family shop gone so there's only SweetCo left!",
							villain = "Augusta Sweet! Her candy tastes like cardboard, and now she's wrecking the shops that taste better!",
						},
					},
				},
				-- 5. Guard the ovens / hold the factory roof
				{
					hero = {
						kind = "hold",
						seconds = 20,
						radius = 12,
						text = "Guard Fenn's ovens while the morning batch bakes",
					},
					villain = {
						kind = "hold",
						seconds = 20,
						radius = 10,
						high = true,
						text = "Hold the roof while your crew empties SweetCo's sugar vault",
					},
					at = "ZoneBakery",
					lines = {
						{
							who = "confectioner",
							hero = "Gran's recipe? Gran's ovens? Nobody wants GRAN'S anything! They want SWEETCO!",
							villain = "That's my sugar money! Do you know how many lollipops that is?",
						},
					},
				},
				-- 6. The witness / the recipe book
				{
					hero = {
						kind = "find",
						range = { 40, 140 },
						witness = true,
						text = "Find the van driver who saw the bots loaded at the factory",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "ShieldBearer", 1 },
						text = "Steal the three pages of SweetCo's secret recipe book",
					},
					at = "ZoneBakery",
					lines = {
						{
							who = "patch",
							hero = "A van driver quit this morning. He saw the bots loaded at the factory. Find him!",
							villain = "Her secret recipes are split across three delivery vans. Grab every page.",
						},
					},
				},
				-- 7. City Hall / the getaway
				{
					hero = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Take the photos and the driver's word to City Hall",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Outrun SweetCo's drones to your buyer with the recipes",
					},
					at = "ZoneBakery",
					lines = {
						{
							who = "lodestar",
							hero = "City Hall has shut her factory down. But she's in a candy rig in Old Town, and she's coming for Fenn's ovens.",
							villain = "The recipes are sold and her factory's shut. She's in a candy rig in Old Town, out for you. Go get her.",
						},
					},
				},
				-- 8. The finale: the Confectioner in Old Town
				{
					hero = {
						kind = "finale",
						enemy = "NullSentinel",
						dress = "Confectioner",
						hpMult = 8,
						adds = { { "BurglarBot", 3 }, { "ShieldBearer", 1 } },
						range = { 40, 120 },
						text = "Stop the Confectioner before she freezes Old Town solid",
						villainText = "Topple the Confectioner and take her sugar empire",
					},
					villain = "same",
					at = "ZoneBakery",
					lines = {
						{
							who = "confectioner",
							hero = "I'll freeze you solid and sell you as a lolly! Strawberry flavour!",
							villain = "Thieves! I'll ice you over and serve you for dessert!",
						},
					},
				},
			},
		},
		-- 2026-11-23 (Lane B, Everything Left 54: Radio Hill's second district chain): Off the Air. Every night a
		-- wall of static wipes out every station in Brightharbor, then a fake alert cuts in ("Flood! Run for the
		-- hills!") and whole streets stampede. Kofi's little Hilltop 99 FM on Radio Hill is the last station still
		-- on air. The twist lands at step 4: the jamming comes from the old listening dish on Radio Hill itself,
		-- rewired by Vaughn Hale, the shock jock every station in the city fired, who wants every radio in town to
		-- play only him. The Vigil keep Kofi on air, calm the stampedes and take the proof to the city; the Dread
		-- Syndicate rob the streets during the fake alerts, steal the dish's signal key and sell his air time.
		-- Both face the Static in his transmitter rig on Radio Hill.
		{
			id = "OffAir",
			bit = 40,
			name = "Off the Air",
			layer = "district",
			district = "RadioHill",
			giver = "Kofi",
			site = "ZoneHillHut",
			unlock = { story = 3, level = 12 }, -- after Act 1's third mission
			villain = { name = "THE STATIC", title = "KING OF THE AIRWAVES" },
			reward = { share = 3, title = "Clear Signal" },
			blurb = {
				hero = "Static wipes out every station at night, then fake alerts send whole streets running.",
				villain = "Someone jams every radio in town each night. Whoever it is owns the airwaves. Take them.",
			},
			lines = {
				offer = {
					hero = "Hilltop 99's the last station on air, and they're coming for my signal next. Help me stay on?",
					villain = "Somebody owns every radio in this city after dark. That's worth a fortune. Want in?",
				},
				resume = {
					hero = "We're live in five. Let's go.",
					villain = "The jam starts at sundown. Let's go.",
				},
				done = {
					hero = "Every station's back and Hilltop 99 is louder than ever. This next song goes out to you.",
					villain = "His air time's sold and his dish is yours. Leave my little station alone, deal?",
				},
			},
			steps = {
				-- 1. Kofi at Hilltop 99 FM
				{
					hero = { kind = "talk", text = "Meet DJ Kofi at Hilltop 99 FM on Radio Hill" },
					villain = { kind = "talk", text = "Get DJ Kofi's tip at Hilltop 99 FM" },
					at = "ZoneHillHut",
					lines = {
						{
							who = "Kofi",
							hero = "Every night, static on every station. Then a fake alert, and whole streets run for it.",
							villain = "Every night the city's radios go silent, and the streets empty out. Easy pickings.",
						},
						{
							who = "patch",
							hero = "A fake flood alert just went out! Bots are herding the crowd down the hill road. Go!",
							villain = "The fake alert's out and the streets are emptying. Shops are wide open. Go!",
						},
					},
				},
				-- 2. The herding bots / the empty shops
				{
					hero = {
						kind = "fight",
						home = true,
						squads = { { "SparkDrone", 3 }, { "BurglarBot", 2 } },
						text = "Scrap the bots herding the scared crowd",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "BurglarBot", 2 },
						text = "Grab the takings from three empty shops",
					},
					at = "ZoneHillHut",
					lines = {
						{
							who = "static",
							text = "Can you hear me now, Brightharbor? No? Good. Soon you'll only hear ME.",
						},
					},
				},
				-- 3. A listener in trouble / the jam's courier
				{
					hero = {
						kind = "carry",
						range = { 60, 140 },
						text = "Fly a trampled listener down to the medics",
					},
					villain = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Catch the courier bot carrying the jam's schedule",
					},
					at = "ZoneHillHut",
					lines = {
						{
							who = "Kofi",
							hero = "Old Mr. Abara got knocked down in the rush and can't stand. Get him to the medics!",
							villain = "That bot knows when the jam starts every night. Catch it and you know too.",
						},
					},
				},
				-- 4. The twist: the old listening dish on Radio Hill
				{
					hero = {
						kind = "find",
						range = { 60, 160 },
						text = "Trace the static to where it starts",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Sell the jam's schedule to a fence in town",
					},
					at = "ZoneHillHut",
					scene = "cityWatch",
					lines = {
						{
							who = "patch",
							hero = "The static's coming from the old listening dish right here on Radio Hill! Someone rewired it!",
							villain = "The fence says the jam comes from the old dish on Radio Hill, and it's run by Vaughn Hale!",
						},
						{
							who = "Kofi",
							hero = "Vaughn Hale! Every station fired him for scaring people. Now he wants the whole city to hear only him!",
							villain = "Vaughn Hale? The shock jock? He's jamming us all so his show is the only one left!",
						},
					},
				},
				-- 5. Keep Kofi on air / hold the dish
				{
					hero = {
						kind = "hold",
						seconds = 20,
						radius = 12,
						text = "Keep Hilltop 99 on air while Kofi warns the city",
					},
					villain = {
						kind = "hold",
						seconds = 20,
						radius = 10,
						high = true,
						text = "Hold the roof while your crew pulls the dish's signal key",
					},
					at = "ZoneHillHut",
					lines = {
						{
							who = "static",
							hero = "You're cutting into MY broadcast! Nobody talks over Vaughn Hale!",
							villain = "Put that key back! That's MY dish! That's MY city's ears!",
						},
					},
				},
				-- 6. The engineer / the master tapes
				{
					hero = {
						kind = "find",
						range = { 40, 140 },
						witness = true,
						text = "Find the engineer Hale paid to rewire the dish",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "ShieldBearer", 1 },
						text = "Steal the three master tapes of Hale's fake alerts",
					},
					at = "ZoneHillHut",
					lines = {
						{
							who = "patch",
							hero = "The engineer who rewired the dish is hiding near the hill. Find him before Hale does!",
							villain = "Hale's fake alerts are on three master tapes. Whoever owns them owns his show.",
						},
					},
				},
				-- 7. City Hall / the getaway
				{
					hero = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Take the engineer's word to City Hall",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Outrun Hale's drones to your buyer with the tapes",
					},
					at = "ZoneHillHut",
					lines = {
						{
							who = "lodestar",
							hero = "City Hall's pulling his dish's plug. But Hale's in a transmitter rig on Radio Hill, and he's furious.",
							villain = "The tapes are sold and his show's finished. He's in a transmitter rig on Radio Hill, out for you.",
						},
					},
				},
				-- 8. The finale: the Static on Radio Hill
				{
					hero = {
						kind = "finale",
						enemy = "Grappler",
						dress = "Static",
						hpMult = 16,
						adds = { { "SparkDrone", 3 }, { "ShieldBearer", 1 } },
						range = { 40, 120 },
						text = "Stop the Static before he jams the whole city",
						villainText = "Topple the Static and take the airwaves",
					},
					villain = "same",
					at = "ZoneHillHut",
					lines = {
						{
							who = "static",
							hero = "This is Vaughn Hale, LIVE! And tonight's top story is YOU, flattened!",
							villain = "Thieves on MY air? I'll drown you out with a wall of noise!",
						},
					},
				},
			},
		},
		-- 2026-11-23 (Lane B, Everything Left 54: a third Suburbs chain): The Lost Pets. Dogs and cats are vanishing
		-- all over the Suburbs, and a day later most come home, a little stiff and very quiet. Dr. Bea at Pawprint
		-- Vets is the first to notice: the pets that came home tick. The twist lands at step 4: they are clockwork
		-- copies, and the real pets are being groomed as "champions" for Gideon Pike, the Kennel King, who has won
		-- every pet show in the country with other people's pets. The Vigil save the pets, guard Bea's clinic and
		-- take the proof to the city; the Dread Syndicate rob his prize vault, steal his gold trophies and sell
		-- his secrets. Both face the Kennel King in his show-ring rig in the Suburbs. Every pet goes home safe.
		{
			id = "LostPets",
			bit = 41,
			name = "The Lost Pets",
			layer = "district",
			district = "Suburbs",
			giver = "Bea",
			site = "ZonePetVet",
			unlock = { story = 3, level = 10 }, -- after Act 1's third mission
			villain = { name = "THE KENNEL KING", title = "LORD OF THE SHOW RING" },
			reward = { share = 3, title = "Pack Leader" },
			blurb = {
				hero = "Pets are going missing all over the Suburbs, and the ones that come home tick.",
				villain = "Someone's stealing the Suburbs' pets and winning prize money with them. Take the prizes.",
			},
			lines = {
				offer = {
					hero = "Twelve pets gone this week, and the ones that came back home TICK. Help me find the real ones?",
					villain = "Somebody's winning every pet show with stolen pets. That's a lot of prize money. Want in?",
				},
				resume = {
					hero = "The waiting room's full of worried owners. Let's go.",
					villain = "The show van leaves at dawn. Let's go.",
				},
				done = {
					hero = "Every pet's home, every copy's scrap, and my waiting room is full of happy tails. Thank you.",
					villain = "His prizes are yours and the pets are home. I'll pretend I never saw you. Deal?",
				},
			},
			steps = {
				-- 1. Dr. Bea at Pawprint Vets
				{
					hero = { kind = "talk", text = "Meet Dr. Bea at Pawprint Vets" },
					villain = { kind = "talk", text = "Get Dr. Bea's tip at Pawprint Vets" },
					at = "ZonePetVet",
					lines = {
						{
							who = "Bea",
							hero = "A dog came in today for a check-up. No heartbeat, just a tick-tock. That's not Biscuit.",
							villain = "Stolen pets keep turning up at fancy pet shows with new names and gold rosettes.",
						},
						{
							who = "patch",
							hero = "Bots with nets are grabbing pets in the park right now! Go!",
							villain = "The pet-nappers' van is parked round the corner, and it's full of cages. Go!",
						},
					},
				},
				-- 2. The net bots / the cages
				{
					hero = {
						kind = "fight",
						home = true,
						squads = { { "BurglarBot", 3 }, { "SparkDrone", 1 } },
						text = "Scrap the net bots and free the pets",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "BurglarBot", 2 },
						text = "Grab the show papers from three cages on the van",
					},
					at = "ZonePetVet",
					lines = {
						{
							who = "kennelking",
							text = "Mongrels, every one. Never mind. With a good grooming, they'll all be champions. MY champions.",
						},
					},
				},
				-- 3. A lost girl on a roof / the courier
				{
					hero = {
						kind = "carry",
						range = { 60, 140 },
						text = "Fly Maya down from the roof she climbed to find her cat",
					},
					villain = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Catch the courier bot carrying the show entry list",
					},
					at = "ZonePetVet",
					lines = {
						{
							who = "Bea",
							hero = "Little Maya climbed onto a roof calling for her cat, and now she's too scared to move! Get her down!",
							villain = "That bot carries the entry list for every big show. See who's entering the stolen pets. Catch it!",
						},
					},
				},
				-- 4. The twist: clockwork copies
				{
					hero = {
						kind = "photo",
						count = 3,
						range = { 30, 120 },
						text = "Photograph the wind-up keys on the pets that came home",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Sell the entry list to a fence in town",
					},
					at = "ZonePetVet",
					scene = "cityWatch",
					lines = {
						{
							who = "patch",
							hero = "They're clockwork copies with wind-up keys! The real pets were swapped, and they're all entered in Gideon Pike's shows!",
							villain = "Every stolen pet on that list is entered under one owner: Gideon Pike, the Kennel King!",
						},
						{
							who = "Bea",
							hero = "Gideon Pike? He's won every pet show in the country! With other people's pets, all along!",
							villain = "Gideon Pike! Best in Show forty years running, and not one of those pets was ever his!",
						},
					},
				},
				-- 5. Guard the clinic / hold the vault roof
				{
					hero = {
						kind = "hold",
						seconds = 20,
						radius = 12,
						text = "Guard Bea's clinic while she scans the clockwork copies",
					},
					villain = {
						kind = "hold",
						seconds = 20,
						radius = 10,
						high = true,
						text = "Hold the roof while your crew empties his prize vault",
					},
					at = "ZonePetVet",
					lines = {
						{
							who = "kennelking",
							hero = "Hands OFF my champions! Do you know how long it takes to groom a poodle?",
							villain = "My prize money! Forty years of rosettes! Put it BACK!",
						},
					},
				},
				-- 6. The groomer / the trophies
				{
					hero = {
						kind = "find",
						range = { 40, 140 },
						witness = true,
						text = "Find the groomer who saw the pets being swapped",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "ShieldBearer", 1 },
						text = "Steal the Kennel King's three gold trophies",
					},
					at = "ZonePetVet",
					lines = {
						{
							who = "patch",
							hero = "A groomer quit his kennels this morning. He saw the swaps. Find him!",
							villain = "His three gold trophies are on show round the Suburbs. Solid gold. Grab every one.",
						},
					},
				},
				-- 7. City Hall / the getaway
				{
					hero = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Take the photos and the groomer's word to City Hall",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Outrun his drones to your buyer with the trophies",
					},
					at = "ZonePetVet",
					lines = {
						{
							who = "lodestar",
							hero = "City Hall has freed every pet in his kennels. But he's in a show-ring rig in the Suburbs, and he's coming.",
							villain = "The trophies are sold and his kennels are shut. He's in a show-ring rig in the Suburbs, out for you.",
						},
					},
				},
				-- 8. The finale: the Kennel King in the Suburbs
				{
					hero = {
						kind = "finale",
						enemy = "Captain",
						dress = "KennelKing",
						hpMult = 14,
						adds = { { "BurglarBot", 3 }, { "ShieldBearer", 1 } },
						range = { 40, 120 },
						text = "Stop the Kennel King before he steals every pet in town",
						villainText = "Topple the Kennel King and take his crown",
					},
					villain = "same",
					at = "ZonePetVet",
					lines = {
						{
							who = "kennelking",
							hero = "SIT! STAY! Lose! You'll be the best-groomed hero I ever flattened!",
							villain = "Thieves in MY show ring? Disqualified! The judge's decision is FINAL!",
						},
					},
				},
			},
		},
		-- 2026-11-23 (Lane B, Everything Left 54: a third Coast chain): The Gull Raids. Robot gulls raid the coast:
		-- fish off the stalls, chips out of hands, wallets off the piers, and every evening the whole flock flies off
		-- the same way. Mags at Gannet Pier is fed up. The twist lands at step 4: the gulls carry the badge of the
		-- old Crump's Cliff Aviary, and Lionel Crump, the bird-show man the city shut down, is building a robot
		-- flock to take the whole coast for his "Gull Kingdom". The Vigil save the coast's stalls and the
		-- stranded, guard Mags' boats and take the proof to the city; the Dread Syndicate grab the dropped loot,
		-- rob the aviary and sell his golden eggs. Both face the Gull King in his flying rig on the coast.
		{
			id = "GullRaids",
			bit = 42,
			name = "The Gull Raids",
			layer = "district",
			district = "Coast",
			giver = "Mags",
			site = "ZoneGannet",
			unlock = { story = 3, level = 21 }, -- after Act 1's third mission, past the coast's level floor
			villain = { name = "THE GULL KING", title = "LORD OF THE FLOCK" },
			reward = { share = 3, title = "Gull Chaser" },
			blurb = {
				hero = "Robot gulls raid the coast's stalls and piers, then fly off the same way every evening.",
				villain = "Robot gulls snatch wallets all along the coast. Their loot pile must be huge. Take it.",
			},
			lines = {
				offer = {
					hero = "Robot gulls took every fish off my stall, love, and three phones off the pier. Help me?",
					villain = "Those robot gulls drop half of what they steal. Somebody's sitting on the other half. Want it?",
				},
				resume = {
					hero = "The boats are coming in and the gulls are circling. Let's go.",
					villain = "The flock flies home at sunset. Let's go.",
				},
				done = {
					hero = "Not a gull in the sky but the real ones, and my stall's full again. Fish supper's on me, love.",
					villain = "His eggs are sold and his flock's scrap. Now leave my stall be, and we're square.",
				},
			},
			steps = {
				-- 1. Mags at Gannet Pier
				{
					hero = { kind = "talk", text = "Meet Mags the fishmonger on Gannet Pier" },
					villain = { kind = "talk", text = "Get Mags the fishmonger's tip on Gannet Pier" },
					at = "ZoneGannet",
					lines = {
						{
							who = "Mags",
							hero = "Metal gulls, love! They don't squawk, they BEEP. And every evening they fly off the same way.",
							villain = "The gulls drop wallets all over the sand when they're full. Pickings for anyone quick.",
						},
						{
							who = "patch",
							hero = "The flock's raiding the pier right now! Scrap them before they clean the place out!",
							villain = "The flock's raiding the pier, and they're dropping loot all over the beach. Go!",
						},
					},
				},
				-- 2. The raiding flock / the dropped loot
				{
					hero = {
						kind = "fight",
						home = true,
						squads = { { "SparkDrone", 4 }, { "BurglarBot", 1 } },
						text = "Scrap the robot gulls raiding the pier",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "SparkDrone", 2 },
						text = "Grab three wallets the gulls dropped",
					},
					at = "ZoneGannet",
					lines = {
						{
							who = "gullking",
							text = "Fly, my beauties! Every chip, every fish, every shiny thing! The coast belongs to the FLOCK!",
						},
					},
				},
				-- 3. The ice-cream man on the roof / the courier
				{
					hero = {
						kind = "carry",
						range = { 60, 140 },
						text = "Fly the ice-cream man the gulls chased off the roof",
					},
					villain = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Catch the courier bot carrying the flock's loot list",
					},
					at = "ZoneGannet",
					lines = {
						{
							who = "Mags",
							hero = "The gulls chased Dino the ice-cream man up onto a roof, and now he's stuck! Get him down!",
							villain = "That bot keeps the flock's loot list. Catch it and you know where it all goes.",
						},
					},
				},
				-- 4. The twist: Crump's Cliff Aviary
				{
					hero = {
						kind = "photo",
						count = 3,
						range = { 30, 120 },
						text = "Photograph the badges under the gulls' wings",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Sell the loot list to a fence in town",
					},
					at = "ZoneGannet",
					scene = "cityWatch",
					lines = {
						{
							who = "patch",
							hero = "Every gull wears the badge of Crump's Cliff Aviary! The bird show the city shut down years ago!",
							villain = "The loot list says it all goes to Crump's Cliff Aviary. Lionel Crump's old bird show!",
						},
						{
							who = "Mags",
							hero = "Lionel Crump! He swore the coast would be his Gull Kingdom one day. He's building his own flock!",
							villain = "Lionel Crump? The bird man? Then the loot pile's up at his old aviary. Every last coin of it!",
						},
					},
				},
				-- 5. Guard the boats / hold the cliff
				{
					hero = {
						kind = "hold",
						seconds = 20,
						radius = 12,
						text = "Guard Mags' stall while the fishing boats unload",
					},
					villain = {
						kind = "hold",
						seconds = 20,
						radius = 10,
						high = true,
						text = "Hold the roof while your crew empties the aviary's loot pile",
					},
					at = "ZoneGannet",
					lines = {
						{
							who = "gullking",
							hero = "Shoo! SHOO! That's my flock's supper, you overgrown pigeon!",
							villain = "My pile! My lovely shiny pile! The flock worked HARD for that!",
						},
					},
				},
				-- 6. The keeper / the golden eggs
				{
					hero = {
						kind = "find",
						range = { 40, 140 },
						witness = true,
						text = "Find the keeper who quit Crump's aviary",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "ShieldBearer", 1 },
						text = "Steal the Gull King's three golden eggs",
					},
					at = "ZoneGannet",
					lines = {
						{
							who = "patch",
							hero = "A keeper ran from the aviary this morning. She knows how the flock works. Find her!",
							villain = "He keeps three solid gold eggs from his old show. Collectors would pay a fortune.",
						},
					},
				},
				-- 7. City Hall / the getaway
				{
					hero = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Take the photos and the keeper's word to City Hall",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Outrun his flock to your buyer with the golden eggs",
					},
					at = "ZoneGannet",
					lines = {
						{
							who = "lodestar",
							hero = "City Hall has shut the aviary for good. But Crump's in a flying rig over the coast, and he's coming.",
							villain = "The eggs are sold and his aviary's shut. He's in a flying rig over the coast, out for you.",
						},
					},
				},
				-- 8. The finale: the Gull King on the coast
				{
					hero = {
						kind = "finale",
						enemy = "Interceptor",
						dress = "GullKing",
						hpMult = 62,
						adds = { { "SparkDrone", 3 }, { "ShieldBearer", 1 } },
						range = { 40, 120 },
						text = "Stop the Gull King before his flock takes the coast",
						villainText = "Topple the Gull King and take his crown",
					},
					villain = "same",
					at = "ZoneGannet",
					lines = {
						{
							who = "gullking",
							hero = "All hail the Gull King! My flock will peck you to pieces, hero! Metaphorically!",
							villain = "Egg thieves! The flock never forgets! Neither do I!",
						},
					},
				},
			},
		},
		-- 2026-11-23 (Lane B, Everything Left 54: a third Farmland chain): The Crop Circles. Crop circles appear in
		-- the Farmland's wheat every night, lights hum over the fields and the cows hide in the barns. Half the
		-- valley packs up and leaves. Farmer Clem won't budge. The twist lands at step 4: the "UFOs" are camera
		-- drones, and the invasion is a hoax staged by Barnaby Glimmer, host of the TV show "They're Here!", for
		-- the biggest live finale in TV history. The Vigil calm the valley, guard Clem's barn and take the proof
		-- to the city; the Dread Syndicate loot the empty farmhouses, rob his trailer and sell his props. Both face
		-- the Saucerman in his flying saucer rig over the fields.
		{
			id = "CropCircles",
			bit = 43,
			name = "The Crop Circles",
			layer = "district",
			district = "Farmland",
			giver = "Clem",
			site = "ZoneThistle",
			unlock = { story = 3, level = 13 }, -- after Act 1's third mission, past the Farmland's level floor
			villain = { name = "THE SAUCERMAN", title = "STAR OF THEY'RE HERE" },
			reward = { share = 3, title = "UFO Spotter" },
			blurb = {
				hero = "Crop circles every night, lights over the fields, and the whole valley is packing up.",
				villain = "The valley thinks aliens are coming, and the farmhouses stand empty. Help yourself.",
			},
			lines = {
				offer = {
					hero = "Lights in the sky, circles in my wheat, and my cows won't leave the barn. Help me, friend?",
					villain = "Half the valley ran from the lights. Empty farmhouses, full of stuff. Want in?",
				},
				resume = {
					hero = "The lights are back over the fields. Let's go.",
					villain = "The valley's dark and empty tonight. Let's go.",
				},
				done = {
					hero = "No more lights, the neighbours are coming home, and the cows are out in the sun. Thank you, friend.",
					villain = "His show's cancelled and his props are yours. Now leave my farm be, and we're square.",
				},
			},
			steps = {
				-- 1. Farmer Clem at Thistledown Farm
				{
					hero = { kind = "talk", text = "Meet Farmer Clem at Thistledown Farm" },
					villain = { kind = "talk", text = "Get Farmer Clem's tip at Thistledown Farm" },
					at = "ZoneThistle",
					lines = {
						{
							who = "Clem",
							hero = "Every night, a new circle in my wheat and lights humming overhead. Half my neighbours have run off.",
							villain = "Folks are fleeing the farms since the lights started. Empty houses, doors wide open.",
						},
						{
							who = "patch",
							hero = "Lights over the fields right now, and robots flattening the wheat! Go!",
							villain = "The lights are up and the farmhouses are empty. Now's your chance. Go!",
						},
					},
				},
				-- 2. The wheat flatteners / the empty farmhouses
				{
					hero = {
						kind = "fight",
						home = true,
						squads = { { "SparkDrone", 3 }, { "BruteBot", 1 } },
						text = "Scrap the robots flattening the wheat",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "BurglarBot", 2 },
						text = "Grab the valuables from three empty farmhouses",
					},
					at = "ZoneThistle",
					lines = {
						{
							who = "saucerman",
							text = "People of Earth! Your farms are OURS! Ahem. Was that scary enough? Do it again, louder.",
						},
					},
				},
				-- 3. The farm lad on the barn roof / the courier
				{
					hero = {
						kind = "carry",
						range = { 60, 140 },
						text = "Fly the farm lad down from the barn roof",
					},
					villain = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Catch the courier bot carrying the invasion's script",
					},
					at = "ZoneThistle",
					lines = {
						{
							who = "Clem",
							hero = "Young Ollie climbed onto the barn roof to film the lights, and now he's stuck! Get him down!",
							villain = "That bot's carrying pages of some script. Aliens don't need scripts. Catch it!",
						},
					},
				},
				-- 4. The twist: a TV hoax
				{
					hero = {
						kind = "photo",
						count = 3,
						range = { 30, 120 },
						text = "Photograph the camera lenses on the UFOs",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Sell the script to a rival TV station in town",
					},
					at = "ZoneThistle",
					scene = "cityWatch",
					lines = {
						{
							who = "patch",
							hero = "Those UFOs are camera drones, all from one TV crew! The whole invasion is a hoax!",
							villain = "The script's for They're Here, Barnaby Glimmer's alien show. The invasion is staged!",
						},
						{
							who = "Clem",
							hero = "Barnaby Glimmer? That TV fella? He's scaring my whole valley half to death for his ratings!",
							villain = "Glimmer! Then the money for his big finale is sitting in his trailer up the road.",
						},
					},
				},
				-- 5. Guard the barn / hold the trailer roof
				{
					hero = {
						kind = "hold",
						seconds = 20,
						radius = 12,
						text = "Guard Clem's barn while the cows are led out",
					},
					villain = {
						kind = "hold",
						seconds = 20,
						radius = 10,
						high = true,
						text = "Hold the roof while your crew empties Glimmer's trailer",
					},
					at = "ZoneThistle",
					lines = {
						{
							who = "saucerman",
							hero = "You're RUINING my shot! Somebody get that hero out of frame!",
							villain = "My finale budget! That was for the giant mothership!",
						},
					},
				},
				-- 6. The stagehand / the props
				{
					hero = {
						kind = "find",
						range = { 40, 140 },
						witness = true,
						text = "Find the stagehand who quit Glimmer's crew",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "ShieldBearer", 1 },
						text = "Steal the three alien costumes from his set",
					},
					at = "ZoneThistle",
					lines = {
						{
							who = "patch",
							hero = "A stagehand walked off Glimmer's set this morning. He saw the whole hoax. Find him!",
							villain = "His alien costumes are worth a fortune to collectors. Three of them. Grab every one.",
						},
					},
				},
				-- 7. City Hall / the getaway
				{
					hero = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Take the photos and the stagehand's word to City Hall",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Outrun his camera drones to your buyer with the costumes",
					},
					at = "ZoneThistle",
					lines = {
						{
							who = "lodestar",
							hero = "City Hall has pulled his show. But Glimmer's in a saucer rig over the fields, and he's going live anyway.",
							villain = "The costumes are sold and his show's pulled. He's in a saucer rig over the fields, out for you.",
						},
					},
				},
				-- 8. The finale: the Saucerman over the fields
				{
					hero = {
						kind = "finale",
						enemy = "Interceptor",
						dress = "Saucerman",
						hpMult = 50,
						adds = { { "SparkDrone", 3 }, { "ShieldBearer", 1 } },
						range = { 40, 120 },
						text = "Stop the Saucerman before he scares off the valley",
						villainText = "Topple the Saucerman and steal his show",
					},
					villain = "same",
					at = "ZoneThistle",
					lines = {
						{
							who = "saucerman",
							hero = "Live from Earth! Tonight the aliens WIN, and the ratings go through the ROOF!",
							villain = "Thieves on my set? CUT! Security, beam them UP!",
						},
					},
				},
			},
		},
		-- 2026-11-23 (Lane B, Everything Left 54: a third Old Quarry chain): The Big Dig. Rory's museum crew finds a
		-- whole T-rex in the Old Quarry's wall. Then the dino bots come at night, stomping and roaring, and the
		-- crew runs. Rory stays. The twist lands at step 4: every dino bot carries the stamp of Shale Antiquities.
		-- Professor Cordelia Shale, Rory's old teacher, sells museum fossils to private collectors and wants the
		-- T-rex for herself. The Vigil save the diggers, guard the T-rex and take the proof to the city; the Dread
		-- Syndicate grab the fossil crates, rob her amber vault and sell her buyers' list. Both face the Fossil
		-- Queen in her digging rig on the quarry floor.
		{
			id = "BigDig",
			bit = 44,
			name = "The Big Dig",
			layer = "district",
			district = "OldQuarry",
			giver = "Rory",
			site = "ZoneDigCamp",
			unlock = { story = 3, level = 23 }, -- after Act 1's third mission, past the Old Quarry's level floor
			villain = { name = "THE FOSSIL QUEEN", title = "QUEEN OF THE DIG" },
			reward = { share = 3, title = "Fossil Finder" },
			blurb = {
				hero = "A T-rex turned up in the Old Quarry, and now dino bots stomp the dig every night.",
				villain = "There's a T-rex in the Old Quarry, worth millions to collectors. Someone's already trying.",
			},
			lines = {
				offer = {
					hero = "We found a whole T-rex! Then the dino bots came, and the crew ran. Help me save the dig?",
					villain = "Somebody wants our T-rex badly. Collectors pay millions for one. Want to know who?",
				},
				resume = {
					hero = "The T-rex is still in the wall. Let's go.",
					villain = "Her crates move at dawn. Let's go.",
				},
				done = {
					hero = "The T-rex is going to the museum, and it'll have your name on the plaque. Thank you!",
					villain = "Her amber's yours and her buyers are gone. Leave the T-rex for the museum, deal?",
				},
			},
			steps = {
				-- 1. Rory at the dig camp
				{
					hero = { kind = "talk", text = "Meet Rory at the dig camp in the Old Quarry" },
					villain = { kind = "talk", text = "Get Rory's tip at the dig camp in the Old Quarry" },
					at = "ZoneDigCamp",
					lines = {
						{
							who = "Rory",
							hero = "A whole T-rex, right there in the wall! Then the dino bots came, roaring, and everyone ran.",
							villain = "Every night the dino bots come, and every morning another crate of fossils is gone.",
						},
						{
							who = "patch",
							hero = "Dino bots are stomping through the dig right now! Go!",
							villain = "Fossil crates are stacked by the dig, and the guards just ran off. Go!",
						},
					},
				},
				-- 2. The dino bots / the fossil crates
				{
					hero = {
						kind = "fight",
						home = true,
						squads = { { "BruteBot", 2 }, { "BurglarBot", 2 } },
						text = "Scrap the dino bots stomping through the dig",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "BurglarBot", 2 },
						text = "Grab three crates of fossils from the dig",
					},
					at = "ZoneDigCamp",
					lines = {
						{
							who = "fossilqueen",
							text = "Shoo, little diggers. Fossils belong to people who can AFFORD them.",
						},
					},
				},
				-- 3. A digger on the ledge / the courier
				{
					hero = {
						kind = "carry",
						range = { 60, 140 },
						text = "Fly a trapped digger down from the quarry ledge",
					},
					villain = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Catch the courier bot carrying the buyers' list",
					},
					at = "ZoneDigCamp",
					lines = {
						{
							who = "Rory",
							hero = "Doctor Lin ran up onto a ledge to get away from the bots, and now she can't get down!",
							villain = "That bot carries a list of who's buying the fossils. Catch it and you'll know who's selling.",
						},
					},
				},
				-- 4. The twist: Shale Antiquities
				{
					hero = {
						kind = "photo",
						count = 3,
						range = { 30, 120 },
						text = "Photograph the stamps on the dino bots",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Sell the buyers' list to a fence in town",
					},
					at = "ZoneDigCamp",
					scene = "cityWatch",
					lines = {
						{
							who = "patch",
							hero = "Every dino bot carries the stamp of Shale Antiquities! Professor Cordelia Shale built them!",
							villain = "Every buyer on that list buys from Shale Antiquities. Professor Cordelia Shale's secret shop!",
						},
						{
							who = "Rory",
							hero = "Professor Shale? She was my teacher! She wants our T-rex for her private collectors!",
							villain = "Shale! Then her amber vault must be somewhere near this quarry.",
						},
					},
				},
				-- 5. Guard the T-rex / hold the ledge
				{
					hero = {
						kind = "hold",
						seconds = 20,
						radius = 12,
						text = "Guard the T-rex while the museum crew packs it",
					},
					villain = {
						kind = "hold",
						seconds = 20,
						radius = 10,
						high = true,
						text = "Hold the ledge while your crew empties Shale's amber vault",
					},
					at = "ZoneDigCamp",
					lines = {
						{
							who = "fossilqueen",
							hero = "That T-rex is MINE! I've waited my whole career for it!",
							villain = "My amber! Do you know how old that is? OLDER THAN YOU!",
						},
					},
				},
				-- 6. The night digger / the amber jewels
				{
					hero = {
						kind = "find",
						range = { 40, 140 },
						witness = true,
						text = "Find the digger who saw Shale's crew at night",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "ShieldBearer", 1 },
						text = "Steal the Fossil Queen's three amber jewels",
					},
					at = "ZoneDigCamp",
					lines = {
						{
							who = "patch",
							hero = "A night digger saw Shale's crew load the bots. He's hiding near the quarry. Find him!",
							villain = "Her three biggest amber jewels are hidden round the quarry. Priceless. Grab every one.",
						},
					},
				},
				-- 7. City Hall / the getaway
				{
					hero = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Take the photos and the digger's word to City Hall",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Outrun her drones to your buyer with the amber",
					},
					at = "ZoneDigCamp",
					lines = {
						{
							who = "lodestar",
							hero = "City Hall has shut Shale Antiquities down. But she's in a digging rig in the quarry, and she's coming.",
							villain = "The amber's sold and her shop's shut. She's in a digging rig in the quarry, out for you.",
						},
					},
				},
				-- 8. The finale: the Fossil Queen on the quarry floor
				{
					hero = {
						kind = "finale",
						enemy = "Grappler",
						dress = "FossilQueen",
						hpMult = 19,
						adds = { { "BruteBot", 2 }, { "ShieldBearer", 1 } },
						range = { 40, 120 },
						text = "Stop the Fossil Queen before she digs up the T-rex",
						villainText = "Topple the Fossil Queen and take her amber",
					},
					villain = "same",
					at = "ZoneDigCamp",
					lines = {
						{
							who = "fossilqueen",
							hero = "I'll bury you so deep they'll dig you up in a million years!",
							villain = "Thieves! You'll be the next fossil in my collection!",
						},
					},
				},
			},
		},
		-- 2026-11-23 (Lane B, Everything Left 54: a third Underwater chain): The Glow Reef. Every night another patch
		-- of the shelf's glowing coral goes dark, broken off and carried away, and the fish that live in it are
		-- left with nowhere to hide. Coralie, who keeps the reef, has seen lights moving down there. The twist lands
		-- at step 4: the lights are robot lures, and the coral turns up in Uptown shop windows as Gill's
		-- Glowstone Lamps. Ignatius Gill, the lamp tycoon, is stripping the reef to light the city's richest homes.
		-- The Vigil save the divers, replant the coral and take the proof to the coast guard; the Dread Syndicate
		-- grab the coral crates, rob his warehouse and sell his lamp secret. Both face the Angler in his deep-sea
		-- rig on the shelf.
		{
			id = "GlowReef",
			bit = 45,
			name = "The Glow Reef",
			layer = "district",
			district = "Underwater",
			giver = "Coralie",
			site = "ZoneGlowReef",
			unlock = { story = 3, level = 15 }, -- after Act 1's third mission, past the Coral Shelf's floor
			villain = { name = "THE ANGLER", title = "LORD OF THE LURE" },
			reward = { share = 3, title = "Reef Keeper" },
			blurb = {
				hero = "The shelf's glowing coral goes dark one patch a night, and strange lights move down there.",
				villain = "Someone is harvesting the shelf's glowing coral. It sells for a fortune in Uptown.",
			},
			lines = {
				offer = {
					hero = "Every night another patch of my glow coral goes dark. Lights down there, too. Help me save the reef?",
					villain = "Glow coral sells for a fortune up top, and someone's harvesting it by the crate. Want in?",
				},
				resume = {
					hero = "The lights are moving on the reef again. Let's go.",
					villain = "His crates leave the shelf at dawn. Let's go.",
				},
				done = {
					hero = "The reef's glowing again, and the fish are coming home. You'd make a fine reef keeper.",
					villain = "His lamps are off the shelves and his warehouse is yours. Leave my reef alone, deal?",
				},
			},
			steps = {
				-- 1. Coralie at the Glow Reef
				{
					hero = { kind = "talk", text = "Meet Coralie the reef keeper at the Glow Reef" },
					villain = { kind = "talk", text = "Get Coralie the reef keeper's tip at the Glow Reef" },
					lines = {
						{
							who = "Coralie",
							hero = "Glow coral takes a hundred years to grow. Someone's breaking it off by the crate, every night.",
							villain = "Somebody breaks off the glow coral every night and swims it up in crates. Worth a fortune.",
						},
						{
							who = "patch",
							hero = "Robots are breaking off coral on the reef right now! Drive them off!",
							villain = "Crates of glow coral are stacked on the shelf, and the robots are busy. Go!",
						},
					},
				},
				-- 2. The coral breakers / the crates
				{
					hero = {
						kind = "fight",
						squads = { { "Diver", 4 }, { "Anchor", 1 } },
						range = { 60, 150 },
						text = "Drive the coral breakers off the reef",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 60, 180 },
						guards = { "Diver", 2 },
						text = "Grab three crates of glow coral",
					},
					lines = {
						{
							who = "angler",
							text = "Such a lovely glow. Wasted on fish. It belongs in a penthouse, at five thousand a lamp.",
						},
					},
				},
				-- 3. A diver in the dark / the courier
				{
					hero = {
						kind = "carry",
						range = { 60, 140 },
						text = "Swim a lost reef diver up to the surface",
					},
					villain = {
						kind = "chase",
						enemy = "Diver",
						hops = 5,
						speed = 20,
						text = "Catch the courier sub carrying the buyers' orders",
					},
					lines = {
						{
							who = "Coralie",
							hero = "Nico went down to film the lights, and now his torch is out and he's lost! Get him up!",
							villain = "That little sub carries the orders for the coral. Catch it and see who's buying.",
						},
					},
				},
				-- 4. The twist: Gill's Glowstone Lamps
				{
					hero = {
						kind = "find",
						range = { 60, 160 },
						witness = true,
						text = "Find the deckhand who saw where the crates go",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Sell the coral orders to a fence in town",
					},
					scene = "cityWatch",
					lines = {
						{
							who = "patch",
							hero = "The crates go straight to Gill's Glowstone Lamps! The lights down there are his robot lures!",
							villain = "Every order is signed Ignatius Gill. His Glowstone Lamps are made of stolen reef!",
						},
						{
							who = "Coralie",
							hero = "Glowstone Lamps? They're in every Uptown window! He's stripping my reef to light rich people's homes!",
							villain = "Gill! Then his lamp warehouse is full of my reef, and his vault's full of the money.",
						},
					},
				},
				-- 5. Replant the coral / hold the warehouse dock
				{
					hero = {
						kind = "hold",
						seconds = 20,
						radius = 12,
						text = "Guard Coralie while she replants the broken coral",
					},
					villain = {
						kind = "hold",
						seconds = 20,
						radius = 10,
						text = "Hold his loading dock while your crew loots it",
					},
					lines = {
						{
							who = "angler",
							hero = "Put that coral DOWN! That's a whole lamp you're planting!",
							villain = "My stock! Do you know what a glow lamp sells for UPTOWN?",
						},
					},
				},
				-- 6. The lures / the lamp recipe
				{
					hero = {
						kind = "fight",
						squads = { { "Diver", 3 }, { "TorpedoSentry", 2 } },
						range = { 60, 150 },
						text = "Smash the robot lures circling the reef",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 60, 180 },
						guards = { "Anchor", 1 },
						text = "Steal the three pages of his lamp recipe",
					},
					lines = {
						{
							who = "patch",
							hero = "His lures are drawing the fish out to be caught. Smash every one!",
							villain = "His lamp recipe is split across three lockers. Whoever owns it owns the trade.",
						},
					},
				},
				-- 7. The coast guard / the getaway
				{
					hero = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Take the deckhand's word to the coast guard",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Outswim his sentries to your buyer with the recipe",
					},
					lines = {
						{
							who = "lodestar",
							hero = "The coast guard has shut his lamp shops. But Gill's in a deep-sea rig on the reef, and he's furious.",
							villain = "The recipe's sold and his shops are shut. He's in a deep-sea rig on the reef, out for you.",
						},
					},
				},
				-- 8. The finale: the Angler on the shelf
				{
					hero = {
						kind = "finale",
						enemy = "Anchor",
						dress = "Angler",
						hpMult = 9,
						adds = { { "Diver", 3 } },
						range = { 40, 100 },
						text = "Stop the Angler before he strips the reef bare",
						villainText = "Topple the Angler and take his glow",
					},
					villain = "same",
					lines = {
						{
							who = "angler",
							hero = "Follow the pretty light, little hero. Closer. CLOSER. Gotcha!",
							villain = "Thieves in MY water? I'll reel you in and mount you on the wall!",
						},
					},
				},
			},
		},
		-- 2026-11-23 (Lane B, Everything Left 54: Uptown's third district chain): The Forgeries. Thieves hit the
		-- Halloway Gallery every week, but nothing is ever missing: every painting is still on the wall. Odile, who
		-- guides the tours, swears the paint smells wet. The twist lands at step 4: the thieves don't take, they
		-- swap. Celeste Moreau, the famous painter the gallery pays to restore its masterpieces, hangs her copies
		-- and sells the real ones abroad. The Vigil save the guards, get the real paintings back and take the proof
		-- to the city; the Dread Syndicate grab the real canvases, rob her studio and sell her buyers' list. Both
		-- face the Forger and her painted robots in the gallery.
		{
			id = "Forgeries",
			bit = 46,
			name = "The Forgeries",
			layer = "district",
			district = "Uptown",
			giver = "Odile",
			site = "ZoneGallery",
			unlock = { story = 3, level = 11 }, -- after Act 1's third mission
			villain = { name = "THE FORGER", title = "QUEEN OF COPIES" },
			reward = { share = 3, title = "Art Detective" },
			blurb = {
				hero = "Thieves break into the Halloway Gallery every week, and yet nothing is ever missing.",
				villain = "Robots raid an Uptown gallery every week and leave every painting. Someone knows why.",
			},
			lines = {
				offer = {
					hero = "We get robbed every week, and every painting is still on the wall. Can you work out why?",
					villain = "Robots raid my gallery and take nothing. Nobody steals nothing. Want to find the trick?",
				},
				resume = {
					hero = "The paintings are still on the walls. Let's go.",
					villain = "Her canvases ship at dawn. Let's go.",
				},
				done = {
					hero = "The real paintings are home, and they've hung your picture by the door. Thank you!",
					villain = "Her studio's yours and her buyers are gone. Leave my walls alone now, deal?",
				},
			},
			steps = {
				-- 1. Odile at the gallery
				{
					hero = { kind = "talk", text = "Meet Odile the guide at the Halloway Gallery" },
					villain = { kind = "talk", text = "Get Odile the guide's tip at the Halloway Gallery" },
					at = "ZoneGallery",
					lines = {
						{
							who = "Odile",
							hero = "Every week the alarms go off, and every painting is still there. But the paint smells wet!",
							villain = "Robots break in every week, and nothing's ever gone. Nobody breaks in for nothing.",
						},
						{
							who = "patch",
							hero = "The alarms are going off at the gallery right now! Robots inside!",
							villain = "Crates marked FRAGILE are stacked at the gallery's back door. Go!",
						},
					},
				},
				-- 2. The gallery robots / the crates
				{
					hero = {
						kind = "fight",
						home = true,
						squads = { { "BurglarBot", 3 }, { "SneakBot", 1 } },
						text = "Scrap the robots sneaking through the gallery",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "SparkDrone", 2 },
						text = "Grab three crates from the gallery's back door",
					},
					at = "ZoneGallery",
					lines = {
						{
							who = "forger",
							text = "Careful with the frames, darlings. Nobody must ever know anything changed.",
						},
					},
				},
				-- 3. A guard on the roof / the courier
				{
					hero = {
						kind = "carry",
						range = { 60, 140 },
						text = "Fly a trapped night guard down from the roof",
					},
					villain = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Catch the courier bot carrying the shipping papers",
					},
					at = "ZoneGallery",
					lines = {
						{
							who = "Odile",
							hero = "Mr. Abara chased a robot up to the roof, and now the hatch has locked behind him!",
							villain = "That bot carries the shipping papers. Catch it and see where the crates go.",
						},
					},
				},
				-- 4. The twist: the swaps
				{
					hero = {
						kind = "photo",
						count = 3,
						range = { 30, 120 },
						text = "Photograph the wet paint on three paintings",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Sell the shipping papers to a fence in town",
					},
					at = "ZoneGallery",
					scene = "cityWatch",
					lines = {
						{
							who = "patch",
							hero = "They're not stealing, they're SWAPPING! Every painting on the wall is a fresh copy!",
							villain = "The crates hold the REAL paintings! Signed off by Celeste Moreau, the gallery's restorer!",
						},
						{
							who = "Odile",
							hero = "Celeste Moreau? The gallery pays her to restore the paintings! She's copying them instead!",
							villain = "Moreau! Then her studio's full of real masterpieces, and she's selling them abroad.",
						},
					},
				},
				-- 5. Guard the gallery / hold the studio roof
				{
					hero = {
						kind = "hold",
						seconds = 20,
						radius = 12,
						text = "Guard the gallery while Odile checks every frame",
					},
					villain = {
						kind = "hold",
						seconds = 20,
						radius = 10,
						high = true,
						text = "Hold the roof while your crew empties her studio",
					},
					at = "ZoneGallery",
					lines = {
						{
							who = "forger",
							hero = "Don't touch those frames! My copies are BETTER than the real thing!",
							villain = "My studio! Do you know what one of those canvases is worth? EVERYTHING!",
						},
					},
				},
				-- 6. The night guard / the masterpieces
				{
					hero = {
						kind = "find",
						range = { 40, 140 },
						witness = true,
						text = "Find the night guard who saw the crates swapped",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "ShieldBearer", 1 },
						text = "Steal the Forger's three real masterpieces",
					},
					at = "ZoneGallery",
					lines = {
						{
							who = "patch",
							hero = "A night guard saw the crates swapped and ran. He's hiding near the gallery. Find him!",
							villain = "Her three best real paintings are hidden round the gallery. Priceless. Grab every one.",
						},
					},
				},
				-- 7. City Hall / the getaway
				{
					hero = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Take the photos and the guard's word to City Hall",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Outrun her drones to your buyer with the paintings",
					},
					at = "ZoneGallery",
					lines = {
						{
							who = "lodestar",
							hero = "City Hall has the real paintings back. But Moreau's in the gallery, and her copies are moving.",
							villain = "The paintings are sold and her studio's bare. She's in the gallery, and she's out for you.",
						},
					},
				},
				-- 8. The finale: the Forger in the gallery
				{
					hero = {
						kind = "finale",
						enemy = "Captain",
						dress = "Forger",
						hpMult = 15,
						adds = { { "BurglarBot", 3 }, { "ShieldBearer", 1 } },
						range = { 40, 120 },
						text = "Stop the Forger before she paints over the city",
						villainText = "Topple the Forger and take her studio",
					},
					villain = "same",
					at = "ZoneGallery",
					lines = {
						{
							who = "forger",
							hero = "Hold still, darling. I'll paint you as a hero, and hang the copy where you stood!",
							villain = "Thieves! I'll paint you into a corner and frame you forever!",
						},
					},
				},
			},
		},
		-- 2026-11-24 (Lane B, Everything Left 54: Old Town's third district chain): The Lost Letters. Old Town's
		-- letters go missing a sack at a time, and every week another empty house gets burgled. Hattie, the
		-- postie, notices the burgled houses all had one thing in common. The twist lands at step 4: every one of
		-- them had posted a holiday card saying "back in two weeks". Edgar Pell, the Postmaster, reads the mail to
		-- learn whose house stands empty and sends his robots in. The Vigil return the letters, guard the homes and
		-- take the proof to City Hall; the Dread Syndicate grab the mail sacks, rob his sorting vault and sell his
		-- list. Both face the Postmaster in his flying sorter over Old Town.
		{
			id = "LostLetters",
			bit = 47,
			name = "The Lost Letters",
			layer = "district",
			district = "OldTown",
			giver = "Hattie",
			site = "ZonePostOffice",
			unlock = { story = 3, level = 12 }, -- after Act 1's third mission
			villain = { name = "THE POSTMASTER", title = "KING OF LOST LETTERS" },
			reward = { share = 3, title = "Special Delivery" },
			blurb = {
				hero = "Old Town's mail goes missing a sack at a time, and empty houses keep getting burgled.",
				villain = "Someone in Old Town always knows which houses stand empty. Find out how.",
			},
			lines = {
				offer = {
					hero = "Whole sacks of letters vanish, and the houses on my round keep getting burgled. Help me?",
					villain = "Someone robs the houses on my round, and they always know who's away. Want the secret?",
				},
				resume = {
					hero = "The letters are still missing. Let's go.",
					villain = "His sacks move at dawn. Let's go.",
				},
				done = {
					hero = "Every letter's home, and every door's locked tight. Old Town owes you a stamp!",
					villain = "His vault's yours and his list is sold. Leave my round alone now, deal?",
				},
			},
			steps = {
				-- 1. Hattie at the post office
				{
					hero = { kind = "talk", text = "Meet Hattie the postie at the old post office" },
					villain = { kind = "talk", text = "Get Hattie the postie's tip at the old post office" },
					at = "ZonePostOffice",
					lines = {
						{
							who = "Hattie",
							hero = "Sacks of letters vanish from my van, and then the houses on my round get burgled. Why?",
							villain = "Somebody robs the houses on my round, and they always pick the empty ones. Every time.",
						},
						{
							who = "patch",
							hero = "Robots are hauling mail sacks out of the post office right now! Go!",
							villain = "Mail sacks are stacked at the post office's back door, and nobody's watching. Go!",
						},
					},
				},
				-- 2. The mail robots / the sacks
				{
					hero = {
						kind = "fight",
						home = true,
						squads = { { "BurglarBot", 3 }, { "SneakBot", 1 } },
						text = "Scrap the robots hauling off the mail sacks",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "SparkDrone", 2 },
						text = "Grab three mail sacks from the post office",
					},
					at = "ZonePostOffice",
					lines = {
						{
							who = "postmaster",
							text = "Gently with the sacks. Every letter tells a story, and I read them ALL.",
						},
					},
				},
				-- 3. A postie on the roof / the courier
				{
					hero = {
						kind = "carry",
						range = { 60, 140 },
						text = "Fly a trapped postie down from the roof",
					},
					villain = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Catch the courier bot carrying the stolen letters",
					},
					at = "ZonePostOffice",
					lines = {
						{
							who = "Hattie",
							hero = "Mr. Ferris climbed onto the roof after a robot, and now the ladder's gone!",
							villain = "That bot carries a bag of opened letters. Catch it and read what he was reading.",
						},
					},
				},
				-- 4. The twist: the holiday cards
				{
					hero = {
						kind = "photo",
						count = 3,
						range = { 30, 120 },
						text = "Photograph three burgled houses' front doors",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Sell the opened letters to a fence in town",
					},
					at = "ZonePostOffice",
					scene = "cityWatch",
					lines = {
						{
							who = "patch",
							hero = "Every burgled house posted a holiday card first. Someone reads the mail to find empty homes!",
							villain = "Every letter's a holiday card, and every one's stamped by Edgar Pell, the Postmaster!",
						},
						{
							who = "Hattie",
							hero = "Mr. Pell? He runs the post office! He's reading everyone's mail to rob their houses!",
							villain = "Pell! Then his sorting vault's full of everything his robots took.",
						},
					},
				},
				-- 5. Guard the street / hold the roof
				{
					hero = {
						kind = "hold",
						seconds = 20,
						radius = 12,
						text = "Guard the street while Hattie warns every house",
					},
					villain = {
						kind = "hold",
						seconds = 20,
						radius = 10,
						high = true,
						text = "Hold the roof while your crew empties his vault",
					},
					at = "ZonePostOffice",
					lines = {
						{
							who = "postmaster",
							hero = "Return to sender! Every last one of you!",
							villain = "My vault! Those were sorted, labelled and FILED!",
						},
					},
				},
				-- 6. The night sorter / the stolen treasures
				{
					hero = {
						kind = "find",
						range = { 40, 140 },
						witness = true,
						text = "Find the night sorter who saw Pell open the mail",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "ShieldBearer", 1 },
						text = "Steal the Postmaster's three best stolen treasures",
					},
					at = "ZonePostOffice",
					lines = {
						{
							who = "patch",
							hero = "A night sorter saw Pell steam open the letters. She's hiding near the post office!",
							villain = "His three best treasures are hidden round the post office. Grab every one.",
						},
					},
				},
				-- 7. City Hall / the getaway
				{
					hero = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Take the photos and the sorter's word to City Hall",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Outrun his drones to your buyer with the loot",
					},
					at = "ZonePostOffice",
					lines = {
						{
							who = "lodestar",
							hero = "City Hall has shut his post office. But Pell's in a flying sorter over Old Town, and he's coming.",
							villain = "The loot's sold and his vault's bare. He's in a flying sorter over Old Town, out for you.",
						},
					},
				},
				-- 8. The finale: the Postmaster over Old Town
				{
					hero = {
						kind = "finale",
						enemy = "Interceptor",
						dress = "Postmaster",
						hpMult = 50,
						adds = { { "SparkDrone", 3 }, { "ShieldBearer", 1 } },
						range = { 40, 120 },
						text = "Stop the Postmaster before he robs Old Town",
						villainText = "Topple the Postmaster and take his vault",
					},
					villain = "same",
					at = "ZonePostOffice",
					lines = {
						{
							who = "postmaster",
							hero = "I'll stamp you, seal you and post you to the far side of the world!",
							villain = "Thieves! I'll lick you, stamp you and mark you RETURN TO SENDER!",
						},
					},
				},
			},
		},
		-- 2026-11-24 (Lane B, Everything Left 54: Downtown's fourth district chain): The Firebug. Small fires keep
		-- breaking out across Downtown, always at night and always in a shop that said no to something. Dex, a
		-- firefighter at Engine 9, notices a salesman always turns up the morning after. The twist lands at step
		-- 4: every fire starts in a shop that turned down FlameStop sprinklers. Cyrus Pyle, who sells them, sends
		-- his robots to start the fires so everyone else signs up. The Vigil put the fires out, save the shop
		-- owners and take the proof to City Hall; the Dread Syndicate grab his order books, rob his warehouse and
		-- sell his customer list. Both face the Firebug in his blazing rig on the firehouse's street.
		{
			id = "Firebug",
			bit = 48,
			name = "The Firebug",
			layer = "district",
			district = "Downtown",
			giver = "Dex",
			site = "ZoneFirehouse",
			unlock = { story = 3, level = 9 }, -- after Act 1's third mission
			villain = { name = "THE FIREBUG", title = "SALESMAN OF SPARKS" },
			reward = { share = 3, title = "Smoke Eater" },
			blurb = {
				hero = "Small fires break out across Downtown every night, always in a shop that said no.",
				villain = "Someone sells a lot of sprinklers in Downtown, and the fires keep his sales up.",
			},
			lines = {
				offer = {
					hero = "Another fire last night, the fifth this month. Same salesman showed up this morning. Help me?",
					villain = "A salesman's getting rich off every fire in Downtown. Funny that. Want a piece?",
				},
				resume = {
					hero = "Downtown's still smoking. Let's go.",
					villain = "His order books move at dawn. Let's go.",
				},
				done = {
					hero = "No more fires, and every shop's safe. Engine 9 wants you on the team photo!",
					villain = "His warehouse is yours and his list is sold. Leave my firehouse alone now, deal?",
				},
			},
			steps = {
				-- 1. Dex at the firehouse
				{
					hero = { kind = "talk", text = "Meet Dex the firefighter at Engine 9" },
					villain = { kind = "talk", text = "Get Dex the firefighter's tip at Engine 9" },
					at = "ZoneFirehouse",
					lines = {
						{
							who = "Dex",
							hero = "Five fires this month, all at night, all in shops. And the same salesman turns up the next day.",
							villain = "Every fire this month, the same salesman shows up the next morning with a contract.",
						},
						{
							who = "patch",
							hero = "Robots are setting fire to a shop down the street right now! Go!",
							villain = "Crates of order books are stacked behind the firehouse, and nobody's watching. Go!",
						},
					},
				},
				-- 2. The fire robots / the order books
				{
					hero = {
						kind = "fight",
						home = true,
						squads = { { "BurglarBot", 3 }, { "SparkDrone", 1 } },
						text = "Scrap the robots setting fires on the street",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "SparkDrone", 2 },
						text = "Grab three crates of his order books",
					},
					at = "ZoneFirehouse",
					lines = {
						{
							who = "firebug",
							text = "Such a shame about the fire. Now, have you heard about FlameStop sprinklers?",
						},
					},
				},
				-- 3. A shop owner on the roof / the courier
				{
					hero = {
						kind = "carry",
						range = { 60, 140 },
						text = "Fly a shop owner down from a smoky roof",
					},
					villain = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Catch the courier bot carrying his contracts",
					},
					at = "ZoneFirehouse",
					lines = {
						{
							who = "Dex",
							hero = "Mrs. Tran ran up to the roof to get away from the smoke, and now she's stuck!",
							villain = "That bot carries the contracts he signs after every fire. Catch it.",
						},
					},
				},
				-- 4. The twist: FlameStop
				{
					hero = {
						kind = "photo",
						count = 3,
						range = { 30, 120 },
						text = "Photograph the scorch marks on three shops",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Sell the contracts to a fence in town",
					},
					at = "ZoneFirehouse",
					scene = "cityWatch",
					lines = {
						{
							who = "patch",
							hero = "Every shop that burned had said no to FlameStop sprinklers! Cyrus Pyle sells them!",
							villain = "Every contract is a FlameStop deal, signed by Cyrus Pyle the morning after a fire!",
						},
						{
							who = "Dex",
							hero = "Pyle? He starts the fires so people buy his sprinklers! That's the worst sales trick ever!",
							villain = "Pyle! Then his warehouse is full of the money from every fire.",
						},
					},
				},
				-- 5. Guard the street / hold the roof
				{
					hero = {
						kind = "hold",
						seconds = 20,
						radius = 12,
						text = "Guard the street while Engine 9 hoses it down",
					},
					villain = {
						kind = "hold",
						seconds = 20,
						radius = 10,
						high = true,
						text = "Hold the roof while your crew empties his warehouse",
					},
					at = "ZoneFirehouse",
					lines = {
						{
							who = "firebug",
							hero = "Put it out? But it's such a lovely little fire!",
							villain = "My warehouse! That's every sale I ever made!",
						},
					},
				},
				-- 6. The witness / the gold sprinklers
				{
					hero = {
						kind = "find",
						range = { 40, 140 },
						witness = true,
						text = "Find the night cleaner who saw his robots",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "ShieldBearer", 1 },
						text = "Steal the Firebug's three gold sprinklers",
					},
					at = "ZoneFirehouse",
					lines = {
						{
							who = "patch",
							hero = "A night cleaner saw his robots light the fires. She's hiding near the firehouse. Find her!",
							villain = "He keeps three solid gold sprinklers round here, his sales prizes. Grab every one.",
						},
					},
				},
				-- 7. City Hall / the getaway
				{
					hero = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Take the photos and the cleaner's word to City Hall",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Outrun his drones to your buyer with the gold",
					},
					at = "ZoneFirehouse",
					lines = {
						{
							who = "lodestar",
							hero = "City Hall has shut FlameStop down. But Pyle's in a blazing rig outside Engine 9, and he's coming.",
							villain = "The gold's sold and his warehouse is bare. He's in a blazing rig outside Engine 9.",
						},
					},
				},
				-- 8. The finale: the Firebug outside Engine 9
				{
					hero = {
						kind = "finale",
						enemy = "Grappler",
						dress = "Firebug",
						hpMult = 13,
						adds = { { "SparkDrone", 3 }, { "ShieldBearer", 1 } },
						range = { 40, 120 },
						text = "Stop the Firebug before Downtown goes up in smoke",
						villainText = "Topple the Firebug and take his gold",
					},
					villain = "same",
					at = "ZoneFirehouse",
					lines = {
						{
							who = "firebug",
							hero = "Last chance, hero! Buy a sprinkler, or get toasted!",
							villain = "Thieves! I'll burn your name off every contract in town!",
						},
					},
				},
			},
		},
		-- 2026-11-24 (Lane B, Everything Left 54: Radio Hill's third district chain): The Kite Festival. The
		-- kite festival on Radio Hill is a week away, and every kite that goes up comes down cut to ribbons.
		-- Suki, who makes the kites, has seen drones in the sky. The twist lands at step 4: the drones belong to
		-- SkyDrop Deliveries, and Hugo Drayton, its boss, wants the hill's sky as his drone lane, so he is
		-- scaring the kites away for good. The Vigil save the festival, keep the kites flying and take the proof
		-- to City Hall; the Dread Syndicate grab his parcels, rob his drone depot and sell his flight plans. Both
		-- face the Sky Baron in his flying rig over the hill.
		{
			id = "KiteFestival",
			bit = 49,
			name = "The Kite Festival",
			layer = "district",
			district = "RadioHill",
			giver = "Suki",
			site = "ZoneKiteField",
			unlock = { story = 3, level = 14 }, -- after Act 1's third mission
			villain = { name = "THE SKY BARON", title = "KING OF THE DRONE LANES" },
			reward = { share = 3, title = "High Flyer" },
			blurb = {
				hero = "Every kite flown over Radio Hill comes down cut to ribbons, a week before the festival.",
				villain = "Delivery drones own the sky over Radio Hill now, and their parcels fly right past you.",
			},
			lines = {
				offer = {
					hero = "The kite festival's in a week, and every kite I fly gets cut down! Help me save it?",
					villain = "Drones keep cutting my kites down, and they're carrying parcels. Want to see what's in them?",
				},
				resume = {
					hero = "The kites are still coming down. Let's go.",
					villain = "His drones fly at dawn. Let's go.",
				},
				done = {
					hero = "The sky's full of kites again! The festival's yours, and so is the biggest kite I ever made.",
					villain = "His depot's yours and his plans are sold. Leave my kites alone now, deal?",
				},
			},
			steps = {
				-- 1. Suki at the kite field
				{
					hero = { kind = "talk", text = "Meet Suki the kite maker on Radio Hill" },
					villain = { kind = "talk", text = "Get Suki the kite maker's tip on Radio Hill" },
					at = "ZoneKiteField",
					lines = {
						{
							who = "Suki",
							hero = "Every kite that goes up comes down in ribbons. Something up there is cutting the strings!",
							villain = "Drones cut my kites down every day, and every drone's carrying a parcel. Interesting, right?",
						},
						{
							who = "patch",
							hero = "Drones are cutting down kites on Radio Hill right now! Go!",
							villain = "Parcels are stacked by the kite field, waiting for drones. Nobody's watching. Go!",
						},
					},
				},
				-- 2. The kite cutters / the parcels
				{
					hero = {
						kind = "fight",
						home = true,
						squads = { { "SparkDrone", 3 }, { "BurglarBot", 2 } },
						text = "Scrap the drones cutting down the kites",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "SparkDrone", 2 },
						text = "Grab three parcels from the kite field",
					},
					at = "ZoneKiteField",
					lines = {
						{
							who = "skybaron",
							text = "Kites! In MY sky! Clear them out. This hill is a drone lane now.",
						},
					},
				},
				-- 3. A tangled kid / the courier
				{
					hero = {
						kind = "carry",
						range = { 60, 140 },
						text = "Fly a kid tangled in kite string down to safety",
					},
					villain = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Catch the courier bot carrying the flight plans",
					},
					at = "ZoneKiteField",
					lines = {
						{
							who = "Suki",
							hero = "Little Ollie held on to his kite too long, and now he's tangled in a tree! Get him down!",
							villain = "That bot carries the drones' flight plans. Catch it and you'll know who sends them.",
						},
					},
				},
				-- 4. The twist: SkyDrop
				{
					hero = {
						kind = "photo",
						count = 3,
						range = { 30, 120 },
						text = "Photograph the logos on three cutter drones",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Sell the flight plans to a fence in town",
					},
					at = "ZoneKiteField",
					scene = "cityWatch",
					lines = {
						{
							who = "patch",
							hero = "Every drone says SkyDrop Deliveries! Hugo Drayton wants this sky as his drone lane!",
							villain = "Every plan is signed by Hugo Drayton of SkyDrop. He wants the whole hill's sky!",
						},
						{
							who = "Suki",
							hero = "Drayton? He's scaring off the kites so his drones can fly through! Not on festival week!",
							villain = "Drayton! Then his drone depot's full of parcels nobody's missed yet.",
						},
					},
				},
				-- 5. Guard the kites / hold the roof
				{
					hero = {
						kind = "hold",
						seconds = 20,
						radius = 12,
						text = "Guard the kite field while the club flies",
					},
					villain = {
						kind = "hold",
						seconds = 20,
						radius = 10,
						high = true,
						text = "Hold the high ground while your crew loots his depot",
					},
					at = "ZoneKiteField",
					lines = {
						{
							who = "skybaron",
							hero = "Kites are SO last century! The future flies on propellers!",
							villain = "My depot! Those parcels are on a SCHEDULE!",
						},
					},
				},
				-- 6. The witness / the golden propellers
				{
					hero = {
						kind = "find",
						range = { 40, 140 },
						witness = true,
						text = "Find the drone pilot who quit in protest",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "ShieldBearer", 1 },
						text = "Steal the Sky Baron's three gold propellers",
					},
					at = "ZoneKiteField",
					lines = {
						{
							who = "patch",
							hero = "One of his pilots quit when he ordered the kites cut. She's hiding on the hill. Find her!",
							villain = "He keeps three gold propellers round the hill, his company trophies. Grab every one.",
						},
					},
				},
				-- 7. City Hall / the getaway
				{
					hero = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Take the photos and the pilot's word to City Hall",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Outfly his drones to your buyer with the gold",
					},
					at = "ZoneKiteField",
					lines = {
						{
							who = "lodestar",
							hero = "City Hall has grounded SkyDrop. But Drayton's in a flying rig over the hill, and he's coming.",
							villain = "The gold's sold and his depot's bare. He's in a flying rig over the hill, out for you.",
						},
					},
				},
				-- 8. The finale: the Sky Baron over Radio Hill
				{
					hero = {
						kind = "finale",
						enemy = "Interceptor",
						dress = "SkyBaron",
						hpMult = 54,
						adds = { { "SparkDrone", 3 }, { "ShieldBearer", 1 } },
						range = { 40, 120 },
						text = "Stop the Sky Baron before the festival",
						villainText = "Topple the Sky Baron and take his gold",
					},
					villain = "same",
					at = "ZoneKiteField",
					lines = {
						{
							who = "skybaron",
							hero = "This sky is MINE! Clear the lane, or I'll deliver you to the moon!",
							villain = "Thieves in my sky? I'll ship you off, no return address!",
						},
					},
				},
			},
		},
		-- 2026-11-24 (Lane B, Everything Left 54: a fourth Coast chain): The Bottle Maps. Bottles wash up on the
		-- south shore with pieces of an old pirate map, tourists flock to dig, and every night robots dig up the
		-- beach where the sea turtles nest. Ranger Tali wants it stopped before the eggs hatch. The twist lands at
		-- step 4: the bottles are dropped by Captain Goldtooth's treasure-tour boats. Fenwick Crabb sells the
		-- digging tours by day while his robots hunt a real wreck's gold under the nests by night. The Vigil save
		-- the nests, get the hatchlings to the sea and take the proof to the coast guard; the Dread Syndicate grab
		-- his gold, rob his tour office and sell the real map. Both face Captain Goldtooth on his pier.
		{
			id = "BottleMaps",
			bit = 50,
			name = "The Bottle Maps",
			layer = "district",
			district = "Coast",
			giver = "Tali",
			site = "ZoneTurtleCove",
			unlock = { story = 3, level = 22 }, -- after Act 1's third mission, past the coast's level floor
			villain = { name = "CAPTAIN GOLDTOOTH", title = "TERROR OF THE TOUR BOATS" },
			reward = { share = 3, title = "Turtle Guard" },
			blurb = {
				hero = "Pirate maps wash up in bottles, and robots dig up the turtles' beach every night.",
				villain = "Bottles with treasure maps keep washing up on the south shore. Someone knows more.",
			},
			lines = {
				offer = {
					hero = "Robots dig up my turtle beach every night, chasing some bottle map. The eggs hatch soon!",
					villain = "Treasure maps in bottles, and robots digging every night. Want to find the real gold?",
				},
				resume = {
					hero = "The nests still need you. Let's go.",
					villain = "His boats sail at dawn. Let's go.",
				},
				done = {
					hero = "Every hatchling made it to the sea! You're an honorary turtle ranger now.",
					villain = "The gold's yours and his tours are done. Leave my turtles alone, deal?",
				},
			},
			steps = {
				-- 1. Tali at Turtle Cove
				{
					hero = { kind = "talk", text = "Meet Ranger Tali at Turtle Cove Pier" },
					villain = { kind = "talk", text = "Get Ranger Tali's tip at Turtle Cove Pier" },
					at = "ZoneTurtleCove",
					lines = {
						{
							who = "Tali",
							hero = "Every night robots dig up the beach, right where the turtles nest. The eggs hatch any day!",
							villain = "Bottles with map pieces wash up every week, and robots dig all night. They know something.",
						},
						{
							who = "patch",
							hero = "Digging robots on the turtle beach right now! Go!",
							villain = "The robots just dug up a chest of coins by the pier. Grab it before they do!",
						},
					},
				},
				-- 2. The diggers / the coins
				{
					hero = {
						kind = "fight",
						home = true,
						squads = { { "BurglarBot", 3 }, { "BruteBot", 1 } },
						text = "Scrap the robots digging up the turtle nests",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "SparkDrone", 2 },
						text = "Grab three chests of old coins off the beach",
					},
					at = "ZoneTurtleCove",
					lines = {
						{
							who = "goldtooth",
							text = "Arr, keep digging, me beauties! The gold's under them nests somewhere!",
						},
					},
				},
				-- 3. A tourist on the rocks / the courier
				{
					hero = {
						kind = "carry",
						range = { 60, 140 },
						text = "Fly a tourist stranded on the rocks to shore",
					},
					villain = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Catch the courier bot carrying the real map",
					},
					at = "ZoneTurtleCove",
					lines = {
						{
							who = "Tali",
							hero = "A tourist followed a bottle map out onto the rocks, and the tide's coming in!",
							villain = "That bot carries the whole map, not the scraps in the bottles. Catch it!",
						},
					},
				},
				-- 4. The twist: the tour boats
				{
					hero = {
						kind = "photo",
						count = 3,
						range = { 30, 120 },
						text = "Photograph the bottles on the tour boats",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Sell a copy of the map to a fence in town",
					},
					at = "ZoneTurtleCove",
					scene = "cityWatch",
					lines = {
						{
							who = "patch",
							hero = "His tour boats drop the bottles! Fenwick Crabb sells the digs and hunts the real gold!",
							villain = "The map's signed by Captain Goldtooth, that's Fenwick Crabb who runs the treasure tours!",
						},
						{
							who = "Tali",
							hero = "Captain Goldtooth? He's digging up my turtles for a shipwreck's gold!",
							villain = "Crabb! Then his tour office is stuffed with everything his robots dug up.",
						},
					},
				},
				-- 5. Guard the nests / hold the pier
				{
					hero = {
						kind = "hold",
						seconds = 20,
						radius = 12,
						text = "Guard the nests while the hatchlings run to sea",
					},
					villain = {
						kind = "hold",
						seconds = 20,
						radius = 10,
						high = true,
						text = "Hold the pier roof while your crew loots his office",
					},
					at = "ZoneTurtleCove",
					lines = {
						{
							who = "goldtooth",
							hero = "Out of me way, ye turtle-hugger! There's GOLD down there!",
							villain = "Me office! That's me whole season's takings, ye scallywags!",
						},
					},
				},
				-- 6. The witness / the doubloons
				{
					hero = {
						kind = "find",
						range = { 40, 140 },
						witness = true,
						text = "Find the deckhand who saw the bottles dropped",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "ShieldBearer", 1 },
						text = "Steal Captain Goldtooth's three gold doubloons",
					},
					at = "ZoneTurtleCove",
					lines = {
						{
							who = "patch",
							hero = "A deckhand quit when Crabb sent robots into the nests. He's hiding on the shore!",
							villain = "He keeps three real doubloons from the wreck round here. Grab every one.",
						},
					},
				},
				-- 7. The coast guard / the getaway
				{
					hero = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Take the deckhand's word to the coast guard",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Outrun his drones to your buyer with the gold",
					},
					at = "ZoneTurtleCove",
					lines = {
						{
							who = "lodestar",
							hero = "The coast guard has sunk his tours. But Crabb's on the pier in a pirate rig, and he's coming.",
							villain = "The gold's sold and his tours are done. He's on the pier in a pirate rig, out for you.",
						},
					},
				},
				-- 8. The finale: Captain Goldtooth on the pier
				{
					hero = {
						kind = "finale",
						enemy = "Captain",
						dress = "Goldtooth",
						hpMult = 19,
						adds = { { "BurglarBot", 3 }, { "ShieldBearer", 1 } },
						range = { 40, 120 },
						text = "Stop Captain Goldtooth before he digs up the cove",
						villainText = "Topple Captain Goldtooth and take his gold",
					},
					villain = "same",
					at = "ZoneTurtleCove",
					lines = {
						{
							who = "goldtooth",
							hero = "Ye'll walk the plank for this, hero! Every last one of ye!",
							villain = "Thieves on me pier? I'll bury ye with the treasure!",
						},
					},
				},
			},
		},
		-- 2026-11-24 (Lane B, Everything Left 54: a fourth Farmland chain): The County Fair. Every night of the
		-- county fair something goes wrong: the Ferris wheel sticks, the bumper cars go wild, the coconut shy
		-- catches fire. And every time, Madame Oriel's tent foretold it the day before. Hank, who runs the rides,
		-- smells a trick. The twist lands at step 4: her robots break the rides to make her fortunes come true,
		-- and scared fairgoers pay for her lucky charms. The Vigil fix the rides, save the riders and take the
		-- proof to the sheriff; the Dread Syndicate grab her charm money, rob her caravan and sell her script of
		-- "fortunes". Both face Madame Oriel at the fair.
		{
			id = "CountyFair",
			bit = 51,
			name = "The County Fair",
			layer = "district",
			district = "Farmland",
			giver = "Hank",
			site = "ZoneFairground",
			unlock = { story = 3, level = 16 }, -- after Act 1's third mission
			villain = { name = "MADAME ORIEL", title = "TELLER OF BAD FORTUNES" },
			reward = { share = 3, title = "Fair Play" },
			blurb = {
				hero = "Every night something breaks at the county fair, and the fortune teller saw it coming.",
				villain = "A fortune teller at the county fair sells a lot of lucky charms. Lucky timing, too.",
			},
			lines = {
				offer = {
					hero = "Every night a ride breaks, right after the fortune teller says it will. Help me catch her out?",
					villain = "The fortune teller sells lucky charms, and her fortunes always come true. Want her secret?",
				},
				resume = {
					hero = "The rides are still in danger. Let's go.",
					villain = "Her caravan leaves at dawn. Let's go.",
				},
				done = {
					hero = "The rides are safe and the fair's packed! Free rides for you, forever!",
					villain = "Her caravan's yours and her charms are junk. Leave my rides alone, deal?",
				},
			},
			steps = {
				-- 1. Hank at the fairground
				{
					hero = { kind = "talk", text = "Meet Hank the ride man at the county fair" },
					villain = { kind = "talk", text = "Get Hank the ride man's tip at the county fair" },
					at = "ZoneFairground",
					lines = {
						{
							who = "Hank",
							hero = "Madame Oriel said the Ferris wheel would stick tonight. It stuck! That's no fortune, that's a plan.",
							villain = "Every night she foretells a wreck, and every morning she sells twice the lucky charms.",
						},
						{
							who = "patch",
							hero = "Robots are messing with the rides right now! Go!",
							villain = "Her charm money's in boxes behind the tent, and she's busy reading palms. Go!",
						},
					},
				},
				-- 2. The ride wreckers / the charm money
				{
					hero = {
						kind = "fight",
						home = true,
						squads = { { "BurglarBot", 3 }, { "SneakBot", 1 } },
						text = "Scrap the robots wrecking the rides",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "SparkDrone", 2 },
						text = "Grab three boxes of her charm money",
					},
					at = "ZoneFairground",
					lines = {
						{
							who = "oriel",
							text = "I see... a ride... going VERY wrong tonight. Charms, two for five!",
						},
					},
				},
				-- 3. A stuck rider / the courier
				{
					hero = {
						kind = "carry",
						range = { 60, 140 },
						text = "Fly a rider down from the stuck Ferris wheel",
					},
					villain = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Catch the courier bot carrying her fortune book",
					},
					at = "ZoneFairground",
					lines = {
						{
							who = "Hank",
							hero = "Little Bo's stuck at the top of the wheel, and the bolts are smoking! Get her down!",
							villain = "That bot carries her book of fortunes. Catch it and read tomorrow's ahead of time.",
						},
					},
				},
				-- 4. The twist: the fortune script
				{
					hero = {
						kind = "photo",
						count = 3,
						range = { 30, 120 },
						text = "Photograph the sawn bolts on three rides",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Sell her fortune book to a fence in town",
					},
					at = "ZoneFairground",
					scene = "cityWatch",
					lines = {
						{
							who = "patch",
							hero = "The bolts were sawn the day before each fortune! Her robots make her fortunes come true!",
							villain = "Her fortune book's a work schedule for robots! Break this ride, scare them, sell charms!",
						},
						{
							who = "Hank",
							hero = "So the charms are worthless and the danger's real? She's scaring families for money!",
							villain = "Ha! Then her caravan's stuffed with every coin she scared out of folk.",
						},
					},
				},
				-- 5. Guard the rides / hold the roof
				{
					hero = {
						kind = "hold",
						seconds = 20,
						radius = 12,
						text = "Guard the rides while Hank fixes the bolts",
					},
					villain = {
						kind = "hold",
						seconds = 20,
						radius = 10,
						high = true,
						text = "Hold the high ground while your crew loots her caravan",
					},
					at = "ZoneFairground",
					lines = {
						{
							who = "oriel",
							hero = "I foresee... you, failing! Very soon!",
							villain = "My caravan! I didn't foresee THIS!",
						},
					},
				},
				-- 6. The witness / the crystal balls
				{
					hero = {
						kind = "find",
						range = { 40, 140 },
						witness = true,
						text = "Find the carny who saw her robots at work",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "ShieldBearer", 1 },
						text = "Steal Madame Oriel's three crystal balls",
					},
					at = "ZoneFairground",
					lines = {
						{
							who = "patch",
							hero = "A carny saw her robots with saws after closing. He's hiding round the fair. Find him!",
							villain = "Her three crystal balls are real crystal, worth a bundle. Grab every one.",
						},
					},
				},
				-- 7. The sheriff / the getaway
				{
					hero = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Take the photos and the carny's word to the sheriff",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Outrun her drones to your buyer with the crystal",
					},
					at = "ZoneFairground",
					lines = {
						{
							who = "lodestar",
							hero = "The sheriff has shut her tent. But Oriel's at the fair in a fortune rig, and she's coming.",
							villain = "The crystal's sold and her caravan's bare. She's at the fair in a fortune rig, out for you.",
						},
					},
				},
				-- 8. The finale: Madame Oriel at the fair
				{
					hero = {
						kind = "finale",
						enemy = "NullSentinel",
						dress = "Oriel",
						hpMult = 10,
						adds = { { "BurglarBot", 3 }, { "ShieldBearer", 1 } },
						range = { 40, 120 },
						text = "Stop Madame Oriel before the fair's last night",
						villainText = "Topple Madame Oriel and take her crystal",
					},
					villain = "same",
					at = "ZoneFairground",
					lines = {
						{
							who = "oriel",
							hero = "I see your future, hero! It's very, very SHORT on luck!",
							villain = "Thieves! I foresee a long stay in a very small cell!",
						},
					},
				},
			},
		},
		-- 2026-11-24 (Lane B, Everything Left 54: a fourth Suburbs chain): The Hollow Ghost. Wes's family just moved
		-- into the old house on Hollow Lane, and every night a ghost wails in the attic, the lights flicker and
		-- the furniture moves. His parents want to sell. Wes doesn't believe in ghosts. The twist lands at step 4:
		-- the ghost is a robot in a sheet, and the man behind it is Basil Grimsby, the old owner's nephew, who
		-- lost the house in her will and wants it back, along with the treasure she hid in its walls. The Vigil
		-- unmask the ghost, keep the family safe and take the proof to the sheriff; the Dread Syndicate find the
		-- treasure first, rob his flat and sell her will. Both face the Hollow Ghost in the garden.
		{
			id = "HollowGhost",
			bit = 52,
			name = "The Hollow Ghost",
			layer = "district",
			district = "Suburbs",
			giver = "Wes",
			site = "ZoneHollowHouse",
			unlock = { story = 3, level = 10 }, -- after Act 1's third mission
			villain = { name = "THE HOLLOW GHOST", title = "HAUNTER OF HOLLOW LANE" },
			reward = { share = 3, title = "Ghost Hunter" },
			blurb = {
				hero = "A new family's house on Hollow Lane is haunted, and the ghost wants them gone.",
				villain = "Something haunts the old house on Hollow Lane, and it's after more than scares.",
			},
			lines = {
				offer = {
					hero = "There's a ghost in our attic, and my parents want to move out. Ghosts aren't real, right?",
					villain = "A ghost keeps scaring us, and it searches the walls every night. Want to know what for?",
				},
				resume = {
					hero = "The ghost is still in the attic. Let's go.",
					villain = "The ghost searches again tonight. Let's go.",
				},
				done = {
					hero = "No more ghost, and we're staying! You're the best hero ever. Officially.",
					villain = "The treasure's yours and the ghost is gone. Leave our house alone, deal?",
				},
			},
			steps = {
				-- 1. Wes at the house
				{
					hero = { kind = "talk", text = "Meet Wes at the house on Hollow Lane" },
					villain = { kind = "talk", text = "Get Wes's tip at the house on Hollow Lane" },
					at = "ZoneHollowHouse",
					lines = {
						{
							who = "Wes",
							hero = "Every night: wailing, flickering lights, chairs that move. My little sister won't sleep.",
							villain = "The ghost doesn't just wail. It taps on the walls like it's looking for something.",
						},
						{
							who = "patch",
							hero = "Robots are creeping round the house right now! Ghosts don't need robots. Go!",
							villain = "The ghost's robots are carrying boxes out of the cellar. Grab them first!",
						},
					},
				},
				-- 2. The creepers / the boxes
				{
					hero = {
						kind = "fight",
						home = true,
						squads = { { "SneakBot", 3 }, { "BurglarBot", 1 } },
						text = "Scrap the robots creeping round the house",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "SparkDrone", 2 },
						text = "Grab three boxes from the cellar",
					},
					at = "ZoneHollowHouse",
					lines = {
						{
							who = "hollowghost",
							text = "Wooooo! Leave this house! Leave it, or be haunted FOREVER! Wooooo!",
						},
					},
				},
				-- 3. A sister on the roof / the courier
				{
					hero = {
						kind = "carry",
						range = { 60, 140 },
						text = "Fly Wes's sister down from the roof",
					},
					villain = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Catch the courier bot carrying the old will",
					},
					at = "ZoneHollowHouse",
					lines = {
						{
							who = "Wes",
							hero = "Molly ran from the ghost and climbed out the attic window! She's stuck on the roof!",
							villain = "That bot carries a copy of the old lady's will. Catch it and see who wanted the house.",
						},
					},
				},
				-- 4. The twist: the sheet
				{
					hero = {
						kind = "photo",
						count = 3,
						range = { 30, 120 },
						text = "Photograph the ghost's three hidden speakers",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Sell the will to a fence in town",
					},
					at = "ZoneHollowHouse",
					scene = "cityWatch",
					lines = {
						{
							who = "patch",
							hero = "Speakers, a projector and a robot in a sheet! The ghost is Basil Grimsby, the old owner's nephew!",
							villain = "The will left him nothing, and it says she hid her treasure in the walls! Basil Grimsby wants it!",
						},
						{
							who = "Wes",
							hero = "He's scaring us away so he can tear the walls apart for her treasure? That's so mean!",
							villain = "Grimsby! Then his flat's full of everything he's already pulled out of our walls.",
						},
					},
				},
				-- 5. Guard the house / hold the roof
				{
					hero = {
						kind = "hold",
						seconds = 20,
						radius = 12,
						text = "Guard the house while the family packs to stay",
					},
					villain = {
						kind = "hold",
						seconds = 20,
						radius = 10,
						high = true,
						text = "Hold the roof while your crew empties his flat",
					},
					at = "ZoneHollowHouse",
					lines = {
						{
							who = "hollowghost",
							hero = "Wooo... oh, forget it! That house is MINE! Aunt Edna promised!",
							villain = "My flat! That's MY inheritance you're stealing!",
						},
					},
				},
				-- 6. The witness / the treasure
				{
					hero = {
						kind = "find",
						range = { 40, 140 },
						witness = true,
						text = "Find the neighbor who saw Grimsby sneak in",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "ShieldBearer", 1 },
						text = "Find the old lady's three hidden treasures",
					},
					at = "ZoneHollowHouse",
					lines = {
						{
							who = "patch",
							hero = "A neighbor saw a man in a sheet climbing the fence. She's hiding nearby. Find her!",
							villain = "The will's riddle says three spots: the garden, the shed and the chimney. Grab them all.",
						},
					},
				},
				-- 7. The sheriff / the getaway
				{
					hero = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Take the photos and her word to the sheriff",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Outrun his drones to your buyer with the treasure",
					},
					at = "ZoneHollowHouse",
					lines = {
						{
							who = "lodestar",
							hero = "The sheriff's after Grimsby. But he's in the garden in a ghost rig, and he's furious.",
							villain = "The treasure's sold and his flat's bare. He's in the garden in a ghost rig, out for you.",
						},
					},
				},
				-- 8. The finale: the Hollow Ghost in the garden
				{
					hero = {
						kind = "finale",
						enemy = "Grappler",
						dress = "HollowGhost",
						hpMult = 15,
						adds = { { "SneakBot", 3 }, { "ShieldBearer", 1 } },
						range = { 40, 120 },
						text = "Unmask the Hollow Ghost for good",
						villainText = "Topple the Hollow Ghost and keep the treasure",
					},
					villain = "same",
					at = "ZoneHollowHouse",
					lines = {
						{
							who = "hollowghost",
							hero = "One more night and that treasure was mine! Why did you have to poke your nose in?",
							villain = "That treasure's MINE! I'll haunt you till the end of time!",
						},
					},
				},
			},
		},
		-- 2026-11-24 (Lane B, Everything Left 54: a fourth Old Quarry chain): The Crystal Vein. A rockfall opened a
		-- vein of glowing crystal in the quarry wall, and Ozzie the rock hound wants it in the city museum. Every
		-- night cutter robots carve more of it out. The twist lands at step 4: the robots belong to Lady Facet,
		-- the famous jeweler, whose "Brightharbor Star" pendants are cut glass while she sells the real crystal to
		-- private buyers, and her cutting is cracking the wall over the dig camp. The Vigil stop the cutting, pull
		-- out a trapped crew and show the fakes to the papers; the Dread Syndicate rob her vault and sell her
		-- stock to her rival. Both face Lady Facet on the quarry floor.
		{
			id = "CrystalVein",
			bit = 53,
			name = "The Crystal Vein",
			layer = "district",
			district = "OldQuarry",
			giver = "Ozzie",
			site = "ZoneCrystalVein",
			unlock = { story = 3, level = 23 }, -- after Act 1's third mission, past the Old Quarry's level floor
			villain = { name = "LADY FACET", title = "THE JEWELER" },
			reward = { share = 3, title = "Rock Steady" },
			blurb = {
				hero = "A glowing crystal vein in the Old Quarry is being cut away, a little more every night.",
				villain = "Someone cuts glowing crystal out of the Old Quarry at night. Find out who pays for it.",
			},
			lines = {
				offer = {
					hero = "The rockfall opened a crystal vein, and robots carve it up every night. Help me save it?",
					villain = "Robots cut crystal out of my wall every night, and someone pays a fortune for it. Curious?",
				},
				resume = {
					hero = "The cutters are back at the wall. Let's go.",
					villain = "The cutters are loading up again. Let's go.",
				},
				done = {
					hero = "The vein's going to the museum, glowing for everybody. Best rock hound partner ever!",
					villain = "Her vault's empty and the vein's still mine. Pleasure doing business, I suppose.",
				},
			},
			steps = {
				-- 1. Ozzie at the vein
				{
					hero = { kind = "talk", text = "Meet Ozzie at the crystal vein" },
					villain = { kind = "talk", text = "Get Ozzie's tip at the crystal vein" },
					at = "ZoneCrystalVein",
					lines = {
						{
							who = "Ozzie",
							hero = "Look at it glow! Every night more of it is gone, cut clean like a jeweler's work.",
							villain = "Cut clean, every night. Whoever does it sells it, and sells it high.",
						},
						{
							who = "patch",
							hero = "Cutter robots are carving the wall right now! Scrap them before they take more!",
							villain = "Their haul is crated up on the floor. Grab the crates before they fly out!",
						},
					},
				},
				-- 2. The cutters / the crates
				{
					hero = {
						kind = "fight",
						home = true,
						squads = { { "BurglarBot", 3 }, { "ShieldBearer", 1 } },
						text = "Scrap the cutter robots at the wall",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "SparkDrone", 2 },
						text = "Grab three crates of cut crystal",
					},
					at = "ZoneCrystalVein",
					lines = {
						{
							who = "facet",
							text = "Careful with those! Every shard is worth more than your whole city block.",
						},
					},
				},
				-- 3. The trapped crew / the courier
				{
					hero = {
						kind = "carry",
						range = { 60, 140 },
						text = "Fly the trapped dig crew out of the cracked ledge",
					},
					villain = {
						kind = "chase",
						enemy = "SparkDrone",
						hops = 5,
						speed = 24,
						text = "Catch the drone flying out the buyers' list",
					},
					at = "ZoneCrystalVein",
					lines = {
						{
							who = "Ozzie",
							hero = "The cutting cracked the ledge over the dig camp! Rory's crew is stuck up there!",
							villain = "That drone carries the list of who buys the crystal. Catch it and we know the boss.",
						},
					},
				},
				-- 4. The twist: Lady Facet
				{
					hero = {
						kind = "photo",
						count = 3,
						range = { 30, 120 },
						text = "Photograph the jeweler's marks on three crates",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Sell the buyers' list to a fence in town",
					},
					at = "ZoneCrystalVein",
					scene = "cityWatch",
					lines = {
						{
							who = "patch",
							hero = "Those marks are Lady Facet's! Her Brightharbor Star pendants are glass. The real ones go to rich buyers!",
							villain = "Every buyer pays Lady Facet! Her shop sells glass and her vault holds the real crystal!",
						},
						{
							who = "Ozzie",
							hero = "She's cracking the whole wall for jewelry? People camp under there!",
							villain = "Lady Facet? Then her vault is full of my crystal. Go get it before she does.",
						},
					},
				},
				-- 5. Shore up the wall / hold the ledge
				{
					hero = {
						kind = "hold",
						seconds = 20,
						radius = 12,
						text = "Guard the dig camp while the wall is braced",
					},
					villain = {
						kind = "hold",
						seconds = 20,
						radius = 10,
						high = true,
						text = "Hold the ledge while your crew cracks her vault",
					},
					at = "ZoneCrystalVein",
					lines = {
						{
							who = "facet",
							hero = "Braces? Ha! Cutters, take the whole vein tonight, every last shard!",
							villain = "My vault? Thieves! Cutters, drop everything and find them!",
						},
					},
				},
				-- 6. The fakes / the stock
				{
					hero = {
						kind = "find",
						range = { 40, 140 },
						witness = true,
						text = "Find the cutter who saw the glass swap",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "ShieldBearer", 1 },
						text = "Grab three trays of real pendants",
					},
					at = "ZoneCrystalVein",
					lines = {
						{
							who = "patch",
							hero = "One of her gem cutters quit tonight and saw the whole swap. He's hiding nearby. Find him!",
							villain = "Her best trays are hidden round the quarry for the morning pickup. Grab them all.",
						},
					},
				},
				-- 7. The papers / the getaway
				{
					hero = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Take the photos and his word to the papers",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Outrun her drones to her rival's shop",
					},
					at = "ZoneCrystalVein",
					lines = {
						{
							who = "lodestar",
							hero = "The papers will run it. But Lady Facet just landed on the quarry floor, and she's furious.",
							villain = "Her rival paid in full. Lady Facet just landed on the quarry floor, out for you.",
						},
					},
				},
				-- 8. The finale: Lady Facet on the quarry floor
				{
					hero = {
						kind = "finale",
						enemy = "Interceptor",
						dress = "Facet",
						hpMult = 58,
						adds = { { "BurglarBot", 3 }, { "ShieldBearer", 1 } },
						range = { 40, 120 },
						text = "Stop Lady Facet and save the vein",
						villainText = "Topple Lady Facet and keep the crystal",
					},
					villain = "same",
					at = "ZoneCrystalVein",
					lines = {
						{
							who = "facet",
							hero = "Do you know what one shard sells for? More than you'll ever earn being good!",
							villain = "That stock was MINE! I'll cut you down to size, you little thief!",
						},
					},
				},
			},
		},
		-- 2026-11-24 (Lane B, Everything Left 54: a fourth Underwater chain): The Whale Song. Doc Ana follows the
		-- bay's whale family from her listening bell, and their calf, Pebble, has gone quiet. Divers swear a sea
		-- monster prowls the shelf and the bay has emptied. The twist lands at step 4: the "monster" is a robot sub
		-- blaring fake roars to clear the bay, and it belongs to Barnaby Barnacle, the Barnacle Baron, who wants
		-- Pebble as the star of his water park's new show. The Vigil free the calf and show the papers his sub;
		-- the Dread Syndicate raid his park's safe and sell his show plans to a rival park. Both face the Barnacle
		-- Baron on the shelf.
		{
			id = "WhaleSong",
			bit = 54,
			name = "The Whale Song",
			layer = "district",
			district = "Underwater",
			giver = "Ana",
			site = "ZoneWhaleBell",
			unlock = { story = 3, level = 15 }, -- after Act 1's third mission, past the Coral Shelf's floor
			villain = { name = "THE BARNACLE BARON", title = "KING OF THE SPLASH KINGDOM" },
			reward = { share = 3, title = "Whale Friend" },
			blurb = {
				hero = "The bay's whale calf has gone quiet, and divers say a sea monster prowls the shelf.",
				villain = "A sea monster scares everyone off the shelf. Someone wants the bay empty. Why?",
			},
			lines = {
				offer = {
					hero = "Pebble, our whale calf, stopped singing, and something roars down there at night. Help me find her?",
					villain = "Something roars on the shelf every night and the divers have all fled. Smells like money to me.",
				},
				resume = {
					hero = "Pebble's still out there. Let's go.",
					villain = "The monster's roaring again. Let's go.",
				},
				done = {
					hero = "Listen! Pebble's singing with her family again. You're a true friend of the whales.",
					villain = "His safe's empty and the bay's quiet. Just leave my whales alone, all right?",
				},
			},
			steps = {
				-- 1. Doc Ana at the listening bell
				{
					hero = { kind = "talk", text = "Meet Doc Ana at the listening bell" },
					villain = { kind = "talk", text = "Get Doc Ana's tip at the listening bell" },
					at = "ZoneWhaleBell",
					lines = {
						{
							who = "Ana",
							hero = "Pebble always sings at dusk. Three nights now, nothing. Only that awful roar.",
							villain = "The roar comes at the same time every night, like clockwork. Monsters don't keep clocks.",
						},
						{
							who = "patch",
							hero = "Robot divers are stringing nets across the shelf! Scrap them before they close the bay!",
							villain = "The divers dropped sealed cases on the seabed. Grab them before they come back!",
						},
					},
				},
				-- 2. The net divers / the cases
				{
					hero = {
						kind = "fight",
						squads = { { "Diver", 4 }, { "Anchor", 1 } },
						range = { 60, 150 },
						text = "Scrap the robot divers stringing nets",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 60, 180 },
						guards = { "Diver", 2 },
						text = "Grab three sealed cases off the seabed",
					},
					at = "ZoneWhaleBell",
					lines = {
						{
							who = "barnacle",
							text = "Steady, my lovelies! Not a scratch on the star of the show!",
						},
					},
				},
				-- 3. A tangled diver / the courier
				{
					hero = {
						kind = "carry",
						range = { 60, 140 },
						text = "Swim a tangled diver up out of a net",
					},
					villain = {
						kind = "chase",
						enemy = "Diver",
						hops = 5,
						speed = 20,
						text = "Catch the diver bot carrying the show poster",
					},
					at = "ZoneWhaleBell",
					lines = {
						{
							who = "Ana",
							hero = "A diver from the aquarium got caught in their nets! Get him up before his air runs out!",
							villain = "That bot's carrying some kind of poster. Catch it and we'll know who's behind this.",
						},
					},
				},
				-- 4. The twist: the robot sub
				{
					hero = {
						kind = "find",
						range = { 60, 160 },
						witness = true,
						text = "Find the diver who saw the monster up close",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Sell the show poster to a rival park",
					},
					at = "ZoneWhaleBell",
					scene = "cityWatch",
					lines = {
						{
							who = "patch",
							hero = "The monster's a robot sub with speakers! It belongs to the Barnacle Baron, of the Splash Kingdom!",
							villain = "PEBBLE THE WHALE, LIVE AT SPLASH KINGDOM! The Barnacle Baron wants the calf for his show!",
						},
						{
							who = "Ana",
							hero = "He's scaring the bay empty to catch Pebble for a water park? She belongs with her family!",
							villain = "The Barnacle Baron? Then his park's safe is full of ticket money for a show he can't put on.",
						},
					},
				},
				-- 5. Guard the family / hold the dock
				{
					hero = {
						kind = "hold",
						seconds = 20,
						radius = 12,
						text = "Guard the whale family while Ana calls Pebble",
					},
					villain = {
						kind = "hold",
						seconds = 20,
						radius = 10,
						text = "Hold the park's dock while your crew opens the safe",
					},
					at = "ZoneWhaleBell",
					lines = {
						{
							who = "barnacle",
							hero = "Calling her home? NO! Sub, ROAR! Louder! Scare the whole family off!",
							villain = "My safe! My season's takings! Divers, back to the park, NOW!",
						},
					},
				},
				-- 6. The sub's speakers / the show plans
				{
					hero = {
						kind = "fight",
						squads = { { "Diver", 3 }, { "TorpedoSentry", 2 } },
						range = { 60, 150 },
						text = "Wreck the roaring sub's speaker guards",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 60, 180 },
						guards = { "Anchor", 1 },
						text = "Grab the three show plans from his sub",
					},
					at = "ZoneWhaleBell",
					lines = {
						{
							who = "patch",
							hero = "His sub's speakers sit behind torpedo sentries. Break the guard and the roaring stops!",
							villain = "His whole show is planned out in his sub. Three folders. Grab them all.",
						},
					},
				},
				-- 7. The papers / the getaway
				{
					hero = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Take the diver's word to the papers",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Outswim his sentries to the rival park",
					},
					at = "ZoneWhaleBell",
					lines = {
						{
							who = "lodestar",
							hero = "The papers will run it. But the Barnacle Baron is on the shelf in a deep-sea rig, and he's furious.",
							villain = "The rival park paid well. The Barnacle Baron is on the shelf in a deep-sea rig, out for you.",
						},
					},
				},
				-- 8. The finale: the Barnacle Baron on the shelf
				{
					hero = {
						kind = "finale",
						enemy = "Anchor",
						dress = "Barnacle",
						hpMult = 9,
						adds = { { "Diver", 3 } },
						range = { 40, 100 },
						text = "Stop the Barnacle Baron and free the bay",
						villainText = "Topple the Barnacle Baron and keep his take",
					},
					villain = "same",
					at = "ZoneWhaleBell",
					lines = {
						{
							who = "barnacle",
							hero = "That calf would have sold out every show for ten years! You've sunk my season!",
							villain = "My takings, my plans, my show! I'll have you in a tank by sundown!",
						},
					},
				},
			},
		},
		-- 2026-11-24 (Lane B, Everything Left 54: Old Town's fourth district chain): The Lost Reel. The Starlight
		-- Cinema found the only copy of a lost silent classic in its cellar and wants to show it for one
		-- night. But every screening goes wrong: the lights die, the film snaps and something howls in the stalls.
		-- The twist lands at step 4: the "curse" is a crew of robots run by Sterling Crowe, the city's top film
		-- critic, who means to steal the reel and show it as his own great find. The Vigil save the audience, keep
		-- the reel safe and put on the show; the Dread Syndicate steal the reel first and sell it to a collector.
		-- Both face the Critic on the cinema's roof.
		{
			id = "LostReel",
			bit = 55,
			name = "The Lost Reel",
			layer = "district",
			district = "OldTown",
			giver = "Benji",
			site = "ZoneStarlight",
			unlock = { story = 3, level = 12 }, -- after Act 1's third mission
			villain = { name = "THE CRITIC", title = "TWO THUMBS DOWN" },
			reward = { share = 3, title = "Reel Hero" },
			blurb = {
				hero = "Old Town's last cinema found a lost classic film, and every screening goes wrong.",
				villain = "Old Town's last cinema owns the only copy of a lost film. Collectors would pay plenty.",
			},
			lines = {
				offer = {
					hero = "We found a lost film in our cellar, and every time we show it something goes wrong. Help?",
					villain = "We found the only copy of a lost film, and someone keeps trying to grab it. Interested?",
				},
				resume = {
					hero = "The show must go on. Let's go.",
					villain = "The reel's still in play. Let's go.",
				},
				done = {
					hero = "A full house, a happy crowd and the film saved. Free popcorn for life, hero!",
					villain = "The reel's gone, the critic's gone. Just leave my projector alone, okay?",
				},
			},
			steps = {
				-- 1. Benji at the Starlight
				{
					hero = { kind = "talk", text = "Meet Benji at the Starlight Cinema" },
					villain = { kind = "talk", text = "Get Benji's tip at the Starlight Cinema" },
					at = "ZoneStarlight",
					lines = {
						{
							who = "Benji",
							hero = "Every screening, the lights die and the film snaps. People say the old place is cursed.",
							villain = "Somebody wants that reel badly. Every show, a fresh accident right by the booth.",
						},
						{
							who = "patch",
							hero = "Robots are creeping through the stalls right now! Scrap them before the crowd panics!",
							villain = "Their robots dropped film tins in the alley. Grab them before they come back!",
						},
					},
				},
				-- 2. The creepers / the tins
				{
					hero = {
						kind = "fight",
						home = true,
						squads = { { "SneakBot", 3 }, { "BurglarBot", 1 } },
						text = "Scrap the robots creeping through the stalls",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "SparkDrone", 2 },
						text = "Grab three film tins from the alley",
					},
					at = "ZoneStarlight",
					lines = {
						{
							who = "critic",
							text = "Dreadful pacing. Weak plot. And the hero? One star. At best.",
						},
					},
				},
				-- 3. The balcony / the courier
				{
					hero = {
						kind = "carry",
						range = { 60, 140 },
						text = "Fly a moviegoer down from the broken balcony",
					},
					villain = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Catch the courier bot with the review draft",
					},
					at = "ZoneStarlight",
					lines = {
						{
							who = "Benji",
							hero = "The balcony rail snapped in the dark! Someone's hanging off the edge up there!",
							villain = "That bot's carrying a typed review of a film nobody's seen yet. Catch it!",
						},
					},
				},
				-- 4. The twist: the Critic
				{
					hero = {
						kind = "photo",
						count = 3,
						range = { 30, 120 },
						text = "Photograph the three hidden blackout boxes",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Sell the review to a gossip paper",
					},
					at = "ZoneStarlight",
					scene = "cityWatch",
					lines = {
						{
							who = "patch",
							hero = "Blackout boxes on a timer! Signed by Sterling Crowe, the critic! He wants the reel for himself!",
							villain = "The review calls it Sterling Crowe's own great find! The critic means to steal the reel!",
						},
						{
							who = "Benji",
							hero = "He's wrecking our shows so he can grab the film and take the credit? That's low.",
							villain = "Crowe! Then his screening room is full of everything his robots have grabbed so far.",
						},
					},
				},
				-- 5. Guard the booth / hold the roof
				{
					hero = {
						kind = "hold",
						seconds = 20,
						radius = 12,
						text = "Guard the booth while Benji threads the reel",
					},
					villain = {
						kind = "hold",
						seconds = 20,
						radius = 10,
						high = true,
						text = "Hold the roof while your crew empties his room",
					},
					at = "ZoneStarlight",
					lines = {
						{
							who = "critic",
							hero = "Threading it already? Cut! CUT! Robots, stop that projector!",
							villain = "My screening room! My collection! You have no taste at all!",
						},
					},
				},
				-- 6. The usher / the reel
				{
					hero = {
						kind = "find",
						range = { 40, 140 },
						witness = true,
						text = "Find the usher who saw Crowe in the booth",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "ShieldBearer", 1 },
						text = "Grab the lost film's three reels",
					},
					at = "ZoneStarlight",
					lines = {
						{
							who = "patch",
							hero = "An usher saw a man in a velvet jacket by the booth. She's hiding nearby. Find her!",
							villain = "The film comes in three reels, and Benji hid them round the block. Grab them all.",
						},
					},
				},
				-- 7. The papers / the getaway
				{
					hero = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Take the photos and her word to the papers",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Outrun his drones to your collector",
					},
					at = "ZoneStarlight",
					lines = {
						{
							who = "lodestar",
							hero = "The papers will print it. But Crowe's on the cinema roof in a robot rig, and he's furious.",
							villain = "The collector paid in full. Crowe's on the cinema roof in a robot rig, out for you.",
						},
					},
				},
				-- 8. The finale: the Critic on the roof
				{
					hero = {
						kind = "finale",
						enemy = "Captain",
						dress = "Critic",
						hpMult = 15,
						adds = { { "SneakBot", 3 }, { "ShieldBearer", 1 } },
						range = { 40, 120 },
						text = "Stop the Critic and save the show",
						villainText = "Topple the Critic and keep the reel",
					},
					villain = "same",
					at = "ZoneStarlight",
					lines = {
						{
							who = "critic",
							hero = "That film would have made MY name! Zero stars for you. Zero!",
							villain = "That reel was MY discovery! Your performance ends here, thief!",
						},
					},
				},
			},
		},
		-- 2026-11-24 (Lane B, Everything Left 54: a fifth Coast chain): The Sandcastle Contest. Kai, the best young
		-- sand sculptor on the coast, wants to win the summer contest and its golden shovel. But every night the
		-- best castles on the beach are flattened, and the locals blame the tide. The twist lands at step 4: the
		-- wreckers are robot crabs run by Sir Sandford Gritt, ten summers the champion, who would rather crush
		-- his rivals than lose. The Vigil guard the castles, show the judges and let the best castle win; the Dread
		-- Syndicate steal the golden shovel and the prize pot. Both face Gritt on the beach.
		{
			id = "Sandcastle",
			bit = 56,
			name = "The Sandcastle Contest",
			layer = "district",
			district = "Coast",
			giver = "Kai",
			site = "ZoneCastleBeach",
			unlock = { story = 3, level = 20 }, -- after Act 1's third mission, at the coast's level floor
			villain = { name = "SIR SANDFORD GRITT", title = "TEN-TIME CHAMPION" },
			reward = { share = 3, title = "Sand Master" },
			blurb = {
				hero = "Every night the beach's best sandcastles are flattened. The tide? Kai doesn't think so.",
				villain = "The beach's sandcastle contest has a golden shovel and a fat prize pot. Easy pickings.",
			},
			lines = {
				offer = {
					hero = "Someone flattens the best castles every night before judging. Help me guard mine?",
					villain = "The contest prize sits in a tent on the beach all week. Want to know where it's kept?",
				},
				resume = {
					hero = "My castle's still standing. Let's keep it that way.",
					villain = "The prize tent's still full. Let's go.",
				},
				done = {
					hero = "First place! The golden shovel is mine, fair and square. Thanks, partner!",
					villain = "The prize is gone and so is Gritt. I'll win next year's on my own, thanks.",
				},
			},
			steps = {
				-- 1. Kai at the beach
				{
					hero = { kind = "talk", text = "Meet Kai at Castle Beach Pier" },
					villain = { kind = "talk", text = "Get Kai's tip at Castle Beach Pier" },
					at = "ZoneCastleBeach",
					lines = {
						{
							who = "Kai",
							hero = "Look at my castle! Twelve towers! Every night, the best ones get squashed flat.",
							villain = "The prize tent's guarded by robots at night. Funny thing to guard a shovel with.",
						},
						{
							who = "patch",
							hero = "Robot crabs are crawling up the beach right now! Scrap them before they reach the castles!",
							villain = "The crabs dropped a pile of crates by the dunes. Grab them before they come back!",
						},
					},
				},
				-- 2. The crabs / the crates
				{
					hero = {
						kind = "fight",
						home = true,
						squads = { { "BurglarBot", 3 }, { "ShieldBearer", 1 } },
						text = "Scrap the robot crabs on the beach",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "SparkDrone", 2 },
						text = "Grab three crates from the dunes",
					},
					at = "ZoneCastleBeach",
					lines = {
						{
							who = "gritt",
							text = "Squash them flat! Only ONE castle wins this beach, and it is MINE!",
						},
					},
				},
				-- 3. The judge / the courier
				{
					hero = {
						kind = "carry",
						range = { 60, 140 },
						text = "Fly the stranded judge off the sandbar",
					},
					villain = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Catch the courier bot with the scorecards",
					},
					at = "ZoneCastleBeach",
					lines = {
						{
							who = "Kai",
							hero = "The head judge got cut off by the tide on the sandbar! Get her back before it rises!",
							villain = "That bot's carrying the judges' scorecards. Catch it and see who's fixing the scores.",
						},
					},
				},
				-- 4. The twist: Sir Sandford Gritt
				{
					hero = {
						kind = "photo",
						count = 3,
						range = { 30, 120 },
						text = "Photograph the crab tracks to their nest",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Sell the fixed scorecards to a gossip paper",
					},
					at = "ZoneCastleBeach",
					scene = "cityWatch",
					lines = {
						{
							who = "patch",
							hero = "The tracks lead to Sir Sandford Gritt's beach hut! The champion is crushing his rivals!",
							villain = "Every scorecard gives Sir Sandford Gritt top marks! Ten wins in a row, all of them fixed!",
						},
						{
							who = "Kai",
							hero = "Sir Sandford? He's my hero! Was he ever any good, or did he squash everyone every year?",
							villain = "Gritt! Then the prize tent's been his piggy bank for ten summers. Go empty it.",
						},
					},
				},
				-- 5. Guard the castle / hold the tent
				{
					hero = {
						kind = "hold",
						seconds = 20,
						radius = 12,
						text = "Guard Kai's castle while the judges arrive",
					},
					villain = {
						kind = "hold",
						seconds = 20,
						radius = 10,
						high = true,
						text = "Hold the pier while your crew empties the tent",
					},
					at = "ZoneCastleBeach",
					lines = {
						{
							who = "gritt",
							hero = "Twelve towers? Show-off! Crabs, flatten it before the judges see it!",
							villain = "The prize tent! That's MY prize! I win it EVERY year!",
						},
					},
				},
				-- 6. The witness / the shovel
				{
					hero = {
						kind = "find",
						range = { 40, 140 },
						witness = true,
						text = "Find the lifeguard who saw Gritt's crabs",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "ShieldBearer", 1 },
						text = "Grab the golden shovel's three pieces",
					},
					at = "ZoneCastleBeach",
					lines = {
						{
							who = "patch",
							hero = "A lifeguard saw crabs scuttle into Gritt's hut at dawn. She's down the beach. Find her!",
							villain = "Gritt took the golden shovel apart and hid the pieces in the dunes. Grab them all.",
						},
					},
				},
				-- 7. The judges / the getaway
				{
					hero = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Take the photos and her word to the judges",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Outrun his drones to your buyer",
					},
					at = "ZoneCastleBeach",
					lines = {
						{
							who = "lodestar",
							hero = "The judges threw him out. But Gritt's on the beach in a sand-crab rig, and he's furious.",
							villain = "The shovel's sold. Gritt's on the beach in a sand-crab rig, and he's out for you.",
						},
					},
				},
				-- 8. The finale: Gritt on the beach
				{
					hero = {
						kind = "finale",
						enemy = "Grappler",
						dress = "Gritt",
						hpMult = 21,
						adds = { { "BurglarBot", 3 }, { "ShieldBearer", 1 } },
						range = { 40, 120 },
						text = "Stop Sir Sandford Gritt for good",
						villainText = "Topple Gritt and keep the prize",
					},
					villain = "same",
					at = "ZoneCastleBeach",
					lines = {
						{
							who = "gritt",
							hero = "Ten summers I've been champion! You won't take number eleven from me!",
							villain = "My shovel! My prize! I'll bury you up to your nose in sand!",
						},
					},
				},
			},
		},
		-- 2026-11-25 (Lane B, Everything Left 54: a fifth Farmland chain): The Honey Heist. Old Abe's clover honey wins
		-- the county blue ribbon every year, and every night now his hives go missing, carried off over the fields
		-- by something that hums. The twist lands at step 4: the hive thieves are drones run by Baroness Buzz of
		-- BuzzCo Candy, whose "pure honey" bars are syrup, and who wants Abe's bees to make the real thing in her
		-- factory. The Vigil bring the hives home and show the county her labels lie; the Dread Syndicate raid her
		-- factory vault and sell her secret recipe. Both face Baroness Buzz over the clover.
		{
			id = "HoneyHeist",
			bit = 57,
			name = "The Honey Heist",
			layer = "district",
			district = "Farmland",
			giver = "Abe",
			site = "ZoneApiary",
			unlock = { story = 3, level = 16 }, -- after Act 1's third mission, at Farmland's level floor
			villain = { name = "BARONESS BUZZ", title = "QUEEN OF BUZZCO CANDY" },
			reward = { share = 3, title = "Bee Keeper" },
			blurb = {
				hero = "Old Abe's prize beehives vanish every night, carried off by something that hums.",
				villain = "Someone steals beehives off Clover Hill every night. Bees must pay better than you think.",
			},
			lines = {
				offer = {
					hero = "Every night another hive is gone, and something hums over the clover. Help an old man?",
					villain = "Something steals my hives every night. Whoever it is, they're making money. Interested?",
				},
				resume = {
					hero = "The hives are still out there. Let's go.",
					villain = "The hive thieves are humming again. Let's go.",
				},
				done = {
					hero = "Every hive home and humming. The first jar of the season is yours, hero.",
					villain = "Her vault's empty and my bees are home. Leave the hives be, and we're square.",
				},
			},
			steps = {
				-- 1. Abe at the apiary
				{
					hero = { kind = "talk", text = "Meet Old Abe at Clover Hill Apiary" },
					villain = { kind = "talk", text = "Get Old Abe's tip at Clover Hill Apiary" },
					at = "ZoneApiary",
					lines = {
						{
							who = "Abe",
							hero = "Forty years I've kept bees. Never lost a hive. Now three a night, gone without a trace.",
							villain = "Whoever takes my hives knows bees. They take the best ones and leave the rest.",
						},
						{
							who = "patch",
							hero = "Drones are lifting a hive off the field right now! Scrap them before they fly off!",
							villain = "The drones dropped honey crates in the clover. Grab them before they come back!",
						},
					},
				},
				-- 2. The drones / the crates
				{
					hero = {
						kind = "fight",
						home = true,
						squads = { { "SparkDrone", 3 }, { "ShieldBearer", 1 } },
						text = "Scrap the drones lifting the hives",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "SparkDrone", 2 },
						text = "Grab three honey crates from the clover",
					},
					at = "ZoneApiary",
					lines = {
						{
							who = "buzz",
							text = "Gently with the bees, my darlings! Every one of them is worth its weight in gold.",
						},
					},
				},
				-- 3. The swarm / the courier
				{
					hero = {
						kind = "carry",
						range = { 60, 140 },
						text = "Fly a hive back from the windmill roof",
					},
					villain = {
						kind = "chase",
						enemy = "SparkDrone",
						hops = 5,
						speed = 24,
						text = "Catch the drone carrying the delivery list",
					},
					at = "ZoneApiary",
					lines = {
						{
							who = "Abe",
							hero = "A drone dropped a hive on the windmill roof! Bring it down before it falls!",
							villain = "That drone carries a delivery list. Catch it and we'll know where my hives go.",
						},
					},
				},
				-- 4. The twist: Baroness Buzz
				{
					hero = {
						kind = "photo",
						count = 3,
						range = { 30, 120 },
						text = "Photograph the logos on three stolen hives",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Sell the delivery list to a rival candy maker",
					},
					at = "ZoneApiary",
					scene = "cityWatch",
					lines = {
						{
							who = "patch",
							hero = "BuzzCo Candy! Baroness Buzz sells 'pure honey' bars that are all syrup, and she wants real bees!",
							villain = "Every hive goes to BuzzCo Candy! Baroness Buzz's bars are fake, and her vault is full!",
						},
						{
							who = "Abe",
							hero = "She's stealing my bees to make her fake bars honest? Ask first, you crook!",
							villain = "Baroness Buzz! Then her factory vault holds everything my bees ever made her.",
						},
					},
				},
				-- 5. Guard the hives / hold the factory roof
				{
					hero = {
						kind = "hold",
						seconds = 20,
						radius = 12,
						text = "Guard the hives while Abe calms the bees",
					},
					villain = {
						kind = "hold",
						seconds = 20,
						radius = 10,
						high = true,
						text = "Hold the barn roof while your crew hits her vault",
					},
					at = "ZoneApiary",
					lines = {
						{
							who = "buzz",
							hero = "Calming them? Drones, take every hive on that hill, NOW!",
							villain = "My vault! My recipe! Drones, home to the factory this instant!",
						},
					},
				},
				-- 6. The witness / the recipe
				{
					hero = {
						kind = "find",
						range = { 40, 140 },
						witness = true,
						text = "Find the farmhand who saw the drones load up",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "ShieldBearer", 1 },
						text = "Grab the three pages of her recipe",
					},
					at = "ZoneApiary",
					lines = {
						{
							who = "patch",
							hero = "A farmhand saw a BuzzCo truck meet the drones at dawn. She's hiding nearby. Find her!",
							villain = "Her secret recipe is split in three and hidden round the farms. Grab them all.",
						},
					},
				},
				-- 7. The county / the getaway
				{
					hero = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Take the photos and her word to the county fair board",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Outrun her drones to your buyer",
					},
					at = "ZoneApiary",
					lines = {
						{
							who = "lodestar",
							hero = "The fair board banned BuzzCo. But the Baroness is over the clover in a drone rig, furious.",
							villain = "The recipe's sold. The Baroness is over the clover in a drone rig, and she's out for you.",
						},
					},
				},
				-- 8. The finale: Baroness Buzz over the clover
				{
					hero = {
						kind = "finale",
						enemy = "Interceptor",
						dress = "Buzz",
						hpMult = 62,
						adds = { { "SparkDrone", 3 }, { "ShieldBearer", 1 } },
						range = { 40, 120 },
						text = "Stop Baroness Buzz and free the bees",
						villainText = "Topple Baroness Buzz and keep the gold",
					},
					villain = "same",
					at = "ZoneApiary",
					lines = {
						{
							who = "buzz",
							hero = "Real honey in every BuzzCo bar would have made me queen of candy! You've ruined it!",
							villain = "My recipe, my vault, my bees! I'll sting you so hard you'll see stars!",
						},
					},
				},
			},
		},
		-- 2026-11-26 (Lane B, Everything Left 54: a fifth Suburbs chain): The Science Fair. Theo's science club has
		-- built a pocket weather station for the county science fair, but every week the best kids' inventions go
		-- missing from garages and classrooms. The twist lands at step 4: the thief is Doctor Dazzle, the TV
		-- science showman, whose "brand new" gadgets on his show are the stolen kids' projects with his name on
		-- them. The Vigil get the inventions back and show the fair who built them; the Dread Syndicate rob his
		-- studio and sell his gadget line to a toy company. Both face Doctor Dazzle at the Maker Club.
		{
			id = "ScienceFair",
			bit = 58,
			name = "The Science Fair",
			layer = "district",
			district = "Suburbs",
			giver = "Theo",
			site = "ZoneMakerClub",
			unlock = { story = 3, level = 10 }, -- after Act 1's third mission
			villain = { name = "DOCTOR DAZZLE", title = "STAR OF SCIENCE TV" },
			reward = { share = 3, title = "Fair Scientist" },
			blurb = {
				hero = "The best kids' science fair projects keep vanishing, and the fair is in a week.",
				villain = "Someone steals kids' inventions all over the Suburbs. Gadgets that good sell high.",
			},
			lines = {
				offer = {
					hero = "Somebody steals the best science fair projects, and ours is next. Help us guard it?",
					villain = "Somebody steals kids' inventions and sells them somewhere. Want to find out where?",
				},
				resume = {
					hero = "Our weather station's still here. Let's keep it that way.",
					villain = "The thief's still out there. Let's go.",
				},
				done = {
					hero = "First prize, with our own names on it! You're an honorary club member forever.",
					villain = "His studio's empty and our station's safe. Don't touch the club again, deal?",
				},
			},
			steps = {
				-- 1. Theo at the Maker Club
				{
					hero = { kind = "talk", text = "Meet Theo at the Maker Club" },
					villain = { kind = "talk", text = "Get Theo's tip at the Maker Club" },
					at = "ZoneMakerClub",
					lines = {
						{
							who = "Theo",
							hero = "Five clubs lost their projects this month. Ours makes real rain clouds. It's next, I know it.",
							villain = "The thief only takes the best ones. Whoever it is knows exactly what to look for.",
						},
						{
							who = "patch",
							hero = "Robots are creeping up to the garage right now! Scrap them before they grab the station!",
							villain = "Their robots stashed stolen projects behind the shops. Grab them before they come back!",
						},
					},
				},
				-- 2. The creepers / the stash
				{
					hero = {
						kind = "fight",
						home = true,
						squads = { { "SneakBot", 3 }, { "BurglarBot", 1 } },
						text = "Scrap the robots creeping on the garage",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "SparkDrone", 2 },
						text = "Grab three stolen projects behind the shops",
					},
					at = "ZoneMakerClub",
					lines = {
						{
							who = "dazzle",
							text = "Gently now! These little marvels are next season's big reveals!",
						},
					},
				},
				-- 3. The runaway project / the courier
				{
					hero = {
						kind = "carry",
						range = { 60, 140 },
						text = "Fly a runaway rocket project back down",
					},
					villain = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Catch the courier bot with the gadget list",
					},
					at = "ZoneMakerClub",
					lines = {
						{
							who = "Theo",
							hero = "The robots knocked Nia's bottle rocket loose and it's stuck on a chimney! Get it down!",
							villain = "That bot carries a list of gadgets with prices on them. Catch it and we'll know the buyer.",
						},
					},
				},
				-- 4. The twist: Doctor Dazzle
				{
					hero = {
						kind = "photo",
						count = 3,
						range = { 30, 120 },
						text = "Photograph the TV studio marks on three robots",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Sell the gadget list to a gossip show",
					},
					at = "ZoneMakerClub",
					scene = "cityWatch",
					lines = {
						{
							who = "patch",
							hero = "Doctor Dazzle's studio robots! His 'brand new' TV gadgets are the kids' stolen projects!",
							villain = "Every gadget on the list is on Doctor Dazzle's show next month, with his name on it!",
						},
						{
							who = "Theo",
							hero = "Doctor Dazzle? I watch him every week! He's been stealing from KIDS this whole time?",
							villain = "Doctor Dazzle! Then his studio is full of every project he ever took.",
						},
					},
				},
				-- 5. Guard the station / hold the roof
				{
					hero = {
						kind = "hold",
						seconds = 20,
						radius = 12,
						text = "Guard the weather station while it's packed",
					},
					villain = {
						kind = "hold",
						seconds = 20,
						radius = 10,
						high = true,
						text = "Hold the garage roof while your crew hits his studio",
					},
					at = "ZoneMakerClub",
					lines = {
						{
							who = "dazzle",
							hero = "Packing it up? Not before my cameras get it! Robots, grab that station!",
							villain = "My studio! My gadgets! You can't steal what I stole fair and square!",
						},
					},
				},
				-- 6. The witness / the prototypes
				{
					hero = {
						kind = "find",
						range = { 40, 140 },
						witness = true,
						text = "Find the camera operator who quit his show",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "ShieldBearer", 1 },
						text = "Grab his three best prototypes",
					},
					at = "ZoneMakerClub",
					lines = {
						{
							who = "patch",
							hero = "A camera operator quit when she saw the kids' names scratched off. She's nearby. Find her!",
							villain = "His three best prototypes are in his trucks round the block. Grab them all.",
						},
					},
				},
				-- 7. The fair / the getaway
				{
					hero = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Take the photos and her word to the fair judges",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Outrun his drones to the toy company",
					},
					at = "ZoneMakerClub",
					lines = {
						{
							who = "lodestar",
							hero = "The judges know the truth. But Dazzle's at the Maker Club in a show rig, and he's furious.",
							villain = "The toy company paid well. Dazzle's at the Maker Club in a show rig, and he's out for you.",
						},
					},
				},
				-- 8. The finale: Doctor Dazzle at the Maker Club
				{
					hero = {
						kind = "finale",
						enemy = "Captain",
						dress = "Dazzle",
						hpMult = 14,
						adds = { { "SneakBot", 3 }, { "ShieldBearer", 1 } },
						range = { 40, 120 },
						text = "Stop Doctor Dazzle and give the kids credit",
						villainText = "Topple Doctor Dazzle and keep his gadgets",
					},
					villain = "same",
					at = "ZoneMakerClub",
					lines = {
						{
							who = "dazzle",
							hero = "Nobody watches a show about children's homework! I made those gadgets famous!",
							villain = "My gadget line! My ratings! Prepare for a truly SHOCKING finale!",
						},
					},
				},
			},
		},
		-- 2026-11-26 (Lane B, Everything Left 54: Radio Hill's fourth chain): The Stargazers. Luna's astronomy club
		-- watches the sky from Radio Hill, and lately "meteor showers" fall every night, while robots chase the
		-- stargazers off the hill. The twist lands at step 4: the showers are drones dropping painted rocks, and
		-- the man behind them is Rex Rockwell, Mister Meteor, who sells the rocks as real meteorites by the
		-- thousand and can't have telescopes watching his drones. The Vigil catch the drones on camera and keep
		-- the club's night sky; the Dread Syndicate raid his warehouse and sell his customer list. Both face
		-- Mister Meteor on the hill.
		{
			id = "Stargazers",
			bit = 59,
			name = "The Stargazers",
			layer = "district",
			district = "RadioHill",
			giver = "Luna",
			site = "ZoneStarLookout",
			unlock = { story = 3, level = 14 }, -- after Act 1's third mission, at Radio Hill's level floor
			villain = { name = "MISTER METEOR", title = "KING OF SPACE ROCKS" },
			reward = { share = 3, title = "Star Watcher" },
			blurb = {
				hero = "Meteor showers fall over Radio Hill every night, and robots chase the stargazers away.",
				villain = "Someone sells 'real meteorites' by the thousand. Space rocks that cheap smell like money.",
			},
			lines = {
				offer = {
					hero = "Meteors every night, and robots keep chasing us off the hill. Help us watch the sky?",
					villain = "Funny meteors fall here every night, and someone sells them by the crate. Curious?",
				},
				resume = {
					hero = "The sky's still falling. Let's go.",
					villain = "The rocks are still falling. Let's go.",
				},
				done = {
					hero = "Clear skies, real stars, and our telescopes back on the hill. You're a true star!",
					villain = "His rocks are gone and so is he. Leave our telescopes alone, and we're even.",
				},
			},
			steps = {
				-- 1. Luna at the lookout
				{
					hero = { kind = "talk", text = "Meet Luna at the Star Lookout" },
					villain = { kind = "talk", text = "Get Luna's tip at the Star Lookout" },
					at = "ZoneStarLookout",
					lines = {
						{
							who = "Luna",
							hero = "Real meteors don't fall at nine o'clock sharp every night. And they don't land in piles.",
							villain = "Every night, rocks fall right where robots wait to scoop them up. That's no shower.",
						},
						{
							who = "patch",
							hero = "Robots are chasing the club off the terrace right now! Scrap them before they wreck the scopes!",
							villain = "The robots stacked crates of fallen rocks on the slope. Grab them before they come back!",
						},
					},
				},
				-- 2. The chasers / the crates
				{
					hero = {
						kind = "fight",
						home = true,
						squads = { { "BurglarBot", 3 }, { "ShieldBearer", 1 } },
						text = "Scrap the robots chasing the club",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "SparkDrone", 2 },
						text = "Grab three crates of fallen rocks",
					},
					at = "ZoneStarLookout",
					lines = {
						{
							who = "meteor",
							text = "No telescopes, no peeking! Tonight's show is for paying customers only!",
						},
					},
				},
				-- 3. The telescope / the courier
				{
					hero = {
						kind = "carry",
						range = { 60, 140 },
						text = "Fly the club's big telescope back up the hill",
					},
					villain = {
						kind = "chase",
						enemy = "SparkDrone",
						hops = 5,
						speed = 24,
						text = "Catch the drone carrying the order book",
					},
					at = "ZoneStarLookout",
					lines = {
						{
							who = "Luna",
							hero = "They knocked our big telescope down the slope! We can't watch anything without it!",
							villain = "That drone carries an order book. Catch it and we'll know who sells the rocks.",
						},
					},
				},
				-- 4. The twist: Mister Meteor
				{
					hero = {
						kind = "photo",
						count = 3,
						range = { 30, 120 },
						text = "Photograph three drones dropping the rocks",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Sell the order book to a rival shop",
					},
					at = "ZoneStarLookout",
					scene = "cityWatch",
					lines = {
						{
							who = "patch",
							hero = "Drones dropping painted rocks! Every one is stamped for Mister Meteor's souvenir shops!",
							villain = "Ten thousand 'real meteorites' sold! Mister Meteor paints rocks and drops them himself!",
						},
						{
							who = "Luna",
							hero = "He chases us off so no telescope sees his drones? That's why the sky's been fake!",
							villain = "Mister Meteor! Then his warehouse is full of rocks AND the money they made.",
						},
					},
				},
				-- 5. Guard the scopes / hold the summit
				{
					hero = {
						kind = "hold",
						seconds = 20,
						radius = 12,
						text = "Guard the telescopes while Luna films the sky",
					},
					villain = {
						kind = "hold",
						seconds = 20,
						radius = 10,
						high = true,
						text = "Hold the hill while your crew hits his warehouse",
					},
					at = "ZoneStarLookout",
					lines = {
						{
							who = "meteor",
							hero = "Filming? Oh no you don't! Robots, knock out every lens on that hill!",
							villain = "My warehouse! My stock! Those are genuine space rocks, I tell you!",
						},
					},
				},
				-- 6. The witness / the paint
				{
					hero = {
						kind = "find",
						range = { 40, 140 },
						witness = true,
						text = "Find the shop clerk who painted the rocks",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "ShieldBearer", 1 },
						text = "Grab three tins of his secret 'space' paint",
					},
					at = "ZoneStarLookout",
					lines = {
						{
							who = "patch",
							hero = "A shop clerk spent all summer painting rocks. She quit and she's hiding nearby. Find her!",
							villain = "His sparkly 'space' paint is the whole trick. Three tins hidden on the hill. Grab them.",
						},
					},
				},
				-- 7. The planetarium / the getaway
				{
					hero = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Take the photos and her word to the planetarium",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Outrun his drones to your buyer",
					},
					at = "ZoneStarLookout",
					lines = {
						{
							who = "lodestar",
							hero = "The planetarium will tell the city. But Mister Meteor's on the hill in a rocket rig, furious.",
							villain = "The list is sold. Mister Meteor's on the hill in a rocket rig, and he's out for you.",
						},
					},
				},
				-- 8. The finale: Mister Meteor on the hill
				{
					hero = {
						kind = "finale",
						enemy = "Interceptor",
						dress = "Meteor",
						hpMult = 54,
						adds = { { "SparkDrone", 3 }, { "ShieldBearer", 1 } },
						range = { 40, 120 },
						text = "Stop Mister Meteor and clear the sky",
						villainText = "Topple Mister Meteor and keep his take",
					},
					villain = "same",
					at = "ZoneStarLookout",
					lines = {
						{
							who = "meteor",
							hero = "People WANT a piece of the sky! I just helped the sky along a little!",
							villain = "My stock, my list, my fortune! Prepare for a direct hit!",
						},
					},
				},
			},
		},
		-- 2026-11-26 (Lane B, Everything Left 54: a fifth Old Quarry chain): The Rock Concert. Jojo's crew is
		-- putting on a free concert in the Old Quarry, the terraces for seats. But cables get cut, lights fall and
		-- "rockfalls" scare the fans away. The twist lands at step 4: the accidents are robots run by Maxx Volume,
		-- the stadium promoter, whose own show the same night is half empty while the free one is full. The Vigil
		-- keep the fans safe and the show on; the Dread Syndicate rob his box office and sell his star's set list.
		-- Both face Maxx Volume on the quarry floor.
		{
			id = "RockConcert",
			bit = 60,
			name = "The Rock Concert",
			layer = "district",
			district = "OldQuarry",
			giver = "Jojo",
			site = "ZoneQuarryStage",
			unlock = { story = 3, level = 23 }, -- after Act 1's third mission, past the Old Quarry's level floor
			villain = { name = "MAXX VOLUME", title = "THE PROMOTER" },
			reward = { share = 3, title = "Show Saver" },
			blurb = {
				hero = "A free concert in the Old Quarry keeps going wrong: cut cables, falling lights, rockfalls.",
				villain = "A free quarry concert keeps going wrong, and a stadium across town sells more tickets.",
			},
			lines = {
				offer = {
					hero = "Our free show keeps falling apart, and it's no accident. Help us keep it running?",
					villain = "Every time our show goes wrong, somebody's stadium sells more seats. Want to find out who?",
				},
				resume = {
					hero = "The band's still tuning up. Let's go.",
					villain = "The sabotage crew's still out there. Let's go.",
				},
				done = {
					hero = "Listen to that crowd! Best show this quarry ever had, and you're on the guest list forever.",
					villain = "His box office is empty and our show's still free. Stay away from my stage, okay?",
				},
			},
			steps = {
				-- 1. Jojo at the stage
				{
					hero = { kind = "talk", text = "Meet Jojo at the Quarry Stage" },
					villain = { kind = "talk", text = "Get Jojo's tip at the Quarry Stage" },
					at = "ZoneQuarryStage",
					lines = {
						{
							who = "Jojo",
							hero = "Three shows, three disasters. Cables cut clean, a light rig dropped, and now 'rockfalls'.",
							villain = "Every disaster hits right before the band plays. Somebody wants this crowd gone.",
						},
						{
							who = "patch",
							hero = "Robots are cutting the stage cables right now! Scrap them before the show goes dark!",
							villain = "Their robots dropped cases of gear behind the stage. Grab them before they come back!",
						},
					},
				},
				-- 2. The cable cutters / the cases
				{
					hero = {
						kind = "fight",
						home = true,
						squads = { { "SneakBot", 3 }, { "BurglarBot", 1 } },
						text = "Scrap the robots cutting the stage cables",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "SparkDrone", 2 },
						text = "Grab three gear cases behind the stage",
					},
					at = "ZoneQuarryStage",
					lines = {
						{
							who = "volume",
							text = "Cut it all! Nobody plays a free show on MY night!",
						},
					},
				},
				-- 3. The light rig / the courier
				{
					hero = {
						kind = "carry",
						range = { 60, 140 },
						text = "Fly a stagehand off the swaying light rig",
					},
					villain = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Catch the courier bot with the ticket stubs",
					},
					at = "ZoneQuarryStage",
					lines = {
						{
							who = "Jojo",
							hero = "The light rig's swaying with a stagehand on top of it! Get him down before it drops!",
							villain = "That bot carries a bag of stadium ticket stubs. Catch it and we'll see who sold them.",
						},
					},
				},
				-- 4. The twist: Maxx Volume
				{
					hero = {
						kind = "photo",
						count = 3,
						range = { 30, 120 },
						text = "Photograph three fake rockfall charges",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Sell the ticket stubs to a music paper",
					},
					at = "ZoneQuarryStage",
					scene = "cityWatch",
					lines = {
						{
							who = "patch",
							hero = "Fake rockfall charges stamped for Maxx Volume's crew! His stadium show is the same night!",
							villain = "Maxx Volume's stadium show is half empty! Every ticket he sells is one we didn't take!",
						},
						{
							who = "Jojo",
							hero = "He'd scare a whole crowd half to death to fill his seats? That's not rock and roll!",
							villain = "Maxx Volume! Then his box office is stuffed with tonight's cash. Go and get it.",
						},
					},
				},
				-- 5. Guard the crowd / hold the terrace
				{
					hero = {
						kind = "hold",
						seconds = 20,
						radius = 12,
						text = "Guard the crowd while the band plays",
					},
					villain = {
						kind = "hold",
						seconds = 20,
						radius = 10,
						high = true,
						text = "Hold the terrace while your crew hits his box office",
					},
					at = "ZoneQuarryStage",
					lines = {
						{
							who = "volume",
							hero = "They're PLAYING? Turn it off! Robots, pull every plug in that quarry!",
							villain = "My box office! My take! Somebody stop those thieves!",
						},
					},
				},
				-- 6. The witness / the set list
				{
					hero = {
						kind = "find",
						range = { 40, 140 },
						witness = true,
						text = "Find the sound tech who quit his crew",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "ShieldBearer", 1 },
						text = "Grab his star's three secret songs",
					},
					at = "ZoneQuarryStage",
					lines = {
						{
							who = "patch",
							hero = "A sound tech quit Volume's crew tonight. She saw the charges planted. She's nearby. Find her!",
							villain = "His star's new songs are on three tapes hidden round the quarry. Grab them all.",
						},
					},
				},
				-- 7. The papers / the getaway
				{
					hero = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Take the photos and her word to the papers",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Outrun his drones to the rival label",
					},
					at = "ZoneQuarryStage",
					lines = {
						{
							who = "lodestar",
							hero = "The papers will print it. But Volume's in the quarry in a speaker rig, and he's furious.",
							villain = "The label paid. Volume's in the quarry in a speaker rig, and he's out for you.",
						},
					},
				},
				-- 8. The finale: Maxx Volume on the quarry floor
				{
					hero = {
						kind = "finale",
						enemy = "Captain",
						dress = "Volume",
						hpMult = 18,
						adds = { { "SneakBot", 3 }, { "ShieldBearer", 1 } },
						range = { 40, 120 },
						text = "Stop Maxx Volume and save the show",
						villainText = "Topple Maxx Volume and keep the take",
					},
					villain = "same",
					at = "ZoneQuarryStage",
					lines = {
						{
							who = "volume",
							hero = "Free music? FREE? That's the worst idea I've ever heard! Time to turn it UP!",
							villain = "My cash, my songs, my star! Let's see you dance to THIS!",
						},
					},
				},
			},
		},
		-- 2026-11-26 (Lane B, Everything Left 54: a fifth Underwater chain): The Kelp Forest. Isla farms kelp on
		-- the Coral Shelf, and the sea otters that keep it healthy raise their pups in it. Whole rows are dying,
		-- and the harbour board blames a "blight" and wants to sell the shelf's fishing rights. The twist lands at
		-- step 4: there is no blight; Admiral Dredge's trawler bots drag nets through the kelp at night to clear it
		-- for his fleet. The Vigil save the pups, replant and expose him; the Dread Syndicate steal his catch logs
		-- and sell his fishing charts. Both face Admiral Dredge on the shelf.
		{
			id = "KelpForest",
			bit = 61,
			name = "The Kelp Forest",
			layer = "district",
			district = "Underwater",
			giver = "Isla",
			site = "ZoneKelpFarm",
			unlock = { story = 3, level = 15 }, -- after Act 1's third mission, past the Coral Shelf's floor
			villain = { name = "ADMIRAL DREDGE", title = "THE TRAWLER KING" },
			reward = { share = 3, title = "Kelp Keeper" },
			blurb = {
				hero = "Whole rows of Isla's kelp farm are dying, and the sea otters' pups are losing their home.",
				villain = "The shelf's kelp is dying, and somebody wants its fishing rights cheap. Who?",
			},
			lines = {
				offer = {
					hero = "My kelp is dying row by row, and the otter pups live in it. Help me find out why?",
					villain = "They say it's a blight. Blights don't come with boat schedules. Want to look closer?",
				},
				resume = {
					hero = "The pups are still out there. Let's go.",
					villain = "The trawler bots are back. Let's go.",
				},
				done = {
					hero = "The kelp's growing back and the pups are home. The otters will remember you, I promise.",
					villain = "His charts are sold and his fleet's stuck in port. Now leave my kelp alone, okay?",
				},
			},
			steps = {
				-- 1. Isla at the kelp farm
				{
					hero = { kind = "talk", text = "Meet Isla at her kelp farm" },
					villain = { kind = "talk", text = "Get Isla's tip at the kelp farm" },
					at = "ZoneKelpFarm",
					lines = {
						{
							who = "Isla",
							hero = "Every morning another row is flattened, roots and all. That's no blight I've ever seen.",
							villain = "The rows die only on nights the harbour's quiet. Blights don't wait for quiet.",
						},
						{
							who = "patch",
							hero = "Robot divers are hacking at the kelp lines right now! Scrap them before the row falls!",
							villain = "Their divers dropped sealed crates in the kelp. Grab them before they swim back!",
						},
					},
				},
				-- 2. The kelp cutters / the crates
				{
					hero = {
						kind = "fight",
						squads = { { "Diver", 4 }, { "Anchor", 1 } },
						range = { 60, 150 },
						text = "Scrap the robot divers cutting the kelp",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 60, 180 },
						guards = { "Diver", 2 },
						text = "Grab three sealed crates out of the kelp",
					},
					at = "ZoneKelpFarm",
					lines = {
						{
							who = "dredge",
							text = "Clear it all! Every stalk of that weed is in my fleet's way!",
						},
					},
				},
				-- 3. The otter pup / the courier
				{
					hero = {
						kind = "carry",
						range = { 60, 140 },
						text = "Swim a tangled kelp diver up to the boat",
					},
					villain = {
						kind = "chase",
						enemy = "Diver",
						hops = 5,
						speed = 20,
						text = "Catch the diver bot with the catch log",
					},
					at = "ZoneKelpFarm",
					lines = {
						{
							who = "Isla",
							hero = "Tomas went in after a pup and he's caught in a cut line! The pup's free, now get Tomas!",
							villain = "That bot carries the fleet's catch log. Catch it and we'll see whose boats are out here.",
						},
					},
				},
				-- 4. The twist: Admiral Dredge
				{
					hero = {
						kind = "fetch",
						count = 3,
						range = { 60, 180 },
						guards = { "Diver", 1 },
						text = "Pull three torn drag nets out of the kelp",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Sell the catch log to a rival fleet",
					},
					at = "ZoneKelpFarm",
					scene = "cityWatch",
					lines = {
						{
							who = "patch",
							hero = "Those nets are stamped with Admiral Dredge's fleet mark! There's no blight at all!",
							villain = "The log's full of Admiral Dredge's boats, out here every night the kelp died!",
						},
						{
							who = "Isla",
							hero = "He's tearing out the otters' home so his boats can trawl the shelf? Not on my watch.",
							villain = "Dredge! Then his flagship's hold is full of tonight's catch. Go and help yourself.",
						},
					},
				},
				-- 5. Guard the otters / hold the flagship
				{
					hero = {
						kind = "hold",
						seconds = 20,
						radius = 12,
						text = "Guard the otters while Isla replants",
					},
					villain = {
						kind = "hold",
						seconds = 20,
						radius = 10,
						text = "Hold the seabed while your crew empties his hold",
					},
					at = "ZoneKelpFarm",
					lines = {
						{
							who = "dredge",
							hero = "Replanting? You'll be pulling weeds out of my nets for a year! Divers, flatten it!",
							villain = "My hold! My catch! Somebody stop those pirates!",
						},
					},
				},
				-- 6. The trawler sentries / the charts
				{
					hero = {
						kind = "fight",
						squads = { { "Diver", 3 }, { "TorpedoSentry", 2 } },
						range = { 60, 150 },
						text = "Wreck the trawler's net-dragging sentries",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 60, 180 },
						guards = { "Anchor", 1 },
						text = "Grab his three secret fishing charts",
					},
					at = "ZoneKelpFarm",
					lines = {
						{
							who = "patch",
							hero = "His sentries are hooking new nets onto the drag lines. Wreck them before the next pass!",
							villain = "His charts mark every fishing spot on the shelf. Three of them, hidden in the kelp. Grab them!",
						},
					},
				},
				-- 7. The papers / the getaway
				{
					hero = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Take the torn nets to the harbour board",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Outswim his sentries to the rival fleet",
					},
					at = "ZoneKelpFarm",
					lines = {
						{
							who = "lodestar",
							hero = "The board's cancelled his rights. But Dredge has come down to the shelf himself, and he's furious.",
							villain = "The fleet paid. Dredge has come down to the shelf himself, and he wants his charts back.",
						},
					},
				},
				-- 8. The finale: Admiral Dredge on the shelf
				{
					hero = {
						kind = "finale",
						enemy = "Anchor",
						dress = "Dredge",
						hpMult = 9,
						adds = { { "Diver", 3 } },
						range = { 40, 100 },
						text = "Stop Admiral Dredge and save the kelp",
						villainText = "Topple Admiral Dredge and keep his charts",
					},
					villain = "same",
					at = "ZoneKelpFarm",
					lines = {
						{
							who = "dredge",
							hero = "Weeds and otters! You'd sink a whole fleet for weeds and otters? Then sink with it!",
							villain = "My charts, my catch, my fleet! Nobody robs the Admiral and swims home!",
						},
					},
				},
			},
		},
		-- 2026-11-26 (Lane B, Everything Left 54: a sixth Coast chain): The Seal Rescue. Remy runs a little seal
		-- rescue at Seal Rock Pier. Every week more pups wash up lost and scared, and the colony is leaving its
		-- beach. The twist lands at step 4: noise buoys and robot "sharks" are scaring the seals off on purpose,
		-- planted by Duke Undertow, the resort tycoon, because a protected seal beach is the one thing blocking his
		-- new wave-pool resort. The Vigil save the pups and bring the colony home; the Dread Syndicate rob his
		-- sales office and sell his resort plans. Both face Duke Undertow on the pier.
		{
			id = "SealRescue",
			bit = 62,
			name = "The Seal Rescue",
			layer = "district",
			district = "Coast",
			giver = "Remy",
			site = "ZoneSealRock",
			unlock = { story = 2, level = 20 }, -- after Act 1's Safehouse, at the coast's level floor
			villain = { name = "DUKE UNDERTOW", title = "THE RESORT TYCOON" },
			reward = { share = 3, title = "Seal Guardian" },
			blurb = {
				hero = "Lost seal pups keep washing up at Seal Rock, and the whole colony is leaving its beach.",
				villain = "The seals are leaving Seal Rock, and a resort tycoon is buying the beach. Lucky him.",
			},
			lines = {
				offer = {
					hero = "Six pups this week, all lost and scared, and the colony's leaving. Help me find out why?",
					villain = "Seals don't just leave a beach they've had for a hundred years. Somebody's paying. Want in?",
				},
				resume = {
					hero = "The pups still need us. Let's go.",
					villain = "The noise is back on the rocks. Let's go.",
				},
				done = {
					hero = "Look at them, all back on the rocks! Every pup on this coast owes you one, and so do I.",
					villain = "His plans are sold and his resort is sunk. Now stay away from my seals, deal?",
				},
			},
			steps = {
				-- 1. Remy at the pier
				{
					hero = { kind = "talk", text = "Meet Remy at Seal Rock Pier" },
					villain = { kind = "talk", text = "Get Remy's tip at Seal Rock Pier" },
					at = "ZoneSealRock",
					lines = {
						{
							who = "Remy",
							hero = "Something hums out in the water every night, and by morning the rocks are empty.",
							villain = "The humming starts at dusk and stops at dawn, right on the hour. Nature doesn't keep office hours.",
						},
						{
							who = "patch",
							hero = "Robots are chasing the seals off the rocks right now! Scrap them before the pups scatter!",
							villain = "Their robots left tool cases on the rocks. Grab them before they come back!",
						},
					},
				},
				-- 2. The seal chasers / the cases
				{
					hero = {
						kind = "fight",
						home = true,
						squads = { { "SneakBot", 3 }, { "SparkDrone", 2 } },
						text = "Scrap the robots chasing the seals",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "SparkDrone", 2 },
						text = "Grab three tool cases off the rocks",
					},
					at = "ZoneSealRock",
					lines = {
						{
							who = "undertow",
							text = "Off the beach, all of you! This sand is worth a fortune, and it's mine!",
						},
					},
				},
				-- 3. The stranded volunteer / the courier
				{
					hero = {
						kind = "carry",
						range = { 60, 140 },
						text = "Fly a volunteer off the rocks before the tide",
					},
					villain = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Catch the courier bot with the work orders",
					},
					at = "ZoneSealRock",
					lines = {
						{
							who = "Remy",
							hero = "Dina went out after a pup and the tide's cut her off on the far rocks! Get her back!",
							villain = "That bot carries the work orders for the whole job. Catch it and we'll see who's paying.",
						},
					},
				},
				-- 4. The twist: Duke Undertow
				{
					hero = {
						kind = "photo",
						count = 3,
						range = { 30, 120 },
						text = "Photograph three noise buoys off the rocks",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Sell the work orders to a rival builder",
					},
					at = "ZoneSealRock",
					scene = "cityWatch",
					lines = {
						{
							who = "patch",
							hero = "The noise buoys are stamped Undertow Resorts! He's scaring the seals off so he can build!",
							villain = "The orders are signed Duke Undertow! A protected seal beach blocks his wave-pool resort!",
						},
						{
							who = "Remy",
							hero = "He'd drive a whole colony out of its home for a wave pool? Not while I'm on this pier.",
							villain = "Undertow! Then his sales office is full of down payments. Go and help yourself.",
						},
					},
				},
				-- 5. Guard the pups / hold the office roof
				{
					hero = {
						kind = "hold",
						seconds = 20,
						radius = 12,
						text = "Guard the pups while Remy calls the colony",
					},
					villain = {
						kind = "hold",
						seconds = 20,
						radius = 10,
						high = true,
						text = "Hold the roof while your crew empties his office",
					},
					at = "ZoneSealRock",
					lines = {
						{
							who = "undertow",
							hero = "Calling them back? Not on my beach! Robots, turn every buoy up full!",
							villain = "My office! My deposits! Somebody stop those thieves!",
						},
					},
				},
				-- 6. The robot sharks / the plans
				{
					hero = {
						kind = "fight",
						home = true,
						squads = { { "SneakBot", 2 }, { "ShieldBearer", 1 }, { "SparkDrone", 2 } },
						text = "Scrap the robot sharks circling the rocks",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "ShieldBearer", 1 },
						text = "Grab the three resort plans from his trailers",
					},
					at = "ZoneSealRock",
					lines = {
						{
							who = "patch",
							hero = "Robot sharks with painted fins, circling the rocks to keep the seals off! Scrap them!",
							villain = "His resort plans are rolled up in three site trailers along the shore. Grab them all.",
						},
					},
				},
				-- 7. The papers / the getaway
				{
					hero = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Take the photos to the coast warden",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Outrun his drones to the rival builder",
					},
					at = "ZoneSealRock",
					lines = {
						{
							who = "lodestar",
							hero = "The warden's stopped the resort. But Undertow's on Seal Rock Pier himself, and he's furious.",
							villain = "The builder paid. Undertow's on Seal Rock Pier himself, and he wants his plans back.",
						},
					},
				},
				-- 8. The finale: Duke Undertow on the pier
				{
					hero = {
						kind = "finale",
						enemy = "Interceptor",
						dress = "Undertow",
						hpMult = 68,
						adds = { { "SneakBot", 3 }, { "SparkDrone", 1 } },
						range = { 40, 120 },
						text = "Stop Duke Undertow and save the colony",
						villainText = "Topple Duke Undertow and keep his deposits",
					},
					villain = "same",
					at = "ZoneSealRock",
					lines = {
						{
							who = "undertow",
							hero = "A beach for SEALS? Do you know what that sand is worth? Time you learned!",
							villain = "My deposits, my plans, my resort! You'll be swimming home in pieces!",
						},
					},
				},
			},
		},
		-- 2026-11-26 (Lane B, Everything Left 54: a sixth Farmland chain): The Corn Maze. Peggy's family cuts a corn
		-- maze every autumn, and this year the scarecrows seem to come alive at dusk: families flee, and the farm
		-- may not make its rent. The twist lands at step 4: the "living scarecrows" are robots in straw suits, sent
		-- by Baron Von Husk so the families drive on to Spooky Acres, his pricey fright farm down the road. The
		-- Vigil keep the families safe and the maze open; the Dread Syndicate rob his ticket booth and sell his
		-- scare plans. Both face Baron Von Husk in the maze.
		{
			id = "CornMaze",
			bit = 63,
			name = "The Corn Maze",
			layer = "district",
			district = "Farmland",
			giver = "Peggy",
			site = "ZoneCornMaze",
			unlock = { story = 3, level = 16 }, -- after Act 1's third mission, at the Farmland's level floor
			villain = { name = "BARON VON HUSK", title = "LORD OF SPOOKY ACRES" },
			reward = { share = 3, title = "Maze Master" },
			blurb = {
				hero = "Scarecrows come alive at dusk in Peggy's corn maze, and the families are running scared.",
				villain = "Living scarecrows empty a corn maze, and a fright farm sells out. Smells like a deal.",
			},
			lines = {
				offer = {
					hero = "Scarecrows don't walk. Ours do, every night, and the families won't come back. Help me?",
					villain = "Every family that runs from my maze ends up at Spooky Acres. Funny, huh? Want to find out why?",
				},
				resume = {
					hero = "The scarecrows are walking again. Let's go.",
					villain = "The straw crew's back in the corn. Let's go.",
				},
				done = {
					hero = "Hear that? Kids laughing in the maze again! The farm's safe, and you get in free forever.",
					villain = "His booth's empty and his scares are sold. Now keep your crew out of my corn, okay?",
				},
			},
			steps = {
				-- 1. Peggy at the maze
				{
					hero = { kind = "talk", text = "Meet Peggy at the corn maze" },
					villain = { kind = "talk", text = "Get Peggy's tip at the corn maze" },
					at = "ZoneCornMaze",
					lines = {
						{
							who = "Peggy",
							hero = "They come out of the corn at dusk, groaning and waving straw arms. The kids scream all the way home.",
							villain = "The scarecrows only walk on the busy nights. Real ghosts don't read the ticket sales.",
						},
						{
							who = "patch",
							hero = "Straw-covered robots are chasing a family through the maze right now! Scrap them!",
							villain = "Their robots dropped bags of costume straw by the barn. Grab them before they come back!",
						},
					},
				},
				-- 2. The straw robots / the bags
				{
					hero = {
						kind = "fight",
						home = true,
						squads = { { "SneakBot", 3 }, { "BurglarBot", 1 } },
						text = "Scrap the scarecrow robots in the maze",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "SparkDrone", 2 },
						text = "Grab three bags of costume straw",
					},
					at = "ZoneCornMaze",
					lines = {
						{
							who = "husk",
							text = "BOO! Run along now, little families. Real frights cost money!",
						},
					},
				},
				-- 3. The lost kid / the courier
				{
					hero = {
						kind = "carry",
						range = { 60, 140 },
						text = "Fly a lost kid out of the maze",
					},
					villain = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Catch the courier bot with the scare list",
					},
					at = "ZoneCornMaze",
					lines = {
						{
							who = "Peggy",
							hero = "A little boy ran deep into the corn and can't find his way out! Bring him back to his mom!",
							villain = "That bot carries the night's scare list. Catch it and we'll see who writes it.",
						},
					},
				},
				-- 4. The twist: Baron Von Husk
				{
					hero = {
						kind = "photo",
						count = 3,
						range = { 30, 120 },
						text = "Photograph three robot scarecrow stands",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Sell the scare list to a rival fright farm",
					},
					at = "ZoneCornMaze",
					scene = "cityWatch",
					lines = {
						{
							who = "patch",
							hero = "The scarecrow stands are stamped Spooky Acres! Baron Von Husk is scaring families to his farm!",
							villain = "The list is signed Baron Von Husk! Every family he scares off pays at Spooky Acres instead!",
						},
						{
							who = "Peggy",
							hero = "He'd scare little kids half to death to sell a few more tickets? That's just mean.",
							villain = "Von Husk! Then his ticket booth is stuffed with tonight's cash. Go and help yourself.",
						},
					},
				},
				-- 5. Guard the families / hold the hay loft
				{
					hero = {
						kind = "hold",
						seconds = 20,
						radius = 12,
						text = "Guard the families on the hayride",
					},
					villain = {
						kind = "hold",
						seconds = 20,
						radius = 10,
						high = true,
						text = "Hold the hay loft while your crew hits his booth",
					},
					at = "ZoneCornMaze",
					lines = {
						{
							who = "husk",
							hero = "A hayride? How sweet. Scarecrows, give them the fright of their lives!",
							villain = "My booth! My takings! Somebody stop those thieves!",
						},
					},
				},
				-- 6. The fog machines / the scare plans
				{
					hero = {
						kind = "fight",
						home = true,
						squads = { { "SneakBot", 2 }, { "ShieldBearer", 1 }, { "SparkDrone", 2 } },
						text = "Scrap the robots running the fog machines",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "ShieldBearer", 1 },
						text = "Grab his three secret scare plans",
					},
					at = "ZoneCornMaze",
					lines = {
						{
							who = "patch",
							hero = "Fog machines hidden in the corn, and robots guarding them! Shut them down!",
							villain = "His scare plans for the whole season, three of them, hidden in the corn. Grab them all.",
						},
					},
				},
				-- 7. The papers / the getaway
				{
					hero = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Take the photos to the county paper",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Outrun his drones to the rival fright farm",
					},
					at = "ZoneCornMaze",
					lines = {
						{
							who = "lodestar",
							hero = "The paper will print it. But Von Husk is in the maze himself now, and he's furious.",
							villain = "The fright farm paid. Von Husk is in the maze himself now, and he wants his plans back.",
						},
					},
				},
				-- 8. The finale: Baron Von Husk in the maze
				{
					hero = {
						kind = "finale",
						enemy = "Grappler",
						dress = "Husk",
						hpMult = 20,
						adds = { { "SneakBot", 3 }, { "ShieldBearer", 1 } },
						range = { 40, 120 },
						text = "Stop Baron Von Husk and save the maze",
						villainText = "Topple Baron Von Husk and keep his takings",
					},
					villain = "same",
					at = "ZoneCornMaze",
					lines = {
						{
							who = "husk",
							hero = "You want a scare? I'll give you a scare! Welcome to the real haunted maze!",
							villain = "My cash, my plans, my season! Nobody robs the Baron and walks out of this maze!",
						},
					},
				},
			},
		},
		-- 2026-11-26 (Lane B, Everything Left 54: a sixth Downtown chain): The Big Parade. Ramon marshals the city's
		-- yearly parade down Downtown's main street, and this year everything goes wrong: balloons break loose,
		-- floats roll off on their own and the marching band's drums burst. The twist lands at step 4: it is
		-- Count Confetti, the party planner who lost the parade contract to Ramon's crew, wrecking it so the city
		-- hires him next year. The Vigil save the crowd and keep the parade rolling; the Dread Syndicate rob his
		-- party warehouse and sell his secret float designs. Both face Count Confetti on the parade route.
		{
			id = "BigParade",
			bit = 64,
			name = "The Big Parade",
			layer = "district",
			district = "Downtown",
			giver = "Ramon",
			site = "ZoneYardParade",
			unlock = { story = 1, level = 3 }, -- gaps122 (nate 2026-12-18): right after the prologue (was mission 3, level 6)
			villain = { name = "COUNT CONFETTI", title = "THE PARTY PLANNER" },
			reward = { share = 3, title = "Grand Marshal" },
			blurb = {
				hero = "Balloons break loose and floats roll off alone: someone is wrecking the city's big parade.",
				villain = "The city's parade keeps falling apart, and a party planner wants next year's contract.",
			},
			lines = {
				offer = {
					hero = "Forty years this parade has rolled down Main Street. This year it's falling apart. Help?",
					villain = "Somebody wants my parade to flop so badly he's paying robots to do it. Want to see who?",
				},
				resume = {
					hero = "The floats are still rolling. Let's go.",
					villain = "The wrecking crew's back on the route. Let's go.",
				},
				done = {
					hero = "Hear that crowd? The parade made it all the way! You're riding the lead float next year.",
					villain = "His warehouse is empty and his designs are sold. Now stay off my parade route, okay?",
				},
			},
			steps = {
				-- 1. Ramon at the parade barn
				{
					hero = { kind = "talk", text = "Meet Ramon at the parade barn" },
					villain = { kind = "talk", text = "Get Ramon's tip at the parade barn" },
					at = "ZoneYardParade",
					lines = {
						{
							who = "Ramon",
							hero = "Ropes cut clean, brakes loosened, drumskins slashed. Somebody wants this parade to fail.",
							villain = "Every accident happens right in front of the TV cameras. That's not luck. That's a plan.",
						},
						{
							who = "patch",
							hero = "Robots are cutting the balloon ropes right now! Scrap them before the balloons fly off!",
							villain = "Their robots dropped tool cases behind the floats. Grab them before they come back!",
						},
					},
				},
				-- 2. The rope cutters / the cases
				{
					hero = {
						kind = "fight",
						home = true,
						squads = { { "SneakBot", 3 }, { "BurglarBot", 1 } },
						text = "Scrap the robots cutting the balloon ropes",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "SparkDrone", 2 },
						text = "Grab three tool cases behind the floats",
					},
					at = "ZoneYardParade",
					lines = {
						{
							who = "confetti",
							text = "Snip! A parade without balloons is just a very long walk!",
						},
					},
				},
				-- 3. The runaway float / the courier
				{
					hero = {
						kind = "carry",
						range = { 60, 140 },
						text = "Fly a float rider off the runaway float",
					},
					villain = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Catch the courier bot with the job sheet",
					},
					at = "ZoneYardParade",
					lines = {
						{
							who = "Ramon",
							hero = "The dragon float's brakes are gone and Lucia is still on top of it! Get her off!",
							villain = "That bot carries the wrecking crew's job sheet. Catch it and we'll see who's paying.",
						},
					},
				},
				-- 4. The twist: Count Confetti
				{
					hero = {
						kind = "photo",
						count = 3,
						range = { 30, 120 },
						text = "Photograph three rigged balloon anchors",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Sell the job sheet to a rival party firm",
					},
					at = "ZoneYardParade",
					scene = "cityWatch",
					lines = {
						{
							who = "patch",
							hero = "The anchors are stamped Confetti Parties! Count Confetti lost the contract to Ramon!",
							villain = "The sheet's signed Count Confetti! He lost the parade contract and wants it back!",
						},
						{
							who = "Ramon",
							hero = "He'd ruin the whole city's parade over a contract? Then we roll it right past his window.",
							villain = "Confetti! Then his party warehouse is packed with deposits. Go and help yourself.",
						},
					},
				},
				-- 5. Guard the crowd / hold the float roof
				{
					hero = {
						kind = "hold",
						seconds = 20,
						radius = 12,
						text = "Guard the crowd while the band marches by",
					},
					villain = {
						kind = "hold",
						seconds = 20,
						radius = 10,
						high = true,
						text = "Hold the roof while your crew hits his warehouse",
					},
					at = "ZoneYardParade",
					lines = {
						{
							who = "confetti",
							hero = "The band's still playing? Robots, burst every drum on Main Street!",
							villain = "My warehouse! My deposits! Somebody stop those thieves!",
						},
					},
				},
				-- 6. The streamer cannons / the float designs
				{
					hero = {
						kind = "fight",
						home = true,
						squads = { { "SneakBot", 2 }, { "ShieldBearer", 1 }, { "SparkDrone", 2 } },
						text = "Scrap the robots aiming streamer cannons",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "ShieldBearer", 1 },
						text = "Grab his three secret float designs",
					},
					at = "ZoneYardParade",
					lines = {
						{
							who = "patch",
							hero = "Streamer cannons aimed at the crowd! Harmless, but the stampede won't be. Scrap them!",
							villain = "His float designs for next year, three rolls, hidden along the route. Grab them all.",
						},
					},
				},
				-- 7. The papers / the getaway
				{
					hero = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Take the photos to the city papers",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Outrun his drones to the rival party firm",
					},
					at = "ZoneYardParade",
					lines = {
						{
							who = "lodestar",
							hero = "The papers will print it. But Confetti's on the parade route himself, and he's furious.",
							villain = "The firm paid. Confetti's on the parade route himself, and he wants his designs back.",
						},
					},
				},
				-- 8. The finale: Count Confetti on the route
				{
					hero = {
						kind = "finale",
						enemy = "Captain",
						dress = "Confetti",
						hpMult = 11,
						adds = { { "SneakBot", 3 }, { "ShieldBearer", 1 } },
						range = { 40, 120 },
						text = "Stop Count Confetti and save the parade",
						villainText = "Topple Count Confetti and keep his deposits",
					},
					villain = "same",
					at = "ZoneYardParade",
					lines = {
						{
							who = "confetti",
							hero = "That parade was MINE! If I can't throw it, nobody can! Let's get this party started!",
							villain = "My deposits, my designs, my contract! This party's over, and so are you!",
						},
					},
				},
			},
		},
		-- 2026-11-26 (Lane B, Everything Left 54: Old Town's sixth district chain): The Puppet Show. Otto has carved
		-- every puppet in the Little Yew Theatre by hand for fifty years, and now they walk off the shelves at
		-- night while robot "puppets" scare the children out of his shows. The twist lands at step 4: it is
		-- Madame Marionette, the toy tycoon Otto refused to sell his puppets to, copying them as robot toys and
		-- emptying his seats so the theatre closes and she can buy it. The Vigil bring the puppets home and save
		-- the show; the Dread Syndicate rob her toy factory and sell her robot toy plans. Both face Madame
		-- Marionette on the theatre's roof.
		{
			id = "PuppetShow",
			bit = 65,
			name = "The Puppet Show",
			layer = "district",
			district = "OldTown",
			giver = "Otto",
			site = "ZoneYewTheatre",
			unlock = { story = 3, level = 12 }, -- after Act 1's third mission
			villain = { name = "MADAME MARIONETTE", title = "THE STRING PULLER" },
			reward = { share = 3, title = "Puppet Master" },
			blurb = {
				hero = "Otto's hand-carved puppets walk off at night, and robots scare the kids out of his shows.",
				villain = "A toy tycoon wants Otto's little theatre so badly she haunts it. Her factory's unguarded.",
			},
			lines = {
				offer = {
					hero = "Fifty years I've carved these puppets. Now they're walking out the door on their own. Help me?",
					villain = "Someone is copying my puppets and haunting my theatre. I bet she's rich. Interested?",
				},
				resume = {
					hero = "The curtain's still up. Let's go.",
					villain = "Her robots are back in my stalls. Let's go.",
				},
				done = {
					hero = "Every puppet home, every seat full! Take a bow, hero. The front row is yours forever.",
					villain = "Her factory's empty and her plans are sold. Now keep your boots off my stage, please.",
				},
			},
			steps = {
				-- 1. Otto at the theatre
				{
					hero = { kind = "talk", text = "Meet Otto at the Little Yew Theatre" },
					villain = { kind = "talk", text = "Get Otto's tip at the Little Yew Theatre" },
					at = "ZoneYewTheatre",
					lines = {
						{
							who = "Otto",
							hero = "Three puppets gone this week, and something with glowing eyes hides behind my curtain.",
							villain = "My puppets keep turning up in a toy shop window, made of metal. Somebody's copying them.",
						},
						{
							who = "patch",
							hero = "Robots dressed as puppets are scaring the matinee crowd! Scrap them before the kids run!",
							villain = "Their robots left scanner cases backstage. Grab them before they come back for them!",
						},
					},
				},
				-- 2. The fake puppets / the scanners
				{
					hero = {
						kind = "fight",
						home = true,
						squads = { { "SneakBot", 3 }, { "BurglarBot", 1 } },
						text = "Scrap the robots dressed as puppets",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "SparkDrone", 2 },
						text = "Grab three scanner cases backstage",
					},
					at = "ZoneYewTheatre",
					lines = {
						{
							who = "marionette",
							text = "Dance, my little ones! Every child in Old Town should fear the puppet show!",
						},
					},
				},
				-- 3. The puppet van / the courier
				{
					hero = {
						kind = "escort",
						goal = 150,
						speed = 9,
						near = 40,
						text = "Get Otto's puppet show van to the square",
					},
					villain = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Catch the courier bot with the scans",
					},
					at = "ZoneYewTheatre",
					lines = {
						{
							who = "Otto",
							hero = "If the theatre's haunted, we take the show to the kids! Keep the van safe on the way.",
							villain = "That bot carries the scans of my puppets. Catch it and we'll see where it's going.",
						},
					},
				},
				-- 4. The twist: Madame Marionette
				{
					hero = {
						kind = "find",
						range = { 100, 250 },
						witness = true,
						text = "Find Mister Twig, Otto's stolen puppet",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Sell the scans to a rival toy maker",
					},
					at = "ZoneYewTheatre",
					scene = "cityWatch",
					lines = {
						{
							who = "patch",
							hero = "The puppet was in a crate stamped Marionette Toys! Otto turned her down last spring!",
							villain = "The rival says the scans came from Marionette Toys! Otto wouldn't sell to her!",
						},
						{
							who = "Otto",
							hero = "She'd scare children to close my theatre? Then we'll give them the best show of their lives.",
							villain = "Madame Marionette! Then her toy factory is stacked with robot toys. Go and help yourself.",
						},
					},
				},
				-- 5. Guard the show / hold the roof
				{
					hero = {
						kind = "hold",
						seconds = 20,
						radius = 12,
						text = "Guard the stage while Otto puts on the show",
					},
					villain = {
						kind = "hold",
						seconds = 20,
						radius = 10,
						high = true,
						text = "Hold the roof while your crew hits her factory",
					},
					at = "ZoneYewTheatre",
					lines = {
						{
							who = "marionette",
							hero = "The children are laughing? Robots, bring the curtain down on all of them!",
							villain = "My factory! My robot toys! Somebody cut those thieves' strings!",
						},
					},
				},
				-- 6. The string drones / the plans
				{
					hero = {
						kind = "fight",
						home = true,
						squads = { { "SneakBot", 2 }, { "ShieldBearer", 1 }, { "SparkDrone", 2 } },
						text = "Scrap the drones tangling the crowd in wire",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "ShieldBearer", 1 },
						text = "Grab her three robot toy plans",
					},
					at = "ZoneYewTheatre",
					lines = {
						{
							who = "patch",
							hero = "Drones are dropping wire nets over the crowd! Scrap them before anyone gets tangled!",
							villain = "Her plans for a whole robot toy line, three rolls, hidden around the block. Grab them.",
						},
					},
				},
				-- 7. The papers / the getaway
				{
					hero = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Take the crate stamp to the city papers",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Outrun her drones to the rival toy maker",
					},
					at = "ZoneYewTheatre",
					lines = {
						{
							who = "lodestar",
							hero = "The papers will run it. But Marionette's on the theatre roof herself, pulling every string.",
							villain = "The toy maker paid. Marionette's on the theatre roof herself, and she wants her plans back.",
						},
					},
				},
				-- 8. The finale: Madame Marionette on the roof
				{
					hero = {
						kind = "finale",
						enemy = "Interceptor",
						dress = "Marionette",
						hpMult = 50,
						adds = { { "SneakBot", 3 }, { "ShieldBearer", 1 } },
						range = { 40, 120 },
						text = "Stop Madame Marionette and save the show",
						villainText = "Topple Madame Marionette and keep her plans",
					},
					villain = "same",
					at = "ZoneYewTheatre",
					lines = {
						{
							who = "marionette",
							hero = "That theatre should be MINE! Every puppet, every seat! Now dance for me, hero!",
							villain = "My plans, my factory, my theatre! I'll tie you up in your own strings!",
						},
					},
				},
			},
		},
		-- 2026-11-26 (Lane B, Everything Left 54: a seventh Coast chain): The Surf Contest. Lani coaches the kids'
		-- surf school at Zephyr Point and runs the coast's yearly surf contest, and this year boards snap, buoys
		-- drift and a rip current drags the swimmers out. The twist lands at step 4: it is Wipeout Wade, the
		-- ten-time champion who lost last year to one of Lani's kids, rigging the water so nobody can beat him.
		-- The Vigil keep the surfers safe and the contest fair; the Dread Syndicate rob his beach house of the
		-- sponsors' prize purse and sell his rigging plans. Both face Wipeout Wade at the end of the pier.
		{
			id = "SurfContest",
			bit = 66,
			name = "The Surf Contest",
			layer = "district",
			district = "Coast",
			giver = "Lani",
			site = "ZoneZephyrPoint",
			unlock = { story = 2, level = 20 }, -- after Act 1's Safehouse, at the coast's level floor (gaps124 audit: was 18, under the coast's robots at 20)
			villain = { name = "WIPEOUT WADE", title = "THE SORE LOSER" },
			reward = { share = 3, title = "Wave Rider" },
			blurb = {
				hero = "Boards snap and a rip current drags swimmers out: someone is rigging the surf contest.",
				villain = "A sore-loser champion is rigging the surf contest, and his beach house is full of prizes.",
			},
			lines = {
				offer = {
					hero = "My surf kids trained all year for this contest, and the sea itself is turning on them. Help?",
					villain = "Somebody's rigging my contest, and I bet he's rich. Want to see who it is?",
				},
				resume = {
					hero = "The waves are still wild. Let's go.",
					villain = "His robots are back in the water. Let's go.",
				},
				done = {
					hero = "A fair contest, and my kids rode every wave! You've got a free surf lesson for life.",
					villain = "His prize purse is gone and his plans are sold. Now stay off my beach, okay?",
				},
			},
			steps = {
				-- 1. Lani at the pier
				{
					hero = { kind = "talk", text = "Meet Lani at Zephyr Point Pier" },
					villain = { kind = "talk", text = "Get Lani's tip at Zephyr Point Pier" },
					at = "ZoneZephyrPoint",
					lines = {
						{
							who = "Lani",
							hero = "Snapped boards, drifting buoys and a rip current that wasn't here yesterday. It's not the sea.",
							villain = "Every accident hits the surfers who could win. Only one guy gains from that.",
						},
						{
							who = "patch",
							hero = "Robots under the pier are sawing through the contest boards! Scrap them!",
							villain = "Their robots stashed tool cases under the pier. Grab them before they come back!",
						},
					},
				},
				-- 2. The board saws / the cases
				{
					hero = {
						kind = "fight",
						home = true,
						squads = { { "SneakBot", 3 }, { "BurglarBot", 1 } },
						text = "Scrap the robots sawing the surfboards",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "SparkDrone", 2 },
						text = "Grab three tool cases under the pier",
					},
					at = "ZoneZephyrPoint",
					lines = {
						{
							who = "wade",
							text = "Ten trophies on my shelf. Nobody takes the eleventh. Nobody!",
						},
					},
				},
				-- 3. The rip current / the courier
				{
					hero = {
						kind = "carry",
						range = { 60, 140 },
						text = "Fly a surfer out of the rip current",
					},
					villain = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Catch the courier bot with the wave plans",
					},
					at = "ZoneZephyrPoint",
					lines = {
						{
							who = "Lani",
							hero = "Mika's caught in the rip and it's pulling him past the rocks! Get him out!",
							villain = "That bot carries plans for the rip current. Catch it and we'll see who drew them.",
						},
					},
				},
				-- 4. The twist: Wipeout Wade
				{
					hero = {
						kind = "photo",
						count = 3,
						range = { 30, 120 },
						text = "Photograph three rigged contest buoys",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Sell the wave plans to a rival surf shop",
					},
					at = "ZoneZephyrPoint",
					scene = "cityWatch",
					lines = {
						{
							who = "patch",
							hero = "The buoys hide wave pumps stamped with Wade's surf brand! He lost last year to Lani's kid!",
							villain = "The shop owner knows that handwriting. It's Wipeout Wade! He lost last year to a kid!",
						},
						{
							who = "Lani",
							hero = "He'd put kids in a rip current over a trophy? Then he can watch them win it fair.",
							villain = "Wade! Then his beach house is stuffed with the sponsors' prize purse. Help yourself.",
						},
					},
				},
				-- 5. Guard the heat / hold the roof
				{
					hero = {
						kind = "hold",
						seconds = 20,
						radius = 12,
						text = "Guard the shore while the final heat paddles out",
					},
					villain = {
						kind = "hold",
						seconds = 20,
						radius = 10,
						high = true,
						text = "Hold the roof while your crew hits his house",
					},
					at = "ZoneZephyrPoint",
					lines = {
						{
							who = "wade",
							hero = "The final heat's still on? Robots, wreck every board on that beach!",
							villain = "My beach house! My prize purse! Somebody stop those thieves!",
						},
					},
				},
				-- 6. The jellyfish drones / the rigging plans
				{
					hero = {
						kind = "fight",
						home = true,
						squads = { { "SneakBot", 2 }, { "ShieldBearer", 1 }, { "SparkDrone", 2 } },
						text = "Scrap the drones zapping the surfers",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "ShieldBearer", 1 },
						text = "Grab his three wave pump plans",
					},
					at = "ZoneZephyrPoint",
					lines = {
						{
							who = "patch",
							hero = "Jellyfish drones are buzzing the final heat! Scrap them before a surfer wipes out!",
							villain = "His wave pump plans, three rolls, stashed along the beach. Grab them all.",
						},
					},
				},
				-- 7. The judges / the getaway
				{
					hero = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Take the photos to the contest judges",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Outrun his drones to the rival surf shop",
					},
					at = "ZoneZephyrPoint",
					lines = {
						{
							who = "lodestar",
							hero = "The judges threw him out. But Wade's at the end of the pier himself, and he's furious.",
							villain = "The shop paid. Wade's at the end of the pier himself, and he wants his plans back.",
						},
					},
				},
				-- 8. The finale: Wipeout Wade on the pier
				{
					hero = {
						kind = "finale",
						enemy = "Grappler",
						dress = "Wade",
						hpMult = 20,
						adds = { { "SneakBot", 3 }, { "ShieldBearer", 1 } },
						range = { 40, 120 },
						text = "Stop Wipeout Wade and save the contest",
						villainText = "Topple Wipeout Wade and keep the prize",
					},
					villain = "same",
					at = "ZoneZephyrPoint",
					lines = {
						{
							who = "wade",
							hero = "That trophy is MINE! Every wave, every year! Time you took a wipeout, hero!",
							villain = "My prize, my plans, my beach! You're about to wipe out, thief!",
						},
					},
				},
			},
		},
		-- 2026-11-26 (Lane B, Everything Left 54: the Coast's eighth chain): The Night Market. Rocco and the stall
		-- cooks run a lantern-lit food market on the Zinc Wharf every night after the fishing boats come in,
		-- and this week the generators die, the stalls get trashed and robots scare the crowds off. The twist lands
		-- at step 4: it is Franchise Frank, the burger chain king, emptying the market so the port leases him the
		-- wharf for a megastore. The Vigil keep the lanterns lit and the market open; the Dread Syndicate rob his
		-- flagship's safe and sell his lease papers. Both face Franchise Frank on the wharf.
		{
			id = "NightMarket",
			bit = 67,
			name = "The Night Market",
			layer = "district",
			district = "Coast",
			giver = "Rocco",
			site = "ZoneZincWharf",
			unlock = { story = 3, level = 20 }, -- after Act 1's third mission, at the coast's level floor
			villain = { name = "FRANCHISE FRANK", title = "THE FRANCHISE KING" },
			reward = { share = 3, title = "Market Keeper" },
			blurb = {
				hero = "Generators die and stalls get trashed: someone wants the wharf's night market shut.",
				villain = "A burger king wants the wharf so badly he's wrecking a food market. His safe is fat.",
			},
			lines = {
				offer = {
					hero = "Forty stalls, forty families, and every night something breaks. Help me keep the lanterns lit?",
					villain = "Somebody's wrecking my market, and I bet he's loaded. Want to find out who?",
				},
				resume = {
					hero = "The lanterns are flickering again. Let's go.",
					villain = "His robots are back in the aisles. Let's go.",
				},
				done = {
					hero = "Lanterns lit and every stall packed! You eat free at my grill, hero. Every night.",
					villain = "His safe's empty and his papers are sold. Now pay for your noodles like everyone else.",
				},
			},
			steps = {
				-- 1. Rocco at the market
				{
					hero = { kind = "talk", text = "Meet Rocco at the Zinc Wharf night market" },
					villain = { kind = "talk", text = "Get Rocco's tip at the Zinc Wharf night market" },
					at = "ZoneZincWharf",
					lines = {
						{
							who = "Rocco",
							hero = "Three nights running the generators die at the dinner rush. Then robots kick the stalls over.",
							villain = "Whoever's wrecking my market pays for robots. That's money, and it isn't mine.",
						},
						{
							who = "patch",
							hero = "Robots are tipping over the food stalls! Scrap them before the crowd runs!",
							villain = "Their robots left wrench cases by the generators. Grab them before they come back!",
						},
					},
				},
				-- 2. The stall wreckers / the cases
				{
					hero = {
						kind = "fight",
						home = true,
						squads = { { "SneakBot", 3 }, { "BurglarBot", 1 } },
						text = "Scrap the robots wrecking the stalls",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "SparkDrone", 2 },
						text = "Grab three wrench cases by the generators",
					},
					at = "ZoneZincWharf",
					lines = {
						{
							who = "frank",
							text = "Forty little stalls, or one big beautiful megastore? Easy choice!",
						},
					},
				},
				-- 3. The generator part / the courier
				{
					hero = {
						kind = "find",
						range = { 100, 250 },
						witness = true,
						text = "Find the stolen generator fuse",
					},
					villain = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Catch the courier bot with the lease papers",
					},
					at = "ZoneZincWharf",
					lines = {
						{
							who = "Rocco",
							hero = "Somebody pulled the big fuse out of the generator. No fuse, no lights, no market tonight!",
							villain = "That bot's carrying papers with the port's stamp on them. Catch it and we'll read them.",
						},
					},
				},
				-- 4. The twist: Franchise Frank
				{
					hero = {
						kind = "photo",
						count = 3,
						range = { 30, 120 },
						text = "Photograph three robots in burger paper hats",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Sell the lease papers to the port office",
					},
					at = "ZoneZincWharf",
					scene = "cityWatch",
					lines = {
						{
							who = "patch",
							hero = "Those hats say Frank's Burgers! He's asked the port for this wharf three times!",
							villain = "The port clerk knows that name: Franchise Frank! He wants this wharf for a megastore!",
						},
						{
							who = "Rocco",
							hero = "He'd scare off forty families for one more burger joint? Not on my wharf.",
							villain = "Frank! Then his flagship's safe is stuffed with the lease money. Help yourself.",
						},
					},
				},
				-- 5. Guard the rush / hold the roof
				{
					hero = {
						kind = "hold",
						seconds = 20,
						radius = 12,
						text = "Guard the stalls through the dinner rush",
					},
					villain = {
						kind = "hold",
						seconds = 20,
						radius = 10,
						high = true,
						text = "Hold the roof while your crew hits his flagship",
					},
					at = "ZoneZincWharf",
					lines = {
						{
							who = "frank",
							hero = "The market's still open? Robots, knock out every lantern on that wharf!",
							villain = "My flagship! My safe! Somebody stop those thieves!",
						},
					},
				},
				-- 6. The lantern drones / the plans
				{
					hero = {
						kind = "fight",
						home = true,
						squads = { { "SneakBot", 2 }, { "ShieldBearer", 1 }, { "SparkDrone", 2 } },
						text = "Scrap the drones popping the lanterns",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "ShieldBearer", 1 },
						text = "Grab his three megastore plans",
					},
					at = "ZoneZincWharf",
					lines = {
						{
							who = "patch",
							hero = "Drones are popping the lanterns one by one! Scrap them before the market goes dark!",
							villain = "His megastore plans, three rolls, stashed round the wharf. Grab them all.",
						},
					},
				},
				-- 7. The port office / the getaway
				{
					hero = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Take the photos to the port office",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Outrun his drones to the port office",
					},
					at = "ZoneZincWharf",
					lines = {
						{
							who = "lodestar",
							hero = "The port tore up his lease. But Frank's on the wharf himself, and he's furious.",
							villain = "The port paid. Frank's on the wharf himself, and he wants his plans back.",
						},
					},
				},
				-- 8. The finale: Franchise Frank on the wharf
				{
					hero = {
						kind = "finale",
						enemy = "Anchor",
						dress = "Frank",
						hpMult = 10, -- about 25 s alone at level 20 (the finale table, 2026-11-26)
						adds = { { "SneakBot", 3 }, { "ShieldBearer", 1 } },
						range = { 40, 120 },
						text = "Stop Franchise Frank and save the market",
						villainText = "Topple Franchise Frank and keep his plans",
					},
					villain = "same",
					at = "ZoneZincWharf",
					lines = {
						{
							who = "frank",
							hero = "This wharf is MINE! Every stall, every customer! You're off the menu, hero!",
							villain = "My safe, my plans, my wharf! You're about to get supersized, thief!",
						},
					},
				},
			},
		},
		-- 2026-11-27 (Lane B, Everything Left 54: a sixth Underwater chain): The Glass Sub. Delphine flies a
		-- glass-bottom tour submarine over the Coral Shelf for school trips, and this week its glass cracks, its
		-- propeller goes missing and robot divers chase it off the reef. The twist lands at step 4: it is Bilgewater
		-- Bram, the engineer Delphine sacked for treasure hunting on the kids' tours, scaring the trips away so she
		-- sells him the sub. The Vigil keep the tours safe and fix the sub; the Dread Syndicate rob his workshop of
		-- the gold he already found and sell his treasure map. Both face Bilgewater Bram on the seabed.
		{
			id = "GlassSub",
			bit = 68,
			name = "The Glass Sub",
			layer = "district",
			district = "Underwater",
			giver = "Delphine",
			site = "ZoneZodiacDock",
			unlock = { story = 3, level = 16 }, -- after Act 1's third mission, at the shelf's level band
			villain = { name = "BILGEWATER BRAM", title = "THE TREASURE TINKERER" },
			reward = { share = 3, title = "Sub Captain" },
			blurb = {
				hero = "The tour sub's glass cracks and robot divers chase the school trips off the reef.",
				villain = "A sacked sub engineer is hunting sunken gold. His workshop is full of what he found.",
			},
			lines = {
				offer = {
					hero = "Thirty kids a day see the reef through my sub's glass floor. Now someone's wrecking it. Help?",
					villain = "Somebody's wrecking my sub to get his hands on it, and I bet he's found gold. Interested?",
				},
				resume = {
					hero = "The divers are back on the reef. Let's go.",
					villain = "His divers are back at the dock. Let's go.",
				},
				done = {
					hero = "New glass, the propeller back and the kids waving at the fish! You ride free, hero. Always.",
					villain = "His gold's gone and his map is sold. Now leave my sub out of your business, please.",
				},
			},
			steps = {
				-- 1. Delphine at the dock
				{
					hero = { kind = "talk", text = "Meet Delphine at the Bubble Tours sub dock" },
					villain = { kind = "talk", text = "Get Delphine's tip at the Bubble Tours sub dock" },
					at = "ZoneZodiacDock",
					lines = {
						{
							who = "Delphine",
							hero = "A crack in the glass floor, a propeller gone and divers chasing my sub off the reef. Help!",
							villain = "Whoever's wrecking my sub wants it badly. People only want a sub that badly for gold.",
						},
						{
							who = "patch",
							hero = "Robot divers are hammering the sub's glass floor right now! Scrap them before it shatters!",
							villain = "Their divers dropped tool cases by the dock. Grab them before they swim back!",
						},
					},
				},
				-- 2. The glass hammerers / the cases
				{
					hero = {
						kind = "fight",
						squads = { { "Diver", 4 }, { "Anchor", 1 } },
						range = { 60, 150 },
						text = "Scrap the divers hammering the sub's glass",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 60, 180 },
						guards = { "Diver", 2 },
						text = "Grab three tool cases by the dock",
					},
					at = "ZoneZodiacDock",
					lines = {
						{
							who = "bram",
							text = "Crack it, sink it, scare them off! She'll sell that tub to me by Friday!",
						},
					},
				},
				-- 3. The lost swimmer / the courier
				{
					hero = {
						kind = "carry",
						range = { 60, 140 },
						text = "Swim a lost school kid up to the boat",
					},
					villain = {
						kind = "chase",
						enemy = "Diver",
						hops = 5,
						speed = 20,
						text = "Catch the diver bot with the treasure map",
					},
					at = "ZoneZodiacDock",
					lines = {
						{
							who = "Delphine",
							hero = "Little Remi swam out of the escape hatch after a turtle and he's lost! Bring him up!",
							villain = "That bot's carrying a map with X marks all over my tour route. Catch it!",
						},
					},
				},
				-- 4. The twist: Bilgewater Bram
				{
					hero = {
						kind = "fetch",
						count = 3,
						range = { 60, 180 },
						guards = { "Diver", 1 },
						text = "Find three pieces of the stolen propeller",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Sell the treasure map to a salvage crew",
					},
					at = "ZoneZodiacDock",
					scene = "cityWatch",
					lines = {
						{
							who = "patch",
							hero = "The propeller pieces are tagged with Bram's workshop mark! He's the engineer she sacked!",
							villain = "The salvage boss knows that map: Bilgewater Bram's! He hunts gold on her tour route!",
						},
						{
							who = "Delphine",
							hero = "Bram! I sacked him for diving for gold with kids on board. Now he wants my sub? Never.",
							villain = "Bram! Then his workshop's stuffed with the gold he's already found. Help yourself.",
						},
					},
				},
				-- 5. Guard the tour / hold the seabed
				{
					hero = {
						kind = "hold",
						seconds = 20,
						radius = 12,
						text = "Guard the sub while the last school trip looks",
					},
					villain = {
						kind = "hold",
						seconds = 20,
						radius = 10,
						text = "Hold the seabed while your crew empties his workshop",
					},
					at = "ZoneZodiacDock",
					lines = {
						{
							who = "bram",
							hero = "Another tour? Divers, rock that sub till they all want to go home!",
							villain = "My gold! My workshop! Somebody stop those pirates!",
						},
					},
				},
				-- 6. The torpedo sentries / the charts
				{
					hero = {
						kind = "fight",
						squads = { { "Diver", 3 }, { "TorpedoSentry", 2 } },
						range = { 60, 150 },
						text = "Wreck the sentries guarding his dig",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 60, 180 },
						guards = { "Anchor", 1 },
						text = "Grab his three dive charts",
					},
					at = "ZoneZodiacDock",
					lines = {
						{
							who = "patch",
							hero = "He's dug a pit under the reef and parked sentries on it. Wreck them and the reef stays put!",
							villain = "His dive charts, three of them, hidden round the shelf. They mark every wreck he's found.",
						},
					},
				},
				-- 7. The harbour board / the getaway
				{
					hero = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Take the propeller tags to the harbour board",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Outswim his sentries to the salvage crew",
					},
					at = "ZoneZodiacDock",
					lines = {
						{
							who = "lodestar",
							hero = "The board's banned his diving. But Bram has come down to the shelf himself, and he's furious.",
							villain = "The crew paid. Bram has come down to the shelf himself, and he wants his charts back.",
						},
					},
				},
				-- 8. The finale: Bilgewater Bram on the seabed
				{
					hero = {
						kind = "finale",
						enemy = "Anchor",
						dress = "Bram",
						hpMult = 9,
						adds = { { "Diver", 3 } },
						range = { 40, 100 },
						text = "Stop Bilgewater Bram and save the tours",
						villainText = "Topple Bilgewater Bram and keep his charts",
					},
					villain = "same",
					at = "ZoneZodiacDock",
					lines = {
						{
							who = "bram",
							hero = "That sub's MINE! Every wreck, every coin on this shelf! Time you sank, hero!",
							villain = "My gold, my charts, my sub! You're going to the bottom, thief!",
						},
					},
				},
			},
		},
		-- 2026-11-27 (Lane B, Everything Left 54: a seventh Farmland chain): The Sheep Show. Hazel's flock grows the
		-- softest wool in the county and her ram Sir Fluffington wins the sheep show every year, and this week robots
		-- raid the fold, shear the sheep in the night and scatter the flock across the fields. The twist lands at
		-- step 4: it is Madame Mohair, the knitwear designer, stealing the prize wool for her runway and scaring Hazel
		-- off the show so her own sheared-and-dyed flock wins. The Vigil round up the flock and get it to the show;
		-- the Dread Syndicate rob her studio's sample room and sell her new collection early. Both face Madame Mohair
		-- in the field.
		{
			id = "SheepShow",
			bit = 69,
			name = "The Sheep Show",
			layer = "district",
			district = "Farmland",
			giver = "Hazel",
			site = "ZoneZwoolFold",
			unlock = { story = 3, level = 16 }, -- after Act 1's third mission, at the Farmland's level floor
			villain = { name = "MADAME MOHAIR", title = "THE KNITWEAR QUEEN" },
			reward = { share = 3, title = "Top Shepherd" },
			blurb = {
				hero = "Robots shear the county's best flock at night and scatter it before the sheep show.",
				villain = "A knitwear queen is stealing the county's best wool. Her studio's sample room is full.",
			},
			lines = {
				offer = {
					hero = "Someone's shearing my sheep in the night and the show's on Saturday. Will you help me?",
					villain = "Somebody's stealing my wool, and wool that good sells high. Want to find out who?",
				},
				resume = {
					hero = "The robots are back in the fold. Let's go.",
					villain = "Her robots are back in the fold. Let's go.",
				},
				done = {
					hero = "Sir Fluffington won the blue ribbon! You'll have the first sweater from his fleece, hero.",
					villain = "Her collection's sold and her studio's bare. Now stop eyeing my sheep, please.",
				},
			},
			steps = {
				-- 1. Hazel at the fold
				{
					hero = { kind = "talk", text = "Meet Hazel at her sheep fold" },
					villain = { kind = "talk", text = "Get Hazel's tip at her sheep fold" },
					at = "ZoneZwoolFold",
					lines = {
						{
							who = "Hazel",
							hero = "Three nights now: robots in the fold, the sheep shorn bald and the gate left open!",
							villain = "Whoever's stealing my wool knows what it's worth. That's money, and it isn't mine.",
						},
						{
							who = "patch",
							hero = "Shearing robots are in the fold right now! Scrap them before they reach the ram!",
							villain = "Their robots dropped three sacks of wool in the field. Grab them before they come back!",
						},
					},
				},
				-- 2. The shearers / the sacks
				{
					hero = {
						kind = "fight",
						squads = { { "SneakBot", 3 }, { "BurglarBot", 1 } },
						range = { 40, 140 },
						text = "Scrap the shearing robots in the fold",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "SparkDrone", 2 },
						text = "Grab three sacks of prize wool",
					},
					at = "ZoneZwoolFold",
					lines = {
						{
							who = "mohair",
							text = "Snip, snip, darlings! Every curl of that fleece belongs on MY runway!",
						},
					},
				},
				-- 3. The lost lamb / the courier
				{
					hero = {
						kind = "carry",
						range = { 60, 140 },
						text = "Fly a lost lamb back to the fold",
					},
					villain = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Catch the courier bot with the wool order",
					},
					at = "ZoneZwoolFold",
					lines = {
						{
							who = "Hazel",
							hero = "Little Clover bolted when the robots came and she's stuck in a ditch. Bring her home!",
							villain = "That bot's carrying an order for my wool, dyed pink. Catch it and find out who wants it!",
						},
					},
				},
				-- 4. The twist: Madame Mohair
				{
					hero = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "SparkDrone", 1 },
						text = "Find three dropped wool tags in the field",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Sell the wool order to a rival tailor",
					},
					at = "ZoneZwoolFold",
					scene = "cityWatch",
					lines = {
						{
							who = "patch",
							hero = "The tags say Maison Mohair! The knitwear designer's dyeing Hazel's wool pink for her show!",
							villain = "The tailor laughed: that's Madame Mohair's order! She's stealing wool for her collection!",
						},
						{
							who = "Hazel",
							hero = "Mohair! She's got a flock in the show too, and she wants mine too scared to turn up!",
							villain = "Mohair! Then her studio's sample room is stuffed with my wool. Help yourself.",
						},
					},
				},
				-- 5. The trailer / hold the fold
				{
					hero = {
						kind = "escort",
						goal = 160,
						speed = 9,
						near = 40,
						text = "Get the flock's trailer to the show safe",
					},
					villain = {
						kind = "hold",
						seconds = 20,
						radius = 10,
						text = "Hold the fold while your crew hits her studio",
					},
					at = "ZoneZwoolFold",
					lines = {
						{
							who = "mohair",
							hero = "That trailer is NOT reaching the show! Robots, tangle its wheels!",
							villain = "My samples! My collection! Somebody stop those thieves!",
						},
					},
				},
				-- 6. The dye robots / the sketches
				{
					hero = {
						kind = "fight",
						squads = { { "SneakBot", 2 }, { "ShieldBearer", 1 }, { "SparkDrone", 2 } },
						range = { 40, 140 },
						text = "Scrap the robots with the pink dye cannons",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "ShieldBearer", 1 },
						text = "Grab her three secret pattern books",
					},
					at = "ZoneZwoolFold",
					lines = {
						{
							who = "patch",
							hero = "Her robots are spraying pink dye at the show pens! Scrap them before the judges come!",
							villain = "Three pattern books, the whole new collection. A rival house would pay a fortune.",
						},
					},
				},
				-- 7. The judges / the getaway
				{
					hero = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Take the wool tags to the show judges",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Outrun her drones to the rival fashion house",
					},
					at = "ZoneZwoolFold",
					lines = {
						{
							who = "lodestar",
							hero = "The judges threw her flock out. But Madame Mohair has come to the field herself, and she's furious.",
							villain = "The rival house paid. Madame Mohair has come to the field herself, and she wants her books back.",
						},
					},
				},
				-- 8. The finale: Madame Mohair in the field
				{
					hero = {
						kind = "finale",
						enemy = "Interceptor",
						dress = "Mohair",
						hpMult = 62,
						adds = { { "SneakBot", 3 }, { "ShieldBearer", 1 } },
						range = { 40, 120 },
						text = "Stop Madame Mohair and save the show",
						villainText = "Topple Madame Mohair and keep her books",
					},
					villain = "same",
					at = "ZoneZwoolFold",
					lines = {
						{
							who = "mohair",
							hero = "Every fleece in this county is MINE to knit! Time I wrapped you up, hero!",
							villain = "My wool, my books, my collection! I'll knit you into a scarf, thief!",
						},
					},
				},
			},
		},
		-- 2026-11-27 (Lane B, Everything Left 54: the Old Quarry's sixth chain): The Monster Truck Rally. Roxie
		-- drives Big Momma, the monster truck that jumps the quarry's dirt ramps every weekend in front of the whole
		-- county, and this week her ramps collapse, her wheels go missing and robots wreck the pits. The twist lands
		-- at step 4: it is Lugnut Lou, the demolition derby boss, wrecking the rally so the quarry's owners rent him
		-- the floor for his derby. The Vigil keep the rally safe and get Big Momma jumping; the Dread Syndicate rob
		-- his derby's prize purse and sell his rigged car list. Both face Lugnut Lou on the quarry floor.
		{
			id = "TruckRally",
			bit = 70,
			name = "The Monster Truck Rally",
			layer = "district",
			district = "OldQuarry",
			giver = "Roxie",
			site = "ZoneZwRallyPits",
			unlock = { story = 3, level = 20 }, -- after Act 1's third mission, at the Old Quarry's level floor
			villain = { name = "LUGNUT LOU", title = "THE DERBY BOSS" },
			reward = { share = 3, title = "Ramp Jumper" },
			blurb = {
				hero = "The monster truck rally's ramps collapse and robots wreck the pits before every show.",
				villain = "A derby boss is wrecking a truck rally to take the quarry. His prize purse is fat.",
			},
			lines = {
				offer = {
					hero = "Big Momma jumps those ramps for two thousand fans a week. Someone wants her off. Help me?",
					villain = "Somebody's wrecking my rally, and wrecking costs money. Want to find out whose?",
				},
				resume = {
					hero = "The robots are back in the pits. Let's go.",
					villain = "His robots are back in the pits. Let's go.",
				},
				done = {
					hero = "Big Momma flew forty feet and the crowd went wild! Your name's on her hood now, hero.",
					villain = "His purse is empty and his list is sold. Now keep your hands off Big Momma.",
				},
			},
			steps = {
				-- 1. Roxie in the pits
				{
					hero = { kind = "talk", text = "Meet Roxie at the rally pits" },
					villain = { kind = "talk", text = "Get Roxie's tip at the rally pits" },
					at = "ZoneZwRallyPits",
					lines = {
						{
							who = "Roxie",
							hero = "Collapsed ramps, a stolen wheel and robots smashing the pits, every show. Help!",
							villain = "Whoever's wrecking my rally pays for robots. That's money, and it isn't mine.",
						},
						{
							who = "patch",
							hero = "Robots are smashing the pits right now! Scrap them before they reach Big Momma!",
							villain = "Their robots dropped three toolboxes in the pits. Grab them before they come back!",
						},
					},
				},
				-- 2. The wreckers / the toolboxes
				{
					hero = {
						kind = "fight",
						squads = { { "SneakBot", 3 }, { "BurglarBot", 1 } },
						range = { 40, 140 },
						text = "Scrap the wrecking robots in the pits",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "SparkDrone", 2 },
						text = "Grab three dropped toolboxes",
					},
					at = "ZoneZwRallyPits",
					lines = {
						{
							who = "lugnut",
							text = "Smash it all, boys! No ramps, no rally, and this pit is MINE!",
						},
					},
				},
				-- 3. The driver / the courier
				{
					hero = {
						kind = "carry",
						range = { 60, 140 },
						text = "Fly a trapped pit mechanic to the medics",
					},
					villain = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Catch the courier bot with the car list",
					},
					at = "ZoneZwRallyPits",
					lines = {
						{
							who = "Roxie",
							hero = "Dale's pinned under a toppled tyre stack! Get him to the medic tent!",
							villain = "That bot's carrying a list of derby cars. Catch it and see who it's for!",
						},
					},
				},
				-- 4. The twist: Lugnut Lou
				{
					hero = {
						kind = "photo",
						count = 3,
						range = { 30, 120 },
						text = "Photograph three robots in derby paint",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Sell the car list to a rival racer",
					},
					at = "ZoneZwRallyPits",
					scene = "cityWatch",
					lines = {
						{
							who = "patch",
							hero = "Lugnut Lou's derby colours on every robot! The derby boss wants the quarry floor!",
							villain = "The racer knows that list: Lugnut Lou's rigged derby cars! He wants this floor!",
						},
						{
							who = "Roxie",
							hero = "Lou! He's wanted this floor for his smash-up derby for years. Not while I'm driving.",
							villain = "Lou! Then his derby purse is sitting in his trailer right now. Help yourself.",
						},
					},
				},
				-- 5. The jump / hold the pits
				{
					hero = {
						kind = "hold",
						seconds = 20,
						radius = 12,
						text = "Guard the ramp while Big Momma jumps",
					},
					villain = {
						kind = "hold",
						seconds = 20,
						radius = 10,
						text = "Hold the pits while your crew hits his trailer",
					},
					at = "ZoneZwRallyPits",
					lines = {
						{
							who = "lugnut",
							hero = "She's jumping?! Robots, knock that ramp flat before she lands!",
							villain = "My purse! My trailer! Somebody stop those thieves!",
						},
					},
				},
				-- 6. The crushers / the keys
				{
					hero = {
						kind = "fight",
						squads = { { "SneakBot", 2 }, { "ShieldBearer", 1 }, { "SparkDrone", 2 } },
						range = { 40, 140 },
						text = "Scrap the robots driving his crusher cars",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "ShieldBearer", 1 },
						text = "Grab the keys to his three derby cars",
					},
					at = "ZoneZwRallyPits",
					lines = {
						{
							who = "patch",
							hero = "His robots are driving crusher cars at the stands! Scrap them before they hit the crowd!",
							villain = "Three car keys, three rigged derby cars. A scrapyard pays good money for those.",
						},
					},
				},
				-- 7. The quarry office / the getaway
				{
					hero = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Take the photos to the quarry's owners",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Outrun his drones to the scrapyard",
					},
					at = "ZoneZwRallyPits",
					lines = {
						{
							who = "lodestar",
							hero = "The owners threw his derby out. But Lugnut Lou has come to the pits himself, and he's furious.",
							villain = "The scrapyard paid. Lugnut Lou has come to the pits himself, and he wants his keys back.",
						},
					},
				},
				-- 8. The finale: Lugnut Lou on the quarry floor
				{
					hero = {
						kind = "finale",
						enemy = "Captain",
						dress = "Lugnut",
						hpMult = 20,
						adds = { { "SneakBot", 3 }, { "ShieldBearer", 1 } },
						range = { 40, 120 },
						text = "Stop Lugnut Lou and save the rally",
						villainText = "Topple Lugnut Lou and keep his keys",
					},
					villain = "same",
					at = "ZoneZwRallyPits",
					lines = {
						{
							who = "lugnut",
							hero = "This floor's for SMASHING, not jumping! Time you got crushed, hero!",
							villain = "My purse, my keys, my cars! I'll flatten you like a tin can, thief!",
						},
					},
				},
			},
		},
		-- 2026-11-27 (Lane B, Everything Left 54: Farmland's eighth chain): The Ice Rink. Ingrid coaches the
		-- county kids on the frozen meadow pond, and the winter carnival is a week away, but the ice keeps
		-- melting overnight, the ice machine breaks and robots chase the skaters off. The twist lands at step 4: it is
		-- Slush Sullivan, the heater salesman, melting the rink so the town pays for his indoor SunDome instead. The
		-- Vigil keep the ice frozen for the carnival; the Dread Syndicate rob his showroom's till and sell his
		-- heater plans. Both face Slush Sullivan on the ice.
		{
			id = "IceRink",
			bit = 71,
			name = "The Ice Rink",
			layer = "district",
			district = "Farmland",
			giver = "Ingrid",
			site = "ZoneZwRink",
			unlock = { story = 3, level = 12 }, -- after Act 1's third mission, at the Farmland's level floor
			villain = { name = "SLUSH SULLIVAN", title = "THE HEATWAVE MAN" },
			reward = { share = 3, title = "Ice Dancer" },
			blurb = {
				hero = "The county's pond rink melts every night a week before the kids' winter carnival.",
				villain = "A heater salesman is melting an ice rink to sell the town a dome. His till is full.",
			},
			lines = {
				offer = {
					hero = "Fifty kids skate in the carnival next week, and every night my ice turns to soup. Help?",
					villain = "Somebody's melting my rink, and that takes money. Want to find out whose?",
				},
				resume = {
					hero = "The ice is going soft again. Let's go.",
					villain = "His robots are back at the rink. Let's go.",
				},
				done = {
					hero = "Hard ice and fifty kids spinning! You skate free here forever, hero. Bring your own skates.",
					villain = "His till's empty and his plans are sold. Now keep your hot hands off my ice.",
				},
			},
			steps = {
				-- 1. Ingrid at the rink
				{
					hero = { kind = "talk", text = "Meet Ingrid at the frozen pond rink" },
					villain = { kind = "talk", text = "Get Ingrid's tip at the frozen pond rink" },
					at = "ZoneZwRink",
					lines = {
						{
							who = "Ingrid",
							hero = "Every morning the ice is a puddle, the ice machine's smashed and robots scare my skaters.",
							villain = "Whoever's melting my rink pays for robots. That's money, and it isn't mine.",
						},
						{
							who = "patch",
							hero = "Robots with heat lamps are at the rink right now! Scrap them before the ice goes!",
							villain = "Their robots dropped three heater cases by the rink. Grab them before they come back!",
						},
					},
				},
				-- 2. The heat lamps / the cases
				{
					hero = {
						kind = "fight",
						squads = { { "SneakBot", 3 }, { "BurglarBot", 1 } },
						range = { 40, 140 },
						text = "Scrap the robots with the heat lamps",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "SparkDrone", 2 },
						text = "Grab three dropped heater cases",
					},
					at = "ZoneZwRink",
					lines = {
						{
							who = "slush",
							text = "Melt it, melt it all! Who wants cold toes when they can have my dome?",
						},
					},
				},
				-- 3. The skater / the courier
				{
					hero = {
						kind = "carry",
						range = { 60, 140 },
						text = "Fly a skater off the cracking ice",
					},
					villain = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Catch the courier bot with the heater order",
					},
					at = "ZoneZwRink",
					lines = {
						{
							who = "Ingrid",
							hero = "Little Oona's out in the middle and the ice is cracking round her! Get her off!",
							villain = "That bot's carrying an order for fifty heaters. Catch it and see who's paying!",
						},
					},
				},
				-- 4. The twist: Slush Sullivan
				{
					hero = {
						kind = "photo",
						count = 3,
						range = { 30, 120 },
						text = "Photograph three robots with SunDome stickers",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Sell the heater order to a rival dealer",
					},
					at = "ZoneZwRink",
					scene = "cityWatch",
					lines = {
						{
							who = "patch",
							hero = "SunDome stickers on every robot! Slush Sullivan's heaters are melting the rink!",
							villain = "The dealer knows that order: Slush Sullivan's! He's selling the town a heated dome!",
						},
						{
							who = "Ingrid",
							hero = "Sullivan! He wants the council to pay for his dome, so he's melting our rink. Not a chance.",
							villain = "Sullivan! Then his showroom till is full of dome deposits. Help yourself.",
						},
					},
				},
				-- 5. The practice / hold the rink
				{
					hero = {
						kind = "hold",
						seconds = 20,
						radius = 12,
						text = "Guard the rink while the kids practise",
					},
					villain = {
						kind = "hold",
						seconds = 20,
						radius = 10,
						text = "Hold the rink while your crew hits his showroom",
					},
					at = "ZoneZwRink",
					lines = {
						{
							who = "slush",
							hero = "Practising? On MY puddle? Robots, crank those lamps to full!",
							villain = "My till! My showroom! Somebody stop those thieves!",
						},
					},
				},
				-- 6. The boilers / the plans
				{
					hero = {
						kind = "fight",
						squads = { { "SneakBot", 2 }, { "ShieldBearer", 1 }, { "SparkDrone", 2 } },
						range = { 40, 140 },
						text = "Scrap the robots guarding his boilers",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "ShieldBearer", 1 },
						text = "Grab his three dome plans",
					},
					at = "ZoneZwRink",
					lines = {
						{
							who = "patch",
							hero = "He's hidden boilers under the pond! Scrap the robots on them and the ice comes back!",
							villain = "Three dome plans, the whole SunDome. A rival builder would pay a fortune.",
						},
					},
				},
				-- 7. The council / the getaway
				{
					hero = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Take the photos to the town council",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Outrun his drones to the rival builder",
					},
					at = "ZoneZwRink",
					lines = {
						{
							who = "lodestar",
							hero = "The council binned his dome. But Slush Sullivan has come to the rink himself, and he's boiling.",
							villain = "The builder paid. Slush Sullivan has come to the rink himself, and he wants his plans back.",
						},
					},
				},
				-- 8. The finale: Slush Sullivan on the ice
				{
					hero = {
						kind = "finale",
						enemy = "Grappler",
						dress = "Slush",
						hpMult = 16,
						adds = { { "SneakBot", 3 }, { "ShieldBearer", 1 } },
						range = { 40, 120 },
						text = "Stop Slush Sullivan and save the rink",
						villainText = "Topple Slush Sullivan and keep his plans",
					},
					villain = "same",
					at = "ZoneZwRink",
					lines = {
						{
							who = "slush",
							hero = "Nobody needs ice when they've got my dome! Time you melted, hero!",
							villain = "My till, my plans, my dome! I'll turn you into a puddle, thief!",
						},
					},
				},
			},
		},
		-- 2026-11-27 (Lane B, Everything Left 54: a seventh Underwater chain): The Pearl Farm. Kailani grows pearls
		-- in rows of oyster cages on the Coral Shelf and sells them to pay for the bay's turtle hospital, and this week
		-- her cages are cut open, her oysters pried and robot divers chase her off her own farm. The twist lands at step
		-- 4: it is Percival Pearl-Eye, the jewel thief, stealing her pearls for his fake "sunken treasure" sale and
		-- scaring her off so he can take the whole bed. The Vigil save the oysters and the turtle hospital's money;
		-- the Dread Syndicate rob his yacht's jewel case and sell his buyer list. Both face Percival on the seabed.
		{
			id = "PearlFarm",
			bit = 72,
			name = "The Pearl Farm",
			layer = "district",
			district = "Underwater",
			giver = "Kailani",
			site = "ZoneZwPearlFarm",
			unlock = { story = 3, level = 16 }, -- after Act 1's third mission, at the shelf's level band
			villain = { name = "PERCIVAL PEARL-EYE", title = "THE PEARL THIEF" },
			reward = { share = 3, title = "Pearl Keeper" },
			blurb = {
				hero = "Robot divers cut open a pearl farm's cages that pay for the bay's turtle hospital.",
				villain = "A jewel thief is stealing pearls off the shelf. His yacht's jewel case is stuffed.",
			},
			lines = {
				offer = {
					hero = "Every pearl I grow pays for the turtle hospital, and someone's stealing them. Help me?",
					villain = "Somebody's stealing my pearls, and pearls sell high. Want to find out who?",
				},
				resume = {
					hero = "The divers are back at the cages. Let's go.",
					villain = "His divers are back at the farm. Let's go.",
				},
				done = {
					hero = "The cages are mended and the turtles are fed! Take a pearl, hero. You earned the shiniest one.",
					villain = "His jewels are gone and his list is sold. Now keep your hands off my oysters, please.",
				},
			},
			steps = {
				-- 1. Kailani at the farm
				{
					hero = { kind = "talk", text = "Meet Kailani at her pearl farm" },
					villain = { kind = "talk", text = "Get Kailani's tip at her pearl farm" },
					at = "ZoneZwPearlFarm",
					lines = {
						{
							who = "Kailani",
							hero = "Cages cut open, oysters pried and robot divers chasing me off my own farm. Help!",
							villain = "Whoever's stealing my pearls pays for robots. That's money, and it isn't mine.",
						},
						{
							who = "patch",
							hero = "Robot divers are prying the oysters right now! Scrap them before they empty the rows!",
							villain = "Their divers dropped three pearl pouches by the cages. Grab them before they swim back!",
						},
					},
				},
				-- 2. The pryers / the pouches
				{
					hero = {
						kind = "fight",
						squads = { { "Diver", 4 }, { "Anchor", 1 } },
						range = { 60, 150 },
						text = "Scrap the divers prying the oysters",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 60, 180 },
						guards = { "Diver", 2 },
						text = "Grab three dropped pearl pouches",
					},
					at = "ZoneZwPearlFarm",
					lines = {
						{
							who = "percival",
							text = "Pry them, pocket them! Every pearl here will be MY sunken treasure!",
						},
					},
				},
				-- 3. The turtle / the courier
				{
					hero = {
						kind = "carry",
						range = { 60, 140 },
						text = "Swim a tangled turtle up to the hospital boat",
					},
					villain = {
						kind = "chase",
						enemy = "Diver",
						hops = 5,
						speed = 20,
						text = "Catch the diver bot with the buyer list",
					},
					at = "ZoneZwPearlFarm",
					lines = {
						{
							who = "Kailani",
							hero = "Shelly the turtle is caught in a cut cage net! Get her up to the hospital boat!",
							villain = "That bot's carrying a list of pearl buyers. Catch it and see who's selling!",
						},
					},
				},
				-- 4. The twist: Percival Pearl-Eye
				{
					hero = {
						kind = "fetch",
						count = 3,
						range = { 60, 180 },
						guards = { "Diver", 1 },
						text = "Find three of his dropped treasure tags",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Sell the buyer list to a rival jeweller",
					},
					at = "ZoneZwPearlFarm",
					scene = "cityWatch",
					lines = {
						{
							who = "patch",
							hero = "The tags say SUNKEN TREASURE: Percival Pearl-Eye's fake sale! He's selling her pearls!",
							villain = "The jeweller knows that list: Percival Pearl-Eye's! He sells farm pearls as treasure!",
						},
						{
							who = "Kailani",
							hero = "Percival! He offered to buy my whole bed and I said no. So now he's stealing it.",
							villain = "Percival! Then his yacht's jewel case is full of my pearls. Help yourself.",
						},
					},
				},
				-- 5. Guard the reseeding / hold the seabed
				{
					hero = {
						kind = "hold",
						seconds = 20,
						radius = 12,
						text = "Guard the cages while Kailani reseeds",
					},
					villain = {
						kind = "hold",
						seconds = 20,
						radius = 10,
						text = "Hold the seabed while your crew hits his yacht",
					},
					at = "ZoneZwPearlFarm",
					lines = {
						{
							who = "percival",
							hero = "Reseeding? How quaint. Divers, cut every cage she mends!",
							villain = "My jewels! My yacht! Somebody stop those pirates!",
						},
					},
				},
				-- 6. The torpedo sentries / the charts
				{
					hero = {
						kind = "fight",
						squads = { { "Diver", 3 }, { "TorpedoSentry", 2 } },
						range = { 60, 150 },
						text = "Wreck the sentries on his oyster dredge",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 60, 180 },
						guards = { "Anchor", 1 },
						text = "Grab his three bed charts",
					},
					at = "ZoneZwPearlFarm",
					lines = {
						{
							who = "patch",
							hero = "He's parked a dredge to scoop the whole bed! Wreck its sentries and it stops!",
							villain = "Three charts of every oyster bed in the bay. A rival farm would pay a fortune.",
						},
					},
				},
				-- 7. The harbour board / the getaway
				{
					hero = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Take the treasure tags to the harbour board",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Outswim his sentries to the rival farm",
					},
					at = "ZoneZwPearlFarm",
					lines = {
						{
							who = "lodestar",
							hero = "The board shut his sale down. But Percival has come down to the shelf himself, and he's furious.",
							villain = "The rival farm paid. Percival has come down to the shelf himself, and he wants his charts back.",
						},
					},
				},
				-- 8. The finale: Percival on the seabed
				{
					hero = {
						kind = "finale",
						enemy = "Anchor",
						dress = "Percival",
						hpMult = 9,
						adds = { { "Diver", 3 } },
						range = { 40, 100 },
						text = "Stop Percival Pearl-Eye and save the farm",
						villainText = "Topple Percival and keep his charts",
					},
					villain = "same",
					at = "ZoneZwPearlFarm",
					lines = {
						{
							who = "percival",
							hero = "Every pearl in this bay belongs in MY case! Time you sank, hero!",
							villain = "My jewels, my charts, my treasure! You're going to the bottom, thief!",
						},
					},
				},
			},
		},
		-- 2026-11-27 (Lane B, Everything Left 54: Farmland's ninth chain): The Pony Rescue. Daisy takes in old and
		-- unwanted ponies and lets the county kids ride them on Saturdays, and this week her fences are cut, her ponies
		-- go missing in the night and robot wranglers chase the rest across the fields. The twist lands at step 4: it is
		-- Bronco Bixby, the rodeo crook, rounding up her ponies for his rigged travelling rodeo. The Vigil bring the
		-- ponies home; the Dread Syndicate rob his rodeo's ticket box and sell his rigged bull list. Both face Bronco
		-- Bixby in the paddock.
		{
			id = "PonyRescue",
			bit = 73,
			name = "The Pony Rescue",
			layer = "district",
			district = "Farmland",
			giver = "Daisy",
			site = "ZoneZwPaddock",
			unlock = { story = 3, level = 12 }, -- after Act 1's third mission, at the Farmland's level floor
			villain = { name = "BRONCO BIXBY", title = "THE RODEO CROOK" },
			reward = { share = 3, title = "Pony Pal" },
			blurb = {
				hero = "Rescued ponies vanish in the night and robot wranglers chase the rest off the farm.",
				villain = "A rodeo crook is rustling ponies for his rigged show. His ticket box is full.",
			},
			lines = {
				offer = {
					hero = "Twelve old ponies, a hundred happy kids on Saturdays, and someone's stealing them. Help?",
					villain = "Somebody's rustling my ponies, and rustling pays. Want to find out who's buying?",
				},
				resume = {
					hero = "The wranglers are back at the fences. Let's go.",
					villain = "His wranglers are back in the paddock. Let's go.",
				},
				done = {
					hero = "Every pony home and the kids riding again! Pick a pony, hero. Pickles likes you best.",
					villain = "His box is empty and his list is sold. Now leave my ponies out of your business.",
				},
			},
			steps = {
				-- 1. Daisy at the paddock
				{
					hero = { kind = "talk", text = "Meet Daisy at her pony paddock" },
					villain = { kind = "talk", text = "Get Daisy's tip at her pony paddock" },
					at = "ZoneZwPaddock",
					lines = {
						{
							who = "Daisy",
							hero = "Cut fences, three ponies gone and robot wranglers chasing the rest. Help me!",
							villain = "Whoever's rustling my ponies pays for robots. That's money, and it isn't mine.",
						},
						{
							who = "patch",
							hero = "Robot wranglers are at the fence right now! Scrap them before they lasso another pony!",
							villain = "Their robots dropped three saddlebags by the fence. Grab them before they come back!",
						},
					},
				},
				-- 2. The wranglers / the saddlebags
				{
					hero = {
						kind = "fight",
						squads = { { "SneakBot", 3 }, { "BurglarBot", 1 } },
						range = { 40, 140 },
						text = "Scrap the robot wranglers at the fence",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "SparkDrone", 2 },
						text = "Grab three dropped saddlebags",
					},
					at = "ZoneZwPaddock",
					lines = {
						{
							who = "bixby",
							text = "Yee-haw! Rope 'em all, boys! Every pony here rides in MY rodeo!",
						},
					},
				},
				-- 3. The foal / the courier
				{
					hero = {
						kind = "carry",
						range = { 60, 140 },
						text = "Fly a lost foal back to the paddock",
					},
					villain = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Catch the courier bot with the bull list",
					},
					at = "ZoneZwPaddock",
					lines = {
						{
							who = "Daisy",
							hero = "Little Pickles bolted into the wheat when the robots came. Bring him home!",
							villain = "That bot's carrying a list of rodeo bulls, rigged ones. Catch it and see whose!",
						},
					},
				},
				-- 4. The twist: Bronco Bixby
				{
					hero = {
						kind = "photo",
						count = 3,
						range = { 30, 120 },
						text = "Photograph three robots in rodeo hats",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Sell the bull list to a rival rodeo",
					},
					at = "ZoneZwPaddock",
					scene = "cityWatch",
					lines = {
						{
							who = "patch",
							hero = "Bixby's Rodeo hats on every robot! Bronco Bixby is rustling ponies for his show!",
							villain = "The rodeo boss knows that list: Bronco Bixby's rigged bulls! He's rustling ponies!",
						},
						{
							who = "Daisy",
							hero = "Bixby! He wanted my ponies for his rodeo and I said they've earned a rest. Never.",
							villain = "Bixby! Then his rodeo's ticket box is sitting in his trailer. Help yourself.",
						},
					},
				},
				-- 5. The ride / hold the paddock
				{
					hero = {
						kind = "hold",
						seconds = 20,
						radius = 12,
						text = "Guard the paddock while the kids ride",
					},
					villain = {
						kind = "hold",
						seconds = 20,
						radius = 10,
						text = "Hold the paddock while your crew hits his trailer",
					},
					at = "ZoneZwPaddock",
					lines = {
						{
							who = "bixby",
							hero = "Pony rides? Not on my watch! Wranglers, scatter the lot!",
							villain = "My tickets! My trailer! Somebody stop those rustlers!",
						},
					},
				},
				-- 6. The pens / the brands
				{
					hero = {
						kind = "fight",
						squads = { { "SneakBot", 2 }, { "ShieldBearer", 1 }, { "SparkDrone", 2 } },
						range = { 40, 140 },
						text = "Scrap the robots guarding his pony pens",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "ShieldBearer", 1 },
						text = "Grab his three rodeo ledgers",
					},
					at = "ZoneZwPaddock",
					lines = {
						{
							who = "patch",
							hero = "He's penned the stolen ponies behind the barn! Scrap the guards and open the gates!",
							villain = "Three ledgers, every rigged ride he's sold. A rival rodeo would pay a fortune.",
						},
					},
				},
				-- 7. The sheriff / the getaway
				{
					hero = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Take the photos to the county sheriff",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Outrun his drones to the rival rodeo",
					},
					at = "ZoneZwPaddock",
					lines = {
						{
							who = "lodestar",
							hero = "The sheriff shut his rodeo down. But Bronco Bixby has ridden out here himself, and he's furious.",
							villain = "The rival rodeo paid. Bronco Bixby has ridden out here himself, and he wants his ledgers back.",
						},
					},
				},
				-- 8. The finale: Bronco Bixby in the paddock
				{
					hero = {
						kind = "finale",
						enemy = "Captain",
						dress = "Bixby",
						hpMult = 15,
						adds = { { "SneakBot", 3 }, { "ShieldBearer", 1 } },
						range = { 40, 120 },
						text = "Stop Bronco Bixby and save the ponies",
						villainText = "Topple Bronco Bixby and keep his ledgers",
					},
					villain = "same",
					at = "ZoneZwPaddock",
					lines = {
						{
							who = "bixby",
							hero = "Those ponies are MY show stars now! Time you got roped, hero!",
							villain = "My tickets, my ledgers, my rodeo! I'll rope you like a calf, thief!",
						},
					},
				},
			},
		},
		-- 2026-11-27 (Lane B, Everything Left 54: the Old Quarry's seventh chain): The Climbing Club. Petra runs the
		-- free climbing club on the old quarry's cut face, and kids from all over the city learn to climb there for
		-- nothing. This week the holds come loose, the bolts are cut and robots chase the climbers off the wall. The
		-- twist lands at step 4: it is Granite Gorman, who owns the city's pricey gym chain, wrecking the free wall
		-- so every climber has to pay him. The Vigil save the wall and the club; the Dread Syndicate rob his gym's
		-- cash and sell his member list. Both face Granite Gorman at the foot of the wall.
		{
			id = "ClimbingClub",
			bit = 74,
			name = "The Climbing Club",
			layer = "district",
			district = "OldQuarry",
			giver = "Petra",
			site = "ZoneZwCragWall",
			unlock = { story = 3, level = 20 }, -- after Act 1's third mission, at the Old Quarry's level floor
			villain = { name = "GRANITE GORMAN", title = "THE GYM TYCOON" },
			reward = { share = 3, title = "Cliff Climber" },
			blurb = {
				hero = "The free climbing wall is falling apart, and robots chase the climbers off it.",
				villain = "A gym tycoon is wrecking a free climbing wall. His gym's cash box is full.",
			},
			lines = {
				offer = {
					hero = "Cut bolts, loose holds, robots on my wall. The kids learn to climb here for free. Help?",
					villain = "Someone's paying robots to wreck my wall. Paying a lot. Want to find out who?",
				},
				resume = {
					hero = "The robots are back on the wall. Let's go.",
					villain = "His robots are back at the wall. Let's go.",
				},
				done = {
					hero = "New bolts, every route open and the kids back on the rock! Climb with us anytime, hero.",
					villain = "His cash is gone and his list is sold. Now let my climbers be.",
				},
			},
			steps = {
				-- 1. Petra at the wall
				{
					hero = { kind = "talk", text = "Meet Petra at her climbing wall" },
					villain = { kind = "talk", text = "Get Petra's tip at her climbing wall" },
					at = "ZoneZwCragWall",
					lines = {
						{
							who = "Petra",
							hero = "Somebody cut half my bolts last night, and now robots are pulling the holds off!",
							villain = "Robots wrecking a free wall cost money. Whoever pays them has plenty.",
						},
						{
							who = "patch",
							hero = "Robots on the wall right now! Scrap them before they pull another route down!",
							villain = "Their robots dropped three bags of cut bolts. Grab them before they come back!",
						},
					},
				},
				-- 2. The robots / the bolt bags
				{
					hero = {
						kind = "fight",
						squads = { { "SneakBot", 3 }, { "BurglarBot", 1 } },
						range = { 40, 140 },
						text = "Scrap the robots pulling the holds off",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "SparkDrone", 2 },
						text = "Grab three bags of cut bolts",
					},
					at = "ZoneZwCragWall",
					lines = {
						{
							who = "gorman",
							text = "Free climbing? Nothing's free. Tear it all down, boys!",
						},
					},
				},
				-- 3. The stuck climber / the courier
				{
					hero = {
						kind = "carry",
						range = { 60, 140 },
						text = "Fly a stuck climber down from the ledge",
					},
					villain = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Catch the courier bot with the member list",
					},
					at = "ZoneZwCragWall",
					lines = {
						{
							who = "Petra",
							hero = "One of my kids is stuck on the high ledge with her rope cut. Get her down, please!",
							villain = "That bot's carrying a gym's member list. Catch it and see whose!",
						},
					},
				},
				-- 4. The twist: Granite Gorman
				{
					hero = {
						kind = "photo",
						count = 3,
						range = { 30, 120 },
						text = "Photograph three robots in gym shirts",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Sell the member list to a rival gym",
					},
					at = "ZoneZwCragWall",
					scene = "cityWatch",
					lines = {
						{
							who = "patch",
							hero = "Gorman Gyms shirts on every robot! Granite Gorman is wrecking the free wall!",
							villain = "The rival gym knows that list: Granite Gorman's! He's wrecking the free wall!",
						},
						{
							who = "Petra",
							hero = "Gorman! He offered to buy my club, and I said climbing should be free. Never.",
							villain = "Gorman! Then his gym's cash box is sitting in his office. Help yourself.",
						},
					},
				},
				-- 5. The re-bolt / hold the wall
				{
					hero = {
						kind = "hold",
						seconds = 20,
						radius = 12,
						text = "Guard the wall while Petra re-bolts it",
					},
					villain = {
						kind = "hold",
						seconds = 20,
						radius = 10,
						text = "Hold the wall while your crew hits his gym",
					},
					at = "ZoneZwCragWall",
					lines = {
						{
							who = "gorman",
							hero = "New bolts? Not on my watch! Robots, rip them out again!",
							villain = "My cash box! My office! Somebody stop those thieves!",
						},
					},
				},
				-- 6. The rope store / the cash pouches
				{
					hero = {
						kind = "fight",
						squads = { { "SneakBot", 2 }, { "ShieldBearer", 1 }, { "SparkDrone", 2 } },
						range = { 40, 140 },
						text = "Scrap the robots guarding the stolen ropes",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "ShieldBearer", 1 },
						text = "Grab his three cash pouches",
					},
					at = "ZoneZwCragWall",
					lines = {
						{
							who = "patch",
							hero = "He's stashed the club's stolen ropes in the old shed! Scrap the guards and get them back!",
							villain = "Three cash pouches, every fee he's charged this month. Grab the lot.",
						},
					},
				},
				-- 7. The ranger / the getaway
				{
					hero = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Take the photos to the quarry ranger",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Outrun his drones out of the quarry",
					},
					at = "ZoneZwCragWall",
					lines = {
						{
							who = "lodestar",
							hero = "The ranger fined his gyms. But Granite Gorman has come down to the wall himself, and he's furious.",
							villain = "You got away clean. Granite Gorman has come down to the wall himself, and he wants his cash back.",
						},
					},
				},
				-- 8. The finale: Granite Gorman at the wall
				{
					hero = {
						kind = "finale",
						enemy = "Interceptor",
						dress = "Gorman",
						hpMult = 66,
						adds = { { "SneakBot", 3 }, { "ShieldBearer", 1 } },
						range = { 40, 120 },
						text = "Stop Granite Gorman and save the wall",
						villainText = "Topple Granite Gorman and keep his cash",
					},
					villain = "same",
					at = "ZoneZwCragWall",
					lines = {
						{
							who = "gorman",
							hero = "This rock is MY gym's competition, hero! Time you took a fall!",
							villain = "My cash, my list, my gyms! You'll pay for every cent, thief!",
						},
					},
				},
			},
		},
		-- 2026-11-27 (Lane B, Everything Left 54: the city park's first chain): The Carousel. Lottie keeps the park's old
		-- carousel turning, and every child in the city has ridden its hand-carved horses. This week robots pry the
		-- horses off their poles one by one and run off with them. The twist lands at step 4: it is Silas Sterling,
		-- the city's grand auctioneer, stealing the horses to sell to rich collectors as antiques. The Vigil save the
		-- horses and the carousel; the Dread Syndicate rob his auction vault and sell his buyers' list. Both face
		-- Silas Sterling by the carousel.
		{
			id = "Carousel",
			bit = 75,
			name = "The Carousel",
			layer = "district",
			district = "Park",
			giver = "Lottie",
			site = "ZoneZwzCarousel",
			unlock = { story = 1, level = 4 }, -- gaps122 (nate 2026-12-18): after the prologue, the park's hub floor (was mission 3, level 8)
			villain = { name = "SILAS STERLING", title = "THE AUCTIONEER" },
			reward = { share = 3, title = "Carousel Keeper" },
			blurb = {
				hero = "Robots are stealing the park carousel's carved horses, one by one.",
				villain = "Someone is stealing carousel horses to sell. His vault must be full.",
			},
			lines = {
				offer = {
					hero = "Robots are prying my horses off their poles! Every kid in the city rode them. Help?",
					villain = "Someone's paying robots to steal my horses. Paying a lot. Want to know who?",
				},
				resume = {
					hero = "The robots are back at the carousel. Let's go.",
					villain = "His robots are back at the carousel. Let's go.",
				},
				done = {
					hero = "Every horse home and the music playing again! Ride free anytime, hero.",
					villain = "His vault is empty and his buyers are scattered. Now leave my horses be.",
				},
			},
			steps = {
				-- 1. Lottie at the carousel
				{
					hero = { kind = "talk", text = "Meet Lottie at the park's carousel" },
					villain = { kind = "talk", text = "Get Lottie's tip at the park's carousel" },
					at = "ZoneZwzCarousel",
					lines = {
						{
							who = "Lottie",
							hero = "Three horses gone since Monday, and the robots came back for more this morning!",
							villain = "Somebody pays robots to steal old wooden horses. That's a buyer with deep pockets.",
						},
						{
							who = "patch",
							hero = "Robots on the carousel right now! Scrap them before they pry another horse loose!",
							villain = "Their robots dropped three brass poles by the paths. Grab them, they're worth a bundle!",
						},
					},
				},
				-- 2. The robots / the brass poles
				{
					hero = {
						kind = "fight",
						squads = { { "SneakBot", 3 }, { "BurglarBot", 1 } },
						range = { 40, 140 },
						text = "Scrap the robots prying the horses loose",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "SparkDrone", 2 },
						text = "Grab three dropped brass poles",
					},
					at = "ZoneZwzCarousel",
					lines = {
						{
							who = "sterling",
							text = "Lot seven, the painted grey! Pry it loose and mind the gold leaf!",
						},
					},
				},
				-- 3. The horse thief / the courier
				{
					hero = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Catch the robot running off with a horse",
					},
					villain = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Catch the courier bot with the buyers' list",
					},
					at = "ZoneZwzCarousel",
					lines = {
						{
							who = "Lottie",
							hero = "That one has Bluebell, the oldest horse of all! It's running for the lake path!",
							villain = "That bot's carrying a list of buyers. Catch it and see who's selling!",
						},
					},
				},
				-- 4. The twist: Silas Sterling
				{
					hero = {
						kind = "photo",
						count = 3,
						range = { 30, 120 },
						text = "Photograph three robots with auction tags",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Sell the buyers' list to a rival dealer",
					},
					at = "ZoneZwzCarousel",
					scene = "cityWatch",
					lines = {
						{
							who = "patch",
							hero = "Sterling Auction House tags on every robot! Silas Sterling is stealing the horses!",
							villain = "The rival knows that list: Silas Sterling's! He's selling the horses as antiques!",
						},
						{
							who = "Lottie",
							hero = "Sterling! He said horses this old belong in glass cases, not under children. Never!",
							villain = "Sterling! Then his auction vault is full of stolen treasures. Help yourself.",
						},
					},
				},
				-- 5. Bolt the horses back / hold the carousel
				{
					hero = {
						kind = "hold",
						seconds = 20,
						radius = 12,
						text = "Guard the carousel while Lottie bolts the horses back on",
					},
					villain = {
						kind = "hold",
						seconds = 20,
						radius = 10,
						text = "Hold the carousel while your crew hits his vault",
					},
					at = "ZoneZwzCarousel",
					lines = {
						{
							who = "sterling",
							hero = "Bolting them back on? Going, going... not gone! Robots, pry them off again!",
							villain = "My vault! My catalogue! Somebody stop those thieves!",
						},
					},
				},
				-- 6. The stolen horses / the cash bags
				{
					hero = {
						kind = "fight",
						squads = { { "SneakBot", 2 }, { "ShieldBearer", 1 }, { "SparkDrone", 2 } },
						range = { 40, 140 },
						text = "Scrap the robots guarding the stolen horses",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "ShieldBearer", 1 },
						text = "Grab his three bags of auction money",
					},
					at = "ZoneZwzCarousel",
					lines = {
						{
							who = "patch",
							hero = "He's hidden the stolen horses in crates by the paths! Scrap the guards and bring them home!",
							villain = "Three bags of auction money, every sale this month. Grab the lot.",
						},
					},
				},
				-- 7. The ranger / the getaway
				{
					hero = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Take the photos to the park ranger",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Outrun his drones down the park paths",
					},
					at = "ZoneZwzCarousel",
					lines = {
						{
							who = "lodestar",
							hero = "The ranger closed his auction house. But Silas Sterling has come to the carousel himself.",
							villain = "You got away clean. Silas Sterling has come to the carousel himself, and he wants his money.",
						},
					},
				},
				-- 8. The finale: Silas Sterling at the carousel
				{
					hero = {
						kind = "finale",
						enemy = "Captain",
						dress = "Sterling",
						hpMult = 12,
						adds = { { "SneakBot", 3 }, { "ShieldBearer", 1 } },
						range = { 40, 120 },
						text = "Stop Silas Sterling and save the carousel",
						villainText = "Topple Silas Sterling and keep his money",
					},
					villain = "same",
					at = "ZoneZwzCarousel",
					lines = {
						{
							who = "sterling",
							hero = "Every fine thing has a price, hero, and yours is going under the hammer!",
							villain = "My money, my list, my buyers! Going, going... you're gone, thief!",
						},
					},
				},
			},
		},
		-- 2026-11-27 (Lane B, Everything Left 54: the city park's second chain): The Wishing Fountain. Every coin
		-- thrown into the big fountain by the lake goes to the children's hospital, and Wendell the groundsman skims
		-- them out each month. This week robots drain the fountain at night and haul the wish coins away. The twist lands
		-- at step 4: it is Mortimer Mint, the city's richest coin collector, hunting one rare misprinted penny someone
		-- once wished with, and he keeps every other coin too. The Vigil save the fountain and the hospital's coins;
		-- the Dread Syndicate rob his coin vault and sell his catalogue. Both face Mortimer Mint at the fountain.
		{
			id = "WishingFountain",
			bit = 76,
			name = "The Wishing Fountain",
			layer = "district",
			district = "Park",
			giver = "Wendell",
			site = "ZoneZwzFountain",
			unlock = { story = 3, level = 9 }, -- after Act 1's third mission
			villain = { name = "MORTIMER MINT", title = "THE COIN COLLECTOR" },
			reward = { share = 3, title = "Wish Keeper" },
			blurb = {
				hero = "Robots are draining the park's wishing fountain and stealing the wish coins.",
				villain = "A collector is draining a fountain for one rare coin. His vault is full.",
			},
			lines = {
				offer = {
					hero = "Robots drained my fountain overnight! Those wish coins go to the children's hospital. Help?",
					villain = "Someone's paying robots to drain a fountain for coins. Big money for small change. Curious?",
				},
				resume = {
					hero = "The robots are back at the fountain. Let's go.",
					villain = "His robots are back at the fountain. Let's go.",
				},
				done = {
					hero = "The fountain's full, the coins are safe and the kids get every penny! Make a wish, hero.",
					villain = "His vault's bare and his catalogue's sold. Now leave my fountain alone.",
				},
			},
			steps = {
				-- 1. Wendell at the fountain
				{
					hero = { kind = "talk", text = "Meet Wendell at the wishing fountain" },
					villain = { kind = "talk", text = "Get Wendell's tip at the wishing fountain" },
					at = "ZoneZwzFountain",
					lines = {
						{
							who = "Wendell",
							hero = "Three nights now they've pumped it dry and scooped up every coin. A whole month of wishes!",
							villain = "Robots don't drain fountains for pocket change. Somebody wants one coin in particular.",
						},
						{
							who = "patch",
							hero = "Pump robots on the terrace right now! Scrap them before they drain it again!",
							villain = "Their robots dropped three sacks of coins on the paths. Grab them first!",
						},
					},
				},
				-- 2. The pump robots / the coin sacks
				{
					hero = {
						kind = "fight",
						squads = { { "SneakBot", 3 }, { "BurglarBot", 1 } },
						range = { 40, 140 },
						text = "Scrap the robots draining the fountain",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "SparkDrone", 2 },
						text = "Grab three dropped coin sacks",
					},
					at = "ZoneZwzFountain",
					lines = {
						{
							who = "mint",
							text = "Sift every coin! It's a penny with the date struck twice. Bring me that one!",
						},
					},
				},
				-- 3. The buried sacks / the courier
				{
					hero = {
						kind = "find",
						range = { 80, 200 },
						text = "Find the wish coins the robots hid in the park",
					},
					villain = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Catch the courier bot with his coin catalogue",
					},
					at = "ZoneZwzFountain",
					lines = {
						{
							who = "Wendell",
							hero = "They hid the sacks somewhere in the park to pick up later. Find them before dark!",
							villain = "That bot's carrying a coin catalogue. Catch it and see whose it is!",
						},
					},
				},
				-- 4. The twist: Mortimer Mint
				{
					hero = {
						kind = "photo",
						count = 3,
						range = { 30, 120 },
						text = "Photograph three robots with magnet scoops",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Sell the catalogue to a rival collector",
					},
					at = "ZoneZwzFountain",
					scene = "cityWatch",
					lines = {
						{
							who = "patch",
							hero = "Mint Rare Coins on every scoop! Mortimer Mint is draining the fountain for one penny!",
							villain = "The rival knows that catalogue: Mortimer Mint's! He's hunting one rare penny!",
						},
						{
							who = "Wendell",
							hero = "Mint! He once offered me a fortune for one coin. I said wishes aren't for sale.",
							villain = "Mint! Then his coin vault is just sitting there, full. Help yourself.",
						},
					},
				},
				-- 5. Refill the fountain / hold the terrace
				{
					hero = {
						kind = "hold",
						seconds = 20,
						radius = 12,
						text = "Guard the fountain while Wendell refills it",
					},
					villain = {
						kind = "hold",
						seconds = 20,
						radius = 10,
						text = "Hold the terrace while your crew hits his vault",
					},
					at = "ZoneZwzFountain",
					lines = {
						{
							who = "mint",
							hero = "Refilling it? Then I'll drain it again, and again, until I have my penny!",
							villain = "My vault! My collection! Somebody stop those thieves!",
						},
					},
				},
				-- 6. The coin store / the coin cases
				{
					hero = {
						kind = "fight",
						squads = { { "SneakBot", 2 }, { "ShieldBearer", 1 }, { "SparkDrone", 2 } },
						range = { 40, 140 },
						text = "Scrap the robots guarding the stolen coins",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "ShieldBearer", 1 },
						text = "Grab his three cases of rare coins",
					},
					at = "ZoneZwzFountain",
					lines = {
						{
							who = "patch",
							hero = "He's piled the hospital's coins by the paths for his truck! Scrap the guards and take them back!",
							villain = "Three cases of rare coins, the best of his collection. Grab the lot.",
						},
					},
				},
				-- 7. The coin truck / the getaway
				{
					hero = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Catch his coin trolley before it leaves the park",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Outrun his drones down the park paths",
					},
					at = "ZoneZwzFountain",
					lines = {
						{
							who = "lodestar",
							hero = "Every coin's back. But Mortimer Mint has come to the fountain himself, and he's furious.",
							villain = "You got away clean. Mortimer Mint has come to the fountain himself, and he wants his coins.",
						},
					},
				},
				-- 8. The finale: Mortimer Mint at the fountain
				{
					hero = {
						kind = "finale",
						enemy = "Grappler",
						dress = "Mint",
						hpMult = 13.5, -- about 25 s at level 9
						adds = { { "SneakBot", 3 }, { "ShieldBearer", 1 } },
						range = { 40, 120 },
						text = "Stop Mortimer Mint and save the wish coins",
						villainText = "Topple Mortimer Mint and keep his coins",
					},
					villain = "same",
					at = "ZoneZwzFountain",
					lines = {
						{
							who = "mint",
							hero = "Every coin in this city will be mine, hero, starting with the ones in your pockets!",
							villain = "My coins, my catalogue, my collection! I'll melt you down for scrap, thief!",
						},
					},
				},
			},
		},
		-- 2026-11-27 (Lane B, Everything Left 54: the city park's third chain): The Summer Concert. Olive's band plays
		-- free concerts at the park's bandshell every summer evening, for anyone who comes. This week robots cut the
		-- cables, steal the instruments and drown out the music. The twist lands at step 4: it is Prudence Prim, who owns
		-- Prim Towers beside the park and promised her penthouse buyers a silent view. The Vigil save the concerts; the
		-- Dread Syndicate rob her sales office and sell her buyers' list. Both face Prudence Prim at the bandshell.
		{
			id = "SummerConcert",
			bit = 77,
			name = "The Summer Concert",
			layer = "district",
			district = "Park",
			giver = "Olive",
			site = "ZoneZwzzBandshell",
			unlock = { story = 3, level = 10 }, -- after Act 1's third mission
			villain = { name = "PRUDENCE PRIM", title = "THE NOISE WARDEN" },
			reward = { share = 3, title = "Park Maestro" },
			blurb = {
				hero = "Robots are wrecking the park's free summer concerts at the bandshell.",
				villain = "Someone rich wants a park concert silenced. Her own office is wide open.",
			},
			lines = {
				offer = {
					hero = "Robots cut our cables and stole our drums! The concerts are free for everyone. Help us play?",
					villain = "Somebody's paying robots to stop a free concert. That's big money for a little quiet. Curious?",
				},
				resume = {
					hero = "The robots are back at the bandshell. Let's go.",
					villain = "Her robots are back at the bandshell. Let's go.",
				},
				done = {
					hero = "The band's playing, the lawn's full and the whole park can hear it! Take a bow, hero.",
					villain = "Her office is bare and her buyers' list is sold. Now let my band play.",
				},
			},
			steps = {
				-- 1. Olive at the bandshell
				{
					hero = { kind = "talk", text = "Meet Olive at the bandshell" },
					villain = { kind = "talk", text = "Get Olive's tip at the bandshell" },
					at = "ZoneZwzzBandshell",
					lines = {
						{
							who = "Olive",
							hero = "Every night this week robots cut the cables mid-song. The crowd just drifts home.",
							villain = "Robots don't hate music. Somebody wants this park quiet, and pays well for it.",
						},
						{
							who = "patch",
							hero = "Robots on the lawn cutting the speaker cables right now! Scrap them!",
							villain = "Their robots dropped three instrument cases on the paths. Grab them first!",
						},
					},
				},
				-- 2. The cable cutters / the instrument cases
				{
					hero = {
						kind = "fight",
						squads = { { "SneakBot", 3 }, { "BurglarBot", 1 } },
						range = { 40, 140 },
						text = "Scrap the robots cutting the cables",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "SparkDrone", 2 },
						text = "Grab three dropped instrument cases",
					},
					at = "ZoneZwzzBandshell",
					lines = {
						{
							who = "prim",
							text = "Quiet! I was promised a QUIET park. Keep cutting until the music stops for good.",
						},
					},
				},
				-- 3. The sheet music / the courier
				{
					hero = {
						kind = "find",
						range = { 80, 200 },
						text = "Find the band's stolen sheet music in the park",
					},
					villain = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Catch the courier bot with the complaint letters",
					},
					at = "ZoneZwzzBandshell",
					lines = {
						{
							who = "Olive",
							hero = "They threw our whole songbook into the bushes. Find it before the rain does!",
							villain = "That bot's been mailing noise complaints all week. Catch it and see who signs them!",
						},
					},
				},
				-- 4. The twist: Prudence Prim
				{
					hero = {
						kind = "photo",
						count = 3,
						range = { 30, 120 },
						text = "Photograph three robots with tower badges",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Sell the complaint letters to a newspaper",
					},
					at = "ZoneZwzzBandshell",
					scene = "cityWatch",
					lines = {
						{
							who = "patch",
							hero = "Prim Towers on every badge! Prudence Prim, the tower by the park, wants it silent!",
							villain = "Every letter's signed by one woman: Prudence Prim, who owns Prim Towers by the park!",
						},
						{
							who = "Olive",
							hero = "Prim! She called our concerts a racket at every park meeting this year.",
							villain = "Prim! She promised her buyers a silent view. Her sales office is wide open.",
						},
					},
				},
				-- 5. The concert / the sales office
				{
					hero = {
						kind = "hold",
						seconds = 20,
						radius = 12,
						text = "Guard the bandshell while the band plays",
					},
					villain = {
						kind = "hold",
						seconds = 20,
						radius = 10,
						text = "Hold the lawn while your crew hits her office",
					},
					at = "ZoneZwzzBandshell",
					lines = {
						{
							who = "prim",
							hero = "Music? In MY view? Every robot I own is coming to end this racket!",
							villain = "My sales office! My buyers! Somebody stop those thieves!",
						},
					},
				},
				-- 6. The noise robots / the contracts
				{
					hero = {
						kind = "fight",
						squads = { { "SneakBot", 2 }, { "ShieldBearer", 1 }, { "SparkDrone", 2 } },
						range = { 40, 140 },
						text = "Scrap the robots sent to drown out the band",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "ShieldBearer", 1 },
						text = "Grab three cases of her sales contracts",
					},
					at = "ZoneZwzzBandshell",
					lines = {
						{
							who = "patch",
							hero = "She sent foghorn robots to drown out the band! Scrap them before the next song!",
							villain = "Three cases of penthouse contracts. Her buyers' names are worth a fortune.",
						},
					},
				},
				-- 7. The noise drones / the getaway
				{
					hero = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Catch her foghorn drones on the park paths",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Outrun her guard drones down the park paths",
					},
					at = "ZoneZwzzBandshell",
					lines = {
						{
							who = "lodestar",
							hero = "The band plays on. But Prudence Prim has come to the bandshell herself, and she's livid.",
							villain = "You got away clean. Prudence Prim has come to the bandshell herself, and she wants it all back.",
						},
					},
				},
				-- 8. The finale: Prudence Prim at the bandshell
				{
					hero = {
						kind = "finale",
						enemy = "NullSentinel",
						dress = "Prim",
						hpMult = 7, -- about 24 s at level 10 (the Null Sentinel is sturdy)
						adds = { { "SneakBot", 3 }, { "ShieldBearer", 1 } },
						range = { 40, 120 },
						text = "Stop Prudence Prim and save the concert",
						villainText = "Topple Prudence Prim and keep her buyers' list",
					},
					villain = "same",
					at = "ZoneZwzzBandshell",
					lines = {
						{
							who = "prim",
							hero = "This park WILL be silent, hero, and I'll freeze every last note myself!",
							villain = "My contracts, my buyers, my view! I'll freeze you where you stand, thief!",
						},
					},
				},
			},
		},
		-- 2026-11-27 (Lane B, Everything Left 54: the city park's fourth chain): The Chess Tables. Greta's club plays
		-- free chess round the small fountain every afternoon, and the park tournament's prize is a golden king. This
		-- week robots spy on the players, swap pieces and knock over boards. The twist lands at step 4: it is Lionel
		-- Gambit, the park's champion for ten years, cheating with spy robots to keep his title and the golden king.
		-- The Vigil save the tournament; the Dread Syndicate steal the golden king and sell his cheating gear. Both
		-- face Lionel Gambit at the chess tables.
		{
			id = "ChessTables",
			bit = 78,
			name = "The Chess Tables",
			layer = "district",
			district = "Park",
			giver = "Greta",
			site = "ZoneZwzzzChess",
			unlock = { story = 3, level = 11 }, -- after Act 1's third mission
			villain = { name = "LIONEL GAMBIT", title = "THE GRANDMASTER" },
			reward = { share = 3, title = "Grand Champion" },
			blurb = {
				hero = "Robots are spying on the park's chess players and wrecking the tournament.",
				villain = "The park's chess champ is a cheat. His golden king trophy is up for grabs.",
			},
			lines = {
				offer = {
					hero = "Robots keep knocking our boards over and swapping pieces! The tournament's this week. Help?",
					villain = "Robots spying on a chess game? Someone's cheating for a golden trophy. Want it?",
				},
				resume = {
					hero = "The robots are back at the chess tables. Let's go.",
					villain = "His robots are back at the chess tables. Let's go.",
				},
				done = {
					hero = "A fair tournament at last, and a new champion! Checkmate, hero.",
					villain = "His golden king's gone and his cheating's for sale. Checkmate, I suppose.",
				},
			},
			steps = {
				-- 1. Greta at the chess tables
				{
					hero = { kind = "talk", text = "Meet Greta at the chess tables" },
					villain = { kind = "talk", text = "Get Greta's tip at the chess tables" },
					at = "ZoneZwzzzChess",
					lines = {
						{
							who = "Greta",
							hero = "Every game this week, a robot hums by and someone's queen goes missing. It's not chess anymore!",
							villain = "Robots don't play chess. Somebody's using them to win, and the prize is solid gold.",
						},
						{
							who = "patch",
							hero = "Robots by the tables tipping over boards right now! Scrap them!",
							villain = "Their robots dropped three boxes of chess pieces on the paths. Grab them first!",
						},
					},
				},
				-- 2. The board tippers / the piece boxes
				{
					hero = {
						kind = "fight",
						squads = { { "SneakBot", 3 }, { "BurglarBot", 1 } },
						range = { 40, 140 },
						text = "Scrap the robots wrecking the chess games",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "SparkDrone", 2 },
						text = "Grab three dropped boxes of chess pieces",
					},
					at = "ZoneZwzzzChess",
					lines = {
						{
							who = "gambit",
							text = "Every board, every move, every player. Watch them all. Nobody beats me this year.",
						},
					},
				},
				-- 3. The spy camera / the courier
				{
					hero = {
						kind = "find",
						range = { 80, 200 },
						text = "Find the spy camera hidden in the park",
					},
					villain = {
						kind = "chase",
						enemy = "SneakBot",
						hops = 5,
						speed = 22,
						text = "Catch the courier bot with the spy recordings",
					},
					at = "ZoneZwzzzChess",
					lines = {
						{
							who = "Greta",
							hero = "Somebody's watching our games. There must be a camera in the trees. Find it!",
							villain = "That bot carries every game on tape. Catch it and see who's been watching!",
						},
					},
				},
				-- 4. The twist: Lionel Gambit
				{
					hero = {
						kind = "photo",
						count = 3,
						range = { 30, 120 },
						text = "Photograph three robots with earpiece radios",
					},
					villain = {
						kind = "deliver",
						range = { 150, 300 },
						text = "Sell the spy recordings to a rival player",
					},
					at = "ZoneZwzzzChess",
					scene = "cityWatch",
					lines = {
						{
							who = "patch",
							hero = "Their radios all call one earpiece: Lionel Gambit's, the park champion! He's been cheating!",
							villain = "The rival knows those tapes: they feed one earpiece, Lionel Gambit's, the park champion!",
						},
						{
							who = "Greta",
							hero = "Lionel? Ten years champion, and every game a fake. Oh, that rotten man.",
							villain = "Lionel! Then his golden king sits in his study, and his study is empty all week.",
						},
					},
				},
				-- 5. The tournament / his study
				{
					hero = {
						kind = "hold",
						seconds = 20,
						radius = 12,
						text = "Guard the tables while the final round plays",
					},
					villain = {
						kind = "hold",
						seconds = 20,
						radius = 10,
						text = "Hold the tables while your crew hits his study",
					},
					at = "ZoneZwzzzChess",
					lines = {
						{
							who = "gambit",
							hero = "A fair final? Then I'll flip every board in this park myself!",
							villain = "My study! My golden king! Somebody stop those thieves!",
						},
					},
				},
				-- 6. His guards / the cheating gear
				{
					hero = {
						kind = "fight",
						squads = { { "SneakBot", 2 }, { "ShieldBearer", 1 }, { "SparkDrone", 2 } },
						range = { 40, 140 },
						text = "Scrap the robots sent to stop the final",
					},
					villain = {
						kind = "fetch",
						count = 3,
						range = { 40, 140 },
						guards = { "ShieldBearer", 1 },
						text = "Grab three cases of his cheating gear",
					},
					at = "ZoneZwzzzChess",
					lines = {
						{
							who = "patch",
							hero = "He sent his whole squad to break up the final! Scrap them before the clocks run out!",
							villain = "Earpieces, spy cameras, a hidden screen. Every cheat in chess, packed in three cases.",
						},
					},
				},
				-- 7. The spy drones / the getaway
				{
					hero = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Catch his spy drones on the park paths",
					},
					villain = {
						kind = "race",
						checkpoints = 4,
						gap = 60,
						time = 45,
						text = "Outrun his guard drones down the park paths",
					},
					at = "ZoneZwzzzChess",
					lines = {
						{
							who = "lodestar",
							hero = "The final's done, fair and square. But Lionel Gambit has come to the tables himself, and he's raging.",
							villain = "You got away clean. Lionel Gambit has come to the tables himself, and he wants his king back.",
						},
					},
				},
				-- 8. The finale: Lionel Gambit at the chess tables
				{
					hero = {
						kind = "finale",
						enemy = "Interceptor",
						dress = "Gambit",
						hpMult = 49, -- about 25 s at level 11 (the Interceptor is squishy)
						adds = { { "SneakBot", 3 }, { "ShieldBearer", 1 } },
						range = { 40, 120 },
						text = "Stop Lionel Gambit and save the tournament",
						villainText = "Topple Lionel Gambit and keep his golden king",
					},
					villain = "same",
					at = "ZoneZwzzzChess",
					lines = {
						{
							who = "gambit",
							hero = "I've seen every move you'll make, hero. You lost before you began!",
							villain = "My king, my title, my secrets! Nobody takes from the Grandmaster, thief!",
						},
					},
				},
			},
		},
	},

	-- Dev panel: one goal of every kind, built as a throwaway step (nothing saved) so each kind can be tried
	devKinds = {
		{ kind = "talk", text = "Kind test: talk" },
		{ kind = "fight", squads = { { "BurglarBot", 2 } }, range = { 40, 120 }, text = "Kind test: fight" },
		{ kind = "incident", count = 1, text = "Kind test: incident" },
		{ kind = "chase", enemy = "SneakBot", hops = 4, speed = 20, text = "Kind test: chase" },
		{ kind = "deliver", range = { 100, 200 }, text = "Kind test: deliver" },
		{ kind = "fetch", count = 2, range = { 80, 200 }, text = "Kind test: fetch" },
		{ kind = "hold", seconds = 6, radius = 10, text = "Kind test: hold" },
		{ kind = "escort", goal = 150, speed = 9, near = 40, text = "Kind test: escort" },
		{ kind = "carry", range = { 80, 160 }, text = "Kind test: carry" },
		{ kind = "race", checkpoints = 3, gap = 60, time = 40, text = "Kind test: race" },
		{ kind = "reach", high = 40, range = { 60, 200 }, text = "Kind test: reach" },
		{ kind = "find", range = { 100, 250 }, witness = true, text = "Kind test: find" },
		{ kind = "photo", count = 2, range = { 80, 200 }, text = "Kind test: photo" },
		{ kind = "beacon", seconds = 4, text = "Kind test: beacon" },
		{
			kind = "pocket",
			layout = "arena",
			minutes = 6,
			text = "Kind test: pocket",
			steps = {
				{ kind = "defeat", squads = { { "SparkDrone", 3 } }, text = "Kind test: beat the drones" },
			},
		},
		{ kind = "finale", enemy = "Captain", hpMult = 2, range = { 60, 150 }, text = "Kind test: finale" },
	},
}
