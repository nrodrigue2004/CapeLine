-- PortalRules: the Space path's portals as plain data (id Pulse, shown as Space since the rework, 2026-11-21).
-- PortalService runs Portal Gate on the server; this is what it asks, so Lune can test it:
-- * which end of a pair a hero stands in (within the portal's radius, a little height either way)
-- * where it comes out of the other end: just past that portal's rim, moving the way it moved (a still hero walks
--   out the way the pair faces), so it never lands back inside and bounces
-- * a hero's lockout after a trip (no ping-pong while it stands in the exit)
-- * a robot shot swallowed by one end: the robot it flies out at from the other (the nearest within range)
-- Positions are plain numbers; nothing here touches an Instance.

local PortalRules = {}

export type Pair = {
	ax: number,
	ay: number,
	az: number,
	bx: number,
	by: number,
	bz: number,
	r: number,
	untilT: number,
}

PortalRules.LOCK = 1.2 -- seconds a hero cannot use the pair again after a trip
PortalRules.HEIGHT = 6 -- studs above or below a portal's centre that still count as inside it

function PortalRules.newPair(a: { number }, b: { number }, r: number, untilT: number): Pair
	return { ax = a[1], ay = a[2], az = a[3], bx = b[1], by = b[2], bz = b[3], r = r, untilT = untilT }
end

-- 1: the hero at (x, y, z) stands in end A, 2: in end B, nil: in neither (or the pair has closed)
function PortalRules.inside(p: Pair, x: number, y: number, z: number, now: number): number?
	if now >= p.untilT then
		return nil
	end
	local function near(cx: number, cy: number, cz: number): boolean
		local dx, dz = x - cx, z - cz
		return dx * dx + dz * dz <= p.r * p.r and math.abs(y - cy) <= PortalRules.HEIGHT
	end
	if near(p.ax, p.ay, p.az) then
		return 1
	elseif near(p.bx, p.by, p.bz) then
		return 2
	end
	return nil
end

-- Where a hero that entered end `entered` comes out: past the other end's rim along its flat motion (vx, vz), or
-- along the way the pair faces (A to B when it went in A) when it barely moved. Returns x, y, z.
function PortalRules.exitPoint(p: Pair, entered: number, vx: number, vz: number): (number, number, number)
	local ox, oy, oz, fx, fz
	if entered == 1 then
		ox, oy, oz = p.bx, p.by, p.bz
		fx, fz = p.bx - p.ax, p.bz - p.az
	else
		ox, oy, oz = p.ax, p.ay, p.az
		fx, fz = p.ax - p.bx, p.az - p.bz
	end
	local sp = math.sqrt(vx * vx + vz * vz)
	local dx, dz
	if sp > 2 then
		dx, dz = vx / sp, vz / sp
	else
		local l = math.sqrt(fx * fx + fz * fz)
		if l > 1e-3 then
			dx, dz = fx / l, fz / l
		else
			dx, dz = 0, -1
		end
	end
	local out = p.r + 2.5
	return ox + dx * out, oy + 2, oz + dz * out
end

-- May this hero use a pair now (its last trip at `lastT`, nil: never)
function PortalRules.ready(lastT: number?, now: number): boolean
	return lastT == nil or now - lastT >= PortalRules.LOCK
end

-- A shot swallowed by end `entered` comes out of the other at the nearest robot within `range` of it (nil: none).
-- robots: { { id, x, y, z } }
function PortalRules.redirectTarget(p: Pair, entered: number, robots: { any }, range: number): any?
	local ox, oy, oz
	if entered == 1 then
		ox, oy, oz = p.bx, p.by, p.bz
	else
		ox, oy, oz = p.ax, p.ay, p.az
	end
	local best, bestD = nil, range * range
	for _, c in robots do
		local dx, dy, dz = c.x - ox, c.y - oy, c.z - oz
		local d = dx * dx + dy * dy + dz * dz
		if d <= bestD then
			best, bestD = c, d
		end
	end
	return best
end

return PortalRules
