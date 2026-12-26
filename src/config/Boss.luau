-- World boss (spec: Schedulers > World boss; Opening and story > World boss; Boss.State, Boss.Contribution,
-- Boss.Result). Two launch bosses alternate: Rustjaw Prime lands in Downtown, the Lumen Maw rises from the
-- Old Quarry. The third, the Leviathan Engine (underwater at launch, nate 2026-11-16), surfaces over the Trench;
-- heroes fight it from the water, from Frost ice rafts and from the air. (tune)
-- Looks (nate's lore, 2026-11-17, build plan step 8; standalone from the main story, names and fights unchanged):
-- Rustjaw Prime, the Junkyard Titan (a giant a mad scrapper built from wrecked cars); Lumen Maw, the Light Eater
-- (a light-eating night creature); Leviathan Engine, the Deep Machine (an ancient brass-and-stone sea machine).
-- The looks are Config.BossArt's (art/blender/bosses.py); the titles are Config.Cinema.nameCard's.
-- * Schedule: 20 to 30 minutes after the last one ended; a server with a player who has never seen a boss
--   clamps the wait to 6 minutes. A banner and siren at T minus 60 s. Raid prep incidents run in the last
--   5 minutes of the wait and each clear takes 3% off the boss's HP (at most 15%).
-- * HP: 60,000 + 4,000 per hero within 600 studs at the start, at level 20, scaled by the server's median
--   level like any robot: x (1 + 0.1 x (L - 1)) / (1 + 0.1 x 19).
-- * 3 phases (66% and 33%), weak points that take double damage, one hazard per phase, a shared bar.
-- * Contribution: 50% damage share, 30% support (heals, shields, rescues, revives), 20% objectives
--   (the cannons or the generators). Tiers: Participant at 10% of the median, Contributor top 50%, MVP
--   top 3; anyone who took part below that gets the 25% floor.
-- * 8 minutes, then it retreats: no rewards except a 25% Credits consolation for Participants and up.
-- (boss overhaul, 2026-12-25) adds: `wave` on a ring (the ground rolls out after it), `sweep` on lines (lane after lane
-- across a hero), `low` and `up` on lines (leap over them), `cut` (buildings are no cover), `drift` on zones (they hunt),
-- `leap` with `leapR` in the normal rotation (at most that far from its landing spot), `atZones`, grab (with `toss`),
-- shake and vent (climbers), and per part `takes` (the attack that goes with it), `cover`, `fell`, `fallAt`.
-- Attack shapes: ring (around the boss; `up` how high it reaches, 12 by default), cone (in front), circles (at heroes),
-- lines (at heroes), pull, and the counters (2026-11-19): homing (3D shots at airborne heroes), column (a cylinder by its
-- body from lo to hi up), tether (a homing shot that yanks its target in). `react` marks a reactive attack (BossSim).
-- bosses-3 (2026-11-20) adds: gust (a cone of wind that pushes heroes between lo and hi up away by `push` studs),
-- zone (lingering circles at heroes for `dur` s that hurt every `tick` s between lo and hi up: storm clouds in the sky,
-- lava on the floor), `tall` circles (a lightning bolt from the clouds: it reaches any height up to the boss's top),
-- `crater` (the hit digs a crater that wide: CraterService), and per boss `hover` (it floats `high` up and comes down to
-- `low` every `every` s for `lowFor` s, and at each phase), `lifts` (lightning rods round the arena and pads on nearby
-- roofs that ride a hero up to it), `guard` (its formations shield it; break them all and the core is exposed for
-- `reform` s, then they re-form) and `forms` (the swarm's shape in each phase).
-- Doctor Drizzle (2026-11-22) adds: wave (a ring of water that rolls out from the boss: hits each hero once as its
-- crest passes, below `up`; a jump clears it), zone `slow` (a puddle slows whoever it ticks) and per boss `umbrella`
-- (from its phases it shrugs off hits on its `keys` targets, except while its signature move's opening lasts).
return {
	-- the world bosses' level scale (2026-11-23): the robots' was cut for the superhero pass (Config.Enemies.scale);
	-- a world boss is a raid and keeps the old one, (20 + 4 x L) x coeff damage and 10% health a level.
	-- (polish pass 33) its hits are (12 + 6.5 x L) x coeff: a big hit (coeff 2) took 14-16% of a typical hero's health
	-- at levels 15, 30 and 40 (6 to 7 to down one: no weight); now 20-22% (about 5, enraged about 4), on pass 23's
	-- health curve at every level (tests/polish_pass33_test.luau #0b prints the table). 25-27% (15 + 8 x L) kept a lone
	-- hero Downed 28-38% of a solo fight in pass 20's sim and pushed it past its 150 s. NATE TO TUNE
	-- (boss overhaul 2026-12-25, nate: "Game is slightly too easy") 12 + 6.5 x L -> 13 + 6.8 x L: a big hit 21-23%
	scale = { hpPerLevel = 0.1, dmgBase = 13, dmgPerLevel = 6.8 },
	-- (polish pass 33) the phone rule for every boss move (Config.Enemies.telegraph: 0.45 s to see and press, then out
	-- at a run of 20, a swim of 24 at the Leviathan, Config.Move.air.max 28 for a counter only an airborne hero draws):
	-- `stand` is where a melee hero stands, flat studs from its middle (Rustjaw's legs stand at 14). Every warning is
	-- at least that long (tests/polish_pass33_test.luau #0a prints the table). NATE TO TUNE
	telegraph = { stand = 20 },
	-- (polish pass 33) the Lumen Maw's and the Leviathan's pull drags a hero inside it toward the boss at `drag` studs a
	-- second through its warning (WorldFx; 14 was written there, leaving 6 a second to run out of the nova on foot);
	-- the server grants the drag (MoveGuard), so a hero running in with it is never pulled back. NATE TO TUNE
	pull = { drag = 10 },
	-- (polish pass 33) a strike from the boss's body (ring, cone, lines, the pull's nova, a gust) stops at a standing
	-- building between it and a hero whose head is under that roof by `head` studs; rocks, bolts and shells from the
	-- sky (circles, zones), the homing shots, tethers and the swat by its body still reach. Circles and floor zones
	-- (lava, puddles) measure their reach from the ground under the hero (a roof, a quarry terrace), not the boss's feet
	cover = { head = 4 },
	-- bosses-3 (nate 2026-11-20, "more bosses", Mix picked): six world bosses take turns, still one every 20 to 30
	-- minutes (the schedule below is unchanged). The last three are DRAFTS (names and looks) until nate OKs them.
	-- Doctor Drizzle (Everything Left 250, the spec's Update 1 boss; 2026-11-22) joins as the seventh, still one boss
	-- every 20 to 30 minutes.
	order = {
		"RustjawPrime",
		"LumenMaw",
		"LeviathanEngine",
		"StormColossus",
		"SwarmQueen",
		"QuarryTitan",
		"DoctorDrizzle",
	},
	schedule = {
		every = { 1200, 1800 },
		firstClamp = 360, -- spec: a new account's first boss within 6 minutes of them joining
		-- (polish pass 45) the boss that promise brings fights within this many studs of the Downtown plaza (the beacon):
		-- the next in `order` when it does, else the first one after it that does, its turn kept (BossMath.firstNear).
		-- Rustjaw 100, the Storm Colossus 60, Doctor Drizzle 810, the Swarm Queen 1,130; the Old Quarry's two 1,650 and
		-- the Leviathan 3,280 never come first. Chosen only before the 60 s banner. NATE TO TUNE
		firstNear = 1200,
		firstAfterBoot = 600, -- a fresh server's first boss (unless a new player clamps it sooner)
		banner = 60,
		prepWindow = 300,
		landing = 5, -- seconds of the landing or rising before it can be hit
		lifespan = 480,
		-- (polish pass 20) at its time it stays on while heroes near it have it down to `below` of its health, for at
		-- most `max` s more (BossSim.overtime; the bar's timer shows the overtime)
		overtime = { below = 0.1, max = 30 },
		resultTime = 12, -- the result card, then the scheduler waits again
		-- list-combat 2026-11-20 (nate: a recurring player base): "rises in N minutes" alerts to everyone out in
		-- the city (BossService, Toasts "bossSoon"), and a friend fighting the boss asks you to join
		alerts = { 10, 5 },
	},
	-- The weekly boss bounty (list-combat 2026-11-20): one boss a week (BossMath.bounty from the weekly seed)
	-- pays its defeat reward `mult` times over plus `dust` Dust, once per hero a week. Earned only.
	bounty = { mult = 2, dust = 60 },
	-- (polish pass 20) base + perHero x the crowd (pass 19: 60,000 + 4,000 a hero near it at the landing, so a solo
	-- Leviathan took about 5.5 minutes and the 40-100 s band held only from about 5 heroes; the crowd was counted
	-- before anyone got there). The band, pinned by tests/polish_pass20_test.luau #0 over BossSim with the balance
	-- sim's typical builds: solo 90-150 s at its level, 2 to 30 heroes 60-120 s.
	hp = {
		base = 0, -- was 60,000, then 5,000 (2026-12-25: a lone hero dodges more now)
		-- was 4,000; (polish pass 33) 82,000 -> 78,000: its heavier hits keep a lone hero Downed longer (16% of a solo fight
		-- to 27-30% in the band's sim), so a little less health keeps pass 20's solo band. NATE TO TUNE
		perHero = 70000, -- 70,000 kept (boss overhaul 2026-12-25: heavier hits and more to dodge; the bands hold)
		-- (was 78,000 -> 70,000 (2026-12-16): the Awakening at 250 fills less in a fight, so solo ran 151-158 s)
		atLevel = 20,
		range = 600,
		-- its health at a level against level 20's: the typical hero's damage a second there (balance_sim's builds and
		-- gear, BossMath.hpScale; was the robots' old 10% a level, 1 + 0.1 x (L - 1))
		curve = {
			{ 1, 0.112 },
			{ 5, 0.249 },
			{ 10, 0.431 },
			{ 15, 0.697 },
			{ 20, 1 },
			{ 25, 1.499 },
			{ 30, 1.813 },
			{ 35, 2.156 },
			{ 40, 3.506 },
			{ 45, 4.046 },
			{ 50, 4.675 },
		},
		-- its health follows the heroes really fighting it (BossSim.followCrowd): a hero counts while near the fight
		-- and it hit, healed, shielded, rescued or blocked for it within `active` s; weighted by level (`weightMin`
		-- to `weightMax`, BossMath.fighterWeight), at most `cap`; the crowd rises `rise` heroes a second and falls
		-- `fall`; the health moves at its share, never past `growUntil` of it (the last phase adds nothing)
		crowd = {
			active = 30,
			rise = 1,
			fall = 0.2,
			weightMin = 0.15,
			weightMax = 1.5,
			cap = 30,
			growUntil = 0.33,
			-- (polish pass 21) each hero past the first adds this share of an objective's one-hero health
			-- (BossMath.objectiveHp; was none: a crowd broke the cannons, generators, nodes and rods in a moment)
			objectives = 0.3,
		},
	},
	prep = { weakenEach = 0.03, weakenMax = 0.15 },
	phases = { 0.66, 0.33 },
	-- (polish pass 4, 2026-11-23; nate: boss phases "pop") a phase line is a beat: the boss drops what it was winding up
	-- (the floor's telegraphs clear on every device), staggers and roars (BossAnim's stagger is 1.5 to 1.6 s) and
	-- neither walks nor attacks for `time` s; it can still be hit
	phaseBreak = { time = 2.2 },
	-- fix-hud (nate, gaps7: "Why is the boss bar above my screen if im not even near it?"): the big countdown
	-- banner and the shared HP bar show only near the fight (inside max(near, the arena's radius) studs, flat,
	-- leaving at that plus `leave`) or once you are on its contribution list; elsewhere the radar's corner timer
	-- and the world marker only (Shared.BossRange.hudNear)
	hud = { near = 400, leave = 60 },
	-- boss fights pass (2026-11-20; NEEDS NATE to OK, not a spec number): a hero `gap`+ levels below the boss takes at
	-- most `maxHit` of its max health from one boss hit (BossMath.newHeroHit). Measured: a level 6 hero by four level
	-- 35s spent up to 38% of Rustjaw's fight Downed (one hit took 61% of its health); with the cap 13% (a hit at most 30%).
	newHero = { gap = 8, maxHit = 0.3 },
	weakMult = 2,
	-- (boss overhaul, nate 2026-12-25: "it's super easy"; an idle or button-mashing hero must lose) the heroes a boss puts
	-- down count against the whole fight: base + perHero for every hero fighting it; when they are used up it wins and
	-- leaves (the bar says how many are left). Each hero uses up at most `each` in a crowd, heroes newHero.gap levels
	-- under it never count (BossSim.knockout). Rustjaw's march is its own clock. NATE TO TUNE
	stand = { base = 1.8, perHero = 1.2, each = 3 },
	-- standing in it hurts more every time: a hero hit again within `keep` s takes `step` more of the next hit, up to
	-- `most` more (BossSim.batter). Dodging one clears nothing; `keep` s without a hit does. From level high.from to
	-- high.full it eases to high.step and high.most: a strong hero's burst used to win by standing still. NATE TO TUNE
	batter = { step = 0.32, most = 1.1, keep = 9, high = { from = 25, full = 40, step = 0.46, most = 1.7 } },
	-- openings (nate 2026-11-22: "Make sure other enemies and bosses are fun and satisfying to fight"): each boss's
	-- signature heavy move leaves it spent for `time` s after it lands: it stops walking and attacking, a hovering
	-- boss comes down, and every hit deals `mult` times (an OPENING word on every device). Read the telegraph,
	-- dodge, then punish.
	opening = {
		time = 2.4,
		mult = 1.5,
		attacks = {
			Stomp = true, -- Rustjaw Prime and the War-Frame
			Bite = true, -- Lumen Maw
			TailSweep = true, -- the Leviathan Engine's tail slams down and sticks
			StormLash = true, -- the storm boss
			DroneFist = true, -- the Swarm Queen's drone fist punches into the street
			GroundSlam = true, -- the magma titan
			BoulderLeap = true,
			CoreFlare = true, -- Rustjaw Prime's open core gutters after its flare
			ChargeLaser = true, -- the War-Frame overheats
			Cloudburst = true, -- Doctor Drizzle dumps his whole tank: the cloud sags and the umbrella folds
		},
	},
	contribution = {
		damage = 0.5,
		support = 0.3,
		objectives = 0.2,
		participantShare = 0.1, -- of the median score
		contributorTop = 0.5,
		mvp = 3,
		floor = 0.25, -- late joiners and anyone below Participant who still took part
		-- (polish pass 16) a hero away in a mission pocket or the HQ when the boss ends keeps what they earned, but one
		-- who fought it for less than this many seconds before leaving is paid as the floor (it paid them in full)
		awayMin = 45,
		rescueSupport = 400, -- a rescue during the fight counts as this much healing
		reviveSupport = 800, -- a revive (M8; polish pass 20: DeathService sends it, it sent the 35% stood up with)
		-- (polish pass 20) tanks: a boss strike a hero inside its melee reach blocks, shields, shrugs off or dodges
		-- counts this share of what it did not take as support (BossService.absorbed)
		absorbShare = 0.5,
		objectiveBreak = 1000, -- breaking a cannon or generator; damage to them counts too
		sendRate = 1,
	},
	rewards = {
		consolation = 0.25, -- a retreat pays this share of the tier's Credits, nothing else
		styleChance = { mvp = 1, contributor = 0.5, participant = 0.2 },
		shiny = 1 / 20,
	},
	bosses = {
		-- Rustjaw Prime, the giant robot (nate 2026-12-25: "The design and attacks are poop and it's super easy"; his
		-- approved redesign, notes/Duet Overhaul Doc.md 3I; replaces the plaza fight of 2026-11-19):
		-- * it lands at the far end of a named district and marches through the city to Downtown (march; the path is made
		--   from the map by name, Shared.TitanMarch), stepping on cars and smashing the buildings in its way; if it gets
		--   there it wins: the block there is wrecked and the pay is the consolation;
		-- * it can be climbed (Config.Titan.giants, Shared.TitanParts) and its four parts (objectives.list) torn off, each
		--   ending one attack for good (`takes`): the arm cannon the CutterBeam, the shoulder launchers the ScrapRain and
		--   their shells, the chest plate the FurnaceBlast (and it uncovers the core). The arm cannon can be fired back;
		-- * phase 1 march and stomp, phase 2 faster and angrier, phase 3 it falls and crawls on one arm with the core
		--   open (crawl); at 0 health the core stands open for a hero to go in and blow it up (finish).
		-- Numbers in the target and part offsets are the look's own studs (Config.BossArt); BossSim, WorldFx and the climb
		-- all draw it `grow` times as big. NATE TO TUNE
		RustjawPrime = {
			num = 1,
			name = "Rustjaw Prime",
			rogues = 1, -- Rogues File page bit
			arena = "march",
			arenaRadius = 220,
			grow = 1.4,
			height = 154,
			speed = 6, -- walks toward the crowd (only without a path: the tests, the Test Lab's HQ)
			turn = 60, -- degrees per second
			march = {
				from = { "OldTown", "Docks", "Uptown" }, -- the districts it may land at the far side of, by name
				prefer = 2, -- it picks among the first this many (streets full of things to break); the rest only if none works
				to = "Downtown",
				length = { 620, 1150 }, -- studs its path may be (cut or taken further out to fit)
				maxFrom = 1150, -- studs from the Downtown plaza it may land (schedule.firstNear: a new hero's first boss)
				time = 235, -- seconds the whole path takes if nobody stops it
				swing = 0.52, -- the share of its time it really walks (the rest it stands swinging)
				speed = { 4, 11 }, -- studs a second at least and at most
				pace = { 1, 1.3, 0.6 }, -- by phase: angrier and faster, then crawling
				near = 26, -- close enough to a point of its path to go on to the next
				face = 1.4, -- seconds before a swing that it turns to the heroes
				cell = 24, -- the path's grid, studs
				wreck = { hits = 9, r = 26, dmg = 2600, spread = 70, gap = 0.35 }, -- the block it wrecks if it gets there
			},
			-- where its spots are as it stands hunched (Shared.BossPose's hunch bends its look's rest pose)
			stance = {
				targets = {
					body = { 0, 67, -6 },
					head = { 0, 95, -17 },
					core = { 0, 64, -26 },
					kneeL = { -14, 27, -11 },
					kneeR = { 14, 27, -10 },
				},
				parts = {
					launcherL = { -26, 88, -11 },
					launcherR = { 26, 88, -11 },
					armCannon = { 39, 40, -14 },
					chestPlate = { 0, 63, -27 },
				},
			},
			crawl = {
				phase = 3,
				height = 74,
				speed = 4,
				-- the same spots once it is down (Shared.BossPose's crawl): the legs drag behind it
				targets = {
					body = { 0, 25, -14 },
					head = { 0, 46, -37 },
					core = { 0, 14, -31 },
				},
				parts = { launcherL = { -26, 42, -28 }, launcherR = { 26, 42, -28 } },
			},
			finish = { window = 12, inside = 7 }, -- seconds the core stands open, and the diver has inside it
			-- buildings (nate's playtest 2026-11-19, "Boss is stuck between building"): its footprint smashes every
			-- building it walks into (a blast of dmg at `at` up, every `every` s a building, within the collapse
			-- caps; slowed to `slow` while it plows), pinned ones push it round, and after unstick.after seconds
			-- going nowhere it leaps (Leap, telegraphed) to open ground near its crowd
			bodyR = 16,
			smash = { every = 0.5, dmg = 2400, slow = 0.7, reach = 3, at = 14 },
			unstick = { after = 4 },
			chase = { beyond = 120, mult = 2 }, -- a crowd further than 120 studs: it charges at twice its walk
			-- counters (nate's playtest 2026-11-19: every boss threatens every mobility and range; BossSim): close = within
			-- meleeR (flat) and not above its top; airborne = more than `air` up and not close; a hero further than
			-- kiteRange (or above its top) for kiteAfter seconds draws the gap closer; nobody close for enrage.after
			-- seconds: gaps x enrage.gap, hits x enrage.dmg until someone comes in; somebody hanging on it for climbAfter
			-- seconds draws its shake and its vents
			counters = {
				meleeR = 60,
				air = 14,
				kiteRange = 120,
				kiteAfter = 10,
				climbAfter = 4,
				enrage = { after = 25, gap = 0.7, dmg = 1.25 },
			},
			gap = { 3.2, 2.7, 2.4 }, -- seconds between attacks in each phase
			-- body parts that take hits (offsets from the feet, in the boss's facing frame)
			targets = {
				{ id = "body", at = { 0, 70, 0 }, r = 22 },
				{ id = "head", at = { 0, 100, -4 }, r = 12 },
				{ id = "legL", at = { -14, 22, 0 }, r = 10 },
				{ id = "legR", at = { 14, 22, 0 }, r = 10 },
				{ id = "core", at = { 0, 72, -20 }, r = 6, weak = true },
				{ id = "kneeL", at = { -14, 30, -8 }, r = 5, weak = true },
				{ id = "kneeR", at = { 14, 30, -8 }, r = 5, weak = true },
				-- its feet, in reach of a fist on the street
				{ id = "footL", at = { -14, 5, -3 }, r = 8 },
				{ id = "footR", at = { 14, 5, -3 }, r = 8 },
			},
			-- its parts: each has its own health and comes off by hits or by hand (Config.Titan.rip)
			objectives = {
				kind = "part",
				hits = 12, -- HP in hits of Power at the zone level
				list = {
					{
						id = "launcherL",
						name = "LEFT LAUNCHER",
						at = { -26, 92, 0 },
						r = 6,
						takes = "ScrapRain",
						fell = 1.6,
					},
					{
						id = "launcherR",
						name = "RIGHT LAUNCHER",
						at = { 26, 92, 0 },
						r = 6,
						takes = "ScrapRain",
						fell = 1.6,
					},
					{
						id = "armCannon",
						name = "ARM CANNON",
						at = { 34, 42, -4 },
						r = 9,
						hits = 22,
						takes = "CutterBeam",
						fell = 2.6,
						fallAt = 3,
						fire = false,
					},
					{
						id = "chestPlate",
						name = "CHEST PLATE",
						at = { 0, 72, -21 },
						r = 9,
						hits = 26,
						takes = "FurnaceBlast",
						cover = "core",
						fell = 2.6,
						fallAt = 3,
						fire = false,
					},
				},
				fire = { every = 5.5, r = 8, warn = 1.4, coeff = 1.0 }, -- the launchers' shells
			},
			attacks = {
				-- the stomp: out from under the foot, then the street rolls away from it: jump it, leap it or fly over it
				{
					id = "Stomp",
					shape = "ring",
					r = 42,
					warn = 1.75,
					coeff = 2.0,
					struct = true,
					wave = { r = 125, speed = 52, width = 10, up = 8, coeff = 1.2, push = 26 },
					phases = { 1, 2 },
				},
				{
					id = "Swipe",
					shape = "cone",
					r = 74,
					arc = 110,
					warn = 1.4,
					coeff = 1.7,
					phases = { 1, 2 },
				},
				-- its hand closes on the nearest hero: a step to the side slips it; caught, they are thrown across the city
				-- and steer again before they land (toss.free: the share of the flight that is not theirs)
				{
					id = "Grab",
					shape = "grab",
					r = 12,
					reach = 80,
					high = 60,
					track = 0.5,
					maxTrack = 16,
					warn = 1.75,
					coeff = 1.0,
					toss = { dist = 240, up = 95, time = 2.6, free = 0.6 },
					phases = { 1, 2, 3 },
				},
				-- the arm cannon's beam sweeps the street and cuts the buildings on it: hiding does not help, moving does
				{
					id = "CutterBeam",
					shape = "lines",
					width = 16,
					length = 280,
					count = 1,
					low = true,
					up = 16,
					cut = true,
					sweep = { n = 4, step = 13, gap = 0.3, lead = 1 },
					warn = 1.6,
					coeff = 1.9,
					phases = { 1, 2 },
					hazard = true,
				},
				{
					id = "ScrapRain",
					shape = "circles",
					r = 12,
					count = 8,
					warn = 1.8,
					coeff = 1.4,
					phases = { 2, 3 },
					hazard = true,
				},
				-- the furnace behind the chest plate vents all over whoever stands in front of it: get beside or behind it
				{
					id = "FurnaceBlast",
					shape = "cone",
					r = 95,
					arc = 70,
					warn = 1.6,
					coeff = 2.0,
					phases = { 1, 2 },
				},
				-- crawling: the good arm comes down, the open core flares, the headlights burn
				{
					id = "CrawlSlam",
					shape = "ring",
					r = 44,
					warn = 1.8,
					coeff = 2.0,
					struct = true,
					wave = { r = 110, speed = 56, width = 10, up = 8, coeff = 1.2, push = 26 },
					phases = { 3 },
				},
				{
					id = "CoreFlare",
					shape = "ring",
					r = 62,
					up = 46,
					warn = 2.7,
					coeff = 2.1,
					phases = { 3 },
					hazard = true,
				},
				{
					id = "EyeLaser",
					shape = "lines",
					width = 10,
					length = 220,
					count = 3,
					warn = 1.3,
					coeff = 1.8,
					phases = { 3 },
				},
				-- counters (react): homing shots at airborne heroes away from it (they follow 60% of a move, at most 40
				-- studs: keep moving to shake them), a column swat at heroes hovering by its body (knocked down), and
				-- the gap closer on a kiter
				{
					id = "JunkFlak",
					shape = "homing",
					react = "air",
					r = 10,
					count = 3,
					track = 0.6,
					maxTrack = 40,
					warn = 1.6,
					coeff = 1.3,
					cooldown = 6,
					phases = { 1, 2, 3 },
				},
				{
					id = "Swat",
					shape = "column",
					react = "hover",
					r = 58,
					lo = 30,
					hi = 190,
					drop = 30,
					warn = 1.9,
					coeff = 1.8,
					cooldown = 7,
					phases = { 1, 2 },
				},
				{
					id = "Leap", -- lands on the kiter's spot (open ground); also the last-resort unstick
					shape = "ring",
					react = "kite",
					leap = true,
					r = 38,
					up = 40, -- the landing's shockwave reaches low fliers
					warn = 2.4,
					coeff = 1.8,
					struct = true,
					cooldown = 12,
					phases = { 1, 2 },
				},
				-- somebody hanging on it: it shakes itself (hold on, or be flung off) or vents steam where they hang (move)
				{
					id = "Shake",
					shape = "shake",
					react = "climb",
					warn = 1.5,
					dur = 1.7,
					coeff = 0.5,
					cooldown = 11,
					phases = { 1, 2, 3 },
				},
				{
					id = "SteamVent",
					shape = "homing",
					react = "vent",
					r = 13,
					count = 4,
					warn = 1.5,
					coeff = 1.0,
					cooldown = 8,
					phases = { 1, 2, 3 },
				},
			},
		},
		LumenMaw = {
			num = 2,
			name = "Lumen Maw",
			rogues = 2,
			arena = "OldQuarry",
			arenaRadius = 160,
			height = 70,
			hpMult = 0.94, -- (2026-12-25) it moves now: a little less to chew through
			speed = 0, -- stays in its pit and turns
			turn = 60,
			-- counters (nate's playtest 2026-11-19: every boss threatens every mobility and range; BossSim): close = within
			-- meleeR (flat) and not above its top; airborne = more than `air` up and not close; a hero further than
			-- kiteRange (or above its top) for kiteAfter seconds draws the gap closer; nobody close for enrage.after
			-- seconds: gaps x enrage.gap, hits x enrage.dmg until someone comes in
			counters = {
				meleeR = 55,
				air = 14,
				kiteRange = 110,
				kiteAfter = 10,
				enrage = { after = 25, gap = 0.7, dmg = 1.25 },
			},
			gap = { 3.4, 3.0, 2.6 },
			targets = {
				{ id = "head", at = { 0, 40, -30 }, r = 16 },
				{ id = "body", at = { 0, 30, 10 }, r = 26 },
				{ id = "crystalA", at = { -12, 58, 8 }, r = 5, weak = true },
				{ id = "crystalB", at = { 0, 62, 16 }, r = 5, weak = true },
				{ id = "crystalC", at = { 12, 58, 8 }, r = 5, weak = true },
			},
			-- objectives: the stolen lights (generators) around the pit that feed it while they stand; the three
			-- weak points (ids crystalA..C) are the light sacs on its back
			objectives = {
				kind = "generator",
				hits = 30,
				list = { { ring = 0 }, { ring = 120 }, { ring = 240 } }, -- degrees around the arena edge
				heal = 0.004, -- of max HP per second each
			},
			attacks = {
				{
					id = "Bite",
					shape = "cone",
					r = 55,
					arc = 70,
					warn = 1.2,
					coeff = 2.0,
					phases = { 1, 2, 3 },
				},
				{
					id = "ShardSpikes",
					shape = "circles",
					r = 10,
					count = 6,
					warn = 1.5,
					coeff = 1.5,
					phases = { 1, 2, 3 },
				},
				{
					-- (2026-12-25) its throat light sweeps the pit, low: leap it, fly over it or outrun it
					id = "LumenBeam",
					shape = "lines",
					width = 13,
					length = 210,
					count = 1,
					low = true,
					up = 16,
					sweep = { n = 5, step = 11, gap = 0.26, lead = 1 },
					warn = 1.5,
					coeff = 1.8,
					phases = { 2 },
					hazard = true,
				},
				{
					id = "GravityPull",
					shape = "pull",
					r = 120,
					nova = 35,
					warn = 2.0,
					coeff = 2.2,
					phases = { 3 },
					hazard = true,
				},
				-- (boss overhaul, 2026-12-25) it no longer sits and turns: its tail cracks the pit floor (a wave to jump),
				-- from phase 2 it hunts (it pounces across the pit) and its roar brings the quarry's walls down
				{
					id = "TailQuake",
					shape = "ring",
					r = 40,
					warn = 1.8,
					coeff = 1.6,
					wave = { r = 150, speed = 48, width = 10, up = 8, coeff = 1.2, push = 24 },
					phases = { 1, 3 },
				},
				{
					id = "Pounce",
					shape = "ring",
					leap = true,
					leapR = 95,
					r = 34,
					up = 26,
					warn = 2.3,
					coeff = 1.8,
					phases = { 2, 3 },
				},
				{
					id = "Rockslide",
					shape = "circles",
					r = 12,
					count = 7,
					warn = 1.8,
					coeff = 1.4,
					crater = 8,
					phases = { 2, 3 },
				},
				-- counters (react): homing shots at airborne heroes away from it (they follow 60% of a move, at most 40
				-- studs: keep moving to shake them), a column swat at heroes hovering by its body (knocked down), and
				-- the gap closer on a kiter
				{
					id = "LightSeekers",
					shape = "homing",
					react = "air",
					r = 10,
					count = 3,
					track = 0.6,
					maxTrack = 40,
					warn = 1.6,
					coeff = 1.3,
					cooldown = 6,
					phases = { 1, 2, 3 },
				},
				{
					id = "SnapUp",
					shape = "column",
					react = "hover",
					r = 50,
					lo = 20,
					hi = 110,
					drop = 30,
					warn = 1.6, -- (polish pass 33) was 1.2
					coeff = 1.8,
					cooldown = 7,
					phases = { 1, 2, 3 },
				},
				{
					id = "LureBeam", -- a tether at the kiter: a hit yanks them in to `yank` studs from it
					shape = "tether",
					react = "kite",
					r = 10,
					track = 0.6,
					maxTrack = 40,
					yank = 30,
					warn = 1.75, -- (polish pass 33) was 1.6
					coeff = 1.2,
					cooldown = 12,
					phases = { 1, 2, 3 },
				},
			},
		},
		LeviathanEngine = {
			num = 4,
			name = "Leviathan Engine",
			rogues = 3,
			arena = "trench", -- Config.Deep.trench.arena, at the water's surface
			arenaRadius = 240,
			height = 60,
			speed = 0, -- holds over the Trench and turns its head
			turn = 45,
			-- (polish pass 19) a hero more than `below` studs under the surface is out of its fight (BossSim.outOfReach): the
			-- Trench under it is 240 deep and its caches sit on the floor. 60 is past its hull's keel (14 under) and a
			-- dive's reach, so the fight round the hull is unchanged
			below = 60,
			waveDive = 6, -- its tide rolls over a hero this far under the surface: dive, or be up out of the water
			-- counters (nate's playtest 2026-11-19: every boss threatens every mobility and range; BossSim): close = within
			-- meleeR (flat) and not above its top; airborne = more than `air` up and not close; a hero further than
			-- kiteRange (or above its top) for kiteAfter seconds draws the gap closer; nobody close for enrage.after
			-- seconds: gaps x enrage.gap, hits x enrage.dmg until someone comes in
			counters = {
				meleeR = 65,
				air = 14,
				kiteRange = 130,
				kiteAfter = 10,
				enrage = { after = 25, gap = 0.7, dmg = 1.25 },
			},
			gap = { 3.6, 3.0, 2.5 },
			-- the head and neck rise out of the water; the hull and reactor sit just under the surface
			targets = {
				{ id = "head", at = { 0, 46, -34 }, r = 14 },
				{ id = "neck", at = { 0, 26, -18 }, r = 11 },
				{ id = "hull", at = { 0, 6, 14 }, r = 20 },
				{ id = "eyeL", at = { -8, 50, -46 }, r = 4, weak = true },
				{ id = "eyeR", at = { 8, 50, -46 }, r = 4, weak = true },
				{ id = "reactor", at = { 0, 14, 2 }, r = 5, weak = true },
			},
			-- objectives: two vent hatches on its back that fire on the crowd until broken; the reactor is its
			-- tide-turbine heart
			objectives = {
				kind = "cannon",
				hits = 26,
				word = "hatches",
				-- (2026-12-25) both torn open or broken: no more torpedo volleys
				list = {
					{
						id = "hatchL",
						name = "LEFT HATCH",
						at = { -14, 16, 12 },
						takes = "TorpedoVolley",
						fell = 1.4,
					},
					{
						id = "hatchR",
						name = "RIGHT HATCH",
						at = { 14, 16, 12 },
						takes = "TorpedoVolley",
						fell = 1.4,
					},
				},
				fire = { every = 5, r = 10, warn = 1.5, coeff = 1.1 },
			},
			attacks = {
				{
					id = "TailSweep",
					shape = "cone",
					r = 80,
					arc = 200,
					warn = 1.4,
					coeff = 1.7,
					phases = { 1, 2, 3 },
				},
				{
					id = "TorpedoVolley",
					shape = "circles",
					r = 11,
					count = 6,
					warn = 1.8,
					coeff = 1.4,
					phases = { 1, 2, 3 },
				},
				{
					id = "Whirlpool",
					shape = "pull",
					r = 130,
					nova = 35,
					warn = 2.0,
					coeff = 2.0,
					phases = { 2 },
					hazard = true,
				},
				{
					id = "Surge",
					shape = "ring",
					r = 70,
					warn = 2.6, -- (polish pass 33) was 1.6: 50 studs out swimming
					coeff = 2.0,
					phases = { 3 },
					hazard = true,
				},
				-- (boss overhaul, 2026-12-25) the sea is its arena: a tide rolls out (dive under it or get above it), from
				-- phase 2 it goes under and comes up beneath somebody else, and its boiler beam sweeps the water
				{
					id = "TideWave",
					shape = "wave",
					r = 190,
					from = 18,
					speed = 44,
					width = 12,
					up = 9,
					push = 30,
					warn = 1.9,
					coeff = 1.5,
					phases = { 1, 3 },
				},
				{
					id = "Submerge",
					shape = "ring",
					leap = true,
					under = true,
					leapR = 130,
					r = 46,
					up = 30,
					warn = 2.6,
					coeff = 1.9,
					phases = { 2, 3 },
				},
				{
					id = "BoilerBeam",
					shape = "lines",
					width = 14,
					length = 230,
					count = 1,
					low = true,
					up = 18,
					sweep = { n = 5, step = 11, gap = 0.28, lead = 1 },
					warn = 1.6,
					coeff = 1.7,
					phases = { 3 },
				},
				-- counters (react): homing shots at airborne heroes away from it (they follow 60% of a move, at most 40
				-- studs: keep moving to shake them), a column swat at heroes hovering by its body (knocked down), and
				-- the gap closer on a kiter
				{
					id = "SkyTorpedoes",
					shape = "homing",
					react = "air",
					r = 10,
					count = 3,
					track = 0.6,
					maxTrack = 40,
					warn = 1.6,
					coeff = 1.3,
					cooldown = 6,
					phases = { 1, 2, 3 },
				},
				{
					id = "Breach",
					shape = "column",
					react = "hover",
					r = 55,
					lo = 18,
					hi = 100,
					drop = 30,
					warn = 1.75, -- (polish pass 33) was 1.2
					coeff = 1.8,
					cooldown = 7,
					phases = { 1, 2, 3 },
				},
				{
					id = "Harpoon", -- a tether at the kiter: a hit yanks them in to `yank` studs from it
					shape = "tether",
					react = "kite",
					r = 10,
					track = 0.6,
					maxTrack = 40,
					yank = 30,
					warn = 1.6,
					coeff = 1.2,
					cooldown = 12,
					phases = { 1, 2, 3 },
				},
			},
		},
		-- bosses-3 (nate 2026-11-20: "more bosses", Mix picked). NAMES AND LOOKS ARE DRAFTS until nate OKs them (draft =
		-- true; Decisions.md). Each: 3 phases, the 3 counters and the enrage like the others, its own reward (Gear style,
		-- badge title, creator pieces, Rogues page), its arena (WorldMap.bossArena) and its look (art/blender/bosses2.py,
		-- Config.BossArt via BossArt2, ReplicatedStorage.Art.Bosses2).
		-- The Storm Colossus: a Crane Industries weather machine hovering by the Beacon Tower. Lightning with telegraphs
		-- (bolts from the clouds that reach any height), wind gusts that push fliers away, storm clouds that linger in the
		-- sky. Fair to every mobility: lightning rods round the plaza and pads on nearby roofs ride any hero up to it (lifts),
		-- and it comes down to rooftop height every 40 s and at each phase (hover). Its storm vanes shoot bolts until broken.
		StormColossus = {
			num = 5,
			name = "Storm Colossus",
			draft = true,
			rogues = 4,
			arena = "beacon", -- over the Beacon Tower's plaza (WorldMap.bossArena)
			arenaRadius = 200,
			height = 74,
			hpMult = 0.85, -- (2026-12-25) it dives on them now: a lone hero spends more of its fight getting clear
			speed = 0, -- it hovers in place and turns to the crowd
			turn = 40,
			-- it hovers `high` up (its fan's bottom); every `every` s, and at each phase, it comes down to `low` for
			-- lowFor s (its body's bottom 12 up: a ground hero's jump reaches it)
			hover = { high = 110, low = 4, rate = 36, every = 24, lowFor = 16 },
			-- lightning rods on the ground (`rods` round it at ring x arenaRadius) and pads on up to `roofs` roofs near
			-- it: standing on one (r studs) rides a hero up an updraft to its body's middle (+above), once every `every` s
			lifts = { rods = 4, ring = 0.3, r = 10, above = 6, every = 2, roofs = 4 },
			counters = {
				meleeR = 60,
				air = 14,
				kiteRange = 130,
				kiteAfter = 10,
				enrage = { after = 25, gap = 0.7, dmg = 1.25 },
			},
			gap = { 3.4, 3.0, 2.6 },
			-- offsets from its hover base (the bottom of its lift fan)
			targets = {
				{ id = "body", at = { 0, 30, 0 }, r = 22 },
				{ id = "head", at = { 0, 57, 0 }, r = 12 },
				{ id = "armL", at = { -33, 24, -6 }, r = 8 },
				{ id = "armR", at = { 33, 24, -6 }, r = 8 },
				{ id = "core", at = { 0, 30, -22 }, r = 6, weak = true },
				{ id = "dynamo", at = { 0, 71, 0 }, r = 4, weak = true },
			},
			-- objectives: three storm vanes (shoulders and back) that call bolts down on the crowd until broken
			objectives = {
				kind = "cannon",
				hits = 20,
				-- the vanes' lamps (their collars stand 8.4 lower, on the shoulder pads and the back)
				word = "vanes",
				-- (2026-12-25) all three down: no more lightning storms, only its winds
				list = {
					{
						id = "vaneL",
						name = "LEFT VANE",
						at = { -22, 57.6, 8 },
						takes = "Lightning",
						fell = 1.2,
					},
					{
						id = "vaneR",
						name = "RIGHT VANE",
						at = { 22, 57.6, 8 },
						takes = "Lightning",
						fell = 1.2,
					},
					{
						id = "vaneB",
						name = "BACK VANE",
						at = { 0, 51.6, 22 },
						takes = "Lightning",
						fell = 1.2,
					},
				},
				fire = { every = 5.5, r = 9, warn = 1.5, coeff = 1.0, tall = true },
			},
			attacks = {
				{
					id = "Lightning",
					shape = "circles",
					tall = true,
					r = 10,
					count = 5,
					warn = 1.6,
					coeff = 1.3,
					phases = { 1, 2, 3 },
				},
				{
					id = "Gust",
					shape = "gust",
					r = 150,
					arc = 80,
					lo = 14,
					hi = 400,
					push = 60,
					warn = 1.4,
					coeff = 0.5,
					air = true, -- only while somebody is up there to blow away (2026-12-25: a wasted turn on the ground)
					phases = { 1, 2, 3 },
				},
				{
					id = "StormCloud",
					shape = "zone",
					r = 24,
					count = 3,
					lo = 24,
					hi = 400,
					dur = 10,
					tick = 1,
					warn = 1.8,
					coeff = 0.3,
					phases = { 2 },
					hazard = true,
				},
				{
					id = "StormLash",
					shape = "lines",
					width = 12,
					length = 260,
					count = 3,
					warn = 1.5,
					coeff = 1.8,
					phases = { 3 },
					hazard = true,
				},
				-- (boss overhaul, 2026-12-25) twisters that hunt along the streets round the tower, and from phase 2 the whole
				-- machine drops out of the sky onto somebody: get clear, then it is down where everyone reaches it
				{
					id = "Twister",
					shape = "zone",
					r = 15,
					count = 2,
					lo = -4,
					hi = 70,
					dur = 9,
					tick = 0.8,
					drift = 13,
					warn = 1.7,
					coeff = 0.28,
					phases = { 1, 3 },
				},
				{
					id = "StormDive",
					shape = "ring",
					leap = true,
					leapR = 90,
					r = 38,
					up = 34,
					lower = 5,
					warn = 2.5,
					coeff = 1.9,
					struct = true,
					wave = { r = 110, speed = 50, width = 10, up = 8, coeff = 0.7, push = 26 },
					phases = { 2, 3 },
				},
				-- counters (react): ball lightning that homes on fliers, a thunderhead round its body, a vortex that
				-- yanks a kiter in
				{
					id = "BallLightning",
					shape = "homing",
					react = "air",
					r = 10,
					count = 4,
					track = 0.6,
					maxTrack = 40,
					warn = 1.6,
					coeff = 1.7,
					cooldown = 5,
					phases = { 1, 2, 3 },
				},
				{
					id = "Thunderhead",
					shape = "column",
					react = "hover",
					r = 60,
					lo = 20,
					hi = 260,
					drop = 30,
					warn = 1.9, -- (polish pass 33) was 1.2
					coeff = 1.8,
					cooldown = 7,
					phases = { 1, 2, 3 },
				},
				{
					id = "Vortex",
					shape = "tether",
					react = "kite",
					r = 10,
					track = 0.6,
					maxTrack = 40,
					yank = 40,
					warn = 1.75, -- (polish pass 33) was 1.6
					coeff = 1.2,
					cooldown = 12,
					phases = { 1, 2, 3 },
				},
			},
		},
		-- The Swarm Queen: thousands of Crane drones round one hive core at the Docks (the server runs one body: the core
		-- and its three formation nodes; every device draws the swarm, Fx.SwarmFx within its preset's budget). Phase 1 the
		-- drones make fists, phase 2 walls, phase 3 a giant body (forms). While any formation stands the swarm shrugs off
		-- most damage (guard); break all three and the core crashes down, exposed, for 15 s, then they re-form.
		SwarmQueen = {
			num = 6,
			name = "Swarm Queen",
			draft = true,
			rogues = 5,
			arena = "docks", -- the container yard by the harbour (WorldMap.bossArena)
			arenaRadius = 170,
			height = 60,
			speed = 0,
			turn = 55,
			hover = { high = 6, low = -12, rate = 26 }, -- it only comes down (crashes, half sunk) when its core is exposed
			-- (polish pass 20) reform 15 -> 22, the nodes' hits 24 -> 6 and hpMult 1.8: alone, a hero spent nearly half the
			-- fight breaking the three nodes again (208 s solo, the others 105-134), while a crowd breaks them in a moment
			-- and piles on the x3 core (37-44 s); now 115 s solo and 67-73 s for a crowd (tests/polish_pass20_test.luau)
			guard = { key = "core", guarded = 0.45, exposed = 3, reform = 22 },
			hpMult = 1.8, -- its health against the others' (BossMath.maxHp): the crowd's x3 core window needs it
			forms = { "fists", "wall", "giant" },
			-- the swarm each device draws (Fx.SwarmFx, Shared.SwarmShapes): drone meshes by preset, a haze of far specks a
			-- second (each lives hazeLife s) so it reads as thousands, and how often a second the drones move
			swarm = {
				drones = { low = 90, medium = 180, high = 320 },
				haze = { low = 150, medium = 400, high = 600 },
				hazeLife = 3,
				rate = { low = 20, medium = 30, high = 60 },
				far = 900, -- past this from the camera the drones hold still (the haze keeps going)
			},
			counters = {
				meleeR = 55,
				air = 14,
				kiteRange = 120,
				kiteAfter = 10,
				enrage = { after = 25, gap = 0.7, dmg = 1.25 },
			},
			gap = { 3.2, 2.8, 2.4 },
			targets = {
				{ id = "swarm", at = { 0, 30, 0 }, r = 26 },
				{ id = "core", at = { 0, 30, 0 }, r = 8, weak = true }, -- 36 up; 18 when it crashes (exposed)
			},
			-- objectives: the formation relay nodes the drones form round; they spit drone darts until broken and
			-- re-form after the core's exposed window
			objectives = {
				kind = "formation",
				hits = 6,
				-- the two fists rest their knuckles on the ground; the third node is the hive's root behind it (every
				-- mobility reaches them from the ground)
				list = { { at = { -34, 4, -12 } }, { at = { 34, 4, -12 } }, { at = { 0, 2, 34 } } },
				fire = { every = 6, r = 8, warn = 1.4, coeff = 0.9 },
			},
			attacks = {
				{
					id = "DroneFist",
					shape = "circles",
					r = 14,
					count = 2,
					warn = 1.5,
					coeff = 1.9,
					phases = { 1, 3 },
				},
				{
					id = "FistSweep",
					shape = "cone",
					r = 70,
					arc = 120,
					warn = 1.35, -- (polish pass 33) was 1.3
					coeff = 1.5,
					phases = { 1, 2, 3 },
				},
				{
					id = "DroneRain",
					shape = "circles",
					r = 9,
					count = 8,
					warn = 1.6,
					coeff = 1.2,
					phases = { 2, 3 },
				},
				{
					-- (2026-12-25) the wall swings across the yard like a gate: leap it or keep ahead of it
					id = "DroneWall",
					shape = "lines",
					width = 24,
					length = 200,
					count = 1,
					low = true,
					up = 24,
					sweep = { n = 4, step = 15, gap = 0.34, lead = 1.1 },
					warn = 1.8,
					coeff = 1.6,
					phases = { 2 },
					hazard = true,
				},
				{
					id = "GiantStomp",
					shape = "ring",
					r = 55,
					warn = 2.25, -- (polish pass 33) was 1.7: 35 studs out from its feet
					coeff = 2.0,
					struct = true,
					wave = { r = 130, speed = 52, width = 10, up = 8, coeff = 1.1, push = 26 },
					phases = { 3 },
					hazard = true,
				},
				-- (boss overhaul, 2026-12-25) the drones lift the yard's own containers and let go, and from phase 2 a cloud
				-- of them hunts whoever stands still
				{
					id = "ContainerDrop",
					shape = "circles",
					r = 13,
					count = 3,
					warn = 1.9,
					coeff = 1.7,
					crater = 8,
					phases = { 1, 2 },
				},
				{
					id = "SwarmCloud",
					shape = "zone",
					r = 15,
					count = 2,
					lo = -4,
					hi = 40,
					dur = 8,
					tick = 0.8,
					drift = 14,
					warn = 1.7,
					coeff = 0.35,
					phases = { 2, 3 },
				},
				-- counters (react): stinger drones that home on fliers, the hive crushing in round its body, a drone
				-- chain that yanks a kiter in
				{
					id = "Stingers",
					shape = "homing",
					react = "air",
					r = 10,
					count = 3,
					track = 0.6,
					maxTrack = 40,
					warn = 1.6,
					coeff = 1.3,
					cooldown = 6,
					phases = { 1, 2, 3 },
				},
				{
					id = "HiveCrush",
					shape = "column",
					react = "hover",
					r = 55,
					lo = 14,
					hi = 160,
					drop = 30,
					warn = 1.75, -- (polish pass 33) was 1.2
					coeff = 1.8,
					cooldown = 7,
					phases = { 1, 2, 3 },
				},
				{
					id = "DroneChain",
					shape = "tether",
					react = "kite",
					r = 10,
					track = 0.6,
					maxTrack = 40,
					yank = 30,
					warn = 1.75, -- (polish pass 33) was 1.6
					coeff = 1.2,
					cooldown = 12,
					phases = { 1, 2, 3 },
				},
			},
		},
		-- The Quarry Titan: a cartoon magma golem that climbs out of the Old Quarry (it bursts into light and rock
		-- chunks, never blood). Ground slams and the eruption break the ground into craters (crater: CraterService), rock
		-- throws dig small ones, lava pools linger on the floor in phase 2 (zone). It plods after the crowd and smashes
		-- what it walks into, like Rustjaw. Its magma vents round the pit feed it while they stand.
		QuarryTitan = {
			num = 7,
			name = "Quarry Titan",
			draft = true,
			rogues = 6,
			arena = "OldQuarry", -- the quarry pit (shared with the Lumen Maw; they never come at once)
			arenaRadius = 220, -- the pit is 4 tiles wide: room for its leap to land on a kiter
			-- (polish pass 5) its feet follow the pit's terraces (BossSim.settle, BossService gives the ground)
			followGround = { climb = 14, fall = 40, snap = 30 },
			height = 92,
			speed = 4,
			turn = 40,
			bodyR = 15,
			smash = { every = 0.5, dmg = 2400, slow = 0.6, reach = 1, at = 8 },
			unstick = { after = 4 },
			chase = { beyond = 110, mult = 2 },
			counters = {
				meleeR = 60,
				air = 14,
				kiteRange = 120,
				kiteAfter = 10,
				enrage = { after = 25, gap = 0.7, dmg = 1.25 },
			},
			gap = { 3.6, 3.1, 2.6 },
			targets = {
				{ id = "body", at = { 0, 54, 0 }, r = 22 },
				{ id = "head", at = { 0, 82, -6 }, r = 11 },
				{ id = "legL", at = { -14, 20, 0 }, r = 10 },
				{ id = "legR", at = { 14, 20, 0 }, r = 10 },
				{ id = "core", at = { 0, 54, -20 }, r = 6, weak = true },
				{ id = "kneeL", at = { -14, 26, -8 }, r = 5, weak = true },
				{ id = "kneeR", at = { 14, 26, -8 }, r = 5, weak = true },
			},
			-- objectives: magma vents round the pit that heal it while they stand
			objectives = {
				kind = "generator",
				hits = 20, -- 28 -> 20 (2026-12-25: five of them now)
				word = "vents",
				-- (2026-12-25) and the two magma craters on its shoulders that it tears its rocks from: climb up and rip
				-- them out and it throws no more
				list = {
					{ ring = 60 },
					{ ring = 180 },
					{ ring = 300 },
					{
						id = "craterL",
						name = "LEFT CRATER",
						at = { -26, 84, 3 },
						r = 7,
						foot = 8,
						hits = 9,
						takes = "RockThrow",
						fell = 2,
						heal = false,
					},
					{
						id = "craterR",
						name = "RIGHT CRATER",
						at = { 26, 84, 3 },
						r = 7,
						foot = 8,
						hits = 9,
						takes = "RockThrow",
						fell = 2,
						heal = false,
					},
				},
				heal = 0.002,
			},
			attacks = {
				{
					id = "GroundSlam",
					shape = "ring",
					r = 48,
					warn = 1.9, -- (polish pass 33) was 1.7
					coeff = 2.0,
					struct = true,
					crater = 18,
					wave = { r = 125, speed = 50, width = 10, up = 8, coeff = 1.1, push = 26 }, -- the pit floor rolls: jump
					phases = { 1, 2, 3 },
				},
				{
					id = "RockThrow",
					shape = "circles",
					r = 12,
					count = 4,
					warn = 1.8,
					coeff = 1.5,
					crater = 9,
					phases = { 1, 2, 3 },
				},
				{
					id = "MagmaSweep",
					shape = "cone",
					r = 65,
					arc = 110,
					warn = 1.3,
					coeff = 1.6,
					phases = { 1, 3 },
				},
				{
					id = "LavaFloor",
					shape = "zone",
					r = 26,
					count = 3,
					lo = -4,
					hi = 8,
					dur = 9,
					tick = 1,
					drift = 3, -- it creeps after you
					warn = 1.8,
					coeff = 0.35,
					phases = { 2 },
					hazard = true,
				},
				{
					id = "Eruption",
					shape = "ring",
					r = 70, -- (polish pass 33) was 85: its 85 took 3.7 s to run out of
					up = 20,
					warn = 3.0, -- (polish pass 33) was 2.0: the ground rumbles: 50 studs out
					coeff = 1.9,
					struct = true,
					crater = 26,
					phases = { 3 },
					hazard = true,
				},
				-- (boss overhaul, 2026-12-25) it splits the pit floor open in long cracks of fire: between them or over them
				{
					id = "Fissure",
					shape = "lines",
					width = 14,
					length = 170,
					count = 3,
					low = true,
					up = 12,
					warn = 1.6,
					coeff = 1.6,
					phases = { 2, 3 },
				},
				-- counters (react): lava bombs that home on fliers, a magma geyser round its body, a boulder leap onto a
				-- kiter (also its unstick)
				{
					id = "LavaBombs",
					shape = "homing",
					react = "air",
					r = 10,
					count = 3,
					track = 0.6,
					maxTrack = 40,
					warn = 1.6,
					coeff = 1.3,
					cooldown = 6,
					phases = { 1, 2, 3 },
				},
				{
					id = "MagmaGeyser",
					shape = "column",
					react = "hover",
					r = 55,
					lo = 22,
					hi = 140,
					drop = 30,
					warn = 1.75, -- (polish pass 33) was 1.2
					coeff = 1.8,
					cooldown = 7,
					phases = { 1, 2, 3 },
				},
				{
					id = "BoulderLeap",
					shape = "ring",
					react = "kite",
					leap = true,
					r = 36,
					up = 40,
					warn = 2.3, -- (polish pass 33) was 1.8
					coeff = 1.8,
					struct = true,
					crater = 20,
					cooldown = 12,
					phases = { 1, 2, 3 },
				},
			},
		},
		-- Doctor Drizzle (Everything Left 250: the spec's Update 1 names "the Doctor Drizzle boss" and nothing more, so the
		-- design is Claude's DRAFT for nate to OK; 2026-11-22). A cartoon mad weather scientist in goggles and a lab coat
		-- who rides a giant rain-cloud machine over Brightwood Park's Great Lawn, under a striped umbrella. Not the
		-- Storm Colossus (a hovering Crane war machine of lightning and wind high over the plaza): Drizzle is low, slow
		-- and wet, a cloud that drifts after the crowd at treetop height. Its own mechanics (BossSim):
		-- * umbrella: from phase 2 the striped umbrella opens over his cockpit: the cockpit and the barometer on its back
		--   (the top's weak point) shrug off every hit (a PLINK) until he folds it. He folds it for his Cloudburst's
		--   opening, so the top is open only then; the brass rain tank under the cloud (the other weak point) is always
		--   open, right where the Cloudburst falls. Read it, step out, then dive under or onto him.
		-- * wave: the flood wave rolls out from under the cloud across the lawn (a ring that grows at `speed` studs a
		--   second, `width` thick, `up` studs tall): JUMP it, fly over it or be swept back. Each hero is hit once.
		-- * puddles: the puddle slicks linger on the grass (zone) and slow whoever wades in (`slow`: { speed x, s }).
		-- * rods: three of his lightning rods stand on the lawn round him and zap bolts at the crowd until broken (the
		--   objectives; they never heal him). Cartoon rain and hail only: plain water, never acid, never blood.
		DoctorDrizzle = {
			num = 8,
			name = "Doctor Drizzle",
			draft = true,
			rogues = 7,
			arena = "park", -- Brightwood Park's Great Lawn (WorldMap.bossArena, Config.Park.meadows GreatLawn)
			arenaRadius = 150,
			height = 72, -- from the cloud's belly to the umbrella's tip
			speed = 4, -- the cloud drifts after the crowd
			turn = 45,
			-- it floats over the treetops and the park's structures, so it never gets stuck on one; the counter test's
			-- rules still hold (a boss that moves can always get unstuck and pushes through what it bumps)
			bodyR = 20,
			smash = { every = 0.6, dmg = 1200, slow = 0.6, reach = 1, at = 24 },
			unstick = { after = 4 },
			-- it floats `high` (its belly) and sags to `low` for lowFor s at each phase and after its Cloudburst
			hover = { high = 22, low = 5, rate = 18, lowFor = 6 },
			umbrella = { phases = { 2, 3 }, keys = { "cockpit", "gauge" }, plinkGap = 0.8 },
			counters = {
				meleeR = 55,
				air = 14,
				kiteRange = 120,
				kiteAfter = 10,
				enrage = { after = 25, gap = 0.7, dmg = 1.25 },
			},
			gap = { 3.4, 3.0, 2.6 },
			-- offsets from its hover base (the cloud's belly)
			targets = {
				{ id = "body", at = { 0, 16, 0 }, r = 24 },
				{ id = "pumpL", at = { -27, 12, -2 }, r = 7 },
				{ id = "pumpR", at = { 27, 12, -2 }, r = 7 },
				{ id = "cockpit", at = { 0, 45, -3 }, r = 12 }, -- the brass tub and the Doctor in it
				{ id = "gauge", at = { 0, 41, 8 }, r = 5, weak = true }, -- the storm barometer behind his seat
				{ id = "tank", at = { 0, -3, -2 }, r = 6, weak = true }, -- the brass rain tank under the cloud
			},
			-- objectives: his lightning rods on the lawn (ring: degrees round the arena) that zap bolts at the crowd
			objectives = {
				kind = "rod",
				hits = 18,
				list = { { ring = 30 }, { ring = 150 }, { ring = 270 } },
				fire = { every = 6, r = 9, warn = 1.5, coeff = 0.9, tall = true },
			},
			attacks = {
				-- a jet of spray sweeps the grass in front of him
				{
					id = "Sprinkler",
					shape = "cone",
					r = 70,
					arc = 110,
					warn = 1.3,
					coeff = 1.5,
					phases = { 1, 2, 3 },
				},
				-- water balloons lobbed at the crowd (they burst in a splash)
				{
					id = "WaterBalloons",
					shape = "circles",
					r = 11,
					count = 5,
					warn = 1.7,
					coeff = 1.3,
					phases = { 1, 2 },
				},
				-- the signature: he pulls the big lever and the whole cloud dumps on the lawn under it (up: from the grass
				-- to its belly); then it sags, spent, and he folds the umbrella: the opening
				{
					id = "Cloudburst",
					shape = "ring",
					r = 46,
					up = 28,
					warn = 1.8,
					coeff = 2.0,
					phases = { 1, 2, 3 },
				},
				-- hail out of the cloud's belly (it falls from the sky, so it reaches fliers too)
				{
					id = "Hailstones",
					shape = "circles",
					tall = true,
					r = 8,
					count = 7,
					warn = 1.6,
					coeff = 1.1,
					phases = { 3 },
				},
				-- phase 2's hazard: puddle slicks that stay on the grass and slow whoever wades in
				{
					id = "PuddleSlick",
					shape = "zone",
					r = 22,
					count = 3,
					lo = -4,
					hi = 8,
					dur = 10,
					tick = 1,
					slow = { 0.6, 1.2 },
					warn = 1.8,
					coeff = 0.3,
					phases = { 2 },
					hazard = true,
				},
				-- phase 3's hazard: the flood wave rolls out across the lawn from under him: jump it or fly over it
				{
					id = "FloodWave",
					shape = "wave",
					r = 150,
					from = 14,
					speed = 45,
					width = 10,
					up = 8,
					push = 30,
					warn = 1.8,
					coeff = 1.6,
					phases = { 3 },
					hazard = true,
				},
				-- (boss overhaul, 2026-12-25) the fire hose sweeps the lawn (leap it or outrun it), and in phase 2 his rods put
				-- the current through the puddles already lying there: get out of the water
				{
					id = "HoseSweep",
					shape = "lines",
					width = 12,
					length = 150,
					count = 1,
					low = true,
					up = 14,
					sweep = { n = 5, step = 12, gap = 0.26, lead = 1 },
					warn = 1.5,
					coeff = 1.4,
					phases = { 1, 3 },
				},
				{
					id = "LivePuddles",
					shape = "circles",
					atZones = true,
					r = 22,
					count = 3,
					warn = 1.7,
					coeff = 1.7,
					phases = { 2 },
				},
				-- counters (react): hailballs that home on fliers, the sprinklers whirling round its body, a fire hose that
				-- lassos a kiter and reels them in
				{
					id = "HailBalls",
					shape = "homing",
					react = "air",
					r = 10,
					count = 3,
					track = 0.6,
					maxTrack = 40,
					warn = 1.6,
					coeff = 1.3,
					cooldown = 6,
					phases = { 1, 2, 3 },
				},
				{
					id = "SpinCycle",
					shape = "column",
					react = "hover",
					r = 52,
					lo = 16,
					hi = 130,
					drop = 30,
					warn = 1.65, -- (polish pass 33) was 1.2
					coeff = 1.8,
					cooldown = 7,
					phases = { 1, 2, 3 },
				},
				{
					id = "HoseLasso",
					shape = "tether",
					react = "kite",
					r = 10,
					track = 0.6,
					maxTrack = 40,
					yank = 30,
					warn = 1.75, -- (polish pass 33) was 1.6
					coeff = 1.2,
					cooldown = 12,
					phases = { 1, 2, 3 },
				},
			},
		},
		-- Mission 6 (Story, Live): Bulwark's battle form, what the famous fake turns into once unmasked live (lore step 5;
		-- the old mission 6 fight reused, id kept). Not in `order`, so the world scheduler never picks it. 3 phases:
		-- rockets and a ground sweep while its 2 shoulder cannons stand; at 66% it calls 6 Spark Drones and
		-- raises a shield that only 3 hits on the back weak point break; at 33% a floor-fire sweep and a
		-- charged laser that the arena's pillars block. It never retreats (a wipe just retries).
		NullWarFrame = {
			num = 3,
			name = "{Bulwark}'s Battle Form", -- lore step 5: the famous fake unmasked in Live (was "The War-Frame")
			mission = true,
			arenaRadius = 180,
			height = 60,
			speed = 0,
			turn = 70,
			-- counters (nate's playtest 2026-11-19: every boss threatens every mobility and range; BossSim): close = within
			-- meleeR (flat) and not above its top; airborne = more than `air` up and not close; a hero further than
			-- kiteRange (or above its top) for kiteAfter seconds draws the gap closer; nobody close for enrage.after
			-- seconds: gaps x enrage.gap, hits x enrage.dmg until someone comes in
			counters = {
				meleeR = 45,
				air = 14,
				kiteRange = 100,
				kiteAfter = 10,
				enrage = { after = 25, gap = 0.7, dmg = 1.25 },
			},
			gap = { 3.2, 2.8, 2.4 },
			lifespan = 1e6,
			targets = {
				{ id = "body", at = { 0, 34, 0 }, r = 16 },
				{ id = "head", at = { 0, 54, -4 }, r = 9 },
				{ id = "back", at = { 0, 40, 14 }, r = 5, weak = true },
				{ id = "knee", at = { 0, 14, -8 }, r = 5, weak = true },
			},
			objectives = {
				kind = "cannon",
				hits = 24,
				list = { { at = { -16, 50, 2 } }, { at = { 16, 50, 2 } } },
				fire = { every = 4.5, r = 9, warn = 1.4, coeff = 1.0 },
			},
			shield = { phase = 2, hits = 3, key = "back" },
			summon = { phase = 2, kind = "SparkDrone", n = 6 },
			attacks = {
				{
					id = "Rockets",
					shape = "circles",
					r = 10,
					count = 4,
					warn = 1.5,
					coeff = 1.2,
					phases = { 1, 2 },
				},
				{
					id = "GroundSweep",
					shape = "cone",
					r = 70,
					arc = 160,
					warn = 1.45, -- (polish pass 33) was 1.3
					coeff = 1.5,
					phases = { 1, 2 },
				},
				{
					id = "Stomp",
					shape = "ring",
					r = 40,
					warn = 1.5,
					coeff = 1.8,
					wave = { r = 110, speed = 52, width = 9, up = 8, coeff = 1.0, push = 22 },
					phases = { 2, 3 },
				},
				-- (boss overhaul, 2026-12-25) it comes at you behind its tower shield instead of waiting in the middle
				{
					id = "ShieldCharge",
					shape = "ring",
					leap = true,
					leapR = 100,
					glide = true, -- along the floor, not in an arc
					r = 28,
					warn = 1.9,
					coeff = 1.6,
					phases = { 1, 2 },
				},
				{
					id = "FloorFire",
					shape = "cone",
					r = 120,
					arc = 220,
					warn = 1.8,
					coeff = 1.6,
					phases = { 3 },
				},
				{
					id = "ChargeLaser",
					shape = "lines",
					width = 14,
					length = 230,
					count = 1,
					warn = 2.6,
					coeff = 3.0,
					cover = true, -- the arena's pillars block it
					phases = { 3 },
					hazard = true,
				},
				-- counters (react): homing shots at airborne heroes away from it (they follow 60% of a move, at most 40
				-- studs: keep moving to shake them), a column swat at heroes hovering by its body (knocked down), and
				-- the gap closer on a kiter
				{
					id = "SeekerMissiles",
					shape = "homing",
					react = "air",
					r = 10,
					count = 3,
					track = 0.6,
					maxTrack = 40,
					warn = 1.6,
					coeff = 1.3,
					cooldown = 6,
					phases = { 1, 2, 3 },
				},
				{
					id = "FlakBurst",
					shape = "column",
					react = "hover",
					r = 45,
					lo = 18,
					hi = 100,
					drop = 30,
					warn = 1.4, -- (polish pass 33) was 1.2
					coeff = 1.8,
					cooldown = 7,
					phases = { 1, 2, 3 },
				},
				{
					id = "GrappleClaw", -- a tether at the kiter: a hit yanks them in to `yank` studs from it
					shape = "tether",
					react = "kite",
					r = 10,
					track = 0.6,
					maxTrack = 40,
					yank = 30,
					warn = 1.75, -- (polish pass 33) was 1.6
					coeff = 1.2,
					cooldown = 12,
					phases = { 1, 2, 3 },
				},
			},
		},
	},
}
