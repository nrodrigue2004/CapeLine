-- Incidents (spec: Schedulers > Incident spawner; Opening and story > Incidents). 30 s to 2 min jobs spawned
-- around each hero. Templates are data: a list of steps, each one of
--   defeat  robots to beat: { kind, min, max } rows, rolled when the incident starts
--   rescue  citizens (or a cat) stuck at the site to carry to its drop pad (no citizen is ever hurt)
--   hold    stand at the spot for `seconds` (more heroes go faster)
--   object  a thing to break or stop: HP is `hits` hits of a hero's Power at the zone level
--   runner  a Velvet Paw bot that runs a roof (or street) path; beat it before it gets away
-- and the kinds added 2026-11-17 (nate: "way more content to keep players playing"):
--   nest    robots up on a roof (a "nest" spot): climb up and beat them all
--   leader  a warband: beat its `leader` and the rest scatter (the escort rows are not needed)
--   find    a robot hiding in a crowd of `crowd` citizens (the Mimic): find it and beat it
--   convoy  `n` robots of `enemy` driving a street route at `speed`: beat them all before the end
--   barrage Bombers shell `huddles` groups of citizens every `every` s (a red ring for `warn` s): stand
--           within `cover` of the ring to block a shell; block `blocks` (or beat the Bombers) before more
--           than `misses` land
--   tug     a robot (the Grappler) hauls a car `dist` studs at `speed`: beat it before the car is gone
-- and (WP5, gap G13: the lore's "some heroes are secretly robots; players spot and unmask them")
--   unmask  a costumed "hero" posing in a crowd of `crowd` citizens is one of the robot fakes: crack its mask
--           (the fakes' 50% crack, Config.Enemies.fakes.crack). It wears one of the `dress` costumes (below)
--           over a fake's suit (its fighting style), never a famous fake's own look; it poses until hit.
-- A step row with `side` runs only for that side (a both-sides template's side-flavoured goal), and a defeat
-- row with `keep` fights the fake the step before brought instead of spawning robots.
-- A row { kind, min, max, fallbackKind, fallbackMin, fallbackMax } names a fallback used when its type is off
-- (Config.Enemies.<Kind>.on) or not unlocked at the zone level yet (Config.Enemies.variety.swaps levels); a
-- template's `requires` types must be on and unlocked or the template is skipped. `text` on a step is the
-- tracker's line (villainText for villains); without it the kind's line below is shown. Fixed text only.
-- where: the kind of spot it needs (street, tower, tram, sign, roof, crane, nest, any). side: hero, villain
-- or both; in "both" templates villains see villainName and play the same mechanics (since 2026-11-22 only Raid
-- prep and the Suspicious hero are both). like: the template a twin plays like (IncidentPlan.like). (tune)
return {
	spawner = {
		perHero = 2, -- every hero keeps 2 incidents within `radius`
		radius = 300,
		minDistance = 60, -- spawned at least this far away, so it is a short flight
		refill = { 3, 10 }, -- seconds until a cleared one is replaced (spec: within 10 s)
		maxActive = 90, -- per server
		sendRadius = 450, -- players this close get Incident.Spawn and Incident.Update
		updateRate = 2, -- Incident.Update per second
		helpRadius = 90, -- heroes this close at the clear who took part share the reward
		abandonAfter = 45, -- an incident nobody has come near for this long is replaced
		ownerFar = 600, -- or its hero has flown this far away
		-- (polish pass 25) an incident's time limit starts when a hero who sees it first comes within `near` studs, or
		-- `wait` s after it spawned at the latest (IncidentPlan.holdClock). It started at the spawn, so the second of a
		-- hero's two incidents ran its clock while the hero cleared the first: a 60-75 s one had 10-25 s left by the
		-- time a new hero got there (tests/first30_sim.luau). NATE TO TUNE.
		clock = { near = 90, wait = 150 },
		-- (polish pass 34) a hero's next incident is none of their last `recent` templates (spawned for them or helped
		-- with) nor one up round them now (theirs or a squadmate's within `radius`), while any other is open to them
		-- (IncidentPlan.avoidFor and pick: the oldest are given up first). Was the last spawn only: alone, 11-20% of
		-- clears repeated one of the last 3; a squad of 3 got the same template straight back on 5-8% of clears
		-- (tests/openworld_sim.luau; now 0% alone and 0-3% within the last 3 for a squad, under 1% straight back). NATE TO TUNE.
		recent = 4,
		-- (polish pass 45) no incident spawns inside a live world boss's arena plus this many studs, and no event centres
		-- on a hero there (BossMath.inArenas, EnemyService.bossArenas): every hero at the fight kept 2 incidents within
		-- 300 studs, so their squads came down in the boss's telegraphs at the area's floor (level 20 at the Old Quarry
		-- beside a level 5's first boss). Pass 44's sea robots keep the same 60. NATE TO TUNE
		bossPad = 60,
	},
	-- (polish pass 42) a hero more than `gap` levels under an incident's or a contract's robots (a level 8 at a level 35
	-- squadmate's) takes their hits and hits them as a robot `gap` levels over the hero, never under the zone floor
	-- where it stands (a hero who walks into a harder area still meets it) and keeping a Heroic or elite robot's own
	-- levels (Formulas.gapLevel; Events.newHero's rule; EnemyService.capGap). Was the owner's level in full: one Brute
	-- Bot downed a level 8 in 22 s (its own level's 69 s) and took it 7.6 s to beat (2.1). Contracts use it too. NATE TO
	-- TUNE.
	newHero = { gap = 4 },
	-- (polish pass 21) an incident follows the heroes at it (IncidentPlan.crowdMult): heroes within `radius` of the
	-- step (who see it, not on a fast travel) count, at most `cap`; a defeat or nest step gets reinforcements
	-- (`robots` of its squad a hero past the first, while under `upTo` of it is done, a batch at most every `gap` s)
	-- and an object `objects` of its health a hero past the first (kept at its share; the count falls `fall` a
	-- second); at most `maxAdd` reinforcements a step (the server keeps 90 robots). Solo unchanged. Was fixed: 8 heroes
	-- broke a squad or the tram in 2 s, latecomers got nothing.
	crowd = {
		radius = 90,
		cap = 6,
		robots = 0.6,
		maxAdd = 12,
		upTo = 0.5,
		gap = 1,
		objects = 0.7,
		fall = 0.2,
		-- (polish pass 22) a lone goal robot (IncidentPlan.singleKind: a leader, the Mimic, the Grappler, the runner,
		-- the convoy's medics, the barrage's Bombers, the costumed fake) gains this share of its health a hero past the
		-- first (kept at its share; was none: a crowd downed it in a second)
		single = 0.8,
		-- (polish pass 22) a rescue step of 2 or more people adds `each` a hero past the first, at most `maxAdd`
		-- (IncidentPlan.crowdCitizens; was fixed: six heroes carried Tower fire's 3 in one trip)
		citizens = { each = 0.75, maxAdd = 4 },
	},
	-- (polish pass 22) a breakable's health on a level curve (IncidentPlan.targetHp): its `hits` of the Power at
	-- `atLevel` (150) x `mult`, x the typical hero's damage a second against level 20's (Config.Boss.hp.curve). Was
	-- `hits` of Power at the zone level (30 + 6 x L): the tram and relays broke in 2 s at 25, sooner at 40. The band,
	-- pinned by tests/polish_pass22_test.luau over the balance sim's typical builds: 8-20 s alone at 5, 15, 25, 40.
	targets = { atLevel = 20, mult = 5 },
	-- (polish pass 23) robots here follow every robot's one level curve (Formulas.robotScale, Config.Enemies.scale
	-- .curve); polish pass 22's own `squads` row (IncidentPlan.squadMult, x1.62 at 25, x2.77 at 40) is folded into it
	-- (polish pass 22) a lone goal robot's solo health multiplier by step kind (IncidentPlan.singleMult; kinds left
	-- out x1). A Captain went down in about a second alone before its first rally; with x6 its rally (the raised arm, a
	-- 0.8 s warning) plays once or twice; the street fake (half a famous fake) cracked and fell in 4 s. runner.lead: once spotted it bolts at full speed this many seconds before it eases
	-- off for a trailing chaser. The band: alone 6-25 s, 2 to 6 heroes never under 5 s (was about 1 s).
	single = {
		leader = { hp = 6 },
		find = { hp = 4 },
		tug = { hp = 5 },
		runner = { hp = 6, lead = 3 },
		convoy = { hp = 3 },
		barrage = { hp = 3 },
		unmask = { hp = 2 },
	},
	-- Medals. Before polish pass 34 an incident was gold within half its limit and silver within 0.8, but a clean clear
	-- takes 5 to 50% of the limit, so nearly every clear was gold. Since pass 34 each template has a `par` (seconds for
	-- a tidy solo clear: 1.15x the open-world sim's clean solo time at level 20, at least enough that a clean solo
	-- clear at levels 5 and 40 is gold too, at most 0.4x its limit): gold within par x par.gold, silver within
	-- par x par.silver, each still capped by the old limit shares; a template with no par keeps the old shares.
	-- NATE TO TUNE: par.gold 1.25, par.silver 2 and the template pars.
	medal = { gold = 0.5, silver = 0.8, par = { gold = 1.25, silver = 2 } },
	objectPowerLevel = true, -- object HP scales with the zone level (since polish pass 22 on the `targets` curve above)
	rescueRange = 12, -- spec: Rescue.Pick range 12
	dropRadius = 14, -- carry a citizen into the pad's circle
	holdRate = { first = 1, each = 0.5, max = 2 }, -- hold speed with 1, 2, 3+ heroes
	beatRadius = 150, -- heroes this close hear and see a step's beat (Toast "beat")
	-- props a hold step can stand under, and object models by label (PLACEHOLDER ART: plain parts)
	props = { "Scaffold", "Load", "Crates" },
	objects = { "Tram", "Relay", "Valve" },
	convoyGap = 9, -- studs between convoy robots on their route
	convoyLeg = 40, -- studs per leg of the convoy's street route
	convoyWait = 0.25, -- the convoy's speed while no hero is within 120 studs (they floor it once spotted)
	capRetry = 3, -- seconds between tries when the server cap left a fight step with no robots at all
	-- the tracker's line for each step kind (a step's own `text` wins); squad: robots are its goal
	kinds = {
		defeat = { text = "Beat the robots", squad = true },
		rescue = { text = "Carry them to the pad" },
		hold = { text = "Hold the ring" },
		object = { text = "Break it" },
		runner = { text = "Catch the runner" },
		nest = { text = "Clear the roof", squad = true },
		leader = { text = "Down the leader", squad = true },
		find = { text = "Find the robot", squad = true },
		convoy = { text = "Stop the convoy", squad = true },
		barrage = { text = "Shield the citizens", squad = true },
		tug = { text = "Stop the tow", squad = true },
		unmask = { text = "Unmask the fake hero" },
	},
	-- beats: a step's big moments, each a toast line and an existing juice action (its sound, plus its
	-- visual where Juice draws one); sent to the heroes within beatRadius
	beats = {
		heroic = { text = "HEROIC INCIDENT NEARBY", juice = "rally" },
		-- a boss's opening (the prologue's Skylance stuck or dizzy, nate 2026-11-22): a big readable cue on phones too
		bossOpen = { text = "SHE'S OPEN: HIT HER NOW!", juice = "rally" },
		-- a story mission boss's opening (Act 2's boss-lite fights, 2026-11-22): the same cue, any boss
		storyOpen = { text = "IT'S OPEN: HIT IT NOW!", juice = "rally" },
		nestCleared = { text = "NEST CLEARED!", juice = "revive" },
		leaderDown = { text = "LEADER DOWN: THE WARBAND SCATTERS!", juice = "revive" },
		found = { text = "FOUND IT!", juice = "reveal" },
		convoyStopped = { text = "CONVOY STOPPED!", juice = "revive" },
		shellBlocked = { text = "SHIELDED!", juice = "revive" },
		shellMissed = { text = "A shell landed: the citizens scatter", juice = "grenadeBoom" },
		barrageOver = { text = "BARRAGE OVER!", juice = "revive" },
		towStopped = { text = "TOW CUT!", juice = "revive" },
		-- WP5: the Suspicious Hero's moments
		fakeCracked = { text = "THE MASK CRACKS: IT'S A ROBOT!", juice = "unmask" },
		fakeScrapped = { text = "FAKE SCRAPPED! THE CROWD CHEERS!", juice = "revive" },
		panicSpread = { text = "PANIC IN THE STREETS!", juice = "grenadeBoom" },
		-- (polish pass 34) a lost incident or event (out of time, the runner or a medic got away, the tram, the train or
		-- the float reached the end): it only dropped off the tracker before. (Lane B 2026-11-26: worded in the beats'
		-- own shouty comic style, short enough for a phone)
		incidentLost = { text = "TOO LATE! IT GOT AWAY!", juice = "questRetry" },
		eventLost = { text = "TIME'S UP! THE EVENT IS OVER!", juice = "questRetry" },
	},
	order = {
		"RobotHeist",
		"TowerFire",
		"RunawayTram",
		"FallingSign",
		"RooftopChase",
		"CatOnCrane",
		"RaidPrep",
		"VaultBreach",
		"ShardCrate",
		"CommSabotage",
		"SniperNest",
		"MedicConvoy",
		"CaptainWarband",
		"MimicCrowd",
		"BomberBarrage",
		"GrapplerTow",
		"ScaffoldCollapse",
		"CraneLoad",
		"WaterMain",
		"DroneSwarm",
		"ShieldWall",
		"SkyAmbush",
		"DepotRaid",
		"SignalJam",
		"SuspiciousHero", -- WP5
		-- the Syndicate's own (2026-11-22, Everything Left 17): appended so no older pick moves
		"TramGrab",
		"CourierChase",
		"TurfWar",
		"Copycat",
		"GetawayTow",
		"CargoSnatch",
		"BountyHunters",
	},
	templates = {
		RobotHeist = {
			num = 1,
			name = "Robot heist",
			side = "hero",
			where = "street",
			time = 90,
			par = 10, -- seconds for a tidy solo clear (polish pass 34; medal.par)
			text = "Stop the {BurglarBot}s",
			steps = { { kind = "defeat", enemies = { { "BurglarBot", 4, 8 } } } },
		},
		TowerFire = {
			num = 2,
			name = "Tower fire",
			side = "hero",
			where = "tower",
			time = 120,
			par = 42, -- seconds for a tidy solo clear (polish pass 34; medal.par)
			text = "Carry the citizens off the balconies", -- (polish pass 22) no count: a crowd adds people
			steps = { { kind = "rescue", count = 3, at = "balcony" } },
		},
		RunawayTram = {
			num = 3,
			name = "Runaway tram",
			side = "hero",
			where = "tram",
			time = 60,
			par = 16, -- seconds for a tidy solo clear (polish pass 34; medal.par)
			text = "Brake the tram before the gap",
			steps = { { kind = "object", hits = 14, label = "Tram", moving = 7 } }, -- moving: studs/s to the gap
		},
		FallingSign = {
			num = 4,
			name = "Falling sign",
			side = "hero",
			where = "sign",
			time = 40,
			par = 6, -- seconds for a tidy solo clear (polish pass 34; medal.par)
			text = "Hold the billboard up",
			steps = { { kind = "hold", seconds = 5, radius = 12 } },
		},
		RooftopChase = {
			num = 5,
			name = "Rooftop chase",
			side = "hero",
			where = "roof",
			time = 60,
			par = 22, -- seconds for a tidy solo clear (polish pass 34; medal.par)
			text = "Catch the Velvet Paw bot",
			steps = { { kind = "runner", enemy = "SneakBot", hops = 6, speed = 26 } },
		},
		CatOnCrane = {
			num = 6,
			name = "Cat on a crane",
			side = "hero",
			where = "crane",
			time = 75,
			par = 14, -- seconds for a tidy solo clear (polish pass 34; medal.par)
			text = "Bring the cat down safely",
			steps = { { kind = "rescue", count = 1, at = "crane", cat = true } },
		},
		RaidPrep = {
			num = 7,
			name = "Raid prep",
			villainName = "Boss shakedown",
			side = "both",
			where = "any",
			time = 90,
			par = 6, -- seconds for a tidy solo clear (polish pass 34; medal.par)
			prep = true, -- only while a world boss is counting down; each clear weakens the boss
			text = "Destroy the drones powering the boss",
			villainText = "Wreck the drones: no boss takes your city", -- side-content: the villain side's own line (draft for nate)
			steps = { { kind = "defeat", enemies = { { "SparkDrone", 3, 4 } } } },
		},
		VaultBreach = {
			num = 8,
			name = "Vault breach",
			side = "villain",
			where = "street",
			time = 110,
			par = 22, -- seconds for a tidy solo clear (polish pass 34; medal.par)
			text = "Beat the vault guards, then crack it",
			steps = {
				{ kind = "defeat", enemies = { { "Turret", 1, 2 }, { "BurglarBot", 2, 3 } } },
				{ kind = "hold", seconds = 6, radius = 10 },
			},
		},
		ShardCrate = {
			num = 9,
			name = "Tech crate",
			side = "villain",
			where = "any",
			time = 90,
			par = 16, -- seconds for a tidy solo clear (polish pass 34; medal.par)
			text = "Beat the 3 turrets and open the crate",
			steps = {
				{ kind = "defeat", enemies = { { "Turret", 3, 3 } } },
				{ kind = "hold", seconds = 3, radius = 10 },
			},
		},
		CommSabotage = {
			num = 10,
			name = "Comm sabotage",
			side = "villain",
			where = "any",
			time = 75,
			par = 21, -- seconds for a tidy solo clear (polish pass 34; medal.par)
			text = "Wreck the Vigil relay before the timer",
			steps = {
				{ kind = "defeat", enemies = { { "SparkDrone", 2, 3 } } },
				{ kind = "object", hits = 10, label = "Relay" },
			},
		},
		-- 2026-11-17: more activities (each of the nine new robot types gets a job of its own)
		SniperNest = {
			num = 11,
			name = "{Sniper} nest",
			side = "hero",
			where = "nest",
			time = 100,
			par = 14, -- seconds for a tidy solo clear (polish pass 34; medal.par)
			requires = { "Sniper" },
			text = "Climb to the roof and clear the sniper nest",
			steps = {
				{
					kind = "nest",
					enemies = { { "Sniper", 2, 2 }, { "SparkDrone", 1, 2 } },
					text = "Clear the sniper nest",
				},
			},
		},
		MedicConvoy = {
			num = 12,
			name = "Medic convoy",
			side = "hero",
			where = "street",
			time = 110,
			par = 23, -- seconds for a tidy solo clear (polish pass 34; medal.par)
			requires = { "MedicUnit" },
			text = "Stop the {MedicUnit}s before they reach the squad",
			steps = {
				{
					kind = "convoy",
					enemy = "MedicUnit",
					n = 2,
					speed = 9,
					legs = 6,
					text = "Stop the {MedicUnit}s",
				},
				{
					kind = "defeat",
					enemies = { { "BruteBot", 1, 1 }, { "BurglarBot", 2, 3 } },
					text = "Beat the squad they were fixing",
				},
			},
		},
		CaptainWarband = {
			num = 13,
			name = "Warband",
			side = "hero",
			where = "street",
			time = 110,
			par = 19, -- seconds for a tidy solo clear (polish pass 34; medal.par; 18 -> 19 with the Awakening at 250, 2026-12-16)
			requires = { "Captain" },
			text = "Break the warband: down its {Captain}",
			steps = {
				{
					kind = "leader",
					leader = "Captain",
					enemies = { { "BurglarBot", 2, 3 }, { "SparkDrone", 1, 2 } },
					text = "Down the {Captain}",
				},
			},
		},
		MimicCrowd = {
			num = 14,
			name = "{Mimic} in the crowd",
			side = "hero",
			where = "street",
			time = 90,
			par = 15, -- seconds for a tidy solo clear (polish pass 34; medal.par)
			requires = { "Mimic" },
			text = "A {Mimic} hides in the crowd: find it",
			steps = {
				{
					kind = "find",
					enemies = { { "Mimic", 1, 1 } },
					crowd = 6,
					text = "Find the {Mimic}",
				},
			},
		},
		BomberBarrage = {
			num = 15,
			name = "{Bomber} barrage",
			side = "hero",
			where = "street",
			time = 100,
			par = 13, -- seconds for a tidy solo clear (polish pass 34; medal.par)
			requires = { "Bomber" },
			text = "Shield the citizens from the {Bomber} barrage",
			steps = {
				{
					kind = "barrage",
					enemies = { { "Bomber", 1, 2 } },
					huddles = 3,
					blocks = 5,
					misses = 3,
					every = 4,
					warn = 2.5,
					cover = 8,
					text = "Stand in the red rings",
				},
			},
		},
		GrapplerTow = {
			num = 16,
			name = "{Grappler} tow",
			side = "hero",
			where = "street",
			time = 80,
			par = 31, -- seconds for a tidy solo clear (polish pass 34; medal.par)
			requires = { "Grappler" },
			text = "A {Grappler} is hauling a car away: stop it",
			steps = {
				{
					kind = "tug",
					enemies = { { "Grappler", 1, 1 } },
					speed = 2.5,
					dist = 110,
					text = "Down the {Grappler}",
				},
				{
					kind = "rescue",
					count = 1,
					text = "Get the driver out",
				},
			},
		},
		ScaffoldCollapse = {
			num = 17,
			name = "Scaffold collapse",
			side = "hero",
			where = "tower",
			time = 110,
			par = 40, -- seconds for a tidy solo clear (polish pass 34; medal.par)
			text = "Brace the scaffold and get the workers down",
			steps = {
				{
					kind = "hold",
					seconds = 6,
					radius = 12,
					at = "front",
					prop = "Scaffold",
					text = "Brace the scaffold",
				},
				{
					kind = "rescue",
					count = 2,
					at = "balcony",
					text = "Carry the workers down",
				},
			},
		},
		CraneLoad = {
			num = 18,
			name = "Runaway crane load",
			side = "hero",
			where = "street",
			time = 90,
			par = 16, -- seconds for a tidy solo clear (polish pass 34; medal.par)
			text = "Robots cut a crane cable: catch the load",
			steps = {
				{
					kind = "defeat",
					enemies = { { "BurglarBot", 2, 3 } },
					text = "Beat the cable cutters",
				},
				{
					kind = "hold",
					seconds = 5,
					radius = 10,
					prop = "Load",
					text = "Catch the load",
				},
			},
		},
		WaterMain = {
			num = 19,
			name = "Water main burst",
			side = "hero",
			where = "street",
			time = 120, -- polish pass 34: was 100 (a clean solo clear took half of it; a slower hero ran out). NATE TO TUNE
			par = 48, -- seconds for a tidy solo clear (polish pass 34; medal.par)
			text = "Shut the burst water main, then get people out",
			steps = {
				{
					kind = "object",
					hits = 10,
					label = "Valve",
					text = "Shut the valve",
				},
				{
					kind = "rescue",
					count = 3,
					text = "Carry the soaked citizens out",
				},
			},
		},
		DroneSwarm = {
			num = 20,
			name = "Rooftop drone swarm",
			side = "hero",
			where = "nest",
			time = 90,
			par = 12, -- seconds for a tidy solo clear (polish pass 34; medal.par)
			text = "Clear the drone swarm off the roof",
			steps = {
				{
					kind = "nest",
					enemies = {
						{ "Swarmer", 1, 1, "SparkDrone", 2, 3 },
						{ "Interceptor", 1, 2, "SparkDrone", 1, 2 },
					},
					text = "Clear the swarm",
				},
			},
		},
		ShieldWall = {
			num = 21,
			name = "Shield wall",
			side = "hero",
			where = "street",
			time = 100,
			par = 11, -- seconds for a tidy solo clear (polish pass 34; medal.par)
			text = "Break the shield wall: hit the bearers from the side",
			steps = {
				{
					kind = "defeat",
					enemies = {
						{ "ShieldBearer", 2, 2, "BruteBot", 1, 2 },
						{ "BurglarBot", 2, 3 },
					},
					text = "Flank the shields",
				},
			},
		},
		SkyAmbush = {
			num = 22,
			name = "Sky ambush",
			side = "hero",
			where = "any",
			time = 80,
			par = 7, -- seconds for a tidy solo clear (polish pass 34; medal.par)
			text = "{Interceptor}s are hunting flyers: beat them",
			steps = {
				{
					kind = "defeat",
					enemies = {
						{ "Interceptor", 2, 3, "SparkDrone", 2, 3 },
						{ "SparkDrone", 1, 1 },
					},
					text = "Beat the jets",
				},
			},
		},
		DepotRaid = {
			num = 23,
			name = "Depot raid",
			side = "villain",
			where = "street",
			time = 110,
			par = 18, -- seconds for a tidy solo clear (polish pass 34; medal.par)
			text = "Beat the depot guards, then load the crates",
			steps = {
				{
					kind = "defeat",
					enemies = {
						{ "ShieldBearer", 1, 1, "BruteBot", 1, 1 },
						{ "Turret", 1, 2 },
					},
					text = "Beat the guards",
				},
				{ kind = "hold", seconds = 5, radius = 10, prop = "Crates", text = "Load the crates" },
			},
		},
		SignalJam = {
			num = 24,
			name = "Signal jam",
			side = "villain",
			where = "nest",
			time = 100,
			par = 26, -- seconds for a tidy solo clear (polish pass 34; medal.par)
			text = "Take the Vigil rooftop relay",
			steps = {
				{
					kind = "nest",
					enemies = {
						{ "Sniper", 1, 1, "Turret", 1, 1 },
						{ "SparkDrone", 1, 2 },
					},
					text = "Clear the roof",
				},
				{ kind = "object", hits = 8, label = "Relay", text = "Wreck the relay" },
			},
		},
		-- WP5 (gap G13): a robot fake in a hero's costume works the crowd. The Vigil exposes it and scraps it;
		-- the Syndicate cracks its mask for the crowd and holds the square while the panic spreads. Generic
		-- costumed fakes only: the famous fakes stay in the story. (Draft text: nate to OK.)
		SuspiciousHero = {
			num = 25,
			name = "Suspicious hero",
			villainName = "Fake in the crowd",
			side = "both",
			where = "street",
			time = 110,
			par = 25, -- seconds for a tidy solo clear (polish pass 34; medal.par)
			minLevel = 6, -- after the opening's own fake, so players know what a crack means
			text = "A hero in that crowd is too perfect: unmask the fake",
			villainText = "A fake hero is working the crowd: crack its mask and let them panic",
			steps = {
				{
					kind = "unmask",
					crowd = 7,
					dress = { "Gleam", "Steelvow", "Quickstep" }, -- one whose suit is switched on (below)
					hpMult = 0.5, -- a fake of a street hero: half a famous fake's health
					dmgMult = 0.8,
					text = "Find the fake and crack its mask",
					villainText = "Crack its mask in front of the crowd",
				},
				{
					kind = "defeat",
					side = "hero",
					keep = true,
					enemies = {},
					text = "Scrap the fake before it slips away",
				},
				{
					kind = "hold",
					side = "villain",
					seconds = 8,
					radius = 14,
					panic = 2.5, -- the crowd scatters again every 2.5 s while you hold
					villainText = "Let the panic spread: hold the square",
				},
			},
		},
		-- 2026-11-22 (Everything Left 17, nate: "heroes and villains have different side quests"): every incident is
		-- one side's now (only the boss's Raid prep and the Suspicious hero, whose steps differ by side, stay both).
		-- The rescue jobs stay the Vigil's; the Syndicate gets its own crimes on the same proven mechanics. `like`
		-- names the hero job a twin plays like where the server has special handling (IncidentPlan.like).
		TramGrab = {
			num = 26,
			name = "Tram grab",
			side = "villain",
			like = "RunawayTram", -- the moving tram and its symbol
			where = "tram",
			time = 75,
			par = 26, -- seconds for a tidy solo clear (polish pass 34; medal.par)
			text = "Stop the cargo tram, then strip it before the Vigil comes",
			steps = {
				{ kind = "object", hits = 14, label = "Tram", moving = 7, text = "Stop the tram" },
				{ kind = "hold", seconds = 5, radius = 12, prop = "Crates", text = "Strip the cargo" },
			},
		},
		CourierChase = {
			num = 27,
			name = "Courier chase",
			side = "villain",
			like = "RooftopChase",
			where = "roof",
			time = 60,
			par = 22, -- seconds for a tidy solo clear (polish pass 34; medal.par)
			text = "A Vigil courier bot has the patrol routes: catch it",
			steps = {
				{ kind = "runner", enemy = "SneakBot", hops = 6, speed = 26, text = "Catch the courier" },
			},
		},
		TurfWar = {
			num = 28,
			name = "Turf war",
			side = "villain",
			like = "CaptainWarband",
			where = "street",
			time = 110,
			par = 19, -- seconds for a tidy solo clear (polish pass 34; medal.par; 18 -> 19 with the Awakening at 250, 2026-12-16)
			requires = { "Captain" },
			text = "A rival {Captain} is taking your block: down it",
			steps = {
				{
					kind = "leader",
					leader = "Captain",
					enemies = { { "BurglarBot", 2, 3 }, { "SparkDrone", 1, 2 } },
					text = "Down the rival {Captain}",
				},
			},
		},
		Copycat = {
			num = 29,
			name = "Copycat",
			side = "villain",
			like = "MimicCrowd",
			where = "street",
			time = 90,
			par = 15, -- seconds for a tidy solo clear (polish pass 34; medal.par)
			requires = { "Mimic" },
			text = "A {Mimic} is wearing your crew's face: find it",
			steps = {
				{ kind = "find", enemies = { { "Mimic", 1, 1 } }, crowd = 6, text = "Find the copycat" },
			},
		},
		GetawayTow = {
			num = 30,
			name = "Getaway tow",
			side = "villain",
			like = "GrapplerTow",
			where = "street",
			time = 90,
			par = 22, -- seconds for a tidy solo clear (polish pass 34; medal.par)
			requires = { "Grappler" },
			text = "A {Grappler} is towing your getaway car: take it back",
			steps = {
				{
					kind = "tug",
					enemies = { { "Grappler", 1, 1 } },
					speed = 2.5,
					dist = 110,
					text = "Down the {Grappler}",
				},
				{ kind = "hold", seconds = 4, radius = 10, text = "Hotwire the car" },
			},
		},
		CargoSnatch = {
			num = 31,
			name = "Cargo snatch",
			side = "villain",
			like = "CraneLoad",
			where = "street",
			time = 90,
			par = 16, -- seconds for a tidy solo clear (polish pass 34; medal.par)
			text = "A crane is lifting a shipment: beat the guards and grab it",
			steps = {
				{ kind = "defeat", enemies = { { "BurglarBot", 2, 3 } }, text = "Beat the dock guards" },
				{ kind = "hold", seconds = 5, radius = 10, prop = "Load", text = "Grab the shipment" },
			},
		},
		BountyHunters = {
			num = 32,
			name = "Bounty hunters",
			side = "villain",
			like = "SkyAmbush",
			where = "any",
			time = 80,
			par = 7, -- seconds for a tidy solo clear (polish pass 34; medal.par)
			text = "Bounty {Interceptor}s are after your price: shoot them down",
			steps = {
				{
					kind = "defeat",
					enemies = {
						{ "Interceptor", 2, 3, "SparkDrone", 2, 3 },
						{ "SparkDrone", 1, 1 },
					},
					text = "Beat the bounty jets",
				},
			},
		},
	},
	-- WP5: the Suspicious Hero's costumes, each over a fake's suit (`suit`: its fighting style). Shared.FakeRules
	-- reads these like a side quest's dress; `famous`, so the face cracks to metal and the plate turns FAKE
	-- over its own name. Built from the creator's own pieces. Names and titles are drafts (PLACEHOLDER CONTENT
	-- until nate OKs them). Ids must not repeat Config.SideQuests.dress ids (a test checks).
	dress = {
		Gleam = {
			suit = "Radiant", -- a Light flyer's dives and bursts
			name = "Gleamheart",
			title = "Hero of the Hour",
			creature = false,
			famous = true,
			body = {
				metal = { 160, 160, 175 },
				eye = { 255, 90, 60 },
				suit = { 200, 50, 50 },
				trim = { 245, 245, 245 },
			},
			look = {
				gender = 1,
				build = 2, -- the suit's frame (Radiant's)
				height = 4,
				skin = 3,
				hair = 16, -- brown
				colors = { 1, 18, 4 }, -- red, white, gold
				pieces = {
					suit = "Split Tone",
					back = "Classic Cape",
					hands = "Gloves",
					feet = "Boots",
					emblem = "Star Badge",
					head = "Domino Mask",
					visage = "Joyful Smile", -- Roblox catalog face (picked for the character, 2026-11-19)
					hair = "Brown Charmer Hair", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
		Steelvow = {
			suit = "Bulwark", -- a tank's slams, charges and shockwaves
			name = "Steelvow",
			title = "The People's Shield",
			creature = false,
			famous = true,
			body = {
				metal = { 140, 140, 150 },
				eye = { 255, 90, 60 },
				suit = { 40, 150, 80 },
				trim = { 255, 210, 60 },
			},
			look = {
				gender = 2,
				build = 4, -- the suit's frame (Bulwark's Titan)
				height = 5,
				skin = 8,
				hair = 2, -- crimson
				colors = { 7, 19, 4 }, -- green, silver, gold
				pieces = {
					suit = "Bastion Suit",
					hands = "Knuckle Guards",
					feet = "Armored Boots",
					shoulders = "Riveted Pads",
					belt = "Big Buckle",
					emblem = "Heart Crest",
					head = "Half Mask",
					visage = "Alright", -- Roblox catalog face (picked for the character, 2026-11-19)
					hair = "Belle Of Belfast Long Red Hair", -- Roblox catalog hair
				},
				tints = {},
				mats = { shoulders = "Metal" },
			},
		},
		Quickstep = {
			suit = "Skylance", -- a fast thrower's throws and side dashes
			name = "Quickstep",
			title = "Fastest Cape in Town",
			creature = false,
			famous = true,
			body = {
				metal = { 170, 170, 185 },
				eye = { 255, 90, 60 },
				suit = { 255, 140, 40 },
				trim = { 24, 24, 28 },
			},
			look = {
				gender = 1,
				build = 1, -- the suit's frame (Skylance's Small)
				height = 4,
				skin = 12,
				hair = 47, -- electric yellow
				colors = { 3, 22, 47 }, -- orange, black, electric yellow
				pieces = {
					suit = "Racing Suit",
					back = "Hero Scarf",
					hands = "Fingerless Gloves",
					feet = "Hover Boots",
					emblem = "Spark",
					hat = "Flight Goggles",
					trail = "Ribbon Trail",
					visage = "Check It", -- Roblox catalog face (picked for the character, 2026-11-19)
					hair = "Clean Shiny Spikes", -- Roblox catalog hair
				},
				tints = {},
				mats = {},
			},
		},
	},
}
