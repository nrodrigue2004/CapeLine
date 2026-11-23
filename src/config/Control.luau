-- Control: map control (spec Phase 2: "map control (3 to 5 points per region, weekly reset)" and "forced PvP in those
-- areas"; Everything Left 490, Lane B 2026-11-23; Shared.ControlRules, ControlService, Fx.ControlFx). Three control
-- points in each of four regions. A point is a glowing ring on open ground with a light column in its holder's
-- colour (Vigil blue, Syndicate red, grey when nobody holds it) and a sign, shown on the radar and the map, so nobody
-- walks in by surprise. Walking in works like the Crater: a 5 s warning with LEAVE, then PvP is on inside for level 10+
-- (below that a hero is never forced and never counts). Heroes of one side alone inside move the point toward their
-- side; both sides inside hold it still (contested). A point taken pays everyone of that side inside it and adds one
-- to the region's weekly tally for that side across every server (a MemoryStore map key a week, like the plot); the
-- side with more takes this week holds the region (shown on the map and the points' signs). Everything resets on
-- Monday (os.time weeks). No punishments: losing a point costs nothing; PvP defeats there are ordinary ones.
-- Pay is capped a hero per hour so friends can't trade a point back and forth for money. Numbers are Claude's:
-- NATE TO TUNE. Positions are aims: the server settles each onto the nearest open street.
return {
	on = true,
	-- nate 2026-11-23 "pvp zones are too small ... theres like 3 right next to each other but then nothing near them.
	-- space them out": rings 34 -> 80 studs, every point at least 450 studs from the next, spread over the hub and a
	-- fifth region in the outskirts so every part of the map has one within reach
	radius = 80, -- studs: the ring (forced PvP inside)
	settle = 110, -- studs a point may move to find open ground
	capture = 24, -- seconds for one hero to take a neutral point (twice that from the other side)
	crowd = 0.35, -- each extra hero of the side adds this much speed, up to `crowdMax`
	crowdMax = 2,
	pay = { credits = 110, renown = 40, perHour = 4 }, -- per take, and paid takes a hero an hour
	store = { map = "CapelineControl1", ttl = 9 * 86400, flushEvery = 45 },
	regions = {
		{
			id = "Downtown",
			name = "DOWNTOWN",
			points = {
				{ name = "West Square", x = -880, z = 60 },
				{ name = "North Square", x = -700, z = -480 },
				{ name = "Tower Row", x = -600, z = 520 },
			},
		},
		{
			id = "OldTown",
			name = "OLD TOWN",
			points = {
				{ name = "Clock Square", x = 560, z = -480 },
				{ name = "Lantern Lane", x = 900, z = -850 },
				{ name = "Old Market", x = 150, z = -920 },
			},
		},
		{
			id = "Docks",
			name = "THE DOCKS",
			points = {
				{ name = "Container Yard", x = 0, z = 600 },
				{ name = "Fish Market", x = 380, z = 1000 },
				{ name = "Pier Gate", x = 760, z = 560 },
			},
		},
		{
			id = "Uptown",
			name = "UPTOWN",
			points = {
				{ name = "Plaza Fountain", x = -475, z = -1475 },
				{ name = "Gallery Steps", x = -980, z = -1120 },
				{ name = "Skyline Park", x = 20, z = -1820 },
			},
		},
		{
			id = "Outskirts",
			name = "THE OUTSKIRTS",
			points = {
				{ name = "East Fields", x = 1450, z = -450 },
				{ name = "Harvest Road", x = 1350, z = 900 },
				{ name = "South Lanes", x = 550, z = 1500 },
				{ name = "West Meadow", x = -1500, z = 650 },
				{ name = "Old Orchard", x = -1550, z = -700 },
			},
		},
	},
	colors = { vigil = { 70, 150, 255 }, syndicate = { 240, 70, 70 }, none = { 200, 200, 210 } },
	text = {
		zone = "CONTROL POINT",
		warn = "CONTROL POINT: PVP IN %d",
		warnLow = "CONTROL POINT: PVP ZONE",
		inside = "CONTROL POINT  PVP ON",
		contested = "CONTESTED",
		taking = "TAKING %d%%",
		held = "HELD BY %s",
		neutral = "UNCLAIMED",
		taken = "%s took %s for the %s!",
		region = "%s: %s HOLDS IT THIS WEEK",
		vigil = "VIGIL",
		syndicate = "SYNDICATE",
	},
}
