--!strict
-- GaleRules: the Gale path's sums (Elemental, 2026-11-23; Hero Pass season 2's free path, Update 2: "a new power
-- set each season"). Pure, so the server, every device and the tests agree.
-- * Calm Eye's cyclone throws the robots it hits round the eye and out: swirlDir mixes the turn (counter-clockwise
--   seen from above) with the outward push by `out` (0 all round, 1 all out).
-- * Howling Funnel's tornado travels down the flat aim at `speed` studs/s, never more than `maxDist`: driftAt is
--   where it is `t` s after it lands (the server moves the field, devices draw the funnel there), driftEnd where it
--   dies (where the debris it carries comes down).
-- * The debris drawn whirling round the funnel: orbitSpot puts piece k of n on a rising spiral that turns with time.
-- * The street things the funnel tears loose: carryCount, never more than the shared vortex cap.

local GaleRules = {}

-- the flat unit of (dx, dz); straight ahead (0, -1) when there is none
function GaleRules.flat(dx: number, dz: number): (number, number)
	local m = math.sqrt(dx * dx + dz * dz)
	if m < 1e-6 then
		return 0, -1
	end
	return dx / m, dz / m
end

-- Calm Eye: the flat direction a robot at (x, z) is thrown, round the eye at (cx, cz) and out by `out`
function GaleRules.swirlDir(cx: number, cz: number, x: number, z: number, out: number): (number, number)
	local ox, oz = GaleRules.flat(x - cx, z - cz)
	-- the turn: the outward direction rotated a quarter, counter-clockwise from above
	local tx, tz = oz, -ox
	local k = math.clamp(out, 0, 1)
	return GaleRules.flat(tx * (1 - k) + ox * k, tz * (1 - k) + oz * k)
end

-- Howling Funnel: how far the funnel has gone `t` s after it landed (never past maxDist, never back)
function GaleRules.driftDist(speed: number, maxDist: number, t: number): number
	return math.clamp(speed * math.max(0, t), 0, math.max(0, maxDist))
end

-- Howling Funnel: the funnel's centre `t` s after it landed at (sx, sz), heading down the flat (dx, dz)
function GaleRules.driftAt(
	sx: number,
	sz: number,
	dx: number,
	dz: number,
	speed: number,
	maxDist: number,
	t: number
): (number, number)
	local fx, fz = GaleRules.flat(dx, dz)
	local d = GaleRules.driftDist(speed, maxDist, t)
	return sx + fx * d, sz + fz * d
end

-- where the funnel dies after `duration` s: the debris it carries comes down here
function GaleRules.driftEnd(
	sx: number,
	sz: number,
	dx: number,
	dz: number,
	speed: number,
	maxDist: number,
	duration: number
): (number, number)
	return GaleRules.driftAt(sx, sz, dx, dz, speed, maxDist, duration)
end

-- the debris piece k of n drawn round the funnel `t` s in: (ox, oy, oz) from the funnel's foot. They climb a spiral
-- (low and tight to high and wide over the funnel's height) and turn `spin` turns a second
function GaleRules.orbitSpot(
	k: number,
	n: number,
	radius: number,
	height: number,
	t: number,
	spin: number
): (number, number, number)
	local share = if n > 1 then (k - 1) / (n - 1) else 0.5
	local a = (k / math.max(1, n)) * math.pi * 2 + t * spin * math.pi * 2 * (1.4 - share * 0.6)
	local r = radius * (0.35 + share * 0.65)
	local y = height * (0.15 + share * 0.75) + math.sin(t * 3 + k) * 1.2
	return math.cos(a) * r, y, math.sin(a) * r
end

-- how many cars and props the funnel tears loose: its row's vortex, never more than the shared cap
function GaleRules.carryCount(vortex: number?, cap: number): number
	return math.clamp(math.floor(vortex or 0), 0, math.max(0, cap))
end

return GaleRules
