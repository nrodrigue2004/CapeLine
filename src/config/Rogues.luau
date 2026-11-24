-- Rogues (spec: Collections and records > Rogues File, in the Journal: "Every enemy and villain with an
-- outline for unbeaten ones; a gold page for beating a boss at high difficulty"). Pure data; Shared.RoguesFile
-- holds the rules, RoguesService fills the pages and Ui.RoguesPage draws them as the Journal's ROGUES tab.
-- * Every page has a fixed bit in the account's 128-bit profile.rogues (ProfileSchema.SMALL_WORDS words), so
--   NEVER move or reuse a bit: add new rows in the free bits of their group's range. The world bosses keep
--   their Config.Boss `rogues` bits (1 to 3, set by BossService since M6; a test checks they match).
--   Ranges: 0 unused; 1-7 world bosses; 9-15 their gold pages; 16-47 robots; 48-63 famous fakes and the
--   evil twin; 64-119 side quest finale villains; 120-127 the collection milestones already paid.
-- * Names come from the game's own data: a robot's Config.Enemies name, a fake's name and fake.title, a
--   villain's finale name card (its dress or the chain's villain card), a boss's Config.Boss name and its
--   Config.Cinema.nameCard title. `blurb` is the page's one fixed line and `where` the outline's hint (a
--   robot that swaps into street fights adds "from level N" from Config.Enemies.variety). DRAFT TEXT: the
--   blurbs and hints are Claude's, for nate's OK (Tasks).
-- * Pages fill server side from the defeat hooks: a robot or fake from EnemyService.Killed (the hero who
--   beat it; a dressed finale robot fills its villain's page instead), a villain when its side quest finale
--   is won (every member of the group), a boss from BossService.Rewarded (beaten, any tier). A gold page:
--   a beaten boss whose fight was at `gold.level` or higher, as a Contributor or the MVP.
-- * Milestones: at `n` pages (or all of them) the account gets one existing earnable creator piece (a
--   "drop" piece, so it is also found in Epic and Legendary drops). Looks only; nothing is sold.
-- * Portraits (art pass 2026-11-18): `portraits` holds each page's uploaded image id (a case-file card drawn from
--   the game's own look: art/blender/rogues.py then art/rogues/portraits.py, art/export/rogues/Rogue_<Id>.png
--   and Rogue_<Boss>_Gold.png). 0 until nate uploads it; until then the page draws the Kit shapes in the robot's
--   own colours. An unbeaten page always keeps the black silhouette. PLACEHOLDER ART until nate approves the
--   cards (Tasks "Placeholder art").
return {
	-- a page's beaten count stops here (the page shows "999+" past 999)
	countMax = 65535,
	-- the rogues_page analytics event (Shared.AnalyticsSchema): once per page per account, the moment it is
	-- first filled (the page kind and gold 0/1; value: pages filled). Interim pick 2026-11-18, nate to OK;
	-- false: no event, as before
	analytics = true,
	groups = {
		{ id = "robots", name = "ROBOTS" },
		{ id = "fakes", name = "FAMOUS FAKES" },
		{ id = "villains", name = "VILLAINS" },
		{ id = "bosses", name = "WORLD BOSSES" },
	},
	-- Config.Enemies kinds, one page each (in Config.Enemies.order)
	robots = {
		{
			kind = "SparkDrone",
			bit = 16,
			where = "Patrols the whole city",
			blurb = "A jet-boot trooper that rains three-shot bursts from above. Close in fast!",
		},
		{
			kind = "BurglarBot",
			bit = 17,
			where = "Street crimes all over the city",
			blurb = "Grabs the loot and runs for it. Corner it and it fires back.",
		},
		{
			kind = "SneakBot",
			bit = 18,
			where = "Alleys and rooftops",
			blurb = "Cloaks, creeps up and strikes from behind. Watch for the shimmer.",
		},
		{
			kind = "BruteBot",
			bit = 19,
			where = "Street fights",
			blurb = "Slow, huge and loud. Step out of the red ring before it slams.",
		},
		{
			kind = "Turret",
			bit = 20,
			where = "Robot camps and guard posts",
			blurb = "Bolted down with an arm cannon. No knock, pull or float will budge it.",
		},
		{
			kind = "NullSentinel",
			bit = 21,
			where = "Robot camps and missions",
			blurb = "Guards the front with a big shield. Hit it from the side!",
		},
		{
			kind = "Diver",
			bit = 22,
			where = "Under the sea",
			blurb = "A frogman android with a jet pack and a glass helmet.",
		},
		{
			kind = "Anchor",
			bit = 23,
			where = "The seabed",
			blurb = "A heavy diving suit that stomps the seabed. Keep swimming.",
		},
		{
			kind = "TorpedoSentry",
			bit = 24,
			where = "The seabed",
			blurb = "Fires slow torpedoes that turn after you. Make them miss.",
		},
		{
			kind = "ShieldBearer",
			bit = 25,
			where = "Street fights",
			blurb = "A riot shield wall that covers the robots behind it. Go round!",
		},
		{
			kind = "Captain",
			bit = 26,
			where = "Big street fights",
			blurb = "Hangs back and rallies its squad. Take it out and they falter.",
		},
		{
			kind = "Sniper",
			bit = 27,
			where = "Street fights",
			blurb = "A red laser marks its target. Move once it locks!",
		},
		{
			kind = "Bomber",
			bit = 28,
			where = "Street fights",
			blurb = "Lobs grenades right where you stand. See a red ring? Run.",
		},
		{
			kind = "MedicUnit",
			bit = 29,
			where = "Street fights",
			blurb = "Patches up hurt robots with a green beam. Down it first.",
		},
		{
			kind = "Swarmer",
			bit = 30,
			where = "Street fights",
			blurb = "Small, fast and never alone: packs of six that lunge and nip.",
		},
		{
			kind = "Mimic",
			bit = 31,
			where = "Hiding in the crowd",
			blurb = "Strolls like a citizen until a hero gets close. Then it springs!",
		},
		{
			kind = "Interceptor",
			bit = 32,
			where = "The skies",
			blurb = "Hunts heroes in the air. Its net drops you out of the sky.",
		},
		{
			kind = "Grappler",
			bit = 33,
			where = "Street fights",
			blurb = "Hooks a hero, reels them in, then punches. Dodge the hook.",
		},
		{
			kind = "WindupToy",
			bit = 34,
			where = "Wind-Up Lane, in the Suburbs",
			blurb = "Knee-high clockwork that marches up, hops in and nips your ankles.",
		},
		{
			kind = "SaltDog",
			bit = 35,
			where = "The Salt Dogs, on the Coast",
			blurb = "A robot pirate of the Salt Dogs crew. All swagger, all bolts.",
		},
	},
	-- the famous fakes and the evil twin (Config.Enemies kinds with `fake`); a title from fake.title, or `title`
	fakes = {
		{
			kind = "Radiant",
			bit = 48,
			where = "The story",
			blurb = "The city's golden flyer: light bolts, then a dive. Not so golden inside.",
		},
		{
			kind = "Bulwark",
			bit = 49,
			where = "The story",
			blurb = "A giant behind a tower shield. Unbreakable, they said. They were wrong.",
		},
		{
			kind = "Skylance",
			bit = 50,
			where = "The story",
			blurb = "Sights a hero, throws a spear, dashes aside. Fast, but fake.",
		},
		{
			kind = "EvilTwin",
			bit = 51,
			-- the Your double event card's title (Config.Cinema.nameCard.events.YourDouble)
			title = "A FAKE WEARING YOUR FACE",
			where = "The story, and a rare city event",
			blurb = "Wears your look and fights with your powers. How rude!",
		},
	},
	-- each side quest chain's finale villain (the last step's foe; phase 2 = its encore), by Config.SideQuests id
	villains = {
		{
			id = "HeadmasterHalo",
			bit = 64,
			chain = "HeroAcademy",
			phase = 1,
			blurb = "Runs a free hero school with a very secret basement. Class dismissed!",
		},
		{
			id = "Redline",
			bit = 65,
			chain = "GalaHeist",
			phase = 1,
			blurb = "The masked crew's getaway racer. Nobody passes him on the last lap. Almost.",
		},
		{
			id = "MasqueARade",
			bit = 66,
			chain = "GalaHeist",
			phase = 2,
			blurb = "Plans the city's biggest heists and never misses a curtain call.",
		},
		{
			id = "Toymaker",
			bit = 67,
			chain = "WindUpLane",
			phase = 1,
			blurb = "An old inventor with a clockwork army and one very big toy.",
		},
		{
			id = "Bramblebeast",
			bit = 68,
			chain = "HarvestKing",
			phase = 1,
			blurb = "The King's crop beast: pumpkin head, bramble crown, terrible manners.",
		},
		{
			id = "HarvestKing",
			bit = 69,
			chain = "HarvestKing",
			phase = 2,
			blurb = "His Spark grows anything, monsters too. He rides a thresher suit.",
		},
		{
			id = "CaptainBrine",
			bit = 70,
			chain = "SaltDogs",
			phase = 1,
			blurb = "Captain of the robot pirates, in a powered diving rig. Yo ho, no!",
		},
		{
			id = "Pitboss",
			bit = 71,
			chain = "ThePit",
			phase = 1,
			blurb = "The quarry fight pit's stone-skinned showman. He wears his own belt.",
		},
		{
			id = "Tidewright",
			bit = 72,
			chain = "SunkenCity",
			phase = 1,
			blurb = "Velmara's last guardian: bronze, coral and a very long memory.",
		},
		{
			id = "Vesper",
			bit = 73,
			chain = "LastPartner",
			phase = 1,
			blurb = "Came back wearing a famous face. Under the starfield: metal.",
		},
		{
			id = "Catchpole",
			bit = 74,
			chain = "FindingLark",
			phase = 1,
			blurb = "Nets Spark kids for the Pound. Tonight the catcher got caught.",
		},
		{
			id = "Scorch",
			bit = 75,
			chain = "HostileTakeover",
			phase = 1,
			blurb = "Boss of the Torch Crew, in a suit of glowing magma. Hot temper.",
		},
		{
			id = "Censor",
			bit = 76,
			chain = "TheScoop",
			phase = 1,
			blurb = "A black tuxedo, a long black cape and a blackout for every story.",
		},
		{
			id = "Holloway",
			bit = 77,
			chain = "AshgroveTest",
			phase = 1,
			blurb = "Ashgrove Labs' director. No Spark of his own, so he tries to take one.",
		},
		{
			id = "Voidhound",
			bit = 78,
			chain = "StarbloodCalling",
			phase = 1,
			blurb = "An ancient hunting machine from the stars, following an old song.",
		},
		{
			id = "Morrow",
			bit = 79,
			chain = "LastOwner",
			phase = 1,
			blurb = "A jealous old illusionist. What you see is never what you get.",
		},
		{
			id = "Clawback",
			bit = 80,
			chain = "SuitRecall",
			phase = 1,
			blurb = "The repo king in a hooked exo frame. Everything you own, he wants back.",
		},
		{
			id = "Gale",
			bit = 81,
			chain = "TakenMaster",
			phase = 1,
			blurb = "The master's angriest old student. Fast hands, no honour.",
		},
		-- the one-side chains (2026-11-22): Night Shift (Vigil only) and The Double Cross (Syndicate only)
		{
			id = "NightDoctor",
			bit = 82,
			chain = "NightShift",
			phase = 1,
			blurb = "St. Brigid's night director. He drains Spark patients while they sleep.",
		},
		{
			id = "MarshalBrass",
			bit = 83,
			chain = "DoubleCross",
			phase = 1,
			blurb = "A bounty marshal who sets up rookie crooks and collects on them.",
		},
		{
			id = "Superfan",
			bit = 84,
			chain = "FanMail",
			phase = 1,
			blurb = "Your fan club's vice president, in a home-made copy of a hero suit.",
		},
		{
			id = "Wrecker",
			bit = 85,
			chain = "GhostFerry",
			phase = 1,
			blurb = "Lights a false beacon on the rocks and loots the ships that crash.",
		},
		{
			id = "Glitterbomb",
			bit = 86,
			chain = "Showstopper",
			phase = 1,
			blurb = "The city's most glamorous villain. Really a Vigil agent in sequins.",
		},
		{
			id = "Bellman",
			bit = 87,
			chain = "CurfewBell",
			phase = 1,
			blurb = "Old Town's beloved clock keeper, who sells the night by the hour.",
		},
		{
			id = "Harbourmaster",
			bit = 88,
			chain = "IronTide",
			phase = 1,
			blurb = "The beloved harbour chief who walls her own dockworkers in to sell their pier.",
		},
		{
			id = "Architect",
			bit = 90,
			chain = "GlassGhost",
			phase = 1,
			blurb = "The architect blamed for a fire she didn't start, haunting her own tower.",
		},
		{
			id = "Primrose",
			bit = 91,
			chain = "PerfectStreet",
			phase = 1,
			blurb = "The residents' president who locks up untidy neighbours to win Best Street.",
		},
		{
			id = "Beachcomber",
			bit = 92,
			chain = "LowTide",
			phase = 1,
			blurb = "The kindly shell seller who drains the bay at night to dig up a gold wreck.",
		},
		{
			id = "Thrapp",
			bit = 93,
			chain = "BlueRibbon",
			phase = 1,
			blurb = "The seed tycoon whose robot crows steal every farm's seed so they must buy his.",
		},
		{
			id = "Conductor",
			bit = 94,
			chain = "LastTrain",
			phase = 1,
			blurb = "The beloved subway announcer, replaced by a tape, now robs the last train.",
		},
		{
			id = "Surveyor",
			bit = 95,
			chain = "Rockfall",
			phase = 1,
			blurb = "The quarry surveyor who sets off rockfalls to scare everyone off its Spark vein.",
		},
		{
			id = "SalvageKing",
			bit = 96,
			chain = "FathomsFinds",
			phase = 1,
			blurb = "An undersea TV star who sinks cargo boats so he can find their treasure on air.",
		},
		{
			id = "Crasher",
			bit = 97,
			chain = "MarketCrash",
			phase = 1,
			blurb = "An Uptown fund boss who sends robots to smash the companies she bets against.",
		},
		{
			id = "Fogmaker",
			bit = 98,
			chain = "GreyHarbour",
			phase = 1,
			blurb = "A tow boss who fogs the harbour so ships run aground and pay his tow fees.",
		},
		{
			id = "Confectioner",
			bit = 99,
			chain = "SweetShopWar",
			phase = 1,
			blurb = "A candy queen who wrecks Old Town's family sweet shops so only hers are left.",
		},
		{
			id = "Static",
			bit = 100,
			chain = "OffAir",
			phase = 1,
			blurb = "A fired shock jock who jams every radio so the city hears only him.",
		},
		{
			id = "KennelKing",
			bit = 101,
			chain = "LostPets",
			phase = 1,
			blurb = "A show champion who swaps the Suburbs' pets for clockwork copies.",
		},
		{
			id = "GullKing",
			bit = 102,
			chain = "GullRaids",
			phase = 1,
			blurb = "A shut-down bird showman whose robot gulls raid the whole coast.",
		},
		{
			id = "Saucerman",
			bit = 103,
			chain = "CropCircles",
			phase = 1,
			blurb = "A TV showman who fakes an alien invasion over the farms for ratings.",
		},
		{
			id = "FossilQueen",
			bit = 104,
			chain = "BigDig",
			phase = 1,
			blurb = "A fossil professor whose dino bots scare off a dig to steal its T-rex.",
		},
		{
			id = "Angler",
			bit = 105,
			chain = "GlowReef",
			phase = 1,
			blurb = "A lamp tycoon whose robot lures strip the shelf's glowing coral.",
		},
		{
			id = "Forger",
			bit = 106,
			chain = "Forgeries",
			phase = 1,
			blurb = "A painter who swaps a gallery's masterpieces for her own copies.",
		},
		{
			id = "Postmaster",
			bit = 107,
			chain = "LostLetters",
			phase = 1,
			blurb = "A postmaster who reads Old Town's mail to find which homes stand empty.",
		},
		{
			id = "Firebug",
			bit = 108,
			chain = "Firebug",
			phase = 1,
			blurb = "A sprinkler salesman whose robots start the fires that sell them.",
		},
		{
			id = "SkyBaron",
			bit = 109,
			chain = "KiteFestival",
			phase = 1,
			blurb = "A drone tycoon who cuts down Radio Hill's kites to claim its sky.",
		},
		-- the free event chain Gale Warning (2026-11-23, EL 873): the riot Captain robot under its own card
		{
			id = "CaptainSquall",
			bit = 89, -- (87 and 88 are Lane B's)
			chain = "GaleWarning",
			phase = 1,
			blurb = "A weather-crew robot officer that bottles the wind and sells calm days.",
		},
	},
	-- the world bosses (Config.Boss.order): `bit` is Config.Boss's `rogues`, `gold` the gold page;
	-- colors = the portrait's suit, trim and eye (PLACEHOLDER ART)
	bosses = {
		{
			boss = "RustjawPrime",
			bit = 1,
			gold = 9,
			colors = { { 150, 90, 50 }, { 90, 90, 100 }, { 255, 140, 40 } },
			where = "World boss: Downtown",
			blurb = "A walking junkyard of wrecked cars. Hit the glowing weak points!",
		},
		{
			boss = "LumenMaw",
			bit = 2,
			gold = 10,
			colors = { { 40, 30, 70 }, { 120, 90, 200 }, { 255, 250, 200 } },
			where = "World boss: the Old Quarry",
			blurb = "A night creature that swallows light. Hit it until it shines.",
		},
		{
			boss = "LeviathanEngine",
			bit = 3,
			gold = 11,
			colors = { { 150, 110, 50 }, { 90, 120, 110 }, { 120, 255, 230 } },
			where = "World boss: over the Trench",
			blurb = "An ancient sea machine of brass and stone. It surfaces hungry.",
		},
		-- bosses-3 (2026-11-20; DRAFT names until nate OKs them)
		{
			boss = "StormColossus",
			bit = 4,
			gold = 12,
			colors = { { 36, 60, 116 }, { 250, 196, 40 }, { 150, 230, 255 } },
			where = "World boss: over the plaza",
			blurb = "A weather machine gone rogue. Ride the lightning rods up!",
		},
		{
			boss = "SwarmQueen",
			bit = 5,
			gold = 13,
			colors = { { 54, 58, 72 }, { 250, 196, 40 }, { 255, 170, 60 } },
			where = "World boss: the Docks",
			blurb = "A cloud of drones round one hive core. Break its formations!",
		},
		{
			boss = "QuarryTitan",
			bit = 6,
			gold = 14,
			colors = { { 98, 80, 74 }, { 156, 126, 100 }, { 255, 130, 40 } },
			where = "World boss: the Old Quarry",
			blurb = "A grumpy magma golem of quarry boulders. Mind the lava!",
		},
		-- Doctor Drizzle (2026-11-22; DRAFT name until nate OKs it)
		{
			boss = "DoctorDrizzle",
			bit = 7,
			gold = 15,
			colors = { { 150, 162, 186 }, { 236, 70, 70 }, { 110, 200, 255 } },
			where = "World boss: Brightwood Park",
			blurb = "A mad weather scientist in a rain-cloud machine. Jump the flood!",
		},
	},
	-- a gold page: the boss beaten in a fight at this level or higher (BossService's fight level, the Heroic
	-- band's floor), as one of these tiers
	gold = {
		level = 40,
		tiers = { mvp = true, contributor = true },
		hint = "Gold page: beat it at level 40+ as a Contributor or MVP",
	},
	-- collection rewards, each once per account (its bit marks it paid): n pages, or every page (all)
	milestones = {
		{ n = 10, bit = 124, piece = "Antenna Helm" },
		{ n = 25, bit = 125, piece = "Circuit Suit" },
		{ all = true, bit = 126, piece = "Ember Aura" },
	},
	-- each page's portrait image id by group and page id (its Config.Enemies kind, villain id or boss id); gold:
	-- a world boss's gold page card. 0 = not uploaded yet (art/upload/make_package.py packs art/export/rogues,
	-- apply_ids.py fills these)
	portraits = {
		robots = {
			SparkDrone = 136844346224983,
			BurglarBot = 127263384405195,
			SneakBot = 98936948847013,
			BruteBot = 133638271781309,
			Turret = 85868482408333,
			NullSentinel = 115210170274929,
			Diver = 88968143187834,
			Anchor = 132910085159167,
			TorpedoSentry = 116304739714719,
			ShieldBearer = 117768777093150,
			Captain = 140162440955320,
			Sniper = 135248136974609,
			Bomber = 92951276084740,
			MedicUnit = 97967679983122,
			Swarmer = 81861604653380,
			Mimic = 114688578129300,
			Interceptor = 83640600108471,
			Grappler = 77398072314139,
			WindupToy = 133794135401389,
			SaltDog = 107449892423112,
		},
		fakes = {
			Radiant = 84793737799841,
			Bulwark = 100504155876418,
			Skylance = 78320842388881,
			EvilTwin = 93291546605379,
		},
		villains = {
			HeadmasterHalo = 74483462352378,
			Redline = 74273232604402,
			MasqueARade = 95953361335409,
			Toymaker = 90719349938677,
			Bramblebeast = 109769272338227,
			HarvestKing = 88624410522464,
			CaptainBrine = 116772429697616,
			Pitboss = 106143925880339,
			Tidewright = 139921408684980,
			Vesper = 126628328760027,
			Catchpole = 118829122543408,
			Scorch = 103217132208951,
			Censor = 139801715137426,
			Holloway = 105762851923451,
			Voidhound = 74299464957173,
			Morrow = 119749442871944,
			Clawback = 90905397262894,
			Gale = 90879586682179,
			NightDoctor = 113715783025868,
			MarshalBrass = 140618523054657,
			Superfan = 139323260269407,
			Wrecker = 75331626939383,
			Glitterbomb = 105170013068864,
			Bellman = 75705181657053,
			Harbourmaster = 102285016640168,
			Architect = 76661014823280,
			Primrose = 135050121346048,
			Beachcomber = 122993693203629,
			Thrapp = 88006084857211,
			Conductor = 99293811889801,
			Surveyor = 121596640507222,
			SalvageKing = 87555109229550,
			Crasher = 89669180580680,
			Fogmaker = 134942532920851,
			Confectioner = 90048837451394,
			Static = 114909792471408,
			KennelKing = 71151262612714,
			GullKing = 135034267308477,
			Saucerman = 95017375670779,
			FossilQueen = 102171341983901,
			Angler = 71574965218193,
			Forger = 72220782010833,
			Postmaster = 111044989436368,
			Firebug = 78117631692410,
			SkyBaron = 137937724030915,
			CaptainSquall = 84141740322394,
		},
		bosses = {
			RustjawPrime = 111466227995542,
			LumenMaw = 71627981738721,
			LeviathanEngine = 131709143418717,
			StormColossus = 132968893117258, -- bosses-3 (2026-11-20, DRAFT looks)
			SwarmQueen = 86709755006155,
			QuarryTitan = 70560735313072,
			DoctorDrizzle = 118701027751989, -- Everything Left 250 (2026-11-22, DRAFT look)
		},
		gold = {
			RustjawPrime = 133221914344474,
			LumenMaw = 136009565718609,
			LeviathanEngine = 132119263546967,
			StormColossus = 85879266068007,
			SwarmQueen = 104157954337276,
			QuarryTitan = 133382348338219,
			DoctorDrizzle = 110548404005589,
		},
	},
	firstBit = { robots = 16, fakes = 48, villains = 64, bosses = 1, gold = 9, milestones = 120 },
	lastBit = { robots = 47, fakes = 63, villains = 119, bosses = 7, gold = 15, milestones = 127 },
}
