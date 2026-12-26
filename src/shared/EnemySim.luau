--!strict
-- EnemySim: machine enemies as plain data (spec: Enemies). The server runs it at World.Tick 10 Hz with at
-- most 40 AI updates per frame (the rest wait their turn) and replicates positions with EnemyBuffer; Lune
-- runs it headless in the tests. No Roblox instances in here.
-- Every enemy is a humanoid robot (nate, 2026-11-16); `ai` in Config.Enemies picks its brain:
--   flyer  (Spark Trooper) hovers, chases and strafes while firing 3-shot bursts
--   thief  (Burglar Bot) runs from heroes between loot spots; cornered, it turns and fires a laser
--   sneak  (Sneak Bot) cloaks for 4 s, circles behind the hero and backstabs; a little way off it winds up a
--          lunge (WP6: it shows itself, a lane shows on the ground, red eyes), then dashes down the lane and
--          strikes. The lunge is a breaker against a hero's block; a light hit, a stun or a knock in the
--          wind-up (an interrupt) cuts it off
--   brute  (Brute Bot) walks in, plants, shows a 0.8 s warning ring, then slams
--   sentry (Sentry) planted; turns 90 degrees/s, fires when lined up; its shield flickers every 6 s
--   guard  (Warden) blocks hits from the front; a flank hit breaks the guard and stuns it. The Shield
--          Bearer is a guard too: its riot shield blocks every front hit and covers the robots behind it
-- The nine new types (nate, 2026-11-17; each has `on` in Config.Enemies, a type with on = false never spawns):
--   captain  (Captain) hangs back, fires a sidearm and rallies robots near it (harder hits, faster); when it
--            falls, the robots it rallied are slowed
--   sniper   (Sniper) keeps far, shows a laser on its hero, locks the aim, then fires one heavy round
--   bomber   (Bomber) lobs grenades at the hero's spot (a ring shows where), the blast leaves a burning patch
--   medic    (Medic Unit) repairs the most damaged robot near it with a beam, standing behind it
--   swarm    (Swarmer) small fast robots in packs that surround a hero, lunge and nip
--   mimic    (Mimic) dressed as a citizen (no hit target) until a hero is close, then an ambush strike
--   grappler (Grappler) hooks a hero (a flier too) and pulls it down to itself, then punches
--   the Interceptor is a flyer that hunts only heroes in the air and fires a net that drops them
-- The famous fakes and the evil twin (nate's lore, build plan step 4; Config.Enemies `fake`, Shared.FakeRules):
-- robots in a famous hero's look, mini-boss tier, on the brains above with a few added moves:
--   Radiant  (flyer) light bolts in bursts, and a dive: a ring under its hero, then it drops there and strikes
--   Bulwark  (brute) a tower shield (guard), the shield slam, every 3rd slam a wide shockwave, and a charge
--            down a lane at a hero farther off
--   Skylance (sniper) a short sighting line, a thrown spear, then a dash to one side
--   the evil twin takes its hero's path's style (FakeRules.twinCfg): blaster (flyer), gunner (sniper with
--   dashes), lobber (bomber), striker (sneak), duelist (sneak with no cloak) or smasher (brute with the charge
--   and shockwave). A fake's face cracks (an "unmask" event, EXTRA.unmasked) once its health falls to
--   Config.Enemies.fakes.crack.
-- Status effects from heroes (Status): stun, root, slow, knockup, float, pull, blind, taunt, fear (Dark, 2026-11-21: it runs and holds its fire), toy (Reality, 2026-11-21: a harmless toy, it only wobbles).
-- States on the wire: 1 Patrol, 2 Chase, 3 Attack, 4 Flee, 5 Dead.
-- Enemies are machines only and never hurt citizens (spec: Choices baked in).
-- Stealth (nate, 2026-11-21, Config.Stealth, Shared.StealthRules): a QUIET hero (sneaking or cloaked, not loud)
-- is never picked by distance: a robot must see it (its cone, the dark, shade, cover) or hear it (EnemySim.noise).
-- Each robot's awareness: 0 unaware, 1 suspicious ("?", it turns and walks to look), 2 alerted ("!", it calls the
-- robots near it, then fights). A loud hero is picked by distance as before, and a decoy with a lure radius draws
-- robots from that far. Events "aware" (level 1 or 2, the hero) for the "?" and "!" over its head.
-- Underwater (Config.Deep): `sea` robots (Diver, Anchor, Torpedo Sentry) spawn near a swimming hero from
-- Deep.mix and stay in the water; land robots never walk into it. opts.water(x, y, z) says what is water.

local Formulas = if script then require(script.Parent.Formulas) else (require :: any)("./Formulas")
local Status = if script then require(script.Parent.Status) else (require :: any)("./Status")
local FakeRules = if script then require(script.Parent.FakeRules) else (require :: any)("./FakeRules")
local StealthRules = if script
	then require(script.Parent.StealthRules)
	else (require :: any)("./StealthRules")

