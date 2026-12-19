--!strict
-- Duel: the smart hero-fighter brain for every enemy hero (nate 2026-12-18: "they should fight like they have the
-- camera too ... keep in mind all the different outcomes, and the destruction around them. shouldnt glitch out on
-- any destruction and should cause their own destruction. make them smart"). Pure data; Shared.DuelBrain decides,
-- Shared.DuelSim carries it out inside EnemySim, EnemyService turns it on for the hero-like robots (the famous fakes,
-- the costumed villains, evil twins, dresses, rivals and the nemesis), never for creatures.
-- An enemy hero fights like a player locked on with the duel camera: it faces its target, circles at its own
-- spacing (flipping direction now and then), dashes in for a combo of plain strikes (each with the strike tell, so
-- BLOCK counters it), dashes out, pokes with its power's shots, sets off its power's area moves (a warning ring
-- first), blocks or sidesteps a hero's attack after a human-length reaction, counters a blocked blow, and saves a
-- super for when it lands. It adapts: a hero in the air (it flies up or shoots), in the water (it holds the shore
-- and shoots), a second hero joining (area moves, more spacing, the one hurting it most), losing (it backs off,
-- blocks more, a desperation super), winning (it presses). Nothing is frame perfect: every read waits the tier's
-- reaction time, every shot has aim error, every heavy move shows a warning. NATE TO TUNE: every number here.
return {
	on = true,
	-- difficulty by the robot's level (the first row whose upTo it is under): reaction time to a hero's attack (s),
	-- the chance it blocks or sidesteps that attack, how many strikes a combo runs, aim error (degrees), how often it
	-- rethinks (s) and how much it presses (0..1, the chance it goes in rather than holds its spacing)
	tiers = {
		{
			upTo = 9,
			react = 0.55,
			block = 0.22,
			dodge = 0.18,
			combo = 2,
			aimErr = 8,
			think = 0.4,
			press = 0.45,
		},
		{
			upTo = 19,
			react = 0.45,
			block = 0.32,
			dodge = 0.25,
			combo = 3,
			aimErr = 6,
			think = 0.33,
			press = 0.5,
		},
		{
			upTo = 34,
			react = 0.36,
			block = 0.42,
			dodge = 0.32,
			combo = 3,
			aimErr = 5,
			think = 0.28,
			press = 0.56,
		},
		{
			upTo = 999,
			react = 0.28,
			block = 0.52,
			dodge = 0.4,
			combo = 4,
			aimErr = 4,
			think = 0.22,
			press = 0.62,
		},
	},
	-- fighting personalities (Config.Rivals picks one per rival; the fakes and twins are balanced unless set):
	-- press, block and dodge add to the tier's, combo adds strikes, range scales its spacing, poke is the chance it
	-- shoots from range when it could, area the chance it reaches for an area move, retreat the health share it
	-- backs off at, super the health share of its target it saves a super for (0: whenever it lands)
	personalities = {
		balanced = {
			press = 0,
			block = 0,
			dodge = 0,
			combo = 0,
			range = 1,
			poke = 0.35,
			area = 0.3,
			retreat = 0.3,
		},
		aggressive = {
			press = 0.2,
			block = -0.12,
			dodge = -0.05,
			combo = 1,
			range = 0.75,
			poke = 0.15,
			area = 0.3,
			retreat = 0.15,
		},
		evasive = {
			press = -0.12,
			block = 0,
			dodge = 0.2,
			combo = -1,
			range = 1.3,
			poke = 0.55,
			area = 0.25,
			retreat = 0.4,
		},
		trickster = {
			press = 0.05,
			block = -0.05,
			dodge = 0.25,
			combo = 0,
			range = 1.1,
			poke = 0.4,
			area = 0.35,
			retreat = 0.35,
			flank = true, -- it circles to the hero's back before it goes in
		},
		tank = {
			press = 0.1,
			block = 0.25,
			dodge = -0.15,
			combo = 0,
			range = 0.8,
			poke = 0.15,
			area = 0.4,
			retreat = 0.1,
		},
		sniper = {
			press = -0.2,
			block = 0,
			dodge = 0.12,
			combo = -1,
			range = 1.7,
			poke = 0.75,
			area = 0.2,
			retreat = 0.45,
		},
		showboat = {
			press = 0.1,
			block = 0.05,
			dodge = 0.1,
			combo = 1,
			range = 1,
			poke = 0.3,
			area = 0.45,
			retreat = 0.25,
		},
		berserker = {
			press = 0.3,
			block = -0.2,
			dodge = -0.1,
			combo = 2,
			range = 0.7,
			poke = 0.1,
			area = 0.35,
			retreat = 0,
		},
	},
	-- its spacing (studs): a melee kit circles at `melee`, a ranged one at `ranged`; it goes in from `engage` out
	ranges = { melee = 7, ranged = 26, engage = 11, strike = 7.5, far = 60, ally = 40 },
	-- damage coefficients (on Config.Enemies.scale, like every robot hit): a plain strike, the combo's last blow, a
	-- shot, an area move, a rush down a lane, a drop from the air, a counter and the super. Tuned so a duelist's
	-- damage a second on a standing hero sits in the famous fakes' band (tests/duel_test.luau)
	coeff = {
		strike = 0.36,
		ender = 0.68,
		shot = 0.58,
		heavy = 0.86,
		blast = 0.95,
		rush = 0.86,
		drop = 1.05,
		counter = 0.65,
		super = 2.2,
	},
	-- timing (s): between strikes, the strike's tell (CombatClient's counter cue), the ender's longer tell, a shot's
	-- wind-up, the warnings of an area move, a rush lane, a drop ring and the super, the stand after a heavy move
	timing = {
		strikeGap = 0.5,
		tell = 0.34,
		enderTell = 0.48,
		shotWind = 0.38,
		blastWarn = 0.75,
		rushWarn = 0.55,
		dropWarn = 1.0,
		superWarn = 1.2,
		recover = 0.55,
		after = 0.35, -- a beat after a combo before it rethinks
		volleyGap = 0.3, -- between a ranged fighter's volley shots
	},
	-- cooldowns (s) of each move kind, and how long it holds a block or sidesteps
	cooldowns = {
		shot = 2.4,
		heavy = 5,
		blast = 8,
		rush = 7,
		drop = 10,
		dash = 1.4,
		dodge = 2.2,
		block = 1.4,
	},
	block = { hold = 0.7, cut = 0.65, front = 170, counterFor = 0.9 },
	dodge = { dist = 10 },
	-- a fighter planted on one spot over `after` s (back-to-back combos, holding its spacing) steps round its foe
	-- for `step` s before its next combo, the way a player keeps moving
	reposition = { after = 1.6, step = 0.6 },
	dash = { dist = 16, back = 12 },
	-- the super's meter: a share for each point of damage dealt or taken as a share of its own max health, and
	-- the floor: it never fires its first super before this many seconds into the fight
	meter = { dealt = 2.5, taken = 2, perSecond = 0.028, firstAfter = 12 },
	super = { range = 70, radius = 22, width = 12 },
	-- destruction it causes itself (BuildingService.hit's structure damage and radius): an area move, a rush that
	-- meets a wall, a drop, the super, a launched hero's wall (ImpactService already throws heroes through walls),
	-- and the punch through a wall it is stuck behind
	smash = {
		blast = { dmg = 1400, r = 10 },
		rush = { dmg = 1800, r = 8 },
		drop = { dmg = 2200, r = 12 },
		super = { dmg = 3500, r = 18 },
		punch = { dmg = 1600, r = 7 },
	},
	-- staying out of the wreckage: a ground fighter steps up at most stepUp; inside a heap or a fallen piece up to
	-- hopUp above its feet it hops on top, else it looks for open floor on rings round it; it falls at `fall` studs/s
	-- when the floor under it goes; `stuck` s without getting anywhere while it wants to move: it hops, punches the
	-- wall in its way or goes round
	safe = {
		stepUp = 2.5,
		hopUp = 16,
		rings = { 3, 5, 8, 12, 18, 26 },
		fall = 70,
		stuck = 1.1,
		minMove = 1.5,
	},
	-- (gaps129, 2026-12-19; nate: "the superheroes dont share any mobility powers ... you have to make them fight
	-- differently") every enemy hero moves with one of the players' own mobility picks (Config.Move.mobilityOrder) and
	-- its path's travel power, and fights by it (Shared.DuelMoves plans each move, Shared.DuelSim carries it out):
	-- closing in and getting away, going round to a hero's side or back, attacking from the air, running down a hero
	-- who runs, and getting back in after a knockback. A rival's pick is its `mob` (Config.Rivals); a famous fake's its
	-- `mob` (Config.Enemies); anyone else's comes from its path (byPath), and a flying suit always flies. Speeds,
	-- heights and reaches are the players' own (Config.Move) times the pick's `pace`, so a hero can read and answer
	-- them. NATE TO TUNE: every number here.
	mobility = {
		on = true,
		byPath = {
			Volt = "speed",
			Frost = "speed",
			Fire = "flight",
			Earth = "leap",
			Tide = "swing",
			Blade = "acrobat",
			Gunslinger = "swing",
			Gadgeteer = "swing",
			Shadow = "acrobat",
			Titan = "leap",
			Martial = "acrobat",
			Juggernaut = "leap",
			Beast = "leap",
			Pulse = "flight",
			Mind = "flight",
			Spirit = "flight",
			Light = "flight",
			Colossus = "leap",
			Nature = "swing",
			Time = "acrobat",
			Dark = "flight",
			Sound = "speed",
			Morph = "leap",
			Reality = "flight",
			Magnet = "flight",
			Mimic = "swing",
			Energy = "speed",
			Gale = "flight",
		},
		-- a suit that cannot fly with a flying pick moves on its swoop-like leaps (the evil twin's rule)
		grounded = { flight = "leap" },
		every = 2.6, -- s between two mobility moves (a pick's own `every` wins)
		failWait = 1, -- s before it tries again after a move found no way (a wall, no roof, the edge)
		area = 240, -- a rival in the open city keeps within this many studs of where its duel began
		edge = 4, -- studs every target stays inside a room's walls (Enemy.bounds) or the area
		fleeSpeed = 12, -- a hero moving away faster than this (studs/s), past its spacing, is running off
		knock = 2.2, -- s after a knockback ends that it still counts as knocked back (to get back in)
		-- every attack from the air shows its landing ring at least react + radius / run s first (Config.Enemies
		-- telegraph: a phone player's reaction and the run out of it)
		warn = { react = 0.45, run = 20 },
		-- each pick: pace (share of the players' own speeds), aerial (its attack from the air: radius, damage kind
		-- in Config.Duel.coeff, the destruction row in Config.Duel.smash, distances it is used from, its cooldown),
		-- flank (the chance it goes round to a hero's side or back when it could), reachUp (the most it rises to a
		-- hero over it), recover (air: it rights itself in the air `after` s into a knockback; else it lands and gets
		-- back in after `delay` s)
		kits = {
			flight = {
				pace = 0.75, -- of Config.Move.flight's cruise and boost
				hover = 12, -- studs over its hero it fights from (a ranged flyer; a melee one comes down to strike)
				escape = { up = 34, away = 46 },
				aerial = {
					radius = 7,
					coeff = "drop",
					smash = "blast",
					min = 12,
					max = 70,
					every = 7,
					rate = 0.8,
				},
				closeFrom = 20, -- studs out it goes in with its mobility rather than on foot
				restless = 0.35, -- the chance it moves (round, or in from the air) before a volley or combo
				flank = 0.35,
				reachUp = 400,
				recover = { air = true, after = 0.25 },
				every = 2.4,
			},
			speed = {
				pace = 0.6, -- of Config.Move.mobility.speed's sprint and wall run
				orbit = 1.5, -- its circling speed over its run
				orbitR = 14, -- and the least it circles at
				escape = { away = 60 },
				aerial = {
					radius = 5,
					coeff = "rush",
					smash = nil,
					min = 10,
					max = 34,
					every = 7,
					rate = 0.3,
				},
				closeFrom = 14, -- studs out it goes in with its mobility rather than on foot
				restless = 0.5, -- the chance it moves (round, or in from the air) before a volley or combo
				flank = 0.45,
				reachUp = 90,
				recover = { air = false, delay = 0.35 },
				every = 1.8,
			},
			leap = {
				pace = 1, -- Config.Move.mobility.leap's apex, range and pound as they are (gravity: airGravity)
				arc = { min = 12, max = 60 },
				escape = { away = 60 },
				aerial = {
					radius = 12,
					coeff = "drop",
					smash = "drop",
					min = 16,
					max = 90,
					every = 7,
					rate = 0.85,
				},
				closeFrom = 26, -- studs out it goes in with its mobility rather than on foot
				restless = 0.25, -- the chance it moves (round, or in from the air) before a volley or combo
				flank = 0.25,
				reachUp = 90,
				recover = { air = false, delay = 0.45 },
				every = 3,
			},
			acrobat = {
				pace = 1, -- Config.Move.mobility.acrobat's jumps, flips and climb
				escape = { away = 40 },
				aerial = {
					radius = 5,
					coeff = "heavy",
					smash = nil,
					min = 8,
					max = 30,
					every = 5,
					rate = 0.7,
				},
				closeFrom = 18, -- studs out it goes in with its mobility rather than on foot
				restless = 0.45, -- the chance it moves (round, or in from the air) before a volley or combo
				flank = 0.55,
				reachUp = 70,
				recover = { air = true, after = 0.2 },
				every = 2,
			},
			swing = {
				pace = 0.7, -- of Config.Move.mobility.swing's swing and zip speeds
				sag = 16, -- how far the swing dips under its ends
				escape = { away = 70 },
				aerial = {
					radius = 6,
					coeff = "heavy",
					smash = nil,
					min = 14,
					max = 60,
					every = 6,
					rate = 0.75,
				},
				closeFrom = 22, -- studs out it goes in with its mobility rather than on foot
				restless = 0.4, -- the chance it moves (round, or in from the air) before a volley or combo
				flank = 0.4,
				reachUp = 120,
				recover = { air = true, after = 0.25 },
				every = 2.4,
			},
		},
	},
	-- an enemy hero's health and damage over the robot it rides on (a rival is a costumed suit at the fakes' tier)
	hpMult = 1,
	-- a duel between two robots (capture scenes and the Dev panel): each targets the other, hits land on the robot
	spar = { base = 300000 },
	-- the capture mode's staged scenes (Studio only: the Dev panel's CAPTURE page, DevService "scene n"): two rivals
	-- set on each other `ahead` studs in front of the hero (`up` studs up for fliers), `hp` times their health so a
	-- take lasts, or one rival on you (`you`). Pick a spot between tall buildings for the destruction.
	capture = {
		scenes = {
			{ name = "Sky duel", a = "Dawnstrike", b = "Hollowcrown", ahead = 40, up = 30, hp = 4 },
			{ name = "Street brawl", a = "GraniteVow", b = "IroncladRuin", ahead = 35, up = 0, hp = 5 },
			{ name = "Blade duel", a = "Steelsong", b = "Razorwake", ahead = 30, up = 0, hp = 4 },
			{ name = "Speed clash", a = "Arcline", b = "Gutterstorm", ahead = 40, up = 0, hp = 4 },
			{ name = "Fire and ice", a = "Embersaint", b = "Hexfrost", ahead = 45, up = 25, hp = 4 },
			{ name = "Rival on you", a = "Cinderjaw", you = true, ahead = 30, up = 0, hp = 2 },
		},
		gap = 24, -- studs between the two when they start
	},
}
