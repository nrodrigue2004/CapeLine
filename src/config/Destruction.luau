-- Destruction (spec: World > Destruction; Clash moments: Knockback arc, Grab and slam, Vehicle flip, Stomp
-- wave). The server keeps a state per hub building (Intact, Damaged, Collapsed) and the client draws every
-- chunk, crack and dust cloud. (tune)
return {
	hubBuildings = 220, -- destructible buildings in the hub: all of the first Downtown, the Docks warehouses, the rest from Old Town;
	-- every building of the grown Downtown blocks and Uptown comes after these (ids 221 on; WorldMap.pickBuildings)
	-- More destruction everywhere (nate's playtest 2026-11-19: "only skyscrapers are destructible"): before this,
	-- only the hub's tall districts were wreckable: half of Old Town (past the first 220) and every outskirts
	-- building (2,000+ houses, shops, barns, farm sheds) were plain parts that took no hits. Now the rest of Old
	-- Town and every outskirts building body come after Uptown (WorldMap.moreBuildings), in the same order every
	-- build. Landmarks (the Foundry, the Crater) and safehouses stay whole.
	everywhere = true,
	keepClear = 14, -- studs past a safehouse pad's circle or round a beacon where no building is wreckable
	cell = 64, -- the server's building index cell (BuildingState.index: hits look only at nearby buildings)
	-- the street's small things (lamps, benches, hydrants, signs, trees, fences, awnings) break on any big
	-- impact nearby: each device knocks them loose as debris (its preset's `smash` count and debris budget) and
	-- puts them back after `respawn` seconds. They are dressing, so the server keeps no state for them.
	-- segment: a long fence or wall breaks in lengths this long (Shared.StreetBreak; fix-destroy 2026-11-19)
	-- destroy-all (2026-11-20): how far a collapse's dust fronts roll along the ground (x the building's width, within
	-- min..max studs, stopped by the next wall) and how thick (particles a second a front; fronts per preset:
	-- Presets collapse.roll)
	collapseFx = { rollMult = 1.6, rollMin = 40, rollMax = 130, rollRate = 9, cloudRate = 24 },
	-- (2026-11-23, Everything Left 859, cinematic) after a collapse's cloud settles, fine dust motes and a few embers
	-- hang in the air catching the light for `seconds` (motes and embers a second; never on the low preset)
	collapseHang = { seconds = 9, motes = 5, embers = 2 },
	-- destroy-all round 4 (2026-11-20): the worst case held by tests (30 heroes, a boss and 3 collapses at once):
	-- the server's building work in ms a frame (of the spec's 8 ms of scripts), the 2 Hz loop's own frame, BuildingDiff bytes a player in the
	-- worst second, the join snapshot's bytes, and a Low device's collapse dust particles a second (3 clouds and their
	-- fronts; half the Low effects budget, Config.Fx.lib.budget.low)
	load = { serverMs = 1, loopMs = 4, diffBytes = 8192, snapshotBytes = 49152, lowDust = 110 },
	street = {
		respawn = 45,
		radiusMult = 1.2,
		minRadius = 8,
		fling = 40,
		life = 7, -- (tone pass 2026-12-25: damage lingers; was 4)
		segment = 6,
		-- destroy-all (2026-11-20, nate: "destroy EVERYTHING"): a dressed look (the park's structures, the Deep's
		-- coral; Shared.StreetBreak) breaks as one group; a big one (a bandshell, a bridge) only from a hit of
		-- bigRadius+ studs or a ram. A flung piece wider than collideMax flies through things (no shove on heroes).
		bigRadius = 9,
		collideMax = 16,
		perHit = 4, -- park looks one knock takes down on the server (ParkBuilder.breakAt)
		-- a street lamp or traffic light past `from` x the knock's reach bends over (angle degrees, a time-s spring)
		-- instead of flying (CityProps.smash)
		bend = { from = 0.45, angle = { 24, 42 }, time = 0.18 },
		-- a ram through a dressed look or a vehicle: the hit-stop (s, MoveController.propStop) and the smash's strength
		propStop = 0.035,
		bigStop = 0.06,
		propSmash = 0.45,
		-- a vehicle a hero flies or runs into at ram speed flips away (ImpactProp; VehicleService.hit this wide round
		-- the contact); the device lets the hero through its body for `pass` seconds while the server flips it
		vehicleRadius = 5,
		pass = 0.6,
	},
	hp = { small = 6000, medium = 10000, tower = 14000 }, -- structure HP by size
	smallMax = 30, -- a building up to this tall (2 or so floors) is small
	mediumMax = 150, -- up to this tall is medium, taller is a tower
	damagedAt = 0.4, -- 40% of structure HP lost: Damaged
	warnAt = 0.75, -- 75% lost: citizens nearby run for shelter (they are gone before any collapse)
	superStruct = 3000, -- supers with no structDmg of their own
	-- nate 2026-11-21 ("the supers need to feel more important too those abilities should do crazy damage and
	-- destruction"): every super's structure damage x superStructMult (3,000 -> 9,000: about 22 pieces, not 7), its
	-- blast radius x superRadiusMult, and one super may knock out up to structure.maxPerSuper pieces (not maxPerHit)
	superStructMult = 3,
	superRadiusMult = 1.5,
	-- every other damaging ability breaks buildings too (nate 2026-11-16: "nothing is destructible"): a basic
	-- hit adds up (2 knock a piece out since fix-destroy), a skill knocks out at least one piece. Basics only reach 5 studs.
	slotStruct = { basic = 200, skill = 700 },
	basicStructRadius = 5,
	-- (polish pass 11, 2026-11-24) the smallest blast a skill's or super's cast breaks within where it lands, studs (a
	-- bolt's own radius is its aim's width; BuildingState.blastRadius)
	blastMin = { skill = 7, super = 10 },
	-- (polish pass 11) a skill's or super's line also breaks along its way: a spot every `step` studs (at most `max`),
	-- each `share` of its structure damage within `radius` studs (BuildingState.lineSpots)
	lineBreak = { step = 16, max = 4, share = 0.4, radius = 6 },
	-- list-combat (2026-11-20): the slot default above is a floor; a move breaks structPerCoeff x its damage
	-- coefficient (a 1.0 combo finisher knocks a piece out, a 1.6 skill two to three, a charged one more), a charge
	-- adds chargeStruct x its level to a row's own structDmg and supers, and a slash or missed shot blasts the first
	-- wall within its reach plus wallReach studs (CombatService.wallPoint)
	structPerCoeff = { basic = 480, skill = 650 },
	chargeStruct = 0.6,
	-- (polish pass 11, 2026-11-24) a damaging field's or channel's ticks break things as they go: every `every`th tick a
	-- `share` of the move's structure damage (at least `min`) within `radius` x the field's reach (BuildingState.tickStruct)
	tickStruct = { share = 0.3, min = 200, every = 2, radius = 0.6 },
	wallReach = 3,
	chipRate = 10, -- chip notices (a hit that breaks nothing yet) per second per server: dust and a chip mark
	bossStruct = 2000, -- boss attacks (M6)
	-- destroy-all round 3 (2026-11-20): every boss strike wrecks the city along its own shape (ImpactRules.bossWreck):
	-- at most `max` spots a strike, `step` studs apart along a charge or beam, each a hit of `dmg` (3 pieces) within
	-- radius studs, `lift` above the boss's feet; its footsteps knock the street (lamps, benches, cars, park looks)
	-- every `stomp` s while it walks, its feet's bodyR round
	bossWreck = { max = 6, step = 18, dmg = 1200, radius = { 6, 22 }, lift = 4, side = 2, stomp = 0.45 },
	maxCollapses = 3, -- collapses at once in one place (collapseNear); a fourth is held up until there is room
	-- (polish pass 37, 2026-11-27, spec reading: "at most 3 collapses at once" was the whole server's, so a spree held
	-- buildings on nothing for a median 79 s and one fight held up every other district's) the cap counts collapses
	-- started within collapseNear studs of the building, at most collapseServer on the server (BuildingState.capFull).
	-- NATE TO TUNE
	collapseNear = 250,
	collapseServer = 8,
	collapseTime = 6, -- the collapse animation on the client; "at once" means started within this window
	repair = {
		dronesPerDistrict = 3,
		districtDrones = { Outskirts = 8 }, -- the outskirts are big: more drones there (2026-11-19)
		damagedAfter = 300, -- quiet seconds before a Damaged building is repaired (tone pass 2026-12-25: was 180)
		collapsedAfter = 360, -- (tone pass: was 240)
		each = 20, -- seconds a drone spends on one building
		-- (polish pass 37, 2026-11-27) a building with a hero standing in its box (pad studs round its footprint, under
		-- its roof plus above) is not mended until they are out: the repair put the solid body back round them
		-- (BuildingState.stepDrones, inBox)
		clear = { pad = 1.5, above = 2 },
		-- (Lane B, after polish pass 37) a hero the drones wait on hears it at most once in this many seconds (Toast
		-- droneWait: "Repair drones are waiting: step out of the wreck")
		waitNote = 60,
		-- (polish pass 37) a badly wrecked district calls in more crews: one more drone for every `per` wrecked buildings
		-- in it, at most `max` more (BuildingState.stepDrones). The quiet wait (damagedAfter, collapsedAfter) is
		-- unchanged, so a wreck still stands at least 3 to 4 minutes. NATE TO TUNE
		surge = { per = 8, max = 9 },
		-- the Ceremony prologue's 6-roof chase row: a row building already wrecked is put back whole when a
		-- prologue starts and again as its hold begins (the leap), so a new hero never hops onto rubble
		-- (Shared.PrologueRow.mend). Interim pick 2026-11-18, nate to OK; false: drones only, as before
		prologueRow = true,
	},
	diffRate = 2, -- Building.Diff batches per second
	hitFlush = 0.1, -- (polish pass 11) a hit that knocked pieces out sends them within this many seconds
	impactRate = 6, -- impact notices per second per server (cracks and craters on clients)
	-- (polish pass 11, 2026-11-24) the rate above is now a 64-stud area's (cell): one busy fight no longer takes every
	-- other hero's cracks and knocked-loose street; the whole server sends at most impactServer a second
	impactCell = 64,
	impactServer = 18,
	impactRadius = 300, -- players this close hear about an impact
	-- the Chunker: each building splits into 10 to 40 chunks (rows of floors, 1 or 2 across each way)
	chunks = { min = 10, max = 40, floor = 12, fallMin = 4, fallMax = 8, wideAt = 30 },
	-- (polish pass 27) slope: the heap rises this many studs a stud from the footprint's edge in the robots' heights
	-- (CityBuilder.heightAt), under the robots' 2.5-stud step, so walking robots climb onto it. NATE TO TUNE
	rubble = { min = 6, max = 10, height = 12, slope = 2 },
	-- Red Faction-style structure (nate 2026-11-16, Shared.Structure): storeys of corner pillars, wall panels
	-- and floor slabs. Hits knock pieces out; a storey whose pillars and walls carry under `support` of
	-- their weight gives way and everything above comes down; a ground-floor failure is a full collapse.
	structure = {
		storey = 12, -- studs a storey (towers get fewer, taller storeys past maxStoreys)
		maxStoreys = 10,
		panel = 12, -- wall panel width; 1 to maxPanels a face
		maxPanels = 4,
		wall = 2, -- wall thickness
		pillar = 3, -- corner pillar width
		slab = 1.2, -- floor slab thickness
		slabSplitAt = 36, -- slabs split 2 x 2 on buildings this wide both ways
		support = 0.35, -- a storey stands while its pillars and walls keep 35% of their weight
		-- fix-destroy (2026-11-19, nate: "destruction should be a bit easier"): 1.5x as many pieces for the same
		-- structure damage everywhere (was 600 a piece and 10 a hit): a super's 3,000 takes about 7, a skill's 700
		-- 1 to 2, and 2 basics knock a piece out (were 3)
		chunkCost = 400, -- structure damage per piece knocked out
		pillarCost = 2, -- pillars weigh and cost double
		maxPerHit = 15, -- pieces one hit can knock out (was 10)
		maxPerSuper = 45, -- pieces one super can knock out (nate 2026-11-21: crazy destruction)
		superAt = 8000, -- a blast this big or bigger counts as a super's for maxPerSuper
		clashPanels = 2, -- a robot thrown through a wall breaks this many panels
		warnLost = 0.3, -- citizens nearby run once 30% of the weight is gone or a storey falls
		debrisLife = 7, -- seconds a loose piece tumbles on the device before it fades
		-- a knocked-out wall panel spits `count` broken concrete bits off its torn edges (Art.Rubble chunks; inside the
		-- debris budget), each size[1] to size[2] times the panel's thickness, at most `most` studs (list-combat 2026-11-20)
		bits = { count = 2, size = { 1.2, 2.4 }, most = 2.5 },
		-- the destruction kit (list-combat 2026-11-20): a standing piece beside a knocked-out one shows a torn concrete
		-- lip with bent rebar along the seam (Art.Rubble Torn1-2, Shared.Structure.seams): one every `seg` studs,
		-- `reach` studs out of the face (at most `share` of the piece's thickness more); the preset's `torn` caps them
		torn = { seg = 4, reach = 0.9, share = 0.6 },
	},
	-- clash moments
	clash = { wallRange = 20, perPlayer = 3, window = 10, knock = 26 },
	crater = { radius = 6, life = 60 }, -- (tone pass 2026-12-25: damage lingers; was 30)
	-- ground craters (fix-destroy, 2026-11-19, nate: "even terrain"; Shared.CraterRules, CraterService, GroundFx): a hit of
	-- minDmg structure damage or more (a super 3,000, a boss slam 2,000, a pound 1,800, a big drop 1,200 to 3,600) at
	-- the ground digs a crater radius[1] to radius[2] across (fullDmg and up). Terrain (the seabed and the rock under
	-- the water) is dug for real; part ground (roads, sidewalks, plazas, fields, sand) gets the drawn crater. Each
	-- lives `life` s, the last `heal` s healing back. Caps: perSecond a second, perCell in a `cell`-stud square,
	-- maxLive on the server; a device draws its preset's `craters` nearest and `rim` chunks each (Config.Presets).
	-- real terrain damage (2026-11-21, nate: "I want ACTUAL terrain damage not just decals"): minDmg 1,500 -> 600 (a
	-- skill 700+, a heavy thrown car 1,200, a hard landing or robot slam 600+ now digs; a basic hit never does: its
	-- hits pass `light`, CraterService), radius 5-12 -> 3-14 across 600..4,500 (a super's 3,000 about 10), life 240 ->
	-- 180 and heal 60 -> 45, perSecond 3 -> 5, cell 48 -> 40, perCell 2 -> 3, maxLive 48 -> 64. Part ground (roads,
	-- sidewalks, plazas, fields, the hub's ground) is cut open for real: `slab` below (Shared.SlabRules, SlabService).
	ground = {
		on = true,
		minDmg = 600,
		fullDmg = 4500,
		radius = { 3, 14 },
		depth = 0.6, -- a terrain bowl is this many radii deep
		soft = 0.35, -- its soft edge band, in radii
		voxel = 4, -- Terrain's voxel size (ReadVoxels / WriteVoxels resolution)
		-- (polish pass 11, 2026-11-24) a Terrain bowl is at least this wide (radius) and deep, studs: on the 4-stud voxel
		-- grid a skill's 3-stud crater carved nothing (CraterRules.terrainR, bowlDepth)
		terrainMin = { r = 5, depth = 3.5 },
		-- (2026-11-21) a dug Terrain bowl's lining shows the earth under the lawn: these materials in its soft band
		-- turn to the named one (CraterRules.carve; written back as read when it heals)
		expose = { Grass = "Ground", LeafyGrass = "Mud", Pavement = "Ground", Concrete = "Ground" },
		life = 240, -- (tone pass 2026-12-25: damage lingers; was 180; maxLive still caps it)
		heal = 45,
		perSecond = 8, -- (polish pass 11, 2026-11-24: 5 -> 8: a line super digs along its way; maxLive, slab and part caps unchanged)
		cell = 40,
		perCell = 5, -- (2026-11-23: 3 -> 5, a fight in one spot keeps digging)
		maxLive = 84, -- (tone pass: 64 -> 84 with the longer life)
		near = 6, -- the hit must be this close above the ground to crater it
		landReach = 8, -- (2026-11-23) a shot or slash with no target stops where its line meets the ground, up to this past its reach
		-- destroy-all (2026-11-20): a hit of splashMin+ on the open sea throws a splash (BuildingImpact kind 5) on the
		-- devices near, at most splashRate a second on the server
		splashMin = 400,
		splashRate = 4,
		-- destroy-all round 3: a hit within near x a live crater's radius of its middle digs it one level deeper (each
		-- level add x the depth more, up to max levels) and starts its life again; while it heals the bowl fills back
		-- in `fills` steps (terrain written that many times)
		-- (polish pass 11, 2026-11-24: near 0.8 -> 1.5) a heavy hit just beside a live hole, where a new one may not open
		-- (holes never overlap), digs that hole deeper instead of leaving only a scorch
		deepen = { near = 1.5, max = 3, add = 0.6, fills = 4 },
		-- a crater of minR+ throws up clods of the ground's own look (GroundFx; Presets collapse.clods each, only within
		-- range studs of the camera), up and out at these speeds, gone after life s
		-- (2026-11-21: minR 7 -> 3, so every real hole throws chunks)
		clods = { minR = 3, range = 260, up = 42, out = 16, life = 5 },
		-- real holes in part ground (2026-11-21, nate: "ACTUAL terrain damage not just decals"; Shared.SlabRules,
		-- SlabService): a crater on a road, sidewalk, plaza, field, sand or the hub's ground cuts every ground part
		-- there open on the server (the part is lifted out whole and stands in as cut pieces round a square hole
		-- `square` x the radius across each way; marks and small street props over it are lifted out whole too) and
		-- builds a pit: dirt walls sloping `run` x the half-side in, a rock floor `depth` x the radius down (at least
		-- minDepth, at most maxDepth; deeper by the craters' deepen levels), rubble on the floor and broken slabs of
		-- the ground's own look tilted up round the rim (rim count by size, tilt degrees). Everyone sees and stands in
		-- the same hole. Caps on top of the craters': maxLive holes (a new one restores the oldest no hero stands in),
		-- perCell in a cell-stud square, perPart holes in one ground part, compactAt pieces of one part before it is
		-- cut again from scratch; holes never overlap (gap studs apart). While it heals the floor rises in `fills`
		-- steps; then every part goes back exactly as it was. Never within the pins (studs round a spawn, a beacon, a
		-- mission site's point; a safehouse's pad and keepClear) or on a part whose top is outside band of the ground.
		-- PLACEHOLDER ART: the pit's walls, floor and rubble are plain parts (Ground, Slate) in the soil/rock palette.
		slab = {
			on = true,
			square = 0.8,
			run = 0.5,
			depth = 0.5,
			minDepth = 1.5,
			maxDepth = 16,
			rim = { 5, 10 },
			tilt = { 20, 48 },
			slabThick = 0.9,
			rubble = { 2, 6 },
			maxLive = 40,
			cell = 32,
			perCell = 5, -- (polish pass 11: 3 -> 5, as the craters' own perCell since 2026-11-23: one fight keeps digging)
			perPart = 24,
			compactAt = 64,
			gap = 2,
			fills = 6,
			sliver = 0.02,
			band = { -1, 4 },
			pins = { spawn = 14, beacon = 14, point = 10 },
			propMax = 12, -- a street prop (part named prop) this wide or less over a hole is lifted out with it
			parts = 2400, -- the most hole parts (cut pieces and pits) alive on the server (PerfMonitor)
			-- (polish pass 27) a walking robot's floor in a hole slopes down this many studs a stud from its edge
			-- (SlabRules.robotFloor), under the robots' 2.5-stud step: robots walk down into a hole and back out. NATE TO TUNE
			robotSlope = 2,
		},
		-- ground marks (2026-11-21, nate: "I'm still not noticing any terrain damage or craters"): the hits too light
		-- for a crater (and a crater the caps refuse) leave a mark where they meet the ground: a scorch (below dent) or
		-- a shallow dent with a few rim chips (dent+), minR..maxR studs across by damage from minDmg to fullDmg. A hit
		-- inside a live mark (merge x its radius) grows it (grow x, to maxR) and starts its life again. Terrain (the
		-- park's lawns, the seabed) is dug for a dent of dig+ studs, `depth` radii deep (server, written back as read);
		-- a private mission run's marks (PhaseRules) never touch Terrain and only its party sees them. Caps: perSecond,
		-- perCell in a cell-stud square, maxLive. Ids start at idBase (apart from the craters'). Devices draw their
		-- preset's nearest `marks` (Config.Presets) within `range` studs. robot: a launched robot landing at minSpeed+
		-- studs a second marks the ground (dmg from minSpeed to fullSpeed).
		marks = {
			on = true,
			minDmg = 150,
			fullDmg = 1500,
			radius = { 1.6, 5 },
			dent = 450,
			-- (polish pass 11) a dent digs Terrain from dig studs (was 3.5: no dent under 600 ever got there), as a bowl of
			-- at least terrainMin (on the voxel grid a 2-stud dent carved nothing)
			dig = 2.2,
			terrainMin = { r = 4.5, depth = 3 },
			depth = 0.45,
			soft = 0.35,
			voxel = 4,
			life = 90, -- (tone pass 2026-12-25: damage lingers; was 45; maxLive still caps it)
			heal = 15,
			perSecond = 10,
			cell = 24,
			perCell = 5,
			maxLive = 180, -- (tone pass: 120 -> 180 with the longer life, so a long fight still marks the street)
			merge = 0.7,
			grow = 1.15,
			near = 5,
			idBase = 1000000,
			range = 420,
			robot = { minSpeed = 45, fullSpeed = 110, dmg = { 300, 900 }, radius = 5 },
		},
	},
	-- comic ink decals for the crater and the facade crack (art/fx/textures.py --destruction, uploaded as Image
	-- assets); id 0 keeps today's dark disc and thin bars (BuildingFx). crater: the decal spans this many crater
	-- radii; crack: this many crack sizes.
	decals = {
		crater = { id = 71768303762622, file = "crater.png", span = 2.5 },
		crack = { id = 122295174099384, file = "crack.png", span = 2.2 },
	},
	-- cars and trams
	vehicles = {
		count = 40, -- in the hub
		trams = 8,
		busEvery = 6, -- one in this many of Downtown's cars is a bus
		flipTime = 1, -- the scripted flip arc
		resetAfter = 30,
		perDistrict = 6, -- flipped at once in one district
		flipHeight = 12,
		flipTravel = 14,
		hitRadius = 10, -- a heavy single hit flips vehicles this close to the target
		-- gap-vehicles (2026-11-19): the escorts drive instead of gliding (Shared.DriveMath on the server). They pull
		-- away from a stop at `accel` studs/s^2, brake at `brake` when nobody escorts them (about a stud and a half
		-- from the escorts' 9 studs/s), slow toward `corner` of their cruise for a right-angle corner within `look`
		-- studs (and `after` studs past it), and turn through rounded corners `round` studs either side.
		drive = { accel = 6, brake = 26, corner = 0.55, look = 26, after = 5, round = 7 },
		-- every device: the wheels roll at the ground speed (each wheel mesh's own radius), the front pair steers up to
		-- maxSteer and the body sways (radians per stud/s^2 of pull or turn, capped; a spring k, damping c). smooth eases
		-- the server's steps into a glide on the device (per second); a jump past snap studs is taken at once. kick: the
		-- bounce a hub car gives when it drops back home after a flip (Fx.VehicleRig). How near the camera a vehicle is
		-- drawn alive is the device preset's vehicleRig.
		rig = {
			maxSteer = 0.55,
			sway = { pitch = 0.012, roll = 0.0045, maxPitch = 0.05, maxRoll = 0.06, k = 70, c = 11 },
			smooth = 12,
			snap = 14,
			kick = 3.2,
		},
	},
	-- citizens (never hurt, never shown hurt; they run to shelter)
	citizens = {
		max = 60,
		walk = 6,
		run = 18,
		fleeRadius = 55,
		hideFor = { 20, 40 }, -- seconds a citizen stays inside a shelter
		pauseChance = 0.25,
		pause = { 1, 4 },
		-- a walker passing someone stopped between near and reach studs stops to chat this often (once a cooldown,
		-- seconds), both stay time seconds (Shared.CitizenSim; the devices turn them to face each other)
		chat = { reach = 4.5, near = 1.5, chance = 0.5, time = { 4, 9 }, cooldown = 25 },
		-- window shopping (Everything Left 275): along a block's side a walker stops to look at the shop fronts this
		-- often a second, for time seconds (once a cooldown); buy of them go in for inside seconds and come back
		-- out carrying a shopping bag for bag seconds (CitizenRenderer draws it)
		shop = { chance = 0.02, time = { 3, 7 }, buy = 0.25, inside = { 6, 14 }, bag = 30, cooldown = 60 },
		-- benches (list-combat 2026-11-20, Everything Left 275): a walker within reach studs of a free street bench
		-- seat goes over and sits this often a second (once a cooldown), time seconds; each bench seats two,
		-- spread studs either side of its middle and back studs behind its foot point (Art.Street Bench's seat)
		sit = { chance = 0.12, reach = 6, time = { 8, 20 }, cooldown = 90, spread = 1.2, back = 0.45 },
		step = 0.1, -- sim step (10 Hz)
		sendRate = 4,
		relevance = 250, -- players see citizens this close
		colorSets = 6,
		-- shirt, trousers, skin for each colour set (cartoon tones, PLACEHOLDER ART until the art pass)
		colors = {
			-- (tone pass, nate 2026-12-24) people in normal clothes: greys, navy, denim, olive, wine, tan (were toy colours)
			{ { 120, 52, 48 }, { 42, 48, 64 }, { 255, 214, 170 } },
			{ { 62, 84, 108 }, { 58, 54, 50 }, { 198, 140, 96 } },
			{ { 158, 134, 92 }, { 36, 38, 44 }, { 141, 95, 64 } },
			{ { 82, 94, 70 }, { 84, 70, 54 }, { 240, 190, 150 } },
			{ { 84, 74, 90 }, { 50, 56, 62 }, { 92, 62, 44 } },
			{ { 178, 174, 164 }, { 44, 62, 82 }, { 224, 172, 130 } },
		},
		-- Roblox look (2026-11-17): once the heroes' classic Shirt and Pants are uploaded (Config.Creator.clothes),
		-- every citizen wears one shirt and one pants picked from its id, tinted from these colours, with one of
		-- the shared faces (Config.NpcLooks.faces), so the city's people look like Roblox players, each different
		clothesTints = {
			shirts = {
				{ 126, 54, 48 }, -- brick
				{ 70, 92, 118 }, -- worn denim
				{ 164, 140, 96 }, -- khaki
				{ 84, 98, 72 }, -- olive
				{ 88, 78, 96 }, -- slate plum
				{ 186, 182, 172 }, -- off white
				{ 38, 41, 48 }, -- charcoal
				{ 140, 90, 54 }, -- rust brown
				{ 70, 104, 106 }, -- petrol
				{ 128, 92, 96 }, -- dusty rose
				{ 104, 110, 116 }, -- grey
				{ 96, 44, 44 }, -- wine
			},
			pants = {
				{ 44, 52, 72 },
				{ 58, 54, 50 },
				{ 34, 37, 44 },
				{ 88, 72, 56 },
				{ 52, 58, 66 },
				{ 46, 66, 88 },
				{ 146, 138, 118 },
				{ 72, 78, 58 },
			},
		},
		-- hair colours, picked per citizen from its id (every citizen is on the blocky R15 rig, like heroes)
		hair = { { 30, 26, 24 }, { 70, 46, 30 }, { 160, 120, 60 }, { 225, 225, 230 }, { 120, 40, 40 } },
		-- body sets (gender, build), picked per citizen from its id: men and women, slim to big, no Titans
		bodies = { { 1, 1 }, { 1, 2 }, { 1, 2 }, { 1, 3 }, { 2, 1 }, { 2, 2 }, { 2, 2 }, { 2, 3 } },
		poseNear = 100, -- citizens this close to the camera pose every frame; farther ones every poseEvery frames
		poseEvery = 3,
		drawDelay = 0.3, -- clients draw citizens this far in the past (packets come 4 times a second)
		-- Roblox's own R15 idle, walk and run on the near citizens (2026-11-19, like the robots since 2026-11-18;
		-- Controllers.NpcLoco, Shared.LocoMath): the walk and run speed-matched to their motion (walk 6, run 18
		-- studs/s), the flee is the run with arms thrown up over it, and the lore step 12 cheers and flinches are
		-- arms written over the walk. The same clips and blend as Config.Enemies.look.loco (tests check it), plus
		-- Animate's three idles by weight, each body at its own pace and point in the loop. Only the nearest few
		-- animate (Config.Presets citizenAnimNear and citizenAnimMax); the rest keep the code poses, stepped.
		loco = {
			on = true,
			idle = "rbxassetid://507766388",
			walk = "rbxassetid://913402848",
			run = "rbxassetid://913376220",
			-- Roblox's R15 Animate idles (made by Roblox, free in every experience): the breathing stand most of
			-- the time, the two look-arounds now and then
			idles = {
				{ "rbxassetid://507766388", 8 },
				{ "rbxassetid://507766666", 1 },
				{ "rbxassetid://507766951", 1 },
			},
			idleRate = { 0.85, 1.15 },
			still = 0.75,
			walkAt = 6.4,
			runAt = 12.8,
			refLeg = 2,
			minWarp = 0.4,
			maxWarp = 2.8,
			fade = 0.25,
			near = 100, -- when a preset gives no citizenAnimNear
			max = 16, -- and no citizenAnimMax
			keep = 1.15, -- an animated citizen stays animated out to near x keep (no start-stop at the edge)
			fleeArms = math.rad(-150), -- shoulders thrown up over the run while fleeing (the old flee pose)
			-- EL 900 (nate 2026-11-23: "civilians running away get glitchy ... their body starts like contorting"): the
			-- hands-up run is one held shape over the run clip: arms up and a little out (spread), elbows bent (elbow),
			-- wrists and waist taken off the clip so nothing twists against the raised arms (lean: a slight forward
			-- lean), and both arms bob together, slowly (flail rad at flailSpeed rad/s), never scissoring
			flee = { spread = 0.32, elbow = math.rad(38), lean = math.rad(8), flail = 0.1, flailSpeed = 6 },
		},
	},
}
