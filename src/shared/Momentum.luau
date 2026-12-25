--!strict
-- Momentum: the travel speed every mobility pick builds the longer it keeps moving out of a fight (the mobility
-- rework, nate 2026-12-25; Config.Move.momentum and each pick's `travel` row). Pure, so the device's
-- MoveController, the server's MoveGuard and the Lune tests share one answer.
-- * State / new / step: k (0 control speeds .. 1 the full travel speed) rises while the hero travels, holds through
--   a landing or a turn, bleeds off when it stops, and drops inside about a second when a fight starts; surge is
--   the extra studs/s a trick earned (a dive, a yanked line, a slingshot), bleeding off by itself.
-- * trick: one trick's share of k (a good release, a bound, an air jump); addSurge: extra speed.
-- * config: this hero's own copy of Config.Move with the pick's speeds moved from the control numbers toward the
--   travel ones by k, in Config.Move.momentum.steps small cached steps. Everything that reads the copy (MoveMath,
--   SwingMath, ClimbMath, FeelMath, the caps) works as it did: at k 0 it is the very same table, so a fight plays on
--   today's numbers.
-- * Guard: the server's own side of it. It never sees k; out of a fight its caps are the full travel copy's, and
--   once a fight starts they stay open `guard.grace` s and close over `guard.fade` s (guardStep), always behind the
--   device's own `fightFade`, so an honest hero is never over them.
-- * diveGain: a flyer's dive.  crossTime helpers live in the tests.

local Momentum = {}

export type State = {
	k: number,
	idle: number, -- seconds since it last travelled
	surge: number,
	chain: number, -- seconds left of the last trick's window (the Acrobat's free run)
}

local function len3(x: number, y: number, z: number): number
	return math.sqrt(x * x + y * y + z * z)
end

function Momentum.new(): State
	return { k = 0, idle = 0, surge = 0, chain = 0 }
end

function Momentum.clear(s: State)
	s.k, s.idle, s.surge, s.chain = 0, 0, 0, 0
end

-- One frame. speed: how fast the hero moves; going: travelling its pick's way (MoveController says so); fight: the
-- server says it is in one; rate: the pick's share of the ramp; most: the most k this way of moving builds (the
-- Acrobat's plain run; nil: 1)
function Momentum.step(
	cfg: any,
	s: State,
	speed: number,
	going: boolean,
	fight: boolean,
	rate: number,
	most: number?,
	dt: number
)
	local M = cfg.momentum
	s.chain = math.max(0, s.chain - dt)
	if fight then
		s.k = math.max(0, s.k - dt / M.fightFade)
		s.surge = math.max(0, s.surge - M.surge.max * dt / M.fightFade)
		s.idle = 0
		return
	end
	s.surge = math.max(0, s.surge - M.surge.decay * dt)
	if going and speed >= M.from then
		s.idle = 0
		local top = most or 1
		if s.k < top then
			s.k = math.min(top, s.k + dt / M.ramp * rate)
		elseif s.k > top then
			s.k = math.max(top, s.k - dt / (M.fade * 3)) -- back down to what this way of moving holds, slowly
		end
		return
	end
	s.idle += dt
	if s.idle > M.hold then
		s.k = math.max(0, s.k - dt / M.fade)
		s.surge = math.max(0, s.surge - M.surge.max * dt / M.fade)
	end
end

-- A trick: `amount` of the momentum at once (never in a fight: the caller asks only out of one), and its chain window
function Momentum.trick(s: State, amount: number, chain: number?)
	s.k = math.clamp(s.k + amount, 0, 1)
	s.chain = math.max(s.chain, chain or 0)
	s.idle = 0
end

function Momentum.addSurge(cfg: any, s: State, amount: number)
	s.surge = math.clamp(s.surge + amount, 0, cfg.momentum.surge.max)
end

-- The small step k is in (0 .. steps)
function Momentum.level(cfg: any, k: number): number
	return math.floor(math.clamp(k, 0, 1) * cfg.momentum.steps + 0.5)
end

-- A flyer's dive: the surge gained a second at velocity (vx, vy, vz), 0 when it is not nose down enough
function Momentum.diveGain(cfg: any, vx: number, vy: number, vz: number): number
	local D = cfg.mobility.flight.travel.dive
	local speed = len3(vx, vy, vz)
	if speed < cfg.momentum.from or -vy < speed * D.from then
		return 0
	end
	return D.gain * -vy / speed
