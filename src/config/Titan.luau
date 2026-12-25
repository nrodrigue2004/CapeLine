-- Titan: climbing the giants and pulling them apart (nate 2026-12-25: "climb it and rip off the arm cannon, the shoulder
-- launchers, then the chest plate"; "Climb the giants and rip pieces off while they try to shake you"). Pure data;
-- Shared.TitanParts has the rules, TitanService the server's truth, TitanClient the hands and TitanFx the looks.
-- The parts themselves (their health, the attack each one takes away) are Config.Boss objectives; here is how a hero
-- gets to them. NATE TO TUNE
return {
	climb = {
		catch = 13, -- studs from its surface that a hero can take hold
		auto = 8, -- closer than this in the air, moving into it, the hands take hold by themselves (every pick but Flight,
		-- which would stick to it at every pass: a flying hero presses CLIMB)
		cooldown = 0.7, -- seconds after letting go before the hands take hold by themselves again
		speed = 30, -- studs a second hand over hand (a Boost held scurries: `boost` times)
		boost = 1.5,
		gap = 2.2, -- studs the body hangs off its surface
		turn = 0.3, -- how well the stick must point along a hold line to move that way (0 to 1)
		jump = { out = 46, up = 44 }, -- the kick off it (Leap)
		slack = 46, -- studs a climber's body may be from its hold lines on the server (it moves and swings under them)
		cap = 140, -- studs a second the server lets a climber's body move (its leap and its swings carry them)
		keep = 1.2, -- seconds the server still allows that after they let go
		check = 0.2, -- seconds between the server's looks
		hits = 1.25, -- a climber's hits on the part in reach
	},
	-- the shake: `Down` held (HOLD ON) keeps the grip; whoever is not holding is flung off
	shake = { fling = { out = 70, up = 40, time = 0.8 } },
	rip = {
		loose = 0.4, -- under this share of its health a part hangs loose: a climber beside it can tear it off
		time = 1.1, -- seconds of holding the grab button (or taps: each counts `tap` s)
		tap = 0.22,
		reach = 24, -- studs from the part (in the look's own size, then x the giant's grow)
		credit = 1.5, -- what is left of the part counts this many times over as objective score for the one who tore it
	},
	-- the arm cannon lies where it fell: pick it up and fire it back
	cannon = {
		giant = "RustjawPrime",
		part = "armCannon",
		shots = 6,
		share = 0.018, -- of the boss's whole health a shot (x2 on a weak spot like any hit)
		gap = 1.1, -- seconds between shots
		wind = 0.35, -- it hums up first
		range = 420,
		radius = 7, -- the bolt's width
		pickup = 16, -- studs
		speed = 0.62, -- how fast you move under it (no sprint, no flight boost)
		life = 90, -- seconds it lies there before it burns out
		struct = 900, -- what a miss does to the building it meets
	},
	-- what the city is told once the last part of an attack is off
	lost = {
		ScrapRain = "NO MORE SCRAP RAIN!",
		CutterBeam = "NO MORE CUTTER BEAM!",
		FurnaceBlast = "THE CORE IS BARE!",
		TorpedoVolley = "NO MORE TORPEDOES!",
		RockThrow = "NO MORE ROCKS!",
		Lightning = "NO MORE LIGHTNING!",
	},
	standWarn = 3, -- knockouts left from which every one is called out
	-- the core stands open at 0 health: go in, break its three rods, get blown out of its back
	finish = {
		reach = 40, -- studs from the core to dive in
		rods = 3,
		hitGap = 0.22, -- seconds between blows inside
		perRod = 2, -- blows a rod
		room = 15, -- the chamber's radius, studs (only the diver's own screen shows it)
		out = { dist = 120, up = 80, time = 1.5 },
		credit = 3000, -- objective score for the diver
	},
	-- the hold lines over each giant (x right, y up, z back from its feet, in its look's own studs): `seg` the rig segment
	-- a hold rides on (Config.BossArt rig), `part` the objective it is beside. `links` pairs of holds. `crawl`: holds that
	-- are gone once it is down on one arm
	giants = {
		RustjawPrime = {
			grow = 1.4,
			holds = {
				footL = { seg = "ShinL", at = { -14, 9, -17 } },
				footR = { seg = "ShinR", at = { 14, 9, -17 } },
				shinL = { seg = "ShinL", at = { -14, 20, -10 } },
				shinR = { seg = "ShinR", at = { 14, 20, -10 } },
				kneeL = { seg = "ThighL", at = { -14, 35, -11 } },
				kneeR = { seg = "ThighR", at = { 14, 35, -11 } },
				heelL = { seg = "ShinL", at = { -14, 14, 12 } },
				heelR = { seg = "ShinR", at = { 14, 14, 12 } },
				hipL = { seg = "ThighL", at = { -15, 42, 9 } },
				hipR = { seg = "ThighR", at = { 15, 42, 9 } },
				belt = { seg = "Body", at = { 0, 50, -13 } },
				bellyL = { seg = "Body", at = { -15, 58, -16 } },
				bellyR = { seg = "Body", at = { 15, 58, -16 } },
				plate = { seg = "Body", at = { 0, 62, -23 }, part = "chestPlate" },
				chestL = { seg = "Body", at = { -17, 76, -18 } },
				chestR = { seg = "Body", at = { 17, 76, -18 } },
				shoulderL = { seg = "Body", at = { -25, 92, -11 }, part = "launcherL" },
				shoulderR = { seg = "Body", at = { 25, 92, -11 }, part = "launcherR" },
				neck = { seg = "Head", at = { 0, 98, 9 } },
				crown = { seg = "Head", at = { 0, 110, -4 } },
				packL = { seg = "Body", at = { -11, 62, 24 } },
				packR = { seg = "Body", at = { 11, 62, 24 } },
				packTopL = { seg = "Body", at = { -13, 86, 20 } },
				packTopR = { seg = "Body", at = { 13, 86, 20 } },
				armR = { seg = "ArmR", at = { 35, 72, -7 } },
				elbowR = { seg = "ForeR", at = { 38, 57, -7 } },
				cannon = { seg = "ForeR", at = { 39, 44, -10 }, part = "armCannon" },
				muzzle = { seg = "ForeR", at = { 36, 30, -10 }, part = "armCannon" },
				armL = { seg = "ArmL", at = { -36, 70, -7 } },
				elbowL = { seg = "ForeL", at = { -40, 52, -8 } },
				fistL = { seg = "ForeL", at = { -40, 30, -10 } },
			},
			links = {
				{ "footL", "shinL" },
				{ "shinL", "kneeL" },
				{ "kneeL", "belt" },
				{ "kneeL", "bellyL" },
				{ "footR", "shinR" },
				{ "shinR", "kneeR" },
				{ "kneeR", "belt" },
				{ "kneeR", "bellyR" },
				{ "footL", "heelL" },
				{ "footR", "heelR" },
				{ "heelL", "hipL" },
				{ "heelR", "hipR" },
				{ "hipL", "packL" },
				{ "hipR", "packR" },
				{ "hipL", "bellyL" },
				{ "hipR", "bellyR" },
				{ "packL", "packR" },
				{ "packL", "packTopL" },
				{ "packR", "packTopR" },
				{ "packTopL", "packTopR" },
				{ "packTopL", "shoulderL" },
				{ "packTopR", "shoulderR" },
				{ "belt", "bellyL" },
				{ "belt", "bellyR" },
				{ "belt", "plate" },
				{ "bellyL", "plate" },
				{ "bellyR", "plate" },
				{ "bellyL", "chestL" },
				{ "bellyR", "chestR" },
				{ "plate", "chestL" },
				{ "plate", "chestR" },
				{ "chestL", "shoulderL" },
				{ "chestR", "shoulderR" },
				{ "shoulderL", "neck" },
				{ "shoulderR", "neck" },
				{ "neck", "crown" },
				{ "crown", "shoulderL" },
				{ "crown", "shoulderR" },
				{ "shoulderR", "armR" },
				{ "armR", "elbowR" },
				{ "elbowR", "cannon" },
				{ "cannon", "muzzle" },
				{ "shoulderL", "armL" },
				{ "armL", "elbowL" },
				{ "elbowL", "fistL" },
			},
			-- down on one arm: the legs drag behind and its cannon arm is gone
			crawlGone = {
				footL = true,
				footR = true,
				shinL = true,
				shinR = true,
				heelL = true,
				heelR = true,
				elbowR = true,
				cannon = true,
				muzzle = true,
			},
		},
		-- the Quarry Titan: up its legs and belly to the two magma craters on its shoulders that it tears its rocks from
		QuarryTitan = {
			grow = 1,
			holds = {
				footL = { seg = "ShinL", at = { -14, 7, -14 } },
				footR = { seg = "ShinR", at = { 14, 7, -14 } },
				kneeL = { seg = "ThighL", at = { -14, 30, -12 } },
				kneeR = { seg = "ThighR", at = { 14, 30, -12 } },
				belly = { seg = "Body", at = { 0, 40, -18 } },
				chestL = { seg = "Body", at = { -15, 58, -19 } },
				chestR = { seg = "Body", at = { 15, 58, -19 } },
				craterL = { seg = "Body", at = { -23, 76, -8 }, part = "craterL" },
				craterR = { seg = "Body", at = { 23, 76, -8 }, part = "craterR" },
				head = { seg = "Head", at = { 0, 90, 4 } },
				back = { seg = "Body", at = { 0, 56, 22 } },
				backTop = { seg = "Body", at = { 0, 76, 17 } },
				heelL = { seg = "ShinL", at = { -14, 10, 12 } },
				heelR = { seg = "ShinR", at = { 14, 10, 12 } },
			},
			links = {
				{ "footL", "kneeL" },
				{ "footR", "kneeR" },
				{ "kneeL", "belly" },
				{ "kneeR", "belly" },
				{ "belly", "chestL" },
				{ "belly", "chestR" },
				{ "chestL", "chestR" },
				{ "chestL", "craterL" },
				{ "chestR", "craterR" },
				{ "craterL", "head" },
				{ "craterR", "head" },
				{ "heelL", "back" },
				{ "heelR", "back" },
				{ "heelL", "footL" },
				{ "heelR", "footR" },
				{ "back", "backTop" },
				{ "backTop", "craterL" },
				{ "backTop", "craterR" },
			},
		},
		-- the Storm Colossus hovers: get hold of it from a rod or a roof pad's updraft, a swing, a leap or in flight; its
		-- vanes stand on its shoulders and its back
		StormColossus = {
			grow = 1,
			holds = {
				keel = { seg = "Body", at = { 0, 9, -14 } },
				waistL = { seg = "Body", at = { -16, 20, -18 } },
				waistR = { seg = "Body", at = { 16, 20, -18 } },
				chest = { seg = "Body", at = { 0, 38, -24 } },
				vaneL = { seg = "Body", at = { -22, 50, -1 }, part = "vaneL" },
				vaneR = { seg = "Body", at = { 22, 50, -1 }, part = "vaneR" },
				back = { seg = "Body", at = { 0, 26, 24 } },
				vaneB = { seg = "Body", at = { 0, 43, 27 }, part = "vaneB" },
				crown = { seg = "Head", at = { 0, 66, 8 } },
				armL = { seg = "ArmL", at = { -36, 32, -8 } },
				armR = { seg = "ArmR", at = { 36, 32, -8 } },
			},
			links = {
				{ "keel", "waistL" },
				{ "keel", "waistR" },
				{ "keel", "back" },
				{ "waistL", "chest" },
				{ "waistR", "chest" },
				{ "waistL", "vaneL" },
				{ "waistR", "vaneR" },
				{ "chest", "vaneL" },
				{ "chest", "vaneR" },
				{ "vaneL", "crown" },
				{ "vaneR", "crown" },
				{ "back", "vaneB" },
				{ "vaneB", "crown" },
				{ "vaneB", "vaneL" },
				{ "vaneB", "vaneR" },
				{ "vaneL", "armL" },
				{ "vaneR", "armR" },
			},
		},
		-- the Leviathan Engine: out of the water onto its back, to the two torpedo hatches, or up its neck
		LeviathanEngine = {
			grow = 1,
			holds = {
				sideL = { seg = "Body", at = { -21, 2, 14 } },
				sideR = { seg = "Body", at = { 21, 2, 14 } },
				hatchL = { seg = "Body", at = { -12, 17, 19 }, part = "hatchL" },
				hatchR = { seg = "Body", at = { 12, 17, 19 }, part = "hatchR" },
				back = { seg = "Body", at = { 0, 17, 34 } },
				collar = { seg = "Neck", at = { 0, 16, -4 } },
				neck = { seg = "Neck3", at = { 0, 32, -14 } },
				head = { seg = "Head", at = { 0, 58, -34 } },
			},
			links = {
				{ "sideL", "hatchL" },
				{ "sideR", "hatchR" },
				{ "sideL", "back" },
				{ "sideR", "back" },
				{ "hatchL", "hatchR" },
				{ "hatchL", "back" },
				{ "hatchR", "back" },
				{ "hatchL", "collar" },
				{ "hatchR", "collar" },
				{ "collar", "neck" },
				{ "neck", "head" },
			},
		},
	},
}
