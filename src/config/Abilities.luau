-- The launch abilities (spec: Classes and power sets > The 32 launch abilities, plus the Blade set added by
-- nate on 2026-11-16 for the anime side). Coeff is the multiplier in the damage formula (per hit unless
-- noted); cd is seconds before Focus; pts is the loadout budget cost. `num` is the network id.
-- `shape` tells CombatService how the ability finds targets and what it does:
--   bolt   single target along the aim (hitscan with a fat radius and the target hint)
--   chain  first target in a cone, then jumps to the nearest new target within `jump`
--   dash   the hero dashes `range` along the aim and hits everything within `width` of the path
--   cone   everything in a cone of `cone` degrees and `range`
--   arc    melee: everything within `range` in front (`cone` wide); `hits` lists combo coefficients
--   nova   everything within `radius` of the hero, at once
--   field  an area that lasts `duration` and ticks every `tick` s; `at` = "self" (follows), "here" or "aim"
--   line   everything within `width` of a line of `range` along the aim (blocked by buildings)
--   leap   the hero leaps to the aim point (up to `range`) and lands with a nova of `radius`
--   throw  lift the nearest machine within 12 studs (or a prop) and throw it at the aim; landing nova
--   buff   a timed effect on the hero (and allies within `radius` when `allies`)
--   wall   blocking pieces in front for `duration` (stop enemy shots)
--   ramp   a skatable ramp along the aim for `duration`
-- `status` on a hit: stun, root, slow (with `slow` multiplier), knockup, knockback (`knock` studs), pull
-- (toward the hero), float, blind. `cast` is a windup before the effect. `channel` repeats ticks on one target.
-- mods: rank 3 picks one of two; cap: the rank 5 capstone. Each is { name, add = {...}, mul = {...}, set = {...} }
-- applied to this row's numbers (AbilityRules.effective).

local A = {}

-- H2 charge-up powers (spec: Hero MMO features > Charge-up powers): 1 or 2 per path, its big hitter, so every
-- archetype has some. Hold up to 1.2 s: 1x to 2.2x damage, the shape up to 1.5x, and a full charge breaks a
-- block (Shared.ChargeRules, Shared.GuardMath). Tuned in the playtest.
local CHARGE = { max = 1.2, mult = 2.2, grow = 1.5 }

local function add(num: number, id: string, row: { [string]: any })
	row.num = num
	row.id = id
	A[id] = row
end

