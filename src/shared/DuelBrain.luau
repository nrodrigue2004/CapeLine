--!strict
-- DuelBrain: what an enemy hero does next (nate 2026-12-18: enemy superheroes "should fight like they have the camera
-- too ... make them smart"). Pure decisions from plain numbers, so Lune tests every choice; Shared.DuelSim carries
-- them out inside EnemySim. Numbers in Config.Duel.
-- * kit: its fighting kit from its power path's own abilities (Config.Abilities: the basic, the skills and the super,
--   sorted by shape into strikes, shots, heavy strikes, area moves, rushes and drops) and its robot's signature
--   moves (Radiant's dive is a drop, Bulwark's charge a rush and its slam an area move, Skylance's spear a shot), so
--   each fake keeps its own moves and every move is drawn as the path's real ability.
-- * decide: one choice from a View of the fight (distance, height, health, whether its hero just attacked, is
--   blocking, flying, swimming, how many heroes are near, whether it is stuck): block, dodge, counter, super,
--   retreat, rise, close, dash_in, combo, move (a kit move), strafe, backoff, hold, unstick, or keep (no new choice
--   yet). Reads of a hero's attack wait the tier's reaction time and happen once per attack; the rest of its thinking
--   waits its tier's think time; a seeded rng makes it varied and the tests repeatable.
-- * mobility (gaps129, 2026-12-19; Config.Duel.mobility, Shared.DuelMoves): with its pick (st.mob) it also chooses
--   "mob_close" (in from far off, or up onto its hero's roof), "mob_chase" (after a hero who runs), "mob_escape"
--   (losing: high and far), "mob_flank" (round to its hero's back or side), "mob_aerial" (an attack from the air)
--   and "mob_recover" (back in after a knockback), each on the pick's own cooldown, so a flyer, a speedster, a leaper,
--   an acrobat and a swinger each fight their own way.

local DuelBrain = {}

export type Move = {
	kind: string, -- "shot", "heavy", "blast", "rush", "drop" or "super"
	num: number?, -- the ability it is drawn as (Config.Abilities.byNum)
	cd: number,
	range: number,
	radius: number,
	width: number,
	coeff: number,
	aim: boolean?, -- a shot with a sighting line first (Skylance's spear)
	beam: boolean?, -- the super is a lane (a line or a beam), not a ring
}

export type Kit = {
	path: string,
	melee: boolean, -- its basic is a blow (it fights up close), else a shot (it keeps range)
	fly: boolean,
	strike: number?, -- the basic's ability number (its combo strikes are drawn as it)
	moves: { Move },
	super: Move?,
	parry: boolean, -- its path has a parry stance: its counters hit harder
}

export type View = {
	now: number,
	d: number, -- flat distance to its target
	dy: number, -- the target's height over it
	hp: number, -- its own health share
	thp: number?, -- its target's health share, when known
	air: boolean, -- the target is off the ground (flying, high up)
	water: boolean, -- the target is in the water
	myWater: boolean, -- it can go into the water (a sea robot)
	atk: number?, -- when the target last attacked (the sim clock)
	blk: boolean?, -- the target is blocking
	allies: number, -- other heroes near the fight
	canMove: boolean,
	stuck: boolean,
	los: boolean, -- nothing tall between it and its target
	-- (gaps129) its mobility's reads: its target running off, it was just knocked back, its target up on a roof
	flee: boolean?,
	knocked: boolean?,
	high: boolean?,
}

export type State = {
	kit: Kit,
	tier: any,
	pers: any,
	persName: string,
	rngState: number,
	nextThink: number,
	startAt: number,
	cool: { [string]: number },
	meter: number,
	seenAtk: number,
	counterUntil: number,
	retreatUntil: number,
	retreatReady: number,
	orbit: number, -- +1 or -1: the way it circles
	orbitFlip: number, -- when it next may change its way round
	last: string,
	mob: any?, -- (gaps129) its mobility kit (Shared.DuelMoves.kit), nil: none
}

local MELEE = { arc = true, cone = true }
local SHOTS = { bolt = true, chain = true, line = true, throw = true, beam = true }
local AREA = { nova = true, field = true }
local DROPS = { leap = true, launch = true }

-- a kit per Config, per robot config, per path (twin configs are cached tables, dresses share their suit's)
local kits: { [any]: { [any]: { [string]: Kit } } } = {}

local function move(D: any, kind: string, num: number?, range: number, radius: number, width: number): Move
	return {
		kind = kind,
		num = num,
		cd = D.cooldowns[kind] or 6,
		range = range,
		radius = radius,
		width = width,
		coeff = D.coeff[kind] or 1,
	}
end

local function has(moves: { Move }, kind: string): boolean
	for _, m in moves do
		if m.kind == kind then
			return true
		end
	end
	return false
end

-- Its fighting kit (see the header). path: its power path (a dress's own, else the robot's fake.path)
function DuelBrain.kit(Config: any, cfg: any, path: string?): Kit
	local p = path or (cfg.fake and cfg.fake.path) or "Volt"
	local byCfg = kits[Config]
	if not byCfg then
		byCfg = {}
		kits[Config] = byCfg
	end
	local byPath = byCfg[cfg]
	if not byPath then
		byPath = {}
		byCfg[cfg] = byPath
	end
	local hit = byPath[p]
	if hit then
		return hit
	end
	local D = Config.Duel
	local A = Config.Abilities
	local basic, superRow = nil, nil
	local rows = {}
	for _, row in A.list do
		if row.set == p and not row.weapon then
			if row.slot == "basic" and not basic then
				basic = row
			elseif row.slot == "super" and not superRow then
				superRow = row
			elseif row.slot == "skill" then
				table.insert(rows, row)
			end
		end
	end
	table.sort(rows, function(a, b)
		return a.num < b.num
	end)
	local moves: { Move } = {}
	-- the robot's own signature moves first, drawn as the path's nearest ability where it has one
	if cfg.dive then
		table.insert(moves, move(D, "drop", nil, 60, cfg.dive.radius or 11, 0))
	end
	if cfg.charge then
		table.insert(moves, move(D, "rush", nil, cfg.charge.range or 45, 0, cfg.charge.width or 5))
	end
	if cfg.fire and cfg.aim then
		local m = move(D, "shot", nil, cfg.attackRange or 90, 0, 0)
		m.aim = true
		table.insert(moves, m)
	end
	if cfg.slam or cfg.shockwave then
		table.insert(moves, move(D, "blast", nil, 0, (cfg.slam and cfg.slam.radius) or 12, 0))
	end
	local function shape(row: any): string?
		local s = row.shape
		local range = row.range or 0
		if s == "dash" then
			return "rush"
		elseif MELEE[s] and range <= 16 then
			return "heavy"
		elseif SHOTS[s] or (MELEE[s] and range > 16) then
			return "shot"
		elseif AREA[s] and (row.at == nil or row.at == "self") then
			return "blast"
		elseif DROPS[s] then
			return "drop"
		end
		return nil
	end
	for _, row in rows do
		local kind = shape(row)
		if kind then
			local existing: Move? = nil
			for _, m in moves do
				if m.kind == kind then
					existing = m
					break
				end
			end
			if existing then
				existing.num = existing.num or row.num -- a signature move takes the path's look
			else
				local range = math.clamp(row.range or 30, 10, 70)
				local radius = math.clamp(row.radius or row.range or 10, 6, 18)
				local width = math.clamp(row.width or 6, 4, 10)
				table.insert(moves, move(D, kind, row.num, range, radius, width))
			end
		end
	end
	local melee = basic ~= nil and MELEE[basic.shape] == true and (basic.range or 0) <= 16
	-- every fighter can poke from range and clear room round it: one made from its basic when the path has none
	if not has(moves, "shot") then
		table.insert(moves, move(D, "shot", if basic and not melee then basic.num else nil, 50, 0, 0))
	end
	if not has(moves, "blast") then
		table.insert(moves, move(D, "blast", nil, 0, 10, 0))
	end
	local parry = false
	for _, row in rows do
		if row.buff == "parry" then
			parry = true
		end
	end
	local sup: Move? = nil
	if superRow then
		local beam = SHOTS[superRow.shape] == true or (superRow.range or 0) > 30
		sup = move(D, "super", superRow.num, D.super.range, D.super.radius, D.super.width)
		sup.beam = beam
		sup.cd = 0
	end
	local kit: Kit = {
		path = p,
		melee = melee,
		fly = cfg.ai == "flyer" or cfg.flies == true,
		strike = basic and basic.num,
		moves = moves,
		super = sup,
		parry = parry,
	}
	byPath[p] = kit
	return kit
end

-- The tier for a level (Config.Duel.tiers)
function DuelBrain.tier(Config: any, level: number): any
	local rows = Config.Duel.tiers
	for _, row in rows do
		if level <= row.upTo then
			return row
		end
	end
	return rows[#rows]
end

function DuelBrain.new(Config: any, kit: Kit, level: number, pers: string?, seed: number, now: number): State
	local P = Config.Duel.personalities
	local name = if pers and P[pers] then pers else "balanced"
	return {
		kit = kit,
		tier = DuelBrain.tier(Config, level),
		pers = P[name],
		persName = name,
		rngState = (seed % 2147483646) + 1,
		nextThink = now + 0.3,
		startAt = now,
		cool = {},
		meter = 0,
		seenAtk = -math.huge,
		counterUntil = 0,
		retreatUntil = 0,
		retreatReady = now + 8,
		orbit = if seed % 2 == 0 then 1 else -1,
		orbitFlip = now + 2,
		last = "",
	}
end

-- a seeded number in [0, 1) (Park-Miller), so a fight replays the same in the tests
function DuelBrain.rand(st: State): number
	st.rngState = (st.rngState * 48271) % 2147483647
	return (st.rngState - 1) / 2147483646
end

function DuelBrain.ready(st: State, kind: string, now: number): boolean
	return now >= (st.cool[kind] or -math.huge)
end

function DuelBrain.spend(st: State, kind: string, cd: number, now: number)
	st.cool[kind] = now + cd
end

-- Its preferred spacing (studs) for its kit and personality
function DuelBrain.spacing(Config: any, st: State): number
	local R = Config.Duel.ranges
	return (if st.kit.melee then R.melee else R.ranged) * (st.pers.range or 1)
end

-- The super's meter: damage dealt and taken (shares of its own max health) and time fighting fill it
function DuelBrain.feed(Config: any, st: State, dealtShare: number, takenShare: number, dt: number)
	local M = Config.Duel.meter
	st.meter = math.min(1, st.meter + dealtShare * M.dealt + takenShare * M.taken + dt * M.perSecond)
end

local function find(st: State, kind: string, now: number, d: number): Move?
	for _, m in st.kit.moves do
		if m.kind == kind and DuelBrain.ready(st, kind, now) then
			if kind == "blast" then
				if d <= m.radius + 1 then
					return m
				end
			elseif kind == "rush" then
				if d >= 10 and d <= m.range then
					return m
				end
			elseif kind == "drop" then
				if d >= 12 and d <= m.range then
					return m
				end
			elseif kind == "heavy" then
				if d <= 9 then
					return m
				end
			elseif d <= m.range then
				return m
			end
		end
	end
	return nil
end
DuelBrain.find = find

-- One choice (see the header). Returns the action and the kit move it uses (for "move" and "super").
function DuelBrain.decide(Config: any, st: State, v: View): (string, Move?)
	local D = Config.Duel
	local T, P = st.tier, st.pers
	local now = v.now
	local losing = v.hp <= math.max(0.2, P.retreat or 0.3)
	local winning = v.thp ~= nil and v.thp < 0.3 and v.hp > 0.5
	if v.stuck and v.canMove then
		return "unstick", nil
	end
	local M = st.mob
	-- (gaps129) knocked back: its mobility gets it back in (in the air, or once it has landed)
	if v.knocked and M and v.canMove then
		return "mob_recover", nil
	end
	-- a hero's attack, read after the tier's reaction time and only once
	if v.atk and v.atk > st.seenAtk and now - v.atk >= T.react and v.d <= 24 then
		st.seenAtk = v.atk
		if now - v.atk <= T.react + 0.45 then
			local r = DuelBrain.rand(st)
			local pb = math.clamp(T.block + (P.block or 0) + (if losing then 0.12 else 0), 0, 0.85)
			local pd = math.clamp(T.dodge + (P.dodge or 0), 0, 0.8)
			if r < pb and DuelBrain.ready(st, "block", now) then
				return "block", nil
			elseif r < pb + pd and v.canMove and DuelBrain.ready(st, "dodge", now) then
				return "dodge", nil
			end
		end
	end
	if st.counterUntil > now then
		st.counterUntil = 0
		return "counter", nil
	end
	if now < st.nextThink then
		return "keep", nil
	end
	st.nextThink = now + T.think * (0.8 + 0.4 * DuelBrain.rand(st))
	local r = DuelBrain.rand(st)
	-- the super: full meter, a clear line, in reach, and not in its first seconds
	local S = st.kit.super
	if
		S
		and st.meter >= 1
		and v.los
		and now - st.startAt >= D.meter.firstAfter
		and v.d <= (if S.beam then S.range else S.radius + 6)
		and (not v.air or S.beam or st.kit.fly)
		and (not v.water or S.beam)
	then
		return "super", S
	end
	-- losing: it backs off once in a while to catch its breath (shots from range, more blocks), with its mobility
	-- when it can (a flyer climbs away, a leaper bounds onto a roof, a swinger zips up one, a speedster is gone)
	if losing and now >= st.retreatReady and v.canMove then
		st.retreatUntil = now + 2.6
		st.retreatReady = now + 12
		if M and DuelBrain.ready(st, "mob", now) then
			return "mob_escape", nil
		end
		return "retreat", nil
	end
	if now < st.retreatUntil then
		local m = find(st, "shot", now, v.d)
		if m and v.los then
			return "move", m
		end
		return "backoff", nil
	end
	-- its hero in the water and it cannot swim: it holds the shore and shoots
	if v.water and not v.myWater then
		local m = find(st, "shot", now, v.d)
		if m and v.los then
			return "move", m
		end
		return "hold", nil
	end
	local mobReady = M ~= nil and v.canMove and DuelBrain.ready(st, "mob", now)
	local A = M and M.aerial
	local press0 = math.clamp(T.press + (P.press or 0), 0.05, 0.95)
	-- its hero in the air: a flier goes up after it; a ground fighter jumps up at it when its pick reaches that high
	-- (a leap, a flip kick, a swing kick), else shoots or waits under it
	if
		v.air
		and not st.kit.fly
		and M
		and A
		and mobReady
		and DuelBrain.ready(st, "aerial", now)
		and v.dy <= M.reachUp
		and v.d <= A.max
		and r < press0 + 0.15
	then
		return "mob_aerial", nil
	end
	-- its hero up on a roof: its mobility takes it up there (a leap, a wall run, a zip, a climb)
	if v.high and not v.air and not st.kit.fly and mobReady and v.dy <= (M :: any).reachUp then
		return "mob_close", nil
	end
	if v.air and not st.kit.fly then
		local m = find(st, "shot", now, v.d + math.abs(v.dy))
		if m and v.los then
			return "move", m
		end
		return "strafe", nil
	end
	if v.air and st.kit.fly and math.abs(v.dy) > 6 then
		return "rise", nil
	end
	local press = math.clamp(
		T.press
			+ (P.press or 0)
			+ (if winning then 0.2 else 0)
			- (if losing then 0.15 else 0)
			- (if v.allies > 1 then 0.1 else 0),
		0.05,
		0.95
	)
	-- a second hero in the fight: area moves first, and more room
	if v.allies > 1 then
		local m = find(st, "blast", now, v.d)
		if m and r < 0.6 then
			return "move", m
		end
	end
	if v.d > D.ranges.far then
		if mobReady then
			return if v.flee then "mob_chase" else "mob_close", nil
		end
		return "close", nil
	end
	-- its hero running off: run it down with its mobility, else after it on foot (never standing there firing)
	if v.flee and M and v.d > math.max(DuelBrain.spacing(Config, st) * 1.3, M.closeFrom) then
		if mobReady then
			return "mob_chase", nil
		end
		if v.canMove then
			return "close", nil
		end
	end
	local pref = DuelBrain.spacing(Config, st)
	if v.d <= D.ranges.strike + 0.5 then
		if v.blk then
			local m = find(st, "heavy", now, v.d) or find(st, "blast", now, v.d)
			if m then
				return "move", m
			end
			if DuelBrain.ready(st, "dash", now) and r < 0.5 then
				return "backoff", nil
			end
		end
		local m = find(st, "blast", now, v.d)
		if m and r < (P.area or 0.3) * 0.5 then
			return "move", m
		end
		-- (gaps129) up close, now and then round to its hero's back with its mobility before the next combo
		if
			mobReady
			and not v.flee
			and DuelBrain.rand(st) < (M :: any).flank * 0.35 + (if P.flank then 0.15 else 0)
		then
			return "mob_flank", nil
		end
		if st.kit.melee or r < press * 0.5 then
			if r < press + 0.25 then
				return "combo", nil
			end
		end
		if DuelBrain.ready(st, "dash", now) then
			return "backoff", nil
		end
		return "strafe", nil
	end
	-- a ranged fighter at its spacing: a volley of its basic's shots, like a player firing at a locked target, and
	-- (gaps129) a restless pick moves first now and then: in from the air when it can, else round to its side
	if not st.kit.melee and v.los and v.d <= pref * 1.6 and r < press + 0.2 then
		if M and mobReady and DuelBrain.rand(st) < M.restless then
			if
				A
				and DuelBrain.ready(st, "aerial", now)
				and v.d >= A.min
				and v.d <= A.max
				and DuelBrain.rand(st) < (A.rate or 0.6)
			then
				return "mob_aerial", nil
			end
			if not v.flee then
				return "mob_flank", nil
			end
		end
		return "combo", nil
	end
	-- (gaps129) mid range: an attack from the air when its pick has one, or round to its hero's side or back
	if
		M
		and A
		and mobReady
		and v.los
		and DuelBrain.ready(st, "aerial", now)
		and v.d >= A.min
		and v.d <= A.max
		and DuelBrain.rand(st) < press * (A.rate or 0.6)
	then
		return "mob_aerial", nil
	end
	if
		M
		and mobReady
		and not v.flee
		and v.d >= 5
		and v.d <= 42
		and DuelBrain.rand(st) < (M.flank or 0.3) * 0.6 + (if P.flank then 0.25 else 0)
	then
		return "mob_flank", nil
	end
	-- mid range: a move that fits, else it goes in or keeps its spacing
	local options = {}
	local rush = find(st, "rush", now, v.d)
	if rush and r < press then
		table.insert(options, rush)
	end
	local drop = find(st, "drop", now, v.d)
	if drop and r < press then
		table.insert(options, drop)
	end
	local shot = find(st, "shot", now, v.d)
	if shot and v.los and DuelBrain.rand(st) < (P.poke or 0.35) + (if st.kit.melee then 0 else 0.35) then
		table.insert(options, shot)
	end
	if #options > 0 then
		return "move", options[1 + math.floor(DuelBrain.rand(st) * #options) % #options]
	end
	if st.kit.melee and DuelBrain.rand(st) < press then
		if v.d <= D.dash.dist + D.ranges.strike and DuelBrain.ready(st, "dash", now) and v.canMove then
			return "dash_in", nil
		end
		if mobReady and v.d > ((M :: any).closeFrom or 26) then
			return "mob_close", nil
		end
		return "close", nil
	end
	if v.d > pref * 1.6 then
		if mobReady and v.d > pref * 2.2 then
			return "mob_close", nil
		end
		return "close", nil
	elseif v.d < pref * 0.6 and DuelBrain.ready(st, "dash", now) then
		return "backoff", nil
	end
	return "strafe", nil
end

return DuelBrain
