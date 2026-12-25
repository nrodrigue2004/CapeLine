-- Jobs (spec Phase 2: "Scout and HQ Operator jobs", the character record's jobs table; Everything Left 492, Lane B
-- 2026-11-23). A job is a side career every hero can pick up next to its class: one at a time, switched freely in the
-- Journal's JOBS tab, each job's progress kept when you switch. A job only ranks up while it is your job. Ranks 1 to
-- 10 open its perks (utility and convenience, never damage, health or defence: nothing sold, and nothing a job gives,
-- changes combat stats) and two titles each (ranks 5 and 10). Numbers are Claude's: NATE TO TUNE.
--  * SCOUT: the one who finds things first. Earns from discovering beacons, opening sunken caches, reading lore pages
--    and marking robots: from rank 3 your Danger ping is a sweep that marks every robot near the spot for you and your
--    squad (a marker over each, through walls, `sweep.seconds`); robots you marked that go down pay you too.
--  * HQ OPERATOR: the one running the base. Earns from collecting the HQ drones' haul and from OPS: at the ops desk
--    (the JOBS tab) you send your HQ's contacts and drones out on real-time ops (they run while you play or are
--    offline) for Credits, Dust and job progress; more slots and shorter ops with rank.
--  * BOUNTY HUNTER (Lane B 2026-11-23, the spec's other Phase 2 job): the one who goes after wanted heroes and villains.
--    Earns from collecting a player bounty, from PvP wins that pay and from taking control points; a hunter sees
--    bounties on the radar, collects more Credits from them, and from rank 6 always knows where the biggest one is.
-- (Phase 3's five jobs are later work: Everything Left 503.)
return {
	on = true,
	order = { "Scout", "Operator", "Hunter" },
	-- job progress needed for each rank (rank 1 at 0)
	ranks = { 0, 120, 300, 560, 900, 1350, 1900, 2600, 3500, 4600 },
	titleBase = 8000, -- a job title's id: titleBase + job index x 10 + 1 (rank 5) or 2 (rank 10); Lore's 7000s below
	jobs = {
		Scout = {
			name = "SCOUT",
			icon = "search",
			color = { 90, 200, 120 },
			line = "Find the city first: beacons, sunken caches, lore pages. Your Danger ping marks robots for your squad.",
			earn = { beacon = 60, cache = 40, lore = 30, mark = 2, markedDown = 4 },
			titles = { "Trailblazer", "Pathfinder" },
			-- rank -> what it opens (the JOBS tab lists them)
			perks = {
				[2] = { radar = 1.25, text = "Radar sees 25% further" },
				[3] = { sweep = true, text = "Danger ping sweeps: marks robots near it for your squad" },
				[5] = { title = 1, text = "Title: Trailblazer" },
				[6] = { sweepBig = true, text = "Bigger, longer sweeps" },
				[7] = { radar = 1.5, text = "Radar sees 50% further" },
				[8] = { cacheMarks = true, text = "Sunken caches near you show on the radar" },
				[10] = { title = 2, text = "Title: Pathfinder" },
			},
		},
		Hunter = {
			name = "BOUNTY HUNTER",
			icon = "target",
			color = { 235, 90, 70 },
			line = "Go after the wanted: collect bounties on flagged players, win PvP fights and take control points.",
			earn = { bounty = 80, win = 12, capture = 20 },
			titles = { "Tracker", "Headhunter" },
			perks = {
				[2] = { bountyMarks = true, text = "Bounties within reach show on your radar" },
				[3] = { bountyPay = 1.1, text = "Bounties pay you 10% more Credits" },
				[5] = { title = 1, text = "Title: Tracker" },
				[6] = {
					trackTop = true,
					text = "The biggest bounty in the server always shows on your radar",
				},
				[7] = { bountyPay = 1.25, text = "Bounties pay you 25% more Credits" },
				[10] = { title = 2, text = "Title: Headhunter" },
			},
		},
		Operator = {
			name = "HQ OPERATOR",
			icon = "hq",
			color = { 90, 150, 240 },
			line = "Run your HQ: send your contacts and drones out on ops for Credits and Dust while you play.",
			earn = { haul = 25, opPerMinute = 1 },
			titles = { "Dispatcher", "Mission Control" },
			perks = {
				[2] = { offers = 4, text = "4 ops on the desk" },
				[3] = { slots = 2, text = "A second ops slot" },
				[5] = { title = 1, text = "Title: Dispatcher" },
				[6] = { faster = 0.8, text = "Ops run 20% faster" },
				[7] = { slots = 3, text = "A third ops slot" },
				[8] = { offers = 5, text = "5 ops on the desk" },
				[10] = { title = 2, text = "Title: Mission Control" },
			},
		},
	},
	-- (Hunter perks) bountyMarks: flagged players with a bounty within the radar's reach show on it; bountyPay: the
	-- Credits a collected bounty pays you, as a share (economy only); trackTop: the server's biggest bounty shows
	-- on the radar's rim from anywhere
	-- the Scout's sweep (its Danger ping): robots within `radius` of the ping are marked for `seconds`; rank 6 `big`
	sweep = { radius = 90, seconds = 10, cooldown = 25, max = 12, big = { radius = 140, seconds = 15 } },
	-- the Operator's ops: the desk shows `offers` (rank perks raise it) drawn from `list` by the hero's own seed and the
	-- `refresh` window; one slot at rank 1 (perks raise it). An op's pay is `credits` and `dust`, its progress
	-- minutes x earn.opPerMinute. A slot's op finishes at its end time (os.time) whether you are online or not.
	ops = {
		offers = 3,
		slots = 1,
		refresh = 4 * 3600,
		list = {
			{
				name = "Rooftop Patrol",
				line = "Your drones sweep the Old Town roofs.",
				minutes = 15,
				credits = 50,
				dust = 0,
			},
			{
				name = "Dockside Watch",
				line = "A contact watches the container yard.",
				minutes = 30,
				credits = 95,
				dust = 2,
			},
			{
				name = "Signal Trace",
				line = "Trace a robot command signal.",
				minutes = 45,
				credits = 140,
				dust = 3,
			},
			{
				name = "Scrap Run",
				line = "Pick over a robot wreck in the Docks.",
				minutes = 60,
				credits = 150,
				dust = 8,
			},
			{
				name = "Night Shift",
				line = "Keep the city watched till morning.",
				minutes = 120,
				credits = 330,
				dust = 6,
			},
			{
				name = "Deep Recovery",
				line = "A drone dives for lost cargo.",
				minutes = 90,
				credits = 210,
				dust = 10,
			},
			{
				name = "Informant Meet",
				line = "Pay a visit to a nervous source.",
				minutes = 20,
				credits = 65,
				dust = 1,
			},
			{ name = "Supply Drop", line = "Restock the safehouses.", minutes = 40, credits = 120, dust = 2 },
			{
				name = "Long Haul",
				line = "Escort a slow convoy across town.",
				minutes = 180,
				credits = 480,
				dust = 12,
			},
		},
	},
	text = {
		tab = "JOBS",
		pick = "TAKE JOB",
		current = "YOUR JOB",
		rank = "RANK %d",
		maxed = "MAX RANK",
		toNext = "%d / %d to rank %d",
		perksTitle = "PERKS",
		opsTitle = "OPS DESK",
		send = "SEND",
		collect = "COLLECT",
		running = "%s left",
		ready = "READY",
		empty = "Slot free: pick an op below",
		locked = "Opens at rank %d",
		newOps = "New ops in %s",
		pickFirst = "Take the HQ Operator job to run ops.",
		swept = "Sweep: %d robots marked",
		earned = "+%d %s",
		rankUp = "%s RANK %d.",
	},
}
