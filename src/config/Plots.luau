-- Plots: Update 2's weekly villain plot (Everything Left 487; Shared.PlotRules, PlotService, Ui.PlotHud). Pure data.
-- * Every Monday 00:00 UTC (the world seed's and the episodes' weeks) a villain's scheme takes the city: the week's
--   plot is a seeded pick from `plots` (no plot twice in a row), the same on every server.
-- * It shapes the week: its incident templates spawn `incidentBoost` times as often (IncidentPlan.pick's boost)
--   and its events weigh more in the random events' pick (multiplied with the episode's theme weights).
-- * One city-wide bar, two sides: the Vigil works to foil the scheme and the Syndicate to cash in on it, each
--   with its own goal and lines. Heroes' points fill the Vigil's end, villains' the Syndicate's. Points come from
--   what you already do: any incident or contract on your side, plus more for the plot's own incidents, events
--   and robots (`points`). The tally is shared by every server (MemoryStore, PlotService; a server that can't
--   reach it counts its own and says so).
-- * Each side climbs `stages` (the bar shows the stage it is on): a game with few players still reaches the first,
--   a busy one goes further. Rewards: `effort` once you put in `effortPts` points on a side this week, and each
--   stage your side reaches while you have put in that much. CLAIM in the Journal (REP tab); anything not claimed
--   is paid when the next week starts. Credits, Renown and Pass XP only; nothing touches a stat.
-- * News: the plot's headline when the week starts, each stage a side reaches, and the bar now and then on the big
--   screens (NewsPlan kinds plotStart, plotVigil, plotSyndicate, plotNow).
-- DRAFT TEXT: the plots' villains, names and lines are Claude's, for nate and the lore thread to rewrite.
return {
	on = true,
	salt = 487, -- the pick's seed salt
	incidentBoost = 2.5,
	eventBoost = 2,
	effortPts = 120,
	stages = { 2500, 10000, 30000, 80000, 200000 },
	points = {
		incident = 10, -- any incident on your side
		plotIncident = 30, -- one of the plot's own incidents (on top of the 10)
		contract = 8,
		event = 15, -- any random event that paid you
		plotEvent = 40, -- one of the plot's events (on top)
		plotRobot = 1, -- each of the plot's robots defeated
		boss = 25, -- took part in a world boss fight
	},
	rewards = {
		effort = { credits = 1500, renown = 800, xp = 500 },
		stage = { credits = 1000, renown = 600, xp = 300 }, -- each stage your side reaches
	},
	store = { map = "CapelinePlot1", ttl = 8 * 86400, flushEvery = 30 },
	newsEvery = 900, -- s between the bar's news line on the big screens
	hud = { show = 8 }, -- s the tracker's plot row stays after your points or a new stage
	text = {
		title = "THIS WEEK'S PLOT",
		mastermind = "Mastermind: %s",
		vigil = "VIGIL",
		syndicate = "SYNDICATE",
		stage = "STAGE %d",
		maxed = "ALL STAGES",
		mine = "Your points this week: %d",
		effort = "Put in %d points to earn the week's reward",
		claim = "CLAIM",
		claimed = "CLAIMED",
		nothing = "Nothing to claim yet",
		ends = "New plot in %s",
		localOnly = "Counting this server only right now",
		row = "PLOT: %s",
		rowSub = "VIGIL %s   SYNDICATE %s",
		paid = "Weekly plot reward: +%s Credits  +%s Renown",
		lastWeek = "Last week's plot reward: +%s Credits  +%s Renown",
		stageUp = "%s reach stage %d of %s.",
	},
	plots = {
		{
			id = "GridGrab",
			num = 1,
			name = "The Grid Grab",
			villain = "Voltface",
			headline = "VOLTFACE'S ROBOTS ARE DRAINING THE CITY'S POWER",
			incidents = { "SignalJam", "CommSabotage", "SniperNest", "DroneSwarm" },
			events = { "Blackout", "PowerPlantOverload" },
			robots = { "SneakBot", "SparkDrone" },
			vigil = {
				goal = "Keep the lights on",
				line = "Voltface wants Brightharbor in the dark. Every jammer you smash keeps a street lit.",
			},
			syndicate = {
				goal = "Sell the stolen power",
				line = "Voltface is stealing the city's juice. We steal it from him and sell it back.",
			},
		},
		{
			id = "VaultWeek",
			num = 2,
			name = "Vault Week",
			villain = "Madame Ledger",
			headline = "MADAME LEDGER'S BOTS ARE CRACKING EVERY VAULT IN TOWN",
			incidents = { "RobotHeist", "MedicConvoy", "VaultBreach", "DepotRaid", "CargoSnatch" },
			events = { "VaultBreach", "UptownVault", "TrainHijack" },
			robots = { "BurglarBot" },
			vigil = {
				goal = "Guard the vaults",
				line = "Ledger keeps a list of every vault in the city. Stop her bots before she ticks them off.",
			},
			syndicate = {
				goal = "Beat Ledger to the loot",
				line = "Ledger does the drilling, we do the carrying. Get there first.",
			},
		},
		{
			id = "RustTide",
			num = 3,
			name = "The Rust Tide",
			villain = "Captain Corrode",
			headline = "CAPTAIN CORRODE'S FLEET RUSTS THE HARBOUR",
			incidents = { "WaterMain", "CraneLoad", "GrapplerTow", "GetawayTow", "TramGrab" },
			events = { "TidalSurge", "HarbourFog" },
			robots = { "BruteBot", "Turret" },
			vigil = {
				goal = "Hold the waterfront",
				line = "Corrode wants the docks under water and the city with them. Keep the harbour standing.",
			},
			syndicate = {
				goal = "Run the docks",
				line = "Flooded docks mean no cops and no Vigil. Corrode clears the way, we move the cargo.",
			},
		},
		{
			id = "SkySiege",
			num = 4,
			name = "Sky Siege",
			villain = "Air Marshal Kestrel",
			headline = "AIR MARSHAL KESTREL'S DRONES BLOT OUT THE SKY",
			incidents = { "SkyAmbush", "BomberBarrage", "RooftopChase", "CourierChase", "ShardCrate" },
			events = { "AirshipDrop", "MeteorShower" },
			robots = { "SparkDrone" },
			vigil = {
				goal = "Clear the skies",
				line = "Kestrel rules the rooftops this week. Take the sky back one drone at a time.",
			},
			syndicate = {
				goal = "Grab what falls",
				line = "Every drone Kestrel loses drops its cargo. Be underneath it.",
			},
		},
		{
			id = "MirrorWeek",
			num = 5,
			name = "Mirror Week",
			villain = "The Mirror Maker",
			headline = "THE MIRROR MAKER FLOODS THE STREETS WITH FAKES",
			incidents = { "MimicCrowd", "SuspiciousHero", "Copycat", "BountyHunters" },
			events = { "ParadeGoneWrong", "StadiumLockdown" },
			robots = { "SneakBot" },
			vigil = {
				goal = "Unmask the fakes",
				line = "Half the faces in the crowd are metal this week. Crack them before they fool the city.",
			},
			syndicate = {
				goal = "Use the confusion",
				line = "Nobody trusts a hero this week. Perfect. Pull the jobs and let the fakes take the blame.",
			},
		},
		{
			id = "IronCurfew",
			num = 6,
			name = "The Iron Curfew",
			villain = "Warden Rex",
			headline = "WARDEN REX DECLARES A ROBOT CURFEW",
			incidents = { "CaptainWarband", "ShieldWall", "ScaffoldCollapse", "TurfWar" },
			events = { "BridgeSiege", "StadiumLockdown", "RobotRampage" },
			robots = { "NullSentinel", "BruteBot" },
			vigil = {
				goal = "Break the curfew",
				line = "Rex's robots say everyone stays inside. Show the city the streets are still ours.",
			},
			syndicate = {
				goal = "Own the empty streets",
				line = "Empty streets, no witnesses. Rex's curfew is the best thing that ever happened to us.",
			},
		},
	},
}
