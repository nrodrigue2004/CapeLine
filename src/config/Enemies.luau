-- Enemies, machines only (spec: Enemies), drawn as humanoid robots (nate, 2026-11-16: "robots that look
-- like humans"): metal android bodies with glowing eyes. Defeats are sparks, bolts and parts, never blood.
-- Health and damage scale with the zone level: HP x (1 + 0.1 x (zone level - 1)); enemy damage =
-- (20 + 4 x level) x coeff. typeId goes on the wire (5 bits). (tune)
-- Fields every enemy has:
--   ai        "flyer" (hovers and strafes), "thief" (runs, laser when cornered), "sneak" (cloak, backstab),
--             "brute" (slow slam with a warning ring), "sentry" (planted, turns, shield flicker),
--             "guard" (front block, flank break)
--   speed     studs/s; ground robots walk the streets (they never climb buildings)
--   radius    body radius for hits; height for the body drawing
--   mitigation damage taken is cut by this; ccResist shortens stuns, roots, slows; immune lists statuses it
--             ignores (a planted sentry cannot be knocked, pulled or floated)
--   body      the drawing: build (slim, normal, heavy), height, metal (the endoskeleton) and eye colors, and
--             the superhuman shell over it: suit and trim colours, cape (EnemyRenderer, Enemies.look)
return {
	order = {
		"SparkDrone",
		"BurglarBot",
		"SneakBot",
		"BruteBot",
		"Turret",
		"NullSentinel",
		"Diver",
		"Anchor",
		"TorpedoSentry",
		"ShieldBearer",
		"Captain",
		"Sniper",
		"Bomber",
		"MedicUnit",
		"Swarmer",
		"Mimic",
		"Interceptor",
		"Grappler",
		-- the famous fakes and the evil twin (nate's lore, build plan step 4)
		"Radiant",
		"Bulwark",
		"Skylance",
		"EvilTwin",
		-- side quest mini villains that are famous fakes (nate's lore, build plan step 11)
		"HeadmasterHalo",
		-- The Gala Heist's costumed villains in powered suits (lore step 11, chain 2)
		"Redline",
		"MasqueARade",
		-- the Suburbs chain's clockwork toys (nate's lore, build plan step 11: Wind-Up Lane, the Toymaker)
		"WindupToy",
		"WindupGiant",
		-- The Harvest King's chain (lore step 11, chain 4): his crop beast and the King in his thresher suit
		"Bramblebeast",
		"HarvestKing",
		-- the Coast chain's robot pirates and their captain (nate's lore, build plan step 11: The Salt Dogs)
		"SaltDog",
		"CaptainBrine",
	},
	-- the superhero pass (nate 2026-11-23: "i still take so much damage from nothing ... Im a superhero", "one bot can
	-- kill me"): robot damage halved (20 + 4 x L -> 10 + 2 x L) and their health grows slower with the zone (10% -> 6% a
	-- level), so regular robots melt and a hero trades hits and wins easily
	-- (polish pass 23) one robot toughness curve for the whole game (Formulas.robotScale): 6% a level up to
	-- curve.from, then the typical hero's damage growth (Config.Boss.hp.curve, the curve world bosses and breakables
	-- follow) to the power curve.follow, so a robot of the hero's level takes about as long to beat at 40 as at 15
	-- (follow < 1: the heroes keep a little of their growth as felt progress). Was 6% a level everywhere while the
	-- typical hero's damage grows 14 times from 5 to 40; polish pass 22 had put only incident, event and contract
	-- robots on the curve (IncidentPlan.squadMult, folded in here). Pinned by tests/polish_pass23_test.luau.
	scale = { hpPerLevel = 0.06, dmgBase = 10, dmgPerLevel = 2, curve = { from = 15, follow = 0.9 } },
	SparkDrone = {
		typeId = 1,
		name = "Crane Trooper", -- a jet-boot android (was "Spark Trooper" before nate's lore; id SparkDrone kept so saves and data stay put)
		ai = "flyer",
		hp = 100,
		flies = true,
		-- nate 2026-11-21 03:28Z ("the flying ones... aren't fun to go against at all and are way too hard to catch",
		-- "CRANE TROOPER", "it is so hard to catch them if you are melee"): slower (30 -> 22), lower (hover 14-40 ->
		-- 5-14), closer (orbit 22-38 -> 10-18), no flee, and `fair`: after each burst it swoops down beside the hero
		-- (settleRange studs, at the hero's height) and hangs there settle s reloading, and any hit staggers it down
		-- to the ground for stagger s, so a melee hero can always catch it
		speed = 22,
		hover = { min = 5, max = 14 }, -- height above the ground it holds while patrolling
		aggro = 80,
		attackRange = 50,
		orbit = { min = 10, max = 18 }, -- the distance it strafes at while firing
		fair = { settle = 1.8, settleRange = 5, stagger = 1.0, staggerEvery = 2.5, strafe = 5 },
		burst = { shots = 3, gap = 0.18, every = 2.6 },
		coeff = 0.5,
		shotSpeed = 90, -- studs/s, so a flying hero can dodge
		shotRadius = 3.5,
		fleeBelow = 0, -- never flees (2026-11-21: running away was what made it so hard to catch; was 0.2)
		fleeTime = 1.5,
		radius = 2.5,
		body = {
			build = "slim",
			height = 5,
			metal = { 120, 130, 145 },
			eye = { 255, 120, 60 },
			suit = { 40, 70, 140 },
			trim = { 255, 170, 60 },
			jets = true,
			-- the remade look (overhaul plan step 3): armoured shell meshes and textures from
			-- ReplicatedStorage.Art.Trooper (art/blender/trooper.py), else the plain shell
			art = "Trooper",
		},
	},
	BurglarBot = {
		typeId = 2,
		name = "Burglar Bot",
		ai = "thief",
		hp = 150,
		speed = 20,
		aggro = 70, -- sees a hero this close and runs
		cornered = 30, -- a hero this close: it turns and fires
		attackRange = 30,
		fire = { every = 1.5, shotSpeed = 160, shotRadius = 3 },
		coeff = 0.8,
		fleeBelow = 0,
		radius = 2.5,
		loot = 40, -- runs between loot spots this far from home
		body = {
			build = "normal",
			height = 5.5,
			metal = { 70, 70, 85 },
			eye = { 255, 220, 80 },
			suit = { 62, 62, 72 },
			trim = { 30, 30, 36 },
			mask = true,
		},
	},
	SneakBot = {
		typeId = 3,
		name = "Sneak Bot",
		ai = "sneak",
		hp = 120,
		speed = 26,
		aggro = 90,
		attackRange = 6, -- melee
		cloak = { time = 4, every = 9 }, -- cloaked for 4 s, then visible until the next cloak
		stab = { cooldown = 1.5, backCoeff = 1.0, frontCoeff = 0.4, behindAngle = 70 },
		-- the lunge (spec H1: "Sneak Bots charge a lunge"; WP6, NATE TO TUNE): from `min` to `range` studs off
		-- it winds up for `windup` s (it shows itself; a lane `width` wide shows on the ground to a spot `over`
		-- studs past the hero), then dashes `time` s at `speed` and strikes once at `coeff`, a breaker against
		-- a block. An interrupt in the wind-up cuts it off. Once every `every` s.
		lunge = {
			min = 8,
			range = 18,
			over = 3,
			-- (polish pass 27) 0.65 -> 0.75: stepping out of the lane (its width plus the reach, 5.5 studs at a run of 20)
			-- takes 0.28 s after a phone player's 0.45 s to see and press (Enemies.telegraph). NATE TO TUNE
			windup = 0.75,
			time = 0.45,
			speed = 60,
			width = 3.5,
			coeff = 1.4,
			every = 7,
		},
		coeff = 1.0,
		fleeBelow = 0,
		radius = 2.2,
		body = {
			build = "slim",
			height = 5.5,
			metal = { 50, 45, 70 },
			eye = { 190, 90, 255 },
			suit = { 45, 35, 70 },
			trim = { 170, 90, 255 },
		},
	},
	BruteBot = {
		typeId = 4,
		name = "Brute Bot",
		ai = "brute",
		hp = 600,
		speed = 12,
		aggro = 80,
		attackRange = 9, -- starts the slam this close
		slam = { radius = 8, windup = 0.8, every = 4 },
		coeff = 2.0,
		mitigation = 0.20,
		ccResist = 0.3,
		fleeBelow = 0,
		radius = 4,
		body = {
			build = "heavy",
			height = 8,
			metal = { 150, 95, 60 },
			eye = { 255, 70, 50 },
			suit = { 150, 45, 45 },
			trim = { 240, 200, 80 },
		},
	},
	Turret = {
		typeId = 5,
		name = "Sentry", -- a planted heavy android with an arm cannon (the spec's Turret)
		ai = "sentry",
		hp = 400,
		speed = 0,
		aggro = 70,
		attackRange = 70,
		turnRate = 90, -- degrees per second
		aimCone = 10, -- fires when the target is within this many degrees of its facing
		fire = { every = 0.6, shotSpeed = 120, shotRadius = 2.5 }, -- (2026-11-23 superhero pass: every 0.4 -> 0.6)
		shield = { every = 6, time = 1.5 }, -- the shield flickers on: hits are blocked
		coeff = 0.45, -- (2026-11-23: 0.6 -> 0.45; it out-traded a hero standing still)
		immune = { "knockback", "knockup", "pull", "float" },
		fleeBelow = 0,
		radius = 3,
		body = {
			build = "heavy",
			height = 6.5,
			metal = { 95, 110, 120 },
			eye = { 80, 220, 255 },
			suit = { 60, 90, 112 },
			trim = { 80, 220, 255 },
			planted = true,
		},
	},
	NullSentinel = {
		typeId = 6,
		name = "Warden", -- a guard android with a front shield (was "Null Sentinel" before nate's lore)
		ai = "guard",
		hp = 900,
		speed = 14,
		aggro = 90,
		attackRange = 7,
		-- (polish pass 27) windup 0.6 -> 0.7: out of the 8-stud sweep from where it stands to swing takes 0.23 s after a
		-- phone player's 0.45 s (Enemies.telegraph). NATE TO TUNE
		sweep = { radius = 6, windup = 0.7, every = 2.5, arc = 140 },
		turnRate = 120,
		guard = { front = 120, block = 0.8, breakTime = 4, breakStun = 1 }, -- front hits lose 80%; a flank hit breaks it
		coeff = 1.5,
		ccResist = 0.5,
		fleeBelow = 0,
		radius = 3.5,
		elite = true,
		body = {
			build = "heavy",
			height = 7.5,
			metal = { 35, 35, 45 },
			eye = { 255, 255, 255 },
			suit = { 30, 30, 42 },
			trim = { 235, 235, 245 },
			cape = { 92, 40, 140 },
			shield = true,
		},
	},
	-- Sea robots (nate 2026-11-16: underwater at launch). `sea` robots live only underwater (EnemySim keeps
	-- them in the water; Config.Deep.mix spawns them near a swimming hero) and land robots never enter it.
	Diver = {
		typeId = 7,
		name = "Diver", -- a frogman android with a jet pack and a glass helmet
		ai = "flyer",
		sea = true,
		hp = 130,
		flies = true,
		speed = 24,
		hover = { min = 4, max = 14 }, -- above the seabed
		aggro = 70,
		attackRange = 40,
		-- (polish pass 44) nate's Crane Trooper call (2026-11-21: flyers "way too hard to catch" for melee) for its sea
		-- twin: it kept the old flyer's 16-28 orbit and its flee at 20%, so a hero swimming straight at it was never within
		-- 9 studs in 30 s (the Crane Trooper 20 s). Now its orbit is 10-18, it never flees, and `fair` as the Trooper's:
		-- after each burst it swims in beside the hero to reload, and a hit stalls it where it is (in the water it does
		-- not sink to the seabed). NATE TO TUNE
		orbit = { min = 10, max = 18 },
		fair = { settle = 1.8, settleRange = 5, stagger = 1.0, staggerEvery = 2.5, strafe = 5 },
		burst = { shots = 2, gap = 0.3, every = 2.2 },
		coeff = 0.55,
		shotSpeed = 70, -- a harpoon dart, slower in water
		shotRadius = 3,
		fleeBelow = 0,
		fleeTime = 1.5,
		radius = 2.5,
		body = {
			build = "slim",
			height = 5.5,
			metal = { 90, 130, 150 },
			eye = { 120, 255, 230 },
			suit = { 30, 80, 100 },
			trim = { 255, 200, 60 },
			jets = true,
			jetColor = { 120, 220, 255 },
			helmet = true,
			tank = true,
		},
	},
	Anchor = {
		typeId = 8,
		name = "Anchor", -- a heavy diving-suit android that walks the seabed and slams
		ai = "brute",
		sea = true,
		hp = 700,
		speed = 10,
		aggro = 70,
		attackRange = 9,
		slam = { radius = 10, windup = 0.9, every = 4 },
		coeff = 2.0,
		mitigation = 0.25,
		ccResist = 0.4,
		fleeBelow = 0,
		radius = 4,
		body = {
			build = "heavy",
			height = 8.5,
			metal = { 110, 100, 80 },
			eye = { 255, 160, 60 },
			suit = { 90, 80, 60 },
			trim = { 200, 150, 60 },
			helmet = true,
		},
	},
	TorpedoSentry = {
		typeId = 9,
		name = "Torpedo Sentry", -- planted on the seabed; fires slow torpedoes that turn after you
		ai = "sentry",
		sea = true,
		hp = 450,
		speed = 0,
		aggro = 80,
		attackRange = 80,
		turnRate = 70,
		aimCone = 20,
		fire = { every = 2.2, shotSpeed = 40, shotRadius = 4, home = 60, coeff = 1.4 }, -- home: degrees/s it turns
		shield = { every = 7, time = 1.5 },
		coeff = 0.6,
		immune = { "knockback", "knockup", "pull", "float" },
		fleeBelow = 0,
		radius = 3,
		body = {
			build = "heavy",
			height = 6.5,
			metal = { 80, 100, 110 },
			eye = { 255, 90, 90 },
			suit = { 40, 70, 80 },
			trim = { 255, 90, 90 },
			planted = true,
			tank = true,
		},
	},
	-- The nine new robot types (nate, 2026-11-17: "we should have a good variety of enemies ... Dont want
	-- enemies to get repetitive"). Each one has its own switch: `on = false` cuts it, and a cut type never
	-- spawns anywhere (squad swaps, the ambient mix, escorts). They join open-world fights by swapping into
	-- squads as heroes level (Enemies.variety), so the first fights stay simple; story missions keep their
	-- set robots. New brains: "captain", "sniper", "bomber", "medic", "swarm", "mimic", "grappler"; the
	-- Shield Bearer is a "guard" and the Interceptor a "flyer" with new fields.
	ShieldBearer = {
		typeId = 10,
		on = true,
		name = "Shield Bearer", -- a riot shield wall: robots behind it are covered from the front
		ai = "guard",
		hp = 520,
		speed = 13,
		aggro = 80,
		attackRange = 7,
		sweep = { radius = 5.5, windup = 0.7, every = 3, arc = 90 }, -- a shield bash
		bash = { cc = "slow", time = 1.5, value = 0.5 }, -- the bash slows the hero it hits
		turnRate = 100,
		-- front hits do nothing; a hit from the side or back knocks the shield aside for 3.5 s
		guard = { front = 140, block = 1, breakTime = 3.5, breakStun = 1.2 },
		cover = { radius = 12, width = 4, cut = 0.6 }, -- robots right behind its shield take 60% less from the front
		coeff = 1.2,
		ccResist = 0.3,
		fleeBelow = 0,
		radius = 3,
		body = {
			build = "heavy",
			height = 7,
			metal = { 120, 125, 135 },
			eye = { 255, 200, 70 },
			suit = { 52, 60, 78 },
			trim = { 230, 190, 60 },
			riot = true,
		},
	},
	Captain = {
		typeId = 11,
		on = true,
		name = "Captain", -- hangs back and rallies the robots around it; take it out and the squad falters
		ai = "captain",
		hp = 460,
		speed = 18,
		aggro = 90,
		attackRange = 45,
		keep = { min = 22, max = 36 }, -- the distance it keeps from its hero, behind its squad
		fire = { every = 1.2, shotSpeed = 140, shotRadius = 3 },
		-- every 9 s it raises an arm for 0.8 s, then robots within 35 studs hit 25% harder and move 20% faster
		rally = { radius = 35, every = 9, windup = 0.8, time = 6, damage = 1.25, speed = 1.2 },
		leaderless = { slow = 0.6, time = 3 }, -- when it falls, the robots it rallied are slowed for 3 s
		escort = { kinds = { "BurglarBot", "SparkDrone" }, n = 2 }, -- an ambient Captain brings two
		coeff = 0.7,
		ccResist = 0.3,
		fleeBelow = 0,
		radius = 3,
		elite = true,
		body = {
			build = "normal",
			height = 6.5,
			metal = { 150, 140, 120 },
			eye = { 255, 215, 90 },
			suit = { 110, 30, 40 },
			trim = { 240, 200, 90 },
			cape = { 70, 20, 30 },
			cap = true,
		},
	},
	Sniper = {
		typeId = 12,
		on = true,
		name = "Sniper", -- a long red laser shows who it aims at; move once the laser locks
		ai = "sniper",
		hp = 160,
		speed = 16,
		aggro = 140,
		attackRange = 130,
		keep = { min = 50, max = 120 }, -- backs off from heroes closer than 50
		turnRate = 120,
		-- the laser shows for 1.6 s; for the last 0.35 s the aim is locked, so moving then dodges the shot
		aim = { time = 1.6, lock = 0.35, every = 4.5 },
		fire = { shotSpeed = 240, shotRadius = 2.5, coeff = 3 },
		coeff = 1,
		fleeBelow = 0,
		radius = 2.4,
		body = {
			build = "slim",
			height = 6,
			metal = { 90, 100, 95 },
			eye = { 255, 60, 60 },
			suit = { 60, 75, 55 },
			trim = { 35, 40, 35 },
			rifle = true,
			visor = true,
		},
	},
	Bomber = {
		typeId = 13,
		on = true,
		name = "Bomber", -- lobs grenades where you stand: a red ring shows where, then the ground burns
		ai = "bomber",
		hp = 280,
		speed = 14,
		aggro = 90,
		attackRange = 55,
		keep = { min = 20, max = 45 },
		turnRate = 140,
		-- a grenade lands 1.1 s after the throw at the hero's spot (up to 4 studs off), 7-stud blast
		grenade = { every = 3.5, flight = 1.1, radius = 7, coeff = 1.6, spread = 4 },
		zone = { radius = 6, time = 4, tick = 0.5, coeff = 0.25 }, -- then a burning patch for 4 s
		coeff = 1,
		fleeBelow = 0,
		radius = 3,
		body = {
			build = "heavy",
			height = 6.5,
			metal = { 130, 100, 70 },
			eye = { 255, 140, 40 },
			suit = { 95, 75, 40 },
			trim = { 255, 140, 40 },
			bandolier = true,
		},
	},
	MedicUnit = {
		typeId = 14,
		on = true,
		name = "Medic Unit", -- repairs the most damaged robot near it with a green beam: take it out first
		ai = "medic",
		hp = 190,
		speed = 20,
		aggro = 70,
		attackRange = 30,
		-- repairs 8% of a robot's health a second, robots under 95% within 28 studs (never another Medic)
		mend = { range = 28, perSecond = 0.08, below = 0.95, every = 1 },
		keep = { min = 18, behind = 8 }, -- stands 8 studs behind its patient, 18 or more from heroes
		fire = { every = 2, shotSpeed = 110, shotRadius = 2.5 }, -- a weak sidearm when nobody needs repair
		coeff = 0.4,
		fleeBelow = 0,
		radius = 2.4,
		body = {
			build = "slim",
			height = 5.5,
			metal = { 200, 205, 210 },
			eye = { 90, 255, 150 },
			suit = { 225, 230, 235 },
			trim = { 60, 200, 120 },
			medpack = true,
		},
	},
	Swarmer = {
		typeId = 15,
		on = true,
		name = "Swarmer", -- small fast robots in packs of 6: they surround you, lunge and nip
		ai = "swarm",
		pack = 6, -- a squad slot or an ambient spawn brings this many
		hp = 35,
		speed = 30,
		aggro = 80,
		attackRange = 3.5,
		lunge = { range = 14, speed = 70, time = 0.3, every = 3 },
		bite = { every = 0.8 },
		coeff = 0.16, -- a pack of 6 all nipping is about one Sentry
		attackWeight = 0.34, -- three Swarmers count as one robot for the 6-on-one-hero cap
		fleeBelow = 0,
		radius = 1.3,
		body = {
			build = "slim",
			height = 3,
			metal = { 110, 120, 60 },
			eye = { 200, 255, 60 },
			suit = { 70, 90, 30 },
			trim = { 200, 255, 60 },
			small = true,
		},
	},
	Mimic = {
		typeId = 16,
		on = true,
		name = "Mimic", -- walks like a citizen in street clothes until a hero is close, then springs
		ai = "mimic",
		hp = 300,
		speed = 24,
		aggro = 70,
		attackRange = 6,
		-- shows itself 12 studs from a hero; near a fight for 5 s, it walks up to one at a citizen's pace; a
		-- site's Mimic with no robot of its fight left within `alone` studs shows itself (so the site can finish)
		-- (polish pass 34) lone: a site Mimic that never had a squad near it shows itself after this many seconds with a
		-- hero in its sight (a flyer over the crowd still finishes the step); it showed itself at once. NATE TO TUNE.
		disguise = { reveal = 12, stalk = 5, walk = 6, alone = 150, lone = 12 },
		ambush = { delay = 0.35, coeff = 1.8 }, -- the first strike after it shows itself
		stab = { cooldown = 1.2 },
		coeff = 0.7,
		fleeBelow = 0,
		radius = 2.2,
		body = {
			build = "normal",
			height = 5.5,
			metal = { 100, 95, 110 },
			eye = { 255, 80, 200 },
			suit = { 70, 110, 160 }, -- its street clothes (the shirt; trim is the trousers)
			trim = { 60, 60, 70 },
			citizen = true,
		},
	},
	Interceptor = {
		typeId = 17,
		on = true,
		name = "Interceptor", -- a fast jet android that only hunts heroes in the air; its net drops you
		ai = "flyer",
		hunter = true, -- only goes after heroes at least `airborne` studs over the ground
		airborne = 10,
		hp = 140,
		flies = true,
		speed = 52,
		hover = { min = 30, max = 60 },
		aggro = 150,
		attackRange = 45,
		orbit = { min = 14, max = 24 },
		burst = { shots = 4, gap = 0.12, every = 2.2 },
		coeff = 0.4,
		shotSpeed = 120,
		shotRadius = 3,
		-- every 7 s a net shot: it holds a flier for 0.7 s, so the hero drops out of flight
		-- (polish pass 27) windup: the net's tell (the glint, red eyes and the whine on its hero) shows this long before it
		-- flies; it came with no warning at 14-24 studs (0.2-0.3 s in the air). A stun or a real hit cuts it. NATE TO TUNE
		net = { every = 7, shotSpeed = 85, shotRadius = 4, cc = "root", time = 0.7, windup = 0.5 },
		fleeBelow = 0.25,
		fleeTime = 1.2,
		radius = 2.5,
		body = {
			build = "slim",
			height = 5.5,
			metal = { 150, 160, 175 },
			eye = { 80, 200, 255 },
			suit = { 200, 205, 215 },
			trim = { 40, 120, 220 },
			jets = true,
			jetColor = { 110, 200, 255 },
			wings = true,
		},
	},
	Grappler = {
		typeId = 18,
		on = true,
		name = "Grappler", -- fires a hook that pulls a hero down to it, then punches
		ai = "grappler",
		hp = 400,
		speed = 16,
		aggro = 90,
		attackRange = 6,
		-- the hook: 10 to 50 studs, every 6 s; a hero it hits is pulled to 6 studs and held 0.9 s
		hook = {
			min = 10,
			range = 50,
			every = 6,
			shotSpeed = 95,
			shotRadius = 3.5,
			reel = 6,
			time = 0.5,
			hold = 0.9,
			coeff = 0.5,
			-- (polish pass 27) the hook's tell: the arm comes back, the eyes go red and its hero hears the whine this long
			-- before it fires (it flew with no warning: 0.1-0.5 s to a hero 10-50 studs off, then a 0.9 s hold). A stun or
			-- a real hit in the wind-up cuts it. NATE TO TUNE
			windup = 0.55,
		},
		punch = { every = 1.4 },
		coeff = 0.9,
		mitigation = 0.1,
		ccResist = 0.3,
		fleeBelow = 0,
		radius = 3,
		body = {
			build = "heavy",
			height = 7,
			metal = { 120, 110, 100 },
			eye = { 255, 120, 60 },
			suit = { 70, 55, 45 },
			trim = { 200, 120, 50 },
			hookArm = true,
		},
	},
	-- The famous fakes (nate's lore, build plan step 4): Silas Crane's robots in place of the city's famous solo
	-- heroes. The public knows them as heroes with their own names and looks and never ties them to Crane, so a
	-- fake wears a full hero look built from the hero creator's own pieces (`fake.look`: piece names per slot,
	-- palette colours; Shared.FakeRules turns it into a LookCodec look, and CreatorRules validates it) and its
	-- plate shows its hero name and title, with no robot tag. As its health falls to `fakes.crack`, its face
	-- cracks to show metal and a glowing eye (unmasked: the plate turns to FAKE in red), then the rest of the
	-- shell breaks off like any robot's. Its attacks are drawn in one power path's own look (fake.path).
	-- 2026-11-18 art: each fake also has a hero suit and a famous face of its own (Config.NpcLooks.people Radiant,
	-- Bulwark, Skylance; art/clothes/people.py, Shared.PeopleLooks), worn in place of the look's suit once nate
	-- uploads them, with its own cracked face for the unmask; the look's cape, gloves, boots and emblem stay.
	-- Mini-boss tier: HP well above the elites, damage per second between the elite robots and the hardest-hitting
	-- world boss (tests/balance_enemies.luau). Never in the ambient mix or the open-world swaps: story missions
	-- (step 5) and world events (step 9) place them.
	Radiant = {
		typeId = 19,
		on = true,
		name = "Radiant", -- the golden flyer: light bolts from the air, then a dive
		fake = {
			title = "The Golden Dawn",
			path = "Light",
			look = {
				gender = 1,
				build = 2,
				height = 4,
				skin = 2,
				hair = 4, -- gold
				colors = { 4, 18, 47 }, -- gold, white, electric yellow
				pieces = {
					suit = "Chevron Suit",
					back = "Long Cape",
					hands = "Long Cuffs",
					feet = "Winged Boots",
					emblem = "Burst",
					hat = "Halo",
					shoulders = "Epaulettes",
					belt = "Sash",
					trail = "Sparkle Trail",
					visage = "Shiny Teeth", -- Roblox catalog face (picked for the character, 2026-11-19)
					hair = "Blonde Spiked Hair", -- Roblox catalog hair
				},
				tints = { back = { 18, 4, 0 }, belt = { 18, 0, 0 } }, -- a white cape with gold trim, a white sash
				mats = { shoulders = "Metal" },
			},
		},
		ai = "flyer",
		hp = 2600,
		flies = true,
		speed = 36,
		hover = { min = 18, max = 40 },
		aggro = 110,
		attackRange = 70,
		orbit = { min = 28, max = 44 },
		burst = { shots = 3, gap = 0.2, every = 3 },
		coeff = 0.46,
		shotSpeed = 130,
		shotRadius = 4,
		shotStyle = 4, -- a power path's shot (CombatFx.pathShot in fake.path's look)
		-- every 8 s a ring shows under its hero for 1.1 s, then it dives there: heroes within 11 studs are hit
		dive = { every = 8, windup = 1.1, radius = 11, coeff = 2.2, recover = 1.2 }, -- dazed 1.2 s after (the opening)
		fleeBelow = 0,
		fleeTime = 0,
		mitigation = 0.1,
		ccResist = 0.5,
		radius = 3,
		elite = true,
		miniBoss = true,
		body = {
			build = "normal",
			gender = 1,
			height = 5.8,
			metal = { 200, 180, 120 },
			eye = { 255, 220, 120 },
			suit = { 255, 210, 60 },
			trim = { 245, 245, 245 },
		},
	},
	Bulwark = {
		typeId = 20,
		on = true,
		name = "Bulwark", -- the giant tank: a tower shield in front, slams, charges and shockwaves
		fake = {
			title = "The Unbreakable",
			path = "Colossus",
			look = {
				gender = 1,
				build = 4, -- Titan
				height = 5,
				skin = 4,
				hair = 22, -- black
				colors = { 10, 19, 47 }, -- blue, silver, electric yellow
				pieces = {
					suit = "Plated Suit",
					hands = "Armored Gauntlets",
					feet = "Combat Boots",
					shoulders = "Great Pauldrons",
					belt = "Champion Belt",
					arms = "Arm Plates",
					emblem = "Hex Badge",
					visage = "Man Face", -- Roblox catalog face (picked for the character, 2026-11-19)
					hair = "Black Short Parted Hair", -- Roblox catalog hair (a full hero look wears hair)
				},
				tints = { shoulders = { 19, 10, 0 } },
				mats = { suit = "Metal", shoulders = "Metal" },
			},
		},
		ai = "brute",
		mob = "leap", -- (gaps129) its pick on the duel brain: bounds in and pounds
		hp = 4200,
		speed = 15,
		aggro = 100,
		attackRange = 10, -- starts the shield slam this close
		slam = { radius = 10, windup = 0.8, every = 3 },
		coeff = 2.8,
		-- every 3rd slam is a shockwave instead: a wide ring (1.3 s warning) that misses heroes 4+ studs up
		shockwave = { nth = 3, radius = 24, windup = 1.3, coeff = 2.5, height = 4 },
		-- a hero 16 to 45 studs off: a lane shows for 0.9 s, then it charges 40 studs down it; a hero in its
		-- path (5 studs wide) is hit and stunned 0.4 s. Every 7 s at most.
		charge = {
			min = 16,
			range = 45,
			every = 7,
			windup = 0.9,
			dist = 40,
			width = 5,
			coeff = 2.3,
			stun = 0.4,
			recover = 1.0, -- (2026-11-22) skids to a stop open after it: 1.5 s if it hit a wall
		},
		-- its tower shield: front hits lose half; a hit from the side or back breaks the guard and stuns it
		guard = { front = 110, block = 0.5, breakTime = 3, breakStun = 0.8 },
		mitigation = 0.15,
		ccResist = 0.6,
		immune = { "knockup", "float" },
		fleeBelow = 0,
		radius = 5,
		elite = true,
		miniBoss = true,
		body = {
			build = "titan",
			gender = 1,
			height = 9.5,
			metal = { 90, 100, 120 },
			eye = { 120, 200, 255 },
			suit = { 40, 110, 220 },
			trim = { 175, 180, 190 },
			riot = true,
		},
	},
	Skylance = {
		typeId = 21,
		on = true,
		name = "Skylance", -- the fast spear thrower: sights a hero, throws, then dashes aside
		fake = {
			title = "The Silver Streak",
			path = "Blade",
			look = {
				gender = 2,
				build = 1, -- Small
				height = 4,
				skin = 3,
				hair = 12, -- violet
				colors = { 33, 18, 46 }, -- azure, white, cyan glow
				pieces = {
					suit = "Racer Stripe",
					back = "Wind Scarf",
					hands = "Fingerless Gloves",
					feet = "Tall Boots",
					emblem = "Ring Star",
					shoulders = "Wingtips",
					arms = "Bracers",
					trail = "Streak Trail",
					visage = "Blinky", -- Roblox catalog face (picked for the character, 2026-11-19)
					hair = "True Blue Hair", -- Roblox catalog hair
				},
				tints = { back = { 18, 33, 0 } },
				mats = {},
			},
		},
		ai = "sniper",
		mob = "leap", -- (gaps129) its pick on the duel brain: onto roofs, drops on you
		hp = 2300,
		speed = 26,
		aggro = 130,
		attackRange = 100,
		-- (nate 2026-11-22: "teleports behind you ... It's not fun") it lets a hero close in (it was 28 to 70 and
		-- backed off every time it was reached) and throws every 1.8 s, planted for 0.9 s after each throw
		keep = { min = 12, max = 55 },
		turnRate = 360,
		-- a short sighting line (0.8 s, the last 0.25 s locked), a spear, and again 1.8 s later
		aim = { time = 0.8, lock = 0.25, every = 1.8 },
		fire = { shotSpeed = 190, shotRadius = 3.5, coeff = 2.45 }, -- heavier spears at the slower rhythm (same damage a second)
		shotStyle = 4,
		dash = { dist = 12, every = 3, plant = 0.9 }, -- every third throw a 12-stud sidestep; planted 0.9 s after each
		coeff = 0.8,
		mitigation = 0.05,
		ccResist = 0.4,
		fleeBelow = 0,
		radius = 2.6,
		elite = true,
		miniBoss = true,
		body = {
			build = "slim",
			gender = 2,
			height = 5.6,
			metal = { 170, 185, 200 },
			eye = { 80, 255, 255 },
			suit = { 60, 160, 230 },
			trim = { 245, 245, 245 },
			spear = true, -- PLACEHOLDER ART: a plain-part spear in the right hand
		},
	},
	-- Headmaster Halo (nate's lore, build plan step 11: Downtown's chain, The Hero Academy): a famous fake who
	-- runs Halo Academy, a free "hero school" that finds kids with Sparks for Crane's copier workshop under it.
	-- The finale's mini villain (boss-lite, Config.SideQuests.finale): Radiant's flyer brain (bolts from the
	-- air and a dive, "pop quiz"), less health, and the step 4 face crack. Never in the ambient mix or swaps.
	HeadmasterHalo = {
		typeId = 23,
		on = true,
		name = "Headmaster Halo",
		fake = {
			title = "The Hero Teacher",
			path = "Mind",
			look = {
				gender = 1,
				build = 2,
				height = 4,
				skin = 1,
				hair = 19, -- silver
				colors = { 18, 33, 4 }, -- white, azure, gold
				pieces = {
					suit = "Split Tone",
					back = "High Collar Cape",
					hands = "Gloves",
					feet = "Boots",
					emblem = "Peak",
					hat = "Halo",
					shoulders = "Mantle",
					neck = "Medal",
					belt = "Sash",
					visage = "Angelic", -- Roblox catalog face (picked for the character, 2026-11-19)
					hair = "Hair Base In Brown", -- Roblox catalog hair
				},
				tints = { back = { 33, 4, 0 } }, -- an azure cape with gold trim
				mats = {},
			},
		},
		ai = "flyer",
		hp = 2000,
		flies = true,
		speed = 30,
		hover = { min = 14, max = 32 },
		aggro = 110,
		attackRange = 66,
		orbit = { min = 24, max = 40 },
		burst = { shots = 3, gap = 0.2, every = 3 },
		coeff = 0.46,
		shotSpeed = 120,
		shotRadius = 4,
		shotStyle = 4, -- a power path's shot (CombatFx.pathShot in fake.path's look)
		-- the pop quiz: every 8 s a ring shows under its hero for 1.2 s (a beat longer than Radiant's), then
		-- it dives there; damage a second in the fakes' band (tests: between the elites and the world bosses)
		dive = { every = 8, windup = 1.2, radius = 11, coeff = 2.2, recover = 1.2 }, -- dazed 1.2 s after (the opening)
		fleeBelow = 0,
		fleeTime = 0,
		mitigation = 0.1,
		ccResist = 0.5,
		radius = 3,
		elite = true,
		miniBoss = true,
		body = {
			build = "normal",
			gender = 1,
			height = 5.8,
			metal = { 190, 195, 210 },
			eye = { 120, 200, 255 },
			suit = { 245, 245, 245 },
			trim = { 60, 150, 230 },
		},
	},
	-- The Gala Heist's villains (nate's lore, build plan step 11, Downtown chain 2): costumed thieves, not
	-- Crane's fakes, who fight in powered suits (nate's rule: machine enemies; robots spark). They wear a hero
	-- look like a fake does (`fake` with costumed = true: Shared.FakeRules) but never crack or read FAKE; the
	-- costume tears off the suit's frame over the last half of its health. The finale's two boss-lite fights
	-- (Config.SideQuests.finale, the encore). Never in the ambient mix or swaps. Attack numbers are the
	-- famous fakes' (Skylance's and Headmaster Halo's), so they sit in the fakes' damage band.
	-- Redline: the getaway racer, King of the Rooftops: Skylance's sighting brain at a racer's speed, Fire-path
	-- blasts from his rocket boots, and a long sidestep dash after each one.
	Redline = {
		typeId = 24,
		on = true,
		name = "Redline",
		fake = {
			costumed = true,
			title = "King of the Rooftops",
			path = "Fire",
			look = {
				gender = 1,
				build = 1, -- Small: a lean racer
				height = 3,
				skin = 5,
				hair = 1, -- red
				colors = { 1, 22, 24 }, -- red, black, ember
				pieces = {
					suit = "Racer Stripe",
					head = "Visor Band",
					hat = "Flight Goggles",
					hands = "Fingerless Gloves",
					feet = "Jet Boots",
					emblem = "Spark",
					back = "Hero Scarf",
					trail = "Streak Trail",
					visage = "Meanie", -- Roblox catalog face (picked for the character, 2026-11-19)
					hair = "Black Anime Hair", -- Roblox catalog hair
				},
				tints = { back = { 1, 22, 0 } }, -- a red scarf with black trim
				mats = {},
			},
		},
		ai = "sniper",
		mob = "speed", -- (gaps129) its pick on the duel brain: the racer blitzes
		hp = 1800,
		speed = 34,
		aggro = 130,
		attackRange = 100,
		keep = { min = 24, max = 64 },
		turnRate = 360,
		aim = { time = 0.8, lock = 0.25, every = 1.4 },
		fire = { shotSpeed = 190, shotRadius = 3.5, coeff = 2.1 },
		shotStyle = 4,
		dash = { dist = 22, every = 2, plant = 0.6 }, -- a racer's sidestep: further than Skylance's, every other throw
		coeff = 0.8,
		mitigation = 0.05,
		ccResist = 0.4,
		fleeBelow = 0,
		radius = 2.6,
		elite = true,
		miniBoss = true,
		body = {
			build = "slim",
			gender = 1,
			height = 5.4,
			metal = { 120, 110, 110 },
			eye = { 255, 80, 40 },
			suit = { 220, 40, 40 },
			trim = { 30, 30, 34 },
		},
	},
	-- Madame Masque-a-rade: the masked thief who plans the jobs and leads the crew: Headmaster Halo's flyer
	-- brain (ribbon wires: she floats over the fight, throws Shadow-path bolts and swoops on a hero, "the curtain
	-- drop").
	MasqueARade = {
		typeId = 25,
		on = true,
		name = "Madame Masque-a-rade",
		fake = {
			costumed = true,
			title = "The Masked Thief",
			path = "Shadow",
			look = {
				gender = 2,
				build = 2,
				height = 4,
				skin = 2,
				hair = 35, -- deep purple
				colors = { 35, 4, 48 }, -- deep purple, gold, ultraviolet
				pieces = {
					suit = "Split Tone",
					back = "High Collar Cape",
					head = "Masquerade",
					hands = "Long Cuffs",
					feet = "Tall Boots",
					emblem = "Diamond",
					shoulders = "Feather Pads",
					neck = "Choker",
					trail = "Ribbon Trail",
					visage = "Happy Wink", -- Roblox catalog face (picked for the character, 2026-11-19)
					hair = "Black and Red", -- Roblox catalog hair
				},
				tints = { back = { 4, 35, 0 } }, -- a gold cape lined in purple
				mats = {},
			},
		},
		ai = "flyer",
		hp = 2000,
		flies = true,
		speed = 30,
		hover = { min = 12, max = 28 },
		aggro = 110,
		attackRange = 66,
		orbit = { min = 24, max = 40 },
		burst = { shots = 3, gap = 0.2, every = 3 },
		coeff = 0.46,
		shotSpeed = 120,
		shotRadius = 4,
		shotStyle = 4,
		dive = { every = 8, windup = 1.2, radius = 11, coeff = 2.2, recover = 1.2 }, -- dazed 1.2 s after (the opening)
		fleeBelow = 0,
		fleeTime = 0,
		mitigation = 0.1,
		ccResist = 0.5,
		radius = 3,
		elite = true,
		miniBoss = true,
		body = {
			build = "normal",
			gender = 2,
			height = 5.8,
			metal = { 150, 120, 170 },
			eye = { 200, 120, 255 },
			suit = { 80, 30, 120 },
			trim = { 230, 190, 60 },
		},
	},
	-- The Toymaker's clockwork toys (nate's lore, build plan step 11: the Suburbs chain, Wind-Up Lane). Machines
	-- an old inventor built: tin soldiers, lawn gnomes and patchwork plush bears with a key in the back, wound up
	-- by a powered kid's tantrums (his Spark makes clockwork run). They burst into springs and gears like any
	-- robot. Side quest only: never in the ambient mix or the open-world swaps. Comic, never scary: they march,
	-- hop and nip. The three uniform versions are the three toys (Config.NpcLooks: Grunt a tin soldier, Veteran a
	-- lawn gnome, Elite a plush bear). PLACEHOLDER ART: the wind-up key on the back is plain parts.
	WindupToy = {
		typeId = 30,
		on = true,
		name = "Wind-Up Toy", -- a knee-high clockwork toy: marches up, hops in and nips
		ai = "swarm",
		hp = 45,
		speed = 22,
		aggro = 80,
		attackRange = 3.5,
		lunge = { range = 12, speed = 55, time = 0.3, every = 3.5 }, -- a wind-up hop
		bite = { every = 0.9 },
		coeff = 0.18,
		attackWeight = 0.34, -- three toys count as one robot for the 6-on-one-hero cap
		fleeBelow = 0,
		radius = 1.4,
		body = {
			build = "slim",
			height = 3.4,
			metal = { 190, 150, 70 }, -- brass clockwork
			eye = { 120, 220, 255 },
			suit = { 200, 40, 50 }, -- a tin soldier's red coat
			trim = { 240, 200, 80 },
			small = true,
			windKey = true,
		},
	},
	-- The Toymaker's masterpiece (the Suburbs chain's finale, boss-lite: Config.SideQuests.finale): a giant
	-- clockwork tin soldier he winds up himself and rides into the fight (dressed as the toy band's drummer: its
	-- chest is a toy drum, Config.NpcLooks, so it never reads as one of its own tin soldiers). The brute brain: a
	-- stomp with a warning ring, every 3rd stomp a wide ground wave, and a wind-up charge down a lane. Its damage
	-- a second stays at or under the elite robots' (tests: a boss-lite, not a world boss); its health is the
	-- finale's hpMult.
	WindupGiant = {
		typeId = 31,
		on = true,
		name = "Wind-Up Giant",
		ai = "brute",
		hp = 1800,
		speed = 13,
		aggro = 100,
		attackRange = 10,
		slam = { radius = 10, windup = 0.9, every = 3.4 },
		coeff = 2.2,
		shockwave = { nth = 3, radius = 22, windup = 1.4, coeff = 2.0, height = 4 },
		charge = {
			min = 16,
			range = 45,
			every = 8,
			windup = 1.1, -- the key winds round twice before it rolls
			dist = 40,
			width = 5,
			coeff = 2.0,
			stun = 0.3,
			recover = 1.0, -- (2026-11-22) skids to a stop open after it: 1.5 s if it hit a wall
		},
		mitigation = 0.15,
		ccResist = 0.6,
		immune = { "knockup", "float" },
		fleeBelow = 0,
		radius = 5,
		elite = true,
		miniBoss = true,
		body = {
			build = "titan",
			gender = 1,
			height = 10,
			metal = { 190, 150, 70 },
			eye = { 255, 220, 120 },
			suit = { 190, 35, 45 },
			trim = { 240, 200, 80 },
			windKey = true,
		},
	},
	-- The Harvest King's chain (nate's lore, build plan step 11, chain 4: Farmland). Not Crane's. They wear a
	-- fixed creator look like the costumed villains (`fake` with costumed = true: never cracks, no FAKE plate).
	-- Attack numbers are the famous fakes' (Bulwark's and the evil twin's lobber), so both sit in the fakes'
	-- damage band. Never in the ambient mix or swaps.
	-- The Bramblebeast: the giant crop beast the Harvest King grew with his Spark, vines and pumpkin rind round
	-- a glowing core. A cartoon creature, not a machine (nate's rule: creatures burst into light, never blood):
	-- `creature` keeps its body whole (no shell to break off, no sparks) and it bursts into golden light when
	-- beaten, shrinking back into a seed. Bulwark's brute brain without the tower shield: vine slams, a
	-- shockwave stomp and a charge. PLACEHOLDER ART: a creator look on the blocky rig until a creature mesh.
	Bramblebeast = {
		typeId = 26,
		on = true,
		name = "Bramblebeast",
		fake = {
			costumed = true,
			creature = true,
			title = "The Hungry Harvest",
			path = "Earth",
			look = {
				gender = 1,
				build = 4, -- Titan
				height = 5,
				skin = 28, -- the glowing Energy skin: a pumpkin's light inside the vines
				hair = 7, -- green
				colors = { 30, 6, 3 }, -- forest, lime, orange
				pieces = {
					suit = "Magma Veins",
					hat = "Antlers",
					shoulders = "Fur Trim",
					hands = "Talon Gloves",
					feet = "Fur Boots",
					back = "Tattered Cape",
					eyes = "Toxic Glow",
					face = "Fangs",
					visage = "ROAR", -- Roblox catalog face (picked for the character, 2026-11-19)
				},
				hairless = true, -- no catalog hair: a bark and vine creature
				tints = { back = { 30, 6, 0 }, hat = { 16, 29, 0 } }, -- a leafy cape, branch horns
				mats = {},
			},
		},
		ai = "brute",
		hp = 3600,
		speed = 15,
		aggro = 100,
		attackRange = 10,
		slam = { radius = 10, windup = 0.8, every = 3 },
		coeff = 2.8,
		shockwave = { nth = 3, radius = 24, windup = 1.3, coeff = 2.5, height = 4 },
		charge = {
			min = 16,
			range = 45,
			every = 7,
			windup = 0.9,
			dist = 40,
			width = 5,
			coeff = 2.3,
			stun = 0.4,
			recover = 1.0, -- (2026-11-22) skids to a stop open after it: 1.5 s if it hit a wall
		},
		mitigation = 0.15,
		ccResist = 0.6,
		immune = { "knockup", "float" },
		fleeBelow = 0,
		radius = 5,
		elite = true,
		miniBoss = true,
		body = {
			build = "titan",
			gender = 1,
			height = 9.5,
			metal = { 255, 200, 90 }, -- no metal inside: the golden light it bursts into
			eye = { 140, 255, 90 },
			suit = { 50, 130, 60 },
			trim = { 255, 150, 40 },
		},
	},
	-- The Harvest King: the farmer himself in his thresher suit (a powered suit rigged from a combine harvester:
	-- a machine that sparks apart). The evil twin lobber's brain: he keeps his distance and lobs pumpkin bombs
	-- that leave a patch of thorny vines (the bomber's burning patch).
	HarvestKing = {
		typeId = 27,
		on = true,
		name = "The Harvest King",
		fake = {
			costumed = true,
			title = "Lord of the Fields",
			path = "Earth",
			look = {
				gender = 1,
				build = 3, -- Heavy: a big farmer in a bigger suit
				height = 4,
				skin = 4,
				hair = 19, -- silver
				colors = { 28, 30, 16 }, -- mustard, forest, brown
				pieces = {
					suit = "Overalls",
					hat = "Iron Crown",
					beard = "Styled Beard Blonde", -- a Roblox catalog beard (gap-villains, 2026-11-19)
					hands = "Work Gloves",
					feet = "Boots",
					shoulders = "Riveted Pads",
					back = "Field Coat",
					belt = "Rope Belt",
					visage = "Take Over the World", -- Roblox catalog face (picked for the character, 2026-11-19)
					hair = "Blonde Curly Celebrity Hair", -- Roblox catalog hair
				},
				tints = { hat = { 4, 28, 0 } }, -- the crown in wheat gold
				mats = { shoulders = "Metal" },
			},
		},
		ai = "bomber",
		hp = 2200,
		speed = 18,
		aggro = 100,
		attackRange = 60,
		keep = { min = 20, max = 45 },
		turnRate = 240,
		grenade = { every = 3, flight = 1, radius = 8, coeff = 1.2, spread = 3 },
		zone = { radius = 6, time = 3, tick = 0.5, coeff = 0.2 },
		coeff = 1,
		mitigation = 0.1,
		ccResist = 0.5,
		fleeBelow = 0,
		radius = 3.2,
		elite = true,
		miniBoss = true,
		body = {
			build = "heavy",
			gender = 1,
			height = 6.6,
			metal = { 150, 130, 90 },
			eye = { 255, 220, 80 },
			suit = { 200, 160, 50 },
			trim = { 40, 100, 50 },
		},
	},
	-- The Salt Dogs (nate's lore, build plan step 11: the Coast chain, Captain Brine's crew): old diving robots
	-- Brine salvaged off the sea floor and patched up as pirate deckhands, with a steel hook for a hand and a red
	-- bandana round the dome. They board in a rush, leap in and swipe; they burst into sparks, bolts and a
	-- splash of sea water like any robot. Side quest only: never in the ambient mix or the open-world swaps.
	-- The three uniform versions are the crew's ranks (Config.NpcLooks: Grunt a striped deckhand, Veteran a
	-- gunner's navy coat, Elite the bosun's red coat), each with the crew's red neckerchief or the striped jersey.
	-- PLACEHOLDER ART: the hook and bandana are plain parts (the bandana breaks off with the head's shell).
	SaltDog = {
		typeId = 28,
		on = true,
		name = "Salt Dog",
		ai = "swarm",
		hp = 90,
		speed = 21,
		aggro = 85,
		attackRange = 4.5,
		lunge = { range = 16, speed = 55, time = 0.35, every = 4 }, -- a boarding leap
		bite = { every = 1.0 }, -- a hook swipe
		coeff = 0.3,
		attackWeight = 0.5, -- two deckhands count as one robot for the 6-on-one-hero cap
		fleeBelow = 0,
		radius = 2.2,
		body = {
			build = "normal",
			height = 5.2,
			metal = { 140, 95, 65 }, -- rusty diving-robot brass
			eye = { 120, 230, 255 },
			suit = { 40, 60, 110 },
			trim = { 230, 60, 50 },
			hook = true,
		},
	},
	-- Captain Brine (the Coast chain's finale, boss-lite: Config.SideQuests.finale): a powered pirate, a salvage
	-- diver whose Spark moves the tide, fighting in his powered brass diving rig (the machine-enemy rule, like
	-- the Gala Heist's costumed villains: fake.costumed, so no face crack and no FAKE plate; the coat tears off
	-- the rig over the last half of his health). The brute brain on Bulwark's attack numbers (the fakes' damage
	-- band): his anchor slam with a warning ring, every 3rd slam a tide wave, and a charge riding a wave down a
	-- lane. Never in the ambient mix or the swaps. PLACEHOLDER ART: the anchor he swings is plain parts.
	CaptainBrine = {
		typeId = 29,
		on = true,
		name = "Captain Brine",
		fake = {
			costumed = true,
			title = "Captain of the Salt Dogs",
			path = "Tide",
			look = {
				gender = 1,
				build = 3, -- Heavy: the diving rig
				height = 4,
				skin = 3,
				hair = 40, -- sea-salt white
				colors = { 32, 27, 38 }, -- deep teal, bronze, maroon
				pieces = {
					suit = "Plated Suit",
					back = "Duster Coat",
					hat = "Wide Brim",
					head = "Eye Patch",
					beard = "Styled Beard Blonde", -- a Roblox catalog beard (gap-villains, 2026-11-19)
					hands = "Armored Gauntlets",
					feet = "Armored Boots",
					shoulders = "Epaulettes",
					emblem = "Cross",
					visage = "Bad Dog", -- Roblox catalog face (picked for the character, 2026-11-19)
					hair = "Blonde Action Ponytail", -- Roblox catalog hair
				},
				tints = { back = { 38, 27, 0 } }, -- a maroon coat with bronze trim
				mats = { suit = "Metal" },
			},
		},
		ai = "brute",
		mob = "leap", -- (gaps129) its pick on the duel brain: bounds in and pounds
		hp = 2200,
		speed = 15,
		aggro = 100,
		attackRange = 10, -- starts the anchor slam this close
		slam = { radius = 10, windup = 0.8, every = 3 },
		coeff = 2.8,
		-- every 3rd slam is a tide wave instead: a wide ring (1.3 s warning) that misses heroes 4+ studs up
		shockwave = { nth = 3, radius = 24, windup = 1.3, coeff = 2.5, height = 4 },
		-- a hero 16 to 45 studs off: a lane shows for 0.9 s, then he rides a wave 40 studs down it
		charge = {
			min = 16,
			range = 45,
			every = 7,
			windup = 0.9,
			dist = 40,
			width = 5,
			coeff = 2.3,
			stun = 0.4,
			recover = 1.0, -- (2026-11-22) skids to a stop open after it: 1.5 s if it hit a wall
		},
		mitigation = 0.15,
		ccResist = 0.6,
		immune = { "knockup", "float" },
		fleeBelow = 0,
		radius = 4,
		elite = true,
		miniBoss = true,
		body = {
			build = "heavy",
			gender = 1,
			height = 7.5,
			metal = { 180, 130, 70 },
			eye = { 120, 230, 255 },
			suit = { 20, 110, 120 },
			trim = { 180, 120, 40 },
			anchor = true,
		},
	},
	-- The evil twin: a fake that beat a real hero and copies them: it wears that player's exact look (their
	-- LookCodec record) and fights with moves from their own power path (twin.paths: each path's fighting
	-- style; twin.styles the brain and moves it takes). EnemyService.spawnTwin(player, pos, level) makes one
	-- for story missions (step 5) and a rare world event (step 9); its plate reads the player's hero name until
	-- it is unmasked. Spawned plainly (Dev, tests) it fights as twin.default with a default hero look.
	EvilTwin = {
		typeId = 22,
		on = true,
		name = "Evil Twin", -- never shown before it is unmasked: its plate reads the hero it copies
		fake = { title = "", path = "Volt" },
		twin = {
			default = "Volt",
			paths = {
				Volt = "blaster",
				Frost = "blaster",
				Fire = "blaster",
				Tide = "blaster",
				Earth = "lobber",
				Blade = "duelist",
				Gunslinger = "gunner",
				Gadgeteer = "lobber",
				Shadow = "striker",
				Titan = "smasher",
				Martial = "smasher",
				Juggernaut = "smasher",
				Colossus = "smasher",
				Beast = "smasher",
				Pulse = "blaster", -- Space (2026-11-21): star shards at range
				Mind = "blaster",
				Spirit = "striker", -- Soul (2026-11-21): phantom palms up close, cloaked like a soul out of its body
				Light = "blaster",
				Nature = "lobber",
				Time = "blaster", -- 2026-11-21: clock-hand darts at range
				Dark = "lobber", -- 2026-11-21: ink spikes lobbed out of the ground at range
				Sound = "blaster", -- 2026-11-21: sonic claps at range
				Morph = "striker", -- 2026-11-21: it prowls in close and lashes, like the Prowler
				Reality = "blaster", -- 2026-11-21: comic panels popping at range
				Magnet = "lobber", -- 2026-11-21: it hurls scrap metal in arcs
				Energy = "blaster", -- 2026-11-21: magenta plasma bolts at range
				Gale = "blaster", -- 2026-11-23: darts of packed air at range
				Mimic = "striker", -- 2026-11-21: it closes in and jabs with stretching quicksilver fists
			},
			-- Parity (nate: "Evil twin should have same mobility, power, weapon? Appearance, everything"; missions
			-- lane sweep 2026-11-22, Everything Left 695). EnemyService.spawnTwin reads the hero's own pick, held
			-- weapon and look, and FakeRules.twinCfg folds them in (a plain spawn, with none, fights as before):
			-- * weapons: a hero fighting with a weapon (key 2) gets a twin fighting with that weapon's family's
			--   brain instead of its path's; every device draws the same weapon in its hand (WeaponKit)
			weapons = {
				fists = "smasher",
				one = "duelist",
				two = "smasher",
				dual = "duelist",
				shield = "smasher",
				ranged = "gunner",
				exotic = "duelist",
			},
			-- * grounded: a twin whose hero cannot fly never flies; the blaster brain becomes this one on foot
			grounded = "gunner",
			-- * mobility: what each pick adds to a ground brain (a flying hero's blaster twin already flies).
			--   speedMult on its run; travel, its gap closer: it winds up `wind` s where a ring (or a lane, rush)
			--   shows where it lands, travels `air` s along an arc `arc` studs high (rush: along the ground, up to
			--   the first wall), and lands within `radius` of the spot with a hit of `coeff` (a grounded hero
			--   only; jump or fly to clear it), then stands open `recover` s (a stun: the counter-punch window).
			--   short: it lands this far before its hero (0: on the spot). min/max: the hero's distance it goes
			--   for; climb: the most it rises to a roof. dodge: after a hit, at most every `every` s, a sidestep of
			--   `dist` studs (a flip or a blur), never through a wall.
			mobility = {
				flight = {
					speedMult = 1.1,
					travel = {
						kind = "swoop",
						wind = 0.55,
						air = 1.0,
						arc = 26,
						radius = 7,
						coeff = 1.3,
						recover = 0.8,
						short = 0,
						min = 26,
						max = 110,
						climb = 80,
						every = 7,
					},
				},
				speed = {
					speedMult = 1.4,
					travel = {
						kind = "rush",
						wind = 0.6,
						air = 0.3,
						arc = 0,
						radius = 4, -- the lane's half width
						coeff = 1.2,
						stun = 0.3,
						recover = 0.7,
						short = 0,
						min = 18,
						max = 70,
						climb = 3,
						every = 6,
					},
					dodge = { every = 4, dist = 10 },
				},
				leap = {
					speedMult = 1,
					travel = {
						kind = "leap",
						wind = 0.65,
						air = 1.0,
						arc = 30,
						radius = 9,
						coeff = 1.6,
						recover = 0.9,
						short = 0,
						min = 24,
						max = 120,
						climb = 90,
						every = 6,
					},
				},
				acrobat = {
					speedMult = 1.1,
					travel = {
						kind = "flip",
						wind = 0.4,
						air = 0.7,
						arc = 12,
						radius = 5,
						coeff = 1.0,
						recover = 0.5,
						short = 6,
						min = 16,
						max = 60,
						climb = 40,
						every = 5,
					},
					dodge = { every = 3.5, dist = 9 },
				},
				swing = {
					speedMult = 1.05,
					travel = {
						kind = "swing",
						wind = 0.5,
						air = 0.9,
						arc = 20,
						radius = 6,
						coeff = 1.3,
						recover = 0.6,
						short = 4,
						min = 22,
						max = 100,
						climb = 70,
						every = 6,
					},
				},
			},
			-- each style's fields go over the ones below (the blaster's are the base)
			styles = {
				blaster = {},
				gunner = {
					ai = "sniper",
					flies = false,
					speed = 22,
					aggro = 120,
					attackRange = 100,
					keep = { min = 14, max = 60 }, -- lets a hero close in (2026-11-22: no endless backing off)
					turnRate = 360,
					aim = { time = 0.7, lock = 0.25, every = 1.7 },
					fire = { shotSpeed = 210, shotRadius = 3, coeff = 2.1 },
					dash = { dist = 12, every = 2, plant = 0.7 },
					coeff = 0.8,
				},
				lobber = {
					ai = "bomber",
					flies = false,
					speed = 18,
					aggro = 100,
					attackRange = 60,
					keep = { min = 20, max = 45 },
					turnRate = 240,
					grenade = { every = 3, flight = 1, radius = 8, coeff = 1.2, spread = 3 },
					zone = { radius = 6, time = 3, tick = 0.5, coeff = 0.2 },
					coeff = 1,
				},
				striker = {
					ai = "sneak",
					flies = false,
					speed = 30,
					aggro = 110,
					attackRange = 6,
					cloak = { time = 2.5, every = 7 },
					stab = { cooldown = 2, backCoeff = 1.4, frontCoeff = 1, behindAngle = 70 },
					coeff = 1,
				},
				duelist = {
					ai = "sneak",
					flies = false,
					speed = 30,
					aggro = 110,
					attackRange = 6,
					cloak = false, -- a sword fighter walks straight in
					stab = { cooldown = 1.5, backCoeff = 1.1, frontCoeff = 1.1, behindAngle = 70 },
					coeff = 1,
				},
				smasher = {
					ai = "brute",
					flies = false,
					speed = 20,
					aggro = 100,
					attackRange = 9,
					slam = { radius = 9, windup = 0.8, every = 3 },
					coeff = 2.8,
					shockwave = { nth = 3, radius = 20, windup = 1.2, coeff = 2.5, height = 4 },
					charge = {
						min = 14,
						range = 40,
						every = 8,
						windup = 0.9,
						dist = 36,
						width = 5,
						coeff = 2.3,
						stun = 0.4,
						recover = 1.0, -- (2026-11-22) skids to a stop open after it: 1.5 s if it hit a wall
					},
					mitigation = 0.1,
				},
			},
		},
		ai = "flyer",
		hp = 2800,
		flies = true,
		speed = 32,
		hover = { min = 14, max = 34 },
		aggro = 110,
		attackRange = 60,
		orbit = { min = 24, max = 40 },
		burst = { shots = 3, gap = 0.2, every = 2.6 },
		coeff = 0.6,
		shotSpeed = 120,
		shotRadius = 3.5,
		shotStyle = 4,
		fleeBelow = 0,
		fleeTime = 0,
		mitigation = 0.05,
		ccResist = 0.4,
		radius = 2.6,
		elite = true,
		miniBoss = true,
		body = {
			build = "normal",
			height = 5.3,
			metal = { 120, 120, 135 },
			eye = { 255, 60, 60 },
			suit = { 40, 110, 220 },
			trim = { 235, 60, 60 },
		},
	},
	-- shared by the fakes and the twin (Shared.FakeRules)
	fakes = {
		crack = 0.5, -- the face cracks (unmasked) once half its health is gone; the shell breaks off after that
		-- (polish pass 4) before that, this many hairline cracks run across its face as it is hurt (FakeRules.hairlines)
		hairlines = 3,
		word = "FAKE", -- the plate once unmasked, in red
		plateRange = 160, -- studs: its name plate shows this far, like a hero's
	},
	-- The look every robot shares (nate, 2026-11-16: "more humanoid, Terminator style ... look like a
	-- superhuman race but robotic internals that show as they take more damage"). Each robot is an original
	-- superhuman android soldier: a synthetic shell (uniform, cartoon skin, hair, chest mark) over a metal
	-- endoskeleton. The shell breaks off in clean panels with sparks as health drops (Shared.RobotDamage), in
	-- an order seeded by the robot's id so every device agrees: limbs first, then the belly and chest (the
	-- glowing core shows), the face last (a metal skull and glowing eyes). Machines only: under the shell is
	-- only metal, wires and light. PLACEHOLDER ART until the art pass (meshes, textures).
	look = {
		stripBy = 0.85, -- the whole shell is gone once 85% of health is lost
		spread = 1.5, -- seeded noise on the tiers below, so robots break differently
		sparksBelow = 0.35, -- the exposed core sparks under 35% health
		chipRange = 160, -- chips and sparks fly only for robots this close to the camera
		-- robots this close to the camera pose every frame; farther ones every poseEvery frames (per preset since
		-- the perf pass: Config.Presets enemyPoseNear and enemyPoseEvery; these are the fallback)
		poseNear = 120,
		poseEvery = 3,
		-- the ground walk (quality pass 2026-11-18, nate: "the enemies dont move properly"): robots on foot play
		-- Roblox's own R15 idle, walk and run (made by Roblox, free in every experience; the clips Roblox's default
		-- Animate gives every hero), blended by speed so the feet keep pace (Shared.LocoMath, Controllers.NpcLoco).
		-- Aimed rifles, shield arms, crouches and the jaw and cape go on top; flyers, sentries, lunges, coils and
		-- tumbles keep their code poses. Past `near` studs (per preset: Config.Presets enemyAnimNear) the cheaper
		-- code walk plays, its stride matched to the speed too (LocoMath.phaseRate).
		loco = {
			on = true,
			idle = "rbxassetid://507766388",
			walk = "rbxassetid://913402848",
			run = "rbxassetid://913376220",
			still = 0.75, -- studs/s (per heightScale): slower is standing
			walkAt = 6.4, -- the walk clip's own speed (Animate: 0.5 of 16 studs/s after its 1.25 root motion fix)
			runAt = 12.8, -- the run clip's own speed
			refLeg = 2, -- the standard R15 leg (Config.HeroRig at scale 1: soles to hips)
			minWarp = 0.4,
			maxWarp = 2.8, -- a Swarmer at 30 studs/s plays its run this fast at most
			fade = 0.2,
			near = 150,
		},
		endo = { 168, 172, 182 }, -- endoskeleton chrome, tinted toward each robot's metal
		-- every robot is on the blocky R15 rig (nate, 2026-11-16: "literally everyone should be r15"): its
		-- build uses the creator's body build with this index (Config.Creator.body.builds) for its proportions
		builds = { slim = 1, normal = 2, heavy = 3, titan = 4 },
		-- break tiers, by R15 part (the shell) plus the hair and cape: lower goes earlier
		tiers = {
			LeftUpperArm = 1,
			RightUpperArm = 1,
			LeftLowerArm = 1,
			RightLowerArm = 1,
			LeftUpperLeg = 1,
			RightUpperLeg = 1,
			LeftLowerLeg = 1,
			RightLowerLeg = 1,
			LeftHand = 1.3,
			RightHand = 1.3,
			LeftFoot = 1.3,
			RightFoot = 1.3,
			LowerTorso = 1.5,
			Cape = 1.5,
			UpperTorso = 2,
			Hair = 3,
			Head = 3.5,
		},
		-- cartoon synthetic skin tones and hair colours, picked per robot from its id
		skins = {
			{ 255, 214, 170 },
			{ 240, 190, 150 },
			{ 224, 172, 130 },
			{ 198, 140, 96 },
			{ 141, 95, 64 },
			{ 92, 62, 44 },
		},
		hair = { { 30, 26, 24 }, { 70, 46, 30 }, { 160, 120, 60 }, { 225, 225, 230 }, { 120, 40, 40 } },
		-- human eyes until the robot turns (nate, 2026-11-17: "make the eyes look human before turning"): white
		-- eyes with an iris picked per robot; once it winds up an attack or its shell starts breaking, the eyes go
		-- dark and the irises glow in the robot's eye colour (red on a windup)
		irises = { { 70, 45, 30 }, { 50, 90, 140 }, { 70, 110, 70 }, { 110, 80, 50 }, { 40, 40, 45 } },
		sclera = { 242, 240, 234 },
		turnedSclera = { 22, 22, 28 },
	},
	caps = {
		perServer = 90,
		attackingOneHero = 2, -- (2026-12-16, nate: the Storm-style fight) was 6: robots take turns, the rest circle at waitRing
		waitRing = 16, -- (polish pass 2026-11-23) a robot past the cap circles the fight this far out (EnemySim waitTurn)
		aiTicksPerFrame = 40,
		-- (polish pass 5, playing together) robots spread their attention over a party: a hero already fought by n
		-- robots scores n * spread studs farther when a robot picks (EnemySim upkeepTarget), so two heroes side by side
		-- split a squad instead of one taking six while the other stands free
		spread = 9,
		-- and a chasing robot on a hero with `crowd`+ others on them moves to a hero with at least `gap` fewer within
		-- its sight and `slack` studs of its own, looked at every `every` s (never mid-attack, never a taunt or a twin)
		rebalance = { every = 2, crowd = 3, gap = 2, slack = 25 },
		-- a boss or mini boss turns to the hero hurting it most once their damage (fading over `fade` s) is `ratio`
		-- times its target's and at least `share` of its health, at most every `every` s
		bossAggro = { every = 4, fade = 8, ratio = 1.5, share = 0.03 },
		-- (polish pass 27) every other robot keeps the same fading tally of who hurts it and turns to a hero hurting it
		-- `ratio` times more than its target does (and at least `share` of its health), looked at every `every` s, never
		-- mid wind-up, never past a hero's attackingOneHero cap and never off a taunt: a robot no longer stands on one
		-- hero while another takes it apart. NATE TO TUNE
		hitTurn = { every = 1.5, ratio = 1.5, share = 0.06 },
		-- (polish pass 27) a taunt leaves its hero `tauntHold` times the top threat on the robot (or a boss), so it stays
		-- on the tank once the taunt ends until someone out-damages that by bossAggro.ratio. NATE TO TUNE
		tauntHold = 1.25,
		-- (polish pass 27) the leash: a robot chasing a hero more than `range` studs from where it came down, and not
		-- hurt for `hurt` s, lets go and walks home at its own speed (no refill: it keeps its damage), fighting again
		-- the moment it is hit; home is reached within `back` studs, and a robot that cannot get there in `give` s makes
		-- wherever it is its home. Twins (they hunt their own hero) and bosses never leash. NATE TO TUNE
		leash = { range = 220, hurt = 5, back = 25, give = 20 },
	},
	-- (polish pass 27) the floor every robot wind-up and tell is checked against (tests/polish_pass27_test.luau): a phone
	-- player's `react` s to see it and press, then moving out at the `run` speed (Config.Move.run.speed; `swim` under the
	-- sea) from where the robot stands to strike. Only the test reads it. NATE TO TUNE
	telegraph = { react = 0.45, run = 20, swim = 24 },
	-- (polish pass 27) a walking robot of a site's squad comes down within this many studs of the site's floor (SiteKit:
	-- never on a roof the ring crossed, never on the street under a rooftop site); the robots' own kerb step
	spawnStep = 2.5,
	-- (polish pass 27, weight) a robot's knockback by its build (EnemySim.knockWeight; Config.Combat.knock): the distance
	-- and arc of a hero's throw x this, so a Brute Bot or a Grappler flies short and heavy and a Swarmer far. Mini bosses
	-- keep Combat.knock.miniBoss; nothing a hero owns changes. NATE TO TUNE
	knockWeight = { small = 1.2, slim = 1, normal = 1, heavy = 0.75, titan = 0.6 },
	tickRate = 10, -- World.Tick (spec: Server lifecycle)
	-- M1/M2 stand-in for the incident spawner (M6): keep a few robots near every hero. The mix is weights.
	nearHero = { count = 4, radius = 150, minDistance = 60, respawn = 8 },
	mix = {
		SparkDrone = 5,
		BurglarBot = 3,
		SneakBot = 2,
		BruteBot = 1.5,
		Turret = 1,
		NullSentinel = 0.4,
		ShieldBearer = 0.8,
		Captain = 0.3,
		Sniper = 0.6,
		Bomber = 0.7,
		MedicUnit = 0.5,
		Swarmer = 0.5,
		Mimic = 0.4,
		Interceptor = 0.8,
		Grappler = 0.6,
	},
	-- Variety in open-world fights (incidents, contracts, events, side quests; SiteKit.squad through
	-- Shared.EnemyVariety): each robot of a squad may be swapped for one of the new types once the fight's
	-- level reaches the type's `level`, at `chance`, at most `max` of that type, only in squads of `minSquad`
	-- or more. Story missions and the opening keep their set robots. on = false turns all swaps off.
	variety = {
		on = true,
		swaps = {
			{
				kind = "Swarmer",
				from = { "SneakBot", "BurglarBot" },
				chance = 0.15,
				max = 1,
				level = 3,
				minSquad = 2,
			},
			{
				kind = "ShieldBearer",
				from = { "BurglarBot", "BruteBot", "SparkDrone" },
				chance = 0.2,
				max = 1,
				level = 4,
				minSquad = 3,
			},
			{ kind = "Interceptor", from = { "SparkDrone" }, chance = 0.3, max = 2, level = 4, minSquad = 2 },
			{
				kind = "Bomber",
				from = { "BruteBot", "BurglarBot" },
				chance = 0.2,
				max = 1,
				level = 5,
				minSquad = 3,
			},
			{
				kind = "Sniper",
				from = { "SparkDrone", "BurglarBot", "Turret" },
				chance = 0.15,
				max = 1,
				level = 6,
				minSquad = 3,
			},
			{
				kind = "MedicUnit",
				from = { "BurglarBot", "SneakBot", "SparkDrone" },
				chance = 0.2,
				max = 1,
				level = 6,
				minSquad = 3,
			},
			{
				kind = "Grappler",
				from = { "BruteBot", "BurglarBot" },
				chance = 0.18,
				max = 1,
				level = 7,
				minSquad = 3,
			},
			{
				kind = "Captain",
				from = { "BurglarBot", "SparkDrone", "SneakBot" },
				chance = 0.25,
				max = 1,
				level = 8,
				minSquad = 4,
			},
			{
				kind = "Mimic",
				from = { "SneakBot", "BurglarBot" },
				chance = 0.12,
				max = 1,
				level = 9,
				minSquad = 3,
			},
			-- (polish pass 4) the Warden (the shielded guard) came only in side quests: the open world never had one, though
			-- the Iron Curfew plot asks for Wardens (Config.Plots robots). From level 10 a big squad may bring one.
			{
				kind = "NullSentinel",
				from = { "BruteBot", "BurglarBot" },
				chance = 0.15,
				max = 1,
				level = 10,
				minSquad = 4,
			},
		},
	},
	-- reach: added to a melee radius to cover the hero's body. tell (missions lane 2026-11-23, EL 839): a plain strike
	-- (a Sneak Bot's stab, a Swarmer's bite, a Mimic's or a Grappler's punch) shows its wind-up `tell` s before it
	-- lands (the robot's arm comes back, its eyes glint) and lands only on a hero still within its reach + `slack`
	melee = { reach = 2, tell = 0.3, slack = 2.5 },
	-- the flinch (polish pass 2026-11-23; nate's playtest: "robots not reacting to damage"): a hit dealing at least
	-- `minShare` of a plain robot's health makes it reel for `time` s (no step, no new attack, a strike on its way is
	-- cut), at most once each `every` s so a robot still fights back between your combos. Bosses, mini bosses, the
	-- famous fakes, twins and planted sentries never flinch (EnemySim.flinches).
	flinch = { time = 0.25, every = 0.8, minShare = 0.04 },
	-- (2026-12-18, nate: "i want our ai to be like real players") the robots' squad brain round each type's own
	-- (Shared.SquadSim): plain robots only (never a boss, an enemy hero, a fake, a sentry or a story-scripted one)
	-- * nav: round a building it keeps to the side it took for keepSide s (the other side after flip s going nowhere)
	-- * idle: with a hero to fight, standing still (no move, no attack) over `after` s it steps round its hero for
	--   `step` s (`arc`: how fast round, studs/s of arc per stud of speed); a ranged one that can't see its hero for
	--   `blind` s moves round till it can
	-- * flank: robots on one hero within `within` studs keep `spread` degrees apart round it (moving at `speed` of theirs)
	-- * react: a hit more than `behind` degrees off its front turns it; a ranged robot sidesteps (`dodge` chance, for
	--   dodgeTime s at dodgeSpeed of its speed, once each `every` s)
	-- * cover: a ranged robot that lost `hurt` of its health within react.window s looks for a spot the hero can't
	--   see (rings of `around` spots at these radii), runs there (cover.speed of its speed, `run` s at most) and holds
	--   `hold` s, at most once each `every` s
	-- * aim: a shot at its hero aims where the hero was `react` s ago (level 1 .. atLevel), leading by `lead` of its
	--   motion, within `spread` degrees; inside `close` studs the reaction is closeReact of that
	brain = {
		on = true,
		scan = 0.8, -- how often a robot looks round (sight lines, mates): seconds
		nav = { keepSide = 1.2, flip = 0.7 },
		idle = { after = 1.4, step = 0.8, arc = 6, blind = 1.0 },
		flank = { spread = 60, within = 40, speed = 1 },
		react = { behind = 110, dodge = 0.35, dodgeTime = 0.3, dodgeSpeed = 1.8, every = 2.5, window = 2 },
		cover = {
			hurt = 0.18,
			rings = { 6, 11, 16 },
			around = 12,
			speed = 1.3,
			run = 2.2,
			hold = 1.4,
			every = 7,
		},
		aim = {
			react = { 0.34, 0.2 },
			lead = { 0.35, 0.7 },
			spread = { 3, 1.2 },
			atLevel = 40,
			close = 14,
			closeReact = 0.55,
		},
	},
}
