-- Movement kit (spec: Movement and combat rules > Movement kit). Studs and seconds. (tune)
-- Air moves use their own gravity (airGravity) so leaps feel floaty and comic-book, and so the client feel
-- and the server checks share one set of numbers.
return {
	run = { speed = 20, groundMax = 28 },
	-- the sprint for everyone (nate 2026-11-19 20:46Z: "everyone should get a sprint with shift, superspeed is just
	-- way faster"): hold Boost (Shift, LT; on touch the SPRINT button or the stick pushed to its edge) on the ground
	-- to run at `speed` (1.4x the run; caps.run 28 already covers it, so no server change), free of stamina.
	-- Super-speed keeps its own sprint (mobility.speed.sprint, 100 and up).
	sprint = { speed = 28, edge = 0.95, ease = 8 },
	airGravity = 120, -- studs/s^2 while leaping (Roblox default is 196.2)
	leap = {
		charge = 0.25, -- tap: the hero crouches this long, then launches
		apex = 40,
		range = 80,
		cooldown = 1.2,
		minCharge = 0.4, -- a released early leap still gets 40% of its height
		-- (polish pass 26) a Leap pressed on the ground while the leap is still cooling down is kept this long: held, it
		-- crouches the moment the leap is ready (it was dropped, so a quick second hop after a tapped one did nothing).
		-- NATE TO TUNE
		buffer = 0.3,
	},
	-- (polish pass 26) the light air control of a leap or fall with no pick's own steer (Flight off its flight,
	-- Super-speed off its running jump): the stick pushes `accel` studs/s^2 and never builds the flat speed past `max`
	-- (or the speed the leap already had: it only turns that). It had no cap: a fall from a 600-stud tower with the
	-- stick held built 95 studs/s of drift (120 from the sky's ceiling), faster than any pick's run. NATE TO TUNE
	air = { accel = 30, max = 28 },
	glide = {
		fall = 12, -- studs/s down
		forward = 50,
		cap = 60,
		turnRate = 150, -- degrees per second
		blend = 3, -- how fast velocity settles into the glide (per second)
	},
	flight = {
		cruise = 60,
		boost = 110,
		up = 40,
		down = 55,
		turnRate = 120, -- degrees per second at speed
		freeTurnBelow = 20, -- below this speed the hero turns instantly
		accel = 90, -- studs/s^2 toward cruise
		boostAccel = 160,
		decel = 80, -- when the stick is let go: slows to a hover
		autoLevel = 2.5, -- per second: vertical drift fades when no up/down input
		bankMax = 35, -- degrees of lean into turns (Client)
		pitchMax = 80, -- body tilts this far toward horizontal at full speed (Client)
	},
	-- nate (2026-11-19, gaps7 playtest: "Player should have like double the stamina"): the pool doubles 100 -> 200;
	-- drains and regens per second unchanged, so boost lasts ~14 s (was ~7) and a wall run twice as long
	stamina = {
		max = 200,
		boostDrain = 14,
		-- nate 2026-11-20 00:03Z ("stamina/boost should refill quicker"): regen 15 -> 40 on the ground (a full
		-- refill in 5 s, was 13) and 8 -> 20 in the air (10 s), after `regenDelay` s without a drain (boost, wall
		-- runs, the crawl's scurry), so boosting still costs something
		regenGround = 40,
		regenAir = 20, -- gliding or cruising
		regenDelay = 0.6,
		boostMin = 10, -- boost needs this much to start
		-- (polish pass 26) a Boost (or the Acrobat's scurry) held on after the bar ran dry starts again by itself only
		-- once it has refilled to `restart`; a fresh press still needs boostMin. Held at empty it flickered on and off
		-- every second (10 stamina of boost, out, 0.5 s of refill, again: the FOV, rumble, trail and whoosh pumping).
		-- NATE TO TUNE
		restart = 60,
	},
	-- spec: cloud layer at 500, ceiling 600; raised 2026-11-17 for the skyscrapers (nate: "taller buildings"):
	-- the Uptown landmark's spire tops out at 820, so the clouds sit at 880 and the ceiling at 960
	-- band (nate's playtest 2026-11-19, "can't jump in tunnel"): the ceiling only acts up to hard + band. The
	-- mission pockets and the prologue's subway sit at y 3,000 (Config.Story.pockets), far above the sky, under
	-- their own roofs: a ceiling that acted there flattened every Leap and pushed every flight down
	ceiling = { soft = 920, hard = 960, push = 60, band = 400 },
	fall = { terminal = 220 }, -- fastest legal fall (Roblox freefall from the ceiling)
	-- Server caps per style (spec column "Server check"); position checks allow cap x tolerance
	caps = {
		run = 28,
		glide = 60,
		flight = 125,
		cruise = 60, -- flight without boost
	},
	tolerance = 1.15,
	-- Touch flight (spec: Touch flight)
	touch = {
		autoAimAngle = 25,
		autoAimRange = 60,
		-- (polish pass 28) a long cast (the ranged weapons' shots and beams, 60 to 120 studs) auto-aims on touch out to
		-- its own range up to `autoAimFar`, past autoAimRange inside the narrower `autoAimFarAngle` (the Blaster Rifle's
		-- 80-stud shot found nothing past 60 on a phone, the mouse's 6 degrees reached it). NATE TO TUNE
		autoAimFar = 120,
		autoAimFarAngle = 12,
		markerFlySpeed = 75,
		markerClearance = 30,
		-- (polish pass 26) held travel buttons that turn the camera when the thumb drags on them (the skill buttons'
		-- aim drag, InputController.holdTouch): a boost, a glide or UP, a dive and a held swing line go where the
		-- player steers, not only where the camera already looked. NATE TO TUNE
		dragTurn = { Boost = true, Leap = true, Down = true, Fly = true },
	},
	-- Mobility (nate 2026-11-16): every hero picks one at creation, from level 1, swapped free in the creator
	-- at any safehouse or HQ. Everyone keeps the run, the leap above and the glide; the pick adds its own way
	-- of getting around. Each is tuned so crossing the 1,600-stud hub takes about 25 to 30 s. `cap` is the
	-- server's speed cap (MoveMath.speedCap); `swim` the underwater speed. Level upgrades in `up`. (tune)
	mobilityOrder = { "flight", "speed", "leap", "acrobat", "swing" },
	-- Travel momentum (the mobility rework, nate 2026-12-25: "The mobility might need a rework too with this change",
	-- "I think they could all be polished"; Shared.Momentum holds the rules): out of a fight, the longer a hero keeps
	-- travelling the way its pick does, the faster it goes, from today's speeds up to its `travel.top` (the same about
	-- 205 studs/s for every pick, so all five cross the city in about the same time: tests/overhaul_mobility_test.luau).
	-- A fight (the server's own word, HeroService: hit or cast in the last `fight` s) eases it all back to the control
	-- speeds above within about a second, so combat balance is untouched. The device moves with Momentum.config's copy
	-- of this table; the server's caps (MoveGuard) open to the full copy out of a fight and close `guard.grace` s after
	-- one starts, over `guard.fade` s, always behind the device, so an honest hero is never pulled back. (tune)
	momentum = {
		steps = 24, -- the speeds between control and travel come in this many small steps (cached config copies)
		from = 24, -- moving slower than this is not travelling
		ramp = 5, -- seconds of travelling to full speed (a pick's travel.rate scales it)
		hold = 0.9, -- a landing, a turn, a jump between lines or a bump this short keeps all of it
		fade = 1.6, -- then full speed bleeds off over this long: never a hard cut
		fightFade = 0.9, -- a fight takes it all back in this long
		fight = 3, -- seconds after the last hit taken or cast that count as a fight
		pvpFight = 6, -- the same for a hero flagged for PvP (no outrunning a fight you are in)
		guard = { grace = 1.4, fade = 1.3 },
		-- extra speed on top of the travel speed that a trick earns (a flyer's dive, a yanked line, a slingshot): at most
		-- `max`, bleeding off at `decay` studs/s a second
		surge = { max = 45, decay = 7 },
		glide = 0.75, -- everyone's glide at full speed, a share of the travel's top (it eases there, never a snap)
		-- the touch steering help (Shared.SteerHelp): fast on a phone with nobody turning the camera, a building close
		-- ahead at a slant turns the view gently toward the open side (`rate` degrees a second at most); square on to a
		-- wall (`square` of head-on) it leaves the hero alone: that is a smash, a climb or a wall run
		steer = {
			from = 55,
			look = 0.9, -- seconds of travel it looks ahead
			near = 40,
			far = 190,
			yaws = { 14, -14, 30, -30, 48, -48 },
			rate = 80,
			square = 0.93,
			every = 0.08,
			ease = 7,
		},
	},
	-- Mobility training (side-content, 2026-11-19; nate: "I dont see any mobility upgrades"): 5 ranks for each pick
	-- (each pick's `ranks` rows), trained in order from the POWERS screen's MOBILITY tab. Rank n opens at hero level
	-- levels[n] and costs costs[n] Credits (earned in play; never sold for Robux, and no rank is in the shop). Ranks
	-- are saved per hero and per pick (profile character mobRanks), so swapping picks keeps them. (tune)
	-- (polish pass 30) rank 5 at 40 -> 45: level 40 opened Mythic gear, Heroic, the level 40 trophy and rank 5 together,
	-- then nothing at all until the cap at 50 (about 45 hours of play with "NEXT LV 50"); rank 5 and its choice move are
	-- now the goal halfway through that band. NATE TO TUNE
	ranks = { levels = { 5, 12, 20, 30, 45 }, costs = { 150, 1800, 4000, 8000, 14000 } },
	-- The mobility upgrade rework (nate, 2026-11-20): ranks 1, 2 and 4 stay number bumps; ranks 3 and 5 (`choices`)
	-- also open a CHOICE of two new moves (each such row's `choice`). The hero picks one per rank once trained and
	-- swaps free at a safehouse or HQ (SafehouseService.canSwap); the picks are saved per hero and pick next to
	-- mobRanks (profile character mobMoves; Shared.MoveRanks.moveOf). Earned only, never sold; no move changes a stat.
	-- Each move's numbers are below (`moves`); every speed stays inside its pick's server cap (MoveRanks.check), and
	-- knocks and stuns on heroes go through PvpRules' compression.
	choices = { 3, 5 },
	-- the buttons' names in a move's `how` (the MOBILITY tab's cards; InputController's bindings): PC, gamepad and
	-- the touch buttons
	moveKeys = {
		-- Roll: Barrel Roll's input in words (Flight rank 5; the BOOST button reads ROLL on a phone while the stick
		-- is pushed sideways)
		mouse = { Leap = "Space", Fly = "F", Boost = "Shift", Down = "Ctrl", Roll = "double-tap A or D" },
		gamepad = {
			Leap = "A",
			Fly = "Y",
			Boost = "LT",
			Down = "B",
			Roll = "push the stick sideways and press LT",
		},
		touch = {
			Leap = "LEAP",
			Fly = "FLY",
			Boost = "BOOST",
			Down = "DOWN",
			Roll = "push the stick sideways and tap ROLL",
		},
	},
	-- the collide-nothing body (Unreal Step, the Reality path's travel power; MoveController.phaseDash): a dash
	-- through buildings that ends inside one holds on as a ghost up to `time` s (twice that while still inside;
	-- `drain` stamina a second while flying) and is carried out (never left in the walls): the first open spot on
	-- along the travel line (every `step` studs up to `far`), else the nearest open side (eight ways round and
	-- straight up, up to `side`), flown to at `speed`. `clear`: a building within this many studs counts as inside.
	-- (These were the old Phase move's numbers, kept for Unreal Step when Barrel Roll took Flight rank 5, 2026-11-23.)
	ghost = {
		time = 1.2,
		drain = 18,
		clear = 3,
		exit = { step = 4, far = 60, side = 40, speed = 60 },
	},
	moves = {
		-- Flight rank 3
		sonicDive = {
			name = "Sonic Boom Dive",
			text = "Dive from high up: land in a shockwave that knocks robots and cracks roofs",
			how = "Fly up high, then hold {Down} to dive into the street or a roof", -- the input in words ({Leap} etc.: Config.Move.moveKeys per device)
			-- a dive (falling at `speed` or more after `drop` studs of fall) that hits the ground or a roof bursts
			-- `radius` round the landing: robots take `coeff` x the hero's power and a `knock`; a roof takes `dmg`
			drop = 40,
			speed = 70,
			radius = 16,
			coeff = 0.9,
			knock = 40,
			dmg = 900,
			cooldown = 4,
		},
		slipstream = {
			name = "Slipstream",
			text = "Allies in your wake fly faster; boost through a hole you broke to refill stamina",
			how = "Hold {Boost} while flying: allies right behind you go faster", -- the input in words ({Leap} etc.: Config.Move.moveKeys per device)
			-- an ally flying within `width` of the line `length` studs behind a boosting Slipstream hero cruises up
			-- to `ally` x their cruise (never past their own boost, so inside their cap); a ram through a wall
			-- while boosting gives back `refill` stamina
			length = 60,
			width = 14,
			ally = 1.3,
			refill = 35,
			hold = 0.6, -- the wake's lift lasts this long after the ally leaves it (the server checks 5 times a second)
		},
		-- Flight rank 5
		-- Barrel Roll (nate 2026-11-23, Everything Left 874: Phase's replacement, "remove it or replace it with
		-- something better"). While flying, a strafe key tapped twice to one side within `tap` s (A or D; a double
		-- flick of the stick works too), or on a gamepad or phone the stick pushed sideways (`side` of its push at
		-- least, `fwd` at most forward or back) as Boost goes down (BOOST reads ROLL then): a corkscrew roll that
		-- way, `range` studs (short of a wall: at least `min`) in `time` s, a granted distance like Blink. Every hit
		-- misses for `dodge` s (the Acrobat flip's dodge window, HeroService); robots within `radius` of the path
		-- are flung away (`coeff` x power and a `knock`, through KnockRules) and cars there flip. `stamina` a roll,
		-- every `cooldown` s. The wind spiral round the path: `spiral` studs out, `turns` turns.
		barrelRoll = {
			name = "Barrel Roll",
			text = "Snap a corkscrew roll sideways: hits miss you and robots by your path go flying",
			how = "While flying, {Roll} to roll that way", -- the input in words ({Leap} etc.: Config.Move.moveKeys per device)
			tap = 0.3,
			side = 0.7,
			fwd = 0.45,
			range = 26,
			min = 8,
			time = 0.32,
			dodge = 0.35,
			radius = 10,
			coeff = 0.5,
			knock = 34,
			stamina = 14,
			cooldown = 3.5,
			spiral = 3.5,
			turns = 1,
		},
		-- (nate's sheet called it Comet; Comet is an old-lore name the text checks refuse, so it shows as Blazing Ram)
		blazeRam = {
			name = "Blazing Ram",
			text = "Rams leave a fire trail and blow walls outward, for more stamina",
			how = "Hold {Boost} and fly into a wall", -- the input in words ({Leap} etc.: Config.Move.moveKeys per device)
			-- a ram's structure hit x `ram`, its pieces thrown outward x `throw`; each ram costs `stamina`; the fire
			-- trail burns robots `trailCoeff` x power a second within `trailRadius` for `trailLife` s
			ram = 1.6,
			throw = 1.8,
			stamina = 12,
			trailCoeff = 0.3,
			trailRadius = 6,
			trailLife = 3,
		},
		-- Super-speed rank 3
		tornadoRun = {
			name = "Tornado Run",
			text = "Run in a tight circle to raise a whirlwind that lifts robots and debris",
			how = "Hold {Boost} and run round in a tight circle", -- the input in words ({Leap} etc.: Config.Move.moveKeys per device)
			-- `turns` full turns within `radius` of one middle at `speed` or more, inside `window` s, raise a whirlwind
			-- there for `life` s: robots within `lift.radius` rise `lift.up` and are stunned `stun` s, taking `coeff`
			turns = 1.5,
			radius = 26,
			speed = 50,
			window = 4,
			life = 3,
			lift = { radius = 18, up = 36 },
			stun = 1.5,
			coeff = 0.6,
			cooldown = 8,
			slow = 0.1, -- this share of the samples may dip under `speed` (a stumble does not spoil the circle)
			-- touch and gamepad (nate 2026-11-20: forgiving on phones): fewer turns, a wider ring, a slower run, more
			-- dips allowed; the server's own check (MoveActService) already passes all of these
			easy = { turns = 1.1, radius = 34, speed = 42, slow = 0.25, window = 6 },
		},
		afterimage = {
			name = "Afterimage",
			text = "Stop hard from top speed to leave a decoy that robots shoot at",
			how = "Sprint with {Boost}, then let go of the stick to stop hard", -- the input in words ({Leap} etc.: Config.Move.moveKeys per device)
			-- slowing from `from` studs/s to under `to` within `within` s leaves a decoy where the hero stopped for
			-- `life` s (robots in `taunt` studs shoot it), every `cooldown` s
			from = 70,
			to = 12,
			within = 0.5,
			life = 4,
			taunt = 60,
			cooldown = 6,
		},
		-- Super-speed rank 5
		sonicWake = {
			name = "Sonic Wake",
			text = "Pass by at top speed to flip cars and shatter windows",
			how = "Hold {Boost} to top speed and run past cars and walls", -- the input in words ({Leap} etc.: Config.Move.moveKeys per device)
			-- running at `speed` or more: cars within `radius` flip (VehicleService), building faces within `radius`
			-- crack (a small structure hit, `dmg`, at most every `every` s a building)
			speed = 95,
			radius = 12,
			dmg = 150,
			every = 0.6,
		},
		blink = {
			name = "Blink",
			text = "A 30-stud dash in a blink, every 6 s",
			how = "While running fast, let go of {Boost} and tap it again", -- the input in words ({Leap} etc.: Config.Move.moveKeys per device)
			-- Boost tapped while running: the hero covers `range` studs along the stick (stopping short of walls) in
			-- `time` s (a server-granted move), every `cooldown` s
			range = 30,
			time = 0.12,
			cooldown = 6,
		},
		-- Leaping rank 3
		impactLanding = {
			name = "Impact Landing",
			text = "Big landings stun robots and crack the street, more from higher",
			how = "Land from a big leap or a high roof", -- the input in words ({Leap} etc.: Config.Move.moveKeys per device)
			-- a landing after `minFall` studs of fall: robots within radius (minFall: `radius[1]`, `fullFall`:
			-- `radius[2]`) are stunned `stun` s and take `coeff`; the street gets a crater from `crater` fall up
			minFall = 30,
			fullFall = 110,
			radius = { 8, 20 },
			stun = 1.2,
			coeff = 0.4,
			crater = 70,
			craterDmg = 1500,
			cooldown = 2,
		},
		wallCrusher = {
			name = "Wall Crusher",
			text = "Climb grabs punch handholds; a kick-off shatters the panel",
			how = "Leap at a wall to grab it, then pull the stick away and press {Leap}", -- the input in words ({Leap} etc.: Config.Move.moveKeys per device)
			-- each climb grab bites `bite` x the climb's bite damage; a kick-off hits the panel for `kick`
			bite = 2.5,
			kick = 1200,
			kickRadius = 6,
			cooldown = 1,
		},
		-- Leaping rank 5
		meteorStrike = {
			name = "Meteor Strike",
			text = "From the top of a leap, aim a pound that craters the ground",
			how = "At the top of a leap, look at a spot and press {Down}", -- the input in words ({Leap} etc.: Config.Move.moveKeys per device)
			-- Down near the top of a leap (within `apex` of its peak speed) aims a pound at the camera's target up to
			-- `range` away; it lands at `speed`, bursting `radius` (`coeff`, `knock`) and digging a crater (`dmg`)
			apex = 18,
			range = 120,
			speed = 150,
			radius = 18,
			coeff = 1.1,
			knock = 50,
			dmg = 2400,
			cooldown = 6,
		},
		moonJump = {
			name = "Moon Jump",
			text = "One extra leap in mid-air",
			how = "Press {Leap} again in the air", -- the input in words ({Leap} etc.: Config.Move.moveKeys per device)
			-- Leap in the air once a leap: a fresh tapped leap (`share` of a full one's speed) from where the hero is
			share = 0.7,
		},
		-- Acrobat rank 3
		kickChain = {
			name = "Kick Chain",
			text = "Each wall-kick in a row is faster, up to 5",
			how = "Press {Leap} on a wall, then quickly again on the next one", -- the input in words ({Leap} etc.: Config.Move.moveKeys per device)
			-- each kick-off within `within` s of the last landing on a wall adds `step` to the next kick's speed, up to
			-- `most` in a row
			step = 0.07,
			most = 5,
			within = 1.2,
		},
		ceilingDrop = {
			name = "Ceiling Drop",
			text = "Drop from a wall or ceiling onto a robot for a takedown",
			how = "Crawl over a robot on a ceiling or wall and press {Down}", -- the input in words ({Leap} etc.: Config.Move.moveKeys per device)
			-- letting go of a wall or ceiling with a robot within `reach` below: the hero drops on it, `coeff` x power
			-- (a takedown that floors a basic robot), stunning those within `radius`
			reach = 40,
			cone = 30,
			coeff = 2.5,
			radius = 8,
			stun = 1,
			cooldown = 3,
		},
		-- Acrobat rank 5
		shadowFlip = {
			name = "Shadow Flip",
			text = "A dodge flip leaves a clone that draws fire",
			how = "Press {Down} to flip", -- the input in words ({Leap} etc.: Config.Move.moveKeys per device)
			-- each flip leaves a decoy where it started for `life` s (robots within `taunt` shoot it), every `cooldown` s
			life = 3,
			taunt = 50,
			cooldown = 4,
		},
		slingshot = {
			name = "Slingshot",
			text = "Crouch on a wall, then launch about 120 studs",
			how = "On a wall, hold {Down}, aim the camera away, then let go", -- the input in words ({Leap} etc.: Config.Move.moveKeys per device)
			-- hold Down on a wall for `charge` s, let go to launch away from it along the camera's look (a
			-- server-granted move of `range` studs over `time` s, arcing `up` at the top)
			charge = 0.5,
			range = 120,
			time = 1.3,
			up = 22,
			cooldown = 2,
		},
		-- Swing rank 3
		doubleZip = {
			name = "Double Zip",
			text = "Fire two lines at once and shoot forward between them",
			how = "Press {Leap} while swinging", -- the input in words ({Leap} etc.: Config.Move.moveKeys per device)
			-- Leap while swinging fires a second line `spread` degrees off the first; the hero shoots forward from
			-- between them at `speed` (inside the zip cap), `range` studs
			spread = 40,
			speed = 120,
			range = 90,
			cooldown = 3,
		},
		yank = {
			name = "Yank",
			text = "Pull a car, chunk or robot to you, then throw it",
			how = "Aim at a robot, car or bin and press {Fly} (in the air: right on it)", -- the input in words ({Leap} etc.: Config.Move.moveKeys per device)
			-- Fly on the ground (or swinging) at a robot, car or loose chunk within `range` pulls it to the hero over
			-- `time` s; then it is carried and thrown like a picked-up prop (ImpactService throws)
			range = 70,
			time = 0.4,
			-- nate's playtest 2026-11-21 ("i dont think yank works either"): the aim is measured from the camera (what
			-- the crosshair is on; it was from the body, so the third-person offset threw it off) in a wider cone
			-- (18 -> 24 degrees on the ground; `airCone` in the air, where Fly otherwise shoots a line), the pull
			-- always ends in the hands (a robot snagged on a kerb is brought in), and it works in the air too
			cone = 24, -- degrees off the camera's aim a target may be
			airCone = 10,
			stun = 1.5, -- a yanked robot is dazed this long (so it can be held)
			cooldown = 5,
		},
		-- Swing rank 5
		wreckingKick = {
			name = "Wrecking Kick",
			text = "Kick through walls mid-swing; let go fast to bowl robots over",
			how = "Swing fast into a wall; let go at full speed to bowl robots over", -- the input in words ({Leap} etc.: Config.Move.moveKeys per device)
			-- swinging into a wall at `speed` or more kicks it out (a ram); a release at `bowl` or more knocks robots
			-- within `radius` of the path for `knock`, `coeff`
			speed = 55,
			bowl = 90,
			radius = 8,
			knock = 35,
			coeff = 0.5,
			cooldown = 1.5,
		},
		skyHook = {
			name = "Sky Hook",
			text = "A line from the sky hauls you straight up over the towers, every 10 s",
			how = "Look up and press {Fly} in the air", -- the input in words ({Leap} etc.: Config.Move.moveKeys per device)
			-- (2026-12-25: every air line is full strength now, so the old "full line in the open" did nothing) looking up
			-- past `look` as the line fires, it hauls the hero `up` studs straight up in `time` s (less under a roof;
			-- never less than `least`), a server-granted move, every `cooldown` s
			cooldown = 10,
			look = 0.72,
			up = 170,
			least = 40,
			time = 0.9,
		},
	},
	mobility = {
		flight = {
			name = "Flight",
			text = "Fly anywhere, faster the longer you fly, and dive for more",
			swim = 50,
			up = { boostLevel = 10, boost = 120, at = 10, text = "Faster boost (120 studs/s)" }, -- level 10: faster boost (inside the 125 flight cap)
			-- its travel (Config.Move.momentum): `top` the boost at full momentum, `up` and `down` the climb and the dive,
			-- `accel` the turn toward the stick. The long-distance trick is the dive: nose down past `dive.from` (share of
			-- the speed going down) it gains `dive.gain` studs/s a second on top (momentum.surge) and keeps it pulling out.
			travel = {
				top = 205,
				cap = 275,
				rate = 1,
				how = "Hold {Boost} and keep flying. Dive for extra speed and keep it as you pull out.",
				phone = "Hold MOVE and keep flying. Dive for extra speed and keep it as you pull out.",
				cruiseRate = 0.5, -- without Boost the momentum builds at this share (its top is today's boost)
				up = 120,
				down = 215,
				accel = 380,
				dive = { from = 0.25, gain = 75 },
			},
			-- training ranks (side-content, 2026-11-19; `ranks` below says when and what they cost): each row sets
			-- numbers in this hero's own copy of Config.Move (Shared.MoveRanks), so the device's feel and the server's
			-- speed caps (MoveMath.speedCap, MoveGuard) always move together
			ranks = {
				{
					name = "Tailwind",
					text = "Cruise 60 -> 66 studs/s",
					set = { { "flight.cruise", 66 }, { "caps.cruise", 66 } },
				},
				{
					name = "Afterburner",
					text = "Boost 120 -> 128 studs/s",
					set = {
						{ "flight.boost", 128 },
						{ "mobility.flight.up.boost", 128 },
						{ "caps.flight", 135 },
						{ "mobility.flight.travel.top", 210 },
					},
				},
				{
					name = "Hard Banking",
					choice = { "sonicDive", "slipstream" }, -- the rank's move: pick one (Config.Move.moves)
					text = "Sharper turns, faster take-off",
					set = {
						{ "flight.turnRate", 155 },
						{ "flight.accel", 125 },
						{ "flight.boostAccel", 215 },
					},
				},
				{
					name = "Jet Stream",
					text = "Cruise 74, boost 136, boost lasts longer",
					set = {
						{ "flight.cruise", 74 },
						{ "caps.cruise", 74 },
						{ "flight.boost", 136 },
						{ "mobility.flight.up.boost", 136 },
						{ "caps.flight", 145 },
						{ "mobility.flight.travel.top", 215 },
						{ "stamina.boostDrain", 11 },
					},
				},
				{
					name = "Sound Barrier",
					choice = { "barrelRoll", "blazeRam" }, -- the rank's move: pick one (Config.Move.moves)
					text = "Boost 148 studs/s and it drains less",
					set = {
						{ "flight.boost", 148 },
						{ "mobility.flight.up.boost", 148 },
						{ "caps.flight", 158 },
						{ "mobility.flight.travel.top", 225 },
						{ "mobility.flight.travel.cap", 295 },
						{ "stamina.boostDrain", 9 },
					},
				},
			},
		},
		speed = {
			name = "Super-speed",
			text = "Run faster and faster, up walls and across water",
			sprint = 100, -- top speed (hold Boost)
			accel = 70, -- studs/s^2 to top speed
			turnRate = 220, -- degrees per second at speed
			wallRun = 60, -- studs/s up a wall while sprinting into it
			wallDrain = 12, -- stamina per second on a wall
			-- (2026-12-16, nate: "i want superspeed to run up buildings instead of crawl") the run up a wall is a sprint
			-- with the feet on the face and the body laid back off it (Shared.HeroAnim "wallSprint"), so the body is
			-- held `off` studs from the wall (looked for within `reach`) for the feet to reach it
			wallLean = { off = 2.4, reach = 4.2 },
			waterRun = 45, -- the speed needed to run across water
			-- the running jump (nate's playtest 2026-11-18: "holding the jump without losing speed"): Leap while
			-- running faster than `from` is an instant hop that keeps the run's speed (no crouch, no slowdown),
			-- steers at turnRate in the air, and holding Leap hops again on every landing
			hop = { from = 30, up = 45, turnRate = 160, glideBelow = -60 },
			-- wall runs (nate's playtest 2026-11-19: "jump onto building and keep wall running"): a hop or fall into a
			-- wall at waterRun or more runs up it (wallRun) like the ground run does; a glancing one at hop.from or more
			-- runs along it at the run's speed; either keeps going while Boost or Leap is held and stamina lasts
			-- the smash rule (nate on the card, 2026-11-19 20:45Z): holding Boost at `smash` studs/s or more, a wall
			-- ahead (running or hopping) is smashed straight through (the flight ram, Config.Combat.impact.ram);
			-- without Boost the hero runs up it (`wall`) or along it (`wallrun`) as before, at any run speed
			smash = 45,
			cap = 100,
			swim = 60,
			-- its travel (Config.Move.momentum): the sprint at full momentum. The long-distance trick: looking up at it (look Y
			-- `lookUp`; looking ahead with Boost held still smashes through, nate's smash rule) or with no Boost, straight up a wall
			-- (`wall` studs/s, no stamina) and off its top still running (`crest` up), and across water.
			travel = {
				top = 205,
				cap = 275,
				rate = 1,
				accel = 85,
				wall = 165,
				crest = 46,
				lookUp = 0.28,
				how = "Hold {Boost} and keep running. Look up at a wall to run straight up it, over water too.",
				phone = "Hold MOVE and keep running. Look up at a wall to run straight up it, over water too.",
			},
			up = {
				trailLevel = 12,
				trailSpeed = 70,
				trailRadius = 7,
				trailCoeff = 0.25,
				at = 12,
				text = "Your speed trail hurts robots",
			}, -- level 12: the trail hurts robots
			ranks = {
				{
					name = "Quick Feet",
					text = "Reach top speed faster, turn tighter",
					set = { { "mobility.speed.accel", 95 }, { "mobility.speed.turnRate", 260 } },
				},
				{
					name = "Fast Lane",
					text = "Top speed 100 -> 108 studs/s",
					set = {
						{ "mobility.speed.sprint", 108 },
						{ "mobility.speed.cap", 108 },
						{ "mobility.speed.travel.top", 210 },
					},
				},
				{
					name = "Wall Runner",
					choice = { "tornadoRun", "afterimage" }, -- the rank's move: pick one (Config.Move.moves)
					text = "Run up walls faster, for longer",
					set = { { "mobility.speed.wallRun", 72 }, { "mobility.speed.wallDrain", 9 } },
				},
				{
					name = "Blur",
					text = "Top speed 116, higher running hops",
					set = {
						{ "mobility.speed.sprint", 116 },
						{ "mobility.speed.cap", 116 },
						{ "mobility.speed.travel.top", 215 },
						{ "mobility.speed.hop.up", 52 },
					},
				},
				{
					name = "Lightning Legs",
					choice = { "sonicWake", "blink" }, -- the rank's move: pick one (Config.Move.moves)
					text = "Top speed 125, walls cost half",
					set = {
						{ "mobility.speed.sprint", 125 },
						{ "mobility.speed.cap", 125 },
						{ "mobility.speed.travel.top", 225 },
						{ "mobility.speed.travel.cap", 295 },
						{ "mobility.speed.wallDrain", 6 },
					},
				},
			},
		},
		leap = {
			name = "Leaping",
			text = "Huge leaps that grow as you bound, and a ground pound",
			-- nate's playtest 2026-11-19 ("Leap could be a bit better"): a shorter crouch, a bigger tap leap, the
			-- run's speed carried into the leap, a firmer air steer, bigger bounces that keep their speed along the
			-- wall, and a pound from lower down
			apex = 90,
			range = 200,
			charge = 0.25, -- was 0.4: the crouch before a full leap
			minCharge = 0.55, -- a tapped leap still gets 55% of the height (everyone else's: Config.Move.leap)
			cooldown = 0.5, -- was 0.8
			carry = 0.6, -- share of the run's flat speed (up to caps.run) kept in the leap
			air = { accel = 55, max = 40 }, -- air steer: studs/s^2, and the flat speed it may build up to
			bounce = { up = 70, out = 50, max = 3, reach = 6, keep = 0.8 }, -- Leap near a wall in the air
			pound = { speed = 160, radius = 12, coeff = 0.8, cooldown = 3, minFall = 15 }, -- Down in the air
			swim = 36,
			up = { poundLevel = 10, poundRadius = 18, at = 10, text = "Wider ground pound (18 studs)" },
			-- the Hulk wall climb (nate's playtest 2026-11-19 20:42Z: "he'd grab a piece of the building and do a large
			-- vertical jump and grab onto the next piece and so on"; Shared.ClimbMath): a leap, fall or jump into a
			-- wall grabs it (fingers dig in: a crack and dust where the hands bite, the building takes a `bite`
			-- chip through the server's MoveGrab), Leap bounds `bound` studs straight up the face to the next grab
			-- (holding Leap bounds again after `grip` s), and over the top a vault onto the roof (`vault`); Leap with
			-- the stick pulled away from the wall kicks off (`kick`, momentum out and up); Down lets go. Sideways
			-- stick drifts the bound along the face (`side`).
			climb = {
				-- nate's playtest 2026-11-21 03:03Z ("The wall grab leaps for leaping ability should go higher"): a
				-- bound rises 30 -> 48 studs (Skybound 38 -> 54), and a grab holds 0.14 -> 0.3 s (Hair Trigger
				-- 0.08 -> 0.28) so each one lands with weight and the Acrobat's crawl stays the fastest climb
				bound = 48, -- studs a bound rises
				gravity = 120, -- the bound's own fall (airGravity)
				grip = 0.3, -- seconds a grab holds before a held Leap bounds again
				reach = 3.5, -- studs to a wall that counts as grabbable
				press = 3, -- studs/s the hands push into the face (keeps the body on it)
				-- (2026-12-16, nate: "let the leap mobility crawl up walls but slow") on a grab, the stick crawls the
				-- hero over the face at `crawl` studs/s (up, down, sideways; the Acrobat's crawl runs 40), over the
				-- top onto the roof; Leap still bounds
				crawl = 12,
				side = 14, -- studs/s sideways drift along the face while bounding
				vault = { up = 36, forward = 24, time = 0.42 },
				kick = { up = 52, out = 58 },
				-- plain: the share of dmg a grab bites without Wall Crusher (nate's playtest 2026-11-21: "im trying to
				-- grab onto a wall and i break it 90% of time": 1 -> 0, the crack and dust stay a look; Wall Crusher's
				-- grabs still bite dmg x its bite)
				bite = { dmg = 120, radius = 3, every = 0.25, plain = 0 },
			},
			-- the smash rule (nate on the card, 2026-11-19 20:45Z: "boost (or a fast leap) smashes through
			-- buildings"): mid-leap moving into a wall at `into` studs/s or more (flat, into the face) goes straight
			-- through it like a flight ram (Config.Combat.impact.ram); slower (a tapped leap, near the top, a jump
			-- from beside the wall) grabs it and climbs. A full charged leap runs ~82 flat, a tapped one ~60.
			-- fast (nate's playtest 2026-11-21: walls broke when he meant to grab them): without Boost held only a full
			-- charged running leap (~98 into the face) smashes; holding Boost keeps the old 68
			smash = { into = 68, fast = 95 },
			-- its travel (Config.Move.momentum): bounding. Out of a fight, a landing with Boost held
			-- goes straight into the next leap with no crouch, each one faster and higher (`grow` of the momentum a bound,
			-- `apex` x the height at the top); on a phone holding MOVE starts the first one by itself after `auto` s
			travel = {
				top = 205,
				cap = 285,
				rate = 0.55,
				grow = 0.16,
				apex = 1.2,
				climb = 84,
				auto = 0.4,
				how = "Hold {Boost} and press {Leap}: every landing bounds straight on, farther each time.",
				phone = "Hold MOVE: every landing bounds straight on, farther each time.",
			},
			ranks = {
				{
					name = "Spring Heels",
					text = "Leaps 90 -> 100 high, 225 far",
					set = { { "mobility.leap.apex", 100 }, { "mobility.leap.range", 225 } },
				},
				{
					name = "Hair Trigger",
					text = "Shorter crouch, quicker climb grabs",
					set = {
						{ "mobility.leap.charge", 0.18 },
						{ "mobility.leap.cooldown", 0.35 },
						{ "mobility.leap.climb.grip", 0.28 },
						{ "mobility.leap.travel.top", 210 },
					},
				},
				{
					name = "Ricochet",
					choice = { "impactLanding", "wallCrusher" }, -- the rank's move: pick one (Config.Move.moves)
					text = "4 wall bounces, and higher ones",
					set = {
						{ "mobility.leap.bounce.max", 4 },
						{ "mobility.leap.bounce.up", 80 },
						{ "mobility.leap.bounce.out", 56 },
					},
				},
				{
					name = "Skybound",
					text = "Leaps 115 high, climb bounds 54 high",
					set = {
						{ "mobility.leap.apex", 115 },
						{ "mobility.leap.range", 260 },
						{ "mobility.leap.travel.top", 215 },
						{ "mobility.leap.climb.bound", 54 },
					},
				},
				{
					name = "Meteor",
					choice = { "meteorStrike", "moonJump" }, -- the rank's move: pick one (Config.Move.moves)
					text = "Leaps 130 high, 300 far, a wider pound",
					set = {
						{ "mobility.leap.apex", 130 },
						{ "mobility.leap.range", 300 },
						{ "mobility.leap.travel.top", 225 },
						{ "mobility.leap.travel.cap", 310 },
						{ "mobility.leap.pound.radius", 15 },
						{ "mobility.leap.up.poundRadius", 22 },
					},
				},
			},
		},
		acrobat = {
			name = "Acrobat",
			-- the agility pick (nate's playtest 2026-11-19 20:42Z: "whats the point of the player picking acrobat? it
			-- just seems so much worse than everything else"; "should we add wall crawling?"): crawl on any wall or
			-- ceiling, flips that dodge attacks, the best air control and the fastest climb, on top of the double and
			-- triple jump, the glide and the wall runs
			text = "Crawl walls, free run, triple jump, flips",
			jump = 55, -- each air jump's upward speed
			jumpForward = 35,
			-- air jumps by hero level (nate 2026-11-23: "i thought i get 5 jumps at level 5 but im not"; MoveMath.airJumps):
			-- a triple jump from the start (2 in the air), 5 jumps in a row from level 5 (4 in the air); rank 5 adds one
			jumps = 2,
			-- wall crawl (Shared.ClimbMath.crawl*): walk, jump or fall into any wall, or rise into a ceiling, and the
			-- hero sticks to it; the stick crawls over the face (up is up on a wall, the camera's forward on a
			-- ceiling), round outside corners and into inside ones, and onto a roof at the top; Boost scurries at
			-- `crawlBurst` on stamina; Leap jumps off (an air jump back); Down lets go. `climb` is the crawl speed
			-- (the fastest climb of any pick: Leap's bounds average ~30 up, Super-speed's wall run needs stamina)
			climb = 40,
			crawlBurst = 66,
			crawlDrain = 10, -- stamina per second while scurrying
			crawlReach = 3.4, -- studs to a face that keeps the hero on it
			crawlGap = 1.6, -- studs the body sits off the face
			ceilingReach = 3, -- rising this close under a ceiling grabs it
			-- the best air control of any pick: the stick builds up to air.max flat at air.accel (Leaping: 55 / 40)
			air = { accel = 95, max = 46 },
			-- flips that dodge (Down: Ctrl, B, the FLIP button): a quick flip along the stick (back when it is
			-- still) on the ground or in the air; for `iframes` s attacks miss (the server's own clock, MoveFlip:
			-- HeroService.damage). Every `cooldown` s.
			flip = { speed = 46, up = 24, time = 0.45, iframes = 0.4, cooldown = 1.1, word = "DODGE!" }, -- (2026-11-23: 0.32 s was too quick to read as a flip)
			-- wall runs (nate's playtest 2026-11-19: "jump onto building and keep wall running"): jump at a wall
			-- glancingly and the hero runs along it at the speed it came in with (wallRun to cap); the run lasts while
			-- the stick is held, up to wallRunTime, sinking `sink` studs/s; Leap kicks off keeping the speed along
			-- the wall (and gives an air jump back), so walls chain (wall.regrab). Head-on, it crawls instead.
			wallRun = 45, -- studs/s along a wall (at least)
			wallRunTime = 4, -- was a fixed 1.6 s
			wallRunMin = 12, -- flat speed needed to start a run along a wall
			sink = 2,
			glideForward = 70, -- a faster glide than everyone's
			run = 24,
			-- the sprint on Boost (nate 2026-11-23: "maybe make acrobat have faster sprint too but obviously not too
			-- fast"): everyone's sprint gain (sprint.speed - run.speed) x sprintGain on the Acrobat's run: 24 + 8 x 1.75
			-- = 38 (everyone 28, Super-speed 100+)
			sprintGain = 1.75,
			cap = 75,
			swim = 45,
			up = {
				jumpsLevel = 5,
				jumps = 4,
				rankBonus = 0,
				at = 5,
				text = "5 jumps in a row (4 in the air)",
			}, -- level 5: 4 air jumps (rank 5's rankBonus: +1)
			airKeep = 0.7, -- share of the flat speed an air jump keeps (was 0.5: chained jumps keep their run)
			-- its travel (Config.Move.momentum): free running. Boost held builds the run to `ground` of the momentum; the
			-- tricks (a spring off the ground, an air jump, a wall kick or run, a vault, a pole swing, a flip) each add
			-- `trick` and open the rest for `chain` s, and none of them loses speed. `spring`: Leap (or, on a phone, MOVE
			-- held) with Boost held bounds low and fast with no crouch.
			travel = {
				top = 205,
				cap = 275,
				rate = 1,
				how = "Hold {Boost} and keep doing tricks: {Leap} springs, jumps again and kicks off walls.",
				phone = "Hold MOVE to run and spring. Tap it in the air to jump again without losing speed.",
				ground = 0.55,
				trick = 0.12,
				chain = 2.2,
				spring = 50,
				glide = 170,
				scurry = 120,
				accel = 150,
				auto = 0.4,
			},
			ranks = {
				{
					name = "Spider Grip",
					text = "Crawl 40 -> 48 studs/s, longer wall runs",
					set = { { "mobility.acrobat.climb", 48 }, { "mobility.acrobat.wallRunTime", 5 } },
				},
				{
					name = "Spring Step",
					text = "Higher, longer air jumps",
					set = {
						{ "mobility.acrobat.jump", 62 },
						{ "mobility.acrobat.jumpForward", 40 },
						{ "mobility.acrobat.travel.top", 210 },
					},
				},
				{
					name = "Evasion",
					choice = { "kickChain", "ceilingDrop" }, -- the rank's move: pick one (Config.Move.moves)
					text = "Flips dodge longer, every 0.8 s",
					set = {
						{ "mobility.acrobat.flip.iframes", 0.45 }, -- (2026-11-23: the base flip is 0.4 now)
						{ "mobility.acrobat.flip.cooldown", 0.8 },
					},
				},
				{
					name = "Freerunner",
					text = "Wall runs 54, glide 82, scurry 74",
					set = {
						{ "mobility.acrobat.wallRun", 54 },
						{ "mobility.acrobat.wallRunTime", 6 },
						{ "mobility.acrobat.sink", 1 },
						{ "mobility.acrobat.glideForward", 82 },
						{ "mobility.acrobat.crawlBurst", 74 },
						{ "mobility.acrobat.cap", 88 },
						{ "mobility.acrobat.travel.top", 215 },
					},
				},
				{
					name = "Triple Jump",
					choice = { "shadowFlip", "slingshot" }, -- the rank's move: pick one (Config.Move.moves)
					text = "One more air jump, quicker flips",
					set = {
						{ "mobility.acrobat.up.rankBonus", 1 },
						{ "mobility.acrobat.jump", 66 },
						{ "mobility.acrobat.travel.top", 225 },
						{ "mobility.acrobat.travel.cap", 295 },
						{ "mobility.acrobat.flip.cooldown", 0.6 },
					},
				},
			},
		},
		swing = {
			name = "Swing",
			text = "Swing anywhere, faster every swing, and fling over the roofs",
			-- Spider-Man swinging (nate's playtest 2026-11-19: "Swinging should feel like Spider-Man"; Shared.SwingMath):
			-- hold Fly in the air to shoot a line at a real building face or roof corner ahead and above (the camera's
			-- look, then its travel; never the sky), swing through the arc on the swing's own `gravity`, let go to
			-- fling forward and up (a release on the rising half is the sweet one), hold Fly again to catch the next
			-- line; Leap while swinging zips up the line and pops over the top (the point launch); Fly on the ground
			-- zips to the spot aimed at. Every speed stays inside `cap` (the server's Swing cap)
			-- The rework (nate 2026-12-25: "Swinging doesn't make you go high enough or fast enough", "the line needs to
			-- grab the air sometimes"): the hero always swings under a pivot made for its speed and its aim
			-- (`pivot`, SwingMath.plan), so a swing over a park is as strong as one between towers; the line is drawn
			-- to a building when one stands high enough by the way (`good` of the pivot's height), else it grabs the
			-- air. Each release adds to the chain (travel.chain by how well it was timed), the chain makes the swing
			-- faster (Config.Move.momentum), and a timed release (`release.perfect`) throws the hero high.
			range = 170, -- a line reaches this far
			maxSpeed = 105, -- the swing's top speed (was 95)
			gravity = 150, -- studs/s^2 on the rope: a snappier arc than the leap's floaty airGravity
			rise = 0.55, -- share of it on the way up: heavy through the bottom, then it carries you up
			pump = 30, -- studs/s^2 of push along the swing (the stick forward)
			drive = 45, -- studs/s^2 along the swing's own way toward maxSpeed (the stick not pulled back)
			guide = 7, -- per second an inward line turns the hero onto the arc, its speed kept (no slack, no jerk)
			good = 0.5, -- a building's anchor this share of the pivot's height over the hero takes the line, else the air
			-- the pivot: `up` over the hero and `ahead` along the way, from a swing at `slow` studs/s to one at `fast`;
			-- looking up (look Y from lift.from to lift.full) puts it `lift.up` more overhead and `lift.ahead` nearer, so
			-- the swing climbs; `low`: the dip it may always take, so a line fired off the street still swings
			pivot = {
				up = { 50, 112 },
				ahead = { 40, 92 },
				slow = 40,
				fast = 210,
				low = 2.5,
				lift = { from = 0.25, full = 0.65, up = 0.35, ahead = 0.4 },
				-- not looking up, the swings settle at a height: from `from` to `full` studs over what is under the hero
				-- the pivot comes `down` lower and `out` farther, the launches flatten (release.pitch.settle, quiet) and a
				-- held button waits until the hero falls at `fall` studs/s before the next line
				settle = { from = 60, full = 170, down = 0.5, out = 0.2, fall = 70 },
			},
			-- the line pull (Boost mid-swing: Shift, LT, or on a phone a quick flick of the MOVE thumb): a hard pull for
			-- `speed` studs/s along the swing, or aimed up past `look` for `up` studs/s of height; it costs `stamina`
			-- and may go again after `cooldown` s; `surge` of it stays on top of the swing's own top speed for a while, and the
			-- line comes in to `take` of its length
			yank = {
				speed = 26,
				up = 40,
				look = 0.38,
				stamina = 12,
				cooldown = 1.2,
				surge = 0.35,
				take = 0.8,
			},
			steer = 40, -- studs/s^2 of sideways air control (the stick across the swing)
			reel = 40, -- studs/s the line comes in after a pull (yank.take)
			catchSlack = 1, -- a line slacker than this coming in catches (the fall's speed kept along the swing)
			catchKeep = 0.8, -- share of that fall kept on along the swing
			topGap = 2, -- swung up within this of the anchor's height: lets go on its own
			rearm = 0.15, -- holding Fly after a release fires the next line this long after it starts to fall
			zip = 120, -- a zip to a ledge or up the line: never faster than this at any point
			zipArc = { most = 12, share = 0.08, pace = 1, minTime = 0.2 },
			zipPop = { up = 40, forward = 30 }, -- the point launch at a zip's end
			-- the anchor search: rays at each `lifts` aim (look plus this much up) and each `aim.yaws` turn; scores
			-- favour a point ahead (minAlong at least), about `aim.up` above and `aim.ahead` out
			lifts = { 0.45, 0.9, 1.6 },
			aim = {
				yaws = { 0, 22, -22, 45, -45 },
				minAlong = 0.55,
				near = 18, -- nearer than this is no swing
				up = 45,
				ahead = 60,
				wAlong = 2,
				wUp = 1,
				wAhead = 0.6,
				wTravel = 0.5,
				travelAt = 20, -- moving faster than this also searches along the travel
				travelApart = 30, -- when it is this many degrees off the camera's look
				travelCost = 0.3,
			},
			-- a hit on a wall snaps up to the roof edge (or corner) within `probe` above it
			edge = { probe = 30, steps = 4, out = 1.5, below = 0.5 },
			-- swing anywhere (nate's playtest 2026-11-19 20:42Z: "if you aren't in the city its pretty useless"):
			-- when the main fan finds nothing, a wider, lower fan (`wide`) catches trees, poles, rocks, cliffs and big
			-- props nearer by; with nothing good in reach the line grabs the air at the swing's own pivot (only when the
			-- way up to it is open: never through a roof), at full strength (nate 2026-12-25; it was a weaker line with its
			-- own top speed). sky.up and sky.ahead: the rivals' air lines (Shared.DuelMoves)
			wide = {
				lifts = { 0.15, 0.3, 0.6 },
				yaws = { 0, 30, -30, 60, -60, 90, -90 },
				near = 10,
				minAbove = 3,
			},
			sky = { up = 34, ahead = 40, minClear = 6, least = 16 }, -- least: a way up shorter than this holds no line
			minAbove = 4,
			minLen = 12,
			clearance = 6,
			groundPop = 25,
			bump = 18, -- studs/s up off a wall it swung into
			align = 35, -- degrees a second the swing's way turns to the stick (more with the travel momentum: travel.align)
			-- letting go (SwingMath.release): three grades by the arc's phase (SwingMath.phase): a perfect one (the
			-- `perfect` window: the line turns gold, ticks and buzzes), a good one (`sweet`) and any other. Each keeps
			-- `boost` x the speed, thrown at a pitch the look picks (`pitch`: looking down `low` degrees, ahead `level`,
			-- up `high`; a badly timed one at most `poor`), plus `up` studs/s of launch (times `lift`, which grows with
			-- the travel momentum) and `forward` along the way; at most `cap` in all. { any, good, perfect }
			release = {
				boost = { 0.94, 1.05, 1.12 },
				up = { 30, 52, 80 },
				lift = 0.6,
				held = { 0.15, 0.5 }, -- a badly timed one launches nothing under 0.15 s on the line, all of it from 0.5 s
				forward = 8,
				sweet = { 0.22, 0.92 },
				perfect = { 0.4, 0.72 },
				pitch = {
					low = 12,
					level = 26,
					high = 76,
					poor = 24,
					lookLow = -0.35,
					lookHigh = 0.8,
					settle = 6,
					quiet = 0.85,
					natural = { 0.45, 0.22, 0.1 },
				},
				cap = 125,
			},
			-- its travel (Config.Move.momentum): the swing's numbers at a full chain. `chain`: what a release adds to
			-- the momentum { any, good, perfect }. The long-distance trick is the slingshot: Leap mid-swing on a line to
			-- a building's roof edge zips up it and shoots off the top at speed (`pop`, `sling` studs/s of surge).
			travel = {
				top = 206,
				cap = 285,
				rate = 0.3,
				how = "In the air hold {Fly}, let go as the line turns gold. {Boost} pulls the line.",
				phone = "Hold MOVE to swing, let go as the line turns gold. Flick it to pull the line.",
				chain = { 0.1, 0.24, 0.36 },
				release = 270,
				drive = 170,
				steer = 95,
				align = 85,
				reel = 150,
				zip = 215,
				pop = { up = 95, forward = 185 },
				sling = 24,
				yank = { speed = 46, up = 80 },
			},
			-- the feel on this device (scaled by Camera motion; wind lines by quality): FOV widens by `fov` and the
			-- camera pulls back `pull` studs at top speed; wind lines past `lines` of maxSpeed; the line shoots out
			-- in `shoot` s; the whoosh on a release faster than `whoosh`
			feel = {
				fov = 0.14,
				pull = 6,
				lines = 0.45,
				shoot = 0.09,
				whoosh = 45,
				width = 0.16,
				-- the line's texture (list-combat 2026-11-20, Everything Left 393: art/fx/swing_line.py, an energy cord
				-- of two twisting strands, white so the travel style tints it); 0 keeps the plain beam. With it the
				-- line is drawn texWidth wide (the strands need the room), one tile every texLength studs
				texture = 81973620355174,
				texWidth = 0.3,
				texLength = 3,
				others = { low = 3, medium = 6, high = 8 }, -- other heroes' lines drawn at once, by quality preset
				othersRange = 350,
				-- the rework's cues: the line's colour inside the perfect window, the camera (pulled back up to `travel`
				-- studs at a full chain, `skim` nearer when the bottom of the arc passes under `skimAt` studs over
				-- something, rolled up to `tilt` radians into a sideways swing), the ring where a line grabs the air
				perfectColor = { 255, 205, 70 },
				perfectWidth = 1.9,
				travel = 13,
				skim = 7,
				skimAt = 16,
				tilt = 0.16,
				airRing = { 1, 7, 0.35 },
			},
			-- (2026-12-25) 120 -> 130 with the release's 115 -> 125: the flight's own 125 cap, in a fight too
			cap = 130,
			swim = 45,
			up = { rangeLevel = 10, range = 220, at = 10, text = "Longer lines (220 studs)" },
			ranks = {
				{
					name = "Long Line",
					text = "Lines reach 25 studs farther",
					set = { { "mobility.swing.range", 195 }, { "mobility.swing.up.range", 245 } },
				},
				{
					name = "Strong Arms",
					text = "Pump harder, reel in faster",
					set = {
						{ "mobility.swing.pump", 40 },
						{ "mobility.swing.reel", 52 },
						{ "mobility.swing.drive", 58 },
						{ "mobility.swing.travel.top", 211 },
					},
				},
				{
					name = "Momentum",
					choice = { "doubleZip", "yank" }, -- the rank's move: pick one (Config.Move.moves)
					text = "Swing 105 -> 114 studs/s",
					set = {
						{ "mobility.swing.maxSpeed", 114 },
						{ "mobility.swing.release.cap", 131 },
						{ "mobility.swing.cap", 138 },
					},
				},
				{
					name = "Zipline",
					text = "Faster zips and a bigger pop",
					set = {
						{ "mobility.swing.zip", 135 },
						{ "mobility.swing.zipPop.up", 48 },
						{ "mobility.swing.cap", 143 },
						{ "mobility.swing.travel.top", 216 },
					},
				},
				{
					name = "Skyline",
					choice = { "wreckingKick", "skyHook" }, -- the rank's move: pick one (Config.Move.moves)
					text = "Swing 124 studs/s, lines reach 270",
					set = {
						{ "mobility.swing.maxSpeed", 124 },
						{ "mobility.swing.release.cap", 138 },
						{ "mobility.swing.range", 215 },
						{ "mobility.swing.up.range", 270 },
						{ "mobility.swing.cap", 148 },
						{ "mobility.swing.travel.top", 226 },
						{ "mobility.swing.travel.cap", 300 },
					},
				},
			},
		},
	},
	-- (polish pass 19) leapOut: Leap pressed while swimming within this many studs of the top leaps out of the water;
	-- deeper, holding it swims up (it started a Leap crouch at 6 studs a second, then launched a leap from the deep)
	swim = { base = 24, surface = 2, leapOut = 4 },
	-- Omnidirectional movement (nate's playtest 2026-11-19: "Add omnidirectional movement. Don't forget about during
	-- flying too"). The hero moves relative to the camera in any direction: in flight the velocity eases straight to
	-- the stick's 3D direction at `flightAccel` (strafe, backpedal, up and down along the camera's pitch) instead of
	-- turning round to it; only a boost along the look keeps the swooping turn. The body faces the camera's look
	-- (or the lock target) while hovering and strafing, and the move once it is fast forward; it leans into the move
	-- (`lean`, degrees at cruise). Gliding drifts toward the stick at `glideAccel`. Underwater the camera's pitch
	-- swims up and down too (`swimVertical` of the swim speed, so the 3D speed stays inside the server's cap), Leap
	-- rises, Down sinks. On the ground a lock turns the body to the target, so strafing and backpedalling circle it.
	omni = {
		-- (nate 2026-11-23, Everything Left 882: "flight needs to be omnidirecitonal", not turn-then-go): every flight
		-- step, boosting too, eases straight to the stick's 3D way; the old swooping turn (a boost along the look
		-- turning at flight.turnRate) is gone (swoop above any dot), and the eases are quicker
		flightAccel = 170, -- studs/s^2 toward the stick's velocity (cruise 60: a full reverse in under a second; was 110)
		boostFlightAccel = 300, -- the same while boosting, so a boost changes way at once (boost 120: about 0.8 s to reverse)
		swoop = 2, -- a boost this close to the camera's look (dot) would keep the swooping turn: never (was 0.8)
		faceTravel = 0.8, -- a boost or dash this close to the camera's look (dot) faces its travel (MoveMath.facesCamera)
		face = 10, -- per second the body turns toward where it faces
		faceMoveAt = 0.75, -- share of cruise speed forward past which a free flier faces its travel
		lean = { forward = 28, side = 22, back = 18 },
		glideAccel = 45, -- studs/s^2 a glide's drift moves toward the stick
		swimVertical = 0.7,
		groundTurn = 12, -- per second a locked hero on the ground turns to face the target
		-- the moves (nate's playtest 2026-11-21: "the movement abilities shouldnt just make you go forward you should
		-- still have freedom to move around"): a dash or launch travel power goes the stick's way when it is pushed
		-- past `push` and more than `keep` degrees off the aim (strafe and back dashes; forward keeps the aim and
		-- the lock), a dash turns toward the stick at `turn` degrees a second while it runs (its speed, so the
		-- server's granted distance, unchanged), a ride steers toward the stick at `ride` a second (air and surf;
		-- the rail at `rail`), and a dash, ride or boost that is not along the look faces the camera and leans
		-- (MoveMath.facesCamera) instead of turning round
		moves = { push = 0.35, keep = 50, turn = 240, ride = 7, rail = 3 },
		-- on foot and in a jump (nate 2026-11-23, third ask: "you still havne't added omnidirectional movement"):
		-- the body faces the camera's flat look while it moves (`turn` a second), so walking back backpedals and
		-- sideways side-steps (HeroAnim runBack, strafeL, strafeR past `sideShare` of the speed to one side) and the
		-- hero never turns round; standing still keeps where it faces; the touch stick the same
		ground = { faceCamera = true, turn = 14, sideShare = 0.6 },
	},
	-- wall grabs in the air (Acrobat and Super-speed): a wall hit within grabAngle degrees of head-on is run or
	-- climbed up, a more glancing one is run along; `regrab` s after leaving a wall the hero may grab one again
	-- (a wall run that timed out is not grabbed again before the hero lands or kicks off with Leap)
	wall = { grabAngle = 40, regrab = 0.25 }, -- everyone swims; surface: studs below the waterline the hero floats at
	-- Feel moves (nate, 2026-11-23, Everything Left 879: "new movement moves ... cinematic and satisfying"; Shared.FeelMath
	-- holds the rules, MoveController plays them, Fx.FeelFx draws and sounds them). Not powers: no unlock, no rank, on
	-- foot. Slide, roll, kick and vault are everyone's; `picks` names the only picks a move is for (nate's scope call:
	-- the pole swing is the Acrobat's, the pound bounce the Leaping pick's, the dolphin leap Super-speed's). Every speed
	-- here sits inside the hero's own server cap (MoveMath.speedCap; tests/feel_test.luau walks each move through
	-- MoveCheck for every pick), so MoveGuard never pulls a hero back for them. Studs and seconds. (tune)
	feel = {
		-- power slide: sprinting (Boost held, or the touch stick at its edge; Super-speed at `minSpeed` or more) and
		-- Down (Ctrl, B, the SLIDE touch button) drops low and slides: `boost` x the entry speed (at most `add` more,
		-- never past the pick's top run plus `add`), held `hold` s, then friction `drag` until `time` s or `endSpeed`.
		-- The body sits `low` studs lower and leans back `lean` degrees, so it passes under low gaps; under a roof
		-- lower than `headroom` the slide carries on (at least `endSpeed`) for up to `maxTime` s. The stick turns it at
		-- `turn` degrees a second. Leap during it hops out keeping the speed (`jump`). The Acrobat's flip stays on Down
		-- when not sprinting.
		slide = {
			minSpeed = 24,
			boost = 1.25,
			add = 12,
			hold = 0.25,
			drag = 22,
			time = 0.9,
			maxTime = 2.5,
			endSpeed = 14,
			low = 1.4,
			lean = 58,
			headroom = 4.6,
			turn = 70,
			cooldown = 0.45,
			-- touch: BOOST still counts as held this long after it lets go, so one thumb sprints on BOOST and slides
			-- across to DOWN (the missions lane's phone pass, 2026-11-23)
			grace = 0.3,
			jump = { up = 46, keep = 1, add = 6 },
		},
		-- landing roll: a landing at `minFall` studs/s down or more while moving at least `minFlat` flat rolls on
		-- instead of stopping: on its own with the stick held, or when Leap is tapped up to `near` studs above the
		-- ground (`tapFall` down is enough then) or within `late` s after touching down. The roll lasts `time` s,
		-- starting at `keep` x the landing's flat speed (at most `max`) and easing to the run. No superhero kneel, no
		-- time beat: the hero is up and running.
		roll = {
			minFall = 45,
			tapFall = 25,
			minFlat = 12,
			stick = 0.3,
			near = 7,
			late = 0.15,
			time = 0.5,
			keep = 0.9,
			max = 70,
			carry = 0, -- share of its own speed a roll still has at its end (1 at travel speed: Shared.Momentum)
		},
		-- wall kick-jump: in the air within `reach` studs of a wall, Leap kicks off it up `up` and out `out`, keeping
		-- `keep` of the speed along the wall; `max` in a row, then the hero must touch the ground. Not before `minAir` s
		-- off the ground. The Leaping pick's bounces and the Acrobat's wall kicks win where they apply.
		kick = { reach = 3.4, up = 48, out = 34, keep = 0.5, max = 2, minAir = 0.12, gap = 0.2 },
		-- ledge vault: running at `minSpeed`+ at an obstacle whose top is `low` to `high` studs above the feet (a car,
		-- a low wall, a railing, a roof lip you can just reach) within `reach` studs ahead vaults it with a hand plant
		-- instead of bonking: over it when there is ground within `drop` below its top `depth` studs past the near face
		-- (a thin thing), else onto its top. The arc takes `time` s, rises `clear` over the top, and leaves at the
		-- entry speed (at least `exit`). Under `low` the Humanoid steps it as before.
		vault = {
			minSpeed = 10,
			reach = 3.5,
			low = 2.4,
			high = 7,
			depth = 4,
			drop = 9,
			clear = 1.6,
			time = 0.34,
			least = 0.1, -- (2026-12-25) a vault at travel speed takes no less than this
			exit = 18,
			cooldown = 0.5,
		},
		-- ground-pound bounce (Leaping): Leap pressed within `window` s after a pound (or a fall of `diveFall`+ studs/s)
		-- lands, or up to `early` s before, bounces straight up at `up[n]` (each bounce in a row higher, `chainGap` s to
		-- keep the chain), keeping `keep` of the flat speed. A rhythm reward: a tap inside `perfect` s is a PERFECT one.
		bounce = {
			picks = { "leap" },
			window = 0.3,
			early = 0.15,
			perfect = 0.1,
			diveFall = 90,
			up = { 110, 125, 140 },
			perfectAdd = 8,
			keep = 0.5,
			chainGap = 1.2,
			-- the fixed words FeelFx pops over the hero (UI words, no free text): each bounce in a row, a perfect one
			words = { chain = { "BOUNCE!", "DOUBLE!", "TRIPLE!" }, perfect = "PERFECT!" },
		},
		-- dolphin leap (Super-speed): swimming at `minShare` of the swim speed or more within `surface` studs of the
		-- top, Leap arcs out of the water: flat `flat` x the swim speed, up `up` plus `chainAdd` a leap in a row (up to
		-- `chainMax` of them, `chainGap` s between) so they chain. Only from the surface: deep water keeps the sea rules
		-- (Leap rises, Down sinks).
		dolphin = {
			picks = { "speed" },
			minShare = 0.6,
			surface = 3,
			flat = 1.3,
			up = 48,
			chainAdd = 6,
			chainMax = 3,
			chainGap = 1.4,
			cooldown = 0.35,
		},
		-- lamp-post swing (Acrobat): running or leaping past a pole (a street lamp, traffic light, power pole, dock
		-- light, flag pole: `pieces`, tagged `tag` on the device) within `reach` studs at `minSpeed`+ with Leap held
		-- catches it and swings round at `radius` studs (angular speed from the entry speed, at least `spinMin`
		-- degrees a second), `turn[1]` to `turn[2]` degrees: letting go of Leap past turn[1], or the stick lined up with
		-- the way out, flings out at `fling` x the entry speed plus `add` (inside the Acrobat's cap) and up `up`.
		pole = {
			picks = { "acrobat" },
			reach = 4.5,
			minSpeed = 18,
			radius = { 2.2, 3.6 },
			spinMin = 300,
			turn = { 180, 270 },
			fling = 1.2,
			add = 10,
			up = 26,
			cooldown = 0.6,
			tag = "SwingPole",
			pieces = { "Pole", "SignalPole", "OldPost", "PowerPole", "DockMast", "FlagPole" },
		},
		-- car and tram surfing (nate, 2026-11-23, Everything Left 879, the rest of his movement list; Shared.RideMath,
		-- RideService, Controllers.RideClient). A `picks` hero landing on (or zipping onto) a moving vehicle's roof rides
		-- it: the ambient traffic cars each device drives (Fx.CityLife; other devices draw the car under the rider) and
		-- the server's moving vehicles tagged `tag` (the escorts, the towed car, the runaway tram). The feet catch the
		-- roof `catchBelow` under to `catchAbove` over it, `inset` inside its edge, falling no faster than `maxFall`.
		-- Standing, the stick walks the roof at `walk`; a brake or a turn harder than `standGrip` studs/s^2 throws a
		-- standing rider off (`throwUp` up, the vehicle's speed kept); Down held crouches and holds on through
		-- anything (`crouchGrip`). Leap jumps off keeping `jump.keep` of the vehicle's speed, plus `jump.add` along the
		-- stick and `jump.up` up. No catch for `cooldown` s after leaving one. A traffic car's roof is `car.roof` over
		-- its root, `car.size` across (x, z). The server lets a rider move as fast as a vehicle may go (`maxSpeed`,
		-- above the traffic's flee speed) plus the jump, for the ride and `grantKeep` s after, and checks every `check`
		-- s that the rider is over a real road lane (a traffic car: `lane` studs either side of a lane's middle, at
		-- `height` over the street) or the tagged vehicle's roof (its footprint plus `slack`, grown by `lagSpeed` s of
		-- its speed); a rider who is not simply stops riding there, never pulled back. (tune)
		surf = {
			picks = { "swing" },
			tag = "Surfable",
			catchAbove = 3.2,
			catchBelow = 1.4,
			inset = 0.4,
			maxFall = 140,
			walk = 7,
			standGrip = 34,
			crouchGrip = 999,
			throwUp = 22,
			jump = { up = 54, keep = 1, add = 12 },
			cooldown = 0.7,
			car = { roof = 4.6, size = { 5.4, 10.2 } },
			maxSpeed = 60,
			grantKeep = 2.5,
			check = 0.5,
			slack = 6,
			lagSpeed = 0.4,
			lane = 6,
			height = { 2, 12 },
			-- the words on the touch buttons and the toast lines (UI words, no free text)
			words = { leap = "JUMP OFF", down = "HOLD ON" },
		},
		-- hero carry (nate, 2026-11-23, Everything Left 879; Shared.RideMath, RideService, Controllers.RideClient): a
		-- flying hero (the Flight pick, or anyone in a Weightless buff) presses Grab (B, or taps CARRY over the mate)
		-- within `reach` studs of a squadmate; the mate gets a card for `askLife` s and accepts with one tap. The carried
		-- hero hangs under the carrier's arms (`hold`: the carried root's offset on the carrier's root, studs), rising
		-- into it over `snap` s; the carrier flies at `scale` of its speed. Either lets go with Grab or Leap; the carry
		-- also ends on a stun from damage, Downed, a server move of either hero (a mission pocket, fast travel, respawn),
		-- PvP flags that do not match, leaving the squad, landing for `landedFor` s, or after `maxTime` s. The server
		-- checks every `check` s that the carried hero is within `leash` studs of where the carrier was in the last
		-- `lag` s (both devices' lag), and lets the carried hero move as fast as the carrier may fly, for the carry and
		-- `grantKeep` s after (the fall keeps the speed). `cooldown` s between asks. (tune)
		carry = {
			reach = 12,
			askLife = 10,
			hold = { 0, -4.4, -0.8 },
			snap = 0.35,
			scale = 0.85,
			maxTime = 75,
			landedFor = 1.5,
			check = 0.25,
			leash = 16,
			lag = 0.6,
			grantKeep = 3,
			cooldown = 2,
			-- the words on the prompt and the touch buttons (UI words, no free text)
			words = { ask = "CARRY", leap = "LET GO", catch = "LET GO" },
			-- the server's notes (RideNote keys; %s is a hero name). Fixed text, no free text.
			lines = {
				mate = "Only squadmates can be carried",
				fly = "Take off first to carry a squadmate",
				busy = "Not right now",
				flag = "Your PvP flags must match to carry",
				far = "Get closer to carry",
				wait = "Wait a moment",
				asked = "Asked %s to hang on",
				declined = "%s would rather walk",
				gone = "The ask ran out",
				on = "Carrying %s: Grab or Leap lets go",
				held = "%s has you: Grab or Leap lets go",
				downed = "Dropped!",
				moved = "Let go",
				stun = "Knocked loose!",
				time = "Arms tired: let go",
				landed = "Set down",
				let = "Let go",
				throwOn = "You have %s: ATTACK throws them!", -- (2026-12-25, the team throw: Config.Brawl.team)
				throwHeld = "%s is winding up to throw you!",
				throwAsked = "Asked %s if you can throw them",
			},
		},
	},
}
