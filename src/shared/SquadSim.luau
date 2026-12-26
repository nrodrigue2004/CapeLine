--!strict
-- SquadSim: the robots' squad brain on the duel brain's principles (2026-12-18, nate: "i want our ai to be like real
-- players"). Every plain robot keeps its own type's brain (Shared.EnemySim: brutes, snipers, medics and the rest);
-- this layer sits round it so a pack fights like players who can see each other:
-- * navigation: a robot blocked by a building or a carriage keeps to one side as it goes round (no swapping sides
--   every step against a wall), and one that has gone nowhere for a moment while it wants to move takes a detour
-- * no idling: one with a hero to fight that has neither moved nor started an attack for idle.after s steps round
--   its hero (a strafe) before its brain picks again
-- * flanking: robots on the same hero spread round it (each keeps flank.spread degrees from the next, seen from
--   the hero), so a pack surrounds rather than queues
-- * reacting to hits: a hit from behind turns it round at once; a ranged robot hurt hard looks for cover (a spot
--   near it the hero cannot see, behind a building, a carriage or a wall) and holds there a moment before it
--   steps out again, else it sidesteps
-- * fair aim: a shot aims where its hero was a reaction time ago, leading by part of the hero's motion and with a
--   small spread (by level: aim.react, aim.lead, aim.spread), so a hero who moves can beat it and one who stands
--   still gets hit; close up a robot tracks faster (a player flicks onto a target in their face)
-- Bound to EnemySim's helpers (walk, groundClear, lineClear) by SquadSim.bind. Pure: no Roblox instances, so Lune
-- tests it (tests/squad_test.luau measures idle time, stuck time and the close-range miss rate).

local DifficultyRules = if script
	then require(script.Parent.DifficultyRules)
	else (require :: any)("./DifficultyRules")
local SquadSim = {}

local H: any = nil
function SquadSim.bind(helpers: any)
	H = helpers
end

local RANGED = { sniper = true, captain = true, bomber = true, medic = true, flyer = true }
SquadSim.RANGED = RANGED

-- Is robot e on the squad brain? Plain robots only: never a boss, an enemy hero (the duel brain), a fake, a sentry,
-- a story-scripted robot or one held in a story's room
function SquadSim.on(sim: any, e: any): boolean
	local B = sim.config.Enemies.brain
	if not B or not B.on then
		return false
	end
	return not (e.duel or e.boss or e.cfg.boss or e.cfg.fake or e.ai == "sentry" or e.noDash or e.scripted)
end

local function dist2(ax: number, az: number, bx: number, bz: number): number
	local dx, dz = ax - bx, az - bz
	return math.sqrt(dx * dx + dz * dz)
end

local function wrap(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end

-- ---------------------------------------------------------------- the heroes' recent paths (for fair aim)
-- sim.trails[heroId]: { t, x, y, z } samples over the last second, newest last
function SquadSim.track(sim: any, heroes: { any })
	local trails = sim.trails
	if not trails then
		trails = {}
		sim.trails = trails
	end
	local now = sim.now
	for _, h in heroes do
		if h.alive ~= false then
			local list = trails[h.id]
			if not list then
				list = {}
				trails[h.id] = list
			end
			local last = list[#list]
			if not last or now - last[1] >= 1 / 30 then
				table.insert(list, { now, h.x, h.y, h.z })
			end
			while #list > 2 and now - list[1][1] > 1.0 do
				table.remove(list, 1)
			end
		end
	end
end

-- Where hero h was at time t (between its samples), or its newest
local function posAt(list: { any }, t: number): (number, number, number)
	local n = #list
	if n == 0 then
		return 0, 0, 0
	end
	if t >= list[n][1] then
		return list[n][2], list[n][3], list[n][4]
	end
	for i = n, 2, -1 do
		local a, b = list[i - 1], list[i]
		if t >= a[1] then
			local f = (t - a[1]) / math.max(b[1] - a[1], 1e-4)
			return a[2] + (b[2] - a[2]) * f, a[3] + (b[3] - a[3]) * f, a[4] + (b[4] - a[4]) * f
		end
	end
	return list[1][2], list[1][3], list[1][4]
end

-- The aim skill a robot of level `level` has (react s, lead share, spread degrees)
function SquadSim.skill(config: any, level: number): (number, number, number)
	local A = config.Enemies.brain.aim
	local f = math.clamp((level - 1) / math.max(A.atLevel - 1, 1), 0, 1)
	local quick = DifficultyRules.brain(config, level) -- (2026-12-25, Config.Difficulty)
	return (A.react[1] + (A.react[2] - A.react[1]) * f) * quick,
		A.lead[1] + (A.lead[2] - A.lead[1]) * f,
		A.spread[1] + (A.spread[2] - A.spread[1]) * f
end

-- The point robot e's shot at (tx, ty, tz) really aims at: when that point is its hero (a robot aims at its hero),
-- where that hero was a reaction time ago, led by part of its motion over the shot's flight, with a little spread.
-- Any other point (a laser's locked spot, a lob's landing) is kept, and a Sniper's laser (its own lock) or a Bomber's
-- lob (a spot) keep their own aim.
local OWN_AIM = { sniper = true, bomber = true }
function SquadSim.aim(
	sim: any,
	e: any,
	tx: number,
	ty: number,
	tz: number,
	speed: number
): (number, number, number)
	if not SquadSim.on(sim, e) or not e.target or not sim.trails or OWN_AIM[e.ai] then
		return tx, ty, tz
	end
	local list = sim.trails[e.target]
	if not list or #list < 2 then
		return tx, ty, tz
	end
	local nx, _, nz = list[#list][2], list[#list][3], list[#list][4]
	if dist2(nx, nz, tx, tz) > 1.5 then
		return tx, ty, tz -- not its hero's spot: kept as given
	end
	local B = sim.config.Enemies.brain.aim
	local react, lead, spread = SquadSim.skill(sim.config, e.level or 1)
	local d = dist2(e.x, e.z, tx, tz)
	if d < B.close then
		react *= B.closeReact -- close up: it tracks faster
	end
	local now = sim.now
	local px, py, pz = posAt(list, now - react)
	local qx, _, qz = posAt(list, now - react - 0.15)
	local vx, vz = (px - qx) / 0.15, (pz - qz) / 0.15
	local tof = d / math.max(speed, 1)
	local ax, az = px + vx * (react + tof) * lead, pz + vz * (react + tof) * lead
	-- the spread: a turn of up to `spread` degrees either way about the robot
	local a = math.rad((sim.rngNext() - 0.5) * 2 * spread)
	local ox, oz = ax - e.x, az - e.z
	ax, az = e.x + ox * math.cos(a) - oz * math.sin(a), e.z + ox * math.sin(a) + oz * math.cos(a)
	return ax, py + (ty - list[#list][3]), az
end

-- ---------------------------------------------------------------- navigation
-- Walk e toward (tx, tz) keeping to its chosen side round whatever blocks it: the turns tried are the straight
-- line, then its side's 45, 90 and 135 degrees before the other side's (EnemySim's walk tries both by turns)
local SIDE = { [1] = { 0, 45, 90, 135, -45, -90, -135 }, [-1] = { 0, -45, -90, -135, 45, 90, 135 } }
function SquadSim.turns(e: any): { number }?
	local s = e.navSide
	if s and e.navUntil and e.navUntil > (e.lastTick or 0) then
		return SIDE[s]
	end
	return nil
end

-- Called by EnemySim's walk when the straight line was blocked and it went `turn` degrees: keep that side a while
function SquadSim.blocked(sim: any, e: any, turn: number)
	if turn ~= 0 then
		e.navSide = if turn > 0 then 1 else -1
		e.navUntil = sim.now + sim.config.Enemies.brain.nav.keepSide
	end
end

-- ---------------------------------------------------------------- the squad: who else is on this hero
local function mates(sim: any, e: any): { any }
	local out = {}
	for _, o in sim.enemies do
		if o ~= e and o.alive and o.target == e.target and o.solo == e.solo and not o.duel then
			table.insert(out, o)
		end
	end
	return out
end

local function busy(e: any, now: number): boolean
	return (e.windupUntil or 0) > now
		or (e.aimUntil or 0) > now
		or (e.lungeUntil or 0) > now
		or (e.plantUntil or 0) > now
		or (e.burstLeft or 0) > 0
		or (e.braceUntil ~= nil and e.braceUntil > now)
		or e.tv ~= nil
end

-- A cover spot near e that hero h cannot see (or nil): rings round e, nearest first, on open floor
local function coverSpot(sim: any, e: any, h: any): (number?, number?)
	local C = sim.config.Enemies.brain.cover
	local floor = sim.heightAt(e.x, e.z, e.y)
	for _, r in C.rings do
		local best, bx, bz = math.huge, nil, nil
		for k = 0, C.around - 1 do
			local a = k / C.around * math.pi * 2
			local x, z = e.x + math.cos(a) * r, e.z + math.sin(a) * r
			local g = sim.heightAt(x, z, e.y)
			if math.abs(g - floor) < 1.5 and (not e.bounds or H.inBounds(e, x, z)) then
				-- hidden: the hero's eye to the robot's chest is blocked at that spot
				if not H.lineClear(sim, h.x, h.y + 1.5, h.z, x, g + 2.5, z) then
					local d = dist2(x, z, h.x, h.z)
					if d < best then
						best, bx, bz = d, x, z
					end
				end
			end
		end
		if bx then
			return bx, bz
		end
	end
	return nil, nil
end

-- A hit on e (EnemySim.damage, after it lands): it turns to a hit from behind, and a ranged robot hurt hard takes
-- cover (or sidesteps)
function SquadSim.hurt(sim: any, e: any, dealt: number, fromX: number?, fromZ: number?)
	if not SquadSim.on(sim, e) or not fromX or not fromZ or dealt <= 0 or dealt == math.huge then
		return
	end
	local R = sim.config.Enemies.brain.react
	local now = sim.now
	-- from behind: it spins round to face its attacker (a player turns to what hit them)
	-- (EnemySim's yaw: 0 faces -z, facing = (-sin yaw, -cos yaw))
	local fx, fz = -math.sin(e.yaw or 0), -math.cos(e.yaw or 0)
	local tx, tz = fromX - e.x, fromZ - e.z
	local l = math.sqrt(tx * tx + tz * tz)
	if l > 0.5 and (fx * tx + fz * tz) / l < math.cos(math.rad(R.behind)) then
		e.yaw = math.atan2(-tx, -tz)
		e.turnedAt = now
	end
	e.sqHurt = (if (e.sqHurtAt or 0) > now - R.window then e.sqHurt or 0 else 0)
		+ dealt / math.max(e.maxHealth, 1)
	e.sqHurtAt = now
	if not RANGED[e.ai] or (e.sqReactReady or 0) > now then
		return
	end
	local C = sim.config.Enemies.brain.cover
	if e.sqHurt >= C.hurt and e.ai ~= "flyer" then
		e.sqReactReady = now + C.every
		e.sqWantCover = true
	elseif sim.rngNext() < R.dodge * select(2, DifficultyRules.brain(sim.config, e.level)) then
		e.sqReactReady = now + R.every
		local s = if sim.rngNext() < 0.5 then 1 else -1
		e.sqDodge = { side = s, untilT = now + R.dodgeTime, fx = fromX, fz = fromZ }
	end
end

-- Before its type's brain: a dodge, a run to cover, a hold in cover, a reposition. True when it handled this tick.
function SquadSim.pre(sim: any, e: any, h: any?, speed: number, canMove: boolean, dt: number): boolean
	if not SquadSim.on(sim, e) or not h or not canMove or speed <= 0 then
		return false
	end
	local B = sim.config.Enemies.brain
	local now = sim.now
	local flyer = e.ai == "flyer"
	-- a sidestep from a hit
	local dg = e.sqDodge
	if dg then
		if dg.untilT <= now then
			e.sqDodge = nil
		elseif not flyer then
			local dx, dz = e.x - dg.fx, e.z - dg.fz
			local l = math.max(math.sqrt(dx * dx + dz * dz), 0.1)
			local sx, sz = -dz / l * dg.side, dx / l * dg.side
			H.walk(sim, e, e.x + sx * 6, e.z + sz * 6, speed * B.react.dodgeSpeed, dt)
			return true
		end
	end
	-- cover: find it, run to it, hold, then step out (the type's brain takes over again)
	if e.sqWantCover then
		e.sqWantCover = nil
		local cx, cz = coverSpot(sim, e, h)
		if cx and cz then
			e.sqCover = { x = cx, z = cz, untilT = now + B.cover.run + B.cover.hold }
			e.windupUntil = 0
			e.aimUntil = 0
			e.burstLeft = 0
		end
	end
	local cv = e.sqCover
	if cv then
		if cv.untilT <= now then
			e.sqCover = nil
		else
			if dist2(e.x, e.z, cv.x, cv.z) > 1 then
				H.walk(sim, e, cv.x, cv.z, speed * B.cover.speed, dt)
			else
				e.yaw = math.atan2(-(h.x - e.x), -(h.z - e.z))
			end
			return true
		end
	end
	-- a reposition round its hero (from the idle rule, post)
	local rp = e.sqRepos
	if rp then
		if rp.untilT <= now then
			e.sqRepos = nil
		elseif not busy(e, now) then
			local dx, dz = e.x - h.x, e.z - h.z
			local l = math.max(math.sqrt(dx * dx + dz * dz), 0.1)
			local a = math.atan2(dz, dx) + rp.side * (B.idle.arc / math.max(l, 4)) * speed * dt
			local tx, tz = h.x + math.cos(a) * l, h.z + math.sin(a) * l
			if flyer then
				H.moveToward(sim, e, tx, e.y, tz, speed, dt)
			elseif H.walk(sim, e, tx, tz, speed, dt) < 0.01 then
				rp.side = -rp.side -- blocked that way: round the other way
				e.sqLosSide = rp.side
			end
			return true
		end
	end
	return false
end

-- Can e see h: the line between them clear of buildings, looked at every 4 studs (at most 12 looks: a coarse
-- version of EnemySim.lineClear, cheap enough for every gunner a few times a second)
local function sees(sim: any, e: any, h: any): boolean
	local ax, ay, az = e.x, e.y + 1, e.z
	local dx, dy, dz = h.x - ax, h.y + 1.5 - ay, h.z - az
	local len = math.sqrt(dx * dx + dy * dy + dz * dz)
	local n = math.clamp(math.ceil(len / 4), 2, 12)
	for k = 1, n - 1 do
		local t = k / n
		local y = ay + dy * t
		if y < sim.heightAt(ax + dx * t, az + dz * t, y) then
			return false
		end
	end
	return true
end

-- The scan (a few times a second): a gunner its hero is hidden from (a building between them) moves round till it
-- can see it, as a player would; and the flank: a mate too close in angle round the hero sets which way round it
-- steps (flankStep moves it every tick)
local function scan(sim: any, e: any, h: any, acting: boolean)
	local B = sim.config.Enemies.brain
	local now = sim.now
	if RANGED[e.ai] and not acting and not e.sqRepos then
		if sees(sim, e, h) then
			e.sqSeenAt = now
		elseif now - (e.sqSeenAt or now) > B.idle.blind then
			e.sqRepos = { side = e.sqLosSide or 1, untilT = now + B.idle.step * 1.5 }
			e.sqSeenAt = now
		end
	end
	-- (a Swarmer pack spreads round its hero by its own golden angle; a flyer has the air)
	e.sqFlank = nil
	-- (in reach between blows still counts: it circles its hero as it hits, staying in reach)
	if busy(e, now) or e.sqCover or e.sqRepos or e.ai == "flyer" or e.ai == "swarm" then
		return
	end
	local F = B.flank
	local my = math.atan2(e.z - h.z, e.x - h.x)
	if dist2(e.x, e.z, h.x, h.z) > F.within then
		return
	end
	local push = 0
	for _, o in mates(sim, e) do
		if dist2(o.x, o.z, h.x, h.z) <= F.within then
			local diff = wrap(my - math.atan2(o.z - h.z, o.x - h.x))
			if math.abs(diff) < math.rad(F.spread) then
				push += if diff > 0 then 1 elseif diff < 0 then -1 elseif e.id > o.id then 1 else -1
			end
		end
	end
	e.sqFlank = if push > 0 then 1 elseif push < 0 then -1 else nil
end

local function flankStep(sim: any, e: any, h: any, speed: number, dt: number)
	local s = e.sqFlank
	if not s or busy(e, sim.now) or e.sqRepos then
		return
	end
	-- every other tick, a double step (the ground reads the robot tick's budget counts, halved)
	e.sqOdd = not e.sqOdd
	if e.sqOdd then
		return
	end
	-- one step along its circle if that way is clear (no searching round: a blocked flank just waits for the next scan)
	local F = sim.config.Enemies.brain.flank
	local dx, dz = e.x - h.x, e.z - h.z
	local l = math.max(math.sqrt(dx * dx + dz * dz), 0.1)
	local ux, uz = -dz / l * s, dx / l * s
	local step = F.speed * speed * dt * 2 * DifficultyRules.flank(sim.config, e.level) -- (2026-12-25)
	if H.groundClear(sim, e, ux, uz, step) then
		e.x += ux * step
		e.z += uz * step
		e.y = sim.heightAt(e.x, e.z, e.y) + H.halfHeight(e.cfg)
	else
		e.sqFlank = nil
	end
end

-- After its type's brain: the idle check (a reposition next tick) and the flank spread
function SquadSim.post(sim: any, e: any, h: any?, speed: number, canMove: boolean, dt: number)
	if not SquadSim.on(sim, e) then
		return
	end
	local now = sim.now
	local B = sim.config.Enemies.brain
	-- how long it has stood (or hung) still on this hero
	local mv = dist2(e.x, e.z, e.sqPx or e.x, e.sqPz or e.z) + math.abs(e.y - (e.sqPy or e.y))
	e.sqPx, e.sqPy, e.sqPz = e.x, e.y, e.z
	local stats = sim.squadStats
	if not h or not canMove or speed <= 0 then
		e.sqStillSince = now
		return
	end
	-- (a melee robot at its hero in its attack range is fighting even between blows)
	local reach = (e.cfg.attackRange or 0) + 2
	local inReach = not RANGED[e.ai] and dist2(e.x, e.z, h.x, h.z) <= reach
	local acting = busy(e, now) or (e.sqCover ~= nil) or inReach
	if mv >= 0.05 or acting or not e.sqStillSince then
		e.sqStillSince = now
	end
	local still = now - e.sqStillSince
	if stats then
		stats.fighting += dt
		if still > 0.5 then
			stats.idle += dt
		end
	end
	-- blocked on its way (it has stood still without acting for nav.flip s): round the other side instead
	if still > B.nav.flip and e.navSide then
		e.navSide = -e.navSide
		e.navUntil = now + B.nav.keepSide * 1.5
	end
	if still > B.idle.after and not e.sqRepos then
		e.sqRepos = { side = if sim.rngNext() < 0.5 then 1 else -1, untilT = now + B.idle.step }
		e.sqStillSince = now
	end
	-- what looks at the world (sight lines, mates round the hero) runs a few times a second, not every tick
	if now >= (e.sqScanAt or 0) then
		e.sqScanAt = now + B.scan
		scan(sim, e, h, acting)
	end
	flankStep(sim, e, h, speed, dt)
end

return SquadSim
