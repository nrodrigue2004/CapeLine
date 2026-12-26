-- Juice numbers for the M1 actions (spec: Audio, VFX, juice and accessibility). Client only. (tune)
return {
	-- the effects' film grade (nate 2026-12-24/25: "kiddish" is the top thing to fix; the approved tone is a serious
	-- superhero movie; rules in Shared.FxTone). `sat` and `value`: every effect colour is pulled this far to its own grey
	-- and darkened (greys closer than `greyBelow` stay, so white-hot stays white); `neon`: extra see-through on part-built
	-- glow shapes; `soot`: what smoke, dust and rubble are coloured, with `keep` of the effect's own colour (what every hit
	-- kicks up on top of its element is lib.grit); `embers`:
	-- a reward's embers over the screen (count x share, at most max); `words`: the comic sound words over hits (off: the
	-- hit throws grit instead; F.words stays as the list if they ever come back)
	tone = {
		sat = 0.7,
		value = 0.9,
		greyBelow = 0.08,
		neon = 0.12,
		keep = 0.14,
		soot = {
			smoke = { 58, 55, 54 },
			dust = { 138, 128, 114 },
			chip = { 104, 98, 90 },
			rock = { 112, 104, 94 },
			cloud = { 120, 120, 122 },
			puff = { 112, 106, 98 },
			paperbit = { 66, 62, 62 },
			halftone = { 60, 56, 60 },
		},
		embers = { share = { low = 0.4, medium = 0.75, high = 1 }, max = 40 },
		words = false,
	},
	-- the uploaded animation tracks on a device (HeroAnimator, Shared.AnimTracks; the missions lane's phone pass,
	-- 2026-11-23): another hero's playing tracks are looked up every `scanGap` s (not every frame); your own loaded
	-- tracks stay under `maxLoaded` (the least recently used idle ones are let go: Roblox warns past 256 an Animator,
	-- and every one costs memory on a phone); the background preload fetches every clip on medium and high but only
	-- the travel poses (the "full" mode clips) on low, the rest loading the first time they play
	animTracks = { scanGap = 0.1, maxLoaded = 96, preloadAll = { low = false, medium = true, high = true } },
	-- item 179: a giant's look (FormFx, the Form attribute "giant" from Grow and "titan" from Titan Form): a lit
	-- outline in the hero's path colour, a burst as the form starts, and footfalls every `stride` studs (times the
	-- form's scale) walked on the ground: dust, a low thud, and a shake for cameras within `shakeRange`
	-- (strength by distance). A titan's footfalls (scale crushAt and up) knock the street's small things loose.
	giant = {
		-- the form's scale (Config.Abilities Grow / TitanForm; feral: Beast's Apex Rampage, 2026-11-21)
		forms = { giant = 2.4, titan = 4, feral = 1.5 },
		-- Shrink's tiny form (2026-11-21): a bright outline so a 0.4-scale hero still reads on screen, and a trail of
		-- twinkles every `every` s while it runs; nothing shakes or thuds
		tiny = { outline = 0, fill = 0.7, every = 0.2, count = 2 },
		stride = 3.2,
		dust = 2.2,
		shake = { time = 0.12, amount = 0.25, range = 70 },
		outline = 0.15,
		fill = 0.88,
		pitch = 0.7,
		crushAt = 4,
	},
	-- item 219: capes sway (Fx.CapeSway; the drape pieces LookKit marks Sway swing about the collar). lift: degrees
	-- the cape rises behind at full forward speed (`fast` studs/s) and from falling (`fall` studs/s); side: degrees
	-- it swings out from sideways movement; flutter: degrees of ripple at speed; idle: a slow breath; follow: how
	-- fast it catches up (per second); reach: only heroes this close to the camera, at most `count` of them.
	cape = {
		lift = 70,
		fast = 60,
		fall = 70,
		fallLift = 45,
		side = 18,
		flutter = 7,
		idle = 2.5,
		follow = 7,
		reach = 160,
		count = 16,
		max = 85,
	},
	-- item 215 and 216: set pieces that move (Fx.SetMotion; each device moves the server's anchored meshes locally,
	-- and lets go of one the server moves itself, like the chandelier falling). By mesh name (Config.SetPieceArt):
	-- spin (radians a second about up), bob (studs, `rate` cycles a second), sway (degrees about a hinge `hinge`
	-- studs above the look's foot, `period` seconds), cheer (a fan's hop: studs, cycles a second, phased by spot).
	-- cat: the crane cat's tail swish and head look-round while it waits (SiteKit's "Cat" model, not carried).
	-- Only within `reach` studs of the camera, at most `max` meshes a frame.
	setMotion = {
		reach = 260,
		max = 160,
		meshes = {
			TrainCars = { spin = 0.45 },
			MusicBoxDancer = { spin = 1.6, bob = 0.18, rate = 0.5 },
			ChandelierFrame = { sway = 2.2, hinge = 6.3, period = 4.2 },
			ChandelierGems = { sway = 2.2, hinge = 6.3, period = 4.2 },
			FanLegs = { cheer = 0.45, rate = 1.6 },
			FanShirt = { cheer = 0.45, rate = 1.6 },
			FanSkin = { cheer = 0.45, rate = 1.6 },
		},
		cat = { tail = 28, tailRate = 0.9, head = 22, headEvery = 3.5, breathe = 0.04 },
	},
	fov = { base = 70, leap = 1.08, boost = 1.24, blend = 6 }, -- (2026-11-23 cinematic movement: leap 1.06 -> 1.08, boost 1.17 -> 1.24)
	landShake = { time = 0.1, amount = 0.35, minFall = 25 },
	-- the landing crack (gap polish 2026-11-19): a comic crack decal drawn by art/fx/textures.py --cracks
	-- (art/export/fx/crack_1..3.png, preview art/preview/fx_cracks.png), uploaded from the cloud as Image assets;
	-- an id of 0 keeps the old dark disc for that variant. It fades out over the last `fade` seconds of `life`.
	crack = {
		life = 60, -- (tone, nate 2026-12-24: cracks that stay; was 30)
		minFall = 30,
		fade = 4,
		decals = { 73304555568597, 119974560537634, 105615552551392 },
	},
	bolt = { width = 0.35, life = 0.12 },
	chain = { width = 0.5, life = 0.25, segments = 6, jitter = 1.6 },
	-- the Storm path's drawn lightning (list-combat 2026-11-20, Everything Left 167; art/fx/lightning.py): a camera-
	-- facing Beam per bolt with one of these frames (white, tinted by the path colour), switched every `flick` s
	-- while it fades over its life; `tile` studs a repeat of the strip, drawn `width` studs wide. Zap Bolt, Chain
	-- Lightning and Bolt Ride use it; an empty list keeps the part-built zigzags
	-- the held beams' drawn energy column (list-combat 2026-11-20, Everything Left 381; art/fx/energy_beam.py): a
	-- camera-facing Beam `width` studs wide (bolts `boltWidth`), `tile` studs a repeat, scrolling `speed` tiles a
	-- second toward the target (bolts twice as fast), tinted by the path colour; 0 keeps the glow cylinders
	energyBeam = { texture = 110251524477546, width = 2.6, boltWidth = 1.5, tile = 8, speed = 2.5 },
	lightning = {
		frames = { 121443883514116, 81424120668608, 127621354126477, 135751948381156 },
		tile = 9,
		width = 2.2,
		flick = 0.05,
	},
	dash = { trailLife = 0.3 },
	hitFlash = 0.1, -- the robot turns white this long on a hit (was 0.08; weighty hits)
	numbers = { rise = 3, life = 0.8, critScale = 1.5 },
	enemyDeath = { parts = 6, life = 2 },
	-- a big blow's chips off each robot it hits (CombatFx.chips; up to 3 robots a blow)
	enemyChips = { parts = 4, life = 1.2, speed = 45 },
	-- a robot shot's streak (list-combat 2026-11-20): a camera-facing Trail in the energy strip texture behind the
	-- pellet, `trail` wide and `life` seconds long, so a shot reads as a streak you can see coming
	shot = {
		width = 0.4,
		trail = 0.7,
		life = 0.16,
		-- (list-combat 2026-11-20, combat effects polish) a robot shot that meets a wall, a roof or the street stops
		-- there in a spray of sparks, a flash and a small scorch; the muzzle flashes as it fires;
		-- a net pins flat on the wall for netHold s; a famous fake's path shot splashes in its own colour
		splash = { sparks = 5, tracerSparks = 9, scorch = 1, muzzle = 2, netHold = 0.5 },
	},
	-- (list-combat 2026-11-20, combat effects polish: weak hit feedback) taking a hit: sparks spray off the hero's
	-- chest away from the robot; on your own hero a red arrow on the screen points at who hit you (`arrow`: life s,
	-- up to `pool` at once, its ring's share of the screen height), a thud (at most every `gap` s) and a shake;
	-- a melee blow or a hit of `heavy` of your max health or more is heavy: more sparks, a harder shake and thud
	-- (list-combat 2026-11-20) a blocked hit: a pale flash `flash` studs across, a glow and `sparks` glancing back
	-- at the robot, with Config.Audio.impact.clank
	block = { color = { 200, 235, 255 }, flash = 4, sparks = 6 },
	-- (list-combat 2026-11-20) Shadow's Eclipse in the Blender sun: the corona and black core's sizes in studs and the
	-- corona's turn (radians) over its 1.4 s
	eclipse = { corona = 22, core = 14, turn = 0.8 },
	-- The Rogue's conjured weapons (the Rogue rework, 2026-11-21; nate: "I think rogue class needs to have conjured up
	-- weapons."): every Rogue path conjures its weapons out of energy (Fx.ConjureFx, Shared.RogueRules.conjureKind).
	-- A cast's weapon appears in a summon flash, built of hard-light panels (see-through ForceField and Neon, the
	-- path's colours), stays in the hand `holdBasic` / `holdSkill` / `holdSuper` s after the last cast (a new cast
	-- refreshes it, nothing is rebuilt) and fades out in `fade` s, dissolving into the path's particles. A look and
	-- feel rule only: no stat changes. `sets`: each Rogue path's own weapon (Blade's energy swords already exist, so
	-- Blade only gets the summon flash); `moves`: a move's own weapon. At most `maxNear` other heroes' weapons draw
	-- at once (phones fewer, by preset). PLACEHOLDER ART: part-built until the VFX pass.
	conjure = {
		holdBasic = 1.4,
		holdSkill = 1.2,
		holdSuper = 2.2,
		fade = 0.3,
		flash = 2.2, -- the summon flash's size (studs)
		alpha = 0.25, -- how see-through the hard-light panels are
		maxNear = { low = 2, medium = 5, high = 10 },
		sets = { Gunslinger = "rifle", Gadgeteer = "driver", Shadow = "knives", Blade = "flash" },
		moves = {
			-- Marksman: the long rifle for most, the grapple launcher, the flare, the giant railgun
			RecoilJump = "grapple",
			GrenadeRoll = "flare",
			HighNoon = "railgun",
			-- Engineer: the hook claw, the piston arm, the dome emitter, the mech's arm cannon
			GrappleYank = "hookclaw",
			ShockMines = "piston",
			HoloDecoy = "emitter",
			Hoverboard = "emitter",
			MechSuit = "emitter",
			TurretDrop = "emitter",
			FixItDrone = "emitter",
			-- Trickster: the chain blade, the cards
			ChainSickle = "chainblade",
			NightMark = "cards",
			WallRunStrike = "cards",
			SmokeBomb = "cards",
		},
	},
	-- the Rogue rework's constructs on devices (Fx.ConjureFx): Shield Dome's hex panels, Hall of Mirrors' mirrors (by
	-- preset, phones fewer), the Card Trap's standing cards, the Light Bridge's panels underfoot
	constructs = {
		domePanels = { low = 6, medium = 10, high = 14 },
		hallMirrors = { low = 4, medium = 6, high = 8 },
		trapCards = { low = 5, medium = 8, high = 12 },
		bridgePanels = 5,
		weakRing = 1.6, -- Weak Spot's lock ring over the robot (studs)
	},
	-- (list-combat 2026-11-20, the supers round) the supers' own Blender meshes: the light column's helix `helix` x its
	-- width; Dawnburst's sunburst `dawn` x the radius (the mesh is 2 across); Meteor Leap's crater `crater` x the
	-- radius, held `craterHold` s before it fades
	-- the Sound path (2026-11-21, Fx.SoundFx; rules in Shared.SoundRules): every Sound hit's sound-wave ring and its camera
	-- shake ({ time, amount } up close, fading to nothing at `range` studs from your hero; CameraController drops it
	-- with Reduce motion or Camera motion Off), Echo Pulse's outlines through walls (at most `reveal` robots per
	-- preset, Highlights stay well under Roblox's 31), Sonic Shield's dome and its bounced shots, Bassquake's speaker
	-- stack and rings, Resonance's shiver. Phones draw the fewest (FxLib.pieces scales every part on top).
	sound = {
		shake = { hit = { 0.14, 0.45 }, big = { 0.35, 1.2 }, range = 90 },
		ring = { life = 0.35, size = 1.6 },
		reveal = { low = 4, medium = 8, high = 12 },
		revealColor = { 170, 255, 80 },
		shield = { radius = 4.2, pulse = 0.5 },
		stack = { height = 22, cones = { low = 2, medium = 3, high = 4 } },
		hum = { bands = { low = 2, medium = 3, high = 4 }, every = 0.25 },
	},
	-- the Reality path (2026-11-21, Fx.RealityFx; rules in Shared.RealityRules): robots redrawn as toys (at most `toys`
	-- per preset drawn at once: the rest stay robots on screen, still harmless), each a few parts welded to one root
	-- with an ink outline (SelectionBox, cheap); the what-if cut-out's size; Page Tear's paper sheets that fold the
	-- block down (`folds` per preset); the screen's comic page (one ColorCorrection named RealityScreen and a few
	-- frames: nothing in the world is recoloured)
	reality = {
		toys = { low = 6, medium = 10, high = 16 },
		duckSize = 4.2,
		doodleSize = 5,
		cutout = { height = 6.5, width = 3 },
		folds = { low = 2, medium = 4, high = 6 },
		outline = 0.06,
		page = { contrast = 0.35, saturation = 0.3, tint = { 255, 245, 225 } },
	},
	-- the Magnetism path (2026-11-21, Fx.MagnetFx; rules in Shared.MagnetRules): Polarity Flip's red and blue lines
	-- (at most `lines` a flip), Scrap Orbit's ring of scrap riding on the hero (`orbit` pieces per preset), Plate
	-- Ripper's torn plates flying off the stripped robots (`plates` a robot, the first `stripped` robots a tick), and
	-- Iron Maelstrom's vortex: its field-line rings and the ball of scrap over the centre (`ball` pieces per preset).
	-- Phones draw the fewest (FxLib.pieces scales every part on top); the cars and props it moves are ThrowFly's.
	magnet = {
		red = { 235, 45, 55 },
		blue = { 60, 130, 255 },
		lines = 5,
		orbit = { low = 5, medium = 8, high = 10 },
		plates = 3,
		stripped = 4,
		ball = { low = 6, medium = 10, high = 14 },
		vortexRings = { low = 2, medium = 3, high = 4 },
		shake = { 0.25, 0.8 },
	},
	-- the Mimic path (2026-11-21, Fx.MimicFx; rules in Shared.MimicRules, numbers in Config.Mimic): the giant copy's
	-- pieces per preset (Grand Mimicry: the robot's frame in a few chrome blocks), the mirror double's shimmer band,
	-- the copy-scan line's look, and the screen's chrome (one ColorCorrection named MimicScreen: nothing in the world
	-- is recoloured)
	mimic = {
		giantParts = { low = 6, medium = 9, high = 12 },
		shimmer = 0.6, -- seconds the mirror shimmer takes to run up a copy
		scan = { height = 6, thick = 0.12, width = 3.4 },
		screen = { saturation = -0.35, contrast = 0.15, tint = { 215, 235, 255 } },
	},
	-- the Gale path (2026-11-23, Fx.GaleFx; rules in Shared.GaleRules): mint-white air with sky-white streaks. Calm Eye's
	-- cyclone is drawn round at most `eyes` heroes per preset (the nearest first, your own always) with `eyeStreaks`
	-- streaks each; Howling Funnel draws `funnelRings` rings up its height and `debris` pieces of street whirling round
	-- it; Low Pressure's inrush draws `inrush` streaks. Phones (low) draw the fewest.
	gale = {
		air = { 170, 240, 200 },
		sky = { 235, 250, 255 },
		eyes = { low = 2, medium = 4, high = 6 },
		eyeStreaks = { low = 3, medium = 5, high = 8 },
		funnelRings = { low = 4, medium = 6, high = 9 },
		debris = { low = 3, medium = 6, high = 10 },
		inrush = { low = 3, medium = 5, high = 8 },
		funnelHeight = 46,
		spin = 1.2, -- turns a second of the funnel's debris
		shake = { 0.25, 0.8 },
	},
	-- the Energy path (2026-11-21, Fx.EnergyFx; rules in Shared.EnergyRules): magenta plasma with a white-hot core.
	-- Kinetic Sink's glow on the hero swells with its store; Burn Bright's burning outline and the glowing outline
	-- on a Primed Pitch thing are Highlights (Roblox draws few at once: at most `outlines` heroes and `primed`
	-- things per preset, the nearest first); Hex Barrier's panels get `hexCells` hexagon cells each; Go Nova's
	-- rings (`novaRings` per preset) and the cluster sparks come out of FxLib's budgets on top.
	energy = {
		core = { 250, 40, 225 },
		hot = { 255, 230, 250 },
		outlines = { low = 2, medium = 4, high = 6 },
		primed = { low = 2, medium = 3, high = 5 },
		hexCells = { low = 1, medium = 3, high = 5 },
		novaRings = { low = 2, medium = 3, high = 5 },
		shake = { 0.3, 0.9 },
	},
	supers = { helix = 1.35, dawn = 1.3, crater = 0.65, craterHold = 1.6 },
	hurt = {
		heavy = 0.12,
		gap = 0.08,
		arrow = { life = 0.7, pool = 4, ring = 0.62, width = 0.3, color = { 255, 40, 40 } },
		shake = { 0.12, 0.25 },
		shakeHeavy = { 0.22, 0.6 },
	},
	-- the newer robots' effects (CombatFx): the Sniper's aim laser (it thickens and blinks for the locked last
	-- part) and its tracer round, the Interceptor's net, the Grappler's hook on its cable, the Bomber's grenade
	-- (its light blinks faster as it falls), its burning patch and blast, the Medic Unit's repair beam, the
	-- Captain's rally ring and the Mimic's glitch reveal. `shake` is how near a blast shakes your camera.
	-- the famous fakes (lore step 4): a fake's face cracking within `unmaskNear` studs of you flashes your
	-- screen and freezes your hero for `unmaskPause` seconds (a hit-stop), with a camera punch
	fakes = { unmaskNear = 60, unmaskPause = 0.12 },
	-- world bosses taking hits (boss fights pass, 2026-11-20; WorldFx): a pale flash (`flash` fill transparency, fading
	-- over flashTime) at most every flashGap s when its hp drops, and every chunkEvery of its max hp lost `chunks`
	-- (per preset) of its own debris fly off it at out / up studs/s and fade after `life` s, within `range` of the camera
	boss = {
		flash = 0.55,
		flashTime = 0.14,
		flashGap = 0.45,
		chunkEvery = 0.04,
		chunks = { low = 2, medium = 4, high = 6 },
		out = 30,
		up = 34,
		life = 5,
		range = 600,
		-- (polish pass 20, phone performance) its telegraphs, strike effects and look sparks are drawn only on devices
		-- whose camera is within this many studs (flat) of them; further away only the body moves and swings
		drawRange = 1000,
		-- the MVP spotlight once it falls (boss fights pass 2): `delay` s after the kill (its collapse plays first), for
		-- `time` s, seen within `range` studs; a gold light column `column` tall and `width` across over each MVP
		mvp = { delay = 3, time = 8, range = 700, column = 70, width = 5 },
		-- the loot fly-in onto a fighter once it falls: Credit coins (one per `perCoin` Credits, `coins` min and max) and
		-- one orb per gear drop (at most `orbs`) leave it `gap` s apart and land after `fly` s on an arc `up` studs high;
		-- skipped beyond `range` studs; the result card follows the last one
		loot = {
			delay = 2.5,
			coins = { 6, 16 },
			perCoin = 150,
			orbs = 5,
			gap = 0.08,
			fly = 1.1,
			up = 30,
			range = 900,
		},
	},
	robots = {
		-- the killing blow (EnemyRenderer.fling, 2026-11-23, "I want to FEEL like a superhero"): your own kill throws
		-- the robot away from you, `out` studs/s flat (a random pick between) and `up` up, tumbling `spin` rad/s,
		-- under `gravity`, and it bursts where it lands or after `life` s; at most `max` in the air at once
		fling = { max = 4, out = { 38, 55 }, up = 34, spin = 9, gravity = 90, life = 1.1 },
		-- (polish pass 4, nate: mission bosses "felt flat") a mini boss's defeat (EnemyRenderer.topple): it sinks `sink`
		-- of its height to its knees over `kneel` s, topples over away from the blow in `fall` s (`lie` more of its height
		-- down), lies `hold` s, then bursts into its pieces
		topple = { kneel = 0.35, fall = 0.45, hold = 0.6, sink = 0.15, lie = 0.22 },
		-- ally: (list-combat 2026-11-20) a lock on another hero within `near` studs pings from them, quieter and lower
		aim = {
			color = { 255, 40, 40 },
			width = 0.1,
			lockWidth = 0.3,
			blink = 14,
			dot = 0.6,
			ally = { near = 90, volume = 0.35, pitch = 2.2 },
		},
		tracer = { color = { 255, 240, 210 }, glow = { 255, 80, 60 }, length = 14, width = 0.22 },
		net = { color = { 190, 235, 255 }, size = 4.5, spin = 8 },
		-- (list-combat 2026-11-20) the claw bites: biteSparks off a caught hero, wallSparks and a scorch on a wall;
		-- the cable is `taut` times thicker while it holds
		hook = {
			cable = 0.16,
			color = { 60, 60, 66 },
			claw = { 200, 120, 50 },
			hold = 1.6,
			reel = 0.2,
			biteSparks = 6,
			wallSparks = 4,
			taut = 1.5,
		},
		-- (list-combat 2026-11-20) any robot's melee blow: a hot streak `range` studs over `cone` degrees and a fist
		-- flash, drawn within `near` studs of you, with Config.Audio.impact.whoosh
		swing = { color = { 255, 150, 110 }, range = 5.5, cone = 100, near = 150 },
		-- (first-30 2026-11-20) the blow that takes down a robot you hit (Fx.KoFx; elites get FinisherFx instead): a
		-- `stop` s hit stop, a heavier shake {time, amount}, the heavy thud a little lower, and a big gold word from
		-- `words` at most every `gap` s (a sweep of many robots shows one); none of it with Reduce flashing on
		ko = {
			stop = 0.08,
			shake = { 0.22, 0.7 },
			pitch = 0.8,
			gap = 0.6,
			color = { 255, 205, 70 },
			words = { "KO!", "SCRAPPED!", "WRECKED!", "BUSTED!" },
		},
		-- (polish pass 27) a robot's wind-up marker on the floor (CombatFx.warn): its Neon outline's and fill's alphas and the
		-- arc's edge lines' width, so a slam or sweep reads on a phone (was a 0.5-alpha plain disc and 0.4-stud lines).
		-- NATE TO TUNE
		warn = { outline = 0.3, fill = 0.35, edge = 0.6, neon = true },
		lob = { gravity = 80, size = 0.7, blink = { 4, 16 }, mesh = 1.5 }, -- mesh: the Blender grenade's scale on size
		zone = { color = { 255, 110, 30 }, core = { 255, 200, 70 }, every = 0.2 },
		mend = { color = { 80, 240, 140 }, width = 0.25, packet = 0.3 },
		rally = { color = { 255, 205, 70 }, life = 0.7 },
		reveal = { colors = { { 60, 240, 255 }, { 255, 60, 220 } }, squares = 10, life = 0.4 },
		boom = { color = { 255, 150, 50 }, chunks = 5, shake = 40 },
	},
	trail = { boostLife = 0.4 },
	-- the Leap crouch's hold-to-charge rings (nate's playtest 2026-11-19): a ring at the feet every `every` s,
	-- growing from size[1] to size[2] studs as the charge fills, and a bright `full` ring once it is full
	charge = { every = 0.08, size = { 3, 12 }, full = 16 },
	voltColor = { 120, 210, 255 },
	weaponColor = { 240, 236, 225 }, -- weapon moves: a bright steel streak
	enemyShotColor = { 255, 110, 80 },
	critColor = { 255, 210, 60 },
	-- Comic style: a sound word on skill and super hits, by set (all original words)
	words = {
		Volt = { "ZAP!", "KRAK!", "BZZT!" },
		Weapon = { "WHAM!", "CLANG!", "KA-CHUNK!" }, -- weapon moves (Config.Weapons.skills)
		Frost = { "CRACK!", "FWOOSH!", "KSSH!" },
		Titan = { "POW!", "WHAM!", "KABOOM!" },
		Pulse = { "VWIP!", "SHHRAK!", "KRA-THOOOM!" }, -- Space (2026-11-21): a portal snapping, space tearing, the rift
		Blade = { "SHING!", "SLASH!", "KSHHK!" },
		-- the other paths (overhaul plan step 6)
		Fire = { "FWOOM!", "SIZZLE!", "KA-BLAZE!" },
		Earth = { "KRUNCH!", "THUD!", "KA-RUMBLE!" },
		Tide = { "SPLOOSH!", "SPLASH!", "KER-SPLOOSH!" },
		-- the Rogue rework (2026-11-21): conjured light, never gunpowder or metal
		Gunslinger = { "PSHEW!", "ZAANG!", "KRA-ZAAAAM!" }, -- Marksman: a light round, a pierce, the railgun
		Gadgeteer = { "KLIK!", "VMMM!", "KA-CHUNNNK!" }, -- Engineer: a panel clicking in, a construct's hum, the mech
		Shadow = { "GONE!", "FWISH!", "SHA-SHAAANG!" }, -- Trickster: a magic reveal, a card flick, mirrors breaking
		Martial = { "KIAI!", "WHAP!", "SHA-BOOM!" },
		Juggernaut = { "CLANK!", "KRASH!", "KRA-KOOM!" },
		Colossus = { "STOMP!", "WHUMP!", "QUAAAKE!" },
		Beast = { "RRAWR!", "SKRATCH!", "GRRRAAAH!" },
		Mind = { "VMMM!", "PSHEW!", "BRAAAM!" },
		Spirit = { "HWOOO!", "SHRRIP!", "WOOO-SLAM!" }, -- Soul (2026-11-21): a ghost moan, a core torn loose, the colossus
		Light = { "TING!", "FWING!", "SHA-BLAAAM!" },
		Nature = { "THWIP!", "SKRITCH!", "KA-BLOOOM!" }, -- 2026-11-21
		Time = { "TIK!", "TOK!", "KLA-DONNNG!" }, -- 2026-11-21: a clock's tick, its tock, the great bell
		Dark = { "SHLUK!", "GLRRK!", "KRA-THUMMM!" }, -- 2026-11-21: ink spiking up, the dark swallowing, the hand
		Sound = { "BWOMP!", "WUBB!", "KA-BWOOOM!" }, -- 2026-11-21: a clap's pop, the bass's wobble, the drop
		Morph = { "SPLORP!", "CHOMP!", "KA-STOMPP!" }, -- 2026-11-21: a shape popping, a creature's bite, the stampede
		Reality = { "CRACK!", "SNAP!", "RRRIP!" }, -- 2026-12-25 (tone pass; was pop, squeak): stone cracking, the page tearing
		Magnet = { "KLANK!", "SHHNNK!", "KRA-KRUNCH!" }, -- 2026-11-21: metal slamming, filings snapping in, the scrap ball
		Energy = { "VWOMM!", "FWASSH!", "KA-THOOOOM!" }, -- 2026-11-21: a plasma pop, the release, the nova
		Gale = { "FWIP!", "WHOOOSH!", "HOOOWWL!" }, -- 2026-11-23: a dart of air, a gust, the funnel
		Mimic = { "SHLINK!", "BLOOP!", "KA-SPLOOSH!" }, -- 2026-11-21: a blade forming, a quicksilver drop, the giant melting
	},
	warnColor = { 255, 60, 50 }, -- enemy attack telegraphs
	awakenColor = { 255, 235, 120 },
	slashSegments = 9, -- pieces in an arc slash
	fieldPulse = 0.5, -- seconds between field pulses
	-- The effects library (overhaul plan step 3; client Fx/FxLib, rules in Shared.FxPlan): textured particles
	-- under the part-built shapes. Textures are the generated sheets (art/fx/textures.py -> art/export/fx), all
	-- uploaded (`id`; flip = the sheet's grid); `builtin` is Roblox's particle image, used only for an id of 0.
	lib = {
		textures = {
			spark = {
				builtin = "rbxasset://textures/particles/sparkles_main.dds",
				id = 107600308094410,
				file = "spark.png",
			},
			glow = {
				builtin = "rbxasset://textures/particles/sparkles_main.dds",
				id = 117655751672803,
				file = "glow.png",
			},
			smoke = {
				builtin = "rbxasset://textures/particles/smoke_main.dds",
				id = 117000906258524,
				file = "smoke_4x4.png",
				flip = 4,
			},
			shock = {
				builtin = "rbxasset://textures/particles/explosion01_shockwave_main.dds",
				id = 132299060283270,
				file = "shock.png",
			},
			core = {
				builtin = "rbxasset://textures/particles/explosion01_core_main.dds",
				id = 86679814213759,
				file = "core.png",
			},
			implode = {
				builtin = "rbxasset://textures/particles/explosion01_implosion_main.dds",
				id = 106891201706039,
				file = "implode.png",
			},
			ember = {
				builtin = "rbxasset://textures/particles/fire_sparks_main.dds",
				id = 103614765572609,
				file = "ember.png",
			},
			fire = {
				builtin = "rbxasset://textures/particles/fire_main.dds",
				id = 133350968077744,
				file = "fire_4x4.png",
				flip = 4,
			},
			crackle = {
				builtin = "rbxasset://textures/particles/sparkles_main.dds",
				id = 72858283666583,
				file = "electric_4x4.png",
				flip = 4,
			},
			vortex = {
				builtin = "rbxasset://textures/particles/forcefield_vortex_main.dds",
				id = 75975265289999,
				file = "vortex.png",
			},
			-- the other paths (overhaul plan step 6): each path's own particle shape
			flake = {
				builtin = "rbxasset://textures/particles/sparkles_main.dds",
				id = 117086646945232,
				file = "flake.png",
			},
			bubble = {
				builtin = "rbxasset://textures/particles/explosion01_shockwave_main.dds",
				id = 79950084877027,
				file = "bubble.png",
			},
			rock = {
				builtin = "rbxasset://textures/particles/smoke_main.dds",
				id = 91634714206088,
				file = "rock.png",
			},
			leaf = {
				builtin = "rbxasset://textures/particles/sparkles_main.dds",
				id = 71055974786369,
				file = "leaf.png",
			},
			glyph = {
				builtin = "rbxasset://textures/particles/explosion01_shockwave_main.dds",
				id = 115550231455861,
				file = "glyph.png",
			},
			slash = {
				builtin = "rbxasset://textures/particles/sparkles_main.dds",
				id = 80607054467730,
				file = "slash.png",
			},
			star = {
				builtin = "rbxasset://textures/particles/sparkles_main.dds",
				id = 138717851916937,
				file = "star.png",
			},
			hex = {
				builtin = "rbxasset://textures/particles/sparkles_main.dds",
				id = 124065226973490,
				file = "hex.png",
			},
			ink = {
				builtin = "rbxasset://textures/particles/smoke_main.dds",
				id = 86085731469540,
				file = "ink.png",
			},
			-- every ability's own look (nate's playtest 2026-11-19, Config.FxMoves): a ground rune circle and a
			-- scorch mark, drawn by art/fx/textures.py --moves, uploaded from the cloud 2026-11-19 (Image assets).
			rune = {
				builtin = "rbxasset://textures/particles/explosion01_shockwave_main.dds",
				id = 125111477106243,
				file = "rune.png",
			},
			scorch = {
				builtin = "rbxasset://textures/particles/smoke_main.dds",
				id = 131428080752757,
				file = "scorch.png",
			},
			-- a downed robot's loose nut (gap-wrecks, 2026-11-19: the wreck's pop, art/fx/textures.py --wrecks; uploaded
			-- from the cloud as an Image asset)
			bolt = {
				builtin = "rbxasset://textures/particles/smoke_main.dds",
				id = 127209369475474,
				file = "bolt.png",
			},
			-- a chunk of rubble off a throw landing or a wall smash (gap-fx3, 2026-11-19: art/fx/textures.py --chips;
			-- uploaded from the cloud as an Image asset), tinted in the ground's or the wall's colour
			chip = {
				builtin = "rbxasset://textures/particles/smoke_main.dds",
				id = 133274880401189,
				file = "chip.png",
			},
			-- the comic hit star (list-combat 2026-11-20, art/fx/hitstar.py; uploaded from the cloud as an Image asset): a
			-- jagged starburst in a black ink rim that pops on every Comic hit, tinted in the hit colour
			hitstar = {
				builtin = "rbxasset://textures/particles/sparkles_main.dds",
				id = 102945056980891,
				file = "hitstar.png",
			},
		},
		-- each particle kind: size from and to (studs), life (s, min max), speed (min max), spread (deg),
		-- drag, rise (upward acceleration, negative falls), light (emission), alpha (start transparency),
		-- spin (deg a second), face: "camera" (default), "streak" (along its velocity) or "flat" (lies flat)
		kinds = {
			-- one comic hit star a Comic hit (CombatFx.impact): pops from a fifth of its size to full and fades, a
			-- little turn; light 0 so its ink rim stays black
			hitstar = {
				tex = "hitstar",
				size = { 1, 4 },
				life = { 0.14, 0.18 },
				speed = { 0, 0 },
				spread = 0,
				drag = 0,
				rise = 0,
				light = 0,
				alpha = 0,
				spin = 60,
			},
			-- a weighty hit's spray (CombatFx.hitSparks, 2026-11-20: was part-built bars): hot streaks out of the hit
			-- along its direction, falling a little
			hitspark = {
				tex = "spark",
				size = { 0.6, 0 },
				life = { 0.25, 0.5 },
				speed = { 18, 38 },
				spread = 45,
				drag = 4,
				rise = -45,
				light = 1,
				alpha = 0,
				face = "streak",
			},
			spark = {
				tex = "spark",
				size = { 0.42, 0 },
				life = { 0.25, 0.55 },
				speed = { 22, 46 },
				spread = 180,
				drag = 5,
				rise = -48,
				light = 1,
				alpha = 0,
				face = "streak",
			},
			crackle = {
				tex = "crackle",
				size = { 1.4, 0.4 },
				life = { 0.08, 0.16 },
				speed = { 0, 4 },
				spread = 180,
				drag = 0,
				rise = 0,
				light = 1,
				alpha = 0,
				spin = 400,
			},
			glow = {
				tex = "glow",
				size = { 1.2, 4.6 },
				life = { 0.12, 0.18 },
				speed = { 0, 0 },
				spread = 0,
				drag = 0,
				rise = 0,
				light = 1,
				alpha = 0.45,
			},
			core = {
				tex = "core",
				size = { 1.8, 6.2 },
				life = { 0.18, 0.26 },
				speed = { 0, 0 },
				spread = 0,
				drag = 0,
				rise = 0,
				light = 1,
				alpha = 0.35,
				spin = 90,
			},
			smoke = {
				tex = "smoke",
				size = { 2.4, 8 },
				life = { 1.2, 2 },
				speed = { 3, 9 },
				spread = 180,
				drag = 2,
				rise = 3,
				light = 0,
				alpha = 0.35,
				spin = 40,
			},
			dust = {
				tex = "smoke",
				size = { 3, 10 },
				life = { 1.2, 1.9 },
				speed = { 10, 18 },
				spread = 25,
				drag = 3,
				rise = 1,
				light = 0,
				alpha = 0.32,
				spin = 30,
			},
			-- the Smoke Bomb's cloud (gap polish 2026-11-19, GadgetFx): big slow puffs that hang over the blinded
			-- area, topped up while it lasts (Config.Fx.polish.smoke)
			cloud = {
				tex = "smoke",
				size = { 5, 13 },
				life = { 1.6, 2.2 },
				speed = { 1, 3 },
				spread = 180,
				drag = 1.5,
				rise = 1.2,
				light = 0,
				alpha = 0.25,
				spin = 20,
			},
			ember = {
				tex = "ember",
				size = { 0.5, 0.1 },
				life = { 0.8, 1.5 },
				speed = { 6, 18 },
				spread = 180,
				drag = 2,
				rise = 10,
				light = 1,
				alpha = 0,
			},
			flame = {
				tex = "fire",
				size = { 2.5, 0.5 },
				life = { 0.3, 0.5 },
				speed = { 4, 10 },
				spread = 180,
				drag = 3,
				rise = 12,
				light = 0.8,
				alpha = 0.1,
			},
			shard = {
				tex = "spark",
				size = { 0.8, 0.2 },
				life = { 0.3, 0.55 },
				speed = { 18, 34 },
				spread = 180,
				drag = 3,
				rise = -40,
				light = 0.6,
				alpha = 0,
				face = "streak",
				spin = 200,
			},
			-- a downed robot's nuts and bits (gap-wrecks, 2026-11-19): tumble out, fall and bounce away; tinted
			-- in the robot's suit and metal colours, never bright
			bolt = {
				tex = "bolt",
				size = { 0.55, 0.4 },
				life = { 0.55, 0.85 },
				speed = { 12, 22 },
				spread = 70,
				drag = 1.5,
				rise = -55,
				light = 0,
				alpha = 0,
				spin = 420,
			},
			-- rubble chips off a throw landing or a wall smash (gap-fx3, 2026-11-19): kicked out, tumbling, falling
			-- fast; tinted in the ground's or wall's own colour, never bright
			chip = {
				tex = "chip",
				size = { 1.5, 1.1 },
				life = { 0.7, 1.2 },
				speed = { 16, 32 },
				spread = 55,
				drag = 1.2,
				rise = -70,
				light = 0,
				alpha = 0,
				spin = 360,
			},
			wisp = {
				tex = "glow",
				size = { 1.2, 0 },
				life = { 0.5, 0.9 },
				speed = { 3, 8 },
				spread = 180,
				drag = 1,
				rise = 6,
				light = 0.55,
				alpha = 0.4,
			},
			vortex = {
				tex = "vortex",
				size = { 6, 1 },
				life = { 0.3, 0.4 },
				speed = { 0, 0 },
				spread = 0,
				drag = 0,
				rise = 0,
				light = 1,
				alpha = 0.4,
				spin = 360,
			},
			implode = {
				tex = "implode",
				size = { 7, 1 },
				life = { 0.35, 0.45 },
				speed = { 0, 0 },
				spread = 0,
				drag = 0,
				rise = 0,
				light = 1,
				alpha = 0.4,
			},
			shock = {
				tex = "shock",
				size = { 1, 1 },
				life = { 0.32, 0.32 },
				speed = { 0.01, 0.01 },
				spread = 0,
				drag = 0,
				rise = 0,
				light = 1,
				alpha = 0.35,
				face = "flat",
			},
			-- the other paths (overhaul plan step 6)
			flake = { -- Frost: snowflakes that drift down
				tex = "flake",
				size = { 0.8, 0.3 },
				life = { 0.6, 1.1 },
				speed = { 4, 12 },
				spread = 180,
				drag = 2,
				rise = -8,
				light = 0.8,
				alpha = 0,
				spin = 120,
			},
			bubble = { -- Tide: bubbles that swell and rise
				tex = "bubble",
				size = { 0.35, 0.8 },
				life = { 0.5, 0.9 },
				speed = { 4, 10 },
				spread = 180,
				drag = 2,
				rise = 8,
				light = 0.1,
				alpha = 0.35,
			},
			rock = { -- Earth, Colossus, Titan: chunks that tumble and fall
				tex = "rock",
				size = { 1.3, 0.9 },
				life = { 0.5, 0.8 },
				speed = { 14, 26 },
				spread = 70,
				drag = 1,
				rise = -60,
				light = 0,
				alpha = 0,
				spin = 300,
			},
			leaf = { -- Earth: leaves off the vines
				tex = "leaf",
				size = { 0.9, 0.7 },
				life = { 0.8, 1.2 },
				speed = { 6, 14 },
				spread = 180,
				drag = 2,
				rise = -6,
				light = 0,
				alpha = 0,
				spin = 220,
			},
			glyph = { -- Mind, Spirit: one sigil that opens and fades
				tex = "glyph",
				size = { 2, 8 },
				life = { 0.45, 0.55 },
				speed = { 0, 0 },
				spread = 0,
				drag = 0,
				rise = 0,
				light = 1,
				alpha = 0.4,
				spin = 60,
			},
			slash = { -- Blade: thin cuts streaking out
				tex = "slash",
				size = { 3, 0.8 },
				life = { 0.12, 0.2 },
				speed = { 18, 30 },
				spread = 180,
				drag = 6,
				rise = 0,
				light = 1,
				alpha = 0,
				face = "streak",
			},
			star = { -- Light, Martial, Gunslinger, Titan: a twinkle
				tex = "star",
				size = { 1, 0 },
				life = { 0.12, 0.22 },
				speed = { 0, 6 },
				spread = 180,
				drag = 2,
				rise = 0,
				light = 1,
				alpha = 0,
				spin = 180,
			},
			hex = { -- Gadgeteer: little hexagon plates
				tex = "hex",
				size = { 0.8, 0.3 },
				life = { 0.35, 0.6 },
				speed = { 8, 18 },
				spread = 180,
				drag = 3,
				rise = -10,
				light = 1,
				alpha = 0,
				spin = 200,
			},
			ink = { -- Shadow: dark ink blots
				tex = "ink",
				size = { 1.4, 2.8 },
				life = { 0.5, 0.8 },
				speed = { 6, 14 },
				spread = 180,
				drag = 3,
				rise = -20,
				light = 0,
				alpha = 0.1,
				spin = 60,
			},
			-- Nature (2026-11-21): golden pollen that hangs and drifts up, and blossom petals that flutter down (the
			-- uploaded glow and leaf sheets, tinted; no new upload)
			pollen = {
				tex = "glow",
				size = { 0.3, 0.12 },
				life = { 0.8, 1.4 },
				speed = { 2, 6 },
				spread = 180,
				drag = 2.5,
				rise = 2,
				light = 0.35,
				alpha = 0.3,
			},
			petal = {
				tex = "leaf",
				size = { 0.8, 0.6 },
				life = { 1.0, 1.6 },
				speed = { 4, 10 },
				spread = 180,
				drag = 2.5,
				rise = -3,
				light = 0,
				alpha = 0,
				spin = 160,
			},
			-- Time (2026-11-21): golden sand grains that pour and hang (they fall slowly: time is thick round them), and
			-- the small brass chime glints of a clock's ticking (the uploaded spark and star sheets, tinted; no upload)
			sand = {
				tex = "spark",
				size = { 0.35, 0.25 },
				life = { 0.9, 1.5 },
				speed = { 2, 7 },
				spread = 180,
				drag = 3,
				rise = -4,
				light = 0.6,
				alpha = 0,
			},
			chime = {
				tex = "star",
				size = { 0.7, 0 },
				life = { 0.15, 0.3 },
				speed = { 0, 3 },
				spread = 180,
				drag = 1,
				rise = 1,
				light = 1,
				alpha = 0,
				spin = 30,
			},
			-- Dark (2026-11-21): gloom, thick purple-black smoke that rolls low and sinks (light 0 so it reads as dark,
			-- not glow); voidmotes, tiny violet sparks of the void that drift up and wink out (the eyes' glint); spatter,
			-- ink droplets flung out that fall fast (the uploaded smoke, glow and spark sheets, tinted; no upload)
			gloom = {
				tex = "smoke",
				size = { 2.4, 5 },
				life = { 0.8, 1.3 },
				speed = { 2, 6 },
				spread = 180,
				drag = 2,
				rise = -1.5,
				light = 0,
				alpha = 0.15,
				spin = 20,
			},
			voidmote = {
				tex = "glow",
				size = { 0.45, 0 },
				life = { 0.6, 1 },
				speed = { 1, 4 },
				spread = 180,
				drag = 1,
				rise = 2,
				light = 1,
				alpha = 0,
			},
			spatter = {
				tex = "spark",
				size = { 0.55, 0.2 },
				life = { 0.3, 0.5 },
				speed = { 14, 28 },
				spread = 70,
				drag = 3,
				rise = -45,
				light = 0,
				alpha = 0,
				face = "streak",
			},
			-- Energy (2026-11-21): plasma, a soft magenta-white glob of raw energy that swells and fades as it drifts
			-- up; hexmote, a small hexagon cell of hard energy that spins off a shield or a release (the uploaded
			-- glow and hex sheets, tinted; no upload)
			-- Gale (2026-11-23): windstreak, a thin fast streak of air that stretches and is gone; swirlmote, a fleck of
			-- grit and leaf whirled up and round (the uploaded glow and leaf sheets, tinted; no upload)
			windstreak = {
				tex = "glow",
				size = { 1.3, 0 },
				life = { 0.18, 0.32 },
				speed = { 18, 30 },
				spread = 40,
				drag = 3,
				rise = 0,
				light = 0.6,
				alpha = 0.35,
			},
			swirlmote = {
				tex = "leaf",
				size = { 0.6, 0.4 },
				life = { 0.7, 1.1 },
				speed = { 6, 12 },
				spread = 180,
				drag = 2,
				rise = 4,
				light = 0.2,
				alpha = 0,
				spin = 300,
			},
			plasma = {
				tex = "glow",
				size = { 0.8, 0.15 },
				life = { 0.25, 0.45 },
				speed = { 8, 18 },
				spread = 120,
				drag = 4,
				rise = 6,
				light = 1,
				alpha = 0,
			},
			hexmote = {
				tex = "hex",
				size = { 0.7, 0.1 },
				life = { 0.3, 0.55 },
				speed = { 6, 14 },
				spread = 160,
				drag = 3,
				rise = 3,
				light = 1,
				alpha = 0.1,
				spin = 240,
			},
			-- Magnetism (2026-11-21): filing, an iron filing, a dark sliver that snaps along a field line and spins;
			-- polar, a small hard glint of a pole (tinted red or blue by the move), quick and bright (the uploaded chip
			-- and spark sheets, tinted; no upload)
			filing = {
				tex = "chip",
				size = { 0.35, 0.2 },
				life = { 0.35, 0.6 },
				speed = { 14, 26 },
				spread = 25,
				drag = 5,
				rise = 0,
				light = 0,
				alpha = 0,
				spin = 600,
			},
			polar = {
				tex = "spark",
				size = { 0.9, 0.1 },
				life = { 0.2, 0.35 },
				speed = { 6, 14 },
				spread = 90,
				drag = 3,
				rise = 2,
				light = 1,
				alpha = 0,
			},
			-- Morph (2026-11-21): puff, the cartoon smoke of a shape popping (fat, pale, quick to swell and gone);
			-- fur, little tufts shed off a creature that tumble down; feather, a feather that rocks as it falls (the
			-- uploaded smoke, spark and leaf sheets, tinted; no upload)
			puff = {
				tex = "smoke",
				size = { 1.6, 3.4 },
				life = { 0.35, 0.6 },
				speed = { 6, 12 },
				spread = 180,
				drag = 6,
				rise = 1,
				light = 0,
				alpha = 0.3,
				spin = 40,
			},
			fur = {
				tex = "spark",
				size = { 0.4, 0.3 },
				life = { 0.6, 1.0 },
				speed = { 4, 10 },
				spread = 120,
				drag = 2,
				rise = -6,
				light = 0.2,
				alpha = 0,
				spin = 90,
			},
			feather = {
				tex = "leaf",
				size = { 0.9, 0.7 },
				life = { 1.0, 1.6 },
				speed = { 3, 8 },
				spread = 180,
				drag = 3,
				rise = -2,
				light = 0,
				alpha = 0,
				spin = 200,
			},
			-- Space (the rework, 2026-11-21): stardust, tiny white-blue stars that hang and twinkle out (space is still
			-- round them, they barely drift); Soul: soulfire, cold ghost flames that lick UP off a robot's core (the
			-- uploaded spark and fire sheets, tinted; no upload)
			stardust = {
				tex = "star",
				size = { 0.4, 0.05 },
				life = { 0.6, 1.1 },
				speed = { 1, 5 },
				spread = 180,
				drag = 4,
				rise = 0,
				light = 1,
				alpha = 0,
				spin = 40,
			},
			-- the Rogue rework (2026-11-21; the uploaded sheets, tinted, no upload): photon, thin streaks of light that
			-- shoot straight out and stop (the Marksman's conjured rounds); hardlight, small hex panels that hang, turn
			-- and blink out (the Engineer's constructs coming apart); glitter, tiny twinkles that drift down slowly
			-- (the Trickster's stage magic)
			photon = {
				tex = "spark",
				size = { 0.5, 0.05 },
				life = { 0.15, 0.3 },
				speed = { 30, 55 },
				spread = 60,
				drag = 8,
				rise = 0,
				light = 1,
				alpha = 0,
				face = "streak",
			},
			hardlight = {
				tex = "hex",
				size = { 0.9, 0.2 },
				life = { 0.4, 0.8 },
				speed = { 3, 9 },
				spread = 180,
				drag = 5,
				rise = 2,
				light = 1,
				alpha = 0.1,
				spin = 90,
			},
			glitter = {
				tex = "star",
				size = { 0.25, 0.03 },
				life = { 0.6, 1.2 },
				speed = { 2, 8 },
				spread = 180,
				drag = 3,
				rise = -3,
				light = 1,
				alpha = 0,
				spin = 200,
			},
			-- Sound (2026-11-21): rings of bent air that pop out fast and thin (the shockwave sheet, tinted, small: the
			-- big ring stays FxLib.shock's), and equalizer flecks that shoot straight up like a level meter's peaks
			ripple = {
				tex = "shock",
				size = { 0.5, 5 },
				life = { 0.2, 0.3 },
				speed = { 0.01, 0.01 },
				spread = 0,
				drag = 0,
				rise = 0,
				light = 1,
				alpha = 0.4,
			},
			eqspark = {
				tex = "spark",
				size = { 0.6, 0.15 },
				life = { 0.3, 0.55 },
				speed = { 10, 22 },
				spread = 12,
				drag = 4,
				rise = 6,
				light = 1,
				alpha = 0,
			},
			-- Reality (2026-11-21): halftone, flat round print dots that pop out and hang (no glow: printed ink, light
			-- 0); glitchbit, square chips of shifted colour that jump and blink out; paperbit, scraps of torn paper
			-- that flutter down (the uploaded glow and chip sheets, tinted; no upload)
			halftone = {
				tex = "glow",
				size = { 0.6, 1.2 },
				life = { 0.45, 0.8 },
				speed = { 3, 9 },
				spread = 180,
				drag = 5,
				rise = 0,
				light = 0,
				alpha = 0.3,
			},
			glitchbit = {
				tex = "chip",
				size = { 0.6, 0.6 },
				life = { 0.15, 0.3 },
				speed = { 6, 16 },
				spread = 180,
				drag = 8,
				rise = 0,
				light = 1,
				alpha = 0,
			},
			paperbit = {
				tex = "chip",
				size = { 0.9, 0.7 },
				life = { 0.8, 1.3 },
				speed = { 6, 14 },
				spread = 80,
				drag = 3,
				rise = -8,
				light = 0,
				alpha = 0,
				spin = 260,
			},
			-- Mimic (2026-11-21): quickdrop, beads of liquid metal that fling out and fall (shiny, a little glow off the
			-- chrome); mirrorglint, sharp star glints off a mirror that flash and are gone; scanpixel, small cyan copy-scan
			-- squares that hang in a line and blink out (the uploaded bubble, star and hex sheets, tinted; no upload)
			quickdrop = {
				tex = "bubble",
				size = { 0.55, 0.3 },
				life = { 0.4, 0.75 },
				speed = { 8, 18 },
				spread = 110,
				drag = 2,
				rise = -30,
				light = 0.4,
				alpha = 0,
			},
			mirrorglint = {
				tex = "star",
				size = { 0.8, 0.05 },
				life = { 0.15, 0.3 },
				speed = { 0, 2 },
				spread = 180,
				drag = 6,
				rise = 0,
				light = 1,
				alpha = 0,
				spin = 180,
			},
			scanpixel = {
				tex = "hex",
				size = { 0.35, 0.35 },
				life = { 0.25, 0.45 },
				speed = { 1, 4 },
				spread = 180,
				drag = 6,
				rise = 1,
				light = 1,
				alpha = 0.1,
			},
			soulfire = {
				tex = "fire",
				size = { 1.6, 0.2 },
				life = { 0.4, 0.7 },
				speed = { 2, 6 },
				spread = 40,
				drag = 2,
				rise = 14,
				light = 1,
				alpha = 0.15,
			},
			-- every ability's own look (Config.FxMoves): both lie flat on the ground
			rune = { -- a rune circle that opens under a target or the caster's feet
				tex = "rune",
				size = { 3, 9 },
				life = { 0.5, 0.6 },
				speed = { 0.01, 0.01 },
				spread = 0,
				drag = 0,
				rise = 0,
				light = 1,
				alpha = 0.1,
				spin = 90,
				face = "flat",
			},
			scorch = { -- a dark scorch mark that lingers in a crater
				tex = "scorch",
				size = { 5, 7 },
				life = { 6, 8 },
				speed = { 0.01, 0.01 },
				spread = 0,
				drag = 0,
				rise = 0,
				light = 0,
				alpha = 0.2,
				spin = 10,
				face = "flat",
			},
		},
		-- what each element adds: on a hit (impact), along a bolt or beam (trail), at an area (burst), while a
		-- skill charges or a windup builds (charge) and at a super's big moment (super), and how many of each
		-- (counts are at the high preset; lower presets and the budget scale them down). Every path has its own
		-- element (overhaul plan step 6); weapons stay steel, energy is the fallback.
		-- grit (tone pass, nate 2026-12-24): what every hit, burst and super kicks up on top of its own element, in the
		-- street's colours (Config.Fx.tone.soot): a kind the element already draws takes the higher of the two counts
		grit = {
			impact = { smoke = 1, chip = 2 },
			burst = { smoke = 2, dust = 3, chip = 4 },
			super = { smoke = 4, dust = 5, chip = 6 },
		},
		elements = {
			electric = {
				impact = { spark = 10, crackle = 3, glow = 1 },
				trail = { crackle = 1, spark = 2 },
				burst = { spark = 24, crackle = 6, core = 1 },
				charge = { crackle = 1, spark = 3 },
				super = { spark = 30, crackle = 8, core = 1 },
			},
			ice = {
				impact = { shard = 8, flake = 3, glow = 1 },
				trail = { shard = 1, flake = 1 },
				burst = { shard = 20, flake = 10, smoke = 4, glow = 1 },
				charge = { flake = 2, shard = 1 },
				super = { flake = 30, shard = 16, smoke = 6, glow = 1 },
			},
			fire = {
				impact = { flame = 3, ember = 8, glow = 1 },
				trail = { flame = 1, ember = 2 },
				burst = { flame = 8, ember = 18, smoke = 5, core = 1 },
				charge = { ember = 3, flame = 1 },
				super = { flame = 14, ember = 30, smoke = 8, core = 1 },
			},
			earth = {
				impact = { dust = 2, rock = 5, shard = 2 },
				trail = { dust = 1, rock = 1 },
				burst = { dust = 8, rock = 12, leaf = 4 },
				charge = { rock = 2, dust = 1 },
				super = { leaf = 24, rock = 12, dust = 8 },
			},
			water = {
				impact = { shard = 8, bubble = 1, smoke = 2 },
				trail = { bubble = 1, shard = 1 },
				burst = { shard = 22, bubble = 3, smoke = 6 },
				charge = { bubble = 3 },
				super = { bubble = 6, shard = 32, smoke = 12 },
			},
			blade = {
				impact = { spark = 8, slash = 2, glow = 1 },
				trail = { slash = 1 },
				burst = { spark = 16, slash = 6 },
				charge = { spark = 2 },
				super = { slash = 12, spark = 24, glow = 1 },
			},
			ballistic = { -- bright brass sparks and twinkles; a little smoke only on the big ones
				impact = { spark = 7, star = 2 },
				trail = { spark = 1 },
				burst = { spark = 14, smoke = 3, star = 2 },
				charge = { spark = 2 },
				super = { star = 6, spark = 20, smoke = 4 },
			},
			tech = {
				impact = { spark = 6, hex = 4, glow = 1 },
				trail = { spark = 1, hex = 1 },
				burst = { spark = 14, hex = 10, core = 1 },
				charge = { hex = 2 },
				super = { hex = 24, spark = 16, core = 1 },
			},
			shadow = {
				impact = { smoke = 3, wisp = 3, ink = 3 },
				trail = { smoke = 1, ink = 1 },
				burst = { smoke = 8, wisp = 8, ink = 6, vortex = 1 },
				charge = { wisp = 2, smoke = 1 },
				super = { ink = 16, smoke = 12, wisp = 12, vortex = 1 },
			},
			force = {
				impact = { glow = 1, dust = 1, spark = 5, star = 1 },
				trail = { glow = 1 },
				burst = { dust = 8, core = 1, spark = 12, rock = 4 },
				charge = { dust = 1, glow = 1 },
				super = { dust = 14, rock = 10, core = 1, star = 3 },
			},
			ki = {
				impact = { star = 2, wisp = 4, glow = 1 },
				trail = { wisp = 2, flame = 1 },
				burst = { flame = 6, wisp = 12, star = 3, core = 1 },
				charge = { flame = 2, wisp = 2 },
				super = { flame = 12, star = 6, wisp = 18, core = 1 },
			},
			iron = { -- a shower of sparks off steel (the hot orange is in CombatFx's clang mark)
				impact = { spark = 10, star = 2, glow = 1 },
				trail = { dust = 1, spark = 1 },
				burst = { spark = 16, dust = 4, smoke = 2 },
				charge = { smoke = 1, spark = 1 },
				super = { smoke = 10, spark = 20, dust = 8 },
			},
			giant = {
				impact = { rock = 4, dust = 2 },
				trail = { dust = 1 },
				burst = { rock = 12, dust = 10, core = 1 },
				charge = { dust = 2, rock = 1 },
				super = { rock = 18, dust = 14, core = 1 },
			},
			feral = { -- Beast (2026-11-21): claw streaks, kicked-up dust and torn leaves
				impact = { slash = 3, dust = 2, star = 1 },
				trail = { dust = 1, slash = 1 },
				burst = { slash = 10, dust = 8, leaf = 4, core = 1 },
				charge = { dust = 1, slash = 1 },
				super = { slash = 14, dust = 12, leaf = 6, core = 1 },
			},
			verdant = { -- Nature (2026-11-21): leaves, blossom petals and pollen (Earth's element is stone and dust)
				impact = { leaf = 4, rock = 2, pollen = 1 },
				trail = { leaf = 1, pollen = 1 },
				burst = { leaf = 12, petal = 2, rock = 6, pollen = 2, dust = 4 },
				charge = { pollen = 2, leaf = 1 },
				super = { leaf = 20, petal = 4, pollen = 4, rock = 14, dust = 8 },
			},
			chrono = { -- Time (2026-11-21): sand, brass chimes and a dial's glyph (Light is sparks, Mind sigils alone)
				impact = { sand = 4, chime = 1, glyph = 1 },
				trail = { sand = 1, chime = 1 },
				burst = { sand = 12, chime = 4, glyph = 1, wisp = 4 },
				charge = { sand = 2, chime = 1 },
				super = { sand = 20, chime = 8, glyph = 2, wisp = 8, dust = 6 },
			},
			umbral = { -- Dark (2026-11-21): gloom, ink spatter and void motes (Shadow's element is ink smoke and wisps)
				impact = { gloom = 2, spatter = 4, voidmote = 2 },
				trail = { gloom = 1, voidmote = 1 },
				burst = { gloom = 8, spatter = 8, voidmote = 6, implode = 1 },
				charge = { voidmote = 2, gloom = 1 },
				super = { gloom = 16, spatter = 12, voidmote = 12, implode = 1, dust = 6 },
			},
			mimicry = { -- Mimic (2026-11-21): quicksilver beads, mirror glints and copy-scan squares (Morph's is puffs and fur)
				impact = { quickdrop = 4, mirrorglint = 2, glow = 1 },
				trail = { quickdrop = 1, scanpixel = 1 },
				burst = { quickdrop = 10, mirrorglint = 4, scanpixel = 4 },
				charge = { quickdrop = 2, scanpixel = 1 },
				super = { quickdrop = 16, mirrorglint = 8, scanpixel = 8, rock = 6, dust = 6 },
			},
			comic = { -- Reality (2026-11-21): print dots, paper scraps, glitch chips and the comic hit star
				impact = { halftone = 2, paperbit = 2, glitchbit = 3 },
				trail = { halftone = 1 },
				burst = { halftone = 5, paperbit = 6, glitchbit = 8 },
				charge = { halftone = 2, paperbit = 1 },
				super = { halftone = 8, paperbit = 12, glitchbit = 16, dust = 6 },
			},
			sonic = { -- Sound (2026-11-21): ripples and equalizer flecks (Volt is sparks and crackle, Tide bubbles and spray)
				impact = { ripple = 2, eqspark = 4, glow = 1 },
				trail = { ripple = 1 },
				burst = { ripple = 4, eqspark = 10, dust = 3 },
				charge = { eqspark = 2, ripple = 1 },
				super = { ripple = 6, eqspark = 18, dust = 8, rock = 6 },
			},
			aero = { -- Gale (2026-11-23): streaks of air and whirled grit (Frost is flakes, Tide drops, Space stardust)
				impact = { windstreak = 4, swirlmote = 2, dust = 1 },
				trail = { windstreak = 2 },
				burst = { windstreak = 10, swirlmote = 6, dust = 2 },
				charge = { windstreak = 3, swirlmote = 1 },
				super = { windstreak = 18, swirlmote = 12, dust = 8, rock = 4 },
			},
			kinetic = { -- Energy (2026-11-21): plasma globs and hexagon cells (Volt is sparks and crackle, Light glints)
				impact = { plasma = 4, hexmote = 2, glow = 1 },
				trail = { plasma = 2 },
				burst = { plasma = 10, hexmote = 6, glow = 1 },
				charge = { plasma = 3, hexmote = 1 },
				super = { plasma = 20, hexmote = 12, glow = 2, dust = 6, rock = 6 },
			},
			magnetic = { -- Magnetism (2026-11-21): iron filings and pole glints (Volt is sparks and crackle, Space stardust)
				impact = { filing = 5, polar = 2, chip = 1 },
				trail = { filing = 2 },
				burst = { filing = 10, polar = 6, chip = 3 },
				charge = { filing = 3, polar = 1 },
				super = { filing = 18, polar = 10, chip = 8, rock = 6, dust = 6 },
			},
			wildform = { -- Morph (2026-11-21): morph puffs, shed fur and feathers (Beast's element is claw streaks and dust)
				impact = { puff = 1, fur = 3, slash = 1 },
				trail = { puff = 1, fur = 1 },
				burst = { puff = 5, fur = 8, feather = 2, slash = 3 },
				charge = { puff = 1, fur = 2 },
				super = { puff = 8, fur = 12, feather = 4, rock = 10, dust = 10 },
			},
			cosmos = { -- Space (the rework, 2026-11-21): stardust, a hole in space (implode) and a vortex; no wisps (Gravity's)
				impact = { stardust = 5, implode = 1, glow = 1 },
				trail = { stardust = 2 },
				burst = { stardust = 14, implode = 1, vortex = 1, glow = 1 },
				charge = { stardust = 3, implode = 1 },
				super = { stardust = 22, implode = 1, vortex = 1, rock = 6, dust = 6 },
			},
			-- the Rogue rework (2026-11-21): the Marksman's photon streaks and twinkles; the Engineer's hard-light panels
			-- and hexes; the Trickster's glitter, wisps and a little smoke (a stage puff, not Shadow's ink)
			photon = {
				impact = { photon = 5, star = 2, glow = 1 },
				trail = { photon = 1 },
				burst = { photon = 12, star = 4, glow = 1 },
				charge = { photon = 2, star = 1 },
				super = { photon = 20, star = 6, rock = 6, dust = 6 },
			},
			hardlight = {
				impact = { hardlight = 4, spark = 3, glow = 1 },
				trail = { hardlight = 1 },
				burst = { hardlight = 12, spark = 8, core = 1 },
				charge = { hardlight = 2 },
				super = { hardlight = 20, spark = 12, core = 1, dust = 4 },
			},
			illusion = {
				impact = { glitter = 2, wisp = 2, shard = 3 },
				trail = { glitter = 2 },
				burst = { glitter = 5, smoke = 6, wisp = 4, shard = 8 },
				charge = { glitter = 2, wisp = 1 },
				super = { glitter = 8, wisp = 8, smoke = 8, shard = 12, dust = 5 },
			},
			soul = { -- Soul (the rework, 2026-11-21): ghost flames off torn-out cores and a sigil (Spirit's were wisps)
				impact = { soulfire = 3, spark = 3, glow = 1 },
				trail = { soulfire = 1, wisp = 1 },
				burst = { soulfire = 10, spark = 6, glyph = 1, glow = 1 },
				charge = { soulfire = 2, spark = 1 },
				super = { soulfire = 16, spark = 10, glyph = 1, glow = 1, dust = 6 },
			},
			gravity = {
				impact = { implode = 1, wisp = 4, glow = 1 },
				trail = { wisp = 1 },
				burst = { implode = 1, vortex = 1, wisp = 14 },
				charge = { wisp = 2, implode = 1 },
				super = { vortex = 1, implode = 1, wisp = 24, dust = 6 },
			},
			psychic = {
				impact = { vortex = 1, wisp = 3, glyph = 1 },
				trail = { wisp = 1 },
				burst = { vortex = 1, wisp = 12, glyph = 1 },
				charge = { wisp = 2, glyph = 1 },
				super = { glyph = 1, vortex = 1, wisp = 20, rock = 6 },
			},
			spirit = {
				impact = { wisp = 5, flame = 1, glow = 1 },
				trail = { wisp = 2 },
				burst = { wisp = 16, flame = 4, glow = 1 },
				charge = { wisp = 3 },
				super = { wisp = 24, flame = 8, glyph = 1, glow = 1 },
			},
			light = {
				impact = { glow = 1, spark = 6, star = 2 },
				trail = { spark = 2, star = 1 },
				burst = { core = 1, spark = 18, wisp = 8, star = 3 },
				charge = { star = 1, spark = 2 },
				super = { core = 1, star = 8, spark = 24, wisp = 10 },
			},
			steel = {
				impact = { spark = 8, glow = 1 },
				trail = { spark = 1 },
				burst = { spark = 16, dust = 3 },
				charge = { spark = 2 },
				super = { spark = 20, dust = 4 },
			},
			energy = {
				impact = { glow = 1, wisp = 5 },
				trail = { wisp = 2 },
				burst = { wisp = 14, vortex = 1, core = 1 },
				charge = { wisp = 2 },
				super = { wisp = 20, vortex = 1, core = 1 },
			},
		},
		setElement = {
			Volt = "electric",
			Frost = "ice",
			Fire = "fire",
			Earth = "earth",
			Tide = "water",
			Blade = "blade",
			Gunslinger = "photon", -- Marksman since the Rogue rework (2026-11-21; was "ballistic")
			Gadgeteer = "hardlight", -- Engineer (was "tech")
			Shadow = "illusion", -- Trickster (was "shadow")
			Titan = "force",
			Martial = "ki",
			Juggernaut = "iron",
			Colossus = "giant",
			Beast = "feral",
			Pulse = "cosmos", -- Space since the rework (2026-11-21; Gravity was "gravity")
			Mind = "psychic",
			Spirit = "soul", -- Soul since the rework (2026-11-21; was "spirit")
			Light = "light",
			Nature = "verdant",
			Time = "chrono",
			Dark = "umbral",
			Sound = "sonic",
			Morph = "wildform",
			Reality = "comic",
			Magnet = "magnetic",
			Energy = "kinetic",
			Gale = "aero",
			Mimic = "mimicry",
			Weapon = "steel",
		},
		-- weapon moves by their look (Config.Fx.weaponLooks; the set "Weapon:<look>")
		weaponElement = {
			fists = "force",
			edge = "blade",
			heavy = "giant",
			blunt = "iron",
			pole = "ki",
			shield = "iron",
			shot = "ballistic",
			arrow = "steel",
			thrown = "blade",
			tether = "steel",
			wind = "spirit",
			tide = "water",
			arcane = "psychic",
			cards = "light",
			colossal = "giant",
			kata = "ki",
			gauntlet = "kinetic",
			striker = "fire",
			katana = "blade",
			hatchet = "earth",
			baton = "electric",
			dagger = "shadow",
			greataxe = "ice",
			warhammer = "electric",
			scythe = "soul",
			staff = "kinetic",
			twin = "blade",
			claws = "feral",
			sai = "steel",
			tonfa = "iron",
			chucks = "ki",
			tower = "hardlight",
			knight = "light",
			twinGun = "fire",
			rifle = "photon",
			crossbow = "iron",
			cannon = "energy",
			yoyo = "comic",
			dart = "fire",
			rang = "kinetic",
		},
		-- particles a second this device may emit (a burst over the budget is trimmed, never queued), and the
		-- share of each count a preset draws
		budget = { low = 220, medium = 520, high = 1100 },
		-- a downed robot's wreck (WP6; gap-wrecks, 2026-11-19, ThrowFx through FxLib, counts before the preset's
		-- share, inside the budget above): `spark` every Config.Throw.wreck.sparkEvery s near the camera (its
		-- dead eyes light for `flicker` s), `pop` when it falls apart (bolts half in the suit colour, half metal)
		wreck = {
			spark = { spark = 5, crackle = 1 },
			pop = { bolt = 12, spark = 16, smoke = 4, core = 1, crackle = 1 },
			flicker = 0.12,
		},
		-- throws and rams (gap-fx3, 2026-11-19; ThrowFx and ImpactFx through FxLib, counts before the preset's share,
		-- inside the budget above; once plain parts): `grab` a puff at the lifter's feet, `land_<weight>` where a
		-- thrown thing crashes down (a dust ring, puffs and chips in the dust colour), `back` the shine when a prop
		-- comes home, `smash` a wall broken by a ram or a thrown hero (chips in the wall's colour, a puff of dust)
		throw = {
			grab = { dust = 3 },
			land_light = { shock = 1, dust = 4, chip = 5 },
			land_medium = { shock = 1, dust = 6, chip = 9 },
			land_heavy = { shock = 1, dust = 10, chip = 16 },
			back = { spark = 6 },
			smash = { chip = 14, dust = 4 },
		},
		scale = { low = 0.4, medium = 0.7, high = 1 },
		-- a super's whole moment (its burst, its own particles and crits on superTargets robots) must fit in this
		-- share of a second's budget on every preset, so the fight around it still has room (tests check)
		superShare = 0.6,
		superTargets = 6,
		-- the path pieces (part-built heads, marks, motes; CombatFx's path section) a second, per preset
		partBudget = { low = 70, medium = 150, high = 260 },
		comicSize = 1.25, -- Comic: chunkier particles and pieces; Anime: thinner, whiter, faster
		animeSpeed = 1.3,
		shockRadii = { 6, 12, 20, 32, 50 }, -- shockwave rings come in these sizes (the nearest one is used)
		trailStep = 8, -- studs between trail emissions along a bolt or beam
		trailMax = 8,
	},
	-- Every path's own look (overhaul plan step 6), drawn by CombatFx's path section over the shapes and
	-- FxLib's particles; the rules are in Shared.FxPlan and tests check every row. Volt is the slice nate
	-- OKed and keeps its look (only its charge motes are new). PLACEHOLDER ART: part-built until the VFX pass.
	--   piece   the path's own part-built piece: it kicks out of swings, sweeps across cones, rings out of novas
	--           and trails dashes (Volt's is none: its shapes stay as they were)
	--   accent  a second colour (hot cores, foam, rims, ink)
	--   head    what flies on bolts, chain hops and lines
	--   mark    the hit's own mark on top of the element's particles
	--   cast    a flourish on the caster for skills and supers
	--   dash    a dash's trail (and others' view of a leap)
	--   field   what drifts in a lasting area: a piece and how it moves (fall, rise, swirl, orbit, pop)
	--   charge  the motes that gather while a skill charges, a windup builds or a super is aimed
	--   super   the super's big moment (look) and the screen tint for its caster
	-- The names each list may use are FxPlan.HEADS, MARKS, CASTS, DASHES, MOTIONS, PIECES and SUPERS.
	paths = {
		Volt = {
			piece = "none",
			accent = { 235, 250, 255 },
			head = "none",
			mark = "none",
			cast = "none",
			dash = "none",
			field = { piece = "none", motion = "rise" },
			charge = { piece = "ball", n = 4, radius = 2.4, spin = 9 },
			super = { look = "none", tint = { 120, 210, 255 } },
		},
		Frost = {
			piece = "shard",
			accent = { 255, 255, 255 },
			head = "spike",
			mark = "crystals",
			cast = "frostring",
			dash = "none",
			field = { piece = "flake", motion = "fall" },
			charge = { piece = "shard", n = 5, radius = 2.6, spin = 3 },
			super = { look = "icecrown", tint = { 190, 235, 255 } },
		},
		Fire = {
			piece = "flame",
			accent = { 255, 230, 120 },
			head = "fireball",
			mark = "puff",
			cast = "flare",
			dash = "trail",
			field = { piece = "ember", motion = "rise" },
			charge = { piece = "ember", n = 6, radius = 2.2, spin = 5 },
			super = { look = "sunfall", tint = { 255, 140, 50 } },
		},
		Earth = {
			piece = "rock",
			accent = { 120, 190, 90 },
			head = "rock",
			mark = "rubble",
			cast = "stomp",
			dash = "trail",
			field = { piece = "rock", motion = "swirl" },
			charge = { piece = "rock", n = 5, radius = 2.8, spin = 2 },
			super = { look = "overgrowth", tint = { 130, 200, 90 } },
		},
		Tide = {
			piece = "drop",
			accent = { 225, 250, 255 },
			head = "glob",
			mark = "crown",
			cast = "swirl",
			dash = "none",
			field = { piece = "drop", motion = "fall" },
			charge = { piece = "drop", n = 6, radius = 2.4, spin = 6 },
			super = { look = "tsunami", tint = { 40, 150, 255 } },
		},
		Blade = {
			piece = "shard",
			accent = { 255, 255, 255 },
			head = "none",
			mark = "cross",
			cast = "glint",
			dash = "afterimage",
			field = { piece = "shard", motion = "orbit" },
			charge = { piece = "shard", n = 3, radius = 2, spin = 8 },
			super = { look = "splitter", tint = { 255, 70, 90 } },
		},
		-- the Rogue rework (2026-11-21; nate: "For rogue maybe we go trickster, marksman, engineer." and "I think rogue
		-- class needs to have conjured up weapons."): every Rogue weapon is conjured out of energy (Fx.ConjureFx: a
		-- summon flash, hard-light panels, a fade when dismissed). PLACEHOLDER ART: part-built until the VFX pass.
		-- Marksman (id Gunslinger): its shots are rounds of light ringed by hard-light bands (HEAD.lightround), its
		-- hits close a crosshair ring on a bright hole (MARK.scope), its casts snap a rifle of light together at the
		-- hands (CAST.lightrifle), its roll smokes, and Railbreaker builds a giant railgun that tears a trench down the
		-- street (SUPER.railbreaker).
		Gunslinger = {
			piece = "ember",
			accent = { 255, 250, 220 },
			head = "lightround",
			mark = "scope",
			cast = "lightrifle",
			dash = "smoke",
			field = { piece = "ring", motion = "pop" },
			charge = { piece = "ball", n = 6, radius = 1.6, spin = 10 },
			super = { look = "railbreaker", tint = { 255, 210, 90 } },
		},
		-- Engineer (id Gadgeteer): rivets of light (HEAD.rivet), hex panels cracking off its hits (MARK.panel), a
		-- wireframe blueprint that builds at the hand (CAST.blueprint), hard-light panels round its areas, and the
		-- Lightforge Mech, panels flying in to lock into a walking mech of light (SUPER.lightforge).
		Gadgeteer = {
			piece = "panel",
			accent = { 220, 255, 240 },
			head = "rivet",
			mark = "panel",
			cast = "blueprint",
			dash = "none",
			field = { piece = "panel", motion = "orbit" },
			charge = { piece = "panel", n = 4, radius = 2.6, spin = 4 },
			super = { look = "lightforge", tint = { 90, 230, 200 } },
		},
		-- Trickster (id Shadow): conjured knives (HEAD.knife), mirror shards and glitter on its hits
		-- (MARK.mirrorshard), a flourish of cards and knives out of nowhere (CAST.flourish), a swap in a puff of cards
		-- (DASH.swap), cards whirling round its areas, and the Hall of Mirrors (SUPER.mirrorhall).
		Shadow = {
			piece = "card",
			accent = { 255, 230, 120 },
			head = "knife",
			mark = "mirrorshard",
			cast = "flourish",
			dash = "swap",
			field = { piece = "card", motion = "swirl" },
			charge = { piece = "card", n = 4, radius = 2.4, spin = 7 },
			super = { look = "mirrorhall", tint = { 150, 90, 230 } },
		},
		Titan = {
			piece = "rock",
			accent = { 255, 240, 200 },
			head = "none",
			mark = "pow",
			cast = "crack",
			dash = "plow",
			field = { piece = "none", motion = "rise" },
			charge = { piece = "ember", n = 5, radius = 1.6, spin = 4 },
			super = { look = "meteor", tint = { 255, 150, 60 } },
		},
		Martial = {
			piece = "flame",
			accent = { 255, 255, 240 },
			head = "kiorb",
			mark = "kiring",
			cast = "aura",
			dash = "afterimage",
			field = { piece = "none", motion = "rise" },
			charge = { piece = "flame", n = 6, radius = 1.8, spin = 6 },
			super = { look = "heavenfall", tint = { 255, 225, 120 } },
		},
		Juggernaut = {
			piece = "plate",
			accent = { 255, 120, 60 },
			head = "none",
			mark = "clang",
			cast = "steam",
			dash = "plow",
			field = { piece = "ember", motion = "rise" },
			charge = { piece = "plate", n = 4, radius = 2.2, spin = 2 },
			super = { look = "siege", tint = { 150, 160, 175 } },
		},
		Colossus = {
			piece = "rock",
			accent = { 255, 200, 150 },
			head = "boulder",
			mark = "quake",
			cast = "footprint",
			dash = "plow",
			field = { piece = "rock", motion = "pop" },
			charge = { piece = "rock", n = 6, radius = 3.2, spin = 1.5 },
			super = { look = "titanrise", tint = { 230, 90, 60 } },
		},
		-- Beast (Powerhouse, 2026-11-21): fangs and claws. Its hits land as three raking claw marks (MARK.claw), its
		-- casts snarl (a burst of breath and fangs, CAST.snarl), its leaps leave afterimages and the Apex Rampage
		-- tears the ground in a ring of claw gouges (SUPER.rampage). PLACEHOLDER ART: part-built until the VFX pass.
		Beast = {
			piece = "spike",
			accent = { 255, 240, 190 },
			head = "none",
			mark = "claw",
			cast = "snarl",
			dash = "afterimage",
			field = { piece = "spike", motion = "pop" },
			charge = { piece = "spike", n = 5, radius = 2, spin = 5 },
			super = { look = "rampage", tint = { 160, 205, 55 } },
		},
		-- Nature (Elemental, 2026-11-21): living plants. Its darts are spinning thorns with a leaf fletch (HEAD.thorn), its
		-- hits jab thorns up out of the target and scatter petals (MARK.thornburst), its casts open a flower at the feet
		-- (CAST.bloom), its areas rain petals, and Elderwood Rising erupts a colossal tree out of the street with roots
		-- ripping the ground round it (SUPER.elderwood). Earth stays stone and mud. PLACEHOLDER ART: part-built until
		-- the VFX pass.
		Nature = {
			piece = "thorn",
			accent = { 255, 150, 200 },
			head = "thorn",
			mark = "thornburst",
			cast = "bloom",
			dash = "trail",
			field = { piece = "petal", motion = "fall" },
			charge = { piece = "petal", n = 6, radius = 2.4, spin = 4 },
			super = { look = "elderwood", tint = { 90, 200, 100 } },
		},
		-- Time (Mystic, 2026-11-21): the clock. Its darts are brass clock hands (HEAD.clockhand), its hits stamp a clock
		-- face whose hands spin backwards (MARK.clockface), its casts open a dial behind the hero with its ticks and
		-- hands (CAST.dial), its areas hang slow gears in the air, its charge turns gears round the hand, its dashes
		-- leave ghost afterimages, and Zero Hour stops time in grey under a great clock in the sky (SUPER.zerohour).
		-- Light stays radiance, Mind sigils and eyes. PLACEHOLDER ART: part-built until the VFX pass.
		Time = {
			piece = "cog",
			accent = { 120, 230, 255 },
			head = "clockhand",
			mark = "clockface",
			cast = "dial",
			dash = "afterimage",
			field = { piece = "cog", motion = "orbit" },
			charge = { piece = "cog", n = 4, radius = 2.4, spin = 3 },
			super = { look = "zerohour", tint = { 225, 190, 110 } },
		},
		-- Dark (Mystic, 2026-11-21): the dark itself, in ink. Its bolts are blots of ink that skim the ground (HEAD.
		-- inkskim), its hits burst a shadow spike up out of the ground with void cracks round it (MARK.inkspike), its
		-- casts swell a cloud of dark behind the hero with two glowing eyes in it (CAST.umbra), its areas drip ink
		-- blots, its charge gathers ink round the hand, and Nightfall blacks out the block before a giant shadow
		-- hand crushes it (SUPER.nightfall). Shadow stays kunai and smoke, Soul ghost-fire, Space the stars.
		-- PLACEHOLDER ART: part-built until the VFX pass.
		Dark = {
			piece = "inkblot",
			accent = { 190, 110, 255 },
			head = "inkskim",
			mark = "inkspike",
			cast = "umbra",
			dash = "smoke",
			field = { piece = "inkblot", motion = "swirl" },
			charge = { piece = "inkblot", n = 5, radius = 2.4, spin = 2 },
			super = { look = "nightfall", tint = { 80, 30, 130 } },
		},
		-- Sound (Elemental, 2026-11-21): the speaker. Its claps fly as rings of air (HEAD.soundring), its hits burst
		-- rings of sound with equalizer bars jumping round them (MARK.soundwave), its casts pump equalizer bars up
		-- behind the hero (CAST.eqbars), its dash breaks the sound barrier with a vapour cone and a boom ring
		-- (DASH.sonicboom), its areas pop cartoon musical notes, and Bassquake slams a giant speaker stack into the
		-- street (SUPER.bassquake). Volt stays lightning, Tide water. PLACEHOLDER ART: part-built until the VFX pass.
		Sound = {
			piece = "note",
			accent = { 170, 255, 80 },
			head = "soundring",
			mark = "soundwave",
			cast = "eqbars",
			dash = "sonicboom",
			field = { piece = "note", motion = "pop" },
			charge = { piece = "note", n = 4, radius = 2.4, spin = 3 },
			super = { look = "bassquake", tint = { 225, 70, 255 } },
		},
		-- Morph (Shapeshifter, 2026-11-21): the hero's body itself, changing. Its grab is a living tendril with
		-- suckers that whips out at the target (HEAD.lasher), its hits snap a pair of cartoon jaws shut on the robot
		-- (MARK.chomp), its casts go off in a cartoon morph burst, puffs and a spiral pop round the body (CAST.shift),
		-- its charge (Ramhorn Charge) stamps hoof dust (DASH.stampede), its areas sprout curled tendril tips, and the
		-- Chimera Stampede bursts into a giant creature of every form that tramples the block (SUPER.chimera). Beast
		-- stays claws and snarls on the hero itself. PLACEHOLDER ART: part-built until the VFX pass.
		Morph = {
			piece = "curl",
			accent = { 255, 120, 200 },
			head = "lasher",
			mark = "chomp",
			cast = "shift",
			dash = "stampede",
			field = { piece = "curl", motion = "rise" },
			charge = { piece = "curl", n = 4, radius = 2.2, spin = 3 },
			super = { look = "chimera", tint = { 20, 190, 160 } },
		},
		-- Reality (Mystic, 2026-11-21): the comic page itself. Its shots are little comic panels spinning end over end
		-- (HEAD.panelshot), its hits pop a yellow starburst and a spray of halftone print dots (MARK.halftone), its casts
		-- snap a comic panel's ink frame round the hero (CAST.pagepanel), its dash is a pencil sketch of the hero
		-- rubbed out (DASH.sketch), its areas hang little panels, and Page Tear rips the page over the block and folds
		-- the buildings down like paper (SUPER.pagetear). Printed ink and paper, never glowing like Space's stars,
		-- Soul's ghost fire or Dark's ink blots. PLACEHOLDER ART: part-built until the VFX pass.
		Reality = {
			piece = "comicpanel",
			accent = { 255, 225, 40 },
			head = "panelshot",
			mark = "halftone",
			cast = "pagepanel",
			dash = "sketch",
			field = { piece = "comicpanel", motion = "orbit" },
			charge = { piece = "comicpanel", n = 4, radius = 2.4, spin = 2.5 },
			super = { look = "pagetear", tint = { 240, 40, 140 } },
		},
		-- Magnetism (Elemental, id Magnet, 2026-11-21): the horseshoe magnet. Red pole and blue pole, field lines and iron
		-- filings: its shots are spun slugs of filings, half red and half blue (HEAD.lodestone), its hits burst into
		-- filings that snap into curved field lines between two pole dots (MARK.filings), its casts glow a horseshoe of
		-- red and blue between the hands (CAST.poles), its areas lift bent scrap plates that turn, its charge gathers
		-- scrap round the palms, and Iron Maelstrom spins a vortex of field lines that crushes cars and robots into a
		-- ball of scrap (SUPER.maelstrom). Volt stays lightning, Space stars and night. PLACEHOLDER ART: part-built
		-- until the VFX pass.
		-- Energy (Elemental, 2026-11-21): raw kinetic and cosmic energy, absorbed and let go. Magenta plasma with a
		-- white-hot core, hexagon cells of hard energy and flat kinetic shock rings: its shots are wobbling orbs of
		-- plasma with a white core (HEAD.plasmaorb), its hits ring out in a flat shock ring with a hex flash
		-- (MARK.kineticring), its casts gather a white-hot core between the hands with plasma spiralling in
		-- (CAST.plasmacore), its dash leaves shock rings along the way (DASH.pulsewake), its pieces are hexagon cells
		-- (PIECE.hexcell) and Go Nova goes supernova over the block (SUPER.supernova). Volt stays lightning, Light
		-- prisms and the Martial Artist's ki its warm gold aura. PLACEHOLDER ART: part-built until the VFX pass.
		-- Gale (Elemental, 2026-11-23): wind and air. Mint-white air with sky-white streaks: its shots are spinning darts
		-- of packed air (HEAD.airdart), its hits burst in a puff ring with swirl lines (MARK.gustburst), its casts
		-- draw the air spiralling into the palms (CAST.windgather), its dash leaves wind streaks (DASH.windwake), its
		-- pieces are curls of wind (PIECE.gustcurl) and Howling Funnel spins a travelling tornado (SUPER.galefunnel).
		-- Frost stays snow and ice, Tide water, Space stars. PLACEHOLDER ART: part-built until the VFX pass.
		Gale = {
			piece = "gustcurl",
			accent = { 235, 250, 255 },
			head = "airdart",
			mark = "gustburst",
			cast = "windgather",
			dash = "windwake",
			field = { piece = "gustcurl", motion = "swirl" },
			charge = { piece = "gustcurl", n = 6, radius = 2.4, spin = 7 },
			super = { look = "galefunnel", tint = { 170, 240, 200 } },
		},
		Energy = {
			piece = "hexcell",
			accent = { 255, 230, 250 },
			head = "plasmaorb",
			mark = "kineticring",
			cast = "plasmacore",
			dash = "pulsewake",
			field = { piece = "hexcell", motion = "pop" },
			charge = { piece = "hexcell", n = 6, radius = 2.2, spin = 5 },
			super = { look = "supernova", tint = { 250, 40, 225 } },
		},
		Magnet = {
			piece = "scrap",
			accent = { 60, 130, 255 },
			head = "lodestone",
			mark = "filings",
			cast = "poles",
			dash = "fieldline",
			field = { piece = "scrap", motion = "orbit" },
			charge = { piece = "scrap", n = 5, radius = 2.4, spin = 4 },
			super = { look = "maelstrom", tint = { 235, 45, 55 } },
		},
		-- Mimic (Shapeshifter, 2026-11-21): living quicksilver that copies. Its jab is a fist on a stretching liquid-metal
		-- arm (HEAD.stretchfist), its hits splash a crown of liquid metal (MARK.mercurysplash), its casts sweep a cyan
		-- copy-scan line up the hero (CAST.scanline), its dash melts it into a pouring puddle (DASH.pour), its areas
		-- hang beads of quicksilver, and Grand Mimicry raises a giant chrome copy of the strongest robot that turns its
		-- attacks on the block and melts in one huge splash (SUPER.grandmimic). Liquid chrome and mirror glass, never
		-- Morph's cartoon creatures, Size's growing or Reality's printed ink. PLACEHOLDER ART: part-built until the VFX
		-- pass.
		Mimic = {
			piece = "droplet",
			accent = { 60, 240, 255 },
			head = "stretchfist",
			mark = "mercurysplash",
			cast = "scanline",
			dash = "pour",
			field = { piece = "droplet", motion = "swirl" },
			charge = { piece = "droplet", n = 4, radius = 2.3, spin = 2.8 },
			super = { look = "grandmimic", tint = { 180, 192, 220 } },
		},
		-- Space (id Pulse, the rework 2026-11-21): the night sky cut into the street. Its shots are star shards (HEAD.
		-- starshard: a splinter of night sky with stars in it), its hits crack space like glass (MARK.rift: dark
		-- cracks with stars behind), its casts open a small portal ring at the hand (CAST.portal), its dash folds
		-- the hero away into a slit and back out (DASH.fold), its areas hang stars that orbit, its charge gathers
		-- stars round the hand, and Black Rift tears a jagged hole in space over the street (SUPER.blackrift).
		-- PLACEHOLDER ART: part-built until the VFX pass.
		Pulse = {
			piece = "star",
			accent = { 230, 240, 255 },
			head = "starshard",
			mark = "rift",
			cast = "portal",
			dash = "fold",
			field = { piece = "star", motion = "orbit" },
			charge = { piece = "star", n = 5, radius = 2.4, spin = 4 },
			super = { look = "blackrift", tint = { 70, 60, 200 } },
		},
		Mind = {
			piece = "tri",
			accent = { 255, 230, 250 },
			head = "psiring",
			mark = "sigil",
			cast = "eye",
			dash = "none",
			field = { piece = "tri", motion = "orbit" },
			charge = { piece = "tri", n = 3, radius = 2.2, spin = 4 },
			super = { look = "psistorm", tint = { 255, 110, 210 } },
		},
		-- Soul (id Spirit, the rework 2026-11-21): torn-out spark cores and the ghosts of machines. Its shots are glowing
		-- cores with ghost-flame tails (HEAD.spiritcore), its hits tear a ghostly core out of the robot that snaps
		-- back (MARK.soulrend), its casts draw a see-through copy of the hero stepping out of its back (CAST.spectre),
		-- its areas lift cores up out of the ground, its charge circles small cores round the hand, and Soul Colossus
		-- raises a giant spirit of torn-out cores that slams down (SUPER.colossus). PLACEHOLDER ART: part-built until
		-- the VFX pass.
		Spirit = {
			piece = "soulcore",
			accent = { 200, 255, 245 },
			head = "spiritcore",
			mark = "soulrend",
			cast = "spectre",
			dash = "trail",
			field = { piece = "soulcore", motion = "rise" },
			charge = { piece = "soulcore", n = 4, radius = 2.4, spin = 3 },
			super = { look = "colossus", tint = { 110, 255, 230 } },
		},
		Light = {
			piece = "spike",
			accent = { 255, 255, 255 },
			head = "lance",
			mark = "prism",
			cast = "halo",
			dash = "none",
			field = { piece = "spike", motion = "orbit" },
			charge = { piece = "spike", n = 8, radius = 3.2, spin = 1.5 },
			super = { look = "dawn", tint = { 255, 245, 200 } },
		},
	},

	-- Weapon move signatures (the arsenal 4, 2026-11-21, nate: "weapons across the same category have very similar
	-- looking attacks/effects. Need more distinct/variety"): a weapon row's `sig` names its own cinematic moment,
	-- drawn by Fx.WeaponSigFx on top of the shape and the weapon's look (a spinning water drill, a thrown trident flying
	-- out and back, a geyser, forked lightning, orbs, a rune ward, cards that fan, stick and pop, stand up in a wall or
	-- whirl in a storm, a giant crescent, a crater, a colossal ghost blade). Each row is what it costs at the high
	-- preset: part-built pieces (FxLib.pieces scales them per preset) and particles by kind (scaled like FxPlan.plan);
	-- `hit` is what lands on each robot it hits, `screen` a caster-only screen moment (skipped with Reduce flashing).
	-- tests/weapons4_test.luau checks every sig is drawn, unique inside its weapon and inside the phone budget.
	-- PLACEHOLDER ART: part-built shapes and the effects library's sheets until the VFX pass.
	weaponSigs = {
		-- Trident
		tines = { parts = 3, fx = { bubble = 2 } }, -- three water streaks off the tines
		drill = { parts = 8, fx = { bubble = 4, wisp = 2 } }, -- a spinning spiral of water rings along the drive
		recall = { parts = 4, fx = { bubble = 3 }, hit = { bubble = 2 } }, -- the trident flies out, spins, comes home
		geyser = { parts = 6, fx = { bubble = 6, cloud = 2 } }, -- a column of sea water bursts out of the street
		fork = { parts = 7, fx = { crackle = 2, spark = 6 }, hit = { spark = 3 } }, -- three forks of lightning sweep out
		-- Orb Scepter
		orbBolt = { parts = 2, fx = { wisp = 2 } }, -- a glowing orb with a halo
		seekers = { parts = 3, fx = { glyph = 1, wisp = 2 } }, -- three small orbs peel off and curve out
		orbit = { parts = 2, fx = { wisp = 1 }, hit = { spark = 3 } }, -- the wisp circles the hero and zaps
		ward = { parts = 7, fx = { rune = 1, glyph = 2 } }, -- a rune circle with six glyph pillars round its rim
		nova = { parts = 5, fx = { wisp = 6, implode = 1 }, screen = "flash" }, -- the orb rises, shrinks and bursts
		-- Trick Cards
		card = { parts = 1, fx = { star = 1 } }, -- one spinning card
		fan = { parts = 7, fx = { star = 2 } }, -- seven cards fan out flat
		sticky = { parts = 2, fx = { star = 1 }, hit = { star = 4, hex = 3 } }, -- a card sticks, blinks and pops
		wall = { parts = 8, fx = { dust = 3 } }, -- giant cards burst up out of the street in a row
		storm = { parts = 12, fx = { star = 3, cloud = 1 } }, -- a whirlwind of cards
		-- Skyrend
		rend = { parts = 1, fx = { slash = 2 } }, -- a heavy afterimage of the swing
		cleave = { parts = 5, fx = { dust = 4, slash = 3 } }, -- a giant crescent and the street cracked along it
		crash = { parts = 8, fx = { rock = 4, dust = 6, scorch = 1 } }, -- a crater, a shock ring and rocks thrown up
		crescent = { parts = 3, fx = { slash = 3, ember = 2 } }, -- a towering crescent of light flies out
		skyrend = { parts = 6, fx = { ember = 6, dust = 6, slash = 4 }, screen = "slash" }, -- a colossal ghost blade falls
		-- the 36 original weapons (the effects-distinctness pass, 2026-11-21): `draw` names the Fx.WeaponSigFx RECIPE a
		-- row draws, tuned by its knobs; `hitDraw` what lands on each robot (RHIT, default "burst"); `cine` (the V moves)
		-- cuts to impact frames with a camera shake on its first hit; `screen` a caster-only flash or slash line
		-- Bare Fists
		fistJab = { draw = "pop", parts = 2, fx = { hitspark = 3 } }, -- M1 pop: a punch pop at the fist, step by step
		haymaker = {
			draw = "bonk",
			parts = 5,
			fx = { shock = 1, hitspark = 4, dust = 2 },
			hit = { hitspark = 3, chip = 1 },
			big = true,
		}, -- Z bonk: a huge wind-up pop with comic rays
		grabSlam = { draw = "dent", parts = 4, fx = { dust = 4, rock = 2 }, hit = { dust = 2 } }, -- X dent: the robot slammed: a dent in the street and comic rays
		rushCombo = { draw = "streak", parts = 5, fx = { hitspark = 3, dust = 2 }, pops = true }, -- C streak: pops of fists all along the rush
		groundSlam = {
			draw = "quake",
			parts = 9,
			fx = { dust = 8, rock = 4, shock = 1 },
			hit = { hitspark = 3, chip = 1 },
			cine = true,
			rings = 2,
		}, -- V quake: two shock rings and the street cracked out from the fists
		-- Martial Arts
		strikeChain = { draw = "needle", parts = 3, fx = { photon = 3 }, count = 2 }, -- M1 needle: crisp ki strike lines off each palm and kick
		counterStance = { draw = "sigil", parts = 4, fx = { glyph = 1, wisp = 3 } }, -- Z sigil: two counter-turning ki circles at the feet
		sweepKick = { draw = "sweep", parts = 4, fx = { dust = 4 } }, -- X sweep: a low arc at the ankles kicking up dust
		flyingKick = { draw = "comet", parts = 5, fx = { ember = 3, shock = 1 } }, -- C comet: a glowing foot-comet with a tail
		hundredFists = { draw = "barrage", parts = 10, fx = { photon = 4, hitspark = 4 }, cine = true }, -- V barrage: a hundred ghost fists popping across the front
		-- Power Gauntlets
		heavyJab = { draw = "piston", parts = 3, fx = { shock = 1, eqspark = 3 } }, -- M1 piston: pressure rings stacked off each heavy jab
		shockPunch = {
			draw = "ray",
			parts = 5,
			fx = { crackle = 1, eqspark = 3, shock = 1 },
			spiral = true,
			w = 1.4,
		}, -- Z ray: a kinetic shock beam with rings
		uppercut = { draw = "pillar", parts = 4, fx = { eqspark = 4, crackle = 1 } }, -- X pillar: a rising pillar of force
		shockwave = { draw = "ripple", parts = 5, fx = { ripple = 2, eqspark = 3 } }, -- C ripple: rippling arcs rolling out across the cone
		gauntletPound = {
			draw = "crater",
			parts = 9,
			fx = { rock = 5, dust = 6, crackle = 2 },
			hit = { hitspark = 2 },
			cine = true,
		}, -- V crater: a crater with rock spikes jutting up round its rim
		-- Strikers
		kickCombo = {
			draw = "slash",
			parts = 3,
			fx = { flame = 2, ember = 2 },
			w = 1.5,
			low = true,
			rolls = { 10, -15, 40, -60 },
		}, -- M1 slash: thick flaming kick arcs at leg height
		launcher = { draw = "twister", parts = 5, fx = { flame = 3, ember = 3 } }, -- Z twister: a rising spiral of fire
		axeKick = { draw = "chop", parts = 4, fx = { ember = 2, dust = 3, scorch = 1 } }, -- X chop: a vertical heel arc and a scorched crack
		kneeRush = { draw = "ram", parts = 4, fx = { flame = 2, dust = 3 } }, -- C ram: a fiery bow wave ahead of the knee
		tornadoKick = {
			draw = "spinring",
			parts = 10,
			fx = { flame = 4, ember = 4, dust = 2 },
			hit = { hitspark = 3, chip = 1 },
			cine = true,
			rings = 2,
		}, -- V spinring: two rings of fire whirl round the hero
		-- Sword
		swordCombo = {
			draw = "slash",
			parts = 3,
			fx = { slash = 1, hitspark = 2 },
			rolls = { 20, -25, 60, 0 },
		}, -- M1 slash: clean steel crescents, each step its own angle
		dashCut = { draw = "streak", parts = 4, fx = { slash = 2, shard = 2 }, cut = true }, -- Z streak: a bright line through the path and a late cut
		risingSlash = { draw = "pillar", parts = 4, fx = { shard = 3, slash = 1 }, blade = true }, -- X pillar: a vertical crescent rising out of the street
		bladeWave = { draw = "wave", parts = 5, fx = { shard = 2, slash = 2 } }, -- C wave: a tall crescent of steel flies down the line
		whirlStrike = {
			draw = "spinring",
			parts = 8,
			fx = { slash = 3, hitspark = 4, dust = 2 },
			cine = true,
			screen = "flash",
		}, -- V spinring: a ring of blades spins out round the hero
		-- Katana
		iaiCombo = { draw = "thincut", parts = 2, fx = { petal = 2 } }, -- M1 thincut: hair-thin crimson lines that appear after the draw
		quickDraw = { draw = "flashstep", parts = 5, fx = { petal = 3, slash = 1 } }, -- Z flashstep: a vanish, one thin line, then the cuts bloom
		sheatheCounter = { draw = "glint", parts = 3, fx = { petal = 2, mirrorglint = 1 } }, -- X glint: a sheath glint and a tightening crimson ring
		crescentCut = { draw = "wave", parts = 5, fx = { petal = 3, slash = 1 }, flat = true, thin = true }, -- C wave: a flat thin crimson moon skims the street
		thousandCuts = {
			draw = "cutstorm",
			parts = 12,
			fx = { petal = 4, slash = 3 },
			cine = true,
			screen = "slash",
		}, -- V cutstorm: a storm of crimson lines and falling petals
		-- Hand Axe
		chopCombo = { draw = "chop", parts = 3, fx = { chip = 3 } }, -- M1 chop: downward amber chops that crack the ground
		axeThrow = { draw = "spinner", parts = 4, fx = { chip = 2 }, hit = { chip = 3 }, shape = "axe" }, -- Z spinner: the axe spins end over end
		axeRecall = { draw = "comeback", parts = 4, fx = { chip = 2, slash = 2 }, shape = "axe" }, -- X comeback: the axe tears home along the ground
		rendingChop = { draw = "xcut", parts = 3, fx = { chip = 2, hitspark = 3 } }, -- C xcut: two crossed hews
		splinterStorm = {
			draw = "pellets",
			parts = 10,
			fx = { chip = 5, dust = 3 },
			hit = { chip = 2 },
			cine = true,
			shape = "splinter",
		}, -- V pellets: a storm of spinning splinters
		-- Mace
		maceCombo = { draw = "bonk", parts = 3, fx = { hitspark = 3, chime = 1 } }, -- M1 bonk: a star-shaped clang at every hit
		staggerBlow = {
			draw = "dent",
			parts = 4,
			fx = { dust = 3, star = 2 },
			hit = { star = 3 },
			hitDraw = "dizzy",
		}, -- Z dent: a dent and dizzy stars
		guardBreaker = { draw = "shatter", parts = 6, fx = { hardlight = 3, shard = 2 } }, -- X shatter: a guard plate shatters into shards
		spinSmash = { draw = "orbiters", parts = 3, fx = { hitspark = 2, dust = 2 }, piece = "ball" }, -- C orbiters: mace heads orbit the hero
		quakeStrike = {
			draw = "quake",
			parts = 9,
			fx = { dust = 8, rock = 5, scorch = 1 },
			hit = { hitspark = 3, chip = 1 },
			cine = true,
			rings = 3,
		}, -- V quake: three gold shock rings and a cracked street
		-- Baton
		batonCombo = { draw = "zap", parts = 3, fx = { crackle = 1, spark = 3 } }, -- M1 zap: short stun arcs at each tap
		stunTap = {
			draw = "needle",
			parts = 2,
			fx = { crackle = 1, bolt = 2 },
			hit = { crackle = 1, star = 2 },
			count = 1,
			hitDraw = "dizzy",
		}, -- Z needle: one sharp tap and dizzy stars
		crowdSweep = { draw = "slash", parts = 4, fx = { spark = 4, crackle = 1 }, w = 0.7, rolls = { 0 } }, -- X slash: a wide crackling sweep
		shockThrow = {
			draw = "spinner",
			parts = 3,
			fx = { bolt = 3 },
			hit = { crackle = 1 },
			shape = "baton",
		}, -- C spinner: a spinning baton trailing sparks
		riotRing = { draw = "fence", parts = 10, fx = { crackle = 2, spark = 6, shock = 1 }, cine = true }, -- V fence: an electric fence of posts and arcs
		-- Dagger
		stabCombo = { draw = "needle", parts = 2, fx = { gloom = 2 }, count = 2 }, -- M1 needle: quick violet needle flashes
		vanishStep = { draw = "smokebomb", parts = 5, fx = { puff = 4, gloom = 2 } }, -- Z smokebomb: a puff of smoke at both ends, nothing between
		backstab = { draw = "pierce", parts = 3, fx = { gloom = 2, voidmote = 2 } }, -- X pierce: a violet spike bursts through from behind
		fanKnives = { draw = "fanout", parts = 6, fx = { gloom = 1, shard = 3 }, shape = "knife" }, -- C fanout: a flat fan of thin knives
		shadowFlurry = { draw = "ghosts", parts = 9, fx = { gloom = 4, slash = 2 }, cine = true }, -- V ghosts: shadow clones strike along the path
		-- Greatsword
		cleaveCombo = {
			draw = "slash",
			parts = 4,
			fx = { slash = 1, dust = 2 },
			w = 2.0,
			rolls = { 15, -20, 75, 0 },
		}, -- M1 slash: wide heavy crescents
		wideSweep = { draw = "sweep", parts = 6, fx = { dust = 5, slash = 2 }, wide = true }, -- Z sweep: a wall of dust swept round the front
		chargedOverhead = { draw = "chop", parts = 5, fx = { rock = 3, dust = 3, shock = 1 }, big = true }, -- X chop: a giant overhead arc and a crack down the line
		spinCleave = { draw = "spinring", parts = 6, fx = { slash = 2, dust = 3 } }, -- C spinring: a ring of steel spins with the channel
		earthSplitter = {
			draw = "fissure",
			parts = 10,
			fx = { rock = 5, dust = 6, scorch = 1 },
			cine = true,
			screen = "flash",
		}, -- V fissure: the street splits and slabs jut up along it
		-- Great Axe
		hewCombo = { draw = "xcut", parts = 3, fx = { flake = 2, shard = 2 } }, -- M1 xcut: crossed icy hews
		frostSpin = { draw = "twister", parts = 6, fx = { flake = 3, polar = 2 } }, -- Z twister: an icy whirlwind round the axe
		iceSplit = { draw = "pins", parts = 7, fx = { flake = 3, shard = 3 }, line = true }, -- X pins: ice spikes erupt along the split
		leapChop = { draw = "comet", parts = 5, fx = { flake = 2, dust = 3 }, hop = true }, -- C comet: a leaping arc that lands in frost
		executioner = {
			draw = "guillotine",
			parts = 6,
			fx = { flake = 5, shard = 4, dust = 4 },
			cine = true,
			screen = "flash",
		}, -- V guillotine: a giant ghost axe blade drops
		-- Warhammer
		hammerCombo = { draw = "bonk", parts = 4, fx = { crackle = 1, dust = 2 }, big = true }, -- M1 bonk: thunder clangs
		uplift = { draw = "pillar", parts = 4, fx = { rock = 3, dust = 3 } }, -- Z pillar: the ground heaves up as a pillar
		hammerHurl = {
			draw = "spinner",
			parts = 5,
			fx = { crackle = 1, bolt = 2 },
			hit = { crackle = 1, dust = 2 },
			shape = "hammer",
		}, -- X spinner: the hammer spins out in lightning
		shockSlam = { draw = "quake", parts = 7, fx = { dust = 6, crackle = 1, ripple = 2 }, rings = 2 }, -- C quake: blue shock rings over a cracked street
		meteorHammer = {
			draw = "meteor",
			parts = 9,
			fx = { rock = 5, dust = 6, bolt = 3 },
			cine = true,
			screen = "flash",
		}, -- V meteor: a giant hammer falls out of the sky on a lightning bolt
		-- Spear
		thrustCombo = { draw = "needle", parts = 2, fx = { shard = 2 }, count = 1, long = true }, -- M1 needle: long thin thrust lines
		vaultStrike = { draw = "vault", parts = 6, fx = { wisp = 2, dust = 2 } }, -- Z vault: an arc over the top and a landing ring
		pierce = { draw = "ray", parts = 4, fx = { shard = 3, slash = 1 }, w = 0.6 }, -- X ray: a lance of light
		spearSweep = { draw = "gale", parts = 4, fx = { wisp = 2, slash = 2 } }, -- C gale: flat mint wind arcs
		skewerCharge = { draw = "ram", parts = 6, fx = { shard = 3, wisp = 3 }, cine = true, long = true }, -- V ram: a spear-point bow wave drives through
		-- Scythe
		reapCombo = {
			draw = "slash",
			parts = 4,
			fx = { wisp = 2, voidmote = 1 },
			hook = true,
			rolls = { 10, -30, 50, -5 },
		}, -- M1 slash: hooked crescents that sweep inward
		reapingPull = { draw = "vacuum", parts = 5, fx = { implode = 1, wisp = 3 } }, -- Z vacuum: a ring of wisps drawn in to the blade
		grimSpin = { draw = "orbiters", parts = 4, fx = { wisp = 2, slash = 2 }, piece = "blade" }, -- X orbiters: ghost blades orbit the hero
		soulHook = { draw = "links", parts = 6, fx = { wisp = 2, glyph = 1 } }, -- C links: a spectral chain hooks out and back
		harvest = {
			draw = "reap",
			parts = 10,
			fx = { wisp = 6, soulfire = 3 },
			cine = true,
			screen = "flash",
		}, -- V reap: a full ring of moonlight and wisps rising
		-- Bo Staff
		staffCombo = { draw = "piston", parts = 3, fx = { photon = 2, ripple = 1 } }, -- M1 piston: golden rings off each strike
		poleVault = { draw = "streak", parts = 4, fx = { photon = 2, dust = 2 }, pops = false }, -- Z streak: a golden streak over the vault
		windmill = { draw = "windmill", parts = 6, fx = { photon = 2, ripple = 1, dust = 1 } }, -- X windmill: a spinning wheel of spokes in front
		sweepLeg = { draw = "ripple", parts = 4, fx = { dust = 3, ripple = 2 }, low = true }, -- C ripple: low ripples rolling across the ground
		dragonStaff = { draw = "serpent", parts = 9, fx = { photon = 4, ember = 3 }, cine = true }, -- V serpent: a golden dragon of rings winds down the line
		-- Twin Blades
		twinFlurry = {
			draw = "slash",
			parts = 4,
			fx = { slash = 2 },
			double = true,
			w = 0.9,
			rolls = { 25, -25, 60, -60 },
		}, -- M1 slash: mirrored paired crescents
		crossDash = { draw = "xcut", parts = 4, fx = { slash = 2, mirrorglint = 1 }, along = true }, -- Z xcut: a giant X left where the dash ends
		whirlwind = { draw = "spinring", parts = 6, fx = { slash = 2, hitspark = 2 }, rings = 2 }, -- X spinring: two counter-turning rings of magenta blades
		bladeToss = {
			draw = "spinner",
			parts = 4,
			fx = { slash = 1, shard = 2 },
			hit = { shard = 2 },
			shape = "twin",
		}, -- C spinner: two blades spin out
		phantomRush = {
			draw = "ghosts",
			parts = 9,
			fx = { slash = 3, mirrorglint = 2 },
			cine = true,
			screen = "slash",
		}, -- V ghosts: magenta phantoms cut along the path
		-- Claws
		rakeCombo = { draw = "rake", parts = 3, fx = { fur = 2, slash = 1 } }, -- M1 rake: three parallel claw marks
		pounce = { draw = "comet", parts = 4, fx = { fur = 3, dust = 2 }, hop = true }, -- Z comet: a leaping pounce arc
		frenzy = { draw = "aura", parts = 6, fx = { fur = 3, ember = 2 } }, -- X aura: amber spikes flicker up round the hero
		shred = { draw = "cutstorm", parts = 8, fx = { fur = 3, slash = 2 } }, -- C cutstorm: a shredder of amber marks
		primalRend = {
			draw = "fissure",
			parts = 9,
			fx = { fur = 4, rock = 3, dust = 3 },
			cine = true,
			claw = true,
		}, -- V fissure: three claw gouges torn down the street
		-- Sai
		saiCombo = { draw = "needle", parts = 3, fx = { shard = 2, mirrorglint = 1 }, count = 2 }, -- M1 needle: twin silver jabs
		saiCatch = { draw = "guard", parts = 4, fx = { mirrorglint = 1, hardlight = 2 } }, -- Z guard: a crossed-sai guard ward in front
		disarm = { draw = "shatter", parts = 5, fx = { shard = 3, chip = 2 } }, -- X shatter: the robot's guard shatters
		pinToss = { draw = "pins", parts = 3, fx = { shard = 2 }, hit = { shard = 2 }, hitDraw = "pin" }, -- C pins: a sai flies and pins
		pinningStorm = {
			draw = "rain",
			parts = 10,
			fx = { shard = 4, dust = 3 },
			hit = { dust = 1 },
			cine = true,
			piece = "spike",
			hitDraw = "pin",
		}, -- V rain: a hail of sai pins the cone
		-- Tonfa
		tonfaCombo = { draw = "pop", parts = 3, fx = { hitspark = 3, ripple = 1 } }, -- M1 pop: blue guard pops
		guardStance = { draw = "sigil", parts = 4, fx = { hex = 2, rune = 1 }, hex = true }, -- Z sigil: a hex circle at the feet
		spinStrikes = { draw = "orbiters", parts = 4, fx = { hitspark = 2, eqspark = 2 }, piece = "tonfa" }, -- X orbiters: tonfa spin round the hero
		jabRush = { draw = "streak", parts = 5, fx = { hitspark = 3, eqspark = 2 }, pops = true }, -- C streak: jab pops all down the rush
		twinHammer = {
			draw = "quake",
			parts = 8,
			fx = { dust = 6, rock = 4 },
			cine = true,
			rings = 2,
		}, -- V quake: a double slam: two shock rings
		-- Nunchucks
		chuckChain = { draw = "lash", parts = 4, fx = { photon = 2, hitspark = 1 }, short = true }, -- M1 lash: short snapping chain lines
		juggle = {
			draw = "pillar",
			parts = 4,
			fx = { photon = 2, star = 2 },
			hit = { star = 2 },
			hitDraw = "dizzy",
		}, -- Z pillar: a launch pillar and dizzy stars
		whirlChain = { draw = "windmill", parts = 6, fx = { photon = 2, ripple = 1 } }, -- X windmill: a whirling wheel of chain
		snapDash = { draw = "flashstep", parts = 4, fx = { photon = 2, mirrorglint = 1 } }, -- C flashstep: a vanish and a snap
		dragonFlurry = { draw = "barrage", parts = 10, fx = { photon = 4, ember = 3 }, cine = true }, -- V barrage: a lime flurry of snaps
		-- Round Shield
		shieldBash = { draw = "bonk", parts = 3, fx = { hitspark = 2, ripple = 1 } }, -- M1 bonk: a round clang at the rim
		braceUp = { draw = "guard", parts = 4, fx = { hex = 2, hardlight = 1 }, dome = true }, -- Z guard: a dome of blue light
		bullRush = { draw = "ram", parts = 4, fx = { dust = 3, hitspark = 2 } }, -- X ram: a shield bow wave
		ricochetDisc = {
			draw = "spinner",
			parts = 3,
			fx = { spark = 2 },
			hit = { hitspark = 2 },
			shape = "disc",
			hitDraw = "glint",
		}, -- C spinner: the shield spins and pings off
		bulwarkSlam = { draw = "bulwark", parts = 8, fx = { dust = 6, rock = 3, shock = 1 }, cine = true }, -- V bulwark: a giant ghost shield slams down
		-- Tower Shield
		shieldShove = { draw = "ripple", parts = 3, fx = { hardlight = 2, dust = 2 } }, -- M1 ripple: a hard-light push wave
		wallUp = { draw = "rampart", parts = 5, fx = { hardlight = 3 } }, -- Z rampart: hard-light panels rise in a wall
		coverAllies = { draw = "dome", parts = 4, fx = { hexmote = 3, hardlight = 1 } }, -- X dome: a big hex dome over the allies
		ram = { draw = "streak", parts = 5, fx = { dust = 4, rock = 2 }, plow = true }, -- C streak: a plough of dust down the ram
		fortressSlam = {
			draw = "fence",
			parts = 10,
			fx = { hardlight = 3, dust = 5, rock = 2 },
			cine = true,
			walls = true,
		}, -- V fence: a ring of walls bursts up
		-- Sword and Shield
		slashBash = {
			draw = "slash",
			parts = 3,
			fx = { star = 1, slash = 1, hitspark = 2 },
			rolls = { 20, -90, -25, 0 },
		}, -- M1 slash: a slash, a bash, a slash
		blockStance = { draw = "sigil", parts = 4, fx = { glyph = 1, star = 2 } }, -- Z sigil: a crest circle of light
		knightBash = { draw = "pop", parts = 3, fx = { star = 2, ripple = 1 } }, -- X pop: a burst off the shield face
		lunge = { draw = "comet", parts = 4, fx = { star = 2, photon = 2 } }, -- C comet: a lunge comet of light
		valorStrike = {
			draw = "wave",
			parts = 7,
			fx = { star = 3, glow = 1, slash = 2 },
			cine = true,
			screen = "flash",
			tall = true,
		}, -- V wave: a towering white-gold crescent
		-- Blaster Pistol
		quickShot = { draw = "muzzle", parts = 3, fx = { spark = 2 } }, -- M1 muzzle: a muzzle cross and a brass casing
		chargedShot = { draw = "charge", parts = 4, fx = { implode = 1, plasma = 2 } }, -- Z charge: a gathered charge then the shot
		spreadShot = { draw = "pellets", parts = 8, fx = { spark = 3, photon = 2 } }, -- X pellets: a spray of cyan tracers
		stunRound = {
			draw = "zap",
			parts = 4,
			fx = { crackle = 1, bolt = 2 },
			hit = { star = 2 },
			hitDraw = "dizzy",
		}, -- C zap: a stun round crackles
		overchargeBeam = {
			draw = "ray",
			parts = 8,
			fx = { plasma = 3, spark = 4, shock = 1 },
			cine = true,
			screen = "flash",
			spiral = true,
			w = 2.2,
		}, -- V ray: a thick cyan beam with spiral rings
		-- Twin Blasters
		twinShots = { draw = "muzzle", parts = 4, fx = { ember = 2, puff = 1 }, twin = true }, -- M1 muzzle: two muzzle flares, two tracers
		spinVolley = { draw = "spinring", parts = 8, fx = { ember = 4, spark = 2 }, shots = true }, -- Z spinring: tracers sprayed out in a spin
		runGun = { draw = "streak", parts = 4, fx = { ember = 2, smoke = 2 }, shots = true }, -- X streak: shots along the run
		crossfire = { draw = "xcut", parts = 4, fx = { ember = 2, hitspark = 2 }, shots = true }, -- C xcut: two crossing tracer sheets
		bulletStorm = {
			draw = "cyclone",
			parts = 10,
			fx = { ember = 4, spark = 3 },
			cine = true,
			piece = "tracer",
		}, -- V cyclone: a whirl of tracers round the spot
		-- Blaster Rifle
		rifleShot = { draw = "needle", parts = 2, fx = { photon = 2 }, count = 1, long = true, laser = true }, -- M1 needle: long red laser lines
		rifleCharge = { draw = "scope", parts = 5, fx = { photon = 2, glow = 1 } }, -- Z scope: a reticle locks, then the shot
		scatterRound = { draw = "fanout", parts = 6, fx = { photon = 3, spark = 2 }, shape = "pellet" }, -- X fanout: a flat fan of red pellets
		concussionRound = { draw = "blast", parts = 4, fx = { shock = 1, smoke = 3 } }, -- C blast: a concussion blast and smoke ring
		railshot = {
			draw = "ray",
			parts = 8,
			fx = { photon = 4, shock = 1, spark = 3 },
			cine = true,
			screen = "slash",
			rail = true,
			w = 0.9,
		}, -- V ray: an instant rail with stacked rings
		-- Bow
		arrowShot = { draw = "arrow", parts = 3, fx = { feather = 2 } }, -- M1 arrow: a glowing arrow with feathers
		powerShot = { draw = "comet", parts = 5, fx = { feather = 2, shock = 1 } }, -- Z comet: a comet arrow
		splitArrow = { draw = "split", parts = 6, fx = { feather = 2, glitter = 1 } }, -- X split: one arrow splits into three
		pinningArrow = {
			draw = "pins",
			parts = 3,
			fx = { feather = 1, dust = 2 },
			hit = { dust = 2 },
			hitDraw = "pin",
		}, -- C pins: an arrow that pins
		skyfallVolley = {
			draw = "rain",
			parts = 10,
			fx = { feather = 3, dust = 4, glitter = 2 },
			cine = true,
			piece = "arrow",
		}, -- V rain: arrows rain from the sky
		-- Crossbow
		boltShot = { draw = "quarrel", parts = 3, fx = { chip = 2 } }, -- M1 quarrel: a square iron bolt and a string snap
		heavyBolt = { draw = "pierce", parts = 4, fx = { chip = 2, shock = 1 }, long = true }, -- Z pierce: a heavy bolt punches through
		netBolt = { draw = "net", parts = 6, fx = { glitter = 1, dust = 2 }, hit = { dust = 1 } }, -- X net: a net unfolds and drops
		blastBolt = { draw = "crater", parts = 6, fx = { flame = 3, scorch = 1, rock = 2 }, small = true }, -- C crater: the bolt blows a crater
		siegeBolt = {
			draw = "fissure",
			parts = 9,
			fx = { rock = 4, dust = 5, flame = 2 },
			cine = true,
			blast = true,
		}, -- V fissure: a trench torn down the line and a blast
		-- Arm Cannon
		cannonShot = { draw = "piston", parts = 3, fx = { plasma = 2, ripple = 1 }, ball = true }, -- M1 piston: muzzle rings and a plasma ball
		blastWave = { draw = "ripple", parts = 5, fx = { shock = 1, plasma = 2 } }, -- Z ripple: plasma ripples down the cone
		chargeBlast = { draw = "charge", parts = 5, fx = { implode = 1, glow = 1, plasma = 3 }, big = true }, -- X charge: a big gathered charge
		groundBlast = { draw = "quake", parts = 7, fx = { plasma = 2, dust = 5, rock = 2 }, rings = 2 }, -- C quake: a plasma ground blast
		megaBeam = {
			draw = "ray",
			parts = 9,
			fx = { plasma = 4, scorch = 1, dust = 4 },
			cine = true,
			screen = "flash",
			huge = true,
			w = 3.2,
		}, -- V ray: a huge teal beam scorching the street
		-- Throwing Stars
		starToss = { draw = "spinner", parts = 2, fx = { stardust = 2 }, shape = "star" }, -- M1 spinner: a spinning star
		fanThrow = { draw = "fanout", parts = 6, fx = { stardust = 2, shard = 2 }, shape = "star" }, -- Z fanout: a fan of stars
		ricochet = {
			draw = "zap",
			parts = 4,
			fx = { stardust = 2, spark = 2 },
			hit = { spark = 2 },
			hitDraw = "glint",
			bounce = true,
		}, -- X zap: bouncing star lines with pings
		smokeStar = { draw = "smokebomb", parts = 6, fx = { smoke = 5, stardust = 1 }, field = true }, -- C smokebomb: a smoke cloud with a star
		steelMonsoon = {
			draw = "rain",
			parts = 10,
			fx = { stardust = 4, shard = 3, dust = 2 },
			cine = true,
			piece = "star",
		}, -- V rain: a monsoon of stars
		-- Chain Whip
		lashCombo = { draw = "lash", parts = 5, fx = { spark = 2 } }, -- M1 lash: a sinuous pink lash with a crack
		pullLash = { draw = "links", parts = 6, fx = { spark = 2, filing = 1 } }, -- Z links: chain links out and back
		whipCrack = { draw = "pop", parts = 4, fx = { shock = 1, hitspark = 3 }, crack = true }, -- X pop: a sonic boom ring at the tip
		swingAway = { draw = "vault", parts = 6, fx = { spark = 2, wisp = 2 } }, -- C vault: a swinging arc
		chainCyclone = {
			draw = "orbiters",
			parts = 4,
			fx = { spark = 3, filing = 2, dust = 2 },
			cine = true,
			piece = "link",
			wide = true,
		}, -- V orbiters: chains whirl in a wide cyclone
		-- War Fan
		fanStrikes = { draw = "gale", parts = 4, fx = { feather = 2 } }, -- M1 gale: flat wind fans
		windSlash = { draw = "wave", parts = 5, fx = { feather = 1, wisp = 2 }, flat = true }, -- Z wave: a flat wind crescent
		gust = { draw = "ripple", parts = 5, fx = { wisp = 3, dust = 2 } }, -- X ripple: gust ripples
		glideStep = { draw = "twister", parts = 4, fx = { feather = 2, wisp = 1 }, small = true }, -- C twister: a small updraft
		typhoon = {
			draw = "cyclone",
			parts = 10,
			fx = { feather = 3, wisp = 3, dust = 3 },
			cine = true,
			piece = "feather",
		}, -- V cyclone: a typhoon of fan blades
		-- Yo-yo
		trickStrikes = { draw = "spinner", parts = 3, fx = { glitter = 2 }, shape = "yoyo", back = true }, -- M1 spinner: the yo-yo out and back on its string
		walkDog = { draw = "streak", parts = 4, fx = { dust = 2, glitter = 1 }, roll = true }, -- Z streak: a yo-yo rolling down the street
		aroundWorld = { draw = "windmill", parts = 5, fx = { glitter = 2, halftone = 1 }, loop = true }, -- X windmill: a loop round the world
		tetherSnag = { draw = "links", parts = 5, fx = { glitter = 1, halftone = 2 }, string = true }, -- C links: a string snag
		catsCradle = { draw = "web", parts = 10, fx = { glitter = 3, halftone = 2 }, cine = true }, -- V web: a cat's cradle of strings
		-- Rope Dart
		dartSpin = { draw = "spinring", parts = 4, fx = { flame = 2, ember = 1 }, small = true }, -- M1 spinring: a ring of fire
		wrapPull = { draw = "vacuum", parts = 5, fx = { flame = 2, implode = 1 } }, -- Z vacuum: a wrap of fire drawn in
		longSpin = { draw = "twister", parts = 6, fx = { flame = 3, ember = 2 } }, -- X twister: a fire twister
		viperSnap = { draw = "needle", parts = 3, fx = { ember = 3, flame = 1 }, count = 1, long = true }, -- C needle: a viper snap
		serpentStrike = {
			draw = "serpent",
			parts = 9,
			fx = { flame = 4, ember = 3, scorch = 1 },
			cine = true,
		}, -- V serpent: a fire serpent
		-- Boomerang
		rangThrow = { draw = "spinner", parts = 3, fx = { wisp = 2 }, shape = "rang", back = true }, -- M1 spinner: a rang out and back
		curveThrow = { draw = "curve", parts = 5, fx = { wisp = 2, ripple = 1 }, shape = "rang" }, -- Z curve: a curving rang with beads
		returnStrike = { draw = "comeback", parts = 4, fx = { wisp = 2, slash = 1 }, shape = "rang" }, -- X comeback: the rang tears home
		twinRang = { draw = "fanout", parts = 4, fx = { shard = 2, ripple = 1 }, shape = "rang" }, -- C fanout: two rangs fan out
		cycloneRang = {
			draw = "cyclone",
			parts = 10,
			fx = { wisp = 3, shard = 3, ripple = 1 },
			cine = true,
			piece = "rang",
		}, -- V cyclone: a cyclone of rangs
	},

	-- Weapon moves' own looks (the weapons polish pass, 2026-11-19; the follow-up "weapon moves still use the
	-- steel power visuals"): each weapon draws its family's look or its own, with a colour, an element for the
	-- effects library and the same piece, head, mark and dash names the paths use (CombatFx). CombatClient hands
	-- the effects the set "Weapon:<look>" (Shared.FxPlan.weaponSet); FxPlan.pathOf finds the row here, so a
	-- weapon move never looks like a power path. The rows carry every field a path row has (nothing extra draws
	-- on a cast, a field or a super). PLACEHOLDER ART: part-built like the paths.
	weaponLooks = {
		looks = {
			fists = {
				color = { 255, 214, 150 },
				piece = "ball",
				head = "none",
				mark = "pow",
				dash = "afterimage",
				words = { "WHAP!", "THWACK!", "KA-POW!" },
			},
			edge = {
				color = { 205, 232, 255 },
				piece = "shard",
				head = "none",
				mark = "cross",
				dash = "afterimage",
				words = { "SHING!", "SLICE!", "KSHAAANG!" },
			},
			heavy = {
				color = { 255, 190, 120 },
				piece = "rock",
				head = "none",
				mark = "quake",
				dash = "plow",
				words = { "KRUNCH!", "WHOMP!", "KA-THOOM!" },
			},
			blunt = {
				color = { 255, 205, 110 },
				piece = "plate",
				head = "none",
				mark = "clang",
				dash = "plow",
				words = { "BONK!", "CLONK!", "KA-DONG!" },
			},
			pole = {
				color = { 190, 255, 205 },
				piece = "spike",
				head = "none",
				mark = "kiring",
				dash = "afterimage",
				words = { "THWIP!", "WHIRR!", "KA-THUNK!" },
			},
			shield = {
				color = { 150, 200, 255 },
				piece = "plate",
				head = "none",
				mark = "clang",
				dash = "plow",
				words = { "CLANG!", "BWONG!", "KA-BLANG!" },
			},
			shot = {
				color = { 120, 240, 255 },
				piece = "ember",
				head = "tracer",
				mark = "ricochet",
				dash = "smoke",
				words = { "PEW!", "ZAP!", "KA-BLAM!" },
			},
			arrow = {
				color = { 205, 255, 140 },
				piece = "spike",
				head = "spike",
				mark = "cross",
				dash = "afterimage",
				words = { "THWIP!", "THUNK!", "FWASHOOM!" },
			},
			thrown = {
				color = { 230, 220, 255 },
				piece = "kunai",
				head = "kunai",
				mark = "cross",
				dash = "afterimage",
				words = { "SHUNK!", "WHIZZ!", "SHA-SHUNK!" },
			},
			tether = {
				color = { 255, 150, 220 },
				piece = "ball",
				head = "none",
				mark = "kiring",
				dash = "afterimage",
				words = { "CRACK!", "SNAP!", "KA-WHIP!" },
			},
			wind = {
				color = { 170, 255, 235 },
				piece = "flake",
				head = "none",
				mark = "warp",
				dash = "afterimage",
				words = { "FWOOSH!", "SWISH!", "HWOOOSH!" },
			},
			-- the arsenal 4 (2026-11-21): each its own colour and pieces; their moves' signatures are weaponSigs below
			tide = { -- the Trident: sea water and storm
				color = { 70, 215, 255 },
				piece = "drop",
				head = "spike",
				mark = "crown",
				dash = "trail",
				words = { "SPLOOSH!", "SHUNK!", "KA-SPLASH!" },
			},
			arcane = { -- the Orb Scepter: violet orb light
				color = { 185, 130, 255 },
				piece = "ring",
				head = "kiorb",
				mark = "sigil",
				dash = "trail",
				words = { "ZWING!", "FZZT!", "KA-ZOOM!" },
			},
			cards = { -- the Trick Cards: hot pink and gold
				color = { 255, 80, 140 },
				piece = "plate",
				head = "none",
				mark = "prism",
				dash = "afterimage",
				words = { "FLICK!", "SHUFFLE!", "FULL HOUSE!" },
			},
			colossal = { -- Skyrend: molten orange steel
				color = { 255, 130, 60 },
				piece = "shard",
				head = "none",
				mark = "quake",
				dash = "plow",
				words = { "SHRANG!", "KRA-KOOM!", "SKY-REND!" },
			},
			-- the 36 originals each their own (the effects-distinctness pass, 2026-11-21): the looks above stay one
			-- weapon each (and the family fallbacks); the rest read their own colour, pieces, mark, words and sounds
			kata = { -- Martial Arts: white-gold ki rings
				color = { 255, 236, 170 },
				piece = "ring",
				head = "none",
				mark = "kiring",
				dash = "afterimage",
				words = { "HUP!", "HIYAH!", "KI-AAI!" },
			},
			gauntlet = { -- Power Gauntlets: violet-blue kinetic pressure
				color = { 120, 150, 255 },
				piece = "hexcell",
				head = "none",
				mark = "kineticring",
				dash = "sonicboom",
				words = { "KRUNK!", "VWUMM!", "KA-THRAKK!" },
			},
			striker = { -- Strikers: hot red-orange flaming kicks
				color = { 255, 100, 50 },
				piece = "flame",
				head = "none",
				mark = "halftone",
				dash = "trail",
				words = { "SMAK!", "WHUMP!", "KA-RAAAK!" },
			},
			katana = { -- Katana: thin crimson cuts and petals
				color = { 235, 45, 75 },
				piece = "petal",
				head = "none",
				mark = "inkspike",
				dash = "afterimage",
				words = { "SHIN!", "TSK!", "ZAN!" },
			},
			hatchet = { -- Hand Axe: amber chops and wood chips
				color = { 235, 160, 70 },
				piece = "scrap",
				head = "none",
				mark = "rubble",
				dash = "plow",
				words = { "CHUNK!", "THOK!", "KER-RACK!" },
			},
			baton = { -- Baton: yellow stun crackle
				color = { 255, 240, 90 },
				piece = "ember",
				head = "none",
				mark = "hexes",
				dash = "fieldline",
				words = { "BZZT!", "ZAK!", "KRA-ZZAP!" },
			},
			dagger = { -- Dagger: violet shadow needles
				color = { 170, 95, 255 },
				piece = "kunai",
				head = "none",
				mark = "rift",
				dash = "swap",
				words = { "SNIK!", "STAB!", "SHHK-SHHK!" },
			},
			greataxe = { -- Great Axe: icy teal hews and ice spikes
				color = { 90, 225, 210 },
				piece = "shard",
				head = "none",
				mark = "crystals",
				dash = "plow",
				words = { "KRSSH!", "HRAK!", "FROST-FALL!" },
			},
			warhammer = { -- Warhammer: thunder blue, shock rings, cracked ground
				color = { 130, 180, 255 },
				piece = "rock",
				head = "none",
				mark = "kineticring",
				dash = "plow",
				words = { "BOOM!", "DOOM!", "KRA-THOOM!" },
			},
			scythe = { -- Scythe: moonlit violet wisps
				color = { 160, 135, 255 },
				piece = "soulcore",
				head = "none",
				mark = "soulflare",
				dash = "trail",
				words = { "SHWING!", "HSSS!", "REAP!" },
			},
			staff = { -- Bo Staff: golden whirling rings
				color = { 255, 200, 70 },
				piece = "ring",
				head = "none",
				mark = "soundwave",
				dash = "pulsewake",
				words = { "TOK!", "WHIRR!", "KA-TONK!" },
			},
			twin = { -- Twin Blades: magenta paired cuts
				color = { 255, 80, 200 },
				piece = "tri",
				head = "none",
				mark = "cross",
				dash = "afterimage",
				words = { "SHK-SHK!", "ZIP!", "X-STRIKE!" },
			},
			claws = { -- Claws: feral amber rakes
				color = { 255, 175, 40 },
				piece = "shard",
				head = "none",
				mark = "claw",
				dash = "trail",
				words = { "RAKE!", "GRR!", "RRRAAKK!" },
			},
			sai = { -- Sai: silver-teal pins and glints
				color = { 170, 235, 230 },
				piece = "spike",
				head = "none",
				mark = "scope",
				dash = "afterimage",
				words = { "TING!", "PIN!", "KA-TANG!" },
			},
			tonfa = { -- Tonfa: royal blue guard strikes
				color = { 80, 135, 255 },
				piece = "plate",
				head = "none",
				mark = "clang",
				dash = "plow",
				words = { "THAP!", "KLOK!", "KA-BLAM!" },
			},
			chucks = { -- Nunchucks: lime whirling snaps
				color = { 205, 255, 70 },
				piece = "ball",
				head = "none",
				mark = "pow",
				dash = "afterimage",
				words = { "WHIP!", "CLAK!", "HWA-CHAA!" },
			},
			tower = { -- Tower Shield: bronze hard-light walls
				color = { 235, 150, 70 },
				piece = "hexcell",
				head = "none",
				mark = "hexes",
				dash = "plow",
				words = { "THUD!", "BWOMM!", "FORTRESS!" },
			},
			knight = { -- Sword and Shield: white-gold valor light
				color = { 255, 245, 195 },
				piece = "star",
				head = "none",
				mark = "crown",
				dash = "afterimage",
				words = { "CLING!", "VALOR!", "FOR GLORY!" },
			},
			twinGun = { -- Twin Blasters: orange plasma pairs
				color = { 255, 150, 40 },
				piece = "ember",
				head = "plasma",
				mark = "halftone",
				dash = "smoke",
				words = { "PEW-PEW!", "BLAP!", "BRRRAP!" },
			},
			rifle = { -- Blaster Rifle: red laser lines
				color = { 255, 70, 80 },
				piece = "spike",
				head = "lightround",
				mark = "scope",
				dash = "trail",
				words = { "TSSEW!", "ZING!", "KA-ZHOOM!" },
			},
			crossbow = { -- Crossbow: gold iron bolts
				color = { 255, 210, 70 },
				piece = "scrap",
				head = "rivet",
				mark = "rubble",
				dash = "smoke",
				words = { "THWOK!", "CHAK!", "KA-CHUNK!" },
			},
			cannon = { -- Arm Cannon: teal plasma blasts
				color = { 60, 255, 190 },
				piece = "glow",
				head = "plasmaorb",
				mark = "kineticring",
				dash = "pulsewake",
				words = { "FWOOM!", "BWAMM!", "MEGA-BLAST!" },
			},
			yoyo = { -- Yo-yo: comic yellow spins
				color = { 255, 230, 60 },
				piece = "star",
				head = "none",
				mark = "halftone",
				dash = "afterimage",
				words = { "BOING!", "ZWIP!", "WALK THE DOG!" },
			},
			dart = { -- Rope Dart: fire-serpent orange
				color = { 255, 110, 60 },
				piece = "flame",
				head = "none",
				mark = "inkspike",
				dash = "trail",
				words = { "SSST!", "SNAP!", "KA-SSSHH!" },
			},
			rang = { -- Boomerang: sky teal curves
				color = { 90, 220, 255 },
				piece = "curl",
				head = "none",
				mark = "ricochet",
				dash = "afterimage",
				words = { "WHUP!", "THWANG!", "WHIRR-WHUP!" },
			},
		},
		-- by family, then the weapons that read their own way (weapon ids, Config.Weapons.list)
		family = {
			fists = "fists",
			one = "edge",
			two = "heavy",
			dual = "edge",
			shield = "shield",
			ranged = "shot",
			exotic = "tether",
		},
		weapon = {
			[1] = "fists", -- Bare Fists
			[2] = "kata", -- Martial Arts
			[3] = "gauntlet", -- Power Gauntlets
			[4] = "striker", -- Strikers
			[5] = "edge", -- Sword
			[6] = "katana", -- Katana
			[7] = "hatchet", -- Hand Axe
			[8] = "blunt", -- Mace
			[9] = "baton", -- Baton
			[10] = "dagger", -- Dagger
			[11] = "heavy", -- Greatsword
			[12] = "greataxe", -- Great Axe
			[13] = "warhammer", -- Warhammer
			[14] = "pole", -- Spear
			[15] = "scythe", -- Scythe
			[16] = "staff", -- Bo Staff
			[17] = "twin", -- Twin Blades
			[18] = "claws", -- Claws
			[19] = "sai", -- Sai
			[20] = "tonfa", -- Tonfa
			[21] = "chucks", -- Nunchucks
			[22] = "shield", -- Round Shield
			[23] = "tower", -- Tower Shield
			[24] = "knight", -- Sword and Shield
			[25] = "shot", -- Blaster Pistol
			[26] = "twinGun", -- Twin Blasters
			[27] = "rifle", -- Blaster Rifle
			[28] = "arrow", -- Bow
			[29] = "crossbow", -- Crossbow
			[30] = "cannon", -- Arm Cannon
			[31] = "thrown", -- Throwing Stars
			[32] = "tether", -- Chain Whip
			[33] = "wind", -- War Fan
			[34] = "yoyo", -- Yo-yo
			[35] = "dart", -- Rope Dart
			[36] = "rang", -- Boomerang
			[37] = "tide", -- Trident
			[38] = "arcane", -- Orb Scepter
			[39] = "cards", -- Trick Cards
			[40] = "colossal", -- Skyrend
		},
	},
	-- Gap polish (2026-11-19): the fast-travel flight, the gadgets, the ice pieces and the thrown crate. Numbers
	-- for Shared.PolishPlan and the client (TravelClient, GadgetFx, IceFx, CombatFx.throwArc); `presets` is the
	-- per device preset budget (phones on low draw less).
	polish = {
		travel = {
			dive = 80, -- the hero leaves the flight diving this fast, so the landing is the hard superhero landing
			hold = 150, -- farther than this (plus half a second of flight) from the route: hold still until it lands
			camBack = 30, -- the follow camera: this far behind, this high, looking this far ahead
			camUp = 10,
			camAhead = 14,
			trail = { width = 3.4, life = { low = 0.35, medium = 0.6, high = 0.8 }, kit = "comet" },
		},
		smoke = {
			puffEvery = 0.45, -- the cloud is topped up this often while the blind lasts
			color = { 168, 170, 182 },
			edge = { 120, 122, 136 },
		},
		decoy = {
			color = { 150, 210, 255 }, -- the hologram's tint (a Highlight on medium and high)
			flickerFrom = 0.7, -- the share of its life after which the flicker gets strong
			popColor = { 170, 225, 255 },
		},
		drone = {
			radius = 5, -- the shield drone circles the hero this far out (outside its bubble), this high, this fast (turns a second)
			height = 2.6,
			spin = 0.5,
			bubble = 4.2, -- the shield bubble's radius
			color = { 120, 220, 255 },
		},
		ice = {
			color = { 186, 228, 255 },
			deep = { 110, 180, 235 },
			snow = { 244, 250, 255 },
		},
		presets = {
			low = {
				smoke = 6,
				smokeRing = 0,
				decoyGlow = false,
				frost = 0,
				shards = 2,
				droneBits = false,
				trail = true,
			},
			medium = {
				smoke = 10,
				smokeRing = 1,
				decoyGlow = true,
				frost = 3,
				shards = 3,
				droneBits = true,
				trail = true,
			},
			high = {
				smoke = 14,
				smokeRing = 1,
				decoyGlow = true,
				frost = 6,
				shards = 4,
				droneBits = true,
				trail = true,
			},
		},
	},
	-- The city answers a hero going past fast (the mobility rework, nate 2026-12-25: wind, a sonic boom, windows
	-- rattling, car alarms, dust and litter; Shared.PassReact decides, Fx.TravelFx draws). Looks and sounds only, only
	-- round the camera, inside each preset's counts.
	-- * from / full: studs/s where it starts and where it is strongest
	-- * low: skimming at most this high over the ground kicks up dust and litter, a puff every `every` s
	-- * rattle: a wall within `side` studs shakes: glints of glass off its face (`glint` of them) and the rattle, at
	--   most once every `gap` s; wind: the gust left behind on it
	-- * alarm: a car within `radius` studs of a pass at `speed` or more may set its alarm off (its hazards blink and it
	--   beeps `beeps` times over `time` s), at most `max` at once and one every `gap` s
	-- * boom: reaching full travel speed: the big ring, `cars` radius of alarms and `walls` studs of rattling
	-- * others: how many other heroes going fast near the camera kick up dust too, within `range`
	travel = {
		from = 90,
		full = 200,
		low = 14,
		every = 0.09,
		rattle = { speed = 120, side = 30, gap = 0.55, glint = 5 },
		alarm = { speed = 130, radius = 26, chance = 0.45, max = 3, gap = 1.4, time = 3.2, beeps = 7 },
		boom = { ring = { 6, 70, 0.7 }, shake = { 0.35, 0.8 }, punch = 0.09, cars = 70, walls = 60 },
		others = { low = 1, medium = 3, high = 5 },
		range = 260,
		presets = {
			low = { dust = 1, litter = 0, glint = 0.4, alarms = 1 },
			medium = { dust = 2, litter = 1, glint = 0.8, alarms = 2 },
			high = { dust = 3, litter = 2, glint = 1, alarms = 3 },
		},
	},
}