local TimeRules = if script then require(script.Parent.TimeRules) else (require :: any)("./TimeRules")
local DarkRules = if script then require(script.Parent.DarkRules) else (require :: any)("./DarkRules")
local HitFeel = if script then require(script.Parent.HitFeel) else (require :: any)("./HitFeel")
-- the smart hero-fighter brain for enemy heroes (2026-12-18; Config.Duel): a robot with e.duel fights through it
local DuelSim = if script then require(script.Parent.DuelSim) else (require :: any)("./DuelSim")
local SquadSim = if script then require(script.Parent.SquadSim) else (require :: any)("./SquadSim")
-- robots that lost limbs keep coming (2026-12-25, nate's overhaul doc 3D; Config.Brawl.limbs)
local LimbSim = if script then require(script.Parent.LimbSim) else (require :: any)("./LimbSim")
local GetUp = if script then require(script.Parent.GetUp) else (require :: any)("./GetUp")
local DifficultyRules = if script
	then require(script.Parent.DifficultyRules)
	else (require :: any)("./DifficultyRules")
local EnemySim = {}

EnemySim.PATROL, EnemySim.CHASE, EnemySim.ATTACK, EnemySim.FLEE, EnemySim.DEAD = 1, 2, 3, 4, 5

-- The second flags byte on the wire (EnemyBuffer `extra`): what the new robot types are doing
--   aim      a Sniper's laser is on a hero (the AIM event names the hero)
--   rally    a Captain's rally is on this robot (hits harder, moves faster)
--   disguise a Mimic still dressed as a citizen (not a hit target, no health bar)
--   mend     a Medic Unit is repairing a robot (the MEND event names it)
--   lunge    a Swarmer is lunging, or a Sneak Bot (WP6)
--   hooked   a Grappler's hook is out
--   unmasked a famous fake's or an evil twin's face has cracked (lore step 4)
--   sus      suspicious of a quiet hero: the "?" over its head (stealth, 2026-11-21)
EnemySim.EXTRA =
	{ aim = 1, rally = 2, disguise = 4, mend = 8, lunge = 16, hooked = 32, unmasked = 64, sus = 128 }
EnemySim.UNAWARE, EnemySim.SUSPICIOUS, EnemySim.ALERTED = 0, 1, 2

-- The windup flag on the wire (Status.BITS.windup: red eyes and the rising whine), for the client's telegraphs
EnemySim.WINDUP_BIT = Status.BITS.windup

-- Hit flags returned by damage (sent to clients so a blocked hit reads)
EnemySim.HIT, EnemySim.BLOCKED, EnemySim.BROKE = 0, 1, 2

-- lx, lz: the hero's facing (for backstabs). Optional for old callers. solo: a hero alone in a story scene of
-- its own (the prologue: its own hero id): only robots with the same solo key see it, and it sees only them.
export type Hero = {
	id: number,
	x: number,
	y: number,
	z: number,
	alive: boolean,
	lx: number?,
	lz: number?,
	solo: number?,
	-- stealth (Config.Stealth): quiet (sneaking or cloaked, not loud: robots must see or hear it), vis (how far it
	-- is seen, StealthRules.visibility), cloak (the Rogue's cloak: a bump only), lure (a Rogue's decoy: robots this
	-- far come to look)
	quiet: boolean?,
	vis: number?,
	cloak: boolean?,
	lure: number?,
	-- what the duel brain reads (HeroService.simHeroes): when it last attacked, whether it is blocking, its health share
	atk: number?,
	blk: boolean?,
	hp: number?,
}

export type Enemy = {
	id: number,
	kind: string,
	cfg: any,
	ai: string,
	typeId: number,
	level: number,
	x: number,
	y: number,
	z: number,
	vx: number,
	vy: number,
	vz: number,
	yaw: number,
	homeX: number,
	homeY: number,
	homeZ: number,
	wpX: number,
	wpY: number,
	wpZ: number,
	wpUntil: number,
	health: number,
	maxHealth: number,
	state: number,
	target: number?,
	nextTick: number,
	lastTick: number,
	burstLeft: number,
	nextShot: number,
	nextBurst: number,
	fleeUntil: number,
	fled: boolean,
	orbitDir: number,
	orbitFlip: number,
	alive: boolean,
	lastHeroNear: number,
	-- (polish pass 5, playing together) a boss's threat tally (hero id -> { damage, at }) and when it next looks; when a
	-- chasing robot next looks for a less crowded hero
	threat: { [number]: { number } }?,
	aggroAt: number?,
	rebalAt: number?,
	status: Status.Book,
	liftBase: number?,
	flags: number,
	-- robot timers
	windupUntil: number, -- brute slam or guard sweep coming
	nextMelee: number,
	cloakUntil: number,
	nextCloak: number,
	shieldUntil: number,
	nextShield: number,
	guardBrokenUntil: number,
	corneredUntil: number,
	lastX: number,
	lastZ: number,
	scripted: boolean?,
	-- a story robot no hero can touch yet (fix-flow, 2026-11-19: the prologue's rooftop Skylance until the
	-- scripted fight): no damage, status, knock, launch or grab, and never a hit candidate
	untouchable: boolean?,
	noDash: boolean?, -- a story boss script moves it: its own sidestep is off
	-- (polish pass 4) a story boss script's lane warning: it stands where its lane starts until then (still fights),
	-- so the dash at the strike runs down the lane every device drew
	braceUntil: number?,
	throws: number?, -- throws made (a thrower sidesteps every `dash.every`)
	plantUntil: number?, -- planted after a throw until then (it does not back away)
	exposedUntil: number?, -- an opening: hits deal exposedMult until then
	exposedMult: number?,
	hard: DifficultyRules.Mult?, -- (2026-12-25) its share of the difficulty curve at its level (Config.Difficulty)
	dmgMult: number?, -- the opening's drones: 0 never attacks back, 0.35 a weak one
	hitLife: number?, -- the opening's drones: any hit takes this share of its health (2 hits, 4 hits)
	tag: number?, -- the incident, contract site or event that spawned it
	-- (polish pass 44) one of the open Deep's sea robots, kept near swimming heroes (EnemySim.populate's `opts`)
	ambient: boolean?,
	-- the prologue (nate's playtest 2026-11-18: kid-proof, nothing from the live world): a solo robot belongs to
	-- one hero's story scene; it targets only heroes with the same solo key, and ordinary robots never target
	-- a solo hero (EnemySim.step hands each robot only the heroes it may see). A phased mission robot's key is its
	-- phase's (Shared.PhaseRules.key: negative), so the same rule keeps a private run's robots to its own party.
	solo: number?,
	-- a room it may never leave, { x0, x1, z0, z1, yMax? } (the prologue's subway chamber: no dashing or flying
	-- through its walls); clamped after every think
	bounds: { number }?,
	-- the nine new types
	extra: number, -- EnemySim.EXTRA bits on the wire
	nextSpecial: number, -- the next rally, aim, grenade, hook, net or lunge
	rallyUntil: number, -- a Captain's rally is on this robot until then
	rallyBy: number?, -- which Captain
	aimUntil: number, -- a Sniper's laser is on aimHero until then (0: not aiming)
	aimHero: number?,
	lockX: number?, -- the locked aim point
	lockY: number?,
	lockZ: number?,
	disguised: boolean, -- a Mimic still dressed as a citizen
	stalkSince: number, -- when a disguised Mimic first saw a hero
	mates: boolean?, -- (polish pass 34) a site Mimic that has had a squad of its own fight near it
	loneT: number?, -- (polish pass 34) seconds a lone site Mimic has had a hero in sight
	ambush: boolean, -- the Mimic's first strike is still to come
	lungeUntil: number, -- a Swarmer's or a Sneak Bot's lunge
	lungeX: number,
	lungeZ: number,
	mendUntil: number, -- a Medic's beam is on (the patient) until then
	patient: number?,
	nextMendEvent: number,
	hookUntil: number, -- a Grappler's hook is out
	airSeen: number, -- an Interceptor: the last moment its hero was in the air
	-- the famous fakes and the evil twin (lore step 4)
	move: string?, -- the move its windup ends in: "slam", "shock", "charge", "dive" or "lunge" (a Sneak Bot)
	slams: number, -- slams so far (every Nth is a shockwave)
	unmasked: boolean, -- its face has cracked
	path: string?, -- an evil twin's power path
	-- an evil twin's gap closer in its hero's mobility (cfg.travel; Everything Left 695): "wind" then "air"
	tv: { [string]: any }?,
	nextTravel: number?,
	nextDodge: number?,
	hurtAt: number?, -- the last hit that did damage (a twin's sidestep answers it)
	flinchUntil: number?, -- (polish pass) a hit's flinch: no new attack until then (EnemySim.flinches)
	flinchReady: number?, -- the next flinch may come from then
	waitHero: Hero?, -- (polish pass) a hero in sight with robots enough on it: this one circles, waiting its turn
	-- knockback by move (nate's playtest 2026-11-19): a launch along an arc (EnemySim.launch), and a hero's hold
	-- on it (Config.Throw.swing: grabbed while stunned, carried and swung; the server moves it)
	launch: Launch?,
	held: number?,
	-- stealth (2026-11-21): awareness (EnemySim.UNAWARE, SUSPICIOUS, ALERTED), suspicion 0..1, the quiet hero it is
	-- on, the spot it looks at and until when
	aware: number,
	sus: number,
	susHero: number?,
	lookX: number?,
	lookZ: number?,
	lookUntil: number,
	alertAt: number, -- when it was last alerted (a called robot gets a moment to pick its hero)
	susAt: number?, -- (polish pass 35) when its "?" came up from unaware (sight then needs awareness.grace s to alert)
	boss: boolean?, -- a mission's boss robot (MissionService): never a stealth takedown
	-- an enemy hero on the duel brain (Shared.DuelSim, Config.Duel) and its damage over its robot's
	duel: any?,
	duelPower: number?,
	-- limbs lost (Shared.LimbRules bits; LimbSim), who tore them, what that costs its damage and speed
	limbs: number?,
	limbBy: number?,
	limbDmg: number?,
	limbSpeed: number?,
	-- the last floor it stood on in good order (Shared.GetUp: a thrown robot always gets back up somewhere it can stand)
	okX: number?,
	okY: number?,
	okZ: number?,
}

-- A robot flying from a hit: along (dx, dz) for `total` studs at `speed`, `lift` high at the middle, from the
-- floor height it left (base). ghost: studs left inside a building it broke into (heights ignored there);
-- entry: where it went in (it comes back out there if the building does not let it through); fall: its fall
-- speed once the arc has ended above the ground. src: the hero whose hit launched it.
export type Launch = {
	dx: number,
	dz: number,
	total: number,
	moved: number,
	lift: number,
	speed: number,
	base: number,
	src: number?,
	ghost: number,
	entryX: number?,
	entryZ: number?,
	fall: number?,
	-- hit feel (EL 839, 2026-11-23; Config.Combat.feel): y0 the height it left from (a juggle pops it from where it
	-- is, easing down to base over the arc), pops the juggles this air time, stage 0 the throw, 1 a bounce, 2 a slide
	y0: number?,
	pops: number?,
	stage: number?,
	-- getting up (2026-12-25, Shared.GetUp): it scrambles from where it came down to a floor it can stand on
	rise: { fx: number, fy: number, fz: number, tx: number, ty: number, tz: number, t: number }?,
	age: number?, -- seconds in the air (a throw always ends: Config.Brawl.ragdoll)
	through: number?, -- buildings it went through this throw
	maxThrough: number?, -- the most it may (a hero's level: Config.Brawl.growth.buildings); nil: THROUGH_MAX
	spike: boolean?, -- driven straight down (an air finish): the landing is the spike's
}

-- A plain strike on its way (EL 839): lands `at` on hero `hero` if it is still in `reach`; back: a Sneak Bot's stab
-- from behind (its swing event's flag)
export type Tell = {
	e: Enemy,
	hero: number,
	coeff: number,
	cc: { [string]: any }?,
	at: number,
	reach: number,
	back: boolean?,
}

export type Shot = {
	x: number,
	y: number,
	z: number,
	vx: number,
	vy: number,
	vz: number,
	life: number,
	damage: number,
	enemyId: number,
	radius: number,
	home: number?, -- a torpedo: the hero it turns after
	turn: number?, -- radians per second it can turn
	sea: boolean?, -- a sea robot's torpedo: it pops at the surface (EnemySim.torpedoDone)
	style: number?, -- drawn as: 1 a sniper round, 2 a net, 3 a grappling hook, 4 a power path's shot (a fake's)
	cc: string?, -- a crowd control the hit puts on the hero (the Interceptor's net)
	ccTime: number?,
	ccValue: number?,
	pull: { x: number, y: number, z: number, reel: number, time: number }?, -- a Grappler's hook
	solo: number?, -- its robot's solo key (the prologue's, or a phase's: Shared.PhaseRules): it hits only heroes with it
}

-- solo: whose wall it is (its hero's key): it stops only shots with the same key (a private run's shots go
-- through an outsider's ice wall, and the other way round)
-- warp: a Space portal's id (Portal Gate, the rework 2026-11-21): the shot it stops is swallowed and the server
-- fires it back out of the other portal (EnemyService.warpHook)
export type Blocker = {
	x: number,
	y: number,
	z: number,
	r: number,
	untilT: number,
	solo: number?,
	warp: number?,
}

-- A Bomber's grenade in the air (lands at `at`) and the burning patch it leaves
export type Bomb = {
	x: number,
	y: number,
	z: number,
	at: number,
	r: number,
	damage: number,
	enemyId: number,
	zone: any?,
	zoneDamage: number,
	solo: number?, -- its robot's key: it hurts only heroes with it
}
export type Zone = {
	x: number,
	y: number,
	z: number,
	r: number,
	untilT: number,
	nextTick: number,
	tick: number,
	damage: number,
	enemyId: number,
	solo: number?,
}

export type Sim = {
	config: any,
	enemies: { Enemy },
	byId: { [number]: Enemy },
	shots: { Shot },
	blockers: { Blocker },
	drags: { TimeRules.Zone }, -- Time (2026-11-21): Dilation Dome and Zero Hour slow or stop shots inside them
	bombs: { Bomb },
	zones: { Zone },
	events: { any },
	nextId: number,
	cursor: number,
	now: number,
	lastStep: number,
	heightAt: (x: number, z: number, y: number?) -> number, -- y: the asker's height (mission pockets)
	water: (x: number, y: number, z: number) -> boolean, -- underwater play space (Shared.DeepLayout)
	-- the underside of a roof over (x, z) above height y, or nil for open sky (a tunnel's or a room's ceiling
	-- in a pocket: fliers stay under it, so a tunnel wall is a wall to them too)
	ceilingAt: (x: number, z: number, y: number) -> number?,
	waterTop: number, -- sea robots keep below this
	heroMeta: { [number]: { nextSpawn: number, seen: number? } },
	rngNext: () -> number,
	ticksLastStep: number,
	-- (robot, x, y, z, dx, dz, distance, exit) a launched robot meets a building's wall (exit: leaving one it broke
	-- into); true when the wall broke and it may fly on through (the server's ImpactService; tests fake it)
	wallHit: ((Enemy, number, number, number, number, number, number, boolean) -> boolean)?,
	-- (robot, x, feetY, z, speed) a launched robot came down on open ground (not stopped by a wall), speed the faster
	-- of its throw and its fall (2026-11-21: the server marks the ground, CraterService; tests fake it)
	landHit: ((Enemy, number, number, number, number) -> ())?,
	-- (robot, x, feetY, z, src) a robot spiked out of the air hit the ground (2026-12-25, Config.Brawl.air.spike)
	spikeHit: ((Enemy, number, number, number, number?) -> ())?,
	launched: { Enemy },
	-- plain strikes showing their wind-up before they land (Config.Enemies.melee.tell, EL 839)
	tells: { Tell },
	dark: number, -- stealth: 0 day to 1 night (the server sets it from WorldClock; shortens every sight cone)
}

local function dist3(ax: number, ay: number, az: number, bx: number, by: number, bz: number): number
	local dx, dy, dz = ax - bx, ay - by, az - bz
	return math.sqrt(dx * dx + dy * dy + dz * dz)
end

local function dist2(ax: number, az: number, bx: number, bz: number): number
	local dx, dz = ax - bx, az - bz
	return math.sqrt(dx * dx + dz * dz)
end

local function wrapAngle(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end

-- yaw 0 faces -Z (Roblox's forward); yaw grows toward -X
local function yawTo(dx: number, dz: number): number
	return math.atan2(-dx, -dz)
end

local function yawDir(yaw: number): (number, number)
	return -math.sin(yaw), -math.cos(yaw)
end

-- opts.heightAt(x, z): roof or ground height there (the city), opts.random(): 0..1 (seeded in tests),
-- opts.ceilingAt(x, z, y): the ceiling over a spot in a pocket (nil: open sky)
function EnemySim.new(config: any, opts: { [string]: any }?): Sim
	local o = opts or {}
	local seed = 12345
	local function lcg(): number
		seed = (seed * 1103515245 + 12345) % 2147483648
		return seed / 2147483648
	end
	return {
		config = config,
		enemies = {},
		byId = {},
		shots = {},
		blockers = {},
		drags = {},
		bombs = {},
		zones = {},
		events = {},
		nextId = 1,
		cursor = 1,
		now = 0,
		lastStep = 0,
		heightAt = o.heightAt or function()
			return 0
		end,
		water = o.water or function()
			return false
		end,
		ceilingAt = o.ceilingAt or function(): number?
			return nil
		end,
		waterTop = (if config.World then config.World.coast.waterY else 0) - 3,
		heroMeta = {},
		rngNext = o.random or lcg,
		ticksLastStep = 0,
		wallHit = o.wallHit,
		spikeHit = o.spikeHit,
		landHit = o.landHit,
		launched = {},
		tells = {},
		dark = 0,
	}
end

local function allocId(sim: Sim): number
	-- ids wrap inside u16 and skip ones still alive
	for _ = 1, 65535 do
		local id = sim.nextId
		sim.nextId = if id >= 65535 then 1 else id + 1
		if not sim.byId[id] then
			return id
		end
	end
	error("EnemySim: no free id")
end

function EnemySim.count(sim: Sim): number
	return #sim.enemies
end

-- Half the body height: ground robots keep their centre this far above the floor
local function halfHeight(cfg: any): number
	return if cfg.body then cfg.body.height * 0.5 else 2.5
end
EnemySim.halfHeight = halfHeight

-- Walls (nate's playtest 2026-11-18: "enemies just go through walls"). A wall is any column taller than the
-- robot may step (ground robots) or rise (fliers) onto. Moves are checked a stud apart all the way to the
-- body's edge, so a thin wall (a 2-stud tunnel wall in a pocket) is never stepped over in one tick, however
-- fast the robot goes or however long the tick.
local STEP_UP = 2.5 -- a ground robot steps up at most this (a kerb), never onto a roof
local HERO_RADIUS = 1.4 -- a hero's body round its centre (a biter stands at its edge: EnemySim.standOff)
local FLY_FLOOR = 4 -- a flier's centre keeps this far above the roof or ground under it
local FLY_HEAD = 3 -- and this far below a ceiling
local FLY_CLIMB = 3 -- a flier rises onto a roof at most this far above its centre in one move; more is a wall

local function bodyRadius(e: Enemy): number
	return e.cfg.radius or 2.5
end

-- A ground robot's flat move from where it stands, along the unit (ux, uz) for len studs, is clear: every stud
-- of it, out to its body's edge past the end, is no higher than a step up
local function groundClear(sim: Sim, e: Enemy, ux: number, uz: number, len: number): boolean
	local top = e.y - halfHeight(e.cfg) + STEP_UP
	local reach = len + bodyRadius(e)
	local n = math.ceil(reach)
	for i = 1, n do
		local s = math.min(i, reach)
		if sim.heightAt(e.x + ux * s, e.z + uz * s, e.y) > top then
			return false
		end
	end
	return true
end
EnemySim.groundClear = groundClear

-- A flier's move by (mx, mz) at its height y is clear: no roof or wall on the way it could not rise onto, and
-- no lower ceiling than it flies at
local function flyClear(sim: Sim, e: Enemy, mx: number, mz: number, y: number): boolean
	local len = math.sqrt(mx * mx + mz * mz)
	if len < 1e-4 then
		return true
	end
	local ux, uz = mx / len, mz / len
	local reach = len + bodyRadius(e)
	local n = math.ceil(reach)
	for i = 1, n do
		local s = math.min(i, reach)
		local px, pz = e.x + ux * s, e.z + uz * s
		if sim.heightAt(px, pz, y) + FLY_FLOOR > y + FLY_CLIMB then
			return false
		end
		local c = sim.ceilingAt(px, pz, y)
		if c and c - FLY_HEAD < y - 0.5 then
			return false
		end
	end
	return true
end
EnemySim.flyClear = flyClear

-- A flier's flat shift by (mx, mz): the whole of it, else what it can slide along a wall (x or z alone), else
-- nothing. Returns whether the full shift was blocked.
local function flyShift(sim: Sim, e: Enemy, mx: number, mz: number): boolean
	if flyClear(sim, e, mx, mz, e.y) then
		e.x += mx
		e.z += mz
		return false
	end
	if math.abs(mx) >= math.abs(mz) then
		if flyClear(sim, e, mx, 0, e.y) then
			e.x += mx
			e.vz = 0
		elseif flyClear(sim, e, 0, mz, e.y) then
			e.z += mz
			e.vx = 0
		else
			e.vx, e.vz = 0, 0
		end
	else
		if flyClear(sim, e, 0, mz, e.y) then
			e.z += mz
			e.vx = 0
		elseif flyClear(sim, e, mx, 0, e.y) then
			e.x += mx
			e.vz = 0
		else
			e.vx, e.vz = 0, 0
		end
	end
	return true
end

-- A flier's height after a move: above the roof under it, below the ceiling over it
local function flyBounds(sim: Sim, e: Enemy)
	local c = sim.ceilingAt(e.x, e.z, e.y)
	if c and e.y > c - FLY_HEAD then
		e.y = c - FLY_HEAD
		e.vy = math.min(0, e.vy)
	end
	local floor = sim.heightAt(e.x, e.z, e.y) + FLY_FLOOR
	if e.y < floor then
		e.y = floor
		e.vy = math.max(0, e.vy)
	end
end

-- A robot type that is in the game (its switch in Config.Enemies is not off)
function EnemySim.enabled(config: any, kind: string): boolean
	local cfg = config.Enemies[kind]
	return cfg ~= nil and cfg.on ~= false
end

local function spawnWith(
	sim: Sim,
	kind: string,
	cfg: any,
	x: number,
	y: number,
	z: number,
	level: number?
): Enemy?
	if cfg.on == false then
		return nil -- a type nate cut never shows up
	end
	if #sim.enemies >= sim.config.Enemies.caps.perServer then
		return nil
	end
	local lvl = level or 1
	local hp = Formulas.enemyHealth(sim.config, kind, lvl)
	local ai = cfg.ai or "flyer"
	local yy = y
	if ai ~= "flyer" then
		yy = sim.heightAt(x, z, y) + halfHeight(cfg)
	end
	local now = sim.now
	local e: Enemy = {
		id = allocId(sim),
		kind = kind,
		cfg = cfg,
		ai = ai,
		typeId = cfg.typeId,
		level = lvl,
		x = x,
		y = yy,
		z = z,
		vx = 0,
		vy = 0,
		vz = 0,
		yaw = sim.rngNext() * math.pi * 2,
		homeX = x,
		homeY = yy,
		homeZ = z,
		wpX = x,
		wpY = yy,
		wpZ = z,
		wpUntil = 0,
		health = hp,
		maxHealth = hp,
		state = EnemySim.PATROL,
		target = nil,
		nextTick = now,
		lastTick = now,
		burstLeft = 0,
		nextShot = 0,
		nextBurst = now + 1 + sim.rngNext(),
		fleeUntil = 0,
		fled = false,
		orbitDir = if sim.rngNext() < 0.5 then 1 else -1,
		orbitFlip = now + 3,
		alive = true,
		lastHeroNear = now,
		status = Status.new(),
		liftBase = nil,
		flags = 0,
		windupUntil = 0,
		nextMelee = now + 1,
		cloakUntil = 0,
		nextCloak = now,
		shieldUntil = 0,
		nextShield = now + (if cfg.shield then cfg.shield.every * sim.rngNext() else 0),
		guardBrokenUntil = 0,
		corneredUntil = 0,
		lastX = x,
		lastZ = z,
		extra = 0,
		nextSpecial = now + (if cfg.lunge then sim.rngNext() * 0.5 else 1.5 + sim.rngNext() * 2),
		rallyUntil = 0,
		rallyBy = nil,
		aimUntil = 0,
		disguised = cfg.disguise ~= nil,
		stalkSince = 0,
		ambush = cfg.ambush ~= nil,
		lungeUntil = 0,
		lungeX = 0,
		lungeZ = 0,
		mendUntil = 0,
		patient = nil,
		nextMendEvent = 0,
		hookUntil = 0,
		airSeen = 0,
		move = nil,
		slams = 0,
		unmasked = false,
		path = if cfg.fake then cfg.fake.path else nil,
		aware = 0,
		sus = 0,
		susHero = nil,
		lookX = nil,
		lookZ = nil,
		lookUntil = 0,
		alertAt = 0,
		hard = DifficultyRules.of(sim.config, cfg, lvl),
	}
	table.insert(sim.enemies, e)
	sim.byId[e.id] = e
	table.insert(sim.events, { k = "spawn", e = e.id })
	return e
end

function EnemySim.spawn(sim: Sim, kind: string, x: number, y: number, z: number, level: number?): Enemy?
	local cfg = sim.config.Enemies[kind]
	assert(cfg, "unknown enemy " .. kind)
	if cfg.twin then
		cfg = FakeRules.twinCfg(sim.config, cfg.twin.default) -- a twin with no hero: the default path's style
	end
	return spawnWith(sim, kind, cfg, x, y, z, level)
end

-- An evil twin that fights with a power path's moves (FakeRules.twinCfg); nil when the twin is switched off
-- mob, wfam: its hero's mobility pick and held weapon's family (parity, Everything Left 695; FakeRules.twinCfg)
function EnemySim.spawnTwin(
	sim: Sim,
	path: string?,
	x: number,
	y: number,
	z: number,
	level: number?,
	mob: string?,
	wfam: string?
): Enemy?
	return spawnWith(sim, "EvilTwin", FakeRules.twinCfg(sim.config, path, mob, wfam), x, y, z, level)
end

local function removeAt(sim: Sim, index: number)
	local e = sim.enemies[index]
	sim.byId[e.id] = nil
	table.remove(sim.enemies, index)
	if sim.cursor > index then
		sim.cursor -= 1
	end
end

local function shieldUp(sim: Sim, e: Enemy): boolean
	return e.cfg.shield ~= nil and sim.now < e.shieldUntil
end

local function guardUp(sim: Sim, e: Enemy): boolean
	return e.cfg.guard ~= nil and sim.now >= e.guardBrokenUntil
end

-- A Shield Bearer whose raised shield stands between robot `e` and a hit from (fromX, fromZ): the bearer is
-- within its cover radius of e, faces the attacker, and sits on the line from e toward the attacker
local function coverFor(sim: Sim, e: Enemy, fromX: number, fromZ: number): Enemy?
	local ax, az = fromX - e.x, fromZ - e.z
	local al = math.sqrt(ax * ax + az * az)
	if al < 1 then
		return nil
	end
	ax, az = ax / al, az / al
	for _, b in sim.enemies do
		local cover = b.cfg.cover
		if cover and b ~= e and b.alive and b.solo == e.solo and guardUp(sim, b) then
			local bx, bz = b.x - e.x, b.z - e.z
			local along = bx * ax + bz * az
			local across = math.abs(bx * az - bz * ax)
			if along > 0 and along < math.min(cover.radius, al) and across <= cover.width then
				local fx, fz = yawDir(b.yaw)
				if fx * ax + fz * az >= math.cos(math.rad(b.cfg.guard.front / 2)) then
					return b -- the bearer faces the attacker: the hit meets its shield
				end
			end
		end
	end
	return nil
end

-- The rally on a robot: (damage, speed) multipliers
local function rallied(sim: Sim, e: Enemy): (number, number)
	local d0, s0 = e.limbDmg or 1, e.limbSpeed or 1 -- (a robot short of a limb hits and moves for less: LimbRules.mult)
	if e.rallyUntil > sim.now and e.rallyBy then
		local cap = sim.byId[e.rallyBy]
		local r = if cap then cap.cfg.rally else nil
		if r then
			return r.damage * d0, r.speed * s0
		end
	end
	return d0, s0
end

-- A Mimic drops its disguise
local function reveal(sim: Sim, e: Enemy)
	if e.disguised then
		e.disguised = false
		e.nextMelee = sim.now + e.cfg.ambush.delay
		table.insert(sim.events, { k = "reveal", e = e.id, x = e.x, y = e.y, z = e.z })
	end
end

-- A Grappler's hook comes back: the cable in flight is cut (it pulls nobody) and the hooked bit clears. A
-- stun or the Grappler's fall does this, so a hook never yanks a hero toward a robot that is down or gone.
local function cutHook(sim: Sim, e: Enemy)
	if e.cfg.hook == nil then
		return
	end
	e.hookUntil = 0
	for i = #sim.shots, 1, -1 do
		local s = sim.shots[i]
		if s.enemyId == e.id and s.pull then
			table.remove(sim.shots, i)
		end
	end
end

-- Does this hit make robot `e` flinch? (polish pass 2026-11-23, Config.Enemies.flinch) A plain robot's real hit
-- (not blocked, at least minShare of its health, so a damage-over-time tick never does) does; a boss, mini boss,
-- famous fake, twin or a planted sentry never flinches (their scripts and openings own their timing)
function EnemySim.flinches(config: any, e: Enemy, dealt: number, flag: number): boolean
	local FL = config.Enemies.flinch
	local cfg = e.cfg
	if not FL or flag == EnemySim.BLOCKED or dealt == math.huge or e.boss then
		return false
	end
	if cfg.miniBoss or cfg.boss or cfg.fake or cfg.travel or e.ai == "sentry" then
		return false
	end
	return dealt >= e.maxHealth * FL.minShare
end

-- (polish pass 27, weight) How far a hero's throw carries robot cfg, by its build (Config.Enemies.knockWeight): a
-- Swarmer flies far, a Brute Bot or a Grappler short and heavy. 1 for anything unlisted
function EnemySim.knockWeight(config: any, cfg: any): number
	local W = config.Enemies.knockWeight
	local b = cfg and cfg.body
	if not W or not b then
		return 1
	end
	return (if b.small then W.small else W[b.build]) or 1
end

-- Is robot `e` flinching now? (it loses its beat)
function EnemySim.flinching(e: any, now: number): boolean
	return e.flinchUntil ~= nil and now < e.flinchUntil
end

-- Damage from the Combat service. fromX/fromZ: where the hit came from (the Sentinel's guard checks it).
-- Returns killed, the enemy (nil if unknown or dead already), the damage dealt, and a flag (HIT, BLOCKED,
-- BROKE).
function EnemySim.damage(
	sim: Sim,
	id: number,
	amount: number,
	attacker: number?,
	fromX: number?,
	fromZ: number?
): (boolean, Enemy?, number, number)
	local e = sim.byId[id]
	if not e or not e.alive then
		return false, nil, 0, EnemySim.HIT
	end
	if e.untouchable then
		return false, e, 0, EnemySim.BLOCKED
	end
	local cfg = e.cfg
	local flag = EnemySim.HIT
	local dealt = amount * (1 - (cfg.mitigation or 0))
	-- an opening (a boss script's stuck spear, a dizzy spin): hits land harder for a moment
	if e.exposedUntil and sim.now < e.exposedUntil then
		dealt *= e.exposedMult or 1
	end
	-- a fair flyer staggers down to the ground when hit (at most once each staggerEvery s; 2026-11-21)
	local fair = cfg.fair
	if fair and amount > 0 and sim.now >= ((e :: any).staggerReady or 0) then
		(e :: any).staggerUntil = sim.now + fair.stagger;
		(e :: any).staggerReady = sim.now + fair.staggerEvery
	end
	if amount == math.huge then
		dealt = math.huge
	elseif shieldUp(sim, e) then
		dealt = 0
		flag = EnemySim.BLOCKED
	elseif guardUp(sim, e) and fromX and fromZ then
		local fx, fz = yawDir(e.yaw)
		local tx, tz = fromX - e.x, fromZ - e.z
		local l = math.sqrt(tx * tx + tz * tz)
		local front = l < 0.5 or (fx * tx + fz * tz) / l >= math.cos(math.rad(cfg.guard.front / 2))
		if front then
			dealt *= 1 - cfg.guard.block
			flag = EnemySim.BLOCKED
		else
			e.guardBrokenUntil = sim.now + cfg.guard.breakTime
			Status.apply(e.status, "stun", cfg.guard.breakStun, sim.now)
			e.windupUntil = 0
			flag = EnemySim.BROKE
		end
	end
	if flag == EnemySim.HIT and e.duel and dealt > 0 and dealt ~= math.huge then
		-- an enemy hero's guard (Config.Duel.block): a front hit loses its cut and opens its counter
		local mult, blocked = DuelSim.guard(sim, e, fromX, fromZ)
		if blocked then
			dealt *= mult
			flag = EnemySim.BLOCKED
		end
	end
	if flag == EnemySim.HIT and fromX and fromZ and dealt > 0 and dealt ~= math.huge then
		local bearer = coverFor(sim, e, fromX, fromZ)
		if bearer then
			dealt *= 1 - bearer.cfg.cover.cut -- behind a Shield Bearer's raised shield
			flag = EnemySim.BLOCKED
		end
	end
	if e.ai == "sneak" and e.cloakUntil > sim.now then
		e.cloakUntil = sim.now -- a hit reveals it
	end
	reveal(sim, e)
	if e.hitLife and dealt > 0 and dealt ~= math.huge then
		dealt = e.maxHealth / e.hitLife -- a story robot that takes a set number of hits
	end
	e.health -= dealt
	if e.duel then
		DuelSim.hurt(sim, e, dealt)
	else
		SquadSim.hurt(sim, e, dealt, fromX, fromZ) -- (the squad brain) turns, cover, a sidestep
	end
	if dealt > 0 then
		e.hurtAt = sim.now
		-- (polish pass 2026-11-23, nate: "robots not reacting to damage") a real hit makes a plain robot flinch: it
		-- loses its next beat (no new attack, a strike on its way is cut) for flinch.time s, at most once each
		-- flinch.every s (EnemySim.flinches)
		if EnemySim.flinches(sim.config, e, dealt, flag) and sim.now >= (e.flinchReady or 0) then
			local FL = sim.config.Enemies.flinch
			e.flinchUntil = sim.now + FL.time
			e.flinchReady = sim.now + FL.every
			-- (polish pass) and a Sniper's aim or a burst on its way breaks (the laser goes off on every device with
			-- the aim flag): hitting a Sniper is the answer to its round
			e.aimUntil = 0
			e.burstLeft = 0
			-- (polish pass 27) and a Grappler's hook or an Interceptor's net in its wind-up (their tells)
			if e.move == "hook" or e.move == "net" then
				e.windupUntil = 0
			end
		end
	end
	if attacker and not e.target then
		-- getting hit draws aggro; (polish pass 27) unless that hero already has caps.attackingOneHero robots on it (one
		-- sweep through an idle pack put all of it on the hero, past the cap): this one waits its turn round the fight
		local caps = sim.config.Enemies.caps
		if cfg.travel or (EnemySim.attackTally(sim, e)[attacker] or 0) < caps.attackingOneHero then
			e.target = attacker
		end
	end
	-- (polish pass 5) a boss keeps a fading tally of who hurts it (EnemySim.bossThreat; upkeepTarget turns to the top);
	-- (polish pass 27) every robot does (caps.hitTurn: a plain robot turns to the hero hurting it)
	if
		attacker
		and dealt > 0
		and dealt ~= math.huge
		and (EnemySim.threatKeeper(e) or sim.config.Enemies.caps.hitTurn ~= nil)
	then
		EnemySim.addThreat(sim.config, e, attacker, dealt, sim.now)
	end
	if
		cfg.fake
		and not cfg.fake.costumed -- a costumed villain's suit (lore step 11) is no fake: no crack, no FAKE
		and not e.unmasked
		and e.health > 0
		and FakeRules.cracked(sim.config, e.health / e.maxHealth)
	then
		e.unmasked = true -- the hero face cracks to show metal
		-- (by: who cracked it, for the news and the slow-mo finisher, lore step 7)
		table.insert(
			sim.events,
			{ k = "unmask", e = e.id, x = e.x, y = e.y, z = e.z, by = attacker, kind = e.kind }
		)
	end
	if e.health <= 0 then
		e.health = 0
		e.alive = false
		e.state = EnemySim.DEAD
		table.insert(
			sim.events,
			{ k = "die", e = e.id, x = e.x, y = e.y, z = e.z, by = attacker, kind = e.kind }
		)
		cutHook(sim, e)
		local fall = cfg.leaderless
		if fall then
			-- the Captain fell: the robots it rallied falter
			for _, o in sim.enemies do
				if o.alive and o.rallyBy == e.id and o.rallyUntil > sim.now then
					o.rallyUntil = 0
					o.rallyBy = nil
					Status.apply(o.status, "slow", fall.time, sim.now, { value = fall.slow })
				end
			end
		end
		for i, other in sim.enemies do
			if other == e then
				removeAt(sim, i)
				break
			end
		end
		return true, e, dealt, flag
	end
	return false, e, dealt, flag
end

-- A status effect from a hero ability. Returns the duration applied (0 if immune or resisted).
function EnemySim.applyStatus(
	sim: Sim,
	id: number,
	kind: string,
	duration: number,
	opts: Status.ApplyOpts?
): number
	local e = sim.byId[id]
	if not e or not e.alive or e.untouchable then
		return 0
	end
	local o: Status.ApplyOpts = if opts then table.clone(opts) else {}
	o.resist = e.cfg.ccResist
	o.immune = e.cfg.immune
	local wasLifted = Status.lifted(e.status, sim.now)
	local dur = Status.apply(e.status, kind, duration, sim.now, o)
	if dur > 0 then
		if kind == "taunt" and o.src then
			EnemySim.tauntThreat(sim.config, e, o.src :: number, sim.now) -- (polish pass 27) it stays on the tank
		end
		if (kind == "knockup" or kind == "float") and not wasLifted then
			e.liftBase = e.y
		end
		if kind == "stun" or kind == "knockup" or kind == "float" then
			e.windupUntil = 0 -- crowd control interrupts a slam or sweep
			e.burstLeft = 0
			e.aimUntil = 0 -- and a Sniper's aim
			e.mendUntil = 0 -- and a Medic's beam
			cutHook(sim, e) -- and a Grappler's hook
		end
	end
	return dur
end

-- Shift an enemy now (small nudges)
function EnemySim.push(sim: Sim, id: number, dx: number, dy: number, dz: number)
	local e = sim.byId[id]
	if e and e.alive and not e.untouchable then
		if e.cfg.immune and table.find(e.cfg.immune, "knockback") then
			return
		end
		-- never through a wall: a flier slides along it, a ground robot stays put
		if e.ai == "flyer" then
			flyShift(sim, e, dx, dz)
			e.y = math.max(sim.heightAt(e.x, e.z, e.y) + 3, e.y + dy)
			flyBounds(sim, e)
		else
			local l = math.sqrt(dx * dx + dz * dz)
			if l > 1e-4 and groundClear(sim, e, dx / l, dz / l, l) then
				e.x += dx
				e.z += dz
			end
			e.y = sim.heightAt(e.x, e.z, e.y) + halfHeight(e.cfg)
		end
	end
end

-- Knockback along (dx, dz) for `distance` studs; stops at a building. Returns true when it hit a wall
-- (Shoulder Charge's Wall Breaker stuns then).
function EnemySim.knock(sim: Sim, id: number, dx: number, dz: number, distance: number): boolean
	local e = sim.byId[id]
	if not e or not e.alive or distance <= 0 or e.untouchable then
		return false
	end
	if e.cfg.immune and table.find(e.cfg.immune, "knockback") then
		return false
	end
	local l = math.sqrt(dx * dx + dz * dz)
	if l < 1e-4 then
		return false
	end
	dx, dz = dx / l, dz / l
	local moved = 0
	local floorY = e.y - (if e.ai == "flyer" then 2 else halfHeight(e.cfg))
	local r = bodyRadius(e)
	-- a stud at a time, looking out to the body's edge: a thin wall stops it too (never knocked through)
	while moved < distance do
		local step = math.min(1, distance - moved)
		if sim.heightAt(e.x + dx * (step + r), e.z + dz * (step + r), e.y) > floorY + 3 then
			return true
		end
		local c = e.ai == "flyer" and sim.ceilingAt(e.x + dx * step, e.z + dz * step, e.y)
		if c and c - FLY_HEAD < e.y - 0.5 then
			return true
		end
		e.x, e.z = e.x + dx * step, e.z + dz * step
		moved += step
	end
	if e.ai ~= "flyer" then
		e.y = sim.heightAt(e.x, e.z, e.y) + halfHeight(e.cfg)
	end
	return false
end

-- Launch a robot along (dx, dz): `distance` studs over the ground at `speed` studs/s, an arc `lift` high (nate's
-- playtest 2026-11-19, knockback by move; Shared.KnockRules plans it). speed 0 (or a short throw) is the instant
-- knock above. A wall on the way asks sim.wallHit: broken, the robot flies on through with `keep` of the rest (at
-- most `maxInside` studs inside the building; if it cannot get out the far side it drops back out of the hole);
-- held, it stops there dazed. Returns true when it was launched (or knocked).
function EnemySim.launch(
	sim: Sim,
	id: number,
	dx: number,
	dz: number,
	distance: number,
	lift: number,
	speed: number,
	src: number?,
	maxThrough: number? -- buildings it may go through (the thrower's level)
): boolean
	local e = sim.byId[id]
	if not e or not e.alive or distance <= 0 or e.held or e.untouchable then
		return false
	end
	if e.cfg.immune and table.find(e.cfg.immune, "knockback") then
		return false
	end
	local l = math.sqrt(dx * dx + dz * dz)
	if l < 1e-4 then
		return false
	end
	if speed <= 0 or distance < 4 then
		EnemySim.knock(sim, id, dx, dz, distance)
		return true
	end
	local prior = e.launch
	local base = if prior then prior.base else e.y
	local du = (e :: any).duel
	if du then
		-- (gaps129) an enemy hero counts the knockback even when the throw ends before its next think
		du.knockAt, du.knockPending = sim.now, true
		du.launchAt = du.launchAt or sim.now
		du.hop, du.act = nil, nil
	end
	e.launch = {
		dx = dx / l,
		dz = dz / l,
		total = distance,
		moved = 0,
		lift = lift,
		speed = speed,
		base = base,
		src = src,
		ghost = 0,
		y0 = e.y, -- (EL 839) from where it is: a robot hit again in the air never snaps back down to its floor
		pops = if prior then prior.pops else 0,
		stage = 0,
		age = if prior then prior.age else 0,
		through = if prior then prior.through else 0,
		maxThrough = maxThrough or (if prior then prior.maxThrough else nil),
	}
	e.windupUntil = 0 -- a launch interrupts a wind-up, an aim, a beam and a hook like any crowd control
	e.aimUntil = 0
	e.mendUntil = 0
	cutHook(sim, e)
	if not prior then
		table.insert(sim.launched, e)
	end
	return true
end

-- A juggle (EL 839, Config.Combat.feel.juggle): a hit on a robot already thrown pops it up again from where it is,
-- along (dx, dz). Past the pops cap it does not pop (the hit spikes it: its arc ends and it falls). Returns true
-- when it popped.
-- air (2026-12-25, Config.Brawl.air): the hero hitting it is up there too: a longer hang with less lift each time, for
-- more hits (Shared.AirCombo.pop), then the spike
function EnemySim.juggle(sim: Sim, id: number, dx: number, dz: number, src: number?, air: boolean?): boolean
	local e = sim.byId[id]
	local L = e and e.launch
	local F = sim.config.Combat and sim.config.Combat.feel
	if not e or not L or not F or e.held or L.rise or L.spike then
		return false
	end
	local dist, lift, speed = HitFeel.juggle(F, L.pops or 0)
	if air then
		local A = sim.config.Brawl.air
		lift = A.lift[(L.pops or 0) + 1]
		dist = if lift then A.drift else nil
		speed = A.drift / A.pop
		if not lift then
			EnemySim.spike(sim, id, A.spike.speed, src)
			return false
		end
	end
	if not dist then
		if not L.fall and L.ghost <= 0 then
			L.total = L.moved -- spiked: the arc ends here and it drops
		end
		return false
	end
	local pops = (L.pops or 0) + 1
	if
		not EnemySim.launch(sim, id, dx, dz, dist :: number, lift :: number, speed :: number, src or L.src)
	then
		return false
	end
	local N = e.launch :: Launch
	N.pops = pops
	if air then
		N.base = math.max(N.base, e.y - 1.5) -- it hangs where it is instead of easing down to its floor
		N.stage = 1 -- (no bounce once it does come down: the combo is over)
	end
	return true
end

-- Drive a robot in the air straight down at `speed` (the end of an air combo): its landing is sim.spikeHit's (the crater,
-- the shock on the robots round it), it does not bounce. False when it is not in the air
function EnemySim.spike(sim: Sim, id: number, speed: number, src: number?): boolean
	local e = sim.byId[id]
	if not e or not e.alive or e.held or e.untouchable then
		return false
	end
	local L = e.launch
	if not L or L.rise or L.ghost > 0 then
		return false
	end
	L.total, L.moved, L.lift = 0, 0, 0
	L.fall = speed
	L.spike = true
	L.src = src or L.src
	return true
end

-- (polish pass 37, 2026-11-27) the floor under a building's footprint went down (a storey gave way, the building came
-- down: BuildingService.Fell): a ground robot standing over it kept its old height until it next walked, so a sentry,
-- a sniper in its nest or a guard on the roof hung in the air over the rubble for good. Each one there more than a
-- stud over the new floor falls to it now (a fall launch: it lands, is knocked down a beat, and the landing marks the
-- ground); one that is held, untouchable or never knocked is set down on it. Returns how many fell.
function EnemySim.floorGone(sim: Sim, x: number, z: number, sx: number, sz: number): number
	local n = 0
	for _, e in sim.enemies do
		if not e.alive or e.ai == "flyer" or e.launch then
			continue
		end
		local r = bodyRadius(e)
		if math.abs(e.x - x) > sx / 2 + r or math.abs(e.z - z) > sz / 2 + r then
			continue
		end
		local half = halfHeight(e.cfg)
		local floor = sim.heightAt(e.x, e.z, e.y) + half
		if e.y <= floor + 1 then
			continue
		end
		n += 1
		local still = e.held or e.untouchable or (e.cfg.immune and table.find(e.cfg.immune, "knockback"))
		if still then
			if not e.held then
				e.y = floor
			end
			continue
		end
		local dx, dz = e.x - x, e.z - z
		local l = math.sqrt(dx * dx + dz * dz)
		if l < 1e-4 then
			dx, dz, l = 1, 0, 1
		end
		e.launch = {
			dx = dx / l,
			dz = dz / l,
			total = 0,
			moved = 0,
			lift = 0,
			speed = 0,
			base = e.y,
			ghost = 0,
			y0 = e.y,
			fall = 0,
			pops = 0,
			stage = 0,
		}
		e.windupUntil = 0
		e.aimUntil = 0
		e.mendUntil = 0
		cutHook(sim, e)
		table.insert(sim.launched, e)
	end
	return n
end

function EnemySim.launching(sim: Sim, id: number): boolean
	local e = sim.byId[id]
	return e ~= nil and e.launch ~= nil
end

-- (2026-12-25, nate: robots knocked down "must get back up properly") where it came to rest is checked by the get-up
-- planner (Shared.GetUp): inside a wall, in the water, in a pit or on no floor at all, it scrambles to the nearest floor
-- it can stand on. Returns how ("here" when it is fine where it lies).
local RISE = 0.45 -- seconds the scramble takes
local function settle(sim: Sim, e: Enemy): string
	if e.ai == "flyer" or e.held or e.cfg.sea or not e.alive then
		return "here"
	end
	local B = sim.config.Brawl
	if not B then
		return "here"
	end
	local half = halfHeight(e.cfg)
	local o = sim :: any
	local env = o.upEnv
	if not env then
		env = { heightAt = sim.heightAt, water = sim.water, waterTop = sim.waterTop }
		o.upEnv = env
	end
	env.bounds = e.bounds
	local last = if e.okX then { x = e.okX, y = (e.okY :: number) - half, z = e.okZ :: number } else nil
	local spot = GetUp.plan(
		B.ragdoll.getUp,
		env,
		e.x,
		e.y - half,
		e.z,
		math.min(bodyRadius(e), 2),
		last,
		{ x = e.homeX, y = e.homeY - half, z = e.homeZ }
	)
	if spot.how == "here" then
		e.y = spot.y + half
		e.okX, e.okY, e.okZ = e.x, e.y, e.z
		return "here"
	end
	e.launch = {
		dx = 1,
		dz = 0,
		total = 0,
		moved = 0,
		lift = 0,
		speed = 0,
		base = e.y,
		ghost = 0,
		pops = 0,
		stage = 3,
		rise = { fx = e.x, fy = e.y, fz = e.z, tx = spot.x, ty = spot.y + half, tz = spot.z, t = 0 },
	}
	table.insert(sim.launched, e) -- (its old flight's entry goes as stepLaunch ends)
	return spot.how
end

-- A robot set down by a hero or a scene may stand in a wall: put it somewhere it can stand
function EnemySim.settle(sim: Sim, id: number): string
	local e = sim.byId[id]
	return if e and not e.launch then settle(sim, e) else "here"
end

-- landed: it came down on open ground at the end of its arc or fall (sim.landHit hears it)
local function endLaunch(sim: Sim, e: Enemy, landed: boolean?)
	local L = e.launch
	e.launch = nil
	e.vx, e.vy, e.vz = 0, 0, 0
	if e.ai ~= "flyer" then
		local ground = sim.heightAt(e.x, e.z, e.y)
		if ground <= e.y + 3 then
			e.y = ground + halfHeight(e.cfg) -- (a taller column is a wall it is in: the get-up below climbs it out)
		else
			ground = e.y - halfHeight(e.cfg)
		end
		local speed = if L then math.max(L.speed, L.fall or 0) else 0
		if landed and L and L.spike then
			L.stage = 2 -- (straight into the ground: no bounce, no skid, it lies there)
			if sim.spikeHit then
				sim.spikeHit(e, e.x, ground, e.z, L.src)
			end
		elseif landed and L and sim.landHit and (L.stage or 0) == 0 then
			sim.landHit(e, e.x, ground, e.z, speed)
		end
		-- hit feel (EL 839, Config.Combat.feel.land): a hard landing bounces once, skids on along the ground, then
		-- leaves the robot knocked down a beat (a stun: it lies there, then gets up); devices pose each (a "react")
		local F = sim.config.Combat and sim.config.Combat.feel
		if landed and L and F and e.alive then
			local stage = L.stage or 0
			local what = HitFeel.land(F, if stage == 0 then speed else F.land.slide.minSpeed, stage)
			local R = F.land
			local go = false
			if what == "bounce" then
				go = EnemySim.launch(
					sim,
					e.id,
					L.dx,
					L.dz,
					R.bounce.dist,
					R.bounce.lift,
					R.bounce.speed,
					L.src
				)
			elseif what == "slide" then
				go = EnemySim.launch(sim, e.id, L.dx, L.dz, R.slide.dist, 0, R.slide.speed, L.src)
			end
			if go then
				local N = e.launch :: Launch
				N.through, N.maxThrough = L.through, L.maxThrough -- (the bounce is the same throw: no fresh walls)
				N.stage = if what == "bounce" then 1 else 2
				N.pops = L.pops
			elseif what == "down" or (what ~= nil) then
				what = "down"
				EnemySim.applyStatus(sim, e.id, "stun", R.down.time)
			end
			if what then
				table.insert(
					sim.events,
					{ k = "react", e = e.id, what = what, x = e.x, y = e.y, z = e.z, dx = L.dx, dz = L.dz }
				)
			end
		end
		if not e.launch and e.alive then
			settle(sim, e)
		end
	end
end

-- A thrown robot stopped by a wall that held (EL 839): devices splat it against the wall
local function splat(sim: Sim, e: Enemy, L: Launch)
	table.insert(
		sim.events,
		{ k = "react", e = e.id, what = "splat", x = e.x, y = e.y, z = e.z, dx = L.dx, dz = L.dz }
	)
end

local THROUGH_MAX = 3 -- buildings a throw may go through when nobody's level says fewer

-- One launched robot's flight this step (a stud at a time, so a thin wall is never skipped)
local function stepLaunch(sim: Sim, e: Enemy, dt: number): boolean
	local L = e.launch :: Launch
	local K = sim.config.Combat and sim.config.Combat.knock
	local half = if e.ai == "flyer" then 2 else halfHeight(e.cfg)
	local up = L.rise
	if up then
		-- getting up: a short scramble to a floor it can stand on, through whatever it lay in
		up.t += dt
		local u = math.clamp(up.t / RISE, 0, 1)
		local k = u * u * (3 - 2 * u)
		e.x, e.z = up.fx + (up.tx - up.fx) * k, up.fz + (up.tz - up.fz) * k
		e.y = up.fy + (up.ty - up.fy) * k + 2 * 4 * u * (1 - u)
		if u >= 1 then
			e.launch = nil
			e.y = up.ty
			e.vx, e.vy, e.vz = 0, 0, 0
			e.okX, e.okY, e.okZ = e.x, e.y, e.z
			return false
		end
		return true
	end
	L.age = (L.age or 0) + dt
	if (L.age :: number) > 9 then
		endLaunch(sim, e) -- no throw lasts for ever
		return false
	end
	if L.fall then
		-- the arc ended above the ground (off a roof's edge): fall to it
		L.fall += ((K and K.gravity) or 120) * dt
		local floor = sim.heightAt(e.x, e.z, e.y) + half
		e.y -= L.fall * dt
		if e.y <= floor or e.ai == "flyer" then
			e.y = math.max(e.y, floor)
			endLaunch(sim, e, true)
			return false
		end
		return true
	end
	local r = bodyRadius(e)
	local advance = L.speed * dt
	while advance > 0 and L.moved < L.total do
		local step = math.min(1, advance, L.total - L.moved)
		local u = (L.moved + step) / L.total
		local y = L.base + ((L.y0 or L.base) - L.base) * (1 - u) + L.lift * 4 * u * (1 - u)
		local feet = y - half
		local ax, az = e.x + L.dx * (step + r), e.z + L.dz * (step + r)
		local ahead = sim.heightAt(ax, az, y)
		local blocked = ahead > feet + 3
		local c = e.ai == "flyer" and sim.ceilingAt(e.x + L.dx * step, e.z + L.dz * step, y)
		if c and c - FLY_HEAD < y - 0.5 then
			blocked = true
		end
		if L.ghost > 0 then
			-- inside a broken building: on through, heights ignored, until out the far side or out of room
			L.ghost -= step
			e.x, e.z = e.x + L.dx * step, e.z + L.dz * step
			e.y = y
			L.moved += step
			advance -= step
			if not blocked then
				local ok = sim.wallHit ~= nil and sim.wallHit(e, ax, y, az, L.dx, L.dz, L.total, true)
				if not ok then
					-- the far wall held: back out of the hole it came in by
					e.x, e.z = L.entryX or e.x, L.entryZ or e.z
					splat(sim, e, L)
					endLaunch(sim, e)
					EnemySim.applyStatus(sim, e.id, "stun", (K and K.wallStun) or 0.8)
					return false
				end
				L.ghost = 0
			elseif L.ghost <= 0 then
				e.x, e.z = L.entryX or e.x, L.entryZ or e.z
				endLaunch(sim, e)
				EnemySim.applyStatus(sim, e.id, "stun", (K and K.wallStun) or 0.8)
				return false
			end
		elseif blocked then
			-- (2026-12-25) at most a few buildings a throw, by the hero's level (Config.Brawl.growth.buildings): each one
			-- it broke gave it more room, so a row of them could carry a robot across the whole city
			local broke = not c
				and (L.through or 0) < (L.maxThrough or THROUGH_MAX)
				and sim.wallHit ~= nil
				and sim.wallHit(e, ax, y, az, L.dx, L.dz, L.total, false)
			if not broke then
				splat(sim, e, L)
				endLaunch(sim, e)
				EnemySim.applyStatus(sim, e.id, "stun", (K and K.wallStun) or 0.8)
				return false
			end
			-- through the hole with part of the rest of the throw
			local T = (K and K.through) or { max = 40, keep = 0.6 }
			L.through = (L.through or 0) + 1
			L.entryX, L.entryZ = e.x, e.z
			local rest = (L.total - L.moved) * T.keep
			L.total = L.moved + math.max(rest, T.max)
			L.ghost = T.max
		else
			e.x, e.z = e.x + L.dx * step, e.z + L.dz * step
			e.y = y
			L.moved += step
			advance -= step
		end
	end
	if L.moved >= L.total then
		local floor = sim.heightAt(e.x, e.z, e.y) + half
		if L.ghost > 0 and floor > e.y + 3 then
			-- it stopped inside a building: back out of the hole
			e.x, e.z = L.entryX or e.x, L.entryZ or e.z
			endLaunch(sim, e)
			return false
		end
		if e.ai ~= "flyer" and e.y > floor + 1 then
			L.fall = 0
			return true
		end
		endLaunch(sim, e, L.ghost <= 0)
		return false
	end
	return true
end

local function stepLaunches(sim: Sim, dt: number)
	local list = sim.launched
	for i = #list, 1, -1 do
		local e = list[i]
		if not e.alive or not e.launch or e.held or not stepLaunch(sim, e, dt) then
			if e.alive and e.launch and e.held then
				e.launch = nil
			end
			table.remove(list, i)
		end
	end
end

-- A hero's hold on a robot (Config.Throw.swing): held robots stop thinking and launches; the server moves them.
-- heroId nil lets go.
function EnemySim.hold(sim: Sim, id: number, heroId: number?)
	local e = sim.byId[id]
	if e and e.alive and not (heroId and e.untouchable) then
		e.held = heroId
		if heroId then
			e.launch = nil
			e.vx, e.vy, e.vz = 0, 0, 0
		end
	end
end

-- Time (2026-11-21): shots inside this sphere move at `mult` of their speed until untilT (0 stops them in the air;
-- their flying time waits too). solo: whose zone it is (like a blocker, only that key's shots)
function EnemySim.addDrag(
	sim: Sim,
	x: number,
	y: number,
	z: number,
	r: number,
	untilT: number,
	mult: number,
	solo: number?
)
	table.insert(sim.drags, { x = x, y = y, z = z, r = r, untilT = untilT, mult = mult, solo = solo })
end

-- Snow Wall pieces stop enemy shots (and Space's portals swallow them: warp, the portal's id)
function EnemySim.addBlocker(
	sim: Sim,
	x: number,
	y: number,
	z: number,
	r: number,
	untilT: number,
	solo: number?,
	warp: number?
)
	table.insert(sim.blockers, { x = x, y = y, z = z, r = r, untilT = untilT, solo = solo, warp = warp })
end

local function findHero(heroes: { Hero }, id: number?): Hero?
	if not id then
		return nil
	end
	for _, h in heroes do
		if h.id == id then
			return h
		end
	end
	return nil
end

local function moveToward(sim: Sim, e: Enemy, tx: number, ty: number, tz: number, speed: number, dt: number)
	local dx, dy, dz = tx - e.x, ty - e.y, tz - e.z
	local d = math.sqrt(dx * dx + dy * dy + dz * dz)
	local wantX, wantY, wantZ = 0, 0, 0
	if d > 0.5 then
		local s = math.min(speed, d / math.max(dt, 1e-3))
		wantX, wantY, wantZ = dx / d * s, dy / d * s, dz / d * s
	end
	-- smooth acceleration so motion reads as flying, not snapping
	local k = math.min(1, dt * 4)
	e.vx += (wantX - e.vx) * k
	e.vy += (wantY - e.vy) * k
	e.vz += (wantZ - e.vz) * k
	e.y += e.vy * dt
	flyBounds(sim, e)
	-- a building's face or a tunnel wall stops it (it slides along); under open sky it climbs over instead of
	-- popping up onto the roof
	if flyShift(sim, e, e.vx * dt, e.vz * dt) then
		local c = sim.ceilingAt(e.x, e.z, e.y)
		if not c or e.y < c - FLY_HEAD - 0.5 then
			e.y += math.max(speed, 20) * dt
			e.vy = math.max(e.vy, 0)
		end
	end
	flyBounds(sim, e)
	if e.vx * e.vx + e.vz * e.vz > 4 then
		e.yaw = yawTo(e.vx, e.vz)
	end
end

-- Ground robots walk the streets: they step around buildings (try the wanted heading, then 45, 90 and 135
-- degrees either side) and never climb. Returns the distance actually moved.
local TURNS = { 0, 45, -45, 90, -90, 135, -135 }
local function walk(sim: Sim, e: Enemy, tx: number, tz: number, speed: number, dt: number): number
	local dx, dz = tx - e.x, tz - e.z
	local d = math.sqrt(dx * dx + dz * dz)
	if d < 0.5 or speed <= 0 then
		e.vx, e.vz = 0, 0
		return 0
	end
	local step = math.min(speed * dt, d)
	local base = math.atan2(dz, dx)
	-- (2026-12-18, the squad brain) round a building it keeps to the side it took (SquadSim.turns)
	for _, turn in SquadSim.turns(e) or TURNS do
		local a = base + math.rad(turn)
		local ux, uz = math.cos(a), math.sin(a)
		if groundClear(sim, e, ux, uz, step) then
			e.x += ux * step
			e.z += uz * step
			e.vx, e.vz = ux * speed, uz * speed
			e.y = sim.heightAt(e.x, e.z, e.y) + halfHeight(e.cfg)
			e.yaw = yawTo(ux, uz)
			if turn ~= 0 then
				SquadSim.blocked(sim, e, turn)
			end
			return step
		end
	end
	e.vx, e.vz = 0, 0
	return 0
end

local function separate(sim: Sim, e: Enemy)
	local flyer = e.ai == "flyer"
	if e.ai == "sentry" then
		return
	end
	-- (polish pass 32, perf) a robot more than the two radii away along x or z is passed over before the rest of the
	-- sums (the same pushes in the same order: such a pair's d2 is never under min * min); this pass was the robot
	-- tick's biggest part, 90 by 90 robots ten times a second
	local er = e.cfg.radius or 2.5
	for _, o in sim.enemies do
		-- (robots of different runs never push each other: neither one is there for the other's players)
		if o ~= e and o.alive and o.solo == e.solo then
			local min = er + (o.cfg.radius or 2.5)
			local dx, dz = e.x - o.x, e.z - o.z
			if dx >= min or dx <= -min or dz >= min or dz <= -min then
				continue
			end
			local dy = if flyer then e.y - o.y else 0
			local d2 = dx * dx + dy * dy + dz * dz
			if d2 < min * min and d2 > 1e-4 then
				local d = math.sqrt(d2)
				local push = (min - d) * 0.5
				if flyer then
					flyShift(sim, e, dx / d * push, dz / d * push)
					e.y += dy / d * push
					flyBounds(sim, e)
				elseif groundClear(sim, e, dx / d, dz / d, push) then
					e.x, e.z = e.x + dx / d * push, e.z + dz / d * push
					-- (polish pass) feet stay on the floor it was pushed onto (a push off a kerb never leaves it floating)
					e.y = sim.heightAt(e.x, e.z, e.y) + halfHeight(e.cfg)
				end
			end
		end
	end
end

-- A robot's shot damage before its coefficient: Formulas.enemyDamage from its own config (an evil twin's
-- config is its path's style, not Config.Enemies.EvilTwin's)
local function shotDamage(sim: Sim, e: Enemy): number
	local s = sim.config.Enemies.scale
	return (s.dmgBase + s.dmgPerLevel * e.level) * e.cfg.coeff * (if e.hard then e.hard.dmg else 1)
end

-- Fire a shot from the enemy toward a point (or along a direction for the sentry)
local function shoot(
	sim: Sim,
	e: Enemy,
	tx: number,
	ty: number,
	tz: number,
	speed: number,
	radius: number,
	range: number,
	coeff: number?,
	home: number?,
	turn: number?,
	special: { [string]: any }? -- style, cc, ccTime, ccValue, pull (the new types' special shots)
): Shot?
	if e.dmgMult == 0 then
		return nil -- a harmless robot (the opening's first drone) never fires
	end
	-- (2026-12-18, the squad brain) a shot at its hero aims where the hero was a reaction time ago, led a little
	tx, ty, tz = SquadSim.aim(sim, e, tx, ty, tz, speed)
	local dx, dy, dz = tx - e.x, ty - e.y, tz - e.z
	local d = math.sqrt(dx * dx + dy * dy + dz * dz)
	if d < 1e-3 then
		return nil
	end
	dx, dy, dz = dx / d, dy / d, dz / d
	if Status.has(e.status, "blind", sim.now) then
		-- blinded: shots go up to 25 degrees wide
		local a = (sim.rngNext() - 0.5) * math.rad(50)
		dx, dz = dx * math.cos(a) - dz * math.sin(a), dx * math.sin(a) + dz * math.cos(a)
		dy += (sim.rngNext() - 0.5) * 0.4
	end
	local rallyDmg = rallied(sim, e)
	local damage = shotDamage(sim, e) * (coeff or 1) * (e.dmgMult or 1) * rallyDmg
	local muzzle = 1.2
	local sp: { [string]: any } = special or {}
	local shot: Shot = {
		x = e.x + dx * muzzle,
		y = e.y + 0.8,
		z = e.z + dz * muzzle,
		vx = dx * speed,
		vy = dy * speed,
		vz = dz * speed,
		life = range * 1.6 / speed,
		damage = damage,
		enemyId = e.id,
		radius = radius,
		home = home,
		turn = turn,
		sea = if home and e.cfg.sea then true else nil,
		style = sp.style,
		cc = sp.cc,
		ccTime = sp.ccTime,
		ccValue = sp.ccValue,
		pull = sp.pull,
		solo = e.solo,
	}
	table.insert(sim.shots, shot)
	table.insert(sim.events, {
		k = "shot",
		e = e.id,
		x = shot.x,
		y = shot.y,
		z = shot.z,
		vx = shot.vx,
		vy = shot.vy,
		vz = shot.vz,
		home = home,
		turn = turn,
		style = sp.style,
	})
	return shot
end

-- cc: an optional crowd control the hit puts on the hero ({ cc, time, value }: the Shield Bearer's bash)
local function melee(sim: Sim, e: Enemy, h: Hero, coeff: number, cc: { [string]: any }?)
	if e.dmgMult == 0 then
		return
	end
	local damage = (sim.config.Enemies.scale.dmgBase + sim.config.Enemies.scale.dmgPerLevel * e.level)
		* coeff
		* (e.dmgMult or 1)
		* (if e.hard then e.hard.dmg else 1)
		* (rallied(sim, e))
	table.insert(sim.events, {
		k = "hit",
		hero = h.id,
		damage = damage,
		e = e.id,
		melee = true,
		cc = if cc then cc.cc else nil,
		ccTime = if cc then cc.time else nil,
		ccValue = if cc then cc.value else nil,
		breaker = if cc and cc.breaker then true else nil, -- WP6: a Sneak Bot's lunge breaks a hero's block
	})
end

-- A plain strike with a tell (EL 839, Config.Enemies.melee.tell): the robot winds up (a "tell" event: devices draw
-- its arm back and a glint), and the blow lands `tell` s later on the hero if it is still within reach + slack and
-- the robot is still free to swing (a stun, a throw or a hold in the meantime cancels it: an interrupt). No tell
-- configured: it lands at once as before.
local function tellMelee(
	sim: Sim,
	e: Enemy,
	h: Hero,
	coeff: number,
	reach: number,
	back: boolean?,
	cc: { [string]: any }? -- a crowd control the blow carries (a crawler's ankle grab)
)
	local M = sim.config.Enemies.melee
	local t = M and M.tell or 0
	if t <= 0 then
		melee(sim, e, h, coeff, cc)
		table.insert(sim.events, { k = "swing", e = e.id, back = back })
		return
	end
	if e.dmgMult == 0 then
		return
	end
	table.insert(sim.tells, {
		e = e,
		hero = h.id,
		coeff = coeff,
		cc = cc,
		at = sim.now + t,
		reach = reach + (M.slack or 0),
		back = back,
	})
	table.insert(sim.events, { k = "tell", e = e.id, t = t, hero = h.id })
end

-- The tells due now: each lands on a hero still in reach, or whiffs (a "swing" either way: the blow is thrown)
local function stepTells(sim: Sim, heroes: { Hero })
	local list = sim.tells
	if #list == 0 then
		return
	end
	local now = sim.now
	for i = #list, 1, -1 do
		local t = list[i]
		if now < t.at then
			continue
		end
		table.remove(list, i)
		local e = t.e
		if
			not e.alive
			or e.launch
			or e.held
			or not Status.canAct(e.status, now)
			or EnemySim.flinching(e, now)
		then
			continue -- interrupted (a flinch too: the hero's hit got in first)
		end
		table.insert(sim.events, { k = "swing", e = e.id, back = t.back })
		for _, h in heroes do
			if h.id == t.hero then
				if h.alive and dist2(e.x, e.z, h.x, h.z) <= t.reach and math.abs(h.y - e.y) < 8 then
					melee(sim, e, h, t.coeff, t.cc)
				end
				break
			end
		end
	end
end

local function attackersOf(sim: Sim, heroId: number, except: Enemy): number
	-- robots already after this hero (weighted: a small Swarmer counts a third)
	local n = 0
	for _, o in sim.enemies do
		if
			o ~= except
			and o.alive
			and o.target == heroId
			and (o.state == EnemySim.ATTACK or o.state == EnemySim.CHASE or o.disguised)
		then
			n += o.cfg.attackWeight or 1 -- three Swarmers count as one robot
		end
	end
	return n
end

-- (polish pass 6, perf) attackersOf for every hero at once: one pass over the robots (the same sums, added in the same
-- order) where a pick over a crowd of heroes made one pass a hero. The sim's own scratch table, cleared in place; valid
-- until the next call (nothing in between changes a robot's target or state).
local function attackTally(sim: Sim, except: Enemy): { [number]: number }
	local o = sim :: any
	local tally = o.attackTally
	if not tally then
		tally = {}
		o.attackTally = tally
	end
	table.clear(tally)
	for _, r in sim.enemies do
		local t = r.target
		-- (polish pass 27) a disguised Mimic stalking its hero counts too (it walks as a citizen, state Patrol): a group
		-- of Mimics all stalked and sprang on one hero
		if
			t
			and r ~= except
			and r.alive
			and (r.state == EnemySim.ATTACK or r.state == EnemySim.CHASE or r.disguised)
		then
			tally[t] = (tally[t] or 0) + (r.cfg.attackWeight or 1)
		end
	end
	return tally
end
EnemySim.attackTally = attackTally
EnemySim.attackersOf = attackersOf

-- (polish pass 5, playing together) a boss or mini boss (not a hero's own evil twin, which hunts only them) keeps a
-- threat tally
function EnemySim.threatKeeper(e: any): boolean
	local cfg = e.cfg
	return (e.boss or cfg.boss or cfg.miniBoss) and not cfg.travel or false
end

-- A hero's threat on robot e at `now`: their damage, fading by half each Config.Enemies.caps.bossAggro.fade s
function EnemySim.threatOf(config: any, e: any, heroId: number, now: number): number
	local row = e.threat and e.threat[heroId]
	if not row then
		return 0
	end
	local fade = config.Enemies.caps.bossAggro.fade
	return row[1] * 0.5 ^ ((now - row[2]) / fade)
end

function EnemySim.addThreat(config: any, e: any, heroId: number, dealt: number, now: number)
	local t = e.threat
	if not t then
		t = {}
		e.threat = t
	end
	local was = EnemySim.threatOf(config, e, heroId, now)
	local row = t[heroId]
	if row then
		row[1], row[2] = was + dealt, now -- (polish pass 27, perf) the row is kept: no new table a hit
	else
		t[heroId] = { dealt, now }
	end
end

-- (polish pass 27) A taunt from hero `src` leaves it Config.Enemies.caps.tauntHold times the top threat on robot e (at
-- least bossAggro.share of its health), so once the taunt runs out the robot stays on the tank until someone
-- out-damages that by the turn ratio
function EnemySim.tauntThreat(config: any, e: any, src: number, now: number)
	local caps = config.Enemies.caps
	local hold = caps.tauntHold
	if not hold then
		return
	end
	local top = 0
	if e.threat then
		for id in e.threat do
			top = math.max(top, EnemySim.threatOf(config, e, id, now))
		end
	end
	local want = math.max(top * hold, e.maxHealth * caps.bossAggro.share)
	local mine = EnemySim.threatOf(config, e, src, now)
	if want > mine then
		EnemySim.addThreat(config, e, src, want - mine, now)
	end
end

-- The hero a boss should turn to (or nil to keep its target): the top threat in reach once it beats the target's by
-- `ratio` and is `share` of its health
function EnemySim.bossTurn(
	config: any,
	e: any,
	targetId: number?,
	heroes: { any },
	now: number,
	reach: number,
	rule: any? -- (polish pass 27) a plain robot's caps.hitTurn in place of caps.bossAggro
): any?
	local A = rule or config.Enemies.caps.bossAggro
	if not A or not e.threat then
		return nil
	end
	local mine = if targetId then EnemySim.threatOf(config, e, targetId, now) else 0
	local best, bestT = nil, math.max(mine * A.ratio, e.maxHealth * A.share)
	for _, h in heroes do
		if h.alive and h.id ~= targetId and not h.quiet and not h.cloak then -- (polish pass 35) nor a cloak
			local t = EnemySim.threatOf(config, e, h.id, now)
			local d = dist3(e.x, e.y, e.z, h.x, h.y, h.z)
			if t > bestT and d <= reach then
				best, bestT = h, t
			end
		end
	end
	return best
end

-- Is robot e in the middle of an attack (a wind-up, an aim, a hook or net out, a lunge)? A turn to another hero then
-- waits (polish pass 27): a slam already shown on the floor lands where it was shown
function EnemySim.striking(e: any, now: number): boolean
	return (e.windupUntil or 0) > now
		or (e.aimUntil or 0) > now
		or (e.hookUntil or 0) > now
		or (e.lungeUntil or 0) > now
end

-- A ground robot's or a flier's line from (ax, ay, az) to (bx, by, bz) is clear of buildings (polish pass 27): the
-- roofs and walls the city's heights know, looked at every stud (at most 48 looks: a long sight line every few). A Sniper only aims along one
-- and a slam, sweep, shockwave or dive only lands on a hero it has one to: none reached a hero round a corner.
function EnemySim.lineClear(
	sim: Sim,
	ax: number,
	ay: number,
	az: number,
	bx: number,
	by: number,
	bz: number
): boolean
	local dx, dy, dz = bx - ax, by - ay, bz - az
	local len = math.sqrt(dx * dx + dy * dy + dz * dz)
	local n = math.min(math.ceil(len), 48)
	for k = 1, n - 1 do
		local t = k / n
		local y = ay + dy * t
		if y < sim.heightAt(ax + dx * t, az + dz * t, y) then
			return false
		end
	end
	return true
end
local lineClear = EnemySim.lineClear

-- An area blow from robot e reaches hero h: nothing stands between their bodies (polish pass 27)
local function blowReaches(sim: Sim, e: Enemy, h: Hero): boolean
	return lineClear(sim, e.x, e.y, e.z, h.x, h.y, h.z)
end

local function nearestHeroDist(e: Enemy, heroes: { Hero }): number
	local best = math.huge
	for _, h in heroes do
		if h.alive then
			best = math.min(best, dist3(e.x, e.y, e.z, h.x, h.y, h.z))
		end
	end
	return best
end

-- A hero at least `over` studs above the ground or roof under it (an Interceptor's prey)
-- (polish pass 6, perf) the ground under each hero is read once a step (every Interceptor's pick read it again for
-- every hero in the server, each think)
local function airborne(sim: Sim, h: Hero, over: number): boolean
	local o = sim :: any
	local cache = o.groundUnder
	if not cache then
		cache = setmetatable({}, { __mode = "k" }) -- (by the hero's table: gone with it)
		o.groundUnder = cache
	end
	local g = cache[h]
	if not g then
		g = {}
		cache[h] = g
	end
	if g[5] ~= sim.now or g[1] ~= h.x or g[2] ~= h.y or g[3] ~= h.z then
		g[1], g[2], g[3], g[4], g[5] = h.x, h.y, h.z, sim.heightAt(h.x, h.z, h.y), sim.now
	end
	return h.y - g[4] >= over
end

-- (polish pass 27) A plain robot turns to the hero hurting it (Config.Enemies.caps.hitTurn): the top of its fading
-- threat tally within its reach, once that beats its target's by `ratio` and is `share` of its health, and only onto a
-- hero with a free place in the attackingOneHero ring. Looked at every `every` s. True when it turned (e.target set).
-- It used to keep its first hero for good: a robot on a hero who walked off stood there while another hero hit it.
function EnemySim.hitTurn(sim: Sim, e: Enemy, target: Hero, heroes: { Hero }): boolean
	local caps = sim.config.Enemies.caps
	local H = caps.hitTurn
	local now = sim.now
	e.aggroAt = now + H.every
	local turn = EnemySim.bossTurn(sim.config, e, target.id, heroes, now, e.cfg.aggro * 1.6, H)
	if not turn or (e.cfg.hunter and not airborne(sim, turn, e.cfg.airborne)) then
		return false
	end
	if (attackTally(sim, e)[turn.id] or 0) >= caps.attackingOneHero then
		return false -- that hero has robots enough on it: this one stays where it is
	end
	e.target = turn.id
	return true
end

-- Keep, drop or pick a target. Taunts force one; blind stops new picks.
local function upkeepTarget(sim: Sim, e: Enemy, heroes: { Hero }): Hero?
	local cfg = e.cfg
	local now = sim.now
	local taunt = Status.get(e.status, "taunt", now)
	if taunt and taunt.src then
		local h = findHero(heroes, taunt.src)
		if h and h.alive then
			e.target = h.id
			return h
		end
	end
	local target = findHero(heroes, e.target)
	-- an Interceptor hunts only heroes in the air (it lets one go once it has been down a moment); (polish pass 27,
	-- perf) airborne() is called straight: the closure it was wrapped in was made again every think of every robot
	if target and cfg.hunter then
		if airborne(sim, target, cfg.airborne) then
			e.airSeen = now
		elseif now - e.airSeen > 2 then
			target = nil
			e.target = nil
		end
	end
	if
		target and (not target.alive or dist3(e.x, e.y, e.z, target.x, target.y, target.z) > cfg.aggro * 1.6)
	then
		target = nil
		e.target = nil
	end
	local S = sim.config.Stealth
	if target and target.cloak and S then
		-- the Rogue's cloak: a robot on it loses it past a bump, and searches where it last was
		if dist3(e.x, e.y, e.z, target.x, target.y, target.z) > S.rogue.cloak.bump then
			e.lookX, e.lookZ, e.lookUntil = target.x, target.z, now + S.awareness.hold
			target = nil
			e.target = nil
			e.aware, e.sus = EnemySim.SUSPICIOUS, S.awareness.search
		end
	end
	e.waitHero = nil
	local caps = sim.config.Enemies.caps
	-- (polish pass 5, playing together) a boss turns to whoever hurts it most (with some stickiness), and a chasing
	-- robot on a crowded hero moves to a free one near it: no six robots on one hero while the rest stand free
	if target and #heroes > 1 and not Status.has(e.status, "blind", now) then
		if EnemySim.threatKeeper(e) then
			if now >= (e.aggroAt or 0) then
				e.aggroAt = now + caps.bossAggro.every
				local turn = EnemySim.bossTurn(sim.config, e, target.id, heroes, now, cfg.aggro * 1.6)
				if turn and (not cfg.hunter or airborne(sim, turn, cfg.airborne)) then
					target = turn
					e.target = turn.id
				end
			end
		elseif
			caps.hitTurn
			and e.threat
			and not cfg.travel
			and now >= (e.aggroAt or 0)
			and not EnemySim.striking(e, now)
			and EnemySim.hitTurn(sim, e, target, heroes)
		then
			target = findHero(heroes, e.target) :: Hero
		elseif
			caps.rebalance
			and not cfg.travel
			and e.state ~= EnemySim.ATTACK
			and now >= (e.rebalAt or 0)
		then
			local R = caps.rebalance
			e.rebalAt = now + R.every
			local tally = attackTally(sim, e)
			local mine = tally[target.id] or 0
			if mine >= R.crowd then
				local dT = dist3(e.x, e.y, e.z, target.x, target.y, target.z)
				local best, bestN = nil, mine - R.gap + 1
				for _, h in heroes do
					if
						h.alive
						and h ~= target
						and not h.quiet
						and not h.cloak -- (polish pass 35)
						and (not cfg.hunter or airborne(sim, h, cfg.airborne))
					then
						local d = dist3(e.x, e.y, e.z, h.x, h.y, h.z)
						if d < cfg.aggro and d <= dT + R.slack then
							local n = tally[h.id] or 0
							if n < bestN then
								best, bestN = h, n
							end
						end
					end
				end
				if best then
					target = best
					e.target = best.id
				end
			end
		end
	end
	if not target and not Status.has(e.status, "blind", now) then
		local best, bestD = nil, math.huge
		local waitD = math.huge
		local tally: { [number]: number }? = nil -- (polish pass 6) counted once, on the first hero in reach
		for _, h in heroes do
			if h.alive and (not cfg.hunter or airborne(sim, h, cfg.airborne)) then
				local d = dist3(e.x, e.y, e.z, h.x, h.y, h.z)
				-- a quiet hero only once this robot is alerted to it (it saw or heard it); a lure from its radius.
				-- (polish pass 35) a cloaked hero (or a guise) never past a bump, loud or not: cloaked straight after a
				-- cast, a robot let go of it and took it back by distance on the same think, every think (the cloak did
				-- nothing for its first 2.5 s and 10 "aware" events a second went out)
				local reach = if h.cloak and S
					then (if d <= S.rogue.cloak.bump then cfg.aggro else -1)
					elseif h.quiet then (if e.aware >= EnemySim.ALERTED and e.susHero == h.id
						then cfg.aggro * 1.6
						else -1)
					else math.max(cfg.aggro, h.lure or 0)
				-- (polish pass 5) each robot already on a hero puts them `spread` studs farther (a party splits a squad)
				local n = 0
				if d < reach then
					tally = tally or attackTally(sim, e)
					n = (tally :: any)[h.id] or 0
				end
				local score = d + n * (caps.spread or 0)
				if d < reach and score < bestD then
					if n < caps.attackingOneHero then
						best, bestD = h, score
					elseif d < waitD then
						-- (polish pass) this hero has robots enough on it: this one waits its turn round the fight
						e.waitHero, waitD = h, d
					end
				end
			end
		end
		target = best
		e.target = if best then best.id else nil
		if best then
			e.airSeen = now
			if
				best.lure
				and dist3(e.x, e.y, e.z, best.x, best.y, best.z) > cfg.aggro
				and e.aware < EnemySim.SUSPICIOUS
			then
				-- drawn by a Rogue's lure from past its sight: it comes to look ("?")
				e.aware = EnemySim.SUSPICIOUS
				e.susAt = now
				table.insert(
					sim.events,
					{ k = "aware", e = e.id, x = e.x, y = e.y, z = e.z, lvl = 1, hero = best.id }
				)
			end
		end
	end
	return target
end

local function wander(sim: Sim, e: Enemy, speed: number, dt: number, radius: number)
	local now = sim.now
	if now >= e.wpUntil then
		local ang = sim.rngNext() * math.pi * 2
		local r = 10 + sim.rngNext() * radius
		e.wpX = e.homeX + math.cos(ang) * r
		e.wpZ = e.homeZ + math.sin(ang) * r
		if e.ai == "flyer" then
			local hover = e.cfg.hover.min + sim.rngNext() * (e.cfg.hover.max - e.cfg.hover.min)
			e.wpY = sim.heightAt(e.wpX, e.wpZ, e.y) + hover
		end
		e.wpUntil = now + 3 + sim.rngNext() * 2
	end
	if e.ai == "flyer" then
		moveToward(sim, e, e.wpX, e.wpY, e.wpZ, speed, dt)
	elseif walk(sim, e, e.wpX, e.wpZ, speed, dt) == 0 then
		e.wpUntil = now -- blocked: pick another spot
	end
end

local function turnToward(e: Enemy, tx: number, tz: number, rateDeg: number, dt: number): number
	local want = yawTo(tx - e.x, tz - e.z)
	local diff = wrapAngle(want - e.yaw)
	local maxStep = math.rad(rateDeg) * dt
	e.yaw = wrapAngle(e.yaw + math.clamp(diff, -maxStep, maxStep))
	return math.deg(math.abs(wrapAngle(want - e.yaw)))
end

---------------------------------------------------------------------------
-- Brains
---------------------------------------------------------------------------

local function thinkFlyer(
	sim: Sim,
	e: Enemy,
	target: Hero?,
	speed: number,
	canMove: boolean,
	dt: number,
	heroes: { Hero }
)
	local cfg = e.cfg
	local now = sim.now
	local dive = cfg.dive
	local fair = cfg.fair
	-- a fair flyer (the Crane Trooper, 2026-11-21): staggered by a hit, it sinks to the ground and hangs there
	if fair and (e :: any).staggerUntil and (e :: any).staggerUntil > now then
		e.state = EnemySim.ATTACK
		if not cfg.sea then
			-- (polish pass 44) a sea robot (the Diver) stalls where it is: sinking to the seabed took it 20 to 200 studs
			-- under a hero swimming at mid depth, out of a melee hero's reach
			local floorY = sim.heightAt(e.x, e.z, e.y)
			e.y = math.max(floorY + 2.5, e.y - 40 * dt)
		end
		e.vx, e.vy, e.vz = 0, 0, 0
		return
	end
	-- and after each burst it swoops in beside its hero, at the hero's height, and reloads there
	if fair and target and (e :: any).settleUntil and (e :: any).settleUntil > now then
		e.state = EnemySim.ATTACK
		if canMove then
			local ox, oz = e.x - target.x, e.z - target.z
			local ol = math.max(1, math.sqrt(ox * ox + oz * oz))
			local fl = sim.heightAt(target.x, target.z, target.y)
			moveToward(
				sim,
				e,
				target.x + ox / ol * fair.settleRange,
				math.max(target.y + 1, fl + 2.5),
				target.z + oz / ol * fair.settleRange,
				speed * 1.6,
				dt
			)
		end
		e.yaw = yawTo(target.x - e.x, target.z - e.z)
		return
	end
	-- Radiant's dive: the ring showed for the windup; now it drops to the spot and strikes (even if its hero left)
	if dive and e.windupUntil > 0 then
		e.state = EnemySim.ATTACK
		if now >= e.windupUntil then
			e.windupUntil = 0
			local lx, ly, lz = e.lockX :: number, e.lockY :: number, e.lockZ :: number
			table.insert(
				sim.events,
				{ k = "dash", e = e.id, x = e.x, y = e.y, z = e.z, tx = lx, ty = ly, tz = lz }
			)
			e.x, e.y, e.z = lx, ly + 1, lz
			for _, h in heroes do
				if
					h.alive
					and dist3(lx, ly, lz, h.x, h.y, h.z) <= dive.radius
					and lineClear(sim, lx, ly + 1, lz, h.x, h.y, h.z)
				then
					melee(sim, e, h, dive.coeff)
				end
			end
			local floor = sim.heightAt(lx, lz, ly)
			table.insert(sim.events, { k = "slam", e = e.id, x = lx, y = floor, z = lz, r = dive.radius })
			e.nextSpecial = now + dive.every
			-- (nate 2026-11-22: fights must be fun) the landing leaves it dazed on the ground: the opening
			if dive.recover then
				Status.apply(e.status, "stun", dive.recover, now)
			end
		end
		return
	end
	if not e.fled and e.health / e.maxHealth < cfg.fleeBelow and target then
		e.fled = true
		e.fleeUntil = now + cfg.fleeTime
	end
	if e.fleeUntil > now and target then
		e.state = EnemySim.FLEE
		if canMove then
			local dx, dz = e.x - target.x, e.z - target.z
			local d = math.max(1, math.sqrt(dx * dx + dz * dz))
			moveToward(sim, e, e.x + dx / d * 30, target.y + 20, e.z + dz / d * 30, speed, dt)
		end
		return
	end
	if not target then
		if e.move == "net" then
			e.move, e.windupUntil = nil, 0 -- (polish pass 27) its hero is gone: the net's wind-up drops
		end
		e.state = EnemySim.PATROL
		if canMove then
			wander(sim, e, speed * 0.4, dt, 30)
		end
		return
	end
	local d = dist3(e.x, e.y, e.z, target.x, target.y, target.z)
	local floor = sim.heightAt(target.x, target.z, target.y)
	-- out of a grounded hero's reach too long: it comes down beside them for a while (Config.Combat.flyerReach)
	local FR = sim.config.Combat and sim.config.Combat.flyerReach
	if FR then
		local x = e :: any
		local myFloor = sim.heightAt(e.x, e.z, e.y)
		local heroLow = target.y - floor < 4
		if x.lowUntil and x.lowUntil > now then
			if canMove then
				local ox, oz = e.x - target.x, e.z - target.z
				local ol = math.max(1, math.sqrt(ox * ox + oz * oz))
				local r = math.max(6, (cfg.orbit and cfg.orbit.min or 20) * 0.4)
				moveToward(sim, e, target.x + ox / ol * r, floor + FR.low, target.z + oz / ol * r, speed, dt)
			end
			e.yaw = yawTo(target.x - e.x, target.z - e.z)
			e.state = EnemySim.ATTACK
			if e.burstLeft <= 0 and now >= e.nextBurst then
				e.nextBurst = now + cfg.burst.every -- it lands to fight: no bursts while it is down
			end
			return
		end
		if heroLow and e.y - myFloor > FR.high then
			x.highSince = x.highSince or now
			if now - x.highSince >= FR.after then
				x.highSince = nil
				x.lowUntil = now + FR.stay
			end
		else
			x.highSince = nil
		end
	end
	if d > cfg.attackRange then
		e.state = EnemySim.CHASE
		if canMove then
			moveToward(sim, e, target.x, math.max(target.y + 8, floor + 8), target.z, speed, dt)
		end
		return
	end
	-- attack: strafe around the hero at orbit distance and fire bursts
	e.state = EnemySim.ATTACK
	if now >= e.orbitFlip then
		e.orbitDir = -e.orbitDir
		e.orbitFlip = now + 2.5 + sim.rngNext() * 2
	end
	if canMove then
		local ox, oz = e.x - target.x, e.z - target.z
		local ol = math.max(1, math.sqrt(ox * ox + oz * oz))
		local want = math.clamp(ol, cfg.orbit.min, cfg.orbit.max)
		local tangX, tangZ = -oz / ol * e.orbitDir, ox / ol * e.orbitDir
		local side = if fair then fair.strafe else 12
		local px = target.x + ox / ol * want + tangX * side
		local pz = target.z + oz / ol * want + tangZ * side
		moveToward(sim, e, px, math.max(target.y + 6, floor + 6), pz, speed, dt)
	end
	e.yaw = yawTo(target.x - e.x, target.z - e.z)
	if dive and now >= e.nextSpecial and e.burstLeft <= 0 and e.dmgMult ~= 0 then
		-- the dive: a ring under the hero (on the ground, or around a flier) for the windup
		e.windupUntil = now + dive.windup
		e.lockX, e.lockY, e.lockZ = target.x, target.y, target.z
		table.insert(sim.events, {
			k = "warn",
			e = e.id,
			x = target.x,
			y = math.min(target.y, floor + 0.2),
			z = target.z,
			r = dive.radius,
			t = dive.windup,
		})
		return
	end
	if e.burstLeft <= 0 and now >= e.nextBurst then
		e.burstLeft = cfg.burst.shots
		e.nextShot = now
		e.nextBurst = now + cfg.burst.every
	end
	if e.burstLeft > 0 and now >= e.nextShot then
		shoot(
			sim,
			e,
			target.x,
			target.y + 1.5,
			target.z,
			cfg.shotSpeed,
			cfg.shotRadius,
			cfg.attackRange,
			nil,
			nil,
			nil,
			if cfg.shotStyle then { style = cfg.shotStyle } else nil
		)
		e.burstLeft -= 1
		e.nextShot = now + cfg.burst.gap
		if fair and e.burstLeft <= 0 then
			(e :: any).settleUntil = now + fair.settle
		end
	end
	local net = cfg.net
	-- (polish pass 27) the net's tell (net.windup): a glint and red eyes, then the net; a stun or a real hit cuts it
	local netNow = false
	if net and e.move == "net" then
		if e.windupUntil == 0 then
			e.move = nil -- cut off
		elseif now >= e.windupUntil then
			local late = now - e.windupUntil
			e.windupUntil = 0
			e.move = nil
			netNow = late <= 0.3 and (not cfg.hunter or airborne(sim, target, cfg.airborne))
		end
	elseif
		net
		and now >= e.nextSpecial
		and e.dmgMult ~= 0
		and (not cfg.hunter or airborne(sim, target, cfg.airborne))
	then
		e.nextSpecial = now + net.every
		if (net.windup or 0) > 0 then
			e.move = "net"
			e.windupUntil = now + net.windup
			table.insert(sim.events, { k = "tell", e = e.id, t = net.windup, hero = target.id })
		else
			netNow = true
		end
	end
	-- (only at a hero still in the air: in the moment it keeps a landed hero, it shoots but never nets)
	if netNow then
		-- the Interceptor's net: holds a flier a moment, so it drops out of flight
		shoot(
			sim,
			e,
			target.x,
			target.y + 1.5,
			target.z,
			net.shotSpeed,
			net.shotRadius,
			cfg.attackRange,
			0.2,
			nil,
			nil,
			{ style = 2, cc = net.cc, ccTime = net.time }
		)
	end
end

local function thinkThief(sim: Sim, e: Enemy, target: Hero?, speed: number, canMove: boolean, dt: number)
	local cfg = e.cfg
	local now = sim.now
	if not target then
		e.state = EnemySim.PATROL
		if canMove then
			wander(sim, e, speed * 0.45, dt, cfg.loot) -- trots between loot spots
		end
		return
	end
	local d = dist2(e.x, e.z, target.x, target.z)
	local cornered = d <= cfg.cornered or now < e.corneredUntil
	if not cornered then
		e.state = EnemySim.FLEE
		if canMove then
			local dx, dz = e.x - target.x, e.z - target.z
			local l = math.max(1, math.sqrt(dx * dx + dz * dz))
			local moved = walk(sim, e, e.x + dx / l * 20, e.z + dz / l * 20, speed, dt)
			if moved < speed * dt * 0.3 then
				e.corneredUntil = now + 2.5 -- boxed in: turn and fight
			end
		end
		return
	end
	e.state = EnemySim.ATTACK
	e.yaw = yawTo(target.x - e.x, target.z - e.z)
	if d <= cfg.attackRange + 4 and now >= e.nextShot then
		shoot(
			sim,
			e,
			target.x,
			target.y + 1.5,
			target.z,
			cfg.fire.shotSpeed,
			cfg.fire.shotRadius,
			cfg.attackRange
		)
		e.nextShot = now + cfg.fire.every
	elseif d > cfg.attackRange and canMove then
		walk(sim, e, target.x, target.z, speed * 0.6, dt)
	end
end

local function behind(h: Hero, e: Enemy, maxAngle: number): boolean
	if not h.lx or not h.lz then
		return false
	end
	local tx, tz = e.x - h.x, e.z - h.z
	local l = math.sqrt(tx * tx + tz * tz)
	if l < 0.1 then
		return true
	end
	local dot = ((h.lx :: number) * tx + (h.lz :: number) * tz) / l
	return dot <= -math.cos(math.rad(maxAngle))
end

-- A Sneak Bot's lunge after its wind-up (WP6): down the lane to the locked spot at lunge speed; the hero it
-- meets on the way (its target, still in the lane) takes one strike, a breaker against a block. Returns true
-- while the wind-up or the lunge is running (the rest of the brain waits).
local function sneakLunge(sim: Sim, e: Enemy, target: Hero?, canMove: boolean, dt: number): boolean
	local L = e.cfg.lunge
	local now = sim.now
	if e.move == "lunge" then
		if e.windupUntil == 0 then
			e.move = nil -- cut off: a stun, a knock-up or a pull reset the wind-up (an interrupt)
			return false
		end
		if now < e.windupUntil then
			e.state = EnemySim.ATTACK
			return true -- crouched, coiled, still
		end
		e.windupUntil = 0
		e.move = nil
		e.lungeUntil = now + L.time
	end
	if e.lungeUntil <= now then
		return false
	end
	e.state = EnemySim.ATTACK
	if canMove then
		walk(sim, e, e.lungeX, e.lungeZ, L.speed, dt)
	end
	local reach = L.width + sim.config.Enemies.melee.reach
	if target and dist2(e.x, e.z, target.x, target.z) <= reach and math.abs(target.y - e.y) < 6 then
		local back = behind(target, e, e.cfg.stab.behindAngle)
		melee(sim, e, target, L.coeff, { breaker = true })
		table.insert(sim.events, { k = "swing", e = e.id, back = back })
		e.lungeUntil = now -- one strike, then it stands
		e.nextMelee = now + e.cfg.stab.cooldown
	end
	return true
end

local function thinkSneak(sim: Sim, e: Enemy, target: Hero?, speed: number, canMove: boolean, dt: number)
	local cfg = e.cfg
	local now = sim.now
	if cfg.lunge and sneakLunge(sim, e, target, canMove, dt) then
		return
	end
	if not target then
		e.state = EnemySim.PATROL
		if canMove then
			wander(sim, e, speed * 0.35, dt, 30)
		end
		return
	end
	if cfg.cloak and now >= e.nextCloak then
		e.cloakUntil = now + cfg.cloak.time
		e.nextCloak = now + cfg.cloak.every
	end
	local cloaked = now < e.cloakUntil
	-- circle to the hero's back while cloaked, then go straight in
	local gx, gz = target.x, target.z
	local d = dist2(e.x, e.z, target.x, target.z)
	if cloaked and target.lx and target.lz and not behind(target, e, cfg.stab.behindAngle) then
		local fx, fz = target.lx :: number, target.lz :: number
		local sx, sz = -fz, fx
		if (e.x - target.x) * sx + (e.z - target.z) * sz < 0 then
			sx, sz = -sx, -sz -- keep to the side it is already on
		end
		-- wide around the flank, then in at the hero's back quarter
		local side = if d < 14 then 7 else 12
		gx, gz = target.x + sx * side - fx * 3, target.z + sz * side - fz * 3
		e.state = EnemySim.CHASE
		if canMove then
			walk(sim, e, gx, gz, speed, dt)
		end
		return
	end
	local L = cfg.lunge
	if
		L
		and now >= e.nextSpecial
		and d >= L.min
		and d <= L.range
		and math.abs(target.y - e.y) < 6
		and e.dmgMult ~= 0
	then
		-- WP6: the lunge wind-up. It stops, shows itself and locks a spot a little past the hero; a lane shows
		-- on the ground from it to that spot (the "lunge" event) while its eyes go red (the windup flag)
		e.state = EnemySim.ATTACK
		e.yaw = yawTo(target.x - e.x, target.z - e.z)
		e.windupUntil = now + L.windup
		e.move = "lunge"
		e.nextSpecial = now + L.every
		e.cloakUntil = now -- winding up shows it
		local fx, fz = yawDir(e.yaw)
		local reach = math.min(d + L.over, L.range + L.over)
		e.lungeX, e.lungeZ = e.x + fx * reach, e.z + fz * reach
		local floor = e.y - halfHeight(cfg)
		table.insert(sim.events, {
			k = "lunge",
			e = e.id,
			x = e.x,
			y = floor,
			z = e.z,
			tx = e.lungeX,
			ty = sim.heightAt(e.lungeX, e.lungeZ, e.y),
			tz = e.lungeZ,
			t = L.windup,
			w = L.width,
		})
		return
	end
	if d > cfg.attackRange then
		e.state = EnemySim.CHASE
		if canMove then
			walk(sim, e, gx, gz, speed, dt)
		end
		return
	end
	e.state = EnemySim.ATTACK
	e.yaw = yawTo(target.x - e.x, target.z - e.z)
	if now >= e.nextMelee and math.abs(target.y - e.y) < 8 then
		local back = behind(target, e, cfg.stab.behindAngle)
		tellMelee(
			sim,
			e,
			target,
			if back then cfg.stab.backCoeff else cfg.stab.frontCoeff,
			cfg.attackRange,
			back
		)
		e.nextMelee = now + cfg.stab.cooldown
		e.cloakUntil = now -- striking reveals it
	end
end

-- The flat distance from (px, pz) to the segment a..b
local function segDist2(px: number, pz: number, ax: number, az: number, bx: number, bz: number): number
	local vx, vz = bx - ax, bz - az
	local l2 = vx * vx + vz * vz
	local t = if l2 > 1e-9 then math.clamp(((px - ax) * vx + (pz - az) * vz) / l2, 0, 1) else 0
	return dist2(px, pz, ax + vx * t, az + vz * t)
end

-- A ground robot's flat step to (nx, nz) is clear: no wall (a roof more than a step up) and no water
local function clearStep(sim: Sim, e: Enemy, nx: number, nz: number): boolean
	return sim.heightAt(nx, nz, e.y) <= e.y - halfHeight(e.cfg) + 2.5
		and not sim.water(nx, sim.waterTop + 1, nz)
end

-- Bulwark's charge (lore step 4): straight down the lane it showed, up to `dist` studs or the first wall; a hero
-- in the lane is hit and stunned
local function charge(sim: Sim, e: Enemy, heroes: { Hero })
	local ch = e.cfg.charge
	local fx, fz = yawDir(e.yaw)
	local sx, sy, sz = e.x, e.y, e.z
	local go = 0
	local r = bodyRadius(e)
	while go + 1 <= ch.dist and clearStep(sim, e, sx + fx * (go + 1 + r), sz + fz * (go + 1 + r)) do
		go += 1
	end
	local ex, ez = sx + fx * go, sz + fz * go
	local reach = ch.width + sim.config.Enemies.melee.reach
	for _, h in heroes do
		if h.alive and math.abs(h.y - sy) <= 7 and segDist2(h.x, h.z, sx, sz, ex, ez) <= reach then
			melee(sim, e, h, ch.coeff, { cc = "stun", time = ch.stun })
		end
	end
	e.x, e.z = ex, ez
	e.y = sim.heightAt(ex, ez, sy) + halfHeight(e.cfg)
	table.insert(sim.events, { k = "dash", e = e.id, x = sx, y = sy, z = sz, tx = ex, ty = e.y, tz = ez })
	-- (nate 2026-11-22) a charge that missed leaves it skidding, open (longer if it hit a wall: go < dist)
	if ch.recover then
		Status.apply(e.status, "stun", ch.recover * (if go < ch.dist then 1.5 else 1), sim.now)
	end
end

local function thinkBrute(
	sim: Sim,
	e: Enemy,
	target: Hero?,
	speed: number,
	canMove: boolean,
	dt: number,
	heroes: { Hero }
)
	local cfg = e.cfg
	local now = sim.now
	-- a slam (or a fake's shockwave or charge) on the way finishes even if the target left
	if e.windupUntil > 0 then
		if now >= e.windupUntil then
			e.windupUntil = 0
			local move = e.move or "slam"
			e.move = nil
			local floor = e.y - halfHeight(cfg)
			if move == "charge" then
				charge(sim, e, heroes)
			elseif move == "shock" then
				-- a wide ring along the ground: a hero standing in it is hit; one in the air (a jump) is not
				local w = cfg.shockwave
				local reach = w.radius + sim.config.Enemies.melee.reach
				for _, h in heroes do
					if
						h.alive
						and dist2(e.x, e.z, h.x, h.z) <= reach
						and math.abs(h.y - e.y) <= 10
						and not airborne(sim, h, w.height + 3)
						and blowReaches(sim, e, h)
					then
						melee(sim, e, h, w.coeff)
					end
				end
				table.insert(sim.events, { k = "slam", e = e.id, x = e.x, y = floor, z = e.z, r = w.radius })
				e.nextMelee = now + cfg.slam.every
			else
				local reach = cfg.slam.radius + sim.config.Enemies.melee.reach
				for _, h in heroes do
					if
						h.alive
						and dist2(e.x, e.z, h.x, h.z) <= reach
						and math.abs(h.y - e.y) <= 7
						and blowReaches(sim, e, h)
					then
						melee(sim, e, h, cfg.coeff)
					end
				end
				table.insert(
					sim.events,
					{ k = "slam", e = e.id, x = e.x, y = floor, z = e.z, r = cfg.slam.radius }
				)
				e.nextMelee = now + cfg.slam.every
			end
		end
		e.state = EnemySim.ATTACK
		return
	end
	if not target then
		e.state = EnemySim.PATROL
		if canMove then
			wander(sim, e, speed * 0.5, dt, 25)
		end
		return
	end
	local d = dist2(e.x, e.z, target.x, target.z)
	local ch = cfg.charge
	if
		ch
		and now >= e.nextSpecial
		and d >= ch.min
		and d <= ch.range
		and math.abs(target.y - e.y) <= 10
		and e.dmgMult ~= 0
	then
		-- a fake's charge: a lane shows in front of it for the windup, then it runs down it
		e.state = EnemySim.ATTACK
		e.yaw = yawTo(target.x - e.x, target.z - e.z)
		e.windupUntil = now + ch.windup
		e.move = "charge"
		e.nextSpecial = now + ch.every
		table.insert(sim.events, {
			k = "warn",
			e = e.id,
			x = e.x,
			y = e.y - halfHeight(cfg),
			z = e.z,
			r = ch.dist,
			t = ch.windup,
			arc = math.deg(2 * math.atan(ch.width / ch.dist)) * 2,
			yaw = e.yaw,
		})
		return
	end
	if d > cfg.attackRange or math.abs(target.y - e.y) > 10 then
		e.state = EnemySim.CHASE
		if canMove then
			walk(sim, e, target.x, target.z, speed, dt)
		end
		return
	end
	e.state = EnemySim.ATTACK
	e.yaw = yawTo(target.x - e.x, target.z - e.z)
	if now >= e.nextMelee then
		-- every Nth slam of a fake's is a shockwave: wider, with a longer warning
		local w = cfg.shockwave
		e.slams += 1
		local shock = w ~= nil and e.slams % w.nth == 0
		e.move = if shock then "shock" else "slam"
		local r = if shock then w.radius else cfg.slam.radius
		local t = if shock then w.windup else cfg.slam.windup
		e.windupUntil = now + t
		table.insert(sim.events, {
			k = "warn",
			e = e.id,
			x = e.x,
			y = e.y - halfHeight(cfg),
			z = e.z,
			r = r,
			t = t,
		})
	end
end

local function thinkSentry(sim: Sim, e: Enemy, target: Hero?, dt: number)
	local cfg = e.cfg
	local now = sim.now
	if now >= e.nextShield then
		e.shieldUntil = now + cfg.shield.time
		e.nextShield = now + cfg.shield.every
	end
	if not target then
		e.state = EnemySim.PATROL
		e.yaw = wrapAngle(e.yaw + math.rad(20) * dt) -- slow scan
		return
	end
	e.state = EnemySim.ATTACK
	local off = turnToward(e, target.x, target.z, cfg.turnRate, dt)
	local d = dist3(e.x, e.y, e.z, target.x, target.y, target.z)
	if off <= cfg.aimCone and d <= cfg.attackRange and now >= e.nextShot then
		-- fires along its facing (pitched at the target), so circling fast beats it
		local fx, fz = yawDir(e.yaw)
		local flatD = dist2(e.x, e.z, target.x, target.z)
		local home = cfg.fire.home -- a torpedo sentry's shots turn after the hero
		shoot(
			sim,
			e,
			e.x + fx * flatD,
			target.y + 1.5,
			e.z + fz * flatD,
			cfg.fire.shotSpeed,
			cfg.fire.shotRadius,
			cfg.attackRange,
			cfg.fire.coeff,
			if home then target.id else nil,
			if home then math.rad(home) else nil
		)
		e.nextShot = now + cfg.fire.every
	end
end

local function thinkGuard(
	sim: Sim,
	e: Enemy,
	target: Hero?,
	speed: number,
	canMove: boolean,
	dt: number,
	heroes: { Hero }
)
	local cfg = e.cfg
	local now = sim.now
	if e.windupUntil > 0 then
		if now >= e.windupUntil then
			e.windupUntil = 0
			local reach = cfg.sweep.radius + sim.config.Enemies.melee.reach
			local fx, fz = yawDir(e.yaw)
			local half = math.cos(math.rad(cfg.sweep.arc / 2))
			for _, h in heroes do
				local dx, dz = h.x - e.x, h.z - e.z
				local l = math.sqrt(dx * dx + dz * dz)
				if
					h.alive
					and l <= reach
					and math.abs(h.y - e.y) <= 7
					and (l < 1 or (fx * dx + fz * dz) / l >= half)
					and blowReaches(sim, e, h)
				then
					melee(sim, e, h, cfg.coeff, cfg.bash) -- a Shield Bearer's bash also slows
				end
			end
			table.insert(sim.events, { k = "swing", e = e.id })
			e.nextMelee = now + cfg.sweep.every
		end
		e.state = EnemySim.ATTACK
		return
	end
	if not target then
		e.state = EnemySim.PATROL
		if canMove then
			wander(sim, e, speed * 0.4, dt, 20)
		end
		return
	end
	-- always turns to face the target: heroes must work around the guard
	turnToward(e, target.x, target.z, cfg.turnRate, dt)
	local keepYaw = e.yaw
	local d = dist2(e.x, e.z, target.x, target.z)
	if d > cfg.attackRange then
		e.state = EnemySim.CHASE
		if canMove then
			walk(sim, e, target.x, target.z, speed, dt)
			e.yaw = keepYaw
		end
		return
	end
	e.state = EnemySim.ATTACK
	if now >= e.nextMelee and math.abs(target.y - e.y) <= 8 then
		e.windupUntil = now + cfg.sweep.windup
		table.insert(sim.events, {
			k = "warn",
			e = e.id,
			x = e.x,
			y = e.y - halfHeight(cfg),
			z = e.z,
			r = cfg.sweep.radius,
			t = cfg.sweep.windup,
			arc = cfg.sweep.arc,
			yaw = e.yaw,
		})
	end
end

-- Ground robots that keep a range from their hero: back off inside `min`, close in past `max`. Returns the
-- flat distance.
local function keepRange(
	sim: Sim,
	e: Enemy,
	target: Hero,
	min: number,
	max: number,
	speed: number,
	canMove: boolean,
	dt: number
): (number, boolean)
	local d = dist2(e.x, e.z, target.x, target.z)
	local cornered = false
	if canMove then
		if d < min then
			local dx, dz = e.x - target.x, e.z - target.z
			local l = math.max(1, math.sqrt(dx * dx + dz * dz))
			-- backed into a wall (a small room, a tunnel's end): it stands and fights instead of pawing the wall
			cornered = walk(sim, e, e.x + dx / l * 20, e.z + dz / l * 20, speed, dt) < speed * dt * 0.25
		elseif d > max then
			walk(sim, e, target.x, target.z, speed, dt)
		end
	end
	return d, cornered
end

local function rangeState(d: number, min: number, max: number, cornered: boolean?): number
	if cornered and d < min then
		return EnemySim.ATTACK
	end
	return if d < min then EnemySim.FLEE elseif d > max then EnemySim.CHASE else EnemySim.ATTACK
end

-- Captain: hangs back behind its squad, fires a sidearm, and every so often raises an arm and rallies the
-- robots near it
local function thinkCaptain(sim: Sim, e: Enemy, target: Hero?, speed: number, canMove: boolean, dt: number)
	local cfg = e.cfg
	local now = sim.now
	local r = cfg.rally
	if e.windupUntil > 0 then
		e.state = EnemySim.ATTACK
		if now >= e.windupUntil then
			e.windupUntil = 0
			for _, o in sim.enemies do
				if o.alive and o.solo == e.solo and dist3(e.x, e.y, e.z, o.x, o.y, o.z) <= r.radius then
					o.rallyUntil = now + r.time
					o.rallyBy = e.id
				end
			end
			table.insert(sim.events, { k = "rally", e = e.id, x = e.x, y = e.y, z = e.z, r = r.radius })
			e.nextSpecial = now + r.every
		end
		return
	end
	if not target then
		e.state = EnemySim.PATROL
		if canMove then
			wander(sim, e, speed * 0.4, dt, 25)
		end
		return
	end
	local d, cornered = keepRange(sim, e, target, cfg.keep.min, cfg.keep.max, speed, canMove, dt)
	e.state = rangeState(d, cfg.keep.min, cfg.keep.max, cornered)
	e.yaw = yawTo(target.x - e.x, target.z - e.z)
	if now >= e.nextSpecial and e.dmgMult ~= 0 then
		e.windupUntil = now + r.windup -- the arm goes up: the rally comes at the end
		return
	end
	if d <= cfg.attackRange and now >= e.nextShot then
		shoot(
			sim,
			e,
			target.x,
			target.y + 1.5,
			target.z,
			cfg.fire.shotSpeed,
			cfg.fire.shotRadius,
			cfg.attackRange
		)
		e.nextShot = now + cfg.fire.every
	end
end

-- Skylance's dash (lore step 4): after a throw, a quick dash to one side of its hero (the other side next
-- time); it stays put if both sides are a wall or the water
local function dashAside(sim: Sim, e: Enemy, target: Hero)
	local dist = e.cfg.dash.dist
	local dx, dz = target.x - e.x, target.z - e.z
	local l = math.max(1e-3, math.sqrt(dx * dx + dz * dz))
	local sx, sz = -dz / l, dx / l
	e.orbitDir = -e.orbitDir
	for k = 1, 2 do
		local sign = if k == 1 then e.orbitDir else -e.orbitDir -- (polish pass 27, perf) no table a dash
		local nx, nz = e.x + sx * sign * dist, e.z + sz * sign * dist
		-- every stud of the dash out to the body's edge (a thin wall between is a wall), and no water there
		if groundClear(sim, e, sx * sign, sz * sign, dist) and clearStep(sim, e, nx, nz) then
			local fx, fy, fz = e.x, e.y, e.z
			e.x, e.z = nx, nz
			e.y = sim.heightAt(nx, nz, fy) + halfHeight(e.cfg)
			table.insert(
				sim.events,
				{ k = "dash", e = e.id, x = fx, y = fy, z = fz, tx = nx, ty = e.y, tz = nz }
			)
			return
		end
	end
end

-- Sniper: keeps far, puts a laser on its hero, locks the aim for the last moment, then one heavy round
local function thinkSniper(sim: Sim, e: Enemy, target: Hero?, speed: number, canMove: boolean, dt: number)
	local cfg = e.cfg
	local now = sim.now
	local aim = cfg.aim
	if e.aimUntil > 0 then
		if not target or target.id ~= e.aimHero then
			e.aimUntil = 0 -- lost its hero
		else
			e.state = EnemySim.ATTACK
			if now < e.aimUntil - aim.lock then
				e.lockX, e.lockY, e.lockZ = target.x, target.y + 1.5, target.z -- still following
			end
			e.yaw = yawTo((e.lockX :: number) - e.x, (e.lockZ :: number) - e.z)
			if now >= e.aimUntil then
				shoot(
					sim,
					e,
					e.lockX :: number,
					e.lockY :: number,
					e.lockZ :: number,
					cfg.fire.shotSpeed,
					cfg.fire.shotRadius,
					cfg.attackRange,
					cfg.fire.coeff,
					nil,
					nil,
					{ style = cfg.shotStyle or 1 }
				)
				e.aimUntil = 0
				e.nextSpecial = now + aim.every
				-- (nate 2026-11-22: "Get a few hits in, teleports behind you, get a few hits in, teleports. It's not
				-- fun") a thrower sidesteps only every `every` throws, never while a story boss script holds it
				-- (noDash), and stands planted for `plant` s after a throw: the opening to hit it
				local D = cfg.dash
				if D then
					e.throws = (e.throws or 0) + 1
					if not e.noDash and e.throws % (D.every or 1) == 0 then
						dashAside(sim, e, target)
					end
					if D.plant and D.plant > 0 then
						e.plantUntil = now + D.plant
					end
				end
			end
			return
		end
	end
	if not target then
		e.state = EnemySim.PATROL
		if canMove then
			wander(sim, e, speed * 0.35, dt, 20)
		end
		return
	end
	if e.plantUntil and now < e.plantUntil then
		e.state = EnemySim.ATTACK -- planted after a throw: it turns to watch but does not back away
		turnToward(e, target.x, target.z, cfg.turnRate * 0.5, dt)
		return
	end
	local d, cornered = keepRange(sim, e, target, cfg.keep.min, cfg.keep.max, speed, canMove, dt)
	e.state = rangeState(d, cfg.keep.min, cfg.keep.max, cornered)
	if e.state ~= EnemySim.FLEE then
		turnToward(e, target.x, target.z, cfg.turnRate, dt)
	end
	local full = dist3(e.x, e.y, e.z, target.x, target.y, target.z)
	if
		e.state == EnemySim.ATTACK
		and full <= cfg.attackRange
		and now >= e.nextSpecial
		and e.dmgMult ~= 0
		and lineClear(sim, e.x, e.y + 1, e.z, target.x, target.y + 1.5, target.z)
	then
		e.aimUntil = now + aim.time
		e.aimHero = target.id
		e.lockX, e.lockY, e.lockZ = target.x, target.y + 1.5, target.z
		table.insert(sim.events, {
			k = "aim",
			e = e.id,
			hero = target.id,
			t = aim.time,
			lock = aim.lock,
			x = e.x,
			y = e.y,
			z = e.z,
		})
	end
end

-- Bomber: lobs a grenade at the hero's spot (a ring shows where it lands); the blast leaves a burning patch
local function thinkBomber(sim: Sim, e: Enemy, target: Hero?, speed: number, canMove: boolean, dt: number)
	local cfg = e.cfg
	local now = sim.now
	if not target then
		e.state = EnemySim.PATROL
		if canMove then
			wander(sim, e, speed * 0.4, dt, 20)
		end
		return
	end
	local d, cornered = keepRange(sim, e, target, cfg.keep.min, cfg.keep.max, speed, canMove, dt)
	e.state = rangeState(d, cfg.keep.min, cfg.keep.max, cornered)
	turnToward(e, target.x, target.z, cfg.turnRate, dt)
	local g = cfg.grenade
	local floor = sim.heightAt(target.x, target.z, target.y)
	-- grenades are for heroes on the ground or a roof: a flier is left to the others
	if d <= cfg.attackRange and now >= e.nextSpecial and target.y - floor < 8 and e.dmgMult ~= 0 then
		local tx = target.x + (sim.rngNext() - 0.5) * 2 * g.spread
		local tz = target.z + (sim.rngNext() - 0.5) * 2 * g.spread
		local ty = sim.heightAt(tx, tz, target.y)
		local base = shotDamage(sim, e) * (e.dmgMult or 1) * (rallied(sim, e))
		table.insert(sim.bombs, {
			x = tx,
			y = ty,
			z = tz,
			at = now + g.flight,
			r = g.radius,
			damage = base * g.coeff,
			enemyId = e.id,
			zone = cfg.zone,
			zoneDamage = if cfg.zone then base * cfg.zone.coeff else 0,
			solo = e.solo,
		})
		table.insert(
			sim.events,
			{ k = "lob", e = e.id, x = e.x, y = e.y + 1, z = e.z, tx = tx, ty = ty, tz = tz, t = g.flight }
		)
		table.insert(sim.events, { k = "swing", e = e.id })
		e.nextSpecial = now + g.every
	end
end

-- The robot a Medic Unit should repair: the most damaged one in reach (never another Medic, a disguised
-- Mimic or a story robot that takes a set number of hits)
local function patientFor(sim: Sim, e: Enemy): Enemy?
	local m = e.cfg.mend
	local best, bestF = nil, m.below
	for _, o in sim.enemies do
		if
			o ~= e
			and o.alive
			and o.solo == e.solo
			and o.ai ~= "medic"
			and not o.disguised
			and not o.hitLife
		then
			local f = o.health / o.maxHealth
			if f < bestF and dist3(e.x, e.y, e.z, o.x, o.y, o.z) <= m.range * 1.5 then
				best, bestF = o, f
			end
		end
	end
	return best
end

-- Medic Unit: stands behind its patient (away from the hero) and repairs it with a beam; with nobody to
-- repair it keeps its distance and plinks with a sidearm
local function thinkMedic(sim: Sim, e: Enemy, target: Hero?, speed: number, canMove: boolean, dt: number)
	local cfg = e.cfg
	local now = sim.now
	local m = cfg.mend
	local p = patientFor(sim, e)
	if p then
		local gx, gz = p.x, p.z
		if target then
			local dx, dz = p.x - target.x, p.z - target.z
			local l = math.max(1, math.sqrt(dx * dx + dz * dz))
			gx, gz = p.x + dx / l * cfg.keep.behind, p.z + dz / l * cfg.keep.behind
		end
		if canMove and dist2(e.x, e.z, gx, gz) > 3 then
			walk(sim, e, gx, gz, speed, dt)
		end
		if dist3(e.x, e.y, e.z, p.x, p.y, p.z) <= m.range then
			e.state = EnemySim.ATTACK
			e.yaw = yawTo(p.x - e.x, p.z - e.z)
			p.health = math.min(p.maxHealth, p.health + p.maxHealth * m.perSecond * dt)
			if e.patient ~= p.id or now >= e.nextMendEvent then
				e.patient = p.id
				e.nextMendEvent = now + m.every
				table.insert(
					sim.events,
					{ k = "mend", e = e.id, x = e.x, y = e.y, z = e.z, patient = p.id, t = m.every + 0.15 }
				)
			end
			e.mendUntil = now + 0.3
		else
			e.state = EnemySim.CHASE
			e.mendUntil = 0
		end
		return
	end
	e.mendUntil = 0
	e.patient = nil
	if not target then
		e.state = EnemySim.PATROL
		if canMove then
			wander(sim, e, speed * 0.4, dt, 20)
		end
		return
	end
	local d, cornered = keepRange(sim, e, target, cfg.keep.min, cfg.attackRange, speed, canMove, dt)
	e.state = rangeState(d, cfg.keep.min, cfg.attackRange, cornered)
	e.yaw = yawTo(target.x - e.x, target.z - e.z)
	if d <= cfg.attackRange and now >= e.nextShot then
		shoot(
			sim,
			e,
			target.x,
			target.y + 1.5,
			target.z,
			cfg.fire.shotSpeed,
			cfg.fire.shotRadius,
			cfg.attackRange
		)
		e.nextShot = now + cfg.fire.every
	end
end

-- Swarmer: each one runs for its own spot around the hero (so a pack surrounds it), lunges in, and nips
-- How close a small biter stands to a hero's centre (polish pass 2026-11-23): its body's edge on the hero's
-- (HERO_RADIUS), inside its bite reach
function EnemySim.standOff(e: any): number
	local M = e.cfg and e.cfg.attackRange or 3
	return math.min(M - 0.5, (e.cfg.radius or 1.3) + HERO_RADIUS)
end

local function thinkSwarm(sim: Sim, e: Enemy, target: Hero?, speed: number, canMove: boolean, dt: number)
	local cfg = e.cfg
	local now = sim.now
	local lunging = e.lungeUntil > now
	if lunging and canMove then
		walk(sim, e, e.lungeX, e.lungeZ, cfg.lunge.speed, dt)
	end
	if not target then
		e.state = EnemySim.PATROL
		if canMove and not lunging then
			wander(sim, e, speed * 0.4, dt, 20)
		end
		return
	end
	local d = dist2(e.x, e.z, target.x, target.z)
	local dy = math.abs(target.y - e.y)
	local a = e.id * 2.39996 -- the golden angle: a pack spreads round the hero
	if not lunging then
		if dy > 10 then
			-- a flier or a roof: mill around underneath
			e.state = EnemySim.CHASE
			if canMove then
				walk(sim, e, target.x + math.cos(a) * 6, target.z + math.sin(a) * 6, speed * 0.6, dt)
			end
			return
		end
		if d > cfg.attackRange then
			e.state = EnemySim.CHASE
			-- (polish pass 2026-11-23) up close it closes to its bite ring round the hero's body, never inside it
			local ring = if d > 10 then 3 else EnemySim.standOff(e)
			if canMove then
				walk(sim, e, target.x + math.cos(a) * ring, target.z + math.sin(a) * ring, speed, dt)
			end
			if d <= cfg.lunge.range and d > cfg.attackRange + 2 and now >= e.nextSpecial then
				e.lungeUntil = now + cfg.lunge.time
				-- the hop lands at the hero's edge, on its own side (was the hero's centre: it stood in the hero)
				local k = math.max(0, d - EnemySim.standOff(e)) / math.max(d, 1e-3)
				e.lungeX, e.lungeZ = e.x + (target.x - e.x) * k, e.z + (target.z - e.z) * k
				e.nextSpecial = now + cfg.lunge.every
			end
		else
			e.state = EnemySim.ATTACK
			-- (polish pass) a hero walking into it: it steps back out to its ring instead of standing inside them
			local ring = EnemySim.standOff(e)
			if canMove and d < ring * 0.7 then
				local ux, uz = e.x - target.x, e.z - target.z
				local l = math.sqrt(ux * ux + uz * uz)
				if l < 1e-3 then
					ux, uz, l = math.cos(a), math.sin(a), 1
				end
				walk(sim, e, target.x + ux / l * ring, target.z + uz / l * ring, speed, dt)
			end
		end
	else
		e.state = EnemySim.ATTACK
	end
	if d <= cfg.attackRange + 1 and dy < 6 and now >= e.nextMelee then
		e.yaw = yawTo(target.x - e.x, target.z - e.z)
		tellMelee(sim, e, target, cfg.coeff, cfg.attackRange + 1)
		e.nextMelee = now + cfg.bite.every
	end
end

-- Mimic: dressed as a citizen it strolls (no hit target); near a fight a while, it walks up to a hero at a
-- citizen's pace; a hero this close (or a hit) and it shows itself, then strikes hard once and fights on
-- A site's robot (tagged) with another robot of its fight still standing near it (a disguised Mimic does not
-- count: it hides among them)
local function squadNear(sim: Sim, e: Enemy, radius: number): boolean
	local r2 = radius * radius
	for _, o in sim.enemies do
		if o ~= e and o.alive and o.tag == e.tag and not o.disguised then
			local dx, dy, dz = o.x - e.x, o.y - e.y, o.z - e.z
			if dx * dx + dy * dy + dz * dz <= r2 then
				return true
			end
		end
	end
	return false
end

local function thinkMimic(sim: Sim, e: Enemy, target: Hero?, speed: number, canMove: boolean, dt: number)
	local cfg = e.cfg
	local now = sim.now
	local dg = cfg.disguise
	if e.disguised and e.tag ~= nil then
		if squadNear(sim, e, dg.alone) then
			e.mates = true
		elseif e.mates or not dg.lone or (target ~= nil and (e.loneT or 0) >= dg.lone) then
			-- the last of its site's squad shows itself, so the site can always be finished (a hero hanging back
			-- or hovering over it would never give it away, and it is no hit target while disguised)
			reveal(sim, e)
		elseif target ~= nil then
			-- (polish pass 34) a site Mimic alone from the start (the Mimic in the crowd, the Copycat, an event's Mimic
			-- wave) hides until a hero walks up to it or has been near it `lone` s: it showed itself on its first tick,
			-- so "find it" had nothing to find
			e.loneT = (e.loneT or 0) + dt
		end
	end
	if e.disguised then
		e.state = EnemySim.PATROL
		if not target then
			e.stalkSince = 0
			if canMove then
				wander(sim, e, dg.walk * 0.6, dt, 20)
			end
			return
		end
		if dist3(e.x, e.y, e.z, target.x, target.y, target.z) <= dg.reveal then
			reveal(sim, e)
		else
			if e.stalkSince == 0 then
				e.stalkSince = now
			end
			if canMove then
				if now - e.stalkSince >= dg.stalk then
					walk(sim, e, target.x, target.z, dg.walk, dt)
				else
					wander(sim, e, dg.walk * 0.6, dt, 12)
				end
			end
			return
		end
	end
	if not target then
		e.state = EnemySim.PATROL
		if canMove then
			wander(sim, e, speed * 0.4, dt, 25)
		end
		return
	end
	local d = dist2(e.x, e.z, target.x, target.z)
	if d > cfg.attackRange then
		e.state = EnemySim.CHASE
		if canMove then
			walk(sim, e, target.x, target.z, speed, dt)
		end
		return
	end
	e.state = EnemySim.ATTACK
	e.yaw = yawTo(target.x - e.x, target.z - e.z)
	if now >= e.nextMelee and math.abs(target.y - e.y) < 8 then
		local coeff = if e.ambush then cfg.ambush.coeff else cfg.coeff
		e.ambush = false
		tellMelee(sim, e, target, coeff, cfg.attackRange)
		e.nextMelee = now + cfg.stab.cooldown
	end
end

-- Grappler: fires its hook at a hero 10 to 50 studs away (a flier too); a hooked hero is pulled down to it
-- and held a moment; up close it punches
local function thinkGrappler(sim: Sim, e: Enemy, target: Hero?, speed: number, canMove: boolean, dt: number)
	local cfg = e.cfg
	local now = sim.now
	local hk = cfg.hook
	if not target then
		if e.move == "hook" then
			e.move, e.windupUntil = nil, 0 -- (polish pass 27) its hero is gone: the hook's wind-up drops
		end
		e.state = EnemySim.PATROL
		if canMove then
			wander(sim, e, speed * 0.4, dt, 20)
		end
		return
	end
	e.yaw = yawTo(target.x - e.x, target.z - e.z)
	if e.hookUntil > now then
		e.state = EnemySim.ATTACK -- stands still while the hook is out
		return
	end
	local d = dist3(e.x, e.y, e.z, target.x, target.y, target.z)
	-- (polish pass 27) the hook's tell (hook.windup): the arm comes back for the wind-up, then it fires at where its hero
	-- is then; a stun, a throw or a real hit in the wind-up cuts it (windupUntil cleared)
	local fire = false
	if e.move == "hook" then
		if e.windupUntil == 0 then
			e.move = nil -- cut off
		elseif now < e.windupUntil then
			e.state = EnemySim.ATTACK
			return
		else
			local late = now - e.windupUntil
			e.windupUntil = 0
			e.move = nil
			fire = late <= 0.3 and d >= hk.min * 0.5 and d <= hk.range * 1.1
		end
	elseif d >= hk.min and d <= hk.range and now >= e.nextSpecial and e.dmgMult ~= 0 then
		e.nextSpecial = now + hk.every
		if (hk.windup or 0) > 0 then
			e.move = "hook"
			e.windupUntil = now + hk.windup
			e.state = EnemySim.ATTACK
			table.insert(sim.events, { k = "tell", e = e.id, t = hk.windup, hero = target.id })
			return
		end
		fire = true
	end
	if fire then
		local shot = shoot(
			sim,
			e,
			target.x,
			target.y + 1.5,
			target.z,
			hk.shotSpeed,
			hk.shotRadius,
			hk.range / 1.6, -- the cable is `range` long
			hk.coeff,
			nil,
			nil,
			{
				style = 3,
				cc = "root",
				ccTime = hk.hold,
				pull = { x = e.x, y = e.y, z = e.z, reel = hk.reel, time = hk.time },
			}
		)
		if shot then
			e.hookUntil = now + shot.life
		end
		e.state = EnemySim.ATTACK
		return
	end
	local flat = dist2(e.x, e.z, target.x, target.z)
	if flat > cfg.attackRange or math.abs(target.y - e.y) > 8 then
		e.state = EnemySim.CHASE
		if canMove then
			walk(sim, e, target.x, target.z, speed, dt)
		end
		return
	end
	e.state = EnemySim.ATTACK
	if now >= e.nextMelee then
		tellMelee(sim, e, target, cfg.coeff, cfg.attackRange)
		e.nextMelee = now + cfg.punch.every
	end
end

local function updateFlags(sim: Sim, e: Enemy)
	local now = sim.now
	local f = Status.flags(e.status, now)
	local B = Status.BITS
	if e.cloakUntil > now then
		f += B.cloak
	end
	if e.windupUntil > now then
		f += B.windup
	end
	if shieldUp(sim, e) or guardUp(sim, e) then
		f += B.shield
	end
	if e.cfg.guard and not guardUp(sim, e) then
		f += B.guardBroken
	end
	if
		((e.launch and not e.launch.rise) or e.held)
		and not (e :: any).posed -- (a finisher or a clash holds it on its feet: FinisherService, ClashService)
		and bit32.band(f, B.lifted) == 0
	then
		f += B.lifted -- launched or swung: the drawn robot tumbles (EnemyRenderer)
	end
	e.flags = f
	local X = EnemySim.EXTRA
	local x = 0
	if e.aimUntil > now then
		x += X.aim
	end
	if e.rallyUntil > now then
		x += X.rally
	end
	if e.disguised then
		x += X.disguise
	end
	if e.mendUntil > now then
		x += X.mend
	end
	if e.lungeUntil > now then
		x += X.lunge
	end
	if e.hookUntil > now then
		x += X.hooked
	end
	if e.unmasked then
		x += X.unmasked
	end
	if e.aware == EnemySim.SUSPICIOUS and not e.target then
		x += X.sus
	end
	e.extra = x
end

-- Sea robots stay in the water (a Diver keeps under the surface); land robots that walk never step into it.
-- A sea robot moved out of the water from outside its own think (Lift and Throw's landing, a push, a pull)
-- goes back to the last spot it was wet at, so it never walks the streets under the ground (travel audit).
local function keepMedium(sim: Sim, e: Enemy, px: number, py: number, pz: number, wasWet: boolean?)
	if e.cfg.sea then
		if e.ai == "flyer" then
			e.y = math.min(e.y, sim.waterTop)
		end
		local any = e :: any
		if sim.water(e.x, e.y, e.z) then
			any.wetX, any.wetY, any.wetZ = e.x, e.y, e.z
		elseif wasWet then
			e.x, e.y, e.z = px, py, pz
		elseif any.wetX then
			e.x, e.y, e.z = any.wetX, any.wetY, any.wetZ
			e.vx, e.vy, e.vz = 0, 0, 0
		end
	elseif e.ai == "flyer" then
		if sim.water(e.x, e.y, e.z) then
			e.y = sim.waterTop + 8 -- a land flyer skims the surface over a swimming hero
		end
	elseif
		not (e.tv and e.tv.phase == "air") -- a twin's leap over the water lands past it (its spot is dry)
		and not (e.duel and e.duel.hop) -- (gaps129) an enemy hero's move over the water (it lands dry)
		and sim.water(e.x, sim.waterTop + 1, e.z)
		and not sim.water(px, sim.waterTop + 1, pz)
	then
		e.x, e.y, e.z = px, py, pz
	end
end

---------------------------------------------------------------------------
-- Stealth awareness (2026-11-21, Config.Stealth)
---------------------------------------------------------------------------

local function awareEvent(sim: Sim, e: Enemy, lvl: number, hero: number?)
	table.insert(sim.events, { k = "aware", e = e.id, x = e.x, y = e.y, z = e.z, lvl = lvl, hero = hero })
end

-- This robot is alerted to a hero ("!"); call: it calls the robots near it (same solo key, not fighting) too
local function alertTo(sim: Sim, e: Enemy, heroId: number, call: boolean)
	local S = sim.config.Stealth
	local was = e.aware
	e.aware, e.sus, e.susHero = EnemySim.ALERTED, 1, heroId
	e.alertAt = sim.now
	if was < EnemySim.ALERTED then
		awareEvent(sim, e, 2, heroId)
	end
	if not call or not S then
		return
	end
	local r = S.awareness.call
	for _, o in sim.enemies do
		if
			o ~= e
			and o.alive
			and o.solo == e.solo
			and not o.target
			and not o.disguised
			and o.aware < EnemySim.ALERTED
			and dist3(o.x, o.y, o.z, e.x, e.y, e.z) <= r
		then
			o.aware, o.sus, o.susHero = EnemySim.ALERTED, 1, heroId
			o.alertAt = sim.now
			o.lookX, o.lookZ, o.lookUntil = e.lookX, e.lookZ, sim.now + S.awareness.hold
			awareEvent(sim, o, 2, heroId)
		end
	end
end

-- Sight: a robot with no target looks for quiet heroes in its cone; suspicion rises while it sees one, drains
-- while it sees none, and crosses into suspicious and alerted
local function sense(sim: Sim, e: Enemy, heroes: { Hero }, dt: number)
	local S = sim.config.Stealth
	if not S or e.disguised then
		return
	end
	local A = S.awareness
	local now = sim.now
	if e.aware >= EnemySim.ALERTED and now - e.alertAt > 1 then
		-- it lost its fight (the hero hid, cloaked or got away), or was called and found nobody: it searches
		e.aware, e.sus = EnemySim.SUSPICIOUS, math.min(e.sus, A.search)
		e.lookUntil = now + A.hold
	end
	local best, bh = 0, nil
	if not Status.has(e.status, "blind", now) then
		for _, h in heroes do
			if h.alive and h.quiet then
				local r = StealthRules.sightRate(S, e, h :: any, sim.dark, sim.heightAt)
				if r > best then
					best, bh = r, h
				end
			end
		end
	end
	if bh then
		e.sus = math.min(1, e.sus + best * dt)
		e.susHero = bh.id
		e.lookX, e.lookZ, e.lookUntil = bh.x, bh.z, now + A.hold
	else
		e.sus = math.max(0, e.sus - A.decay * dt)
	end
	if e.aware >= EnemySim.ALERTED then
		return -- called a moment ago: upkeepTarget picks its hero
	elseif e.aware == EnemySim.UNAWARE and e.sus >= A.suspicious then
		e.aware = EnemySim.SUSPICIOUS
		e.susAt = now
		awareEvent(sim, e, 1, e.susHero)
	elseif
		e.sus >= A.alerted
		and e.susHero
		-- (polish pass 35) a "?" from unaware shows at least awareness.grace s before sight alerts it (a phone
		-- player's 0.45 s to see it and the meter's 0.2 s; it went "!" 0.2-0.3 s after the "?" within 20 studs). A
		-- robot already searching (it was alerted, or lost a cloaked hero) has no grace
		and now - (e.susAt or -math.huge) >= (A.grace or 0)
	then
		alertTo(sim, e, e.susHero :: number, true)
	elseif e.aware == EnemySim.SUSPICIOUS and e.sus < A.suspicious * 0.5 and now >= e.lookUntil then
		e.aware = EnemySim.UNAWARE
		e.lookX, e.lookZ = nil, nil
	end
end

-- A suspicious robot with no target turns and walks to the spot it saw or heard something (sentries only turn;
-- a thief and a disguised Mimic keep their own brains). True when it did (its brain rests this tick).
local function investigate(sim: Sim, e: Enemy, speed: number, canMove: boolean, dt: number): boolean
	local S = sim.config.Stealth
	if not S or e.aware ~= EnemySim.SUSPICIOUS or not e.lookX or e.disguised then
		return false
	end
	local ai = e.ai
	if ai == "thief" or ai == "mimic" then
		return false
	end
	local A = S.awareness
	local lx, lz = e.lookX :: number, e.lookZ :: number
	e.state = EnemySim.PATROL
	turnToward(e, lx, lz, A.turn, dt)
	if ai == "sentry" or not canMove then
		e.vx, e.vz = 0, 0
		return true
	end
	if dist2(e.x, e.z, lx, lz) > A.reach then
		if ai == "flyer" then
			moveToward(sim, e, lx, e.y, lz, speed * A.investigate, dt)
		else
			walk(sim, e, lx, lz, speed * A.investigate, dt)
		end
	else
		e.vx, e.vz = 0, 0
		e.yaw = wrapAngle(e.yaw + math.rad(70) * dt) -- looks round
	end
	return true
end

---------------------------------------------------------------------------
-- An evil twin moves like its hero (Everything Left 695, Config.Enemies.EvilTwin.twin.mobility): a ground twin's
-- gap closer in its hero's mobility (a swoop, a rush, a leap, a flip or a swing) and a sidestep after a hit.
-- Every closer is telegraphed (a ring where it lands, or a lane for the rush) for its wind-up and flight, lands a
-- hit only on a grounded hero in that ring, and leaves the twin open (stunned) for a moment after. No teleports:
-- it travels the whole way along the arc every device draws from Enemy.Delta.
---------------------------------------------------------------------------

EnemySim.TRAVEL_KINDS = { swoop = 1, rush = 2, leap = 3, flip = 4, swing = 5, wallrun = 6, zip = 7 } -- (6, 7: gaps129, DuelSim.KINDS)

local function travelEvent(sim: Sim, e: Enemy, tv: { [string]: any }, stage: number)
	table.insert(sim.events, {
		k = "travel",
		e = e.id,
		x = tv.fx,
		y = tv.fy,
		z = tv.fz,
		tx = tv.tx,
		ty = tv.ty,
		tz = tv.tz,
		stage = stage, -- 1 the wind-up, 2 the launch, 3 the landing
		kind = EnemySim.TRAVEL_KINDS[tv.row.kind] or 1,
		t = if stage == 1 then tv.row.wind else tv.row.air,
	})
end

-- The flight along the arc (or the ground, rush) while "air"; lands and hits at its end. True while it travels.
local function stepTravelAir(sim: Sim, e: Enemy, heroes: { Hero }): boolean
	local tv = e.tv
	if not tv or tv.phase ~= "air" then
		return false
	end
	local row = tv.row
	local u = math.clamp((sim.now - tv.t0) / math.max(row.air, 0.05), 0, 1)
	local hh = halfHeight(e.cfg)
	e.x = tv.fx + (tv.tx - tv.fx) * u
	e.z = tv.fz + (tv.tz - tv.fz) * u
	e.y = tv.fy + (tv.ty - tv.fy) * u + row.arc * 4 * u * (1 - u)
	e.vx, e.vy, e.vz = 0, 0, 0
	e.state = EnemySim.ATTACK
	if u < 1 then
		return true
	end
	e.tv = nil
	e.y = sim.heightAt(e.x, e.z, tv.ty) + hh
	local floor = e.y - hh
	local reach = row.radius + sim.config.Enemies.melee.reach
	for _, h in heroes do
		if h.alive and not airborne(sim, h, 4) and math.abs(h.y - e.y) <= 8 then
			local inside = if row.kind == "rush"
				then segDist2(h.x, h.z, tv.fx, tv.fz, tv.tx, tv.tz) <= reach
				else dist2(e.x, e.z, h.x, h.z) <= reach
			if inside then
				melee(sim, e, h, row.coeff, if row.stun then { cc = "stun", time = row.stun } else nil)
			end
		end
	end
	if row.kind ~= "rush" then
		table.insert(sim.events, { k = "slam", e = e.id, x = e.x, y = floor, z = e.z, r = row.radius })
	end
	travelEvent(sim, e, tv, 3)
	e.nextTravel = sim.now + row.every
	e.nextMelee = math.max(e.nextMelee, sim.now + row.recover + 0.3)
	if row.recover > 0 then
		Status.apply(e.status, "stun", row.recover, sim.now) -- the opening: it lands and stands there, dazed
	end
	return true
end

-- The wind-up and the choice to travel (before the brain thinks). True while the twin is busy with it.
local function twinTravel(sim: Sim, e: Enemy, target: Hero?, canMove: boolean): boolean
	local row = e.cfg.travel
	local now = sim.now
	local tv = e.tv
	if tv and tv.phase == "wind" then
		if now > tv.t0 + 0.25 or not canMove then
			e.tv = nil -- stunned or rooted past its launch: the ring has gone, so no landing without a warning
			e.windupUntil = 0
			e.nextTravel = now + row.every * 0.5
			return false
		end
		e.state = EnemySim.ATTACK
		if now >= tv.t0 then
			tv.phase = "air"
			tv.t0 = now
			e.windupUntil = 0
			travelEvent(sim, e, tv, 2)
		end
		return true
	end
	-- a sidestep after a hit (a flip or a blur), never into a wall
	local dodge = e.cfg.dodge
	if
		dodge
		and target
		and canMove
		and e.hurtAt
		and now - e.hurtAt < 0.35
		and now >= (e.nextDodge or 0)
		and e.windupUntil == 0
	then
		e.nextDodge = now + dodge.every
		local dx, dz = target.x - e.x, target.z - e.z
		local l = math.max(1e-3, math.sqrt(dx * dx + dz * dz))
		local sx, sz = -dz / l, dx / l
		e.orbitDir = -e.orbitDir
		for k = 1, 2 do
			local sign = if k == 1 then e.orbitDir else -e.orbitDir -- (polish pass 27, perf) no table a dodge
			local nx, nz = e.x + sx * sign * dodge.dist, e.z + sz * sign * dodge.dist
			if groundClear(sim, e, sx * sign, sz * sign, dodge.dist) and clearStep(sim, e, nx, nz) then
				local fx, fy, fz = e.x, e.y, e.z
				e.x, e.z = nx, nz
				e.y = sim.heightAt(nx, nz, fy) + halfHeight(e.cfg)
				table.insert(
					sim.events,
					{ k = "dash", e = e.id, x = fx, y = fy, z = fz, tx = nx, ty = e.y, tz = nz }
				)
				break
			end
		end
	end
	if e.nextTravel == nil then
		e.nextTravel = now + 1.5 -- a moment to read it first
	end
	if not target or not canMove or e.windupUntil > 0 or e.dmgMult == 0 or e.noDash or now < e.nextTravel then
		return false
	end
	local d = dist2(e.x, e.z, target.x, target.z)
	if d < row.min or d > row.max then
		return false
	end
	local hh = halfHeight(e.cfg)
	local fx, fy, fz = e.x, e.y, e.z
	local ux, uz = (target.x - fx) / d, (target.z - fz) / d
	local tx, tz = target.x - ux * row.short, target.z - uz * row.short
	if row.kind == "rush" then
		-- along the ground to its hero (and a little past), stopping at the first wall or the water
		local r = bodyRadius(e)
		local go = 0
		local want = d + 4
		while go + 1 <= want and clearStep(sim, e, fx + ux * (go + 1 + r), fz + uz * (go + 1 + r)) do
			go += 1
		end
		if go < row.min * 0.5 then
			e.nextTravel = now + 1
			return false
		end
		tx, tz = fx + ux * go, fz + uz * go
	end
	local ty = sim.heightAt(tx, tz, target.y) + hh
	if ty - fy > row.climb or sim.water(tx, sim.waterTop + 1, tz) then
		e.nextTravel = now + 1.5 -- too high a roof or open water: it walks for now
		return false
	end
	e.yaw = yawTo(tx - fx, tz - fz)
	tv = {
		phase = "wind",
		row = row,
		t0 = now + row.wind,
		fx = fx,
		fy = fy,
		fz = fz,
		tx = tx,
		ty = ty,
		tz = tz,
	}
	e.tv = tv
	e.state = EnemySim.ATTACK
	e.windupUntil = now + row.wind -- the device holds its wind-up pose
	if row.kind == "rush" then
		table.insert(sim.events, {
			k = "warn",
			e = e.id,
			x = fx,
			y = fy - hh,
			z = fz,
			r = dist2(fx, fz, tx, tz),
			t = row.wind + row.air,
			arc = math.deg(2 * math.atan(row.radius / math.max(1, dist2(fx, fz, tx, tz)))) * 2,
			yaw = e.yaw,
		})
	else
		table.insert(
			sim.events,
			{ k = "warn", e = e.id, x = tx, y = ty - hh, z = tz, r = row.radius, t = row.wind + row.air }
		)
	end
	travelEvent(sim, e, tv, 1)
	return true
end

-- Waiting its turn (polish pass 2026-11-23; nate: robots "stand idle in a fight"): a robot that sees a hero who already
-- has caps.attackingOneHero robots on them no longer wanders off round its home; it circles at caps.waitRing studs,
-- facing the fight, and steps in as soon as a place frees up (upkeepTarget picks it up next tick)
local function waitTurn(sim: Sim, e: Enemy, h: Hero, speed: number, canMove: boolean, dt: number): boolean
	local ring = sim.config.Enemies.caps.waitRing
	if not ring or e.ai == "sentry" or e.disguised then
		return false
	end
	e.state = EnemySim.CHASE
	local a = e.id * 2.39996 + sim.now * 0.15 -- spread round the hero, drifting slowly
	local tx, tz = h.x + math.cos(a) * ring, h.z + math.sin(a) * ring
	if canMove then
		if e.ai == "flyer" then
			moveToward(
				sim,
				e,
				tx,
				sim.heightAt(tx, tz, e.y) + (e.cfg.hover and e.cfg.hover.min or 6),
				tz,
				speed * 0.6,
				dt
			)
		else
			walk(sim, e, tx, tz, speed * 0.6, dt)
		end
	end
	e.yaw = yawTo(h.x - e.x, h.z - e.z)
	return true
end

-- Does this robot leash (Config.Enemies.caps.leash)? Not a twin (it hunts its own hero), a boss, a mini boss's script
-- (e.boss) or a robot planted in a room
function EnemySim.leashes(e: any): boolean
	local cfg = e.cfg
	return not (
		cfg.travel
		or cfg.twin
		or e.kind == "EvilTwin"
		or cfg.boss
		or e.boss
		or e.bounds
		or (e.duel and e.duel.areaR) -- (gaps129) a rival keeps to its own duel's area instead
		or e.scripted
		or (cfg.speed or 0) <= 0
	)
end

-- (polish pass 27) The leash: a robot chasing a hero more than leash.range studs from home and not hurt for leash.hurt
-- s lets its hero go and walks home (nothing refills: a hurt robot comes back hurt); a hit on the way back turns it
-- round to fight. True while it is walking home (its brain rests). Robots chased a hero who walked away across the
-- whole city, and any hero could pull an incident's squad off its site.
local function leash(sim: Sim, e: Enemy, speed: number, canMove: boolean, dt: number): boolean
	local LS = sim.config.Enemies.caps.leash
	if not LS or not EnemySim.leashes(e) then
		return false
	end
	local now = sim.now
	local x = e :: any
	local since = x.homing
	if since then
		if
			(e.hurtAt or -math.huge) > since
			or now - since > LS.give
			or Status.get(e.status, "taunt", now) ~= nil
		then
			x.homing = nil
			if now - since > LS.give then
				e.homeX, e.homeY, e.homeZ = e.x, e.y, e.z -- it could not get back: it lives here now
			end
			return false
		end
		if dist2(e.x, e.z, e.homeX, e.homeZ) <= LS.back then
			x.homing = nil
			return false
		end
		e.state = EnemySim.PATROL
		if canMove then
			if e.ai == "flyer" then
				moveToward(sim, e, e.homeX, e.homeY, e.homeZ, speed, dt)
			else
				walk(sim, e, e.homeX, e.homeZ, speed, dt)
			end
		else
			e.vx, e.vz = 0, 0
		end
		return true
	end
	if
		e.target
		and now - (e.hurtAt or -math.huge) > LS.hurt
		and not EnemySim.striking(e, now)
		and Status.get(e.status, "taunt", now) == nil
		and dist2(e.x, e.z, e.homeX, e.homeZ) > LS.range
	then
		e.target = nil
		x.homing = now
		e.lookX, e.lookZ = nil, nil -- no searching back where it lost the hero
		e.aware, e.sus = EnemySim.UNAWARE, 0
		return true
	end
	return false
end

local function think(sim: Sim, e: Enemy, heroes: { Hero }, dt: number)
	local now = sim.now
	local st = e.status
	local kn = sim.config.Abilities.status
	Status.clean(st, now)

	if nearestHeroDist(e, heroes) < 500 then
		e.lastHeroNear = now
	end

	-- launched by a hit, or held by a hero: no thinking until it lands or is let go
	if e.launch or e.held then
		e.tv = nil -- a twin knocked out of its leap drops it
		if e.duel and e.launch and not e.held then
			-- (gaps129) an enemy hero counts the knockback, and a flyer, an acrobat or a swinger rights itself in the air
			DuelSim.launched(sim, e, heroes)
		end
		return
	end
	-- an evil twin in the air on its gap closer flies on to its spot (a stun waits for the landing)
	if e.tv and stepTravelAir(sim, e, heroes) then
		return
	end

	-- lifted: knockup arcs, float holds (no moving or acting)
	if Status.lifted(st, now) then
		e.y = (e.liftBase or e.y) + Status.liftHeight(st, now, kn.knockupHeight, kn.floatHeight)
		e.vx, e.vy, e.vz = 0, 0, 0
		return
	elseif e.liftBase then
		e.y = if e.ai == "flyer"
			then e.liftBase :: number
			else sim.heightAt(e.x, e.z, e.y) + halfHeight(e.cfg)
		e.liftBase = nil
	end

	-- pulled toward a point (Wormhole, Black Rift and the like)
	local pull = Status.get(st, "pull", now)
	if pull and pull.x then
		local px, py, pz = pull.x :: number, pull.y :: number, pull.z :: number
		local d = dist3(e.x, e.y, e.z, px, py, pz)
		if d > 4 then
			local s = math.min((pull.speed or kn.pullSpeed) * dt, d - 4)
			local nx, nz = e.x + (px - e.x) / d * s, e.z + (pz - e.z) / d * s
			local fx, fz = nx - e.x, nz - e.z
			local fl = math.sqrt(fx * fx + fz * fz)
			if e.ai == "flyer" then
				e.y += (py - e.y) / d * s
				flyShift(sim, e, fx, fz) -- pulled along a wall, never through it
				flyBounds(sim, e)
			elseif fl < 1e-4 or groundClear(sim, e, fx / fl, fz / fl, fl) then
				e.x, e.z = nx, nz
				e.y = sim.heightAt(nx, nz, e.y) + halfHeight(e.cfg)
			end
		end
		e.windupUntil = 0
		e.aimUntil = 0 -- a Sniper being dragged loses its aim (no round without a fresh laser)
		return
	end

	-- a dazed flyer falls to the ground under it (Config.Combat.flyerReach: never stranded out of reach)
	local FR = sim.config.Combat and sim.config.Combat.flyerReach
	if e.ai == "flyer" and FR and (Status.has(st, "stun", now) or Status.has(st, "toy", now)) then
		local floorY = sim.heightAt(e.x, e.z, e.y)
		e.y = math.max(floorY + FR.above, e.y - FR.fall * dt)
	end

	if Status.has(st, "stun", now) then
		e.vx, e.vy, e.vz = 0, 0, 0
		return
	end
	-- a flinch (polish pass): it reels from the hit, no step or new attack this beat
	if EnemySim.flinching(e, now) then
		e.vx, e.vz = 0, 0
		if e.ai ~= "flyer" then
			e.vy = 0
		end
		return
	end

	-- a toy (the Reality path's Rubber Reality and Page Tear, 2026-11-21): redrawn as a rubber duck or a doodle, it
	-- can only wobble where it stands; any wind-up, aim or burst it had is dropped (devices draw the toy)
	if Status.has(st, "toy", now) then
		e.vx, e.vy, e.vz = 0, 0, 0
		e.windupUntil = 0
		e.aimUntil = 0
		e.burstLeft = 0
		return
	end

	-- afraid (the Dark path's Dread Pulse, 2026-11-21): it runs from where the dread came from and holds its fire
	-- (a wind-up, aim or burst is dropped); a rooted or sentry robot only cowers where it is
	local fear = Status.get(st, "fear", now)
	if fear and fear.x then
		e.state = EnemySim.FLEE
		e.windupUntil = 0
		e.aimUntil = 0
		e.burstLeft = 0
		local speed = (e.cfg.speed or 0) * Status.speedMult(st, now) * 1.15
		if Status.canMove(st, now) and speed > 0 then
			if e.ai == "flyer" then
				local tx, tz = DarkRules.fleeTo(e.x, e.z, fear.x :: number, fear.z :: number, 30)
				moveToward(sim, e, tx, e.y + 4, tz, speed, dt)
			else
				local tx, tz = DarkRules.fleeTo(e.x, e.z, fear.x :: number, fear.z :: number, 20)
				walk(sim, e, tx, tz, speed, dt)
			end
		end
		return
	end

	if e.ai ~= "flyer" then
		e.okX, e.okY, e.okZ = e.x, e.y, e.z -- on its feet here: a thrown robot can always get back up at this spot
	end

	-- (2026-12-25) a robot that lost its legs or its head leaks out: it always goes down on its own
	if e.limbs and LimbSim.leak(sim, e) then
		return
	end

	local canMove = Status.canMove(st, now) and not (e.braceUntil ~= nil and now < e.braceUntil)
	local _, rallySpeed = rallied(sim, e)
	local speed = (e.cfg.speed or 0) * Status.speedMult(st, now) * rallySpeed
	if leash(sim, e, speed, canMove, dt) then
		return -- (polish pass 27) let go of a chase too far from home: walking back
	end
	if not e.target then
		sense(sim, e, heroes, dt)
	end
	local target = upkeepTarget(sim, e, heroes)
	if target then
		e.lookX, e.lookZ = target.x, target.z -- where it searches if it loses this hero
		e.lookUntil = sim.now + (if sim.config.Stealth then sim.config.Stealth.awareness.hold else 4)
		if e.aware < EnemySim.ALERTED then
			alertTo(sim, e, target.id, target.quiet == true) -- a quiet hero it found calls its friends
		end
	elseif investigate(sim, e, speed, canMove, dt) then
		return
	elseif e.waitHero and waitTurn(sim, e, e.waitHero, speed, canMove, dt) then
		return
	end
	-- (2026-12-25) short of legs, a head or both arms: it crawls, reels or kicks (Shared.LimbSim)
	if e.limbs and LimbSim.think(sim, e, target, heroes, speed, canMove, dt) then
		return
	end
	-- an enemy hero on the duel brain (Config.Duel): it fights like a player locked on with the duel camera
	if e.duel and DuelSim.think(sim, e, target, heroes, speed, canMove, dt) then
		return
	end
	if e.cfg.travel and twinTravel(sim, e, target, canMove) then
		return
	end
	-- (2026-12-18) the squad brain round its type's: a sidestep, cover, a reposition first (Shared.SquadSim)
	if SquadSim.pre(sim, e, target, speed, canMove, dt) then
		return
	end
	local ai = e.ai
	if ai == "flyer" then
		thinkFlyer(sim, e, target, speed, canMove, dt, heroes)
	elseif ai == "thief" then
		thinkThief(sim, e, target, speed, canMove, dt)
	elseif ai == "sneak" then
		thinkSneak(sim, e, target, speed, canMove, dt)
	elseif ai == "brute" then
		thinkBrute(sim, e, target, speed, canMove, dt, heroes)
	elseif ai == "sentry" then
		thinkSentry(sim, e, target, dt)
	elseif ai == "guard" then
		thinkGuard(sim, e, target, speed, canMove, dt, heroes)
	elseif ai == "captain" then
		thinkCaptain(sim, e, target, speed, canMove, dt)
	elseif ai == "sniper" then
		thinkSniper(sim, e, target, speed, canMove, dt)
	elseif ai == "bomber" then
		thinkBomber(sim, e, target, speed, canMove, dt)
	elseif ai == "medic" then
		thinkMedic(sim, e, target, speed, canMove, dt)
	elseif ai == "swarm" then
		thinkSwarm(sim, e, target, speed, canMove, dt)
	elseif ai == "mimic" then
		thinkMimic(sim, e, target, speed, canMove, dt)
	elseif ai == "grappler" then
		thinkGrappler(sim, e, target, speed, canMove, dt)
	end
	SquadSim.post(sim, e, target, speed, canMove, dt) -- the idle check and the flank spread
end

-- A sea robot's torpedo at height y has left the water: it pops at the surface (the server's shot and the
-- device's drawing end at the same place, so a hero who leaps out of the sea is safe)
function EnemySim.torpedoDone(config: any, y: number): boolean
	return y >= config.World.coast.waterY - 0.5
end

-- A torpedo turns its velocity toward its hero, at most `turn` radians a second (same speed). Shared with
-- the client's drawing so the two agree.
function EnemySim.steer(s: any, heroes: { any }, dt: number)
	local h: any = nil
	for _, x in heroes do
		if x.id == s.home then
			h = x
			break
		end
	end
	if not h or h.alive == false then
		return
	end
	local speed = math.sqrt(s.vx * s.vx + s.vy * s.vy + s.vz * s.vz)
	if speed < 1e-3 then
		return
	end
	local dx, dy, dz = h.x - s.x, h.y + 1.5 - s.y, h.z - s.z
	local d = math.sqrt(dx * dx + dy * dy + dz * dz)
	if d < 1e-3 then
		return
	end
	local ux, uy, uz = s.vx / speed, s.vy / speed, s.vz / speed
	local tx, ty, tz = dx / d, dy / d, dz / d
	local dot = math.clamp(ux * tx + uy * ty + uz * tz, -1, 1)
	local angle = math.acos(dot)
	local maxTurn = s.turn * dt
	if angle <= maxTurn then
		s.vx, s.vy, s.vz = tx * speed, ty * speed, tz * speed
		return
	end
	-- turn by maxTurn in the plane of (u, t): u cos a + w sin a, w the unit part of t across u
	local wx, wy, wz = tx - ux * dot, ty - uy * dot, tz - uz * dot
	local wl = math.sqrt(wx * wx + wy * wy + wz * wz)
	if wl < 1e-6 then
		return -- straight behind: no plane to turn in this step
	end
	local c, sn = math.cos(maxTurn), math.sin(maxTurn) / wl
	local nx, ny, nz = ux * c + wx * sn, uy * c + wy * sn, uz * c + wz * sn
	local nl = math.sqrt(nx * nx + ny * ny + nz * nz)
	s.vx, s.vy, s.vz = nx / nl * speed, ny / nl * speed, nz / nl * speed
end

-- The distance from a point to the segment a..b (a fast shot is tested along the whole step it moved)
local function segDist(
	px: number,
	py: number,
	pz: number,
	ax: number,
	ay: number,
	az: number,
	bx: number,
	by: number,
	bz: number
): number
	local vx, vy, vz = bx - ax, by - ay, bz - az
	local l2 = vx * vx + vy * vy + vz * vz
	local t = if l2 > 1e-9
		then math.clamp(((px - ax) * vx + (py - ay) * vy + (pz - az) * vz) / l2, 0, 1)
		else 0
	return dist3(px, py, pz, ax + vx * t, ay + vy * t, az + vz * t)
end

-- Grenades that land this step, then the burning patches they leave
local function stepBombs(sim: Sim, heroes: { Hero })
	local now = sim.now
	local i = 1
	while i <= #sim.bombs do
		local b = sim.bombs[i]
		if now >= b.at then
			for _, h in heroes do
				if
					h.alive
					and h.solo == b.solo
					and dist2(b.x, b.z, h.x, h.z) <= b.r
					and math.abs(h.y - b.y) <= b.r
				then
					table.insert(sim.events, { k = "hit", hero = h.id, damage = b.damage, e = b.enemyId })
				end
			end
			table.insert(sim.events, { k = "boom", e = b.enemyId, x = b.x, y = b.y, z = b.z, r = b.r })
			local zc = b.zone
			if zc then
				table.insert(sim.zones, {
					x = b.x,
					y = b.y,
					z = b.z,
					r = zc.radius,
					untilT = now + zc.time,
					nextTick = now + zc.tick,
					tick = zc.tick,
					damage = b.zoneDamage,
					enemyId = b.enemyId,
					solo = b.solo,
				})
				table.insert(
					sim.events,
					{ k = "zone", e = b.enemyId, x = b.x, y = b.y, z = b.z, r = zc.radius, t = zc.time }
				)
			end
			table.remove(sim.bombs, i)
		else
			i += 1
		end
	end
	for j = #sim.zones, 1, -1 do
		local z = sim.zones[j]
		if now >= z.untilT then
			table.remove(sim.zones, j)
		elseif now >= z.nextTick then
			z.nextTick += z.tick
			-- (polish pass 2026-11-23) overlapping patches never stack: a hero burns at most once a tick, whatever
			-- number of patches it stands in (two Bombers' patches ticked a hero up to four times as hard)
			local burned = (sim :: any).burnedAt
			if not burned then
				burned = {};
				(sim :: any).burnedAt = burned
			end
			for _, h in heroes do
				if
					h.alive
					and h.solo == z.solo
					and dist2(z.x, z.z, h.x, h.z) <= z.r
					and math.abs(h.y - z.y) <= 6
					and now - (burned[h.id] or -math.huge) >= z.tick * 0.9
				then
					burned[h.id] = now
					table.insert(sim.events, { k = "hit", hero = h.id, damage = z.damage, e = z.enemyId })
				end
			end
		end
	end
end

local function stepShots(sim: Sim, heroes: { Hero }, dt: number)
	local now = sim.now
	for i = #sim.blockers, 1, -1 do
		if sim.blockers[i].untilT <= now then
			table.remove(sim.blockers, i)
		end
	end
	TimeRules.sweep(sim.drags, now)
	local dragging = #sim.drags > 0
	local i = 1
	while i <= #sim.shots do
		local s = sim.shots[i]
		-- a Time zone slows (or stops) the shot and its flying time with it
		local sdt = if dragging then dt * TimeRules.dragAt(sim.drags, s.x, s.y, s.z, now, s.solo) else dt
		if s.home and s.turn and sdt > 0 then
			EnemySim.steer(s, heroes, sdt)
		end
		local ox, oy, oz = s.x, s.y, s.z
		s.x += s.vx * sdt
		s.y += s.vy * sdt
		s.z += s.vz * sdt
		s.life -= sdt
		local done = s.life <= 0
		-- a wall on the way stops it there, before any hero past the wall is checked (a thin tunnel wall
		-- too: the path is looked at every 1.5 studs, not only where the shot ends up)
		local wall = false
		do
			local mx, my, mz = s.x - ox, s.y - oy, s.z - oz
			local len = math.sqrt(mx * mx + my * my + mz * mz)
			local n = math.min(math.ceil(len / 1.5), 40)
			for k = 1, n do
				local t = k / n
				local qx, qy, qz = ox + mx * t, oy + my * t, oz + mz * t
				if qy < sim.heightAt(qx, qz, qy) then
					s.x, s.y, s.z = qx, qy, qz
					wall = true
					break
				end
			end
		end
		if not done then
			for _, b in sim.blockers do
				if b.solo == s.solo and dist3(s.x, s.y, s.z, b.x, b.y, b.z) <= b.r + s.radius * 0.5 then
					table.insert(
						sim.events,
						{ k = "blocked", x = s.x, y = s.y, z = s.z, solo = s.solo, warp = b.warp }
					)
					done = true
					break
				end
			end
		end
		if not done then
			-- (a shot passes through heroes its robot may not see: an outsider never soaks a private run's shots)
			for _, h in heroes do
				if
					h.alive
					and h.solo == s.solo
					and segDist(h.x, h.y + 1.5, h.z, ox, oy, oz, s.x, s.y, s.z) <= s.radius
				then
					table.insert(sim.events, {
						k = "hit",
						hero = h.id,
						damage = s.damage,
						e = s.enemyId,
						cc = s.cc,
						ccTime = s.ccTime,
						ccValue = s.ccValue,
						pull = s.pull,
					})
					if s.pull then
						local g = sim.byId[s.enemyId]
						if g then
							g.hookUntil = sim.now + s.pull.time -- reeling in
						end
					end
					done = true
					break
				end
			end
		end
		if not done and (wall or s.y < sim.heightAt(s.x, s.z, s.y)) then
			done = true -- hit a building, a wall or the street
		end
		if not done and s.sea and EnemySim.torpedoDone(sim.config, s.y) then
			done = true -- a torpedo pops at the surface (the device's drawing ends there too)
		end
		if done then
			table.remove(sim.shots, i)
		else
			i += 1
		end
	end
end

-- Advance to `now`. Shots move every call; at most `maxTicks` enemies think this call, each at 10 Hz.
local NOBODY: { Hero } = table.freeze({}) :: any

-- Keep a robot inside its room (Enemy.bounds), if it has one
function EnemySim.keepIn(e: Enemy)
	local b = e.bounds
	if b then
		e.x = math.clamp(e.x, b[1], b[2])
		e.z = math.clamp(e.z, b[3], b[4])
		if b[5] and e.y > b[5] then
			e.y = b[5]
			e.vy = math.min(e.vy, 0)
		end
	end
end

-- May this robot see (target, hit) this hero? (the prologue's solo rule; nil keys match nil keys. A private
-- mission run's phase rides on the same key, negative: Shared.PhaseRules)
function EnemySim.sees(e: { solo: number? }?, h: { solo: number? }): boolean
	return (if e then e.solo else nil) == h.solo
end

function EnemySim.step(sim: Sim, now: number, heroes: { Hero }, maxTicks: number?)
	local dt = math.clamp(now - sim.lastStep, 0, 0.25)
	sim.lastStep = now
	sim.now = now
	SquadSim.track(sim, heroes) -- the heroes' recent paths, for fair aim
	stepShots(sim, heroes, dt)
	stepBombs(sim, heroes)
	stepLaunches(sim, dt)
	stepTells(sim, heroes)
	-- who each robot may see: a solo hero (the prologue, a private mission run's party) only by its own story's
	-- robots, and those robots only by it. The lists are the sim's own, kept from step to step and cleared in place
	-- (a run is on most of the time now: no new tables a frame; a key's list goes once nobody has that key)
	local open = heroes
	local soloOf: { [number]: { Hero } }? = nil
	for _, h in heroes do
		if h.solo then
			local o = sim :: any
			o.openList = o.openList or {}
			o.soloLists = o.soloLists or {}
			open, soloOf = o.openList, o.soloLists
			break
		end
	end
	if soloOf then
		table.clear(open)
		for _, list in soloOf do
			table.clear(list)
		end
		for _, h in heroes do
			local key = h.solo
			if key then
				local list = soloOf[key]
				if not list then
					list = {}
					soloOf[key] = list
				end
				table.insert(list, h)
			else
				table.insert(open, h)
			end
		end
		for key, list in soloOf do
			if #list == 0 then
				soloOf[key] = nil
			end
		end
	end
	local budget = maxTicks or sim.config.Enemies.caps.aiTicksPerFrame
	local interval = 1 / sim.config.Enemies.tickRate
	local n = #sim.enemies
	local ticks = 0
	local visited = 0
	while ticks < budget and visited < n do
		if sim.cursor > #sim.enemies then
			sim.cursor = 1
		end
		local e = sim.enemies[sim.cursor]
		sim.cursor += 1
		visited += 1
		if e and e.alive and now >= e.nextTick then
			local edt = math.clamp(now - e.lastTick, 0, 0.3)
			e.lastTick = now
			e.nextTick = now + interval
			if not e.scripted then -- a scripted robot (an incident runner) is moved by its incident
				local px, py, pz = e.x, e.y, e.z
				local wasWet = e.cfg.sea and sim.water(px, py, pz)
				local seen = open
				if e.solo then
					seen = if soloOf then soloOf[e.solo] or NOBODY else NOBODY
				end
				-- (2026-12-25) a harder robot's next attack comes sooner (Config.Difficulty pace): whatever wait its brain
				-- set this tick, shortened
				local hard = e.hard
				local b0, s0, m0 = e.nextBurst, e.nextSpecial, e.nextMelee
				think(sim, e, seen, edt)
				if hard and hard.pace ~= 1 then
					e.nextBurst = DifficultyRules.sooner(hard.pace, now, b0, e.nextBurst)
					e.nextSpecial = DifficultyRules.sooner(hard.pace, now, s0, e.nextSpecial)
					e.nextMelee = DifficultyRules.sooner(hard.pace, now, m0, e.nextMelee)
				end
				separate(sim, e)
				keepMedium(sim, e, px, py, pz, wasWet)
				if e.duel then
					DuelSim.safe(sim, e, edt) -- never inside the wreckage, never standing on air (Config.Duel.safe)
				end
				EnemySim.keepIn(e)
			end
			updateFlags(sim, e)
			ticks += 1
		end
	end
	sim.ticksLastStep = ticks
end

-- Alive enemies as hit-query candidates (flags let Shatter see a slowed target)
function EnemySim.candidates(sim: Sim): { any }
	local out = table.create(#sim.enemies)
	local BH = sim.config.Combat and sim.config.Combat.bossHit
	for _, e in sim.enemies do
		-- a disguised Mimic is a citizen until it shows itself; an untouchable story robot is never a target
		if e.alive and not e.disguised and not e.untouchable then
			table.insert(out, {
				id = e.id,
				x = e.x,
				y = e.y,
				z = e.z,
				r = if BH and (e.cfg.miniBoss or e.cfg.boss)
					then (e.cfg.radius or 2.5) * BH.mult + BH.pad
					else e.cfg.radius or 2.5,
				flags = e.flags,
				solo = e.solo,
			})
		end
	end
	return out
end

-- A spawn spot for a robot near (x, z): flyers anywhere, ground robots only on the street (never in the
-- water); sea robots only in the water, at the depth of the hero they come for (`y`)
local function spotFor(sim: Sim, cfg: any, x: number, z: number, y: number?): (number?, number?, number?)
	if cfg.sea then
		local ask = math.min(y or sim.waterTop, sim.waterTop)
		for _ = 1, 6 do
			local floor = sim.heightAt(x, z, ask)
			local yy = if cfg.ai == "flyer"
				then math.min(
					floor + cfg.hover.min + sim.rngNext() * (cfg.hover.max - cfg.hover.min),
					sim.waterTop
				)
				else floor + halfHeight(cfg)
			if sim.water(x, yy, z) then
				return x, yy, z
			end
			x += (sim.rngNext() - 0.5) * 60
			z += (sim.rngNext() - 0.5) * 60
		end
		return nil, nil, nil
	end
	if cfg.ai == "flyer" then
		local yy = sim.heightAt(x, z) + cfg.hover.min + sim.rngNext() * (cfg.hover.max - cfg.hover.min)
		return x, yy, z
	end
	for _ = 1, 6 do
		local h = sim.heightAt(x, z)
		if h <= 1 and not sim.water(x, sim.waterTop + 1, z) then
			return x, h + halfHeight(cfg), z
		end
		x += (sim.rngNext() - 0.5) * 40
		z += (sim.rngNext() - 0.5) * 40
	end
	return nil, nil, nil
end

local function pickKind(sim: Sim, mix: { [string]: number }): string
	local function weight(kind: string): number
		return if EnemySim.enabled(sim.config, kind) then mix[kind] or 0 else 0 -- a cut type is never picked
	end
	local total = 0
	for _, kind in sim.config.Enemies.order do
		total += weight(kind)
	end
	local r = sim.rngNext() * total
	for _, kind in sim.config.Enemies.order do
		r -= weight(kind)
		if r <= 0 and weight(kind) > 0 then
			return kind
		end
	end
	return "SparkDrone"
end

-- Stand-in for the incident spawner (M6): keep `count` robots within `radius` of every hero, spawning them
-- out of sight at `minDistance` or more from the mix, and clear robots nobody has been near for 30 s.
-- kind forces one type (Dev and tests).
-- (polish pass 44) opts: the open Deep's sea robots (Config.Deep.ambient, EnemyService): `near` the count, radius,
-- minDistance and respawn in place of Enemies.nearHero, `level(hero, x, y, z)` the level a robot comes at (the area's
-- zone level; 1 without it), `spawned(e)` told of each robot it makes, and those robots are `ambient`: the sweep
-- clears only them, never another service's untagged robots
export type PopulateOpts = {
	near: { count: number, radius: number, minDistance: number, respawn: number }?,
	level: ((h: Hero, x: number, y: number, z: number) -> number)?,
	spawned: ((e: Enemy) -> ())?,
}
function EnemySim.populate(sim: Sim, heroes: { Hero }, now: number, kind: string?, opts: PopulateOpts?)
	local cfg = (opts and opts.near) or sim.config.Enemies.nearHero
	for _, h in heroes do
		if h.alive then
			local meta = sim.heroMeta[h.id]
			if not meta then
				meta = { nextSpawn = now + 1 }
				sim.heroMeta[h.id] = meta
			end
			meta.seen = now
			local near = 0
			for _, e in sim.enemies do
				if e.alive and dist3(e.x, e.y, e.z, h.x, h.y, h.z) <= cfg.radius then
					near += 1
				end
			end
			if near < cfg.count and now >= meta.nextSpawn then
				-- a swimming hero meets sea robots (Config.Deep.mix)
				local wet = sim.config.Deep ~= nil and sim.water(h.x, h.y, h.z)
				local mix = if wet then sim.config.Deep.mix else sim.config.Enemies.mix
				local enemyKind = kind or pickKind(sim, mix)
				local ecfg = sim.config.Enemies[enemyKind]
				local ang = sim.rngNext() * math.pi * 2
				local r = cfg.minDistance + sim.rngNext() * (cfg.radius - cfg.minDistance)
				local x, y, z = spotFor(sim, ecfg, h.x + math.cos(ang) * r, h.z + math.sin(ang) * r, h.y)
				local level = if opts and opts.level and x and y and z then opts.level(h, x, y, z) else 1
				local first = if x and y and z then EnemySim.spawn(sim, enemyKind, x, y, z, level) else nil
				if first then
					local more = EnemySim.company(sim, first)
					if opts then
						first.ambient = true
						for _, o in more do
							o.ambient = true
						end
						if opts.spawned then
							opts.spawned(first)
							for _, o in more do
								opts.spawned(o)
							end
						end
					end
					meta.nextSpawn = now + cfg.respawn / cfg.count
				else
					meta.nextSpawn = now + 0.5
				end
			end
		end
	end
	-- (polish pass 6, leaks) a decoy, minion or copy (negative ids, never sent through forgetHero) left a row here and in
	-- the burn tally for good: rows nobody has been for 30 s go (a new row starts as the first did)
	if now >= ((sim :: any).metaSweep or 0) then
		(sim :: any).metaSweep = now + 10
		local burned = (sim :: any).burnedAt
		for id, meta in sim.heroMeta do
			if now - ((meta :: any).seen or now) > 30 then
				sim.heroMeta[id] = nil
				if burned then
					burned[id] = nil
				end
			end
		end
		if burned then
			for id, at in burned do
				if now - at > 30 and not sim.heroMeta[id] then
					burned[id] = nil
				end
			end
		end
	end
	for i = #sim.enemies, 1, -1 do
		local e = sim.enemies[i]
		if e.tag == nil and (opts == nil or e.ambient) and now - e.lastHeroNear > 30 then -- tagged robots belong to an incident
			table.insert(sim.events, { k = "despawn", e = e.id })
			removeAt(sim, i)
		end
	end
end

-- The robots a spawn brings along: a Swarmer's pack (pack - 1 more) and a Captain's escort. Returns them
-- (each with the leader's level and tag set by the caller).
function EnemySim.company(sim: Sim, lead: Enemy, escort: boolean?): { Enemy }
	local cfg = lead.cfg
	local out = {}
	local function near(kind: string, k: number, n: number)
		local kc = sim.config.Enemies[kind]
		local a = k / n * math.pi * 2
		local r = if cfg.pack then 3 else 6
		local x, z = lead.x + math.cos(a) * r, lead.z + math.sin(a) * r
		local y = if kc.ai == "flyer" then lead.y + (kc.hover and kc.hover.min or 14) else lead.y
		if
			kc.ai ~= "flyer"
			and (
				sim.heightAt(x, z, lead.y) > lead.y - halfHeight(lead.cfg) + 2.5
				or (not kc.sea and sim.water(x, sim.waterTop + 1, z))
			)
		then
			-- that spot is a building (spawn would stand it on the roof) or the water: start on the leader's
			-- own spot (a hair apart, so separate() can spread them)
			x, z = lead.x + math.cos(a) * 0.1, lead.z + math.sin(a) * 0.1
		end
		local e = EnemySim.spawn(sim, kind, x, y, z, lead.level)
		if e then
			e.tag = lead.tag
			table.insert(out, e)
		end
	end
	if cfg.pack then
		for k = 1, cfg.pack - 1 do
			near(lead.kind, k, cfg.pack - 1)
		end
	end
	if cfg.escort and escort ~= false then
		for k = 1, cfg.escort.n do
			local kind = cfg.escort.kinds[(k - 1) % #cfg.escort.kinds + 1]
			if EnemySim.enabled(sim.config, kind) then
				near(kind, k, cfg.escort.n)
			end
		end
	end
	return out
end

-- A Grappler's hook on a hero at (px, py, pz): the flat move (to `reel` studs short of the Grappler), the drop
-- down to it, and the travel MoveGuard grants for it. The drop is not granted: falling is free in MoveCheck
-- up to terminal speed, so granting it would only bank budget an exploiter could spend elsewhere.
function EnemySim.hookPull(pull: any, px: number, py: number, pz: number): (number, number, number, number)
	local tx, ty, tz = pull.x - px, pull.y - py, pull.z - pz
	local flat = math.sqrt(tx * tx + tz * tz)
	local len = math.max(0, flat - pull.reel)
	local mx, mz = 0, 0
	if flat > 0.1 then
		mx, mz = tx / flat * len, tz / flat * len
	else
		len = 0
	end
	return mx, mz, math.min(0, ty), len + 10 -- + the arc's 3-stud lift and some slack
end

-- The next robot type after order index `index` whose switch is on (wraps; the Dev panel's robot button)
function EnemySim.nextEnabled(config: any, index: number): number
	local order = config.Enemies.order
	for k = 1, #order do
		local i = (index + k - 1) % #order + 1
		if EnemySim.enabled(config, order[i]) then
			return i
		end
	end
	return 1
end

-- Take an enemy away without a defeat (its incident ended)
function EnemySim.remove(sim: Sim, id: number): boolean
	for i, e in sim.enemies do
		if e.id == id then
			table.insert(sim.events, { k = "despawn", e = e.id })
			removeAt(sim, i)
			return true
		end
	end
	return false
end

function EnemySim.forgetHero(sim: Sim, heroId: number)
	sim.heroMeta[heroId] = nil
	local burned = (sim :: any).burnedAt
	if burned then
		burned[heroId] = nil
	end
	for _, e in sim.enemies do
		if e.target == heroId then
			e.target = nil
		end
		-- (polish pass 6) a boss's threat row and a robot's suspicion go with the hero (they were kept for the robot's life)
		if e.threat then
			e.threat[heroId] = nil
		end
		if e.susHero == heroId then
			e.susHero = nil
		end
	end
end

-- A robot killed since the last drain: it has left byId already, but its "die" event (EnemyService's Killed)
-- has not gone out yet (2026-11-18 fix: a side quest finale no longer takes that gap for a vanished boss)
function EnemySim.dying(sim: Sim, id: number): boolean
	for _, ev in sim.events do
		if ev.k == "die" and ev.e == id then
			return true
		end
	end
	return false
end

-- Gone for good: not alive and not dying (its Killed is not on the way). A goal that respawns or fails a
-- missing robot waits for this, so a kill in the drain gap still counts (2026-11-18: bounty, Your double)
function EnemySim.gone(sim: Sim, id: number): boolean
	local e = sim.byId[id]
	return not (e and e.alive) and not EnemySim.dying(sim, id)
end

-- A noise at (x, y, z) heard this far (stealth): robots with the same solo key and no target turn to look ("?");
-- inside alertShare of the radius, with a hero named, they are alerted to that hero ("!"). A takedown's thud passes
-- no alertShare (it only ever makes robots look).
function EnemySim.noise(
	sim: Sim,
	x: number,
	y: number,
	z: number,
	radius: number,
	heroId: number?,
	solo: number?,
	alertShare: number?
): number
	local S = sim.config.Stealth
	if not S or radius <= 0 then
		return 0
	end
	local A = S.awareness
	local n = 0
	for _, e in sim.enemies do
		if e.alive and e.solo == solo and not e.target and not e.disguised and not e.scripted then
			local d = dist3(e.x, e.y, e.z, x, y, z)
			if d <= radius then
				n += 1
				e.lookX, e.lookZ, e.lookUntil = x, z, sim.now + A.hold
				if heroId and alertShare and d <= radius * alertShare then
					alertTo(sim, e, heroId, false)
				else
					e.sus = math.max(e.sus, A.suspicious + 0.05)
					if heroId then
						e.susHero = heroId
					end
					if e.aware == EnemySim.UNAWARE then
						e.aware = EnemySim.SUSPICIOUS
						e.susAt = sim.now
						awareEvent(sim, e, 1, heroId)
					end
				end
			end
		end
	end
	return n
end

-- How noticed a hero is (stealth meter): the highest suspicion on it (1 for a robot fighting it), and whether a
-- robot is fighting it or alerted to it
function EnemySim.awareOf(sim: Sim, heroId: number): (number, boolean)
	local sus, alerted = 0, false
	for _, e in sim.enemies do
		if e.alive then
			if e.target == heroId then
				return 1, true
			elseif e.susHero == heroId then
				if e.aware >= EnemySim.ALERTED then
					alerted = true
					sus = 1
				elseif e.sus > sus then
					sus = e.sus
				end
			end
		end
	end
	return sus, alerted
end

function EnemySim.drainEvents(sim: Sim): { any }
	local ev = sim.events
	sim.events = {}
	return ev
end

-- Limbs (2026-12-25, Shared.LimbSim): roll for one on a hit, or tear `bits` off now (a rip, a finisher)
function EnemySim.limbHit(
	sim: Sim,
	id: number,
	kind: string,
	dealt: number,
	last: boolean?,
	src: number?
): number
	local e = sim.byId[id]
	return if e then LimbSim.hit(sim, e, kind, dealt, last, src) else 0
end
function EnemySim.tear(sim: Sim, id: number, bits: number, src: number?): number
	local e = sim.byId[id]
	return if e then LimbSim.tear(sim, e, bits, src) else 0
end

LimbSim.bind({
	walk = walk,
	moveToward = moveToward,
	tellMelee = tellMelee,
	yawTo = yawTo,
	cutHook = cutHook,
	damage = function(sim: Sim, id: number, amount: number, attacker: number?, fx: number?, fz: number?)
		return EnemySim.damage(sim, id, amount, attacker, fx, fz)
	end,
	knock = function(sim: Sim, id: number, dx: number, dz: number, dist: number)
		return EnemySim.knock(sim, id, dx, dz, dist)
	end,
	-- a flyer whose jets went falls to the ground under it (the fall launch floorGone uses)
	dropDown = function(sim: Sim, e: Enemy)
		e.launch = {
			dx = 1,
			dz = 0,
			total = 0,
			moved = 0,
			lift = 0,
			speed = 0,
			base = e.y,
			ghost = 0,
			y0 = e.y,
			fall = 0,
			pops = 0,
			stage = 0,
		}
		table.insert(sim.launched, e)
	end,
})

-- The duel brain (Shared.DuelSim) moves and hits through the same helpers every brain here uses
DuelSim.bind({
	walk = walk,
	moveToward = moveToward,
	melee = melee,
	shoot = shoot,
	groundClear = groundClear,
	clearStep = clearStep,
	flyClear = flyClear,
	flyBounds = flyBounds,
	halfHeight = halfHeight,
	bodyRadius = bodyRadius,
	lineClear = lineClear,
	airborne = airborne,
	twinTravel = twinTravel,
	damage = function(sim: Sim, id: number, amount: number, attacker: number?, fx: number?, fz: number?)
		return EnemySim.damage(sim, id, amount, attacker, fx, fz)
	end,
})

SquadSim.bind({
	walk = walk,
	groundClear = groundClear,
	halfHeight = halfHeight,
	moveToward = moveToward,
	lineClear = lineClear,
	inBounds = function(e: any, x: number, z: number): boolean
		local b = e.bounds
		return b == nil or (x >= b[1] and x <= b[2] and z >= b[3] and z <= b[4])
	end,
})

-- Turn the duel brain on for robot id (opts: its power path, personality "balanced", "aggressive", ..., mobility pick).
-- False for an unknown robot.
function EnemySim.makeDuelist(sim: Sim, id: number, opts: any?): boolean
	local e = sim.byId[id]
	if not e or not e.alive then
		return false
	end
	DuelSim.attach(sim, e, opts)
	return true
end

-- Two robots on each other (the capture scenes): each fights the other like a hero
function EnemySim.spar(sim: Sim, a: number, b: number): boolean
	local ea, eb = sim.byId[a], sim.byId[b]
	if not ea or not eb or not ea.alive or not eb.alive then
		return false
	end
	DuelSim.spar(sim, ea, eb)
	return true
end

return EnemySim