---------------------------------------------------------------------------
-- Volt (start): clears groups
---------------------------------------------------------------------------
add(1, "ZapBolt", {
	set = "Volt",
	slot = "basic",
	name = "Zap Bolt",
	shape = "bolt",
	coeff = 0.6,
	cd = 0.5,
	range = 45,
	radius = 3,
	pts = 0,
})
add(2, "ChainLightning", {
	charge = CHARGE, -- H2 charge-up power
	set = "Volt",
	slot = "skill",
	name = "Chain Lightning",
	shape = "chain",
	coeff = 1.35,
	cd = 6,
	range = 50,
	cone = 30,
	targets = 3,
	jump = 18,
	pts = 12,
	mods = {
		{ name = "Five Targets", add = { targets = 2 } },
		{ name = "Stunning Arc", set = { status = "stun", statusDur = 1, firstOnly = true } },
	},
	cap = { name = "Overload", add = { jump = 8 }, mul = { coeff = 1.25 } },
})
add(3, "DashStrike", {
	travel = true,
	set = "Volt",
	slot = "skill",
	name = "Bolt Ride", -- was Dash Strike: turn into lightning and streak along the aim
	shape = "dash",
	coeff = 1.2,
	cd = 8,
	range = 30,
	width = 6,
	time = 0.18,
	pts = 11,
	mods = {
		{ name = "Long Dash", mul = { range = 1.4 } },
		{ name = "Static Wake", set = { status = "stun", statusDur = 0.6 } },
	},
	cap = { name = "Double Back", set = { recast = true } },
})
add(4, "StaticField", {
	set = "Volt",
	slot = "skill",
	name = "Static Field",
	shape = "field",
	at = "here",
	coeff = 0.22,
	cd = 15,
	radius = 15,
	duration = 4,
	tick = 0.25,
	pts = 12,
	mods = {
		{ name = "Wide Field", mul = { radius = 1.3 } },
		{ name = "Lasting Field", add = { duration = 2 } },
	},
	cap = { name = "Sticky Static", set = { status = "slow", slow = 0.7, statusDur = 0.5 } },
})
add(5, "ArcFlash", {
	set = "Volt",
	slot = "skill",
	name = "Arc Flash",
	shape = "cone",
	coeff = 0.5,
	cd = 14,
	range = 20,
	cone = 60,
	status = "stun",
	statusDur = 0.8,
	pts = 10,
	mods = {
		{ name = "Long Flash", add = { statusDur = 0.4 } },
		{ name = "Wide Flash", mul = { cone = 1.5 } },
	},
	cap = { name = "Blinding Arc", set = { status2 = "blind", status2Dur = 3 } },
})
add(6, "Overcharge", {
	set = "Volt",
	slot = "skill",
	name = "Overcharge",
	shape = "buff",
	coeff = 0,
	cd = 20,
	buff = "attackSpeed",
	value = 0.4,
	duration = 10,
	pts = 9,
	mods = {
		{ name = "Longer Charge", add = { duration = 3 } },
		{ name = "Hotter Charge", add = { value = 0.1 } },
	},
	cap = { name = "Shared Charge", set = { allies = true, radius = 20 } },
})
add(7, "GroundSpark", {
	-- (no charge since 2026-11-21: the Dark path's Ink Grasp took a charge-up slot, so the count stays inside the
	-- spec's "about 24"; Storm keeps Chain Lightning, its spec example)
	set = "Volt",
	slot = "skill",
	name = "Ground Spark",
	shape = "line",
	ground = true, -- runs along the street
	coeff = 1.0,
	cd = 5,
	range = 60,
	width = 5,
	pts = 8,
	mods = {
		{ name = "Long Spark", mul = { range = 1.3 } },
		{ name = "Jolting Spark", set = { status = "slow", slow = 0.6, statusDur = 1.5 } },
	},
	cap = { name = "Twin Spark", set = { twin = true } },
})
add(8, "ThunderDrop", {
	set = "Volt",
	slot = "super",
	name = "Thunder Drop",
	shape = "nova",
	slam = true, -- dives to the ground below first
	coeff = 4.8,
	cd = 90,
	radius = 25,
	status = "stun",
	statusDur = 1,
	structDmg = 3000,
	pts = 20,
	mods = { { name = "Wide Ring", mul = { radius = 1.2 } }, { name = "Quick Charge", mul = { cd = 0.85 } } },
	cap = { name = "Aftershock", set = { echo = 0.5 } },
})

---------------------------------------------------------------------------
-- Frost (level 6): slows, roots, shields, puts out fires
---------------------------------------------------------------------------
add(9, "IceShard", {
	set = "Frost",
	slot = "basic",
	name = "Ice Shard",
	shape = "bolt",
	coeff = 0.55,
	cd = 0.5,
	range = 45,
	radius = 3,
	status = "slow",
	slow = 0.85,
	statusDur = 1,
	pts = 0,
})
add(10, "FreezeBeam", {
	set = "Frost",
	slot = "skill",
	name = "Freeze Beam",
	shape = "bolt",
	channel = 12, -- ticks (3 s)
	tick = 0.25,
	coeff = 0.5,
	cd = 10,
	range = 40,
	radius = 3.5,
	status = "slow",
	slow = 0.6,
	statusDur = 0.5,
	pts = 12,
	mods = { { name = "Deep Freeze", set = { slow = 0.45 } }, { name = "Long Beam", mul = { range = 1.3 } } },
	cap = { name = "Frozen Solid", set = { endStatus = "root", endStatusDur = 1.5 } },
})
add(11, "IceSlide", {
	travel = true,
	set = "Frost",
	slot = "skill",
	name = "Glacier Slide",
	shape = "ramp",
	coeff = 0,
	cd = 10,
	range = 40,
	duration = 6,
	pts = 8,
	mods = {
		{ name = "Long Slide", mul = { range = 1.4 } },
		{ name = "Lasting Ice", add = { duration = 3 } },
	},
	cap = { name = "Chill Trail", set = { slowTouch = true } },
})
add(12, "FrostNova", {
	charge = CHARGE, -- H2 charge-up power
	set = "Frost",
	slot = "skill",
	name = "Frost Nova",
	shape = "nova",
	coeff = 1.5,
	cd = 12,
	radius = 18,
	status = "root",
	statusDur = 1.5,
	pts = 13,
	mods = {
		{ name = "Wide Nova", mul = { radius = 1.25 } },
		{ name = "Long Root", add = { statusDur = 0.75 } },
	},
	cap = { name = "Frost Shell", set = { selfShield = 0.08 } },
})
add(13, "SnowWall", {
	set = "Frost",
	slot = "skill",
	name = "Snow Wall",
	shape = "wall",
	coeff = 0,
	cd = 16,
	range = 20,
	pieces = 3,
	duration = 5,
	pts = 10,
	mods = { { name = "Five Pieces", add = { pieces = 2 } }, { name = "Thick Snow", add = { duration = 3 } } },
	cap = { name = "Ice Spikes", set = { touchCoeff = 0.5 } },
})
add(14, "GlacierArmor", {
	set = "Frost",
	slot = "skill",
	name = "Glacier Armor",
	shape = "buff",
	coeff = 0,
	cd = 18,
	buff = "shield",
	value = 0.20,
	duration = 6,
	pts = 11,
	mods = {
		{ name = "Thick Armor", add = { value = 0.08 } },
		{ name = "Long Armor", add = { duration = 3 } },
	},
	cap = { name = "Shatter Shell", set = { burst = 1.0, radius = 12 } },
})
add(15, "Shatter", {
	-- (Frost Nova keeps Frost's charge-up; Shatter gave its charge to Sound's Shatter Shriek, 2026-11-21, so the
	-- count stays in range)
	set = "Frost",
	slot = "skill",
	name = "Shatter",
	shape = "bolt",
	coeff = 2.8,
	cd = 8,
	range = 40,
	radius = 3,
	bonusVs = "slow",
	bonus = 0.5,
	pts = 14,
	mods = { { name = "Brittle", add = { bonus = 0.3 } }, { name = "Quick Shatter", mul = { cd = 0.8 } } },
	cap = { name = "Splinters", set = { splash = 0.75, radius = 8 } },
})
add(16, "BlizzardDome", {
	set = "Frost",
	slot = "super",
	name = "Blizzard Dome",
	shape = "field",
	at = "here",
	coeff = 0.75,
	cd = 100,
	radius = 30,
	duration = 8,
	tick = 1,
	status = "slow",
	slow = 0.5,
	statusDur = 1.2,
	allyResist = 0.15,
	pts = 20,
	mods = { { name = "Big Dome", mul = { radius = 1.2 } }, { name = "Long Storm", add = { duration = 3 } } },
	cap = { name = "Whiteout Core", set = { endStatus = "root", endStatusDur = 2 } },
})

---------------------------------------------------------------------------
-- Titan (level 10): melee, lifting, holding trams
---------------------------------------------------------------------------
add(17, "PunchCombo", {
	set = "Titan",
	slot = "basic",
	name = "Punch Combo",
	shape = "arc",
	coeff = 0.7,
	hits = { 0.7, 0.7, 1.1 },
	cd = 0.5,
	range = 9,
	cone = 90,
	pts = 0,
})
add(18, "LiftAndThrow", {
	set = "Titan",
	slot = "skill",
	name = "Lift and Throw",
	shape = "throw",
	coeff = 2.0,
	cd = 7,
	range = 30,
	radius = 8,
	structDmg = 1200,
	pts = 12,
	mods = { { name = "Far Throw", mul = { range = 1.5 } }, { name = "Big Impact", mul = { radius = 1.4 } } },
	cap = { name = "Double Toss", set = { recast = true } },
})
add(19, "GroundSlam", {
	charge = CHARGE, -- H2 charge-up power
	set = "Titan",
	slot = "skill",
	name = "Ground Slam",
	shape = "nova",
	coeff = 1.6,
	cd = 9,
	radius = 14,
	status = "knockup",
	statusDur = 0.8,
	structDmg = 800,
	pts = 12,
	mods = {
		{ name = "Wide Slam", mul = { radius = 1.25 } },
		{ name = "High Toss", add = { statusDur = 0.4 } },
	},
	cap = { name = "Shockwave", set = { echo = 0.5 } },
})
add(20, "ShoulderCharge", {
	travel = true,
	set = "Titan",
	slot = "skill",
	name = "Shoulder Charge",
	shape = "dash",
	coeff = 1.3,
	cd = 10,
	range = 40,
	width = 7,
	time = 0.3,
	status = "knockback",
	knock = 14,
	pts = 11,
	mods = {
		{ name = "Freight Train", mul = { range = 1.3 } },
		{ name = "Bowling Ball", add = { knock = 10 } },
	},
	cap = { name = "Wall Breaker", set = { stunOnWall = 1.5 } },
})
add(21, "Brace", {
	set = "Titan",
	slot = "skill",
	name = "Brace",
	shape = "buff",
	coeff = 0,
	cd = 14,
	buff = "mitigation",
	value = 0.5,
	duration = 4.5,
	taunt = 25,
	pts = 10,
	mods = {
		{ name = "Long Brace", add = { duration = 1.5 } },
		{ name = "Loud Taunt", mul = { taunt = 1.4 } },
	},
	cap = { name = "Thorns", set = { reflect = 0.3 } },
})
add(22, "Haymaker", {
	-- (no charge since 2026-11-21: the Morph path's Tendril Grab took a charge-up slot, so the count stays inside the
	-- spec's "about 24"; the Brawler keeps Ground Slam's, its spec example)
	set = "Titan",
	slot = "skill",
	name = "Haymaker",
	shape = "arc",
	cast = 1,
	coeff = 3.6,
	cd = 12,
	range = 10,
	cone = 60,
	maxTargets = 1,
	status = "knockback",
	knock = 24,
	structDmg = 1200,
	pts = 14,
	mods = {
		{ name = "Quick Wind", mul = { cast = 0.6 } },
		{ name = "Sweeping Blow", set = { maxTargets = 4 } },
	},
	cap = { name = "Sky Launcher", set = { status = "knockup", statusDur = 1.4 } },
})
add(23, "RallyRoar", {
	set = "Titan",
	slot = "skill",
	name = "Rally Roar",
	shape = "buff",
	coeff = 0,
	cd = 24,
	buff = "power",
	value = 0.10,
	duration = 8,
	allies = true,
	radius = 30,
	pts = 10,
	mods = { { name = "Battle Cry", add = { value = 0.05 } }, { name = "Long Roar", add = { duration = 4 } } },
	cap = { name = "Second Breath", set = { heal = 0.1 } },
})
add(24, "MeteorLeap", {
	set = "Titan",
	slot = "super",
	name = "Meteor Leap",
	shape = "leap",
	coeff = 5.2,
	cd = 90,
	range = 100,
	radius = 22,
	status = "knockup",
	statusDur = 1,
	structDmg = 3000,
	time = 1.1,
	pts = 20,
	mods = { { name = "Far Leap", mul = { range = 1.3 } }, { name = "Quick Charge", mul = { cd = 0.85 } } },
	cap = { name = "Molten Crater", set = { fieldCoeff = 0.4, fieldDur = 3 } },
})

---------------------------------------------------------------------------
-- Space (id Pulse, shown as Space since 2026-11-21; was Gravity; nate: "For mystic we can go dark, time, space,
-- reality, soul." and "Spirit abilites are kinda lame", the "Mix" pick: rework the weak paths). The hero bends
-- space itself, not weight: star-field shards, a blink that folds the distance and strikes, a pair of portals heroes
-- step through (robot shots that fly into one come out of the other at the nearest robot), a wormhole that drags
-- everything in and spits it out, a pocket dimension that swallows one robot and drops it out of the sky, a rift
-- that bursts out round the hero, Zero Point's weightless drift (kept from Gravity: it floats the robots round you),
-- and Black Rift, a tear in space that rips up the street and the buildings round it. Ids, numbers and the charge-up
-- stay (saves, gear, combos and loadouts keep theirs). Server-run (CombatService, PortalService, Shared.PortalRules);
-- every move has its own look (Config.Fx.paths.Pulse, Config.FxMoves, Fx.RiftFx). New row fields:
--   portal       the cast opens two portals for `duration` s: one at the hero's feet, one where the aim lands;
--                heroes (you and allies) stepping into one come out of the other (PortalService, portalRadius)
--   redirect     robot shots that fly into a portal come out of the other at the nearest robot within
--                redirectRange, each a hit of `redirect` (at most redirectMax a cast)
--   pocketLift   a "float" hit lifts the robot this many float heights: swallowed into a pocket of space high
--                over the street, then dropped (endCoeff) with a crash that cracks the ground (endRadius: a burst)
-- (tickStruct: the rift tears at the buildings every tick, like Siege Mode)
---------------------------------------------------------------------------
add(25, "PushWave", {
	set = "Pulse",
	slot = "basic",
	name = "Star Shards",
	shape = "cone",
	-- a fan of star-field shards (was Push Wave): little splinters of night sky with stars inside
	coeff = 0.5,
	cd = 0.5,
	range = 32,
	cone = 30,
	pts = 0,
})
add(26, "Pull", {
	set = "Pulse",
	slot = "skill",
	name = "Fold Strike",
	shape = "dash",
	-- space folds: the hero is simply there, the distance creased away, and every robot along the fold is struck
	coeff = 1.3,
	cd = 8,
	range = 32,
	width = 6,
	time = 0.03,
	status = "stun",
	statusDur = 0.5,
	pts = 10,
	mods = {
		{ name = "Long Fold", mul = { range = 1.35 } },
		{ name = "Second Fold", set = { recast = true } },
	},
	-- the crease snaps back where the hero stood
	cap = { name = "Crease", set = { dropCoeff = 1.0, dropRadius = 10, dropDelay = 0.25 } },
})
add(27, "Float", {
	set = "Pulse",
	slot = "skill",
	name = "Portal Gate",
	shape = "place",
	-- two portals: one at the hero's feet, one where the aim lands. Walk, run or fly into one and come out of the
	-- other (you and your allies, PortalService); robot shots that fly in come back out of the far one at a robot
	coeff = 0,
	cd = 14,
	range = 60,
	radius = 0,
	portal = true,
	portalRadius = 4,
	duration = 8,
	redirect = 0.5,
	redirectRange = 40,
	redirectMax = 6,
	pts = 10,
	mods = {
		{ name = "Far Gate", mul = { range = 1.4 } },
		{ name = "Long Gate", add = { duration = 4 } },
	},
	cap = { name = "Star Slingshot", set = { redirect = 1.0, redirectMax = 10 } },
})
add(28, "GravityWell", {
	set = "Pulse",
	slot = "skill",
	name = "Wormhole",
	shape = "field",
	at = "aim",
	-- a wormhole opens at the aim and drags everything round it in (robots, and street things through the throw
	-- kit's float look on devices)
	coeff = 0.3, -- per tick (0.4 per second)
	cd = 14,
	range = 50,
	radius = 16,
	duration = 2.5,
	tick = 0.5,
	status = "pull",
	pts = 13,
	mods = {
		{ name = "Deep Wormhole", mul = { radius = 1.3 } },
		{ name = "Long Wormhole", add = { duration = 1.5 } },
	},
	-- it closes and spits what it swallowed out the far side, high
	cap = { name = "Spit Out", set = { endCoeff = 1.5, endStatus = "knockup", endStatusDur = 1 } },
})
add(29, "Repulse", {
	charge = CHARGE, -- H2 charge-up power (Space keeps Gravity's: the charge-up count stays put)
	set = "Pulse",
	slot = "skill",
	name = "Rift Burst",
	shape = "nova",
	-- space cracks open round the hero like glass and bursts outward: robots are thrown, the street splits
	coeff = 1.5,
	cd = 9,
	radius = 14,
	status = "knockback",
	knock = 18,
	structDmg = 1400,
	pts = 11,
	mods = {
		{ name = "Wide Rift", mul = { radius = 1.3 } },
		{ name = "Hard Rift", add = { knock = 10 } },
	},
	cap = { name = "Aftershock", set = { echo = 0.3 } },
})
add(30, "Weightless", {
	travel = true,
	zeroG = true, -- the hero lets go of the world and drifts in a vacuum (flight for anyone)
	-- nate's playtest 2026-11-21 ("Whats the point of weightless if i have flight?"): the robots round the hero float
	-- helpless too for `floatFoes` s (the "float" status: lifted, no attacks; juggled by hits). Kept from Gravity
	-- (the rework, 2026-11-21) as Space's travel power: what made Gravity fun.
	floatFoes = 2.5,
	set = "Pulse",
	slot = "skill",
	name = "Zero Point",
	shape = "buff",
	coeff = 0,
	cd = 20,
	buff = "speed",
	value = 0.30,
	duration = 6,
	allies = true,
	radius = 20,
	pts = 9,
	mods = { { name = "Drift", add = { value = 0.1 } }, { name = "Long Drift", add = { duration = 3 } } },
	cap = { name = "Vacuum", set = { staminaFree = true } },
})
add(31, "Crush", {
	-- (no charge since 2026-11-21: the Time path's Rust of Ages took the Mystic's charge-up slot, so the count stays
	-- inside the spec's "about 24" and Space keeps Rift Burst's)
	set = "Pulse",
	slot = "skill",
	name = "Pocket Dimension",
	shape = "bolt",
	-- a pocket of space opens round one robot and swallows it: it hangs helpless high over the street, then the
	-- pocket spits it out and it crashes down (the drop's endCoeff and a crack in the ground)
	cast = 0.5,
	coeff = 0.6,
	cd = 12,
	range = 45,
	radius = 4,
	status = "float",
	statusDur = 2.5,
	pvpCC = 1,
	pocketLift = 9,
	knockKind = "field", -- held, never shoved (the pocket takes it)
	endCoeff = 1.9,
	structDmg = 900,
	pts = 14,
	mods = {
		{ name = "Deep Pocket", add = { statusDur = 1 } },
		{ name = "Hard Landing", add = { endCoeff = 0.5 } },
	},
	cap = { name = "Pocket Collapse", set = { endRadius = 10 } },
})
add(32, "Singularity", {
	set = "Pulse",
	slot = "super",
	name = "Black Rift",
	shape = "field",
	at = "aim",
	-- the Space super (nate 2026-11-21: supers "crazy damage and destruction"): space tears open at the aim. The rift
	-- drags robots in, rips the street and the buildings round it every tick (tickStruct) and collapses with a burst
	-- that wrecks the block (structAtEnd: structDmg x superStructMult). x superMult at every rank.
	coeff = 0.15, -- per tick; the burst is endCoeff
	cd = 100,
	range = 60,
	radius = 35,
	duration = 3,
	tick = 0.5,
	status = "pull",
	endCoeff = 4.6,
	tickStruct = 900,
	structDmg = 4500,
	structAtEnd = true,
	pts = 20,
	mods = {
		{ name = "Event Horizon", mul = { radius = 1.2 } },
		{ name = "Quick Charge", mul = { cd = 0.85 } },
	},
	cap = { name = "Big Bang", set = { endStatus = "stun", endStatusDur = 1.5 } },
})

---------------------------------------------------------------------------
-- Blade (level 18, added 2026-11-16): energy sword dashes, combos and slash waves (the anime side; all
-- original moves, nothing named or shaped after a real show)
---------------------------------------------------------------------------
add(33, "BladeSlash", {
	set = "Blade",
	slot = "basic",
	name = "Blade Slash",
	shape = "arc",
	coeff = 0.65,
	hits = { 0.65, 0.65, 1.0 },
	cd = 0.5,
	range = 11,
	cone = 120,
	pts = 0,
})
add(34, "FlashStep", {
	travel = true,
	set = "Blade",
	slot = "skill",
	name = "Flash Step",
	shape = "dash",
	coeff = 1.4,
	cd = 8,
	range = 35,
	width = 6,
	time = 0.1,
	pts = 11,
	mods = { { name = "Far Step", mul = { range = 1.3 } }, { name = "Afterimage", set = { echo = 0.5 } } },
	cap = { name = "Twin Step", set = { recast = true } },
})
add(35, "CrescentWave", {
	charge = CHARGE, -- H2 charge-up power
	set = "Blade",
	slot = "skill",
	name = "Crescent Wave",
	shape = "line",
	coeff = 1.3,
	cd = 7,
	range = 50,
	width = 8,
	pts = 11,
	mods = { { name = "Long Wave", mul = { range = 1.3 } }, { name = "Wide Wave", mul = { width = 1.5 } } },
	cap = { name = "Cross Wave", set = { twin = true } },
})
add(36, "RisingBlade", {
	-- (Crescent Wave keeps the Swordsman's charge-up; Rising Blade gave its charge to Magnetism's Repel Wave,
	-- 2026-11-21, so the count stays in range)
	set = "Blade",
	slot = "skill",
	name = "Rising Blade",
	shape = "arc",
	coeff = 1.5,
	cd = 9,
	range = 10,
	cone = 90,
	status = "knockup",
	statusDur = 0.8,
	pts = 12,
	mods = { { name = "High Rise", add = { statusDur = 0.4 } }, { name = "Wide Rise", mul = { cone = 1.5 } } },
	cap = { name = "Sky Cut", set = { followUp = 1.0 } },
})
add(37, "ThousandCuts", {
	set = "Blade",
	slot = "skill",
	name = "Thousand Cuts",
	shape = "arc",
	maxTargets = 1,
	coeff = 0.45,
	channel = 8, -- ticks (1.2 s flurry on the locked target)
	cd = 12,
	range = 10,
	cone = 90,
	tick = 0.15,
	pts = 14,
	mods = {
		{ name = "Ten Cuts", add = { channel = 2 } },
		{ name = "Sweeping Cuts", set = { maxTargets = 3 } },
	},
	cap = { name = "Final Cut", set = { endCoeff = 1.2 } },
})
add(38, "ParryStance", {
	set = "Blade",
	slot = "skill",
	name = "Parry Stance",
	shape = "buff",
	coeff = 2.0,
	cd = 14,
	buff = "parry",
	value = 1,
	duration = 1,
	pts = 10,
	mods = {
		{ name = "Patient Guard", add = { duration = 0.5 } },
		{ name = "Sharp Riposte", mul = { coeff = 1.3 } },
	},
	cap = { name = "Perfect Guard", set = { refund = 0.5 } },
})
add(39, "BladeStorm", {
	set = "Blade",
	slot = "skill",
	name = "Steel Tempest",
	shape = "field",
	at = "self",
	coeff = 0.35,
	cd = 16,
	radius = 10,
	duration = 4,
	tick = 0.33,
	pts = 12,
	mods = {
		{ name = "Wide Storm", mul = { radius = 1.3 } },
		{ name = "Long Storm", add = { duration = 2 } },
	},
	cap = { name = "Cutting Wind", set = { status = "slow", slow = 0.7, statusDur = 0.5 } },
})
add(40, "HeavenSplitter", {
	set = "Blade",
	slot = "super",
	name = "Heaven Splitter",
	shape = "line",
	cast = 0.6,
	coeff = 4.8,
	cd = 95,
	range = 80,
	width = 14,
	structDmg = 3000,
	pts = 20,
	mods = { { name = "Long Split", mul = { range = 1.25 } }, { name = "Quick Charge", mul = { cd = 0.85 } } },
	cap = { name = "Second Cut", set = { echo = 0.6 } },
})

-- The 12 new paths (nate, 2026-11-16: "lets do all of them"). Same shape as the launch sets: a basic, 6
-- skills (one marked `travel`, the path's travel power) and a super. New keys used below:
--   ride (shape)  a travel power: the hero rides at up to `speed` for `duration`; `ride` = "air" (free flight),
--                 "surf" (along streets, walls and water) or "rail" (a straight grind along the aim);
--                 `trail` coeff hurts what the ride passes
--   launch (shape) the hero springs `up` studs and `forward`; `recasts` = extra uses before the cooldown
--   place (shape) a point on the ground along the aim (decoys)
--   summon        the look of a field that strikes the nearest robot (`single`): turret, drone, clones...
--   form, scale   a transformation while the buff lasts; `extra` = more buffs { kind, value }
--   delay         the hit robot bursts `delay` s later for `delayCoeff` around it (`delayRadius`)
--   hf*           an area that ticks around the hit robot and follows it (Override), leaving it out
--   link, share   chained robots share `share` of the damage any one of them takes for `link` s
--   decoy         a fake hero the robots chase for `decoy` s (`decoyAt` = "origin" leaves it where you were)
--   drop*         a burst `dropDelay` s later where the cast landed (or where the hero stood)
--   allyBuff      heroes inside a field get this buff (`allyBuffValue`) each tick; allyHeal heals them
--   selfBuff      the cast also buffs the hero (`selfValue`, `selfDur`); "hidden" makes robots lose you
--   curve         a bolt that ignores cover; through: a dash that breaks the buildings it passes
-- All moves are original (genre ideas only, nothing named or shaped after a real show).

---------------------------------------------------------------------------
-- Fire (Elemental): flame and heat
---------------------------------------------------------------------------
add(41, "FlareShot", {
	set = "Fire",
	slot = "basic",
	name = "Flare Shot",
	shape = "bolt",
	coeff = 0.6,
	cd = 0.5,
	range = 45,
	radius = 3,
	pts = 0,
})
add(42, "FlameJets", {
	set = "Fire",
	slot = "skill",
	name = "Flame Jets",
	shape = "ride",
	travel = true,
	ride = "air",
	coeff = 0,
	speed = 100,
	duration = 4,
	cd = 10,
	trail = 0.25,
	trailRadius = 6,
	tick = 0.5,
	pts = 9,
	mods = { { name = "Long Burn", add = { duration = 2 } }, { name = "Hot Jets", mul = { speed = 1.2 } } },
	cap = { name = "Afterburner", set = { trail = 0.5, trailRadius = 9 } },
})
add(43, "FireWhip", {
	charge = CHARGE, -- H2 charge-up power
	set = "Fire",
	slot = "skill",
	name = "Fire Whip",
	shape = "bolt",
	coeff = 1.2,
	cd = 7,
	range = 30,
	radius = 4,
	status = "pull",
	pts = 11,
	mods = {
		{ name = "Long Lash", mul = { range = 1.3 } },
		{ name = "Snap Lash", set = { status2 = "stun", status2Dur = 0.6 } },
	},
	cap = { name = "Double Lash", set = { targets = 2 } },
})
add(44, "EmberRing", {
	set = "Fire",
	slot = "skill",
	name = "Ember Ring",
	shape = "field",
	at = "here",
	coeff = 0.3,
	cd = 12,
	radius = 14,
	duration = 5,
	tick = 0.5,
	pts = 12,
	mods = { { name = "Wide Ring", mul = { radius = 1.3 } }, { name = "Long Ring", add = { duration = 2 } } },
	cap = { name = "Firewall", set = { status = "slow", slow = 0.6, statusDur = 0.6 } },
})
add(45, "Flashpoint", {
	set = "Fire",
	slot = "skill",
	name = "Flashpoint",
	shape = "bolt",
	coeff = 0.52,
	cd = 10,
	range = 45,
	radius = 3.5,
	delay = 3,
	delayCoeff = 2.2,
	delayRadius = 12,
	pts = 13,
	mods = {
		{ name = "Short Fuse", set = { delay = 1.5 } },
		{ name = "Big Blast", mul = { delayRadius = 1.4 } },
	},
	cap = { name = "Chain Reaction", set = { delayStatus = "stun", delayStatusDur = 1 } },
})
add(46, "HeatHaze", {
	set = "Fire",
	slot = "skill",
	name = "Heat Haze",
	shape = "field",
	at = "self",
	coeff = 0.15,
	cd = 16,
	radius = 10,
	duration = 6,
	tick = 0.5,
	buff = "resist",
	value = 0.4,
	pts = 10,
	mods = { { name = "Thick Haze", add = { value = 0.1 } }, { name = "Long Haze", add = { duration = 2 } } },
	cap = { name = "Shared Haze", set = { allies = true } },
})
add(47, "PhoenixDive", {
	set = "Fire",
	slot = "skill",
	name = "Phoenix Dive",
	shape = "leap",
	coeff = 1.8,
	cd = 10,
	range = 60,
	radius = 14,
	time = 0.8,
	status = "knockback",
	knock = 12,
	structDmg = 800,
	pts = 13,
	mods = { { name = "Far Dive", mul = { range = 1.3 } }, { name = "Wide Blast", mul = { radius = 1.25 } } },
	cap = { name = "Ashes", set = { fieldCoeff = 0.3, fieldDur = 3 } },
})
add(48, "Sunfall", {
	set = "Fire",
	slot = "super",
	name = "Sunfall",
	shape = "field",
	at = "aim",
	coeff = 0.45,
	cd = 95,
	range = 60,
	radius = 26,
	duration = 6,
	tick = 0.5,
	endCoeff = 2.5,
	pts = 20,
	mods = { { name = "Big Sun", mul = { radius = 1.2 } }, { name = "Quick Charge", mul = { cd = 0.85 } } },
	cap = { name = "Supernova", set = { endStatus = "stun", endStatusDur = 1.5 } },
})

---------------------------------------------------------------------------
-- Earth (Elemental): stone, sand, mud and plants
---------------------------------------------------------------------------
add(49, "PebbleBarrage", {
	set = "Earth",
	slot = "basic",
	name = "Pebble Barrage",
	shape = "bolt",
	coeff = 0.6,
	cd = 0.5,
	range = 40,
	radius = 3.5,
	pts = 0,
})
add(50, "RockRide", {
	set = "Earth",
	slot = "skill",
	name = "Rock Ride",
	shape = "ride",
	travel = true,
	ride = "air",
	coeff = 0.8,
	radius = 10,
	speed = 95,
	duration = 5,
	cd = 12,
	pts = 9,
	mods = { { name = "Long Ride", add = { duration = 2 } }, { name = "Fast Slab", mul = { speed = 1.2 } } },
	cap = { name = "Rockfall", set = { trail = 0.4, trailRadius = 8 } },
})
add(51, "StonePillar", {
	set = "Earth",
	slot = "skill",
	name = "Stone Pillar",
	shape = "launch",
	coeff = 1.4,
	cd = 9,
	up = 55,
	forward = 0,
	radius = 10,
	time = 0.5,
	status = "knockup",
	statusDur = 1,
	pts = 11,
	mods = { { name = "High Pillar", mul = { up = 1.3 } }, { name = "Wide Pillar", mul = { radius = 1.3 } } },
	cap = { name = "Stone Shell", set = { selfShield = 0.1 } },
})
add(52, "Quicksand", {
	set = "Earth",
	slot = "skill",
	name = "Quicksand",
	shape = "field",
	at = "aim",
	coeff = 0.15,
	cd = 13,
	range = 45,
	radius = 14,
	duration = 4,
	tick = 0.5,
	status = "root",
	pts = 12,
	mods = { { name = "Wide Pit", mul = { radius = 1.3 } }, { name = "Deep Pit", add = { duration = 2 } } },
	cap = { name = "Swallow", set = { endCoeff = 1.5 } },
})
add(53, "MudWave", {
	charge = CHARGE, -- H2 charge-up power
	set = "Earth",
	slot = "skill",
	name = "Mud Wave",
	shape = "line",
	ground = true,
	coeff = 1.3,
	cd = 8,
	range = 50,
	width = 12,
	status = "knockback",
	knock = 12,
	pts = 11,
	mods = {
		{ name = "Long Wave", mul = { range = 1.3 } },
		{ name = "Sticky Mud", set = { status2 = "slow", status2Dur = 2, slow = 0.6 } },
	},
	cap = { name = "Twin Wave", set = { twin = true } },
})
add(54, "VineSnare", {
	set = "Earth",
	slot = "skill",
	name = "Vine Snare",
	shape = "field",
	at = "aim",
	coeff = 0.4,
	cd = 12,
	range = 45,
	radius = 16,
	duration = 1.5,
	tick = 0.5,
	status = "pull",
	endStatus = "root",
	endStatusDur = 1.5,
	pts = 12,
	mods = {
		{ name = "Long Vines", mul = { radius = 1.3 } },
		{ name = "Thorny Vines", mul = { coeff = 1.5 } },
	},
	cap = { name = "Bramble", set = { endCoeff = 1.2 } },
})
add(55, "Sandstorm", {
	set = "Earth",
	slot = "skill",
	name = "Sandstorm",
	shape = "field",
	at = "aim",
	coeff = 0.1,
	cd = 18,
	range = 40,
	radius = 18,
	duration = 5,
	tick = 0.5,
	status = "blind",
	statusDur = 1,
	allyBuff = "hidden",
	pts = 10,
	mods = { { name = "Big Storm", mul = { radius = 1.3 } }, { name = "Long Storm", add = { duration = 2 } } },
	cap = { name = "Scouring Sand", mul = { coeff = 3 } },
})
add(56, "Overgrowth", {
	set = "Earth",
	slot = "super",
	name = "Overgrowth",
	shape = "field",
	at = "aim",
	coeff = 0.35,
	cd = 95,
	range = 55,
	radius = 24,
	duration = 5,
	tick = 0.5,
	status = "root",
	endCoeff = 3.0,
	pts = 20,
	mods = { { name = "Wide Roots", mul = { radius = 1.2 } }, { name = "Quick Charge", mul = { cd = 0.85 } } },
	cap = { name = "Thorn Crown", set = { endStatus = "stun", endStatusDur = 1.5 } },
})

---------------------------------------------------------------------------
-- Tide (Elemental): water; stronger in the sea (The Deep)
---------------------------------------------------------------------------
add(57, "WaterJet", {
	set = "Tide",
	slot = "basic",
	name = "Water Jet",
	shape = "bolt",
	coeff = 0.58,
	cd = 0.5,
	range = 45,
	radius = 3,
	status = "knockback",
	knock = 3,
	pts = 0,
})
add(58, "WaveSurf", {
	set = "Tide",
	slot = "skill",
	name = "Wave Surf",
	shape = "ride",
	travel = true,
	ride = "surf",
	coeff = 0,
	speed = 110,
	duration = 4,
	cd = 10,
	trail = 0.35,
	trailRadius = 8,
	trailStatus = "slow",
	slow = 0.7,
	tick = 0.5,
	pts = 9,
	mods = { { name = "Long Wave", add = { duration = 2 } }, { name = "Fast Wave", mul = { speed = 1.2 } } },
	cap = { name = "Undertow", set = { trail = 0.4 } },
})
add(59, "BubblePrison", {
	set = "Tide",
	slot = "skill",
	name = "Bubble Prison",
	shape = "bolt",
	coeff = 0.8,
	cd = 12,
	range = 40,
	radius = 4,
	status = "float",
	statusDur = 3,
	pts = 11,
	mods = {
		{ name = "Long Bubble", add = { statusDur = 1.5 } },
		{ name = "Twin Bubble", set = { targets = 2 } },
	},
	cap = { name = "Pop", set = { endCoeff = 1.5 } },
})
add(60, "Riptide", {
	set = "Tide",
	slot = "skill",
	name = "Riptide",
	shape = "field",
	at = "aim",
	coeff = 0.55,
	cd = 14,
	range = 45,
	radius = 16,
	duration = 4,
	tick = 0.5,
	status = "pull",
	pts = 12,
	mods = {
		{ name = "Wide Pool", mul = { radius = 1.3 } },
		{ name = "Long Pool", add = { duration = 1.5 } },
	},
	cap = { name = "Maelstrom", set = { endCoeff = 1.5 } },
})
add(61, "Geyser", {
	charge = CHARGE, -- H2 charge-up power
	set = "Tide",
	slot = "skill",
	name = "Geyser",
	shape = "bolt",
	coeff = 2.0,
	cd = 9,
	range = 45,
	radius = 4,
	status = "knockup",
	statusDur = 1.2,
	pts = 11,
	mods = {
		{ name = "Twin Geyser", set = { targets = 2 } },
		{ name = "High Geyser", add = { statusDur = 0.6 } },
	},
	cap = { name = "Spray", set = { splash = 0.5, radius = 10 } },
})
add(62, "HealingRain", {
	set = "Tide",
	slot = "skill",
	name = "Healing Rain",
	shape = "field",
	at = "aim",
	coeff = 0,
	cd = 18,
	range = 40,
	radius = 18,
	duration = 5,
	tick = 1,
	allyHeal = 0.04,
	pts = 11,
	mods = {
		{ name = "Wide Rain", mul = { radius = 1.3 } },
		{ name = "Heavy Rain", add = { allyHeal = 0.02 } },
	},
	cap = { name = "Stinging Rain", set = { coeff = 0.15 } },
})
add(63, "TideMirror", {
	set = "Tide",
	slot = "skill",
	name = "Tide Mirror",
	shape = "buff",
	coeff = 0,
	cd = 16,
	buff = "speed",
	value = 0.2,
	duration = 3,
	decoy = 5,
	decoyAt = "origin",
	decoyRadius = 40,
	pts = 10,
	mods = {
		{ name = "Long Mirror", add = { decoy = 2 } },
		{ name = "Wide Lure", mul = { decoyRadius = 1.4 } },
	},
	cap = { name = "Mirror Skin", set = { selfShield = 0.1 } },
})
add(64, "Tsunami", {
	set = "Tide",
	slot = "super",
	name = "Tsunami",
	shape = "line",
	ground = true,
	cast = 0.5,
	coeff = 4.8,
	cd = 95,
	range = 90,
	width = 24,
	status = "knockback",
	knock = 25,
	structDmg = 3000,
	pts = 20,
	mods = { { name = "Long Wave", mul = { range = 1.25 } }, { name = "Quick Charge", mul = { cd = 0.85 } } },
	cap = { name = "Second Wave", set = { echo = 0.6 } },
})

---------------------------------------------------------------------------
-- Marksman (id Gunslinger, shown as Marksman since 2026-11-21; was Gunslinger). nate: "For rogue maybe we go
-- trickster, marksman, engineer." and "I think rogue class needs to have conjured up weapons." (the "Mix" pick).
-- Precision with conjured energy guns: a long rifle summoned out of light (Fx.ConjureFx: a summon flash, hard-light
-- panels, a fade when dismissed; never a real gun), a grapple line to reposition, bank shots off robot plating, a
-- charged pierce shot through a whole line of robots (and the wall behind them), a smoke-and-scope moment, a flare
-- roll, a weak spot that makes every hit on one robot a critical one, and Railbreaker, a giant railgun shot that
-- tears a trench down the street. Ids, numbers and the charge-ups stay (saves, gear, combos and loadouts keep theirs).
-- New row fields:
--   weakSpot     the hit robot shows its weak spot for this many s: every hit the caster lands on it is a critical
--                hit, weakBonus harder on top (Shared.RogueRules.weakMult; never in PvP)
--   trench       a line super breaks the street and buildings at this many points along its length (radius
--                trenchRadius), so the shot leaves a trench, not a dot
---------------------------------------------------------------------------
add(65, "TwinPistols", {
	set = "Gunslinger",
	slot = "basic",
	name = "Light Rifle",
	shape = "bolt",
	-- a long rifle conjured out of light, fired from the shoulder (was Twin Pistols)
	coeff = 0.55,
	cd = 0.5,
	range = 60,
	radius = 2.5,
	pts = 0,
})
add(66, "RecoilJump", {
	set = "Gunslinger",
	slot = "skill",
	name = "Grapple Shot",
	shape = "launch",
	travel = true,
	-- a conjured grapple bolt fired up at a ledge: the light line reels the hero up and forward (was Recoil Jump)
	coeff = 0.6,
	cd = 6,
	up = 45,
	forward = 46,
	radius = 8,
	time = 0.5,
	recasts = 1,
	pts = 9,
	mods = { { name = "High Anchor", mul = { up = 1.25 } }, { name = "Long Line", mul = { forward = 1.3 } } },
	cap = { name = "Double Grapple", set = { recasts = 2 } },
})
add(67, "Ricochet", {
	-- (no charge since 2026-11-21: the Mimic path's Blade Arms took a charge-up slot, so the count stays inside the
	-- spec's "about 24"; the Marksman keeps Trick Shot's, a spec example)
	set = "Gunslinger",
	slot = "skill",
	name = "Bank Shot",
	shape = "chain",
	-- one round of light that banks off robot plating from one to the next, a bright angle line at every bounce
	coeff = 1.0,
	cd = 7,
	range = 55,
	cone = 25,
	targets = 4,
	jump = 22,
	pts = 12,
	mods = { { name = "Six Banks", add = { targets = 2 } }, { name = "Hot Round", mul = { coeff = 1.2 } } },
	cap = { name = "Stunning Bank", set = { status = "stun", statusDur = 0.5 } },
})
add(68, "TrickShot", {
	charge = CHARGE, -- H2 charge-up power (kept from Gunslinger; a spec example)
	set = "Gunslinger",
	slot = "skill",
	name = "Pierce Shot",
	shape = "line",
	-- hold to charge the conjured rifle, then one lance of light goes through every robot in a line and punches
	-- into the wall at the end (was Trick Shot)
	cast = 0.3,
	coeff = 2.0,
	cd = 9,
	range = 80,
	width = 4,
	pierce = true, -- the line goes on through walls (CastPlan), breaking them on the way
	through = true,
	structDmg = 1200,
	pts = 12,
	mods = {
		{ name = "Long Barrel", mul = { range = 1.25 } },
		{ name = "Quick Scope", set = { cast = 0.1 } },
	},
	cap = { name = "Twin Lance", set = { twin = true } },
})
add(69, "BulletTime", {
	set = "Gunslinger",
	slot = "skill",
	name = "Smoke and Scope",
	shape = "field",
	at = "self",
	-- a smoke ring bursts round the hero (robots inside lose sight) while a scope lens snaps over the eye: shots
	-- come faster for the moment (was Bullet Time)
	coeff = 0,
	cd = 18,
	radius = 18,
	duration = 3,
	tick = 0.5,
	status = "blind",
	statusDur = 0.8,
	buff = "attackSpeed",
	value = 0.3,
	pts = 11,
	mods = {
		{ name = "Thick Smoke", add = { duration = 1.5 } },
		{ name = "Wide Smoke", mul = { radius = 1.3 } },
	},
	cap = { name = "Steady Scope", add = { value = 0.3 } },
})
add(70, "GrenadeRoll", {
	set = "Gunslinger",
	slot = "skill",
	name = "Flare Roll",
	shape = "dash",
	-- a combat roll; a conjured flare charge is left spinning where the hero was and bursts a second later
	-- (was Grenade Roll)
	coeff = 0,
	cd = 8,
	range = 18,
	width = 4,
	time = 0.25,
	dropCoeff = 1.8,
	dropRadius = 12,
	dropDelay = 1,
	structDmg = 900, -- the flare's burst breaks walls and the street (every damaging move breaks buildings)
	selfBuff = "resist",
	selfValue = 1,
	selfDur = 0.4,
	pts = 11,
	mods = {
		{ name = "Long Roll", mul = { range = 1.4 } },
		{ name = "Big Flare", mul = { dropRadius = 1.3 } },
	},
	cap = { name = "Cluster Flares", mul = { dropCoeff = 1.5 } },
})
add(71, "DeadeyeMark", {
	set = "Gunslinger",
	slot = "skill",
	name = "Weak Spot",
	shape = "bolt",
	-- a spotting round: a glowing target ring locks onto the robot's weak spot; every hit you land on it while it
	-- shows is critical (was Deadeye Mark, a buff)
	coeff = 0.4,
	cd = 12,
	range = 70,
	radius = 3,
	weakSpot = 6,
	weakBonus = 0.25,
	pts = 10,
	mods = {
		{ name = "Long Spot", add = { weakSpot = 3 } },
		{ name = "Deep Spot", add = { weakBonus = 0.15 } },
	},
	cap = { name = "Pinned", set = { status = "slow", slow = 0.6, statusDur = 3 } },
})
add(72, "HighNoon", {
	set = "Gunslinger",
	slot = "super",
	name = "Railbreaker",
	shape = "line",
	ground = true,
	-- the Marksman super (nate 2026-11-21: supers "crazy damage and destruction"): a giant railgun of hard light
	-- builds over the shoulder, charges, and one shot tears a trench down the street: every robot along it is
	-- thrown up, the ground and the buildings on the line break (trench). x superMult at every rank.
	cast = 1.0,
	coeff = 5.0,
	cd = 90,
	range = 120,
	width = 10,
	status = "knockup",
	statusDur = 1,
	pierce = true, -- the line goes on through walls (CastPlan), breaking them on the way
	through = true,
	trench = 6,
	trenchRadius = 12,
	structDmg = 4500,
	pts = 20,
	mods = { { name = "Wide Rail", mul = { width = 1.3 } }, { name = "Quick Charge", mul = { cd = 0.85 } } },
	cap = { name = "Second Rail", set = { echo = 0.5 } },
})

---------------------------------------------------------------------------
-- Engineer (id Gadgeteer, shown as Engineer since 2026-11-21; was Gadgeteer; the same "Mix" pick). Conjured
-- hard-light constructs: every gadget is built out of glowing panels that click together and fade away when it is
-- done (Fx.ConjureFx), never a real machine. A rivet driver, a light bridge to ride, a sentry, a hook-shot, a
-- piston fist built round the arm, a drone buddy, a shield dome and the Lightforge Mech super. Ids, numbers and the
-- charge-up stay. Server-run constructs (the sentry and the drone, and the Trickster's mirrors and card trap) are
-- budgeted per hero and per server (Config.Combat.rogue, Shared.RogueRules.evictConstruct). New row fields:
--   construct    a field that is a construct (counts against the hero's and the server's construct caps)
--   domeDur      Shield Dome: how long its hard-light dome stands on devices (the shields last 4 s)
---------------------------------------------------------------------------
add(73, "WristBlaster", {
	set = "Gadgeteer",
	slot = "basic",
	name = "Rivet Driver",
	shape = "bolt",
	-- a hard-light rivet gun builds over the forearm and drives glowing rivets (was Wrist Blaster)
	coeff = 0.62,
	cd = 0.5,
	range = 45,
	radius = 3,
	pts = 0,
})
add(74, "Hoverboard", {
	set = "Gadgeteer",
	slot = "skill",
	name = "Light Bridge",
	shape = "ride",
	travel = true,
	ride = "surf",
	-- hard-light panels click into place under the feet and ahead of them: the hero skates a bridge it builds as it
	-- goes, the panels behind fading out (was Hoverboard)
	coeff = 0,
	speed = 105,
	duration = 6,
	cd = 12,
	pts = 9,
	mods = {
		{ name = "Long Bridge", add = { duration = 3 } },
		{ name = "Fast Rails", mul = { speed = 1.2 } },
	},
	cap = { name = "Shock Rails", set = { trail = 0.3, trailRadius = 6, trailStatus = "slow", slow = 0.6 } },
})
add(75, "TurretDrop", {
	set = "Gadgeteer",
	slot = "skill",
	name = "Sentry Construct",
	shape = "field",
	at = "here",
	summon = "sentry",
	construct = true,
	single = true,
	-- a hard-light sentry assembles panel by panel where the hero stands and fires at the nearest robot
	-- (was Turret Drop)
	coeff = 0.3,
	cd = 16,
	radius = 35,
	duration = 10,
	tick = 0.5,
	pts = 12,
	mods = {
		{ name = "Long Charge", add = { duration = 4 } },
		{ name = "Twin Emitter", mul = { coeff = 1.3 } },
	},
	cap = { name = "Slowing Bolts", set = { status = "slow", slow = 0.7, statusDur = 0.6 } },
})
add(76, "GrappleYank", {
	charge = CHARGE, -- H2 charge-up power (kept from Gadgeteer)
	set = "Gadgeteer",
	slot = "skill",
	name = "Hook-Shot",
	shape = "bolt",
	-- a hard-light claw fires out on a cable of light, bites and reels the robot in (was Grapple Yank)
	coeff = 1.1,
	cd = 8,
	range = 50,
	radius = 4,
	status = "pull",
	pts = 10,
	mods = {
		{ name = "Long Cable", mul = { range = 1.3 } },
		{ name = "Stun Hook", set = { status2 = "stun", status2Dur = 0.8 } },
	},
	cap = { name = "Reel Slam", mul = { coeff = 2 } },
})
add(77, "ShockMines", {
	set = "Gadgeteer",
	slot = "skill",
	name = "Piston Fist",
	shape = "cone",
	-- a giant mech arm of hard light builds round the hero's arm and punches: the piston fires, robots in front fly
	-- and the wall behind them caves in (was Shock Mines)
	cast = 0.2,
	coeff = 1.8,
	cd = 10,
	range = 16,
	cone = 50,
	status = "knockback",
	knock = 22,
	structDmg = 1500,
	pts = 11,
	mods = {
		{ name = "Long Piston", mul = { range = 1.3 } },
		{ name = "Heavy Piston", mul = { coeff = 1.2 } },
	},
	cap = { name = "Double Punch", set = { echo = 0.5 } },
})
add(78, "FixItDrone", {
	set = "Gadgeteer",
	slot = "skill",
	name = "Drone Buddy",
	shape = "field",
	at = "self",
	summon = "buddy",
	construct = true,
	-- a little hard-light drone folds out of the hero's palm and follows them, patching heroes near it
	-- (was Fix-It Drone)
	coeff = 0,
	cd = 20,
	radius = 18,
	duration = 8,
	tick = 1,
	allyHeal = 0.03,
	pts = 10,
	mods = {
		{ name = "Big Buddy", mul = { radius = 1.3 } },
		{ name = "Quick Patch", add = { allyHeal = 0.015 } },
	},
	cap = { name = "Zapper Buddy", set = { coeff = 0.25, single = true } },
})
add(79, "HoloDecoy", {
	set = "Gadgeteer",
	slot = "skill",
	name = "Shield Dome",
	shape = "nova",
	-- a hex dome of hard light snaps shut round the hero: robots inside are shoved out, the hero and the heroes
	-- under it get a shield (was Holo Decoy; the Trickster has the decoys now)
	coeff = 0.3,
	cd = 16,
	radius = 14,
	status = "knockback",
	knock = 12,
	selfShield = 0.15,
	allyShield = 0.12,
	domeDur = 4,
	pts = 10,
	mods = {
		{ name = "Wide Dome", mul = { radius = 1.3 } },
		{ name = "Thick Panels", add = { selfShield = 0.08 } },
	},
	cap = { name = "Pulse Dome", set = { echo = 0.5 } },
})
add(80, "MechSuit", {
	set = "Gadgeteer",
	slot = "super",
	name = "Lightforge Mech",
	shape = "field",
	at = "self",
	summon = "mech",
	single = true,
	-- the Engineer super: a walking mech of hard light builds round the hero panel by panel (the mech form, in
	-- glowing see-through panels, not Gadgeteer's metal). Its arm cannon hits the nearest robot every tick, every
	-- step cracks the street (tickStruct) and it blows apart at the end (endCoeff, structAtEnd)
	coeff = 0.25,
	cd = 100,
	radius = 30,
	duration = 12,
	tick = 0.5,
	buff = "mitigation",
	value = 0.4,
	form = "mech",
	scale = 1.6,
	extra = { { "power", 0.15 } },
	endCoeff = 3.0,
	tickStruct = 500,
	structDmg = 4500,
	structAtEnd = true,
	pts = 20,
	mods = { { name = "Long Pilot", add = { duration = 3 } }, { name = "Quick Charge", mul = { cd = 0.85 } } },
	cap = { name = "Core Meltdown", mul = { endCoeff = 1.5 } },
})

---------------------------------------------------------------------------
-- Trickster (id Shadow, shown as Trickster since 2026-11-21; was Shadow; the same "Mix" pick). Illusions,
-- misdirection and conjured trick weapons: knives and cards flicked out of nowhere, a chain blade of light, a
-- swap with a decoy, mirror clones that shatter, a stage-magic vanish (it links to the Rogue's Shadowcraft cloak,
-- StealthService.vanish; the class-wide cloak stays the class's), a card trap and the Hall of Mirrors super. Ids,
-- numbers and the charge-up stay. New row fields:
--   cloakLink    the cast also starts the Shadowcraft cloak for selfDur s (never longer than the cloak's own time,
--                and its cooldown is left alone)
---------------------------------------------------------------------------
add(81, "KunaiThrow", {
	set = "Shadow",
	slot = "basic",
	name = "Trick Knives",
	shape = "bolt",
	-- throwing knives conjured between the fingers with a flick, each one a sliver of violet light (was Kunai Throw)
	coeff = 0.55,
	cd = 0.5,
	range = 45,
	radius = 2.5,
	pts = 0,
})
add(82, "ShadowStep", {
	set = "Shadow",
	slot = "skill",
	name = "Switcheroo",
	shape = "dash",
	travel = true,
	-- a puff, and the hero is over there: a decoy of the hero is left where it stood (robots near go for it) and the
	-- hero is hidden for a beat (was Shadow Step)
	coeff = 0.6,
	cd = 8,
	range = 35,
	width = 5,
	time = 0.05,
	selfBuff = "hidden",
	selfDur = 1,
	decoy = 2.5,
	decoyAt = "origin",
	decoyRadius = 30,
	recasts = 2,
	pts = 9,
	mods = {
		{ name = "Long Swap", mul = { range = 1.3 } },
		{ name = "Lingering Double", add = { decoy = 2 } },
	},
	cap = { name = "Fourth Swap", set = { recasts = 3 } },
})
add(83, "SmokeBomb", {
	set = "Shadow",
	slot = "skill",
	name = "Vanishing Act",
	shape = "nova",
	-- a stage magician's vanish: a burst of glitter and playing cards, the robots round are dazzled, and the hero is
	-- gone (cloakLink: the Rogue's Shadowcraft cloak comes on for selfDur s) (was Smoke Bomb)
	coeff = 0.2,
	cd = 16,
	radius = 12,
	status = "blind",
	statusDur = 2,
	selfBuff = "hidden",
	selfDur = 3,
	cloakLink = true,
	pts = 11,
	mods = {
		{ name = "Long Vanish", add = { selfDur = 1.5 } },
		{ name = "Wide Curtain", mul = { radius = 1.4 } },
	},
	cap = { name = "Dove Burst", set = { status2 = "stun", status2Dur = 0.8 } },
})
add(84, "ShadowClones", {
	set = "Shadow",
	slot = "skill",
	name = "Mirror Clones",
	shape = "field",
	at = "self",
	summon = "mirrors",
	construct = true,
	single = true,
	-- two mirror-glass copies of the hero step out to either side and strike; when their time is up they shatter
	-- in a burst of glass (endCoeff) (was Shade Clones)
	coeff = 0.28,
	cd = 18,
	radius = 16,
	duration = 6,
	tick = 0.4,
	endCoeff = 1.2,
	pts = 13,
	mods = {
		{ name = "Third Mirror", mul = { coeff = 1.4 } },
		{ name = "Long Mirrors", add = { duration = 2 } },
	},
	cap = { name = "Shatter Burst", mul = { endCoeff = 1.5 } },
})
add(85, "ChainSickle", {
	charge = CHARGE, -- H2 charge-up power (kept from Shadow)
	set = "Shadow",
	slot = "skill",
	name = "Chain Blade",
	shape = "bolt",
	-- a curved blade on a chain of light, conjured with a flourish, whipped out and hauled back (was Chain Sickle)
	coeff = 1.1,
	cd = 8,
	range = 35,
	radius = 4,
	status = "pull",
	pts = 11,
	mods = {
		{ name = "Long Links", mul = { range = 1.3 } },
		{ name = "Serrated Edge", mul = { coeff = 1.25 } },
	},
	cap = { name = "Reel and Slash", set = { status2 = "stun", status2Dur = 1 } },
})
add(86, "NightMark", {
	set = "Shadow",
	slot = "skill",
	name = "Wild Card",
	shape = "bolt",
	-- a glowing playing card flicked into a robot sticks there, ticking; then it bursts into a fan of cards that
	-- cuts everything round it and cracks the wall it stands by (was Night Mark)
	coeff = 0.4,
	cd = 12,
	range = 50,
	radius = 3,
	delay = 2.5,
	delayCoeff = 2.6,
	delayRadius = 8,
	delayStruct = true,
	pts = 13,
	mods = {
		{ name = "Quick Flip", set = { delay = 1.5 } },
		{ name = "Wide Deal", mul = { delayRadius = 2 } },
	},
	cap = { name = "Full House", mul = { delayCoeff = 1.3 } },
})
add(87, "WallRunStrike", {
	set = "Shadow",
	slot = "skill",
	name = "Card Trap",
	shape = "field",
	at = "aim",
	construct = true,
	-- a ring of standing cards dealt onto the street at the aim: robots that walk in are pinned for a beat and cut,
	-- and when the trap closes the cards fold in and burst (was Wall Run Strike)
	coeff = 0.2,
	cd = 12,
	range = 40,
	radius = 10,
	duration = 5,
	tick = 0.5,
	status = "root",
	statusDur = 0.6,
	endCoeff = 1.2,
	pts = 12,
	mods = {
		{ name = "Wide Spread", mul = { radius = 1.3 } },
		{ name = "Long Trap", add = { duration = 3 } },
	},
	cap = { name = "Stacked Deck", mul = { endCoeff = 1.5 } },
})
add(88, "Eclipse", {
	set = "Shadow",
	slot = "super",
	name = "Hall of Mirrors",
	shape = "field",
	at = "self",
	summon = "mirrorhall",
	-- the Trickster super, a grand illusion: a ring of tall mirrors rises round the hero, a copy of the hero steps out
	-- of every one and they all strike at once, again and again (every robot inside, every tick); the mirrors
	-- shatter together at the end in a blast that wrecks the block (endCoeff, structAtEnd). x superMult.
	cast = 0.4,
	coeff = 0.5, -- per tick; the shatter is endCoeff
	cd = 95,
	radius = 32,
	duration = 3,
	tick = 0.4,
	status = "stun",
	statusDur = 0.5,
	endCoeff = 4.0,
	tickStruct = 700,
	structDmg = 4500,
	structAtEnd = true,
	pts = 20,
	mods = { { name = "Wide Hall", mul = { radius = 1.2 } }, { name = "Quick Charge", mul = { cd = 0.85 } } },
	cap = { name = "Final Bow", set = { endStatus = "stun", endStatusDur = 1.5 } },
})

---------------------------------------------------------------------------
-- Martial Artist (Powerhouse): anime ki fighter
---------------------------------------------------------------------------
add(89, "KiStrike", {
	set = "Martial",
	slot = "basic",
	name = "Ki Strike",
	shape = "arc",
	coeff = 0.6,
	hits = { 0.6, 0.6, 0.7, 1.1 },
	cd = 0.5,
	range = 9,
	cone = 90,
	pts = 0,
})
add(90, "SkyStep", {
	set = "Martial",
	slot = "skill",
	name = "Sky Step",
	shape = "launch",
	travel = true,
	coeff = 0,
	cd = 7,
	up = 30,
	forward = 25,
	time = 0.35,
	recasts = 3,
	pts = 9,
	mods = { { name = "High Step", mul = { up = 1.3 } }, { name = "Long Step", mul = { forward = 1.4 } } },
	cap = { name = "Step Kick", set = { coeff = 0.8, radius = 8 } },
})
add(91, "KiBlast", {
	charge = CHARGE, -- H2 charge-up power
	set = "Martial",
	slot = "skill",
	name = "Dragon Blast",
	shape = "line",
	cast = 0.8,
	coeff = 2.0,
	cd = 9,
	range = 60,
	width = 8,
	structDmg = 600,
	pts = 13,
	mods = { { name = "Quick Charge", mul = { cast = 0.5 } }, { name = "Big Wave", mul = { width = 1.5 } } },
	cap = { name = "Twin Blast", set = { twin = true } },
})
add(92, "HundredFists", {
	set = "Martial",
	slot = "skill",
	name = "Hundred Fists",
	shape = "arc",
	coeff = 0.3,
	channel = 10,
	tick = 0.12,
	cd = 11,
	range = 9,
	cone = 70,
	maxTargets = 3,
	pts = 12,
	mods = {
		{ name = "More Fists", add = { channel = 4 } },
		{ name = "Focused Fists", set = { maxTargets = 1 }, mul = { coeff = 1.5 } },
	},
	cap = { name = "Finishing Palm", set = { endCoeff = 1.2 } },
})
add(93, "CounterPalm", {
	set = "Martial",
	slot = "skill",
	name = "Counter Palm",
	shape = "buff",
	coeff = 2.0,
	cd = 13,
	buff = "parry",
	value = 1,
	duration = 1,
	status = "knockup",
	statusDur = 1.2,
	pts = 10,
	mods = {
		{ name = "Patient Palm", add = { duration = 0.5 } },
		{ name = "Hard Palm", mul = { coeff = 1.3 } },
	},
	cap = { name = "Flowing Palm", set = { refund = 0.5 } },
})
add(94, "DragonRise", {
	-- (no charge since 2026-11-21: the Reality path's Sketch Drop took a charge-up slot, so the count stays inside the
	-- spec's "about 24"; the Martial Artist keeps Ki Blast's)
	set = "Martial",
	slot = "skill",
	name = "Dragon Rise",
	shape = "arc",
	coeff = 1.6,
	cd = 8,
	range = 9,
	cone = 80,
	maxTargets = 2,
	status = "knockup",
	statusDur = 1.2,
	pts = 11,
	mods = {
		{ name = "Higher Rise", add = { statusDur = 0.5 } },
		{ name = "Wide Rise", set = { maxTargets = 4 } },
	},
	cap = { name = "Juggle", set = { recast = true } },
})
add(95, "SpiritFocus", {
	set = "Martial",
	slot = "skill",
	name = "Spirit Focus",
	shape = "buff",
	coeff = 0,
	cd = 22,
	buff = "power",
	value = 0.2,
	duration = 8,
	extra = { { "attackSpeed", 0.2 }, { "speed", 0.15 } },
	pts = 11,
	mods = {
		{ name = "Long Focus", add = { duration = 3 } },
		{ name = "Burning Focus", add = { value = 0.1 } },
	},
	cap = { name = "Overflow", set = { heal = 0.15 } },
})
add(96, "HeavenfallBeam", {
	set = "Martial",
	slot = "super",
	name = "Heavenfall Beam",
	shape = "line",
	cast = 1.0,
	coeff = 5.4,
	cd = 100,
	range = 100,
	width = 16,
	structDmg = 4000,
	through = true,
	pts = 20,
	mods = { { name = "Long Beam", mul = { range = 1.25 } }, { name = "Quick Charge", mul = { cd = 0.85 } } },
	cap = { name = "Second Beam", set = { echo = 0.6 } },
})

---------------------------------------------------------------------------
-- Juggernaut (Powerhouse): unstoppable armour
---------------------------------------------------------------------------
add(97, "GauntletSmash", {
	set = "Juggernaut",
	slot = "basic",
	name = "Gauntlet Smash",
	shape = "arc",
	coeff = 0.65,
	hits = { 0.65, 1.0 },
	cd = 0.5,
	range = 9,
	cone = 90,
	pts = 0,
})
add(98, "Unstoppable", {
	set = "Juggernaut",
	slot = "skill",
	name = "Unstoppable",
	shape = "dash",
	travel = true,
	through = true,
	coeff = 1.4,
	cd = 10,
	range = 55,
	width = 8,
	time = 0.5,
	status = "knockback",
	knock = 16,
	structDmg = 1500,
	selfBuff = "resist",
	selfValue = 0.5,
	selfDur = 0.6,
	pts = 10,
	mods = { { name = "Long Run", mul = { range = 1.3 } }, { name = "Wrecking Run", add = { knock = 10 } } },
	cap = { name = "Battering Ram", set = { stunOnWall = 1.5 } },
})
add(99, "IronHide", {
	set = "Juggernaut",
	slot = "skill",
	name = "Iron Hide",
	shape = "buff",
	coeff = 0,
	cd = 16,
	buff = "ironhide",
	value = 0.45,
	duration = 6,
	pts = 11,
	mods = { { name = "Thick Hide", add = { value = 0.15 } }, { name = "Long Hide", add = { duration = 3 } } },
	cap = { name = "Spiked Hide", set = { burst = 1.2, radius = 12 } },
})
add(100, "GirderSwing", {
	set = "Juggernaut",
	slot = "skill",
	name = "Girder Swing",
	shape = "arc",
	cast = 0.4,
	coeff = 2.0,
	cd = 9,
	range = 16,
	cone = 180,
	status = "knockback",
	knock = 18,
	structDmg = 800,
	pts = 12,
	mods = { { name = "Long Girder", mul = { range = 1.25 } }, { name = "Full Swing", set = { cone = 360 } } },
	cap = { name = "Home Run", set = { status = "knockup", statusDur = 1.2 } },
})
add(101, "ShockwaveStomp", {
	charge = CHARGE, -- H2 charge-up power
	set = "Juggernaut",
	slot = "skill",
	name = "Shockwave Stomp",
	shape = "nova",
	coeff = 1.4,
	cd = 10,
	radius = 16,
	status = "stun",
	statusDur = 0.8,
	structDmg = 600,
	pts = 12,
	mods = {
		{ name = "Wide Stomp", mul = { radius = 1.25 } },
		{ name = "Long Daze", add = { statusDur = 0.4 } },
	},
	cap = { name = "Aftershock", set = { echo = 0.5 } },
})
add(102, "Bulldoze", {
	set = "Juggernaut",
	slot = "skill",
	name = "Bulldoze",
	shape = "dash",
	coeff = 1.0,
	cd = 11,
	range = 45,
	width = 10,
	time = 0.6,
	status = "knockback",
	knock = 30,
	pts = 11,
	mods = { { name = "Long Push", mul = { range = 1.3 } }, { name = "Wide Plow", mul = { width = 1.4 } } },
	cap = { name = "Pile Up", set = { stunOnWall = 1.5 } },
})
add(103, "Challenge", {
	set = "Juggernaut",
	slot = "skill",
	name = "Challenge",
	shape = "buff",
	coeff = 0,
	cd = 18,
	buff = "mitigation",
	value = 0.3,
	duration = 4,
	taunt = 35,
	pts = 9,
	mods = {
		{ name = "Long Challenge", add = { duration = 2 } },
		{ name = "Loud Challenge", mul = { taunt = 1.4 } },
	},
	cap = { name = "Bring It", set = { extra = { { "power", 0.2 } } } },
})
add(104, "SiegeMode", {
	set = "Juggernaut",
	slot = "super",
	name = "Siege Mode",
	shape = "field",
	at = "self",
	coeff = 0.5,
	cd = 100,
	radius = 22,
	duration = 10,
	tick = 1,
	tickStruct = 900,
	buff = "mitigation",
	value = 0.5,
	form = "siege",
	scale = 1.3,
	extra = { { "power", 0.25 } },
	pts = 20,
	mods = { { name = "Long Siege", add = { duration = 3 } }, { name = "Quick Charge", mul = { cd = 0.85 } } },
	cap = { name = "Bombard", set = { endCoeff = 3.0 } },
})

---------------------------------------------------------------------------
-- Beast (Powerhouse, 2026-11-21, in Colossus's place): a feral brawler: claws, pounces, a roar that blows the
-- windows in, a maul that ends in a hurl, wild regeneration, a frenzy and the Apex Rampage
---------------------------------------------------------------------------
add(137, "FeralClaws", {
	set = "Beast",
	slot = "basic",
	name = "Feral Claws",
	shape = "arc",
	coeff = 0.6,
	hits = { 0.6, 0.6, 0.7, 1.15 }, -- left rake, right rake, a cross rake, both claws down
	cd = 0.45,
	range = 10,
	cone = 120,
	pts = 0,
})
add(138, "Pounce", {
	set = "Beast",
	slot = "skill",
	name = "Pounce",
	shape = "leap",
	coeff = 1.7,
	cd = 8,
	range = 45,
	radius = 8,
	time = 0.55,
	status = "stun", -- pinned under the beast
	statusDur = 1,
	structDmg = 700,
	pts = 10,
	mods = {
		{ name = "Long Pounce", mul = { range = 1.3 } },
		{ name = "Pinning Pounce", add = { statusDur = 0.6 } },
	},
	cap = { name = "Double Pounce", set = { recast = true } },
})
add(139, "PrimalRoar", {
	charge = CHARGE, -- H2 charge-up power: hold to draw a deeper breath, a bigger roar
	set = "Beast",
	slot = "skill",
	name = "Primal Roar",
	shape = "cone",
	coeff = 1.2,
	cd = 12,
	range = 28,
	cone = 110,
	status = "knockback",
	knock = 18,
	status2 = "slow",
	slow = 0.5,
	status2Dur = 3,
	structDmg = 900, -- the roar blows the windows and the facade in
	pts = 11,
	mods = {
		{ name = "Wide Roar", mul = { cone = 1.3 } },
		{ name = "Long Roar", add = { status2Dur = 1.5 } },
	},
	cap = { name = "Deafening Roar", set = { status2 = "stun", status2Dur = 1.2 } },
})
add(140, "Maul", {
	set = "Beast",
	slot = "skill",
	name = "Maul",
	shape = "arc",
	coeff = 0.4,
	channel = 5, -- five savage rakes on what it grabbed
	tick = 0.2,
	cd = 11,
	range = 10,
	cone = 70,
	maxTargets = 1,
	endCoeff = 2.0, -- then it hurls the robot away
	endStatus = "knockback",
	endStatusDur = 1,
	knock = 34,
	structDmg = 800,
	pts = 13,
	mods = {
		{ name = "Savage Maul", add = { channel = 3 } },
		{ name = "Far Hurl", add = { knock = 16, endCoeff = 0.4 } },
	},
	cap = { name = "Pack Maul", set = { maxTargets = 3 } },
})
add(141, "WildMend", {
	set = "Beast",
	slot = "skill",
	name = "Wild Mend",
	shape = "buff",
	coeff = 0,
	-- nate 2026-11-21 (self-healing approved): heals `value` of max health every second for `duration` s (6% x 5 =
	-- 30%), the hero only (CombatService.applyBuff: regen ticks)
	cd = 28,
	buff = "regen",
	value = 0.06,
	duration = 5,
	extra = { { "mitigation", 0.1 } },
	pts = 11,
	mods = {
		{ name = "Long Mend", add = { duration = 2 } },
		{ name = "Deep Mend", add = { value = 0.02 } },
	},
	cap = { name = "Thick Hide", set = { extra = { { "mitigation", 0.25 } } } },
})
add(142, "WildBound", {
	set = "Beast",
	slot = "skill",
	name = "Wild Bound",
	shape = "launch",
	travel = true,
	coeff = 1.15,
	cd = 10,
	up = 35,
	forward = 85,
	radius = 12,
	time = 0.8,
	structDmg = 900, -- the landing caves the roof or the street in
	pts = 9,
	mods = {
		{ name = "Long Bound", mul = { forward = 1.3 } },
		{ name = "Heavy Landing", mul = { radius = 1.3 } },
	},
	cap = { name = "Bounding Run", set = { recasts = 2 } },
})
add(143, "SavageFrenzy", {
	set = "Beast",
	slot = "skill",
	name = "Savage Frenzy",
	shape = "buff",
	coeff = 0,
	cd = 22,
	buff = "attackSpeed",
	value = 0.4,
	duration = 8,
	extra = { { "power", 0.2 }, { "speed", 0.2 } },
	pts = 12,
	mods = {
		{ name = "Long Frenzy", add = { duration = 3 } },
		{ name = "Wild Frenzy", add = { value = 0.15 } },
	},
	cap = { name = "Unleashed", set = { extra = { { "power", 0.35 }, { "speed", 0.25 } } } },
})
add(144, "ApexRampage", {
	set = "Beast",
	slot = "super",
	name = "Apex Rampage",
	shape = "field",
	at = "self",
	-- the feral super (nate 2026-11-21: "crazy damage and destruction"): 10 s as a bigger, faster beast that
	-- savages everything round it twice a second and wrecks the block (tickStruct x superStructMult), then a last
	-- ground-splitting slam (endCoeff); x superMult at every rank
	coeff = 0.25,
	cd = 100,
	radius = 24,
	duration = 10,
	tick = 0.5,
	tickStruct = 1500,
	endCoeff = 2.8,
	buff = "power",
	value = 0.1,
	form = "feral",
	scale = 1.5,
	extra = { { "attackSpeed", 0.1 }, { "speed", 0.3 }, { "mitigation", 0.3 } },
	pts = 20,
	mods = {
		{ name = "Long Rampage", add = { duration = 3 } },
		{ name = "Quick Charge", mul = { cd = 0.85 } },
	},
	cap = { name = "Apex Predator", set = { endCoeff = 5.0 } },
})

---------------------------------------------------------------------------
-- Nature (Elemental, 2026-11-21; nate: "We should add a power with plants maybe. nature."): living plants, not
-- stone. Thorn darts, a ride on a whirl of petals, a brood of Sproutlings that fight for you (nate approved summoned
-- plant creatures, 03:08Z; Config.Minions, MinionService), a briar that whips from robot to robot, roots that tear up
-- the street, a pollen cloud, a bloom that grows bark armour on you and your allies and regrows their health (his
-- self-healing approval, for the whole party: not Beast's Wild Mend), and Elderwood Rising, a colossal tree that
-- erupts out of the ground and leaves an Elder Treant behind. Earth keeps stone, mud and sand (and its Vine Snare
-- and Overgrowth); every Nature move has its own look (Config.Fx.paths.Nature, Config.FxMoves).
--   minions      a kind in Config.Minions.kinds: the cast (a place or a field) raises minionCount of them where it
--                lands for minionDur s; each hit is minionCoeff of the hero's power (MinionService)
---------------------------------------------------------------------------
add(145, "ThornVolley", {
	set = "Nature",
	slot = "basic",
	name = "Thorn Volley",
	shape = "bolt",
	coeff = 0.6,
	cd = 0.5,
	range = 45,
	radius = 3,
	pts = 0,
})
add(146, "PetalGlide", {
	set = "Nature",
	slot = "skill",
	name = "Petal Glide",
	shape = "ride",
	travel = true,
	ride = "air",
	coeff = 0.6, -- the petals burst off the ground as it lifts away
	radius = 9,
	speed = 100,
	duration = 5,
	cd = 12,
	pts = 9,
	mods = {
		{ name = "Long Glide", add = { duration = 2 } },
		{ name = "Swift Petals", mul = { speed = 1.2 } },
	},
	cap = { name = "Thorn Wake", set = { trail = 0.35, trailRadius = 7, tick = 0.5 } },
})
add(147, "SproutBrood", {
	set = "Nature",
	slot = "skill",
	name = "Sprout Brood",
	shape = "place",
	-- seed pods burst where they land (coeff in radius), then three Sproutlings grow out of the ground and fight
	-- the robots near you for minionDur s (Config.Minions.kinds.sprout)
	coeff = 0.5,
	radius = 8,
	range = 35,
	cd = 16,
	minions = "sprout",
	minionCount = 3,
	minionDur = 14,
	minionCoeff = 0.12,
	pts = 12,
	mods = {
		{ name = "Bigger Brood", add = { minionCount = 1 } },
		{ name = "Hardy Sprouts", add = { minionDur = 5 } },
	},
	cap = { name = "Thornback Brood", set = { minionCoeff = 0.18 } },
})
add(148, "BrambleLash", {
	set = "Nature",
	slot = "skill",
	name = "Bramble Lash",
	shape = "chain",
	coeff = 1.1,
	cd = 7,
	range = 45,
	cone = 30,
	targets = 4,
	jump = 18,
	status = "slow", -- the briar's thorns catch in the joints
	slow = 0.5,
	statusDur = 2.5,
	pts = 11,
	mods = {
		{ name = "Long Briar", add = { targets = 2 } },
		{ name = "Deep Thorns", add = { statusDur = 1.5 } },
	},
	cap = { name = "Strangling Briar", set = { status = "root", statusDur = 1.5 } },
})
add(149, "RootEruption", {
	charge = CHARGE, -- H2 charge-up power
	set = "Nature",
	slot = "skill",
	name = "Root Eruption",
	shape = "line",
	ground = true,
	-- great roots heave up along the street and fling robots skyward; `through`: the street and the walls along
	-- the whole line break, not only its end (CombatService: three more blasts along it)
	through = true,
	coeff = 1.3,
	cd = 9,
	range = 50,
	width = 10,
	status = "knockup",
	statusDur = 1,
	structDmg = 1100,
	pts = 12,
	mods = { { name = "Long Roots", mul = { range = 1.3 } }, { name = "Wide Roots", mul = { width = 1.3 } } },
	cap = { name = "Root Cage", set = { status2 = "root", status2Dur = 1.5 } },
})
add(150, "PollenBurst", {
	set = "Nature",
	slot = "skill",
	name = "Pollen Burst",
	shape = "nova",
	-- a golden cloud of pollen bursts round the hero and gums up the robots' sensors and joints
	coeff = 0.7,
	cd = 13,
	radius = 16,
	status = "blind",
	statusDur = 2,
	status2 = "slow",
	slow = 0.6,
	status2Dur = 3,
	pts = 10,
	mods = {
		{ name = "Thick Pollen", add = { statusDur = 1 } },
		{ name = "Wide Bloom", mul = { radius = 1.3 } },
	},
	cap = { name = "Drowsy Spores", set = { status = "stun", statusDur = 1.5 } },
})
add(151, "HeartwoodBloom", {
	set = "Nature",
	slot = "skill",
	name = "Heartwood Bloom",
	shape = "buff",
	coeff = 0,
	-- nate 2026-11-21 (self-healing approved): a great flower opens at the hero's feet; the hero and every ally within
	-- `radius` grow bark armour (`bark`: that share less damage taken) and regrow `value` of their max health every
	-- second for `duration` s (4% x 6 = 24%; CombatService.applyBuff regen ticks for each of them). Wild Mend (Beast)
	-- heals only its beast; this one is the party's.
	cd = 22,
	buff = "regen",
	value = 0.04,
	duration = 6,
	allies = true,
	radius = 24,
	extra = { { "bark", 0.15 } },
	pts = 12,
	mods = {
		{ name = "Long Bloom", add = { duration = 2 } },
		{ name = "Deep Roots", add = { value = 0.01 } },
	},
	cap = { name = "Ironbark", set = { extra = { { "bark", 0.3 } } } },
})
add(152, "ElderwoodRising", {
	set = "Nature",
	slot = "super",
	name = "Elderwood Rising",
	shape = "field",
	at = "aim",
	-- the Nature super (nate 2026-11-21: supers "should do crazy damage", "crazy damage and destruction"): a colossal
	-- tree erupts out of the street where it is aimed. Its roots tear the ground and every building round it apart
	-- (structDmg x superStructMult at the eruption, tickStruct every tick), keep heaving the robots into the air,
	-- the canopy comes crashing down at the end (endCoeff) and an Elder Treant steps out of the trunk to keep
	-- fighting (minions). x superMult at every rank.
	coeff = 0.4,
	cd = 100,
	range = 55,
	radius = 26,
	duration = 6,
	tick = 0.5,
	status = "knockup",
	statusDur = 0.8,
	structDmg = 3500,
	tickStruct = 1600,
	endCoeff = 3.5,
	minions = "elder",
	minionCount = 1,
	minionDur = 12,
	minionCoeff = 0.6,
	pts = 20,
	mods = { { name = "Wide Grove", mul = { radius = 1.2 } }, { name = "Quick Charge", mul = { cd = 0.85 } } },
	cap = { name = "World Root", set = { endCoeff = 5.5 } },
})

---------------------------------------------------------------------------
-- Size (id Colossus; Shapeshifter since 2026-11-21, was Powerhouse's Colossus): shrinks tiny and grows giant
---------------------------------------------------------------------------
add(105, "GiantSwipe", {
	set = "Colossus",
	slot = "basic",
	name = "Giant Swipe",
	shape = "arc",
	coeff = 0.6,
	hits = { 0.6, 0.6, 0.9 },
	cd = 0.5,
	range = 12,
	cone = 120,
	pts = 0,
})
add(106, "GiantStride", {
	set = "Colossus",
	slot = "skill",
	name = "Quake Stride",
	shape = "launch",
	travel = true,
	coeff = 0.8,
	cd = 9,
	up = 25,
	forward = 70,
	radius = 10,
	time = 0.7,
	recasts = 1,
	pts = 9,
	mods = {
		{ name = "Long Stride", mul = { forward = 1.3 } },
		{ name = "Heavy Step", mul = { radius = 1.3 } },
	},
	cap = { name = "Seven Strides", set = { recasts = 2 } },
})
add(107, "Grow", {
	set = "Colossus",
	slot = "skill",
	name = "Grow",
	shape = "buff",
	coeff = 0,
	-- the Shapeshifter rework (nate 2026-11-21: Size path): longer and stronger than the Powerhouse's 8 s Grow
	-- (8 -> 15 s, scale 2 -> 2.4, +30% -> +45% power, 25% -> 30% less damage taken); a giant's hits break more
	-- (giantStruct: x structure damage while the giant form lasts, CombatService.structOf)
	cd = 34,
	buff = "mitigation",
	value = 0.3,
	duration = 15,
	form = "giant",
	scale = 2.4,
	extra = { { "power", 0.45 } },
	heal = 0.05,
	giantStruct = 1.5,
	pts = 13,
	mods = { { name = "Long Growth", add = { duration = 5 } }, { name = "Bigger", set = { scale = 2.8 } } },
	cap = { name = "Growth Spurt", set = { heal = 0.1 } },
})
add(108, "CarToss", {
	set = "Colossus",
	slot = "skill",
	name = "Car Toss",
	shape = "throw",
	coeff = 1.95,
	cd = 9,
	range = 35,
	radius = 10,
	structDmg = 1500,
	pts = 12,
	mods = { { name = "Far Toss", mul = { range = 1.3 } }, { name = "Big Toss", mul = { radius = 1.3 } } },
	cap = { name = "Tram Toss", mul = { radius = 1.5, coeff = 1.25 } },
})
add(109, "ThunderClap", {
	set = "Colossus",
	slot = "skill",
	name = "Thunder Clap",
	shape = "cone",
	coeff = 1.0,
	cd = 11,
	range = 24,
	cone = 80,
	status = "stun",
	statusDur = 1,
	pts = 12,
	mods = {
		{ name = "Wide Clap", mul = { cone = 1.4 } },
		{ name = "Ringing Clap", add = { statusDur = 0.5 } },
	},
	cap = { name = "Sonic Clap", set = { status2 = "blind", status2Dur = 2 } },
})
add(110, "BoulderFist", {
	charge = CHARGE, -- H2 charge-up power
	set = "Colossus",
	slot = "skill",
	name = "Boulder Fist",
	shape = "bolt",
	cast = 0.5,
	coeff = 1.55,
	cd = 9,
	range = 40,
	radius = 5,
	splash = 0.5,
	status = "knockback",
	knock = 14,
	structDmg = 800,
	pts = 12,
	mods = { { name = "Heavy Fist", mul = { coeff = 1.2 } }, { name = "Quick Fist", mul = { cast = 0.5 } } },
	cap = { name = "Landslide", set = { status2 = "stun", status2Dur = 1 } },
})
add(111, "ShrinkDodge", {
	set = "Colossus",
	slot = "skill",
	name = "Shrink", -- id kept from Shrink Dodge so saves, loadouts and icons stay put
	shape = "buff",
	coeff = 0,
	buff = "resist",
	value = 1,
	duration = 0.8, -- the dodge: no damage for this long as the hero shrinks
	-- nate's playtest 2026-11-21 ("Shrink doesnt last long enough at all"): the tiny form and its run bonus last
	-- `formDur` s (was the dodge's 0.8 s), so it is a form to play in, not a blink; cd 12 -> 30 and the run bonus
	-- 0.5 -> 0.3 for the long form (CombatService.applyBuff: the form and the extras use formDur)
	formDur = 25,
	form = "tiny",
	scale = 0.4,
	-- the Shapeshifter rework (2026-11-21): a real tiny form. Hard to hit (evade: that share of robot and boss
	-- attacks miss, HeroService.damage), slips through gaps (the 0.4 body), and every hit it lands is a critical
	-- hit (tinyCrit, CombatService.rollDamage), tinyBonus more on top
	extra = { { "speed", 0.3 }, { "evade", 0.3 } },
	tinyCrit = true,
	tinyBonus = 0.05,
	cd = 34,
	pts = 11,
	mods = {
		{ name = "Long Shrink", add = { formDur = 5, duration = 0.4 } },
		{ name = "Quick Shrink", mul = { cd = 0.8 } },
	},
	cap = { name = "Pinpoint Strike", set = { tinyBonus = 0.25 } },
})
add(112, "TitanForm", {
	set = "Colossus",
	slot = "super",
	name = "Titan Form",
	shape = "field",
	at = "self",
	coeff = 0.4,
	cd = 100,
	radius = 28,
	duration = 10,
	tick = 1,
	tickStruct = 1200, -- 600 -> 1200 with the Size rework (2026-11-21): a titan's every step wrecks the block
	buff = "mitigation",
	value = 0.4,
	form = "titan",
	scale = 4,
	extra = { { "power", 0.15 } },
	heal = 0.25,
	pts = 20,
	mods = { { name = "Long Form", add = { duration = 3 } }, { name = "Quick Charge", mul = { cd = 0.85 } } },
	cap = { name = "Titan Stomp", set = { burst = 3.0 } },
})

---------------------------------------------------------------------------
-- Mind (Mystic): psychic
---------------------------------------------------------------------------
add(113, "PsiBolt", {
	set = "Mind",
	slot = "basic",
	name = "Psi Bolt",
	shape = "bolt",
	coeff = 0.55,
	cd = 0.5,
	range = 50,
	radius = 3,
	pts = 0,
})
add(114, "PsiPlatform", {
	set = "Mind",
	slot = "skill",
	name = "Thought Bridge",
	shape = "ride",
	travel = true,
	ride = "air",
	coeff = 0,
	speed = 85,
	duration = 6,
	cd = 12,
	pts = 9,
	mods = { { name = "Long Lift", add = { duration = 3 } }, { name = "Fast Lift", mul = { speed = 1.2 } } },
	cap = { name = "Debris Ring", set = { trail = 0.3, trailRadius = 8, tick = 0.5 } },
})
add(115, "Telekinesis", {
	charge = CHARGE, -- H2 charge-up power
	set = "Mind",
	slot = "skill",
	name = "Telekinesis",
	shape = "throw",
	coeff = 2.3,
	cd = 8,
	range = 35,
	radius = 9,
	structDmg = 1000,
	pts = 12,
	mods = { { name = "Far Throw", mul = { range = 1.3 } }, { name = "Heavy Throw", mul = { coeff = 1.25 } } },
	cap = { name = "Second Lift", set = { recast = true } },
})
add(116, "Override", {
	set = "Mind",
	slot = "skill",
	name = "Override",
	shape = "bolt",
	coeff = 0.3,
	cd = 18,
	range = 45,
	radius = 4,
	status = "blind",
	statusDur = 6,
	hfDur = 6,
	hfCoeff = 0.35,
	hfRadius = 12,
	hfTick = 1,
	pts = 13,
	mods = {
		{ name = "Long Override", add = { statusDur = 2, hfDur = 2 } },
		{ name = "Strong Override", mul = { hfCoeff = 1.4 } },
	},
	cap = { name = "Overload Exit", set = { delay = 6, delayCoeff = 2.0, delayRadius = 12 } },
})
add(117, "MindShield", {
	set = "Mind",
	slot = "skill",
	name = "Mind Shield",
	shape = "buff",
	coeff = 0,
	cd = 16,
	buff = "shield",
	value = 0.25,
	duration = 6,
	allies = true,
	radius = 25,
	pts = 11,
	mods = {
		{ name = "Thick Shield", add = { value = 0.1 } },
		{ name = "Wide Shield", mul = { radius = 1.4 } },
	},
	cap = { name = "Psychic Rebound", set = { burst = 0.8 } },
})
add(118, "PsychicLink", {
	set = "Mind",
	slot = "skill",
	name = "Psychic Link",
	shape = "buff",
	coeff = 0,
	cd = 22,
	buff = "resist",
	value = 0.12,
	duration = 8,
	allies = true,
	radius = 30,
	heal = 0.08,
	pts = 10,
	mods = {
		{ name = "Long Link", add = { duration = 4 } },
		{ name = "Strong Link", add = { value = 0.06 } },
	},
	cap = { name = "Shared Mind", set = { extra = { { "power", 0.1 } } } },
})
add(119, "Foresight", {
	set = "Mind",
	slot = "skill",
	name = "Foresight",
	shape = "buff",
	coeff = 0,
	cd = 18,
	buff = "resist",
	value = 1,
	duration = 1.2,
	allies = true,
	radius = 20,
	pts = 10,
	mods = {
		{ name = "Long Sight", add = { duration = 0.6 } },
		{ name = "Wide Sight", mul = { radius = 1.4 } },
	},
	cap = { name = "Second Sight", set = { extra = { { "speed", 0.3 } } } },
})
add(120, "PsychicStorm", {
	set = "Mind",
	slot = "super",
	name = "Neural Storm",
	shape = "field",
	at = "aim",
	coeff = 0.2,
	cd = 95,
	range = 60,
	radius = 30,
	duration = 2.5,
	tick = 0.5,
	status = "float",
	endCoeff = 4.6,
	endStatus = "stun",
	endStatusDur = 1,
	pts = 20,
	mods = { { name = "Wide Storm", mul = { radius = 1.2 } }, { name = "Quick Charge", mul = { cd = 0.85 } } },
	cap = { name = "Crushing Mind", mul = { endCoeff = 1.3 } },
})

---------------------------------------------------------------------------
-- Soul (id Spirit, shown as Soul since 2026-11-21; was the guardian summoner; nate: "Spirit abilites are kinda
-- lame." and the "Mix" pick): the hero reaches into machines and tears out their spark cores, the glowing hearts
-- that run them (cartoon machines, never anything gory). A phantom hand that jabs from the palm, a walk out of the
-- body (the body stays as a husk the robots go for while the soul flies free and unseen), a spectral double that
-- mirrors every hit, soul chains that link robots and drag them in, soul fire that jumps from robot to robot and
-- races along the chains, a harvest that heals you and your allies for every robot that falls, a core ripped out
-- of the nearest robot and hurled, and Soul Colossus: every core in the area is torn out into a giant spirit that
-- slams down on the block. Ids, numbers and the charge-up stay (saves, gear, combos and loadouts keep theirs).
-- Server-run (CombatService, Shared.SoulRules); every move has its own look (Config.Fx.paths.Spirit,
-- Config.FxMoves, Fx.SoulFx). New row fields:
--   husk          a ride that leaves the body behind as a decoy for its time (the robots go for it) while the
--                 hero is hidden (selfBuff); returnCoeff, returnRadius: a burst where the soul rejoins
--   mirror        (buff "mirror") for its time a spectral double copies every hit the hero lands (not ticks) for
--                 `value` of it, mirrorDelay s later
--   burn          a robot set alight burns `burn` times, burnCoeff a second; robots linked to it (Soul Chains)
--                 catch at once, and each second the fire jumps to the nearest robot within `spread` (at most
--                 burnMax alight); pyreCoeff, pyreRadius: a burning robot that falls bursts
--   harvest       (buff "harvest") every robot a hero with it brings down heals that hero and the heroes round it
--                 `value` of their max health (harvestMax a cast); harvestShield: a shield too
--   core          a throw that tears the spark core out of the nearest robot within grabReach (ripCoeff and a
--                 ripStun stun on it; it stays where it is) and hurls the core at the aim (the landing burst);
--                 no robot in reach: the hero's own soul flame, at half the burst
--   feed          a field's end hit grows by `feed` for every robot it held (at most feedMax)
---------------------------------------------------------------------------
add(121, "GuardianJab", {
	set = "Spirit",
	slot = "basic",
	name = "Phantom Palm",
	shape = "arc",
	-- a ghostly hand shoots out of the palm a few studs ahead of the real one: jab, jab, and a grab that wrenches
	-- sparks out of the robot's chest plate
	coeff = 0.6,
	hits = { 0.6, 0.6, 1.0 },
	cd = 0.5,
	range = 14,
	cone = 90,
	pts = 0,
})
add(122, "SpiritRide", {
	set = "Spirit",
	slot = "skill",
	name = "Out of Body",
	shape = "ride",
	travel = true,
	ride = "air",
	husk = true,
	-- the soul steps out and flies free: the body stays behind as a husk the robots go for (a decoy) while the
	-- soul is hidden from them; the soul tearing out hits the robots round the body
	coeff = 0.8,
	radius = 10,
	speed = 95,
	duration = 5,
	decoy = 5,
	decoyAt = "origin",
	decoyRadius = 30,
	selfBuff = "hidden",
	selfValue = 1,
	selfDur = 5,
	cd = 12,
	pts = 9,
	mods = {
		{ name = "Long Walk", add = { duration = 2, decoy = 2, selfDur = 2 } },
		{ name = "Swift Soul", mul = { speed = 1.2 } },
	},
	cap = { name = "Soul Return", set = { returnCoeff = 1.4, returnRadius = 14 } },
})
add(123, "GuardianRush", {
	set = "Spirit",
	slot = "skill",
	name = "Spectral Double",
	shape = "buff",
	-- a see-through double of the hero steps out beside it and copies every blow it lands, a beat later
	coeff = 0,
	cd = 18,
	buff = "mirror",
	value = 0.35,
	duration = 6,
	mirrorDelay = 0.25,
	pts = 12,
	mods = {
		{ name = "Lasting Double", add = { duration = 2 } },
		{ name = "Fierce Double", add = { value = 0.15 } },
	},
	-- the double bursts when it fades
	cap = { name = "Final Echo", set = { burst = 1.4, radius = 12 } },
})
add(124, "SoulChains", {
	charge = CHARGE, -- H2 charge-up power
	set = "Spirit",
	slot = "skill",
	name = "Soul Chains",
	shape = "chain",
	-- spectral chains hook the robots' cores, link them (they share the hits any one takes) and drag them in
	coeff = 0.6,
	cd = 14,
	range = 45,
	cone = 30,
	targets = 4,
	jump = 20,
	link = 6,
	share = 0.4,
	status = "pull",
	statusDur = 0.6,
	knockKind = "field", -- the chains drag robots in, never shove them off
	pts = 12,
	mods = { { name = "Long Chains", add = { link = 3 } }, { name = "Heavy Chains", add = { share = 0.15 } } },
	cap = { name = "Shackled Souls", set = { status2 = "stun", status2Dur = 1 } },
})
add(125, "WardTotem", {
	set = "Spirit",
	slot = "skill",
	name = "Soul Fire",
	shape = "bolt",
	-- a ball of cold ghost-fire: the robot burns from its core out, the fire races along any soul chains and jumps
	-- to the next robot every second
	coeff = 0.5,
	cd = 12,
	range = 45,
	radius = 4,
	burn = 4,
	burnCoeff = 0.25,
	spread = 10,
	burnMax = 6,
	pts = 11,
	mods = {
		{ name = "Wildfire", mul = { spread = 1.5 } },
		{ name = "Long Burn", add = { burn = 2 } },
	},
	cap = { name = "Soul Pyre", set = { pyreCoeff = 1.0, pyreRadius = 10 } },
})
add(126, "GuardianShield", {
	set = "Spirit",
	slot = "skill",
	name = "Soul Harvest",
	shape = "buff",
	-- a reaper's sigil over you and your allies: every robot you bring down gives up its core, which flies into you
	-- and the heroes round you and heals them
	coeff = 0,
	cd = 18,
	buff = "harvest",
	value = 0.06,
	duration = 8,
	harvestMax = 5,
	allies = true,
	radius = 20,
	extra = { { "mitigation", 0.1 } },
	pts = 11,
	mods = {
		{ name = "Rich Harvest", add = { value = 0.03 } },
		{ name = "Long Harvest", add = { duration = 3 } },
	},
	cap = { name = "Reaper's Due", set = { harvestShield = 0.05 } },
})
add(127, "SpiritSwap", {
	set = "Spirit",
	slot = "skill",
	name = "Core Rip",
	shape = "throw",
	-- the hero rips the glowing spark core out of the nearest robot (it slumps, stunned) and hurls the core at the
	-- aim, where it bursts
	core = true,
	grabReach = 20,
	coeff = 1.4,
	cd = 10,
	range = 50,
	radius = 10,
	ripCoeff = 0.6,
	ripStun = 1.5,
	pts = 12,
	mods = {
		{ name = "Far Hurl", mul = { range = 1.3 } },
		{ name = "Hollow Shell", add = { ripStun = 1 } },
	},
	cap = { name = "Core Overload", mul = { radius = 1.4, coeff = 1.2 } },
})
add(128, "AscendedGuardian", {
	set = "Spirit",
	slot = "super",
	name = "Soul Colossus",
	shape = "field",
	at = "here",
	-- the Soul super (nate 2026-11-21: supers "crazy damage and destruction"): every robot in the area is held while
	-- its spark core is torn out and streams up into a giant spirit over the hero (stunned every tick; more cores, a
	-- bigger slam: feed), then the colossus slams down on the block: the end hit, the robots thrown up and the
	-- buildings broken (structAtEnd: structDmg x superStructMult). x superMult at every rank.
	coeff = 0.25,
	cd = 95,
	radius = 32,
	duration = 3,
	tick = 0.5,
	status = "stun",
	statusDur = 0.6,
	pvpCC = 1,
	endCoeff = 4.0,
	endStatus = "knockup",
	endStatusDur = 1,
	feed = 0.08,
	feedMax = 0.6,
	structDmg = 4000,
	structAtEnd = true,
	pts = 20,
	mods = {
		{ name = "Wide Reap", mul = { radius = 1.2 } },
		{ name = "Quick Charge", mul = { cd = 0.85 } },
	},
	cap = { name = "Thousand Souls", set = { endCoeff = 5.5 } },
})

---------------------------------------------------------------------------
-- Light (Mystic): radiance and healing
---------------------------------------------------------------------------
add(129, "LightLance", {
	set = "Light",
	slot = "basic",
	name = "Light Lance",
	shape = "bolt",
	coeff = 0.55,
	cd = 0.5,
	range = 55,
	radius = 2.5,
	pts = 0,
})
add(130, "LightRail", {
	set = "Light",
	slot = "skill",
	name = "Prism Rail",
	shape = "ride",
	travel = true,
	ride = "rail",
	coeff = 0,
	speed = 110,
	duration = 4,
	cd = 10,
	pts = 9,
	mods = { { name = "Long Rail", add = { duration = 2 } }, { name = "Bright Rail", mul = { speed = 1.2 } } },
	cap = { name = "Burning Rail", set = { trail = 0.3, trailRadius = 6, tick = 0.5 } },
})
add(131, "PrismBeam", {
	charge = CHARGE, -- H2 charge-up power
	set = "Light",
	slot = "skill",
	name = "Prism Beam",
	shape = "chain",
	coeff = 1.72,
	cd = 7,
	range = 50,
	cone = 25,
	targets = 3,
	jump = 25,
	pts = 12,
	mods = { { name = "Five Splits", add = { targets = 2 } }, { name = "Hot Prism", mul = { coeff = 1.2 } } },
	cap = { name = "Blinding Prism", set = { status = "blind", statusDur = 2 } },
})
add(132, "RadiantHeal", {
	set = "Light",
	slot = "skill",
	name = "Radiant Heal",
	shape = "buff",
	coeff = 0,
	cd = 14,
	buff = "mitigation",
	value = 0.1,
	duration = 4,
	heal = 0.2,
	allies = true,
	radius = 25,
	pts = 11,
	mods = {
		{ name = "Strong Light", add = { heal = 0.08 } },
		{ name = "Wide Light", mul = { radius = 1.4 } },
	},
	cap = { name = "Afterglow", add = { value = 0.1, duration = 2 } },
})
add(133, "Flash", {
	set = "Light",
	slot = "skill",
	name = "Flash",
	shape = "nova",
	coeff = 0.5,
	cd = 12,
	radius = 18,
	status = "blind",
	statusDur = 3,
	pts = 10,
	mods = {
		{ name = "Wide Flash", mul = { radius = 1.3 } },
		{ name = "Long Flash", add = { statusDur = 1.5 } },
	},
	cap = { name = "Searing Flash", set = { status2 = "stun", status2Dur = 0.8 } },
})
add(134, "Sanctuary", {
	set = "Light",
	slot = "skill",
	name = "Sanctuary",
	shape = "field",
	at = "here",
	coeff = 0,
	cd = 24,
	radius = 16,
	duration = 3,
	tick = 0.25,
	allyBuff = "resist",
	allyBuffValue = 1,
	pts = 12,
	mods = { { name = "Big Dome", mul = { radius = 1.25 } }, { name = "Long Dome", add = { duration = 1 } } },
	-- (polish pass 46) allyHeal is per tick and Sanctuary ticks every 0.25 s: 0.03 was 12% a second, 36-48% of max health
	-- a cast while untouchable (Healing Rain and Drone Buddy heal 3-6% a second); 0.01 is 4% a second, 12-16% a cast.
	-- NATE TO TUNE
	cap = { name = "Holy Ground", set = { allyHeal = 0.01 } },
})
add(135, "HaloBlades", {
	set = "Light",
	slot = "skill",
	name = "Halo Blades",
	shape = "field",
	at = "self",
	coeff = 0.35,
	cd = 14,
	radius = 10,
	duration = 6,
	tick = 0.4,
	pts = 12,
	mods = { { name = "Wide Halo", mul = { radius = 1.3 } }, { name = "Long Halo", add = { duration = 2 } } },
	cap = { name = "Blinding Halo", set = { status = "blind", statusDur = 1 } },
})
add(136, "Dawnburst", {
	set = "Light",
	slot = "super",
	name = "Dawnburst",
	shape = "nova",
	coeff = 5.5,
	cd = 100,
	radius = 30,
	status = "blind",
	statusDur = 2,
	revive = true,
	pts = 20,
	mods = { { name = "Wide Dawn", mul = { radius = 1.2 } }, { name = "Quick Charge", mul = { cd = 0.85 } } },
	cap = { name = "Morning Light", set = { allyShield = 0.2 } },
})

---------------------------------------------------------------------------
-- Time (Mystic, 2026-11-21; nate: "For mystic we can go dark, time, space, reality, soul." Time first): the hero
-- bends the clock, not light or the mind. A clock-hand dart that strikes twice (its echo a beat later), a skip
-- ahead through time that leaves the robots it passes behind, a dome where robots and their shots crawl, a robot
-- frozen in one moment while every hit on it is banked and lands at once, a rewind to where the hero stood three
-- seconds ago with the health it had then (capped), a haste for the party, a cone of years that rusts robots and
-- crumbles walls, and Zero Hour: time stops in grey round the hero, robots and their bullets freeze, and when it
-- starts again everything stacked lands at once. Server-run (CombatService, TimeService, Shared.TimeRules); every
-- move has its own look (Config.Fx.paths.Time, Config.FxMoves). New row fields:
--   drag        a field's robot shots move at this share of their speed inside it (0 stops them; EnemySim drag)
--   stasis      a robot stunned by the move banks `stasis` of every hit it takes while frozen and takes it again at
--               once when the moment breaks (+ stasisCoeff, a burst of stasisRadius with the capstone)
--   pvpCC       crowd control on a player is never longer than this (PvP diminishing returns still apply)
--   rewind      seconds back (TimeService's trail); rewindHeal: at most this share of max health restored
--               (pvpRewindHeal when flagged)
--   cdCut       seconds cut off every running skill cooldown of each hero the buff reaches (never supers)
--   rust        robots hit take that much more damage for rustDur s, and decay: rustTicks hits of rustCoeff
--   structAtEnd a field's destruction lands when it ends, not when it is cast
---------------------------------------------------------------------------
add(153, "SecondHand", {
	set = "Time",
	slot = "basic",
	name = "Second Hand",
	shape = "bolt",
	-- a clock-hand dart, then its echo half a second later along the same line (C.echoDelay)
	coeff = 0.55,
	echo = 0.15, -- the echo is a small tick on top: the dart alone keeps the basics' kill time
	cd = 0.5,
	range = 50,
	radius = 3,
	pts = 0,
})
add(154, "SkipAhead", {
	travel = true,
	set = "Time",
	slot = "skill",
	name = "Skip Ahead",
	shape = "dash",
	-- the hero skips a moment forward and is simply further along; robots it passes are left behind in time
	coeff = 0.8,
	cd = 9,
	range = 40,
	width = 6,
	time = 0.06,
	status = "slow",
	slow = 0.6,
	statusDur = 1.5,
	pts = 9,
	mods = {
		{ name = "Long Skip", mul = { range = 1.35 } },
		{ name = "Afterimage", set = { echo = 0.6 } },
	},
	cap = { name = "Double Skip", set = { recast = true } },
})
add(155, "DilationDome", {
	set = "Time",
	slot = "skill",
	name = "Dilation Dome",
	shape = "field",
	at = "aim",
	-- a dome of slow time: robots inside crawl, and their shots creep through it at a fifth of their speed
	coeff = 0.22,
	cd = 16,
	range = 40,
	radius = 16,
	duration = 5,
	tick = 0.5,
	status = "slow",
	slow = 0.3,
	pvpSlow = 0.6, -- a flagged hero inside crawls less (PvP stays fair)
	statusDur = 0.7,
	drag = 0.2,
	pts = 12,
	mods = {
		{ name = "Wide Dome", mul = { radius = 1.3 } },
		{ name = "Long Dome", add = { duration = 2 } },
	},
	cap = { name = "Stalled Hour", set = { drag = 0.05, slow = 0.15 } },
})
add(156, "FrozenMoment", {
	set = "Time",
	slot = "skill",
	name = "Frozen Moment",
	shape = "bolt",
	-- one robot is frozen in a single moment; every hit on it is banked and lands again all at once when time
	-- starts for it again
	coeff = 0.6,
	cd = 14,
	range = 45,
	radius = 4,
	status = "stun",
	statusDur = 2.5,
	pvpCC = 1,
	stasis = 0.5,
	stasisCoeff = 0.8,
	pts = 13,
	mods = {
		{ name = "Long Moment", add = { statusDur = 1 } },
		{ name = "Heavy Moment", add = { stasis = 0.2 } },
	},
	cap = { name = "Shattered Moment", set = { stasisRadius = 12 } },
})
add(157, "Rewind", {
	set = "Time",
	slot = "skill",
	name = "Rewind",
	shape = "buff",
	coeff = 0,
	-- back to where the hero stood three seconds ago with the health it had then: at most 30% of max health comes
	-- back (15% when flagged), never less than now, on a 20 s cooldown (TimeService, Shared.TimeRules)
	cd = 20,
	buff = "mitigation",
	value = 0.25,
	duration = 1,
	rewind = 3,
	rewindHeal = 0.3,
	pvpRewindHeal = 0.15,
	pts = 11,
	mods = {
		{ name = "Long Rewind", add = { rewind = 1 } },
		{ name = "Mended Hour", add = { rewindHeal = 0.1 } },
	},
	-- the hero's afterimage stays where it left and bursts
	cap = { name = "Paradox", set = { dropCoeff = 1.2, dropRadius = 12, dropDelay = 0.3 } },
})
add(158, "Quickening", {
	set = "Time",
	slot = "skill",
	name = "Quickening",
	shape = "buff",
	coeff = 0,
	-- the party's clocks run fast: quicker skills (attackSpeed shortens their cooldowns) and quicker feet
	cd = 20,
	buff = "attackSpeed",
	value = 0.3,
	duration = 6,
	allies = true,
	radius = 25,
	extra = { { "speed", 0.25 } },
	pts = 10,
	mods = {
		{ name = "Long Haste", add = { duration = 2 } },
		{ name = "Wide Haste", mul = { radius = 1.4 } },
	},
	cap = { name = "Borrowed Time", set = { cdCut = 2 } },
})
add(159, "RustOfAges", {
	charge = CHARGE, -- H2 charge-up power (the Mystic's: Crush gave its charge up, 2026-11-21)
	set = "Time",
	slot = "skill",
	name = "Rust of Ages",
	shape = "cone",
	-- a cone of years: robots rust (slower, weaker armour, decaying) and the walls in front crumble with age
	coeff = 1.1,
	cd = 8,
	range = 22,
	cone = 50,
	status = "slow",
	slow = 0.65,
	statusDur = 2.5,
	rust = 0.15,
	rustDur = 5,
	rustCoeff = 0.15,
	rustTicks = 4,
	structDmg = 1200,
	pts = 12,
	mods = {
		{ name = "Deep Rust", add = { rust = 0.1 } },
		{ name = "Wide Years", mul = { cone = 1.4 } },
	},
	cap = { name = "Crumbling Years", set = { rustTicks = 6, rustCoeff = 0.25 } },
})
add(160, "ZeroHour", {
	set = "Time",
	slot = "super",
	name = "Zero Hour",
	shape = "field",
	at = "here",
	-- the Time super (nate 2026-11-21: supers "crazy damage and destruction"): time stops in grey round the hero.
	-- Robots freeze where they stand (stunned every tick), their bullets hang in the air (drag 0), every hit on them is
	-- banked (stasis) while the hero moves freely (selfBuff speed); when time starts again everything stacked lands at
	-- once: the end hit, the banked damage, the robots thrown up, and the whole block breaks (structAtEnd: structDmg
	-- x superStructMult as it ends). Players caught in it are stopped for pvpCC s at most, once (PvP diminishing
	-- returns). x superMult at every rank.
	coeff = 0.3,
	cd = 100,
	radius = 32,
	duration = 4,
	tick = 0.5,
	status = "stun",
	statusDur = 0.7,
	pvpCC = 1,
	drag = 0,
	stasis = 0.5,
	endCoeff = 4.5,
	endStatus = "knockup",
	endStatusDur = 1,
	structDmg = 4000,
	structAtEnd = true,
	selfBuff = "speed",
	selfValue = 0.35,
	selfDur = 4,
	pts = 20,
	mods = { { name = "Wide Stop", mul = { radius = 1.2 } }, { name = "Quick Charge", mul = { cd = 0.85 } } },
	cap = { name = "Stopped Clock", set = { endCoeff = 6.0 } },
})

---------------------------------------------------------------------------
-- Dark (Mystic, 2026-11-21; nate: "For mystic we can go dark, time, space, reality, soul." and his 03:08Z approval
-- of "Summoned minions (shadow soldiers, plant creatures, bone minions)"): the hero commands the dark itself, not a
-- ninja's tricks (Shadow) or ghosts (Soul) or the stars (Space). Ink spikes that burst up out of a robot's own
-- shadow, a walk through the shade that goes further from a shadow pool, a legion of shadow soldiers (ink-bone
-- brutes with the capstone: cartoon ink skeletons, never gory), ink tendrils that drag robots in and hold them, a
-- wave of dread that sends robots running, a veil of darkness that blinds robots and hides sneaking heroes, a
-- siphon that drinks a robot's power to heal, and Nightfall: the block goes black, a horde of shadow soldiers rises
-- and a giant shadow hand comes down and crushes it. Server-run (CombatService, MinionService, DarkService,
-- Shared.DarkRules); every move has its own look (Config.Fx.paths.Dark, Config.FxMoves). New row fields:
--   shadeRange  a travel move cast from shade (StealthRules' sun test, a roof, the night, a Dark veil) goes this
--               many times as far (DarkService.inShade)
--   fear        a status: the robot runs from where the dread came from and holds its fire (EnemySim); on a
--               player it is a slow (pvpSlow), never longer than pvpCC
--   dark        a field that is darkness: sneaking heroes inside count as in shade (StealthService), players
--               inside see the dusk (one ColorCorrection, Fx.DarkFx)
--   drain       a share of the damage dealt to robots heals the caster (pvpDrain off players), at most drainCap of
--               max health a hit (Shared.DarkRules.drainHeal)
---------------------------------------------------------------------------
add(161, "GloomSpike", {
	set = "Dark",
	slot = "basic",
	name = "Gloom Spike",
	shape = "bolt",
	-- a blot of ink skims along the ground and a spike of shadow bursts up out of the robot's own shadow
	coeff = 0.55,
	cd = 0.5,
	range = 50,
	radius = 3,
	pts = 0,
})
add(162, "UmbraWalk", {
	travel = true,
	set = "Dark",
	slot = "skill",
	name = "Umbra Walk",
	shape = "dash",
	-- the hero sinks into its own shadow and rises out of another one further on; from shade (a building's shadow,
	-- under a roof, the night, a Pitch Veil) it walks half as far again; robots it passes under lose sight of it
	coeff = 0.6,
	cd = 9,
	range = 38,
	width = 5,
	time = 0.06,
	status = "blind",
	statusDur = 1.5,
	shadeRange = 1.5,
	pts = 9,
	mods = {
		{ name = "Long Walk", mul = { range = 1.3 } },
		{ name = "Deep Shade", add = { shadeRange = 0.3 } },
	},
	cap = { name = "Shadow Door", set = { recast = true } },
})
add(163, "UmbralLegion", {
	set = "Dark",
	slot = "skill",
	name = "Umbral Legion",
	shape = "place",
	-- a pool of ink splashes where it is aimed (coeff in radius) and three shadow soldiers climb out of it to fight
	-- the robots near you for minionDur s (Config.Minions.kinds.shade); Bone Legion: they rise as ink-bone brutes
	coeff = 0.5,
	radius = 8,
	range = 35,
	cd = 18,
	minions = "shade",
	minionCount = 3,
	minionDur = 14,
	minionCoeff = 0.12,
	pts = 13,
	mods = {
		{ name = "Fourth Rank", add = { minionCount = 1 } },
		{ name = "Long Night", add = { minionDur = 5 } },
	},
	cap = { name = "Bone Legion", set = { minions = "inkbone", minionCoeff = 0.2 } },
})
add(164, "InkGrasp", {
	charge = CHARGE, -- H2 charge-up power (the Dark path's: Storm's Ground Spark gave its charge up, 2026-11-21)
	set = "Dark",
	slot = "skill",
	name = "Ink Grasp",
	shape = "line",
	ground = true,
	-- ink tendrils lash out along the street, grab every robot on the way, drag it to the hero's feet and hold it
	-- there; the street they rip along cracks
	coeff = 1.1,
	cd = 9,
	range = 40,
	width = 7,
	status = "pull",
	statusDur = 0.6,
	status2 = "root",
	status2Dur = 1.2,
	pvpCC = 0.75,
	knockKind = "field", -- the tendrils drag robots in, never throw them off
	structDmg = 900,
	pts = 12,
	mods = {
		{ name = "Long Reach", mul = { range = 1.3 } },
		{ name = "Thick Ink", add = { status2Dur = 0.8 } },
	},
	cap = { name = "Crushing Grip", set = { status2 = "stun", status2Dur = 1.5 } },
})
add(165, "DreadPulse", {
	set = "Dark",
	slot = "skill",
	name = "Dread Pulse",
	shape = "nova",
	-- a wave of dread rolls out of the hero: eyes open in the dark all round and every robot it reaches runs for it,
	-- holding its fire (fear); a flagged hero caught in it is only slowed
	coeff = 0.6,
	cd = 14,
	radius = 16,
	status = "fear",
	statusDur = 2.5,
	pvpCC = 1,
	pvpSlow = 0.6,
	pts = 11,
	mods = {
		{ name = "Wide Dread", mul = { radius = 1.3 } },
		{ name = "Lasting Dread", add = { statusDur = 1 } },
	},
	cap = { name = "Frozen Dread", set = { status2 = "stun", status2Dur = 1 } },
})
add(166, "PitchVeil", {
	set = "Dark",
	slot = "skill",
	name = "Pitch Veil",
	shape = "field",
	at = "aim",
	-- a dome of living darkness: robots inside are blind (their shots go wide, they pick no one new), heroes who
	-- sneak inside it are in shade, and everyone inside sees the dusk
	coeff = 0.15,
	cd = 18,
	range = 40,
	radius = 16,
	duration = 6,
	tick = 0.5,
	status = "blind",
	statusDur = 0.7,
	dark = true,
	pts = 12,
	mods = {
		{ name = "Wide Veil", mul = { radius = 1.3 } },
		{ name = "Long Veil", add = { duration = 2 } },
	},
	cap = { name = "Choking Dark", mul = { coeff = 2 } },
})
add(167, "NightSiphon", {
	set = "Dark",
	slot = "skill",
	name = "Night Siphon",
	shape = "bolt",
	-- a stream of void drinks from one robot: it slows and sags while its power runs into the hero and heals it
	-- (drain of the damage, at most drainCap of max health a tick; less off a player)
	channel = 10, -- ticks (3 s)
	tick = 0.3,
	coeff = 0.32,
	cd = 12,
	range = 40,
	radius = 3.5,
	status = "slow",
	slow = 0.7,
	statusDur = 0.5,
	drain = 0.4,
	pvpDrain = 0.15,
	drainCap = 0.04,
	pvpCC = 1,
	pts = 11,
	mods = {
		{ name = "Deep Siphon", add = { drain = 0.15 } },
		{ name = "Long Siphon", add = { channel = 3 } },
	},
	cap = { name = "Hollow Out", set = { endCoeff = 1.2, endStatus = "stun", endStatusDur = 1 } },
})
add(168, "Nightfall", {
	set = "Dark",
	slot = "super",
	name = "Nightfall",
	shape = "field",
	at = "here",
	-- the Dark super (nate 2026-11-21: supers "crazy damage and destruction"): the block goes black round the hero.
	-- Robots inside are blind and bitten by the dark every tick, a horde of shadow soldiers climbs out of the ink
	-- (minions: they replace the hero's own older ones), and when the night ends a giant shadow hand comes down on
	-- the block: the end hit, the robots pinned flat, and the buildings and street crushed (structAtEnd: structDmg x
	-- superStructMult as it ends). Players caught under the hand are held pvpCC s at most. x superMult at every rank.
	coeff = 0.3,
	cd = 100,
	radius = 34,
	duration = 4.5,
	tick = 0.5,
	status = "blind",
	statusDur = 0.7,
	dark = true,
	minions = "shade",
	minionCount = 5,
	minionDur = 12,
	minionCoeff = 0.22,
	endCoeff = 5.0,
	endStatus = "stun",
	endStatusDur = 1.2,
	pvpCC = 1,
	structDmg = 4000,
	structAtEnd = true,
	pts = 20,
	mods = { { name = "Wide Night", mul = { radius = 1.2 } }, { name = "Quick Charge", mul = { cd = 0.85 } } },
	cap = { name = "Crushing Hand", set = { endCoeff = 6.5 } },
})
-- Sound (Elemental, 2026-11-21; nate: "I feel like we are missing shapeshifting, sound, energy, magnetism." He picked
-- Mix, which puts Sound under the Elemental, its seventh path). The hero is a walking speaker stack: a clap that
-- throws a ripple of air, a dash past the speed of sound that leaves a boom ring, a sub-bass drop that stuns
-- everything round the feet, a shriek that shatters glass and walls, a hum that finds a building's resonance until it
-- shakes itself apart, an echo pulse that sees robots through walls for the whole squad, a shield of sound that throws
-- shots back, and Bassquake: a giant speaker stack slams down and knocks robots flat in rings while every window and
-- wall in range shatters. Every hit shows a sound-wave ring and shakes the camera (Fx.SoundFx; Reduce motion turns
-- the shakes off). Every move has its own look (Config.Fx.paths.Sound, Config.FxMoves) and its own sound
-- (Config.Audio.moves). New row fields (CombatService, Shared.SoundRules):
--   xray        a nova that goes through walls for robots (players still need a clear line)
--   expose      robots hit take that much more damage for exposeDur s (robots only), and the caster's squad sees
--               them through walls for reveal s (Fx.SoundFx outlines)
--   rings       a field's ticks hit in growing rings: tick k reaches radius x k / rings (SoundRules.ringRadius), and
--               ringStruct breaks the buildings out to that ring each tick (a super's: x superStructMult)
---------------------------------------------------------------------------
add(169, "SonicClap", {
	set = "Sound",
	slot = "basic",
	name = "Sonic Clap",
	shape = "bolt",
	-- a clap of both hands throws a ripple of air down the aim
	coeff = 0.6,
	cd = 0.5,
	range = 50,
	radius = 3.5,
	pts = 0,
})
add(170, "Supersonic", {
	travel = true,
	set = "Sound",
	slot = "skill",
	name = "Supersonic",
	shape = "dash",
	-- past the speed of sound in a blink: a boom ring where the hero left, robots on the way thrown aside
	coeff = 0.9,
	cd = 9,
	range = 45,
	width = 7,
	time = 0.1,
	status = "knockback",
	knock = 10,
	pts = 9,
	mods = {
		{ name = "Mach Two", mul = { range = 1.3 } },
		{ name = "Wide Wake", add = { width = 3 } },
	},
	cap = { name = "Double Boom", set = { recast = true } },
})
add(171, "BassDrop", {
	set = "Sound",
	slot = "skill",
	name = "Bass Drop",
	shape = "nova",
	-- the hero stamps and the sub-bass drops: a deep thump round the feet stuns every robot in it and cracks the street
	coeff = 0.9,
	cd = 12,
	radius = 18,
	status = "stun",
	statusDur = 1.6,
	pvpCC = 1, -- a flagged hero is stunned a second at most (PvP diminishing returns still apply)
	structDmg = 900,
	pts = 12,
	mods = {
		{ name = "Deep Drop", add = { statusDur = 0.6 } },
		{ name = "Big Room", mul = { radius = 1.3 } },
	},
	cap = { name = "Sub Shock", set = { status2 = "knockup", status2Dur = 0.8 } },
})
add(172, "ShatterShriek", {
	charge = CHARGE, -- H2 charge-up power (Sound's one: hold to draw a deeper breath, a bigger shriek; Frost's Shatter gave its charge up)
	set = "Sound",
	slot = "skill",
	name = "Shatter Shriek",
	shape = "cone",
	-- a scream in a cone: robots reel (slowed), glass and walls in front shatter
	coeff = 1.2,
	cd = 8,
	range = 26,
	cone = 55,
	status = "slow",
	slow = 0.6,
	statusDur = 2,
	structDmg = 1500,
	pts = 11,
	mods = {
		{ name = "Long Shriek", mul = { range = 1.3 } },
		{ name = "Wide Shriek", mul = { cone = 1.3 } },
	},
	cap = { name = "Glass Breaker", set = { structDmg = 2400, status2 = "stun", status2Dur = 0.8 } },
})
add(173, "Resonance", {
	set = "Sound",
	slot = "skill",
	name = "Resonance",
	shape = "field",
	at = "aim",
	-- the destruction pillar: a hum is aimed at a building and finds its note; the walls shake and crack every tick
	-- (tickStruct), robots inside rattle (slowed), and when the hum peaks the whole spot shatters at once
	-- (structAtEnd: structDmg as it ends) and throws the robots up
	coeff = 0.25,
	cd = 14,
	range = 45,
	radius = 14,
	duration = 3,
	tick = 0.5,
	status = "slow",
	slow = 0.7,
	statusDur = 0.7,
	tickStruct = 200,
	structDmg = 2600,
	structAtEnd = true,
	endCoeff = 1.6,
	endStatus = "knockup",
	endStatusDur = 0.8,
	pts = 13,
	mods = {
		{ name = "Wide Hum", mul = { radius = 1.3 } },
		{ name = "Deep Hum", add = { endCoeff = 0.6 } },
	},
	cap = { name = "Breaking Point", set = { structDmg = 3600, tickStruct = 400 } },
})
add(174, "EchoPulse", {
	set = "Sound",
	slot = "skill",
	name = "Echo Pulse",
	shape = "nova",
	-- one ping and the echoes come back: every robot in range is found, walls or not (xray), outlined for the hero
	-- and its squad through walls for `reveal` s, and the found ones take `expose` more damage meanwhile
	coeff = 0.3,
	cd = 15,
	radius = 60,
	xray = true,
	expose = 0.12,
	exposeDur = 8,
	reveal = 8,
	pts = 10,
	mods = {
		{ name = "Far Echo", mul = { radius = 1.25 } },
		{ name = "Long Echo", add = { exposeDur = 4, reveal = 4 } },
	},
	cap = { name = "Sonar Lock", set = { expose = 0.25 } },
})
add(175, "SonicShield", {
	set = "Sound",
	slot = "skill",
	name = "Sonic Shield",
	shape = "buff",
	coeff = 0,
	-- a ringing dome of sound round the hero: hits land softer, and every robot shot that lands is thrown back at its
	-- robot (reflect: that share of the hit, HeroService.Reflected)
	cd = 18,
	buff = "mitigation",
	value = 0.3,
	duration = 5,
	reflect = 0.6,
	pts = 11,
	mods = {
		{ name = "Long Ring", add = { duration = 2 } },
		{ name = "Hard Ring", add = { value = 0.1 } },
	},
	cap = { name = "Feedback", set = { reflect = 1 } },
})
add(176, "Bassquake", {
	set = "Sound",
	slot = "super",
	name = "Bassquake",
	shape = "field",
	at = "here",
	-- the Sound super (nate 2026-11-21: supers "crazy damage and destruction"): a giant speaker stack slams down in
	-- the street and plays the drop. Four rings of bass roll out one after another (rings): each knocks the robots
	-- it reaches flat (knockup) and shatters every window and wall out to it (ringStruct x superStructMult); the
	-- landing itself breaks the block (structDmg x superStructMult) and the last beat lands on everything inside
	-- (endCoeff). Players caught in it are thrown once (pvpCC). x superMult at every rank.
	coeff = 1.2,
	cd = 100,
	radius = 34,
	duration = 3.2,
	tick = 0.8,
	rings = 4,
	status = "knockup",
	statusDur = 0.8,
	pvpCC = 1,
	structDmg = 3500,
	ringStruct = 1800,
	endCoeff = 3.5,
	endStatus = "knockup",
	endStatusDur = 1,
	pts = 20,
	mods = { { name = "Wide Stack", mul = { radius = 1.2 } }, { name = "Quick Charge", mul = { cd = 0.85 } } },
	cap = { name = "Encore", mul = { endCoeff = 1.6 } }, -- a mul: the super and rank scaling already sit on endCoeff
})

---------------------------------------------------------------------------
-- Morph (Shapeshifter, 2026-11-21; nate: a Shapeshifter "kinda like ant man + beast boy": Size is the ant-man half,
-- Morph the beast-boy half; his 03:04Z "I agree for tendrils and extra arms" and Everything Left 775: "A tendril
-- skill set (grab, lash, spike, wrap)"). The hero turns into original cartoon creatures for a few seconds at a time
-- (Config.Morph.forms: the Skyhawk, the Prowler, the Ramhorn, the Coilfin and the Chimera; PLACEHOLDER ART shells
-- built from parts by Fx.MorphFx) and grows living tendrils and extra arms out of its own body. Every form changes
-- how the hero moves (a speed, flight or swim buff the server's MoveGuard budgets) and what its basic does
-- (Shared.MorphRules.apply, the same sums on the server and the device); every change of form, in or out, is an
-- Adapt (Classes.Shapeshifter.passive). Beast stays a feral hero who fights with claws and roars as itself; Morph
-- becomes the animal. New row fields:
--   form, scale, formDur  a timed form on ANY shape (leap, dash, buff, field): HeroService.setForm, the Form
--                         attribute every device draws (one string a player: cheap), extras for formDur
--   waterForm, swim       Wild Wings: cast underwater it becomes the Coilfin instead (swim speed `swim` more)
--   diveStun, flurry      capstones read by the form's basic (MorphRules.apply: the hawk's dive stuns, the
--                         prowler's combo gains a pounce)
--   yank                  Tendril Grab: with no robot on the tendril it snatches the nearest car or prop near the
--                         aim to the hands (ThrowService.yank, then Basic swings it and a throw throws it)
--   adapt                 Many Arms: sprouting the arms is a change of shape too (an Adapt)
--   roar                  Chimera Stampede: its roar frightens the robots round it for `roar` s (the fear status)
---------------------------------------------------------------------------
add(177, "TendrilLash", {
	set = "Morph",
	slot = "basic",
	name = "Tendril Lash",
	shape = "arc",
	-- two living tendrils whip out of the forearms and sweep, the third crack a double lash; in a form it is that
	-- creature's attack instead (Config.Morph.forms[form].basic)
	coeff = 0.65,
	hits = { 0.6, 0.6, 1.0 },
	cd = 0.5,
	range = 13,
	cone = 110,
	pts = 0,
})
add(178, "WildWings", {
	travel = true,
	set = "Morph",
	slot = "skill",
	name = "Wild Wings",
	shape = "buff",
	coeff = 0,
	-- a cartoon morph burst and the hero is the Skyhawk: it flies (zeroG, the server's flight cap) and flies faster
	-- (speed), and its basic is a dive bomb onto the street below. Cast underwater it is the Coilfin instead, a
	-- long finned serpent that swims `swim` faster (the server's swim cap grows by the same share)
	zeroG = true,
	staminaFree = true,
	buff = "speed",
	value = 0.35,
	duration = 7,
	form = "hawk",
	scale = 1,
	waterForm = "coil",
	swim = 0.8,
	cd = 16,
	pts = 9,
	mods = {
		{ name = "Long Flight", add = { duration = 3 } },
		{ name = "Swift Wings", add = { value = 0.1, swim = 0.2 } },
	},
	cap = { name = "Talon Dive", set = { diveStun = 0.8 } },
})
add(179, "ProwlerShift", {
	set = "Morph",
	slot = "skill",
	name = "Prowler Shift",
	shape = "leap",
	-- the hero bursts into the Prowler, a striped cartoon big cat, mid-pounce: it lands on the aim (a stun round
	-- the paws, the street cracks) and stays a prowler for formDur s, faster, quicker to strike, its basic a claw
	-- combo
	coeff = 1.3,
	cd = 14,
	range = 32,
	radius = 9,
	status = "stun",
	statusDur = 0.6,
	form = "prowler",
	scale = 1,
	formDur = 12,
	extra = { { "speed", 0.25 }, { "attackSpeed", 0.2 } },
	pts = 12,
	mods = {
		{ name = "Long Prowl", add = { formDur = 5 } },
		{ name = "Wide Pounce", mul = { radius = 1.3 } },
	},
	cap = { name = "Claw Flurry", set = { flurry = 1 } },
})
add(180, "RamhornCharge", {
	set = "Morph",
	slot = "skill",
	name = "Ramhorn Charge",
	shape = "dash",
	-- the hero bursts into the Ramhorn, a heavy cartoon beast with curled horns, and charges: robots in the way are
	-- thrown aside and every wall on the path breaks (through: the buildings along it take the hit); it stays a
	-- ramhorn for formDur s, tougher, its basic a horn gore that smashes walls
	coeff = 1.5,
	cd = 12,
	range = 30,
	width = 7,
	time = 0.35,
	status = "knockback",
	knock = 18,
	structDmg = 2200,
	through = true,
	form = "ramhorn",
	scale = 1.15,
	formDur = 10,
	extra = { { "mitigation", 0.3 } },
	pts = 12,
	mods = {
		{ name = "Long Charge", mul = { range = 1.3 } },
		{ name = "Heavy Horns", mul = { structDmg = 1.4 } },
	},
	cap = { name = "Battering Ram", set = { status2 = "stun", status2Dur = 1 } },
})
add(181, "TendrilGrab", {
	charge = CHARGE, -- H2 charge-up power (the Morph path's: the Brawler's Haymaker gave its charge up, 2026-11-21)
	set = "Morph",
	slot = "skill",
	name = "Tendril Grab",
	shape = "bolt",
	-- one long tendril shoots out of the palm, sucks onto a robot and reels it in to the hero's feet, dazed; with no
	-- robot on it the tendril snatches the nearest car or prop by the aim into the hands (yank)
	coeff = 1.1,
	cd = 9,
	range = 45,
	radius = 4,
	status = "pull",
	statusDur = 0.6,
	status2 = "stun",
	status2Dur = 0.9,
	pvpCC = 0.75,
	knockKind = "field", -- the tendril reels robots in, never throws them off
	structDmg = 700,
	yank = true,
	pts = 12,
	mods = {
		{ name = "Long Reach", mul = { range = 1.3 } },
		{ name = "Tight Grip", add = { status2Dur = 0.6 } },
	},
	cap = { name = "Wrecking Swing", set = { endCoeff = 1.2 } },
})
add(182, "TendrilSnare", {
	set = "Morph",
	slot = "skill",
	name = "Tendril Snare",
	shape = "field",
	at = "aim",
	-- a bed of tendril spikes bursts up out of the street where it is aimed (the ground cracks), then the tendrils
	-- wrap every robot inside and squeeze (root, a hit each tick) and crush them at the end (endCoeff, a toss)
	coeff = 0.22,
	cd = 15,
	range = 40,
	radius = 10,
	duration = 3,
	tick = 0.5,
	status = "root",
	statusDur = 0.6,
	endCoeff = 1.4,
	endStatus = "knockup",
	endStatusDur = 0.8,
	structDmg = 1200,
	pvpCC = 0.75,
	pts = 12,
	mods = {
		{ name = "Wide Snare", mul = { radius = 1.3 } },
		{ name = "Long Squeeze", add = { duration = 1.5 } },
	},
	cap = { name = "Spike Bed", set = { tickStruct = 600 } },
})
add(183, "ManyArms", {
	set = "Morph",
	slot = "skill",
	name = "Many Arms",
	shape = "buff",
	coeff = 0,
	-- two more pairs of tendril arms sprout out of the hero's back: every basic combo throws `arms` extra punches,
	-- and a car or robot held in the hands is swung with the extra arms punching at once (hold and punch: the
	-- world swing hits harder, Config.Morph.arms); attacks come faster
	buff = "attackSpeed",
	value = 0.3,
	duration = 10,
	extra = { { "arms", 2 } },
	adapt = true,
	cd = 20,
	pts = 11,
	mods = {
		{ name = "Long Arms", add = { duration = 4 } },
		{ name = "Third Pair", set = { extra = { { "arms", 3 } } } },
	},
	cap = { name = "Hundred Fists", mul = { value = 2 } },
})
add(184, "ChimeraStampede", {
	set = "Morph",
	slot = "super",
	name = "Chimera Stampede",
	shape = "field",
	at = "self",
	-- the Morph super (nate 2026-11-21: supers "crazy damage and destruction"): the hero bursts into the Chimera, a
	-- giant cartoon creature of every form at once (the prowler's body, the ramhorn's horns, the skyhawk's wings,
	-- the coilfin's tail). Its roar frightens every robot round it (roar), each step tramples the street and the
	-- block round it (tickStruct every tick, robots knocked up), and when the form ends it rears up and slams down:
	-- the end hit, the robots stunned, and the buildings round it toppled (structAtEnd: structDmg x superStructMult).
	-- Players under it are held pvpCC s at most. x superMult at every rank.
	coeff = 0.25,
	cd = 100,
	radius = 26,
	duration = 8,
	tick = 0.5,
	status = "knockup",
	statusDur = 0.5,
	tickStruct = 900,
	buff = "mitigation",
	value = 0.4,
	form = "chimera",
	scale = 3,
	extra = { { "power", 0.15 }, { "speed", 0.2 } },
	giantStruct = 1.5,
	roar = 2,
	endCoeff = 3.5,
	endStatus = "stun",
	endStatusDur = 1.2,
	pvpCC = 1,
	structDmg = 4500,
	structAtEnd = true,
	pts = 20,
	mods = {
		{ name = "Wide Rampage", mul = { radius = 1.2 } },
		{ name = "Quick Charge", mul = { cd = 0.85 } },
	},
	cap = { name = "King of Beasts", set = { endCoeff = 6 } },
})
-- Reality (Mystic, 2026-11-21; nate: "For mystic we can go dark, time, space, reality, soul." Reality is the last of
-- those): the hero redraws the comic page the world is printed on. Ink pops out of comic panels, the hero steps
-- through a wall it unwrote (the wall itself takes no harm), robots are redrawn as squeaky rubber ducks for a few
-- seconds, a panel of the street is flipped upside down so robots fall up and crash back down, a car (or a boulder)
-- is sketched out of nothing and thrown, glitch cracks slice the air, a cardboard "what-if" copy of the hero lures
-- robots and bursts, and Page Tear: the page rips open over the block, everything inside is scribbled into harmless
-- doodles, then the page is redrawn: robots shatter into ink and the buildings fold like paper and collapse.
-- Server-run (CombatService, Shared.RealityRules); every move its own look (Config.Fx.paths.Reality, Config.FxMoves,
-- Fx.RealityFx). Numbered from 185, after the Shapeshifter's Morph path (177 to 184). New row
-- fields:
--   phase     a dash that goes through buildings (the wall is unwritten for a moment, never damaged); the hero's
--             own device rides it as a ghost (MoveController.phaseDash), never down into the street
--   toy       a status: the robot is redrawn as a harmless toy (toyLook: "duck" or "doodle" on devices) and can do
--             nothing but wobble (EnemySim); on a player it is only a slow (pvpSlow), never longer than pvpCC
--   conjure   a throw that needs nothing to lift: a sketched copy of a car or a boulder is drawn and thrown
--             (Shared.RealityRules.conjurePick)
--   pvpKind   the status a flagged player gets in place of the row's (Flip Panel's float is only a slow on players)
---------------------------------------------------------------------------
add(185, "PanelPop", {
	set = "Reality",
	slot = "basic",
	name = "Panel Pop",
	shape = "bolt",
	-- a little comic panel spins off the fingertips and pops on the robot in a burst of halftone dots
	coeff = 0.58,
	cd = 0.5,
	range = 50,
	radius = 3,
	pts = 0,
})
add(186, "UnrealStep", {
	travel = true,
	set = "Reality",
	slot = "skill",
	name = "Unreal Step",
	shape = "dash",
	phase = true,
	-- the hero turns into a pencil sketch and steps straight through whatever is in the way: the wall it walks
	-- through is unwritten for a moment and comes back untouched; robots it passes through are left as unfinished
	-- sketches (held a moment), and the street cracks where it steps back out of the page
	coeff = 0.6,
	cd = 9,
	range = 34,
	width = 5,
	time = 0.32,
	status = "root",
	statusDur = 0.8,
	pvpCC = 0.5,
	structDmg = 500,
	pts = 9,
	mods = {
		{ name = "Long Draft", mul = { range = 1.3 } },
		{ name = "Half-Drawn", add = { statusDur = 0.6 } },
	},
	cap = { name = "Second Draft", set = { recast = true } },
})
add(187, "RubberReality", {
	set = "Reality",
	slot = "skill",
	name = "Rubber Reality",
	shape = "place",
	-- a comic panel frame slams down where it is aimed and every robot inside is redrawn as a squeaky rubber duck for
	-- a few seconds: it can only wobble and squeak (toy); a flagged hero caught in it is only slowed
	coeff = 0.6,
	cd = 14,
	range = 40,
	radius = 9,
	status = "toy",
	statusDur = 3,
	toyLook = "duck",
	pvpCC = 0.75,
	pvpSlow = 0.6,
	structDmg = 700,
	pts = 12,
	mods = {
		{ name = "Bigger Bath", mul = { radius = 1.3 } },
		{ name = "Long Squeak", add = { statusDur = 1 } },
	},
	cap = { name = "Pop Goes the Duck", set = { endCoeff = 1.4 } },
})
add(188, "FlipPanel", {
	set = "Reality",
	slot = "skill",
	name = "Flip Panel",
	shape = "field",
	at = "aim",
	-- a box of the street is cut out like a comic panel and turned upside down: robots inside fall up and hang there
	-- (float) while it lasts, then it flips back and they crash down onto a street that cracks (endCoeff,
	-- structAtEnd); a flagged hero inside is only slowed
	coeff = 0.28,
	cd = 16,
	range = 40,
	radius = 12,
	duration = 3,
	tick = 0.5,
	status = "float",
	statusDur = 0.6,
	pvpKind = "slow",
	pvpSlow = 0.7,
	pvpCC = 0.6,
	endCoeff = 1.6,
	endStatus = "stun",
	endStatusDur = 0.8,
	structDmg = 1100,
	structAtEnd = true,
	pts = 12,
	mods = {
		{ name = "Bigger Panel", mul = { radius = 1.3 } },
		{ name = "Long Flip", add = { duration = 1 } },
	},
	cap = { name = "Hard Landing", mul = { endCoeff = 1.5 } },
})
add(189, "SketchDrop", {
	charge = CHARGE, -- H2 charge-up power (Reality's one, 2026-11-21)
	set = "Reality",
	slot = "skill",
	name = "Sketch Drop",
	shape = "throw",
	conjure = true,
	-- the hero sketches a car in the air (a boulder now and then; held to a full charge, a city bus), it fills in
	-- with colour and is hurled at the aim; it lands with a crash that wrecks the street and the walls round it, then
	-- crumples back into paper
	coeff = 1.7,
	cd = 10,
	range = 45,
	radius = 9,
	status = "knockback",
	knock = 10,
	structDmg = 1500,
	pts = 12,
	mods = {
		{ name = "Wide Crash", mul = { radius = 1.3 } },
		{ name = "Heavy Ink", add = { coeff = 0.3 } },
	},
	cap = { name = "Second Copy", set = { dropCoeff = 1.0, dropDelay = 1.2, dropRadius = 9 } },
})
add(190, "GlitchSlice", {
	set = "Reality",
	slot = "skill",
	name = "Glitch Slice",
	shape = "line",
	-- the hero chops the air and reality glitches along the line: a crack of shifted colour slices every robot on it,
	-- and a beat later the glitch snaps back and slices again (followUp); walls along it are cut
	coeff = 1.0,
	cd = 9,
	range = 40,
	width = 5,
	followUp = 0.6,
	status = "slow",
	slow = 0.6,
	statusDur = 1.5,
	pvpCC = 0.75,
	structDmg = 1200,
	through = true,
	pts = 11,
	mods = {
		{ name = "Long Glitch", mul = { range = 1.3 } },
		{ name = "Wide Glitch", mul = { width = 1.4 } },
	},
	cap = { name = "Corrupted", set = { status = "stun", statusDur = 1 } },
})
add(191, "WhatIfDouble", {
	set = "Reality",
	slot = "skill",
	name = "What-If Double",
	shape = "place",
	-- a cardboard cut-out of a what-if version of the hero pops up where it is aimed; every robot near goes for it
	-- (a decoy), and when its time is up it folds shut and bursts (dropCoeff), cracking the street
	coeff = 0.4,
	cd = 18,
	range = 30,
	radius = 6,
	decoy = 5,
	decoyRadius = 35,
	dropCoeff = 1.6,
	dropDelay = 5,
	dropRadius = 11,
	structDmg = 1000,
	pts = 11,
	mods = {
		{ name = "Longer What-If", add = { decoy = 2, dropDelay = 2 } },
		{ name = "Wide Lure", mul = { decoyRadius = 1.4 } },
	},
	cap = { name = "Paper Bomb", add = { dropCoeff = 1.0 } },
})
add(192, "PageTear", {
	set = "Reality",
	slot = "super",
	name = "Page Tear",
	shape = "field",
	at = "here",
	-- the Reality super (nate 2026-11-21: supers "crazy damage and destruction"): the comic page tears open over the
	-- block round the hero. Everything inside is scribbled into harmless doodles (toy) and bitten every tick, and
	-- when the tear closes the page is redrawn: every robot inside shatters into ink (the end hit) and the buildings
	-- fold like paper and collapse (structAtEnd: structDmg x superStructMult as it ends). Players caught in it are
	-- only slowed, never longer than pvpCC. x superMult at every rank.
	coeff = 0.3,
	cd = 100,
	radius = 34,
	duration = 4,
	tick = 0.5,
	status = "toy",
	statusDur = 0.7,
	toyLook = "doodle",
	pvpCC = 1,
	pvpSlow = 0.6,
	endCoeff = 5.2,
	endStatus = "stun",
	endStatusDur = 1.2,
	structDmg = 4500,
	structAtEnd = true,
	pts = 20,
	mods = { { name = "Wide Page", mul = { radius = 1.2 } }, { name = "Quick Charge", mul = { cd = 0.85 } } },
	cap = { name = "Final Draft", mul = { endCoeff = 1.3 } }, -- a mul: the super and rank scaling sit on endCoeff
})
-- Mimic (Shapeshifter, 2026-11-21; nate picked Mix for the paths plan, which listed the Shapeshifter's Size, Morph and
-- Mimic): the copycat. The hero is living quicksilver: it copies what it touches and what it fights. Its fist
-- stretches out like liquid metal, it pours along the street as a puddle, it wears a robot's own look so robots take it
-- for one of them, its skin turns to the brick, steel or water it touched, its arms reshape into blades (hammers at a
-- full charge), a mirror copy of a robot steps out of the ground to fight for it, it fires back the last attack that
-- hit it (or a skill an ally cast near it), and Grand Mimicry: a giant quicksilver copy of the strongest robot in
-- range rises and turns that robot's own attacks on the block. Server-run (CombatService, StealthService,
-- MinionService; the sums in Shared.MimicRules, the numbers in Config.Mimic); every move its own look
-- (Config.Fx.paths.Mimic, Config.FxMoves, Fx.MimicFx). Fair in PvP: nothing a player owns is copied (an echo copies
-- only the kind of hit, from a fixed table, and an ally's or attacker's path colour; never a weapon, a Robux item or
-- its stats), and a guise only fools robots. Numbered from 201 (193 to 200 are the Magnetism lane's). New row
-- fields:
--   guise           Robot Guise: the hero wears the nearest robot's look (Guise attribute) and robots take it for
--                   one of them (StealthService: quiet, seen only at a bump) until it attacks or is hit; its first
--                   attack out of the guise is an ambush (ambush more damage, ambushStun on its capstone)
--   skin            Material Skin: the skin comes from what is touched (Shared.MimicRules.pickSkin: water, a car,
--                   a wall, else the hero's own quicksilver), its buffs from Config.Mimic.skins; the basic changes
--                   with it (MimicRules.apply); shed on the capstone bursts the skin off round the hero at its end
--   bladeArms       Blade Arms: at a full charge the blades are hammers (MimicRules.armsPick: a stun, more wall damage)
--   echo            Echo Shot: the shot copies the last hit the hero took, or a skill an ally cast near it, within
--                   Config.Mimic.echo.memory s (MimicRules.echoFamily: shot, blast, slam or ally; capped by the table)
--   mimicGiant      Grand Mimicry: the giant copies the strongest robot (or boss) in range (r.mk: its kind's typeId)
---------------------------------------------------------------------------
add(201, "QuicksilverJab", {
	set = "Mimic",
	slot = "basic",
	name = "Quicksilver Jab",
	shape = "bolt",
	-- the forearm turns to liquid metal and the fist stretches out to the robot like a spring, then snaps back; in a
	-- Material Skin it is a fist of that skin (brick breaks walls, steel knocks back, water splashes: MimicRules.apply)
	coeff = 0.75,
	cd = 0.5,
	range = 28,
	radius = 2.5,
	pts = 0,
})
add(202, "LiquidSlide", {
	travel = true,
	set = "Mimic",
	slot = "skill",
	name = "Liquid Slide",
	shape = "dash",
	-- the hero melts into a puddle of quicksilver and pours along the street, under the robots in the way (they are
	-- tipped up into the air), and splashes back up into its shape at the end, the street cracking where it rises
	coeff = 0.8,
	cd = 8,
	range = 38,
	width = 6,
	time = 0.38,
	status = "knockup",
	statusDur = 0.7,
	pvpCC = 0.5,
	structDmg = 500,
	pts = 9,
	mods = {
		{ name = "Long Pour", mul = { range = 1.3 } },
		{ name = "Slick Street", add = { statusDur = 0.5 } },
	},
	cap = { name = "Quick Pour", mul = { cd = 0.65 } },
})
add(203, "RobotGuise", {
	set = "Mimic",
	slot = "skill",
	name = "Robot Guise",
	shape = "buff",
	coeff = 0,
	-- a scan line sweeps the nearest robot and the hero's skin ripples into its copy: its metal, its suit, its glowing
	-- eyes. Robots take the hero for one of them (they lose it and only notice at a bump) until it attacks or is hit;
	-- its first attack out of the guise lands as an ambush (ambush more). Players see the robot look only: it is a
	-- look, and a guise never hides a hero from a player
	buff = "guise",
	value = 1,
	duration = 10,
	guise = true,
	guiseRange = 45,
	ambush = 0.5,
	cd = 20,
	pts = 11,
	mods = {
		{ name = "Long Guise", add = { duration = 5 } },
		{ name = "Sharp Ambush", add = { ambush = 0.3 } },
	},
	cap = { name = "Inside Job", set = { ambushStun = 1.2 } },
})
add(204, "MaterialSkin", {
	set = "Mimic",
	slot = "skill",
	name = "Material Skin",
	shape = "buff",
	-- the hero slaps what is beside it (a wall, a car, the water; the ground cracks under the hand) and its skin turns
	-- to that stuff for a while: brick (tough, its jabs knock bricks out of walls), steel (tough and strong, its jabs
	-- knock robots back), water (attacks splash through it and its jabs splash), or its own quicksilver with nothing
	-- to touch (Config.Mimic.skins); robots round the slap are hit
	coeff = 0.9,
	radius = 8,
	structDmg = 900,
	skin = true,
	buff = "mitigation",
	value = 0.2,
	duration = 10,
	cd = 16,
	pts = 11,
	mods = {
		{ name = "Thick Skin", add = { duration = 4 } },
		{ name = "Hard Copy", add = { skinMult = 0.3 } },
	},
	cap = { name = "Shed Skin", set = { shed = 1.4 } },
})
add(205, "BladeArms", {
	charge = CHARGE, -- H2 charge-up power (the Mimic path's: the Marksman's Bank Shot (Ricochet) gave its charge up, 2026-11-21)
	set = "Mimic",
	slot = "skill",
	name = "Blade Arms",
	shape = "cone",
	bladeArms = true,
	-- both arms run into long liquid-metal blades and the hero spins through a scything cut in front; held to a full
	-- charge the blades swell into two huge hammers instead and it smashes down (a stun, the street and walls in
	-- front cave in: MimicRules.armsPick)
	coeff = 1.9,
	cd = 9,
	range = 14,
	cone = 120,
	status = "knockback",
	knock = 12,
	structDmg = 1300,
	pts = 12,
	mods = {
		{ name = "Long Blades", mul = { range = 1.3 } },
		{ name = "Heavy Hammers", mul = { structDmg = 1.4 } },
	},
	cap = { name = "Serrated Edge", set = { status2 = "slow", slow = 0.55, status2Dur = 2 } },
})
add(206, "MirrorDouble", {
	set = "Mimic",
	slot = "skill",
	name = "Mirror Double",
	shape = "place",
	-- a pane of liquid mirror cracks up out of the street where it is aimed (robots round it are hit) and a mirror
	-- copy of the hero steps out of it (nate 2026-11-22: its own body and look with a mirror shimmer over it) to fight
	-- beside it for minionDur s with the hero's own loadout moves at Config.Mimic.copy.share of their power
	-- (Config.Minions.kinds.mirror, Shared.MirrorCopy; the minions' budget and caps). Robots chase it and enemy
	-- players can hit it: at no health it pops into glass shards, at its end it melts back into quicksilver.
	-- Mirror Swirl (the capstone): three copies swirl round the hero first and the robots near it go for them
	coeff = 0.6,
	radius = 7,
	range = 30,
	cd = 20,
	structDmg = 800,
	minions = "mirror",
	minionCount = 1,
	minionDur = 12,
	minionCoeff = 0.6,
	pts = 12,
	mods = {
		{ name = "Twin Mirrors", add = { minionCount = 1 } },
		{ name = "Long Reflection", add = { minionDur = 5 } },
	},
	cap = { name = "Mirror Swirl", set = { minionCount = 3, copySwirl = true } },
})
add(207, "EchoShot", {
	set = "Mimic",
	slot = "skill",
	name = "Echo Shot",
	shape = "bolt",
	echo = true,
	-- the hero's palm ripples like a struck mirror and fires back the last attack that hit it (or a skill an ally
	-- cast near it): a robot's shot comes back as a stunning bolt, a bomb as a splash, a punch as a launching blow,
	-- an ally's skill in that ally's colours (Config.Mimic.echo.families: a fixed table, never a copy of what a
	-- player owns); with nothing to copy it is a plain quicksilver bolt
	coeff = 1.4,
	cd = 10,
	range = 50,
	radius = 4,
	status = "slow",
	slow = 0.7,
	statusDur = 1,
	pvpCC = 0.6,
	structDmg = 900,
	pts = 11,
	mods = {
		{ name = "Loud Echo", add = { coeff = 0.3 } },
		{ name = "Long Memory", add = { echoMemory = 6 } },
	},
	cap = { name = "Return to Sender", set = { echoBonus = 0.5 } },
})
add(208, "GrandMimicry", {
	set = "Mimic",
	slot = "super",
	name = "Grand Mimicry",
	shape = "field",
	at = "self",
	mimicGiant = true,
	-- the Mimic super (nate 2026-11-21: supers "crazy damage and destruction"): a scan line sweeps the block, and a
	-- giant quicksilver copy of the strongest robot in range (or the boss) pours up out of the street over the hero
	-- and turns that robot's own attacks on the robots round it: a hit every tick, the street and the block round it
	-- smashed (tickStruct), and when it ends it melts down in one huge splash: the end hit, the robots stunned and
	-- the buildings round it brought down (structAtEnd: structDmg x superStructMult). Players under it are held pvpCC
	-- s at most. x superMult at every rank.
	coeff = 0.4,
	cd = 100,
	radius = 30,
	duration = 6,
	tick = 0.75,
	status = "knockup",
	statusDur = 0.4,
	tickStruct = 800,
	endCoeff = 5,
	endStatus = "stun",
	endStatusDur = 1.2,
	pvpCC = 1,
	structDmg = 4500,
	structAtEnd = true,
	pts = 20,
	mods = {
		{ name = "Wide Mirror", mul = { radius = 1.2 } },
		{ name = "Quick Charge", mul = { cd = 0.85 } },
	},
	cap = { name = "Perfect Mimic", mul = { endCoeff = 1.3 } }, -- a mul: the super and rank scaling sit on endCoeff
})

---------------------------------------------------------------------------
-- Magnetism (Elemental, 2026-11-21; nate: "I feel like we are missing shapeshifting, sound, energy, magnetism." He
-- picked Mix, which puts Magnetism under the Elemental, its eighth path; id Magnet). The hero is a living magnet:
-- red and blue poles glow in its palms, field lines bend round it and iron filings spiral where it points. Robots
-- are machines, so this is the path that feels best against them: shots of spun iron that bite harder on metal, a
-- ride on a scrap-metal plate, a pull that drags robots (or, with none, the nearest car, lamp post or sign) in, a
-- polarity flip that slams two robots together, a ring of scrap orbiting the hero, a field that rips the armour
-- plates off and shows the endoskeleton, a repel wave that flings robots and street metal through walls
-- (ThrowService and ImpactService, inside their caps), and Iron Maelstrom: a vortex that drags every car and robot
-- in the block up into a crushing ball and hurls it down. Players are not metal: on a player each move is at most
-- its damage and a short pull or slow (pvpCC). New row fields (CombatService, ThrowService, Shared.MagnetRules):
--   metal        robots take that much more from it (machines); players nothing extra
--   pullMetal    with no robot in it, the nearest street thing in the cone (a car too) is pulled into the hands
--                (ThrowService.yank: then Basic swings it and a throw throws it)
--   flip         Polarity Flip: up to `flip` robots within flipRadius of the one hit are pulled into it over
--                flipTime s and all of them take clashCoeff (stun clashStun) where they meet; robots only
--   strip        robots inside the field lose their armour plates: they take that much more damage for stripDur s
--                and every device shows their endoskeleton meanwhile (EnemyRenderer.strip)
--   fling        Repel Wave: up to `fling` street things in the cone (cars too) are hurled along the aim and
--                smash through the walls they meet (ThrowService.fling, ImpactService.throwWall)
--   vortex       Iron Maelstrom: up to `vortex` cars and props in the radius are dragged up into the ball and come
--                down on the centre as the field ends (ThrowService.vortex: each one a throw's landing hit)
---------------------------------------------------------------------------
add(193, "LodestoneShot", {
	set = "Magnet",
	slot = "basic",
	name = "Lodestone Shot",
	shape = "bolt",
	-- a slug of iron filings spun tight between the palms, red pole forward, flies down the aim and bursts into
	-- filings on the hit; it bites harder on metal (robots)
	coeff = 0.6,
	cd = 0.5,
	range = 50,
	radius = 3,
	metal = 0.15,
	pts = 0,
})
add(194, "ScrapSurf", {
	travel = true,
	set = "Magnet",
	slot = "skill",
	name = "Scrap Surf",
	shape = "ride",
	ride = "surf",
	-- the hero yanks a plate of scrap metal out of the street, jumps on and surfs it on a cushion of magnetism (along
	-- streets, walls and water); the kick-off flings the robots round it aside
	coeff = 0.7,
	radius = 10,
	status = "knockback",
	knock = 10,
	speed = 100,
	duration = 5,
	cd = 12,
	pts = 9,
	mods = {
		{ name = "Long Surf", add = { duration = 2 } },
		{ name = "Fast Plate", mul = { speed = 1.2 } },
	},
	cap = { name = "Shrapnel Wake", set = { trail = 0.35, trailRadius = 7, tick = 0.5 } },
})
add(195, "Attract", {
	set = "Magnet",
	slot = "skill",
	name = "Attract",
	shape = "cone",
	-- the blue pole flares in an open palm: field lines bend through a cone and every robot in it is dragged in and
	-- slams into the others at the hero's feet (endCoeff when they arrive, a daze). With no robot in it the pull
	-- takes the nearest car, lamp post or sign in the cone into the hands instead (pullMetal)
	coeff = 0.5,
	cd = 9,
	range = 34,
	cone = 45,
	status = "pull",
	statusDur = 0.6,
	pvpCC = 0.6, -- a flagged hero is pulled a short way at most
	knockKind = "field", -- dragged in, never shoved off
	endCoeff = 0.9,
	status2 = "stun",
	status2Dur = 0.8,
	structDmg = 600,
	pullMetal = true,
	pts = 11,
	mods = {
		{ name = "Long Pull", mul = { range = 1.3 } },
		{ name = "Wide Pull", mul = { cone = 1.3 } },
	},
	cap = { name = "Iron Grip", set = { endCoeff = 1.5, status2Dur = 1.3 } },
})
add(196, "PolarityFlip", {
	set = "Magnet",
	slot = "skill",
	name = "Polarity Flip",
	shape = "bolt",
	-- a spark of polarity marks one robot red; the robots round it turn blue, and opposite poles attract: they are
	-- yanked into it and everything slams together with a clang (flip, clashCoeff), the street cracking under them
	coeff = 0.7,
	cd = 11,
	range = 50,
	radius = 4,
	status = "stun",
	statusDur = 0.7,
	pvpCC = 0.5,
	flip = 3,
	flipRadius = 22,
	flipTime = 0.55,
	clashCoeff = 1.5,
	clashStun = 1,
	structDmg = 1100,
	pts = 12,
	mods = {
		{ name = "Wide Field", mul = { flipRadius = 1.3 } },
		{ name = "Hard Clash", add = { clashCoeff = 0.4 } },
	},
	cap = { name = "Chain Reaction", set = { flip = 5, clashStun = 1.6 } },
})
add(197, "ScrapOrbit", {
	set = "Magnet",
	slot = "skill",
	name = "Scrap Orbit",
	shape = "field",
	at = "self",
	-- bolts, plates and hubcaps tear out of the street and orbit the hero in a ring: they soak up hits (a shield)
	-- and grind every robot that comes close
	coeff = 0.25,
	cd = 16,
	radius = 8,
	duration = 6,
	tick = 0.5,
	buff = "shield",
	value = 0.18,
	pts = 11,
	mods = {
		{ name = "Thick Ring", add = { value = 0.06 } },
		{ name = "Long Orbit", add = { duration = 2 } },
	},
	cap = { name = "Shrapnel Burst", set = { endCoeff = 1.4, endStatus = "knockback", endStatusDur = 0.5 } },
})
add(198, "PlateRipper", {
	set = "Magnet",
	slot = "skill",
	name = "Plate Ripper",
	shape = "field",
	at = "aim",
	-- the destruction pillar and the machines' bane: a churning field of red and blue rips the armour plates off
	-- every robot inside (strip: they take more for stripDur s, the endoskeleton shows), tears panels off the
	-- walls (tickStruct) and pins them slow
	coeff = 0.2,
	cd = 14,
	range = 45,
	radius = 14,
	duration = 3,
	tick = 0.5,
	status = "slow",
	slow = 0.6,
	statusDur = 0.7,
	strip = 0.2,
	stripDur = 6,
	tickStruct = 350,
	structDmg = 1200,
	pts = 13,
	mods = {
		{ name = "Wide Field", mul = { radius = 1.3 } },
		{ name = "Deep Strip", add = { stripDur = 3 } },
	},
	-- the torn plates fly back in at the end, a storm of scrap
	cap = { name = "Scrap Storm", set = { endCoeff = 1.6, strip = 0.3 } },
})
add(199, "RepelWave", {
	charge = CHARGE, -- H2 charge-up power (Magnetism's one: hold to build the field; the Swordsman's Rising Blade gave its charge up)
	set = "Magnet",
	slot = "skill",
	name = "Repel Wave",
	shape = "cone",
	-- both palms thrust and the red pole pushes: robots in the cone are hurled back through the walls behind them,
	-- and up to `fling` cars, lamp posts and signs in it fly down the aim and smash through what they meet
	coeff = 1.3,
	cd = 10,
	range = 28,
	cone = 60,
	status = "knockback",
	knock = 22,
	pvpCC = 0.5,
	structDmg = 1400,
	fling = 3,
	pts = 12,
	mods = {
		{ name = "Long Wave", mul = { range = 1.3 } },
		{ name = "Big Push", add = { knock = 6, fling = 1 } },
	},
	cap = { name = "Junk Cannon", set = { fling = 5, structDmg = 2200 } },
})
add(200, "IronMaelstrom", {
	set = "Magnet",
	slot = "super",
	name = "Iron Maelstrom",
	shape = "field",
	at = "aim",
	-- the Magnetism super (nate 2026-11-21: supers "crazy damage and destruction"): the hero lifts both arms and a
	-- vortex of field lines opens over the street. Every robot in the block is dragged into it (pull) and grinds in
	-- the swirl (coeff every tick), up to `vortex` cars and street things are torn loose and ride up into a crushing
	-- ball of scrap, the walls round it are stripped panel by panel (tickStruct), and as it ends the whole ball is
	-- hurled down on the centre: the landing wrecks the block (structDmg x superStructMult) and hits everything inside
	-- (endCoeff). Players caught in it are pulled a short way once (pvpCC). x superMult at every rank.
	coeff = 0.3,
	cd = 100,
	range = 60,
	radius = 34,
	duration = 3.4,
	tick = 0.5,
	status = "pull",
	pvpCC = 0.6,
	vortex = 6,
	tickStruct = 700,
	structDmg = 4800,
	structAtEnd = true,
	endCoeff = 4.6,
	endStatus = "knockup",
	endStatusDur = 1,
	pts = 20,
	mods = {
		{ name = "Wide Vortex", mul = { radius = 1.2 } },
		{ name = "Quick Charge", mul = { cd = 0.85 } },
	},
	cap = { name = "Crusher", mul = { endCoeff = 1.5 } }, -- a mul: the super and rank scaling already sit on endCoeff
})

---------------------------------------------------------------------------
-- Energy (Elemental, 2026-11-21; nate: "I feel like we are missing shapeshifting, sound, energy, magnetism." He
-- picked Mix, which puts Energy under the Elemental, its ninth path; id Energy). Raw kinetic and cosmic energy the
-- hero soaks up and lets go: magenta-white plasma, hexagon shields and kinetic shock rings, never Volt's lightning,
-- Light's prisms or the Martial Artist's ki. Numbers 209 to 216 (201 to 208 are kept for the Shapeshifter's Mimic
-- path). New row fields (CombatService, ThrowService, Shared.EnergyRules):
--   absorb       Kinetic Sink: while its `kinetic` buff lasts every hit the hero takes (after mitigation and PvP
--                compression: HeroService.damage) is stored, up to absorbFull x max health; the release (`burst`)
--                hits absorbMax harder at a full store (EnergyRules.releaseMult)
--   landCoeff    Pulse Bound: a second shock ring where the hero comes down (landRadius)
--   prime        Primed Pitch: the nearest car or prop by the hero is charged (it glows) and hurled at the aim, and
--                it detonates where it lands `prime` x harder (ThrowService, CombatService.primeHook); with nothing
--                in reach a raw ball of plasma flies instead (the plain blast)
--   cluster      Primed Pitch's capstone: the blast throws out that many sparks that burst round it (clusterCoeff)
--   hex          Hex Barrier: the wall's pieces are hexagon panels of hard energy (HexLook, Fx.EnergyFx)
--   overcharge   Burn Bright: while the buff lasts the hero's basic hits detonate (its value as a coeff over
--                overRadius; EnergyRules.overchargeHits picks which, at most overMax a cast)
---------------------------------------------------------------------------
add(209, "KineticBolt", {
	set = "Energy",
	slot = "basic",
	name = "Kinetic Bolt",
	shape = "bolt",
	-- a magenta-white orb of plasma snapped off the palm; it pops in a flat kinetic shock ring (and, while
	-- Overcharge lasts, detonates)
	coeff = 0.6,
	cd = 0.5,
	range = 50,
	radius = 3,
	pts = 0,
})
add(210, "PulseBound", {
	travel = true,
	set = "Energy",
	slot = "skill",
	name = "Pulse Bound",
	shape = "launch",
	-- the hero slams energy into the ground and bounds off it: a shock ring knocks the robots where it left, and a
	-- second ring goes off where it comes down (landCoeff)
	coeff = 0.8,
	cd = 10,
	up = 32,
	forward = 80,
	radius = 10,
	time = 0.75,
	status = "knockback",
	knock = 10,
	pvpCC = 0.4,
	landCoeff = 0.6,
	landRadius = 10,
	structDmg = 700,
	pts = 9,
	mods = {
		{ name = "Long Bound", mul = { forward = 1.3 } },
		{ name = "Big Rings", mul = { radius = 1.3, landRadius = 1.3 } },
	},
	cap = { name = "Pulse Chain", set = { recasts = 2 } },
})
add(211, "KineticSink", {
	set = "Energy",
	slot = "skill",
	name = "Kinetic Sink",
	shape = "buff",
	-- the hero opens up and drinks in every hit (a third less damage meanwhile); when the sink ends it all comes back
	-- out as a blast round it, the more it took the bigger (capped)
	coeff = 0,
	cd = 15,
	buff = "kinetic",
	value = 1,
	duration = 4,
	extra = { { "resist", 0.3 } },
	absorb = true,
	absorbFull = 0.5, -- a store of half the hero's max health is a full store
	absorbMax = 1.5, -- a full store hits 2.5 x
	burst = 1.2,
	radius = 14,
	knock = 14,
	pvpCC = 0.5,
	structDmg = 1300,
	pts = 11,
	mods = {
		{ name = "Deep Sink", add = { duration = 1.5 } },
		{ name = "Wide Release", mul = { radius = 1.3 } },
	},
	cap = { name = "Overflow", set = { absorbMax = 2.5, burst = 1.5 } },
})
add(212, "PrimedPitch", {
	set = "Energy",
	slot = "skill",
	name = "Primed Pitch",
	shape = "throw",
	prime = 1.6,
	-- the hero charges the nearest car, lamp post or chunk of street (it glows magenta) and pitches it at the aim:
	-- it detonates on impact, the blast wrecking the walls and street round it; nothing in reach, a ball of raw
	-- plasma flies instead
	coeff = 1.5,
	cd = 11,
	range = 50,
	radius = 10,
	status = "knockback",
	knock = 12,
	pvpCC = 0.5,
	structDmg = 1700,
	pts = 12,
	mods = {
		{ name = "Big Bang", mul = { radius = 1.3 } },
		{ name = "Hot Charge", add = { prime = 0.4 } },
	},
	cap = { name = "Cluster Charge", set = { cluster = 3, clusterCoeff = 0.5 } },
})
add(213, "EnergyLance", {
	charge = CHARGE, -- H2 charge-up power (Energy's one: hold to pour more into the lance; nothing gave its up, the cap is paths + 5 since 2026-11-21)
	set = "Energy",
	slot = "skill",
	name = "Energy Lance",
	shape = "line",
	-- both hands pull a spear of white-hot energy out of the air and hurl it: it pierces every robot down the line
	-- and through the walls (through), leaving a scorched trench
	coeff = 1.2,
	cd = 9,
	range = 60,
	width = 4,
	status = "stun",
	statusDur = 0.4,
	pvpCC = 0.3,
	through = true,
	structDmg = 1400,
	pts = 12,
	mods = {
		{ name = "Long Lance", mul = { range = 1.3 } },
		{ name = "Broad Lance", mul = { width = 1.4 } },
	},
	cap = { name = "Afterflash", set = { followUp = 0.6 } },
})
add(214, "HexBarrier", {
	set = "Energy",
	slot = "skill",
	name = "Hex Barrier",
	shape = "wall",
	hex = true,
	-- a wall of glowing hexagon panels snaps together in front of the hero and stops robot shots (never heroes);
	-- the hero keeps a little of it as a shield
	coeff = 0,
	cd = 16,
	range = 20,
	pieces = 3,
	duration = 6,
	selfShield = 0.08,
	pts = 10,
	mods = {
		{ name = "Wide Barrier", add = { pieces = 2 } },
		{ name = "Long Barrier", add = { duration = 3 } },
	},
	cap = { name = "Charged Hexes", set = { touchCoeff = 0.6 } },
})
add(215, "BurnBright", {
	set = "Energy",
	slot = "skill",
	name = "Burn Bright",
	shape = "buff",
	-- the hero burns bright: for a while its basic hits detonate (a burst of value x over overRadius at each, the
	-- street cracking) and it strikes a little faster
	coeff = 0,
	cd = 18,
	buff = "bright",
	value = 0.35,
	duration = 8,
	overcharge = true,
	overRadius = 7,
	overMax = 2,
	overStruct = 450,
	extra = { { "attackSpeed", 0.15 } },
	pts = 12,
	mods = {
		{ name = "Long Burn", add = { duration = 3 } },
		{ name = "Big Pops", mul = { overRadius = 1.3 } },
	},
	cap = { name = "Critical Mass", set = { value = 0.55, overMax = 3 } },
})
add(216, "GoNova", {
	set = "Energy",
	slot = "super",
	name = "Go Nova",
	shape = "field",
	at = "self",
	-- the Energy super (nate 2026-11-21: supers "crazy damage and destruction"): the hero rises white-hot and goes
	-- nova. Rings of energy race out from it one after another (rings: each tick one step further, the walls and the
	-- street out to it flattened, ringStruct x superStructMult), and as the light collapses the last blast throws
	-- everything up (endCoeff) and the block caves in (structAtEnd). The hero resists half the damage meanwhile.
	-- Players are knocked a short way at most (pvpCC). x superMult at every rank.
	coeff = 0.5,
	cd = 100,
	radius = 36,
	duration = 2.4,
	tick = 0.6,
	rings = 4,
	status = "knockback",
	knock = 14,
	pvpCC = 0.6,
	ringStruct = 1600,
	structDmg = 5000,
	structAtEnd = true,
	endCoeff = 4.8,
	endStatus = "knockup",
	endStatusDur = 1,
	selfBuff = "resist",
	selfValue = 0.5,
	selfDur = 2.6,
	pts = 20,
	mods = {
		{ name = "Wide Nova", mul = { radius = 1.2 } },
		{ name = "Quick Charge", mul = { cd = 0.85 } },
	},
	cap = { name = "Hypernova", mul = { endCoeff = 1.5 } }, -- a mul: the super and rank scaling already sit on endCoeff
})

---------------------------------------------------------------------------
-- Gale (Elemental, 2026-11-23; Update 2: "a new power set each season"; Everything Left 486): wind and air, the
-- Elemental's tenth path and the 28th set, id Gale. It opens from a FREE tier of the Hero Pass's season 2
-- (Riptide: Config.Pass, reward kind "path"; Abilities.passPaths), never a paid one, so nothing sold changes stats.
-- Breezy mint-white air with sky-white streaks: darts of packed air, a cyclone round the hero, an updraft that
-- throws robots up, a wall of pressure, a pocket of vacuum, a jet of wind to ride and a tornado that drags the
-- street with it (never Frost's snow, Tide's water or Space's stars). Numbers 217 to 224. New row fields
-- (CombatService, Shared.GaleRules):
--   swirl        Calm Eye: robots the cyclone hits are thrown round it and out (GaleRules.swirlDir: `swirl` is how
--                much of the throw is outward, the rest runs round the eye)
--   drift        Howling Funnel: the field travels down the aim at `drift` studs/s, at most driftMax studs
--                (GaleRules.driftAt: the server's centre and every device's funnel agree); its vortex cars and
--                props ride along and come down where the funnel ends (GaleRules.driftEnd)
---------------------------------------------------------------------------
add(217, "GustDart", {
	set = "Gale",
	slot = "basic",
	name = "Gust Dart",
	shape = "bolt",
	-- a spinning dart of packed air flicked off two fingers; it bursts in a puff of wind
	coeff = 0.6,
	cd = 0.5,
	range = 55,
	radius = 3,
	pts = 0,
})
add(218, "JetStream", {
	travel = true,
	set = "Gale",
	slot = "skill",
	name = "Jet Stream",
	shape = "ride",
	ride = "air",
	-- the hero leans into a roaring jet of wind and rides it through the sky; the wake it leaves shoves robots
	-- aside (trail, knockback)
	coeff = 0,
	speed = 115,
	duration = 4,
	cd = 10,
	trail = 0.2,
	trailRadius = 7,
	trailStatus = "knockback",
	knock = 8,
	pvpCC = 0.3,
	tick = 0.5,
	pts = 9,
	mods = { { name = "Long Jet", add = { duration = 2 } }, { name = "Fast Jet", mul = { speed = 1.2 } } },
	cap = { name = "Roaring Wake", set = { trail = 0.4, trailRadius = 10 } },
})
add(219, "CalmEye", {
	set = "Gale",
	slot = "skill",
	name = "Calm Eye",
	shape = "field",
	at = "self",
	-- a cyclone spins up round the hero, who stands in its still eye (a quarter less damage while it lasts);
	-- robots that come close are caught, whirled round it and flung out (swirl), the walls by it scoured
	coeff = 0.22,
	cd = 15,
	radius = 11,
	duration = 5,
	tick = 0.5,
	status = "knockback",
	knock = 7,
	pvpCC = 0.3,
	swirl = 0.45,
	buff = "resist",
	value = 0.25,
	tickStruct = 250,
	pts = 11,
	mods = {
		{ name = "Wide Eye", mul = { radius = 1.3 } },
		{ name = "Long Eye", add = { duration = 2 } },
	},
	cap = { name = "Eye Burst", set = { endCoeff = 1.4, endStatus = "knockback", endStatusDur = 0.5 } },
})
add(220, "Updraft", {
	set = "Gale",
	slot = "skill",
	name = "Updraft",
	shape = "field",
	at = "aim",
	-- a column of rising air bursts out of the street at the aim and throws every robot on it high into the air
	-- (knockup); they come crashing down as it dies (endCoeff)
	coeff = 0.5,
	cd = 11,
	range = 45,
	radius = 10,
	duration = 1.2,
	tick = 0.6,
	status = "knockup",
	statusDur = 1.2,
	pvpCC = 0.4,
	endCoeff = 0.9,
	structDmg = 900,
	pts = 11,
	mods = {
		{ name = "Wide Column", mul = { radius = 1.3 } },
		{ name = "High Lift", add = { statusDur = 0.5 } },
	},
	cap = { name = "Thermal Slam", set = { endCoeff = 1.5, endStatus = "stun", endStatusDur = 0.6 } },
})
add(221, "PressureFront", {
	charge = CHARGE, -- H2 charge-up power (Gale's one: hold to pack the air tighter; nothing gave its up, the cap is paths + 5)
	set = "Gale",
	slot = "skill",
	name = "Pressure Front",
	shape = "line",
	-- both palms shove and a wall of packed air rolls down the street: every robot in its width is hurled back
	-- and the shop fronts it meets blow in
	coeff = 1.5,
	cd = 10,
	range = 40,
	width = 14,
	status = "knockback",
	knock = 24,
	pvpCC = 0.5,
	structDmg = 1500,
	pts = 12,
	mods = {
		{ name = "Long Front", mul = { range = 1.3 } },
		{ name = "Wide Front", mul = { width = 1.3 } },
	},
	cap = { name = "Crushing Front", set = { structDmg = 2400, knock = 30 } },
})
add(222, "LowPressure", {
	set = "Gale",
	slot = "skill",
	name = "Low Pressure",
	shape = "field",
	at = "aim",
	-- the hero rips the air out of a spot at the aim: a pocket of vacuum drags every robot round it in (pull) and,
	-- as the air rushes back, they slam together, dazed (endCoeff, stun)
	coeff = 0.2,
	cd = 13,
	range = 45,
	radius = 14,
	duration = 2,
	tick = 0.5,
	status = "pull",
	pvpCC = 0.5,
	endCoeff = 1.3,
	endStatus = "stun",
	endStatusDur = 0.6,
	structDmg = 1100,
	pts = 12,
	mods = {
		{ name = "Wide Pocket", mul = { radius = 1.3 } },
		{ name = "Hard Rush", add = { endCoeff = 0.3 } },
	},
	cap = { name = "Implosion", set = { endCoeff = 1.9, structAtEnd = true } },
})
add(223, "FairWind", {
	set = "Gale",
	slot = "skill",
	name = "Fair Wind",
	shape = "buff",
	-- a steady wind gets behind the hero and every ally close by: they move faster, and the hero strikes faster
	coeff = 0,
	cd = 18,
	buff = "speed",
	value = 0.25,
	duration = 6,
	allies = true,
	radius = 20,
	extra = { { "attackSpeed", 0.15 } },
	pts = 10,
	mods = {
		{ name = "Long Wind", add = { duration = 3 } },
		{ name = "Strong Wind", add = { value = 0.1 } },
	},
	cap = { name = "Gale Force", set = { extra = { { "attackSpeed", 0.25 } } } },
})
add(224, "HowlingFunnel", {
	set = "Gale",
	slot = "super",
	name = "Howling Funnel",
	shape = "field",
	at = "aim",
	-- the Gale super (nate 2026-11-21: supers "crazy damage and destruction"): the hero spins a tornado down out of
	-- the sky at the aim. It howls down the street (drift), dragging every robot in reach into it (pull) and grinding
	-- them in the spin (coeff every tick), tearing up to `vortex` cars and street things loose to whirl with it, and
	-- stripping the walls it passes (tickStruct); as it dies it throws everything up (endCoeff, knockup) and drops
	-- the debris and the block where it ends (structAtEnd). Players are pulled a short way once (pvpCC). x superMult.
	coeff = 0.32,
	cd = 100,
	range = 50,
	radius = 22,
	duration = 4,
	tick = 0.5,
	drift = 9,
	driftMax = 36,
	status = "pull",
	pvpCC = 0.6,
	vortex = 5,
	tickStruct = 650,
	structDmg = 4800,
	structAtEnd = true,
	endCoeff = 4.6,
	endStatus = "knockup",
	endStatusDur = 1,
	pts = 20,
	mods = {
		{ name = "Wide Funnel", mul = { radius = 1.2 } },
		{ name = "Quick Charge", mul = { cd = 0.85 } },
	},
	cap = { name = "Category Five", mul = { endCoeff = 1.5 } }, -- a mul: the super and rank scaling already sit on endCoeff
})

---------------------------------------------------------------------------
-- Held beams and breaths (nate 2026-11-23, Everything Left 886: "add a heat ray vision ... and a frost breath
-- ... abilities"): a 9th move on Fire and on Frost, numbers 225 and 226 (appended, so every saved id and number
-- stays). Original names and looks. `sweep` marks a held channel (Shared.SweepRules, Config.Combat.sweep): it goes
-- off when the key goes down, follows the camera's aim while held (CombatAim) and stops on release; `hold` is the
-- most seconds one use may last. The server owns every hit, burn, freeze, cut and ice patch, and caps them.
--   sweep "heat"  a beam from the eyes along the aim: ticks `coeff` every `tick`, sets robots alight (burn
--                 seconds at burnCoeff a second), cuts the walls and ground it touches (tickStruct every structEvery
--                 s at the beam's end, capped a second) and builds heat; at the meter's top it overheats (a lockout)
--   sweep "frost" a cone breath from the mouth: ticks `coeff`, slows, and a robot kept in it `freezeAt` seconds
--                 freezes solid for `freezeDur` (stopped, an ice shell); a hard hit on a frozen robot shatters it
--                 for `shatter` x more; it ices the ground (slippery patches) and freezes water into walkable ice
---------------------------------------------------------------------------
add(225, "SearingGaze", {
	set = "Fire",
	slot = "skill",
	name = "Searing Gaze",
	shape = "line",
	sweep = "heat",
	eyes = true, -- always from the eyes (whatever BEAMS: HANDS / EYES says)
	-- the hero stares and a white-orange beam pours from both eyes: swept across a street it burns every robot it
	-- crosses, slices glowing cuts in the walls and scorches the road; held too long the eyes overheat
	coeff = 0.18, -- a tick (5 a second)
	tick = 0.2,
	cd = 3, -- short: the heat meter is the real limit
	range = 70,
	width = 2.5,
	hold = 4,
	burn = 2.5, -- seconds a robot burns after the beam leaves it
	burnCoeff = 0.25, -- a second while it burns
	tickStruct = 420, -- structure damage at the beam's end every structEvery s (Config.Combat.sweep caps it)
	structEvery = 0.4,
	structDmg = 420,
	pts = 13,
	mods = {
		{ name = "Long Gaze", mul = { range = 1.25 } },
		{ name = "White Heat", mul = { burnCoeff = 1.6 } },
	},
	cap = { name = "Slag Cutter", mul = { tickStruct = 1.6 } },
})
add(226, "RimeBreath", {
	set = "Frost",
	slot = "skill",
	name = "Rime Breath",
	shape = "cone",
	sweep = "frost",
	-- the hero draws a breath and blows a roaring cone of frost: robots in it slow, frost over and, kept in it,
	-- freeze solid in a shell of ice; the street it sweeps ices over and the water it touches freezes to walk on
	coeff = 0.18, -- a tick (4 a second)
	tick = 0.25,
	cd = 8,
	range = 26,
	cone = 40,
	hold = 3,
	status = "slow",
	slow = 0.5,
	statusDur = 0.6,
	pvpCC = 0.6, -- a player is only slowed, never frozen
	freezeAt = 1.25, -- seconds in the breath (a robot's chill fades when it is out of it)
	freezeDur = 3,
	shatter = 1.5, -- a hard hit on a frozen robot: +150% of that hit, and the ice breaks
	pts = 12,
	mods = {
		{ name = "Deep Chill", mul = { freezeAt = 0.7 } },
		{ name = "Long Breath", add = { hold = 1 } },
	},
	cap = { name = "Permafrost", add = { freezeDur = 1.5, shatter = 0.5 } },
})

local byNum = {}
local order = {}
for _, row in A do
	byNum[row.num] = row
end
-- in number order; a block of numbers kept for a path being built in another lane (the Sound path's 169 to 176,
-- 2026-11-21) is skipped until it lands, so every number still names one row
local nums = {}
for num in byNum do
	table.insert(nums, num)
end
table.sort(nums)
for _, num in nums do
	table.insert(order, byNum[num].id)
end

return {
	list = A,
	byNum = byNum,
	order = order,
	-- the 28 paths (nate, 2026-11-16; Beast and the Shapeshifter's Size 2026-11-21; Nature, Time, Dark, Sound, Morph,
	-- Reality, Magnetism, Mimic and Energy 2026-11-21; Gale 2026-11-23), in archetype order
	-- (Classes.paths); the 5 launch sets keep their ids
	sets = {
		"Volt",
		"Frost",
		"Fire",
		"Earth",
		"Tide",
		"Blade",
		"Gunslinger",
		"Gadgeteer",
		"Shadow",
		"Titan",
		"Martial",
		"Juggernaut",
		"Beast",
		"Pulse",
		"Mind",
		"Spirit",
		"Light",
		"Colossus",
		"Nature", -- 19th (2026-11-21), last so every older path index keeps its place
		"Time", -- 20th (the Mystic's fifth, 2026-11-21), last for the same reason
		"Dark", -- 21st (the Mystic's sixth, 2026-11-21), last for the same reason
		"Sound", -- 22nd (the Elemental's seventh, 2026-11-21), last for the same reason
		"Morph", -- 23rd (the Shapeshifter's second, 2026-11-21), last for the same reason
		"Reality", -- 24th (the Mystic's seventh, 2026-11-21), last for the same reason
		"Magnet", -- 25th (Magnetism, the Elemental's eighth, 2026-11-21), last for the same reason
		"Mimic", -- the Shapeshifter's third (2026-11-21), last for the same reason (the 26th)
		"Energy", -- 27th (Energy, the Elemental's ninth, 2026-11-21), last for the same reason
		"Gale", -- 28th (Gale, the Elemental's tenth, 2026-11-23: Hero Pass season 2's free path), last too
	},
	setName = {
		Volt = "Storm",
		Frost = "Frost",
		Fire = "Fire",
		Earth = "Earth",
		Tide = "Tide",
		Blade = "Swordsman",
		Gunslinger = "Marksman", -- was Gunslinger (the Rogue rework, 2026-11-21: same id)
		Gadgeteer = "Engineer", -- was Gadgeteer (the Rogue rework, 2026-11-21: same id)
		Shadow = "Trickster", -- was Shadow (the Rogue rework, 2026-11-21: same id)
		Titan = "Brawler",
		Martial = "Martial Artist",
		Juggernaut = "Juggernaut",
		Beast = "Beast",
		Colossus = "Size",
		Pulse = "Space", -- was Gravity (the rework, 2026-11-21: same id)
		Mind = "Mind",
		Spirit = "Soul", -- was Spirit (the rework, 2026-11-21: same id)
		Light = "Light",
		Nature = "Nature",
		Time = "Time",
		Dark = "Dark",
		Sound = "Sound",
		Morph = "Morph",
		Reality = "Reality",
		Energy = "Energy",
		Gale = "Gale",
		Magnet = "Magnetism",
		Mimic = "Mimic",
	},
	setColor = {
		Volt = { 120, 210, 255 },
		Frost = { 190, 235, 255 },
		Fire = { 255, 120, 40 },
		Earth = { 150, 115, 70 },
		Tide = { 40, 150, 255 },
		Blade = { 255, 70, 90 },
		Gunslinger = { 255, 200, 70 },
		Gadgeteer = { 90, 230, 160 },
		Shadow = { 120, 80, 200 },
		Titan = { 255, 150, 60 },
		Martial = { 255, 225, 120 },
		Juggernaut = { 150, 160, 175 },
		Beast = { 160, 205, 55 },
		Colossus = { 230, 90, 60 },
		Pulse = { 190, 120, 255 },
		Mind = { 255, 110, 210 },
		Spirit = { 110, 255, 230 },
		Light = { 255, 250, 200 },
		Nature = { 60, 185, 80 }, -- leaf green (Earth is brown stone, Beast yellow-green)
		Time = { 225, 190, 110 }, -- old brass and sand (Light is pale cream, Martial warm yellow)
		Dark = { 100, 40, 150 }, -- deep ink violet (Shadow is a lighter blue-purple, Space a pale lilac)
		Sound = { 225, 70, 255 }, -- a speaker's neon violet (Space is lilac, Mind pink; Volt and Tide stay blue)
		Morph = { 20, 190, 160 }, -- chameleon teal (Soul is pale aqua, the Engineer mint, Beast yellow-green)
		Energy = { 250, 40, 225 }, -- hot plasma magenta (its accent a white-hot pink; Reality is deeper, Mind softer, Sound violet)
		Reality = { 240, 40, 140 }, -- pop-art magenta ink (Mind is a soft pink; its accent is comic yellow)
		Magnet = { 235, 45, 55 }, -- a horseshoe magnet's red pole (its accent the blue pole; Blade is pinker, Fire orange)
		Mimic = { 180, 192, 220 }, -- liquid quicksilver (Juggernaut is a darker steel grey, Frost a pale ice blue)
		Gale = { 170, 240, 200 }, -- breezy mint-white air (Frost is ice blue, Soul aqua, the Engineer a deeper mint)
	},
	-- paths that open from a Hero Pass reward (2026-11-23, Update 2: "a new power set each season"): the season whose
	-- FREE track gives it (Config.Pass, reward kind "path"; never a paid tier, so nothing sold changes stats). Until a
	-- player claims it the path cannot be picked in the creator or borrowed (AbilityRules.pathOwned); a hero already on
	-- it keeps it. Claimed paths stay forever (profile.pass.paths), past the season too.
	passPaths = { Gale = 2 },
	-- Mostly one path (nate, 2026-11-16): the main path is open from level 1; from level 15 a hero may learn up
	-- to 5 skills from other paths of the same archetype. The basic and the super are always the main path's.
	borrowLevel = 15,
	borrowMax = 5,
	-- nate 2026-11-21 03:07Z (card "Let a hero borrow 1 or 2 skills from another class?": "Yes, up to 2 from any
	-- class"): from crossLevel a hero may also learn skills from any other archetype's paths, at most crossMax of
	-- them, counted inside borrowMax; the basic and the super stay the main path's
	crossLevel = 25,
	crossMax = 2,
	-- nate 2026-11-24 (card, option "Borrowed skills hit at 80%"): a skill borrowed from another archetype deals this
	-- share of its normal damage (same-archetype borrows keep full damage), so a borrow gains at most about 40%
	crossDamage = 0.8,
	-- a free archetype or path change, once, before this level
	pathChangeBefore = 10,
	loadoutCap = 52, -- the four skills may total at most 52 points; the super is a fixed 20 outside it
	superPts = 20,
	-- skill slots by level (spec: Levels: 2 slots at 1, slot 3 at 5, slot 4 at 10, super at 20)
	slotLevels = { 1, 1, 5, 10 },
	superLevel = 20,
	secondLoadoutLevel = 15,
	-- ranks (spec: Skill points, ranks and respec)
	rankPoints = { 1, 1, 2, 2, 3 },
	rankCredits = { 100, 250, 600, 1400, 3200 },
	superRankPoints = { 2, 3, 4 },
	superRankCredits = { 300, 900, 2400 }, -- spec: Sinks
	rankCoeff = 0.10, -- rank 2: +10% coeff
	-- nate 2026-11-21 ("the supers need to feel more important too those abilities should do crazy damage"): every
	-- super's damage coefficients x superMult at every rank (AbilityRules.effective)
	superMult = 1.6,
	rankCooldown = 0.08, -- rank 4: -8% cooldown
	pointsPerLevel = 1,
	respecCooldown = 600,
	-- every new hero starts with its set's basic and these two skills learned at rank 1
	starter = {
		Volt = { "ChainLightning", "DashStrike" },
		Frost = { "FreezeBeam", "FrostNova" },
		Titan = { "GroundSlam", "ShoulderCharge" },
		Pulse = { "Pull", "Repulse" },
		Blade = { "FlashStep", "CrescentWave" },
		Fire = { "FlameJets", "FireWhip" },
		Earth = { "RockRide", "MudWave" },
		Tide = { "WaveSurf", "Geyser" },
		Gunslinger = { "RecoilJump", "Ricochet" },
		Gadgeteer = { "Hoverboard", "TurretDrop" },
		Shadow = { "ShadowStep", "ChainSickle" },
		Martial = { "SkyStep", "KiBlast" },
		Juggernaut = { "Unstoppable", "ShockwaveStomp" },
		Colossus = { "GiantStride", "BoulderFist" },
		Beast = { "Pounce", "PrimalRoar" },
		Mind = { "PsiPlatform", "Telekinesis" },
		Spirit = { "SpiritRide", "GuardianRush" },
		Light = { "LightRail", "PrismBeam" },
		Nature = { "PetalGlide", "SproutBrood" },
		Time = { "SkipAhead", "FrozenMoment" },
		Dark = { "UmbraWalk", "UmbralLegion" },
		Sound = { "Supersonic", "BassDrop" },
		Energy = { "PulseBound", "KineticSink" },
		Morph = { "WildWings", "ProwlerShift" },
		Reality = { "UnrealStep", "RubberReality" },
		Magnet = { "ScrapSurf", "Attract" },
		Mimic = { "LiquidSlide", "MaterialSkin" },
		Gale = { "JetStream", "Updraft" },
	},
	defaultLoadout = {
		set = "Volt",
		basic = "ZapBolt",
		skills = { "ChainLightning", "DashStrike" },
		super = nil,
	},
	-- Awakening (nate, 2026-11-16): a meter fills from fighting; when full, 15 s of power for every hero
	awakening = {
		-- nate's card 2026-11-27 ("Every 2-3 min"): 100 -> 250 with the same gains, an Awakening about every 2.7 min of
		-- incident play at level 15 (2.0 at 40) and about 2 a boss fight, instead of most of every fight (polish pass 41)
		max = 250,
		gain = { basicHit = 1.5, skillHit = 4, superHit = 8, kill = 6, hurtPerPct = 0.5 },
		duration = 15,
		damage = 0.20, -- +20% damage
		cooldownRate = 1.35, -- skill cooldowns run 35% faster
		superCharge = 0.5, -- the super's cooldown is halved when used while awakened
		superCoeff = 0.30, -- a super cast while awakened hits 30% harder
		superRadius = 1.15, -- and reaches 15% wider (Awakening.boostSuper; the device draws the same size)
		pvpDamage = 0.10, -- halved in PvP (M8)
		-- the power-up form (nate 03:06Z, Everything Left 799; the look is Fx.AuraFx.form, Config.Creator.formLooks):
		-- Awakening powers the hero up through the form's tiers, one every `formStep` s, up to the highest tier whose
		-- `formAt` hero level the hero has reached (level 1: tier 1, 15: tier 2, 35: tier 3). Looks only, no stats.
		formAt = { 1, 15, 35 },
		formStep = 1.2,
		-- (polish pass 41) hits and kills fill the meter only within this many seconds of a hit on a real foe (a
		-- robot, a boss's body or objective, an incident's object, a flagged player): never from training dummies, the
		-- HQ boss sim or Mirror Double copies alone (Awakening.fighting, CombatService.gainFor)
		fightWindow = 1.5,
	},
	-- Team-up combos (spec: 6 at launch): two supers within 3 s and 30 studs
	combos = {
		window = 3,
		distance = 30,
		-- (polish pass 18, 2026-11-26) the combo's reward: robot kills pay no Credits or Renown of their own, so the
		-- 10 s window raises what fighting robots does pay: every Credit and Renown reward for the street work in
		-- `actions` (incidents, rescues, contracts, sunken caches and rescues) finished inside it is x `mult`, for
		-- everyone in the combo (Awakening.comboPay, EconomyService.reward); each combo also pays a small one-time
		-- Renown bonus, renown[1] + renown[2] x hero level (x Economy.scale.renown, the rookie boost too), at most
		-- `perHour` a player an hour (Awakening.comboRenownOk) so two friends cannot farm it
		bonusTime = 10,
		-- (polish pass 41) the combo pays (the window and the Renown bonus) only with a real foe (a robot, a boss's part,
		-- a site's object, a flagged player) within this many studs of where the supers were cast: High Noon's 120,
		-- the longest super's reach (Awakening.foeNear). Supers traded in a safehouse or at the HQ pay nothing.
		foeReach = 120,
		reward = {
			mult = 1.25,
			actions = { incident = true, rescue = true, contract = true, deepCache = true, deepRescue = true },
			renown = { 20, 1.5 },
			perHour = 6,
			hour = 3600,
		},
		-- (polish pass 18) the device's hint: a squadmate's or nearby hero's super landed within `distance` studs in
		-- the last `window` s and yours is ready: a pulsing ring on SUPER and a small "COMBO!" chip (Hud)
		hint = { pulse = 0.9 },
		-- (polish pass 18) every one of the 28 paths combos: each path is in one family (the archetypes, the
		-- Elemental split into its sky and its ground halves); any two supers that are not a named pair below make
		-- their families' combo (`families`, keyed by the two family ids in `familyOrder` order, joined by "+"), and two
		-- supers of the same path make `same`. Named pairs (`pairs`) stay the specials and win. `look`: the path whose
		-- effects (FxPlan's element, FxLib's burst) draw it ("self": the caster's own path). Damage stays under the
		-- named pairs' (coeff 1.6 to 2.4, the specials 1.2 to 3.0); a blast on a flagged player counts as a super.
		familyOf = {
			Volt = "Sky",
			Gale = "Sky",
			Sound = "Sky",
			Energy = "Sky",
			Magnet = "Sky",
			Frost = "Ground",
			Fire = "Ground",
			Earth = "Ground",
			Tide = "Ground",
			Nature = "Ground",
			Blade = "Edge",
			Gunslinger = "Edge",
			Gadgeteer = "Edge",
			Shadow = "Edge",
			Titan = "Might",
			Martial = "Might",
			Juggernaut = "Might",
			Beast = "Might",
			Pulse = "Arcane",
			Mind = "Arcane",
			Spirit = "Arcane",
			Light = "Arcane",
			Time = "Arcane",
			Dark = "Arcane",
			Reality = "Arcane",
			Colossus = "Shift",
			Morph = "Shift",
			Mimic = "Shift",
		},
		familyOrder = { "Sky", "Ground", "Edge", "Might", "Arcane", "Shift" },
		same = { id = "TwinSurge", name = "Twin Surge", radius = 16, coeff = 1.8, look = "self" },
		families = {
			["Sky+Sky"] = {
				id = "TempestCrown",
				name = "Tempest Crown",
				radius = 18,
				coeff = 1.8,
				status = "stun",
				statusDur = 1,
				look = "Volt",
			},
			["Ground+Ground"] = {
				id = "Wildfront",
				name = "Wildfront",
				radius = 18,
				coeff = 1.8,
				status = "slow",
				slow = 0.4,
				statusDur = 3,
				look = "Tide",
			},
			["Edge+Edge"] = {
				id = "Crossfire",
				name = "Crossfire",
				radius = 14,
				coeff = 2.2,
				status = "stun",
				statusDur = 0.8,
				look = "Gunslinger",
			},
			["Might+Might"] = {
				id = "DoubleImpact",
				name = "Double Impact",
				radius = 16,
				coeff = 2.2,
				status = "knockup",
				statusDur = 1,
				look = "Juggernaut",
			},
			["Arcane+Arcane"] = {
				id = "EclipseCircle",
				name = "Eclipse Circle",
				radius = 18,
				coeff = 1.6,
				status = "stun",
				statusDur = 1.2,
				look = "Dark",
			},
			["Shift+Shift"] = {
				id = "Stampede",
				name = "Stampede",
				radius = 16,
				coeff = 2.0,
				status = "knockback",
				knock = 12,
				statusDur = 1,
				look = "Morph",
			},
			["Sky+Ground"] = {
				id = "Thunderhead",
				name = "Thunderhead",
				radius = 18,
				coeff = 1.8,
				status = "slow",
				slow = 0.5,
				statusDur = 3,
				look = "Gale",
			},
			["Sky+Edge"] = {
				id = "LightningDraw",
				name = "Lightning Draw",
				radius = 14,
				coeff = 2.2,
				status = "stun",
				statusDur = 1,
				look = "Energy",
			},
			["Sky+Might"] = {
				id = "ShockwaveSlam",
				name = "Shockwave Slam",
				radius = 16,
				coeff = 2.0,
				status = "knockup",
				statusDur = 1,
				look = "Sound",
			},
			["Sky+Arcane"] = {
				id = "IonHalo",
				name = "Ion Halo",
				radius = 18,
				coeff = 1.6,
				status = "pull",
				look = "Magnet",
			},
			["Sky+Shift"] = {
				id = "CycloneRider",
				name = "Cyclone Rider",
				radius = 16,
				coeff = 1.8,
				status = "knockback",
				knock = 12,
				statusDur = 1,
				look = "Volt",
			},
			["Ground+Edge"] = {
				id = "ThornVolley",
				name = "Thorn Volley",
				radius = 14,
				coeff = 2.0,
				status = "root",
				statusDur = 1.5,
				look = "Nature",
			},
			["Ground+Might"] = {
				id = "FaultLine",
				name = "Fault Line",
				radius = 16,
				coeff = 2.2,
				status = "knockup",
				statusDur = 1,
				look = "Earth",
			},
			["Ground+Arcane"] = {
				id = "SpiritTide",
				name = "Spirit Tide",
				radius = 18,
				coeff = 1.6,
				status = "slow",
				slow = 0.4,
				statusDur = 3,
				look = "Spirit",
			},
			["Ground+Shift"] = {
				id = "EmberStampede",
				name = "Ember Stampede",
				radius = 16,
				coeff = 1.8,
				status = "knockback",
				knock = 12,
				statusDur = 1,
				look = "Fire",
			},
			["Edge+Might"] = {
				id = "BreakerRush",
				name = "Breaker Rush",
				radius = 14,
				coeff = 2.4,
				status = "stun",
				statusDur = 1,
				look = "Martial",
			},
			["Edge+Arcane"] = {
				id = "PhantomCut",
				name = "Phantom Cut",
				radius = 16,
				coeff = 2.0,
				status = "blind",
				statusDur = 2,
				look = "Shadow",
			},
			["Edge+Shift"] = {
				id = "CopycatAmbush",
				name = "Copycat Ambush",
				radius = 14,
				coeff = 2.2,
				status = "stun",
				statusDur = 1,
				look = "Mimic",
			},
			["Might+Arcane"] = {
				id = "HammerOfHours",
				name = "Hammer of Hours",
				radius = 16,
				coeff = 2.0,
				status = "stun",
				statusDur = 1.2,
				look = "Time",
			},
			["Might+Shift"] = {
				id = "GiantStomp",
				name = "Giant Stomp",
				radius = 18,
				coeff = 2.2,
				status = "knockup",
				statusDur = 1,
				look = "Colossus",
			},
			["Arcane+Shift"] = {
				id = "MirrorMaze",
				name = "Mirror Maze",
				radius = 16,
				coeff = 1.6,
				status = "blind",
				statusDur = 2,
				look = "Reality",
			},
		},
		pairs = {
			{
				sets = { "Frost", "Volt" },
				id = "Storm",
				name = "Storm",
				radius = 20,
				coeff = 2.0,
				status = "slow",
				slow = 0.5,
				statusDur = 3,
			},
			{ sets = { "Titan", "Pulse" }, id = "Landslide", name = "Landslide", radius = 18, coeff = 3.0 },
			{
				sets = { "Volt", "Pulse" },
				id = "IonWell",
				name = "Ion Well",
				radius = 16,
				coeff = 1.5,
				status = "stun",
				statusDur = 1.5,
			},
			{
				sets = { "Frost", "Titan" },
				id = "GlacierThrow",
				name = "Glacier Throw",
				radius = 12,
				coeff = 2.2,
				status = "root",
				statusDur = 2,
			},
			{
				sets = { "Frost", "Pulse" },
				id = "Whiteout",
				name = "Whiteout",
				radius = 18,
				coeff = 1.2,
				status = "slow",
				slow = 0.4,
				statusDur = 3,
			},
			{
				sets = { "Volt", "Titan" },
				id = "ThunderFist",
				name = "Thunder Fist",
				radius = 16,
				coeff = 2.5,
			},
			-- Blade pairs (added with the set)
			{ sets = { "Blade", "Volt" }, id = "StormEdge", name = "Storm Edge", radius = 18, coeff = 2.4 },
			{
				sets = { "Blade", "Frost" },
				id = "IceBloom",
				name = "Ice Bloom",
				radius = 16,
				coeff = 2.0,
				status = "root",
				statusDur = 1.5,
			},
			{
				sets = { "Blade", "Titan" },
				id = "SkyBreaker",
				name = "Sky Breaker",
				radius = 16,
				coeff = 2.8,
				status = "knockup",
				statusDur = 1,
			},
			{
				sets = { "Blade", "Pulse" },
				id = "VoidCut",
				name = "Void Cut",
				radius = 20,
				coeff = 2.2,
				status = "pull",
			},
		},
	},
	-- status effect caps (spec: CC duration x Resolve; PvP diminishing returns in M8)
	status = { knockupHeight = 8, floatHeight = 6, pullSpeed = 40 },
}
