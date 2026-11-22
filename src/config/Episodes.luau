-- Episodes: the weekly episode (spec: Hero MMO features > Weekly episodes; H8). Pure data: a new episode is a
-- config change and a playtest, not new code. Free for everyone, standalone (never the main story).
-- Every Monday 00:00 UTC (the world seed's week) the next episode goes live: season s, week w of the Hero Pass
-- season (Config.Pass.startWeek, 8 weeks) plays seasons[s][w]; a season with no episodes written yet replays
-- the last written season's list.
-- Each episode:
--   panels: the 3 panel comic intro from the mentors, a line each for heroes (who[1], a Config.Mentors index)
--     and for villains (who[2]);
--   events: the week's theme on the random events' mix (Config.Events ids, a weight; others weigh 1);
--   steps: 3 themed contracts and a task force or mission step: key counted by PassService (incident,
--     incident:<template>, contract, rescue, kill, kill:<robot kind>, find, contest, boss, mission, taskForce),
--     n, and the text on the Episode card;
--   each step pays stepRenown and stepXp (Pass XP); all four add doneRenown, doneXp and the week's badge
--   (Config.Badges group "episodes": episode number e within the season list).
-- PLACEHOLDER CONTENT: the panel lines are drafts for the lore thread to rewrite.
return {
	stepRenown = 600,
	stepXp = 750,
	doneRenown = 1500,
	doneXp = 1000,
	seasons = {
		{
			{
				name = "Opening Night",
				theme = "The city throws a street party and the robots crash it",
				panels = {
					{
						who = { 1, 3 },
						hero = "Big crowds tonight. Keep the streets clear.",
						villain = "Big crowds tonight. Big pockets.",
					},
					{
						who = { 2, 4 },
						hero = "Watch the parade route, kid.",
						villain = "Nobody watches the rooftops at a parade.",
					},
					{
						who = { 1, 3 },
						hero = "Make it a night they remember for the right reasons.",
						villain = "Make it a night they remember.",
					},
				},
				events = { ParadeGoneWrong = 4, StadiumLockdown = 2 },
				steps = {
					{ key = "incident", n = 6, text = "Clear 6 incidents" },
					{ key = "rescue", n = 10, text = "Get 10 citizens to safety" },
					{ key = "contest", n = 1, text = "Step on the stage in a costume contest" },
					{ key = "taskForce", n = 1, text = "Clear a task force" },
				},
			},
			{
				name = "Lights Out",
				theme = "Blackouts roll across the districts",
				panels = {
					{
						who = { 1, 3 },
						hero = "The grid keeps dropping. That is no accident.",
						villain = "Somebody is cutting the power. Not us. Yet.",
					},
					{
						who = { 2, 4 },
						hero = "In the dark you listen. The robots are loud.",
						villain = "Dark streets, open doors. I love a blackout.",
					},
					{
						who = { 1, 3 },
						hero = "Find who is behind it.",
						villain = "Find who is behind it and send them a bill.",
					},
				},
				events = { Blackout = 4, PowerPlantOverload = 3 },
				steps = {
					{ key = "incident:SignalJam", n = 2, text = "Clear 2 Signal Jam incidents" },
					{ key = "kill:SneakBot", n = 15, text = "Defeat 15 Sneak Bots" },
					{ key = "contract", n = 3, text = "Finish 3 contracts" },
					{ key = "mission", n = 1, text = "Clear a mission" },
				},
			},
			{
				name = "High Tide",
				theme = "Strange tides wash robots up on the Docks",
				panels = {
					{
						who = { 1, 3 },
						hero = "The sea is pushing robots ashore.",
						villain = "The tide brought presents.",
					},
					{
						who = { 2, 4 },
						hero = "Mind the water, it bites this week.",
						villain = "Salvage rights: whoever grabs it first.",
					},
					{ who = { 1, 3 }, hero = "Hold the harbour.", villain = "Take the harbour." },
				},
				events = { TidalSurge = 4, HarbourFog = 3 },
				steps = {
					{ key = "kill:Diver", n = 12, text = "Defeat 12 Divers" },
					{ key = "find", n = 3, text = "Find 3 collection items" },
					{ key = "incident", n = 8, text = "Clear 8 incidents" },
					{ key = "taskForce", n = 1, text = "Clear a task force" },
				},
			},
			{
				name = "Sky Freight",
				theme = "Airships drop crates over the city all week",
				panels = {
					{
						who = { 1, 3 },
						hero = "Crates falling out of the sky. Catch what you can.",
						villain = "Free deliveries. Sign for nothing.",
					},
					{
						who = { 2, 4 },
						hero = "Look up before you step out.",
						villain = "I call dibs on the shiny ones.",
					},
					{
						who = { 1, 3 },
						hero = "Keep the drops away from people.",
						villain = "Keep the drops away from the Vigil.",
					},
				},
				events = { AirshipDrop = 4, MeteorShower = 2 },
				steps = {
					{ key = "kill", n = 60, text = "Defeat 60 robots" },
					{ key = "boss", n = 1, text = "Take part in a world boss fight" },
					{ key = "contract", n = 3, text = "Finish 3 contracts" },
					{ key = "mission", n = 1, text = "Clear a mission" },
				},
			},
			{
				name = "Vault Week",
				theme = "Every vault in the city is a target",
				panels = {
					{
						who = { 1, 3 },
						hero = "Every vault in town is lit up on the board.",
						villain = "Every vault in town. Every one.",
					},
					{
						who = { 2, 4 },
						hero = "Guard the doors, not the money.",
						villain = "I only take what glitters.",
					},
					{
						who = { 1, 3 },
						hero = "No one gets hurt over a vault.",
						villain = "Nobody gets hurt. It is bad for business.",
					},
				},
				events = { VaultBreach = 4, TrainHijack = 2 },
				steps = {
					{ key = "incident:VaultBreach", n = 2, text = "Clear 2 Vault Breach incidents" },
					{ key = "incident:RobotHeist", n = 3, text = "Clear 3 Robot Heist incidents" },
					{ key = "contract", n = 4, text = "Finish 4 contracts" },
					{ key = "taskForce", n = 1, text = "Clear a task force" },
				},
			},
			{
				name = "Bridge Out",
				theme = "The bridges are under siege",
				panels = {
					{
						who = { 1, 3 },
						hero = "They are cutting the city in half.",
						villain = "Close the bridges, and the city is ours to split.",
					},
					{
						who = { 2, 4 },
						hero = "Two sides of one river, kid. Keep them joined.",
						villain = "A toll bridge. I like the sound of that.",
					},
					{ who = { 1, 3 }, hero = "Reopen the crossings.", villain = "Own the crossings." },
				},
				events = { BridgeSiege = 4, RobotRampage = 2 },
				steps = {
					{ key = "kill:BruteBot", n = 10, text = "Defeat 10 Brute Bots" },
					{ key = "rescue", n = 12, text = "Get 12 citizens to safety" },
					{ key = "incident", n = 8, text = "Clear 8 incidents" },
					{ key = "mission", n = 1, text = "Clear a mission" },
				},
			},
			{
				name = "Rooftop Season",
				theme = "Chases and ambushes across the skyline",
				panels = {
					{
						who = { 1, 3 },
						hero = "The fight moved up. Follow it.",
						villain = "The rooftops are the fast lane.",
					},
					{
						who = { 2, 4 },
						hero = "Mind the edges.",
						villain = "Never look down. Look at the loot.",
					},
					{ who = { 1, 3 }, hero = "Own the skyline.", villain = "Own the skyline." },
				},
				events = { AirshipDrop = 2, StadiumLockdown = 2 },
				steps = {
					{ key = "incident:RooftopChase", n = 3, text = "Clear 3 Rooftop Chase incidents" },
					{ key = "incident:SkyAmbush", n = 2, text = "Clear 2 Sky Ambush incidents" },
					{ key = "find", n = 3, text = "Find 3 collection items" },
					{ key = "taskForce", n = 1, text = "Clear a task force" },
				},
			},
			{
				name = "Finale Week",
				theme = "Everything at once for the season's last week",
				panels = {
					{
						who = { 1, 3 },
						hero = "Last week of the season. Give it everything.",
						villain = "Last week of the season. Take everything.",
					},
					{
						who = { 2, 4 },
						hero = "Proud of you, kid. Now go.",
						villain = "One last job. Then another.",
					},
					{
						who = { 1, 3 },
						hero = "See you at the top.",
						villain = "See you at the top. I will be there first.",
					},
				},
				events = { RobotRampage = 3, MeteorShower = 2, ParadeGoneWrong = 2 },
				steps = {
					{ key = "kill", n = 100, text = "Defeat 100 robots" },
					{ key = "boss", n = 2, text = "Take part in 2 world boss fights" },
					{ key = "contest", n = 1, text = "Step on the stage in a costume contest" },
					{ key = "taskForce", n = 1, text = "Clear a task force" },
				},
			},
		},
		-- season 2, Riptide (EL 453, Lane B gaps58): the sea season with the Tidecaller set on the pass
		{
			{
				name = "Riptide",
				theme = "The season turns and the sea starts pulling robots out of the deep",
				panels = {
					{
						who = { 1, 3 },
						hero = "The water is moving wrong. Something is down there.",
						villain = "The tide is turning. So is my luck.",
					},
					{
						who = { 2, 4 },
						hero = "Watch your footing on the piers, kid.",
						villain = "Every wave brings in something worth taking.",
					},
					{
						who = { 1, 3 },
						hero = "Keep the harbour safe this week.",
						villain = "Keep the harbour. Make it ours.",
					},
				},
				events = { TidalSurge = 4, HarbourFog = 2 },
				steps = {
					{ key = "incident", n = 6, text = "Clear 6 incidents" },
					{ key = "kill:Diver", n = 10, text = "Defeat 10 Divers" },
					{ key = "rescue", n = 8, text = "Get 8 citizens to safety" },
					{ key = "taskForce", n = 1, text = "Clear a task force" },
				},
			},
			{
				name = "Fog Bank",
				theme = "A thick fog rolls in off the bay and the sneaky robots love it",
				panels = {
					{
						who = { 1, 3 },
						hero = "You cannot see ten feet in this fog. Listen instead.",
						villain = "Fog is the best cover money cannot buy.",
					},
					{
						who = { 2, 4 },
						hero = "The quiet ones are the dangerous ones.",
						villain = "Quiet hands, full pockets.",
					},
					{
						who = { 1, 3 },
						hero = "Find them before they find the city.",
						villain = "Find them first. Then sell what they carry.",
					},
				},
				events = { HarbourFog = 4, Blackout = 2 },
				steps = {
					{ key = "kill:SneakBot", n = 12, text = "Defeat 12 Sneak Bots" },
					{ key = "find", n = 3, text = "Find 3 collection items" },
					{ key = "contract", n = 3, text = "Finish 3 contracts" },
					{ key = "mission", n = 1, text = "Clear a mission" },
				},
			},
			{
				name = "Cargo Run",
				theme = "Ships and trains crowd the city with cargo, and the robots want it",
				panels = {
					{
						who = { 1, 3 },
						hero = "Every crate in this city is moving this week.",
						villain = "Every crate in this city is moving. Some of them toward me.",
					},
					{
						who = { 2, 4 },
						hero = "Guard the shipments and the people around them.",
						villain = "Nobody counts the crates twice.",
					},
					{
						who = { 1, 3 },
						hero = "Stay sharp on the rails and the docks.",
						villain = "Rails, docks, trucks. Pick one and get rich.",
					},
				},
				events = { SparkShipment = 4, TrainHijack = 2 },
				steps = {
					{ key = "contract", n = 4, text = "Finish 4 contracts" },
					{ key = "kill:BruteBot", n = 10, text = "Defeat 10 Brute Bots" },
					{ key = "incident", n = 6, text = "Clear 6 incidents" },
					{ key = "taskForce", n = 1, text = "Clear a task force" },
				},
			},
			{
				name = "Lighthouse Watch",
				theme = "Snipers take the high ground round the coast and the lighthouse goes dark",
				panels = {
					{
						who = { 1, 3 },
						hero = "Someone put out the lighthouse. Ships are running blind.",
						villain = "The lighthouse is dark. Ships pay well for a light.",
					},
					{
						who = { 2, 4 },
						hero = "Snipers on the cliffs. Keep low, keep moving.",
						villain = "A good sniper is a good investment.",
					},
					{
						who = { 1, 3 },
						hero = "Light it back up.",
						villain = "Light it back up. For a fee.",
					},
				},
				events = { AirshipDrop = 3, HarbourFog = 3 },
				steps = {
					{ key = "kill:Sniper", n = 8, text = "Defeat 8 Snipers" },
					{ key = "rescue", n = 10, text = "Get 10 citizens to safety" },
					{ key = "find", n = 3, text = "Find 3 collection items" },
					{ key = "mission", n = 1, text = "Clear a mission" },
				},
			},
			{
				name = "Salt and Steel",
				theme = "Heavy sea robots march out of the surf",
				panels = {
					{
						who = { 1, 3 },
						hero = "Anchors and torpedo sentries, walking up the beach.",
						villain = "The deep is sending its heavy hitters.",
					},
					{
						who = { 2, 4 },
						hero = "Big robots fall hard. Make them fall.",
						villain = "Big robots. Big scrap. Big payday.",
					},
					{
						who = { 1, 3 },
						hero = "And if the big one shows, we stand together.",
						villain = "And if the big one shows, I want the best seat.",
					},
				},
				events = { TidalSurge = 3, RobotRampage = 3 },
				steps = {
					{ key = "kill:Anchor", n = 6, text = "Defeat 6 Anchors" },
					{ key = "kill:TorpedoSentry", n = 6, text = "Defeat 6 Torpedo Sentries" },
					{ key = "boss", n = 1, text = "Take part in a world boss fight" },
					{ key = "taskForce", n = 1, text = "Clear a task force" },
				},
			},
			{
				name = "Pier Pressure",
				theme = "The city throws a seaside fair on the piers and the robots crash it",
				panels = {
					{
						who = { 1, 3 },
						hero = "Fair week on the piers. Big crowds, big target.",
						villain = "Fair week. Prizes, crowds and nobody watching.",
					},
					{
						who = { 2, 4 },
						hero = "Show them what a hero looks like up close.",
						villain = "Win the costume contest. Then win everything else.",
					},
					{
						who = { 1, 3 },
						hero = "Make it a fair they will talk about.",
						villain = "Make it a fair they will never forget.",
					},
				},
				events = { ParadeGoneWrong = 3, DataTruck = 3 },
				steps = {
					{ key = "contest", n = 1, text = "Step on the stage in a costume contest" },
					{ key = "incident", n = 8, text = "Clear 8 incidents" },
					{ key = "rescue", n = 10, text = "Get 10 citizens to safety" },
					{ key = "mission", n = 1, text = "Clear a mission" },
				},
			},
			{
				name = "Undertow",
				theme = "Copies and fakes pull the city under, and nobody knows who to trust",
				panels = {
					{
						who = { 1, 3 },
						hero = "Someone is wearing our faces again.",
						villain = "Someone is wearing our faces. Rude.",
					},
					{
						who = { 2, 4 },
						hero = "Trust what they do, not what they look like.",
						villain = "Trust nobody. It has always worked for me.",
					},
					{
						who = { 1, 3 },
						hero = "Pull the fakes out into the light.",
						villain = "Pull the fakes out. Then send them the bill.",
					},
				},
				events = { YourDouble = 3, VaultBreach = 2, UptownVault = 2 },
				steps = {
					{ key = "kill:Mimic", n = 8, text = "Defeat 8 Mimics" },
					{ key = "contract", n = 3, text = "Finish 3 contracts" },
					{ key = "find", n = 4, text = "Find 4 collection items" },
					{ key = "taskForce", n = 1, text = "Clear a task force" },
				},
			},
			{
				name = "Storm Surge",
				theme = "The season's last week: the biggest storm of the year hits the coast",
				panels = {
					{
						who = { 1, 3 },
						hero = "Last week of the season, and the storm is here.",
						villain = "Last week of the season. Storms are good for business.",
					},
					{
						who = { 2, 4 },
						hero = "Everything you learned. Use it now.",
						villain = "One last big job before the waters settle.",
					},
					{
						who = { 1, 3 },
						hero = "Ride it out together.",
						villain = "Ride it out on top.",
					},
				},
				events = { TidalSurge = 3, MeteorShower = 2, RobotRampage = 2 },
				steps = {
					{ key = "kill", n = 120, text = "Defeat 120 robots" },
					{ key = "boss", n = 2, text = "Take part in 2 world boss fights" },
					{ key = "contest", n = 1, text = "Step on the stage in a costume contest" },
					{ key = "taskForce", n = 1, text = "Clear a task force" },
				},
			},
		},
	},
}
