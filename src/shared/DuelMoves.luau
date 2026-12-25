--!strict
-- DuelMoves: an enemy hero's mobility (gaps129, 2026-12-19; nate: "the superheroes dont share any mobility powers
-- ... you have to make them fight differently"). Every enemy hero moves with one of the players' own picks
-- (Config.Move.mobilityOrder: Flight, Super-speed, Leaping, Acrobat, Swing) at the players' own speeds, heights and
-- reaches (times Config.Duel.mobility's pace), and Shared.DuelBrain uses it to close in, get away, go round to a
-- hero's side or back, attack from the air, run down a hero who runs and get back in after a knockback.
-- Pure: it plans a move as legs over the real ground (sim.heightAt, ceilingAt, water: every leg is checked clear
-- before it starts, so nothing passes through a building), inside the robot's room (Enemy.bounds) and its duel's
-- area; Shared.DuelSim carries a plan out tick by tick, lands its strike and tells every device (a "travel" event:
-- the pick's clip, the swing's line to its real anchor, the wall run up the real wall).
-- * kit: the pick's numbers from Config.Move (and the pick for a robot: its own `mob`, its config's, a flyer's
--   flight, else its path's in Config.Duel.mobility.byPath).
-- * plan: one move for a use ("close", "chase", "escape", "flank", "aerial", "recover") or nil when there is no
--   way (a wall too tall, no roof, the edge of its room): the brain then walks or shoots instead.
-- * at: where a plan has it at a time (the legs: straight lines with an arc over them, or a dip under them for a
--   swing), the same sum DuelSim moves it by and the tests read.

local DuelMoves = {}

export type Leg = {
	x0: number,
	y0: number,
	z0: number,
	x1: number,
	y1: number,
	z1: number,
	dur: number,
	arc: number, -- studs over the straight line at its middle (a jump); under it when negative (a swing's dip)
	ground: boolean?, -- a run along the floor (its height follows the floor)
}

export type Hop = {
	kind: string, -- the travel look every device plays (EnemySim.TRAVEL_KINDS)
	use: string,
	legs: { Leg },
	total: number,
	wind: number,
	t0: number, -- when it leaves (after its wind-up)
	ax: number?, -- a swing's or zip's anchor (a real roof edge, or the sky line)
	ay: number?,
	az: number?,
	strike: { at: number, radius: number, coeff: string, smash: string? }?,
	struck: boolean?,
	seen: number?,
	warnAt: { number }?, -- the landing ring's spot for a strike
}

export type Kit = {
	pick: string,
	look: string, -- its arcs' travel look ("leap", or "swoop" for a flying pick on a suit that cannot fly)
	fly: boolean,
	every: number,
	flank: number,
	reachUp: number,
	closeFrom: number, -- studs out it goes in with its mobility rather than on foot
	restless: number, -- the chance it moves before a volley or combo
	run: number, -- its run (studs/s) when it closes on foot or in the air
	aerial: any,
	escape: any,
	recover: any,
	g: number,
	-- the pick's own numbers (only the ones it has)
	boost: number?,
	climb: number?,
	hover: number?,
	wall: number?,
	hopUp: number?,
	orbit: number?,
	orbitR: number?,
	apex: number?,
	range: number?,
	arcMin: number?,
	arcMax: number?,
	jumpH: number?,
	jumps: number?,
	flipDist: number?,
	flipTime: number?,
	swing: number?,
	zip: number?,
	popUp: number?,
	popOut: number?,
	sag: number?,
	skyUp: number?,
	skySpeed: number?,
}

local USES = { close = true, chase = true, escape = true, flank = true, aerial = true, recover = true }
DuelMoves.USES = USES

local FLY_CLEAR = 4 -- a flier keeps this far over a roof (EnemySim's FLY_FLOOR)

-- The pick for a robot: opts' mob, its config's own, flight for a flying suit, its path's, else leap
function DuelMoves.pickFor(
	Config: any,
	cfg: any,
	path: string?,
	mob: string?,
	flies: boolean
): (string, string)
	local D = Config.Duel.mobility
	local picks = Config.Move.mobility
	local p: string
	if flies then
		p = "flight"
	elseif mob and picks[mob] then
		p = mob
	elseif cfg.mob and picks[cfg.mob] then
		p = cfg.mob
	else
		p = (path and D.byPath[path]) or "leap"
	end
	local look = p
	if not flies and D.grounded[p] then
		p = D.grounded[p] -- a flying pick on a suit that cannot fly: its leaps, drawn as swoops
		look = "swoop"
	elseif p == "leap" then
		look = "leap"
	end
	return p, look
end

local kits: { [any]: { [string]: Kit } } = {}

-- The pick's kit (numbers from Config.Move, times its pace)
function DuelMoves.kit(Config: any, pick: string, look: string?, flies: boolean?): Kit
	local byCfg = kits[Config]
	if not byCfg then
		byCfg = {}
		kits[Config] = byCfg
	end
	local key = pick .. "|" .. (look or "") .. (if flies then "|f" else "")
	local hit = byCfg[key]
	if hit then
		return hit
	end
	local D = Config.Duel.mobility
	local Mv = Config.Move
	local row = D.kits[pick]
	local pace = row.pace or 1
	local k: Kit = {
		pick = pick,
		look = if pick == "flight" then "swoop" elseif pick == "leap" then (look or "leap") else pick,
		fly = pick == "flight" and flies == true,
		every = row.every or D.every,
		flank = row.flank or 0.3,
		reachUp = row.reachUp or 60,
		closeFrom = row.closeFrom or 26,
		restless = row.restless or 0.3,
		run = Mv.sprint.speed,
		aerial = row.aerial,
		escape = row.escape,
		recover = row.recover,
		g = Mv.airGravity,
	}
	if look == "swoop" and pick == "leap" then
		k.look = "swoop"
	end
	if pick == "flight" then
		k.run = Mv.flight.cruise * pace
		k.boost = Mv.flight.boost * pace
		k.climb = Mv.flight.up
		k.hover = row.hover
	elseif pick == "speed" then
		local S = Mv.mobility.speed
		k.run = S.sprint * pace
		k.wall = S.wallRun * pace
		k.hopUp = S.hop.up
		k.orbit = row.orbit
		k.orbitR = row.orbitR
	elseif pick == "leap" then
		local L = Mv.mobility.leap
		k.apex = L.apex
		k.range = L.range
		k.arcMin = row.arc.min
		k.arcMax = math.min(row.arc.max, L.apex)
		k.aerial = table.clone(row.aerial)
		k.aerial.radius = L.pound.radius -- the real ground pound
		k.reachUp = math.min(k.reachUp, L.apex)
	elseif pick == "acrobat" then
		local A = Mv.mobility.acrobat
		k.jumpH = A.jump * A.jump / (2 * Mv.airGravity)
		k.jumps = A.jumps + 1 -- the jump off the ground and its air jumps
		k.flipDist = A.flip.speed * A.flip.time
		k.flipTime = A.flip.time
		k.climb = A.climb
		k.wall = A.wallRun
		k.run = A.run + (Mv.sprint.speed - Mv.run.speed) * A.sprintGain
	elseif pick == "swing" then
		local W = Mv.mobility.swing
		k.range = W.range
		k.swing = W.maxSpeed * pace
		k.zip = W.zip * pace
		k.popUp = W.zipPop.up
		k.popOut = W.zipPop.forward
		k.sag = row.sag
		k.skyUp = W.sky.up
		k.skySpeed = W.maxSpeed * pace -- (2026-12-25) a line in the air swings as strong as one off a roof
	end
	byCfg[key] = k
	return k
end

---------------------------------------------------------------------------
-- geometry
---------------------------------------------------------------------------

local function dist2(ax: number, az: number, bx: number, bz: number): number
	local dx, dz = ax - bx, az - bz
	return math.sqrt(dx * dx + dz * dz)
end

-- Where a leg has it at share u
local function legAt(l: Leg, u: number): (number, number, number)
	local x = l.x0 + (l.x1 - l.x0) * u
	local z = l.z0 + (l.z1 - l.z0) * u
	local y = l.y0 + (l.y1 - l.y0) * u + l.arc * 4 * u * (1 - u)
	return x, y, z
end
DuelMoves.legAt = legAt

-- Where a plan has it t s after it left (its last spot past the end)
function DuelMoves.at(hop: Hop, t: number): (number, number, number, number)
	local legs = hop.legs
	local acc = 0
	for i, l in legs do
		if t <= acc + l.dur or i == #legs then
			local u = math.clamp((t - acc) / math.max(l.dur, 1e-3), 0, 1)
			local x, y, z = legAt(l, u)
			return x, y, z, i
		end
		acc += l.dur
	end
	local l = legs[#legs]
	return l.x1, l.y1, l.z1, #legs
end

local function leg(
	x0: number,
	y0: number,
	z0: number,
	x1: number,
	y1: number,
	z1: number,
	dur: number,
	arc: number
): Leg
	return { x0 = x0, y0 = y0, z0 = z0, x1 = x1, y1 = y1, z1 = z1, dur = math.max(0.12, dur), arc = arc }
end

-- A jump's time under gravity g from y0 over an arc `arc` to y1 (the top about arc over the higher end)
local function jumpTime(g: number, y0: number, y1: number, arc: number): number
	local top = math.max(y0, y1) + math.max(arc, 1)
	return math.sqrt(2 * (top - y0) / g) + math.sqrt(2 * (top - y1) / g)
end
DuelMoves.jumpTime = jumpTime

-- A target kept inside the robot's room (Enemy.bounds, edge studs in) and its duel's area
function DuelMoves.clampIn(Config: any, e: any, du: any, x: number, z: number): (number, number)
	local edge = Config.Duel.mobility.edge
	local b = e.bounds
	if b then
		x = math.clamp(x, b[1] + edge, math.max(b[1] + edge, b[2] - edge))
		z = math.clamp(z, b[3] + edge, math.max(b[3] + edge, b[4] - edge))
	end
	local r = du and du.areaR
	if r then
		local dx, dz = x - du.areaX, z - du.areaZ
		local l = math.sqrt(dx * dx + dz * dz)
		local most = math.max(0, r - edge)
		if l > most then
			x, z = du.areaX + dx / l * most, du.areaZ + dz / l * most
		end
	end
	return x, z
end

-- The highest floor it could stand on at (x, z) up to `up` over y (a roof, or the street)
local function topAt(sim: any, x: number, z: number, y: number, up: number): number
	return sim.heightAt(x, z, y + up)
end

-- Is every leg clear: never inside a building or under a ceiling, landing dry (ground legs were walked already)
local function legsClear(sim: any, _e: any, hh: number, legs: { Leg }, flyer: boolean): boolean
	local foot = if flyer then FLY_CLEAR - 0.5 else hh - 0.6
	local head = if flyer then 2 else hh
	for li, l in legs do
		if not l.ground then
			local len = dist2(l.x0, l.z0, l.x1, l.z1) + math.abs(l.y1 - l.y0) + math.abs(l.arc)
			local n = math.clamp(math.ceil(len / 6), 2, 10)
			for k = 1, n do
				local u = k / n
				local x, y, z = legAt(l, u)
				local last = li == #legs and k == n
				local floor = sim.heightAt(x, z, y)
				if floor > y - foot + (if last then 0.6 else 0) then
					return false
				end
				local c = sim.ceilingAt(x, z, y)
				if c and y + head > c - 1 then
					return false
				end
			end
		end
	end
	local l = legs[#legs]
	if not flyer and sim.water(l.x1, sim.waterTop + 1, l.z1) then
		return false
	end
	return true
end
DuelMoves.legsClear = legsClear

-- How far it can run from (fx, fz) along (ux, uz), up to `want` studs (stud by stud, the robot's own step check)
local function runFrom(
	sim: any,
	H: any,
	e: any,
	fx: number,
	fz: number,
	ux: number,
	uz: number,
	want: number,
	wet: boolean
): number
	local r = H.bodyRadius(e)
	local ox, oz = e.x, e.z
	e.x, e.z = fx, fz
	local go = 0
	local most = math.min(want, 120)
	while go + 1 <= most do
		local px, pz = fx + ux * (go + 1 + r), fz + uz * (go + 1 + r)
		if not H.clearStep(sim, e, px, pz) then
			break
		end
		if not wet and sim.water(fx + ux * (go + 1), sim.waterTop + 1, fz + uz * (go + 1)) then
			break
		end
		go += 1
	end
	e.x, e.z = ox, oz
	return go
end

-- A wall in the way within `most` studs along (ux, uz), tall enough to be worth climbing and low enough to climb:
-- its foot (where it stands against it), the roof's top and a spot on the roof `inside` studs in
local function wallAhead(
	sim: any,
	H: any,
	e: any,
	hh: number,
	ux: number,
	uz: number,
	most: number,
	reachUp: number,
	wet: boolean
): (number?, number?, number?, number?, number?)
	local feet = e.y - hh
	local go = runFrom(sim, H, e, e.x, e.z, ux, uz, most, wet)
	if go >= most then
		return nil
	end
	local r = H.bodyRadius(e)
	local wx, wz = e.x + ux * (go + r + 1.5), e.z + uz * (go + r + 1.5)
	local top = topAt(sim, wx, wz, feet, reachUp)
	if top - feet < 8 or top - feet > reachUp then
		return nil
	end
	local c = sim.ceilingAt(wx, wz, top + 1)
	if c and c - top < hh * 2 + 2 then
		return nil -- under a roof (a tunnel, a pocket): no way up there
	end
	-- a spot on the roof a few studs in from the edge, at the same top
	for _, inside in { 4, 2.5 } do
		local rx, rz = e.x + ux * (go + r + 1.5 + inside), e.z + uz * (go + r + 1.5 + inside)
		local t2 = sim.heightAt(rx, rz, top + 2)
		if math.abs(t2 - top) < 1.5 then
			return e.x + ux * go, e.z + uz * go, top, rx, rz
		end
	end
	return nil
end

---------------------------------------------------------------------------
-- the plans
---------------------------------------------------------------------------

type Ctx = {
	Config: any,
	sim: any,
	H: any,
	e: any,
	du: any,
	k: Kit,
	h: any,
	hh: number,
	flyer: boolean,
	ux: number, -- toward its hero (flat)
	uz: number,
	d: number,
	px: number, -- its hero's spot a moment ahead (a chase leads it)
	pz: number,
	lx: number, -- its hero's facing (flat, unit), or the line from it through its hero when not known
	lz: number,
	rnd: () -> number,
}

local function finish(c: Ctx, kind: string, use: string, legs: { Leg }, wind: number): Hop
	local total = 0
	for _, l in legs do
		total += l.dur
	end
	return {
		kind = kind,
		use = use,
		legs = legs,
		total = total,
		wind = wind,
		t0 = c.sim.now + wind,
	}
end

local function clampIn(c: Ctx, x: number, z: number): (number, number)
	return DuelMoves.clampIn(c.Config, c.e, c.du, x, z)
end

-- the ground (feet + hh) at a spot near height y
local function standY(c: Ctx, x: number, z: number, y: number): number
	return c.sim.heightAt(x, z, y + 2) + c.hh
end

-- An arc (a leap, a hop, a flip) from where it is to (tx, tz), landing on the floor there near height ty
local function arcTo(c: Ctx, tx: number, tz: number, ty: number?, arc: number, flat: number?): Leg?
	local e = c.e
	local y1 = standY(c, tx, tz, ty or e.y)
	local up = y1 - (e.y - c.hh) - c.hh
	local a = math.max(arc, up * 0.6 + 4)
	local dur = jumpTime(c.k.g, e.y, y1, a)
	if flat then
		-- never faster across than the pick moves: a longer, higher arc instead
		local d = dist2(e.x, e.z, tx, tz)
		if d / dur > flat then
			local need = d / flat
			for _ = 1, 4 do
				a *= 1.35
				dur = jumpTime(c.k.g, e.y, y1, a)
				if dur >= need then
					break
				end
			end
			dur = math.max(dur, need)
		end
	end
	return leg(e.x, e.y, e.z, tx, y1, tz, dur, a)
end

local function tryLegs(c: Ctx, legs: { Leg }): boolean
	return legsClear(c.sim, c.e, c.hh, legs, c.flyer)
end

-- The arc that clears every building under the straight line from (x0, y0, z0) to (x1, y1, z1) by a stud, for a
-- body `hh` over its feet (0 when nothing is in the way)
local function needArc(c: Ctx, x0: number, y0: number, z0: number, x1: number, y1: number, z1: number): number
	local need = 0
	local n = math.clamp(math.ceil(dist2(x0, z0, x1, z1) / 5), 3, 24)
	for k = 1, n - 1 do
		local u = k / n
		local x, z = x0 + (x1 - x0) * u, z0 + (z1 - z0) * u
		local y = y0 + (y1 - y0) * u
		local over = c.sim.heightAt(x, z, y + 400) + c.hh + 1.5 - y
		if over > 0 then
			need = math.max(need, over / (4 * u * (1 - u)))
		end
	end
	return need
end

-- The highest point of a leg over its start
local function rise(l: Leg): number
	local dy = l.y1 - l.y0
	local u = if l.arc > 0.01 then math.clamp(0.5 + dy / (8 * l.arc), 0, 1) else (if dy > 0 then 1 else 0)
	return dy * u + 4 * l.arc * u * (1 - u)
end
DuelMoves.rise = rise

-- an arc high enough to clear what is in the way, never rising more than `most` over where it left (a leap's apex)
local function clearArc(
	c: Ctx,
	tx: number,
	tz: number,
	ty: number?,
	arc: number,
	flat: number?,
	most: number
): Leg?
	local l = arcTo(c, tx, tz, ty, arc, flat)
	if l and rise(l) > most + 0.5 then
		return nil
	end
	if l and tryLegs(c, { l }) then
		return l
	end
	if not l then
		return nil
	end
	local need = needArc(c, l.x0, l.y0, l.z0, l.x1, l.y1, l.z1)
	for _, a in { math.max(arc * 1.8, need + 2), need + 8 } do
		if a <= most and a > l.arc then
			local l2 = arcTo(c, tx, tz, ty, a, flat)
			if l2 and rise(l2) <= most + 0.5 and tryLegs(c, { l2 }) then
				return l2
			end
		end
	end
	return nil
end

-- the spot `gap` short of its hero (from its side), or of the spot ahead
local function shortOf(c: Ctx, x: number, z: number, gap: number): (number, number)
	local dx, dz = x - c.e.x, z - c.e.z
	local l = math.max(0.1, math.sqrt(dx * dx + dz * dz))
	return clampIn(c, x - dx / l * gap, z - dz / l * gap)
end

-- a spot behind its hero (or past it, over it, when its facing is not known), `back` studs off
local function behind(c: Ctx, back: number, side: number): (number, number)
	local bx, bz = -c.lx, -c.lz
	local sx, sz = -bz, bx
	return clampIn(c, c.h.x + bx * back + sx * side, c.h.z + bz * back + sz * side)
end

-- the roofs or high ground to land on round (cx, cz) between r0 and r1 studs, at most `up` over its feet and at
-- least `least` over the floor at (cx, cz): the best few, highest first ({ x, top, z })
local function perches(
	c: Ctx,
	cx: number,
	cz: number,
	r0: number,
	r1: number,
	up: number,
	least: number,
	away: boolean
): { { number } }
	local e = c.e
	local feet = e.y - c.hh
	local base = c.sim.heightAt(cx, cz, feet + 4)
	local out = {}
	local a0 = c.rnd() * math.pi * 2
	for i = 0, 7 do
		local a = a0 + i * math.pi / 4
		local ox, oz = math.cos(a), math.sin(a)
		if away and (ox * c.ux + oz * c.uz) > 0.2 then
			continue -- getting away: never toward its hero
		end
		for _, r in { r0, (r0 + r1) / 2, r1 } do
			local x, z = clampIn(c, cx + ox * r, cz + oz * r)
			local top = topAt(c.sim, x, z, feet, up)
			if top - base >= least and top - feet <= up and not c.sim.water(x, c.sim.waterTop + 1, z) then
				table.insert(out, { x, top, z, top + c.rnd() * 4 })
			end
		end
	end
	table.sort(out, function(a, b)
		return a[4] > b[4]
	end)
	while #out > 4 do
		table.remove(out)
	end
	return out
end

-- the best of them (nil: none)
local function perch(
	c: Ctx,
	cx: number,
	cz: number,
	r0: number,
	r1: number,
	up: number,
	least: number,
	away: boolean
): (number?, number?, number?)
	local p = perches(c, cx, cz, r0, r1, up, least, away)[1]
	if not p then
		return nil
	end
	return p[1], p[2], p[3]
end

-- A wall run (Super-speed, Acrobat: up the real face of a building onto its roof): along the ground to its foot,
-- straight up the face, over the top
local function wallRun(c: Ctx, ux: number, uz: number, most: number, use: string): Hop?
	local e = c.e
	local k = c.k
	local fx, fz, top, rx, rz = wallAhead(c.sim, c.H, e, c.hh, ux, uz, most, k.reachUp, false)
	if not fx or not top or not rx or not rz then
		return nil
	end
	local cx, cz = clampIn(c, rx :: number, rz :: number)
	if dist2(cx, cz, rx :: number, rz :: number) > 0.5 then
		return nil -- the roof is past its room's edge
	end
	local feet = e.y - c.hh
	local run = dist2(e.x, e.z, fx :: number, fz :: number)
	local up = (top :: number) - feet
	local legs = {}
	if run > 1 then
		local l = leg(e.x, e.y, e.z, fx :: number, e.y, fz :: number, run / k.run, 0)
		l.ground = true
		table.insert(legs, l)
	end
	table.insert(
		legs,
		leg(
			fx :: number,
			e.y,
			fz :: number,
			fx :: number,
			(top :: number) + c.hh,
			fz :: number,
			up / (k.wall or k.climb or 40),
			0
		)
	)
	local over =
		leg(fx :: number, (top :: number) + c.hh, fz :: number, cx, (top :: number) + c.hh, cz, 0.3, 3)
	table.insert(legs, over)
	if not legsClear(c.sim, e, c.hh, { over }, false) then
		return nil
	end
	return finish(c, "wallrun", use, legs, 0.12)
end

-- A swing's anchor between two spots: the tallest real building top near the middle (Swing's lines only catch
-- buildings within its range), else the sky line hanging over the middle (Config.Move.mobility.swing.sky)
local function anchor(
	c: Ctx,
	x0: number,
	y0: number,
	z0: number,
	x1: number,
	y1: number,
	z1: number
): (number, number, number, boolean)
	local k = c.k
	local mx, mz = (x0 + x1) / 2, (z0 + z1) / 2
	local dx, dz = x1 - x0, z1 - z0
	local l = math.max(0.1, math.sqrt(dx * dx + dz * dz))
	local px, pz = -dz / l, dx / l
	local hi = math.max(y0, y1)
	local best, bx, by, bz = -math.huge, 0, 0, 0
	for _, s in { 0, 14, -14, 28, -28 } do
		for _, f in { 0.5, 0.75 } do
			local x, z = x0 + dx * f + px * s, z0 + dz * f + pz * s
			local top = c.sim.heightAt(x, z, hi + 160)
			if top >= hi + 10 and dist2(x0, z0, x, z) <= (k.range or 170) then
				local score = top - math.abs(s) * 0.3
				if score > best then
					best, bx, by, bz = score, x, top, z
				end
			end
		end
	end
	if best > -math.huge then
		return bx, by, bz, false
	end
	local sky = hi + (k.skyUp or 34)
	local cc = c.sim.ceilingAt(mx, mz, hi + 1)
	if cc then
		sky = math.min(sky, cc - 1)
	end
	return mx, sky, mz, true
end

-- A swing from where it is to (tx, ty, tz) on a line to a real anchor: it dips under the line between its ends
-- (never into the ground), at the swing's speed (slower on a sky line). Rises first on a short zip when it starts
-- on the ground.
local function swingTo(c: Ctx, tx: number, ty: number, tz: number, use: string): Hop?
	local e = c.e
	local k = c.k
	local legs = {}
	local sx, sy, sz = e.x, e.y, e.z
	local ax, ay, az, sky = anchor(c, sx, sy, sz, tx, ty, tz)
	local speed = if sky then (k.skySpeed or 50) else (k.swing or 70)
	local floor0 = c.sim.heightAt(sx, sz, sy) + c.hh
	if sy - floor0 < 6 then
		-- off the ground: the line pulls it up first
		local rise = math.min(22, math.max(6, (ay - sy) * 0.4))
		local rx, rz = sx + (tx - sx) * 0.12, sz + (tz - sz) * 0.12
		table.insert(legs, leg(sx, sy, sz, rx, sy + rise, rz, rise / (k.zip or 80) + 0.12, 0))
		sx, sy, sz = rx, sy + rise, rz
	end
	-- the dip: as deep as the pick swings, never within 3 studs of the floor under its middle, never past the anchor
	local mx, mz = (sx + tx) / 2, (sz + tz) / 2
	local midY = (sy + ty) / 2
	local under = c.sim.heightAt(mx, mz, midY) + c.hh + 3
	local dip = math.min(k.sag or 14, midY - under)
	if dip < 2 then
		dip = -2 -- too low to dip: a flatter line, just over the middle
	end
	local len = dist2(sx, sz, tx, tz) * 1.12 + math.abs(ty - sy)
	local sw = leg(sx, sy, sz, tx, ty, tz, len / speed, -dip)
	table.insert(legs, sw)
	if not tryLegs(c, legs) then
		return nil
	end
	local hop = finish(c, "swing", use, legs, 0.15)
	hop.ax, hop.ay, hop.az = ax, ay, az
	return hop
end

-- A zip up a line to a roof's edge, then the pop over onto it (Swing's zip and zipPop)
local function zipTo(c: Ctx, ex: number, top: number, ez: number, rx: number, rz: number, use: string): Hop?
	local e = c.e
	local k = c.k
	local ey = top + c.hh + 1
	local len = math.sqrt((ex - e.x) ^ 2 + (ey - e.y) ^ 2 + (ez - e.z) ^ 2)
	local z1 = leg(e.x, e.y, e.z, ex, ey, ez, len / (k.zip or 84), 0)
	local pop = (k.popUp or 40) * (k.popUp or 40) / (2 * k.g) * 0.3
	local z2 = leg(ex, ey, ez, rx, top + c.hh, rz, 0.35, math.max(2, pop))
	local legs = { z1, z2 }
	if not tryLegs(c, legs) then
		return nil
	end
	local hop = finish(c, "zip", use, legs, 0.1)
	hop.ax, hop.ay, hop.az = ex, top, ez
	return hop
end

-- a roof edge to zip to between r0 and r1 studs, at least 10 over its feet (away from its hero, or toward a spot)
local function roofEdge(
	c: Ctx,
	cx: number,
	cz: number,
	r0: number,
	r1: number,
	away: boolean
): (number?, number?, number?, number?, number?)
	local e = c.e
	local feet = e.y - c.hh
	local bx, by, bz = perch(c, cx, cz, r0, r1, c.k.reachUp, 10, away)
	if not bx or not by or not bz then
		return nil
	end
	-- the edge on its side: walk in from it toward the roof until the top is reached
	local dx, dz = (bx :: number) - e.x, (bz :: number) - e.z
	local l = math.max(0.1, math.sqrt(dx * dx + dz * dz))
	local ux, uz = dx / l, dz / l
	local ex, ez = bx :: number, bz :: number
	for s = 0, math.floor(l), 2 do
		local x, z = e.x + ux * s, e.z + uz * s
		if c.sim.heightAt(x, z, (by :: number) + 2) >= (by :: number) - 0.5 then
			ex, ez = x - ux * 1.2, z - uz * 1.2
			break
		end
	end
	if (by :: number) - feet < 8 then
		return nil
	end
	return ex, by, ez, bx, bz
end

-- the Acrobat's flat air speed (Config.Move.mobility.acrobat.air.max)
local function acrobatAir(c: Ctx): number
	return c.Config.Move.mobility.acrobat.air.max
end

-- Close in (or run down a fleeing hero: chase leads the spot), by pick
local function planCloseDirect(c: Ctx, use: string): Hop?
	local e, k, h = c.e, c.k, c.h
	local high = h.y - e.y > 6 and c.sim.heightAt(h.x, h.z, h.y) > e.y - c.hh + 6 -- its hero up on a roof
	local tx, tz = shortOf(c, c.px, c.pz, if k.pick == "flight" then 6 else 4)
	local dd = dist2(e.x, e.z, tx, tz)
	if k.pick == "flight" then
		local ty = math.max(h.y, c.sim.heightAt(tx, tz, h.y) + FLY_CLEAR) + (k.hover or 10) * 0.5
		local len = math.sqrt(dd * dd + (ty - e.y) ^ 2)
		local legs = { leg(e.x, e.y, e.z, tx, ty, tz, len / (k.boost or 80), math.min(10, len * 0.08)) }
		if not tryLegs(c, legs) then
			legs[1].arc = math.min(40, len * 0.3) -- over what is in the way
			if not tryLegs(c, legs) then
				return nil
			end
		end
		return finish(c, "swoop", use, legs, 0.1)
	elseif k.pick == "leap" then
		local reach = math.min(dd, k.range or 200)
		if reach < dd then
			tx, tz = clampIn(c, e.x + (tx - e.x) / dd * reach, e.z + (tz - e.z) / dd * reach)
		end
		-- from far off, half the time onto a roof by its hero first (then it drops on it)
		if not high and c.d > 40 and c.rnd() < 0.5 then
			for _, p in perches(c, h.x, h.z, 10, 22, k.apex or 90, 8, false) do
				local l = clearArc(c, p[1], p[3], p[2] + 1, math.max(k.arcMin or 12, 14), 85, k.apex or 90)
				if l then
					return finish(c, k.look, use, { l }, 0.2)
				end
			end
		end
		local arc = math.clamp(reach * 0.28, k.arcMin or 12, k.arcMax or 60)
		local l = clearArc(c, tx, tz, if high then h.y else e.y, arc, 85, k.apex or 90)
		if not l then
			return nil
		end
		return finish(c, k.look, use, { l }, 0.2)
	elseif k.pick == "speed" or k.pick == "acrobat" then
		if high then
			return wallRun(c, c.ux, c.uz, math.min(c.d, 60), use)
		end
		if k.pick == "acrobat" then
			-- flips in: a jump and its air jumps (Acrobat's triple jump), quick low ones at its air speed, the rest of
			-- the way at its sprint
			local air = acrobatAir(c)
			local n = math.clamp(math.ceil(dd / 24), 1, k.jumps or 3)
			local span = math.min(dd, n * 24)
			local legs = {}
			local sx, sy, sz = e.x, e.y, e.z
			local h = (k.jumpH or 12) * 0.5
			for i = 1, n do
				local x, z = e.x + (tx - e.x) * span / dd * i / n, e.z + (tz - e.z) * span / dd * i / n
				local y = if i == n then standY(c, x, z, sy) else sy + h * 0.3
				local len = dist2(sx, sz, x, z)
				table.insert(
					legs,
					leg(sx, sy, sz, x, y, z, math.max(jumpTime(k.g, sy, y, h) * 0.75, len / air), h)
				)
				sx, sy, sz = x, y, z
			end
			if not tryLegs(c, legs) then
				return nil
			end
			return finish(c, "flip", use, legs, 0.12)
		end
		-- Super-speed: a blitz along the street to its hero, or up the wall in the way
		local go = runFrom(
			c.sim,
			c.H,
			e,
			e.x,
			e.z,
			(tx - e.x) / math.max(dd, 0.1),
			(tz - e.z) / math.max(dd, 0.1),
			dd,
			true
		)
		if go < dd * 0.5 and go < 20 then
			return wallRun(c, c.ux, c.uz, math.min(c.d, 40), use)
		end
		if go < 6 then
			return nil
		end
		local ex, ez = e.x + (tx - e.x) / math.max(dd, 0.1) * go, e.z + (tz - e.z) / math.max(dd, 0.1) * go
		if c.sim.water(ex, c.sim.waterTop + 1, ez) then
			return nil -- across the water at a run, never stopping on it
		end
		local l = leg(e.x, e.y, e.z, ex, standY(c, ex, ez, e.y), ez, go / k.run, 0)
		l.ground = true
		return finish(c, "rush", use, { l }, 0.1)
	elseif k.pick == "swing" then
		if high then
			local ex, top, ez, rx, rz = roofEdge(c, h.x, h.z, 4, 16, false)
			if ex and top and ez and rx and rz then
				return zipTo(c, ex, top, ez, rx, rz, use)
			end
		end
		-- swings in from above: the line's release a few studs over its hero, then the drop beside it
		local ty = math.max(h.y, c.sim.heightAt(tx, tz, h.y) + c.hh) + 6
		local hop = swingTo(c, tx, ty, tz, use)
		if not hop then
			return nil
		end
		local last = hop.legs[#hop.legs]
		local lx, lz = clampIn(c, last.x1 + c.ux * 2, last.z1 + c.uz * 2)
		local drop = leg(last.x1, last.y1, last.z1, lx, standY(c, lx, lz, last.y1), lz, 0.35, 2)
		if not legsClear(c.sim, e, c.hh, { drop }, false) then
			return nil
		end
		table.insert(hop.legs, drop)
		hop.total += drop.dur
		return hop
	end
	return nil
end

local function planClose(c: Ctx, use: string): Hop?
	local hop = planCloseDirect(c, use)
	if hop or c.k.pick == "speed" then
		return hop
	end
	-- something tall in the way: part of the way there, turned a little either side (down a street, onto a lower
	-- roof), and on from there next time
	local e = c.e
	local px, pz = c.px, c.pz
	local dx, dz = px - e.x, pz - e.z
	for _, f in { 0.6, 0.35 } do
		for _, rot in { 0.45, -0.45, 0.9, -0.9 } do
			local ca, sa = math.cos(rot), math.sin(rot)
			c.px, c.pz = e.x + (dx * ca - dz * sa) * f, e.z + (dx * sa + dz * ca) * f
			hop = planCloseDirect(c, use)
			if hop then
				c.px, c.pz = px, pz
				return hop
			end
		end
	end
	c.px, c.pz = px, pz
	return nil
end

-- Get away (losing, catching its breath): high and far, by pick
local function planEscape(c: Ctx, use: string): Hop?
	local e, k = c.e, c.k
	local away = (k.escape and k.escape.away) or 50
	if k.pick == "flight" then
		local up = (k.escape and k.escape.up) or 30
		for _, turn in { 0, 0.6, -0.6, 1.2, -1.2 } do
			local ca, sa = math.cos(turn), math.sin(turn)
			local ax, az = -(c.ux * ca - c.uz * sa), -(c.ux * sa + c.uz * ca)
			local tx, tz = clampIn(c, e.x + ax * away, e.z + az * away)
			local ty = math.max(e.y, c.h.y) + up
			ty = math.max(ty, c.sim.heightAt(tx, tz, ty) + FLY_CLEAR + 2)
			local len = math.sqrt((tx - e.x) ^ 2 + (ty - e.y) ^ 2 + (tz - e.z) ^ 2)
			local legs = { leg(e.x, e.y, e.z, tx, ty, tz, len / (k.boost or 80), 6) }
			if tryLegs(c, legs) and dist2(tx, tz, c.h.x, c.h.z) > c.d then
				return finish(c, "swoop", use, legs, 0.1)
			end
		end
		return nil
	elseif k.pick == "leap" then
		for _, p in perches(c, e.x, e.z, away * 0.5, away, k.apex or 90, 6, true) do
			local l = clearArc(c, p[1], p[3], p[2] + 1, math.max(k.arcMin or 12, 14), 85, k.apex or 90)
			if l then
				return finish(c, k.look, use, { l }, 0.15)
			end
		end
		for _, turn in { 0, 0.7, -0.7 } do
			local ca, sa = math.cos(turn), math.sin(turn)
			local tx, tz =
				clampIn(c, e.x - (c.ux * ca - c.uz * sa) * away, e.z - (c.ux * sa + c.uz * ca) * away)
			local l = clearArc(
				c,
				tx,
				tz,
				e.y,
				math.clamp(away * 0.3, k.arcMin or 12, k.arcMax or 60),
				85,
				k.apex or 90
			)
			if l and dist2(tx, tz, c.h.x, c.h.z) > c.d then
				return finish(c, k.look, use, { l }, 0.15)
			end
		end
		return nil
	elseif k.pick == "speed" or k.pick == "acrobat" then
		-- up the nearest wall onto its roof when one is close, half the time; else away along the street
		if c.rnd() < 0.55 then
			for _, turn in { math.pi, math.pi * 0.6, -math.pi * 0.6, math.pi / 2, -math.pi / 2 } do
				local ca, sa = math.cos(turn), math.sin(turn)
				local hop = wallRun(c, c.ux * ca - c.uz * sa, c.ux * sa + c.uz * ca, 30, use)
				if hop then
					return hop
				end
			end
		end
		if k.pick == "acrobat" then
			-- back flips away (two of them, each a flip's distance and a jump's height)
			local legs = {}
			local sx, sy, sz = e.x, e.y, e.z
			for i = 1, 2 do
				local x, z = clampIn(c, sx - c.ux * (k.flipDist or 20), sz - c.uz * (k.flipDist or 20))
				local y = standY(c, x, z, sy)
				table.insert(
					legs,
					leg(sx, sy, sz, x, y, z, (k.flipTime or 0.45) + 0.3, (k.jumpH or 12) * 0.6)
				)
				sx, sy, sz = x, y, z
				if i == 1 and not tryLegs(c, legs) then
					return nil
				end
			end
			if not tryLegs(c, legs) then
				table.remove(legs)
			end
			return finish(c, "flip", use, legs, 0.08)
		end
		for _, turn in { 0, 0.8, -0.8, 1.5, -1.5 } do
			local ca, sa = math.cos(turn), math.sin(turn)
			local ax, az = -(c.ux * ca - c.uz * sa), -(c.ux * sa + c.uz * ca)
			local cx, cz = clampIn(c, e.x + ax * away, e.z + az * away)
			local want = dist2(e.x, e.z, cx, cz)
			local go = runFrom(c.sim, c.H, e, e.x, e.z, ax, az, want, true)
			if go >= 18 then
				local ex, ez = e.x + ax * go, e.z + az * go
				if not c.sim.water(ex, c.sim.waterTop + 1, ez) then
					local l = leg(e.x, e.y, e.z, ex, standY(c, ex, ez, e.y), ez, go / k.run, 0)
					l.ground = true
					return finish(c, "rush", use, { l }, 0.08)
				end
			end
		end
		return nil
	elseif k.pick == "swing" then
		local ex, top, ez, rx, rz = roofEdge(c, e.x, e.z, 14, away, true)
		if ex and top and ez and rx and rz then
			local hop = zipTo(c, ex, top, ez, rx, rz, use)
			if hop then
				return hop
			end
		end
		local tx, tz = clampIn(c, e.x - c.ux * away, e.z - c.uz * away)
		local ty = standY(c, tx, tz, e.y) + 8
		local hop = swingTo(c, tx, ty, tz, use)
		if hop then
			local last = hop.legs[#hop.legs]
			local drop = leg(
				last.x1,
				last.y1,
				last.z1,
				last.x1,
				standY(c, last.x1, last.z1, last.y1),
				last.z1,
				0.35,
				2
			)
			table.insert(hop.legs, drop)
			hop.total += drop.dur
		end
		return hop
	end
	return nil
end

-- Go round to its hero's back (or side), by pick
local function planFlank(c: Ctx, use: string): Hop?
	local e, k, h = c.e, c.k, c.h
	local side = if c.rnd() < 0.5 then 1 else -1
	if k.pick == "flight" then
		local tx, tz = behind(c, 10, side * 4)
		local ty = math.max(h.y, c.sim.heightAt(tx, tz, h.y) + FLY_CLEAR) + (k.hover or 10) * 0.6
		local len = math.sqrt((tx - e.x) ^ 2 + (ty - e.y) ^ 2 + (tz - e.z) ^ 2)
		local legs = { leg(e.x, e.y, e.z, tx, ty, tz, len / (k.run or 45) + 0.2, 12) }
		if not tryLegs(c, legs) then
			return nil
		end
		return finish(c, "swoop", use, legs, 0.1)
	elseif k.pick == "leap" or k.pick == "acrobat" then
		-- over its hero's head to land behind it
		local back = if k.pick == "acrobat" then 5 else 7
		local tx, tz = behind(c, back, side * 2)
		local arc = math.max(if k.pick == "acrobat" then (k.jumpH or 12) + 2 else 16, (h.y + 4) - e.y + 6)
		local l = clearArc(
			c,
			tx,
			tz,
			h.y,
			arc,
			if k.pick == "acrobat" then 60 else 85,
			(k.apex or (k.jumpH or 12) * 3)
		)
		if not l then
			return nil
		end
		return finish(c, if k.pick == "acrobat" then "flip" else k.look, use, { l }, 0.1)
	elseif k.pick == "speed" then
		-- a half circle round its hero at a sprint, coming in at its back
		local r = math.max(k.orbitR or 14, math.min(c.d, 22))
		local a0 = math.atan2(e.z - h.z, e.x - h.x)
		local legs = {}
		local sx, sy, sz = e.x, e.y, e.z
		local n = 4
		for i = 1, n do
			local a = a0 + side * math.pi * 0.85 * i / n
			local x, z = clampIn(c, h.x + math.cos(a) * r, h.z + math.sin(a) * r)
			local dx, dz = x - sx, z - sz
			local l = math.sqrt(dx * dx + dz * dz)
			if l < 1 then
				continue
			end
			local go = runFrom(c.sim, c.H, e, sx, sz, dx / l, dz / l, l, false)
			if go < l - 1 then
				break
			end
			local y = standY(c, x, z, sy)
			local lg = leg(sx, sy, sz, x, y, z, l / k.run, 0)
			lg.ground = true
			table.insert(legs, lg)
			sx, sy, sz = x, y, z
		end
		if #legs < 2 then
			return nil
		end
		return finish(c, "rush", use, legs, 0.08)
	elseif k.pick == "swing" then
		local tx, tz = behind(c, 8, side * 5)
		local ty = standY(c, tx, tz, h.y) + 4
		local hop = swingTo(c, tx, ty, tz, use)
		if hop then
			local last = hop.legs[#hop.legs]
			local drop = leg(
				last.x1,
				last.y1,
				last.z1,
				last.x1,
				standY(c, last.x1, last.z1, last.y1),
				last.z1,
				0.3,
				1.5
			)
			table.insert(hop.legs, drop)
			hop.total += drop.dur
		end
		return hop
	end
	return nil
end

-- Attack from the air (its landing ring shows first): a flyer's dive, a leaper's ground pound, an acrobat's flip
-- kick, a swinger's swing kick through its hero, a speedster's running hop kick
local function planAerial(c: Ctx, use: string): Hop?
	local e, k, h = c.e, c.k, c.h
	local A = k.aerial
	local hop: Hop? = nil
	local strikeAt = 0
	local hx, hz = clampIn(c, c.px, c.pz)
	local hy = h.y
	if k.pick == "flight" then
		local legs = {}
		local sx, sy, sz = e.x, e.y, e.z
		if sy - hy < 10 then
			-- up over it first, off to one side
			local side = if c.rnd() < 0.5 then 1 else -1
			local ux, uz = -c.uz * side, c.ux * side
			local x, z = clampIn(c, hx - c.ux * 10 + ux * 8, hz - c.uz * 10 + uz * 8)
			local y = math.max(hy + 18, c.sim.heightAt(x, z, hy + 18) + FLY_CLEAR + 2)
			local len = math.sqrt((x - sx) ^ 2 + (y - sy) ^ 2 + (z - sz) ^ 2)
			table.insert(legs, leg(sx, sy, sz, x, y, z, len / (k.run or 45) + 0.1, 4))
			sx, sy, sz = x, y, z
		end
		local dy = math.max(hy + 1.5, c.sim.heightAt(hx, hz, hy) + FLY_CLEAR)
		local len = math.sqrt((hx - sx) ^ 2 + (dy - sy) ^ 2 + (hz - sz) ^ 2)
		table.insert(legs, leg(sx, sy, sz, hx, dy, hz, math.max(0.45, len / (k.boost or 80)), 0))
		for _, l in legs do
			strikeAt += l.dur
		end
		-- and pulls up and out past it
		local ox, oz = clampIn(
			c,
			hx + (hx - sx) / math.max(1, dist2(sx, sz, hx, hz)) * 16,
			hz + (hz - sz) / math.max(1, dist2(sx, sz, hx, hz)) * 16
		)
		local oy = math.max(hy + 10, c.sim.heightAt(ox, oz, hy + 10) + FLY_CLEAR + 2)
		table.insert(legs, leg(hx, dy, hz, ox, oy, oz, 0.5, -3))
		if not tryLegs(c, legs) then
			return nil
		end
		hop = finish(c, "swoop", use, legs, 0.35)
	elseif k.pick == "leap" then
		local arc = math.clamp(c.d * 0.3, 18, k.arcMax or 60)
		local l = clearArc(c, hx, hz, hy, arc, 85, k.apex or 90)
		if not l then
			return nil
		end
		strikeAt = l.dur
		hop = finish(c, k.look, use, { l }, 0.3)
	elseif k.pick == "acrobat" then
		-- a jump up toward it, then the air jump down onto it
		local mx, mz = clampIn(c, e.x + (hx - e.x) * 0.5, e.z + (hz - e.z) * 0.5)
		local my = math.max(e.y, hy) + (k.jumpH or 12)
		local l1 = leg(e.x, e.y, e.z, mx, my, mz, jumpTime(k.g, e.y, my, 2) * 0.8, 2)
		local l2 = leg(mx, my, mz, hx, standY(c, hx, hz, hy), hz, jumpTime(k.g, my, hy, 3) * 0.8 + 0.1, 3)
		local legs = { l1, l2 }
		if not tryLegs(c, legs) then
			return nil
		end
		strikeAt = l1.dur + l2.dur
		hop = finish(c, "flip", use, legs, 0.25)
	elseif k.pick == "swing" then
		-- the swing's bottom passes through its hero, then lets go past it
		local reach = 14
		local sx, sz = clampIn(c, hx - c.ux * reach, hz - c.uz * reach)
		local ex, ez = clampIn(c, hx + c.ux * reach, hz + c.uz * reach)
		local top = hy + 9
		local legs = {}
		local floor0 = c.sim.heightAt(e.x, e.z, e.y) + c.hh
		local ax, ay, az, sky = anchor(c, sx, top, sz, ex, top, ez)
		local into = math.sqrt((sx - e.x) ^ 2 + (top - e.y) ^ 2 + (sz - e.z) ^ 2)
		table.insert(
			legs,
			leg(e.x, e.y, e.z, sx, top, sz, into / (k.zip or 84) + 0.15, if e.y - floor0 < 4 then 0 else -4)
		)
		local sw = leg(
			sx,
			top,
			sz,
			ex,
			top,
			ez,
			(2 * reach * 1.15) / (if sky then (k.skySpeed or 50) else (k.swing or 70)),
			-8
		)
		table.insert(legs, sw)
		local fx, fz = clampIn(c, ex + c.ux * 6, ez + c.uz * 6)
		table.insert(legs, leg(ex, top, ez, fx, standY(c, fx, fz, top), fz, 0.45, 3))
		if not tryLegs(c, legs) then
			return nil
		end
		strikeAt = legs[1].dur + sw.dur * 0.5
		hop = finish(c, "swing", use, legs, 0.3)
		hop.ax, hop.ay, hop.az = ax, ay, az
	elseif k.pick == "speed" then
		local up = ((k.hopUp or 45) ^ 2) / (2 * k.g)
		local l = arcTo(c, hx, hz, hy, up, nil)
		if not l or not tryLegs(c, { l }) then
			return nil
		end
		strikeAt = l.dur
		hop = finish(c, "leap", use, { l }, 0.3)
	end
	if not hop then
		return nil
	end
	-- the ring stands its fair time: wind + flight at least react + radius / run
	local W = c.Config.Duel.mobility.warn
	local need = W.react + A.radius / W.run
	if hop.wind + strikeAt < need then
		hop.wind = need - strikeAt
		hop.t0 = c.sim.now + hop.wind
	end
	hop.strike = { at = strikeAt, radius = A.radius, coeff = A.coeff, smash = A.smash }
	hop.warnAt = { hx, hy, hz }
	return hop
end

-- Back in after a knockback: in the air (a flyer rights itself, an acrobat flips upright, a swinger's line
-- catches) or once it has landed (a leaper bounds back in, a speedster blitzes back)
local function planRecover(c: Ctx, use: string): Hop?
	local e, k = c.e, c.k
	if k.pick == "flight" then
		local y = e.y + 3
		local legs = { leg(e.x, e.y, e.z, e.x + c.ux * 3, y, e.z + c.uz * 3, 0.35, 1) }
		if not tryLegs(c, legs) then
			legs = { leg(e.x, e.y, e.z, e.x, e.y + 0.5, e.z, 0.3, 0) }
		end
		return finish(c, "swoop", use, legs, 0)
	elseif k.pick == "acrobat" then
		local go = math.min(10, math.max(0, c.d - 6))
		local tx, tz = clampIn(c, e.x + c.ux * go, e.z + c.uz * go)
		local y = standY(c, tx, tz, e.y)
		local l =
			leg(e.x, e.y, e.z, tx, y, tz, math.max(k.flipTime or 0.45, jumpTime(k.g, e.y, y, 3) * 0.7), 3)
		if not tryLegs(c, { l }) then
			local y0 = standY(c, e.x, e.z, e.y)
			l = leg(
				e.x,
				e.y,
				e.z,
				e.x,
				y0,
				e.z,
				math.max(k.flipTime or 0.45, jumpTime(k.g, e.y, y0, 2) * 0.7),
				2
			)
		end
		return finish(c, "flip", use, { l }, 0)
	elseif k.pick == "swing" then
		local go = math.min(18, math.max(0, c.d - 6))
		local tx, tz = clampIn(c, e.x + c.ux * go, e.z + c.uz * go)
		local hop = swingTo(c, tx, standY(c, tx, tz, e.y) + 3, tz, use)
		if hop then
			hop.wind = 0
			hop.t0 = c.sim.now
			local last = hop.legs[#hop.legs]
			local drop =
				leg(last.x1, last.y1, last.z1, last.x1, standY(c, last.x1, last.z1, last.y1), last.z1, 0.3, 1)
			table.insert(hop.legs, drop)
			hop.total += drop.dur
		end
		return hop
	end
	-- a leaper and a speedster are on the ground again: straight back in
	return planClose(c, use)
end

-- One move for `use` (see the header), or nil. du: its duel state (the area), h: its hero (x, y, z and, when known,
-- its facing lx, lz); hvx, hvz: its hero's flat speed (a chase leads it); rnd: the brain's seeded numbers.
function DuelMoves.plan(
	Config: any,
	sim: any,
	H: any,
	e: any,
	du: any,
	k: Kit,
	h: any,
	use: string,
	hvx: number,
	hvz: number,
	rnd: () -> number
): Hop?
	if not USES[use] then
		return nil
	end
	local dx, dz = h.x - e.x, h.z - e.z
	local d = math.sqrt(dx * dx + dz * dz)
	local ux, uz = if d > 0.1 then dx / d else 0, if d > 0.1 then dz / d else 1
	-- a chase or a strike from the air aims where a moving hero will be
	local lead = if use == "chase" or use == "aerial"
		then math.clamp(d / math.max(k.run, 20), 0.25, 0.9)
		else 0
	local lx, lz = h.lx, h.lz
	if not lx or not lz or (lx * lx + lz * lz) < 0.01 then
		lx, lz = ux, uz -- facing unknown: "behind" is the far side, over it
	else
		local l = math.sqrt(lx * lx + lz * lz)
		lx, lz = lx / l, lz / l
	end
	local c: Ctx = {
		Config = Config,
		sim = sim,
		H = H,
		e = e,
		du = du,
		k = k,
		h = h,
		hh = H.halfHeight(e.cfg),
		flyer = e.ai == "flyer",
		ux = ux,
		uz = uz,
		d = d,
		px = h.x + hvx * lead,
		pz = h.z + hvz * lead,
		lx = lx :: number,
		lz = lz :: number,
		rnd = rnd,
	}
	if use == "close" or use == "chase" then
		return planClose(c, use)
	elseif use == "escape" then
		return planEscape(c, use)
	elseif use == "flank" then
		return planFlank(c, use)
	elseif use == "aerial" then
		return planAerial(c, use)
	elseif use == "recover" then
		return planRecover(c, use)
	end
	return nil
end

return DuelMoves
