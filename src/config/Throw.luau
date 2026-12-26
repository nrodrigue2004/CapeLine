-- Pick up and throw (spec: Hero MMO features > Pick up and throw; H3). Pure data, tuned in the playtest.
-- Anyone can grab things in the world: light and medium things for everyone, heavy things (cars, trucks,
-- big rubble slabs) for Powerhouse heroes and for anyone Awakened. Citizens and heroes are never lifted.
-- Rules live in Shared.ThrowMath; the server (ThrowService) and the client (ThrowClient, ThrowFx) read this.
return {
	reach = 10, -- the Grab prompt shows on the nearest liftable thing this close
	-- a refused grab says why on screen (nate 2026-11-23: "grab button not wokring"; ThrowService.refuse, at most
	-- one line every `gap` s); Studio also prints a [Grab] line with the reason key
	refuse = {
		gap = 1.2,
		gone = "That's gone: grab something else",
		busy = "Someone else has that",
		hands = "Your hands are busy",
		block = "Stop blocking to grab",
		travel = "Can't grab while travelling",
		stunned = "Can't grab while you're dazed",
		weight = "Too heavy: Powerhouse heroes (or Awakened) lift that",
		far = "Get closer to grab it",
		run = "Not in a mission run: that belongs to the open city",
		car = "That car is busy",
		awake = "That robot is fighting back: stun it first",
		big = "That robot is too big to lift",
	},
	liftTime = 0.3, -- seconds to raise it overhead (no throw before then)
	carrySpeed = 0.8, -- you move at 80% while carrying (no flight boost)
	carryMax = 8, -- after this long it is set down where you stand
	overhead = 4.5, -- studs above the root: the fallback ride height when a body has no R15 arms (a bot)
	-- Held in the hands (fix-carry, nate after gaps7: "when i pickup cars or items or whatever i should actually
	-- hold them"; Shared.CarryPose): big things overhead on both raised fists (welded to the UpperTorso), small
	-- ones up on the right fist and poles in it (welded to the RightHand). `palm`: studs between a fist's top and
	-- the thing's underside; `poleAt`: where a pole is gripped, a share of its length up from its foot
	hold = { palm = 0.05, poleAt = 0.3 },
	-- Telekinesis (fix-carry): Gravity (Pulse) and Mind heroes float what they lift instead, `gap` studs over the
	-- head and `fwd` studs forward of the root (in front of the raised hands), bobbing `bob` studs at `bobRate` rad/s, glowing in the path's colour, both hands raised to it.
	-- A swing whirls it round the hero `whirl` studs out, `whirlY` up
	mind = {
		paths = { Pulse = true, Mind = true },
		gap = 1.6,
		fwd = -0.6,
		bob = 0.3,
		bobRate = 2.4,
		whirl = 6,
		whirlY = 1.5,
		glow = { Pulse = { 160, 120, 255 }, Mind = { 255, 110, 220 } },
		light = { brightness = 2, range = 12 },
	},
	grabRate = 4, -- WorldGrab and WorldThrow per second (Remotes)
	heavyFor = { Powerhouse = true }, -- archetypes that lift heavy things without Awakening
	minFlight = 0.35, -- seconds: the shortest flight
	-- the three weights: thrown hit coefficient, knock (studs), landing radius, structure damage (kind 2 is a
	-- blast, kind 1 a crater), range, flight speed (studs a second) and arc height (a share of the distance)
	weights = {
		-- destroy-all round 4 (2026-11-20): wall: the structure damage a throw does where it meets a wall in flight
		-- (ImpactService.throwWall: a light thing knocks a piece out, a heavy one a hole; inside the impact caps, else
		-- a dent), wallRadius its reach; knockKind: how a robot it hits is thrown (Config.Combat.knock.kinds: a medium
		-- throw launches it like a smash, a heavy one like a charged skill, so it tumbles off and through walls)
		light = {
			coeff = 0.8,
			knock = 6,
			radius = 6,
			struct = 200, -- (polish pass 11, 2026-11-24: 0 -> 200) a thrown bench or mailbox scorches the street and chips walls
			range = 70,
			speed = 90,
			arc = 0.22,
			wall = 400,
			wallRadius = 6,
			knockKind = "strike",
		},
		medium = {
			coeff = 1.6,
			knock = 10,
			radius = 8,
			struct = 650, -- (polish pass 11: 300 -> 650) a thrown dumpster, wreck or robot knocks a piece out and digs a small hole
			structKind = 2,
			range = 55,
			speed = 75,
			arc = 0.25,
			wall = 1000,
			wallRadius = 8,
			knockKind = "heavy",
		},
		heavy = {
			coeff = 3.0,
			knock = 14,
			radius = 12,
			struct = 1200,
			structKind = 1,
			range = 40,
			speed = 60,
			arc = 0.3,
			breaker = true,
			wall = 2400,
			wallRadius = 10,
			knockKind = "charged",
		},
		-- (2026-12-25) a bus: slower and shorter, it hits like a wrecking ball and takes a storey with it
		huge = {
			coeff = 4.2,
			knock = 20,
			radius = 17,
			struct = 2600,
			structKind = 1,
			range = 48,
			speed = 55,
			arc = 0.32,
			breaker = true,
			wall = 4600,
			wallRadius = 15,
			knockKind = "super",
		},
	},
	-- what each liftable kind is (props are built by ThrowService; vehicles come from VehicleService).
	-- size: the prop's box (x, y, z studs). The server's plain box; each device dresses it (`dress` below).
	kinds = {
		bench = {
			weight = "light",
			grip = "hand",
			size = { 5, 2.6, 1.8 },
			color = { 150, 102, 64 },
			material = "WoodPlanks",
		},
		trashCan = {
			weight = "light",
			grip = "hand",
			size = { 2, 3, 2 },
			color = { 60, 84, 72 },
			material = "Metal",
		},
		mailbox = {
			weight = "light",
			grip = "hand",
			size = { 1.8, 3.6, 1.6 },
			color = { 44, 82, 160 },
			material = "Metal",
		},
		sign = {
			weight = "light",
			grip = "pole",
			size = { 2.4, 5, 0.4 },
			color = { 230, 190, 40 },
			material = "Metal",
		},
		rubble = {
			weight = "light",
			grip = "hand",
			size = { 2.4, 1.6, 2 },
			color = { 140, 136, 128 },
			material = "Concrete",
		},
		lampPost = {
			weight = "medium",
			grip = "pole",
			size = { 0.8, 10, 0.8 },
			color = { 48, 60, 56 },
			material = "Metal",
		},
		dumpster = { weight = "medium", size = { 6, 4, 3.5 }, color = { 46, 110, 70 }, material = "Metal" },
		vending = {
			weight = "medium",
			size = { 3, 6, 2.4 },
			color = { 190, 50, 50 },
			material = "SmoothPlastic",
		},
		slab = { weight = "heavy", size = { 8, 2.4, 6 }, color = { 128, 124, 118 }, material = "Concrete" },
		-- a downed robot (WP6, gap G10; the spec's medium row): its wreck lies where it fell for a short window
		-- (`wreck` below). Built by ThrowService in the robot's own colours: art/blender/wrecks.py's heap per kind
		-- (Shared.WreckArtKit), plain parts until Art.Wrecks is imported.
		wreck = { weight = "medium", wreck = true },
		-- a live robot grabbed while stunned (nate, 2026-11-19 13:18Z; `swing` below): held overhead by ThrowService,
		-- swung with Basic, thrown as Combat.knock "thrown"
		robot = { weight = "medium", robot = true },
		car = { weight = "heavy", vehicle = true }, -- VehicleService's cars
		truck = { weight = "heavy", vehicle = true }, -- VehicleService's trucks (the spec's van)
		bus = { weight = "huge", vehicle = true }, -- a city bus (nate, 2026-12-23: "throw a bus")
		-- a robot's arm torn off in your hands (Config.Brawl.rip): swung as a club, or a gunner's cannon fired, then thrown.
		-- Drawn from the robot's own arm (Fx.BrawlFx); this is the server's box
		arm = {
			weight = "light",
			grip = "hand",
			size = { 0.9, 3.2, 0.9 },
			color = { 120, 124, 134 },
			material = "Metal",
			arm = true,
		},
		-- trams stay on their lines (34 studs long): they only flip
	},
	-- where props stand: each Downtown sidewalk along the north-south streets gets `perSide` props, drawn
	-- from `mix` (kind -> weight of the draw) with a fixed seed so every server matches
	place = {
		seed = 31,
		perSide = 2,
		inset = 17.5, -- from the street's middle to the sidewalk's (street 30 / 2 + sidewalk 5 / 2)
		spread = 36, -- studs along the sidewalk either side of the block's middle
		mix = {
			{ "bench", 3 },
			{ "trashCan", 3 },
			{ "mailbox", 2 },
			{ "sign", 2 },
			{ "rubble", 1 },
			{ "lampPost", 3 },
			{ "dumpster", 2 },
			{ "vending", 2 },
			{ "slab", 1 },
		},
	},
	-- Downed robots (WP6, gap G10): a robot a hero beats leaves its wreck, a medium throwable with the usual
	-- carry rules. NATE TO TUNE.
	wreck = {
		max = 6, -- wrecks at once on a server (perf); a new one clears the oldest that nobody holds or throws
		life = 10, -- seconds a wreck lies there (the window to grab it), then it falls apart in sparks
		after = 3, -- seconds after a throw lands or it is set down before it falls apart
		blink = 2, -- it flickers on every screen for its last seconds
		maxDrop = 80, -- a robot beaten higher than this above the ground (a flyer over a rooftop gap) leaves none
		-- client look: a few sparks every `sparkEvery` s while the camera is within `sparkRange`, and a pop when it
		-- falls apart (their particle counts are Config.Fx.lib.wreck, inside the preset's particle budget)
		sparkEvery = 0.6,
		sparkRange = 120,
		-- a wreck's look may draw at most this many triangles (art/blender/wrecks.py; `max` of them at once, tests)
		tris = 6000,
		-- the heap's box as shares of the robot's height (x wide, y tall, z deep), by build
		size = {
			slim = { 0.42, 0.26, 0.34 },
			normal = { 0.5, 0.3, 0.4 },
			heavy = { 0.62, 0.34, 0.48 },
		},
	},
	respawn = 60, -- a thrown prop comes back this long after landing, once no hero is within `viewRadius`
	viewRadius = 120,
	-- Grab a robot and swing it (nate, 2026-11-19 13:18Z): carrying a robot's wreck, or a stunned robot (grabbed
	-- live: `robot`), Basic swings it round in a wide arc (`arc` degrees in front, `radius` studs) that hits the
	-- robots in it (`coeff`, knocked as Combat.knock "swing") and breaks the walls it meets (`struct` structure
	-- damage at the nearest wall in reach, inside the impact caps). Up to `max` swings `gap` s apart, then throw it
	-- (a live robot flies as Combat.knock "thrown" and smashes through what it hits). A live robot loses `self`
	-- of its health each swing; a held robot is let go after carryMax like anything else. Never bosses, mini-bosses,
	-- fakes, twins, creatures or pack robots (ThrowMath.canWreck), never one immune to knockback. (tune)
	swing = {
		arc = 220,
		radius = 11,
		coeff = 1.4,
		struct = 900,
		max = 4,
		gap = 0.45,
		time = 0.35, -- seconds the swing's whirl takes (the drawn arc)
		rate = 4, -- WorldSwing per second (Remotes)
		self = 0.12, -- share of a live robot's own max health each swing takes off it
		robot = { reach = 10, stunAtLeast = 0.2 }, -- a live robot must be stunned (or reeling) with this much left
		-- nate's playtest 2026-11-21 ("swing doesnt work when carrying objects only throw does"): carried props swing
		-- too (a tap of attack swings, a hold throws, the last swing used throws), with the same arc and hits
		-- (gaps134, nate: "for the grab objects. swing still doesnt work and we've been trying so long. just stick to
		-- throw"): off. A carried object throws on Basic (tap or hold); robots and wrecks still swing
		-- (2026-12-25, nate's overhaul doc: "City as a weapon: swing lampposts") poles swing again, their own way
		-- (Config.Brawl.pole: the arc is drawn and hit from the swing itself, not from the arm's clip); a torn arm is a
		-- club. Everything else in your hands stays throw only
		props = false,
		kinds = { lampPost = "pole", sign = "pole", arm = "club" },
	},
	-- Titan's Lift and Throw stays the strong version: it lifts any weight from further, with a bigger nova
	titan = { reach = 20, radiusMult = 1.4 },
	-- item 154: how each throwable looks on a device (ThrowFx; the server keeps the plain box for hits, carry and
	-- flight). `mesh`: a street prop's meshes (CityProps.dress: Art.Street, or Art.Life for the vending machine)
	-- scaled to the box's height; `parts`: a small build of Roblox parts in the box's own frame (x right, y up,
	-- z back, the box's centre at 0), used too while a mesh is missing. at: centre, rot: degrees about x, y, z.
	-- `art`: the kind's own Blender meshes (art/blender/throw_meshes.py, Config.ThrowArt[kind], Art.Throwables;
	-- list-combat 2026-11-20, Everything Left 390) standing on the box's foot, scaled to its height; its `parts` stay
	-- the fallback while Art.Throwables is not imported.
	dress = {
		bench = { mesh = "Bench" },
		trashCan = { mesh = "Bin" },
		lampPost = { mesh = "StreetLamp" },
		vending = { mesh = "VendingMachine" },
		mailbox = {
			art = true, -- Blender meshes (Config.ThrowArt, Art.Throwables); the parts while they are missing
			parts = {
				{ size = { 1.4, 0.9, 1.2 }, at = { 0, -1.35, 0 }, color = { 30, 40, 60 }, mat = "Metal" },
				{ size = { 1.8, 1.8, 1.6 }, at = { 0, 0, 0 }, color = { 44, 82, 160 }, mat = "Metal" },
				{
					size = { 1.5, 1.8, 1.8 },
					at = { 0, 0.9, 0 },
					rot = { 0, 90, 0 },
					shape = "Cylinder",
					color = { 44, 82, 160 },
					mat = "Metal",
				},
				{
					size = { 1.82, 0.18, 1.62 },
					at = { 0, -0.35, 0 },
					color = { 235, 235, 240 },
					mat = "SmoothPlastic",
				},
				{
					size = { 1.0, 0.14, 0.06 },
					at = { 0, 0.55, -0.82 },
					color = { 18, 20, 28 },
					mat = "SmoothPlastic",
				},
			},
		},
		sign = {
			art = true, -- Blender meshes (Config.ThrowArt, Art.Throwables); the parts while they are missing
			parts = {
				{ size = { 0.3, 5, 0.3 }, at = { 0, 0, 0.05 }, color = { 120, 124, 130 }, mat = "Metal" },
				{
					size = { 1.85, 1.85, 0.1 },
					at = { 0, 1.35, -0.13 },
					rot = { 0, 0, 45 },
					color = { 35, 35, 38 },
					mat = "SmoothPlastic",
				},
				{
					size = { 1.65, 1.65, 0.1 },
					at = { 0, 1.35, -0.19 },
					rot = { 0, 0, 45 },
					color = { 230, 190, 40 },
					mat = "SmoothPlastic",
				},
			},
		},
		dumpster = {
			art = true, -- Blender meshes (Config.ThrowArt, Art.Throwables); the parts while they are missing
			parts = {
				{ size = { 5.8, 3.0, 3.3 }, at = { 0, 0.1, 0 }, color = { 46, 110, 70 }, mat = "Metal" },
				{
					size = { 6, 0.3, 3.6 },
					at = { 0, 1.75, 0.05 },
					rot = { -5, 0, 0 },
					color = { 30, 62, 42 },
					mat = "Metal",
				},
				{ size = { 0.3, 0.35, 3.5 }, at = { -3.0, 0.7, 0 }, color = { 30, 62, 42 }, mat = "Metal" },
				{ size = { 0.3, 0.35, 3.5 }, at = { 3.0, 0.7, 0 }, color = { 30, 62, 42 }, mat = "Metal" },
				{ size = { 5.82, 0.25, 3.32 }, at = { 0, -0.6, 0 }, color = { 38, 92, 58 }, mat = "Metal" },
				{
					size = { 0.4, 0.8, 0.8 },
					at = { -2.3, -1.6, -1.2 },
					rot = { 0, 90, 0 },
					shape = "Cylinder",
					color = { 25, 25, 28 },
					mat = "Rubber",
				},
				{
					size = { 0.4, 0.8, 0.8 },
					at = { 2.3, -1.6, -1.2 },
					rot = { 0, 90, 0 },
					shape = "Cylinder",
					color = { 25, 25, 28 },
					mat = "Rubber",
				},
				{
					size = { 0.4, 0.8, 0.8 },
					at = { -2.3, -1.6, 1.2 },
					rot = { 0, 90, 0 },
					shape = "Cylinder",
					color = { 25, 25, 28 },
					mat = "Rubber",
				},
				{
					size = { 0.4, 0.8, 0.8 },
					at = { 2.3, -1.6, 1.2 },
					rot = { 0, 90, 0 },
					shape = "Cylinder",
					color = { 25, 25, 28 },
					mat = "Rubber",
				},
			},
		},
		slab = {
			art = true, -- Blender meshes (Config.ThrowArt, Art.Throwables); the parts while they are missing
			parts = {
				{ size = { 8, 2.4, 6 }, at = { 0, 0, 0 }, color = { 128, 124, 118 }, mat = "Concrete" },
				{
					size = { 1.6, 0.8, 1.2 },
					at = { -3.3, 0.85, 2.5 },
					rot = { 8, 15, -6 },
					color = { 108, 104, 98 },
					mat = "Concrete",
				},
				{
					size = { 0.15, 0.15, 2.2 },
					at = { 3.0, 0.4, 3.6 },
					rot = { 10, 0, 0 },
					color = { 140, 80, 50 },
					mat = "CorrodedMetal",
				},
				{
					size = { 0.15, 0.15, 1.8 },
					at = { 2.2, -0.3, 3.5 },
					rot = { -8, 12, 0 },
					color = { 140, 80, 50 },
					mat = "CorrodedMetal",
				},
				{
					size = { 0.15, 0.15, 2.0 },
					at = { -2.8, 0.2, -3.5 },
					rot = { 6, -10, 0 },
					color = { 140, 80, 50 },
					mat = "CorrodedMetal",
				},
			},
		},
		rubble = {
			art = true, -- Blender meshes (Config.ThrowArt, Art.Throwables); the parts while they are missing
			parts = {
				{
					size = { 1.6, 1.2, 1.4 },
					at = { -0.3, -0.2, 0 },
					rot = { 12, 0, 8 },
					color = { 140, 136, 128 },
					mat = "Concrete",
				},
				{
					size = { 1.0, 0.9, 1.0 },
					at = { 0.6, 0.1, 0.4 },
					rot = { 0, 30, 20 },
					color = { 120, 116, 110 },
					mat = "Concrete",
				},
				{
					size = { 0.9, 0.6, 0.8 },
					at = { 0.5, -0.4, -0.5 },
					rot = { 10, -20, 0 },
					color = { 156, 150, 140 },
					mat = "Concrete",
				},
				{
					size = { 0.12, 0.12, 1.4 },
					at = { 0, 0.4, 0 },
					rot = { 30, 20, 0 },
					color = { 140, 80, 50 },
					mat = "CorrodedMetal",
				},
			},
		},
	},
}
