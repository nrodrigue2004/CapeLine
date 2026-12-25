--!strict
-- SwingMath: the Swing mobility as pure maths (nate's playtest 2026-11-19: "Swinging should feel like
-- Spider-Man"). The client (MoveController) runs it every frame for its own hero, the tests and the swing path
-- preview (art/swing/path.luau) run the very same code over the game's own buildings, and the server's speed
-- check (MoveCheck through MoveMath.guardCap) holds it to the Swing cap. Vectors are plain numbers.
--
-- * findAnchor: where a line can hang from: a fan of rays ahead and above the hero along the camera's look
--   (and its travel), scored for a good swing (ahead, above, not too near or far), then snapped up to the
--   building's roof edge or corner when that is close above the hit. Only real geometry is ever hit (the
--   cast callback is a raycast); nil means the air takes the line (skyAnchor).
-- * pivot: the point the hero swings under (in the plane of its travel; the line is drawn to the anchor).
-- * rope: the line's length (taut at once, its low point clear of the street under it).
-- * step: one pendulum step: the swing's own gravity pulls the hero through the arc (speed builds at the
--   bottom), the rope only pulls (a slack line lets the hero fall until it catches, and a catch turns most of
--   the fall into speed along the swing), the stick pumps forward and steers sideways, the rope reels in
--   toward its target, the speed is capped.
-- * phase: where on the arc the hero is: -1 high behind, 0 the bottom, +1 level ahead (the pose's arc phase).
-- * release: letting go flings forward and up keeping the swing's speed; a release on the rising half
--   (release.sweet) gets the bigger boost, all inside release.cap (under the server's Swing cap).
-- * The rework (nate 2026-12-25): plan (the pivot made for the hero's speed and aim), takes / skyAnchor (a building
--   when one stands high enough by the way, else the air at that same pivot, so both swing alike), grade (perfect,
--   good or any other release), launchPitch (the look picks how steep a release throws), yank (the line pull).
-- * zipPlan: a zip to a point (the anchor, a ledge): the arc's time and height, never faster than `zip`.
-- * boxCast: a raycast over plain boxes (the game's buildings) for the tests and the preview.

local SwingMath = {}

local function len3(x: number, y: number, z: number): number
	return math.sqrt(x * x + y * y + z * z)
end
local function len2(x: number, z: number): number
	return math.sqrt(x * x + z * z)
end

-- cast(ox, oy, oz, dx, dy, dz): a ray from the origin along (dx, dy, dz) (its full length); returns the hit
-- point and the surface normal, or nil
export type Cast = (
	number,
	number,
	number,
	number,
	number,
	number
) -> (number?, number, number, number, number, number)

export type Anchor = {
	x: number,
	y: number,
	z: number,
	nx: number,
	ny: number,
	nz: number,
	edge: boolean, -- snapped up to a roof edge or corner
	sky: boolean?, -- the sky line (skyAnchor): nothing real held it
	score: number,
}

-- The line's reach at a hero level
function SwingMath.range(cfg: any, level: number): number
	local m = cfg.mobility.swing
	return if level >= m.up.rangeLevel then m.up.range else m.range
end

-- a candidate's score: ahead along the aim, a good height above the hero, a good distance
local function score(
	m: any,
	px: number,
	py: number,
	pz: number,
	hx: number,
	hy: number,
	hz: number,
	aimX: number,
	aimZ: number,
	tx: number,
	tz: number,
	wide: any?
): number?
	local up = hy - py
	if up < (if wide then wide.minAbove else m.minAbove) then
		return nil
	end
	local fx, fz = hx - px, hz - pz
	local fd = len2(fx, fz)
	local A = m.aim
	if len3(fx, up, fz) < (if wide then wide.near else A.near) then
		return nil -- right in the hero's face: no swing in it (zip or climb instead)
	end
	local along = if fd > 1e-3 then (fx * aimX + fz * aimZ) / fd else 1
	if along < A.minAlong then
		return nil -- behind or far off to the side
	end
	local s = along * A.wAlong
	s -= math.abs(up - A.up) / A.up * A.wUp
	s -= math.abs(fd - A.ahead) / A.ahead * A.wAhead
	local tl = len2(tx, tz)
	if tl > 1e-3 and fd > 1e-3 then
		s += (fx * tx + fz * tz) / (fd * tl) * A.wTravel
	end
	return s
end

-- Where a line can hang from. (px, py, pz): the hero; (lx, ly, lz): the camera's look; (tx, tz): the flat
-- travel (zeros when still); range: the line's reach; wideOk: outside the city, try the wide low fan (swing.wide)
-- when the main one finds nothing. Returns the anchor (nil: nothing real to hang from) and
-- the number of rays cast (the device's budget).
function SwingMath.findAnchor(
	cfg: any,
	px: number,
	py: number,
	pz: number,
	lx: number,
	ly: number,
	lz: number,
	tx: number,
	tz: number,
	range: number,
	cast: Cast,
	wideOk: boolean?
): (Anchor?, number)
	local m = cfg.mobility.swing
	local A = m.aim
	local rays = 0
	local aimL = len2(lx, lz)
	local aimX, aimZ = if aimL > 1e-3 then lx / aimL else 0, if aimL > 1e-3 then lz / aimL else -1
	local looks = { { aimX, ly, aimZ } }
	local tl = len2(tx, tz)
	if tl > A.travelAt then
		local ux, uz = tx / tl, tz / tl
		if ux * aimX + uz * aimZ < math.cos(math.rad(A.travelApart)) then
			table.insert(looks, { ux, 0, uz })
		end
	end
	local best: Anchor? = nil
	-- the main fan first; with nothing in it, the wide low fan (swing anywhere: trees, poles, rocks, cliffs)
	local W = if wideOk then m.wide else nil
	for pass = 1, if W then 2 else 1 do
		if best then
			break
		end
		local wide = if pass == 2 then W else nil
		for li, look in looks do
			for _, yaw in (if wide then wide.yaws else A.yaws) do
				local a = math.rad(yaw)
				local c, s = math.cos(a), math.sin(a)
				local fx, fz = look[1] * c - look[3] * s, look[1] * s + look[3] * c
				for _, lift in (if wide then wide.lifts else m.lifts) do
					local dx, dy, dz = fx, math.max(look[2], 0) + lift, fz
					local dl = len3(dx, dy, dz)
					dx, dy, dz = dx / dl * range, dy / dl * range, dz / dl * range
					rays += 1
					local hx, hy, hz, nx, ny, nz = cast(px, py, pz, dx, dy, dz)
					if hx then
						-- the travel look scores against its own aim; the camera's stays the main one
						local sx, sz = if li == 1 then aimX else fx, if li == 1 then aimZ else fz
						local sc = score(m, px, py, pz, hx, hy, hz, sx, sz, tx, tz, wide)
						if sc and li > 1 then
							sc -= A.travelCost
						end
						if sc and (not best or sc > best.score) then
							best = {
								x = hx,
								y = hy,
								z = hz,
								nx = nx,
								ny = ny,
								nz = nz,
								edge = false,
								score = sc,
							}
						end
					end
				end
			end
		end
	end
	if not best then
		return nil, rays
	end
	-- a wall face: snap up to its roof edge (or the corner) when that is close above the hit
	local b = best :: Anchor
	local E = m.edge
	local nl = len2(b.nx, b.nz)
	if math.abs(b.ny) < 0.35 and nl > 1e-3 then
		local ux, uz = b.nx / nl, b.nz / nl
		local function wallAt(h: number): boolean
			rays += 1
			local hx = cast(b.x + ux * E.out, b.y + h, b.z + uz * E.out, -ux * E.out * 2, 0, -uz * E.out * 2)
			return hx ~= nil
		end
		if not wallAt(E.probe) then
			local lo, hi = 0, E.probe
			for _ = 1, E.steps do
				local mid = (lo + hi) / 2
				if wallAt(mid) then
					lo = mid
				else
					hi = mid
				end
			end
			local ey = b.y + lo - E.below
			if ey > b.y and len3(b.x - px, ey - py, b.z - pz) <= range then
				b.y = ey
				b.edge = true
			end
		end
	end
	return b, rays
end

-- Is (x, z) in one of the city's districts (Config.City.districts boxes)? Outside them the wide fan opens (in the
-- city the buildings hold the good lines; a low near catch there would only spoil the chain)
function SwingMath.inCity(districts: any, x: number, z: number): boolean
	for _, d in districts do
		if x >= d.minX and x <= d.maxX and z >= d.minZ and z <= d.maxZ then
			return true
		end
	end
	return false
end

-- How far past a swinger's cruising height the hero is (0 at pivot.settle.from studs over the ground or roof under it,
-- 1 at settle.full): looking ahead or down, the swings settle back to skimming the rooftops instead of climbing for
-- ever; looking up climbs on (0) as high as the player likes. alt: studs over what is under the hero.
function SwingMath.highness(cfg: any, alt: number, lookY: number): number
	local P = cfg.mobility.swing.pivot
	local lift = math.clamp((lookY - P.lift.from) / (P.lift.full - P.lift.from), 0, 1)
	return math.clamp((alt - P.settle.from) / (P.settle.full - P.settle.from), 0, 1) * (1 - lift)
end

-- Holding the button after a release fires the next line by itself as the hero starts to fall; high over everything it
-- lets the hero fall a while first (a fresh press always fires at once)
function SwingMath.refire(cfg: any, vy: number, high: number): boolean
	return vy < -cfg.mobility.swing.pivot.settle.fall * high
end

-- The rework (nate 2026-12-25): the arc the hero swings on, made for its speed and aim, whatever holds the line.
-- (wayX, wayZ): the flat way it swings along (any length, never zero); speed: its speed now; lookY: the camera's look
-- up or down; high: SwingMath.highness; groundY: the highest ground or roof under the arc (nil: none in reach). Returns the pivot and the
-- line's length: the arc's bottom clears groundY by `clearance` (at least pivot.low of dip is always allowed), so a
-- line fired right off the street skims it and swings up.
function SwingMath.plan(
	cfg: any,
	px: number,
	py: number,
	pz: number,
	wayX: number,
	wayZ: number,
	speed: number,
	lookY: number,
	groundY: number?,
	high: number?
): (number, number, number, number)
	local m = cfg.mobility.swing
	local P = m.pivot
	local l = len2(wayX, wayZ)
	local ux, uz = 0, -1
	if l > 1e-3 then
		ux, uz = wayX / l, wayZ / l
	end
	local k = math.clamp((speed - P.slow) / (P.fast - P.slow), 0, 1)
	local lift = math.clamp((lookY - P.lift.from) / (P.lift.full - P.lift.from), 0, 1)
	local up = (P.up[1] + (P.up[2] - P.up[1]) * k) * (1 + P.lift.up * lift)
	local ahead = (P.ahead[1] + (P.ahead[2] - P.ahead[1]) * k) * (1 - P.lift.ahead * lift)
	-- high over everything and not looking up: a lower, farther pivot, so the swing dips back down toward the city
	up *= 1 - P.settle.down * (high or 0)
	ahead *= 1 + P.settle.out * (high or 0)
	if groundY then
		local dip = math.max(P.low, py - groundY - m.clearance)
		-- the line is as long as the gap, so the bottom is (length - up) under the hero: keep that inside the dip
		ahead = math.min(ahead, math.sqrt(dip * dip + 2 * dip * up))
	end
	local len = math.sqrt(ahead * ahead + up * up)
	return px + ux * ahead, py + up, pz + uz * ahead, len
end

-- Does a building's anchor (SwingMath.findAnchor) take the line, or the air? A real one must stand `good` of the
-- planned pivot's height over the hero: a low roof would only make a weak swing and break the chain.
function SwingMath.takes(cfg: any, py: number, anchorY: number, pivotY: number): boolean
	return anchorY - py >= (pivotY - py) * cfg.mobility.swing.good
end

-- The air line: the way from the hero up to the planned pivot (qx, qy, qz) must be open. Returns the anchor (the
-- pivot itself, sky = true) and the line's length; under a roof, a bridge or a tunnel's ceiling nearer than that, the
-- spot on it (a real hold, sky nil) with a shorter arc under it; nil when even that is under sky.least studs away.
function SwingMath.skyAnchor(
	cfg: any,
	px: number,
	py: number,
	pz: number,
	qx: number,
	qy: number,
	qz: number,
	cast: Cast
): (Anchor?, number)
	local S = cfg.mobility.swing.sky
	local rx, ry, rz = qx - px, qy - py, qz - pz
	local len = len3(rx, ry, rz)
	local hx, hy, hz, nx, ny, nz = cast(px, py, pz, rx, ry, rz)
	if hx then
		local gap = len3(hx - px, (hy :: number) - py, (hz :: number) - pz)
		if gap < len - S.minClear then
			if gap < S.least or (hy :: number) - py < cfg.mobility.swing.minAbove then
				return nil, 0
			end
			return {
				x = hx,
				y = hy :: number,
				z = hz :: number,
				nx = nx,
				ny = ny,
				nz = nz,
				edge = false,
				score = -math.huge,
			},
				gap
		end
	end
	return { x = qx, y = qy, z = qz, nx = 0, ny = -1, nz = 0, edge = false, score = -math.huge, sky = true },
		len
end

-- The swing's pivot for a line to (ax, ay, az): the hero swings in the plane of its travel (dx, dz), under a
-- point at the anchor's height and as far ahead as the anchor is, keeping only `plane` of the anchor's sideways
-- offset (a line to a building at the street's side swings the hero along the street, swaying a little toward
-- it, never across into the wall). The line is still drawn to the real anchor.
function SwingMath.pivot(
	cfg: any,
	px: number,
	pz: number,
	ax: number,
	ay: number,
	az: number,
	dx: number,
	dz: number
): (number, number, number)
	local l = len2(dx, dz)
	if l < 1e-3 then
		return ax, ay, az
	end
	local ux, uz = dx / l, dz / l
	local ox, oz = ax - px, az - pz
	local fwd = math.max(0, ox * ux + oz * uz)
	local sx, sz = ox - ux * (ox * ux + oz * uz), oz - uz * (ox * ux + oz * uz)
	local k = cfg.mobility.swing.plane
	return px + ux * fwd + sx * k, ay, pz + uz * fwd + sz * k
end

-- The rope's length for a line from the hero to the anchor: the gap (so it is taut at once), never so long
-- that the low point under the anchor scrapes the ground at groundY (nil: none found), never under minLen
function SwingMath.rope(
	cfg: any,
	px: number,
	py: number,
	pz: number,
	ax: number,
	ay: number,
	az: number,
	groundY: number?
): number
	local m = cfg.mobility.swing
	local len = len3(ax - px, ay - py, az - pz) * m.taut
	if groundY then
		len = math.min(len, ay - groundY - m.clearance)
	end
	return math.max(m.minLen, len)
end

-- One pendulum step. (px..pz, vx..vz): the hero; (ax..az): the anchor; len: the rope now; target: the
-- length it reels toward (only ever shorter); (sx, sz): the stick, flat in world space (length up to 1).
-- Returns the new position, velocity and rope length.
function SwingMath.step(
	cfg: any,
	px: number,
	py: number,
	pz: number,
	vx: number,
	vy: number,
	vz: number,
	ax: number,
	ay: number,
	az: number,
	len: number,
	target: number,
	sx: number,
	sz: number,
	dt: number,
	guide: boolean?,
	surge: number?
): (number, number, number, number, number, number, number)
	local m = cfg.mobility.swing
	local most = m.maxSpeed + (surge or 0)
	-- was the line slack coming in (then a catch this step keeps the fall's speed along the swing)
	local d0 = len3(px - ax, py - ay, pz - az)
	local wasSlack = d0 < len - m.catchSlack
	if target < len then
		len = math.max(target, len - m.reel * dt)
	end
	vy -= m.gravity * (if guide and vy > 0 then m.rise else 1) * dt
	-- the stick: its part along the flat travel pumps the swing, the rest steers sideways
	local fl = len2(vx, vz)
	if fl > 1 then
		local ux, uz = vx / fl, vz / fl
		local fwd = sx * ux + sz * uz
		local sideX, sideZ = sx - ux * fwd, sz - uz * fwd
		local pump = math.max(0, fwd) * m.pump
		vx += (ux * pump + sideX * m.steer) * dt
		vz += (uz * pump + sideZ * m.steer) * dt
	else
		vx += sx * m.pump * dt
		vz += sz * m.pump * dt
	end
	if guide then
		-- the rework: the line pulls along the swing itself (drive), so a chain keeps its speed up the far side; and
		-- coming in, it turns the hero onto the arc keeping its speed (no slack free fall, no jerk as it catches)
		local sp = len3(vx, vy, vz)
		if sp > 1 and sp < most then
			local fwd = if fl > 1 then (sx * vx + sz * vz) / math.max(len2(vx, vz), 1e-3) else 0
			local k = math.min(m.drive * math.clamp(0.4 + fwd * 0.6, 0, 1) * dt, most - sp) / sp
			vx, vy, vz = vx * (1 + k), vy * (1 + k), vz * (1 + k)
			sp *= 1 + k
		end
		if d0 > 1e-3 then
			local ux, uy, uz = (px - ax) / d0, (py - ay) / d0, (pz - az) / d0
			local out = vx * ux + vy * uy + vz * uz
			if out < 0 then
				local off = out * (1 - math.exp(-m.guide * dt))
				vx, vy, vz = vx - ux * off, vy - uy * off, vz - uz * off
				local now = len3(vx, vy, vz)
				if now > 1e-3 then
					local k = sp / now
					vx, vy, vz = vx * k, vy * k, vz * k
				end
			end
			if d0 < len then
				len = math.max(d0, m.minLen) -- the slack is reeled in as it comes
			end
		end
	end
	local nx, ny, nz = px + vx * dt, py + vy * dt, pz + vz * dt
	local dx, dy, dz = nx - ax, ny - ay, nz - az
	local d = len3(dx, dy, dz)
	if d > len and d > 1e-4 then
		-- the rope only pulls: back onto its sphere, the outward speed taken off
		local ux, uy, uz = dx / d, dy / d, dz / d
		nx, ny, nz = ax + ux * len, ay + uy * len, az + uz * len
		local out = vx * ux + vy * uy + vz * uz
		if out > 0 then
			vx, vy, vz = vx - ux * out, vy - uy * out, vz - uz * out
			if wasSlack then
				-- the catch: most of the fall goes on along the swing (momentum kept), never back up the rope
				local tl = len3(vx, vy, vz)
				if tl > 1e-3 then
					local k = out * m.catchKeep / tl
					vx, vy, vz = vx + vx * k, vy + vy * k, vz + vz * k
				end
			end
		end
	end
	local sp = len3(vx, vy, vz)
	if sp > most then
		local k = most / sp
		vx, vy, vz = vx * k, vy * k, vz * k
	end
	return nx, ny, nz, vx, vy, vz, len
end

-- Where on the arc the hero is: -1 high behind the bottom (coming down), 0 at the bottom, +1 level with the
-- anchor ahead (going up). rising: vy > 0
function SwingMath.phase(
	px: number,
	py: number,
	pz: number,
	ax: number,
	ay: number,
	az: number,
	vy: number
): number
	local dx, dy, dz = px - ax, py - ay, pz - az
	local d = len3(dx, dy, dz)
	if d < 1e-4 then
		return 0
	end
	local theta = math.acos(math.clamp(-dy / d, -1, 1)) -- 0 straight down, pi/2 level with the anchor
	local p = math.clamp(theta / (math.pi / 2), 0, 1)
	return if vy > 0 then p else -p
end

-- Whether the swing ends on its own: swung up near the anchor's height (or, with its arc's phase, past the last good
-- moment to let go: the line lets go by itself before the hero stalls straight up)
function SwingMath.atTop(cfg: any, py: number, ay: number, vy: number, phase: number?): boolean
	local m = cfg.mobility.swing
	return vy > 0 and (py > ay - m.topGap or (phase ~= nil and phase > m.release.sweet[2]))
end

-- How good letting go is at this phase: 3 perfect, 2 good, 1 any other (the index of release.boost, .up and
-- travel.chain)
function SwingMath.grade(cfg: any, phase: number): number
	local r = cfg.mobility.swing.release
	if phase >= r.perfect[1] and phase <= r.perfect[2] then
		return 3
	elseif phase >= r.sweet[1] and phase <= r.sweet[2] then
		return 2
	end
	return 1
end

-- The pitch (degrees up) a release throws the hero at: the look picks it (down the street, or up the towers)
-- natural: the pitch the swing itself was going (a late release goes up more than along, an early one stays low; a
-- well timed one goes nearly where the player looks); high: SwingMath.highness (flatter, up over everything)
function SwingMath.launchPitch(
	cfg: any,
	lookY: number,
	grade: number,
	natural: number?,
	high: number?
): number
	local p = cfg.mobility.swing.release.pitch
	local deg
	if lookY <= 0 then
		deg = p.level + (p.low - p.level) * math.clamp(lookY / p.lookLow, 0, 1)
	else
		deg = p.level + (p.high - p.level) * math.clamp(lookY / p.lookHigh, 0, 1)
	end
	deg += (p.settle - deg) * (high or 0)
	if grade <= 1 then
		deg = math.min(deg, p.poor)
	end
	return deg + ((natural or deg) - deg) * p.natural[grade] * (1 - (high or 0))
end

-- Letting go: the swing's speed (a little more for a well timed one) thrown on along the way at the look's pitch,
-- plus the launch up. Never more than release.cap in all. Returns the velocity, whether it was a sweet release (the
-- bigger whoosh) and its grade (1 any, 2 good, 3 perfect). (nate 2026-12-25: a timed one goes well above the
-- rooftops, a badly timed one still gives some height.)
function SwingMath.release(
	cfg: any,
	vx: number,
	vy: number,
	vz: number,
	phase: number,
	lookY: number?,
	high: number?
): (number, number, number, boolean, number)
	local r = cfg.mobility.swing.release
	local grade = SwingMath.grade(cfg, phase)
	local speed = len3(vx, vy, vz) * r.boost[grade]
	local fl = len2(vx, vz)
	local natural = math.deg(math.atan2(vy, fl))
	local pitch = math.rad(SwingMath.launchPitch(cfg, lookY or 0, grade, natural, high))
	local up = r.up[grade] * r.lift * (1 - r.pitch.quiet * (high or 0))
	if fl < 1e-3 then
		return 0, math.min(math.max(vy, 0) * r.boost[grade] + up, r.cap), 0, grade >= 2, grade
	end
	local flat = speed * math.cos(pitch) + r.forward
	local y = speed * math.sin(pitch) + up
	vx, vy, vz = vx / fl * flat, y, vz / fl * flat
	local total = len3(vx, vy, vz)
	if total > r.cap then
		local k = r.cap / total
		vx, vy, vz = vx * k, vy * k, vz * k
	end
	return vx, vy, vz, grade >= 2, grade
end

-- The line pull mid-swing (Boost): along the swing's own way, or up when the look is past yank.look. Returns the
-- velocity (never over the swing's top speed plus what the pull adds) and the surge it leaves on top.
function SwingMath.yank(
	cfg: any,
	vx: number,
	vy: number,
	vz: number,
	lookY: number
): (number, number, number, number)
	local Y = cfg.mobility.swing.yank
	local cap = cfg.mobility.swing.cap
	local sp = len3(vx, vy, vz)
	if lookY >= Y.look then
		vy = math.max(vy, 0) + Y.up
	elseif sp > 1e-3 then
		local k = (sp + Y.speed) / sp
		vx, vy, vz = vx * k, vy * k, vz * k
	end
	local total = len3(vx, vy, vz)
	if total > cap then
		local k = cap / total
		vx, vy, vz = vx * k, vy * k, vz * k
	end
	return vx, vy, vz, Y.speed * Y.surge
end

-- A zip from (fx..fz) to (tx..tz): the arc's time and height (MoveController.arcTo), never faster than `zip`
-- at any point of the arc (its start is the fastest: the straight part plus the rise)
function SwingMath.zipPlan(
	cfg: any,
	fx: number,
	fy: number,
	fz: number,
	tx: number,
	ty: number,
	tz: number
): (number, number)
	local m = cfg.mobility.swing
	local dx, dy, dz = tx - fx, ty - fy, tz - fz
	local d = len3(dx, dy, dz)
	local h = math.min(m.zipArc.most, d * m.zipArc.share)
	-- the arc's start velocity is (d + up * 4h) / time: size the time so that stays at zip * zipArc.pace
	local peak = len3(dx, dy + 4 * h, dz)
	return math.max(m.zipArc.minTime, peak / (m.zip * m.zipArc.pace)), h
end

-- The pop at a zip's end: on along the zip's flat way and up (the point launch), inside the cap
function SwingMath.zipPop(cfg: any, dx: number, dz: number): (number, number, number)
	local p = cfg.mobility.swing.zipPop
	local l = len2(dx, dz)
	if l < 1e-3 then
		return 0, p.up, 0
	end
	return dx / l * p.forward, p.up, dz / l * p.forward
end

-- A Cast over axis-aligned boxes { x, z, sx, sz, base, top } (the game's buildings: WorldMap.buildings) and the
-- ground at groundY, for the tests and the preview (slab test). Returns the nearest hit.
function SwingMath.boxCast(boxes: { any }, groundY: number?): Cast
	return function(ox, oy, oz, dx, dy, dz)
		local bestT, bnx, bny, bnz = math.huge, 0, 0, 0
		if groundY and dy < 0 then
			local t = (groundY - oy) / dy
			if t >= 0 and t <= 1 then
				bestT, bnx, bny, bnz = t, 0, 1, 0
			end
		end
		for _, b in boxes do
			local lo = { b.x - b.sx / 2, b.base, b.z - b.sz / 2 }
			local hi = { b.x + b.sx / 2, b.top, b.z + b.sz / 2 }
			local o = { ox, oy, oz }
			local v = { dx, dy, dz }
			local t0, t1, axis, sign = 0, 1, 0, 0
			local ok = true
			for i = 1, 3 do
				if math.abs(v[i]) < 1e-9 then
					if o[i] < lo[i] or o[i] > hi[i] then
						ok = false
						break
					end
				else
					local ta, tb = (lo[i] - o[i]) / v[i], (hi[i] - o[i]) / v[i]
					local s = -1
					if ta > tb then
						ta, tb = tb, ta
						s = 1
					end
					if ta > t0 then
						t0, axis, sign = ta, i, s
					end
					t1 = math.min(t1, tb)
					if t0 > t1 then
						ok = false
						break
					end
				end
			end
			if ok and axis > 0 and t0 < bestT then
				bestT = t0
				bnx = if axis == 1 then sign else 0
				bny = if axis == 2 then sign else 0
				bnz = if axis == 3 then sign else 0
			end
		end
		if bestT == math.huge then
			return nil, 0, 0, 0, 0, 0
		end
		return ox + dx * bestT, oy + dy * bestT, oz + dz * bestT, bnx, bny, bnz
	end
end

SwingMath.len3 = len3

return SwingMath
