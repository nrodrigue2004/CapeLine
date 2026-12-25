-- Control: map control (spec Phase 2: "map control (3 to 5 points per region, weekly reset)" and "forced PvP in those
-- areas"; Everything Left 490, Lane B 2026-11-23; Shared.ControlRules, ControlService, Fx.ControlFx). One big control
-- point in each of five regions (nate 2026-11-23: fewer, larger, clear of quests). A point is a glowing ring on open ground with a light column in its holder's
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
	-- space them out" (rings 34 -> 80), then 17:02Z "i want less pvp zones" / "just larger" / "and not in the way of
	-- other stuffl ike quests": one big ring a region (5, was 17), 150 studs across the ring's radius, each set where
	-- the nearest side quest site, story mission point, safehouse and beacon are furthest away, one in each corner of
	-- the map and one up north (Decisions 2026-11-23; tests/control_test.luau checks the clearances)
	radius = 150, -- studs: the ring (forced PvP inside)
	settle = 110, -- studs a point may move to find open ground
	questClear = 60, -- studs: the least gap between the ring's edge and any side quest site or story mission point
	capture = 30, -- seconds for one hero to take a neutral point (twice that from the other side); a bigger ring
	crowd = 0.35, -- each extra hero of the side adds this much speed, up to `crowdMax`
	crowdMax = 2,
	-- per take, and paid takes a hero an hour; (polish pass 21) paid to the side's heroes `minIn`+ s inside it on this
	-- take who were inside in the last `recent` s (ControlRules.credited; was only those standing in it at the flip)
	pay = { credits = 110, renown = 40, perHour = 4, minIn = 5, recent = 15 },
	store = { map = "CapelineControl1", ttl = 9 * 86400, flushEvery = 45 },
	regions = {
		{ id = "Downtown", name = "DOWNTOWN", points = { { name = "Tower Row", x = -700, z = 560 } } },
		{ id = "OldTown", name = "OLD TOWN", points = { { name = "Lantern Lane", x = 950, z = -900 } } },
		{ id = "Docks", name = "THE DOCKS", points = { { name = "Fish Market", x = 360, z = 1060 } } },
		{ id = "Uptown", name = "UPTOWN", points = { { name = "Skyline Park", x = 80, z = -1880 } } },
		{
			id = "Outskirts",
			name = "THE OUTSKIRTS",
			points = { { name = "Old Orchard", x = -1480, z = -780 } },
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
		taken = "%s took %s for the %s.",
		region = "%s: %s HOLDS IT THIS WEEK",
		vigil = "VIGIL",
		syndicate = "SYNDICATE",
	},
}
