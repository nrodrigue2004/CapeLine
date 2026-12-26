--!strict
-- BossSim: one world boss fight as plain data (spec: World boss "3 phases (66% and 33%), with weak points,
-- one hazard per phase, shared bar"; Boss.State). BossService feeds it hero positions and hits; it moves
-- the boss, picks attacks, warns, then resolves them against where the heroes are when the warning ends.
-- * Openings (2026-11-22): its signature heavy move leaves it spent (still, lowered, hits x Config.Boss.opening.mult);
--   the strike event carries `open` (seconds) for the devices' OPENING word.
-- * Body parts and weak points are hit targets at offsets in the boss's facing frame; weak points take x2.
-- * Objectives: Rustjaw's shoulder cannons shell heroes until broken; the Maw's generators heal it while
--   they stand. Breaking them is the "objectives" part of contribution.
-- * Phases 2 and 3 alternate the phase's hazard with the normal attacks.
-- * Hits on heroes: (20 + 4 x level) x coeff, like robots. Ground attacks (ring, circles) miss heroes flying
--   more than 12 studs up; the cone and lines reach as high as the boss.
-- Events (drained by BossService): warn, strike, pull, phase, objective, dead, retreat, smash, enrage.
-- * Buildings (nate's playtest 2026-11-19, "Boss is stuck between building"): a walking boss smashes through any
--   building in its footprint (smash events: BuildingService blasts them within the collapse caps) and slows while
--   it plows; a pinned building (beacon hosts, side quest roofs) pushes it around instead. Last resort: if it has
--   not got anywhere for `unstick.after` seconds it leaps (telegraphed) to open ground near its crowd.
--   sim.blocks(x, z, r) gives the standing building boxes near a point (BuildingState.boxesNear); nil = no city.
-- * Counters (same playtest, "a lot of bosses I can just fly stepping with ranged moves"): every boss threatens
--   every mobility and range, each telegraphed: homing shots at airborne heroes away from it (react "air"), a
--   swat or snap at heroes hovering near its body (react "hover", a column), a gap closer on a hero who has stayed
--   far away too long (react "kite": a leap for the walker, a tether yank for the others), and it enrages
--   (faster, harder hits) when nobody has been close for a while. Melee heroes on the ground are never their
--   targets; a reactive attack never takes two slots in a row, so the normal rotation still runs.
-- * bosses-3 (2026-11-20; Config.Boss): a hovering boss floats `alt` above its ground (hover; its targets, objectives
--   and "close" ride with it) and comes down to its low height on a timer and at each phase (lower events); lifts
--   (lightning rods and roof pads) ride a hero up to it (lift events, BossService knocks them up); gust pushes heroes
--   away (strike push); zones linger and hurt every tick (tick events); tall circles reach any height; crater hits dig
--   (strike crater); a guard (the Swarm Queen's formations) cuts damage until every objective is broken, then the core
--   is exposed and the boss comes down until they re-form (exposed and reform events).
-- * Doctor Drizzle (2026-11-22; Config.Boss): waves roll out from the boss and hit each hero once as the crest passes
--   (a jump or a flight clears it: tick events with push), puddle zones slow who they tick (tick slow), and its
--   umbrella turns hits on its covered targets into plinks from its phases on, except during its opening (BossSim.
--   umbrellaUp; plink events; BossSim.targets marks them covered).

-- * The boss overhaul (nate 2026-12-25; Config.Boss, Config.Titan, Shared.TitanParts):
--   - parts: an objective row may `take` an attack: once every part that takes it is torn off, the attack is gone for
--     good (BossSim.attackOn). A row's `r` sizes its hit sphere, `cover` hides that target behind it, `fire = false`
--     never shells, `heal = false` never heals, `fallAt` drops it by itself at that phase, `fell` its stagger (s).
--   - a ring may send a rolling `wave` out after it (jump it), lines may `sweep` (a fan of lanes fired one after the
--     other), stay `low` (leap or fly over) and `cut` (buildings are no cover), zones may `drift` after the heroes,
--     circles may land `atZones` (the puddles already lying there), and a `grab` closes on one hero and throws it.
--   - climbers (Hero.climb): its body strikes miss them; its shake (react "climb") flings whoever is not holding on
--     (Hero.grip) and its vents (react "vent") burst where they hang.
--   - march: with sim.route the boss walks its path through the city instead of after the crowd; at its end it wins
--     (breach). crawl: from its phase on it is down on one arm (its own targets, height and speed).
--   - finish: a boss with a finish (sim.finishOn) opens its core at 0 health; a hero dives in and breaks it, or it melts
--     down by itself, so nobody is ever stuck. knockout: heroes it keeps downing lose the fight (Config.Boss.stand).

local BossMath = if script then require(script.Parent.BossMath) else (require :: any)("./BossMath")

local BossSim = {}

-- fights (polish pass 33): false for a hero near the fight who has not hit, healed or shielded in it lately (BossService);
-- nil (tests, the War-Frame) counts as fighting
-- climb: hanging on its body (TitanService); grip: holding on tight against its shake
export type Hero = {
	id: number,
	x: number,
	y: number,
	z: number,
	alive: boolean,
	fights: boolean?,
	climb: boolean?,
	grip: boolean?,
}
export type Objective = {
	idx: number,
	alive: boolean,
	hp: number,
	maxHp: number,
	baseHp: number?, -- (polish pass 21) its health for one hero; maxHp follows the crowd (BossSim.scaleObjectives)
	x: number,
	y: number,
	z: number,
	nextFire: number,
}
export type Pending = {
	a: string,
	shape: string,
	src: string, -- "boss" or "cannon"
	resolveAt: number,
	x: number,
	y: number,
	z: number,
	yaw: number,
	r: number,
	arc: number,
	width: number,
	length: number,
	points: { { number } }, -- circles: { x, z }; lines: { dirX, dirZ }
	coeff: number,
	struct: boolean,
	nova: number,
	cover: boolean,
	up: number, -- how high above its feet a ring reaches (12 by default)
	lo: number, -- a column's floor and ceiling above its feet
	hi: number,
	track: number, -- homing: the share of a target's move the shot follows, at most maxTrack studs
	maxTrack: number,
	shots: { { number } }, -- homing and tether: { x, y, z, heroId } locked when the warning starts
	yank: number, -- tether: a hit pulls the hero in to this far from the boss
	drop: number, -- column: a hit knocks the hero down this far
	leap: boolean, -- the boss lands at (x, z) when it resolves
	alt: number, -- bosses-3: the boss's hover height when it warned (cones and lines reach that much higher)
	tall: boolean, -- circles: a bolt from the clouds, any height up to the boss's top
	push: number, -- gust: a hit pushes the hero this far away
	dur: number, -- zone: how long it lingers, hurting every `tick` seconds between lo and hi up
	tick: number,
	crater: number, -- the hit digs a crater this wide (0: none)
	speed: number, -- wave: how fast its crest rolls out (studs a second) from `from` studs to r
	from: number,
	-- (polish pass 33) circles and floor zones: the floor each lands on (a roof, a terrace), in order, when one of them
	-- is not its own ground (nil: all on its ground); the devices draw them there
	floors: { number }?,
	low: boolean?, -- lines: only `up` studs high (a jump, a leap or a flight clears them)
	cut: boolean?, -- lines: they cut through buildings, which are no cover from them
	last: boolean?, -- a sweep's lane: only the last one leaves the boss spent
	struck: { [number]: boolean }?, -- a sweep hits each hero once
}
export type Zone = {
	a: string,
	points: { { number } },
	r: number,
	lo: number,
	hi: number,
	untilT: number,
	nextTick: number,
	tick: number,
	coeff: number,
	slow: { number }?, -- a puddle: { speed multiplier, seconds } on who it ticks
	drift: number?, -- it moves after the heroes this fast (studs a second)
	nextSay: number?, -- when its place is next sent
	movedAt: number?,
}
-- Doctor Drizzle's flood wave: a ring rolling out from (x, z) that hits each hero once as its crest passes
export type Wave = {
	a: string,
	x: number,
	y: number,
	z: number,
	t0: number,
	from: number,
	r: number,
	speed: number,
	width: number,
	up: number,
	coeff: number,
	push: number,
	hit: { [number]: boolean },
}
export type Lift = { x: number, y: number, z: number, r: number, kind: string }
export type Sim = {
	Config: any,
	cfg: any,
	id: string,
	level: number,
	x: number,
	y: number,
	z: number,
	homeX: number,
	homeZ: number,
	yaw: number,
	hp: number,
	maxHp: number,
	phase: number,
	state: string, -- landing, fight, dead, retreat
	fightAt: number,
	endsAt: number,
	nextAttack: number,
	cycle: number,
	homingTurn: number?, -- (polish pass 5) where the next homing volley starts along the hero list
	pending: { Pending },
	objectives: { Objective },
	rng: any,
	events: { any },
	lastStep: number,
	openUntil: number?, -- spent after its signature move until then (Config.Boss.opening)
	breakUntil: number?, -- (polish pass 4) its phase break: it staggers and roars, no step or attack, until then
	shield: number, -- hits left on a phase shield (War-Frame), 0 = none
	cover: { { number } }, -- pillars that block covered lines: { x, z, r }
	blocks: ((number, number, number) -> { any })?, -- standing building boxes near a point (nil: open ground)
	walls: ((number, number, number) -> { any })?, -- (polish pass 33) the same for every boss: cover and roofs
	smashAt: { [number]: number }, -- building id -> last smash
	stuckFor: number, -- seconds it wanted to walk and got nowhere
	stuck: boolean,
	far: { [number]: number }, -- hero id -> seconds spent far away (kiting)
	closeAt: number, -- last time any hero was close
	enraged: boolean,
	cool: { [string]: number }, -- reactive attack id -> ready again at
	lastReact: boolean, -- the last attack was a reactive one
	alt: number, -- bosses-3: how high it floats above its ground now (0 for a boss that stands)
	lowUntil: number, -- it hovers low until then
	isLow: boolean,
	nextLower: number, -- its next timed descent
	zones: { Zone }, -- lingering storm clouds and lava pools
	lifts: { Lift }, -- lightning rods (and roof pads BossService adds) that ride a hero up to it
	liftAt: { [number]: number }, -- hero id -> may ride a lift again at
	exposed: boolean, -- the guard is down (every formation broken)
	exposedUntil: number,
	waves: { Wave }, -- Doctor Drizzle's flood waves rolling out
	plinkAt: number, -- the last umbrella plink event
	crowd: number?, -- (polish pass 20) the smoothed crowd its health follows (BossSim.followCrowd); nil: fixed health
	prep: number?, -- (polish pass 20) the Raid prep clears its health was weakened by
	crowdAt: number?, -- the last followCrowd step
	route: { { number } }?, -- the march: { x, z } points through the city, the last one what it must not reach
	routeAt: number?, -- the point it walks to now
	marchLeft: number?, -- studs of its path left
	marchSpeed: number?, -- studs a second in phase 1 (from its path's length: TitanMarch.speed)
	crawling: boolean?, -- down on one arm (cfg.crawl)
	climbFor: number?, -- seconds somebody has been hanging on it
	shakeUntil: number?,
	shakeNext: number?,
	finishOn: boolean?, -- at 0 health its core opens instead of it falling at once
	coreUntil: number?,
	diver: number?, -- the hero inside
	battered: { [number]: { number } }?, -- hero id -> { hits in a row, the last one's time }
	knockouts: number?, -- heroes it has put down that counted
	downBy: { [number]: number }?,
	standMax: number?,
}

local function objectHp(Config: any, hits: number, level: number): number
	local p = Config.Stats.power
	return math.floor(hits * (p.base + p.perLevel * level) + 0.5)
end

function BossSim.new(
	Config: any,
	bossId: string,
	x: number,
	groundY: number,
	z: number,
	maxHp: number,
	level: number,
	now: number,
	rng: any
): Sim
	local cfg = Config.Boss.bosses[bossId]
	assert(cfg, "unknown boss " .. bossId)
	local sched = Config.Boss.schedule
	local sim: Sim = {
		Config = Config,
		cfg = cfg,
		id = bossId,
		level = level,
		x = x,
		y = groundY,
		z = z,
		homeX = x,
		homeZ = z,
		yaw = 0,
		hp = maxHp,
		maxHp = maxHp,
		phase = 1,
		state = "landing",
		fightAt = now + sched.landing,
		endsAt = now + sched.landing + sched.lifespan,
		nextAttack = now + sched.landing + 2,
		cycle = 0,
		pending = {},
		objectives = {},
		rng = rng,
		events = {},
		lastStep = now,
		shield = 0,
		cover = {},
		blocks = nil,
		smashAt = {},
		stuckFor = 0,
		stuck = false,
		far = {},
		closeAt = now + sched.landing,
		enraged = false,
		cool = {},
		lastReact = false,
		alt = if cfg.hover then cfg.hover.high else 0,
		lowUntil = 0,
		isLow = false,
		nextLower = if cfg.hover and cfg.hover.every
			then now + sched.landing + cfg.hover.every
			else math.huge,
		zones = {},
		lifts = {},
		liftAt = {},
		exposed = false,
		exposedUntil = 0,
		waves = {},
		plinkAt = -math.huge,
	}
	local lf = cfg.lifts
	if lf then
		-- lightning rods round the arena on the ground (BossService adds pads on the roofs near it)
		for i = 1, lf.rods do
			local a = (i - 0.5) / lf.rods * math.pi * 2
			local rr = cfg.arenaRadius * lf.ring
			table.insert(
				sim.lifts,
				{ x = x + math.cos(a) * rr, y = groundY, z = z + math.sin(a) * rr, r = lf.r, kind = "rod" }
			)
		end
	end
	if cfg.lifespan then
		sim.endsAt = now + sched.landing + cfg.lifespan
	end
	local o = cfg.objectives
	for i, row in o.list do
		local ox, oy, oz
		if row.ring then
			local a = math.rad(row.ring)
			local r = cfg.arenaRadius * 0.75
			ox, oy, oz = x + math.cos(a) * r, groundY + 8, z + math.sin(a) * r
		else
			ox, oy, oz = 0, 0, 0 -- moves with the boss (BossSim.objectivePos)
		end
		local hp = objectHp(Config, row.hits or o.hits, level)
		table.insert(sim.objectives, {
			idx = i,
			alive = true,
			hp = hp,
			maxHp = hp,
			baseHp = hp,
			x = ox,
			y = oy,
			z = oz,
			nextFire = now + sched.landing + 3 + i,
		})
	end
	return sim
end

-- (polish pass 20) the boss's health follows the heroes really fighting it: `rows` are the heroes near the fight with
-- their level and last contribution (BossMath.crowdTarget); the crowd is smoothed (BossMath.crowdStep) and the health
-- rescaled at its share (BossMath.rescale: a late joiner adds what is fair, a leaver never refills it). Only in the
-- fight, and only for a sim given a crowd (BossService's world boss; the War-Frame and tests keep a fixed health).
function BossSim.followCrowd(sim: Sim, now: number, rows: { { level: number, last: number?, near: boolean } })
	local cur = sim.crowd
	if cur == nil or sim.state ~= "fight" then
		sim.crowdAt = now
		if cur ~= nil then
			BossSim.scaleObjectives(sim) -- (polish pass 21) the crowd it landed for
		end
		return
	end
	local dt = math.clamp(now - (sim.crowdAt or now), 0, 1)
	sim.crowdAt = now
	local target = BossMath.crowdTarget(sim.Config, rows, sim.level, now)
	local nextCrowd = BossMath.crowdStep(sim.Config, cur, target, dt)
	if nextCrowd == cur then
		BossSim.scaleObjectives(sim)
		return
	end
	sim.crowd = nextCrowd
	local want = BossMath.maxHp(sim.Config, nextCrowd, sim.level, sim.prep or 0, sim.id)
	sim.hp, sim.maxHp = BossMath.rescale(sim.Config, sim.hp, sim.maxHp, want)
	BossSim.scaleObjectives(sim)
end

-- (polish pass 21) the objectives (cannons, generators, nodes, rods) follow the same smoothed crowd as the boss
-- (BossMath.objectiveHp: solo unchanged): pass 20 found a crowd broke them in a moment. Each keeps its share of
-- health (a leaver never refills one, a joiner adds at the share left); a broken one stays broken and comes back
-- (the Swarm Queen's reform) at the crowd's health.
function BossSim.scaleObjectives(sim: Sim)
	local crowd = sim.crowd
	if crowd == nil then
		return
	end
	for _, ob in sim.objectives do
		local base = ob.baseHp
		if base then
			local want = BossMath.objectiveHp(sim.Config, base, crowd)
			if want ~= ob.maxHp then
				if ob.alive and ob.maxHp > 0 then
					ob.hp = math.max(1, ob.hp / ob.maxHp * want)
				end
				ob.maxHp = want
			end
		end
	end
end

-- (polish pass 20) the escape is fair: at its time it stays on while heroes are on it and it is down to its last
-- Config.Boss.schedule.overtime.below of health, for at most overtime.max s more (it left with a sliver of its bar
-- while a crowd was finishing it)
function BossSim.overtime(sim: Sim, now: number, fighting: number): boolean
	local O = sim.Config.Boss.schedule.overtime
	if not O or fighting <= 0 or sim.maxHp <= 0 or sim.cfg.mission then
		return false
	end
	return sim.hp / sim.maxHp <= O.below and now < sim.endsAt + O.max
end

-- Where an objective is now
function BossSim.objectivePos(sim: Sim, ob: Objective): (number, number, number)
	local row = sim.cfg.objectives.list[ob.idx]
	if row.at then
		-- (how it stands moves its spots from its look's rest pose: hunched on the march, down on one arm at the end)
		local C = if sim.crawling then sim.cfg.crawl else sim.cfg.stance
		local at = if C and C.parts and C.parts[row.id] then C.parts[row.id] else row.at
		local g = sim.cfg.grow or 1
		local dx, dy, dz = BossMath.worldOffset(sim.yaw, at[1] * g, at[2] * g, at[3] * g)
		return sim.x + dx, sim.y + sim.alt + dy, sim.z + dz
	end
	return ob.x, ob.y, ob.z
end

-- How tall it stands now (on one arm it is low)
function BossSim.heightOf(sim: Sim): number
	local C = sim.cfg.crawl
	return if sim.crawling and C then C.height else sim.cfg.height
end

-- The part (its objective's index) that still covers target `key`, or nil
local function coverOf(sim: Sim, key: string): number?
	for _, ob in sim.objectives do
		local row = sim.cfg.objectives.list[ob.idx]
		if ob.alive and row and row.cover == key then
			return ob.idx
		end
	end
	return nil
end

-- May it still use this attack? Gone for good once every part that takes it is torn off (cfg.objectives.list takes)
function BossSim.attackOn(sim: Sim, id: string): boolean
	local owned = false
	for _, ob in sim.objectives do
		local row = sim.cfg.objectives.list[ob.idx]
		if row and row.takes == id then
			if ob.alive then
				return true
			end
			owned = true
		end
	end
	return not owned
end

export type Target = {
	key: string,
	x: number,
	y: number,
	z: number,
	r: number,
	weak: boolean,
	objective: number?,
	covered: boolean?, -- under Doctor Drizzle's open umbrella: hits there only plink
}

-- Doctor Drizzle's umbrella: open over its covered targets in its phases, folded while its opening lasts
function BossSim.umbrellaUp(sim: Sim): boolean
	local u = sim.cfg.umbrella
	if not u or sim.state ~= "fight" or not table.find(u.phases, sim.phase) then
		return false
	end
	return not (sim.openUntil ~= nil and sim.lastStep < sim.openUntil)
end

local function coveredKey(sim: Sim, key: string): boolean
	local u = sim.cfg.umbrella
	return u ~= nil and table.find(u.keys, key) ~= nil and BossSim.umbrellaUp(sim)
end

-- Every hittable spot right now (none while it lands, dies or leaves)
function BossSim.targets(sim: Sim): { Target }
	local out: { Target } = {}
	if sim.state ~= "fight" then
		return out
	end
	local g = sim.cfg.grow or 1
	local C = sim.cfg.crawl
	local S = sim.cfg.stance
	for _, t in sim.cfg.targets do
		local at = if S and S.targets[t.id] then S.targets[t.id] else t.at
		if sim.crawling and C then
			at = C.targets[t.id] -- on one arm: its own spots, the legs drag out of reach
		end
		if not at or coverOf(sim, t.id) then
			continue
		end
		local dx, dy, dz = BossMath.worldOffset(sim.yaw, at[1] * g, at[2] * g, at[3] * g)
		table.insert(out, {
			key = t.id,
			x = sim.x + dx,
			y = sim.y + sim.alt + dy,
			z = sim.z + dz,
			r = t.r * g,
			weak = t.weak == true,
			covered = if coveredKey(sim, t.id) then true else nil,
		})
	end
	for _, ob in sim.objectives do
		if ob.alive then
			local x, y, z = BossSim.objectivePos(sim, ob)
			local r = sim.cfg.objectives.list[ob.idx].r
			table.insert(out, {
				key = "obj" .. ob.idx,
				x = x,
				y = y,
				z = z,
				r = if r then r * g else 5,
				weak = false,
				objective = ob.idx,
			})
		end
	end
	return out
end

local function weakKey(sim: Sim, key: string): boolean
	for _, t in sim.cfg.targets do
		if t.id == key then
			return t.weak == true
		end
	end
	return false
end

-- A part (or a cannon, a generator, a node) breaks off: gone with the attack it takes; a big one (`fell`) staggers the
-- boss: it drops what it was winding up and stands there, open
function BossSim.partOff(sim: Sim, ob: Objective, now: number, rip: boolean?)
	local row = sim.cfg.objectives.list[ob.idx]
	ob.alive = false
	ob.hp = 0
	local ev: { [string]: any } = { k = "objective", idx = ob.idx }
	if row.takes then
		ev.takes = if not BossSim.attackOn(sim, row.takes) then row.takes else nil
		for i = #sim.pending, 1, -1 do
			if ev.takes and sim.pending[i].a == row.takes then
				table.remove(sim.pending, i)
				ev.drop = row.takes -- its warning goes from every screen
			end
		end
	end
	if rip then
		ev.rip = true
	end
	local fell = row.fell or 0
	if fell > 0 and sim.state == "fight" then
		sim.openUntil = math.max(sim.openUntil or 0, now + fell)
		sim.nextAttack = math.max(sim.nextAttack, now + fell + 0.3)
		ev.open = fell
	end
	table.insert(sim.events, ev)
end

-- A hero hanging by a part that has come loose tears it off (TitanService checks who, where and how long; Config.Titan
-- .rip.loose: the share of its health under which it can be torn). Returns whether it came off.
function BossSim.rip(sim: Sim, idx: number, loose: number, now: number): (boolean, number)
	local ob = sim.objectives[idx]
	if sim.state ~= "fight" or not ob or not ob.alive or ob.hp > ob.maxHp * loose then
		return false, 0
	end
	local left = ob.hp
	BossSim.partOff(sim, ob, now, true)
	return true, left
end

-- Damage a target. Returns damage dealt to the boss, damage dealt to an objective, and the objective
-- index if this hit broke it.
function BossSim.damage(sim: Sim, key: string, amount: number): (number, number, number?)
	if sim.state ~= "fight" or amount <= 0 then
		return 0, 0, nil
	end
	local objIdx = tonumber(string.match(key, "^obj(%d+)$"))
	if objIdx then
		local ob = sim.objectives[objIdx]
		if not ob or not ob.alive then
			return 0, 0, nil
		end
		local dealt = math.min(ob.hp, amount)
		ob.hp -= dealt
		if ob.hp <= 0 then
			BossSim.partOff(sim, ob, sim.lastStep)
			return 0, dealt, objIdx
		end
		return 0, dealt, nil
	end
	if sim.shield > 0 then
		-- the phase shield: nothing gets through; each hit on its key point knocks one hit off it
		if key == sim.cfg.shield.key then
			sim.shield -= 1
			table.insert(sim.events, { k = "shield", left = sim.shield })
		end
		return 0, 0, nil
	end
	if coveredKey(sim, key) then
		-- Doctor Drizzle's umbrella: the hit bounces off (a plink now and then for the devices' BLOCKED word)
		local u = sim.cfg.umbrella
		if sim.lastStep - sim.plinkAt >= (u.plinkGap or 0.8) then
			sim.plinkAt = sim.lastStep
			table.insert(sim.events, { k = "plink", key = key })
		end
		return 0, 0, nil
	end
	local dmg = amount * (if weakKey(sim, key) then sim.Config.Boss.weakMult else 1)
	local O = sim.Config.Boss.opening
	if O and sim.openUntil and sim.lastStep < sim.openUntil then
		dmg *= O.mult -- spent after its signature move: the opening
	end
	local g = sim.cfg.guard
	if g then
		-- bosses-3: the formations shield the swarm; with them all broken the core takes `exposed` x (not x2)
		if sim.exposed then
			dmg = amount * (if key == g.key then g.exposed else 1)
		else
			dmg = amount * g.guarded
		end
	end
	local dealt = math.min(sim.hp, dmg)
	sim.hp -= dealt
	local phase = BossMath.phase(sim.Config, sim.hp / sim.maxHp)
	if phase > sim.phase then -- phases only go forward, even if the generators heal it back
		local was = sim.phase
		sim.phase = phase
		-- (polish pass 4) the break is a beat, not a pop: its pending attacks (and the cannons' shells) are dropped,
		-- as every device clears their telegraphs at a phase (before, the floor went clean but the hits still landed),
		-- and it stands its stagger and roar out (Config.Boss.phaseBreak) before it walks or attacks again
		local PB = sim.Config.Boss.phaseBreak
		local beat = if PB and sim.hp > 0 then PB.time else 0
		if beat > 0 then
			sim.pending = {}
			sim.breakUntil = sim.lastStep + beat
			sim.nextAttack = math.max(sim.nextAttack, sim.lastStep + beat)
			for _, ob in sim.objectives do
				ob.nextFire = math.max(ob.nextFire, sim.lastStep + beat)
			end
		end
		table.insert(sim.events, { k = "phase", phase = phase, t = if beat > 0 then beat else nil })
		local sh, su = sim.cfg.shield, sim.cfg.summon
		-- (polish pass 33) a hit that crosses two phase lines still raises the phase-2 shield and calls its drones
		if sh and sh.phase > was and sh.phase <= phase and sim.hp > 0 then
			sim.shield = sh.hits
			table.insert(sim.events, { k = "shield", left = sim.shield })
		end
		if su and su.phase > was and su.phase <= phase then
			table.insert(sim.events, { k = "summon", kind = su.kind, n = su.n })
		end
		BossSim.lower(sim, sim.lastStep) -- bosses-3: a hovering boss comes down at each phase
		-- parts that cannot last into this phase fall by themselves (the arm it loses going down, the plate over its core)
		for _, ob in sim.objectives do
			local fallAt = sim.cfg.objectives.list[ob.idx].fallAt
			if ob.alive and fallAt and phase >= fallAt then
				BossSim.partOff(sim, ob, sim.lastStep)
			end
		end
		local C = sim.cfg.crawl
		if C and phase >= C.phase and not sim.crawling then
			sim.crawling = true
			sim.openUntil = nil
		end
	end
	if sim.hp <= 0 then
		sim.pending = {}
		if sim.finishOn and sim.cfg.finish then
			-- its core stands open: somebody goes in and blows it up from the inside (BossSim.dive), or it melts down
			sim.state = "core"
			sim.zones, sim.waves = {}, {}
			sim.coreUntil = sim.lastStep + sim.cfg.finish.window
			table.insert(sim.events, { k = "core", t = sim.cfg.finish.window })
		else
			sim.state = "dead"
			table.insert(sim.events, { k = "dead" })
		end
	end
	return dealt, 0, nil
end

-- The first hero into its open core (TitanService checks the distance). Returns whether they are the one.
function BossSim.dive(sim: Sim, heroId: number, now: number): boolean
	if sim.state ~= "core" or sim.diver ~= nil then
		return false
	end
	sim.diver = heroId
	sim.coreUntil = now + sim.cfg.finish.inside
	table.insert(sim.events, { k = "dive", id = heroId, t = sim.cfg.finish.inside })
	return true
end

-- The core is broken (the diver did it, or time ran out): it blows up
function BossSim.blow(sim: Sim, by: number?)
	if sim.state ~= "core" then
		return
	end
	sim.state = "dead"
	table.insert(sim.events, { k = "dead", core = true, diver = by })
end

-- The core's clock: nobody goes in, or the diver leaves, goes down or runs out of time: it melts down by itself
local function coreStep(sim: Sim, now: number, heroes: { Hero })
	if now >= (sim.coreUntil or 0) then
		BossSim.blow(sim, sim.diver)
		return
	end
	if sim.diver then
		for _, h in heroes do
			if h.id == sim.diver and h.alive then
				return
			end
		end
		sim.diver = nil
		sim.coreUntil = math.min(sim.coreUntil or now, now + 1.5)
	end
end

-- It put a hero down (BossService). Heroes far under its level never count, one hero at most stand.each times, and the
-- crowd may take stand.base + stand.perHero for each hero fighting (Config.Boss.stand). Returns how many are left (nil:
-- this boss does not count them); at 0 it wins and leaves.
function BossSim.standLeft(sim: Sim): number?
	local S = sim.Config.Boss.stand
	if not S or sim.cfg.mission then
		return nil
	end
	local crowd = math.max(1, sim.crowd or 1)
	local max = math.max(sim.standMax or 0, math.floor(S.base + S.perHero * crowd + 0.5))
	sim.standMax = max -- (a leaver never takes one away)
	return math.max(0, max - (sim.knockouts or 0))
end
function BossSim.knockout(sim: Sim, heroId: number, heroLevel: number): number?
	local left = BossSim.standLeft(sim)
	if not left or sim.state ~= "fight" then
		return left
	end
	local S = sim.Config.Boss.stand
	if sim.level - heroLevel >= sim.Config.Boss.newHero.gap then
		return left
	end
	local by = sim.downBy or {}
	sim.downBy = by
	by[heroId] = (by[heroId] or 0) + 1
	if by[heroId] > S.each and (sim.crowd or 1) > 1.5 then
		return left
	end
	sim.knockouts = (sim.knockouts or 0) + 1
	left -= 1
	table.insert(sim.events, { k = "stand", left = left })
	if left <= 0 then
		sim.state = "retreat"
		sim.pending = {}
		table.insert(sim.events, { k = "retreat", beaten = true })
	end
	return left
end

local function heroDamage(sim: Sim, coeff: number): number
	-- world bosses keep their own scale (Config.Boss.scale: still a raid's threat after the robots' superhero pass)
	local s = sim.Config.Boss.scale or sim.Config.Enemies.scale
	return (s.dmgBase + s.dmgPerLevel * sim.level) * coeff
end

-- What this hero takes of a hit: more for each one that landed on them just before (Config.Boss.batter), so standing in
-- everything puts them down fast and one mistake does not
function BossSim.batter(sim: Sim, heroId: number, amount: number, now: number): number
	local K = sim.Config.Boss.batter
	if not K then
		return amount
	end
	local all = sim.battered or {}
	sim.battered = all
	local row = all[heroId]
	if not row or now - row[2] > K.keep then
		row = { 0, now }
		all[heroId] = row
	end
	local step, most = K.step, K.most
	local H = K.high
	if H then
		local f = math.clamp((sim.level - H.from) / (H.full - H.from), 0, 1)
		step += (H.step - step) * f
		most += (H.most - most) * f
	end
	local out = amount * (1 + math.min(most, row[1] * step))
	row[1] += 1
	row[2] = now
	return out
end

-- (polish pass 19) a boss with `below` (the Leviathan Engine at the surface over the 240-stud Trench): a hero more than
-- that far under its base is out of the fight, neither aimed at nor hit (a cache diver on the Trench floor took the
-- tail sweep, the volley's circles and the harpoon from 200 studs above, drawn where they could not see them)
function BossSim.outOfReach(sim: Sim, h: Hero): boolean
	local below = sim.cfg.below
	return below ~= nil and h.y < sim.y - below
end

local function near(sim: Sim, heroes: { Hero }, range: number): { Hero }
	local out = {}
	for _, h in heroes do
		if
			h.alive
			and (h.x - sim.x) ^ 2 + (h.z - sim.z) ^ 2 <= range * range
			and not BossSim.outOfReach(sim, h)
		then
			table.insert(out, h)
		end
	end
	return out
end

-- (polish pass 33) the heroes near it that it aims at: the ones fighting it (BossService's `fights`), or everyone near
-- while nobody is (its landing). A hero passing by, or doing an incident round the corner, is never the mark of its
-- circles, lines, shells or homing shots while others fight it (they still get hit standing in what lands)
local function pick(all: { Hero }): { Hero }
	local some = false
	for _, h in all do
		if h.fights == false then
			some = true
			break
		end
	end
	if not some then
		return all
	end
	local out = {}
	for _, h in all do
		if h.fights ~= false then
			table.insert(out, h)
		end
	end
	return if #out > 0 then out else all
end
local function marks(sim: Sim, heroes: { Hero }, range: number): { Hero }
	return pick(near(sim, heroes, range))
end

-- (polish pass 5, playing together) the heroes an attack aims at, starting `turn` places along: an attack with fewer
-- marks than heroes (2 lines, 3 circles, homing shots) used to take the first heroes in the server's list every time,
-- so in a crowd the same few were hunted all fight and the rest were never aimed at
function BossSim.rotated(list: { Hero }, turn: number): { Hero }
	local n = #list
	if n <= 1 then
		return list
	end
	local out = table.create(n)
	local k = turn % n
	for i = 1, n do
		out[i] = list[(i - 1 + k) % n + 1]
	end
	return out
end

local function turnToward(sim: Sim, tx: number, tz: number, dt: number)
	local dx, dz = tx - sim.x, tz - sim.z
	if dx * dx + dz * dz < 1 then
		return
	end
	local want = math.atan2(-dx, -dz) -- Roblox yaw facing (dx, dz)
	local d = (want - sim.yaw + math.pi) % (2 * math.pi) - math.pi
	local step = math.rad(sim.cfg.turn) * dt
	sim.yaw += math.clamp(d, -step, step)
end

local function addPending(sim: Sim, p: Pending, warn: number)
	table.insert(sim.pending, p)
	table.insert(sim.events, {
		k = "warn",
		a = p.a,
		shape = p.shape,
		src = p.src,
		x = p.x,
		y = p.y,
		z = p.z,
		yaw = p.yaw,
		r = p.r,
		arc = p.arc,
		width = p.width,
		length = p.length,
		points = p.points,
		t = warn,
		nova = p.nova,
		up = if p.up ~= 12 then p.up else nil,
		lo = if p.shape == "column" or p.shape == "gust" or p.shape == "zone" then p.lo else nil,
		hi = if p.shape == "column" or p.shape == "gust" or p.shape == "zone" then p.hi else nil,
		tall = if p.tall then true else nil,
		dur = if p.dur > 0 then p.dur else nil,
		alt = if p.alt ~= 0 then p.alt else nil,
		shots = if #p.shots > 0 then p.shots else nil,
		-- (polish pass 4) how far a homing shot follows its target, so the reticle shows where it lands
		track = if (p.shape == "homing" or p.shape == "grab") and p.track > 0 then p.track else nil,
		maxTrack = if (p.shape == "homing" or p.shape == "grab") and p.track > 0 then p.maxTrack else nil,
		leap = if p.leap then true else nil,
		speed = if p.shape == "wave" then p.speed else nil,
		from = if p.shape == "wave" then p.from else nil,
		floors = p.floors,
		low = if p.low then p.up else nil,
	})
	if p.shape == "pull" then
		table.insert(sim.events, { k = "pull", x = p.x, y = p.y, z = p.z, r = p.r, t = warn })
	end
end

local function pending(sim: Sim, atk: any, now: number, src: string): Pending
	return {
		a = atk.id,
		shape = atk.shape,
		src = src,
		resolveAt = now + atk.warn,
		x = sim.x,
		y = sim.y,
		z = sim.z,
		yaw = sim.yaw,
		r = atk.r or 0,
		arc = atk.arc or 360,
		width = atk.width or 0,
		length = atk.length or 0,
		points = {},
		coeff = atk.coeff,
		struct = atk.struct == true,
		nova = atk.nova or 0,
		cover = atk.cover == true,
		up = atk.up or 12,
		lo = atk.lo or 0,
		hi = atk.hi or 0,
		track = atk.track or 0,
		maxTrack = atk.maxTrack or 0,
		shots = {},
		yank = atk.yank or 0,
		drop = atk.drop or 0,
		leap = atk.leap == true,
		alt = sim.alt,
		tall = atk.tall == true,
		push = atk.push or 0,
		dur = atk.dur or 0,
		tick = atk.tick or 1,
		crater = atk.crater or 0,
		speed = atk.speed or 0,
		from = atk.from or 0,
		low = if atk.low then true else nil,
		cut = if atk.cut then true else nil,
	}
end

-- Counters (nate's playtest 2026-11-19): who is close (melee reach of the body, not above its top), who is in the
-- air away from it, who hovers by its body
local function flat(sim: Sim, h: Hero): number
	return math.sqrt((h.x - sim.x) ^ 2 + (h.z - sim.z) ^ 2)
end

function BossSim.isClose(sim: Sim, h: Hero): boolean
	local c = sim.cfg.counters
	if c == nil or flat(sim, h) > c.meleeR then
		return false
	end
	local up = h.y - sim.y - sim.alt -- above its body's base (its feet, or a hovering boss's bottom)
	return up <= BossSim.heightOf(sim) + 15 and (sim.alt <= 0 or up >= -30)
end

-- bosses-3: a hovering boss comes down to its low height for lowFor seconds (its timer, a phase, its exposed core)
function BossSim.lower(sim: Sim, now: number, secs: number?)
	local hv = sim.cfg.hover
	if not hv then
		return
	end
	local untilT = now + (secs or hv.lowFor or 0)
	if untilT <= sim.lowUntil then
		return
	end
	sim.lowUntil = untilT
	if hv.every then
		sim.nextLower = untilT + hv.every
	end
	if not sim.isLow then
		sim.isLow = true
		table.insert(sim.events, { k = "lower", on = true, t = untilT - now })
	end
end

function BossSim.isAir(sim: Sim, h: Hero): boolean
	local c = sim.cfg.counters
	return c ~= nil and h.y - sim.y > c.air and not BossSim.isClose(sim, h)
end

local function inColumn(sim: Sim, a: any, h: Hero): boolean
	local up = h.y - sim.y
	return flat(sim, h) <= a.r and up >= a.lo and up <= a.hi
end

local function circleBox(x: number, z: number, r: number, b: any): boolean
	local dx = math.max(math.abs(x - b.x) - b.sx / 2, 0)
	local dz = math.max(math.abs(z - b.z) - b.sz / 2, 0)
	return dx * dx + dz * dz < r * r
end

local function bodyR(sim: Sim): number
	return sim.cfg.bodyR or 12
end

-- Is there room for its body at (x, z)? (no standing building in the way)
function BossSim.clearAt(sim: Sim, x: number, z: number, r: number): boolean
	local f = sim.blocks
	if not f then
		return true
	end
	for _, b in f(x, z, r) do
		if circleBox(x, z, r, b) then
			return false
		end
	end
	return true
end

local function leash(sim: Sim, x: number, z: number): (number, number)
	local hx, hz = x - sim.homeX, z - sim.homeZ
	local d = math.sqrt(hx * hx + hz * hz)
	local R = sim.cfg.arenaRadius
	if d > R then
		return sim.homeX + hx / d * R, sim.homeZ + hz / d * R
	end
	return x, z
end

-- Open ground for its feet near (x, z) inside its arena: the point itself, else rings of points round it, else where
-- it stands (never back home: a leap must not lose ground)
function BossSim.openNear(sim: Sim, x: number, z: number): (number, number)
	local r = bodyR(sim)
	local px, pz = leash(sim, x, z)
	if BossSim.clearAt(sim, px, pz, r) then
		return px, pz
	end
	for ring = 1, 10 do
		local rad = ring * 18
		for k = 0, 11 do
			local a = k / 12 * math.pi * 2 + ring * 0.3
			local qx, qz = leash(sim, x + math.cos(a) * rad, z + math.sin(a) * rad)
			if BossSim.clearAt(sim, qx, qz, r) then
				return qx, qz
			end
		end
	end
	return sim.x, sim.z
end

-- (polish pass 33) does the flat segment from (ax, az) to (bx, bz) cross building box b?
local function slab(p0: number, d: number, lo: number, hi: number, t0: number, t1: number): (number, number)
	if math.abs(d) < 1e-9 then
		if p0 < lo or p0 > hi then
			return 1, 0
		end
		return t0, t1
	end
	local u0, u1 = (lo - p0) / d, (hi - p0) / d
	if u0 > u1 then
		u0, u1 = u1, u0
	end
	return math.max(t0, u0), math.min(t1, u1)
end
local function segBox(ax: number, az: number, bx: number, bz: number, b: any): boolean
	local t0, t1 = slab(ax, bx - ax, b.x - b.sx / 2, b.x + b.sx / 2, 0, 1)
	if t0 > t1 then
		return false
	end
	t0, t1 = slab(az, bz - az, b.z - b.sz / 2, b.z + b.sz / 2, t0, t1)
	return t0 <= t1
end

-- (polish pass 33) is a standing building between the strike's origin (ox, oz) and this hero, its roof over the hero's
-- head (Config.Boss.cover.head)? Not one the boss stands in (it is plowing through it). Rings, cones, lines, the pull's
-- nova and gusts from its body stop there: they hit heroes round corners and inside buildings.
function BossSim.sheltered(sim: Sim, ox: number, oz: number, h: Hero): boolean
	local f = sim.walls
	local C = sim.Config.Boss.cover
	if not f or not C then
		return false
	end
	local half = math.sqrt((h.x - ox) ^ 2 + (h.z - oz) ^ 2) / 2
	local r = bodyR(sim)
	for _, b in f((ox + h.x) / 2, (oz + h.z) / 2, half + 1) do
		if (b.top or 0) >= h.y + C.head and not circleBox(ox, oz, r, b) and segBox(ox, oz, h.x, h.z, b) then
			return true
		end
	end
	return false
end

-- (polish pass 33) the floor under a hero: the ground there (the quarry's terraces, sim.ground) or the roof of a
-- standing building it is on (sim.walls), else the boss's own ground. Rocks and floor zones reach from it.
function BossSim.floorUnder(sim: Sim, x: number, y: number, z: number): number
	local base = sim.y
	local g = (sim :: any).ground
	if g then
		base = g(x, z)
	end
	local f = sim.walls
	if f then
		for _, b in f(x, z, 1) do
			local top = b.top or 0
			if
				top > base
				and y >= top - 2
				and math.abs(x - b.x) <= b.sx / 2
				and math.abs(z - b.z) <= b.sz / 2
			then
				base = top
			end
		end
	end
	return base
end

-- The reactive attack for now (and its target hero for a gap closer), or nil for the normal rotation
local function reactive(sim: Sim, now: number, heroes: { Hero }): (any?, Hero?)
	local c = sim.cfg.counters
	if not c then
		return nil, nil
	end
	local by: { [string]: any } = {}
	for _, a in sim.cfg.attacks do
		if a.react and table.find(a.phases, sim.phase) and BossSim.attackOn(sim, a.id) then
			by[a.react] = a
		end
	end
	if sim.stuck and by.kite and by.kite.leap then
		return by.kite, nil -- the last-resort unstick
	end
	if sim.lastReact then
		return nil, nil
	end
	local function ready(a: any): boolean
		return a ~= nil and now >= (sim.cool[a.id] or 0)
	end
	-- somebody has hung on it for a while: it shakes them off, or vents steam where they hang
	if (sim.climbFor or 0) >= (c.climbAfter or 3) then
		if ready(by.climb) then
			return by.climb, nil
		elseif ready(by.vent) then
			return by.vent, nil
		end
	end
	if ready(by.kite) then
		local best, bt = nil, c.kiteAfter
		local reach = if by.kite.leap then (by.kite.up or 12) + sim.alt else math.huge -- a leap's slam can't reach a high flier
		for _, h in heroes do
			local f = sim.far[h.id] or 0
			-- (polish pass 33) only a hero fighting it from afar: it leapt onto a hero doing an incident 400 studs off
			if h.alive and h.fights ~= false and f >= bt and h.y - sim.y <= reach then
				best, bt = h, f
			end
		end
		if best then
			return by.kite, best
		end
	end
	if ready(by.hover) then
		for _, h in heroes do
			-- a hero a lift just carried up (bosses-3) is fighting, not hovering out of reach: it never draws the swat
			if h.alive and not h.climb and inColumn(sim, by.hover, h) and now >= (sim.liftAt[h.id] or 0) then
				return by.hover, nil
			end
		end
	end
	if ready(by.air) then
		for _, h in heroes do
			if
				h.alive
				and not h.climb
				and h.fights ~= false
				and BossSim.isAir(sim, h)
				and flat(sim, h) <= 300
			then
				return by.air, nil
			end
		end
	end
	return nil, nil
end

-- The hero its hand goes for: the nearest one fighting it inside its reach, not one hanging on it
function BossSim.grabMark(sim: Sim, heroes: { Hero }, a: any): Hero?
	local best, bestD = nil, a.reach or 60
	for _, h in heroes do
		if h.alive and not h.climb and h.fights ~= false and h.y - sim.y <= (a.high or 50) then
			local d = flat(sim, h)
			if d <= bestD then
				best, bestD = h, d
			end
		end
	end
	return best
end

-- Is anybody fighting it up in the air? (an attack only fliers feel is not spent on a crowd on the ground)
function BossSim.anyAir(sim: Sim, heroes: { Hero }): boolean
	for _, h in heroes do
		if h.alive and not h.climb and h.y - sim.y > 14 and flat(sim, h) <= 300 then
			return true
		end
	end
	return false
end

local function gapOf(sim: Sim): number
	local c = sim.cfg.counters
	return sim.cfg.gap[sim.phase] * (if sim.enraged and c then c.enrage.gap else 1)
end

local function startReactive(sim: Sim, atk: any, target: Hero?, now: number, heroes: { Hero })
	sim.lastReact = true
	sim.cool[atk.id] = now + (atk.cooldown or 8)
	local p = pending(sim, atk, now, "boss")
	if atk.react == "vent" then
		for _, h in heroes do
			if h.alive and h.climb and #p.shots < atk.count then
				table.insert(p.shots, { h.x, h.y, h.z, h.id })
			end
		end
	elseif atk.shape == "homing" then
		sim.homingTurn = (sim.homingTurn or 0) + atk.count -- (polish pass 5: the next volley starts further along)
		for _, h in BossSim.rotated(heroes, sim.homingTurn - atk.count) do
			if #p.shots >= atk.count then
				break
			end
			if
				h.alive
				and not h.climb
				and h.fights ~= false
				and BossSim.isAir(sim, h)
				and flat(sim, h) <= 300
			then
				table.insert(p.shots, { h.x, h.y, h.z, h.id })
			end
		end
	elseif atk.shape == "tether" and target then
		table.insert(p.shots, { target.x, target.y, target.z, target.id })
	elseif atk.leap then
		local tx, tz = sim.homeX, sim.homeZ
		if target then
			tx, tz = target.x, target.z
		elseif sim.route then
			-- on the march it jumps on down its path, never back
			local pt = sim.route[math.min((sim.routeAt or 1) + 1, #sim.route)]
			tx, tz = pt[1], pt[2]
		else
			local crowd = near(sim, heroes, sim.cfg.arenaRadius + 250)
			if #crowd > 0 then
				tx, tz = 0, 0
				for _, h in crowd do
					tx += h.x
					tz += h.z
				end
				tx /= #crowd
				tz /= #crowd
			end
		end
		if atk.leapR then
			-- a boss that belongs to its pit, its water or its tower never leaps further than that from where it came in
			local hx, hz = tx - sim.homeX, tz - sim.homeZ
			local hd = math.sqrt(hx * hx + hz * hz)
			if hd > atk.leapR then
				tx, tz = sim.homeX + hx / hd * atk.leapR, sim.homeZ + hz / hd * atk.leapR
			end
			for _, c in sim.cover do
				local cx, cz = tx - c[1], tz - c[2]
				local cd = math.sqrt(cx * cx + cz * cz)
				local clear = c[3] + bodyR(sim)
				if cd < clear then
					if cd < 0.1 then
						cx, cz, cd = 1, 0, 1
					end
					tx, tz = c[1] + cx / cd * clear, c[2] + cz / cd * clear
				end
			end
		end
		p.x, p.z = BossSim.openNear(sim, tx, tz)
		if sim.walls and not sim.cfg.smash then
			-- never through a tower on its way there: it comes down where it is instead
			local mx, mz = (sim.x + p.x) / 2, (sim.z + p.z) / 2
			local half = math.sqrt((p.x - sim.x) ^ 2 + (p.z - sim.z) ^ 2) / 2
			for _, b in sim.walls(mx, mz, half + 1) do
				if
					(b.top or 0) - sim.y > sim.alt + sim.cfg.height
					and segBox(sim.x, sim.z, p.x, p.z, b)
					and not circleBox(sim.x, sim.z, 1, b)
				then
					p.x, p.z = sim.x, sim.z
					break
				end
			end
		end
		sim.stuck = false
		sim.stuckFor = 0
	end
	if target then
		sim.far[target.id] = 0
	end
	addPending(sim, p, atk.warn)
	sim.nextAttack = now + atk.warn + gapOf(sim)
end

local function startAttack(sim: Sim, now: number, heroes: { Hero })
	local ratk, target = reactive(sim, now, heroes)
	if ratk then
		startReactive(sim, ratk, target, now, heroes)
		return
	end
	sim.lastReact = false
	local list, hazards = {}, {}
	for _, a in sim.cfg.attacks do
		if
			table.find(a.phases, sim.phase)
			and not a.react
			and BossSim.attackOn(sim, a.id)
			and not (a.atZones and #sim.zones == 0)
			and not (a.air and not BossSim.anyAir(sim, heroes))
			and not (a.shape == "grab" and not BossSim.grabMark(sim, heroes, a))
		then
			table.insert(if a.hazard then hazards else list, a)
		end
	end
	sim.cycle += 1
	if #list == 0 then
		list = hazards
	end
	local atk = if #hazards > 0 and sim.cycle % 2 == 0
		then hazards[(sim.cycle // 2 - 1) % #hazards + 1]
		else list[(sim.cycle // 2) % #list + 1]
	if atk.leap then
		-- a leap in its rotation: onto the heroes fighting it, in open ground
		local by = marks(sim, heroes, 300)
		startReactive(sim, atk, by[(sim.cycle - 1) % math.max(1, #by) + 1], now, heroes)
		sim.lastReact = false
		return
	end
	local p = pending(sim, atk, now, "boss")
	if atk.shape == "grab" then
		local h = BossSim.grabMark(sim, heroes, atk) :: Hero
		table.insert(p.shots, { h.x, h.y, h.z, h.id })
	end
	local targets = BossSim.rotated(marks(sim, heroes, 300), sim.cycle * math.max(1, atk.count or 1))
	if atk.atZones then
		-- the pools already lying there (Doctor Drizzle's puddles go live)
		for _, zn in sim.zones do
			for _, pt in zn.points do
				if #p.points < atk.count then
					table.insert(p.points, { pt[1], pt[2] })
				end
			end
		end
	elseif atk.shape == "circles" or atk.shape == "zone" then
		for i = 1, atk.count do
			local h = targets[((i - 1) % math.max(1, #targets)) + 1]
			local bx, bz = if h then h.x else sim.x, if h then h.z else sim.z
			local spread = if i <= #targets then 0 else 24
			table.insert(
				p.points,
				{ bx + sim.rng:range(-spread, spread), bz + sim.rng:range(-spread, spread) }
			)
			-- (polish pass 33) aimed at a hero up on a roof or a terrace: it lands (and is drawn) on that floor
			local fy = sim.y
			if h and spread == 0 and h.y - sim.y > 12 and (atk.shape == "circles" or (atk.lo or 0) <= 0) then
				fy = BossSim.floorUnder(sim, h.x, h.y, h.z)
			end
			if fy > sim.y + 1 or p.floors then
				local fl = p.floors or table.create(i - 1, sim.y)
				fl[i] = fy
				p.floors = fl
			end
		end
	elseif atk.shape == "lines" then
		for i = 1, atk.count do
			local h = targets[((i - 1) % math.max(1, #targets)) + 1]
			local dx, dz
			if h then
				dx, dz = h.x - sim.x, h.z - sim.z
			else
				local a = sim.yaw + (i - 1) * 0.6
				dx, dz = -math.sin(a), -math.cos(a)
			end
			local l = math.sqrt(dx * dx + dz * dz)
			if l < 1e-3 then
				dx, dz, l = 0, -1, 1
			end
			table.insert(p.points, { dx / l, dz / l })
		end
	end
	local sw = atk.sweep
	if sw and #p.points > 0 then
		-- a sweep: lane after lane, from one step beside the hero across them and on, each `gap` s after the last
		local d = p.points[1]
		local side = if sim.cycle % 4 < 2 then 1 else -1
		local struck = {}
		for i = 1, sw.n do
			local a = math.rad(sw.step) * (i - 1 - (sw.lead or 1)) * side
			local c, s = math.cos(a), math.sin(a)
			local lane = table.clone(p)
			lane.points = { { d[1] * c - d[2] * s, d[1] * s + d[2] * c } }
			lane.shots = {}
			lane.resolveAt = p.resolveAt + (i - 1) * sw.gap
			lane.last = i == sw.n
			lane.struck = struck
			addPending(sim, lane, atk.warn + (i - 1) * sw.gap)
		end
		sim.nextAttack = now + atk.warn + (sw.n - 1) * sw.gap + gapOf(sim)
		return
	end
	addPending(sim, p, atk.warn)
	sim.nextAttack = now + atk.warn + gapOf(sim)
end

-- Is a pillar between the boss and this hero? (a circle crossing the segment, before the hero)
local function covered(sim: Sim, p: Pending, h: Hero): boolean
	local ax, az = p.x, p.z
	local bx, bz = h.x - ax, h.z - az
	local len2 = bx * bx + bz * bz
	if len2 < 1 then
		return false
	end
	for _, c in sim.cover do
		local t = math.clamp(((c[1] - ax) * bx + (c[2] - az) * bz) / len2, 0, 1)
		if t < 1 then
			local px, pz = ax + bx * t, az + bz * t
			if (c[1] - px) ^ 2 + (c[2] - pz) ^ 2 <= c[3] * c[3] then
				return true
			end
		end
	end
	return false
end

local function hitTest(sim: Sim, p: Pending, h: Hero): boolean
	if BossSim.outOfReach(sim, h) then
		return false
	end
	if h.climb and p.shape ~= "homing" and p.shape ~= "shake" then
		return false -- on its body: its fists, stomps and beams pass them by
	end
	if p.shape == "shake" then
		return false -- (BossSim.shakeStep)
	end
	local dx, dz = h.x - p.x, h.z - p.z
	local up = h.y - p.y
	if p.shape == "column" then
		return dx * dx + dz * dz <= p.r * p.r and up >= p.lo and up <= p.hi
	elseif p.shape == "homing" or p.shape == "tether" or p.shape == "grab" then
		for _, pt in p.points do
			if (h.x - pt[1]) ^ 2 + (h.y - pt[2]) ^ 2 + (h.z - pt[3]) ^ 2 <= p.r * p.r then
				return true
			end
		end
		return false
	elseif p.shape == "ring" then
		if up > p.up then
			return false
		end
	elseif p.shape == "circles" then
		-- (polish pass 33) a rock or shell's 12 studs count from the floor under the hero (a roof, a terrace): a hero on
		-- a roof or the quarry's top terrace was out of every ground circle's reach
		local lim = if p.tall then p.alt + BossSim.heightOf(sim) + 40 else 12
		if up > lim and (p.tall or h.y - BossSim.floorUnder(sim, h.x, h.y, h.z) > lim) then
			return false
		end
	elseif p.shape == "gust" then
		local d = math.sqrt(dx * dx + dz * dz)
		if d > p.r or up < p.lo or up > p.hi then
			return false
		end
		if d < 4 then
			return true
		end
		local fx, fz = -math.sin(p.yaw), -math.cos(p.yaw)
		return (fx * dx + fz * dz) / d >= math.cos(math.rad(p.arc / 2))
	elseif p.shape == "zone" or p.shape == "wave" then
		return false -- a zone hurts on its ticks (zoneTicks) and a wave as its crest passes (waveStep), not when it lands
	elseif up > (if p.low then p.up else BossSim.heightOf(sim) + p.alt) then
		return false
	end
	if p.shape == "ring" then
		return dx * dx + dz * dz <= p.r * p.r
	elseif p.shape == "pull" then
		return dx * dx + dz * dz <= p.nova * p.nova
	elseif p.shape == "cone" then
		local d = math.sqrt(dx * dx + dz * dz)
		if d > p.r then
			return false
		end
		if d < 4 then
			return true
		end
		local fx, fz = -math.sin(p.yaw), -math.cos(p.yaw)
		return (fx * dx + fz * dz) / d >= math.cos(math.rad(p.arc / 2))
	elseif p.shape == "circles" then
		for _, pt in p.points do
			if (h.x - pt[1]) ^ 2 + (h.z - pt[2]) ^ 2 <= p.r * p.r then
				return true
			end
		end
		return false
	elseif p.shape == "lines" then
		for _, dir in p.points do
			local along = dx * dir[1] + dz * dir[2]
			local side = math.abs(dx * dir[2] - dz * dir[1])
			if
				along >= 0
				and along <= p.length
				and side <= p.width / 2
				and not (p.cover and covered(sim, p, h))
			then
				return true
			end
		end
		return false
	end
	return false
end

-- Where each homing shot or tether ends up: it follows its target's move by `track`, at most maxTrack studs, so a
-- hero who keeps moving gets clear and one who hovers still is hit
local function homeIn(p: Pending, heroes: { Hero })
	local out = {}
	for _, s in p.shots do
		local x, y, z = s[1], s[2], s[3]
		for _, h in heroes do
			if h.id == s[4] and h.alive then
				local dx, dy, dz = h.x - x, h.y - y, h.z - z
				local d = math.sqrt(dx * dx + dy * dy + dz * dz)
				if d > 1e-3 then
					local m = math.min(d * p.track, p.maxTrack)
					x, y, z = x + dx / d * m, y + dy / d * m, z + dz / d * m
				end
				break
			end
		end
		table.insert(out, { x, y, z })
	end
	p.points = out
end

-- (polish pass 33) the strikes from its body that a building in the way stops (BossSim.sheltered)
local COVERS = { ring = true, cone = true, lines = true, pull = true, gust = true }

local function resolve(sim: Sim, p: Pending, heroes: { Hero })
	local hits = {}
	local c = sim.cfg.counters
	local dmg = heroDamage(sim, p.coeff) * (if sim.enraged and c then c.enrage.dmg else 1)
	if p.shape == "homing" or p.shape == "tether" or p.shape == "grab" then
		homeIn(p, heroes)
	end
	if p.shape == "shake" then
		sim.shakeUntil, sim.shakeNext = p.resolveAt + math.max(p.dur, 0.1), p.resolveAt
	end
	if p.leap then
		sim.x, sim.z = p.x, p.z -- it lands
	end
	local walled = COVERS[p.shape] and p.src == "boss" and not p.cut
	for _, h in heroes do
		if
			h.alive
			and not (p.struck and p.struck[h.id])
			and hitTest(sim, p, h)
			and not (walled and BossSim.sheltered(sim, p.x, p.z, h))
		then
			if p.struck then
				p.struck[h.id] = true
			end
			table.insert(hits, { h.id, BossSim.batter(sim, h.id, dmg, p.resolveAt) })
			if p.shape == "grab" then
				break -- one hand, one hero
			end
		end
	end
	local ev: { [string]: any } =
		{ k = "strike", a = p.a, shape = p.shape, src = p.src, x = p.x, y = p.y, z = p.z, hits = hits }
	-- its signature move spent it: an opening (Config.Boss.opening; nate 2026-11-22)
	local O = sim.Config.Boss.opening
	if O and O.attacks[p.a] and p.src == "boss" and sim.state == "fight" and p.last ~= false then
		local at = p.resolveAt
		sim.openUntil = at + O.time
		sim.nextAttack = math.max(sim.nextAttack, sim.openUntil + 0.3)
		local keep = sim.nextLower -- a hovering boss comes down for it, its own low timer untouched
		BossSim.lower(sim, at, O.time)
		sim.nextLower = keep
		ev.open = O.time
	end
	local row = BossSim.attackRow(sim, p.a) or {}
	if row.toss and #hits > 0 then
		ev.toss = row.toss -- the hero in its hand is thrown across the city (BossService)
	end
	if p.cut then
		ev.cut = true
	end
	if p.low then
		ev.low = p.up
	end
	if row.wave and p.src == "boss" then
		-- the ground rolls: a wave runs out from where it hit (jump it or fly over it)
		local W = row.wave
		table.insert(sim.waves, {
			a = p.a,
			x = p.x,
			y = p.y,
			z = p.z,
			t0 = p.resolveAt,
			from = W.from or p.r,
			r = W.r,
			speed = W.speed,
			width = W.width,
			up = W.up,
			coeff = W.coeff,
			push = W.push or 0,
			hit = {},
		})
		ev.wave = { r = W.r, speed = W.speed, from = W.from or p.r, width = W.width, up = W.up }
	end
	if row.lower then
		BossSim.lower(sim, p.resolveAt, row.lower) -- it dropped out of the sky: it stays down there a while
	end
	if p.struct then
		ev.struct = p.r
	end
	if p.yank > 0 then
		ev.yank = p.yank
	end
	if p.drop > 0 then
		ev.drop = p.drop
	end
	if p.leap then
		ev.leap = true
	end
	if p.push > 0 then
		ev.push = p.push
	end
	if p.crater > 0 then
		ev.crater = p.crater
	end
	if p.tall then
		ev.tall = true
	end
	if p.shape == "zone" then
		-- it lingers: storm clouds in the sky, lava on the floor (ticks from now, BossSim.step)
		local now = p.resolveAt
		table.insert(sim.zones, {
			a = p.a,
			points = p.points,
			r = p.r,
			lo = p.lo,
			hi = p.hi,
			untilT = now + p.dur,
			nextTick = now,
			tick = p.tick,
			coeff = p.coeff,
			slow = (BossSim.attackRow(sim, p.a) or {}).slow,
			drift = row.drift,
			nextSay = now,
		})
		ev.drift = row.drift
		ev.dur = p.dur
		ev.lo, ev.hi = p.lo, p.hi
	elseif p.shape == "wave" then
		-- Doctor Drizzle's flood wave starts rolling out from under it (hits from waveStep as the crest passes)
		table.insert(sim.waves, {
			a = p.a,
			x = p.x,
			y = p.y,
			z = p.z,
			t0 = p.resolveAt,
			from = p.from,
			r = p.r,
			speed = math.max(p.speed, 1),
			width = p.width,
			up = p.up,
			coeff = p.coeff,
			push = p.push,
			hit = {},
		})
		ev.r, ev.speed, ev.from, ev.width, ev.up = p.r, p.speed, p.from, p.width, p.up
	end
	if p.alt ~= 0 then
		ev.alt = p.alt
	end
	if
		p.shape == "circles"
		or p.shape == "homing"
		or p.shape == "tether"
		or p.shape == "zone"
		or p.shape == "grab"
	then
		ev.points = p.points
		ev.r = p.r
		ev.floors = p.floors
	elseif p.shape == "lines" then
		-- (destroy-all: the city wrecks along each line, ImpactRules.bossWreck)
		ev.points, ev.length, ev.width, ev.r = p.points, p.length, p.width, p.r
	elseif p.shape == "cone" then
		ev.yaw, ev.arc, ev.r = p.yaw, p.arc, p.r
	elseif p.shape == "column" then
		ev.lo, ev.r = p.lo, p.r
	elseif p.shape == "pull" then
		ev.r = p.nova
	else
		ev.r = p.r
	end
	table.insert(sim.events, ev)
end

-- Take a walking step to (nx, nz) among the buildings: a building in its footprint slows it and is smashed (a smash
-- event every `smash.every` seconds a building, BuildingService blasts it within the collapse caps); a pinned one
-- (a beacon host, a side quest roof) never breaks, so it pushes the boss out and it slides along it instead.
function BossSim.walk(sim: Sim, now: number, nx: number, nz: number)
	local f = sim.blocks
	local sm = sim.cfg.smash
	if not f or not sm then
		sim.x, sim.z = nx, nz
		return
	end
	local r = bodyR(sim)
	local list = f(nx, nz, r + sm.reach)
	local plow = false
	for _, b in list do
		if not b.pinned and circleBox(nx, nz, r + sm.reach, b) then
			plow = true
		end
	end
	if plow then
		nx, nz = sim.x + (nx - sim.x) * sm.slow, sim.z + (nz - sim.z) * sm.slow
	end
	-- pinned buildings push it out (twice, for corners between two of them)
	for _ = 1, 2 do
		for _, b in list do
			if b.pinned and circleBox(nx, nz, r, b) then
				local hx, hz = b.sx / 2, b.sz / 2
				local qx, qz = math.clamp(nx, b.x - hx, b.x + hx), math.clamp(nz, b.z - hz, b.z + hz)
				local ddx, ddz = nx - qx, nz - qz
				local d = math.sqrt(ddx * ddx + ddz * ddz)
				if d > 1e-3 then
					nx, nz = qx + ddx / d * r, qz + ddz / d * r
				else
					-- inside it: out through the nearest face
					local ex, ez = hx - math.abs(nx - b.x), hz - math.abs(nz - b.z)
					if ex < ez then
						nx = b.x + (if nx >= b.x then 1 else -1) * (hx + r)
					else
						nz = b.z + (if nz >= b.z then 1 else -1) * (hz + r)
					end
				end
			end
		end
	end
	sim.x, sim.z = nx, nz
	for _, b in list do
		if
			not b.pinned
			and circleBox(nx, nz, r + sm.reach, b)
			and now - (sim.smashAt[b.id] or -math.huge) >= sm.every
		then
			sim.smashAt[b.id] = now
			local hx, hz = b.sx / 2, b.sz / 2
			table.insert(sim.events, {
				k = "smash",
				id = b.id,
				x = math.clamp(nx, b.x - hx, b.x + hx),
				y = sim.y + sm.at,
				z = math.clamp(nz, b.z - hz, b.z + hz),
				r = r,
				dmg = sm.dmg,
			})
		end
	end
end

function BossSim.step(sim: Sim, now: number, heroes: { Hero })
	local dt = math.clamp(now - sim.lastStep, 0, 0.5)
	sim.lastStep = now
	if sim.state == "landing" then
		if now >= sim.fightAt then
			sim.state = "fight"
			table.insert(sim.events, { k = "fight" })
		end
		return
	end
	if sim.state == "core" then
		coreStep(sim, now, heroes)
		return
	end
	if sim.state ~= "fight" then
		return
	end
	-- somebody hanging on it: how long (its shake and its vents)
	local hanging = false
	for _, h in heroes do
		hanging = hanging or (h.alive and h.climb == true)
	end
	sim.climbFor = if hanging then (sim.climbFor or 0) + dt else math.max(0, (sim.climbFor or 0) - dt * 2)
	-- move toward the crowd and face it (through buildings: walk() smashes them, pinned ones push it round)
	local crowd = near(sim, heroes, sim.cfg.arenaRadius + 250)
	if now >= sim.endsAt and not BossSim.overtime(sim, now, #crowd) then
		sim.state = "retreat"
		sim.pending = {}
		table.insert(sim.events, { k = "retreat" })
		return
	end
	if sim.route then
		BossSim.march(sim, now, dt, pick(crowd))
		if sim.state ~= "fight" then
			return
		end
	elseif #crowd > 0 then
		-- (polish pass 33) it walks and turns toward the heroes fighting it (everyone near while nobody is)
		local by = pick(crowd)
		local cx, cz = 0, 0
		for _, h in by do
			cx += h.x
			cz += h.z
		end
		cx /= #by
		cz /= #by
		-- it walks unless it is winding up its own attack (the cannons' shells never hold it up); a crowd far away
		-- makes it charge (chase.mult x speed past chase.beyond studs)
		local winding = false
		for _, p in sim.pending do
			winding = winding or p.src == "boss"
		end
		local broken = sim.breakUntil ~= nil and now < sim.breakUntil
		-- (polish pass 4) it stands its phase break out (no turn, no step)
		if not broken then
			turnToward(sim, cx, cz, dt)
		end
		local spent = (sim.openUntil ~= nil and now < sim.openUntil) or broken
		if sim.cfg.speed > 0 and not winding and not spent then
			local dx, dz = cx - sim.x, cz - sim.z
			local d = math.sqrt(dx * dx + dz * dz)
			if d > 40 then
				local ch = sim.cfg.chase
				local own = if sim.crawling and sim.cfg.crawl then sim.cfg.crawl.speed else sim.cfg.speed
				local speed = own * (if ch and d > ch.beyond then ch.mult else 1)
				local stepLen = math.min(d - 40, speed * dt)
				local nx, nz = leash(sim, sim.x + dx / d * stepLen, sim.z + dz / d * stepLen)
				local want = math.sqrt((nx - sim.x) ^ 2 + (nz - sim.z) ^ 2)
				local ox, oz = sim.x, sim.z
				BossSim.walk(sim, now, nx, nz)
				local u = sim.cfg.unstick
				if u and want > 0.05 then
					-- progress toward the crowd, not just movement: sliding to and fro along a pinned wall is stuck too
					local before = math.sqrt((cx - ox) ^ 2 + (cz - oz) ^ 2)
					local after = math.sqrt((cx - sim.x) ^ 2 + (cz - sim.z) ^ 2)
					if before - after < want * 0.25 then
						sim.stuckFor += dt
					else
						sim.stuckFor = math.max(0, sim.stuckFor - dt * 2)
					end
					if sim.stuckFor >= u.after and not sim.stuck then
						sim.stuck = true
						sim.nextAttack = math.min(sim.nextAttack, now)
					end
				end
			end
		end
	end
	-- who is close, who keeps away (the gap closers' clock), and the enrage when nobody comes close
	local c = sim.cfg.counters
	if c then
		local anyClose = #crowd == 0
		for _, h in crowd do
			if BossSim.isClose(sim, h) then
				anyClose = true
				sim.far[h.id] = 0
			elseif flat(sim, h) > c.kiteRange or h.y - sim.y - sim.alt > BossSim.heightOf(sim) + 15 then
				sim.far[h.id] = (sim.far[h.id] or 0) + dt
			end
		end
		if anyClose then
			sim.closeAt = now
		end
		local want = now - sim.closeAt >= c.enrage.after
		if want ~= sim.enraged then
			sim.enraged = want
			table.insert(sim.events, { k = "enrage", on = want })
		end
	end
	-- generators heal; cannons shell
	local o = sim.cfg.objectives
	for _, ob in sim.objectives do
		if ob.alive then
			-- (polish pass 20) only while someone is fighting it: a wiped or Downed crowd came back to a boss its
			-- generators had healed up to 1.2% a second (most of a phase in a minute)
			local own = o.list[ob.idx]
			if o.heal and own.heal ~= false and #crowd > 0 then
				sim.hp = math.min(sim.maxHp, sim.hp + sim.maxHp * o.heal * dt)
			end
			if
				o.fire
				and own.fire ~= false
				and now >= ob.nextFire
				and not (sim.breakUntil and now < sim.breakUntil)
			then
				ob.nextFire = now + o.fire.every
				local targets = marks(sim, heroes, 300)
				if #targets > 0 then
					local h = targets[sim.rng:int(1, #targets)]
					local x, _, z = BossSim.objectivePos(sim, ob)
					local p = pending(sim, {
						id = "Cannon",
						shape = "circles",
						r = o.fire.r,
						warn = o.fire.warn,
						coeff = o.fire.coeff,
						tall = o.fire.tall,
					}, now, "cannon")
					p.x, p.y, p.z = x, sim.y, z
					p.points = { { h.x, h.z } }
					if h.y - sim.y > 12 then
						local fy = BossSim.floorUnder(sim, h.x, h.y, h.z)
						if fy > sim.y + 1 then
							p.floors = { fy } -- (polish pass 33) a shell at a hero on a roof lands on that roof
						end
					end
					addPending(sim, p, o.fire.warn)
				end
			end
		end
	end
	BossSim.hoverStep(sim, now, dt)
	BossSim.settle(sim, dt)
	BossSim.zoneTicks(sim, now, heroes)
	BossSim.waveStep(sim, now, heroes)
	BossSim.shakeStep(sim, now, heroes)
	BossSim.liftStep(sim, now, heroes)
	BossSim.guardStep(sim, now)
	if now >= sim.nextAttack then
		startAttack(sim, now, heroes)
	end
	for i = #sim.pending, 1, -1 do
		local p = sim.pending[i]
		if now >= p.resolveAt then
			table.remove(sim.pending, i)
			resolve(sim, p, heroes)
		end
	end
end

-- The march (sim.route): it walks its path through the city whatever the crowd does, smashing what is in the way, stops
-- only to swing, turns to the heroes fighting it as it winds up, and wins at the path's end (breach). A leap or a push
-- off its path never costs it ground: it goes on to the next point it has not passed.
function BossSim.march(sim: Sim, now: number, dt: number, crowd: { Hero })
	local route, M = sim.route :: { { number } }, sim.cfg.march
	local i = sim.routeAt or 1
	-- past this point already (nearer the next one than the point is)? on to the next
	while i < #route do
		local a, b = route[i], route[i + 1]
		local lx, lz = b[1] - a[1], b[2] - a[2]
		local len2 = lx * lx + lz * lz
		local along = if len2 > 1 then ((sim.x - a[1]) * lx + (sim.z - a[2]) * lz) / len2 else 1
		if along >= 0 or (sim.x - a[1]) ^ 2 + (sim.z - a[2]) ^ 2 < M.near * M.near then
			i += 1
		else
			break
		end
	end
	sim.routeAt = i
	local pt = route[i]
	local dx, dz = pt[1] - sim.x, pt[2] - sim.z
	local d = math.sqrt(dx * dx + dz * dz)
	local left = d
	for k = i, #route - 1 do
		left += math.sqrt((route[k + 1][1] - route[k][1]) ^ 2 + (route[k + 1][2] - route[k][2]) ^ 2)
	end
	sim.marchLeft = left
	if left <= M.near then
		sim.state = "retreat"
		sim.pending = {}
		table.insert(sim.events, { k = "breach", x = pt[1], z = pt[2] })
		return
	end
	local winding = false
	for _, p in sim.pending do
		winding = winding or p.src == "boss"
	end
	local broken = sim.breakUntil ~= nil and now < sim.breakUntil
	local spent = (sim.openUntil ~= nil and now < sim.openUntil) or broken
	if broken then
		return
	end
	-- it looks where it goes, and at the crowd just before and while it swings
	local tx, tz = pt[1], pt[2]
	if #crowd > 0 and (winding or now >= sim.nextAttack - M.face) then
		tx, tz = 0, 0
		for _, h in crowd do
			tx += h.x / #crowd
			tz += h.z / #crowd
		end
	end
	if not winding then
		turnToward(sim, tx, tz, dt)
	end
	if winding or spent or d < 1e-3 then
		return
	end
	local step = math.min(d, (sim.marchSpeed or M.speed[1]) * M.pace[sim.phase] * dt)
	local ox, oz = sim.x, sim.z
	BossSim.walk(sim, now, sim.x + dx / d * step, sim.z + dz / d * step)
	sim.homeX, sim.homeZ = sim.x, sim.z
	local got = d - math.sqrt((pt[1] - sim.x) ^ 2 + (pt[2] - sim.z) ^ 2)
	if got < step * 0.25 then
		sim.stuckFor += dt
	else
		sim.stuckFor = math.max(0, sim.stuckFor - dt * 2)
	end
	local u = sim.cfg.unstick
	if u and sim.stuckFor >= u.after then
		if sim.crawling then
			-- on one arm it cannot leap: it drags itself on to the next point
			sim.routeAt = math.min(i + 1, #route)
			sim.stuckFor = 0
			if sim.routeAt == i then
				sim.x, sim.z = ox + dx / d * step, oz + dz / d * step
			end
		elseif not sim.stuck then
			sim.stuck = true
			sim.nextAttack = math.min(sim.nextAttack, now)
		end
	end
end

-- Its shake while it lasts: every beat, whoever hangs on it without holding on tight is flung off (BossService)
function BossSim.shakeStep(sim: Sim, now: number, heroes: { Hero })
	if not sim.shakeUntil or not sim.shakeNext or now < sim.shakeNext then
		return
	end
	if now > sim.shakeUntil then
		sim.shakeUntil, sim.shakeNext = nil, nil
		return
	end
	sim.shakeNext = now + 0.4
	local row = nil
	for _, a in sim.cfg.attacks do
		if a.shape == "shake" then
			row = a
		end
	end
	local hits = {}
	for _, h in heroes do
		if h.alive and h.climb and not h.grip then
			table.insert(hits, { h.id, heroDamage(sim, if row then row.coeff else 0.4) })
		end
	end
	if #hits > 0 then
		table.insert(sim.events, { k = "shaken", hits = hits })
	end
end

-- (polish pass 5; pass 4's leftover) a walking boss on ground that is not flat keeps its feet on it: BossService gives
-- the sim `ground(x, z)` for a boss whose config has followGround (the Quarry Titan: its 220-stud leash reaches the
-- quarry's 15 to 45 stud terraces, where it used to walk on at the pit floor's height, sunk to the waist). It climbs
-- at `climb` studs a second and drops at `fall`; a leap's landing (a jump of more than `snap` studs) sets it down at
-- once.
function BossSim.settle(sim: Sim, dt: number)
	local f = (sim :: any).ground
	local G = sim.cfg.followGround
	if not f or not G then
		return
	end
	local s: any = sim
	local gy = f(sim.x, sim.z)
	local jumped = s.groundX == nil or (sim.x - s.groundX) ^ 2 + (sim.z - s.groundZ) ^ 2 > G.snap * G.snap
	s.groundX, s.groundZ = sim.x, sim.z
	if jumped then
		sim.y = gy
	else
		sim.y += math.clamp(gy - sim.y, -G.fall * dt, G.climb * dt)
	end
end

-- bosses-3: a hovering boss floats toward its high or low height (lowered on its timer, at a phase, exposed)
function BossSim.hoverStep(sim: Sim, now: number, dt: number)
	local hv = sim.cfg.hover
	if not hv then
		return
	end
	if now >= sim.nextLower then
		BossSim.lower(sim, now)
	end
	if sim.isLow and now >= sim.lowUntil then
		sim.isLow = false -- back up
		table.insert(sim.events, { k = "lower", on = false })
	end
	local goal = if sim.isLow then hv.low else hv.high
	local step = hv.rate * dt
	sim.alt += math.clamp(goal - sim.alt, -step, step)
end

-- The lingering zones hurt whoever is inside (between lo and hi above the ground) every tick
function BossSim.zoneTicks(sim: Sim, now: number, heroes: { Hero })
	local c = sim.cfg.counters
	for i = #sim.zones, 1, -1 do
		local zn = sim.zones[i]
		if now >= zn.untilT then
			table.remove(sim.zones, i)
			continue
		end
		if zn.drift and #heroes > 0 then
			-- it wanders after the nearest hero, slower than anyone runs (each pool on its own)
			local dt = math.clamp(now - (zn.movedAt or now), 0, 0.5)
			zn.movedAt = now
			for _, pt in zn.points do
				local bx, bz, bd = nil, nil, 200 * 200
				for _, h in heroes do
					local d2 = (h.x - pt[1]) ^ 2 + (h.z - pt[2]) ^ 2
					if h.alive and not h.climb and h.fights ~= false and d2 < bd then
						bx, bz, bd = h.x, h.z, d2
					end
				end
				if bx and bd > 4 then
					local d = math.sqrt(bd)
					local s = math.min(d, zn.drift * dt)
					pt[1] += (bx - pt[1]) / d * s
					pt[2] += (bz - pt[2]) / d * s
				end
			end
			if now >= (zn.nextSay or 0) then
				zn.nextSay = now + 0.4
				table.insert(sim.events, { k = "drift", a = zn.a, points = zn.points })
			end
		end
		if now >= zn.nextTick then
			zn.nextTick = now + zn.tick
			local dmg = heroDamage(sim, zn.coeff) * (if sim.enraged and c then c.enrage.dmg else 1)
			local hits = {}
			for _, h in heroes do
				local up = h.y - sim.y
				-- (polish pass 33) a floor zone (lava, a puddle: lo at or under 0) lies on the floor under the hero (a
				-- terrace, a roof), so a hero up there is not over it
				local floor = zn.lo <= 0 and up > zn.hi
				if h.alive and (floor or (up >= zn.lo and up <= zn.hi)) then
					for _, pt in zn.points do
						if (h.x - pt[1]) ^ 2 + (h.z - pt[2]) ^ 2 <= zn.r * zn.r then
							if floor then
								local fu = h.y - BossSim.floorUnder(sim, h.x, h.y, h.z)
								if fu < zn.lo or fu > zn.hi then
									break
								end
							end
							table.insert(hits, { h.id, dmg })
							break
						end
					end
				end
			end
			if #hits > 0 then
				table.insert(sim.events, { k = "tick", a = zn.a, hits = hits, slow = zn.slow })
			end
		end
	end
end

-- Doctor Drizzle's flood waves: each crest rolls out at its speed and hits every hero once as it passes them, if they
-- are below its top (a jump, a leap or a flight clears it); the hit pushes them on out (tick events with push)
function BossSim.waveStep(sim: Sim, now: number, heroes: { Hero })
	local c = sim.cfg.counters
	for i = #sim.waves, 1, -1 do
		local w = sim.waves[i]
		local front = w.from + (now - w.t0) * w.speed
		if front - w.width / 2 > w.r then
			table.remove(sim.waves, i)
		elseif now >= w.t0 then
			local dmg = heroDamage(sim, w.coeff) * (if sim.enraged and c then c.enrage.dmg else 1)
			local hits = {}
			for _, h in heroes do
				-- (under water a dive below `sim.cfg.waveDive` studs lets it roll over: the Leviathan's tide)
				local dive = sim.cfg.waveDive
				if
					h.alive
					and not h.climb
					and not w.hit[h.id]
					and h.y - w.y <= w.up
					and not (dive and h.y < w.y - dive)
				then
					local d = math.sqrt((h.x - w.x) ^ 2 + (h.z - w.z) ^ 2)
					if math.abs(d - front) <= w.width / 2 and d <= w.r then
						w.hit[h.id] = true
						table.insert(hits, { h.id, BossSim.batter(sim, h.id, dmg, now) })
					end
				end
			end
			if #hits > 0 then
				table.insert(sim.events, {
					k = "tick",
					a = w.a,
					hits = hits,
					push = if w.push > 0 then w.push else nil,
					wave = true,
				})
			end
		end
	end
end

-- The attack row of this boss by id (nil for the cannons' shells)
function BossSim.attackRow(sim: Sim, id: string): any?
	for _, a in sim.cfg.attacks do
		if a.id == id then
			return a
		end
	end
	return nil
end

-- Where a hero standing on a lift is carried to (its body's middle, a little above), or nil
function BossSim.liftTo(sim: Sim): number
	local lf = sim.cfg.lifts
	return sim.y + sim.alt + BossSim.heightOf(sim) * 0.4 + (if lf then lf.above else 0)
end

-- Pads on the roofs round a hovering boss (BossService passes the standing building boxes near it): the nearest roofs
-- between 20 studs up and its high hover height, inside its arena and at least 40 studs off its body, kept 30 apart.
-- A climber, a swinger, a wall runner or a leaper on a roof rides one up to it (bosses-3).
function BossSim.addRoofPads(sim: Sim, boxes: { any })
	local lf, hv = sim.cfg.lifts, sim.cfg.hover
	if not (lf and hv and (lf.roofs or 0) > 0) then
		return
	end
	local list = {}
	for _, b in boxes do
		local d = math.sqrt((b.x - sim.x) ^ 2 + (b.z - sim.z) ^ 2)
		local up = (b.top or 0) - sim.y
		if up >= 20 and up <= hv.high + 20 and d <= sim.cfg.arenaRadius and d >= 40 then
			table.insert(list, { b = b, d = d })
		end
	end
	table.sort(list, function(a, c)
		return a.d < c.d
	end)
	local n = 0
	for _, row in list do
		if n >= lf.roofs then
			break
		end
		local ok = true
		for _, l in sim.lifts do
			if l.kind == "pad" and (l.x - row.b.x) ^ 2 + (l.z - row.b.z) ^ 2 < 900 then
				ok = false
			end
		end
		if ok then
			table.insert(sim.lifts, { x = row.b.x, y = row.b.top, z = row.b.z, r = lf.r, kind = "pad" })
			n += 1
		end
	end
end

-- A hero on a lightning rod or a roof pad rides up to the boss (lift events; BossService knocks them up)
function BossSim.liftStep(sim: Sim, now: number, heroes: { Hero })
	local lf = sim.cfg.lifts
	if not lf or #sim.lifts == 0 then
		return
	end
	local to = BossSim.liftTo(sim)
	for _, h in heroes do
		if h.alive and now >= (sim.liftAt[h.id] or 0) and to - h.y > 20 then
			for i, l in sim.lifts do
				if (h.x - l.x) ^ 2 + (h.z - l.z) ^ 2 <= l.r * l.r and math.abs(h.y - l.y) <= 10 then
					sim.liftAt[h.id] = now + lf.every
					table.insert(sim.events, {
						k = "lift",
						id = h.id,
						lift = i,
						x = l.x,
						y = l.y,
						z = l.z,
						to = to,
						bx = sim.x,
						bz = sim.z,
					})
					break
				end
			end
		end
	end
end

-- The guard (the Swarm Queen's formations): every objective broken exposes the core and brings it down for `reform`
-- seconds; then the formations re-form at full strength
function BossSim.guardStep(sim: Sim, now: number)
	local g = sim.cfg.guard
	if not g then
		return
	end
	if not sim.exposed then
		for _, ob in sim.objectives do
			if ob.alive then
				return
			end
		end
		sim.exposed = true
		sim.exposedUntil = now + g.reform
		table.insert(sim.events, { k = "exposed", on = true, t = g.reform })
		BossSim.lower(sim, now, g.reform)
	elseif now >= sim.exposedUntil then
		sim.exposed = false
		for _, ob in sim.objectives do
			ob.alive = true
			ob.hp = ob.maxHp
		end
		table.insert(sim.events, { k = "exposed", on = false })
	end
end

function BossSim.drain(sim: Sim): { any }
	local ev = sim.events
	sim.events = {}
	return ev
end

return BossSim