end

---------------------------------------------------------------------------
-- The config copies
---------------------------------------------------------------------------

-- a copy of cfg whose tables along the given paths are fresh (the rest is shared: it is only ever read)
local function branch(cfg: any, keys: { { string } }): any
	local out = table.clone(cfg)
	for _, path in keys do
		local from, to = cfg, out
		for _, key in path do
			from = from[key]
			if to[key] == from then
				to[key] = table.clone(from)
			end
			to = to[key]
		end
	end
	return out
end

local BRANCH: { [string]: { { string } } } = {
	flight = { { "flight" }, { "caps" }, { "omni" }, { "stamina" }, { "mobility", "flight", "up" } },
	speed = { { "mobility", "speed" } },
	leap = { { "mobility", "leap", "climb" }, { "mobility", "leap", "air" } },
	acrobat = { { "mobility", "acrobat", "air" }, { "mobility", "acrobat", "flip" } },
	swing = {
		{ "mobility", "swing", "release" },
		{ "mobility", "swing", "zipPop" },
		{ "mobility", "swing", "yank" },
	},
}

local BUILD: { [string]: (cfg: any, out: any, at: (number, number) -> number) -> () } = {}

BUILD.flight = function(cfg, out, at)
	local T = cfg.mobility.flight.travel
	local f = out.flight
	f.cruise = at(cfg.flight.cruise, math.max(cfg.flight.boost, cfg.flight.cruise))
	f.boost = at(cfg.flight.boost, T.top)
	f.up = at(cfg.flight.up, T.up)
	f.down = at(cfg.flight.down, T.down)
	out.mobility.flight.up.boost = at(cfg.mobility.flight.up.boost, T.top)
	out.omni.flightAccel = at(cfg.omni.flightAccel, T.accel * 0.7)
	out.omni.boostFlightAccel = at(cfg.omni.boostFlightAccel, T.accel)
	out.caps.flight = at(cfg.caps.flight, T.cap)
	out.caps.cruise = at(cfg.caps.cruise, T.cap)
	out.stamina.boostDrain = at(cfg.stamina.boostDrain, 0) -- flat out and out of a fight, the boost runs free
end

BUILD.speed = function(cfg, out, at)
	local m, o = cfg.mobility.speed, out.mobility.speed
	local T = m.travel
	o.sprint = at(m.sprint, T.top)
	o.cap = at(m.cap, T.cap)
	o.accel = at(m.accel, T.accel)
	o.wallRun = at(m.wallRun, T.wall)
	o.wallDrain = at(m.wallDrain, 0)
end

BUILD.leap = function(cfg, out, at)
	local m, o = cfg.mobility.leap, out.mobility.leap
	local T = m.travel
	o.apex = at(m.apex, m.apex * T.apex)
	-- the range that makes the leap's flat speed `top` over the taller arc (MoveMath.leapLaunch: range / air time),
	-- less the run's carry on top of it
	local airTime = 2 * math.sqrt(2 * cfg.airGravity * m.apex * T.apex) / cfg.airGravity
	o.range = at(m.range, (T.top - m.carry * cfg.caps.run) * airTime)
	o.climb.bound = at(m.climb.bound, T.climb)
	o.air.accel = at(m.air.accel, m.air.accel * 1.6)
	o.cap = at(math.max(cfg.caps.run, cfg.caps.glide), T.cap)
end

BUILD.acrobat = function(cfg, out, at)
	local m, o = cfg.mobility.acrobat, out.mobility.acrobat
	local T = m.travel
	-- everyone's sprint gain times sprintGain is the Acrobat's (MoveController.runSpeed)
	o.sprintGain = at(m.sprintGain, (T.top - m.run) / math.max(1, cfg.sprint.speed - cfg.run.speed))
	o.cap = at(m.cap, T.cap)
	o.wallRun = at(m.wallRun, T.top)
	o.glideForward = at(m.glideForward, T.glide)
	o.crawlBurst = at(m.crawlBurst, T.scurry)
	o.crawlDrain = at(m.crawlDrain, 0)
	o.airKeep = at(m.airKeep, 1)
	o.air.max = at(m.air.max, T.top)
	o.air.accel = at(m.air.accel, T.accel)
	o.flip.speed = at(m.flip.speed, T.top * 0.9)
