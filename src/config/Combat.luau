-- Hit resolution (spec: Movement and combat rules > Hit resolution). (tune)
return {
	-- flyers within reach (nate 2026-11-23, Everything Left 883: "i cant even film radiant because i hurt him while
	-- he was in mid air and i dont have flight"): a stunned or toyed flyer drops (`fall` studs/s) to `above` over the
	-- ground under it (it no longer freezes in the air out of reach), and a flyer that has hung more than `high`
	-- studs over the ground for `after` s while its hero is on the ground comes down beside it (`low` over the floor)
	-- for `stay` s, so a hero with no flight can always finish any flying fight (Radiant, Skylance, every flyer)
	-- bosses easier to hit (nate 2026-11-23, Everything Left 883: "i can barely hit this dude radiant"): a mini-boss
	-- or boss robot's hit body is its radius x `mult` + `pad` studs for every shot, cone and blast (EnemySim.candidates)
	bossHit = { mult = 1.5, pad = 1.5 },
	flyerReach = { fall = 40, above = 2.5, high = 14, after = 3, low = 4, stay = 4 },
	useRate = 12, -- Combat.Use per second
	-- the superhero pass (nate 2026-11-23: "my powers do barely any damage", "I want to FEEL like a superhero"): a
	-- power's hits on robots (not weapons, not PvP) x this by slot. Power skills averaged coeff 0.66 against the
	-- weapons' 1.39; x2.4 puts them near 1.6, above the weapons; basics 0.59 -> about 0.83; supers 1.42 -> about 2.3
	powerDamage = { basic = 1.4, skill = 2.4, super = 1.6 },
	cooldownLeeway = 0.1,
	-- (polish pass 3, 2026-11-23) a combo string's press may reach the server this much later than the 1.0 s gap on the
	-- device and still count as the next hit (AbilityRules.comboClaim): network jitter no longer restarts a string
	comboSlack = 0.3,
	rewindMax = 0.15, -- seconds the attacker's position is rewound for lag
	historyRate = 30, -- position samples per second, 1 s kept
	historyKeep = 1.0,
	resultRadius = 150, -- Combat.Result goes to players this close
	resultRate = 10, -- batches per second
	aimSlack = 15, -- degrees: the server accepts a target hint this far off the aim line
	reachSlack = 6, -- studs added to every range check for lag
	hitPause = 0.06, -- hit-stop on your hits (was 0.03; nate 2026-11-17: "make hits weighty")
	critPause = 0.11, -- crits and heavy hits (was 0.05)
	-- Weighty hits (nate, 2026-11-17: flash, turn the enemy white, sound, particles, knockback, shake and
	-- freeze). Every non-tick hit you land: the robot flashes white (Config.Fx.hitFlash), freezes in place for
	-- the hit-stop with you, then flinches away from the hit while the server knocks it back a little; a thud
	-- plays (Config.Audio.impact), sparks spray out of the hit and the camera shakes. Heavy (coeff >=
	-- heavyCoeff) and crit hits do all of it bigger. Reduce flashing turns off the shake and freeze.
	weight = {
		knock = 1.5, -- studs the server pushes a robot on a normal hit (not ticks; robots immune to knockback skip it)
		knockHeavy = 4, -- heavy or crit hits
		flinch = 0.18, -- seconds the drawn robot recoils after the freeze
		flinchStuds = 1, -- how far the drawn body jolts back (and springs back) on a normal hit
		flinchHeavy = 2,
		flinchTilt = 14, -- degrees it rocks back (doubled on heavy hits)
		shake = { 0.07, 0.22 }, -- camera shake {time, amount} on a normal hit
		shakeHeavy = { 0.16, 0.55 },
		sparks = 6, -- sparks sprayed out of the hit (heavy: x2), from the device's debris budget
		sparkLife = 0.35,
		thudGap = 0.05, -- at most one thud this often (multi-hits stay clean)
	},
	-- Hit feel (missions lane 2026-11-23, Everything Left 839; nate: "game just isnt satisfying to play besides flying
	-- through buildings"; Shared.HitFeel). Every hit on a robot gets a reaction class by its strength (Shared.HitFeel.react):
	-- tick (a field's or channel's tick: a flash only), light (basics and jabs: a flinch), heavy (most skills, crits of
	-- a light: a stagger), launch (heavies, charged hits and supers: a launch), juggle (a hit on a robot already in the
	-- air) and finisher (the killing blow). Each class sets the hit-stop (you and the robot freeze together), the
	-- camera's shake {time, amount}, its kick (studs it jolts along the hit), the FOV punch and the robot's squash
	-- (share it squashes down on the hit). Reduce flashing drops stop, shake, kick and punch; Camera motion scales them.
	-- light and heavy keep the weighty hits' numbers above (hitPause, critPause, weight.shake, punchHit). (tune)
	feel = {
		classes = {
			tick = { stop = 0, shake = { 0, 0 }, kick = 0, punch = 0, squash = 0.04 },
			light = { stop = 0.06, shake = { 0.07, 0.22 }, kick = 0.12, punch = 0.012, squash = 0.1 },
			heavy = { stop = 0.11, shake = { 0.16, 0.55 }, kick = 0.3, punch = 0.03, squash = 0.18 },
			launch = { stop = 0.13, shake = { 0.18, 0.6 }, kick = 0.4, punch = 0.035, squash = 0.24 },
			juggle = { stop = 0.08, shake = { 0.1, 0.3 }, kick = 0.2, punch = 0.02, squash = 0.12 },
			finisher = { stop = 0.16, shake = { 0.22, 0.7 }, kick = 0.5, punch = 0.04, squash = 0.3 },
		},
		order = { "tick", "light", "heavy", "launch", "juggle", "finisher" },
		-- the knock kinds (Config.Combat.knock.kinds) that throw a robot: a hit of one of them reads as a launch
		launchKinds = { heavy = true, charged = true, super = true, swing = true, thrown = true },
		-- (2026-12-25) and the ones too big to hold up an air combo: they throw the robot away as they always did
		slams = { charged = true, super = true, thrown = true },
		-- caps: one hit-stop is at most `stop` s; hit-stops spend from a bucket of `bucket` s that refills `refill` s a
		-- second, so a hail of multi-hits never freezes the game (a stop under `minStop` is skipped); the kick at most
		-- `kick` studs, the punch at most `punch`, the shake at most `shake`
		caps = {
			stop = 0.2,
			bucket = 0.32,
			refill = 0.4,
			minStop = 0.02,
			kick = 0.6,
			punch = 0.05,
			shake = 0.8,
		},
		-- the combo counter (Ui.ComboHud): your hits on robots chain while each lands within `window` s of the last; it
		-- shows from `show` hits, each tier's word once as the count passes it; every hit after the first grows the
		-- damage numbers and lifts the hit sound's pitch `step` (at most `max` more), so a chain ramps up
		combo = {
			window = 2.2,
			show = 3,
			tiers = {
				{ 5, "NICE!" },
				{ 10, "GREAT!" },
				{ 20, "SUPER!" },
				{ 35, "HEROIC!" },
				{ 60, "UNSTOPPABLE!" },
			},
			step = 0.025,
			max = 0.3,
		},
		-- juggles: a hit on a robot already thrown pops it up again from where it is (EnemySim.juggle): `lift` studs,
		-- `dist` along the hit at `speed`; at most `max` pops an air time, then the next hit spikes it down (no pop)
		juggle = { max = 4, dist = 5, lift = 7, speed = 32 },
		-- how a thrown robot comes down (EnemySim, the server's): landing at `bounce.minSpeed` studs/s or more it bounces
		-- once (a small arc on along the throw); then at `slide.minSpeed` or more it skids on along the ground; a landing
		-- at `down.minSpeed` or more leaves it knocked down (a stun of `down.time` s: it lies there, then gets up). A wall
		-- that holds splats it (Config.Combat.knock.wallStun, the stagger it already had)
		land = {
			bounce = { minSpeed = 64, dist = 7, lift = 4, speed = 34 },
			slide = { minSpeed = 40, dist = 6, speed = 24 },
			down = { minSpeed = 40, time = 0.9 },
		},
		-- robots wearing down (EnemyRenderer, near the camera; never blood, machines only): smoke from under the shell
		-- below `smokeBelow` of health (not on the low preset), a limp below `limpBelow` (the stride drops `limp` on
		-- one side and the body dips), the stun spin `spin` degrees a second when stunned
		wear = { smokeBelow = 0.35, limpBelow = 0.25, limp = 0.55, dip = 0.25, spin = 220 },
		-- the killing blow: the finisher class above; the last robot of a fight (no other robot within `waveNear`
		-- studs of you and at least `waveMin` robots you downed in the last `waveWindow` s) slows time a beat (FinisherFx
		-- "waveClear"); the robot bursts into up to `parts` of its own pieces by preset (its head, arms, chest plates),
		-- inside the debris budget
		finisher = { waveNear = 90, waveMin = 2, waveWindow = 25, parts = { low = 2, medium = 4, high = 6 } },
		-- the hero's own hurt: a hit taking `heavy` of your health or more opens a grace of `time` s in which robot and
		-- boss hits do `mult` of their damage (no stun-lock deaths to a pack); the hurt shake is at most `shake`
		grace = { heavy = 0.12, time = 0.6, mult = 0.5, shake = 0.45 },
		-- dodges: the power slide's start and the landing roll make robot, boss and PvP attacks miss for `slide` and
		-- `roll` s (MoveEvade, the server's own clock), at most once every `cooldown` s (the flip and Barrel Roll keep
		-- their own windows)
		evade = { slide = 0.25, roll = 0.3, cooldown = 0.9 },
	},
	punchHit = 0.012, -- camera FOV kick on your hits (CameraController.punch; clash uses its own)
	punchHeavy = 0.03,
	-- Hold to aim and charge (overhaul plan step 3; Shared.ChargeRules). A skill or super key shows its aim
	-- while held and casts on release. Damaging skills (not channels, buffs, summons, dashes or supers) also
	-- charge: from `start` to `full` seconds held, up to +damage and +size. The server times the hold itself
	-- (CombatCharge at the press), so a client can claim no more than it held.
	charge = {
		start = 0.25,
		full = 1.2,
		damage = 0.2,
		size = 0.15,
		maxHold = 4,
		leeway = 0.15,
		early = 0.35, -- (polish pass 12) a skill held this close to ready still aims and charges; more, the press waits
		powerSlow = 0.6,
		-- the charge look (Fx.ChargeFx, 2026-11-20): the path's motes every `slow` s at the start down to every
		-- `fast` s when full (the first after `first` s), and the full charge's shock ring radius
		motes = { first = 0.12, slow = 0.32, fast = 0.1, ring = 5 },
	},
	-- H2 charge-up powers (spec: Hero MMO features): rows in Config.Abilities with charge = { max, mult, grow }
	-- charge further (1x to 2.2x, up to 1.5x size, a full charge breaks a block) and slow the hero to
	-- powerSlow while charging; an interrupt cancels them (Config.Guard.interrupt)
	numbers = { stackTime = 0.35 }, -- Client: damage numbers on one target merge for this long
	outOfCombat = 5, -- seconds since the last hit or cast: loadouts can change (until safehouses in M4)
	echoDelay = 0.5, -- Aftershock, Shockwave and other echo capstones land this long after
	tauntTime = 2, -- Bruiser hits make the target attack the Bruiser this long
	heavyCoeff = 2.5, -- hits this heavy shake the camera and count as heavy (spec: Clash moments)
	maxFields = 40, -- fields alive on the server at once
	-- the Rogue rework (2026-11-21, Shared.RogueRules): server-run constructs (Sentry Construct, Drone Buddy, Mirror
	-- Clones, Card Trap) and decoys are capped per hero and per server, the oldest going first, so a crowd of
	-- Engineers and Tricksters stays inside the server's and the phones' budgets
	rogue = { constructsPerHero = 3, constructsServer = 24, decoysPerHero = 3, decoysServer = 32 },
	-- Magnetism (2026-11-21, ThrowService.fling and vortex): the most street things one Repel Wave hurls and one Iron
	-- Maelstrom drags up (each one a ThrowFly every device flies, inside the throw caps the phones already budget);
	-- `lift` is how high the maelstrom's ball rides over its centre
	magnet = { flingMax = 5, vortexMax = 6, lift = 16, spread = 5 },
	wallLife = 5,
	parryRiposteRadius = 12,
	-- Eye beams (nate 2026-11-21 03:04Z: "Yes we should have eye beams for sure"; Everything Left 769; Shared.EyeBeams):
	-- a per-hero style pick (POWERS screen: BEAMS FROM HANDS or EYES, saved as the character's beamFrom) that fires
	-- these beam and ray powers from the eyes. Purely a look: the same damage, range, cooldown and cost; only where
	-- the beam starts moves, from the chest (+1.5 up) to the eyes, and the server aims from that same point with
	-- the same lag rewind. Weapon beams (the Blaster's Overcharge Beam, the Arm Cannon's Mega Beam) fire from the
	-- weapon and stay there.
	eyeBeam = {
		abilities = {
			LightLance = true, -- Light basic
			PrismBeam = true, -- Light skill (its first ray; the splits jump from the target)
			FreezeBeam = true, -- Frost held beam
			KiBlast = true, -- Martial Dragon Blast
			HeavenfallBeam = true, -- Martial super
			PsiBolt = true, -- Mind basic
		},
		-- the eye point from the root's centre (studs at body scale 1, x the body's scale): up and along the flat aim
		up = 1.72,
		forward = 0.62,
		apart = 0.22, -- each eye this far left or right of the centre
		eyeUp = 0.12, -- the eyes above the head's centre (the client places them on the Head part)
		maxScale = 4, -- the body scale the server trusts at most (Grow's giant is 2.4)
		merge = 3.5, -- studs out where the twin beams meet (at most half the beam's length)
		twinWidth = { 0.18, 0.55 }, -- each twin's width at the eye and at the merge
		-- the eye glow: `size` studs glowing eyes, swelling to `windupSize` over a wind-up, a `flare` studs lens streak
		-- and a PointLight of `light` range; masks and helmets push the glow out to their front (EyeBeamFx)
		glow = { size = 0.32, windupSize = 0.7, flare = 2.4, light = 8, life = 0.25 },
		-- the pose: HeroAnim's eyeCast (a head-forward stare), eyeChannel (held beams) and eyeWindup (fists back, head
		-- down, then up). Particle counts follow the device's FxLib budget (QualityController's preset)
		sparks = { low = 2, medium = 4, high = 6 },
	},
	-- Held beams and breaths (Everything Left 886, 2026-11-23; Abilities `sweep`: Searing Gaze and Rime Breath;
	-- Shared.SweepRules). The key down starts it, the camera steers it (CombatAim, at most `aimRate` a second, the
	-- server turns it at most `turnRate` degrees a second), the key up or `hold` ends it. NATE TO TUNE.
	sweep = {
		aimRate = 8, -- aim updates a second from the caster's device
		turnRate = 540, -- degrees a second the server lets the beam swing
		reachSlack = 4,
		-- the heat meter (Searing Gaze): fills while the beam is on, cools after a short pause; at `max` the eyes
		-- overheat: the beam stops and the power is locked `lockout` s while the meter cools from the top
		heat = { max = 100, rise = 25, cool = 30, coolDelay = 0.6, lockout = 4, start = 85 },
		-- what a beam may break: structure hits and ground marks a second per hero and on the whole server
		struct = { perSecond = 3, serverPerSecond = 12, radius = 3.5 },
		-- a burning robot: one burn tick every `every` s, at most `max` burning per hero
		burn = { every = 0.5, max = 8 },
		-- Rime Breath: a robot's chill fades `fade` x as fast as it builds while out of the breath; the frozen look
		-- lasts the freeze; a frozen robot shatters on a hit of at least `shatterMin` coeff (ticks never do)
		chill = { fade = 1.5, shatterMin = 0.5, frozenMax = 12 },
		-- ice on the ground: a slippery patch under where the breath lands every `every` s (none within `gap` of
		-- another), `size` studs, alive `life` s; at most `perHero` live per hero and `max` on the server
		ice = { every = 0.35, gap = 5, size = 9, life = 8, perHero = 6, max = 24, slow = 0.55 }, -- robots on one slow to `slow`
		-- water: a breath that reaches open water freezes a walkable sheet at the surface (Terrain water turns to Ice
		-- in a slab `depth` deep and back after `life` s; parts where there is no Terrain water), at most `perHero`
		-- live per hero and `max` on the server, never two within `gap`
		water = { every = 0.5, gap = 30, size = 12, depth = 3, life = 10, perHero = 4, max = 16 }, -- gap: slabs never overlap
		-- the mouth: this far under the eye point (Rime Breath leaves from the mouth)
		mouthDrop = 0.3,
		moveScale = 0.6, -- the hero moves at this share of its speed while it pours one (braced)
		-- devices: the caster's screen (heat shimmer or frost rim, a slow push in), particles per preset
		screen = { push = 0.06, fovIn = 6, shimmer = 0.35, frost = 0.45 },
		sparks = { low = 2, medium = 4, high = 7 },
		mist = { low = 3, medium = 6, high = 10 },
		-- other heroes' beams and breaths drawn at once (each a ray a frame and its parts; yours always draws), per
		-- preset: the missions lane's phone pass (2026-11-23) caps a crowd of them on a low-end phone
		drawn = { low = 3, medium = 6, high = 12 },
	},
	-- Collision freeze (spec: Clash moments): two heroes' heavy hits land this close within `window`
	-- seconds: both freeze, a shockwave rings out, the camera pushes. One per pair per 5 s.
	clash = { window = 0.15, reach = 20, freeze = 0.3, radius = 14, push = 0.08, pairCooldown = 5 },
	-- Momentum and impact (nate's playtest 2026-11-19: "get hit with something and it sends me back into a
	-- building and it destroys the building. Or even just flying at super speed. Momentum and impact should
	-- destroy things"). The server owns every break (ImpactService through BuildingService), scaled by speed and
	-- capped; pins (beacon hosts, side quest roofs, the prologue's held row), safe areas, story scenes,
	-- safehouses and landmarks never break.
	-- Knockback by move (nate's playtest 2026-11-19: "A lot of moves should have strong knock back. That is to send
	-- enemies flying through buildings. Determine knock back based on move"). Every damaging ability and weapon move
	-- has a kind (Shared.KnockRules.kind: a row's own `knockKind`, else by slot, shape and coeff) and each kind a
	-- throw: `dist` studs along the ground, an arc `lift` studs high, flown at `speed` studs/s (0: an instant shove,
	-- no flight). A launched robot that meets a building breaks through it (ImpactService, the robot curves in
	-- impact.robot, inside the per-hero and server caps) and flies on with `through.keep` of the rest, at most
	-- `through.max` studs inside; a wall that holds stops it with a `wallStun` stagger. World bosses never move (their
	-- parts are fixed targets); mini-bosses take `miniBoss` of it; robots immune to knockback none. In PvP only the
	-- `pvpKinds` throw players, at Config.Pvp.knock.scale of the distance and never past its maxDistance. (tune)
	knock = {
		kinds = {
			field = { dist = 0, lift = 0, speed = 0 }, -- fields and channels tick: they hold robots, never shove
			jab = { dist = 2.5, lift = 0, speed = 0 }, -- basics and combo hits: a small shove
			strike = { dist = 18, lift = 6, speed = 60 }, -- most skills (2026-11-23 superhero pass: was 10, 3, 45)
			heavy = { dist = 28, lift = 8, speed = 65 }, -- smashes, slams, big hitters
			charged = { dist = 46, lift = 12, speed = 80 }, -- a fully charged skill (lerped by the charge level)
			super = { dist = 64, lift = 16, speed = 90 }, -- supers and team-up combos
			swing = { dist = 32, lift = 7, speed = 70 }, -- a robot swung as a weapon (Config.Throw.swing)
			thrown = { dist = 50, lift = 10, speed = 80 }, -- the swung robot itself when it is thrown
		},
		order = { "field", "jab", "strike", "heavy", "charged", "super", "swing", "thrown" },
		heavyCoeff = 1.2, -- a skill this heavy is a smash (2026-11-23 superhero pass: was 1.8, so almost no power launched)
		slamShapes = { nova = true, leap = true }, -- slams and landings: heavy from slamCoeff
		slamCoeff = 0.8, -- (was 1.2)
		lastHit = 2.5, -- a combo's last hit (the finisher) shoves this many times a jab
		crit = 1.25, -- a crit throws further
		miniBoss = 0.1, -- mini-bosses barely move (world bosses not at all)
		pvpKinds = { heavy = true, charged = true, super = true, swing = true, thrown = true },
		through = { max = 40, keep = 0.6 }, -- studs a robot may fly inside a broken building; share of the rest kept
		wallStun = 0.8, -- seconds a robot that hits a wall that holds is dazed
		gravity = 120, -- studs/s^2 a launched robot falls at once its arc ends above the ground
	},
	-- Lock-on (nate's playtest 2026-11-19, "a player/enemy lock-on ... camera should have dynamic movement"; nate
	-- decided BOTH, 13:17Z): the soft lock (Settings softLock, on by default) eases your casts and the camera
	-- toward the best target in front within `soft.range`; the hard lock (Settings hardLock; middle mouse or Tab on
	-- PC, R3 on a gamepad, the LOCK button on touch) keeps one target framed with the dynamic camera. Targets: drawn
	-- robots, the world boss, and flagged players only when PvP allows the hit. Rules in Shared.LockRules. (tune)
	lock = {
		soft = {
			range = 60, -- studs from the hero
			angle = 24, -- degrees off the aim the soft lock still takes
			camTurn = 0.9, -- per second the camera eases its yaw toward the soft target (times Camera motion)
			camIdle = 0.6, -- seconds after you last turned the camera before it eases
			camDead = 6, -- degrees: no easing when the target is this close to the centre
			-- nate 2026-11-21 03:31Z (card "Which way should the soft lock-on change?": Mix, "A bit stronger pull on
			-- robots you're fighting, but it lets go sooner when you turn the camera away"): for `fight` s after
			-- you attack, the soft lock keeps its target out to `fightAngle` degrees and eases the camera
			-- `fightTurn` x faster; turning the camera yourself more than `release` degrees off the target lets go
			-- of it for `releaseFor` s (it picks a new one in front)
			fight = 3,
			fightAngle = 34,
			fightTurn = 1.5,
			release = 28,
			releaseFor = 0.8,
			-- touch (nate 2026-11-21 04:15Z "we just need to make sure it is playable and fun on mobile"): a thumb
			-- aims less finely than a mouse, so on touch the soft lock takes targets this many times wider
			touchAngle = 1.35,
			-- (polish pass 2026-11-23) the soft target held scores this much better (LockRules.pick), so the lock no
			-- longer flips between two robots side by side frame to frame
			stick = 0.2,
		},
		hard = {
			range = 120, -- studs: a new lock finds targets this far
			angle = 60, -- degrees off the camera's look
			keep = 170, -- studs: a lock drops past this
			lost = 1.5, -- seconds a target may be hidden before the lock drops
			turn = 7, -- per second the camera turns to frame it
			pitch = { -55, 30 }, -- degrees the lock may tilt the camera (down, up)
			lean = 5, -- degrees the camera rolls with your sideways motion (times Camera motion)
			sway = 1.5, -- studs the camera swings out the side you move to
			big = 14, -- studs: a target taller than this (a boss) pulls the camera back
			pull = 0.9, -- studs back per stud over `big`
			pullMax = 40,
			shoulder = 2.5, -- studs the camera sits to the side so the hero never covers the target
			heroAim = 0.35, -- 0 frames the target, 1 the hero: the look point between them
			cycleAngle = 120, -- degrees either side Tab and the stick flick search for the next target
			flick = 0.7, -- the right stick pushed this far sideways while locked cycles targets
			flickGap = 0.35, -- seconds between flick cycles
		},
		-- The duel camera (nate 2026-12-16: "Yes that one", the Storm-style fight: a camera tight on you and your
		-- target that circles the fight, staged round the two fighters). While hard-locked the camera sits `angle`
		-- degrees off the line from you to the target, on the side it already is (it flips only past `flip`
		-- degrees, so it never snaps), and backs off `pullPer` studs per stud between you (at most `pullMax`) so both
		-- stay in shot. With `groupAt` or more robots within `groupNear` studs of you it pulls out `groupPull` more
		-- to show the pack. `auto`: an attack with no lock locks the robot you are fighting (the soft target), and
		-- when a locked robot goes down while you are still fighting (`autoFight` s since your last attack) the lock
		-- moves to the nearest robot within `autoRange` studs. Settings "Lock-on button" off turns all of it off.
		duel = {
			-- (2026-12-16, nate: the Storm-style fight) dash-in strikes: a melee basic with a robot locked beyond the
			-- swing's reach but within `max` studs lunges in first (`time` s, stopping `stop` short), then swings.
			-- The server grants the move (CombatLunge: a live robot within max + slack, at most once every `gap`
			-- s); never toward a player (PvP stays footwork)
			lunge = { on = true, max = 16, stop = 4, time = 0.14, gap = 0.35, slack = 5, melee = 12 },
			on = true,
			angle = 32,
			flip = 70,
			pullPer = 0.3,
			pullMax = 16,
			-- (2026-12-16, nate: "Sometimes it feels too close") always at least `pullMin` studs further back than the
			-- plain lock, so a fight up close still shows both fighters and the space round them
			pullMin = 6,
			groupNear = 30,
			groupAt = 3,
			groupPull = 8,
			turn = 4, -- per second the side angle eases in
			auto = true,
			autoFight = 3,
			autoRange = 60,
			-- gaps122 (nate 2026-12-18: "maybe it should be a little easier to snap out of the lock on"; "make sure it
			-- doesnt get glitchy or buggy"). Letting go, besides the LOCK press (middle mouse, a tap of R3, the LOCK
			-- button): turning the camera yourself `breakTurn` degrees (a tally that fades `breakDecay` a second, so
			-- small aim nudges never add up) lets go, and auto lock stays off until the fight goes quiet. A right
			-- stick flick still cycles: stick turns count only `breakFlick` s after a flick. Running or flying away
			-- lets go too (LockRules.leave): no attack for `leaveIdle` s and past `leaveDist` studs, or past
			-- `leaveNear` moving away at `leaveSpeed` studs/s. A cutscene or a screen that owns the camera for
			-- `pause` s lets go; shorter ones (a cut-in) only pause it.
			breakTurn = 40,
			breakDecay = 2.5,
			breakFlick = 0.7,
			leaveIdle = 1.5,
			leaveNear = 25,
			leaveSpeed = 35,
			leaveDist = 70,
			pause = 1.5,
			hiddenStep = 0.25, -- the most one sight check adds to the hidden timer (LockRules.hiddenStep)
		},
		padHold = 0.35, -- R3 held this long fires the Gadget instead (a tap toggles the lock)
		-- the comic target marker (LockClient): corner brackets round the target and a diamond over it
		marker = {
			size = 64, -- pixels at 30 studs (scaled by distance, clamped)
			min = 40,
			max = 120,
			soft = { 255, 255, 255 }, -- the soft lock's thin white brackets
			hard = { 255, 70, 60 }, -- the hard lock's red brackets and diamond
			ink = { 20, 20, 28 },
			spin = 90, -- degrees a second the hard lock's brackets turn
			pulse = 0.12, -- share the brackets breathe in and out
		},
	},
	-- A hero dropping onto a building from high up smashes it (nate, 2026-11-19 13:18Z): a landing on a roof at
	-- `minFall` studs/s or more (a long fall, a dive) breaks the roof and the storey under it, scaled from minFall to
	-- fullFall; the server checks the claim against its own recent speed (MoveGuard.peakSpeed, slack) and the
	-- hero's spot (near + lag), inside the impact caps (perHero, serverPerSecond). Robots round the landing are hit
	-- (coeff, radius) and thrown as a heavy. The device plays the landing crack, dust and shake.
	drop = {
		minFall = 90,
		fullFall = 200,
		dmg = { 1200, 3600 }, -- structure damage from minFall to fullFall
		-- (2026-11-21) a landing on the ground from markFall to minFall leaves a ground mark (CraterService, the
		-- marks' damage markDmg from markFall to minFall); it hits no robots and breaks nothing
		markFall = 70,
		markDmg = { 250, 1100 },
		radius = { 8, 14 }, -- studs of roof round the landing
		coeff = 1.2, -- the hit on robots round it (times the hero's basic damage)
		near = 18,
		lag = 0.25,
		slack = 1.25,
		window = 1.0,
	},
	impact = {
		-- ram: a hero moving this fast (flight boost, a Super-speed running jump, a dash, a Leaping pound, a
		-- travel ride) into a wall smashes through it. The device sees the wall first (ImpactFx), the server
		-- checks the hero's own recent top speed (MoveGuard.peakSpeed) and where it is, then knocks pieces out.
		ram = {
			-- fix-destroy (2026-11-19, nate: "I want to fly straight through buildings"): plain flight (cruise 60) now
			-- smashes through (was 85+, boost only), each ram opens a hero-sized hole at once (4 to 10 pieces at 400 a
			-- piece; was 1 to 5) and keeps 90% of the speed (was 70%), so a hero flies through a block wall after wall
			minSpeed = 45, -- studs/s: below this a wall stops you as before (flight cruise is 60, boost 110)
			fullSpeed = 140, -- at this speed a ram does its most
			dmg = { 1600, 4000 }, -- structure damage from minSpeed to fullSpeed
			radius = 10, -- studs round the contact the pieces come from (a hero-sized hole and its edges)
			reach = 4, -- studs the device looks ahead of the body each frame
			facing = 0.35, -- how square the wall must be to the travel (dot of the travel and the wall)
			loss = 0.1, -- share of the speed lost going through (was 0.3)
			hitStop = 0.05, -- seconds the hero holds at the wall (the hit-stop; was 0.08)
			holdKeep = 0.25, -- share of the speed kept during the hold (was 0.08)
			shake = { 0.22, 0.6 }, -- camera shake {time, amount}
			cooldown = 0.12, -- seconds between rams on the device (was 0.3: the far wall comes fast)
			sameWall = 0.25, -- seconds before the same building counts as a new ram (its far wall; was 0.6)
			slack = 1.25, -- the claimed speed may be at most this much over the server's recent top speed
			window = 0.6, -- seconds of history the server's top speed looks over
			near = 16, -- studs: the contact must be this close to where the server has the hero (plus lag)
			lag = 0.25, -- seconds of travel added to `near` for lag
			perHero = 12, -- breaks a hero may cause per `heroWindow` seconds (rams and knocks; was 6)
			heroWindow = 4,
		},
		-- knock: a heavy robot punch, a boss strike or a PvP knockback throws the hero back; a wall in the way
		-- breaks if the throw is fast enough and the hero flies on through what is left
		knock = {
			minShare = 0.12, -- a robot melee hit must take this share of the hero's max health to throw it
			fullShare = 0.35,
			dist = { 14, 40 }, -- studs thrown from minShare to fullShare
			boss = 36, -- a boss strike throws this far
			time = 0.45, -- seconds the throw takes
			lift = 6, -- the arc's height
			wallSpeed = 30, -- studs/s a throw needs to break a wall
			fullSpeed = 90,
			dmg = { 900, 2400 }, -- structure damage from wallSpeed to fullSpeed
			through = 0.6, -- share of the rest of the throw kept after going through a wall
			stopShort = 2, -- studs short of a wall that held (pinned or too slow)
		},
		-- robots knocked into a wall (EnemySim.knock says it hit one) break it too
		-- through (destroy-all round 4): a robot a knockback drove through a wall it broke flies on through the hole on
		-- a launch arc (tumbling as it goes, EnemyRenderer), `carry` studs, `lift` up, at `speed`
		robot = {
			minKnock = 8,
			dmg = { 600, 1800 },
			fullKnock = 30,
			reach = 4,
			through = { carry = 12, lift = 3, speed = 45 },
		},
		pound = 1800, -- a Leaping ground pound's structure damage where it lands (it broke nothing before)
		serverPerSecond = 20, -- impact breaks a second on the whole server, on top of the per-hero cap (was 12)
	},
}
