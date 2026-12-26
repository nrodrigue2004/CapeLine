--!strict
-- DuelSim: an enemy hero's fight carried out inside EnemySim (nate 2026-12-18; Shared.DuelBrain decides, numbers in
-- Config.Duel). Pure, so Lune runs it; EnemySim binds its own movement and hit helpers once (DuelSim.bind) and calls
-- DuelSim.think in place of the robot's base brain for a robot with `e.duel` (EnemyService turns it on for the hero-
-- like robots: DuelSim.attach). What it does each tick:
-- * faces its target the whole fight (like a player locked on with the duel camera) and moves by the brain's mode:
--   circling at its spacing (it flips its way round now and then, and when a wall stops it), closing in (a flier at
--   its hero's height, a ground fighter running, and from far off its suit's leap or swoop: EnemySim's gap closer),
--   backing off with a dash, holding the shore, rising after a hero in the air.
-- * acts: a combo of strikes (each with the strike tell, the device's counter cue, and a short step in so the blows
--   carry it along), a heavy strike (a breaker against a block), a shot (aim error by tier; a sighting line first for
--   a spear), an area move (a warning ring), a rush down a lane (a warning lane; a wall at its end is smashed), a drop
--   from the air onto a warning ring, and the super (a longer warning, then a lane or a ring, the biggest smash). A
--   stun cuts any of them (a hero's interrupt).
-- * blocks (front hits lose Config.Duel.block.cut while it holds it; a blocked blow opens a counter), sidesteps,
--   counters. Its super meter fills from the fight (DuelBrain.feed).
-- * destruction: area moves, rushes into walls, drops and supers send "smash" events (EnemyService: BuildingService
--   structure damage, so buildings crack, holes open and storeys fall); its blows throw heroes through walls like any
--   robot's (ImpactService). It never glitches on the wreckage (DuelSim.safe after every tick): a ground fighter inside
--   a heap hops on top or moves to the nearest open floor, falls when the floor under it goes, and one stuck behind
--   something punches the wall and goes round or over it.
-- * spar: two robots set on each other (EnemySim.spar; the capture scenes): each sees the other as its hero and its
--   hits land on the other robot.
-- * mobility (gaps129, 2026-12-19): its pick's moves (Shared.DuelMoves plans them, `du.hop` here carries one out
--   along its legs): it closes, chases, escapes, flanks, attacks from the air and gets back in after a knockback the
--   way its pick moves (a flyer's swoops and dives, a speedster's blitz, circles and wall runs, a leaper's bounds
--   onto roofs and pounds, an acrobat's flips over a hero and climbs, a swinger's swings on lines to real buildings
--   and zips to roofs), its path's travel power when the pick has no way, every move a "travel" event every device
--   draws. A hop in the air that a stun or a hit's launch cuts short ends: it falls (DuelSim.safe). It keeps inside
--   its room (Enemy.bounds) and its duel's area (opts.area).

local DuelBrain = if script then require(script.Parent.DuelBrain) else (require :: any)("./DuelBrain")
local DuelMoves = if script then require(script.Parent.DuelMoves) else (require :: any)("./DuelMoves")
local Status = if script then require(script.Parent.Status) else (require :: any)("./Status")

local DuelSim = {}

local H: any = nil -- EnemySim's helpers (DuelSim.bind)

function DuelSim.bind(helpers: any)
	H = helpers
	DuelSim._H = helpers -- (gaps129) the tests plan moves with the same helpers
end

DuelSim.SUB = { cast = 1, blockUp = 2, blockDown = 3, counter = 4, superWind = 5, super = 6, punch = 7 }

local function dist2(ax: number, az: number, bx: number, bz: number): number
	local dx, dz = ax - bx, az - bz
	return math.sqrt(dx * dx + dz * dz)
end

local function yawTo(dx: number, dz: number): number
	return math.atan2(-dx, -dz)
end

local function ev(sim: any, t: { [string]: any })
	table.insert(sim.events, t)
end

local function duelEvent(
	sim: any,
	e: any,
	sub: number,
	num: number?,
	tx: number?,
	ty: number?,
	tz: number?,
	r: number?,
	t: number?
)
	-- (2026-12-25) a cast, a super or a counter is a big one: a hero's big hit meeting it locks both up (ClashService)
	if sub == 1 or sub == DuelSim.SUB.cast or sub == DuelSim.SUB.super or sub == DuelSim.SUB.counter then
		e.duel.heavyAt = sim.now
	end
	ev(sim, {
		k = "duel",
		e = e.id,
		sub = sub,
		num = num or 0,
		x = e.x,
		y = e.y,
		z = e.z,
		tx = tx or e.x,
		ty = ty or e.y,
		tz = tz or e.z,
		r = r or 0,
		t = t or 0,
	})
end

-- Is this robot an enemy hero the brain may drive (Config.Duel.on, a hero look, not a creature)?
function DuelSim.wants(Config: any, cfg: any): boolean
	local D = Config.Duel
	if not D or not D.on or not cfg.fake then
		return false
	end
	if cfg.fake.creature or cfg.duelOff then
		return false
	end
	return true
end

export type Opts = {
	path: string?,
	pers: string?,
	mob: string?,
	seed: number?,
	tierLevel: number?,
	area: number?, -- (gaps129) it keeps within this many studs of where it starts (a rival in the open city)
}

DuelSim.KINDS = { swoop = 1, rush = 2, leap = 3, flip = 4, swing = 5, wallrun = 6, zip = 7 }

-- (gaps129) the path's travel power (Config.Abilities: travel = true) as a dash: its number and its reach
local travelRows: { [any]: { [string]: { num: number, reach: number, shape: string } | false } } = {}
local function travelOf(Config: any, path: string): { num: number, reach: number, shape: string }?
	local byCfg = travelRows[Config]
	if not byCfg then
		byCfg = {}
		travelRows[Config] = byCfg
	end
	local hit = byCfg[path]
	if hit ~= nil then
		return hit or nil
	end
	local found: any = false
	for _, row in Config.Abilities.list do
		if row.set == path and row.travel and not row.weapon and row.slot == "skill" then
			local reach = if row.shape == "dash" and row.range
				then row.range
				elseif row.shape == "ride" then (row.speed or 100) * 0.4
				else 30
			found = { num = row.num, reach = math.clamp(reach, 18, 55), shape = row.shape }
			break
		end
	end
	byCfg[path] = found
	return found or nil
end
DuelSim.travelOf = travelOf

-- Turn the brain on for robot e (opts: its path, personality, mobility pick). A ground fighter with no gap closer of
-- its own gets its mobility's (Config.Enemies.EvilTwin.twin.mobility; a leap by default).
function DuelSim.attach(sim: any, e: any, opts: Opts?)
	local C = sim.config
	local o: any = opts or {}
	local path = o.path or e.path or (e.cfg.fake and e.cfg.fake.path)
	local kit = DuelBrain.kit(C, e.cfg, path)
	-- (gaps129) its mobility pick (its own, its config's, a flyer's flight, else its path's) and that pick's kit
	local MB = C.Duel.mobility
	local pick, look = DuelMoves.pickFor(C, e.cfg, path, o.mob, e.ai == "flyer")
	if not kit.fly then
		-- (the twin's travel row for its pick: what the leash and the base brain read; gaps129: a second attach with
		-- another pick, the rival's after its spawn's, takes that pick's row, not the first one's)
		local mob = C.Enemies.EvilTwin.twin.mobility
		local row = mob[look == "swoop" and "flight" or pick] or mob.leap
		if row and row.travel and e.cfg.travel ~= row.travel then
			local cfg = table.clone(e.cfg)
			cfg.travel = row.travel
			cfg.dodge = row.dodge or cfg.dodge
			e.cfg = cfg
			kit = DuelBrain.kit(C, cfg, path)
		end
	end
	local st = DuelBrain.new(C, kit, o.tierLevel or e.level, o.pers, e.id * 7919 + (o.seed or 0), sim.now)
	if MB and MB.on then
		st.mob = DuelMoves.kit(C, pick, look, e.ai == "flyer")
	end
	e.duel = {
		st = st,
		pick = pick,
		travel = if path then travelOf(C, path) else nil,
		hop = nil,
		areaR = o.area,
		areaX = e.x,
		areaZ = e.z,
		hvx = 0,
		hvz = 0,
		act = nil,
		mode = "strafe",
		foe = nil,
		blockUntil = 0,
		moveX = e.x,
		moveZ = e.z,
		moveAt = sim.now,
		goodX = e.x,
		goodY = e.y,
		goodZ = e.z,
		detour = nil,
		punchAt = 0,
		falling = false,
	}
end

function DuelSim.detach(e: any)
	e.duel = nil
end

---------------------------------------------------------------------------
-- spar: two robots on each other
---------------------------------------------------------------------------

-- The other robot as a hero view (nil once it is gone)
local function foeView(sim: any, e: any): any?
	local du = e.duel
	local f = du.foe and sim.byId[du.foe]
	if not f or not f.alive then
		du.foe = nil
		return nil
	end
	local v = du.foeView
	if not v then
		v = { foe = true }
		du.foeView = v
	end
	v.id = sim.config.Duel.spar.base + f.id
	v.robot = f.id
	v.x, v.y, v.z = f.x, f.y, f.z
	v.alive = true
	v.hp = f.health / math.max(1, f.maxHealth)
	v.atk = if f.duel and f.duel.act then f.duel.act.t0 else nil
	v.blk = f.duel ~= nil and f.duel.blockUntil > sim.now
	return v
end
DuelSim.foeView = foeView

function DuelSim.spar(sim: any, a: any, b: any)
	if not a.duel then
		DuelSim.attach(sim, a)
	end
	if not b.duel then
		DuelSim.attach(sim, b)
	end
	a.duel.foe, b.duel.foe = b.id, a.id
end

---------------------------------------------------------------------------
-- hits
---------------------------------------------------------------------------

local function scaleDamage(sim: any, e: any, coeff: number): number
	local s = sim.config.Enemies.scale
	return (s.dmgBase + s.dmgPerLevel * e.level) * coeff * (e.dmgMult or 1) * (e.duelPower or 1)
end

-- One hit from e on its hero (a hero: EnemySim's hit event; a sparring robot: straight into its health)
local function hit(sim: any, e: any, h: any, coeff: number, cc: { [string]: any }?)
	if e.dmgMult == 0 then
		return
	end
	local du = e.duel
	if h.foe then
		local amount = scaleDamage(sim, e, coeff)
		H.damage(sim, h.robot, amount, nil, e.x, e.z)
		if du then
			DuelBrain.feed(sim.config, du.st, amount / math.max(1, e.maxHealth), 0, 0)
		end
		return
	end
	H.melee(sim, e, h, coeff * (e.duelPower or 1), cc)
	if du then
		DuelBrain.feed(sim.config, du.st, scaleDamage(sim, e, coeff) / math.max(1, e.maxHealth), 0, 0)
	end
end

-- The heroes (or the sparring robot) inside a ring round (x, z) at about height y
local function inRing(
	sim: any,
	_e: any,
	h: any,
	heroes: { any },
	x: number,
	y: number,
	z: number,
	r: number
): { any }
	local out = {}
	if h.foe then
		if dist2(x, z, h.x, h.z) <= r and math.abs(h.y - y) < 8 then
			table.insert(out, h)
		end
		return out
	end
	for _, o in heroes do
		if
			o.alive
			and dist2(x, z, o.x, o.z) <= r
			and math.abs(o.y - y) < 8
			and H.lineClear(sim, x, y + 2, z, o.x, o.y, o.z)
		then
			table.insert(out, o)
		end
	end
	return out
end

local function segDist(px: number, pz: number, ax: number, az: number, bx: number, bz: number): number
	local vx, vz = bx - ax, bz - az
	local l2 = vx * vx + vz * vz
	local t = if l2 > 1e-9 then math.clamp(((px - ax) * vx + (pz - az) * vz) / l2, 0, 1) else 0
	return dist2(px, pz, ax + vx * t, az + vz * t)
end

local function inLane(
	_sim: any,
	h: any,
	heroes: { any },
	ax: number,
	ay: number,
	az: number,
	bx: number,
	bz: number,
	w: number
): { any }
	local out = {}
	local list = if h.foe then { h } else heroes
	for _, o in list do
		if o.alive and segDist(o.x, o.z, ax, az, bx, bz) <= w and math.abs(o.y - ay) < 10 then
			table.insert(out, o)
		end
	end
	return out
end

local function smash(sim: any, e: any, x: number, y: number, z: number, row: any, dx: number?, dz: number?)
	if not row then
		return
	end
	ev(
		sim,
		{ k = "smash", e = e.id, x = x, y = y, z = z, r = row.r, dmg = row.dmg, dx = dx or 0, dz = dz or 0 }
	)
end

---------------------------------------------------------------------------
-- moving
---------------------------------------------------------------------------

local function face(e: any, h: any)
	local dx, dz = h.x - e.x, h.z - e.z
	if dx * dx + dz * dz > 0.01 then
		e.yaw = yawTo(dx, dz)
	end
end

-- Move toward (tx, tz) (a flier at height ty), then face the hero again. Returns the studs moved.
local function go(
	sim: any,
	e: any,
	h: any,
	tx: number,
	ty: number?,
	tz: number,
	speed: number,
	dt: number
): number
	local x0, z0 = e.x, e.z
	if e.ai == "flyer" then
		local floor = sim.heightAt(tx, tz, e.y)
		local want = ty or (math.max(h.y, floor) + 1.5)
		H.moveToward(sim, e, tx, want, tz, speed, dt)
	else
		H.walk(sim, e, tx, tz, speed, dt)
	end
	face(e, h)
	return dist2(x0, z0, e.x, e.z)
end

-- A quick dash to (tx, tz): stud by stud until a wall or water (a flier: its own clear check). True if it moved.
local function dash(sim: any, e: any, tx: number, tz: number): boolean
	local dx, dz = tx - e.x, tz - e.z
	local len = math.sqrt(dx * dx + dz * dz)
	if len < 1 then
		return false
	end
	local ux, uz = dx / len, dz / len
	local go = 0
	local r = H.bodyRadius(e)
	while go + 1 <= len do
		local px, pz = e.x + ux * (go + 1 + r), e.z + uz * (go + 1 + r)
		local ok = if e.ai == "flyer"
			then H.flyClear(sim, e, ux * (go + 1), uz * (go + 1), e.y)
			else H.clearStep(sim, e, px, pz)
		if not ok then
			break
		end
		go += 1
	end
	if go < 2 then
		return false
	end
	local fx, fy, fz = e.x, e.y, e.z
	e.x, e.z = fx + ux * go, fz + uz * go
	if e.ai ~= "flyer" then
		e.y = sim.heightAt(e.x, e.z, fy) + H.halfHeight(e.cfg)
	end
	ev(sim, { k = "dash", e = e.id, x = fx, y = fy, z = fz, tx = e.x, ty = e.y, tz = e.z })
	return true
end

local function orbitPoint(e: any, h: any, r: number, dir: number): (number, number)
	local a = math.atan2(e.z - h.z, e.x - h.x) + dir * 0.55
	return h.x + math.cos(a) * r, h.z + math.sin(a) * r
end

-- Keep moving by the current mode (between choices)
local function moveMode(sim: any, e: any, h: any, speed: number, dt: number)
	local du = e.duel
	local st = du.st
	local C = sim.config
	local mode = du.mode
	local now = sim.now
	local d = dist2(e.x, e.z, h.x, h.z)
	local pref = DuelBrain.spacing(C, st)
	local M = st.mob
	local base = math.max(1, e.cfg.speed or speed)
	-- (gaps129) its pick's own run when it closes or circles (a flyer's cruise, a speedster's sprint, an acrobat's
	-- sprint), slowed like its own run is (a slow, a rally's share)
	local runK = if M then math.max(speed, M.run * speed / base) else speed
	if du.blockUntil > now then
		speed *= 0.4 -- a guard up moves slowly, like a hero's
		runK *= 0.4
	end
	if du.detour then
		local dt0 = du.detour
		if now > dt0.untilT or dist2(e.x, e.z, dt0.x, dt0.z) < 2 then
			du.detour = nil
		else
			go(sim, e, h, dt0.x, nil, dt0.z, speed, dt)
			return
		end
	end
	if mode == "close" or mode == "rise" then
		local ux, uz = (h.x - e.x) / math.max(d, 0.1), (h.z - e.z) / math.max(d, 0.1)
		local stop = C.Duel.ranges.strike - 1.5
		local ty = if mode == "rise" then h.y + 1 else nil
		if d > stop then
			local gx, gz = DuelMoves.clampIn(C, e, du, h.x - ux * stop, h.z - uz * stop)
			go(sim, e, h, gx, ty, gz, runK, dt)
		else
			face(e, h)
		end
	elseif mode == "backoff" or mode == "retreat" then
		local ux, uz = (e.x - h.x) / math.max(d, 0.1), (e.z - h.z) / math.max(d, 0.1)
		local want = math.max(pref, C.Duel.ranges.ranged * 0.8)
		if d < want then
			local bx, bz = DuelMoves.clampIn(C, e, du, e.x + ux * 8, e.z + uz * 8)
			local moved = go(sim, e, h, bx, nil, bz, speed, dt)
			if moved < 0.2 * speed * dt then
				st.orbit = -st.orbit
				du.mode = "strafe" -- a wall behind it: it circles instead
			end
		else
			du.mode = "strafe"
			face(e, h)
		end
	elseif mode == "hold" then
		face(e, h)
		e.vx, e.vz = 0, 0
	else
		-- strafe: circle at its spacing, closing or opening the gap a little as it goes
		if now >= st.orbitFlip then
			st.orbitFlip = now + 1.6 + DuelBrain.rand(st) * 2.2
			if DuelBrain.rand(st) < 0.45 then
				st.orbit = -st.orbit
			end
		end
		local r = pref
		if st.pers.flank and d < pref * 1.4 then
			r = pref * 0.9
		end
		local orbitSpeed = speed * 0.75
		local high = if st.kit.melee then 4 else 10
		if M and M.pick == "speed" then
			-- a speedster circles wide and fast, a blur round its hero
			r = math.max(r, M.orbitR or 14)
			orbitSpeed = speed * 0.75 * (M.orbit or 1.5)
		elseif M and M.pick == "flight" and not st.kit.melee then
			high = M.hover or 12 -- a ranged flyer fights from the air over its hero
		end
		local tx, tz = orbitPoint(e, h, r, st.orbit)
		tx, tz = DuelMoves.clampIn(C, e, du, tx, tz)
		if M and e.ai ~= "flyer" then
			-- (gaps129) up on a roof with its hero: it circles tighter rather than walk off the edge
			local feet = e.y - H.halfHeight(e.cfg)
			if feet > 6 and sim.heightAt(tx, tz, e.y) < feet - 6 then
				tx, tz = orbitPoint(e, h, math.max(4, r * 0.45), st.orbit)
				if sim.heightAt(tx, tz, e.y) < feet - 6 then
					st.orbit = -st.orbit
					tx, tz = e.x, e.z
				end
			end
		end
		local ty = if e.ai == "flyer" then math.max(h.y, sim.heightAt(tx, tz, e.y)) + high else nil
		local moved = go(sim, e, h, tx, ty, tz, orbitSpeed, dt)
		if moved < 0.15 * speed * dt then
			st.orbit = -st.orbit -- a wall: the other way round
		end
	end
end

---------------------------------------------------------------------------
-- acts (a combo, a move, the super)
---------------------------------------------------------------------------

local function startAct(sim: any, e: any, act: any)
	act.t0 = sim.now
	act.seen = sim.now
	e.duel.act = act
end

local function endAct(sim: any, e: any, extra: number?)
	local du = e.duel
	du.act = nil
	e.windupUntil = 0
	du.st.nextThink = math.max(du.st.nextThink, sim.now + (extra or sim.config.Duel.timing.after))
end

-- the strike's tell to every device (CombatClient: the glint and the BLOCK window on the hero it comes at)
local function tell(sim: any, e: any, h: any, t: number)
	if not h.foe then
		ev(sim, { k = "tell", e = e.id, t = t, hero = h.id })
	end
end

local function startCombo(sim: any, e: any, h: any, n: number)
	local T = sim.config.Duel.timing
	if not e.duel.st.kit.melee then
		-- a ranged fighter's combo is a volley of its basic's shots (a projectile each: seen and dodged)
		e.windupUntil = sim.now + T.shotWind
		startAct(sim, e, { kind = "volley", n = n + 1, i = 1, at = sim.now + T.shotWind })
		return
	end
	startAct(sim, e, { kind = "combo", n = n, i = 1, at = sim.now + T.tell })
	tell(sim, e, h, T.tell)
end

-- one shot at its hero with the tier's aim error; true when it is close enough to count on a sparring robot
local function fireAt(sim: any, e: any, h: any, coeff: number, range: number, num: number?)
	local du = e.duel
	local err = math.rad(du.st.tier.aimErr) * (DuelBrain.rand(du.st) * 2 - 1)
	local dx, dz = h.x - e.x, h.z - e.z
	local c, s = math.cos(err), math.sin(err)
	local tx, tz = e.x + dx * c - dz * s, e.z + dx * s + dz * c
	if h.foe then
		ev(sim, {
			k = "shot",
			e = e.id,
			x = e.x,
			y = e.y + 0.8,
			z = e.z,
			vx = (tx - e.x) * 4,
			vy = 0,
			vz = (tz - e.z) * 4,
			style = 4,
		})
		if math.abs(err) < math.rad(4) then
			hit(sim, e, h, coeff)
		end
	else
		-- (EnemySim's shots carry the robot's own coeff: the duel's coefficient is on the plain scale like its blows)
		H.shoot(
			sim,
			e,
			tx,
			h.y,
			tz,
			170,
			3.5,
			math.max(range, 60),
			coeff * (e.duelPower or 1) / math.max(0.05, e.cfg.coeff or 1),
			nil,
			nil,
			{ style = 4 }
		)
	end
	if num then
		duelEvent(sim, e, DuelSim.SUB.cast, num, tx, h.y, tz, 0, 0)
	end
end

local function startMove(sim: any, e: any, h: any, m: DuelBrain.Move)
	local D = sim.config.Duel
	local T = D.timing
	local now = sim.now
	local st = e.duel.st
	DuelBrain.spend(st, m.kind, m.cd, now)
	local hh = H.halfHeight(e.cfg)
	if m.kind == "shot" then
		local wind = T.shotWind + (if m.aim then 0.45 else 0)
		if m.aim and not h.foe then
			ev(sim, { k = "aim", e = e.id, x = e.x, y = e.y, z = e.z, hero = h.id, t = wind, lock = 0.2 })
		end
		e.windupUntil = now + wind
		startAct(sim, e, { kind = "shot", m = m, at = now + wind })
	elseif m.kind == "heavy" then
		tell(sim, e, h, T.enderTell)
		e.windupUntil = now + T.enderTell
		startAct(sim, e, { kind = "heavy", m = m, at = now + T.enderTell })
	elseif m.kind == "blast" then
		ev(sim, { k = "warn", e = e.id, x = e.x, y = e.y - hh, z = e.z, r = m.radius, t = T.blastWarn })
		e.windupUntil = now + T.blastWarn
		startAct(sim, e, { kind = "blast", m = m, at = now + T.blastWarn })
	elseif m.kind == "rush" then
		local d = dist2(e.x, e.z, h.x, h.z)
		local ux, uz = (h.x - e.x) / math.max(d, 0.1), (h.z - e.z) / math.max(d, 0.1)
		local len = math.min(m.range, d + 6)
		ev(sim, {
			k = "warn",
			e = e.id,
			x = e.x,
			y = e.y - hh,
			z = e.z,
			r = len,
			t = T.rushWarn,
			arc = math.deg(2 * math.atan((m.width or 5) / math.max(1, len))) * 2,
			yaw = yawTo(ux, uz),
		})
		e.windupUntil = now + T.rushWarn
		startAct(sim, e, { kind = "rush", m = m, at = now + T.rushWarn, ux = ux, uz = uz, len = len })
	elseif m.kind == "drop" then
		local tx, tz = h.x, h.z
		local ty = sim.heightAt(tx, tz, h.y)
		ev(sim, { k = "warn", e = e.id, x = tx, y = ty, z = tz, r = m.radius, t = T.dropWarn })
		e.windupUntil = now + T.dropWarn
		startAct(sim, e, { kind = "drop", m = m, at = now + T.dropWarn, tx = tx, ty = ty, tz = tz })
	end
	if m.num and m.kind ~= "shot" then
		duelEvent(sim, e, DuelSim.SUB.cast, m.num, h.x, h.y, h.z, m.radius, 0)
	end
end

local function startSuper(sim: any, e: any, h: any, m: DuelBrain.Move)
	local D = sim.config.Duel
	local T = D.timing
	local now = sim.now
	local hh = H.halfHeight(e.cfg)
	e.duel.st.meter = 0
	local d = dist2(e.x, e.z, h.x, h.z)
	local ux, uz = (h.x - e.x) / math.max(d, 0.1), (h.z - e.z) / math.max(d, 0.1)
	if m.beam then
		ev(sim, {
			k = "warn",
			e = e.id,
			x = e.x,
			y = e.y - hh,
			z = e.z,
			r = m.range,
			t = T.superWarn,
			arc = math.deg(2 * math.atan(m.width / math.max(1, m.range))) * 2,
			yaw = yawTo(ux, uz),
		})
	else
		ev(sim, { k = "warn", e = e.id, x = e.x, y = e.y - hh, z = e.z, r = m.radius, t = T.superWarn })
	end
	e.windupUntil = now + T.superWarn
	duelEvent(
		sim,
		e,
		DuelSim.SUB.superWind,
		m.num,
		h.x,
		h.y,
		h.z,
		if m.beam then m.range else m.radius,
		T.superWarn
	)
	startAct(sim, e, { kind = "super", m = m, at = now + T.superWarn, ux = ux, uz = uz })
end

-- Step the act on its way. True while it runs (the robot is busy).
local function stepAct(sim: any, e: any, h: any, heroes: { any }, speed: number, dt: number): boolean
	local du = e.duel
	local act = du.act
	local C = sim.config
	local D = C.Duel
	local T = D.timing
	local now = sim.now
	-- a stun or a lift in the meantime (no tick reached it) cut it: an interrupt
	if now - act.seen > 0.3 then
		endAct(sim, e, 0.4)
		return false
	end
	act.seen = now
	local kind = act.kind
	if kind ~= "drop" then
		face(e, h)
	end
	if now < act.at then
		local M = du.st.mob
		if kind == "volley" and M and (M.pick == "speed" or M.pick == "flight") and du.blockUntil <= now then
			-- (gaps129) a speedster or a flyer keeps moving round its hero while it fires
			du.mode = "strafe"
			moveMode(sim, e, h, speed * 0.7, dt)
		elseif kind == "combo" then
			-- the blows carry it along: a short step in toward its hero
			local d = dist2(e.x, e.z, h.x, h.z)
			if d > D.ranges.strike - 2 then
				go(sim, e, h, h.x, nil, h.z, speed * 0.8, dt)
			end
		end
		return true
	end
	local hh = H.halfHeight(e.cfg)
	if kind == "combo" and dist2(e.x, e.z, h.x, h.z) > D.ranges.strike + 8 then
		-- (gaps129) its hero got away: it stops swinging at the air (a player would too) and goes after it
		endAct(sim, e, 0.1)
		return false
	end
	if kind == "combo" then
		local last = act.i >= act.n
		ev(sim, { k = "swing", e = e.id })
		local d = dist2(e.x, e.z, h.x, h.z)
		if h.alive and d <= D.ranges.strike + 2 and math.abs(h.y - e.y) < 7 then
			hit(sim, e, h, if last then D.coeff.ender else D.coeff.strike)
		end
		if last then
			if du.st.kit.strike then
				duelEvent(sim, e, DuelSim.SUB.cast, du.st.kit.strike, h.x, h.y, h.z, 0, 0)
			end
			endAct(sim, e)
			return false
		end
		act.i += 1
		local t = if act.i >= act.n then T.enderTell else T.tell
		act.at = now + T.strikeGap - T.tell + t
		tell(sim, e, h, act.at - now)
		return true
	elseif kind == "counter" then
		ev(sim, { k = "swing", e = e.id })
		if h.alive and dist2(e.x, e.z, h.x, h.z) <= D.ranges.strike + 3 then
			hit(sim, e, h, D.coeff.counter * (if du.st.kit.parry then 1.3 else 1))
		end
		endAct(sim, e)
		return false
	elseif kind == "volley" then
		e.windupUntil = 0
		if dist2(e.x, e.z, h.x, h.z) > DuelBrain.spacing(C, du.st) * 2 + 10 then
			-- (gaps129) its hero is getting away out of its spacing: it stops firing and goes after it
			endAct(sim, e, 0.1)
			return false
		end
		fireAt(sim, e, h, D.coeff.strike, 70, if act.i == 1 then du.st.kit.strike else nil)
		if act.i >= act.n then
			endAct(sim, e)
			return false
		end
		act.i += 1
		act.at = now + D.timing.volleyGap
		return true
	elseif kind == "shot" then
		local m = act.m
		e.windupUntil = 0
		fireAt(sim, e, h, m.coeff, m.range, m.num)
		endAct(sim, e)
		return false
	elseif kind == "heavy" then
		e.windupUntil = 0
		ev(sim, { k = "swing", e = e.id })
		local fx, fz = h.x - e.x, h.z - e.z
		if h.alive and math.sqrt(fx * fx + fz * fz) <= act.m.radius and math.abs(h.y - e.y) < 7 then
			hit(sim, e, h, act.m.coeff, { breaker = true })
		end
		endAct(sim, e, T.recover)
		return false
	elseif kind == "blast" then
		e.windupUntil = 0
		local floor = e.y - hh
		for _, o in inRing(sim, e, h, heroes, e.x, e.y, e.z, act.m.radius) do
			hit(sim, e, o, act.m.coeff)
		end
		ev(sim, { k = "slam", e = e.id, x = e.x, y = floor, z = e.z, r = act.m.radius })
		smash(sim, e, e.x, floor + 1, e.z, D.smash.blast)
		endAct(sim, e, T.recover)
		return false
	elseif kind == "rush" then
		e.windupUntil = 0
		local fx, fy, fz = e.x, e.y, e.z
		local tx, tz = fx + act.ux * act.len, fz + act.uz * act.len
		local moved = dash(sim, e, tx, tz)
		local ex, ez = e.x, e.z
		for _, o in inLane(sim, h, heroes, fx, fy, fz, ex, ez, (act.m.width or 5) + 1) do
			hit(sim, e, o, act.m.coeff, { cc = "stun", time = 0.35 })
		end
		if not moved or dist2(ex, ez, tx, tz) > 2 then
			-- it met a wall: the wall takes it
			smash(sim, e, ex + act.ux * 3, fy, ez + act.uz * 3, D.smash.rush, act.ux, act.uz)
		end
		endAct(sim, e, T.recover)
		return false
	elseif kind == "drop" then
		e.windupUntil = 0
		local fx, fy, fz = e.x, e.y, e.z
		local tx, tz = act.tx, act.tz
		local floor = sim.heightAt(tx, tz, act.ty + 2)
		if e.ai ~= "flyer" and floor - (fy - hh) > D.safe.hopUp then
			-- too tall to land on now (a wall rose there): it lands short, at the foot
			tx, tz = fx + (tx - fx) * 0.5, fz + (tz - fz) * 0.5
			floor = sim.heightAt(tx, tz, fy)
		end
		e.x, e.z = tx, tz
		e.y = floor + hh
		ev(sim, { k = "dash", e = e.id, x = fx, y = fy, z = fz, tx = e.x, ty = e.y, tz = e.z })
		for _, o in inRing(sim, e, h, heroes, tx, e.y, tz, act.m.radius) do
			hit(sim, e, o, act.m.coeff)
		end
		ev(sim, { k = "slam", e = e.id, x = tx, y = floor, z = tz, r = act.m.radius })
		smash(sim, e, tx, floor + 1, tz, D.smash.drop)
		endAct(sim, e, T.recover)
		return false
	elseif kind == "super" then
		e.windupUntil = 0
		local m = act.m
		local floor = e.y - hh
		if m.beam then
			local bx, bz = e.x + act.ux * m.range, e.z + act.uz * m.range
			for _, o in inLane(sim, h, heroes, e.x, e.y, e.z, bx, bz, m.width) do
				hit(sim, e, o, m.coeff)
			end
			-- the beam tears through what it crosses: a smash every 16 studs down the lane
			local n = math.max(1, math.floor(m.range / 16))
			for k = 1, n do
				local t = k / n
				local px, pz = e.x + (bx - e.x) * t, e.z + (bz - e.z) * t
				if sim.heightAt(px, pz, e.y) > floor + 3 then
					smash(sim, e, px, e.y, pz, D.smash.super, act.ux, act.uz)
				end
			end
			duelEvent(sim, e, DuelSim.SUB.super, m.num, bx, e.y, bz, m.width, 0)
		else
			for _, o in inRing(sim, e, h, heroes, e.x, e.y, e.z, m.radius) do
				hit(sim, e, o, m.coeff)
			end
			ev(sim, { k = "slam", e = e.id, x = e.x, y = floor, z = e.z, r = m.radius })
			smash(sim, e, e.x, floor + 1, e.z, D.smash.super)
			duelEvent(sim, e, DuelSim.SUB.super, m.num, e.x, e.y, e.z, m.radius, 0)
		end
		endAct(sim, e, T.recover + 0.3)
		return false
	end
	endAct(sim, e)
	return false
end

---------------------------------------------------------------------------
-- the view and the think
---------------------------------------------------------------------------

local function stuckNow(sim: any, e: any): boolean
	local du = e.duel
	local S = sim.config.Duel.safe
	local now = sim.now
	local moving = du.mode == "close" or du.mode == "rise" or du.mode == "backoff" or du.mode == "retreat"
	if not moving or du.act or du.blockUntil > now then
		du.moveX, du.moveZ, du.moveAt = e.x, e.z, now
		return false
	end
	if dist2(e.x, e.z, du.moveX, du.moveZ) >= S.minMove then
		du.moveX, du.moveZ, du.moveAt = e.x, e.z, now
		return false
	end
	return now - du.moveAt >= S.stuck
end

local function view(sim: any, e: any, h: any, heroes: { any }, canMove: boolean): DuelBrain.View
	local du = e.duel
	local v = du.view
	if not v then
		v = {}
		du.view = v
	end
	local C = sim.config
	v.now = sim.now
	v.d = dist2(e.x, e.z, h.x, h.z)
	v.dy = h.y - e.y
	v.hp = e.health / math.max(1, e.maxHealth)
	v.thp = h.hp
	v.air = H.airborne(sim, h, 5)
	v.water = sim.water(h.x, h.y, h.z)
	v.myWater = e.cfg.sea == true
	v.atk = h.atk
	v.blk = h.blk
	local n = 0
	if not h.foe then
		local R = C.Duel.ranges.ally
		for _, o in heroes do
			if o ~= h and o.alive and o.id > 0 and dist2(o.x, o.z, e.x, e.z) <= R then
				n += 1
			end
		end
	end
	v.allies = n + 1
	v.canMove = canMove
	v.stuck = stuckNow(sim, e)
	v.los = H.lineClear(sim, e.x, e.y + 1, e.z, h.x, h.y + 1, h.z)
	-- (gaps129) its mobility's reads: its hero's flat speed (from where it saw it last), running off, up on a roof,
	-- and its own knockback
	local now = sim.now
	local MB = C.Duel.mobility
	local seenT = du.hseenT
	if seenT and now - seenT >= 0.05 then
		local k = math.min(1, (now - seenT) * 4)
		du.hvx += ((h.x - du.hseenX) / (now - seenT) - du.hvx) * k
		du.hvz += ((h.z - du.hseenZ) / (now - seenT) - du.hvz) * k
	end
	if not seenT or now - seenT >= 0.05 then
		du.hseenX, du.hseenZ, du.hseenT = h.x, h.z, now
	end
	local away = 0
	if v.d > 0.1 then
		away = (du.hvx * (h.x - e.x) + du.hvz * (h.z - e.z)) / v.d
	end
	v.flee = MB ~= nil and away > MB.fleeSpeed
	v.high = v.dy > 6 and not v.air and sim.heightAt(h.x, h.z, h.y) > e.y - H.halfHeight(e.cfg) + 6
	local M = du.st.mob
	v.knocked = du.knockPending == true
		and M ~= nil
		and now - (du.knockAt or -math.huge) <= (if MB then MB.knock else 2)
		and now - (du.knockAt or -math.huge) >= ((M.recover and M.recover.delay) or 0)
	if du.knockPending and MB and now - (du.knockAt or -math.huge) > MB.knock then
		du.knockPending = false
	end
	return v :: any
end

---------------------------------------------------------------------------
-- mobility (gaps129): a planned move carried out along its legs
---------------------------------------------------------------------------

local function travelEv(sim: any, e: any, hop: DuelMoves.Hop, stage: number)
	local first = hop.legs[1]
	local last = hop.legs[#hop.legs]
	ev(sim, {
		k = "travel",
		e = e.id,
		x = first.x0,
		y = first.y0,
		z = first.z0,
		tx = last.x1,
		ty = last.y1,
		tz = last.z1,
		stage = stage, -- 1 the wind-up, 2 the launch, 3 the landing (EnemySim's twin travel's stages)
		kind = DuelSim.KINDS[hop.kind] or 3,
		t = if stage == 1 then hop.wind else hop.total,
		ax = hop.ax,
		ay = hop.ay,
		az = hop.az,
		duel = true,
	})
end

-- Start a planned move: its cooldowns, its wind-up (the crouch every device holds), the landing ring of a strike
local function startHop(sim: any, e: any, hop: DuelMoves.Hop)
	local du = e.duel
	local st = du.st
	local M = st.mob
	local now = sim.now
	du.hop = hop
	du.act = nil
	du.detour = nil
	hop.seen = now
	-- (a chase comes round sooner: a runner keeps running)
	local every = (M and M.every) or sim.config.Duel.mobility.every
	DuelBrain.spend(st, "mob", if hop.use == "chase" then every * 0.6 else every, now)
	if hop.use == "aerial" and M and M.aerial then
		DuelBrain.spend(st, "aerial", M.aerial.every, now)
	end
	if hop.wind > 0.05 then
		e.windupUntil = hop.t0
		travelEv(sim, e, hop, 1)
	end
	local w = hop.warnAt
	if hop.strike and w then
		local floor = sim.heightAt(w[1], w[3], w[2] + 2)
		ev(sim, {
			k = "warn",
			e = e.id,
			x = w[1],
			y = floor,
			z = w[3],
			r = hop.strike.radius,
			t = hop.wind + hop.strike.at,
		})
	end
end

-- The move's strike (an attack from the air): its hero inside the ring where it comes down gets hit; a pound or a
-- dive into the street is a smash
local function strikeHop(sim: any, e: any, h: any, heroes: { any }, hop: DuelMoves.Hop)
	local S = hop.strike :: any
	local D = sim.config.Duel
	hop.struck = true
	for _, o in inRing(sim, e, h, heroes, e.x, e.y, e.z, S.radius) do
		hit(sim, e, o, D.coeff[S.coeff] or D.coeff.heavy)
	end
	local hh = H.halfHeight(e.cfg)
	local floor = sim.heightAt(e.x, e.z, e.y + 1)
	if e.y - floor < hh + 6 then
		ev(sim, { k = "slam", e = e.id, x = e.x, y = floor, z = e.z, r = S.radius })
		if S.smash and D.smash[S.smash] then
			smash(sim, e, e.x, floor + 1, e.z, D.smash[S.smash])
		end
	else
		ev(sim, { k = "swing", e = e.id })
	end
end

-- One tick of the move. True while it runs.
local function stepHop(sim: any, e: any, h: any, heroes: { any }, dt: number): boolean
	local du = e.duel
	local hop = du.hop :: DuelMoves.Hop
	local now = sim.now
	hop.seen = now
	if now < hop.t0 then
		e.vx, e.vz = 0, 0
		face(e, h)
		return true
	end
	if not (hop :: any).gone then
		(hop :: any).gone = true
		e.windupUntil = 0
		travelEv(sim, e, hop, 2)
	end
	local t = now - hop.t0
	local x, y, z, i = DuelMoves.at(hop, t)
	local l = hop.legs[i]
	if l.ground then
		y = sim.heightAt(x, z, y + 2) + H.halfHeight(e.cfg)
	end
	local mx, mz = x - e.x, z - e.z
	e.vx, e.vy, e.vz = mx / math.max(dt, 1e-3), 0, mz / math.max(dt, 1e-3)
	e.x, e.y, e.z = x, y, z
	-- faces its hero for a strike, else the way it goes (up a wall or a line it keeps facing the wall)
	local still = mx * mx + mz * mz < 0.04
	if hop.strike or (still and hop.kind ~= "wallrun" and hop.kind ~= "zip") then
		face(e, h)
	elseif not still then
		e.yaw = yawTo(mx, mz)
	end
	if hop.strike and not hop.struck and t >= hop.strike.at then
		strikeHop(sim, e, h, heroes, hop)
	end
	if t >= hop.total then
		du.hop = nil
		e.vx, e.vy, e.vz = 0, 0, 0
		travelEv(sim, e, hop, 3)
		face(e, h)
		du.moveX, du.moveZ, du.moveAt = e.x, e.z, now
		du.st.nextThink = math.min(du.st.nextThink, now + 0.15)
		if hop.use == "escape" then
			du.mode = "retreat"
		elseif du.mode == "close" or du.mode == "rise" then
			du.mode = "strafe"
		end
	end
	return true
end

-- Its path's travel power when its pick has no way: a dash of the power's reach along `ux, uz` (the path's own look
-- on every device)
local function travelDash(sim: any, e: any, ux: number, uz: number): boolean
	local du = e.duel
	local T = du.travel
	if not T or not DuelBrain.ready(du.st, "travel", sim.now) then
		return false
	end
	local tx, tz = DuelMoves.clampIn(sim.config, e, du, e.x + ux * T.reach, e.z + uz * T.reach)
	if dash(sim, e, tx, tz) then
		DuelBrain.spend(du.st, "travel", 4, sim.now)
		if T.shape == "dash" then
			duelEvent(sim, e, DuelSim.SUB.cast, T.num, e.x, e.y, e.z, 0, 0)
		end
		return true
	end
	return false
end

-- A mobility choice of the brain's ("mob_close", ...): its pick's move, else its path's travel power, else on foot
local function mobility(sim: any, e: any, h: any, use: string, canMove: boolean): boolean
	local du = e.duel
	local st = du.st
	local C = sim.config
	local now = sim.now
	if use == "recover" then
		du.knockPending = false
	end
	if not canMove or not st.mob then
		return false
	end
	local hop = DuelMoves.plan(C, sim, H, e, du, st.mob, h, use, du.hvx, du.hvz, function()
		return DuelBrain.rand(st)
	end)
	if hop then
		startHop(sim, e, hop)
		return true
	end
	DuelBrain.spend(st, "mob", C.Duel.mobility.failWait, now)
	local d = math.max(0.1, dist2(e.x, e.z, h.x, h.z))
	local ux, uz = (h.x - e.x) / d, (h.z - e.z) / d
	if use == "escape" then
		return travelDash(sim, e, -ux, -uz)
	elseif use == "flank" then
		local side = st.orbit
		return travelDash(sim, e, -uz * side, ux * side)
	elseif (use == "close" or use == "chase") and d > 30 then
		return travelDash(sim, e, ux, uz)
	end
	return false
end

-- (gaps129) While a hit's launch throws it (EnemySim.think): it counts as knocked back, and a pick that can right
-- itself in the air (a flyer, an acrobat's flip, a swinger's line) does so a moment in
function DuelSim.launched(sim: any, e: any, heroes: { any })
	local du = e.duel
	if not du or not e.alive then
		return
	end
	local now = sim.now
	du.launchAt = du.launchAt or now
	du.knockAt = now
	du.knockPending = true
	du.hop = nil
	du.act = nil
	local M = du.st.mob
	local L = e.launch
	if not (M and M.recover and M.recover.air and L and not e.held) then
		return
	end
	if
		now - du.launchAt < (M.recover.after or 0.25)
		or (L.ghost or 0) > 0
		or Status.has(e.status, "stun", now)
	then
		return
	end
	local h: any = nil
	if du.foe then
		h = foeView(sim, e)
	elseif e.target then
		for _, o in heroes do
			if o.id == e.target and o.alive then
				h = o
				break
			end
		end
	end
	if not h then
		return
	end
	local hop = DuelMoves.plan(sim.config, sim, H, e, du, M, h, "recover", du.hvx, du.hvz, function()
		return DuelBrain.rand(du.st)
	end)
	if hop then
		e.launch = nil
		du.launchAt = nil
		du.knockPending = false
		startHop(sim, e, hop)
	end
end

-- Get unstuck: a flier rises; a ground fighter punches the wall in its way (the smash) and goes over it with its
-- gap closer if it can, else round it (a detour to the first clear side)
local function unstick(sim: any, e: any, h: any, canMove: boolean)
	local du = e.duel
	local D = sim.config.Duel
	local now = sim.now
	du.moveX, du.moveZ, du.moveAt = e.x, e.z, now
	if e.ai == "flyer" then
		du.detour = { x = e.x, z = e.z, untilT = now + 0.8 }
		e.y += 10
		H.flyBounds(sim, e)
		return
	end
	local d = dist2(e.x, e.z, h.x, h.z)
	local ux, uz = (h.x - e.x) / math.max(d, 0.1), (h.z - e.z) / math.max(d, 0.1)
	if now >= du.punchAt then
		du.punchAt = now + 3
		ev(sim, { k = "swing", e = e.id })
		duelEvent(sim, e, DuelSim.SUB.punch, nil, e.x + ux * 4, e.y, e.z + uz * 4, D.smash.punch.r, 0)
		smash(sim, e, e.x + ux * 3, e.y, e.z + uz * 3, D.smash.punch, ux, uz)
	end
	-- (gaps129) over it with its mobility (a leap onto it, a wall run or climb up it, a zip to its top)
	if
		du.st.mob
		and canMove
		and DuelBrain.ready(du.st, "mob", now)
		and mobility(sim, e, h, "close", canMove)
	then
		return
	end
	if not du.st.mob and e.cfg.travel and H.twinTravel(sim, e, h, canMove) then
		return
	end
	local base = math.atan2(uz, ux)
	for _, deg in { 60, -60, 100, -100, 140, -140 } do
		local a = base + math.rad(deg) * du.st.orbit
		local cx, cz = math.cos(a), math.sin(a)
		if H.groundClear(sim, e, cx, cz, 12) then
			du.detour = { x = e.x + cx * 12, z = e.z + cz * 12, untilT = now + 1.4 }
			return
		end
	end
	du.st.orbit = -du.st.orbit
end

-- The brain's tick for robot e. True when it handled the robot (EnemySim skips the base brain).
function DuelSim.think(
	sim: any,
	e: any,
	target: any?,
	heroes: { any },
	speed: number,
	canMove: boolean,
	dt: number
): boolean
	local du = e.duel
	if not du then
		return false
	end
	local C = sim.config
	local D = C.Duel
	local now = sim.now
	local h = target
	if du.foe then
		h = foeView(sim, e)
	end
	if not h or not h.alive then
		if du.act then
			endAct(sim, e, 0.2)
		end
		if du.blockUntil > now then
			du.blockUntil = 0
			duelEvent(sim, e, DuelSim.SUB.blockDown)
		end
		return du.foe ~= nil
	end
	e.state = 3 -- EnemySim.ATTACK: it is in the fight
	e.target = if h.foe then nil else h.id
	DuelBrain.feed(C, du.st, 0, 0, dt)
	if du.blockUntil > 0 and du.blockUntil <= now then
		du.blockUntil = 0
		duelEvent(sim, e, DuelSim.SUB.blockDown)
	end
	if du.falling then
		return true -- coming down off a broken floor: no new choice until it lands (DuelSim.safe)
	end
	du.launchAt = nil -- (gaps129) not thrown now: the next launch starts its own count
	if du.hop then
		return stepHop(sim, e, h, heroes, dt) -- (gaps129) on its way somewhere with its mobility
	end
	if du.act and stepAct(sim, e, h, heroes, speed, dt) then
		return true
	end
	if not canMove then
		face(e, h)
	end
	-- how long it has stood on one spot (a player never plants for long: between combos it steps round its foe)
	local mv = dist2(e.x, e.z, du.px or e.x, du.pz or e.z)
	du.px, du.pz = e.x, e.z
	if mv >= 0.05 or not du.stillSince then
		du.stillSince = now
	end
	du.still = now - du.stillSince
	local v = view(sim, e, h, heroes, canMove)
	local action, m = DuelBrain.decide(C, du.st, v)
	local st = du.st
	local R = D.reposition
	if R and canMove then
		if (du.reposUntil or 0) > now and (action == "combo" or action == "hold" or action == "keep") then
			action = "strafe"
		elseif (du.still or 0) > R.after and (action == "combo" or action == "hold" or action == "keep") then
			-- planted too long: a step round its foe first (the other way now and then), then back to it
			du.reposUntil = now + R.step
			du.stillSince = now
			if DuelBrain.rand(st) < 0.5 then
				st.orbit = -st.orbit
			end
			action = "strafe"
		end
	end
	if action == "keep" then
		if canMove then
			moveMode(sim, e, h, speed, dt)
		end
		return true
	end
	st.last = action
	if string.sub(action, 1, 4) == "mob_" then
		-- (gaps129) its mobility; when its pick has no way it goes on foot (or keeps its distance, escaping)
		local use = string.sub(action, 5)
		du.lastUse = use
		if mobility(sim, e, h, use, canMove) then
			if use == "escape" then
				du.mode = "retreat"
			end
			return true
		end
		action = if use == "escape"
			then "retreat"
			elseif use == "flank" or use == "recover" then "strafe"
			else "close"
	end
	if action == "unstick" then
		unstick(sim, e, h, canMove)
	elseif action == "block" then
		du.blockUntil = now + D.block.hold
		DuelBrain.spend(st, "block", D.cooldowns.block + D.block.hold, now)
		duelEvent(sim, e, DuelSim.SUB.blockUp, nil, h.x, h.y, h.z, 0, D.block.hold)
		face(e, h)
	elseif action == "dodge" then
		DuelBrain.spend(st, "dodge", D.cooldowns.dodge, now)
		local d = math.max(v.d, 0.1)
		local sx, sz = -(h.z - e.z) / d, (h.x - e.x) / d
		st.orbit = -st.orbit
		if not dash(sim, e, e.x + sx * st.orbit * D.dodge.dist, e.z + sz * st.orbit * D.dodge.dist) then
			dash(sim, e, e.x - sx * st.orbit * D.dodge.dist, e.z - sz * st.orbit * D.dodge.dist)
		end
		face(e, h)
	elseif action == "counter" then
		duelEvent(sim, e, DuelSim.SUB.counter, st.kit.strike, h.x, h.y, h.z, 0, 0)
		startAct(sim, e, { kind = "counter", at = now + 0.18 })
		tell(sim, e, h, 0.18)
	elseif action == "super" and m then
		startSuper(sim, e, h, m)
	elseif action == "move" and m then
		startMove(sim, e, h, m)
	elseif action == "combo" then
		local n = math.max(1, st.tier.combo + (st.pers.combo or 0))
		startCombo(sim, e, h, n)
	elseif action == "dash_in" then
		DuelBrain.spend(st, "dash", D.cooldowns.dash, now)
		local d = math.max(v.d, 0.1)
		local go2 = math.min(D.dash.dist, d - D.ranges.strike + 2)
		dash(sim, e, e.x + (h.x - e.x) / d * go2, e.z + (h.z - e.z) / d * go2)
		face(e, h)
		local n = math.max(1, st.tier.combo + (st.pers.combo or 0))
		startCombo(sim, e, h, n)
	elseif action == "backoff" then
		du.mode = "backoff"
		if DuelBrain.ready(st, "dash", now) and canMove then
			DuelBrain.spend(st, "dash", D.cooldowns.dash, now)
			local d = math.max(v.d, 0.1)
			dash(sim, e, e.x - (h.x - e.x) / d * D.dash.back, e.z - (h.z - e.z) / d * D.dash.back)
			face(e, h)
		end
	elseif action == "retreat" then
		du.mode = "retreat"
	elseif action == "close" then
		du.mode = "close"
		if v.d > 24 and e.cfg.travel and canMove and not st.mob then
			H.twinTravel(sim, e, h, canMove) -- from far off: its leap, swoop or rush (its own cooldown)
		end
	elseif action == "rise" then
		du.mode = "rise"
	elseif action == "hold" then
		du.mode = "hold"
	else
		du.mode = "strafe"
	end
	if not du.act and not du.hop and canMove and e.tv == nil then
		moveMode(sim, e, h, speed, dt)
	end
	return true
end

-- A hit on e (EnemySim.damage, before it lands): the share it lets through (1 - block.cut while its guard is up and
-- the hit comes from the front). A blocked blow opens its counter.
function DuelSim.guard(sim: any, e: any, fromX: number?, fromZ: number?): (number, boolean)
	local du = e.duel
	if not du or du.blockUntil <= sim.now then
		return 1, false
	end
	local B = sim.config.Duel.block
	if fromX and fromZ then
		local fx, fz = -math.sin(e.yaw), -math.cos(e.yaw)
		local tx, tz = fromX - e.x, fromZ - e.z
		local l = math.sqrt(tx * tx + tz * tz)
		if l > 0.5 and (fx * tx + fz * tz) / l < math.cos(math.rad(B.front / 2)) then
			return 1, false -- round its guard
		end
	end
	du.st.counterUntil = sim.now + B.counterFor
	return 1 - B.cut, true
end

-- After a hit landed on e: the meter fills, a stun cuts its act
function DuelSim.hurt(sim: any, e: any, dealt: number)
	local du = e.duel
	if not du or dealt <= 0 or dealt == math.huge then
		return
	end
	DuelBrain.feed(sim.config, du.st, 0, dealt / math.max(1, e.maxHealth), 0)
end

-- After every tick: never inside the wreckage, never standing on air (see the header)
function DuelSim.safe(sim: any, e: any, dt: number)
	local du = e.duel
	if not du or not e.alive or e.launch or e.held or e.tv then
		return
	end
	local hop = du.hop
	if hop then
		local fresh = sim.now - (hop.seen or sim.now) <= 0.3
		local floor = sim.heightAt(e.x, e.z, e.y)
		local inside = if e.ai == "flyer"
			then floor > e.y - 1
			else floor > e.y - H.halfHeight(e.cfg) + sim.config.Duel.safe.stepUp
		if fresh and not inside then
			return -- on its way along a checked path
		end
		-- a stun or a lift cut its move short (no tick reached it), or the city changed under its path (a storey fell
		-- across it, a heap landed): it drops out of the move, and out of the wreckage below
		du.hop = nil
		e.windupUntil = 0
	end
	if du.areaR then
		local ax, az = DuelMoves.clampIn(sim.config, e, du, e.x, e.z)
		if ax ~= e.x or az ~= e.z then
			e.x, e.z = ax, az
		end
	end
	if e.ai == "flyer" then
		H.flyBounds(sim, e)
		du.goodX, du.goodY, du.goodZ = e.x, e.y, e.z
		return
	end
	local S = sim.config.Duel.safe
	local hh = H.halfHeight(e.cfg)
	local feet = e.y - hh
	local floor = sim.heightAt(e.x, e.z, e.y)
	if floor > feet + S.stepUp then
		-- inside something (a heap, a fallen storey): on top of it if it is low, else out to open floor
		du.act = nil
		e.windupUntil = 0
		if floor - feet <= S.hopUp then
			local fy = e.y
			e.y = floor + hh
			ev(sim, { k = "dash", e = e.id, x = e.x, y = fy, z = e.z, tx = e.x, ty = e.y, tz = e.z })
			du.goodX, du.goodY, du.goodZ = e.x, e.y, e.z
			return
		end
		for _, r in S.rings do
			for k = 0, 7 do
				local a = k * math.pi / 4
				local px, pz = e.x + math.cos(a) * r, e.z + math.sin(a) * r
				local f = sim.heightAt(px, pz, e.y)
				if f <= feet + S.stepUp and f >= feet - 30 and not sim.water(px, sim.waterTop + 1, pz) then
					local fx, fy, fz = e.x, e.y, e.z
					e.x, e.z, e.y = px, pz, f + hh
					ev(sim, { k = "dash", e = e.id, x = fx, y = fy, z = fz, tx = e.x, ty = e.y, tz = e.z })
					du.goodX, du.goodY, du.goodZ = e.x, e.y, e.z
					return
				end
			end
		end
		-- no open floor near (a whole area rose round it): it stands on top of what is there
		local fy = e.y
		e.y = floor + hh
		ev(sim, { k = "dash", e = e.id, x = e.x, y = fy, z = e.z, tx = e.x, ty = e.y, tz = e.z })
		du.goodX, du.goodY, du.goodZ = e.x, e.y, e.z
		return
	end
	if floor < feet - 0.5 then
		-- the floor went: it falls (no new choice until it lands), then picks its fight up again
		du.falling = true
		du.act = nil
		e.windupUntil = 0
		e.y = math.max(floor + hh, e.y - S.fall * dt)
		return
	end
	if du.falling then
		du.falling = false
		du.st.nextThink = sim.now + 0.25 -- a beat to get up
		e.target = nil -- and it looks round for the nearest hero again
	end
	e.y = floor + hh
	du.goodX, du.goodY, du.goodZ = e.x, e.y, e.z
end

return DuelSim