end

BUILD.swing = function(cfg, out, at)
	local m, o = cfg.mobility.swing, out.mobility.swing
	local T = m.travel
	o.maxSpeed = at(m.maxSpeed, T.top)
	o.cap = at(m.cap, T.cap)
	o.drive = at(m.drive, T.drive)
	o.steer = at(m.steer, T.steer)
	o.align = at(m.align, T.align)
	o.reel = at(m.reel, T.reel)
	o.zip = at(m.zip, T.zip)
	o.release.cap = at(m.release.cap, T.release)
	o.release.lift = at(m.release.lift, 1)
	o.zipPop.up = at(m.zipPop.up, T.pop.up)
	o.zipPop.forward = at(m.zipPop.forward, T.pop.forward)
	o.yank.speed = at(m.yank.speed, T.yank.speed)
	o.yank.up = at(m.yank.up, T.yank.up)
end

local cache: { [any]: { [string]: any } } = setmetatable({}, { __mode = "k" }) :: any

-- The pick's Config.Move at momentum step `level` (0: cfg itself)
function Momentum.config(cfg: any, pick: string?, level: number): any
	local build = pick and BUILD[pick]
	if not build or level <= 0 or not cfg.momentum then
		return cfg
	end
	level = math.min(level, cfg.momentum.steps)
	local byCfg = cache[cfg]
	if not byCfg then
		byCfg = {}
		cache[cfg] = byCfg
	end
	local key = (pick :: string) .. "#" .. level
	local hit = byCfg[key]
	if hit then
		return hit
	end
	local k = level / cfg.momentum.steps
	local out = branch(cfg, BRANCH[pick :: string])
	-- everyone: a landing roll at travel speed keeps it (Config.Move.feel.roll), and so does opening a glide
	local T = cfg.mobility[pick :: string].travel
	out.glide = table.clone(cfg.glide)
	out.glide.forward += (T.top * cfg.momentum.glide - cfg.glide.forward) * k
	out.glide.cap += (T.cap - cfg.glide.cap) * k
	out.feel = table.clone(cfg.feel)
	out.feel.roll = table.clone(cfg.feel.roll)
	out.feel.roll.max += (T.top - cfg.feel.roll.max) * k
	out.feel.roll.keep += (1 - cfg.feel.roll.keep) * k
	out.feel.roll.carry = k
	build(cfg, out, function(a: number, b: number): number
		return a + (b - a) * k
	end)
	byCfg[key] = out
	return out
end

-- The pick's copy at full travel speed
function Momentum.full(cfg: any, pick: string?): any
	return Momentum.config(cfg, pick, if cfg.momentum then cfg.momentum.steps else 0)
end

-- A fight in the air (a long fall, a fling, a glide): the flat speed comes down with the hero's own numbers. cfg: the
-- copy it moves at now (it falls to the control one over fightFade), cap: that copy's speed cap (MoveMath.speedCap).
function Momentum.fightDrag(vx: number, vz: number, cap: number): (number, number)
	local flat = math.sqrt(vx * vx + vz * vz)
	if flat <= cap or flat < 1e-6 then
		return vx, vz
	end
	return vx / flat * cap, vz / flat * cap
end

---------------------------------------------------------------------------
-- The server's side
---------------------------------------------------------------------------

export type Guard = { open: number, fightFor: number }

function Momentum.newGuard(): Guard
	return { open = 1, fightFor = 0 }
end

-- One server sample: how far open the travel caps are (1 out of a fight). They open at once when a fight ends and
-- close `grace` s after one starts over `fade` s.
function Momentum.guardStep(cfg: any, g: Guard, fight: boolean, dt: number): number
	local G = cfg.momentum.guard
	if fight then
		g.fightFor += dt
		if g.fightFor > G.grace then
			g.open = math.max(0, g.open - dt / G.fade)
		end
	else
		g.fightFor = 0
		g.open = 1
	end
	return g.open
end

-- Is this a fight? since: seconds since the hero last cast or was hit; flagged: its PvP flag is up; held: something
-- keeps the control speeds on purpose (a time trial, a race, a story scene)
function Momentum.fighting(cfg: any, since: number, flagged: boolean, held: boolean): boolean
	local M = cfg.momentum
	return held or since < (if flagged then M.pvpFight else M.fight)
end

return Momentum
