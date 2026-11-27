-- Radiant contracts (spec: Opening and story > Radiant contracts; Contract.Accept, Contract.Abandon,
-- Contract.Update). From the Contract Board at any safehouse, from level 4. Each takes 2 to 6 minutes; the
-- first 5 each day pay double (Economy.bonus.firstContracts). Rewards use the zone level L of the board's
-- area for the hero. Credits and Renown: base + perLevel x L (renown falls back to Economy.earn.contract).
-- Sites are placed within `radius` of the board; robots there spawn at L. (tune)
-- Sides (2026-11-22, nate: hero and villain quests "must be different", and you only see your own side's):
-- every type is one side's job, 8 a side. A type with `kind` runs another type's rules (ContractPlan.kind)
-- with its own name, text and numbers: the Syndicate's Core heist, Getaway run and Power tap, the Vigil's
-- Most wanted. Saved contracts of a type that changed sides still finish.
return {
	board = {
		offers = 4, -- contracts shown on a board (3 until 2026-11-17: 12 types now, so one more shows)
		maxAccepted = 3, -- spec: max 3
		minLevel = 4, -- spec: Contract Board unlocks at level 4
		radius = { 150, 450 }, -- sites this far from the board
		refresh = 300, -- a hero's offers change every 5 minutes (and after accepting)
		updateRate = 2,
	},
	-- (polish pass 21) a helper's share: a hero of the owner's side who hit the contract's robots in the last `recent` s
	-- and is within `radius` of its owner at the finish gets an incident's pay (Economy.earn.incident at the contract's
	-- level), at most `perHour` an hour; it is not a contract (no daily count, double, gear roll or trophy).
	-- Was nothing: a friend who fought beside the owner was paid nothing.
	-- (polish pass 42) `squadPerHour`: shares from a squadmate's contracts are their own ledger at this cap (a squad taking
	-- contracts in turn hit the 6 in about 10 minutes, then helped the rest of the hour for nothing; the model's quickest
	-- pair helps about 40 an hour, and even uncapped a member earns less than doing their own contracts alone). NATE TO
	-- TUNE.
	helper = { recent = 60, radius = 200, perHour = 6, squadPerHour = 40 },
	-- (polish pass 22) a pylon's health on a level curve (IncidentPlan.targetHp, as Config.Incidents.targets); was
	-- `hits` of Power at the zone level (3 s at 25). The band (tests/polish_pass22_test.luau): 6-15 s a pylon alone.
	targets = { atLevel = 20, mult = 2.5 },
	order = {
		"DroneSweep",
		"RescueRun",
		"ShardRecovery",
		"Escort",
		"VaultJob",
		"Stakeout",
		"Bounty",
		"Demolition",
		"RooftopCourier",
		"Defusal",
		"PhotoRecon",
		"GeneratorHold",
		"MostWanted",
		"CoreHeist",
		"GetawayRun",
		"PowerTap",
	},
	types = {
		DroneSweep = {
			num = 1,
			name = "Drone sweep",
			side = "hero",
			text = "Defeat 3 {SparkDrone} squads",
			goal = 3,
			squad = { "SparkDrone", 3 },
			credits = { 40, 4 },
			renown = { 60, 5 },
		},
		RescueRun = {
			num = 2,
			name = "Rescue run",
			side = "hero",
			text = "Carry 5 stranded citizens to a safehouse",
			goal = 5,
			credits = { 36, 3 },
			renown = { 50, 5 },
		},
		ShardRecovery = {
			num = 3,
			name = "Core recovery",
			side = "hero",
			text = "Find 3 lost power cores with the radar",
			goal = 3,
			credits = { 50, 4 },
			pickup = 8, -- touch range
		},
		Escort = {
			num = 4,
			name = "Escort",
			side = "hero",
			text = "Walk the truck 600 studs",
			goal = 600,
			credits = { 44, 4 },
			-- truck studs/s while a hero is near it (polish pass 25: 9 -> 14; at 9 the 600 studs took 67 s of walking beside
			-- it, half a hero's run, the longest stretch with nothing new in a new hero's first contracts,
			-- tests/first30_sim.luau). NATE TO TUNE.
			speed = 14,
			near = 40,
			ambushAt = { 0.3, 0.65 }, -- robots jump the truck at these shares of the route
			ambush = { "BurglarBot", 3 },
		},
		VaultJob = {
			num = 5,
			name = "Vault job",
			side = "villain",
			text = "Crack 2 vaults guarded by turrets",
			goal = 2,
			guards = { "Turret", 2 },
			crack = 6, -- seconds to hold at a vault once its turrets are down
			credits = { 54, 5 },
			infamy = 40,
		},
		Stakeout = {
			num = 6,
			name = "Stakeout",
			side = "hero",
			text = "Photograph 3 {SneakBot}s",
			goal = 3,
			photoRange = 40,
			photoTime = 2, -- seconds in view to get the photo
			credits = { 40, 4 },
			fame = 40,
		},
		-- 2026-11-17: more activities (nate: "way more content to keep players playing")
		Bounty = {
			num = 7,
			name = "Hit job",
			side = "villain",
			text = "Take out %s, an elite %s, for the Syndicate", -- the name and the robot type, from the fixed lists below
			goal = 1,
			-- the elite's name: a fixed list (no free text); its type: the first of `targets` that is switched
			-- on and unlocked at the level, counted round from the contract's pick
			names = {
				"Rust Baron",
				"Iron Widow",
				"Bolt Jaw",
				"Gearhook",
				"Static Queen",
				"Rivet King",
				"Scrapmonger",
				"Cinder Knuckle",
				"Copper Saint",
				"Overclock",
				"Grim Sprocket",
				"Wirewolf",
			},
			targets = { "Captain", "Grappler", "ShieldBearer", "Bomber", "Sniper", "BruteBot" },
			elite = { hpMult = 3, levelBonus = 3 }, -- the bounty is tougher than its kind
			escort = { "BurglarBot", 2 },
			credits = { 60, 5 },
			renown = { 80, 6 },
		},
		Demolition = {
			num = 8,
			name = "Outpost raid",
			side = "villain",
			text = "Raid a robot outpost: break its 3 pylons",
			goal = 3,
			hits = 18, -- each pylon, in hits of Power at level 20 on the level curve (Contracts.targets)
			spread = 18, -- pylons stand this far round the outpost's mast
			guards = { { "Turret", 1 }, { "ShieldBearer", 1, "BruteBot" }, { "BurglarBot", 2 } },
			credits = { 56, 5 },
			renown = { 70, 6 },
		},
		RooftopCourier = {
			num = 9,
			name = "Smuggle run",
			side = "villain",
			text = "Grab the goods and touch 5 rooftop drops in %d s",
			goal = 5, -- drops after the parcel
			timeLimit = 75, -- from the parcel; out of time puts the parcel back on its roof
			touch = 10,
			credits = { 46, 4 },
			renown = { 55, 5 },
		},
		Defusal = {
			num = 10,
			name = "Sabotage defusal",
			side = "hero",
			text = "Defuse 3 robot charges before they pop",
			goal = 3,
			guards = { "BurglarBot", 2 },
			defuse = 4, -- seconds to hold at a charge once its guards are down
			radius = 8,
			fuse = 50, -- a charge's fuse starts when you come within `wake` studs; it fizzles and re-plants
			wake = 80,
			credits = { 50, 5 },
			renown = { 65, 6 },
		},
		PhotoRecon = {
			num = 11,
			name = "Casing the job",
			side = "villain",
			text = "Case the city from 3 rooftop lookouts: Photo Mode shots",
			goal = 3,
			range = 14, -- stand this close to a lookout when you take the photo
			credits = { 42, 4 },
			renown = { 55, 5 },
		},
		GeneratorHold = {
			num = 12,
			name = "Protect the generator",
			side = "hero",
			text = "Hold the generator's ring for %d s while robots attack",
			goal = 45, -- seconds in the ring
			radius = 12,
			drain = 0.5, -- progress lost a second while nobody holds it
			waves = {
				{ "BurglarBot", 3 },
				{ "SparkDrone", 3 },
				{ "BruteBot", 2 },
				{ "Bomber", 1, "BurglarBot" },
			},
			waveEvery = 14,
			credits = { 48, 4 },
			renown = { 60, 5 },
		},
		-- 2026-11-22: each side's own jobs on another type's rules (`kind`)
		MostWanted = {
			num = 13,
			kind = "Bounty",
			name = "Most wanted",
			side = "hero",
			text = "Bring in %s, the city's most wanted %s",
			goal = 1,
			names = {
				"Rust Baron",
				"Iron Widow",
				"Bolt Jaw",
				"Gearhook",
				"Static Queen",
				"Rivet King",
				"Scrapmonger",
				"Cinder Knuckle",
				"Copper Saint",
				"Overclock",
				"Grim Sprocket",
				"Wirewolf",
			},
			targets = { "Captain", "Grappler", "ShieldBearer", "Bomber", "Sniper", "BruteBot" },
			elite = { hpMult = 3, levelBonus = 3 },
			escort = { "ShieldBearer", 1, "BurglarBot" }, -- the city's most wanted keeps a bodyguard
			credits = { 60, 5 },
			renown = { 80, 6 },
		},
		CoreHeist = {
			num = 14,
			kind = "ShardRecovery",
			name = "Core heist",
			side = "villain",
			text = "Steal 4 power cores before the Vigil finds them",
			goal = 4,
			credits = { 58, 5 },
			pickup = 8,
		},
		GetawayRun = {
			num = 15,
			kind = "Escort",
			name = "Getaway run",
			side = "villain",
			text = "Walk the stolen truck 600 studs to the hideout",
			goal = 600,
			credits = { 48, 4 },
			speed = 15, -- a getaway truck is a little quicker (polish pass 25: 10 -> 15, with the Escort's). NATE TO TUNE.
			near = 40,
			ambushAt = { 0.25, 0.5, 0.75 }, -- and jumped more often
			ambush = { "BurglarBot", 3 },
		},
		PowerTap = {
			num = 16,
			kind = "GeneratorHold",
			name = "Power tap",
			side = "villain",
			text = "Hold the power tap's ring for %d s while robots attack",
			goal = 45,
			radius = 12,
			drain = 0.5,
			waves = {
				{ "SparkDrone", 3 },
				{ "BurglarBot", 3 },
				{ "Bomber", 1, "BurglarBot" },
				{ "BruteBot", 2 },
			},
			waveEvery = 14,
			credits = { 48, 4 },
			renown = { 60, 5 },
		},
	},
}
