-- Brawl: the interactive fighting pass (nate's Duet Overhaul Doc 3D, 3E and the combat half of 3H, 2026-12-25: "there
-- should be more fun/interactive stuff", robot dismemberment "since they're robots", throwing your weapon, ragdolls).
-- Pure data; the rules are Shared.LimbRules, LimbSim, GetUp, Ragdoll, FinisherRules, PowerClash, AirCombo,
-- WeaponThrow, GrabMoves, TeamThrow, CrowdMood and GrowthRules, the server BrawlService and its neighbours, the
-- device BrawlClient and Fx.BrawlFx. Every number is a starting value. NATE TO TUNE. No blood ever: metal, wires, sparks.
return {
	-- 1. Dismemberment: a strong hit that does not finish a robot may take a limb. `chance` by the hit's knock kind
	-- (Shared.KnockRules.kind); a hit must do minShare of its max health; elites keep their legs and head until eliteBelow
	-- of health; mini-bosses, bosses, famous fakes, twins, creatures, pack robots and enemy heroes never lose a limb
	-- (their scripts own their moves). `weights`: which limb goes. both: the kinds that take both legs at the hips
	limbs = {
		chance = {
			field = 0,
			jab = 0.03,
			strike = 0.22,
			heavy = 0.5,
			charged = 0.85,
			super = 0.9,
			swing = 0.55,
			thrown = 0.6,
		},
		finisherHit = 0.35, -- a combo's last hit (a jab that shoves)
		minShare = 0.12,
		every = 0.6, -- one limb at most this often from one robot (seconds)
		max = 3, -- limbs one robot can lose before it goes down
		eliteBelow = 0.4,
		weights = { armL = 3, armR = 3, legs = 2.4, head = 1.6 },
		both = { charged = true, super = true, thrown = true, swing = true },
		-- what is left of a robot (always a little weaker than a whole one: tests/overhaul_fight_test)
		arm = { damage = 0.8 }, -- one arm gone: it fires or swings with the other
		armless = { damage = 0.6, reach = 5, speed = 1.0, every = 1.7, coeff = 0.6 }, -- both gone: it runs in and kicks
		leg = { speed = 0.5, damage = 0.9 }, -- one leg gone: it hops on the other
		crawl = { speed = 6, reach = 5.5, every = 2.2, coeff = 0.4, root = 0.45 }, -- both gone: it drags itself in and grabs your ankle
		blind = {
			speed = 0.55, -- of its own speed, reeling
			turn = 1.1, -- seconds between the turns it takes
			seek = 0.45, -- how often a turn happens to be toward the noise (the nearest body)
			reach = 7,
			every = 1.6,
			coeff = 0.3, -- of its own hit, on a hero it happens to catch
			robotShare = 0.2, -- of another robot's max health when it catches that instead
			knock = 5,
		},
		-- a robot that lost its legs or its head is leaking out: share of its max health a second (credited to the hero who
		-- tore it), so a crippled robot always goes down on its own and never lies about for good
		leak = { legs = 0.035, head = 0.05, every = 0.5 },
		-- the device: the limb flies off as a piece (inside the debris budget), the stump shows a metal cap, cut wires and a
		-- spark spray for `spray` s, then drips a spark now and then
		piece = { life = 3.5, speed = { 26, 44 }, up = 26, near = 160 },
		stump = { wires = { low = 0, medium = 2, high = 3 }, spray = 0.7, drip = 1.4 },
		-- the fake skin peels a piece with every hit as well as with health (Shared.RobotDamage.peel); `keep` pieces stay
		-- until its health takes them
		peel = { perHit = 1, keep = 3 },
	},

	-- 3. Rip and use: a staggered robot in reach may have an arm torn off (hold Grab, or the second prompt), leaving it in your
	-- hands: a club for `swings` swings, or a gunner's arm cannon for `shots` shots, then it is thrown. self: what losing
	-- it does to the robot (share of its max health), stun: how long it reels
	rip = {
		reach = 9,
		hold = 0.35, -- seconds Grab is held for a rip (a tap grabs the whole robot)
		self = 0.22,
		stun = 1.4,
		gunners = { flyer = true, sniper = true, captain = true, sentry = true, thief = true, bomber = true },
		club = { swings = 5, coeff = 1.5, arc = 200, radius = 9, gap = 0.38 },
		gun = { shots = 6, coeff = 1.1, range = 110, gap = 0.22, radius = 2.5 },
		life = 14, -- seconds a torn arm lasts in the hands before its last spark goes
	},

	-- 6. The city as a weapon. A pole (a lamp post, a street sign) swings: `pole` is its own swing, wide and slow, with a wall it
	-- meets broken by its struct. Everything else carried stays throw only (nate, 2026-12-19). drops: a billboard or a
	-- roof sign whose supports are broken comes down on what is under it
	pole = {
		swings = 6,
		coeff = 1.7,
		arc = 260,
		radius = 14,
		gap = 0.6,
		time = 0.42, -- seconds the arc takes; the hits land at `hitAt` of it
		hitAt = 0.45,
		struct = 1100,
		kinds = { lampPost = true, sign = true },
	},
	drop = {
		coeff = 3.2,
		radius = 13,
		time = 0.9, -- it creaks and tips this long (a shadow grows on the ground), then lands
		struct = 1100,
		knock = "charged",
		reach = 16, -- a blast this close to a sign's supports breaks them
		minDamage = 400, -- and this strong
		respawn = 75,
		max = 40, -- signs the server tracks
	},

	-- 5. Grab anyone: what else a held robot can do
	grab = {
		-- flying along a wall with a robot in your hands grinds it down the face: automatic, `every` s while within `reach` studs of
		-- a wall and faster than minSpeed
		drag = { reach = 7, minSpeed = 22, every = 0.18, self = 0.05, struct = 320, radius = 4, max = 14 },
		-- a car within reach: the prompt slams the robot into it (the car folds and flips, the robots round it are hit)
		car = { reach = 13, self = 0.6, coeff = 1.6, radius = 10, stun = 1.6 },
		-- thrown at a wall this close, it goes through the window: glass, and the throw carries further inside
		window = { reach = 34, carry = 1.35, self = 0.2 },
	},

	-- 4. Weapon throw: your held weapon flies, sticks in or bounces, and comes back (WEAPON held, or THROW in the phone's MOVES
	-- wheel). styles by family; `back` is the flight home. While it is out you fight with your fists.
	weapon = {
		cooldown = 6,
		stay = 4, -- seconds it stays stuck before it comes back by itself; the prompt calls it sooner
		speed = 130,
		back = 170,
		catch = 5,
		hold = 0.35, -- seconds the weapon key (2, L3 on a pad) is held to throw
		backCoeff = 0.6, -- of the throw's hit, on what it passes on the way home
		styles = {
			-- pierce: robots it goes through before it stops; bounces: how many more robots it jumps to
			fists = {
				kind = "bounce",
				coeff = 1.5,
				range = 70,
				radius = 4,
				pierce = 0,
				bounces = 1,
				spin = 1,
			}, -- a gauntlet flies off the fist
			one = { kind = "stick", coeff = 1.9, range = 90, radius = 3.5, pierce = 0, bounces = 0, spin = 2 },
			two = {
				kind = "stick",
				coeff = 2.8,
				range = 70,
				radius = 5.5,
				pierce = 2,
				bounces = 0,
				spin = 1.2,
				struct = 900,
			},
			dual = {
				kind = "stick",
				coeff = 1.1,
				range = 85,
				radius = 3,
				pierce = 0,
				bounces = 1,
				spin = 3,
				count = 2,
			},
			shield = {
				kind = "bounce",
				coeff = 1.6,
				range = 95,
				radius = 4,
				pierce = 0,
				bounces = 3,
				spin = 3,
			},
			ranged = {
				kind = "bounce",
				coeff = 1.4,
				range = 80,
				radius = 4,
				pierce = 0,
				bounces = 1,
				spin = 2,
				burst = 7,
			}, -- it overloads where it lands
			exotic = {
				kind = "curve",
				coeff = 1.5,
				range = 90,
				radius = 4,
				pierce = 4,
				bounces = 0,
				spin = 4,
			},
		},
		order = { "fists", "one", "two", "dual", "shield", "ranged", "exotic" },
		bounceReach = 26,
		stuckStun = 0.9, -- a robot with your weapon stuck in it reels
		pvpCoeff = 0.7, -- on a flagged player: one hit, never a bounce or a stick
	},

	-- 7. Finishers by surroundings: an elite or strong robot under `below` of its health (or any stunned strong robot under it),
	-- in reach: the prompt's finisher depends on what is next to it. time: the scene's length on the server; hitAt: when
	-- the blow lands; you are safe until it ends plus `after`. Nobody else is held still.
	finish = {
		below = 0.2,
		strongHp = 300, -- base health (Config.Enemies hp) from which a plain robot counts as strong
		reach = 11,
		airReach = 22,
		every = 1.5,
		after = 0.35,
		meter = 1, -- counts as this many kills for the Awakening meter on top
		order = { "air", "lamp", "car", "wall", "ledge", "open" },
		kinds = {
			air = {
				time = 1.15,
				hitAt = 0.62,
				name = "METEOR FINISH",
				radius = 14,
				coeff = 1.4,
				struct = 1300,
			},
			lamp = {
				time = 1.1,
				hitAt = 0.55,
				name = "LIGHTS OUT",
				radius = 12,
				coeff = 1.2,
				struct = 700,
				near = 12,
			},
			car = {
				time = 1.15,
				hitAt = 0.6,
				name = "ROAD KILL",
				radius = 12,
				coeff = 1.2,
				struct = 600,
				near = 13,
			},
			wall = {
				time = 1.0,
				hitAt = 0.5,
				name = "THROUGH THE WALL",
				radius = 8,
				coeff = 1.0,
				struct = 2200,
				near = 11,
			},
			ledge = {
				time = 1.0,
				hitAt = 0.55,
				name = "LONG WAY DOWN",
				radius = 9,
				coeff = 1.0,
				near = 9,
				drop = 14,
			},
			open = { time = 1.05, hitAt = 0.55, name = "TORN APART", radius = 9, coeff = 1.0, struct = 700 },
		},
		camera = { fov = 52, dist = 13, height = 3.2, side = 7, slow = 0.35, slowTime = 0.35 },
	},

	-- 8. Power clash: two big attacks that meet lock both fighters. Both mash ATTACK (or hold it: the counter fills at the hold
	-- rate; Settings > Accessibility). A press counts at most `rate` a second, so a macro gains nothing over a thumb. The
	-- loser goes through a building.
	clash = {
		window = 0.35, -- seconds two heavy attacks at each other count as meeting
		reach = 24,
		pairCooldown = 25, -- the same two fighters
		cooldown = 12, -- one fighter
		time = 3.2,
		lead = 6, -- pushes ahead that win it at once
		rate = 8, -- counted presses a second, the most
		hold = 6.5, -- what holding is worth a second
		-- robots and enemy heroes push at a level-fair rate with a wobble: {base, by share of health lost}
		ai = { base = 5.2, hurt = -1.4, elite = 0.4, rival = 0.9, wobble = 1.2 },
		edge = 0.6, -- a dead heat inside this many pushes throws both back
		win = { damage = 0.18, bossDamage = 0.05, dist = 95, lift = 9, speed = 105, stun = 1.4 },
		lose = { damage = 0.08, dist = 60, time = 0.55 },
		heavyFrom = 2.2, -- a hit this heavy (its coefficient) can clash
	},

	-- 9. Air juggling: a robot you launched can be chased up (tap MOVE or the FOLLOW prompt), every hit keeps it up with less and
	-- less lift, and the last one (or DOWN, or the SPIKE prompt) drives it into the street with a crater
	air = {
		followReach = 60,
		followWindow = 1.4, -- seconds after the launch
		minUp = 5, -- studs over the ground it must be
		time = 0.28,
		stop = 4.5, -- studs short of it
		hang = 0.55, -- seconds a hit in the air holds you up
		maxHang = 3.4, -- in one air time
		lift = { 9, 7.5, 6, 4.5, 3, 2 }, -- each hit's pop
		every = 0.12,
		pop = 0.5, -- seconds each pop keeps it up, drifting `drift` studs
		drift = 4, -- (never under 4: EnemySim.launch takes anything shorter for a shove)
		spike = {
			coeff = 1.6,
			speed = 170,
			radius = 12,
			struct = 1500,
			share = 0.12,
			stun = 1.2,
			knock = "heavy",
		},
	},

	-- 10. Team throw: hold a friend (they said yes on their own prompt) and throw them like a missile
	team = {
		reach = 10,
		offer = 6, -- seconds an offer stands
		cooldown = 10,
		hold = 3.5, -- seconds you can hold them before they are set down
		range = 170,
		speed = 150,
		coeff = 5.0,
		pvp = false, -- never thrown at players
		radius = 13,
		struct = 2200,
		knock = "super",
		boost = 1.15, -- both fighters' share of the hit's credit
	},

	-- 11. People react to what this hero has done lately. score: each deed adds or takes, fading over `fade` s. film from the
	-- start, cheer at `cheer`, run at `fear` or under. Robots down near them are good; civilians' cars and buildings are bad
	crowd = {
		fade = 60,
		deeds = { kill = 1, finisher = 3, bossKill = 8, rescue = 6, wreck = -1.5, building = -4, pvp = -1 },
		cheer = 6,
		fear = -10,
		infamyFear = 3, -- an Infamy rank adds this much fear each
		fameCheer = 2,
		clamp = 24,
		watch = { 16, 52 }, -- studs: nearer than the first they step back, farther than the second they walk on
		runFrom = 34, -- a feared hero this close sends them running
		maxWatchers = 10, -- a hero
		time = 7,
		cooldown = 10,
		after = 5, -- seconds after the last blow a fight still draws a crowd
	},

	-- 12. Bigger scale and visible growth: a level 1 hero dents a car, a hero at `full` throws it through a building. The look
	-- and the reach of knocks and throws grow; damage does not change here, and PvP keeps its own caps
	growth = {
		full = 50,
		knock = { 0.72, 1.3 },
		throw = { 0.75, 1.35 },
		impact = { 0.8, 1.3 },
		wall = { 0.7, 1.7 }, -- the structure damage of a robot or a car you sent into a wall
		car = { dent = 8, flip = 20, wreck = 35 }, -- levels: under dent a heavy hit only rocks a car, from flip it flies, from wreck it goes through
		buildings = { 1, 1, 2, 3 }, -- buildings one super throw can carry a robot through, by quarter of the way to full
	},
	entrance = {
		minDrop = 45, -- studs fallen: an entrance
		full = 140,
		radius = { 14, 30 },
		bounce = { 2.5, 7 }, -- how high the cars round it bounce (studs)
		look = 60, -- robots this near turn and flinch
		flinch = 0.45,
		every = 5,
	},
	-- the camera follows someone you sent flying a long way, unless you move the camera or act
	follow = { minDist = 34, time = 1.1, blend = 0.18, gap = 5, turn = 0.5 },

	-- 14. Ragdoll. Heroes only when they are beaten (health 0), thrown by the blow that did it. Robots and people always get up
	ragdoll = {
		hero = {
			time = 1.7, -- a Downed hero lies this long, then kneels
			throw = { 26, 120 }, -- studs/s from a light last hit to one of `fullShare` of their health
			fullShare = 0.45,
			up = 0.45,
			spin = 7,
			boss = 130,
			friction = 0.9,
		},
		robot = { stiff = 42, damp = 6.5, max = 1.5 }, -- the code ragdoll's joints (radians)
		-- the get-up: up within `time` s of coming to rest, whatever it landed in; it looks `rings` out for a floor it can
		-- stand on, else goes back to the last good one it stood on, else home
		getUp = {
			time = 1.6,
			rings = { 2, 4, 7, 11, 16, 24, 36 },
			spokes = 12,
			stepUp = 2.5,
			deep = 9,
			fallMax = 6,
		},
	},

	-- 13. Power fantasy: the rank and file come apart in one or two real hits (a combo hit or a skill) and there are more
	-- of them. hp: a kind's health share (Shared.Formulas.enemyHealth); a squad row of `from` or more of them brings `more`
	-- of its number on top while the server has fewer than `room` robots out (EnemyVariety.crowd). How many attack one
	-- hero at once stays Config.Enemies.caps.attackingOneHero, so a crowd is more to break, not more to take. Elites,
	-- Brutes, shields, bosses and enemy heroes keep every point.
	fodder = {
		hp = {
			SparkDrone = 0.7,
			SneakBot = 0.62,
			BurglarBot = 0.55,
			Sniper = 0.55,
			MedicUnit = 0.6,
			Interceptor = 0.65,
			Diver = 0.7,
		},
		from = 2,
		more = 0.5,
		room = 64,
	},
}
